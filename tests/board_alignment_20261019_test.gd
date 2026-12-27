extends "res://tests/board_revision_20261019_test.gd"

const ALIGN_SAVE := "/private/tmp/project-card-board-alignment-save.json"
const TALENT_BOARD := preload("res://scripts/ui/event_card_table.gd")


func _initialize() -> void:
	create_timer(60).timeout.connect(func(): push_error("原稿英雄点击验证超时"); quit(2))
	_run.call_deferred()


func capture_alignment(label: String) -> Image:
	await RenderingServer.frame_post_draw
	var result: Image = shell.internal_viewport.get_texture().get_image()
	if "--capture-alignment" in OS.get_cmdline_user_args():
		result.save_png("/private/tmp/project-card-alignment-%s.png" % label)
	return result


func press_key(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame


func click_talent(id: String, level: int) -> bool:
	check(not maze.hero.pending_talent_levels.is_empty() and maze.hero.pending_talent_levels[0] == level, "%d级正式选择队列已就绪" % level)
	check(main.current_world_view == main.WorldView.BATTLEFIELDS and not main._tabletop_panels_parked, "%d级天赋面板在上半视角且没有收起" % level)
	if not is_instance_valid(maze._detail_body):
		check(false, "%d级正式天赋正文存在" % level)
		return false
	var board: Control = maze._detail_body.get_parent().get_parent()
	check(board.get_script() == TALENT_BOARD and board.is_visible_in_tree(), "%d级使用正式事件纸面天赋面板" % level)
	if board.get_script() != TALENT_BOARD: return false
	# 正常等待逐字及全部按钮入场，不能把尚在演出的第一次点击误算成选择。
	var deadline := Time.get_ticks_msec() + 12000
	while is_instance_valid(board) and not board.gamepad_options_ready() and Time.get_ticks_msec() < deadline:
		await process_frame
	check(is_instance_valid(board) and board.gamepad_options_ready(), "%d级逐字与按钮入场已结束" % level)
	if not is_instance_valid(board) or not board.gamepad_options_ready(): return false
	var title: String = maze.rewards.config.talents[id].display_name
	var button: Button
	for child: Button in maze._detail_body.find_children("*", "Button", true, false):
		if child.text.begins_with(title + "　"):
			button = child
			break
	check(is_instance_valid(button), "%d级正式面板包含「%s」按钮" % [level, title])
	if not is_instance_valid(button): return false
	var paper := board.get_node("EventDescription") as ScrollContainer
	paper.ensure_control_visible(button)
	await process_frame
	check(not button.disabled and is_equal_approx(button.modulate.a, 1.0), "「%s」已完成入场且允许点击" % title)
	var visible_part := button.get_global_rect().intersection(paper.get_global_rect())
	check(visible_part.has_area() and Rect2(0, 0, 1280, 720).encloses(visible_part), "「%s」在正式滚动纸面及当前视口内" % title)
	await move_pointer(visible_part.get_center())
	check(shell.internal_viewport.gui_get_hovered_control() == button, "原生鼠标实际命中「%s」按钮" % title)
	# 不发射pressed信号、不调用choose_talent；沿正式显示壳按下/抬起鼠标。
	await press_pointer(true)
	await press_pointer(false)
	await process_frame
	var selected: bool = maze.hero.selected_talents.get(str(level)) == id
	check(selected, "真实点击提交%d级「%s」" % [level, title])
	check(title in main.player_avatar_button.tooltip_text, "选择后头像详情立即显示「%s」" % title)
	return selected


func verify_talents() -> void:
	maze.new_run(20261019)
	var hud: Control = maze._status
	check(maze.hero.selected_talents.is_empty(), "新局没有提前选定英雄天赋")
	check(hud._hero_panel.size == Vector2(185, 168), "右侧仅保留185×168的英雄祭坛技能区")
	var plinth: Control = hud._hero_panel.get_node("HeroRitualMapPlinth")
	check(plinth._model.get_node_or_null("MapFunctionAreaDressing/DaisRelief") is MeshInstance3D, "英雄区使用真实圆盘与断柱模型")
	check(maze.hero.grant_experience("alignment_real_progression", 12), "真实经验系统解锁本阶段1级和4级天赋")
	maze.refresh()
	await process_frame
	var chosen_names: Array[String] = []
	var chosen_ids: Array[String] = []
	for index: int in 2:
		var id: String = maze.hero.get_pending_choices()[0]
		chosen_ids.append(id)
		chosen_names.append(maze.rewards.config.talents[id].display_name)
		if not await click_talent(id, [1, 4][index]): return
	for talent_name: String in chosen_names:
		check(talent_name in main.player_avatar_button.tooltip_text, "英雄悬停包含全部已选天赋")
	main.set_world_view(main.WorldView.COLLECTION, false)
	check(not maze.hero.selected_talents.has("7") and not maze.hero.selected_talents.has("10"), "未达到的7级和10级仍没有天赋选择")
	await move_pointer(main.player_avatar_button.get_global_rect().get_center())
	await create_timer(0.8).timeout
	check(shell.internal_viewport.gui_get_hovered_control() == main.player_avatar_button, "英雄头像仍可原生悬停查看成长和天赋")
	await capture_alignment("hero_hover")
	check(main.save_run_to_path(ALIGN_SAVE) == OK and main.load_run_from_path(ALIGN_SAVE), "本阶段已选天赋可真实磁盘保存和恢复")
	for index: int in 2:
		check(maze.hero.selected_talents.get(str([1, 4][index])) == chosen_ids[index] and chosen_names[index] in main.player_avatar_button.tooltip_text, "读档恢复已选天赋和头像详情")


func verify_firmament_talent() -> void:
	# 复用已通过真实选择及读档的4级英雄，仅按正式曲线补齐到7级所需经验。
	var target: int = maze.rewards.config.experience.level_thresholds[6]
	check(maze.hero.grant_experience("alignment_firmament_progression", target - maze.hero.experience), "正式经验曲线触发七级天赋选择")
	main.set_world_view(main.WorldView.BATTLEFIELDS, false)
	maze.refresh()
	await process_frame
	if not await click_talent("firmament_blessing", 7): return
	check(maze.hero.has_talent("firmament_blessing") and maze.hero.pending_talent_levels.is_empty(), "七级至高天通过UI选中且没有重复待选项")
	check(maze._status._hero_panel.tooltip_text.contains("至高天"), "选择至高天后右侧祭坛显示对应技能提示")
	check(main.save_run_to_path(ALIGN_SAVE) == OK and main.load_run_from_path(ALIGN_SAVE), "UI选择的至高天经过真实磁盘保存与恢复")
	check(maze.hero.has_talent("firmament_blessing") and main.player_avatar_button.tooltip_text.contains("至高天"), "读档保留至高天及头像详情")
	await capture_alignment("firmament_selected")


func verify_search_and_pixels() -> void:
	main.set_world_view(main.WorldView.COLLECTION, false)
	await move_pointer(Vector2(700, 300))
	await create_timer(0.1).timeout
	var image := await capture_alignment("collection")
	var texture: Image = main.search_filter_art.texture.get_image()
	var checked := 0
	var exact := true
	# 用真实渲染结果和旧图左右边缘逐像素比较，避免缩窄时拉坏图标。
	for x: int in 33:
		var source_x := x if x < 17 else 96 + x - 17
		var target_x := x if x < 17 else 67 + x - 17
		for y: int in range(10, 24):
			var color := texture.get_pixel(source_x, y)
			if color.a < 1.0: continue
			checked += 1
			exact = exact and image.get_pixel(908 + target_x, 357 + y).is_equal_approx(color)
	check(checked > 200 and exact, "83像素搜索框两侧边框图标与旧素材原像素完全一致")
	await _click(main.search_edit)
	check(shell.internal_viewport.gui_get_focus_owner() == main.search_edit, "新位置输入区获得真实键盘焦点")
	for character: String in ["火", "枪"]:
		var event := InputEventKey.new()
		event.unicode = character.unicode_at(0)
		event.pressed = true
		root.push_input(event, true)
	await process_frame
	await _click(main.search_button)
	check(main.search_query == "火枪" and not main._get_collection_card_slots().is_empty(), "缩窄搜索框仍可真实输入并搜索拥有卡牌")
	await _click(main.clear_search_button)
	check(main.search_query.is_empty() and main.search_edit.text.is_empty(), "右侧清空按钮移动后实际可点")
	var first_slot: Control = main._get_collection_card_slots()[0]
	check(first_slot.get_child(0).global_position.is_equal_approx(Vector2(246, 387)), "首张实际卡面含内部留白后对齐原稿(266,777)")
	await capture_alignment("collection_cards")


func verify_esc_volume() -> void:
	var slider: HSlider = main.battle_volume_slider
	check(not slider.is_visible_in_tree() and main.get_node("WorldContent/PlayerBoardSection").get_node_or_null("BattleVolumeSlider") == null, "音量仅位于Esc菜单内")
	await press_key(KEY_ESCAPE)
	check(paused and slider.is_visible_in_tree(), "Esc暂停后显示实际音量滑条")
	var old: float = slider.value
	await move_pointer(slider.get_global_rect().position + Vector2(slider.size.x * 0.8, slider.size.y * 0.5))
	await press_pointer(true)
	await press_pointer(false)
	check(slider.value > old and is_equal_approx(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index("Master")), slider.value / 100.0), "暂停时真实鼠标调整音量并写入音频总线")
	await capture_alignment("esc_volume")
	await press_key(KEY_ESCAPE)
	check(not paused and not slider.is_visible_in_tree(), "关闭Esc恢复游戏并隐藏音量")


func _run() -> void:
	shell = DISPLAY.instantiate()
	shell.run_slots.directory = "/private/tmp/project-card-board-alignment-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(shell.run_slots.directory)
	main = shell.get_node("RenderContainer/InternalViewport/DesignCanvas/Main")
	main.run_save_path = ALIGN_SAVE
	main.initialize_maze_run_on_ready = false
	root.add_child(shell)
	if "--2k" in OS.get_cmdline_user_args(): shell.apply_display_mode(shell.DisplayMode.WINDOW_2K)
	await process_frame
	maze = main.maze_controller
	if "--hero-only" in OS.get_cmdline_user_args():
		# 仅验本次替换的英雄祭坛与天赋链；其余旧布局断言仍由默认完整入口报告。
		await verify_talents()
		if failures == 0: await verify_firmament_talent()
	else:
		_deal("loose_coins")
		await create_timer(0.55).timeout
		var frame: Control = main.world_content.get_node("BattlefieldWoodPad")
		check(frame.position == Vector2(189, -3) and frame.size == Vector2(902, 739), "主棋盘原生大小，顶部三像素位于世界外")
		await capture_alignment("battlefields")
		await verify_search_and_pixels()
		await verify_resource_drag()
		await verify_esc_volume()
		main.set_world_view(main.WorldView.BATTLEFIELDS, false)
		await verify_talents()
	paused = false
	shell.queue_free()
	await process_frame
	DirAccess.remove_absolute(ALIGN_SAVE)
	print("原稿位置与交互：%d项检查，%d失败" % [assertions, failures])
	quit(1 if failures else 0)
