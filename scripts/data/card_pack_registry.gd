class_name CardPackRegistry
extends RefCounted

## 卡包的权威归属表。卡牌可显式指定阵营；未指定时继承所属卡包。

const CardFactionScript = preload("res://scripts/data/card_faction.gd")

const PACKS := {
	&"ash_ledger": {"name": "灰烬证册", "faction": CardFactionScript.Id.RADIANT_ALLIANCE},
	&"ironwall_inscription": {"name": "铁壁铭刻", "faction": CardFactionScript.Id.RADIANT_ALLIANCE},
	&"silvermoon_chapter": {"name": "银月之章", "faction": CardFactionScript.Id.RADIANT_ALLIANCE},
	&"arcane_codex": {"name": "秘枢典籍", "faction": CardFactionScript.Id.HANSA_FEDERATION},
	&"gilded_formulae": {"name": "锻金配方", "faction": CardFactionScript.Id.HANSA_FEDERATION},
	&"thousand_sails_ledger": {"name": "千帆征册", "faction": CardFactionScript.Id.HANSA_FEDERATION},
	&"thousand_sails_bounty": {"name": "千帆悬赏", "faction": CardFactionScript.Id.HANSA_FEDERATION},
	&"briar_oath": {"name": "荆林誓约", "faction": CardFactionScript.Id.WILD_BEAST_NEST},
	&"insect_eaten_bestiary": {"name": "虫蚀图志", "faction": CardFactionScript.Id.WILD_BEAST_NEST},
	&"beastblood_hide": {"name": "兽血之皮", "faction": CardFactionScript.Id.WILD_BEAST_NEST},
	&"twisted_vein": {"name": "扭曲矿脉", "faction": CardFactionScript.Id.LABYRINTH, "encounter_only": true},
	&"labyrinth": {"name": "迷宫", "faction": CardFactionScript.Id.LABYRINTH},
	&"spirit_stained_forest": {"name": "灵染之森", "faction": CardFactionScript.Id.LABYRINTH, "encounter_only": true},
	&"styx_tomb": {"name": "冥河墓穴", "faction": CardFactionScript.Id.LABYRINTH, "encounter_only": true},
	&"gilded_commission": {"name": "镀金委托", "faction": CardFactionScript.Id.UNALIGNED},
}

# 这些归属用于事件或开发资源分类，没有独立卡包。
const CARD_GROUP_NAMES := {
	&"event_relics": "事件遗物",
	&"event_supplies": "事件补给",
	&"event_potions": "事件药剂",
	&"crystal_dragon_boss": "碎晶地龙",
	&"development_test": "开发测试",
}

const DEFAULT_CARD_BACKGROUNDS := {
	&"twisted_vein": {
		"texture": preload("res://assets/card_backgrounds/twisted_vein_common.png"),
	},
	&"spirit_stained_forest": {
		"texture": preload("res://assets/card_backgrounds/spirit_stained_forest_common.png"),
		"standard_offset": Vector2i(0, 19), # 79×95 普通立绘窗口沿用原稿的取景
	},
}


static func get_faction(pack_id: StringName) -> CardFaction.Id:
	var pack_data := PACKS.get(pack_id, {}) as Dictionary
	return int(pack_data.get("faction", CardFactionScript.Id.UNALIGNED)) as CardFaction.Id


static func get_display_name(pack_id: StringName) -> String:
	var pack_data := PACKS.get(pack_id, {}) as Dictionary
	return str(pack_data.get("name", CARD_GROUP_NAMES.get(pack_id, String(pack_id))))


static func is_encounter_pack(pack_id: StringName) -> bool:
	return PACKS.get(pack_id, {}).get("encounter_only", false)


static func belongs_to_pack(card: CardData, pack_id: StringName) -> bool:
	return card != null and (card.pack_id == pack_id or (pack_id == &"twisted_vein" and card.id in [&"rainbow_gold_ore", &"crystallized_remains", &"stone_of_greed", &"abandoned_toolbox", &"mining_pick"]))


static func get_default_background(card: CardData) -> Texture2D:
	return _get_default_background_data(card).get("texture") as Texture2D


static func get_standard_background_offset(card: CardData, fallback: Vector2i) -> Vector2i:
	return _get_default_background_data(card).get("standard_offset", fallback)


static func _get_default_background_data(card: CardData) -> Dictionary:
	for pack_id: StringName in DEFAULT_CARD_BACKGROUNDS:
		if belongs_to_pack(card, pack_id):
			return DEFAULT_CARD_BACKGROUNDS[pack_id]
	return {}
