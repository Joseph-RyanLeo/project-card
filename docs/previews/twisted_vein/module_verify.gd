extends SceneTree

const MAP = preload("res://scripts/ui/table_maps/twisted_vein.gd")
var failures := 0
func _initialize() -> void:
	_run.call_deferred()
func check(value: bool, label: String) -> void:
	print("CHECK ", label, " ", value)
	if not value:
		failures += 1
		push_error(label)
func _run() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(1280, 1240)
	view.own_world_3d = true
	root.add_child(view)
	var camera := Camera3D.new()
	camera.name = "Camera"
	camera.position = Vector3(0, 10.01808, 1.73648)
	camera.rotation_degrees = Vector3(-80, 0, 0)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.size = 12.8
	view.add_child(camera)
	var map := MAP.new()
	map.set_atmosphere(3.0, "mist", 2.0)
	view.add_child(map)
	check(map._ready_for_atmosphere, "地图可无参数挂入真实桌面机位")
	var terrain: MeshInstance3D = map._geometry.get_node("ContinuousLimestone")
	var normals: PackedVector3Array = terrain.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	check(normals[0].y > 0.99, "石灰岩正面与法线朝桌面上方")
	check(map._mist_nodes[0].visible, "挂入前设置的大气保留")
	for phase in [0.0, 1.0, 2.0, 3.0, 3.5, 4.0]:
		map.set_atmosphere(phase, "clear", 5.0)
		var glow: float = map._rift_paint.emission_energy_multiplier
		check(glow == 0.0 if phase in [0.0, 1.0, 4.0] else glow > 0.0, "时段矿晶明暗 %s" % phase)
	for weather in ["clear", "mist", "seep", "quake"]:
		map.set_atmosphere(3.0, weather, 6.0)
		check(map._mist_nodes[0].visible == (weather == "mist"), "独立灵雾 " + weather)
		check(map._drops.visible == (weather == "seep"), "独立渗水 " + weather)
		check(map._falling.visible == (weather == "quake"), "独立落石 " + weather)
	map.set_atmosphere(3.0, "seep", 6.0)
	var before: Transform3D = map._drops.multimesh.get_instance_transform(0)
	map.set_atmosphere(3.0, "seep", 6.5)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		check(before != map._drops.multimesh.get_instance_transform(0), "渗水由公共秒数驱动")
	var old: WeakRef = weakref(map)
	map.queue_free()
	await process_frame
	check(old.get_ref() == null and view.get_child_count() == 1, "切图释放所有局部网格、灯光与天气")
	print("TWISTED_VEIN_MODULE failures=", failures)
	quit(failures)
