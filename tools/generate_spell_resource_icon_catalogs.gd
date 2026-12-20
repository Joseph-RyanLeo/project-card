extends SceneTree

## 导出当前模型渲染图以便核对裁切，保留项目内的原始图集。

const SpellPreparationStyle = preload("res://scripts/ui/spell_preparation_icon_style.gd")
const Cluster = preload("res://scripts/ui/resource_cluster.gd")
const SPELL_OUTPUT := "user://preparation_icon_catalog.png"
const RESOURCE_OUTPUT := "user://resource_indicator_catalog.png"


func _initialize() -> void:
	var spell_catalog := SpellPreparationStyle.TOKEN_ATLAS.get_image()
	var spell_result := spell_catalog.save_png(SPELL_OUTPUT)
	if spell_result != OK:
		push_error("无法保存法术准备图鉴：%s" % error_string(spell_result))
		quit(1)
		return
	# 资源图鉴按九个三维主体排列，不再按卡面品级生成五列底座。
	var cell := Vector2i(Cluster.Base.CELL) * 4
	var resource_catalog := Image.create_empty(3 * cell.x, 3 * cell.y, false, Image.FORMAT_RGBA8)
	for i in Cluster.KINDS.size():
		var texture := load(Cluster.DIRECTORY + String(Cluster.KINDS[i]) + ".png") as Texture2D
		var image := texture.get_image() if texture else null
		if image == null or image.get_size() != cell:
			push_error("资源主体俯视图缺失或尺寸不符：%s" % Cluster.KINDS[i])
			quit(1)
			return
		image.convert(Image.FORMAT_RGBA8)
		resource_catalog.blit_rect(image, Rect2i(Vector2i.ZERO, cell), Vector2i(i % 3, i / 3) * cell)
	var resource_result := resource_catalog.save_png(RESOURCE_OUTPUT)
	if resource_result != OK:
		push_error("无法保存资源指示物图鉴：%s" % error_string(resource_result))
		quit(1)
		return
	print("法术图鉴126×210、资源主体图鉴420×384。")
	quit()
