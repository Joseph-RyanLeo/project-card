extends RefCounted

## 排位发生变化才重新起笔。暖色绘日、冷色绘月；逆光处始终留下大块透底。
const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const NAMES := ["曜轮", "云海", "蚀轨", "天翅", "金乌啸月", "日月流冕", "昼锋夜钩", "日珥月钩", "昼夜天平"]
const LIFE := 1.26 # 换排后从显形到碎光散尽的战斗秒数
const DAY := [Color("982442"),Color("ff6220"),Color("ffc530"),Color("fffdd0")] # 日冕与金色高光
const NIGHT := [Color("292366"),Color("5554cf"),Color("62dfff"),Color("f4fff5")] # 月背与冷色高光

static var _crescent := Ink.shape([-8,-18, -19,-2,1,15,17,1,
	14,17,-6,25,-17,11, -25,1,-20,-13,-8,-18], 13)
static var _rim := Ink.shape([-8,-18, -21,0,2,17,17,1, 10,17,-5,19,-15,8,
	-22,0,-17,-12,-8,-18], 12)
static var _fire := Ink.shape([-6,1, -2,-5,-8,-14,4,-22, 1,-17,2,-14,5,-10,
	6,-13,7,-13,9,-15, 6,-8,12,-7,5,2, 0,4,-3,4,-6,1], 6)
static var _cloud := Ink.shape([-36,0, -23,0,-23,-7,-16,-5, -14,-11,-5,-8,-4,-6,
	-2,-17,14,-15,15,-7, 22,-11,25,-2,36,-2, 22,3,-16,2,-36,0], 7)
static var _pinion := Ink.shape([0,0, 7,-7,29,-3,38,-22, 39,-5,21,5,0,0], 10)
static var _wolf := Ink.shape([-24,18, -18,13,-16,8,-14,1, -12,-5,-16,-9,-13,-20,
	-11,-17,-8,-14,-6,-14, -6,-17,-7,-20,-5,-23, -3,-19,-1,-17,0,-14,
	6,-15,6,-12,10,-15, 13,-17,17,-21,18,-20, 20,-18,18,-14,15,-11,
	12,-9,10,-9,9,-7, 13,-8,15,-9,19,-12, 16,-4,7,-5,6,1,
	4,5,9,8,13,9, 10,10,8,10,7,10, 10,16,16,17,21,19,
	8,20,-2,25,-15,26, -12,23,-11,20,-10,16, -15,20,-20,20,-24,18], 5)
static var _raven := Ink.shape([-21,16, -13,8,-9,3,-6,-3, -9,-8,-11,-12,-15,-27,
	-6,-18,-2,-21,0,-13, 7,-18,11,-11,16,-11, 13,-10,11,-9,8,-9,
	6,-6,6,-4,2,0, 0,4,-7,5,-9,15, -10,12,-10,11,-10,10,
	-13,13,-14,14,-16,18, -16,16,-16,14,-15,12, -17,14,-19,15,-21,16], 6)


static func draw(c: CanvasItem, style: int, t: float, ctx: Dictionary) -> void:
	if style == 5:
		_celestial(c,t,ctx)
		return
	if t <= 0 or t >= LIFE: return
	var u := t/LIFE
	var day: bool = ctx.get("front",true)
	var pal := DAY if day else NIGHT
	match style:
		0: _corona(c,u,day,pal)
		1: _horizon(c,u,day,pal)
		2: _eclipse(c,u,day,pal)
		3: _beetle(c,u,day,pal)
		4: _omen(c,u,day,pal)


static func _orb(c: CanvasItem, at: Vector2, scale: float, day: bool, pal: Array, tilt: float) -> void:
	if scale < .035: return
	var tr := Transform2D(tilt,Vector2.ONE*scale,0,at)
	if day:
		c.draw_circle(at,19*scale,pal[0])
		c.draw_circle(at,17*scale,pal[1])
		c.draw_circle(tr*Vector2(1,-1),15*scale,pal[2])
		c.draw_circle(tr*Vector2(2,-3),11*scale,pal[3])
		Ink.stroke(c,tr*Ink.arc(Vector2(1,-1),Vector2(13,13),.45,2.8),pal[3],1.6*scale)
		Ink.stroke(c,tr*Ink.arc(Vector2.ZERO,Vector2(18,18),-2.9,-.68),pal[3],1.3*scale)
	else:
		# 月缺处以夜空衬托星光，避免人物五官从月牙里穿出。
		c.draw_circle(tr*Vector2(-1,-1),17.5*scale,pal[0])
		Ink.stroke(c,tr*Ink.arc(Vector2(-1,-1),Vector2(17.5,17.5),-1.94,-.12),pal[1],1.6*scale)
		Ink.glint(c,tr*Vector2(-5,-11),Vector2(1.4,2.5)*scale,.35,pal[2])
		c.draw_colored_polygon(tr.scaled_local(Vector2(1.12,1.11))*_crescent,pal[0])
		c.draw_colored_polygon(tr*_crescent,pal[1])
		c.draw_colored_polygon(tr*_rim,pal[2])
		Ink.stroke(c,tr*Ink.cubic(Vector2(-9,-16),Vector2(-22,5),Vector2(3,21),Vector2(16,3)),pal[3],3.2*scale)
		Ink.glint(c,tr*Vector2(6,-8),Vector2(8,12)*scale,.21+tilt,pal[3])
		Ink.glint(c,tr*Vector2(-2,-3),Vector2(2,3)*scale,-.3,pal[2])


static func _corona(c: CanvasItem, u: float, day: bool, pal: Array) -> void:
	var at := Vector2(0,-13)
	var bloom := smoothstep(.06,.21,u)
	var k := smoothstep(0,.11,u)+.26*sin(PI*bloom)-smoothstep(.58,.85,u)
	var lift := 1-pow(1-u,4)
	if day:
		for i: int in 11:
			var a := i*TAU/11+.08*cos(i*3.4)+lift*.51
			var flame := Vector2.from_angle(a-PI*.5)
			var breakoff := smoothstep(.43+.11*sin(i),.96,u)
			var width := bloom*(1-breakoff)
			if width < .04: continue
			var tr := Transform2D(a+.27*breakoff,Vector2(.96*width,(1.1+.38*cos(7*i))*(1-breakoff)*bloom),0,at+flame*(13+29*breakoff))
			c.draw_colored_polygon(tr*_fire,pal[1])
			c.draw_colored_polygon(tr.scaled_local(Vector2(.72,.77))*_fire,pal[2])
			Ink.glint(c,tr*Vector2(0,-6),Vector2(2,8)*width,a-.12,pal[3])
	else:
		for i: int in 4:
			var a := -2.5+1.68*i
			var r := 12+lift*(13+i*2)
			var trail := Ink.arc(at,Vector2(r,r*.89),a,a+1.2+lift*.94,-lift)
			var head := smoothstep(.02,.25+i*.038,u)
			var cut := smoothstep(.31+.06*i,.91,u)
			Ink.stroke(c,trail,pal[1],8*k,cut,head,0,.58)
			Ink.stroke(c,trail,pal[2],4*k,cut,head,-1,.56)
			Ink.glint(c,trail[roundi(head*40)],Vector2(5,10)*head*(1-cut),a+1.6,pal[3])
	_orb(c,at,k,day,pal,.45-.72*lift)
	for i: int in 6:
		var a := i*1.04+.31
		var b := smoothstep(.18,.5,u)*(1-smoothstep(.5+.05*sin(i),1,u))
		Ink.glint(c,at+Vector2.from_angle(a)*(18+26*u+4*sin(i*3)),Vector2(6,2)*b,a,pal[2])


static func _horizon(c: CanvasItem, u: float, day: bool, pal: Array) -> void:
	# 云层压住下缘，水面倒影由近到远依次拉开、断裂。
	var rise := smoothstep(0,.41,u)
	var light := smoothstep(.03,.17,u)*(1-smoothstep(.63,.87,u))
	var at := Vector2(-6+10*u,-3-22*rise)
	for i: int in 5:
		var a := i*.64-2.95
		var length := 15+rise*(17+6*sin(i*4))
		var tip := at+Vector2.from_angle(a)*length
		if day:
			Ink.glint(c,tip,Vector2(17,2)*light,a,pal[2])
		else:
			Ink.glint(c,tip,Vector2(3,6)*light*(1+.3*sin(i*4)),.22,pal[3])
	_orb(c,at,light*1.06,day,pal,-.42+.4*rise)
	for i: int in 2:
		var side := 1.0 if i else -1.0
		var tr := Transform2D(-.045*side,Vector2(side*(.74+.16*rise),.78+.38*i)*light,0,Vector2(side*(7+16*rise),-6+i*7))
		if light > .05:
			c.draw_colored_polygon(tr*_cloud,pal[0])
			c.draw_colored_polygon(tr.translated_local(Vector2(1,-2)).scaled_local(Vector2(.96,.93))*_cloud,pal[1])
			Ink.stroke(c,tr*Ink.cubic(Vector2(-4,-7),Vector2(-1,-18),Vector2(12,-18),Vector2(15,-8)),pal[3],2.6*light)
			Ink.stroke(c,tr*Ink.cubic(Vector2(-32,0),Vector2(-15,-6),Vector2(-13,1),Vector2(8,-3)),pal[2],2*light)
	for i: int in 7:
		var f := clampf((u-.036*i)/.76,0,1)
		var y := 4+i*3+4*f
		var x := sin(1.94*i+6*f)*6
		var span := (32-3.9*i)*sin(PI*f)
		if span < .42: continue
		var water := Ink.cubic(Vector2(x-span,y),Vector2(x-4,y+3),Vector2(x+5,y-2),Vector2(x+span,y))
		Ink.stroke(c,water,pal[1],3.9,0,1,0,.42)
		Ink.stroke(c,water,pal[3 if i%2 else 2],2,.11,.89)


static func _eclipse(c: CanvasItem, u: float, day: bool, pal: Array) -> void:
	# 两道偏斜的环分别从天体背后与前方穿过，到相交处才炸出星屑。
	var open := smoothstep(.07,.27,u)
	var k := smoothstep(0,.15,u)*(1-smoothstep(.64,.89,u))
	var at := Vector2(0,-11)
	for pass_id: int in 2:
		if pass_id:
			_orb(c,at,k*(1+.22*sin(open*PI)),day,pal,.47-open*.63)
		for i: int in 2:
			var angle := -.48 if i else .76
			var start := 0.0 if pass_id else -PI
			var curve := Ink.arc(at,Vector2(18+26*open,5+10*k),start,start+PI,angle)
			var a := smoothstep(.44+i*.1,1,u)
			var z := smoothstep(.08*i,.28+.1*i,u)
			var w := (8-3*i)*(1-a)
			Ink.stroke(c,curve,pal[0],w+1,a,z,0,.42)
			Ink.stroke(c,curve,pal[1],w,a,z,-1,.52)
			Ink.stroke(c,curve,pal[2],w*.58,a,z,-2,.41)
			Ink.stroke(c,curve,pal[3],w*.28,a,z,-2.5)
			var p := curve[roundi(40*z)]
			Ink.glint(c,p,Vector2(4,11)*k,angle,pal[3])
	var flash := sin(PI*smoothstep(.23,.66,u))
	Ink.glint(c,at+Vector2(11,10),Vector2(21,6)*flash,-.11,pal[3])


static func _beetle(c: CanvasItem, u: float, day: bool, pal: Array) -> void:
	var k := smoothstep(.02,.2,u)*(1-smoothstep(.61,.91,u))
	var rise := smoothstep(.1,.35,u)
	for s: float in [-1.0,1.0]:
		for i: int in 5:
			var f := clampf((u-.035*i)/.84,0,1)
			var spread := smoothstep(0,.27,f)
			var peel := smoothstep(.54,.98,f)
			var width := spread*(1-peel)
			if width < .04: continue
			var tr := Transform2D(s*(-1.1+spread*(.83+.26*i)+peel*.71),Vector2(s*(1.22-.12*i),1)*width,0,Vector2(s*(5+23*peel),-6+i*2-8*peel))
			c.draw_colored_polygon(tr*_pinion,pal[0])
			c.draw_colored_polygon(tr.scaled_local(Vector2(.95,.85))*_pinion,pal[1])
			Ink.stroke(c,tr*Ink.cubic(Vector2(4,0),Vector2(20,-3),Vector2(31,-7),Vector2(36,-18)),pal[2],4*width)
			Ink.stroke(c,tr*Ink.cubic(Vector2(8,1),Vector2(18,0),Vector2(29,-5),Vector2(32,-10)),pal[3],1.5*width)
		var horn := Ink.cubic(Vector2(0,6),Vector2(s*15,4),Vector2(s*26,-17),Vector2(s*12,-29))
		Ink.stroke(c,horn,pal[0],6*k)
		Ink.stroke(c,horn,pal[2],3*k,.1,1,-s)
	_orb(c,Vector2(0,-6-18*rise),.82*k,day,pal,-.15)
	Ink.glint(c,Vector2(0,10),Vector2(12,23)*k,0,pal[0])
	Ink.glint(c,Vector2(0,10),Vector2(8,19)*k,0,pal[2])
	Ink.glint(c,Vector2(0,7),Vector2(3,11)*k,0,pal[3])


static func _omen(c: CanvasItem, u: float, day: bool, pal: Array) -> void:
	var open := smoothstep(.06,.37,u)
	var k := smoothstep(0,.13,u)*(1-smoothstep(.63,.91,u))
	_orb(c,Vector2(6,-14-9*open),1.42*k,day,pal,-.36)
	var form := smoothstep(.08,.28,u)*(1-smoothstep(.57,.82,u))
	if form > .04:
		if day:
			var at := Vector2(-18+22*open+18*pow(u,4),12-19*open-28*pow(u,5))
			var tr := Transform2D(.36-.59*open,Vector2.ONE*form,0,at)
			c.draw_colored_polygon(tr*_raven,pal[0])
			for j: int in 4:
				var tilt := .26*j-.22-.35*cos(u*11)
				var flap := Transform2D(tilt,Vector2(-1.02+.11*j,1),0,Vector2(-3,-2))
				c.draw_colored_polygon(tr*flap*_pinion,pal[0])
				Ink.stroke(c,tr*flap*Ink.cubic(Vector2(3,0),Vector2(24,-2),Vector2(28,-4),Vector2(36,-15)),pal[1],1.7*form)
			Ink.glint(c,tr*Vector2(7,-12),Vector2(3,1.6)*form,-.22,pal[3])
		else:
			var tr := Transform2D(.25-.42*open,Vector2.ONE*form,0,Vector2(-5,15-13*open))
			Ink.stroke(c,tr*Ink.cubic(Vector2(-6,-22),Vector2(0,-4),Vector2(17,-20),Vector2(18,-20)),pal[2],3*form)
			c.draw_colored_polygon(tr*_wolf,pal[0])
			Ink.stroke(c,tr*Ink.cubic(Vector2(-20,16),Vector2(-12,11),Vector2(-15,-7),Vector2(-13,-18)),pal[2],2.6*form)
			Ink.stroke(c,tr*Ink.cubic(Vector2(-8,19),Vector2(-5,17),Vector2(-8,7),Vector2(-2,1)),pal[1],4*form)
			Ink.glint(c,tr*Vector2(3,-10),Vector2(4,1.7)*form,-.5,pal[3])
	for i: int in 5:
		var f := clampf((u-.24-.047*i)/.55,0,1)
		var wind := Ink.cubic(Vector2(-41,30),Vector2(-22,-8+i*9),Vector2(29,31-i*3),Vector2(44,-6-i*5))
		Ink.stroke(c,wind,pal[1],(9-i)*sin(PI*f),f*f,sqrt(f))
		Ink.stroke(c,wind,pal[3],2*sin(PI*f),f*f,sqrt(f),-1)


static func _celestial(c: CanvasItem, t: float, ctx: Dictionary) -> void:
	if t <= 0 or t >= LIFE: return
	var u := t/LIFE
	var day: bool = ctx.get("front",true)
	var pal := DAY if day else NIGHT
	var at := Vector2(24,-29)
	var open := smoothstep(0,.2,u)
	var core := open*(1-smoothstep(.44,.73,u))
	var path := PackedVector2Array()
	# 同一个连续日轮边界有偏心与压扁，月轮直接挖掉右侧，绝不填实缺口。
	if day and core > .01:
		for j: int in 65:
			var a := TAU*j/64.0
			var r := (8.3+.7*sin(3*a+.2)+.4*cos(5*a))*core
			path.append(at+Vector2(cos(a)*r,sin(a)*r*.92))
		c.draw_colored_polygon(path,pal[1])
		c.draw_circle(at+Vector2(-1,-1),6.2*core,pal[2])
		Ink.stroke(c,Ink.arc(at+Vector2(-.7,-.8),Vector2(5,4.5)*core,-2.7,-.65),pal[3],2*core)
	elif not day and core > .01:
		# 月牙两边分别重画，内缘向上回折，负形始终透出卡图。
		path = Ink.shape([-1,-10,-15,-4,-9,13,6,8,1,9,-4,4,-4,-1,-5,-5,-2,-8,-1,-10],12)
		for j: int in path.size():
			var p := path[j]
			path[j] = at+Vector2(p.x*(1.07+.06*sin(u*9+p.y*.2)),p.y*1.12)*core
		c.draw_colored_polygon(path,pal[1])
		var rim := Ink.cubic(at+Vector2(-1,-9)*core,at+Vector2(-13,-2)*core,at+Vector2(-8,11)*core,at+Vector2(5,8)*core)
		Ink.stroke(c,rim,pal[2],3.2*core)
		Ink.stroke(c,rim,pal[3],1.2*core,.05,.6,-.5)
	# 日冕三笔不等长且非等角；月光是斜向绕行的两道半环，前后错拍剥落。
	for i: int in (3 if day else 2):
		var f := clampf((u-.045*i)/(.91-.04*i),0,1)
		var peel := smoothstep(.35+.08*i,.97,f)
		var weight := smoothstep(0,.13,f)*(1-smoothstep(.57,.98,f))
		var a: float = [-2.8,-.65,1.52][i] if day else -2.4+2.8*i
		var radius := 10+6*open+7*peel
		var curl := Ink.arc(at+Vector2(-2*peel,2*peel),Vector2(radius,radius*(.74 if day else .52)),a,a+(2.1 if i==0 else 1.4),.15*sin(f*5))
		var tail := peel*(.77 if i==0 else .88)
		Ink.stroke(c,curl,Color(pal[1],.10),9*weight,tail,1)
		Ink.stroke(c,curl,pal[0],5*weight,tail,1,0,.55)
		Ink.stroke(c,curl,pal[1],4*weight,tail,1,-.35,.65)
		Ink.stroke(c,curl,pal[2],2.4*weight,tail+.04, .97,-.7,.6)
		Ink.stroke(c,curl,pal[3],.9*weight,tail+.1,.85,-1,.4)
		# 回勾与原环分离，开口不会被内层覆盖。
		var tip: Vector2 = curl[40]
		var hook := Ink.cubic(tip,tip+Vector2(6,-4),tip+Vector2(3,-10),tip+Vector2(-1,-7))
		Ink.stroke(c,hook,pal[2],2*weight,peel*.6,1)
	if u > .63:
		for i: int in 3:
			var f := clampf((u-.63-.047*i)/.23,0,1)
			if f <= 0 or f >= 1: continue
			var p := at+Vector2(-15+13*i,(-13+7*i)-8*f)
			c.draw_rect(Rect2(p.round(),Vector2(2,2)),Color(pal[2],1-f))
