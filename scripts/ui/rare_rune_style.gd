@tool
extends RefCounted

const SHEET := preload("res://assets/runes/rare_runes.png")
const FLOW := preload("res://shaders/rare_rune_flow.gdshader")
# 原图行列间距不等，直接取 23×23 原图，不把行间透明像素带入符文。
const COLUMN_X := [5, 35, 65, 94, 124] # 暗、火、水、光、木，与一级流光图集同序
const ROW_Y := [2, 34, 64, 93, 122, 151, 179, 210, 241, 275, 306, 335, 365, 398, 426, 456]
const NAMES := [
	"宝剑", "法杖", "王冠", "星币", "圣杯", "巫帽", "邪异", "怀表",
	"骷髅", "披风", "十字", "手铳", "盾牌", "宝石", "锻台", "密令",
]


static func texture(row: int, column: int) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = SHEET
	atlas.region = Rect2(COLUMN_X[column], ROW_Y[row], 23, 23)
	atlas.filter_clip = true
	return atlas


static func flow_material(level: int) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = FLOW
	material.set_shader_parameter("holographic", level == 3)
	return material
