extends SceneTree

const MAIN := preload("res://scenes/Main.tscn")
var catalog: Array[CardData] = []
var checks := 0
var failures := 0
var sequence := 0
var battle: BattleController


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + message)


func card(id: String) -> OwnedCard:
	sequence += 1
	var owned := OwnedCard.new()
	owned.initialize(load("res://resources/cards/%s.tres" % id), StringName("styx_test:%d" % sequence), sequence)
	return owned


func formation(ids: Array[String], row: StringName, equipment: String = "") -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: String in ids:
		var squad := SquadData.from_owned_card(card(id))
		if result.is_empty() and not equipment.is_empty():
			squad.equip_item(card(equipment))
		result.append({"squad_data":squad, "row_key":row, "formation_index":result.size()})
	return result


func start(players: Array[String], enemies: Array[String], player_item: String = "", enemy_item: String = "", spells: Array[OwnedCard] = [], resources: Array[OwnedCard] = [], timed := false) -> void:
	start_formations(formation(players, &"player_front", player_item), formation(enemies, &"enemy_front", enemy_item), spells, resources, timed)


func start_formations(players: Array[Dictionary], enemies: Array[Dictionary], spells: Array[OwnedCard] = [], resources: Array[OwnedCard] = [], timed := false) -> void:
	if battle != null:
		battle.clear_battle()
		battle.free()
	battle = BattleController.new()
	root.add_child(battle)
	battle.use_projectile_timing = timed
	battle.start_battle(players, enemies, 87621, false, &"", spells, [], resources, [], catalog)
	for _step: int in 10:
		if not battle._opening_spell_active: break
		battle.advance_time(BattleController.OPENING_SPELL_PRESENTATION_SECONDS)
	check(not battle._opening_spell_active, "开局法术队列完成")


func hit(source: BattleSquadState, target: BattleSquadState, amount: float) -> BattleEffectEvent:
	var event := battle.twisted_vein.make_event(source, target, amount, CardData.ActionType.MAGIC, false, "测试原始伤害")
	event.is_base_action = true
	battle._apply_effect_event(event)
	return event


func stack(members: Array[OwnedCard], layout := SquadData.TwoCardLayout.EXPANDED) -> SquadData:
	var cards: Array[CardData] = []
	for owner: OwnedCard in members:
		if cards.has(owner.get_battlefield_card()):
			owner.assign_distinct_battlefield_card()
		cards.append(owner.get_battlefield_card())
	var squad := SquadData.from_cards(cards, layout)
	for index: int in members.size():
		squad.bind_owned_card(cards[index], members[index])
	return squad


func test_catalog() -> void:
	var main := MAIN.instantiate()
	main.short_maze_enabled = false
	main.run_save_path = "/private/tmp/project-card-styx-test-%d.json" % OS.get_process_id()
	root.add_child(main)
	await process_frame
	var registry: Dictionary = main._build_card_definition_registry(true)
	var resources: Array[CardData] = main._get_resource_definitions()
	var totals := [0, 0, 0, 0]
	for def: CardData in registry.values():
		if def.pack_id != &"styx_tomb": continue
		catalog.append(def)
		totals[def.card_type] += 1
		check(main._find_developer_card_definition(def.display_name) == def, "开发者入口可查 " + def.display_name)
		if def.card_type == CardData.CardType.RESOURCE:
			check(def.effect_text.is_empty() and def.content_effect.is_empty() and not resources.has(def), "资源只建卡 " + def.display_name)
		else: check(not def.effect_text.is_empty(), "卡面有说明 " + def.display_name)
	print("冥河分类 ", totals)
	check(totals == [34, 17, 8, 3] and catalog.size() == 62, "审阅61张和从者之棺")
	check(main.ordinary_shop_service._eligible_cards(catalog, []).is_empty(), "不混入普通卡池")
	main.queue_free()
	await process_frame


func test_sacrifice() -> void:
	start(["styx_royal_coffin"], ["forest_chief"])
	check(not battle.player_states[0].alive and battle.player_states.size() == 2, "零祭品直接开棺")
	var lord := battle.player_states[-1]
	check(lord.get_effect_source().id == &"styx_ashmar" and battle.styx.emblems(lord).is_empty(), "未献祭不加纹章")
	start(["styx_royal_coffin","styx_ghoul","styx_ghoul"], ["styx_ghoul","styx_ghoul","styx_ghoul","forest_chief"], "", "", [card("styx_sacrifice")])
	var box := battle.player_states[0]
	check(battle.styx.tributes.size() == 5 and box.alive and box.is_sleeping(0), "开局5名祭品、王棺休眠")
	var marks := {}
	for t: BattleSquadState in battle.styx.tributes:
		var mark: StringName = battle.styx.tributes[t]
		marks[mark] = true
		check(not battle.styx.boss(t), "排除首领")
		if not t.is_banished: check(t.has_unmasked_wound(mark) and t.has_targeting_keyword(&"dazzling"), "烙印占槽并耀眼")
	check(marks.size() == 5, "烙印无放回")
	var first: BattleSquadState = battle.styx.tributes.keys()[0]
	first.is_banished = false
	first.current_health = 0
	battle._finalize_batch()
	check(box.alive and battle.styx.completed.size() == 1, "一个祭品完成")
	box.current_health = 0
	battle._finalize_batch()
	lord = battle.player_states[-1]
	check(lord.get_effect_source().id == &"styx_ashmar" and battle.styx.emblems(lord).size() == 1, "提前开棺只获已完成的一种纹章")
	check(lord.current_armor == lord.squad_data.get_effective_base_armor() + 10, "每枚来源纹章额外10甲")
	start(["styx_ghoul"], ["forest_chief"], "styx_incense")
	var actor := battle.player_states[0]
	check(battle.styx.inflict(actor, &"禁制烙印"), "禁制合法")
	var maximum := actor.get_max_health()
	battle.styx.rush(actor)
	check(not battle.styx.active(actor, &"styx_ghoul") and actor.get_max_health() == maximum * 2 and actor.equipped_card_is(&"styx_incense"), "禁制只封本体，烙印突击和装备保留")
	start(["styx_ashmar"], ["forest_chief","forest_chief"])
	lord = battle.player_states[0]
	lord.squad_data.get_effect_source_instance().set_emblem_slot(0, {"emblem_id":&"凋零之源","instance_id":&"test_wither"})
	var t := battle.enemy_states[0]
	for i in 2: hit(lord, t, 1)
	var bounce := battle.twisted_vein.make_event(lord, t, 1, CardData.ActionType.MAGIC, false, "扩散")
	battle._apply_effect_event(bounce)
	check(t.current_health > 0, "派生不推进凋零")
	hit(lord, t, 1)
	check(t.current_health <= 0, "第三次主命中消灭")
	battle._finalize_batch()
	check(lord.get_display_action_value() == 9, "凋零击杀增值")


func test_items() -> void:
	var left := card("styx_ghoul")
	left.apply_permanent_growth(OwnedCard.STAT_BASE_VALUE, 3)
	var team := stack([left, card("styx_guard_soul")])
	team.equip_item(card("styx_phantom_pendant"))
	start_formations([{"squad_data":team,"row_key":&"player_front","formation_index":0}], formation(["forest_chief"], &"enemy_front"))
	check(battle.player_states.size() == 2, "幻影只复制一次")
	var clone := battle.player_states[-1]
	check(clone.squad_data.horizontal_cards.size() == 2 and clone.equipped_card_is(&"styx_phantom_pendant"), "幻影保留堆叠和吊坠")
	var expected_health := ceili((16 + clone.get_active_rune_stat_bonus(&"max_health")) * 0.5)
	check(clone.get_max_health() == expected_health and clone.get_action_value_without_reinforcement() == 3, "幻影含成长和显现符文生命再减半，暗强化单独结算")
	check(not clone.has_active_rune_slots() and not battle.player_states[0].has_active_rune_slots(), "幻影保留原小队未刮状态")
	check(clone.squad_data.get_action_source_instance() != left, "复制品不与原卡共享实例")
	start(["styx_ghoul"], ["forest_chief"], "styx_rest_ring")
	var original := battle.player_states[0]
	original.current_health = 0
	battle._finalize_batch()
	check(battle.player_states[-1].get_effect_source().id == &"styx_servant_coffin", "安息棺入场")
	battle.player_states[-1].current_health = 0
	battle._finalize_batch()
	check(original.alive and original.current_health == original.get_max_health() and original.squad_data.get_equipped_item() == null, "原实例满血复归且无戒指")
	start(["styx_crawler"], ["forest_chief"], "styx_crystal_leg")
	var bearer := battle.player_states[0]
	bearer.grant_protection(&"test", 1)
	var e := battle.twisted_vein.make_event(battle.enemy_states[0], bearer, 9, CardData.ActionType.MELEE, true, "近战")
	battle._apply_effect_event(e)
	check(bearer.current_armor == 3 and bearer.get_protection_count() == 1 and bearer.get_zeal_layers() == -1, "近战免疫仍命中，保留保护")
	battle._finalize_batch()
	check(battle.enemy_states[0].current_health < 20, "免疫仍触发爬行者反击")
	start(["styx_guard_soul","styx_red_tear"], ["forest_chief"], "styx_crown")
	bearer = battle.player_states[0]
	bearer.current_health = 2
	var healer := battle.player_states[1]
	var action := battle._build_action(healer, battle.get_all_states(), CardData.ActionType.HEAL)
	check(action.target == bearer, "低品级治疗仍优先重伤金冠")
	start(["styx_blood_flower","styx_red_tear"], ["forest_chief"], "styx_blood_ring")
	var flower := battle.player_states[0]
	flower.current_health -= 3
	flower.apply_healing_exact(2, flower)
	check(flower.get_max_health() == 15, "排除自身小队回血")
	var enemy := battle.enemy_states[0]
	enemy.current_health -= 3
	enemy.apply_healing_exact(6, enemy)
	check(flower.get_max_health() == 18 and flower.current_health == 14, "他队自疗按有效值增加空白生命")
	battle.silvermoon.set_aura(flower, BattleModifier.Stat.MAX_HEALTH, 3, &"test")
	battle.silvermoon.set_aura(flower, BattleModifier.Stat.MAX_HEALTH, 0, &"test")
	battle.silvermoon.set_aura(flower, BattleModifier.Stat.MAX_HEALTH, 3, &"test")
	check(battle.styx.pending_damage.size() == 3, "血花戒重复光环重新触发且入场不触发")


func test_spells() -> void:
	start(["styx_frost_warrior","styx_digger"], ["forest_chief"], "", "", [card("styx_bone_domain"),card("styx_frozen_bone")])
	battle.advance_time(4)
	check(battle.styx.piles().size() >= 1, "白骨领域每4秒放置")
	var count := battle.styx.piles().size()
	battle.player_states[0].current_health = 0
	battle._finalize_batch()
	check(battle.styx.piles().is_empty() and battle.styx.delayed_summons.size() == 1, "冰封骨采完并排队")
	battle.elapsed_seconds += 10
	battle.styx.process_due()
	check(battle.styx.frost_count == count, "延迟召唤按开采数量计数")
	start(["styx_ghoul"], ["forest_chief"], "", "", [card("styx_requiem"),card("styx_plague_breath")])
	var summoned := battle.summon_content_minion(battle.player_states[0], battle.styx.WARRIOR)
	check(summoned.get_display_action_value() == 6, "首召获得5点数值，霜骨不计自己")
	check(battle.enemy_states[0].current_health < 20 and battle.enemy_states[0].has_unmasked_active_injury(), "疫病吐息命中并附伤")
	battle.execute_immediate_action(summoned, CardData.ActionType.MELEE)
	battle._finalize_batch()
	check(not summoned.alive and battle.styx.piles().size() == 1, "安魂仪式行动后真死并造堆")
	start(["styx_ghoul","styx_frost_warrior"], ["styx_ghoul","forest_chief"], "", "", [card("styx_river_power")])
	var victim := battle.player_states[1]
	for i in 3:
		victim.current_health = 0
		battle._finalize_batch()
		if i < 2: check(battle.revive_state_at_original_position(victim, 1), "计数测试复归")
	check(battle.styx.undead_deaths == 5 and battle.player_states[0].life_generation == 1 and battle.enemy_states[0].life_generation == 1, "同一亡灵三次死亡触发全场消灭和复归")
	start(["styx_ghoul"], ["forest_chief"], "", "", [card("styx_blood_blessing")])
	battle.elapsed_seconds = 9.9
	battle._resolve_due_prepared_spells()
	check(battle.player_states[0].get_max_health() == 8, "准备时间未到")
	battle.elapsed_seconds = 10.0
	battle._resolve_due_prepared_spells()
	check(battle.player_states[0].get_max_health() == 1 and battle.enemy_states[0].current_health < 20, "准备10秒后降至1并行动")


func test_plagues() -> void:
	start(["styx_pathogen","styx_plague_source"], ["forest_chief"])
	var host := battle.player_states[0]
	var source := battle.player_states[1]
	var owner := host.squad_data.get_effect_source_instance()
	for i in 2: check(battle.styx.inflict(host, &"冰寒疫病"), "相同疫病独立占槽")
	check(not battle.styx.inflict(host, &"鲜血疫病") and host.get_display_action_value() == 7, "整队满槽不替换、病原体逐枚计")
	check(source.get_zeal_layers() == 4, "全场疫病热诚")
	battle.advance_time(1.0)
	host.squad_data.equip_item(card("styx_orb"))
	battle.recalculate_logical_layout()
	check(source.get_zeal_layers() == 0 and host.get_display_action_value() == 1, "宝珠抑制现有疫病")
	battle.advance_time(1.5)
	host.squad_data.unequip_item()
	battle.advance_time(0.6)
	check(host.current_armor == 0, "暂停时长不补跳")
	battle.advance_time(0.4)
	check(host.current_armor == 2 and host.get_zeal_layers() == -2, "恢复剩余1秒并独立跳两次")
	battle.clear_battle()
	check(owner.wound_slots.all(func(slot: Dictionary) -> bool: return slot.is_empty()), "临时疫病不带出战斗")
	start(["styx_ghoul"], ["forest_chief"], "styx_orb")
	host = battle.player_states[0]
	check(not battle.styx.inflict(host), "宝珠阻止新疫病")
	host.squad_data.unequip_item()
	battle.styx.inflict(host, &"朽坏疫病")
	check(host.current_health == 1 and host.get_max_health() == 1 and host.apply_armor_exact(3) == 0, "朽坏锁生命并阻止获甲")
	start(["styx_ghoul","styx_musician","styx_guard_soul"], ["styx_mourning_soul"])
	var ghoul := battle.player_states[0]
	check(ghoul.get_display_action_value() == 3, "两侧同种族的乡邻与哀悼光环相抵")
	battle.player_states[2].is_banished = true
	battle.recalculate_logical_layout()
	check(ghoul.get_display_action_value() == 2, "乡邻缺失一侧就撤销")
	start(["styx_gravedigger","styx_ghoul"], ["forest_chief"], "", "styx_incense")
	ghoul = battle.player_states[1]
	check(battle._build_action(ghoul, battle.get_all_states(), CardData.ActionType.MELEE).target == battle.player_states[0], "强制锁定己方掘墓者")
	var killer := battle.enemy_states[0]
	hit(killer, battle.player_states[0], 99)
	battle._finalize_batch()
	check(killer.equipped_card_is(&"styx_incense") and battle.run_reward_ledger.get_entries().any(func(entry: Dictionary) -> bool: return entry.effect_id == &"styx_gravedigger" and entry.side == 1), "击杀方已有装备只获得，不替换")
	start(["styx_ferry_soul"], ["styx_guard_soul","forest_chief"])
	var target := battle.enemy_states[0]
	target.current_health = 7
	battle.styx.echo(battle.player_states[0])
	check(target.is_banished and battle.styx.has_survivors(1), "放逐避开首领")
	battle.elapsed_seconds = 4
	battle.silvermoon.process_due()
	check(not target.is_banished and target.current_health == 7, "冥河放逐返回不回血")
	start(["styx_ghoul","styx_funeral_soul","styx_guard_soul"], ["forest_chief"], "styx_scalpel")
	check(battle.player_states[0].get_display_action_value() == 6 and battle.player_states[2].get_display_action_value() == 6, "解剖刀基础+1，代触发殉葬亡魂使全队+2")
	check(battle._death_history.is_empty() and battle.get_living_states(0).size() == 3, "解剖刀代触发遗愿不伪造死亡")
	start(["styx_ghoul","styx_red_tear"], ["forest_chief"], "styx_bone_wand")
	battle.styx.echo(battle.player_states[0])
	var recruit := battle.player_states[-1]
	check(battle.player_states.size() == 3 and not recruit.get_effect_source().is_derived and recruit.has_unmasked_wound(&"识咒"), "按卡池召唤非衍生亡灵并占槽")
	for key: StringName in EmblemLibraryData.STYX_EFFECTS:
		var emblem := String(key).ends_with("之源")
		var kind := CardSlotLayout.Kind.EMBLEM if emblem else CardSlotLayout.Kind.WOUND
		var hint := EmblemLibraryData.get_tooltip(key) if emblem else EmblemLibraryData.get_wound_tooltip(key)
		check(StatusIndicatorStyle.get_texture(kind, key) != null and hint.begins_with(String(key) + "\n"), "专属状态有图标和说明 " + String(key))


func duel(players: Array[String], enemies: Array[String], player_item: String, enemy_item: String, spells: Array[OwnedCard], hostile: Array[OwnedCard], seed_value: int) -> Array:
	if battle != null:
		battle.clear_battle()
		battle.free()
	battle = BattleController.new()
	root.add_child(battle)
	battle.use_projectile_timing = true
	var events: Array = []
	battle.projectile_launched.connect(func(e: BattleEffectEvent): events.append(e.launch_sequence))
	battle.start_battle(formation(players, &"player_front", player_item), formation(enemies, &"enemy_front", enemy_item), seed_value, false, &"", spells, hostile, [], [], catalog)
	for step in 5000:
		if not battle.resolve_next_batch(): break
		if battle.current_result != BattleController.Result.NONE: break
	var summary := [battle.current_result, snappedf(battle.elapsed_seconds, 0.001), events.size(), battle._death_history.size(), battle.styx.frost_count]
	print("冥河实战 ", seed_value, " 结果、秒数、弹道、阵亡、霜骨召唤 ", summary)
	check(battle.current_result != BattleController.Result.NONE and events.size() > 0, "实战在时间预算内完成")
	return summary


func test_real_battle() -> void:
	var boss := duel(["forest_chief","styx_ghoul","styx_red_tear"], ["styx_royal_coffin","styx_red_bone","styx_crawler","styx_pathogen"], "styx_stele_blade","", [], [card("styx_sacrifice")], 31866)
	check(battle.enemy_states.any(func(s: BattleSquadState) -> bool: return s.get_effect_source().id == &"styx_ashmar"), "实战王棺开出阿什玛尔并完成结算")
	var replay := duel(["forest_chief","styx_ghoul","styx_red_tear"], ["styx_royal_coffin","styx_red_bone","styx_crawler","styx_pathogen"], "styx_stele_blade","", [], [card("styx_sacrifice")], 31866)
	check(boss == replay, "同种子复现首领战")
	duel(["styx_frost_shaper","styx_digger","styx_bone_fiend","styx_red_tear"], ["styx_zombie","styx_bloated","styx_ghoul","styx_noble_soul"], "styx_flute","styx_rest_ring", [card("styx_bone_domain"),card("styx_frozen_bone"),card("styx_spirit_arrow")], [card("styx_river_power"),card("styx_plague_breath")], 3179)
	duel(["styx_lich","styx_blood_flower","styx_summoner","styx_ferry_soul"], ["styx_bone_collector","styx_plague_source","styx_banshee","styx_sarcophagus"], "styx_frozen_sword","styx_bell", [card("styx_blood_blessing"),card("styx_bone_domain")], [card("styx_requiem")], 7173)


func test_complete_sacrifice() -> void:
	start(["styx_royal_coffin", "styx_pathogen", "styx_pathogen"], ["forest_chief", "styx_pathogen", "styx_pathogen", "styx_pathogen"], "", "", [card("styx_sacrifice")])
	var box := battle.player_states[0]
	check(battle.styx.tributes.size() == 5, "足够祭品时五种烙印均出现")
	for s: BattleSquadState in battle.styx.tributes.keys():
		s.is_banished = false
		s.current_health = 0.0
	battle._finalize_batch()
	var lord := battle.player_states[-1]
	check(not box.alive and lord.get_effect_source().id == &"styx_ashmar", "最后一批祭品阵亡后开棺")
	check(battle.styx.emblems(lord).size() == 5 and lord.current_armor == lord.squad_data.get_effective_base_armor() + 50, "五枚来源纹章合计额外50甲")
	var target := battle.enemy_states[0]
	var miss := battle.twisted_vein.make_event(lord, target, 1, CardData.ActionType.MELEE, true, "目标丢失")
	miss.is_base_action = true
	target.is_banished = true
	battle._resolve_arrived_event(miss)
	target.is_banished = false
	check(miss.missed and not battle.styx.confused.has(target) and not target.card_effects_suppressed(), "落空不施加混乱或禁制")
	hit(target, lord, 1)
	var reply := hit(lord, target, 1)
	check(reply.effective_amount == 2 and target.card_effects_suppressed() and battle.styx.confused.has(target), "报业反击翻倍并施加禁制和混乱")
	battle.elapsed_seconds += 4
	battle.styx.process_due()
	check(not target.card_effects_suppressed(), "禁制满4秒后恢复")


func test_summon_runes() -> void:
	var soul := card("styx_guard_soul")
	var bone := card("forest_bone_creature")
	var rng := RandomNumberGenerator.new()
	rng.seed = 87621
	var counts := [0, 0, 0, 0]
	var singles := [0, 0, 0]
	soul.rare_runes.assign([{"name":"王冠","level":3}])
	bone.rare_runes.assign([{"name":"宝剑","level":2}])
	for sample: int in 100000:
		var unit := soul if sample % 2 == 0 else bone
		BattleRules.roll_summon_runes(unit, rng)
		var count := unit.rune_revealed.count(true)
		counts[count] += 1
		if count == 1: singles[unit.rune_revealed.find(true)] += 1
	print("战中临时召唤符文 0～3 枚分布（10 万次）：", counts)
	check(soul.rare_runes.is_empty() and bone.rare_runes.is_empty(), "新召唤物只保留一级符文")
	var expected := [50000, 30000, 15000, 5000]
	for count: int in counts.size():
		check(absi(counts[count] - expected[count]) < 800, "战中临时召唤显现 %d 枚符文的概率" % count)
	for frequency: int in singles:
		check(absi(frequency - 10000) < 500, "单枚显现均匀落在三个符文槽")

	var builder := preload("res://scripts/flow/enemy_encounter_builder.gd").new()
	var path := {"front": ["styx_guard_soul", "styx_zombie"], "back": [], "battle_seed": 87621}
	var registry := {soul.card_data.id: soul.card_data, &"styx_zombie": card("styx_zombie").card_data}
	var early: Array = builder.build(path, registry, 0).collection.cards
	var late: Array = builder.build(path, registry, 3).collection.cards
	check(early[0].rune_revealed.count(true) == 0 and late[0].rune_revealed.count(true) == 3, "预设敌阵中的衍生亡魂也按关卡显现")
	check(early[1].rune_revealed.count(true) == 0 and late[1].rune_revealed.count(true) == 3, "普通敌人继续按关卡显现")

	start(["ember_squire"], ["ember_squire"])
	for source: BattleSquadState in [battle.player_states[0], battle.enemy_states[0]]:
		for definition: CardData in [soul.card_data, bone.card_data]:
			var total := 0
			for i: int in 3:
				var summoned := battle.summon_content_minion(source, definition)
				var revealed := summoned.squad_data.get_effect_source_instance().rune_revealed
				total += revealed.count(true)
				check(summoned.has_active_rune_slots() == revealed.has(true), "战斗只计入显现的符文")
			check(total < 9, "双方临时召唤均按概率显现：" + definition.display_name)

	start(["styx_guard_soul"], ["ember_squire"])
	var temp := battle.summon_content_minion(battle.player_states[0], bone.card_data)
	var owner := temp.squad_data.get_effect_source_instance()
	var revealed_before := owner.rune_revealed.duplicate()
	var elements_before := owner.resolved_runes.duplicate()
	for restore: bool in [false, true]:
		temp.current_health = 0
		battle._finalize_batch()
		check(not temp.alive, "临时单位阵亡")
		if restore:
			battle.styx.to_restore[temp] = true
			battle.styx.restore_dead()
		else:
			check(battle.revive_state_at_original_position(temp, 1), "原位复活临时随从")
		var returned := temp.squad_data.get_effect_source_instance()
		check(temp.alive and returned == owner and returned.rune_revealed == revealed_before and returned.resolved_runes == elements_before, "复活与重新召唤都保留原实例的符文和显现位置")


func test_frost_and_resources() -> void:
	start(["styx_frost_warrior"], ["styx_guard_soul"])
	var original := battle.player_states[0]
	var copy := battle.summon_content_minion(battle.enemy_states[0], battle.styx.WARRIOR)
	check(original.get_display_action_value() == 2 and original.current_armor == 3 and battle.styx.frost_count == 1, "敌方成功召唤也计入")
	check(copy.modifiers.get_additive(BattleModifier.Stat.ACTION_VALUE) == 0, "首次被召唤者不吃自己的加成")
	var profile := ProfileProgress.new()
	profile.run.frost_summons = battle.styx.frost_count
	var restored := ProfileProgress.new()
	check(restored.restore_state(profile.capture_state()), "霜骨计数可随存档恢复")
	var snapshot := restored.capture_state()
	snapshot.run.erase("frost_summons")
	var legacy := ProfileProgress.new()
	check(legacy.restore_state(snapshot) and legacy.run.frost_summons == 0, "旧档默认零次")
	battle.clear_battle()
	battle.start_battle(formation(["styx_frost_warrior"], &"player_front"), formation(["styx_guard_soul"], &"enemy_front"), 17, false, &"", [], [], [], [], catalog, [], {}, restored.run)
	check(battle.player_states[0].get_display_action_value() == 2 and battle.player_states[0].current_armor == 3, "下一场读取上一场霜骨召唤计数")
	start(["styx_stacked_bones","styx_bone_fiend"], ["forest_chief"], "", "", [], [card("styx_bones")])
	var sleeper := battle.player_states[0]
	sleeper.current_armor = 1
	battle.styx.echo(battle.player_states[1])
	check(sleeper.current_armor == 0 and battle.styx.piles().size() == 1, "叠叠骨可用最后一点甲造新堆")
	check(battle.player_states.size() == 3 and battle.styx.soul(battle.player_states[2]), "噬骨灵魔吞噬后随机召唤亡魂")
	check(battle.run_reward_ledger.get_entries().is_empty(), "资源不产生旧版收益")
	start(["styx_guard_soul"], ["styx_gravedigger","forest_chief"], "", "", [card("styx_spirit_arrow")])
	var digger := battle.enemy_states[0]
	digger.current_health = 2
	battle.enemy_states[1].is_banished = true
	battle.styx.damage(null, digger, 3, "虚灵箭", true, true, battle._prepared_spell_instances[0])
	battle._finalize_batch()
	check(not digger.alive and battle.player_states[0].squad_data.get_equipped_item() == null, "法术击杀不自动佩戴")
	check(battle.run_reward_ledger.get_entries().any(func(entry: Dictionary) -> bool: return entry.side == 0 and entry.effect_id == &"styx_gravedigger"), "法术击杀奖励归施法方")


func run() -> void:
	await test_catalog()
	test_sacrifice()
	test_items()
	test_spells()
	test_plagues()
	test_real_battle()
	test_complete_sacrifice()
	test_summon_runes()
	test_frost_and_resources()
	if battle != null:
		battle.clear_battle()
		battle.free()
	print("冥河墓穴 %d项检查，%d失败" % [checks, failures])
	quit(mini(failures, 1))
