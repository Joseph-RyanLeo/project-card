class_name CelestialIndicatorController
extends Control

## 指示物共用点按与原生拖动的投放入口；日月星归属小队，哨位归属区域。
const CrtProjection = preload("res://scripts/ui/crt_projection.gd")
const FreeItemPlacement = preload("res://scripts/ui/free_item_placement.gd")
const MapLayout = preload("res://scripts/ui/map_function_layout.gd")
const MapPlinth = preload("res://scripts/ui/map_function_plinth.gd")
const BOARD_TEXTURE: Texture2D = preload("res://assets/ui/board_revision_20261019/indicator_tray.png")
const TRAY_SIZE := Vector2(195, 189) # 指示物板按用户原图195×189像素显示
const TRAY_ROW_GAP: float = 48.0 # 指示物库存格纵向中心间距
const INDICATOR_START_POSITIONS: Array[Vector2] = [Vector2(47, 81), Vector2(83, 78), Vector2(121, 72)] # 月亮、星星、太阳初始位置对齐原稿，玩家手动摆放仍随实例保存
const DROP_TRAVEL := Vector2(0, 6) # 放置时从手持图像中心向下落到卡面的距离
var main: Node
var items: Array[CelestialIndicator] = []
var next_attachment_order: int = 1
var _tray: Control
var _tray_board: TextureRect
var _tray_views: Dictionary = {}
var _event_reward_ids: Array[StringName] = []
var _tray_positions: Dictionary = {} # 实例ID→临时卡板内的左上角位置，进入存档
var _last_positions: Dictionary = {}
var _data: Dictionary = {}
var _preview: CelestialDragPreview
var _native: bool = false
var _native_pointer := Vector2.ZERO
var _map_id := "twisted_vein"
var _manual_tray_ids: Dictionary = {} # 仅手动落回库存的实例固定坐标；默认排列可随地图改变
var _reflowing_defaults := false

func initialize(owner_main: Node) -> void:
	main = owner_main
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = CardDragPreview.DRAG_PREVIEW_Z_INDEX - 1
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tray_board = TextureRect.new()
	_tray_board.name = "CelestialIndicatorTrayBoard"
	_tray_board.texture = BOARD_TEXTURE
	_tray_board.position = Vector2(5, main.COLLECTION_WORLD_TOP) # 与收藏共用世界顶边，整体上移3像素
	_tray_board.size = TRAY_SIZE
	_tray_board.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tray_board.stretch_mode = TextureRect.STRETCH_KEEP
	_tray_board.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tray_board.self_modulate.a = 0.0 # 原生图保留尺寸契约；实物托盘由同桌面3D底座显示
	_tray_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tray_board.z_index = -1
	main.world_content.add_child(_tray_board)
	var plinth := MapPlinth.new()
	plinth.name = "IndicatorMapPlinth"
	plinth.size = TRAY_SIZE
	_tray_board.add_child(plinth)
	var title := Label.new()
	title.text = "指示物"
	title.position = Vector2(20, 11)
	title.size = Vector2(155, 24)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", preload("res://assets/fonts/chill_7.ttf"))
	title.add_theme_font_size_override("font_size", 12) # 顶部铭牌的原生像素字号
	title.add_theme_color_override("font_color", Color("d7c797"))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tray_board.add_child(title)
	_tray = Control.new()
	_tray.position = _tray_board.position
	_tray.size = TRAY_SIZE
	_tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.world_content.add_child(_tray)
	var lighting: Node = main.world_content.get_node_or_null("WoodWorld")
	if lighting != null and lighting.has_signal("map_changed"):
		_map_id = String(lighting.get("map_id"))
		lighting.connect("map_changed", _apply_map_layout)
	_apply_map_layout(_map_id)
	# 当前开发场景提供各一枚用于操作；不作为正式英雄初始库存规则。
	for kind: int in CelestialIndicator.ASTRAL_KINDS:
		var item := CelestialIndicator.new()
		item.kind = kind as CelestialIndicator.Kind
		item.instance_id = StringName("demo_indicator_%d" % kind)
		items.append(item)
		_tray_positions[item.instance_id] = _default_indicator_position(item)
	_sync_tray()

func capture_state() -> Dictionary:
	var encoded: Array[Dictionary] = []
	for item: CelestialIndicator in items:
		encoded.append(item.capture_state())
	var tray_positions: Dictionary = {}
	for item: CelestialIndicator in items:
		var point := _tray_positions.get(item.instance_id, _default_indicator_position(item)) as Vector2
		tray_positions[String(item.instance_id)] = [point.x, point.y]
	return {
		"items": encoded,
		"next_attachment_order": next_attachment_order,
		"tray_positions": tray_positions,
		"manual_tray_ids": _manual_tray_ids.keys(),
	}

func restore_state(state: Dictionary) -> void:
	cancel_carry()
	items.clear()
	_tray_positions.clear()
	_manual_tray_ids.clear()
	for value: Dictionary in state.get("items", []):
		var item := CelestialIndicator.from_state(value)
		if item != null:
			items.append(item)
	var encoded_positions := state.get("tray_positions", {}) as Dictionary
	for index: int in items.size():
		var item := items[index]
		var point_value: Variant = encoded_positions.get(String(item.instance_id), null)
		if point_value is Array and (point_value as Array).size() == 2:
			var point := Vector2(float(point_value[0]), float(point_value[1]))
			if point.is_finite():
				_tray_positions[item.instance_id] = _clamp_tray_position(item, point)
				# 旧档没有手摆标记；仅把已知默认落点识别为默认，其余落点保留。
				var manual: bool = String(item.instance_id) in state.get("manual_tray_ids", []) if state.has("manual_tray_ids") else not _is_known_default(item, point)
				if manual: _manual_tray_ids[item.instance_id] = true
		if not _tray_positions.has(item.instance_id):
			_tray_positions[item.instance_id] = _default_indicator_position(item)
		elif not _manual_tray_ids.has(item.instance_id):
			_tray_positions[item.instance_id] = _default_indicator_position(item)
	next_attachment_order = maxi(1, int(state.get("next_attachment_order", 1)))
	_last_positions.clear()
	_sync_tray()


func _apply_map_layout(map_id: String) -> void:
	if map_id == _map_id and _tray_board.position == MapLayout.for_map(map_id).stock: return
	if not _data.is_empty(): cancel_carry()
	_map_id = map_id
	_tray_board.position = MapLayout.for_map(map_id).stock
	_tray.position = _tray_board.position
	for item: CelestialIndicator in items:
		if not _manual_tray_ids.has(item.instance_id):
			_tray_positions[item.instance_id] = _default_indicator_position(item)
	_reflowing_defaults = true
	_sync_tray()
	_reflowing_defaults = false
	# 哨位同样只重排尚未手摆的库存；不刷新迷宫，避免覆盖编辑预览当前地图。
	if main.maze_controller != null:
		main.maze_controller._refresh_sentry_views(main.current_phase == main.GamePhase.PREPARE)


func _is_known_default(item: CelestialIndicator, point: Vector2) -> bool:
	if item.kind < INDICATOR_START_POSITIONS.size() and point == INDICATOR_START_POSITIONS[item.kind]: return true
	for layout: Dictionary in MapLayout.MAPS.values():
		if item.kind < layout.astral.size() and point == layout.astral[item.kind]: return true
	return false

func _rows() -> Array:
	return [main.front_row, main.back_row]

func _deployed_ids() -> Dictionary:
	var result: Dictionary = {}
	for row: BattlefieldRow in _rows():
		for slot: BoardSlot in row.get_squads():
			for attachment: Dictionary in slot.get_squad_data().indicator_attachments:
				result[(attachment["indicator"] as CelestialIndicator).instance_id] = true
	return result

func _sync_tray() -> void:
	if main == null or _tray == null:
		return
	var deployed := _deployed_ids()
	var retained: Dictionary = {}
	var reappeared: Dictionary = {}
	for index: int in items.size():
		var item := items[index]
		if deployed.has(item.instance_id):
			continue
		retained[item.instance_id] = true
		var view := _tray_views.get(item.instance_id) as CelestialIndicatorView
		if not is_instance_valid(view):
			reappeared[item.instance_id] = true
			view = CelestialIndicatorView.new()
			view.indicator_data = item
			view.drag_enabled = true
			_tray.add_child(view)
			view.click_carry_requested.connect(begin_click_carry)
			view.position = _tray_positions.get(item.instance_id, _default_indicator_position(item)) as Vector2
			_tray_views[item.instance_id] = view
			view.visible = item.instance_id not in _event_reward_ids
			if _last_positions.has(item.instance_id):
				view.play_drop_feedback(_last_positions[item.instance_id])
		else:
			view.position = _tray_positions.get(item.instance_id, _default_indicator_position(item)) as Vector2
	for id: Variant in _tray_views.keys():
		if not retained.has(id):
			(_tray_views[id] as Control).queue_free()
			_tray_views.erase(id)
	for id: StringName in _tray_views:
		var view := _tray_views[id] as Control
		if _manual_tray_ids.has(id) and not reappeared.has(id): continue
		var point := find_inventory_position(view.size, view.position, id)
		if point.is_finite():
			_tray_positions[id] = point
			view.position = point

func _process(_delta: float) -> void:
	if main == null:
		return
	var preparing: bool = main.current_phase == main.GamePhase.PREPARE
	_tray.visible = preparing
	if not preparing:
		_tray_board.visible = false
		if not _data.is_empty():
			cancel_carry()
		return
	_tray_board.visible = true
	for row: BattlefieldRow in _rows():
		for slot: BoardSlot in row.get_squads():
			for attachment: Dictionary in slot.get_squad_data().indicator_attachments:
				var id: StringName = (attachment["indicator"] as CelestialIndicator).instance_id
				var view := slot.get_celestial_indicator(id)
				if is_instance_valid(view):
					_last_positions[id] = view._indicator_visual.get_global_transform_with_canvas() * (view.size * 0.5)

func begin_click_carry(data: Dictionary, pointer: Vector2) -> void:
	if main.current_phase != main.GamePhase.PREPARE or not _data.is_empty() or not main._click_carry_data.is_empty():
		return
	_data = data
	_native = false
	_preview = CelestialDragPreview.new()
	_preview.configure(data)
	main.add_child(_preview)
	_preview.global_position = pointer
	_preview.continue_pickup()
	(data["source_view"] as Control).visible = false


func is_click_carrying() -> bool:
	return not _native and not _data.is_empty()


func move_click_carry(pointer: Vector2) -> void:
	if is_click_carrying() and is_instance_valid(_preview): _preview.global_position = pointer

func _notification(what: int) -> void:
	if main == null:
		return
	if what == NOTIFICATION_DRAG_BEGIN:
		var value: Variant = get_viewport().gui_get_drag_data()
		if value is Dictionary and value.get("kind") in [&"celestial_indicator", &"sentry_indicator"]:
			_data = value
			_native = true
			_native_pointer = CrtProjection.viewport_mouse(get_viewport())
			_preview = _data["preview"] as CelestialDragPreview
			get_parent().move_child(self, get_parent().get_child_count() - 1)
			mouse_filter = Control.MOUSE_FILTER_STOP
	elif what == NOTIFICATION_DRAG_END and _native:
		if not _data.is_empty():
			_end_carry(get_viewport().gui_is_drag_successful())
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_native = false

func _input(event: InputEvent) -> void:
	if _data.is_empty():
		return
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT) or (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE):
		var was_native := _native
		cancel_carry()
		if was_native and get_viewport().gui_is_dragging():
			get_viewport().gui_cancel_drag()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		if _native:
			_native_pointer = event.position
			return
		move_click_carry(event.position)
	elif _native and event is InputEventMouseButton:
		_native_pointer = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		finish_drop(event.position)
		get_viewport().set_input_as_handled()

func _can_drop_data(_point: Vector2, value: Variant) -> bool:
	if _data.is_empty() or not value is Dictionary or value.get("kind") not in [&"celestial_indicator", &"sentry_indicator"]:
		return false
	# 使用同一Viewport中输入事件记录的指针；GUI预检和提交不能另取一套坐标。
	return not _resolve_drop_target(_get_carry_pointer_position()).is_empty()

func _drop_data(_point: Vector2, _value: Variant) -> void:
	finish_drop()

func _find_target(
	center: Vector2,
	item: CelestialIndicator,
	pointer_global: Vector2
) -> Dictionary:
	var mask: Texture2D = CelestialIndicatorStyle.PLACEMENT_MASKS[item.kind]
	for row: BattlefieldRow in _rows():
		for slot: BoardSlot in row._get_visible_real_slots():
			var squad := slot.get_squad_data()
			if squad.has_indicator(item.kind) and slot != _data.get("source_slot"):
				continue
			var card := slot.get_card_view(squad.get_effect_source())
			if card == null:
				continue
			var card_transform := card.get_global_transform_with_canvas()
			var center_card_position := card_transform.affine_inverse() * center
			if not Rect2(Vector2.ZERO, card.card_size).has_point(center_card_position):
				continue
			var snapped_center := CardView.find_nearest_attachment_center(
				mask,
				mask.get_size(),
				center_card_position,
				DROP_TRAVEL
			)
			if snapped_center.is_finite():
				return {"slot": slot, "position": snapped_center}
	return {}


func _default_indicator_position(item: CelestialIndicator) -> Vector2:
	return _default_tray_position(items.find(item)) if CelestialIndicator.TASK_TARGETS.has(item.kind) else MapLayout.for_map(_map_id).astral[item.kind]


func sync_task_attachments() -> void:
	var held := {}
	for item: CelestialIndicator in items:
		if CelestialIndicator.TASK_TARGETS.has(item.kind): held[item.instance_id] = item
	for row: BattlefieldRow in _rows():
		for slot: BoardSlot in row.get_squads():
			var squad := slot.get_squad_data()
			var changed := false
			for entry: Dictionary in squad.indicator_attachments.duplicate():
				var item: CelestialIndicator = entry.indicator
				if not CelestialIndicator.TASK_TARGETS.has(item.kind): continue
				if not held.has(item.instance_id): squad.detach_indicator(item.instance_id)
				else: item.task_progress = held[item.instance_id].task_progress
				changed = true
			if changed: slot.set_squad_data(squad)
	_sync_tray()


func _default_tray_position(index: int) -> Vector2:
	var starts: Array = MapLayout.for_map(_map_id).sentry
	return starts[posmod(index, starts.size())] + Vector2(0, -TRAY_ROW_GAP * floori(float(index) / starts.size()))


func get_inventory_host() -> Control:
	return _tray


func set_event_reward_ids(ids: Array[StringName]) -> void:
	if _event_reward_ids == ids: return
	var previous := _event_reward_ids.duplicate()
	_event_reward_ids.assign(ids)
	for id: StringName in _tray_views:
		if id in previous or id in _event_reward_ids:
			(_tray_views[id] as Control).visible = id not in _event_reward_ids


func get_item_canvas_rect(id: StringName) -> Rect2:
	var view := _tray_views.get(id) as Control
	return view.get_global_rect() if is_instance_valid(view) else Rect2()


func get_inventory_slot_position(index: int, exclude_id: StringName = &"") -> Vector2:
	return find_inventory_position(SentryIndicatorStyle.DISPLAY_SIZE, _default_tray_position(index), exclude_id)


func find_inventory_position(item_size: Vector2, requested: Vector2, exclude_id: StringName) -> Vector2:
	var obstacles: Array[Rect2] = []
	for id: StringName in _tray_views:
		var view := _tray_views[id] as Control
		if id != exclude_id and is_instance_valid(view) and not view.is_queued_for_deletion():
			obstacles.append(Rect2(_tray_positions.get(id, view.position), view.size))
	if main.maze_controller != null and is_instance_valid(main.maze_controller._sentry_bar):
		# 固定手摆位置直接读原库存数据，避免重建视图过程中后创建的哨位被先创建的默认项占位。
		for sentry: Dictionary in main.maze_controller.stock:
			var saved: Array = sentry.get("stock_position", [])
			if StringName(sentry.get("instance_id", "")) != exclude_id and saved.size() == 2:
				obstacles.append(Rect2(Vector2(float(saved[0]), float(saved[1])), SentryIndicatorStyle.DISPLAY_SIZE))
		for child: Node in main.maze_controller._sentry_bar.get_children():
			if child is EquipmentIndicator and StringName(child.sentry_data.get("instance_id", "")) != exclude_id:
				if _reflowing_defaults or child.sentry_data.has("stock_position"): continue
				obstacles.append(Rect2(child.position, child.size))
	return FreeItemPlacement.nearest_clear_origin(Rect2(Vector2.ZERO, TRAY_SIZE), item_size, requested, obstacles)


func _clamp_tray_position(item: CelestialIndicator, point: Vector2) -> Vector2:
	var size := CelestialIndicatorStyle.get_display_size(item.kind)
	return Vector2(
		clampf(point.x, 0.0, TRAY_SIZE.x - size.x),
		clampf(point.y, 0.0, TRAY_SIZE.y - size.y)
	)


func _find_tray_target(center: Vector2, item: CelestialIndicator) -> Dictionary:
	var local_center := _tray.get_global_transform_with_canvas().affine_inverse() * center
	if not Rect2(Vector2.ZERO, TRAY_SIZE).has_point(local_center):
		return {}
	var size := CelestialIndicatorStyle.get_display_size(item.kind)
	var position := find_inventory_position(size, local_center - size * 0.5, item.instance_id)
	if not position.is_finite(): return {}
	var bounds := Rect2(position, size)
	if Rect2(Vector2.ZERO, TRAY_SIZE).encloses(bounds):
		return {"position": position}
	return {}


func _get_carry_center() -> Vector2:
	if is_instance_valid(_preview):
		return _preview.get_visual_center()
	var half_size := (_data["display_size"] as Vector2) * 0.5
	var grab := _data.get("lifted_grab", half_size) as Vector2
	var scale := _data.get("scale", Vector2.ONE) as Vector2
	return _native_pointer + (half_size - grab) * scale


func _get_carry_pointer_position() -> Vector2:
	return _native_pointer if _native else _preview.global_position

func _resolve_drop_target(pointer: Vector2) -> Dictionary:
	# 两种手势都先解析同一个合法目标，预检期间不改变归属或存档。
	if _data.is_empty() or main.current_phase != main.GamePhase.PREPARE:
		return {}
	var center := _get_carry_center()
	var cover: Control = main.world_cover_panel()
	if cover != null and (cover.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, cover.size)).has_point(center):
		return {}
	if _data.get("kind") == &"sentry_indicator":
		return main.maze_controller.resolve_sentry_drop(String(_data.instance_id), center) if main.maze_controller != null else {}
	var item := _data["indicator"] as CelestialIndicator
	var target := _find_target(center, item, pointer)
	return target if not target.is_empty() else _find_tray_target(center, item)

func finish_drop(pointer: Vector2 = Vector2.INF) -> void:
	if _data.is_empty():
		return
	if pointer.is_finite():
		if _native:
			_native_pointer = pointer
		else:
			_preview.global_position = pointer
	else:
		pointer = _get_carry_pointer_position()
	var target := _resolve_drop_target(pointer)
	if target.is_empty():
		_end_carry(false)
		return
	if _data.get("kind") == &"sentry_indicator":
		var id := String(_data.instance_id)
		var committed: bool = main.maze_controller.drop_sentry_at(id, _get_carry_center())
		_end_carry(committed)
		return
	var item := _data["indicator"] as CelestialIndicator
	var center := _get_carry_center()
	var slot := target.get("slot") as BoardSlot
	var old_slot := _data.get("source_slot") as BoardSlot
	var order := next_attachment_order
	if is_instance_valid(old_slot):
		for attachment: Dictionary in old_slot.get_squad_data().indicator_attachments:
			if (attachment["indicator"] as CelestialIndicator).instance_id == item.instance_id and target.get("slot") == old_slot:
				order = int(attachment["order"])
		old_slot.get_squad_data().detach_indicator(item.instance_id)
		old_slot.set_squad_data(old_slot.get_squad_data())
	_last_positions[item.instance_id] = center
	if is_instance_valid(slot):
		slot.get_squad_data().attach_indicator(item, target["position"], order)
		next_attachment_order += 1
		slot.set_squad_data(slot.get_squad_data())
		slot.get_celestial_indicator(item.instance_id).play_drop_feedback(center)
	else:
		_tray_positions[item.instance_id] = target["position"]
		_manual_tray_ids[item.instance_id] = true
	_end_carry(true)
	_sync_tray()
	if not is_instance_valid(slot) and _tray_views.has(item.instance_id):
		var tray_view := _tray_views[item.instance_id] as CelestialIndicatorView
		tray_view.position = _tray_positions.get(item.instance_id, tray_view.position) as Vector2
		tray_view.play_drop_feedback(center)
	main._on_battlefield_squads_changed()

func _end_carry(committed: bool) -> void:
	var center := _get_carry_center() if not _data.is_empty() else Vector2.INF
	var view := _data.get("source_view") as Control
	if is_instance_valid(view) and not view.is_queued_for_deletion():
		view.visible = true
		if not committed and center.is_finite():
			view.play_return_feedback.call_deferred(center)
	if not _native and is_instance_valid(_preview):
		_preview.queue_free()
	_preview = null
	_data = {}
	_native = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func cancel_carry() -> void:
	_end_carry(false)

func animate_star_transfer(item: CelestialIndicator, source: BattleSquadState, target: BattleSquadState) -> void:
	var source_slot := main._battle_state_slots.get(source) as BoardSlot
	var target_slot := main._battle_state_slots.get(target) as BoardSlot
	if not is_instance_valid(target_slot):
		return
	var center := target_slot.get_global_transform_with_canvas() * Vector2(49.5, 60)
	if is_instance_valid(source_slot):
		var view := source_slot.get_celestial_indicator(item.instance_id)
		if is_instance_valid(view):
			center = view._indicator_visual.get_global_transform_with_canvas() * (view.size * 0.5)
		source_slot.refresh_celestial_indicators(source.squad_data)
	target_slot.refresh_celestial_indicators(target.squad_data)
	var target_view := target_slot.get_celestial_indicator(item.instance_id)
	if target_view != null:
		target_view.drag_enabled = false
		target_view.play_drop_feedback(center)
