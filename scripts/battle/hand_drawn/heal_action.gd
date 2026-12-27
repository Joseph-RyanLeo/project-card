extends RefCounted

const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const A = preload("res://scripts/battle/hand_drawn/action_ink.gd")
const NAMES := ["回春", "绽莲", "天恩", "生芽 3D"]
const LIFE := .64 # 命中到最后一束光尘升起的战斗秒数
const L := [Color("0e514a"),Color("1cbe72"),Color("b4fa53"),Color("fffedb")] # 回春的翠叶和嫩芽
const P := [Color("8b2258"),Color("fa5887"),Color("ffaf80"),Color("fff9d9")] # 莲瓣的胭脂与杏色
const G := [Color("773960"),Color("ea8050"),Color("ffcf58"),Color("fffde6")] # 金翅与天光

static func draw(c: CanvasItem, points: PackedVector2Array, progress: float, elapsed: float,
		impact_delay: float, style: int, _sequence: int) -> void:
	var h := elapsed-impact_delay
	if not points.is_empty() and elapsed >= 0 and h < LIFE:
		var path := A.track(points)
		match style:
			0: _bloom(c,path,progress,elapsed,h)
			1: _lotus(c,path,progress,elapsed,h)
			2: _grace(c,path,progress,elapsed,h)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


# 叶缘锯齿收向茎端，亮面绕着主脉卷起。
static var _leaf := Ink.shape([0,0, 6,-18,13,-14,25,-21, 23,-18,21,-15,18,-14,
		25,-14,33,-13,42,-19, 40,-12,35,-4,26,-1, 28,-3,29,-6,29,-8,
		22,3,9,6,0,0], 7)
static var _bud := Ink.shape([0,0, 6,-11,19,-8,40,-18, 28,-7,9,4,0,0], 9)
static var _vein := Ink.shape([-3,3, 9,-11,25,-8,40,-18, 24,-5,11,-8,-3,3], 10)

static func _sprout(c: CanvasItem, pos: Vector2, angle: float, size: Vector2) -> void:
	A.stamp(c,_leaf,L[0],pos,angle,size)
	A.stamp(c,_leaf,L[1],pos,angle,size*.91)
	A.stamp(c,_bud,L[2],pos,angle,size)
	A.stamp(c,_vein,L[3],pos,angle,size)


static func _bloom(c: CanvasItem, path: PackedVector2Array, p: float, t: float, h: float) -> void:
	if t < .21:
		c.draw_set_transform(path[0],-.4)
		for i: int in 3:
			var a := i*2.06
			var grow := A.ease(t/.079)
			var turn := smoothstep(.04,.21,t)
			var pos := Vector2.from_angle(a)*27*(1-turn)
			_sprout(c,pos,a+1.5+1.68*turn,Vector2(.75,.82)*grow*(1-turn))
			Ink.glint(c,pos,Vector2(7,12)*(1-turn),a,L[3])
	if h < .165:
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
		var chase := smoothstep(0,.165,h)
		for i: int in 2:
			var vine := A.wave(path,p,.65,19,6.7,t*-12+i*PI)
			Ink.stroke(c,vine,L[0],9*(1-chase),chase,1)
			Ink.stroke(c,vine,L[1],7*(1-chase),chase,1,-1)
			Ink.stroke(c,vine,L[2],4*(1-chase),chase,1,-2)
			for j: int in 3:
				var v := fposmod(t*1.63+j*.37+i*.17,1)
				var at := roundi(31*v)
				var r := .39*sin(PI*v)*(1-chase)
				_sprout(c,vine[at],(vine[at+1]-vine[at]).angle()-2.5,Vector2(r,r*(1 if i else -1)))
		c.draw_set_transform_matrix(A.frame(path,p))
		var pull := A.ease(t/.057)*(1-chase)
		_sprout(c,Vector2(-19,0),.19,Vector2(.92,.82)*pull)
		_sprout(c,Vector2(-19,0),.34,Vector2(.72,-.83)*pull)
		Ink.glint(c,Vector2(4,0),Vector2(19,12)*pull,-.53,L[3])
	if h < 0: return
	c.draw_set_transform(path[-1],0)
	for side: int in [-1,1]:
		var age := h-(.034 if side == 1 else 0.0)
		if age < 0: continue
		var up := A.ease(age/.247)
		var dry := smoothstep(.265,.568,age)
		var vine := Ink.cubic(Vector2(4*side,37),Vector2(54*side,27),
				Vector2(37*side,-31),Vector2(-5*side,-41),40)
		Ink.stroke(c,vine,L[0],10*(1-dry),dry,up)
		Ink.stroke(c,vine,L[1],8*(1-dry),dry,up,-side)
		Ink.stroke(c,vine,L[2],4*(1-dry),dry,up,-2*side)
		for i: int in 5:
			var u := (age-.034*i)/.415
			if u <= 0 or u >= 1: continue
			var pt := vine[7+i*7]
			var roll := smoothstep(.43,1,u)
			pt.y -= 25*roll
			var a := -.26-i*.43-.7*(1-A.ease(u*3))+.52*roll
			var size := (.79-.06*i)*A.ease(u*4)*(1-smoothstep(.49,1,u))
			_sprout(c,pt,a*side,Vector2(side*size,size*(1+.23*sin(6*u))))
			Ink.glint(c,pt,Vector2(5,10)*sin(PI*u),.2,L[3])
	var rise := A.ease(h/.23)
	var r := (.39+.61*rise)*(1-smoothstep(.161,.433,h))
	var lift := Vector2(0,24-36*rise)
	Ink.glint(c,lift,Vector2(39,55)*r,0,L[2])
	Ink.glint(c,lift,Vector2(29,44)*r,0,L[3])
	_dust(c,h,L)


# 同一花苞从内到外舒展。内瓣竖起，外瓣压低并向两侧掀开。
static var _petal := Ink.shape([0,2, -20,-12,-14,-29,-3,-42, -3,-39,-1,-36,1,-35,
		2,-39,2,-44,1,-48, 17,-34,21,-14,0,2], 8)
static var _fold := Ink.shape([0,1, -6,-15,9,-24,3,-44, 14,-29,14,-12,0,1], 8)
static var _lip := Ink.shape([-1,0, 11,-15,13,-26,4,-42, 18,-24,13,-10,-1,0], 8)

static func _flower(c: CanvasItem, pos: Vector2, a: float, size: Vector2) -> void:
	A.stamp(c,_petal,P[0],pos,a,size)
	A.stamp(c,_petal,P[1],pos,a,size*Vector2(.88,.94))
	A.stamp(c,_fold,P[2],pos,a,size)
	A.stamp(c,_lip,P[3],pos,a,size)


static func _lotus(c: CanvasItem, path: PackedVector2Array, p: float, t: float, h: float) -> void:
	if t < .189:
		c.draw_set_transform(path[0],.18)
		var open := A.ease(t/.13)
		for i: int in 2:
			var ring := Ink.arc(Vector2(0,11*i),Vector2(18+29*open,9+9*open),.16+i,5.86+i)
			var dry := smoothstep(.037,.189,t)
			Ink.stroke(c,ring,P[1],10*(1-dry),dry,open)
			Ink.stroke(c,ring,P[2],6*(1-dry),dry,open,-2)
			Ink.stroke(c,ring,P[3],3*(1-dry),dry,open,-4)
	if h < .163:
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
		var chase := smoothstep(0,.163,h)
		var ribbon := A.wave(path,p,.71,22,5.8,-t*14)
		Ink.stroke(c,ribbon,P[1],13*(1-chase),chase,1,0,.73)
		Ink.stroke(c,ribbon,P[2],7*(1-chase),chase,1,-3,.82)
		Ink.stroke(c,ribbon,P[3],3*(1-chase),chase,1,-5,.6)
		for i: int in 6:
			var u := fposmod(i*.17-1.57*t,1)
			var pos := ribbon[roundi(31*u)] + Vector2(4,16*sin(8*u+i))
			var r := .34*(1-chase)*sin(PI*u)
			_flower(c,pos,3*u+i,Vector2(r*cos(u*7),r))
		c.draw_set_transform(A.at(path,p),sin(t*12)*.24)
		for i: int in 3:
			var rot := (i-1)*(.28+.48*(1-A.ease(t/.155)))
			_flower(c,Vector2(0,14),rot,Vector2(.71,.82)*(1-chase))
	if h < 0: return
	c.draw_set_transform(path[-1],-.06)
	for i: int in 2:
		var grow := A.ease((h-i*.054)/.201)
		var ring := Ink.arc(Vector2(0,22+i*7),Vector2(13+51*grow,8+11*grow),-.36+2*i,5.42+2*i,.05)
		var gone := smoothstep(.127,.421,h)
		Ink.stroke(c,ring,P[1],9*(1-gone),gone,grow)
		Ink.stroke(c,ring,P[3],4*(1-gone),gone,grow,-2)
	for i: int in 9:
		var side := 1 if i%2 else -1
		var row := floori(i*.5)
		var u := (h-.019*row)/.53
		if u < 0 or u >= 1: continue
		var open := A.ease(u*3.3)
		var drift := smoothstep(.46,1,u)
		var angle := side*(.15+row*.376)*open + side*.48*drift
		var pos := Vector2(side*(row*2+drift*(17+4*row)),19+row*.56-46*drift)
		var size := (.31+.69*open)*(1-drift)
		_flower(c,pos,angle,Vector2(side*(1.34-.11*row),1.47-row*.106)*size)
	var flare := A.ease(h/.11)*(1-smoothstep(.16,.422,h))
	Ink.glint(c,Vector2(0,12-15*flare),Vector2(31,48)*flare,.08,P[3])
	_dust(c,h,P)


# 金羽沿弧线接力，落点处两侧长羽先垂落、再翻起，托住上升的光冠。
static func _grace(c: CanvasItem, path: PackedVector2Array, p: float, t: float, h: float) -> void:
	if t < .179:
		c.draw_set_transform(path[0],-.23)
		for side: int in [-1,1]:
			var angle := 1.89-A.ease(t/.142)*2.9
			for j: int in 4:
				var r := (.58+.13*j)*(1-smoothstep(.064,.179,t))
				A.feather(c,Vector2(0,9),side*(angle+.26*j),Vector2(side*r,r*.89),G)
	if h < .127:
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
		var pull := smoothstep(0,.127,h)
		for i: int in 3:
			var trail := A.wave(path,p,.54-i*.08,12*(i-1),4.3,t*-11)
			Ink.stroke(c,trail,G[1],9*(1-pull),pull,1,0,.76)
			Ink.stroke(c,trail,G[2],6*(1-pull),pull,1,-1,.84)
			Ink.stroke(c,trail,G[3],3*(1-pull),pull,1,-2,.73)
		for i: int in 6:
			var dist := p-.08*i
			if dist < 0: continue
			var pose := A.frame(path,dist)
			var pos := pose.origin+pose.y*i*3*sin(t*18+i)
			var size := (1-pull)*(.95 if i == 0 else .36-.042*i)
			# 在羽根局部画细小星芒，远离世界原点时也能保留内凹尖端。
			c.draw_set_transform(pos,0)
			A.feather(c,Vector2.ZERO,pose.get_rotation()+PI+.43*sin(i*1.8+14*t),Vector2(size,size*1.46),G)
			Ink.glint(c,Vector2.ZERO,Vector2(14,24)*size,.31,G[3])
	if h < 0: return
	c.draw_set_transform(path[-1],0)
	for side: int in [-1,1]:
		for i: int in range(6,-1,-1):
			var u := (h-i*.011-(.031 if side == 1 else 0.0))/.482
			if u < 0 or u >= 1: continue
			var unfold := A.ease(u*2.9)
			var fall := smoothstep(.4,1,u)
			var pos := Vector2(side*(2+1.3*i+17*fall),14-i*2-12*unfold-34*fall)
			var angle := side*(.85-1.73*unfold+.23*i-.97*fall)
			var length := (.34+.66*unfold)*(1.21-.105*i)*(1-fall)
			A.feather(c,pos,angle,Vector2(side*length,1.51*length),G)
	var up := A.ease(h/.25)
	var gone := smoothstep(.185,.483,h)
	var halo := Ink.arc(Vector2(0,-14-31*up),Vector2(13+16*up,9),-.3,5.98,-.085)
	Ink.stroke(c,halo,G[1],9*(1-gone),gone,up)
	Ink.stroke(c,halo,G[2],6*(1-gone),gone,up,-1)
	Ink.stroke(c,halo,G[3],3*(1-gone),gone,up,-3)
	Ink.glint(c,Vector2(0,22-29*up),Vector2(33,57)*(1-gone),.02,G[3])
	_dust(c,h,G)


static func _dust(c: CanvasItem, h: float, colors: Array) -> void:
	for i: int in 15:
		var u := (h-i*.012)/(.31+.16*absf(sin(4.3*i)))
		if u <= 0 or u >= 1: continue
		var pos := Vector2(46*sin(i*2.34)+6*cos(i+u*5),32-103*u+12*cos(i))
		var r := sin(PI*u)*(.5+.5*absf(cos(i*2.2)))
		Ink.glint(c,pos,Vector2(7,15)*r,.16,colors[2])
		Ink.glint(c,pos,Vector2(5,10)*r,.16,colors[3])

