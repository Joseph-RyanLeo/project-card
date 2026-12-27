extends SceneTree

## 使用正式开场信号、退场和 BoardSlot。在不同缩放与位移的两个画布分支检查动画锚点。
const Presenter = preload("res://scripts/battle/hand_drawn/presenter.gd")
const Catalog = preload("res://scripts/battle/hand_drawn/catalog.gd")
const Slot = preload("res://scenes/ui/BoardSlot.tscn")

class ObservedBattle extends BattleController:
	var sun_queries := 0

	func _has_active_sun_indicator() -> bool:
		sun_queries += 1
		return super._has_active_sun_indicator()

var presenter := Presenter.new()
var battle := ObservedBattle.new()
var layer := Node2D.new()
var board := Node2D.new()
var slots := {}
var sequence := 0
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Catalog.reload_choices(OS.get_temp_dir().path_join("keyword-defaults-%d.cfg" % OS.get_process_id()))
	root.add_child(battle)
	root.add_child(layer)
	root.add_child(board)
	board.position = Vector2(55, 73)
	board.scale = Vector2(.85, .85)
	layer.position = Vector2(-100, 20)
	layer.scale = Vector2(1.25, 1.25)
	battle.battle_initialized.connect(_map)
	presenter.bind(battle, layer, slots)
	_balance()
	_loops()
	_triggers()
	_wish()
	_glory()
	_echo()
	_release_paths()
	presenter.clear()
	await process_frame
	_check(layer.get_child_count() == 0, "清理并等一帧后画布没有残留节点")
	_check(presenter._rows.is_empty() and presenter._loops.is_empty() and presenter._bursts.is_empty() and presenter._tails.is_empty() and presenter._departures.is_empty(), "清空播放列表和缓存")
	battle.free()
	layer.free()
	board.free()
	print("关键词播放层：%d 项，%d 失败" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(label)


func _squad(id: String) -> SquadData:
	sequence += 1
	var owner := OwnedCard.new()
	owner.initialize(load("res://resources/cards/%s.tres" % id), StringName("presenter_%d" % sequence), sequence)
	owner.rune_revealed.fill(true)
	return SquadData.from_owned_card(owner)


func _row(teams: Array[SquadData], key: StringName) -> Array[Dictionary]:
	var formation: Array[Dictionary] = []
	for squad: SquadData in teams:
		formation.append({"squad_data": squad, "row_key": key, "formation_index": formation.size()})
	return formation


func _map() -> void:
	for previous: BoardSlot in slots.values(): previous.queue_free()
	slots.clear()
	for state: BattleSquadState in battle.get_all_states():
		var slot: BoardSlot = Slot.instantiate()
		board.add_child(slot)
		slot.position = Vector2(65 + 150 * state.formation_index, 300 - 170 * state.side)
		slot.set_squad_data(state.squad_data)
		slots[state] = slot


func _start(allies: Array[SquadData], enemies: Array[SquadData], keep_rows := false) -> void:
	presenter.clear(keep_rows)
	battle.start_battle(_row(allies, &"player_front"), _row(enemies, &"enemy_front"), 431, false, &"presenter")
	presenter.sync()


func _kill(victim: BattleSquadState, actor: BattleSquadState = null) -> void:
	battle._death_wound_checked[victim.runtime_id] = true
	victim.pending_kill_source = actor
	if actor:
		victim.pending_kill_event = battle.twisted_vein.make_event(actor, victim, 100, CardData.ActionType.MELEE, true, "击杀")
	victim.current_health = 0.0
	battle._finalize_batch()
	presenter.sync()


func _bursts(key: StringName) -> Array:
	return presenter._bursts.filter(func(fx: Variant) -> bool: return is_instance_valid(fx) and fx.key == key)


func _active(key: StringName) -> Array:
	return presenter._loops.values().filter(func(fx: Variant) -> bool: return is_instance_valid(fx) and fx.key == key)


func _balance() -> void:
	var stack := _squad("militia")
	var guard := _squad("twilight_guard").get_effect_source_instance()
	_check(stack.insert_card(guard.get_battlefield_card(), 1) and stack.bind_owned_card(guard.get_battlefield_card(), guard), "均衡来源卡和行动卡分离")
	battle.prepare_battle_preview(_row([stack], &"player_front"), [], 431)
	_map()
	presenter.sync()
	var state := battle.player_states[0]
	var first := _bursts(&"balance")
	_check(first.size() == 1 and first[0].ctx.front and first[0].card == slots[state].get_card_view(stack.get_action_source()), "均衡首次部署播放前排日轮")
	for i: int in 4: presenter.sync()
	_check(_bursts(&"balance").size() == 1, "连续显示更新不重播")
	presenter.advance(3.0)
	_map()
	presenter.sync()
	_check(_bursts(&"balance").is_empty(), "同一实例换节点不重播")
	_start([stack], [SquadData.from_owned_card(guard)], true)
	state = battle.player_states[0]
	var enemy := battle.enemy_states[0]
	_check(_bursts(&"balance").size() == 1 and _bursts(&"balance")[0].card == slots[enemy].card_view, "备战延续到开战，敌我相同实例号不串排")
	presenter.advance(3.0)
	state.grant_runtime_keyword(&"styx_suppressed", -51002)
	presenter.sync()
	state.revoke_runtime_keyword(&"styx_suppressed", -51002)
	presenter.sync()
	state.is_banished = true
	presenter.sync()
	state.is_banished = false
	presenter.sync()
	_check(_bursts(&"balance").is_empty(), "短暂禁制和放逐结束不重播均衡")
	state.row_key = &"player_back"
	battle.silvermoon.sync_auras()
	presenter.sync()
	presenter.sync()
	_check(_bursts(&"balance").size() == 1 and not _bursts(&"balance")[0].ctx.front, "换到后排只播放一次月轮")


func _loops() -> void:
	_start([_squad("militia"), _squad("shieldwall_private"), _squad("militia")], [_squad("heavy_knight")])
	var state := battle.player_states[1]
	var card: CardView = slots[state].card_view
	var glow := _active(&"neighbor")
	_check(glow.size() == 1 and glow[0].get_parent() == card, "乡邻挂在真实持有者")
	presenter.advance(.45)
	presenter.sync()
	_check(_active(&"neighbor") == glow and is_equal_approx(glow[0].time, .45), "备战或战中重复刷新沿用同一节点和进度")
	_map()
	card = slots[state].card_view
	presenter.sync()
	glow = _active(&"neighbor")
	_check(glow.size() == 1 and glow[0].get_parent() == card and is_equal_approx(glow[0].time, .45), "重建卡槽不重置持续效果相位")
	battle.player_states[2].is_banished = true
	presenter.sync()
	_check(_active(&"neighbor").is_empty() and not glow[0].visible, "失去同族邻居后立即撤掉呼吸火光")
	var color := Color(.8, .9, 1, .75)
	card.modulate = color
	state.moon_shadowed = true
	presenter.sync()
	presenter.advance(.7)
	_check(_active(&"shadow").size() == 1 and card.modulate != color and _active(&"dazzling").is_empty(), "影蔽撤去耀眼并染色")
	state.is_banished = true
	presenter.sync()
	_check(card.modulate.is_equal_approx(color), "放逐渐入从真实底色开始")
	presenter.advance(.7)
	_check(card.modulate.is_equal_approx(color * Color("8eeaff")), "放逐不叠加先前影蔽颜色")
	card.modulate.a = .35
	state.is_banished = false
	state.moon_shadowed = false
	presenter.sync()
	_check(card.modulate.is_equal_approx(Color(color,.35)), "还原原卡颜色并保留外部透明度")
	var shine := _active(&"dazzling")
	_check(shine.size() == 1 and shine[0].z_index + card.z_index < 0, "耀眼沉在小队背后")
	var enemy := battle.enemy_states[0]
	var sun := CelestialIndicator.from_state({"instance_id": "presenter:sun", "kind": CelestialIndicator.Kind.SUN})
	_check(enemy.squad_data.attach_indicator(sun, Vector2.ZERO, 0), "敌方获得太阳")
	battle.sun_queries = 0
	presenter.sync()
	shine = _active(&"dazzling")
	_check(battle.sun_queries == 1 and shine.size() == 1 and shine[0].card == slots[enemy].card_view, "本次刷新只查一次太阳，压制其他耀眼")
	enemy.squad_data.detach_indicator(sun.instance_id)
	presenter.sync()
	shine = _active(&"dazzling")
	_check(battle.sun_queries == 2 and shine.size() == 1 and shine[0].card == card, "同帧移除太阳立即恢复原来的耀眼")
	Catalog.set_live(&"dazzling", -1)
	presenter.sync()
	_check(_active(&"dazzling").is_empty(), "关闭持续特效后立即撤销")
	Catalog.set_live(&"dazzling", 0)


func _triggers() -> void:
	_start([_squad("javelin_skirmisher"), _squad("militia")], [_squad("militia")])
	var source := battle.player_states[0]
	var target := battle.player_states[1]
	_check(_bursts(&"rush").size() == 1, "正式开场前已绑定卡槽并接收真实突击")
	battle.present_keyword(&"trade", source, target)
	var trade := _bursts(&"trade")
	var receiver: CardView = slots[target].card_view
	var endpoint := receiver.get_global_transform_with_canvas() * (receiver.size * .5)
	_check(trade.size() == 1 and endpoint.is_equal_approx(trade[0].get_global_transform_with_canvas() * trade[0].ctx.to), "交易在不同画布变换下准确抵达收款卡")
	source.mask_rune_slot(source.get_effect_source(), 0)
	source.mask_rune_slot(source.get_effect_source(), 2)
	presenter.sync()
	var covers := _active(&"cover")
	_check(covers.size() == 2 and covers[0].ctx.region != covers[1].ctx.region, "同卡不同遮蔽槽各自独立")
	source.unmask_rune_slot(source.get_effect_source(), 0)
	presenter.sync()
	_check(_active(&"cover").size() == 1 and _active(&"cover")[0] in covers, "部分解封保持另一槽的动画节点")
	presenter.enabled = false
	battle.present_keyword(&"incantation", source)
	presenter.enabled = true
	_check(_bursts(&"incantation").is_empty(), "实验室无画面批处理不播放动画")


func _wish() -> void:
	_start([_squad("forest_moss_carrier"), _squad("militia")], [_squad("militia")])
	var carrier := battle.player_states[0]
	var slot: BoardSlot = slots[carrier]
	slot.squad_lift_layer.position = Vector2(0,-19)
	var card := slot.card_view
	var expected := card.get_global_transform_with_canvas() * (card.size * .5)
	battle.squad_defeated.connect(func(state: BattleSquadState) -> void:
		slots.erase(state)
		slot.free()
	, CONNECT_ONE_SHOT)
	_kill(carrier)
	var wishes := _bursts(&"last_wish")
	_check(wishes.size() == 1 and wishes[0].get_parent() == layer, "移除来源槽后仍呈现真实阵亡遗愿")
	_check(wishes.size() == 1 and expected.is_equal_approx(wishes[0].get_global_transform_with_canvas().origin), "遗愿保留抬升、缩放与画布相对位置")
	presenter.advance(3.0)
	_check(_bursts(&"last_wish").is_empty(), "遗愿按自身时长结束")


func _glory() -> void:
	_start([_squad("shadowstep_assassin"), _squad("militia")], [_squad("militia"), _squad("militia"), _squad("militia")])
	var actor := battle.player_states[0]
	var slot: BoardSlot = slots[actor]
	var card := slot.card_view
	var bg := ShaderMaterial.new()
	var fg := ShaderMaterial.new()
	card.art_background.material = bg
	card.art_texture.material = fg
	_kill(battle.enemy_states[0], actor)
	presenter.advance(.15)
	var red := card.art_texture.material as ShaderMaterial
	_check(red != fg and card.art_background.material != bg and red.get_shader_parameter("strength") > .8, "真实击杀后荣耀染红背景与立绘")
	_kill(battle.enemy_states[1], actor)
	_check(_bursts(&"glory").size() == 1 and card.art_texture.material == red, "连续荣耀重用材质且只保留一套还原记录")
	presenter.advance(2.0)
	_check(card.art_background.material == bg and card.art_texture.material == fg, "结束还原两层原材质")
	battle.present_keyword(&"glory", actor)
	_bursts(&"glory")[0].free()
	_check(card.art_background.material == bg and card.art_texture.material == fg, "画布提前清理后还原两层材质")
	battle.present_keyword(&"glory", actor)
	battle.squad_defeated.connect(func(_state: BattleSquadState) -> void: slot.play_death_dissolve(), CONNECT_ONE_SHOT)
	_kill(actor)
	presenter.advance(2.0)
	slot.cancel_death_dissolve()
	_check(card.art_background.material == bg and card.art_texture.material == fg, "死亡溶解撤销不会恢复已过期的荣耀材质")


func _echo() -> void:
	_start([_squad("militia"), _squad("war_drum_musician"), _squad("militia")], [_squad("militia")])
	var actor := battle.player_states[1]
	var card: CardView = slots[actor].card_view
	battle.execute_immediate_action(actor, CardData.ActionType.RANGED)
	var echoes := _bursts(&"echo")
	_check(echoes.size() == 1 and echoes[0].get_parent() == card and echoes[0].ctx.action_texture == card.action_icon.texture, "正式回响挂接当前行动图标")
	slots.erase(actor)
	card.free()
	presenter.advance(.1)
	_check(_bursts(&"echo").is_empty(), "卡面提前释放后回响安全退出")


func _release_paths() -> void:
	_start([_squad("militia")], [_squad("militia")])
	var state := battle.player_states[0]
	var card: CardView = slots[state].card_view
	for key: StringName in Catalog.LOOPS:
		Catalog.set_live(key,Catalog.KEYWORD_STYLE)
		var fx := presenter.Visual.new()
		fx.setup(key,Catalog.KEYWORD_STYLE,card)
		fx.attach()
		fx.sample(.73)
		var pose := layer.get_global_transform_with_canvas().affine_inverse() * fx.get_global_transform_with_canvas()
		presenter._tail(fx)
		fx.retire()
		var tail: Node2D = presenter._tails[-1]
		_check(tail.card == null and tail.ctx.releasing and tail.transform.is_equal_approx(pose), "解除独立于卡槽且保留真实锚点 " + key)
		presenter.advance(0)
		_check(tail.time == 0, "暂停时解除不前进 " + key)
		presenter.advance(.09*2)
		_check(is_equal_approx(tail.time,.18) and is_equal_approx(tail.ctx.release,.5), "两倍时间准确推进解除相位 " + key)
		presenter.advance(.19)
		_check(presenter._tails.is_empty(), "解除按有限战斗秒回收 " + key)
	# 真实休眠到期只撤当前状态，残笔与重新生效的状态可以分别完成生命周期。
	state.apply_sleep(&"release_test",.5)
	presenter.sync()
	presenter.advance(.28)
	battle.elapsed_seconds = .5
	presenter.sync()
	_check(_active(&"sleep").is_empty() and presenter._tails.size() == 1, "休眠真实到期后转入解除而非继续占用状态")
	state.apply_sleep(&"release_again",2.0)
	presenter.sync()
	_check(_active(&"sleep").size() == 1 and presenter._tails.size() == 1, "解除中再次生效只新增一项活动状态")
	Catalog.set_live(&"sleep",-1)
	presenter.sync()
	_check(_active(&"sleep").is_empty() and presenter._tails.is_empty(), "手动关闭同时撤掉活动状态和旧残笔")
	Catalog.set_live(&"sleep",Catalog.KEYWORD_STYLE)
	state.moon_shadowed = true
	presenter.sync()
	presenter.advance(.6)
	var shadow: Node2D = _active(&"shadow")[0]
	shadow.free()
	_check(card.modulate.is_equal_approx(Color.WHITE), "直接释放影蔽也立即还原卡面染色")
	presenter.sync()
	presenter.advance(.3)
	var position: Vector2 = _active(&"shadow")[0].get_global_transform_with_canvas().origin
	_kill(state)
	var departures := presenter._tails.filter(func(fx): return fx.key == &"shadow" and fx.ctx.departing)
	_check(departures.size() == 1 and departures[0].get_global_transform_with_canvas().origin.is_equal_approx(position), "死亡收尾记录旧卡位置且不依赖退场卡槽")
	presenter.clear()
	_check(presenter._tails.is_empty(), "整场清空立即回收所有残笔")
