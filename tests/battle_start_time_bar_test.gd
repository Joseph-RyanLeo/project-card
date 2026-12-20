extends "res://tests/board_ui_fixes_20261019_test.gd"

const START_SAVE := "/private/tmp/project-card-start-time-save.json"


func capture_start(label: String) -> Image:
	await RenderingServer.frame_post_draw
	var image: Image = shell.internal_viewport.get_texture().get_image()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--gauge-dir="):
			var path := arg.trim_prefix("--gauge-dir=")
			DirAccess.make_dir_recursive_absolute(path)
			check(image.save_png(path.path_join(label + ".png")) == OK, "保存渲染图 " + label)
	return image


func verify_bar_pixels(ratio: float, label: String) -> Image:
	var bar: Control = main.battle_time_bar
	var image := await capture_start(label)
	var origin := Vector2i(bar.global_position)
	var expected := 383.0 * ratio
	# 在主画布上量双管中轴。液体的红或绿通道强于蓝色，风雾里的青蓝亮点不会计入长度。
	for side: int in [-1, 1]:
		var width := 0
		var gaps := 0
		for x: int in 383:
			var column := 419 - x if side < 0 else 478 + x
			var color := image.get_pixelv(origin + Vector2i(column, 7))
			if maxf(color.r, color.g) > maxf(0.45, color.b + 0.03):
				if width != x: gaps += 1
				width += 1
		check(absf(width - expected) <= 1.0 and gaps == 0, "%s 侧%d 从中央连续填充，宽度 %d / %.2f" % [label, side, width, expected])
	check(bar.size == Vector2(897, 16) and bar.position == Vector2(191, 347), "保持原稿尺寸和世界锚点")
	check(image.get_pixelv(origin + Vector2i(449, 8)).g < 0.45, "底座中央保留素面珐琅 · " + label)
	return image


func verify_storm() -> void:
	var battle: BattleController = main.battle_controller
	var bar: Control = main.battle_time_bar
	# 只停止自动步进；双方休眠，按指定的战斗时刻推进正式控制器。
	battle.set_process(false)
	for state: BattleSquadState in battle.get_all_states():
		state.apply_sleep(&"gauge_test", battle.fatigue_start_seconds + 2.0)
	var origin := Vector2i(bar.global_position)
	var peak := 0.0
	for target: float in [15.0, 30.0, 45.0, 54.0, 54.5, 59.68]:
		battle.advance_time(target - battle.elapsed_seconds)
		await process_frame
		var frame := await verify_bar_pixels(1.0 - target / 60.0, "battle_%.2f" % target)
		var center := frame.get_pixelv(origin + Vector2i(407, 7))
		if target == 30.0: check(center.r > 0.8 and center.g > 0.62 and center.b < 0.4, "半程金黄")
		if target == 45.0: check(center.r > 0.8 and center.g < 0.55 and center.b < 0.3, "四分之一橙红")
		if target == 54.0: peak = center.r
		if target == 54.5:
			check(center.g < 0.28 and peak - center.r > 0.06 and peak - center.r < 0.32, "深红液面小幅脉动")
	check(is_instance_valid(main._fatigue_storm_visual) and bar._storm_flash == 0.0, "风带先行，尚未红闪")
	var health := battle.player_states[0].current_health
	battle.advance_time(60.0 - battle.elapsed_seconds)
	await process_frame
	check(bar.remaining_ratio == 0.0 and bar._storm_flash == 1.0 and battle.player_states[0].current_health < health,
		"第一跳伤害在空管中触发红闪")
	var flash := await capture_start("storm_hit")
	var point := origin + Vector2i(215, 7)
	var hot := flash.get_pixelv(point)
	check(hot.r > 0.8 and hot.g < 0.65, "首跳红闪覆盖管身")
	main.set_special_spell_pause_requested(true)
	await create_timer(0.12).timeout
	var frozen := await capture_start("storm_paused")
	check(frozen.get_pixelv(point) == hot and bar._storm_flash == 1.0, "暂停锁定首跳红闪")
	main.set_special_spell_pause_requested(false)
	battle.advance_time(0.14)
	await process_frame
	var fading := await capture_start("storm_fading")
	check(is_equal_approx(bar._storm_flash, 0.5) and fading.get_pixelv(point).r < hot.r, "0.14战斗秒后闪光衰减一半")
	battle.advance_time(0.14)
	await process_frame
	await verify_bar_pixels(0.0, "storm_clear")
	battle.advance_time(1.2)
	await process_frame
	check(bar._storm_flash == 0.0, "后续风暴伤害不重复点亮液柱")
	await verify_bar_pixels(0.0, "storm_mist")


func verify_button_motion() -> void:
	var button: Button = main.start_battle_button
	check(button.global_position == Vector2(999, 674) and button.size == Vector2(83, 29), "按钮原生83×29严格对应原稿(1019,674)扣20")
	var rect := button.get_global_rect()
	var visual: Control = button.get_node("ButtonVisual")
	await move_pointer(Vector2(950, 660))
	await move_pointer(rect.get_center())
	var offsets: Dictionary = {}
	for index: int in 12:
		await process_frame
		offsets[visual.position] = true
		check(button.get_global_rect() == rect, "指向颤抖不移动原生点击范围")
	check(offsets.size() > 2 and not offsets.has(Vector2(2, 0)), "指向时显示层按原生像素轻微颤抖")
	await press_pointer(true)
	await create_timer(0.12).timeout
	check(main.current_phase == main.GamePhase.PREPARE and is_equal_approx(button.press_depth, 3), "按住时压入3像素，尚未释放开战")
	check(visual.position == Vector2.ZERO, "按住时停止颤抖，左右下框不漂移")
	var held := await capture_start("pressed")
	var source: Image = button.ART.get_image()
	var errors := 0
	var shifted := 0
	for y: int in source.get_height():
		for x: int in source.get_width():
			var original := source.get_pixel(x, y)
			var screen_color := held.get_pixelv(Vector2i(rect.position) + Vector2i(x, y))
			if original == Color.BLACK and y > 0:
				if not screen_color.is_equal_approx(Color.BLACK): errors += 1
			elif original.a > 0.0 and y >= 3 and x < 26:
				var shifted_color := source.get_pixel(x, y - 3)
				if shifted_color.a > 0 and shifted_color != Color.BLACK:
					shifted += 1
					if not screen_color.is_equal_approx(shifted_color): errors += 1
	check(shifted > 200 and errors == 0, "真实按住画面中图案下沉，左右下方黑框遮挡重合像素")
	check(button.get_node("ButtonVisual/ButtonCaption").position.y == 3, "开始战斗文字与按钮图案同步下沉")
	await move_pointer(Vector2(950, 660), true)
	await press_pointer(false)
	await create_timer(0.15).timeout
	check(main.current_phase == main.GamePhase.PREPARE and button.press_depth == 0, "拖出松开不误开战，按压正常回弹")
	check(visual.position == Vector2.ZERO, "鼠标离开后颤抖归位")
	var normal := await capture_start("normal")
	var normal_errors := 0
	for y: int in source.get_height():
		for x: int in 26:
			var color := source.get_pixel(x, y)
			if color.a == 1 and not normal.get_pixelv(Vector2i(rect.position) + Vector2i(x, y)).is_equal_approx(color):
				normal_errors += 1
	check(normal_errors == 0, "正常按钮图案保留原始像素和原稿位置")


func _run() -> void:
	create_timer(30.0).timeout.connect(func(): push_error("疲劳计专项超时"); quit(2))
	shell = DISPLAY.instantiate()
	main = shell.get_node("RenderContainer/InternalViewport/DesignCanvas/Main")
	main.run_save_path = START_SAVE
	root.add_child(shell)
	shell.apply_display_mode(shell.DisplayMode.WINDOW_2K if "--2k" in OS.get_cmdline_user_args() else shell.DisplayMode.WINDOW_720P)
	await process_frame
	maze = main.maze_controller
	maze.new_run(20261220)
	check(maze.choose_talent("sentry_guard"), "选择初始天赋")
	# 当前首日只有两轮事件，选择敌方后中线完全露出。
	for event: int in 2:
		check(maze.select_path(maze.run.paths[0].path_id) and maze.complete_event(false, true), "完成首日事件")
	check(maze.select_path(maze.run.paths[0].path_id), "选择真实敌方遭遇进入战前准备")
	main.set_world_view(main.WorldView.BATTLEFIELDS, false)
	await create_timer(0.4).timeout
	check(main.battle_time_bar.remaining_ratio == 1, "默认准备阶段的实际进度为满")
	await verify_bar_pixels(1.0, "default_full")
	var owned: OwnedCard = main.owned_card_collection.find_first_by_definition(load("res://resources/cards/musketeer.tres"))
	owned.apply_permanent_growth(OwnedCard.STAT_MAX_HEALTH, 300)
	owned.apply_permanent_growth(OwnedCard.STAT_BASE_VALUE, 20)
	main.front_row.add_squad(SquadData.from_owned_card(owned), 0)
	await process_frame
	await verify_button_motion()
	await move_pointer(main.start_battle_button.get_global_rect().get_center())
	await press_pointer(true)
	await create_timer(0.08).timeout
	await press_pointer(false)
	if main.current_phase != main.GamePhase.BATTLE:
		await main.battle_controller.battle_initialized
	check(main.current_phase == main.GamePhase.BATTLE, "真实点击松开后沿用正式开战流程")
	check(main.battle_controller.elapsed_seconds == 0 and main.battle_controller.fatigue_start_seconds == 60.0
		and main.battle_time_bar.remaining_ratio == 1, "开场演出从0秒、60秒满条开始")
	# 自动演出仍使用实际控制器；暂停只为固定截图时刻，不伪造战斗数据。
	main.set_special_spell_pause_requested(true)
	var start := await verify_bar_pixels(1.0, "battle_start")
	var tint := start.get_pixelv(Vector2i(main.battle_time_bar.global_position) + Vector2i(407, 7))
	check(tint.r < 0.3 and tint.g > 0.70 and tint.b > 0.45, "开场青绿")
	main.set_special_spell_pause_requested(false)
	await create_timer(1.8).timeout
	main.set_special_spell_pause_requested(true)
	var ratio: float = clampf(1.0 - main.battle_controller.elapsed_seconds / main.battle_controller.fatigue_start_seconds, 0, 1)
	check(ratio < 1 and ratio > 0 and is_equal_approx(main.battle_time_bar.remaining_ratio, ratio), "实际战斗时间推进后从满格减少")
	await verify_bar_pixels(ratio, "battle_progress")
	main.set_special_spell_pause_requested(false)
	await verify_storm()
	await resolve_real_battle()
	check(main.current_phase == main.GamePhase.RESULT and main.battle_time_bar.is_visible_in_tree(), "真实结算后时间条仍持续显示")
	await _click(main.get_node("%ViewResultBattlefieldButton"))
	await capture_start("return_to_result")
	await _click(main.battle_time_bar.return_button)
	check(main.battle_result_panel.visible and not main.battle_time_bar.return_button.visible, "时间条按钮返回结算")
	check(maze.continue_after_battle(true), "完成结算进入下一天")
	check(main.battle_time_bar.remaining_ratio == 1, "下一天准备时恢复完整满条")
	await verify_bar_pixels(1.0, "next_day")
	check(main.save_run_to_path(START_SAVE) == OK and main.load_run_from_path(START_SAVE), "实际存读档仍正常")
	await create_timer(1.0).timeout # 等待上一场已发出的可视弹道退场，避免遮住读档后的槽位截图
	await verify_bar_pixels(1.0, "load_prepare")
	paused = false
	shell.queue_free()
	await create_timer(0.12).timeout # 留出音频线程释放最后一批播放实例的时间
	DirAccess.remove_absolute(START_SAVE)
	print("开始按钮与满格时间条：%d项检查，%d失败" % [assertions, failures])
	quit(1 if failures else 0)
