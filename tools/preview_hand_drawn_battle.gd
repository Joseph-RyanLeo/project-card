extends SceneTree

## python3 tools/run_godot.py --check-errors -- --script res://tools/preview_hand_drawn_battle.gd
## 默认后排打后排。追加 -- tide 看潮刃，-- tide diagonal 看双方前排都有牌的长斜线。
## 追加 -- latest 或 -- latest diagonal 同时检查正式款号角、潮刃和卷礁。
## 只布置阵容，在主场景等第一轮出手。没有时间轴、伤害注入或手动播放特效。
const Main = preload("res://scenes/Main.tscn")
const Catalog = preload("res://scripts/battle/hand_drawn/catalog.gd")
const Flight = preload("res://scripts/battle/hand_drawn/flight.gd")
const Keyword = preload("res://scripts/battle/hand_drawn/keyword_visual.gd")
const SEED := 6 # 选中敌方后排中央，两侧都有可被水扩散波及的随从
const SECONDS := 7.6 # 第一轮收尾后，敌方出手前结束
const DIAGONAL_SECONDS := 3.55 # 余烬侍从首击收尾后，其他牌出手前结束

var main
var seen := {}
var hits: Array[BattleEffectEvent] = []


func _initialize() -> void:
	_run.call_deferred()


func _place(row: BattlefieldRow, id: String, layout: int, enemy := false, reveal := true) -> void:
	var data := load("res://resources/cards/%s.tres" % id) as CardData
	var rng := RandomNumberGenerator.new()
	rng.seed = layout
	var owner: OwnedCard
	if enemy:
		owner = OwnedCard.new()
		owner.initialize(data, StringName("npc:%s:%d" % [id, row.get_squad_count()]), 0, rng)
		owner.roll_rare_runes(rng, true)
	else:
		owner = main.owned_card_collection.create_card(data, rng)
	if reveal: owner.rune_revealed.fill(true)
	row.add_squad(SquadData.from_owned_card(owner), row.get_squad_count())


func _place_diagonal() -> void:
	# 我方右下先出手。左上盾墙列兵自带耀眼，正常选敌就能跨越两排前排。
	for id in ["rune_engraver", "darkmoon_archer", "field_medic", "moon_hawk"]:
		_place(main.back_row, id, 52 + main.back_row.get_squad_count())
	_place(main.back_row, "ember_squire", 210100, false, false)
	for id in ["phalanx_officer", "shieldwall_private", "swordshield_master"]:
		_place(main.front_row, id, 77 + main.front_row.get_squad_count())
	for id in ["phalanx_officer", "armorsmith", "starmoon_leopard"]:
		_place(main.enemy_front_row, id, 100 + main.enemy_front_row.get_squad_count(), true)
	for id in ["shieldwall_private", "darkmoon_judge", "moon_hawk", "forest_hollow_archer", "forest_chief"]:
		_place(main.enemy_back_row, id, 80 + main.enemy_back_row.get_squad_count(), true, false)


func _run() -> void:
	create_timer(30.0).timeout.connect(func(): push_error("首轮战斗超时"); quit(2))
	root.content_scale_size = Vector2i(1280, 720)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	var latest := OS.get_cmdline_user_args().has("latest")
	var melee := Catalog.Melee.TIDE if latest or OS.get_cmdline_user_args().has("tide") else 0
	var diagonal := OS.get_cmdline_user_args().has("diagonal")
	for key: StringName in [&"rush", &"water_spread"]:
		Catalog.set_live(key, Catalog.default_style(key) if latest else 0)
	Catalog.set_live(&"melee_attack", melee)
	main = Main.instantiate()
	main.short_maze_enabled = false
	main.run_save_path = OS.get_temp_dir().path_join("hand-drawn-battle-%d.json" % OS.get_process_id())
	# 只在临时实例跳过符文教学。保留伤害提示、闪白和屏幕震动。
	for pattern in [RunePatternResult.PatternType.CHAOS, RunePatternResult.PatternType.PAIR, RunePatternResult.PatternType.THREE_OF_A_KIND]:
		var key := TaskCatalog.rune_teaching_key(pattern)
		main.profile_progress.record_hint_read(key, TaskCatalog.teaching_hint(key), {"story": false, "teaching": true})
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	main.resource_board_state.initialize_level(&"level_000001", rng)
	root.add_child(main)
	while not main.startup_complete: await process_frame
	await process_frame
	for row: BattlefieldRow in [main.front_row, main.back_row, main.enemy_front_row, main.enemy_back_row]:
		row.clear_squads()
	main.resource_board_state.clear_level_resources()
	if diagonal:
		_place_diagonal()
	else:
		_place(main.back_row, "heavy_knight", 52) # 正常抽到三枚水符文
		_place(main.enemy_back_row, "rune_engraver", 50, true)
		_place(main.enemy_back_row, "anvil_margaret", 350, true)
		_place(main.enemy_back_row, "rune_engraver", 88, true)
	main.set_world_view(main.WorldView.BATTLEFIELDS, false)
	main.set_battle_speed(0)
	for i in 30: await process_frame
	var battle: BattleController = main.battle_controller
	battle.effect_resolved.connect(func(event: BattleEffectEvent): hits.append(event))
	if not main.start_battle(SEED, true):
		push_error("主场景未能开始战斗")
		quit(1)
		return
	var end_time := DIAGONAL_SECONDS if diagonal else SECONDS
	while battle.elapsed_seconds < end_time:
		await process_frame
		for node: Node in main.battle_effect_layer.get_children():
			if not (node is Flight or node is Keyword) or not node.is_visible_in_tree(): continue
			if node.style != Catalog.selected(node.key): continue
			if node is Flight and node.tide != null and not node.tide.is_visible_in_tree(): continue
			if node is Flight and node.key == &"melee_attack" and not seen.has(node.get_instance_id()):
				print("近战卡心距离 ", snappedf(node.points[0].distance_to(node.points[-1]), 0.1))
			seen[node.get_instance_id()] = node.key
	var kinds := seen.values()
	var complete := kinds.count(&"melee_attack") == 1 and _check_hits(battle, diagonal)
	if not diagonal:
		complete = complete and kinds.count(&"rush") == 1 and kinds.count(&"water_spread") == 2
	print("后排斜击 " if diagonal else "后排直击 ", kinds, "，近战 ", Catalog.Melee.NAMES[melee], "，命中 ", hits.size(), " 次")
	if not complete: push_error("未观察到预期的后排对后排演出和命中")
	hits.clear()
	main.queue_free()
	await process_frame
	# 在固定帧率和无头模式下，战斗秒数可能快于音频线程。给它实际时间释放混音资源。
	OS.delay_msec(160)
	await process_frame
	quit(0 if complete else 1)


func _check_hits(battle: BattleController, diagonal: bool) -> bool:
	if hits.is_empty() or not hits[0].is_base_action or hits[0].target == null:
		return false
	if hits[0].source.row_key != &"player_back" or hits[0].target.row_key != &"enemy_back":
		return false
	if diagonal:
		return (hits.size() == 1 and hits[0].source.squad_data.get_effect_source().id == &"ember_squire"
			and hits[0].target.squad_data.get_effect_source().id == &"shieldwall_private")
	if hits.size() != 3 or hits[0].target != battle.enemy_states[1]:
		return false
	var neighbors := [battle.enemy_states[0], battle.enemy_states[2]]
	for hit: BattleEffectEvent in hits.slice(1):
		if (hit.visual_kind != &"water_spread" or hit.anchor != hits[0].target
			or hit.group_id != hits[0].group_id or not is_equal_approx(hit.timestamp, hits[1].timestamp)):
			return false
		neighbors.erase(hit.target)
	return neighbors.is_empty()
