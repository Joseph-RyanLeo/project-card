extends SceneTree

const OwnedCardScript = preload("res://scripts/data/owned_card.gd")
const ElementResolver = preload("res://scripts/battle/battle_element_resolver.gd")

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(value: bool, message: String) -> void:
	if value:
		print("PASS: " + message)
	else:
		failures += 1
		push_error(message)


func _run() -> void:
	var definition := (load("res://resources/cards/heavy_knight.tres") as CardData).duplicate(true) as CardData
	definition.runes = _runes([CardData.ElementType.WATER, CardData.ElementType.WATER, CardData.ElementType.WATER])
	var owned := OwnedCardScript.new() as OwnedCard
	owned.initialize(definition, &"hidden_rune_test", 0)
	var squad := SquadData.from_owned_card(owned)
	var slots := squad.get_visible_rune_slots()
	check(slots.size() == 3 and slots[0].element == -1 and bool(slots[0].hidden), "玩家未揭曉槽保留物理槽位並標記為隐藏断点")
	check(squad.get_rune_pattern_result().pattern_type == RunePatternResult.PatternType.CHAOS, "全部隐藏符文不组成牌型")
	check(squad.get_visible_rune_stat_bonus(&"max_health") == 0, "隐藏水符文不提供生命")
	owned.rune_revealed[0] = true
	owned.rune_revealed[2] = true
	var split_pattern := squad.get_rune_pattern_result()
	check(split_pattern.pattern_type == RunePatternResult.PatternType.CHAOS and split_pattern.get_element_count(CardData.ElementType.WATER) == 2, "水／隐藏／水保持槽位断点且不计隐藏元素")
	check(ElementResolver.get_element_groups(split_pattern).is_empty(), "隐藏断开的相同元素不会产生派生组")
	owned.rune_revealed[1] = true
	var triple_pattern := squad.get_rune_pattern_result()
	check(triple_pattern.pattern_type == RunePatternResult.PatternType.THREE_OF_A_KIND and triple_pattern.participating_indices == [0, 1, 2], "揭晓后相邻水符文恢复三相并保留正确索引")
	owned.rune_revealed[1] = false
	owned.set_rune_sticker(1, {"instance_id": "water_sticker", "emblem_id": "水贴纸", "element": CardData.ElementType.WATER})
	check(squad.get_visible_rune_stat_bonus(&"max_health") == 6 and not owned.rune_revealed[1], "元素贴纸直接生效但不改变底层揭晓状态")
	owned.set_rune_sticker(1, {})
	check(squad.get_visible_rune_stat_bonus(&"max_health") == 4 and not owned.rune_revealed[1], "移除元素贴纸后恢复已揭晓底层状态")
	_test_fire_and_dark()
	print("D2-7 hidden rune failures: ", failures)
	quit(1 if failures else 0)


func _test_fire_and_dark() -> void:
	var card := (load("res://resources/cards/ember_squire.tres") as CardData).duplicate(true) as CardData
	card.cooldown_seconds = 6.0
	card.runes.assign([CardData.ElementType.FIRE, CardData.ElementType.DARK, CardData.ElementType.FIRE])
	var owner := OwnedCard.new()
	owner.initialize(card, &"fire_dark_test", 0)
	owner.rune_revealed.fill(true)
	var squad := SquadData.from_owned_card(owner)
	check(squad.get_preview_action_value() == card.base_value + 2 and is_equal_approx(squad.get_preview_action_interval(), 5.0), "备战两火一暗只加2强化，4热诚将6秒缩至5秒")
	var view := preload("res://scenes/ui/CardView.tscn").instantiate() as CardView
	root.add_child(view)
	view.set_card_data(card)
	view.set_owned_card(owner)
	var point := view.rune_area_position + view.rune_slot_size * 0.5
	var fire: String = view.get_inspection_help(point).text
	var dark: String = view.get_inspection_help(point + Vector2(view.rune_slot_size.x + view.rune_spacing, 0)).text
	check(fire.contains("热诚 +2") and not fire.contains("强化") and dark.contains("强化 +2") and dark.contains("受击优先级 −1") and dark.contains("消耗"), "检视分别展示火热诚、暗强化和优先级")
	view.free()
	var basics: String = TaskCatalog.teaching_hint("tutorial:step:rune_basics").instruction
	var chaos: String = TaskCatalog.teaching_hint("rune_pattern:chaos").instruction
	check(basics.contains("火：热诚+2") and basics.contains("暗：强化+2") and chaos.contains("火＋2热诚") and chaos.contains("暗＋2强化"), "玩法教学与混沌说明使用新收益")
	var battle := BattleController.new()
	root.add_child(battle)
	var enemy := OwnedCard.new()
	enemy.initialize(card, &"fire_dark_target", 1)
	battle.start_battle([{"squad_data": squad, "row_key": &"player_front", "formation_index": 0}],
		[{"squad_data": SquadData.from_owned_card(enemy), "row_key": &"enemy_front", "formation_index": 0, "base_cooldown_override": 60.0}], 7101, false)
	var actor := battle.player_states[0]
	check(actor.get_zeal_layers() == 4 and actor.get_target_weight() == card.get_base_target_priority() - 1 and actor.get_display_action_value() == card.base_value + 2, "战中两火加4热诚，一暗加2强化且受击优先级减1")
	actor.advance_action_cooldown(2.5)
	actor.mask_rune_slot(card, 0)
	check(actor.get_zeal_layers() == 2 and is_equal_approx(actor.remaining_cooldown, 3.0 / 1.1), "遮蔽一火时按原有一半进度换算剩余冷却")
	actor.unmask_rune_slot(card, 0)
	check(is_equal_approx(actor.remaining_cooldown, 2.5), "恢复火热诚不重置进度")
	battle.resolve_next_batch()
	actor.mask_rune_slot(card, 1)
	actor.unmask_rune_slot(card, 1)
	check(actor.get_display_action_value() == card.base_value and actor.get_zeal_layers() == 4 and actor.get_target_weight() == card.get_base_target_priority() - 1, "行动后只消耗暗强化，解除遮蔽不补发，火热诚和暗减优先级仍生效")
	actor.set_runtime_rune_override(card, 0, CardData.ElementType.DARK)
	check(actor.get_zeal_layers() == 2 and actor.get_display_action_value() == card.base_value + 2, "火转暗即时获得一次强化")
	actor.set_runtime_rune_override(card, 0, CardData.ElementType.FIRE)
	check(actor.get_zeal_layers() == 4 and actor.get_display_action_value() == card.base_value, "暗转火停用未消耗强化并恢复热诚")
	battle.clear_battle()
	battle.free()


func _runes(values: Array[CardData.ElementType]) -> Array[CardData.ElementType]:
	return values
