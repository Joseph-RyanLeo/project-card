class_name SpellPreparationIconStyle
extends RefCounted

## 正交图集按准备栏列序排列，整张卡的品级角标继续用独立的原画图集。
const TOKEN_ATLAS: Texture2D = preload("res://assets/props/indicators/spell/tokens.png")
const TOKEN_ROWS := ["book", "crystal", "circle", "seal", "flame"] # 启动时可用 --spell-token=名称 临时选一行
const DISPLAY_SIZE := Vector2(42, 42) # 令牌、拖动和插入虚影共用的原生尺寸
const TEXTURE_SIZE := DISPLAY_SIZE * 4.0 # 原模型四倍正交渲染，放大时仍使用原始细节
const GUTTER := Vector2(4, 4) # 每格各边一逻辑像素透明隔离带
const BODY_LIGHT := preload("res://shaders/indicator_light.tres")
const SHADOW_LIGHT := preload("res://shaders/pixel_shadow.tres")
const SHADOW_OFFSET := Vector2(0, 1) # 沿用原图底部一像素接触影
const SHADOW_COLOR := Color(0.08, 0.025, 0.105, 0.58) # 保留原底座偏紫的暗色
static var _selected_row := _select_row()
static var _tokens := {}

const ICON_ATLAS: Texture2D = preload("res://assets/card_ui/spells/source/preparation_icons.png")
const ICON_X := [0, 64, 126] # 图案原图从左到右：条件、准备、即时
const ICON_WIDTH := [24, 24, 26] # 三列图案的原生宽度
const ICON_Y := [0, 41, 86, 125, 170] # 图案从上到下对应I～V品级
const ICON_HEIGHT: int = 32 # 每个法术启动图案的原生高度


static func _select_row() -> int:
	var row := 0
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--spell-token="):
			var choice := arg.trim_prefix("--spell-token=")
			row = TOKEN_ROWS.find(choice)
			if row < 0:
				push_warning("未找到法术令牌 %s，临时使用首行预览。" % choice)
				row = 0
			break
	return row


static func get_preview_texture(stem: String, column: int) -> AtlasTexture:
	return _get_region(TOKEN_ROWS.find(stem), column)


static func get_texture(card: CardData) -> Texture2D:
	return _get_region(_selected_row, card.get_spell_preparation_column())


static func _get_region(row: int, column: int) -> AtlasTexture:
	if row < 0 or column < 0 or column >= 3:
		return null
	var key := Vector2i(column, row)
	if not _tokens.has(key):
		var token := AtlasTexture.new()
		token.atlas = TOKEN_ATLAS
		var step := TEXTURE_SIZE + GUTTER * 2.0
		token.region = Rect2(GUTTER + Vector2(key) * step, TEXTURE_SIZE)
		token.filter_clip = true
		_tokens[key] = token
	return _tokens[key]


static func bind_visual(visual: Control, texture: Texture2D, size := DISPLAY_SIZE) -> void:
	# 贴图的实际分辨率不参与排版、鼠标命中或拖动中心计算。
	if visual is TextureButton:
		visual.ignore_texture_size = true
		visual.stretch_mode = TextureButton.STRETCH_SCALE
		visual.texture_normal = texture
	elif visual is TextureRect:
		visual.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		visual.texture = texture
	visual.size = size
	visual.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	visual.material = BODY_LIGHT
	# 挂在自身后面，跟随半叠层次、释放透明度、携带与落位变换。
	var shadow := visual.get_node_or_null("SpellShadow") as TextureRect
	if shadow == null:
		shadow = TextureRect.new()
		shadow.name = "SpellShadow"
		shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shadow.show_behind_parent = true
		shadow.position = SHADOW_OFFSET
		shadow.material = SHADOW_LIGHT
		shadow.modulate = SHADOW_COLOR
		visual.add_child(shadow)
	shadow.size = size
	shadow.texture = texture


static func source_column_for_trigger(kind: CardData.SpellTriggerKind) -> int:
	match kind:
		CardData.SpellTriggerKind.CONDITIONAL:
			return 0
		CardData.SpellTriggerKind.PREPARED:
			return 1
		CardData.SpellTriggerKind.INSTANT:
			return 2
		_:
			return -1


static func get_icon_region(source_column: int, rarity: CardData.Rarity) -> Rect2:
	if source_column < 0 or source_column >= ICON_X.size():
		return Rect2()
	var rarity_index := int(rarity)
	if rarity_index < 0 or rarity_index >= ICON_Y.size():
		return Rect2()
	return Rect2(
		ICON_X[source_column],
		ICON_Y[rarity_index],
		ICON_WIDTH[source_column],
		ICON_HEIGHT
	)
