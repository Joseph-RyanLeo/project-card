extends RefCounted

## 第九款：实体遗物的切面像素原画。所有姿态只由秒数求出，暂停和倒拖不会留下状态。
## 坐标先经遗物自身的铰链变换再整数吸附；不使用抗锯齿曲线，以两级暗边表现金属厚度。
const INK := Color("111524")
const IRON := Color("283449")
const STEEL := Color("697e92")
const SILVER := Color("b4d1da")
const WHITE := Color("f4f6d7")
const BRONZE := Color("58402f")
const GOLD := Color("b18a44")
const LIGHT := Color("edcf84")
const RED := Color("9a2944")
const RUBY := Color("e15256")
const JADE := Color("338e91")
const AQUA := Color("92e6cc")
const PURPLE := Color("7661a9")
const PALE := Color("d2b7ef")
const LIFE := {&"rush":1.32, &"incantation":1.46, &"last_wish":1.48, &"echo":.94, &"balance":1.26, &"glory":1.16, &"quest":1.18, &"trade":1.12}
static var _light: Texture2D


static func draw(c: CanvasItem, key: StringName, t: float, ctx: Dictionary) -> void:
	if t <= 0 or t >= float(LIFE.get(key,1.0)): return
	match key:
		&"rush": _rush(c,t,ctx)
		&"incantation": _book(c,t)
		&"last_wish": _soul(c,t,ctx)
		&"echo": _echo(c,t)
		&"balance": _scale(c,t,ctx)
		&"glory": _crown(c,t)
		&"quest": _quest(c,t)
		&"trade": _trade(c,t,ctx)


static func _p(c: CanvasItem, xy: Array, color: Color, tr := Transform2D.IDENTITY) -> void:
	if color.a < .005: return
	var points := PackedVector2Array()
	for i: int in range(0,xy.size(),2):
		var point := (tr*Vector2(float(xy[i]),float(xy[i+1]))).round()
		if points.is_empty() or point != points[-1]: points.append(point)
	if points.size()>1 and points[0] == points[-1]: points.remove_at(points.size()-1)
	# 起收帧的细切面可能被整数吸附压成线，直接略去零面积面。
	if points.size()<3 or Geometry2D.triangulate_polygon(points).is_empty(): return
	c.draw_colored_polygon(points,color)


static func _l(c: CanvasItem, xy: Array, color: Color, width: float = 1.0, tr := Transform2D.IDENTITY) -> void:
	if color.a < .005: return
	var points := PackedVector2Array()
	for i: int in range(0,xy.size(),2):
		points.append((tr*Vector2(float(xy[i]),float(xy[i+1]))).round())
	c.draw_polyline(points,color,width,false)


static func _a(color: Color, opacity: float) -> Color:
	return Color(color,clampf(opacity,0,1))


static func _tr(at: Vector2, angle := 0.0, size := Vector2.ONE) -> Transform2D:
	return Transform2D(angle,size,0,at)


static func _w(t: float, start: float, full: float, fall: float, end: float) -> float:
	return smoothstep(start,full,t)*(1.0-smoothstep(fall,end,t))


# 宝石以黑镶口、暗底、亮侧三种切面构成，尖光只占顶端两像素。
static func _gem(c: CanvasItem, at: Vector2, size: Vector2, tone: Color, light: Color, tr := Transform2D.IDENTITY, a := 1.0) -> void:
	var m := tr*_tr(at,0,size)
	_p(c,[-1,-4,3,-1,2,4,-2,5,-4,1,-3,-2],_a(INK,a),m)
	_p(c,[0,-3,2,-1,1,3,-2,3,-3,0],_a(tone,a),m)
	_p(c,[0,-3,2,-1,-1,1,-3,0],_a(light,a),m)
	_p(c,[0,-3,1,-2,0,-1,-1,-2],_a(WHITE,a),m)


static func _spark(c: CanvasItem, at: Vector2, tone: Color, force: float, size := 1.0) -> void:
	if force <= .01: return
	var m := _tr(at,0,Vector2.ONE*size)
	_p(c,[-1,-6,1,-6,1,-1,5,-1,5,1,1,1,1,5,-1,5,-1,1,-5,1,-5,-1,-1,-1],_a(tone,force),m)
	_p(c,[-1,-1,2,-1,2,2,-1,2],_a(WHITE,force),m)


# 只缓存光照纹理，不缓存演出状态。64 像素的抖色衰减避免硬分层光圈，仍以像素块采样。
static func _halo(c: CanvasItem, at: Vector2, radius: Vector2, tone: Color, strength: float, angle := 0.0) -> void:
	if strength < .015: return
	if _light == null:
		var pixels := Image.create(64,64,false,Image.FORMAT_RGBA8)
		var bayer := [0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5]
		for y: int in 64:
			for x: int in 64:
				var p := (Vector2(x,y)+Vector2(.5,.5)-Vector2(32,32))/32.0
				var fall := pow(maxf(0,1-p.length()),2)*.46
				var dither := (float(bayer[(y%4)*4+x%4])/16.0-.5)/64.0
				var alpha := clampf(round((fall+dither)*64)/64,0,1) if fall>.002 else 0.0
				pixels.set_pixel(x,y,Color(1,1,1,alpha))
		_light = ImageTexture.create_from_image(pixels)
	var m := _tr(at,angle,radius)
	var points := PackedVector2Array([m*Vector2(-1,-1),m*Vector2(1,-1),m*Vector2(1,1),m*Vector2(-1,1)])
	c.draw_polygon(points,PackedColorArray([_a(tone,strength)]),PackedVector2Array([Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)]),_light)


# 亮峰是短促、不等长的碎楔，发射后留出空心；主物件能在光中维持完整暗剪影。
static func _burst(c: CanvasItem, at: Vector2, age: float, tone: Color, reach := 32.0, angle := 0.0) -> void:
	if age <= 0 or age >= .37: return
	_halo(c,at,Vector2(reach*.9,reach*.7),tone,_w(age,0,.035,.09,.28)*.8,angle)
	for j: int in 7:
		var u := (age-.009*(j%3))/.34
		if u <= 0 or u >= 1: continue
		var f := sin(PI*u)*(1-u)
		var r := reach*(.12+.88*sqrt(u))
		var length := (5+4*(j%3))*f
		var m := _tr(at,angle+j*TAU/7.0+.13*sin(j*4.1))
		_p(c,[r-length,-1,r+length,0,r-length,2,r-length-3,0],_a(tone,.88*f),m)
		if j%2==0: _p(c,[r-2,-1,r+3,0,r-2,1],_a(WHITE,f),m)


# 破碎像素按固定种子散出，尺寸不随整幅原画无限缩小，末帧逐个消失。
static func _chips(c: CanvasItem, at: Vector2, t: float, tone: Color, count := 16, velocity := Vector2(0,-36)) -> void:
	if t <= 0 or t >= .67: return
	for i: int in count:
		var age := t-float(i%4)*.023
		if age <= 0: continue
		var fade := 1.0-smoothstep(.29+float(i%3)*.07,.65,age)
		var speed := Vector2(sin(i*9.71)*49,cos(i*4.73)*28)+velocity
		var pos := (at+speed*age+Vector2(0,51*age*age)).round()
		var n := 1.0+float(i%3 == 0)
		c.draw_rect(Rect2(pos,Vector2(n*2,n)),_a(INK,fade))
		c.draw_rect(Rect2(pos,Vector2(n,n)),_a(tone,fade))


# 长骑枪先后撤蓄力，随后贯出。旗帛挂在枪颈，旗尾晚两拍才被风撕直。
static func _rush(c: CanvasItem, t: float, ctx: Dictionary) -> void:
	var launch := smoothstep(.075,.30,t)
	var exit := smoothstep(.57,1.24,t)
	var a := _w(t,.015,.13,.65,1.30)
	var action: Vector2 = ctx.get("action",Vector2(-42,-61))
	var at := Vector2(-14,-48)+Vector2(-31,32)*(1-launch)+Vector2(57,-33)*exit
	at.y += (action.y+61)*.25
	var m := _tr(at,-.55+.10*(1-launch),Vector2(.74+.26*launch,1))
	var wind := sin(t*31)*2*(1-exit)
	var hit := _w(t,.19,.275,.34,.57)
	_halo(c,m*Vector2(57,-1),Vector2(64,30),Color("e2a147"),a*(.18+.70*hit),-.55)
	_halo(c,m*Vector2(-26,-13),Vector2(42,25),RED,a*.42,-.55)
	# 枪尖压缩空气后，金色激波从前端两侧剥开；上下段错拍，避开完整圆环。
	for side: int in [-1,1]:
		var age := (t-.21-.018*side)/.39
		if age <= 0 or age >= 1: continue
		var f := sin(PI*age)*(1-smoothstep(.56,1,age))
		var pressure := m*_tr(Vector2(116+29*age,0),0,Vector2(.62+.60*age,side*(.52+.76*age)))
		_p(c,[-29,-7,-16,-17,-9,-32,-10,-46,2,-34,5,-19,-2,-7,-12,4],_a(Color("c18b32"),f*.34),pressure)
		_p(c,[-24,-5,-13,-15,-7,-30,-8,-42,-1,-32,1,-19,-6,-8,-15,1],_a(LIGHT,f*.49),pressure)
		_p(c,[-19,-7,-10,-17,-6,-31,-5,-23,-10,-11],_a(WHITE,f*.60),pressure)
	var flag := m*_tr(Vector2(-22,-6),sin(t*24)*.045*launch)*_tr(Vector2(22,6))
	# 旗帛的背面厚边和两根断裂旗尾。
	_p(c,[-22,-6,-36,-34,-67,-29,-95,-42,-88,-25,-110,-26,-87,-9,-62,-14,-40,1],_a(INK,a),flag)
	_p(c,[-24,-7,-37,-30,-65,-25,-90,-35,-81,-21,-100,-22,-84,-12,-61,-18,-40,-3],_a(RED,a),flag)
	_p(c,[-34,-27,-62,-23,-75,-26,-62,-16,-42,-5,-32,-7],_a(RUBY,a),flag)
	_p(c,[-41,-22,-61,-21,-64,-17,-44,-7,-42,-10,-55,-18],_a(LIGHT,a),flag)
	_p(c,[-68,-25,-89,-34,-80,-24,-84,-20,-72,-20],_a(Color("5d253b"),a),flag)
	# 枪杆与整片枪刃的切面分开，刃口宽阔而非均匀光带。
	_p(c,[-83,-5,-22,-5,-18,-11,10,-13,21,-20,79,-6,99,0,78,6,20,13,8,11,-18,9,-22,5,-83,5,-89,0],_a(INK,a),m)
	_p(c,[-82,-2,-23,-2,-23,2,-82,2],_a(BRONZE,a),m)
	_p(c,[-82,-3,-22,-3,-22,-1,-82,-1],_a(GOLD,a),m)
	for i: int in 6:
		var x := -77+i*8
		_p(c,[x,-3,x+3,-3,x+5,3,x+2,3],_a(LIGHT if i%2==0 else IRON,a),m)
	_p(c,[-21,-8,-10,-9,-4,-17,4,-17,12,-10,23,-17,20,-7,28,-1,20,5,21,15,10,8,4,15,-4,15,-10,7,-21,7],_a(BRONZE,a),m)
	_p(c,[-19,-6,-9,-7,-2,-14,3,-14,8,-6,19,-12,15,-4,22,-1,15,3,17,10,8,5,2,12,-2,12,-8,4,-19,5],_a(LIGHT,a),m)
	_p(c,[12,-7,24,-15,78,-4,92,0,23,0],_a(STEEL,a),m)
	_p(c,[23,0,92,0,77,4,24,10,12,7],_a(IRON,a),m)
	_p(c,[22,2,65,2,41,5,25,8,15,6],_a(Color("434457"),a),m)
	_p(c,[42,4,78,1,73,3,35,8,24,8],_a(Color("547073"),a*.72),m)
	_p(c,[26,-11,78,-4,92,0,27,-2,17,-5],_a(SILVER,a),m)
	_p(c,[28,-10,76,-4,52,-5,25,-7],_a(WHITE,a),m)
	_p(c,[24,2,76,2,37,6,23,8],_a(GOLD,a),m)
	var sweep := clampf((t-.18)/.30,0,1)
	var shine := _w(t,.18,.27,.34,.49)
	var sx := 28+45*sweep
	_p(c,[sx-6,-8+(sx-28)*.11,sx-2,-7+(sx-28)*.11,sx+8,-1,sx+3,-1],_a(WHITE,shine*.84),m)
	_gem(c,Vector2(-1,-1),Vector2(2.2,1.9),RED,RUBY,m,a)
	_l(c,[-17,3,-10,2,-6,9,1,12,5,7],_a(BRONZE,a),1,m)
	_l(c,[9,-7,11,-3,18,-1,13,2],_a(WHITE,a*.8),1,m)
	for x: int in [-13,13]:
		_p(c,[x-1,-2,x+1,-2,x+1,0,x-1,0],_a(WHITE,a),m)
	_l(c,[-18,-6,-18,5],_a(WHITE,a),1,m)
	# 压力碎片沿速度方向拉成短楔，不围绕主体形成光环。
	for i: int in 7:
		var age := t-.15-i*.018
		if age <= 0 or age > .4: continue
		var f := sin(PI*age/.4)
		var p := at+Vector2(-55-i*7,12+i*9+wind)-Vector2(95,-54)*age
		_p(c,[-18,2,7,-2,0,2,-20,4],_a(LIGHT,f*.75),_tr(p,-.4))
	_spark(c,m*Vector2(85,-1),LIGHT,_w(t,.20,.28,.34,.46),1.25)
	_chips(c,m*Vector2(78,0),t-.27,LIGHT,18,Vector2(72,-42))
	_burst(c,m*Vector2(93,0),t-.23,LIGHT,31,-.55)
	# 被刺风剥下的暗红烬片先留在旗尾，随后被动量甩向后方。
	for j: int in 13:
		var age := t-.20-.018*(j%5)
		if age<=0 or age>=.68: continue
		var fade := _w(age,0,.05,.29,.67)
		var p := m*Vector2(-54-j*3,-20+sin(j*5.1)*17)+Vector2(-69-5*j,22+cos(j*3.7)*29)*age
		var ember := _tr(p,-.55+age*(j%3-1)*2.2,Vector2.ONE*(.65+.22*(j%3)))
		_p(c,[-4,-2,3,-3,6,0,-1,3],_a(Color("522738"),fade),ember)
		_p(c,[-2,-2,2,-2,3,0,-1,1],_a(RUBY,fade*.75),ember)


# 灵魂的羽翼有骨架、覆羽、长飞羽三层。头部为离开肉身的葬仪面甲，尾部裂成魂屑。
static func _soul(c: CanvasItem, t: float, ctx: Dictionary) -> void:
	var lift := smoothstep(.025,.37,t)
	var depart := smoothstep(.55,1.43,t)
	var a := _w(t,.01,.19,.73,1.48)
	var health: Vector2 = ctx.get("health",Vector2(44.5,28.5))
	var at := Vector2(-3,health.y-19)-Vector2(0,66*lift+75*depart)
	var m := _tr(at,-.07+depart*.19,Vector2.ONE*(.72+.28*lift))
	var awaken := _w(t,.08,.31,.47,.84)
	_halo(c,m*Vector2(0,-19),Vector2(100,65),Color("48d5aa"),a*(.24+.55*awaken))
	_halo(c,m*Vector2(0,10),Vector2(36,61),JADE,a*.57)
	# 羽翼身后六束魂光向胸前收拢，末端先熄灭，翼间仍留深色间隙。
	for j: int in 10:
		var u := (t-.055-.022*(j%5))/.43
		if u<=0 or u>=1: continue
		var side := 1 if j%2 else -1
		var start := m*Vector2(side*(57+8*(j%4)),-61+17*(j%4))
		var end := m*Vector2(side*5,-9)
		var p := start.lerp(end,smoothstep(0,1,u))
		var d := (end-start).normalized()
		var f := sin(PI*u)
		_halo(c,p,Vector2(15,9),AQUA,f*.45,d.angle())
		_p(c,[-15,0,0,-2,6,0,0,2],_a(AQUA,f*.63),_tr(p,d.angle()))
		_p(c,[-3,0,2,-1,4,0,1,1],_a(WHITE,f*.68),_tr(p,d.angle()))
	for side: int in [-1,1]:
		var spread := smoothstep(.07,.32,t-.025*side)
		var w := m*_tr(Vector2(side*10,-15),side*(.45*(1-spread)-.14*depart),Vector2(side*(.48+.52*spread),1))
		_p(c,[0,7,3,-13,18,-27,37,-36,67,-43,86,-54,82,-34,70,-18,66,-5,55,7,39,14,18,19],_a(INK,a),w)
		_p(c,[3,2,7,-12,23,-25,44,-32,79,-47,74,-32,61,-17,56,-3,42,9,22,14],_a(Color("264856"),a),w)
		# 飞羽长度各异，亮边朝上，底侧的深切面让羽毛有真实厚度。
		for j: int in range(5,-1,-1):
			var x := 16+j*10
			var y := -15-j*4
			var end_x := x+8+j*2+sin(t*11-j*.66)*1.4
			var end_y := 22-j*10+sin(t*13-j*.58)*2.2*(1-depart)
			_p(c,[x-7,y,x+3,y-7,end_x+4,end_y-6,end_x,end_y+2,x-4,y+16],_a(INK,a),w)
			_p(c,[x-5,y,x+2,y-5,end_x+1,end_y-6,end_x-2,end_y-1,x-2,y+11],_a(JADE if j%2 else Color("47787c"),a),w)
			_p(c,[x-4,y,x+1,y-5,end_x-1,end_y-7,x,y+5],_a(AQUA,a*.88),w)
			_l(c,[x,y+1,end_x-2,end_y-7],_a(SILVER,a*.65),1,w)
		_p(c,[2,-6,15,-24,31,-31,53,-35,72,-45,58,-27,39,-19,23,-14,12,1],_a(STEEL,a),w)
		_p(c,[8,-8,18,-22,33,-28,49,-30,36,-23,21,-17],_a(SILVER,a),w)
		_gem(c,Vector2(19,-17),Vector2(1.4,1.3),JADE,AQUA,w,a)
	# 尾裙露出有层次的暗面与破口，绝不画成单根卷烟。
	_p(c,[-15,-10,-20,10,-12,31,-18,48,-5,39,2,57,10,35,20,44,15,19,22,0,13,-16],_a(INK,a),m)
	_p(c,[-11,-8,-15,8,-7,28,-9,39,-2,31,3,46,7,28,14,35,10,16,16,0,10,-12],_a(Color("246c78"),a),m)
	_p(c,[-9,-8,-11,10,-2,26,2,39,3,19,9,8,8,-12],_a(AQUA,a*.93),m)
	_p(c,[-8,2,-4,17,0,22,-1,3,5,-7,-2,-9],_a(WHITE,a*.8),m)
	_p(c,[-14,-28,-10,-43,-5,-47,0,-55,5,-47,12,-44,16,-28,10,-17,0,-11,-11,-17],_a(INK,a),m)
	_p(c,[-10,-29,-7,-41,0,-46,8,-41,12,-29,7,-21,0,-16,-7,-21],_a(BRONZE,a),m)
	_p(c,[-7,-40,0,-44,7,-40,9,-29,4,-23,0,-19,-4,-24,-9,-29],_a(GOLD,a),m)
	_p(c,[2,-42,7,-39,9,-29,4,-23,0,-19,2,-29],_a(Color("73634b"),a),m)
	_l(c,[9,-32,7,-27,3,-23],_a(AQUA,a*awaken*.85),1,m)
	_p(c,[-6,-39,0,-42,0,-23,-4,-26,-7,-30],_a(LIGHT,a),m)
	_l(c,[-5,-38,-3,-36,-3,-33],_a(BRONZE,a),1,m)
	_l(c,[3,-39,5,-37,6,-35],_a(LIGHT,a),1,m)
	_p(c,[-1,-28,1,-28,3,-24,0,-21,-2,-24],_a(IRON,a),m)
	_p(c,[-8,-33,-2,-31,-2,-27,-7,-29],_a(INK,a),m)
	_p(c,[2,-31,9,-34,7,-29,3,-27],_a(INK,a),m)
	_p(c,[-7,-32,-3,-31,-3,-30,-7,-31],_a(AQUA,a),m)
	_p(c,[3,-30,7,-32,6,-30,3,-29],_a(AQUA,a),m)
	_gem(c,Vector2(0,-9),Vector2(2.8,2.5),JADE,AQUA,m,a)
	_l(c,[-14,-17,-8,-12,-6,-4,0,0,6,-4,10,-14,14,-18],_a(LIGHT,a*.8),1,m)
	_l(c,[-6,8,-4,13,-3,18],_a(WHITE,a*.7),1,m)
	_chips(c,at+Vector2(0,20),t-.28,AQUA,23,Vector2(0,-45))
	_spark(c,m*Vector2(-1,-9),AQUA,_w(t,.22,.35,.43,.62),.9)
	_halo(c,m*Vector2(0,-9),Vector2(17,24),AQUA,awaken*.65)
	# 小羽光带有单侧羽轴，脱落时比实体飞羽慢半拍，顺着离场方向轻轻翻转。
	for j: int in 16:
		var age := t-.23-.027*(j%6)
		if age<=0 or age>=.88: continue
		var side := 1 if j%2 else -1
		var f := _w(age,0,.11,.32,.87)*a
		var p := m*Vector2(side*(37+6*(j%6)),-11-7*(j%4))+Vector2(side*(14+4*(j%3)),-35-5*(j%4))*age
		var feather := _tr(p,side*(.43+age*.86),Vector2.ONE*(.43+.10*(j%3)))
		_p(c,[-1,8,-3,2,-2,-4,1,-10,3,-3,3,2],_a(JADE,f*.78),feather)
		_p(c,[-1,6,-1,-2,1,-8,1,1],_a(AQUA,f),feather)
		if j%4==0: _spark(c,p+Vector2(3,-3),AQUA,f*.66,.38)
	_burst(c,m*Vector2(0,-9),t-.29,AQUA,33,.22)


# 封皮有真正的书口厚度；书页以书脊为铰链展开，晶核随后从纸面拔出。
static func _book(c: CanvasItem, t: float) -> void:
	var open := smoothstep(.035,.34,t)
	var leave := smoothstep(.72,1.4,t)
	var a := _w(t,.01,.14,.82,1.45)
	var m := _tr(Vector2(0,-35-18*open-28*leave),-.10+.10*leave,Vector2(.55+.45*open,1))
	var crystal := m*_tr(Vector2(0,-39-10*open),.12*sin(t*5),Vector2(1,1))
	var spell := _w(t,.18,.37,.49,.76)
	_halo(c,m*Vector2(0,-7),Vector2(65,36),PURPLE,a*.56,-.1)
	_halo(c,crystal*Vector2(0,0),Vector2(33,47),Color("9f8ae4"),a*(.26+.64*spell))
	_burst(c,crystal*Vector2(0,4),t-.31,PALE,37,-.17)
	_p(c,[-48,-12,-9,-25,0,-18,9,-25,48,-12,45,22,8,32,0,26,-8,32,-45,22],_a(INK,a),m)
	_p(c,[-46,-9,-9,-21,0,-15,9,-21,45,-9,42,20,8,28,0,22,-8,28,-42,20],_a(PURPLE,a),m)
	_p(c,[-43,-5,-8,-16,0,-10,8,-16,42,-5,40,17,8,25,0,19,-8,25,-40,17],_a(BRONZE,a),m)
	_p(c,[-40,-9,-8,-21,0,-14,8,-21,40,-9,38,14,8,23,0,17,-8,23,-38,14],_a(LIGHT,a),m)
	_p(c,[-37,-10,-8,-19,-2,-14,-2,15,-8,20,-36,11],_a(Color("e5d7ad"),a),m)
	_p(c,[2,-14,8,-19,37,-10,36,11,8,20,2,15],_a(WHITE,a),m)
	_p(c,[-7,-18,-2,-14,-2,15,-7,19,-10,16,-10,-15],_a(Color("b39e7a"),a),m)
	_l(c,[-38,15,-9,24,-3,19,0,21,4,18,9,24,39,16],_a(INK,a),1,m)
	for side: int in [-1,1]:
		for j: int in 5:
			var y := -8+j*4
			_l(c,[side*14,y-3,side*31,y-8],_a(Color("908784"),a*.8),1,m)
		_p(c,[side*40,-9,side*34,-11,side*35,-5,side*41,-3],_a(LIGHT,a),m)
		_p(c,[side*39,12,side*33,14,side*35,19,side*42,17],_a(GOLD,a),m)
	var page_light := _w(t,.24,.36,.40,.57)
	_p(c,[-36,-8,-24,-12,-25,13,-35,10],_a(WHITE,page_light*.6),m)
	# 一片翻起的独立纸页，露出背面蓝灰阴影。
	var flap := sin(clampf((t-.12)/.71,0,1)*PI)
	if flap > .01:
		_p(c,[2,-15,12,-28-16*flap,34,-22-15*flap,27,-3,4,15],_a(INK,a),m)
		_p(c,[3,-13,13,-26-16*flap,31,-21-15*flap,25,-4,4,11],_a(SILVER,a),m)
		for j: int in 4:
			_l(c,[12-j,-17+j*4-11*flap,25-j,-20+j*4-10*flap],_a(IRON,a*.6),1,m)
		_p(c,[26,-22-15*flap,31,-21-15*flap,29,-16-12*flap],_a(WHITE,a),m)
	# 纸上的字先发亮，再拔起成独立的小符片。两侧的上升起点不同。
	for j: int in 7:
		var u := (t-.16-.031*j)/.54
		if u<=0 or u>=1: continue
		var f := sin(PI*u)*(1-smoothstep(.57,1,u))
		var side := 1 if j%2 else -1
		var glyph := m*_tr(Vector2(side*(17+3*(j%3))*(1-.5*u),-3-47*u),side*.18,Vector2.ONE*(.72+.15*(j%3)))
		_l(c,[-3,4,-3,-3,2,-3,2,1,-1,1],_a(PALE,f),1,glyph)
		_p(c,[0,-5,2,-5,2,-3,0,-3],_a(WHITE,f*.9),glyph)
	_p(c,[0,-22,13,-9,9,12,0,21,-10,12,-14,-8],_a(INK,a),crystal)
	_p(c,[0,-18,10,-8,7,10,0,17,-7,10,-10,-7],_a(PURPLE,a),crystal)
	_p(c,[0,-18,1,-1,-7,10,-10,-7],_a(PALE,a),crystal)
	_p(c,[1,-1,10,-8,7,10,0,17],_a(Color("493665"),a),crystal)
	_p(c,[-8,-8,-3,-13,-2,7,-6,10],_a(WHITE,spell*.34),crystal)
	_l(c,[7,-8,9,-5,7,7],_a(PALE,spell*.8),1,crystal)
	_p(c,[0,-18,4,-12,0,-7,-4,-12],_a(WHITE,a),crystal)
	_p(c,[-16,8,-12,6,-7,14,0,17,8,12,12,5,16,7,11,18,0,23,-11,19],_a(GOLD,a),crystal)
	_gem(c,Vector2(0,19),Vector2(1.3,1.2),JADE,AQUA,crystal,a)
	_spark(c,crystal*Vector2(-1,-11),PALE,_w(t,.28,.42,.49,.71),.8)
	_chips(c,Vector2(0,-83),t-.45,PALE,17,Vector2(0,-25))


static func _bell(c: CanvasItem, m: Transform2D, a: float, accent: Color, pulse := 0.0) -> void:
	_p(c,[-5,-44,4,-44,10,-37,9,-27,21,-19,26,5,34,13,34,22,21,28,-22,28,-35,22,-35,13,-27,5,-23,-19,-10,-28,-11,-36],_a(INK,a),m)
	_p(c,[-6,-37,0,-41,6,-36,6,-29,-6,-29],_a(GOLD,a),m)
	_p(c,[-3,-36,0,-38,3,-35,3,-31,-3,-31],_a(LIGHT,a),m)
	_p(c,[-8,-27,8,-27,18,-17,22,5,29,13,-29,13,-23,4,-20,-17],_a(BRONZE,a),m)
	_p(c,[-7,-25,6,-25,15,-16,18,8,-23,8,-19,-16],_a(GOLD,a),m)
	_p(c,[-7,-24,0,-25,0,7,-20,7,-16,-13],_a(LIGHT,a),m)
	_p(c,[7,-23,16,-15,20,7,9,8],_a(Color("766846"),a),m)
	_p(c,[10,-17,14,-14,16,4,12,6],_a(Color("454847"),a),m)
	_l(c,[-13,-17,-17,-11,-17,1],_a(WHITE,a*.8),1,m)
	_l(c,[-17,-4,-13,-5,-12,-1,-15,2],_a(BRONZE,a),1,m)
	_l(c,[10,-12,14,-10,15,-4,12,-2],_a(LIGHT,a*.8),1,m)
	_p(c,[-27,10,28,10,31,15,30,20,20,24,-21,24,-31,19,-31,15],_a(GOLD,a),m)
	_p(c,[-27,12,27,12,29,15,-29,15],_a(LIGHT,a),m)
	for x: int in [-22,-14,14,22]:
		_p(c,[x-1,10,x+1,10,x+1,13,x-1,13],_a(WHITE,a*.9),m)
	_p(c,[-25,19,-17,16,17,16,26,19,17,23,-18,23],_a(INK,a),m)
	_p(c,[-4,16,4,16,7,27,3,32,-3,32,-7,27],_a(BRONZE,a),m)
	_p(c,[-3,18,1,18,3,27,0,29,-4,26],_a(LIGHT,a),m)
	_gem(c,Vector2(0,-8),Vector2(3,2.7),JADE,accent,m,a)
	_p(c,[-19,-12,-16,-16,-14,4,-19,5],_a(WHITE,pulse*a*.75),m)
	_l(c,[-25,12,-11,12],_a(WHITE,pulse*a),1,m)
	for side: int in [-1,1]:
		_l(c,[side*12,-14,side*9,-18,side*5,-17],_a(INK,a*.7),1,m)
		_p(c,[side*18,5,side*13,5,side*12,1,side*16,1],_a(accent,a),m)


static func _echo(c: CanvasItem, t: float) -> void:
	var a := _w(t,.005,.12,.48,.93)
	var recoil := sin(t*22)*exp(-t*3)*.29
	var at := Vector2(-8,-47-10*smoothstep(.02,.23,t))
	var first := _w(t,.12,.20,.25,.39)
	var second := _w(t,.23,.29,.33,.48)
	_halo(c,at+Vector2(0,-6),Vector2(51,57),Color("afba76"),a*(.22+.48*first))
	_halo(c,at+Vector2(24,-22),Vector2(40,48),JADE,a*(.18+.42*second))
	_burst(c,at+Vector2(0,19),t-.16,LIGHT,38,.2)
	_burst(c,at+Vector2(31,-4),t-.28,AQUA,29,-.3)
	# 回声保留钟的实体剪影，距离、亮度、角度不同。
	_bell(c,_tr(at+Vector2(31,-18),-.18-recoil*.6,Vector2(.76,.76)),a*.48,PALE,second)
	_bell(c,_tr(at,recoil),a,AQUA,first)
	for side: int in [-1,1]:
		for j: int in 3:
			var age := t-.12-.05*j
			var f := _w(age,0,.04,.16,.43)
			var p := at+Vector2(side*(38+25*age+4*j),-7-13*j)
			_p(c,[0,-8,3,-3,2,7,-1,10,-3,5,-2,-3],_a(LIGHT,f),_tr(p,side*.27))
	_chips(c,at+Vector2(0,13),t-.20,LIGHT,15,Vector2(0,21))
	_spark(c,at+Vector2(-11,-17),LIGHT,_w(t,.18,.27,.30,.43),.8)


static func _scale(c: CanvasItem, t: float, ctx: Dictionary) -> void:
	var a := _w(t,.01,.17,.73,1.25)
	var up := smoothstep(.01,.24,t)
	var m := _tr(Vector2(0,-43-12*up),0,Vector2(.7+.3*up,1))
	var front: bool = ctx.get("front",true)
	var tilt := sin(t*13)*.18*exp(-2*t)+(0.025 if front else -.025)
	var selected := -1 if front else 1
	_halo(c,m*Vector2(selected*32,-9),Vector2(39,38),LIGHT if front else PURPLE,a*.61)
	_halo(c,m*Vector2(0,-14),Vector2(58,49),JADE,a*.17)
	_burst(c,m*Vector2(selected*37,-8),t-.32,LIGHT if front else PALE,28,.3)
	# 足座与立柱在摇杆之后仍保持铅直。
	_p(c,[-19,34,-10,25,-5,21,-5,-20,-10,-25,-7,-35,0,-44,8,-35,10,-25,5,-20,5,21,11,25,20,34,20,39,-19,39],_a(INK,a),m)
	_p(c,[-15,33,-8,28,-2,23,-2,-23,-6,-27,-4,-33,0,-38,4,-33,6,-27,2,-23,2,23,8,28,15,33],_a(GOLD,a),m)
	_p(c,[-15,34,15,34,15,36,-15,36],_a(LIGHT,a),m)
	_p(c,[0,24,14,33,1,31,-9,33],_a(BRONZE,a),m)
	_l(c,[-9,31,-1,25,2,25,9,30],_a(LIGHT,a),1,m)
	_p(c,[-2,-23,0,-25,0,23,-2,24],_a(WHITE,a),m)
	var arm := m*_tr(Vector2(0,-22),tilt)
	_p(c,[-47,-5,-39,-9,-8,-3,0,-8,8,-3,39,-9,47,-5,45,3,36,4,8,2,0,7,-8,2,-36,4,-45,3],_a(INK,a),arm)
	_p(c,[-43,-5,-38,-7,-9,-1,0,-6,9,-1,38,-7,43,-5,41,-1,35,1,9,3,0,7,-9,3,-35,1,-41,-1],_a(GOLD,a),arm)
	_l(c,[-39,-5,-7,1,0,-3,7,1,39,-5],_a(LIGHT,a),1,arm)
	for side: int in [-1,1]:
		var root := arm*Vector2(side*37,1)
		var pan := _tr(root+Vector2(0,29))
		for s: int in [-1,1]:
			_l(c,[root.x,root.y,root.x+s*15,root.y+27],_a(INK,a),3)
			_l(c,[root.x,root.y,root.x+s*15,root.y+27],_a(LIGHT,a),1)
		_p(c,[-21,-3,21,-3,16,6,8,11,-8,11,-16,6],_a(INK,a),pan)
		_p(c,[-17,-1,17,-1,12,5,6,7,-6,7,-12,5],_a(BRONZE,a),pan)
		_p(c,[-15,0,-2,0,-4,5,-7,5,-11,3],_a(GOLD,a),pan)
		_p(c,[-18,-2,18,-2,15,1,-15,1],_a(LIGHT,a),pan)
		var orb := pan*_tr(Vector2(0,-9),0,Vector2(1,1))
		if side == -1:
			_p(c,[-7,-7,0,-12,7,-7,10,0,6,6,-6,6,-10,0],_a(INK,a),orb)
			_p(c,[-5,-5,0,-9,5,-5,7,0,4,4,-4,4,-7,0],_a(LIGHT if front else GOLD,a),orb)
			_p(c,[-4,-5,0,-7,3,-4,1,0,-4,1],_a(WHITE,a if front else a*.35),orb)
		else:
			_p(c,[4,-11,9,-7,6,-3,5,1,7,5,1,9,-6,7,-10,1,-8,-6,-3,-10],_a(INK,a),orb)
			_p(c,[0,-8,-5,-4,-5,2,-1,5,4,5,0,7,-5,5,-7,0,-6,-5],_a(PALE if not front else PURPLE,a),orb)
		if (side == -1) == front:
			_spark(c,orb*Vector2(-5,-6),LIGHT if front else PALE,_w(t,.24,.38,.44,.61),.6)
	_gem(c,Vector2(0,-21),Vector2(1.6,1.6),JADE,AQUA,m,a)
	_chips(c,Vector2(0,-52),t-.41,LIGHT,12)


static func _crown(c: CanvasItem, t: float) -> void:
	var a := _w(t,.01,.16,.62,1.15)
	var rise := smoothstep(.03,.28,t)
	var m := _tr(Vector2(0,-54-22*rise-18*smoothstep(.65,1.13,t)),.10*(1-rise),Vector2.ONE*(.67+.33*rise))
	var salute := _w(t,.20,.31,.39,.61)
	_halo(c,m*Vector2(0,-4),Vector2(67,48),Color("d6a958"),a*(.23+.56*salute))
	_halo(c,m*Vector2(0,17),Vector2(52,24),RED,a*.55)
	_burst(c,m*Vector2(0,4),t-.26,LIGHT,54,-.2)
	# 红绒内冠与翻折的王室绶带承担暗色体积。
	for side: int in [-1,1]:
		_p(c,[side*19,9,side*39,13,side*53,5,side*48,20,side*60,25,side*35,28,side*15,19],_a(INK,a),m)
		_p(c,[side*21,12,side*39,17,side*49,11,side*44,21,side*52,24,side*36,24,side*20,18],_a(RED,a),m)
		_l(c,[side*29,18,side*40,21,side*45,20],_a(RUBY,a),1,m)
	_p(c,[-36,7,-33,-20,-24,-30,-12,-34,0,-27,11,-34,25,-30,33,-20,36,7,27,19,-27,19],_a(INK,a),m)
	_p(c,[-29,-10,-27,-23,-15,-28,-5,-22,0,-17,6,-24,17,-28,28,-22,30,-9,23,6,-22,6],_a(RED,a),m)
	_p(c,[-22,-19,-15,-25,-8,-19,-5,-3,-20,1],_a(RUBY,a),m)
	_p(c,[3,-17,12,-24,21,-22,21,-5,6,0],_a(Color("70213b"),a),m)
	_p(c,[-39,-23,-27,-12,-18,-31,-7,-13,0,-40,9,-13,20,-31,29,-12,39,-23,33,13,25,23,-25,23,-33,13],_a(INK,a),m)
	_p(c,[-34,-17,-26,-7,-18,-25,-7,-7,0,-32,8,-7,20,-25,28,-6,34,-17,29,11,23,18,-23,18,-29,11],_a(GOLD,a),m)
	_p(c,[-34,-17,-26,-7,-18,-25,-19,-15,-25,3,-29,9],_a(LIGHT,a),m)
	_p(c,[-18,-25,-7,-7,0,-32,0,11,-9,11,-13,-5,-15,-8],_a(LIGHT,a),m)
	_p(c,[20,-25,28,-6,34,-17,29,11,23,12,23,-3],_a(BRONZE,a),m)
	_p(c,[4,-24,8,-9,8,10,4,13],_a(Color("916c3d"),a),m)
	_p(c,[-14,-17,-10,-10,-8,10,-11,7],_a(WHITE,salute*.42),m)
	# 内凹雕槽与不等宽的亮面把冠齿从大块金色中分开。
	for side: int in [-1,1]:
		_l(c,[side*17,-15,side*13,-5,side*11,6],_a(BRONZE,a),1,m)
		_l(c,[side*5,-15,side*4,-5],_a(WHITE,a*.85),1,m)
		_p(c,[side*28,-3,side*30,-5,side*29,1,side*27,2],_a(LIGHT,a),m)
	_l(c,[-2,-24,-2,-18],_a(WHITE,a),1,m)
	_p(c,[-29,10,-23,17,23,17,29,10,28,19,21,25,-21,25,-28,19],_a(INK,a),m)
	_p(c,[-26,12,-21,17,21,17,26,12,25,18,20,22,-20,22,-25,18],_a(LIGHT,a),m)
	_l(c,[-22,20,20,20],_a(BRONZE,a),1,m)
	for x: int in [-18,-12,-6,0,6,12,18]:
		_p(c,[x-1,17,x+1,17,x+1,19,x-1,19],_a(WHITE,a),m)
	for x: int in [-18,0,18]:
		_gem(c,Vector2(x,8 if x==0 else 5),Vector2(2.0 if x==0 else 1.3,2.1 if x==0 else 1.4),RED,RUBY,m,a)
	for x: int in [-35,-18,0,20,35]:
		var y := -34 if x==0 else (-26 if abs(x)==18 or x==20 else -20)
		_gem(c,Vector2(x,y),Vector2(.8,.8),JADE,AQUA,m,a)
	_spark(c,m*Vector2(-18,-22),LIGHT,_w(t,.22,.33,.39,.55),.9)
	_chips(c,Vector2(0,-58),t-.33,LIGHT,25,Vector2(0,-46))


static func _quest(c: CanvasItem, t: float) -> void:
	var a := _w(t,.01,.14,.65,1.17)
	var unroll := smoothstep(.03,.32,t)
	var m := _tr(Vector2(-3,-38-15*unroll),-.14,Vector2(1,.4+.6*unroll))
	_halo(c,m*Vector2(3,2),Vector2(45,61),Color("bb9e62"),a*.44,-.14)
	_p(c,[-34,-42,26,-42,35,-34,30,39,-25,43,-35,34,-31,-30,-36,-35],_a(INK,a),m)
	_p(c,[-29,-35,26,-36,29,-31,25,33,-24,37,-30,32],_a(BRONZE,a),m)
	_p(c,[-27,-34,25,-34,25,31,-23,34,-27,30],_a(LIGHT,a),m)
	_p(c,[-24,-30,21,-31,21,28,-21,31],_a(Color("d7c8a0"),a),m)
	_p(c,[-25,-30,-18,-29,-20,30,-23,30],_a(WHITE,a*.8),m)
	# 地形、虚线行程与目的地均直接刻在纸面，缩小后仍保留地图感。
	_p(c,[-15,-10,-8,-22,-1,-11,5,-18,12,-6],_a(Color("9d8a72"),a),m)
	_l(c,[-14,-10,-8,-19,-2,-10,5,-15,11,-7],_a(WHITE,a),1,m)
	_l(c,[-15,15,-8,10,-9,4,-3,0,1,4,8,1,13,-4],_a(Color("746e69"),a),1,m)
	_l(c,[11,-23,17,-23,17,-20],_a(Color("9d8a72"),a),1,m)
	_l(c,[-15,25,-8,24],_a(Color("9d8a72"),a),1,m)
	_p(c,[12,-4,17,-5,19,-2,15,1,12,-1],_a(RED,a),m)
	_p(c,[14,-4,17,-4,17,-2,14,-2],_a(WHITE,a),m)
	for j: int in 6:
		var x := -13+j*4
		var y := 20-j*3+(j%2)*2
		_p(c,[x,y,x+2,y-1,x+2,y+1,x,y+2],_a(RED,a),m)
	for y: int in [-37,35]:
		_p(c,[-34,y-4,29,y-4,34,y,31,y+5,-30,y+5,-35,y+1],_a(INK,a),m)
		_p(c,[-31,y-2,29,y-2,31,y,29,y+3,-30,y+3,-32,y],_a(GOLD,a),m)
		_p(c,[-29,y-2,27,y-2,27,y,-29,y],_a(LIGHT,a),m)
		_gem(c,Vector2(-31,y),Vector2(.9,1),JADE,AQUA,m,a)
	# 验收蜡印有不规则蜡裙；金属勾嵌进暗底，再抬起形成厚度。
	var stamp := smoothstep(.20,.39,t)
	var seal := m*_tr(Vector2(15,22-18*(1-stamp)),-.1,Vector2.ONE*(.7+.3*stamp))
	var approved := _w(t,.31,.43,.49,.65)
	_halo(c,seal*Vector2(0,0),Vector2(32,30),Color("ef9f5e"),approved*.8)
	_burst(c,seal*Vector2(0,0),t-.34,LIGHT,31,-.3)
	_p(c,[-17,-4,-13,-14,-5,-16,3,-19,10,-13,17,-10,16,-2,20,5,12,10,9,17,0,15,-7,18,-12,11,-19,6],_a(INK,a),seal)
	_p(c,[-14,-3,-11,-11,-4,-13,3,-15,8,-10,13,-8,12,-1,16,4,9,7,7,13,0,11,-6,14,-9,8,-15,4],_a(RED,a),seal)
	_p(c,[-10,-4,-7,-10,1,-11,9,-6,11,2,6,9,-3,10,-10,4],_a(RUBY,a),seal)
	_p(c,[-11,0,-6,-5,-1,0,9,-12,14,-8,0,11,-5,9],_a(INK,a),seal)
	_p(c,[-8,0,-6,-2,-1,4,10,-9,12,-7,0,8,-3,7],_a(LIGHT,a),seal)
	_p(c,[-8,0,-6,-2,-1,4,0,7,-3,6],_a(WHITE,a),seal)
	_spark(c,seal*Vector2(9,-8),LIGHT,_w(t,.36,.46,.52,.66),.8)
	_chips(c,m*Vector2(15,19),t-.36,LIGHT,20,Vector2(17,-32))


static func _coin(c: CanvasItem, at: Vector2, turn: float, a: float, size := 1.0) -> void:
	var m := _tr(at,-.18,Vector2((.48+.52*absf(cos(turn)))*size,size))
	_p(c,[-7,-9,4,-9,9,-4,10,5,5,11,-5,11,-10,5,-10,-3],_a(INK,a),m)
	_p(c,[-6,-7,3,-7,7,-3,8,4,3,8,-4,8,-7,4,-7,-2],_a(BRONZE,a),m)
	_p(c,[-5,-7,3,-7,6,-3,6,3,2,6,-5,6,-8,2,-8,-2],_a(LIGHT,a),m)
	_p(c,[-4,-4,2,-4,4,-1,3,3,-3,4,-5,1],_a(GOLD,a),m)
	_p(c,[-1,-3,1,-3,1,-1,3,0,1,2,-2,3,-3,1,-1,0],_a(WHITE,a),m)
	_l(c,[5,-4,7,-1,7,4,3,7],_a(GOLD,a),1,m)


static func _trade(c: CanvasItem, t: float, ctx: Dictionary) -> void:
	var a := _w(t,.005,.12,.77,1.11)
	var opening := smoothstep(.05,.27,t)
	var at := Vector2(-6,-30)
	var m := _tr(at,-.08,Vector2.ONE)
	var mint := _w(t,.16,.26,.34,.57)
	_halo(c,at+Vector2(0,-12),Vector2(44,42),JADE,a*(.23+.52*mint))
	_halo(c,at+Vector2(7,-23),Vector2(35,28),LIGHT,mint*.5)
	_burst(c,m*Vector2(0,-17),t-.21,LIGHT,32,-.7)
	# 钱匣的前、顶、右侧三个平面共用切角，盖子绕后铰链抬起。
	_p(c,[-29,-15,15,-21,31,-9,30,18,-12,28,-30,16],_a(INK,a),m)
	_p(c,[-26,-10,13,-16,27,-7,26,15,-11,24,-26,14],_a(Color("295759"),a),m)
	_p(c,[-25,-9,-11,1,26,-6,25,15,-11,23,-25,13],_a(JADE,a),m)
	_p(c,[-11,1,26,-6,25,15,-11,23],_a(Color("173d4b"),a),m)
	_p(c,[-25,-9,-11,1,26,-6,13,-15],_a(INK,a),m)
	_p(c,[-23,-9,-10,-2,23,-7,12,-13],_a(BRONZE,a),m)
	_p(c,[-25,-7,-21,-4,-21,14,-25,12,-11,21,25,13,25,17,-11,26,-28,15,-28,-9],_a(GOLD,a),m)
	_p(c,[-16,-2,-11,1,-10,22,-15,19],_a(LIGHT,a),m)
	_p(c,[9,-2,14,-3,14,18,9,19],_a(GOLD,a),m)
	_l(c,[-24,0,-24,10,-20,13],_a(AQUA,a*.65),1,m)
	_l(c,[-7,4,-5,3,-5,8,-7,9],_a(GOLD,a),1,m)
	for x: int in [-18,17]:
		_gem(c,Vector2(x,13 if x<0 else 8),Vector2(.7,.7),GOLD,LIGHT,m,a)
	var lid := m*_tr(Vector2(-1,-15),-.14*opening,Vector2(1,.5+.5*opening))
	_p(c,[-28,3,-28,-10,10,-18,28,-10,29,2,-10,11],_a(INK,a),lid)
	_p(c,[-25,0,-25,-8,10,-15,25,-8,26,0,-10,8],_a(Color("264857"),a),lid)
	_p(c,[-24,-7,10,-13,23,-8,23,-4,-10,3,-24,-2],_a(JADE,a),lid)
	_p(c,[-24,-7,-19,-8,-6,0,-10,4,-24,-3],_a(LIGHT,a),lid)
	_p(c,[8,-13,13,-12,13,-5,8,-4],_a(GOLD,a),lid)
	_gem(c,Vector2(-1,-4),Vector2(1.9,1.5),PURPLE,PALE,lid,a)
	_gem(c,Vector2(0,11),Vector2(1.6,1.5),JADE,AQUA,m,a)
	_l(c,[-14,-1,-10,1,7,-2],_a(WHITE,mint*.85),1,m)
	var to: Vector2 = ctx.get("to",Vector2(104,-12))
	if to.length_squared()<4: to=Vector2(104,-12)
	for j: int in 4:
		var age := clampf((t-.13-j*.085)/.72,0,1)
		if age <= 0 or age >= 1: continue
		var flight := smoothstep(0,1,age)
		var pos := at.lerp(to,flight)+Vector2(0,-62*sin(PI*age)-4*j)
		var f := smoothstep(0,.13,age)*(1-smoothstep(.79,1,age))
		_halo(c,pos,Vector2(15,14),LIGHT,a*f*.39)
		_coin(c,pos,t*9+j*.7,a*f,.82+float(j%2)*.2)
		if j==0: _spark(c,pos+Vector2(-5,-7),LIGHT,_w(age,.18,.3,.37,.54),.55)
	_chips(c,at,t-.22,LIGHT,13,Vector2(12,-38))
	_chips(c,to,t-.73,AQUA,15,Vector2(0,-29))
	_burst(c,to,t-.77,AQUA,29,.1)
