extends SceneTree

## 只挂正式 WoodWorld，不读本局或偏好。窗口模式还对比每个抽屉对应的局部像素。
const WORLD := preload("res://scenes/ui/WoodWorld.tscn")
const MINE := preload("res://scripts/ui/table_maps/twisted_vein.gd")
const DRAWER := preload("res://scenes/ui/ResourceDrawer.tscn")
const AREAS := [Rect2i(10, 160, 175, 161), Rect2i(10, 455, 175, 181), Rect2i(1093, 5, 187, 177), Rect2i(1093, 390, 117, 125)]
var _failures := 0
var _checks := 0
var _world: Control
var _map: MINE


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error(label)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	_world = WORLD.instantiate()
	root.add_child(_world)
	_world.set_period(1, false, ShortMazeRunState.MINE)
	_world.set_process(false)
	_map = _world._map_node
	var hands := _map._geometry.get_node("TwistedDeadHands") as MultiMeshInstance3D
	var rail := _map._geometry.get_node("BrokenHaulageTrack") as MeshInstance3D
	var drawer := DRAWER.instantiate()
	var floor_y: float = drawer.elevation
	drawer.free()
	for name in ["BrokenHaulageTrack", "LayeredLimestone", "FracturedWalls", "CalciteSeams"]:
		var mesh := _map._geometry.get_node(name) as GeometryInstance3D
		var box := mesh.global_transform * mesh.get_aabb()
		_check(box.end.y < floor_y, "%s 的最高点低于真实抽屉底面" % name)
	_check(rail.mesh.get_surface_count() == 1 and hands.multimesh.mesh.get_surface_count() == 1, "铁轨与手各自合批")
	var rocks := _map._geometry.get_node("LayeredLimestone") as MultiMeshInstance3D
	_check(rocks.multimesh.instance_count == 1 and rocks.material_override == _map._falling.material_override
		and rocks.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "整块岩片与落石共用实例材质，保留地形投影")
	var lamps := 0
	for part: MeshInstance3D in _map._geometry.find_children("*", "MeshInstance3D", false, false):
		if part.mesh.resource_path.contains("/vein_handlamp/"): lamps += 1
	_check(lamps == 2, "抽屉外的两盏矿灯均通过卧放后的投影净空检查")
	var slots := {}
	# 无窗口后端不保存 MultiMesh 的 GPU 缓冲，实例实际响应在下方图形模式逐区核对。
	for hand: Array in MINE.HANDS: slots[hand[0]] = true
	_check(slots.size() == 4 and hands.multimesh.instance_count == MINE.HANDS.size(), "四个抽屉各有对应的手")
	var sample := Vector4(0.2, 0.6, 1.0, 0.0)
	_map.set_drawer_openness(sample)
	_map.set_atmosphere(1, "clear", 1.0)
	_check(_map._hand_paint.get_shader_parameter("drawers") == sample, "时钟刷新保留各自的抽屉进度")
	_check(is_zero_approx(_map._rift_paint.emission_energy_multiplier), "正午没有裂口自发光")
	_check(_map._vein_light.visible and not _map._lamp.visible and not _map._vein_light.shadow_enabled and not _map._lamp.shadow_enabled,
		"白天仅蓝晶保留无阴影的着色组合")
	_map.set_atmosphere(1.05, "clear", 1.0)
	_check(_map._vein_light.light_energy == 0.0 and _map._lamp.light_energy == 0.0, "低于亮度阈值时两盏灯完全熄灭")
	_map.set_atmosphere(2.01, "clear", 1.0)
	_check(_map._vein_light.light_energy > 0.0 and not _map._lamp.visible, "黄昏先有蓝晶反光，矿灯仍熄灭")
	_map.set_atmosphere(3, "mist", 2.0)
	_check(is_equal_approx(_map._lamp.light_energy, 0.75 + 0.035 * sin(6.8))
		and is_equal_approx(_map._vein_light.light_energy, (0.96 + 0.04 * sin(2.6)) * 0.48), "入夜后两盏灯沿用各自的强度和闪动曲线")
	_check(_map._rift_paint.emission_energy_multiplier > 1.0 and _map._mist.visible, "夜间晶芯和雾带")
	_check(_map._mist.multimesh.instance_count == MINE.MIST_POINTS.size()
		and _map._mist_paint.get_shader_parameter("seconds") == 2.0, "雾带完整合批，使用当前布景时间")
	_check(_map._fault_paint.get_shader_parameter("glow") == 1.0, "夜晚两岸接收矿光")
	_map.set_atmosphere(3.5, "seep", 3.0)
	_check(not _map._mist.visible and _map._drops.visible and _map._ripples.visible
		and _map._fault_paint.get_shader_parameter("glow") == 0.5, "破晓过渡和渗水，整批雾带收起")
	_map.set_atmosphere(0.0, "quake", 1.75)
	_check(_map._falling.visible and not _map._drops.visible, "切换地震时关闭渗水")
	if DisplayServer.get_name() != "headless":
		var raised := await _render(Vector4.ZERO, 2.0)
		var waved := await _render(Vector4.ZERO, 4.1)
		for k in 4:
			var amounts := Vector4.ZERO
			amounts[k] = 1.0
			var pressed := await _render(amounts, 2.0)
			amounts[k] = 0.32
			var half := await _render(amounts, 2.0)
			var restored := await _render(Vector4.ZERO, 2.0)
			_check(_different(raised, waved, k), "公共秒数驱动第 %d 组舞动" % k)
			_check(_different(raised, half, k) and _different(half, pressed, k), "第 %d 组倒伏有中间姿态" % k)
			_check(not _different(raised, restored, k), "抽屉收起后第 %d 组恢复原姿势" % k)
			for other in 4:
				if other != k: _check(not _different(raised, pressed, other), "%d 抽屉没有压低 %d 的手" % [k, other])
	var before: WeakRef = weakref(_map)
	# 图形模式从 frame_post_draw 返回，此时本帧的延迟释放可能已结束。
	_world.queue_free()
	for i in 2: await process_frame
	_check(before.get_ref() == null, "桌面关闭后释放全部矿洞节点")
	print("矿洞地景与抽屉联动 %d 检查，%d 失败" % [_checks, _failures])
	quit(int(_failures > 0))


func _render(amounts: Vector4, seconds: float) -> Image:
	_map.set_drawer_openness(amounts)
	_map.set_atmosphere(1, "clear", seconds)
	_world.table.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	return _world.table.get_texture().get_image()


func _different(a: Image, b: Image, slot: int) -> bool:
	var changed := 0
	var region: Rect2i = AREAS[slot]
	for y in range(region.position.y, region.end.y, 2):
		for x in range(region.position.x, region.end.x, 2):
			if absf(a.get_pixel(x, y).get_luminance() - b.get_pixel(x, y).get_luminance()) > 0.055:
				changed += 1
				if changed >= 38: return true
	return false
