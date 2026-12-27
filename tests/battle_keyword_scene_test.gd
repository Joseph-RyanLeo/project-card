extends SceneTree

## 从两端的真实开场进入，不直接调用演出接口。动画位置与布局完成的卡面在画布空间比对。
const Main = preload("res://scenes/Main.tscn")
const Lab = preload("res://scenes/tools/BattleLab.tscn")
const Catalog = preload("res://scripts/battle/hand_drawn/catalog.gd")
const Visual = preload("res://scripts/battle/hand_drawn/keyword_visual.gd")
const MOMENTS := [&"rush", &"incantation", &"echo", &"glory", &"last_wish"]
var checks := 0
var failures := 0
var signals_seen: Array[StringName] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(label)


func _run() -> void:
	create_timer(30.0).timeout.connect(func(): push_error("战场关键词测试超时"); quit(2))
	root.size = Vector2i(1280, 720)
	# 只固定本进程的样式，不读取或覆盖玩家选择。
	Catalog.reload_choices("/private/tmp/project-card-keyword-fixture-%d.cfg" % OS.get_process_id())
	for key: StringName in Catalog.all():
		if key not in MOMENTS: Catalog.set_live(key, -1)
	await _lab()
	await _main()
	# 场景已释放，等模拟音频线程交还刚触发的音效和背景音乐。
	OS.delay_msec(160)
	await process_frame
	print("瞬时关键词场景联动：%d 项，%d 失败" % [checks, failures])
	quit(1 if failures else 0)


func _observe(battle: BattleController) -> void:
	signals_seen.clear()
	battle.keyword_presented.connect(func(key: StringName, _source, _target, _card): signals_seen.append(key))


func _center(slot: SquadView) -> Vector2:
	var view := slot.get_primary_card_view()
	return view.get_global_transform_with_canvas() * (view.size * 0.5)


func _lab() -> void:
	var lab := Lab.instantiate() as BattleLab
	root.add_child(lab)
	var scenario := BattleLabScenario.create_default()
	for index: int in 2:
		var spec := scenario.player_squads[index]
		spec.enabled = true
		spec.row = "front"
		spec.position = index
		spec.runes = []
		spec.effect_card = "rush_zeal"
	lab.scenario = scenario
	_observe(lab.battle_controller)
	lab._load_scenario_into_controls()
	await process_frame
	await process_frame
	_check(signals_seen.is_empty() and lab._keyword_fx._bursts.is_empty(), "配置预览不触发突击")
	lab._start_battle()
	lab._paused = true
	await process_frame
	await process_frame
	var positions: Array[Vector2] = []
	for fx: Visual in lab._keyword_fx._bursts:
		if fx.key == &"rush": positions.append(fx.get_global_transform_with_canvas().origin)
	_check(signals_seen.count(&"rush") == 2 and positions.size() == 2, "同排两支小队各发一次突击并各播一次")
	for state: BattleSquadState in lab.battle_controller.player_states:
		var expected := _center(lab._battle_state_slots[state])
		_check(positions.any(func(point: Vector2) -> bool: return point.is_equal_approx(expected)), "实验室开场动画与排版后的卡位对齐")
	lab.set_process(false)
	var rush: Visual = lab._keyword_fx._bursts[0]
	var paused_time := rush.time
	lab._process(.04)
	_check(is_equal_approx(rush.time,paused_time), "实验室暂停冻结关键词")
	lab._paused = false
	lab._speed_index = 1
	lab._process(.04)
	_check(is_equal_approx(rush.time-paused_time,.08), "实验室两倍速推进同一关键词时钟")
	lab._paused = true
	lab.queue_free()
	await process_frame
	await process_frame


func _deploy(main, row: BattlefieldRow, id: String, enemy := false) -> void:
	var definition := load("res://resources/cards/%s.tres" % id) as CardData
	var card: OwnedCard = OwnedCard.new() if enemy else main.owned_card_collection.create_card(definition)
	if enemy: card.initialize(definition, StringName("npc:" + id), 0)
	row.add_squad(SquadData.from_owned_card(card), row.get_squad_count())


func _main() -> void:
	var main := Main.instantiate()
	main.short_maze_enabled = false
	main.run_save_path = "/private/tmp/project-card-keyword-fixture-%d.json" % OS.get_process_id()
	root.add_child(main)
	await process_frame
	await process_frame
	for row: BattlefieldRow in [main.front_row, main.back_row, main.enemy_front_row, main.enemy_back_row]: row.clear_squads()
	for id: String in ["shadowstep_assassin", "war_drum_musician", "heavy_knight"]: _deploy(main, main.front_row, id)
	_deploy(main, main.back_row, "silvermoon_priest")
	for id: String in ["forest_moss_carrier", "militia", "musketeer"]: _deploy(main, main.enemy_front_row, id, true)
	var spell: OwnedCard = main.owned_card_collection.create_card(load("res://resources/cards/victory_prophecy.tres"))
	main.prepared_spell_instance_ids.append(spell.instance_id)
	await process_frame
	await process_frame
	var battle: BattleController = main.battle_controller
	_observe(battle)
	_check(main.start_battle(21010, false), "主场景开战")
	if battle._opening_spell_active:
		# 图形模式须先收到法术卡展示结束的回调，才会继续结算开场突击。
		if not battle._opening_spell_presentation_done:
			await main.spell_cast_presentation_tween.finished
		battle.advance_time(BattleController.OPENING_SPELL_PRESENTATION_SECONDS + 0.001)
	var players := battle.player_states
	var victim := battle.enemy_states[0]
	var sources := {&"rush": players[2], &"incantation": players[3], &"echo": players[1], &"glory": players[0], &"last_wish": victim}
	var expected := {}
	for key: StringName in sources: expected[key] = _center(main._battle_state_slots[sources[key]])
	battle.execute_immediate_action(players[1], CardData.ActionType.RANGED)
	var hit := battle.twisted_vein.make_event(players[0], victim, 100, CardData.ActionType.MELEE, true, "击杀与遗愿联动")
	# 真实受击会立刻震动卡面，取命中后、开始退场前的坐标。
	battle.damage_applied.connect(func(_armor, _health, _event, target):
		if target == victim: expected[&"last_wish"] = _center(main._battle_state_slots[victim])
	)
	battle.launch_content_effect(hit, false)
	for key: StringName in MOMENTS:
		var effects: Array = main._keyword_fx._bursts.filter(func(fx: Visual) -> bool: return fx.key == key)
		_check(signals_seen.count(key) == 1 and effects.size() == 1, "%s只发送并播放一次" % Catalog.label(key))
		if effects.size() == 1:
			var pose: Transform2D = effects[0].get_global_transform_with_canvas()
			_check(pose.origin.is_equal_approx(expected[key]), "%s位于来源卡的触发位置，期望 %s，实际 %s" % [Catalog.label(key), expected[key], pose.origin])
	main.set_process(false)
	var rush: Visual = main._keyword_fx._bursts.filter(func(fx: Visual): return fx.key == &"rush")[0]
	var paused_time := rush.time
	paused = true
	main._process(.03)
	paused = false
	_check(is_equal_approx(rush.time,paused_time), "正式战场暂停冻结关键词")
	main.set_battle_speed(1)
	main._process(.03)
	_check(is_equal_approx(rush.time-paused_time,.03*battle.battle_speed_multiplier), "正式战场变速沿用战斗倍率")
	Catalog.set_live(&"quest",Catalog.KEYWORD_STYLE)
	var owned: OwnedCard = main.owned_card_collection.create_card(load("res://resources/cards/seraphina_starsinger.tres"))
	main._show_card_quest_reward(owned)
	var reward := main.find_child("QuestReward*",false,false)
	var stamp: Visual = reward.get_child(reward.get_child_count()-1) if reward != null else null
	_check(stamp != null and stamp.style == Catalog.KEYWORD_STYLE, "任务奖励的独立入口使用新正式款")
	if stamp != null:
		stamp.sample(Catalog.life(&"quest"))
		_check(is_equal_approx(stamp.time,1.18), "任务奖励保留既有时长，与main原Tween兼容")
	battle.present_keyword(&"trade",players[0],players[1])
	Catalog.set_live(&"trade",Catalog.KEYWORD_STYLE)
	battle.present_keyword(&"trade",players[0],players[1])
	var trades: Array = main._keyword_fx._bursts.filter(func(fx: Visual): return fx.key == &"trade")
	_check(trades.size() == 1 and trades[0].style == Catalog.KEYWORD_STYLE and trades[0].ctx.to.length() > 1, "正式战场明确交易接口锚定两张真实卡")
	main.queue_free()
	await process_frame
	await process_frame
