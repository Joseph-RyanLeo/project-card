extends SceneTree

## 独立的真实显示壳验收：用户存档、偏好和事件池均只在本进程或 /private/tmp 内。
const DISPLAY = preload("res://scenes/GameDisplay.tscn")
const FOREST = preload("res://scripts/ui/table_maps/spirit_stained_forest.gd")
const OUT := "/private/tmp/forest-cascade/verified"
var shell: Control
var main: Control
var world: Control
var forest: Node3D
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(message)


func _shot(tag: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	world.table.render_target_update_mode = SubViewport.UPDATE_ONCE
	for i in 3: await RenderingServer.frame_post_draw
	shell.internal_viewport.get_texture().get_image().save_png(OUT.path_join(tag + ".png"))
	if tag.begins_with("01-battle-"):
		world.table.get_texture().get_image().save_png(OUT.path_join(tag.replace("01-battle-", "04-desk-") + ".png"))


func _atmosphere(phase: float, weather: String, seconds: float) -> void:
	world.woodland_time = seconds
	world._fire_time = seconds
	world.set_weather_preview(["clear", "rain", "sunbreak"].find(weather) + 1)
	world.set_period(floori(phase) % 4, false, ShortMazeRunState.FOREST)
	world.set_process(false)
	forest.set_atmosphere(phase, weather, seconds)
	world.table.render_target_update_mode = SubViewport.UPDATE_ONCE


func _run() -> void:
	create_timer(110.0).timeout.connect(func(): push_error("森林整合验收超时"); quit(1))
	var temp := "/private/tmp/spirit-stained-forest-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(temp)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	shell = DISPLAY.instantiate()
	shell.run_slots.directory = temp
	main = shell.get_node("RenderContainer/InternalViewport/DesignCanvas/Main")
	main.run_save_path = temp.path_join("run.json")
	root.add_child(shell)
	main.battle_audio_service.get_node("BackgroundMusicPlayer").stop()
	shell.apply_display_mode(shell.DisplayMode.WINDOW_720P)
	await process_frame
	var maze: ShortMazeController = main.maze_controller
	maze.new_run(2)
	maze.choose_talent("sentry_guard")
	await create_timer(1.25).timeout
	world = main.world_content.get_node("WoodWorld")
	world.set_period(1, false, ShortMazeRunState.FOREST)
	forest = world._map_node
	check(forest and forest.get_script() == FOREST, "公共地图入口挂载森林")
	if not forest or forest.get_script() != FOREST:
		quit(1)
		return
	check(forest.get_parent() == world.table and forest.is_node_ready(), "只挂入真实 WoodWorld/Table")
	check(forest._ready_to_draw and forest.has_node("CarvedForestBed") and forest.has_node("RiverAndCreek") and forest.has_node("FineRain"), "地貌、流水和实体细雨已构建")
	var regions := preload("res://scripts/ui/map_function_layout.gd").drawer_regions()
	# 按当前控件的世界坐标验收。贴纸页已改为从右页抽出，盘下的旧第二层背板不再存在。
	for ui: Control in [main.celestial_indicators._tray, maze._status._hero_panel]:
		regions.append(Rect2(ui.global_position - main.world_content.global_position, ui.size).grow(4))
	regions.append(Rect2(202, 742, 875, 369))
	regions.append(Rect2(1055, 915, 60, 197))
	var intrusions := 0
	for child in forest.get_children():
		if not child is MeshInstance3D or child.material_override != null: continue
		var bounds: Rect2 = forest._projected_bounds(child)
		for region in regions:
			if bounds.intersects(region): intrusions += 1
	check(intrusions == 0, "高摆件完整投影不侵入收藏指示物与英雄仪式底座")
	var water: MeshInstance3D = forest.get_node("RiverAndCreek")
	check((water.global_transform * water.mesh.get_aabb()).position.y > 0.22, "水面完整高于原桌布顶面")
	var rng_state: int = maze.run.rng.state
	main.set_world_view(main.WorldView.BATTLEFIELDS, false)
	forest.hide()
	_atmosphere(1.0, "clear", 4.0)
	await _shot("00-baseline-battle")
	forest.show()
	var phases := ["morning", "noon", "afternoon", "night"]
	for phase in 4:
		_atmosphere(float(phase), "clear", 6.0)
		check(forest._spirits[0].visible == (phase == 3), "幽魂仅夜晚出现 %d" % phase)
		await _shot("01-battle-" + phases[phase])
		main.set_world_view(main.WorldView.COLLECTION, false)
		await create_timer(0.20).timeout
		await _shot("02-collection-" + phases[phase])
		main.set_world_view(main.WorldView.BATTLEFIELDS, false)
	for weather in ["clear", "rain", "sunbreak"]:
		_atmosphere(0.0, weather, 12.0)
		await _shot("03-weather-" + weather)
		check(forest._paints[0].get_shader_parameter("grove_rain") == float(weather == "rain"), "天气独立于时段：" + weather)
	await _check_stream()
	_atmosphere(3.7, "clear", 15.0)
	check(forest._paints[0].get_shader_parameter("night_amount") > 0.0, "夜晚到上午支持小数过渡")
	forest.set_atmosphere(0.0, "rain", 16.0)
	var before: Vector3 = forest._spirits[0].position
	forest.set_atmosphere(3.0, "rain", 17.0)
	check(before != forest._spirits[0].position, "独立可见时钟驱动幽魂位置")
	check(maze.run.rng.state == rng_state, "四时段、天气及切视角不消耗对局 RNG")
	var started := Time.get_ticks_usec()
	for i in 480: forest.set_atmosphere(float(i % 4), ["clear", "rain", "sunbreak"][i % 3], float(i) / 24.0)
	print("FOREST_UPDATE_MEAN_MS=", float(Time.get_ticks_usec() - started) / 480000.0)
	if DisplayServer.get_name() != "headless": await _measure_render()
	if DisplayServer.get_name() != "headless" and "--record" in OS.get_cmdline_user_args():
		await _record()
	# 同一真实桌面反复挂载释放，检查地形复用和实例状态隔离。
	var start_nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	for i in 4:
		var copy := FOREST.new()
		world.table.add_child(copy)
		copy.set_atmosphere(float(i), "rain", 18.0)
		check(copy.get_node("WindblownReeds").mesh == forest.get_node("WindblownReeds").mesh, "切图复用静态芦苇网格")
		check(copy._reed_paint != forest._reed_paint, "不同实例的倒伏进度独立")
		copy.queue_free()
		await process_frame
	await process_frame
	check(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) <= start_nodes + 2, "四次切图释放后无残留节点")
	var weak: WeakRef = weakref(forest)
	forest.queue_free()
	await process_frame
	check(weak.get_ref() == null, "地图根释放后所有摆件随节点释放")
	print("FOREST_TABLE_RESULT checks=%d failures=%d" % [checks, failures])
	FileAccess.open(OUT.path_join("integration-result.txt"), FileAccess.WRITE).store_string("checks=%d failures=%d\n" % [checks, failures])
	quit(int(failures > 0))


func _record() -> void:
	var frames := OUT.path_join("frames")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(frames))
	# 固定 30 fps 采样，seconds 每帧 1/30 秒，视频原速而非加速时段切换。
	var cpu_samples: Array[float] = []
	for i in 360:
		var segment: int = i / 72
		var phase: float = [0.0, 1.0, 2.0, 3.0, 3.0][segment]
		var weather: String = ["clear", "rain", "sunbreak", "clear", "clear"][segment]
		if i == 288: main.set_world_view(main.WorldView.COLLECTION, false)
		_atmosphere(phase, weather, float(i) / 30.0 + 10.0)
		await RenderingServer.frame_post_draw
		shell.internal_viewport.get_texture().get_image().save_png(frames.path_join("%04d.png" % i))
		cpu_samples.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	cpu_samples.sort()
	var report := {"capture_fps": 30, "frames": 360, "process_median_ms": cpu_samples[180], "process_p95_ms": cpu_samples[342],
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"rendered_objects": Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)}
	FileAccess.open(OUT.path_join("performance.json"), FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print("FOREST_TABLE_PERFORMANCE ", JSON.stringify(report))


func _measure_render() -> void:
	# 不读回纹理、不压缩逐帧 PNG，记录真实显示壳的持续绘制成本。
	var times: Array[float] = []
	var clock := Time.get_ticks_usec()
	for i in 120:
		forest.set_atmosphere(0.0, "rain", 10.0 + float(i) / 60.0)
		world.table.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if i > 12: times.append(float(now - clock) / 1000.0)
		clock = now
	times.sort()
	var result := {"samples": times.size(), "frame_median_ms": times[times.size() / 2], "frame_p95_ms": times[int(times.size() * 0.95)],
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), "triangles": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		"note": "正式显示壳、PNG 截帧关闭，VSync 开启；含完整 UI 与事件托盘"}
	FileAccess.open(OUT.path_join("live-performance.json"), FileAccess.WRITE).store_string(JSON.stringify(result, "\t"))
	print("FOREST_RENDER_PERFORMANCE ", JSON.stringify(result))


func _changed_pixels(a: PackedByteArray, b: PackedByteArray) -> int:
	if a == b: return 0
	var changed := 0
	for i in range(0, a.size(), 4):
		if a.decode_u32(i) != b.decode_u32(i): changed += 1
	return changed


func _desk() -> Image:
	for i in 2:
		world.table.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
	var frame: Image = world.table.get_texture().get_image()
	frame.convert(Image.FORMAT_RGBA8)
	return frame


func _check_stream() -> void:
	var route: PackedVector4Array = forest.get_node("PetalsAndLeaves").material_override.get_shader_parameter("course")
	var start := (Vector2(route[0].x, route[0].y) + Vector2(route[0].z, route[0].w)) * 0.5
	var end := (Vector2(route[-1].x, route[-1].y) + Vector2(route[-1].z, route[-1].w)) * 0.5
	check(start.x > 1140 and start.y < 80 and end.x < 0 and end.y > 466, "漂浮物从右上瀑口出发，穿过棋盘后从左下出画")
	for asset in ["03_elder", "42_curl_fir"]:
		check(forest.has_node(asset), "延伸区树冠有效且未被避让剔除 " + asset)
	var trays := [main.enemy_resource_tray, main.spell_preparation_tray, main.enemy_spell_preparation_tray, main.player_resource_tray]
	var shown: Array[bool] = []
	for tray in trays:
		shown.append(tray.visible)
		tray.hide()
	main.set_world_view(main.WorldView.BATTLEFIELDS, false)
	_atmosphere(1.0, "clear", 6.0)
	await _shot("05-stowed")
	check(forest._openness == Vector4.ZERO, "四区均隐藏时全部复原")
	var reed_paint: ShaderMaterial = forest.get_node("WindblownReeds").material_override
	var before: Image
	if DisplayServer.get_name() != "headless": before = await _desk()
	var areas := [Rect2i(3, 200, 168, 83), Rect2i(5, 463, 171, 202), Rect2i(1100, 70, 149, 183), Rect2i(1104, 422, 173, 128)]
	for index in 4:
		var amounts := Vector4.ZERO
		amounts[index] = 0.5
		forest.set_drawer_openness(amounts)
		check(reed_paint.get_shader_parameter("drawers") == amounts, "半开度传到独立通道 " + str(index))
		if not before: continue
		var half := await _desk()
		amounts[index] = 1.0
		forest.set_drawer_openness(amounts)
		var full := await _desk()
		for zone in 4:
			var rect: Rect2i = areas[zone]
			var rest := before.get_region(rect).get_data()
			var bent := half.get_region(rect).get_data()
			var flat := full.get_region(rect).get_data()
			if zone == index:
				check(_changed_pixels(rest, bent) > 128 and _changed_pixels(bent, flat) > 128, "收起、半开、全开三帧各异 " + str(index))
			else:
				# 共享太阳阴影贴图在叶尖边缘偶有单像素舍入，仍要求其余每个区域基本逐像素一致。
				check(_changed_pixels(rest, flat) <= 4, "邻区不受干扰 %d → %d" % [index, zone])
	forest.set_drawer_openness(Vector4.ZERO)
	if before:
		var restored := await _desk()
		check(before.get_data() == restored.get_data(), "时钟不变时收起精确复原")
		forest.set_atmosphere(1.0, "clear", 6.75)
		var shifted := await _desk()
		for region in [Rect2i(1164, 2, 78, 39), Rect2i(20, 315, 139, 110), Rect2i(27, 213, 108, 46)]:
			check(before.get_region(region).get_data() != shifted.get_region(region).get_data(), "瀑布、溪水与风随可见时间变化 " + str(region))
		await _shot("06-stream")
		forest.set_atmosphere(1.0, "clear", 6.0)
	var closed := [main.ENEMY_RESOURCE_TRAY_STOWED, main.PLAYER_SPELL_TRAY_STOWED, main.ENEMY_SPELL_TRAY_STOWED, main.PLAYER_RESOURCE_TRAY_STOWED]
	var opened := [main.ENEMY_RESOURCE_TRAY_POSITION, main.SPELL_PREPARATION_TRAY_POSITION, main.ENEMY_SPELL_TRAY_POSITION, main.PLAYER_RESOURCE_TRAY_POSITION]
	var origins: Array[Vector2] = []
	for tray in trays:
		origins.append(tray.position)
		tray.get_parent().get_parent().clip_contents = true
		tray.show()
	for progress: Vector4 in [Vector4(1, 1, 0, 1), Vector4.ONE * 0.5, Vector4.ONE]:
		for index in 4:
			trays[index].position = closed[index].lerp(opened[index], progress[index])
		await process_frame
		check(forest._openness.is_equal_approx(progress), "实机抽屉进度 " + str(progress))
		await _shot("07-preparation" if progress.z == 0 else ("08-half-open" if progress.z < 1.0 else "09-open"))
	for index in 4:
		trays[index].position = origins[index]
		trays[index].visible = shown[index]
		trays[index].get_parent().get_parent().clip_contents = false
