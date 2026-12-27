extends RefCounted

## 卡图染色由 KeywordVisual 同步处理。前景沿左右边缘展开，留出人物的脸。
const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const NAMES := ["断锋加冕", "血棘蔷薇", "破阵旗", "炽凰", "桂冠剑", "绯幕映身", "绯刃授冕", "绯焰授冕", "绒冠授勋"]
const LIFE := 1.16 # 染红、停顿、解体的战斗秒数
const DARK := Color("580e38") # 背光处的深酒红
const RED := Color("ff2e30") # 绯红主面
const GOLD := Color("ffac3d") # 反光边
const BONE := Color("fff5bb") # 火白色刃口

static var _crown := Ink.shape([-21,6, -22,1,-25,-7,-29,-12, -21,-11,-19,-4,-12,-5,
	-14,-7,-14,-10,-13,-13, -9,-8,-8,-9,-7,-8, -3,-11,-3,-17,0,-22,
	3,-13,5,-11,8,-9, 9,-10,10,-13,13,-15, 11,-10,11,-9,11,-6,
	18,-6,22,-15,28,-16, 24,-10,22,-3,20,4, 8,2,-10,3,-21,6], 5)
static var _petal := Ink.shape([0,0, -1,-6,-12,-9,-8,-15, -6,-18,-3,-17,1,-15,
	3,-16,3,-19,6,-18, 13,-15,8,-4,0,0], 6)
static var _spear := Ink.shape([0,0, 2,-14,-7,-21,3,-37, 1,-28,12,-20,8,-13,
	14,-16,13,-20,15,-22, 17,-7,8,-6,0,0], 6)
static var _bird := Ink.shape([0,18, -6,13,-15,4,-10,-9, -14,-10,-16,-15,-16,-18,
	-12,-15,-11,-15,-10,-15, -13,-20,-10,-23,-11,-28,
	-6,-22,-6,-21,-1,-18, 5,-20,7,-14,11,-13, 14,-12,16,-9,15,-6,
	13,-8,10,-8,6,-7, 8,-9,8,-9,8,-10, 0,-7,11,3,0,18], 6)
static var _blade := Ink.shape([0,-45, 2,-39,5,-33,5,-26, 5,-19,4,-8,4,0,
	2,2,-2,2,-4,0, -4,-11,-5,-21,-5,-26, -5,-33,-2,-39,0,-45], 5)


static func draw(c: CanvasItem, style: int, t: float, _ctx: Dictionary) -> void:
	if style == 5:
		_scarlet(c,t)
		return
	if t <= 0 or t >= LIFE: return
	var u := t/LIFE
	match style:
		0: _coronation(c,u)
		1: _rose(c,u)
		2: _banner(c,u)
		3: _phoenix(c,u)
		4: _laurel(c,u)


static func _coronation(c: CanvasItem, u: float) -> void:
	# 交错刀光在卡顶相碰，缺口先亮，王冠随后压下。
	for i: int in 2:
		var s := 1.0 if i else -1.0
		var f := clampf((u-.064*i)/.57,0,1)
		var line := Ink.cubic(Vector2(-49*s,31),Vector2(-39*s,19),Vector2(-31*s,-39),Vector2(39*s,-59))
		var z := 1-pow(1-f,5)
		var a := smoothstep(.14,.95,f)
		Ink.stroke(c,line,DARK,17,a,z,0,-.51)
		Ink.stroke(c,line,RED,14,a,z,s,-.4)
		Ink.stroke(c,line,GOLD,8,a,z,s*2.5,-.22)
		Ink.stroke(c,line,BONE,3,a,z,s*3.1,.22)
		Ink.stroke(c,line,RED,2,a,z*.89,-10*s)
		Ink.stroke(c,line,BONE,1.2,a,z*.71,-12*s)
	var slam := smoothstep(.09,.24,u)
	var hold := slam*(1-smoothstep(.54,.83,u))
	if hold > .035:
		var tr := Transform2D(.26-.35*slam,Vector2(1+.19*sin(PI*slam),1-.24*sin(PI*slam))*hold,0,Vector2(0,-65+19*slam-9*pow(u,4)))
		c.draw_colored_polygon(tr*_crown,DARK)
		c.draw_colored_polygon(tr.scaled_local(Vector2(.9,.87))*_crown,GOLD)
		c.draw_colored_polygon(tr.scaled_local(Vector2(.79,.64))*_crown,RED)
		var band := tr*Ink.cubic(Vector2(-22,9),Vector2(-12,4),Vector2(14,3),Vector2(21,6))
		Ink.stroke(c,band,DARK,7*hold)
		Ink.stroke(c,band,GOLD,4*hold,0,1,-.36)
		Ink.stroke(c,band,BONE,1.7*hold,.06,.72,-1)
		Ink.glint(c,tr*Vector2(0,-4),Vector2(9,15)*hold,-.1,BONE)
	for i: int in 9:
		var f := clampf((u-.12-.025*(i%4))/.78,0,1)
		var a := -3.36+.445*i
		var d := Vector2.from_angle(a)
		var at := Vector2(0,-40)+d*(11+(21+13*sin(4*i))*(1-pow(1-f,3)))+Vector2(0,22*f*f)
		Ink.glint(c,at,Vector2(9,2.4)*sin(PI*f),a+f,GOLD if i%2 else BONE)


static func _rose(c: CanvasItem, u: float) -> void:
	# 两根荆棘沿不同弧度攀上卡边。花苞从下缘绽开，近处几瓣离枝后被风卷走。
	for i: int in 2:
		var s := 1 if i else -1
		var vine := Ink.cubic(Vector2(-7*s,23),Vector2(52*s,38),Vector2(51*s,-22),Vector2(23*s,-41+i*15))
		var z := smoothstep(.02*i,.38+i*.12,u)
		var a := smoothstep(.48,.97,u)
		Ink.stroke(c,vine,DARK,10,a,z,0,-.36)
		Ink.stroke(c,vine,RED,6,a,z,1*s,-.27)
		Ink.stroke(c,vine,GOLD,1.7,a,z,2*s)
		for j: int in 6:
			var f := smoothstep(.04*j,.16+.055*j,u)*(1-smoothstep(.48+.035*j,.9,u))
			if f < .06: continue
			var pt := vine[6+j*4]
			var angle := s*(1.1-.28*j+(1.35 if j%2 else -.63))
			var tr := Transform2D(angle,Vector2(s*.52,.53)*f,0,pt)
			c.draw_colored_polygon(tr*_spear,DARK)
			c.draw_colored_polygon(tr.scaled_local(Vector2(.57,.8))*_spear,RED)
	for i: int in 13:
		var f := clampf((u-.065-.014*i)/.75,0,1)
		var spread := smoothstep(0,.31,f)
		var peel := smoothstep(.48,1,f)
		var k := spread*(1-peel)*(1.22-i*.06)
		if k < .055: continue
		var angle := 2.4*i+spread*.7
		var dir := Vector2.from_angle(angle-PI*.5)
		var at := Vector2(-8,16)+dir*(3+24*peel)+Vector2(32*peel,-46*peel*peel)
		var tr := Transform2D(angle+peel*i*.43,Vector2(.9-.28*peel,1)*k,0,at)
		c.draw_colored_polygon(tr*_petal,DARK)
		c.draw_colored_polygon(tr.scaled_local(Vector2(.86,.9))*_petal,RED)
		Ink.stroke(c,tr*Ink.cubic(Vector2(-6,-16),Vector2(1,-12),Vector2(6,-9),Vector2(1,-2)),GOLD,2.8*k)
		Ink.stroke(c,tr*Ink.cubic(Vector2(-6,-16),Vector2(-2,-14),Vector2(0,-15),Vector2(2,-13)),BONE,1.4*k)


static func _banner(c: CanvasItem, u: float) -> void:
	# 每面战旗的上沿先绷直，下沿滞后。尾端裂成三条，在不同时间追上旗头。
	for side: int in 2:
		var s := 1.0 if side else -1.0
		for i: int in 3:
			var f := clampf((u-.045*i-.07*side)/.81,0,1)
			var z := 1-pow(1-f,5)
			var a := smoothstep(.39+.05*i,1,f)
			if z-a < .015: continue
			var edge := (17-4.5*i)*(1-a)
			var red := PackedVector2Array()
			var fold := PackedVector2Array()
			var trim := PackedVector2Array()
			for j: int in 34:
				var r := j/33.0
				var v := lerpf(a,z,r)
				var wave := sin(10*v-13*f+.54*i)
				var x := s*(24+8*i+13*sin(v*PI)+6*wave)
				var y := 37-v*(92-11*i-10*side)
				var pinch := edge*pow(sin(PI*r),.52)
				var tip := Vector2(x,y)
				var hem := Vector2(s*pinch,-pinch*(.55+.43*wave))
				red.append(tip)
				red.append(tip+hem)
				fold.append(tip+hem*.12)
				fold.append(tip+hem*(.51+.36*wave))
				trim.append(tip+hem*.86)
				trim.append(tip+hem)
			Ink.strip(c,DARK,red)
			Ink.strip(c,RED,fold)
			Ink.strip(c,GOLD,trim)
			Ink.glint(c,red[-1],Vector2(3,14)*sin(PI*f),-.28*s,BONE)
	var f := smoothstep(.08,.31,u)
	var cut := smoothstep(.4,.84,u)
	var lash := Ink.cubic(Vector2(-57,24),Vector2(-38,-4),Vector2(15,45),Vector2(58,6))
	Ink.stroke(c,lash,DARK,15,cut,f)
	Ink.stroke(c,lash,RED,10,cut,f,1)
	Ink.stroke(c,lash,BONE,2.7,cut,f,4)
	Ink.stroke(c,lash,GOLD,1.9,cut,f,-8)


static func _phoenix(c: CanvasItem, u: float) -> void:
	# 主翎先下压后反挑；翼根固定到胸口，翎尖从外到内逐次飞散。
	var rise := smoothstep(.03,.29,u)
	var bust := rise*(1-smoothstep(.52,.8,u))
	var o := Vector2(0,30-17*rise)
	for s: float in [-1.0,1.0]:
		for i: int in 6:
			var f := clampf((u-.029*i)/.84,0,1)
			var open := smoothstep(.04,.42,f)
			var detach := smoothstep(.53,1,f)
			var tip := Vector2(s*(32+4.6*i+6*sin(PI*open)),25-76*open+10*i-29*detach)
			var shaft := Ink.cubic(o,Vector2(33*s,26+3*i),tip+Vector2(s*(22-i*4),23-9*open),tip)
			var w := (17-1.1*i)*smoothstep(0,.18,f)*(1-detach)
			Ink.stroke(c,shaft,DARK,w,detach,1,0,.36)
			Ink.stroke(c,shaft,RED,w*.82,detach,1,-s,.39)
			Ink.stroke(c,shaft,GOLD,w*.49,detach,1,-2*s,.44)
			Ink.stroke(c,shaft,BONE,w*.17,detach+.1,.97,-3*s,.39)
			Ink.glint(c,tip,Vector2(2.6,8)*sin(PI*f),s*(.54-.22*i),GOLD)
	if bust > .04:
		var tr := Transform2D(.3-.58*rise,Vector2.ONE*bust,0,o)
		c.draw_colored_polygon(tr*_bird,DARK)
		c.draw_colored_polygon(tr.scaled_local(Vector2(.87,.87))*_bird,GOLD)
		c.draw_colored_polygon(tr.scaled_local(Vector2(.66,.81))*_bird,RED)
		Ink.glint(c,tr*Vector2(3,-12),Vector2(4,1.8)*bust,-.28,BONE)
		Ink.stroke(c,tr*Ink.cubic(Vector2(-10,-15),Vector2(-2,-7),Vector2(-8,1),Vector2(0,13)),BONE,3*bust)


static func _laurel(c: CanvasItem, u: float) -> void:
	var drive := smoothstep(.02,.18,u)
	var leave := smoothstep(.59,.87,u)
	var k := drive*(1-leave)
	if k > .04:
		var tr := Transform2D(-2.66-.36*drive,Vector2.ONE*k,0,Vector2(-7,-73+56*drive-55*leave))
		c.draw_colored_polygon(tr*_blade,DARK)
		c.draw_colored_polygon(tr.scaled_local(Vector2(.85,.96))*_blade,BONE)
		Ink.stroke(c,tr*Ink.cubic(Vector2(-1,-1),Vector2(-3,-14),Vector2(-3,-33),Vector2(0,-42)),GOLD,5*k)
		var guard := tr*Ink.cubic(Vector2(-23,-9),Vector2(-18,4),Vector2(16,4),Vector2(23,-9))
		Ink.stroke(c,guard,DARK,10*k)
		Ink.stroke(c,guard,GOLD,6*k)
		Ink.stroke(c,guard,BONE,2*k,.14,.93,-1)
		Ink.stroke(c,tr*Ink.cubic(Vector2.ZERO,Vector2(0,4),Vector2(0,14),Vector2(0,22)),DARK,7*k)
		Ink.glint(c,tr*Vector2(0,19),Vector2(7,9)*k,.1,GOLD)
		Ink.glint(c,tr*Vector2.ZERO,Vector2(6,9)*k,.1,RED)
	for s: float in [-1.0,1.0]:
		var vine := Ink.cubic(Vector2(1,25),Vector2(36*s,30),Vector2(47*s,-11),Vector2(26*s,-34))
		Ink.stroke(c,vine,GOLD,4,smoothstep(.49,.96,u),smoothstep(.1,.45,u))
		for i: int in 9:
			var f := clampf((u-.1-.031*i)/.63,0,1)
			var grow := smoothstep(0,.23,f)
			var peel := smoothstep(.53,1,f)
			var size := grow*(1-peel)
			if size < .05: continue
			var at := vine[i*3+5]+Vector2(s*(11+7*sin(i))*peel,-23*peel)
			var angle := (1.12-.19*i+.68*cos(PI*i)+peel*1.32)*s
			var tr := Transform2D(angle,Vector2(s*.33,.51)*size,0,at)
			c.draw_colored_polygon(tr*_spear,DARK)
			c.draw_colored_polygon(tr.scaled_local(Vector2(.76,.89))*_spear,GOLD)
			Ink.stroke(c,tr*Ink.cubic(Vector2(1,0),Vector2(7,-14),Vector2(1,-17),Vector2(2,-31)),BONE,1.69*size)
	Ink.glint(c,Vector2(1,23),Vector2(42,9)*sin(PI*smoothstep(.1,.51,u)),-.18,BONE)


static func _scarlet(c: CanvasItem, t: float) -> void:
	if t <= 0 or t >= LIFE: return
	var u := t/LIFE
	# 染色复用 KeywordVisual：背景迅速变红，人物保留原画明暗。这里仅画卡边的反卷红幕。
	for side: int in 2:
		var s := -1.0 if side == 0 else 1.0
		var f := clampf((u-.035*side)/(.94-.03*side),0,1)
		var head := smoothstep(0,.24,f)
		var split := smoothstep(.31,.84,f)
		var k := 1-smoothstep(.58,.95,f)
		var spine := PackedVector2Array()
		for j: int in 49:
			var v := j/48.0
			var x := s*(38-4*sin(v*PI)+6*sin(PI*v*v)+3*split*sin(PI*v))
			var y := 24-76*v+3*sin(v*PI*2+f*4)*sin(v*PI)
			spine.append(Vector2(x,y))
		# 先拆下段，再剥上段；实际切断三角带，卡图不会被整张透明膜覆盖。
		for piece: int in 2:
			var lo := .0 if piece==0 else .59+.12*split
			var hi := .59-.21*split if piece==0 else 1.0
			lo = maxf(lo,split*(.63 if piece==0 else .7))
			hi = minf(hi,head)
			Ink.stroke(c,spine,Color(RED,.08),14*k,lo,hi,0,.4)
			Ink.stroke(c,spine,DARK,7*k,lo,hi,0,.38)
			Ink.stroke(c,spine,RED,5.2*k,lo,hi,-s*.5,.5)
			Ink.stroke(c,spine,GOLD,2*k,lo+.04,hi-.02,-s*1.2,.7)
			Ink.stroke(c,spine,BONE,.7*k,lo+.13,hi-.06,-s*1.7,.6)
		var curl := Ink.cubic(Vector2(s*39,-41),Vector2(s*42,-57),Vector2(s*18,-59),Vector2(s*23,-49))
		var cut := smoothstep(.42,.94,f)
		Ink.stroke(c,curl,RED,5*k,cut,head,0,.4)
		Ink.stroke(c,curl,GOLD,2*k,cut+.05,head,-s*.7,.55)
		Ink.stroke(c,curl,BONE,.8*k,cut+.11,head-.08,-s,.5)
	# 闪点只留卡顶一次，短促亮芯早于红幕撤离。
	var flash := smoothstep(.03,.09,u)*(1-smoothstep(.13,.26,u))
	Ink.glint(c,Vector2(0,-52),Vector2(13,2)*flash,-.12,BONE)
	if u > .63:
		for i: int in 3:
			var f := clampf((u-.63-.044*i)/.25,0,1)
			if f <= 0 or f >= 1: continue
			var at := Vector2(-39+38*i,-45-9*f+7*i)
			c.draw_rect(Rect2(at.round(),Vector2(2,2)),Color(RED,1-f))
