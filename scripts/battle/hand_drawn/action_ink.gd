extends RefCounted

## 基础行动共用的路径取样和笔法。所有位置均为逻辑像素，局部 +X 顺着弹道。
const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const STEPS := 64 # 弧长等分数，保证短尾与长弹道都能取到平滑切向

static func track(points: PackedVector2Array) -> PackedVector2Array:
	var total := 0.0
	for i: int in range(1, points.size()):
		total += points[i].distance_to(points[i-1])
	if total < .5:
		# 同卡且原路径没有长度时，绕卡肩上挑、折回卡心。端点仍是实际落点。
		return Ink.cubic(points[0], points[0]+Vector2(-65,-42),
				points[-1]+Vector2(61,-87), points[-1], STEPS)
	var result := PackedVector2Array()
	result.resize(STEPS+1)
	var j := 1
	var passed := 0.0
	var length := points[0].distance_to(points[1])
	for i: int in STEPS+1:
		var d := total * i / STEPS
		while j+1 < points.size() and passed + length <= d:
			passed += length
			j += 1
			length = points[j-1].distance_to(points[j])
		result[i] = points[j-1].lerp(points[j], clampf((d-passed) / maxf(length,.0001),0,1))
	result[-1] = points[-1]
	return result


static func at(path: PackedVector2Array, p: float) -> Vector2:
	var q := clampf(p,0,1) * STEPS
	var i := mini(floori(q), STEPS-1)
	return path[i].lerp(path[i+1], q-i)


static func frame(path: PackedVector2Array, p: float) -> Transform2D:
	return Transform2D((at(path,p+.023) - at(path,p-.023)).angle(), at(path,p))


static func wave(path: PackedVector2Array, p: float, span: float, amplitude: float,
		frequency: float, phase: float) -> PackedVector2Array:
	var ribbon := PackedVector2Array()
	for i: int in 33:
		var v := i / 32.0
		var pos := frame(path, p - minf(p,span) * (1-v))
		ribbon.append(pos.origin + pos.y * (amplitude * sin(phase + frequency*v) * (1-v*v)))
	return ribbon


static func ease(t: float) -> float:
	return 1.0 - pow(1.0 - clampf(t,0,1), 3.0)


# 只对原始画稿剖分一次。莲瓣翻到侧面时极薄，屏幕坐标剖分会因浮点误差丢失窄面。
static var _indices := {}

static func stamp(c: CanvasItem, points: PackedVector2Array, tint: Color, pos: Vector2,
		angle := 0.0, size := Vector2.ONE) -> void:
	if absf(size.x*size.y) < .0001: return
	if not _indices.has(points):
		_indices[points] = Geometry2D.triangulate_polygon(points)
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), _indices[points],
			Transform2D(angle,size,0,pos)*points,PackedColorArray([tint]),PackedVector2Array())


# 包着暗脊的碎片，一端切出缺口，翻面时只露亮边。
static var _flake := Ink.shape([-1,0, -.58,-.12,-.11,-.37,.24,-.59, .18,-.45,.1,-.34,.04,-.21,
		.34,-.22,.73,-.13,1,-.03, .42,.14,.14,.48,-.31,.46, -.49,.31,-.67,.16,-1,0], 5)

static func chip(c: CanvasItem, at_point: Vector2, angle: float, size: Vector2, base: Color, light: Color) -> void:
	if minf(size.x,size.y) < .22: return
	stamp(c,_flake,base,at_point,angle,size)
	stamp(c,_flake,light,at_point+Vector2.from_angle(angle)*size.x*.18,angle-.035,size*Vector2(.8,.43))


# 长羽和缺刻分枝，羽轴从根部沿局部 +X 伸展。
static var _plume := Ink.shape([0,0, 8,-2,13,-14,35,-9, 28,-8,26,-7,23,-5,
		34,-10,42,-5,54,-11, 47,-4,40,1,32,3, 33,2,34,0,35,-2,
		30,3,23,6,14,6, 17,4,19,3,19,1, 13,6,8,5,0,0], 6)
static var _vane := Ink.shape([0,0, 18,-6,25,0,54,-11, 46,-5,42,-2,36,0,
		37,-2,38,-3,38,-4, 30,-1,22,4,16,4, 18,2,19,1,20,0, 11,4,6,3,0,0], 5)
static var _shaft := Ink.shape([-3,1, 15,-7,31,-2,48,-9, 32,-1,17,-4,-3,1], 10)

static func feather(c: CanvasItem, pos: Vector2, angle: float, size: Vector2, colors: Array) -> void:
	if absf(size.x * size.y) < .001: return
	stamp(c,_plume,colors[0],pos,angle,size)
	stamp(c,_plume,colors[1],pos,angle,size*Vector2(.96,.82))
	stamp(c,_vane,colors[2],pos,angle,size)
	stamp(c,_shaft,colors[3],pos,angle,size)

