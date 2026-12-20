class_name CollectionPageCurl
extends Control

## 合成每张纸正反面的图集，驱动三维书页的计时和等弧长截线。
const STRIPS := 40 # 从书脊到纸边的网格分片数
const CURL_RADIANS := 1.62 # 从书根到自由边的最大弯曲角差
const TAB_LAG := 0.24 # 书签柔性尾端相对纸边滞后的弧度
const LEAF_DELAY := 0.16 # 相邻纸张开始翻动的间隔，占整段动画的比例
const TURN_SECONDS := 0.40 # 普通翻页的持续时间
const SECTION_SECONDS := 0.60 # 分类切换时多张纸错开翻动的总时长
const SECTION_LEAVES := 3 # 点击分类书签时翻动的物理纸张数
const MOVING_Z := 100 # 卷页盖住静止纸面及卡牌单独抬高的边框、数值和标记

signal progress_changed(value: float)

var progress := 0.0:
	set(value):
		progress = value
		progress_changed.emit(value)
var right_bookmark: TextureButton
var spatial: Node3D # 与本次翻页同寿命的活动纸叠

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
	var motion := host.create_tween()
	motion.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	motion.tween_property(self, "progress", 1.0, seconds)
	motion.tween_callback(complete)
	return motion


func attach_to_edge(leaf: int, draw_attachment: Callable) -> void:
	var attachments: Array = _edge_attachments.get_or_add(leaf, [])
	attachments.append(draw_attachment)


func attach_bookmarks(tabs: Array[int], draw_bookmark: Callable) -> void:
	var occupied_leaves := mini(tabs.size(), _leaf_count)
	var first_leaf := 0 if _direction > 0 else _leaf_count - occupied_leaves
	for index: int in tabs.size():
		var tab := tabs[index] if _direction > 0 else tabs[tabs.size() - 1 - index]
		# 跨过的签多于翻动的纸张时，把中间的签分到同一张纸上。
		var offset := roundi(float(index * (occupied_leaves - 1)) / maxi(tabs.size() - 1, 1))
		attach_to_edge(first_leaf + offset, draw_bookmark.bind(tab))


static func make_atlas(parent: Node, extent: Vector2i, label: String) -> SubViewport:
	# 翻页图、卡袋遮罩和书签只合成一次，活动期间由同一张网格采样。
	var atlas := SubViewport.new()
	atlas.name = label
	atlas.size = extent
	atlas.disable_3d = true
	atlas.transparent_bg = true
	atlas.gui_disable_input = true
	atlas.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	atlas.render_target_update_mode = SubViewport.UPDATE_ONCE
	parent.add_child(atlas)
	return atlas


func light_reflective_faces(front: Control, back: Control) -> void:
	# 中间两张空白页没有卡膜，三连翻和单页翻转都只需首尾两面遮罩。
	_reflection_faces = make_atlas(self, Vector2i(size) * Vector2i(2, 1), "ReflectiveFaces")
	if front != null: _reflection_faces.add_child(front)
	if back != null:
		back.position.x += size.x
		_reflection_faces.add_child(back)


func setup(
	front: Control, back: Control, turns_forward: bool, leaves: int,
	blank_front: Texture2D, blank_back: Texture2D, menu_spread: SubViewport = null
) -> void:
	_direction = 1 if turns_forward else -1
	_leaf_count = leaves
	_face_count = 2 if leaves == 1 else 4
	size = front.size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_faces = make_atlas(self, Vector2i(size) * Vector2i(_face_count, 1), "PageFaces")
	# 作为子视口先绘制菜单，再让纸页视口从中取样。
	if menu_spread != null:
		_faces.add_child(menu_spread)
	_add_face(front, 0)
	_add_face(back, 1)
	if _face_count == 4:
		_add_face(_blank(blank_front), 2)
		_add_face(_blank(blank_back), 3)


func _add_face(face: Control, index: int) -> void:
	_faces.add_child(face)
	face.position = Vector2(index * size.x, 0)


func _blank(texture: Texture2D) -> TextureRect:
	var face := TextureRect.new()
	face.texture = texture
	face.size = size
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return face


func leaf_time(leaf: int) -> float:
	var duration := 1.0 - LEAF_DELAY * (_leaf_count - 1)
	return smoothstep(0.0, 1.0, (progress - leaf * LEAF_DELAY) / duration)


func _angle(turn: float, bend: float, offset: float) -> float:
	# 先提纸角，再把弯曲传到中部。落下时纸边略滞后，曲率归零。
	return turn + bend * (offset * offset - 0.38 + 0.20 * sin(PI * offset))


func cross_section(at: float) -> PackedVector2Array:
	var turn := PI * at
	var bend := _bend(turn)
	var span := size.x / STRIPS
	var columns := PackedVector2Array()
	columns.resize(STRIPS + 1)
	for index: int in STRIPS:
		var angle := _angle(turn, bend, (index + 0.5) / STRIPS)
		columns[index + 1] = columns[index] + Vector2.from_angle(angle) * span
	return columns


func _bend(turn: float) -> float:
	return CURL_RADIANS * sin(turn) * (0.76 + 0.35 * cos(turn))


func tab_angle(turn: float) -> float:
	return _angle(turn, _bend(turn), 1.0) - TAB_LAG * sin(turn) * (1.0 + 0.5 * sin(2.0 * turn))
