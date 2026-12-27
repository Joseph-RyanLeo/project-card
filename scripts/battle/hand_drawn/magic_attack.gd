extends RefCounted

const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const A = preload("res://scripts/battle/hand_drawn/action_ink.gd")
const NAMES := ["星蚀", "霆怒", "狐火", "卷咒 3D"]
const LIFE := .56 # 命中后星尘、电火与游焰的最长战斗秒数
const V := [Color("251049"),Color("883fe9"),Color("ff77e5"),Color("fff6da")] # 星蚀的暗核与星云
const E := [Color("312276"),Color("4269e9"),Color("4bfaff"),Color("fffdd4")] # 雷暴分叉的电晕色块
const W := [Color("17365b"),Color("027f9b"),Color("39f4c3"),Color("fcffca")] # 幽焰的青碧与浅杏

static func draw(c: CanvasItem, points: PackedVector2Array, progress: float, elapsed: float,
		impact_delay: float, style: int, _sequence: int) -> void:
	var h := elapsed-impact_delay
	if not points.is_empty() and elapsed >= 0 and h < LIFE:
		var path := A.track(points)
		match style:
			0: _eclipse(c,path,progress,elapsed,h)
			1: _thunder(c,path,progress,elapsed,h)
			2: _spirit(c,path,progress,elapsed,h)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


# 内卷星云的两端绕着暗核坠入。后侧穿过核背，前侧切成细而斜的亮带。
static var _void := Ink.shape([-23,2, -26,-10,-15,-25,1,-24, 13,-24,25,-12,23,0,
		24,16,9,24,-2,23, -13,23,-23,14,-23,2])
static var _corona := Ink.shape([-25,6, -29,-9,-20,-24,-2,-26, -6,-24,-8,-22,-10,-19,
		7,-28,26,-15,26,0, 21,-11,13,-13,8,-14, 17,-11,21,-5,21,0,
		9,-19,-14,-17,-21,1, -21,-4,-20,-9,-17,-13, -21,-10,-23,-3,-25,6], 7)

static func _eclipse(c: CanvasItem, path: PackedVector2Array, p: float, t: float, h: float) -> void:
	var cast := A.ease(t/.128)
	if t < .172:
		c.draw_set_transform(path[0],-t*7.2)
		for i: int in 3:
			var a := i*TAU/3
			var swirl := Ink.cubic(Vector2(47,7).rotated(a),Vector2(53,-51).rotated(a),
					Vector2(-41,-24).rotated(a),Vector2.ZERO)
			var pull := smoothstep(.03,.172,t)
			Ink.stroke(c,swirl,V[1],17*(1-pull),pull,cast,0,-.41)
			Ink.stroke(c,swirl,V[2],8*(1-pull),pull,cast,3)
			Ink.glint(c,swirl[roundi(32*pull)],Vector2(10,17)*sin(PI*cast),a,V[3])
	if h < .14:
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
		for i: int in 2:
			var wake := A.wave(path,p,.67-i*.14,17,6.7,t*-18+i*PI)
			var tail := smoothstep(0,.14,h)
			Ink.stroke(c,wake,V[0],19*(1-tail),tail,1,0,.68)
			Ink.stroke(c,wake,V[1],13*(1-tail),tail,1,2,.72)
			Ink.stroke(c,wake,V[2],5*(1-tail),tail,1,6,.82)
			Ink.stroke(c,wake,V[3],2*(1-tail),tail,.81,7)
	var open := A.ease(h/.10)
	var collapse := smoothstep(.117,.318,h)
	var r := (.28+.55*cast+1.05*open)*(1-collapse)
	var center := A.at(path,p)
	if r > .02:
		c.draw_set_transform(center,-.57+.13*sin(21*t),Vector2.ONE*r)
		var disk := Ink.arc(Vector2.ZERO,Vector2(49,10),-PI,PI)
		Ink.stroke(c,disk,V[1],11,0,.53)
		A.stamp(c,_void,V[0],Vector2.ZERO)
		A.stamp(c,_corona,V[1],Vector2.ZERO,-7*t)
		A.stamp(c,_corona,V[2],Vector2.ZERO,-7*t-.3,Vector2(1,.88))
		A.stamp(c,_corona,V[1],Vector2.ZERO,PI-7*t,Vector2.ONE*.98)
		A.stamp(c,_corona,V[2],Vector2.ZERO,2.54-7*t,Vector2(.79,.94))
		Ink.stroke(c,disk,V[1],11,.46,1)
		Ink.stroke(c,disk,V[2],7,.51,.98,2)
		Ink.stroke(c,disk,V[3],3,.55,.91,4)
		Ink.glint(c,Vector2(-3,-2),Vector2(12,24),.38,V[3])
		Ink.glint(c,Vector2(22,9),Vector2(12,6),0,V[3])
	if h < 0: return
	c.draw_set_transform(center,-.39)
	for i: int in 17:
		var u := (h-.009*(i%7))/(.28+.21*absf(sin(i*5.76)))
		if u < 0 or u >= 1: continue
		var a := i*2.4+1.8*u*u
		var pos := Vector2.from_angle(a)*(43+31*absf(cos(i)))*(.24+.76*A.ease(4*u))*(1-pow(u,3))
		var ray := Ink.arc(Vector2.ZERO,Vector2.ONE*pos.length(),a-.67,a)
		var k := sin(PI*u)
		Ink.stroke(c,ray,V[1],5*k)
		Ink.stroke(c,ray,V[2],2*k,.26,1,1)
		Ink.glint(c,pos,Vector2(5+i%4,10+i%7)*k,a,V[3] if i%2 else V[2])
	# 强制收核后再弹出最后一道横向星芒。
	var flare := smoothstep(.19,.269,h)*(1-smoothstep(.27,.461,h))
	Ink.glint(c,Vector2.ZERO,Vector2(91,21)*flare,0,V[2])
	Ink.glint(c,Vector2.ZERO,Vector2(75,50)*flare,.02,V[3])


# 折线用一对近距离折返点制造锯齿，分叉保持数帧，避免在高帧率下频闪。
static func _bolt(c: CanvasItem, spine: PackedVector2Array, width: float, start := 0.0, end := 1.0) -> void:
	Ink.stroke(c,spine,E[0],width*1.38,start,end,0,-.28,.46)
	Ink.stroke(c,spine,E[1],width,start,end,0,-.18,.4)
	Ink.stroke(c,spine,E[2],width*.62,start,end,-width*.09,.04,.29)
	Ink.stroke(c,spine,E[3],width*.26,start,end,-width*.08,0,.21)


static func _fork(from: Vector2, to: Vector2, key: float) -> PackedVector2Array:
	var d := to-from
	var n := Vector2(-d.y,d.x)
	var flip := 1 if sin(key)>0 else -1
	return PackedVector2Array([from, from+.21*d+.12*n*sin(key), from+.39*d+.06*n*flip,
			from+.32*d+.22*n*flip,from+.67*d-.06*n*flip,from+.61*d-.15*n*flip,
			from+.82*d+.04*n*cos(key),to])


static func _thunder(c: CanvasItem, path: PackedVector2Array, p: float, t: float, h: float) -> void:
	var key := floorf(t*20) # 每战斗秒重排二十次电弧
	if t < .137:
		c.draw_set_transform_matrix(A.frame(path,0))
		for i: int in 4:
			var src := Vector2.from_angle(i*1.21+1.34)*(41+8*sin(i))
			_bolt(c,_fork(src,Vector2.ZERO,key+i),12, smoothstep(.018,.137,t),A.ease(t/.062))
	if h < .19:
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
		var beam := PackedVector2Array([path[0]])
		for i: int in range(1,13):
			var at := A.frame(path,p*i/13.0)
			var offset := 8*sin(i*5.65+key*.81)+9*cos(i*2.77)
			beam.append(at.origin+at.y*offset*minf(1,p*6))
			if i%4 == 0:
				beam.append(at.origin-at.x*6-at.y*offset*.76)
		beam.append(A.at(path,p))
		var chase := smoothstep(.028,.19,h)
		_bolt(c,beam,17*(1-chase),chase,1)
		for i: int in 3:
			var pt := A.frame(path,p*(.21+i*.29))
			var target := pt*Vector2(-23,25*sin(i*7.4+key)+16)
			_bolt(c,_fork(beam[3+i*4],target,key-i),7*(1-chase))
		if h < 0:
			c.draw_set_transform_matrix(A.frame(path,p))
			for i: int in 3:
				var pos := Vector2(-33,(i-1)*25)
				_bolt(c,_fork(pos,Vector2.ZERO,key+i),13)
			Ink.glint(c,Vector2.ZERO,Vector2(32,20),-.23,E[3])
	if h < 0: return
	c.draw_set_transform(path[-1],-.16)
	var hit := A.ease(h/.061)
	var gone := smoothstep(.14,.32,h)
	var strike := _fork(Vector2(24,-86),Vector2(-3,4),key*.37)
	_bolt(c,strike,31*(1-gone),gone,1)
	for i: int in 7:
		var u := (h-(i%3)*.018)/(.22+.23*absf(sin(i*2.31)))
		if u < 0 or u >= 1: continue
		var a := 2.39*i+.21
		var end := Vector2.from_angle(a)*(39+27*absf(cos(i)))*(.41+.59*hit)
		var arm := _fork(Vector2.ZERO,end,key*.19+i)
		var fade := smoothstep(.22,1,u)
		_bolt(c,arm,(14+i%4)*(1-fade),fade,1)
		_bolt(c,_fork(arm[4],end+end.orthogonal()*.46,key),6*(1-fade),fade,1)
		Ink.glint(c,end,Vector2(8,16)*(1-fade),a,E[3])
	Ink.glint(c,Vector2.ZERO,Vector2(52,47)*(1-smoothstep(.045,.16,h)),.27,E[3])
	var after := smoothstep(.105,.14,h)*(1-smoothstep(.14,.24,h))
	Ink.glint(c,Vector2(-3,4),Vector2(37,63)*after,-.22,E[2])


# 狐面沿 +X 窜行，尾焰落地后各自向上抽动。焰舌侧边反卷，内层保留深色破口。
static var _fire := Ink.shape([0,6, -16,6,-24,-10,-12,-25, -13,-19,-10,-15,-7,-15,
		-14,-34,9,-34,3,-55, 17,-45,4,-35,11,-28, 16,-34,17,-37,17,-41,
		27,-25,11,-21,14,-14, 17,-14,20,-19,21,-24, 25,-8,14,5,0,6], 8)
static var _mask := Ink.shape([-26,-25, -11,-23,-8,-14,-3,-12, 3,-13,9,-11,13,-5,
		18,-2,20,0,24,0, 14,7,8,14,-4,11, -9,17,-18,22,-26,23,
		-20,19,-17,9,-17,6, -25,5,-31,0,-34,-6, -27,-2,-22,-4,-17,-5,
		-17,-12,-22,-23,-26,-25], 6)
static var _eye := Ink.shape([-7,-6, -1,-8,6,-5,10,0, 1,-1,-2,-2,-7,-6], 6)

static func _flame(c: CanvasItem, pos: Vector2, angle: float, size: Vector2, flutter: float) -> void:
	A.stamp(c,_fire,W[0],pos,angle,size)
	A.stamp(c,_fire,W[1],pos,angle+.06,size*Vector2(.93,.94))
	A.stamp(c,_fire,W[2],pos,angle-.07*flutter,size*Vector2(.75,.81))
	A.stamp(c,_fire,W[3],pos,angle+.19*flutter,size*Vector2(.46,.59))


static func _spirit(c: CanvasItem, path: PackedVector2Array, p: float, t: float, h: float) -> void:
	if t < .176:
		c.draw_set_transform(path[0],0)
		for i: int in 3:
			var a := i*2.21-5*t
			var grow := A.ease(t/.057)*(1-smoothstep(.04,.176,t))
			_flame(c,Vector2.from_angle(a)*26*grow,a,Vector2.ONE*.78*grow,sin(i*4+t*24))
	if h < .144:
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
		var chase := smoothstep(0,.144,h)
		for i: int in 3:
			var tail := A.wave(path,p,.72-.13*i,32,5.3,t*-18+i*2.15)
			Ink.stroke(c,tail,W[0],15*(1-chase),chase,1,0,.3)
			Ink.stroke(c,tail,W[1],12*(1-chase),chase,1,-1)
			Ink.stroke(c,tail,W[2],8*(1-chase),chase,1,-2)
			Ink.stroke(c,tail,W[3],4*(1-chase),chase+.12,1,-3)
		var head := A.frame(path,p)
		var weight := A.ease(t/.063)*(1-chase)
		c.draw_set_transform_matrix(head*Transform2D(-.12,Vector2.ONE*weight,0,Vector2.ZERO))
		_flame(c,Vector2(-5,0),-1.47,Vector2(1.18,.98),sin(t*21))
		c.draw_colored_polygon(_mask,W[0])
		A.stamp(c,_mask,W[2],Vector2.ZERO,0,Vector2(.92,.92))
		A.stamp(c,_mask,W[3],Vector2(3,0),0,Vector2(.78,.67))
		for side: int in [-1,1]:
			A.stamp(c,_eye,W[0],Vector2(1,-2*side),0,Vector2(1,side))
	if h < 0: return
	c.draw_set_transform(path[-1],0)
	for i: int in 7:
		var u := (h-(i%3)*.03)/(.34+.13*absf(sin(i)))
		if u < 0 or u >= 1: continue
		var rise := A.ease(u*2.1)
		var drift := sin(9*u+i*4)
		var pos := Vector2((i-3)*12*rise+drift*6,17+9*sin(i)-42*u*u)
		var width := (.62+.39*absf(cos(i)))*(-1 if i%2 else 1)
		var size := Vector2(width,.62+.92*absf(cos(i*1.76)))
		size *= (.31+.69*rise)*(1-smoothstep(.31,1,u))
		_flame(c,pos,(i-3)*.14*(1-rise)+drift*.22,size,drift)
	var ring := Ink.arc(Vector2(0,10),Vector2(58,18),-.42,4.48,-.13)
	var end := smoothstep(.088,.349,h)
	Ink.stroke(c,ring,W[2],10*(1-end),end,A.ease(h/.118))
	Ink.stroke(c,ring,W[3],5*(1-end),end,A.ease(h/.118),-3)
	Ink.glint(c,Vector2.ZERO,Vector2(55,37)*(1-smoothstep(.017,.134,h)),.17,W[3])
	for i: int in 10:
		var u := (h-.019*i)/.362
		if u <= 0 or u >= 1: continue
		var pos := Vector2(48*sin(i*4.7)+8*cos(7*u+i),-21-55*u)
		A.chip(c,pos,-1.36+.47*sin(i+u*4),Vector2(8,4)*sin(PI*u),W[2],W[3])

