extends Node3D

## 托盘里的浅浮雕。以设计像素画剖面，直接接收原有托盘上树木和牌堆的投影。
const PAINT := preload("res://shaders/woodland_inlay.gdshader")
const BED := Rect2(31, 41, 840, 264) # 木托盘 30–872、40–307 的凿槽内沿，留出倒角
const TURF := 5.2 # 草皮顶面离槽底的厘米数，原有槽深 11 厘米
const WATER := 1.6 # 树脂河床离槽底的厘米数
# 每隔 70 个设计像素记录水道中心和半宽。溪流绕过牌堆，从木框下穿出。
const COURSE := [
	Vector2(138, 16), Vector2(164, 22), Vector2(193, 15), Vector2(183, 14),
	Vector2(246, 24), Vector2(275, 12), Vector2(278, 9), Vector2(280, 12),
	Vector2(244, 20), Vector2(167, 30), Vector2(133, 14), Vector2(100, 20), Vector2(75, 14),
]
static var _relief: ArrayMesh
var paint := ShaderMaterial.new()
var _shoals := MeshInstance3D.new()


# 按剖面共用相邻顶点。保留水岸接缝处独立的材质和法线。
class Relief extends SurfaceTool:
	var count := 0

	func push_point(point: Vector3, tint: Color, normal: Vector3, uv: Vector2) -> int:
		set_normal(normal)
		set_uv(uv)
		set_color(tint)
		add_vertex(point)
		count += 1
		return count - 1


	func strip(a: int, b: int, c: int, d: int) -> void:
		for index: int in [a, b, c, a, c, d]:
			add_index(index)


func build(tray) -> void:
	# 与桌面使用同一台相机反投影；木框、卡牌和摆件不随草皮整体抬高。
	global_position = tray._at_height(Vector2.ZERO, 0.0)
	var down: Vector3 = tray._at_height(Vector2(0, 100), 0.0) - global_position
	scale = Vector3(1.0, 1.0, down.z) / 100.0
	if not _relief:
		_relief = _make_relief()
	var model := MeshInstance3D.new()
	model.mesh = _relief
	model.layers = tray._layer
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	paint.shader = PAINT
	tray.setup_floor_light(paint)
	model.material_override = paint
	add_child(model)
	_shoals.layers = model.layers
	_shoals.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shoals.material_override = paint
	add_child(_shoals)


func fit_banks(casters: Array[MeshInstance3D], props: Array) -> void:
	# 编辑器可以把任意摆件放在水道上。只在摆放变化时补低于草皮的石台，靠岸一侧自然埋入草地。
	var surface := Relief.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in casters.size():
		var caster := casters[i]
		# 拱门的原点在两座石墩之间，门下留给溪流通过。
		if not caster.visible or props[i].asset == "06_gateway": continue
		var foot := to_local(caster.global_position)
		var p := Vector2(foot.x, foot.z)
		if foot.y > TURF or not BED.has_point(p): continue
		var stream := _stream(p.x)
		var box := (caster.transform * caster.get_aabb()).size
		var radius := clampf(maxf(box.x, box.z) * 34.0, 12.0, 31.0) # 底座半径，单位为设计像素
		var distance := absf(p.y - stream.x)
		if distance > stream.y + 0.44 * radius: continue
		radius = minf(radius, stream.y * 0.86 + distance) # 溪心石台两边留水，防止截断水道
		var span := Vector2(radius, radius * 0.78)
		_pebble(surface, p, span, WATER - 0.2, 2.4, Color("645361"))
		_pebble(surface, p, span * 0.87, WATER + 1.5, 1.9, Color("56774e"))
	_shoals.mesh = surface.commit() if surface.count > 0 else null


static func _stream(x: float) -> Vector2:
	var u := (x - BED.position.x) * (COURSE.size() - 1) / BED.size.x
	var i := clampi(floori(u), 0, COURSE.size() - 2)
	var p: Vector2 = COURSE[i].cubic_interpolate(COURSE[i + 1], COURSE[maxi(0, i - 1)],
			COURSE[mini(COURSE.size() - 1, i + 2)], u - i)
	return p + Vector2(sin(x * 0.085) * 1.7, cos(x * 0.17) + sin(x * 0.081) * 1.6)


static func _bank(surface: Relief, side: float) -> void:
	var previous := PackedInt32Array()
	for i in 121:
		var x := BED.position.x + BED.size.x * i / 120.0
		var river := _stream(x)
		var edge := river.x + side * river.y
		var rim := BED.position.y if side < 0.0 else BED.end.y
		var margin := maxf(0.0, 7.0 - minf(x - BED.position.x, BED.end.x - x))
		rim -= side * margin
		var lip := 5.3 + 1.8 * sin(x * 0.11 + side)
		var grass := Color("345c4f").lerp(Color("547948"), 0.51 + 0.27 * sin(0.044 * x + side) + 0.2 * cos(0.081 * x))
		var row := PackedInt32Array()
		# 溪心水色更深。水边一圈岩层、浅土、苔绒分别做出斜面和高光。
		var slope := (_stream(x + 2.0) - _stream(x - 2.0)) * 0.25
		var shore := Vector3(side * slope.x + slope.y, 0.51, -side).normalized()
		for t: float in [0.0, 0.7, 1.0]:
			var water := Color("224d60").lerp(Color("46867f"), t * t)
			row.append(surface.push_point(Vector3(x, WATER, river.x + side * river.y * t), water, Vector3.UP, Vector2(t, 1.0)))
		row.append(surface.push_point(Vector3(x, WATER, edge), Color("392f38"), shore, Vector2.ZERO))
		row.append(surface.push_point(Vector3(x, 3.1, edge + side * 1.7), Color("775941"), shore, Vector2.ZERO))
		row.append(surface.push_point(Vector3(x, 3.5, edge + side * (lip - 1.4)), Color("89714e"), Vector3.UP, Vector2.ZERO))
		row.append(surface.push_point(Vector3(x, 3.6, edge + side * (lip - 1.3)), Color("314333"), shore, Vector2.ZERO))
		# 草坪顶面的 UV.x 为 1，向岸边衰减到 0，避免土层和水面跟着起伏。
		row.append(surface.push_point(Vector3(x, TURF, edge + side * lip), Color("71914f"), Vector3.UP, Vector2.RIGHT))
		for t: float in [0.04, 0.4, 0.86, 1.0]:
			var y := lerpf(edge + side * lip, rim, t)
			var tint := grass.lerp(Color("264e46"), 0.27 + 0.19 * sin(y * 0.054 + 0.02 * x) + 0.38 * t * t)
			row.append(surface.push_point(Vector3(x, TURF, y), tint, Vector3.UP, Vector2.RIGHT))
		if i > 0:
			for j in range(1, row.size()):
				if j == 3: continue # 水面与岸边交界处使用不同的法线与 UV
				if side > 0.0:
					surface.strip(previous[j - 1], row[j - 1], row[j], previous[j])
				else:
					surface.strip(previous[j], row[j], row[j - 1], previous[j - 1])
		previous = row


# 小块圆角树脂。共用两道环，压扁做苔斑，抬高做踏石。
static func _pebble(surface: Relief, p: Vector2, radius: Vector2, bottom: float, height: float, tint: Color) -> void:
	var center := surface.push_point(Vector3(p.x, bottom + height, p.y), tint, Vector3.UP, Vector2(0, -1))
	for i in 7:
		var v := Vector2.from_angle(i * TAU / 7.0 + p.y)
		var delta := v * radius * (1.0 + 0.1 * sin(i * 2.3 + p.x))
		var n := Vector3(v.x, 0.65, v.y).normalized()
		surface.push_point(Vector3(p.x + delta.x, bottom - 0.1, p.y + delta.y), tint.darkened(0.37), n, Vector2(0, -1))
		surface.push_point(Vector3(p.x + delta.x * 0.69, bottom + height, p.y + delta.y * 0.69),
				tint, n.lerp(Vector3.UP, 0.74).normalized(), Vector2(0, -1))
	for i in 7:
		var at := center + i * 2 + 1
		var next := center + ((i + 1) % 7) * 2 + 1
		surface.strip(at, next, next + 1, at + 1)
		surface.add_index(center)
		surface.add_index(at + 1)
		surface.add_index(next + 1)


# 从同一根茎扇出三到五片尖叶，中脊两侧形成明暗面。
static func _tuft(surface: Relief, p: Vector2, rng: RandomNumberGenerator, length_scale := 1.0) -> void:
	var base := Vector3(p.x, TURF - 0.5, p.y)
	# UV.y = -2 标识草簇，UV.x 按根、中脊、叶尖递增，石块和花苔留在 -1。
	var stem := surface.push_point(base, Color("244838"), Vector3.UP, Vector2(0, -2))
	var uv := Vector2(0.35 * length_scale, -2)
	var offset := rng.randf() * TAU
	for i in rng.randi_range(3, 5):
		var a := offset + i * 2.4
		var tip := Vector3(cos(a), 0.75, sin(a)) * rng.randf_range(3.7, 7.0) * length_scale
		var axis := Vector3(-sin(a), 0.0, cos(a))
		var middle := base + tip * 0.53
		var c := Color("4d8357").lerp(Color("9caf51"), rng.randf())
		var left := surface.push_point(middle - axis * 1.4, c, (Vector3.UP - axis * 0.7).normalized(), uv)
		var peak := surface.push_point(middle + Vector3.UP * 1.3, c, Vector3.UP, uv)
		var right := surface.push_point(middle + axis * 1.4, c.darkened(0.15), (Vector3.UP + axis * 0.7).normalized(), uv)
		var end := surface.push_point(base + tip, c.lightened(0.16), Vector3.UP, Vector2(length_scale, -2))
		surface.strip(stem, left, peak, right)
		surface.strip(end, right, peak, left)


static func _make_relief() -> ArrayMesh:
	var surface := Relief.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_bank(surface, -1.0)
	_bank(surface, 1.0)
	# 固定布局与小饰件的尺寸，避免切页和重开时消耗游戏随机数。
	var rng := RandomNumberGenerator.new()
	rng.seed = 7281
	for x: float in [214.0, 572.0, 713.0]:
		var river := _stream(x)
		var count := ceili(river.y / 5.5)
		for i in count:
			var p := Vector2(x + rng.randf_range(-5, 5), river.x + river.y * (2.0 * (i + 0.5) / count - 1.0))
			var stone := Color("5d5266").lerp(Color("8d8387"), rng.randf())
			_pebble(surface, p, Vector2(rng.randf_range(6, 9), 4.3), WATER, rng.randf_range(2.4, 4.4), stone)
	for i in 114:
		var spot := Vector2(rng.randf_range(52, 850), rng.randf_range(58, 289))
		if Rect2(349, 75, 201, 189).has_point(spot): continue
		var river := _stream(spot.x)
		if absf(spot.y - river.x) < river.y + 20.0: continue
		var moss := Color("315849").lerp(Color("70894b"), rng.randf())
		for j in 3:
			var p := spot + Vector2(rng.randf_range(-10, 10), rng.randf_range(-5, 5))
			var r := rng.randf_range(3.6, 8.7)
			_pebble(surface, p, Vector2(r, r * 0.67), TURF, rng.randf_range(1.1, 2.5), moss)
		if i % 5 == 0:
			for j in 5:
				var p := spot + Vector2.from_angle(TAU * j / 5) * 2.5
				_pebble(surface, p, Vector2(1.8, 1.8), TURF + 1.2, 1.7, Color("ecddaf"))
			_pebble(surface, spot, Vector2(1.9, 1.9), TURF + 1.4, 2.3, Color("ffb33a"))
	# 沿岸用不连续的石粒和叶簇打断水边，避开牌堆和木框。
	for i in 62:
		var x := rng.randf_range(47.0, 855.0)
		var river := _stream(x)
		var side := -1.0 if i % 2 else 1.0
		var p := Vector2(x, river.x + (river.y + 4.0) * side)
		if p.y > 293.0 or p.y < 49.0: continue
		if i % 3:
			var stone := Color("5c525f").lerp(Color("948977"), rng.randf())
			var width := rng.randf_range(3.0, 6.5)
			_pebble(surface, p, Vector2(width, width * 0.69), WATER, rng.randf_range(4.0, 6.7), stone)
		var tuft := p + Vector2(0, side * rng.randf_range(3.5, 6.5))
		_tuft(surface, tuft, rng)
	# 草坪上间隔点缀较短的叶簇，使用同一批网格，保持原先的岸边与花苔位置。
	for i in 185:
		var spot := Vector2(rng.randf_range(43, 859), rng.randf_range(52, 294))
		if Rect2(349, 75, 201, 189).has_point(spot): continue
		var river := _stream(spot.x)
		if absf(spot.y - river.x) > river.y + 14.0:
			_tuft(surface, spot, rng, rng.randf_range(0.58, 0.85))
	return surface.commit()
