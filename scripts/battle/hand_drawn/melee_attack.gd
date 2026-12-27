extends RefCounted

const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const A = preload("res://scripts/battle/hand_drawn/action_ink.gd")
const Arc = preload("res://scripts/battle/hand_drawn/melee_arc.gd")
const NAMES := ["断霞", "霜爪", "崩岳", "潮刃 3D"]
const TIDE := 3 # 潮刃由 Flight 中的三维视口绘制，保留前三款的存档编号
const LIFE := .51 # 最晚一块岩屑落下的命中后秒数
const F := [Color("171841"),Color("3961ea"),Color("46ecf6"),Color("f8ffff")] # 霜爪的深靛、钴、冰蓝和锋白
const H := [Color("3b2038"),Color("b43b34"),Color("ff9630"),Color("fff6b1")] # 熔锤的暗铁、铁锈和熔金

static func draw(c: CanvasItem, points: PackedVector2Array, progress: float, elapsed: float,
		impact_delay: float, style: int, _sequence: int) -> void:
	var h := elapsed-impact_delay
	if not points.is_empty() and elapsed >= 0 and h < LIFE:
		if style == 0:
			Arc.draw(c,points,progress,elapsed,impact_delay)
		else:
			var path := A.track(points)
			if style == 1:
				_claws(c,path,progress,elapsed,h)
			elif style == 2:
				_breaker(c,path,progress,elapsed,h)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


# 三钩错开翻腕，刀口先钩住再下拉。外爪的弧度和速度均不同。
static func _claws(c: CanvasItem, path: PackedVector2Array, p: float, t: float, h: float) -> void:
	var head := A.frame(path,p)
	var cast := A.ease(t/.105)
	if t < .16:
		c.draw_set_transform_matrix(A.frame(path,0))
		for i: int in 3:
			var pull := Ink.cubic(Vector2(8,-41+i*7),Vector2(-53,-54+i*11),Vector2(-62,25+i*6),Vector2(20,12+i*8))
			_rake(c,pull,11*(1-smoothstep(.06,.16,t)),smoothstep(.025,.16,t),cast)
	if h < .09:
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
		for i: int in 3:
			var trail := A.wave(path,p,.52-.07*i,19*(i-1),2.5,1.0-p*2.1)
			_rake(c,trail,8*cast*(1-smoothstep(0,.09,h)),smoothstep(0,.09,h),1)
		if h < 0:
			var stretch := .64 + .36*cast
			c.draw_set_transform_matrix(head*Transform2D(-.61+.68*p,Vector2(stretch,cast),0,Vector2.ZERO))
			for i: int in 3:
				var y := (i-1)*17.0
				var hook := Ink.cubic(Vector2(-56+i*6,y-30),Vector2(-12,y-26),Vector2(3-i*4,y-20),Vector2(-4*i,y+10))
				_rake(c,hook,21-i*2,0,1)
				Ink.stroke(c,hook,F[2],2,.16,.7,-12)
			Ink.glint(c,Vector2(-1,-6),Vector2(14,7),.86,F[3])
			return
	if h < 0: return
	c.draw_set_transform(path[-1],.59)
	for i: int in 3:
		var age := h - i*.036
		if age < 0 or age >= .31: continue
		var y := (i-1)*18.0
		var rake := Ink.cubic(Vector2(-84+i*9,y-16),Vector2(-41,y+23-i*7),Vector2(16,y-32+i*10),Vector2(69+i*3,y+19))
		var end := .52+.48*A.ease(age/.072)
		var dry := smoothstep(.082,.305,age)
		var r := 1.0-smoothstep(.052,.298,age)
		_rake(c,rake,(24-i*2)*r,dry,end)
		Ink.stroke(c,rake,F[2],3*r,dry+.09,end-.26,-14*r)
		Ink.stroke(c,rake,F[1],6*r,dry+.21,end-.31,12*r)
		Ink.glint(c,rake[roundi(end*32)],Vector2(27,13)*(1-smoothstep(.01,.138,age)),.32,F[3])
		for k: int in 6:
			var u := (age-k*.009)/(.265+.018*k)
			if u <= 0 or u >= 1: continue
			var sign_y := 1 if (i+k)%2 == 1 else -1
			var pos := rake[5+4*k] + Vector2(30+9*sin(k),sign_y*(17+22*absf(cos(k*2.2))))*A.ease(u)
			var size := Vector2(12-4*u,4+2*sin(k*4))*(1-smoothstep(.32,1,u))
			A.chip(c,pos,sign_y*(.56+u),size,F[1],F[3] if k%2 else F[2])


static func _rake(c: CanvasItem, spine: PackedVector2Array, width: float, start: float, end: float) -> void:
	Ink.stroke(c,spine,F[0],width,start,end,0,.36)
	Ink.stroke(c,spine,F[1],width*.75,start+.035,end,-width*.08,.48)
	Ink.stroke(c,spine,F[2],width*.49,start+.075,end,-width*.18,.32)
	Ink.stroke(c,spine,F[3],width*.27,start+.18,end,-width*.22,.64)
	Ink.stroke(c,spine,F[0],width*.22,start+.02,end-.37,width*.12)


# 锤面与箍圈分开上色，锤柄沿局部 -X 伸出。
static var _hammer := PackedVector2Array([Vector2(-27,-24),Vector2(-14,-32),Vector2(9,-32),Vector2(17,-24),
		Vector2(12,-14),Vector2(14,9),Vector2(20,13),Vector2(21,29),Vector2(-28,29),
		Vector2(-29,12),Vector2(-24,9),Vector2(-20,-13)])
static var _tusk := Ink.shape([-20,18, -19,7,-18,-5,-26,-19, -20,-17,-17,-15,-14,-10,
		-14,-22,-6,-22,-4,-29, 1,-16,-9,-14,-6,-3, -5,-7,-1,-9,0,-12,
		0,-2,-13,3,-11,17, -14,13,-16,10,-17,6, -17,10,-17,16,-20,18], 5)
static var _crag := PackedVector2Array([Vector2(-13,-5),Vector2(-5,-12),Vector2(9,-9),Vector2(8,-1),
		Vector2(13,3),Vector2(0,11),Vector2(-4,6),Vector2(-10,7)])
static var _facet := PackedVector2Array([Vector2(-12,-5),Vector2(-5,-11),Vector2(9,-9),Vector2(3,-3),Vector2(-2,1)])


static func _breaker(c: CanvasItem, path: PackedVector2Array, p: float, t: float, h: float) -> void:
	var lift := A.ease(t/.084)
	var swing := smoothstep(.51,1,p)
	if t < .17:
		c.draw_set_transform_matrix(A.frame(path,0))
		var back := Ink.arc(Vector2.ZERO,Vector2(27,42),.61,4.86,-.39)
		Ink.stroke(c,back,H[1],23,smoothstep(.012,.17,t),lift,0,.8)
		Ink.stroke(c,back,H[2],12,smoothstep(.027,.17,t),lift,6,.75)
		Ink.stroke(c,back,H[3],5,smoothstep(.034,.17,t),lift,8,.9)
	if h < .091:
		var chase := smoothstep(0,.091,h)
		var size := lift*(1-chase)
		var roll := -2.3+2.57*swing+.41*p
		var head := A.frame(path,p)
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
		var wake := A.wave(path,p,.48,24,3.2,-2.7*swing)
		Ink.stroke(c,wake,H[1],31*size,chase,1,0,.72)
		Ink.stroke(c,wake,H[2],21*size,chase,.95,4,.72)
		Ink.stroke(c,wake,H[3],4*size,chase,.87,10,.75)
		c.draw_set_transform_matrix(head*Transform2D(roll,Vector2.ONE*size,0,Vector2(0,-18*size)))
		var whirl := Ink.arc(Vector2(-40,0),Vector2(63,52),-2.24,.44)
		Ink.stroke(c,whirl,H[1],25*size,0,1,0,.78)
		Ink.stroke(c,whirl,H[2],11*size,.11,1,-7,.58)
		Ink.stroke(c,whirl,H[3],4*size,.39,1,-9)
		c.draw_line(Vector2(-57,0),Vector2.ZERO,H[0],10)
		c.draw_line(Vector2(-57,-2),Vector2.ZERO,H[2],3)
		for i: int in 4:
			var grip := Vector2(-57+5*i,4)
			c.draw_line(grip,grip+Vector2(4,-9),H[1],3)
		c.draw_colored_polygon(_hammer,H[0])
		A.stamp(c,_hammer,H[1],Vector2.ZERO,0,Vector2(.88,.9))
		A.stamp(c,_tusk,H[0],Vector2.ZERO)
		A.stamp(c,_tusk,H[2],Vector2(-2,0),0,Vector2(.77,.8))
		A.stamp(c,_tusk,H[0],Vector2(-5,1),0,Vector2(-.78,.89))
		A.stamp(c,_tusk,H[2],Vector2(-5,1),0,Vector2(-.67,.78))
		A.stamp(c,_crag,H[0],Vector2(-5,-4),-.7,Vector2(.85,1.27))
		A.stamp(c,_crag,H[2],Vector2(-5,-4),-.7,Vector2(.55,.91))
		A.stamp(c,_facet,H[3],Vector2(-5,-4),-.7,Vector2(.53,.84))
		c.draw_line(Vector2(-24,22),Vector2(17,22),H[2],9)
		c.draw_line(Vector2(-24,25),Vector2(17,25),H[3],3)
		for x: int in [-17,4,10]:
			c.draw_line(Vector2(x,17),Vector2(x-4,22),H[1],2)
		Ink.glint(c,Vector2(16,20),Vector2(19,14),.38,H[3])
	if h < 0: return
	c.draw_set_transform(path[-1],-.13)
	var shock := A.ease(h/.105)
	var fade := 1-smoothstep(.054,.29,h)
	for i: int in 9:
		var a := i*2.4+.19
		var ray := Vector2.from_angle(a)*(32+39*absf(cos(1.8*i)))*(.26+.74*shock)
		var crack := PackedVector2Array([Vector2.ZERO,ray*.41,ray*.59+ray.orthogonal()*.13,ray*.72,ray])
		Ink.stroke(c,crack,H[0],15*fade,0,1,0,-.84)
		Ink.stroke(c,crack,H[2],8*fade,0,.95,0,-.84)
		Ink.stroke(c,crack,H[3],4*fade,0,.78,0,-.9)
	var rim := Ink.arc(Vector2(0,9),Vector2(22+54*shock,8+13*shock),-.47,5.44)
	Ink.stroke(c,rim,H[1],20*fade,0,1,0,-.7)
	Ink.stroke(c,rim,H[2],12*fade,0,.93,3,-.65)
	Ink.stroke(c,rim,H[3],5*fade,.03,.72,5)
	Ink.glint(c,Vector2.ZERO,Vector2(66,57)*(1-smoothstep(.034,.145,h)),.24,H[3])
	for i: int in 17:
		var u := (h-(i%4)*.012)/(.31+.16*absf(sin(4.2*i)))
		if u < 0 or u >= 1: continue
		var vel := Vector2(sin(i*4.3)*(41+26*cos(i)), -16-56*absf(cos(i*1.7)))
		var pos := vel*A.ease(u)+Vector2.DOWN*93*u*u
		var r := (.24+.59*absf(sin(i*3.7)))*(1-smoothstep(.42,1,u))
		var rot := i+u*4.2
		var slab := Vector2(1.08+.25*sin(i),.65+.34*cos(i*4.1))*r
		A.stamp(c,_crag,H[0],pos,rot,slab)
		A.stamp(c,_crag,H[1],pos,rot,slab*.77)
		A.stamp(c,_facet,H[2],pos,rot,slab)
		if i%3 == 0: Ink.glint(c,pos,Vector2(7,11)*r,rot,H[3])

