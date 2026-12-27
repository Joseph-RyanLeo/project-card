extends RefCounted

const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const NAMES := ["泣露", "寒涎", "魇泪", "枯脉", "漏刻", "瞑沥", "坠露枯息", "寒露坠息", "沉砂负坠"]
const LIFE := 2.0 # 一轮雾气吐息及两次主滴落，单位为战斗秒
const VOID := Color("1b2149") # 雾根及滴液的背光面
const HAZE := Color("455399") # 瞑雾翻卷时的灰蓝中间层
const ICY := Color("26cdda") # 渗出的青蓝液体
const PALE := Color("c8ffff") # 液面反射与断裂时的白尖

static var _tear := Ink.shape([
	0,-6, 0.2,-3, 3.5,-1, 3.5,1.8, 3.5,6, -3.5,6, -3.5,1.8,
	-3.5,-0.8, -1,-1.3, 0,-6], 7)
static var _wet := Ink.shape([-2.2,2, -2.5,0, -1,-1, -0.5,-1.5, -1.2,0, -0.8,2.5, -2.2,2], 6)

static func draw(c: CanvasItem, style: int, t: float, ctx: Dictionary) -> void:
	var pose: Transform2D = ctx.get("pose", Transform2D.IDENTITY)
	var origin: Vector2 = ctx.get("health", Vector2(44.5, 28.5))
	c.draw_set_transform_matrix(pose.translated_local(origin))
	var u := fposmod(t, LIFE) / LIFE
	match style:
		0: _dew(c, u)
		1: _whorl(c, u)
		2: _nightmare(c, u)
		3: _wilt(c, u)
		4: _sand(c, u)
		5: _seep(c, u)
	c.draw_set_transform_matrix(pose)


## 流体先在檐下堆积，液桥越拉越细；断开后留一小滴，主滴受重力拉长。
static func _drip(c: CanvasItem, start: Vector2, p: float, size: float, drift: float) -> void:
	var pool := smoothstep(0, 0.44, p)
	var stretch := smoothstep(0.29, 0.61, p)
	var fall := maxf(0.0, (p - 0.6) / 0.4)
	var travel := 2.3 * pool + 4.1 * stretch + 22 * fall * fall
	var bulb := start + Vector2(drift * (stretch * 0.25 + fall * 0.75), travel) * size
	var depth := size * smoothstep(0, 0.12, p) * (0.45 + 0.55 * pool) * (1 - smoothstep(0.84, 1.0, p))
	var neck := 1 - smoothstep(0.5, 0.64, p)
	if p < 0.64 and pool > 0.08:
		var line := Ink.cubic(start - Vector2(0, 1.6), start + Vector2(drift * 0.28, 1.4), bulb - Vector2(0, 2), bulb, 12)
		Ink.stroke(c, line, ICY, size * 4.1 * neck * pool, 0, 1, 0, -0.44, 0.3)
	var tail := Vector2(1 - stretch * 0.21, 0.74 + 0.49 * stretch + fall * 0.51)
	var tr := Transform2D(-drift * 0.035 * stretch, tail * depth, 0, bulb + Vector2(0, 1) * size)
	if depth > 0.055:
		c.draw_colored_polygon(tr.scaled_local(Vector2(1.33, 1.13)) * _tear, VOID)
		c.draw_colored_polygon(tr * _tear, ICY)
		c.draw_colored_polygon(tr * _wet, PALE)
	if fall > 0:
		var speck := start + Vector2(-drift * 0.27, 2.8 + 13 * fall * fall) * size
		c.draw_circle(speck, 1.55 * size * sin(PI * fall), ICY)
	Ink.stroke(c, Ink.cubic(start + Vector2(-4, -1), start, start + Vector2(0, 1.6), start + Vector2(4, -1), 9), ICY, 1.9 * size)


static var _cloud := Ink.shape([
	-18,3, -14,4, -17,-4, -10,-3, -10,-8, -5,-8, -3,-6,
	0,-12, 9,-10, 8,-4, 12,-6, 14,0, 18,-1,
	16,3, 10,3, 9,1, 9,6, 2,6, 0,4,
	-2,7, -9,5, -9,3, -13,6, -16,4, -18,3], 5)
static var _billow := Ink.shape([
	-14,1, -14,-3, -10,-3, -8,-1, -10,-5, -5,-7, -2,-4,
	0,-10, 8,-9, 7,-2, 11,-5, 12,1, 15,0,
	13,2, 9,-1, 6,1, 5,-1, 3,-2, 2,0, 3,-4, -3,-4, -3,1,
	-6,-2, -9,1, -9,2, -10,0, -12,0, -14,1], 6)

static func _dew(c: CanvasItem, u: float) -> void:
	var tide := sin(TAU * u)
	var mist := Transform2D(0.08 * tide - 0.04, Vector2(0.92 + 0.11 * tide, 0.87 - 0.16 * tide), 0, Vector2(-1 + 2 * tide, -9))
	c.draw_colored_polygon(mist * _cloud, VOID)
	c.draw_colored_polygon(mist * _billow, HAZE)
	Ink.stroke(c, mist * Ink.cubic(Vector2(-2, -4), Vector2(-1, -9), Vector2(8, -9), Vector2(5, -3), 14), ICY, 1.5)
	for side: int in [-1, 1]:
		var line := Ink.cubic(Vector2(side * 8, -9), Vector2(side * (15 + tide), -6), Vector2(side * 11, 7), Vector2(side * 3, 8), 16)
		Ink.stroke(c, line, VOID, 5.5, 0, 1, 0, -0.55)
		Ink.stroke(c, line, HAZE, 2.65, 0, 0.91, 0.72 * side)
		Ink.stroke(c, line, ICY, 1.9, 0.49 + 0.12 * tide, 1, 0.68 * side)
	_drip(c, Vector2(-1, 7), fposmod(u * 2, 1), 1.02, -1.3)
	_drip(c, Vector2(7, 4.5), fposmod(u + 0.49, 1), 0.61, 2.7)


## 逆风的雾尾从右向左折回，液体在下沿汇成一股甩落。
static func _whorl(c: CanvasItem, u: float) -> void:
	var phase := u * TAU - 0.54 * sin(TAU * u)
	for i: int in 3:
		var s := sin(phase + 2.1 * i)
		var y := -11 + i * 2.2
		var wave := Ink.cubic(Vector2(-23 + 4 * s, y + 7 * s), Vector2(-7, y - 13 - 6 * s), Vector2(-1, y + 13), Vector2(15, y - 5 + 3 * s), 22)
		Ink.stroke(c, wave, VOID, 6 - i, 0, 1, 0, 0.34)
		Ink.stroke(c, wave, HAZE, 3.8 - 0.46 * i, 0.03, 0.85, -0.69)
		Ink.stroke(c, wave, ICY, 1.6, 0.31 + s * 0.13, 0.84, -1.2)
	var bend := cos(phase)
	var under := Ink.cubic(Vector2(13, -12), Vector2(13 + 3 * bend, 14), Vector2(-5, 4), Vector2(-16, 13 - bend * 3), 22)
	Ink.stroke(c, under, VOID, 7, 0, 1, 0, 0.36)
	Ink.stroke(c, under, HAZE, 5, 0.06, 1, 0.5, 0.26)
	Ink.stroke(c, under, ICY, 3, 0.24, 0.94, -0.9, -0.21)
	Ink.stroke(c, under, PALE, 1.4, 0.42, 0.77, -1.3)
	_drip(c, under[15], fposmod(2 * u, 1.0), 0.89, -4)
	_drip(c, under[10], fposmod(2 * u + 0.43, 1.0), 0.53, -2)


static var _hood := Ink.shape([
	-15,5, -9,1, -16,-6, -10,-10, -11,-8, -9,-6, -8,-6,
	-10,-10, -1,-13, -3,-17, 2,-16, 1,-11, 5,-11,
	7,-11, 11,-13, 10,-15, 15,-10, 9,-5, 15,2,
	13,2, 12,0, 11,-1, 12,2, 12,6, 8,8,
	9,1, 5,4, 4,1, 2,3, 2,6, 1,7,
	1,5, -3,2, -4,2, -5,5, -9,3, -9,9,
	-12,6, -12,4, -11,1, -12,3, -14,5, -15,5], 6)
static var _socket := Ink.shape([-9,-5, -6,-5, -4,-2, -1,-2, -1,3, -10,1, -9,-5], 7)

static func _nightmare(c: CanvasItem, u: float) -> void:
	var gasp := pow(sin(PI * u), 6)
	var tr := Transform2D(0.12 * sin(TAU * u), Vector2(1.02 - 0.15 * gasp, 0.81 + 0.31 * gasp), 0, Vector2(0, -9 - 2 * gasp))
	c.draw_colored_polygon(tr * _hood, VOID)
	for i: int in [-1, 1]:
		var eye := tr.scaled_local(Vector2(i, 1))
		c.draw_colored_polygon(eye * _socket, ICY)
		Ink.glint(c, eye * Vector2(-5, -1.5), Vector2(1.3, 2.7) * (1 + gasp), 0, PALE)
		Ink.stroke(c, eye * Ink.cubic(Vector2(-12, -1), Vector2(-10, -9), Vector2(-5, -6), Vector2(-1, -11), 11), HAZE, 3.4)
		var tail := Ink.cubic(eye * Vector2(-10, 1), Vector2(-16 * i, 1), Vector2(-6 * i, 3), Vector2(-7 * i, 8 + gasp), 13)
		Ink.stroke(c, tail, VOID, 4.1)
		Ink.stroke(c, tail, ICY, 1.75, 0.15, 1)
		_drip(c, tail[-1], fposmod(u + 0.14 * i, 1), 0.84, -i * 2.2)
	Ink.stroke(c, tr * Ink.cubic(Vector2(1, -8), Vector2(6, -7), Vector2(11, -10), Vector2(10, -13), 11), HAZE, 2.6)


static var _leaf := Ink.shape([0,0, -1,-6, 5,-11, 12,-10, 11,-8, 7,-5, 6,-5,
	7,-5, 8,-5, 9,-6, 8,-3, 4,-1, 0,0], 6)
static var _leaf_half := Ink.shape([0,0, 4,-6, 8,-5, 12,-10, 8,-10, 0,-8, 0,0], 6)

static func _wilt(c: CanvasItem, u: float) -> void:
	for side: int in [-1, 1]:
		var wilt := pow(sin(PI * (u + side * 0.09)), 4)
		var branch := Ink.cubic(Vector2(0, 10), Vector2(17 * side, 4), Vector2(9 * side, -10), Vector2(2 * side, -9), 20)
		Ink.stroke(c, branch, VOID, 5)
		Ink.stroke(c, branch, ICY, 1.75, 0.06, 1, 1.1 * side)
		for i: int in 3:
			var stem := branch[6 + 6 * i]
			var fold := wilt * (1.1 - i * 0.2)
			var tr := Transform2D((1.1 - 0.76 * i + fold) * side, Vector2(side, 1) * (0.72 + 0.06 * i), 0, stem)
			c.draw_colored_polygon(tr.scaled_local(Vector2(1.17, 1.17)) * _leaf, VOID)
			c.draw_colored_polygon(tr * _leaf, HAZE)
			c.draw_colored_polygon(tr * _leaf_half, ICY)
		var p := fposmod(u + 0.23 * side, 1)
		var drift := Vector2(side * (12 - 6 * sin(TAU * p)), 7 + 23 * p * p)
		var falling := Transform2D(side * (1 + 2.7 * p), Vector2(0.68 * side, 0.48) * sin(PI * p), 0, drift)
		if p > 0.03 and p < 0.97:
			c.draw_colored_polygon(falling * _leaf, HAZE)
			c.draw_colored_polygon(falling * _leaf_half, PALE)


## 生命漏斗先沿两侧收拢，细沙下坠，在下端被风吹成散开的弧线。
static func _sand(c: CanvasItem, u: float) -> void:
	var tilt := sin(TAU * u) * 0.21
	for i: int in [-1, 1]:
		var edge := Ink.cubic(Vector2(15 * i, -9), Vector2(12 * i, 4), Vector2(8 * i, 7), Vector2(0, 11), 18)
		Ink.stroke(c, edge, VOID, 5.5)
		Ink.stroke(c, edge, HAZE, 3.2)
		Ink.stroke(c, edge, ICY, 1.8, 0.21, 0.99, 1.25 * i)
	var heap := Ink.arc(Vector2(0, 25), Vector2(10, 3.3), 0.16, 5.6, tilt)
	Ink.stroke(c, heap, VOID, 4.6)
	Ink.stroke(c, heap, ICY, 2.4, 0.08, 0.78, 0.3)
	Ink.stroke(c, heap, PALE, 1.5, 0.22, 0.4, 0.62)
	for i: int in 7:
		var p := fposmod(2 * u + i / 7.0, 1)
		var flow := Vector2(sin(i * 4.2 + p) * (1 + 4 * p * p), 8 + 17 * p * p)
		Ink.glint(c, flow, Vector2(1.9, 4.6) * sin(PI * p), -0.33 * flow.x, ICY if i % 3 else PALE)
	for i: int in 3:
		var p := fposmod(u + i / 3.0, 1)
		var spray := Ink.cubic(Vector2(1, 25), Vector2(-6, 21), Vector2(-14, 28), Vector2(-19, 16 + i * 3), 14)
		Ink.stroke(c, spray, HAZE if i == 0 else ICY, 2.5 * sin(PI * p), p * 0.72, p * 0.72 + 0.28)


## 瞑沥：雾从生命上肩翻出，内卷留洞；液体沿两侧贴行，在下沿断颈。
static func _seep(c: CanvasItem, u: float) -> void:
	var phase := TAU * u
	for fold: int in 2:
		var beat := phase + 1.86 * fold
		var breath := sin(beat)
		var mist := Ink.cubic(Vector2(-14 + fold * 6, -5), Vector2(-22 + 4 * breath, -17),
			Vector2(7 - 5 * breath, -22 + fold * 5), Vector2(9 - fold * 11, -8), 32)
		Ink.stroke(c, mist, VOID, 10.5 - fold * 2, 0, 1, 0, -0.7)
		Ink.stroke(c, mist, Color("687aaf"), 6.7 - fold, 0.04, 0.96, -1.7, -0.54)
		var cut := 0.39 + 0.1 * sin(beat - 0.6)
		Ink.stroke(c, mist, ICY, 1.4, 0.12, cut, -3.4)
		Ink.stroke(c, mist, Color("687aaf"), 2.5, cut + 0.12, 1, -4.1)
		var curl := Ink.cubic(mist[24], Vector2(15 - fold * 9, -6),
			Vector2(-4 + 2 * breath, -4), Vector2(0, -11 - breath * 2), 18)
		Ink.stroke(c, curl, Color("687aaf"), 3.4, 0, 1, 0, -0.65)
		Ink.stroke(c, curl, ICY, 1.15, 0.21, 0.85, -0.7)
	for bank: int in 2:
		var side := -1.0 if bank == 0 else 1.0
		var rim := Ink.cubic(Vector2(side * 10, -10), Vector2(side * 18, 0),
			Vector2(side * 13, 6), Vector2(side * (3 + bank * 3), 10), 26)
		Ink.stroke(c, rim, VOID, 4.8, 0, 1, 0, -0.48)
		Ink.stroke(c, rim, ICY, 2.7, 0.03, 1, -side * 0.4, -0.55)
		Ink.stroke(c, rim, PALE, 0.95, 0.17, 0.48, -side * 0.9)
		_seep_drop(c, rim[-1], fposmod(u + bank * 0.43, 1), 1 - bank * 0.27, side)


static var _seep_tear := Ink.shape([0,-1, -0.15,0.0, -1,0.1, -1,0.5,
	-1,1.2, 1,1.2, 1,0.5, 1,0.1, 0.1,-0.1, 0,-1], 10)


static func _seep_drop(c: CanvasItem, root: Vector2, p: float, size: float, side: float) -> void:
	var swell := smoothstep(0, 0.33, p)
	var pull := smoothstep(0.25, 0.62, p)
	var fall := smoothstep(0.58, 1, p)
	var bulb := root + Vector2(side * fall * 2, 2 + 4 * pull + 22 * fall * fall) * size
	var wide := size * (0.4 + 2.0 * swell) * (1 - smoothstep(0.88, 1, p))
	var tall := size * (2.1 + 2.6 * pull + 2 * fall)
	# 颈部从中间掐断，余滴继续下落，根部保留一小颗晚退的液珠。
	if p < 0.64:
		var neck := Ink.cubic(root - Vector2(0, 2), root + Vector2(side * 2, 3), bulb - Vector2(0, 4), bulb, 18)
		Ink.stroke(c, neck, ICY, size * 3.5 * swell * (1 - smoothstep(0.44, 0.64, p)), 0, 1, 0, -0.5, 0.3)
	if wide > 0.05:
		var tr := Transform2D(-side * 0.04 * fall, Vector2(wide, tall), 0, bulb)
		c.draw_colored_polygon(tr.scaled_local(Vector2(1.2, 1.06)) * _seep_tear, VOID)
		c.draw_colored_polygon(tr * _seep_tear, ICY)
		var shine := Ink.cubic(bulb + Vector2(-wide * 0.4, -tall * 0.13), bulb + Vector2(-wide * 0.6, tall * 0.2), bulb + Vector2(-wide * 0.6, tall * 0.5), bulb + Vector2(-wide * 0.1, tall * 0.65), 10)
		Ink.stroke(c, shine, PALE, 0.8 * size, 0, 1)
	c.draw_circle(root + Vector2(0, 1), size * (0.7 + 0.6 * swell), ICY)
