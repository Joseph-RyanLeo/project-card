extends "res://tests/sentry_visible_board_input_20261026_test.gd"

func capture(label: String) -> void:
	if "--capture" not in OS.get_cmdline_user_args(): return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("/private/tmp/pc11-" + label + ".png") == OK, "保存实机画面 " + label)

func _run() -> void:
	shell = DISPLAY.instantiate()
	shell.run_slots.directory = "/private/tmp/project-card-sentry-drawer-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(shell.run_slots.directory)
	main = shell.get_node("RenderContainer/InternalViewport/DesignCanvas/Main")
	main.run_save_path = "/private/tmp/pc11-drawer.json"
	root.add_child(shell)
	shell.apply_display_mode(shell.DisplayMode.WINDOW_720P)
	await create_timer(0.5).timeout
	var maze: ShortMazeController = main.maze_controller
	maze.new_run(1707)
	check(maze.choose_talent("sentry_guard"), "日初产生库存哨位")
	check(not main.spell_preparation_tray.visible, "选路时法术抽屉收起")
	maze.run.round_index = ShortMazeRunState.ROUND_KINDS.find("battle")
	maze.run.paths.clear()
	maze._generate_paths()
	check(maze.select_path(maze.run.paths[0].path_id), "进入正式备战后才可放置哨位")
	main.set_world_view(main.WorldView.COLLECTION, false)
	await create_timer(main.SIDE_TRAY_SLIDE_SECONDS + 0.05).timeout
	var tray: Control = main.spell_preparation_tray
	for panel: Control in [tray, main.enemy_spell_preparation_tray]:
		var bottom := 302 if panel.enemy_display else 254
		for scroll: ScrollContainer in panel._scrolls:
			check(scroll.position.y + scroll.size.y == bottom, "裁切边界与左右槽底一致")
		check(panel._is_inside_drop_area(Vector2(100, bottom - 1)) and not panel._is_inside_drop_area(Vector2(100, bottom)), "法术仅可落入槽内")
	var id: String = maze.stock[0].instance_id
	await park_panels()
	await place(id, zone_center("spells"), "点按")
	if not check(maze._sentry_views.has("spells"), "库存点按部署到法术区"):
		await close_game()
		return
	await move(Vector2(600, 350))
	await create_timer(0.2).timeout
	var origin := view_for(id).position
	check(origin.is_equal_approx(Vector2(78, 259)), "默认居中落在实心底栏 %.9f, %.9f" % [origin.x, origin.y])
	check(view_for(id).size.is_equal_approx(Vector2(44, 49)), "命中框保持原尺寸 %s" % view_for(id).size)
	await capture("default")
	main.set_world_view(main.WorldView.BATTLEFIELDS, false)
	await process_frame
	check(view_for(id).global_position == tray.global_position + origin, "切换战场跟随抽屉")
	await capture("battle")
	main.set_world_view(main.WorldView.COLLECTION, false)
	root.size = Vector2i(960, 600)
	await create_timer(0.35).timeout
	for gesture: String in ["长按", "点按"]:
		var center := Vector2(45 if gesture == "长按" else 146, 298)
		await place(id, tray.get_global_transform_with_canvas() * center, gesture)
		var custom := view_for(id).position
		check(absf(custom.x + 22 - center.x) < 3 and custom != origin, gesture + "在法术区内手动移动")
		maze.refresh()
		check(view_for(id).position == custom, "刷新保留局部坐标")
	await move(Vector2(600, 350))
	await capture("custom")
	var saved := view_for(id).position
	check(main.load_run_from_path(main.run_save_path) and view_for(id).position == saved, "自动保存后读档保留手动位置")
	check(maze.recall_sentry("spells") and maze.deploy_sentry(id, "spells") and view_for(id).position == saved, "回收再部署保留手动位置")
	var invalid := maze.capture_state()
	invalid.deployed[0].spell_position = [0, 276]
	check(not maze.validate_state(invalid), "拒绝超出抽屉的手动坐标")
	main.set_world_view(main.WorldView.COLLECTION, false)
	await process_frame
	await park_panels()
	await place(id, zone_center("stock"), "点按")
	check(maze.deployed.is_empty() and maze.stock[0].has("stock_position"), "手动回收保留库存坐标")
	check(maze.deploy_sentry(id, "spells") and view_for(id).position == saved, "库存摆位不会覆盖法术区坐标")
	main.current_phase = main.GamePhase.BATTLE
	check(not maze.drop_sentry_at(id, zone_center("spells")), "战斗禁止调整")
	await close_game()
