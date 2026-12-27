class_name EmblemLibraryView
extends Panel

signal click_carry_requested(data: Dictionary, pointer_global_position: Vector2)
signal scraper_action_mode_requested
signal inventory_changed
signal sticker_drop_committed(instance_id: StringName, source_entry: Control)
signal expand_requested

## 纹章库的唯一 UI 实例。
## 普通收藏界面和大卡牌检视只改变同一节点的位置、缩放与视口布局。

const EmblemLibraryEntryScript = preload("res://scripts/ui/emblem_library_entry.gd")
const EmblemLibraryGridScript = preload("res://scripts/ui/emblem_library_grid.gd")
const StickerInventoryScript = preload("res://scripts/data/emblem_sticker_inventory.gd")
const BOARD_SIZE := Vector2(195.0, 148.0) # 与纸模型、库存位置共用原生坐标
const NORMAL_ZOOM := 1.0 # 常规素材逻辑缩放
const INSPECT_ZOOM := 4.0 # 检视素材相对原生像素放大倍数

var _definitions: Array[Dictionary] = []
var _entries: Array[Variant] = []
var _scroll: ScrollContainer
var _grid: Control
var _inspect_mode := false
var _drag_enabled := false
var _board: TextureRect
var _empty_panel_style: StyleBoxEmpty
var _scraper: TextureRect
var _scraper_groove: TextureRect
var _scraper_count_label: Label
var _sticker_inventory: Variant = StickerInventoryScript.new()
var _scraper_count: int = 0
var fusion_busy := false
var _hidden_item_ids: Array[StringName] = []
var _event_reward_ids: Array[StringName] = []
const RECEIPT_SHAKE := 5.0 # 每次入库贴纸页的水平震动幅度
const RECEIPT_SHAKE_SECONDS := 0.04 # 贴纸页震动每一步的时间
var _reserved_items_by_source := {}
var _tucked := true # 夹在书中或检视收起时只接收抽出操作，避免触碰纸面下的卡牌


func return_sticker(state: Dictionary) -> bool:
	var instance_id := String(state.get("instance_id", ""))
	var candidate := state.duplicate(true)
	if instance_id.is_empty() or not _has_item_definition(candidate):
		return false
	if String(candidate.get("kind", "emblem")) == "wound":
		candidate["element_sticker"] = false
	else:
		candidate["kind"] = "emblem"
		candidate["element_sticker"] = _is_element_sticker_id(StringName(String(candidate.get("emblem_id", ""))))
	if not _sticker_inventory.add(candidate):
		return false
	if is_node_ready():
		_refresh_entries()
	inventory_changed.emit()
	return true


func consume_returned(state: Dictionary) -> bool:
	var removed: Dictionary = _sticker_inventory.remove(StringName(String(state.get("instance_id", ""))))
	if removed.is_empty():
		return false
	_refresh_entries()
	inventory_changed.emit()
	return true


func receive_stickers(states: Array) -> bool:
	var normalized: Variant = _normalize_inventory_states(states)
	if normalized == null: return false
	if not _sticker_inventory.receive(normalized): return false
	_refresh_entries()
	inventory_changed.emit()
	return true


func set_tucked(value: bool) -> void:
	_tucked = value
	# 实纸收起时子项只绘制，不得先于书页或抽纸手势消费事件。
	_scroll.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED if value else Control.MOUSE_BEHAVIOR_INHERITED
	_scraper.mouse_filter = Control.MOUSE_FILTER_IGNORE if value else Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if value else Control.CURSOR_ARROW
	tooltip_text = "抽出贴纸页" if value else ""
	_sync_paper_light()


func _sync_paper_light() -> void:
	var world := find_parent("WorldContent")
	if not _inspect_mode and _tucked and world != null:
		var lighting: Control = world.get_node("WoodWorld")
		if not lighting.light_updated.is_connected(_sync_paper_light):
			lighting.light_updated.connect(_sync_paper_light)
		var center := lighting.get_global_transform_with_canvas().affine_inverse() * get_global_transform_with_canvas() * (size * 0.5)
		modulate = lighting.surface_tint_at(center)
	else:
		modulate = Color.WHITE


func _notification(what: int) -> void:
	if what == NOTIFICATION_POST_ENTER_TREE and is_node_ready():
		_sync_paper_light()


func _gui_input(event: InputEvent) -> void:
	if _tucked and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		expand_requested.emit()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_controls()
	set_tucked(true)
	_refresh_entries()
	_set_display_layout()


func set_definitions(values: Array[Dictionary]) -> void:
	_definitions.assign(values)
	if is_node_ready():
		_refresh_entries()


func set_inspect_mode(value: bool) -> void:
	if _inspect_mode == value: return
	_inspect_mode = value
	if is_node_ready():
		_set_display_layout()
		set_tucked(not value)


func set_drag_enabled(value: bool) -> void:
	_drag_enabled = value
	if is_instance_valid(_scraper):
		_scraper.enabled = value and not fusion_busy and _scraper_count > 0
	for entry: Variant in _entries:
		_sync_entry_state(entry)

func _sync_entry_state(entry: Control) -> void:
	var id := StringName(String(entry.definition.returned_state.instance_id))
	var waiting := id in _event_reward_ids
	var reserved := _reserved_items_by_source.values().any(func(ids: Array) -> bool: return id in ids)
	entry.set_drag_enabled(_drag_enabled and not fusion_busy and not waiting and not reserved)
	entry.modulate.a = 0.0 if id in _hidden_item_ids else CardView.COLLECTION_DRAG_GHOST_ALPHA if reserved else 1.0


func set_scraper_count(value: int) -> void:
	_scraper_count = maxi(value, 0)
	if is_instance_valid(_scraper):
		_scraper.enabled = _drag_enabled and not fusion_busy and _scraper_count > 0
		_scraper.tooltip_text = "符文刮刀 ×%d\n点击进入刮擦模式；左键点击或按住移动以刮开符文。右键或 Esc 退出。" % _scraper_count
	if is_instance_valid(_scraper_count_label):
		_scraper_count_label.text = "×%d" % _scraper_count
		_scraper_count_label.visible = _scraper_count > 0


func can_add_stickers(states: Array[Dictionary]) -> bool:
	var candidate: Variant = StickerInventoryScript.new()
	if not candidate.restore(get_inventory_state()):
		return false
	for state: Dictionary in states:
		var normalized := state.duplicate(true)
		if String(normalized.get("kind", "emblem")) == "wound":
			normalized["element_sticker"] = false
		else:
			normalized["kind"] = "emblem"
			normalized["element_sticker"] = _is_element_sticker_id(StringName(String(normalized.get("emblem_id", ""))))
		if not candidate.add(normalized):
			return false
	return true


func get_definitions() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	result.assign(_definitions)
	return result


func get_inventory_state() -> Array[Dictionary]:
	return _sticker_inventory.get_items()


func get_inventory_item(instance_id: StringName) -> Dictionary:
	return _sticker_inventory.get_item(instance_id)


func restore_inventory_state(states: Array) -> bool:
	var normalized: Variant = _normalize_inventory_states(states)
	if normalized == null or not _sticker_inventory.restore(normalized as Array):
		return false
	if is_node_ready():
		_refresh_entries()
	inventory_changed.emit()
	return true


func can_restore_inventory_state(states: Array) -> bool:
	var normalized: Variant = _normalize_inventory_states(states)
	if normalized == null:
		return false
	var validation_inventory: Variant = StickerInventoryScript.new()
	return validation_inventory.restore(normalized as Array)


func _normalize_inventory_states(states: Array) -> Variant:
	var normalized: Array[Dictionary] = []
	for value: Variant in states:
		if not value is Dictionary:
			return null
		var item := (value as Dictionary).duplicate(true)
		if not _has_item_definition(item):
			return null
		if String(item.get("kind", "emblem")) == "wound":
			item["element_sticker"] = false
		else:
			item["kind"] = "emblem"
			item["element_sticker"] = _is_element_sticker_id(StringName(String(item.get("emblem_id", ""))))
		normalized.append(item)
	return normalized


func can_add_sticker(state: Dictionary) -> bool:
	var candidate := state.duplicate(true)
	if not _has_item_definition(candidate):
		return false
	if String(candidate.get("kind", "emblem")) == "wound":
		candidate["element_sticker"] = false
	else:
		candidate["element_sticker"] = _is_element_sticker_id(StringName(String(candidate.get("emblem_id", ""))))
	return _sticker_inventory.can_add(candidate)


func move_sticker(instance_id: StringName, point: Vector2) -> bool:
	if not _sticker_inventory.move(instance_id, point): return false
	_refresh_entries()
	inventory_changed.emit()
	return true


func try_move_sticker_global(instance_id: StringName, pointer: Vector2, drag_data: Dictionary) -> bool:
	if not preview_sticker_move_global(instance_id, pointer, drag_data): return false
	var transform := _grid.get_global_transform_with_canvas()
	var origin := InspectionItemDrag.placement_origin(transform, pointer, drag_data, transform.get_scale())
	if not move_sticker(instance_id, origin.round()): return false
	sticker_drop_committed.emit(instance_id, drag_data.get("source_entry") as Control)
	return true


func preview_sticker_move_global(instance_id: StringName, pointer: Vector2, _drag_data: Dictionary) -> bool:
	if _tucked or not _drag_enabled or fusion_busy or not is_instance_valid(_grid): return false
	var local := _grid.get_global_transform_with_canvas().affine_inverse() * pointer
	return Rect2(Vector2.ZERO, BOARD_SIZE).has_point(local) and not StickerInventoryScript.SCRAPER_AREA.has_point(local) and _sticker_inventory.can_move(instance_id, local)


func _is_element_sticker_id(emblem_id: StringName) -> bool:
	for definition: Dictionary in _definitions:
		if StringName(String(definition.get("id", ""))) == emblem_id:
			return definition.get("target", "emblem") == "rune"
	return false


func _has_item_definition(state: Dictionary) -> bool:
	var is_wound := String(state.get("kind", "emblem")) == "wound"
	var item_id := StringName(String(state.get("wound_id", "") if is_wound else state.get("emblem_id", "")))
	if item_id.is_empty():
		return false
	for definition: Dictionary in _definitions:
		if StringName(String(definition.get("id", ""))) == item_id:
			return String(definition.get("status_kind", "emblem")) == ("wound" if is_wound else "emblem")
	return false


func get_scroll_position() -> int:
	return _scroll.scroll_vertical if is_instance_valid(_scroll) else 0


func set_scroll_position(value: int) -> void:
	if is_instance_valid(_scroll):
		_scroll.scroll_vertical = maxi(value, 0)


func get_board_size() -> Vector2:
	return BOARD_SIZE


func get_display_bounds() -> Rect2:
	return Rect2(Vector2.ZERO, size)


func _build_controls() -> void:
	_empty_panel_style = StyleBoxEmpty.new()
	add_theme_stylebox_override("panel", _empty_panel_style)
	_board = preload("res://scripts/ui/sticker_paper.gd").new()
	_board.name = "StickerPaper"
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.size = BOARD_SIZE
	add_child(_board)
	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_scroll)
	_grid = EmblemLibraryGridScript.new()
	_grid.name = "Grid"
	_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(_grid)
	_grid.inventory_view = self
	_scraper = preload("res://scripts/ui/sticker_scraper.gd").new()
	_scraper.name = "Scraper"
	_scraper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_scraper.texture = RuneStickerStyle.get_scraper_texture()
	_scraper.size = _scraper.texture.get_size() # 工具位与凹槽随贴纸页缩放，手持图独立显示
	_scraper.blade_point = RuneStickerStyle.get_scraper_hit_point()
	_scraper.blade_rect = RuneStickerStyle.get_scraper_hit_rect()
	_scraper.enabled = _drag_enabled and not fusion_busy and _scraper_count > 0
	_scraper.position = Vector2(170, 27) - (_scraper.size * 0.5).round() # 纸页右上角的刀位
	_scraper.action_mode_requested.connect(_on_scraper_action_mode_requested)
	_scraper_groove = TextureRect.new()
	_scraper_groove.name = "ScraperGroove"
	_scraper_groove.texture = _scraper.texture
	_scraper_groove.size = _scraper.size
	_scraper_groove.position = _scraper.position
	_scraper_groove.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scraper_groove.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var groove_material := ShaderMaterial.new()
	groove_material.shader = preload("res://shaders/scraper_groove.gdshader")
	_scraper_groove.material = groove_material
	add_child(_scraper_groove)
	add_child(_scraper)
	_scraper_count_label = Label.new()
	_scraper_count_label.name = "ScraperCount"
	_scraper_count_label.position = Vector2(155, 45)
	_scraper_count_label.size = Vector2(37, 14)
	_scraper_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_scraper_count_label.add_theme_font_size_override("font_size", 9)
	_scraper_count_label.add_theme_color_override("font_color", Color("553116"))
	_scraper_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scraper_count_label)
	set_scraper_count(_scraper_count)


func _on_scraper_action_mode_requested() -> void:
	scraper_action_mode_requested.emit()


func set_scraper_carried(carried: bool) -> void:
	if is_instance_valid(_scraper):
		_scraper.visible = not carried


func _set_display_layout() -> void:
	if not is_instance_valid(_scroll):
		return
	var zoom := INSPECT_ZOOM if _inspect_mode else NORMAL_ZOOM
	scale = Vector2(zoom, zoom)
	custom_minimum_size = BOARD_SIZE
	size = custom_minimum_size
	var board_size := get_board_size()
	_scroll.position = Vector2.ZERO
	_scroll.size = board_size


func _refresh_entries() -> void:
	if not is_instance_valid(_grid):
		return
	for entry: Variant in _entries:
		if is_instance_valid(entry):
			_grid.remove_child(entry)
			entry.queue_free()
	_entries.clear()
	var display_definitions: Array[Dictionary] = []
	for state: Dictionary in _sticker_inventory.get_items():
		var definition := get_item_display_definition(state)
		if not definition.is_empty(): display_definitions.append(definition)
	for definition: Dictionary in display_definitions:
		var entry: Variant = EmblemLibraryEntryScript.new()
		entry.free_placement = true
		entry.configure(definition, _drag_enabled and not fusion_busy)
		entry.visible = not StringName(definition.returned_state.instance_id) in _event_reward_ids
		_sync_entry_state(entry)
		entry.click_carry_requested.connect(_on_item_click_carry_requested)
		entry.front_requested.connect(_bring_to_front)
		_grid.add_child(entry)
		_entries.append(entry)
	_grid.layout_entries(_entries)


func _bring_to_front(instance_id: StringName) -> void:
	# 抓起时只改变绘制顺序，成功放下才由库存写入新的叠放顺序。
	for entry: Control in _entries:
		if StringName(String(entry.definition.returned_state.instance_id)) == instance_id:
			_grid.move_child(entry, _grid.get_child_count() - 1)
			return


func _on_item_click_carry_requested(data: Dictionary, pointer_global_position: Vector2) -> void:
	click_carry_requested.emit(data, pointer_global_position)


func get_receipt_canvas_rect(instance_id: StringName) -> Rect2:
	# 书压着大部分纸面。飞入动画落在露出的纸角，展开后仍使用贴纸本身的实际位置。
	if _tucked and not _inspect_mode:
		return get_global_transform_with_canvas() * Rect2(165, 30, 20, 20)
	return get_item_canvas_rect(instance_id)


func get_item_canvas_rect(instance_id: StringName) -> Rect2:
	for entry: Control in _entries:
		if StringName(String(entry.definition.returned_state.instance_id)) == instance_id:
			return entry._icon.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, entry._icon.size)
	return Rect2()

func animate_sticker_return(instance_id: StringName, release_center: Vector2) -> void:
	for entry: Control in _entries:
		if StringName(String(entry.definition.returned_state.instance_id)) == instance_id:
			entry.play_return_feedback(release_center)
			return


func set_fusion_busy(value: bool, hidden_ids: Array[StringName] = []) -> void:
	fusion_busy = value
	set_hidden_item_ids(hidden_ids)
	set_drag_enabled(_drag_enabled)


func set_hidden_item_ids(instance_ids: Array[StringName]) -> void:
	# 只隐藏演出中的实例图标，库存与坐标不变；合成和开包共用这一显示接口。
	_hidden_item_ids.assign(instance_ids)
	for entry: Control in _entries:
		_sync_entry_state(entry)

func set_event_reward_ids(ids: Array[StringName]) -> void:
	if _event_reward_ids == ids: return
	var previous := _event_reward_ids.duplicate()
	_event_reward_ids.assign(ids)
	for entry: Control in _entries:
		var id := StringName(entry.definition.returned_state.instance_id)
		if id in previous or id in _event_reward_ids:
			entry.visible = id not in _event_reward_ids
			_sync_entry_state(entry)


func tween_receipt_shake(animation: Tween, rest_x: float) -> void:
	animation.tween_property(self, "position:x", rest_x - RECEIPT_SHAKE, RECEIPT_SHAKE_SECONDS)
	animation.chain().tween_property(self, "position:x", rest_x + RECEIPT_SHAKE, RECEIPT_SHAKE_SECONDS)
	animation.chain().tween_property(self, "position:x", rest_x, RECEIPT_SHAKE_SECONDS)


func get_item_display_definition(state: Dictionary) -> Dictionary:
	var kind := "wound_id" if state.get("kind", "emblem") == "wound" else "emblem_id"
	var item_id := String(state.get(kind, ""))
	if item_id.is_empty(): return {}
	for definition: Dictionary in _definitions:
		if String(definition.id) != item_id: continue
		var display := definition.duplicate(true)
		display["returned_state"] = state
		return display
	return {}


func set_reserved_item_ids(instance_ids: Array, source: StringName = &"shop_service") -> void:
	if instance_ids.is_empty():
		if not _reserved_items_by_source.erase(source): return
	else:
		if _reserved_items_by_source.get(source, []) == instance_ids: return
		_reserved_items_by_source[source] = instance_ids.duplicate()
	set_drag_enabled(_drag_enabled)


func commit_fusion_onto_card(source_id: StringName, owned: OwnedCard, slot_index: int, target_id: StringName) -> Dictionary:
	var result: Dictionary = _sticker_inventory.fuse_onto_card(source_id, owned, slot_index, target_id)
	if result.is_empty():
		return {}
	_refresh_entries()
	inventory_changed.emit()
	return result
