extends RefCounted

## 卡面局部坐标的光笔。用同一条脊线控制受光面、背光面与尖梢，卷曲处允许自交。
const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const EDGES := [-1.0,-.88,-.7,-.66,-.28,-.22,.03,.08,.75,.82,1.0] # 每对紧邻切线形成锐利色阶，亮脊与背面各有独立的宽度
static var _triangles := {}
static var _halo: GradientTexture2D


static func curve(a: Vector2, b: Vector2, d: Vector2, e: Vector2, steps := 20) -> PackedVector2Array:
	return Ink.cubic(a,b,d,e,steps)


static func glow(c: CanvasItem, at: Vector2, radii: Vector2, color: Color, angle := 0.0) -> void:
	if color.a < .005 or minf(radii.x,radii.y) < .25: return
	if _halo == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0,.11,.25,.5,.76,1])
		gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,.87),Color(1,1,1,.55),
				Color(1,1,1,.19),Color(1,1,1,.048),Color(1,1,1,0)])
		_halo = GradientTexture2D.new()
		_halo.width = 128 # 共享光斑纹理的采样分辨率
		_halo.height = _halo.width
		_halo.fill = GradientTexture2D.FILL_RADIAL
		_halo.fill_from = Vector2(.5,.5)
		_halo.fill_to = Vector2(1,.5)
		_halo.gradient = gradient
	var x := Vector2.from_angle(angle)
	var y := Vector2(-x.y,x.x)*radii.y
	x *= radii.x
	c.draw_primitive(PackedVector2Array([at-x-y,at+x-y,at+x+y,at-x+y]),PackedColorArray([color]),
			PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]),_halo)


static func flare(c: CanvasItem, at: Vector2, radii: Vector2, color: Color, angle := 0.0) -> void:
	if color.a < .01 or minf(radii.x,radii.y) < .25: return
	glow(c,at,radii*Vector2(1.47,2.1),Color(color,color.a*.66),angle)
	Ink.glint(c,at,radii,angle,color)
	Ink.glint(c,at,radii*Vector2(.76,.51),angle,Color(color.lerp(Color.WHITE,.89),color.a))


static func _mesh(rows: int) -> PackedInt32Array:
	if not _triangles.has(rows):
		var n := EDGES.size()
		var indices := PackedInt32Array()
		for i: int in rows-1:
			for j: int in n-1:
				var k := i*n+j
				indices.append_array(PackedInt32Array([k,k+n,k+1, k+1,k+n,k+n+1]))
		_triangles[rows] = indices
	return _triangles[rows]


static func stroke(c: CanvasItem, path: PackedVector2Array, width: float, palette: Array,
		alpha := 1.0, bias := .5) -> void:
	if path.size() < 2 or width < .065 or alpha < .008: return
	if path.size() == 2:
		path = curve(path[0],path[0],path[1],path[1],8)
	var last := path.size()-1
	var n := EDGES.size()
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	points.resize(path.size()*n)
	colors.resize(points.size())
	bias = clampf(bias,.08,.92)
	var shadow: Color = palette[0]
	var base: Color = palette[1]
	var light: Color = palette[2]
	var hot: Color = palette[3]
	# 深色烟体没有辐射光。热笔腹的光斑沿曲线切线散开，边缘仍保留锋利轮廓。
	if width > 2.3 and base.s > .4:
		var middle := clampi(roundi(last*bias),1,last-1)
		var dir := path[middle+1]-path[middle-1]
		var span := minf(width*5.6,path[0].distance_to(path[middle])+path[last].distance_to(path[middle]))
		glow(c,path[middle],Vector2(span,width*3.9),Color(base,alpha*.55),dir.angle())
	var section := PackedColorArray([Color(base,0),base,light,hot,hot,light,light,base,
			shadow.lerp(base,.73),shadow,Color(shadow,0)])
	for i: int in path.size():
		var u := float(i)/last
		var tangent := path[mini(i+1,last)]-path[maxi(i-1,0)]
		var normal := Vector2(-tangent.y,tangent.x).normalized()
		# 锋尖先收成线，白芯再缩回笔腹。只让亮脊越过最厚处，不铺满整条曲线。
		var q := u/bias if u < bias else (1.0-u)/(1.0-bias)
		var pressure := sin(q*PI*.5)
		var w := width*pressure*(.58+.42*q)
		var ridge := .71*sin(PI*(u-bias))-.07*pressure
		var flash := smoothstep(.22,.74,q)
		section[3] = light.lerp(hot,flash)
		section[4] = light.lerp(hot,flash)
		section[6] = base.lerp(light,.43+.57*q)
		section[8] = shadow.lerp(base,.36+.53*q)
		for j: int in n:
			var k := i*n+j
			var v: float = EDGES[j]
			points[k] = path[i]+normal*w*(v+ridge*(1.0-absf(v)))
			var tint := section[j]
			tint.a *= alpha
			colors[k] = tint
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),_mesh(path.size()),points,colors)


static func sample(path: PackedVector2Array, t: float) -> Vector2:
	if path.is_empty(): return Vector2.ZERO
	var index := clampf(t,0,1)*(path.size()-1)
	var i := mini(floori(index),path.size()-1)
	return path[i].lerp(path[mini(i+1,path.size()-1)],index-i)


static func section(path: PackedVector2Array, begin: float, end: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	if path.size()<2 or end-begin<.003: return result
	var steps := maxi(4,ceili((end-begin)*path.size()))
	for i: int in steps+1: result.append(sample(path,lerpf(begin,end,i/float(steps))))
	return result


# 飞屑收尾时四点可能落到同一屏幕像素。直接提交已知绕序的四边形，省去逐帧三角化。
static func shard(c: CanvasItem, points: PackedVector2Array, tint: Color) -> void:
	c.draw_primitive(points,PackedColorArray([tint]),PackedVector2Array())
