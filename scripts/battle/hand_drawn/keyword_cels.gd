extends RefCounted

## 第七款关键词原画。每个动作有独立施力点与轮廓，沿用既有 LIFE 和真实图标/卡牌锚点。
## 只负责画面；release 由 presenter 的战斗时钟推进，绘制绝不修改状态或发送触发。
const B = preload("res://scripts/battle/hand_drawn/keyword_cel_ink.gd")
const Ink = B.Ink
const Echo = preload("res://scripts/battle/hand_drawn/echo.gd")
const Trade = preload("res://scripts/battle/hand_drawn/trade.gd")
const RELEASE := .36 # 解除/离场的残笔战斗秒；清空整场时立即回收，不启动新演出
const PEAK := { # 仅供预览定位主形；不用于触发、命中或结算
	&"rush":.40, &"incantation":.49, &"last_wish":.40, &"neighbor":1.05, &"echo":.20,
	&"balance":.34, &"glory":.32, &"banish":.26, &"cover":.25, &"sleep":1.05,
	&"fatigue":1.27, &"quest":.28, &"trade":.55, &"dazzling":.45, &"shadow":.43,
}
const GOLD := [Color("57303d"),Color("de813f"),Color("ffd17b"),Color("fff5c7")]
const MINT := [Color("24364e"),Color("428f9f"),Color("83e5cd"),Color("f0ffd8")]
const VIOLET := [Color("24233e"),Color("645781"),Color("baa4dd"),Color("e7e6ff")]
const SCARLET := [Color("4d183d"),Color("c73858"),Color("ff895c"),Color("ffe1a1")]
const BLUE := [Color("23364e"),Color("3e829c"),Color("76d7e4"),Color("e0fff0")]

# 无辉光主形：各层轮廓独立，亮面不沿外形等距内缩。
static var _pressure := [
	Ink.shape([-13,28, 15,28,37,-4,15,-33, 20,-19,17,-17,15,-18, 32,1,10,21,-13,28]),
	Ink.shape([-11,26, 15,24,32,-4,16,-27, 26,-4,11,20,-11,26]),
	Ink.shape([0,22, 20,13,29,-2,19,-23, 32,-1,18,19,0,22]),
	PackedVector2Array([Vector2(20,-12),Vector2(26,-4),Vector2(22,5)]),
]
static var _ink_plume := [
	Ink.shape([-16,20, -28,-2,4,-31,-1,-61, 15,-55,3,-36,15,-28, 38,-35,34,-61,22,-73, 57,-54,35,-22,17,-15, 9,-9,-8,-3,-16,20]),
	Ink.shape([-13,15, -19,-4,13,-21,5,-53, 17,-38,11,-26,19,-22, 34,-24,39,-44,34,-55, 48,-36,28,-16,14,-12, 4,-6,-6,0,-13,15]),
	Ink.shape([-9,8, -5,-10,22,-13,10,-40, 28,-19,9,-8,-9,8]),
	Ink.shape([1,-7, 12,-19,19,-19,14,-28, 27,-20,16,-11,1,-7]),
]
static var _soul_sail := [
	Ink.shape([-17,29, -37,7,-27,-13,-33,-40, -14,-32,-13,-50,3,-65, -5,-40,18,-34,11,-15, 0,-26,8,-40,-3,-43, -13,-37,-17,-14,-11,-3, -6,7,-10,21,-17,29]),
	Ink.shape([-16,24, -29,6,-23,-16,-28,-32, -16,-25,-11,-47,-1,-56, -7,-34,10,-32,7,-21, -2,-32,-13,-24,-13,-7, -8,5,-11,16,-16,24]),
	Ink.shape([-17,13, -20,-3,-15,-14,-19,-23, -8,-23,-15,-2,-17,13]),
	Ink.shape([-19,-3, -20,-15,-15,-24,-10,-28, -17,-12,-15,-9,-19,-3]),
]
static var _dream_z := [
	Ink.shape([-10,-6, -8,-13,1,-9,10,-10, 14,-6,2,2,-3,7, 3,3,11,1,12,5, 7,10,-3,12,-12,10, -13,5,-2,-2,2,-5, -3,-4,-8,-1,-10,-6]),
	Ink.shape([-8,-6, -7,-10,2,-7,9,-8, 9,-5,-3,6,-6,8, 1,7,8,4,10,5, 4,11,-5,10,-10,8, -9,4,1,-4,4,-5, -1,-5,-5,-2,-8,-6]),
	Ink.shape([-6,-7, -1,-9,4,-5,7,-6, 1,-2,-4,3,-6,5, -5,0,-3,-1,-1,-4, -4,-4,-5,-6,-6,-7]),
	Ink.shape([-6,-7, -3,-8,0,-7,2,-7, -2,-5,-4,-5,-6,-7]),
]
static var _fatigue_drop := [
	Ink.shape([0,-12, -1,-5,9,2,5,8, -1,13,-8,7,-6,2, -4,-3,-1,-3,0,-12]),
	Ink.shape([0,-7, 0,-1,6,2,3,7, -2,10,-6,5,-4,1, -3,-2,-1,-2,0,-7]),
	Ink.shape([-2,-2, 0,1,-3,2,-2,7, -5,5,-5,1,-2,-2]),
	Ink.shape([-3,0, -2,1,-3,3,-3,4, -5,3,-4,1,-3,0]),
]

static var _hearth_flame := [
	Ink.shape([0,13, -13,7,-9,-3,-4,-9, -4,-1,1,-5,3,-23, 10,-18,5,-9,9,-3, 17,-10,13,11,0,13]),
	Ink.shape([0,11, -9,5,-6,-2,-3,-5, -2,3,3,-4,4,-17, 8,-10,4,-6,8,0, 12,-2,9,8,0,11]),
	Ink.shape([0,8, -5,5,-3,-1,2,-5, 3,0,5,4,0,8]),
	Ink.shape([0,6, -2,4,-1,2,2,0, 3,3,1,5,0,6]),
]
static var _smoke_lobe := [
	Ink.shape([-24,12, -39,-7,-17,-27,-2,-19, 9,-33,32,-14,20,0, 31,1,31,18,11,18, 1,17,0,3,13,0, 15,-9,1,-12,-5,-4, -8,3,-4,9,-24,12]),
	Ink.shape([-25,9, -31,-7,-17,-22,-2,-16, 9,-26,27,-13,18,-2, 18,-15,3,-16,-5,-7, -10,-2,-9,5,-25,9]),
	Ink.shape([-25,4, -25,-8,-13,-19,-4,-14, -16,-16,-23,-7,-25,4]),
]


static func draw(c: CanvasItem, key: StringName, seconds: float, ctx: Dictionary) -> void:
	var t := B.frame(seconds)
	var release := clampf(float(ctx.get("release", 0.0)),0,1)
	if ctx.get("releasing",false):
		t = float(ctx.get("source_time",0.0)) + release * .24
	if release >= 1: return
	match key:
		&"rush": _rush(c,t,ctx)
		&"incantation": _incantation(c,t)
		&"last_wish": _last_wish(c,t)
		&"neighbor": _neighbor(c,t,ctx,release)
		&"echo": _echo(c,t,ctx)
		&"balance": _balance(c,t,ctx)
		&"glory": _glory(c,t)
		&"banish": _banish(c,t,release)
		&"cover": _cover(c,t,ctx,release)
		&"sleep": _sleep(c,t,release)
		&"fatigue": _fatigue(c,t,ctx,release)
		&"quest": _quest(c,t)
		&"trade": _trade(c,t,ctx)
		&"dazzling": _dazzling(c,t,release)
		&"shadow": _shadow(c,t,release,ctx.get("departing",false))


static func _rush(c: CanvasItem, t: float, ctx: Dictionary) -> void:
	# 嘴边先压出白楔，声压沿号轴前冲。不是围住号角的同心圆管。
	var mouth: Vector2 = ctx.get("mouth",Vector2(19,-18))
	var axis: Vector2 = ctx.get("axis",Vector2(.6,-.8))
	for j: int in 2:
		var u := (t-.25-.18*j)/.73
		if u <= 0 or u >= 1: continue
		var front := smoothstep(0,.62,u)
		var open := smoothstep(0,.20,u)
		var collapse := 1-smoothstep(.42,1,u)
		var at := mouth+axis*(5+51*front)
		var pose := Transform2D(axis.angle(),Vector2(.65+.42*open, .36+.73*front)*collapse*(1-.23*j),0,at)
		B.cel(c,_pressure,GOLD,pose,u,Vector2(.4,1),2)
		B.shards(c,at+axis*16,axis.rotated(-.3),u-.42,GOLD,4,1.15-j*.25)
	var hit := smoothstep(.22,.25,t)*(1-smoothstep(.30,.36,t))
	Ink.glint(c,mouth,Vector2(16,4)*hit,axis.angle(),GOLD[3])


static func _incantation(c: CanvasItem, t: float) -> void:
	# 书脊抽出一张翻折的墨帛：长尖向上，右肩反卷，左腹深切。
	var u := (t-.23)/1.10
	if u <= 0 or u >= 1: return
	var launch := smoothstep(0,.38,u)
	var peel := smoothstep(.36,1,u)
	var pose := Transform2D(-.12+.18*launch,Vector2(.63+.25*launch, .35+.55*launch)*(1-.81*peel),0,Vector2(-4,-3-22*peel))
	B.cel(c,_ink_plume,MINT,pose,u,Vector2(.7,1),-19)
	for j: int in 3:
		var age := (u-j*.10)/(.76-j*.03)
		if age <= 0 or age >= 1: continue
		var at := Vector2(-27+23*j,-20-39*age-5*j)
		var size := sin(PI*age)*(1-.38*peel)
		var mark := PackedVector2Array([at+Vector2(-4,7)*size,at+Vector2(4,-3)*size,at+Vector2(-3,-8)*size,at+Vector2(8,-12)*size])
		B.ribbon(c,mark,MINT,4.8*size,age,.35*(1-peel),.64)
	B.shards(c,Vector2(15,-55),Vector2(.65,-1),u-.47,MINT,5,1.0)


static func _last_wish(c: CanvasItem, t: float) -> void:
	# 一片亡魂从下颌左侧猛拔向上，宽肩翻出缺口；骨壳退后，长残魂沿右上离开。
	var u := (t-.10)/1.25
	if u <= 0 or u >= 1: return
	var up := smoothstep(0,.42,u)
	var peel := smoothstep(.35,1,u)
	var at := Vector2(-4+25*peel,13-22*up-22*peel)
	var pose := Transform2D(.10+.46*peel,Vector2(.52+.26*up,.33+.57*up)*(1-.80*peel),0,at)
	B.cel(c,_soul_sail,MINT,pose,u,Vector2(.6,1),-17)
	var wake := Ink.cubic(Vector2(10,21),Vector2(42,-4),Vector2(27,-35),Vector2(54,-51))
	B.ribbon(c,wake,MINT,9*up*(1-peel),u,.22*(1-peel),.43)
	B.shards(c,at+Vector2(10,-41),Vector2(.8,-1),u-.47,MINT,6,1.2)


static func _neighbor(c: CanvasItem, t: float, ctx: Dictionary, r: float) -> void:
	var o: Vector2 = ctx.get("race",Vector2(44.5,-60.5))
	var enter := smoothstep(0,.20,t)*(1-r)
	# 两簇有实腹与尖舌的火从图标两侧接力，根部固定，中心和下方符文保持可读。
	for j: int in 2:
		var side := 1 if j == 0 else -1
		var phase := t*TAU/2.4+j*1.8
		var swell := .5-.5*cos(phase+.4*sin(phase))
		var at := o+Vector2(side*13,-5-8*r)
		var tr := Transform2D(side*(.12-.10*swell),Vector2(side*(.50+.14*swell),.62+.20*swell)*enter,0,at)
		B.cel(c,_hearth_flame,GOLD,tr,.10+.12*sin(phase),Vector2(0,1),-2)
		B.shards(c,o+Vector2(side*12,-17),Vector2(-side*.3,-1),fposmod(t+.73*j,1.2)/1.2-.58,GOLD,2,.5*(1-r))


static func _echo(c: CanvasItem, t: float, ctx: Dictionary) -> void:
	if t <= 0 or t >= .94: return
	var tex := ctx.get("action_texture") as Texture2D
	if tex == null: return
	var shape := Echo.outline(tex,ctx.get("action_size",Vector2(25,25)))
	if shape.is_empty(): return
	var o: Vector2 = ctx.get("action",Vector2(-42,-61))
	# 正在使用的行动剪影复奏两次。第二声反向压扁后弹出，不复制整张卡或统一光圈。
	for j: int in 2:
		var u := (t-.10*j)/(.76-.08*j)
		if u <= 0 or u >= 1: continue
		var open := smoothstep(0,.32,u)
		var drift: Vector2 = Vector2(-5-13*u,-9-17*u)*(1 if j == 0 else .74)
		var tr := Transform2D(-.12*open,Vector2(1+.83*open,1+.47*open),0,o+drift*open)
		var path := PackedVector2Array()
		for q: Vector2 in shape: path.append(tr*q)
		B.ribbon(c,path,BLUE,(8.4-3.1*j)*smoothstep(0,.07,u)*(1-smoothstep(.50,1,u)),u,.6*(1-smoothstep(.13,.30,u)),.29+j*.33)
		B.shards(c,o+drift,Vector2(-1,-1),u-.53,BLUE,2,.6)


static func _balance(c: CanvasItem, t: float, ctx: Dictionary) -> void:
	if t <= 0 or t >= 1.26: return
	var u := t/1.26
	var day: bool = ctx.get("front",true)
	var at := Vector2(22,-30)
	var expand := smoothstep(0,.32,u)
	var fall := smoothstep(.40,1,u)
	var p := GOLD if day else BLUE
	if day:
		# 日相是三片向外翻的锐角日珥，月相只保留一条空腹长钩。
		for j: int in 3:
			var a: float = [-2.45,-.72,1.0][j]
			var ray := Vector2.from_angle(a)
			var across := ray.orthogonal()
			var start := at+ray*(3+14*fall)
			var path := Ink.cubic(start,at+ray*27*expand+across*15,at+ray*41*expand-across*8,at+ray*(30+19*expand)+across*2)
			B.volume(c,path,p,(6-j*.8)*expand*(1-fall),u,.42+j*.7)
		var hot := smoothstep(0,.10,u)*(1-smoothstep(.16,.33,u))
		Ink.glint(c,at,Vector2(11,14)*hot,.27,p[3])
	else:
		var path := B.curl(at+Vector2(-2,-1),Vector2(18+10*expand,22+12*expand),-.37,1.35)
		B.volume(c,path,p,7.6*expand*(1-fall),u,-.65)
		var counter := Ink.cubic(at+Vector2(23,-24),at+Vector2(4,-36),at+Vector2(-11,-26),at+Vector2(3,-21))
		B.ribbon(c,counter,p,3.1*expand*(1-fall),u,.24,.62)
	B.shards(c,at+Vector2(19,-16),Vector2(1,-.8),u-.58,p,4)


static func _glory(c: CanvasItem, t: float) -> void:
	if t <= 0 or t >= 1.16: return
	var u := t/1.16
	for j: int in 2:
		var side := 1 if j == 0 else -1
		var age := clampf((u-.045*j)/(.94-.04*j),0,1)
		var grow := smoothstep(0,.30,age)
		var peel := smoothstep(.38,1,age)
		var path := Ink.cubic(Vector2(side*27,35),Vector2(side*66,-2),Vector2(side*29,-53),Vector2(side*3,-43))
		B.ribbon(c,path,SCARLET,(12-2*j)*grow*(1-peel),age,1-smoothstep(.13,.34,age),.63)
		# 桂叶沿上升的绯刃掀开，先有刃尖，后有冠腹，脸部保持空白。
		for k: int in 3:
			var v := clampf((age-.10-k*.05)/.65,0,1)
			var at := Vector2(side*(39-7*k),12-18*k)
			var leaf := Ink.cubic(at,at+Vector2(side*19,-5),at+Vector2(side*12,-21),at+Vector2(side*5,-18))
			B.ribbon(c,leaf,SCARLET,6*sin(PI*v),v,.18,.45)
		B.shards(c,Vector2(side*25,-43),Vector2(side,-1),age-.61,SCARLET,3)


static func _banish(c: CanvasItem, t: float, r: float) -> void:
	var enter := smoothstep(0,.38,t)
	var phase := t*TAU/2.4
	# 两条异面界缝斜切卡缘；不画整圈屏障，卡面始终能从中部读到。
	for j: int in 2:
		var side := 1 if j == 0 else -1
		var breathe := sin(phase+j*1.7)
		var x := side*(43+2*breathe)*(1-.80*r)
		var at := Vector2(x,8*r)
		var path := Ink.cubic(at+Vector2(-side*5,49*(1-r)),at+Vector2(side*22,21),at+Vector2(-side*9,-39),at+Vector2(side*6,-58*(1-r)))
		path.append_array(Ink.cubic(path[-1],at+Vector2(-side*11,-65),at+Vector2(-side*19,-46),at+Vector2(-side*8,-45),12).slice(1))
		var age := .19+.14*sin(phase+j*1.3)
		B.volume(c,path,BLUE,(3.2+.9*breathe)*enter*(1-r),age,.9*side)
		B.shards(c,at+Vector2(side*4,-31),Vector2(side*.5,-1),fposmod(t+.49*j,1.4)/1.4-.61,BLUE,2,.55*(1-r))
	if t < .48 and r == 0:
		var u := clampf(t/.48,0,1)
		var cut := Ink.cubic(Vector2(-39,44-93*u),Vector2(-17,61-97*u),Vector2(16,9-82*u),Vector2(42,24-95*u))
		B.ribbon(c,cut,BLUE,6*sin(PI*u),u,.4,.57)
	if r > 0:
		B.shards(c,Vector2(-25+50*r,-17),Vector2(1,-.25),r*.35,BLUE,4,.65)


static func _cover(c: CanvasItem, t: float, ctx: Dictionary, r: float) -> void:
	var region: Rect2 = ctx.get("region",Rect2(-11.5,40,23,23))
	var tr: Transform2D = ctx.get("pose",Transform2D.IDENTITY)
	var open := smoothstep(0,.23,t)
	var center := region.get_center()
	# 分区绘制且每个顶点约束在真实槽内；封整图和封单槽沿用同一个区域契约。
	var half := region.size*.5
	var p := [Color("25253b"),Color("424057"),Color("70637e"),Color("b5a6c1")]
	for bank: int in 2:
		var side := 1 if bank == 0 else -1
		var edge := PackedVector2Array()
		var inner := PackedVector2Array()
		for i: int in 25:
			var v := i/24.0
			var y := lerpf(-half.y,half.y,v)
			var wave := .12*sin(v*TAU+t*2.5)+.06*sin(v*13-t*1.7)
			var closed := open*(1-r)
			var x := side*half.x*(1-closed*(1+wave))
			x = clampf(x,-half.x,half.x)
			edge.append(center+Vector2(side*half.x,y))
			inner.append(center+Vector2(x,y))
		Ink.split_band(c,edge,inner,p[0],.5,0)
		Ink.split_band(c,edge,inner,p[1],.5,0,.36,.92)
		Ink.split_band(c,edge,inner,p[2],.5,0,.79,.94)
		# 光沿缝隙局部上行，不横扫或遮住其它符文。
		var light := PackedVector2Array()
		for i: int in inner.size():
			var q := inner[i]
			q.x = clampf(q.x+side*.7,-half.x+center.x,half.x+center.x)
			light.append(q)
		Ink.stroke(c,light,Color(p[3],.55*(1-r)),.7, .12,.41,0,.5)
	c.draw_set_transform_matrix(tr)


static func _sleep(c: CanvasItem, t: float, r: float) -> void:
	# 三声强弱错拍，先挤胖第一枚字，再让远处两枚浮起变薄；尾勾拆开，数值区留空。
	for j: int in 3:
		var u := fposmod(t-.53*j,2.55)/2.55
		var born := smoothstep(.53*j,.53*j+.14,t)
		var size := (1.08-.18*j)*sin(PI*u)*born*(1-r)
		if size < .01: continue
		var at := Vector2(43+10*u+6*j,-57-30*u-6*j-15*r)
		var tr := Transform2D(-.17+.25*u,Vector2(1+.14*sin(PI*u),.95)*size,0,at)
		B.cel(c,_dream_z,VIOLET,tr,.10+.73*u,Vector2(.5,1),1)
		var tail := tr*Ink.cubic(Vector2(9,6),Vector2(19,7),Vector2(13,18),Vector2(4,12))
		B.ribbon(c,tail,VIOLET,3.8*size,u,.10,.65)
	if r > 0: B.shards(c,Vector2(48,-71),Vector2(.9,-.5),r*.39,VIOLET,3,.8)


static func _fatigue(c: CanvasItem, t: float, ctx: Dictionary, r: float) -> void:
	var at: Vector2 = ctx.get("health",Vector2(44.5,28.5))
	# 枯息压在生命角标上沿，液桥变细后主滴才下坠；不把疲劳风暴当作该状态。
	for j: int in 2:
		var u := fposmod(t+.77*j,2.0)/2.0
		var enter := smoothstep(0,.18,t)*(1-r)
		var hood := Ink.cubic(at+Vector2(-12,1),at+Vector2(-18,-16-2*sin(t*3)),at+Vector2(15,-20),at+Vector2(12,-5))
		if j == 0:
			B.ribbon(c,hood,VIOLET,8.4*enter,.27+.10*sin(t*3),.08,.63)
		var gather := smoothstep(0,.43,u)
		var falling := smoothstep(.49,.95,u)
		var drop := at+Vector2(-6+9*j+2*falling,6+3*gather+24*falling*falling+13*r)
		var size := (1.7+gather)*enter*(1-smoothstep(.82,1,u))
		if size < .08: continue
		var pose := Transform2D(.14*falling,Vector2(.33+.12*gather,.35+.25*falling)*size,0,drop)
		B.cel(c,_fatigue_drop,BLUE,pose,.12+.38*u,Vector2(0,1),5)
		if u < .62:
			var bridge := Ink.cubic(at+Vector2(-6+9*j,5),at+Vector2(-7+9*j,9),drop+Vector2(0,-7),drop)
			B.ribbon(c,bridge,BLUE,(1-falling)*1.7*enter,u,0,.39)
	if r > 0: B.shards(c,at+Vector2(0,14+14*r),Vector2(.3,1),r*.32,BLUE,2,.45)


static func _quest(c: CanvasItem, t: float) -> void:
	if t <= 0 or t >= 1.18: return
	var u := t/1.18
	var hit := smoothstep(.03,.19,u)
	var lift := smoothstep(.26,.56,u)
	var at := Vector2(9,-21)
	var metal := [Color("22243f"),Color("596876"),Color("c8d6ce"),Color("fff1ba")]
	# 落玺的接触压扁在第六格，蜡裙第十格才达到最大展开；印柄沿斜轴提走。
	var stamp := at+Vector2(9*(1-hit)+18*lift,-49*(1-hit)-48*lift)
	var s := (1-smoothstep(.48,.60,u))
	if s > .01:
		var tr := Transform2D(-.16+.13*hit-.25*lift,Vector2.ONE*s,0,stamp)
		var base := PackedVector2Array([Vector2(-14,-4),Vector2(10,-8),Vector2(18,-1),Vector2(14,8),Vector2(-11,10),Vector2(-17,3)])
		c.draw_colored_polygon(tr.translated_local(Vector2(0,5))*base,metal[0])
		c.draw_colored_polygon(tr*base,metal[1])
		Ink.stroke(c,tr*PackedVector2Array([Vector2(-13,-3),Vector2(8,-7),Vector2(17,-1)]),metal[2],3*s)
		var handle := PackedVector2Array([Vector2(-4,0),Vector2(-6,-18),Vector2(-9,-24),Vector2(-6,-29),Vector2(4,-31),Vector2(8,-26),Vector2(6,-20),Vector2(3,-1)])
		c.draw_colored_polygon(tr*handle,metal[0])
		Ink.stroke(c,tr*PackedVector2Array([Vector2(-3,-2),Vector2(-4,-20),Vector2(2,-27)]),metal[2],4*s)
	if u < .15: return
	var age := (u-.15)/.85
	var spread := smoothstep(0,.26,age)
	var tear := smoothstep(.40,1,age)
	for j: int in 3:
		var a: float = [-2.7,-.31,1.25][j]
		var tr := Transform2D(a,at)
		var tongue := tr*Ink.cubic(Vector2(-3,0),Vector2(19*spread,-18*spread),Vector2(32*spread,10),Vector2(14,13))
		B.ribbon(c,tongue,SCARLET,14*spread*(1-tear),age, .4*(1-smoothstep(.05,.23,age)),.43)
	var mark := PackedVector2Array([at+Vector2(-8,0),at+Vector2(-2,6),at+Vector2(12,-9)])
	B.ribbon(c,mark,GOLD,4*spread*(1-tear),age,.25,.64)
	B.shards(c,at+Vector2(12,8),Vector2(1,.3),age-.54,SCARLET,5,.8)


static func _trade(c: CanvasItem, t: float, ctx: Dictionary) -> void:
	if t <= 0 or t >= 1.12: return
	var to: Vector2 = ctx.get("to",Vector2(210,0))
	if to.length() < 1: return
	var u := t/1.12
	var up := Trade._up(to)
	var path := Ink.cubic(Vector2.ZERO,to*.25+up*46,to*.79+up*50,to)
	var travel := smoothstep(.10,.76,u)
	var at := B.Surface.sample(path,travel)
	var tangent := (B.Surface.sample(path,minf(.999,travel+.015))-B.Surface.sample(path,maxf(.0,travel-.015))).normalized()
	# 厚金币翻面交付，窄尾在中途断为前后两截；收款处压出一条折角契痕。
	if u < .83:
		var begin := maxf(0,travel-.30)
		var segment := PackedVector2Array()
		for i: int in 25: segment.append(B.Surface.sample(path,lerpf(begin,travel,i/24.0)))
		B.ribbon(c,segment,GOLD,7*sin(PI*clampf(u/.83,0,1)),u, .24,.48)
		Trade._coin(c,at,.55*(1-smoothstep(.74,.83,u)),tangent.angle(),u*17,GOLD,1)
	if u > .71:
		var age := (u-.71)/.29
		var receipt := Ink.cubic(to+Vector2(-18,-3),to+Vector2(-8,16),to+Vector2(10,18),to+Vector2(22,-13))
		B.ribbon(c,receipt,GOLD,7*sin(PI*age),age,.45*(1-age),.58)
		B.shards(c,to+Vector2(9,-3),tangent,age*.44,GOLD,4,.6)


static func _dazzling(c: CanvasItem, t: float, r: float) -> void:
	var enter := smoothstep(0,.35,t)*(1-r)
	var phase := t*TAU/4.8
	# 三片不等长的曦棱从卡后翻到外缘，宽腹留在卡框之外，中心由原卡遮挡。
	var strokes := [
		[Vector2(-32,35),Vector2(-95,-15),Vector2(-76,-95),Vector2(-45,-77)],
		[Vector2(29,22),Vector2(94,-22),Vector2(72,-109),Vector2(44,-86)],
		[Vector2(-8,50),Vector2(49,109),Vector2(87,64),Vector2(48,47)],
	]
	for j: int in 3:
		var pulse := .93+.07*sin(phase+j*1.4)
		var points: Array = strokes[j]
		var path := Ink.cubic(points[0],points[1]*pulse,points[2]*pulse,points[3])
		for i: int in path.size(): path[i] *= enter
		B.ribbon(c,path,GOLD,(20-3*j)*enter,.22+.12*sin(phase+j),.15,.56)
		var tip: Vector2 = path[-1]
		var hook := Ink.cubic(tip,tip+Vector2(-11 if j == 0 else 13,-8),tip+Vector2(-17 if j == 0 else 19,9),tip+Vector2(-5 if j == 0 else 8,8))
		B.ribbon(c,hook,GOLD,4*enter,.26+.12*sin(phase),.04,.42)
	if r > 0: B.shards(c,Vector2(0,-52),Vector2(0,-1),r*.37,GOLD,4,.6)


static func _shadow(c: CanvasItem, t: float, r: float, departing: bool) -> void:
	var enter := smoothstep(0,.43,t)*(1-r)
	var phase := t*TAU/5.6
	# 带凹腹的烟壳翻肩，圆肩和破口承担体积，不用几条卷线表示烟雾。
	var p := [Color("25283b"),Color("424858"),Color("717481")]
	for j: int in 3:
		var side := 1 if j%2 == 0 else -1
		var roll := .5+.5*sin(phase+j*1.9)
		var at := Vector2(side*(24+4*roll),-35+23*j-24*r)
		if departing: at += Vector2(side*18*r,-13*r)
		var tr := Transform2D(side*(.10+.15*roll),Vector2(side*(.52+.14*roll),.64+.11*sin(phase+j))*enter,0,at)
		B.cel(c,_smoke_lobe,p,tr,.13+.14*roll,Vector2(.6,1),0)
		if r > 0: B.shards(c,at,Vector2(side,-.7),r*.37,p,2,.45)
