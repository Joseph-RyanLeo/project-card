extends "res://tests/event_cards_test.gd"

const Decor = preload("res://scripts/data/event_decor.gd")
const Run = preload("res://scripts/data/short_maze_run_state.gd")


func _shot(tag: String) -> void:
	if DisplayServer.get_name() == "headless" or not "--capture" in OS.get_cmdline_user_args(): return
	for i in 4: await RenderingServer.frame_post_draw
	shell.internal_viewport.get_texture().get_image().save_png("/private/tmp/table-light-" + tag + ".png")


func _run() -> void:
	Decor._loaded = true
	Decor._cache = {}
	shell = DISPLAY.instantiate()
	shell.run_slots.directory = "/private/tmp/table-light-slots-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(shell.run_slots.directory)
	main = shell.get_node("RenderContainer/InternalViewport/DesignCanvas/Main")
	main.run_save_path = "/private/tmp/table-light-%d.json" % OS.get_process_id()
	root.add_child(shell)
	main.battle_audio_service.get_node("BackgroundMusicPlayer").stop() # 静音截图不保留背景音乐流
	shell.apply_display_mode(shell.DisplayMode.WINDOW_720P)
	await process_frame
	maze = main.maze_controller
	var world = main.world_content.get_node("WoodWorld")
	maze.new_run(1)
	maze.choose_talent("sentry_guard")
	await create_timer(1.15).timeout
	var saved := maze.capture_state()
	var tray: Control = maze._event_table._board.get_node("TableTray")
	var book: Control = main._collection_book
	var sky: Color = world._sky.ambient_light_color
	check(world._pack == Run.MINE and sky.b > sky.r and not world.torches[0].visible, "矿洞上午湖蓝天光，矿灯尚未点亮")
	for torch: OmniLight3D in book._scene_torches:
		check(torch.visible and not torch.shadow_enabled and torch.light_energy == 0.0, "书册火光在白天保持零能量，不切换着色程序")
	check(world.sun.shadow_enabled and world.sun.basis.z.z < 0, "战场主灯开启投影并照向下沿")
	check(tray._shadow.position.x > 0 and not tray.clip_contents, "晨光投影向右且不裁切")
	check(tray._shadow.size == tray.size and tray._shadow.texture == tray.texture, "托盘阴影沿用同尺寸轮廓")
	await _shot("dawn")
	main.set_world_view(main.WorldView.COLLECTION, false)
	await _shot("book")
	var card := main.collection_card_row.find_children("*", "CardView", true, false)[0] as CardView
	var dawn := card.art_content.modulate
	check(dawn == world.card_tint and dawn.b > dawn.r and dawn.r > 0.8, "收藏插画轻混矿洞天光")
	check(card.card_frame.modulate == dawn and card.name_label.modulate == Color.WHITE and card.value_label.modulate == Color.WHITE, "边框随光，标题和数值保留原色")
	var top: EventCardView = maze._event_table._deck_top
	check(top._paper_tint == dawn and top.material == world.tarot_gold and top.modulate == Color.WHITE, "事件正面预备纸色，塔罗牌背只用专属材质受光")
	check(book._shadow.position == tray._shadow.position and book._shadow.size == book._screen.size, "书落平后与托盘投影同向且轮廓完整")
	world.set_period(Run.Period.NOON, false)
	await _shot("noon")
	check(world.sun.basis.z.z < 0 and world.sun.light_energy < 0.45, "矿脉正午有斜光且亮度受限")
	world.set_period(Run.Period.SUNSET, false)
	await _shot("sunset")
	check(book._shadow.position.x < 0 and book._shadow.position == tray._shadow.position, "日落两处投影同步转向")
	main.set_world_view(main.WorldView.BATTLEFIELDS, false)
	world.set_period(Run.Period.NIGHT, false)
	world.set_process(false)
	world._fire_time = 0.0
	world._draw_light()
	check(card.art_content.modulate == world.card_tint and world.card_tint.r < dawn.r, "切到夜间已有收藏卡同步变暗")
	check(top._paper_tint == world.card_tint, "事件牌翻开前同步到夜间纸色")
	check(world._embers.get_viewport() == shell.internal_viewport and world._embers.get_canvas_layer_node().layer > 0, "主视口独立火星层")
	check(world._sky.ambient_light_color == world.LIGHTS[Run.MINE][3][0] and not world.sun.visible, "矿脉夜间使用更暗的靛蓝天光")
	check(book._scene_sun.visible and not book._scene_sun.shadow_enabled and book._scene_sun.light_energy == 0.0
		and book._scene_torches[0].light_energy > 0.0, "夜间书册日光归零，火光按桌面曲线点亮")
	await _shot("night")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var lit: Image = shell.internal_viewport.get_texture().get_image()
		world._embers.hide()
		await RenderingServer.frame_post_draw
		var bare: Image = shell.internal_viewport.get_texture().get_image()
		for point in [Vector2i(62,42), Vector2i(241,76)]:
			check(lit.get_pixelv(point).r > bare.get_pixelv(point).r + 0.08, "火星盖过人物与托盘 %s" % point)
		world._embers.show()
	world.set_process(true)
	shell.apply_display_mode(shell.DisplayMode.WINDOW_1080P)
	main.set_world_view(main.WorldView.COLLECTION, true)
	await create_timer(0.95).timeout
	await _shot("night-book")
	check(world._embers.get_global_transform_with_canvas().origin == Vector2.ZERO, "滚屏不移动火星")
	check(maze.run.rng.state == int(saved.run.rng_state), "切视角与光照不消耗局内随机数")
	Decor._cache = Decor.read(Decor.FORMAL).groups
	maze.new_run(2)
	maze.choose_talent("sentry_guard")
	await create_timer(1.2).timeout
	check(world._pack == Run.FOREST and not world.torches[0].visible, "新局立即切换森林日照")
	world.set_period(Run.Period.NOON, false)
	await _shot("forest")
	maze.run.day = Run.DAYS + 1
	maze.refresh()
	check(world._pack == Run.TOMB and world._sky.ambient_light_color.g > world._sky.ambient_light_color.r, "跨层立即切换墓穴光")
	await create_timer(1.1).timeout
	await _shot("tomb")
	maze.run.round_index = 2
	maze.run.step = Run.Step.EVENT
	maze.enter_selected_shop()
	await create_timer(0.7).timeout
	var shop: Control = main._shop_board_view._background
	check(shop.is_visible_in_tree() and shop._shadow.position == world.shadow_offset(), "商店和事件板共用灯光投影")
	await _shot("shop")
	main._open_shop_card_services()
	await create_timer(1.1).timeout
	check(shop._shadow.texture == shop.texture and shop.find_children("ContactShadow", "", false, false).size() == 1, "切换服务面板只保留一层投影")
	await _shot("service")
	saved.run.erase("first_floor_pack")
	check(maze.restore_state(saved) and world._pack == Run.MINE and world._sky.ambient_light_color == sky, "旧档恢复默认矿脉，不残留墓穴光")
	var temporary_save: String = main.run_save_path
	shell.queue_free()
	await process_frame
	await process_frame
	DirAccess.remove_absolute(temporary_save)
	print("Lighting ", assertions, " checks, ", failures, " failures")
	quit(int(failures > 0))
