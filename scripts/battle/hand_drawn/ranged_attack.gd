extends RefCounted

const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const A = preload("res://scripts/battle/hand_drawn/action_ink.gd")
const NAMES := ["穿杨", "掠隼", "燧发", "弦羽 3D"]
const LIFE := .54 # 命中后散羽与硝烟的留场秒数
const G := [Color("581d34"),Color("e45620"),Color("ffc437"),Color("fffbd6")] # 琥珀色箭簇
const B := [Color("151b52"),Color("315bcc"),Color("43dbff"),Color("ebffff")] # 隼羽的青蓝层次
const S := [Color("38243c"),Color("9b4451"),Color("ff7732"),Color("ffedaf")] # 烟尘与火药

static func draw(c: CanvasItem, points: PackedVector2Array, progress: float, elapsed: float,
		impact_delay: float, style: int, _sequence: int) -> void:
	var h := elapsed-impact_delay
	if not points.is_empty() and elapsed >= 0 and h < LIFE:
		var path := A.track(points)
		match style:
			0: _pierce(c,path,progress,elapsed,h)
			1: _falcon(c,path,progress,elapsed,h)
			2: _shot(c,path,progress,elapsed,h)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


# 裂翼式箭镞。弓臂受力回弹时弦先甩过中线，贯穿后箭羽向来路翻飞。
static var _point := Ink.shape([4,0, -11,-1,-19,-12,-39,-12, -30,-9,-27,-6,-24,-4,
		-33,-4,-41,-3,-49,0, -37,1,-28,4,-22,4, -28,9,-35,11,-40,11,
		-25,16,-12,4,4,0], 7)

static func _pierce(c: CanvasItem, path: PackedVector2Array, p: float, t: float, h: float) -> void:
	if t < .165:
		c.draw_set_transform_matrix(A.frame(path,0))
		var release := A.ease(t/.087)
		var k := 1-smoothstep(.05,.165,t)
		var bow := Ink.cubic(Vector2(-23,-53),Vector2(21,-43),Vector2(32,22),Vector2(-16,56))
		Ink.stroke(c,bow,G[0],15*k)
		Ink.stroke(c,bow,G[2],10*k,0,.98,-2)
		Ink.stroke(c,bow,G[3],4*k,.05,.84,-4)
		for side: int in [-1,1]:
			var pos := Vector2(-31+56*release,0)
			var string := Ink.cubic(bow[0 if side < 0 else -1],Vector2(-14,37*side),pos+Vector2(7,13*side),pos)
			Ink.stroke(c,string,G[2],4*k)
			Ink.stroke(c,string,G[3],2*k)
		Ink.glint(c,Vector2(-31+56*release,0),Vector2(34,20)*k,-.23,G[3])
	if h < .115:
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
		var pull := smoothstep(0,.115,h)
		var start := maxf(0,p-.61)+pull*.61
		Ink.stroke(c,path,G[1],12,start,p,0,.84)
		Ink.stroke(c,path,G[2],7,start+.015,p,0,.78)
		Ink.stroke(c,path,G[3],3,start+.06,p)
		for i: int in 2:
			var braid := A.wave(path,p,.48,15,7.8,PI*i-t*14)
			Ink.stroke(c,braid,G[2],3,pull,1)
			Ink.stroke(c,braid,G[3],1.6,pull+.21,1)
		var hand := A.frame(path,p)
		var reach := A.ease(h/.122)
		var size := (.32+.68*A.ease(t/.078))*(1-pull)
		c.draw_set_transform_matrix(hand*Transform2D(0,Vector2.ONE*size,0,Vector2(93*reach,0)))
		c.draw_line(Vector2(-75,0),Vector2(-11,0),G[0],7)
		c.draw_line(Vector2(-75,-1),Vector2(-11,-1),G[2],3)
		for side: int in [-1,1]:
			A.feather(c,Vector2(-48,0),PI-.35*side,Vector2(.63,side*.55),G)
		c.draw_colored_polygon(_point,G[0])
		A.stamp(c,_point,G[2],Vector2(1,0),0,Vector2(.95,.77))
		A.stamp(c,_point,G[3],Vector2(2,-1),0,Vector2(.93,.36))
		Ink.glint(c,Vector2(-11,-2),Vector2(22,9),-.06,G[3])
	if h < 0: return
	c.draw_set_transform_matrix(A.frame(path,1))
	var pop := A.ease(h/.114)
	var dry := smoothstep(.045,.26,h)
	var spear := Ink.cubic(Vector2(-94,-6),Vector2(-30,4),Vector2(34,-5),Vector2(105,6))
	Ink.stroke(c,spear,G[1],25*(1-dry),dry,.6+.4*pop,0,.48)
	Ink.stroke(c,spear,G[2],16*(1-dry),dry,.6+.4*pop,-2)
	Ink.stroke(c,spear,G[3],9*(1-dry),dry,.6+.4*pop,-4)
	for side: int in [-1,1]:
		var wall := Ink.cubic(Vector2(-23,side*57),Vector2(18,side*33),Vector2(13,side*7),Vector2(3,0))
		Ink.stroke(c,wall,G[1],18*(1-dry),0,1-dry)
		Ink.stroke(c,wall,G[2],11*(1-dry),0,1-dry,3*side)
		Ink.stroke(c,wall,G[3],5*(1-dry),0,1-dry,4*side)
	Ink.glint(c,Vector2.ZERO,Vector2(68,34)*(1-dry),.05,G[3])
	for i: int in 13:
		var u := (h-.007*(i%4))/(.21+.16*absf(sin(i*1.9)))
		if u < 0 or u >= 1: continue
		var angle := (1.82+.99*absf(sin(i*3.8)))*(1 if i%2 else -1)
		var pos := Vector2.from_angle(angle)*(41+36*absf(cos(i*1.4)))*A.ease(u)
		A.chip(c,pos,angle+u*.72,Vector2(17-6*u,3+i%4)*(1-smoothstep(.12,1,u)),G[1],G[2] if i%3 else G[3])


# 双翼折起俯冲，到接触帧从肩部猛然张开。远侧翼先拍、先脱羽。
static var _beak := Ink.shape([-43,4, -27,2,-19,-1,-25,-12, -17,-11,-12,-5,-9,-7,
		3,-16,14,-6,16,2, 11,-1,8,0,6,4, 0,12,-16,13,-24,8,
		-20,8,-17,7,-16,6, -26,4,-37,10,-43,4], 6)

static func _falcon(c: CanvasItem, path: PackedVector2Array, p: float, t: float, h: float) -> void:
	if t < .185:
		c.draw_set_transform_matrix(A.frame(path,0))
		for i: int in 5:
			var a := i*1.21+1
			var wing := Ink.arc(Vector2.ZERO,Vector2(31+i*3,24+i*4),a,a+2.47,.39)
			var from := smoothstep(.012,.185,t)
			Ink.stroke(c,wing,B[1],14*(1-from),from,A.ease(t/.08),0,.58)
			Ink.stroke(c,wing,B[2],6*(1-from),from,A.ease(t/.08),4,.83)
	if h < .122:
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
		for i: int in 3:
			var wake := A.wave(path,p,.56-.08*i,17*(i-1),4.8,-12*t)
			var chase := smoothstep(.0,.122,h)
			Ink.stroke(c,wake,B[1],11*(1-chase),chase,1,0,.63)
			Ink.stroke(c,wake,B[2],5*(1-chase),chase,1,-2)
	var head := A.frame(path,p)
	var spread := A.ease(h/.105)
	var vanish := smoothstep(.08,.27,h)
	var wings := (.15+.85*A.ease(t/.088))*(1-vanish)
	if wings > .008:
		c.draw_set_transform_matrix(head*Transform2D(.18*sin(15*t),Vector2.ONE*wings,0,Vector2(17*spread,0)))
		for side: int in [-1,1]:
			var flap := .76+.42*sin(t*25+side*.33)-.42*smoothstep(.6,.98,p)
			for i: int in 6:
				var angle := PI+side*(.16*i+flap+spread*.89)
				var pivot := Vector2(-16+i*2,side*(i+1))
				var size := Vector2(.65+.082*i+.21*spread,-side*(.79+.55*spread))
				A.feather(c,pivot,angle,size,B)
		c.draw_colored_polygon(_beak,B[0])
		A.stamp(c,_beak,B[2],Vector2(1,-1),0,Vector2(.95,.76))
		A.stamp(c,_beak,B[3],Vector2(1,-3),0,Vector2(.68,.38))
		c.draw_line(Vector2(-8,-4),Vector2(3,-2),B[0],3)
		Ink.glint(c,Vector2(2,-3),Vector2(10,6),.2,B[3])
	if h < 0: return
	c.draw_set_transform_matrix(head)
	for i: int in 11:
		var u := (h-.006*i)/(.32+.14*absf(cos(i*1.32)))
		if u <= 0 or u >= 1: continue
		var a := (1.1+i*.18)*(1 if i%2 else -1)
		var pos := Vector2.from_angle(a)*A.ease(u)*(35+i*2.3)+Vector2(15*u,sin(i+6*u)*12*u)
		var r := (.25+.19*absf(cos(i*2)))*smoothstep(0,.24,u)*(1-smoothstep(.52,1,u))
		A.feather(c,pos,a+u*1.9,Vector2(r,r*1.4*cos(6*u+i)),B)
		Ink.glint(c,pos,Vector2(16,26)*r,a,B[3])
	var wind := Ink.cubic(Vector2(-42,-64),Vector2(52,-29),Vector2(36,26),Vector2(-29,74))
	Ink.stroke(c,wind,B[2],14*(1-vanish),vanish,.55+.45*spread,-8,-.35)
	Ink.stroke(c,wind,B[3],7*(1-vanish),vanish,.55+.45*spread,-11)
	Ink.glint(c,Vector2(13,0),Vector2(49,27)*(1-smoothstep(0,.16,h)),.32,B[3])


# 卷曲的硝烟以轮廓内的反向小卷形成空隙；外焰抢先扩张，烟头滞后上飘。
static var _smoke := Ink.shape([-26,8, -12,8,-19,-10,-8,-9, -9,-21,8,-24,11,-14,
		22,-18,27,-5,20,1, 27,9,15,17,10,10, 17,10,16,1,11,1,
		15,6,9,9,5,6, 6,19,-10,18,-13,11, -9,13,-6,10,-6,8,
		-11,13,-16,10,-26,8], 7)
static var _blow := Ink.shape([-15,4, 6,-1,13,-8,25,-30, 24,-19,21,-14,19,-11,
		38,-17,39,-10,66,-17, 52,-9,45,-9,38,-4, 47,0,63,1,80,0,
		53,11,32,5,21,12, 27,13,32,18,34,23, 22,17,11,18,-15,4], 7)

static func _shot(c: CanvasItem, path: PackedVector2Array, p: float, t: float, h: float) -> void:
	if t < .195:
		c.draw_set_transform_matrix(A.frame(path,0))
		var r := (.27+.73*A.ease(t/.042))*(1-smoothstep(.042,.195,t))
		A.stamp(c,_blow,S[1],Vector2.ZERO,0,Vector2.ONE*r)
		A.stamp(c,_blow,S[2],Vector2.ZERO,.06,Vector2(.93,.75)*r)
		A.stamp(c,_blow,S[3],Vector2.ZERO,.09,Vector2(.81,.52)*r)
		for i: int in 7:
			var d := Vector2.from_angle(1.83+i*.45)
			A.chip(c,d*49*A.ease(t/.17),d.angle(),Vector2(14,5)*r,S[2],S[3])
	if h < .093:
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
		var chase := smoothstep(0,.093,h)
		var start := maxf(p-.43,0)+.43*chase
		Ink.stroke(c,path,S[0],18,start,p,0,.86)
		Ink.stroke(c,path,S[2],11,start,p,-2,.89)
		Ink.stroke(c,path,S[3],6,start,p,-3,.87)
		for k: int in 6:
			var v := p-.08*k-.11
			if v < 0: continue
			var smoke := A.frame(path,v)
			var pos := smoke.origin+smoke.y*sin(k*3.67+9*t)*k*1.8
			A.stamp(c,_smoke,S[0],pos,smoke.get_rotation(),Vector2.ONE*(.48-.06*k)*(1-chase))
		if h < 0:
			c.draw_set_transform_matrix(A.frame(path,p))
			A.stamp(c,_blow,S[2],Vector2.ZERO,PI,Vector2(.71,.59))
			A.stamp(c,_blow,S[3],Vector2.ZERO,PI,Vector2(.59,.32))
			Ink.glint(c,Vector2.ZERO,Vector2(29,16),-.19,S[3])
	if h < 0: return
	c.draw_set_transform(path[-1],0)
	for i: int in 9:
		var u := (h-i*.007)/(.31+.16*absf(sin(i*2.61)))
		if u <= 0 or u >= 1: continue
		var a := i*2.39
		var pos := Vector2.from_angle(a)*A.ease(u)*(24+21*absf(cos(i)))-Vector2(0,29*u*u)
		var r := (.55+.56*absf(sin(i*2.4)))*A.ease(u*3)*(1-smoothstep(.36,1,u))
		A.stamp(c,_smoke,S[0],pos,a+u,Vector2.ONE*r)
		A.stamp(c,_smoke,S[1],pos-Vector2(2,2)*r,a+u,Vector2(.81,.72)*r)
		A.stamp(c,_smoke,S[2],pos*.89,a+u,Vector2.ONE*r*(1-smoothstep(.18,.64,u)))
	for i: int in 15:
		var angle := i*2.4+.1
		var u := h/(.21+.19*absf(sin(i*3.82)))
		if u >= 1: continue
		var d := Vector2.from_angle(angle)
		var pos := d*(34+47*absf(cos(i*2.5)))*A.ease(u)+Vector2.DOWN*27*u*u
		var width := 1-smoothstep(.26,1,u)
		A.chip(c,pos,angle+u,Vector2(17,5)*width,S[2],S[3])
		if i < 5:
			var flash := 1-smoothstep(.036,.195,h)
			A.stamp(c,_blow,S[2],Vector2.ZERO,angle,Vector2(.54+.37*A.ease(h/.083),.93)*flash)
			A.stamp(c,_blow,S[3],Vector2.ZERO,angle,Vector2(.61,.59)*flash)
	Ink.glint(c,Vector2.ZERO,Vector2(65,49)*(1-smoothstep(.011,.165,h)),.34,S[3])

