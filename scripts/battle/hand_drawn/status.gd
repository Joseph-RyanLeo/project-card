extends RefCounted

## 只在战场同步时读取一次。返回完整的当前状态，播放层负责延续、换排与撤销。
static func collect(controller: BattleController, state: BattleSquadState, slot: SquadView, sun_active: Variant = null) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not is_instance_valid(controller) or not is_instance_valid(slot) or slot.is_preview():
		return result
	if state == null or not state.alive or state.current_health <= 0 or state.squad_data == null:
		return result
	var source := state.get_effect_source()
	var top := slot.get_card_view(source)
	if not is_instance_valid(top) or not top.visible or top.is_queued_for_deletion():
		return result

	# 共用同一层底色。放逐暂停自身效果；太阳对其他耀眼来源的压制沿用选目标规则。
	var body: StringName = &""
	if state.is_banished:
		body = &"banish"
	elif state.has_effective_shadow():
		body = &"shadow"
	elif controller.has_effective_dazzling(state, sun_active):
		body = &"dazzling"
	if not body.is_empty():
		for card: CardView in slot.get_card_views():
			if card.visible and state.squad_data.contains(card.card_data):
				result.append({"key": body, "card": card})

	# 右上角与生命图标均跟随最右卡。is_sleeping 会清理过期来源，绘制查询不能修改战斗。
	var right := slot.get_card_view(state.get_vitals_source())
	if is_instance_valid(right) and right.visible:
		for id: Variant in state.sleep_source_until:
			if float(state.sleep_source_until[id]) > controller.elapsed_seconds + BattleController.COOLDOWN_EPSILON:
				result.append({"key": &"sleep", "card": right})
				break
		if state.get_buff_stacks(BattleRules.FATIGUE_BUFF_ID) > 0:
			result.append({"key": &"fatigue", "card": right})

	if state.is_banished:
		return result
	if _neighbor_active(controller, state):
		result.append({"key": &"neighbor", "card": top})
	if source.has_keyword(&"balance") and state.has_active_content_effect(source.content_effect):
		# 均衡由顶卡提供，行动图标在最左卡。
		var action := slot.get_card_view(state.get_action_source())
		if is_instance_valid(action) and action.visible:
			result.append({"key": &"balance", "card": action, "front": not BattleController.is_back_row(state.row_key)})

	# 随从小卡的效果属于顶卡，说明文字仅在弹窗显示。禁制只标记该卡立绘内框。
	if state.card_effects_suppressed() or state.has_runtime_keyword(&"silenced"):
		_cover(result, top, Rect2(top.art_area_position, top.art_area_size))
	if not state.masking_forbidden:
		_collect_masks(result, state, slot)
	return result


static func _neighbor_active(controller: BattleController, state: BattleSquadState) -> bool:
	# 并肩作战按已释放法术记录的受领者及相邻友军生效，后续召唤不会继承。
	for grant: Dictionary in controller._side_by_side_grants:
		if grant.state == state and not controller._get_adjacent_allies(state).is_empty():
			return true
	var runtime := controller.effect_runtime
	if state.formation_index == 0 or not runtime._has_living_same_race_neighbors_on_both_sides(state):
		return false
	if state.has_active_content_effect(&"styx_musician"):
		return true
	var holder := state.get_effect_source()
	var eligible := (
		holder.rarity == CardData.Rarity.I and holder.is_available
		and not state.has_effective_shadow() and not state.has_runtime_keyword(&"silenced")
	)
	# 读取已注册的条件，覆盖灰烬战旗并排除仅增强其他乡邻的老狼。
	for binding: BattleEffectBinding in runtime.bindings:
		if not binding.enabled: continue
		var owner := binding.source
		if owner.state == state and BattleEffectDefinition.Condition.NEIGHBOR_ACTIVE in binding.definition.conditions:
			if owner.owner_kind == BattleEffectDefinition.OwnerKind.EQUIPMENT_INSTANCE:
				if state.squad_data.has_equipped_item(owner.owned_card): return true
			elif runtime._card_source_active(owner):
				return true
		# 指挥官的计数加成发给同族全员，火光仅属于满足站位的Ⅰ级持有者。
		if (
			eligible and binding.definition.value.query == &"friendly_tier_i_neighbor_holders_matching_target_race"
			and owner.is_alive() and owner.state.side == state.side and runtime._card_source_active(owner)
			and owner.card_data.is_available and not owner.state.has_effective_shadow()
			and not owner.state.has_runtime_keyword(&"silenced")
		):
			return true
	return false


static func _cover(result: Array[Dictionary], card: CardView, rect: Rect2, rune_index := -1) -> void:
	rect.position -= card.size * 0.5
	result.append({"key": &"cover", "card": card, "region": rect, "rune_index": rune_index})


static func _collect_masks(result: Array[Dictionary], state: BattleSquadState, slot: SquadView) -> void:
	var squad := state.squad_data
	if not state.masked_rune_slots.is_empty():
		var masked := state.get_masked_rune_indices_by_card()
		for rune: Dictionary in squad.get_visible_rune_slots():
			if rune.rune_index not in masked.get(rune.card, []): continue
			var view := slot.get_card_view(rune.card)
			if is_instance_valid(view) and view.visible:
				_cover(result, view, view.get_rune_slot_rect(rune.rune_index), rune.rune_index)
	if state.injury_mask_sources.is_empty() and state.masked_emblem_sources.is_empty(): return
	var wounds := state.get_masked_wound_indices_by_card() if not state.injury_mask_sources.is_empty() else {}
	for card: CardData in squad.horizontal_cards:
		var owned := squad.get_owned_card(card)
		var view := slot.get_card_view(card)
		if owned == null or not is_instance_valid(view) or not view.visible: continue
		var emblems: Array[int] = []
		if not state.masked_emblem_sources.is_empty():
			for index: int in squad.get_visible_emblem_slot_indices(card, true):
				if state.is_emblem_masked(owned.emblem_slots[index].get("instance_id", &"")):
					emblems.append(index)
		if emblems.is_empty() and not wounds.has(card): continue
		for marker: Dictionary in CardSlotLayout.get_slot_definitions(card, owned):
			var indices: Array = emblems if marker.kind == CardSlotLayout.Kind.EMBLEM else wounds.get(card, [])
			if marker.storage_index in indices:
				_cover(result, view, Rect2(marker.position, StatusIndicatorStyle.DISPLAY_SIZE))
