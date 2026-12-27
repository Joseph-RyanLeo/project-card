extends RefCounted

## 灵染之森效果共用战斗控制器的时钟、目标、账本和事件结算。
const BABY := preload("res://resources/cards/forest_stream_baby.tres")
const BONE := preload("res://resources/cards/forest_bone_creature.tres")
const TREANT := preload("res://resources/cards/forest_twisted_treant.tres")
const FROG_POOL: Array[CardData] = [
	preload("res://resources/cards/forest_duckweed_shaman.tres"),
	preload("res://resources/cards/forest_stream_hunter.tres"),
	preload("res://resources/cards/forest_reed_darter.tres"),
	preload("res://resources/cards/forest_mud_scout.tres"),
	preload("res://resources/cards/forest_moss_carrier.tres"),
]
const GROWTH_SECONDS := 10.0 # 快速繁育的战斗内成长时间
const FIRST_AMBUSH_SLEEP := 30.0 # 刺荚伏击者的初始休眠时间
const BANDIT_SHADOW_SECONDS := 15.0 # 盗匪入场时影蔽的持续时间
const HOLLOW_UPGRADE := &"forest_hollow_upgrade"
const SALVE_USES := &"forest_salve_uses"
const SALVE_MAX_USES := 2 # 成功免疫两次后消耗装备
const SHADOW_SOURCE := -41001 # 与其他运行时影蔽来源分开
const AMBUSH_SLEEP := &"forest_ambusher_sleep"

var controller: Node
var first_actions: Dictionary = {}
var first_heals: Dictionary = {}
var ambushed: Dictionary = {}
var bark_ticks: Dictionary = {}
var shadows: Dictionary = {}
var growth: Dictionary = {}
var reactions: Array[BattleEffectEvent] = []
var retaliations: Dictionary = {}
var hunter_followups: Dictionary = {}
var processing_reactions := false


func initialize(battle: Node) -> void:
	controller = battle
	for state: BattleSquadState in controller.get_all_states():
		joined(state)
	sync_auras()


func joined(state: BattleSquadState) -> void:
	if active(state, &"forest_mud_scout"):
		state.grant_protection(&"forest_mud_scout", 1)
	if active(state, &"forest_bone_creature"):
		controller.twisted_vein.add_modifier(state, BattleModifier.Stat.REINFORCEMENT, 1, &"forest_bone_creature")
	if active(state, &"forest_ambusher"):
		state.apply_sleep(AMBUSH_SLEEP, controller.elapsed_seconds + FIRST_AMBUSH_SLEEP)
	if active(state, &"forest_bandit"):
		state.grant_runtime_keyword(&"emblem_shadow", SHADOW_SOURCE)
		shadows[state] = controller.elapsed_seconds + BANDIT_SHADOW_SECONDS
	equipment_added(state)


func equipment_added(state: BattleSquadState) -> void:
	if active(state, &"forest_chief_amulet", true):
		state.grant_protection(&"forest_chief_amulet", 3)
	if active(state, &"forest_bubble_helmet", true):
		state.grant_protection(&"forest_bubble_helmet", 1)
	if active(state, &"forest_bark_armor", true):
		bark_ticks[state] = 1.0


func active(state: BattleSquadState, key: StringName, equipment := false, allow_dead := false) -> bool:
	return controller.twisted_vein.active(state, key, equipment, allow_dead)


func hollow(state: BattleSquadState) -> bool:
	return state != null and BattleSquadState.is_forest_hollow(state.get_effect_source())


func upgraded(state: BattleSquadState) -> bool:
	if not hollow(state) or not state.alive or state.current_health <= 0.0 or state.is_banished:
		return false
	if state.has_effective_shadow() or state.has_runtime_keyword(&"silenced"):
		return false
	if active(state, &"forest_mortal_heart", true):
		return true
	var owned := state.squad_data.get_effect_source_instance()
	if owned != null and bool(owned.progress_by_source.get(HOLLOW_UPGRADE, false)):
		return true
	for ally: BattleSquadState in controller.get_living_states(state.side):
		if active(ally, &"forest_soul_collector"):
			return true
	return false


func sync_auras() -> void:
	var states: Array[BattleSquadState] = controller.get_all_states()
	var villagers := 0
	var sides_with_hollow := {}
	for state: BattleSquadState in states:
		if state.alive and state.current_health > 0.0:
			if state.squad_data.horizontal_cards.any(BattleSquadState.is_forest_hollow):
				sides_with_hollow[state.side] = true
			if upgraded(state) and active(state, &"forest_hollow_villager"):
				villagers += 1
	for state: BattleSquadState in states:
		state.forest_soul_guard = sides_with_hollow.has(state.side) and active(state, &"forest_soul_collector")
		sync_chief(state)
		if not hollow(state):
			continue
		var current := state.get_max_health()
		var amount := 3 * villagers
		controller.silvermoon.set_aura(state, BattleModifier.Stat.MAX_HEALTH, amount, &"forest_hollow_health")
		controller.silvermoon.set_aura(state, BattleModifier.Stat.ACTION_VALUE, amount, &"forest_hollow_attack")
		if current > state.get_max_health():
			state.current_health = minf(state.current_health, state.get_max_health())
		elif state.alive and state.current_health > 0.0 and current < state.get_max_health():
			state.apply_max_health_increase(current, float(state.get_max_health() - current))


func sync_chief(state: BattleSquadState) -> void:
	if state.get_effect_source() != null and state.get_effect_source().content_effect == &"forest_chief":
		var amount := 10 if active(state, &"forest_chief") and state.get_protection_count() > 0 else 0
		controller.silvermoon.set_aura(state, BattleModifier.Stat.ACTION_VALUE, amount, &"forest_chief")


func rush(state: BattleSquadState) -> void:
	if active(state, &"forest_reed_darter"):
		var target := random_unit(1 - state.side)
		if target != null:
			hit(state, target, controller._random.randi_range(1, 4), CardData.ActionType.RANGED, true, "芦叶吹箭手")
			controller.present_keyword(&"rush", state, target)
	if active(state, &"forest_blowpipe", true):
		var candidates: Array[BattleSquadState] = controller.get_primary_target_candidates(1 - state.side)
		candidates = candidates.filter(func(target: BattleSquadState) -> bool: return not target.has_effective_shadow())
		candidates.sort_custom(func(a: BattleSquadState, b: BattleSquadState) -> bool:
			if a.current_health != b.current_health:
				return a.current_health > b.current_health
			return controller._is_actor_before(a, b)
		)
		if not candidates.is_empty():
			var item := state.squad_data.get_equipped_item()
			hit(state, candidates[0], controller._random.randi_range(1, 6), CardData.ActionType.RANGED, true, "吹箭")
			controller.present_keyword(&"rush", state, candidates[0], item.instance_id)


func random_unit(side: int, opponent := true) -> BattleSquadState:
	var candidates: Array[BattleSquadState] = controller.get_primary_target_candidates(side)
	if opponent:
		candidates = candidates.filter(func(target: BattleSquadState) -> bool: return not target.has_effective_shadow())
	return candidates[controller._random.randi_range(0, candidates.size() - 1)] if not candidates.is_empty() else null


func hit(source: BattleSquadState, target: BattleSquadState, amount: float, action: CardData.ActionType, typed: bool, label: String) -> void:
	controller.launch_content_effect(controller.twisted_vein.make_event(source, target, amount, action, typed, label))


func action_built(actor: BattleSquadState, action: Dictionary, pierces: bool) -> bool:
	sync_chief(actor)
	var base := float(actor.get_display_action_value()) + float(action.get("action_value_delta", 0.0))
	if action.action_type == CardData.ActionType.MELEE and active(actor, &"forest_great_club", true):
		action.action_value_delta += 1.0
		base += 1.0
	if action.action_type == CardData.ActionType.MELEE and active(actor, &"forest_rune_club", true) and base > 15.0:
		action["forest_club_pierces"] = true
		pierces = true
	if upgraded(actor) and active(actor, &"forest_hollow_archer") and not first_actions.has(actor):
		first_actions[actor] = true
		action.action_scale *= 2.0
	return pierces


func neighbors(anchor: BattleSquadState) -> Array[BattleSquadState]:
	if anchor == null:
		return []
	return controller._water_targets(anchor, {"random_one_side": false, "left": 1, "right": 1})


func extra_targets(actor: BattleSquadState, anchor: BattleSquadState) -> Array[BattleSquadState]:
	if anchor == null or not upgraded(actor) or not active(actor, &"forest_hollow_woodcutter") or first_actions.has(actor):
		return []
	first_actions[actor] = true
	return neighbors(anchor)


func on_action_without_target(actor: BattleSquadState) -> void:
	if upgraded(actor) and active(actor, &"forest_hollow_archer"):
		first_actions[actor] = true


func on_action_launched(action: Dictionary) -> void:
	var event := action.base_event as BattleEffectEvent
	var actor := event.source
	for ally: BattleSquadState in controller._get_adjacent_allies(actor):
		if active(ally, &"forest_echo_treant"):
			controller._charge_state(ally, 0.5, actor, "回声树傀")
	if active(actor, &"forest_duckweed_shaman"):
		var ally := random_unit(actor.side, false)
		if ally != null:
			ally.grant_protection(&"forest_duckweed_shaman", 1)
			controller.present_keyword(&"echo", actor, ally)
	if active(actor, &"forest_weakened_spirit") and event.target != null:
		controller.twisted_vein.add_modifier(event.target, BattleModifier.Stat.ACTION_VALUE, -1, &"forest_weakened_spirit")
		controller.present_keyword(&"echo", actor, event.target)
	if upgraded(actor) and active(actor, &"forest_hollow_mage"):
		for ally: BattleSquadState in controller.get_living_states(actor.side):
			if hollow(ally):
				first_actions.erase(ally)
				first_heals.erase(ally)


func on_action_completed(action: Dictionary) -> void:
	var actor := action.actor as BattleSquadState
	if active(actor, &"forest_stream_hunter") and first_actions.get(actor, -1) != actor.life_generation:
		first_actions[actor] = actor.life_generation
		controller.execute_immediate_action(actor, actor.get_effective_action_type())


func on_effect_resolved(event: BattleEffectEvent) -> void:
	var actor := event.source
	var target := event.target
	if event.is_base_action and target != null:
		if active(actor, &"forest_vine_caller") and not event.suppresses_echo:
			var targets := neighbors(target)
			for neighbor: BattleSquadState in targets:
				hit(actor, neighbor, controller._random.randi_range(1, 6), CardData.ActionType.MAGIC, true, "藤腔鸣者")
			if not targets.is_empty(): controller.present_keyword(&"echo", actor, targets[0])
		if event.effect_kind == BattleEffectEvent.EffectKind.HEALING and not event.missed and upgraded(actor) and active(actor, &"forest_hollow_priest") and not first_heals.has(actor):
			first_heals[actor] = true
			target.grant_protection(&"forest_hollow_priest", 5)
	if target != null and event.is_base_action and event.is_damage() and actor != null and target.alive and target.current_health > 0.0 and active(target, &"forest_ambusher") and not ambushed.has(target):
		ambushed[target] = true
		target.sleep_source_until.erase(AMBUSH_SLEEP)
		retaliations[target] = actor
	if target != null and event.effective_amount > 0.0 and event.visual_kind in [&"fire_tick", &"fire_finish"] and active(target, &"forest_bark_armor", true):
		reactions.append(controller.twisted_vein.make_event(actor, target, 2, CardData.ActionType.MAGIC, false, "树甲"))
	if event.log_qualifier == "吹箭" and not event.missed and actor != null and target != null:
		apply_blowpipe(actor, target)
	flush_reactions()
	check_health_spells()


func protection_consumed(event: BattleEffectEvent) -> void:
	if active(event.target, &"forest_chief_amulet", true) and event.source != null and event.source.alive and event.source.current_health > 0.0 and not event.source.is_banished:
		reactions.append(controller.twisted_vein.make_event(event.target, event.source, event.exact_amount, event.action_type, false, "酋长护符"))
	sync_chief(event.target)


func flush_reactions() -> void:
	if processing_reactions:
		return
	processing_reactions = true
	while not reactions.is_empty():
		controller.launch_content_effect(reactions.pop_front(), false)
	processing_reactions = false


func process_after_batch() -> void:
	var ready := retaliations.duplicate()
	retaliations.clear()
	for defender: BattleSquadState in ready:
		var attacker := ready[defender] as BattleSquadState
		if not active(defender, &"forest_ambusher"):
			continue
		for _repeat: int in 2:
			controller.execute_immediate_action(defender, defender.get_effective_action_type(), 0.0, {}, false, {"locked_target": attacker, "skip_mining": true})


func prevent_melee(event: BattleEffectEvent) -> bool:
	if (event.action_type != CardData.ActionType.MELEE and not event.dual_melee_ranged) or not active(event.target, &"forest_slime_salve", true):
		return false
	if controller._random.randi_range(1, 4) != 4:
		return false
	var state := event.target
	var item := state.squad_data.get_equipped_item()
	var owner := BattleEffectOwnerRef.for_state(state, BattleEffectDefinition.OwnerKind.EQUIPMENT_INSTANCE)
	var used := int(item.progress_by_source.get(SALVE_USES, 0)) + 1
	if used >= SALVE_MAX_USES:
		remove_equipment(state, &"forest_slime_salve")
	else:
		item.progress_by_source[SALVE_USES] = used
		controller.owned_card_change_ledger.record_progress_value(owner, SALVE_USES, used, &"forest_slime_salve", controller.battle_instance_id)
	return true


func remove_equipment(state: BattleSquadState, source: StringName) -> void:
	var owner := BattleEffectOwnerRef.for_state(state, BattleEffectDefinition.OwnerKind.EQUIPMENT_INSTANCE)
	controller.record_pending_equipment_consumption(owner, source, state.runtime_id, roundi(controller.elapsed_seconds * 1000000.0))
	state.squad_data.unequip_item()


func apply_blowpipe(actor: BattleSquadState, target: BattleSquadState) -> void:
	if not active(actor, &"forest_blowpipe", true, true):
		return
	controller._apply_temporary_poison(target, 2, true)
	remove_equipment(actor, &"forest_blowpipe")


func on_defeated(state: BattleSquadState) -> void:
	shadows.erase(state)
	bark_ticks.erase(state)
	growth.erase(state)
	var definition := state.get_effect_source()
	if definition == null:
		return
	if definition.content_effect == &"forest_bone_creature":
		on_bone_departure()
	for witness: BattleSquadState in controller.get_all_states():
		if witness != state and active(witness, &"forest_carrion_slime"):
			controller.twisted_vein.gain_health(witness, 1, &"forest_carrion_slime")
	last_wish(state)
	if active(state, &"forest_fugitive", false, true) and state.pending_kill_source != null:
		controller.award_forest_fugitive_gold(state.pending_kill_source, state)
	if definition.content_effect == &"forest_soul_collector":
		var killer := state.pending_kill_source
		if killer != null and killer.side == BattleSquadState.Side.PLAYER and hollow(killer) and not killer.battle_summoned:
			var owned := killer.squad_data.get_effect_source_instance()
			var owner := BattleEffectOwnerRef.for_owned_card_in_state(killer, owned)
			if controller.owned_card_change_ledger.record_progress_value(owner, HOLLOW_UPGRADE, 1, &"forest_soul_collector", controller.battle_instance_id):
				owned.progress_by_source[HOLLOW_UPGRADE] = 1
	sync_auras()


func last_wish(state: BattleSquadState) -> void:
	var first: BattleSquadState
	if active(state, &"forest_curse_elemental", false, true):
		for target: BattleSquadState in controller.get_all_states():
			if target.alive and target.current_health > 0.0 and not target.is_banished:
				hit(state, target, 1, CardData.ActionType.MAGIC, true, "诅咒元素遗愿")
				if first == null: first = target
	if active(state, &"forest_twisted_treant", false, true):
		first = controller.summon_content_minion(state, BONE, null, -1 if state.alive else state.formation_index)
	if active(state, &"forest_moss_carrier", false, true):
		for neighbor: BattleSquadState in controller.get_death_neighbors(state):
			controller.twisted_vein.add_modifier(neighbor, BattleModifier.Stat.REINFORCEMENT, 2, &"forest_moss_carrier")
			if first == null: first = neighbor
	if first != null: controller.present_keyword(&"last_wish", state, first)


func on_bone_departure() -> void:
	for witness: BattleSquadState in controller.get_all_states():
		if active(witness, &"forest_bone_picker"):
			controller.twisted_vein.add_modifier(witness, BattleModifier.Stat.ACTION_VALUE, 1, &"forest_bone_picker")
			controller.twisted_vein.gain_health(witness, 1, &"forest_bone_picker")


func open_spell(spell: OwnedCard, side: int) -> bool:
	var key := spell.card_data.content_effect
	if key not in [&"forest_ground_spikes", &"forest_borrowed_bones", &"forest_rapid_breeding"]:
		return false
	if not controller.notify_spell_triggered(spell.instance_id, 0):
		return false
	match key:
		&"forest_ground_spikes":
			for target: BattleSquadState in controller.get_all_states():
				if target.alive and not target.is_banished and not controller.is_back_row(target.row_key) and not target.has_effective_race(CardData.RaceType.PLANT):
					var event: BattleEffectEvent = controller.twisted_vein.make_event(null, target, 2, CardData.ActionType.MAGIC, false, "地刺")
					event.fixed_damage = true
					event.source_owned_card_instance_id = spell.instance_id
					controller.launch_content_effect(event, false)
		&"forest_borrowed_bones":
			for state: BattleSquadState in controller.get_all_states():
				for _transformed: int in controller.replace_forest_forms(state, BONE.id, TREANT):
					on_bone_departure()
		&"forest_rapid_breeding":
			for _index: int in 3:
				var baby: BattleSquadState = controller.summon_forest_spell_minion(spell, side, BABY)
				if baby != null:
					growth[baby] = GROWTH_SECONDS
	return true


func check_health_spells() -> void:
	for spell: OwnedCard in controller._get_all_prepared_spell_instances():
		if spell.card_data.content_effect != &"forest_stream_song" or controller._spell_activations_by_instance.has(spell.instance_id):
			continue
		var side: int = controller._spell_side_by_instance[spell.instance_id]
		var friendlies: Array[BattleSquadState] = controller.get_living_states(side)
		var total := 0.0
		var maximum := 0.0
		for state: BattleSquadState in friendlies:
			total += state.current_health
			maximum += state.get_max_health()
		if maximum <= 0.0 or total <= 0.0 or total >= maximum * 0.5:
			continue
		if controller.notify_spell_triggered(spell.instance_id, 0):
			for state: BattleSquadState in friendlies:
				if state.current_health > 0.0:
					state.grant_protection(&"forest_stream_song", 4)
			controller._present_nonpausing_spell(spell)


func next_delay() -> float:
	var delay := INF
	for state: BattleSquadState in shadows:
		delay = minf(delay, float(shadows[state]) - controller.elapsed_seconds)
	for timers: Dictionary in [growth, bark_ticks]:
		for state: BattleSquadState in timers:
			if state.alive and state.current_health > 0.0 and not state.is_banished:
				delay = minf(delay, float(timers[state]))
	return maxf(delay, 0.0)


func advance_timers(seconds: float) -> void:
	for timers: Dictionary in [growth, bark_ticks]:
		for state: BattleSquadState in timers:
			if state.alive and state.current_health > 0.0 and not state.is_banished:
				timers[state] -= seconds


func process_due() -> void:
	const EPSILON := 0.0001 # 与战斗时间轴统一的到期容差
	for state: BattleSquadState in shadows.keys():
		if float(shadows[state]) <= controller.elapsed_seconds + EPSILON:
			state.revoke_runtime_keyword(&"emblem_shadow", SHADOW_SOURCE)
			shadows.erase(state)
	for state: BattleSquadState in growth.keys():
		if float(growth[state]) > EPSILON or state.is_banished:
			continue
		growth.erase(state)
		if state.alive and state.current_health > 0.0:
			controller.replace_forest_form(state, FROG_POOL[controller._random.randi_range(0, FROG_POOL.size() - 1)])
	for state: BattleSquadState in bark_ticks.keys():
		if float(bark_ticks[state]) > EPSILON or state.is_banished:
			continue
		if active(state, &"forest_bark_armor", true):
			state.apply_healing_exact(1.0, state)
			bark_ticks[state] += 1.0
		elif state.equipped_card_is(&"forest_bark_armor"):
			bark_ticks[state] = 1.0
		else:
			bark_ticks.erase(state)


func redirect_stump(event: BattleEffectEvent) -> void:
	if event.exact_amount <= 0.0 or event.target.is_banished:
		return
	var side := event.target.side
	var resources: Array[RefCounted] = controller.player_resource_states if side == BattleSquadState.Side.PLAYER else controller.enemy_resource_states
	for resource: RefCounted in resources:
		if resource.owned_card.card_data.id == &"forest_roadblock_stump" and not resource.destroyed:
			resource.apply_damage(1)
			event.exact_amount = maxf(event.exact_amount - 1.0, 0.0)
			return


func friendly_stump(actor: BattleSquadState, resource: RefCounted) -> bool:
	return resource.side == actor.side and resource.owned_card.card_data.id == &"forest_roadblock_stump"
