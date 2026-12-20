extends "res://scripts/ui/book_cover_transition.gd"

## 世界仍负责原生命中与拖拽。只把纸面控件的绘制指向书内画布，让它们留在战场所在的 Viewport。
const STAGE_SIZE := Vector2(1024, 513) # 高度与原稿单页同为奇数，书脊两边均落在整像素上
const ENTER_END := 0.25 # 入画在原视角切换中的结束进度
const RELEASE_END := 0.40 # 解扣后开始翻开封皮
const SWING_END := 0.82 # 留出最后一段做落桌回弹
const LIFT := 66.0 # 提起书时让下沿与书扣完整入画
const FLOAT_Z := 2450 # 提起时越过事件板（2400），仍低于商店和开包提示（2500）
const REST_SHADOW := Vector2(3, 5) # 落桌时的右下投影偏移

var openness := 1.0
var _panel: Control
var _cards: Control
var _section_ink: Node2D
var _header: Array[Control]
var _rest_y: float
var _shadow: TextureRect
var _bookmark_shake: Tween


func bind_table(panel: Control, paper: Rect2, stack_size: Vector2, cards: Control,
		printed: Array[Control], header: Array[Control], rest_y: float) -> void:
	name = "RunCollectionBook"
	mouse_filter = MOUSE_FILTER_IGNORE
	_panel = panel
	_cards = cards
	_header = header
	_rest_y = rest_y
	size = STAGE_SIZE
	position = Vector2(paper.end.x, paper.get_center().y) - size * 0.5
	_paper = Rect2(paper.position - position, paper.size)
	_stack_margin = stack_size - paper.size * Vector2(2, 1)
	_stack_margin.x *= 0.5
	_prepare(panel.size, self)
	# 横开本的封面比珍藏册更宽。以星盘自身中心补偿比例，保留圆环和方形宝石。
	var seal := _lid.get_node("CelestialSeal") as MeshInstance3D
	seal.scale.x = _model.scale.z / _model.scale.x
	seal.position.x += seal.get_aabb().get_center().x * (1.0 - seal.scale.x)
	_shadow = TextureRect.new()
	_shadow.name = "ContactShadow"
	_shadow.texture = _screen.texture
	_shadow.texture_filter = TEXTURE_FILTER_NEAREST
	_shadow.mouse_filter = MOUSE_FILTER_IGNORE
	_shadow.material = preload("res://shaders/pixel_shadow.tres")
	_shadow.self_modulate = Color(0, 0, 0, 0.44)
	_shadow.position = REST_SHADOW
	_shadow.show_behind_parent = true
	_screen.add_child(_shadow)
	_snapshot.gui_disable_input = true
	# 局内两层都按需绘制，明确让纸面先于三维书身完成，单帧改字也能立即被采到。
	RenderingServer.viewport_set_parent_viewport(_snapshot.get_viewport_rid(), _view.get_viewport_rid())
	_snapshot.canvas_transform = Transform2D(0, -position)
	# 搜索框、元素和两枚书签用 CollectionSection 坐标。书签在暂停页与卷页间换父节点后重接绘制。
	_section_ink = Node2D.new()
	_section_ink.position = -panel.position
	spread.add_child(_section_ink)
	for item in printed:
		_print_on_paper(item)
		_watch_ink(item)
	for item in header:
		_bind_header(item)
		_watch_ink(item)


func _paint_mode() -> SubViewport.UpdateMode:
	# 落桌后的实卡已交回主画布，卡膜和悬停保持实时。纸页和封皮可沿用上一帧。
	if animating or not _leaves.is_empty() or (_bookmark_shake and _bookmark_shake.is_running()):
		return SubViewport.UPDATE_ALWAYS
	return SubViewport.UPDATE_ONCE


func _watch_ink(item: Node) -> void:
	# 搜索框的光标、页码和图标会自行重绘。筛选标签还会单独移动或隐藏。
	if not item is Control or item.draw.is_connected(_refresh_ink): return
	item.draw.connect(_refresh_ink)
	item.item_rect_changed.connect(_refresh_ink)
	item.visibility_changed.connect(_refresh_ink)
	item.child_entered_tree.connect(_watch_ink)
	for child in item.get_children(): _watch_ink(child)


func _refresh_ink() -> void:
	if not is_visible_in_tree() or _view.render_target_update_mode == SubViewport.UPDATE_ALWAYS: return
	_sync_rendering()


func track_bookmark_shake(shake: Tween) -> void:
	# 仅旋转时控件不会重新发出 draw，随书签摆动临时恢复连续绘制。
	_bookmark_shake = shake
	shake.finished.connect(_sync_rendering, CONNECT_ONE_SHOT)
	_sync_rendering()


func _bind_header(item: Control) -> void:
	if item.get_parent() == _panel.get_parent():
		# 当前签在落平后与实卡共用主画布，以原有层级压住满页右上角的卡牌。
		var target := _panel.get_parent_control() as CanvasItem if openness == 1.0 and item.z_index > 0 else _section_ink
		RenderingServer.canvas_item_set_parent(item.get_canvas_item(), target.get_canvas_item())


func sync_bookmarks() -> void:
	for item in _header:
		if item is TextureButton: _bind_header(item)
	_sync_rendering()


func _print_on_paper(item: Control) -> void:
	RenderingServer.canvas_item_set_parent(item.get_canvas_item(), spread.get_canvas_item())


func turn_pages(curl: CollectionPageCurl) -> void:
	_print_on_paper(curl.get_parent())
	# 纸面图集只画一次。它在主视口收取原卡的同时，必须先于读取它的书册完成绘制。
	RenderingServer.viewport_set_parent_viewport(curl._faces.get_viewport_rid(), _snapshot.get_viewport_rid())
	super.turn_pages(curl)
	_sync_rendering()
	curl.tree_exiting.connect(_sync_rendering, CONNECT_ONE_SHOT)


func set_openness(value: float) -> void:
	openness = value
	var moving := value > 0.0 and value < 1.0
	if animating != moving or visible != (value > 0.0):
		animating = moving
		visible = value > 0.0
		# 落平时实卡直接画在主视口，保留跨书口的归位动画与高清悬停层。
		if value < 1.0:
			var hovering := CardView._collection_hover_owner
			if is_instance_valid(hovering) and _cards.is_ancestor_of(hovering): hovering._stop_collection_hover()
			_print_on_paper(_cards)
		else:
			RenderingServer.canvas_item_set_parent(_cards.get_canvas_item(), _panel.get_canvas_item())
		var behavior := MOUSE_BEHAVIOR_INHERITED if value == 1.0 else MOUSE_BEHAVIOR_DISABLED
		_panel.mouse_behavior_recursive = behavior
		for item in _header: item.mouse_behavior_recursive = behavior
		sync_bookmarks()
		_screen.z_as_relative = not moving
		_screen.z_index = FLOAT_Z if moving else 0
	# 镜头与书共用一条时间轴。合书先转动封面再离屏，不随快速上移的视角提前被裁掉。
	var lift := 1.0 - smoothstep(RELEASE_END, SWING_END, value)
	_screen.position.y = roundf(_rest_y - _panel.global_position.y - LIFT * lift) if moving else 0.0
	_shadow.position = REST_SHADOW + Vector2(6, 10) * lift
	_travel = 1.0 - smoothstep(0.0, ENTER_END, value)
	_unfasten(smoothstep(ENTER_END, RELEASE_END, value))
	if value < SWING_END:
		_swing(inverse_lerp(RELEASE_END, SWING_END, maxf(value, RELEASE_END)))
	else:
		_settle(inverse_lerp(SWING_END, 1.0, value))
