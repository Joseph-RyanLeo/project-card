extends RefCounted

## 第八款沿用关键词的结算时钟和图标锚点；只按给定秒数重建当帧画面，支持暂停、倒拖与解除。
const B = preload("res://scripts/battle/hand_drawn/keyword_brush.gd")
const Ink = B.Ink
const Impacts = preload("res://scripts/battle/hand_drawn/keyword_impacts.gd")
const Auras = preload("res://scripts/battle/hand_drawn/keyword_auras.gd")
const Signs = preload("res://scripts/battle/hand_drawn/keyword_signs.gd")
const Trade = preload("res://scripts/battle/hand_drawn/trade.gd")
const Quest = preload("res://scripts/battle/hand_drawn/quest.gd")
const PEAK := { # 调试器停帧秒数，与实际结算无关
	&"rush":.33, &"incantation":.45, &"last_wish":.40, &"neighbor":.75, &"echo":.28,
	&"balance":.40, &"glory":.37, &"banish":.34, &"cover":.30, &"sleep":1.08,
	&"fatigue":1.42, &"quest":.47, &"trade":.5, &"dazzling":.58, &"shadow":.64,
}
const AMBER := [Color("91253e"),Color("ff6b1a"),Color("ffdb42"),Color("ffffdf")]
const JADE := [Color("3d1361"),Color("5131d4"),Color("31dff9"),Color("f0ffff")]
const WAX := [Color("490e37"),Color("c31439"),Color("fe463b"),Color("ffb647")]


static func draw(c: CanvasItem, key: StringName, t: float, ctx: Dictionary) -> void:
	var release := 0.0
	if ctx.get("releasing",false):
		release = clampf(ctx.get("release",0.0),0,1)
		if release >= 1: return
		t = float(ctx.get("source_time",0.0)) + release*.24
	match key:
		&"rush", &"incantation", &"last_wish": Impacts.draw(c,key,t,ctx,release)
		&"glory", &"banish", &"dazzling", &"shadow", &"balance": Auras.draw(c,key,t,ctx,release)
		&"neighbor", &"echo", &"cover", &"sleep", &"fatigue": Signs.draw(c,key,t,ctx,release)
		&"quest": _seal(c,t/Quest.LIFE)
		&"trade": _payment(c,t/Trade.LIFE,ctx.get("to",Vector2.ZERO))


# 圆蜡从右上砸在人物肩下，金色对勾从凹槽中挑起，收尾先拆印面，再让桂叶依次飞走。
static func _seal(c: CanvasItem, u: float) -> void:
	if u <= 0 or u >= 1: return
	var press := smoothstep(.025,.205,u*u/.205)
	var burst := smoothstep(.18,.29,u)
	var lift := smoothstep(.54,.92,u)
	var at := Vector2(5+27*(1-press)+6*lift,13-65*(1-press)-18*lift)
	var size := smoothstep(0,.155,u)*(1.0-lift)
	var ring := 1.0-smoothstep(.26,.63,u)
	var shock := smoothstep(.17,.2,u)*ring
	var squash := shock*(1.0-burst)
	var pose := Transform2D(-.27*(1-press)-.1+lift*.65,Vector2(1+.27*squash,1-.4*squash)*size,0,at)
	if size > .01:
		B.glow(c,at,Vector2(56,49)*size,Color("dd154cc4"))
		for side: int in [-1,1]:
			var root := pose*Vector2(side*9,5)
			var tip := pose*Vector2(side*(19-6*burst),26+5*side+10*burst)
			B.stroke(c,B.curve(root,root+Vector2(side*9,13)*size,tip-Vector2(4,13)*size,tip),6.1*size,WAX,1,.65)
		for j: int in 5:
			var radius: float = [20.0,18.8,16.1,14.8,13.2][j]
			var disk := PackedVector2Array()
			for i: int in 54:
				var a := TAU*i/54.
				var wave := 1.0+(.051*sin(a*9)+.032*cos(a*5))*float(j<2)
				disk.append(pose*(Vector2.from_angle(a)*radius*wave+Vector2(0,1.5 if j==0 else 0.)))
			c.draw_colored_polygon(disk,[WAX[0],WAX[2],AMBER[2],WAX[0],Color("ad1239")][j])
		B.stroke(c,pose*Ink.arc(Vector2.ZERO,Vector2(17,17),2.4,5.55),2.6*size,AMBER)
		B.glow(c,at,Vector2(39,33)*size,Color(1,.79,.23,.92*shock))
		var up := smoothstep(.25,.39,u)
		var knee := pose*Vector2(-2,8)
		var tip := pose*Vector2(21,-17)
		if burst > .02:
			var a := pose*Vector2(-12,-2)
			var b := a.lerp(knee,burst)
			Ink.stroke(c,PackedVector2Array([a,b, b.lerp(tip,up)]),WAX[0],10*size)
			c.draw_polyline(PackedVector2Array([a,b,b.lerp(tip,up)]),AMBER[2],5.8*size,true)
			B.stroke(c,B.curve(knee,knee+Vector2(4,-7)*size,knee.lerp(tip,.55),tip),3.1*up*size,AMBER)
			B.flare(c,b.lerp(tip,up),Vector2(14,9)*size,AMBER[3],-.26)
	if u < .18: return
	for side: int in [-1,1]:
		var arm := B.curve(at+Vector2(0,19),at+Vector2(28*side,17),
				at+Vector2(41*side,-15),at+Vector2(side*17,-34))
		var grow := smoothstep(.18,.42,u+.022*side)
		var opening := smoothstep(.44,.77,u)
		if grow > opening:
			B.stroke(c,arm.slice(int(20*opening),2+int(19*grow)),1.9,AMBER)
		for j: int in 5:
			var age := u-.026*j-.019*side
			var unfold := smoothstep(.17,.27,age)
			var fly := smoothstep(.48,.87,age)
			var strength := unfold*(1-fly)
			if strength <= .01: continue
			var root := arm[4+3*j]+Vector2(side*(12+5*j),-39+3*j)*fly
			var dir := Vector2(side*(15-1.9*j),-2-3*j).rotated(fly*side*2)*unfold
			B.stroke(c,B.curve(root,root+dir*.44,root+dir*.72+Vector2(0,4),root+dir),3.1*strength,AMBER,1,.45)
			if j%2 == 0: B.flare(c,root+dir,Vector2(4,6)*strength,AMBER[3],-.23)
		if shock > 0:
			B.stroke(c,Ink.arc(at,Vector2(49,21)*(1.34-ring),.3+side*1.7,3.2+side*1.7,-.31),2.4*shock,AMBER)
	Trade._shower(c,at,(u-.18)/.72,AMBER,-.7,59)


# 收款卡位于任意方向；先画两股反向缠绕的尾迹，再让正面朝向镜头的金币越过弧顶。
static func _payment(c: CanvasItem, u: float, to: Vector2) -> void:
	if u <= 0 or u >= 1 or to.length() < 1: return
	var path := Trade._path(to,minf(54,to.length()*.32))
	var up := Trade._up(to)
	var along := to.normalized()
	var travel := smoothstep(.10,.79,u)
	var arrive := smoothstep(.72,.78,u)
	var fade := smoothstep(.79,.94,u)
	var center := Trade._sample(path,travel)
	var size := smoothstep(.01,.17,u)*(1-fade)
	B.glow(c,center,Vector2(60,41)*size,Color("ff9627cd"),along.angle())
	for side: int in [-1,1]:
		var tail := PackedVector2Array()
		for i: int in 26:
			var v := i/25.0
			var k := lerpf(smoothstep(.27+.027*side,.92,u),travel,v)
			var lift := sin(PI*v)*sin(6*v-7*u+side*.27)*side*13
			tail.append(Trade._sample(path,k)+up*lift)
		var hot := smoothstep(.12,.36,u)*(1-smoothstep(.71,.92,u))
		if hot < .01: continue
		B.stroke(c,tail,hot*(5.5 if side == 1 else 3.8),AMBER if side == 1 else JADE,1,.72)
		for i: int in 4:
			var p := tail[3+5*i]+up*side*(8+8*cos(u*13+i*2.4))
			B.flare(c,p,Vector2(6,3)*hot,AMBER[3] if side==1 else JADE[2],along.angle()+.17)
	if size > .035:
		var turn := (travel-.5)*TAU+.07
		Trade._coin(c,center,size*(.83+.25*sin(PI*travel)),.34*sin(u*9),turn,Trade.MINT,0)
		B.flare(c,center+Vector2(10,-13)*size,Vector2(14,8)*size,AMBER[3],-.24)
	Trade._shower(c,Vector2.ZERO,u/.48,AMBER,along.angle(),30)
	if arrive > .01:
		var finish := clampf((u-.72)/.28,0,1)
		B.glow(c,to,Vector2(42,39)*(1-finish),Color("ffca45"))
		B.flare(c,to,Vector2(36,22)*(1-finish)*arrive,AMBER[3],-.44)
		for j: int in 2:
			var a := finish*3+j*PI
			B.stroke(c,Ink.arc(to,Vector2(42,32)*sqrt(finish),a,a+2.64,-.48),3*(1-finish),AMBER)
		Trade._shower(c,to,finish,AMBER,along.angle()+.37,51)
