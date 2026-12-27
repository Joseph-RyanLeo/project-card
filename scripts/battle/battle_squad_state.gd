class_name BattleSquadState
extends RefCounted

## 单个小队的一场战斗临时状态。
## current_health/current_armor 保存精确值；displayed_* 只保存卡面整数。

const BattleRules = preload("res://scripts/battle/battle_rules.gd")
const EmblemLibraryData = preload("res://scripts/data/emblem_library_data.gd")

signal integer_settlement_committed(event: Dictionary)
signal health_lost_accumulated(event: Dictionary)
signal armor_depleted(state: BattleSquadState)
signal armor_broken_by_attack(state: BattleSquadState)
signal card_destruction_requested(state: BattleSquadState)
signal injury_mask_changed(state: BattleSquadState, injury_id: StringName, masked: bool)

enum Side { PLAYER, ENEMY }

const INITIAL_CONTENT_SLEEP_SOURCE: StringName = &"initial_content_sleep"
const INITIAL_CONTENT_SLEEP_SECONDS: float = 30.0 # 信徒和残骸入场后暂停普通行动的时长
const DRAGON_SLEEP_SECONDS: float = 60.0 # 躯干和新龙尾暂停普通行动的时长
const DARK_RUNE_EFFECT := &"visible_dark_rune" # 暗符文强化与其他来源的强化分别同步

const CHANNEL_HEALTH_DAMAGE: StringName = &"health_damage"
const CHANNEL_ARMOR_DAMAGE: StringName = &"armor_damage"
const CHANNEL_HEALING: StringName = &"healing"
const CHANNEL_ARMOR_GAIN: StringName = &"armor_gain"

var squad_data: SquadData
var runtime_id: int = 0 # 本场战斗内的稳定实例编号，不作为跨战斗收藏身份
var side: int = Side.PLAYER
var row_key: StringName = &""
var direct_damage_guard: Callable # 英雄对无事件的效果直伤提供致命伤害免死检查
var lethal_equipment_guard: Callable # 在生命与护甲扣减前处理装备免死
var formation_index: int = 0
var initial_row_key: StringName = &"" # 战前所在排；换排不改变，用于战后统计定位
var initial_formation_index: int = -1 # 战前排位保持不变；战中生成单位为-1，用于结算分类和映射
var current_health: float = 0.0:
	set(value):
		current_health = value
		if not _precise_write:
			# 生命上限降低不再截断当前生命，所以卡面必须能显示
			# 暂时高于新上限的真实生命，只受全局生命数值上限限制。
			displayed_health = clampi(roundi(value), 0, CardData.MAXIMUM_HEALTH)
var current_armor: float = 0.0:
	set(value):
		var previous := current_armor
		current_armor = value
		if _supernova_armor > 0.0 and previous > value:
			_supernova_armor = maxf(_supernova_armor - (previous - value), 0.0)
		if not _precise_write:
			displayed_armor = clampi(roundi(value), 0, CardData.MAXIMUM_ARMOR)
		if previous > 0.0 and value <= 0.0:
			armor_depleted.emit(self)
var displayed_health: int = 0
var displayed_armor: int = 0
var supernova_active := false
var _supernova_armor := 0.0
var _supernova_maximum_bonus := 0.0
var _supernova_health_before := 0.0
var cooldown_progress: float = 0.0 # 0表示刚重置，1表示普通行动已经就绪
var remaining_cooldown: float = 0.0:
	set(value):
		remaining_cooldown = maxf(value, 0.0)
		if not _syncing_cooldown:
			var interval := get_action_interval()
			cooldown_progress = clampf(1.0 - remaining_cooldown / interval, 0.0, 1.0) if interval > 0.0 else 1.0
signal damage_taken(amount: float, source_state: BattleSquadState, event: BattleEffectEvent)
signal damage_applied(armor: float, health: float, event: BattleEffectEvent, target: BattleSquadState)
signal lifetime_stat_resolved(channel: StringName, amount: float, source_state: BattleSquadState, event: BattleEffectEvent, target: BattleSquadState)
signal armor_gained(amount: float)
signal protection_changed(before: int, after: int)

var is_repairing: bool = false # 已阵亡造物修复期间保留原占位，不能行动或成为目标
var alive: bool = true
var skip_next_ordinary_action: bool = false # 内伤Ⅲ命中后留到下一次普通行动窗口消费的跳行动标记
var buff_stacks: Dictionary = {} # 本场战斗的临时 Buff 层数，键使用稳定标识
var modifiers := BattleModifierContainer.new()
var fractional_accumulators: Dictionary = {
	CHANNEL_HEALTH_DAMAGE: 0.0,
	CHANNEL_ARMOR_DAMAGE: 0.0,
	CHANNEL_HEALING: 0.0,
	CHANNEL_ARMOR_GAIN: 0.0,
}
var pending_kill_source: BattleSquadState
var pending_kill_event: BattleEffectEvent
var logical_left: float = 0.0
var logical_right: float = 0.0
var logical_center: float = 0.0
var runtime_base_cooldown_override: float = -1.0 # 负数表示使用卡牌基础冷却；战斗实验室可注入最长99秒的测试值
var battle_damage_dealt: float = 0.0
var battle_damage_dealt_by_action: Dictionary = {} # 行动类型→实际伤害；结算卡面据此分开展示多种攻击方式
var battle_damage_taken: float = 0.0
var battle_healing_done: float = 0.0
var battle_armor_granted: float = 0.0
var battle_health_lost: float = 0.0 # 本场累计生命伤害；治疗与重新入场均不回退
var runtime_action_type_override: int = -1 # 负数读取原卡行动方式；非负值只在本场战斗覆盖，不写回CardData
var runtime_base_action_multiplier: float = 1.0 # 只乘卡牌永久基础数值；装备、纹章、伤势等临时加值在乘完后再加入
var base_action_aura: Callable
var pair_upgrade_aura: Callable
var rune_base_multiplier := 1
var gilded_zeal_penalty := 0
var runtime_permanent_action_growth: float = 0.0 # 本场已记账、战后才写回收藏的永久数值，结算前也属于基础层
var runtime_permanent_armor_growth: float = 0.0 # 本场已记账的永久护甲，复活时并入基础护甲恢复
var runtime_base_health_growth: float = 0.0 # 本场已记账的永久基础生命
var runtime_base_action_bonus: float = 0.0 # 跨战事件提供的基础数值，不改收藏原卡
var masked_rune_slots: Dictionary = {} # 本场被遮蔽的符文槽；键由卡牌实例与槽位组成，值保留显示所需定位
var dark_rune_reinforcement_sources: Dictionary = {} # 暗符文槽对应的强化来源，消耗后仍保留记录以防重复发放
var battle_active_injury_ids: Array[StringName] = [] # 由后续伤势系统注入的本场生效伤势身份；D2-4不自行生成伤势
var battle_injury_levels: Dictionary = {} # 伤势身份→等级；遮蔽优先级依据实例槽位等级而非名称猜测
var injury_mask_sources: Dictionary = {} # 伤势身份→遮蔽运行实例集合；多个来源独立到期
var runtime_keyword_sources: Dictionary = {} # 临时关键词→效果实例集合；每个来源独立撤销，不改写共享卡牌资源
var runtime_race_sources: Dictionary = {} # 本场附加种族；保留原种族并按来源叠加
var runtime_rune_overrides: Dictionary = {} # 本场符文元素覆盖；键为卡牌实例与槽位
var delayed_rush := false
var rare_spent: Dictionary = {} # 按原卡槽记录本场已消耗的披风和盾牌
var first_ranged_done := false
var cross_health := 0.0 # 十字转化的本场生命上限
var protection_charges_by_source: Dictionary = {} # 保护N的来源→剩余次数
var emblem_shadow_source_ids: Dictionary = {} # 斗篷纹章实例到临时关键词来源ID；每枚按本场确定的持续时间到期
var sleep_source_until: Dictionary = {} # 休眠来源实例→确定性战斗时钟到期时间
var is_banished: bool = false
var masking_forbidden: bool = false
var priority_reduction_forbidden: bool = false
var masked_emblem_sources: Dictionary = {} # 纹章实例→独立遮蔽来源；不删除原纹章
var moon_shadowed: bool = false
var moon_restore_time: float = INF
var life_generation: int = 0 # 每次重新入场递增，用于区分已经失效的旧退场动画
var battle_participated: bool = false
var battle_ever_defeated: bool = false
var permanently_destroyed: bool = false
var battle_summoned: bool = false
var statistics_source_id: StringName = &"" # 衍生召唤物的战绩归原召唤卡，非持久状态
var forest_soul_guard := false
var runtime_base_target_multiplier: float = 1.0
var death_action_value: float = 0.0
var death_action_snapshot: Dictionary = {}
var death_neighbors: Array[BattleSquadState] = []

var _precise_write: bool = false
var _syncing_cooldown: bool = false


func initialize(
	value: SquadData,
	battle_side: int,
	row: StringName,
	index: int,
	base_cooldown_override: float = -1.0,
	entry_seconds: float = 0.0
) -> void:
	squad_data = value.duplicate_squad() if value != null else null
	side = battle_side
	row_key = row
	formation_index = index
	initial_row_key = row
	initial_formation_index = index
	runtime_base_cooldown_override = base_cooldown_override
	_set_exact_health(value.get_effective_max_health() if value != null else 0)
	_set_exact_armor(value.get_effective_base_armor() if value != null else 0)
	displayed_health = clampi(roundi(current_health), 0, get_max_health())
	displayed_armor = clampi(roundi(current_armor), 0, CardData.MAXIMUM_ARMOR)
	cooldown_progress = 0.0
	modifiers.clear()
	alive = current_health > 0.0
	life_generation = 0
	battle_participated = true
	battle_ever_defeated = false
	buff_stacks.clear()
	clear_precise_runtime()
	moon_shadowed = squad_data != null and squad_data.has_indicator(CelestialIndicator.Kind.MOON)
	moon_restore_time = INF
	_load_owned_card_injuries()
	if has_active_content_effect(&"greedy_acolyte") or has_active_content_effect(&"guard_remains"):
		apply_sleep(INITIAL_CONTENT_SLEEP_SOURCE, entry_seconds + INITIAL_CONTENT_SLEEP_SECONDS)
	elif has_active_content_effect(&"crystal_dragon_body") or has_active_content_effect(&"crystal_dragon_tail"):
		apply_sleep(INITIAL_CONTENT_SLEEP_SOURCE, entry_seconds + DRAGON_SLEEP_SECONDS)
	reset_action_cooldown()
	clear_battle_statistics()


func replace_dragon_body(replacement: SquadData, now: float) -> void:
	# 保留单位身份（已有弹道与统计仍指向它），更新本场卡面与新龙尾的入场属性。
	squad_data = replacement
	_load_owned_card_injuries()
	current_health = replacement.get_effective_max_health()
	current_armor = replacement.get_effective_base_armor()
	for channel: StringName in fractional_accumulators:
		fractional_accumulators[channel] = 0.0
	apply_sleep(INITIAL_CONTENT_SLEEP_SOURCE, now + DRAGON_SLEEP_SECONDS)
	reset_action_cooldown()


func replace_formation_members(replacement: SquadData, departed: Array[CardData]) -> void:
	var action_changed := departed.has(get_action_source())
	var vitals_changed := departed.has(get_vitals_source())
	for previous: CardData in departed:
		for rune_index: int in previous.runes.size():
			var key := _rune_slot_key(previous, rune_index)
			masked_rune_slots.erase(key)
			runtime_rune_overrides.erase(key)
			if dark_rune_reinforcement_sources.has(key):
				modifiers.remove_source_instance(int(dark_rune_reinforcement_sources[key]))
				dark_rune_reinforcement_sources.erase(key)
	squad_data = replacement
	_load_owned_card_injuries()
	if vitals_changed:
		runtime_permanent_armor_growth = 0.0
		runtime_base_health_growth = 0.0
		current_health = get_max_health()
		current_armor = squad_data.get_effective_base_armor() - get_masked_emblem_bonus(&"base_armor")
		for channel: StringName in fractional_accumulators:
			fractional_accumulators[channel] = 0.0
	if action_changed:
		runtime_permanent_action_growth = 0.0
		runtime_base_cooldown_override = -1.0
		reset_action_cooldown()
	else:
		refresh_cooldown_after_modifier_change()


func blocks_primary_target() -> bool:
	var card := get_effect_source()
	return forest_soul_guard or (card != null and card.id == &"crystal_dragon_head")


func clear_precise_runtime() -> void:
	forest_soul_guard = false
	direct_damage_guard = Callable()
	lethal_equipment_guard = Callable()
	base_action_aura = Callable()
	pair_upgrade_aura = Callable()
	rune_base_multiplier = 1
	gilded_zeal_penalty = 0
	is_banished = false
	is_repairing = false
	masking_forbidden = false
	priority_reduction_forbidden = false
	masked_emblem_sources.clear()
	death_neighbors.clear()
	death_action_snapshot.clear()
	for channel: StringName in fractional_accumulators.keys():
		fractional_accumulators[channel] = 0.0
	pending_kill_source = null
	pending_kill_event = null
	runtime_action_type_override = -1
	runtime_base_action_multiplier = 1.0
	runtime_permanent_action_growth = 0.0
	runtime_permanent_armor_growth = 0.0
	runtime_base_health_growth = 0.0
	runtime_base_action_bonus = 0.0
	supernova_active = false
	_supernova_armor = 0.0
	_supernova_maximum_bonus = 0.0
	_supernova_health_before = 0.0
	masked_rune_slots.clear()
	dark_rune_reinforcement_sources.clear()
	battle_active_injury_ids.clear()
	battle_injury_levels.clear()
	injury_mask_sources.clear()
	runtime_keyword_sources.clear()
	runtime_race_sources.clear()
	runtime_rune_overrides.clear()
	rare_spent.clear()
	delayed_rush = false
	first_ranged_done = false
	cross_health = 0.0
	protection_charges_by_source.clear()
	emblem_shadow_source_ids.clear()
	sleep_source_until.clear()


func clear_battle_statistics() -> void:
	battle_damage_dealt = 0.0
	battle_damage_dealt_by_action.clear()
	battle_damage_taken = 0.0
	battle_healing_done = 0.0
	battle_armor_granted = 0.0
	battle_health_lost = 0.0


func revive_at_current_maximum(health_amount: float) -> bool:
	# 重新入场只恢复已确认的生命与基础护甲；冷却、强化和符文遮蔽
	# 保持本场当前状态，避免替未确认规则擅自重置。
	if permanently_destroyed or get_vitals_source() == null or squad_data == null:
		return false
	var restored_health := minf(maxf(health_amount, 0.0), float(get_max_health()))
	if restored_health <= 0.0:
		return false
	_set_exact_health(restored_health)
	_set_exact_armor(float(squad_data.get_effective_base_armor() - get_masked_emblem_bonus(&"base_armor")) + runtime_permanent_armor_growth)
	displayed_health = clampi(roundi(current_health), 0, get_max_health())
	displayed_armor = clampi(roundi(current_armor), 0, CardData.MAXIMUM_ARMOR)
	for channel: StringName in fractional_accumulators:
		fractional_accumulators[channel] = 0.0
	pending_kill_source = null
	pending_kill_event = null
	alive = true
	life_generation += 1
	return true


func get_battle_statistics() -> Dictionary:
	return {
		"damage_dealt": battle_damage_dealt,
		"damage_dealt_by_action": battle_damage_dealt_by_action.duplicate(true),
		"damage_taken": battle_damage_taken,
		"healing_done": battle_healing_done,
		"armor_granted": battle_armor_granted,
	}


func get_action_source() -> CardData:
	return squad_data.get_action_source() if squad_data != null else null


func get_vitals_source() -> CardData:
	return squad_data.get_vitals_source() if squad_data != null else null


func get_effect_source() -> CardData:
	return squad_data.get_effect_source() if squad_data != null else null


static func is_forest_hollow(card: CardData) -> bool:
	return card != null and String(card.content_effect).begins_with("forest_hollow_")


func card_effects_suppressed() -> bool:
	if has_runtime_keyword(&"styx_suppressed") or has_unmasked_wound(&"禁制烙印"): return true
	return equipped_card_is(&"forest_mortal_heart") and not is_forest_hollow(get_effect_source())


func grant_runtime_race(source_id: StringName, race_type: CardData.RaceType) -> void:
	if source_id.is_empty():
		return
	runtime_race_sources[source_id] = race_type


func has_effective_race(race_type: CardData.RaceType) -> bool:
	if race_type == CardData.RaceType.UNDEAD and (equipped_card_is(&"styx_incense") or equipped_card_is(&"styx_rest_ring")): return true
	var source := get_effect_source()
	return (source != null and source.race_type == race_type) or race_type in runtime_race_sources.values() or (race_type == CardData.RaceType.CONSTRUCT and has_unmasked_wound(&"结晶"))


func set_runtime_rune_override(card: CardData, rune_index: int, element: CardData.ElementType) -> bool:
	if card == null or rune_index < 0:
		return false
	runtime_rune_overrides[_rune_slot_key(card, rune_index)] = int(element)
	if element == CardData.ElementType.DARK:
		apply_dark_rune_reinforcement()
	sync_dark_rune_reinforcement_activity()
	refresh_cooldown_after_modifier_change()
	return true


func grant_protection(source_id: StringName, charges: int = 1) -> void:
	if source_id.is_empty() or charges <= 0:
		return
	var before := get_protection_count()
	protection_charges_by_source[source_id] = int(protection_charges_by_source.get(source_id, 0)) + charges
	protection_changed.emit(before, get_protection_count())


func get_protection_count() -> int:
	var count := 0
	for charges: int in protection_charges_by_source.values(): count += charges
	count += rare_slots("披风").size()
	return count


func consume_protection() -> bool:
	var before := get_protection_count()
	if spend_rare("披风"):
		protection_changed.emit(before, before - 1)
		return true
	for source_id: StringName in protection_charges_by_source.keys():
		var remaining := int(protection_charges_by_source[source_id])
		if remaining <= 0:
			protection_charges_by_source.erase(source_id)
			continue
		remaining -= 1
		if remaining <= 0:
			protection_charges_by_source.erase(source_id)
		else:
			protection_charges_by_source[source_id] = remaining
		protection_changed.emit(before, get_protection_count())
		return true
	return false


func get_effective_action_type() -> CardData.ActionType:
	if runtime_action_type_override >= 0:
		return runtime_action_type_override as CardData.ActionType
	return squad_data.get_effective_action_type() if squad_data != null else CardData.ActionType.MELEE


func set_runtime_action_type(value: CardData.ActionType) -> void:
	runtime_action_type_override = int(value)


func clear_runtime_action_type() -> void:
	runtime_action_type_override = -1


func has_active_rot() -> bool:
	return has_unmasked_wound(&"朽坏疫病") and not equipped_card_is(&"styx_orb")


func get_max_health() -> int:
	if squad_data == null: return 0
	if has_unmasked_wound(&"结晶") or has_active_rot(): return 1
	var health := squad_data.get_unconverted_max_health()
	# 小队上限已包含可见符文。只有战斗中改变了槽位或倍率，才需要以实际加成替换它。
	if rune_base_multiplier != 1 or not runtime_rune_overrides.is_empty() or (not masking_forbidden and not masked_rune_slots.is_empty()):
		health = health + get_active_rune_stat_bonus(&"max_health") - squad_data.get_visible_rune_stat_bonus(&"max_health")
	health += runtime_base_health_growth - get_masked_emblem_bonus(&"max_health")
	var temporary_health := modifiers.get_additive(BattleModifier.Stat.MAX_HEALTH)
	if has_unmasked_wound(&"晶体化"):
		var converted_health := squad_data.get_max_health_bonus(true) - get_masked_emblem_bonus(&"max_health", false, true)
		health = maxf(health - converted_health, 1.0)
		temporary_health = 0.0
		for modifier: BattleModifier in modifiers.modifiers:
			if modifier.active and modifier.stat == BattleModifier.Stat.MAX_HEALTH and modifier.mode == BattleModifier.Mode.ADD:
				temporary_health += minf(modifier.value, 0.0)
	health += temporary_health
	if has_unmasked_wound(&"业火"): health *= 0.5
	return clampi(roundi(health + _supernova_maximum_bonus + cross_health), 0, CardData.MAXIMUM_HEALTH)


func get_target_weight(active_slots: Variant = null) -> int:
	if blocks_primary_target():
		return 0
	var base := float(CardData.get_base_target_priority_for_action(get_effective_action_type())) * runtime_base_target_multiplier
	var item := squad_data.get_equipped_item() if squad_data != null else null
	if item != null and item.card_data.content_effect == &"portable_mine_lamp" and not is_banished and not has_effective_shadow() and not has_runtime_keyword(&"silenced"): base += 1.0
	base += float(get_active_rune_stat_bonus(&"target_priority", active_slots))
	var dark_erosion := has_unmasked_wound(&"暗蚀")
	if dark_erosion and not priority_reduction_forbidden:
		base -= 4.0
	var priority_delta := modifiers.get_additive(BattleModifier.Stat.TARGET_PRIORITY)
	if priority_reduction_forbidden:
		priority_delta = 0.0
		for modifier: BattleModifier in modifiers.modifiers:
			if modifier.active and modifier.stat == BattleModifier.Stat.TARGET_PRIORITY and modifier.mode == BattleModifier.Mode.ADD:
				priority_delta += maxf(modifier.value, 0.0)
	var adjusted := roundi(base + priority_delta)
	# 带 target_priority 标记的卡牌显式允许最低0；暗蚀仍保证合法普通候选保留至少1权重。
	var minimum_weight := 0 if not dark_erosion and has_targeting_keyword(&"target_priority") else 1
	return clampi(adjusted, minimum_weight, 99)


func has_unmasked_wound(wound_id: StringName) -> bool:
	if squad_data == null or wound_id.is_empty() or battle_active_injury_ids.is_empty():
		return false
	var active_ids := get_unmasked_active_injuries()
	for slot: Dictionary in squad_data.get_visible_wound_slots():
		var owner := squad_data.get_owned_card(slot.get("card") as CardData)
		var slot_index := int(slot.get("slot_index", -1))
		if owner == null or slot_index < 0 or slot_index >= owner.wound_slots.size():
			continue
		if StringName(String(owner.wound_slots[slot_index].get("wound_id", ""))) != wound_id:
			continue
		var injury_id := StringName("%s:wound:%d" % [owner.instance_id, slot_index])
		if active_ids.has(injury_id):
			return true
	return false


func get_target_action_type_preference() -> int:
	var source := get_action_source()
	return source.preferred_target_action_type if source != null else -1


func has_targeting_keyword(keyword: StringName) -> bool:
	if has_runtime_keyword(keyword):
		return true
	if squad_data == null:
		return false
	if keyword == &"dazzling" and squad_data.has_indicator(CelestialIndicator.Kind.MERCENARY):
		return true
	# 伤势关键词按当前未遮蔽实例读取，不能在开战时永久复制到运行时关键词表。
	var active_injuries := get_unmasked_active_injuries()
	if not active_injuries.is_empty():
		for slot: Dictionary in squad_data.get_visible_wound_slots():
			var owner := squad_data.get_owned_card(slot.get("card") as CardData)
			var slot_index := int(slot.get("slot_index", -1))
			if owner == null or slot_index < 0 or slot_index >= owner.wound_slots.size():
				continue
			var injury_id := StringName("%s:wound:%d" % [owner.instance_id, slot_index])
			if not active_injuries.has(injury_id):
				continue
			var wound_id := StringName(String(owner.wound_slots[slot_index].get("wound_id", "")))
			if StringName(String((EmblemLibraryData.WOUND_BATTLE_EFFECTS.get(wound_id, {}) as Dictionary).get("keyword", ""))) == keyword:
				return true
	if not card_effects_suppressed():
		for card: CardData in squad_data.horizontal_cards:
			if card != null and card.has_keyword(keyword) and (card.content_effect.is_empty() or (card == get_effect_source() and not is_banished and not has_effective_shadow() and not has_runtime_keyword(&"silenced"))):
				return true
	var item := squad_data.get_equipped_item()
	return item != null and item.card_data != null and item.card_data.has_keyword(keyword)


func get_exact_action_amount() -> float:
	if get_action_source() == null or squad_data == null:
		return 0.0
	var modified_base := clampi(
		roundi(float(get_action_base_value()) + modifiers.get_additive(BattleModifier.Stat.ACTION_VALUE)),
		0,
		CardData.MAXIMUM_BASE_VALUE
	)
	var pattern := get_rune_pattern_result().pattern_type
	var base_result := BattleRules.calculate_exact_action_amount(modified_base, pattern)
	return (base_result + get_doorboard_toy_bonus() * BattleRules.get_pattern_multiplier(pattern)) * maxf(0.0, 1.0 + modifiers.get_additive(BattleModifier.Stat.ACTION_MULTIPLIER)) * (2.0 if supernova_active else 1.0)


func get_active_rune_slots() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if squad_data == null:
		return result
	var visible_slots := squad_data.get_visible_rune_slots()
	if (masking_forbidden or masked_rune_slots.is_empty()) and runtime_rune_overrides.is_empty():
		return visible_slots
	for slot: Dictionary in visible_slots:
		var card := slot.get("card") as CardData
		var rune_index := int(slot.get("rune_index", -1))
		var key := _rune_slot_key(card, rune_index)
		if masking_forbidden or not masked_rune_slots.has(key):
			if not bool(slot.get("hidden", false)) and runtime_rune_overrides.has(key):
				slot["element"] = int(runtime_rune_overrides[key])
			result.append(slot)
	return result


func has_active_rune_slots() -> bool:
	for slot: Dictionary in get_active_rune_slots():
		if not bool(slot.get("hidden", false)):
			return true
	return false


func get_active_rune_stat_bonus(stat: StringName, active_slots: Variant = null) -> int:
	# 同次显示刷新可传入已解析的符文。空数组也是有效结果，只有 null 需要重新取值。
	var slots: Array[Dictionary] = get_active_rune_slots() if active_slots == null else active_slots
	if priority_reduction_forbidden and stat == &"target_priority":
		slots = slots.filter(func(slot: Dictionary) -> bool: return int(slot.get("element", -1)) == CardData.ElementType.LIGHT)
	return SquadData.sum_rune_stat_bonus(slots, stat) * rune_base_multiplier


func get_runtime_rune_overrides_by_card() -> Dictionary:
	var result: Dictionary = {}
	if squad_data == null or runtime_rune_overrides.is_empty():
		return result
	for slot: Dictionary in squad_data.get_visible_rune_slots():
		var card := slot.get("card") as CardData
		var rune_index := int(slot.get("rune_index", -1))
		var key := _rune_slot_key(card, rune_index)
		if bool(slot.get("hidden", false)) or not runtime_rune_overrides.has(key):
			continue
		var values: Dictionary = {}
		values.assign(result.get(card, {}))
		values[rune_index] = int(runtime_rune_overrides[key])
		result[card] = values
	return result


func get_active_runes() -> Array[CardData.ElementType]:
	return get_rune_pattern_result().visible_runes


func rare_slots(symbol: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if squad_data == null or is_banished or not squad_data.has_rare_runes(): return result
	var slots := get_active_rune_slots()
	if not slots.any(func(slot: Dictionary) -> bool: return slot.rare == symbol): return result
	for i: int in _pattern_for(slots).participating_indices:
		var slot := slots[i]
		if slot.rare == symbol and not rare_spent.has(_rune_slot_key(slot.card, slot.rune_index)):
			result.append(slot)
	return result


func spend_rare(symbol: String) -> bool:
	var slots := rare_slots(symbol)
	if slots.is_empty(): return false
	rare_spent[_rune_slot_key(slots[0].card, slots[0].rune_index)] = true
	return true


func _rare_bonus(zeal := false, active_slots: Variant = null) -> int:
	if squad_data == null or is_banished or not squad_data.has_rare_runes(): return 0
	var slots: Array[Dictionary] = get_active_rune_slots() if active_slots == null else active_slots
	return SquadData.rare_bonus(slots, _pattern_for(slots), get_effective_action_type(), not squad_data.get_equipped_items().is_empty(), zeal)


func get_rune_pattern_result(active_slots: Variant = null) -> RunePatternResult:
	return _pattern_for(get_active_rune_slots() if active_slots == null else active_slots)


func _pattern_for(slots: Array[Dictionary]) -> RunePatternResult:
	var pattern := RunePatternRules.identify_slots(slots)
	if pattern.pattern_type == RunePatternResult.PatternType.PAIR and pair_upgrade_aura.is_valid() and pair_upgrade_aura.call(self):
		pattern.pattern_type = RunePatternResult.PatternType.THREE_OF_A_KIND
		pattern.promoted_pair = true
	return pattern


func apply_dark_rune_reinforcement(add_to_tracked: bool = false) -> void:
	for slot: Dictionary in get_active_rune_slots():
		if int(slot.get("element", -1)) != CardData.ElementType.DARK:
			continue
		var card := slot.get("card") as CardData
		var owner := squad_data.get_owned_card(card)
		var rune_index := int(slot.get("rune_index", -1))
		var key := _rune_slot_key(card, rune_index)
		var tracked := dark_rune_reinforcement_sources.has(key)
		if tracked and not add_to_tracked: continue
		var modifier := BattleModifier.new()
		modifier.stat = BattleModifier.Stat.REINFORCEMENT
		modifier.mode = BattleModifier.Mode.ADD
		modifier.value = SquadData.DARK_RUNE_REINFORCEMENT * (3 if slot.rare == "王冠" else 1) * (1 if tracked else rune_base_multiplier)
		# 每队最多三卡九槽，用原槽编号，避免遮蔽或转色时出现来源重号。
		var slot_id := squad_data.horizontal_cards.find(card) * 3 + rune_index + 1
		modifier.source_instance_id = dark_rune_reinforcement_sources.get(key, -3000000 - runtime_id * 10 - slot_id)
		modifier.effect_id = DARK_RUNE_EFFECT
		modifier.source_runtime_id = runtime_id
		modifier.contribution_sources.append({
			"role": "强化",
			"amount": modifier.value,
			"source_name": "暗符文",
			"source_card_name": card.display_name if card != null else "未知卡牌",
			"source_card_id": String(card.id) if card != null else "",
			"source_owned_card_instance_id": String(owner.instance_id) if owner != null else "",
			"trigger_name": "符文生效",
			"source_status": "resolved",
		})
		modifiers.add_modifier(modifier)
		dark_rune_reinforcement_sources[key] = modifier.source_instance_id


func sync_dark_rune_reinforcement_activity() -> void:
	if dark_rune_reinforcement_sources.is_empty(): return
	# 强化消耗后来源仍保留防止重复发放。暂时被遮蔽的修正也要参与同步。
	var pending := false
	for modifier: BattleModifier in modifiers.modifiers:
		if modifier.effect_id == DARK_RUNE_EFFECT:
			pending = true
			break
	if not pending: return
	var active_keys: Dictionary = {}
	for slot: Dictionary in get_active_rune_slots():
		if int(slot.get("element", -1)) == CardData.ElementType.DARK:
			active_keys[_rune_slot_key(slot.get("card") as CardData, int(slot.get("rune_index", -1)))] = true
	for key: Variant in dark_rune_reinforcement_sources:
		modifiers.set_source_instance_active(int(dark_rune_reinforcement_sources[key]), active_keys.has(key))


func mask_rune_slot(card: CardData, rune_index: int) -> bool:
	if card == null or rune_index < 0:
		return false
	var key := _rune_slot_key(card, rune_index)
	if masked_rune_slots.has(key):
		return false
	for slot: Dictionary in get_active_rune_slots():
		if not bool(slot.get("hidden", false)) and slot.get("card") == card and int(slot.get("rune_index", -1)) == rune_index:
			var armor_before := get_active_rune_stat_bonus(&"base_armor")
			var health_before := get_active_rune_stat_bonus(&"max_health")
			masked_rune_slots[key] = {
				"card": card,
				"rune_index": rune_index,
			}
			if dark_rune_reinforcement_sources.has(key):
				modifiers.set_source_instance_active(int(dark_rune_reinforcement_sources[key]), false)
			if slot.element == CardData.ElementType.FIRE: refresh_cooldown_after_modifier_change()
			current_armor = maxf(0.0, current_armor - float(armor_before - get_active_rune_stat_bonus(&"base_armor")))
			if converts_life_bonus(true): adjust_converted_armor(get_active_rune_stat_bonus(&"max_health") - health_before)
			return true
	return false


func unmask_rune_slot(card: CardData, rune_index: int) -> bool:
	var armor_before := get_active_rune_stat_bonus(&"base_armor")
	var health_before := get_active_rune_stat_bonus(&"max_health") if converts_life_bonus(true) else 0
	var key := _rune_slot_key(card, rune_index)
	if not masked_rune_slots.erase(key):
		return false
	apply_dark_rune_reinforcement()
	sync_dark_rune_reinforcement_activity()
	refresh_cooldown_after_modifier_change()
	current_armor = minf(float(CardData.MAXIMUM_ARMOR), current_armor + float(get_active_rune_stat_bonus(&"base_armor") - armor_before))
	if converts_life_bonus(true): adjust_converted_armor(maxf(get_active_rune_stat_bonus(&"max_health") - health_before, 0.0))
	return true


func set_battle_active_injuries(injury_ids: Array[StringName], injury_levels: Dictionary = {}) -> void:
	battle_active_injury_ids.clear()
	battle_injury_levels.clear()
	injury_mask_sources.clear()
	for injury_id: StringName in injury_ids:
		if injury_id != &"" and not battle_active_injury_ids.has(injury_id):
			battle_active_injury_ids.append(injury_id)
			battle_injury_levels[injury_id] = maxi(int(injury_levels.get(injury_id, 0)), 0)


func _load_owned_card_injuries() -> void:
	if squad_data == null:
		return
	var previous_masks := injury_mask_sources.duplicate(true)
	var injury_ids: Array[StringName] = []
	var levels: Dictionary = {}
	for card_data: CardData in squad_data.horizontal_cards:
		var owned_card := squad_data.get_owned_card(card_data)
		if owned_card == null:
			continue
		for slot_index: int in owned_card.wound_slots.size():
			var wound := owned_card.wound_slots[slot_index]
			if (wound.get("wound_id", &"") as StringName).is_empty():
				continue
			var injury_key := StringName("%s:wound:%d" % [owned_card.instance_id, slot_index])
			injury_ids.append(injury_key)
			levels[injury_key] = maxi(int(wound.get("level", 0)), 0)
	set_battle_active_injuries(injury_ids, levels)
	for injury_id: StringName in injury_ids:
		if previous_masks.has(injury_id):
			injury_mask_sources[injury_id] = previous_masks[injury_id]


func get_unmasked_active_injuries() -> Array[StringName]:
	var result: Array[StringName] = []
	if is_banished or battle_active_injury_ids.is_empty(): return result
	var visible_injuries: Dictionary = {}
	if squad_data != null:
		for slot: Dictionary in squad_data.get_visible_wound_slots():
			var card_data := slot.get("card") as CardData
			var owned_card := squad_data.get_owned_card(card_data)
			if owned_card == null:
				continue
			visible_injuries[StringName(
				"%s:wound:%d" % [owned_card.instance_id, int(slot.get("slot_index", -1))]
			)] = true
	for injury_id: StringName in battle_active_injury_ids:
		if not visible_injuries.has(injury_id):
			continue
		var sources := injury_mask_sources.get(injury_id, {}) as Dictionary
		if masking_forbidden or sources.is_empty():
			result.append(injury_id)
	return result


func has_unmasked_active_injury() -> bool:
	return not get_unmasked_active_injuries().is_empty()


func mask_injury(injury_id: StringName, source_instance_id: int) -> bool:
	if injury_id == &"" or source_instance_id <= 0 or not battle_active_injury_ids.has(injury_id):
		return false
	var sources := injury_mask_sources.get(injury_id, {}) as Dictionary
	var previously_unmasked := sources.is_empty()
	sources[source_instance_id] = true
	injury_mask_sources[injury_id] = sources
	if previously_unmasked:
		_sync_remaining_cooldown()
		injury_mask_changed.emit(self, injury_id, true)
	return true


func unmask_injury(injury_id: StringName, source_instance_id: int) -> bool:
	if not injury_mask_sources.has(injury_id):
		return false
	var sources := injury_mask_sources[injury_id] as Dictionary
	var removed := sources.erase(source_instance_id)
	if sources.is_empty():
		injury_mask_sources.erase(injury_id)
	else:
		injury_mask_sources[injury_id] = sources
	if removed:
		_sync_remaining_cooldown()
		if sources.is_empty():
			injury_mask_changed.emit(self, injury_id, false)
	return removed


func is_injury_masked(injury_id: StringName) -> bool:
	return not masking_forbidden and not (injury_mask_sources.get(injury_id, {}) as Dictionary).is_empty()


func get_masked_wound_indices_by_card() -> Dictionary:
	var result: Dictionary = {}
	if squad_data == null or masking_forbidden or injury_mask_sources.is_empty():
		return result
	for slot: Dictionary in squad_data.get_visible_wound_slots():
		var card := slot.get("card") as CardData
		var owner := squad_data.get_owned_card(card)
		var index := int(slot.get("slot_index", -1))
		if owner == null or index < 0:
			continue
		if not is_injury_masked(StringName("%s:wound:%d" % [owner.instance_id, index])):
			continue
		if not result.has(card):
			result[card] = []
		(result[card] as Array).append(index)
	return result


func grant_runtime_keyword(keyword: StringName, source_instance_id: int) -> bool:
	# 内容光环使用负数保留来源，通用效果使用正数实例；0才表示没有来源。
	if keyword.is_empty() or source_instance_id == 0:
		return false
	var sources := runtime_keyword_sources.get(keyword, {}) as Dictionary
	sources[source_instance_id] = true
	runtime_keyword_sources[keyword] = sources
	return true


func revoke_runtime_keyword(keyword: StringName, source_instance_id: int) -> void:
	if not runtime_keyword_sources.has(keyword): return
	var sources := runtime_keyword_sources[keyword] as Dictionary
	sources.erase(source_instance_id)
	if sources.is_empty():
		runtime_keyword_sources.erase(keyword)


func has_runtime_keyword(keyword: StringName) -> bool:
	return runtime_keyword_sources.has(keyword) and not (runtime_keyword_sources[keyword] as Dictionary).is_empty()


func get_masked_rune_indices_by_card() -> Dictionary:
	var result: Dictionary = {}
	if masking_forbidden or masked_rune_slots.is_empty(): return result
	for slot_value: Variant in masked_rune_slots.values():
		var slot := slot_value as Dictionary
		var card := slot.get("card") as CardData
		if card == null:
			continue
		if not result.has(card):
			result[card] = []
		(result[card] as Array).append(int(slot.get("rune_index", -1)))
	for card_value: Variant in result:
		(result[card_value] as Array).sort()
	return result


func _rune_slot_key(card: CardData, rune_index: int) -> String:
	return "%d:%d" % [card.get_instance_id() if card != null else 0, rune_index]


func get_action_amount() -> int:
	return roundi(get_exact_action_amount())


func get_display_action_value() -> int:
	if get_action_source() == null or squad_data == null:
		return 0
	# 卡面显示“这次普通行动的基础数值”，包含效果修正与尚未消费的强化；牌型倍率仍在结算公式中展示。
	var total := (
		float(get_action_base_value())
		+ get_doorboard_toy_bonus()
		+ modifiers.get_additive(BattleModifier.Stat.ACTION_VALUE)
		+ modifiers.get_additive(BattleModifier.Stat.REINFORCEMENT)
	)
	return clampi(roundi(total * (2.0 if supernova_active else 1.0)), 0, 999)


func get_display_base_stats(active_runes: Array[Dictionary]) -> Vector3i:
	if squad_data == null:
		return Vector3i(-1, -1, -1)
	var vitals_source := squad_data.get_vitals_source()
	var life_runes := SquadData.sum_rune_stat_bonus(active_runes, OwnedCard.STAT_MAX_HEALTH) * rune_base_multiplier
	var armor_runes := SquadData.sum_rune_stat_bonus(active_runes, OwnedCard.STAT_BASE_ARMOR) * rune_base_multiplier
	return Vector3i(
		squad_data.get_display_base_action(get_action_source(), get_runtime_base_action_growth(), get_effective_base_action_multiplier(), get_masked_emblem_bonus(OwnedCard.STAT_BASE_VALUE, true)),
		1 if has_unmasked_wound(&"结晶") else squad_data.get_unconverted_base_health(vitals_source, life_runes, runtime_base_health_growth),
		squad_data.get_display_base_armor(vitals_source, armor_runes, runtime_permanent_armor_growth, get_masked_emblem_bonus(OwnedCard.STAT_BASE_ARMOR, true))
	)


func get_action_value_without_reinforcement() -> int:
	if get_action_source() == null or squad_data == null:
		return 0
	return clampi(
		roundi(
			# 金币强化按贪婪压值前的有效数值计算；正式卡面值仍通过 get_action_base_value() 显示为1。
			float(squad_data.get_effective_action_base_value(get_unmasked_active_injuries(), true, false, get_effective_base_action_multiplier(), get_runtime_base_action_growth())) + _rare_bonus()
			+ modifiers.get_additive(BattleModifier.Stat.ACTION_VALUE)
		),
		0,
		CardData.MAXIMUM_BASE_VALUE
	)


func get_action_base_value() -> int:
	if get_action_source() == null or squad_data == null:
		return 0
	return clampi(squad_data.get_effective_action_base_value(get_unmasked_active_injuries(), true, true, get_effective_base_action_multiplier(), get_runtime_base_action_growth()) + _rare_bonus() - get_masked_emblem_bonus(&"base_value"), 0, CardData.MAXIMUM_BASE_VALUE)


func get_runtime_base_action_growth() -> float:
	return runtime_permanent_action_growth + runtime_base_action_bonus


func converts_life_bonus(is_base_health: bool = false) -> bool:
	return has_unmasked_wound(&"结晶") or (not is_base_health and has_unmasked_wound(&"晶体化"))


func adjust_converted_armor(amount: float) -> void:
	current_armor = clampf(current_armor + amount, 0.0, CardData.MAXIMUM_ARMOR)


func apply_max_health_increase(previous_maximum: int, amount: float, is_base_health: bool = false) -> void:
	if amount <= 0.0: return
	if converts_life_bonus(is_base_health):
		adjust_converted_armor(amount)
	else:
		current_health = minf(current_health + maxf(get_max_health() - previous_maximum, 0.0), CardData.MAXIMUM_HEALTH)


func begin_supernova() -> void:
	if supernova_active or not alive or current_health <= 0.0: return
	var previous_armor := current_armor
	var maximum := float(get_max_health())
	var armor_bonus := previous_armor
	_supernova_health_before = current_health
	supernova_active = true
	if converts_life_bonus():
		armor_bonus += maximum
	else:
		_supernova_maximum_bonus = maximum
		current_health = minf(current_health * 2.0, CardData.MAXIMUM_HEALTH)
	adjust_converted_armor(armor_bonus)
	_supernova_armor = current_armor - previous_armor


func end_supernova() -> void:
	if not supernova_active: return
	supernova_active = false
	_supernova_maximum_bonus = 0.0
	var remaining_armor := _supernova_armor
	_supernova_armor = 0.0
	current_health = minf(current_health, _supernova_health_before)
	adjust_converted_armor(-remaining_armor)


func get_effective_base_action_multiplier() -> float:
	return runtime_base_action_multiplier * (float(base_action_aura.call(self)) if base_action_aura.is_valid() else 1.0)


func get_doorboard_toy_bonus() -> int:
	return floori(current_health / 5.0) if equipped_card_is(&"doorboard_toy") else 0


func get_zeal_layers() -> int:
	var slots := get_active_rune_slots()
	return (
		roundi(modifiers.get_additive(BattleModifier.Stat.ZEAL)) - get_masked_emblem_bonus(&"zeal")
		+ get_active_rune_stat_bonus(&"zeal", slots) + _rare_bonus(true, slots)
		+ gilded_zeal_penalty
		+ (squad_data.get_action_source_zeal() + squad_data.get_equipment_zeal_delta() if squad_data != null else 0)
		+ (
			squad_data.get_visible_status_static_modifier(
				&"zeal",
				get_unmasked_active_injuries(),
				true
			)
			if squad_data != null
			else 0
		)
	)


func get_action_interval() -> float:
	var source := get_action_source()
	var uses_override := runtime_base_cooldown_override >= 0.0
	var base_cooldown := (
		runtime_base_cooldown_override
		if uses_override
		else (source.cooldown_seconds if source != null else BattleRules.MINIMUM_COOLDOWN_SECONDS)
	)
	return BattleRules.get_action_interval(
		base_cooldown,
		get_zeal_layers(),
		BattleRules.MAXIMUM_ACTION_INTERVAL_SECONDS if uses_override else BattleRules.MAXIMUM_COOLDOWN_SECONDS
	)


func reset_action_cooldown() -> void:
	cooldown_progress = 0.0
	_sync_remaining_cooldown()


func advance_action_cooldown(seconds: float) -> void:
	var interval := get_action_interval()
	if interval <= 0.0:
		cooldown_progress = 1.0
	else:
		cooldown_progress = clampf(cooldown_progress + maxf(seconds, 0.0) / interval, 0.0, 1.0)
	# 进度换算期间没有效果结算，使用本次刚算出的间隔。下个逻辑时刻仍重新读取热诚。
	_sync_remaining_cooldown(interval)


func charge_action_cooldown(seconds: float) -> void:
	# 充能减少剩余冷却；以现有冷却进度为唯一时钟，不另存第二套计时器。
	remaining_cooldown = maxf(remaining_cooldown - maxf(seconds, 0.0), 0.0)


func apply_sleep(source_instance_id: StringName, until_time: float) -> void:
	if source_instance_id.is_empty() or not is_finite(until_time):
		return
	sleep_source_until[source_instance_id] = maxf(float(sleep_source_until.get(source_instance_id, 0.0)), until_time)


func expire_sleep_sources(now: float) -> void:
	if sleep_source_until.is_empty(): return
	for source_value: Variant in sleep_source_until.keys():
		if float(sleep_source_until[source_value]) <= now + 0.0001:
			sleep_source_until.erase(source_value)


func is_sleeping(now: float) -> bool:
	expire_sleep_sources(now)
	return not sleep_source_until.is_empty()


func refresh_cooldown_after_modifier_change() -> void:
	# 进度不变，只把剩余显示时间换算到新的行动间隔。
	_sync_remaining_cooldown()


func is_action_ready(epsilon: float = 0.0001) -> bool:
	return remaining_cooldown <= epsilon or cooldown_progress >= 1.0 - epsilon


func accepts_damage_event(event: BattleEffectEvent) -> bool:
	return not has_active_content_effect(&"maze_ghost") or (event != null and not event.fixed_damage and event.action_type == CardData.ActionType.MAGIC)


func equipped_card_is(id: StringName) -> bool:
	var item := squad_data.get_equipped_item() if squad_data != null else null
	return item != null and item.card_data.id == id


func hellfire_multiplier() -> float:
	var multiplier := 2.0 if has_unmasked_wound(&"业火") else 1.0
	if equipped_card_is(&"hellstone_fragment"): multiplier *= 2.0
	if has_unmasked_wound(&"报业烙印"): multiplier *= 2.0
	return multiplier


func apply_damage_exact(amount: float, source_state: BattleSquadState = null, event: BattleEffectEvent = null, pierces_armor: bool = false) -> Dictionary:
	if is_banished or not accepts_damage_event(event): return {"armor_damage": 0.0, "health_damage": 0.0, "total": 0.0}
	if event == null or not event.hellfire_adjusted:
		amount *= hellfire_multiplier() * (source_state.hellfire_multiplier() if source_state != null else 1.0)
	if event == null and direct_damage_guard.is_valid() and direct_damage_guard.call(self, amount, pierces_armor):
		return {"armor_damage": 0.0, "health_damage": 0.0, "total": 0.0}
	var damage := maxf(amount, 0.0)
	var health_before: float = current_health
	var crystal_skin := has_active_content_effect(&"crystal_skin_sentry")
	var crystal_pierced := crystal_skin and pierces_armor and (event == null or not event.is_environment_damage)
	if crystal_skin:
		damage = minf(damage, 1.0)
		if crystal_pierced: damage = maxf(current_health, damage)
	var armor_damage := 0.0 if pierces_armor else minf(current_armor, damage)
	var breaks_armor := armor_damage > 0.0 and armor_damage >= current_armor
	var health_damage := damage - armor_damage
	var lethal := health_damage >= health_before or (crystal_skin and current_armor - armor_damage <= 0.0)
	if amount > 0.0 and health_before > 0.0 and lethal and lethal_equipment_guard.is_valid() and lethal_equipment_guard.call(self):
		if event != null:
			event.missed = true
			event.log_qualifier += "；余烬空瓶阻止了致命伤害"
		return {"armor_damage": 0.0, "health_damage": 0.0, "total": 0.0}
	if crystal_pierced: card_destruction_requested.emit(self)
	if not pierces_armor: _set_exact_armor(current_armor - armor_damage)
	if crystal_skin and current_armor <= 0.0: health_damage = maxf(health_damage, current_health)
	_set_exact_health(current_health - health_damage)
	if armor_damage > 0.0:
		_accumulate(CHANNEL_ARMOR_DAMAGE, armor_damage, source_state, event)
	if health_damage > 0.0:
		battle_health_lost += health_damage
		_accumulate(CHANNEL_HEALTH_DAMAGE, health_damage, source_state, event)
		health_lost_accumulated.emit({
			"state": self,
			"amount": health_damage,
			"accumulated_health_loss": battle_health_lost,
			"source": source_state,
			"effect_event": event,
		})
	if health_before > 0.0 and current_health <= 0.0 and pending_kill_event == null:
		pending_kill_source = source_state
		pending_kill_event = event
	if current_armor <= 0.0:
		displayed_armor = 0
	if current_health <= 0.0:
		displayed_health = 0
	else:
		_ensure_living_health_is_visible()
	if breaks_armor and event != null and event.is_attack_action_damage and not event.is_environment_damage:
		armor_broken_by_attack.emit(self)
	var total_damage := armor_damage + health_damage
	# 所有普通攻击、疲劳直伤与效果伤害最终都经过这里。把统计放在实际
	# 扣减入口，避免某类调用绕过 BattleController 后出现卡面承伤漏记。
	if total_damage > 0.0:
		damage_applied.emit(maxf(0.0, armor_damage), maxf(0.0, minf(health_before, health_damage)), event, self)
		lifetime_stat_resolved.emit(&"damage_dealt", total_damage, source_state, event, self)
		battle_damage_taken += total_damage
		if source_state != null:
			var source_action_type := (
				event.action_type
				if event != null
				else source_state.get_effective_action_type()
			)
			if event != null and event.visual_kind in [&"wound_poison_tick", &"wound_poison_action"]:
				source_state.battle_damage_dealt += total_damage
				source_state.battle_damage_dealt_by_action[&"poison"] = float(source_state.battle_damage_dealt_by_action.get(&"poison", 0.0)) + total_damage
			else:
				source_state.record_damage_dealt(source_action_type, total_damage)
		damage_taken.emit(total_damage, source_state, event)
	return {"armor_damage": armor_damage, "health_damage": health_damage, "total": total_damage}


func destroy_armor_exact(amount: float, source_state: BattleSquadState = null, event: BattleEffectEvent = null) -> float:
	var effective := minf(maxf(amount, 0.0), maxf(current_armor, 0.0))
	if effective <= 0.0:
		return 0.0
	var health_before := current_health
	_set_exact_armor(current_armor - effective)
	if health_before > 0.0 and current_health <= 0.0 and pending_kill_event == null:
		pending_kill_source = source_state
		pending_kill_event = event
	_accumulate(CHANNEL_ARMOR_DAMAGE, effective, source_state, event)
	if current_armor <= 0.0:
		displayed_armor = 0
	return effective


func lose_health_without_damage(amount: float) -> void:
	if amount <= 0: return
	current_health -= amount
	battle_health_lost += amount
	health_lost_accumulated.emit({"state":self, "amount":amount, "accumulated_health_loss":battle_health_lost, "source":self, "effect_event":null})


func apply_direct_health_damage_exact(amount: float, source_state: BattleSquadState = null, event: BattleEffectEvent = null) -> float:
	return float(apply_damage_exact(amount, source_state, event, true)["health_damage"])


func apply_healing_exact(amount: float, source_state: BattleSquadState = null, event: BattleEffectEvent = null) -> float:
	if amount <= 0.0 or has_unmasked_wound(&"暗蚀"):
		return 0.0
	var before: float = float(current_health)
	var received_amount := amount + modifiers.get_additive(BattleModifier.Stat.HEALING_RECEIVED)
	var missing := maxf(float(get_max_health()) - current_health, 0.0)
	if source_state != null and received_amount > missing and not source_state.rare_slots("十字").is_empty():
		cross_health += received_amount - missing
		missing = maxf(float(get_max_health()) - current_health, 0.0)
	var effective := minf(maxf(received_amount, 0.0), missing)
	_set_exact_health(current_health + effective)
	if effective > 0.0:
		_accumulate(CHANNEL_HEALING, effective, source_state, event)
		lifetime_stat_resolved.emit(&"healing_done", effective, source_state, event, self)
	if before <= 0.0 and current_health > 0.0:
		displayed_health = clampi(floori(current_health + 0.000001), 0, get_max_health())
		pending_kill_source = null
		pending_kill_event = null
	if current_health >= float(get_max_health()):
		displayed_health = clampi(roundi(current_health), 0, CardData.MAXIMUM_HEALTH)
	else:
		_ensure_living_health_is_visible()
	return effective


func apply_armor_exact(amount: float, source_state: BattleSquadState = null, event: BattleEffectEvent = null) -> float:
	if has_active_rot(): return 0.0
	var effective := minf(maxf(amount, 0.0), maxf(float(CardData.MAXIMUM_ARMOR) - current_armor, 0.0))
	_set_exact_armor(current_armor + effective)
	if effective > 0.0:
		_accumulate(CHANNEL_ARMOR_GAIN, effective, source_state, event)
		lifetime_stat_resolved.emit(&"armor_granted", effective, source_state, event, self)
		armor_gained.emit(effective)
	if current_armor >= float(CardData.MAXIMUM_ARMOR):
		displayed_armor = CardData.MAXIMUM_ARMOR
	return effective


func apply_damage(amount: int) -> int:
	return roundi(float(apply_damage_exact(float(maxi(amount, 0)))["total"]))


func apply_direct_health_damage(amount: int) -> int:
	return roundi(apply_direct_health_damage_exact(float(maxi(amount, 0))))


func apply_healing(amount: int) -> int:
	return roundi(apply_healing_exact(float(maxi(amount, 0))))


func apply_armor(amount: int) -> int:
	return roundi(apply_armor_exact(float(maxi(amount, 0))))


func finalize_batch_survival() -> void:
	if current_health > 0.0:
		pending_kill_source = null
		pending_kill_event = null
		_ensure_living_health_is_visible()
	else:
		displayed_health = 0


func force_boundary_sync() -> void:
	if current_health <= 0.0:
		displayed_health = 0
	elif current_health >= float(get_max_health()):
		displayed_health = clampi(roundi(current_health), 0, CardData.MAXIMUM_HEALTH)
	else:
		_ensure_living_health_is_visible()
	if current_armor <= 0.0:
		displayed_armor = 0
	elif current_armor >= float(CardData.MAXIMUM_ARMOR):
		displayed_armor = CardData.MAXIMUM_ARMOR


func add_buff_stacks(buff_id: StringName, amount: int = 1) -> int:
	var next_stacks := maxi(get_buff_stacks(buff_id) + amount, 0)
	if next_stacks == 0:
		buff_stacks.erase(buff_id)
	else:
		buff_stacks[buff_id] = next_stacks
	return next_stacks


func get_buff_stacks(buff_id: StringName) -> int:
	return int(buff_stacks.get(buff_id, 0))


func _sync_remaining_cooldown(interval: float = get_action_interval()) -> void:
	_syncing_cooldown = true
	remaining_cooldown = maxf((1.0 - cooldown_progress) * interval, 0.0)
	_syncing_cooldown = false


func _accumulate(channel: StringName, amount: float, source_state: BattleSquadState, event: BattleEffectEvent) -> void:
	var previous := float(fractional_accumulators.get(channel, 0.0))
	var next := previous + amount
	var committed := floori(next + 0.0000001)
	fractional_accumulators[channel] = next - float(committed)
	if event != null:
		event.fractional_channel_snapshots.append({
			"channel": channel,
			"previous_remainder": previous,
			"added_amount": amount,
			"accumulated_amount": next,
			"committed_integer": committed,
			"new_remainder": float(fractional_accumulators[channel]),
		})
	if event != null and event.formula != null:
		event.formula.fractional_remainder = float(fractional_accumulators[channel])
	if committed <= 0:
		return
	match channel:
		CHANNEL_HEALTH_DAMAGE:
			displayed_health = maxi(displayed_health - committed, 0)
			_ensure_living_health_is_visible()
		CHANNEL_ARMOR_DAMAGE:
			displayed_armor = maxi(displayed_armor - committed, 0)
		CHANNEL_HEALING:
			displayed_health = mini(displayed_health + committed, get_max_health())
		CHANNEL_ARMOR_GAIN:
			displayed_armor = mini(displayed_armor + committed, CardData.MAXIMUM_ARMOR)
	integer_settlement_committed.emit({"state": self, "channel": channel, "amount": committed, "source": source_state, "effect_event": event, "remainder": float(fractional_accumulators[channel])})


func record_damage_dealt(action_type: CardData.ActionType, amount: float) -> void:
	var effective := maxf(amount, 0.0)
	if effective <= 0.0:
		return
	battle_damage_dealt += effective
	var action_key := int(action_type)
	battle_damage_dealt_by_action[action_key] = (
		float(battle_damage_dealt_by_action.get(action_key, 0.0)) + effective
	)


func _ensure_living_health_is_visible() -> void:
	# 精确生命可以是 0～1 的小数；仍存活时卡面至少显示 1，避免出现“0 血活着”。
	if current_health > 0.0 and displayed_health <= 0:
		displayed_health = 1


func _set_exact_health(value) -> void:
	_precise_write = true
	current_health = value
	_precise_write = false


func _set_exact_armor(value) -> void:
	_precise_write = true
	current_armor = value
	_precise_write = false


func has_active_content_effect(key: StringName) -> bool:
	var source := get_effect_source()
	return source != null and source.is_available and source.content_effect == key and not is_banished and not has_effective_shadow() and not has_runtime_keyword(&"silenced") and not card_effects_suppressed()


func has_effective_shadow() -> bool:
	return not priority_reduction_forbidden and (moon_shadowed or has_runtime_keyword(&"emblem_shadow"))

func is_emblem_masked(instance_id: StringName) -> bool:
	return is_banished or (not masking_forbidden and not (masked_emblem_sources.get(instance_id, {}) as Dictionary).is_empty())

func get_masked_emblem_bonus(stat: StringName, base_only: bool = false, positive_only: bool = false) -> int:
	if squad_data == null or (not is_banished and masked_emblem_sources.is_empty()): return 0
	var total := 0
	for card: CardData in squad_data.horizontal_cards:
		var owned := squad_data.get_owned_card(card)
		if owned == null: continue
		var indices: Array[int] = []
		for index: int in squad_data.get_visible_emblem_slot_indices(card):
			if is_emblem_masked(StringName(owned.emblem_slots[index].get("instance_id", ""))): indices.append(index)
		total += owned.get_emblem_static_modifier(stat, indices, base_only, positive_only)
	return total
