extends RefCounted

## 只定义桌面功能区的摆放。游戏路线、库存实例与局部手摆坐标不归这里管理。
const MAPS := {
	"spirit_stained_forest": {
		"stock": Vector2(6, 741), "hero": Vector2(1084, 765),
		"astral": [Vector2(27, 72), Vector2(75, 91), Vector2(123, 64)],
		"sentry": [Vector2(29, 132), Vector2(79, 135), Vector2(131, 132)],
	},
	"twisted_vein": {
		"stock": Vector2(4, 728), "hero": Vector2(1077, 760),
		"astral": [Vector2(29, 51), Vector2(78, 51), Vector2(125, 51)],
		"sentry": [Vector2(26, 118), Vector2(78, 118), Vector2(130, 118)],
	},
	"styx_tomb": {
		"stock": Vector2(9, 720), "hero": Vector2(1088, 752),
		"astral": [Vector2(38, 48), Vector2(96, 78), Vector2(39, 115)],
		"sentry": [Vector2(128, 126), Vector2(130, 42), Vector2(15, 83)],
	},
	"bone_tribe": {
		"stock": Vector2(5, 747), "hero": Vector2(1079, 767),
		"astral": [Vector2(126, 54), Vector2(82, 88), Vector2(25, 111)],
		"sentry": [Vector2(24, 43), Vector2(75, 40), Vector2(129, 128)],
	},
}


static func for_map(map_id: String) -> Dictionary:
	return MAPS.get(map_id, MAPS.twisted_vein)


static func reserved_regions(map_id: String) -> Array[Rect2]:
	# 地图布景可保留地形底色，但高树、矿车等实体不应侵入这两个功能底座。
	var layout := for_map(map_id)
	return [Rect2(layout.stock - Vector2(4, 6), Vector2(203, 201)), Rect2(layout.hero - Vector2(5, 12), Vector2(195, 373))]


static func drawer_regions() -> Array[Rect2]:
	# 四个抽屉完整拉出后的连续外沿，含边缘留白；高件不能从槽底或把手旁穿出。
	# 对手抽屉向棋盘内收起，外侧露出的整段桌面始终保持净空。
	return [Rect2(0, 150, 211, 551), Rect2(1065, 28, 215, 557)]
