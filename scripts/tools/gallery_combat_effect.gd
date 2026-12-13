extends Node2D

## 按整数帧绘制火球或电弧。画面取样与正式战斗的计时彼此独立。
const FIRE_HEAD = preload("res://shaders/gallery_fireball.gdshader")
const FLASH = preload("res://scripts/battle/battle_card_flash.gd")
const FRAME_COUNT := 34 # 一段动画可逐帧检视的长度
const FRAME_RATE := 24.0 # 火与电共同使用的动画采样频率
const FIRE_CONTACT := 16 # 火球接触目标的零基帧号
const BOLT_CONTACT := 8 # 电弧亮芯贯穿主干的零基帧号
const HEAD_SIZE := Vector2(168, 132) # 像素火球着色区域
const FIRE := [Color("5a2738"), Color("b9363a"), Color("f77739"), Color("ffbd58"), Color("fff3be")]
const ELECTRIC := [Color("292654"), Color("514ecc"), Color("72a1ff"), Color("87e8ff"), Color("f0ffff")]
const BRANCH_ROOTS := [3, 5, 8, 10] # 主干上长短不同的支路分叉点
const BRANCH_ENDS := [Vector2(69, -81), Vector2(73, 62), Vector2(45, -53), Vector2(26, 48)] # 沿主干与垂直方向给出支路末端偏移

var contact_frame := FIRE_CONTACT
var _electric := false
var _frame := -1
var _origin := Vector2.ZERO
var _contact := Vector2.ZERO
var _heading := Vector2.RIGHT
var _normal := Vector2.DOWN
var _head := ColorRect.new()
var _material := ShaderMaterial.new()
var _flash := FLASH.new()
var _sparks: Array[Vector3] = []


func _ready() -> void:
	_material.shader = FIRE_HEAD
	_head.material = _material
	_head.size = HEAD_SIZE
	_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_head.hide()
	_head.z_index = 1
	add_child(_head)
	_flash.z_index = -1
	_flash.hide()
	add_child(_flash)
	var rng := RandomNumberGenerator.new()
	rng.seed = 826 # 固定种子让拖动到同一帧时碎光形状一致
	for index in 54:
		_sparks.append(Vector3(rng.randf_range(-PI, PI), rng.randf_range(1.6, 7.0), rng.randf_range(4.0, 17.0)))


func configure(electric: bool, origin: Vector2, contact: Vector2) -> void:
	_electric = electric
	contact_frame = BOLT_CONTACT if electric else FIRE_CONTACT
	_origin = origin
	_contact = contact
	_heading = _origin.direction_to(_contact)
	_normal = _heading.orthogonal()


func show_frame(frame: int, target_bounds: Rect2) -> void:
	if _frame == frame:
		return
	_frame = frame
	var age := frame - contact_frame
	if frame >= 0 and age >= 0 and age <= 2:
		_flash.show_pulse([target_bounds], 1.0 - age * 0.42, 0.40)
	else:
		_flash.hide()
	_head.visible = not _electric and frame >= 0 and age < 0
	if _head.visible:
		var t := _flight_progress(frame)
		var center := _flight_curve(t)
		var heading := _flight_curve(maxf(0.0, t - 0.03)).direction_to(_flight_curve(t + 0.03))
		_head.position = (center - HEAD_SIZE * 0.5).round()
		_material.set_shader_parameter(&"heading", heading)
		_material.set_shader_parameter(&"tick", float(frame))
		_material.set_shader_parameter(&"growth", clampf(0.09 + frame * 0.2, 0.0, 1.0))
	queue_redraw()


func _draw() -> void:
	if _frame < 0:
		return
	var age := _frame - contact_frame
	if _electric:
		_draw_electric(age)
	else:
		_draw_fire(age)
	if age >= 0:
		_draw_hit(age)


func _flight_progress(frame: int) -> float:
	var flight := clampf((frame - 4.0) / (FIRE_CONTACT - 4.0), 0.0, 1.0)
	return pow(flight, 1.28)


func _flight_curve(t: float) -> Vector2:
	return _origin.lerp(_contact, t) + Vector2(0.0, -sin(t * PI) * 32.0)


func _draw_fire(age: int) -> void:
	var progress := _flight_progress(_frame)
	if age > 6:
		return
	for arm in 2:
		var points := PackedVector2Array()
		for index in 36:
			var distance := index / 35.0
			var t := progress - distance * 0.59
			if t < 0.0 or (age >= 0 and distance < age * 0.09):
				continue
			var angle := _frame * 0.64 - distance * 12.0 + arm * PI
			var width := sin(PI * distance) * 22.0 + 6.0
			var local_normal := _flight_curve(t - 0.015).direction_to(_flight_curve(t + 0.015)).orthogonal()
			var p := _flight_curve(t) + local_normal * (sin(angle) * width)
			points.append(p.round())
			if points.size() < 2:
				continue
			var shade := 1
			if cos(angle) > 0.0:
				shade = 3 if distance < 0.48 else 2
			var tail_width := 4.0 - distance * 3.0
			if distance < 0.67 or (index + arm) % 4 >= 2:
				draw_line(points[-2], points[-1], FIRE[0], tail_width + 3.0)
				draw_line(points[-2], points[-1], FIRE[shade], tail_width)
	for index in 30:
		var spark := _sparks[index]
		var offset := index / 30.0 * 0.52
		var t := progress - offset
		if t < 0.0 or (age >= 0 and offset < age * 0.055):
			continue
		var origin := _flight_curve(t)
		var position := origin + Vector2(cos(spark.x) * offset * 36.0, sin(spark.x) * offset * 55.0)
		position += Vector2(-float(maxi(0, age)) * spark.y, -offset * _frame)
		var color: Color = FIRE[3 if index % 5 == 0 else 2 if age < 2 else 0]
		_segment(position, position - _heading * spark.y, color, 2.0 if index % 4 == 0 else 1.0)


func _draw_electric(age: int) -> void:
	if age < 0:
		var radius := lerpf(18.0, 3.0, float(_frame) / BOLT_CONTACT)
		for index in 9:
			var angle := index * TAU / 9.0 + _frame * 0.42
			var offset := Vector2.from_angle(angle) * (radius + index % 3 * 4.0)
			_segment(_origin + offset, _origin + offset * 0.71, ELECTRIC[2 + index % 3], 1.0)
		_diamond(_origin, 3.0 + _frame * 0.64, ELECTRIC[1])
		_diamond(_origin, 1.0 + _frame * 0.41, ELECTRIC[4])
		return
	if age > 10:
		return
	var bright := age < 3 or age == 5
	var rng := RandomNumberGenerator.new()
	rng.seed = 414 + floori(age * 0.5)
	var trunk := _jagged(_origin, _contact, 12, 19.0, rng)
	for index in BRANCH_ROOTS.size():
		if age > 5 and (index + age) % 2 == 1:
			continue
		var start := trunk[BRANCH_ROOTS[index]]
		var offset: Vector2 = BRANCH_ENDS[index]
		var endpoint := start + _heading * offset.x + _normal * offset.y
		var branch := _jagged(start, endpoint, 6, 8.0, rng)
		var fork_end := branch[3] + _heading * (21.0 + index * 5.0) - _normal * signf(offset.y) * 17.0
		var fork := _jagged(branch[3], fork_end, 4, 5.0, rng)
		_draw_arc(branch, 3.0 if bright else 1.0, bright)
		draw_polyline(fork, ELECTRIC[0], 3.0)
		draw_polyline(fork, ELECTRIC[2] if bright else ELECTRIC[1], 1.0)
	_draw_arc(trunk, 8.0 if age < 3 else 4.0 if bright else 2.0, bright)


func _jagged(from: Vector2, to: Vector2, segments: int, amplitude: float, rng: RandomNumberGenerator) -> PackedVector2Array:
	var points := PackedVector2Array([from.round()])
	var perpendicular := from.direction_to(to).orthogonal()
	var drift := 0.0
	for index in range(1, segments):
		var t := (index + rng.randf_range(-0.41, 0.41)) / segments
		drift = clampf(drift * 0.25 + rng.randf_range(-amplitude, amplitude), -amplitude, amplitude)
		var p := from.lerp(to, t) + perpendicular * (drift * sin(t * PI))
		points.append(p.round())
	points.append(to.round())
	return points


func _draw_arc(points: PackedVector2Array, width: float, bright: bool) -> void:
	draw_polyline(points, ELECTRIC[0], width + 4.0)
	draw_polyline(points, ELECTRIC[1], width + 1.0)
	if bright:
		draw_polyline(points, ELECTRIC[2], width)
		draw_polyline(points, ELECTRIC[3], maxf(1.0, width - 3.0))
		draw_polyline(points, ELECTRIC[4], maxf(1.0, width - 6.0))


func _draw_hit(age: int) -> void:
	var palette := ELECTRIC if _electric else FIRE
	if not _electric and age < 8:
		_draw_flame_spray(age)
	var shock_end := 10 if _electric else 13
	if age < shock_end:
		var radius := 6.0 + (55.0 if _electric else 43.0) * (1.0 - pow(1.0 - float(age) / shock_end, 2.0))
		var ring := PackedVector2Array()
		for index in 34:
			var angle := index * TAU / 34.0 + age * 0.04
			var oval := _heading * cos(angle) * 0.58 + _normal * sin(angle)
			var jitter := 1.0 + sin(index * 2.4) * 0.075
			ring.append((_contact + oval * radius * jitter).round())
		for index in 34:
			if age < 3 or (index * 17 + age) % 11 >= age - 2:
				var color: Color = palette[3 if age < 3 else 2 if age < 8 else 1]
				draw_line(ring[index], ring[(index + 1) % 34], palette[0], 5.0)
				draw_line(ring[index], ring[(index + 1) % 34], color, 2.0)
	if age < 5:
		var size := 18.0 - age * 3.0
		_diamond(_contact, size, palette[1])
		_diamond(_contact, size * 0.78, palette[2])
		_diamond(_contact, size * 0.55, palette[4] if age < 2 else palette[3])
		for angle in [0.0, 0.78, 1.57, 2.35]:
			var axis := _heading.rotated(angle)
			_segment(_contact - axis * size, _contact + axis * size * 1.9, palette[4 if age < 2 else 2], 2.0)
	for index in _sparks.size():
		var spark := _sparks[index]
		if age >= spark.z:
			continue
		var direction := Vector2.from_angle(spark.x)
		var travel := spark.y * (age + 0.6) * (1.0 - age * 0.021)
		var drop := Vector2.DOWN * age * age * 0.19 if not _electric else Vector2.ZERO
		var p := _contact + (direction + _heading * 0.25) * travel + drop
		var color: Color = palette[clampi(ceili((1.0 - age / spark.z) * 3.0), 0, 3)]
		if index % 3 == 0 and age < 9:
			_segment(p, p + direction * (spark.y * 1.5 - age * 0.15), color, 2.0 if index % 5 == 0 else 1.0)
		else:
			draw_rect(Rect2(p.round(), Vector2(2, 2) if index % 4 == 0 else Vector2.ONE), color)


func _draw_flame_spray(age: int) -> void:
	# 主燃烧团撞到卡边后向上、下散开。分开几条焰舌，给卡面留出可见区域。
	var stretch := sin((age + 1.0) / 9.0 * PI)
	var life := 1.0 - age / 8.0
	for index in 6:
		var spark := _sparks[index]
		var angle := -1.54 + index * 0.60
		var axis := _heading.rotated(angle)
		var perpendicular := axis.orthogonal()
		var length := (10.0 + spark.y * 7.5) * stretch + 9.0
		var base := _contact + axis * maxf(0.0, age - 2.0) * 3.2
		var bend := perpendicular * sin(age * 0.73 + index) * 8.0
		var tip := base + axis * length + bend
		_flame_tongue(base - axis * 2.0, tip, maxf(2.0, 7.0 * life), FIRE[0])
		_flame_tongue(base, base.lerp(tip, 0.83), maxf(1.5, 4.0 * life), FIRE[2] if age < 6 else FIRE[1])
		if age < 4:
			_segment(base.lerp(tip, 0.15), base.lerp(tip, 0.68), FIRE[3], 2.0)


func _flame_tongue(base: Vector2, tip: Vector2, width: float, color: Color) -> void:
	var normal := base.direction_to(tip).orthogonal()
	var center := base.lerp(tip, 0.42)
	draw_colored_polygon(PackedVector2Array([
		base.round(),
		(center + normal * width).round(),
		tip.round(),
		(center - normal * width).round(),
	]), color)


func _segment(from: Vector2, to: Vector2, color: Color, width: float) -> void:
	draw_line(from.round(), to.round(), color, width)


func _diamond(center: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for index in 4:
		points.append((center + Vector2.from_angle(index * PI / 2.0) * radius).round())
	draw_colored_polygon(points, color)
