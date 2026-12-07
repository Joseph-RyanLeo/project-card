class_name CollectionPageCurl
extends Control

## 活动纸页正反面由卡位或菜单合成一帧；随后只更新沿书脊弯曲的网格。
const STRIPS := 28 # 从书脊到纸边的网格分片数
const CURL_RADIANS := 1.15 # 纸张抬起时，纸边和近书脊处的最大弯曲角差
const TOP_LIFT := 0.070 # 深度折算到纸页上沿抬升的比例
const BOTTOM_LIFT := 0.018 # 纸页下沿抬升的比例，避免盖住底部纸叠
const SHADOW_WIDTH := 46.0 # 纸页活动边的最大投影宽度
const SHADOW_ALPHA := 0.29 # 纸页最高处的投影峰值透明度
const PAGE_SHADE := 0.28 # 翻起的纸面最大压暗幅度
const LEAF_DELAY := 0.16 # 相邻纸张开始翻动的间隔，占整段动画的比例
const TURN_SECONDS := 0.40 # 普通翻页的持续时间
const SECTION_SECONDS := 0.60 # 分类切换时多张纸错开翻动的总时长
const SECTION_LEAVES := 3 # 点击分类书签时翻动的物理纸张数
const MOVING_Z := 100 # 卷页盖住静止纸面及卡牌单独抬高的边框、数值和标记
const PANEL_SHADOW := Color("352516")

signal progress_changed(value: float)

var progress := 0.0:
	set(value):
		progress = value
		queue_redraw()
		progress_changed.emit(value)
var right_bookmark: TextureButton

var _page_size: Vector2
var _direction: int
var _face_count: int
var _leaf_count: int
var _faces: SubViewport
var _reflection_faces: SubViewport
var _edge_attachments: Dictionary = {}


static func stack_bookmarks(bookmarks: Array[TextureButton], foreground: TextureButton, resting_z: int, foreground_z: int) -> void:
	for bookmark: TextureButton in bookmarks:
		bookmark.z_index = foreground_z if bookmark == foreground else resting_z


static func mount(
	overlay: Control, spine: Vector2, front: Control, back: Control,
	forward: bool, leaves: int, blank_front: Texture2D, blank_back: Texture2D,
	menu_spread: SubViewport = null
) -> CollectionPageCurl:
	var page := CollectionPageCurl.new()
	page.name = "MovingPage"
	page.position = spine
	page.z_index = MOVING_Z
	overlay.add_child(page)
	page.setup(front, back, forward, leaves, blank_front, blank_back, menu_spread)
	return page


func animate(host: Node, complete: Callable, seconds: float) -> Tween:
	var motion := host.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	motion.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	motion.tween_property(self, "progress", 1.0, seconds)
	motion.tween_callback(complete)
	return motion


func attach_to_edge(leaf: int, draw_attachment: Callable) -> void:
	var attachments: Array = _edge_attachments.get_or_add(leaf, [])
	attachments.append(draw_attachment)
	queue_redraw()


func attach_bookmarks(tabs: Array[int], draw_bookmark: Callable) -> void:
	var occupied_leaves := mini(tabs.size(), _leaf_count)
	var first_leaf := 0 if _direction > 0 else _leaf_count - occupied_leaves
	for index: int in tabs.size():
		var tab := tabs[index] if _direction > 0 else tabs[tabs.size() - 1 - index]
		# 跨过的签多于翻动的纸张时，把中间的签分到同一张纸上。
		var offset := roundi(float(index * (occupied_leaves - 1)) / maxi(tabs.size() - 1, 1))
		attach_to_edge(first_leaf + offset, draw_bookmark.bind(tab))


func light_reflective_faces(shader: Shader, front: Control, back: Control) -> void:
	# 遮罩与已合成的纸面使用同一份图集坐标。不带塑料的纸面和中间白页保持透明。
	_reflection_faces = SubViewport.new()
	_reflection_faces.name = "ReflectiveFaces"
	_reflection_faces.size = _faces.size
	_reflection_faces.disable_3d = true
	_reflection_faces.transparent_bg = true
	_reflection_faces.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_reflection_faces.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_reflection_faces)
	if front != null: _reflection_faces.add_child(front)
	if back != null:
		back.position.x += _page_size.x
		_reflection_faces.add_child(back)
	var lighting := ShaderMaterial.new()
	lighting.shader = shader
	lighting.set_shader_parameter("page_atlas_size", _faces.size)
	lighting.set_shader_parameter("pocket_reflection", _reflection_faces.get_texture())
	material = lighting
	queue_redraw()


func setup(
	front: Control, back: Control, turns_forward: bool, leaves: int,
	blank_front: Texture2D, blank_back: Texture2D, menu_spread: SubViewport = null
) -> void:
	_page_size = front.size
	_direction = 1 if turns_forward else -1
	_leaf_count = leaves
	_face_count = 2 if leaves == 1 else 4
	size = _page_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_faces = SubViewport.new()
	_faces.name = "PageFaces"
	_faces.size = Vector2i(_page_size) * Vector2i(_face_count, 1)
	_faces.disable_3d = true
	_faces.transparent_bg = true
	_faces.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_faces.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_faces)
	# 作为子视口先绘制菜单，再让纸页视口从中取样。
	if menu_spread != null:
		_faces.add_child(menu_spread)
	_add_face(front, 0)
	_add_face(back, 1)
	if _face_count == 4:
		_add_face(_blank(blank_front), 2)
		_add_face(_blank(blank_back), 3)
	queue_redraw()


func _add_face(face: Control, index: int) -> void:
	_faces.add_child(face)
	face.position = Vector2(index * _page_size.x, 0)


func _blank(texture: Texture2D) -> TextureRect:
	var face := TextureRect.new()
	face.texture = texture
	face.size = _page_size
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return face


func _draw() -> void:
	if _faces == null:
		return
	var leaf_duration := 1.0 - LEAF_DELAY * (_leaf_count - 1)
	var turns := PackedFloat32Array()
	for leaf: int in _leaf_count:
		var angle := clampf((progress - leaf * LEAF_DELAY) / leaf_duration, 0.0, 1.0)
		turns.append(angle)
		_draw_shadow(angle)
	# 已翻到书脊另一侧的纸从先到后叠放，出发侧则先画叠在下面的纸。
	for leaf: int in _leaf_count:
		if turns[leaf] >= 0.5: _draw_numbered_leaf(leaf, turns[leaf])
	for leaf: int in range(_leaf_count - 1, -1, -1):
		if turns[leaf] < 0.5: _draw_numbered_leaf(leaf, turns[leaf])


func _draw_numbered_leaf(leaf: int, at: float) -> void:
	_draw_leaf(at, 0 if leaf == 0 else 2, 1 if leaf == _leaf_count - 1 else 3, _edge_attachments.get(leaf, []))


func _draw_leaf(at: float, front_index: int, back_index: int, attachments: Array) -> void:
	var turn := PI * at
	var bend := CURL_RADIANS * sin(turn)
	var span := _page_size.x / STRIPS
	# 沿纸面逐段累加固定长度的切线，弯曲时纸张仍保持原来的长度。
	var columns := PackedVector2Array([Vector2.ZERO])
	var angles := PackedFloat32Array()
	var order: Array[int] = []
	for index: int in STRIPS:
		var offset := (index + 0.5) / STRIPS
		var angle := turn + bend * (offset * offset - 0.30)
		columns.append(columns[index] + Vector2(cos(angle), sin(angle)) * span)
		angles.append(angle)
		order.append(index)
	# 弯边和纸面在屏幕上可以重叠；靠近观察者的分片最后画。
	order.sort_custom(func(a: int, b: int) -> bool: return columns[a].y + columns[a + 1].y < columns[b].y + columns[b + 1].y)
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for strip: int in order:
		var facing := cos(angles[strip])
		var front_visible := facing >= 0.0
		var texture_index := front_index if front_visible else back_index
		var flip_texture := (front_visible and _direction < 0) or (not front_visible and _direction > 0)
		var shade := 1.0 - PAGE_SHADE * sin(turn) * (0.35 + 0.65 * (1.0 - absf(facing)))
		var first_vertex := points.size()
		for column: int in range(strip, strip + 2):
			var offset := float(column) / STRIPS
			var face_u := 1.0 - offset if flip_texture else offset
			var u := (texture_index + face_u) / _face_count
			var edge := columns[column]
			points.append(Vector2(edge.x * _direction, -edge.y * TOP_LIFT))
			points.append(Vector2(edge.x * _direction, _page_size.y - edge.y * BOTTOM_LIFT))
			uvs.append(Vector2(u, 0))
			uvs.append(Vector2(u, 1))
			var vertex_color := Color(shade, shade, shade)
			if _reflection_faces != null:
				# 使用分片两端的法线，让灯光沿同一张纸连续移动。
				var normal_angle := turn + bend * (offset * offset - 0.30)
				var face_sign := 1.0 if front_visible else -1.0
				var normal_x := -sin(normal_angle) * _direction * face_sign
				var normal_z := cos(normal_angle) * face_sign
				vertex_color = Color(shade, normal_x * 0.5 + 0.5, normal_z * 0.5 + 0.5, at)
			colors.append(vertex_color)
			colors.append(vertex_color)
		indices.append_array(PackedInt32Array([first_vertex, first_vertex + 1, first_vertex + 2, first_vertex + 2, first_vertex + 1, first_vertex + 3]))
	var edge_angle := angles[STRIPS - 1]
	var edge_on_right := cos(edge_angle) * _direction >= 0.0
	# 右边的签面盖住纸，翻到左边时先画签面再画纸。
	if not attachments.is_empty() and not edge_on_right:
		_draw_edge_attachments(attachments, columns[STRIPS], edge_angle, false)
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, points, colors, uvs, PackedInt32Array(), PackedFloat32Array(), _faces.get_texture().get_rid())
	if not attachments.is_empty() and edge_on_right:
		_draw_edge_attachments(attachments, columns[STRIPS], edge_angle, true)
	# 正翻时旧右页是第一张的正面，反翻时新右页是最后一张的背面。
	if right_bookmark != null and (front_index == 0 if _direction > 0 else back_index == 1):
		_draw_right_bookmark(columns[STRIPS].x * _direction)


func _draw_edge_attachments(attachments: Array, edge: Vector2, angle: float, on_right: bool) -> void:
	# 在纸边沿用最后一截的切线和抬升。背面改用从左到右的坐标，字仍可正读。
	var tangent := Vector2(cos(angle) * _direction, -sin(angle) * TOP_LIFT)
	var vertical := Vector2(0.0, 1.0 + edge.y * (TOP_LIFT - BOTTOM_LIFT) / _page_size.y)
	var origin := Vector2(edge.x * _direction, -edge.y * TOP_LIFT)
	draw_set_transform_matrix(Transform2D(tangent if on_right else -tangent, vertical, origin))
	for attachment: Callable in attachments:
		attachment.call(self, on_right)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_right_bookmark(paper_edge_x: float) -> void:
	var texture := right_bookmark.texture_normal
	var offset := right_bookmark.position - position
	var width := clampf(paper_edge_x - offset.x, 0.0, texture.get_width())
	if width <= 0.0:
		return
	var visible_size := Vector2(width, texture.get_height())
	# 固定书签坐标，只按这张纸卷边的位置改变露出的宽度。
	draw_texture_rect_region(texture, Rect2(offset, visible_size), Rect2(Vector2.ZERO, visible_size), right_bookmark.self_modulate)


func _draw_shadow(at: float) -> void:
	var height := sin(PI * at)
	if height <= 0.0:
		return
	var edge := cos(PI * at) * _page_size.x * _direction
	var spread := SHADOW_WIDTH * height
	var outer := clampf(edge + spread * (1.0 if edge >= 0.0 else -1.0), -_page_size.x, _page_size.x)
	if is_equal_approx(edge, outer):
		return
	var dark := Color(PANEL_SHADOW, height * SHADOW_ALPHA)
	var clear := Color(PANEL_SHADOW, 0.0)
	draw_polygon(
		PackedVector2Array([Vector2(edge, 0), Vector2(outer, 0), Vector2(outer, _page_size.y), Vector2(edge, _page_size.y)]),
		PackedColorArray([dark, clear, clear, dark])
	)
