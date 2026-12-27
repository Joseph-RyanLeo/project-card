extends MultiMeshInstance3D

## 用一批带棱面的立体碎片画靶石、凌空的火种、喷溅和落柱。轨迹全部按绝对时间求值。
const Beats = preload("beats.gd")
const WHITE := Color("fffcea")
const ICE := Color("a6faff")
const JADE := Color("48ffc1")
const FIRE := Color("ff5920")
const GOLD := Color("ffbd37")
const ROSE := Color("ff4054")
const UP := Vector3.UP
const CAPACITY := 1800 # 包含静态靶石、背景余烬和同一拍的所有裂片
var _seeds: Array[Vector4] = []
var count := 0


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 70211 # 固定撒点以便逐帧重播
	for i: int in 512:
		_seeds.append(Vector4(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = _gem()
	multimesh.instance_count = CAPACITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _gem() -> ArrayMesh:
	# 一端收得急、另一端留长锋。正反两组面分色，碎片飞转时亮面会换边。
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j: int in 6:
		var a := _radial(TAU*j/6)*.5 - UP*.17
		var b := _radial(TAU*(j+1)/6)*.5 - UP*.17
		for side: int in [-1,1]:
			var shade := (.74 + .26*cos(j*1.04 - .83)) * (.71 if side < 0 else 1.0)
			tool.set_color(Color(shade,shade,shade))
			tool.add_vertex(a)
			tool.add_vertex(b)
			tool.set_color(Color.WHITE if side > 0 else Color("8e91af"))
			tool.add_vertex(UP * side * .5)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	tool.set_material(paint)
	return tool.commit()


func _radial(angle: float) -> Vector3:
	return Vector3(cos(angle), 0, sin(angle))


func _piece(at: Vector3, axis: Vector3, length: float, width: float, tint: Color, roll := 0.) -> void:
	if width < .003 or length < .003: return
	var frame := Basis(Quaternion(UP, axis.normalized())) * Basis(UP,roll)
	multimesh.set_instance_transform(count, Transform3D(frame.scaled_local(Vector3(width,length,width)), at))
	multimesh.set_instance_color(count, tint)
	count += 1


func sample(t: float) -> void:
	count = 0
	_dust(t)
	_orbit(t)
	for i: int in Beats.STONES.size():
		_target(t, i)
	var sweep := t - Beats.SWEEP
	var hit := t - Beats.BREAK
	if sweep >= 0 and sweep < .61:
		_spray(Vector3.ZERO, sweep/.61, 4.83, JADE, 105, .88)
	if t >= Beats.SURGE and hit < .34:
		_surf(t)
	if hit >= 0 and hit < .62:
		_spray(Vector3.ZERO, hit/.62, 6.24, ICE, 264, 2.0)
	for n: int in Beats.STRIKES.size():
		var age := t - Beats.fall_time(n)
		if age >= -.32 and age < 1.09:
			_column(Beats.STONES[Beats.STRIKES[n]], age, n)
	multimesh.visible_instance_count = count


func _dust(t: float) -> void:
	for i: int in 230:
		var s := _seeds[i]
		var life := fposmod(s.z + t / Beats.LOOP, 1.)
		var at := _radial(s.x * TAU) * (1.26 + s.y * 7.7) + UP * (life * 1.48)
		var w := (.017 + s.w * .030) * sin(life * PI)
		_piece(at, UP, w*1.55, w, Color("75b7e1") if i%3 else Color("ffac51"))
	# 远处留一圈暗晶体，衬出浪尖和相机转动的视差。
	for i: int in 38:
		var s := _seeds[240+i]
		var d := _radial(i*2.4)
		var h := .16 + s.z*s.z*.86
		_piece(d*(5.33+2.24*s.x) + UP*(h*.49), UP+d*(s.w-.44), h,
				.065+.18*s.y, Color("121832").lerp(Color("293c63"),s.y), s.z*TAU)


func _orbit(t: float) -> void:
	for i: int in 3:
		var at := Beats.ember(t, i)
		var hot := .82 + .18 * cos(28.0*TAU*t/Beats.LOOP+i)
		_piece(at, UP, .33*hot, .28*hot, Color("ffe67d"))
		for j: int in 34:
			var s := _seeds[320+i*38+j]
			var life := fposmod(s.y + 19*t/Beats.LOOP,1.)
			var p := Beats.ember(t - .29 * life, i)
			p += _radial(s.w * TAU)*(.04+.19*life) + UP*(s.z-.42)*(.19+life*.50)
			var axis := UP*.27 + Vector3(-p.z,0,p.x)
			var width := (.031+.164*s.x) * (1.-life)
			_piece(p, axis, width*3.0,width, Color("ffcc62").lerp(FIRE, minf(1,life*4.)).lerp(Color("651c38"),life))


func _target(t: float, i: int) -> void:
	var at: Vector3 = Beats.STONES[i]
	var sweep := t - Beats.sweep_contact(i)
	var hit := t - Beats.BREAK - .014 * (i % 3)
	var n := Beats.STRIKES.find(i)
	var gold := t - Beats.fall_time(n) if n >= 0 else -1.0
	var shock := maxf(Beats.after(sweep,.16)*.48, maxf(Beats.after(hit,.28), Beats.after(gold,.36)))
	var d := at.normalized()
	var phase := t*TAU/Beats.LOOP*2 + 13.1*i
	var center := at + UP*(.61 + .07*cos(phase)) + (d*.27 + UP*.37)*shock
	var color := Color("513674").lerp(WHITE,shock)
	var core := Color("fe4657").lerp(WHITE,shock)
	_piece(at, UP,.32,.85, Color("172031"))
	_piece(at+UP*.079,UP,.17,.63, Color("ae7648"))
	_piece(at+UP*.12,UP,.15,.59, Color("312949"))
	_piece(center, UP+d*shock,.93,.47, color, phase*.5)
	_piece(center-UP*.095, UP+d*shock, .36,.48, Color("bc7446").lerp(WHITE,shock),phase*.5)
	_piece(center-UP*.067, UP+d*shock, .27,.51, core,phase*.5)
	_piece(center+UP*.57,UP,.14,.082,core)
	# 顶端包金，亮缝与根部铜环错开，避免远看成单色棱锥。
	_piece(center+UP*.324, UP+d*shock,.28,.137,Color("ffbb69"),phase*.5)
	_piece(center-UP*.219, UP+d*shock,.21,.40,Color("e0a14b"),phase*.5)
	for s: int in [-1,1]:
		var tangent := Vector3(-d.z,0,d.x)*float(s)
		_piece(center+tangent*.27-UP*.12, UP+tangent*.55,.51,.11,core)
	if hit >= 0 and hit < .34:
		var u := hit/.34
		var h := (.34 + 1.26 * (1.-u)) * (1.12 + .32*(i%4))
		var tint := WHITE.lerp(ROSE, smoothstep(0,.085,hit)).lerp(Color("8e2b5f"),u)
		_piece(at+UP*(h*.51 + u*1.6),UP,h,(1.-u)*.42,tint)
		for j: int in 7:
			var dir := _radial(j*2.4)*(.19+.47*u) + UP
			_piece(at + dir*(.37+u*1.75),dir,(1.-u)*1.18,(1.-u)*.18,tint)


func _surf(t: float) -> void:
	var radius := Beats.tide_radius(t)
	var exit := 1. - smoothstep(Beats.BREAK, Beats.BREAK+.34,t)
	var lift := smoothstep(Beats.SURGE+.10, Beats.BREAK,t)
	for i: int in 160:
		var s := _seeds[i]
		var a := TAU*s.x + 2.5*t
		var life := fposmod(t*2.6+s.y,1.)
		var d := _radial(a)
		var v := Vector3(-d.z,0,d.x)
		var h := (s.w*.95+.14) * sin(PI*life)*lift
		var p := d*(radius*(.91+.14*s.z)+.34*life) + UP*(.13+h)
		var size := (.042 + .093*s.z)*exit*(1.0-life)*lift
		_piece(p,v + d*.3 + UP*(.4-life)*2.4,size*3.5,size,ICE if i%3 else Color("328bff"))


func _spray(at: Vector3, u: float, reach: float, tint: Color, amount: int, height: float) -> void:
	# 短亮锋先走，余片抛起再下落。离开浪面之后只受重力，不跟母体一起缩回。
	for i: int in amount:
		var s := _seeds[i + (181 if at.x > 0.0 else 0)]
		var life := (u - .13 * s.y) / (.41 + .46 * s.z)
		if life < 0 or life >= 1: continue
		var d := _radial(s.x * TAU)
		var rim := i % 4 == 0
		var radius := (1.-pow(1.-life,3.)) * (.64 + s.w * .57)
		var h := 4.0*life*(1.0-life)*height*s.z
		var pos := at + d*(.34+radius*reach) + UP*(.14+h)
		var dir := d + UP*(.42-life)*s.z*1.34
		var w := (.025+.11*s.w) * (1.-life)
		var length := w * (2.3 + (13. if rim else 4.) * (1.-life))
		_piece(pos,dir,length,w,WHITE.lerp(tint,smoothstep(.01,.28,life)), s.x*7. + life*PI)


func _column(at: Vector3, age: float, n: int) -> void:
	if age < 0:
		# 预告时几道短线先逆向抬起，给金柱下落留出方向反差。
		for j: int in 15:
			var s := _seeds[44*n+j]
			var v := (age + .32 - .083*s.y) / .22
			if v <= 0 or v >= 1: continue
			var p := at + _radial(TAU*s.x)*(.28+.52*s.z) + UP*v*(.78+2.*s.w)
			_piece(p,UP,.36+.41*s.y,.041*sin(PI*v),WHITE)
		var fall := 1.-smoothstep(-.32,0,age)
		_piece(at+UP*(5.+fall*5.),UP,10,.18*(1.-fall),GOLD)
		for j: int in 12:
			var v := _radial(TAU*j/12 + fall)
			_piece(at+v*(.65+fall*.80)+UP*.13, v, .23,.058,Color("ffa54b"))
		return
	var beam := Beats.after(age,.32)
	# 一束短白芯穿过多根先后熄灭的金线，侧锋径向让开。
	_piece(at+UP*4.65,UP,11,.53*beam*beam,WHITE)
	for j: int in 22:
		var s := _seeds[400+j+n*22]
		var fade := Beats.after(age,.12+.40*s.z)
		var axis := _radial(s.x*TAU)
		var offset := axis * (.07 + .34*s.y + age*.75)
		var y := 2.3 + s.z * 1.65 + age*(5.0 - 8.*s.w)
		_piece(at+offset+UP*y,UP+axis*(.05*s.w), y*2.1,
				(.032 + .12*s.w)*fade, GOLD.lerp(WHITE,s.w))
	_spray(at,age/1.09,3.26,GOLD,167,3.0)
	for j: int in 42:
		var s := _seeds[n*50+j]
		var u := age/(.35+.60*s.w)
		if u > 1: continue
		var d := _radial(s.x*TAU)
		var pos := at+d*(.18+u*(1.45+s.y)) + UP*(.16+4*u*(1-u)*(.42+s.z*1.28))
		var dir := d*(.62+u) + UP*(1.64-u*2.3)
		var width := (.09+.41*s.y)*(1.-u)
		var color := WHITE.lerp(GOLD,smoothstep(0,.18,u)).lerp(Color("a64e39"),smoothstep(.26,.90,u))
		_piece(pos,dir,width*(1.4+5.5*beam),width,color, u*TAU)
