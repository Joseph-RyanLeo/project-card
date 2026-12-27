extends Node3D

## 使用正式行动的封闭截面、断口和明暗材质。笔画坐标里 +Z 指向上方，100 个单位是一米。
const Basic = preload("res://scripts/battle/hand_drawn/basic_action_3d.gd")
const Beats = preload("beats.gd")
const JADE := [Color("046759"), Color("75f9c8"), Color("10d99b")]
const BREAKER = preload("breaker.gdshader")
const FOAM := [Color("345ac4"), Color("d7fbff"), Color("74b0f7")]
const SUN := [Color("f8831e"), Color("fff9c2"), Color("ffca55")]
var _jade := MeshInstance3D.new()
var _sea := MeshInstance3D.new()
var _foam := MeshInstance3D.new()
var _gold := MeshInstance3D.new()


func _ready() -> void:
	_configure(_jade, JADE)
	_configure(_sea, [])
	_configure(_foam, FOAM)
	_configure(_gold, SUN)


func _configure(part: MeshInstance3D, palette: Array) -> void:
	var paint := ShaderMaterial.new()
	paint.shader = BREAKER if part == _sea else Basic.INK
	for i: int in palette.size():
		paint.set_shader_parameter(["body_color", "edge_color", "fragment_color"][i], palette[i])
	part.material_override = paint
	part.rotation.x = -PI * .5
	part.scale = Vector3.ONE * .01
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)


func sample(t: float, density: float) -> void:
	for part: MeshInstance3D in [_jade, _sea, _foam, _gold]:
		part.material_override.set_shader_parameter("density", density)
		part.hide()
	var swipe := t - Beats.SWEEP
	var hit := t - Beats.BREAK
	if swipe >= 0 and swipe < .43:
		var blade := Basic.Brush.new()
		blade.contact = true
		_curl(blade, Beats.sweep_radius(t) * 100, 42, swipe/.43, -swipe * 9.8, .85, 1)
		_curl(blade, 83 + 134 * smoothstep(0,.32,swipe), 33, swipe/.43, .47-swipe * 7., .32, 0)
		_submit(_jade, blade)
	if t >= Beats.SURGE and hit < .12:
		_sea.material_override.set_shader_parameter("flow", 2.5*t)
		var water := Basic.Brush.new()
		water.contact = true
		# 第二圈始终落后于外圈，收口从中心向外沿传递。
		var age := smoothstep(Beats.SURGE, Beats.BREAK, t)
		var retreat := smoothstep(-.02,.12,hit)
		var turn := (t - Beats.SURGE) * 4.2
		var r := Beats.tide_radius(t) * 100.0
		var swell := .62 + .54 * age
		_curl(water, r, 52*swell, .26 + .73*retreat, -turn, swell, 1)
		if age > .035:
			_curl(water, .62*r, 33*swell, .38 + .61*retreat, .9-turn*1.28, .44, 0)
		_submit(_sea, water)
	if (swipe >= -.085 and swipe < .22) or (hit >= 0 and hit < .255):
		var white := Basic.Brush.new()
		white.contact = true
		if hit < 0:
			var u := (swipe+.085)/.305
			_arc(white, 120.0 + 82*u, 2.53-5.6*u, 2.43, 19.0, 54.0, u, 0, .73)
		else:
			var u := hit/.255
			_curl(white, 137 + 490*(1-pow(1-u,3)), 42, u, -.7-u*2.9, 1.55, 1)
		_submit(_foam, white)
	if t >= Beats.FALL and t < Beats.fall_time(1) + .56:
		var burst := Basic.Brush.new()
		burst.contact = true
		for n: int in Beats.STRIKES.size():
			var u := (t - Beats.fall_time(n)) / .56
			if u < 0 or u >= 1: continue
			var at: Vector3 = Beats.STONES[Beats.STRIKES[n]]
			var origin := Vector3(at.x, -at.z, 0) * 100.0
			for j: int in 5:
				_arc(burst, 42 + (186 + 22*cos(j*7.3))*(1-pow(1-u,3)), j*1.26-u*2.1, 1.48-.32*sin(j), 15,
						16+16*sin(u*5+j), u, j%2, j, origin)
		_submit(_gold, burst)


func _submit(part: MeshInstance3D, brush: Basic.Brush) -> void:
	if brush.indices.is_empty(): return
	part.mesh = brush.finish()
	part.show()


func _curl(brush: Basic.Brush, r: float, w: float, u: float, turn: float, crest: float, role: int) -> void:
	# 三道长短不同的浪肩。上一笔的尾端向内折，下一笔翻起时能看到浪背。
	for j: int in 3:
		var start: float = [0., 2.17, 4.72][j] + turn
		var span: float = [2.14, 2.91, 2.52][j]
		var h := (26. + 13. * sin(j*2.0+turn)) * crest
		_arc(brush, r, start, span, w, h, u, role, j + turn)
		_arc(brush, r+w*.83, start-.34, span*.66, w*.19, h+13*crest, u, 2, j+turn+.5)
		_arc(brush, r-w*.54, start-.75, span*.46, w*.28, h+20*crest, u, 1, j+turn-.69)


func _arc(brush: Basic.Brush, r: float, start: float, span: float, width: float, height: float,
		u: float, role: int, phase: float, at := Vector3.ZERO) -> void:
	var path := PackedVector3Array()
	var count := clampi(ceili(span*22.0), 16, 66) # 固定每笔的截面数，扩张时断口不会跳格
	for i: int in count+1:
		var p := float(i)/count
		var a := start - p*span
		var curl := smoothstep(.78,1.0,p)
		var shoulder := sin(PI * p) * sin(8.5*p + phase)
		var radius := r * (.78+.24*smoothstep(0,.70,p)) + width*(.21*shoulder-.46*curl)
		var lift := height * (.88 + .55*shoulder + .57*curl) + width*.24*sin(a*4.0)
		path.append(at + Vector3(cos(a)*radius, sin(a)*radius, maxf(3.2, lift)))
	brush.stroke(path, width, role, u, .60 + .15*sin(phase))
