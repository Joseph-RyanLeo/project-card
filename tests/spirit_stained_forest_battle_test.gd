extends SceneTree

const MAIN := preload("res://scenes/Main.tscn")
const CARD_VIEW := preload("res://scenes/ui/CardView.tscn")
const FOREST_ART_DIR := "res://assets/card_art/spirit_stained_forest/"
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
	owned.initialize(load("res://resources/cards/%s.tres" % id), StringName("forest_test:%d" % sequence), sequence)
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


func start_formations(players: Array[Dictionary], enemies: Array[Dictionary], spells: Array[OwnedCard] = [], resources: Array[OwnedCard] = [], timed := false, on_initialized := Callable()) -> void:
	if battle != null:
		battle.clear_battle()
		battle.free()
	battle = BattleController.new()
	root.add_child(battle)
	battle.use_projectile_timing = timed
	if on_initialized.is_valid():
		battle.battle_initialized.connect(on_initialized, CONNECT_ONE_SHOT)
	battle.start_battle(players, enemies, 87621, false, &"", spells, [], resources)
	for _step: int in 10:
		if not battle._opening_spell_active: break
		battle.advance_time(BattleController.OPENING_SPELL_PRESENTATION_SECONDS)
	check(not battle._opening_spell_active, "开局法术队列完成")


func hit(source: BattleSquadState, target: BattleSquadState, amount: float) -> BattleEffectEvent:
	var event := battle.twisted_vein.make_event(source, target, amount, CardData.ActionType.MAGIC, false, "测试原始伤害")
	event.is_base_action = true
	battle._apply_effect_event(event)
	return event


func test_amulets() -> void:
	start(["forest_chief"], ["forest_chief"], "forest_chief_amulet", "forest_chief_amulet")
	var player := battle.player_states[0]
	var enemy := battle.enemy_states[0]
	check(player.get_protection_count() == 3 and enemy.get_protection_count() == 3, "酋长护符开战授予3层保护")
	check(player.modifiers.get_additive(BattleModifier.Stat.ACTION_VALUE) == 10, "有保护时酋长获得10攻击力")
	var reflected: Array[BattleEffectEvent] = []
	battle.effect_resolved.connect(func(event: BattleEffectEvent):
		if event.log_qualifier == "酋长护符": reflected.append(event))
	hit(enemy, player, 4.0)
	check(reflected.size() == 6 and player.get_protection_count() == 0 and enemy.get_protection_count() == 0, "两侧保护允许有限连环反弹")
	check(reflected.all(func(event: BattleEffectEvent) -> bool: return event.action_type == CardData.ActionType.MAGIC), "反弹保持来伤类型")
	check(player.current_armor == 1.0 and enemy.current_armor == 5.0, "保护耗尽后反伤先扣最后一侧的护甲")
	check(player.modifiers.get_additive(BattleModifier.Stat.ACTION_VALUE) == 0, "保护耗尽即时移除攻击力")


func test_hollows() -> void:
	start(["forest_hollow_priest","forest_soul_collector","forest_hollow_villager"], ["forest_chief"])
	var priest := battle.player_states[0]
	var collector := battle.player_states[1]
	check(collector.blocks_primary_target() and battle.forest.upgraded(priest), "集魂者受保护并提升本方空洞者")
	check(priest.get_max_health() == 7, "空洞村民为己方空洞者加3生命")
	var heal := BattleEffectEvent.new()
	heal.is_base_action = true
	heal.source = priest
	heal.target = battle.player_states[2]
	heal.effect_kind = BattleEffectEvent.EffectKind.HEALING
	heal.target.current_health = 0
	battle._resolve_arrived_event(heal)
	check(priest.get_protection_count() == 0, "治疗弹道落空时尚未消耗保护")
	battle.execute_targeted_healing(priest, priest)
	battle.execute_targeted_healing(priest, priest)
	check(priest.get_protection_count() == 5, "首个正常到达的主治疗满血也授予保护，之后不重复")
	start(["forest_hollow_priest"], ["forest_chief"])
	check(not battle.forest.upgraded(battle.player_states[0]), "空洞者常态不启用提升能力")
	start(["forest_hollow_priest"], ["forest_soul_collector"])
	check(battle.enemy_states[0] in battle.get_primary_target_candidates(BattleSquadState.Side.ENEMY), "只有玩家侧拥有存活空洞者时，敌方集魂者可被选中")
	var covered := stack([card("forest_rooted_treant"), card("forest_hollow_villager")])
	var enemies := formation(["forest_soul_collector"], &"enemy_front")
	enemies.append({"squad_data": covered, "row_key": &"enemy_back", "formation_index": 0})
	start_formations(formation(["forest_hollow_priest"], &"player_front"), enemies)
	collector = battle.enemy_states[0]
	var hollow_stack := battle.enemy_states[1]
	check(collector.blocks_primary_target(), "己方存活的空洞者在堆叠下层也计入集魂者的保护")
	hollow_stack.current_health = 0.0
	battle._finalize_batch()
	check(not collector.blocks_primary_target(), "己方最后一个空洞者阵亡时解除集魂者保护")
	check(battle.revive_state_at_original_position(hollow_stack, 2.0) and collector.blocks_primary_target(), "己方空洞者复活时恢复集魂者保护")


func test_mortal_heart() -> void:
	start(["forest_weakened_spirit"], ["forest_chief"], "forest_mortal_heart")
	var wearer := battle.player_states[0]
	var target := battle.enemy_states[0]
	check(wearer.get_action_base_value() == wearer.get_action_source().base_value + 5 and wearer.get_zeal_layers() == 5, "凡心宝石照常提供攻击力和热诚")
	check(wearer.current_armor == wearer.get_vitals_source().armor + 5 and wearer.get_max_health() == wearer.get_vitals_source().max_health + 5, "凡心宝石照常提供护甲和生命")
	check(battle.execute_immediate_action(wearer, CardData.ActionType.MELEE), "禁用卡牌效果期间仍能普通行动")
	check(target.modifiers.get_additive(BattleModifier.Stat.ACTION_VALUE) == 0, "凡心宝石禁用原生回响")
	wearer.squad_data.unequip_item()
	battle.execute_immediate_action(wearer, CardData.ActionType.MELEE)
	check(target.modifiers.get_additive(BattleModifier.Stat.ACTION_VALUE) == -1, "卸下凡心宝石后下一个普通行动即时恢复回响")

	var knights := formation(["heavy_knight"], &"player_front", "forest_mortal_heart")
	var knight_squad := knights[0].squad_data as SquadData
	knight_squad.equip_item(card("balin_helmet"))
	start_formations(knights, formation(["forest_chief"], &"enemy_front"))
	wearer = battle.player_states[0]
	check(wearer.modifiers.get_additive(BattleModifier.Stat.REINFORCEMENT) == 0, "凡心宝石禁用数据驱动的重装骑士突击")
	check(battle.run_reward_ledger.get_entries().any(func(entry: Dictionary) -> bool: return entry.get("effect_id") == &"balin_helmet"), "独立装备巴林头盔的突击仍生效")

	start(["heavy_knight"], ["diplomat", "heavy_knight"], "", "forest_mortal_heart")
	wearer = battle.enemy_states[0]
	var ally := battle.enemy_states[1]
	check(ally.modifiers.get_additive(BattleModifier.Stat.MAX_HEALTH) == 0, "禁用范围包含持续光环")
	wearer.squad_data.unequip_item()
	battle.effect_runtime.recheck_continuous_conditions()
	battle.effect_runtime.process_due(battle.elapsed_seconds)
	check(ally.modifiers.get_additive(BattleModifier.Stat.MAX_HEALTH) == 2, "卸下后持续光环恢复")
	check(battle.equip_npc_reward(wearer, load("res://resources/cards/forest_mortal_heart.tres")), "通过正式战斗装备入口重新佩戴宝石")
	battle.effect_runtime.process_due(battle.elapsed_seconds)
	check(ally.modifiers.get_additive(BattleModifier.Stat.MAX_HEALTH) == 0, "重新佩戴立即撤销已经生效的光环")

	start(["forest_hollow_priest", "forest_hollow_villager"], ["forest_chief"], "forest_mortal_heart")
	wearer = battle.player_states[0]
	check(battle.forest.upgraded(wearer) and not battle.forest.upgraded(battle.player_states[1]), "凡心宝石只提升佩戴者")
	battle.execute_targeted_healing(wearer, wearer)
	check(wearer.get_protection_count() == 5, "宝石触发空洞牧师的首次治疗能力")
	wearer.squad_data.unequip_item()
	check(not battle.forest.upgraded(wearer) and wearer.get_protection_count() == 5, "卸下后取消条件，已经结算的保护保留")
	check(battle.owned_card_change_ledger.get_entries().is_empty(), "装备提供的提升不写回为永久成长")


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


func test_borrowed_bones_stacks() -> void:
	var first := card("forest_bone_creature")
	var second := card("forest_bone_creature")
	var keeper := card("forest_rooted_treant")
	var mixed := stack([first, second, keeper])
	mixed.layer_cards.assign([keeper.get_battlefield_card(), second.get_battlefield_card(), first.get_battlefield_card()])
	var equipment := card("forest_bark_armor")
	mixed.equip_item(equipment)
	first.apply_permanent_growth(OwnedCard.STAT_BASE_VALUE, 10)
	first.set_wound_slot(0, {"wound_id": &"中毒Ⅰ", "level": 1})
	var players := formation(["forest_bone_picker", "forest_chief", "forest_chief", "forest_chief"], &"player_front")
	players.append({"squad_data": mixed, "row_key": &"player_front", "formation_index": 4})
	var compact := stack([card("forest_chief"), card("forest_chief")], SquadData.TwoCardLayout.COMPACT)
	players.append({"squad_data": compact, "row_key": &"player_front", "formation_index": 5})
	var enemy_keeper := card("forest_hollow_villager")
	var enemy_bone := card("forest_bone_creature")
	var opposing := stack([enemy_keeper, enemy_bone])
	opposing.layer_cards.reverse()
	var enemies: Array[Dictionary] = [{"squad_data": opposing, "row_key": &"enemy_back", "formation_index": 0}]
	var initial_health: Array[float] = []
	var set_initial_state := func():
		var original := battle.player_states[4]
		original.current_health -= 1
		initial_health.append(original.current_health)
		original.grant_protection(&"other_card", 3)
		original.set_runtime_rune_override(first.get_battlefield_card(), 0, CardData.ElementType.WATER)
		battle.enemy_states[0].current_armor = 0
		battle.enemy_states[0].cooldown_progress = 0.5
	var original_width := mixed.get_unit_count()
	check(players.reduce(func(total: int, entry: Dictionary) -> int: return total + entry.squad_data.get_unit_count(), 0) == 21, "变形前我方战场一排已经占满21格")
	start_formations(players, enemies, [card("forest_borrowed_bones")], [], true, set_initial_state)
	var changed := battle.player_states[4]
	var rivals := battle.enemy_states[0]
	var left := changed.squad_data.get_owned_card(changed.squad_data.horizontal_cards[0])
	var middle := changed.squad_data.get_owned_card(changed.squad_data.horizontal_cards[1])
	check(changed.squad_data.is_valid() and changed.squad_data.get_unit_count() == original_width and changed.formation_index == 4 and changed.row_key == &"player_front", "满排混合三卡在原小队原地变形")
	check(left.card_data.id == &"forest_twisted_treant" and middle.card_data.id == left.card_data.id and left.instance_id != middle.instance_id, "两张同名小骨怪各变成独立树傀实例")
	check(changed.squad_data.layer_cards[mixed.layer_cards.find(first.get_battlefield_card())] == left.get_battlefield_card() and changed.squad_data.layer_cards[mixed.layer_cards.find(second.get_battlefield_card())] == middle.get_battlefield_card(), "替换保留原本各自的遮挡层级")
	check(left.permanent_growth.is_empty() and left.wound_slots[0].is_empty() and changed.runtime_rune_overrides.is_empty(), "树傀不继承小骨怪的成长、伤势或临时符文")
	check(changed.squad_data.get_vitals_source_instance() == keeper and changed.current_health == initial_health[0] and changed.get_protection_count() == 3, "未变形生命来源和小队既有保护保留")
	check(changed.squad_data.get_equipped_item() == equipment and mixed.get_owned_card(first.get_battlefield_card()) == first, "保留装备并且不改动战前原始编队")
	check(rivals.squad_data.get_action_source_instance().instance_id == enemy_keeper.instance_id and is_equal_approx(rivals.cooldown_progress, 0.5) and rivals.row_key == &"enemy_back", "敌方保留行动来源、冷却进度和后排位置")
	check(rivals.get_vitals_source().id == &"forest_twisted_treant" and rivals.current_health == rivals.get_max_health() and rivals.current_armor == rivals.get_vitals_source().armor, "变形接管生命护甲时恢复树傀的满状态")
	check(battle.player_states[0].modifiers.get_additive(BattleModifier.Stat.ACTION_VALUE) == 3, "每张被变形小骨怪独立计入根瘤拾骨者")
	var all_bones := stack([card("forest_bone_creature"), card("forest_bone_creature")])
	var all_bone_formation: Array[Dictionary] = [{"squad_data": all_bones, "row_key": &"player_front", "formation_index": 0}]
	var give_old_protection := func(): battle.player_states[0].grant_protection(&"old_form", 2)
	start_formations(all_bone_formation, formation(["forest_chief"], &"enemy_front"), [card("forest_borrowed_bones")], [], true, give_old_protection)
	var replaced := battle.player_states[0]
	check(replaced.squad_data.get_card_count() == 2 and replaced.get_action_source().id == &"forest_twisted_treant" and replaced.get_vitals_source().id == &"forest_twisted_treant", "整叠小骨怪全部变成树傀并保留队形")
	check(replaced.get_protection_count() == 0 and replaced.modifiers.modifiers.all(func(modifier: BattleModifier) -> bool: return modifier.effect_id != &"forest_bone_creature"), "整队变形清空原形态保护及入场强化")


func test_full_battle() -> void:
	var woodcutter := card("forest_hollow_woodcutter")
	woodcutter.apply_permanent_growth(OwnedCard.STAT_MAX_HEALTH, 12)
	woodcutter.apply_permanent_growth(OwnedCard.STAT_BASE_VALUE, 6)
	var ward := stack([card("forest_rooted_treant"), card("forest_bone_creature")])
	var players := formation(["forest_hollow_priest"], &"player_back", "forest_mortal_heart")
	players.append({"squad_data": SquadData.from_owned_card(woodcutter), "row_key": &"player_front", "formation_index": 0})
	players.append({"squad_data": ward, "row_key": &"player_back", "formation_index": 1})
	var enemies := formation(["forest_hollow_villager"], &"enemy_front")
	enemies.append({"squad_data": SquadData.from_owned_card(card("forest_soul_collector")), "row_key": &"enemy_back", "formation_index": 0})
	var projectiles: Array[BattleEffectEvent] = []
	var defeats: Array[BattleSquadState] = []
	var result_signal: Array[int] = []
	var observe := func():
		battle.projectile_launched.connect(func(event: BattleEffectEvent): projectiles.append(event))
		battle.squad_defeated.connect(func(state: BattleSquadState): defeats.append(state))
		battle.battle_finished.connect(func(result: BattleController.Result): result_signal.append(result))
	var opening_spell := card("forest_borrowed_bones")
	start_formations(players, enemies, [opening_spell], [], true, observe)
	var priest := battle.player_states[0]
	var friendly_hollow := battle.player_states[1]
	var enemy_hollow := battle.enemy_states[0]
	var collector := battle.enemy_states[1]
	check(collector.blocks_primary_target() and not battle.forest.upgraded(friendly_hollow), "实战开局敌方集魂者只保护自身并提升本方空洞者")
	check(battle.player_states[2].squad_data.horizontal_cards[1].id == &"forest_twisted_treant", "实战开局法术替换被盖住的小骨怪")
	var unlocked := false
	var used_priest_protection := false
	for _step: int in 1000:
		if battle.current_result != BattleController.Result.NONE:
			break
		battle.advance_time(0.1)
		if not enemy_hollow.alive and friendly_hollow.alive and collector.alive:
			unlocked = unlocked or collector in battle.get_primary_target_candidates(BattleSquadState.Side.ENEMY)
		used_priest_protection = used_priest_protection or battle.forest.first_heals.has(priest)
	check(unlocked, "敌方最后一个空洞者阵亡后，我方空洞者仍活着也可以选中集魂者")
	check(used_priest_protection, "实战自动治疗兑现宝石的空洞牧师隐藏效果")
	check(enemy_hollow in defeats and collector in defeats and defeats.find(enemy_hollow) < defeats.find(collector), "实战先击倒敌方空洞者，再击倒集魂者")
	check(projectiles.any(func(event: BattleEffectEvent) -> bool: return event.source == friendly_hollow and event.target == collector), "解锁后我方空洞者通过正式弹道攻击集魂者")
	check(battle.forest.upgraded(friendly_hollow) and int(woodcutter.progress_by_source.get(battle.forest.HOLLOW_UPGRADE, 0)) == 1, "我方空洞者击杀集魂者后得到永久提升")
	check(result_signal == [BattleController.Result.PLAYER_VICTORY], "实战自动推进至胜利结算")
	print("灵染之森实战 种子87621 耗时%.2f秒 弹道%d条 退场%d次" % [battle.elapsed_seconds, projectiles.size(), defeats.size()])


func test_secondary_answers() -> void:
	start(["forest_curse_elemental","forest_twisted_treant"], ["forest_chief"], "forest_bubble_helmet", "", [], [card("forest_roadblock_stump")])
	var curse := battle.player_states[0]
	check(curse.get_max_health() == 1 and curse.current_armor == 7, "诅咒元素存活生命1，基础护甲6加头盔1")
	check(curse.get_protection_count() == 1, "泡泡头盔在本场授予保护1")
	var stump := battle.player_resource_states[0]
	check(stump.current_health == 10, "树桩进入部署方资源侧")
	hit(battle.enemy_states[0], curse, 2.0)
	check(curse.get_protection_count() == 0 and stump.current_health == 10, "保护挡下的伤害不消耗树桩")
	stump.current_health = 1
	hit(battle.enemy_states[0], curse, 2.0)
	check(stump.destroyed and not stump.harvested and curse.current_armor == 6, "树桩代伤1、退场不触发收获")
	curse.current_health = 0.0
	battle._finalize_batch()
	check(battle.enemy_states[0].current_health < 20.0, "诅咒元素遗愿命中敌方随从")


func test_breeding() -> void:
	start(["forest_rooted_treant"], ["forest_chief"], "", "", [card("forest_rapid_breeding")])
	var babies: Array[BattleSquadState] = []
	for state: BattleSquadState in battle.player_states:
		if state.get_effect_source().id == &"forest_stream_baby":
			babies.append(state)
	check(babies.size() == 3, "真实开局法术召唤三只溪流宝宝")
	if babies.size() != 3:
		return
	babies[0].is_banished = true
	babies[1].current_health = 0.0
	battle._finalize_batch()
	babies[2].grant_protection(&"test", 42)
	battle.forest.advance_timers(10.0)
	battle.forest.process_due()
	check(babies[0].get_effect_source().id == &"forest_stream_baby", "放逐暂停成长")
	check(babies[1].get_effect_source().id == &"forest_stream_baby" and not babies[1].alive, "已阵亡的宝宝不成长")
	check(babies[2].get_effect_source().id != &"forest_stream_baby" and babies[2].current_health == babies[2].get_max_health(), "成长沿用原占位，恢复满状态")
	check(babies[2].get_protection_count() <= 1, "成长清空宝宝原有保护")


func test_basic_cards() -> void:
	start(["forest_weakened_spirit"], ["forest_chief"], "", "", [], [], true)
	var spirit := battle.player_states[0]
	var target := battle.enemy_states[0]
	check(spirit.get_effect_source().get_race_name() == "虚灵" and spirit.get_effect_source().cooldown_seconds == 4.0, "衰弱虚灵显示正式种族及4秒冷却")
	check(battle.execute_immediate_action(spirit, CardData.ActionType.MELEE), "衰弱虚灵走正式行动及弹道")
	check(target.modifiers.get_additive(BattleModifier.Stat.ACTION_VALUE) == -1, "衰弱虚灵回响降低目标攻击力")
	battle.execute_immediate_action(spirit, CardData.ActionType.MELEE)
	check(target.modifiers.get_additive(BattleModifier.Stat.ACTION_VALUE) == -2, "衰弱虚灵的降低可叠加")

	start(["forest_rooted_treant"], ["forest_chief"], "", "", [card("forest_stream_song")])
	var planter := battle.player_states[0]
	hit(battle.enemy_states[0], planter, 10)
	check(planter.current_health < float(planter.get_max_health()) * 0.5 and planter.get_protection_count() == 4, "溪流之歌只看生命比例，达到阈值给保护4")
	hit(battle.enemy_states[0], planter, 2)
	check(planter.get_protection_count() == 3, "溪流之歌的条件只触发一次")

	start(["forest_bone_creature","forest_bone_picker"], ["forest_bone_creature","forest_chief"], "", "", [card("forest_borrowed_bones")])
	check(battle.player_states[0].get_effect_source().id == &"forest_twisted_treant" and battle.enemy_states[0].get_effect_source().id == &"forest_twisted_treant", "借骨而生原位变形双方小骨怪")
	check(battle.player_states[1].modifiers.get_additive(BattleModifier.Stat.ACTION_VALUE) == 2, "根瘤拾骨者同时统计双方两次变形")


func test_main_catalog() -> void:
	var main := MAIN.instantiate()
	main.short_maze_enabled = false
	main.run_save_path = "/private/tmp/project-card-forest-test-%d.json" % OS.get_process_id()
	root.add_child(main)
	await process_frame
	var registry: Dictionary = main._build_card_definition_registry(true)
	var forest_cards: Array[CardData] = []
	for definition: CardData in registry.values():
		if String(definition.id).begins_with("forest_"):
			forest_cards.append(definition)
	check(forest_cards.size() == 38, "正式资源目录自动发现38张不同的灵染之森卡")
	check(main._find_developer_card_definition("凡心宝石") == registry.get(&"forest_mortal_heart"), "F2开发入口可找到凡心宝石")
	check(main._find_developer_card_definition("芦叶吹箭手") == registry.get(&"forest_reed_darter"), "F2开发入口可按人工更正后的卡名找到卡牌")
	check(main._find_developer_card_definition("鱼获搬运者") == registry.get(&"forest_moss_carrier"), "鱼获搬运者使用新卡名和原卡牌ID")
	check(main.ordinary_shop_service._eligible_cards(forest_cards, []).is_empty(), "首版森林卡不混入普通商店")
	check(not main._get_resource_definitions().has(registry.get(&"forest_roadblock_stump")), "拦路树桩不混入现有路线的随机资源生成")
	var background := load("res://assets/card_backgrounds/spirit_stained_forest_common.png") as Texture2D
	check(background != null and background.get_size() == Vector2(108, 144), "灵染之森背景保留原图像素尺寸")
	check(background != null and forest_cards.all(func(definition: CardData) -> bool: return definition.get_background_texture() == background), "全包卡牌继承灵染之森默认背景")
	var view := CARD_VIEW.instantiate() as CardView
	main.add_child(view)
	var portrait_count := 0
	for definition: CardData in forest_cards:
		var has_portrait := definition.card_type == CardData.CardType.MINION and definition.id not in [&"forest_chief", &"forest_soul_collector"]
		if not has_portrait:
			check(definition.art_texture == null, "%s保持待补立绘" % definition.display_name)
			continue
		var expected_path := FOREST_ART_DIR + String(definition.id).trim_prefix("forest_") + ".png"
		var texture := definition.art_texture
		check(texture != null and texture.resource_path == expected_path, "%s绑定原始画稿" % definition.display_name)
		if texture == null:
			continue
		portrait_count += 1
		view.set_card_data(definition)
		check(view.art_texture.visible and view.art_texture.size == texture.get_size() and view.art_panel.clip_contents, "%s以纹理原生尺寸显示并按卡框裁切" % definition.display_name)
	check(portrait_count == 23, "灵染之森接入23张随从立绘")
	view.set_card_data(registry[&"forest_moss_carrier"])
	check(view.art_background.visible and view.art_background.texture == background and view.art_background.position == Vector2(-15, -6) and view.art_background.size == Vector2(108, 144), "普通卡面按参考稿取景，以背景原生像素显示")
	view._refresh_card_frame(true)
	check(Rect2(view.art_background.position, view.art_background.size).encloses(Rect2(Vector2.ZERO, view.art_panel.size)), "超框使用独立取景，完整覆盖插画窗口")
	var hint := preload("res://scripts/ui/gallery_unknown_card.gd").new()
	main.add_child(hint)
	hint.setup(registry[&"forest_moss_carrier"])
	var hint_background := hint.find_child("HintBackground", true, false) as TextureRect
	check(hint_background != null and hint_background.texture == background and Rect2(hint_background.position, hint_background.size).encloses(Rect2(Vector2.ZERO, hint.size)), "未发现图鉴卡的背景铺满卡面")
	var extras := {"wood": Vector2(81, 88), "spirit_fruit": Vector2(71, 78), "spirit_flower": Vector2(95, 124)}
	for stem: String in extras:
		var texture := load(FOREST_ART_DIR + stem + ".png") as Texture2D
		check(texture != null and texture.get_size() == extras[stem], "%s作为原生尺寸素材导入" % stem)
	main.queue_free()
	await process_frame


func run() -> void:
	test_amulets()
	test_hollows()
	test_mortal_heart()
	test_borrowed_bones_stacks()
	test_full_battle()
	test_secondary_answers()
	test_breeding()
	test_basic_cards()
	if battle != null:
		battle.clear_battle()
		battle.free()
	await test_main_catalog()
	print("灵染之森：%d项检查，%d失败" % [checks, failures])
	quit(mini(failures, 1))
