extends RefCounted

## 耀眼。画笔已经位于牌背正中。四边共享同一条轨道，宽高不同也不会转到一半钻回牌下。
const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const NAMES := ["裂日", "金涡", "曦羽", "焰王冠", "逐日鲤", "曦幕轮息", "破云曦棱", "晨曦金羽", "日冕圣器"]
const LIFE := 4.8 # 轨道完整一周的战斗秒数
const EDGE := Vector2(50, 68) # 半张牌的宽高，单位为逻辑像素
const BRONZE := Color("ae421b") # 熔铜色背光
const AMBER := Color("ff9b19") # 琥珀色折面
const GOLD := Color("ffe346") # 金黄主色
const HOT := Color("fffdd3") # 最亮的象牙色笔锋

# 长短参差的一组日芒。右侧回切两次，让笔锋之间透出背景。
static var _flare := Ink.shape([
	-19,9, -12,4,-14,-2,-22,-13, -15,-9,-10,-8,-7,-5,
	-10,-11,-9,-20,-18,-36, -7,-27,-5,-22,-1,-16,
	-1,-18,-1,-21,-2,-24, 5,-16,5,-9,10,-6,
	10,-10,13,-13,15,-17, 13,-5,15,3,25,9], 5)
static var _split := Ink.shape([
	-15,6, -9,3,-10,-4,-15,-8, -8,-6,-7,-4,-4,-2,
	-6,-9,-6,-18,-14,-30, -6,-22,-2,-15,2,-11,
	2,-13,1,-15,1,-17, 5,-7,6,-4,11,-2, 12,-4,12,-6,13,-7,
	13,0,15,4,19,6], 5)
static var _heart := Ink.shape([
	-10,5, -3,1,-2,-4,-9,-21, -4,-14,1,-8,4,-3,
	4,-5,4,-6,4,-7, 6,-1,8,2,13,5], 6)
static var _chip := Ink.shape([0,0, -1,-4,-4,-6,-4,-11, -2,-8,3,-7,0,0], 5)


static func draw(c: CanvasItem, style: int, t: float, _ctx: Dictionary) -> void:
	var p := TAU * fposmod(t, LIFE) / LIFE
	match style:
		0: _sun(c, p)
		1: _whorl(c, p)
		2: _plumes(c, p)
		3: _regalia(c, p)
		4: _koi(c, p)
		5: _sun_mantle(c, p)


static func _rim(a: float, lift: float) -> Vector2:
	# 六次超椭圆略切掉牌角，越靠近边中段越贴合牌侧。
	var v := Vector2.from_angle(a)
	var s := v * v
	return v * (EDGE / pow(s.x*s.x*s.x + s.y*s.y*s.y, 1.0/6.0) + Vector2.ONE * lift)


static func _sun(c: CanvasItem, p: float) -> void:
	var rot := p - 0.12*sin(3*p)
	for i: int in 13:
		var a := rot + TAU*i/13 + .091*sin(5.31*i)
		var surge := pow(.5 + .5*sin(3*p - 1.7*i), 3)
		var height := (.59 + .19*cos(4.75*i) + .36*surge)
		var tr := Transform2D(a + PI/2 + .26*sin(3*p-.7*i), Vector2(.92+.13*sin(i*3.6), height), 0, _rim(a, 1))
		c.draw_colored_polygon(tr * _flare, BRONZE)
		c.draw_colored_polygon(tr * _split, AMBER)
		c.draw_colored_polygon(tr.scaled_local(Vector2(.83,.82)) * _split, GOLD)
		c.draw_colored_polygon(tr * _heart, HOT)
		# 只有亮芯冲开才散出一小截断锋；回落时先缩细，再追上下一束。
		if surge > .08:
			var spark := tr.translated_local(Vector2(-5,-20-9*surge)).scaled_local(Vector2(surge, .7*surge))
			c.draw_colored_polygon(spark * _chip, GOLD)
			Ink.glint(c, tr * Vector2(-9,-18), Vector2(3,7)*surge, a-.32, HOT)


static func _whorl(c: CanvasItem, p: float) -> void:
	# 三股回卷的金液逆向追逐。波峰处拉出外钩，内缘在收尾前被下一股浪吃掉。
	for i: int in 3:
		var h := 2*p + i*2.15
		var head := .7 - p + i*TAU/3 - .23*sin(h)
		var breath := .5+.5*sin(h+.9)
		var crest := PackedVector2Array()
		var spray := PackedVector2Array()
		for j: int in 39:
			var u := j/38.0
			var a := head + (1-u)*(2.59+.24*sin(h))
			var rise := 5 + 4*cos(8*u-h) + (8 + 7*breath)*pow(u, 4)
			crest.append(_rim(a, rise))
			spray.append(_rim(a+.18, rise+10+4*sin(u*10+h)))
		var w := 17+7*breath
		Ink.stroke(c, crest, BRONZE, w, 0, 1, 0, .65)
		Ink.stroke(c, crest, AMBER, w*.79, .09, 1, 1, .8)
		Ink.stroke(c, crest, GOLD, w*.53, .15, .99, 3, .59)
		Ink.stroke(c, crest, HOT, w*.2, .36, .95, 5, .65)
		Ink.stroke(c, spray, AMBER, 3.2, .11, .62, 0, -.61)
		Ink.stroke(c, spray, HOT, 1.4, .2, .43)
		Ink.stroke(c, spray, GOLD, 3.5, .74, .99)
		var tip := crest[-1]
		var angle := crest[-3].direction_to(tip).angle()
		var hook := Ink.arc(Vector2(0,-7), Vector2(11+4*breath,7), PI*.53, -PI*.95)
		var tr := Transform2D(angle, tip)
		Ink.stroke(c, tr * hook, AMBER, 7, 0, .98, 0, -.55)
		Ink.stroke(c, tr * hook, GOLD, 4.5, 0, .92, -1, -.6)
		Ink.stroke(c, tr * hook, HOT, 2, .07, .66, -1.4)
		Ink.glint(c, tr*hook[13], Vector2(9,4)*breath, angle-.6, HOT)


# 羽片根部圆阔，外侧缺两口，羽轴不居中。
static var _feather := Ink.shape([
	0,5, -9,1,-10,-5,-10,-12, -9,-10,-8,-9,-6,-8,
	-10,-15,-7,-21,-6,-24, -6,-21,-5,-19,-4,-18,
	-4,-24,2,-34,0,-46, 9,-34,10,-21,7,-15,
	9,-16,10,-18,11,-21, 11,-8,6,0,0,5], 6)
static var _barb := Ink.shape([
	0,1, -6,-6,-4,-12,-5,-16, -4,-14,-3,-13,-2,-12,
	-3,-20,4,-24,2,-39, 8,-26,7,-12,0,1], 7)
static var _shaft := Ink.shape([0,4, -3,-10,5,-19,3,-33, 7,-20,1,-13,0,4], 10)


static func _plumes(c: CanvasItem, p: float) -> void:
	var drift := p + .16*sin(2*p)
	for i: int in 4:
		var a := drift + i*PI*.5 + .17*sin(i*2.4)
		var hinge := _rim(a, -1)
		for j: int in 5:
			var h := 3*p - j*.47 + i*1.31
			var lift := smoothstep(-.61, .94, sin(h+.29*cos(h)))
			var tilt := a+PI*.5 + (j-2)*(.25+.13*lift) + .28 + .25*sin(h)
			var size := Vector2(.93-.06*j, (.58+.34*lift)*(1.0-.12*absf(j-1.0)))
			var tr := Transform2D(tilt, size, 0, hinge.lerp(_rim(a+(j-2)*.21,1), .6))
			c.draw_colored_polygon(tr * _feather, BRONZE)
			c.draw_colored_polygon(tr.scaled_local(Vector2(.83,.95)) * _feather, AMBER)
			c.draw_colored_polygon(tr * _barb, GOLD)
			c.draw_colored_polygon(tr * _shaft, HOT)
			if j == 1 or j == 4:
				Ink.glint(c, tr*Vector2(3,-34), Vector2(4,8)*lift, tilt+.21, HOT)
		var wake := Ink.cubic(_rim(a-.98,3),_rim(a-.75,20),_rim(a-.57,21),hinge)
		Ink.stroke(c,wake,GOLD,3.5,.04,.96,0,.33)
		Ink.stroke(c,wake,HOT,1.2,.22,.74,-.5)


# 冠侧像火舌向上勾起；中间的尖顶单独起落，空出两枚透雕孔。
static var _crown := Ink.shape([
	-34,4, -35,-4,-38,-12,-47,-24, -39,-22,-29,-10,-23,-12,
	-16,-14,-26,-25,-27,-26, -17,-24,-16,-14,-11,-14,
	-6,-14,-3,-26,0,-38, 3,-27,6,-14,11,-14, 16,-14,16,-22,24,-24,
	19,-16,19,-8,27,-13, 34,-17,38,-24,46,-25, 37,-13,33,-4,34,4], 8)
static var _gem := Ink.shape([0,-26, 2,-19,5,-15,9,-11, 4,-8,1,-3,0,1,
		-2,-4,-6,-8,-9,-11, -5,-16,-2,-18,0,-26], 5)
static var _scroll := Ink.shape([
	-8,35, -2,13,10,12,13,-4, 15,-19,-1,-17,3,-6,
	-9,-21,19,-28,19,-4, 20,7,7,14,5,20,
	9,16,13,17,16,13, 13,27,-5,24,-8,35], 8)


static func _regalia(c: CanvasItem, p: float) -> void:
	var beat := pow(.5+.5*cos(3*p), 2)
	var tr := Transform2D(.07*sin(2*p), Vector2(.96+.04*cos(3*p),.74+.32*beat), 0, Vector2(0,-67-3*beat))
	c.draw_colored_polygon(tr * _crown, BRONZE)
	c.draw_colored_polygon(tr.scaled_local(Vector2(.95,.91))*_crown, AMBER)
	c.draw_colored_polygon(tr.scaled_local(Vector2(.94,.77))*_crown, GOLD)
	c.draw_colored_polygon(tr * _gem, BRONZE)
	c.draw_colored_polygon(tr.translated_local(Vector2(0,-2)).scaled_local(Vector2(.67,.8))*_gem, HOT)
	for sign_x: float in [-1.0,1.0]:
		var wave := sin(3*p + .9*sign_x)
		var side := Transform2D(.17*sign_x*wave,Vector2(sign_x,1),0,Vector2(49*sign_x,-36+6*wave))
		c.draw_colored_polygon(side*_scroll,BRONZE)
		c.draw_colored_polygon(side.scaled_local(Vector2(.86,.91))*_scroll,GOLD)
		c.draw_colored_polygon(side.scaled_local(Vector2(.64,.8))*_scroll,HOT)
		var flame := Ink.cubic(Vector2(42,64),Vector2(74,41),Vector2(48,22),Vector2(68+6*wave,-2))
		var mirror := Transform2D(0,Vector2(sign_x,1),0,Vector2.ZERO)
		Ink.stroke(c,mirror*flame,AMBER,9+wave*4,0,1,0,-.53)
		Ink.stroke(c,mirror*flame,HOT,3,.12,.86,-1*sign_x)
		Ink.glint(c,tr*Vector2(sign_x*30,-12),Vector2(3,8)*(1+.6*wave),.32*sign_x,HOT)
		var rise := fposmod(3*p/TAU + .26*sign_x,1.0)
		Ink.glint(c,mirror*Vector2(59+5*sin(TAU*rise),55-81*rise),Vector2(5,10)*sin(PI*rise),-.2*sign_x,GOLD)
	var arch := Ink.cubic(Vector2(-36,65),Vector2(-11,76),Vector2(18,79),Vector2(36,64))
	Ink.stroke(c,arch,AMBER,5+3*beat)
	Ink.stroke(c,arch,HOT,2,.06,.83,1)
	Ink.glint(c,Vector2(0,74),Vector2(10,5)*(1+beat),0,GOLD)
	Ink.glint(c,tr*Vector2(0,-29),Vector2(8,14)*beat,0,HOT)


# 金鲤沿着弯曲的脊线摆尾，尾鳍的两叶相差半拍。口、鳃、背鳍只随头部转向。
static var _fish := Ink.shape([
	-20,0, -10,-2,-6,-10,5,-9, 13,-9,18,-4,21,-1,
	18,-1,17,0,16,0, 17,1,18,1,20,2, 7,10,-4,7,-10,4,
	-13,3,-17,2,-20,0], 7)
static var _fin := Ink.shape([
	7,-5, 0,-11,-16,-8,-23,-20, -21,-14,-21,-7,-13,-5,
	-16,-4,-17,-4,-20,-4, -12,0,-6,0,7,-5], 7)
static var _gill := Ink.shape([4,-7, 12,-5,11,3,0,5, 6,2,6,-3,4,-7], 6)


static func _koi(c: CanvasItem, p: float) -> void:
	for i: int in 2:
		var h := 5*p + i*2.4
		var a := p + PI*i + .09*sin(h) + .38
		var head := _rim(a, 13 + 3*sin(h))
		var back := _rim(a-.35, 12 + 4*sin(h-.91))
		var tr := Transform2D(back.direction_to(head).angle(), head)
		var current := PackedVector2Array()
		for k: int in 34:
			var q := k/33.0
			current.append(_rim(a - 2.8*(1-q), 4+3*sin(h+q*8)))
		Ink.stroke(c,current,AMBER,5,0,1,0,.56)
		Ink.stroke(c,current,HOT,2,.19,.97,-1.6)
		Ink.stroke(c,current,GOLD,1.6,.15,.66,-10)
		for side: float in [-1.0,1.0]:
			var sweep := 8*side + 6*sin(h-.6*side)
			var tail := Ink.cubic(tr*Vector2(-10,1), back, _rim(a-.7,12+sweep*1.7), _rim(a-1.08,15-6*cos(h)+5*side))
			Ink.stroke(c,tail,BRONZE,10,0,1,0,-.44)
			Ink.stroke(c,tail,AMBER,8,.01,1,.4,-.33)
			Ink.stroke(c,tail,GOLD,5,.12,.96,-1,-.46)
			Ink.stroke(c,tail,HOT,1.4,.36,.97,-2)
		var fin := tr.rotated_local(.16*sin(h))
		c.draw_colored_polygon(fin*_fin,AMBER)
		c.draw_colored_polygon(fin.scaled_local(Vector2(.84,.92))*_fin,HOT)
		c.draw_colored_polygon(tr*_fish,BRONZE)
		c.draw_colored_polygon(tr.scaled_local(Vector2(.95,.88))*_fish,GOLD)
		c.draw_colored_polygon(tr.translated_local(Vector2(0,-2)).scaled_local(Vector2(.82,.55))*_fish,HOT)
		c.draw_colored_polygon(tr*_gill,AMBER)
		c.draw_circle(tr*Vector2(12,-2),1.85,BRONZE)
		c.draw_circle(tr*Vector2(12.5,-2.6),.75,HOT)
		for j: int in 3:
			var u := fposmod(p/TAU*4+.31*j,1)
			Ink.glint(c,_rim(a-.76-j*.4-u*.5,16+u*11),Vector2(3,6)*sin(PI*u),a-u,HOT)


# 新款：背后是一张扭动的日幕，宽峰追过牌角，短亮面稍晚追上，薄颈先开裂。
static func _sun_mantle(c: CanvasItem, p: float) -> void:
	var breath := .5+.5*sin(p*2-.7*cos(p*2))
	# 三段不等长的幕面，绕卡背轨道流动；曲面截面每帧重建，不旋转固定图案。
	var starts := [0.0,2.43,4.61]
	var lengths := [2.10,1.75,1.26]
	for k: int in 3:
		var phase := p*2+k*1.37
		var tear := smoothstep(.1,.88,.5+.5*sin(phase-.8))
		var spine := PackedVector2Array()
		var outer := PackedVector2Array()
		var inner := PackedVector2Array()
		for j: int in 65:
			var u := j/64.0
			var a: float = starts[k]-p+lengths[k]*u
			var swell := pow(maxf(0,sin(PI*u)),.64)*(13+9*breath+6*sin(u*5+phase))
			var hook := 9*exp(-pow((u-.84)/.12,2))*sin(phase)
			spine.append(_rim(a,7+swell*.32))
			outer.append(_rim(a+hook*.006,9+swell+4*sin(u*11+phase)))
			inner.append(_rim(a,2-swell*.12))
		# 薄颈处的缺口只切穿本段，邻段在不同相位打开。
		var cut := .37 + .07 * sin(phase)
		var gap := .045 * tear
		Ink.split_band(c, inner, outer, BRONZE, cut, gap)
		Ink.split_band(c, inner, outer, AMBER, cut, gap, .17, .83)
		Ink.stroke(c, spine, GOLD, 6 + 3*breath, .08, cut-gap, 2, .4, .55)
		Ink.stroke(c, spine, GOLD, 8 + 4*breath, cut+gap, .86, 2, .76, .48)
		Ink.stroke(c,spine,HOT,2.2,.49,.78,4,.4)
		# 尾尖反折，内侧保留贯通背景的钩口。
		var head := outer[54]
		var direction := (outer[56]-outer[52]).angle()
		var curl := Transform2D(direction,head)*Ink.cubic(Vector2.ZERO,Vector2(18,-13),Vector2(-3,-24),Vector2(-6,-11))
		Ink.stroke(c,curl,AMBER,7,0,.96,0,-.6)
		Ink.stroke(c,curl,GOLD,3.2,.04,.89,-1,-.6)
	# 宽而柔的光只在轮廓外一小段，主形保留四色硬边。
	var halo := Ink.arc(Vector2.ZERO,Vector2(62+3*breath,81+3*breath),-p+.3,-p+1.2)
	Ink.stroke(c,halo,Color(1,.72,.18,.08),16,0,1)
