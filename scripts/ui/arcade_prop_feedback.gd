extends Control

## 控件的命中范围不动，只有原稿实物与落影做整像素位移。悬停不会调用按钮。
const Finish = preload("res://scripts/ui/arcade_surface_finish.gd")
const LIGHT := preload("res://shaders/arcade_prop_light.gdshader")
const HOVER_SECONDS := 0.16 # 书脊抽出与键帽亮起的时长
const RETURN_SECONDS := 0.12 # 指针离开时落回的时长

var kind: Finish.Kind
var texture: Texture2D
var _art: TextureRect
var _shadow: TextureRect
var _finish: Control
var _motion: Tween
var _highlighted := false
var amount := 0.0:
	set(value):
		amount = value
		if not is_instance_valid(_art): return
		var offset := Vector2.ZERO
		if kind == Finish.Kind.RULEBOOK: offset.y = -roundf(4.0 * value)
		elif kind == Finish.Kind.COLLECTION: offset.x = -roundf(6.0 * value)
		_art.position = offset
		_finish.position = offset
		_shadow.position = Vector2(-1, 3 + roundf(3.0 * value))
		_shadow.modulate.a = 0.25 + value * 0.24
		_art.material.set_shader_parameter("hover_amount", value)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = texture.get_size()
	_shadow = _picture()
	_shadow.name = "ContactShadow"
	_shadow.modulate = Color(0.06, 0.025, 0.04, 0.25)
	_shadow.visible = kind != Finish.Kind.POWER
	_art = _picture()
	_art.name = "PropArt"
	var light := ShaderMaterial.new()
	light.shader = LIGHT
	light.set_shader_parameter("power_button", kind == Finish.Kind.POWER)
	_art.material = light
	_finish = Finish.new()
	_finish.kind = kind
	_finish.size = size
	add_child(_finish)
	amount = 0.0
	visibility_changed.connect(reset)


func _picture() -> TextureRect:
	var image := TextureRect.new()
	image.texture = texture
	image.size = size
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(image)
	return image


func highlight(enabled: bool) -> void:
	if enabled == _highlighted: return
	_highlighted = enabled
	if is_instance_valid(_motion): _motion.kill()
	_motion = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_motion.tween_property(self, "amount", 1.0 if enabled else 0.0, HOVER_SECONDS if enabled else RETURN_SECONDS)


func reset() -> void:
	if is_instance_valid(_motion): _motion.kill()
	_highlighted = false
	amount = 0.0
