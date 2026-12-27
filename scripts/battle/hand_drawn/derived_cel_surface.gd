extends RefCounted

## 厚笔触用六边形截面。相邻两环共享顶点，六个侧面各自保留硬边颜色。
const SECTION := [Vector2(-1,0),Vector2(-.54,-1),Vector2(.58,-.65),Vector2(1,0),Vector2(.34,1),Vector2(-.69,.62)]
const STRIDE := 12 # 每环六条边，每边两个不同于相邻面的着色顶点
var origin: Vector2
var axis: Vector2
var normal: Vector2
var _vertices := PackedVector2Array()
var _colors := PackedColorArray()
var _faces := PackedVector3Array() # 按深度、首顶点、网点色编号排序，相同深度的两片三角形保持相邻
var _shades := PackedColorArray()
var _glows: Array = []
var _indices := PackedInt32Array()
var _particles := PackedVector2Array()
var _tints := PackedColorArray()

func _init(at: Vector2, direction: Vector2 = Vector2.RIGHT) -> void:
	origin = at
	axis = direction.normalized()
	if axis.is_zero_approx(): axis = Vector2.RIGHT
	normal = Vector2(-axis.y,axis.x)


func tube(line: PackedVector3Array, widths: PackedFloat32Array, colors: Array, thick: float, twist := 0.0, shine := true) -> void:
	if line.size() < 2: return
	var first := _vertices.size()
	_vertices.resize(first + STRIDE * line.size())
	_colors.resize(_vertices.size())
	var palette := PackedColorArray([colors[0],colors[0],colors[1],colors[2],colors[3 if shine else 2],colors[1]])
	_shades.append(colors[1])
	var depths := PackedFloat64Array()
	depths.resize(line.size() * 6)
	var glow := PackedVector2Array()
	var peak := 0.0
	for i: int in line.size():
		var u := float(i)/float(line.size()-1)
		var tangent := (line[mini(i+1,line.size()-1)]-line[maxi(0,i-1)]).normalized()
		var across := Vector3(-tangent.y,tangent.x,0).normalized()
		if across.length_squared()<.01: across = Vector3(0,1,0)
		var up := tangent.cross(across).normalized()
		var turn := twist + .43*sin(u*5.9+twist)
		var wide := across*cos(turn)+up*sin(turn)
		var high := -across*sin(turn)+up*cos(turn)
		var width := widths[i]
		var thickness := thick*sqrt(maxf(.0,width))
		peak = maxf(peak,width)
		var center := line[i]
		glow.append(origin + axis*center.x + normal*center.y - Vector2(0,center.z*.68))
		var ring := first + i*STRIDE
		# 每个截面点只投影一次，向左右两面各写入一次位置。共边不做颜色插值。
		for j: int in 6:
			var v: Vector2 = SECTION[j]
			var p := center + wide*v.x*width + high*v.y*thickness
			var x := axis*p.x
			var y := normal*p.y
			var screen := origin + x + y - Vector2(0,p.z*.68)
			depths[i*6+j] = (x+y).y*.55+p.z
			var a := ring + j*2
			_vertices[a] = screen
			_vertices[ring + (j*2+11)%STRIDE] = screen
			_colors[a] = palette[j]
			_colors[a+1] = palette[j]
	for i: int in line.size()-1:
		for j: int in 6:
			var a := i*6+j
			var b := i*6+(j+1)%6
			var z := (depths[a]+depths[a+6]+depths[b+6]+depths[b])*.25
			_faces.append(Vector3(z, first + a*2, _shades.size() if j==3 and i%3==0 else 0))
	_glows.append([glow,colors[2],peak])


func paint(c: CanvasItem) -> void:
	for glow: Array in _glows:
		if glow[2]<.4: continue
		var color: Color = glow[1]
		color.a=.04*clampf(glow[2]/4.0,0,1)
		c.draw_polyline(glow[0],color,maxf(1,glow[2]*1.6),true)
	if not _indices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), _indices, _vertices, _colors)
	for i: int in _particles.size():
		c.draw_rect(Rect2(_particles[i],Vector2(2,2)),_tints[i])


# 笔面的排序和三角形剖分不访问场景树。完成后主线程仅按原顺序提交绘制。
func finish() -> void:
	if _faces.is_empty(): return
	# 用引擎原生排序代替每个三角形的脚本比较回调。只交换索引，不搬移笔面。
	_faces.sort()
	for face: Vector3 in _faces:
		var a := int(face.y)
		var b := a+STRIDE
		var diagonal := _vertices[b+1]-_vertices[a]
		if absf((_vertices[b]-_vertices[a]).cross(diagonal)) > .001:
			_indices.append(a)
			_indices.append(b)
			_indices.append(b+1)
			if face.z > 0: _dot(a, b, b+1, _shades[int(face.z)-1])
		if absf(diagonal.cross(_vertices[a+1]-_vertices[a])) > .001:
			_indices.append(a)
			_indices.append(b+1)
			_indices.append(a+1)
			if face.z > 0: _dot(a, b+1, a+1, _shades[int(face.z)-1])


func _dot(a: int, b: int, d: int, dark: Color) -> void:
	# 网点紧随自身笔面，仍被更近的面遮挡。只在通过覆盖率筛选后才建多边形。
	var point := ((_vertices[a]+_vertices[b]+_vertices[d])/3.0).snapped(Vector2(2,2))
	var ix := int(floor(point.x/2.0))
	var iy := int(floor(point.y/2.0))
	var inner := 2*((ix&1)^(iy&1))+(iy&1)
	var outer := 2*(((ix>>1)&1)^((iy>>1)&1))+((iy>>1)&1)
	var threshold := (float(4*inner+outer)+.5)/16.0
	var coverage := clampf((.22-threshold)*16.0+.5,0,1)
	if coverage<=0: return
	var polygon := PackedVector2Array([_vertices[a],_vertices[b],_vertices[d]])
	for corner: Vector2 in [Vector2.ZERO,Vector2(2,0),Vector2(0,2),Vector2(2,2)]:
		if not Geometry2D.is_point_in_polygon(point+corner,polygon): return
	var shade := _colors[a].lerp(dark,.68*coverage)
	var start := _vertices.size()
	_vertices.append_array(PackedVector2Array([point,point+Vector2(2,0),point+Vector2(2,2),point+Vector2(0,2)]))
	for i: int in 4: _colors.append(shade)
	for i: int in [0,1,2,0,2,3]: _indices.append(start+i)


static func sample(points: PackedVector2Array, u: float) -> Vector2:
	var index := clampf(u,0,1)*(points.size()-1)
	var i := mini(int(index),points.size()-2)
	return points[i].lerp(points[i+1],index-i)


func add_flecks(at: Vector2, age: float, palette: Array, count := 5) -> void:
	for i: int in count:
		var t := age-.017*(i%3)
		var life := .18+.026*i
		if t<=0 or t>=life: continue
		var a := i*2.39+.7
		var v := Vector2(cos(a),sin(a)*.65)*(65+13*i)
		var p := (at+v*t+Vector2(0,45*t*t)).snapped(Vector2(2,2))
		_particles.append(p)
		_tints.append(palette[2 if i%2 else 1])
