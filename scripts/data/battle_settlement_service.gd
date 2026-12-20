class_name BattleSettlementService
extends RefCounted

## 正常战后唯一写回入口。
## 顺序固定为：检查重复与记录合法性 → 恢复战前收藏 → 应用全部变化 →
## 登记整场已提交。任一步失败都会回滚本次事务，不能留下半份奖励。

const OwnedCard = preload("res://scripts/data/owned_card.gd")
const OwnedCardCollection = preload("res://scripts/data/owned_card_collection.gd")
const BattlePreparationSnapshot = preload("res://scripts/data/battle_preparation_snapshot.gd")
const RunRewardState = preload("res://scripts/data/run_reward_state.gd")
const RunSettlementJournal = preload("res://scripts/data/run_settlement_journal.gd")
const BattlePermanentGrowthLedger = preload("res://scripts/battle/battle_permanent_growth_ledger.gd")
const BattleRunRewardLedger = preload("res://scripts/battle/battle_run_reward_ledger.gd")
const BattleOwnedCardChangeLedger = preload("res://scripts/battle/battle_owned_card_change_ledger.gd")
const BattleSquadState = preload("res://scripts/battle/battle_squad_state.gd")
const ResourceBoardState = preload("res://scripts/data/resource_board_state.gd")

const STATUS_COMMITTED: StringName = &"committed"
const STATUS_ALREADY_COMMITTED: StringName = &"already_committed"
const STATUS_FAILED: StringName = &"failed"


func settle(
	snapshot: BattlePreparationSnapshot,
	growth_entries: Array[Dictionary],
	reward_entries: Array[Dictionary],
	owned_collection: OwnedCardCollection,
	reward_state: RunRewardState,
	journal: RunSettlementJournal,
	owned_change_entries: Array[Dictionary] = [],
	card_registry: Dictionary = {},
	resource_board_state: ResourceBoardState = null,
	random_card_resolver: Callable = Callable(),
	card_statistics: Dictionary = {}
) -> Dictionary:
	if (
		snapshot == null
		or snapshot.is_empty()
		or owned_collection == null
		or reward_state == null
		or journal == null
	):
		return _failure("missing_settlement_context")
	var battle_id := snapshot.battle_instance_id
	if journal.is_committed(battle_id):
		return {
			"success": true,
			"status": STATUS_ALREADY_COMMITTED,
			"battle_instance_id": battle_id,
			"growth_applied": 0,
			"owned_changes_applied": 0,
			"wounds_healed": 0,
			"emblem_progress_added": 0,
			"temporary_progress_skipped": 0,
			"spell_durability_spent": 0,
			"spent_spells_removed": 0,
			"gold_added": 0,
			"random_card_requests_queued": 0,
			"emblem_instances_queued": 0,
			"resource_cards_awarded": 0,
		}
	if resource_board_state != null:
		var snap_deployments := snapshot.get_resource_board_state().get("deployments", {}) as Dictionary
		for instance_id_value: Variant in (snap_deployments.get("player", {}) as Dictionary).keys():
			if resource_board_state.is_level_resource("player", String(instance_id_value)):
				continue
			var deployed := owned_collection.get_by_instance_id(StringName(String(instance_id_value)))
			if deployed == null or deployed.card_data == null or deployed.card_data.card_type != CardData.CardType.RESOURCE:
				return _failure("missing_deployed_resource", battle_id)
	var validation := _validate_entries(
		battle_id,
		growth_entries,
		reward_entries,
		owned_change_entries,
		owned_collection
	)
	if not bool(validation.get("success", false)):
		return validation
	if not snapshot.restore_collection(owned_collection):
		return _failure("snapshot_restore_failed", battle_id)

	var rollback_collection := owned_collection.capture_state()
	var expiring_equipment: Array[StringName] = []
	for item: OwnedCard in owned_collection.get_cards():
		if item.is_temporary_equipment(): expiring_equipment.append(item.instance_id)
	var rollback_rewards := reward_state.capture_state()
	var rollback_resource_board := resource_board_state.capture_state() if resource_board_state != null else {}
	var growth_applied := 0
	var owned_changes_applied := 0
	var equipment_consumed := 0
	var emblem_progress_added := 0
	var temporary_progress_skipped := 0
	var spell_durability_spent := 0
	var spent_spells_removed := 0
	var gold_added := 0
	var random_requests_queued := 0
	var emblem_instances_queued := 0
	var resource_cards_awarded := 0
	# 先累加再消耗法术，耗尽回调冻结的实例才包含本场战绩；重入在journal检查处返回。
	for id: String in card_statistics:
		var owned := owned_collection.get_by_instance_id(StringName(id))
		if owned == null: continue
		for key: String in card_statistics[id]:
			owned.lifetime_stats[key] = float(owned.lifetime_stats.get(key, 0)) + float(card_statistics[id][key])
	for entry: Dictionary in growth_entries:
		if int(entry.get("side", -1)) != BattleSquadState.Side.PLAYER:
			continue
		var instance_id := entry.get("owned_card_instance_id", &"") as StringName
		if instance_id.is_empty():
			# 战斗召唤物没有收藏实例，设计上战后消失；其“永久”成长不能凭空进入收藏。
			continue
		var owned_card := owned_collection.get_by_instance_id(instance_id)
		var growth_stat := entry.get("stat", &"") as StringName
		var growth_applied_success := false
		if owned_card != null and growth_stat == BattlePermanentGrowthLedger.STAT_CRYSTALLIZATION_HEALTH_LOSS:
			# 账本记生命变化（-1），OwnedCard保存累计损失量（+1）。
			growth_applied_success = owned_card.apply_crystallization_health_loss(-roundi(float(entry.get("amount", 0.0))))
		elif owned_card != null:
			growth_applied_success = owned_card.apply_permanent_growth(
				_map_growth_stat(growth_stat),
				float(entry.get("amount", 0.0))
			)
		if not growth_applied_success:
			_restore_transaction(owned_collection, rollback_collection, reward_state, rollback_rewards)
			return _failure("growth_apply_failed", battle_id)
		growth_applied += 1
	for entry: Dictionary in owned_change_entries:
		if int(entry.get("side", -1)) != BattleSquadState.Side.PLAYER:
			continue
		if entry.get("kind") in [
			BattleOwnedCardChangeLedger.KIND_CONSUME_EQUIPMENT,
			BattleOwnedCardChangeLedger.KIND_DESTROY_CARD,
			BattleOwnedCardChangeLedger.KIND_HEAL_RANDOM_SQUAD_WOUND,
		]:
			continue
		var change_result := _apply_owned_change(entry, owned_collection)
		if not bool(change_result.get("success", false)):
			_restore_transaction(owned_collection, rollback_collection, reward_state, rollback_rewards)
			return _failure("owned_change_apply_failed", battle_id)
		owned_changes_applied += int(change_result.get("applied", 0))
		emblem_progress_added += int(change_result.get("progress_added", 0))
		temporary_progress_skipped += int(change_result.get("temporary_progress_skipped", 0))
	var wounds_healed := 0
	for entry: Dictionary in owned_change_entries:
		if (
			int(entry.get("side", -1)) != BattleSquadState.Side.PLAYER
			or entry.get("kind") != BattleOwnedCardChangeLedger.KIND_HEAL_RANDOM_SQUAD_WOUND
		):
			continue
		var heal_result := _apply_random_squad_wound_heal(entry, owned_collection)
		if not bool(heal_result.get("success", false)):
			_restore_transaction(owned_collection, rollback_collection, reward_state, rollback_rewards)
			return _failure("wound_heal_apply_failed", battle_id)
		wounds_healed += int(heal_result.get("healed", 0))
	for spell_instance_id: StringName in snapshot.get_prepared_spell_instance_ids():
		var owned_spell := owned_collection.get_by_instance_id(spell_instance_id)
		if (
			owned_spell == null
			or owned_spell.card_data.card_type != CardData.CardType.SPELL
			or owned_spell.spell_durability <= 0
		):
			_restore_transaction(owned_collection, rollback_collection, reward_state, rollback_rewards)
			return _failure("spell_durability_apply_failed", battle_id)
		if owned_spell.card_data.spell_durability_unlimited:
			continue
		owned_spell.spell_durability -= 1
		spell_durability_spent += 1
		if owned_spell.spell_durability == 0:
			owned_collection.remove_by_instance_id(spell_instance_id)
			spent_spells_removed += 1
	for entry: Dictionary in reward_entries:
		if entry.get("kind") == BattleRunRewardLedger.KIND_MINING_COUNT:
			reward_state.mining_totals[int(entry.side)] += int(entry.amount)
			continue
		if entry.get("kind") == BattleRunRewardLedger.KIND_PLAYER_THEFT:
			gold_added += reward_state.apply_gold_delta(-int(entry.amount))
			continue
		if entry.get("kind") == BattleRunRewardLedger.KIND_PLAYER_REFUND:
			gold_added += reward_state.apply_gold_delta(int(entry.amount))
			continue
		if int(entry.get("side", -1)) != BattleSquadState.Side.PLAYER:
			continue
		var kind := entry.get("kind", &"") as StringName
		var amount := int(entry.get("amount", 0))
		match kind:
			BattleRunRewardLedger.KIND_GOLD:
				if entry.get("effect_id") == &"rare_mission":
					var task: Dictionary = entry.parameters
					var carrier := owned_collection.get_by_instance_id(task.id)
					if carrier == null or carrier.active_rare_name(task.slot) != "密令": continue
					if int(carrier.rare_runes[task.slot].get("mission", 0)) != task.goal: continue
					carrier.rare_runes[task.slot] = {}
				if not reward_state.add_gold(amount):
					_restore_transaction(owned_collection, rollback_collection, reward_state, rollback_rewards)
					return _failure("gold_apply_failed", battle_id)
				gold_added += amount
			BattleRunRewardLedger.KIND_RANDOM_CARD_REQUEST:
				if not reward_state.enqueue_random_card_request(entry):
					_restore_transaction(owned_collection, rollback_collection, reward_state, rollback_rewards)
					return _failure("random_request_apply_failed", battle_id)
				random_requests_queued += amount
			BattleRunRewardLedger.KIND_RANDOM_EMBLEM_INSTANCE:
				if not reward_state.enqueue_emblem_instance(entry):
					_restore_transaction(owned_collection, rollback_collection, reward_state, rollback_rewards)
					return _failure("random_emblem_apply_failed", battle_id)
				emblem_instances_queued += amount
			BattleRunRewardLedger.KIND_GOLD_DELTA:
				var actual_delta := reward_state.apply_gold_delta(int((entry.get("parameters", {}) as Dictionary).get("gold_delta", 0)))
				gold_added += actual_delta
			BattleRunRewardLedger.KIND_OWNED_CARD_AWARD:
				var parameters := entry.get("parameters", {}) as Dictionary
				var card_id := StringName(String(parameters.get("card_id", "")))
				var card_data := card_registry.get(card_id) as CardData
				var awarded := owned_collection.create_temporary_equipment(card_data, parameters) if parameters.has("temporary_equipment_growth") else owned_collection.create_card(card_data)
				if awarded == null:
					_restore_transaction(owned_collection, rollback_collection, reward_state, rollback_rewards)
					return _failure("resource_card_award_apply_failed", battle_id)
				resource_cards_awarded += amount
	# 征兵令先生成随机随从请求，再移除源装备；即使合法奖励池为空也照常消耗。
	for entry: Dictionary in owned_change_entries:
		if (
			int(entry.get("side", -1)) != BattleSquadState.Side.PLAYER
			or entry.get("kind") != BattleOwnedCardChangeLedger.KIND_CONSUME_EQUIPMENT
		):
			continue
		if owned_collection.remove_by_instance_id(
			entry.get("owned_card_instance_id", &"") as StringName
		) == null:
			_restore_transaction(owned_collection, rollback_collection, reward_state, rollback_rewards)
			return _failure("equipment_consumption_failed", battle_id)
		equipment_consumed += 1
	for entry: Dictionary in owned_change_entries:
		if int(entry.get("side", -1)) != BattleSquadState.Side.PLAYER: continue
		var owned := owned_collection.get_by_instance_id(entry.owned_card_instance_id)
		if entry.kind == BattleOwnedCardChangeLedger.KIND_DESTROY_CARD or (entry.kind == BattleOwnedCardChangeLedger.KIND_EQUIPMENT_DURABILITY and owned != null and owned.equipment_durability == 0):
			owned_collection.remove_by_instance_id(entry.owned_card_instance_id)
	if resource_board_state != null:
		for instance_id_value: Variant in (snapshot.get_resource_board_state().get("deployments", {}).get("player", {}) as Dictionary).keys():
			if resource_board_state.is_level_resource("player", String(instance_id_value)):
				continue
			if owned_collection.remove_by_instance_id(StringName(String(instance_id_value))) == null:
				_restore_transaction(owned_collection, rollback_collection, reward_state, rollback_rewards)
				resource_board_state.restore_state(rollback_resource_board, card_registry)
				return _failure("deployed_resource_consumption_failed", battle_id)
		resource_board_state.clear_level_resources()
	var expired_mission_rewards := {}
	for expired_id: StringName in expiring_equipment:
		var expired := owned_collection.remove_by_instance_id(expired_id)
		if expired != null and expired.mission_complete():
			expired_mission_rewards[String(expired_id)] = int(expired.progress_by_source[OwnedCard.MISSION_REWARD])
	var random_card_names: Array = []
	var random_card_awards: Dictionary = {}
	if random_card_resolver.is_valid():
		var resolved: Dictionary = random_card_resolver.call()
		if not bool(resolved.get("success", false)):
			_restore_transaction(owned_collection, rollback_collection, reward_state, rollback_rewards)
			if resource_board_state != null: resource_board_state.restore_state(rollback_resource_board, card_registry)
			return _failure(String(resolved.get("reason", "random_card_resolution_failed")), battle_id)
		random_card_names.assign(resolved.get("cards", []))
		random_card_awards = resolved.get("awards", {})
	if not journal.mark_committed(battle_id):
		_restore_transaction(owned_collection, rollback_collection, reward_state, rollback_rewards)
		if resource_board_state != null:
			resource_board_state.restore_state(rollback_resource_board, card_registry)
		return _failure("commit_guard_failed", battle_id)
	return {
		"success": true,
		"status": STATUS_COMMITTED,
		"battle_instance_id": battle_id,
		"growth_applied": growth_applied,
		"owned_changes_applied": owned_changes_applied,
		"wounds_healed": wounds_healed,
		"equipment_consumed": equipment_consumed,
		"emblem_progress_added": emblem_progress_added,
		"temporary_progress_skipped": temporary_progress_skipped,
		"spell_durability_spent": spell_durability_spent,
		"spent_spells_removed": spent_spells_removed,
		"gold_added": gold_added,
		"random_card_requests_queued": random_requests_queued,
		"random_card_names": random_card_names,
		"random_card_awards": random_card_awards,
		"expired_mission_rewards": expired_mission_rewards,
		"resource_cards_awarded": resource_cards_awarded,
		"emblem_instances_queued": emblem_instances_queued,
	}


func _validate_entries(
	battle_id: StringName,
	growth_entries: Array[Dictionary],
	reward_entries: Array[Dictionary],
	owned_change_entries: Array[Dictionary],
	owned_collection: OwnedCardCollection
) -> Dictionary:
	var seen_entry_ids: Dictionary = {}
	for entry: Dictionary in growth_entries:
		if not _validate_common_entry(entry, battle_id, seen_entry_ids):
			return _failure("invalid_growth_entry_identity", battle_id)
		if int(entry.get("side", -1)) != BattleSquadState.Side.PLAYER:
			continue
		var stat := entry.get("stat", &"") as StringName
		var amount := float(entry.get("amount", 0.0))
		if stat == BattlePermanentGrowthLedger.STAT_CRYSTALLIZATION_HEALTH_LOSS:
			# 晶体化扣基础生命，用专用累计字段保存，不能映射为普通生命成长。
			if not is_finite(amount) or amount >= 0.0 or amount != floor(amount):
				return _failure("invalid_growth_entry_value", battle_id)
		elif _map_growth_stat(stat).is_empty() or is_zero_approx(amount):
			return _failure("invalid_growth_entry_value", battle_id)
		var instance_id := entry.get("owned_card_instance_id", &"") as StringName
		if not instance_id.is_empty() and owned_collection.get_by_instance_id(instance_id) == null:
			return _failure("missing_growth_owner", battle_id)
	var occupied_slot_changes: Dictionary = {}
	var consumed_equipment_ids: Dictionary = {}
	for entry: Dictionary in owned_change_entries:
		if not _validate_common_entry(entry, battle_id, seen_entry_ids):
			return _failure("invalid_owned_change_entry_identity", battle_id)
		if int(entry.get("side", -1)) != BattleSquadState.Side.PLAYER:
			continue
		var instance_id := entry.get("owned_card_instance_id", &"") as StringName
		var owned_card := owned_collection.get_by_instance_id(instance_id)
		if owned_card == null:
			return _failure("missing_owned_change_target", battle_id)
		var kind := entry.get("kind", &"") as StringName
		var parameters := entry.get("parameters", {}) as Dictionary
		match kind:
			BattleOwnedCardChangeLedger.KIND_RUNE_ELEMENT:
				var index := int(parameters.get("index", -1))
				if index < 0 or index >= owned_card.resolved_runes.size() or int(parameters.get("element", -1)) != CardData.ElementType.FIRE:
					return _failure("invalid_rune_element_change", battle_id)
			BattleOwnedCardChangeLedger.KIND_EQUIPMENT_DURABILITY:
				if owned_card.card_data.equipment_durability <= 0 or owned_card.equipment_durability <= 0: return _failure("invalid_equipment_durability", battle_id)
			BattleOwnedCardChangeLedger.KIND_DESTROY_CARD:
				if owned_card.card_data.card_type != CardData.CardType.MINION: return _failure("invalid_destroyed_card", battle_id)
			BattleOwnedCardChangeLedger.KIND_FORBIDDEN_WOUNDS:
				var convert: Variant = parameters.get("convert")
				var wounds: Variant = parameters.get("wounds")
				if not convert is bool or not wounds is Array or wounds.size() != (owned_card.wound_slots.size() + owned_card.emblem_slots.size() if convert else owned_card.wound_slots.size()):
					return _failure("invalid_forbidden_wounds", battle_id)
				for wound: Variant in wounds:
					if not wound is Dictionary or not _is_valid_slot_state(BattleOwnedCardChangeLedger.KIND_SET_WOUND_SLOT, wound): return _failure("invalid_forbidden_wound", battle_id)
			BattleOwnedCardChangeLedger.KIND_CONSUME_EQUIPMENT:
				if (
					owned_card.card_data.card_type != CardData.CardType.EQUIPMENT
					or consumed_equipment_ids.has(instance_id)
				):
					return _failure("invalid_equipment_consumption", battle_id)
				consumed_equipment_ids[instance_id] = true
			BattleOwnedCardChangeLedger.KIND_SET_WOUND_SLOT, BattleOwnedCardChangeLedger.KIND_SET_EMBLEM_SLOT:
				var slot_index := int(parameters.get("slot_index", -1))
				var slot_count := (
					owned_card.wound_slots.size()
					if kind == BattleOwnedCardChangeLedger.KIND_SET_WOUND_SLOT
					else owned_card.emblem_slots.size()
				)
				var slot_key := "%s:%s:%d" % [instance_id, kind, slot_index]
				if slot_index < 0 or slot_index >= slot_count or occupied_slot_changes.has(slot_key):
					return _failure("invalid_owned_change_slot", battle_id)
				occupied_slot_changes[slot_key] = true
				var slot_state := parameters.get("slot_state", {}) as Dictionary
				if not _is_valid_slot_state(kind, slot_state):
					return _failure("invalid_owned_change_slot_state", battle_id)
			BattleOwnedCardChangeLedger.KIND_ADD_EMBLEM_PROGRESS:
				if (
					(parameters.get("emblem_instance_id", &"") as StringName).is_empty()
					or int(parameters.get("amount", 0)) <= 0
				):
					return _failure("invalid_emblem_progress", battle_id)
			BattleOwnedCardChangeLedger.KIND_SET_PROGRESS, BattleOwnedCardChangeLedger.KIND_SET_WOUND_BATTLE_COUNTER:
				if (
					(parameters.get("counter_key", &"") as StringName).is_empty()
					or int(parameters.get("counter_value", -1)) < 0
				):
					return _failure("invalid_owned_progress" if kind == BattleOwnedCardChangeLedger.KIND_SET_PROGRESS else "invalid_wound_battle_counter", battle_id)
			BattleOwnedCardChangeLedger.KIND_HEAL_RANDOM_SQUAD_WOUND:
				var instance_ids := parameters.get("squad_card_instance_ids", []) as Array
				if instance_ids.is_empty():
					return _failure("invalid_wound_heal_squad", battle_id)
				for id_value: Variant in instance_ids:
					var member := owned_collection.get_by_instance_id(StringName(String(id_value)))
					if member == null or member.card_data.card_type != CardData.CardType.MINION:
						return _failure("invalid_wound_heal_member", battle_id)
			_:
				return _failure("invalid_owned_change_kind", battle_id)
	for entry: Dictionary in reward_entries:
		if not _validate_common_entry(entry, battle_id, seen_entry_ids):
			return _failure("invalid_reward_entry_identity", battle_id)
		if entry.get("kind") in [BattleRunRewardLedger.KIND_MINING_COUNT, BattleRunRewardLedger.KIND_PLAYER_THEFT, BattleRunRewardLedger.KIND_PLAYER_REFUND]:
			if int(entry.get("side", -1)) not in [BattleSquadState.Side.PLAYER, BattleSquadState.Side.ENEMY] or int(entry.get("amount", 0)) <= 0:
				return _failure("invalid_cross_side_reward_value", battle_id)
		if int(entry.get("side", -1)) != BattleSquadState.Side.PLAYER:
			continue
		if (
			entry.get("kind", &"") not in [
				BattleRunRewardLedger.KIND_GOLD,
				BattleRunRewardLedger.KIND_RANDOM_CARD_REQUEST,
				BattleRunRewardLedger.KIND_RANDOM_EMBLEM_INSTANCE,
				BattleRunRewardLedger.KIND_OWNED_CARD_AWARD,
				BattleRunRewardLedger.KIND_GOLD_DELTA,
				BattleRunRewardLedger.KIND_MINING_COUNT,
				BattleRunRewardLedger.KIND_PLAYER_THEFT,
				BattleRunRewardLedger.KIND_PLAYER_REFUND,
			]
			or int(entry.get("amount", 0)) <= 0
		):
			return _failure("invalid_reward_entry_value", battle_id)
		var parameters := entry.get("parameters", {}) as Dictionary
		if entry.get("effect_id") == &"rare_mission":
			var goal := int(parameters.get("goal", -1))
			if entry.kind != BattleRunRewardLedger.KIND_GOLD or goal < 0 or goal >= OwnedCard.RUNE_GOLD.size() or entry.amount != OwnedCard.RUNE_GOLD[goal]:
				return _failure("invalid_rune_mission_reward", battle_id)
			var carrier := owned_collection.get_by_instance_id(StringName(parameters.get("id", "")))
			var slot := int(parameters.get("slot", -1))
			if carrier == null or carrier.active_rare_name(slot) != "密令" or int(carrier.rare_runes[slot].get("mission", 0)) != goal:
				return _failure("invalid_rune_mission_slot", battle_id)
		if entry.get("kind") == BattleRunRewardLedger.KIND_RANDOM_EMBLEM_INSTANCE:
			if (parameters.get("emblem_id", &"") as StringName).is_empty() or (parameters.get("emblem_instance_id", &"") as StringName).is_empty():
				return _failure("invalid_random_emblem_parameters", battle_id)
		if entry.get("kind") == BattleRunRewardLedger.KIND_OWNED_CARD_AWARD and (parameters.get("card_id", &"") as StringName).is_empty():
			return _failure("invalid_owned_card_award", battle_id)
		if entry.get("kind") == BattleRunRewardLedger.KIND_GOLD_DELTA and int(parameters.get("gold_delta", 0)) == 0:
			return _failure("invalid_gold_delta", battle_id)
	return {"success": true}


func _is_valid_slot_state(kind: StringName, slot_state: Dictionary) -> bool:
	if slot_state.is_empty():
		return true
	if kind == BattleOwnedCardChangeLedger.KIND_SET_WOUND_SLOT:
		return (
			not (slot_state.get("wound_id", &"") as StringName).is_empty()
			and int(slot_state.get("level", 0)) > 0
		)
	return (
		not (slot_state.get("emblem_id", &"") as StringName).is_empty()
		and not (slot_state.get("instance_id", &"") as StringName).is_empty()
	)


func _apply_owned_change(
	entry: Dictionary,
	owned_collection: OwnedCardCollection
) -> Dictionary:
	var owned_card := owned_collection.get_by_instance_id(
		entry.get("owned_card_instance_id", &"") as StringName
	)
	if owned_card == null:
		return {"success": false}
	var kind := entry.get("kind", &"") as StringName
	var parameters := entry.get("parameters", {}) as Dictionary
	match kind:
		BattleOwnedCardChangeLedger.KIND_FORBIDDEN_WOUNDS:
			return {"success": owned_card.apply_forbidden_wounds(parameters.wounds, parameters.convert), "applied": 1}
		BattleOwnedCardChangeLedger.KIND_EQUIPMENT_DURABILITY:
			owned_card.equipment_durability -= int(parameters.get("amount", 1))
			return {"success": owned_card.equipment_durability >= 0, "applied": 1}
		BattleOwnedCardChangeLedger.KIND_RUNE_ELEMENT:
			var index := int(parameters.index)
			if bool(parameters.get("sticker", false)):
				var sticker := owned_card.rune_stickers[index].duplicate(true)
				sticker["element"] = int(parameters.element)
				owned_card.set_rune_sticker(index, sticker)
			else: owned_card.resolved_runes[index] = int(parameters.element)
			return {"success": true, "applied": 1}
		BattleOwnedCardChangeLedger.KIND_SET_WOUND_SLOT:
			return {
				"success": owned_card.set_wound_slot(
					int(parameters.get("slot_index", -1)),
					parameters.get("slot_state", {}) as Dictionary
				),
				"applied": 1,
			}
		BattleOwnedCardChangeLedger.KIND_SET_EMBLEM_SLOT:
			return {
				"success": owned_card.set_emblem_slot(
					int(parameters.get("slot_index", -1)),
					parameters.get("slot_state", {}) as Dictionary
				),
				"applied": 1,
			}
		BattleOwnedCardChangeLedger.KIND_SET_PROGRESS:
			owned_card.progress_by_source[parameters.counter_key] = int(parameters.counter_value)
			return {"success": true, "applied": 1}
		BattleOwnedCardChangeLedger.KIND_ADD_EMBLEM_PROGRESS:
			var progress_result := owned_card.add_emblem_progress(
				parameters.get("emblem_instance_id", &"") as StringName,
				int(parameters.get("amount", 0))
			)
			return {
				"success": progress_result >= 0,
				"applied": 1 if progress_result > 0 else 0,
				"progress_added": int(parameters.get("amount", 0)) if progress_result > 0 else 0,
				"temporary_progress_skipped": 1 if progress_result == 0 else 0,
			}
		BattleOwnedCardChangeLedger.KIND_SET_WOUND_BATTLE_COUNTER:
			var counter_key := parameters.get("counter_key", &"") as StringName
			owned_card.wound_battle_counters[counter_key] = int(parameters.get("counter_value", 0))
			return {"success": true, "applied": 1}
		BattleOwnedCardChangeLedger.KIND_HEAL_RANDOM_SQUAD_WOUND:
			return _apply_random_squad_wound_heal(entry, owned_collection)
	return {"success": false}


func _apply_random_squad_wound_heal(
	entry: Dictionary,
	owned_collection: OwnedCardCollection
) -> Dictionary:
	var parameters := entry.get("parameters", {}) as Dictionary
	var candidates: Array[Dictionary] = []
	for id_value: Variant in parameters.get("squad_card_instance_ids", []) as Array:
		var owned := owned_collection.get_by_instance_id(StringName(String(id_value)))
		if owned == null:
			continue
		for slot_index: int in owned.wound_slots.size():
			if owned.wound_slots[slot_index].is_empty() or owned.wound_slots[slot_index].get("locked", false):
				continue
			var slot_key := StringName("%s:wound:%d" % [owned.instance_id, slot_index])
			if slot_key in (parameters.get("masked_wound_slot_keys", []) as Array):
				continue
			candidates.append({"owned": owned, "slot_index": slot_index})
	if candidates.is_empty():
		return {"success": true, "healed": 0}
	var selected := candidates[randi_range(0, candidates.size() - 1)] as Dictionary
	var selected_card := selected.owned as OwnedCard
	var success := selected_card.set_wound_slot(int(selected.slot_index), {})
	return {"success": success, "healed": 1 if success else 0}


func _validate_common_entry(
	entry: Dictionary,
	battle_id: StringName,
	seen_entry_ids: Dictionary
) -> bool:
	var entry_id := entry.get("entry_id", &"") as StringName
	if (
		entry_id.is_empty()
		or entry.get("battle_instance_id", &"") != battle_id
		or seen_entry_ids.has(entry_id)
	):
		return false
	seen_entry_ids[entry_id] = true
	return true


func _map_growth_stat(stat: StringName) -> StringName:
	match stat:
		BattlePermanentGrowthLedger.STAT_BASE_VALUE:
			return OwnedCard.STAT_BASE_VALUE
		BattlePermanentGrowthLedger.STAT_BASE_ARMOR:
			return OwnedCard.STAT_BASE_ARMOR
		BattlePermanentGrowthLedger.STAT_MAX_HEALTH:
			return OwnedCard.STAT_MAX_HEALTH
		BattlePermanentGrowthLedger.STAT_BONUS_MAX_HEALTH:
			return OwnedCard.STAT_BONUS_MAX_HEALTH
		_:
			return &""


func _restore_transaction(
	owned_collection: OwnedCardCollection,
	collection_state: Dictionary,
	reward_state: RunRewardState,
	reward_snapshot: Dictionary
) -> void:
	owned_collection.restore_state(collection_state)
	reward_state.restore_state(reward_snapshot)


func _failure(reason: String, battle_id: StringName = &"") -> Dictionary:
	return {
		"success": false,
		"status": STATUS_FAILED,
		"battle_instance_id": battle_id,
		"reason": reason,
	}
