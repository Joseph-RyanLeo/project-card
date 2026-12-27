extends RefCounted

const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const NAMES := ["王铸金弧", "贯钱三叠", "跳金掠影", "羽翼信使", "锦鲤衔金", "旋铸孤金", "折金递契", "流金飞渡", "流金宝匣"]
const LIFE := 1.12 # 从蓄势到收款方最后一道飞光消失的战斗秒数
const MINT := [Color("763015"),Color("ec7712"),Color("ffcf30"),Color("fffbd2")] # 旧金、侧光、金面与抛光面
const CORD := [Color("711d29"),Color("ef4522"),Color("ffbe23"),Color("fff6bb")] # 朱绳与方孔钱
const SPARK := [Color("482035"),Color("d05223"),Color("ffbb15"),Color("ffffae")] # 高速刮擦处的炽白切边
const WING := [Color("2e2353"),Color("e7832d"),Color("ffdc44"),Color("fffcef")] # 白羽与金章
const KOI := [Color("651730"),Color("f54418"),Color("ffb520"),Color("fff9c3")] # 鱼鳞与锦尾

static var _disk := Ink.arc(Vector2.ZERO,Vector2(18,18),0,TAU).slice(0,40)
static var _crown := Ink.shape([-11,-6, -7,-3,-5,3,0,-10, 5,2,6,-2,11,-6,
		9,-3,9,1,8,5, 4,4,-4,4,-8,5, -9,1,-9,-3,-11,-6])
static var _bolt := Ink.shape([1,-10, 3,-10,6,-10,8,-10, 5,-6,3,-4,1,-2,
		4,-2,6,-2,8,-2, 3,3,-2,8,-7,11, -6,8,-4,5,-3,2, -6,2,-7,2,-9,2, -6,-2,-2,-7,1,-10])
static var _hole := PackedVector2Array([Vector2(-5,-5),Vector2(5,-5),Vector2(5,5),Vector2(-5,5)])
static var _plume := Ink.shape([0,0, 6,-14,22,-4,34,-14, 29,-4,25,-3,19,-1,
		20,0,23,-1,26,-1, 21,5,15,5,11,4, 12,6,14,7,16,7, 9,11,2,6,0,0])
static var _scale := Ink.shape([-24,0, -14,-2,-4,-19,11,-12, 21,-8,23,2,15,8,
		3,17,-10,5,-24,0])
static var _spark := Ink.shape([0,0, 4,-1,9,-5,16,-3, 11,-1,11,3,0,0])


static func draw(c: CanvasItem, style: int, t: float, ctx: Dictionary) -> void:
	if t <= 0 or t >= LIFE: return
	var u := t / LIFE
	var to: Vector2 = ctx.get("to", Vector2(125,0))
	match style:
		0: _toss(c,to,u)
		1: _string(c,to,u)
		2: _skip(c,to,u)
		3: _courier(c,to,u)
		4: _fish(c,to,u)
		5: _mint_flight(c, to, u)


static func _plate(c: CanvasItem, tr: Transform2D, scale: float, color: Color) -> void:
	c.draw_colored_polygon(tr.scaled_local(Vector2.ONE*scale) * _disk,color)


# 用前后两枚偏移的截面与半圈齿边构造厚度。只把币面沿翻转轴压窄，齿边在侧立时最宽。
static func _coin(c: CanvasItem, center: Vector2, size: float, axis: float, turn: float, p: Array, die: int) -> void:
	if size < .035: return
	var tilt := sin(turn)
	var width := maxf(absf(cos(turn)),.052)
	var base := Transform2D(axis,Vector2.ONE*size,0,center)
	var face := base * Transform2D(0,Vector2(width,1),0,Vector2(tilt*3,0))
	var back := base * Transform2D(0,Vector2(width,1),0,Vector2(-tilt*3,0))
	_plate(c,back,1.05,p[0])
	if absf(tilt) > .015:
		var edge := PackedVector2Array()
		var dir := signf(tilt)
		for i: int in 21:
			var a := PI * (i/20.0-.5)
			var at := Vector2(-cos(a)*dir,sin(a))*18.8
			edge.append(back*at)
			edge.append(face*at)
		Ink.strip(c,p[0],edge)
		for i: int in range(1,19,2):
			var x := i*2
			Ink.strip(c,p[2] if i==5 or i==7 else p[1], PackedVector2Array([
					edge[x].lerp(edge[x+1],.18), edge[x+1],edge[x+2].lerp(edge[x+3],.18),edge[x+3]]))
	_plate(c,face,1.05,p[0])
	_plate(c,face,.96,p[2])
	if width < .14: return
	_plate(c,face,.79,p[0])
	_plate(c,face.translated_local(Vector2(0,1)),.73,p[1])
	_plate(c,face.translated_local(Vector2(.42,2)),.657,p[2])
	var shine := -1.95 + .95 * tilt
	Ink.stroke(c,face*Ink.arc(Vector2.ZERO,Vector2(15.6,15.6),shine-.96,shine+.91),p[3],3.2*size)
	Ink.stroke(c,face*Ink.arc(Vector2.ZERO,Vector2(16,16),shine+2.4,shine+3.58),p[1],2.5*size)
	if width < .24: return
	var hub := face * Transform2D(.18*sin(turn*.63),Vector2.ONE,0,Vector2.ZERO)
	match die:
		0:
			c.draw_colored_polygon(hub.translated_local(Vector2(0,1.45))*_crown,p[0])
			c.draw_colored_polygon(hub*_crown,p[1])
			Ink.stroke(c,hub*Ink.arc(Vector2(0,11),Vector2(11,4),3.9,5.49),p[0],2.45*size)
			Ink.glint(c,hub*Vector2(0,-1),Vector2(2.4*width,4)*size,axis,p[3])
		1:
			c.draw_colored_polygon(hub.scaled_local(Vector2(1.32,1.32))*_hole,p[3])
			c.draw_colored_polygon(hub*_hole,p[0])
			for i: int in 4:
				var mark := hub * Transform2D(i*PI*.5,Vector2.ZERO)
				Ink.stroke(c,mark*Ink.arc(Vector2.ZERO,Vector2(10,10),-.4,.47),p[0],2.2*size)
		2:
			c.draw_colored_polygon(hub.translated_local(Vector2(-.7,1.2))*_bolt,p[0])
			c.draw_colored_polygon(hub*_bolt,p[3])
		_:
			Ink.glint(c,center+Vector2.from_angle(axis)*tilt*3*size,Vector2(width*11,12)*size,axis,p[0])
			Ink.glint(c,hub*Vector2(0,-1),Vector2(width*7,10)*size,axis,p[3])
	Ink.glint(c,face*(Vector2.from_angle(shine)*16),Vector2(6,9)*size*width,axis+.23,p[3])


# 近乎竖向的交易仍留出侧弧，避免抛物线退化为原地缩放。
static func _up(to: Vector2) -> Vector2:
	var dir := to.normalized()
	if dir == Vector2.ZERO: return Vector2.UP
	return Vector2(dir.y,-dir.x) * (-1 if dir.x < 0 else 1)


static func _path(to: Vector2, height: float) -> PackedVector2Array:
	var peak := _up(to) * height
	return Ink.cubic(Vector2.ZERO,to*.21+peak*1.28,to*.77+peak*1.36,to,52)


static func _sample(path: PackedVector2Array, f: float) -> Vector2:
	var x := clampf(f,0,1)*(path.size()-1)
	var j := mini(floori(x),path.size()-2)
	return path[j].lerp(path[j+1],x-j)


static func _shower(c: CanvasItem, at: Vector2, x: float, p: Array, tilt: float, span: float) -> void:
	if x <= 0 or x >= 1: return
	for i: int in 10:
		var u := clampf(x*(1+.13*(i%3)) - .04*(i%4),0,1)
		var a := tilt+i*2.38+.33*sin(i*3.0)
		var pos := at + Vector2.from_angle(a) * (6 + span*(1-pow(1-u,3))*(.5+.18*(i%4))) + Vector2(0,12*u*u)
		var size := (1.18-.18*(i%3))*sin(PI*pow(u,.64))
		if size < .025: continue
		if i%3 == 0:
			Ink.glint(c,pos,Vector2(5,11)*size,tilt-.43,p[3])
		else:
			var flake := Transform2D(a+.28*u,Vector2.ONE*size,0,pos)
			c.draw_colored_polygon(flake*_spark,p[2])
			c.draw_colored_polygon(flake.scaled_local(Vector2(.8,.44))*_spark,p[3])


static func _toss(c: CanvasItem, to: Vector2, u: float) -> void:
	var path := _path(to,clampf(40+to.length()*.12,45,106))
	var t := clampf((u-.155)/.604,0,1)
	var f := t+.055*sin(TAU*t)
	var palm := sin(PI*clampf(u/.155,0,1))
	var at := _sample(path,f) - to.normalized()*palm*11 - _up(to)*palm*9
	var land := smoothstep(.759,.87,u)
	var drag := maxf(0,f-.49)
	var tip := minf(f,1)
	var tail := lerpf(drag,1,smoothstep(.708,.816,u))
	Ink.stroke(c,path,MINT[1],11,tail,tip,0,.87)
	Ink.stroke(c,path,MINT[2],7,tail,tip,-2,.88)
	Ink.stroke(c,path,MINT[3],3,tail+.08,tip,-3,.87)
	Ink.stroke(c,path,MINT[2],2.4,tail+.1,tip-.06,8,.4)
	_shower(c,Vector2.ZERO,(u-.13)*5,MINT,to.angle(),23)
	var lift := sin(PI*t)
	var size := smoothstep(0,.107,u)*(1+.28*lift-.18*palm+.15*sin(land*PI))*(1-land*land)
	_coin(c,at,size,-.33+t*.55,TAU*1.5*f+.22*sin(t*PI),MINT,0)
	_shower(c,to,(u-.752)/.248,MINT,-1,39)
	Ink.glint(c,to,Vector2(33,23)*sin(PI*land),-.25,MINT[3])


# 三枚先聚后分，由同一条绳的回折拉出错峰的三道弧。
static func _string(c: CanvasItem, to: Vector2, u: float) -> void:
	var hand := _up(to)
	var ribbon := Ink.cubic(Vector2.ZERO,to*.34+hand*123,to*.53-hand*79,to,56)
	var head := clampf((u-.084)/.575,0,1)
	var tail := clampf((u-.315)/.553,0,1)
	Ink.stroke(c,ribbon,CORD[0],8,tail,head,0,-.32)
	Ink.stroke(c,ribbon,CORD[1],6,tail,head,-1,-.32)
	Ink.stroke(c,ribbon,CORD[3],1.8,tail,head,-2)
	for i: int in 3:
		var t := clampf((u-.1-.093*i)/.569,0,1)
		var lift := sin(PI*t)
		var f := pow(t,1.29)
		var at := _sample(ribbon,f)+hand*(i-1)*(.9+lift*17)*(1-f)
		var spin := (1 if i%2==0 else -1)*TAU*(1+.5*(i%2))
		var size := smoothstep(.026*i,.095+.026*i,u)*(1-smoothstep(.982,1,t)*.98)
		_coin(c,at,size*(.63+.12*lift),.54-.79*t,spin*t,CORD,1)
		_shower(c,to,(u-.646-.091*i)*5.86,CORD,i*.41,25)


# 触地时刮出逆向火线，第二跳短促而高，接币时绕目标再转半圈。
static func _skip(c: CanvasItem, to: Vector2, u: float) -> void:
	var up := _up(to)
	var bounce := to*.56 - up*22
	var first := Ink.cubic(Vector2.ZERO,to*.1+up*28,to*.37+up*28,bounce)
	var last := Ink.cubic(bounce,bounce+up*76+to*.13,to+up*49-to*.06,to)
	var t := clampf((u-.147)/.339,0,1)
	var j := clampf((u-.486)/.303,0,1)
	var land := smoothstep(.789,.91,u)
	var at := _sample(first,t*t) if u<.486 else _sample(last,j)
	var crush := 1 - smoothstep(0,.063,absf(u-.486))
	for i: int in 3:
		var offset := (i-1)*6
		Ink.stroke(c,first,SPARK[2 if i==1 else 1],7 if i==1 else 2.5,maxf(t*t-.54,j*4),t*t,offset,.82)
		Ink.stroke(c,last,SPARK[3 if i==1 else 2],6 if i==1 else 2,maxf(j-.37,land*1.8),j,offset,.8)
	var scrape := smoothstep(.475,.68,u)
	if scrape>0 and scrape<1:
		for i: int in 5:
			var push := -to.normalized() * (24+i*8)
			var spur := Ink.cubic(bounce,bounce+push*.41,bounce+push*.77+up*(i*4),bounce+push+up*(i*11-11))
			Ink.stroke(c,spur,SPARK[2+i%2],5-i*.58,scrape*scrape,minf(scrape*3,1),0,-.72)
	var wind := sin(PI*smoothstep(0,.146,u))
	at += up*wind*9
	var spin := PI*(1.5*t+1.5*j)+wind*.84
	var size := smoothstep(0,.098,u)*(1-.18*crush+.18*sin(j*PI))*(1-land*land)
	_coin(c,at,size,-.42 + 1.78*crush + j*.65,spin,SPARK,2)
	_shower(c,to,(u-.78)/.22,SPARK,to.angle(),33)
	for i: int in 2:
		var sweep := smoothstep(.726,.982,u)
		var rim := Ink.arc(to,Vector2(33+sweep*7,16+sweep*8),i*PI+sweep*3,i*PI+sweep*3+2.56,-.68)
		Ink.stroke(c,rim,SPARK[i+2],5*sin(sweep*PI))


static func _courier(c: CanvasItem, to: Vector2, u: float) -> void:
	var progress := smoothstep(.127,.811,u)
	var dive := smoothstep(.662,.809,u)
	var phase := u*TAU*3.64
	var perch := -49*sin(progress*2.48)*(1-dive) + sin(phase)*6*(1-dive)
	var at := to*progress + Vector2(0,perch) + _up(to)*sin(progress*TAU)*11
	var body := smoothstep(0,.127,u)*(1-smoothstep(.811,.92,u))
	for side: int in [-1,1]:
		var beat := sin(phase+.26*side)
		var open := smoothstep(.018,.187,u)*(1-smoothstep(.724,.869,u))
		if open < .04: continue
		var pivot := Vector2(11*side,-3)
		var wing := Transform2D((-.33+.62*beat-.84*dive)*side,Vector2(side,1)*open,0,at+pivot*body)
		# 翼尖随拍翼滞后，第三枚飞羽稍晚合拢。
		for j: int in 3:
			var tilt := .32*j+.23*sin(phase-j*.57)
			var feather := wing*Transform2D(tilt,Vector2(1-j*.15,.96-j*.16),0,Vector2(0,j*2))
			c.draw_colored_polygon(feather*_plume,WING[0])
			c.draw_colored_polygon(feather.scaled_local(Vector2(.92,.81))*_plume,WING[3])
			Ink.stroke(c,feather*Ink.cubic(Vector2(0,0),Vector2(10,-2),Vector2(17,-1),Vector2(24,-6)),WING[2],2*open)
	_coin(c,at,body*.92,-.21+.37*sin(phase),.37*sin(phase)+PI*dive,WING,3)
	for i: int in 7:
		var start := .127+i*.092
		var fall := clampf((u-start)/.32,0,1)
		var size := sin(PI*fall)*.38
		if size < .02: continue
		var at_birth := smoothstep(.127,.811,start)
		var pos := to*at_birth+Vector2((-1 if i%2 else 1)*(22+sin(6*fall)*10),-44*sin(2.48*at_birth)+fall*44)
		c.draw_colored_polygon(Transform2D(i*.82+fall*3.0,Vector2.ONE*size,0,pos)*_plume,WING[3])
	_shower(c,to,(u-.803)/.197,WING,.39,27)


# 尾鳍用两片不同相的曲面推水，币面在鱼吻前。到达时游鱼卷身收回，留下钱币。
static func _fish(c: CanvasItem, to: Vector2, u: float) -> void:
	var up := _up(to)
	var path := Ink.cubic(Vector2.ZERO,to*.21-up*68,to*.64+up*116,to,58)
	var f := smoothstep(.097,.824,u)
	var at := _sample(path,f)
	var swim := sin(PI*smoothstep(.023,.871,u))
	var crest := u*TAU*2.7
	var dir := (_sample(path,f+.056)-_sample(path,f-.056)).angle()
	var size := minf(1,swim*1.66)
	var tr := Transform2D(dir,Vector2.ONE*size,0,at+Vector2(-21*size,0).rotated(dir))
	var tail := smoothstep(.294,.86,u)
	Ink.stroke(c,path,KOI[1],8,tail,f,-3,.37)
	Ink.stroke(c,path,KOI[2],3.1,tail,f,5,.32)
	if size > .04:
		for side: int in [-1,1]:
			var tip := Vector2(-49+4*cos(crest),sin(crest-1)*16+side*19)
			var fin := tr*Ink.cubic(Vector2(-13,0),Vector2(-28,side*13),Vector2(-35,sin(crest)*23),tip)
			Ink.stroke(c,fin,KOI[1],14*size,0,1,0,.48)
			Ink.stroke(c,fin,KOI[2],8*size,0,.93,side*2*size,.52)
			Ink.stroke(c,fin,KOI[3],3*size,.31,.98,side*2*size,.72)
			var fan := tr*Transform2D(PI-side*.26*sin(crest),Vector2(.65,side*.79),0,Vector2(4,6*side))
			c.draw_colored_polygon(fan*_plume,KOI[2])
		c.draw_colored_polygon(tr*_scale,KOI[0])
		c.draw_colored_polygon(tr.scaled_local(Vector2(.96,.9))*_scale,KOI[3])
		c.draw_colored_polygon(tr.translated_local(Vector2(2,-1)).scaled_local(Vector2(.78,.74))*_scale,KOI[1])
		for i: int in 3:
			var mark := tr*Ink.arc(Vector2(-10+5*i,0),Vector2(5,4+i),1.85,4.53)
			Ink.stroke(c,mark,KOI[2],2.4*size)
		for side: int in [-1,1]:
			c.draw_circle(tr*Vector2(10,side*6),3*size,KOI[0])
			c.draw_circle(tr*Vector2(11,side*6-1),1.28*size,KOI[3])
	var leap := smoothstep(.799,.951,u)
	_coin(c,at,(.65+.41*leap)*smoothstep(0,.105,u)*(1-pow(leap,4)),-.29+.22*sin(crest),.29*sin(crest)+PI*leap,KOI,0)
	_shower(c,to,(u-.79)/.21,KOI,dir,31)



# 新款：单枚币沿付款→收款的弧线飞行，币体是真三维挤出圆盘，按深度排序面片。
static func _mint_project(v: Vector3, basis: Basis, at: Vector2) -> Vector2:
	var q := basis*v
	return at+Vector2(q.x,q.y-.28*q.z)


static func _mint_flight(c: CanvasItem, to: Vector2, u: float) -> void:
	var f := clampf((u-.155)/.604,0,1)
	var up := _up(to)
	var at := to*f+up*(4*f*(1-f)*clampf(29+to.length()*.15,40,100))
	var wind := smoothstep(0,.155,u)
	at -= (to.normalized()*8+up*6)*sin(PI*wind)
	var landing := smoothstep(.759,.89,u)
	var size := smoothstep(0,.07,u)*(1-smoothstep(.85,.93,u))
	var basis := Basis.from_euler(Vector3(.32+.8*sin(PI*f),TAU*2.15*f, .24+f*2.4))
	var faces: Array[Dictionary] = []
	var p := [Color("704021"),Color("b87b23"),Color("efbd43"),Color("fff0a3")]
	for i: int in 48:
		var a := TAU*i/48.0
		var b := TAU*(i+1)/48.0
		for side: float in [-1.0,1.0]:
			var verts := [Vector3(0,0,side*1.7),Vector3(cos(a)*14,sin(a)*14,side*1.7),Vector3(cos(b)*14,sin(b)*14,side*1.7)]
			var poly := PackedVector2Array()
			var depth := 0.0
			for v: Vector3 in verts:
				poly.append(_mint_project(v*size,basis,at)); depth += (basis*v).z
			faces.append({"p":poly,"z":depth/3,"color":p[2] if side*(basis*Vector3.BACK).z>0 else p[1]})
		var edge := PackedVector2Array()
		var z := 0.0
		for v: Vector3 in [Vector3(cos(a)*14,sin(a)*14,-1.7),Vector3(cos(b)*14,sin(b)*14,-1.7),Vector3(cos(b)*14,sin(b)*14,1.7),Vector3(cos(a)*14,sin(a)*14,1.7)]:
			edge.append(_mint_project(v*size,basis,at)); z += (basis*v).z
		faces.append({"p":edge,"z":z/4,"color":p[1] if i%3 else p[0]})
	faces.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.z < b.z)
	for face: Dictionary in faces:
		if size > .01: c.draw_colored_polygon(face.p,face.color)
	# 两面的压铸纹都随三维旋飞，并贴合当前可见币面。
	var side := 1.0 if (basis*Vector3.BACK).z >= 0 else -1.0
	if size > .01:
		for ring: int in 2:
			var line := PackedVector2Array()
			for j: int in 49:
				var a := TAU*j/48.0
				line.append(_mint_project(Vector3(cos(a)*(11.6-ring),sin(a)*(11.6-ring),side*1.8)*size,basis,at))
			c.draw_polyline(line,p[0] if ring==0 else p[3],.8,true)
		var sign_path := PackedVector2Array()
		for v: Vector2 in [Vector2(-4,5),Vector2(0,-7),Vector2(4,5),Vector2(-4,5),Vector2(0,0),Vector2(4,5)]:
			sign_path.append(_mint_project(Vector3(v.x,v.y,side*1.9)*size,basis,at))
		c.draw_polyline(sign_path,p[0],1.4,true)
	# 只有落袋处短促回光，不制造假的交易、结算或多枚金币。
	if landing > 0 and landing < 1:
		var hook := Ink.cubic(to+Vector2(-21,4),to+Vector2(1,21),to+Vector2(25,-4),to+Vector2(10,-9))
		Ink.stroke(c,hook,p[1],5*(1-landing),landing*.6,minf(1,landing*3),0,-.6)
		Ink.stroke(c,hook,p[3],2*(1-landing),landing*.8,minf(.92,landing*2.7),-1)
