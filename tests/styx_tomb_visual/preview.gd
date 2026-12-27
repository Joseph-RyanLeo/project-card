extends SceneTree

## 隔离验收：真实 WoodWorld 相机与 Oak，或正式显示壳。文件只写入本轮独立目录。
const MAP = preload("res://scripts/ui/table_maps/styx_tomb.gd")
const RUN = preload("res://scripts/data/short_maze_run_state.gd")
var _output: String
var _world: Control
var _map: Node3D
var _shell: Control
var _main: Control
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(value: bool, label: String) -> void:
	_checks += 1
	if not value:
		_failures += 1
		push_error(label)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var temp := "/private/tmp/styx-tomb-visual-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(temp)
	_output = temp.path_join("screens")
	DirAccess.make_dir_recursive_absolute(_output)
	print("STYX_CAPTURE_DIR=", _output)
	root.size = Vector2i(1280,720)
	var decor = preload("res://scripts/data/event_decor.gd")
	decor._loaded = true
	decor._cache = decor.read(decor.FORMAL).groups
	preload("res://scripts/ui/card_text_display_settings.gd").load_settings(temp.path_join("text.cfg"),temp.path_join("font.cfg"))
	if "--bare" in args:
		_world = preload("res://scenes/ui/WoodWorld.tscn").instantiate()
		_world._pack = RUN.TOMB
		root.add_child(_world)
	else:
		_shell = load("res://scenes/GameDisplay.tscn").instantiate()
		_shell.run_slots.directory = temp
		_shell._preferences.display_mode = _shell.DisplayMode.WINDOW_720P
		_main = _shell.get_node("RenderContainer/InternalViewport/DesignCanvas/Main")
		_main.run_save_path = temp.path_join("run.json")
		root.add_child(_shell)
		_shell.apply_display_mode(_shell.DisplayMode.WINDOW_720P)
		_shell.get_node("WindowCanvas/DisplayModePanel").hide()
		_main.battle_audio_service.get_node("BackgroundMusicPlayer").stop()
		await process_frame
		_main.maze_controller.new_run(8)
		_main.maze_controller.choose_talent("sentry_guard")
		await create_timer(1.8).timeout
		_main.maze_controller.run.day = RUN.DAYS + 1
		_main.maze_controller.run.route_days = RUN.DAYS * 2
		_main.maze_controller.refresh()
		await create_timer(0.8).timeout
		_main.set_world_view(_main.WorldView.BATTLEFIELDS,false)
		_world = _main.world_content.get_node("WoodWorld")
	_world.set_period(1,false,RUN.TOMB)
	_map = _world._map_node
	check(_map != null and _map.get_script() == MAP, "正式灯光控制器挂入墓穴实例")
	_check_river()
	_check_reserved_props()
	_check_surface_clearance()
	_world.set_process(false)
	for phase in 4:
		_world.set_period(phase,false,RUN.TOMB)
		_world.set_process(false)
		_map.set_atmosphere(float(phase),"clear",8.0)
		check(_map._skulls.visible == (phase == 3),"仅在夜间浮颅")
		check(_map._petals.visible == (phase != 3),"花瓣随白天水流漂动")
		check(_map._wakes.visible == _map._skulls.visible,"浮颅与水波同生同灭")
		if "--capture" in args: await shot("%s-%d-clear" % ["table" if "--bare" in args else "event",phase], "--bare" in args)
		if _main and "--capture" in args:
			_main.set_world_view(_main.WorldView.COLLECTION,false)
			await shot("collection-%d-clear" % phase,false)
			_main.set_world_view(_main.WorldView.BATTLEFIELDS,false)
			await shot("table-%d-clear" % phase,true)
	for weather in ["ice_wind","ghosts"]:
		_world.set_period(1,false,RUN.TOMB)
		_world.set_process(false)
		_map.set_atmosphere(1.0,weather,13.0)
		check(_map._snow.visible == (weather == "ice_wind"),"雪花独立天气")
		check(_map._ghosts.any(func(node: Node3D): return node.visible) == (weather == "ghosts"),"飘荡幽灵独立天气")
		check(not _map._skulls.visible,"白天天气不会唤出浮颅")
		if "--capture" in args: await shot(("table" if "--bare" in args else "event")+"-"+weather,"--bare" in args)
		if _main and "--capture" in args:
			_main.set_world_view(_main.WorldView.COLLECTION,false)
			await shot("collection-"+weather,false)
			_main.set_world_view(_main.WorldView.BATTLEFIELDS,false)
			await shot("table-"+weather,true)
	if _main: await _check_drawer_motion("--capture" in args)
	for phase in [0.5,1.5,2.5,3.5,4.0,-0.25]:
		_map.set_atmosphere(phase,"clear",4.0)
		check(is_finite(_map._phase),"跨日过渡保持有限相位")
	_map.set_atmosphere(1.0,"clear",20.0)
	var petal_before: Vector3 = _map._petals.multimesh.get_instance_transform(0).origin
	_map.set_atmosphere(2.0,"clear",20.0)
	check(petal_before.is_equal_approx(_map._petals.multimesh.get_instance_transform(0).origin),"只切时段不使花瓣瞬移")
	_map.set_atmosphere(3.0,"ghosts",21.0)
	check(_map._skulls.visible and _map._ghosts.any(func(node: Node3D): return node.visible),"独立幽灵天气与浮颅可以并存")
	var initial := _map.get_child_count()
	var started := Time.get_ticks_usec()
	for i in 600:
		_map.set_atmosphere(3.0,"ghosts",float(i)/60.0)
	var update_ms := float(Time.get_ticks_usec()-started)/600000.0
	check(_map.get_child_count() == initial,"持续刷新不新增节点")
	print("STYX_UPDATE_MS=",update_ms)
	if "--capture" in args:
		_world.set_period(3,false,RUN.TOMB)
		_world.set_weather_preview(3)
		_world.set_process(false)
		var render_start := Time.get_ticks_usec()
		for i in 120:
			_map.set_atmosphere(3.0,"ghosts",float(i)/60.0)
			_world.table.render_target_update_mode = SubViewport.UPDATE_ONCE
			await RenderingServer.frame_post_draw
		print("STYX_RENDER_FRAME_MS=",float(Time.get_ticks_usec()-render_start)/120000.0," draw_calls=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," triangles=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	if "--movie" in args:
		await movie("--bare" in args)
	var reference: WeakRef = weakref(_map)
	_world.set_period(1,false,RUN.MINE)
	await process_frame
	await process_frame
	check(reference.get_ref() == null,"切图时整棵地图与动态节点释放")
	_world.set_period(0,false,RUN.TOMB)
	_map = _world._map_node
	check(not _map._skulls.visible and not _map._wakes.visible,"重新挂入不残留夜间天气状态")
	print("STYX_VISUAL ",_checks," checks, ",_failures," failures; children=",initial)
	if _shell: _shell.queue_free()
	else: _world.queue_free()
	await process_frame
	quit(int(_failures > 0))


func _check_river() -> void:
	for i in MAP.BANKS.size():
		var t := (1360.0 - i * 160.0) / 1440.0
		var span: Vector2 = _map._span(t)
		check(span.distance_to(MAP.BANKS[i]) < 9.0, "河岸按标注弯曲 %d" % i)
	var upstream: Vector2 = _map._river_sample(0.1)
	var downstream: Vector2 = _map._river_sample(0.9)
	check(upstream.x > downstream.x and upstream.y < downstream.y, "冥河流向左下")
	for i in 11:
		var pixel := Vector2(i * 128.0, i * 124.0)
		var projected: Vector3 = _map._floor(pixel, MAP.WATER_HEIGHT)
		check(projected.distance_to(_map._project(pixel, MAP.WATER_HEIGHT)) < 0.0001, "相机反投影与桌面一致")
	if DisplayServer.get_name() == "headless": return
	_map.set_atmosphere(1.0, "clear", 0.0)
	var petal: Vector3 = _map._petals.multimesh.get_instance_transform(6).origin
	_map.set_atmosphere(1.0, "clear", 1.0)
	var next: Vector3 = _map._petals.multimesh.get_instance_transform(6).origin
	check(next.x < petal.x and next.z > petal.z, "实际花瓣实例向左下游动")
	var emerged := false
	var sunk := false
	var clear_drawers := true
	for frame in 40:
		_map.set_atmosphere(3.0, "clear", frame * 0.3)
		for i in MAP.SURFACING.size():
			var pose: Transform3D = _map._skulls.multimesh.get_instance_transform(i)
			var box: AABB = pose * _map._skulls.multimesh.mesh.get_aabb()
			clear_drawers = clear_drawers and box.end.y < 0.42
			if i == 0:
				emerged = emerged or box.end.y > MAP.WATER_HEIGHT + 0.08
				sunk = sunk or box.end.y < MAP.WATER_HEIGHT
	check(clear_drawers and emerged and sunk, "浮颅没入再露出水面，整段周期都低于抽屉底面")


func _check_reserved_props() -> void:
	var camera: Camera3D = _world.table.get_camera_3d()
	var ratio := Vector2(1280,1240)/Vector2(_world.table.size)
	for prop: Node3D in _map.get_children():
		if not prop.has_meta("map_pixel"): continue
		var minimum := Vector2(INF,INF)
		var maximum := Vector2(-INF,-INF)
		for part: MeshInstance3D in prop.find_children("*","MeshInstance3D",true,false):
			var box := part.get_aabb()
			for corner in 8:
				var point := box.position+box.size*Vector3(corner&1,(corner>>1)&1,(corner>>2)&1)
				var pixel := camera.unproject_position(part.to_global(point))*ratio
				minimum = minimum.min(pixel)
				maximum = maximum.max(pixel)
		var bounds := Rect2(minimum,maximum-minimum)
		for reserved: Rect2 in _map._reserved + _map._drawers:
			check(not bounds.intersects(reserved),"完整GLB投影不侵入收藏功能区和抽屉 "+String(prop.name))


func _check_surface_clearance() -> void:
	var camera: Camera3D = _world.table.get_camera_3d()
	var ratio := Vector2(1280,1240)/Vector2(_world.table.size)
	var ice := [false,false]
	for label in ["FrostShards", "CrimsonAsphodel", "OssuaryScatter"]:
		var part := _map.get_node(label) as MeshInstance3D
		var clear_floor := true
		var visible_extension := false
		for vertex: Vector3 in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var pixel := camera.unproject_position(vertex) * ratio
			if label == "FrostShards":
				if pixel.y < 255.0: ice[0] = true
				if pixel.y > 1150.0: ice[1] = true
			elif pixel.x > 1120 and pixel.y > 930 and pixel.y < 1075:
				visible_extension = true
			for region: Rect2 in _map._reserved:
				if region.has_point(pixel) and vertex.y >= 0.26: clear_floor = false
			for region: Rect2 in _map._drawers:
				if region.has_point(pixel) and vertex.y >= 0.42: clear_floor = false
		check(clear_floor, "冰花与散骨不能穿过功能底面 " + label)
		if label != "FrostShards": check(visible_extension, "收藏镜头露出祭坛下方的花骨 " + label)
	check(ice[0] and ice[1], "寒冰覆盖西北岸与左下桌布延伸区")


func _check_drawer_motion(capture: bool) -> void:
	_world.set_period(3,false,RUN.TOMB)
	_world.set_weather_preview(3)
	_world.set_process(false)
	var trays := [
		[_main.enemy_resource_tray, _main.ENEMY_RESOURCE_TRAY_POSITION, _main.ENEMY_RESOURCE_TRAY_STOWED],
		[_main.spell_preparation_tray, _main.SPELL_PREPARATION_TRAY_POSITION, _main.PLAYER_SPELL_TRAY_STOWED],
		[_main.enemy_spell_preparation_tray, _main.ENEMY_SPELL_TRAY_POSITION, _main.ENEMY_SPELL_TRAY_STOWED],
		[_main.player_resource_tray, _main.PLAYER_RESOURCE_TRAY_POSITION, _main.PLAYER_RESOURCE_TRAY_STOWED],
	]
	for expanded in [true,false]:
		for tray in trays: _main._slide_side_tray(tray[0],expanded,tray[1],tray[2])
		await create_timer(_main.SIDE_TRAY_SLIDE_SECONDS + 0.14).timeout
		_map.set_atmosphere(3.0, "ghosts", 6.0)
		for pixel: Vector2 in [Vector2(92,312),Vector2(92,522),Vector2(1176,176),Vector2(1176,414)]:
			check(_map._blocked(pixel,20.0) == expanded, "真实抽屉与天气净空保持同步 " + str(pixel))
		if capture: await shot("drawers-open" if expanded else "drawers-closed", false)


func shot(label: String, bare: bool) -> void:
	_world.table.render_target_update_mode = SubViewport.UPDATE_ONCE
	for i in 4: await RenderingServer.frame_post_draw
	var viewport: SubViewport = _world.table if bare else _shell.internal_viewport
	check(viewport.get_texture().get_image().save_png(_output.path_join(label+".png")) == OK, "存储截图 " + label)


func movie(bare: bool) -> void:
	var frames := _output.path_join("frames-table" if bare else "frames-event")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(frames))
	var fps := 20 # 每秒20帧，时间推进与导出帧率一致，交付保持原速
	if _main: DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_output.path_join("frames-table")))
	_world.set_weather_preview(1)
	_world.set_period(0,false,RUN.TOMB)
	var start_time: float = _world.atmosphere_seconds
	for index in fps * 15:
		# 逐帧推进公共时钟，保留正式晨昏过渡和随动火光。截图耗时不计入游戏时间。
		if index == fps * 2: _world.set_period(1)
		if index == fps * 5: _world.set_period(2)
		if index == fps * 7: _world.set_period(3)
		if index == fps * 11: _world.set_weather_preview(2)
		if index == fps * 13: _world.set_weather_preview(3)
		if _main and index == fps * 11: _main.set_world_view(_main.WorldView.COLLECTION,false)
		_world.set_process(false) # set_period 会恢复自动刷新，逐帧录制只允许下一行推进时钟
		_world._process(1.0/fps)
		await RenderingServer.frame_post_draw
		var viewport: SubViewport = _world.table if bare else _shell.internal_viewport
		# 静帧验收保留 PNG，录屏序列用高质量 JPEG 缩短共享验证入口的占用时间。
		viewport.get_texture().get_image().save_jpg(frames.path_join("%04d.jpg" % index), 0.97)
		if _main: _world.table.get_texture().get_image().save_jpg(_output.path_join("frames-table/%04d.jpg" % index), 0.97)
	check(is_equal_approx(_world.atmosphere_seconds - start_time, 15.0), "录像与实际流水、昼夜时钟等速")
