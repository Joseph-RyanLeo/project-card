extends "res://tools/preview_table_maps.gd"

## 复用正式显示壳和临时存档。无参数时截图仅写入本进程的临时目录。
const TRIBE := preload("res://scripts/ui/table_maps/bone_tribe.gd")
var _checks := 0


func _initialize() -> void:
	_output = _temporary.path_join("tribe")
	create_timer(120.0).timeout.connect(func(): push_error("部落实机验收超时"); quit(2))
	super._initialize()


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(message)
		push_error(message)


func _check_drawers(amount: float) -> void:
	# Control 更新坐标时会忽略微小浮点差。按滑轨的实际长度检查每块底板，误差须小于半个设计像素。
	var travel: float = main.ENEMY_RESOURCE_TRAY_STOWED.x - main.ENEMY_RESOURCE_TRAY_POSITION.x
	var delta: Vector4 = (world._drawer_openness - Vector4.ONE * amount).abs() * travel
	var maximum := delta[delta.max_axis_index()]
	print("TRIBE drawers=", world._drawer_openness, " max_error_px=", maximum)
	_check(maximum < 0.5, "目标开度 %.1f，四处抽屉误差 %s 像素" % [amount, delta])


func _half_open() -> void:
	# 从 process 帧推进真实滑动补间，避开上一张截图的 frame_post_draw 回调。
	await process_frame
	main._set_side_drawers(false, false)
	var slides: Array = main._side_tray_tweens.values()
	_check(slides.size() == 4, "四个抽屉均从战斗位置收起")
	for slide: Tween in slides:
		slide.pause()
		slide.custom_step(main.SIDE_TRAY_SLIDE_SECONDS * 0.5)
	if DisplayServer.get_name() != "headless":
		# 截图可能令单帧超过滑轨时长。按渲染帧等待三维坐标同步，避免用墙钟估算。
		for i in 2: await RenderingServer.frame_post_draw
		for drawer in [main.enemy_resource_tray._drawer, main.spell_preparation_tray.get_child(0), main.enemy_spell_preparation_tray.get_child(0), main.player_resource_tray._drawer]:
			var actual: float = world.table.get_camera_3d().unproject_position(drawer._model.global_position).x
			var expected: float = drawer.get_global_rect().get_center().x
			_check(absf(actual * 1280.0 / world.table.size.x - expected) < 1.0, "抽屉半开时底板和槽位同轴 %.1f/%.1f" % [actual, expected])
	_check_drawers(0.5)
	for batch in [world._map_node._sand, world._map_node._rain, world._map_node._splashes]:
		_check(batch.material_override.get_shader_parameter("drawers") == world._drawer_openness, "天气避让同步实际抽屉位置")
	await _shot("half-open", 1, 3, 3.0)
	await process_frame
	for slide: Tween in slides: slide.play()
	await create_timer(main.SIDE_TRAY_SLIDE_SECONDS + 0.14).timeout


func _shot(tag: String, period: int, weather: int, seconds: float) -> void:
	_period.select(period)
	world._fire_time = seconds
	world.set_period(period, false, TRIBE.MAP_ID)
	world.set_weather_preview(weather)
	world.set_process(false)
	await _capture(tag)
	_toolbar.hide()
	if DisplayServer.get_name() == "headless": return
	if tag == "day":
		_check(world.table.get_texture().get_image().save_png(_output.path_join("table.png")) == OK, "完整桌布截图可写")
	print("TRIBE ", tag, " draws=", world.table.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		" primitives=", world.table.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))


func _check_motion(first: String, second: String, areas: Array[Rect2i]) -> void:
	if DisplayServer.get_name() == "headless": return
	var before := Image.load_from_file(_output.path_join(first + ".png"))
	var after := Image.load_from_file(_output.path_join(second + ".png"))
	for area in areas:
		var changed := 0
		for x in range(area.position.x, area.end.x):
			for y in range(area.position.y, area.end.y):
				var delta := before.get_pixel(x, y) - after.get_pixel(x, y)
				if absf(delta.r) + absf(delta.g) + absf(delta.b) > 0.18: changed += 1
		_check(changed > 45, "%s 的 %s 随桌面时钟变化" % [first, area])
		print("TRIBE ", first, " ", area, " changed=", changed)


func _run_preview_mode() -> bool:
	_toolbar.hide()
	_map.select(LIGHT.MAP_IDS.find(TRIBE.MAP_ID))
	_select_map(_map.selected)
	var stage: Node3D = world._map_node
	var saved: Dictionary = main.maze_controller.run.capture_state()
	var rng_state: int = stage._rng.state
	_check(stage.get_script() == TRIBE and stage.get_parent() == world.table, "部落在正式桌面挂载")
	_check(stage._bank(Vector2(1151, 159)) > 24.0 and stage._bank(Vector2(120, 311)) > 24.0, "兽颅和油面落在原稿红绿区域内")
	_check(stage._height(Vector2(1151, 159), 45.0) < TRIBE.GROUND and TRIBE.RIDGE - TRIBE.FLOOR > 0.12, "坑床低于平地，口沿高于坑床")
	var drawer_y: float = main.enemy_resource_tray._drawer.elevation
	for label in ["BonePile", "Ribcage", "LooseBones", "OchreStones", "WarDrum", "Barricade", "BoneFence", "OilBubbles"]:
		var batch: MultiMesh = stage.get_node(label).multimesh
		_check(batch.instance_count > 0, label + " 已布置")
		# 无窗口的虚拟渲染器不保存 MultiMesh 实例变换。
		if DisplayServer.get_name() == "headless": continue
		for i in batch.instance_count:
			var box := batch.get_instance_transform(i) * batch.mesh.get_aabb()
			_check(box.end.y < drawer_y, label + " 低于抽屉底面")
	var skill: Control = main.maze_controller._status._hero_panel
	var stock: Control = main.celestial_indicators._tray
	var fires := 0
	for model: Node3D in stage.get_children():
		if model.get_child_count() == 0: continue
		var bounds: Rect2 = stage._model_bounds(model)
		for zone: Rect2 in [skill.get_rect(), stock.get_rect(), Rect2(1053, 924, 55, 157)] + TRIBE.FUNCTION_LAYOUT.drawer_regions():
			_check(not bounds.intersects(zone), "%s 投影与功能区 %s 重叠" % [model.name, zone])
		if model.name.begins_with("skull_brazier"):
			fires += 1
			_check(bounds.end.y <= main.COLLECTION_VIEW_ORIGIN.y + 720 and bounds.position.y >= 944, "火盆完整留在收藏镜头中")
	_check(fires == 2, "收藏两侧各有一个火盆")
	main._set_side_drawers(true, true)
	await create_timer(main.SIDE_TRAY_SLIDE_SECONDS + 0.14).timeout
	await _shot("battle", 1, 1, 3.0)
	_check_drawers(1.0)
	await _half_open()
	_check_drawers(0.0)
	_check(not main.enemy_resource_tray.visible and not main.enemy_spell_preparation_tray.visible, "收起抽屉后露出两处坑")
	await _shot("day", 1, 1, 3.0)
	await _shot("day-motion", 1, 1, 3.42)
	_check_motion("day", "day-motion", [Rect2i(53, 310, 115, 99), Rect2i(83, 454, 105, 145)])
	await _shot("sand", 0, 2, 5.1)
	_check(stage._sand.visible and not stage._rain.visible, "沙尘时不下血雨")
	await _shot("rain", 2, 3, 5.7)
	_check(stage._rain.visible and stage._splashes.visible and not stage._sand.visible, "血雨与落点同步切换")
	await _shot("night", 3, 1, 4.0)
	_select_view(2)
	await create_timer(0.4).timeout
	await _shot("event", 1, 1, 3.0)
	_check(stage._rng.state == rng_state, "昼夜与天气不消耗布景随机数")
	_select_view(1)
	main.set_phase_for_test(main.GamePhase.PREPARE)
	main.set_world_view(main.WorldView.COLLECTION, false)
	main._set_side_drawers(false, false)
	await create_timer(main.SIDE_TRAY_SLIDE_SECONDS + 0.14).timeout
	_check(stock.is_visible_in_tree(), "收藏视角与实际指示物托盘共存")
	await create_timer(0.3).timeout
	await _shot("collection", 1, 1, 3.0)
	await _shot("collection-night", 3, 1, 4.0)
	await _shot("collection-motion", 3, 1, 4.41)
	_check_motion("collection-night", "collection-motion", [Rect2i(67, 600, 57, 64), Rect2i(1164, 600, 57, 64)])
	# 进入准备阶段时，真实流程可能重挂路线地图。只测最后一次预览实际挂载的节点。
	stage = world._map_node
	_check(stage.get_script() == TRIBE, "准备阶段最终挂载部落")
	_check(main.maze_controller.run.capture_state() == saved, "视角与天气不写入运行状态")
	var child_count := stage.get_child_count()
	var start := Time.get_ticks_usec()
	for i in 480:
		stage.set_atmosphere(1.0, "blood_rain", i / 24.0)
	print("TRIBE mean_update_us=", (Time.get_ticks_usec() - start) / 480.0)
	_check(stage.get_child_count() == child_count and stage._rng.state == rng_state, "时钟更新不创建布景或取随机数")
	var previous: WeakRef = weakref(stage)
	world.set_period(1, false, LIGHT.MAP_IDS[0])
	await process_frame
	_check(previous.get_ref() == null, "切图释放旧布景")
	print("TRIBE checks=", _checks, " failures=", _failures.size(), " screenshots=", _output)
	_write_report()
	return true
