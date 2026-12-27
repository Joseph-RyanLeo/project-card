extends "res://tools/preview_hand_drawn_battle.gd"

## 复用既有主场景预览的部署入口。临时夹具覆盖状态、真实结算信号与任务独立入口，非存档战斗。
## --write-movie 配合 --fixed-fps 30 可录制原速。无音频、无真实存档或配置写入。
var phase := 0
var actors := {}


func _actor(id: StringName) -> BattleSquadState:
	for state: BattleSquadState in main.battle_controller.get_all_states():
		if state.get_effect_source().id == id: return state
	return null


func _run() -> void:
	create_timer(30.0).timeout.connect(func(): push_error("关键词实机夹具超时"); quit(2))
	root.size = Vector2i(1280,720)
	Catalog.reload_choices("/private/tmp/keyword-battle-choices-%d.cfg"%OS.get_process_id())
	main = Main.instantiate()
	main.short_maze_enabled = false
	main.run_save_path = "/private/tmp/keyword-battle-run-%d.json"%OS.get_process_id()
	# 仅在本次实例跳过教学拦截；不保存到用户档位。
	for pattern in RunePatternResult.PatternType.values():
		var key := TaskCatalog.rune_teaching_key(pattern)
		if not key.is_empty(): main.profile_progress.record_hint_read(key,TaskCatalog.teaching_hint(key),{"story":false,"teaching":true})
	root.add_child(main)
	while not main.startup_complete: await process_frame
	for row: BattlefieldRow in [main.front_row,main.back_row,main.enemy_front_row,main.enemy_back_row]: row.clear_squads()
	for id: String in ["militia","shieldwall_private","militia"]: _place(main.front_row,id,52+main.front_row.get_squad_count())
	for id: String in ["heavy_knight","silvermoon_priest","war_drum_musician","shadowstep_assassin","twilight_knight"]: _place(main.back_row,id,63+main.back_row.get_squad_count())
	for id: String in ["forest_moss_carrier","militia","musketeer"]: _place(main.enemy_front_row,id,81+main.enemy_front_row.get_squad_count(),true)
	_place(main.enemy_back_row,"darkmoon_archer",103,true)
	var spell: OwnedCard = main.owned_card_collection.create_card(load("res://resources/cards/victory_prophecy.tres"))
	main.prepared_spell_instance_ids.append(spell.instance_id)
	main.set_world_view(main.WorldView.BATTLEFIELDS,false)
	main.set_battle_speed(0)
	for i: int in 12: await process_frame
	var battle: BattleController = main.battle_controller
	battle.keyword_presented.connect(func(key: StringName,_source,_target,_id): seen[key] = true)
	if not main.start_battle(21010,true): push_error("关键词夹具开战失败"); quit(1); return
	while battle._opening_spell_active: await process_frame
	print("关键词夹具开场完成，战斗秒：",battle.elapsed_seconds)
	while battle.elapsed_seconds < 7.5:
		var t := battle.elapsed_seconds
		if phase == 0 and t > .8:
			var guard: BattleSquadState = battle.player_states[1]
			guard.apply_sleep(&"preview_sleep",t+2.4)
			guard.add_buff_stacks(BattleRules.FATIGUE_BUFF_ID,1)
			battle.player_states[0].mask_rune_slot(battle.player_states[0].get_effect_source(),1)
			_actor(&"musketeer").moon_shadowed = true
			main._keyword_fx.sync()
			phase = 1
		elif phase == 1 and t > 1.5:
			battle.execute_immediate_action(_actor(&"war_drum_musician"),CardData.ActionType.RANGED)
			_actor(&"darkmoon_archer").is_banished = true
			main._keyword_fx.sync()
			phase = 2
		elif phase == 2 and t > 2.2:
			var killer := _actor(&"shadowstep_assassin")
			var victim := _actor(&"forest_moss_carrier")
			if victim.alive:
				var hit := battle.twisted_vein.make_event(killer,victim,100,CardData.ActionType.MELEE,true,"关键词预览：真实击杀链")
				battle.launch_content_effect(hit,false)
			# 交易目前没有对应卡池效果，用唯一明确的表现接口验证双卡锚点，不伪造金币入账。
			battle.present_keyword(&"trade",killer,battle.player_states[1])
			var quest: OwnedCard = main.owned_card_collection.create_card(load("res://resources/cards/seraphina_starsinger.tres"))
			main._show_card_quest_reward(quest)
			phase = 3
		elif phase == 3 and t > 4.1:
			_actor(&"darkmoon_archer").is_banished = false
			_actor(&"musketeer").moon_shadowed = false
			battle.player_states[0].unmask_rune_slot(battle.player_states[0].get_effect_source(),1)
			battle.player_states[1].add_buff_stacks(BattleRules.FATIGUE_BUFF_ID,-1)
			main._keyword_fx.sync()
			phase = 4
		if phase == 4 and not battle.is_running(): break
		await process_frame
	print("关键词实机夹具完成，正式信号：",seen.keys(),"；阶段：",phase)
	main.queue_free()
	await process_frame
	OS.delay_msec(160)
	quit(0 if phase == 4 else 1)
