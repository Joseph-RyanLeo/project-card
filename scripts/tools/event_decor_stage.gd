extends Control

## 只在编辑器接收鼠标。屏幕命中通过相机射线还原到网格局部空间。
signal selected(index: int)
signal changed
signal before_edit
signal layer_requested(point: Vector2)

const View = preload("res://scripts/ui/event_decor_view.gd")
const Table = preload("res://scripts/ui/event_card_table.gd")
const Data = preload("res://scripts/data/event_decor.gd")
const Art = preload("res://scripts/ui/tabletop_art.gd")
const DECK := Rect2(Table.DECK_POSITION, Vector2(166,153)) # 原始牌堆占地
const HEADER_ZONES := [Rect2(46,14,111,20), Rect2(170,14,164,20), Rect2(650,6,166,29)]
const GOLD := Color("ffd282")
const Lighting = preload("res://scripts/ui/table_lighting.gd")
var lighting: Lighting
var period: int = ShortMazeRunState.Period.DAWN
var draw_ui: Control
var header: Table.Header
var detail_ui: Table
var _sample_event := {}
var view: View
var layer: Control
var index := -1
var props: Array = []
var guides := true
var snap := false
var editing := false
var dragging := 0
var _start: Vector2
var _initial: Dictionary
var _recorded := false
var _faces := {}


func _ready() -> void:
	size = Table.TABLE_SIZE
	# 用独立光源驱动托盘与摆件，不触碰暂停中的对局和随机流。
	var rig := Art.Tray.LAYER.instantiate() as TextureRect
	rig.set_script(Lighting)
	lighting = rig as Lighting
	lighting.hide()
	lighting.get_node("Table").size = Vector2i(128, 124) # 只用原相机反投影灯位，实际画面由托盘取景
	add_child(lighting)
	lighting.set_period(period, false)
	var tray := Art.tray(self, lighting)
	draw_ui = Control.new()
	draw_ui.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	add_child(draw_ui)
	header = Table.Header.new()
	draw_ui.add_child(header)
	var stack := tray.mount_deck(Rect2(DECK.position, EventCardView.CARD_SIZE))
	draw_ui.visibility_changed.connect(func(): stack.visible = draw_ui.visible)
	var card := EventCardView.new()
	card.tarot_back = preload("res://assets/events/tarot/moon.png")
	card.material = lighting.tarot_gold
	card.disabled = true
	card.position = DECK.position
	card.mouse_filter = MOUSE_FILTER_IGNORE
	draw_ui.add_child(card)
	view = Table.MINE_DECOR.instantiate()
	view.bind_tray(tray)
	add_child(view)
	layer = Control.new()
	layer.position = view.position
	layer.size = view.size
	layer.clip_contents = true
	layer.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(layer)
	layer.draw.connect(_guides)


func set_page(key: String) -> void:
	var scope := key.trim_prefix(Data.DETAIL)
	var day := int(scope.get_slice("/",2)) if Data.is_level(scope) else 1
	var battle := scope.begins_with("battle/")
	draw_ui.visible = not key.begins_with(Data.DETAIL)
	if is_instance_valid(detail_ui):
		detail_ui.free()
		detail_ui = null
	if draw_ui.visible:
		header.preview_day(day,period)
	else:
		_show_detail(day,battle)


func set_period(value: int) -> void:
	period = value
	lighting.set_period(period)
	var active_header := header if draw_ui.visible else detail_ui._tabletop_header
	active_header.preview_period(period)


func _show_detail(day: int, battle: bool) -> void:
	# 复用正式详情板的纸面、正面牌和滚动区，示例不连接任何玩法回调。
	detail_ui = Table.new()
	detail_ui.external_tray = true
	detail_ui.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	add_child(detail_ui)
	move_child(detail_ui,view.get_index())
	var sample := {"name":"战斗遭遇","kind":"battle","description":"可以先调整我方阵容，准备后点击右下方开始战斗。"}
	if not battle:
		if _sample_event.is_empty():
			var stories := preload("res://scripts/data/maze_story_event_service.gd").new()
			if stories.load_config():
				for event: Dictionary in stories.config.events:
					if event.path_id == "bone_tower":
						_sample_event = event
						break
		if not _sample_event.is_empty(): sample = _sample_event
	detail_ui.show_detail_immediately()
	detail_ui.show_selected(sample)
	detail_ui._tabletop_header.preview_day(day,period)
	detail_ui.detail_body.add_child(Table.paper_label(sample.name))
	detail_ui.detail_body.add_child(Table.paper_label(sample.description))
	for option: Dictionary in sample.get("options",[]):
		var button := preload("res://scripts/ui/story_option_button.gd").new()
		button.text = option.label
		button.add_theme_stylebox_override("normal",ThemeDB.get_default_theme().get_stylebox("normal","Button"))
		button.add_theme_font_size_override("font_size",15)
		button.focus_mode = FOCUS_NONE
		detail_ui.detail_body.add_child(button)


func show_layout(layout: Dictionary, editable: bool) -> void:
	dragging = 0
	editing = editable
	props = layout.get("props", [])
	view.show_layout({"props":[]} if not draw_ui.visible and layout.is_empty() else layout)
	select(-1)


func select(value: int) -> void:
	index = value
	layer.queue_redraw()


func update_item() -> void:
	view.place_all(props)
	layer.queue_redraw()
	changed.emit()


func _bounds(node: MeshInstance3D) -> Rect2:
	var bounds := Rect2()
	for i in 8:
		var point := node.transform * node.get_aabb().get_endpoint(i)
		var at := view.to_board(point)
		bounds = Rect2(at, Vector2.ZERO) if i == 0 else bounds.expand(at)
	return bounds


func selected_bounds() -> Rect2:
	return _bounds(view.instances[index])


func _guides() -> void:
	if not editing: return
	layer.draw_set_transform(-layer.position)
	var zones := HEADER_ZONES.duplicate()
	if draw_ui.visible:
		zones.append(DECK)
	else:
		zones.append(Rect2(Table.SELECTED_POSITION,EventCardView.CARD_SIZE))
		zones.append(Rect2(Table.DETAIL_POSITION,Table.DETAIL_SIZE))
	if guides:
		for zone: Rect2 in zones: layer.draw_rect(zone.grow(3),Color("ffcc8280"),false,1.5)
		layer.draw_rect(View.INNER, Color("ffcc8266"), false)
	if index < 0 or props[index].hidden: return
	var box := selected_bounds()
	var warning := "" if view.get_rect().encloses(box) else "可能超出画面"
	for i in zones.size():
		if box.intersects(zones[i]):
			warning = "可能遮挡顶栏" if i < HEADER_ZONES.size() else ("可能遮挡牌堆" if draw_ui.visible else "可能遮挡牌面或正文")
			break
	var shade := GOLD if warning.is_empty() else Color("ff896e")
	layer.draw_rect(box, Color(shade, 0.46), false, 1.0)
	for corner: Vector2 in [box.position, box.end, Vector2(box.position.x,box.end.y), Vector2(box.end.x,box.position.y)]:
		layer.draw_circle(corner, 3, shade)
	if not warning.is_empty():
		layer.draw_string(get_theme_default_font(), Vector2(341, 332), warning, HORIZONTAL_ALIGNMENT_CENTER, 220, 15, shade)


func _hit(point: Vector2, prefer_selected := false) -> int:
	var pixel := (point - view.position) * Vector2(view.viewport.size) / view.size
	var origin := view.camera.project_ray_origin(pixel)
	var direction := view.camera.project_ray_normal(pixel)
	# 层级与绘制顺序一致。右键允许操作已从列表选中、被完全遮住的摆件。
	var order := range(props.size() - 1, -1, -1)
	if prefer_selected and index >= 0:
		order.erase(index)
		order.push_front(index)
	for i: int in order:
		var node := view.instances[i]
		if not node.visible or props[i].locked or not _bounds(node).has_point(point): continue
		var inverse := node.transform.affine_inverse()
		var start := inverse * origin
		var ray := inverse.basis * direction
		if not _faces.has(node.mesh): _faces[node.mesh] = node.mesh.get_faces()
		var faces: PackedVector3Array = _faces[node.mesh]
		for j in range(0, faces.size(), 3):
			var hit: Variant = Geometry3D.ray_intersects_triangle(start, ray, faces[j], faces[j+1], faces[j+2])
			if hit != null: return i
	return -1


func _gui_input(event: InputEvent) -> void:
	if not editing: return
	if event is InputEventMouseButton:
		var button: int = event.button_index
		if button in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			if not event.pressed:
				if dragging == button:
					dragging = 0
					if button == MOUSE_BUTTON_RIGHT and not _recorded and index >= 0:
						layer_requested.emit(event.position)
				return
			dragging = 0
			select(_hit(event.position, button == MOUSE_BUTTON_RIGHT))
			selected.emit(index)
			if index < 0: return
			dragging = button
			_start = event.position
			_initial = props[index].duplicate()
			_recorded = false
		elif button in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and event.pressed and index >= 0 and not props[index].locked:
			before_edit.emit()
			var signum := 1 if button == MOUSE_BUTTON_WHEEL_UP else -1
			var prop: Dictionary = props[index]
			if event.ctrl_pressed or event.meta_pressed: prop.scale = clampf(prop.scale + signum * 5, 5, 300)
			else: prop.yaw = wrapf(prop.yaw + signum * (1 if event.shift_pressed else 15), -180, 180)
			update_item()
	elif event is InputEventMouseMotion and dragging != 0 and index >= 0:
		var delta: Vector2 = event.position - _start
		if not _recorded:
			if delta.length() < (4 if dragging == MOUSE_BUTTON_RIGHT else 1): return
			before_edit.emit()
			_recorded = true
		var prop: Dictionary = props[index]
		if dragging == MOUSE_BUTTON_LEFT:
			var pos := Vector2(_initial.x, _initial.y) + delta
			if snap: pos = pos.snapped(Vector2(8,8))
			prop.x = clampf(pos.x, 0, View.INNER.size.x)
			prop.y = clampf(pos.y, 0, View.INNER.size.y)
		else:
			prop.pitch = wrapf(_initial.pitch + delta.y, -180, 180)
			prop.roll = wrapf(_initial.roll - delta.x, -180, 180)
		update_item()


# 一次渲染整张素材缩略图集，各按钮复用同一张视口纹理。
func thumbnails() -> SubViewport:
	var atlas := SubViewport.new()
	atlas.own_world_3d = true
	atlas.transparent_bg = true
	var rows := ceili(Data.ASSETS.size() / 8.0)
	atlas.size = Vector2i(1024, rows * 128)
	atlas.render_target_update_mode = SubViewport.UPDATE_ONCE
	atlas.gui_disable_input = true
	add_child(atlas)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.size = 8
	camera.rotation_degrees.x = -38
	camera.position = camera.basis.z * 14
	atlas.add_child(camera)
	var i := 0
	for asset: String in Data.ASSETS:
		var node := view.make_instance(asset)
		var box := node.get_aabb()
		var span := 0.0
		for j in 8:
			var extent := camera.basis.inverse() * (box.get_endpoint(j) - box.get_center())
			span = maxf(span, maxf(absf(extent.x), absf(extent.y)))
		node.scale = Vector3.ONE * (0.42 / maxf(span, 0.001))
		node.position = camera.basis * Vector3(i%8 - 3.5, (rows - 1) * 0.5 - floori(i / 8.0), 0) - box.get_center() * node.scale
		atlas.add_child(node)
		i += 1
	return atlas
