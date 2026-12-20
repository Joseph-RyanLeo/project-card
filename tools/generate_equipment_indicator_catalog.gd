extends SceneTree

## 逐列显示六类装备，五行从石到钻。直接输出实战的四倍分辨率图格。
const Style = preload("res://scripts/ui/equipment_indicator_style.gd")
const OUTPUT_PATH := "user://equipment_indicator_catalog.png"
const GAP := 2 # 相邻图标的透明间隔，单位为像素


func _initialize() -> void:
	var cell := Vector2i(Style.TEXTURE_SIZE)
	var step := cell + Vector2i.ONE * GAP
	var count := Vector2i(Style.TEXTURES.size(), Style.MATERIAL_NAMES.size())
	var size := count * step - Vector2i.ONE * GAP
	var catalog := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for x in count.x:
		var stem := (Style.TEXTURES.values()[x] as Texture2D).resource_path.get_file().get_basename()
		for y in count.y:
			var image := Style.get_preview_texture(stem, y, CardFaction.Id.RADIANT_ALLIANCE).get_image()
			if image == null or image.get_size() != cell:
				push_error("装备正交图的纹理尺寸不符")
				quit(1)
				return
			image.convert(Image.FORMAT_RGBA8)
			catalog.blit_rect(image, Rect2i(Vector2i.ZERO, cell), Vector2i(x, y) * step)
	var result := catalog.save_png(OUTPUT_PATH)
	if result != OK:
		push_error("装备预览生成失败 " + error_string(result))
		quit(1)
		return
	print("装备预览已生成 ", ProjectSettings.globalize_path(OUTPUT_PATH))
	quit()
