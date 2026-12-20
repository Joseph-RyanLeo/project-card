extends ColorRect

const LIGHT := preload("res://shaders/rune_scrape_light.gdshader")
const BURST_SIZE := Vector2(55, 55) # 与 23 像素符文同为奇数边长，整像素对齐亮纹
const REVEAL_SECONDS := 2.0 # III 级镭射余光淡出秒数
const ELEMENT_SECONDS := 1.35 # II 级元素光更快回到原色


func _init(rune: AtlasTexture) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var light := ShaderMaterial.new()
	light.shader = LIGHT
	light.set_shader_parameter("rune_sheet", rune.atlas)
	light.set_shader_parameter("rune_origin", rune.region.position)
	material = light


func follow_cut(cover: TextureRect, mask: Texture2D) -> void:
	name = "RuneCutLight"
	size = cover.size
	# 与刮刀命中使用同一轮廓，遮罩在原位更新，未揭晓时随覆盖层一起重建。
	material.set_shader_parameter("scrape_mask", mask)
	cover.add_child(self)


func burst(center: Vector2, spread_seconds: float, level: int) -> void:
	name = "RuneRevealLight"
	z_index = 95 # 揭晓泛光位于卡面上方、工具下方
	size = BURST_SIZE
	position = center - size * 0.5
	material.set_shader_parameter("burst_size", size)
	var duration := ELEMENT_SECONDS if level == 2 else REVEAL_SECONDS
	material.set_shader_parameter("elemental", level == 2)
	material.set_shader_parameter("spread_end", spread_seconds / duration)
	material.set_shader_parameter("progress", 0.0)
	var tween := create_tween()
	tween.tween_property(material, "shader_parameter/progress", 1.0, duration)
	tween.tween_callback(queue_free)
