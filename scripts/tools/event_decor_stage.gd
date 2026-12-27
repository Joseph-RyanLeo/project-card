extends Control

## 只在编辑器接收鼠标。屏幕命中通过相机射线还原到网格局部空间。
signal selected(index: int)
signal changed
signal before_edit
signal place_requested(point: Vector2)
signal brush_cancelled

const View = preload("res://scripts/ui/event_decor_view.gd")
const Table = preload("res://scripts/ui/event_card_table.gd")
const Data = preload("res://scripts/data/event_decor.gd")
const Art = preload("res://scripts/ui/tabletop_art.gd")
const DECK := Rect2(Table.DECK_POSITION, Vector2(166,153)) # 原始牌堆占地
const HEADER_ZONES := [Rect2(46,14,111,20), Rect2(170,14,164,20), Rect2(650,6,166,29)]
const GOLD := Color("ffd282")
const THUMB_SIZE := 128 # 单格缩略图边长，单位为像素
const THUMB_COLUMNS := 16 # 每行放 16 件，让两百多件摆件的图集两边都不超过 2048 像素
const WORLD = preload("res://scenes/ui/WoodWorld.tscn")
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
var selection: Array[int] = []
var preview_map := "twisted_vein"
var weather_preview := 0
var brush := {}
var _brush_node: MeshInstance3D
var _cursor := Vector2(-1000,-1000)
var _box_start := Vector2.ZERO
var _box_end := Vector2.ZERO
var _box_selection: Array[int] = []
var _originals := {}
var props: Array = []
var guides := true
var snap := false
var editing := false
var dragging := 0
var _start: Vector2
var _recorded := false
var _pick_meshes := {}


func _ready() -> void:
	size = Table.TABLE_SIZE
	# 用独立光源驱动托盘与摆件，不触碰暂停中的对局和随机流。
	var rig := WORLD.instantiate() as TextureRect
	lighting = rig as Lighting
	lighting.self_modulate.a = 0.0 # 保持独立天气时钟可见运行，桌面图像只在全桌窗口显示
	add_child(lighting)
	lighting.table.size = Vector2i(128,124) # 关闭全桌预览时只绘制低采样底图，托盘仍按原精度独立取景
	var overlay := lighting.get_node("EdgeEmbers") as CanvasLayer
	overlay.hide() # 编辑器不叠加正式画面的全屏火星
	lighting.visibility_changed.connect(func(): overlay.hide())
	set_preview_map(preview_map)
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
	mouse_exited.connect(func():
		_cursor = Vector2(-1000,-1000)
		_update_brush())


func set_page(key: String) -> void:
	var scope := key.trim_prefix(Data.DETAIL)
	if scope != "global":
		var pack := scope.get_slice("/", 1)
		set_preview_map(ShortMazeRunState.MINE if pack == "tutorial" else pack)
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


# 预览地图与正式关卡键分离；旧光照尚未接入某地图时不把未知键交给灯光表。
func set_preview_map(value: String) -> bool:
	preview_map = value
	var available := Lighting.LIGHTS.has(value)
	lighting.set_period(period, false, value if available else ShortMazeRunState.MINE)
	set_weather_preview(0)
	return available


func set_weather_preview(value: int) -> void:
	weather_preview = value
	lighting.set_weather_preview(value)
	# 托盘与摆件视图直接读取该独立灯光的天气索引。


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


func show_layout(layout: Dictionary, editable: bool, scope := "") -> void:
	dragging = 0
	editing = editable
	set_brush({})
	props = layout.get("props", [])
	view.show_layout({"props":[]} if not draw_ui.visible and layout.is_empty() else layout, scope)
	select(-1)


func select(value: int) -> void:
	set_selection([value] if value >= 0 and value < props.size() else [])


func set_selection(values: Array) -> void:
	selection.clear()
	for value: int in values:
		if value >= 0 and value < props.size() and not selection.has(value): selection.append(value)
	index = selection.back() if not selection.is_empty() else -1
	layer.queue_redraw()


func editable_selection() -> Array[int]:
	var result: Array[int] = []
	for i in selection:
		if not props[i].locked: result.append(i)
	return result


func set_brush(value: Dictionary) -> void:
	brush = value.duplicate(true)
	if is_instance_valid(_brush_node):
		_brush_node.free()
		_brush_node = null
	if not brush.is_empty():
		_brush_node = MeshInstance3D.new()
		_brush_node.mesh = view.asset_mesh(brush.asset)
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.albedo_color = Color(GOLD, 0.38)
		_brush_node.material_override = paint
		_brush_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		view.get_node("TableView/Mine").add_child(_brush_node)
		_update_brush()
	layer.queue_redraw()


func _update_brush() -> void:
	if not is_instance_valid(_brush_node): return
	var at := placement(_cursor - View.INNER.position)
	_brush_node.position = view.floor_point(at)
	_brush_node.rotation_degrees.y = brush.yaw
	_brush_node.scale = Vector3.ONE * float(brush.scale) * 0.01
	_brush_node.visible = _has_point(_cursor) and editing
	view.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	layer.queue_redraw()


func translate_selection(delta: Vector2, originals: Dictionary = {}, use_snap := true) -> void:
	var low := Vector2(-INF, -INF)
	var high := Vector2(INF, INF)
	var items := editable_selection()
	if items.is_empty(): return
	for i in items:
		var item: Dictionary = originals.get(i, props[i])
		low = low.max(Vector2(Data.LIMITS.x[0] - item.x, Data.LIMITS.y[0] - item.y))
		high = high.min(Vector2(Data.LIMITS.x[1] - item.x, Data.LIMITS.y[1] - item.y))
	# 整组只吸附主物件的位移，并统一限界，避免破坏物件之间的间距。
	if snap and use_snap:
		var anchor_id: int = index if items.has(index) else items[0]
		var anchor: Dictionary = originals.get(anchor_id, props[anchor_id])
		delta = (Vector2(anchor.x, anchor.y) + delta).snapped(Vector2(8,8)) - Vector2(anchor.x,anchor.y)
	delta = delta.clamp(low, high)
	for i in items:
		var item: Dictionary = originals.get(i, props[i]).duplicate()
		props[i].x = item.x + delta.x
		props[i].y = item.y + delta.y
	update_item()


# 数值面板以主选物件为基准做同量调整，锁定物件不参与。
func adjust_selection(field: String, value: float) -> void:
	var items := editable_selection()
	if items.is_empty() or index < 0: return
	var delta := value - float(props[index][field])
	if field in ["x", "y"]:
		translate_selection(Vector2(delta,0) if field == "x" else Vector2(0,delta),{},false)
		return
	if field not in ["yaw", "pitch", "roll"]:
		var low := -INF
		var high := INF
		for i in items:
			low = maxf(low, Data.LIMITS[field][0] - props[i][field])
			high = minf(high, Data.LIMITS[field][1] - props[i][field])
		delta = clampf(delta,low,high)
	for i in items:
		props[i][field] = wrapf(props[i][field] + delta, -180,180) if field in ["yaw","pitch","roll"] else props[i][field] + delta
	update_item()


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
	if dragging == -1:
		var rect := Rect2(_box_start, _box_end - _box_start).abs()
		layer.draw_rect(rect, Color(GOLD,0.12))
		layer.draw_rect(rect, GOLD, false, 1.0)
	for selected_index in selection:
		if props[selected_index].hidden: continue
		var box := _bounds(view.instances[selected_index])
		var warning := "" if view.get_rect().encloses(box) else "可能超出画面"
		for i in zones.size():
			if box.intersects(zones[i]):
				warning = "可能遮挡顶栏" if i < HEADER_ZONES.size() else ("可能遮挡牌堆" if draw_ui.visible else "可能遮挡牌面或正文")
				break
		var shade := GOLD if warning.is_empty() else Color("ff896e")
		layer.draw_rect(box, Color(shade, 0.7), false, 1.0)
		for corner: Vector2 in [box.position, box.end, Vector2(box.position.x,box.end.y), Vector2(box.end.x,box.position.y)]:
			layer.draw_circle(corner, 2 if selected_index != index else 3, shade)
		if selected_index == index and not warning.is_empty():
			layer.draw_string(get_theme_default_font(), Vector2(341,332), warning, HORIZONTAL_ALIGNMENT_CENTER, 260, 14, shade)
	if not brush.is_empty() and _has_point(_cursor):
		var at := placement(_cursor - View.INNER.position) + View.INNER.position
		layer.draw_line(at - Vector2(9,0), at + Vector2(9,0), GOLD)
		layer.draw_line(at - Vector2(0,9), at + Vector2(0,9), GOLD)


func placement(point: Vector2) -> Vector2:
	if snap: point = point.snapped(Vector2(8,8))
	return point.clamp(Vector2(Data.LIMITS.x[0],Data.LIMITS.y[0]), Vector2(Data.LIMITS.x[1],Data.LIMITS.y[1]))


func _pick_shape(mesh: Mesh) -> TriangleMesh:
	if not _pick_meshes.has(mesh):
		var faces := PackedVector3Array()
		for i in mesh.get_surface_count():
			# 矿脉的平面接触阴影不属于可选中的实体。
			if mesh.surface_get_material(i).resource_name == "Ground contact": continue
			var arrays := mesh.surface_get_arrays(i)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: Variant = arrays[Mesh.ARRAY_INDEX]
			if indices == null or indices.is_empty():
				faces.append_array(vertices)
			else:
				for idx: int in indices: faces.append(vertices[idx])
		var shape := TriangleMesh.new()
		shape.create_from_faces(faces)
		_pick_meshes[mesh] = shape
	return _pick_meshes[mesh]


func _hit(point: Vector2, cycle := false) -> int:
	var pixel := (point - view.position) * Vector2(view.viewport.size) / view.size
	var origin := view.camera.project_ray_origin(pixel)
	var direction := view.camera.project_ray_normal(pixel)
	var nearest := INF
	var picked := -1
	var hits: Array = []
	for i in props.size():
		var node := view.instances[i]
		if not node.visible or not _bounds(node).has_point(point): continue
		var inverse := node.transform.affine_inverse()
		var hit := _pick_shape(node.mesh).intersect_ray(inverse * origin, inverse.basis * direction)
		if hit.is_empty(): continue
		# 各物件缩放不同，必须变回同一个世界再比较命中距离。
		var point_3d: Vector3 = node.transform * Vector3(hit.position)
		var depth := direction.dot(point_3d - origin)
		if cycle and not props[i].locked: hits.append({"index":i,"depth":depth})
		if depth < nearest:
			nearest = depth
			picked = -1 if props[i].locked else i
	if cycle and not hits.is_empty():
		hits.sort_custom(func(a, b): return a.depth < b.depth)
		for i in hits.size():
			if hits[i].index == index: return hits[(i+1)%hits.size()].index
		return hits[0].index
	return picked


func _has_point(point: Vector2) -> bool:
	# 左右探出木框的部分也可拖动，顶部和底部留给编辑器按钮。
	return Rect2(Vector2(-18,0),size + Vector2(36,7)).has_point(point)


func _gui_input(event: InputEvent) -> void:
	if not editing: return
	if event is InputEventMouse:
		_cursor = event.position
		_update_brush()
	if event is InputEventMouseButton:
		var button: int = event.button_index
		if event.pressed and button in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			var focus := get_viewport().gui_get_focus_owner()
			if is_instance_valid(focus): focus.release_focus()
		if not brush.is_empty():
			if not event.pressed: return
			if button == MOUSE_BUTTON_RIGHT:
				set_brush({})
				brush_cancelled.emit()
			elif button == MOUSE_BUTTON_LEFT:
				place_requested.emit(placement(event.position - View.INNER.position))
			elif button in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				var step := 1 if button == MOUSE_BUTTON_WHEEL_UP else -1
				if event.ctrl_pressed or event.meta_pressed: brush.scale = clampf(brush.scale + step*5,5,300)
				else: brush.yaw = wrapf(brush.yaw + step*(1 if event.shift_pressed else 15),-180,180)
				_update_brush()
			accept_event()
			return
		if button in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			if not event.pressed:
				if dragging == -1 and button == MOUSE_BUTTON_LEFT:
					var rect := Rect2(_box_start,_box_end-_box_start).abs()
					var values: Array = _box_selection.duplicate()
					if rect.size.length() >= 3:
						for i in props.size():
							if not props[i].hidden and not props[i].locked and rect.intersects(_bounds(view.instances[i])) and not values.has(i): values.append(i)
					set_selection(values)
					selected.emit(index)
				if dragging in [button,-1]: dragging = 0
				layer.queue_redraw()
				return
			var hit := _hit(event.position,event.alt_pressed)
			_start = event.position
			_recorded = false
			if hit < 0:
				if button != MOUSE_BUTTON_LEFT: return
				_box_selection.assign(selection if event.shift_pressed else [])
				if not event.shift_pressed: select(-1)
				_box_start = event.position
				_box_end = _box_start
				dragging = -1
				selected.emit(index)
				return
			if event.shift_pressed:
				var values: Array = selection.duplicate()
				if values.has(hit): values.erase(hit)
				else: values.append(hit)
				set_selection(values)
			elif event.alt_pressed or not selection.has(hit): select(hit)
			selected.emit(index)
			if not selection.has(hit): return
			dragging = button
			_originals.clear()
			for i in editable_selection(): _originals[i] = props[i].duplicate()
		elif button in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and event.pressed and not editable_selection().is_empty():
			before_edit.emit()
			var signum := 1 if button == MOUSE_BUTTON_WHEEL_UP else -1
			var field := "scale" if event.ctrl_pressed or event.meta_pressed else "yaw"
			adjust_selection(field, props[index][field] + signum * (5 if field == "scale" else 1 if event.shift_pressed else 15))
			accept_event()
	elif event is InputEventMouseMotion:
		if dragging == -1:
			_box_end = event.position
			layer.queue_redraw()
			return
		if dragging == 0 or editable_selection().is_empty(): return
		var delta: Vector2 = event.position - _start
		if not _recorded:
			if delta.length() < (4 if dragging == MOUSE_BUTTON_RIGHT else 1): return
			before_edit.emit()
			_recorded = true
		if dragging == MOUSE_BUTTON_LEFT: translate_selection(delta, _originals)
		else:
			for i in _originals:
				props[i].pitch = wrapf(_originals[i].pitch + delta.y,-180,180)
				props[i].roll = wrapf(_originals[i].roll - delta.x,-180,180)
			update_item()


static func thumbnail_region(index_in_atlas: int) -> Rect2:
	var row := floori(float(index_in_atlas) / THUMB_COLUMNS)
	return Rect2(index_in_atlas % THUMB_COLUMNS * THUMB_SIZE, row * THUMB_SIZE, THUMB_SIZE, THUMB_SIZE)


# 一次渲染整张素材缩略图集，各按钮复用同一张视口纹理。
func thumbnails() -> SubViewport:
	var atlas := SubViewport.new()
	atlas.own_world_3d = true
	atlas.transparent_bg = true
	var rows := ceili(float(Data.ASSETS.size()) / THUMB_COLUMNS)
	atlas.size = Vector2i(THUMB_COLUMNS, rows) * THUMB_SIZE
	atlas.render_target_update_mode = SubViewport.UPDATE_ONCE
	atlas.gui_disable_input = true
	add_child(atlas)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.size = THUMB_COLUMNS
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
		var center := (thumbnail_region(i).get_center() - Vector2(atlas.size) * 0.5) / THUMB_SIZE
		node.position = camera.basis * Vector3(center.x, -center.y, 0) - box.get_center() * node.scale
		atlas.add_child(node)
		i += 1
	return atlas
