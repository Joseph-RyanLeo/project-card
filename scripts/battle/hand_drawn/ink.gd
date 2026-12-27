extends RefCounted

## 路径由一个起点和多段三次贝塞尔曲线组成，每段依次写两个控制点和终点。
## 固定图形由画稿的静态变量只展开一次，逐帧只需移动、旋转或改变比例。
static func shape(path: PackedFloat32Array, steps: int = 0) -> PackedVector2Array:
	var points := PackedVector2Array([Vector2(path[0], path[1])])
	for i: int in range(2, path.size(), 6):
		var start := points[-1]
		var a := Vector2(path[i], path[i + 1])
		var b := Vector2(path[i + 2], path[i + 3])
		var end := Vector2(path[i + 4], path[i + 5])
		var count := steps
		if count == 0:
			var length := start.distance_to(a) + a.distance_to(b) + b.distance_to(end)
			count = clampi(ceili(length * 0.36), 3, 28) # 长弧密采样，短小金属折边保留尖角
		for j: int in range(1, count + 1):
			points.append(start.bezier_interpolate(a, b, end, float(j) / count))
	if points[-1].is_equal_approx(points[0]):
		points.resize(points.size() - 1)
	return points


## 笔触由两条边逐段缝成三角形。卷浪、布带在回折处允许自交，避免用整块多边形填平负形。
static var _indices := {}

static func strip(c: CanvasItem, color: Color, pairs: PackedVector2Array) -> void:
	graded_strip(c, pairs, PackedColorArray([color]))


## 两岸可用不同的颜色、透明度。与实色条带共用相同的三角索引。
static func graded_strip(c: CanvasItem, pairs: PackedVector2Array, colors: PackedColorArray) -> void:
	var n := pairs.size()
	if n < 4: return
	if not _indices.has(n):
		var triangles := PackedInt32Array()
		for i: int in range(0, n - 2, 2):
			triangles.append_array(PackedInt32Array([i, i + 1, i + 2, i + 2, i + 1, i + 3]))
		_indices[n] = triangles
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), _indices[n],
			pairs, colors, PackedVector2Array())


## 两条轮廓之间铺一层颜色，沿长度方向保留贯穿的开口。每侧一次提交。
static func split_band(c: CanvasItem, a: PackedVector2Array, b: PackedVector2Array,
		color: Color, cut: float, gap: float, low := 0.0, high := 1.0) -> void:
	var last := a.size() - 1
	var pairs := PackedVector2Array()
	for i: int in last + 1:
		var distance := absf(i / float(last) - cut)
		if distance < gap:
			if not pairs.is_empty():
				strip(c, color, pairs)
				pairs = PackedVector2Array()
			continue
		# 缺口扩大时，仅把紧邻断面的两沿收在一起。
		var pinch := minf(gap * 32.0, 1.0) * (1.0 - smoothstep(gap, gap + .047, distance))
		pairs.append(a[i].lerp(b[i], lerpf(low, .53, pinch)))
		pairs.append(a[i].lerp(b[i], lerpf(high, .53, pinch)))
	strip(c, color, pairs)


static func cubic(a: Vector2, b: Vector2, d: Vector2, e: Vector2, count := 32) -> PackedVector2Array:
	var spine := PackedVector2Array()
	for i: int in count + 1:
		spine.append(a.bezier_interpolate(b, d, e, float(i) / count))
	return spine


static func arc(center: Vector2, radii: Vector2, begin: float, end: float, tilt := 0.0) -> PackedVector2Array:
	var spine := PackedVector2Array()
	for i: int in 41:
		spine.append(center + (Vector2.from_angle(lerpf(begin, end, i / 40.0)) * radii).rotated(tilt))
	return spine


## 在中心线的任意一截落笔。offset 决定笔锋偏向，pressure 控制笔腹的重心。
static func stroke(c: CanvasItem, spine: PackedVector2Array, color: Color, width: float,
		begin := 0.0, end := 1.0, offset := 0.0, pressure := 0.0, taper := 0.72) -> void:
	if width < 0.16 or end <= begin or spine.size() < 2: return
	var last := spine.size() - 1
	var steps := maxi(6, ceili((end - begin) * last))
	var pairs := PackedVector2Array()
	pairs.resize((steps + 1) * 2)
	for i: int in steps + 1:
		var u := float(i) / steps
		var p := clampf(lerpf(begin, end, u), 0.0, 1.0) * last
		var j := mini(floori(p), last - 1)
		var diff := spine[mini(j + 2, last)] - spine[maxi(j - 1, 0)]
		var normal := Vector2(-diff.y, diff.x).normalized()
		var at := spine[j].lerp(spine[j + 1], p - j) + normal * offset
		var w := 0.5 * width * pow(maxf(0.0, sin(PI * u)), taper) * (1.0 + pressure * (u * 2.0 - 1.0))
		pairs[2 * i] = at - normal * w
		pairs[2 * i + 1] = at + normal * w
	strip(c, color, pairs)


## 亮星四个尖角间内凹，沿主运动方向拉长。
static var _star := shape([1,0, .16,.04, .1,.08, 0,1, -.06,.12, -.12,.05, -1,0,
		-.15,-.06, -.05,-.14, 0,-1, .06,-.14, .14,-.06, 1,0], 7)


static func glint(c: CanvasItem, at: Vector2, span: Vector2, angle: float, tint: Color) -> void:
	if minf(span.x, span.y) < 0.18: return
	c.draw_colored_polygon(Transform2D(angle, span, 0.0, at) * _star, tint)


## 不对称的笔锋。沿曲线一侧慢慢加厚，跨过折点后快速切回，背面可反过来画。
static func tooth(u: float, peak: float, left: float, right: float) -> float:
	if u < peak:
		return smoothstep(peak - left, peak, u)
	return 1.0 - smoothstep(peak, peak + right, u)
