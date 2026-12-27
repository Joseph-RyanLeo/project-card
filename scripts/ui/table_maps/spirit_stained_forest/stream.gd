extends RefCounted

## 与 woodland_inlay 一样，网格按设计像素建模，挂到桌面时一次性换算为米。
const Inlay = preload("res://scripts/ui/woodland_inlay.gd")
const WATER := 8.0 # 水位高于 Oak 八厘米，上方仍有空间容纳岸石和压平的芦苇
const STEPS := 64 # 等弧长漂流采样段数，与漂叶顶点着色器一致
# 上岸、下岸成对控制，瀑口向下、潭水转西、出水口再折向左下。四角不能用等宽偏移，否则急弯处会自交。
const BANK_A := [
	Vector2(1149, -14), Vector2(1156, 45), Vector2(1187, 106), Vector2(1193, 165),
	Vector2(1173, 216), Vector2(1136, 243), Vector2(1052, 262), Vector2(913, 265),
	Vector2(698, 242), Vector2(498, 236), Vector2(303, 251), Vector2(188, 265),
	Vector2(92, 286), Vector2(32, 304), Vector2(-45, 348),
]
const BANK_B := [
	Vector2(1243, -14), Vector2(1253, 35), Vector2(1289, 84), Vector2(1332, 170),
	Vector2(1355, 274), Vector2(1320, 377), Vector2(1231, 437), Vector2(1006, 468),
	Vector2(740, 455), Vector2(482, 417), Vector2(324, 428), Vector2(223, 453),
	Vector2(131, 500), Vector2(61, 566), Vector2(-45, 706),
]
var route := PackedVector4Array()
var length := 0.0
var current := Inlay.Relief.new()
var banks := Inlay.Relief.new()
var reeds := Inlay.Relief.new()
var drift := Inlay.Relief.new()
var spray := Inlay.Relief.new()
var _rng := RandomNumberGenerator.new()
var _last_lip: Array[int] = [0, 0]


static func _curve(path: Array, u: float) -> Vector2:
	var i := clampi(floori(u), 0, path.size() - 2)
	return path[i].cubic_interpolate(path[i + 1], path[maxi(i - 1, 0)], path[mini(i + 2, path.size() - 1)], u - i)


func build() -> void:
	_rng.seed = 6122606
	for surface in [current, banks, reeds, drift, spray]:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := PackedVector4Array()
	var distances := PackedFloat32Array()
	var previous := Vector2.ZERO
	# 曲线两岸共用水面断面，距离累计沿溪心，漂物与水纹在转弯处继续向下游。
	for i in range((BANK_A.size() - 1) * 12 + 1):
		var u := i / 12.0
		var a := _curve(BANK_A, u)
		var b := _curve(BANK_B, u)
		var center := a.lerp(b, 0.5)
		if i > 0: length += previous.distance_to(center)
		previous = center
		var across := a.direction_to(b)
		a += across * (2.8 * sin(length * 0.069) + 1.6 * sin(length * 0.18))
		b += across * (3.7 * sin(length * 0.052) + 2.6 * sin(length * 0.13))
		rows.append(Vector4(a.x, a.y, b.x, b.y))
		distances.append(length)
		_cross_section(a, b, length)
		_shore(a, -across, length, 0)
		_shore(b, across, length, 1)
	# 去掉瀑顶，漂浮物从白沫下出现；固定步长让每片叶子只需两次索引。
	const LANDING := 62.0 # 落水点到瀑顶的距离
	length -= LANDING
	for i in STEPS + 1:
		var d := LANDING + length * i / STEPS
		var j := clampi(distances.bsearch(d), 1, distances.size() - 1)
		route.append(rows[j - 1].lerp(rows[j], inverse_lerp(distances[j - 1], distances[j], d)))
	_rocks()
	_floaters()


func _cross_section(a: Vector2, b: Vector2, d: float) -> void:
	# 瀑布凸出的唇沿、垂面与收进潭底的趾部。每束水稍有错落，在顶边露出流瀑的亮脊。
	const COLUMNS := 16 # 瀑布折面沿横向细分
	var start := current.count
	for j in COLUMNS + 1:
		var t := float(j) / COLUMNS
		var p := a.lerp(b, t)
		var crest := 10.0 + 2.4 * sin(t * 19.0) + sin(t * 41.0)
		var fall := smoothstep(crest, 56.0 + 4.0 * sin(t * 24.0), d)
		var height := WATER + (1.0 - fall) * (67.0 + 3.0 * sin(t * 39.0))
		var normal := Vector3(0.0, 1.0, 1.4 * sin(fall * PI)).normalized()
		var tone := Color("278598").lerp(Color("8fd4ae"), pow(absf(t * 2.0 - 1.0), 2.5))
		current.push_point(Vector3(p.x, height, p.y), tone, normal, Vector2(t, d))
	if start != 0:
		for j in COLUMNS:
			var n := start + j
			current.strip(n - COLUMNS - 1, n - COLUMNS, n + 1, n)
	for side in 2:
		var edge := a if side == 0 else b
		var dir := b.direction_to(a) if side == 0 else a.direction_to(b)
		var lip := 8.0 + 1.8 * sin(d * 0.16 + side)
		var row := banks.count
		for point: Vector2 in [Vector2(-0.8, WATER - 0.3), Vector2(1.5, 11), Vector2(3.5, 12), Vector2(lip, 13), Vector2(lip + 9, 4.8)]:
			var p := edge + dir * point.x
			var tone: Color = [Color("273d48"), Color("775949"), Color("c2a265"), Color("8ca748"), Color("3a7151")][banks.count - row]
			banks.push_point(Vector3(p.x, point.y, p.y), tone, Vector3.UP, Vector2.ZERO)
		if d > 0:
			for k in 4:
				var n := row + k
				var last := _last_lip[side] + k
				if side == 0: banks.strip(last, n, n + 1, last + 1)
				else: banks.strip(last, last + 1, n + 1, n)
		_last_lip[side] = row


func _shore(edge: Vector2, out: Vector2, d: float, side: int) -> void:
	if d < 53.0 or edge.x > 1300 or edge.x < -15: return
	var fringe := 55.0 + 13.0 * sin(d * 0.058) + 12.0 * cos(d * 0.017)
	if edge.x > 180 and edge.x < 1100:
		# 棋盘下方用单面尖叶接续两岸；根部到抽屉的距离大于全行程，只有风影响这部分。
		const UNDER_BOARD := Vector2(0.0, 2.0)
		for j in 5:
			var phase := d * 0.19 + j * 2.4
			var p := edge + out * (10.0 + j * 0.22 * fringe) + out.orthogonal() * (sin(phase) * 7.0)
			p.x = clampf(p.x, 193.0, 1087.0)
			var h := 32.0 + 9.0 * cos(phase)
			var green := Color("578547").lerp(Color("aebc58"), 0.5 + 0.5 * sin(phase * 1.33))
			for k in 5:
				var fan := (k - 2) * 10.0 + sin(phase) * 4.0
				var v := Vector3(p.x, 7, p.y)
				var point := v + Vector3(fan, h, -22.0 + 8.0 * sin(phase + k))
				var n := reeds.push_point(v - Vector3.RIGHT * 3.6, Color("30583c"), Vector3.UP, UNDER_BOARD)
				reeds.push_point(point, green, Vector3.UP, UNDER_BOARD)
				reeds.push_point(v + Vector3.RIGHT * 3.6, green.darkened(0.35), Vector3.UP, UNDER_BOARD)
				for index in [n, n + 1, n + 2]: reeds.add_index(index)
			if j % 2 == 1:
				_blade(p, 7.0, Vector2(8.0 * cos(phase), -34), h + 17.0, green, UNDER_BOARD, true)
		return
	var scatter := edge + out * _rng.randf_range(-3, 6)
	var stone := Color("605668").lerp(Color("b6b6a1"), _rng.randf())
	var size := _rng.randf_range(3.0, 10.5)
	Inlay._pebble(banks, scatter, Vector2(size, size * 0.76), WATER - 0.3, size * 0.82, stone)
	if size > 6:
		Inlay._pebble(banks, scatter + out * 2.0, Vector2(size * 0.84, size * 0.56), WATER + size * 0.62, 2.6, Color("799542"))
	var tangent := out.orthogonal()
	for j in 6:
		var depth := (j + _rng.randf()) / 6.0
		var p := edge + out * (7.0 + depth * fringe) + tangent * _rng.randf_range(-8, 8)
		if p.x < 2 or p.x > 1278 or (p.x > 179 and p.x < 1101): continue
		if p.y < (211 if p.x < 640 else 67) or p.y > (689 if p.x < 640 else 552): continue
		var softness := sin(depth * PI)
		var h := _rng.randf_range(28, 51) * (0.77 + 0.60 * softness)
		var zone := side + (2 if p.x > 640 else 0)
		var reach := clampf((minf(p.x, 1280.0 - p.x) - 6.0) / 183.0, 0.0, 1.0)
		var tag := Vector2(float(zone), 1.0 - reach)
		var green := Color("3a8560").lerp(Color("b4be4d"), _rng.randf())
		var base := 10.0 if depth < 0.2 else 5.0
		for k in 5:
			var fan := (k - 2) * _rng.randf_range(6.0, 12.0)
			var tip := Vector2(fan, -_rng.randf_range(8, 30) * (1.0 - 0.024 * absf(fan)))
			_blade(p, base, tip, h * _rng.randf_range(0.47, 0.85), green, tag, false)
		if _rng.randf() < 0.48 + softness * 0.31:
			var lean := Vector2(_rng.randf_range(-8, 15), -_rng.randf_range(19, 38))
			_blade(p, base, lean, h, green, tag, true)


func _blade(p: Vector2, base: float, tip: Vector2, height: float, green: Color, tag: Vector2, plume: bool) -> void:
	var across := Vector3(-tip.y, 0, tip.x).normalized()
	var head := Color("db9245").lerp(Color("fff2bc"), _rng.randf())
	var first := reeds.count
	for f: float in ([0.0, 0.38, 0.72, 0.81, 0.92, 1.0] if plume else [0.0, 0.44, 0.76, 1.0]):
		var step := (reeds.count - first) / 2
		var spread := f * f * 0.53 + f * 0.47
		var pos := Vector3(p.x + tip.x * spread, base + height * f, p.y + tip.y * spread)
		var width: float = [0.64, 0.72, 0.74, 2.35, 1.83, 0.12][step] if plume else [0.8, 2.0, 1.55, 0.04][step]
		var tint := Color("235141").lerp(green, f).lightened(f * f * 0.21)
		if plume and f >= 0.72: tint = head.darkened((1.0 - f) * 1.45)
		var n := reeds.push_point(pos - across * width, tint, Vector3.UP, tag)
		reeds.push_point(pos + across * width, tint.darkened(0.18), (Vector3.UP + across * 0.46).normalized(), tag)
		if n > first: reeds.strip(n - 2, n, n + 1, n - 1)


func _rocks() -> void:
	# 瀑顶两块高岩夹住出水口，下方碎石与潭边浅滩都低于抽屉底。
	for spec in [
		[1114, 20, 31, 22, 57], [1137, 17, 21, 18, 68], [1152, 27, 12, 13, 46],
		[1269, 15, 28, 22, 62], [1256, 29, 13, 14, 42], [1278, 37, 15, 13, 29],
		[1166, 51, 19, 14, 14], [1174, 60, 12, 9, 10], [1258, 74, 9, 9, 11],
		[119, 297, 16, 11, 11], [96, 311, 8, 7, 10], [28, 573, 16, 11, 9],
		[40, 564, 8, 6, 7], [1130, 438, 18, 12, 10], [1118, 425, 7, 6, 8],
	]:
		var p := Vector2(spec[0], spec[1])
		var r := Vector2(spec[2], spec[3])
		var h: float = spec[4]
		Inlay._pebble(banks, p, r, 6.0, h, Color("74677b"))
		Inlay._pebble(banks, p + Vector2(-1, 0), r * 0.78, 5.0 + h, 2.2, Color("90a747"))


func _floaters() -> void:
	# 一批带中脊的叶与弯曲花瓣。每个顶点都记录同一枚漂物的行程相位和所在流线。
	for i in 94:
		var phase := (i + _rng.randf_range(0.0, 0.72)) / 94.0
		var lane := _rng.randf_range(0.13, 0.87)
		var is_leaf := i % 3 == 0
		var palette := [Color("edaa35"), Color("b4c948"), Color("f17e35")] if is_leaf else [Color("ffadbd"), Color("fff1ce"), Color("ff7096")]
		var tint: Color = palette[_rng.randi_range(0, 2)]
		var size := _rng.randf_range(4.9, 8.3) if is_leaf else _rng.randf_range(2.7, 5.2)
		var tag := Vector2(phase, lane)
		var pitch := _rng.randf_range(-PI, PI)
		var shape := [Vector2(-1, 0), Vector2(-0.4, -0.54), Vector2(0.32, -0.46), Vector2(1, 0), Vector2(0.16, 0.49), Vector2(-0.51, 0.46)]
		if not is_leaf: shape = [Vector2(-1, 0), Vector2(0.3, -0.68), Vector2(1, -0.43), Vector2(0.7, 0), Vector2(1, 0.5), Vector2(0, 0.7)]
		var n := drift.push_point(Vector3(0, 2.65, 0), tint.lightened(0.33), Vector3.UP, tag)
		for k in 6:
			var v: Vector2 = shape[k].rotated(pitch) * size
			drift.push_point(Vector3(v.x, 1.0 + 0.5 * absf(v.x) / size, v.y), tint.darkened(0.26 if k < 3 else 0.0), Vector3.UP, tag)
			drift.add_index(n)
			drift.add_index(n + k + 1)
			drift.add_index(n + (k + 1) % 6 + 1)

	# 错开落点和寿命的水珠与小团白浪，交给同一时钟在瀑底抛起、外散、回落。
	for i in 70:
		var p := Vector2(_rng.randf_range(1167, 1251), _rng.randf_range(35, 45))
		var radius := _rng.randf_range(1.8, 5.5) if i < 28 else _rng.randf_range(0.7, 1.9)
		var tag := Vector2(_rng.randf(), _rng.randf())
		var n := spray.push_point(Vector3(p.x, WATER + radius + 2, p.y), Color("faffec"), Vector3.UP, tag)
		for k in 6:
			var v := Vector2.from_angle(k * TAU / 6.0) * radius
			spray.push_point(Vector3(p.x + v.x, WATER + 1, p.y + v.y), Color("9be4e6"), Vector3.UP, tag)
			spray.add_index(n)
			spray.add_index(n + k + 1)
			spray.add_index(n + (k + 1) % 6 + 1)
