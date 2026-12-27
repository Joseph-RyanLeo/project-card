extends RefCounted

## 暗追加只在锁定目标上落一笔。多击由战斗事件分发，序号只改变入射方向。
const Cel = preload("res://scripts/battle/hand_drawn/dark_repeat_cel.gd")
const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const NAMES := ["蚀月", "魇瞳", "鬼咬", "晦镰"]
const LIFE := 0.48 # 斩痕、碎影消散所需战斗秒数
const BLACK := Color("1b0a32") # 刀背与兽影
const IRIS := Color("7732df") # 暗紫月轮
const PINK := Color("ff4cbb") # 裂口内侧
const FROST := Color("fff3ff") # 锋刃高光

# 外弧的钩、回切与裂隙，落刀时急速展平。
static var _sickle := Ink.shape([
	-100,48, -59,-7,-6,-42,84,-29, 50,-29,37,-21,22,-16,
	48,-23,80,-16,102,-5, 53,-16,32,-2,14,4,
	20,0,28,-5,30,-7, -8,2,-29,22,-58,24,
	-47,19,-44,17,-40,13, -59,19,-85,34,-100,48])
static var _edge := Ink.shape([
	-97,45, -70,12,-20,-13,26,-19, 14,-16,3,-11,-4,-6,
	26,-19,64,-21,104,-4, 54,-18,24,-4,-3,6,
	6,0,10,-4,13,-6, -27,4,-69,23,-97,45])
static var _lid := Ink.shape([
	-83,-29, -45,-3,-39,-44,-6,-40, -21,-36,-23,-31,-25,-28,
	13,-52,36,-16,72,-39, 70,-31,66,-26,58,-21,
	66,-22,78,-29,82,-32, 60,-3,31,-3,22,11,
	-17,29,-56,12,-71,-6, -64,-3,-60,-3,-55,-4, -67,-7,-77,-18,-83,-29])
static var _eye := Ink.shape([-57,-4, -12,-39,27,-12,59,-19, 23,17,-12,38,-57,-4])
# 上颚的角、耳、鼻梁与倒钩长牙各有不同的转折，下颚更短。
static var _jaw := Ink.shape([
	-82,23, -54,-2,-89,-30,-72,-62, -68,-44,-61,-42,-54,-38,
	-58,-50,-52,-69,-40,-83, -45,-54,-24,-52,-2,-42,
	-8,-48,-10,-53,-10,-56, 4,-40,8,-33,22,-30,
	39,-26,58,-34,73,-21, 74,-12,67,-8,61,-6,
	61,3,55,17,45,23, 49,9,48,3,44,-5,
	40,-4,37,-3,33,-3, 33,4,29,8,25,11, 27,4,24,1,20,-3,
	13,-4,9,-4,2,-7, -6,2,-16,8,-21,10, -17,4,-18,-7,-22,-12,
	-47,-15,-53,27,-75,38, -71,31,-67,19,-67,11, -73,17,-78,21,-82,23])
static var _brow := Ink.shape([-59,-50, -39,-20,-18,-39,14,-22, -1,-24,-13,-22,-24,-18,
		-10,-21,-1,-18,9,-16, -15,-14,-34,-4,-54,-17, -43,-14,-38,-15,-35,-16, -52,-21,-56,-36,-59,-50])
static var _fang := Ink.shape([41,-11, 48,-14,57,-16,61,-14, 59,-1,55,13,46,21, 50,3,46,-8,41,-11])
static var _wisp := Ink.shape([-21,7, -6,2,-5,-14,12,-8, 6,-8,3,-5,2,-3,
		9,-6,15,-1,23,-9, 19,0,12,5,4,6, 7,4,8,3,9,2, -1,8,-9,5,-21,7])


static func draw(c: CanvasItem, points: PackedVector2Array, progress: float, elapsed: float,
		impact_delay: float, style: int, sequence: int) -> void:
	if style == 3:
		Cel.draw(c, points, progress, elapsed, impact_delay, sequence)
		return
	var hit := elapsed - impact_delay
	if points.is_empty() or hit >= LIFE or elapsed <= 0: return
	var slot := posmod(sequence, 3)
	var tilt: float = [-0.62, 0.68, -1.39][slot] if style == 0 else [-0.17, 0.39, -0.67][slot]
	c.draw_set_transform(points[-1], tilt, Vector2(-1 if slot == 1 else 1,1))
	var wind := smoothstep(0,1,progress)
	match style:
		0: _moon(c, wind, hit)
		1: _nightmare(c, wind, hit)
		2: _bite(c, wind, hit)
	if hit > 0.0: _embers(c, hit, style)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _moon(c: CanvasItem, p: float, t: float) -> void:
	var sweep := smoothstep(-.034,.085,t)
	var tear := smoothstep(.045,.26,t)
	var width := (1.0-tear) * (.5+.5*p)
	# 先反卷刀尾，弧腹收紧后才撕开内沿。
	if t < .26:
		var ring := Ink.arc(Vector2(4,12), Vector2(75+tear*21,49+tear*20), .14+tear*3.7, .18+p*4.78+sweep*1.1,-.18)
		Ink.stroke(c,ring,BLACK,24*width,0,1,0,.78)
		Ink.stroke(c,ring,IRIS,16*width,.08,.99,-2*width,.85)
		Ink.stroke(c,ring,PINK,6*width,.34,.98,-7*width,.75)
		Ink.stroke(c,ring,FROST,2*width,.65,1,-9*width)
		Ink.stroke(c,ring,IRIS,3*width,.25,.71,-18*width)
		Ink.stroke(c,ring,BLACK,5*width,.04,.38,9*width)
		if t < 0:
			Ink.glint(c,ring[-1], Vector2(24,8)*p,4.78*p+1.6,PINK)
			return
	if width < .02: return
	var cut := Transform2D(-.09+.21*sweep, Vector2(.77+.34*sweep, (1.55-.88*sweep)*width), 0,Vector2(-22+sweep*32+tear*27,0))
	c.draw_colored_polygon(cut*_sickle,BLACK)
	c.draw_colored_polygon(cut.scaled_local(Vector2(.96,.78))*_sickle,IRIS)
	c.draw_colored_polygon(cut*_edge,PINK)
	c.draw_colored_polygon(cut.scaled_local(Vector2(1.08,.55))*_edge,FROST)
	Ink.glint(c,Vector2(sweep*74-10,-5),Vector2(49,33)*(1-smoothstep(.018,.124,t)),-.22,FROST)


static func _nightmare(c: CanvasItem, p: float, t: float) -> void:
	var wake := smoothstep(-.018,.037,t)
	var shut := smoothstep(.077,.26,t)
	var open := (.17*p + .83*wake) * (1-shut)
	var height := open + .29*sin(PI*p)
	if height > .012:
		var face := Transform2D(0,Vector2(.54+.46*p,height),0,Vector2.ZERO)
		c.draw_colored_polygon(face*_lid,BLACK)
		c.draw_colored_polygon(face.scaled_local(Vector2(1,-.8))*_lid,BLACK)
		c.draw_colored_polygon(face.scaled_local(Vector2(1.12,1.22))*_eye,IRIS)
		c.draw_colored_polygon(face*_eye,PINK)
		c.draw_colored_polygon(face.scaled_local(Vector2(.84,.77))*_eye,FROST)
		# 瞳孔先圆睁，再挤成竖线。
		var pupil := face.scaled_local(Vector2(1-.82*wake,.94))
		c.draw_colored_polygon(pupil*Ink.arc(Vector2.ZERO,Vector2(19,19),0,TAU*.98),IRIS)
		c.draw_colored_polygon(pupil*Ink.arc(Vector2.ZERO,Vector2(13,19),0,TAU*.98),BLACK)
		Ink.glint(c,face*Vector2(-9,-9),Vector2(7,6)*p*(1-shut),.29,FROST)
		for i: int in 4:
			var x := -59.0 + i*29
			var v := face*Vector2(x,13+sin(i*1.1)*16)
			var drip := Ink.cubic(v,v+Vector2(6,14),v+Vector2(-22,19),v+Vector2(-12,24+28*absf(sin(i*4.2))+t*46))
			Ink.stroke(c,drip,BLACK,13*height,shut, minf(1,p+.12),0,-.55)
			Ink.stroke(c,drip,IRIS,5*height,shut,minf(.8,p),1,-.68)
	if t < 0 or t > .32: return
	var slit := 1.0 - smoothstep(.035,.32,t)
	var scar := Ink.cubic(Vector2(-19,-114),Vector2(0,-13),Vector2(12,10),Vector2(10,105))
	Ink.stroke(c,scar,BLACK,33*slit,.0,.96,0,.25)
	Ink.stroke(c,scar,IRIS,21*slit,.06,.93,-3*slit)
	Ink.stroke(c,scar,PINK,13*slit,.0,1,-6*slit,-.42)
	Ink.stroke(c,scar,FROST,6*slit,.01,.93,-6*slit)
	Ink.glint(c,Vector2(5,0),Vector2(36,69)*slit*slit,-.14,FROST)


static func _bite(c: CanvasItem, p: float, t: float) -> void:
	var clamp_jaw := smoothstep(-.079,0,t)
	var burn := smoothstep(.032,.201,t)
	var rise := smoothstep(0,.68,p)
	if rise < .025 or burn > .98: return
	for i: int in 2:
		var flip := 1 if i == 0 else -1
		var angle := (.21+.33*p)*(1-clamp_jaw)+burn*.23
		var pose := Transform2D(-flip*angle,Vector2(1.0-.18*i,flip*(1.0-.37*i)),0,Vector2(-68,0))
		pose = pose.translated_local(Vector2(67,3)).scaled_local(Vector2(rise, rise*(1-burn)))
		c.draw_colored_polygon(pose*_jaw,BLACK)
		c.draw_colored_polygon(pose*_brow,IRIS)
		c.draw_colored_polygon(pose*_fang,PINK)
		c.draw_colored_polygon(pose.translated_local(Vector2(13,0)).scaled_local(Vector2(.75,.85))*_fang,FROST)
		var line := pose*Ink.cubic(Vector2(-54,-35),Vector2(-18,-7),Vector2(13,-24),Vector2(61,-16))
		Ink.stroke(c,line,PINK,6*rise*(1-burn),.0,.76)
		Ink.stroke(c,line,FROST,3*rise*(1-burn),.25,.68)
		if i == 0: Ink.glint(c,pose*Vector2(-19,-22),Vector2(9,18)*rise*(1-burn),.35,PINK)
	if t >= 0:
		var teeth := Ink.cubic(Vector2(-64,-9),Vector2(-10,6),Vector2(54,-10),Vector2(99,7))
		Ink.stroke(c,teeth,PINK,29*(1-burn))
		Ink.stroke(c,teeth,FROST,12*(1-burn))
		Ink.glint(c,Vector2(34,1),Vector2(57,41)*(1-burn),-.36,FROST)


static func _embers(c: CanvasItem, hit: float, style: int) -> void:
	# 碎影从两侧剥离，先顺势窜出，再缩成反卷的火舌。
	for i: int in 11:
		var u := (hit-.012*(i%4))/(.24+.19*absf(sin(3.72*i)))
		if u <= 0 or u >= .98: continue
		var side := -1 if i%2 else 1
		var angle := side*(1.31+.74*sin(i*4.17))+.47*style
		var v := Vector2.from_angle(angle)
		var start := Vector2(36*sin(5.8*i),0) if style != 1 else Vector2(0,43*sin(i*3.4))
		var pos := start+v*(28+53*absf(cos(i*3.87)))*(1-pow(1-u,3)) + Vector2(0,-36*u*u)
		var size := minf(1,u*10)*(1-smoothstep(.2,1,u))
		if size < .03: continue
		var pose := Transform2D(angle+side*u*1.8,Vector2(.34+.54*(1-u),.36+.68*absf(sin(i*6.72)))*size,0,pos)
		c.draw_colored_polygon(pose*_wisp,BLACK if i%3 else IRIS)
		c.draw_colored_polygon(pose.scaled_local(Vector2(.85,.45))*_wisp,IRIS if i%3 else PINK)
		if i%4 == 1: Ink.glint(c,pos,Vector2(9,6)*size,.3,FROST)
