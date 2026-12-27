extends RefCounted

## 英雄与指示物功能区的实体底座；抽屉本体独立由map_drawer_body管理。
const FUNCTION_DRESSING_NAME := "MapFunctionAreaDressing"
const PIXELS_PER_METER := 100.0
const CAMERA_COS := 0.984807753 # 与 battle_kit/build.py 的十度俯角补偿一致
const MINIATURE_SCALE := 0.14 # 四图摆件共用等比微缩上限；按边沿空位继续缩小，绝不放大
const MAPS: Array[String] = ["spirit_stained_forest", "twisted_vein", "styx_tomb", "bone_tribe"]


static func apply_function_area(model: Node3D, map_id: String, area_size: Vector2, surface: float, hero: bool) -> void:
	if not is_instance_valid(model): return
	var previous := model.get_node_or_null(FUNCTION_DRESSING_NAME)
	if previous != null:
		model.remove_child(previous)
		previous.queue_free()
	var selected := map_id if map_id in MAPS else MAPS[0]
	var root := Node3D.new()
	root.name = FUNCTION_DRESSING_NAME
	root.process_mode = Node.PROCESS_MODE_DISABLED
	root.set_meta("map_id", selected)
	root.set_meta("native_area_size", area_size)
	root.set_meta("hero", hero)
	model.set_meta("map_id", selected)
	model.add_child(root)
	if hero:
		# 保留圆盘外的桌面。靠两侧添加低矮的地图物件，四角让给柱位。
		root.set_meta("ritual_center", area_size * 0.5)
		match selected:
			"twisted_vein":
				_prop(root, area_size, "res://assets/props/twisted_vein/vein_reef/vein_reef.glb", Vector2(160, 79), Vector3(36, 22, 42), surface - 0.09, 0.4, false)
			"styx_tomb":
				_prop(root, area_size, "res://assets/props/styx_tomb/tomb_rose_skull/tomb_rose_skull.glb", Vector2(20, 81), Vector3(33, 23, 28), surface - 0.09, -0.3, false)
			"bone_tribe":
				_prop(root, area_size, "res://assets/props/bone_tribe/tribe_ribcage/tribe_ribcage.glb", Vector2(163, 81), Vector3(30, 20, 34), surface - 0.09, PI * 0.5, false)
			_:
				_prop(root, area_size, "res://assets/props/woodland/15_root/15_root.glb", Vector2(25, 76), Vector3(21, 19, 54), surface - 0.09, PI * 0.5, false)
				_prop(root, area_size, "res://assets/props/woodland/31_fern/31_fern.glb", Vector2(160, 85), Vector3(35, 21, 40), surface - 0.09, -0.2, false)
		return
	var colors: Array[Color]
	match selected:
		"twisted_vein": colors = [Color("4d606d"), Color("273c4c"), Color("829092"), Color("34404e")]
		"styx_tomb": colors = [Color("466158"), Color("263e34"), Color("8daaa2"), Color("a8ae91")]
		"bone_tribe": colors = [Color("905b3c"), Color("573b2c"), Color("b9ad82"), Color("703c31")]
		_: colors = [Color("3c5d4b"), Color("25473e"), Color("74836a"), Color("414437")]
	var body := _material("FunctionBody", colors[0])
	var bed := _material("FunctionRecess", colors[1])
	var trim := _material("FunctionRim", colors[2], 0.15 if selected == "twisted_vein" else 0.0)
	var accent := _material("FunctionAccent", colors[3])
	var w := area_size.x
	var h := area_size.y
	var floor_height := surface - 0.05
	var outline := _cut_rect(Rect2(1, 2, w - 2, h - 4), 7.0 if selected != "bone_tribe" else 12.0)
	_prism(root, area_size, outline, surface - 0.14, 0.09, body, false)
	# 原指示物195×189内的173×135置物区不挪动；四面高边与槽底形成实在的深浅。
	_block(root, area_size, Rect2(12, 40, 173, 135), floor_height - 0.02, 0.02, bed, false)
	_block(root, area_size, Rect2(5, 7, 187, 32), floor_height, 0.075, body, false)
	_block(root, area_size, Rect2(5, 39, 7, 136), floor_height, 0.075, body, false)
	_block(root, area_size, Rect2(185, 39, 7, 136), floor_height, 0.075, body, false)
	_prism(root, area_size, _cut_rect(Rect2(5, 175, 187, 10), 3.0), floor_height, 0.075, body, false)
	_prism(root, area_size, _cut_rect(Rect2(44, 10, 108, 23), 3.0), surface + 0.025, 0.012, bed, false)
	root.set_meta("storage_rect", Rect2(12, 40, 173, 135))
	# 四图的整面纹理、边沿轮廓和摆件位置分别设计；高摆件只放在不承载操作的边框。
	match selected:
		"twisted_vein":
			var start := 42.0
			for row: int in 4:
				for column: int in 4:
					var rect := Rect2(13 + column * 41.0 + (3.0 if row % 2 != 0 else 0.0), start + row * 33.0, 38, 30)
					if rect.end.x < w - 12 and rect.end.y < h - 10:
						_prism(root, area_size, _cut_rect(rect, 2.0), floor_height + 0.001, 0.005, body, false)
			for x: float in [7.0, w - 8.0]:
				_block(root, area_size, Rect2(x, 42, 2, h - (53)), surface + 0.025, 0.018, accent, false)
			for y: int in range(47, int(h - 12), 25):
				_block(root, area_size, Rect2(5, y, 7, 3), surface + 0.026, 0.012, trim, false)
				_block(root, area_size, Rect2(w - 12, y, 7, 3), surface + 0.026, 0.012, trim, false)
			_prop(root, area_size, "res://assets/props/twisted_vein/vein_reef/vein_reef.glb", Vector2(171, 22), Vector3(23, 13, 18), surface + 0.03, 0.4, false)
		"styx_tomb":
			var start := 43.0
			for row: int in 4:
				var y := start + row * 32.0
				if y + 28 < h - 10:
					for column: int in 3:
						_prism(root, area_size, _cut_rect(Rect2(14 + column * 52, y, 49, 28), 2.0), floor_height + 0.001, 0.005, body, false)
			_prism(root, area_size, PackedVector2Array([Vector2(6, 40), Vector2(12, 50), Vector2(10, h - 16), Vector2(6, h - 12)]), surface + 0.026, 0.009, trim, false)
			_prop(root, area_size, "res://assets/props/styx_tomb/tomb_rose_skull/tomb_rose_skull.glb", Vector2(172, 22), Vector3(19, 14, 18), surface + 0.026, -0.3, false)
			_prop(root, area_size, "res://assets/props/styx_tomb/tomb_frost_bones/tomb_frost_bones.glb", Vector2(25, h - 10), Vector3(27, 9, 11), surface + 0.026, 0.1, false)
		"bone_tribe":
			for y: int in range(45, int(h - 12), 29):
				_prism(root, area_size, PackedVector2Array([Vector2(4, y), Vector2(11, y + 4), Vector2(12, y + 20), Vector2(7, y + 25), Vector2(3, y + 19)]), surface + 0.022, 0.025, body, false)
				_block(root, area_size, Rect2(w - 10, y + 4, 3, 8), surface + 0.025, 0.04, trim, false)
			_prism(root, area_size, PackedVector2Array([Vector2(24, h - 39), Vector2(61, h - 34), Vector2(122, h - 37), Vector2(150, h - 28), Vector2(91, h - 30), Vector2(51, h - 26)]), floor_height + 0.007, 0.002, accent, false)
			_prop(root, area_size, "res://assets/props/bone_tribe/tribe_bone_pile/tribe_bone_pile.glb", Vector2(170, 22), Vector3(24, 13, 19), surface + 0.026, 0.0, false)
		_:
			_prism(root, area_size, PackedVector2Array([Vector2(5, 39), Vector2(11, 48), Vector2(9, h * 0.7), Vector2(13, h - 16), Vector2(8, h - 10), Vector2(4, h * 0.68)]), surface + 0.025, 0.022, accent, false)
			_prism(root, area_size, PackedVector2Array([Vector2(w - 11, 42), Vector2(w - 5, 40), Vector2(w - 4, h - 14), Vector2(w - 10, h - 10), Vector2(w - 8, h * 0.7)]), surface + 0.025, 0.016, trim, false)
			_prop(root, area_size, "res://assets/props/woodland/08_crag/08_crag.glb", Vector2(170, 22), Vector3(24, 13, 18), surface + 0.026, -0.2, false)
			_prop(root, area_size, "res://assets/props/woodland/15_root/15_root.glb", Vector2(35, h - 11), Vector3(42, 11, 12), surface + 0.026, 0.0, false)
			_prism(root, area_size, PackedVector2Array([Vector2(19, 50), Vector2(24, 49), Vector2(22, 105), Vector2(28, 164), Vector2(22, 169), Vector2(17, 104)]), floor_height + 0.007, 0.001, accent, false)


static func _point(pixel: Vector2, size: Vector2, height: float, mirrored: bool) -> Vector3:
	var x := size.x - pixel.x if mirrored else pixel.x
	return Vector3((x - size.x * 0.5) / PIXELS_PER_METER, height, (pixel.y - size.y * 0.5) / (PIXELS_PER_METER * CAMERA_COS))


static func _material(label: String, color: Color, metal: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.resource_name = label
	material.albedo_color = color
	material.roughness = 0.9
	material.metallic = metal
	material.metallic_specular = 0.2
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


static func _block(root: Node3D, size: Vector2, rect: Rect2, top: float, height: float, material: StandardMaterial3D, mirrored: bool) -> void:
	var box := BoxMesh.new()
	box.size = Vector3(rect.size.x / PIXELS_PER_METER, height, rect.size.y / (PIXELS_PER_METER * CAMERA_COS))
	var part := MeshInstance3D.new()
	part.mesh = box
	part.material_override = material
	part.position = _point(rect.get_center(), size, top + height * 0.5, mirrored)
	root.add_child(part)


static func _cut_rect(rect: Rect2, cut: float) -> PackedVector2Array:
	var a := rect.position
	var b := rect.end
	return PackedVector2Array([a + Vector2(cut, 0), Vector2(b.x - cut, a.y), Vector2(b.x, a.y + cut), Vector2(b.x, b.y - cut), b - Vector2(cut, 0), Vector2(a.x + cut, b.y), Vector2(a.x, b.y - cut), a + Vector2(0, cut)])


static func _prism(root: Node3D, size: Vector2, polygon: PackedVector2Array, top: float, height: float, material: StandardMaterial3D, mirrored: bool) -> void:
	var triangles := Geometry2D.triangulate_polygon(polygon)
	if triangles.is_empty(): return
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for offset: int in range(0, triangles.size(), 3):
		tool.set_normal(Vector3.UP)
		var order: Array[int] = [triangles[offset], triangles[offset + 2], triangles[offset + 1]]
		if mirrored: order.reverse()
		for index: int in order:
			tool.add_vertex(_point(polygon[index], size, top + height, mirrored))
	for index: int in polygon.size():
		var a := _point(polygon[index], size, top, mirrored)
		var b := _point(polygon[(index + 1) % polygon.size()], size, top, mirrored)
		var normal := Vector3((b - a).z, 0, -(b - a).x).normalized()
		if mirrored: normal = -normal
		var vertices: Array[Vector3] = [a, b, b + Vector3.UP * height, a, b + Vector3.UP * height, a + Vector3.UP * height]
		if mirrored:
			for first: int in [0, 3]:
				var swap := vertices[first + 1]
				vertices[first + 1] = vertices[first + 2]
				vertices[first + 2] = swap
		for vertex: Vector3 in vertices:
			tool.set_normal(normal)
			tool.add_vertex(vertex)
	var part := MeshInstance3D.new()
	part.mesh = tool.commit()
	part.material_override = material
	root.add_child(part)


static func _prop(root: Node3D, size: Vector2, path: String, pixel: Vector2, fit_pixels: Vector3, top: float, yaw: float, mirrored: bool) -> void:
	var scene := load(path) as PackedScene
	if scene == null: return
	var miniature := scene.instantiate() as Node3D
	if miniature == null: return
	var wrapper := Node3D.new()
	wrapper.name = path.get_file().get_basename()
	miniature.rotation.y = -yaw if mirrored else yaw
	wrapper.add_child(miniature)
	var points: Array[Vector3] = []
	_collect_mesh_bounds(miniature, Transform3D.IDENTITY, points)
	if points.is_empty():
		wrapper.free()
		return
	var bounds := AABB(points[0], Vector3.ZERO)
	for point: Vector3 in points: bounds = bounds.expand(point)
	var limits := Vector3(fit_pixels.x, fit_pixels.y, fit_pixels.z / CAMERA_COS) / PIXELS_PER_METER
	var factor := MINIATURE_SCALE
	for axis: int in 3:
		if bounds.size[axis] > 0.00001: factor = minf(factor, limits[axis] / bounds.size[axis])
	miniature.position -= Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
	wrapper.scale = Vector3.ONE * factor
	wrapper.position = _point(pixel, size, top + 0.002, mirrored)
	wrapper.set_meta("source_asset", path)
	wrapper.set_meta("miniature_scale", factor)
	root.add_child(wrapper)


static func _collect_mesh_bounds(node: Node, inherited: Transform3D, points: Array[Vector3]) -> void:
	var pose := inherited
	if node is Node3D: pose = inherited * (node as Node3D).transform
	if node is MeshInstance3D:
		var part := node as MeshInstance3D
		if part.mesh != null:
			var bounds := part.get_aabb()
			for corner: int in 8: points.append(pose * bounds.get_endpoint(corner))
	for child: Node in node.get_children(): _collect_mesh_bounds(child, pose, points)
