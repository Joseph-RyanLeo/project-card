extends Node3D

## 嚼骨部落的整桌微缩布景。公共机位、投影、主光和可见时钟沿用 WoodWorld。
const MAP_ID := "bone_tribe"
const FUNCTION_LAYOUT := preload("res://scripts/ui/map_function_layout.gd")
const GROUND_SHADER := preload("res://scripts/ui/table_maps/bone_tribe_ground.gdshader")
const PROP_SHADER := preload("res://scripts/ui/table_maps/bone_tribe_prop.gdshader")
const OIL_SHADER := preload("res://scripts/ui/table_maps/bone_tribe/oil.gdshader")
const MOTION_SHADER := preload("res://scripts/ui/table_maps/bone_tribe/motion.gdshader")
const GROUND := 0.299 # 平地高度，单位米
const FLOOR := 0.232 # 底床略高于 0.22 米桌旗，避免共面
const OIL := 0.263 # 泡沫下方的油面高度，单位米
const RIDGE := 0.361 # 岸脊和埋骨全部低于 0.42 米抽屉底板
const HEARTHS := [Vector2(92, 1026), Vector2(1191, 1026)] # 原图 1084 以下是延伸区，整只火盆留在可见边缘内
const PERIOD_TINT := [Color("ffffff"), Color("fff5e5"), Color("efc5ab"), Color("bd858f")]
const HERO_BASES := [Rect2(0, 0, 139, 166), Rect2(1118, 575, 139, 143)]
const PROP_PATH := "res://assets/props/bone_tribe/%s/%s.glb"
var _soil := ShaderMaterial.new()
var _materials: Dictionary = {}
var _moving: Array[ShaderMaterial] = []
var _sand: MultiMeshInstance3D
var _rain: MultiMeshInstance3D
var _splashes: MultiMeshInstance3D
var _phase := 0.0
var _weather := "clear"
var _seconds := 0.0
var _built := false
var _rng := RandomNumberGenerator.new()
var _function_regions := FUNCTION_LAYOUT.reserved_regions(MAP_ID)
var _reserved_regions: Array[Rect2] = []


func _ready() -> void:
	name = "BoneTribe"
	_rng.seed = 9122609 # 布景只使用自身种子，不读取或推进对局随机源
	# 公共保留框还包含旧版英雄进度条。当前仪式盘为 185×168，保留上下各 12 像素。
	_function_regions[1].size.y = 168.0 + 24.0
	_reserved_regions = _function_regions + FUNCTION_LAYOUT.drawer_regions()
	_reserved_regions.append_array(HERO_BASES)
	_reserved_regions.append(Rect2(1068, 922, 46, 160)) # 右页探出的贴纸
	_soil.shader = GROUND_SHADER
	_build_ground()
	_build_pit()
	_build_bog()
	_build_camp()
	_build_stones_and_grass()
	_build_drag_marks()
	_build_weather()
	_built = true
	_apply_weather()
	set_atmosphere(_phase, _weather, _seconds)


# 80° 正交机位在 Oak 顶面 y=0.17 的中心落点为 (0, 0.17, 0)；高件向上投影。
static func _point(pixel: Vector2, height: float = GROUND) -> Vector3:
	return Vector3((pixel.x - 640.0) * 0.01, height, (pixel.y - 620.0) / 98.480775)


func _model_bounds(model: Node3D) -> Rect2:
	var camera := get_viewport().get_camera_3d()
	var scale_to_design := Vector2(1280, 1240) / Vector2(get_viewport().size)
	var bounds := Rect2(camera.unproject_position(model.global_position) * scale_to_design, Vector2.ZERO)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var box := part.get_aabb()
		for corner in 8:
			bounds = bounds.expand(camera.unproject_position(part.to_global(box.get_endpoint(corner))) * scale_to_design)
	return bounds


# 正值是向坑内的距离，单位为设计像素。左岸沿标注斜切，右侧骨坑在下段收成窄沟。
static func _bank(p: Vector2) -> float:
	if p.y > 732.0 or (p.x > 260.0 and p.x < 1010.0): return -80.0
	var d: float
	if p.x < 640.0:
		var bank := -21.0 + 80.0 * smoothstep(378.0, 515.0, p.y) - 15.0 * smoothstep(515.0, 616.0, p.y)
		d = minf(p.x - bank, 214.0 - p.x)
		d = minf(d, minf((p.y + 0.73 * p.x - 320.0) * 0.81, (567.0 + 0.78 * p.x - p.y) * 0.79))
	else:
		var neck := 1309.0 - 108.0 * smoothstep(235.0, 327.0, p.y) + 24.0 * smoothstep(360.0, 435.0, p.y)
		d = minf(p.x - 1071.0 - 26.0 * smoothstep(251.0, 330.0, p.y), neck - p.x)
		d = minf(d, minf((p.y - 51.0 - 0.46 * (p.x - 1090.0)) * 0.91, (501.0 - p.y - 0.49 * (p.x - 1090.0)) * 0.9))
	if d < -45.0: return -80.0
	return d + 5.6 * sin(p.x * 0.056 + p.y * 0.075) + 3.2 * cos(p.y * 0.19 - p.x * 0.08) + 1.9 * sin(p.x * 0.32 + p.y * 0.21)


func _height(p: Vector2, d: float) -> float:
	for region: Rect2 in HERO_BASES:
		if region.has_point(p): return 0.174
	for region in _function_regions:
		if region.has_point(p): return 0.234
	var relief := GROUND + 0.006 * sin(p.x * 0.073) * cos(p.y * 0.053)
	var lip := lerpf(relief, RIDGE, smoothstep(-20.0, 0.0, d))
	return lerpf(lip, FLOOR, smoothstep(1.0, 21.0, d))


func _build_ground() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 只在两段挖方处细分，棋盘下用长三角形跨过。UV.x 把同一剖面距离交给岩土材质。
	var xs := range(-12, 247, 6) + range(320, 1010, 90) + range(1034, 1293, 6)
	var ys := range(-8, 741, 6) + range(750, 1251, 20)
	var cols := xs.size()
	for y: int in ys:
		for x: int in xs:
			var p := Vector2(x, y)
			var d := _bank(p)
			var patch := 0.5 + 0.24 * sin(x * 0.021 + sin(y * 0.014)) + 0.20 * cos(y * 0.037)
			tool.set_color(Color("79402e").lerp(Color("b57243"), patch))
			tool.set_uv(Vector2(d, float(x < 640)))
			tool.add_vertex(_point(p, _height(p, d)))
	for row in ys.size() - 1:
		for col in cols - 1:
			var a := row * cols + col
			for index: int in [a, a + 1, a + cols, a + 1, a + cols + 1, a + cols]: tool.add_index(index)
	tool.generate_normals()
	_mesh("OrangeClay", tool.commit(), _soil).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var left := _point(HEARTHS[0])
	var right := _point(HEARTHS[1])
	_soil.set_shader_parameter("hearths", Vector4(left.x, left.z, right.x, right.z))


func _mesh(label: String, mesh: Mesh, paint: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.material_override = paint
	node.position = at
	add_child(node)
	return node


func _batch(label: String, mesh: Mesh, mat: Material, amount: int, animated := false, tinted := false) -> MultiMeshInstance3D:
	var batch := MultiMeshInstance3D.new()
	batch.name = label
	batch.multimesh = MultiMesh.new()
	batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	batch.multimesh.use_custom_data = animated
	batch.multimesh.use_colors = tinted
	batch.multimesh.mesh = mesh
	batch.multimesh.instance_count = amount
	batch.material_override = mat
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if animated: batch.custom_aabb = AABB(Vector3(-7, 0, -7), Vector3(14, 4, 14))
	add_child(batch)
	return batch


func _paint(key: String, tint: Color, roughness: float = 0.9) -> StandardMaterial3D:
	if _materials.has(key): return _materials[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = roughness
	mat.metallic_specular = 0.16
	mat.set_meta("base_tint", tint)
	_materials[key] = mat
	return mat


func _prop_paint(original: StandardMaterial3D, ivory: bool) -> ShaderMaterial:
	var key := original.resource_name + ("Ivory" if ivory else "")
	if _materials.has(key): return _materials[key]
	var flame := original.resource_name in ["Lantern", "Firelight"]
	var mat := ShaderMaterial.new()
	mat.shader = PROP_SHADER
	mat.set_shader_parameter("pigment", original.emission if flame else original.albedo_color)
	mat.set_shader_parameter("ivory", 0.87 if ivory else 0.0)
	mat.set_shader_parameter("roughness_value", original.roughness)
	mat.set_shader_parameter("metallic_value", original.metallic)
	mat.set_shader_parameter("flame", float(flame))
	if flame: _moving.append(mat)
	_materials[key] = mat
	return mat


func _prop(id: String, pixel: Vector2, size_scale: float, yaw: float) -> void:
	var packed := load(PROP_PATH % [id, id]) as PackedScene
	var prop := packed.instantiate() as Node3D
	prop.name = id.trim_prefix("tribe_")
	prop.position = _point(pixel, _height(pixel, _bank(pixel)))
	prop.scale = Vector3.ONE * size_scale
	prop.rotation.y = deg_to_rad(yaw)
	add_child(prop, true)
	var bounds := _model_bounds(prop).grow(3.0)
	for region in _reserved_regions:
		if bounds.intersects(region):
			prop.free()
			return
	for part: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
		part.lod_bias = 0.65 if id == "tribe_skull_brazier" else 0.36 # 保留焰心与颅骨边缘的曲面
		for surface in part.mesh.get_surface_count():
			var original := part.mesh.surface_get_material(surface) as StandardMaterial3D
			part.set_surface_override_material(surface, _prop_paint(original, id == "tribe_ribcage" and surface == 0))
			if original.resource_name in ["Lantern", "Firelight"]:
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_pit() -> void:
	# 兽颅和肋骨保留原网格与顶点涂装，沿 Y 压进坑床。三组起伏错开的骨架留出暗色泥隙。
	var ivory := _buried("tribe_bone_pile", [
		Vector4(1151, 159, 0.59, 13), Vector4(1233, 235, 0.42, -118), Vector4(1147, 371, 0.32, 57)])
	_buried("tribe_ribcage", [
		Vector4(1236, 176, 0.42, 154), Vector4(1157, 249, 0.56, -16), Vector4(1137, 416, 0.29, 122)])
	# 骨干两端带关节，截面在中段收窄。共用单个低模，零落的小骨延伸到窄沟和坑口。
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profile := [Vector2(-0.5, 0.0), Vector2(-0.46, 0.103), Vector2(-0.38, 0.095), Vector2(-0.31, 0.054),
		Vector2(0.06, 0.043), Vector2(0.36, 0.061), Vector2(0.43, 0.119), Vector2(0.5, 0.0)]
	for i in profile.size():
		var section: Vector2 = profile[i]
		for j in 7:
			var a := j * TAU / 7.0
			tool.set_color(Color("694532").lerp(Color("c8a777"), 0.46 + 0.43 * sin(a)))
			tool.add_vertex(Vector3(section.x, section.y * sin(a), section.y * cos(a) + 0.14 * section.x * section.x))
			if i == 0: continue
			var k := i * 7 + j
			var n := i * 7 + (j + 1) % 7
			if i < profile.size() - 1:
				for vertex: int in [k - 7, n, k]: tool.add_index(vertex)
			if i > 1:
				for vertex: int in [k - 7, n - 7, n]: tool.add_index(vertex)
	tool.generate_normals()
	var loose := _batch("LooseBones", tool.commit(), ivory, 39)
	loose.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var count := 0
	for i in 240:
		var p := Vector2(_rng.randf_range(1102, 1284), _rng.randf_range(77, 465))
		var d := _bank(p)
		if d < 14.0 or (d > 37.0 and p.y < 291.0): continue
		var length := _rng.randf_range(0.128, 0.39)
		var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(length, length * 0.76, length))
		loose.multimesh.set_instance_transform(count, Transform3D(basis, _point(p, _height(p, d) + length * 0.047)))
		count += 1
		if count == loose.multimesh.instance_count: break
	loose.multimesh.visible_instance_count = count


# 每个点储存中心、平面比例和朝向。高度由局部地面与抽屉间隙限定。
func _buried(id: String, sites: Array[Vector4], ivory := true) -> ShaderMaterial:
	var source := (load(PROP_PATH % [id, id]) as PackedScene).instantiate()
	var part := source.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var mesh := part.mesh
	var mat := _prop_paint(mesh.surface_get_material(0), ivory)
	var batch := _batch(id.trim_prefix("tribe_").to_pascal_case(), mesh, mat, sites.size())
	source.free()
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	batch.lod_bias = 0.24 # 桌面上的骨器仅占几十像素，优先复用 GLB 导入时生成的简模
	for i in sites.size():
		var site := sites[i]
		var p := Vector2(site.x, site.y)
		var base := _height(p, _bank(p)) - 0.004
		var height := minf(0.39 - base, site.z * 0.44) / mesh.get_aabb().size.y
		var basis := Basis(Vector3.UP, deg_to_rad(site.w)).scaled(Vector3(site.z, height, site.z))
		batch.multimesh.set_instance_transform(i, Transform3D(basis, _point(p, base)))
	return mat


func _oil_paint(kind: int) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = OIL_SHADER
	paint.set_shader_parameter("kind", kind)
	_moving.append(paint)
	return paint


func _build_bog() -> void:
	# 水平油面与真实泥岸相交，轮廓、遮挡和风化岸线均由同一剖面形成。
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(2.25, 5.52)
	_mesh("OilMarsh", sheet, _oil_paint(0), _point(Vector2(105, 449), OIL)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dome := SphereMesh.new()
	dome.radius = 1.0
	dome.height = 2.0
	dome.radial_segments = 12
	dome.rings = 4
	var ring := TorusMesh.new()
	ring.inner_radius = 0.89
	ring.outer_radius = 1.09
	ring.rings = 16
	ring.ring_segments = 4
	var vents := [Vector3(24, 349, 7), Vector3(47, 335, 4), Vector3(79, 312, 10), Vector3(93, 322, 4),
		Vector3(123, 269, 6), Vector3(152, 258, 9), Vector3(166, 246, 4), Vector3(139, 327, 12),
		Vector3(162, 344, 5), Vector3(114, 302, 3), Vector3(59, 359, 5), Vector3(182, 295, 6),
		Vector3(11, 394, 5), Vector3(103, 462, 14), Vector3(155, 547, 6), Vector3(92, 579, 10), Vector3(167, 627, 7),
		Vector3(56, 415, 9), Vector3(72, 410, 4), Vector3(112, 487, 6), Vector3(154, 395, 11),
		Vector3(161, 414, 5), Vector3(127, 597, 5), Vector3(166, 520, 10), Vector3(146, 627, 4), Vector3(81, 531, 4)]
	var caps := _batch("OilBubbles", dome, _oil_paint(1), vents.size(), true)
	var ripples := _batch("OilRipples", ring, _oil_paint(2), vents.size(), true)
	for i in vents.size():
		var v: Vector3 = vents[i]
		var pose := Transform3D(Basis.from_scale(Vector3.ONE * v.z * 0.01), _point(Vector2(v.x, v.y), OIL))
		var clock := Color(fposmod(i * 0.618, 1.0), _rng.randf_range(0.27, 0.54), 0, 1)
		for batch in [caps, ripples]:
			batch.multimesh.set_instance_transform(i, pose)
			batch.multimesh.set_instance_custom_data(i, clock)


func _build_camp() -> void:
	# 骨篱、破木栅与半埋战鼓沿岸排布，不改变滑轨净高。
	_buried("tribe_bone_fence", [Vector4(48, 219, 0.36, 27), Vector4(1201, 50, 0.37, -19)], false)
	_buried("tribe_barricade", [Vector4(49, 650, 0.36, -28), Vector4(1246, 416, 0.29, 80)], false)
	_buried("tribe_war_drum", [Vector4(1209, 509, 0.33, -13), Vector4(37, 601, 0.248, -9)], false)
	_prop("tribe_ribcage", Vector2(164, 119), 0.205, 8)
	_prop("tribe_war_drum", Vector2(1105, 617), 0.11, 0)
	_prop("tribe_war_horn", Vector2(1104, 646), 0.11, -16)
	_prop("tribe_drying_rack", Vector2(138, 724), 0.17, 6)
	_prop("tribe_barricade", Vector2(37, 725), 0.16, -3)
	_prop("tribe_bone_axe", Vector2(1256, 741), 0.17, 3)
	_prop("tribe_tusk_shield", Vector2(31, 982), 0.27, -26)
	_prop("tribe_war_club", Vector2(167, 1013), 0.285, 59)
	_prop("tribe_mortar", Vector2(1250, 982), 0.32, 18)
	for p: Vector2 in HEARTHS:
		_prop("tribe_skull_brazier", p, 0.72, -8 if p.x < 640 else 8)
	var spark := BoxMesh.new()
	spark.size = Vector3(0.021, 0.053, 0.029)
	var embers := _batch("Embers", spark, _motion(0), 26, true)
	for i in embers.multimesh.instance_count:
		var at := _point(HEARTHS[i % 2], GROUND + 0.74)
		embers.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
		embers.multimesh.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), _rng.randf(), 1.0))


func _build_stones_and_grass() -> void:
	# 一批石屑勾出岸的转折，火塘边缘另留几处缺口。均为低矮的半埋碎岩。
	var rocks: Array[Transform3D] = []
	var grass: Array[Vector2] = []
	for i in 900:
		var p := Vector2(_rng.randf_range(0, 184), _rng.randf_range(18, 690))
		if i % 2: p = Vector2(1280.0 - p.x, p.y * 0.8)
		var d := _bank(p)
		if absf(d) > 12.0 or (p.y < 180 and p.x < 148): continue
		var radius := _rng.randf_range(0.031, 0.133)
		var scale_rock := Vector3(radius, radius * 0.38, radius * _rng.randf_range(0.35, 0.77))
		rocks.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU) * Basis.from_scale(scale_rock), _point(p, _height(p, d) - 0.004)))
		if i % 5 == 2 and d < 0.0: grass.append(p)
	for center: Vector2 in HEARTHS:
		for i in 31:
			var angle := TAU * i / 31.0
			var radius := _rng.randf_range(0.036, 0.09)
			var p := center + Vector2.from_angle(angle) * _rng.randf_range(53, 64)
			var rock := Basis(Vector3.UP, -angle - PI / 2.0) * Basis.from_scale(Vector3(radius, 0.046, radius * 0.64))
			rocks.append(Transform3D(rock, _point(p, GROUND)))
	for p: Vector2 in [Vector2(10, 236), Vector2(46, 224), Vector2(82, 716), Vector2(175, 727), Vector2(1230, 49),
			Vector2(1236, 356), Vector2(1254, 494), Vector2(1145, 733), Vector2(31, 1057), Vector2(143, 969),
			Vector2(1128, 998), Vector2(1262, 1049), Vector2(108, 1112), Vector2(1154, 1128)]:
		grass.append(p)
		for i in 4:
			var at := p + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(7, 19)
			var size_factor := _rng.randf_range(0.018, 0.067)
			var basis := Basis(Vector3.UP, _rng.randf() * TAU) * Basis.from_scale(Vector3(1, 0.61, 0.78) * size_factor)
			rocks.append(Transform3D(basis, _point(at, _height(at, _bank(at)))))
	var stone := SphereMesh.new()
	stone.radial_segments = 6
	stone.rings = 2
	stone.radius = 1.0
	stone.height = 2.0
	var ochre := _paint("Ochre", Color.WHITE)
	ochre.vertex_color_use_as_albedo = true
	var stones := _batch("OchreStones", stone, ochre, rocks.size(), false, true)
	stones.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for i in rocks.size():
		stones.multimesh.set_instance_transform(i, rocks[i])
		stones.multimesh.set_instance_color(i, Color("53302d").lerp(Color("ce8851"), _rng.randf()))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var a := i * 2.4
		var side := Vector3(cos(a), 0, sin(a)) * 0.019
		var tip := Vector3(-sin(a) * 0.13, _rng.randf_range(0.03, 0.049), cos(a) * 0.114)
		for v: Vector3 in [-side, tip, side]:
			tool.add_vertex(v)
	tool.generate_normals()
	var tufts := _batch("DryGrass", tool.commit(), _motion(1), grass.size(), true)
	for i in grass.size():
		var p := grass[i]
		tufts.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), _point(p, _height(p, _bank(p)))))
		tufts.multimesh.set_instance_custom_data(i, Color(_rng.randf(), 0, 0, 1))


func _build_drag_marks() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 干涸的细拖痕只指向坑口，留出库存、祭坛与贴纸页的可交互表面。
	for path: Array in [[Vector2(1244, 19), Vector2(1185, 91)], [Vector2(1259, 368), Vector2(1214, 351)],
			[Vector2(1175, 552), Vector2(1132, 478)], [Vector2(117, 173), Vector2(81, 253)]]:
		var start: Vector2 = path[0]
		var end: Vector2 = path[1]
		var across := (end - start).orthogonal().normalized()
		for streak in 3:
			for step in 20:
				var t := step / 20.0
				if sin(step * 5.7 + streak) < -0.73: continue
				var wobble := sin(t * 12.0 + streak) * 2.6
				var width := (0.45 + t * 0.54) * (0.85 + streak * 0.18)
				var a := start.lerp(end, t) + across * (streak * 3.3 - 5.0 + wobble)
				var b := start.lerp(end, t + 0.05) + across * (streak * 3.3 - 5.0 + wobble)
				for p: Vector2 in [a - across * width, b - across * width, a + across * width, a + across * width, b - across * width, b + across * width]:
					tool.add_vertex(_point(p, _height(p, _bank(p)) + 0.006))
	tool.generate_normals()
	var mat := _paint("DragBlood", Color("532127"), 0.65)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh("DriedBloodDragMarks", tool.commit(), mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _motion(kind: int) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = MOTION_SHADER
	paint.set_shader_parameter("kind", kind)
	_moving.append(paint)
	return paint


func _build_weather() -> void:
	var dust := BoxMesh.new()
	dust.size = Vector3(0.046, 0.012, 0.014)
	_sand = _batch("WindblownSand", dust, _motion(2), 90, true)
	var drop := BoxMesh.new()
	drop.size = Vector3(0.012, 0.16, 0.013)
	_rain = _batch("BloodRain", drop, _motion(3), 90, true)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.020
	ring.outer_radius = 0.029
	ring.rings = 8
	ring.ring_segments = 4
	_splashes = _batch("BloodRainImpacts", ring, _motion(4), 90, true)
	# 只分配两条可见边带。雨滴和落点共用相位，阵风沿岸移动，无逐帧脚本遍历。
	for i in _rain.multimesh.instance_count:
		var p := Vector2(_rng.randf_range(8, 172), _rng.randf_range(208, 728))
		if i % 2: p = Vector2(1280.0 - p.x, _rng.randf_range(45, 556))
		if i % 6 < 2: p.y = _rng.randf_range(998, 1100)
		var h := _height(p, _bank(p))
		if p.x < 640: h = maxf(h, OIL)
		var clock := Color(_rng.randf(), _rng.randf(), _rng.randf(), 1)
		for batch in [_sand, _rain, _splashes]:
			batch.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, _point(p, h + 0.01)))
			batch.multimesh.set_instance_custom_data(i, clock)


func set_drawer_openness(amounts: Vector4) -> void:
	# 立体地貌位于抽屉下方，只有飞过台面的风沙、雨线需要跟随四块板各自避让。
	for batch in [_sand, _rain, _splashes]:
		batch.material_override.set_shader_parameter("drawers", amounts)


func set_atmosphere(phase: float, weather: String, seconds: float) -> void:
	var change := _phase != phase or _weather != weather
	_phase = fposmod(phase, 4.0)
	_weather = weather if weather in ["clear", "sand", "blood_rain"] else "clear"
	_seconds = seconds
	if not _built: return
	if change: _apply_weather()
	for paint in _moving: paint.set_shader_parameter("seconds", seconds)
	_soil.set_shader_parameter("seconds", seconds)


func _apply_weather() -> void:
	var index := floori(_phase)
	var tint: Color = PERIOD_TINT[index].lerp(PERIOD_TINT[(index + 1) % 4], _phase - index)
	var night := 1.0 - smoothstep(0.03, 0.88, absf(_phase - 3.0))
	_sand.visible = _weather == "sand"
	_rain.visible = _weather == "blood_rain"
	_splashes.visible = _rain.visible
	_soil.set_shader_parameter("atmosphere", tint.darkened(0.15))
	_soil.set_shader_parameter("rain", float(_rain.visible))
	_soil.set_shader_parameter("night", night)
	for paint: Material in _materials.values():
		if paint is ShaderMaterial:
			paint.set_shader_parameter("atmosphere", tint)
			paint.set_shader_parameter("night", night)
		else:
			paint.albedo_color = (paint.get_meta("base_tint") as Color) * tint
	for paint in _moving:
		paint.set_shader_parameter("wind", float(_sand.visible))
		paint.set_shader_parameter("rain", float(_rain.visible))
		if paint.shader != PROP_SHADER: paint.set_shader_parameter("night", night)
