extends TextureRect

const GAUGE := preload("res://scenes/ui/FatigueGauge.tscn")
const RETURN_ICON: Texture2D = preload("res://assets/ui/board_revision_20261019/battle_time_return.png")
const RETURN_CENTER := Vector2(449, 8) # 原稿底座中心，保持鼠标与手柄落点
const RETURN_HIT_SIZE := Vector2(42, 20) # 图标周围也能点按
const FILL_GREEN := Color("#1ae7a7") # 准备阶段的青绿药液
const FILL_YELLOW := Color("#ffcf31") # 半程金黄
const FILL_ORANGE := Color("#ff6123") # 剩余四分之一时转为橙红
const FILL_RED := Color("#cf1232") # 风暴前的深红

var remaining_ratio := 1.0
var return_button: Button
var _storm_flash := 0.0
var _battle_seconds := 0.0
var _gauge: SubViewport
var _liquid: ShaderMaterial


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gauge = GAUGE.instantiate()
	add_child(_gauge)
	_liquid = _gauge.get_node("Gauge/Liquid").material_override
	# 两倍正交采样只用于模型，按钮仍在原生像素画布上。
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	size = Vector2(897, 16)
	texture = _gauge.get_texture()
	_update_liquid()

	return_button = Button.new()
	return_button.name = "ReturnToResultButton"
	return_button.flat = true
	return_button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return_button.icon = RETURN_ICON
	return_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return_button.tooltip_text = "返回结算"
	return_button.accessibility_name = "返回结算"
	return_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return_button.position = RETURN_CENTER - RETURN_HIT_SIZE * 0.5
	return_button.size = RETURN_HIT_SIZE
	return_button.hide()
	add_child(return_button)


func update_time(elapsed: float, fatigue_start: float) -> void:
	var remaining := maxf(fatigue_start - elapsed, 0.0)
	var ratio := clampf(remaining / fatigue_start, 0.0, 1.0) if fatigue_start > 0.0 else 0.0
	tooltip_text = "距疲劳风暴 %.1f秒" % remaining
	if ratio == remaining_ratio and (ratio == 0.0 or elapsed == _battle_seconds):
		return
	remaining_ratio = ratio
	_battle_seconds = elapsed
	_update_liquid()


func _get_fill_color() -> Color:
	if remaining_ratio >= 0.5:
		return FILL_YELLOW.lerp(FILL_GREEN, (remaining_ratio - 0.5) * 2.0)
	if remaining_ratio >= 0.25:
		return FILL_ORANGE.lerp(FILL_YELLOW, (remaining_ratio - 0.25) * 4.0)
	return FILL_RED.lerp(FILL_ORANGE, remaining_ratio * 4.0)


func set_storm_flash(strength: float) -> void:
	if _storm_flash == strength: return
	_storm_flash = strength
	_update_liquid()


func _update_liquid() -> void:
	if not _liquid: return
	_liquid.set_shader_parameter("remaining_ratio", remaining_ratio)
	_liquid.set_shader_parameter("tint", _get_fill_color())
	_liquid.set_shader_parameter("battle_seconds", _battle_seconds)
	_liquid.set_shader_parameter("storm_flash", _storm_flash)
	_gauge.render_target_update_mode = SubViewport.UPDATE_ONCE
