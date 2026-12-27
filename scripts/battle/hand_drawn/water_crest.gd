extends RefCounted

const Cel = preload("res://scripts/battle/hand_drawn/water_crest_cel.gd")
const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const NAMES := ["裂潮", "坠雨", "洄澜", "卷礁"]
const LIFE := 0.54 # 命中后最后一圈涟漪消失的战斗秒数
const G := 1460.0 # 水花落回的加速度，逻辑像素每战斗秒平方
const DARK := Color("124089") # 背光的水底
const BLUE := Color("008fe3") # 水体中层
const JADE := Color("4ff3f6") # 透光的薄片
const WHITE := Color("f3ffff") # 浪尖的碎白

static var _bead := Ink.shape([-1.9,.33, -.58,.08,-.57,-1,.23,-1,
	1.31,-1,1.26,.81,.28,.92, -.32,1,-.8,.43,-1.9,.33], 6)
static var _shine := Ink.shape([-.62,-.26, -.02,-1.19,.88,-.7,.64,-.32,
	.44,.05,.1,-.47,-.62,-.26], 5)


static func draw(c: CanvasItem, points: PackedVector2Array, progress: float, elapsed: float,
		impact_delay: float, style: int, sequence: int) -> void:
	if style == 3:
		Cel.draw(c, points, progress, elapsed, impact_delay, sequence)
		return
	var age := elapsed - impact_delay
	if points.size() < 2 or age >= LIFE or elapsed < 0.0:
		return
	var path := points[-1] - points[0]
	var axis := path.normalized() if path.length_squared() > 0.01 else Vector2.RIGHT
	var side := -1.0 if axis.x < 0.0 else 1.0
	var normal := Vector2(-axis.y, axis.x) * side
	var phase := 1.27 * side + 2.3 * (sequence % 7)
	var p := clampf(progress, 0.0, 1.0) if age < 0.0 else 1.0
	c.draw_set_transform_matrix(Transform2D(axis, normal, points[-1]))
	match style:
		0: _surge(c, path.length(), p, age, phase, side)
		1: _plunge(c, path.length(), p, age, phase, side)
		2: _eddy(c, path.length(), p, age, phase, side)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


# 水流的两侧边缘有不同的剪切和厚薄。肚腹偏向前缘，在末端挤出圆头。
static func _water(c: CanvasItem, line: PackedVector2Array, width: float, seed: float) -> void:
	if width < 0.4: return
	var edge := PackedVector2Array()
	var body := PackedVector2Array()
	var film := PackedVector2Array()
	var rim := PackedVector2Array()
	var last := line.size() - 1
	for i: int in line.size():
		var t := float(i) / last
		var tangent := (line[mini(i + 1,last)] - line[maxi(0,i - 1)]).normalized()
		var n := Vector2(-tangent.y, tangent.x)
		var a := width * pow(maxf(0.0, sin(PI*t)), 0.48) * (0.19 + t*t)
		var top := line[i] - n * a * (1.0 + 0.21 * sin(t*18.0 + seed))
		var low := line[i] + n * a * (1.0 + 0.16 * sin(t*22.0 - seed))
		edge.append(top)
		edge.append(low)
		body.append(top)
		body.append(top.lerp(low, 0.84 + 0.11*sin(t*11.0 + seed)))
		film.append(top)
		film.append(top.lerp(low, 0.33 + 0.18*cos(t*16.0 - seed) + 0.08*sin(t*33.0)))
		rim.append(top)
	Ink.strip(c, DARK, edge)
	Ink.strip(c, BLUE, body)
	Ink.strip(c, JADE, film)
	Ink.stroke(c, rim, WHITE, width*.16, .54, .995, .1, .38)
	Ink.stroke(c, rim, WHITE, width*.08, .18, .47)
	Ink.stroke(c, line, JADE, width*.082, .22, .79, width*.19, -.25)


static func _drop(c: CanvasItem, at: Vector2, velocity: Vector2, r: float) -> void:
	if r < .32: return
	var scale := Vector2(r * clampf(.87 + velocity.length()*.0017,.92,1.66),r)
	var pose := Transform2D(velocity.angle(),scale,0.0,at)
	if r > 2.5:
		c.draw_colored_polygon(pose * _bead, BLUE)
		pose = pose.scaled_local(Vector2(.91,.78)).translated_local(Vector2(.03,-.25))
	c.draw_colored_polygon(pose * _bead, JADE if r > 1.45 else WHITE)
	if r > 1.45: c.draw_colored_polygon(pose * _shine, WHITE)


# 水丝先连成片，随后从根部抽走。最厚的一滴从头顶分离，保持抛出时的速度。
static func _throw(c: CanvasItem, start: Vector2, speed: Vector2, t: float, life: float, size: float) -> void:
	if t <= 0.0 or t >= life: return
	var v := speed + Vector2.DOWN * G * t
	var head := start + (speed+v)*(.5*t)
	var u := t/life
	var w := size * smoothstep(0.0,.09,u) * (1.0 - smoothstep(.52,1.0,u))
	if size > 2.8 and u < .59:
		var s := t * smoothstep(.06,.59,u)
		var tail := start + speed*s + Vector2.DOWN*(.5*G*s*s)
		var arc := Ink.cubic(tail, tail + (speed + Vector2.DOWN*G*s)*(t-s)/3.0, head-v*(t-s)/3.0,head,18)
		Ink.stroke(c,arc,BLUE,w*1.56*(1.0-smoothstep(.24,.59,u)),0,1,0,-.55)
		Ink.stroke(c,arc,JADE,w*.78*(1.0-smoothstep(.22,.59,u)),0,1,-w*.28)
		Ink.stroke(c,arc,WHITE,w*.32,.45,1,-w*.36)
	_drop(c,head,v,w)


# 整个裂潮画在棋盘平面上。局部 +X 从受刀的牌指向邻牌，顶点按实际射程走，
# 两翼沿原处回勾。命中时前沿继续摊开，水从内缘撕开，最后只剩水线与离散的小滴。
static func _surge(c: CanvasItem, span: float, p: float, age: float, phase: float, side: float) -> void:
	var travel := p*span
	var spill := 1.0-pow(1.0-clampf(age/.146,0,1),2.45)
	var clear := smoothstep(.0,.088,age)
	var open := smoothstep(.0,.15,p)*(1.0-clear)
	var radius := minf(43.0+4.0*sin(PI*p),travel+4.0)
	if open>.005 and radius>2.0:
		var reach := Vector2(travel-span+16*spill,0)
		var center := reach - Vector2(radius,0)
		var angle := .192*sin(phase+4.2*p)
		var arc := 1.56+.35*p-.52*clear+.13*sin(phase)
		var power := minf(radius*.59,19.0)*open
		_comb(c,center,radius,angle-arc,angle+arc,power,phase,4*p+spill,clear)
		# 边缘先卷成一枚小钩，再拉断。上下两股的滞后量不同。
		for i: int in 2:
			var sign_y := -1.0 if i==0 else 1.0
			var lag := .5+.5*sin(phase+i*3.1+p*4.5)
			var a := sign_y*(1.6-.52*lag)+angle
			var v := Vector2.from_angle(a)
			var tangent := v.orthogonal()*sign_y
			var tip := center+v*radius*.82
			var hook := Ink.cubic(tip+tangent*radius*.57,tip-tangent*radius*.33,
					tip-(tangent*.37+v*.59)*radius,tip-(v*.38-tangent*.06)*radius,22)
			Ink.stroke(c,hook,BLUE,power*(.46+.3*lag),.0,.99)
			Ink.stroke(c,hook,JADE,power*.39,.16,.94,-sign_y*power*.16)
			Ink.stroke(c,hook,WHITE,power*.13,.29,.73,-sign_y*power*.28)
			var bead := center+v.rotated(.22*sign_y)*(radius+9*lag)
			_drop(c,bead,v*170,open*(1.4+2*lag))
	if age<0.0: return
	var tear := smoothstep(.078,.331,age)
	var r := 5.0+34.0*spill+15.0*tear
	var origin := Vector2(spill*7,0)
	_spray(c,origin,r,age,phase)
	if tear<1.0:
		# 近侧大浪先咬开两道口子，折回去的水舌从后边追上，留出有厚薄的空心。
		var seam := .53*sin(phase)+side*(.13+.17*spill)
		var full := minf(20,r*.74)*(1.0-tear)
		_comb(c,origin,r,seam-1.97+tear*.31,seam+1.83-tear*.12,full,phase,spill+tear*2.1,tear)
		_comb(c,origin,r*.93,seam+1.79+tear*.36,seam+4.38-tear*.55,full*.72,phase+2,spill-1.5,tear)
	# 回波在牌面上小幅压扁，近乎圆形。前一圈疏散后，落点在四周激起细碎水线。
	for i: int in 3:
		var u := (age-.096-.062*i)/(.32+.05*i)
		if u<=0 or u>=1: continue
		var size := (58-11*i)*(1.0-pow(1-u,2.2))
		var start := phase+i*2.1+.46*u
		var wave := Ink.arc(origin,Vector2(size,size*.91),start,start+TAU-.31)
		var w := sin(PI*pow(u,.66))*(5.7-i*1.2)
		Ink.stroke(c,wave,BLUE,w,.03,.54-.23*u)
		Ink.stroke(c,wave,JADE,w*.69,.06,.63-.33*u,-w*.32)
		Ink.stroke(c,wave,WHITE,w*.34,.14,.51-.19*u,-w*.52)
		Ink.stroke(c,wave,JADE,w*.78,.59+.19*u,.99)
		Ink.stroke(c,wave,WHITE,w*.37,.61+.18*u,.83,-w*.16)


# 俯视浪冠的四层断面共用两条边。浪舌拉长后，薄膜两面各退一截，露出底下的卡图。
static func _comb(c: CanvasItem, center: Vector2, radius: float, a: float, b: float,
		width: float, phase: float, flow: float, tear: float) -> void:
	var bottom := PackedVector2Array()
	var middle := PackedVector2Array()
	var film := PackedVector2Array()
	var foam := PackedVector2Array()
	var lip := PackedVector2Array()
	var count := ceili((b-a)*26)
	for i: int in count+1:
		var u := float(i)/count
		var angle := lerpf(a,b,u)
		var dir := Vector2(cos(angle),sin(angle)*.917)
		var drag := .053*sin(phase+flow*1.27)
		var head := Ink.tooth(u,.24+drag,.107,.04) + .86*Ink.tooth(u,.56-drag,.08,.125) + .6*Ink.tooth(u,.81+drag,.062,.028)
		var pocket := Ink.tooth(u,.36+drag,.06,.113)+Ink.tooth(u,.69-drag,.033,.079)
		var break_up := maxf(0.0,1.0-tear*(pocket*3.28+1.14*Ink.tooth(u,.16,.08,.032)))
		var depth := width*pow(maxf(0.0,sin(PI*u)),.52)*break_up
		var edge := center+dir*(radius+depth*(.36*head-.17*pocket+.091*sin(16*u+flow+phase)))
		var grow := dir*depth
		var bend := dir.orthogonal()*depth*(.22*head-.09*pocket)*cos(flow*.55+phase)
		var inner := edge-grow*(.95+.21*head+.163*sin(18*u+phase+flow))
		var rim := edge+bend
		var wisp := .45+.19*cos(14*u-phase+flow)+.16*head-.22*Ink.tooth(u,.46,.06,.014)
		var shine := .09+.17*head+.083*cos(33*u-flow)-.28*pocket
		# 同一条浪的水底、薄膜和浪尖分别退缩，不用透明渐变。
		bottom.append(inner)
		bottom.append(inner.lerp(rim,.33))
		middle.append(inner.lerp(rim,.148+.067*cos(u*23+phase)))
		middle.append(inner.lerp(rim,minf(1.0,1.08-wisp*.52)))
		film.append(inner.lerp(rim,1.0-wisp))
		film.append(rim)
		foam.append(rim)
		foam.append(rim.lerp(inner,maxf(0,shine)))
		lip.append(inner.lerp(rim,.24))
	Ink.strip(c,DARK,bottom)
	Ink.strip(c,BLUE,middle)
	Ink.strip(c,JADE,film)
	Ink.strip(c,WHITE,foam)
	Ink.stroke(c,lip,JADE,width*.092,.08,.36)
	Ink.stroke(c,lip,WHITE,width*.065,.56,.72)


# 长短不同的水舌向牌面四周伸展。圆头领先，细腰与水面断开后，尖端收成一滴。
static func _spray(c: CanvasItem, center: Vector2, radius: float, age: float, phase: float) -> void:
	for i: int in 14:
		var angle := phase*.36+i*2.397
		var u := (age-.01*(i%5))/(.32+.034*(i%6))
		if u<=0 or u>=1: continue
		var axis := Vector2(cos(angle),sin(angle)*.91)
		var bend := axis.orthogonal()*sin(angle*3.7)
		var drift := 1.0-pow(1.0-u,4.6 if i<5 else 2.9)
		var dist := 52+10*sin(angle*2.3)+(17 if i<5 else 9)
		var head := center+axis*(10+dist*drift)+bend*14*drift*drift
		var w := smoothstep(0,.135,u)*(1.0-smoothstep(.39,1.0,u))
		if i<5:
			# 前五股形成有轻重之分的大浪，流速和弯曲决定断口的朝向。
			var cut := smoothstep(.25,.54,u)
			var base := center+axis*(radius*.72)
			if cut<1 and (head-base).dot(axis)>1:
				var neck := base.lerp(head,cut)
				var thick := minf(9.8+1.7*cos(angle*2.3),neck.distance_to(head)*.7)*w*(1-cut)
				var arc := Ink.cubic(neck,neck.lerp(head,.32)-bend*10*w*(1-cut),
					head.lerp(neck,.32)-bend*8*w*(1-cut),head,22)
				_tongue(c,arc,thick,cut)
			var off := axis*10 + axis.orthogonal()*(10+7*sin(angle))
			_drop(c,head+off*drift,axis*161,w*(1.57+.68*sin(angle)))
			w *= 3.21 * smoothstep(.14,.37,u)
		else: w *= 1.52+i%3*.64
		_drop(c,head,(axis+bend*.34)*262*(1-u),w)


static func _tongue(c: CanvasItem, arc: PackedVector2Array, width: float, cut: float) -> void:
	var blue := PackedVector2Array()
	var film := PackedVector2Array()
	var light := PackedVector2Array()
	var highlight := PackedVector2Array()
	for j: int in arc.size():
		var u := j/float(arc.size()-1)
		var dir := (arc[mini(j+1,arc.size()-1)]-arc[maxi(0,j-1)]).normalized()
		var bulb := .34*Ink.tooth(u,.85,.21,.15)
		var pinch := smoothstep(.03,.32,cut)*(1-smoothstep(.0,.26,u))
		var weight := (1-pinch)*sqrt(1.0-u*u)*(1.0-.69*u+bulb)
		var v := dir.orthogonal()*width*weight
		var p := arc[j]
		var hole := Ink.tooth(u,.45,.24,.18)*(1-cut)*.42
		var edge := p+v*(.02-.74*smoothstep(.12,.9,u))
		blue.append(p-v)
		blue.append(edge)
		film.append(edge+v*hole)
		film.append(p+v)
		light.append(p+v*(1.0-smoothstep(.28,.89,u)))
		light.append(p+v)
		highlight.append(p-v*.56)
	Ink.strip(c,BLUE,blue)
	Ink.strip(c,JADE,film)
	Ink.strip(c,WHITE,light)
	Ink.stroke(c,highlight,JADE,width*.18,.1,.5)


static func _plunge(c: CanvasItem, span: float, p: float, age: float, phase: float, side: float) -> void:
	# 抛物线在顶点短暂停留，下砸时由一枚重水滴拉成几段珠链。
	var y := 43.0 + 12.0*side + 4.0*cos(phase)
	var arc := Ink.cubic(Vector2(-span,0),Vector2(-span*.76,-y*1.33),Vector2(-span*.16,-y*1.33),Vector2.ZERO,72)
	var drain := smoothstep(0.0,.084,age)
	var weight := smoothstep(.0,.19,p)*(1.0-drain)
	if weight > .01:
		var index := clampi(floori(p*72.0),1,71)
		var head := arc[index].lerp(arc[index+1],p*72.0-index)
		var dir := (arc[index+1]-arc[index-1]).normalized()
		var lo := maxi(0,index-41)
		var tail := roundi(lerpf(lo,index-1,drain))
		Ink.stroke(c,arc,BLUE,7*weight,tail/72.0,p)
		Ink.stroke(c,arc,JADE,3.4*weight,tail/72.0,p,-1.7*weight,.5)
		for i: int in 8:
			var j := index - 6 - i*5
			if j <= tail: break
			var off := (head-arc[j]).orthogonal().normalized()
			var at := arc[j] + off * (10*sin(i*3.86 + 7*p + phase))
			_drop(c,at,(arc[j]-arc[j-1])*86.0,(5.0-i*.54)*weight)
		var r := weight * (13.0 + 3.0*sin(p*PI))
		_drop(c,head-dir*r*.75,dir*minf(359.0, 30.0+385.0*absf(p*2.0-1.0)),r)
		Ink.stroke(c,Ink.arc(head-dir*r*.75,Vector2(r*.93,r*.61),.04,2.2,dir.angle()),WHITE,1.56*weight)
	if age < 0.0: return
	_ripple(c,Vector2.ZERO,age,.43,67,-.07*side)
	_ripple(c,Vector2(2,2),age-.19,.35,39,.03)
	# 先横向压出凹陷的水冠，再从中空处反弹细长水柱。
	for i: int in 2:
		var sign_x := -1.0 if i == 0 else 1.0
		var t := age - i*.016
		if t < 0.0 or t > .414: continue
		var open := 1.0 - pow(1.0-minf(1,t/.21),3.0)
		var fold := smoothstep(.095,.30,t)
		var x := sign_x*(6+(37-6*side*sign_x)*open)
		var h := (26+12*side*sign_x)*sin(PI*pow(minf(1.0,t/.3),.64))
		var crest := Ink.cubic(Vector2(0,3),Vector2(x*.6,12),Vector2(x*.45,-h*1.56),Vector2(x,-h*.8+11*fold))
		_water(c,crest,(1.0-fold)*14.0,phase+open*6)
		for j: int in 6:
			var vel := Vector2(sign_x*(93+23*j),-335+47*j+51*cos(phase+j))
			_throw(c,Vector2(7*sign_x,1),vel,t-.008*j,.26+.017*(6-j),4.28 if j%3 == 0 else 2.24)
	var k := clampf((age-.067)/.35,0.0,1.0)
	if age < .25:
		var lift := sin(PI*pow(age/.25,.67))
		var bottom := PackedVector2Array()
		for j: int in 33:
			var u := j/32.0
			var amp := 1.0+sin(phase+u*14+age*16)*.5 + cos(u*28+phase)*.24
			var foot := Vector2((u-.5)*(32+age*209),sin(PI*u)*10)
			bottom.append(foot)
			bottom.append(foot+Vector2((u-.5)*23,-14*amp)*lift)
		Ink.strip(c,BLUE,bottom)
		for j: int in range(0,bottom.size(),2):
			bottom[j] = bottom[j].lerp(bottom[j+1],.38)
		Ink.strip(c,JADE,bottom)
		var rim := PackedVector2Array()
		for j: int in range(1,bottom.size(),2): rim.append(bottom[j])
		Ink.stroke(c,rim,WHITE,3.6*lift,.04,.59)
		Ink.stroke(c,rim,WHITE,2.2*lift,.63,1.0)
	if k > 0 and k < 1:
		var h := (1.0-k)*sin(PI*k)*91.0
		var shift := side*11.0*sin(PI*k)
		var spout := Ink.cubic(Vector2(-4,4),Vector2(11,1),Vector2(-shift,-h*.56),Vector2(shift,-h))
		_water(c,spout,12*sin(PI*pow(k,.68)),phase+9*k)
	_throw(c,Vector2(side*3,-22),Vector2(side*42,-235),age-.144,.38,5.65)
	_throw(c,Vector2(-4,-9),Vector2(-side*55,-198),age-.16,.34,2.74)


static func _ripple(c: CanvasItem, origin: Vector2, t: float, life: float, radius: float, tilt: float) -> void:
	if t <= 0 or t >= life: return
	var u := 1.0 - pow(1.0-t/life,2.0)
	var r := Vector2(radius,radius*.23) * u
	var w := sin(PI*pow(u,.57))
	var wave := Ink.arc(origin,r,.12,5.98,tilt)
	Ink.stroke(c,wave,BLUE,6.8*w,0,.53,0,.2)
	Ink.stroke(c,wave,JADE,4.2*w,.03,.48,-.7)
	Ink.stroke(c,wave,WHITE,2.1*w,.085,.39,-1.6)
	Ink.stroke(c,wave,JADE,3.4*w,.56,.98)
	Ink.stroke(c,wave,WHITE,1.6*w,.67,.84)


static func _eddy(c: CanvasItem, span: float, p: float, age: float, phase: float, side: float) -> void:
	var snap := 1.0 - pow(1.0-clampf(age/.24,0,1),3.0)
	var open := smoothstep(0.0,.51,p)
	var center := Vector2(span*(p-1),sin(PI*p)*(-10*side + 9*cos(phase)))
	var spin := phase + 5.8*p + 2.9*snap
	var peel := smoothstep(.086,.37,age)
	if peel < .995 and p > 0:
		# 后股拧成细绳，前股卷出有空腔的螺旋。碰撞后内圈停下，外圈切向脱离。
		if age < .095:
			var tail := Vector2(maxf(-span,center.x-83),0)
			var stream := Ink.cubic(tail,tail+Vector2(32,36*side),center+Vector2(-44,-46*side),center,48)
			_water(c,stream,10*open*(1.0-smoothstep(.0,.095,age)),phase-8*p)
		for j: int in 2:
			var flow := PackedVector2Array()
			var count := 64
			for i: int in count+1:
				var s := i / float(count)
				var u := lerpf(.75*peel,1.0,s)
				var a := spin + u*(5.14-2.2*peel-.79*j) + j*(3.55+.32*cos(spin))
				var r := (7+u*(21+25*snap)+3*sin(a*2+phase)+u*3*cos(a*3-spin))*open
				var pos := Vector2(cos(a)*r,sin(a)*r*(1.0+.19*side))
				flow.append(center + pos.rotated(-.35) + Vector2(9*snap,22*peel))
			_water(c,flow,open*(18.0-6*j)*(1.0-peel),phase+j*3+snap*7)
			_drop(c,flow[-1],(flow[-1]-flow[-2])*59,(5.6-1.5*j)*open*(1.0-peel))
			Ink.stroke(c,flow,WHITE,open*1.84*(1.0-peel),.46,.86,4.8)
	for j: int in 7:
			var u := fmod(.172*j+p*1.2+snap*.48,1.0)
			var a := spin+float(j)*2.39-u*2.9
			var at := center + Vector2.from_angle(a)*open*(22+u*26+27*snap)
			_drop(c,at,Vector2.from_angle(a+1.08)*264,open*(1.0-peel)*sin(u*PI)*(2.28+j%3))
	if age < 0.0: return
	for i: int in 15:
		var a := phase+i*2.398
		var at := Vector2.from_angle(a)*(19+9*sin(a*3))
		var v := at.normalized().rotated(1.12)*(130+51*cos(4*a)) + Vector2(28,-132)
		_throw(c,at,v,age-.035-.013*(i%6),.29+.025*(i%7),4.3 if i%4==0 else (1.4+.54*(i%3)))
