extends RefCounted

## 同层的每束折射从自己的承载点出发。沿实战采样路径织带，末端切线决定棱面朝向。
const Cel = preload("res://scripts/battle/hand_drawn/light_reflect_cel.gd")
const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const NAMES := ["蜜棱", "分虹", "日羽", "折曜"]
const LIFE := 0.51 # 碎晶余韵的战斗秒数
const WHITE := Color("ffffee") # 晶体明面
const HONEY := [Color("ad421e"),Color("ff9424"),Color("ffdf50"),WHITE] # 蜜蜡晶柱
const RAIN := [Color("ff5783"),Color("58dfff"),Color("ffe359"),WHITE] # 分光三原束
const SUN := [Color("e75e36"),Color("ffb126"),Color("fff18a"),WHITE] # 日轮金羽

static var _plume := Ink.shape([
	0,0, 18,-26,36,-8,75,-35, 72,-27,62,-17,52,-12,
	55,-12,59,-13,62,-14, 48,-3,42,-4,30,-4,
	34,-3,41,-2,42,-2, 24,5,17,-4,0,0])
static var _barb := Ink.shape([0,0, 24,-15,39,-10,71,-32,
		51,-9,42,-11,27,-7, 31,-8,33,-7,35,-7, 19,-3,13,-5,0,0])


static func draw(c: CanvasItem, points: PackedVector2Array, progress: float, elapsed: float,
		impact_delay: float, style: int, sequence: int) -> void:
	if style == 3:
		Cel.draw(c, points, progress, elapsed, impact_delay, sequence)
		return
	var t := elapsed-impact_delay
	if points.size()<2 or elapsed<=0 or t>=LIFE: return
	var pal: Array = [HONEY,RAIN,SUN][style]
	var angle := (points[-1]-points[0]).angle()
	var dir := Vector2.from_angle(angle)
	var normal := Vector2(-dir.y,dir.x)
	var grow := smoothstep(0,.076,elapsed)
	var peel := smoothstep(0,.143,t)
	var base := Transform2D(angle,points[-1])
	var path := PackedVector2Array()
	var hand := -1 if sequence%2 else 1
	if peel < .999:
		# 重合点用小拱线折返，首尾仍然锁定同一点。
		var loop := points[0].distance_squared_to(points[-1]) < 4
		for i: int in 49:
			var u := i/48.0
			var jf := u*(points.size()-1)
			var j := mini(floori(jf),points.size()-2)
			var pos := points[j].lerp(points[j+1],jf-j)
			if loop: pos += Vector2(26*sin(TAU*u),-52*sin(PI*u))
			path.append(pos)
		var end := progress*48
		var k := mini(floori(end),47)
		var head := path[k].lerp(path[k+1],end-k)
		var pitch := (path[k+1]-path[k]).angle()
		var weight := grow*(1-peel)
		var start := maxf(0,progress-.8)+peel*.8
		if elapsed < .21:
			var open := 1-pow(1-elapsed/.21,3)
			var scale := grow*(1-smoothstep(.085,.21,elapsed))
			for i: int in 2:
				var ring := Ink.arc(points[0],Vector2(12,38)*open,i*PI-.62+open,i*PI+1.95+open,angle+.28)
				Ink.stroke(c,ring,pal[1],7*scale)
				Ink.stroke(c,ring,WHITE,3*scale,.1,1,-1*scale)
			_gem(c,Transform2D(angle+1.38,Vector2(20,12)*scale,0,points[0]),pal)
		match style:
			0:
				Ink.stroke(c,path,pal[0],15*weight,start,progress,0,.89)
				Ink.stroke(c,path,pal[1],12*weight,start,progress,-1,.87)
				Ink.stroke(c,path,pal[2],7*weight,start,progress,-3,.76)
				Ink.stroke(c,path,WHITE,4*weight,start,progress,-3,.75)
				for i: int in 2:
					var thread := PackedVector2Array()
					for j: int in path.size():
						var phase := 11*j/48.0-6*progress+i*PI
						thread.append(path[j]+normal*(sin(phase)*18*weight))
					Ink.stroke(c,thread,pal[1],6*weight,start,progress,0,.69)
					Ink.stroke(c,thread,WHITE,2*weight,start,progress,-1.3*weight)
				_gem(c, Transform2D(pitch, Vector2(33,14)*weight,0,head),pal)
				Ink.glint(c,head+Vector2.from_angle(pitch)*8,Vector2(46,7)*weight,pitch,WHITE)
			1:
				# 三束从共同的棱角分出，在飞行中再汇回；弧高不受跨排长度影响。
				for i: int in 3:
					var spread := PackedVector2Array()
					for j: int in path.size():
						var r := j/48.0
						spread.append(path[j]+normal*((i-1)*hand*sin(PI*r)*(22+12*sin(5*r+progress*5))))
					Ink.stroke(c,spread,pal[i],9*weight,start,progress,0,.6)
					Ink.stroke(c,spread,WHITE,3*weight,start,progress,1.9*weight,.56)
					var pos := spread[k].lerp(spread[k+1],end-k)
					_gem(c,Transform2D((spread[k+1]-spread[k]).angle(),Vector2(15,7)*weight,0,pos),[pal[i],pal[i],WHITE,WHITE])
				Ink.stroke(c,path,pal[1],3*weight,start,progress,4*weight)
			2:
				Ink.stroke(c,path,pal[1],22*weight,start,progress,0,.76)
				Ink.stroke(c,path,pal[2],14*weight,start,progress,-4*weight,.8)
				Ink.stroke(c,path,WHITE,6*weight,start,progress,-6*weight,.62)
				for i: int in 5:
					var q := progress-.076*i
					if q < .03: continue
					var pos := path[roundi(q*48)]
					var side := -1 if i%2 else 1
					var wing := Transform2D(pitch+PI+side*(.19+.42*sin(6*q)),Vector2(.78-.09*i,side*.73)*weight,0,pos)
					_feather(c,wing,pal)
				_gem(c,Transform2D(pitch,Vector2(22,15)*weight,0,head),pal)
				Ink.glint(c,head,Vector2(31,33)*weight,pitch+.14,WHITE)
	if t >= 0:
		c.draw_set_transform_matrix(base)
		match style:
			0: _cluster(c,t,pal)
			1: _spectrum(c,t,pal)
			2: _sunrise(c,t,pal)
		_splinters(c,t,pal,style)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


# 五个色面共享一个偏心顶点，明暗面随晶片翻转而换宽。
static func _gem(c: CanvasItem, pose: Transform2D, pal: Array) -> void:
	if absf(pose.determinant())<.12: return
	var tip := pose*Vector2(1,0)
	var left := pose*Vector2(-1,.08)
	var a := pose*Vector2(-.25,-1)
	var b := pose*Vector2(.14,-.77)
	var d := pose*Vector2(-.04,1)
	var f := pose*Vector2(-.58,.67)
	var mid := pose*Vector2(-.26,-.12)
	c.draw_colored_polygon(PackedVector2Array([a,b,tip,d,f,left]),pal[0])
	c.draw_colored_polygon(PackedVector2Array([left,a,b,mid]),pal[2])
	c.draw_colored_polygon(PackedVector2Array([mid,b,tip]),WHITE)
	c.draw_colored_polygon(PackedVector2Array([left,mid,f]),pal[1])
	c.draw_colored_polygon(PackedVector2Array([mid,tip,d]),pal[2])
	c.draw_colored_polygon(PackedVector2Array([mid,d,f]),pal[0])


static func _feather(c: CanvasItem, pose: Transform2D, pal: Array) -> void:
	if absf(pose.determinant())<.002: return
	c.draw_colored_polygon(pose*_plume,pal[1])
	c.draw_colored_polygon(pose*_barb,pal[2])
	Ink.stroke(c,pose*Ink.cubic(Vector2.ZERO,Vector2(15,-10),Vector2(43,-4),Vector2(72,-33)),WHITE,3*pose.y.length())


static func _cluster(c: CanvasItem, t: float, pal: Array) -> void:
	# 向前炸开偏斜的晶簇；细尖先伸出，粗晶滞后一拍碎裂。
	for i: int in 7:
		var u := t-.008*(i%3)
		if u<0 or u>=.32: continue
		var angle: float = [-1.58,-.89,.66,1.11,2.59,-2.35,-.15][i]
		var reach: float = [47,79,70,41,51,37,97][i]
		var cut := smoothstep(.064,.32,u)
		var size := (1-pow(1-minf(1,u/.108),3))*(1-cut)
		var mid := Vector2.from_angle(angle)*reach*(.48*size+.89*cut)
		_gem(c,Transform2D(angle+cut*.53,Vector2(reach*.56,8+2*(i%4))*size,0,mid),pal)
	var flash := 1-smoothstep(.023,.161,t)
	Ink.glint(c,Vector2.ZERO,Vector2(89,58)*flash,.17,pal[1])
	Ink.glint(c,Vector2.ZERO,Vector2(79,52)*flash,.17,WHITE)


static func _spectrum(c: CanvasItem, t: float, pal: Array) -> void:
	var spread := 1-pow(1-minf(t/.31,1),3)
	var w := 1-smoothstep(.09,.35,t)
	if w < .005: return
	for i: int in 3:
		var a := 2.094*i-.63 + .76*spread
		var radius := 29+(41+8*sin(4*i))*spread
		var outer := Vector2.from_angle(a)*radius
		var petal := Ink.cubic(Vector2.ZERO,outer.rotated(-1.57)*.7,outer.rotated(-.73)*1.52,outer)
		var next := outer.rotated(2.094)
		Ink.stroke(c,petal,pal[i],18*w,spread*.48,1,0,.72)
		Ink.stroke(c,petal,WHITE,6*w,spread*.48,.98,-3*w,.65)
		var bridge := Ink.cubic(outer,outer*.68,next*.42,next)
		Ink.stroke(c,bridge,pal[i],10*w,.0,1,0,-.69)
		Ink.stroke(c,bridge,WHITE,4*w,.02,.87,-2*w,-.7)
		_gem(c,Transform2D(a+.45,Vector2(18,9)*w,0,outer),pal)
		Ink.glint(c,outer,Vector2(12,25)*w,a,WHITE)
	_gem(c,Transform2D(.7+spread,Vector2(39,24)*w,0,Vector2.ZERO),pal)
	Ink.glint(c,Vector2.ZERO,Vector2(57,38)*w*w,-.27,WHITE)


static func _sunrise(c: CanvasItem, t: float, pal: Array) -> void:
	var open := 1-pow(1-minf(1,t/.23),3.7)
	var drop := smoothstep(.083,.37,t)
	if drop>.998: return
	for side: int in [-1,1]:
		for i: int in 5:
			var angle := side*(.47+open*(.54+.24*i)+.7*drop)
			var pos := Vector2.from_angle(angle)*(7+15*open+drop*29)
			var length := (.54+.65*open)*(1-.115*i)
			_feather(c,Transform2D(angle,Vector2(length,side*1.04)*(1-drop),0,pos),pal)
		var ring := Ink.arc(Vector2.ZERO,Vector2(23,29)*(1+open),side*.18,side*(2.71-drop*1.7),.15)
		Ink.stroke(c,ring,pal[0],9*(1-drop))
		Ink.stroke(c,ring,pal[2],6*(1-drop),.04,1,-2)
		Ink.stroke(c,ring,WHITE,2*(1-drop),.07,.85,-3)
	_gem(c,Transform2D(0,Vector2(51,22)*(1-drop),0,Vector2.ZERO),pal)
	Ink.glint(c,Vector2.ZERO,Vector2(81,31)*(1-drop),.08,WHITE)


static func _splinters(c: CanvasItem, t: float, pal: Array, style: int) -> void:
	for i: int in 18:
		var u := (t-.012*(i%5))/(.29+.17*absf(sin(3.9*i)))
		if u<=0 or u>=1: continue
		var a := i*2.4+.25*sin(3*i)
		var pos := Vector2.from_angle(a)*(32+59*absf(sin(9.7*i)))*(1-pow(1-u,3))
		pos += Vector2((-15 if style==2 else 22)*u*u,18*sin(5*u+i)*u)
		var s := (1-smoothstep(.27,1,u))*minf(1,u*8)
		if i%3==0:
			Ink.glint(c,pos,Vector2(15,7)*s,a+u,WHITE)
		else:
			_gem(c,Transform2D(a+u*4,Vector2(6+6*sin(i)*sin(i),4*absf(cos(7*u+i)))*s,0,pos),pal)
