class_name ResourceIndicatorStyle
extends RefCounted

## 卡面本身仍保留品级角标和中央小图。板上的三维拼图由 ResourceCluster 装配。

const BADGE_ATLAS: Texture2D = preload("res://assets/card_ui/resources/source/rarity_badges.png")
const CARD_TYPE_ATLASES: Array[Texture2D] = [
	preload("res://assets/card_ui/resources/source/type_grade_i.png"),
	preload("res://assets/card_ui/resources/source/type_grade_ii.png"),
	preload("res://assets/card_ui/resources/source/type_grade_iii.png"),
	preload("res://assets/card_ui/resources/source/type_grade_iv.png"),
	preload("res://assets/card_ui/resources/source/type_grade_v.png"),
] # 卡面中央小图按I～V品级索引，原素材文件由图12～图8反向排列
const BADGE_Y_BY_RARITY := [0, 121, 91, 62, 31] # 角标原图自上而下为I、V、IV、III、II
const CARD_TYPE_Y := [0, 17, 31, 44] # 卡面中央小图自上而下为矿物、植物、遗物、食物
const CARD_TYPE_HEIGHT := [11, 9, 9, 10] # 四类卡面小图的原生高度


static func get_badge_region(rarity: CardData.Rarity) -> Rect2:
	var rarity_index := int(rarity)
	if rarity_index < 0 or rarity_index >= BADGE_Y_BY_RARITY.size():
		return Rect2()
	return Rect2(0, BADGE_Y_BY_RARITY[rarity_index], 21, 26)


static func get_card_type_texture(rarity: CardData.Rarity, resource_type: int) -> AtlasTexture:
	var rarity_index := int(rarity)
	if rarity_index < 0 or rarity_index >= CARD_TYPE_ATLASES.size():
		return null
	if resource_type < 0 or resource_type >= CARD_TYPE_Y.size():
		return null
	var texture := AtlasTexture.new()
	texture.atlas = CARD_TYPE_ATLASES[rarity_index]
	texture.region = Rect2(0, CARD_TYPE_Y[resource_type], 11, CARD_TYPE_HEIGHT[resource_type])
	return texture
