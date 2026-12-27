extends SceneTree

## 公共地图时钟、独立天气与真实桌面容器的隔离验证，不读取玩家存档。
const WORLD = preload("res://scenes/ui/WoodWorld.tscn")
const LAYER = preload("res://scenes/ui/TableLayer.tscn")
const LIGHT = preload("res://scripts/ui/table_lighting.gd")
const LAYOUT = preload("res://scripts/ui/map_function_layout.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(message)


func _check_corner_props(map_node: Node3D, camera: Camera3D) -> void:
	# 1280×1240 的实机机位。两侧抽屉全开时，书角、底座与竖框之间仍留有两块空地。
	var corners := [Rect2(139, 84, 51, 66), Rect2(1089, 584, 39, 127)]
	var occupied := [false, false]
	for part: MeshInstance3D in map_node.find_children("*", "MeshInstance3D", true, false):
		var anchor := camera.unproject_position(part.global_position)
		for side in corners.size():
			if not corners[side].has_point(anchor): continue
			var box := part.get_aabb()
			var bounds := Rect2(anchor, Vector2.ZERO)
			for i in 8:
				bounds = bounds.expand(camera.unproject_position(part.to_global(box.get_endpoint(i))))
			check(corners[side].encloses(bounds), "%s 的 %s 伸出桌角留白" % [map_node.name, part.name])
			if bounds.size.x >= 16 and bounds.size.y >= 16: occupied[side] = true
	check(occupied.all(func(seen): return seen), "%s 双方英雄身旁都能看见场景摆件" % map_node.name)


func _check_drawer_clearance(map_node: Node3D, camera: Camera3D) -> void:
	for part: MeshInstance3D in map_node.find_children("*", "MeshInstance3D", true, false):
		if not part.is_visible_in_tree(): continue
		# 导入摆件和立体游魂检查完整投影。随抽屉倒伏的合批手臂由矿洞专项验证。
		var scenery := part.mesh.resource_path.begins_with("res://assets/props/")
		scenery = scenery or part.find_parent("WanderingSpirit*") != null
		if not scenery: continue
		var bounds := Rect2(camera.unproject_position(part.global_position), Vector2.ZERO)
		for corner in 8:
			bounds = bounds.expand(camera.unproject_position(part.to_global(part.get_aabb().get_endpoint(corner))))
		for region: Rect2 in LAYOUT.drawer_regions():
			check(not bounds.intersects(region), "%s 的 %s 侵入抽屉完整拉出区" % [map_node.name, part.name])


func _check_motion(world: Control) -> void:
	world.set_period(0, false, ShortMazeRunState.FOREST)
	var tray := Control.new()
	root.add_child(tray)
	world.bind_drawer(2, tray, 1091.0, 1274.0)
	tray.position.x = 1182.5
	var halfway := Vector4(0, 0, 0.5, 0)
	check(world._map_node._reed_paint.get_shader_parameter("drawers") == halfway, "半开时只压低右上芦苇")
	world.set_period(0, false, ShortMazeRunState.MINE)
	check(world._map_node._hand_paint.get_shader_parameter("drawers") == halfway, "半开时切矿洞继承相同位置")
	tray.hide()
	check(world._map_node._hand_paint.get_shader_parameter("drawers") == Vector4.ZERO, "隐藏后手臂复原")
	tray.queue_free()
	var updates := [0, 0]
	world.atmosphere_updated.connect(func(): updates[0] += 1)
	world.light_updated.connect(func(): updates[1] += 1)
	world._process(LIGHT.FIRE_STEP)
	check(updates == [1, 0], "稳定日照只推进布景")
	world.set_weather_preview(2)
	check(updates == [2, 0] and world._map_node._mist.visible, "预览起雾即刻显示雾带，不重绘卡牌和收藏册灯光")
	world.set_weather_preview(3)
	check(updates == [3, 1] and world._map_node._drops.visible, "渗水时通知独立视口重绘湿润表面")
	world.set_weather_preview(1)
	check(updates == [4, 2] and not world._map_node._drops.visible, "放晴时恢复干燥表面")
	world._fire_time = 20.0 - LIGHT.FIRE_STEP * 0.5
	world.set_weather_preview(0)
	world._process(LIGHT.FIRE_STEP)
	check(updates == [6, 2] and world.weather == "mist", "自动跨过起雾时刻也只刷新布景")
	world.set_period(3, false)
	world._process(LIGHT.FIRE_STEP)
	check(updates == [8, 4], "入夜与火焰闪动继续刷新桌面灯光")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var world = WORLD.instantiate()
	root.add_child(world)
	world.set_process(false)
	var oak: Node3D = world.table.get_node("Oak")
	var camera: Camera3D = world.table.get_node("Camera")
	var camera_pose := camera.transform
	var environment_count := 0
	var previous_map: WeakRef
	for map_id: String in LIGHT.MAP_IDS:
		world.set_period(0, false, map_id)
		if previous_map:
			var previous := previous_map.get_ref() as Node
			check(previous == null or previous.get_parent() == null, "旧地图立即移出三维世界，不与当前地图叠加")
		await process_frame
		if previous_map: check(previous_map.get_ref() == null, "旧地图随节点释放")
		check(world.map_id == map_id, "地图标识保持实际选择 " + map_id)
		var map_node: Node3D = world._map_node
		previous_map = weakref(map_node) if map_node else null
		check(map_node != null and map_node.get_parent() == world.table and map_node.has_method("set_atmosphere"), "正式地图节点挂在真实桌面 " + map_id)
		if map_node: _check_corner_props(map_node, camera)
		environment_count += 1
		for period in 4:
			world.set_period(period, false, map_id)
			if map_node: _check_drawer_clearance(map_node, camera)
			check(world._phase == float(period) and camera.transform == camera_pose and world.table.get_node("Oak") == oak, "切时段保留桌面和相机 %s/%d" % [map_id, period])
			check(world.card_tint.r > 0.77 and world.card_tint.g > 0.77 and world.card_tint.b > 0.77, "纸牌在暗地图仍有可读底色")
		for weather in range(LIGHT.WEATHER_KEYS[map_id].size() + 1):
			var seconds: float = world.atmosphere_seconds
			world.set_weather_preview(weather)
			check(world._map_node == map_node and world.atmosphere_seconds == seconds, "天气切换不重建布局、不重置时钟")
			if weather > 0: check(world.weather == LIGHT.WEATHER_KEYS[map_id][weather - 1], "天气索引映射 " + world.weather)
	_check_motion(world)
	world.set_period(0, false, ShortMazeRunState.FOREST)
	world.set_weather_preview(0)
	world.woodland_time = 18.0
	world._draw_light()
	check(world.forest_rain == 1.0 and world.weather == "rain", "沿用原自动阵雨")
	world.woodland_time = 30.0
	world._draw_light()
	check(world.forest_clearing == 1.0 and world.weather == "sunbreak", "沿用原雨后放晴")
	var seconds: float = world.woodland_time
	world._process(0.25)
	check(is_equal_approx(world.woodland_time, seconds + 0.25), "森林时钟只由公共灯光推进一次")
	world.hide()
	world._process(0.5)
	check(is_equal_approx(world.woodland_time, seconds + 0.25), "隐藏桌面不推进可见时钟")
	var visible_tray := Control.new()
	visible_tray.size = Vector2(200, 200)
	root.add_child(visible_tray)
	world.register_atmosphere_view(visible_tray)
	world._process(0.25)
	check(is_equal_approx(world.woodland_time, seconds + 0.5), "隐藏编辑器灯光仍随可见独立托盘推进一次")
	visible_tray.queue_free()
	await process_frame
	world.show()
	world.set_period(3, false)
	world.set_period(0, true)
	world._process(LIGHT.TWILIGHT * 0.5)
	check(world._phase > 3.0 and world._phase < 4.0, "夜晚至上午连续跨越 3→4")
	world._process(LIGHT.TWILIGHT)
	check(world._phase == 0.0, "日出过渡最终回到上午")
	var preview := LAYER.instantiate()
	preview.set_script(LIGHT)
	root.add_child(preview)
	preview.set_period(2, false, LIGHT.BONE_TRIBE)
	check(preview.map_id == LIGHT.BONE_TRIBE and preview._map_node == null, "无 Oak 的编辑器容器只预览灯光")
	check(world._surface_materials.size() >= 1, "真实桌面已注册公共地图表面")
	preview.queue_free()
	world.queue_free()
	await process_frame
	print("桌面地图公共层：%d 检查，%d 失败，已接入地图 %d/4" % [checks, failures, environment_count])
	quit(int(failures > 0))
