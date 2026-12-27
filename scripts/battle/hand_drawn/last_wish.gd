extends RefCounted

## 遗愿。碎屑由剥蚀面脱落，露出底下的真实卡面，不用遮盖色模拟消失。
const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const Plate = preload("res://scripts/battle/hand_drawn/keyword_plate.gd")
const NAMES := ["哀嚎尘", "鹿灵烬", "狱骨崩", "彼岸凋", "魂灯渡", "风蚀颅骨·3D", "渡骨余愿", "碧魂离枝", "魂面归翼"]
const LIFE := 1.48 # 从亡魂冒出到最后一撮残灰散去的战斗秒数
const CUTS := 21 # 风化剪影逐帧数，碎片继续按连续战斗秒移动
const PALETTES := [
	[Color("1b1031"),Color("7445ac"),Color("ca97fe"),Color("fff2dc")], # 暮紫骨粉
	[Color("071e32"),Color("127278"),Color("58eac0"),Color("efffd6")], # 幽林灵火
	[Color("300f29"),Color("ba293a"),Color("ff923c"),Color("fff2b8")], # 赤铁鬼骨
	[Color("361032"),Color("bf2157"),Color("ff625c"),Color("ffebae")], # 落红与金蕊
	[Color("131632"),Color("3457a3"),Color("68e0ff"),Color("ffffd2")], # 霁蓝魂灯
]
# 人骨的颧弓、上牙床与下颌分开，下颌沿左侧关节甩开。
static var _skull := Plate.new([
	"0 -21 16 -20 9 C -39 -5 -27 -32 -6 -32 2 -32 0 -27 6 -31 C 21 -29 31 -15 26 -3 28 6 23 11 22 17 15 21 -3 20 -9 14 -15 17",
	"1 -19 14 -18 6 C -32 0 -31 -23 -10 -29 0 -30 -4 -22 7 -29 C 23 -26 29 -13 23 -2 26 5 20 8 20 15 12 18 -3 16 -8 9 -12 13",
	"2 -23 2 C -32 -8 -22 -29 -2 -29 -5 -22 2 -25 0 -17 9 -28 C 23 -23 27 -9 22 -2 24 6 18 6 19 14 14 17 0 14 -5 9 -16 10 -13 3",
	"3 -24 -6 C -23 -23 -12 -27 -4 -28 -7 -20 0 -23 -5 -12 10 -27 C 21 -20 24 -11 21 -6 16 -11 13 -5 10 -2 -3 -10 -16 -6",
	"0 -15 -4 C -10 -9 -1 -6 5 -1 5 4 0 9 -8 8 C -15 8 -19 1 -15 -4",
	"0 12 -1 C 15 -6 22 -10 22 -4 23 2 19 7 16 6 12 5",
	"0 8 3 12 8 12 12 9 11 5 12",
	"3 -17 5 -8 10 -13 12 -18 11",
	"3 -5 10 2 12 7 14 14 13 20 9 18 16 15 17 15 14 13 18 9 18 9 15 7 18 3 17 2 14 1 17 -3 15",
	"1 -23 -10 -17 -12 -21 -16 -14 -13 -17 -10 -10 -10 -21 -8",
	"3 -17 -18 C -14 -23 -10 -24 -9 -24 -13 -20",
])
static var _jaw := Plate.new([
	"0 -20 8 -14 7 -7 16 4 19 18 17 17 25 13 29 0 29 -15 22",
	"2 -18 10 -15 9 -8 18 2 21 16 19 14 25 10 27 0 26 -13 20",
	"3 -9 18 1 21 3 19 7 20 8 23 10 20 14 20 14 24 4 25 -4 23",
	"1 -15 13 -10 19 -12 19",
])
# 鹿骨长吻；分杈鹿角从两侧颞骨长出。
static var _antler := Plate.new([
	"0 4 1 C 7 -17 30 -15 21 -43 30 -35 30 -27 C 35 -28 37 -38 37 -48 43 -36 41 -24 37 -19 49 -30 C 47 -10 25 -9 18 1 10 11",
	"2 6 2 C 9 -10 30 -17 24 -38 29 -30 27 -21 C 35 -23 38 -34 38 -42 40 -31 38 -20 30 -16 44 -23 C 40 -12 19 -11 11 6",
	"3 8 0 C 13 -8 27 -14 26 -28 27 -16 21 -11 31 -16 21 -8",
	"1 18 -4 29 -12 38 -15 26 -9",
])
static var _stag := Plate.new([
	"0 -21 -15 -12 -12 C -9 -21 11 -22 14 -13 23 -17 20 -7 24 0 21 9 13 13 6 32 0 38 -9 32 -15 13 -23 8 -24 -3 -19 -9",
	"1 -19 -12 -10 -9 C -7 -20 11 -18 12 -10 20 -13 17 -6 22 0 19 7 10 10 4 31 0 34 -7 30 -13 12 -20 6 -22 -1 -16 -7",
	"3 -17 -10 -9 -6 C -8 -15 6 -19 12 -8 17 -10 13 -3 18 2 10 8 4 28 0 32 -5 26 -9 12 -16 0",
	"2 -1 -15 -6 -4 -2 3 -6 7 1 26 4 11 2 4 5 -4",
	"0 -19 -4 C -17 -6 -9 -4 -7 4 -9 10 -14 9 -19 4",
	"0 8 4 C 8 -2 18 -7 20 -2 18 7 13 10 9 9",
	"0 -5 14 -1 23 0 31 -5 25",
	"0 6 14 4 27 1 30 2 22",
	"1 -6 -10 0 -4 7 -10 1 -1",
	"0 -3 1 0 -3 3 1 0 8",
	"3 -1 1 0 -1 1 1 0 4",
	"3 -20 3 -11 9 -13 11 -18 7",
	"3 12 10 20 3 17 9",
])
static var _demon := Plate.new([
	"0 -23 -15 -16 -22 -6 -20 0 -30 7 -21 15 -23 26 -13 21 -5 29 0 24 14 16 16 11 26 1 31 -11 27 -16 17 -25 13 -29 0 -22 -4",
	"1 -20 -14 -14 -20 -4 -17 1 -26 7 -18 15 -20 23 -13 17 -4 26 2 21 11 14 13 10 24 2 28 -9 24 -14 15 -22 11 -26 1 -17 -2",
	"2 -19 -13 -11 -17 -3 -12 1 -22 6 -14 18 -16 13 -8 20 -6 15 1 9 8 14 17 8 23 0 26 -9 20 -10 10 -21 7 -15 -1",
	"3 -16 -11 -10 -14 0 -8 9 -13 14 -12 7 -3 1 2 -4 -4 -9 -3",
	"0 -23 -3 -10 -5 -1 3 -5 9 -16 6",
	"0 2 4 13 -6 23 -5 17 6 6 9",
	"0 0 4 5 12 -5 12",
	"0 -16 8 -4 14 6 13 17 8 10 20 0 24 -9 20",
	"3 -17 8 -8 11 -10 23 -13 15",
	"3 9 12 17 8 12 22 11 16",
	"3 -7 12 -3 14 -4 18",
	"3 -2 14 2 14 1 18",
	"3 4 14 8 12 5 18",
	"3 -7 21 -5 18 -2 21 1 19 4 22 7 17 8 21 0 25",
	"0 -5 -12 0 -21 4 -13 1 -9",
	"3 0 -17 2 -13 0 -11",
])
static var _horn := Plate.new([
	"0 10 -10 C 9 -29 33 -15 28 -42 C 50 -19 33 -10 18 -3",
	"2 13 -11 C 13 -26 33 -14 31 -35 C 42 -16 32 -13 18 -6",
	"1 16 -12 25 -17 21 -17 C 33 -21 33 -24 32 -31 C 41 -13 27 -16 22 -10",
	"3 14 -16 C 17 -23 29 -16 32 -30 C 31 -19 19 -19 14 -16",
])
static var _petal := Plate.new([
	"0 0 1 C -19 -13 -8 -21 -12 -34 -2 -29 0 -34 C 10 -28 19 -18 0 1",
	"1 0 -1 C -14 -17 -7 -19 -10 -31 -1 -26 1 -31 C 10 -27 13 -17 0 -1",
	"2 2 -5 C 4 -17 0 -17 1 -28 C 10 -23 10 -16 2 -5",
	"3 5 -12 6 -19 8 -18",
])
static var _lantern := Plate.new([
	"0 -20 -13 -12 -21 -1 -27 14 -20 20 -14 16 9 10 14 15 19 0 24 -16 19 -12 14 -18 8",
	"1 -18 -12 -9 -20 0 -24 15 -16 18 -12 14 7 8 14 12 18 0 21 -12 18 -9 14 -15 7",
	"2 -15 -12 -3 -15 -7 10 -12 6",
	"2 3 -14 15 -11 11 6 6 11",
	"3 -10 -10 -7 -11 -9 3",
	"3 6 -9 13 -9 9 3",
	"0 -17 -15 0 -22 17 -15 0 -18",
	"0 -13 10 1 14 12 9 8 16 -8 16",
	"3 -4 16 6 16 1 18",
])
static var _bird := Plate.new([
	"2 -29 20 C -8 5 -16 -14 -27 -25 -14 -22 -5 -17 -3 -7 C 4 -21 17 -14 23 -9 14 -6 7 5 -6 7 -20 20 -13 8",
	"3 -16 9 C -2 -7 -13 -11 -19 -20 -6 -16 -6 -8 -4 -3 C 3 -16 12 -14 19 -9 9 -8 4 2 -5 3",
	"0 6 -9 11 -10 9 -7",
])
static var _flake := Ink.shape([-1,0, -.5,-.3,-.4,-1,0,-.84, .7,-.25,.7,-.5,1,.3, .4,.2,.4,.9,-1,0])


# 三种剥蚀方向分别从右上、顶端和下颌开始。碎屑也沿这三个方向飞出。
const WIND := [-.51,-1.48,1.26] # 右向为零，顺时针为正的风向角


static func draw(c: CanvasItem, style: int, t: float, _ctx: Dictionary) -> void:
	if t <= .006 or t >= LIFE: return
	var col := PackedColorArray(PALETTES[style])
	if style == 3:
		_wither(c,t,col)
		return
	if style == 4:
		_release(c,t,col)
		return
	var rise := smoothstep(.06,.37,t)
	var settle := smoothstep(.37,.54,t)
	var lift := rise-settle
	var decay := clampf((t-.64)/.58,0,1)
	var k := .12+.88*rise+.13*lift
	var pose := Plate.at(-10+10*rise,30-43*rise-9*lift-8*decay,.55*(1-rise)-.18*lift-.15*decay,k,k)
	if style == 1:
		pose = Plate.at(0,37-43*rise-8*lift-18*decay,-.28*lift+.06,k*.94,k)
	elif style == 2:
		pose = Plate.at(0,22-35*rise-10*lift+19*decay*decay,.14*lift,k*(1+.2*lift),k*(.72+.28*rise))
	if t < .95:
		_smoke(c,style,t,col,pose)
	var jaw := smoothstep(.22,.52,t)-.48*smoothstep(.53,.64,t)
	var hinge := Plate.at(-17,9,.32*jaw)*Plate.at(17,-9+3*jaw)
	if decay < 1:
		if decay > 0:
			_erode(c,style,pose,hinge,decay,col)
		else:
			if style == 0:
				_jaw.paint(c,pose*hinge,col)
				_skull.paint(c,pose,col)
			elif style == 1:
				for side: float in [-1,1]:
					_antler.paint(c,pose*Plate.at(0,-4,.31*side*(1-rise),side,.2+.8*rise),col)
				_stag.paint(c,pose,col)
			else:
				for side: float in [-1,1]:
					_horn.paint(c,pose*Plate.at(0,0,-side*.18*lift,side,1),col)
				_demon.paint(c,pose,col)
		var look := smoothstep(.28,.46,t)-smoothstep(.55,.71,t)
		for side: float in [-1,1]:
			var eye := Vector2(11*side+6,1)
			if style==1: eye = Vector2(side*14,2)
			if style==2: eye = Vector2(side*12,2)
			Ink.glint(c,pose*eye,Vector2(9,3)*look,pose.get_rotation()-.29*side,col[2])
			Ink.glint(c,pose*eye,Vector2(2,5)*look,pose.get_rotation(),col[3])
	if t > .64:
		_dust(c,style,pose,t,col)


static func _smoke(c: CanvasItem, style: int, t: float, col: PackedColorArray, pose: Transform2D) -> void:
	var out := smoothstep(.45,.94,t)
	var grow := smoothstep(.01,.41,t)
	if style == 0:
		# 一缕烟从下颌绕到颅后，上端勾回，和脚下的涡流错开。
		var curl := Ink.cubic(Vector2(16,27),Vector2(-48,31),Vector2(-58,0),Vector2(-34,-27))
		curl.append_array(Ink.cubic(Vector2(-34,-27),Vector2(-20,-43),Vector2(-51,-39),Vector2(-35,-62)).slice(1))
		Plate.sweep(c,curl,col,17*(1-out),grow,out)
		var wisp := Ink.cubic(Vector2(0,29),Vector2(59,16),Vector2(22,-13),pose*Vector2(42,-34))
		Plate.sweep(c,wisp,col,8*(1-out),grow,out,-1)
		var ring := Ink.arc(Vector2(0,30),Vector2(39,9)*grow,t*8,t*8+5.6,.08)
		Plate.sweep(c,ring,col,9*(1-out),1,out)
	elif style == 1:
		# 林火沿鹿角的分叉升腾，叶影在上升中翻面。
		for i: int in 9:
			var u := (t-.038*i)/.61
			if u<=0 or u>=1: continue
			var side := 1 if i%2==0 else -1
			var pos := Vector2(side*(27+13*sin(5*u+i)),30-u*(85+11*sin(i)))
			var k := sin(PI*u)
			var leaf := Ink.cubic(pos+Vector2(-side*7,11),pos+Vector2(10*side,3),pos,pos-Vector2(3,10))
			Plate.sweep(c,leaf,col,9*k,1,0,side)
	else:
		# 鬼面自下砸开火口，短焰比冲出的长焰晚半拍消失。
		for i: int in 7:
			var side := 1 if i%2==0 else -1
			var u := clampf((t-i*.023)/.72,0,1)
			var flame := Ink.cubic(Vector2(-14*side,28),Vector2(28*side,39-i*3),Vector2((30+i*4)*side,19),
					Vector2((56-i*5)*side,-46+i*11))
			Plate.sweep(c,flame,col,(18-i)*sin(u*PI),smoothstep(0,.47,u),smoothstep(.28,1,u),side)


# 切口以局部风向为横轴，锯齿朝向不随画布缩放变化。每帧最多处理一个骨相。
static func _edge(step: int, row: int) -> Vector2:
	var x := 62.0 - 124.0*step/CUTS + 5.2*sin(15.1*row+step*.93)+2.4*cos(3.4*row)
	return Vector2(x,row*4)


static func _erode(c: CanvasItem, style: int, pose: Transform2D, hinge: Transform2D, u: float, col: PackedColorArray) -> void:
	var frame := floori(u*CUTS)
	var wind := Transform2D(WIND[style],Vector2.ZERO)
	var mask := PackedVector2Array([Vector2(-80,-76)])
	for row: int in range(-18,19):
		mask.append(_edge(frame,row))
	mask.append(Vector2(-80,76))
	mask = wind*mask
	if style==0:
		_cut(c,_jaw,hinge,pose,mask,col)
		_cut(c,_skull,Transform2D.IDENTITY,pose,mask,col)
	else:
		for s: float in [-1,1]:
			if style==1:
				_cut(c,_antler,Plate.at(0,-4,0,s,1),pose,mask,col)
			else:
				_cut(c,_horn,Plate.at(0,0,0,s,1),pose,mask,col)
		_cut(c,_stag if style==1 else _demon,Transform2D.IDENTITY,pose,mask,col)


static func _cut(c: CanvasItem, part: Plate, local: Transform2D, pose: Transform2D,
		mask: PackedVector2Array, col: PackedColorArray) -> void:
	for i: int in part.paths.size():
		var pieces := Geometry2D.intersect_polygons(local*part.paths[i],mask)
		for piece: PackedVector2Array in pieces:
			if piece.size()<3: continue
			var points := pose*piece
			# 尖牙和细刻纹被切到尖端时可能只剩共线点，跳过零面积的残片。
			var indices := Geometry2D.triangulate_polygon(points)
			if indices.is_empty(): continue
			RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),indices,points,
					PackedColorArray([col[part.slots[i]]]),PackedVector2Array())


static func _dust(c: CanvasItem, style: int, pose: Transform2D, t: float, col: PackedColorArray) -> void:
	var wind := Transform2D(WIND[style],Vector2.ZERO)
	for i: int in 98:
		var row := i*7%15-7
		var step := 5 + i%12
		var birth := .64+.58*step/CUTS
		var u := (t-birth)/.39
		if u<=0 or u>=1: continue
		var chip := _edge(step,row)
		if style==0 and chip.length_squared()>1080: continue
		var seed := sin(i*37.32)
		var drift := Vector2((38+seed*28)*u,17*sin(i*7+u*3.2)*u)
		if style==2: drift.x *= u*1.27
		var at := pose*(wind*(chip+drift))
		var size := (2.4+seed*1.58)*(1-u)
		if size < .23: continue
		var slot := 1+i%3
		var transform := Plate.at(at.x,at.y,seed*4+u*7,size*1.5,size)
		c.draw_colored_polygon(transform*_flake,col[slot])


static func _wither(c: CanvasItem, t: float, col: PackedColorArray) -> void:
	var unfurl := smoothstep(.03,.49,t)
	var wilt := smoothstep(.5,1.05,t)
	var end := smoothstep(1.04,LIFE,t)
	var base := Vector2(-5,39)
	var bud := Vector2(8-14*unfurl+23*wilt,26-45*unfurl+42*wilt)
	var stem := Ink.cubic(base,Vector2(-29,0),Vector2(13,-4),bud)
	Plate.sweep(c,stem,col,7,unfurl,1.0-(1-wilt)*(1-wilt))
	for i: int in 13:
		var u := clampf((t-.54-.035*i)/.52,0,1)
		var angle := (i*2.4-PI)*unfurl+.41*wilt
		var k := (.17+.85*unfurl)*(1-u*u)*(1.0-.041*i)
		if k < .032: continue
		var fall := bud+Vector2(34*u*sin(i*17+u*2),42*u*u-16*sin(PI*u))
		_petal.paint(c,Plate.at(fall.x,fall.y,angle+u*3.5,k,k),col)
		if i%2==0:
			var ray := Vector2.from_angle(angle-.5*PI)
			Ink.glint(c,fall+ray*k*14,Vector2(6,2)*k,ray.angle(),col[3])
	for j: int in 3:
		var u := (t-.61-j*.103)/.65
		if u<=0 or u>=1: continue
		var ring := Ink.arc(base,Vector2(50,13)*u,j*3+4*u,j*3+4*u+5.58,-.07)
		Plate.sweep(c,ring,col,10*(1-u)*(1-end),1,u*.4)


static func _release(c: CanvasItem, t: float, col: PackedColorArray) -> void:
	var enter := smoothstep(.01,.33,t)
	var break_out := smoothstep(.42,.68,t)
	var leave := smoothstep(.85,LIFE,t)
	var pos := Vector2(7*sin(7*t),31-21*enter)
	var k := enter*(1-break_out)
	if k>.035:
		_lantern.paint(c,Plate.at(pos.x,pos.y,.18*sin(t*12),k,k),col)
		Ink.glint(c,pos,Vector2(25,12)*break_out,.42,col[3])
	var trail := Ink.cubic(Vector2(4,16),Vector2(-69,-32),Vector2(29,9),Vector2(26,-61))
	var u := smoothstep(.39,1.4,t)
	Plate.sweep(c,trail,col,17*(1-leave),u,leave)
	Ink.stroke(c,trail,col[2],4*(1-leave),leave,u,11)
	var flight := trail[roundi(u*32)]
	var flutter := sin(t*16)
	var size := break_out*(1-leave)
	if size>.035:
		_bird.paint(c,Plate.at(flight.x,flight.y,.28*flutter-.45,size,size*(1+.29*flutter)),col)
	for i: int in 7:
		var v := (t-.43-i*.064)/.58
		if v<=0 or v>=1: continue
		var star := pos+Vector2(34*sin(i*7+v*2),-63*v)
		Ink.glint(c,star,Vector2(3,8)*sin(PI*v),.41,col[3])
