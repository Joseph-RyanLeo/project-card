extends SceneTree

const KNIGHT = preload("res://resources/cards/heavy_knight.tres")
const E = CardData.ElementType
const A = CardData.ActionType
var battle: BattleController
var failures := 0
var checks := 0
var sequence := 0
var shots: Array[BattleEffectEvent] = []


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func card(names: Array, definition: CardData = KNIGHT, reveal := true) -> OwnedCard:
	var owned := OwnedCard.new()
	sequence += 1
	owned.initialize(definition, StringName("rare_test_%d" % sequence), sequence)
	owned.resolved_runes.assign([E.WATER, E.WATER, E.WATER])
	for symbol: String in names:
		owned.rare_runes.append({"name":symbol, "level":3 if symbol in OwnedCard.RARE_III else 2})
	if reveal:
		for i: int in 3: owned.reveal_rune(i)
	return owned


func start(owned: OwnedCard, enemy: OwnedCard = null, item: OwnedCard = null, timed := false) -> BattleSquadState:
	if battle != null:
		battle.clear_battle()
		battle.free()
	battle = BattleController.new()
	root.add_child(battle)
	battle.use_projectile_timing = timed
	var squad := SquadData.from_owned_card(owned)
	if item != null: squad.equip_item(item)
	if enemy == null: enemy = card([])
	battle.start_battle([{"squad_data":squad,"row_key":&"player_front","formation_index":0}], [{"squad_data":SquadData.from_owned_card(enemy),"row_key":&"enemy_front","formation_index":0}], 42, false, &"rare_test")
	for state: BattleSquadState in battle.get_all_states(): state.remaining_cooldown = 60.0
	shots.clear()
	battle.projectile_launched.connect(func(event: BattleEffectEvent): shots.append(event))
	return battle.player_states[0]


func distribution() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9102
	var owned := card([])
	for enemy: bool in [false, true]:
		var counts := [0, 0, 0]
		var names := {}
		var tasks := [0, 0, 0, 0, 0, 0]
		for trial: int in 40000:
			rng.randi()
			owned.roll_rare_runes(rng, enemy)
			for i: int in 3:
				counts[owned.revealed_rune_level(i)-1] += 1
				var symbol := owned.active_rare_name(i)
				if symbol != "": names[symbol] = true
				if symbol == "密令": tasks[owned.rare_runes[i].mission] += 1
		print("敌方" if enemy else "玩家", counts, " 密令", tasks)
		check(abs(counts[1] - 6000) < 400 and (counts[2] == 0 if enemy else abs(counts[2] - 1200) < 150), "等级分布")
		check(names.size() == (10 if enemy else 16) and tasks.min() > 0, "图案与密令覆盖")


func acquisition() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 56
	var collection := OwnedCardCollection.new()
	var found := false
	for i: int in 80:
		var acquired := collection.create_card(KNIGHT, rng)
		if acquired.rare_runes.is_empty(): continue
		var original := acquired.rare_runes.duplicate(true)
		check(not acquired.rune_revealed.has(true), "获得时已定图案，尚未揭晓")
		for index: int in 3: acquired.reveal_rune(index)
		found = acquired.rare_runes[original.size()-1].name == original.back().name
		break
	check(found, "玩家入库抽取，揭晓沿用原图案")
	var builder := preload("res://scripts/flow/enemy_encounter_builder.gd").new()
	var seen := {}
	for seed_value: int in 80:
		var path := {"battle_seed":seed_value, "front":["heavy_knight"], "back":[]}
		var snapshot := builder.build(path, {KNIGHT.id:KNIGHT}, 3)
		for rune: Dictionary in snapshot.collection.cards[0].rare_runes:
			if not rune.is_empty(): seen[int(rune.level)] = true
	check(seen.keys() == [2], "遭遇构建实际产生 II 级且没有 III 级")
	var owned := card(["密令","邪异"])
	owned.rare_runes[0].mission = 5
	var save := preload("res://scripts/data/run_save_service.gd").new()
	var encoded: Dictionary = JSON.parse_string(JSON.stringify(save._encode_collection_state({"cards":[owned.capture_state()]})))
	var decoded := save._decode_collection_state(encoded, {String(KNIGHT.id):KNIGHT})
	var restored := OwnedCard.new()
	check(decoded.success and restored.restore_state(decoded.state.cards[0]) and restored.rare_runes == owned.rare_runes and restored.get_effective_base_value() == 2, "密令和邪异读档不重抽、不重复减半")
	encoded.cards[0].rare_runes[0].mission = 6
	check(not save._decode_collection_state(encoded, {String(KNIGHT.id):KNIGHT}).success, "拒绝越界密令")


func run() -> void:
	distribution()
	acquisition()
	var owned := card(["星币", "星币", "宝石"], KNIGHT, false)
	check(owned.active_rare_name(0) == "" and owned.revealed_rune_level(0) == 0, "未刮不泄露")
	check(owned.reveal_rune(0) == 3 and owned.reveal_rune(1) == 9 and owned.reveal_rune(2) == 9 and owned.reveal_rune(2) == 0, "星币补发和宝石单卡攻击")
	check(RunScoreService.card_score(owned).parts.runes == 548, "宝石声望")
	check(RunScoreService.card_score(owned, [2]).parts.runes == 48, "堆叠遮挡宝石只计基础声望")
	owned.set_rune_sticker(2, {"emblem_id":"火贴纸","element":0})
	check(RunScoreService.card_score(owned).parts.runes == 48, "贴纸暂停宝石额外收益")
	owned = card(["星币","宝石"], KNIGHT, false)
	check(owned.reveal_rune(0, [0]) == 0 and owned.reveal_rune(1, [0,1]) == 0 and owned.reveal_rune(2, [0]) == 0, "被堆叠遮挡的星币和宝石不发金币")
	owned = card(["王冠"])
	for element: int in 5:
		owned.resolved_runes[0] = element
		var slots := SquadData.from_owned_card(owned).get_visible_rune_slots()
		slots.resize(1)
		var values: Array = []
		for stat: StringName in [&"zeal",&"max_health",&"base_armor",&"target_priority",&"reinforcement"]:
			values.append(SquadData.sum_rune_stat_bonus(slots, stat))
		check(values == [[6,0,0,0,0],[0,6,0,0,0],[0,0,9,0,0],[0,3,3,3,0],[0,0,0,-3,6]][element], "王冠 %d" % element)
	owned = card(["邪异"])
	check(owned.get_effective_base_value() == 2 and owned.get_effective_max_health() == 3 and owned.get_effective_base_armor() == 4, "邪异向上取整")
	owned.rune_revealed[0] = false
	owned.reveal_rune(0)
	var state := start(owned)
	check(state.get_action_base_value() == 1 and battle.player_states.size() == 2 and battle.player_states[1].get_action_base_value() == 1, "邪异重复减半与继承")
	battle.rare.copy_rush(battle.player_states[1])
	check(battle.player_states.size() == 2, "副本不递归")
	var item := OwnedCard.new()
	item.initialize(preload("res://resources/cards/emberbrand_sword.tres"), &"item", 1)
	state = start(card(["宝剑","巫帽","锻台"]), null, item)
	var base := state.squad_data.get_effective_action_base_value()
	check(state.get_action_base_value() == base + 2 and state.get_zeal_layers() == state.squad_data.get_equipment_zeal_delta() + 1, "宝剑与锻台")
	state.set_runtime_action_type(A.MAGIC)
	check(state.get_action_base_value() == base + 4, "巫帽与锻台")
	state.mask_rune_slot(KNIGHT, 1)
	check(state.get_action_base_value() == base + 1, "遮蔽巫帽")
	state = start(card(["披风","十字","十字"]))
	check(state.get_protection_count() == 1 and state.consume_protection() and not state.consume_protection(), "披风一次")
	var hp := state.get_max_health()
	state.current_health -= 1
	state.apply_healing_exact(5, state)
	check(state.current_health == hp + 4 and state.get_max_health() == hp + 4, "十字只转换一次")
	state = start(card(["骷髅"], preload("res://resources/cards/styx_funeral_soul.tres")))
	check(state.alive and state.get_display_action_value() == 6, "骷髅存活触发遗愿")
	for mode: int in 3:
		owned = card(["怀表","圣杯"])
		if mode == 2: owned.resolved_runes.assign([E.FIRE,E.WATER,E.WOOD])
		state = start(owned)
		var original := state.get_display_action_value()
		if mode == 1:
			state.mask_rune_slot(KNIGHT, 0)
			state.set_runtime_rune_override(KNIGHT, 1, E.FIRE)
		if mode == 2:
			state.set_runtime_rune_override(KNIGHT, 0, E.WATER)
		for unit: BattleSquadState in battle.get_all_states(): unit.apply_sleep(&"timing_test", 12.0)
		state.current_health = state.get_max_health() - 2
		battle.advance_time(7.9)
		check(original == (14 if mode == 2 else 3) and state.current_health < state.get_max_health(), "开场推迟 %d：%d" % [mode, original])
		battle.advance_time(0.2)
		check(state.get_display_action_value() == original + (0 if mode == 1 else 2 * state.current_armor) and (state.current_health == state.get_max_health()) == (mode != 1), "第8秒复查 %d：%d" % [mode, state.get_display_action_value()])
	state = start(card(["盾牌"]), card(["盾牌","盾牌"]))
	var target := battle.enemy_states[0]
	for i: int in 3:
		battle.launch_content_effect(battle.twisted_vein.make_event(state, target, 1, A.MAGIC, true, "攻击"))
	check(state.current_armor < 8 and target.current_armor < 8 and state.rare_slots("盾牌").size() == 1 and target.rare_slots("盾牌").is_empty(), "盾牌两枚与禁止反弹")
	var spell := battle.twisted_vein.make_event(null, state, 1, A.MAGIC, false, "法术")
	spell.source_owned_card_instance_id = &"spell"
	var armor := state.current_armor
	battle.launch_content_effect(spell)
	check(state.current_armor == armor and state.rare_slots("盾牌").is_empty(), "独立法术也触发盾牌")
	for timed: bool in [false,true]:
		state = start(card(["法杖","手铳"]), null, null, timed)
		var hits: Array[BattleEffectEvent] = []
		battle.effect_resolved.connect(func(event: BattleEffectEvent): hits.append(event))
		battle.enemy_states[0].current_armor = 900
		battle.execute_immediate_action(state, A.RANGED)
		battle.advance_time(5)
		var ranged := shots.filter(func(e: BattleEffectEvent): return e.is_base_action and e.action_type == A.RANGED)
		check(ranged.size() == 2 and ranged[1].formula.base_value == 1, "手铳额外行动 %s，发射%d" % [timed,ranged.size()])
		check(hits.filter(func(e: BattleEffectEvent): return e.log_qualifier == "法杖").size() == 2, "手铳也触发法杖")
		check(battle.enemy_states[0].current_armor < 900, "远程伤害")
	mission()
	battle.clear_battle()
	battle.free()
	print("稀有符文 ",checks," 项，",failures," 失败")
	quit(1 if failures else 0)


func mission() -> void:
	var collection := OwnedCardCollection.new()
	var owned := collection.create_card(KNIGHT)
	owned.resolved_runes.assign([E.WATER,E.WATER,E.WATER])
	owned.rune_revealed.fill(true)
	owned.rare_runes.assign([{"name":"密令","level":2,"mission":0},{"name":"密令","level":2,"mission":1}])
	var snapshot := BattlePreparationSnapshot.new()
	check(snapshot.initialize(&"rare_test", 42, collection, {}), "结算快照")
	start(owned)
	battle._finish_battle(BattleController.Result.PLAYER_VICTORY)
	var entries := battle.run_reward_ledger.get_entries()
	var wallet := RunRewardState.new()
	var journal := RunSettlementJournal.new()
	for repeat: int in 2:
		var result := BattleSettlementService.new().settle(snapshot, [], entries, collection, wallet, journal)
		check(result.success and wallet.gold == 10, "领取一次 %s" % str(result))
	owned = collection.get_by_instance_id(owned.instance_id)
	check(owned.revealed_rune_level(0) == 1 and owned.active_rare_name(1) == "密令", "仅完成槽转普通")
