extends RefCounted

const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const A = preload("res://scripts/battle/hand_drawn/action_ink.gd")
const NAMES := ["龙鳞", "岩垒", "冰棱", "扣盾 3D"]
const LIFE := .61 # 命中后收盾、碎岩或冰屑退场的最长战斗秒数
const D := [Color("11334d"),Color("047f89"),Color("2ddfc3"),Color("ffeaa0")] # 龙鳞的铜青暗面和鎏金边
const R := [Color("3f2632"),Color("99513f"),Color("ef9b4c"),Color("ffe69c")] # 岩垒的褐铁与琥珀
const I := [Color("252579"),Color("546bea"),Color("67dfff"),Color("f7ffff")] # 冰棱的深蓝、折射面与白刃

static func draw(c: CanvasItem, points: PackedVector2Array, progress: float, elapsed: float,
		impact_delay: float, style: int, _sequence: int) -> void:
	var h := elapsed-impact_delay
	if not points.is_empty() and elapsed >= 0 and h < LIFE:
		var path := A.track(points)
		match style:
			0: _mail(c,path,progress,elapsed,h)
			1: _rampart(c,path,progress,elapsed,h)
			2: _ice(c,path,progress,elapsed,h)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


# 逐片咬合的鳞甲，中央脊线在收拢完成后从下往上掠亮。
static var _scale := Ink.shape([0,-15, 5,-11,11,-9,18,-10, 17,5,6,9,0,18,
		-7,8,-16,7,-18,-10, -11,-9,-4,-11,0,-15], 7)
static var _light := Ink.shape([0,-12, 4,-9,9,-8,15,-8, 11,-3,4,-1,0,12,
		-1,5,-2,2,-5,-1, -3,-2,0,-7,0,-12], 6)
static var _trim := Ink.shape([-16,-7, -10,-6,-5,-6,0,-12, 5,-7,10,-5,16,-7,
		11,-3,3,-4,0,2, -2,-4,-10,-3,-16,-7], 6)

static func _plate(c: CanvasItem, pos: Vector2, angle: float, size: Vector2, flash := false) -> void:
	A.stamp(c,_scale,D[0],pos,angle,size)
	A.stamp(c,_scale,D[1],pos,angle,size*Vector2(.88,.82))
	A.stamp(c,_light,D[2] if not flash else D[3],pos,angle,size)
	A.stamp(c,_trim,D[3] if flash else D[2],pos,angle,size)
	A.stamp(c,_trim,D[3],pos,angle,size*Vector2(.94,.59))


static func _mail(c: CanvasItem, path: PackedVector2Array, p: float, t: float, h: float) -> void:
	if t < .165:
		c.draw_set_transform(path[0],t*4)
		var open := A.ease(t/.07)
		var close := smoothstep(.031,.165,t)
		for i: int in 5:
			var a := i*TAU/5
			var pos := Vector2.from_angle(a)*35*(1-close)
			_plate(c,pos,a+1.57,Vector2(.62,.93)*open*(1-close),i%2 == 0)
	if h < .143:
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
		var chase := smoothstep(0,.143,h)
		var spine := A.wave(path,p,.63,18,6.9,-17*t)
		Ink.stroke(c,spine,D[0],24*(1-chase),chase,1,0,.72)
		Ink.stroke(c,spine,D[2],4*(1-chase),chase,1,-11,.69)
		Ink.stroke(c,spine,D[3],2*(1-chase),chase,1,12,.69)
		for i: int in 7:
			var j := 2+5*i
			var a := (spine[j]-spine[j-1]).angle()-PI*.5
			var k := (.29+.119*i)*(1-chase)
			_plate(c,spine[j],a,Vector2(k,k*.91),i == 6)
	if h < 0: return
	c.draw_set_transform(path[-1],0)
	var expand := A.ease(h/.16)
	var fold := smoothstep(.29,.557,h)
	for side: int in [-1,1]:
		# 盾缘在肩部外张，中央保留卡面。
		var rim := Ink.cubic(Vector2(0,-42),Vector2(50*side,-9),Vector2(51*side,-49),Vector2(43*side,-15),16)
		rim.append_array(Ink.cubic(rim[-1],Vector2(43*side,19),Vector2(21*side,30),Vector2(0,52),24).slice(1))
		Ink.stroke(c,rim,D[0],13*(1-fold),fold,expand)
		Ink.stroke(c,rim,D[2],9*(1-fold),fold,expand,-side)
		Ink.stroke(c,rim,D[3],5*(1-fold),fold,expand,-3*side)
		for row: int in 4:
			var u := (h-row*.032)/.485
			if u < 0 or u >= 1: continue
			var close := A.ease(u*3.6)
			var retreat := smoothstep(.59,1,u)
			var x := 27-row*5+(1-close)*31
			var at := Vector2(side*x, -19+row*15+21*(1-close)-18*retreat)
			var size := (.31+.69*close)*(1-retreat)
			_plate(c,at,side*(.26+.77*(1-close)),Vector2(side*.86,1.02)*size,absf(h-.3+row*.027)<.034)
	var lock := A.ease((h-.061)/.118)
	var size := lock*(1-smoothstep(.31,.54,h))
	_plate(c,Vector2(0,-7-16*(1-lock)),0,Vector2(1.57,1.91)*size,h>.206 and h<.27)
	Ink.glint(c,Vector2(0,44-85*smoothstep(.145,.376,h)),Vector2(34,15)*size,.07,D[3])


# 斜切岩柱从地表逐段挤出。石缝的琥珀色先于柱身熄灭。
static var _stone := PackedVector2Array([Vector2(-13,3),Vector2(-15,-27),Vector2(-10,-32),Vector2(-15,-34),
		Vector2(-17,-58),Vector2(-7,-73),Vector2(11,-65),Vector2(15,-37),Vector2(13,-32),
		Vector2(17,-23),Vector2(12,0)])
static var _face := PackedVector2Array([Vector2(-12,0),Vector2(-13,-27),Vector2(-4,-34),Vector2(-14,-36),
		Vector2(-15,-56),Vector2(0,-47),Vector2(2,-19),Vector2(-4,-22),Vector2(1,-13),Vector2(0,0)])
static var _top := PackedVector2Array([Vector2(-15,-58),Vector2(-6,-70),Vector2(10,-64),Vector2(0,-49)])
static var _nick := PackedVector2Array([Vector2(-14,-57),Vector2(0,-49),Vector2(10,-64),Vector2(2,-46),Vector2(1,-31),Vector2(-2,-46)])
static var _dust := Ink.shape([-32,1, -19,0,-20,-10,-11,-8, -11,-21,7,-19,6,-11,
		2,-15,-2,-11,-1,-7, 6,-13,13,-11,15,-5, 23,-8,24,1,32,1,
		19,4,2,3,-5,2, -1,1,1,0,2,-2, -9,3,-21,3,-32,1], 7)

static func _rock(c: CanvasItem, pos: Vector2, a: float, size: Vector2, bright: bool) -> void:
	A.stamp(c,_stone,R[0],pos,a,size)
	A.stamp(c,_face,R[1],pos,a,size)
	A.stamp(c,_top,R[3] if bright else R[2],pos,a,size)
	A.stamp(c,_nick,R[2] if bright else R[3],pos,a,size)


static func _rampart(c: CanvasItem, path: PackedVector2Array, p: float, t: float, h: float) -> void:
	if t < .20:
		c.draw_set_transform(path[0],0)
		for i: int in 5:
			var k := A.ease(t/.08)*(1-smoothstep(.034,.2,t))
			_rock(c,Vector2(11*(i-2),19),.43*(i-2),Vector2(.56,.71)*k,i%2 == 0)
		A.stamp(c,_dust,R[2],Vector2(0,22),0,Vector2(1.41,.61)*(1-smoothstep(.08,.2,t)))
	if h < .125:
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
		var tail := smoothstep(0,.125,h)
		Ink.stroke(c,path,R[2],11*(1-tail),maxf(0,p-.52)+.52*tail,p,0,.84)
		Ink.stroke(c,path,R[3],4*(1-tail),maxf(0,p-.53)+.53*tail,p,1,.83)
		c.draw_set_transform_matrix(A.frame(path,p))
		for i: int in 7:
			var a := t*13+i*2.39
			var pos := Vector2(-i*8+9*cos(a),16*sin(a))
			var k := (.96-i*.088)*(1-tail)
			_rock(c,pos,a+1,Vector2(.81,.33)*k,i%3 == 0)
		Ink.glint(c,Vector2.ZERO,Vector2(21,17)*(1-tail),.43,R[3])
	if h < 0: return
	c.draw_set_transform(path[-1],-.035)
	for i: int in 5:
		var x := [-2,2,1,-1,0][i] as int
		var u := (h-i*.026)/.474
		if u < 0 or u >= 1: continue
		var rise := A.ease(u*4.52)
		var sink := smoothstep(.57,1,u)
		var k := (.34+.66*rise)*(1-sink)
		var pos := Vector2(x*18,33+26*(1-rise)+14*sink-3*absi(x))
		var a := x*.135+sin(34*u)*.08*(1-rise)
		var height := 1.19-.21*absi(x)+.05*x
		_rock(c,pos,a,Vector2(.91,height*k),u<.27)
		var seam := Ink.cubic(pos, pos+Vector2(-10,-18)*k,pos+Vector2(7,-39)*k,pos+Vector2(-2,-62)*k)
		Ink.stroke(c,seam,R[2],4*(1-smoothstep(.16,.55,u)))
		Ink.glint(c,pos+Vector2(0,-54*height*k),Vector2(14,18)*k*(1-smoothstep(.24,.54,u)),.2,R[3])
	for i: int in 8:
		var u := (h-.016*i)/.37
		if u < 0 or u >= 1: continue
		var pos := Vector2((1 if i%2 else -1)*(9+46*A.ease(u)),37+7*sin(i)-13*u)
		var size := Vector2(1.12,.74+absf(cos(i)))*sin(PI*u)
		A.stamp(c,_dust,R[0],pos,0,size)
		A.stamp(c,_dust,R[1],pos,0,size*.89)
		A.stamp(c,_dust,R[2],pos,0,size*Vector2(.86,.39))
	for i: int in 16:
		var u := (h-.013*i)/.346
		if u < 0 or u >= 1: continue
		var pos := Vector2(sin(i*4.46)*56*A.ease(u),32-(43+25*sin(i))*sin(PI*u))
		_rock(c,pos,i+u*5,Vector2(.23,.11)*sin(PI*u),i%3 == 0)


# 冰晶从两个方向锁合；高光沿穹顶折射，护罩裂为细小冰屑。
static var _ice_tip := PackedVector2Array([Vector2(-9,-2),Vector2(-11,-24),Vector2(0,-49),
		Vector2(9,-28),Vector2(11,-10),Vector2(3,4)])
static var _ice_face := PackedVector2Array([Vector2(-8,-3),Vector2(-9,-23),Vector2(0,-46),
		Vector2(3,-14),Vector2(1,0)])
static var _ice_shine := PackedVector2Array([Vector2(0,-45),Vector2(7,-27),Vector2(4,-16),Vector2(2,-23),
		Vector2(-8,-12),Vector2(-9,-19),Vector2(1,-30)])

static func _crystal(c: CanvasItem, pos: Vector2, angle: float, size: Vector2) -> void:
	A.stamp(c,_ice_tip,I[0],pos,angle,size)
	A.stamp(c,_ice_tip,I[1],pos,angle,size*.91)
	A.stamp(c,_ice_face,I[2],pos,angle,size)
	A.stamp(c,_ice_shine,I[3],pos,angle,size)


static func _ice(c: CanvasItem, path: PackedVector2Array, p: float, t: float, h: float) -> void:
	if t < .192:
		c.draw_set_transform(path[0],-.18)
		var k := A.ease(t/.071)*(1-smoothstep(.047,.192,t))
		for i: int in 6:
			var a := i*TAU/6
			_crystal(c,Vector2.from_angle(a)*43*k,a-PI*.5,Vector2(.51,.69)*k)
		Ink.glint(c,Vector2.ZERO,Vector2(38,44)*k,.13,I[3])
	if h < .149:
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
		var pull := smoothstep(0,.149,h)
		for side: int in [-1,1]:
			var braid := A.wave(path,p,.54,side*18,6.7,-13*t)
			Ink.stroke(c,braid,I[1],11*(1-pull),pull,1)
			Ink.stroke(c,braid,I[2],7*(1-pull),pull,1,-2)
			Ink.stroke(c,braid,I[3],3*(1-pull),pull,1,-4)
			for i: int in 4:
				var pos := braid[5+i*7]
				var r := (.29+.15*i)*(1-pull)
				_crystal(c,pos,side*(.86+1.9*t),Vector2(r,.6*r))
		c.draw_set_transform(A.at(path,p),0)
		_crystal(c,Vector2(0,18),.14,Vector2(1.56,1.03)*(1-pull))
		Ink.glint(c,Vector2(3,-4),Vector2(24,16)*(1-pull),-.43,I[3])
	if h < 0: return
	c.draw_set_transform(path[-1],-.13)
	for side: int in [-1,1]:
		var open := A.ease(h/.16)
		var dry := smoothstep(.194,.497,h)
		var arc := Ink.arc(Vector2.ZERO,Vector2(41+19*(1-open),53),1.57,1.57+side*3.24)
		Ink.stroke(c,arc,I[0],17*(1-dry),dry,open)
		Ink.stroke(c,arc,I[1],13*(1-dry),dry,open,-2*side)
		Ink.stroke(c,arc,I[2],8*(1-dry),dry,open,-4*side)
		Ink.stroke(c,arc,I[3],4*(1-dry),dry,open,-6*side)
		for i: int in 5:
			var u := (h-.026*i)/.447
			if u < 0 or u >= 1: continue
			var pos := arc[3+i*7]
			var split := smoothstep(.45,1,u)
			var angle := side*(2.17-i*.57+split)
			var size := (.55+.28*absf(cos(i*1.47)))*A.ease(u*4.6)*(1-split)
			_crystal(c,pos*(1+split*.38),angle,Vector2(1.21,.65)*size)
	var mirror := smoothstep(.076,.336,h)
	var refraction := Ink.cubic(Vector2(-37,42),Vector2(-12,17),Vector2(23,-3),Vector2(35,-41))
	Ink.stroke(c,refraction,I[2],24*sin(PI*mirror),mirror*.56,.41+.59*mirror)
	Ink.stroke(c,refraction,I[3],10*sin(PI*mirror),mirror*.56,.41+.59*mirror,-3)
	Ink.glint(c,refraction[roundi(mirror*32)],Vector2(26,38)*sin(PI*mirror),.18,I[3])
	for i: int in 18:
		var u := (h-.144-.007*i)/.337
		if u < 0 or u >= 1: continue
		var a := i*2.39
		var pos := Vector2.from_angle(a)*Vector2(41,54)*(1+.46*A.ease(u))+Vector2.DOWN*31*u*u
		_crystal(c,pos,a+4*u,Vector2(.34,.23)*sin(PI*u))
		if i%2 == 0: Ink.glint(c,pos,Vector2(7,12)*sin(PI*u),a,I[3])

