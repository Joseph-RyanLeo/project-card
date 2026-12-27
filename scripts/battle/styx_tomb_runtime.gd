extends RefCounted

## 冥河墓穴只保留当场的事件关联。临时伤势、召唤、法术次数均使用战斗控制器的原有记录。
const Stat = BattleModifier.Stat
const ASHMAR := preload("res://resources/cards/styx_ashmar.tres")
const COFFIN := preload("res://resources/cards/styx_servant_coffin.tres")
const BONES := preload("res://resources/cards/styx_bones.tres")
const WARRIOR := preload("res://resources/cards/styx_frost_warrior.tres")
const WORM := preload("res://resources/cards/styx_worm.tres")
const SOULS: Array[CardData] = [
	preload("res://resources/cards/styx_funeral_soul.tres"),
	preload("res://resources/cards/styx_mourning_soul.tres"),
	preload("res://resources/cards/styx_noble_soul.tres"),
	preload("res://resources/cards/styx_ferry_soul.tres"),
	preload("res://resources/cards/styx_guard_soul.tres"),
]
const MARKS: Array[StringName] = [&"凋零烙印", &"禁制烙印", &"报业烙印", &"混乱烙印", &"放逐烙印"]
const ORIGINS: Array[StringName] = [&"凋零之源", &"禁制之源", &"报业之源", &"混乱之源", &"放逐之源"]
const PLAGUES: Array[StringName] = [&"鲜血疫病", &"冰寒疫病", &"朽坏疫病"]
const BOSS_IDS := [&"forest_chief", &"forest_soul_collector", &"crystal_dragon_head", &"crystal_dragon_body", &"crystal_dragon_tail"]
const EPSILON := 0.0001 # 与战斗时钟的到期判断一致
var c: Node
var frost_count := 0
var undead_deaths := 0
var warrior_baselines := {}
var tributes := {}
var completed := {}
var sealed := {}
var spent_rings := {}
var confused := {}
var silence_until := {}
var wither_hits := {}
var attackers := {}
var collectors := [0, 0]
var domains := {}
var delayed_summons: Array[Dictionary] = []
var plague_ticks: Array[Dictionary] = []
var rite := {}
var to_restore := {}
var previous_max := {}
var opening := true
var undead_pool: Array[CardData] = []
var tomb_equipment: Array[CardData] = []
var pending_damage: Array[BattleEffectEvent] = []


func initialize(controller: Node, previous_frost: int) -> void:
	c = controller
	frost_count = previous_frost
	for card: CardData in c._reward_card_catalog:
		if card == null or not card.is_available or card.is_derived: continue
		if card.pack_id == &"styx_tomb" and card.card_type == CardData.CardType.EQUIPMENT:
			tomb_equipment.append(card)
		if card.card_type != CardData.CardType.MINION or card.race_type != CardData.RaceType.UNDEAD: continue
		if card.pack_id == &"development_test": continue
		if card.pack_id != &"styx_tomb" and not c._player_enabled_packs.is_empty() and not c._player_enabled_packs.has(String(card.pack_id)): continue
		undead_pool.append(card)
	for s: BattleSquadState in c.get_all_states(): joined(s)
	for spell: OwnedCard in c._get_all_prepared_spell_instances():
		if spell.card_data.id == &"styx_bone_domain": domains[spell] = 4.0
	sync_auras()


func active(s: BattleSquadState, id: StringName, item := false, dead := false) -> bool:
	return c.twisted_vein.active(s, id, item, dead)


func living(s: BattleSquadState) -> bool:
	return s != null and s.alive and s.current_health > 0 and not s.is_banished


func undead(s: BattleSquadState) -> bool:
	return s != null and s.has_effective_race(CardData.RaceType.UNDEAD)


func soul(s: BattleSquadState) -> bool:
	for card: CardData in SOULS:
		if card.id == s.get_effect_source().id: return true
	return false


func boss(s: BattleSquadState) -> bool:
	return s.get_effect_source().has_keyword(&"boss") or s.get_effect_source().id in BOSS_IDS


func pick(pool: Array) -> Variant:
	return null if pool.is_empty() else pool[c._random.randi_range(0, pool.size() - 1)]


func enemies(side: int) -> Array[BattleSquadState]:
	return c.get_primary_target_candidates(1 - side).filter(func(s: BattleSquadState) -> bool: return not s.has_effective_shadow())


func add(s: BattleSquadState, stat: int, amount: float, key: StringName) -> void:
	c.twisted_vein.add_modifier(s, stat, amount, key)
	if stat == Stat.ZEAL: s.refresh_cooldown_after_modifier_change()


func damage(source: BattleSquadState, target: BattleSquadState, amount: float, label: String, fixed := false, pierce := false, spell: OwnedCard = null) -> void:
	if not living(target): return
	var e: BattleEffectEvent = c.twisted_vein.make_event(source, target, amount, CardData.ActionType.MAGIC, not fixed, label)
	e.fixed_damage = fixed
	e.pierces_armor = pierce
	if spell != null: e.source_owned_card_instance_id = spell.instance_id
	pending_damage.append(e)


func flush_damage() -> void:
	while not pending_damage.is_empty():
		var e: BattleEffectEvent = pending_damage.pop_front()
		c.launch_content_effect(e)


func joined(s: BattleSquadState) -> void:
	if active(s, &"styx_stacked_bones") or active(s, &"styx_royal_coffin"):
		s.apply_sleep(&"styx_sleep", c.elapsed_seconds + 60.0)
	if s.get_effect_source() == null: return
	if s.get_effect_source().id == WARRIOR.id:
		if s.battle_summoned or s.life_generation > 0: frost_count += 1
		if not warrior_baselines.has(s): warrior_baselines[s] = 1 if s.battle_summoned else 0
		for warrior: BattleSquadState in warrior_baselines:
			if not active(warrior, WARRIOR.id): continue
			var bonus: int = frost_count - int(warrior_baselines[warrior])
			var delta := bonus - int(warrior.buff_stacks.get(&"styx_frost_applied", 0))
			if delta > 0:
				add(warrior, Stat.ACTION_VALUE, delta, WARRIOR.id)
				warrior.apply_armor_exact(delta)
				warrior.buff_stacks[&"styx_frost_applied"] = bonus
	for slot: Dictionary in s.squad_data.get_visible_wound_slots(true):
		var owner := s.squad_data.get_owned_card(slot.card)
		if owner == null: continue
		var id := StringName(owner.wound_slots[slot.slot_index].get("wound_id", ""))
		if id in PLAGUES: track_plague(s, owner, slot.slot_index, id)
	previous_max[s] = s.get_max_health()


func free_slots(s: BattleSquadState) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for slot: Dictionary in s.squad_data.get_visible_wound_slots():
		var owner := s.squad_data.get_owned_card(slot.card)
		if owner == null: continue
		var wound := owner.wound_slots[slot.slot_index]
		if not wound.get("locked", false) and String(wound.get("wound_id", "")).is_empty() and not s.is_injury_masked(StringName("%s:wound:%d" % [owner.instance_id, slot.slot_index])):
			result.append({"owner":owner, "slot_index":slot.slot_index})
	return result


func inflict(s: BattleSquadState, id: StringName = &"") -> bool:
	if not living(s): return false
	if (id.is_empty() or id in PLAGUES) and active(s, &"styx_orb", true): return false
	var slots := free_slots(s)
	if slots.is_empty(): return false
	if id.is_empty(): id = pick(PLAGUES)
	var choice: Dictionary = pick(slots)
	var owner: OwnedCard = choice.owner
	var index: int = choice.slot_index
	var original := owner.wound_slots[index].duplicate(true)
	if not owner.set_wound_slot(index, {"wound_id":id, "level":1, "temporary":true}): return false
	c._temporary_wound_slot_mutations.append({"state":s, "owner":owner, "slot_index":index, "original_state":original})
	s._load_owned_card_injuries()
	if id in PLAGUES: track_plague(s, owner, index, id)
	sync_auras()
	return true


func track_plague(s: BattleSquadState, owner: OwnedCard, index: int, id: StringName) -> void:
	if id == &"朽坏疫病": return
	plague_ticks.append({"state":s, "instance":StringName("%s:wound:%d" % [owner.instance_id, index]), "id":id, "remaining":2.0})


func plague_running(entry: Dictionary) -> bool:
	var s: BattleSquadState = entry.state
	return living(s) and not active(s, &"styx_orb", true) and entry.instance in s.get_unmasked_active_injuries()


func emblems(s: BattleSquadState) -> Array[StringName]:
	var result: Array[StringName] = []
	for card: CardData in s.squad_data.horizontal_cards:
		var owner := s.squad_data.get_owned_card(card)
		if owner == null: continue
		for index: int in s.squad_data.get_visible_emblem_slot_indices(card, true):
			var slot := owner.emblem_slots[index]
			if not s.is_emblem_masked(StringName(slot.get("instance_id",""))):
				result.append(StringName(slot.get("emblem_id","")))
	return result


func sync_auras() -> void:
	var musicians := [0, 0]
	var mourners := [0, 0]
	var plagues := 0
	var states: Array = c.get_all_states()
	for s: BattleSquadState in states:
		if not living(s): continue
		if active(s, &"styx_mourning_soul"): mourners[s.side] += 1
		if active(s, &"styx_musician") and c.effect_runtime._has_living_same_race_neighbors_on_both_sides(s):
			musicians[s.side] += 1
		var local := 0
		if not active(s, &"styx_orb", true):
			for id: StringName in c._get_unmasked_wound_ids(s):
				if id in PLAGUES: local += 1
		plagues += local
		if s.has_unmasked_wound(&"朽坏疫病") and not active(s, &"styx_orb", true):
			s.current_health = minf(1.0, s.current_health)
			s.current_armor = 0.0
		var zeal := 4 if s.has_unmasked_wound(&"识咒") else 0
		var value := 2 if zeal else 0
		if active(s, &"styx_pathogen"): value += local * 3
		if active(s, &"styx_stele_blade", true): value += emblems(s).size() * 2
		var priority := -5 if s.has_unmasked_wound(&"混乱烙印") else 0
		if active(s, &"styx_light_stone", true): priority -= 3
		c.silvermoon.set_aura(s, Stat.ACTION_VALUE, value, &"styx_personal")
		c.silvermoon.set_aura(s, Stat.ZEAL, zeal, &"识咒")
		c.silvermoon.set_aura(s, Stat.TARGET_PRIORITY, priority, &"styx_priority")
		check_health_gain(s)
	for s: BattleSquadState in states:
		if not living(s): continue
		var amount := -int(mourners[1 - s.side])
		if undead(s): amount += int(musicians[s.side])
		c.silvermoon.set_aura(s, Stat.ACTION_VALUE, amount, &"styx_field")
		c.silvermoon.set_aura(s, Stat.ZEAL, 2 * plagues if active(s, &"styx_plague_source") else 0, &"styx_plague_source")


func check_health_gain(s: BattleSquadState) -> void:
	var maximum := s.get_max_health()
	var before := int(previous_max.get(s, maximum))
	previous_max[s] = maximum
	if maximum > before and not opening and active(s, &"styx_blood_ring", true):
		damage(s, pick(enemies(s.side)), 1, "血花戒")


func healed(target: BattleSquadState, amount: float) -> void:
	for s: BattleSquadState in c.get_all_states():
		if s != target and active(s, &"styx_blood_flower"):
			add(s, Stat.MAX_HEALTH, amount, &"styx_blood_flower")


func banish(s: BattleSquadState, seconds: float, side: int) -> void:
	if not living(s) or boss(s): return
	s.is_banished = true
	c.silvermoon.banishments[s] = {"until":c.elapsed_seconds + seconds, "by_side":side, "spell_id":&""}
	c.effect_runtime.recheck_continuous_conditions()
	sync_auras()


func has_survivors(side: int) -> bool:
	for s: BattleSquadState in c.get_living_states(side, true):
		if not s.is_banished or c.silvermoon.banishments.get(s, {}).get("by_side", -1) != 1 - side: return true
	return false


func sacrifice(spell: OwnedCard) -> bool:
	if not c.notify_spell_triggered(spell.instance_id, 0): return false
	var candidates: Array[BattleSquadState] = []
	for s: BattleSquadState in c.get_all_states():
		if living(s) and not boss(s) and not free_slots(s).is_empty(): candidates.append(s)
	var available := MARKS.duplicate()
	while not candidates.is_empty() and not available.is_empty():
		var s: BattleSquadState = candidates.pop_at(c._random.randi_range(0, candidates.size() - 1))
		var mark: StringName = available.pop_at(c._random.randi_range(0, available.size() - 1))
		if inflict(s, mark):
			tributes[s] = mark
			s.grant_runtime_keyword(&"dazzling", -51001)
	c.effect_runtime.recheck_continuous_conditions()
	return true


func check_coffins() -> void:
	for s: BattleSquadState in tributes:
		if s.alive: return
	for s: BattleSquadState in c.get_all_states():
		if living(s) and s.get_effect_source() != null and s.get_effect_source().id == &"styx_royal_coffin": s.current_health = 0.0


func open_coffin(s: BattleSquadState) -> void:
	var lord: BattleSquadState = c.summon_content_minion(s, ASHMAR)
	if lord == null: return
	c.present_keyword(&"last_wish", s, lord)
	var owner := lord.squad_data.get_effect_source_instance()
	for i: int in MARKS.size():
		if not completed.has(MARKS[i]): continue
		owner.set_emblem_slot(i, {"emblem_id":ORIGINS[i], "instance_id":"%s:origin:%d" % [owner.instance_id,i], "temporary":true})
		lord.apply_armor_exact(10)


func rush(s: BattleSquadState) -> void:
	if not living(s) or s.battle_summoned: return
	if active(s, &"styx_bone_collector"):
		collectors[s.side] += 1
		c.present_keyword(&"rush", s)
	if active(s, &"styx_frost_shaper"): shape_frost(s, &"rush")
	if active(s, &"styx_skull"):
		var candidates := enemies(s.side).filter(func(t: BattleSquadState) -> bool: return not boss(t))
		var target: BattleSquadState = pick(candidates)
		if target != null:
			target.apply_sleep(&"styx_skull", c.elapsed_seconds + 5.0)
			c.present_keyword(&"rush", s, target)
	if s.has_unmasked_wound(&"禁制烙印"):
		c.twisted_vein.gain_health(s, s.get_max_health(), &"禁制烙印")
		c.present_keyword(&"rush", s, s)
	if s.has_unmasked_wound(&"放逐烙印"):
		for neighbor: BattleSquadState in c._get_adjacent_allies(s): banish(neighbor, 30.0, s.side)
		add(s, Stat.ACTION_VALUE, s.get_action_value_without_reinforcement(), &"放逐烙印")
		c.present_keyword(&"rush", s, s)
	if active(s, &"styx_phantom_pendant", true): duplicate_team(s)
	if active(s, &"styx_scalpel", true):
		var first: BattleSquadState
		for neighbor: BattleSquadState in c._get_adjacent_allies(s):
			if not living(neighbor): continue
			c.trigger_living_last_wishes(neighbor)
			if first == null: first = neighbor
		if first != null: c.present_keyword(&"rush", s, first, s.squad_data.get_equipped_item().instance_id)


func duplicate_team(s: BattleSquadState) -> void:
	var team := s.squad_data.duplicate_squad()
	team.indicator_attachments.clear()
	for item: OwnedCard in team.get_equipped_items(): team.unequip_item(item)
	var prefix := "%s:phantom:%d:" % [c.battle_instance_id, c._next_state_runtime_id]
	for card: CardData in s.squad_data.horizontal_cards:
		var original := s.squad_data.get_owned_card(card)
		var snapshot := original.capture_state()
		snapshot.instance_id = StringName(prefix + String(original.instance_id))
		snapshot.companion_source_id = &""
		var copy := OwnedCard.new()
		if not copy.restore_state(snapshot): return
		for slot: Dictionary in copy.emblem_slots:
			if not slot.is_empty(): slot.instance_id = prefix + String(slot.get("instance_id",""))
		if not team.replace_owned_card(card, copy): return
	var pendant := OwnedCard.new()
	pendant.initialize(s.squad_data.get_equipped_item().card_data, StringName(prefix + "pendant"), 0, c._random)
	team.equip_item(pendant)
	if not c.has_summon_space(s, team.get_unit_count()): return
	var clone: BattleSquadState = c.summon_content_squad(s, team, -1, true)
	if clone != null: c.present_keyword(&"rush", s, clone, s.squad_data.get_equipped_item().instance_id)


func halve_phantom(clone: BattleSquadState) -> void:
	add(clone, Stat.ACTION_VALUE, -floori(clone.get_action_value_without_reinforcement() * 0.5), &"styx_phantom_pendant")
	add(clone, Stat.MAX_HEALTH, -floori(clone.get_max_health() * 0.5), &"styx_phantom_pendant")
	clone.current_health = clone.get_max_health()
	clone.current_armor = roundi(clone.current_armor * 0.5)
	clone.force_boundary_sync()


func secondary_choice(s: BattleSquadState, candidates: Array) -> Array:
	if s.get_effect_source() == null or s.get_effect_source().rarity >= CardData.Rarity.III: return candidates
	var ordinary := candidates.filter(func(t: BattleSquadState) -> bool: return not active(t, &"styx_crown", true))
	return ordinary if not ordinary.is_empty() else candidates


func forced_target(s: BattleSquadState, type: int) -> BattleSquadState:
	if type in [CardData.ActionType.HEAL, CardData.ActionType.DEFENSE]: return null
	var options: Array[BattleSquadState] = []
	if undead(s):
		for ally: BattleSquadState in c.get_primary_target_candidates(s.side):
			if ally != s and active(ally, &"styx_gravedigger"): options.append(ally)
	if options.is_empty() and active(s, WORM.id):
		for t: BattleSquadState in c.get_all_states():
			if t != s and undead(t) and living(t) and not t.has_effective_shadow() and not t.blocks_primary_target(): options.append(t)
	return pick(options)


func draw_undead() -> CardData:
	if c._card_reward_picker.config.is_empty() and not c._card_reward_picker.load_config(): return null
	return c._card_reward_picker._draw_by_rarity_weights(undead_pool, c._random, CardData.Rarity.I, c._reward_held_card_counts())


func piles() -> Array:
	var result := []
	for rock: RefCounted in c.player_resource_states + c.enemy_resource_states:
		if not rock.destroyed and rock.owned_card.card_data.id == BONES.id: result.append(rock)
	return result


func consume_bones() -> bool:
	var rock: RefCounted = pick(piles())
	if rock == null: return false
	rock.apply_damage(rock.current_health)
	rock.harvested = true
	bones_removed()
	return true


func bones_removed() -> void:
	for s: BattleSquadState in c.get_all_states():
		if not active(s, &"styx_stacked_bones") or s.current_armor < 1: continue
		if c.spawn_content_resource(BONES, s.side) != null: s.destroy_armor_exact(1)


func shape_frost(s: BattleSquadState, keyword: StringName) -> void:
	if consume_bones():
		var summoned: BattleSquadState = c.summon_content_minion(s, WARRIOR)
		if summoned != null: c.present_keyword(keyword, s, summoned)


func echo(s: BattleSquadState) -> void:
	confused.erase(s)
	var target: BattleSquadState
	if active(s, &"styx_lich"):
		add(s, Stat.ZEAL, 1, &"styx_lich")
		target = s
	if active(s, &"styx_digger") and c.spawn_content_resource(BONES, s.side) != null: target = s
	if active(s, &"styx_bone_fiend") and consume_bones(): target = c.summon_content_minion(s, pick(SOULS))
	if active(s, &"styx_summoner") and consume_bones(): target = c.summon_content_minion(s, draw_undead())
	if active(s, &"styx_ferry_soul"):
		target = pick(enemies(s.side).filter(func(t: BattleSquadState) -> bool: return not boss(t)))
		banish(target, 4.0, s.side)
	if active(s, &"styx_red_bone"):
		var hp := s.current_health
		s.apply_armor_exact(hp, s)
		s.lose_health_without_damage(maxf(0.0, hp - maxf(1.0, hp * 0.5)))
		target = s
	if target != null: c.present_keyword(&"echo", s, target)
	if s.has_unmasked_wound(&"凋零烙印"):
		add(s, Stat.ZEAL, 10, &"凋零烙印")
		damage(s, s, 5, "凋零烙印", true)
		c.present_keyword(&"echo", s, s)
	var item_target: BattleSquadState
	if active(s, &"styx_bell", true): item_target = c.summon_content_minion(s, draw_undead())
	if active(s, &"styx_bone_wand", true):
		item_target = c.summon_content_minion(s, draw_undead())
		if item_target != null: inflict(item_target, &"识咒")
	if active(s, &"styx_flute", true):
		for ally: BattleSquadState in c.get_living_states(s.side):
			if undead(ally):
				add(ally, Stat.REINFORCEMENT, 2, &"styx_flute")
				if item_target == null: item_target = ally
	if item_target != null: c.present_keyword(&"echo", s, item_target, s.squad_data.get_equipped_item().instance_id)
	if undead(s) and collectors[s.side] > 0:
		var first: BattleSquadState
		for neighbor: BattleSquadState in c._get_adjacent_allies(s):
			if living(neighbor) and undead(neighbor):
				add(neighbor, Stat.REINFORCEMENT, collectors[s.side], &"styx_bone_collector")
				if first == null: first = neighbor
		if first != null: c.present_keyword(&"echo", s, first)


func melee(e: BattleEffectEvent) -> bool:
	return e.is_damage() and (e.action_type == CardData.ActionType.MELEE or e.dual_melee_ranged) and not e.is_environment_damage and not e.fixed_damage


func before_damage(e: BattleEffectEvent) -> void:
	if active(e.source, ASHMAR.id) and e.source.side != e.target.side and attackers.get(e.source, {}).has(e.target) and &"报业之源" in emblems(e.source):
		e.exact_amount *= 2.0
		if e.formula != null:
			e.formula.other_multipliers.append({"name":"报业之源", "value":2.0})
			e.formula.exact_result = e.exact_amount


func on_hit(e: BattleEffectEvent) -> void:
	var s := e.source
	var t := e.target
	if melee(e):
		if active(t, &"styx_crystal_leg", true): add(t, Stat.ZEAL, -1, &"styx_crystal_leg")
		if active(t, &"styx_crawler") and living(s):
			damage(t, s, c._roll_probability(t, 5, 1).total, "腐肉爬行者")
	if e.missed or s == null: return
	if e.is_damage() and e.effective_amount > 0:
		if t.get_effect_source().id == ASHMAR.id:
			if not attackers.has(t): attackers[t] = {}
			attackers[t][s] = true
		if e.health_amount > 0 and active(s, &"styx_ice_elemental"):
			add(t, Stat.MAX_HEALTH, -e.health_amount, &"styx_ice_elemental")
			if t.get_max_health() <= 0: destroy(t, s, e)
	if e.effect_kind == BattleEffectEvent.EffectKind.HEALING and active(s, &"styx_red_tear"):
		add(t, Stat.MAX_HEALTH, maxf(e.exact_amount - e.effective_amount, 0.0), &"styx_red_tear")
	if not e.is_base_action or e.suppresses_echo: return
	if active(s, &"styx_lich"): add(t, Stat.ZEAL, -2, &"styx_lich")
	if active(s, &"styx_frozen_sword", true):
		add(t, Stat.ZEAL, -3, &"styx_frozen_sword")
		add(s, Stat.ZEAL, -1, &"styx_frozen_sword")
		c.present_keyword(&"echo", s, t, s.squad_data.get_equipped_item().instance_id)
	if active(s, &"styx_plague_source") and e.is_damage() and inflict(t): c.present_keyword(&"echo", s, t)
	if not active(s, ASHMAR.id): return
	var origins := emblems(s)
	if &"凋零之源" in origins and not (e.is_link_copy or e.is_equipment_repeat or e.is_silvermoon_repeat):
		if not wither_hits.has(s): wither_hits[s] = {}
		var hits: Dictionary = wither_hits[s]
		hits[t] = int(hits.get(t, 0)) + 1
		if hits[t] >= 3:
			hits.erase(t)
			destroy(t, s, e)
	if &"禁制之源" in origins:
		silence_until[t] = c.elapsed_seconds + 4.0
		t.grant_runtime_keyword(&"styx_suppressed", -51002)
		c.present_keyword(&"echo", s, t)
	if &"混乱之源" in origins:
		confused[t] = true
		c.present_keyword(&"echo", s, t)
	if &"放逐之源" in origins:
		var target: BattleSquadState = pick(enemies(s.side).filter(func(other: BattleSquadState) -> bool: return not boss(other)))
		banish(target, 5.0, s.side)
		if target != null: c.present_keyword(&"echo", s, target)


func action_finished(e: BattleEffectEvent) -> void:
	if e == null or not e.is_base_action or not rite.has(e.source): return
	if rite[e.source] is BattleEffectEvent and rite[e.source] != e: return
	if rite.erase(e.source) and living(e.source):
		destroy(e.source, null, e)
		c.spawn_content_resource(BONES, e.source.side)


func destroy(s: BattleSquadState, killer: BattleSquadState, e: BattleEffectEvent) -> void:
	if not living(s): return
	s.pending_kill_event = e
	s.pending_kill_source = killer
	s.current_health = 0


func trigger(spell: OwnedCard, repeat := false) -> bool:
	var index: int = c._spell_activations_by_instance.get(spell.instance_id, {}).size() if repeat else 0
	if not c.notify_spell_triggered(spell.instance_id, index): return false
	c._present_nonpausing_spell(spell)
	return true


func on_spell() -> void:
	for noble: BattleSquadState in c.get_all_states():
		if not active(noble, &"styx_noble_soul"): continue
		var first: BattleSquadState
		for t: BattleSquadState in c.get_all_states():
			if living(t) and soul(t) and not t.is_sleeping(c.elapsed_seconds) and c._charge_state(t, 2, noble):
				if first == null: first = t
		if first != null: c.present_keyword(&"incantation", noble, first)


func summoned(s: BattleSquadState) -> void:
	if not undead(s): return
	for spell: OwnedCard in c._get_all_prepared_spell_instances():
		if c._spell_side_by_instance[spell.instance_id] != s.side: continue
		match spell.card_data.id:
			&"styx_requiem":
				if trigger(spell):
					add(s, Stat.ACTION_VALUE, 5, &"styx_requiem")
					rite[s] = true
			&"styx_plague_breath":
				if not trigger(spell): continue
				var pool := enemies(s.side)
				pool.sort_custom(func(a: BattleSquadState, b: BattleSquadState) -> bool: return a.current_health > b.current_health)
				if pool.is_empty(): continue
				var t := pool[0]
				var event: BattleEffectEvent = c.twisted_vein.make_event(null, t, 5, CardData.ActionType.MAGIC, true, "疫病吐息")
				event.source_owned_card_instance_id = spell.instance_id
				c._apply_effect_event(event)
				if living(t): inflict(t)


func blessing(spell: OwnedCard, side: int) -> void:
	var pool: Array[BattleSquadState] = c.get_primary_target_candidates(side)
	if pool.is_empty() or not trigger(spell): return
	pool.sort_custom(func(a: BattleSquadState, b: BattleSquadState) -> bool: return a.get_max_health() > b.get_max_health())
	var t := pool[0]
	var lost := t.get_max_health() - 1
	add(t, Stat.MAX_HEALTH, -lost, &"styx_blood_blessing")
	t.current_health = 1.0
	add(t, Stat.REINFORCEMENT, lost, &"styx_blood_blessing")
	c.execute_immediate_action(t, t.get_effective_action_type())


func death_spells(s: BattleSquadState) -> void:
	if not undead(s): return
	undead_deaths += 1
	for spell: OwnedCard in c._get_all_prepared_spell_instances():
		var side: int = c._spell_side_by_instance[spell.instance_id]
		match spell.card_data.id:
			&"styx_spirit_arrow":
				if soul(s) and trigger(spell, true): damage(null, pick(enemies(side)), 3, "虚灵箭", true, true, spell)
			&"styx_river_power":
				if undead_deaths >= 3 and trigger(spell):
					for t: BattleSquadState in c.get_all_states():
						if not living(t) or not undead(t): continue
						var e := BattleEffectEvent.new()
						e.source_owned_card_instance_id = spell.instance_id
						destroy(t, null, e)
						to_restore[t] = true
			&"styx_frozen_bone":
				if s.side != side or s.get_effect_source().id != WARRIOR.id or not trigger(spell): continue
				var count := 0
				for rock: RefCounted in piles():
					var mining: BattleEffectEvent = c.make_mining_event(s, rock)
					mining.is_base_action = false
					c._apply_effect_event(mining)
					if rock.destroyed: count += 1
				if count > 0: delayed_summons.append({"side":side,"at":c.elapsed_seconds + 10.0,"count":count,"spell":spell})


func next_delay() -> float:
	var delay := INF
	for at: float in silence_until.values() + domains.values(): delay = minf(delay, maxf(0.0, at - c.elapsed_seconds))
	for entry: Dictionary in plague_ticks:
		if plague_running(entry): delay = minf(delay, entry.remaining)
	for entry: Dictionary in delayed_summons: delay = minf(delay, maxf(0.0, entry.at - c.elapsed_seconds))
	return 0.0 if not pending_damage.is_empty() else delay


func advance(seconds: float) -> void:
	for entry: Dictionary in plague_ticks:
		if plague_running(entry): entry.remaining = maxf(0, entry.remaining - seconds)
	for t: BattleSquadState in silence_until:
		if t.is_banished: silence_until[t] += seconds


func process_due() -> void:
	for s: BattleSquadState in silence_until.keys():
		if silence_until[s] <= c.elapsed_seconds + EPSILON:
			silence_until.erase(s)
			s.revoke_runtime_keyword(&"styx_suppressed", -51002)
			c.effect_runtime.recheck_continuous_conditions()
	for spell: OwnedCard in domains:
		if domains[spell] <= c.elapsed_seconds + EPSILON:
			domains[spell] += 4.0
			if trigger(spell, true): c.spawn_content_resource(BONES, c._spell_side_by_instance[spell.instance_id])
	for entry: Dictionary in delayed_summons.duplicate():
		if entry.at > c.elapsed_seconds + EPSILON: continue
		delayed_summons.erase(entry)
		var anchor := BattleSquadState.new()
		anchor.side = entry.side
		anchor.row_key = c._front_row_for_side(entry.side)
		anchor.statistics_source_id = entry.spell.instance_id
		anchor.formation_index = -1
		for t: BattleSquadState in c.get_living_states(entry.side, true):
			if t.row_key == anchor.row_key: anchor.formation_index = maxi(anchor.formation_index, t.formation_index)
		for i in entry.count:
			var created: BattleSquadState = c.summon_content_minion(anchor, WARRIOR)
			if created == null: break
			anchor = created
	for entry: Dictionary in plague_ticks:
		if entry.remaining > EPSILON or not plague_running(entry): continue
		entry.remaining = 2.0
		var s: BattleSquadState = entry.state
		if entry.id == &"冰寒疫病":
			add(s, Stat.ZEAL, -1, entry.id)
			s.apply_armor_exact(1)
		elif not s.has_effective_race(CardData.RaceType.CONSTRUCT):
			damage(s, s, 3, "鲜血疫病", true, true)
			damage(s, pick(enemies(s.side)), 1, "鲜血疫病")
	flush_damage()


func defeated(s: BattleSquadState) -> void:
	if tributes.has(s):
		completed[tributes[s]] = true
		tributes.erase(s)
	rite.erase(s)
	death_spells(s)
	last_wish(s, true)
	for witness: BattleSquadState in c.get_all_states():
		if active(witness, &"styx_ghoul") and not s.has_effective_race(CardData.RaceType.CONSTRUCT):
			add(witness, Stat.ZEAL, 1, &"styx_ghoul")
			c.twisted_vein.gain_health(witness, 3, &"styx_ghoul")
	var killer := s.pending_kill_source
	if active(killer, WORM.id) and undead(s):
		for attempt in 2:
			if c.summon_content_minion(killer, WORM) == null: break
	if active(killer, ASHMAR.id) and killer.side != s.side and &"凋零之源" in emblems(killer):
		add(killer, Stat.ACTION_VALUE, 1, &"凋零之源")


func last_wish(s: BattleSquadState, real: bool) -> void:
	var first: BattleSquadState
	if active(s, &"styx_royal_coffin", false, true): open_coffin(s)
	if active(s, &"styx_servant_coffin", false, true) and sealed.has(s):
		var original: BattleSquadState = sealed[s]
		to_restore[original] = true
		sealed.erase(s)
		first = original
	if active(s, &"styx_funeral_soul", false, true):
		for ally: BattleSquadState in c.get_living_states(s.side):
			if living(ally):
				add(ally, Stat.ACTION_VALUE, 2, &"styx_funeral_soul")
				if first == null: first = ally
	if active(s, &"styx_sarcophagus", false, true): first = c.summon_content_minion(s, draw_undead())
	if active(s, &"styx_frost_shaper", false, true): shape_frost(s, &"last_wish")
	if active(s, &"styx_banshee", false, true):
		for t: BattleSquadState in c.get_all_states():
			if living(t) and not undead(t):
				damage(s, t, 1, "尖啸怨灵")
				if first == null: first = t
	if active(s, &"styx_figurine", false, true):
		var pool: Array = c.get_living_states(s.side).filter(func(t: BattleSquadState) -> bool: return living(t) and undead(t) and not t.is_sleeping(c.elapsed_seconds))
		var t: BattleSquadState = pick(pool)
		if t != null and c.execute_immediate_action(t, t.get_effective_action_type()): first = t
	if first != null: c.present_keyword(&"last_wish", s, first)
	if not real: return
	if active(s, &"styx_bloated", false, true) and inflict(s.pending_kill_source): c.present_keyword(&"last_wish", s, s.pending_kill_source)
	if active(s, &"styx_gravedigger", false, true): award_item(s)
	if active(s, &"styx_zombie", false, true) and c._roll_probability(s, 10).total > 5:
		to_restore[s] = true
		c.present_keyword(&"last_wish", s)
	if not active(s, &"styx_orb", true, true):
		for wound: StringName in c._get_unmasked_wound_ids(s):
			if wound == &"朽坏疫病" and c._roll_probability(s, 10).total > 5:
				to_restore[s] = true
				c.present_keyword(&"last_wish", s)
	if active(s, &"styx_rest_ring", true, true) and not to_restore.has(s):
		var ring := s.squad_data.get_equipped_item()
		if spent_rings.has(ring.instance_id): return
		spent_rings[ring.instance_id] = true
		var box: BattleSquadState = c.summon_content_minion(s, COFFIN)
		if box != null:
			sealed[box] = s
			c.present_keyword(&"last_wish", s, box, ring.instance_id)
			to_restore.erase(s)


func restore_dead() -> void:
	for s: BattleSquadState in to_restore.keys():
		to_restore.erase(s)
		if s.alive: continue
		if s.permanently_destroyed or not c.has_summon_space(s, s.squad_data.get_unit_count()): continue
		for other: BattleSquadState in c.get_all_states():
			if other != s and (other.alive or other.is_repairing) and other.row_key == s.row_key and other.formation_index >= s.formation_index:
				other.formation_index += 1
		if s.equipped_card_is(&"styx_rest_ring") and spent_rings.has(s.squad_data.get_equipped_item().instance_id):
			s.squad_data.unequip_item()
		var summoned_before := s.battle_summoned
		var override := s.runtime_base_cooldown_override
		c.reset_content_state(s, s.squad_data)
		s.runtime_base_cooldown_override = override
		s.battle_summoned = summoned_before
		s.life_generation += 1
		s.reset_action_cooldown()
		plague_ticks = plague_ticks.filter(func(entry: Dictionary) -> bool: return entry.state != s)
		joined(s)
		c._register_formation_wounds(s)
		s.apply_dark_rune_reinforcement()
		c.recalculate_logical_layout()
		summoned(s)
		c.squad_revived.emit(s)


func award_item(s: BattleSquadState) -> void:
	var killer := s.pending_kill_source
	var recipient := killer
	if killer == null:
		if s.pending_kill_event == null: return
		var side: int = c._spell_side_by_instance.get(s.pending_kill_event.source_owned_card_instance_id, -1)
		if side < 0: return
		recipient = BattleSquadState.new()
		recipient.side = side
		recipient.runtime_id = s.runtime_id
	var held: Dictionary = c._reward_held_card_counts() if recipient.side == 0 else {}
	for other: BattleSquadState in c.get_all_states():
		if other.side == recipient.side:
			for item: OwnedCard in other.squad_data.get_equipped_items(): held[item.card_data.id] = 1
	for entry: Dictionary in c.run_reward_ledger.get_entries():
		if entry.side == recipient.side and entry.kind == BattleRunRewardLedger.KIND_OWNED_CARD_AWARD:
			held[StringName(entry.parameters.card_id)] = 1
	var pool := tomb_equipment.filter(func(card: CardData) -> bool: return not held.has(card.id))
	var item: CardData = pick(pool)
	if item == null: return
	var owner := BattleEffectOwnerRef.for_state(recipient, BattleEffectDefinition.OwnerKind.OWNING_PLAYER)
	if not c.record_pending_run_reward(owner, BattleRunRewardLedger.KIND_OWNED_CARD_AWARD, 1, &"styx_gravedigger", s.runtime_id, roundi(c.elapsed_seconds * 1000000.0), {"card_id":item.id, "card_name":item.display_name}): return
	c.present_keyword(&"last_wish", s, killer)
	if living(killer) and killer.squad_data.get_equipped_item() == null: c.equip_reward_on(killer, item)
