class_name CelestialIndicatorStyle
extends RefCounted

## 彩色贴图只负责显示，原 1× 轮廓决定逻辑尺寸和卡面吸附。卷轴角度不同，分别保留遮罩。
const TEXTURES := {
	CelestialIndicator.Kind.MOON: preload("res://assets/props/indicators/other/moon.png"),
	CelestialIndicator.Kind.STAR: preload("res://assets/props/indicators/other/star.png"),
	CelestialIndicator.Kind.SUN: preload("res://assets/props/indicators/other/sun.png"),
	CelestialIndicator.Kind.CLEANUP: preload("res://assets/props/indicators/other/cleanup.png"),
	CelestialIndicator.Kind.MERCENARY: preload("res://assets/props/indicators/other/mercenary.png"),
	CelestialIndicator.Kind.SUPPLIES: preload("res://assets/props/indicators/other/supplies.png"),
}
const PLACEMENT_MASKS := {
	CelestialIndicator.Kind.MOON: preload("res://assets/props/indicators/other/placement/moon.png"),
	CelestialIndicator.Kind.STAR: preload("res://assets/props/indicators/other/placement/star.png"),
	CelestialIndicator.Kind.SUN: preload("res://assets/props/indicators/other/placement/sun.png"),
	CelestialIndicator.Kind.CLEANUP: preload("res://assets/props/indicators/other/placement/cleanup.png"),
	CelestialIndicator.Kind.MERCENARY: preload("res://assets/props/indicators/other/placement/mercenary.png"),
	CelestialIndicator.Kind.SUPPLIES: preload("res://assets/props/indicators/other/placement/supplies.png"),
}


static func get_texture(kind: int) -> Texture2D:
	return TEXTURES.get(kind)


static func get_display_size(kind: int) -> Vector2:
	return PLACEMENT_MASKS[kind].get_size()


static func bind_visual(visual: TextureRect, texture: Texture2D, shadow: TextureRect = null) -> void:
	# 只在实物本身处理背光。投影始终独立，随同一张图的透明轮廓缩放。
	visual.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	visual.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	visual.material = preload("res://shaders/indicator_light.tres")
	visual.texture = texture
	if shadow != null:
		shadow.texture_filter = visual.texture_filter
		shadow.texture = texture
		shadow.size = visual.size


static func create_token(texture: Texture2D, display_size: Vector2, lifted: bool = false) -> TextureRect:
	var view := TextureRect.new()
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.custom_minimum_size = display_size
	view.size = display_size
	var shadow := EquipmentIndicatorStyle.create_shadow(display_size, lifted)
	# 预览投影仅在自身后方，保持在目录底色和同层其他预览之上。
	shadow.z_index = 0
	bind_visual(view, texture, shadow)
	view.add_child(shadow)
	return view


static func create_visual(indicator: CelestialIndicator) -> TextureRect:
	var view := create_token(get_texture(indicator.kind), get_display_size(indicator.kind))
	view.z_index = EquipmentIndicatorStyle.INDICATOR_Z_INDEX
	return view
