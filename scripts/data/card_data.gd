@tool
class_name CardData
extends Resource

## 单张卡牌的可序列化配置资源。
## 这里只保存不会随战斗临时变化的基础资料；卡牌节点负责显示，
## 小队顺序和遮挡关系则由 SquadData 保存。

const CardFactionScript = preload("res://scripts/data/card_faction.gd")
const CardPackRegistryScript = preload("res://scripts/data/card_pack_registry.gd")
const BACKGROUND_SETTINGS: CardBackgroundSettings = preload("res://resources/ui/card_background_settings.tres")
const ART_OFFSET_KEYS: Array[StringName] = [&"plain", &"overframe"]

enum BackgroundStyle { ORIGINAL, BLUE_ALLEY, SUNNY_SQUARE, EMBERSEA_NIGHT }

const BACKGROUND_NAMES := ["原始背景", "蓝色街巷", "晴日广场", "余烬秘渊"]
const BACKGROUND_TEXTURES: Array[Texture2D] = [
	preload("res://assets/card_backgrounds/card_background_placeholder.png"),
	preload("res://assets/card_backgrounds/blue_alley.png"),
	preload("res://assets/card_backgrounds/sunny_square.png"),
	preload("res://assets/card_backgrounds/embersea_night.png"),
]

enum CardType {
	MINION,
	EQUIPMENT,
	SPELL,
	RESOURCE,
}

enum ActionType {
	MELEE,
	RANGED,
	MAGIC,
	HEAL,
	DEFENSE,
}

enum ElementType {
	FIRE,
	WATER,
	WOOD,
	LIGHT,
	DARK,
}

enum RaceType {
	HUMAN,
	ELF,
	DWARF,
	CONSTRUCT,
	ELEMENTAL,
	UNDEAD,
	DEMON,
	BEAST,
	PLANT,
	NONE,
	SPIRIT,
}

enum Rarity {
	I,
	II,
	III,
	IV,
	V,
}

enum SpellType {
	ENHANCE,
	SUMMON,
	DAMAGE,
	SUPPORT,
	DISRUPTION,
	ELEMENT,
}

enum SpellTriggerKind {
	UNASSIGNED,
	INSTANT,
	CONDITIONAL,
	PREPARED,
}

enum ResourceType {
	MINERAL,
	PLANT,
	RELIC,
	FOOD,
}

enum EquipmentType {
	RANGED_WEAPON,
	MELEE_WEAPON,
	ARMOR,
	ACCESSORY,
	FOCUS,
	CONSUMABLE,
}

const MAXIMUM_BASE_VALUE: int = 99 # 卡面基础行动数值上限；牌型倍率后的最终结果不受此上限限制
const MINIMUM_COOLDOWN_SECONDS: float = 0.5 # 卡牌可配置的最低基础冷却秒数
const MAXIMUM_COOLDOWN_SECONDS: float = 99.0 # 卡牌可配置及显示的最高基础冷却秒数
const MAXIMUM_HEALTH: int = 999 # 最大生命与战斗当前生命的统一上限
const MAXIMUM_ARMOR: int = 999 # 初始护甲与战斗临时护甲的统一上限

## 基础规则字段：由 .tres 卡牌资源编辑，运行时 UI 只读取。
@export var id: StringName = &"" # 卡牌数据的稳定标识，不使用显示名称代替
@export var display_name: String = "" # 卡面显示名称
@export var pack_id: StringName = &"" # 所属卡包稳定标识；开发测试卡使用独立标识，避免混入正式卡池
@export var faction: CardFaction.Id = CardFaction.Id.UNALIGNED # 卡牌显式阵营；未设置时继承所属卡包阵营
@export var is_available: bool = true # 是否进入当前可用卡池；停用卡仍可保留资源与美术
@export var effect_ids: Array[StringName] = [] # 绑定到通用效果目录的原子效果 ID
@export var keywords: Array[StringName] = [] # 卡牌关键词；由对应权威规则读取，不在这里直接运行战斗结算
@export var content_effect: StringName = &"" # 已实现内容运行时的效果键；复杂连锁集中执行
@export var mining_uses: int = 0 # 有限开采次数；无限开采由有效内容效果提供
@export var spell_durability_unlimited: bool = false # 无限耐久法术正常准备、保存，但战后不扣耐久
@export var equipment_durability: int = 0 # 装备跨战耐久；0表示无整局次数限制
@export var deferred_effect_hooks: Dictionary = {} # 尚未实现系统的严格后续钩子；运行时不得提前触发
@export var is_derived: bool = false # 是否为战斗衍生卡；死亡触发与奖励池会读取
@export var card_type: CardType = CardType.MINION # 卡牌大类，当前 Demo 主要使用随从
@export var action_type: ActionType = ActionType.MELEE # 行动图标与行动方式
@export var acquisition_action_types: Array[ActionType] = [] # 获得时可随机确定行动方式的候选；为空时沿用 action_type
@export_range(-1, 4, 1) var preferred_target_action_type: int = -1 # 普通攻击明确优先寻找的敌方行动类型；-1 表示没有额外目标偏好
@export_range(0, MAXIMUM_BASE_VALUE, 1) var base_value: int = 1: # 行动的基础数值
	set(value):
		base_value = clampi(value, 0, MAXIMUM_BASE_VALUE)
@export_range(MINIMUM_COOLDOWN_SECONDS, MAXIMUM_COOLDOWN_SECONDS, 0.1) var cooldown_seconds: float = 3.0: # 自动战斗中的行动冷却秒数
	set(value):
		cooldown_seconds = clampf(
			value,
			MINIMUM_COOLDOWN_SECONDS,
			MAXIMUM_COOLDOWN_SECONDS
		)
@export_range(0, MAXIMUM_HEALTH, 1) var max_health: int = 10: # 最大生命值
	set(value):
		max_health = clampi(value, 0, MAXIMUM_HEALTH)
@export_range(0, MAXIMUM_ARMOR, 1) var armor: int = 0: # 初始护甲值
	set(value):
		armor = clampi(value, 0, MAXIMUM_ARMOR)
@export var runes: Array[ElementType] = [] # 卡面三个符文槽从左到右的元素
@export var race_type: RaceType = RaceType.HUMAN # 种族图标与种族规则来源
@export var rarity: Rarity = Rarity.I # 卡框、种族图标配色与稀有度显示
@export var spell_type: SpellType = SpellType.ENHANCE # 法术中央类型图标与搜索名称
@export var spell_trigger_kind: SpellTriggerKind = SpellTriggerKind.UNASSIGNED # 法术启动类别；旧占位卡待确认后再分配
@export var spell_preparation_seconds: float = -1.0 # 准备类进入读秒位置后所需秒数；-1表示尚未设计，不参与读秒
@export var equipment_type: EquipmentType = EquipmentType.RANGED_WEAPON # 装备中央类型图标与搜索名称
@export var resource_type: ResourceType = ResourceType.MINERAL # 资源卡立绘下部的种类图标
@export_range(-99, 99, 1) var equipment_action_delta: int = 0 # 装备对基础行动数值的临时占位变化量
@export_range(-99, 99, 1) var equipment_zeal_delta: int = 0 # 装备提供的带正负号热诚层数；每层按现有战斗规则改变5%冷却速度
@export_range(-99, 99, 1) var equipment_health_delta: int = 0 # 装备对生命值的临时占位加成
@export_range(-99, 99, 1) var equipment_armor_delta: int = 0 # 装备对护甲值的带符号修正
@export_range(-1, 8, 1) var wound_slot_count: int = -1 # -1按稀有度取默认伤势槽数；非负值用于明确覆盖
@export_range(-1, 8, 1) var emblem_slot_count: int = -1 # -1按稀有度取默认纹章槽数；非负值用于明确覆盖
@export var slot_layout: Array[int] = [] # 特殊卡可固定8项槽位类别；留空时OwnedCard获得时随机抽合法布局
@export var slot_override_reason: String = "" # 随从采用非默认槽数或固定布局时记录已确认的规则出处

## 卡面美术字段：人物偏移只改变取景，不改变 99×136 卡牌逻辑尺寸。
@export var background_texture: Texture2D # 卡牌专用的原始背景；空值沿用所属包或通用背景
@export var background_style: BackgroundStyle = BackgroundStyle.ORIGINAL # 立绘下方选用的背景
@export var background_offsets: Dictionary[int, Vector2i] = {} # 非超框随从按背景保存的像素偏移
@export var background_overframe_offsets: Dictionary[int, Vector2i] = {} # 超框卡及装备、法术、资源全部外观按背景保存的像素偏移
@export var art_texture: Texture2D # 卡牌人物立绘
@export var inspection_art_layers: Array[Texture2D] = [] # 检视时从后到前叠放的透明立绘图层，和原图共用取景尺寸
@export var inspection_art_layer_names: PackedStringArray = [] # 按拆层素材顺序填写调整器中的名称
@export var inspection_art_depths: Dictionary[StringName, float] = {} # 各图层相对全局全息景深的倍率，按素材路径保存
@export var art_normal_texture: Texture2D # 可选立绘法线贴图；为空时预览仍保留 3D 与整卡扫光
@export var art_offset: Vector2i = Vector2i.ZERO # 所有非超框卡共用的立绘像素偏移
@export var art_finish_offsets: Dictionary[StringName, Vector2i] = {} # 超框立绘像素偏移，旧资源沿用 overframe 键
@export_multiline var effect_text: String = "" # 收藏、商店等非战场的效果说明
@export_multiline var front_effect_text: String = "" # 前排效果说明；空文本沿用通用说明
@export_multiline var back_effect_text: String = "" # 后排效果说明；空文本沿用通用说明

const INSPECTION_BACKGROUND_DEPTH := 2.4 # 背景相对主体的默认景深倍率
const INSPECTION_REAR_DEPTH := 1.62 # 最后侧透明层相对主体的默认景深倍率
const INSPECTION_FRONT_DEPTH := 0.42 # 最前侧透明层相对主体的默认景深倍率
const INSPECTION_MAX_DEPTH := 4.0 # 卡面调整器允许的最远景深倍率


func get_inspection_layer_key(index: int) -> StringName:
	if index == 0: return &"background"
	var texture := inspection_art_layers[index - 1]
	if texture != null and not texture.resource_path.is_empty(): return StringName(texture.resource_path)
	return StringName("art_layer_%d" % index)


func get_default_inspection_layer_depth(index: int) -> float:
	if index == 0: return INSPECTION_BACKGROUND_DEPTH
	if inspection_art_layers.size() <= 1: return 1.0
	return lerpf(INSPECTION_REAR_DEPTH, INSPECTION_FRONT_DEPTH, float(index - 1) / (inspection_art_layers.size() - 1))


func get_inspection_layer_depth(index: int) -> float:
	var fallback := get_default_inspection_layer_depth(index)
	var depth := float(inspection_art_depths.get(get_inspection_layer_key(index), fallback))
	return clampf(depth, 0.0, INSPECTION_MAX_DEPTH) if is_finite(depth) else fallback


func get_background_texture() -> Texture2D:
	if background_style == BackgroundStyle.ORIGINAL:
		if background_texture != null:
			return background_texture
		var pack_background := CardPackRegistryScript.get_default_background(self)
		if pack_background != null:
			return pack_background
	return BACKGROUND_TEXTURES[background_style]


func uses_overframe_background(overframe: bool) -> bool:
	return overframe or card_type != CardType.MINION


func get_background_offset(style: BackgroundStyle, overframe: bool = false) -> Vector2i:
	var use_overframe := uses_overframe_background(overframe)
	var offsets := background_overframe_offsets if use_overframe else background_offsets
	if offsets.has(style):
		return offsets[style]
	var fallback := BACKGROUND_SETTINGS.get_offset(style, use_overframe)
	if style == BackgroundStyle.ORIGINAL and background_texture == null and not use_overframe:
		return CardPackRegistryScript.get_standard_background_offset(self, fallback)
	return fallback


func set_background_offset(style: BackgroundStyle, value: Vector2i, overframe: bool = false) -> void:
	var offsets := background_overframe_offsets if uses_overframe_background(overframe) else background_offsets
	offsets[style] = value


func get_art_offset_for_finish(finish: StringName) -> Vector2i:
	return art_finish_offsets.get(&"overframe", art_offset) if finish == &"overframe" else art_offset


func set_art_offset_for_finish(finish: StringName, value: Vector2i) -> void:
	if finish == &"overframe":
		art_finish_offsets = {&"overframe": value}
	else:
		# 超框未单独配置时，首次调整非超框取景前固定它原先的坐标。
		art_finish_offsets = {&"overframe": get_art_offset_for_finish(&"overframe")}
		art_offset = value


func set_art_offset_for_all_finishes(value: Vector2i) -> void:
	art_offset = value
	art_finish_offsets.clear()


func get_effect_text_for_row(row: StringName = &"") -> String:
	if row == &"front" or String(row).ends_with("_front"):
		return front_effect_text if not front_effect_text.is_empty() else effect_text
	if row == &"back" or String(row).ends_with("_back"):
		return back_effect_text if not back_effect_text.is_empty() else effect_text
	return effect_text


func supports_action(action: int) -> bool:
	if card_type != CardType.MINION: return false
	return action == action_type if acquisition_action_types.is_empty() else acquisition_action_types.has(action)


func matches_collection_search(query: String) -> bool:
	if query.is_empty(): return true
	var subtype := get_race_name()
	if card_type == CardType.SPELL:
		subtype = get_spell_type_name()
	elif card_type == CardType.EQUIPMENT:
		subtype = get_equipment_type_name()
	var searchable := "%s %s %s %s" % [display_name, get_card_type_name(), subtype, effect_text]
	return searchable.to_lower().contains(query)


func get_action_type_name() -> String:
	# 枚举到中文的转换集中在数据层，避免每个 UI 重复维护同一张表。
	return get_action_type_name_for(action_type)


func has_keyword(keyword: StringName) -> bool:
	# 关键词判断集中在卡牌数据层，避免编队、战斗和 UI 各自比较不同字符串。
	return keywords.has(keyword)


static func get_action_type_name_for(value: ActionType) -> String:
	match value:
		ActionType.MELEE:
			return "近战"
		ActionType.RANGED:
			return "远程"
		ActionType.MAGIC:
			return "法术"
		ActionType.HEAL:
			return "治疗"
		ActionType.DEFENSE:
			return "防御"
		_:
			return "未知"


func get_card_type_name() -> String:
	return ["随从", "装备", "法术", "资源"][card_type]


func get_spell_type_name() -> String:
	return ["强化", "召唤", "伤害", "支援", "干扰", "元素"][spell_type]


func get_spell_preparation_column() -> int:
	# 逻辑列序是准备栏从左到右：即时、条件、准备；与原素材列序不同。
	match spell_trigger_kind:
		SpellTriggerKind.INSTANT:
			return 0
		SpellTriggerKind.CONDITIONAL:
			return 1
		SpellTriggerKind.PREPARED:
			return 2
		_:
			return -1


func get_equipment_type_name() -> String:
	return ["远程武器", "近战武器", "防具", "饰品", "法器", "消耗品"][equipment_type]


func get_resource_type_name() -> String:
	return ["矿物", "植物", "遗物", "食物"][resource_type]


func get_effective_faction() -> CardFaction.Id:
	return (
		faction
		if faction != CardFaction.Id.UNALIGNED
		else CardPackRegistryScript.get_faction(pack_id)
	)


func get_faction_name() -> String:
	return CardFactionScript.get_display_name(get_effective_faction())


func get_base_target_priority() -> int:
	# 受击权重只由行动方式决定，避免卡牌资源与规则表形成双重权威。
	return get_base_target_priority_for_action(action_type)


static func get_base_target_priority_for_action(value: ActionType) -> int:
	match value:
		ActionType.MELEE:
			return 8
		ActionType.RANGED:
			return 4
		ActionType.MAGIC:
			return 6
		ActionType.HEAL:
			return 2
		ActionType.DEFENSE:
			return 10
		_:
			return 1


func get_element_type_name(element_type: ElementType) -> String:
	match element_type:
		ElementType.FIRE:
			return "火"
		ElementType.WATER:
			return "水"
		ElementType.WOOD:
			return "木"
		ElementType.LIGHT:
			return "光"
		ElementType.DARK:
			return "暗"
		_:
			return "未知"


func get_race_asset_key() -> String:
	# 数组顺序必须与 RaceType 枚举一致；键名用于拼接资源路径。
	return [
		"human",
		"elf",
		"dwarf",
		"construct",
		"elemental",
		"undead",
		"demon",
		"beast",
		"plant",
		"",
		"",
	][race_type]


func get_rarity_asset_key() -> String:
	# 数组顺序必须与 Rarity 枚举一致。
	return ["i", "ii", "iii", "iv", "v"][rarity]


func get_race_name() -> String:
	return [
		"人类",
		"精灵",
		"矮人",
		"造物",
		"元素",
		"亡灵",
		"魔族",
		"野兽",
		"植物",
		"无",
		"虚灵",
	][race_type]


func get_rarity_name() -> String:
	return ["I", "II", "III", "IV", "V"][rarity]


func is_unique_while_owned() -> bool:
	# 这是同名持有限制，按稳定id判断；永久移除后恢复获取资格。
	return rarity == Rarity.IV or card_type == CardType.EQUIPMENT


func references_resource_rules() -> bool:
	if card_type == CardType.RESOURCE or mining_uses != 0: return true
	for keyword: String in ["开采", "资源", "矿物", "植物", "遗物"]:
		if effect_text.contains(keyword): return true
	return false
