extends RefCounted

const CHECK_TIME := 8.0 # 圣杯、怀表只在这一时刻复查
var c: BattleController
var pending := false
var mission_states: Array[BattleSquadState] = []
var missions: Dictionary = {} # 原卡槽首次达标，在战后账本统一兑现


func _init(controller: BattleController) -> void:
	c = controller


func opening() -> void:
	for state: BattleSquadState in c.get_all_states():
		state.delayed_rush = not state.rare_slots("怀表").is_empty()
		for card: CardData in state.squad_data.horizontal_cards:
			var owned := state.squad_data.get_owned_card(card)
			if owned == null: continue
			for rune: Dictionary in owned.rare_runes:
				if rune.get("name") in ["怀表", "圣杯"]: pending = true
				if rune.get("name") == "密令" and state.side == BattleSquadState.Side.PLAYER and not state.battle_summoned and not mission_states.has(state):
					mission_states.append(state)
	check_missions()


func copy_rush(state: BattleSquadState) -> void:
	if state.battle_summoned or not living(state): return
	for slot: Dictionary in state.rare_slots("邪异"):
		var owner := state.squad_data.get_owned_card(slot.card)
		var copy := c.summon_content_minion(state, slot.card, owner)
		if copy != null: c.present_keyword(&"rush", state, copy, owner.instance_id)


func after_rush() -> void:
	for state: BattleSquadState in c.get_all_states():
		if state.battle_summoned or not living(state): continue
		for slot: Dictionary in state.rare_slots("骷髅"):
			c.trigger_living_last_wishes(state)


func living(state: BattleSquadState) -> bool:
	return state.alive and state.current_health > 0 and not state.is_banished


func process_due() -> void:
	if not pending or c.elapsed_seconds + BattleController.COOLDOWN_EPSILON < CHECK_TIME: return
	pending = false
	for state: BattleSquadState in c.get_all_states():
		if not living(state): continue
		for slot: Dictionary in state.rare_slots("圣杯"):
			state.apply_healing_exact(state.get_max_health() - state.current_health, state)
		for slot: Dictionary in state.rare_slots("怀表"):
			for repeat: int in 2:
				if not living(state): break
				c._apply_emblem_rush_effects(state, -1, true)
				c._apply_wound_rush_effects(state)
				c._native_unit_rush(state)
				var rush := c.effect_runtime.emit_trigger(BattleEffectDefinition.Trigger.RUSH, {"actor":state, "retrigger_rush":true})
				c.effect_runtime.process_due_for_root(c.elapsed_seconds, rush.root_event_id)


func random_enemy(actor: BattleSquadState) -> BattleSquadState:
	var side := BattleSquadState.Side.ENEMY if actor.side == BattleSquadState.Side.PLAYER else BattleSquadState.Side.PLAYER
	var enemies := c.get_living_states(side)
	return null if enemies.is_empty() else enemies[c._random.randi_range(0, enemies.size() - 1)]


func echo(actor: BattleSquadState) -> void:
	for slot: Dictionary in actor.rare_slots("法杖"):
		var target := random_enemy(actor)
		if target == null: return
		c.launch_content_effect(c.twisted_vein.make_event(actor, target, 1.0, CardData.ActionType.MAGIC, true, "法杖"))
		c.present_keyword(&"echo", actor, target, actor.squad_data.get_owned_card(slot.card).instance_id)


func ranged_finished(event: BattleEffectEvent) -> void:
	if event == null or not event.is_base_action or event.action_type != CardData.ActionType.RANGED: return
	var actor := event.source
	if actor == null or actor.first_ranged_done: return
	actor.first_ranged_done = true
	for slot: Dictionary in actor.rare_slots("手铳"):
		c.execute_immediate_action(actor, CardData.ActionType.RANGED, 0.0, {}, false, {"skip_mining":true, "pistol":true})


func reflect(event: BattleEffectEvent) -> bool:
	if event.reflected or event.is_environment_damage or event.source == event.target or event.exact_amount <= 0: return false
	var spell := event.source == null and not event.source_owned_card_instance_id.is_empty()
	if event.source == null and not spell: return false
	if not (spell or event.is_attack_action_damage or event.uses_attack_type_multiplier or event.is_base_action or event.element_type >= 0): return false
	if not event.target.spend_rare("盾牌"): return false
	event.can_trigger_element_chain = false
	# 独立法术没有施法随从，退回受击方的随机敌人。
	var recipient := event.source if event.source != null else random_enemy(event.target)
	if recipient == null: return true
	var reflected := c.twisted_vein.make_event(event.target, recipient, event.exact_amount, event.action_type, event.uses_attack_type_multiplier, "盾牌")
	reflected.reflected = true
	reflected.pierces_armor = event.pierces_armor
	c.launch_content_effect(reflected)
	return true


func check_missions() -> void:
	for state: BattleSquadState in mission_states:
		if not living(state): continue
		for slot: Dictionary in state.rare_slots("密令"):
			var owned := state.squad_data.get_owned_card(slot.card)
			var goal := int(owned.rare_runes[slot.rune_index].get("mission", 0))
			if state.get_rune_pattern_result().pattern_type != OwnedCard.RUNE_GOALS[goal]: continue
			var key := "%s:%d" % [owned.instance_id, slot.rune_index]
			missions[key] = {"state":state, "id":owned.instance_id, "slot":slot.rune_index, "goal":goal}


func finish() -> void:
	check_missions()
	for mission: Dictionary in missions.values():
		var owner := BattleEffectOwnerRef.for_state(mission.state, BattleEffectDefinition.OwnerKind.OWNING_PLAYER)
		c.record_pending_run_reward(owner, BattleRunRewardLedger.KIND_GOLD, OwnedCard.RUNE_GOLD[mission.goal], &"rare_mission", mission.state.runtime_id, roundi(c.elapsed_seconds * 1000000), {"id":mission.id, "slot":mission.slot, "goal":mission.goal})
	missions.clear()
	mission_states.clear()
