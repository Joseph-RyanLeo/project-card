extends TextureRect

## 贴纸用的真实薄纸。根节点坐标就是195×148纸面坐标；阴影仅在外侧6像素内绘制。
const PAPER_SIZE := Vector2(195, 148) # 原生纸面，与既有贴纸及刮刀坐标共用
const RENDER_SCALE := 4 # 检视展开四倍时仍保留纤维和纸边细节
const SHADOW_MARGIN := 6.0 # 投影向外延伸，不改变根节点的尺寸和局部原点
const THICKNESS := 0.42 # 纸张真实厚度，单位为原生像素
const COLUMNS := 78 # 横向余弦细分集中在纸边和卷角，中央留作平直贴纸区
const ROWS := 60 # 边缘有连续曲率，中央贴纸区域保持近乎平整
const PAINT := preload("res://shaders/sticker_paper.gdshader")
static var _cached: ImageTexture
var _image: TextureRect
var _view: SubViewport


func _init() -> void:
	size = PAPER_SIZE
	custom_minimum_size = PAPER_SIZE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	clip_contents = false


func _ready() -> void:
	_image = TextureRect.new()
	_image.name = "PaperAndShadow"
	_image.position = -Vector2.ONE * SHADOW_MARGIN
	_image.size = PAPER_SIZE + Vector2.ONE * SHADOW_MARGIN * 2.0
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.stretch_mode = TextureRect.STRETCH_SCALE
	_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_image)
	if _cached != null:
		_image.texture = _cached
		return
	_render()


func _render() -> void:
	var canvas := PAPER_SIZE + Vector2.ONE * SHADOW_MARGIN * 2.0
	_view = SubViewport.new()
	_view.name = "PaperBake"
	_view.size = Vector2i(canvas * RENDER_SCALE)
	_view.transparent_bg = true
	_view.gui_disable_input = true
	_view.world_3d = World3D.new()
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_view)
	var sheet := MeshInstance3D.new()
	sheet.name = "Parchment"
	sheet.mesh = _mesh()
	_view.add_child(sheet)
	var shadow := MeshInstance3D.new()
	shadow.name = "SoftContactShadow"
	shadow.mesh = _shadow_mesh()
	_view.add_child(shadow)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.size = canvas.y / 100.0
	camera.position = Vector3(0, 0, 4)
	_view.add_child(camera)
	_image.texture = _view.get_texture()
	await RenderingServer.frame_post_draw
	if not is_inside_tree(): return
	var pixels := _view.get_texture().get_image()
	if pixels != null and not pixels.is_empty():
		_cached = ImageTexture.create_from_image(pixels)
		_image.texture = _cached
		_view.queue_free()
		_view = null


static func _point(uv: Vector2, depth := 0.0) -> Vector3:
	var p := uv * PAPER_SIZE
	var edge_x := pow(absf(uv.x * 2.0 - 1.0), 13.0)
	var edge_y := pow(absf(uv.y * 2.0 - 1.0), 13.0)
	# 手工裁边只有亚像素起伏；内容范围9..186、10..138不跟着扭曲。
	p.x += edge_x * (sin(p.y * 0.46) * 0.19 + sin(p.y * 1.31) * 0.08)
	p.y += edge_y * (sin(p.x * 0.37) * 0.20 + cos(p.x * 1.12) * 0.09)
	var lift := 0.18 + edge_x * 0.30 + edge_y * 0.25
	# 书口露出的右上角向内反卷，背面和切边由同一层薄纸弯出。
	var diagonal := Vector2(-1, 1).normalized()
	var arc := maxf(0.0, (p.x - p.y - PAPER_SIZE.x + 24.0) / sqrt(2.0))
	var radius := 5.6 # 纸角卷曲半径，单位为原生像素
	var bend := arc / radius
	p += diagonal * (arc - radius * sin(bend))
	lift += radius * (1.0 - cos(bend))
	lift += 1.1 * pow(maxf(0.0, 1.0 - (p.x / 11.0 + (PAPER_SIZE.y - p.y) / 10.0)), 2.0)
	var left_roll := maxf(0.0, (9.0 - p.x - p.y) / sqrt(2.0))
	var left_angle := left_roll / 2.8
	p += Vector2.ONE * (left_roll - 2.8 * sin(left_angle)) / sqrt(2.0)
	lift += 2.8 * (1.0 - cos(left_angle))
	# 右下角沿斜线卷过90°，能看到薄纸背面，卷角只占贴纸范围之外的12像素。
	var roll := maxf(0.0, (p.x + p.y - PAPER_SIZE.x - PAPER_SIZE.y + 12.0) / sqrt(2.0))
	var angle := roll / 3.1
	var retract := (roll - 3.1 * sin(angle)) / sqrt(2.0)
	p -= Vector2.ONE * retract
	lift += 3.1 * (1.0 - cos(angle))
	# 背面向右下错出不足半像素，相当于极浅视角下的纸厚；正面布局不偏移。
	p += Vector2(-depth * 0.60, -depth * 0.92)
	return Vector3(p.x - PAPER_SIZE.x * 0.5, PAPER_SIZE.y * 0.5 - p.y, lift + depth) / 100.0


static func _normal(uv: Vector2) -> Vector3:
	var step := 0.0002
	var dx := _point(uv + Vector2(step, 0)) - _point(uv - Vector2(step, 0))
	var dy := _point(uv + Vector2(0, step)) - _point(uv - Vector2(0, step))
	return dy.cross(dx).normalized()


static func _grid(index: int, count: int) -> float:
	# 余弦布点把多数细分留给纸边和卷角，避免正交俯视时露出粗三角切口。
	return (1.0 - cos(PI * index / count)) * 0.5


static func _put(tool: SurfaceTool, uv: Vector2, depth: float, front: bool) -> void:
	tool.set_normal(_normal(uv) * (1.0 if front else -1.0))
	tool.set_color(Color.WHITE if front else Color(0.91, 0.91, 0.91))
	tool.set_uv(uv)
	tool.add_vertex(_point(uv, depth))


static func _material(shadow := false) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = PAINT
	material.set_shader_parameter("shadow", shadow)
	return material


static func _mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(_material())
	for front: bool in [true, false]:
		var depth := 0.0 if front else -THICKNESS
		for y in ROWS:
			for x in COLUMNS:
				var a := Vector2(_grid(x, COLUMNS), _grid(y, ROWS))
				var b := Vector2(_grid(x + 1, COLUMNS), _grid(y, ROWS))
				var c := Vector2(_grid(x + 1, COLUMNS), _grid(y + 1, ROWS))
				var d := Vector2(_grid(x, COLUMNS), _grid(y + 1, ROWS))
				var points := [a, b, c, a, c, d] if front else [a, c, b, a, d, c]
				for uv: Vector2 in points: _put(tool, uv, depth, front)
	# 三层纸纤维的真实侧边，没有额外硬框或承托板。
	var perimeter: Array[Vector2] = []
	for x in COLUMNS: perimeter.append(Vector2(_grid(x, COLUMNS), 0))
	for y in ROWS: perimeter.append(Vector2(1, _grid(y, ROWS)))
	for x in range(COLUMNS, 0, -1): perimeter.append(Vector2(_grid(x, COLUMNS), 1))
	for y in range(ROWS, 0, -1): perimeter.append(Vector2(0, _grid(y, ROWS)))
	for i in perimeter.size():
		var a := perimeter[i]
		var b := perimeter[(i + 1) % perimeter.size()]
		for layer in 3:
			var top := -THICKNESS * layer / 3.0
			var bottom := -THICKNESS * (layer + 1) / 3.0
			var corners: Array[Vector3] = [_point(a, top), _point(b, top), _point(b, bottom), _point(a, bottom)]
			var normal: Vector3 = (corners[2] - corners[0]).cross(corners[1] - corners[0]).normalized()
			tool.set_normal(normal)
			var tone := 0.70 if layer != 1 else 0.86
			tool.set_color(Color(tone, tone, tone))
			for j: int in [0, 1, 2, 0, 2, 3]:
				tool.set_uv(a if j == 0 or j == 3 else b)
				tool.add_vertex(corners[j])
	tool.index()
	return tool.commit()


static func _shadow_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(_material(true))
	var padding := Vector2.ONE * SHADOW_MARGIN
	var corners := [-padding, Vector2(PAPER_SIZE.x + SHADOW_MARGIN, -SHADOW_MARGIN), PAPER_SIZE + padding, Vector2(-SHADOW_MARGIN, PAPER_SIZE.y + SHADOW_MARGIN)]
	for i: int in [0, 1, 2, 0, 2, 3]:
		var p: Vector2 = corners[i]
		tool.set_normal(Vector3.FORWARD)
		tool.set_color(Color.WHITE)
		tool.set_uv(p / PAPER_SIZE)
		tool.add_vertex(Vector3(p.x - PAPER_SIZE.x * 0.5, PAPER_SIZE.y * 0.5 - p.y, -0.35) / 100.0)
	return tool.commit()
