extends RefCounted

const Cel = preload("res://scripts/battle/hand_drawn/fire_burn_cel.gd")
const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const NAMES := ["燎原", "焚风", "熔羽", "窑心"]
const LIFE := 1.24 # 一轮完整的升焰和余烬循环，单位为战斗秒
const HEARTH := [Color("9b1831"),Color("f74418"),Color("ffa723"),Color("fff5a1")] # 绯红外焰到浅黄火芯
const WIND := [Color("981245"),Color("fe3048"),Color("ff8b32"),Color("fff5bb")] # 风卷火舌的玫红阴面和暖金亮面
const PLUME := [Color("872125"),Color("ea4514"),Color("ffb51d"),Color("fffbc9")] # 熔岩的暗红硬边和熔金裂口

# 弯曲的火绒脱离主体后压扁上升，尖尾和内凹边顺着热流的方向。
static var _coal := Ink.shape([0,-1, -.05,-.36,.75,-.1,.51,.44,
	.45,.81,.09,1,-.13,.98, -.88,.6,-.37,-.05,0,-1], 5)
static var _quill := Ink.shape([0,0, 9,-28,1,-48,17,-82,
	17,-71,19,-66,23,-60, 25,-72,20,-85,36,-105,
	32,-87,45,-81,35,-55, 41,-61,45,-64,49,-75,
	49,-49,29,-45,28,-25, 25,-33,26,-41,28,-46,
	18,-32,26,-13,0,0])
static var _vein := Ink.shape([2,-3, 16,-26,6,-46,16,-70,
	14,-58,20,-51,20,-41, 30,-64,22,-79,35,-96,
	31,-77,42,-70,31,-51, 34,-52,39,-55,43,-61,
	36,-49,29,-47,23,-32, 23,-37,24,-45,23,-48,
	17,-36,21,-15,2,-3])
static var _fissure := Ink.shape([4,-7, 12,-19,14,-29,14,-47,
	17,-43,17,-37,17,-35, 26,-49,33,-62,31,-80,
	40,-60,28,-52,23,-42, 18,-29,18,-19,4,-7])
static var _point := Ink.shape([7,-11, 15,-25,13,-34,22,-39,
	17,-32,20,-23,7,-11])


static func draw(c: CanvasItem, rect: Rect2, elapsed: float, pulse: float,
		finisher: bool, style: int, back: bool) -> void:
	if style == 3:
		Cel.draw(c, rect, elapsed, pulse, finisher, back)
		return
	if not rect.has_area(): return
	# 局部坐标原点固定在卡底中心，向上为负，前后层共用同一时钟与尺度。
	var origin := Vector2(rect.get_center().x,rect.end.y)
	var scale := rect.size / Vector2(99,136)
	c.draw_set_transform(origin,0.0,scale)
	var t := fposmod(elapsed / LIFE,1.0)
	var heat := clampf(pulse,0.0,1.0)
	var burst := (1.0 if finisher else .45)*heat
	match style:
		0: _wildfire(c,t,burst,back)
		1: _whirl(c,t,burst,back)
		2: _wings(c,t,burst,back)
	if not back and heat > 0.0:
		_flash(c, t, heat, finisher, style)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


# 热流逐层上推，左、右边沿的鼓包与收颈错相。亮芯偏向迎风面，避免四层同心描边。
static func _tongue(c: CanvasItem, colors: Array, base: Vector2, h: float, w: float,
		lean: float, phase: float, sway: float) -> void:
	if h < 1.0: return
	var skin := PackedVector2Array()
	var fire := PackedVector2Array()
	var orange := PackedVector2Array()
	var core := PackedVector2Array()
	var tip := PackedVector2Array()
	for i: int in 29:
		var u := i/28.0
		var a := phase - 6.5*u
		var s := sin(a + .75*sin(phase-5*u))
		var center := base + Vector2(lean*u + sway*u*(s+.22*sin(2*a+phase)), -u*h)
		var width := w*pow(1.0-u,.70)*(.63+.44*sin(PI*pow(u,.56)))
		var l := width*(.83+.21*sin(a)+.14*cos(a*2+phase))
		var r := width*(.78+.26*cos(a+1.5)+.18*sin(a*2-phase))
		var far := center - Vector2(l,0)
		var near := center + Vector2(r,0)
		skin.append(far)
		skin.append(near)
		fire.append(far.lerp(near,.11+.09*sin(a+phase)))
		fire.append(far.lerp(near,.88+.11*s))
		var hot := maxf(0.0,1.0-1.27*u)
		orange.append(far.lerp(near,.5-.34*hot+.09*s))
		orange.append(far.lerp(near,.5+.40*hot+.09*s))
		var white := maxf(0.0,1.0-2.3*u)
		core.append(far.lerp(near,.48-.21*white-.08*s))
		core.append(far.lerp(near,.48+.24*white-.08*s))
		if u > .43: tip.append(near)
	Ink.strip(c,colors[0],skin)
	Ink.strip(c,colors[1],fire)
	Ink.strip(c,colors[2],orange)
	Ink.strip(c,colors[3],core)
	Ink.stroke(c,tip,colors[2],w*.113,.19,.87,-.42)


static func _wildfire(c: CanvasItem, t: float, burst: float, back: bool) -> void:
	var a := TAU*t
	if back:
		# 两侧的宽焰抬高时，短舌从凹口处分岔，下一拍交替接替。
		for j: int in [-1,1]:
			var b := a*2 + j*1.32
			var anchor := Vector2(j*45,5)
			var h := 93.0+16*sin(b)+11*sin(a*3+j)+49*burst
			_tongue(c,HEARTH,anchor,h,25+burst*5,8*j,b,10*j)
			_tongue(c,HEARTH,Vector2(j*53,-12),h*.69,14,13*j,3*a+j,8*j)
			_tongue(c,HEARTH,Vector2(j*53,-36),h*.53,9,-9*j,2*a+j+3.8,12*j)
		_embers(c,t,burst,HEARTH,12,1)
		return
	var bed := Ink.cubic(Vector2(-53,-28),Vector2(-52,19),Vector2(34,11),Vector2(56,-24))
	Ink.stroke(c,bed,HEARTH[0],13+burst*6)
	Ink.stroke(c,bed,HEARTH[1],9,.04,.97,-.4)
	Ink.stroke(c,bed,HEARTH[2],3.8,.17,.8,-1.1)
	for i: int in 7:
		var u := i/6.0
		var x := lerpf(-49,49,u)
		var b := 3*a+i*2.17
		var size := absf(u-.5)*2
		var h := 15.0+pow(size,2.6)*37+sin(b)*6+burst*(19+size*25)
		var root := Vector2(x,6-4*size)
		_tongue(c,HEARTH,root,h,10.6+3*size,-x*.14+4*sin(a+i),b,1.8+3*size)
		if i%2 == 0:
			_tongue(c,HEARTH,root,h*.68,6,x*.21,2*a-i,2.5)
	_embers(c,t,burst,HEARTH,8,0)


# 焚风绕过卡角换层，弧线前端收紧，后端拖出断开的两道反卷火舌。
static func _whirl(c: CanvasItem, t: float, burst: float, back: bool) -> void:
	var a := t*TAU
	for j: int in 3:
		var u := fposmod(t*2.0+j*.331+.06*sin(j*3.8),1.0)
		var bend := 10+sin(a+j)*8+burst*11
		var h := u*(101+burst*38)+7*sin(u*TAU)
		var amp := pow(sin(u*PI),.69) * (.86+.18*cos(j*2.3+2*a))
		var start := Vector2(49+9*amp, -h-bend)
		var end := Vector2(-59-4*amp, -h+bend)
		if back:
			var far := Ink.cubic(end,Vector2(-69,-h-37),Vector2(45,-h-49),start,44)
			Ink.stroke(c,far,WIND[0],28*amp,.0,1,.0,.35)
			Ink.stroke(c,far,WIND[1],18*amp,.0,1,.0,.48)
			Ink.stroke(c,far,WIND[2],9*amp,.34,1,-3)
			_tongue(c,WIND,start+Vector2(-7,11),amp*(58+burst*34),13*amp,-26,a*3+j,12)
			_tongue(c,WIND,end+Vector2(9,8),amp*(46+burst*34),10*amp,19,a*2+j,9)
		else:
			# 前景只扫过两角与底缘，高处留出卡面中间的读数。
			var path := Ink.cubic(end,Vector2(-57,-h+29),Vector2(69,-h-1),start,64)
			var gap := smoothstep(.14,.42,u)*.32
			var w := amp*(18+burst*7)
			_ribbon(c,path,0,.66-gap,w)
			var drift := cos(a*2+j*2.5)
			var hook := Ink.cubic(start+Vector2(3,5),start+Vector2(12,-17),start+Vector2(-11,20*drift),start+Vector2(-18-19*drift,9+12*drift))
			_ribbon(c,hook,.0,1,w)
			_tongue(c,WIND,start+Vector2(-4,1),amp*(35+13*sin(a*3+j)),11*amp,-4,2*a+j,7)
			_tongue(c,WIND,end+Vector2(2,4),amp*(28+8*cos(a*3+j)),8*amp,7,3*a+j,5)
			Ink.stroke(c,path,WIND[2],2.3*amp,.04,.63-gap,9.0,-.45)
			Ink.stroke(c,hook,WIND[3],1.55*amp,.12,.74,2.3)
			var flick := path[8+j*2]
			var curl := Ink.cubic(flick+Vector2(14,0),flick+Vector2(-22,1),flick+Vector2(-21,-17),flick+Vector2(-5+12*drift,-23-13*drift))
			Ink.stroke(c,curl,WIND[1],amp*9)
			Ink.stroke(c,curl,WIND[2],amp*5,.05,.84,1)
	if back:
		_embers(c,t,burst,WIND,10,2)
	else:
		var sweep := Ink.cubic(Vector2(-54,-27),Vector2(-61,16),Vector2(54,8),Vector2(54,-39))
		_ribbon(c,sweep,0.0,1.0,13+3*sin(3*a))
		_embers(c,t,burst,WIND,6,0)


static func _ribbon(c: CanvasItem, path: PackedVector2Array, from: float, to: float, width: float) -> void:
	Ink.stroke(c,path,WIND[0],width,from,to,0,-.57)
	Ink.stroke(c,path,WIND[1],width*.84,from,to,-width*.08,-.74)
	Ink.stroke(c,path,WIND[2],width*.45,from,lerpf(from,to,.86),-width*.16,-.46)
	Ink.stroke(c,path,WIND[3],width*.16,lerpf(from,to,.09),lerpf(from,to,.61),-width*.18)


# 每根火羽从根部向上撕裂，越靠近尖端，越早被下一股热气推开。
static func _plume(c: CanvasItem, pose: Transform2D, phase: float) -> void:
	var shapes := [_quill,_vein,_fissure,_point]
	for i: int in 4:
		var edge: PackedVector2Array = pose * shapes[i]
		for j: int in edge.size():
			var d := absf(edge[j].y-pose.origin.y)*.011
			edge[j].x += d*(5*sin(phase-d*6)+2*sin(phase*2-d*9))
		c.draw_colored_polygon(edge,PLUME[i])


static func _wings(c: CanvasItem, t: float, burst: float, back: bool) -> void:
	var a := TAU*t
	for side: int in [-1,1]:
		var b := 2*a+side*1.86
		if back:
			var span := 1.0+.20*sin(b)+.43*burst+.1*side
			var root := Vector2(side*35,8)
			_plume(c,Transform2D(-side*.27,Vector2(side*1.18,span*1.13),0,root),b)
			_plume(c,Transform2D(side*.07,Vector2(side*.93,span*.84),0,root),b+2)
			_plume(c,Transform2D(side*.38,Vector2(side*.56,span*.55),0,root),b-1)
		else:
			var rise := .5+.5*sin(b)
			var root := Vector2(side*27,6)
			var h := .44+.19*rise+burst*.38
			_plume(c,Transform2D(-side*.18,Vector2(side*.88,h),0,root),b+2.3)
			_plume(c,Transform2D(side*.32,Vector2(side*.56,h*.49),0,Vector2(side*12,6)),b)
			var spark := Ink.cubic(Vector2(side*14,6),Vector2(side*52,0),Vector2(side*30,-21),Vector2(side*(48+7*rise),-78*h))
			Ink.stroke(c,spark,PLUME[2],8+burst*4,.0,.91,.0,-.47)
			Ink.stroke(c,spark,PLUME[3],3.1,.04,.72,.0,-.6)
			for i: int in 4:
				var phase := fposmod(2*t+i*.25+.12*side,1.0)
				var point := Vector2(side*(29+23*phase+12*sin(phase*4+i)),5-(47+46*burst)*phase)
				var size := sin(PI*phase)
				Ink.glint(c,point,Vector2(1.65,6)*size,-.26*side,PLUME[3])
	if back:
		_embers(c,t,burst,PLUME,15,1)
	else:
		var blaze := Ink.cubic(Vector2(-51,-9),Vector2(-24,9),Vector2(31,10),Vector2(54,-16))
		Ink.stroke(c,blaze,PLUME[0],17)
		Ink.stroke(c,blaze,PLUME[1],12,.06,.94,-2)
		Ink.stroke(c,blaze,PLUME[2],7,.23,.88,-3)
		Ink.stroke(c,blaze,PLUME[3],3,.47,.84,-4)
		for i: int in 3:
			var k := fposmod(t*3+i*.333,1.0)
			var at := Vector2(-28+27*i+9*sin(k*3+i),-k*(33+burst*48))
			var size := sin(PI*k)
			if size < .09: continue
			c.draw_colored_polygon(Transform2D(.28*sin(k*6+i),Vector2(5,9)*size,0,at)*_coal,PLUME[2])


static func _embers(c: CanvasItem, t: float, burst: float, palette: Array, count: int, layer: int) -> void:
	for i: int in count:
		var k := fposmod(t*(1+i%2)+i*.38197,1.0)
		var side := -1.0 if i%2 == 0 else 1.0
		var drift := sin(k*7+i*3.45)
		var height := 61.0 if layer == 0 else 153.0
		var x := side*(37+9*sin(i*17.0)+12*drift) if layer == 0 else side*(62+11*drift)
		if layer == 2: x += side*15*cos(k*12)
		var at := Vector2(x,-k*(height+burst*32))
		var size := sin(k*PI)*(1.0+burst*.46)
		if size < .14: continue
		var v := Vector2(1.3+i%4,2.0+1.3*(i%5))*size
		var pose := Transform2D(drift*.53,v,0,at)
		c.draw_colored_polygon(pose*_coal,palette[1+i%3])


static func _flash(c: CanvasItem, t: float, pulse: float, finisher: bool, style: int) -> void:
	var colors: Array = [HEARTH,WIND,PLUME][style]
	var u := 1.0-pulse
	var burst := 1.0 if finisher else .5
	for i: int in 9:
		var side := -1.0 if i%2 == 0 else 1.0
		var draw_time := clampf((u-.021*(i%4))*1.16,0,1)
		var start := Vector2(side*(17+i*3.6),-6)
		var reach := (71+39*sin(i*2.4)+3*i)*burst
		var end := start + Vector2(side*(12+16*cos(i*4.3)),-reach)
		var arc := 10.0+sin(i*1.95)*8
		if style == 1:
			end += Vector2(side*9,-12)
			arc = -31.0
		elif style == 2:
			end += Vector2(side*(6+i),-11)
			arc = 2.0
		var curve := Ink.cubic(start,start+Vector2(-arc*side,-reach*.39),end+Vector2(arc*side,reach*.32),end)
		var w := (1.0-smoothstep(.22,1.0,draw_time))*(11.0+i%3)*burst
		var f := sqrt(draw_time)
		var tail := draw_time*draw_time
		Ink.stroke(c,curve,colors[1],w,tail,.38+.62*f,0,-.26)
		Ink.stroke(c,curve,colors[2],w*.68,tail,.33+.66*f,-1,-.36)
		Ink.stroke(c,curve,colors[3],w*.32,tail,.27+.72*f)
		if finisher:
			Ink.glint(c,curve[roundi(32*f)],Vector2(3,10)*sin(PI*draw_time),.21*sin(TAU*t+i),colors[3])
