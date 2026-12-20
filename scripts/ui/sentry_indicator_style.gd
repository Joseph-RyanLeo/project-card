class_name SentryIndicatorStyle
extends RefCounted

## 四个外观编号沿用存档顺序，放大贴图不改变逻辑占位。
const DISPLAY_SIZE := Vector2(44, 49) # 哨位的显示、命中和携带尺寸
const TEXTURES: Array[Texture2D] = [
	preload("res://assets/props/indicators/other/sentry.png"),
	preload("res://assets/props/indicators/other/sentry_2.png"),
	preload("res://assets/props/indicators/other/sentry_3.png"),
	preload("res://assets/props/indicators/other/sentry_4.png"),
]


static func get_texture(variant: int) -> Texture2D:
	return TEXTURES[variant] if variant >= 0 and variant < TEXTURES.size() else null


static func create_visual(indicator: SentryIndicator) -> TextureRect:
	if indicator == null:
		return null
	var texture := get_texture(indicator.visual_variant)
	return CelestialIndicatorStyle.create_token(texture, DISPLAY_SIZE) if texture != null else null
