extends Control

const EMPTY: Texture2D = preload("res://assets/ui/board_revision_20261019/battle_time_empty.png")
const EYE: Texture2D = preload("res://assets/ui/board_revision_20261019/battle_time_eye.png")
const RETURN_ICON: Texture2D = preload("res://assets/ui/board_revision_20261019/battle_time_return.png")
const LEFT_TRACK := Rect2(37, 5, 383, 6) # 左侧完整槽内范围，右端固定在中央装饰旁
const RIGHT_TRACK := Rect2(478, 5, 383, 6) # 右侧完整槽内范围，左端固定在中央装饰旁
const FILL_GREEN := Color("#5bef6c") # 倒计时满格时的颜色
const FILL_YELLOW := Color("#ffdd43") # 倒计时剩一半时的颜色
const FILL_RED := Color("#ff4548") # 倒计时临近耗尽时趋近的颜色
const FLASH_HIGHLIGHT := Color("#ff9d8d") # 风暴降临时红条闪光的峰值颜色
const CENTER_ICON_POSITION := Vector2(441, 3) # 中线眼睛在底板上的原生像素位置
const RETURN_HIT_SIZE := Vector2(42, 20) # 图标周围也能点按，命中区留在中央金色底座
var remaining_ratio: float = 1.0
var return_button: Button
var _storm_flash := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	size = EMPTY.get_size()
	return_button = Button.new()
	return_button.name = "ReturnToResultButton"
	return_button.flat = true
	return_button.icon = RETURN_ICON
	return_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return_button.tooltip_text = "返回结算"
	return_button.accessibility_name = "返回结算"
	return_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return_button.position = CENTER_ICON_POSITION + (EYE.get_size() - RETURN_HIT_SIZE) * 0.5
	return_button.size = RETURN_HIT_SIZE
	return_button.hide()
	return_button.visibility_changed.connect(queue_redraw)
	add_child(return_button)


func update_time(elapsed: float, fatigue_start: float) -> void:
	var remaining := maxf(fatigue_start - elapsed, 0.0)
	remaining_ratio = clampf(remaining / fatigue_start, 0.0, 1.0) if fatigue_start > 0.0 else 0.0
	tooltip_text = "距疲劳风暴 %.1f秒" % remaining
	queue_redraw()


func _get_fill_color() -> Color:
	if remaining_ratio >= 0.5:
		return FILL_YELLOW.lerp(FILL_GREEN, (remaining_ratio - 0.5) * 2.0)
	return FILL_RED.lerp(FILL_YELLOW, remaining_ratio * 2.0)


func set_storm_flash(strength: float) -> void:
	if _storm_flash == strength: return
	_storm_flash = strength
	queue_redraw()


func _draw() -> void:
	draw_texture(EMPTY, Vector2.ZERO)
	var width := floorf(LEFT_TRACK.size.x * remaining_ratio)
	var color := _get_fill_color()
	if _storm_flash > 0.0:
		width = LEFT_TRACK.size.x
		color = Color(FILL_RED.lerp(FLASH_HIGHLIGHT, _storm_flash), _storm_flash)
	if width > 0.0:
		for row: int in int(LEFT_TRACK.size.y):
			var corner := 1.0 if row == 0 or row == int(LEFT_TRACK.size.y) - 1 else 0.0
			var row_width := width - corner
			if row_width <= 0.0:
				continue
			var left := Rect2(LEFT_TRACK.end.x - row_width, LEFT_TRACK.position.y + row, row_width, 1)
			var right := Rect2(RIGHT_TRACK.position + Vector2(0, row), Vector2(row_width, 1))
			draw_rect(left, color)
			draw_rect(right, color)
	if not return_button.visible:
		draw_texture(EYE, CENTER_ICON_POSITION)
