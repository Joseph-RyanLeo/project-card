extends RefCounted

const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const NAMES := ["绢流", "蚀涡", "幽帘", "闭瞳", "荆封", "漆流", "合墨封缝", "紫晶封缄", "紫晶缄锁"]
const LIFE := 1.85 # 单槽完整流动周期，单位为战斗秒
const NIGHT := Color("2e124a") # 折入背光处的深紫
const IRIS := Color("7734c5") # 流光主体
const LILAC := Color("cc77ff") # 受光的亮边
const PEARL := Color("fff0ff") # 转折处的高光

## 在 24×24 的局部画布留出笔锋余量，兼容 14 像素状态槽与 23 像素符文槽。
static func draw(c: CanvasItem, style: int, t: float, ctx: Dictionary) -> void:
	var rect: Rect2 = ctx.get("region", Rect2(-11.5, -11.5, 23, 23))
	if not rect.has_area(): return
	var pose: Transform2D = ctx.get("pose", Transform2D.IDENTITY)
	if style == 5:
		c.draw_set_transform_matrix(pose.translated_local(rect.get_center()))
		_lacquer(c, fposmod(t, LIFE) / LIFE, rect.size)
		c.draw_set_transform_matrix(pose)
		return
	var units := 25.6 if style == 2 else 24.0 # 幽帘的斜锋留出额外边距，避免越过槽边
	c.draw_set_transform_matrix(pose * Transform2D(0, rect.size / units, 0, rect.get_center()))
	var u := fposmod(t, LIFE) / LIFE
	match style:
		0: _silk(c, u)
		1: _vortex(c, u)
		2: _curtain(c, u)
		3: _eyelid(c, u)
		4: _briar(c, u)
	c.draw_set_transform_matrix(pose)


## 两层布面先卷后舒展，亮边在波峰相撞时挤出白色缺口。
static func _silk(c: CanvasItem, u: float) -> void:
	var phase := TAU * u - 0.75 * sin(TAU * u)
	for layer: int in 2:
		var side := 1.0 if layer == 0 else -1.0
		var fold := phase * side + layer * 2.1
		var ridge := PackedVector2Array()
		var ribbon := PackedVector2Array()
		for j: int in 25:
			var x := j / 24.0
			var y := 2.2 * sin(6.1 * x - fold) + 0.85 * sin(10.0 * x - 2.0 * fold)
			var edge := Vector2(-11.65 + 23.3 * x, side * (y + 2.7 - x * 4.4))
			ridge.append(edge)
			ribbon.append(edge)
			ribbon.append(edge + Vector2(0, side * (2.0 + 3.7 * pow(sin(PI * x), 2))))
		Ink.strip(c, NIGHT if layer == 0 else IRIS, ribbon)
		Ink.stroke(c, ridge, IRIS if layer == 0 else LILAC, 3.4, 0, 1, 0, side * 0.4)
		var peak := 0.49 + 0.25 * sin(fold)
		Ink.stroke(c, ridge, LILAC if layer == 0 else PEARL, 1.65, peak - 0.21, peak + 0.24, -0.8 * side)
		Ink.stroke(c, ridge, LILAC, 1.4, 0.25, 0.86, 3.3 * side, -0.5)
	Ink.glint(c, Vector2(6, -6 + sin(phase)), Vector2(2.1, 3.8) * (0.55 + 0.45 * cos(phase)), 0.23, PEARL)


static func _vortex(c: CanvasItem, u: float) -> void:
	var phase := TAU * u + 0.66 * sin(TAU * u)
	var eye := Vector2(1.25 * cos(phase), 1.1 * sin(phase))
	var spiral := PackedVector2Array()
	for i: int in 49:
		var x := i / 48.0
		var r := 1.0 + 9.5 * x + sin(x * TAU - phase) * 0.55
		var ray := Vector2.from_angle(phase - 8.5 * x)
		spiral.append(eye * (1.0 - x) + ray * r * Vector2(0.96, 0.88))
	Ink.stroke(c, spiral, NIGHT, 6.2, 0, 0.96, 0, 0.13)
	Ink.stroke(c, spiral, IRIS, 4.6, 0.1, 1, 0.5, 0.22)
	Ink.stroke(c, spiral, LILAC, 2.45, 0.28, 1, 1.2, -0.35)
	Ink.stroke(c, spiral, PEARL, 1.5, 0.38, 0.69, 1.65, -0.45)
	Ink.stroke(c, spiral, LILAC, 1.35, 0.02, 0.23, -0.2)
	Ink.stroke(c, Ink.arc(Vector2.ZERO, Vector2(9, 9.7), phase + 0.3, phase + 2.07), LILAC, 2.25, 0, 1, 0, 0.78)


## 从左下升起的三折帘幕，错开撕口和高光的滑行时刻。
static func _curtain(c: CanvasItem, u: float) -> void:
	for i: int in 3:
		var p := fposmod(u + i * 0.31, 1.0)
		var reach := 0.58 + 0.42 * sin(PI * p)
		var x := -9.6 + i * 5.6
		var bend := sin(TAU * p) * 2.7
		var a := Vector2(x, 11.5)
		var b := Vector2(x + 1.4 - bend, 1.5)
		var tip := Vector2(x + 7.6 + bend * 0.55, 10.0 - 21.6 * reach)
		var spine := Ink.cubic(a, b, Vector2(x + 6.0 + bend, -0.8), tip, 18)
		Ink.stroke(c, spine, NIGHT, 6.7, 0, 1, 0, -0.25)
		Ink.stroke(c, spine, IRIS, 5.4, 0.04, 1, 0.5, -0.3)
		Ink.stroke(c, spine, LILAC, 2.5, 0.11, 1, 1.3, 0.25)
		Ink.stroke(c, spine, PEARL, 1.8 * sin(PI * p), p * p * 0.63, p * p * 0.63 + 0.36, 0.8)
		Ink.stroke(c, Ink.cubic(a.lerp(b, 0.32), b, b + Vector2(1, 0), tip.lerp(b, 0.37), 9), LILAC, 1.35)
	Ink.glint(c, Vector2(-5.5, -6.5), Vector2(2.8, 5.1) * pow(sin(PI * u), 4), 0.36, PEARL)


static func _eyelid(c: CanvasItem, u: float) -> void:
	var open := 1.0 - smoothstep(0.61, 0.76, u) + smoothstep(0.81, 1.0, u)
	var lift := 1.2 * sin(u * TAU)
	var left := Vector2(-10.6, 1.8)
	var right := Vector2(10.8, -2.5)
	var upper := Ink.cubic(left, Vector2(-5, 3 - 11 * open + lift), Vector2(2, 2 - 11 * open), right, 18)
	var lower := Ink.cubic(left, Vector2(-5, 3 + 5 * open + lift), Vector2(2, 2 + 6 * open), right, 18)
	var lid := PackedVector2Array()
	for j: int in upper.size():
		lid.append(upper[j])
		lid.append(lower[j])
	Ink.strip(c, NIGHT, lid)
	var center := upper[9].lerp(lower[9], 0.5) + Vector2(2.1 * sin(TAU * u) * open, 0)
	if open > 0.05:
		Ink.stroke(c, Ink.cubic(center + Vector2(0, -5) * open, center, center, center + Vector2(0, 5) * open, 12), IRIS, 7 * open, 0, 1, 0, 0, 0.36)
		Ink.glint(c, center, Vector2(2.35, 5.5) * open, 0.12, PEARL)
	Ink.stroke(c, lower, IRIS, 2.65, 0, 1, 0.35, -0.45)
	Ink.stroke(c, upper, LILAC, 2.8, 0, 1, -0.6, 0.37)
	Ink.stroke(c, upper, PEARL, 1.35, 0.15, 0.69, -1)
	Ink.stroke(c, Ink.cubic(upper[12], Vector2(6, -4), Vector2(9, -7), Vector2(10.7, -10.5), 12), LILAC, 2.1, 0, 1, 0, -0.7)


static func _briar(c: CanvasItem, u: float) -> void:
	var pulse := pow(sin(PI * u), 4)
	var curl := 3.7 * pulse
	var stem := Ink.cubic(Vector2(-11, 9), Vector2(3, 8 - curl), Vector2(-6 + curl, -6), Vector2(11, -9), 24)
	var cross := Ink.cubic(Vector2(-10, -9), Vector2(-7, 4), Vector2(6, -5 + curl), Vector2(10, 10), 24)
	for line: PackedVector2Array in [cross, stem]:
		Ink.stroke(c, line, NIGHT, 6)
		Ink.stroke(c, line, IRIS, 3.8, 0, 1, -0.35)
		Ink.stroke(c, line, LILAC, 1.75, 0.04, 0.93, -1.45)
	for j: int in 4:
		var root := stem[5 + 5 * j]
		var sign_x := -1.0 if j % 2 == 0 else 1.0
		var thrust := 0.52 + 0.48 * pow(sin(PI * (u - j * 0.09)), 4)
		var tip := root + Vector2(sign_x * 6.8, 3.1 * sign_x - 4.1) * thrust
		tip = tip.clamp(Vector2(-11.5, -11.5), Vector2(11.5, 11.5))
		var thorn := Ink.cubic(root, root + Vector2(sign_x * 3.1, 1), root.lerp(tip, 0.73), tip, 9)
		Ink.stroke(c, thorn, IRIS, 4.55, 0, 1, 0, -0.76)
		Ink.stroke(c, thorn, LILAC, 2.15, 0, 1, -0.68, -0.65)
	Ink.glint(c, stem[12], Vector2(2, 4.8) * (0.64 + pulse), 0.5, PEARL)


## 漆流：始终不透底的暗紫漆，三道不同长度的折流在其内穿行。
## 直接用真实区域尺寸起稿，线宽取短边，长立绘框不会把笔锋纵向拉粗。
static func _lacquer(c: CanvasItem, u: float, size: Vector2) -> void:
	var half := size * 0.5
	var unit := minf(size.x, size.y) / 24.0
	c.draw_rect(Rect2(-half, size), NIGHT)
	for lane: int in 3:
		var phase: float = TAU * u + [0.0, 2.13, 4.62][lane]
		var spine := PackedVector2Array()
		var body := PackedVector2Array()
		for j: int in 49:
			var x := j / 48.0
			var arch := sin(PI * x)
			var y := (-0.32 + lane * 0.31) * size.y
			y += (sin(x * 5.1 - phase) * 0.12 + sin(x * 9.3 + phase) * 0.035) * size.y * arch
			var at := Vector2(lerpf(-half.x, half.x, x), y)
			var thick := (1.3 + 3.8 * arch * arch) * unit
			spine.append(at)
			body.append(Vector2(at.x, clampf(at.y - thick * 0.4, -half.y, half.y)))
			body.append(Vector2(at.x, clampf(at.y + thick, -half.y, half.y)))
		Ink.strip(c, IRIS, body)
		# 每道流光的断口和亮峰错拍，暗漆底仍完整盖住被遮蔽内容。
		var gap := 0.42 + 0.18 * sin(phase)
		Ink.stroke(c, spine, LILAC, 2.3 * unit, 0.06, gap - 0.035, 0, -0.36)
		Ink.stroke(c, spine, LILAC, 1.7 * unit, gap + 0.07, 0.94, 0, 0.7)
		Ink.stroke(c, spine, PEARL, 0.78 * unit, gap + 0.10, minf(0.94, gap + 0.27), -0.4 * unit)
		# 回折的小舌不越过区域边界，抬肩及回钩分别变形。
		var at := spine[31 - lane * 6]
		var bend := sin(phase - 0.5)
		var hook := Ink.cubic(at, at + Vector2(3, -4 - bend) * unit,
			at + Vector2(-3, -6) * unit, at + Vector2(-2.3, -2.7) * unit, 18)
		for j: int in hook.size():
			hook[j] = hook[j].clamp(-half + Vector2.ONE * 1.6 * unit, half - Vector2.ONE * 1.6 * unit)
		Ink.stroke(c, hook, IRIS, 2.7 * unit, 0, 1, 0, -0.48)
		Ink.stroke(c, hook, LILAC, 1.15 * unit, 0.12, 0.96, 0, -0.2)
