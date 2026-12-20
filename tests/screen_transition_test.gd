extends SceneTree

const SCENE := preload("res://scenes/StartMenu.tscn")
const Monitor := preload("res://scripts/ui/arcade_monitor.gd")
const Hub := preload("res://scripts/ui/arcade_hub.gd")
const DIRECTORY := "/private/tmp/project-card-screen-transition-test"
const RESUME_COLORS := ["221c2e", "201533", "2a2b40", "1d5d75", "335e6a", "6ab1a7", "8ee5c9", "aae0c7", "e8e8e8"]

var failures := 0
var animation_frames := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	DirAccess.make_dir_recursive_absolute(DIRECTORY)
	var shell = SCENE.instantiate()
	shell.run_slots.directory = DIRECTORY
	for index: int in 3:
		shell.run_slots.delete_slot(index)
	shell.run_slots.select_slot(0)
	root.add_child(shell)
	await process_frame
	var transition = shell.screen_transition
	create_timer(30.0).timeout.connect(func():
		push_error("转场测试超时：busy=%s alpha=%s paused=%s tweens=%s" % [transition.busy, transition._veil.modulate.a, paused, get_processed_tweens().size()])
		quit(1)
	)
	var frames: SpriteFrames = transition.WALK_FRAMES
	check(frames.get_frame_count(&"walk") == 6 and frames.get_frame_duration(&"walk", 0) == 0.5 and frames.get_animation_speed(&"walk") == 10.0, "六帧行走动画保留GIF的首帧50ms、其余100ms时序")
	transition._walker.frame_changed.connect(func(): animation_frames += 1)
	var machine: Control = shell.start_menu._machines[0]
	shell.start_menu._slot_buttons[0].pressed.emit()
	await process_frame
	check(transition.busy and shell.main_screen == null, "点击中央主机开始进大厅，完成前不建本局")
	shell._request_start_slot(1)
	await _verify_hub_arrival(shell, machine)
	check(shell.slot_progress.run.stage == "hub" and shell.main_screen == null, "空档转场进入局外书架")
	shell.slot_progress.profile.tutorial.skip_eligible_at_creation = true
	shell._skip_tutorial()
	shell._slot_progress_panel.next_run_seed = 1708
	shell._slot_progress_panel.refresh_tasks()
	var preview: Texture2D = shell._slot_progress_panel.monitor._screen_material.get_shader_parameter("picture")
	shell._slot_progress_panel.find_child("NewRunButton", true, false).pressed.emit()
	await process_frame
	if not transition.is_covered: await transition.covered
	check(transition._veil.modulate.a == 1.0 and transition._loading.visible, "常规PLAY在黑场加载本局")
	await create_timer(0.12).timeout
	check(animation_frames > 0 and transition.busy, "真实初始化与最短展示期间行走帧持续更新")
	if transition.busy: await transition.finished
	var main = shell.main_screen
	check(preview == Monitor.STAGE_PICTURES[main.maze_controller.run.current_pack()], "大厅 PLAY 预览和实际第一层相同")
	check(main != null and main.startup_complete and main.frame_budgeted_startup, "分帧初始化完成后才亮起游戏")
	check(shell.run_slots.selected_slot == 0 and not FileAccess.file_exists(shell.run_slots.get_slot_path(1)), "重复开始请求被屏蔽，不多建另一个档")
	check(not transition._veil.visible and not transition._loading.visible and not paused, "转场结束释放遮罩与输入，不改变暂停状态")
	check(not main._startup_runtime_snapshot.short_maze.is_empty(), "启动快照在迷宫初始化后捕获")
	print("Startup milliseconds: ", shell.last_startup_timings)
	main.set_world_view(main.WorldView.COLLECTION)
	check(not transition.busy, "战场与收藏保留上下移动，不触发黑场")
	await create_timer(main.VIEW_TWEEN_DURATION + main.VIEW_SETTLE_DURATION + 0.05).timeout
	main._on_escape_pause_menu_requested()
	check(paused and not transition.busy, "暂停弹窗保留原行为，不触发黑场")
	while main._escape_pause_menu.is_transitioning(): await process_frame
	main._on_escape_pause_menu_requested()
	while main._escape_pause_menu.is_transitioning(): await process_frame
	main._on_card_art_tuner_button_pressed()
	check(main.visible and transition.busy, "打开工具前保持旧界面，先淡出")
	await transition.finished
	check(shell.is_card_art_tuner_open() and not main.visible, "卡面调整器在黑场内创建后淡入")
	shell._card_art_tuner._on_back_button_pressed()
	await transition.finished
	check(main.visible and not shell.is_card_art_tuner_open(), "工具返回游戏也走黑场")
	var maze = main.maze_controller
	if not maze.hero.pending_talent_levels.is_empty():
		var id: String = maze.hero.get_pending_choices()[0]
		var talent_name: String = maze.rewards.config.talents[id].display_name
		var talent_button: Button
		for button: Button in maze._panel.find_children("*", "Button", true, false):
			if button.text.begins_with(talent_name):
				talent_button = button
				break
		check(talent_button != null, "真实初始天赋面板提供可选择按钮")
		if talent_button != null:
			talent_button.pressed.emit()
			check(not transition.busy and maze.hero.pending_talent_levels.is_empty(), "游戏内天赋选择立即提交，不触发黑场")
	check(maze.run.paths.size() == 3, "天赋选择后正常显示原三张路径候选")
	if maze.run.paths.size() == 3:
		var path_id: String = maze.run.paths[0].path_id
		maze._event_table.path_chosen.emit(path_id)
		check(not transition.busy and maze.run.selected_path.get("path_id", "") == path_id, "游戏内选择事件保留原演出，不触发黑场")
	await _test_battle_flow(shell)
	main._on_escape_pause_menu_requested()
	while main._escape_pause_menu.is_transitioning(): await process_frame
	main._escape_pause_menu.main_menu_requested.emit()
	await process_frame
	check(transition.busy and paused, "暂停中返回菜单仍能启动淡出")
	await transition.finished
	check(shell.main_screen == null and shell.start_menu.visible and not paused, "黑场中保存释放游戏，菜单淡入后恢复输入")
	await _verify_run_resume(shell, preview)
	var invalid_path: String = shell.run_slots.get_slot_path(1)
	var invalid_file := FileAccess.open(invalid_path, FileAccess.WRITE)
	invalid_file.store_string("{\"schema_version\":999}")
	invalid_file.close()
	shell.start_menu.refresh()
	shell.start_menu._slot_buttons[1].pressed.emit()
	await shell.start_menu._motion.finished
	shell.start_menu._slot_buttons[1].pressed.emit()
	await transition.finished
	check(shell.main_screen == null and shell.start_menu.visible and not shell.start_menu._status.text.is_empty(), "加载损坏存档后淡回菜单并显示错误，不滞留黑场")
	check(not transition.busy and FileAccess.get_file_as_string(invalid_path) == "{\"schema_version\":999}", "加载失败仍恢复输入并保留原存档")
	shell.queue_free()
	await process_frame
	print("Screen transition failures: ", failures)
	quit(1 if failures else 0)


func _verify_run_resume(shell: GameDisplay, preview: Texture2D) -> void:
	var transition: ScreenTransition = shell.screen_transition
	var machine: Control = shell.start_menu._machines[0]
	var material: ShaderMaterial = shell._crt_material
	var gpu := DisplayServer.get_name() != "headless"
	var capture := gpu and "--capture" in OS.get_cmdline_user_args()
	var loading_image: Image
	var signal_image: Image
	var loading_stayed_visible := true
	var saw_loading := false
	var saw_reveal := false
	var no_black_veil := true
	var button: Button = shell.start_menu._slot_buttons[0]
	var click_at := shell.render_container.get_global_transform_with_canvas() * button.get_global_transform_with_canvas() * (button.size * 0.5)
	for pressed: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = click_at
		click.pressed = pressed
		root.push_input(click, true)
	await process_frame
	while transition.busy:
		no_black_veil = no_black_veil and not transition._veil.visible
		var main := shell.main_screen
		var reveal: float = material.get_shader_parameter("resume_reveal")
		if is_instance_valid(main) and shell.start_menu.visible and reveal == 1.0:
			saw_loading = true
			var glass := Rect2(machine.position + Monitor.GLASS.position * machine.scale, Monitor.GLASS.size * machine.scale)
			loading_stayed_visible = loading_stayed_visible and not main.visible and machine.is_visible_in_tree()
			loading_stayed_visible = loading_stayed_visible and glass.encloses(Rect2(Vector2.ZERO, shell.design_canvas.size))
			loading_stayed_visible = loading_stayed_visible and machine._screen_material.get_shader_parameter("picture") == preview
			if gpu and loading_image == null:
				loading_image = await _frame_image()
		elif reveal < 1.0:
			saw_reveal = saw_reveal or (main.startup_complete and main.visible and not shell.start_menu.visible)
			if gpu and signal_image == null and reveal >= 0.44 and reveal <= 0.60:
				signal_image = await _frame_image()
		await process_frame
	check(saw_loading and loading_stayed_visible and no_black_veil, "续局初始化时当前关卡显像管覆盖画布，Main 隐藏，整屏黑幕未出现")
	check(saw_reveal and material.get_shader_parameter("resume_reveal") == 1.0, "正式存档恢复后才播放分段转场并稳定画面")
	check(material.get_shader_parameter("resume_palette") == 1.0 and not transition.busy, "显像稳定后全量锁色，释放输入")
	if gpu:
		var stable := await _frame_image()
		check(loading_image != null and _sampled_colors(loading_image).keys().any(func(hex: String): return Color(hex).g > 0.5 and Color(hex).g > Color(hex).r * 2.0), "实际加载帧仍然绘制森林绿叶")
		check(signal_image != null and _shows_staggered_frames(signal_image), "活动帧保留错位切片、关卡预览和先锁色的局内画面")
		var shader_rid := material.shader.get_rid()
		var seam_width: float = RenderingServer.shader_get_parameter_default(shader_rid, &"reveal_seam_width")
		var seam_saturation: float = RenderingServer.shader_get_parameter_default(shader_rid, &"reveal_seam_saturation")
		check(seam_width <= 0.03 and seam_saturation <= 0.25, "接缝限制为窄幅低饱和过渡")
		check(_sampled_colors(stable).size() >= 5 and _uses_resume_palette(stable), "实际整帧仅使用九色原始 RGB，包含卡牌、HUD 和边缘")
		if capture:
			loading_image.save_png(DIRECTORY.path_join("resume-loading.png"))
			if signal_image != null: signal_image.save_png(DIRECTORY.path_join("resume-signal.png"))
			stable.save_png(DIRECTORY.path_join("resume-nine-colors.png"))
	await create_timer(0.70).timeout
	check(material.get_shader_parameter("resume_palette") == 1.0, "显像稳定后先保持九色")
	await create_timer(0.55).timeout
	var amount: float = material.get_shader_parameter("resume_palette")
	check(amount > 0.35 and amount < 0.95, "约一秒后进入九色到原色的连续渐变")
	if capture:
		var blended := await _frame_image()
		blended.save_png(DIRECTORY.path_join("resume-blend.png"))
	await create_timer(0.85).timeout
	var has_crt := shell._preferences.crt_enabled and shell._preferences.crt_strength > 0.0
	check(material.get_shader_parameter("resume_palette") == 0.0 and shell._crt_layer.visible == has_crt, "恢复原色后整屏效果重新只按 CRT 设置显示")
	if gpu:
		var restored := await _frame_image()
		check(_sampled_colors(restored).size() > RESUME_COLORS.size(), "实际原色帧已恢复完整色阶")
		if capture: restored.save_png(DIRECTORY.path_join("resume-original.png"))
	shell.return_to_start_menu()


func _frame_image() -> Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _shows_staggered_frames(frame: Image) -> bool:
	var width := frame.get_width()
	var centers: Array[float] = []
	for band: int in 3:
		var y := int(frame.get_height() * float([0.14, 0.48, 0.83][band]))
		var incoming_span := 0
		for x: int in range(0, width, 6):
			var at := width - 1 - x if band == 1 else x
			if frame.get_pixel(at, y).to_html(false) not in RESUME_COLORS:
				break
			incoming_span += 6
		if incoming_span < width * 0.10 or incoming_span > width * 0.90: return false
		centers.append(width - incoming_span if band == 1 else incoming_span)
	var colors := _sampled_colors(frame)
	return centers.max() - centers.min() > width * 0.20 and not colors.has("d01946") and not colors.has("ffd569")


func _sampled_colors(frame: Image) -> Dictionary:
	var colors := {}
	for y: int in range(0, frame.get_height(), 17):
		for x: int in range(0, frame.get_width(), 17):
			colors[frame.get_pixel(x, y).to_html(false)] = true
	return colors


func _uses_resume_palette(frame: Image) -> bool:
	for color: String in _sampled_colors(frame):
		if color not in RESUME_COLORS: return false
	return true


func _verify_hub_arrival(shell: Control, machine: Control) -> void:
	var transition: ScreenTransition = shell.screen_transition
	var initial_x := machine.position.x
	var left: Control = shell.start_menu._machines[2]
	var right: Control = shell.start_menu._machines[1]
	var left_x := left.position.x
	var right_x := right.position.x
	var landing := Hub.RACK_POSITION + Hub.MONITOR_POSITION
	var stayed_visible := true
	var unobscured := true
	var moved_with_sides := false
	var revealed_before_flash := false
	var flashed_after_reveal := false
	var correct_sequence := true
	while transition.busy:
		stayed_visible = stayed_visible and machine.is_visible_in_tree()
		unobscured = unobscured and not transition._veil.visible and not shell.start_menu._shade.visible
		var flash: float = machine._screen_material.get_shader_parameter("power_on")
		if shell.start_menu.visible:
			moved_with_sides = moved_with_sides or (machine.position.x > initial_x and left.position.x < left_x and right.position.x > right_x)
			correct_sequence = correct_sequence and is_zero_approx(flash)
		else:
			var hub: Control = shell._slot_progress_panel
			var opacity: float = hub._shelf_art.modulate.a
			var signal_type: int = machine._screen_material.get_shader_parameter("signal_type")
			correct_sequence = correct_sequence and hub.monitor == machine and machine.global_position.is_equal_approx(landing)
			if opacity < 1.0:
				revealed_before_flash = revealed_before_flash or opacity > 0.0
				correct_sequence = correct_sequence and is_zero_approx(flash) and signal_type == Monitor.PictureSignal.SNOW
			elif flash > 0.0:
				flashed_after_reveal = true
		await process_frame
	check(moved_with_sides and stayed_visible and unobscured, "侧机退出时原中央主机持续可见，选档和大厅均无遮挡幕")
	check(correct_sequence and revealed_before_flash and flashed_after_reveal, "原主机落位后书架先显现，再由显像管切换信号")
	check(machine._screen_material.get_shader_parameter("signal_type") == Monitor.PictureSignal.STAGE and shell.start_menu._machines[0] != machine, "大厅沿用原显像管，选档位置已有可返用的主机")


func _test_battle_flow(shell: Control) -> void:
	var main = shell.main_screen
	var maze = main.maze_controller
	maze.new_run(maze.run.rng.seed)
	if not maze.choose_talent("sentry_guard"):
		check(false, "真实战斗初始化天赋")
		return
	var owned: OwnedCard = main.owned_card_collection.find_first_by_definition(load("res://resources/cards/musketeer.tres"))
	owned.apply_permanent_growth(OwnedCard.STAT_BASE_VALUE, 100.0)
	owned.apply_permanent_growth(OwnedCard.STAT_MAX_HEALTH, 300.0)
	main.front_row.add_squad(SquadData.from_owned_card(owned), 0)
	for round_index: int in 2:
		if not maze.select_path(maze.run.paths[0].path_id) or not maze.complete_event(false):
			check(false, "真实战斗前事件推进")
			return
		check(not shell.screen_transition.busy, "游戏内事件结束沿用原流程，不触发黑场")
	if maze.run.get_round_kind() == "shop":
		if not maze.select_path(maze.run.paths[0].path_id) or not maze.leave_shop():
			check(false, "真实战斗前商店推进")
			return
	if not maze.select_path(maze.run.paths[0].path_id):
		check(false, "真实战斗前遭遇推进")
		return
	check(not shell.screen_transition.busy, "游戏内商店和遭遇切换不触发黑场")
	main.battle_controller.use_projectile_timing = false
	check(main.start_battle(1707, false) and not shell.screen_transition.busy, "游戏内开战直接进入真实战斗，不触发黑场")
	var batches := 0
	while main.battle_controller.is_running() and batches < 1200:
		main.battle_controller.resolve_next_batch()
		batches += 1
	check(main.battle_controller.current_result == BattleController.Result.PLAYER_VICTORY, "正式控制器完成真实战斗")
	var result_wait := create_timer(5.0)
	while main.current_phase == main.GamePhase.BATTLE and not is_instance_valid(main.battle_reward_chest) and result_wait.time_left > 0.0:
		await process_frame
	if is_instance_valid(main.battle_reward_chest):
		main.battle_reward_chest.opened.emit()
	await process_frame
	check(not shell.screen_transition.busy and main.current_phase == main.GamePhase.RESULT and maze.run.step == ShortMazeRunState.Step.BATTLE_RESULT, "游戏内战斗结束正常结算，不触发黑场")
	main.continue_next_level_button.pressed.emit()
	check(not shell.screen_transition.busy and maze.run.day == 2, "游戏内进入下一天直接推进一次，不触发黑场")


func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: " + message)
