extends RefCounted

## 光环类手绘原画。t 沿用战斗秒，release 是接入层分配的 0..1 解除进度。
## 主形留在卡框外侧；耀眼在整队背后绘制，卡面染色仍由 KeywordVisual 管理。
const B = preload("res://scripts/battle/hand_drawn/keyword_brush.gd")
const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const SCARLET := [Color("5b134c"), Color("ed285f"), Color("ff9a43"), Color("fff2bb")]
const GOLD := [Color("8b3145"), Color("ff8e22"), Color("ffe45d"), Color("ffffdf")]
const CYAN := [Color("22246a"), Color("317bdf"), Color("43f0f3"), Color("ebffff")]
const ICE := [Color("342255"), Color("6561d5"), Color("86dfff"), Color("f1ffff")]
const SMOKE := [Color("100b29"), Color("302054"), Color("6841ad"), Color("b78cff")]
const MOON := [Color("292358"), Color("5774d1"), Color("8de7f0"), Color("edffff")]
static var _flame := Ink.shape([-2,43, -1,16,8,0,5,-12, 2,-22,0,-33,-10,-39,
	5,-36,13,-48,5,-64, 27,-48,18,-25,24,-15, 35,3,18,10,14,21,
	8,16,7,34,-2,43])
static var _smoke := Ink.shape([-5,27, -17,21,-21,8,-10,3, -15,-7,-7,-21,7,-22,
	11,-35,29,-23,23,-12, 35,-9,28,9,17,12, 8,6,17,-6,10,-10,
	0,-12,-4,1,3,5, 14,16,4,22,-5,27])
static var _moon := Ink.shape([-6,23, 33,19,31,-26,-6,-28, 13,-18,15,12,-6,23])
static var _indices := {}


static func draw(c: CanvasItem, key: StringName, t: float, ctx: Dictionary, release: float) -> void:
	if release >= 1.0: return
	match key:
		&"glory": _glory(c, t)
		&"banish": _banish(c, t, release)
		&"dazzling": _dazzling(c, t, release)
		&"shadow": _shadow(c, t, release, ctx.get("departing", false))
		&"balance": _balance(c, t, ctx.get("front", true))


static func _glory(c: CanvasItem, t: float) -> void:
	if t <= 0.0 or t >= 1.16: return
	# 绯焰先撑开深凹的肩面，受力白锋越过宽腹后，金色桂叶才逐片授冕。
	for j: int in 2:
		var side := -1.0 if j == 0 else 1.0
		var age := (t - .055 * j) / (1.16 - .055 * j)
		if age <= 0.0: continue
		var rise := 1.0 - pow(1.0 - clampf(age / .33, 0.0, 1.0), 3.0)
		var break_up := smoothstep(.40, 1.0, age)
		var body := smoothstep(0.0, .11, age) * (1.0 - break_up)
		var at := Vector2(side * (51.0 + 8.0 * break_up), -18.0 - 24.0 * break_up - 5.0 * j)
		var pose := Transform2D(side * (.04 + .06 * sin(age * 8.0)), Vector2(side * (.72 + .18 * rise - .34 * break_up), rise * (.93 - .1 * j)), 0.0, at)
		B.glow(c, at + Vector2(side * 7.0, -14.0), Vector2(26.0, 47.0) * body, Color(.95, .06, .22, .23 * body), side * .18)
		_paint(c, _flame, pose, SCARLET, body, -.2 + .16 * sin(age * 12.0), break_up)
		var inner := B.curve(at + Vector2(side * 1.0, 34.0 * rise), at + Vector2(side * 13.0, 2.0),
			at + Vector2(side * 6.0, -24.0), at + Vector2(side * 8.0, -49.0 * rise), 28)
		B.stroke(c, B.section(inner, .17 * break_up, maxf(.03, rise)), 2.4 * body, GOLD, .9, .66)
		# 一枚离开主体的焰舌，迟两格翻向外侧；背景从舌根的断口穿透。
		var tongue := B.curve(at + Vector2(side * 20.0, -11.0), at + Vector2(side * 42.0, -18.0),
			at + Vector2(side * 21.0, -54.0), at + Vector2(side * 25.0, -62.0), 23)
		B.stroke(c, B.section(tongue, .12, .94), 4.1 * body * rise, SCARLET, .95, .68)
		for k: int in 3:
			var leaf_age := (age - .16 - .067 * k) / .48
			if leaf_age <= 0.0 or leaf_age >= 1.0: continue
			var opening := sin(PI * leaf_age)
			var leaf_at := Vector2(side * (41.0 - 10.0 * k), -56.0 - 7.0 * k)
			var leaf := B.curve(leaf_at, leaf_at + Vector2(side * 18.0, -5.0 - 8.0 * opening),
				leaf_at + Vector2(side * 10.0, -18.0), leaf_at + Vector2(side * 2.0, -21.0), 18)
			B.stroke(c, leaf, (3.8 - .4 * k) * opening, GOLD, 1.0, .64)
		_splinters(c, Vector2(side * 51.0, -52.0), Vector2(side * .9, -.6), age - .35, SCARLET, 6, 1.1)
		_motes(c, Vector2(side * 54.0, -31.0), Vector2(side * .8, -1.0), age, GOLD, 6, body)
	var crown := smoothstep(.17, .30, t) * (1.0 - smoothstep(.44, .76, t))
	if crown > .01:
		# 冠尖自下而上依次展开，宝石和底边高光晚于双翼出现。
		var center := Vector2(0,-72-5*crown-10*smoothstep(.45,.73,t))
		B.glow(c,center,Vector2(42,40)*crown,Color(SCARLET[1],.72*crown))
		for side: int in [-1,1]:
			var start := center+Vector2(3*side,2)*crown
			var peak := center+Vector2(22*side,-16)*crown
			var arch := B.curve(start,start+Vector2(side*7,-9)*crown,peak+Vector2(-side,20)*crown,peak)
			B.stroke(c,arch,4.4*crown,GOLD,.97,.55)
			B.flare(c,peak,Vector2(3,6)*crown,GOLD[3],side*.55)
		B.flare(c,center+Vector2(0,-6)*crown,Vector2(11,21)*crown,GOLD[2])
		Ink.glint(c,center+Vector2(0,-6)*crown,Vector2(6,11)*crown,0,SCARLET[1])
		var brim := B.curve(Vector2(-28.0, -78.0), Vector2(-16.0, -66.0), Vector2(17.0, -65.0), Vector2(29.0, -81.0), 24)
		B.stroke(c, brim, 3.3 * crown, GOLD, 1.0, .58)
		B.flare(c, Vector2(17.0, -72.0), Vector2(12.0, 3.7) * crown, Color("fff5c8"), -.52)


static func _banish(c: CanvasItem, t: float, r: float) -> void:
	var enter := smoothstep(0.0, .36, t)
	var live := enter * (1.0 - r)
	var phase := t * TAU / 2.4
	# 折面先连续上移，再短暂错位；薄片之间留有不等长缺口，冷光只落在当下的折脊。
	for j: int in 2:
		var side := -1.0 if j == 0 else 1.0
		var breathe := sin(phase + 1.8 * j)
		var x := side * (54.0 + 1.2 * breathe + 8.0 * r)
		var y := -3.0 + 5.0 * j - 14.0 * r
		B.glow(c, Vector2(x, y - 6.0), Vector2(25.0, 56.0) * live, Color(.18, .38, 1.0, .52 * live), side * .13)
		for k: int in 3:
			var roll := sin(phase + 1.67 * k + j * .8)
			var blink := pow(maxf(0.0, sin(phase * 2.0 - k * 1.8 + j * 1.1)), 14.0)
			var q := Vector2(x + side * (1.3 * roll + 2.5 * blink), y - 37.0 + 29.0 * k - 3.4 * roll)
			var height: float = [1.05, .90, .80][k]
			var flash := Vector2(x+side*6.0,q.y-12.0*roll)
			B.glow(c,flash,Vector2(13,23),Color("45d7ff",.64*live*blink))
			B.flare(c,flash,Vector2(3,11)*blink*live,Color("e0fbff"),side*.35)
			# 背后的幽灵折面在主面发亮之前离开，不能用一条等宽边线代替厚度。
			_rift_facet(c, q + Vector2(side * (3.0 + 2.0 * blink), -4.0 - 2.0 * roll), side,
				height * .93, -.20 + .08 * roll, live * (.18 + .18 * blink), false)
			_rift_facet(c, q, side, height, .08 + .11 * roll, live * (.80 + .20 * blink), true)
		_motes(c, Vector2(x + side * 5.0, y - 4.0), Vector2(side * .20, -1.0), t / 2.4 + .39 * j, ICE, 4, live * .72)
	if t < .54 and r <= .0:
		# 首次界面被抽开时，两侧各甩出一枚横向断锋，中心人物位置保持开口。
		var u := t / .54
		var snap := sin(PI * u)
		for side: float in [-1.0, 1.0]:
			var slash := B.curve(Vector2(side * 40.0, 17.0 - 53.0 * u), Vector2(side * 61.0, 32.0 - 53.0 * u),
				Vector2(side * 77.0, 3.0 - 53.0 * u), Vector2(side * 62.0, -13.0 - 53.0 * u), 22)
			B.stroke(c, B.section(slash, .08, .49), 4.5 * snap, CYAN, 1.0, .67)
			B.stroke(c, B.section(slash, .60, 1.0), 2.4 * snap, ICE, 1.0, .48)
			B.flare(c, Vector2(side * 50.0, -19.0), Vector2(8.0, 2.0) * snap, Color("b5ffff"), -.7 * side)
	if r > 0.0:
		_splinters(c, Vector2(47.0, -38.0 - 18.0 * r), Vector2(.4, -1.0), r * .62, ICE, 4, .8)


# 逆光只留在卡背。长羽提起，第二根在拐弯处抽出，短羽迟半拍从侧下方接亮。
static func _dazzling(c: CanvasItem, t: float, r: float) -> void:
	var live := smoothstep(0,.44,t)*(1-smoothstep(.04,1,r))
	if live < .012: return
	var phase := t*TAU/4.8
	var sun := Vector2(5,-68-4*sin(phase*2))
	B.glow(c,Vector2(0,-28),Vector2(114,113)*live,Color(1,.53,.04,.65*live))
	B.glow(c,sun,Vector2(64,40)*live,Color(1,.76,.18,.71*live))
	for bank: int in 2:
		var side := -1 if bank == 0 else 1
		var flap := phase*2+bank*1.6
		var root := Vector2(side*34,12+6*bank)
		var lift := sin(flap)
		# 根部藏在卡背中。偏斜的短光束不随羽尖平移，避免看成一对平行描边。
		for j: int in 3:
			var p := Vector2(side*(79+6*j+6*sin(flap-1.4*j)),-49+30*j-9*lift)
			var path := B.curve(root,root+Vector2(side*22,5),p+Vector2(-side*8,15),p)
			Ink.stroke(c,path,Color(GOLD[2],.39*live),3.7*live,0,1,0,-.32)
		for j: int in 3:
			var turn := flap-j*.87
			var pulse := sin(turn)
			var base := root+Vector2(-side*5*j,11*j)
			var tip := Vector2(side*(62+10*j+4*pulse),-88+32*j+6*cos(turn+.6)+4*bank)
			var end := base.lerp(tip,live)
			var elbow := Vector2(side*(75+3*pulse),-12+23*j)
			var shoulder := Vector2(side*(51+5*lift+13*j),-49+33*j+11*pulse)
			var path := B.curve(base,base.lerp(elbow,live),base.lerp(shoulder,live),end,30)
			_holy_plume(c,path,side,(10.0-j*1.5+1.4*pulse)*live,turn,live)
			if j == 0:
				B.glow(c,tip+Vector2(0,23),Vector2(23,47),Color("ff8613",.40*live))
			var spark := pow(maxf(0,cos(turn)),9)*live
			B.flare(c,path[21],Vector2(8,13)*spark,GOLD[3],side*.35)
		for j: int in 6:
			var u := fposmod(t/1.6+bank*.31+j*.19,1.)
			var burn := sin(PI*u)*live
			var spot := Vector2(side*(48+19*sin(u*3.2+j*1.22)+15*u),-19-14*(j%3)-70*u)
			var dir := Vector2.from_angle(.45*side+sin(j*.67+u)*.4)
			Ink.glint(c,spot,Vector2(1.7,5.4)*burn,dir.angle(),Color(GOLD[2],burn))
			if j%2: B.glow(c,spot,Vector2(8,9)*burn,Color(GOLD[1],.69*burn))
	var flare := .53+.47*pow(maxf(0,cos(phase*3)),6)
	B.flare(c,sun-Vector2(0,6),Vector2(30,18)*live*flare,GOLD[3],.07)
	if r > 0: _splinters(c,sun,Vector2(.4,-1),r*.62,GOLD,4,.71)


static func _holy_plume(c: CanvasItem, path: PackedVector2Array, side: int, width: float,
		phase: float, live: float) -> void:
	if width < .12: return
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	var vertices := PackedVector2Array()
	var colors := PackedColorArray()
	var hot := .48+.27*sin(phase)
	var nick := .61+.073*sin(phase-.6)
	for i: int in path.size():
		var u := i/float(path.size()-1)
		var dir := (path[mini(path.size()-1,i+1)]-path[maxi(0,i-1)]).normalized()
		var n := Vector2(-dir.y,dir.x)*side
		var press := width*pow(maxf(0,sin(PI*u)),.72)
		var tear := .81*Ink.tooth(u,nick,.15,.035)+.45*Ink.tooth(u,nick+.20,.085,.025)
		var outside := path[i]+n*press*(.93+.26*sin(u*10-phase)-tear)
		var inside := path[i]-n*press*(.72+.20*cos(u*7-phase))
		a.append(outside)
		b.append(inside)
		vertices.append(outside)
		vertices.append(inside)
		colors.append(Color(GOLD[0].lerp(GOLD[1],.37+.60*u),.94*live))
		colors.append(Color(GOLD[1].lerp(GOLD[2],.57+.42*sin(PI*u)),.88*live))
	Ink.graded_strip(c,vertices,colors)
	# 扭转的亮面只占一侧，白芯沿羽轴窜到缺口前，越过断口后另起一小片。
	Ink.split_band(c,a,b,Color(GOLD[2],.95*live),nick,.012,.31,.87)
	Ink.split_band(c,a,b,Color(GOLD[3],.92*live),nick,.067,.53,.72)
	Ink.stroke(c,b,Color("ffef85",live),1.7*live,.21,.93,0,.48)
	Ink.stroke(c,path,Color("fffce0",live),width*.53,maxf(.12,hot-.25),hot+.19,0,.26)
	var root := a[16]
	var thread := B.curve(root,root+Vector2(side*13,3)*live,
			path[25]+Vector2(side*(19+6*sin(phase)),6)*live,path[-1]+Vector2(side*11,3)*live,14)
	Ink.stroke(c,thread,Color(GOLD[1],.9*live),width*.41,.08,1,0,.37)
	Ink.stroke(c,thread,Color(GOLD[3],.9*live),width*.19,.32,.95,0,.13)


static func _rift_facet(c: CanvasItem, at: Vector2, side: float, height: float, fold: float, live: float, front: bool) -> void:
	if live < .01: return
	var a := PackedVector2Array([Vector2(0,18), Vector2(-3,9), Vector2(0,0), Vector2(-1,-5), Vector2(2,-13), Vector2(0,-22), Vector2(5,-32)])
	var b := PackedVector2Array([Vector2(1,18), Vector2(7,12), Vector2(11,1), Vector2(5,-3), Vector2(8,-16), Vector2(12,-25), Vector2(5,-32)])
	var shell := PackedVector2Array()
	var face := PackedVector2Array()
	for i: int in a.size():
		a[i] = at + Vector2(side * (a[i].x * .74 + a[i].y * fold), a[i].y * height)
		b[i] = at + Vector2(side * (b[i].x * .74 + b[i].y * fold), b[i].y * height)
		shell.append(a[i])
		shell.append(b[i])
		face.append(a[i].lerp(b[i], .22))
		face.append(a[i].lerp(b[i], .72))
	# 已知拓扑的条带与四边面直接提交；解除末帧也不在极小屏幕面积上重新三角化。
	Ink.strip(c, Color(Color("5546ac"), .30 * live), shell)
	Ink.strip(c, Color(Color("7776ff"), .49 * live), face)
	B.shard(c, PackedVector2Array([a[1], b[2], b[4], a[3]]), Color(Color("657ae6"), .26 * live))
	B.shard(c, PackedVector2Array([a[3], b[4], b[5], a[5]]), Color(Color("78faff"), .68 * live))
	if not front: return
	Ink.stroke(c, PackedVector2Array([a[0], a[1], a[2], a[3]]), Color(Color("b4eaff"), .96 * live), 2.5, .02, .94, .0, .45, .48)
	Ink.stroke(c, PackedVector2Array([b[3], b[4], b[5], b[6]]), Color(Color("dddeff"), .88 * live), 1.50, .06, 1.0, .0, -.2, .5)
	Ink.stroke(c, PackedVector2Array([a[2], b[4], a[5]]), Color(Color("7868ef"), .58 * live), .85)


# 烟从角色肩下穿过，前景一缕、背风两缕，深色笔腹半透。两侧各有不同的生长和离场相位。
static func _shadow(c: CanvasItem, t: float, r: float, departing: bool) -> void:
	var live := smoothstep(0,.42,t)*(1-smoothstep(.12,1,r))
	if live <= .005: return
	var phase := TAU*t/5.6
	var drift := (24.0 if departing else 8.0)*r
	for k: int in 2:
		var side := -1 if k == 0 else 1
		var twist := phase*2+k*2.3
		var breath := sin(twist)
		var anchor := Vector2(side*(45+drift+3*breath),-9-14*k-33*r)
		B.glow(c,anchor,Vector2(31,59),Color("361462",.57*live),-.28*side)
		# 下沿的风把宽烟往上推，暗腹和受光面错开一道切口。
		var base := Vector2(side*9,23-13*k+3*breath-21*r)
		var spine := B.curve(base,Vector2(side*36,29-14*k-16*r),
				anchor+Vector2(side*20,20),anchor+Vector2(-side*3,-18-9*breath),36)
		_smoke_fold(c,spine,twist,side,live,1.0-.23*k,r)
		# 大烟肩上卷，小缕在肩部破开后钻出。每一枚都先长出缺口，再从外缘消失。
		for j: int in 2:
			var age := fposmod(t/2.8+.48*j+.32*k+.19,1.0)
			var open := smoothstep(.0,.27,age)*(1-smoothstep(.64,1,age))
			var scale := live*open*(1.0-j*.32)
			if scale < .02: continue
			var travel := smoothstep(0,1,age)
			var at := anchor+Vector2(side*(1+8*sin(age*4.8+.45)-7*j),19-47*travel-6*j)
			var pose := Transform2D(side*(.51-1.24*travel+.22*j),Vector2(side*(.81+.19*breath),1.08-.22*travel)*scale,0,at)
			_smoke_crest(c,pose,age,live*open)
		# 零星冷光沿弯曲的上升轨迹先变亮，拖出细丝后熄灭。
		for j: int in 5:
			var u := fposmod(t/1.4+j*.247+k*.31,1.0)
			var q := anchor+Vector2(side*(9+11*sin(4.8*u+2.1*j)),19-61*u+4*j)
			var heat := pow(sin(PI*u),2)*live
			var glint := Vector2(1.5,3.9)*heat
			if j%2 == 0: B.glow(c,q,Vector2(6,9),Color("895efa",.64*heat))
			Ink.glint(c,q,glint,side*.5,Color("a7f5ff" if j%2==0 else "e797ff",heat))
	# 低垂的烟纱横掠胸前。相邻两层的破口一前一后从画面中间张开。
	var wave := sin(phase*2)
	var sweep := B.curve(Vector2(-55-drift,0),Vector2(-23,42+7*wave),Vector2(17,4-6*wave),Vector2(48+drift,-24),44)
	var front := PackedVector2Array()
	var back := PackedVector2Array()
	for i: int in sweep.size():
		var u := float(i)/(sweep.size()-1)
		var a := u*TAU*1.7-phase*3
		var w := (9+5*sin(a+1.7))*sin(PI*u)*live
		var p := sweep[i]+Vector2(0,3*sin(a)-21*r)
		front.append(p-Vector2(0,w*.61))
		back.append(p+Vector2(0,w))
	var opening := .018+.095*pow(.5+.5*cos(phase*2),2)+.49*r
	var cut := .5+.22*sin(phase*2.0)
	Ink.split_band(c,front,back,Color(SMOKE[0],.45*live),cut,opening)
	Ink.split_band(c,front,back,Color(SMOKE[2],.34*live),cut,opening+.05,.04,.38)
	Ink.stroke(c,front,Color("b68aff",.74*live),1.23,cut+opening+.08,.94,0,-.23)
	Ink.stroke(c,front,Color("ad8ef7",.48*live),1.16,.08,cut-opening-.02,0,.36)


static func _smoke_fold(c: CanvasItem, spine: PackedVector2Array, phase: float, side: int,
		alpha: float, scale: float, r: float) -> void:
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	var vertices := PackedVector2Array()
	var colors := PackedColorArray()
	for i: int in spine.size():
		var u := float(i)/(spine.size()-1)
		var p := spine[i]
		var flow := 10*u-phase
		var axis := (spine[mini(spine.size()-1,i+1)]-spine[maxi(i-1,0)]).normalized()
		var normal := Vector2(-axis.y,axis.x)*side
		var mouth := .53+.21*sin(phase)
		var notch := Ink.tooth(u,mouth,.18,.066)
		var thickness := (7.7+3.1*sin(flow)+5*u)*pow(maxf(0,sin(PI*u)),.78)*alpha*scale
		var edge := p+normal*thickness*(1.18+.22*sin(2*flow)-.62*notch)
		var lip := p-normal*thickness*(.66+.22*sin(flow-1.3))
		outer.append(edge)
		inner.append(lip)
		vertices.append(edge)
		vertices.append(lip)
		colors.append(Color(SMOKE[1],alpha*(.67+.10*sin(flow))))
		colors.append(Color(SMOKE[0],alpha*(.40+.22*sin(flow))))
	Ink.graded_strip(c,vertices,colors)
	var cut := .48+.26*cos(phase)
	var gap := .025+.075*pow(.5+.5*sin(phase),2)+r*.32
	Ink.split_band(c,outer,inner,Color(SMOKE[2],.48*alpha),cut,gap,.01,.35)
	Ink.split_band(c,outer,inner,Color(SMOKE[3],.79*alpha),cut,gap+.09,.02,.092)
	Ink.stroke(c,outer,Color("e3b6ff",.72*alpha),1.4,.23,.56+.14*sin(phase),0,-.47)


static func _smoke_crest(c: CanvasItem, pose: Transform2D, age: float, alpha: float) -> void:
	# 只剖分未变形的烟肩。顶端先回卷，尾端仍落在旧轨迹，内部暗纹沿折面滑走。
	if not _indices.has(_smoke): _indices[_smoke] = Geometry2D.triangulate_polygon(_smoke)
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var color_phase := age*TAU
	for q: Vector2 in _smoke:
		var flow := sin(q.y*.11-color_phase)
		var shoulder := clampf((21-q.y)/46.,0,1)
		points.append(pose*(q+Vector2(4.2*flow*shoulder,2.8*cos(.12*q.x-color_phase)*shoulder)))
		var hot := smoothstep(.38,.98,shoulder+.16*flow+.11*sin(q.x*.24))
		colors.append(Color(SMOKE[0].lerp(SMOKE[2],hot),alpha*(.42+.39*shoulder)))
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),_indices[_smoke],points,colors)
	var head := B.curve(Vector2(-14,5),Vector2(-17,-24),Vector2(24,-30),Vector2(20,-6),23)
	head.append_array(B.curve(head[-1],Vector2(19,8),Vector2(5,-3),Vector2(15,-9),12).slice(1))
	var cut := smoothstep(.38,.93,age)
	var start := .05+.62*cut
	var end := .6+.4*smoothstep(.11,.68,age)
	var stroke := pose*head
	Ink.stroke(c,stroke,Color(SMOKE[2],.7*alpha),6.3*alpha,start,end,0,.37,.91)
	Ink.stroke(c,stroke,Color(SMOKE[3],.92*alpha),2.8*alpha,start+.05,end-.05,0,-.23,.78)
	Ink.stroke(c,stroke,Color("d4eaff",alpha),1.4*alpha,start+.08,end-.17,0,-.4,.82)
	var hook := B.curve(Vector2(0,20),Vector2(1,1),Vector2(26,14),Vector2(32,-13),21)
	Ink.stroke(c,pose*hook,Color("aa6ce8",.65*alpha),2.6*alpha,.04+.7*cut,.96,0,-.24)
	var tuft := B.curve(Vector2(-7,-13),Vector2(14,-40),Vector2(24,-17),Vector2(39,-32),22)
	Ink.stroke(c,pose*tuft,Color("ccb6ff",.82*alpha),2.1*alpha,cut*.68,.72+.27*cut,0,-.15)


static func _balance(c: CanvasItem, t: float, day: bool) -> void:
	if t <= 0.0 or t >= 1.26: return
	var u := t / 1.26
	var open := 1.0 - pow(1.0 - clampf(u / .34, 0.0, 1.0), 3.0)
	var tear := smoothstep(.47, 1.0, u)
	var live := smoothstep(0.0, .08, u) * (1.0 - tear)
	var at := Vector2(55.0 + 12.0 * tear, -19.0 - 10.0 * tear)
	if day:
		# 日核是实心的高温圆面，外圈三段日轮与七个尖角日珥共同识别为太阳。
		B.glow(c, at, Vector2(22.0, 23.0) * live, Color(1.0, .5, .08, .30 * live))
		for j: int in 7:
			var angle := -.31 + j * TAU / 7.0 + .12 * sin(j * 2.7)
			var direction := Vector2.from_angle(angle)
			var tangent := direction.orthogonal()
			var length := (12.0 + (6.0 + 5.0 * sin(j * 1.8)) * open) * live
			var root := at + direction * 9.5 * live
			var ray := PackedVector2Array([root - tangent * 2.5 * live, at + direction * length + tangent * 2.0 * live,
				root + tangent * 2.0 * live])
			# 日珥为固定三角面，退场的极小面积不交给屏幕空间重新三角化。
			RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), PackedInt32Array([0, 1, 2]), ray,
				PackedColorArray([Color(GOLD[1], live), Color(GOLD[2], live), Color(GOLD[3], live)]))
		for j: int in 3:
			var ring := Ink.arc(at, Vector2(10.4, 10.4) * live, -.30 + j * 2.10, 1.28 + j * 2.10)
			B.stroke(c, ring, 1.2 * live, GOLD, 1.0, .46)
		_sun_core(c, at, 7.7 * live, GOLD)
		B.flare(c, at + Vector2(-3.0, -3.0), Vector2(5.5, 1.8) * live, Color("ffffd6"), -.42)
	else:
		# 月相只用一条空腹长钩：厚腹在右外侧，双尖朝左，和日相的实心完全不同。
		B.glow(c, at + Vector2(12.0, -2.0), Vector2(21.0, 30.0) * live, Color(.22, .49, .95, .24 * live))
		_paint(c, _moon, Transform2D(.0, Vector2(open, 1.0) * live, 0.0, at), MOON, 1.0, .1, .0)
		var return_hook := B.curve(at + Vector2(-5.0, -28.0), at + Vector2(9.0, -28.0),
			at + Vector2(3.0, -12.0), at + Vector2(-5.0, -16.0), 22)
		B.stroke(c, return_hook, 2.1 * live, MOON, .85, .56)
		B.flare(c, at + Vector2(17.0, -14.0), Vector2(7.0, 2.3) * live, Color("e4ffff"), -.9)
	_splinters(c, at + Vector2(18.0, -14.0), Vector2(.8, -.7), u - .53, GOLD if day else MOON, 4, .85)


static func _paint(c: CanvasItem, shape: PackedVector2Array, pose: Transform2D, palette: Array,
		alpha: float, light_side: float, torn: float) -> void:
	# 固定剪影在局部三角化，颜色沿实体面流动；凹口是真实边界，不贴黑色假洞。
	if alpha < .015 or absf(pose.determinant()) < .0001: return
	if not _indices.has(shape): _indices[shape] = Geometry2D.triangulate_polygon(shape)
	var triangles: PackedInt32Array = _indices[shape]
	if triangles.is_empty(): return
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for q: Vector2 in shape:
		var wave := sin(q.y * .09 + light_side * 4.0)
		var point := q + Vector2(3.6 * torn * wave, 1.6 * torn * sin(q.x * .21))
		points.append(pose * point)
		var light := clampf(.53 + .013 * q.x - .008 * q.y + .19 * wave + light_side * .1, 0.0, 1.0)
		var tint: Color
		if light < .45: tint = palette[0].lerp(palette[1], light / .45)
		elif light < .85: tint = palette[1].lerp(palette[2], (light - .45) / .40)
		else: tint = palette[2].lerp(palette[3], (light - .85) / .15)
		colors.append(Color(tint, alpha))
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), triangles, points, colors)


static func _sun_core(c: CanvasItem, at: Vector2, radius: float, palette: Array) -> void:
	if radius < .1: return
	var vertices := PackedVector2Array([at])
	var colors := PackedColorArray([palette[3]])
	var triangles := PackedInt32Array()
	for j: int in 33:
		vertices.append(at + Vector2.from_angle(j * TAU / 32.0) * radius)
		colors.append(palette[2] if j % 3 else palette[1])
		if j > 0: triangles.append_array(PackedInt32Array([0, j, j + 1]))
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), triangles, vertices, colors)


static func _motes(c: CanvasItem, at: Vector2, axis: Vector2, age: float, palette: Array, count: int, alpha: float) -> void:
	if alpha < .015: return
	for j: int in count:
		var u := fposmod(age + j * .157, 1.0)
		var life := pow(sin(PI * u), .7) * alpha
		var ray := axis.normalized().rotated(.65 * sin(j * 3.7))
		var q := at + ray * (11.0 + 39.0 * u) + ray.orthogonal() * (9.0 * sin(j * 1.8))
		var size := (.45 + .35 * sin(j * 4.7)) * life
		var tint: Color = palette[2 if j % 3 else 1]
		c.draw_circle(q, size, Color(tint, life), false, .7, true)
		if j % 3 == 0: B.glow(c, q, Vector2(3.1, 3.1) * life, Color(tint, .15 * life))


static func _splinters(c: CanvasItem, at: Vector2, axis: Vector2, age: float, palette: Array, count: int, force: float) -> void:
	if force < .02: return
	for j: int in count:
		var u := (age - .032 * j) / (.32 + .025 * j)
		if u <= 0.0 or u >= 1.0: continue
		var ray := axis.normalized().rotated((j % 3 - 1) * .45)
		var drift := (16.0 + 7.0 * j) * (1.0 - pow(1.0 - u, 2.0)) * force
		var q := at + ray * drift + Vector2(0.0, 5.0 * u * u)
		var tangent := ray.orthogonal()
		var size := (1.0 - u) * force
		var shape := PackedVector2Array([q - ray * 7.0 * size, q + tangent * 1.8 * size,
			q + ray * 4.0 * size, q - tangent * .65 * size])
		B.shard(c,shape, palette[2 if j % 2 == 0 else 1])
		if j % 2 == 0:
			B.glow(c, q, Vector2(4.0, 6.0) * size, Color(palette[2], .16 * size), ray.angle())
