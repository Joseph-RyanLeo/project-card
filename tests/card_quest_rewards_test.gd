extends "res://tests/event_cards_test.gd"

## 使用实际存档、发奖与到期移除流程，观察界面收到的卡牌实例。
const QUEST_SAVE := "/private/tmp/project-card-quest-rewards.json"
const BAD_SAVE := "" # 空路径会由正式存档入口返回错误，不依赖本地目录是否存在
const Catalog = preload("res://scripts/battle/hand_drawn/catalog.gd")
var _rewards: Array[OwnedCard] = []


func _run() -> void:
	shell = DISPLAY.instantiate()
	main = shell.get_node("RenderContainer/InternalViewport/DesignCanvas/Main")
	main.run_save_path = QUEST_SAVE
	root.add_child(shell)
	await process_frame
	maze = main.maze_controller
	var style := Catalog.selected(&"quest")
	Catalog.set_live(&"quest", 0)
	maze.card_quest_rewarded.connect(func(card: OwnedCard): _rewards.append(card))
	_test_nyx()
	_test_secret()
	_test_expiring()
	_test_old_events()
	Catalog.set_live(&"quest", style)
	shell.queue_free()
	await process_frame
	DirAccess.remove_absolute(QUEST_SAVE)
	print("卡牌任务领奖与旧事件：%d 项，%d 失败" % [assertions, failures])
	quit(1 if failures else 0)


func _start_run() -> void:
	_rewards.clear()
	maze.new_run(1201)
	maze.choose_talent("sentry_guard")


func _test_nyx() -> void:
	_start_run()
	var card: OwnedCard = main.owned_card_collection.create_card(load("res://resources/cards/nyx_contract_demon.tres"))
	card.progress_by_source[OwnedCard.NYX_ROADS_PROGRESS] = OwnedCard.NYX_ROADS_REQUIRED - 1
	var index := maze._nyx_designated_road()
	var path: String = maze.run.paths[index].path_id
	main.run_save_path = BAD_SAVE
	check(not maze.select_path(path, index) and _rewards.is_empty() and maze._nyx_designated_road() == index, "指定道路保存失败回滚，不提示任务")
	main.run_save_path = QUEST_SAVE
	check(maze.select_path(path, index) and _rewards == [card], "达标重试成功，通知奈克斯原卡")
	check(main.load_run_from_path(QUEST_SAVE) and maze._nyx_designated_road() < 0 and _rewards.size() == 1, "读档后不重播")


func _mission(reward: int) -> OwnedCard:
	var item: OwnedCard = main.owned_card_collection.create_card(load("res://resources/cards/secret_mission.tres"))
	item.progress_by_source[OwnedCard.MISSION_GOAL] = OwnedCard.MissionGoal.SPELLS
	item.progress_by_source[OwnedCard.MISSION_REWARD] = reward
	item.progress_by_source[OwnedCard.MISSION_PROGRESS] = OwnedCard.MISSION_TARGETS[OwnedCard.MissionGoal.SPELLS]
	return item


func _test_secret() -> void:
	_start_run()
	var consumed := _mission(0)
	var gold: int = main.run_reward_state.gold
	main.run_save_path = BAD_SAVE
	check(not maze._commit_transaction(maze._capture_transaction()) and _rewards.is_empty() and main.run_reward_state.gold == gold, "发奖后保存失败，通知和金币都回滚")
	main.run_save_path = QUEST_SAVE
	check(maze._commit_transaction(maze._capture_transaction()) and _rewards == [consumed] and main.run_reward_state.gold == gold + 50, "成功重试后，已消耗任务也仅通知一次")
	var retained := _mission(3)
	maze.resolve_secret_missions()
	maze.resolve_secret_missions()
	check(_rewards == [consumed], "已发未提交时仍不提示")
	maze.finish_card_quest_rewards(main.save_run_to_path(QUEST_SAVE) == OK)
	maze.finish_card_quest_rewards(true)
	check(_rewards == [consumed, retained] and retained.get_permanent_growth(OwnedCard.STAT_BASE_VALUE) == 6, "保留任务跨重复结算仅发奖、通知一次")
	main.profile_progress.run.enabled_unlocks.packs.erase("emblem_pack")
	var blocked := _mission(1)
	check(maze._commit_transaction(maze._capture_transaction()) and _rewards.size() == 2 and main.owned_card_collection.get_by_instance_id(blocked.instance_id) == null, "纹章未解锁时任务按规则消耗，无任何可领项则不播")


func _test_expiring() -> void:
	_start_run()
	var expired := _mission(0)
	expired.progress_by_source[OwnedCard.TEMPORARY_EQUIPMENT] = 1
	var collection: OwnedCardCollection = main.owned_card_collection
	var snapshot := BattlePreparationSnapshot.new()
	snapshot.initialize(&"quest_expiry", 111, collection, {})
	main._battle_snapshot = snapshot
	var service := BattleSettlementService.new()
	var reward: RunRewardState = main.run_reward_state
	var journal := RunSettlementJournal.new()
	var gold := reward.gold
	var initial: int = main.find_children("QuestReward*", "Node2D", false, false).size()
	for attempt: int in 2:
		var result := service.settle(snapshot, [], [], collection, reward, journal)
		maze.resolve_secret_missions(result.get("expired_mission_rewards", {}))
		maze.finish_card_quest_rewards(result.success and main.save_run_to_path(QUEST_SAVE) == OK)
	check(_rewards == [expired] and collection.get_by_instance_id(expired.instance_id) == null and reward.gold == gold + 50, "到期临时装备通过结算快照找回正确实例，重入不重发")
	var stamps: Array[Node] = main.find_children("QuestReward*", "Node2D", false, false)
	check(stamps.size() == initial + 1, "已消耗任务在主场景仅新建一个印章")
	if stamps.size() > initial:
		var fx: Node = stamps.back().get_node_or_null("HandDrawn_quest")
		check(fx != null and fx.card.get_owned_card() == expired and fx.card.get_parent() == stamps.back(), "印章跟随已移出收藏的原装备展示副本")
	main._battle_snapshot = null


func _test_old_events() -> void:
	check(EmblemLibraryData.get_wound_tooltip(&"魔痕Ⅲ").contains("每触发5次休眠3秒"), "魔痕提示保留触发次数和时长")
	check(preload("res://resources/cards/runic_anvil.tres").effect_text.contains("休眠2秒"), "符文铁砧保留原时长")
	var count := 0
	for event: Dictionary in maze.story_events.config.events:
		var options: Array = event.options.duplicate(true)
		if event.has("rune_outcomes"):
			var runes: Array = event.rune_outcomes.duplicate(true)
			for outcome: Dictionary in runes:
				if not outcome.effect_text.contains("休眠"): continue
				count += 1
				outcome.effect_text = outcome.effect_text.replace("休眠", "眩晕")
			check(StoryService.matches_saved_rune_outcomes(event.rune_outcomes, runes), "旧暗河符文结果可读")
			runes.back().text = "无效事件"
			check(not StoryService.matches_saved_rune_outcomes(event.rune_outcomes, runes), "仍拒绝其他内容被修改的旧档")
		for option: Dictionary in options:
			for outcome: Dictionary in option.outcomes:
				var text := String(outcome.get("effect_text", ""))
				if not text.contains("休眠"): continue
				count += 1
				outcome.effect_text = text.replace("休眠", "被眩晕" if text.ends_with("休眠4秒") else "眩晕")
				check(maze._story_outcome_summary(outcome) == text, "旧档说明按现词条显示，保留时长")
		if event.options != options:
			check(maze.story_events.matches_saved_options(event, options), "旧事件仍通过奖励和选项校验 " + String(event.path_id))
	check(count >= 8, "覆盖普通与扭曲矿脉两组休眠事件")
	_start_run()
	for event: Dictionary in maze.content.free_events + maze.content.paid_events:
		if event.path_id != "underground_river": continue
		var old := event.duplicate(true)
		old.kind = maze.run.get_round_kind()
		old.options[3].outcomes[2].effect_text = "下场战斗所有友军被眩晕4秒"
		old.rune_outcomes[4].effect_text = old.rune_outcomes[4].effect_text.replace("休眠", "眩晕")
		maze.run.paths.clear()
		check(maze.run.set_paths([old, old, old]) and maze.select_path(old.path_id) and main.load_run_from_path(QUEST_SAVE), "同时保存旧选项和旧符文结果的暗河事件可读回")
		return
	check(false, "找到暗河实际事件")
