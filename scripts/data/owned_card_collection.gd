class_name OwnedCardCollection
extends RefCounted

## 本局收藏的唯一实例容器。
## 所有增删与快照恢复都通过实例 ID 对齐，因此同名、同定义的多张卡仍彼此独立。

const INSTANCE_ID_PREFIX: String = "run_card_"
const OwnedCard = preload("res://scripts/data/owned_card.gd")

signal card_removing(owned: OwnedCard)

var acquired_discoveries: Dictionary = {} # 随本局快照回滚，保留已卖出卡的真实获得记录
var acquisition_context: Dictionary = {}
var enabled_acquisition_packs: Array = [] # 空数组沿用独立测试／旧档；D3新局按冻结卡包过滤获得时普通赠卡
var recruiting_hero: String = ""
var exclude_resource_related_cards := false
var exclude_spell_cards := false

signal card_removed(instance_id: StringName)

var _cards: Array[OwnedCard] = []
var _next_instance_sequence: int = 1
var _equipment_growth: Dictionary = {}


func set_run_equipment_growth(action: int, health: int) -> void:
	# Dictionary按引用传递，现有装备与后续入库的装备读取同一份本局加成。
	_equipment_growth[OwnedCard.STAT_BASE_VALUE] = action
	_equipment_growth[OwnedCard.STAT_MAX_HEALTH] = health


func create_card(card_data: CardData, instance_rng: RandomNumberGenerator = null, reserved_cards: Array[CardData] = [], pack_appearance: bool = false, source: Dictionary = {}, allow_resource_debug: bool = false) -> OwnedCard:
	if card_data == null or (exclude_resource_related_cards and not allow_resource_debug and card_data.references_resource_rules()):
		return null
	if exclude_spell_cards and card_data.card_type == CardData.CardType.SPELL: return null
	var owned_card := OwnedCard.new()
	owned_card.initialize(
		card_data,
		_take_next_instance_id(),
		_cards.size(),
		instance_rng
	)
	owned_card.roll_rare_runes(instance_rng)
	owned_card.acquisition_source = (source if not source.is_empty() else acquisition_context).duplicate(true)
	owned_card.recruited_by = recruiting_hero
	_bind_equipment_growth(owned_card)
	_assign_member_identity(owned_card, _cards)
	if pack_appearance: owned_card.roll_pack_appearance(instance_rng)
	_cards.append(owned_card)
	if not card_data.is_derived or card_data.card_type == CardData.CardType.RESOURCE:
		acquired_discoveries[String(card_data.id)] = "resources" if card_data.card_type == CardData.CardType.RESOURCE else "cards"
	_grant_acquisition_cards(owned_card, instance_rng, reserved_cards)
	return owned_card


func create_temporary_equipment(definition: CardData, state: Dictionary) -> OwnedCard:
	if definition == null or definition.card_type != CardData.CardType.EQUIPMENT: return null
	var copy := OwnedCard.new()
	copy.initialize(definition, _take_next_instance_id(), _cards.size())
	copy.permanent_growth = state.temporary_equipment_growth.duplicate(true)
	copy.equipment_durability = int(state.temporary_equipment_durability)
	copy.progress_by_source = state.temporary_equipment_progress.duplicate(true)
	copy.progress_by_source[OwnedCard.TEMPORARY_EQUIPMENT] = 1
	return copy if add_existing(copy) else null


func add_existing(owned_card: OwnedCard) -> bool:
	if (
		owned_card == null
		or not owned_card.is_valid()
		or get_by_instance_id(owned_card.instance_id) != null
	):
		return false
	_assign_member_identity(owned_card, _cards)
	_cards.append(owned_card)
	_bind_equipment_growth(owned_card)
	_next_instance_sequence = maxi(
		_next_instance_sequence,
		_extract_sequence(owned_card.instance_id) + 1
	)
	return true


func get_cards() -> Array[OwnedCard]:
	var result: Array[OwnedCard] = []
	result.assign(_cards)
	return result


func size() -> int:
	return _cards.size()


func remove_by_instance_id(instance_id: StringName) -> OwnedCard:
	for card_index: int in _cards.size():
		if _cards[card_index].instance_id != instance_id:
			continue
		var removed := _cards[card_index]
		card_removing.emit(removed)
		_cards.remove_at(card_index)
		card_removed.emit(instance_id)
		for companion: OwnedCard in get_cards():
			if companion.companion_source_id == instance_id: remove_by_instance_id(companion.instance_id)
		return removed
	return null


func get_by_instance_id(instance_id: StringName) -> OwnedCard:
	for owned_card: OwnedCard in _cards:
		if owned_card.instance_id == instance_id:
			return owned_card
	return null


func find_first_by_definition(
	card_data: CardData,
	excluded_instance_ids: Dictionary = {}
) -> OwnedCard:
	for owned_card: OwnedCard in _cards:
		if (
			owned_card.card_data == card_data
			and not excluded_instance_ids.has(owned_card.instance_id)
		):
			return owned_card
	return null


func capture_state() -> Dictionary:
	var card_states: Array[Dictionary] = []
	for owned_card: OwnedCard in _cards:
		card_states.append(owned_card.capture_state())
	return {
		"acquired_discoveries": acquired_discoveries.duplicate(true),
		"next_instance_sequence": _next_instance_sequence,
		"cards": card_states,
	}


func restore_state(snapshot: Dictionary) -> bool:
	var snapshot_cards := snapshot.get("cards", []) as Array
	var current_by_id: Dictionary = {}
	for owned_card: OwnedCard in _cards:
		current_by_id[owned_card.instance_id] = owned_card
	var restored_cards: Array[OwnedCard] = []
	var seen_ids: Dictionary = {}
	for value: Variant in snapshot_cards:
		if not value is Dictionary:
			return false
		var card_state := value as Dictionary
		var instance_id := card_state.get("instance_id", &"") as StringName
		if instance_id.is_empty() or seen_ids.has(instance_id):
			return false
		var owned_card := current_by_id.get(instance_id) as OwnedCard
		if owned_card == null:
			owned_card = card_state.get("owned_card_ref") as OwnedCard
		if owned_card == null:
			owned_card = OwnedCard.new()
			if not owned_card.restore_state(card_state):
				return false
		elif not owned_card.restore_state(card_state):
			return false
		if owned_card == null:
			return false
		_bind_equipment_growth(owned_card)
		_assign_member_identity(owned_card, restored_cards)
		restored_cards.append(owned_card)
		seen_ids[instance_id] = true
	acquired_discoveries = (snapshot.get("acquired_discoveries", {}) as Dictionary).duplicate(true)
	_cards.assign(restored_cards)
	_next_instance_sequence = maxi(int(snapshot.get("next_instance_sequence", 1)), 1)
	return true


func _bind_equipment_growth(owned_card: OwnedCard) -> void:
	if owned_card.card_data.card_type == CardData.CardType.EQUIPMENT:
		owned_card.run_equipment_growth = _equipment_growth


func _take_next_instance_id() -> StringName:
	var result := StringName("%s%06d" % [INSTANCE_ID_PREFIX, _next_instance_sequence])
	_next_instance_sequence += 1
	while get_by_instance_id(result) != null:
		result = StringName("%s%06d" % [INSTANCE_ID_PREFIX, _next_instance_sequence])
		_next_instance_sequence += 1
	return result


func _extract_sequence(instance_id: StringName) -> int:
	var text := String(instance_id)
	if not text.begins_with(INSTANCE_ID_PREFIX):
		return 0
	return int(text.trim_prefix(INSTANCE_ID_PREFIX))


func _assign_member_identity(owned_card: OwnedCard, existing_cards: Array[OwnedCard]) -> void:
	# 队列/层级以资源引用定位队员，同名实例出现引用冲突时才复制只读定义。
	# 共享card_data和所有可变实例状态保持原归属，读档同样经过此入口。
	for existing: OwnedCard in existing_cards:
		if existing.get_battlefield_card() == owned_card.get_battlefield_card():
			owned_card.assign_distinct_battlefield_card()
			return


func _grant_acquisition_cards(owned: OwnedCard, rng: RandomNumberGenerator, reserved_cards: Array[CardData]) -> void:
	if owned.card_data.content_effect == &"augustus_ironwall":
		for id: String in ["skirmish_formation", "rally_formation"]:
			var companion := create_card(load("res://resources/cards/%s.tres" % id), rng)
			companion.companion_source_id = owned.instance_id
			companion.acquisition_source = {"kind": "card_effect", "card_id": String(owned.card_data.id), "name": owned.card_data.display_name}
	elif owned.card_data.content_effect == &"gunsmith_master":
		var candidates: Array[CardData] = []
		var selector := OrdinaryShopService.new()
		var held_counts := selector.count_owned_cards(_cards)
		# 同包／同批次已经选定但尚未创建的物品，也不能被获得时赠卡提前重复发放。
		for reserved: CardData in reserved_cards:
			held_counts[reserved.id] = int(held_counts.get(reserved.id, 0)) + 1
		var filenames := ResourceLoader.list_directory("res://resources/cards")
		filenames.sort()
		for filename: String in filenames:
			if filename.get_extension() != "tres": continue
			var card := load("res://resources/cards/" + filename) as CardData
			if card == null or not card.is_available or card.is_derived or card.get_effective_faction() == CardFaction.Id.LABYRINTH: continue
			if not enabled_acquisition_packs.is_empty() and not enabled_acquisition_packs.has(String(card.pack_id)): continue
			if exclude_resource_related_cards and card.references_resource_rules(): continue
			if card.is_unique_while_owned() and held_counts.has(card.id): continue
			if card.card_type == CardData.CardType.EQUIPMENT and card.equipment_type == CardData.EquipmentType.RANGED_WEAPON and card.rarity <= CardData.Rarity.II: candidates.append(card)
		if candidates.is_empty(): return
		var source := rng
		if source == null:
			source = RandomNumberGenerator.new()
			source.randomize()
		selector.load_config()
		var granted := create_card(selector.draw_card_candidate(candidates, source, held_counts), source)
		if granted != null: granted.acquisition_source = {"kind": "card_effect", "card_id": String(owned.card_data.id), "name": owned.card_data.display_name}
