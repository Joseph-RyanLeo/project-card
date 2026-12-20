class_name SquadData
extends Resource

## 小队的权威数据模型。
## horizontal_cards 决定左右位置，layer_cards 决定遮挡层级，
## two_card_layout 决定双卡间距；显示节点只能据此绘制，不能另存一套顺序。

const OwnedCard = preload("res://scripts/data/owned_card.gd")
const CardSlotLayout = preload("res://scripts/data/card_slot_layout.gd")

enum TwoCardLayout {
	COMPACT,
	EXPANDED,
}

const FIRE_RUNE_ZEAL := 2 # 每枚生效火符文持续提供的热诚
const DARK_RUNE_REINFORCEMENT := 2 # 每枚生效暗符文提供的下一次行动强化
const MAX_CARD_COUNT: int = 3 # 单个小队允许包含的随从卡上限
const SINGLE_UNIT_COUNT: int = 3 # 单卡小队占用的战场单元数
const COMPACT_DOUBLE_UNIT_COUNT: int = 4 # 紧密双卡小队占用的战场单元数
const EXPANDED_DOUBLE_UNIT_COUNT: int = 5 # 展开双卡小队占用的战场单元数
const TRIPLE_UNIT_COUNT: int = 5 # 三卡小队占用的战场单元数
const CARD_WIDTH: int = 99 # 每张完整随从卡保持的固定裸卡宽度
const RUNE_SLOT_CENTER_X: Array[float] = [19.5, 49.5, 79.5] # 三个符文槽相对裸卡左边缘的中心 X
const FORBID_STACKING_KEYWORD: StringName = &"forbid_stacking" # 带此固有关键词的卡只能独立组成单卡小队
const DEFAULT_EQUIPMENT_INDICATOR_POSITION := Vector2(49.5, 68.0) # 无落点数据时，装备指示物默认位于最上层卡牌中心
const UNSPECIFIED_EQUIPMENT_INDICATOR_POSITION := Vector2(-1.0, -1.0) # equip_item未传落点时的内部哨兵值，不代表卡面坐标

@export var horizontal_cards: Array[CardData] = [] # 小队从左到右的卡牌顺序
@export var layer_cards: Array[CardData] = [] # 从最上层到最下层保存，第一项提供卡牌效果
@export var two_card_layout: TwoCardLayout = TwoCardLayout.EXPANDED # 双卡使用紧密或展开吸附布局
var _owned_cards_by_card: Dictionary = {} # CardData引用→本局唯一OwnedCard；显示层仍可沿用CardData
var _helmet: OwnedCard
const DEFAULT_HELMET_POSITION := Vector2(74.0, 68.0) # 独立头盔指示物的默认中心
var _helmet_position := DEFAULT_HELMET_POSITION
var _equipped_item: OwnedCard # 装备位引用同一OwnedCard物品实例；指示物只是它的场上显示形态
var indicator_attachments: Array[Dictionary] = [] # 独立日月星实例、顶牌局部中心与附加顺序，不占装备位
var _equipment_indicator_card_position: Vector2 = DEFAULT_EQUIPMENT_INDICATOR_POSITION # 指示物中心相对小队最上层卡牌左上角的位置


static func from_card(card_data: CardData) -> SquadData:
	# 单卡进入战场时使用的最小合法小队工厂。
	var squad := SquadData.new()
	if card_data != null:
		squad.horizontal_cards.append(card_data)
		squad.layer_cards.append(card_data)
	return squad


static func from_owned_card(owned_card: OwnedCard) -> SquadData:
	var member := owned_card.get_battlefield_card() if owned_card != null else null
	var squad := from_card(member)
	if owned_card != null:
		squad.bind_owned_card(member, owned_card)
	return squad


static func from_cards(
	cards: Array[CardData],
	layout: TwoCardLayout = TwoCardLayout.EXPANDED
) -> SquadData:
	# 测试、预览和批量建队共用的工厂；自动去除 null 与重复引用。
	var squad := SquadData.new()
	for card_data: CardData in cards:
		if card_data != null and not squad.horizontal_cards.has(card_data):
			squad.horizontal_cards.append(card_data)
			squad.layer_cards.append(card_data)
	squad.two_card_layout = layout
	squad._normalize()
	return squad


func duplicate_squad() -> SquadData:
	# 拖拽预览必须修改副本，成功 drop 前不得污染真实三套顺序。
	var copy := SquadData.new()
	copy.horizontal_cards.assign(horizontal_cards)
	copy.layer_cards.assign(layer_cards)
	copy.two_card_layout = two_card_layout
	copy._owned_cards_by_card = _owned_cards_by_card.duplicate()
	copy._equipped_item = _equipped_item
	copy._helmet = _helmet
	copy._helmet_position = _helmet_position
	copy._equipment_indicator_card_position = _equipment_indicator_card_position
	for attachment: Dictionary in indicator_attachments:
		var copied_attachment := attachment.duplicate()
		copied_attachment["indicator"] = (attachment["indicator"] as CelestialIndicator).duplicate_instance()
		copy.indicator_attachments.append(copied_attachment)
	return copy


func has_indicator(kind: int) -> bool:
	for attachment: Dictionary in indicator_attachments:
		if (attachment["indicator"] as CelestialIndicator).kind == kind:
			return true
	return false


func attach_indicator(indicator: CelestialIndicator, card_position: Vector2, order: int) -> bool:
	if indicator == null or not indicator.is_valid() or has_indicator(indicator.kind) or not card_position.is_finite() or order < 0:
		return false
	indicator_attachments.append({"indicator": indicator, "position": card_position, "order": order})
	return true


func detach_indicator(instance_id: StringName) -> bool:
	for index: int in indicator_attachments.size():
		if (indicator_attachments[index]["indicator"] as CelestialIndicator).instance_id == instance_id:
			indicator_attachments.remove_at(index)
			return true
	return false


func merge_indicators_from(other: SquadData) -> void:
	if other == null:
		return
	var combined := indicator_attachments.duplicate()
	for attachment: Dictionary in other.indicator_attachments:
		combined.append(attachment.duplicate())
	combined.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["order"]) < int(b["order"]))
	indicator_attachments.clear()
	for attachment: Dictionary in combined:
		var indicator := attachment["indicator"] as CelestialIndicator
		attach_indicator(indicator, attachment["position"], int(attachment["order"]))


func capture_indicators() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for attachment: Dictionary in indicator_attachments:
		var state := (attachment["indicator"] as CelestialIndicator).capture_state()
		var point: Vector2 = attachment["position"]
		state["position"] = [point.x, point.y]
		state["order"] = int(attachment["order"])
		result.append(state)
	return result


func restore_indicators(entries: Array) -> bool:
	var candidate := SquadData.new()
	for value: Variant in entries:
		if not value is Dictionary:
			return false
		var entry := value as Dictionary
		var point: Variant = entry.get("position")
		if not point is Array or (point as Array).size() != 2:
			return false
		if not candidate.attach_indicator(CelestialIndicator.from_state(entry), Vector2(float(point[0]), float(point[1])), int(entry.get("order", -1))):
			return false
	indicator_attachments.assign(candidate.indicator_attachments)
	return true


func bind_owned_card(card_data: CardData, owned_card: OwnedCard) -> bool:
	if (
		card_data == null
		or owned_card == null
		or (owned_card.card_data != card_data and owned_card.get_battlefield_card() != card_data)
		or not contains(card_data)
	):
		return false
	_owned_cards_by_card[card_data] = owned_card
	return true


func get_owned_card(card_data: CardData) -> OwnedCard:
	return _owned_cards_by_card.get(card_data) as OwnedCard


func replace_owned_card(previous: CardData, replacement: OwnedCard) -> bool:
	var horizontal_index := horizontal_cards.find(previous)
	var layer_index := layer_cards.find(previous)
	var card := replacement.get_battlefield_card()
	if horizontal_index < 0 or layer_index < 0 or card == null:
		return false
	if contains(card):
		replacement.assign_distinct_battlefield_card()
		card = replacement.get_battlefield_card()
	horizontal_cards[horizontal_index] = card
	layer_cards[layer_index] = card
	_owned_cards_by_card.erase(previous)
	return bind_owned_card(card, replacement)


func get_card_data_for_owned_instance(instance_id: StringName) -> CardData:
	for card_data: CardData in horizontal_cards:
		var owned := get_owned_card(card_data)
		if owned != null and owned.instance_id == instance_id:
			return card_data
	return null


func get_action_source_instance() -> OwnedCard:
	return get_owned_card(get_action_source())


func get_vitals_source_instance() -> OwnedCard:
	return get_owned_card(get_vitals_source())


func get_effect_source_instance() -> OwnedCard:
	return get_owned_card(get_effect_source())


func can_equip_item(owned_item: OwnedCard) -> bool:
	return (
		owned_item != null
		and (
			_helmet == null if is_helmet(owned_item) else _equipped_item == null
		)
		and owned_item.is_valid()
		and owned_item.card_data.card_type == CardData.CardType.EQUIPMENT
		and (not owned_item.card_data.has_keyword(&"squad_equipment") or get_card_count() > 1)
	)


func equip_item(
	owned_item: OwnedCard,
	indicator_position: Vector2 = UNSPECIFIED_EQUIPMENT_INDICATOR_POSITION
) -> bool:
	# 装备位只保存收藏物品实例的引用，不生成第二张“装备指示物卡”。
	if not can_equip_item(owned_item) or not indicator_position.is_finite():
		return false
	if is_helmet(owned_item):
		_helmet = owned_item
		if indicator_position != UNSPECIFIED_EQUIPMENT_INDICATOR_POSITION:
			_helmet_position = indicator_position - _get_effect_source_horizontal_offset()
		return true
	_equipped_item = owned_item
	_equipment_indicator_card_position = (
		DEFAULT_EQUIPMENT_INDICATOR_POSITION
		if indicator_position == UNSPECIFIED_EQUIPMENT_INDICATOR_POSITION
		else indicator_position - _get_effect_source_horizontal_offset()
	)
	return true


func get_equipped_item() -> OwnedCard:
	return _equipped_item


static func is_helmet(item: OwnedCard) -> bool:
	return item != null and item.card_data != null and item.card_data.id == &"balin_helmet"


func get_helmet() -> OwnedCard:
	return _helmet


func get_equipped_items() -> Array[OwnedCard]:
	var items: Array[OwnedCard] = []
	if _equipped_item != null: items.append(_equipped_item)
	if _helmet != null: items.append(_helmet)
	return items


func has_equipped_item(item: OwnedCard) -> bool:
	return item != null and item in [_equipped_item, _helmet]


func get_equipment_stat_bonus(stat: StringName, positive_only: bool = false) -> float:
	var total := 0.0
	for item: OwnedCard in get_equipped_items():
		match stat:
			&"base_value": total += item.card_data.equipment_action_delta + item.get_equipment_growth(stat)
			&"max_health":
				var amount := item.card_data.equipment_health_delta + item.get_equipment_growth(stat)
				total += maxf(amount, 0.0) if positive_only else amount
			&"base_armor": total += item.card_data.equipment_armor_delta
			&"zeal": total += item.card_data.equipment_zeal_delta + int(item.progress_by_source.get(OwnedCard.MISSION_ZEAL, 0))
	return total


func get_equipment_zeal_delta() -> int:
	return int(get_equipment_stat_bonus(&"zeal"))


func get_action_source_zeal() -> int:
	var owner := get_action_source_instance()
	return roundi(owner.get_permanent_growth(OwnedCard.STAT_BONUS_ZEAL)) if owner != null else 0


func get_emblem_zeal_delta() -> int:
	return get_visible_status_static_modifier(&"zeal")


func get_visible_status_static_modifier(
	stat: StringName,
	active_wound_ids: Array[StringName] = [],
	filter_wounds_by_active_ids: bool = false,
	positive_only: bool = false
) -> int:
	# 纹章和伤势修正归小队；基础卡面值及永久成长仍由原属性来源卡提供。
	var total := 0
	var visible_wounds := get_visible_wound_slots(true)
	for card_data: CardData in horizontal_cards:
		var owned_card := get_owned_card(card_data)
		if owned_card == null:
			continue
		if stat == &"zeal":
			total += int(owned_card.progress_by_source.get(&"event_potion_zeal", 0))
		total += owned_card.get_emblem_static_modifier(
			stat,
			get_visible_emblem_slot_indices(card_data, true),
			false,
			positive_only
		)
		for wound_slot: Dictionary in visible_wounds:
			if wound_slot.get("card") != card_data:
				continue
			var slot_index := int(wound_slot.get("slot_index", -1))
			if slot_index < 0 or slot_index >= owned_card.wound_slots.size():
				continue
			var injury_id := StringName("%s:wound:%d" % [owned_card.instance_id, slot_index])
			if filter_wounds_by_active_ids and not active_wound_ids.has(injury_id):
				continue
			var amount := owned_card.get_wound_static_modifier(stat, [slot_index])
			total += maxi(amount, 0) if positive_only else amount
	return total


func get_visible_rune_stat_bonus(stat: StringName) -> int:
	# 未揭晓槽返回 -1 断点，不提供属性；元素贴纸仍直接读取其自身元素。
	return sum_rune_stat_bonus(get_visible_rune_slots(), stat)


static func sum_rune_stat_bonus(slots: Array[Dictionary], stat: StringName) -> int:
	var total := 0
	for slot: Dictionary in slots:
		var before := total
		match int(slot.get("element", -1)):
			CardData.ElementType.FIRE:
				if stat == &"zeal": total += FIRE_RUNE_ZEAL
			CardData.ElementType.WATER:
				if stat == &"max_health": total += 2
			CardData.ElementType.WOOD:
				if stat == &"base_armor": total += 3
			CardData.ElementType.LIGHT:
				if stat in [&"max_health", &"base_armor", &"target_priority"]: total += 1
			CardData.ElementType.DARK:
				if stat == &"reinforcement": total += DARK_RUNE_REINFORCEMENT
				elif stat == &"target_priority": total -= 1
		if slot.get("rare") == "王冠": total += 2 * (total - before)
	return total


func get_card_native_stat(member: CardData, stat: StringName) -> float:
	var owner := get_owned_card(member)
	if owner != null:
		return owner.get_base_stat_with_permanent_growth(stat)
	if member != null:
		match stat:
			OwnedCard.STAT_BASE_VALUE: return member.base_value
			OwnedCard.STAT_MAX_HEALTH: return member.max_health
			OwnedCard.STAT_BASE_ARMOR: return member.armor
	return 0.0


func _get_visible_base_emblem_bonus(stat: StringName) -> int:
	var bonus := 0
	for card: CardData in horizontal_cards:
		var owner := get_owned_card(card)
		if owner != null:
			bonus += owner.get_emblem_static_modifier(stat, get_visible_emblem_slot_indices(card, true), true)
	return bonus


func get_display_base_action(member: CardData, growth: float = 0.0, multiplier: float = 1.0, masked_base_emblem_bonus: int = 0) -> int:
	var base := (get_card_native_stat(member, OwnedCard.STAT_BASE_VALUE) + growth) * multiplier
	if member == get_action_source():
		base += _get_visible_base_emblem_bonus(OwnedCard.STAT_BASE_VALUE) - masked_base_emblem_bonus
	return clampi(roundi(base), 0, CardData.MAXIMUM_BASE_VALUE)


func get_display_base_health(member: CardData, rune_bonus: int) -> int:
	if member == get_vitals_source() and _has_visible_wound(&"结晶"): return 1
	return get_unconverted_base_health(member, rune_bonus)


func get_unconverted_base_health(member: CardData, rune_bonus: int, growth: float = 0.0) -> int:
	return clampi(roundi(get_card_native_stat(member, OwnedCard.STAT_MAX_HEALTH) + rune_bonus + growth), 0, CardData.MAXIMUM_HEALTH)


func get_display_base_armor(member: CardData, rune_bonus: int, growth: float = 0.0, masked_base_emblem_bonus: int = 0) -> int:
	var base := get_card_native_stat(member, OwnedCard.STAT_BASE_ARMOR) + rune_bonus + growth
	if member == get_vitals_source():
		base += _get_visible_base_emblem_bonus(OwnedCard.STAT_BASE_ARMOR) - masked_base_emblem_bonus
		if _helmet != null: base += _helmet.card_data.equipment_armor_delta
	return clampi(roundi(base), 0, CardData.MAXIMUM_ARMOR)


func has_rare_runes() -> bool:
	for member: CardData in horizontal_cards:
		var owned := get_owned_card(member)
		if owned != null and not owned.rare_runes.is_empty(): return true
	return false


static func rare_bonus(slots: Array[Dictionary], pattern: RunePatternResult, action: int, equipped: bool, zeal := false) -> int:
	var bonus := 0
	for i: int in pattern.participating_indices:
		match slots[i].rare:
			"锻台":
				if equipped: bonus += 1
			"宝剑":
				if not zeal and action == CardData.ActionType.MELEE: bonus += 1
			"巫帽":
				if not zeal and action == CardData.ActionType.MAGIC: bonus += 3
	return bonus


func _preview_rare_bonus(zeal := false) -> int:
	if not has_rare_runes(): return 0
	var slots := get_visible_rune_slots()
	return rare_bonus(slots, RunePatternRules.identify_slots(slots), get_effective_action_type(), not get_equipped_items().is_empty(), zeal)


func get_preview_action_value() -> int:
	return get_effective_action_base_value() + _preview_rare_bonus() + get_visible_rune_stat_bonus(&"reinforcement")


func get_preview_action_interval() -> float:
	var action_source := get_action_source()
	if action_source == null:
		return -1.0
	var zeal := _preview_rare_bonus(true) + get_action_source_zeal() + get_equipment_zeal_delta() + get_emblem_zeal_delta() + get_visible_rune_stat_bonus(&"zeal")
	return BattleRules.get_action_interval(action_source.cooldown_seconds, zeal)


func get_equipment_indicator_position(item: OwnedCard = null) -> Vector2:
	if is_helmet(item): return _helmet_position + _get_effect_source_horizontal_offset()
	# 对显示、拖拽和存档仍提供小队局部坐标；内部落点跟随当前顶牌移动。
	if _equipped_item == null:
		return DEFAULT_EQUIPMENT_INDICATOR_POSITION
	return _equipment_indicator_card_position + _get_effect_source_horizontal_offset()


func set_equipment_indicator_position(value: Vector2, item: OwnedCard = null) -> bool:
	if is_helmet(item):
		if _helmet != item or not value.is_finite(): return false
		_helmet_position = value - _get_effect_source_horizontal_offset()
		return true
	if _equipped_item == null or not value.is_finite():
		return false
	_equipment_indicator_card_position = value - _get_effect_source_horizontal_offset()
	return true


func _get_effect_source_horizontal_offset() -> Vector2:
	var top_card_index := horizontal_cards.find(get_effect_source())
	var card_x_positions := get_card_x_positions()
	return (
		Vector2(card_x_positions[top_card_index], 0.0)
		if top_card_index >= 0 else Vector2.ZERO
	)


func unequip_item(item: OwnedCard = null) -> OwnedCard:
	if item != null and not has_equipped_item(item): return null
	if is_helmet(item):
		_helmet = null
		_helmet_position = DEFAULT_HELMET_POSITION
		return item
	var returned_item := _equipped_item
	_equipped_item = null
	_equipment_indicator_card_position = DEFAULT_EQUIPMENT_INDICATOR_POSITION
	return returned_item


func return_equipment_for_split() -> OwnedCard:
	indicator_attachments.clear()
	# 拆队不判断装备来自哪一张成员卡；当前规则统一把小队装备退回收藏。
	if _helmet != null: unequip_item(_helmet)
	return unequip_item()


func merge_equipment_from(other_squad: SquadData) -> Array[OwnedCard]:
	merge_indicators_from(other_squad)
	# 收藏容器始终保有这些实例；返回数组只告诉调用者哪些装备已解除绑定。
	var returned_items: Array[OwnedCard] = []
	if other_squad == null:
		return returned_items
	for item: OwnedCard in other_squad.get_equipped_items():
		if can_equip_item(item):
			var local_position := other_squad.get_equipment_indicator_position(item) - other_squad._get_effect_source_horizontal_offset()
			equip_item(item, local_position + _get_effect_source_horizontal_offset())
			continue
		var existing := _helmet if is_helmet(item) else _equipped_item
		if existing != null:
			returned_items.append(existing)
			unequip_item(existing)
		returned_items.append(item)
	return returned_items


func get_effective_action_base_value(
	active_wound_ids: Array[StringName] = [],
	filter_wounds_by_active_ids: bool = false,
	include_visible_greed: bool = true,
	base_multiplier: float = 1.0,
	runtime_permanent_growth: float = 0.0
) -> int:
	var base := get_card_native_stat(get_action_source(), OwnedCard.STAT_BASE_VALUE)
	var visible_greed := false
	for wound_slot: Dictionary in get_visible_wound_slots(true):
		var wound_card := wound_slot.get("card") as CardData
		var wound_owner := get_owned_card(wound_card)
		var slot_index := int(wound_slot.get("slot_index", -1))
		if wound_owner == null or slot_index < 0 or slot_index >= wound_owner.wound_slots.size():
			continue
		if StringName(String(wound_owner.wound_slots[slot_index].get("wound_id", ""))) != &"贪婪":
			continue
		var injury_id := StringName("%s:wound:%d" % [wound_owner.instance_id, slot_index])
		if not filter_wounds_by_active_ids or active_wound_ids.has(injury_id):
			visible_greed = true
			break
	if visible_greed and include_visible_greed:
		return 1
	var owner := get_action_source_instance()
	return clampi(
		roundi(
			(base + runtime_permanent_growth) * base_multiplier
			+ (owner.get_permanent_growth(OwnedCard.STAT_BONUS_VALUE) if owner != null else 0.0)
			+ get_visible_status_static_modifier(
				&"base_value",
				active_wound_ids,
				filter_wounds_by_active_ids
			)
			+ get_equipment_stat_bonus(&"base_value")
			+ get_ironwall_squad_bonus(&"base_value")
			+ (CelestialIndicator.SUN_VALUE if has_indicator(CelestialIndicator.Kind.SUN) else 0)
			+ _get_star_action_value()
		),
		0,
		CardData.MAXIMUM_BASE_VALUE
	)


func _get_star_action_value() -> int:
	for attachment: Dictionary in indicator_attachments:
		var indicator := attachment["indicator"] as CelestialIndicator
		if indicator.kind == CelestialIndicator.Kind.STAR:
			return CelestialIndicator.STAR_VALUE
	return 0


func get_effective_max_health() -> int:
	if _has_visible_wound(&"结晶"): return 1
	var health := get_unconverted_max_health()
	if _has_visible_wound(&"晶体化"):
		health = maxf(health - get_max_health_bonus(true), 1.0)
	if _has_visible_wound(&"业火"): health *= 0.5
	return clampi(roundi(health), 0, CardData.MAXIMUM_HEALTH)


func get_unconverted_max_health() -> float:
	var base := get_card_native_stat(get_vitals_source(), OwnedCard.STAT_MAX_HEALTH)
	return base + get_visible_rune_stat_bonus(&"max_health") + get_max_health_bonus()


func get_max_health_bonus(positive_only: bool = false) -> float:
	var owner := get_vitals_source_instance()
	var growth := owner.get_permanent_growth(OwnedCard.STAT_BONUS_MAX_HEALTH) if owner != null else 0.0
	return (
		get_ironwall_squad_bonus(&"max_health")
		+ get_visible_status_static_modifier(&"max_health", [], false, positive_only)
		+ get_equipment_stat_bonus(&"max_health", positive_only)
		+ (maxf(growth, 0.0) if positive_only else growth)
		+ (CelestialIndicator.SUN_HEALTH if has_indicator(CelestialIndicator.Kind.SUN) else 0)
	)


func get_effective_base_armor() -> int:
	var base := get_card_native_stat(get_vitals_source(), OwnedCard.STAT_BASE_ARMOR)
	var owner := get_vitals_source_instance()
	var crystallized_health := get_crystallization_extra_health()
	return clampi(
		roundi(
			base + get_visible_rune_stat_bonus(&"base_armor")
			+ (owner.get_permanent_growth(OwnedCard.STAT_BONUS_ARMOR) if owner != null else 0.0)
			+ get_visible_status_static_modifier(&"base_armor")
			+ get_equipment_stat_bonus(&"base_armor")
			+ (CelestialIndicator.MOON_ARMOR if has_indicator(CelestialIndicator.Kind.MOON) else 0)
			+ crystallized_health
		),
		0,
		CardData.MAXIMUM_ARMOR
	)


func get_crystallization_extra_health() -> int:
	if _has_visible_wound(&"结晶"):
		var base := get_unconverted_base_health(get_vitals_source(), get_visible_rune_stat_bonus(&"max_health"))
		return maxi(base - 1, 0) + roundi(get_max_health_bonus(true))
	if _has_visible_wound(&"晶体化"):
		return roundi(get_max_health_bonus(true))
	return 0


func _has_visible_wound(wound_id: StringName) -> bool:
	for slot: Dictionary in get_visible_wound_slots(true):
		var card := slot.get("card") as CardData
		var owner := get_owned_card(card)
		var slot_index := int(slot.get("slot_index", -1))
		if owner == null or slot_index < 0 or slot_index >= owner.wound_slots.size():
			continue
		if StringName(String(owner.wound_slots[slot_index].get("wound_id", ""))) == wound_id:
			return true
	return false


func get_effective_action_type() -> CardData.ActionType:
	var owned_card := get_action_source_instance()
	var source := get_action_source()
	if owned_card != null and owned_card.resolved_action_type >= 0:
		return owned_card.resolved_action_type as CardData.ActionType
	return source.action_type if source != null else CardData.ActionType.MELEE


func is_valid() -> bool:
	# 合法小队要求两套顺序包含完全相同且互不重复的卡牌。
	if horizontal_cards.is_empty() or horizontal_cards.size() > MAX_CARD_COUNT:
		return false
	if horizontal_cards.size() != layer_cards.size():
		return false
	for card_data: CardData in horizontal_cards:
		if card_data == null or horizontal_cards.count(card_data) != 1:
			return false
		if layer_cards.count(card_data) != 1:
			return false
	if (
		_equipped_item != null
		and (
			not _equipped_item.is_valid()
			or _equipped_item.card_data.card_type != CardData.CardType.EQUIPMENT
			or not _equipment_indicator_card_position.is_finite()
		)
	):
		return false
	if _helmet != null and (not _helmet.is_valid() or not is_helmet(_helmet) or not _helmet_position.is_finite()):
		return false
	if horizontal_cards.size() > 1 and contains_stacking_forbidden_card():
		return false
	return true


func get_card_count() -> int:
	return horizontal_cards.size()


func contains(card_data: CardData) -> bool:
	return horizontal_cards.has(card_data)


func contains_stacking_forbidden_card() -> bool:
	for card_data: CardData in horizontal_cards:
		if card_data != null and card_data.has_keyword(FORBID_STACKING_KEYWORD):
			return true
	return false


func get_unit_count() -> int:
	# 战场容量只认数据布局，不读取节点实际像素宽度。
	match horizontal_cards.size():
		1:
			return SINGLE_UNIT_COUNT
		2:
			return (
				COMPACT_DOUBLE_UNIT_COUNT
				if two_card_layout == TwoCardLayout.COMPACT
				else EXPANDED_DOUBLE_UNIT_COUNT
			)
		3:
			return TRIPLE_UNIT_COUNT
		_:
			return 0


func get_display_width() -> int:
	# 真实显示宽度由卡宽与固定重叠推导，牌型标签不参与尺寸。
	match horizontal_cards.size():
		1:
			return CARD_WIDTH
		2:
			return 129 if two_card_layout == TwoCardLayout.COMPACT else 159
		3:
			return 159
		_:
			return 0


func get_card_x_positions() -> Array[float]:
	# 返回每张完整 99px 卡牌左边缘；重叠只由这些 X 差值形成。
	var positions: Array[float] = []
	match horizontal_cards.size():
		1:
			positions.assign([0.0])
		2:
			positions.assign(
				[0.0, 30.0]
				if two_card_layout == TwoCardLayout.COMPACT
				else [0.0, 60.0]
			)
		3:
			positions.assign([0.0, 30.0, 60.0])
	return positions


func covered_rune_indices(owned: OwnedCard) -> Array:
	var member := get_card_data_for_owned_instance(owned.instance_id)
	if member == null or horizontal_cards.size() < 2: return []
	var covered := range(member.runes.size())
	for slot: Dictionary in get_visible_rune_slots():
		if slot.card == member: covered.erase(slot.rune_index)
	return covered


func get_visible_rune_counts() -> Array[int]:
	var counts: Array[int] = []
	counts.resize(horizontal_cards.size())
	counts.fill(0)
	for slot: Dictionary in get_visible_rune_slots():
		var card_index := int(slot["card_index"])
		counts[card_index] += 1
	return counts


func get_visible_rune_slots() -> Array[Dictionary]:
	# 输出的不只是数量，还包括卡牌、槽位和画面中心，保证牌型与高亮
	# 使用同一份从左到右的可见符文事实。
	var visible_slots: Array[Dictionary] = []
	var x_positions := get_card_x_positions()
	for card_index: int in horizontal_cards.size():
		var card_data := horizontal_cards[card_index]
		var card_layer_index := layer_cards.find(card_data)
		if card_layer_index < 0:
			continue
		var owned := get_owned_card(card_data)
		var rune_count := mini(card_data.runes.size(), RUNE_SLOT_CENTER_X.size())
		for rune_index: int in rune_count:
			var world_center_x := (
				x_positions[card_index] + RUNE_SLOT_CENTER_X[rune_index]
			)
			if card_layer_index > 0 and _is_card_center_covered_by_upper_layer(world_center_x, card_layer_index, x_positions):
				continue
			var sticker: Dictionary = owned.rune_stickers[rune_index] if owned != null and rune_index < owned.rune_stickers.size() else {}
			var is_known := owned == null or (rune_index < owned.rune_revealed.size() and owned.rune_revealed[rune_index]) or not sticker.is_empty()
			visible_slots.append({
				"card": card_data,
				"card_index": card_index,
				"rune_index": rune_index,
				"element": (owned.get_effective_rune(rune_index) if owned != null else card_data.runes[rune_index]) if is_known else -1,
				"hidden": not is_known,
				"rare": owned.active_rare_name(rune_index) if owned != null else "",
				"sticker_id": sticker.get("emblem_id", &""),
				"world_center_x": world_center_x,
			})

	if horizontal_cards.size() <= 1: return visible_slots
	# 水平顺序只能确定卡牌的左、中、右位置；这里再按每个真实可见
	# 槽位的画面中心排序，才得到玩家实际看到的从左到右符文序列。
	visible_slots.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
		return float(left["world_center_x"]) < float(right["world_center_x"])
	)
	return visible_slots


func get_visible_wound_slots(occupied_only: bool = false) -> Array[Dictionary]:
	# 属性查询只需已安装状态；默认保留空槽供卡面和拖放使用。
	# 使用贴纸中心判定遮挡，并沿用OwnedCard伤势数组的storage_index。
	var visible_slots: Array[Dictionary] = []
	var x_positions := get_card_x_positions()
	for card_data: CardData in horizontal_cards:
		var owner := get_owned_card(card_data)
		if occupied_only and (owner == null or owner.wound_slots.all(func(slot: Dictionary) -> bool: return slot.is_empty())):
			continue
		var horizontal_index := horizontal_cards.find(card_data)
		var layer_index := layer_cards.find(card_data)
		if horizontal_index < 0 or layer_index < 0:
			continue
		for definition: Dictionary in CardSlotLayout.get_slot_definitions(card_data, get_owned_card(card_data)):
			if int(definition.get("kind", -1)) != CardSlotLayout.Kind.WOUND:
				continue
			var slot_index := int(definition.get("storage_index", -1))
			if occupied_only and (slot_index < 0 or slot_index >= owner.wound_slots.size() or owner.wound_slots[slot_index].is_empty()):
				continue
			var position := definition.get("position", Vector2.ZERO) as Vector2
			var marker_center_x := x_positions[horizontal_index] + position.x + 7.0
			if _is_card_center_covered_by_upper_layer(marker_center_x, layer_index, x_positions):
				continue
			visible_slots.append({
				"card": card_data,
				"slot_index": slot_index,
				"world_center_x": marker_center_x,
			})
	return visible_slots


func get_visible_emblem_slot_indices(card_data: CardData, occupied_only: bool = false) -> Array[int]:
	# 属性只读取该小队实际属性来源卡上、未被上层卡遮住的纹章槽。
	var visible_indices: Array[int] = []
	if card_data == null or not contains(card_data):
		return visible_indices
	var owner := get_owned_card(card_data)
	if occupied_only and (owner == null or owner.emblem_slots.all(func(slot: Dictionary) -> bool: return slot.is_empty())):
		return visible_indices
	var x_positions := get_card_x_positions()
	var horizontal_index := horizontal_cards.find(card_data)
	var layer_index := layer_cards.find(card_data)
	if horizontal_index < 0 or layer_index < 0:
		return visible_indices
	for definition: Dictionary in CardSlotLayout.get_slot_definitions(card_data, get_owned_card(card_data)):
		if int(definition.get("kind", -1)) != CardSlotLayout.Kind.EMBLEM:
			continue
		var slot_index := int(definition.get("storage_index", -1))
		if occupied_only and (slot_index < 0 or slot_index >= owner.emblem_slots.size() or owner.emblem_slots[slot_index].is_empty()):
			continue
		var position := definition.get("position", Vector2.ZERO) as Vector2
		var marker_center_x := x_positions[horizontal_index] + position.x + 7.0
		if not _is_card_center_covered_by_upper_layer(marker_center_x, layer_index, x_positions):
			visible_indices.append(slot_index)
	return visible_indices


func get_visible_runes() -> Array[CardData.ElementType]:
	return get_rune_pattern_result().visible_runes


func get_rune_pattern_result() -> RunePatternResult:
	# SquadData 负责提供真实序列，独立规则类只负责纯识别。
	return RunePatternRules.identify_slots(get_visible_rune_slots())


func _is_card_center_covered_by_upper_layer(
	world_center_x: float,
	card_layer_index: int,
	x_positions: Array[float]
) -> bool:
	# layer_cards 从最上层到最下层保存，所以当前卡之前的每一张卡
	# 都可能遮住它。槽位中心落入上层卡面的水平范围时，视为被遮挡。
	for upper_layer_index: int in card_layer_index:
		var upper_card := layer_cards[upper_layer_index]
		var upper_horizontal_index := horizontal_cards.find(upper_card)
		if upper_horizontal_index < 0:
			continue
		var upper_left_x := x_positions[upper_horizontal_index]
		if (
			world_center_x > upper_left_x
			and world_center_x < upper_left_x + CARD_WIDTH
		):
			return true
	return false


func can_accept_external_card_at(horizontal_index: int) -> bool:
	# 容量允许不代表布局一定合法；展开双卡只接受第三张中插。
	if horizontal_cards.size() >= MAX_CARD_COUNT:
		return false
	if (
		horizontal_cards.size() == 2
		and two_card_layout == TwoCardLayout.EXPANDED
	):
		# 展开双卡已占五单元，只能把第三张卡插入两卡之间形成
		# 1+3+1；插到两侧会形成一张完全被遮住的 2+3+0。
		return clampi(horizontal_index, 0, horizontal_cards.size()) == 1
	return true


func can_accept_card_at(card_data: CardData, horizontal_index: int) -> bool:
	# “无法堆叠”是卡牌固有规则：无论它作为来牌还是已在目标小队中，
	# 都不能与另一张牌形成小队，也不依赖战斗中的效果是否被沉默。
	if card_data == null or contains(card_data):
		return false
	if horizontal_cards.is_empty():
		return can_accept_external_card_at(horizontal_index)
	if card_data.has_keyword(FORBID_STACKING_KEYWORD):
		return false
	if contains_stacking_forbidden_card():
		return false
	return can_accept_external_card_at(horizontal_index)


func get_action_source() -> CardData:
	# 最左卡提供小队行动类型与行动值。
	return horizontal_cards[0] if not horizontal_cards.is_empty() else null


func get_vitals_source() -> CardData:
	# 最右卡提供小队生命和护甲。
	return horizontal_cards[-1] if not horizontal_cards.is_empty() else null


func get_effect_source() -> CardData:
	# 最上层卡提供效果文字，也是新卡默认置顶的语义来源。
	return layer_cards[0] if not layer_cards.is_empty() else null


func insert_card(
	card_data: CardData,
	horizontal_index: int,
	layout: TwoCardLayout = TwoCardLayout.EXPANDED
) -> bool:
	# 成功插入同时更新水平顺序、层级顺序和双卡布局。
	if (
		card_data == null
		or contains(card_data)
		or not can_accept_card_at(card_data, horizontal_index)
	):
		return false

	var old_count := horizontal_cards.size()
	horizontal_cards.insert(
		clampi(horizontal_index, 0, horizontal_cards.size()),
		card_data
	)
	layer_cards.push_front(card_data)
	if old_count == 1:
		two_card_layout = layout
	elif horizontal_cards.size() == 3:
		two_card_layout = TwoCardLayout.EXPANDED
	_ensure_three_card_visibility()
	return true


func merge_compact_double_with_single(
	single_squad: SquadData,
	single_on_left: bool
) -> SquadData:
	# 整队合并保留双卡原本的水平顺序和完整层级顺序。目标单卡只按
	# 落点方向接到左/右侧，并始终放到层级末尾，不能夺走原顶牌的效果来源。
	if (
		get_card_count() != 2
		or two_card_layout != TwoCardLayout.COMPACT
		or get_visible_runes().size() != COMPACT_DOUBLE_UNIT_COUNT
		or single_squad == null
		or single_squad.get_card_count() != 1
		or contains_stacking_forbidden_card()
		or single_squad.contains_stacking_forbidden_card()
	):
		return null
	var single_card := single_squad.horizontal_cards[0]
	if single_card == null or contains(single_card):
		return null

	var result := duplicate_squad()
	if single_on_left:
		result.horizontal_cards.push_front(single_card)
	else:
		result.horizontal_cards.append(single_card)
	result.layer_cards.append(single_card)
	var single_owned_card := single_squad.get_owned_card(single_card)
	if single_owned_card != null:
		result.bind_owned_card(single_card, single_owned_card)
	result.two_card_layout = TwoCardLayout.EXPANDED
	result.merge_equipment_from(single_squad)
	result._normalize()
	return result if result.is_valid() else null


func remove_card(card_data: CardData) -> bool:
	# 三卡拆出后的双卡间距由被移除的水平位置决定，不能只看剩余数量。
	if not contains(card_data):
		return false

	var old_count := horizontal_cards.size()
	var removed_horizontal_index := horizontal_cards.find(card_data)
	horizontal_cards.erase(card_data)
	layer_cards.erase(card_data)
	_owned_cards_by_card.erase(card_data)
	if old_count == 3 and horizontal_cards.size() == 2:
		two_card_layout = (
			TwoCardLayout.EXPANDED
			if removed_horizontal_index == 1
			else TwoCardLayout.COMPACT
		)
	_normalize()
	return true


func move_card_horizontally(card_data: CardData, horizontal_index: int) -> bool:
	# 水平重排同时置顶，符合玩家拖动并重新放回小队的交互结果。
	var old_index := horizontal_cards.find(card_data)
	if old_index < 0:
		return false
	horizontal_cards.remove_at(old_index)
	horizontal_cards.insert(
		clampi(horizontal_index, 0, horizontal_cards.size()),
		card_data
	)
	bring_card_to_top(card_data)
	return true


func bring_card_to_top(card_data: CardData) -> bool:
	if not layer_cards.has(card_data):
		return false
	layer_cards.erase(card_data)
	layer_cards.push_front(card_data)
	_ensure_three_card_visibility()
	return true


func _normalize() -> void:
	# 修复工厂或删除后的两套顺序一致性；不改变合法卡牌的相对顺序。
	for index: int in range(layer_cards.size() - 1, -1, -1):
		if not horizontal_cards.has(layer_cards[index]):
			layer_cards.remove_at(index)
	for card_data: CardData in horizontal_cards:
		if not layer_cards.has(card_data):
			layer_cards.append(card_data)
	for mapped_card: Variant in _owned_cards_by_card.keys():
		if not horizontal_cards.has(mapped_card):
			_owned_cards_by_card.erase(mapped_card)
	if horizontal_cards.size() != 2:
		two_card_layout = TwoCardLayout.EXPANDED
	_ensure_three_card_visibility()


func _ensure_three_card_visibility() -> void:
	if horizontal_cards.size() != 3 or layer_cards.size() != 3:
		return
	var middle_card := horizontal_cards[1]
	# 三卡固定为 X=[0,30,60]。如果中卡位于最下层，而左右两卡都在
	# 它上方，两侧卡牌会合起来把中卡完整遮住。任意卡仍可成为最上层；
	# 只在侧边卡置顶时，把中卡放到第二层，确保三张卡都至少露出一段。
	if layer_cards[0] != middle_card and layer_cards[1] != middle_card:
		layer_cards.erase(middle_card)
		layer_cards.insert(1, middle_card)


func get_ironwall_squad_bonus(stat: StringName) -> int:
	if get_card_count() < 2: return 0
	var result := 0
	for card: CardData in horizontal_cards:
		if card.content_effect == &"formation_infantry": result += 1
	if _equipped_item != null and _equipped_item.card_data.content_effect == &"officer_badge": result += 2 if stat == &"base_value" else 3
	return result
