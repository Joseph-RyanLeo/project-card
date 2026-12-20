class_name OwnedCard
extends Resource

## 玩家在本局中实际拥有的一张卡牌。
## CardData 继续只保存共享定义；永久成长、伤势、纹章等可变状态必须留在这里，
## 避免两张同名卡因共用同一份 .tres 资源而互相污染。

const RUNE_ENGRAVER_PROGRESS: StringName = &"rune_engraver_wins"
const RUNE_ENGRAVER_WINS_REQUIRED: int = 2 # 符文刻匠每次元素贴纸奖励需要的累计胜利存活场数
const SERAPHINA_PROGRESS := &"seraphina_rush_count"
const SERAPHINA_REQUIRED := 20 # 塞拉菲娜解锁双突击所需的实际友方突击次数
const NYX_ROADS_PROGRESS := &"nyx_roads"
const NYX_ROADS_REQUIRED := 16 # 契约奈克斯任务需选中的指定道路次数
const MISSION_GOAL := &"secret_mission_goal"
const MISSION_REWARD := &"secret_mission_reward"
const MISSION_PROGRESS := &"secret_mission_progress"
const MISSION_DONE := &"secret_mission_done"
const MISSION_ZEAL := &"secret_mission_zeal"
enum MissionGoal { KILLS, FULL_SLOTS, PACKS, SPELLS, SCRAPERS, MINING }
const MISSION_TARGETS := [10, 1, 5, 10, 15, 6] # 六种任务对应的完成门槛
const MISSION_GOAL_TEXT := ["消灭10个敌人", "佩戴者纹章和符文全满", "打开5个卡包", "打出10次法术", "使用15次刮刀", "开采6张资源卡"]
const MISSION_REWARD_TEXT := ["50金币", "10个纹章", "2个大卡包", "装备保留，+6/+10", "5个装备", "装备保留，-3攻击力、+10热诚", "10个矿物及幽魂矿镐", "4个元素贴纸", "万能和混沌贴纸各一", "本局刮刀无限"]
const TEMPORARY_EQUIPMENT := &"temporary_equipment"
const STAT_BASE_VALUE: StringName = &"base_value"
const STAT_MAX_HEALTH: StringName = &"max_health"
const STAT_BONUS_VALUE: StringName = &"bonus_value" # 本局永久的普通数值加成，计入绿字差额
const STAT_BONUS_MAX_HEALTH: StringName = &"bonus_max_health" # 永久保留的最大生命加成，属于差额
const STAT_BONUS_ARMOR: StringName = &"bonus_armor"
const STAT_BONUS_ZEAL: StringName = &"bonus_zeal"
const STAT_BASE_ARMOR: StringName = &"base_armor"
const RareRuneStyle = preload("res://scripts/ui/rare_rune_style.gd")
const RuneRevealCoverStyleScript = preload("res://scripts/ui/rune_reveal_cover_style.gd")
const RUNE_SCRAPE_SIZE: int = RuneRevealCoverStyleScript.MASK_SIZE
const RUNE_SCRAPE_PIXEL_COUNT: int = RUNE_SCRAPE_SIZE * RUNE_SCRAPE_SIZE
const RUNE_SCRAPE_BYTE_COUNT: int = (RUNE_SCRAPE_PIXEL_COUNT + 7) / 8
const EmblemLibraryDataScript = preload("res://scripts/data/emblem_library_data.gd")
const CardSlotLayoutScript = preload("res://scripts/data/card_slot_layout.gd")
const ResourceHexLayoutScript = preload("res://scripts/data/resource_hex_layout.gd")
const Appearance = preload("res://scripts/data/card_appearance.gd")

var acquired_at: int = 0 # 局内获得时的Unix秒；旧档未知时保留0
var acquisition_source: Dictionary = {} # 获得途径及可核实的卡包、事件、来源卡身份
var recruited_by: String = "" # 获得时的英雄稳定标识；旧档不猜测
var lifetime_stats: Dictionary = {} # 从获得后累计的正式提交战绩；未接入项留空，不伪造历史

var _battlefield_card: CardData


func get_battlefield_card() -> CardData:
	# 收藏在同名引用冲突时分配独立只读引用；实例状态仍只在OwnedCard中。
	return _battlefield_card if _battlefield_card != null else card_data


func assign_distinct_battlefield_card() -> void:
	_battlefield_card = card_data.duplicate() as CardData


@export var instance_id: StringName = &"" # 本局内稳定且唯一的卡牌实例身份
@export var card_data: CardData # 共享卡牌定义；不得把永久变化直接写回此资源
@export var is_new: bool = true # 新获得卡牌右上角绿点，首次悬停后消除
@export var surface_finish: Appearance.Surface = Appearance.Surface.PLAIN # 本实例获得时确定的卡面工艺
@export var art_finish: Appearance.Art = Appearance.Art.PLAIN # 本实例获得时确定的普通／全息／超框卡图
@export var companion_source_id: StringName = &"" # 专属衍生法术所属主卡实例；空值表示独立拥有
@export var acquisition_order: int = -1 # 同稀有度收藏排序使用的获得先后
@export var resolved_action_type: int = -1 # 多行动方式卡获得时确定的结果；-1表示沿用定义
@export var resolved_runes: Array[int] = [] # 获得时固定的符文元素，按实例存档，不改共享定义
@export var equipment_durability: int = 0 # 本局装备剩余可用战斗数，0也用于无耐久装备
@export var spell_durability: int = -1 # 法术剩余耐久；-1表示尚未初始化
@export var permanent_growth: Dictionary = {} # 属性稳定ID→本局永久增加量
@export var crystallization_health_loss: int = 0 # 晶体化护甲归零造成的永久基础生命损失
@export var wound_slots: Array[Dictionary] = [] # 每项对应一个伤势槽；空字典表示空槽
@export var emblem_slots: Array[Dictionary] = [] # 每项对应一个纹章槽；空字典表示空槽
@export var slot_layout: Array[int] = [] # 获得时抽定并随实例保存的8个边缘槽位类别
@export var rune_revealed: Array[bool] = [] # 与定义中的符文槽一一对应，内容本身仍由卡牌实例持有
@export var rune_scrape_masks: Array[String] = [] # 每槽92×92检视精度的擦除位图，以位打包并Base64编码保存
@export var rare_runes: Array[Dictionary] = [] # 按槽记录稀有图案与等级，空项使用普通元素图标
@export var rune_stickers: Array[Dictionary] = [] # 后贴符文独立保存，刮下不会修改底层符文或揭晓状态
@export var progress_by_source: Dictionary = {} # 种子等成长对象的实例进度；来源ID→数值
@export var wound_battle_counters: Dictionary = {} # 持久伤势实例跨战计数，如骨折每场参战次数
@export var resource_shape: Array[Vector2i] = [] # 资源卡实例获得时抽定的六边格形状；非资源卡为空
var run_equipment_growth: Dictionary = {} # 由本局收藏绑定；迷宫事件保存奖励来源，卡实例无需重复存盘


func initialize(
	definition: CardData,
	stable_instance_id: StringName,
	order: int,
	instance_rng: RandomNumberGenerator = null
) -> void:
	acquired_at = int(Time.get_unix_time_from_system())
	acquisition_source = {}
	recruited_by = ""
	lifetime_stats = {}
	card_data = definition
	_battlefield_card = null
	is_new = true
	surface_finish = Appearance.Surface.PLAIN
	art_finish = Appearance.Art.PLAIN
	instance_id = stable_instance_id
	companion_source_id = &""
	acquisition_order = order
	resolved_action_type = -1
	resolved_runes.clear()
	rare_runes.clear()
	spell_durability = -1
	equipment_durability = definition.equipment_durability if definition != null else 0
	if definition != null and definition.card_type == CardData.CardType.SPELL:
		# 品级枚举 I～V 正好是 0～4，因此 +1 就是新法术的 1～5 点耐久。
		spell_durability = int(definition.rarity) + 1
	permanent_growth.clear()
	crystallization_health_loss = 0
	progress_by_source.clear()
	wound_battle_counters.clear()
	resource_shape.clear()
	if definition != null and definition.card_type == CardData.CardType.RESOURCE:
		var shape_rng := instance_rng if instance_rng != null else RandomNumberGenerator.new()
		if instance_rng == null:
			shape_rng.randomize()
		resource_shape = ResourceHexLayoutScript.create_random_shape(int(definition.rarity) + 1, shape_rng)
	# 商店可传入已存档的随机流，使实例形状/槽位也能在购买和失败回滚后复现。
	var layout_rng := instance_rng if instance_rng != null else RandomNumberGenerator.new()
	if instance_rng == null:
		layout_rng.randomize()
	if definition != null:
		if definition.content_effect == &"secret_mission":
			progress_by_source[MISSION_GOAL] = layout_rng.randi_range(0, MISSION_TARGETS.size() - 1)
			progress_by_source[MISSION_REWARD] = layout_rng.randi_range(0, MISSION_REWARD_TEXT.size() - 1)
		if definition.acquisition_action_types.size() > 1 and not definition.has_keyword(&"balance"):
			resolved_action_type = definition.acquisition_action_types[layout_rng.randi_range(0, definition.acquisition_action_types.size() - 1)]
		else:
			resolved_action_type = definition.action_type
		if instance_rng != null:
			for _rune_index: int in definition.runes.size():
				resolved_runes.append(layout_rng.randi_range(0, CardData.ElementType.size() - 1))
		else:
			# 旧式开发实例与测试夹具没有获得随机流，沿用卡牌定义中的固定符文。
			resolved_runes.assign(definition.runes)
	slot_layout = CardSlotLayoutScript.create_random_layout(definition, layout_rng)
	var resolved_counts := CardSlotLayoutScript.resolve_counts(definition)
	wound_slots = _empty_slot_array(resolved_counts.x)
	emblem_slots = _empty_slot_array(resolved_counts.y)
	rune_revealed.clear()
	rune_scrape_masks.clear()
	rune_stickers = _empty_slot_array(definition.runes.size() if definition != null else 0)
	if definition != null:
		for _rune_index: int in definition.runes.size():
			rune_revealed.append(false)
			rune_scrape_masks.append("")


func roll_pack_appearance(source_rng: RandomNumberGenerator) -> void:
	var appearance_rng := RandomNumberGenerator.new()
	if source_rng != null:
		# 派生独立外观随机流，不推进卡池、符文、槽位或战斗随机流；事务回滚后可重现。
		appearance_rng.seed = ("pack_appearance:%s:%s:%d" % [instance_id, card_data.id, source_rng.state]).hash()
	else:
		appearance_rng.randomize()
	var surface_weights := Appearance.get_surface_weights(card_data.rarity)
	surface_finish = Appearance.pick_ticket(surface_weights, appearance_rng.randi_range(1, 100)) as Appearance.Surface
	art_finish = Appearance.pick_ticket(Appearance.ART_WEIGHTS, appearance_rng.randi_range(1, 100)) as Appearance.Art


func get_art_finish_key() -> StringName:
	return &"overframe" if art_finish == Appearance.Art.OVERFRAME else &"plain"


func has_special_appearance() -> bool:
	return surface_finish != Appearance.Surface.PLAIN or art_finish != Appearance.Art.PLAIN


func set_acquired_action_type(value: int) -> void:
	if card_data == null:
		resolved_action_type = value
		return
	# 固定行动跟随当前定义；多行动卡只保留仍合法的获得结果，不重投随机数。
	var allowed: Array = card_data.acquisition_action_types if not card_data.acquisition_action_types.is_empty() else [card_data.action_type]
	resolved_action_type = value if allowed.has(value) else int(card_data.action_type)


func get_effect_text_for_row(row: StringName) -> String:
	if card_data != null and card_data.content_effect == &"secret_mission" and progress_by_source.has(MISSION_GOAL):
		var reward := int(progress_by_source.get(MISSION_REWARD, -1))
		var goal := int(progress_by_source[MISSION_GOAL])
		if reward >= 0 and reward < MISSION_REWARD_TEXT.size() and goal >= 0 and goal < MISSION_GOAL_TEXT.size():
			if progress_by_source.has(MISSION_DONE):
				return "已完成：%s。" % MISSION_REWARD_TEXT[reward]
			return "任务：%s（%d/%d）。\n奖励：%s。" % [MISSION_GOAL_TEXT[goal], int(progress_by_source.get(MISSION_PROGRESS, 0)), MISSION_TARGETS[goal], MISSION_REWARD_TEXT[reward]]

	if card_data == null:
		return ""
	var text := card_data.get_effect_text_for_row(row)
	if card_data.id == &"rune_engraver":
		var wins := int(progress_by_source.get(RUNE_ENGRAVER_PROGRESS, 0))
		text = text.replace("还剩2次", "还剩%d次" % (RUNE_ENGRAVER_WINS_REQUIRED - wins))
	if card_data.id == &"seraphina_starsinger":
		var count := clampi(int(progress_by_source.get(SERAPHINA_PROGRESS, 0)), 0, SERAPHINA_REQUIRED)
		text = text.replace("累计20次友方突击", "累计友方突击 %d/%d" % [count, SERAPHINA_REQUIRED])
	if card_data.id == &"nyx_contract_demon":
		text = text.replace("选择16次", "已选择%d/%d次" % [int(progress_by_source.get(NYX_ROADS_PROGRESS, 0)), NYX_ROADS_REQUIRED])
	if card_data.equipment_durability > 0:
		text = text.replace("整局剩余10次", "整局剩余%d次" % equipment_durability)
	return text


func is_valid() -> bool:
	return not instance_id.is_empty() and card_data != null


func tracks_mission(goal: int) -> bool:
	return card_data != null and card_data.content_effect == &"secret_mission" and int(progress_by_source.get(MISSION_GOAL, -1)) == goal and not progress_by_source.has(MISSION_DONE)


func mission_complete() -> bool:
	var goal := int(progress_by_source.get(MISSION_GOAL, -1))
	return goal >= 0 and goal < MISSION_TARGETS.size() and tracks_mission(goal) and int(progress_by_source.get(MISSION_PROGRESS, 0)) >= MISSION_TARGETS[goal]


func has_full_mission_slots() -> bool:
	for slot: Dictionary in emblem_slots:
		if slot.is_empty(): return false
	for index: int in rune_revealed.size():
		if not rune_revealed[index] and rune_stickers[index].is_empty(): return false
	return not rune_revealed.is_empty() and not emblem_slots.is_empty()


func is_temporary_equipment() -> bool:
	return card_data != null and card_data.card_type == CardData.CardType.EQUIPMENT and progress_by_source.get(TEMPORARY_EQUIPMENT, 0) == 1


func apply_permanent_growth(stat: StringName, amount: float) -> bool:
	if stat not in [STAT_BASE_VALUE, STAT_MAX_HEALTH, STAT_BASE_ARMOR, STAT_BONUS_VALUE, STAT_BONUS_MAX_HEALTH, STAT_BONUS_ARMOR, STAT_BONUS_ZEAL] or is_zero_approx(amount) or not is_finite(amount):
		return false
	permanent_growth[stat] = float(permanent_growth.get(stat, 0.0)) + amount
	return true


func apply_crystallization_health_loss(amount: int = 1) -> bool:
	if amount <= 0 or card_data == null:
		return false
	crystallization_health_loss += amount
	return true


func get_permanent_growth(stat: StringName) -> float:
	return float(permanent_growth.get(stat, 0.0))


func get_equipment_growth(stat: StringName) -> float:
	return get_permanent_growth(stat) + float(run_equipment_growth.get(stat, 0))


func get_effective_base_value() -> int:
	return get_effective_base_value_for_status_slots(
		_all_emblem_slot_indices(),
		_all_wound_slot_indices()
	)


func get_effective_base_value_for_emblem_slots(active_slot_indices: Array[int]) -> int:
	return get_effective_base_value_for_status_slots(active_slot_indices, _all_wound_slot_indices())


func get_effective_base_value_for_status_slots(
	active_emblem_slot_indices: Array[int],
	active_wound_slot_indices: Array[int]
) -> int:
	if card_data == null:
		return 0
	return clampi(
		roundi(
			get_base_stat_with_permanent_growth(STAT_BASE_VALUE)
			+ get_permanent_growth(STAT_BONUS_VALUE)
			+ get_emblem_static_modifier(&"base_value", active_emblem_slot_indices)
			+ get_wound_static_modifier(&"base_value", active_wound_slot_indices)
		),
		0,
		CardData.MAXIMUM_BASE_VALUE
	)


func get_effective_max_health() -> int:
	return get_effective_max_health_for_status_slots(
		_all_emblem_slot_indices(),
		_all_wound_slot_indices()
	)


func get_effective_max_health_for_emblem_slots(active_slot_indices: Array[int]) -> int:
	return get_effective_max_health_for_status_slots(active_slot_indices, _all_wound_slot_indices())


func get_effective_max_health_for_status_slots(
	active_emblem_slot_indices: Array[int],
	active_wound_slot_indices: Array[int]
) -> int:
	if card_data == null:
		return 0
	return clampi(
		roundi(
			get_base_stat_with_permanent_growth(STAT_MAX_HEALTH)
			+ get_permanent_growth(STAT_BONUS_MAX_HEALTH)
			+ get_emblem_static_modifier(&"max_health", active_emblem_slot_indices)
			+ get_wound_static_modifier(&"max_health", active_wound_slot_indices)
		),
		0,
		CardData.MAXIMUM_HEALTH
	)


func get_effective_base_armor() -> int:
	return get_effective_base_armor_for_status_slots(
		_all_emblem_slot_indices(),
		_all_wound_slot_indices()
	)


func get_effective_base_armor_for_emblem_slots(active_slot_indices: Array[int]) -> int:
	return get_effective_base_armor_for_status_slots(active_slot_indices, _all_wound_slot_indices())


func get_effective_base_armor_for_status_slots(
	active_emblem_slot_indices: Array[int],
	active_wound_slot_indices: Array[int]
) -> int:
	if card_data == null:
		return 0
	return clampi(
		roundi(
			get_base_stat_with_permanent_growth(STAT_BASE_ARMOR)
			+ get_permanent_growth(STAT_BONUS_ARMOR)
			+ get_emblem_static_modifier(&"base_armor", active_emblem_slot_indices)
			+ get_wound_static_modifier(&"base_armor", active_wound_slot_indices)
		),
		0,
		CardData.MAXIMUM_ARMOR
	)


func get_emblem_static_modifier(stat: StringName, active_slot_indices: Array[int], base_only: bool = false, positive_only: bool = false) -> int:
	var total := 0
	for slot_index: int in active_slot_indices:
		if slot_index < 0 or slot_index >= emblem_slots.size():
			continue
		var state := emblem_slots[slot_index]
		if state.is_empty():
			continue
		var emblem_id := StringName(state.get("emblem_id", ""))
		if not base_only or emblem_id in EmblemLibraryDataScript.BASE_STAT_EMBLEMS:
			var amount := EmblemLibraryDataScript.get_static_modifier(emblem_id, stat)
			total += maxi(amount, 0) if positive_only else amount
	return total


func get_wound_static_modifier(stat: StringName, active_slot_indices: Array[int]) -> int:
	var total := 0
	for slot_index: int in active_slot_indices:
		if slot_index < 0 or slot_index >= wound_slots.size():
			continue
		var state := wound_slots[slot_index]
		if state.is_empty():
			continue
		total += EmblemLibraryDataScript.get_wound_static_modifier(
			StringName(String(state.get("wound_id", ""))),
			stat
		)
	return total


func get_base_stat_with_permanent_growth(stat: StringName) -> float:
	if card_data == null:
		return 0.0
	var definition_value := 0.0
	match stat:
		STAT_BASE_VALUE:
			definition_value = float(card_data.base_value)
		STAT_MAX_HEALTH:
			definition_value = float(card_data.max_health - crystallization_health_loss)
		STAT_BASE_ARMOR:
			definition_value = float(card_data.armor)
		_:
			return 0.0
	var value := definition_value + get_permanent_growth(stat)
	for i: int in rare_runes.size():
		if active_rare_name(i) == "邪异":
			for step: int in int(rare_runes[i].get("halves", 1)):
				value = ceilf(value / 2.0)
				if value <= 1: break
	return value


func get_emblem_zeal_for_slots(active_slot_indices: Array[int]) -> int:
	return get_emblem_static_modifier(&"zeal", active_slot_indices)


func get_emblem_zeal() -> int:
	return get_emblem_zeal_for_slots(_all_emblem_slot_indices())


func get_status_zeal() -> int:
	return get_emblem_zeal() + get_wound_static_modifier(&"zeal", _all_wound_slot_indices())


func _all_emblem_slot_indices() -> Array[int]:
	var result: Array[int] = []
	for slot_index: int in emblem_slots.size():
		result.append(slot_index)
	return result


func _all_wound_slot_indices() -> Array[int]:
	var result: Array[int] = []
	for slot_index: int in wound_slots.size():
		result.append(slot_index)
	return result


func set_wound_slot(slot_index: int, slot_state: Dictionary) -> bool:
	if slot_index < 0 or slot_index >= wound_slots.size():
		return false
	if wound_slots[slot_index].get("locked", false) and not slot_state.get("locked", false):
		return false
	wound_slots[slot_index] = slot_state.duplicate(true)
	return true


func has_forbidden_layout() -> bool:
	return int(progress_by_source.get(&"forbidden_layout", 0)) == 1


func apply_forbidden_wounds(states: Array, convert_layout: bool) -> bool:
	var counts := CardSlotLayoutScript.resolve_counts(card_data, convert_layout or has_forbidden_layout())
	if states.size() != counts.x: return false
	if convert_layout:
		for index: int in emblem_slots.size():
			set_emblem_slot(index, {})
		emblem_slots.clear()
		for index: int in slot_layout.size():
			if slot_layout[index] == CardSlotLayoutScript.Kind.EMBLEM: slot_layout[index] = CardSlotLayoutScript.Kind.WOUND
		progress_by_source[&"forbidden_layout"] = 1
	wound_slots.assign(states.duplicate(true))
	return true


func set_emblem_slot(slot_index: int, slot_state: Dictionary) -> bool:
	if slot_index < 0 or slot_index >= emblem_slots.size():
		return false
	var previous_source_id := StringName(String(emblem_slots[slot_index].get("instance_id", "")))
	var next_source_id := StringName(String(slot_state.get("instance_id", "")))
	emblem_slots[slot_index] = slot_state.duplicate(true)
	if not previous_source_id.is_empty() and previous_source_id != next_source_id:
		progress_by_source.erase(previous_source_id)
	return true


func add_emblem_progress(emblem_instance_id: StringName, amount: int) -> int:
	if emblem_instance_id.is_empty() or amount <= 0:
		return -1
	for slot_state: Dictionary in emblem_slots:
		if slot_state.get("instance_id", &"") != emblem_instance_id:
			continue
		if bool(slot_state.get("temporary", false)):
			# 临时种子的进度随临时纹章消失，不进入永久实例状态。
			return 0
		var next_progress := int(progress_by_source.get(emblem_instance_id, 0)) + amount
		progress_by_source[emblem_instance_id] = next_progress
		return next_progress
	return -1


func capture_state() -> Dictionary:
	# 快照保留资源引用只用于当前运行中的精确恢复；以后写入磁盘时再由存档层
	# 把 card_data 转换成稳定 card_id / resource_path，而不是在这里猜存档格式。
	return {
		"acquired_at": acquired_at,
		"acquisition_source": acquisition_source.duplicate(true),
		"recruited_by": recruited_by,
		"lifetime_stats": lifetime_stats.duplicate(true),
		"instance_id": instance_id,
		"card_data": card_data,
		"companion_source_id": companion_source_id,
		"acquisition_order": acquisition_order,
		"is_new": is_new,
		"surface_finish": int(surface_finish),
		"art_finish": int(art_finish),
		"resolved_action_type": resolved_action_type,
		"resolved_runes": resolved_runes.duplicate(),
		"rare_runes": rare_runes.duplicate(true),
		"equipment_durability": equipment_durability,
		"spell_durability": spell_durability,
		"permanent_growth": permanent_growth.duplicate(true),
		"crystallization_health_loss": crystallization_health_loss,
		"wound_slots": wound_slots.duplicate(true),
		"emblem_slots": emblem_slots.duplicate(true),
		"slot_layout": slot_layout.duplicate(),
		"rune_revealed": rune_revealed.duplicate(),
		"rune_scrape_masks": rune_scrape_masks.duplicate(),
		"rune_stickers": rune_stickers.duplicate(true),
		"progress_by_source": progress_by_source.duplicate(true),
		"wound_battle_counters": wound_battle_counters.duplicate(true),
		"resource_shape": _encode_resource_shape(),
		"owned_card_ref": self,
	}


func restore_state(snapshot: Dictionary) -> bool:
	if not Appearance.is_valid(snapshot.get("surface_finish", 0), snapshot.get("art_finish", 0)): return false
	var snapshot_instance_id := snapshot.get("instance_id", &"") as StringName
	var snapshot_card_data := snapshot.get("card_data") as CardData
	var resolved_runes_value: Variant = snapshot.get("resolved_runes", snapshot_card_data.runes if snapshot_card_data != null else [])
	var rune_scrape_masks_value: Variant = snapshot.get("rune_scrape_masks", _empty_rune_scrape_masks(snapshot_card_data.runes.size() if snapshot_card_data != null else 0))
	var resolved_action_type := int(snapshot.get("resolved_action_type", -1))
	var prevalidated_shape: Array[Vector2i] = []
	var prevalidated_runes: Array[int] = []
	if snapshot_card_data == null or not resolved_runes_value is Array or resolved_runes_value.size() != snapshot_card_data.runes.size():
		return false
	if not valid_rare_runes(snapshot.get("rare_runes", []), snapshot_card_data.runes.size()):
		return false
	if resolved_action_type < -1 or resolved_action_type >= CardData.ActionType.size():
		return false
	if not rune_scrape_masks_value is Array or rune_scrape_masks_value.size() != snapshot_card_data.runes.size():
		return false
	var prevalidated_rune_scrape_masks: Array[String] = []
	for mask_value: Variant in rune_scrape_masks_value:
		if not mask_value is String or not is_rune_scrape_mask_valid(mask_value as String):
			return false
		prevalidated_rune_scrape_masks.append(mask_value as String)
	for rune_value: Variant in resolved_runes_value:
		if not (rune_value is int or rune_value is float) or not is_finite(float(rune_value)) or float(rune_value) != floor(float(rune_value)) or int(rune_value) < 0 or int(rune_value) >= CardData.ElementType.size():
			return false
		prevalidated_runes.append(int(rune_value))
	if snapshot_card_data != null and snapshot_card_data.card_type == CardData.CardType.RESOURCE:
		var shape_value: Variant = snapshot.get("resource_shape", null)
		if not shape_value is Array:
			return false
		for pair in shape_value:
			if not pair is Array or pair.size() != 2:
				return false
			prevalidated_shape.append(Vector2i(int(pair[0]), int(pair[1])))
		if prevalidated_shape.size() != int(snapshot_card_data.rarity) + 1 or not ResourceHexLayoutScript.is_connected_shape(prevalidated_shape):
			return false
	if snapshot_instance_id.is_empty() or snapshot_card_data == null:
		return false
	if not instance_id.is_empty() and instance_id != snapshot_instance_id:
		return false
	acquired_at = int(snapshot.get("acquired_at", 0))
	acquisition_source = (snapshot.get("acquisition_source", {}) as Dictionary).duplicate(true)
	recruited_by = String(snapshot.get("recruited_by", ""))
	lifetime_stats = (snapshot.get("lifetime_stats", {}) as Dictionary).duplicate(true)
	instance_id = snapshot_instance_id
	card_data = snapshot_card_data
	is_new = bool(snapshot.get("is_new", false))
	surface_finish = int(snapshot.get("surface_finish", 0)) as Appearance.Surface
	art_finish = int(snapshot.get("art_finish", 0)) as Appearance.Art
	companion_source_id = StringName(snapshot.get("companion_source_id", ""))
	acquisition_order = int(snapshot.get("acquisition_order", -1))
	set_acquired_action_type(resolved_action_type)
	resolved_runes.assign(prevalidated_runes)
	rare_runes.assign((snapshot.get("rare_runes", []) as Array).duplicate(true))
	for entry in rare_runes:
		if not entry.is_empty():
			entry.level = int(entry.level)
			if entry.has("mission"): entry.mission = int(entry.mission)
			if entry.has("halves"): entry.halves = int(entry.halves)
	equipment_durability = int(snapshot.get("equipment_durability", card_data.equipment_durability))
	spell_durability = int(snapshot.get("spell_durability", -1))
	permanent_growth = (snapshot.get("permanent_growth", {}) as Dictionary).duplicate(true)
	crystallization_health_loss = maxi(int(snapshot.get("crystallization_health_loss", 0)), 0)
	wound_slots.assign((snapshot.get("wound_slots", []) as Array).duplicate(true))
	emblem_slots.assign((snapshot.get("emblem_slots", []) as Array).duplicate(true))
	var restored_layout: Array = snapshot.get("slot_layout", []) as Array
	var forbidden_layout := int((snapshot.get("progress_by_source", {}) as Dictionary).get(&"forbidden_layout", 0)) == 1
	slot_layout.assign(
		(restored_layout if CardSlotLayoutScript.is_valid_layout(card_data, restored_layout, forbidden_layout) else CardSlotLayoutScript.get_stable_layout(card_data)).duplicate()
	)
	rune_revealed.assign((snapshot.get("rune_revealed", []) as Array).duplicate())
	rune_scrape_masks.assign(prevalidated_rune_scrape_masks)
	rune_stickers.assign((snapshot.get("rune_stickers", _empty_slot_array(card_data.runes.size())) as Array).duplicate(true))
	progress_by_source = (snapshot.get("progress_by_source", {}) as Dictionary).duplicate(true)
	wound_battle_counters = (snapshot.get("wound_battle_counters", {}) as Dictionary).duplicate(true)
	if card_data.card_type == CardData.CardType.RESOURCE:
		resource_shape = prevalidated_shape
	else:
		resource_shape.clear()
	return true


static func valid_rare_runes(slots: Variant, count: int) -> bool:
	if not slots is Array or slots.size() > count:
		return false
	for entry: Variant in slots:
		if not entry is Dictionary:
			return false
		if entry.is_empty():
			continue
		# JSON 读回的等级是浮点数，先逐值比较，避免截断错误的小数等级。
		if entry.has("mission") or entry.has("halves"):
			var value: Variant = entry.get("mission", entry.get("halves"))
			if not (value is int or value is float) or value != int(value) or value < 0: return false
			if entry.has("mission") and (entry.get("name") != "密令" or value >= RUNE_GOALS.size()): return false
			if entry.has("halves") and entry.get("name") != "邪异": return false
		var level: Variant = entry.get("level")
		if entry.get("name") not in RareRuneStyle.NAMES or (level != 2 and level != 3):
			return false
	return true


const RARE_II := ["宝剑", "法杖", "王冠", "星币", "圣杯", "披风", "十字", "手铳", "锻台", "密令"]
const RARE_III := ["怀表", "巫帽", "骷髅", "邪异", "盾牌", "宝石"]
const MissionPattern = RunePatternResult.PatternType
const RUNE_GOALS := [MissionPattern.THREE_OF_A_KIND, MissionPattern.TWO_PAIR, MissionPattern.SAME_ELEMENT_TWO_PAIR, MissionPattern.FOUR_OF_A_KIND, MissionPattern.FIVE_OF_A_KIND, MissionPattern.STRAIGHT]
const RUNE_GOLD := [10, 10, 10, 20, 50, 40] # 六种密令完成奖励
const RUNE_WEIGHTS := [25, 25, 25, 15, 5, 5] # 六种密令的相对权重


func roll_rare_runes(source: RandomNumberGenerator, enemy := false) -> void:
	if card_data.card_type != CardData.CardType.MINION: return
	# 分流以免改变同一种子后续抽卡、遭遇和外观。
	var rng := RandomNumberGenerator.new()
	if source != null: rng.seed = source.state ^ hash("rare:%s:%d" % [card_data.id, acquisition_order])
	else: rng.randomize()
	rare_runes.clear()
	for i: int in resolved_runes.size():
		var roll := rng.randi_range(1, 100)
		if roll <= (95 if enemy else 94): continue
		var tier := 3 if not enemy and roll == 100 else 2
		var pool := RARE_III if tier == 3 else RARE_II
		var entry := {"name": pool[rng.randi_range(0, pool.size() - 1)], "level": tier}
		if entry.name == "密令":
			entry.mission = rng.rand_weighted(PackedFloat32Array(RUNE_WEIGHTS))
		while rare_runes.size() < i: rare_runes.append({})
		rare_runes.append(entry)


func active_rare_name(index: int) -> String:
	if index < 0 or index >= rare_runes.size() or index >= rune_revealed.size() or not rune_revealed[index] or not rune_stickers[index].is_empty(): return ""
	return rare_runes[index].get("name", "")


func reveal_rune(index: int, covered: Array = []) -> int:
	if rune_revealed[index]: return 0
	rune_revealed[index] = true
	rune_scrape_masks[index] = ""
	if not rune_stickers[index].is_empty(): return 0
	var symbol := active_rare_name(index)
	if symbol == "邪异":
		rare_runes[index].halves = int(rare_runes[index].get("halves", 0)) + 1
	if index in covered: return 0
	var gold := SquadData.from_owned_card(self).get_effective_action_base_value() if symbol == "宝石" else 0
	for i: int in resolved_runes.size():
		if i in covered or not rune_revealed[i] or not rune_stickers[i].is_empty() or resolved_runes[i] != resolved_runes[index]: continue
		if symbol == "星币": gold += 3
		if i != index and active_rare_name(i) == "星币": gold += 3
	return gold


func revealed_rune_level(index: int) -> int:
	# 出售和局后计分只看已揭晓的底层等级，贴纸和临时改色不改变价值。
	if not rune_revealed[index]: return 0
	return int(rare_runes[index].get("level", 1)) if index < rare_runes.size() else 1


func get_effective_rune(index: int) -> CardData.ElementType:
	if index < rune_stickers.size() and not rune_stickers[index].is_empty():
		return int(rune_stickers[index].get("element", resolved_runes[index])) as CardData.ElementType
	return resolved_runes[index] as CardData.ElementType if index < resolved_runes.size() else card_data.runes[index]


func record_rune_scrape_pixels(index: int, pixels: Array[Vector2i], new_pixels: Array[Vector2i] = []) -> int:
	new_pixels.clear()
	if card_data == null or index < 0 or index >= card_data.runes.size() or index >= rune_scrape_masks.size():
		return 0
	var mask_bytes := _decode_rune_scrape_mask(rune_scrape_masks[index])
	for pixel: Vector2i in pixels:
		if not RuneRevealCoverStyleScript.is_mask_pixel(pixel):
			continue
		var pixel_index := pixel.y * RUNE_SCRAPE_SIZE + pixel.x
		var byte_index := pixel_index >> 3
		var bit_mask := 1 << (pixel_index % 8)
		if int(mask_bytes[byte_index]) & bit_mask != 0:
			continue
		mask_bytes[byte_index] = int(mask_bytes[byte_index]) | bit_mask
		new_pixels.append(pixel)
	if not new_pixels.is_empty():
		rune_scrape_masks[index] = Marshalls.raw_to_base64(mask_bytes)
	return new_pixels.size()


func get_rune_scrape_mask_bytes(index: int) -> PackedByteArray:
	# 未动刀的槽直接使用共享空遮罩，首次写入才分配完整位图。
	if index < 0 or index >= rune_scrape_masks.size() or rune_scrape_masks[index].is_empty():
		return PackedByteArray()
	return _decode_rune_scrape_mask(rune_scrape_masks[index])


func has_rune_scraped_pixel(index: int, pixel: Vector2i) -> bool:
	if index < 0 or index >= rune_scrape_masks.size() or not RuneRevealCoverStyleScript.is_mask_pixel(pixel):
		return false
	return _mask_byte_has_pixel(get_rune_scrape_mask_bytes(index), pixel)


func get_rune_scraped_pixel_count(index: int) -> int:
	var bytes := get_rune_scrape_mask_bytes(index)
	if bytes.size() != RUNE_SCRAPE_BYTE_COUNT:
		return 0
	# 写入和读档时已排除透明区，直接统计置位数。
	var count := 0
	for byte: int in bytes:
		var bits := byte
		while bits != 0:
			bits &= bits - 1
			count += 1
	return count


static func is_rune_cover_pixel(point: Vector2i) -> bool:
	return RuneRevealCoverStyleScript.is_cover_pixel(point)


static func is_rune_scrape_mask_valid(encoded_mask: String) -> bool:
	if encoded_mask.is_empty():
		return true
	var bytes := _decode_rune_scrape_mask(encoded_mask)
	if bytes.size() != RUNE_SCRAPE_BYTE_COUNT:
		return false
	for y: int in RUNE_SCRAPE_SIZE:
		for x: int in RUNE_SCRAPE_SIZE:
			var point := Vector2i(x, y)
			if _mask_byte_has_pixel(bytes, point) and not RuneRevealCoverStyleScript.is_mask_pixel(point):
				return false
	return true


static func _empty_rune_scrape_masks(count: int) -> Array[String]:
	var result: Array[String] = []
	for _index: int in count:
		result.append("")
	return result


static func _decode_rune_scrape_mask(encoded_mask: String) -> PackedByteArray:
	if encoded_mask.is_empty():
		var empty := PackedByteArray()
		empty.resize(RUNE_SCRAPE_BYTE_COUNT)
		empty.fill(0)
		return empty
	var bytes := Marshalls.base64_to_raw(encoded_mask)
	const OLD_SIZE := RuneRevealCoverStyleScript.SIZE
	const SCALE := RuneRevealCoverStyleScript.MASK_SCALE
	if bytes.size() != (OLD_SIZE * OLD_SIZE + 7) / 8:
		return bytes
	# 旧档以原画像素保存。按原位置展开整格，下次实际刮擦时写入新精度。
	var expanded := PackedByteArray()
	expanded.resize(RUNE_SCRAPE_BYTE_COUNT)
	for index: int in OLD_SIZE * OLD_SIZE:
		if (bytes[index >> 3] & (1 << (index % 8))) == 0: continue
		var start := ((index / OLD_SIZE) * RUNE_SCRAPE_SIZE + index % OLD_SIZE) * SCALE
		for y: int in SCALE:
			var offset := start + y * RUNE_SCRAPE_SIZE
			# 每行 92 位，原格起点落在字节的低四位或高四位。
			expanded[offset >> 3] |= ((1 << SCALE) - 1) << (offset % 8)
	return expanded


static func _mask_byte_has_pixel(bytes: PackedByteArray, point: Vector2i) -> bool:
	var pixel_index := point.y * RUNE_SCRAPE_SIZE + point.x
	var byte_index := pixel_index >> 3
	return byte_index < bytes.size() and (int(bytes[byte_index]) & (1 << (pixel_index % 8))) != 0


func set_rune_sticker(index: int, state: Dictionary) -> bool:
	if card_data == null or index < 0 or index >= card_data.runes.size():
		return false
	while rune_stickers.size() < card_data.runes.size():
		rune_stickers.append({})
	rune_stickers[index] = state.duplicate(true)
	return true


static func _empty_slot_array(slot_count: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for _slot_index: int in maxi(slot_count, 0):
		result.append({})
	return result


func _encode_resource_shape() -> Array:
	var result: Array = []
	for cell in resource_shape:
		result.append([cell.x, cell.y])
	return result
