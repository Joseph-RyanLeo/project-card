extends "res://tests/d3_2_flow_test.gd"

## 复用 D3-2 的真实战斗、鼠标输入和发奖断言。独立测试目录不碰正式档位。
const Chest := preload("res://scripts/ui/battle_reward_chest.gd")
const Display := preload("res://scenes/GameDisplay.tscn")
const FOREST_SEED := 20261020 # 第四天抽到已发布的困难蛙蛙4，第八天是正式 Boss
var _opened := 0


func _run() -> void:
	root.size = Vector2i(1280, 720)
	shell = Display.instantiate()
	var main: Control = shell.get_node("RenderContainer/InternalViewport/DesignCanvas/Main")
	var folder := OS.get_temp_dir().path_join("reward-chest-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(folder)
	main.run_save_path = folder.path_join("run.json")
	shell.run_slots.directory = folder
	root.add_child(shell)
	shell.apply_display_mode(shell.DisplayMode.WINDOW_720P)
	await frames()
	if not main.profile_progress.enabled("routes", "eight_days"):
		main.profile_progress.profile.unlocks.routes.append("eight_days")
	var maze: ShortMazeController = main.maze_controller
	maze.new_run(FOREST_SEED)
	main.set_world_view(main.WorldView.BATTLEFIELDS, false)
	await frames()
	var seen := {}
	for day in range(1, 9):
		fight(main, true, false)
		if not await _wait_for_chest(main): break
		var kind := Chest.Tier.EASY
		if day == 4:
			check(maze.run.battle_path().get("lineup_name") == "困难蛙蛙4", "选中正式发布的困难阵容")
			kind = Chest.Tier.HARD
		if day == 8:
			check(maze.run.is_boss_day(), "到达真实 Boss 战")
			kind = Chest.Tier.BOSS
		check(not main.battle_reward_chest.failed and main.battle_reward_chest.tier == kind, "第%d天实战匹配%s" % [day, Chest.Tier.keys()[kind]])
		var first := not seen.has(kind)
		if first:
			if not await _replay_checkpoint(main, kind): break
			seen[kind] = true
		_opened = 0
		main.battle_reward_chest.opened.connect(func() -> void: _opened += 1)
		await open_battle_chest(main, first)
		check(_opened == 1, "本场只发一次 opened")
		if day == 8: break
		while not maze.hero.pending_talent_levels.is_empty():
			maze.choose_talent(String(maze.hero.get_pending_choices()[0]))
		check(maze.continue_after_battle(true), "原流程继续下一天")
		await frames()
	check(seen.size() == 3 and maze.run.battle_results.size() == 8, "三款读档全覆盖，八场各结算一次")
	await _check_outcome(main, BattleController.Result.PLAYER_DEFEAT)
	await _check_outcome(main, BattleController.Result.DRAW)
	print("Reward flow checks: %d, failures: %d" % [checks, failures])
	shell.free()
	await process_frame
	quit(1 if failures else 0)


func _wait_for_chest(main: Control) -> bool:
	for frame in 240:
		if is_instance_valid(main.battle_reward_chest): return true
		await process_frame
	check(false, "战后应弹出宝箱")
	return false


func _replay_checkpoint(main: Control, kind: Chest.Tier, expected: BattleController.Result = BattleController.Result.PLAYER_VICTORY) -> bool:
	var maze: ShortMazeController = main.maze_controller
	var chosen := maze.run.battle_path().duplicate(true)
	var battle_id: StringName = main._battle_snapshot.battle_instance_id
	var gold: int = main.run_reward_state.gold
	check(main.save_run_to_path(main.run_save_path) == OK, "未开箱保存战前检查点")
	var loaded: bool = main.load_run_from_path(main.run_save_path)
	check(loaded, "真实读档成功")
	if not loaded: return false
	await frames()
	check(maze.run.step == ShortMazeRunState.Step.BATTLE_PREPARE and not is_instance_valid(main.battle_reward_chest), "读档回到战前，不保留旧弹层")
	var restored := maze.run.battle_path()
	check(restored.path_id == chosen.path_id and restored.battle_seed == chosen.battle_seed and restored.get("lineup_name") == chosen.get("lineup_name"), "恢复本场身份、种子和难度来源")
	check(Chest.tier_for(maze.run) == kind and not main.settlement_journal.is_committed(battle_id) and main.run_reward_state.gold == gold, "同档重开仍是同款，先前未结算")
	var started: bool = main.start_battle(-1, false)
	check(started, "按战前存档重新开战")
	if not started: return false
	for i in 8000:
		if main.battle_controller.current_result != BattleController.Result.NONE: break
		main.battle_controller.resolve_next_batch()
	if not await _wait_for_chest(main): return false
	check(main.battle_reward_chest.tier == kind and main.battle_controller.current_result == expected and main.battle_reward_chest.failed == (expected == BattleController.Result.PLAYER_DEFEAT), "重新结算前的弹层档位和胜负不变")
	return true


func _check_outcome(main: Control, result: BattleController.Result) -> void:
	var maze: ShortMazeController = main.maze_controller
	maze.new_run(FOREST_SEED)
	main.set_world_view(main.WorldView.BATTLEFIELDS, false)
	await frames()
	var lost := result == BattleController.Result.PLAYER_DEFEAT
	if lost:
		fight(main, false, false)
	else:
		# 双方同时空场，让战斗控制器依原规则判平。
		finish_events(main)
		for row in [main.front_row, main.back_row, main.enemy_front_row, main.enemy_back_row]:
			row.clear_squads()
		check(main.start_battle(-1, false), "双空场开战")
		for i in 240:
			if main.battle_controller.current_result != BattleController.Result.NONE: break
			main.battle_controller.resolve_next_batch()
	if not await _wait_for_chest(main): return
	check(main.battle_controller.current_result == result, "真实控制器给出 " + BattleController.Result.keys()[result])
	if lost and not await _replay_checkpoint(main, Chest.Tier.EASY, result): return
	var chest: Control = main.battle_reward_chest
	var gold: int = main.run_reward_state.gold
	var protection: int = maze.run.failure_protection
	var state := maze.run.rng.state
	var edition: int = chest.version
	check(chest.failed == lost and (chest._junk != null) == lost, "敌胜出旧物，平局仍显示胜利宝物")
	main._present_battle_result(result)
	await frames()
	check(main.battle_reward_chest == chest and chest.version == edition and maze.run.rng.state == state, "重复结束信号不重抽，不动路线随机源")
	_opened = 0
	chest.opened.connect(func() -> void: _opened += 1)
	await open_battle_chest(main)
	check(_opened == 1 and maze.run.battle_results.size() == 1 and maze.run.battle_results[0].won == (not lost), "战败与平局也只提交一次原结算")
	check(maze.run.failure_protection == protection - int(lost), "只有真实战败扣一次保护")
	check(main.run_reward_state.gold == gold + int(maze.last_reward.gold), "金币变化等于原奖励服务，旧物不参与结算")
	if lost: check(maze.last_reward.drop.is_empty(), "旧物未写入奖励掉落")
	var settled: int = main.run_reward_state.gold
	main._present_battle_result(result)
	check(not is_instance_valid(main.battle_reward_chest) and main.run_reward_state.gold == settled and maze.run.battle_results.size() == 1, "已结算场次不重发")
