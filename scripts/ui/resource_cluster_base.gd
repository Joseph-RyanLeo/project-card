extends RefCounted

## 只合并一张资源卡的六角格。先在整数格点消去双向边，再沿唯一的外轮廓扫出包边。
const Layout := preload("res://scripts/data/resource_hex_layout.gd")
const PIXELS_PER_METER := 100.0 # 三维资源模型及抽屉共用的米制换算
const CELL := Vector2(35, 32) # 保持棋盘上原有的可见尺寸
const TOP := 4.0 # 上表面与 GLB 的 Motif 原点齐平，单位为设计像素
# 27 像素列距的蜂窝在 ±18、±9 才能共边。只把露在外面的尖角收回半个像素。
const CORNERS := [
	Vector2i(-9, -16), Vector2i(9, -16), Vector2i(18, 0),
	Vector2i(9, 16), Vector2i(-9, 16), Vector2i(-18, 0),
]
# 与单格 Base 同一剖面。每道环分别给出向内收进的像素、高度和侧面涂色。
const RINGS := [
	[1.10, 0.00, "31212a"], [0.34, 0.48, "553030"], [0.29, 1.25, "945337"],
	[0.56, 1.56, "382536"], [0.00, 2.71, "946041"], [0.00, 3.21, "c0894c"],
	[0.77, 3.95, "efbe71"], [1.49, TOP, "cc8b42"], [2.06, 3.67, "724036"],
	[2.76, 3.67, "292234"], [3.46, TOP, "485061"],
]


static func bounds(shape: Array[Vector2i]) -> Rect2:
	var rect := Rect2(Layout.center(shape[0]), Vector2.ZERO)
	for cell in shape:
		rect = rect.expand(Layout.center(cell))
	return Rect2(rect.position - CELL * 0.5, rect.size + CELL)


static func outline(shape: Array[Vector2i]) -> PackedVector2Array:
	# 外缘上的每个顶点只有一个后继。最多五格，不可能围出内孔。
	var edges := {}
	for cell in shape:
		var center := Vector2i(Layout.center(cell))
		for i in 6:
			var a: Vector2i = center + CORNERS[i]
			var b: Vector2i = center + CORNERS[(i + 1) % 6]
			if not edges.erase([b, a]):
				edges[[a, b]] = true
	var next := {}
	for edge: Array in edges:
		next[edge[0]] = edge[1]
	var points := PackedVector2Array()
	var point: Vector2i = next.keys()[0]
	for i in next.size():
		points.append(point)
		point = next[point]
	return points


static func _vertex(point: Vector2, height: float) -> Vector3:
	return Vector3(point.x, height, point.y) / PIXELS_PER_METER


static func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	# Godot 以顺时针为正面。环带逐面使用硬法线，浅槽边也能吃到侧光。
	surface.set_normal((c - a).cross(b - a).normalized())
	for v: Vector3 in [a, b, c, a, c, d]:
		surface.add_vertex(v)


static func build(shape: Array[Vector2i], material: Material) -> ArrayMesh:
	var center := bounds(shape).get_center()
	var loop := outline(shape)
	var rims := {}
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	for i in loop.size():
		var point := loop[i]
		var left := point.direction_to(loop[i - 1]).orthogonal()
		var right := loop[(i + 1) % loop.size()].direction_to(point).orthogonal()
		var inset := (left + right) / (1.0 + left.dot(right))
		var local := point - center + Vector2(inset.normalized().x * 0.5, 0)
		var rim := PackedVector3Array()
		for ring: Array in RINGS:
			rim.append(_vertex(local + inset * float(ring[0]), ring[1]))
		rims[point] = rim
	for i in loop.size():
		var prev: PackedVector3Array = rims[loop[i - 1]]
		var curr: PackedVector3Array = rims[loop[i]]
		for k in range(1, RINGS.size()):
			surface.set_color(Color(RINGS[k][2]).srgb_to_linear())
			_quad(surface, prev[k - 1], curr[k - 1], curr[k], prev[k])
	# 共边只作内部三角剖分，顶面连成一片。仅整件外侧有包边和深色阴线。
	surface.set_color(Color("33384b").srgb_to_linear())
	for level in [-1, 0]:
		var polygon := PackedVector2Array()
		for point in loop:
			var p: Vector3 = rims[point][level]
			polygon.append(Vector2(p.x,p.z))
		var triangles := Geometry2D.triangulate_polygon(polygon)
		surface.set_normal(Vector3.UP if level == -1 else Vector3.DOWN)
		if level == 0:
			surface.set_color(Color("31212a").srgb_to_linear())
			triangles.reverse()
		for index in triangles: surface.add_vertex(rims[loop[index]][level])
	surface.index()
	return surface.commit()
