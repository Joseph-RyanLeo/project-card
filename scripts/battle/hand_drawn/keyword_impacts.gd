extends RefCounted

## 三个瞬时关键词的原创魔法笔面。只读既有卡面锚点，时间直接使用原 LIFE 的战斗秒。
## 主笔以两条异形边缝合；色层共用真实裂口，人物所在的中央区域保持开敞。
const Brush = preload("res://scripts/battle/hand_drawn/keyword_brush.gd")
const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const Cel = preload("res://scripts/battle/hand_drawn/keyword_cel_ink.gd")
const EMBER := [Color("741433"),Color("f33e24"),Color("ffad27"),Color("fff1b9")]
const SPELL := [Color("29136c"),Color("7540f4"),Color("42dbff"),Color("e1ffff")]
const SOUL := [Color("123c67"),Color("0bc6b6"),Color("a5ffb4"),Color("f5ffda")]
const ROSE := [Color("5f1b70"),Color("e849bd"),Color("ffa7eb"),Color("fff4fd")]

# 魂头的偏斜焰冠、掀起的肩、反向凹口与下方长尾组成连续魂体。
static var _soul_head := [
	Ink.shape([0,22, -8,17,-26,7,-18,-7, -28,-17,-8,-22,-3,-37, 0,-22,14,-24,19,-11, 23,-23,29,-25,31,-29, 39,-11,22,5,10,0, 5,6,9,11,0,22]),
	Ink.shape([0,18, -8,13,-21,6,-14,-6, -21,-16,-7,-19,-3,-30, 3,-18,14,-19,17,-8, 20,-13,26,-18,29,-23, 30,-8,19,1,9,-3, 2,3,7,9,0,18]),
	Ink.shape([-2,11, -11,9,-16,0,-11,-7, -12,-15,-5,-16,-3,-23, 1,-14,7,-16,10,-8, 8,-3,0,-2,-2,11]),
	Ink.shape([-9,-1, -14,-9,-7,-16,-4,-23, -3,-14,3,-17,4,-10, -4,-8,-5,-4,-9,-1]),
]


static func draw(c: CanvasItem, key: StringName, t: float, ctx: Dictionary, release: float) -> void:
	if t <= 0 or release >= 1: return
	var strength := 1.0 - clampf(release,0,1)
	match key:
		&"rush": _rush(c,t,ctx,strength)
		&"incantation": _incantation(c,t,ctx,strength)
		&"last_wish": _last_wish(c,t,ctx,strength)


static func _rush(c: CanvasItem, t: float, ctx: Dictionary, strength: float) -> void:
	if t >= 1.32: return
	var action: Vector2 = ctx.get("action",Vector2(-42,-61))
	var ground: Vector2 = ctx.get("health",Vector2(44.5,28.5))
	var offset := Vector2(0,action.y+61)
	var foot := Vector2(-38,ground.y-1)
	# 脚边压下的短光先缩紧，朱金前锋随后沿左卡缘抽上，越过肩部斜冲向右上。
	var coil := _window(t,.015,.10,.19,.30)*strength
	Brush.glow(c,foot+Vector2(-2,-3),Vector2(17,9),Color(EMBER[1],.28*coil),-.65)
	Brush.flare(c,foot,Vector2(15,3)*coil,Color(EMBER[3],coil),-.84)
	var age := (t-.07)/.88
	if age > 0 and age < 1:
		var front := smoothstep(0,.31,age)
		var tail := .79*smoothstep(.29,1,age)
		var full := Brush.curve(foot,Vector2(-88,-35)+offset,Vector2(-59,-89)+offset,Vector2(61,-91)+offset,40)
		var path := Brush.section(full,tail,front)
		var force := smoothstep(0,.15,age)*(1-smoothstep(.69,1,age))*strength
		_riven(c,path,14.6*force,EMBER,age,0,.53)
		if path.size() > 1:
			var tip := path[-1]
			var flash := _window(t,.16,.25,.32,.43)*strength
			Brush.glow(c,tip,Vector2(43,19),Color(EMBER[1],.46*flash),-.31)
			Brush.flare(c,tip,Vector2(22,6.3)*flash,Color(EMBER[3],flash),-.40)
			# 三根细脊落在外刃，不能把主笔挤成均匀的白色光管。
			for j: int in 3:
				var s := .13+j*.145
				if front < s+.13: continue
				var glint_path := Brush.section(full,maxf(tail,s),minf(front,s+.10))
				Brush.stroke(c,glint_path,(1.4-j*.20)*force,EMBER,.65*(1-smoothstep(.23,.52,age)),.65)
	# 斜冲尖先到，翻起的厚腹晚两格到；向外的利楔与后面的撕边分开走。
	var hit := (t-.20)/.62
	if hit > 0 and hit < 1:
		var launch := 1-pow(1-clampf(hit/.75,0,1),3)
		var drift := Vector2(19,-12)*smoothstep(.48,1,hit)
		var a := Vector2(-12,-66)+offset+drift
		var b := Vector2(36,-65-8*launch)+offset+drift
		var d := Vector2(48,-88)+offset+drift
		var e := Vector2(72+18*launch,-92-16*launch)+offset+drift
		var edge := Brush.curve(a,b,d,e,28)
		var width := 12.2*_window(hit,0,.13,.38,1)*strength
		_riven(c,edge,width,EMBER,hit,1,.69)
		var counter := Brush.curve(Vector2(16,-71)+offset+drift,Vector2(51,-52)+offset+drift,Vector2(65,-54)+offset+drift,Vector2(67,-83)+offset+drift,20)
		Brush.stroke(c,Brush.section(counter, .64*smoothstep(.26,1,hit),smoothstep(0,.32,hit)),3.8*width/12.2,EMBER,.88,.64)
	# 受力瞬间的窄白锋和远处的朱色压力线错开，给斜冲留下长度与深度。
	var wind := _window(t,.14,.25,.34,.61)*strength
	for j: int in 3:
		var streak := Brush.curve(Vector2(-54-j*6,-3-j*18)+offset,Vector2(-75,-67-j*9)+offset,
				Vector2(7,-99-j*8)+offset,Vector2(54+j*9,-92-j*10)+offset,24)
		Brush.stroke(c,Brush.section(streak,.56*smoothstep(.25,.59,t),smoothstep(.13,.33,t)),(2.5-.56*j)*wind,EMBER,.70,.76)
	Brush.glow(c,Vector2(-42,-48)+offset,Vector2(44,52),Color(EMBER[1],.61*wind),.6)
	_splinters(c,Vector2(49,-89)+offset,Vector2(1,-.55),t-.19,EMBER,7,.97*strength)
	var strike := Vector2(44,-84)+offset
	var shine := _window(t,.18,.29,.33,.50)
	Brush.glow(c,strike,Vector2(59,43)*wind,Color("ff6510b2"))
	Brush.flare(c,strike,Vector2(55,18)*shine,EMBER[3],-.38)
	for i: int in 6:
		var u := (t-.17-.027*i)/.46
		if u <= 0 or u >= 1: continue
		var x := -71+16*i
		var p := Vector2(x,-49-39*sin(.36+i*.45))+offset
		var d := Vector2(8+3*i,-33+2*i)
		var streak := Brush.curve(p,p+d*.44,p+d*.78+Vector2(13,-4),p+d*1.3)
		Brush.stroke(c,Brush.section(streak,u*.86,smoothstep(0,.44,u)),(1.5+i%3)*sin(PI*u),EMBER,.95,.41)
	var salute := _window(t,.09,.17,.22,.36)*strength
	Brush.flare(c,action+Vector2(-2,-1),Vector2(8,12)*salute,Color(EMBER[3],salute),-.28)
	_splinters(c,Vector2(53,-65)+offset,Vector2(1,-.55),t-.39,EMBER,6,strength)
	_splinters(c,Vector2(-48,-29)+offset,Vector2(-.7,-1),t-.46,EMBER,3,.70*strength)


# 近侧环切过卡底，远侧藏进画中。符字先随圆弧转，然后各自拔高解体。
static func _sigil(c: CanvasItem, t: float, strength: float) -> void:
	var flash := _window(t,.04,.30,.53,1.08)*strength
	if flash <= .01: return
	var lift := smoothstep(.42,1.04,t)
	var at := Vector2(-2,16-14*lift)
	var radius := Vector2(69,18)*(.66+.34*flash+.27*lift)
	var tilt := -.22 + .09*lift
	Brush.glow(c,at,radius*Vector2(1.36,2.08),Color(SPELL[1],.72*flash),tilt)
	for j: int in 4:
		var angular := PI*.5*j-.85+t*2.56
		var outer := Ink.arc(at,radius,angular,angular+1.46*flash,tilt)
		var inner := Ink.arc(at,radius*.90,angular-.27,angular+1.23,tilt)
		Brush.stroke(c,outer,(1.6+1.1*sin(angular+.92))*flash,SPELL,1,.52)
		Ink.stroke(c,inner,Color(SPELL[2] if j%2 else ROSE[2],.89*flash),1.15*flash)
	for j: int in 18:
		var a := TAU*j/18.0-t*1.8
		var u := _window(t,.08+.021*(j%6),.26+.024*(j%5),.53+.02*(j%4),.92+.02*(j%5))
		var pos := at+(Vector2.from_angle(a)*radius*1.03).rotated(tilt)-Vector2(0,(13+5*(j%5))*lift)
		if j%3:
			var d := Vector2.from_angle(a-.2)*u
			Ink.stroke(c,PackedVector2Array([pos+d*2,pos+d*7]),Color(SPELL[2],flash),2.4)
		else:
			var tr := Transform2D(-.25+sin(a)*.34,Vector2(.8,1)*u,0,pos)
			c.draw_polyline(tr*PackedVector2Array([Vector2(-3,0),Vector2(0,-6),Vector2(3,0),Vector2(0,5),Vector2(-3,0)]),Color(ROSE[3],flash),1.15,true)
			Brush.flare(c,pos,Vector2(5,10)*u,ROSE[2],.3)


static func _incantation(c: CanvasItem, t: float, ctx: Dictionary, strength: float) -> void:
	var action: Vector2 = ctx.get("action",Vector2(-42,-61))
	# 两股电光自低处的法环拔起，左短右长。最亮的一拍，一颗四芒星在右上侧绽开。
	for j: int in 2:
		var age := (t-.07-j*.08)/1.13
		if age <= 0 or age >= 1: continue
		var high := smoothstep(0,.32,age)
		var low := .89*smoothstep(.36,.98,age)
		var force := _window(age,.01,.23,.43,1)*strength
		var dir := 1-2*j
		var tip := Vector2(dir*(30+18*j),action.y-21+47*j-19*age)
		var stem := Brush.curve(Vector2(dir*16,26),Vector2(dir*106,9),Vector2(dir*28,-21),Vector2(dir*51,-40+18*j),28)
		stem.append_array(Brush.curve(stem[-1],Vector2(dir*86,-65+28*j),tip+Vector2(-dir*8,34),tip,19).slice(1))
		_riven(c,Brush.section(stem,low,high),(10.2-3*j)*force,SPELL,age,2+j,.62)
		var braid := Brush.curve(Vector2(dir*37,10),Vector2(dir*82,0),Vector2(dir*29,-19),Vector2(dir*66,-55+18*j))
		Brush.stroke(c,Brush.section(braid,low,high),3.1*force,ROSE,.88,.44)
		Brush.glow(c,stem[26],Vector2(27,50)*force,Color(SPELL[1],.50*force),dir*.17)
	_sigil(c,t,strength)
	var up := smoothstep(.28,1.17,t)
	var star := Vector2(30+9*up,action.y-24-29*up)
	var bloom := _window(t,.20,.36,.46,.99)*strength
	if bloom > .005:
		Brush.glow(c,star,Vector2(57,54)*bloom,Color(SPELL[1],.82*bloom))
		Brush.glow(c,star,Vector2(24,29)*bloom,Color(SPELL[2],.97*bloom))
		for i: int in 2:
			var tr := Transform2D(t*.85-.47+i*.39,Vector2(1+i*.26,1.0)*bloom,0,star)
			var shape := PackedVector2Array([Vector2(-16,0),Vector2(0,-26),Vector2(16,0),Vector2(0,26),Vector2(-16,0)])
			c.draw_polyline(tr*shape,Color(SPELL[2] if i else ROSE[2],.8*bloom),1.35,true)
		Brush.flare(c,star,Vector2(37,48)*bloom,SPELL[3],t*.85-.47)
		Brush.flare(c,star,Vector2(18,15)*bloom,ROSE[3],.89)
	for j: int in 13:
		var u := (t-.115-.047*j)/.68
		if u <= 0 or u >= 1: continue
		var k := _window(u,0,.18,.29,1)*strength
		var at := Vector2((1-2*(j%2))*(39+23*sin(7*j+u*4)),15-18*(j%4)-71*u)
		Brush.flare(c,at,Vector2(3.5,7)*k,Color(ROSE[2] if j%2 else SPELL[3],.94*k),-.2+j*.17)
	_splinters(c,star,Vector2(-.6,-1),t-.46,SPELL,6,strength)
	_splinters(c,Vector2(-47,-42),Vector2(-.4,-1),t-.68,ROSE,3,.75*strength)


static func _last_wish(c: CanvasItem, t: float, ctx: Dictionary, strength: float) -> void:
	var health: Vector2 = ctx.get("health",Vector2(44.5,28.5))
	var root := Vector2(0,health.y-9)
	var age := (t-.035)/1.31
	if age <= 0 or age >= 1: return
	var lift := smoothstep(.01,.31,age)
	var departure := smoothstep(.31,.97,age)
	var force := _window(age,0,.17,.4,1)*strength
	# 从退场卡位的余焰里扯出弯长魂尾，火冠先扬起，魂尾稍后才离地。
	var head := root+Vector2(16*sin(age*8.4)-11*lift, -103*lift-38*departure)
	var tail := Brush.curve(root,root+Vector2(-40*lift,19*lift),Vector2(-78,-26)*lift+root*(1-lift),head+Vector2(0,12)*lift,42)
	var trail := Brush.section(tail,.93*smoothstep(.36,1,age),1)
	Brush.glow(c,head,Vector2(54,66)*force,Color("00dcd799"),.25)
	_riven(c,trail,15.5*force,SOUL,age,4,.60)
	var embodied := _window(age,.045,.23,.49,.89)*strength
	if embodied > .01:
		var pose := Transform2D(.24-.36*departure,Vector2(.84,.92)*embodied,0,head)
		Cel.cel(c,_soul_head,SOUL,pose,maxf(0,age-.15),Vector2(.8,-.6),-3)
		for side: int in [-1,1]:
			var eye := pose*Vector2(5*side,-7)
			Ink.glint(c,eye,Vector2(2.4,5)*embodied,side*.25,SOUL[0])
		Brush.glow(c,head+Vector2(-7,-16),Vector2(22,26)*embodied,Color(SOUL[2],.38*embodied),.28)
	# 外侧两道细烟沿不同弧度晚半拍抽离，内外留出的空隙能看见退场中的人物。
	for j: int in 2:
		var u := (t-.11-.07*j)/1.08
		if u <= 0 or u >= 1: continue
		var w := _window(u,.01,.17,.34,1)*strength
		var o := Vector2(-8*j,-22*smoothstep(.26,.91,u))
		var strand := Brush.curve(root+Vector2(2,4),Vector2(-53+124*j,31)+o,Vector2(-75+92*j,-59)+o,Vector2(-35+85*j,-66+23*j)+o)
		var trace := Brush.section(strand,.84*smoothstep(.33,.98,u),smoothstep(0,.31,u))
		Brush.stroke(c,trace,(3.1+1.2*j)*w,SOUL,.88,.64)
		if trace.size()>2:
			Brush.glow(c,trace[-1],Vector2(15,28)*w,Color(SOUL[1],.59*w))
			Brush.flare(c,trace[-1],Vector2(4,9)*w,SOUL[2],-.37)
	var tether := _window(t,.01,.08,.26,.68)*strength
	Brush.flare(c,root,Vector2(36,7)*tether,Color(SOUL[2],.8*tether),-.06)
	_splinters(c,head,Vector2(.45,-1),t-.47,SOUL,6,strength)
	_splinters(c,root+Vector2(23,-20),Vector2(.2,-1),t-.39,SOUL,5,.88*strength)
	for j: int in 8:
		var u := (t-.13-.08*j)/.71
		if u <= 0 or u >= 1: continue
		var at := Vector2(-42+fposmod(27*j,83),5-16*(j%3))+Vector2(9*sin(u*4+j),-68*u)
		var wisp := Brush.curve(at+Vector2(-5,9),at+Vector2(8,1),at+Vector2(-5,-5),at+Vector2(2,-15),18)
		Brush.stroke(c,wisp,(2.6-.5*(j%4))*sin(PI*u)*strength,SOUL,.80,.61)


static func _window(t: float, begin: float, attack: float, hold: float, end: float) -> float:
	return smoothstep(begin,attack,t)*(1-smoothstep(hold,end,t))


static func _riven(c: CanvasItem, path: PackedVector2Array, width: float, palette: Array,
		age: float, gesture: int, belly: float) -> void:
	if path.size() < 3 or width < .12: return
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	var last := path.size()-1
	var break_up := smoothstep(.40,.95,age)
	for i: int in path.size():
		var u := i/float(last)
		var tangent := path[mini(i+1,last)]-path[maxi(0,i-1)]
		if tangent.length_squared() < .00001: tangent = Vector2.UP
		var n := tangent.orthogonal().normalized()
		# 一侧长而绷，另一侧短而深；两个咬口不等距、不等宽，避免机械的波纹管。
		var pressure := pow(maxf(0,sin(PI*pow(u,1.35))),.69)
		if gesture == 0:
			pressure *= .23+1.25*smoothstep(.20,.82,u)
		elif gesture in [2,4]:
			pressure *= .26+1.22*smoothstep(.24,.75,u)
		var bite := Ink.tooth(u,.27+.025*(gesture%3),.035,.12)*(.22+.40*break_up)
		bite += Ink.tooth(u,.69,.08,.045)*(.13+.47*break_up)
		if gesture in [2,4]:
			bite += Ink.tooth(u,.76,.045,.11)*(.54+.13*break_up)
		var ripple := .10*sin(u*9+gesture*.91)
		a.append(path[i]+n*width*pressure*(.72+ripple-bite))
		b.append(path[i]-n*width*pressure*(.40+.08*sin(u*6+gesture*.7)))
	# 所有色层在同一位置断开；近白芯比体色早退，外沿还在外扩时腹内已出现空隙。
	var gap := .19*break_up
	var seam := .39+.025*(gesture%3)
	_band(c,a,b,palette[0],palette[1],0,1,seam,gap,.80)
	_band(c,a,b,palette[1],palette[2],.055,.90,seam,gap+.008,1.0)
	_band(c,a,b,palette[2],palette[1],.15,.53,seam,gap+.022,.96)
	var white := 1-smoothstep(.24,.51,age)
	if white > .01:
		_band(c,a,b,Color(palette[3],white),Color(palette[2],white*.86),.205,.305,seam,gap+.035,.92)
	# 窄受光边在主亮面退下后仍引导视线，最长端留原饱和体色。
	if age > .31 and age < .83:
		var edge := PackedVector2Array()
		for i: int in a.size(): edge.append(a[i].lerp(b[i],.10))
		Ink.stroke(c,edge,Color(palette[2],.68),width*.12,.08,minf(.91,belly+.2),0,.45,.62)


static func _band(c: CanvasItem, a: PackedVector2Array, b: PackedVector2Array,
		color_a: Color, color_b: Color, low: float, high: float, seam: float, gap: float, alpha: float) -> void:
	var vertices := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var prior := -1
	var last := a.size()-1
	for i: int in a.size():
		var u := i/float(last)
		var distance := absf(u-seam)
		if distance < gap:
			prior = -1
			continue
		var pinch := (1-smoothstep(gap,gap+.16,distance))*minf(1,gap*24)
		# 裂口两端向不同侧斜撕，不能留下横切胶带一样的方头。
		var torn_tip := .27 if u < seam else .72
		var lo := lerpf(low,torn_tip,pinch)
		var hi := lerpf(high,torn_tip,pinch)
		var index := vertices.size()
		vertices.append(a[i].lerp(b[i],lo))
		vertices.append(a[i].lerp(b[i],hi))
		# 颜色沿长度变化；腹部饱和高亮，尾根保留深色，不依赖光晕来填重量。
		var light := .23+.77*pow(maxf(0,sin(PI*u)),.55)
		var ca := color_a.lerp(color_b,.21*light)
		var cb := color_a.lerp(color_b,.64+.30*light)
		colors.append(Color(ca,ca.a*alpha))
		colors.append(Color(cb,cb.a*alpha))
		if prior >= 0: indices.append_array(PackedInt32Array([prior,prior+1,index,index,prior+1,index+1]))
		prior = index
	if indices.size() > 0:
		RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),indices,vertices,colors,PackedVector2Array())


static func _splinters(c: CanvasItem, at: Vector2, direction: Vector2, time: float,
		palette: Array, count: int, strength: float) -> void:
	for j: int in count:
		var u := (time-.025*(j%3))/(.37+.038*j)
		if u <= 0 or u >= 1: continue
		var forward := direction.normalized().rotated((j%3-1)*.31)
		var travel := (23+9*j)*(u-.27*u*u)
		var q := at+forward*travel+forward.orthogonal()*(j%2*2-1)*(2+3*u)
		var length := (7+2*(j%3))*(1-u)*strength
		var normal := forward.orthogonal()*(1.2+.4*(j%2))*(1-u)*strength
		var polygon := PackedVector2Array([q-forward*length,q+normal,q+forward*length*.36,q-normal*.45])
		Brush.shard(c,polygon,palette[2 if j%3 == 0 else 1])
		if j%3 == 0:
			Brush.flare(c,q,Vector2(4,1.6)*(1-u)*strength,Color(palette[3],.7*(1-u)),forward.angle())
