extends "res://scripts/ui/book_cover_transition.gd"

## 世界仍负责原生命中与拖拽。只把纸面控件的绘制指向书内画布，让它们留在战场所在的 Viewport。
const STAGE_SIZE := Vector2(1024, 513) # 高度与原稿单页同为奇数，书脊两边均落在整像素上
const OPEN_SECONDS := RELEASE + SWING + SETTLE # 书在桌上原位解扣、翻开和回弹的总秒数
const RELEASE_END := RELEASE / OPEN_SECONDS # 解扣结束后翻开封皮
const SWING_END := (RELEASE + SWING) / OPEN_SECONDS # 翻到左侧后回弹
const Lighting = preload("res://scripts/ui/table_lighting.gd")

static var _leaf_warmed := false
var openness := 1.0
var _panel: Control
var _cards: Control
var _section_ink: Node2D
var _header: Array[Control]
var _lighting: Lighting
var _shadow: TextureRect
var _bookmark_shake: Tween
var _scene_sun: DirectionalLight3D
var _scene_torches: Array[OmniLight3D] = []


func bind_table(panel: Control, paper: Rect2, stack_size: Vector2, cards: Control,
		printed: Array[Control], header: Array[Control]) -> void:
	name = "RunCollectionBook"
	mouse_filter = MOUSE_FILTER_IGNORE
	_panel = panel
	_cards = cards
	_header = header
	_lighting = panel.find_parent("WorldContent").get_node("WoodWorld")
	_prepare_book(panel.size, paper, stack_size)
	_shadow = _lighting.contact_shadow(_screen)
	_lighting.light_updated.connect(_sync_scene_light)
	_sync_scene_light()
	if not _leaf_warmed and DisplayServer.get_name() != "headless":
		# Compatibility 为带桌面灯光的视口单独编译纸页。随书本首帧画一张透明小纸。
		var leaf := Leaf.new()
		leaf.scale = Vector3.ONE * MODEL_PX
		leaf.prewarm(_view)
		_leaf_warmed = true
	_sync_shadow()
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


func _prepare_book(cover_size: Vector2, paper: Rect2, stack_size: Vector2) -> void:
	size = STAGE_SIZE
	position = Vector2(paper.end.x, paper.get_center().y) - size * 0.5
	_paper = Rect2(paper.position - position, paper.size)
	_stack_margin = stack_size - paper.size * Vector2(2, 1)
	_stack_margin.x *= 0.5
	_prepare(cover_size, self)
	# 横开本的封面比珍藏册更宽。以星盘自身中心补偿比例，保留圆环和方形宝石。
	var seal := _lid.get_node("CelestialSeal") as MeshInstance3D
	seal.scale.x = _model.scale.z / _model.scale.x
	seal.position.x += seal.get_aabb().get_center().x * (1.0 - seal.scale.x)
	_snapshot.gui_disable_input = true
	RenderingServer.viewport_set_parent_viewport(_snapshot.get_viewport_rid(), _view.get_viewport_rid())


func right_page_insert(page: Rect2) -> Control:
	# 实体封面和纸叠由同一个三维视口绘制。书口中间留一道裁切边，
	# 让纸角压在下层纸叠和封皮上，同时不越过上层活动页，也不挡书内卡牌。
	var pocket := Control.new()
	pocket.name = "RightPageInsert"
	pocket.position = Vector2(page.end.x + 4, page.position.y)
	pocket.size = Vector2(_panel.size.x - pocket.position.x + 120, page.size.y)
	pocket.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pocket.clip_contents = true
	pocket.z_index = z_index + 1
	_panel.add_child(pocket)
	return pocket


func _pose() -> void:
	# 实景书的书脊始终贴在收藏区原点。只转封皮与书扣，不沿用局外书的整本入画动作。
	_model.position = Vector3(0, -HINGE * MODEL_PX, 0)


func append_opening(motion: Tween) -> void:
	# 接在镜头回弹之后，收卡和 Esc 翻页沿用同一个 finished 信号。
	motion.tween_method(set_openness, openness, 1.0, OPEN_SECONDS * (1.0 - openness))


func close_on_table() -> void:
	var motion := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale(true)
	motion.tween_method(set_openness, openness, 0.0, (CLOSE + RELEASE) * openness)
	await motion.finished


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


func _sync_shadow() -> void:
	_shadow.position = _lighting.shadow_offset()


func _sync_scene_light() -> void:
	# 局内书保留独立相机和原有尺寸，只把暖色棚灯替换成桌面同一组环境光、主光和火光。
	var camera := _view.get_camera_3d()
	if not _scene_sun:
		for node in _view.get_children():
			if node is DirectionalLight3D: _scene_sun = node
		for source in _lighting.torches:
			var torch := OmniLight3D.new()
			_view.add_child(torch)
			_scene_torches.append(torch)
	camera.environment = _lighting._sky
	# 书册的三盏灯都没有阴影。沿用桌面熄灯时的零能量，避免黄昏和夜晚各编译一套书页材质。
	_scene_sun.basis = _lighting.sun.basis
	_scene_sun.light_color = _lighting.sun.light_color
	_scene_sun.light_energy = _lighting.sun.light_energy
	var center := _lighting.get_global_transform_with_canvas().affine_inverse() * get_global_transform_with_canvas() * (size * 0.5)
	var unit_scale := MODEL_PX * 100.0 # 桌面每米100像素，书的模型单位每像素0.0005米
	for index in _scene_torches.size():
		var source := _lighting.torches[index]
		var torch := _scene_torches[index]
		var pixel: Vector2 = _lighting.ORIGINS[index] - center
		torch.position = Vector3(pixel.x * MODEL_PX, (source.position.y - 0.17) * unit_scale, pixel.y * MODEL_PX)
		torch.light_color = source.light_color
		torch.omni_range = source.omni_range * unit_scale
		torch.omni_attenuation = source.omni_attenuation
		# 距离与范围同步缩小，能量抵消距离衰减的单位变化，避免小尺寸视口被火光照白。
		torch.light_energy = source.light_energy * pow(unit_scale, source.omni_attenuation)
	var edge := _lighting.surface_tint_at(center)
	for ink in _stack_inks: ink.set_shader_parameter("paper_edge_light", Vector3(edge.r, edge.g, edge.b))
	if is_instance_valid(_shadow): _sync_shadow()
	# 火光只需唤醒静止的书。翻页、开合和书签运动时要保留逐帧绘制。
	if _view.render_target_update_mode != SubViewport.UPDATE_ALWAYS:
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func set_openness(value: float) -> void:
	var was_open := openness == 1.0
	var was_moving := animating
	openness = value
	animating = value > 0.0 and value < 1.0
	if was_open != (value == 1.0):
		# 盖上时实卡随书页绘制，摊平后交还主画布，保留跨书口归位及高清悬停。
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
	elif was_moving != animating:
		_sync_rendering()
	_unfasten(smoothstep(0.0, RELEASE_END, value))
	if value < SWING_END:
		_swing(inverse_lerp(RELEASE_END, SWING_END, maxf(value, RELEASE_END)))
	else:
		_settle(inverse_lerp(SWING_END, 1.0, value))
