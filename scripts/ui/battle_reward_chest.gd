extends ColorRect

signal opened

const FRAMES: SpriteFrames = preload("res://resources/ui/battle_reward_chest_frames.tres")
const HIT_SIZE := Vector2(174, 156) # 命中区域贴合关闭的箱身
const ART_OFFSET := Vector2(2, -36) # 补偿原图透明留白，让闭合箱身的中心对齐屏幕中心
const VEIL_COLOR := Color(0.04, 0.03, 0.02, 0.72) # 战场上的暗底遮罩
const POP_START_SCALE := 0.72 # 宝箱弹出时的等比起始尺寸
const POP_SECONDS := 0.28 # 宝箱弹出到正常尺寸的时长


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

	var sprite := AnimatedSprite2D.new()
	sprite.name = "ChestAnimation"
	sprite.sprite_frames = FRAMES
	sprite.animation = &"open"
	sprite.position = HIT_SIZE * 0.5 + ART_OFFSET
	button.add_child(sprite)
	button.pressed.connect(func() -> void:
		button.disabled = true
		button.tooltip_text = ""
		sprite.play(&"open")
	)
	sprite.animation_finished.connect(opened.emit)
	button.grab_focus()
	button.scale = Vector2.ONE * POP_START_SCALE
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(button, "scale", Vector2.ONE, POP_SECONDS)
