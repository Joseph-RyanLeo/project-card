extends RefCounted

const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const NAMES := ["朱砂落印", "夜冠封缄", "焰羽烙契", "金卷勾销", "月桂圣杯", "赤蜡凹印", "契成落玺", "金桂赐印", "封蜡秘卷"]
const LIFE := 1.18 # 盖印到最后一枚碎片收尽的战斗秒数
const RED := [Color("520e29"), Color("d91e3c"), Color("ff7050"), Color("fff4b6")] # 深漆、朱砂、反光与烫金
const VIOLET := [Color("2d113e"), Color("7932ac"), Color("ed7ee7"), Color("ffea97")] # 紫蜡与金冠
const FIRE := [Color("69172a"), Color("ed4116"), Color("ffab17"), Color("fffac7")] # 琥珀熔蜡
const PAPER := [Color("4d202e"), Color("bb5e31"), Color("ffbd49"), Color("fff1bd")] # 契纸与墨色
const JADE := [Color("073944"), Color("20cb94"), Color("ffae31"), Color("fff8b3")] # 桂枝与杯体

# 三种印缘分别是压出的溢蜡、压花的重瓣、沿来向拉尖的流蜡。
static var _circle := Ink.arc(Vector2.ZERO, Vector2.ONE, 0, TAU).slice(0,40)
static var _pool := Ink.shape([-26,-5, -30,-14,-19,-16,-17,-23, -14,-32,-6,-26,0,-28,
		8,-31,11,-26,17,-23, 25,-21,21,-15,28,-9, 33,-4,25,3,26,7,
		30,17,21,13,19,21, 17,31,7,24,1,27, -9,33,-11,25,-17,24,
		-25,24,-20,18,-29,14, -37,10,-24,4,-26,-5])
static var _petals := Ink.shape([0,-29, 7,-29,6,-25,12,-25, 21,-26,18,-17,24,-15,
		31,-12,26,-6,29,-2, 33,5,25,6,25,11, 26,20,18,16,16,23,
		14,29,8,24,4,28, -2,34,-5,26,-10,27, -18,28,-15,20,-22,19,
		-30,17,-24,11,-29,7, -35,1,-27,-3,-28,-8, -30,-15,-22,-13,-21,-20,
		-20,-26,-14,-22,-9,-26, -6,-30,-3,-29,0,-29])
static var _melt := Ink.shape([-27,2, -23,-17,-10,-21,-11,-33, -8,-32,-7,-28,-8,-25,
		-3,-29,5,-28,10,-39, 9,-33,7,-28,3,-24, 14,-26,18,-14,30,-28,
		29,-21,24,-15,20,-14, 25,-9,32,-10,34,-18, 35,-8,24,-3,26,3,
		26,16,17,26,5,27, -1,27,-5,32,-15,30, -11,29,-10,27,-9,26,
		-29,25,-24,12,-33,11, -29,11,-28,10,-27,2])
static var _check := Ink.shape([-16,1, -12,-3,-8,0,-5,4, 1,-5,11,-12,20,-15,
		9,-6,2,3,-4,15, -7,11,-12,3,-16,1])
static var _crown := Ink.shape([-16,-9, -8,-1,-5,0,0,-15, 4,-2,8,-1,16,-9,
		14,-4,12,2,11,7, 5,5,-5,5,-11,7, -12,2,-14,-5,-16,-9])
static var _feather := Ink.shape([-11,16, -9,11,-1,5,4,-4, -1,1,-7,7,-13,9,
		-10,6,-15,-4,-5,-9, -6,-7,-7,-4,-6,-2, -3,-12,9,-9,14,-19,
		15,-11,13,-3,6,0, 9,0,12,-3,13,-4, 7,9,1,5,-5,12, -7,13,-8,16,-11,16])
static var _drop := Ink.shape([0,0, 1,-1,9,-6,10,-1, 12,3,7,5,0,0])
static var _ribbon := Ink.shape([-10,0, -15,18,-6,23,-13,39, -8,38,-4,34,0,31,
		2,36,5,38,7,42, 16,25,4,15,10,0])
static var _press := Ink.shape([-23,1, -26,-13,-10,-12,-9,-19, -8,-29,-19,-31,-16,-42,
		-12,-59,13,-58,16,-42, 20,-31,8,-29,9,-19, 9,-12,24,-14,23,1,
		19,9,-19,10,-23,1])
static var _cup := Ink.shape([-19,-15, -18,1,-12,9,-4,11, -3,18,-7,19,-13,21,
		-14,22,-14,24,-14,25, -5,24,7,24,14,25, 14,23,14,22,13,21,
		7,19,3,18,4,11, 12,9,18,1,19,-15, 6,-19,-7,-19,-19,-15])
static var _leaf := Ink.shape([0,0, 3,-11,13,-6,18,-10, 15,-4,9,3,0,0])


static func draw(c: CanvasItem, style: int, t: float, ctx: Dictionary) -> void:
	if t <= 0 or t >= LIFE or ctx.get("back", false): return
	var u := t / LIFE
	match style:
		0: _stamp(c, u, 0, RED, _pool, _check)
		1: _stamp(c, u, 1, VIOLET, _petals, _crown)
		2: _stamp(c, u, 2, FIRE, _melt, _feather)
		3: _contract(c, u)
		4: _trophy(c, u)
		5: _relief_stamp(c, u)


static func _paint(c: CanvasItem, tr: Transform2D, path: PackedVector2Array, color: Color) -> void:
	c.draw_colored_polygon(tr * path, color)


static func _band(c: CanvasItem, tr: Transform2D, color: Color, size: Vector2, y: float, begin: float, end: float, width: float) -> void:
	Ink.stroke(c, tr * Ink.arc(Vector2(0,y), size, begin, end), color, width)


static func _oval(c: CanvasItem, tr: Transform2D, at: Vector2, size: Vector2, color: Color) -> void:
	_paint(c, tr.translated_local(at).scaled_local(size), _circle, color)


# 保留压印时的厚度和暗槽，亮面在压实后才沿印缘走完。
static func _seal(c: CanvasItem, tr: Transform2D, p: Array, rim: PackedVector2Array, mark: PackedVector2Array, age: float) -> void:
	_paint(c, tr.translated_local(Vector2(0,3)), rim, p[0])
	_paint(c, tr, rim, p[0])
	_paint(c, tr.scaled_local(Vector2(.95,.94)), rim, p[1])
	_paint(c, tr.translated_local(Vector2(-1,-2)).scaled_local(Vector2(.88,.86)), rim, p[2])
	_paint(c, tr.translated_local(Vector2(0,1)).scaled_local(Vector2(.84,.84)), rim, p[1])
	_oval(c, tr, Vector2(0,1), Vector2(21,21), p[2])
	_oval(c, tr, Vector2(0,-1), Vector2(21,21), p[0])
	_oval(c, tr, Vector2(0,1), Vector2(19,18.8), p[1])
	_band(c, tr, p[2], Vector2(18,17), 0, .27, 2.25, 2)
	_band(c, tr, p[3], Vector2(23,23), -1, 3.49, 4.59, 2.1)
	_band(c, tr, p[2], Vector2(23,24), 1, -.13, .66, 2.7)
	_band(c, tr, p[0], Vector2(25,25), 0, 1.81, 2.53, 2.7)
	_paint(c, tr.translated_local(Vector2(.6,2)), mark, p[0])
	_paint(c, tr, mark, p[3])
	if mark == _crown:
		_band(c, tr, p[3], Vector2(14,5), 14, 3.81, 5.63, 2.9)
		Ink.glint(c, tr * Vector2(0,1), Vector2(2.7,4), tr.get_rotation(), p[1])
	var shine := smoothstep(.04,.35,age)
	Ink.glint(c, tr * (Vector2.from_angle(-2.8 + shine * 2.28) * 22), Vector2(7,11) * sin(PI * shine), .22, p[3])


static func _handle(c: CanvasItem, u: float) -> void:
	var fall := pow(clampf(u / .235,0,1), 3)
	var lift := smoothstep(.265,.405,u)
	var size := smoothstep(0,.105,u) * (1 - lift)
	if size < .05: return
	var tr := Transform2D(-.22 * (1-fall) + lift * .63, Vector2(1.03,1.12 - .29 * fall + lift) * size, 0,
			Vector2(-10 + 10*fall + 24*lift,-22 + 25*fall - 52*lift))
	_paint(c, tr, _press, RED[0])
	_paint(c, tr.scaled_local(Vector2(.89,.96)), _press, RED[1])
	_oval(c, tr, Vector2(0,-2), Vector2(21,6), RED[2])
	_oval(c, tr, Vector2(0,1), Vector2(21,4), RED[0])
	_band(c, tr, RED[3], Vector2(21,6), -4, .46, 2.95, 3.3)
	_band(c, tr, RED[3], Vector2(11,3), -18, -.07, 3.26, 4.1)
	_band(c, tr, RED[2], Vector2(12,12), -38, 2.97, 5.1, 5.4)
	_band(c, tr, RED[3], Vector2(12,12), -38, 3.42, 4.52, 2.7)
	Ink.stroke(c, tr * Ink.cubic(Vector2(11,-42),Vector2(14,-29),Vector2(4,-29),Vector2(6,-20)), RED[0], 4.5)


static func _tails(c: CanvasItem, tr: Transform2D, age: float) -> void:
	for side: int in [-1,1]:
		var open := smoothstep(.0,.19,age + .026 * side)
		if open < .03: continue
		var swing := -.58 * side + .79 * side * exp(-age * 7) * sin(age * 26)
		var tail := tr * Transform2D(swing, Vector2(side,open * (1-.12 * side)), 0,Vector2(11*side,13))
		_paint(c,tail,_ribbon,VIOLET[0])
		_paint(c,tail.scaled_local(Vector2(.81,.91)),_ribbon,VIOLET[1])
		Ink.stroke(c,tail * Ink.cubic(Vector2(-6,4),Vector2(-9,17),Vector2(0,20),Vector2(-7,33)), VIOLET[2],3)
		Ink.stroke(c,tail * Ink.cubic(Vector2(2,12),Vector2(1,21),Vector2(9,24),Vector2(5,35)), VIOLET[3],1.8)


static func _blast(c: CanvasItem, at: Vector2, p: Array, age: float, kind: int) -> void:
	if age <= 0 or age >= 1: return
	for i: int in 12:
		var x := clampf(age * (1.03 + .09 * (i % 4)) - .035 * (i % 3),0,1)
		if x <= 0 or x >= 1: continue
		var a := i * 2.4 + .19 * kind
		var ray := Vector2.from_angle(a)
		var point := at + ray * (10 + (26 + i % 5 * 6) * (1 - pow(1-x,3))) + Vector2(0,14*x*x)
		var size := sin(PI * pow(x,.65)) * (.69 + .25 * (i % 3))
		if i % 4 == 1:
			Ink.glint(c,point,Vector2(5,10)*size,a,p[3])
		elif size > .04:
			var cut := Transform2D(a + x * (2 if kind == 1 else .26),Vector2(size, size * .81),0,point)
			_paint(c,cut,_leaf if kind == 1 else _drop,p[2] if i%3 else p[1])
			_paint(c,cut.scaled_local(Vector2(.74,.43)),_drop,p[3])


static func _stamp(c: CanvasItem, u: float, kind: int, p: Array, rim: PackedVector2Array, mark: PackedVector2Array) -> void:
	var age := u - .235
	var travel := clampf(u / .235,0,1)
	var pop := smoothstep(.669,.783,u)
	var release := smoothstep(.766,.836,u)
	var lift := 1 - pow(1-pop,2)
	var center := Vector2(0, 3 - lift * 28)
	var tilt := -.14 + .23 * pop
	var scale := smoothstep(.214,.265,u)
	if kind == 1:
		center += Vector2(-55, -34) * (1-travel*travel) + Vector2(20 * lift,-6)
		tilt = -1.4 * (1-travel) + .17 + .58 * pop
		scale = smoothstep(0,.16,u)
	elif kind == 2:
		center += Vector2(50,-66) * (1-pow(travel,3)) + Vector2(-17*pop,-7*pop)
		scale = smoothstep(0,.2,u)
		tilt = -.51 * (1-travel) - pop * .52
		_flames(c,center,u)
	if kind == 1:
		center.y += 6*sin(PI*pop)
	elif kind == 2:
		center += Vector2(9,-9)*sin(PI*pop)
	var squash := .43 * exp(-maxf(age,0)*17) * cos(maxf(age,0)*38) * smoothstep(-.038,0,age)
	squash += .24 * sin(PI * smoothstep(.58,.69,u)) - .19 * sin(PI * pop)
	var size := scale * (1 + .23*lift) * (1-release)
	var tr := Transform2D(tilt, Vector2(1+squash*.74,1-squash) * size,0,center + Vector2(0,10*squash))
	if age > 0 and age < .25:
		_blast(c,Vector2(0,4),p,age*4,kind)
		var snap := pow(age*4,.55)
		for i: int in 3:
			var start := 2.08*i + snap*.38
			_band(c,Transform2D.IDENTITY,p[3] if i==0 else p[2],Vector2(56,33)*snap,4,start,start+1.79-snap,6*(1-snap))
	if size > .035:
		if kind == 1: _tails(c,tr,age+.082)
		_seal(c,tr,p,rim,mark,age)
	if kind == 0: _handle(c,u)
	var burst := clampf((u-.758)/.242,0,1)
	if burst <= 0: return
	var flash := sin(PI*smoothstep(0,.53,burst))
	match kind:
		0:
			_blast(c,center,p,burst,kind)
			Ink.glint(c,center,Vector2(39,28)*flash,tilt,p[3])
			Ink.glint(c,center,Vector2(22,27)*flash,tilt+.78,p[2])
		1:
			# 绶带由扣点弹开，金线从内侧追到燕尾。
			for i: int in 4:
				var a := i*1.62+.7
				var x := Vector2.from_angle(a)
				var y := x.orthogonal()
				var end := center+x*(40+i*5)+y*(12*sin(6*burst+i))
				var silk := Ink.cubic(center,center+x*15-y*42,center+x*29+y*27,end)
				var start := pow(burst,1.48)
				var tip := minf(1,burst*2.76)
				Ink.stroke(c,silk,p[1],13*(1-burst),start,tip,0,.42)
				Ink.stroke(c,silk,p[2],8*(1-burst),start,tip,-1,.42)
				Ink.stroke(c,silk,p[3],2.3*(1-burst),start,tip,1)
				Ink.glint(c,silk[int(tip*32)],Vector2(4,9)*sin(PI*burst),a,p[3])
			Ink.glint(c,center,Vector2(23,34)*flash,.23,p[3])
		2:
			# 羽印化成反卷的两束火舌，最后一枚羽梢独立上扬。
			for i: int in 7:
				var x := (i-3)*16.0
				var top := center+Vector2(x,-37+absf(x)*.81+i%2*18)
				var flame := Ink.cubic(center,center+Vector2(x*.76,23),top+Vector2(-x*.2,25),top)
				var cut := pow(burst,1.21)
				var tip := minf(1,burst*(2.68-i*.131))
				Ink.stroke(c,flame,p[1],21*(1-burst),cut,tip,0,-.72)
				Ink.stroke(c,flame,p[2],14*(1-burst),cut,tip,1,-.55)
				Ink.stroke(c,flame,p[3],7*(1-burst),cut,tip*.93,-1,-.68)
			var plume := sin(PI*burst)*.78
			if plume > .03:
				_paint(c,Transform2D(-.94+burst*.5,Vector2.ONE*plume,0,center+Vector2(4,-30)*burst),_feather,p[3])


static func _flames(c: CanvasItem, center: Vector2, u: float) -> void:
	var wind := smoothstep(0,.19,u) * (1-smoothstep(.63,.9,u))
	for i: int in 5:
		var reach := (30 + i%3*11) * wind
		var foot := center + Vector2((i-2)*9, 6)
		var sway := sin(19*u+i*1.6)*14
		var path := Ink.cubic(foot,foot+Vector2(-15+sway,-reach*.6),foot+Vector2(28,-reach*.4),foot+Vector2(sway+10,-reach))
		Ink.stroke(c,path,FIRE[1],(20-i)*wind,0,1,0,-.71)
		Ink.stroke(c,path,FIRE[2],(11-i)*wind,0,.83,-1,-.6)
		Ink.stroke(c,path,FIRE[3],4*wind,.24,.68,2)


# 卷轴上下轴错开张合，勾尖在落笔后才飞出纸边。
static func _contract(c: CanvasItem, u: float) -> void:
	var spread := smoothstep(.02,.29,u)
	var roll := smoothstep(.656,.806,u)
	var half := 3.5 + 30 * spread * (1-roll)
	var w := smoothstep(0,.12,u) * (1-smoothstep(.752,.85,u))
	var tr := Transform2D(-.27+.2*spread+.32*roll,Vector2(w,w),0,Vector2(-19*(1-spread), -26*roll))
	if w > .04:
		var side := PackedVector2Array()
		for i: int in 17:
			var v := i / 16.0
			var y := (v*2-1)*half
			var curl := sin(v*TAU+u*8)*2.3
			side.append(tr*Vector2(-29+curl,y))
			side.append(tr*Vector2(29+curl,y))
		Ink.strip(c,PAPER[0],side)
		for i: int in side.size():
			side[i] += tr.basis_xform(Vector2(2 if i%2==0 else -2,0))
		Ink.strip(c,PAPER[3],side)
		for r: int in 5:
			var y := (r - 2) * half*.31
			Ink.stroke(c,tr*Ink.cubic(Vector2(-21,y),Vector2(-10,y-2),Vector2(9,y+2),Vector2(21-r%3*6,y-1)),PAPER[2],2.6)
		for direction: int in [-1,1]:
			var axle := tr.translated_local(Vector2(0,half*direction))
			Ink.stroke(c,axle*Ink.cubic(Vector2(-41,0),Vector2(-27,-3),Vector2(21,3),Vector2(41,0)),PAPER[0],14,0,1,0,0,.15)
			Ink.stroke(c,axle*Ink.cubic(Vector2(-38,0),Vector2(-21,-3),Vector2(21,3),Vector2(38,0)),PAPER[2],10,0,1,0,0,.16)
			_oval(c,axle,Vector2(direction*34,0),Vector2(4.4,6),PAPER[0])
			_oval(c,axle,Vector2(direction*35,0),Vector2(2.2,3.5),PAPER[1])
			Ink.stroke(c,axle*Ink.cubic(Vector2(-29,-2),Vector2(-9,-5),Vector2(5,-2),Vector2(28,-1)),PAPER[3],3)
		for i: int in 2:
			var end := smoothstep(.255+i*.092,.361+i*.132,u) * (1-smoothstep(.65,.753,u))
			var path := Ink.cubic(Vector2(-23,0),Vector2(-17,-3),Vector2(-10,8),Vector2(-5,17)) if i == 0 else Ink.cubic(Vector2(-9,16),Vector2(2,0),Vector2(22,-21),Vector2(44,-29))
			Ink.stroke(c,tr*path,PAPER[0],11 - i,0,end,0,.56 if i==0 else -.71,.38)
			Ink.stroke(c,tr*path,PAPER[1],2,0,end*.87,-2.3)
			Ink.glint(c,tr*path[int(end*32)],Vector2(10,15)*sin(PI*end),.29,PAPER[2])
	_blast(c,Vector2(29,-24),PAPER,(u-.41)*4.2,0)
	_blast(c,Vector2(0,-26),PAPER,(u-.744)/.256,1)


# 杯耳先张，桂叶从下向上抽芽；星芒从杯口蹦出后，杯身向下收拢。
static func _trophy(c: CanvasItem, u: float) -> void:
	var rise := 1 - pow(1-smoothstep(.03,.38,u),2)
	var fall := smoothstep(.659,.851,u)
	var k := rise * (1-fall)
	var center := Vector2(0,32-34*rise + fall*18)
	for s: int in [-1,1]:
		var arc := Ink.cubic(Vector2(0,34),Vector2(s*24,28),Vector2(s*40,7),Vector2(s*32,-17))
		var tip := smoothstep(.08,.52,u-.032*s)
		Ink.stroke(c,arc,JADE[0],5,fall,tip)
		Ink.stroke(c,arc,JADE[2],2.1,fall,tip)
		for j: int in 7:
			var pos := .18 + j*.123
			var leaf := smoothstep(pos-.15,pos+.06,tip)*(1-smoothstep(pos-.17,pos+.04,fall))
			if leaf < .035: continue
			var angle := -.2-j*.21 + (.52 if j%2 == 0 else -.6)
			var local := Transform2D(0,Vector2(s,1),0,arc[int(pos*32)]) * Transform2D(angle,Vector2.ONE*leaf,0,Vector2.ZERO)
			_paint(c,local,_leaf,JADE[0])
			_paint(c,local.scaled_local(Vector2(.88,.82)),_leaf,JADE[1] if j%2 else JADE[2])
	if k > .035:
		var tr := Transform2D(.39*(1-rise) - .3*fall,Vector2(k,k+.2*sin(PI*rise)),0,center)
		for s: int in [-1,1]:
			var ear := tr * Ink.cubic(Vector2(s*16,-11),Vector2(s*35,-21),Vector2(s*29,5),Vector2(s*10,5))
			Ink.stroke(c,ear,JADE[0],7,0,1,0,0,.24)
			Ink.stroke(c,ear,JADE[2],4,0,1,0,0,.27)
		_paint(c,tr.scaled_local(Vector2(1.14,1.11)),_cup,JADE[0])
		_paint(c,tr,_cup,JADE[2])
		_oval(c,tr,Vector2(0,-14),Vector2(18,3.5),JADE[3])
		_oval(c,tr,Vector2(0,-14),Vector2(15,1.8),JADE[0])
		Ink.stroke(c,tr*Ink.cubic(Vector2(-14,-11),Vector2(-14,-1),Vector2(-8,6),Vector2(-4,7)),JADE[3],5)
		Ink.stroke(c,tr*Ink.cubic(Vector2(14,-10),Vector2(14,-2),Vector2(11,5),Vector2(5,7)),JADE[0],3)
		Ink.glint(c,tr*Vector2(1,-2),Vector2(7,9)*k,.09,JADE[0])
		Ink.glint(c,tr*Vector2(1,-2),Vector2(4,6)*k,.09,JADE[3])
	var jump := smoothstep(.33,.79,u)
	var star := Vector2(7*sin(TAU*jump),-15-35*sin(jump*2.25))
	var charge := sin(PI*smoothstep(.31,.875,u))
	Ink.glint(c,star,Vector2(19,24)*charge,jump*1.45,JADE[2])
	Ink.glint(c,star,Vector2(11,17)*charge,jump*1.45,JADE[3])
	_blast(c,star,JADE,(u-.658)/.342,1)



# 新款：凸起蜡唇、凹下的印床与嵌入式勾槽由同一张高低曲面构成。
# 数学三维近俯视投影；厚度向量随姿态转动，绝不只把整枚印章压扁。
static func _wax_project(v: Vector3, basis: Basis, at: Vector2) -> Vector2:
	var q := basis * v
	return at + Vector2(q.x, q.y - .42*q.z)


static func _relief_stamp(c: CanvasItem, u: float) -> void:
	var contact := smoothstep(.04,.235,u)
	var age := maxf(0,u-.235)
	var jump := smoothstep(.51,.71,u)
	var dissolve := smoothstep(.77,.99,u)
	var bounce := 17*sin(PI*jump)
	var at := Vector2(0,-53*pow(1-contact,2)-bounce)
	var compression := .22*exp(-age*24)*sin(age*55)
	var basis := Basis.from_euler(Vector3(.22*(1-contact)+.12*sin(PI*jump), -.28*(1-contact)+.26*jump, -.19+.15*contact))
	var p := [Color("501626"),Color("a92237"),Color("e45450"),Color("ffba82")]
	# 消失从不同方位揭去蜡瓣，孔口直接露出原卡，不用整层淡出。
	for i: int in 84:
		var a := TAU*i/84.0
		var b := TAU*(i+1)/84.0
		var tear := .80+.14*(.5+.5*sin(a*3+.9))+.04*sin(a*7)
		if u > tear: continue
		var radius_a := 25+1.6*sin(3*a)+1.1*sin(7*a+.4)+.6*cos(11*a)
		var radius_b := 25+1.6*sin(3*b)+1.1*sin(7*b+.4)+.6*cos(11*b)
		var fly := maxf(0,dissolve-.13)*13*(.5+.5*sin(a*3))
		var offset := Vector2.from_angle(a)*fly
		# 剖面依次经过蜡边、凸唇、印床。每一段都具有真实高度。
		var radii := [0.0, .62, .73, .82, .94, 1.0, 1.0]
		var heights := [2.0,2.0,3.0,6.0,4.5,2.0,-2.0]
		for j: int in 6:
			var points := PackedVector2Array()
			for pair: Vector2 in [Vector2(a,j),Vector2(b,j),Vector2(b,j+1),Vector2(a,j+1)]:
				var k := int(pair.y)
				var r: float = (radius_a if pair.x == a else radius_b)*radii[k]
				var v := Vector3(cos(pair.x)*r*(1+compression),sin(pair.x)*r*(1-compression),heights[k])
				points.append(_wax_project(v,basis,at)+offset)
			var shade := 1
			if j == 2 or j == 4: shade = 2 if sin(a-.7)<0 else 0
			if j == 3: shade = 3 if sin(a+.7)<-.35 else 1
			if j == 5: shade = 0
			c.draw_colored_polygon(points,p[shade])
	if dissolve < .23:
		# 印纹下切，暗槽在下面、朝光的一侧才出现细亮壁。
		var groove := [Vector2(-11,0),Vector2(-3,8),Vector2(12,-10)]
		var dark := PackedVector2Array()
		var lip := PackedVector2Array()
		for v: Vector2 in groove:
			dark.append(_wax_project(Vector3(v.x,v.y,2.1),basis,at))
			lip.append(_wax_project(Vector3(v.x+.5,v.y+1.2,2.1),basis,at))
		c.draw_polyline(lip,p[3],2.4,true)
		c.draw_polyline(dark,p[0],3.1,true)
		c.draw_polyline(dark,p[1],.8,true)
	# 落地挤出的两缕蜡，回钩先亮后断，印章只跳一次。
	var impact := clampf(age/.19,0,1)
	if impact > 0 and impact < 1:
		for side: float in [-1.0,1.0]:
			var path := Ink.cubic(Vector2(side*19,6),Vector2(side*44,17),Vector2(side*47,-12),Vector2(side*31,-6))
			Ink.stroke(c,path,p[1],5*(1-impact),impact*.4,minf(1,impact*2.5),0,-.5)
			Ink.stroke(c,path,p[3],1.3*(1-impact),impact*.6,minf(.9,impact*2.4),-1)
	if dissolve > 0:
		for i: int in 5:
			var f := clampf((u-.79-i*.024)/.15,0,1)
			if f <= 0 or f >= 1: continue
			var q := Vector2.from_angle(i*2.39+.3)*(21+f*14)+Vector2(0,-bounce)
			c.draw_rect(Rect2((q/2).round()*2,Vector2.ONE*2),p[2] if i%2 else p[0])
