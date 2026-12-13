extends Control

## 未发现卡只创建允许的暗示节点，隐藏信息不会进入文字、提示或可检视卡面。
const CARD = preload("res://scenes/ui/CardView.tscn")
const SIZE := Vector2(99, 136) # 未发现卡与真实卡保持原生相同尺寸
const HINT_ALPHA := 0.42 # 暗示整体压暗程度
const ACTION_SECONDS := 1.6 # 每个行动图标完整显示的时间
const ACTION_FADE_SECONDS := 0.18 # 行动图标淡出与淡入各自的时长
const ActionTabStyle = preload("res://scripts/ui/collection_action_tab_style.gd")


static func cycle_action_icon(icon: TextureRect, card: CardData) -> void:
	var actions: Array = card.acquisition_action_types if not card.acquisition_action_types.is_empty() else [card.action_type]
	icon.texture = ActionTabStyle.ICONS[actions[0]]
	if actions.size() == 1: return
	var rotation := icon.create_tween().set_loops()
	for i: int in actions.size():
		var next: Texture2D = ActionTabStyle.ICONS[actions[(i + 1) % actions.size()]]
		rotation.tween_interval(ACTION_SECONDS)
		rotation.tween_property(icon, "self_modulate:a", 0.0, ACTION_FADE_SECONDS)
		rotation.tween_callback(func(): icon.texture = next)
		rotation.tween_property(icon, "self_modulate:a", 1.0, ACTION_FADE_SECONDS)

func setup(card: CardData) -> void:
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	modulate = Color(HINT_ALPHA, HINT_ALPHA, HINT_ALPHA)
	var background_window := Control.new()
	background_window.size = SIZE
	background_window.clip_contents = true
	background_window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background_window)
	var background := TextureRect.new()
	background.name = "HintBackground"
	background.texture = card.get_background_texture()
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP
	background.size = background.texture.get_size()
	# 图鉴暗示铺满整张卡，使用与超框相同的背景取景。
	background.position = ((SIZE - background.size) * 0.5).floor() + Vector2(card.get_background_offset(card.background_style, true))
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background_window.add_child(background)
	var frame := TextureRect.new()
	frame.name = "HintRarityFrame"
	frame.texture = load("res://assets/card_frames/card_frame_%s.png" % card.get_rarity_asset_key())
	frame.size = SIZE
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	# 借用现有纹理查询，不把隐藏定义绑定到CardView，也不创建拥有实例。
	var helper := CARD.instantiate() as CardView
	var identity := helper._get_identity_texture(card)
	if identity != null:
		var icon := TextureRect.new()
		icon.name = "HintIdentity"
		icon.texture = identity
		icon.position = Vector2(49, 100) - (identity.get_size() * 0.5).floor() # 沿用卡面种族／类别图标中心
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(icon)
	if card.card_type == CardData.CardType.MINION:
		var action := TextureRect.new()
		action.name = "HintAction"
		action.position = Vector2(-4, -4) # 行动暗示放在左上角，避开背景中心
		action.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(action)
		cycle_action_icon(action, card)
	helper.free()
