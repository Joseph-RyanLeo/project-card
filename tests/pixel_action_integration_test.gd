extends SceneTree

## 用正式弹道、Tween 和战斗时钟校验像素特效，不触碰用户保存的配置。
const Profiles = preload("res://scripts/battle/battle_attack_effect_profiles.gd")
const Renderer = preload("res://scripts/battle/battle_attack_trail_renderer.gd")
const Timing = preload("res://scripts/battle/battle_projectile_timing.gd")
const Visual = preload("res://scripts/battle/pixel_action_visual.gd")
const Main = preload("res://scenes/Main.tscn")
var failures := 0
var checks := 0
var hits := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(label)


func _run() -> void:
	create_timer(50).timeout.connect(func(): push_error("像素行动验收超时"); quit(1))
	Profiles.reload_profiles(false)
	Renderer.Catalog.set_live(&"melee_attack", -1) # 明确沿用原像素组合，不依赖玩家本机设置
	var layer := Node2D.new()
	root.add_child(layer)
	for key: StringName in [&"pixel_launch", &"pixel_path", &"pixel_impact"]:
		var names := Visual.style_names(key)
		_check(names.size() == 15 and not names.has(""), "各阶段应有 15 个具名方案")
	for kind: StringName in Profiles.PIXEL_ACTIONS:
		var defaults := Profiles.get_profile(kind)
		var old := defaults.duplicate(true)
		old.mask_kind = &"soul_ribbon"
		var first := Profiles.PIXEL_ACTIONS.find(kind) * Profiles.STYLES_PER_ACTION
		_check(defaults.mask_kind == &"pixel_action" and defaults.pixel_launch == first
			and defaults.pixel_path == first and defaults.pixel_impact == first, "默认行动组合错误 " + kind)
		for variant in Timing.TRAVEL_SPEED_VARIANT_COUNT:
			var profile := defaults.duplicate(true)
			profile.pixel_path += variant
			profile.pixel_launch += (variant + 1) % 3
			profile.pixel_impact += (variant + 2) % 3
			var delay := Timing.calculate_impact_delay(profile, variant)
			_check(is_equal_approx(delay, Timing.calculate_impact_delay(old, variant)), "像素外观不应改变命中时间")
			var points := PackedVector2Array([Vector2(60, 190), Vector2(405, 95)])
			if kind in [&"defense_action", &"heal_action"]:
				points = PackedVector2Array([Vector2(80, 94), Vector2(98, 36), Vector2(98, 90)])
			var effect := Renderer.play(layer, points, profile, Color.WHITE, Color.CYAN,
				func() -> void: hits += 1, 1.0, variant, delay) as Visual
			_check(effect != null and effect.points[0] == points[0] and effect.points[-1] == points[-1],
				"起止点应在来源和目标中心")
			if effect == null: continue
			var tween := effect.get_meta("flight_tween") as Tween
			Renderer.set_flight_paused(effect, true)
			var before := hits
			Renderer.set_flight_speed(effect, 3.0)
			tween.custom_step((delay - 0.001) / 3.0)
			_check(hits == before and effect._progress < 1.0, "命中前提前发出回调")
			Renderer.set_flight_speed(effect, 1.0)
			tween.custom_step(0.002)
			_check(hits == before + 1 and effect._progress >= 1.0 and effect._since_hit < 0.002, "到达目标时未命中")
			tween.custom_step(Visual.IMPACT_SECONDS * 0.9)
			_check(not effect.is_queued_for_deletion() and hits == before + 1, "命中特效应能完整播放且只回调一次")
			tween.custom_step(1.0)
			_check(effect.is_queued_for_deletion() and hits == before + 1, "播放结束后应释放节点")
	layer.queue_free()
	await process_frame
	await _check_redraw()
	await _real_launch()
	print("像素行动集成  %d 项检查，%d 项失败" % [checks, failures])
	quit(1 if failures else 0)


func _check_redraw() -> void:
	var shot := Visual.new()
	var profile := Profiles.get_profile(&"ranged_attack")
	var path := PackedVector2Array([Vector2(10, 100), Vector2(130, 20)])
	shot.configure(path, profile, Color.WHITE, Color.CYAN)
	root.add_child(shot)
	var draws := [0]
	shot.draw.connect(func() -> void: draws[0] += 1)
	# 余光消失后只提交一次空画面。重复进度无需重绘，重新回看命中仍要重绘。
	shot.update_visual(0.5, 0.12, 0.24)
	await process_frame
	await process_frame
	var visible_draws: int = draws[0]
	shot.update_visual(0.5, 0.12, 0.24)
	await process_frame
	_check(visible_draws > 0 and draws[0] == visible_draws, "重复时间点不应重绘相同的动作")
	shot.update_visual(1.0, 0.60, 0.24)
	await process_frame
	shot.update_visual(1.0, 0.72, 0.24)
	await process_frame
	_check(draws[0] == visible_draws + 1, "余光结束应仅清屏一次")
	shot.update_visual(1.0, 0.30, 0.24)
	await process_frame
	_check(draws[0] == visible_draws + 2, "回看命中时需要恢复绘制")
	shot.queue_free()
	await process_frame


func _real_launch() -> void:
	var main := Main.instantiate() as Control
	main.short_maze_enabled = false
	main.run_save_path = "/private/tmp/project-card-pixel-action-test.json"
	root.add_child(main)
	await process_frame
	main.set_world_view(main.WorldView.BATTLEFIELDS, false)
	for row: BattlefieldRow in [main.front_row, main.back_row, main.enemy_front_row, main.enemy_back_row]:
		row.clear_squads()
	main.resource_board_state = ResourceBoardState.new()
	main.resource_board_state.initialize_level(&"pixel_action_test", RandomNumberGenerator.new())
	var card: CardData = preload("res://resources/cards/ember_squire.tres").duplicate(true)
	card.effect_ids.clear()
	card.keywords.clear()
	card.runes.clear()
	card.cooldown_seconds = 3.0
	card.max_health = 300
	var owned: OwnedCard = main.owned_card_collection.create_card(card)
	main.front_row.add_squad(SquadData.from_owned_card(owned), 0)
	var dummy: CardData = card.duplicate(true)
	dummy.cooldown_seconds = 99.0
	main.enemy_front_row.add_squad(SquadData.from_card(dummy), 0)
	await process_frame
	var controller: BattleController = main.battle_controller
	var events: Array[BattleEffectEvent] = []
	controller.projectile_launched.connect(func(event: BattleEffectEvent) -> void: events.append(event))
	_check(main.start_battle(82031, false), "无法启动真实战斗")
	for step in 160:
		controller.advance_time(0.05)
		if not events.is_empty(): break
	var shot := main.battle_effect_layer.get_node_or_null("ElementEnergyBeam") as Visual
	_check(shot != null and not events.is_empty(), "真实行动未创建像素弹道")
	if shot != null and not events.is_empty():
		var delay := events[0].projectile_impact_delay
		_check(is_equal_approx(shot.get_meta("logical_impact_delay"), delay), "可见弹道未采用控制器命中时间")
		Renderer.set_flight_paused(shot, true)
		(shot.get_meta("flight_tween") as Tween).custom_step(delay + 0.001)
		_check(shot.get_meta("impact_emitted") and not main.battle_effect_layer.has_node("ElementImpact"),
			"像素命中应只播放一套，避免叠加旧的菱形冲击")
	main.queue_free()
	await process_frame
