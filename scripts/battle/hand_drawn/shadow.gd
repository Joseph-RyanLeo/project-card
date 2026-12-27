extends RefCounted

## 影蔽。灰雾全部落实色，靠云层间露出的负形看见卡图。各段相位都取战斗时钟。
const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const NAMES := ["叠云", "风眼", "幽篁烟", "夜鸦", "蜃面", "折风烟幕", "回卷晦幕", "暮影卷烟", "鸦羽夜幕"]
const LIFE := 5.6 # 一轮完整的翻涌时间，单位为战斗秒
# 实战时继承整张牌的冷灰调制，云顶偏暖以抵消蓝偏色。
const DEEP := Color("353341") # 云腹和被吞入深处的碎片
const SHADE := Color("76757a") # 中层冷灰
const MIST := Color("bdbfc0") # 迎风面
const SILVER := Color("fffdea") # 掠过云顶的一抹亮灰

# 一折云头由三处回勾和一段长拖尾连成，亮面不沿底色等距描边。
static var _bank := Ink.shape([
	-7,10, -17,6,-12,-8,0,-7, -3,-23,19,-33,29,-17,
	35,-23,49,-20,46,-9, 44,-3,38,-6,39,-10,
	34,-4,46,2,55,-8, 62,-15,70,-13,75,-9,
	68,-11,64,-8,63,-5, 77,-9,86,6,111,-12,
	90,11,64,1,51,10, 63,7,72,11,83,6,
	74,16,47,10,35,16, 26,20,19,18,14,14,
	18,15,22,14,24,11, 13,14,2,6,-7,10], 7)
static var _roll := Ink.shape([
	-8,6, -13,2,-7,-8,2,-5, 1,-20,18,-28,29,-14,
	35,-21,49,-17,43,-9, 44,-17,34,-15,34,-8,
	34,1,48,1,55,-5, 68,-15,73,5,99,-5,
	76,7,59,-1,49,6, 42,11,29,10,25,6,
	29,7,33,4,34,2, 28,4,18,-2,16,-7,
	11,-3,17,5,24,6, 14,10,1,-3,-8,6], 7)
static var _lip := Ink.shape([
	-6,0, -3,-6,2,-4,5,-4, 1,-17,17,-25,26,-14,
	12,-20,7,-7,13,1, 6,-3,1,-3,-6,0], 7)
static var _curl := Ink.shape([
	17,-10, 22,-16,26,-7,32,-13, 28,-5,33,-3,35,-1,
	28,-2,24,-12,17,-10], 6)
static var _wisp := Ink.shape([0,0, 9,-7,18,6,33,-6, 21,8,7,-4,0,0], 9)
static var _glaze := Ink.shape([7,-11, 8,-15,12,-19,18,-17, 14,-17,11,-14,7,-11], 5)


static func draw(c: CanvasItem, style: int, t: float, _ctx: Dictionary) -> void:
	var p := TAU * fposmod(t, LIFE) / LIFE
	match style:
		0: _banks(c, p)
		1: _eye(c, p)
		2: _incense(c, p)
		3: _raven(c, p)
		4: _mask(c, p)
		5: _wind_mantle(c, p)


static func _cloud(c: CanvasItem, tr: Transform2D, swell: float) -> void:
	c.draw_colored_polygon(tr * _bank, DEEP)
	var cap := tr.scaled_local(Vector2(1, .87+.17*swell))
	c.draw_colored_polygon(cap * _roll, SHADE)
	c.draw_colored_polygon(cap * _lip, MIST)
	c.draw_colored_polygon(cap * _curl, MIST)
	c.draw_colored_polygon(cap * _glaze, SILVER)
	var drift := cap.translated_local(Vector2(51+7*swell,-3)).scaled_local(Vector2(.86,.65))
	c.draw_colored_polygon(drift * _wisp, MIST)


static func _banks(c: CanvasItem, p: float) -> void:
	# 三条错开的横风。云头对冲，薄尾先被拉长，随后下沉；漂离的细烟逐笔吃掉尾端。
	for i: int in 3:
		var h := 2*p - i*1.91
		var sweep := sin(h - .45*cos(h))
		var flip := -1.0 if i == 1 else 1.0
		var origin := Vector2(flip*(-46+6*sweep),-43+44*i+6*cos(h))
		var tr := Transform2D(-.15*flip + .11*sin(p+i*1.7),
				Vector2(flip*(.86+.08*sin(h-.9)), .73+.18*cos(h)), 0, origin)
		_cloud(c,tr,.5+.5*sin(h+.3))
		var wake := tr * Ink.cubic(Vector2(8,20),Vector2(22,29+7*sweep),Vector2(46,8),Vector2(89,17+6*sweep))
		var lift := .5+.5*cos(h+.5)
		Ink.stroke(c,wake,SHADE,4,.16*lift,.67+.29*lift,0,-.55)
		Ink.stroke(c,wake,MIST,1.7,.1+.15*lift,.57+.27*lift,-flip)
		var small := tr.translated_local(Vector2(49-9*sweep,-14+3*sin(h))).scaled_local(Vector2(1.4-.5*lift,.7))
		c.draw_colored_polygon(small*_wisp, SHADE)


# 逐层回旋的烟墙。半径沿弧起伏，云头向内回折，内圈和外圈之间保留看得见的风道。
static func _eye(c: CanvasItem, p: float) -> void:
	var center := Vector2(4*sin(p),-6+4*cos(2*p))
	for i: int in 3:
		var h := p*2 + 2.72*i
		var turn := -p + .22*cos(h) + i*TAU/3
		var curl := .5+.5*sin(h+.8)
		var bank := PackedVector2Array()
		var loose := PackedVector2Array()
		for j: int in 44:
			var u := j/43.0
			var dir := Vector2.from_angle(turn + (1-u)*(3.18+.3*sin(h)))
			var radius := Vector2(49,65) - Vector2(23,34)*pow(u,1.63)
			var wobble := sin(9*u+h)*3.3+sin(15*u+.5*h+i*PI)*1.4
			bank.append(center+dir*(radius+Vector2.ONE*wobble))
			loose.append(center+dir*(radius+Vector2.ONE*(wobble+13+4*cos(8*u-h))))
		var width := 20 + 9*curl
		Ink.stroke(c, bank, DEEP, width, 0, 1, 0, .6, .53)
		Ink.stroke(c, bank, SHADE, width*.69, .14, 1, 2.3, .68, .48)
		Ink.stroke(c, bank, MIST, 6.5, .22, .88, 6.1, .87)
		Ink.stroke(c, bank, SILVER, 2.2, .38, .68+.12*curl, 8.3)
		Ink.stroke(c, bank, DEEP, 4, .2+.14*curl, .62, 4, .26)
		Ink.stroke(c, loose, SHADE, 6, .22, .89, 0, -.6)
		Ink.stroke(c, loose, MIST, 2, .38, .77, 1.6)
		var angle := bank[-4].direction_to(bank[-1]).angle()
		var tr := Transform2D(angle, bank[-1])
		var hook := tr * Ink.arc(Vector2(-2,7), Vector2(11+2*curl,9), -PI*.65,PI*(.81+.26*curl))
		Ink.stroke(c,hook,DEEP,13,0,1,0,-.68)
		Ink.stroke(c,hook,SHADE,9,.03,.97,-.8,-.71)
		Ink.stroke(c,hook,MIST,4,.13,.83,-2.8,-.33)
		Ink.stroke(c,hook,SILVER,1.6,.19,.56,-4)
		# 涡臂外缘被风扯成短小的弯钩，和内卷云心错开。
		var shoulder := 23 + roundi(5*cos(h))
		var edge := Transform2D(bank[shoulder].direction_to(bank[shoulder-2]).angle(),
				Vector2(.49,.43+.22*curl),0,bank[shoulder])
		c.draw_colored_polygon(edge*_roll,SHADE)
		c.draw_colored_polygon(edge*_lip,MIST)
		c.draw_colored_polygon(edge*_glaze,SILVER)


static func _incense(c: CanvasItem, p: float) -> void:
	# 窄根的烟柱上升后向两侧剥离，内外缘故意错拍，产生细腰和鼓起的烟囊。
	for i: int in 4:
		var h := 2*p + 1.86*i
		var root := -39 + 25*i
		var stem := PackedVector2Array()
		var split := PackedVector2Array()
		for j: int in 46:
			var u := j/45.0
			var v := 9.5*u - h
			var x := root + (7+u*6)*sin(v) + 4*sin(2*v+i) + 2*sin(3*v+.8)
			var y := 71-142*u
			stem.append(Vector2(x,y))
			split.append(Vector2(x+13+5*cos(v+1.1),y+4*sin(v)))
		var swell := .5+.5*sin(h)
		var width := 14+9*swell
		Ink.stroke(c,stem,DEEP,width,0,1,0,-.46,.69)
		Ink.stroke(c,stem,SHADE,width*.7,.02,.93,-2,-.3)
		Ink.stroke(c,stem,MIST,6,.1,.89,-5,.45)
		Ink.stroke(c,stem,DEEP,4,.18,.62,-3.5,-.21)
		Ink.stroke(c,split,SHADE,5,.08,.82,0,.51)
		Ink.stroke(c,split,MIST,2,.19,.71,1)
		for k: int in 2:
			var u := fposmod(h/TAU+.5*k,1)
			Ink.stroke(c,stem,SILVER,2*sin(PI*u),u-.18,u+.13,-6)
			if u < .02 or u > .98: continue
			var j := floori(45*u)
			var at := stem[j].lerp(stem[j+1],45*u-j)
			var tr := Transform2D(1.3+.5*sin(8*u), Vector2(.44,.55)*sin(PI*u),0,at)
			c.draw_colored_polygon(tr*_roll,SHADE)
			c.draw_colored_polygon(tr*_lip,MIST)
			c.draw_colored_polygon(tr*_glaze,SILVER)
	for i: int in 3:
		var h := 3*p + i*2.1
		var foot := Transform2D(-1.2+.31*cos(h),Vector2(.48,.76+.15*sin(h)),0,Vector2(32*i-42,61+5*cos(h)))
		_cloud(c,foot,.5+.5*sin(h))


# 鸦首侧面，喙向右；羽端走得慢于肩，残羽在下一个振翅前收成一线。
static var _head := Ink.shape([
	-19,16, -10,8,-15,-3,-19,-5, -16,-6,-13,-5,-12,-4,
	-16,-14,-5,-23,8,-15, 13,-12,24,-13,25,-3,
	21,-6,17,-6,10,-5, 15,-5,18,-4,21,-3,
	15,-2,9,-4,5,1, 1,6,5,8,3,14, 0,10,-1,10,-2,10,
	1,16,0,21,-7,27, -6,21,-9,19,-11,18, -10,21,-13,24,-16,26,
	-15,21,-15,17,-19,16], 6)
static var _brow := Ink.shape([-11,-6, -10,-19,2,-19,10,-12, 4,-13,0,-10,-7,-13,
		-5,-11,0,-10,1,-10, -4,-8,-7,-11,-11,-6], 6)
static var _pinion := Ink.shape([
	0,0, -19,-8,-33,-4,-47,-25, -47,-18,-43,-10,-39,-7,
	-41,-7,-42,-8,-45,-9, -32,8,-14,2,0,8], 7)
static var _quill := Ink.shape([0,2, -16,-5,-31,0,-44,-19, -36,-2,-17,-2,0,2], 8)


static func _raven(c: CanvasItem, p: float) -> void:
	var pulse := smoothstep(-.9,.8,sin(p*2+.55*sin(2*p)))
	var body := Vector2(3*sin(p),-5-10*pulse)
	_cloud(c,Transform2D(-.35,Vector2(.95,.84),0,Vector2(-43,12+8*cos(p))),pulse)
	for side: float in [-1.0,1.0]:
		for i: int in 5:
			var h := 2*p - i*.23 + side*.26
			var lift := smoothstep(-.94,.8,sin(h+.48*sin(h)))
			var root := body + Vector2(-side*(5+i*2),2*i-3)
			var tilt := side*(.97*lift-.26-.19*i)+.11
			var wing := Transform2D(tilt,Vector2(side*(1.03-.06*i),.88),0,root)
			c.draw_colored_polygon(wing*_pinion,DEEP)
			c.draw_colored_polygon(wing.scaled_local(Vector2(.94,.8))*_pinion,SHADE)
			c.draw_colored_polygon(wing*_quill,MIST)
			var fall := fposmod(p/PI+i*.23+side*.12,1.0)
			var drift := Vector2(side*(-35+12*fall+7*sin(fall*8+i)), -54+116*fall)
			var loose := Transform2D(side*(fall*4+i),Vector2(side*.39,.45)*sin(PI*fall),0,drift)
			if fall > .02 and fall < .98:
				c.draw_colored_polygon(loose*_pinion,DEEP)
				c.draw_colored_polygon(loose*_quill,MIST)
	var bird := Transform2D(.14*cos(2*p),body)
	c.draw_colored_polygon(bird*_head,DEEP)
	c.draw_colored_polygon(bird*_brow,SHADE)
	c.draw_colored_polygon(bird.translated_local(Vector2(7,-12)).scaled_local(Vector2(.48,.36))*_wisp,MIST)
	c.draw_colored_polygon(bird.translated_local(Vector2(-2,-8)).scaled_local(Vector2(.34,.82))*_wisp,SILVER)
	_cloud(c,Transform2D(.18,Vector2(-.88,.59),0,Vector2(43,-45+4*sin(p))),1-pulse)
	_cloud(c,Transform2D(-.17,Vector2(1,.96),0,Vector2(-42,52+6*cos(2*p))),pulse)


# 半张烟面。眉锋下压，眼眶挖空，颊骨回折成牙；两边分开时露出卡图中心。
static var _cheek := Ink.shape([
	0,-3, 8,-17,26,-9,29,-33, 34,-29,36,-13,28,-8,
	31,-8,36,-10,40,-15, 36,-5,33,1,23,3,
	17,5,10,-1,7,2, 9,9,26,10,34,5, 32,12,26,17,22,17,
	24,16,27,12,27,11, 18,15,23,28,11,33,
	14,29,15,22,13,20, 11,27,8,28,3,37, 7,18,-4,16,0,-3], 6)
static var _ridge := Ink.shape([
	1,-2, 11,-16,25,-7,30,-30, 34,-16,26,-9,21,-6,
	27,-6,31,-6,34,-9, 26,5,15,-6,1,-2], 7)
static var _tusk := Ink.shape([
	4,6, 10,13,21,12,24,10, 13,15,19,19,14,26,
	15,13,9,19,5,24, 8,17,2,12,4,6], 6)
static var _eye_slit := Ink.shape([7,2, 13,-2,21,7,29,1, 23,11,13,7,7,2], 7)


static func _mask(c: CanvasItem, p: float) -> void:
	var gather := smoothstep(-.92,.55,cos(p*2-.56*sin(2*p)))
	var at := Vector2(3*sin(p),-9+6*sin(2*p))
	for side: float in [-1.0,1.0]:
		var drift := sin(2*p+side)
		var horn := Ink.cubic(at+Vector2(side*19,-8),Vector2(side*(52+4*drift),-28),
				Vector2(side*(14-8*drift),-49),Vector2(side*(45+6*drift),-71))
		Ink.stroke(c,horn,DEEP,17,0,1,0,-.92)
		Ink.stroke(c,horn,SHADE,10,.08,1,-2*side,-.78)
		Ink.stroke(c,horn,MIST,3,.19,.93,-5*side,-.36)
		var pose := Transform2D(side*(.07-.28*gather)+.09*sin(p),
				Vector2(side*(.78+.19*gather),.77+.27*gather),0,at+Vector2(side*(17-16*gather),drift*3))
		c.draw_colored_polygon(pose*_cheek,DEEP)
		c.draw_colored_polygon(pose*_ridge,SHADE)
		c.draw_colored_polygon(pose*_tusk,SHADE)
		c.draw_colored_polygon(pose.translated_local(Vector2(4,-5)).scaled_local(Vector2(.72,.57))*_wisp,MIST)
		var gaze := pose.translated_local(Vector2(0,4*(1-gather))).scaled_local(Vector2(1,.24+.76*gather))
		c.draw_colored_polygon(gaze*_eye_slit,SILVER)
		var jaw := Ink.cubic(pose*Vector2(10,27),pose*Vector2(46,6),Vector2(side*52,53+drift*16),Vector2(side*10,70))
		Ink.stroke(c,jaw,DEEP,14,.03,1,0,.54)
		Ink.stroke(c,jaw,SHADE,10,.12,.97,2*side,.4)
		Ink.stroke(c,jaw,MIST,3,.32,.93,5*side)
	# 上下两股游烟在眉心和下颌交汇，退开时只留一层断线。
	for side: float in [-1.0,1.0]:
		var arch := Ink.cubic(Vector2(side*45,-50),Vector2(side*21,-83),
				Vector2(-side*5,-34),Vector2(side*(24-14*gather),-19))
		Ink.stroke(c,arch,DEEP,11,.02,.95,0,.54)
		Ink.stroke(c,arch,SHADE,8,0,.91,1*side)
		Ink.stroke(c,arch,MIST,3.3,.09,.77,3*side)
		var wisp := Transform2D(-.45*side,Vector2(-side*.67,.6),0,Vector2(38*side,40+6*sin(2*p+side)))
		_cloud(c,wisp,1-gather)


# 新款：四条不同高度的风层组成整卡云幕。前缘翻卷、背风侧破洞、尾桥后断。
static func _wind_mantle(c: CanvasItem, p: float) -> void:
	for bank: int in 4:
		var phase: float = p*([2.0, 1.0, 3.0, 2.0][bank])-bank*1.63
		var curl := .5+.5*sin(phase-.6)
		var top := PackedVector2Array()
		var bottom := PackedVector2Array()
		var ridge := PackedVector2Array()
		var height: float = [-55.0,-21.0,19.0,53.0][bank]
		for j: int in 73:
			var u := j/72.0
			var x := -60 + 120 * u + 4 * sin(phase + u * 2)
			var wave := sin(u*7-phase)*7+sin(u*15-phase*1.0+bank)*3
			var shoulder := 9*exp(-pow((u-(.63+.12*sin(phase)))/.19,2))
			var y := height+wave
			var neck := (1.0 - pow(absf(2.0*u - 1.0), 7.0)) * (.72 + .21 * curl)
			top.append(Vector2(x, y-(13+shoulder)*neck))
			bottom.append(Vector2(x + 5*sin(phase+u*4)*neck, y+(16+4*sin(u*8-phase))*neck))
			ridge.append(Vector2(x, y-(8+shoulder*.7)*neck))
		var hole := .25+.15*sin(phase-.8)
		var opening := .03+.065*smoothstep(-.1,.85,sin(phase))
		Ink.split_band(c, top, bottom, DEEP, hole, opening)
		Ink.split_band(c, top, bottom, SHADE, hole, opening, 0, .73)
		# 亮面仅在云肩，跟随风向推进，从薄颈露出底层卡图。
		Ink.stroke(c,ridge,MIST,8,.05,hole-opening-.01,0,.6)
		Ink.stroke(c,ridge,MIST,7,hole+opening+.04,.95,-1,-.5)
		var head := Vector2([27.0, 7.0, 22.0, -6.0][bank] + 9*sin(phase), height-6+5*cos(phase))
		var fold := Ink.cubic(head+Vector2(-18,-3),head+Vector2(18+bank*3,-21-5*curl-bank*2),head+Vector2(26+bank*3,13),head+Vector2(3,5+bank))
		Ink.stroke(c,fold,DEEP,18,0,1,0,-.6)
		Ink.stroke(c,fold,SHADE,13,.04,.98,-2,-.5)
		Ink.stroke(c,fold,MIST,5,.13,.87,-5,-.3)
		# 真正断开的尾丝沿风往右，前锋仍有厚度时尾端已经收尽。
		var f := fposmod(p/PI+bank*.273,1)
		var tail := Ink.cubic(Vector2(-45+f*32,height+19),Vector2(-20+f*31,height+32),Vector2(-5+f*37,height+7),Vector2(20+f*41,height+16))
		Ink.stroke(c,tail,SHADE,4*sin(PI*f),f*.3,.95,0,.5)
		Ink.stroke(c,tail,MIST,1.3*sin(PI*f),f*.4,.77,-1)

		for j: int in range(8,65,4):
			var u := j/72.0
			if absf(u-hole) < opening+.055: continue
			var dot := top[j].lerp(bottom[j],.78)
			c.draw_rect(Rect2((dot/2).round()*2,Vector2(2,2)),SHADE)
