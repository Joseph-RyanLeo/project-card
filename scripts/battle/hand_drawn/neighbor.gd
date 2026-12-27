extends RefCounted

## 火与枝叶都从种族徽记下方生长。第一拍只在条件刚成立时播放，之后保持周期连续。
const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const NAMES := ["炉心", "风中炬", "双狐灯", "归燕", "麦穗结", "同炉息", "并焰同息", "并焰相传", "同盟双环"]
const LIFE := 2.4 # 两次强弱不同的呼吸组成一个周期，单位为战斗秒
const COAL := Color("98243b") # 炭火暗面
const FIRE := Color("ff5b1e") # 外焰
const SUN := Color("ffbe29") # 中焰
const HOT := Color("fff7ae") # 炉心

# 顶端折回的火舌与左侧断口处各留一道冷色空隙。
static var _flame := Ink.shape([
	0,8, -9,8,-13,2,-10,-6, -9,-3,-8,-3,-7,-3,
	-10,-10,-4,-11,-5,-17, -2,-15,-1,-12,-2,-8,
	4,-14,-2,-18,5,-25, 3,-17,12,-15,8,-5,
	10,-6,11,-8,11,-10, 15,-1,11,7,0,8], 6)
static var _lick := Ink.shape([
	0,5, -7,7,-11,0,-8,-2, -8,1,-5,1,-5,-1,
	-6,-6,-3,-8,-4,-11, -1,-9,-3,-7,0,-6,
	4,-8,6,-13,4,-17, 10,-12,3,-8,7,-4,
	8,-3,9,-3,10,-5, 10,1,8,4,0,5], 6)
static var _coal := Ink.shape([
	0,4, -6,6,-8,3,-8,0, -5,4,-4,-3,-5,-5,
	0,-4,1,-8,2,-11, 5,-6,2,-4,7,-2, 9,2,4,4,0,4], 5)
static var _leaf := Ink.shape([0,0, -5,-5,-2,-9,5,-12, 2,-9,7,-3,0,0], 6)
static var _wing := Ink.shape([
	0,0, -6,-1,-10,-8,-17,-8, -12,-10,-7,-10,-3,-6,
	-5,-12,-4,-15,-1,-20, -1,-14,4,-9,1,-4, 3,-4,4,-3,6,-2,
	3,-2,3,0,0,0], 6)


static func draw(c: CanvasItem, style: int, t: float, ctx: Dictionary) -> void:
	if style == 5:
		_ember_breath(c,t,ctx)
		return
	var o: Vector2 = ctx.get("race", Vector2(0,32))
	var p := TAU * fposmod(t,LIFE) / LIFE
	var ignite := smoothstep(0,.11,t) * (1.0 - smoothstep(.11,.41,t))
	var breath := .5 + .33*sin(2*p-.4) + .17*sin(p+.9)
	match style:
		0: _hearth(c,o,p,breath,ignite)
		1: _gale(c,o,p,breath,ignite)
		2: _foxfire(c,o,p,breath,ignite)
		3: _swallows(c,o,p,breath,ignite)
		4: _wheat(c,o,p,breath,ignite)
	if ignite > 0:
		for i: int in 2:
			var side := 1.0 if i else -1.0
			var fan := Ink.cubic(o+Vector2(0,6),o+Vector2(15*side,9),o+Vector2(21*side,-4),o+Vector2(18*side,-18))
			Ink.stroke(c,fan,HOT,3*ignite,smoothstep(.12,.41,t),smoothstep(0,.25,t),0,-.5)


static func _hearth(c: CanvasItem, o: Vector2, p: float, b: float, flare: float) -> void:
	# 同高处共用横向流场，火尖落后根部半拍，外焰与亮芯分别收缩。
	var layers := [_flame,_flame,_lick,_coal]
	var palette := [COAL,FIRE,SUN,HOT]
	for k: int in 4:
		var path: PackedVector2Array = layers[k].duplicate()
		var width := .94 + .15*b + .21*flare - .085*k
		var height := .62 + .3*b + .43*flare + .07*sin(5*p-.55*k)
		if k == 0: height += .12
		for j: int in path.size():
			var at := path[j]
			var rise := maxf(-at.y/22,0)
			at.x = at.x*width + rise*(3.3*sin(p*3+rise*5)+1.5*sin(p*6+rise*3))
			at.y *= height if at.y < 0 else width
			path[j] = o+at
		c.draw_colored_polygon(path,palette[k])
	for i: int in 4:
		var u := fposmod(p*3/TAU + i*.279,1)
		var r := sin(PI*u)
		var at := o+Vector2((8+i%2*4)*cos(i*3.08)+3*sin(p*4+i), -5-u*(14+i*3))
		if r > .08: c.draw_colored_polygon(Transform2D(.4*sin(p*3+i),Vector2(.38,.55)*r,0,at)*_leaf,SUN if i%2 else FIRE)


static func _gale(c: CanvasItem, o: Vector2, p: float, b: float, flare: float) -> void:
	# 三股风把火向右吹开。风口夹住根部，尖端交替折返。
	for i: int in 3:
		var h := p*3 - i*2.4
		var run := (19+6*sin(h)+7*flare)*(1-.18*i)
		var end := o+Vector2(run-8*i,-10-6*i+3*cos(h))
		var gust := Ink.cubic(o+Vector2(-7+i*5,5),o+Vector2(13+6*b,-1),end+Vector2(-14,3+9*sin(h+.6)),end)
		var w := (12-2*i)*(1+.3*b+.4*flare)
		Ink.stroke(c,gust,COAL,w,0,1,0,-.45,.9)
		Ink.stroke(c,gust,FIRE,w*.81,.04,.96,0,-.6)
		Ink.stroke(c,gust,SUN,w*.52,.01,.82,-1,-.6)
		Ink.stroke(c,gust,HOT,w*.23,.08,.68,-1,-.65)
		Ink.stroke(c,gust,FIRE,1.7,.45,.94,4+i*1.25)
		var spark := .5+.5*sin(h+.8)
		Ink.glint(c,end+Vector2(4,-3),Vector2(6,2)*spark,-.5,SUN)
	var base := Ink.arc(o,Vector2(10+3*b,6),.3,3.9,-.18)
	Ink.stroke(c,base,FIRE,5)
	Ink.stroke(c,base,HOT,2,.07,.87,-.8)


static func _foxfire(c: CanvasItem, o: Vector2, p: float, b: float, flare: float) -> void:
	# 狐火顺着相反的弧线钻出图标，前后错开；火尾先折成钩，再向上甩掉。
	for i: int in 2:
		var s := 1.0 if i else -1.0
		var h := 2*p + 2.6*i
		var lift := .5+.5*sin(h)
		var head := o+Vector2(s*(9+4*lift+3*flare),1-8*lift)
		var hook := Ink.cubic(o+Vector2(-5*s,4),o+Vector2(23*s,13),head+Vector2(-13*s,-6),head+Vector2(s*(4+4*sin(h+1)), -11-6*b))
		var width := 7+3*lift+2*flare
		Ink.stroke(c,hook,Color("302588"),width+3,0,1,0,.32)
		Ink.stroke(c,hook,Color("2988ed"),width,.06,.97,0,.25)
		Ink.stroke(c,hook,Color("58f9ee"),width*.57,.18,.96,.9*s,.48)
		Ink.stroke(c,hook,Color("e6fff4"),width*.29,.26,.84,.6*s,.39)
		var drop := Transform2D(-s*.9,Vector2(.52,.92)*(.72+.27*cos(h)),0,head+Vector2(s*5,-2))
		c.draw_colored_polygon(drop*_leaf,Color("58f9ee"))
		Ink.glint(c,head+Vector2(-s*2,-8-5*lift),Vector2(3,6)*lift,.12,Color("e6fff4"))


static func _swallows(c: CanvasItem, o: Vector2, p: float, b: float, flare: float) -> void:
	# 两只燕子轮流落向徽记，分叉尾翎拖出向外卷的弧。
	for i: int in 2:
		var s := 1.0 if i else -1.0
		var h := p+PI*i
		var dive := pow(.5+.5*cos(h),2)
		var at := o+Vector2(s*(19-9*dive+5*flare),-4-9*(1-dive)+2*sin(2*h))
		var flap := .74+.38*sin(5*p+i)
		var tr := Transform2D(s*(.25-.68*dive),Vector2(-s,1.02),0,at)
		var wing := _wing.duplicate()
		# 翅根以上作单调压缩，避免翅尖越过内缘，形成自交轮廓。
		for k: int in wing.size():
			if wing[k].y < -4:
				wing[k].y = -4 + (wing[k].y+4)*flap
		c.draw_colored_polygon(tr*wing,Color("3a1a4d"))
		c.draw_colored_polygon(tr.scaled_local(Vector2(.79,.84))*wing,Color("ee5960"))
		Ink.stroke(c,tr*Ink.cubic(Vector2(-14,-8),Vector2(-7,-8),Vector2(-4,-2),Vector2(0,-2)),SUN,1.8)
		Ink.stroke(c,Ink.cubic(tr*Vector2(-4,-5),tr*Vector2(-1,0),at,tr*Vector2(4,-2)),HOT,2.7)
		for j: int in 2:
			var end := o+Vector2((24+7*j)*s,2+j*5+3*b)
			var tail := Ink.cubic(at,at+Vector2(9*s,1),end+Vector2(5*s,6),end)
			Ink.stroke(c,tail,Color("3a1a4d"),3.7,0,1,0,-.6)
			Ink.stroke(c,tail,SUN,1.7,.12,.89)
		Ink.glint(c,o+Vector2(s*6,6),Vector2(4,2)*(.5+dive),.2*s,HOT)


static func _wheat(c: CanvasItem, o: Vector2, p: float, b: float, flare: float) -> void:
	for i: int in 2:
		var s := 1.0 if i else -1.0
		var wind := 3*sin(p+i)+4*flare
		var stem := Ink.cubic(o+Vector2(-s*5,6),o+Vector2(12*s,9),o+Vector2(14*s,-4),o+Vector2((10+wind)*s,-13-3*b))
		Ink.stroke(c,stem,Color("64402b"),4)
		Ink.stroke(c,stem,Color("eeb24c"),1.9,.02,1)
		for j: int in 6:
			var ripen := pow(.5+.5*cos(2*p-.87*j-1.1*i),3)
			var angle := (-1.75+.24*j+(.9 if j%2 else -.22))*(-s)+.08*wind
			var tr := Transform2D(angle,Vector2(-s,.87)*(.91+.3*ripen+.27*flare),0,stem[11+4*j])
			c.draw_colored_polygon(tr*_leaf,Color("64402b"))
			c.draw_colored_polygon(tr.scaled_local(Vector2(.76,.84))*_leaf,Color("eeb24c") if j%2 else Color("95b447"))
			Ink.stroke(c,Ink.cubic(tr*Vector2.ZERO,tr*Vector2(2,-5),tr*Vector2(1,-7),tr*Vector2(8,-16)),HOT,1.25+ripen,.12,.75+.25*ripen)
		Ink.glint(c,stem[-1]+Vector2(3*s,-5),Vector2(3,5)*(.5+.5*sin(2*p+i)),.1,HOT)


static func _ember_breath(c: CanvasItem, t: float, ctx: Dictionary) -> void:
	# 根部系在种族徽记两侧；波沿弧长向火尖传播，不能用整体缩放代替呼吸。
	if t < 0: return
	var o: Vector2 = ctx.get("race",Vector2(0,32))
	var phase := TAU * fposmod(t,LIFE)/LIFE
	var breath := .58+.27*sin(phase-.6)+.15*sin(2*phase+.8)
	var first := smoothstep(0,.08,t)*(1-smoothstep(.12,.36,t))
	var settle := smoothstep(0,.12,t)
	for side: int in 2:
		var s := -1.0 if side == 0 else 1.0
		var height := 13+5*breath+first*6+(2 if side == 0 else -1)
		var path := PackedVector2Array()
		for j: int in 45:
			var v := j/44.0
			# 下段向外翻，上段真实回勾；两侧的回折点与运动相位不同。
			var x := s*(8+8*sin(v*PI*.85)-7*pow(v,3))
			x += sin(phase-4*v+side*.9)*2.1*v
			path.append(o+Vector2(x,7-height*v+3*sin(v*TAU+phase)*v*(1-v)))
		var width := (5.2+2*breath+2*first)*settle
		Ink.stroke(c,path,Color(FIRE,.09*settle),width+7,0,1,0,-.35)
		Ink.stroke(c,path,COAL,width+1,0,1,0,-.35)
		Ink.stroke(c,path,FIRE,width,.03,1,-s*.45,-.2)
		Ink.stroke(c,path,SUN,width*.53,.12,.94,-s*.9,.25)
		Ink.stroke(c,path,HOT,width*.19,.2,.68,-s*1.1,.2)
		# 飞离的舌与主焰错开，在末端留下真正透底的间距。
		var f := fposmod(t/LIFE+.19*side,1.0)
		var k := smoothstep(.2,.32,f)*(1-smoothstep(.48,.78,f))*settle
		var tongue := Ink.cubic(o+Vector2(s*8,-11-7*f),o+Vector2(s*15,-17-9*f),o+Vector2(s*4,-22-7*f),o+Vector2(s*7,-25-7*f))
		Ink.stroke(c,tongue,FIRE,3*k,0,1,0,.5)
		Ink.stroke(c,tongue,SUN,1.4*k,.18,.87,-s*.4)
