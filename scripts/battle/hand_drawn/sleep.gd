extends RefCounted

const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const NAMES := ["绵鼾", "星笺", "浮梦", "数羊", "月枕", "梦呓", "卷梦轻鼾", "云间酣梦", "月石眠铃"]
const LIFE := 2.55 # 三声鼾息或一轮梦境的周期，单位为战斗秒
const INK := Color("26204d") # 夜色勾边
const PLUM := Color("8268d6") # 梦境背光
const SKY := Color("86e3ff") # 冷色亮面
const MILK := Color("fffbe9") # 受光笔锋
const GOLD := Color("ffc76b") # 月牙与星光，仅暖色款使用

# 胖字用外轮廓起稿，下横留回钩，两个角的重心刻意错开。
static var _round_z := Ink.shape([
	-6,-5, -5,-8, 3,-7, 5,-6, 9,-4, 3,0, 0,2,
	3,1, 6,-1, 6,2, 7,5, 3,6, -3,7,
	-7,8, -9,4, -5,1, -4,0, -2,-2, -1,-3,
	-4,-2, -7,-2, -6,-5], 6)
static var _shine_z := Ink.shape([-5,-5, -4,-6, 0,-6.5, 3,-5, -1,-5, -5,-3, -5,-5], 6)
static var _brush_z := Ink.shape([
	-8,-3, -7,-8, -3,-6, 2,-7, 4,-7, 6,-8, 7,-6,
	8,-5, 2,0, -1,3, 2,3, 7,0, 9,2,
	7,2, 5,4, 4,5, 6,4, 7,4, 8,4,
	5,7, 1,6, -5,8, -9,9, -8,6, -6,4,
	-3,1, 0,-1, 2,-4, -2,-4, -4,-2, -8,-3], 5)
static var _brush_tip := Ink.shape([-6,5, -3,2, 1,-1, 4,-4, 4,-2, -1,2, -6,5], 7)
static var _puff := Ink.shape([
	-12,3, -17,2, -15,-5, -10,-4, -10,-9, -2,-10, 0,-6,
	3,-8, 9,-7, 9,-2, 15,-3, 16,6, 10,5,
	10,8, 3,9, 0,6, -3,10, -10,8, -10,5, -13,6, -14,4, -12,3], 6)
static var _puff_shade := Ink.shape([-14,0, -13,3, -10,2, -8,1,
	-9,6, -3,6, 0,3, 2,6, 8,5, 9,2, 11,4, 14,1, 14,0,
	16,3, 13,6, 10,5, 10,8, 3,9, 0,6, -3,10, -10,8, -10,5,
	-13,6, -14,4, -12,3, -13,3, -15,2, -14,0], 5)


static func draw(c: CanvasItem, style: int, t: float, ctx: Dictionary) -> void:
	if ctx.get("back", false): return
	var u := fposmod(t, LIFE) / LIFE
	match style:
		0: _snore(c, u)
		1: _write(c, u)
		2: _bubble(c, u)
		3: _flock(c, u)
		4: _moon(c, u)
		5: _murmur(c, u)


static func _letter(c: CanvasItem, at: Vector2, scale: Vector2, tilt: float, quill: bool, color: Color) -> void:
	if minf(scale.x, scale.y) < 0.05: return
	var base := _brush_z if quill else _round_z
	var tr := Transform2D(tilt, scale, 0, at)
	c.draw_colored_polygon(Transform2D(tilt, scale * 1.27, 0, at + Vector2(0, 0.7) * scale) * base, INK)
	c.draw_colored_polygon(Transform2D(tilt, scale, 0, at + Vector2(0, 1.6) * scale) * base, PLUM)
	c.draw_colored_polygon(tr * base, color)
	c.draw_colored_polygon(tr * (_brush_tip if quill else _shine_z), MILK)


static func _cloud(c: CanvasItem, tr: Transform2D) -> void:
	c.draw_colored_polygon(tr.scaled_local(Vector2(1.12, 1.18)) * _puff, INK)
	c.draw_colored_polygon(tr * _puff, MILK)
	c.draw_colored_polygon(tr * _puff_shade, PLUM)


## 云团先吸气下沉，再把三枚胖字一一挤出。下一个字从矮宽压到瘦高。
static func _snore(c: CanvasItem, u: float) -> void:
	var breath := pow(sin(3 * PI * u), 4)
	_cloud(c, Transform2D(-0.15, Vector2(0.64 + breath * 0.13, 0.58 - breath * 0.17), 0, Vector2(33, -58 + breath)))
	for j: int in 3:
		var p := fposmod(u + j / 3.0, 1.0)
		var jump := 1 - pow(1 - p, 2)
		var bob := sin(TAU * p)
		var at := Vector2(34 + 23 * p - 4.8 * bob, -61 - 17 * jump - 19 * p)
		var grow := (0.44 + 0.83 * p) * smoothstep(0, 0.13, p) * (1 - smoothstep(0.83, 1, p))
		var kick := sin(PI * smoothstep(0, 0.28, p))
		_letter(c, at, Vector2(1.07 - kick * 0.34, 0.94 + kick * 0.42) * grow, 0.28 * bob - 0.12, false, SKY if j != 1 else MILK)


## 星笔沿折线蘸墨、挑起，字的斜撇先拉长，再弹回纸面。
static func _write(c: CanvasItem, u: float) -> void:
	var lead := smoothstep(0, 0.65, u)
	var arc := Ink.cubic(Vector2(24, -54), Vector2(63, -58), Vector2(26, -86), Vector2(66, -94))
	Ink.stroke(c, arc, PLUM, 3.3, 0.01 + smoothstep(0.54, 1.0, u) * 0.99, lead, 2.4, 0.65)
	Ink.stroke(c, arc, MILK, 1.5, maxf(smoothstep(0.6, 0.94, u), lead - 0.44), lead, 2.4, 0.52)
	for j: int in 3:
		var p := u - j * 0.164
		if p <= 0: continue
		var impact := smoothstep(0, 0.13, p)
		var release := smoothstep(0.55, 0.67, p)
		var grow := impact * (1 - release) * (0.71 + j * 0.17)
		var at := Vector2(32 + j * 11, -58 - j * 13) + Vector2(-3, 4) * (1 - impact) + Vector2(13, -12) * release
		var flex := sin(impact * PI) - 0.34 * sin(PI * smoothstep(0.13, 0.28, p))
		_letter(c, at, Vector2(1 - 0.44 * flex, 1 + 0.52 * flex) * grow, -0.22 + j * 0.11, true, GOLD)
		Ink.glint(c, at + Vector2(7, -5), Vector2(3.5, 7) * sin(PI * smoothstep(0.07, 0.35, p)), 0.24, MILK)
	var tip := arc[roundi(lead * (arc.size() - 1))]
	Ink.glint(c, tip, Vector2(5, 9) * sin(PI * u), 0.46, GOLD)


## 透明感由断开的双月牙留白，破裂后只留下向外飞散的碎弧。
static func _bubble(c: CanvasItem, u: float) -> void:
	for j: int in 3:
		var p := fposmod(u + j / 3.0, 1.0)
		var wobble := sin(TAU * p * 2)
		var at := Vector2(31 + p * 31 + 2.5 * wobble, -50 - 50 * pow(p, 1.14))
		var size := (6.1 + 6.3 * p) * smoothstep(0, 0.17, p)
		var pop := smoothstep(0.81, 1.0, p)
		var radius := Vector2(1 + 0.1 * wobble, 1 - 0.1 * wobble) * size * (1 + 0.51 * pop)
		if size < 0.15: continue
		for k: int in 3:
			var start := k * 2.094 + 0.26 * wobble
			var end := start + (2.05 - pop * 1.69)
			var shell := Ink.arc(at, radius, start, end)
			Ink.stroke(c, shell, PLUM, 3.7 * (1 - pop))
			Ink.stroke(c, shell, SKY if k != 1 else MILK, 1.85 * (1 - pop), 0.04, 0.92, -0.74)
		Ink.stroke(c, Ink.arc(at, radius * 0.73, 3.39, 4.54), MILK, 1.7 * (1 - pop))
		_letter(c, at, Vector2(0.93, 0.88) * size * (1 - pop) / 11.6, 0.14 * wobble, false, SKY)
		Ink.glint(c, at + Vector2(0.81, -0.62) * radius, Vector2(3, 6) * sin(PI * pop), 0.32, MILK)


static var _face := Ink.shape([-5,-5, -3,-9, 4,-8, 5,-4, 6,0, 9,0, 7,4,
	6,7, 0,8, -3,5, -6,3, -7,-2, -5,-5], 6)
static var _ear := Ink.shape([0,0, -2,-3, -7,-3, -9,0, -7,3, -3,4, 0,0], 6)

static func _flock(c: CanvasItem, u: float) -> void:
	for j: int in 2:
		var p := fposmod(u + j * 0.5, 1.0)
		var lift := sin(PI * smoothstep(0.09, 0.94, p))
		var jump := Vector2(23 + 41 * p, -59 - 25 * lift)
		var size := smoothstep(0, 0.16, p) * (1 - smoothstep(0.82, 1, p)) * (0.72 + 0.14 * j)
		if size < 0.04: continue
		var tuck := pow(lift, 0.6)
		var tr := Transform2D(-0.38 * sin(TAU * p), Vector2(1.09 - 0.1 * lift, 0.72 + 0.35 * tuck) * size, 0, jump)
		var tail := tr * Vector2(-13, -1)
		c.draw_circle(tail, 4.25 * size, INK)
		c.draw_circle(tail, 3 * size, MILK)
		for side: int in [-1, 1]:
			var leg := tr * Ink.cubic(Vector2(5 * side, 3), Vector2(7 * side, 9), Vector2(6 * side, 13), Vector2((4 + 10 * tuck) * side, 16 - tuck * 7), 10)
			Ink.stroke(c, leg, INK, 4.4 * size, 0, 1, 0, 0, 0.24)
		_cloud(c, tr)
		var head := tr.translated_local(Vector2(10, 1))
		c.draw_colored_polygon(head * _face, INK)
		c.draw_colored_polygon(head.translated_local(Vector2(-3, -3)) * _ear, INK)
		Ink.stroke(c, head * Ink.cubic(Vector2(0, -1), Vector2(1, 1.5), Vector2(3, 1.5), Vector2(4, -1), 10), MILK, 1.5 * size)
		Ink.glint(c, jump + Vector2(-14, 8), Vector2(2.5, 5) * sin(PI * p), -0.24, SKY)


static var _crescent := Ink.shape([4,-16, -13,-15, -19,4, -7,13,
	1,19, 12,14, 15,6, 6,11, -4,5, -4,-4, -4,-10, 0,-14, 4,-16], 10)
static var _wax := Ink.shape([-9,-8, -11,0, -7,10, 6,13, -6,17, -17,3, -9,-8], 9)

static func _moon(c: CanvasItem, u: float) -> void:
	var phase := TAU * u
	var at := Vector2(43 + 4 * sin(phase), -71 + 2 * cos(phase * 2))
	var tr := Transform2D(0.16 * sin(phase) - 0.14, at)
	c.draw_colored_polygon(tr.scaled_local(Vector2(1.12, 1.12)) * _crescent, INK)
	c.draw_colored_polygon(tr * _crescent, GOLD)
	c.draw_colored_polygon(tr * _wax, MILK)
	Ink.stroke(c, tr * Ink.cubic(Vector2(-11, -2), Vector2(-11, 1), Vector2(-8, 2), Vector2(-6, -2), 8), INK, 1.86)
	for j: int in 3:
		var p := fposmod(u + j / 3.0, 1)
		var star := (tr * Vector2(3, 1)) + Vector2(15 * p + 3 * sin(TAU * p), -22 * p * p)
		Ink.glint(c, star, Vector2(4.7, 8.3) * sin(PI * p), 0.24 * sin(TAU * p), MILK if j != 1 else GOLD)
	var end := at + Vector2(-4 * sin(phase - 0.64), 24)
	Ink.stroke(c, Ink.cubic(at + Vector2(0, 14), at + Vector2(0, 18), end, end, 9), PLUM, 1.6)
	Ink.glint(c, end, Vector2(3.4, 5.7), 0, GOLD)


## 梦呓：三次不等间距吐字，先压肩、再抻长斜撇，末端先裂，字腹后散。
## 每条笔画的控制点实时变形，亮面与背色分别起落，保留手写 Z 的折势。
static func _murmur(c: CanvasItem, u: float) -> void:
	for letter: int in 3:
		var p := fposmod(u - [0.0, 0.17, 0.36][letter], 1.0) / 0.88
		if p >= 1: continue
		var exhale := smoothstep(0, 0.18, p)
		var stretch := sin(PI * smoothstep(0.05, 0.55, p))
		var leave := smoothstep(0.64, 1, p)
		var size := (0.54 + 0.20 * letter) * exhale
		var at := Vector2(30 + 9 * letter + 9 * p + 2 * sin(TAU * p), -54 - 12 * letter - 14 * p)
		var upper := Ink.cubic(Vector2(-6, -5 + 2 * stretch), Vector2(-3, -8),
			Vector2(4, -4 - stretch), Vector2(7, -7 - stretch * 2), 18)
		var slash := Ink.cubic(Vector2(6, -6 - stretch), Vector2(2 - stretch * 3, -2),
			Vector2(-3, 2 + stretch * 3), Vector2(-7, 6 + stretch), 22)
		var hook := Ink.cubic(Vector2(-7, 6 + stretch), Vector2(0, 3),
			Vector2(11 - 3 * leave, 9), Vector2(7 + 4 * stretch, 1 - 3 * leave), 22)
		var tr := Transform2D(-0.09 + 0.16 * sin(PI * p), Vector2.ONE * size, 0, at)
		for pen: int in 3:
			var path: PackedVector2Array = [upper, slash, hook][pen]
			# 下横先裂开，斜撇晚一拍，顶部最后余留；不是整字同时淡出。
			var split := smoothstep(0.61 + 0.07 * pen, 0.94 + 0.025 * pen, p)
			var front := 1 - split * 0.66
			var tail := split * 0.31
			Ink.stroke(c, tr * path, INK, size * 5.6 * (1 - leave), tail, front, 0, -0.3)
			Ink.stroke(c, tr * path, PLUM, size * 4.1 * (1 - leave), tail, front, size * 0.6, -0.45)
			Ink.stroke(c, tr * path, SKY, size * 2.8 * (1 - leave), tail + 0.04, front, -size * 0.45, 0.2)
			Ink.stroke(c, tr * path, MILK, size * 1.1 * (1 - smoothstep(0.53, 0.86, p)), 0.16, 0.63, -size * 0.8)
			if split > 0.02:
				var fragment := tr * path
				for j: int in fragment.size(): fragment[j] += Vector2(3 + pen * 2, -4 - pen) * split
				Ink.stroke(c, fragment, SKY, size * 2.4 * (1 - split), 0.81 + split * 0.08, 1, 0, -0.4)
