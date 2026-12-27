extends RefCounted

## 启咒。前两本沿书脊翻页，第三本沿经折逐扇展开；游离的纸片沿各自的折痕翻面。
const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const Plate = preload("res://scripts/battle/hand_drawn/keyword_plate.gd")
const NAMES := ["日轮书", "绯蝶秘典", "青篆经折", "星羽落笔", "窥梦", "带扣飞页·3D", "翻墨启章", "星火启咒", "浮页魔典"]
const LIFE := 1.46 # 从书脊露出到最后一片纸消失的战斗秒
const PALETTES := [
	[Color("21133f"),Color("7541bc"),Color("ffb83d"),Color("fff4bf")], # 紫革、金箔、羊皮纸
	[Color("321338"),Color("c42a58"),Color("ff8772"),Color("fff1d2")], # 赤蝶、粉绢
	[Color("0c2344"),Color("097575"),Color("52efbf"),Color("fff2be")], # 青绿经笺
	[Color("251744"),Color("4934c2"),Color("66caff"),Color("fff7cb")], # 靛蓝星墨
	[Color("2d133f"),Color("af2e94"),Color("ff984c"),Color("fff3bc")], # 暮色与金瞳
]

# 书脊一侧。书角、下方页层、上面的单页可分开翻。
static var _cover := Plate.new([
	"0 -2 -13 C 9 -22 22 -18 34 -22 44 8 42 15 C 30 18 15 12 3 22 -2 21",
	"1 0 -11 33 -19 42 10 40 13 C 25 16 16 11 1 20",
	"2 31 -16 34 -17 40 9 33 10 37 7",
	"2 38 10 40 11 39 13 32 13",
	"0 0 7 41 6 40 11 C 22 15 15 9 0 19",
	"2 1 10 39 5 38 10 C 25 13 17 7 1 17",
	"3 4 14 C 18 6 24 11 35 9 C 21 12 18 9 4 14",
])
static var _leaf := Plate.new([
	"0 0 -14 C 10 -25 24 -18 32 -24 40 7 C 25 12 15 4 0 15",
	"3 1 -13 C 11 -23 22 -16 31 -22 38 6 C 26 10 16 2 1 13",
	"2 1 -13 C 5 -18 11 -19 15 -19 C 4 -14 10 -1 3 10 1 13",
	"1 6 -12 C 11 -18 25 -16 29 -18 C 24 -12 13 -13 6 -12",
	"1 9 -9 13 -11 15 -6 11 -4",
	"0 15 -11 28 -13 30 -12 16 -9",
	"1 17 -7 29 -9 25 -7 18 -6",
	"1 9 0 15 -3 31 -5 30 -3 15 -1",
	"1 10 3 22 0 23 1 11 4",
	"2 31 4 36 0 37 5",
])
static var _rose := Plate.new([
	"0 0 -9 C 6 -26 24 -17 37 -31 34 -14 42 -17 39 2 46 6 C 36 16 19 7 1 19",
	"1 1 -9 C 8 -24 27 -17 34 -26 30 -10 40 -14 37 3 42 6 C 30 13 18 6 2 16",
	"2 5 8 C 6 -21 23 -13 32 -22 28 -8 36 -10 34 0 C 23 7 19 2 5 8",
	"3 4 11 C 7 -11 15 -11 27 -16 24 -8 30 -8 26 0 C 17 -1 11 3 4 11",
	"1 10 2 C 12 -6 20 -7 24 -12 C 20 -4 16 -4 10 2",
	"0 17 -1 23 -5 23 -2",
	"3 32 5 37 3 36 6",
])
static var _slip := Plate.new([
	"0 -1 -21 15 -24 16 20 0 17",
	"3 1 -20 14 -22 14 18 1 16",
	"1 1 -20 4 -20 3 16 1 16",
	"1 7 -16 11 -17 12 -12 7 -11",
	"0 8 -9 11 -10 10 -6 12 -5 8 -3",
	"1 7 0 12 -2 11 1 8 3",
	"0 8 5 10 4 12 8 8 10",
	"1 5 12 14 13 14 16 4 15",
])
# 三枚主符用各自的剪影，日蚀、蝶印和盘龙篆。
static var _sun := Plate.new([
	"0 -3 24 -8 10 C -28 1 -17 -15 -8 -16 -13 -7 -6 -9 0 -25 5 -10 13 -6 10 -17 C 28 -3 12 8 5 11 1 25",
	"2 -1 21 -6 9 C -22 1 -17 -10 -11 -13 -14 -5 -5 -7 0 -21 4 -8 15 -4 13 -12 C 23 1 7 8 4 9",
	"3 -1 -16 2 -5 13 -2 3 2 0 15 -3 2 -13 -2 -3 -5",
	"0 -4 -2 0 -7 4 -2 0 4",
	"3 -1 -2 0 -5 2 -2 0 1",
	"1 -14 3 -7 3 -5 7",
	"1 6 6 8 2 13 2",
])
static var _butterfly := Plate.new([
	"0 0 -4 C 4 -18 21 -12 28 -22 26 -8 21 1 14 3 C 22 7 16 15 22 20 9 16 3 8 0 4",
	"1 1 -3 C 8 -16 19 -11 26 -18 C 24 -5 22 -1 10 3 C 19 5 13 11 18 16 8 12 3 7 1 3",
	"2 3 -2 C 8 -12 18 -10 22 -14 17 -4 10 -1 3 1",
	"3 5 -2 11 -8 16 -9 10 -4",
	"3 6 4 12 5 14 12",
	"0 16 -4 22 -9 21 -5",
])
static var _seal := Plate.new([
	"0 -18 -19 12 -23 20 -16 14 -11 20 9 15 20 -9 24 -17 19 -12 10 -21 3 -16 -5",
	"2 -15 -17 12 -20 17 -16 4 -11 5 -7 13 -9 17 7 13 16 -9 21 -14 18 8 12 11 6 4 8 -7 16 -8 9 -17 3 -12 -5",
	"0 -10 -14 4 -16 -3 -10 -2 -6 -9 -4",
	"0 -10 1 0 -3 1 2 -6 5",
	"3 -8 -18 10 -19 0 -13",
	"3 0 -12 4 -15 2 6 -4 11",
	"3 -1 17 11 10 10 14",
])
static var _quill := Plate.new([
	"0 -3 30 C 3 -7 -9 -21 22 -44 18 -32 27 -38 C 23 -21 27 -11 13 -8 20 -9 12 2 4 6 1 27",
	"1 -2 28 C 5 -12 -6 -18 19 -39 15 -29 24 -35 C 21 -22 21 -13 10 -7 16 -7 4 4",
	"2 2 1 C 7 -16 4 -24 18 -36 13 -20 11 -12 2 1",
	"3 -2 26 C 5 -3 8 -14 17 -29 C 6 -2 3 14 -2 26",
	"2 11 -10 19 -26 21 -31 18 -17",
	"2 7 -4 15 -7 6 1",
	"2 -3 29 0 14 4 13 1 25",
])
static var _iris := Plate.new([
	"0 -35 4 -25 -8 -29 -18 -17 -13 -12 -20 -8 -15 C 6 -19 16 -8 32 -17 29 -8 38 -10 C 18 12 8 22 -16 10 -23 15 -23 8",
	"1 -32 2 -21 -6 -24 -14 -16 -10 -12 -15 -9 -11 C 4 -17 16 -4 29 -14 26 -6 33 -8 C 7 19 -6 13 -26 3",
	"0 -28 2 C -13 -10 12 -13 29 -4 C 14 10 -9 15 -28 2",
	"3 -23 1 C -10 -6 13 -9 24 -4 C 9 9 -7 11 -23 1",
	"2 -10 -4 C -12 14 13 8 10 -6",
	"0 -2 -7 C -9 6 3 14 4 -7",
	"3 0 -4 6 -9 4 -3",
])


static func draw(c: CanvasItem, style: int, t: float, _ctx: Dictionary) -> void:
	if t <= .008 or t >= LIFE: return
	var col := PackedColorArray(PALETTES[style])
	if style == 3:
		_write(c,t,col)
		return
	if style == 4:
		_dream(c,t,col)
		return
	var enter := smoothstep(0,.32,t)
	var unfold := smoothstep(.12,.48,t)
	var jump := unfold - smoothstep(.46,.63,t)
	var shed := smoothstep(.79,1.055,t)
	var angle := -.13 + .47*(1-enter) + .15*jump
	var y := 31-17*enter-7*jump
	if style == 1:
		angle = -.91*(1-enter)+.26*enter-.12*jump
		y -= 6*jump
	elif style == 2:
		angle = .12-.25*unfold
		y += 4*enter
	var k := (.08+.90*enter+.09*jump)*(1-shed)
	var spine := Plate.at(0,y,angle,k,k)
	if t > .28 and t < 1.19:
		_magic(c,style,t,col)
	if k > .045:
		if style == 2:
			for i: int in 6:
				var extent := smoothstep(.04+i*.042,.40+i*.045,t)
				var flip := 1 if i%2==0 else -1
				var fold := .18+.82*extent
				var x := (i-3)*14*fold
				var panel := Transform2D(Vector2(fold,-flip*(.56-.40*extent)),Vector2(.06,1),Vector2(x,flip*2))
				_slip.paint(c,spine*panel,col)
		else:
			for side: float in [1.0,-1.0]:
				var opened := smoothstep(.07,.39+(0 if side>0 else .09),t)
				var half := spine*Plate.at(0,0,side*(opened-1)*.86,side*(.12+.88*opened),1)
				_cover.paint(c,half,col)
				if style == 0:
					_leaf.paint(c,half,col)
				else:
					_rose.paint(c,half,col)
			for j: int in 4:
				var f := (t-.09-.081*j)/.327
				if f <= 0 or f >= 1: continue
				var edge := Vector2(cos(f*PI),-sin(f*PI)*.97)
				var page := Transform2D(edge,Vector2(.08,1),Vector2.ZERO)
				if absf(page.determinant()) < .065: continue
				_leaf.paint(c,spine*page,col)
	if t > .735:
		_scatter(c,style,t,col)


static func _magic(c: CanvasItem, style: int, t: float, col: PackedColorArray) -> void:
	var u := smoothstep(.28,.56,t)
	var launch := smoothstep(.8,1.19,t)
	var bounce := u - smoothstep(.56,.73,t)
	var k := u*(1-launch)+bounce*.22
	if k < .04: return
	var pos := Vector2(0,-31*u-2*bounce-25*launch)
	var pose := Plate.at(pos.x,pos.y,-.18+.23*u,k,k)
	if style == 0:
		for i: int in 9:
			var ray := Vector2.from_angle(i*TAU/9+.4*t)
			Ink.glint(c,pos+ray*(24+12*launch),Vector2(8 if i%3==0 else 4,2)*k,ray.angle(),col[2])
		for i: int in 2:
			var a := t*4+i*PI
			var ring := Ink.arc(pos,Vector2(23,21)*k,a,a+2.68,.4)
			Plate.sweep(c,ring,col,4.8*k)
		_sun.paint(c,pose,col)
	elif style == 1:
		for side: float in [-1,1]:
			var wave := sin(22*t+side*.32)
			var wing := pose*Plate.at(0,0,side*(wave*.29-.17),side*(.72+.28*wave),1)
			_butterfly.paint(c,wing,col)
			var rune := pose*Ink.cubic(Vector2.ZERO,Vector2(-6*side,-24),Vector2(24*side,-18),Vector2(14*side,-30))
			Ink.stroke(c,rune,col[3],2.5*k)
		Ink.glint(c,pos,Vector2(4,16)*k,.03,col[3])
	else:
		for i: int in 2:
			var wind := Ink.arc(pos+Vector2(0,i*14-3),Vector2(35,11)*k,t*7+i*PI,t*7+i*PI+4.8,-.29)
			Plate.sweep(c,wind,col,7*k)
		_seal.paint(c,pose*Plate.at(0,0,.68*(1-u)-.35*launch,.93,1.08),col)
	Ink.glint(c,pos+Vector2(12,-12),Vector2(14,10)*bounce,.14,col[3])


static func _scatter(c: CanvasItem, style: int, t: float, col: PackedColorArray) -> void:
	for i: int in 15:
		var u := (t-.74-.014*i)/.52
		if u <= 0 or u >= 1: continue
		var side := 1 if i%2==0 else -1
		var seed := sin(17.3*i)
		var pos := Vector2(side*(13+seed*9),13)
		var turn := side*u*3.7
		if style == 0:
			pos.x += side*(31+seed*22)*u
			pos.y -= (48+20*sin(12*i))*sin(2.4*u)+u*19
		elif style == 1:
			pos.x += side*(38*u+17*sin(u*7+i)*u)
			pos.y -= (72+seed*21)*u
			turn = cos(8*u+i)*1.3
		else:
			pos.x = (16+u*30)*cos(i*4+u*6)
			pos.y -= u*(86+seed*24)
			turn = -u*2.5 + seed
		var k := (.61+seed*.18)*smoothstep(0,.13,u)*(1-smoothstep(.51,1,u))
		if k < .05: continue
		if style == 1 and i%3==0 and u>.32:
			for s: float in [-1,1]:
				_butterfly.paint(c,Plate.at(pos.x,pos.y,turn*.35,s*k*(.32+.14*sin(20*u)),k*.52),col)
			continue
		# 一张纸沿长边起伏，压扁翻面时留一道亮脊。
		var w := (9.0 if style==2 else 16.0)*cos(u*9+i)
		var pose := Plate.at(pos.x,pos.y,turn,k,k)
		var paper := PackedVector2Array()
		for j: int in 9:
			var v := j/8.0
			var curl := 4*sin(5*v+u*11+i)
			paper.append(pose*Vector2(curl-w*.5,v*28-14))
			paper.append(pose*Vector2(curl+w*.5,v*28-11))
		Ink.strip(c,col[3] if w>0 else col[2],paper)
		if absf(w)*k > 4.0:
			# 字迹贴着弯曲纸面，纸翻到背面后仍保留一道边饰。
			for line: int in [4,8,10]:
				var l := paper[line]
				var r := paper[line+1]
				c.draw_line(l.lerp(r,.21),l.lerp(r,.72 if line==10 else .88),col[1],k*1.75)
		Ink.stroke(c,Ink.cubic(paper[0],paper[4],paper[12],paper[16]),col[1],k*3)


static func _write(c: CanvasItem, t: float, col: PackedColorArray) -> void:
	var u := smoothstep(.02,1.01,t)
	var exit := smoothstep(.94,LIFE,t)
	var writing := Ink.cubic(Vector2(-39,21),Vector2(-5,14),Vector2(41,-52),Vector2(0,-38))
	writing.append_array(Ink.cubic(Vector2(0,-38),Vector2(-56,-13),Vector2(46,11),Vector2(20,30)).slice(1))
	writing.append_array(Ink.cubic(Vector2(20,30),Vector2(-12,54),Vector2(-56,-10),Vector2(39,-2)).slice(1))
	Plate.sweep(c,writing,col,13*(1-exit),u,exit)
	Ink.stroke(c,writing,col[2],2.6*(1-exit),maxf(exit,u-.46),u,-8)
	for i: int in 11:
		var p := i*.087
		if u < p or p < exit: continue
		var star := writing[roundi(p*96)]+Vector2(10*sin(i*5),-24*(u-p))
		Ink.glint(c,star,Vector2(4,9)*sin(PI*(u-p))*(1-exit),u+i,col[3])
	var k := smoothstep(0,.18,t)*(1-smoothstep(.9,1.18,t))
	if k < .03: return
	var nib := writing[roundi(96*u)]
	var pose := Plate.at(nib.x,nib.y,.32*sin(9*t)+.14,k,k)
	_quill.paint(c,pose*Plate.at(2,-28),col)
	Ink.glint(c,nib,Vector2(11,8)*k,-.39,col[3])


static func _dream(c: CanvasItem, t: float, col: PackedColorArray) -> void:
	var open := smoothstep(.2,.49,t)
	var close := smoothstep(.83,1.14,t)
	var blink := open-close
	var enter := smoothstep(0,.31,t)
	var end := smoothstep(1.0,LIFE,t)
	var center := Vector2(0,9-17*open-26*end)
	for i: int in 7:
		var a := i*TAU/7+t*.72+end*2
		var radius := Vector2(41+13*end,26+end*21)*enter
		var tuft := Ink.cubic(center+Vector2.from_angle(a)*radius,center+Vector2.from_angle(a+.37)*radius*1.7,
				center+Vector2.from_angle(a+1.65)*radius*1.24,center+Vector2.from_angle(a+1.4)*radius*.4)
		Plate.sweep(c,tuft,col,(11+3*sin(i))*enter*(1-end),1,end)
	if blink > .04:
		_iris.paint(c,Plate.at(center.x,center.y,-.12,.92+.13*blink,blink),col)
		Ink.glint(c,center+Vector2(5,-4),Vector2(8,6)*blink,.12,col[3])
	var seam := Ink.cubic(center+Vector2(-51,8),center+Vector2(-28,4),center+Vector2(17,2),center+Vector2(50,-11))
	Plate.sweep(c,seam,col,8*enter*(1-blink)*(1-end),1,end)
