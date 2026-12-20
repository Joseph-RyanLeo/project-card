class_name EmblemLibraryEntry
extends Control

signal click_carry_requested(data: Dictionary, pointer_global_position: Vector2)
signal front_requested(instance_id: StringName)
signal native_drag_finished(committed: bool, release_center: Vector2)

## 同一贴纸实例在格内／临时区域中的表现，身份保存在returned_state。

const StatusIndicatorStyle = preload("res://scripts/ui/status_indicator_style.gd")
const CardSlotLayout = preload("res://scripts/data/card_slot_layout.gd")
const InspectionItemDrag = preload("res://scripts/ui/inspection_item_drag.gd")
const EffectPopup = preload("res://scripts/ui/card_effect_popup.gd")
const EMBLEM_ICON_SIZE := Vector2(14.0, 14.0) # 普通纹章按一个可见格显示
const ELEMENT_STICKER_ICON_SIZE := Vector2(27.0, 27.0) # 元素贴纸原图居中显示，四边各留2像素
const WOUND_ICON_SIZE := Vector2(14.0, 14.0) # 伤势目录保持卡面原始状态图标尺寸
const DROP_HOVER_LIFT := 1.0 # 临时贴纸指向时仅抬升一个原生像素，检视4倍时为4个逻辑像素
const DROP_LIFTED_SHADOW_OFFSET := Vector2(1.5, 2.5) # 临时贴纸轻微离开工具箱时的阴影偏移

var definition: Dictionary = {}
var drag_enabled: bool = false
var keep_carry_ghost: bool = true # 工具箱拖起后立即留原位虚影；出售槽关闭此项以保持槽内空白
var free_placement := false
var drop_target: Control
var _icon: TextureRect
var _missing_label: Label
var _effect_help_text := ""
var _left_pressed := false
var _press_position := Vector2.ZERO
var _native_drag_started := false
var _last_preview_center := Vector2.INF
var _shadow: TextureRect
var _lift_tween: Tween
var _return_visual: Polygon2D
var _return_tween: Tween


func configure(value: Dictionary, enabled: bool) -> void:
	_finish_return_feedback()
	definition = value.duplicate(true)
	drag_enabled = enabled
	var is_wound: bool = String(definition.get("status_kind", "emblem")) == "wound"
	_effect_help_text = EmblemLibraryData.get_wound_tooltip(StringName(definition.get("id", ""))) if is_wound else EmblemLibraryData.get_tooltip(StringName(definition.get("id", "")))
	if not free_placement and EmblemStickerInventory.is_dropped(definition.get("returned_state", {})):
		_effect_help_text = "临时掉落 · " + _effect_help_text
	if not is_node_ready():
		return
	_refresh_visual()


func set_drag_enabled(value: bool) -> void:
	drag_enabled = value
	if not value: _finish_return_feedback()
	mouse_filter = Control.MOUSE_FILTER_IGNORE if is_instance_valid(_return_visual) else Control.MOUSE_FILTER_STOP if value else Control.MOUSE_FILTER_PASS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if value else Control.CURSOR_ARROW


func is_element_sticker() -> bool:
	return definition.get("target", "emblem") == "rune"


func begin_carry() -> void:
	if not keep_carry_ghost:
		visible = false
		return
	if is_instance_valid(_lift_tween): _lift_tween.kill()
	update_layout_visuals()
	_icon.self_modulate.a = CardView.COLLECTION_DRAG_GHOST_ALPHA
	if is_instance_valid(_shadow): _shadow.self_modulate.a = CardView.COLLECTION_DRAG_GHOST_ALPHA
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func end_carry() -> void:
	visible = true
	_icon.self_modulate.a = 1.0
	if is_instance_valid(_shadow): _shadow.self_modulate.a = 1.0
	set_drag_enabled(drag_enabled)


func update_layout_visuals() -> void:
	if is_instance_valid(_icon):
		_icon.position = (size - _icon.size) * 0.5
	if is_instance_valid(_shadow):
		_shadow.position = (size - _icon.size) * 0.5 + EquipmentIndicatorStyle.SHADOW_OFFSET
	if is_instance_valid(_missing_label):
		_missing_label.position = (size - _missing_label.size) * 0.5


func _ready() -> void:
	set_drag_enabled(drag_enabled)
	_refresh_visual()
	mouse_entered.connect(_show_mouse_effect_help)
	mouse_exited.connect(_hide_mouse_effect_help)
	if _uses_drop_feedback():
		_shadow = _add_shadow(self, _icon, _icon.position + EquipmentIndicatorStyle.SHADOW_OFFSET)
		mouse_entered.connect(_lift.bind(true))
		mouse_exited.connect(_lift.bind(false))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_show_mouse_effect_help()
		return
	if not drag_enabled: return
	if not event is InputEventMouseButton:
		return
	var mouse := event as InputEventMouseButton
	if mouse.button_index != MOUSE_BUTTON_LEFT:
		return
	if mouse.pressed:
		_request_front()
		_left_pressed = true
		_native_drag_started = false
		_press_position = mouse.position
	elif _left_pressed:
		_left_pressed = false
		if drag_enabled and not definition.is_empty() and not _native_drag_started:
			click_carry_requested.emit(
				_build_drag_data(_press_position, false),
				get_global_transform_with_canvas() * mouse.position
			)
	accept_event()


func _show_mouse_effect_help() -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_HIDDEN or get_hovered_sticker_help().is_empty(): return
	EffectPopup.shared(get_tree()).show_sticker(self)


func _hide_mouse_effect_help() -> void:
	var popup := get_tree().get_first_node_in_group(&"card_effect_popup")
	if popup != null: popup.hide_card(self, &"sticker")


func get_hovered_sticker_help() -> Dictionary:
	if _effect_help_text.is_empty() or _left_pressed or mouse_filter == MOUSE_FILTER_IGNORE or modulate.a <= 0.0 or not is_instance_valid(_icon):
		return {}
	return {"text": _effect_help_text, "rect": _icon.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, _icon.size)}


func _refresh_visual() -> void:
	if _icon == null:
		_icon = TextureRect.new()
		_icon.name = "Icon"
		_icon.size = WOUND_ICON_SIZE
		_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_icon.stretch_mode = TextureRect.STRETCH_SCALE
		_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_icon)
	if _missing_label == null:
		_missing_label = Label.new()
		_missing_label.name = "MissingVisual"
		_missing_label.position = Vector2(1, 0)
		_missing_label.size = WOUND_ICON_SIZE
		_missing_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_missing_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_missing_label.add_theme_font_size_override("font_size", 9)
		_missing_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_missing_label)
	var status_id := definition.get("id", &"") as StringName
	var is_wound: bool = String(definition.get("status_kind", "emblem")) == "wound"
	_icon.texture = StatusIndicatorStyle.get_texture(
		CardSlotLayout.Kind.WOUND if is_wound else CardSlotLayout.Kind.EMBLEM,
		status_id
	)
	if is_wound:
		_icon.size = WOUND_ICON_SIZE
	elif is_element_sticker():
		_icon.texture = RuneStickerStyle.get_texture_by_id(status_id)
		_icon.size = ELEMENT_STICKER_ICON_SIZE
	else:
		_icon.size = EMBLEM_ICON_SIZE
	if is_instance_valid(_shadow):
		_shadow.texture = _icon.texture
		_shadow.size = _icon.size
	update_layout_visuals()
	_icon.visible = _icon.texture != null
	_missing_label.visible = not _icon.visible
	_missing_label.text = "?"


func _get_drag_data(at_position: Vector2) -> Variant:
	if not drag_enabled or definition.is_empty():
		return null
	_native_drag_started = true
	return _build_drag_data(_press_position if _left_pressed else at_position, true)


func _build_drag_data(grab_position: Vector2, install_preview: bool) -> Dictionary:
	_finish_return_feedback()
	_request_front()
	var preview := InspectionItemDrag.StickerPreview.new()
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.texture = _icon.texture
	preview.stretch_mode = TextureRect.STRETCH_SCALE
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.size = _icon.size
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _uses_drop_feedback():
		_add_shadow(preview, preview, DROP_LIFTED_SHADOW_OFFSET)
	if preview.texture == null:
		var preview_label := Label.new()
		preview_label.text = "?"
		preview_label.size = _icon.size
		preview_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		preview_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		preview.add_child(preview_label)
	var data := {
		"kind": &"emblem_library",
		"source_type": &"emblem_library",
		"emblem_id": definition.get("id", &"") if definition.get("status_kind", "emblem") != "wound" else &"",
		"wound_id": definition.get("id", &"") if definition.get("status_kind", "emblem") == "wound" else &"",
		"status_kind": definition.get("status_kind", "emblem"),
		"definition": definition.duplicate(true),
		"source_entry": self,
		"preview_texture": _icon.texture,
	}
	var placement_inset := Vector2(2.0, 2.0) if is_element_sticker() else Vector2.ZERO
	var drag := InspectionItemDrag.build(
		self,
		preview,
		grab_position,
		_icon.position,
		data,
		install_preview,
		placement_inset
	)
	_last_preview_center = Vector2.INF
	preview.tree_exiting.connect(func(): _last_preview_center = preview.get_global_transform_with_canvas() * (preview.size * 0.5))
	return drag


func _uses_drop_feedback() -> bool:
	return free_placement or EmblemStickerInventory.is_dropped(definition.get("returned_state", {}))


static func _add_shadow(host: Control, visual: TextureRect, offset: Vector2) -> TextureRect:
	var shadow := TextureRect.new()
	shadow.material = preload("res://shaders/pixel_shadow.tres")
	shadow.texture = visual.texture
	shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shadow.stretch_mode = TextureRect.STRETCH_SCALE
	shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shadow.size = visual.size
	shadow.position = offset
	shadow.modulate = EquipmentIndicatorStyle.SHADOW_COLOR
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 阴影只排在自己的图标后面，仍能盖住较早绘制的其他贴纸。
	shadow.show_behind_parent = true
	host.add_child(shadow)
	return shadow


func _request_front() -> void:
	if EmblemStickerInventory.is_dropped(definition.get("returned_state", {})):
		front_requested.emit(StringName(String(definition.returned_state.instance_id)))


func _lift(lifted: bool, duration_override: float = -1.0) -> void:
	if not is_instance_valid(_icon) or (lifted and not drag_enabled): return
	if is_instance_valid(_return_visual): return
	if is_instance_valid(_lift_tween): _lift_tween.kill()
	var rest := (size - _icon.size) * 0.5
	_lift_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD)
	_lift_tween.set_ease(Tween.EASE_OUT if lifted else Tween.EASE_IN)
	var duration := duration_override if duration_override > 0 else (EquipmentIndicator.HOVER_LIFT_DURATION if lifted else EquipmentIndicator.DROP_DURATION)
	_lift_tween.tween_property(_icon, "position", rest + Vector2(0, -DROP_HOVER_LIFT if lifted else 0), duration)
	if is_instance_valid(_shadow):
		_lift_tween.tween_property(_shadow, "position", rest + (DROP_LIFTED_SHADOW_OFFSET if lifted else EquipmentIndicatorStyle.SHADOW_OFFSET), duration)


func play_return_feedback(global_center: Vector2 = Vector2.INF) -> void:
	_finish_return_feedback()
	if not is_instance_valid(_icon): return
	if is_instance_valid(_lift_tween): _lift_tween.kill()
	update_layout_visuals()
	if not global_center.is_finite() or _icon.texture == null or not is_visible_in_tree(): return
	# 与卡牌粘贴相同：插值四边形顶点，避开4倍父节点下Control位置的像素步进。
	# 动画直接挂到当前Viewport，既不继承工具箱缩放，也不会被库存裁切或兄弟贴纸遮挡。
	var canvas_inverse := get_viewport().get_canvas_transform().affine_inverse()
	var icon_transform := canvas_inverse * _icon.get_global_transform_with_canvas()
	var target := PackedVector2Array([
		icon_transform * Vector2.ZERO,
		icon_transform * Vector2(_icon.size.x, 0),
		icon_transform * _icon.size,
		icon_transform * Vector2(0, _icon.size.y),
	])
	var offset := canvas_inverse * global_center - (target[0] + target[2]) * 0.5
	var start := PackedVector2Array()
	for point: Vector2 in target: start.append(point + offset)
	_return_visual = Polygon2D.new()
	_return_visual.name = "StickerReturnFlight"
	_return_visual.texture = _icon.texture
	_return_visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_return_visual.polygon = start
	var texture_size := _icon.texture.get_size()
	_return_visual.uv = PackedVector2Array([Vector2.ZERO, Vector2(texture_size.x, 0), texture_size, Vector2(0, texture_size.y)])
	_return_visual.z_index = RenderingServer.CANVAS_ITEM_Z_MAX # 飞行期间置于出售框、工具箱和其他贴纸之上
	_return_visual.z_as_relative = false
	_return_visual.color = modulate * _icon.modulate
	get_viewport().add_child(_return_visual)
	_icon.visible = keep_carry_ghost
	_icon.self_modulate.a = CardView.COLLECTION_DRAG_GHOST_ALPHA if keep_carry_ghost else 1.0
	if is_instance_valid(_shadow): _shadow.self_modulate.a = _icon.self_modulate.a
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_return_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_return_tween.tween_property(_return_visual, "polygon", target, EquipmentIndicator.RETURN_DURATION)
	_return_tween.finished.connect(_finish_return_feedback)


func _finish_return_feedback() -> void:
	if is_instance_valid(_return_tween): _return_tween.kill()
	_return_tween = null
	if is_instance_valid(_return_visual): _return_visual.queue_free()
	_return_visual = null
	if is_instance_valid(_icon):
		_icon.visible = _icon.texture != null
		_icon.self_modulate.a = 1.0
	if is_instance_valid(_shadow): _shadow.self_modulate.a = 1.0
	mouse_filter = Control.MOUSE_FILTER_STOP if drag_enabled else Control.MOUSE_FILTER_PASS


func _exit_tree() -> void:
	_finish_return_feedback()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		if not is_visible_in_tree(): _finish_return_feedback()
	elif what == NOTIFICATION_DRAG_BEGIN:
		var data: Variant = get_viewport().gui_get_drag_data()
		if data is Dictionary and data.get("source_entry") == self:
			_left_pressed = false
			begin_carry()
	elif what == NOTIFICATION_DRAG_END:
		if not _native_drag_started: return
		end_carry()
		var data: Variant = get_viewport().gui_get_drag_data()
		var preview := data.get("drag_visual") as Control if data is Dictionary else null
		var release_center := preview.get_global_transform_with_canvas() * (preview.size * 0.5) if is_instance_valid(preview) else _last_preview_center
		var committed := get_viewport().gui_is_drag_successful()
		if not committed:
			play_return_feedback(release_center)
		else:
			_lift(false)
		_native_drag_started = false
		native_drag_finished.emit(committed, release_center)


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if is_instance_valid(drop_target):
		return drop_target._can_drop_data(drop_target.get_global_transform_with_canvas().affine_inverse() * (get_global_transform_with_canvas() * at_position), data)
	return get_parent()._can_drop_data(position + at_position, data)


func _drop_data(at_position: Vector2, data: Variant) -> void:
	if is_instance_valid(drop_target):
		drop_target._drop_data(drop_target.get_global_transform_with_canvas().affine_inverse() * (get_global_transform_with_canvas() * at_position), data)
		return
	get_parent()._drop_data(position + at_position, data)
