class_name RunSaveService
extends RefCounted

## D2-5 的本局存档边界。
## 内存快照可以保存 Resource 引用；磁盘 JSON 不可以，因此这里把卡牌定义转换为
## 稳定 card_id + resource_path，并在读取后重新绑定 OwnedCard 与 SquadData。

const OwnedCardCollection = preload("res://scripts/data/owned_card_collection.gd")
const OwnedCard = preload("res://scripts/data/owned_card.gd")
const RunRewardState = preload("res://scripts/data/run_reward_state.gd")
const RunSettlementJournal = preload("res://scripts/data/run_settlement_journal.gd")
const CardSlotLayout = preload("res://scripts/data/card_slot_layout.gd")
const ResourceHexLayout = preload("res://scripts/data/resource_hex_layout.gd")
const ResourceBoardState = preload("res://scripts/data/resource_board_state.gd")
const Appearance = preload("res://scripts/data/card_appearance.gd")

const SCHEMA_VERSION: int = 9
const STATUS_SLOT_MIGRATION_VERSION: int = 2
const RUNE_SCRAPE_MIGRATION_VERSION: int = 2
const ROW_KEYS: Array[StringName] = [
	&"player_front",
	&"player_back",
	&"enemy_front",
	&"enemy_back",
]


func create_checkpoint(
	collection_state: Dictionary,
	rows: Dictionary,
	battle_seed: int,
	pending_battle_instance_id: StringName,
	next_battle_instance_sequence: int,
	reward_state: RunRewardState,
	settlement_journal: RunSettlementJournal,
	phase_on_save: int,
	indicator_inventory: Dictionary = {},
	prepared_spell_instance_ids: Array[StringName] = [],
	resource_board_state: ResourceBoardState = null
) -> Dictionary:
	var encoded_collection := _encode_collection_state(collection_state)
	var encoded_rows := _encode_rows(rows)
	if encoded_collection.is_empty() or encoded_rows.is_empty() or not _player_resource_deployments_match_collection(collection_state, resource_board_state):
		return {}
	return {
		"schema_version": SCHEMA_VERSION,
		"status_slot_migration_version": STATUS_SLOT_MIGRATION_VERSION,
		"rune_scrape_migration_version": RUNE_SCRAPE_MIGRATION_VERSION,
		"collection": encoded_collection,
		"rows": encoded_rows,
		"enemy_collection": _encode_collection_state(_capture_enemy_collection(rows)),
		"battle_seed": battle_seed,
		"pending_battle_instance_id": String(pending_battle_instance_id),
		"next_battle_instance_sequence": maxi(next_battle_instance_sequence, 1),
		"reward_state": _json_safe(reward_state.capture_state()),
		"committed_battle_ids": _encode_committed_battles(settlement_journal.capture_state()),
		"phase_on_save": phase_on_save,
		"indicator_inventory": indicator_inventory.duplicate(true),
		"prepared_spell_instance_ids": _encode_instance_ids(prepared_spell_instance_ids),
		"resource_board_state": resource_board_state.capture_state() if resource_board_state != null else {},
	}


func save_checkpoint(path: String, checkpoint: Dictionary) -> Error:
	if path.is_empty() or checkpoint.is_empty():
		return ERR_INVALID_PARAMETER
	var temporary_path := path + ".tmp"
	var backup_path := path + ".bak"
	var file := FileAccess.open(temporary_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(checkpoint, "\t"))
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary_path))
		return write_error
	var absolute_path := ProjectSettings.globalize_path(path)
	var absolute_temporary := ProjectSettings.globalize_path(temporary_path)
	var absolute_backup := ProjectSettings.globalize_path(backup_path)
	var had_previous := FileAccess.file_exists(path)
	if had_previous:
		var backup_error := DirAccess.copy_absolute(absolute_path, absolute_backup)
		if backup_error != OK:
			DirAccess.remove_absolute(absolute_temporary)
			return backup_error
	var replace_error := DirAccess.rename_absolute(absolute_temporary, absolute_path)
	if replace_error != OK:
		DirAccess.remove_absolute(absolute_temporary)
		return replace_error
	return OK


func load_checkpoint(path: String) -> Dictionary:
	if path.is_empty() or (not FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".bak")):
		return _failure("save_file_missing")
	var read_path := path if FileAccess.file_exists(path) else path + ".bak"
	var file := FileAccess.open(read_path, FileAccess.READ)
	if file == null:
		return _failure("save_file_open_failed")
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		return _failure("save_json_invalid")
	var checkpoint := parsed as Dictionary
	if int(checkpoint.get("schema_version", 0)) < 1 or int(checkpoint.get("schema_version", 0)) > SCHEMA_VERSION:
		return _failure("save_schema_unsupported")
	return {"success": true, "checkpoint": checkpoint}


func restore_checkpoint(
	checkpoint: Dictionary,
	owned_collection: OwnedCardCollection,
	reward_state: RunRewardState,
	settlement_journal: RunSettlementJournal,
	card_registry: Dictionary,
	test_mode: bool = true
) -> Dictionary:
	if (
		int(checkpoint.get("schema_version", 0)) < 1
		or int(checkpoint.get("schema_version", 0)) > SCHEMA_VERSION
		or owned_collection == null
		or reward_state == null
		or settlement_journal == null
	):
		return _failure("save_context_invalid")
	var rune_scrape_migration_version := int(checkpoint.get("rune_scrape_migration_version", 0))
	if rune_scrape_migration_version < 0 or rune_scrape_migration_version > RUNE_SCRAPE_MIGRATION_VERSION:
		return _failure("save_rune_scrape_migration_marker_invalid")
	var decoded_collection_result := _decode_collection_state(
		checkpoint.get("collection", {}) as Dictionary,
		card_registry,
		test_mode,
		int(checkpoint.get("schema_version", 0)) < SCHEMA_VERSION
		or int(checkpoint.get("status_slot_migration_version", 0)) < STATUS_SLOT_MIGRATION_VERSION,
		int(checkpoint.get("schema_version", 0)),
		rune_scrape_migration_version < RUNE_SCRAPE_MIGRATION_VERSION,
		int(checkpoint.get("status_slot_migration_version", 0)) < STATUS_SLOT_MIGRATION_VERSION
	)
	if not bool(decoded_collection_result.get("success", false)):
		return decoded_collection_result
	var decoded_collection := decoded_collection_result.get("state", {}) as Dictionary

	# 先在临时容器中完整验证阵容引用；全部成功后才替换主流程状态。
	var validation_collection := OwnedCardCollection.new()
	if not validation_collection.restore_state(decoded_collection):
		return _failure("save_collection_invalid")
	var enemy_collection := OwnedCardCollection.new()
	var enemy_payload: Dictionary = checkpoint.get("enemy_collection", {})
	if not enemy_payload.is_empty():
		var migrate_enemy_slots := int(checkpoint.get("status_slot_migration_version", 0)) < STATUS_SLOT_MIGRATION_VERSION
		var decoded_enemy := _decode_collection_state(
			enemy_payload, card_registry, test_mode, migrate_enemy_slots,
			int(checkpoint.get("schema_version", 0)),
			rune_scrape_migration_version < RUNE_SCRAPE_MIGRATION_VERSION, migrate_enemy_slots
		)
		if not decoded_enemy.get("success", false) or not enemy_collection.restore_state(decoded_enemy.state):
			return _failure("save_enemy_collection_invalid")
	else:
		enemy_collection = null
	var validation_rows := _decode_rows(
		checkpoint.get("rows", {}) as Dictionary,
		validation_collection,
		card_registry,
		enemy_collection
	)
	if not bool(validation_rows.get("success", false)):
		return validation_rows
	var inventory: Dictionary = checkpoint.get("indicator_inventory", {})
	var known_indicators: Dictionary = {}
	for value: Variant in inventory.get("items", []):
		if not value is Dictionary:
			return _failure("save_indicator_inventory_invalid")
		var item := CelestialIndicator.from_state(value)
		if item == null or known_indicators.has(item.instance_id):
			return _failure("save_indicator_inventory_invalid")
		known_indicators[item.instance_id] = item.kind
	for squads: Array in (validation_rows["rows"] as Dictionary).values():
		for squad: SquadData in squads:
			for attachment: Dictionary in squad.indicator_attachments:
				var item := attachment["indicator"] as CelestialIndicator
				if known_indicators.get(item.instance_id, -1) != item.kind:
					return _failure("save_indicator_reference_invalid")
	var resource_board := ResourceBoardState.new()
	var resource_board_payload: Dictionary = checkpoint.get("resource_board_state", {})
	if not resource_board_payload.is_empty() and not resource_board.restore_state(resource_board_payload, card_registry):
		return _failure("save_resource_board_invalid")
	if not resource_board_payload.is_empty() and not _player_resource_deployments_match_collection(decoded_collection, resource_board):
		return _failure("save_resource_board_reference_invalid")
	var prepared_spell_ids: Variant = _decode_prepared_spell_ids(
		checkpoint.get("prepared_spell_instance_ids", []),
		validation_collection
	)
	if prepared_spell_ids == null:
		return _failure("save_prepared_spell_ids_invalid")
	if not owned_collection.restore_state(decoded_collection):
		return _failure("save_collection_restore_failed")
	var restored_rows := _decode_rows(
		checkpoint.get("rows", {}) as Dictionary,
		owned_collection,
		card_registry,
		enemy_collection
	)
	if not bool(restored_rows.get("success", false)):
		return restored_rows

	reward_state.restore_state(_decode_reward_state(checkpoint.get("reward_state", {}) as Dictionary))
	settlement_journal.restore_state(
		_decode_committed_battles(checkpoint.get("committed_battle_ids", []) as Array)
	)
	return {
		"success": true,
		"rows": restored_rows.get("rows", {}),
		"battle_seed": maxi(int(checkpoint.get("battle_seed", 0)), 0),
		"pending_battle_instance_id": StringName(
			String(checkpoint.get("pending_battle_instance_id", ""))
		),
		"next_battle_instance_sequence": maxi(
			int(checkpoint.get("next_battle_instance_sequence", 1)),
			1
		),
		"phase_on_save": int(checkpoint.get("phase_on_save", 0)),
		"indicator_inventory": inventory.duplicate(true),
		"prepared_spell_instance_ids": prepared_spell_ids,
		"resource_board_state": resource_board if not resource_board_payload.is_empty() else null,
		"slot_migration_returns": decoded_collection_result.get("migration_returns", []).duplicate(true),
	}


func _player_resource_deployments_match_collection(collection_state: Dictionary, board: ResourceBoardState) -> bool:
	if board == null: return true
	var owned_by_id: Dictionary = {}
	for value in collection_state.get("cards", []):
		if not value is Dictionary: return false
		var state: Dictionary = value
		owned_by_id[String(state.get("instance_id", ""))] = state
	for instance_id in board.deployments.get("player", {}):
		if board.is_level_resource("player", String(instance_id)):
			if owned_by_id.has(String(instance_id)):
				return false
			continue
		var owned_state: Dictionary = owned_by_id.get(String(instance_id), {})
		var definition := owned_state.get("card_data") as CardData
		if definition == null or definition.card_type != CardData.CardType.RESOURCE:
			return false
		var owned_shape: Array = owned_state.get("resource_shape", [])
		var placed_shape: Array = board.deployments.player[String(instance_id)].get("shape", [])
		if JSON.stringify(owned_shape) != JSON.stringify(placed_shape):
			return false
	return true


func _encode_collection_state(collection_state: Dictionary) -> Dictionary:
	var encoded_cards: Array[Dictionary] = []
	for value: Variant in collection_state.get("cards", []) as Array:
		if not value is Dictionary:
			return {}
		var state := value as Dictionary
		var card_data := state.get("card_data") as CardData
		var instance_id := state.get("instance_id", &"") as StringName
		if card_data == null or instance_id.is_empty() or card_data.id.is_empty():
			return {}
		if not Appearance.is_valid(state.get("surface_finish", 0), state.get("art_finish", 0)): return {}
		encoded_cards.append({
			"instance_id": String(instance_id),
			"card_id": String(card_data.id),
			"card_resource_path": card_data.resource_path,
			"companion_source_id": String(state.get("companion_source_id", "")),
			"acquisition_order": int(state.get("acquisition_order", -1)),
			"acquired_at": int(state.get("acquired_at", 0)),
			"acquisition_source": _json_safe(state.get("acquisition_source", {})),
			"recruited_by": String(state.get("recruited_by", "")),
			"lifetime_stats": _json_safe(state.get("lifetime_stats", {})),
			"is_new": bool(state.get("is_new", false)),
			"surface_finish": Appearance.SURFACE_KEYS[int(state.get("surface_finish", 0))],
			"art_finish": Appearance.ART_KEYS[int(state.get("art_finish", 0))],
			"resolved_action_type": int(state.get("resolved_action_type", -1)),
			"resolved_runes": _json_safe(state.get("resolved_runes", [])),
			"rare_runes": _json_safe(state.get("rare_runes", [])),
			"equipment_durability": int(state.get("equipment_durability", 0)),
			"spell_durability": int(state.get("spell_durability", -1)),
			"permanent_growth": _json_safe(state.get("permanent_growth", {})),
			"crystallization_health_loss": maxi(int(state.get("crystallization_health_loss", 0)), 0),
			"wound_slots": _json_safe(state.get("wound_slots", [])),
			"emblem_slots": _json_safe(state.get("emblem_slots", [])),
			"slot_layout": _json_safe(state.get("slot_layout", [])),
			"rune_revealed": _json_safe(state.get("rune_revealed", [])),
			"rune_scrape_masks": _json_safe(state.get("rune_scrape_masks", [])),
			"rune_stickers": _json_safe(state.get("rune_stickers", [])),
			"progress_by_source": _json_safe(state.get("progress_by_source", {})),
			"wound_battle_counters": _json_safe(state.get("wound_battle_counters", {})),
			"resource_shape": _json_safe(state.get("resource_shape", [])),
		})
	return {
		"acquired_discoveries": collection_state.get("acquired_discoveries", {}).duplicate(true),
		"next_instance_sequence": maxi(int(collection_state.get("next_instance_sequence", 1)), 1),
		"cards": encoded_cards,
	}


func _encode_instance_ids(instance_ids: Array[StringName]) -> Array[String]:
	var encoded: Array[String] = []
	for instance_id: StringName in instance_ids:
		encoded.append(String(instance_id))
	return encoded


func _decode_prepared_spell_ids(value: Variant, collection: OwnedCardCollection) -> Variant:
	if not value is Array:
		return null
	var result: Array[StringName] = []
	var seen: Dictionary = {}
	for item: Variant in value as Array:
		var instance_id := StringName(String(item))
		var owned := collection.get_by_instance_id(instance_id)
		if (
			instance_id.is_empty()
			or seen.has(instance_id)
			or owned == null
			or owned.card_data == null
			or owned.card_data.card_type != CardData.CardType.SPELL
			or owned.spell_durability <= 0
		):
			return null
		seen[instance_id] = true
		result.append(instance_id)
	return result


func _decode_collection_state(
	data: Dictionary,
	card_registry: Dictionary,
	test_mode: bool = true,
	migrate_status_slots: bool = true,
	checkpoint_schema_version: int = SCHEMA_VERSION,
	migrate_rune_reveals: bool = false,
	migrate_minion_rune_slots: bool = false
) -> Dictionary:
	if not data.get("acquired_discoveries", {}) is Dictionary:
		return _failure("save_acquired_discoveries_invalid")
	for card_id: Variant in data.get("acquired_discoveries", {}):
		if not card_id is String or card_id.is_empty() or data.acquired_discoveries[card_id] not in ["cards", "resources"]:
			return _failure("save_acquired_discoveries_invalid")
	if not data.get("cards", []) is Array:
		return _failure("save_collection_cards_invalid")
	var card_states: Array[Dictionary] = []
	var migration_returns: Array[Dictionary] = []
	var seen_instance_ids: Dictionary = {}
	for value: Variant in data.get("cards", []) as Array:
		if not value is Dictionary:
			return _failure("save_card_state_invalid")
		var encoded := value as Dictionary
		if not encoded.get("acquisition_source", {}) is Dictionary or not encoded.get("lifetime_stats", {}) is Dictionary or not encoded.get("recruited_by", "") is String:
			return _failure("save_card_history_invalid")
		for total: Variant in encoded.get("lifetime_stats", {}).values():
			if not (total is int or total is float) or not is_finite(float(total)) or total < 0:
				return _failure("save_card_statistics_invalid")
		var acquired: Variant = encoded.get("acquired_at", 0)
		if not (acquired is int or acquired is float) or not is_finite(float(acquired)) or acquired < 0 or acquired != floor(float(acquired)):
			return _failure("save_card_acquired_at_invalid")
		var instance_id := StringName(String(encoded.get("instance_id", "")))
		var card_data := _resolve_card_definition(
			String(encoded.get("card_id", "")),
			String(encoded.get("card_resource_path", "")),
			card_registry
		)
		if instance_id.is_empty() or seen_instance_ids.has(instance_id) or card_data == null:
			return _failure("save_card_identity_invalid")
		var surface_finish := Appearance.SURFACE_KEYS.find(encoded.get("surface_finish", "plain"))
		var art_finish := Appearance.ART_KEYS.find(encoded.get("art_finish", "plain"))
		if surface_finish < 0 or art_finish < 0: return _failure("save_card_appearance_invalid")
		var encoded_wound_slots := encoded.get("wound_slots", []) as Array
		var encoded_emblem_slots := encoded.get("emblem_slots", []) as Array
		var encoded_rune_revealed: Array = (encoded.get("rune_revealed", []) as Array).duplicate()
		var encoded_rune_scrape_masks: Array = (encoded.get("rune_scrape_masks", []) as Array).duplicate()
		var saved_rune_count := encoded_rune_revealed.size()
		# 埃德温早期的定义没有符文槽。旧实例沿用现有补槽随机流，避免读档失败。
		var expanding_runes := card_data.card_type == CardData.CardType.MINION and card_data.runes.size() == 3 and (
			(migrate_minion_rune_slots and saved_rune_count in [1, 2])
			or (card_data.id == &"edwin_ash" and saved_rune_count == 0)
		)
		var expected_saved_runes := saved_rune_count if expanding_runes else card_data.runes.size()
		var encoded_resolved_runes: Array = (encoded.get("resolved_runes", card_data.runes.slice(0, expected_saved_runes)) as Array).duplicate()
		var stickers: Array = (encoded.get("rune_stickers", OwnedCard._empty_slot_array(expected_saved_runes)) as Array).duplicate(true)
		if stickers.size() != expected_saved_runes:
			return _failure("save_rune_sticker_count_invalid")
		for sticker: Variant in stickers:
			if not sticker is Dictionary:
				return _failure("save_rune_sticker_invalid")
			if not sticker.is_empty() and (int(sticker.get("element", -1)) < 0 or int(sticker.get("element", -1)) > 4 or String(sticker.get("emblem_id", "")).is_empty()):
				return _failure("save_rune_sticker_invalid")
		var wound_slots := _decode_slot_array(encoded_wound_slots, true)
		var emblem_slots := _decode_slot_array(encoded_emblem_slots, false)
		if (
			wound_slots.size() != encoded_wound_slots.size()
			or emblem_slots.size() != encoded_emblem_slots.size()
		):
			return _failure("save_card_slot_state_invalid")
		if encoded_rune_revealed.size() != expected_saved_runes:
			return _failure("save_rune_revealed_count_invalid")
		if not migrate_rune_reveals:
			if encoded_rune_scrape_masks.size() != expected_saved_runes:
				return _failure("save_rune_scrape_mask_count_invalid")
			for mask_value: Variant in encoded_rune_scrape_masks:
				if not mask_value is String or not OwnedCard.is_rune_scrape_mask_valid(mask_value as String):
					return _failure("save_rune_scrape_mask_invalid")
		if not OwnedCard.valid_rare_runes(encoded.get("rare_runes", []), expected_saved_runes):
			return _failure("save_rare_runes_invalid")
		if encoded_resolved_runes.size() != expected_saved_runes:
			return _failure("save_resolved_rune_count_invalid")
		for rune_value: Variant in encoded_resolved_runes:
			if not (rune_value is int or rune_value is float) or not is_finite(float(rune_value)) or float(rune_value) != floor(float(rune_value)) or int(rune_value) < 0 or int(rune_value) >= CardData.ElementType.size():
				return _failure("save_resolved_rune_invalid")
		if expanding_runes:
			# 新补槽按实例身份固定元素，不使用本局随机流；反复载入不会重抽旧槽或新槽。
			var migration_rng := RandomNumberGenerator.new()
			migration_rng.seed = ("rune_slot_migration:%s" % instance_id).hash()
			for _index: int in range(saved_rune_count, card_data.runes.size()):
				encoded_resolved_runes.append(migration_rng.randi_range(0, CardData.ElementType.size() - 1))
				encoded_rune_revealed.append(false)
				encoded_rune_scrape_masks.append("")
				stickers.append({})
		var progress_by_source := _decode_number_dictionary(encoded.get("progress_by_source", {}) as Dictionary)
		var forbidden_layout := int(progress_by_source.get(&"forbidden_layout", 0)) == 1
		var resolved_counts := CardSlotLayout.resolve_counts(card_data, forbidden_layout)
		var saved_layout: Array = encoded.get("slot_layout", [])
		var saved_layout_is_valid := CardSlotLayout.is_valid_layout(card_data, saved_layout, forbidden_layout)
		if forbidden_layout and (not saved_layout_is_valid or wound_slots.size() != resolved_counts.x or not emblem_slots.is_empty()): return _failure("save_forbidden_layout_invalid")
		if not migrate_status_slots and (
			wound_slots.size() != resolved_counts.x
			or emblem_slots.size() != resolved_counts.y
			or not saved_layout_is_valid
		):
			return _failure("save_status_slot_migration_marker_invalid")
		if not saved_layout_is_valid:
			saved_layout = CardSlotLayout.get_stable_layout(card_data)
		var encoded_shape: Variant = encoded.get("resource_shape", null)
		var resource_shape: Array = []
		if card_data.card_type == CardData.CardType.RESOURCE:
			if encoded_shape == null and int(checkpoint_schema_version) < 4:
				# 旧版存档迁移一次：用固定相连形状，不调用随机数，避免读档重抽。
				for cell in ResourceHexLayout.create_migration_shape(int(card_data.rarity) + 1):
					resource_shape.append([cell.x, cell.y])
			elif not encoded_shape is Array:
				return _failure("save_resource_shape_invalid")
			else:
				for pair in encoded_shape:
					if not pair is Array or pair.size() != 2:
						return _failure("save_resource_shape_invalid")
					resource_shape.append([int(pair[0]), int(pair[1])])
			var validated_shape: Array[Vector2i] = []
			for pair in resource_shape:
				validated_shape.append(Vector2i(int(pair[0]), int(pair[1])))
			if validated_shape.size() != int(card_data.rarity) + 1 or not ResourceHexLayout.is_connected_shape(validated_shape):
				return _failure("save_resource_shape_invalid")
		elif encoded_shape is Array and not encoded_shape.is_empty():
			return _failure("save_resource_shape_invalid")
		if _occupied_count(emblem_slots) > resolved_counts.y:
			if not migrate_status_slots:
				return _failure("save_status_slot_migration_marker_invalid")
			for emblem_index: int in emblem_slots.size():
				var state := emblem_slots[emblem_index]
				if state.is_empty():
					continue
				var returned_emblem := state.duplicate(true)
				var emblem_instance_id := StringName(String(returned_emblem.get("instance_id", "")))
				if emblem_instance_id.is_empty():
					emblem_instance_id = StringName("migrated_emblem_%s_%d" % [String(instance_id), emblem_index])
					returned_emblem["instance_id"] = emblem_instance_id
				if not emblem_instance_id.is_empty() and progress_by_source.has(emblem_instance_id):
					returned_emblem["saved_progress"] = progress_by_source[emblem_instance_id]
					progress_by_source.erase(emblem_instance_id)
				migration_returns.append({"kind": "emblem", "state": returned_emblem})
			emblem_slots = OwnedCard._empty_slot_array(resolved_counts.y)
		if _occupied_count(wound_slots) > resolved_counts.x:
			if not migrate_status_slots:
				return _failure("save_status_slot_migration_marker_invalid")
			if test_mode:
				for wound_index: int in wound_slots.size():
					var state := wound_slots[wound_index]
					if state.is_empty():
						continue
					var returned_wound := state.duplicate(true)
					if String(returned_wound.get("instance_id", "")).is_empty():
						returned_wound["instance_id"] = "migrated_wound_%s_%d" % [String(instance_id), wound_index]
					migration_returns.append({"kind": "wound", "state": returned_wound})
			wound_slots = OwnedCard._empty_slot_array(resolved_counts.x)
		else:
			wound_slots = _fit_status_slot_array(wound_slots, resolved_counts.x)
		if _occupied_count(emblem_slots) <= resolved_counts.y:
			emblem_slots = _fit_status_slot_array(emblem_slots, resolved_counts.y)
		var rune_revealed_state: Array[bool] = []
		rune_revealed_state.assign(_decode_bool_array(encoded_rune_revealed))
		var rune_scrape_masks_state: Array[String] = []
		if migrate_rune_reveals:
			# 旧规则允许免费局部擦除。保留已揭晓结果，清空旧覆盖位图，
			# 避免旧存档获得免费窥视或把旧痕迹误判为已付费。
			for _rune_index: int in card_data.runes.size():
				rune_scrape_masks_state.append("")
		else:
			for mask_value: Variant in encoded_rune_scrape_masks:
				rune_scrape_masks_state.append(mask_value as String)
		card_states.append({
			"instance_id": instance_id,
			"card_data": card_data,
			"companion_source_id": StringName(encoded.get("companion_source_id", "")),
			"acquisition_order": int(encoded.get("acquisition_order", -1)),
			"acquired_at": int(encoded.get("acquired_at", 0)),
			"acquisition_source": encoded.get("acquisition_source", {}).duplicate(true),
			"recruited_by": String(encoded.get("recruited_by", "")),
			"lifetime_stats": encoded.get("lifetime_stats", {}).duplicate(true),
			"is_new": bool(encoded.get("is_new", false)),
			"surface_finish": surface_finish,
			"art_finish": art_finish,
			"resolved_action_type": int(encoded.get("resolved_action_type", -1)),
			"resolved_runes": _decode_int_array(encoded_resolved_runes),
			"rare_runes": encoded.get("rare_runes", []).duplicate(true),
			"equipment_durability": int(encoded.get("equipment_durability", card_data.equipment_durability)),
			"spell_durability": int(encoded.get("spell_durability", -1)),
			"permanent_growth": _decode_number_dictionary(
				encoded.get("permanent_growth", {}) as Dictionary
			),
			"crystallization_health_loss": maxi(int(encoded.get("crystallization_health_loss", 0)), 0),
			"wound_slots": wound_slots,
			"emblem_slots": emblem_slots,
			"slot_layout": saved_layout.duplicate(),
			"rune_revealed": rune_revealed_state,
			"rune_scrape_masks": rune_scrape_masks_state,
			"rune_stickers": stickers.duplicate(true),
			"progress_by_source": progress_by_source,
			"wound_battle_counters": _decode_number_dictionary(
				encoded.get("wound_battle_counters", {}) as Dictionary
			),
			"resource_shape": resource_shape,
		})
		seen_instance_ids[instance_id] = true
	return {
		"success": true,
		"migration_returns": migration_returns,
		"state": {
			"acquired_discoveries": data.get("acquired_discoveries", {}).duplicate(true),
			"next_instance_sequence": maxi(int(data.get("next_instance_sequence", 1)), 1),
			"cards": card_states,
		},
	}


func _capture_enemy_collection(rows: Dictionary) -> Dictionary:
	var cards: Array[Dictionary] = []
	var seen: Dictionary = {}
	for row_key: StringName in [&"enemy_front", &"enemy_back"]:
		for squad: SquadData in rows.get(row_key, []):
			var owned_cards: Array[OwnedCard] = []
			for member: CardData in squad.horizontal_cards:
				var owned := squad.get_owned_card(member)
				if owned != null: owned_cards.append(owned)
			owned_cards.append_array(squad.get_equipped_items())
			for owned: OwnedCard in owned_cards:
				if seen.has(owned.instance_id): continue
				seen[owned.instance_id] = true
				cards.append(owned.capture_state())
	return {"cards": cards, "next_instance_sequence": 1}


func _encode_rows(rows: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for row_key: StringName in ROW_KEYS:
		var encoded_squads: Array[Dictionary] = []
		for value: Variant in rows.get(row_key, []) as Array:
			var squad := value as SquadData
			if squad == null or not squad.is_valid():
				return {}
			var horizontal_refs: Array[Dictionary] = []
			var layer_refs: Array[Dictionary] = []
			for card_data: CardData in squad.horizontal_cards:
				horizontal_refs.append(_encode_squad_card_ref(squad, card_data))
			for card_data: CardData in squad.layer_cards:
				layer_refs.append(_encode_squad_card_ref(squad, card_data))
			encoded_squads.append({
				"indicators": squad.capture_indicators(),
				"horizontal_cards": horizontal_refs,
				"layer_cards": layer_refs,
				"two_card_layout": int(squad.two_card_layout),
				"helmet_instance_id": String(squad.get_helmet().instance_id) if squad.get_helmet() != null else "",
				"helmet_position": [
					squad.get_equipment_indicator_position(squad.get_helmet()).x,
					squad.get_equipment_indicator_position(squad.get_helmet()).y,
				],
				"equipped_item_instance_id": (
					String(squad.get_equipped_item().instance_id)
					if squad.get_equipped_item() != null
					else ""
				),
				"equipment_indicator_position": [
					squad.get_equipment_indicator_position().x,
					squad.get_equipment_indicator_position().y,
				],
			})
		result[String(row_key)] = encoded_squads
	return result


func _decode_rows(
	data: Dictionary,
	owned_collection: OwnedCardCollection,
	card_registry: Dictionary,
	enemy_collection: OwnedCardCollection = null
) -> Dictionary:
	var result: Dictionary = {}
	var claimed_equipment_instance_ids: Dictionary = {}
	var claimed_indicator_ids: Dictionary = {}
	for row_key: StringName in ROW_KEYS:
		var row_collection := enemy_collection if enemy_collection != null and row_key in [&"enemy_front", &"enemy_back"] else owned_collection
		if not data.has(String(row_key)) and not data.has(row_key):
			return _failure("save_row_missing")
		var row_value: Variant = data.get(String(row_key), data.get(row_key, []))
		if not row_value is Array:
			return _failure("save_row_invalid")
		var decoded_squads: Array[SquadData] = []
		for value: Variant in row_value as Array:
			if not value is Dictionary:
				return _failure("save_squad_invalid")
			var encoded_squad := value as Dictionary
			var horizontal_result := _decode_squad_card_refs(
				encoded_squad.get("horizontal_cards", []) as Array,
				row_collection,
				card_registry
			)
			var layer_result := _decode_squad_card_refs(
				encoded_squad.get("layer_cards", []) as Array,
				row_collection,
				card_registry
			)
			if (
				not bool(horizontal_result.get("success", false))
				or not bool(layer_result.get("success", false))
			):
				return _failure("save_squad_card_invalid")
			var squad := SquadData.new()
			if not squad.restore_indicators(encoded_squad.get("indicators", [])):
				return _failure("save_indicator_attachment_invalid")
			for attachment: Dictionary in squad.indicator_attachments:
				var indicator := attachment["indicator"] as CelestialIndicator
				if claimed_indicator_ids.has(indicator.instance_id):
					return _failure("save_indicator_duplicate_attachment")
				claimed_indicator_ids[indicator.instance_id] = true
			squad.horizontal_cards.assign(horizontal_result.get("cards", []) as Array)
			squad.layer_cards.assign(layer_result.get("cards", []) as Array)
			squad.two_card_layout = int(
				encoded_squad.get("two_card_layout", SquadData.TwoCardLayout.EXPANDED)
			) as SquadData.TwoCardLayout
			for binding_value: Variant in horizontal_result.get("bindings", []) as Array:
				var binding := binding_value as Dictionary
				squad.bind_owned_card(
					binding.get("card_data") as CardData,
					binding.get("owned_card") as OwnedCard
				)
			for pair: Array in [["equipped_item_instance_id", "equipment_indicator_position"], ["helmet_instance_id", "helmet_position"]]:
				var equipment_instance_id := StringName(
					String(encoded_squad.get(pair[0], ""))
				)
				if not equipment_instance_id.is_empty():
					var equipped_item := row_collection.get_by_instance_id(
						equipment_instance_id
					)
					var indicator_position := SquadData.UNSPECIFIED_EQUIPMENT_INDICATOR_POSITION
					var encoded_position: Variant = encoded_squad.get(
						pair[1],
						[]
					)
					if encoded_position is Array and (encoded_position as Array).size() == 2:
						indicator_position = Vector2(
							float((encoded_position as Array)[0]),
							float((encoded_position as Array)[1])
						)
					if (
						equipped_item == null
						or SquadData.is_helmet(equipped_item) != (pair[0] == "helmet_instance_id")
						or claimed_equipment_instance_ids.has(equipment_instance_id)
						or not squad.equip_item(equipped_item, indicator_position)
					):
						return _failure("save_squad_equipment_invalid")
					claimed_equipment_instance_ids[equipment_instance_id] = true
			if not squad.is_valid():
				return _failure("save_squad_layout_invalid")
			decoded_squads.append(squad)
		result[row_key] = decoded_squads
	return {"success": true, "rows": result}


func _encode_squad_card_ref(squad: SquadData, card_data: CardData) -> Dictionary:
	var owned_card := squad.get_owned_card(card_data)
	return {
		"owned_card_instance_id": String(owned_card.instance_id) if owned_card != null else "",
		"card_id": String(card_data.id),
		"card_resource_path": card_data.resource_path,
	}


func _decode_squad_card_refs(
	encoded_refs: Array,
	owned_collection: OwnedCardCollection,
	card_registry: Dictionary
) -> Dictionary:
	var cards: Array[CardData] = []
	var bindings: Array[Dictionary] = []
	for value: Variant in encoded_refs:
		if not value is Dictionary:
			return _failure("save_squad_card_ref_invalid")
		var encoded := value as Dictionary
		var owned_instance_id := StringName(String(encoded.get("owned_card_instance_id", "")))
		var owned_card := owned_collection.get_by_instance_id(owned_instance_id)
		if not owned_instance_id.is_empty() and owned_card == null:
			return _failure("save_squad_owned_card_missing")
		var card_data: CardData = owned_card.get_battlefield_card() if owned_card != null else null
		if (
			card_data != null
			and not String(encoded.get("card_id", "")).is_empty()
			and card_data.id != StringName(String(encoded.get("card_id", "")))
		):
			return _failure("save_squad_owned_card_mismatch")
		if card_data == null:
			card_data = _resolve_card_definition(
				String(encoded.get("card_id", "")),
				String(encoded.get("card_resource_path", "")),
				card_registry
			)
		if card_data == null:
			return _failure("save_squad_card_definition_missing")
		cards.append(card_data)
		if owned_card != null:
			bindings.append({"card_data": card_data, "owned_card": owned_card})
	return {"success": true, "cards": cards, "bindings": bindings}


func _resolve_card_definition(
	card_id_text: String,
	resource_path: String,
	card_registry: Dictionary
) -> CardData:
	var card_id := StringName(card_id_text)
	var card_data := card_registry.get(card_id) as CardData
	if card_data == null:
		card_data = card_registry.get(card_id_text) as CardData
	if card_data == null and resource_path.begins_with("res://"):
		card_data = load(resource_path) as CardData
	if card_data == null or card_data.id != card_id:
		return null
	return card_data


func _decode_slot_array(values: Array, wound_slots: bool) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for value: Variant in values:
		if not value is Dictionary:
			return []
		var slot_state := (value as Dictionary).duplicate(true)
		if wound_slots and slot_state.has("wound_id"):
			slot_state["wound_id"] = StringName(String(slot_state["wound_id"]))
		if not wound_slots:
			if slot_state.has("emblem_id"):
				slot_state["emblem_id"] = StringName(String(slot_state["emblem_id"]))
			if slot_state.has("instance_id"):
				slot_state["instance_id"] = StringName(String(slot_state["instance_id"]))
		result.append(slot_state)
	return result


func _occupied_count(values: Array[Dictionary]) -> int:
	var count := 0
	for value: Dictionary in values:
		if not value.is_empty():
			count += 1
	return count


func _fit_status_slot_array(values: Array[Dictionary], capacity: int) -> Array[Dictionary]:
	if values.size() <= capacity:
		values.resize(capacity)
		return values
	var result := OwnedCard._empty_slot_array(capacity)
	var next_index := 0
	for state: Dictionary in values:
		if state.is_empty() or next_index >= capacity:
			continue
		result[next_index] = state.duplicate(true)
		next_index += 1
	return result


func _decode_number_dictionary(data: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for key: Variant in data:
		result[StringName(String(key))] = data[key]
	return result


func _decode_bool_array(data: Array) -> Array[bool]:
	var result: Array[bool] = []
	for value: Variant in data:
		result.append(bool(value))
	return result


func _decode_int_array(data: Array) -> Array[int]:
	var result: Array[int] = []
	for value: Variant in data:
		result.append(int(value))
	return result


func _decode_reward_state(data: Dictionary) -> Dictionary:
	var requests: Array[Dictionary] = []
	for value: Variant in data.get("pending_random_card_requests", []) as Array:
		if not value is Dictionary:
			continue
		var request := (value as Dictionary).duplicate(true)
		for key: String in ["entry_id", "battle_instance_id", "effect_id"]:
			request[key] = StringName(String(request.get(key, "")))
		requests.append(request)
	var emblem_instances: Array[Dictionary] = []
	for value: Variant in data.get("pending_emblem_instances", []) as Array:
		if not value is Dictionary:
			continue
		var entry := (value as Dictionary).duplicate(true)
		for key: String in ["entry_id", "battle_instance_id", "emblem_instance_id", "emblem_id"]:
			entry[key] = StringName(String(entry.get(key, "")))
		emblem_instances.append(entry)
	var ground_items: Array[Dictionary] = []
	for value: Variant in data.get("pending_ground_items", []) as Array:
		if value is Dictionary: ground_items.append((value as Dictionary).duplicate(true))
	return {"mining_totals": data.get("mining_totals", [0, 0]), "gold": int(data.get("gold", 0)), "pending_random_card_requests": requests, "pending_emblem_instances": emblem_instances, "pending_ground_items": ground_items, "pending_next_level_from_id": StringName(String(data.get("pending_next_level_from_id", "")))}


func _encode_committed_battles(state: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for battle_id: Variant in state:
		if bool(state[battle_id]):
			result.append(String(battle_id))
	result.sort()
	return result


func _decode_committed_battles(values: Array) -> Dictionary:
	var result: Dictionary = {}
	for value: Variant in values:
		var battle_id := StringName(String(value))
		if not battle_id.is_empty():
			result[battle_id] = true
	return result


func _json_safe(value: Variant) -> Variant:
	match typeof(value):
		TYPE_STRING_NAME:
			return String(value)
		TYPE_DICTIONARY:
			var result: Dictionary = {}
			for key: Variant in value as Dictionary:
				result[String(key)] = _json_safe((value as Dictionary)[key])
			return result
		TYPE_ARRAY:
			var result: Array = []
			for item: Variant in value as Array:
				result.append(_json_safe(item))
			return result
		_:
			return value


func _failure(reason: String) -> Dictionary:
	return {"success": false, "reason": reason}
