class_name BattleEffectRuntime
extends RefCounted

const BattlePermanentGrowthLedger = preload("res://scripts/battle/battle_permanent_growth_ledger.gd")
const BattleRunRewardLedger = preload("res://scripts/battle/battle_run_reward_ledger.gd")

## D2-3 通用效果执行器。
## BattleController 负责战斗主循环；本对象负责效果定义、目标、生命周期、叠加与因果日志。

signal trace_emitted(entry: BattleEffectTraceEntry)
signal direct_effect_resolved(record: Dictionary)

var controller: Node
var queue := BattleEventQueue.new()
var bindings: Array[BattleEffectBinding] = []
var active_instances: Array[BattleEffectInstance] = []
var traces: Array[BattleEffectTraceEntry] = []
var full_trace_enabled := false # 开启完整条件追踪；默认只记录执行变化和失败原因
var filtered_trace_counts: Dictionary = {}
var _continuous_recheck_inputs: Array = []

var _random := RandomNumberGenerator.new()
var _next_binding_id: int = 1
var _next_instance_id: int = 1
var _counter_values: Dictionary = {}
var _counter_last_root: Dictionary = {}
var _chain_execution_counts: Dictionary = {}
var _presented_groups: Dictionary = {}


func initialize(value: Node, battle_seed: int) -> void:
	controller = value
	queue.clear()
	bindings.clear()
	active_instances.clear()
	traces.clear()
	filtered_trace_counts.clear()
	_continuous_recheck_inputs.clear()
	full_trace_enabled = full_trace_enabled or "--trace-battle-effects" in OS.get_cmdline_user_args()
	_next_binding_id = 1
	_next_instance_id = 1
	_counter_values.clear()
	_counter_last_root.clear()
	_chain_execution_counts.clear()
	_presented_groups.clear()
	# 效果选目标使用独立随机流，避免改变 D2-2 弹道随机序列。
	_random.seed = battle_seed ^ 0x5EED23


func register_definition(
	definition: BattleEffectDefinition,
	source: BattleEffectOwnerRef
) -> BattleEffectBinding:
	if source != null and source.state != null and source.owner_kind != definition.source_owner:
		source = BattleEffectOwnerRef.for_state(source.state, definition.source_owner)
	var binding := BattleEffectBinding.new()
	binding.binding_id = _next_binding_id
	_next_binding_id += 1
	binding.definition = definition
	binding.source = source
	bindings.append(binding)
	if definition.trigger == BattleEffectDefinition.Trigger.ELAPSED_BATTLE_TIME:
		var at_seconds: Variant = definition.parameters.get("at_seconds")
		if typeof(at_seconds) in [TYPE_INT, TYPE_FLOAT]:
			schedule_trigger_at(
				BattleEffectDefinition.Trigger.ELAPSED_BATTLE_TIME,
				float(at_seconds),
				{"binding_id": binding.binding_id}
			)
	return binding


func emit_trigger(
	trigger: BattleEffectDefinition.Trigger,
	context: Dictionary = {},
	parent: BattleRuntimeEvent = null
) -> BattleRuntimeEvent:
	var event := BattleRuntimeEvent.new()
	event.kind = BattleRuntimeEvent.Kind.TRIGGER
	event.trigger = trigger
	event.logical_time_us = _current_time_us()
	event.priority = BattleRuntimeEvent.Priority.TRIGGER
	event.payload = context.duplicate(true)
	if parent != null:
		event.tags.assign(parent.tags)
	queue.schedule(event, parent)
	return event


func schedule_trigger_at(
	trigger: BattleEffectDefinition.Trigger,
	absolute_seconds: float,
	context: Dictionary = {},
	parent: BattleRuntimeEvent = null
) -> BattleRuntimeEvent:
	var event := BattleRuntimeEvent.new()
	event.kind = BattleRuntimeEvent.Kind.TRIGGER
	event.trigger = trigger
	event.logical_time_us = BattleEventQueue.seconds_to_us(absolute_seconds)
	event.priority = BattleRuntimeEvent.Priority.TRIGGER
	event.payload = context.duplicate(true)
	if parent != null:
		event.tags.assign(parent.tags)
	queue.schedule(event, parent)
	return event


func process_due(seconds: float) -> void:
	var time_us := BattleEventQueue.seconds_to_us(seconds)
	while process_next_due_us(time_us):
		pass


func process_next_due_us(logical_time_us: int) -> bool:
	var event := queue.pop_next_due(logical_time_us)
	if event == null:
		return false
	_dispatch_due_event(event)
	return true


func process_due_for_root(seconds: float, root_event_id: int) -> void:
	var time_us := BattleEventQueue.seconds_to_us(seconds)
	while true:
		var event := queue.pop_next_due_for_root(time_us, root_event_id)
		if event == null:
			return
		_dispatch_due_event(event)


func _dispatch_due_event(event: BattleRuntimeEvent) -> void:
	match event.kind:
		BattleRuntimeEvent.Kind.TRIGGER:
			_handle_trigger(event)
		BattleRuntimeEvent.Kind.SELECT_TARGETS:
			_handle_select_targets(event)
		BattleRuntimeEvent.Kind.APPLY_OPERATION:
			_handle_apply_operation(event)
		BattleRuntimeEvent.Kind.EXPIRE:
			_handle_expire(event)
		BattleRuntimeEvent.Kind.CONDITION_RECHECK:
			recheck_continuous_conditions(event)
		BattleRuntimeEvent.Kind.ACTION_AFTER:
			_handle_action_after(event)
		BattleRuntimeEvent.Kind.SOURCE_DEFEATED:
			_handle_source_defeated(event)
		BattleRuntimeEvent.Kind.BATTLE_END:
			_handle_battle_end(event)


func get_next_event_time_seconds() -> float:
	var time_us := queue.get_next_time_us()
	return BattleEventQueue.us_to_seconds(time_us) if time_us >= 0 else INF


func notify_action_after(actor: BattleSquadState, parent: BattleRuntimeEvent = null) -> void:
	var event := BattleRuntimeEvent.new()
	event.kind = BattleRuntimeEvent.Kind.ACTION_AFTER
	event.logical_time_us = _current_time_us()
	event.priority = BattleRuntimeEvent.Priority.POST_APPLY
	event.target = actor
	queue.schedule(event, parent)


func notify_source_defeated(source_state: BattleSquadState, parent: BattleRuntimeEvent = null) -> void:
	var event := BattleRuntimeEvent.new()
	event.kind = BattleRuntimeEvent.Kind.SOURCE_DEFEATED
	event.logical_time_us = _current_time_us()
	event.priority = BattleRuntimeEvent.Priority.POST_APPLY
	event.target = source_state
	queue.schedule(event, parent)


func notify_battle_end(parent: BattleRuntimeEvent = null) -> void:
	var event := BattleRuntimeEvent.new()
	event.kind = BattleRuntimeEvent.Kind.BATTLE_END
	event.logical_time_us = _current_time_us()
	event.priority = BattleRuntimeEvent.Priority.EXPIRE
	queue.schedule(event, parent)


func recheck_continuous_conditions(parent: BattleRuntimeEvent = null) -> BattleRuntimeEvent:
	# 比较条件依赖的事实；每次命中仍即时检查，但相同事实不重复排入整场效果。
	var inputs := _capture_continuous_inputs()
	if inputs == _continuous_recheck_inputs:
		return null
	_continuous_recheck_inputs = inputs
	var instances := active_instances.duplicate()
	for instance_value: Variant in instances:
		var instance := instance_value as BattleEffectInstance
		if not instance.active:
			continue
		var source_suppressed := instance.definition.trigger == BattleEffectDefinition.Trigger.CONTINUOUS and not _card_source_active(instance.source)
		if not source_suppressed and not (
			instance.definition.end_conditions.has(BattleEffectDefinition.EndCondition.CONDITION_INVALID)
			or instance.definition.end_conditions.has(BattleEffectDefinition.EndCondition.NEIGHBOR_INVALID)
			or instance.definition.end_conditions.has(BattleEffectDefinition.EndCondition.EQUIPMENT_UNEQUIPPED)
		):
			continue
		var event := BattleRuntimeEvent.new()
		event.logical_time_us = _current_time_us()
		event.definition = instance.definition
		event.effect_instance = instance
		event.source = instance.source
		event.target = instance.target
		if source_suppressed:
			_end_instance(instance, BattleEffectInstance.EndReason.CONDITION_INVALID, event, "随从卡效果失效")
			continue
		if not _all_conditions_pass(instance.definition, instance.source, instance.target, event):
			var invalid_condition := BattleEffectDefinition.EndCondition.CONDITION_INVALID
			if instance.definition.end_conditions.has(BattleEffectDefinition.EndCondition.NEIGHBOR_INVALID):
				invalid_condition = BattleEffectDefinition.EndCondition.NEIGHBOR_INVALID
			elif instance.definition.end_conditions.has(BattleEffectDefinition.EndCondition.EQUIPMENT_UNEQUIPPED):
				invalid_condition = BattleEffectDefinition.EndCondition.EQUIPMENT_UNEQUIPPED
			_mark_end_condition(instance, invalid_condition, event)
	# 持续定义在条件恢复后可以重新安装；叠加规则会阻止重复发放。
	return emit_trigger(BattleEffectDefinition.Trigger.CONTINUOUS, {}, parent)


func _capture_continuous_inputs() -> Array:
	var inputs: Array = []
	var reads_health := false
	var reads_armor := false
	var reads_max_health := false
	var reads_runes := false
	var reads_counters := false
	for binding: BattleEffectBinding in bindings:
		inputs.append([binding.binding_id, binding.enabled])
		var definition := binding.definition
		if definition == null:
			continue
		reads_counters = reads_counters or definition.conditions.has(BattleEffectDefinition.Condition.PER_BATTLE_COUNT_BELOW_LIMIT)
		if definition.trigger != BattleEffectDefinition.Trigger.CONTINUOUS:
			continue
		var value := definition.value
		reads_health = reads_health or (value.kind == BattleEffectValue.Kind.READ_STAT and value.stat == &"current_health")
		reads_armor = reads_armor or (value.kind == BattleEffectValue.Kind.READ_STAT and value.stat == &"current_armor") or value.kind == BattleEffectValue.Kind.FORMULA
		reads_max_health = reads_max_health or value.kind == BattleEffectValue.Kind.HEALTH_FRACTION
		reads_runes = reads_runes or definition.target == BattleEffectDefinition.Target.SOURCE_ACTIVE_RUNE or (value.kind == BattleEffectValue.Kind.COUNT_SCALED and value.query == &"all_active_fire_runes_both_sides")
	for instance: BattleEffectInstance in active_instances:
		if instance.active:
			inputs.append([instance.instance_id, instance.end_satisfied.duplicate()])
	for state: BattleSquadState in controller.get_all_states():
		var squad := state.squad_data
		var source := state.get_effect_source()
		inputs.append([
			state.runtime_id, state.side, state.row_key, state.formation_index,
			state.alive, state.is_banished, state.current_health > 0.0, state.current_armor > 0.0,
			source, source.race_type if source != null else -1, source.rarity if source != null else -1, source.is_available if source != null else false,
			state.has_effective_shadow(), state.has_runtime_keyword(&"silenced"), state.runtime_race_sources.duplicate(),
			squad.get_card_count() if squad != null else 0,
			squad.get_equipped_item() if squad != null else null,
			state.has_unmasked_active_injury(), state.card_effects_suppressed(),
		])
		if reads_health: inputs.append(state.current_health)
		if reads_armor: inputs.append(state.current_armor)
		if reads_max_health: inputs.append(state.get_max_health())
		if reads_runes: inputs.append(state.get_active_runes())
	if reads_counters: inputs.append(_counter_values.duplicate(true))
	return inputs


func get_trace_signatures() -> Array[String]:
	var result: Array[String] = []
	for entry: BattleEffectTraceEntry in traces:
		result.append(entry.stable_signature())
	return result


func resolve_armor_gain_modifiers(target: BattleSquadState) -> Dictionary:
	# 护甲获得属于正式行动公式的一部分，必须在数值写入前同步读取拦截器。
	# 返回乘法与加法两个区段，让控制器固定执行“先乘后加”。
	var multiplier_sources: Array[Dictionary] = []
	var addition_sources: Array[Dictionary] = []
	var result := {
		"multiplier": 1.0,
		"addition": 0.0,
		"multiplier_sources": multiplier_sources,
		"addition_sources": addition_sources,
	}
	if target == null:
		return result
	var event := BattleRuntimeEvent.new()
	event.logical_time_us = _current_time_us()
	event.payload = {"actor": target}
	var used_nonstacking_effects: Dictionary = {}
	for binding: BattleEffectBinding in bindings:
		var definition := binding.definition
		if (
			not binding.enabled
			or definition == null
			or definition.trigger != BattleEffectDefinition.Trigger.ARMOR_GAIN_BEFORE_APPLY
			or definition.operation != BattleEffectDefinition.Operation.MODIFY_EFFECT
			or binding.source == null
			or binding.source.state == null
			or binding.source.state.side != target.side
			or String(definition.modifier.filter.get("operation", "")) != "gain_armor"
		):
			continue
		if (
			definition.stacking.kind == BattleEffectStacking.Kind.SAME_NAME_NONSTACKING
			and used_nonstacking_effects.has(definition.effect_id)
		):
			_trace(event, definition, binding.source, target, &"modify", &"suppressed", "同名护甲拦截器只采用最早合法来源")
			continue
		if not _all_conditions_pass(definition, binding.source, target, event):
			continue
		match definition.modifier.mode:
			BattleEffectModifierSpec.Mode.MULTIPLY_VALUE:
				result["multiplier"] = float(result["multiplier"]) * definition.modifier.amount
				multiplier_sources.append(
					_snapshot_contribution_source(definition, binding.source, definition.modifier.amount, "护甲倍率")
				)
			BattleEffectModifierSpec.Mode.ADD_VALUE:
				result["addition"] = float(result["addition"]) + definition.modifier.amount
				addition_sources.append(
					_snapshot_contribution_source(definition, binding.source, definition.modifier.amount, "固定加成")
				)
			_:
				continue
		used_nonstacking_effects[definition.effect_id] = true
		_trace(event, definition, binding.source, target, &"modify", &"applied", "护甲获得修正=%.2f" % definition.modifier.amount)
	return result


func _handle_trigger(event: BattleRuntimeEvent) -> void:
	var only_binding_id := int(event.payload.get("binding_id", 0))
	var selected_bindings: Array = event.payload.get("binding_ids", [])
	for binding: BattleEffectBinding in bindings:
		if not binding.enabled or binding.definition == null or binding.definition.trigger != event.trigger:
			continue
		if only_binding_id > 0 and binding.binding_id != only_binding_id:
			continue
		if not selected_bindings.is_empty() and not selected_bindings.has(binding.binding_id): continue
		if binding.source != null and binding.source.state != null and binding.source.state.is_banished: continue
		if event.trigger == BattleEffectDefinition.Trigger.RUSH and event.payload.get("opening", false) and binding.source != null and binding.source.state != null and binding.source.state.delayed_rush: continue
		if not _binding_matches_event_actor(binding, event):
			continue
		var effect_tag := StringName("effect:%s" % binding.definition.effect_id)
		if event.has_tag(effect_tag) and not binding.definition.modifier.recursive:
			_trace(event, binding.definition, binding.source, null, &"trigger", &"blocked_recursive", "事件标签已包含同一效果")
			continue
		var select_event := BattleRuntimeEvent.new()
		select_event.kind = BattleRuntimeEvent.Kind.SELECT_TARGETS
		select_event.logical_time_us = event.logical_time_us
		select_event.priority = BattleRuntimeEvent.Priority.SELECT_TARGETS
		select_event.definition = binding.definition
		select_event.source = binding.source
		select_event.payload = event.payload.duplicate(true)
		if event.trigger == BattleEffectDefinition.Trigger.RUSH:
			select_event.payload["rush_binding_id"] = binding.binding_id
		select_event.tags.assign(event.tags)
		select_event.add_tag(effect_tag)
		select_event.add_tag(StringName("group:%s" % binding.definition.effect_group))
		queue.schedule(select_event, event)


func available_rush_groups(side: int) -> Array[Dictionary]:
	var groups := {}
	var original_rng := _random.state
	var probe := BattleRuntimeEvent.new()
	probe.trigger = BattleEffectDefinition.Trigger.RUSH
	probe.payload = {"retrigger_rush": true}
	for binding: BattleEffectBinding in bindings:
		var definition := binding.definition
		var source := binding.source
		if not binding.enabled or definition == null or definition.trigger != BattleEffectDefinition.Trigger.RUSH or source == null or not source.is_alive(): continue
		var actor := source.state
		if actor.side != side or actor.has_effective_shadow() or actor.has_runtime_keyword(&"silenced"): continue
		if source.owner_kind == BattleEffectDefinition.OwnerKind.EQUIPMENT_INSTANCE and not actor.squad_data.has_equipped_item(source.owned_card): continue
		if source.owner_kind == BattleEffectDefinition.OwnerKind.MINION_CARD_INSTANCE and actor.get_effect_source() != source.card_data: continue
		if controller.gilded != null and not controller.gilded.can_replay_rush(actor, StringName(definition.parameters.get("content_effect", ""))): continue
		if _resolve_targets(definition, source, probe).is_empty(): continue
		var group := definition.effect_group if definition.effect_group != &"" else definition.effect_id
		var key := "%s:%s" % [source.stable_key(), group]
		if not groups.has(key): groups[key] = {"actor": actor, "binding_ids": []}
		groups[key].binding_ids.append(binding.binding_id)
	_random.state = original_rng
	var result: Array[Dictionary] = []
	result.assign(groups.values())
	return result


func _handle_select_targets(event: BattleRuntimeEvent) -> void:
	var definition := event.definition
	if definition == null or event.source == null or not _card_source_active(event.source):
		return
	# 累计阈值事件会在每次生命损失时发出；未达到阈值只是“尚未触发”，
	# 不能提前消耗每场次数。计时法术等一次性机会仍沿用先扣额度的规则。
	if (
		definition.trigger == BattleEffectDefinition.Trigger.SOURCE_HEALTH_LOST_ACCUMULATED
		and definition.conditions.has(
			BattleEffectDefinition.Condition.ACCUMULATED_HEALTH_LOSS_AT_LEAST_VALUE
		)
	):
		var accumulated_loss := float(event.payload.get("accumulated_health_loss", 0.0))
		var threshold := float(definition.parameters.get("health_loss_threshold", 0.0))
		if accumulated_loss < threshold:
			_trace(event, definition, event.source, null, &"select", &"threshold_not_met", "累计条件尚未达到，不消耗本场次数")
			return
	var retrigger_rush := definition.trigger == BattleEffectDefinition.Trigger.RUSH and bool(event.payload.get("retrigger_rush", false))
	if not retrigger_rush and not _reserve_trigger_limit(definition, event.source, event.root_event_id):
		_trace(event, definition, event.source, null, &"select", &"limit_reached", "共享次数额度已用尽")
		return
	var candidates := _resolve_targets(definition, event.source, event)
	if candidates.is_empty():
		_trace(event, definition, event.source, null, &"select", &"no_legal_target", "没有合法目标，本次机会已消耗")
		return
	for target: BattleSquadState in candidates:
		var apply_event := BattleRuntimeEvent.new()
		apply_event.kind = BattleRuntimeEvent.Kind.APPLY_OPERATION
		apply_event.logical_time_us = event.logical_time_us
		apply_event.priority = BattleRuntimeEvent.Priority.EXECUTE
		apply_event.definition = definition
		apply_event.source = event.source
		apply_event.target = target
		apply_event.payload = event.payload.duplicate(true)
		apply_event.tags.assign(event.tags)
		queue.schedule(apply_event, event)
		_trace(event, definition, event.source, target, &"select", &"selected", "稳定目标序=%d" % target.runtime_id)


func _handle_apply_operation(event: BattleRuntimeEvent) -> void:
	var definition := event.definition
	var target := event.target
	if definition == null or event.source == null:
		return
	if not _is_target_still_legal(definition, event.source, target, event):
		_trace(event, definition, event.source, target, &"apply", &"invalidated", "执行前合法性重验失败")
		return
	var chain_key := "%d:%s:%s:%d" % [
		event.root_event_id,
		definition.effect_id,
		event.source.stable_key(),
		target.runtime_id,
	]
	if event.payload.get("seraphina_repeat", false): chain_key += ":seraphina"
	var chain_count := int(_chain_execution_counts.get(chain_key, 0))
	var neighbor_modifiers := _get_neighbor_extra_execution_bindings(definition, event.source)
	var allowed_count := (
		1
		+ maxi(int(event.payload.get("extra_execution_count", 0)), 0)
		+ neighbor_modifiers.size()
	)
	if chain_count >= allowed_count:
		_trace(event, definition, event.source, target, &"apply", &"duplicate_blocked", "同一因果链运行实例次数已达上限")
		return
	var execution_count := allowed_count - chain_count
	_chain_execution_counts[chain_key] = chain_count + execution_count
	for modifier_binding: BattleEffectBinding in neighbor_modifiers:
		_trace(
			event,
			modifier_binding.definition,
			modifier_binding.source,
			target,
			&"modify",
			&"extra_execution",
			"使%s额外执行一次" % definition.effect_id
		)
	# 聚合老狼的额外执行：持续加值使用同一来源，立即开采则使用汇总次数。
	var single_value := _resolve_value(definition, event.source, target, event)
	var value := single_value * float(execution_count)
	var contribution_sources: Array[Dictionary] = [
		_snapshot_contribution_source(definition, event.source, single_value, "本身执行")
	]
	for modifier_binding: BattleEffectBinding in neighbor_modifiers:
		if contribution_sources.size() >= execution_count:
			break
		contribution_sources.append(
			_snapshot_contribution_source(
				modifier_binding.definition,
				modifier_binding.source,
				single_value,
				"额外执行"
			)
		)
	_apply_definition(definition, event.source, target, value, event, contribution_sources)


func _apply_definition(
	definition: BattleEffectDefinition,
	source: BattleEffectOwnerRef,
	target: BattleSquadState,
	value: float,
	event: BattleRuntimeEvent,
	contribution_sources: Array[Dictionary] = []
) -> void:
	var existing := _find_active_source_instance(definition, source, target)
	if definition.stacking.kind == BattleEffectStacking.Kind.REFRESH and existing != null:
		existing.applied_value = value
		_schedule_expiry(existing, event)
		_trace(event, definition, source, target, &"stack", &"refreshed", "刷新持续时间，不增加层数")
		return
	if definition.stacking.kind == BattleEffectStacking.Kind.CAPPED_ADDITIVE and existing != null:
		var previous_value := existing.applied_value
		var previous_maximum := target.get_max_health() if _changes_maximum_health(existing) else 0
		existing.applied_value = minf(existing.applied_value + value, definition.stacking.cap)
		target.modifiers.update_source_instance_value(existing.instance_id, existing.applied_value)
		target.refresh_cooldown_after_modifier_change()
		_refresh_maximum_health_modifier(existing, previous_value, previous_maximum)
		_schedule_expiry(existing, event)
		_trace(event, definition, source, target, &"stack", &"capped", "本效果贡献=%.2f" % existing.applied_value)
		return
	if definition.trigger == BattleEffectDefinition.Trigger.CONTINUOUS and existing != null:
		if not is_equal_approx(existing.applied_value, value):
			var previous_value := existing.applied_value
			var previous_maximum := target.get_max_health() if _changes_maximum_health(existing) else 0
			existing.applied_value = value
			target.modifiers.update_source_instance_value(existing.instance_id, value)
			target.refresh_cooldown_after_modifier_change()
			_refresh_maximum_health_modifier(existing, previous_value, previous_maximum)
			_trace(event, definition, source, target, &"stack", &"recalculated", "持续效果实时重算为%.2f" % value)
		else:
			_trace(event, definition, source, target, &"stack", &"already_active", "持续检查不重复发放")
		existing.contribution_sources.assign(contribution_sources.duplicate(true))
		if definition.operation == BattleEffectDefinition.Operation.ADD_ATTRIBUTE:
			target.modifiers.set_source_instance_contribution_sources(
				existing.instance_id,
				contribution_sources
			)
		return

	var instance := BattleEffectInstance.new()
	instance.instance_id = _next_instance_id
	_next_instance_id += 1
	instance.definition = definition
	instance.source = source
	instance.result_owner = BattleEffectOwnerRef.for_state(target, definition.result_owner)
	instance.target = target
	instance.started_at_us = event.logical_time_us
	instance.applied_value = minf(value, definition.stacking.cap) if definition.stacking.kind == BattleEffectStacking.Kind.CAPPED_ADDITIVE else value
	instance.execution_count = 1
	instance.contribution_sources.assign(contribution_sources.duplicate(true))
	active_instances.append(instance)

	var rush_listeners: Array[BattleEffectOwnerRef] = []
	var rush_neighbors: Array[BattleSquadState] = []
	if definition.trigger == BattleEffectDefinition.Trigger.RUSH and controller._has_seraphina and controller.task_cards != null and source.state != null:
		# 先固定突击开始时在场的塞拉菲娜，待效果执行成功再计进度。
		rush_listeners = controller.task_cards.rush_listeners(source.state)
		if not rush_listeners.is_empty(): rush_neighbors = controller._get_adjacent_allies(source.state)
	var supported := _apply_operation(instance, event)
	if not supported:
		_end_instance(instance, BattleEffectInstance.EndReason.INSTANT_RESOLVED, event, "操作尚未接入D2-3执行器")
		return
	_present_applied_keyword(event, instance.applied_value)
	if not rush_listeners.is_empty():
		controller.task_cards.on_rush_applied(event, rush_listeners, rush_neighbors)
	if definition.stacking.kind == BattleEffectStacking.Kind.SAME_NAME_NONSTACKING:
		_recompute_same_name_group(instance.stack_key(), event)
	_schedule_expiry(instance, event)
	_trace(event, definition, source, target, &"apply", &"applied", "实例=%d 数值=%.2f" % [instance.instance_id, instance.applied_value])
	if definition.duration.kind == BattleEffectDuration.Kind.INSTANT:
		_mark_end_condition(instance, BattleEffectDefinition.EndCondition.OPERATION_RESOLVED, event)


func _present_applied_keyword(event: BattleRuntimeEvent, value: float) -> void:
	var definition := event.definition
	var key: StringName
	match definition.trigger:
		BattleEffectDefinition.Trigger.RUSH:
			# 驮夫的乡邻开采也在开场队列中，只有金币效果属于突击。
			if definition.tags.has(&"乡邻"): return
			key = &"rush"
		BattleEffectDefinition.Trigger.ECHO: key = &"echo"
		BattleEffectDefinition.Trigger.LAST_WISH: key = &"last_wish"
		_: return
	if is_zero_approx(value) and definition.operation in [BattleEffectDefinition.Operation.ADD_ATTRIBUTE, BattleEffectDefinition.Operation.ADD_REINFORCEMENT]: return
	# 内容包在自身内部选目标。不能用空目标改写执行器返回值，否则会影响任务进度和额外执行。
	var target := event.payload.get("keyword_target", event.target) as BattleSquadState
	if target == null or event.source.state == null: return
	var group := definition.effect_group if definition.effect_group != &"" else definition.effect_id
	var id := "%d:%s:%s:%s:%d" % [event.root_event_id, event.source.stable_key(), key, group, int(event.payload.get("seraphina_repeat", false))]
	if _presented_groups.has(id): return
	_presented_groups[id] = true
	controller.present_keyword(key, event.source.state, target, event.source.owned_card_instance_id)


func _apply_operation(instance: BattleEffectInstance, event: BattleRuntimeEvent) -> bool:
	var definition := instance.definition
	var target := instance.target
	match definition.operation:
		BattleEffectDefinition.Operation.MINE:
			controller.execute_effect_mining(target, maxi(roundi(instance.applied_value), 0))
		BattleEffectDefinition.Operation.TASK_CARDS:
			return controller.task_cards.execute_trigger(instance.source.state, StringName(definition.parameters.get("content_effect", "")), definition.trigger, event.payload)
		BattleEffectDefinition.Operation.IRONWALL:
			return controller.ironwall.execute_trigger(instance.source.state, StringName(definition.parameters.get("content_effect", "")), definition.trigger, definition.source_owner == BattleEffectDefinition.OwnerKind.EQUIPMENT_INSTANCE, event.payload)
		BattleEffectDefinition.Operation.SILVERMOON:
			return controller.silvermoon.execute_trigger(instance.source.state, StringName(definition.parameters.get("content_effect", "")), definition.trigger, definition.source_owner == BattleEffectDefinition.OwnerKind.EQUIPMENT_INSTANCE, event.payload)
		BattleEffectDefinition.Operation.TWISTED_VEIN:
			return controller.twisted_vein.execute_trigger(instance.source.state, StringName(definition.parameters.get("content_effect", "")), definition.trigger, definition.source_owner == BattleEffectDefinition.OwnerKind.EQUIPMENT_INSTANCE, event.payload)
		BattleEffectDefinition.Operation.ADD_ZEAL:
			_add_modifier(instance, BattleModifier.Stat.ZEAL, BattleModifier.Mode.ADD, instance.applied_value)
		BattleEffectDefinition.Operation.ADD_ATTRIBUTE:
			var stat_name := String(definition.parameters.get("stat", "base_value"))
			var stat := BattleModifier.Stat.ACTION_VALUE
			if stat_name == "max_health": stat = BattleModifier.Stat.MAX_HEALTH
			elif stat_name == "base_armor": stat = BattleModifier.Stat.BASE_ARMOR
			elif stat_name == "healing_received": stat = BattleModifier.Stat.HEALING_RECEIVED
			var previous_maximum := target.get_max_health() if stat == BattleModifier.Stat.MAX_HEALTH else 0
			_add_modifier(instance, stat, BattleModifier.Mode.ADD, instance.applied_value)
			_refresh_maximum_health_modifier(instance, 0.0, previous_maximum)
			if stat == BattleModifier.Stat.BASE_ARMOR:
				target.apply_armor_exact(instance.applied_value, instance.source.state)
		BattleEffectDefinition.Operation.ADD_ACTION_MULTIPLIER:
			_add_modifier(instance, BattleModifier.Stat.ACTION_MULTIPLIER, BattleModifier.Mode.ADD, instance.applied_value)
		BattleEffectDefinition.Operation.ADD_TARGET_PRIORITY:
			_add_modifier(instance, BattleModifier.Stat.TARGET_PRIORITY, BattleModifier.Mode.ADD, instance.applied_value)
		BattleEffectDefinition.Operation.GRANT_KEYWORD:
			if not target.grant_runtime_keyword(definition.value.enum_value, instance.instance_id):
				return false
		BattleEffectDefinition.Operation.ADD_REINFORCEMENT:
			_add_modifier(instance, BattleModifier.Stat.REINFORCEMENT, BattleModifier.Mode.ADD, instance.applied_value)
		BattleEffectDefinition.Operation.SET_MINIMUM_HEALTH:
			_add_modifier(instance, BattleModifier.Stat.MINIMUM_HEALTH, BattleModifier.Mode.SET_MINIMUM, instance.applied_value)
		BattleEffectDefinition.Operation.GAIN_ARMOR:
			var armor_multiplier := target.modifiers.get_multiplier(BattleModifier.Stat.ARMOR_GAIN)
			var armor_addition := target.modifiers.get_additive(BattleModifier.Stat.ARMOR_GAIN)
			# 直接护甲追加（如盾墙的+1）保留最后相加；普通获得复用护甲拦截器。
			if bool(definition.parameters.get("apply_armor_gain_modifiers", false)):
				var adjustments := resolve_armor_gain_modifiers(target)
				armor_multiplier *= float(adjustments.multiplier)
				armor_addition += float(adjustments.addition)
			var armor_amount := instance.applied_value * armor_multiplier + armor_addition
			var effective_armor := target.apply_armor_exact(maxf(armor_amount, 0.0), instance.source.state)
			_emit_direct_effect_resolved(instance, "armor", armor_amount, effective_armor)
			emit_trigger(
				BattleEffectDefinition.Trigger.SOURCE_ARMOR_GAINED,
				{"actor": target, "amount": armor_amount, "generated_effect_id": definition.effect_id},
				event
			)
		BattleEffectDefinition.Operation.DEAL_NON_ACTION_DAMAGE:
			var damage_split: Dictionary = target.apply_damage_exact(maxf(instance.applied_value, 0.0), instance.source.state)
			_emit_direct_effect_resolved(
				instance,
				"damage",
				instance.applied_value,
				float(damage_split.get("total", 0.0))
			)
		BattleEffectDefinition.Operation.GAIN_GOLD, BattleEffectDefinition.Operation.GRANT_RANDOM_CARD:
			if controller == null or not controller.has_method("record_pending_run_reward"):
				return false
			var reward_kind := (
				BattleRunRewardLedger.KIND_GOLD
				if definition.operation == BattleEffectDefinition.Operation.GAIN_GOLD
				else BattleRunRewardLedger.KIND_RANDOM_CARD_REQUEST
			)
			if not controller.record_pending_run_reward(
				instance.result_owner,
				reward_kind,
				maxi(roundi(instance.applied_value), 0),
				definition.effect_id,
				instance.source.runtime_id,
				event.logical_time_us,
				definition.parameters
			):
				return false
		BattleEffectDefinition.Operation.CONSUME_EQUIPMENT:
			if (
				controller == null
				or not controller.has_method("record_pending_equipment_consumption")
				or not controller.record_pending_equipment_consumption(
					instance.result_owner,
					definition.effect_id,
					instance.source.runtime_id,
					event.logical_time_us
				)
			):
				return false
		BattleEffectDefinition.Operation.IMMEDIATE_ACTION:
			var forced_action := _action_type_from_name(StringName(definition.parameters.get("forced_action", "")))
			if forced_action < 0 or controller == null or not controller.has_method("execute_immediate_action"):
				return false
			var launched: bool = controller.execute_immediate_action(
				target,
				forced_action as CardData.ActionType,
				float(definition.parameters.get("reinforcement", 0.0)),
				{
					"effect_id": definition.effect_id,
					"effect_instance_id": instance.instance_id,
					"source_card_name": instance.source.card_data.display_name if instance.source != null and instance.source.card_data != null else "未知来源",
					"source_runtime_id": instance.source.runtime_id if instance.source != null else 0,
					"source_owner_kind": int(instance.source.owner_kind) if instance.source != null else -1,
					"source_owned_card_instance_id": String(instance.source.owned_card_instance_id) if instance.source != null else "",
					"source_card_id": String(instance.source.card_data.id) if instance.source != null and instance.source.card_data != null else "",
					"source_name": _trigger_display_name(definition.trigger),
					"trigger_name": _trigger_display_name(definition.trigger),
					"tags": definition.tags.duplicate(),
					"reading": definition.reading,
					"source_status": "resolved" if instance.source != null and instance.source.card_data != null else "unknown",
					"timing": "immediate_action_operation",
				}
			)
			if not launched: event.payload["keyword_target"] = null
		BattleEffectDefinition.Operation.SET_ACTION_TYPE:
			var action_name := definition.value.enum_value
			if action_name == &"":
				action_name = StringName(definition.parameters.get("action_type", ""))
			var action_type := _action_type_from_name(action_name)
			if action_type < 0:
				return false
			target.set_runtime_action_type(action_type as CardData.ActionType)
			# 变更基础数值时只乘永久/符文层，不把装备、纹章和伤势一并减半。
			target.runtime_base_action_multiplier = float(
				definition.parameters.get("base_value_multiplier", 1.0)
			)
		BattleEffectDefinition.Operation.FORBID_STACKING:
			# 编队限制在 SquadData 中先行执行；这里登记持续实例，使战斗效果
			# 审计不会把已经生效的固有规则误报成“未支持操作”。
			if (
				target.squad_data == null
				or target.squad_data.get_card_count() != 1
				or not target.squad_data.contains_stacking_forbidden_card()
			):
				return false
		BattleEffectDefinition.Operation.MASK_INJURY:
			var eligible_injuries := target.get_unmasked_active_injuries()
			if eligible_injuries.is_empty():
				return false
			var maximum_targets := maxi(int(definition.parameters.get("maximum_targets", 1)), 1)
			var masked_injuries: Array[StringName] = []
			for _target_index: int in mini(maximum_targets, eligible_injuries.size()):
				var highest_level := -1
				var tied: Array[StringName] = []
				for injury_id: StringName in eligible_injuries:
					var level := int(target.battle_injury_levels.get(injury_id, 0))
					if level > highest_level:
						highest_level = level
						tied.assign([injury_id])
					elif level == highest_level:
						tied.append(injury_id)
				var selected_injury := tied[_random.randi_range(0, tied.size() - 1)]
				eligible_injuries.erase(selected_injury)
				if target.mask_injury(selected_injury, instance.instance_id):
					masked_injuries.append(selected_injury)
					_trace(event, definition, instance.source, target, &"mask_injury", &"applied", "伤势=%s 等级=%d" % [selected_injury, highest_level])
			if masked_injuries.is_empty():
				return false
			instance.payload["masked_injury_ids"] = masked_injuries
		BattleEffectDefinition.Operation.MASK_RUNE:
			var masked_slots: Array[Dictionary] = []
			var mask_count := maxi(roundi(instance.applied_value), 0)
			for _mask_index: int in mask_count:
				var active_slots: Array[Dictionary] = []
				for active_slot: Dictionary in target.get_active_rune_slots():
					if not bool(active_slot.get("hidden", false)):
						active_slots.append(active_slot)
				if active_slots.is_empty():
					break
				var selected_index := _random.randi_range(0, active_slots.size() - 1)
				var selected := active_slots[selected_index]
				var card := selected.get("card") as CardData
				var rune_index := int(selected.get("rune_index", -1))
				if target.mask_rune_slot(card, rune_index):
					masked_slots.append({"card": card, "rune_index": rune_index})
					_trace(event, definition, instance.source, target, &"mask_rune", &"applied", "卡=%s 槽=%d" % [card.id, rune_index])
			if masked_slots.is_empty():
				return false
			instance.payload["masked_rune_slots"] = masked_slots
		BattleEffectDefinition.Operation.REVIVE:
			if controller == null or not controller.has_method("revive_state_at_original_position"):
				return false
			if not controller.revive_state_at_original_position(target, instance.applied_value):
				event.payload["keyword_target"] = null
				_trace(event, definition, instance.source, target, &"revive", &"original_position_unavailable", "原位置已有存活单位，本次遗愿结束")
				return true
			_trace(event, definition, instance.source, target, &"revive", &"applied", "恢复生命=%.2f 基础护甲=%d" % [target.current_health, target.displayed_armor])
		BattleEffectDefinition.Operation.PERMANENTLY_ADD_BASE_VALUE, BattleEffectDefinition.Operation.PERMANENTLY_ADD_ARMOR:
			if controller == null or not controller.has_method("record_pending_permanent_growth"):
				return false
			var growth_stat := (
				BattlePermanentGrowthLedger.STAT_BASE_VALUE
				if definition.operation == BattleEffectDefinition.Operation.PERMANENTLY_ADD_BASE_VALUE
				else BattlePermanentGrowthLedger.STAT_BASE_ARMOR
			)
			if not controller.record_pending_permanent_growth(
				instance.result_owner,
				growth_stat,
				instance.applied_value,
				definition.effect_id,
				instance.source.runtime_id,
				event.logical_time_us
			):
				return false
			# 战后才写回 OwnedCard；本场先保存在独立的基础成长层，
			# 不再伪装成会被倍乘/减半排除的临时 ACTION_VALUE 修正。
			if growth_stat == BattlePermanentGrowthLedger.STAT_BASE_VALUE:
				target.runtime_permanent_action_growth += instance.applied_value
			else:
				target.runtime_permanent_armor_growth += instance.applied_value
			if (
				growth_stat == BattlePermanentGrowthLedger.STAT_BASE_ARMOR
				and bool(definition.parameters.get("increase_current_armor", false))
			):
				target.apply_armor_exact(instance.applied_value, instance.source.state)
		BattleEffectDefinition.Operation.MODIFY_EFFECT:
			var stat := BattleModifier.Stat.ARMOR_GAIN if String(definition.modifier.filter.get("operation", "")) == "gain_armor" else BattleModifier.Stat.INCOMING_DAMAGE
			var mode := BattleModifier.Mode.MULTIPLY if definition.modifier.mode == BattleEffectModifierSpec.Mode.MULTIPLY_VALUE else BattleModifier.Mode.ADD
			_add_modifier(instance, stat, mode, definition.modifier.amount)
		_:
			_trace(event, definition, instance.source, target, &"apply", &"unsupported_operation", "枚举已识别，真实卡操作留待后续阶段")
			return false
	return true


func _add_modifier(
	instance: BattleEffectInstance,
	stat: BattleModifier.Stat,
	mode: BattleModifier.Mode,
	value: float
) -> void:
	var modifier := BattleModifier.new()
	modifier.source_instance_id = instance.instance_id
	modifier.effect_id = instance.definition.effect_id
	modifier.source_runtime_id = instance.source.runtime_id
	modifier.stat = stat
	modifier.mode = mode
	modifier.value = value
	modifier.contribution_sources.assign(instance.contribution_sources.duplicate(true))
	instance.target.modifiers.add_modifier(modifier)
	instance.target.refresh_cooldown_after_modifier_change()


func _snapshot_contribution_source(
	definition: BattleEffectDefinition,
	owner: BattleEffectOwnerRef,
	amount: float,
	role: String
) -> Dictionary:
	var card := owner.card_data if owner != null else null
	var owned := owner.owned_card if owner != null else null
	var trigger_name := "未知触发"
	if definition != null:
		match definition.trigger:
			BattleEffectDefinition.Trigger.RUSH:
				trigger_name = "突击"
			BattleEffectDefinition.Trigger.ECHO:
				trigger_name = "回响"
			BattleEffectDefinition.Trigger.CONTINUOUS:
				trigger_name = "持续"
			BattleEffectDefinition.Trigger.LAST_WISH:
				trigger_name = "遗愿"
	return {
		"role": role,
		"amount": amount,
		"source_name": card.display_name if card != null else "未知来源",
		"effect_id": String(definition.effect_id) if definition != null else "",
		"trigger_name": trigger_name,
		"tags": definition.tags.duplicate() if definition != null else [],
		"reading": definition.reading if definition != null else "",
		"source_card_id": String(card.id) if card != null else "",
		"source_card_name": card.display_name if card != null else "未知来源",
		"source_owned_card_instance_id": String(owned.instance_id) if owned != null else "",
		"source_owner_kind": int(owner.owner_kind) if owner != null else -1,
		"source_status": "resolved" if card != null else "unknown",
		"unknown_reason": "" if card != null else "效果来源没有卡牌引用",
	}


func _emit_direct_effect_resolved(
	instance: BattleEffectInstance,
	kind: String,
	calculated_amount: float,
	effective_amount: float
) -> void:
	if instance == null or instance.definition == null:
		return
	var owner := instance.source
	var target_card := instance.target.get_effect_source() if instance.target != null else null
	direct_effect_resolved.emit({
		"logical_time_seconds": controller.elapsed_seconds if controller != null else 0.0,
		"kind": kind,
		"effect_id": String(instance.definition.effect_id),
		"trigger_name": _trigger_display_name(instance.definition.trigger),
		"effect_reading": instance.definition.reading,
		"tags": instance.definition.tags.duplicate(),
		"source_card_id": String(owner.card_data.id) if owner != null and owner.card_data != null else "",
		"source_card_name": owner.card_data.display_name if owner != null and owner.card_data != null else "未知来源",
		"source_owned_card_instance_id": String(owner.owned_card_instance_id) if owner != null else "",
		"source_status": "resolved" if owner != null and owner.card_data != null else "unknown",
		"target_card_id": String(target_card.id) if target_card != null else "",
		"target_card_name": target_card.display_name if target_card != null else "未知目标",
		"calculated_amount": calculated_amount,
		"effective_amount": effective_amount,
	})


func _schedule_expiry(instance: BattleEffectInstance, parent: BattleRuntimeEvent) -> void:
	if instance.definition.duration.kind != BattleEffectDuration.Kind.SECONDS:
		return
	instance.expires_at_us = parent.logical_time_us + BattleEventQueue.seconds_to_us(instance.definition.duration.seconds)
	var expire_event := BattleRuntimeEvent.new()
	expire_event.kind = BattleRuntimeEvent.Kind.EXPIRE
	expire_event.logical_time_us = instance.expires_at_us
	expire_event.priority = BattleRuntimeEvent.Priority.EXPIRE
	expire_event.effect_instance = instance
	expire_event.definition = instance.definition
	expire_event.source = instance.source
	expire_event.target = instance.target
	queue.schedule(expire_event, parent)


func _handle_expire(event: BattleRuntimeEvent) -> void:
	var instance := event.effect_instance
	if instance == null or not instance.active or event.logical_time_us != instance.expires_at_us:
		return
	_mark_end_condition(instance, BattleEffectDefinition.EndCondition.DURATION_EXPIRED, event)


func _handle_action_after(event: BattleRuntimeEvent) -> void:
	var instances := active_instances.duplicate()
	for value: Variant in instances:
		var instance := value as BattleEffectInstance
		if instance.active and instance.target == event.target and (
			instance.definition.duration.kind == BattleEffectDuration.Kind.UNTIL_ACTION
			or instance.definition.end_conditions.has(BattleEffectDefinition.EndCondition.SPECIFIED_ACTION_AFTER)
		):
			_mark_end_condition(instance, BattleEffectDefinition.EndCondition.SPECIFIED_ACTION_AFTER, event)
	emit_trigger(BattleEffectDefinition.Trigger.OTHER_ALLY_ACTION_AFTER, {"actor": event.target}, event)


func _handle_source_defeated(event: BattleRuntimeEvent) -> void:
	var instances := active_instances.duplicate()
	for value: Variant in instances:
		var instance := value as BattleEffectInstance
		if instance.active and instance.source.state == event.target and instance.definition.end_conditions.has(BattleEffectDefinition.EndCondition.SOURCE_DEATH):
			_mark_end_condition(instance, BattleEffectDefinition.EndCondition.SOURCE_DEATH, event)


func _handle_battle_end(event: BattleRuntimeEvent) -> void:
	var instances := active_instances.duplicate()
	for value: Variant in instances:
		var instance := value as BattleEffectInstance
		if (
			instance.active
			and instance.definition.duration.kind
			!= BattleEffectDuration.Kind.CURRENT_RUN_PERMANENT
		):
			_end_instance(instance, BattleEffectInstance.EndReason.BATTLE_ENDED, event, "战斗结束统一清理")


func _mark_end_condition(instance: BattleEffectInstance, condition: int, event: BattleRuntimeEvent) -> void:
	if not instance.active:
		return
	instance.end_satisfied[condition] = true
	var should_end := instance.definition.end_relation == BattleEffectDefinition.EndRelation.ANY
	if instance.definition.end_relation == BattleEffectDefinition.EndRelation.ALL:
		should_end = true
		for required: int in instance.definition.end_conditions:
			if not instance.end_satisfied.has(required):
				should_end = false
				break
	if not should_end:
		return
	var reason := BattleEffectInstance.EndReason.INSTANT_RESOLVED
	match condition:
		BattleEffectDefinition.EndCondition.DURATION_EXPIRED:
			reason = BattleEffectInstance.EndReason.DURATION_EXPIRED
		BattleEffectDefinition.EndCondition.SPECIFIED_ACTION_AFTER:
			reason = BattleEffectInstance.EndReason.ACTION_CONSUMED
		BattleEffectDefinition.EndCondition.SOURCE_DEATH:
			reason = BattleEffectInstance.EndReason.SOURCE_DEFEATED
		BattleEffectDefinition.EndCondition.CONDITION_INVALID, BattleEffectDefinition.EndCondition.SOURCE_EFFECT_INVALID, BattleEffectDefinition.EndCondition.NEIGHBOR_INVALID:
			reason = BattleEffectInstance.EndReason.CONDITION_INVALID
		BattleEffectDefinition.EndCondition.BATTLE_END:
			reason = BattleEffectInstance.EndReason.BATTLE_ENDED
	_end_instance(instance, reason, event, "结束条件=%d" % condition)


func _end_instance(
	instance: BattleEffectInstance,
	reason: BattleEffectInstance.EndReason,
	event: BattleRuntimeEvent,
	detail: String
) -> void:
	if not instance.active:
		return
	instance.active = false
	instance.end_reason = reason
	queue.cancel_instance(instance.instance_id)
	var removed_crystallized_health := 0.0
	for modifier: BattleModifier in instance.target.modifiers.modifiers:
		if modifier.source_instance_id == instance.instance_id and modifier.active and modifier.stat == BattleModifier.Stat.MAX_HEALTH and modifier.mode == BattleModifier.Mode.ADD:
			removed_crystallized_health += maxf(modifier.value, 0.0)
	instance.target.modifiers.remove_source_instance(instance.instance_id)
	instance.target.refresh_cooldown_after_modifier_change()
	if removed_crystallized_health > 0.0 and instance.target.converts_life_bonus():
		instance.target.adjust_converted_armor(-removed_crystallized_health)
	if instance.definition.operation == BattleEffectDefinition.Operation.SET_ACTION_TYPE:
		instance.target.clear_runtime_action_type()
		instance.target.runtime_base_action_multiplier = 1.0
	if instance.definition.operation == BattleEffectDefinition.Operation.GRANT_KEYWORD:
		instance.target.revoke_runtime_keyword(
			instance.definition.value.enum_value,
			instance.instance_id
		)
	if instance.definition.operation == BattleEffectDefinition.Operation.MASK_RUNE:
		for slot_value: Variant in instance.payload.get("masked_rune_slots", []):
			var slot := slot_value as Dictionary
			instance.target.unmask_rune_slot(
				slot.get("card") as CardData,
				int(slot.get("rune_index", -1))
			)
	if instance.definition.operation == BattleEffectDefinition.Operation.MASK_INJURY:
		for injury_id: StringName in instance.payload.get("masked_injury_ids", []):
			instance.target.unmask_injury(injury_id, instance.instance_id)
	_trace(event, instance.definition, instance.source, instance.target, &"end", StringName(BattleEffectInstance.EndReason.keys()[reason].to_lower()), detail)
	if instance.definition.stacking.kind == BattleEffectStacking.Kind.SAME_NAME_NONSTACKING:
		_recompute_same_name_group(instance.stack_key(), event)


func _recompute_same_name_group(stack_key: String, event: BattleRuntimeEvent) -> void:
	var group: Array[BattleEffectInstance] = []
	for instance: BattleEffectInstance in active_instances:
		if instance.active and instance.stack_key() == stack_key:
			group.append(instance)
	group.sort_custom(func(left: BattleEffectInstance, right: BattleEffectInstance) -> bool: return left.instance_id < right.instance_id)
	for index: int in group.size():
		var instance := group[index]
		var next_suppressed := index > 0
		if instance.suppressed != next_suppressed:
			instance.suppressed = next_suppressed
			instance.target.modifiers.set_source_instance_active(instance.instance_id, not next_suppressed)
			instance.target.refresh_cooldown_after_modifier_change()
			_trace(event, instance.definition, instance.source, instance.target, &"stack", &"suppressed" if next_suppressed else &"activated", "同名不叠加按最早合法来源")


func _resolve_targets(
	definition: BattleEffectDefinition,
	source: BattleEffectOwnerRef,
	event: BattleRuntimeEvent
) -> Array[BattleSquadState]:
	var result: Array[BattleSquadState] = []
	var source_state := source.state
	match definition.target:
		BattleEffectDefinition.Target.SOURCE_COMBAT_UNIT, BattleEffectDefinition.Target.SOURCE_CARD_INSTANCE, BattleEffectDefinition.Target.SOURCE_EQUIPMENT, BattleEffectDefinition.Target.EQUIPPED_UNIT, BattleEffectDefinition.Target.EQUIPPED_UNIT_INJURIES:
			if source_state != null: result.append(source_state)
		BattleEffectDefinition.Target.SOURCE_DEAD_CARD:
			if source_state != null and not source_state.alive:
				result.append(source_state)
		BattleEffectDefinition.Target.SOURCE_ACTIVE_RUNE:
			if source_state != null and source_state.has_active_rune_slots():
				result.append(source_state)
		BattleEffectDefinition.Target.FRONT_ROW_FRIENDLY_UNITS:
			if source_state != null:
				for state: BattleSquadState in controller.get_living_states(source_state.side):
					if not controller.is_back_row(state.row_key) and not state.has_effective_shadow(): result.append(state)
		BattleEffectDefinition.Target.ALL_FRIENDLY_COMBAT_UNITS:
			if source_state != null: result.assign(controller.get_living_states(source_state.side))
		BattleEffectDefinition.Target.ADJACENT_FRIENDLY_UNITS, BattleEffectDefinition.Target.SAME_ROW_FRIENDLY_UNITS, BattleEffectDefinition.Target.SELF_AND_ADJACENT_HUMAN_UNITS:
			for state: BattleSquadState in controller.get_living_states(source_state.side):
				if state.row_key != source_state.row_key:
					continue
				if definition.target == BattleEffectDefinition.Target.SAME_ROW_FRIENDLY_UNITS:
					result.append(state)
				elif (
					state == source_state
					and definition.target != BattleEffectDefinition.Target.ADJACENT_FRIENDLY_UNITS
				) or abs(state.formation_index - source_state.formation_index) == 1:
					if definition.target == BattleEffectDefinition.Target.SELF_AND_ADJACENT_HUMAN_UNITS:
						if not _is_human(state):
							continue
						if (
							state != source_state
							and bool(definition.parameters.get("adjacent_target_requires_squad", false))
							and state.squad_data.get_card_count() <= 1
						):
							continue
					result.append(state)
		BattleEffectDefinition.Target.DAMAGE_SOURCE:
			var damage_source := event.payload.get("damage_source") as BattleSquadState
			if damage_source != null: result.append(damage_source)
		BattleEffectDefinition.Target.HEALED_TARGET_ACTIVE_INJURY:
			var healed_target := event.payload.get("healed_target") as BattleSquadState
			if healed_target != null and healed_target.has_unmasked_active_injury():
				result.append(healed_target)
		BattleEffectDefinition.Target.OWNING_PLAYER:
			# 玩家不是战斗单位；D2-4 以效果来源状态作为阵营锚点，
			# 真正的收藏/金币身份由战后系统消费待结算记录时提供。
			if source_state != null: result.append(source_state)
		BattleEffectDefinition.Target.GRANTED_EFFECT_HOLDER:
			var holder := event.payload.get("holder") as BattleSquadState
			if holder != null: result.append(holder)
	result.sort_custom(_is_state_before)
	var legal: Array[BattleSquadState] = []
	for candidate: BattleSquadState in result:
		if _all_conditions_pass(definition, source, candidate, event):
			legal.append(candidate)
	result = legal
	var selection := String(definition.parameters.get("selection", ""))
	if selection in ["random", "random_one"]:
		result = result.filter(func(candidate: BattleSquadState) -> bool: return not candidate.blocks_primary_target())
	if selection in ["random", "random_one"] and result.size() > 1:
		var selection_index := _random.randi_range(0, result.size() - 1)
		var selected := result[selection_index]
		_trace(event, definition, source, selected, &"target_rng", &"rolled", "index=%d pool=%d" % [selection_index, result.size()])
		result.assign([selected])
	return result


func _is_target_still_legal(
	definition: BattleEffectDefinition,
	source: BattleEffectOwnerRef,
	target: BattleSquadState,
	event: BattleRuntimeEvent
) -> bool:
	if target == null:
		return false
	if definition.target == BattleEffectDefinition.Target.SOURCE_DEAD_CARD:
		return target == source.state and not target.alive and _all_conditions_pass(definition, source, target, event)
	if definition.target == BattleEffectDefinition.Target.SOURCE_ACTIVE_RUNE:
		return target == source.state and target.has_active_rune_slots() and _all_conditions_pass(definition, source, target, event)
	if definition.trigger == BattleEffectDefinition.Trigger.SOURCE_HEALTH_LOST_ACCUMULATED:
		return target == source.state and _all_conditions_pass(definition, source, target, event)
	if not target.alive or target.current_health <= 0.0 or target.is_banished:
		return false
	return _all_conditions_pass(definition, source, target, event)


func _all_conditions_pass(
	definition: BattleEffectDefinition,
	source: BattleEffectOwnerRef,
	target: BattleSquadState,
	event: BattleRuntimeEvent
) -> bool:
	if not _card_source_active(source):
		return false
	for condition: int in definition.conditions:
		var passed := _condition_passes(condition, definition, source, target, event)
		_trace(
			event,
			definition,
			source,
			target,
			&"condition",
			&"passed" if passed else &"failed",
			String(BattleEffectDefinition.Condition.keys()[condition]).to_lower()
		)
		if not passed:
			return false
	return true


func _card_source_active(source: BattleEffectOwnerRef) -> bool:
	return (
		source.owner_kind != BattleEffectDefinition.OwnerKind.MINION_CARD_INSTANCE
		or source.state == null
		or (source.state.get_effect_source() == source.card_data and not source.state.card_effects_suppressed())
	)


func _condition_passes(
	condition: BattleEffectDefinition.Condition,
	definition: BattleEffectDefinition,
	source: BattleEffectOwnerRef,
	target: BattleSquadState,
	event: BattleRuntimeEvent
) -> bool:
	match condition:
		BattleEffectDefinition.Condition.ALWAYS:
			return true
		BattleEffectDefinition.Condition.SOURCE_EFFECT_ACTIVE:
			return source.is_alive()
		BattleEffectDefinition.Condition.EQUIPMENT_EQUIPPED, BattleEffectDefinition.Condition.SOURCE_EQUIPMENT_PARTICIPATED:
			return (
				source.owned_card != null
				and source.state != null
				and source.state.squad_data != null
				and source.state.squad_data.has_equipped_item(source.owned_card)
			)
		BattleEffectDefinition.Condition.EQUIPPED_UNIT_ALIVE:
			return source.is_alive()
		BattleEffectDefinition.Condition.TARGET_HAS_ARMOR:
			return target != null and target.current_armor > 0.0
		BattleEffectDefinition.Condition.TARGET_HAS_EQUIPMENT:
			return target != null and target.squad_data != null and target.squad_data.get_equipped_item() != null
		BattleEffectDefinition.Condition.TARGET_IS_HUMAN:
			return _is_human(target)
		BattleEffectDefinition.Condition.TARGET_IS_NON_ELF:
			return target != null and target.get_effect_source() != null and target.get_effect_source().race_type != CardData.RaceType.ELF
		BattleEffectDefinition.Condition.NEIGHBOR_ACTIVE:
			# “乡邻”描述的是效果持有者的站位条件，不应随着当前遍历到的
			# 受益目标改变。持有者左右都必须有同种族存活单位才算成立。
			return _has_living_same_race_neighbors_on_both_sides(source.state)
		BattleEffectDefinition.Condition.PER_BATTLE_COUNT_BELOW_LIMIT:
			return _counter_below_limit(definition, source, event.root_event_id)
		BattleEffectDefinition.Condition.EVENT_ACTOR_IN_SAME_ROW:
			var actor := event.payload.get("actor") as BattleSquadState
			return actor != null and source.state != null and actor.row_key == source.state.row_key
		BattleEffectDefinition.Condition.EVENT_ACTOR_IS_OTHER_ALLY:
			var actor := event.payload.get("actor") as BattleSquadState
			return actor != null and source.state != null and actor != source.state and actor.side == source.state.side
		BattleEffectDefinition.Condition.DAMAGE_SOURCE_EXISTS:
			return event.payload.get("damage_source") is BattleSquadState
		BattleEffectDefinition.Condition.TARGET_HAS_ACTIVE_INJURY:
			return target != null and target.has_unmasked_active_injury()
		BattleEffectDefinition.Condition.DEAD_UNIT_NOT_DERIVED:
			var dead_actor := event.payload.get("actor") as BattleSquadState
			return dead_actor != null and dead_actor.get_effect_source() != null and not dead_actor.get_effect_source().is_derived
		BattleEffectDefinition.Condition.HAS_GRANTED_EFFECT:
			return bool(event.payload.get("has_granted_effect", false))
		BattleEffectDefinition.Condition.NOT_SAME_EFFECT_GENERATED_GAIN:
			return StringName(event.payload.get("generated_effect_id", "")) != definition.effect_id
		BattleEffectDefinition.Condition.ACCUMULATED_HEALTH_LOSS_AT_LEAST_VALUE:
			return (
				target != null
				and float(event.payload.get("accumulated_health_loss", 0.0))
				>= float(definition.parameters.get("health_loss_threshold", 0.0))
			)
		_:
			return false


func _resolve_value(
	definition: BattleEffectDefinition,
	source: BattleEffectOwnerRef,
	target: BattleSquadState,
	event: BattleRuntimeEvent
) -> float:
	var value := definition.value
	match value.kind:
		BattleEffectValue.Kind.FIXED:
			return value.amount
		BattleEffectValue.Kind.HEALTH_FRACTION:
			return float(target.get_max_health()) * value.amount
		BattleEffectValue.Kind.READ_STAT:
			if value.stat == &"current_armor": return float(target.current_armor) * value.multiplier
			if value.stat == &"current_health": return float(target.current_health) * value.multiplier
		BattleEffectValue.Kind.COUNT_SCALED:
			var count := _resolve_count_query(value.query, source, target)
			if value.max_count >= 0: count = mini(count, value.max_count)
			return float(count) * value.per_count
		BattleEffectValue.Kind.FLAG:
			return 1.0 if value.enabled else 0.0
		BattleEffectValue.Kind.ENUM_VALUE:
			return 0.0
		BattleEffectValue.Kind.FORMULA:
			if value.expression == "min(current_armor_after_damage * 0.2, 4)":
				return minf(float(source.state.current_armor) * 0.2, 4.0)
	_trace(event, definition, source, target, &"value", &"unsupported_value", "当前取值种类尚不能生成数字")
	return 0.0


func _resolve_count_query(query: StringName, source: BattleEffectOwnerRef, target: BattleSquadState) -> int:
	if query == &"friendly_tier_i_neighbor_holders_matching_target_race":
		var commander := source.state
		if not source.is_alive() or source.card_data == null or not source.card_data.is_available or commander.has_effective_shadow() or commander.has_runtime_keyword(&"silenced"): return 0
		var count := 0
		for holder: BattleSquadState in controller.get_living_states(commander.side):
			var card := holder.get_effect_source()
			if holder.current_health <= 0.0 or card == null or card.rarity != CardData.Rarity.I or not card.is_available or holder.has_effective_shadow() or holder.has_runtime_keyword(&"silenced"): continue
			if target.has_effective_race(card.race_type) and _has_living_same_race_neighbors_on_both_sides(holder): count += 1
		return count
	if query == &"all_active_fire_runes_both_sides":
		var count := 0
		for state: BattleSquadState in controller.get_all_states():
			if state.alive:
				for rune: CardData.ElementType in state.get_active_runes():
					if rune == CardData.ElementType.FIRE: count += 1
		return count
	return 0


func _reserve_trigger_limit(definition: BattleEffectDefinition, source: BattleEffectOwnerRef, root_event_id: int) -> bool:
	var limit := definition.trigger_limit
	if limit == null or limit.scope == BattleEffectTriggerLimit.Scope.CONTINUOUS:
		return true
	var shared_name := String(limit.counter_key) if limit.counter_key != &"" else String(definition.effect_id)
	var key := "%d:%s:%s" % [limit.scope, shared_name, source.stable_key()]
	var last_root := int(_counter_last_root.get(key, -1))
	if last_root == root_event_id:
		return true
	# event 次数只约束当前根事件；下一个独立行动/触发必须重新拥有额度。
	# 同一根事件中的多个原子步骤仍通过 last_root 共用一次扣减。
	if limit.scope == BattleEffectTriggerLimit.Scope.EVENT and last_root != root_event_id:
		_counter_values[key] = 0
	var current := int(_counter_values.get(key, 0))
	if current >= limit.count:
		return false
	_counter_values[key] = current + 1
	_counter_last_root[key] = root_event_id
	return true


func _counter_below_limit(
	definition: BattleEffectDefinition,
	source: BattleEffectOwnerRef,
	root_event_id: int
) -> bool:
	var limit := definition.trigger_limit
	if limit == null or limit.scope == BattleEffectTriggerLimit.Scope.CONTINUOUS:
		return true
	var shared_name := String(limit.counter_key) if limit.counter_key != &"" else String(definition.effect_id)
	var key := "%d:%s:%s" % [limit.scope, shared_name, source.stable_key()]
	var current := int(_counter_values.get(key, 0))
	# 选目标前已经为本根事件预占了一次额度；条件重验时应允许这次预占本身，
	# 但其他根事件仍必须严格低于上限。
	if int(_counter_last_root.get(key, -1)) == root_event_id:
		return current <= limit.count
	return current < limit.count


func _find_active_source_instance(
	definition: BattleEffectDefinition,
	source: BattleEffectOwnerRef,
	target: BattleSquadState
) -> BattleEffectInstance:
	for instance: BattleEffectInstance in active_instances:
		if (
			instance.active
			and instance.definition.effect_id == definition.effect_id
			and instance.source.stable_key() == source.stable_key()
			and instance.target == target
		):
			return instance
	return null


func _has_living_same_race_neighbors_on_both_sides(source_state: BattleSquadState) -> bool:
	if source_state == null or not source_state.alive or source_state.current_health <= 0.0:
		return false
	var source_card := source_state.get_effect_source()
	if source_card == null:
		return false
	var has_left := false
	var has_right := false
	for state: BattleSquadState in controller.get_living_states(source_state.side):
		if state == source_state or state.current_health <= 0.0 or state.row_key != source_state.row_key:
			continue
		var offset := state.formation_index - source_state.formation_index
		if absi(offset) != 1 or not state.has_effective_race(source_card.race_type):
			continue
		if offset == -1:
			has_left = true
		else:
			has_right = true
		if has_left and has_right: return true
	return false


func _binding_matches_event_actor(binding: BattleEffectBinding, event: BattleRuntimeEvent) -> bool:
	var actor := event.payload.get("actor") as BattleSquadState
	if event.trigger == BattleEffectDefinition.Trigger.LAST_WISH:
		# 遗愿必须明确携带这次真正阵亡的单位；缺少 actor 时不能广播触发。
		return actor != null and binding.source != null and binding.source.state == actor
	if event.trigger in [
		BattleEffectDefinition.Trigger.RUSH,
		BattleEffectDefinition.Trigger.ECHO,
		BattleEffectDefinition.Trigger.AFTER_BASIC_HEAL,
		BattleEffectDefinition.Trigger.SOURCE_ARMOR_GAINED,
		BattleEffectDefinition.Trigger.SOURCE_HEALTH_LOST_ACCUMULATED,
		BattleEffectDefinition.Trigger.EQUIPPED_UNIT_AFTER_BASIC_ACTION_DAMAGE,
	]:
		# D2-3 合成测试允许直接发出无 actor 的系统触发；真实战斗钩子始终携带 actor，
		# 此时必须与效果来源一致，避免其他单位的行动或获得护甲误触发本卡。
		return actor == null or (binding.source != null and binding.source.state == actor)
	if event.trigger == BattleEffectDefinition.Trigger.UNIT_DESTROYED:
		return actor != null
	if event.trigger == BattleEffectDefinition.Trigger.BATTLE_WON:
		return (
			binding.source != null
			and binding.source.state != null
			and binding.source.state.side == int(event.payload.get("winner_side", -1))
		)
	if event.trigger == BattleEffectDefinition.Trigger.ADJACENT_ALLY_MINED:
		return actor != null and binding.source != null and event.payload.get("adjacent_allies", []).has(binding.source.state)
	if event.trigger == BattleEffectDefinition.Trigger.ADJACENT_ALLY_DESTROYED:
		return (
			actor != null
			and binding.source != null
			and binding.source.state != null
			and binding.source.state.side == actor.side
			and binding.source.state.row_key == actor.row_key
			and abs(binding.source.state.formation_index - actor.formation_index) == 1
		)
	return true


func _get_neighbor_extra_execution_bindings(
	definition: BattleEffectDefinition,
	source: BattleEffectOwnerRef
) -> Array[BattleEffectBinding]:
	var result: Array[BattleEffectBinding] = []
	if (
		definition == null
		or source == null
		or source.state == null
		or not definition.tags.has(&"乡邻")
		or definition.modifier.mode == BattleEffectModifierSpec.Mode.EXTRA_EXECUTION
	):
		return result
	for binding: BattleEffectBinding in bindings:
		if (
			binding.enabled
			and binding.definition != null
			and binding.definition.operation == BattleEffectDefinition.Operation.MODIFY_EFFECT
			and binding.definition.modifier.mode == BattleEffectModifierSpec.Mode.EXTRA_EXECUTION
			and binding.source != null
			and binding.source.state != null
			and binding.source.state.side == source.state.side
			and binding.source.is_alive()
			and _card_source_active(binding.source)
		):
			var tags_all: Array = binding.definition.modifier.filter.get("tags_all", []) as Array
			if tags_all.all(func(tag: Variant) -> bool: return definition.tags.has(StringName(tag))):
				result.append(binding)
	return result


func _is_human(target: BattleSquadState) -> bool:
	return target != null and target.get_effect_source() != null and target.get_effect_source().race_type == CardData.RaceType.HUMAN


func _action_type_from_name(value: StringName) -> int:
	match value:
		&"melee": return CardData.ActionType.MELEE
		&"ranged": return CardData.ActionType.RANGED
		&"magic": return CardData.ActionType.MAGIC
		&"heal": return CardData.ActionType.HEAL
		&"defense": return CardData.ActionType.DEFENSE
		_: return -1


func _trigger_display_name(trigger: BattleEffectDefinition.Trigger) -> String:
	match trigger:
		BattleEffectDefinition.Trigger.RUSH:
			return "突击"
		BattleEffectDefinition.Trigger.ECHO:
			return "回响"
		BattleEffectDefinition.Trigger.ADJACENT_ALLY_MINED:
			return "相邻友军开采后"
		BattleEffectDefinition.Trigger.CONTINUOUS:
			return "持续"
		BattleEffectDefinition.Trigger.LAST_WISH:
			return "遗愿"
		BattleEffectDefinition.Trigger.ELAPSED_BATTLE_TIME:
			return "战斗计时"
	return "条件触发"


func _changes_maximum_health(instance: BattleEffectInstance) -> bool:
	return instance.definition.operation == BattleEffectDefinition.Operation.ADD_ATTRIBUTE and instance.definition.parameters.get("stat") == "max_health"


func _refresh_maximum_health_modifier(instance: BattleEffectInstance, previous_value: float, previous_maximum: int) -> void:
	if not _changes_maximum_health(instance): return
	# 只撤回旧的正向转化量。负向生命修正从未换取护甲。
	if instance.target.converts_life_bonus():
		var delta := maxf(instance.applied_value, 0.0) - maxf(previous_value, 0.0)
		if not is_zero_approx(delta): instance.target.adjust_converted_armor(delta)
	elif bool(instance.definition.parameters.get("increase_current_health", false)):
		instance.target.apply_max_health_increase(previous_maximum, instance.applied_value - previous_value)


func _is_state_before(left: BattleSquadState, right: BattleSquadState) -> bool:
	if left.side != right.side:
		return left.side < right.side
	var left_back := String(left.row_key).ends_with("_back")
	var right_back := String(right.row_key).ends_with("_back")
	if left_back != right_back:
		return not left_back
	if left.formation_index != right.formation_index:
		return left.formation_index < right.formation_index
	return left.runtime_id < right.runtime_id


func _trace(
	event: BattleRuntimeEvent,
	definition: BattleEffectDefinition,
	source: BattleEffectOwnerRef,
	target: BattleSquadState,
	phase: StringName,
	result: StringName,
	detail: String
) -> void:
	if not full_trace_enabled and (
		(phase == &"condition" and result == &"passed")
		or (phase == &"stack" and result == &"already_active")
		or (phase == &"select" and result == &"selected" and definition != null and definition.trigger == BattleEffectDefinition.Trigger.CONTINUOUS)
	):
		var key := "%s:%s" % [phase, result]
		filtered_trace_counts[key] = int(filtered_trace_counts.get(key, 0)) + 1
		return
	var entry := BattleEffectTraceEntry.new()
	entry.logical_time_us = event.logical_time_us if event != null else _current_time_us()
	entry.event_id = event.event_id if event != null else 0
	entry.root_event_id = event.root_event_id if event != null else 0
	entry.parent_event_id = event.parent_event_id if event != null else 0
	entry.effect_id = definition.effect_id if definition != null else &""
	entry.effect_group = definition.effect_group if definition != null else &""
	entry.source_runtime_id = source.runtime_id if source != null else 0
	entry.target_runtime_id = target.runtime_id if target != null else 0
	entry.phase = phase
	entry.result = result
	entry.detail = detail
	traces.append(entry)
	trace_emitted.emit(entry)


func _current_time_us() -> int:
	return BattleEventQueue.seconds_to_us(controller.elapsed_seconds) if controller != null else 0
