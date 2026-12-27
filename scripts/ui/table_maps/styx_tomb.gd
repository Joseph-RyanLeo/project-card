extends Node3D

## 冥河墓穴。1280×1240 标注坐标由正式正交相机投回桌面，动态只跟随公共可见时钟。
const SURFACE := 0.174 # 原木桌面上的薄地形基底，单位米
const WATER_HEIGHT := 0.252 # 水面高于原桌布，低于收藏底座和抽屉
const ICE_HEIGHT := 0.241 # 冰面盖住石板，靠近指示物托盘也不穿底
const PROP_DIR := "res://assets/props/styx_tomb/%s/%s.glb"
const GROUND = preload("res://scripts/ui/table_maps/styx_tomb/ground.gdshader")
const WATER = preload("res://scripts/ui/table_maps/styx_tomb/water.gdshader")
const MIST = preload("res://scripts/ui/table_maps/styx_tomb/mist.gdshader")
const SKULL = preload("res://assets/props/styx_tomb/river_skull/river_skull.glb")
const MINIATURE = preload("res://shaders/resource_paint.tres")
const FUNCTION_LAYOUT = preload("res://scripts/ui/map_function_layout.gd")
const BATTLE_RESERVES := [Rect2(0,0,165,140), Rect2(1090,570,190,170)]
# 自左至右每 160 像素的北岸、南岸纵坐标。河流方向相反，首尾各延到画幅外 80 像素。
const BANKS := [
	Vector2(280,701), Vector2(242,681), Vector2(209,655), Vector2(182,626), Vector2(157,596),
	Vector2(134,563), Vector2(102,530), Vector2(58,496), Vector2(-12,460),
]
const RIVER_STEPS := 120 # 沿流向每 12 个设计像素取一对岸点
const PETAL_COUNT := 72 # 每三片花瓣组成一小簇，同一批次漂流
const SNOW_COUNT := 60 # 冰风只带少量雪片，不使用全屏天气层
# 先排两侧收起抽屉可见的河段，再向桌垫下面延续。z 为浮颅相对于 36 像素原型的大小。
const SURFACING := [
	Vector3(1222,19,0.69), Vector3(1138,130,1.04), Vector3(1191,268,1.13), Vector3(1244,192,0.78),
	Vector3(61,328,1.03), Vector3(151,292,0.81), Vector3(107,538,0.88), Vector3(48,639,1.06),
	Vector3(335,457,0.93), Vector3(558,291,0.79), Vector3(714,467,1.07), Vector3(940,240,0.97),
]
var _camera: Camera3D
var _projection: Transform3D
var _rng := RandomNumberGenerator.new()
var _banks := PackedVector2Array()
var _water := ShaderMaterial.new()
var _mist := ShaderMaterial.new()
var _petals: MultiMeshInstance3D
var _snow: MultiMeshInstance3D
var _skulls: MultiMeshInstance3D
var _wakes: MultiMeshInstance3D
var _skull_mesh: Mesh
var _ghosts: Array[Node3D] = []
var _flowers: Array[Node3D] = []
var _paint_cache := {}
var _reserved := FUNCTION_LAYOUT.reserved_regions("styx_tomb")
var _drawers := FUNCTION_LAYOUT.drawer_regions()
var _drawer_covers: Array[Rect2] = []
var _phase := 0.0
var _seconds := 0.0
var _flow_seconds := 0.0 # 按时段速度积分，中午切换时花瓣不会瞬移


func _ready() -> void:
	_camera = get_viewport().get_camera_3d()
	if not _camera:
		push_error("冥河墓穴需要挂入带 Camera3D 的 WoodWorld/Table")
		return
	_rng.seed = 0x57A17 # 固定美术散布，不消耗对局随机数
	# 正交投影对像素与高度均为仿射，采样四个点即可在建网与逐帧更新时复用。
	var origin := _project(Vector2.ZERO, 0.0)
	_projection = Transform3D(
		(_project(Vector2(1280, 0), 0.0) - origin) / 1280.0,
		_project(Vector2.ZERO, 1.0) - origin,
		(_project(Vector2(0, 1240), 0.0) - origin) / 1240.0, origin)
	_build_river_path()
	_build_ground()
	_build_water()
	_build_shores()
	_build_memorials()
	_build_skulls()
	_build_weather()
	set_atmosphere(0.0, "clear", 0.0)


func set_atmosphere(phase: float, weather: String, seconds: float) -> void:
	if not _petals: return
	_phase = fposmod(phase, 4.0)
	var night := _weight(3)
	var flow_rate := lerpf(1.0, 0.37, _weight(1))
	_flow_seconds = seconds * flow_rate if seconds < _seconds else _flow_seconds + (seconds - _seconds) * flow_rate
	_seconds = seconds
	_water.set_shader_parameter("seconds", _flow_seconds)
	_water.set_shader_parameter("night", night)
	_mist.set_shader_parameter("seconds", seconds)
	_mist.set_shader_parameter("density", 0.05 + 0.45 * _weight(0) + 0.08 * night)
	_petals.visible = night < 0.99
	if _petals.visible: _update_petals(_flow_seconds, night)
	_skulls.visible = night > 0.01
	_wakes.visible = _skulls.visible
	if _skulls.visible: _update_skulls(seconds, night)
	for i in _flowers.size():
		_flowers[i].rotation.z = sin(seconds * 0.7 + i * 2.0) * (0.035 if weather == "ice_wind" else 0.012)
	_snow.visible = weather == "ice_wind"
	if _snow.visible: _update_snow(seconds)
	for i in _ghosts.size():
		var ghost := _ghosts[i]
		ghost.visible = weather == "ghosts"
		if not ghost.visible: continue
		var t := fposmod(i * 0.193 + seconds * 0.013, 1.0)
		var pixel := _river_sample(t, sin(seconds * 0.3 + i) * 0.8)
		ghost.visible = not _blocked(pixel, 25.0)
		ghost.position = _floor(pixel, 0.50 + 0.12 * sin(seconds * 0.9 + i * 1.7))
		ghost.rotation.y = sin(seconds * 0.2 + i) * 0.4
		ghost.rotation.z = sin(seconds * 0.7 + i) * 0.09


func _weight(period: int) -> float:
	var distance := absf(_phase - period)
	return 1.0 - smoothstep(0.0, 1.0, minf(distance, 4.0 - distance))


func set_drawer_openness(amounts: Vector4) -> void:
	# 从公共灯光接收四块抽屉的实际位置。只让水面以上的游魂与风雪避让，河水本身遵循深度遮挡。
	_drawer_covers.clear()
	for slot in 4:
		if amounts[slot] <= 0.0: continue
		var region := _drawers[0 if slot < 2 else 1]
		if slot % 2 == 0: region.end.y = 365.0
		else: region = Rect2(region.position.x, 365.0, region.size.x, region.end.y - 365.0)
		region.position.x += (1.0 - amounts[slot]) * (183.0 if slot < 2 else -183.0)
		_drawer_covers.append(region)


func _blocked(pixel: Vector2, margin: float) -> bool:
	for region in _drawer_covers:
		if region.grow(margin).has_point(pixel): return true
	for region in _reserved:
		if region.grow(margin).has_point(pixel): return true
	for region: Rect2 in BATTLE_RESERVES:
		if region.grow(margin).has_point(pixel): return true
	return false


func _project(pixel: Vector2, height: float) -> Vector3:
	var sample := pixel * Vector2(get_viewport().size) / Vector2(1280, 1240)
	var origin := _camera.project_ray_origin(sample)
	var ray := _camera.project_ray_normal(sample)
	return origin + ray * ((height - origin.y) / ray.y)


func _floor(pixel: Vector2, height: float = SURFACE) -> Vector3:
	return _projection * Vector3(pixel.x, height, pixel.y)


func _build_river_path() -> void:
	for i in RIVER_STEPS + 1:
		var x := (1360.0 - i * 12.0) / 160.0
		var k := clampi(floori(x), 0, BANKS.size() - 2)
		var a: Vector2 = BANKS[k]
		var b: Vector2 = BANKS[k + 1]
		var before: Vector2 = BANKS[k - 1] if k > 0 else a * 2.0 - b
		var after: Vector2 = BANKS[k + 2] if k + 2 < BANKS.size() else b * 2.0 - a
		var shore := a.cubic_interpolate(b, before, after, x - k)
		shore += Vector2(sin(i * 0.52), cos(i * 0.41)) * 3.8 + Vector2(_rng.randf_range(-2,2), _rng.randf_range(-2,2))
		_banks.append(shore)


func _span(t: float) -> Vector2:
	var index := clampf(t, 0.0, 1.0) * RIVER_STEPS
	var i := mini(floori(index), RIVER_STEPS - 1)
	return _banks[i].lerp(_banks[i + 1], index - i)


func _river_sample(t: float, side: float = 0.0) -> Vector2:
	var shore := _span(t)
	return Vector2(1360.0 - 1440.0 * t, lerpf(shore.x, shore.y, (side + 1.0) * 0.5))


func _ground_paint(finish: int) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = GROUND
	paint.set_shader_parameter("finish", finish)
	return paint


func _build_ground() -> void:
	var earth := SurfaceTool.new()
	earth.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(earth, [_floor(Vector2(0, 0)), _floor(Vector2(1280, 0)), _floor(Vector2(1280, 1240)), _floor(Vector2(0, 1240))], Color.WHITE)
	_finish(earth, _ground_paint(1), "DampEarth")
	var stone := SurfaceTool.new()
	var timber := SurfaceTool.new()
	stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	timber.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 石板间夹两截风化旧栈道。依岸距削小破损的边砖，中央水下不铺不可见的面。
	for row in 25:
		var y := row * 53 - 4
		var x := -_rng.randf_range(12, 96)
		while x < 1280:
			var wood := (y >= 738 and y <= 850 and x < 545) or (y >= 949 and x > 685 and x < 1160)
			var width := _rng.randf_range(102, 174) if wood else _rng.randf_range(59, 99)
			var center := Vector2(x + width * 0.5, y)
			x += width
			var shore := _span((1360.0 - center.x) / 1440.0)
			var distance := maxf(shore.x - y, y - shore.y)
			if distance < 8.0: continue
			var worn := 1.0 - smoothstep(0.0, 108.0, distance)
			if _rng.randf() < worn * 0.36: continue
			if wood:
				for side in [-13, 13]:
					var offset := center + Vector2(0,side)
					var extent := Vector2(width * 0.5 - 1.5, 12)
					_slab(timber, _tile(offset, extent, 0.11), SURFACE, 0.049, Color("64423b").lerp(Color("916852"), _rng.randf()))
					for end: int in [-1,1]:
						var pin := offset + Vector2(end * (extent.x - 7), 0)
						_slab(stone, _tile(pin, Vector2(1.7,1.7), 0.55), 0.224, 0.009, Color("aa8d66"))
			else:
				var extent := Vector2(width * 0.5 - 1.0, 25.5) * (1.0 - worn * 0.29)
				var tint := Color("424956").lerp(Color("787476"), _rng.randf())
				_slab(stone, _tile(center, extent, 0.23 + 0.36 * worn), SURFACE, _rng.randf_range(0.038,0.051), tint)
	_finish(stone, _ground_paint(0), "WornFlagstones")
	_finish(timber, _ground_paint(2), "OldLanding")


func _tile(center: Vector2, extent: Vector2, chip: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for corner: Vector2 in [Vector2(-1,-1), Vector2(1,-1), Vector2(1,1), Vector2(-1,1)]:
		var point := center + corner * extent
		for axis: Vector2 in [Vector2.DOWN, Vector2.RIGHT] if corner.x == corner.y else [Vector2.RIGHT, Vector2.DOWN]:
			points.append(point - axis * corner * extent * _rng.randf_range(0.045, chip))
	return points


func _build_water() -> void:
	_water.shader = WATER
	var stream := SurfaceTool.new()
	stream.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in RIVER_STEPS:
		var a := float(i) / RIVER_STEPS
		var b := float(i + 1) / RIVER_STEPS
		_quad(stream, [_floor(_river_sample(a,-1), WATER_HEIGHT), _floor(_river_sample(a,1), WATER_HEIGHT),
			_floor(_river_sample(b,1), WATER_HEIGHT), _floor(_river_sample(b,-1), WATER_HEIGHT)],
			Color.WHITE, [Vector2(0,a), Vector2(1,a), Vector2(1,b), Vector2(0,b)])
	_finish(stream, _water, "StyxCurrent")
	_mist.shader = MIST
	var haze := SurfaceTool.new()
	haze.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 14:
		var point := _river_sample((i + 0.5) / 14.0, 0.48 * sin(i * 2.65))
		var half := Vector2(193, 118)
		var y := 0.29 + float(i % 3) * 0.035
		_quad(haze, [_floor(point-half,y), _floor(point+Vector2(half.x,-half.y),y), _floor(point+half,y), _floor(point+Vector2(-half.x,half.y),y)], Color.WHITE, [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN])
	_finish(haze, _mist, "RiverMist")
	var bloom := SurfaceTool.new()
	bloom.begin(Mesh.PRIMITIVE_TRIANGLES)
	_petal(bloom, Transform3D.IDENTITY, Color("ff5464"))
	bloom.generate_normals()
	var petal := bloom.commit()
	petal.surface_set_material(0, _flower_paint())
	_petals = _multimesh(petal, PETAL_COUNT, "RedPetals")


func _build_shores() -> void:
	var rocks := SurfaceTool.new()
	rocks.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		for i in 174:
			var t := _rng.randf()
			var point := _river_sample(t, side)
			var inset := _rng.randf_range(-4, 43)
			point.y += inset * side
			var size := Vector2(_rng.randf_range(4, 16), _rng.randf_range(3, 10))
			var polygon := PackedVector2Array()
			for corner in 6:
				var angle := TAU * corner / 6.0
				polygon.append(point + Vector2.from_angle(angle) * size * _rng.randf_range(0.7,1.1))
			var tint := Color("40545b").lerp(Color("9a9584"), _rng.randf() * 0.82)
			_slab(rocks, polygon, 0.206, _rng.randf_range(0.048,0.081), tint)
	_finish(rocks, _ground_paint(0), "BrokenBanks")
	var ice := SurfaceTool.new()
	ice.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 蓝线两端延伸出画幅。下方冰层越过常规收藏视野的 1084 行，一直铺到桌沿。
	_ice_sheet(ice, [Vector2(-16,263), Vector2(68,239), Vector2(165,193), Vector2(256,144),
		Vector2(355,81), Vector2(450,0), Vector2(467,-16)], -16.0)
	_ice_sheet(ice, [Vector2(-16,856), Vector2(64,898), Vector2(145,951), Vector2(219,1007),
		Vector2(289,1071), Vector2(342,1144), Vector2(380,1256)], 1256.0)
	for crack: Vector4 in [Vector4(45,248,63,73),Vector4(159,195,123,128),Vector4(247,149,136,72),
		Vector4(372,70,234,34),Vector4(135,15,47,97),Vector4(222,5,180,107),
		Vector4(44,887,133,1014),Vector4(161,965,0,1037),Vector4(271,1055,219,1166),
		Vector4(333,1132,258,1137),Vector4(333,1212,139,1180),Vector4(32,1178,217,1063)]:
		_fracture(ice, Vector2(crack.x,crack.y), Vector2(crack.z,crack.w))
	for patch: Vector3 in [Vector3(168,45,18), Vector3(18,211,15), Vector3(124,167,11),
		Vector3(80,225,21),Vector3(227,86,14),Vector3(308,62,11),Vector3(242,122,9),
		Vector3(189,1118,18), Vector3(40,1145,15), Vector3(312,1190,14), Vector3(32,956,17),
		Vector3(149,1034,17), Vector3(181,1053,11), Vector3(208,1043,8)]:
		_ice_cluster(ice, Vector2(patch.x,patch.y), patch.z)
	_finish(ice, _ground_paint(3), "FrostShards")


func _ice_sheet(ice: SurfaceTool, contour: Array[Vector2], limit: float) -> void:
	var inward := signf(limit - contour[0].y)
	var a := contour[0]
	var rim_a := a
	for i in range(1,contour.size()):
		var count := ceili(contour[i - 1].distance_to(contour[i]) / 28.0)
		for j in range(1, count + 1):
			var b := contour[i - 1].lerp(contour[i], float(j) / count)
			b.y += _rng.randf_range(-7.0, 7.0)
			var rim_b := b + Vector2.DOWN * inward * _rng.randf_range(2.0, 7.0)
			var blue := Color("659aca").lerp(Color("95cfec"), _rng.randf() * 0.58)
			_quad(ice, [_floor(rim_a,ICE_HEIGHT), _floor(rim_b,ICE_HEIGHT),
				_floor(Vector2(b.x,limit),ICE_HEIGHT), _floor(Vector2(a.x,limit),ICE_HEIGHT)], Color("6da9d1"))
			_quad(ice, [_floor(a,0.217), _floor(b,0.217), _floor(b,0.236), _floor(a,0.236)], blue.darkened(0.37))
			_quad(ice, [_floor(a,0.236), _floor(b,0.236), _floor(rim_b,ICE_HEIGHT), _floor(rim_a,ICE_HEIGHT)], blue.lightened(0.55))
			for shard in _rng.randi_range(1,4):
				var p := a.lerp(b, _rng.randf()) - Vector2.DOWN * inward * _rng.randf_range(-7,23)
				var radius := _rng.randf_range(3,14)
				var skew := _rng.randf() * TAU
				var points := PackedVector2Array()
				for k in 5:
					var v := Vector2.from_angle(skew + TAU * k / 5.0)
					points.append(p + v * Vector2(radius, radius * 0.76) * _rng.randf_range(0.57,1.1))
				_slab(ice, points, 0.222, _rng.randf_range(0.023,0.034), blue.lightened(_rng.randf() * 0.47))
			a = b
			rim_a = rim_b


func _fracture(ice: SurfaceTool, from: Vector2, to: Vector2) -> void:
	var a := from
	var axis := (to - from).normalized().orthogonal()
	for i in 7:
		var b := from.lerp(to, (i + 1) / 7.0) + axis * _rng.randf_range(-9,9)
		var width := 0.009 - i * 0.0011
		_ribbon(ice, _floor(a,0.243), _floor(b,0.243), width, Color("326389"))
		_ribbon(ice, _floor(a+Vector2.RIGHT,0.244), _floor(b+Vector2.RIGHT,0.244), width * 0.72, Color("daffff"))
		if i == 2 or i == 4:
			var fork := a + (to - a).rotated(0.94 if i == 2 else -0.83) * 0.31
			var mid := a.lerp(fork, 0.45) + axis * _rng.randf_range(-7,7)
			_ribbon(ice, _floor(a,0.245), _floor(mid,0.245), 0.007, Color("d7f5ff"))
			_ribbon(ice, _floor(mid,0.245), _floor(fork,0.245), 0.004, Color("d7f5ff"))
		a = b


func _ice_cluster(ice: SurfaceTool, point: Vector2, size: float) -> void:
	# 以六棱柱破开冰层，越靠抽屉越矮。冰棱尖端亦低于抽屉底面 0.42 米。
	for i in 5:
		var direction := Vector2.from_angle(2.4 * i)
		var radius := size * (0.55 if i == 0 else _rng.randf_range(0.20,0.47))
		var base := point + direction * (0.0 if i == 0 else size * 0.66)
		var tip := base + direction * radius * 1.5 + Vector2.UP * radius * 1.9
		var peak := minf(0.392, ICE_HEIGHT + radius * 0.019)
		for j in 6:
			var p := Vector2.from_angle(TAU * j / 6.0) * radius
			var q := p.rotated(TAU / 6.0)
			var a := _floor(base + p, ICE_HEIGHT)
			var b := _floor(base + q, ICE_HEIGHT)
			var c := _floor(tip.lerp(base, 0.4) + q * 0.74, peak - 0.02)
			var d := _floor(tip.lerp(base, 0.4) + p * 0.74, peak - 0.02)
			var color := Color("4c77ca").lerp(Color("b4f4fc"), 0.5 + 0.47 * sin(j * 1.6))
			_quad(ice, [a,b,c,d], color)
			for v in [d,c,_floor(tip,peak)]:
				ice.set_color(color.lightened(0.43))
				ice.add_vertex(v)


func _build_memorials() -> void:
	# 战斗全开抽屉时，两位英雄与牌框之间仍然各有一处可见的墓饰。
	_prop("tomb_frost_cross", Vector2(160,141), 0.28, -0.12, false, -62, 0.068)
	_prop("tomb_frost_bones", Vector2(159,134), 0.21, -0.14)
	_prop("tomb_rose_skull", Vector2(1108,634), 0.22, -0.08, false, -35, 0.045)
	_prop("tomb_frost_coffin", Vector2(79,1010), 0.66, 0.18, false, 0, 0.017)
	_prop("tomb_frost_wings", Vector2(143,1173), 0.70, -0.22, false, 0, 0.017)
	_prop("tomb_frost_bones", Vector2(247,1140), 0.47, -0.4, false, 0, 0.017)
	_prop("tomb_column", Vector2(459,1128), 0.60, 0.4)
	# 从红线内缘到桌沿，错开完整祭品和散骨，留出祭坛及指示物的净空。
	_prop("tomb_lilies", Vector2(816,1126), 0.53, -0.25, true)
	_prop("tomb_crown_bones", Vector2(732,1161), 0.65, -0.5)
	_prop("tomb_rose_skull", Vector2(963,1178), 0.66, -0.3)
	_prop("tomb_lilies", Vector2(1080,1174), 0.53, 0.4, true)
	_prop("tomb_flower_steps", Vector2(1158,1212), 0.74, 0.08)
	_prop("tomb_rose_skull", Vector2(1241,1191), 0.58, -0.25)
	_prop("tomb_lilies", Vector2(1017,799), 0.53, -0.25, true)
	_prop("tomb_crown_bones", Vector2(931,905), 0.65, 0.29)
	var plants := SurfaceTool.new()
	plants.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bones := SurfaceTool.new()
	bones.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 小花贴着英雄圆座两边和底部的空隙生长，近处骨节与花冠互相穿插。
	for patch: Vector3 in [
		Vector3(1106,601,0.76), Vector3(1104,673,0.86), Vector3(1127,709,0.78),
		Vector3(1259,605,0.94), Vector3(1262,689,0.96), Vector3(1229,716,0.72),
		Vector3(1233,589,0.52), Vector3(1269,627,0.51), Vector3(1147,721,0.57),
		Vector3(1044,704,0.87), Vector3(953,796,0.98), Vector3(880,860,0.8),
		Vector3(1015,940,1.42), Vector3(841,997,1.18), Vector3(777,1040,0.84),
		Vector3(685,1096,0.93), Vector3(665,1196,1.27), Vector3(864,1181,1.29),
		Vector3(1016,1149,0.97), Vector3(1204,1162,0.9)]:
		_bouquet(plants, Vector2(patch.x, patch.y), patch.z)
	for pair: Vector3 in [Vector3(1104,653,0.7),Vector3(1124,688,0.6),Vector3(1262,651,1.0),
		Vector3(1161,720,0.84),Vector3(1241,708,0.65),Vector3(920,803,1.2),
		Vector3(1002,872,1.45),Vector3(857,950,1.25),Vector3(802,1030,1.45),
		Vector3(742,1090,1.09),Vector3(815,1197,1.5),Vector3(905,1135,1.37),
		Vector3(1027,1191,1.27),Vector3(1104,1221,1.0)]:
		var pixel := Vector2(pair.x,pair.y)
		var angle := _rng.randf_range(-0.92,0.92)
		if pair.x > 1250.0: angle = 1.22
		for i in 2:
			_femur(bones, pixel + Vector2(i * 4, i * 6), angle - i * 0.72, pair.z * (1.0 - 0.24 * i))
	# 技能盘下方是收藏视角仍可见的桌布。红花和骨件只作低于底座的浅浮雕。
	for patch: Vector3 in [Vector3(1256,956,0.82),Vector3(1232,977,1.04),Vector3(1257,1016,1.32),
		Vector3(1179,1036,1.36),Vector3(1137,1067,0.94),Vector3(1209,1061,0.77),Vector3(1266,1088,0.92)]:
		_bouquet(plants, Vector2(patch.x,patch.y), patch.z, 0.08)
	for detail: Vector4 in [Vector4(1191,979,0.51,1.35),Vector4(1191,980,-0.72,1.10),
		Vector4(1224,1014,-0.83,1.06),Vector4(1150,1031,-0.31,0.78),Vector4(1237,1067,0.69,1.40)]:
		_femur(bones,Vector2(detail.x,detail.y),detail.z,detail.w,0.22)
	_finish(plants, _flower_paint(), "CrimsonAsphodel")
	_finish(bones, _vertex_material(0.79), "OssuaryScatter")


func _flower_paint() -> StandardMaterial3D:
	var paint := _vertex_material(0.66)
	paint.emission_enabled = true
	paint.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	paint.emission = Color("ffb1ad")
	paint.emission_energy_multiplier = 0.74
	return paint


func _bouquet(surface: SurfaceTool, pixel: Vector2, size: float, relief := 1.0) -> void:
	var origin := _floor(pixel, 0.23)
	var vertical := Vector3.UP * relief
	var rotation := _rng.randf() * TAU
	for i in 9:
		var axis := Vector3(cos(i * 2.4),0,sin(i * 2.4)) * size
		var side := axis.cross(Vector3.UP) * 0.039
		var tip := origin + axis * _rng.randf_range(0.13,0.29) + vertical * 0.037
		var mid := origin.lerp(tip, 0.57) + vertical * 0.027
		_quad(surface, [origin, mid + side, tip, mid - side], Color("495e36").lerp(Color("73974a"), _rng.randf()))
	for i in 4:
		var angle := rotation + i * 2.36
		var center := origin + Vector3(cos(angle),0,sin(angle)) * (0.0 if i == 0 else 0.143 * size)
		center += vertical * (0.15 if i == 0 else 0.09) * size
		var scale := size * (1.15 if i == 0 else _rng.randf_range(0.58,0.90))
		for petal in 9:
			var inner := petal > 4
			var basis := Basis(Vector3.UP, petal * TAU / (4.0 if inner else 5.0) + i * 0.7)
			basis = basis * Basis(Vector3.RIGHT, -0.58 if inner else -0.13)
			basis = basis.scaled(Vector3(1,relief,1) * scale * (0.60 if inner else 1.0))
			_petal(surface, Transform3D(basis,center), Color("ff4951") if inner else Color("de1837"))
		var h := center + vertical * 0.04
		var r := scale * 0.018
		_quad(surface,[h-Vector3.RIGHT*r,h-Vector3.BACK*r,h+Vector3.RIGHT*r,h+Vector3.BACK*r], Color("ffd264"))


func _petal(surface: SurfaceTool, pose: Transform3D, tint: Color) -> void:
	# 叶基、瓣腹和两片略翻起的瓣尖。浮瓣和岸上的重瓣花用同一种折面。
	var root := pose.origin
	var fold := pose * Vector3(0,0.012,0.061)
	var cleft := pose * Vector3(0,0.021,0.093)
	for sign_x in [-1.0,1.0]:
		var edge := pose * Vector3(sign_x * 0.046,0.016,0.066)
		var tip := pose * Vector3(sign_x * 0.024,0.031,0.103)
		var shoulder := pose * Vector3(sign_x * 0.03,0.002,0.031)
		_quad(surface, [root,shoulder,edge,fold], tint.darkened(0.18 if sign_x < 0 else 0.36))
		_quad(surface, [fold,edge,tip,cleft], tint if sign_x > 0 else tint.lightened(0.20))


func _femur(surface: SurfaceTool, pixel: Vector2, angle: float, size: float, relief := 1.0) -> void:
	var axis := Vector3(cos(angle),0,sin(angle)) * size
	var side := axis.cross(Vector3.UP)
	var origin := _floor(pixel,0.234 + relief * 0.014)
	var tint := Color("eadfc8")
	# 骨干收腰，关节双髁向两侧张开，浅棕背面压在砖面上。
	for j in 8:
		var arc := TAU * j / 8.0
		var p := side * cos(arc) + Vector3.UP * sin(arc) * size * relief
		var q := side * cos(arc+PI/4) + Vector3.UP * sin(arc+PI/4) * size * relief
		for end: int in [-1,1]:
			var neck := origin + axis * end * 0.125
			_quad(surface, [origin+p*0.016, origin+q*0.016, neck+q*0.024, neck+p*0.024], tint)
			for lobe: int in [-1,1]:
				var joint := neck + axis * end * 0.017 + side * lobe * 0.017
				var cap := joint + axis * end * 0.027
				_quad(surface, [neck+p*0.019,neck+q*0.019,joint+q*0.027,joint+p*0.027], tint)
				_quad(surface, [joint+p*0.027,joint+q*0.027,cap+q*0.008,cap+p*0.008], tint.lightened(0.15))


func _prop(asset: String, pixel: Vector2, size: float, yaw: float, sway := false, tilt_degrees: float = 0.0, rise: float = 0.0) -> Node3D:
	var source := load(PROP_DIR % [asset, asset]) as PackedScene
	var prop := source.instantiate() as Node3D
	prop.name = asset
	add_child(prop)
	prop.position = _floor(pixel, SURFACE + 0.05) + Vector3.UP * rise
	prop.scale = Vector3.ONE * size
	prop.rotation.y = yaw
	prop.rotation_degrees.x = tilt_degrees
	prop.set_meta("map_pixel",pixel)
	# 包含卧放姿态和高度的完整投影；墓碑、灵火与枝骨均不得从抽屉底面和外沿穿出。
	var parts := prop.find_children("*", "MeshInstance3D", true, false)
	var clearances := _reserved + _drawers
	for part: MeshInstance3D in parts:
		var bounds := Rect2(_camera.unproject_position(part.global_position), Vector2.ZERO)
		for corner in 8:
			bounds = bounds.expand(_camera.unproject_position(part.to_global(part.get_aabb().get_endpoint(corner))))
		var pixel_scale := Vector2(1280, 1240) / Vector2(get_viewport().size)
		bounds = Rect2(bounds.position * pixel_scale, bounds.size * pixel_scale).grow(3.0)
		for region: Rect2 in clearances:
			if bounds.intersects(region):
				prop.free()
				return null
	for part: MeshInstance3D in parts:
		if size < 0.6 or "bones" in asset or "skull" in asset:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for surface in part.mesh.get_surface_count():
			var original := part.mesh.surface_get_material(surface) as StandardMaterial3D
			if not original: continue
			if original.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or original.emission_enabled:
				var copy := original.duplicate() as StandardMaterial3D
				if original.emission_enabled: copy.emission_energy_multiplier *= 0.34
				part.set_surface_override_material(surface, copy)
			else:
				var key := Vector3(original.roughness, original.metallic_specular, original.metallic)
				if not _paint_cache.has(key):
					var paint := MINIATURE.duplicate() as ShaderMaterial
					paint.set_shader_parameter("finish", key)
					_paint_cache[key] = paint
				part.set_surface_override_material(surface, _paint_cache[key])
	if sway: _flowers.append(prop)
	return prop


func _build_skulls() -> void:
	var model := SKULL.instantiate() as Node3D
	_skull_mesh = (model.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D).mesh
	model.free()
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://scripts/ui/table_maps/styx_tomb/river_skull.gdshader")
	paint.set_shader_parameter("surface_height", WATER_HEIGHT)
	_skulls = _multimesh(_skull_mesh, SURFACING.size(), "SurfacingSkulls")
	_skulls.material_override = paint
	var wake := PlaneMesh.new()
	wake.size = Vector2(1,1)
	var foam := ShaderMaterial.new()
	foam.shader = preload("res://scripts/ui/table_maps/styx_tomb/wake.gdshader")
	wake.material = foam
	_wakes = _multimesh(wake, SURFACING.size(), "SkullRipples", true)
	# 同一颗颅骨作为静态遗骨，面朝斜上。MultiMesh 独立覆盖材质，原模型不写回。
	var scatter := [Vector3(1263,674,0.50), Vector3(1111,693,0.49), Vector3(1007,880,0.94),
		Vector3(851,940,0.87), Vector3(760,1080,0.74), Vector3(899,1132,0.85), Vector3(1017,1210,0.71)]
	var skulls := _multimesh(_skull_mesh, scatter.size(), "BleachedSkulls")
	var ivory := MINIATURE.duplicate() as ShaderMaterial
	ivory.set_shader_parameter("finish",Vector3(0.8,0.16,0))
	skulls.material_override = ivory
	for i in scatter.size():
		var pos: Vector3 = scatter[i]
		var basis := Basis(Vector3.UP, sin(i*4.7)*0.69) * Basis(Vector3.RIGHT, -1.03 + 0.24*cos(i))
		var center := _floor(Vector2(pos.x,pos.y),0.217 + pos.z * 0.19)
		skulls.multimesh.set_instance_transform(i, _skull_pose(basis, pos.z, center))


func _skull_pose(basis: Basis, size: float, center: Vector3) -> Transform3D:
	var scaled := basis.scaled(Vector3.ONE * size)
	return Transform3D(scaled, center - scaled * _skull_mesh.get_aabb().get_center())


func _update_skulls(seconds: float, night: float) -> void:
	for i in SURFACING.size():
		var spot: Vector3 = SURFACING[i]
		# 错开潜没、破水与仰面停留。水面真正截断面孔，无缩放弹出或透明排序。
		var cycle := fposmod(seconds * (0.096 + 0.005 * cos(i)) + i * 0.382, 1.0)
		var rise := smoothstep(0.03,0.26,cycle) * (1.0 - smoothstep(0.78,1.0,cycle)) * night
		var pixel := Vector2(spot.x,spot.y) + Vector2(-4.0 * cycle, 2.0 * sin(seconds * 0.73 + i))
		var yaw := sin(i * 2.13 + seconds * 0.24) * 0.43
		var basis := Basis(Vector3.UP,yaw) * Basis(Vector3.RIGHT,-1.04 - 0.26 * rise + 0.065 * sin(i + seconds))
		var depth := lerpf(-0.31, -0.066 + 0.009 * sin(seconds * 1.6 + i), rise) * spot.z
		var pose := _skull_pose(basis, spot.z, _floor(pixel, WATER_HEIGHT + depth))
		# 头骨的包围盒最高点也必须低于正式抽屉底面 0.42 米。
		var top := (pose * _skull_mesh.get_aabb()).end.y
		pose.origin.y -= maxf(0.0, top - 0.414)
		_skulls.multimesh.set_instance_transform(i, pose)
		var foam := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * spot.z), _floor(pixel, WATER_HEIGHT + 0.003))
		_wakes.multimesh.set_instance_transform(i, foam)
		_wakes.multimesh.set_instance_custom_data(i, Color(fposmod(cycle * 3.0,1.0), rise, 0, 1))


func _update_petals(seconds: float, night: float) -> void:
	for i in PETAL_COUNT:
		var group := floorf(i / 3.0)
		var lane := sin(group * 4.7) * 0.74 + 0.105 * sin(i * 1.91)
		var t := fposmod(group * 0.618034 + i % 3 * 0.014 + seconds * 0.009 * (1.0 - 0.22 * absf(lane)), 1.0)
		var pixel := _river_sample(t, lane + sin(seconds * 0.39 + i) * 0.044)
		var pos := _floor(pixel, WATER_HEIGHT + 0.009 + 0.004 * sin(seconds + i) - 0.08 * night)
		var basis := Basis(Vector3.UP, i * 2.4 + seconds * 0.38 + sin(seconds * 0.51 + i) * 0.4)
		basis = basis * Basis(Vector3.RIGHT, sin(seconds * 1.1 + i) * 0.10)
		var size := 1.06 + 0.34 * cos(i * 1.35)
		_petals.multimesh.set_instance_transform(i, Transform3D(basis.scaled(Vector3.ONE * size), pos))


func _build_weather() -> void:
	var gauze := _material(Color(0.56, 0.85, 0.78, 0.22), 0.95)
	gauze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gauze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gauze.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in 6:
		var cloak := SurfaceTool.new()
		cloak.begin(Mesh.PRIMITIVE_TRIANGLES)
		for ring in 6:
			for j in 12:
				var points := []
				for corner: Vector2i in [Vector2i(0,0),Vector2i(0,1),Vector2i(1,1),Vector2i(1,0)]:
					var angle := (j + corner.y) * TAU / 12.0
					var fraction := float(ring + corner.x) / 6.0
					var width := lerpf(0.19, 0.07, fraction) + 0.105 * sin(fraction * PI)
					var rag := (0.022 + 0.022 * sin((j + corner.y) * 5.0 + i)) * (1.0 - fraction)
					points.append(Vector3(cos(angle)*width, fraction*0.78+rag, sin(angle)*width*0.59))
				_quad(cloak, points, Color.WHITE)
		var ghost := _finish(cloak, gauze, "WanderingGhost%d" % i)
		ghost.scale = Vector3.ONE * 0.77
		var head := _sphere(Vector3(0.107,0.142,0.095), gauze)
		head.position.y = 0.84
		ghost.add_child(head)
		_ghosts.append(ghost)
	var flake := SphereMesh.new()
	flake.radius = 0.013
	flake.height = 0.008
	flake.radial_segments = 5
	flake.rings = 2
	var white := _material(Color("bad4cf"), 1.0)
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flake.material = white
	_snow = _multimesh(flake, SNOW_COUNT, "IceWindSnow")


func _update_snow(seconds: float) -> void:
	for i in SNOW_COUNT:
		var pixel := Vector2(fposmod(i * 249.3 - seconds * (50.0 + 11.0 * sin(i)), 1350.0) - 35.0, fposmod(i * 173.1 + seconds * 17.0, 1300.0) - 30.0)
		var height := 0.28 + fposmod(i * 0.37 - seconds * 0.19, 1.2)
		var basis := Basis.IDENTITY.scaled(Vector3.ONE * (0.65 + 0.35 * sin(i * 4.0)))
		if _blocked(pixel,2.0): basis = basis.scaled(Vector3.ZERO)
		_snow.multimesh.set_instance_transform(i, Transform3D(basis, _floor(pixel, height)))


func _sphere(size: Vector3, paint: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 10
	mesh.rings = 5
	node.mesh = mesh
	node.scale = size
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func _material(tint: Color, roughness: float) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = tint
	paint.roughness = roughness
	paint.metallic_specular = 0.2
	return paint


func _vertex_material(roughness: float) -> StandardMaterial3D:
	var paint := _material(Color.WHITE, roughness)
	paint.vertex_color_use_as_albedo = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	return paint


func _multimesh(mesh: Mesh, count: int, title: String, custom := false) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.name = title
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.use_custom_data = custom
	multi.instance_count = count
	node.multimesh = multi
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _finish(surface: SurfaceTool, paint: Material, title: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = title
	surface.generate_normals()
	node.mesh = surface.commit()
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _quad(surface: SurfaceTool, points: Array, tint: Color, uvs: Array = []) -> void:
	for i in [0,1,2,0,2,3]:
		surface.set_color(tint)
		if not uvs.is_empty(): surface.set_uv(uvs[i])
		surface.add_vertex(points[i])


func _slab(surface: SurfaceTool, polygon: PackedVector2Array, base: float, height: float, tint: Color) -> void:
	var center := Vector2.ZERO
	for point in polygon: center += point
	center /= polygon.size()
	for i in polygon.size():
		var j := (i + 1) % polygon.size()
		var inner_i := polygon[i].lerp(center,0.055)
		var inner_j := polygon[j].lerp(center,0.055)
		for point in [center,inner_i,inner_j]:
			surface.set_color(tint)
			surface.add_vertex(_floor(point,base+height))
		_quad(surface, [_floor(polygon[i],base),_floor(polygon[j],base),_floor(polygon[j],base+height-0.008),_floor(polygon[i],base+height-0.008)],tint.darkened(0.25))
		_quad(surface, [_floor(polygon[i],base+height-0.008),_floor(polygon[j],base+height-0.008),_floor(inner_j,base+height),_floor(inner_i,base+height)],tint.lightened(0.065))


func _ribbon(surface: SurfaceTool, a: Vector3, b: Vector3, width: float, tint: Color) -> void:
	var cross := (b-a).cross(Vector3.UP).normalized() * width
	_quad(surface,[a-cross,a+cross,b+cross,b-cross],tint)
