extends Node3D

## 扭曲矿脉整桌微缩地景。所有坐标为 WoodWorld 的 1280×1240 桌面逻辑像素。
## 灯光与相机归公共桌面；本节点只拥有地貌、摆件、局部矿灯和确定性天气。
const FunctionLayout = preload("res://scripts/ui/map_function_layout.gd")
const DESIGN_SIZE := Vector2(1280, 1240)
const SURFACE_Y := 0.211 # 橡木最高面约 0.188，石灰岩薄层覆盖其上
const PROP_ROOT := "res://assets/props/twisted_vein/%s/%s.glb"
const Atmosphere := preload("res://scripts/ui/table_atmosphere.gd")
const LIMESTONE := preload("res://scripts/ui/table_maps/twisted_vein/limestone.gdshader")
const MIST := preload("res://scripts/ui/table_maps/twisted_vein/mist.gdshader")
const Hand = preload("res://scripts/ui/table_maps/twisted_vein/hand.gd")
const HAND_PAINT = preload("res://scripts/ui/table_maps/twisted_vein/hand.gdshader")
const Rail = preload("res://scripts/ui/table_maps/twisted_vein/rail.gd")
const MIST_POINTS := [Vector2(56, 280), Vector2(1200, 128), Vector2(84, 599), Vector2(1184, 453), Vector2(333, 935)]
# x、y 为标注图的桌面像素，z 是单侧裂口宽度。支脉起点复用干线的折点，棋盘下也连续。
const FISSURES := [
	[Vector3(-28, 155, 24), Vector3(24, 210, 27), Vector3(49, 257, 23), Vector3(88, 295, 40),
		Vector3(145, 297, 29), Vector3(203, 276, 16), Vector3(371, 310, 23), Vector3(579, 304, 12),
		Vector3(870, 318, 18), Vector3(1023, 304, 23), Vector3(1100, 242, 28), Vector3(1141, 189, 34),
		Vector3(1185, 144, 42), Vector3(1242, 111, 26), Vector3(1310, 59, 40)],
	[Vector3(1141, 189, 8), Vector3(1177, 226, 18), Vector3(1123, 278, 22), Vector3(1051, 351, 14),
		Vector3(758, 409, 19), Vector3(475, 478, 26), Vector3(617, 497, 15), Vector3(426, 541, 15),
		Vector3(200, 557, 26), Vector3(145, 580, 31), Vector3(82, 607, 41), Vector3(19, 606, 29), Vector3(-22, 636, 34)],
	[Vector3(88, 295, 8), Vector3(104, 348, 10), Vector3(167, 375, 12), Vector3(228, 484, 22), Vector3(200, 557, 14)],
	[Vector3(82, 607, 9), Vector3(135, 657, 9), Vector3(115, 698, 12), Vector3(66, 709, 10), Vector3(-21, 686, 14)],
	[Vector3(1051, 351, 11), Vector3(1099, 365, 13), Vector3(1123, 416, 22), Vector3(1101, 461, 5), Vector3(1074, 470, 0.5)],
	[Vector3(1177, 226, 10), Vector3(1225, 191, 7), Vector3(1258, 194, 5), Vector3(1303, 164, 13)],
	[Vector3(1242, 111, 14), Vector3(1191, 66, 9), Vector3(1184, 39, 7), Vector3(1134, -8, 16)],
	[Vector3(49, 257, 7), Vector3(66, 232, 5), Vector3(61, 214, 2.4), Vector3(78, 188, 0.25)],
	[Vector3(145, 297, 6), Vector3(161, 270, 5), Vector3(157, 238, 1.5), Vector3(170, 221, 0.5)],
	[Vector3(19, 606, 8), Vector3(38, 577, 5), Vector3(29, 553, 2.5), Vector3(42, 531, 0.4)],
	[Vector3(145, 580, 7), Vector3(152, 533, 6), Vector3(134, 522, 2.5), Vector3(139, 494, 0.4)],
	[Vector3(1185, 144, 8), Vector3(1170, 94, 4), Vector3(1141, 89, 3), Vector3(1129, 48, 0.35)],
	[Vector3(1101, 461, 4), Vector3(1061, 706, 6), Vector3(1022, 789, 13), Vector3(1044, 1005, 6),
		Vector3(1103, 1034, 4), Vector3(1219, 1014, 13), Vector3(1312, 955, 21)],
]
# 下标依次是左上资源、左下法术、右上法术、右下资源。每项为裂口中心、朝向、比例和手性。
const HANDS := [
	[0, Vector2(88, 295), 0.37, 1.12, 1.0], [0, Vector2(145, 297), -0.025, 0.63, -1.0],
	[1, Vector2(72, 607), 0.04, 1.09, -1.0], [1, Vector2(149, 580), 0.41, 0.81, 1.0],
	[2, Vector2(1185, 144), 0.42, 1.16, -1.0], [2, Vector2(1240, 111), 0.21, 0.67, 1.0],
	[3, Vector2(1123, 416), -2.05, 0.81, 1.0],
]
var _drawers := Vector4.ZERO
var _hand_paint := ShaderMaterial.new()
var _fault_paint := ShaderMaterial.new()
var _crags := SurfaceTool.new()
var _crystals := SurfaceTool.new()
var _weather_points := PackedVector2Array()
var _origin := Vector3.ZERO
var _camera: Camera3D
var _dx := Vector3.RIGHT * 0.01
var _dy := Vector3.BACK * 0.01
var _ground: ShaderMaterial
var _rock_paint: StandardMaterial3D
var _rift_paint: StandardMaterial3D
var _ore_paints: Array[StandardMaterial3D] = []
var _lamp_paints: Array[StandardMaterial3D] = []
var _lamp: OmniLight3D
var _vein_light: OmniLight3D
var _mist: MultiMeshInstance3D
var _mist_paint := ShaderMaterial.new()
var _stones: SurfaceTool
var _sparks: MultiMeshInstance3D
var _drops: MultiMeshInstance3D
var _ripples: MultiMeshInstance3D
var _falling: MultiMeshInstance3D
var _pool_paint: StandardMaterial3D
var _pools: Node3D
var _geometry := Node3D.new()
var _ready_for_atmosphere := false
var _pending := [0.0, "clear", 0.0]
var _mesh_cache: Dictionary = {}
var _material_cache: Dictionary = {}
var _reserved_regions: Array[Rect2] = FunctionLayout.reserved_regions("twisted_vein")


func _ready() -> void:
	name = "TwistedVein"
	_reserved_regions.append_array([Rect2(0, 0, 135, 157), Rect2(1130, 587, 119, 127)])
	_camera = get_parent().get_node_or_null("Camera") as Camera3D
	if _camera:
		# 使用真实相机的桌面交点，视口采样倍率不参与布局。
		var viewport := _camera.get_viewport()
		var pixel_scale := Vector2(viewport.size) / DESIGN_SIZE
		var ray := _camera.project_ray_normal(Vector2.ZERO)
		var start := _camera.project_ray_origin(Vector2.ZERO)
		_origin = start + ray * ((SURFACE_Y - start.y) / ray.y)
		_dx = _camera.project_ray_origin(Vector2(pixel_scale.x, 0)) - start
		_dy = _camera.project_ray_origin(Vector2(0, pixel_scale.y)) - start
		_dx -= ray * (_dx.y / ray.y)
		_dy -= ray * (_dy.y / ray.y)
	_geometry.name = "LimestoneAndMine"
	add_child(_geometry)
	_make_materials()
	_make_ground()
	_stones = SurfaceTool.new()
	_stones.begin(Mesh.PRIMITIVE_TRIANGLES)
	_crags.begin(Mesh.PRIMITIVE_TRIANGLES)
	_crystals.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in FISSURES.size(): _make_fissure(FISSURES[i], i)
	_make_scenery()
	# 岩片已合成一整块。用一个白色实例保留顶点色，和落石共用同一套昼夜着色程序。
	_stones.generate_normals()
	var rocks := _multimesh("LayeredLimestone", 1, _stones.commit(), _rock_paint, _geometry)
	rocks.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
	rocks.multimesh.set_instance_color(0, Color.WHITE)
	rocks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_mesh(_crags, _fault_paint, "FracturedWalls", _geometry).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh(_crystals, _rift_paint, "CalciteSeams", _geometry).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stones = null
	_crags = null
	_crystals = null
	_make_weather()
	_ready_for_atmosphere = true
	set_atmosphere(_pending[0], _pending[1], _pending[2])


func _point(pixel: Vector2, rise: float = 0.0) -> Vector3:
	return _origin + _dx * pixel.x + _dy * pixel.y + Vector3.UP * rise


func _paint(color: Color, rough: float = 0.9) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	mat.metallic_specular = 0.18
	return mat


func _make_materials() -> void:
	_ground = ShaderMaterial.new()
	_ground.shader = LIMESTONE
	_rock_paint = _paint(Color("99a1bd"))
	_rock_paint.vertex_color_use_as_albedo = true
	_hand_paint.shader = HAND_PAINT
	_fault_paint.shader = LIMESTONE
	_fault_paint.set_shader_parameter("fault", true)
	set_drawer_openness(_drawers)
	_rift_paint = _paint(Color("a0d5f5"), 0.42)
	_rift_paint.vertex_color_use_as_albedo = true
	_rift_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_rift_paint.emission_enabled = true
	_rift_paint.emission = Color("44d6ff")
	_rift_paint.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	_ore_paints.append(_rift_paint)


func _mesh(builder: SurfaceTool, paint: Material, title: String, parent: Node3D) -> MeshInstance3D:
	builder.generate_normals()
	var node := MeshInstance3D.new()
	node.name = title
	node.mesh = builder.commit()
	node.material_override = paint
	parent.add_child(node)
	return node


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tint: Color = Color.WHITE) -> void:
	st.set_color(tint)
	# Godot 正面使用顺时针顶点序，交换后法线与桌面上方一致。
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(b)


func _make_ground() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in 31:
		for x in 32:
			var points: Array[Vector3] = []
			for corner in [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)]:
				var pixel: Vector2 = (Vector2(x, y) + corner) * 40.0
				var relief := 0.004 * sin(pixel.x * 0.043) * sin(pixel.y * 0.031)
				points.append(_point(pixel, relief))
			_tri(st, points[0], points[1], points[2])
			_tri(st, points[0], points[2], points[3])
	_mesh(st, _ground, "ContinuousLimestone", _geometry).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _rock(pixel: Vector2, radius: float, height: float, seed_value: float) -> void:
	# 三层不等径岩片有真实断面，统一并入一个网格，避免碎石各占一个 draw call。
	var rings: Array[PackedVector3Array] = []
	for level in 3:
		var ring := PackedVector3Array()
		for j in 7:
			var angle := float(j) * TAU / 7.0 + seed_value
			var extent: float = radius * (0.86 + 0.16 * sin(seed_value * 8.0 + j * 9.3)) * [0.92, 1.0, 0.64][level]
			var p := pixel + Vector2(cos(angle), sin(angle) * 0.7) * extent
			ring.append(_point(p, height * [0.0, 0.65, 1.0][level]))
		rings.append(ring)
	for j in 7:
		var next := (j + 1) % 7
		for level in 2:
			var tint := Color(0.71, 0.73, 0.79).lerp(Color(0.97, 0.98, 1.0), float(level) * 0.42 + 0.12 * sin(seed_value + j))
			_tri(_stones, rings[level][j], rings[level + 1][next], rings[level][next], tint)
			_tri(_stones, rings[level][j], rings[level + 1][j], rings[level + 1][next], tint)
		var peak := Color("94a1c2").lerp(Color("eff0f3"), 0.45 + 0.28 * sin(seed_value * 2.3) + 0.15 * sin(j))
		_tri(_stones, rings[2][j], _point(pixel, height * 1.09), rings[2][next], peak)


func _make_fissure(path: Array, index: int) -> void:
	# 错落的裂口用连续横截面铺出沟底、两层内壁和断面。高差止于抽屉底部以下。
	var samples := PackedVector3Array()
	for segment in path.size() - 1:
		var a: Vector3 = path[segment]
		var b: Vector3 = path[segment + 1]
		var span := Vector2(b.x - a.x, b.y - a.y)
		var steps := maxi(2, ceili(span.length() / 14.0))
		for j in steps:
			var noise := sin(float(samples.size()) * 83.37 + segment * 4.03 + index)
			var t := (float(j) + (0.27 * noise if j != 0 else 0.0)) / steps
			var v := a.lerp(b, t)
			var kink := sin(float(samples.size()) * 4.93 + index + noise * 1.28) * sin(t * PI)
			var shift := span.normalized().orthogonal() * kink * minf(5.0, v.z * 0.38)
			samples.append(Vector3(v.x + shift.x, v.y + shift.y, v.z))
	samples.append(path.back())
	var last := PackedVector3Array()
	var distance := 0.0
	var levels := [-1.28, -1.04, -0.91, -0.74, -0.53, -0.064, 0.064, 0.53, 0.74, 0.91, 1.04, 1.28]
	var heights := [0.0, 0.074, 0.14, 0.095, 0.015, 0.025, 0.025, 0.016, 0.083, 0.146, 0.061, 0.0]
	var facets := [Color("51596e"), Color("898e9e"), Color("46475f"), Color("202340"), Color("0a1026"), Color("3c8ba6"),
		Color("0a1026"), Color("161c34"), Color("323c58"), Color("777e93"), Color("444e63")]
	for i in samples.size():
		var v := samples[i]
		var n := float(index * 127 + i)
		var pixel := Vector2(v.x, v.y)
		var delta := samples[mini(i + 1, samples.size() - 1)] - samples[maxi(i - 1, 0)]
		var across := Vector2(delta.x, delta.y).normalized().orthogonal()
		var width := v.z * (0.92 + 0.16 * sin(n * 2.79 + sin(n * 5.1)))
		var shift := width * 0.21 * sin(n * 1.9)
		var joint := smoothstep(0.0, 3.0, float(i)) if index > 0 else 1.0
		var strip := PackedVector3Array()
		for k in levels.size():
			var u: float = levels[k]
			var shelf := smoothstep(0.32, 1.0, absf(u))
			var cut := width * u * (1.0 + 0.14 * sin(n * 1.46 + signf(u) * 2.0 + k * 0.59))
			var tip := pixel + across * (cut + shift * (1.0 - shelf))
			var rise := 0.007 + float(index) * 0.0005 + float(heights[k]) * minf(1.0, width / 14.0) * (0.81 + 0.18 * sin(n * 3.1 + k))
			rise *= lerpf(1.0, joint, shelf)
			strip.append(_point(tip, rise))
		if not last.is_empty():
			var previous := samples[i - 1]
			var next := distance + pixel.distance_to(Vector2(previous.x, previous.y)) * 0.01
			for k in levels.size() - 1:
				_crags.set_color(facets[k].darkened(0.12 + 0.12 * sin(n * 8.1 + k)))
				_fault_vertex(last[k], levels[k], distance)
				_fault_vertex(strip[k + 1], levels[k + 1], next)
				_fault_vertex(strip[k], levels[k], next)
				_fault_vertex(last[k], levels[k], distance)
				_fault_vertex(last[k + 1], levels[k + 1], distance)
				_fault_vertex(strip[k + 1], levels[k + 1], next)
			distance = next
		last = strip
		if _reserved(pixel, 4) or (pixel.x > 221 and pixel.x < 1059): continue
		_weather_points.append(pixel)
		if width > 6.0:
			var side := -1.0 if sin(n * 2.3) < 0.0 else 1.0
			var bank := pixel + across * side * (width * 1.12 + 4.0)
			if not _reserved(bank, 13) and not Rect2(1140, 270, 90, 48).has_point(bank):
				_rock(bank, 7.8 + 4.7 * cos(n * 1.9), 0.108 + 0.06 * sin(n * 3.1), n)
				if i % 5 == 1 and not _reserved(bank, 26): _mineral(bank, 0.64 + 0.31 * cos(n), n)


func _fault_vertex(point: Vector3, u: float, distance: float) -> void:
	_crags.set_uv(Vector2(u, distance))
	_crags.add_vertex(point)


func _mineral(pixel: Vector2, scale_factor: float, twist: float) -> void:
	# 倾斜的五棱晶束，朝外一侧有锋面反光；共用裂口晶芯网格与夜光。
	for j in 3:
		var angle := twist + j * 2.36
		var along := Vector2.from_angle(angle)
		var center := pixel + along * 6.5 * scale_factor
		var apex := center + along * scale_factor * (10.8 + j * 4.2)
		var tip := _point(apex, 0.188 * scale_factor)
		var collar := center.lerp(apex, 0.67)
		for k in 5:
			var a := Vector2.from_angle(angle + k * TAU / 5.0) * scale_factor * 5.1
			var b := Vector2.from_angle(angle + (k + 1) * TAU / 5.0) * scale_factor * 5.1
			var c := _point(collar + a, 0.156 * scale_factor)
			var d := _point(collar + b, 0.156 * scale_factor)
			var tint := Color("15388a").lerp(Color("70f8ff"), 0.5 + 0.46 * sin(k * 1.4 + twist))
			_tri(_crystals, _point(center + a), c, d, tint)
			_tri(_crystals, _point(center + a), d, _point(center + b), tint)
			_tri(_crystals, c, tip, d, tint.lightened(0.34))


func _prop(id: String, pixel: Vector2, width: float, yaw: float = 0.0) -> Node3D:
	var asset := "vein_" + id
	if not _mesh_cache.has(asset):
		var packed := load(PROP_ROOT % [asset, asset]) as PackedScene
		if not packed: return null
		var source := packed.instantiate()
		var meshes := source.find_children("*", "MeshInstance3D", true, false)
		if meshes.is_empty():
			source.free()
			return null
		_mesh_cache[asset] = meshes[0].mesh
		source.free()
	var model := MeshInstance3D.new()
	model.name = asset
	model.mesh = _mesh_cache[asset]
	var bounds := model.mesh.get_aabb()
	var ratio := width * 0.01 / maxf(0.01, bounds.size.x)
	model.scale = Vector3.ONE * ratio
	model.rotation.y = deg_to_rad(yaw)
	model.position = _point(pixel, 0.012)
	if id == "handlamp":
		# 卧放后再投影检查，确保灯柄也避开英雄、抽屉和库存托盘。
		model.rotation_degrees.x = -65
		model.position.y += 0.12
	_geometry.add_child(model)
	if width < 60: model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _scenery_clear(model):
		model.free()
		return null
	for i in model.mesh.get_surface_count():
		var source := model.mesh.surface_get_material(i) as StandardMaterial3D
		if not source: continue
		var title := source.resource_name
		if not _material_cache.has(title):
			var paint := source.duplicate() as StandardMaterial3D
			paint.emission_enabled = false
			paint.metallic_specular = 0.16 if title == "Stone" else 0.42
			paint.roughness = 0.88 if title == "Stone" else maxf(0.38, paint.roughness)
			if title in ["Crystal", "Verdigris", "Gill", "Firefly"]:
				paint.emission_enabled = true
				paint.emission = Color("5dceff")
				paint.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
				_ore_paints.append(paint)
			elif title in ["Lantern", "Firelight"]:
				paint.emission_enabled = true
				paint.emission = Color("ffc078")
				_lamp_paints.append(paint)
			_material_cache[title] = paint
		model.set_surface_override_material(i, _material_cache[title])
	return model


func _make_scenery() -> void:
	_make_low_rail()
	_make_hands()
	# 保留角落的既有原模和投影留白，矿车沿收藏侧弯轨的切线摆放。
	_prop("azure", Vector2(162, 121), 40, -9)
	_prop("handlamp", Vector2(1109, 640), 28, 6)
	_prop("pick", Vector2(1108, 657), 28, -14)
	_prop("cart", Vector2(330, 884), 77, 68)
	_prop("aurum", Vector2(45, 958), 50, -15)
	_prop("handlamp", Vector2(95, 989), 30, -12)
	_prop("reef", Vector2(438, 944), 81, -22)
	_prop("azure", Vector2(150, 1108), 49, 14)
	_prop("needles", Vector2(1247, 1183), 60, 32)
	# 台地边缘用不规则岩块承托晶群，断枕和散矿只放在两个功能底座外。
	for group in [
		Vector3(22, 323, 1), Vector3(173, 184, 0.78), Vector3(21, 474, 0.95),
		Vector3(160, 693, 0.85), Vector3(1116, 28, 1), Vector3(1258, 279, 1),
		Vector3(1235, 509, 1), Vector3(1125, 298, 0.76), Vector3(48, 396, 0.73), Vector3(1260, 697, 0.8), Vector3(193, 1041, 0.85),
		Vector3(95, 1023, 0.93), Vector3(41, 1177, 1), Vector3(401, 1081, 0.88),
		Vector3(778, 1170, 0.98), Vector3(1043, 1122, 0.83), Vector3(1184, 1201, 1)
	]:
		var center := Vector2(group.x, group.y)
		for j in 12:
			var n := float(j) + center.x
			var radius := float(group.z) * lerpf(20.0, 2.5, float(j) / 11.0)
			var at := center + Vector2.from_angle(n * 2.4) * (float(j) * 3.3)
			if not _reserved(at, radius): _rock(at, radius, 0.035 + radius * 0.0046, n)
		if not _reserved(center, 24): _mineral(center + Vector2(0, 7), group.z, center.y)
	for i in 130:
		var n := float(i)
		var p := Vector2(fposmod(n * 73.67, 1280.0), fposmod(n * 107.38, 1240.0))
		if (p.y < 726 and p.x > 190 and p.x < 1090) or _reserved(p, 9): continue
		_rock(p, 2.6 + fposmod(n * 7.13, 6.0), 0.025 + fposmod(n * 0.037, 0.062), n)
	_lamp = _light("MineLamp", Vector2(95, 977), Color("ffc58e"), 1.25)
	_vein_light = _light("BlueCalciteBounce", Vector2(1182, 150), Color("308dff"), 1.45)


func _light(title: String, p: Vector2, color: Color, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = title
	light.position = _point(p, 0.24)
	light.light_color = color
	light.omni_range = reach
	light.omni_attenuation = 1.8
	light.light_energy = 0.0
	light.shadow_enabled = false
	_geometry.add_child(light)
	return light


func _reserved(pixel: Vector2, margin: float = 0.0) -> bool:
	for rect in _reserved_regions:
		if rect.grow(margin).has_point(pixel): return true
	return false


func _scenery_clear(model: Node3D) -> bool:
	if _camera == null: return true
	var parts := model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D: parts.append(model)
	for part: MeshInstance3D in parts:
		var bounds := Rect2(_camera.unproject_position(part.global_position), Vector2.ZERO)
		for corner in 8:
			bounds = bounds.expand(_camera.unproject_position(part.to_global(part.get_aabb().get_endpoint(corner))))
		bounds = Rect2(bounds.position * DESIGN_SIZE / Vector2(get_viewport().size), bounds.size * DESIGN_SIZE / Vector2(get_viewport().size)).grow(3.0)
		for region: Rect2 in _reserved_regions:
			if bounds.intersects(region): return false
		for region: Rect2 in FunctionLayout.drawer_regions():
			if bounds.intersects(region): return false
	return true


func _make_low_rail() -> void:
	var node := MeshInstance3D.new()
	node.name = "BrokenHaulageTrack"
	node.mesh = Rail.new().bake()
	node.transform = Transform3D(Basis(_dx, Vector3.UP * 0.01, _dy), _origin)
	var metal := _paint(Color.WHITE, 0.62)
	metal.vertex_color_use_as_albedo = true
	metal.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = metal
	_geometry.add_child(node)


func _make_hands() -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.use_colors = true
	batch.mesh = Hand.new().bake()
	batch.instance_count = HANDS.size()
	for i in HANDS.size():
		var spec: Array = HANDS[i]
		var pose := Basis(Vector3.UP, spec[2]).scaled(Vector3.ONE * float(spec[3]))
		batch.set_instance_transform(i, Transform3D(pose, _point(spec[1], 0.013)))
		batch.set_instance_color(i, Color.WHITE)
		batch.set_instance_custom_data(i, Color(float(spec[0]), i * 2.31, float(spec[4]), 1.0 - 0.09 * (i % 2)))
	var hands := MultiMeshInstance3D.new()
	hands.name = "TwistedDeadHands"
	hands.multimesh = batch
	hands.extra_cull_margin = 1.3 # 顶点动画从平放到举起时也要投射完整的手影
	hands.material_override = _hand_paint
	_geometry.add_child(hands)


func set_drawer_openness(amounts: Vector4) -> void:
	# xyzw 分别为敌方资源、我方法术、敌方法术、我方资源。位置直接跟随滑轨，可中途反向。
	_drawers = amounts.clamp(Vector4.ZERO, Vector4.ONE)
	_hand_paint.set_shader_parameter("drawers", _drawers)


func _covered(pixel: Vector2, margin: float) -> bool:
	if _reserved(pixel, margin): return true
	# 有高度的水滴、落石不得穿过拉出的槽面。低矮雾带和地形由真实深度挡住。
	if pixel.x < 211 and pixel.y >= 150 and pixel.y < 701:
		return pixel.x + margin > 189.0 - 183.0 * (_drawers.x if pixel.y < 365 else _drawers.y)
	if pixel.x > 1065 and pixel.y >= 28 and pixel.y < 585:
		return pixel.x - margin < 1091.0 + 183.0 * (_drawers.z if pixel.y < 365 else _drawers.w)
	return false


func _multimesh(title: String, count: int, mesh: Mesh, paint: Material, parent: Node3D = self) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = count
	mm.mesh = mesh
	var node := MultiMeshInstance3D.new()
	node.name = title
	node.multimesh = mm
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


func _make_weather() -> void:
	var glow := _paint(Color("4689ff"))
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	var spark_mesh := SphereMesh.new()
	spark_mesh.radius = 0.014
	spark_mesh.height = 0.028
	spark_mesh.radial_segments = 5
	spark_mesh.rings = 2
	_sparks = _multimesh("BlueRiftMotes", 66, spark_mesh, glow)
	var drop_mesh := SphereMesh.new()
	drop_mesh.radius = 0.009
	drop_mesh.height = 0.07
	drop_mesh.radial_segments = 5
	drop_mesh.rings = 2
	var water := _paint(Color("719fbc"), 0.18)
	water.vertex_color_use_as_albedo = true
	_drops = _multimesh("CaveSeepDrops", 48, drop_mesh, water)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.91
	ring.outer_radius = 1.0
	ring.rings = 18
	ring.ring_segments = 4
	_ripples = _multimesh("SeepImpactRings", 20, ring, water)
	var debris := SphereMesh.new()
	debris.radius = 1.0
	debris.height = 1.7
	debris.radial_segments = 5
	debris.rings = 2
	_falling = _multimesh("QuakeRockfall", 18, debris, _rock_paint)
	_pools = Node3D.new()
	_pools.name = "SeepPuddles"
	add_child(_pools)
	_pool_paint = _paint(Color("273f58"), 0.22)
	for p in [Vector2(109, 191), Vector2(1234, 247), Vector2(147, 463)]:
		var plane := CylinderMesh.new()
		plane.top_radius = 0.16
		plane.bottom_radius = 0.16
		plane.height = 0.006
		plane.radial_segments = 21
		var puddle := MeshInstance3D.new()
		puddle.mesh = plane
		puddle.material_override = _pool_paint
		puddle.scale.z = 0.58
		puddle.position = _point(p, 0.008)
		_pools.add_child(puddle)
	var mist_plane := PlaneMesh.new()
	mist_plane.size = Vector2(1.65, 0.58)
	_mist_paint.shader = MIST
	_mist_paint.set_shader_parameter("opacity", 0.62)
	_mist = _multimesh("VeinMist", MIST_POINTS.size(), mist_plane, _mist_paint)
	for i in MIST_POINTS.size():
		var pose := Transform3D(Basis(Vector3.UP, float(i) * 0.73), _point(MIST_POINTS[i], 0.16))
		_mist.multimesh.set_instance_transform(i, pose)


func set_atmosphere(phase: float, weather: String, seconds: float) -> void:
	if not _ready_for_atmosphere:
		_pending = [phase, weather, seconds]
		return
	var ore := Atmosphere.cycle_weight(Atmosphere.MINE_ORE_GLOW, phase)
	var lamp := Atmosphere.cycle_weight(Atmosphere.MINE_LAMP_GLOW, phase)
	var breathing := 0.96 + 0.04 * sin(seconds * 1.3)
	for mat in _ore_paints: mat.emission_energy_multiplier = ore * breathing * 1.25
	for mat in _lamp_paints: mat.emission_energy_multiplier = lamp * 1.6
	_hand_paint.set_shader_parameter("seconds", seconds)
	_hand_paint.set_shader_parameter("glow", ore)
	_fault_paint.set_shader_parameter("seconds", seconds)
	_fault_paint.set_shader_parameter("glow", ore)
	# 蓝晶比火把更早点亮。保留其无阴影着色组合，沿用原阈值，熄灭时能量归零。
	# 角落矿灯入夜才参与，不给白天地面额外增加第二盏点光的计算。
	_vein_light.light_energy = ore * breathing * 0.48 if ore > 0.001 else 0.0
	_lamp.light_energy = lamp * (0.75 + 0.035 * sin(seconds * 3.4))
	_lamp.visible = lamp > 0.001
	_ground.set_shader_parameter("wet", float(weather == "seep"))
	_mist.visible = weather == "mist"
	if _mist.visible: _mist_paint.set_shader_parameter("seconds", seconds)
	_update_sparks(seconds, ore)
	_update_seep(seconds, weather == "seep")
	_update_quake(seconds, weather == "quake")


func _update_sparks(seconds: float, ore: float) -> void:
	_sparks.visible = ore > 0.2
	if not _sparks.visible: return
	for i in _sparks.multimesh.instance_count:
		var n := float(i)
		var age := fposmod(seconds * (0.12 + fposmod(n * 0.073, 0.13)) + n * 0.618, 1.0)
		var pixel := _weather_points[(i * 47) % _weather_points.size()]
		pixel += Vector2(sin(seconds * 0.5 + n) * age * 15.0, cos(n + age * 5.0) * 6.0)
		var size_factor := 0.0 if _covered(pixel, 6.0) else sin(age * PI) * ore
		var basis := Basis.IDENTITY.scaled(Vector3.ONE * size_factor)
		_sparks.multimesh.set_instance_transform(i, Transform3D(basis, _point(pixel, age * 0.7 + 0.03)))
		_sparks.multimesh.set_instance_color(i, Color(0.32 + age * 0.3, 0.61 + age * 0.25, 1.0))


func _update_seep(seconds: float, active: bool) -> void:
	_drops.visible = active
	_ripples.visible = active
	_pools.visible = active
	if not active: return
	for i in _drops.multimesh.instance_count:
		var n := float(i)
		var pixel: Vector2 = _weather_points[(i * 23) % _weather_points.size()] + Vector2(sin(n * 2.3), cos(n * 7.1)) * 14.0
		var age := fposmod(seconds * (0.6 + fposmod(n * 0.173, 0.4)) + n * 0.618, 1.0)
		var drop_basis := Basis.IDENTITY.scaled(Vector3.ZERO if _covered(pixel, 6.0) else Vector3.ONE)
		_drops.multimesh.set_instance_transform(i, Transform3D(drop_basis, _point(pixel, 1.3 * (1.0 - age * age) + 0.015)))
	for i in _ripples.multimesh.instance_count:
		var n := float(i)
		var age := fposmod(seconds * 0.8 + n * 0.618, 1.0)
		var pixel: Vector2 = _weather_points[(i * 23) % _weather_points.size()] + Vector2(sin(n * 2.3), cos(n * 7.1)) * 14.0
		var ripple_scale := Vector3.ZERO if _covered(pixel, 14.0) else Vector3(0.12, 0.03, 0.12) * age
		var ripple_basis := Basis.IDENTITY.scaled(ripple_scale)
		_ripples.multimesh.set_instance_transform(i, Transform3D(ripple_basis, _point(pixel, 0.021)))
		_ripples.multimesh.set_instance_color(i, Color(0.42, 0.6, 0.75).lerp(Color(0.13, 0.2, 0.29), age))


func _update_quake(seconds: float, active: bool) -> void:
	# 只震动微缩矿区和枯手；相机、卡面与 UI 不抖，落石总量固定。
	var quake := pow(maxf(0.0, sin(seconds * TAU / 7.0)), 12.0) if active else 0.0
	_geometry.position = Vector3(sin(seconds * 47.0), 0.0, sin(seconds * 53.0)) * quake * 0.008
	_falling.visible = active
	if not active: return
	for i in _falling.multimesh.instance_count:
		var n := float(i)
		var age := fposmod(seconds * 0.22 + n * 0.173, 1.0)
		var pixel: Vector2 = _weather_points[(i * 23) % _weather_points.size()] + Vector2(sin(n * 9.1), cos(n * 3.7)) * (8.0 + age * 8.0)
		var fall := maxf(0.0, 0.72 - age * age * 1.5)
		var bounce := absf(sin((age - 0.7) * 15.0)) * maxf(0.0, 1.0 - age) * 0.08 if fall <= 0.0 else 0.0
		var scale_value := 0.0 if _covered(pixel, 8.0) else 0.016 + fposmod(n * 0.037, 0.027)
		var rock_basis := Basis.from_euler(Vector3(n + age * 3.0, age * 2.0, n)).scaled(Vector3.ONE * scale_value)
		_falling.multimesh.set_instance_transform(i, Transform3D(rock_basis, _point(pixel, fall + bounce + 0.024)))
