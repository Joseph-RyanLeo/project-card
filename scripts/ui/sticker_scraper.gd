extends TextureRect

const RuneStyle = preload("res://scripts/ui/rune_sticker_style.gd")

signal action_mode_requested

## 固定工具位，点击后由 Main 接管手持刮刀。
var enabled := false
var blade_point := Vector2.ZERO # 刀头中心，按实际显示比例从素材命中定义换算
var blade_rect := Rect2() # 刀头可刮区域，排除刀柄
var _left_pressed := false
var _press_position := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tooltip_text = "符文刮刀\n点击进入刮擦模式；左键点击或按住移动以刮开符文。右键或 Esc 退出。"

func _has_point(point: Vector2) -> bool:
	# 图案四周有大块透明留白，不可截走纸上贴纸的点击和拖动。
	return Rect2(Vector2.ZERO, size).has_point(point) and EmblemStickerInventory.SCRAPER_AREA.has_point(position + point)


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton:
		return
	var mouse := event as InputEventMouseButton
	if mouse.button_index != MOUSE_BUTTON_LEFT:
		return
	if mouse.pressed:
		_left_pressed = true
		_press_position = mouse.position
	elif _left_pressed:
		_left_pressed = false
		if enabled and mouse.position.distance_to(_press_position) < 6.0:
			action_mode_requested.emit()
	accept_event()


func _get_drag_data(at_position: Vector2) -> Variant:
	# 刮刀使用独立的点击行动模式；返回 null 可阻止工具盒启动原生拖拽。
	return null


func build_held_hits(held_scale: Vector2) -> Dictionary:
	# 刀尖跟随指针，命中范围只取手持图的实际倍率，不继承工具箱缩放。
	var blade_offsets := PackedVector2Array()
	for point: Vector2 in RuneStyle.SCRAPER_HEAD:
		blade_offsets.append((point - blade_point) * held_scale)
	return {
		"hit_rect_offset": (blade_rect.position - blade_point) * held_scale,
		"hit_rect_size": blade_rect.size * held_scale,
		"blade_offsets": blade_offsets,
	}
