extends ColorRect

signal opened

const CHEST := preload("res://assets/props/battle_reward_chest/reliquary.glb")
const PAINT := preload("res://shaders/battle_reward_chest.gdshader")
const GLOW := preload("res://shaders/battle_reward_glow.gdshader")
const SHADOW := preload("res://shaders/pixel_shadow.tres")
const HIT_SIZE := Vector2(174, 156) # 命中区域贴合关闭的箱身
const VEIL_COLOR := Color(0.04, 0.03, 0.02, 0.72) # 战场上的暗底遮罩
const POP_START_SCALE := 0.72 # 宝箱弹出时的等比起始尺寸
const POP_SECONDS := 0.28 # 宝箱弹出到正常尺寸的时长
const OPEN_SECONDS := 1.05 # 原版在 60 帧下从点击到发奖的实测时长
const LID_SECONDS := 7.0 / 16.0 # 原版第八帧抵达全开的时间
const VIEW_SIZE := Vector2i(208, 288) # 为向后翻起的箱盖和搭扣保留透明空间
const RENDER_SCALE := 2 # 双倍采样，缩回逻辑尺寸时每像素平均四个样本
const PIXELS_PER_METER := 98.0 # 正交投影下闭合外轮廓约为 152 × 139

var _view: SubViewport
var _lid: MeshInstance3D
var _catch: MeshInstance3D
var _paint := ShaderMaterial.new()
var _glow: ColorRect


func _ready() -> void:
	name = "BattleRewardChest"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 4095
	color = VEIL_COLOR
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var button := Button.new()
	button.name = "OpenBattleRewardChestButton"
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.tooltip_text = "打开宝箱"
	button.accessibility_name = "打开宝箱"
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	add_child(button)
	button.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	button.offset_left = -HIT_SIZE.x * 0.5
	button.offset_right = HIT_SIZE.x * 0.5
	button.offset_top = -HIT_SIZE.y * 0.5
	button.offset_bottom = HIT_SIZE.y * 0.5
	button.pivot_offset = HIT_SIZE * 0.5

	_add_shadow(button)
	_add_model(button)
	_add_glow(button)
	button.pressed.connect(_open.bind(button), CONNECT_ONE_SHOT)
	button.grab_focus()
	button.scale = Vector2.ONE * POP_START_SCALE
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(button, "scale", Vector2.ONE, POP_SECONDS)


func _add_shadow(button: Button) -> void:
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0.0, 0.57, 1.0])
	fade.gradient.colors = PackedColorArray([Color("160d20d9"), Color("170e20a6"), Color("170d2000")])
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(0.5, 0.5)
	fade.fill_to = Vector2(1.0, 0.5)
	fade.width = 196
	fade.height = 74
	var shadow := Sprite2D.new()
	shadow.name = "ChestShadow"
	shadow.material = SHADOW
	shadow.texture = fade
	shadow.position = button.pivot_offset + Vector2(5, 47)
	shadow.rotation = 0.08
	button.add_child(shadow)


func _add_model(button: Button) -> void:
	_view = SubViewport.new()
	_view.name = "ChestViewport"
	_view.world_3d = World3D.new()
	_view.size = VIEW_SIZE * RENDER_SCALE
	_view.transparent_bg = true
	_view.gui_disable_input = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	button.add_child(_view)

	var model := CHEST.instantiate() as Node3D
	_lid = model.get_node("Lid")
	_catch = _lid.get_node("Catch")
	_paint.shader = PAINT
	_paint.set_shader_parameter(&"reveal", 0.0)
	_paint.set_shader_parameter(&"samples_per_pixel", float(RENDER_SCALE))
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		part.material_override = _paint
	_view.add_child(model)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.size = VIEW_SIZE.x / PIXELS_PER_METER
	camera.rotation_degrees = Vector3(-35, 7, 0)
	camera.position = camera.basis.z * 4.0 + Vector3.UP * 0.573
	_view.add_child(camera)

	var image := Sprite2D.new()
	image.name = "ChestModel"
	image.texture = _view.get_texture()
	image.position = button.pivot_offset
	image.scale = Vector2.ONE / RENDER_SCALE
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	button.add_child(image)


func _add_glow(button: Button) -> void:
	_glow = ColorRect.new()
	_glow.name = "TreasureGlow"
	_glow.size = Vector2(288, 200)
	_glow.position = button.pivot_offset - _glow.size * Vector2(0.5, 0.67)
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.material = ShaderMaterial.new()
	_glow.material.shader = GLOW
	_glow.hide()
	button.add_child(_glow)


func _open(button: Button) -> void:
	button.disabled = true
	button.tooltip_text = ""
	_glow.show()
	var opening := create_tween()
	opening.tween_method(_pose, 0.0, OPEN_SECONDS, OPEN_SECONDS)
	opening.tween_callback(opened.emit)


func _pose(seconds: float) -> void:
	var light := smoothstep(0.105, 0.295, seconds) * (1.0 - 0.78 * smoothstep(0.32, 0.74, seconds))
	_glow.material.set_shader_parameter(&"seconds", seconds)
	_glow.material.set_shader_parameter(&"reveal", light)
	# 金光退去后只剩上浮星芒，保留最后一张三维画面。
	if seconds > LID_SECONDS and is_equal_approx(light, _paint.get_shader_parameter(&"reveal")):
		return
	# 搭扣先弹起，箱盖围绕模型后销转动，再轻轻回落。箱体和金币保持原位。
	var lift := smoothstep(0.065, 0.31, seconds)
	var settle := smoothstep(0.31, LID_SECONDS, seconds)
	_catch.rotation_degrees.x = -57.0 * smoothstep(0.0, 0.09, seconds) + 44.0 * smoothstep(0.15, 0.37, seconds)
	_lid.rotation_degrees.x = -105.0 * lift + 8.0 * settle
	_paint.set_shader_parameter(&"reveal", light)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
