extends RefCounted

## 突击首款。按原画拍点摆号身，钟口、反光、飘带和声压各有独立的运动。
const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const Plate = preload("res://scripts/battle/hand_drawn/keyword_plate.gd")
const CALLS := [.334, .606] # 两次送气的战斗秒数，第二声短促
const BELL := Vector2(34, 0) # 局部 +X 为声音传出的方向
const RADIUS := 25.0 # 喇叭口半径，逻辑像素
const BLAST_LIFE := .54 # 一道声波从压缩到断开的秒数
const EXIT := 1.08 # 最后一声结束时才开始隐去本体

# 只画固定的铜吹嘴。其余弯管、包箍和钟口随口径和视角变化。
static var _tip := Plate.new([
	"0 -58 -22 -59 -29 -48 -34 -44 -29 -45 -25 -51 -21",
	"2 -58 -24 -58 -29 -48 -34 -45 -30 -47 -27",
	"3 -58 -28 -48 -34 -47 -32 -54 -27",
])


static func _breath(t: float) -> float:
	return Ink.tooth(t,.39,.081,.157) + .78 * Ink.tooth(t,.652,.064,.14)


static func pose_at(t: float) -> Transform2D:
	# 挑起、冲过最高点、回坐，再随吹气向后两次。以秒取样，拖动进度时无需回放。
	var rise := smoothstep(.0,.267,t)
	var flick := Ink.tooth(t,.246,.153,.144)
	var blow := _breath(t)
	var end := smoothstep(EXIT,1.32,t)
	var angle := 1.02 - 1.61 * rise - .25 * flick - .113 * blow + .22 * end
	var pos := Vector2(6 + 9 * sin(PI * rise), 22 - 38 * rise - 9 * flick + 13 * end)
	pos -= Vector2.from_angle(angle) * 6.7 * blow
	var size := (.22 + .75 * rise + .125 * flick - .21 * end)
	return Transform2D(angle, Vector2(size * (1.0 - .065 * blow), size * (1.0 + .064 * blow)), 0.0, pos)


static func _depth(t: float) -> float:
	return .14 + .33 * smoothstep(.065,.31,t) + .115 * _breath(t) - .15 * smoothstep(.84,1.31,t)


static func draw(c: CanvasItem, base: Transform2D, t: float, palette: PackedColorArray) -> void:
	var pose := pose_at(t)
	var blow := _breath(t)
	var aperture := _depth(t)
	var body := palette.duplicate()
	var alpha := 1.0 - smoothstep(EXIT,1.315,t)
	for i: int in body.size():
		body[i] = Color(body[i],alpha)
	# 披帛沿最近一小段运动轨迹滞后。折线绝不随喇叭整体旋转。
	c.draw_set_transform_matrix(base)
	_silk(c,t,body)
	c.draw_set_transform_matrix(base * pose)
	_tube(c,t,body,aperture,blow)
	_tip.paint(c,Transform2D.IDENTITY,body)
	_bell(c,t,body,aperture,blow)
	for i: int in CALLS.size():
		var age: float = t - CALLS[i]
		if age < 0 or age >= BLAST_LIFE: continue
		# 喇叭口吐出波头后以发声瞬间的朝向脱离，后坐不会把远处的波峰拽回。
		var release := pose_at(CALLS[i] + minf(age,.051))
		var origin := release * BELL
		c.draw_set_transform_matrix(base * Transform2D(release.get_rotation(),origin))
		_wave(c,age / BLAST_LIFE,1.0 - i * .22,palette)


static func _silk(c: CanvasItem, t: float, col: PackedColorArray) -> void:
	var cap := smoothstep(.05,.23,t)
	if cap < .02: return
	for wing: int in 2:
		var anchor := pose_at(t) * Vector2(-30,2)
		var line := PackedVector2Array()
		var shadow := PackedVector2Array()
		var face := PackedVector2Array()
		var light := PackedVector2Array()
		for j: int in 37:
			var u := j / 36.0
			var past := t - u * (.124 + wing * .045)
			var pull := _breath(past)
			var pin := pose_at(past) * Vector2(-30,2)
			var turn := 7.6 * u - 9 * t - wing * 1.23
			var flight := smoothstep(.1,.41,t)
			var dx := (17 + 30 * flight + 16 * pull - 14 * wing) * pow(u,1.46)
			var dy := u * (37 + 13 * wing - 27 * pull) + 10 * u * sin(turn+1.3)
			line.append(anchor.lerp(pin,.32) + cap * Vector2(-dx + 5 * u * sin(turn),dy))
		for j: int in line.size():
			var u := j / 36.0
			var turn := 7.6 * u - 9 * t - wing * 1.23
			var neck := line[j]
			var n := (line[mini(36,j+1)] - line[maxi(0,j-1)]).normalized().orthogonal()
			var w := cap * (6.25 - 2.65 * wing) * (1.0 - smoothstep(.70,1,u))
			var fold := .62 + .38 * sin(turn - .65)
			shadow.append(neck - n*w)
			shadow.append(neck + n*w)
			face.append(neck - n*w)
			face.append(neck + n*w*fold)
			light.append(neck - n*w)
			light.append(neck - n*w*(1.0-.3*pow(maxf(0,sin(turn)),2)))
		Ink.strip(c,col[0],shadow)
		Ink.strip(c,col[1],face)
		Ink.strip(c,col[2],light)


# 用两条不同曲率的轮廓围出弯管。喇叭越转向镜头，越要露出两侧不同宽度的箍。
static func _section(u: float, depth: float, blow: float) -> Transform2D:
	var throat := Vector2(-48,-28).bezier_interpolate(Vector2(-33,1), Vector2(2,-2),
			Vector2(34, -RADIUS - 2.1 * blow),u)
	var heel := Vector2(-55,-24).bezier_interpolate(Vector2(-40,29), Vector2(10,13),
			Vector2(34, RADIUS + 2.1 * blow),u)
	var section := (heel - throat) * .5
	return Transform2D(section.orthogonal()*depth,section,(throat+heel)*.5)


static func _tube(c: CanvasItem, t: float, col: PackedColorArray, depth: float, blow: float) -> void:
	var shade := PackedVector2Array()
	var copper := PackedVector2Array()
	var gold := PackedVector2Array()
	var ivory := PackedVector2Array()
	var flare := PackedVector2Array()
	var sweep := (t - .128) / .296
	if t > .52: sweep = (t - .48) / .213
	for j: int in 55:
		var u := j / 54.0
		var wall := _section(u,depth,blow)
		var edge := wall * Vector2.UP
		var edge_light := .26 + .18 * sin(8*u-2*t) + .23 * Ink.tooth(u,.5,.155,.022)
		var facet := .17 + .34 * cos(6*u-.74) - .25 * Ink.tooth(u,.78,.04,.21)
		shade.append(edge)
		shade.append(wall * Vector2.DOWN)
		copper.append(edge)
		copper.append(wall * Vector2(0,.78 + .12*sin(PI*u)))
		gold.append(edge)
		gold.append(wall * Vector2(0,facet))
		ivory.append(wall * Vector2(0,-.86))
		ivory.append(wall * Vector2(0,-.86+edge_light))
		var v := clampf((u-sweep)*6.6,-1,1)
		flare.append(wall * Vector2(0,v))
		flare.append(wall * Vector2(0,clampf((u-sweep+.119)*6.6,-1,1)))
	Ink.strip(c,col[0],shade)
	Ink.strip(c,col[1],copper)
	Ink.strip(c,col[2],gold)
	Ink.strip(c,col[3],ivory)
	Ink.strip(c,col[3],flare)
	for entry: Vector2 in [Vector2(.165,.069),Vector2(.405,.096),Vector2(.715,.118)]:
		var a := _section(entry.x,depth,blow)
		var b := _section(entry.x+entry.y,depth,blow)
		var rim := PackedVector2Array()
		var band := PackedVector2Array()
		var gleam := PackedVector2Array()
		for j: int in 25:
			var v := j/24.0
			var p := Vector2.from_angle(-PI*.5-PI*v)*1.07
			var l := a*p
			var r := b*p
			rim.append(l)
			rim.append(r)
			band.append(l.lerp(r,.18))
			band.append(r)
			gleam.append(l.lerp(r,.22))
			gleam.append(l.lerp(r,.22+.78*Ink.tooth(v,.36,.36,.18)))
		Ink.strip(c,col[0],rim)
		Ink.strip(c,col[2],band)
		Ink.strip(c,col[3],gleam)


static func _bell(c: CanvasItem, t: float, col: PackedColorArray, depth: float, blow: float) -> void:
	var size := Vector2(depth,1.0) * (RADIUS + 2.1*blow)
	var outer := Ink.arc(BELL,size*1.08,0,TAU,0)
	outer.resize(outer.size()-1)
	c.draw_colored_polygon(outer,col[2])
	var bowl := Ink.arc(BELL,size*.85,0,TAU,0)
	bowl.resize(bowl.size()-1)
	c.draw_colored_polygon(bowl,col[0])
	var ref := .1 + .84*blow
	var inside := Ink.arc(BELL - Vector2(size.x*.11,0),size*.73,-.125,PI*1.15,0)
	Ink.stroke(c,inside,col[1],5+5*blow,0,1,1.2,-.4)
	Ink.stroke(c,inside,col[2],6.2*ref,.01,.81,2.2,-.23)
	var spark := clampf((t-.2)*3,0,1)
	var rim := Ink.arc(BELL,size*.983,-3.58+1.15*spark, -.64+1.55*spark,0)
	Ink.stroke(c,rim,col[3],5.5+1.4*blow,0,1,0,.24,.39)
	var core := Ink.arc(BELL - Vector2(size.x*.29,0),Vector2(.43,.535)*size*blow,0,TAU,0)
	if blow > .033:
		core.resize(core.size()-1)
		c.draw_colored_polygon(core,col[2] if blow<.76 else col[3])


static func _wave(c: CanvasItem, u: float, scale: float, col: PackedColorArray) -> void:
	var sweep := 1.0 - pow(1.0-u,2.32)
	var radius := (18.0+55*sweep)*scale
	var reach := 5.0 + 90.0*sweep*scale
	var break_up := smoothstep(.39,.87,u)
	var force := (1.0-smoothstep(.22,.91,u))*smoothstep(0,.115,u)*scale
	if u > .094 and u < .82:
		var echo := Ink.arc(Vector2(reach-radius*.76-13,0),Vector2(radius*.67,radius*.81),-1.38,1.33,0)
		var echo_strength := force * smoothstep(.094,.17,u)*(1.0-smoothstep(.53,.82,u))
		Ink.stroke(c,echo,col[2],8.1*echo_strength,smoothstep(.23,.78,u)*.62,1-.45*break_up,0,-.23)
		Ink.stroke(c,echo,col[3],4.5*echo_strength,.11+.64*break_up,.9,1.5,.4)
		var ring := Ink.arc(Vector2(reach-radius*.68,0),Vector2(radius*.8,radius*1.17),-1.45,1.46)
		Ink.stroke(c,ring,col[3],3.3*echo_strength,.11+.46*break_up,.81,0,.62)
	# 压缩的气团从钟口推出，弧心最先拉薄开孔，弧端沿切线甩脱。
	for i: int in 3:
		var leading := PackedVector2Array()
		var face := PackedVector2Array()
		var light := PackedVector2Array()
		var from: float = [-1.42,-.38,.47][i] + break_up * [.17,.38,.49][i]
		var to: float = [-.38,.47,1.25][i] - break_up * [.63,.29,.13][i]
		for k: int in 22:
			var q := k / 21.0
			var a := lerpf(from,to,q)
			var v := (a+1.42)/2.67
			var n := Vector2(cos(a),sin(a)*.73)
			var weight := pow(maxf(0,sin(PI*v)),.61)
			var crack := Ink.tooth(v,.365,.069,.007) + Ink.tooth(v,.71,.102,.014)
			var pos := Vector2(reach - radius*.76*(1.0-cos(a)),radius*sin(a))
			pos.x += 1.6*sin(a*4+7*u) + 1.66*crack
			var tear := smoothstep(.33,.62,u)
			var notch := minf(1,sin(PI*q)*3.8)
			var width := force*weight*(13.2-4.8*crack+2.1*cos(14*v-6*u))*lerpf(1,maxf(0,notch),tear)
			pos += n.orthogonal()*tear*6.5*cos(PI*q+i*PI)
			var lip := pos + n*width*.22
			var inner := pos - n*width*(.42+.23*sin(7*v+4*u))
			leading.append(lip)
			leading.append(pos - n*width)
			face.append(lip)
			face.append(pos - n*width*(.78-.24*crack))
			light.append(lip)
			light.append(inner)
		Ink.strip(c,col[1],leading)
		Ink.strip(c,col[2],face)
		Ink.strip(c,col[3],light)
	if u < .135: return
	# 弧线断掉以后只有同方向的碎锋，离开声源越远越薄。
	for i: int in 4:
		var a: float = [-1.1,-.34,.62,1.36][i] + .32*u
		var v := clampf((u-.135-.057*i)*1.47,0,1)
		if v <= 0 or v >= 1: continue
		var point := Vector2(reach-radius*.7*(1-cos(a)),radius*sin(a))
		var n := Vector2.from_angle(a)
		var tail := point+n*(21*v-18)
		var edge := Ink.cubic(tail-13*n.orthogonal(),tail+3*n,tail+6*n,tail+15*n.orthogonal(),10)
		Ink.stroke(c,edge,col[2] if i%2==0 else col[3],5*sin(PI*v)*scale,.5*v,1,0,-.58)
