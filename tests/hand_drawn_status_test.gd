extends SceneTree

const Status = preload("res://scripts/battle/hand_drawn/status.gd")
const Slot = preload("res://scenes/ui/BoardSlot.tscn")
var battle: BattleController
var slot: BoardSlot
var checks := 0
var failures := 0
var sequence := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	slot = Slot.instantiate()
	root.add_child(slot)
	_neighbor()
	_grant()
	_stack()
	_cover()
	battle.free()
	slot.free()
	print("持续关键词：%d 项，%d 失败" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(label)


func _owned(id: String) -> OwnedCard:
	var card := OwnedCard.new()
	sequence += 1
	card.initialize(load("res://resources/cards/%s.tres" % id), StringName("status_%d" % sequence), sequence)
	card.rune_revealed.fill(true)
	return card


func _squad(id: String) -> SquadData:
	return SquadData.from_owned_card(_owned(id))


func _row(squads: Array[SquadData], key := &"player_front") -> Array[Dictionary]:
	var row: Array[Dictionary] = []
	for squad: SquadData in squads:
		row.append({"squad_data": squad, "row_key": key, "formation_index": row.size()})
	return row


func _preview(allies: Array[SquadData], index := 0, key := &"player_front") -> BattleSquadState:
	if battle != null: battle.free()
	battle = BattleController.new()
	root.add_child(battle)
	battle.prepare_battle_preview(_row(allies, key), _row([_squad("heavy_knight")], &"enemy_front"), 220)
	slot.set_squad_data(allies[index])
	return battle.player_states[index]


func _requests(state: BattleSquadState, key: StringName) -> Array[Dictionary]:
	return Status.collect(battle, state, slot).filter(func(entry: Dictionary) -> bool: return entry.key == key)


func _neighbor() -> void:
	var militia := _squad("militia")
	var middle := _preview([_squad("shieldwall_private"), militia, _squad("town_priest")], 1)
	_check(_requests(middle, &"neighbor").size() == 1, "乡邻持有者点亮一次")
	battle.player_states[2].is_banished = true
	_check(_requests(middle, &"neighbor").is_empty(), "邻居离场后撤销")
	middle = _preview([_squad("shieldwall_private"), militia, _squad("musketeer")], 1)
	_check(_requests(middle, &"neighbor").is_empty(), "异族不能补足左右人类")
	middle = _preview([_squad("militia"), _squad("old_wolf_kaspar"), _squad("militia")], 1)
	_check(_requests(middle, &"neighbor").is_empty(), "乡邻增强者本身没有乡邻条件")
	var scout := _squad("scout")
	middle = _preview([_squad("militia"), scout, _squad("militia"), _squad("militia_commander")], 1)
	_check(_requests(middle, &"neighbor").size() == 1, "指挥官给符合条件的Ⅰ级持有者授予乡邻")
	battle.player_states[3].moon_shadowed = true
	_check(_requests(middle, &"neighbor").is_empty(), "授予人被影蔽后撤销")
	_check(scout.equip_item(_owned("ash_war_banner")), "装备灰烬战旗")
	middle = _preview([_squad("militia"), scout, _squad("militia")], 1)
	_check(_requests(middle, &"neighbor").size() == 1 and _requests(middle, &"dazzling").size() == 1, "战旗乡邻与耀眼同时生效")


func _grant() -> void:
	var scout := _squad("scout")
	battle.start_battle(_row([scout, _squad("musketeer")]), _row([_squad("heavy_knight")], &"enemy_front"), 230, false, &"statuses", [_owned("side_by_side")])
	while battle._opening_spell_active: battle.advance_time(BattleController.OPENING_SPELL_PRESENTATION_SECONDS)
	var state := battle.player_states[0]
	slot.set_squad_data(state.squad_data)
	_check(_requests(state, &"neighbor").size() == 1, "并肩作战实际释放后按减伤的相邻条件生效")
	battle.player_states[1].alive = false
	_check(_requests(state, &"neighbor").is_empty(), "并肩作战失去唯一相邻友军后熄灭")


func _stack() -> void:
	var stack := _squad("militia")
	var guard := _owned("twilight_guard")
	_check(stack.insert_card(guard.get_battlefield_card(), 1) and stack.bind_owned_card(guard.get_battlefield_card(), guard), "创建顶卡在右的双卡小队")
	var state := _preview([stack])
	var day := _requests(state, &"balance")
	_check(day.size() == 1 and day[0].front and day[0].card == slot.get_card_view(stack.get_action_source()), "前排均衡跟随行动来源")
	_check(_requests(state, &"dazzling").size() == 2, "前排守卫使整队耀眼")
	var sun := CelestialIndicator.from_state({"instance_id": "test:sun", "kind": CelestialIndicator.Kind.SUN})
	battle.enemy_states[0].squad_data.attach_indicator(sun, Vector2.ZERO, 0)
	_check(_requests(state, &"dazzling").is_empty(), "敌方太阳压制我方非太阳耀眼")
	battle.enemy_states[0].alive = false
	_check(_requests(state, &"dazzling").size() == 2, "太阳持有者离场后恢复耀眼")
	state.moon_shadowed = true
	_check(_requests(state, &"shadow").size() == 2 and _requests(state, &"dazzling").is_empty(), "影蔽优先于耀眼")
	state.is_banished = true
	_check(_requests(state, &"banish").size() == 2 and _requests(state, &"shadow").is_empty(), "放逐覆盖整队且不叠加影蔽底色")
	state = _preview([stack], 0, &"player_back")
	var night := _requests(state, &"balance")
	_check(night.size() == 1 and not night[0].front and _requests(state, &"dazzling").is_empty(), "换排切换均衡并撤销前排耀眼")
	battle.elapsed_seconds = 61
	_check(_requests(state, &"fatigue").is_empty(), "疲劳风暴时间不触发疲劳标记")
	state.apply_sleep(&"short", 61.0)
	state.apply_sleep(&"long", 62.0)
	state.add_buff_stacks(BattleRules.FATIGUE_BUFF_ID, 2)
	for key: StringName in [&"sleep", &"fatigue"]:
		var entries := _requests(state, key)
		_check(entries.size() == 1 and entries[0].card == slot.get_card_view(stack.get_vitals_source()), "右侧生命来源 %s" % key)
	battle.elapsed_seconds = 62
	_check(_requests(state, &"sleep").is_empty() and state.sleep_source_until.size() == 2, "休眠准时停止且显示层不删除计时器")
	state.alive = false
	_check(Status.collect(battle, state, slot).is_empty(), "死亡清理所有状态")


func _cover() -> void:
	var owned := _owned("scout")
	owned.set_wound_slot(0, {"wound_id": &"中毒Ⅰ", "level": 1})
	owned.set_emblem_slot(0, {"emblem_id": &"火把", "instance_id": &"test:torch"})
	var state := _preview([SquadData.from_owned_card(owned)])
	var source := state.get_effect_source()
	var view := slot.get_card_view(source)
	_check(state.mask_rune_slot(source, 1), "遮蔽中间符文")
	var injury := StringName("%s:wound:0" % owned.instance_id)
	_check(state.mask_injury(injury, 1) and state.mask_injury(injury, 2), "同一伤势两次遮蔽")
	state.masked_emblem_sources[&"test:torch"] = {12: true}
	var masks := _requests(state, &"cover")
	_check(masks.size() == 3, "按真实槽合并来源，未遮蔽位置不绘制")
	var regions := masks.map(func(entry: Dictionary) -> Rect2: return entry.region)
	_check(Rect2(-11.5, 40, 23, 23) in regions, "符文使用当前卡面中心的局部偏移")
	for marker: TextureRect in view.get_node("StatusSlotLayer").get_children():
		_check(Rect2(marker.position - view.size * .5, marker.size) in regions, "流光对齐真实贴纸 " + marker.name)
	state.masking_forbidden = true
	_check(_requests(state, &"cover").is_empty(), "禁止遮蔽时移除流光")
	state.masking_forbidden = false
	state.unmask_rune_slot(source, 1)
	state.unmask_injury(injury, 1)
	state.masked_emblem_sources.clear()
	_check(_requests(state, &"cover").size() == 1, "一个来源到期保留另一个来源")
	state.unmask_injury(injury, 2)
	state.grant_runtime_keyword(&"styx_suppressed", -51002)
	masks = _requests(state, &"cover")
	_check(masks.size() == 1 and masks[0].region == Rect2(view.art_area_position - view.size * .5, view.art_area_size), "禁制只覆盖顶卡立绘内框")
	state.revoke_runtime_keyword(&"styx_suppressed", -51002)
	_check(_requests(state, &"cover").is_empty(), "解除禁制后移除流光")
	# 准备刷新时先有遮蔽，之后堆上新卡。原右侧的遮蔽仍有来源，画面只显示左侧。
	state.mask_rune_slot(source, 0)
	state.mask_rune_slot(source, 2)
	var upper := _owned("militia")
	state.squad_data.insert_card(upper.get_battlefield_card(), 1)
	state.squad_data.bind_owned_card(upper.get_battlefield_card(), upper)
	slot.set_squad_data(state.squad_data)
	masks = _requests(state, &"cover")
	_check(masks.size() == 1 and masks[0].card == view and masks[0].region == Rect2(-41.5, 40, 23, 23), "堆叠仅点亮下层卡露出的遮蔽槽")
	slot.set_preview_squad(state.squad_data)
	_check(Status.collect(battle, state, slot).is_empty(), "拖拽预览虚影不保留状态")
