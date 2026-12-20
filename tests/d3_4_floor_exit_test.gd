extends SceneTree

const SHELL = preload("res://scenes/StartMenu.tscn")
const DIR := "/private/tmp/project-card-d3-4-floor-exit-test"
var failures := 0
var checks := 0

func _initialize() -> void: _run.call_deferred()
func check(value: bool, message: String) -> void:
	checks += 1
	if value: print("PASS: ", message)
	else: failures += 1; push_error("FAIL: " + message)

func _run() -> void:
	create_timer(30).timeout.connect(func(): push_error("层终点测试超时"); quit(1))
	DirAccess.make_dir_recursive_absolute(DIR)
	var shell = SHELL.instantiate()
	shell.run_slots.directory = DIR
	for index: int in 3: shell.run_slots.delete_slot(index)
	root.add_child(shell)
	await process_frame
	check(await shell.start_slot(0), "创建层终点独立专项档")
	var p: ProfileProgress = shell.slot_progress
	# 本专项只验证不带主线的路由分支；获得积分的真实连续链另有专项覆盖。
	p.profile.unlocks.routes = ["eight_days", "second_floor"]
	shell._slot_progress_panel.next_run_seed = 47008
	check(await shell.start_new_slot_run(), "无主线自动开启当前最深两层路线")
	var main = shell.main_screen
	check(main.maze_controller.run.route_days == 16, "不新增路线选择器即可采用第二层")
	var maze: ShortMazeController = main.maze_controller
	check(maze.choose_talent("sentry_guard"), "选择初始天赋")
	# 独立构造前七天历史，走正式入口打完森林首领，测试继续和结算两条分支。
	maze.run.day = 8
	maze.run.round_index = 3
	maze.run.paths.clear()
	for day: int in range(1, 8):
		maze.run.battle_results.append({"day": day, "won": true, "ending": ""})
	maze._generate_paths()
	check(maze.run.current_pack() == ShortMazeRunState.FOREST and maze.select_path("forest_8_1"), "选中集魂者终战")
	var player: OwnedCard = main.owned_card_collection.find_first_by_definition(load("res://resources/cards/musketeer.tres"))
	player.apply_permanent_growth(OwnedCard.STAT_BASE_VALUE, 100)
	player.apply_permanent_growth(OwnedCard.STAT_MAX_HEALTH, 500)
	main.front_row.add_squad(SquadData.from_owned_card(player), 0)
	check(main.start_battle(-1, false), "正式开始第一层首领战")
	for step: int in 2000:
		if main.battle_controller.current_result != BattleController.Result.NONE: break
		main.battle_controller.resolve_next_batch()
	check(main.battle_controller.current_result == BattleController.Result.PLAYER_VICTORY, "首领战获胜")
	main._show_battle_result(main.battle_controller.current_result)
	while not maze.hero.pending_talent_levels.is_empty():
		if not maze.choose_talent(maze.hero.get_pending_choices()[0]): break
	var fork: String = shell.run_slots.get_slot_path(1)
	check(main.save_run_to_path(fork) == OK, "保存第一层胜利检查点")
	check(maze.continue_after_battle(true) and maze.run.day == 9 and maze.run.current_pack() == ShortMazeRunState.TOMB, "继续挑战进入第二层冥河墓穴")
	check(shell.run_slots.preview_slot(0).get("pack") == ShortMazeRunState.TOMB, "进入第二层后存档机更换预览")
	check(main.load_run_from_path(fork) and maze.run.current_pack() == ShortMazeRunState.FOREST, "胜利检查点恢复原森林路线")
	var exit_button = main.battle_result_panel.get_node("FinishFloorRunButton")
	check(exit_button.visible and main.continue_next_level_button.visible, "本层结算与继续第二层同时可选")
	check(Rect2(Vector2.ZERO, main.battle_result_panel.size).encloses(exit_button.get_rect()) and not exit_button.get_rect().intersects(main.continue_next_level_button.get_rect()), "两个按钮完整位于原面板内且不重叠")
	exit_button.pressed.emit()
	check(main.profile_progress.run.stage == "summary" and main.profile_progress.run.summary.outcome == "cleared", "点击本层结算按通关处理")
	check(main.profile_progress.run.summary.completed_days == 8 and main.profile_progress.run.summary.bosses == 1, "按实际一层八天及一个Boss计分")
	var restored := RunSaveService.new().load_checkpoint(main.run_save_path)
	var state := ShortMazeRunState.new()
	check(state.restore_state(restored.checkpoint.short_maze.run) and state.route_days == 8 and state.step == ShortMazeRunState.Step.ENDED, "主动层结算保持可严格恢复的终点历史")
	# 结算信号会延迟切换页面，先让回调结束，再释放测试场景。
	await process_frame
	await process_frame
	shell.free()
	await process_frame
	print("D3-4 floor exit: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
