extends Node3D

## 一张纸共用一条三维截线，纸、两面书签和剪贴纸各自独立写入深度。
const PAGE_SHADER := preload("res://shaders/book_leaf.gdshader")
const TAB_WIDTH := 116 # 最宽书签露出纸边的像素范围
const TAB_OVERLAP := 20 # 书签与纸面交叠区域的最大宽度
const GAP := 0.32 # 连翻时相邻两页在书根处的层间距

var _curl: CollectionPageCurl
var _number: int
var _materials: Array[ShaderMaterial] = []
var _bookmark: ShaderMaterial
var _last_turn := -1.0
var shadow: Vector2


func prewarm(stage: SubViewport) -> void:
	# 空纸只触发着色程序编译，透明像素由正式纸页材质丢弃，首帧后一起回收。
	stage.add_child(self)
	var curl := CollectionPageCurl.new()
	add_child(curl)
	var paper := Control.new()
	paper.size = Vector2.ONE
	curl.setup(paper, Control.new(), true, 1, null, null)
	bind(curl, 0)
	pose()
	RenderingServer.frame_post_draw.connect(queue_free, CONNECT_ONE_SHOT)


func bind(curl: CollectionPageCurl, number: int) -> void:
	_curl = curl
	_number = number
	var face := _surface("Sheet", CollectionPageCurl.STRIPS)
	face.set_shader_parameter("atlas", curl._faces.get_texture())
	face.set_shader_parameter("faces", Vector3(0 if number == 0 else 2, 1 if number == curl._leaf_count - 1 else 3, curl._face_count))
	if curl._reflection_faces != null and (number == 0 or number == curl._leaf_count - 1):
		face.set_shader_parameter("film_mask", curl._reflection_faces.get_texture())
		face.set_shader_parameter("reflective", true)
	# 局内签固定在右页上方。正翻时只有首张正面压住它，反翻时换成末张背面。
	if curl.right_bookmark and number == (0 if curl._direction > 0 else curl._leaf_count - 1):
		var offset := curl.right_bookmark.position - curl.position - Vector2(0, curl.size.y * 0.5)
		face.set_shader_parameter("ribbon", curl.right_bookmark.texture_normal)
		face.set_shader_parameter("ribbon_rect", Vector4(offset.x, offset.y, curl.right_bookmark.size.x, curl.right_bookmark.size.y))
	if curl._edge_attachments.has(number):
		_bind_tabs(curl._edge_attachments[number])


func _surface(label: String, strips: int) -> ShaderMaterial:
	var mesh := PlaneMesh.new()
	mesh.size = _curl.size
	mesh.subdivide_width = strips - 1
	var surface := MeshInstance3D.new()
	surface.name = label
	surface.mesh = mesh
	surface.extra_cull_margin = _curl.size.x # 顶点可从书脊翻到相机另一侧
	var ink := ShaderMaterial.new()
	ink.shader = PAGE_SHADER
	surface.material_override = ink
	add_child(surface)
	register_material(ink)
	return ink


func register_material(ink: ShaderMaterial) -> void:
	ink.set_shader_parameter("direction", float(_curl._direction))
	ink.set_shader_parameter("page_size", _curl.size)
	_materials.append(ink)
	_last_turn = -1.0 # 新挂的剪贴纸要同步当前弧线，即使纸还没开始动


func _bind_tabs(attachments: Array) -> void:
	var half := TAB_WIDTH + TAB_OVERLAP
	var atlas := CollectionPageCurl.make_atlas(self, Vector2i(half * 2, int(_curl.size.y)), "BookmarkFaces")
	for right: bool in [false, true]:
		var side := Node2D.new()
		side.position.x = half + TAB_OVERLAP if right else TAB_WIDTH
		atlas.add_child(side)
		side.draw.connect(func():
			for draw_tab: Callable in attachments: draw_tab.call(side, right))
	_bookmark = _surface("Bookmark", 1)
	_bookmark.set_shader_parameter("bookmark", true)
	_bookmark.set_shader_parameter("tab_extent", Vector2(TAB_WIDTH, TAB_OVERLAP))
	_bookmark.set_shader_parameter("faces", Vector3(0, 1, 2))
	_bookmark.set_shader_parameter("atlas", atlas.get_texture())


func pose() -> void:
	var t := _curl.leaf_time(_number)
	# 三页错开时，尚未抬起和已经落定的纸无需反复计算并上传相同截线。
	if t == _last_turn: return
	_last_turn = t
	var points := _curl.cross_section(t)
	# 出发时第一张在上，落下时最后一张在上。中途由每张纸自己的深度决定遮挡。
	position.y = GAP * lerpf(_curl._leaf_count - _number, _number + 1, t)
	for ink: ShaderMaterial in _materials:
		ink.set_shader_parameter("turn", t)
		ink.set_shader_parameter("columns", points)
	if _bookmark:
		_bookmark.set_shader_parameter("tab_tangent", Vector2.from_angle(_curl.tab_angle(PI * t)))
	shadow = Vector2(points[-1].x * _curl._direction, points[-1].y)
