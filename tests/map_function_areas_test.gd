extends "res://tests/sentry_carry_input_test.gd"

## 四图使用正式显示壳、真实鼠标、共享桌面和临时存档；截图保留正常镜头与底色。
const Layout = preload("res://scripts/ui/map_function_layout.gd")
const OUTPUT := "res://docs/previews/christmas_02_function_areas/"
var lighting: Node
var fixture: String
var _frame_ms: Array[float] = []
var _measurements: Dictionary = {}


func _initialize() -> void:
	create_timer(180).timeout.connect(func(): push_error("四图功能区验证超时"); quit(2))
	_run.call_deferred()


func _capture(label: String) -> void:
	if "--capture" not in OS.get_cmdline_user_args(): return
	await RenderingServer.frame_post_draw
	check(shell.internal_viewport.get_texture().get_image().save_png(OUTPUT + label + ".png") == OK, "保存实机截图 " + label)


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("SKIP: 四图原生鼠标与实机截图需要有窗口运行")
		quit()
		return
	fixture = "/private/tmp/project-card-function-areas-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(fixture)
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	shell = DISPLAY.instantiate()
	shell.run_slots.directory = fixture
	main = shell.get_node("RenderContainer/InternalViewport/DesignCanvas/Main")
	main.run_save_path = fixture.path_join("run.json")
	main.initialize_maze_run_on_ready = false
	root.add_child(shell)
	shell.apply_display_mode(shell.DisplayMode.WINDOW_720P)
	shell.get_node("WindowCanvas/DisplayModePanel").hide()
	await create_timer(0.5).timeout
	var maze: ShortMazeController = main.maze_controller
	maze.new_run(1707)
	check(maze.choose_talent("sentry_guard"), "通过正式英雄天赋产生库存哨位")
	maze.run.round_index = 3
	maze.run.paths.clear()
	maze._generate_paths()
	check(not maze.run.paths.is_empty() and maze.select_path(String(maze.run.paths[0].path_id)), "通过正式路线进入战前准备")
	await create_timer(0.5).timeout
	var controller: CelestialIndicatorController = main.celestial_indicators
	for kind: int in CelestialIndicator.ASTRAL_KINDS:
		var item := CelestialIndicator.new()
		item.kind = kind as CelestialIndicator.Kind
		item.instance_id = StringName("map_fixture_%d" % kind)
		controller.items.append(item)
	controller._sync_tray()
	var fixture_rng := RandomNumberGenerator.new()
	fixture_rng.seed = 20261226
	for card_id: String in ["militia", "town_priest", "musketeer"]:
		var card: OwnedCard = main.owned_card_collection.create_card(load("res://resources/cards/" + card_id + ".tres"), fixture_rng)
		main.front_row.add_squad(SquadData.from_owned_card(card), main.front_row.get_squads().size())
	main._sync_legacy_collection_cards()
	main._build_collection_cards()
	main.set_world_view(main.WorldView.COLLECTION, false)
	await park_panels()
	lighting = main.world_content.get_node("WoodWorld")
	var sentry_id: String = maze.stock[0].instance_id
	# 两个尚未手摆的哨位可暴露旧地图默认视图干扰新排列的顺序问题。
	maze._add_sentry()
	maze._refresh_sentry_views(true)
	for map_id: String in ["twisted_vein", "spirit_stained_forest", "styx_tomb", "bone_tribe", "spirit_stained_forest"]:
		lighting.set_period(1, false, map_id)
		await process_frame
		for indicator: CelestialIndicator in controller.items:
			check(controller._tray_positions[indicator.instance_id] == Layout.for_map(map_id).astral[indicator.kind], map_id + " 两个默认哨位切图不扰乱日月星设计排列")
		var first := view_for(sentry_id)
		var second := view_for(String(maze.stock[1].instance_id))
		check(not Rect2(first.position, first.size).intersects(Rect2(second.position, second.size)), map_id + " 两个默认哨位仍互相避让")
	maze.stock.pop_back()
	maze._refresh_sentry_views(true)
	var original_state: Dictionary = maze.run.capture_state()
	var manual := Vector2.INF
	for map_id: String in Layout.MAPS:
		lighting.set_period(1, false, map_id)
		await create_timer(0.25).timeout
		main.set_world_view(main.WorldView.COLLECTION, false)
		await process_frame
		var feedback := main.play_area_label as Label
		var previous_feedback := feedback.text
		feedback.text = "已完成本次操作，全部卡牌、指示物和手摆位置已经保存；若仍有临时贴纸，请返回工具箱确认后再离开当前区域。"
		await process_frame
		check(feedback.is_visible_in_tree() and not feedback.get_global_rect().intersects(controller._tray.get_global_rect()) and not feedback.get_global_rect().intersects(maze._status._hero_panel.get_global_rect()), map_id + " 横梁长反馈不遮挡左右功能区")
		feedback.text = previous_feedback
		check(controller._tray.position == Layout.for_map(map_id).stock and controller._tray_board.position == controller._tray.position, map_id + " 左侧板与库存命中区保持一致")
		check(controller._tray.position.x >= 0 and controller._tray.position.x + controller.TRAY_SIZE.x <= 208, map_id + " 指示物仍完整留在左侧")
		check(maze._status._hero_panel.position == Layout.for_map(map_id).hero and maze._status._hero_panel.size == Vector2(185, 168), map_id + " 右侧英雄祭坛保持185×168原生技能区")
		check(maze._status._hero_panel.get_global_rect().end.y <= 720, map_id + " 收藏视角祭坛完整留在屏幕内")
		var hero_plinth: Control = maze._status._hero_panel.get_node("HeroRitualMapPlinth")
		var dais: MeshInstance3D = hero_plinth._model.get_node_or_null("MapFunctionAreaDressing/DaisRelief")
		check(dais != null and dais.mesh != null and hero_plinth._model.get_meta("map_id") == map_id, map_id + " 祭坛实体与周围布景随地图切换")
		check(not controller._tray.get_global_rect().intersects(main.emblem_library.get_global_rect()), map_id + " 指示物区不覆盖贴纸工具箱")
		var bounds: Array[Rect2] = []
		for view: Control in controller._tray_views.values():
			var rect := Rect2(view.position, view.size)
			check(Rect2(Vector2.ZERO, controller.TRAY_SIZE).encloses(rect), map_id + " 默认图标不越界")
			for previous: Rect2 in bounds: check(not rect.intersects(previous), map_id + " 日月星默认排列无重叠")
			bounds.append(rect)
		for rect: Rect2 in bounds: check(not rect.intersects(Rect2(view_for(sentry_id).position, view_for(sentry_id).size)), map_id + " 默认哨位避让日月星")
		for tray: Control in [main.player_resource_tray, main.enemy_resource_tray]:
			check(tray._drawer._model.get_meta("map_id") == map_id, map_id + " 资源抽屉跟随当前地图")
			check(_has_weather_material(tray._drawer._model), map_id + " 资源抽屉切图后继续使用公共天气材质")
		for tray: Control in [main.spell_preparation_tray, main.enemy_spell_preparation_tray]:
			check(tray.get_child(0)._model.get_meta("map_id") == map_id, map_id + " 法术抽屉跟随当前地图")
			check(_has_weather_material(tray.get_child(0)._model), map_id + " 法术抽屉切图后继续使用公共天气材质")
		await _capture(map_id + "-collection")
		# 切图后的原生拾取、法术区放下与回收，局部坐标仍由原事务保存。
		# 普通专项逐图做输入；录屏仅在当前真实路线做输入，避免预览被正式刷新切回实际地图。
		if "--clip" not in OS.get_cmdline_user_args() or map_id == maze.run.current_pack():
			await place(sentry_id, zone_center("spells"), "点按")
			check(maze.deployed.size() == 1 and maze.deployed[0].region == "spells", map_id + " 切图后哨位仍可拾取并进入法术区")
			await place(sentry_id, zone_center("stock"), "长按")
			check(maze.stock.size() == 1 and maze.stock[0].has("stock_position"), map_id + " 原生拖放回库存并保存局部坐标")
			if manual.is_finite(): check(view_for(sentry_id).position == manual, map_id + " 切图保留玩家手摆的库存位置")
			manual = view_for(sentry_id).position
		elif "--clip" in OS.get_cmdline_user_args():
			await create_timer(0.5).timeout
		# 真实事务刷新会采用对局地图，四图美术截图必须重新绑定本格的视觉预览。
		lighting.set_period(1, false, map_id)
		check(lighting.map_id == map_id, map_id + " 开抽屉对照使用该地图而非路线刷新后的地图")
		main.set_world_view(main.WorldView.BATTLEFIELDS, false)
		check(not main.play_area_label.is_visible_in_tree(), map_id + " 战场视角隐藏收藏反馈")
		main._slide_side_tray(main.enemy_resource_tray, true, main.ENEMY_RESOURCE_TRAY_POSITION, main.ENEMY_RESOURCE_TRAY_STOWED)
		main._slide_side_tray(main.enemy_spell_preparation_tray, true, main.ENEMY_SPELL_TRAY_POSITION, main.ENEMY_SPELL_TRAY_STOWED)
		await create_timer(0.4).timeout
		await _capture(map_id + "-drawers")
		if "--clip" not in OS.get_cmdline_user_args():
			_frame_ms.clear()
			var last := Time.get_ticks_usec()
			for frame: int in 60:
				await process_frame
				var now := Time.get_ticks_usec()
				_frame_ms.append(float(now - last) / 1000.0)
				last = now
			_frame_ms.sort()
			_measurements[map_id] = {"samples": _frame_ms.size(), "median_ms": _frame_ms[30], "p95_ms": _frame_ms[57], "max_ms": _frame_ms[-1]}
		if "--clip" in OS.get_cmdline_user_args():
			lighting.set_period(3, true, map_id)
			await create_timer(2.5).timeout
			await _capture(map_id + "-night")
		check(maze.run.capture_state() == original_state, map_id + " 预览切图没有改变路线和关卡概率状态")
		main.set_world_view(main.WorldView.COLLECTION, false)
	# 手摆日月星的标记随原存档保存，旧档中非默认位置也视为手摆。
	var item: CelestialIndicator = controller.items[0]
	var view: CelestialIndicatorView = controller._tray_views[item.instance_id]
	await click(view.get_global_rect().get_center())
	await click(controller._tray.get_global_rect().position + Vector2(120, 125))
	await create_timer(0.3).timeout
	check(controller._manual_tray_ids.has(item.instance_id), "日月星真实手摆建立固定位置标记")
	var saved_point: Vector2 = controller._tray_positions[item.instance_id]
	check(main.save_run_to_path(main.run_save_path) == OK and main.load_run_from_path(main.run_save_path), "所有功能区数据经过真实磁盘存读")
	check(controller._tray_positions[item.instance_id] == saved_point and view_for(sentry_id).position == manual, "日月星和哨位手摆落点经过读档保持")
	for map_id: String in Layout.MAPS:
		lighting.set_period(0, false, map_id)
		await process_frame
		check(controller._tray_positions[item.instance_id] == saved_point and view_for(sentry_id).position == manual, map_id + " 读档再切图仍保持两种手摆落点")
	var legacy := controller.capture_state()
	legacy.erase("manual_tray_ids")
	controller.restore_state(legacy)
	check(controller._manual_tray_ids.has(item.instance_id) and controller._tray_positions[item.instance_id] == saved_point, "旧档的非默认手摆落点迁入后仍保持")
	var report := FileAccess.open(OUTPUT + ("clip-report.json" if "--clip" in OS.get_cmdline_user_args() else "report.json"), FileAccess.WRITE)
	report.store_string(JSON.stringify({"assertions": assertions, "failures": failures, "window": "1280x720", "frame_times": _measurements, "temporary_storage": fixture}, "\t"))
	await close_game()


func _has_weather_material(model: Node3D) -> bool:
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for index: int in part.mesh.get_surface_count():
			var material := part.get_active_material(index) as ShaderMaterial
			if material != null and material.shader.resource_path in ["res://shaders/table_map_surface.gdshader","res://shaders/map_drawer_surface.gdshader"]: return true
	return false
