extends RefCounted

## 突击。战号的吹口、号身与声压分开运动；两款自由稿分别以烈马和俯冲隼表现突进。
const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const Plate = preload("res://scripts/battle/hand_drawn/keyword_plate.gd")
const Horn = preload("res://scripts/battle/hand_drawn/war_horn.gd")
const NAMES := ["破晓战号", "沧海螺", "青龙引", "焚鬃", "猎隼破阵", "锻金回响·3D", "裂帛战号", "朱金破阵", "霆枪破阵"]
const LIFE := 1.32 # 从抬起到残风消散的战斗秒数
const PALETTES := [
	[Color("591932"), Color("e74939"), Color("ffb435"), Color("fff5bd")], # 莓釉与鎏金
	[Color("241940"), Color("7655c7"), Color("55e8da"), Color("fff6d0")], # 紫贝内壁与碧浪
	[Color("0b2935"), Color("139a82"), Color("ffb13b"), Color("fcffcd")], # 翠玉与龙鳞
	[Color("36112c"), Color("dc283e"), Color("ff7329"), Color("fff0a1")], # 火鬃与余烬
	[Color("1b1537"), Color("5953bb"), Color("50ceff"), Color("f2fffa")], # 风羽与寒刃
]

static var _shell := Plate.new([
	"0 -44 12 -42 5 -37 6 -30 0 -32 -11 -23 -8 -22 -21 -14 -17 -8 -32 0 -23 C 11 -23 19 -19 25 -22 32 18 18 17 14 24 7 21 C -11 34 -21 14 -32 11",
	"1 -42 10 -40 7 -36 8 -27 1 -29 -7 -22 -5 -15 -13 -9 -17 -7 -27 -1 -20 C 12 -22 19 -17 23 -19 27 16 17 14 12 21 5 18 C -10 29 -21 11 -31 9",
	"2 -21 -8 -20 -18 -14 -14 -18 -7",
	"2 -40 8 -27 3 -25 -3 -21 5 -18 9 -27 6",
	"2 -23 0 C -19 -20 9 -27 14 -4 C 6 -13 -10 -14 -13 -6 C -22 6 -6 18 1 10 C 10 1 0 -8 -6 -2 C -11 3 -4 8 -2 3 C -3 10 -14 6 -11 -3 C -6 -16 16 -7 10 7 C 4 26 -25 19 -23 0",
	"3 -23 0 C -19 -18 3 -24 12 -8 C 0 -20 -16 -12 -23 0",
	"3 -9 -6 C -1 -13 12 -5 10 3 C 8 -4 1 -9 -9 -6",
	"0 -16 3 C -13 22 13 14 11 0 C 18 18 -16 30 -16 3",
	"3 -6 -23 -3 -19 -7 -18",
	"3 -34 7 -29 5 -27 6",
	"2 9 -17 24 -20 17 -4",
])
static var _dragon := Plate.new([
	"0 -48 -5 -42 -6 -40 -3 0 -6 -3 -12 8 -9 0 -20 19 -12 31 -17 29 14 17 12 4 20 8 12 -3 14 1 6 -39 3 -43 6 -48 5",
	"2 -46 -4 -43 -4 -42 -1 0 -3 1 4 -42 1 -44 4 -46 4",
	"1 -41 0 -5 -2 -7 3 -41 1",
	"3 -46 -4 -44 -4 -44 2 -46 1",
	"2 -32 -4 -27 -5 -28 5 -33 5",
	"2 -20 -5 -15 -5 -16 6 -20 5",
	"3 -32 -3 -29 -4 -30 0 -32 1",
	"3 -19 -4 -16 -4 -17 0 -19 0",
	"1 -3 -4 6 -4 1 -9 14 -5 6 -15 20 -10 28 -12 24 11 17 10 9 15 12 8 1 11 5 5 -3 4",
	"2 -8 -6 -4 -8 -4 7 -8 6",
	"3 -8 -6 -5 -7 -6 -1 -8 2",
	"2 -9 -22 C 2 -14 9 -18 19 -10 13 -16 22 -13 25 -7 C 14 -7 -5 -10 -9 -22",
	"2 0 -5 14 -3 22 -6 18 2 11 6 13 1 8 3",
	"0 8 -2 17 -4 13 0 11 0",
	"3 12 -2 16 -4 13 -1",
	"2 7 7 15 4 12 9",
	"3 13 -13 7 -14 18 -11",
	"2 -3 18 C 6 16 5 10 21 9 C 11 11 7 21 -3 18",
])
# 喇叭口各色壁的厚度随透视变化。右侧明边比内膛窄。
static var _lip := Plate.new([
	"0 0 -24 C 16 -26 19 22 1 24 C -19 27 -20 -22 0 -24",
	"2 0 -22 C 13 -24 16 21 1 22 C -16 24 -17 -21 0 -22",
	"1 -12 3 C -9 15 -2 19 7 16 C 1 27 -11 18 -12 3",
	"3 -12 -2 C -11 -29 14 -32 12 3 C 7 -17 -4 -23 -12 -2",
	"0 1 -18 C 12 -18 13 18 2 18 C -9 18 -11 -16 1 -18",
	"1 -6 -6 C -6 6 3 15 8 7 C 5 23 -9 16 -6 -6",
	"2 -3 8 C 0 12 3 14 6 12 C 3 18 -1 14 -3 8",
	"3 2 22 C 11 18 10 13 12 6 C 12 16 8 21 2 22",
])

static var _stallion := Plate.new([
	"0 30 16 22 17 16 10 5 5 C 4 18 -6 25 -17 33 -12 23 -37 30 C -20 12 -26 -1 -11 -14 -29 -16 -9 -21 -14 -32 2 -26 8 -37 12 -24 23 -21 19 -17 24 -8 35 4 33 13",
	"1 -32 25 C -12 10 -24 1 -4 -17 -16 -17 -3 -21 -9 -28 3 -22 7 -31 10 -21 20 -20 15 -17 20 -6 32 5 32 10 26 13 18 7 -1 0 C 6 9 -3 20 -10 24 -4 13",
	"2 -30 18 C -8 -1 -23 -6 3 -18 C -15 1 4 -2 -21 17 -14 7",
	"2 9 -20 18 -20 13 -16 17 -6 30 4 25 4 16 -2 13 -10 8 -7 -4 -11",
	"3 7 -16 15 -18 12 -13",
	"0 7 -11 15 -12 11 -7 7 -8",
	"3 10 -10 14 -12 12 -9",
	"0 2 -7 5 -2 18 5 14 5 9 4 12 7 -3 1",
	"0 26 5 32 5 30 8",
	"2 -14 25 C -3 17 2 10 0 6 C 4 11 -1 22 -14 25",
	"3 -13 5 -12 -3 1 -16 -5 -6",
	"2 -6 -27 2 -20 -1 -20",
])
static var _falcon := Plate.new([
	"0 -29 -26 -10 -19 C 6 -18 17 -9 17 9 22 20 19 29 13 34 11 24 -2 23 -9 14 -21 13 -17 6 -30 2 -12 -4",
	"1 -24 -23 -2 -15 C 9 -12 15 -4 15 10 8 21 -3 19 -15 9 -7 8 -22 0 -7 -2",
	"3 -19 -20 C 7 -15 16 -8 14 8 12 13 8 9 6 2 -2 12 0 5 -15 0 -5 -2",
	"2 9 10 C 21 9 24 22 14 31 14 23 4 20 2 15",
	"0 10 15 15 12 14 16",
	"0 -11 -8 11 3 12 8 1 6",
	"2 1 0 9 4 6 5 3 4",
	"3 -7 10 0 18 -8 15",
])
static var _pinion := Plate.new([
	"0 -4 1 C 9 -22 30 -11 47 -49 45 -23 40 -16 48 -22 41 -7 34 -1 41 -4 30 6 23 7 29 10 4 14",
	"1 -2 2 C 11 -18 32 -13 45 -40 42 -20 31 -10 43 -17 35 -5 22 0 34 -1 22 4 17 5 23 8 5 11",
	"2 2 1 C 21 -21 28 -8 44 -38 C 35 -11 24 -11 16 -5 26 -8 8 2",
	"3 21 -11 C 35 -19 40 -29 44 -38 C 39 -21 34 -17 21 -11",
	"2 13 4 30 -5 23 1",
])


static func draw(c: CanvasItem, style: int, t: float, ctx: Dictionary) -> void:
	if t <= .005 or t >= LIFE: return
	var colors := PackedColorArray(PALETTES[style])
	if style == 0:
		Horn.draw(c,ctx.pose,t,colors)
		return
	if style >= 3:
		_charge(c, style, t, colors)
		return
	var fade := smoothstep(LIFE-.20, LIFE, t)
	var body := colors.duplicate()
	for i: int in body.size():
		body[i] = Color(body[i], 1.0-fade)
	var rise := smoothstep(.01, .28, t)
	var recoil := rise - smoothstep(.28, .45, t)
	var call := smoothstep(.30, .39, t) - smoothstep(.39, .66, t)
	var aim := -1.09
	var turn := 1.87*(1-rise) - .36*recoil + .25*sin(9*t)*rise
	var pos := Vector2(-3-21*(1-rise), -15+26*(1-rise)-11*recoil)
	var size := .12 + .86*rise + .08*recoil - .16*fade
	var lip := Vector2(28,0)
	var facing := 1.0
	if style == 1:
		aim = .65
		turn = -1.83*(1-rise) + .34*recoil
		pos = Vector2(6+23*(1-rise), -16+23*(1-rise)-10*recoil)
		lip.x = 24
		facing = -1.0
	var angle := aim + turn - facing*.06*call + fade*.25
	var axis := Vector2.from_angle(angle) * facing
	pos += Vector2(0,10*fade) - axis * (3*call)
	var pose := Plate.at(pos.x,pos.y,angle,size*facing,size)
	var mouth := pose*lip
	var swell := .82 + call*.26 + .16*recoil
	var rim := pose * Plate.at(lip.x,0,0,(.64+.35*rise+.19*call),swell)
	if style == 1:
		_shell.paint(c,pose,body)
	else:
		_ribbons(c,pose,t,body)
		_dragon.paint(c,pose,body)
		rim = rim * Plate.at(0,0,0,.79,.79)
	_lip.paint(c,rim,body)
	if t < .66:
		Ink.glint(c,rim*Vector2(-4,-20),Vector2(11,6)*(rise-smoothstep(.31,.53,t)),angle+.35,colors[3])
	for j: int in 3:
		var u := (t-.30-.196*j)/.626
		if u <= 0 or u >= 1: continue
		var emit := Plate.at(mouth.x,mouth.y,aim+turn*(1-u),facing,1)
		_blast(c,style,emit,u,j,colors)


static func _ribbons(c: CanvasItem, p: Transform2D, t: float, col: PackedColorArray) -> void:
	for i: int in 5:
		var a := p * Vector2(-7,4)
		var f := sin(12*t-i*.81)
		var b := a+Vector2(3,24)
		var d := a+Vector2(-27+i*2,19+4*f)
		var e := a+Vector2(-32+i*6+f*10,39-3*i)
		var line := Ink.cubic(a,b,d,e)
		var w := 3.3
		Ink.stroke(c,line,col[0],w+2,0,1,0,0,.19)
		Ink.stroke(c,line,col[1],w,.02,.98,0,0,.23)
		Ink.stroke(c,line,col[2],w*.21,.27,.94,w*.21)
		Ink.stroke(c,line,col[0],w*.29,.78,1.0,0,.93)


static func _blast(c: CanvasItem, style: int, p: Transform2D, u: float, j: int, col: PackedColorArray) -> void:
	# 匀速段保持两波的间距，末段前沿减速、破口继续撕开。
	var force := smoothstep(0,.12,u)*(1-smoothstep(.55,1,u))
	var front := 12.0+91*(u+.38*u*(1-u))
	var h := 14.0+40*u
	var tear := smoothstep(.42,1,u)
	var x := front - 5*j
	var weight := (14.0-2*j)*force
	if style == 1:
		# 海螺的浪头侧卷。卷心随气浪前移，浪尾留下大片空白。
		var q := p*Plate.at(x,0,0,1,1 if j!=1 else -.81)
		var curl := Ink.cubic(Vector2(-24,h),Vector2(6,h*.46),Vector2(6,-h*.92),Vector2(-9,-h*.88))
		curl.append_array(Ink.cubic(Vector2(-9,-h*.88),Vector2(-26,-h*.84),Vector2(-19,-h*.24),Vector2(-9,-h*.51)).slice(1))
		Plate.sweep(c,q*curl,col,weight*1.14,1,.85*tear)
		Ink.stroke(c,q*curl,col[3],weight*.32,.08,.45,weight*.73)
	else:
		# 龙吟的斜锋沿长轴劈开，短刃在另一侧脱落。
		var shear := p*Ink.cubic(Vector2(x-38,-h),Vector2(x-2,-h*.62),Vector2(x+11,2),Vector2(x-10,h*1.32))
		Plate.sweep(c,shear,col,weight*1.14,1-.08*tear,.68*tear)
		Ink.stroke(c,shear,col[2],weight*.34,.23+.26*tear,.69,-weight*.79)
	for k: int in 2:
		var at := p*Vector2(x+6-k*16,h*(.5 if k==0 else -1.13))
		Ink.glint(c,at,Vector2(9,3.1)*force,p.x.angle()+.26*k,col[3] if k==0 else col[2])


static func _charge(c: CanvasItem, style: int, t: float, col: PackedColorArray) -> void:
	var rear := smoothstep(0,.34,t)
	var dart := smoothstep(.35,.56,t)
	var exit := smoothstep(.73,1.13,t)
	var k := (.12+.85*rear+.18*sin(dart*PI))*(1-exit)
	if k > .035:
		if style == 3:
			var pose := Plate.at(-6-12*rear+23*dart+48*exit,24-32*rear+10*dart-20*exit,-.57*rear+.7*dart,k,k)
			for i: int in 6:
				var start := pose * Vector2(2,-16+7*i)
				var trail := Ink.cubic(start+Vector2(-45-19*dart,-19+7*i),start+Vector2(-21,9*sin(19*t+i)),start+Vector2(-34,-18+11*cos(23*t+i)),start)
				Plate.sweep(c,trail,col,(13-i*.87)*k)
			_stallion.paint(c,pose,col)
		else:
			var pose := Plate.at(14-26*rear+16*dart+23*exit,-36+17*rear+26*dart+51*exit,.68-1.28*dart,k,k)
			for s: float in [-1.0,1.0]:
				var beat := sin(t*10+s*.28)
				_pinion.paint(c,pose*Plate.at(-4,3,s*(.54*beat-.48*dart),s*(.46+.54*rear),.9),col)
			_falcon.paint(c,pose,col)
	for i: int in 4:
		var u := (t-.32-i*.088)/.7
		if u <= 0 or u >= 1: continue
		var trail := Ink.cubic(Vector2(-66,32-i*9),Vector2(-25,26-i*12),Vector2(25,46-i*9),Vector2(65,-28-i*8))
		if style == 4:
			trail = Ink.cubic(Vector2(19-i*12,-71),Vector2(-50+i*17,-4),Vector2(-9,47-i*6),Vector2(48+i*5,63-i*7))
		Plate.sweep(c,trail,col,10*(1-u),smoothstep(0,.55,u),smoothstep(.12,1,u))
