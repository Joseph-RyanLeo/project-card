extends RefCounted

const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const NAMES := ["潮门", "离焰", "碎镜", "星隙", "渡蛾", "薄界", "断界流隙", "裂境流光", "离界门楔"]
const LIFE := 2.4 # 放逐期间轮回一周的战斗秒数，入场只播放一次
const DEEP := Color("2861a5") # 潮门、火舌和冰晶的背光面
const REEF := Color("29b9de") # 层叠的主体
const FROST := Color("8ef7fe") # 淡青色面光
const WHITE := Color("f2ffff") # 冰刃与星屑
const VOID := Color("282755") # 裂隙与夜蛾使用的深紫蓝，取代潮蓝背光

static func draw(c: CanvasItem, style: int, t: float, ctx: Dictionary) -> void:
	if ctx.get("back", false): return
	var enter := smoothstep(0, 0.56, t)
	if enter < 0.001: return
	var u := fposmod(t, LIFE) / LIFE
	match style:
		0: _tide(c, u, enter)
		1: _pyre(c, u, enter)
		2: _mirror(c, u, enter)
		3: _rift(c, u, enter)
		4: _moths(c, u, enter)
		5: _veil(c, u, enter)
	if t < 0.64 and style < 3:
		# 淡青底染由接入层承担，首次扫过的折光与底染前沿衔接。
		var p := smoothstep(0.03, 0.64, t)
		var y := 88 - 180 * p
		var sweep := Ink.cubic(Vector2(-49, y + 17), Vector2(-14, y + 12), Vector2(22, y - 25), Vector2(49, y - 14))
		Ink.stroke(c, sweep, FROST, sin(PI * p) * 9, 0, 1, 0, -0.38)
		Ink.stroke(c, sweep, WHITE, sin(PI * p) * 2.9, 0.08, 0.74, -3.8, 0.53)


# 翻上卡角的水口有两道反卷和一个挖开的弯钩，内侧留出原卡剪影。
static var _crest := Ink.shape([
	-51,13, -46,35, -36,33, -37,20, -38,23, -41,24, -43,24,
	-35,13, -44,5, -31,-2, -24,-6, -18,-1, -21,5,
	-22,8, -27,9, -28,6, -22,5, -26,-1, -30,4,
	-37,15, -19,25, -29,39, -23,36, -22,28, -22,25,
	-14,36, -26,47, -12,52, -14,50, -13,46, -12,44,
	-9,55, 1,57, 10,58, 7,59, 1,60, -3,60,
	4,64, 28,64, 38,63, 22,71, -23,73, -42,66,
	-51,61, -56,39, -51,13], 7)
static var _foam := Ink.shape([
	-51,17, -49,34, -38,42, -32,28, -30,33, -32,38, -34,40,
	-30,39, -22,36, -22,29, -19,41, -30,45, -20,53,
	-22,50, -21,49, -21,48, -15,59, -1,57, 0,64,
	-5,62, -9,62, -14,63, -8,65, 5,65, 12,65,
	-17,70, -31,65, -38,58, -36,59, -32,60, -30,59,
	-40,53, -36,44, -45,38, -42,43, -42,47, -43,50,
	-44,40, -54,39, -51,17], 6)
static var _lip := Ink.shape([
	-43,25, -35,13, -45,3, -31,-3, -18,-9, -14,8, -26,9,
	-29,9, -30,5, -27,4, -27,9, -18,3, -25,0,
	-29,-2, -35,3, -35,10, -35,16, -30,19, -32,24,
	-35,19, -37,19, -38,19, -39,22, -41,24, -43,25], 7)

static func _tide(c: CanvasItem, u: float, enter: float) -> void:
	for bank: int in 2:
		var phase := (u + 0.37 * bank) * TAU
		var side := 1 - 2 * bank
		var swell := 0.5 - 0.5 * cos(phase - 0.71 * sin(phase))
		var height := (0.68 + 0.44 * swell) * enter * (1.0 - 0.19 * bank)
		var width := 0.96 + 0.08 * swell
		var tr := Transform2D(0, Vector2(width, height) * side, 0, Vector2(-50 + width * 50, 67 - 67 * height) * side)
		c.draw_colored_polygon(tr * _crest, DEEP)
		c.draw_colored_polygon(tr * _foam, REEF)
		c.draw_colored_polygon(tr * _lip, FROST)
		var breaker := tr * Ink.cubic(Vector2(-49, 32), Vector2(-41, 64), Vector2(-26, 65), Vector2(21, 66))
		Ink.stroke(c, breaker, FROST, 4.8 * height, 0, 1, 0, -0.41)
		Ink.stroke(c, breaker, WHITE, 2.1 * height, 0.15, 0.62 + swell * 0.3, -1.4)
		var edge := Ink.cubic(tr * Vector2(-48, 37), Vector2(-59, -11) * side, Vector2(-42, -44 - 13 * swell) * side, Vector2(-53, -66) * side)
		Ink.stroke(c, edge, REEF, 5.5 * enter, 0, enter, 0, -0.56)
		Ink.stroke(c, edge, FROST, 2.5 * enter, 0.06 * enter, 0.87 * enter, -1.1)
		for i: int in 4:
			var p := fposmod(u + i * 0.24 + bank * 0.33, 1)
			var at := tr * Vector2(-34 + sin(PI * p) * (9 + 4 * i), 7 - p * (41 + 4 * i))
			Ink.glint(c, at, Vector2(2.1, 6.7) * sin(PI * p) * enter, 0.46 - p, WHITE if i % 2 else FROST)
	var wave := Ink.cubic(Vector2(-50, 37), Vector2(7, 41 - sin(u * TAU) * 23), Vector2(-9, -51), Vector2(49, -43))
	Ink.stroke(c, wave, FROST, 2.35 * enter, 0, 0.58, 0, -0.68)
	Ink.stroke(c, wave, WHITE, 1.55 * enter, 0.59, 1, 2, 0.72)


## 不等长的火舌轮流收颈，尾端断开一截，顺着上升气流飘离。
static func _flame(c: CanvasItem, root: Vector2, p: float, height: float, radius: float, side: int) -> void:
	var surge := smoothstep(0.04, 0.4, p)
	var lift := smoothstep(0.32, 1, p)
	var intensity := sin(PI * p)
	var tip := root + Vector2(side * (14 * surge - 10 * lift), -(0.15 + 0.53 * surge + 0.32 * lift) * height)
	var belly := root + Vector2(side * (21 - 16 * lift), -height * 0.25)
	var hook := tip + Vector2(-side * (15 + 6 * intensity), height * 0.21)
	var body := Ink.cubic(root, belly, hook, tip, 28)
	var width := radius * pow(maxf(0, intensity), 0.66)
	var neck := 0.53 * lift
	Ink.stroke(c, body, DEEP, width, neck, 1, 0, -0.72)
	Ink.stroke(c, body, REEF, width * 0.73, neck, 0.96, side * width * 0.11, -0.55)
	Ink.stroke(c, body, FROST, width * 0.44, neck, 0.78, 0, -0.8)
	Ink.stroke(c, body, WHITE, width * 0.16, neck, 0.6, -side * 0.6, -0.3)
	var fang := Ink.cubic(body[9], belly + Vector2(side * 7, 0), body[15], body[17] + Vector2(side * 11, -5), 13)
	Ink.stroke(c, fang, REEF, width * 0.34, lift * 0.85, 1, 0, -0.34)
	Ink.stroke(c, fang, FROST, width * 0.16, lift * 0.88, 1, -side * 1.2)
	var spark := Ink.cubic(tip + Vector2(-side, -4), tip + Vector2(8 * side, -8), tip, tip + Vector2(-5 * side, -19), 13)
	Ink.stroke(c, spark, FROST, width * 0.27 * lift, 0, 1, 0, -0.45)


static func _pyre(c: CanvasItem, u: float, enter: float) -> void:
	for side: int in [-1, 1]:
		var contour := Ink.cubic(Vector2(-4 * side, 66), Vector2(67 * side, 78), Vector2(41 * side, 38), Vector2(51 * side, -63))
		Ink.stroke(c, contour, DEEP, 12 * enter, 0, enter, 0, -0.43)
		Ink.stroke(c, contour, REEF, 8 * enter, 0, enter, -1 * side, -0.47)
		Ink.stroke(c, contour, FROST, 3.5 * enter, 0, enter, -3 * side, -0.61)
		for j: int in 4:
			var p := fposmod(u + 0.27 * j + side * 0.17, 1)
			var root := Vector2((43 + (j % 2) * 6) * side, 69 - j * 25 * enter)
			_flame(c, root, p, (66 + 12 * (j % 2)) * enter, (19 - j * 1.8) * enter, -side)
	for k: int in 3:
		_flame(c, Vector2(-31 + k * 21, 69), fposmod(u * 2 + k * 0.34, 1), (32 + k * 6) * enter, 14 * enter, 1)
	# 离焰在顶沿向内卷成缕，补上两侧火尖之间的断口。
	for i: int in 3:
		var p := fposmod(u + i / 3.0, 1)
		var wave := sin(PI * p) * enter
		var at := Vector2(-40 + 75 * p, -52 - 14 * p)
		var plume := Ink.cubic(at + Vector2(-18, 6), at + Vector2(1, 6), at + Vector2(-8, -14), at + Vector2(19, -11))
		Ink.stroke(c, plume, DEEP, 7.5 * wave, 0, 1, 0, -0.55)
		Ink.stroke(c, plume, REEF, 5.2 * wave, 0.08, 1, -0.74)
		Ink.stroke(c, plume, FROST, 2.7 * wave, 0.18, 0.95, -1.4)


# 冰面角块用不等宽的三片折光围合，晶尖向卡内长，边缘随折射移动。
static func _crystal(c: CanvasItem, root: Vector2, point: Vector2, width: float, light: float) -> void:
	var axis := point - root
	if axis.length() < 0.6 or width < 0.24: return
	var across := axis.normalized().orthogonal() * width
	var a := root - across
	var b := root + across * 0.73
	var cut := root + axis * (0.34 + 0.22 * light) + across * 0.23
	var knee := root + axis * 0.42 - across * 0.84
	c.draw_colored_polygon(PackedVector2Array([a, knee, point, cut, root]), DEEP)
	c.draw_colored_polygon(PackedVector2Array([root, cut, point, b]), REEF)
	c.draw_colored_polygon(PackedVector2Array([knee, point, cut]), FROST)
	c.draw_colored_polygon(PackedVector2Array([point, b.lerp(point, 0.22), cut.lerp(point, 0.42)]), WHITE)
	Ink.stroke(c, Ink.cubic(a, knee, knee, point, 13), WHITE, 1.6 * light)


# 两簇冰棱分别从卡底向外放射、从右肩斜刺，按根部横坐标、尖端横纵坐标和根部半宽排布。
const LOWER := [Vector4(-43,-29,18,9), Vector4(-34,-38,42,8), Vector4(-29,4,8,14),
	Vector4(-17,-8,38,9), Vector4(-4,29,30,12), Vector4(15,41,53,8)] # 下方长晶扇
const UPPER := [Vector4(-42,-46,33,7), Vector4(-39,-8,17,11), Vector4(-25,15,39,13),
	Vector4(-9,6,53,9), Vector4(14,29,48,12)] # 右上方短晶簇，坐标取反

static func _mirror(c: CanvasItem, u: float, enter: float) -> void:
	for side: int in [-1, 1]:
		var group := LOWER if side == 1 else UPPER
		for i: int in group.size():
			var p := fposmod(u + i * 0.13 + side * 0.17, 1)
			var shine := pow(sin(PI * p), 6)
			var shard: Vector4 = group[i]
			var start := Vector2(shard.x, 65) * side
			var end := Vector2(shard.y, shard.z) * side
			_crystal(c, start, start.lerp(end, enter * (0.78 + 0.34 * shine)), shard.w * enter, shine)
		var rim := Ink.cubic(Vector2(-49, 48) * side, Vector2(-38, 72) * side, Vector2(18, 56) * side, Vector2(44, 66) * side)
		Ink.stroke(c, rim, REEF, 8 * enter, 0, 1, 0, -0.6)
		Ink.stroke(c, rim, FROST, 4.5 * enter, 0.02, 0.96, -2.2)
		Ink.stroke(c, rim, WHITE, 2.3 * enter, 0.08, 0.47, -3.4)
		var ray := Ink.cubic(Vector2(-49, 62) * side, Vector2(-44, 31) * side, Vector2(-53, -49) * side, Vector2(-47, -66) * side)
		Ink.stroke(c, ray, REEF, 6.1 * enter, 0, enter, 0, -0.25)
		Ink.stroke(c, ray, WHITE, 2.1 * enter, 0, enter, 1.8)
		for i: int in 4:
			var p := fposmod(u + i * 0.25 + side * 0.15, 1)
			var origin := Vector2(-45 + 16 * sin(PI * p) * sin(i * 3.8), 57 - 114 * p) * side
			var size := enter * sin(PI * p)
			_crystal(c, origin, origin + Vector2(6 * side, -18 * side) * size, 4.8 * size, p)
			Ink.glint(c, origin, Vector2(4, 11) * pow(size, 4), 0.39, WHITE)
	var streak := Ink.cubic(Vector2(-48, -4), Vector2(-27, -16), Vector2(19, -37), Vector2(48, -59))
	var flash := pow(sin(PI * u), 10) * enter
	Ink.stroke(c, streak, FROST, 7 * flash, 0, 1, 0, 0.24)
	Ink.stroke(c, streak, WHITE, 2.2 * flash, 0.25, 0.92, 6.8)


## 星隙内沿向反方向错动，碎光被两个尖端之间的窄口吞入。
static func _rift(c: CanvasItem, u: float, enter: float) -> void:
	var pulse := pow(sin(PI * u), 5)
	var width := (8.0 + 11 * pulse) * enter
	var seam := Ink.cubic(Vector2(-51, 66), Vector2(0, 38), Vector2(-9, -39), Vector2(51, -68), 48)
	var edge_a := PackedVector2Array()
	var edge_b := PackedVector2Array()
	var tear := PackedVector2Array()
	for j: int in seam.size():
		var p := j / 48.0
		var flicker := sin(14 * p + TAU * u) * sin(31 * p - TAU * u)
		var breakage := (0.28 if j in [9, 10, 22, 34, 39] else 0.0)
		var r := width * (0.28 + 0.72 * sin(PI * p))
		var a := seam[j] - Vector2(1, 0.34) * r * (0.59 + 0.18 * flicker - breakage)
		var b := seam[j] + Vector2(1, 0.4) * r * (0.52 - 0.21 * flicker + breakage)
		edge_a.append(a)
		edge_b.append(b)
		tear.append(a)
		tear.append(b)
	Ink.strip(c, VOID, tear)
	for side: int in [-1, 1]:
		var edge := edge_a if side < 0 else edge_b
		Ink.stroke(c, edge, REEF, 5.1 * enter, 0, 1, 1.4 * side, side * 0.36)
		Ink.stroke(c, edge, FROST, 2.8 * enter, 0.06, 0.97, 0.29 * side)
		var glide := 0.21 + 0.2 * cos(TAU * u) * side
		Ink.stroke(c, edge, WHITE, 1.4 * enter, glide, glide + 0.57, -0.42 * side)
		for i: int in 6:
			var p := fposmod(u + i * 0.163 + side * 0.19, 1)
			var target := edge[6 + 7 * i]
			var start := target + Vector2(side * (22 + (i % 3) * 6), 18 * side)
			var route := Ink.cubic(start, start - Vector2(0, 29 * side), target + Vector2(9 * side, 5), target, 18)
			var size := sin(PI * p) * enter
			Ink.stroke(c, route, REEF, size * 3.8, p * p * 0.72, p * p * 0.72 + 0.28, 0, 0.77)
			Ink.glint(c, route[roundi(18 * p * p)], Vector2(2.8, 6.5) * size, p * side, WHITE)
	for j: int in 5:
		var p := fposmod(u * 2 + j * 0.2, 1)
		Ink.glint(c, seam[roundi(47 * p)], Vector2(1.9, 5) * enter * sin(PI * p), 0.51, FROST)


# 月蛾的前翅有尖缺，后翅拖尾；前后翅拍动相差约四分之一拍。
static var _wing := Ink.shape([
	0,1, 3,-13, 12,-13, 19,-22, 20,-15, 19,-12, 17,-9,
	18,-9, 19,-10, 20,-11, 19,-6, 17,-4, 14,-3,
	14,-2, 16,-3, 17,-3, 15,2, 8,5, 0,1], 6)
static var _vein := Ink.shape([
	1,0, 6,-11, 13,-10, 18,-18, 16,-8, 8,-8, 6,-3,
	9,-6, 13,-5, 15,-7, 12,-2, 6,-1, 1,0], 6)
static var _tail := Ink.shape([
	0,0, 6,-2, 16,-2, 14,6, 14,12, 7,10, 11,18,
	5,16, 9,10, 3,8, 0,7, 0,3, 0,0], 6)

static func _moth(c: CanvasItem, tr: Transform2D, beat: float) -> void:
	for side: int in [-1, 1]:
		var spread := 0.63 + 0.36 * sin(beat + 0.35 * side)
		var drag := 0.7 + 0.28 * sin(beat - 1.26)
		var back := tr * Transform2D(side * 0.17 * cos(beat), Vector2(drag * side, 1), 0, Vector2.ZERO)
		var front := tr * Transform2D(-side * 0.13 * sin(beat), Vector2(spread * side, 1), 0, Vector2.ZERO)
		c.draw_colored_polygon(back * _tail, VOID)
		c.draw_colored_polygon(back.scaled_local(Vector2(0.86, 0.85)) * _tail, REEF)
		c.draw_colored_polygon(front * _wing, VOID)
		c.draw_colored_polygon(front.scaled_local(Vector2(0.91, 0.88)) * _wing, FROST)
		c.draw_colored_polygon(front * _vein, REEF)
		Ink.glint(c, back * Vector2(8, 5), Vector2(1.9, 3.8) * absf(tr.determinant()) ** 0.5, -side * 0.45, WHITE)
		Ink.stroke(c, tr * Ink.cubic(Vector2(0, -4), Vector2(0, -9), Vector2(side * 5, -10), Vector2(side * 4, -13), 8), WHITE, 1.25)
	Ink.stroke(c, tr * Ink.cubic(Vector2(0, -6), Vector2(1, -1), Vector2(-1, 1), Vector2(0, 10), 10), VOID, 3.5, 0, 1, 0, -0.66)


static func _moths(c: CanvasItem, u: float, enter: float) -> void:
	for i: int in 3:
		var p := fposmod(u + i / 3.0, 1)
		var side := -1 if i == 1 else 1
		var curve := Ink.cubic(Vector2(-42 * side, 64), Vector2(68 * side, 13 + 10 * i), Vector2(-41 * side, -36), Vector2(48 * side, -83))
		var s := p + 0.052 * sin(TAU * p * 2)
		var index := minf(s * (curve.size() - 1), curve.size() - 1.001)
		var at := curve[floori(index)].lerp(curve[floori(index) + 1], fposmod(index, 1.0))
		var grow := smoothstep(0, 0.19, p) * (1 - smoothstep(0.8, 1.0, p)) * enter
		var scale := grow * (1.11 - i * 0.22)
		if scale < 0.04: continue
		var tr := Transform2D(side * (0.31 + 0.51 * cos(TAU * p)), Vector2.ONE * scale, 0, at)
		var beat := TAU * (p * 4 + i * 0.23) + 0.65 * sin(TAU * p * 4)
		Ink.stroke(c, curve, REEF, 4.1 * scale, maxf(0, s - 0.43), s, 0, 0.64)
		Ink.stroke(c, curve, FROST, 2 * scale, maxf(0, s - 0.24), s, 2.6)
		for k: int in 4:
			var phase := fposmod(p * 3 + k * 0.25, 1)
			var q := maxf(0, s - phase * 0.36)
			var dust := curve[roundi(q * (curve.size() - 1))] + Vector2(9 * sin(k * 4.4), 7 * phase)
			Ink.glint(c, dust, Vector2(2.8, 6.3) * sin(PI * phase) * scale, -0.46, WHITE)
		_moth(c, tr, beat)


## 薄界：整张卡的青光先铺开，左右非对称帷缘随后翻起；中部保持可读。
## 不另设计时器，周期所有控制点连续，入场强度只跟随既有 enter。
static func _veil(c: CanvasItem, u: float, enter: float) -> void:
	var beat := TAU * u
	# 原播放层已有整卡冷色乘染，这一层增加真正的淡青面光。
	c.draw_rect(Rect2(-49.5, -68, 99, 136), Color(0.47, 0.88, 1.0, 0.095 * enter))
	for bank: int in 2:
		var side := -1.0 if bank == 0 else 1.0
		var ph := beat + bank * 1.77
		var fold := sin(ph) + 0.24 * sin(2 * ph + 0.6)
		var path := Ink.cubic(Vector2(side * 44, 64), Vector2(side * (58 + 4 * fold), 22),
			Vector2(side * (35 - 6 * fold), -37), Vector2(side * 47, -66), 48)
		# 先整条暗缘，再在两段之间让出真实断口；亮面独立收尖。
		Ink.stroke(c, path, Color(DEEP, 0.24 * enter), 11.0, 0, 1, 0, -0.55)
		var cut := 0.43 + 0.14 * sin(ph - 0.7)
		for part: int in 2:
			var lo := 0.0 if part == 0 else cut + 0.045
			var hi := cut - 0.024 if part == 0 else 1.0
			Ink.stroke(c, path, Color(REEF, 0.63 * enter), 7.4 + 1.7 * fold, lo, hi, side * 0.6, -0.42)
			Ink.stroke(c, path, Color(FROST, 0.80 * enter), 3.4, lo + 0.025, hi, -side * 1.8, 0.53)
		var shine := 0.31 + 0.22 * sin(ph - 0.9)
		Ink.stroke(c, path, Color(WHITE, 0.65 * enter), 1.1, shine, shine + 0.22, -side * 2.8)
		# 上沿回勾独立翻面，不是整条边框的平移或缩放。
		var curl := Ink.cubic(Vector2(side * 47, -60), Vector2(side * (22 + 5 * fold), -76),
			Vector2(side * 15, -47), Vector2(side * (31 - 4 * fold), -54), 28)
		Ink.stroke(c, curl, Color(REEF, 0.42 * enter), 8, 0, 1, 0, -0.7)
		Ink.stroke(c, curl, Color(FROST, 0.78 * enter), 3.4, 0.09, 0.94, side * 1.1, -0.5)
	# 斜向折光是薄而断开的两笔，避免遮住立绘、文字和数值。
	var sheen := Ink.cubic(Vector2(-47, 23 + 8 * sin(beat)), Vector2(-18, 26),
		Vector2(4 + 6 * cos(beat), -33), Vector2(46, -30 - 6 * sin(beat)), 38)
	Ink.stroke(c, sheen, Color(FROST, 0.19 * enter), 10, 0, 0.48, 0, -0.5)
	Ink.stroke(c, sheen, Color(FROST, 0.25 * enter), 4, 0.56, 1, 0, 0.4)
