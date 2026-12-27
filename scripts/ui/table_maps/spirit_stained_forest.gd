extends Node3D

## WoodWorld 桌面上的独立微缩林地。只接收可见时钟，不自行计时、不使用对局 RNG。
const Inlay = preload("res://scripts/ui/woodland_inlay.gd")
const Stream = preload("res://scripts/ui/table_maps/spirit_stained_forest/stream.gd")
const WATER_PAINT = preload("res://shaders/table_maps/spirit_stained_forest_stream.gdshader")
const FunctionLayout = preload("res://scripts/ui/map_function_layout.gd")
const SURFACE = preload("res://shaders/table_maps/spirit_stained_forest_surface.gdshader")
const VEIL = preload("res://shaders/table_maps/spirit_stained_forest_veil.gdshader")
const LOGICAL := Vector2(1280, 1240) # WoodWorld 整桌逻辑画幅，战斗与收藏共用
const TABLE_HEIGHT := 0.174 # Oak 顶面为 0.17 米，留四毫米避免共面闪烁
const RELIEF_BASE := 0.05 # 原斜纹桌布顶面是 0.22 米；河床整体高出布面，避免溪水被遮住
const GRID := 24 # 林床网格间隔，单位为设计像素
const FOG := [0.74, 0.12, 0.32, 0.26] # 上午最浓，中午最薄；天气另行叠加
const TINT := [Color("86bbb0"), Color("d0d6ca"), Color("87aebd"), Color("709da9")]
const WIND_TREES := ["03_elder", "42_curl_fir", "47_dewberry"]
const WIND_HERBS := ["24_daisies", "25_bells", "30_herb", "31_fern"]
const HERO_CLEARANCE := [Rect2(0, 0, 139, 186), Rect2(139, 0, 39, 84), Rect2(1126, 565, 154, 158)] # 分别避让上方底座、伸出的书与下方底座
# 同一张桌布重挂时只重建节点和实例材质。缓存网格不带材质、灯光和抽屉状态。
static var _terrain: Dictionary
var _camera: Camera3D
var _reed_paint: ShaderMaterial
var _openness := Vector4.ZERO
var _paints: Array[ShaderMaterial] = []
static var _mesh_cache := {}
var _paint_cache := {}
var _fog_paint: ShaderMaterial
var _ghost_paint: ShaderMaterial
var _rain_paint: ShaderMaterial
var _rain_mesh: MultiMeshInstance3D
var _reserved: Array[Rect2] = []
var _spirits: Array[Node3D] = []
var _spirit_origins: Array[Vector3] = []
var _ready_to_draw := false
var _phase := 0.0
var _weather := "clear"
var _seconds := 0.0


func _ready() -> void:
	_camera = get_viewport().get_camera_3d()
	if not _camera:
		push_error("灵染之森需要 WoodWorld/Table 的真实 Camera3D")
		return
	name = "SpiritStainedForest"
	_reserved.assign(HERO_CLEARANCE)
	# 贴纸页现从收藏册右侧露出，左侧指示物托盘下方和右侧 185×168 仪式盘下方均为草地。
	var fixed := FunctionLayout.reserved_regions("spirit_stained_forest")
	_reserved.append(fixed[0])
	_reserved.append(Rect2(fixed[1].position, Vector2(fixed[1].size.x, 192)))
	_reserved.append(Rect2(202, 742, 875, 369)) # 书身
	_reserved.append(Rect2(1055, 915, 60, 197)) # 右页斜插的贴纸页把手
	_build_floor()
	_build_rain()
	_reserved.append_array(FunctionLayout.drawer_regions())
	_build_props()
	_build_mist()
	_build_spirits()
	_ready_to_draw = true
	set_atmosphere(_phase, _weather, _seconds)


func _at(p: Vector2, rise: float = 0.0) -> Vector3:
	var start := _camera.project_ray_origin(p * Vector2(get_viewport().size) / LOGICAL)
	var ray := _camera.project_ray_normal(Vector2.ZERO)
	return to_local(start + ray * ((TABLE_HEIGHT + rise - start.y) / ray.y))


func _height(p: Vector2) -> float:
	var height := RELIEF_BASE + 0.008 + 0.006 * sin(p.x * 0.032) * cos(p.y * 0.027)
	for rect in _reserved:
		var outside := maxf(maxf(rect.position.x - p.x, p.x - rect.end.x), maxf(rect.position.y - p.y, p.y - rect.end.y))
		height = lerpf(-0.004, height, smoothstep(0.0, 18.0, outside)) # 英雄与固定底座回到原桌面高度，滑动抽屉下面仍有草地
	return height


func _material(kind: int, foliage: bool = false, herb: bool = false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = WATER_PAINT if kind in [1, 5, 6] else SURFACE
	mat.set_shader_parameter("surface_kind", kind)
	if foliage: mat.set_shader_parameter("grove_foliage", true)
	if herb: mat.set_shader_parameter("grove_herb", true)
	_paints.append(mat)
	return mat


func _model(mesh: Mesh, label: String, paint: Material = null) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.layers = 1 # 仅桌面相机可见，不进入事件与商店托盘的独立图层
	if paint: node.material_override = paint
	add_child(node)
	return node


func _build_floor() -> void:
	if _terrain.is_empty():
		var stream := Stream.new()
		stream.build()
		_grass(stream.banks)
		_terrain = {
			"soil": _soil(), "water": stream.current.commit(), "banks": stream.banks.commit(),
			"reeds": stream.reeds.commit(), "drift": stream.drift.commit(), "spray": stream.spray.commit(),
			"route": stream.route, "length": stream.length,
		}
	var origin := _at(Vector2.ZERO)
	var down := (_at(Vector2(0, 100)) - origin).z
	for spec in [
		["CarvedForestBed", "soil", 0], ["RiverAndCreek", "water", 1], ["WetBankStonesAndMoss", "banks", 2],
		["WindblownReeds", "reeds", 4], ["PetalsAndLeaves", "drift", 5], ["WaterfallSpray", "spray", 6],
	]:
		var paint := _material(spec[2])
		var model := _model(_terrain[spec[1]], spec[0], paint)
		model.position = origin
		model.scale = Vector3(1.0, 1.0, down) * 0.01
		model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if spec[1] == "reeds":
			_reed_paint = paint
			set_drawer_openness(_openness)
			model.extra_cull_margin = 0.54
			model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		elif spec[1] == "drift":
			paint.set_shader_parameter("course", _terrain.route)
			paint.set_shader_parameter("travel", 31.0 / _terrain.length)
			model.custom_aabb = _terrain.water.get_aabb()
		elif spec[1] == "spray":
			model.extra_cull_margin = 0.4


func set_drawer_openness(amounts: Vector4) -> void:
	_openness = amounts.clamp(Vector4.ZERO, Vector4.ONE)
	if _reed_paint: _reed_paint.set_shader_parameter("drawers", _openness)


func _soil() -> ArrayMesh:
	var soil := Inlay.Relief.new()
	soil.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := ceili(LOGICAL.x / GRID)
	var rows := ceili(LOGICAL.y / GRID)
	for j in rows + 1:
		for i in cols + 1:
			var p := Vector2(minf(i * GRID, LOGICAL.x), minf(j * GRID, LOGICAL.y))
			var tone := 0.5 + 0.22 * sin(p.x * 0.019 + p.y * 0.013) + 0.19 * cos(p.y * 0.037)
			var color := Color("244c40").lerp(Color("64914c"), tone)
			var n := soil.push_point(Vector3(p.x, _height(p) * 100.0, p.y), color, Vector3.UP, p)
			if i > 0 and j > 0: soil.strip(n - cols - 2, n - cols - 1, n, n - 1)
	return soil.commit()


func _grass(surface: Inlay.Relief) -> void:
	# 集中于溪岸与两株树脚，保留成片暗苔，让亮花有疏密。与岸石共批。
	var rng := RandomNumberGenerator.new()
	rng.seed = 6113
	for patch: Rect2 in [
		Rect2(4, 195, 173, 57), Rect2(1101, 69, 43, 127), Rect2(8, 661, 177, 66),
		Rect2(1102, 507, 168, 53), Rect2(8, 1111, 279, 128), Rect2(979, 1137, 296, 101),
		Rect2(295, 1122, 669, 110), Rect2(7, 951, 184, 159), Rect2(1127, 954, 145, 183),
		Rect2(66, 606, 106, 65), Rect2(114, 568, 55, 38),
	]:
		for i in ceili(patch.get_area() / 865.0):
			var p := patch.position + Vector2(rng.randf(), rng.randf()) * patch.size
			var r := rng.randf_range(3.4, 10.2)
			var color := Color("346048").lerp(Color("88a94e"), rng.randf())
			Inlay._pebble(surface, p, Vector2(r, r * 0.66), 4.7, 2.5, color)
			Inlay._tuft(surface, p + Vector2(3, 1), rng, rng.randf_range(0.72, 1.65))
			if i % 6 != 1: continue
			for k in 5:
				var petal := p + Vector2.from_angle(TAU * k / 5.0) * 2.7
				Inlay._pebble(surface, petal, Vector2(2, 1.8), 7.0, 1.8, Color("fff1be") if i % 4 else Color("ff9397"))
			Inlay._pebble(surface, p, Vector2(2.1, 2.1), 7.5, 2.4, Color("ffad41"))


func _open_bank(p: Vector2) -> bool:
	if p.x < 3.0 or p.x > 1277.0: return false
	for rect in _reserved:
		if rect.has_point(p): return false
	return true


func _area_free(area: Rect2) -> bool:
	for rect in _reserved:
		if rect.intersects(area): return false
	return true


func _projected_bounds(node: MeshInstance3D) -> Rect2:
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	var box := node.get_aabb()
	for i in 8:
		var point := _camera.unproject_position(node.to_global(box.get_endpoint(i))) * LOGICAL / Vector2(get_viewport().size)
		low = low.min(point)
		high = high.max(point)
	return Rect2(low, high - low).grow(3.0)


func _prop(asset: String, p: Vector2, size_scale: float, yaw: float = 0.0) -> void:
	if not _open_bank(p): return
	if not _mesh_cache.has(asset):
		var source: Node = load("res://assets/props/woodland/%s/%s.glb" % [asset, asset]).instantiate()
		_mesh_cache[asset] = source.find_children("*", "MeshInstance3D", true, false)[0].mesh
		source.free()
	var node := _model(_mesh_cache[asset], asset)
	node.position = _at(p, _height(p) - 0.005)
	node.scale = Vector3.ONE * size_scale
	node.rotation.y = deg_to_rad(yaw)
	# 按真实机位的完整包围盒避让，不能只查树根落点；树冠和枝条同样不得伸进功能底座。
	if not _area_free(_projected_bounds(node)):
		node.free()
		return
	for i in node.mesh.get_surface_count():
		var original := node.mesh.surface_get_material(i) as StandardMaterial3D
		var foliage := asset in WIND_TREES and original.resource_name == "Dry paint"
		var herb := asset in WIND_HERBS and original.resource_name == "Dry paint"
		var glowing := original.emission_enabled
		var key := "%s/%s/%s/%s" % [original.resource_name, foliage, herb, glowing]
		if not _paint_cache.has(key):
			var paint := _material(3, foliage or herb, herb)
			paint.set_shader_parameter("glow", 0.68 if glowing else 0.0)
			paint.set_shader_parameter("polish", 0.35 if original.resource_name == "Polished" else 0.0)
			_paint_cache[key] = paint
		node.set_surface_override_material(i, _paint_cache[key])


func _build_props() -> void:
	# 整桌下沿各留一棵树，树冠按实际投影避让工具箱、仪式盘与贴纸页。
	for spec in [
		["03_elder", Vector2(57, 1092), 0.92, 0],
		["42_curl_fir", Vector2(1220, 1080), 0.84, 0],
		["45_wisp_rock", Vector2(198, 1198), 0.49, -15],
		["46_spotted_caps", Vector2(160, 984), 0.46, -6],
		["31_fern", Vector2(51, 1166), 0.39, 12],
		["11_log", Vector2(1056, 1181), 0.41, 8],
		["47_dewberry", Vector2(1152, 1121), 0.38, -10],
		["23_glowcaps", Vector2(1146, 1001), 0.40, 13],
		["25_bells", Vector2(276, 1227), 0.36, -4],
		["24_daisies", Vector2(889, 1158), 0.28, 7],
		["30_herb", Vector2(157, 105), 0.20, 6],
		["23_glowcaps", Vector2(161, 128), 0.36, 0],
		["46_spotted_caps", Vector2(1107, 621), 0.24, -6],
		["31_fern", Vector2(1105, 646), 0.18, 8],
		["24_daisies", Vector2(154, 720), 0.19, 0],
		["25_bells", Vector2(1109, 737), 0.15, 0],
	]: _prop(spec[0], spec[1], spec[2], spec[3])


func _build_mist() -> void:
	_fog_paint = ShaderMaterial.new()
	_fog_paint.shader = VEIL
	# 靠水两端和落水处共用近地薄雾，深度测试由棋盘与抽屉自然遮住。
	for rect: Rect2 in [Rect2(-12, 184, 226, 476), Rect2(1067, 52, 229, 422), Rect2(1149, 20, 130, 107)]:
		var plane := PlaneMesh.new()
		plane.size = rect.size * 0.01
		var model := _model(plane, "BankMist", _fog_paint)
		model.position = _at(rect.get_center(), 0.19)
		model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_spirits() -> void:
	_ghost_paint = ShaderMaterial.new()
	_ghost_paint.shader = VEIL
	_ghost_paint.set_shader_parameter("spirit", true)
	var form := SurfaceTool.new()
	form.begin(Mesh.PRIMITIVE_TRIANGLES)
	const RINGS := 9 # 原创小幽魂的裙摆、肩、圆头连续成体，底摆有长短不同的褶尾
	const SIDES := 14 # 用立体环面而不是朝向镜头的图片
	const RADII := [0.155, 0.130, 0.105, 0.100, 0.105, 0.110, 0.093, 0.061, 0.0] # 头顶闭合，避免俯视机位看进空洞
	for j in RINGS:
		var h := float(j) / (RINGS - 1)
		var radius: float = RADII[j]
		for i in SIDES:
			var angle := TAU * i / SIDES
			var tail := (0.025 + 0.026 * sin(i * 2.7)) * pow(1.0 - h, 4.0)
			form.set_uv(Vector2(float(i) / SIDES, h))
			form.add_vertex(Vector3(cos(angle) * radius + 0.065 * pow(1.0 - h, 2.0), h * 0.38 + tail, sin(angle) * radius))
			if j > 0:
				var a := (j - 1) * SIDES + i
				var b := (j - 1) * SIDES + (i + 1) % SIDES
				for n in [a, b, b + SIDES, a, b + SIDES, a + SIDES]: form.add_index(n)
	form.generate_normals()
	var body := form.commit()
	# 随夜色在树脚与桌布留白处游走，不穿过底座。
	for p in [Vector2(251, 1148), Vector2(985, 1206), Vector2(263, 740), Vector2(916, 1180), Vector2(370, 1188)]:
		var ghost := Node3D.new()
		ghost.name = "WanderingSpirit%d" % _spirits.size()
		add_child(ghost)
		ghost.position = _at(p, 0.18)
		if _spirits.size() == 2: ghost.scale = Vector3.ONE * 0.62
		_spirits.append(ghost)
		_spirit_origins.append(ghost.position)
		var mesh := MeshInstance3D.new()
		mesh.mesh = body
		mesh.layers = 1
		mesh.material_override = _ghost_paint
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ghost.add_child(mesh)
		# 眼窝是两个小的实体凹色珠；停在头部前方，正常俯视机位可读出幽魂朝向。
		var eye_paint := StandardMaterial3D.new()
		eye_paint.albedo_color = Color("123f4d")
		eye_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for dx: float in [-0.043, 0.043]:
			var eye := MeshInstance3D.new()
			var sphere := SphereMesh.new()
			sphere.radius = 0.020
			sphere.height = 0.049
			sphere.radial_segments = 8
			sphere.rings = 4
			eye.mesh = sphere
			eye.layers = 1
			eye.position = Vector3(dx, 0.30, 0.060)
			eye.material_override = eye_paint
			eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ghost.add_child(eye)


func _build_rain() -> void:
	# 一批真实细雨条，全部在桌面世界里接受深度遮挡；不覆盖卡面或全屏绘制。
	_rain_paint = ShaderMaterial.new()
	_rain_paint.shader = VEIL
	_rain_paint.set_shader_parameter("rain", true)
	var ribbon := SurfaceTool.new()
	ribbon.begin(Mesh.PRIMITIVE_TRIANGLES)
	for point in [Vector3(-0.003, 0, 0), Vector3(0.003, 0, 0), Vector3(0.021, 0.17, -0.062), Vector3(-0.003, 0, 0), Vector3(0.021, 0.17, -0.062), Vector3(0.015, 0.17, -0.062)]:
		ribbon.set_uv(Vector2(point.x / 0.024, point.y / 0.17))
		ribbon.add_vertex(point)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = ribbon.commit()
	var points: Array[Vector2] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 6122607
	for i in 190:
		var p := Vector2(rng.randf_range(8, 170) if i % 2 else rng.randf_range(1107, 1265), rng.randf_range(8, 1232))
		if _open_bank(p) and _area_free(Rect2(p - Vector2(14, 25), Vector2(28, 50))): points.append(p)
	multi.instance_count = points.size()
	for i in points.size():
		# 降雨轨迹最高点保持在抽屉表面以下，拉开后仍然净空。
		multi.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, Vector3.UP * 0.67, Vector3.BACK), _at(points[i], RELIEF_BASE + 0.07)))
		multi.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), 0, 1))
	_rain_mesh = MultiMeshInstance3D.new()
	_rain_mesh.name = "FineRain"
	_rain_mesh.multimesh = multi
	_rain_mesh.material_override = _rain_paint
	_rain_mesh.layers = 1
	_rain_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain_mesh.custom_aabb = AABB(Vector3(-7, 0, -7), Vector3(14, 2, 14))
	add_child(_rain_mesh)


func set_atmosphere(phase: float, weather: String, seconds: float) -> void:
	_phase = phase
	_weather = weather
	_seconds = seconds
	if not _ready_to_draw: return
	var p := fposmod(phase, 4.0)
	var i := floori(p)
	var t := p - i
	var next := (i + 1) % 4
	var tint: Color = TINT[i].lerp(TINT[next], t)
	var night := (1.0 - smoothstep(0.0, 1.0, absf(p - 3.0)))
	var rain := float(weather == "rain")
	var clearing := float(weather == "sunbreak") * (1.0 - night)
	for paint in _paints:
		paint.set_shader_parameter("grove_time", seconds)
		paint.set_shader_parameter("grove_rain", rain)
		paint.set_shader_parameter("grove_sunbreak", clearing)
		paint.set_shader_parameter("grove_light", 1.0 - night)
		paint.set_shader_parameter("phase_tint", Vector3(tint.r, tint.g, tint.b))
		paint.set_shader_parameter("night_amount", night)
	var mist := lerpf(FOG[i], FOG[next], t) + rain * 0.10 + clearing * 0.035
	_fog_paint.set_shader_parameter("seconds", seconds)
	_fog_paint.set_shader_parameter("density", mist)
	var mist_tint := tint.lerp(Color("bdded7"), 0.50)
	_fog_paint.set_shader_parameter("mist_tint", Vector3(mist_tint.r, mist_tint.g, mist_tint.b))
	_ghost_paint.set_shader_parameter("seconds", seconds)
	_ghost_paint.set_shader_parameter("density", night * 0.79)
	_rain_mesh.visible = rain > 0.0
	_rain_paint.set_shader_parameter("seconds", seconds)
	_rain_paint.set_shader_parameter("density", rain * 0.44)
	for j in _spirits.size():
		var ghost := _spirits[j]
		ghost.visible = night > 0.01
		var clock := seconds * 0.43 + j * 2.19
		ghost.position = _spirit_origins[j] + Vector3(sin(clock) * 0.17, sin(clock * 1.7) * 0.075, cos(clock * 0.7) * (0.025 if j == 2 else 0.12))
		ghost.rotation.y = sin(clock * 0.54) * 0.20
