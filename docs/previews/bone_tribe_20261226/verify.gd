extends SceneTree

const Map := preload("res://scripts/ui/table_maps/bone_tribe.gd")
var failures := 0
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)

func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var map := Map.new()
	map.set_atmosphere(3.5, "sand", 0.0)
	world.add_child(map)
	_check(map._built and map._weather == "sand", "挂载前的天气与过渡可在 ready 后保留")
	_check(map._fires.size() == 8, "八处实体火盆拥有自身局部灯")
	_check(map.find_children("skull_brazier*", "Node3D", false, false).size() == 8, "八处火盆实体均位于功能框之外")
	for model: Node3D in map.get_children():
		if model.get_child_count() == 0: continue
		for region: Rect2 in Map._function_regions:
			_check(not map._model_bounds(model).intersects(region), "高摆件避让功能框 " + model.name)
	var ground := map.get_node("OrangeClay") as MeshInstance3D
	var normals: PackedVector3Array = ground.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	_check(normals[80 * 163 + 80].y > 0.95, "地表朝上，正常桌面相机可见并接收主光")
	_check(Map._height(Map.PIT) < Map._height(Map.PIT + Vector2(Map.PIT_RADIUS.x * 0.94, 0)) - 0.38, "骨坑底床与堆土具有真实高度差")
	var rng_state := map._rng.state
	var material_count := map._materials.size()
	var children := map.get_child_count()
	var start := Time.get_ticks_usec()
	for i in 480:
		var weather: String = ["clear", "sand", "blood_rain"][i % 3]
		map.set_atmosphere(i / 120.0, weather, i / 60.0)
		_check(map._sand.visible == (weather == "sand") and map._rain.visible == (weather == "blood_rain"), "天气独立切换 %d" % i)
	var average := (Time.get_ticks_usec() - start) / 480.0
	_check(map._rng.state == rng_state, "天气与四时段刷新不消耗布景随机数")
	_check(map.get_child_count() == children and map._materials.size() == material_count, "刷新不重复创建节点和材质")
	map.set_atmosphere(4.0, "unsupported", 9.0)
	_check(map._phase == 0.0 and map._weather == "clear", "4 回到上午，未知天气回落晴天")
	map.set_atmosphere(3.0, "blood_rain", 5.0)
	for batch: MultiMeshInstance3D in [map._sand, map._rain, map._splashes, map._embers]:
		for i in batch.multimesh.instance_count:
			var pose := batch.multimesh.get_instance_transform(i)
			_check(pose.origin.is_finite(), "动态实例坐标有效")
			if pose.basis.determinant() > 0.00001:
				var pixel := Vector2(pose.origin.x * 100.0 + 640.0, (pose.origin.z - 0.03) * 98.480775 + 620.0)
				_check(not Map._reserved(pixel), "动态实例不侵入两侧功能框")
	var reference: WeakRef = weakref(map)
	var fire_reference: WeakRef = weakref(map._fires[0])
	map.queue_free()
	await process_frame
	_check(reference.get_ref() == null and fire_reference.get_ref() == null, "地图与局部光随节点完全释放")
	world.queue_free()
	await process_frame
	print("BONE_TRIBE_VERIFY checks=%d failures=%d average_update_us=%.1f nodes=%d materials=%d" % [checks, failures, average, children, material_count])
	quit(int(failures > 0))
