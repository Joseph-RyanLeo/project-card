extends RefCounted

## 图标上的五种手绘魔法。仅从既有锚点取形，时间和解除均由原 presenter 驱动。
const Brush = preload("res://scripts/battle/hand_drawn/keyword_brush.gd")
const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const Echo = preload("res://scripts/battle/hand_drawn/echo.gd")
const HEARTH := [Color("6c164d"), Color("ff512d"), Color("ffb634"), Color("ffffc4")]
const JADE := [Color("123d66"), Color("00b8b3"), Color("87ffb8"), Color("efffcb")]
const CHIME := [Color("30236c"), Color("2776ed"), Color("5cf3ff"), Color("edffff")]
const DREAM := [Color("351b68"), Color("b147ef"), Color("ff91e3"), Color("fff0cd")]
const SEAL := [Color("110b29"), Color("2c1747"), Color("9459cf"), Color("f9beff")]
const DEW := [Color("163254"), Color("237d9d"), Color("63dfcf"), Color("e6ffb9")]
const FIRE_COLUMNS := [0.0,.12,.14,.65,.67,1.0]
static var _triangles := {} # 固定笔面在局部三角化后缓存，避免收尾小尺度退化。
static var _snore := PackedVector2Array([
	Vector2(-15,-10),Vector2(-9,-14),Vector2(13,-11),Vector2(17,-6),
	Vector2(0,6),Vector2(12,1),Vector2(15,7),Vector2(7,14),
	Vector2(-14,12),Vector2(-16,7),Vector2(1,-5),Vector2(-10,-3),
])
static var _drop := Ink.shape([0,-18, -1,-11,-4,-5,-8,1, -14,10,-7,18,1,18,
		11,18,14,8,8,1, 4,-5,2,-10,0,-18],8)
static var _hearth := PackedVector2Array([
	Vector2(0,6),Vector2(-8,4),Vector2(-12,-4),Vector2(-10,-14),Vector2(-3,-22),
	Vector2(-5,-11),Vector2(3,-17),Vector2(5,-32),Vector2(14,-22),
	Vector2(7,-10),Vector2(10,-7),Vector2(12,-14),Vector2(16,-9),Vector2(13,1),Vector2(5,5),
])
static var _fire_indices := PackedInt32Array() # 扭焰按固定行列缝面，裂口直接跳过行段，不做逐帧多边形布尔。
static var _dream_slices: Array = [] # 从原鼾字切出的三段，仍共用原字轮廓。
static var _dew_slices: Array = [] # 水滴破碎时只分离既有笔面。


static func draw(c: CanvasItem, key: StringName, seconds: float, ctx: Dictionary, release: float) -> void:
	if seconds < 0 or release >= 1: return
	var t := floorf(seconds*30.0)/30.0
	var r := clampf(release,0,1)
	match key:
		&"neighbor": _neighbor(c,t,ctx,r)
		&"echo": _echo(c,t,ctx)
		&"cover": _cover(c,t,ctx,r)
		&"sleep": _sleep(c,t,r)
		&"fatigue": _fatigue(c,t,ctx,r)


static func _neighbor(c: CanvasItem, t: float, ctx: Dictionary, r: float) -> void:
	var o: Vector2 = ctx.get("race",Vector2(44.5,-60.5))
	var born := smoothstep(0,.18,t)
	var alive := born*(1-r)
	if alive < .01: return
	# 根部互相倾身，焰腹反向拧转。内火先伸，外火迟两拍从薄颈处撕走。
	for j: int in 2:
		var side := -1.0 if j == 0 else 1.0
		var phase := t*TAU/1.54-j*1.29
		var pulse := .5+.5*sin(phase)
		var p: Array = HEARTH if j == 0 else JADE
		var root := o+Vector2(side*12,3-7*r)
		Brush.glow(c,root+Vector2(side*3,-10),Vector2(18,25)*alive,Color(p[1],.21))
		_fire_sheet(c,root,side,phase,fposmod(t/1.12+j*.43,1.0),p,alive,1.08)
		# 黄白/薄荷内火有自己的扭腰和回缩，亮面并不跟着外轮廓机械缩放。
		var inner: Array = [p[1],p[2],p[3],p[3]]
		_fire_sheet(c,root+Vector2(-side*1.4,-1)*alive,side,phase+1.37,
				fposmod(t/1.12+j*.43+.29,1.0),inner,alive,.68)
		var rib := Brush.curve(root+Vector2(side*3,1)*alive,
				root+Vector2(side*(8-4*pulse),-4)*alive,
				root+Vector2(side*(2+3*pulse),-11)*alive,
				root+Vector2(side*(5+3*pulse),-16-4*pulse)*alive,14)
		Ink.stroke(c,rib,Color(p[3],.97),2.5*alive,.06,.72,0,-.35)
		# 拔下来的大火舌仍带弯腰和尖尾，之后才散成两枚小余烬。
		var age := fposmod(t/1.12+j*.43-.56,1.0)
		var ember := sin(PI*age)*(1-smoothstep(.67,1,age))*alive
		if ember>.035:
			var at := root+Vector2(side*(10+9*age),-29-18*age)*alive
			_paint(c,_hearth,Transform2D(side*(.28+age*.9),
					Vector2(side*.20,.25)*ember,0,at),p,.92)
		_fragments(c,root+Vector2(side*14,-35)*alive,Vector2(side*.5,-1),age,p,alive*.65,2)
	# 一小口热量交给邻焰；亮部先走，尾巴留出长短不齐的缺口。
	var u := fposmod(t,1.54)/1.54
	var sweep := sin(PI*u)*alive
	var exchange := Brush.curve(o+Vector2(-14,-15),o+Vector2(-18,-34),o+Vector2(21,-33),o+Vector2(14,-12),18)
	var p: Array = HEARTH if u<.5 else JADE
	Ink.stroke(c,exchange,Color(p[2],.78),2.7*sweep,maxf(0,u-.27),minf(1,u+.10),0,-.25)
	Ink.stroke(c,exchange,Color(p[3],.88),1.1*sweep,maxf(0,u-.08),minf(1,u+.08))


static func _echo(c: CanvasItem, t: float, ctx: Dictionary) -> void:
	if t <= 0 or t >= .94: return
	var tex := ctx.get("action_texture") as Texture2D
	if tex == null: return
	var contour := Echo.outline(tex,ctx.get("action_size",Vector2(25,25)))
	if contour.size()<3: return
	var o: Vector2 = ctx.get("action",Vector2(-42,-61))
	# 第一声从真实行动剪影拔出；第二声后到，压扁、回弹、再向左上剥离。
	for j: int in 2:
		var u := (t-.13*j)/(.80-.04*j)
		if u<=0 or u>=1: continue
		var spring := 1-pow(1-clampf(u/.42,0,1),3)
		var late := smoothstep(.39,1,u)
		var strength := smoothstep(0,.08,u)*(1-smoothstep(.50,1,u))
		var dir := Vector2(-12,-18) if j==0 else Vector2(-7,-11)
		var drift := dir*spring+Vector2(-14,-10)*late
		var scale := Vector2(1+.64*spring+.16*late, .76+.68*spring)
		if j==1: scale *= Vector2(1.0,.86+.14*spring)
		var tr := Transform2D(-.10*spring,scale,0,o+drift)
		var shell := tr*contour
		var p: Array = CHIME if j==0 else DREAM
		Brush.glow(c,o+drift,Vector2(29,27)*strength,Color(p[1],.22))
		for k: int in 3:
			var crack := smoothstep(.39+.045*k,.94,u)
			var a := k/3.0+.075*crack
			var z := (k+1)/3.0-.095*crack
			var segment := Brush.section(shell,a,z)
			Brush.stroke(c,segment,(4.5-1.25*j)*strength,p,1,.38+.10*k)
			if crack>.08:
				var q := Brush.sample(shell,z)
				var tear := Brush.curve(q,q+Vector2(-6,-2),q+Vector2(-9,-11),q+Vector2(-15,-15)*crack)
				Brush.stroke(c,tear,2.2*strength*crack,p,.9,.3)
		# 两条细丝说明厚壳仍被原角标牵住；撤白芯早于壳的断裂。
		for side: float in [-1.0,1.0]:
			var root := o+Vector2(side*8,-2)
			var end := tr*Vector2(side*9,-4)
			var tether := Brush.curve(root,root+Vector2(-7,-11),end+Vector2(8,11),end)
			Brush.stroke(c,tether,2.0*strength*(1-late),p,.7,.7)
		var flash := smoothstep(.02,.10,u)*(1-smoothstep(.18,.36,u))
		Brush.flare(c,o+drift+Vector2(-13,-10),Vector2(12,3)*flash,p[3],-.7)
		_fragments(c,o+drift+Vector2(-9,-16),Vector2(-.8,-1),clampf((u-.38)/.62,0,1),p,strength,3)


static func draw_rune_imprint(c: CanvasItem, ctx: Dictionary, rect: Rect2) -> void:
	var card := ctx.get("card") as CardView
	if is_instance_valid(card) and ctx.get("rune_index",-1) >= 0:
		var imprint := card.masked_rune_imprint(ctx.rune_index)
		if imprint != null and imprint.texture != null:
			# 贴纸可能大于槽，按原尺寸裁中间区域；仅绘制静态印影，不启用原图标。
			var size := imprint.texture.get_size()
			var src := Rect2((size-rect.size)*.5,rect.size)
			c.draw_texture_rect_region(imprint.texture,rect,src,Color(.92,.85,1,.76))


# 原槽的两片墨帘合拢，留下半透明的眼睑。封印从上沿落笔，解除时向对角揭开。
static func _cover(c: CanvasItem, t: float, ctx: Dictionary, r: float) -> void:
	var rect: Rect2 = ctx.get("region",Rect2(-11.5,40,23,23))
	if not rect.has_area(): return
	draw_rune_imprint(c,ctx,rect)
	var phase := TAU*t/1.85
	var closed := smoothstep(0,.28,t)*(1-smoothstep(.02,.91,r))
	if closed < .005: return
	var area := Transform2D(0,rect.size*.5,0,rect.get_center())
	var unit := minf(rect.size.x,rect.size.y)
	var large := unit > 36.0
	var weight := clampf(unit*.081,1.0,4.8)
	# 大图的弧口下移到肩部。小槽让出一块内部区域，原符文仍从墨色下透出。
	var y0 := .34 if large else .045
	var upper := PackedVector2Array()
	var lower := PackedVector2Array()
	var samples := 36 if large else 20
	for side: int in [-1,1]:
		var rim := upper if side < 0 else lower
		var pairs := PackedVector2Array()
		var colors := PackedColorArray()
		for i: int in samples+1:
			var u := float(i)/samples
			var x := 2*u-1
			var arc := y0+.135-.36*x*x-.13*x
			var turn := phase+side*.9-6.4*u
			var ripple := .031*sin(turn)+.019*sin(2*turn+.64)
			var eyelid := arc+ripple+side*(.04+.038*sin(u*PI))
			var pull := pow(closed,1.0+.52*side*x)
			var end := lerpf(float(side),eyelid,pull)
			var edge := area*Vector2(x,end)
			rim.append(edge)
			pairs.append(area*Vector2(x,side))
			pairs.append(edge)
			var border := .42+.26*x*x+.11*sin(turn+.66)
			var inside := (.24 if large else .38)+.11*sin(turn+.72)+.19*x*x
			colors.append(Color(SEAL[0],border*closed))
			colors.append(Color(SEAL[1].lerp(SEAL[2],.34+.30*cos(turn)),inside*closed))
		Ink.graded_strip(c,pairs,colors)
		# 斜向折光向内擦过，薄处掏空。两道笔始终收在原槽内。
		var sweep := clampf(.52+.26*sin(phase+side),.21,.82)
		Ink.stroke(c,rim,Color(SEAL[0],.91*closed),weight*1.8,.07,.94,0,-.12)
		Ink.stroke(c,rim,Color(SEAL[2],.87*closed),weight*.78,.12,.88,0,.23)
		Ink.stroke(c,rim,Color(SEAL[3],.94*closed),weight*.56,sweep-.16,sweep+.16,0,-.4)
		var fold := Brush.curve(Vector2(-.97,.55),Vector2(-.94,.06),Vector2(-.32,.86),Vector2(.52,.47))
		for i: int in fold.size():
			var p := fold[i]
			var dye := p.y+.11*sin(5*p.x+phase*side)
			fold[i] = area*Vector2(p.x*side,side*lerpf(.91,dye,closed))
		Ink.stroke(c,fold,Color(SEAL[2],.38*closed),weight*1.57,.09,.97,0,-.21)
		Ink.stroke(c,fold,Color(SEAL[3],.75*closed),weight*.49,.16,.63,0,.21)
	var seal := smoothstep(.57,.99,closed)
	if seal <= 0: return
	# 一道倾斜的封针压在闭合处；短睫沿合缝逐根延迟收起。
	for j: int in [-1,0,1]:
		var at := Brush.sample(lower,.5+.22*j)
		var length := unit*(.18-.046*absf(j))*seal
		var tip := at+Vector2(-.17+.55*j,1.0)*length
		var lash := Brush.curve(at,at+Vector2(-length*.21,length*.48),tip+Vector2(-length*.23,0),tip,9)
		Ink.stroke(c,lash,Color(SEAL[0],.92*seal),weight*1.77,0,1,0,-.59)
		Ink.stroke(c,lash,Color(SEAL[3],.85*seal),weight*.65,0,.86,0,-.46)
	var pin := Brush.sample(upper,.5+.072*sin(phase))
	Ink.glint(c,pin,Vector2(.092,.18)*unit*seal,-.28,Color(SEAL[2],.92))
	Ink.glint(c,pin,Vector2(.052,.116)*unit*seal,-.28,Color("fff0ce",.97))


static func _sleep(c: CanvasItem, t: float, r: float) -> void:
	# 一声呼气把下笔压胖，上折先抬头，斜笔迟到，最后才把卷梦尾气扯开。
	for j: int in 3:
		var delay := .34*j
		if t<delay: continue
		var u := fposmod(t-delay,2.55)/2.55
		var enter := smoothstep(0,.14,u)
		var peel := smoothstep(.59,.97,u)
		var fade := 1-smoothstep(.80,1,u)
		var glyph_size: float = [.70,.40,.20][j]
		var s := glyph_size*enter*(1-.25*peel)*(1-r)
		if s<.025: continue
		var up := smoothstep(.12,.90,u)
		var exhale := sin(PI*clampf(u/.39,0,1))
		var phase := t*4.3-j*1.9
		# 只占本卡右上狭窄留白；后排不再把鼾字送进前排符文槽。
		var at := Vector2([41.0,54.0,60.0][j]+1.4*up+sin(phase)*enter+2*r,
				[-65.0,-72.0,-78.0][j]+1.6*exhale-.6*up)
		var tr := Transform2D(-.16+.17*up+.045*sin(phase),
				Vector2(s*(.90+.19*exhale),s*(1.13-.22*exhale)),0,at)
		Brush.glow(c,at,Vector2(20,17)*s,Color(DREAM[1],.14*fade))
		# 背后的气卷有实在的粉紫笔腹和透明腹地；尾梢比字晚半拍。
		var tail := tr*Brush.curve(Vector2(-2,11),Vector2(23+3*sin(phase),21),
				Vector2(5,-1),Vector2(25+3*sin(phase-.7),-5),20)
		var tail_alive := sin(PI*clampf(u*1.10,0,1))*fade
		var cut := .57
		var gap := .15*peel
		for k: int in 2:
			var a := 0.0 if k==0 else cut+gap
			var z := cut-gap if k==0 else 1.0
			var plume := Brush.section(tail,a,z)
			if k==1:
				for i: int in plume.size(): plume[i] += Vector2(7,-2)*peel*s
			Ink.stroke(c,plume,Color(DREAM[1],.29*tail_alive),6.0*s,0,1,0,-.35)
			Ink.stroke(c,plume,Color(DREAM[2],.41*tail_alive),3.2*s,.03,.96,-.5*s,-.25)
			Ink.stroke(c,plume,Color("b9eaff",.44*tail_alive),.85*s,.28,.76,-1.5*s)
		_dream_glyph(c,tr,phase,peel,fade)
		var lip := tr*Brush.curve(Vector2(-10,-9),Vector2(-4,-11),Vector2(7,-9),Vector2(11,-7),12)
		Ink.stroke(c,lip,Color(DREAM[3],.93*fade*(1-peel)),2.3*s,.02,.94,0,.25)
		var lower := tr*Brush.curve(Vector2(-9,9),Vector2(-2,12),Vector2(6,10),Vector2(11,6),12)
		Ink.stroke(c,lower,Color("b9eaff",.91*fade*(1-peel)),2.1*s,.08,.90)
		var pulse := pow(maxf(0,sin(PI*clampf((u-.15)/.44,0,1))),2)
		if j!=1: Brush.flare(c,tr*Vector2(14,-8),Vector2(2.8,3.6)*s*pulse,Color("c3f6ff"),.23)
		_fragments(c,at+Vector2(10,3)*s,Vector2(1,-.22),peel,DREAM,s*.7,2)
	if r>0:
		_fragments(c,Vector2(51,-69),Vector2(1,-.15),r,DREAM,(1-r*.3)*.65,3)


static func _fatigue(c: CanvasItem, t: float, ctx: Dictionary, r: float) -> void:
	var o: Vector2 = ctx.get("health",Vector2(44.5,28.5))
	var born := smoothstep(0,.18,t)
	var alive := born*(1-r)
	if alive<.005: return
	Brush.glow(c,o+Vector2(23,13),Vector2(18,26)*alive,Color(DEW[1],.12))
	# 寒气只从生命外侧呼出，留空生命中央及上方防御数字。
	_dew_breath(c,o,t,alive)
	for j: int in 2:
		var u := fposmod(t+.72*j,2.0)/2.0
		var gather := smoothstep(.02,.36,u)
		var tense := smoothstep(.29,.50,u)
		var fall := smoothstep(.51,.91,u)
		var fracture := smoothstep(.79,.99,u)
		var vanish := 1-smoothstep(.91,1,u)
		var root := o+Vector2(8+9*j,-2+2*j)
		var at := root+Vector2(4+3*j+4*fall,
				6+6*gather+8*tense+29*fall*fall+17*r)
		var size := (.40+.40*gather)*alive*vanish*(1-.32*j)
		if size<.015: continue
		# 黏住、绷紧、缩颈、脱落：收颈先于重心加速，残桥向根部弹回。
		var neck := 1-smoothstep(.41,.57,u)
		if neck>.01:
			var bridge := Brush.curve(root,root+Vector2(1,7+5*tense),
					at+Vector2(-2,-19*size),at+Vector2(0,-11*size),14)
			Ink.stroke(c,bridge,Color(DEW[1],.86),(.9+3.2*gather)*neck*alive,0,1,0,.35)
			Ink.stroke(c,bridge,Color(DEW[2],.93),(.6+1.4*gather)*neck*alive,.03,.94,-.35*alive,.4)
		var recoil := smoothstep(.50,.55,u)*(1-smoothstep(.57,.72,u))
		if recoil>.01:
			var nub := Brush.curve(root,root+Vector2(4,6),root+Vector2(-2,8),root+Vector2(2,5),10)
			Ink.stroke(c,nub,Color(DEW[2],.82),2.6*recoil*alive)
		var tr := Transform2D(-.09+.22*fall,
				Vector2(size*(1+.12*gather-.26*tense),size*(1+.18*tense+.57*fall)),0,at)
		_dew_drop(c,tr,fracture,vanish)
		if fracture<.15:
			var glint := tr*Brush.curve(Vector2(-3,-3),Vector2(-8,2),Vector2(-7,9),Vector2(-2,11),14)
			Ink.stroke(c,glint,Color(DEW[2],.97),4.1*size,.05,.92,0,-.4)
			Ink.stroke(c,glint,Color(DEW[3],.97),2.0*size,.17,.69,-.5*size,-.2)
			var lip := tr*Brush.curve(Vector2(1,14),Vector2(6,13),Vector2(8,10),Vector2(8,6),10)
			Ink.stroke(c,lip,Color(DEW[2],.88),1.5*size,.07,.79)
		_fragments(c,at+Vector2(2,7)*size,Vector2(.3,1),fracture,DEW,alive*.7,2)


static func _fire_sheet(c: CanvasItem, root: Vector2, side: float, phase: float,
		age: float, p: Array, alive: float, scale: float) -> void:
	# 两侧笔面之间挖出随扭腰开合的孔，后半段从窄颈断开。所有三角形拓扑固定。
	const ROWS := 25
	const STRIDE := 12
	if _fire_indices.is_empty():
		for row: int in ROWS-1:
			for bank: int in 2:
				for col: int in 5:
					var n := row*STRIDE+bank*6+col
					_fire_indices.append_array(PackedInt32Array([n,n+STRIDE,n+1,n+1,n+STRIDE,n+STRIDE+1]))
	var height := (31+6*sin(phase-.5))*scale
	var split := smoothstep(.49,.69,age)
	var upper := smoothstep(0,.18,age)*(1-smoothstep(.82,1,age))
	var neck := smoothstep(0,.16,age)*(1-smoothstep(.51,.70,age))
	var gap := .045*split
	var centers := PackedVector2Array()
	for row: int in ROWS:
		var u := row/float(ROWS-1)
		centers.append(Vector2(side*(6*u+7*sin(phase-5.3*u)*pow(u,1.5))*scale,-height*u))
	var cut_at := Brush.sample(centers,.72)
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for row: int in ROWS:
		var u := row/float(ROWS-1)
		var tangent := centers[mini(row+1,ROWS-1)]-centers[maxi(0,row-1)]
		var normal := Vector2(-tangent.y,tangent.x).normalized()
		var width := pow(maxf(0,sin(PI*u)),.68)*(7.2+1.7*sin(phase-4.1*u))*scale
		width *= 1-(1-neck)*.9*(1-smoothstep(.025,.14,absf(u-.72)))
		var asym := .20*sin(phase-7*u)
		var a := centers[row]-normal*width*(1+asym)
		var b := centers[row]+normal*width*(1-asym)
		var eye := .23*pow(maxf(0,sin(PI*clampf((u-.35)/.43,0,1))),1.3)
		eye *= .72+.28*sin(phase-3*u)
		for bank: int in 2:
			var low := 0.0 if bank==0 else .5+eye
			var high := .5-eye if bank==0 else 1.0
			for col: int in 6:
				var q := a.lerp(b,lerpf(low,high,FIRE_COLUMNS[col]))
				if u>.72:
					q = cut_at+(q-cut_at)*upper+Vector2(side*8,-14)*split*scale
				points.append(root+q*alive)
				var color_index := col/2 if bank==0 else 2-col/2
				var tint: Color = p[color_index]
				# 火舌的亮面止于发力处，远梢仍留橙红或深青。
				if color_index==2: tint = p[1].lerp(p[2],.45+.55*sin(PI*u))
				tint.a = .96 if u<=.72 else .96*(1-smoothstep(.88,1,age))
				colors.append(tint)
	var indices := PackedInt32Array()
	for row: int in ROWS-1:
		var u := (row+.5)/float(ROWS-1)
		if absf(u-.72)<gap or (u>.72 and upper<.025): continue
		indices.append_array(_fire_indices.slice(row*60,(row+1)*60))
	if not indices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),indices,points,colors)


static func _dream_glyph(c: CanvasItem, pose: Transform2D, phase: float, peel: float, alpha: float) -> void:
	if alpha<.008: return
	if _dream_slices.is_empty():
		for band: Rect2 in [Rect2(-40,-30,80,26),Rect2(-40,-4,80,9),Rect2(-40,5,80,30)]:
			_dream_slices.append(Geometry2D.intersect_polygons(_snore,_rect_polygon(band)))
	# 三折共用同一张字稿；开裂后上折先走，下折卷住，露出真正的背景断口。
	for pass_index: int in 2:
		for band: int in _dream_slices.size():
			var drift := Vector2(5+3*band,-4+2*band)*peel
			var tr := pose*Transform2D((.21-.20*band)*peel,Vector2.ONE,0,drift)
			for source: PackedVector2Array in _dream_slices[band]:
				if not _triangles.has(source): _triangles[source] = Geometry2D.triangulate_polygon(source)
				var indices: PackedInt32Array = _triangles[source]
				if indices.is_empty(): continue
				var vertices := PackedVector2Array()
				var colors := PackedColorArray()
				for point: Vector2 in source:
					var q := point*(Vector2.ONE if pass_index==0 else Vector2(.85,.86))
					# 下折压住时斜笔仍在回弹，避免整枚字只作刚体漂移。
					q += Vector2(1.1*sin(phase+q.y*.16),.65*sin(phase+q.x*.14))
					vertices.append(tr*q)
					var tint: Color = DREAM[0]
					if pass_index==1:
						tint = DREAM[1].lerp(DREAM[2],clampf(.76-.024*q.y+.08*sin(phase+q.x*.11),.15,1))
						if q.x>8: tint = tint.lerp(Color("a5e6ff"),.24)
					tint.a = alpha
					colors.append(tint)
				RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),indices,vertices,colors)


static func _dew_breath(c: CanvasItem, o: Vector2, t: float, alive: float) -> void:
	# 始终挂在生命右缘的一片水气，先读到湿冷的附着感，再看到脱落的主滴。
	var veil := Brush.curve(o+Vector2(8,-2),o+Vector2(18,1),
			o+Vector2(7,11),o+Vector2(15,18+1.7*sin(t*3.2)),16)
	Ink.stroke(c,veil,Color(DEW[1],.34*alive),8.2*alive,0,1,0,.25)
	Ink.stroke(c,veil,Color(DEW[2],.31*alive),5.6*alive,.05,.94,-.5*alive,.35)
	Ink.stroke(c,veil,Color("d3fff4",.55*alive),1.4*alive,.12,.70,-2.1*alive)
	for j: int in 2:
		var age := fposmod(t/2.25+.43*j,1.0)
		var phase := t*3.2+j*2.1
		var path := Brush.curve(o+Vector2(10+3*j,5+4*j),
				o+Vector2(26+3*sin(phase),7-4*j),
				o+Vector2(17+8*j,-14+4*j),
				o+Vector2(23+9*j,-20-3*j),18)
		var a := PackedVector2Array()
		var b := PackedVector2Array()
		for i: int in path.size():
			var u := i/float(path.size()-1)
			var tangent := path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]
			var normal := Vector2(-tangent.y,tangent.x).normalized()
			var q := path[i]+normal*1.4*sin(phase-6*u)*sin(PI*u)
			var width := sin(PI*u)*(5.2+2.0*sin(phase-9*u))*alive
			a.append(q-normal*width*.56)
			b.append(q+normal*width)
		var alpha := (.48+.52*sin(PI*age))*alive
		var gap := .13*smoothstep(.34,.94,age)
		Ink.split_band(c,a,b,Color(DEW[1],.29*alpha),.62,gap)
		Ink.split_band(c,a,b,Color(DEW[2],.30*alpha),.62,gap,.08,.64)
		Ink.split_band(c,a,b,Color("d3fff4",.55*alpha),.62,gap,.10,.23)


static func _dew_drop(c: CanvasItem, pose: Transform2D, crack: float, alpha: float) -> void:
	if crack<.006:
		_paint(c,_drop,pose,DEW,.93*alpha)
		return
	if _dew_slices.is_empty():
		for area: Rect2 in [Rect2(-30,-30,60,34),Rect2(-30,4,31,30),Rect2(1,4,29,30)]:
			_dew_slices.append(Geometry2D.intersect_polygons(_drop,_rect_polygon(area)))
	for j: int in _dew_slices.size():
		var drift: Vector2 = [Vector2(0,-5),Vector2(-10,6),Vector2(11,9)][j]
		var turn: float = [.16,-.52,.58][j]
		var tr := pose*Transform2D(turn*crack,Vector2.ONE,0,drift*crack)
		for part: PackedVector2Array in _dew_slices[j]: _paint(c,part,tr,DEW,.93*alpha)


static func _rect_polygon(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,
			Vector2(rect.position.x,rect.end.y)])


static func _paint(c: CanvasItem, shape: PackedVector2Array, pose: Transform2D, palette: Array, alpha: float) -> void:
	if absf(pose.determinant())<.00001 or alpha<.005: return
	if not _triangles.has(shape): _triangles[shape] = Geometry2D.triangulate_polygon(shape)
	var indices: PackedInt32Array = _triangles[shape]
	if indices.is_empty(): return
	# 深色侧缘与局部渐变各占独立笔面；白芯另外落笔，避免整片漂白。
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),indices,pose*shape,PackedColorArray([Color(palette[0],alpha)]))
	var inset := pose.scaled_local(Vector2(.85,.88))
	var colors := PackedColorArray()
	for q: Vector2 in shape:
		var v := clampf((q.y+15)/32,0,1)
		var main: Color = palette[1].lerp(palette[2],.18+.62*(1-v))
		main = main.lerp(palette[0],.18*smoothstep(-3,15,q.x))
		main.a *= alpha
		colors.append(main)
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),indices,inset*shape,colors)


static func _fragments(c: CanvasItem, at: Vector2, dir: Vector2, age: float, p: Array, size: float, count: int) -> void:
	for i: int in count:
		var u := (age-.07*i)/(.68+.04*i)
		if u<=0 or u>=1: continue
		var tangent := dir.normalized().rotated((i%3-1)*.32)
		var q := at+tangent*(5+26*u)*size+Vector2(0,4*u*u)
		var length := (5+2*(i%2))*(1-u)*size
		var wide := tangent.orthogonal()*(1.5+.4*(i%2))*(1-u)*size
		if length<.18: continue
		Brush.shard(c,PackedVector2Array([q-tangent*length,q+wide,q+tangent*length*.48,q-wide*.45]),p[1+i%2])
