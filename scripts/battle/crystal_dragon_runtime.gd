extends RefCounted

## 地龙的十四个逻辑槽位及其连锁。弹道、资源板、状态和退场均由正式战斗执行。
const HEAD := &"crystal_dragon_head"
const BODY := &"crystal_dragon_body"
const TAIL := &"crystal_dragon_tail"
const SPELL := &"elemental_crystal_spell"
const CORE := &"crystal_dragon_core"
const TAIL_CARD = preload("res://resources/cards/crystal_dragon_tail.tres")
const ROW_SLOTS: int = 7 # 前后排各七个地龙槽，含阵亡空位
const BODY_DAMAGE: float = 2.0 # 躯干移动时的基础远程伤害

var controller: Node
var head: BattleSquadState
var tail: BattleSquadState
var parts: Array[BattleSquadState] = []
var direction := 1
var layout: Dictionary[BattleSquadState, Vector3] = {}
var facing_right: Dictionary[BattleSquadState, bool] = {}
var core_grants: Dictionary[BattleSquadState, int] = {}


func initialize(battle: Node) -> void:
	controller = battle
	var bodies: Array[BattleSquadState] = []
	for state: BattleSquadState in battle.enemy_states:
		match state.get_effect_source().id:
			HEAD: head = state
			BODY: bodies.append(state)
			TAIL: tail = state
	if head == null or tail == null or bodies.size() != ROW_SLOTS * 2 - 2:
		head = null
		tail = null
		return
	parts.assign(bodies)
	parts.append(head)
	parts.append(tail)
	# 只用开场首尾位置定向，后续换位再由 reverse_on_swap 反转。
	var clockwise_distance := posmod(_slot_of(tail) - _slot_of(head), ROW_SLOTS * 2)
	direction = 1 if clockwise_distance <= ROW_SLOTS else -1
	for part: BattleSquadState in parts:
		layout[part] = _position(part)
		# 开场沿用配置桌看见的原图；首次实际横移再决定朝向。
		facing_right[part] = false


func reverse_on_swap(first: BattleSquadState, second: BattleSquadState = null) -> bool:
	if not _is_present(head) or (first not in parts and second not in parts):
		return false
	direction = -direction
	if _is_present(tail):
		var old_head := _slot_of(head)
		_place(head, _slot_of(tail))
		_place(tail, old_head)
		_commit_movement()
	return true


func after_action(actor: BattleSquadState) -> void:
	if actor == null or actor != head or not _is_present(head) or not head.has_active_content_effect(HEAD):
		return
	var slots := _occupied_slots()
	var front_exit := ROW_SLOTS - 1 if direction > 0 else 0
	var back_exit := ROW_SLOTS * 2 - 1 if direction > 0 else ROW_SLOTS
	# 两个出口同时有牌或同时为空才跨排，否则各自绕回本排。两排人数因此不变。
	var cross_rows := (slots[front_exit] == null) == (slots[back_exit] == null)
	for index: int in slots.size():
		var part := slots[index]
		if part == null:
			continue
		var next := posmod(index + direction, slots.size())
		if not cross_rows and (index == front_exit or index == back_exit):
			next = posmod(next + ROW_SLOTS, slots.size())
		_place(part, next)
	_commit_movement()


func on_layout_changed() -> void:
	if not _is_present(head):
		return
	var attacks: Array[BattleEffectEvent] = []
	for part: BattleSquadState in parts:
		if not _is_present(part):
			layout.erase(part)
			continue
		var position := _position(part)
		var before := layout.get(part, position) as Vector3
		layout[part] = position
		if before.is_equal_approx(position):
			continue
		# 比较换槽前后的横坐标。仅纵向换排或阵亡后的重居中不改变朝向。
		var slot_changed := before.x != position.x or before.y != position.y
		if slot_changed and not is_equal_approx(before.z, position.z):
			facing_right[part] = position.z > before.z
		if part.has_active_content_effect(BODY):
			var targets: Array[BattleSquadState] = controller.get_primary_target_candidates(1 - part.side)
			targets = targets.filter(func(target: BattleSquadState) -> bool: return not target.has_effective_shadow())
			if not targets.is_empty():
				var target := targets[controller._random.randi_range(0, targets.size() - 1)]
				attacks.append(controller.twisted_vein.make_event(part, target, BODY_DAMAGE, CardData.ActionType.RANGED, true, "碎晶地龙之躯移动"))
		elif part == tail and before.x != position.x and part.has_active_content_effect(TAIL):
			for target: BattleSquadState in controller.get_living_states(1 - part.side):
				if target.current_health <= 0.0 or target.has_effective_shadow() or target.blocks_primary_target():
					continue
				var attack: BattleEffectEvent = controller.twisted_vein.make_event(part, target, part.get_display_action_value(), CardData.ActionType.MELEE, true, "碎晶地龙之尾换排")
				attack.visual_kind = &"melee_attack"
				attacks.append(attack)
	if attacks.is_empty():
		return
	if controller.use_projectile_timing:
		for attack: BattleEffectEvent in attacks:
			controller.launch_content_effect(attack)
	else:
		controller.resolve_content_batch(attacks)


func resolve_dragon_deaths() -> bool:
	if head == null:
		return false
	if not _is_present(head):
		return true
	var body_count := 0
	for part: BattleSquadState in parts:
		if part != head and part != tail and _is_present(part):
			body_count += 1
	if body_count == 0:
		return true
	if _is_present(tail):
		return false
	var slots := _occupied_slots()
	var old_tail_slot := _slot_of(tail)
	for distance: int in range(1, slots.size()):
		# 龙头朝尾部走，越过旧尾后沿同一方向进入龙身。
		var part := slots[posmod(old_tail_slot + direction * distance, slots.size())]
		if part == null or part == head:
			continue
		var previous := part.squad_data.get_effect_source_instance()
		var owned := OwnedCard.new()
		owned.initialize(TAIL_CARD, previous.instance_id, previous.acquisition_order, controller._random)
		owned.resolved_runes.assign(previous.resolved_runes)
		owned.slot_layout.assign(previous.slot_layout)
		part.replace_dragon_body(SquadData.from_owned_card(owned), controller.elapsed_seconds)
		controller.present_keyword(&"last_wish", tail, part)
		parts.erase(tail)
		layout.erase(tail)
		tail = part
		break
	# 最后一节转为尾部时已经没有躯干，整条龙直接退场。
	return body_count == 1


func has_pending_death() -> bool:
	for part: BattleSquadState in parts:
		if part.alive and part.current_health <= 0.0:
			return true
	return false


func grant_core_last_wish(wearer: BattleSquadState) -> bool:
	if not controller.twisted_vein.active(wearer, CORE, true):
		return false
	for ally: BattleSquadState in controller.get_living_states(wearer.side):
		if ally.current_health > 0.0:
			core_grants[ally] = core_grants.get(ally, 0) + 1
	controller.present_keyword(&"rush", wearer, wearer, wearer.squad_data.get_equipped_item().instance_id)
	return true


func release_body_spell(defeated: BattleSquadState) -> void:
	if defeated.get_effect_source().id != BODY:
		return
	for spell: OwnedCard in controller._get_all_prepared_spell_instances():
		if spell.card_data.id != SPELL:
			continue
		var activations: Dictionary = controller._spell_activations_by_instance.get(spell.instance_id, {})
		var activation := activations.size()
		if controller.notify_spell_triggered(spell.instance_id, activation):
			controller._present_nonpausing_spell(spell)
			controller.twisted_vein.spawn_random_resource(true)


func resolve_core_last_wish(defeated: BattleSquadState) -> void:
	if defeated.is_banished or defeated.has_effective_shadow() or defeated.has_runtime_keyword(&"silenced"):
		return
	for _grant: int in core_grants.get(defeated, 0):
		if controller.twisted_vein.spawn_random_resource(true): controller.present_keyword(&"last_wish", defeated)


func _occupied_slots() -> Array[BattleSquadState]:
	var slots: Array[BattleSquadState] = []
	slots.resize(ROW_SLOTS * 2)
	for part: BattleSquadState in parts:
		if _is_present(part):
			slots[_slot_of(part)] = part
	return slots


func _slot_of(part: BattleSquadState) -> int:
	# 顺时针从前排右边向左，再从后排左边向右。
	return ROW_SLOTS + part.formation_index if controller.is_back_row(part.row_key) else ROW_SLOTS - 1 - part.formation_index


func _place(part: BattleSquadState, slot: int) -> void:
	if slot < ROW_SLOTS:
		part.row_key = controller._front_row_for_side(part.side)
		part.formation_index = ROW_SLOTS - 1 - slot
	else:
		part.row_key = controller._back_row_for_side(part.side)
		part.formation_index = slot - ROW_SLOTS


func _is_present(part: BattleSquadState) -> bool:
	return part != null and part.alive and part.current_health > 0.0


func _position(part: BattleSquadState) -> Vector3:
	return Vector3(float(controller.is_back_row(part.row_key)), part.formation_index, part.logical_center)


func _commit_movement() -> void:
	controller.recalculate_logical_layout()
	controller.formation_changed.emit()
	controller.states_changed.emit()
