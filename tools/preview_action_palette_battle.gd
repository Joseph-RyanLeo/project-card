extends "res://tools/preview_hand_drawn_battle.gd"

## 通过统一入口使用 --fixed-fps 60。第一个参数选行动，第二个选牌型，可追加 diagonal 或 self。
## 只在测试实例设置发射者的初始符文，按真实槽位顺序写入，并独立核对实际发射快照。
## 正式 Main 发射、真实目标筛选和命中结算；治疗仅设置受伤的测试初态。
const Palette = preload("res://scripts/battle/battle_action_palette.gd")
const ACTIONS := {"melee": &"melee_attack", "ranged": &"ranged_attack", "magic": &"magic_attack", "heal": &"heal_action", "defense": &"defense_action"}
const CARDS := {"melee": "ember_squire", "ranged": "tide_archer", "magic": "spark_mage", "heal": "field_medic", "defense": "shieldwall_private"}
var launch_event: BattleEffectEvent
var shot: Flight
var source_point := Vector2.ZERO
var expected_palette := {}
var paint_mode := "natural"


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var mode: String = args[0] if not args.is_empty() else "ranged"
	var diagonal := args.has("diagonal")
	var solo := args.has("self")
	if args.size() > 1 and args[1] not in ["diagonal", "self"]:
		paint_mode = args[1]
	if not ACTIONS.has(mode) or paint_mode not in ["natural", "dual", "straight", "reverse", "fire", "chaos"]:
		push_error("请指定有效的行动与牌型")
		quit(1)
		return
	var key: StringName = ACTIONS[mode]
	var output := OS.get_environment("CARD_PREVIEW_DIR")
	if output.is_empty(): output = OS.get_temp_dir().path_join("card-action-previews")
	var dest := output.path_join(mode + "-" + paint_mode + ("-diagonal" if diagonal else "-self" if solo else "-straight"))
	DirAccess.make_dir_recursive_absolute(dest)
	create_timer(45).timeout.connect(func(): push_error("基础行动预览超时"); quit(2))
	root.content_scale_size = Vector2i(1280, 720)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	Catalog.reload_choices(dest.path_join("clean-previews.cfg"))
	main = Main.instantiate()
	main.short_maze_enabled = false
	main.run_save_path = dest.path_join("run.json")
	for pattern in RunePatternResult.PatternType.values():
		var hint := TaskCatalog.rune_teaching_key(pattern)
		main.profile_progress.record_hint_read(hint, TaskCatalog.teaching_hint(hint), {"story":false, "teaching":true})
	root.add_child(main)
	while not main.startup_complete: await process_frame
	for row: BattlefieldRow in [main.front_row, main.back_row, main.enemy_front_row, main.enemy_back_row]: row.clear_squads()
	main.resource_board_state.clear_level_resources()
	_place(main.back_row, CARDS[mode], 51, false, false)
	if paint_mode != "natural" and not _arrange_runes(main.back_row.get_squads()[0]):
		push_error("测试阵容未形成预期牌型 " + paint_mode)
		quit(1)
		return
	if diagonal:
		# 不同卡数使双方后排卡心错列，前排实体保留遮挡检查。
		for id in ["rune_engraver", "moon_hawk"]: _place(main.back_row, id, 54, false, false)
		_place(main.front_row, "swordshield_master", 71, false, false)
		_place(main.enemy_front_row, "phalanx_officer", 72, true, false)
	_place(main.enemy_back_row, "shieldwall_private", 80, true, false)
	if mode in ["heal", "defense"] and not solo:
		_place(main.front_row, "heavy_knight" if mode == "heal" else "field_medic", 60, false, false)
	main.set_world_view(main.WorldView.BATTLEFIELDS, false)
	main.set_battle_speed(0)
	for i in 10: await process_frame
	var battle: BattleController = main.battle_controller
	battle.projectile_launched.connect(func(e: BattleEffectEvent):
		if Catalog.Profiles.action_kind(e.action_type) == key and e.is_base_action and e.source.side == BattleSquadState.Side.PLAYER and launch_event == null:
			launch_event = e
			var inverse: Transform2D = main.battle_effect_layer.get_global_transform_with_canvas().affine_inverse()
			source_point = inverse * main._battle_state_slots[e.source].get_global_rect().get_center()
			if e.source == e.target: source_point += Vector2(-18, 4))
	battle.effect_resolved.connect(func(e: BattleEffectEvent):
		if e.is_base_action and Catalog.Profiles.action_kind(e.action_type) == key and e.source.side == BattleSquadState.Side.PLAYER: hits.append(e))
	if not main.start_battle(SEED, true):
		quit(1)
		return
	if mode == "heal":
		for injured: BattleSquadState in battle.player_states:
			if (solo and injured.row_key == &"player_back") or (not solo and injured.row_key == &"player_front"):
				injured.current_health = maxf(1, injured.current_health-5)
	var f := 0
	var captured := false
	var palette_matches := true
	var color_samples: Array = []
	while battle.elapsed_seconds < 12:
		await process_frame
		for node: Node in main.battle_effect_layer.get_children():
			if node is Flight and node.key == key and launch_event != null and node.points[0].distance_to(source_point) < 1: shot = node
		if launch_event == null: continue
		if is_instance_valid(shot):
			var expected: Color = Palette.sample(launch_event.action_palette, shot.elapsed, shot.impact_delay)[0]
			palette_matches = palette_matches and (shot.ribbon.ink.get_shader_parameter("head_color") as Color).is_equal_approx(expected)
			color_samples.append({"time":shot.elapsed, "primary":str(expected)})
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(dest.path_join("frame%03d.png" % f))
			f += 1
			captured = true
		elif captured: break
	var legal := captured and hits.size() == 1 and launch_event != null and palette_matches
	if not expected_palette.is_empty() and launch_event != null:
		legal = legal and launch_event.action_palette == expected_palette
	if legal:
		if mode in ["heal", "defense"]:
			legal = launch_event.source.side == launch_event.target.side
			if solo: legal = legal and launch_event.source == launch_event.target
		else: legal = launch_event.source.row_key == &"player_back" and launch_event.target.row_key == &"enemy_back"
	var report := {
		"mode": mode, "pattern": paint_mode, "diagonal": diagonal, "self": solo, "frames": f, "legal": legal,
		"source": str(launch_event.source.row_key) if launch_event else "",
		"target": str(launch_event.target.row_key) if launch_event else "",
		"impact_delay": launch_event.projectile_impact_delay if launch_event else -1, "resolved": hits.size(),
		"palette_matches": palette_matches, "color_samples": color_samples,
		"palette": str(launch_event.action_palette) if launch_event else ""
	}
	FileAccess.open(dest.path_join("result.json"), FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print(mode, " ", paint_mode, " legal=", legal, " frames=", f, " colors=", report.palette)
	hits.clear()
	launch_event = null
	shot = null
	main.queue_free()
	await process_frame
	OS.delay_msec(160)
	await process_frame
	quit(0 if legal else 1)


func _arrange_runes(slot: BoardSlot) -> bool:
	var e := CardData.ElementType
	var samples := {
		"dual": [e.FIRE, e.FIRE, e.WOOD, e.WATER, e.WATER],
		"straight": [e.WATER, e.WOOD, e.FIRE, e.LIGHT, e.DARK],
		"reverse": [e.WOOD, e.WATER, e.DARK, e.LIGHT, e.FIRE],
		"fire": [e.FIRE, e.FIRE, e.FIRE, e.FIRE, e.FIRE],
		"chaos": [e.FIRE, e.WOOD, e.LIGHT, e.WATER, e.DARK],
	}
	var runes: Array = samples[paint_mode]
	var squad := slot.get_squad_data()
	var first := squad.get_owned_card(squad.horizontal_cards[0])
	var rng := RandomNumberGenerator.new()
	rng.seed = 601 # 固定附加队员的抽取，战斗使用自身的选敌种子
	var second: OwnedCard = main.owned_card_collection.create_card(first.card_data, rng)
	var card := second.get_battlefield_card()
	if not squad.insert_card(card, 1): return false
	squad.bind_owned_card(card, second)
	for owner: OwnedCard in [first, second]:
		owner.rune_revealed.fill(true)
		owner.rare_runes.clear()
	# 后插入的卡会压住先前的槽位。直接按布局排好的可见槽位写，避免误把连星录成混沌。
	var slots := squad.get_visible_rune_slots()
	if slots.size() != runes.size(): return false
	for i: int in slots.size():
		var owner := squad.get_owned_card(slots[i].card)
		owner.resolved_runes[slots[i].rune_index] = runes[i]
	slot.set_squad_data(squad)
	var pattern := squad.get_rune_pattern_result()
	expected_palette = Palette.from_pattern(pattern)
	if pattern.visible_runes != runes: return false
	if paint_mode in ["straight", "reverse"]: return expected_palette.sequence.size() == 5
	if paint_mode == "dual": return expected_palette.head == Palette.element_color(e.FIRE) and expected_palette.tail == Palette.element_color(e.WATER)
	if paint_mode == "fire": return expected_palette.head == Palette.element_color(e.FIRE)
	return pattern.pattern_type == RunePatternResult.PatternType.CHAOS
