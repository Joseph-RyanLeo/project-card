extends RefCounted

## 关键词新稿共用笔面，动作路径由各关键词提供。负形切穿所有色层，不用黑色贴片假造孔洞。
const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const Surface = preload("res://scripts/battle/hand_drawn/derived_cel_surface.gd")
const FPS := 30.0 # 按战斗秒逐格换形；暂停、倒拖与倍速不依赖渲染帧率


static func frame(t: float) -> float:
	return floorf(t * FPS) / FPS


static func ribbon(c: CanvasItem, path: PackedVector2Array, p: Array, width: float,
		age: float, core := 1.0, notch := .48) -> void:
	if width < .12 or path.size() < 3: return
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	var end := path.size() - 1
	var tear := smoothstep(.38, .94, age)
	for i: int in end + 1:
		var u := i / float(end)
		var tangent := (path[mini(i+1,end)] - path[maxi(0,i-1)]).normalized()
		var n := Vector2(-tangent.y, tangent.x)
		var belly := pow(maxf(0, sin(PI*u)), .67) * (.48 + .77*u)
		# 弧腹只在一侧咬入，缺口随剥离加深；另一侧保留绷紧的长刃。
		var bite := Ink.tooth(u, .63, .06 + .12*tear, .18) * (.15 + .49*tear)
		var w := width * belly
		a.append(path[i] + n*w*(.65 - bite))
		b.append(path[i] - n*w*(.35 + .12*sin(5*u)))
	var gap := .20 * tear
	Ink.split_band(c, a, b, p[0], notch, gap)
	Ink.split_band(c, a, b, p[1], notch, gap + .008, .05, .87)
	Ink.split_band(c, a, b, p[2], notch, gap + .018, .16 + .06*sin(age*4), .56)
	if core > .02:
		# 热芯只在前段受力处，先退白，再拆开体色。
		var hot := a.duplicate()
		for i: int in hot.size(): hot[i] = hot[i].lerp(b[i], .30)
		Ink.split_band(c, a, hot, Color(p[3], core), notch, gap + .035, .32, .80)


static func curl(at: Vector2, span: Vector2, turn: float, roll := 1.0) -> PackedVector2Array:
	var pose := Transform2D(turn, at)
	var line := Ink.cubic(Vector2(-span.x*.8, span.y*.62), Vector2(span.x*.85, span.y*.63),
		Vector2(span.x*.72,-span.y),Vector2(-span.x*.08,-span.y*.66))
	line.append_array(Ink.cubic(line[-1],Vector2(-span.x*.65,-span.y*.33),
		Vector2(-span.x*.18,span.y*.23),Vector2(span.x*.13*roll,-span.y*.15),16).slice(1))
	return pose * line


static func shards(c: CanvasItem, at: Vector2, direction: Vector2, age: float, p: Array, count := 4, force := 1.0) -> void:
	# 每片沿主笔切线飞出，错开出生与消失；只留两三阶实色，不整层淡出。
	for i: int in count:
		var u := (age - .033*(i%3)) / (.22 + .039*i)
		if u <= 0 or u >= 1: continue
		var v := direction.normalized().rotated((i%3-1)*.43) * (20 + 7*i) * force
		var q := at + v*(u - .27*u*u) + Vector2(0, 6*u*u)
		var len := (5.5 + 2.1*(i%2))*(1-u)*force
		var n := v.orthogonal().normalized()*(1.2 + .4*(i%2))*(1-u)
		c.draw_colored_polygon(PackedVector2Array([q-v.normalized()*len,q+n,q+v.normalized()*len*.35,q-n*.4]),p[2 if i%2 else 1])


static func volume(c: CanvasItem, path: PackedVector2Array, p: Array, width: float, age: float, twist := .0) -> void:
	# 复用既有带厚度截面和深度排序；只提交仍连着的弧段，裂口不会被内面填平。
	if width < .2: return
	var surface := Surface.new(Vector2.ZERO)
	var line := PackedVector3Array()
	var widths := PackedFloat32Array()
	var tear := smoothstep(.38,.96,age)
	for i: int in path.size():
		var u := i/float(path.size()-1)
		if absf(u-.46) < .16*tear:
			if line.size() > 1: surface.tube(line,widths,p,.40,twist,age<.39)
			line = PackedVector3Array()
			widths = PackedFloat32Array()
			continue
		line.append(Vector3(path[i].x,path[i].y,3*sin(u*PI)*sin(twist+u*4)))
		widths.append(width*pow(maxf(0,sin(PI*u)),.8)*(.34+.66*u))
	if line.size() > 1: surface.tube(line,widths,p,.40,twist,age<.39)
	surface.finish()
	surface.paint(c)


static var _cel_triangles := {} # 固定原画只三角化一次，先在局部坐标求解再变换，避免极小收尾的数值退化


static func _cel_polygon(c: CanvasItem, shape: PackedVector2Array, color: Color, pose: Transform2D, fixed := false) -> void:
	if absf(pose.determinant()) < .00001: return
	var triangles: PackedInt32Array
	if fixed and _cel_triangles.has(shape):
		triangles = _cel_triangles[shape]
	else:
		triangles = Geometry2D.triangulate_polygon(shape)
		if fixed: _cel_triangles[shape] = triangles
	if triangles.is_empty():
		push_error("关键词原画出现不可三角化的色块")
		return
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),triangles,pose*shape,PackedColorArray([color]))


static func cel(c: CanvasItem, layers: Array, p: Array, pose: Transform2D, age: float,
		cut := Vector2(0,1), seam := 0.0) -> void:
	# 实色主形逐层重画。后半程以两块半平面切开全色层，再沿切线错开残片。
	var tear := smoothstep(.34,.92,age)
	var n := cut.normalized()
	var along := n.orthogonal()
	for layer: int in layers.size():
		if layer == 3 and age > .32: continue
		var shape: PackedVector2Array = layers[layer]
		if tear < .01:
			_cel_polygon(c,shape,p[layer],pose,true)
			continue
		for sign_value: float in [-1.0,1.0]:
			var at := n*(seam+sign_value*7*tear)
			var clip := PackedVector2Array([at-along*240,at+along*240,at+along*240+n*sign_value*240,at-along*240+n*sign_value*240])
			for piece: PackedVector2Array in Geometry2D.intersect_polygons(shape,clip):
				if piece.size() < 3: continue
				var motion := Transform2D(0,along*sign_value*7*tear+n*sign_value*2*tear)
				_cel_polygon(c,piece,p[layer],pose*motion)
