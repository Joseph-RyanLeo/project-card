extends SceneTree

const Run = preload("res://scripts/data/short_maze_run_state.gd")
const Catalog = preload("res://scripts/flow/enemy_lineup_catalog.gd")
const Builder = preload("res://scripts/flow/enemy_encounter_builder.gd")
const Monitor = preload("res://scripts/ui/arcade_monitor.gd")
const Shell = preload("res://scenes/StartMenu.tscn")

var checks := 0
var failures := 0
var battles := 0
var registry := Builder.load_card_definitions()
var cards: Array[CardData] = []


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + description)


func _run() -> void:
	var forest_count := 0
	var tutorial_mines := 0
	for i: int in 10000:
		if Run.roll_first_floor(i, false) == Run.FOREST: forest_count += 1
		if Run.roll_first_floor(i, true) == Run.MINE: tutorial_mines += 1
	check(forest_count == 5000 and tutorial_mines == 10000, "连续一万个种子普通局等分、教程固定矿脉")
	cards.assign(registry.values())
	var shell: GameDisplay = Shell.instantiate()
	var slots := shell.run_slots
	slots.directory = "/private/tmp/maze-packs-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(slots.directory)
	root.add_child(shell)
	await process_frame
	check(await shell.start_slot(2), "进入教程档大厅")
	shell._slot_progress_panel.next_run_seed = 47008
	var tasks: Array[String] = ["tutorial", ""]
	check(await shell.start_new_slot_run(false, tasks), "启动正式教程")
	var tutorial: ShortMazeController = shell.main_screen.maze_controller
	check(tutorial.run.current_pack() == Run.MINE and tutorial.run.route_days == 4 and slots.preview_slot(2).pack == Run.MINE, "偶数种子的教程固定矿脉")
	for day: int in range(1, 5):
		var choices := Catalog.base_paths(tutorial.content, day, true, tutorial.run.current_pack())
		check(choices.size() == 3 and choices.all(func(path: Dictionary): return path.tutorial), "教程原定敌阵 %d" % day)
	shell.return_to_start_menu()
	await process_frame
	check(await shell.start_slot(0), "进入独立档大厅")
	var hub: Control = shell._slot_progress_panel
	hub.next_run_seed = 47008
	hub.refresh_tasks()
	check(hub.monitor._screen_material.get_shader_parameter("picture") == Monitor.MINE, "教程大厅固定矿脉")
	check(shell.slot_progress.complete_tutorial(), "建立非教程档")
	hub.refresh_tasks()
	check(hub.monitor._screen_material.get_shader_parameter("picture") == Monitor.STAGE_PICTURES[Run.FOREST], "非教程大厅预览森林")
	check(await shell.start_new_slot_run(), "大厅开局")
	var main := shell.main_screen
	var maze: ShortMazeController = main.maze_controller
	check(maze.run.current_pack() == Run.FOREST and maze.choose_talent("sentry_guard"), "开局沿用大厅预览")
	check(maze.run.paths.size() == 3 and maze.run.paths[0].path_id == "so_close" and maze._event_description(maze.run.paths[0]).contains("林间"), "森林首日保留一步之遥")
	var mine_key := Catalog.level_key(1, false, Run.MINE)
	var forest_key := Catalog.level_key(1, false, Run.FOREST)
	check(mine_key == "maze_1" and mine_key != forest_key, "同日的两个地图分别存取阵容")
	var forest_lineups := []
	for path: Dictionary in Catalog.base_paths(maze.content, 1, false, Run.FOREST):
		forest_lineups.append(Catalog.lineup_from_path(path, path.hint))
	var published := maze._named_lineup_levels.duplicate(true)
	maze._named_lineup_levels[forest_key] = forest_lineups
	var named := maze._named_battle_choices(1, false)
	check(named.size() == 3 and named.all(func(path: Dictionary): return maze._valid_saved_named_battle(path, 1, 3, false, Run.FOREST) and not maze._valid_saved_named_battle(path, 1, 3, false, Run.MINE)), "森林发布阵容与矿脉存档隔离")
	maze._named_lineup_levels = published
	maze.run.route_days = 16
	maze.run.round_index = 3
	maze.run.step = Run.Step.CHOOSING
	for day: int in range(1, 17):
		maze.run.day = day
		if day > 1: maze.run.battle_results.append({"day": day - 1, "won": true, "ending": ""})
		maze.run.paths.clear()
		maze._generate_paths()
		var pack := Run.FOREST if day <= 8 else Run.TOMB
		check(maze.run.current_pack() == pack and maze.run.paths.size() == 3, "第%d天关卡与三路" % day)
		var key := Catalog.level_key(day, false, pack)
		if published.has(key):
			check(maze.run.paths.all(func(route: Dictionary): return route.has("lineup_id")), "正式配置进入第%d天三条路线" % day)
			var rng_state := maze.run.rng.state
			var pool := maze._named_battle_choices(day, false)
			maze.run.rng.state = rng_state
			check(pool.size() == published[key].size(), "第%d天发布阵容全部可构建" % day)
		var snapshot: Dictionary = JSON.parse_string(JSON.stringify(maze.capture_state()))
		check(maze.validate_state(snapshot), "第%d天路径通过存档校验" % day)
		if day in [1, 9]:
			var index := 0 if day == 1 else 1
			check(main.save_run_to_path(slots.get_slot_path(index)) == OK, "写入正式存档")
			check(slots.preview_slot(index).get("pack") == pack, "第%d天选档预览" % day)
			check(main.load_run_from_path(slots.get_slot_path(index)), "正式读档第%d天" % day)
			check(maze.run.current_pack() == pack and maze.run.paths == snapshot.run.paths, "重新载入不重抽第%d天路线和种子" % day)
			snapshot.run.erase("first_floor_pack")
			if day == 1:
				check(not maze.validate_state(snapshot), "旧矿脉档不能注入森林路径")
				snapshot.run.paths = Catalog.base_paths(maze.content, day, false)
				for path: Dictionary in snapshot.run.paths: path.battle_seed = 17
			else:
				for path: Dictionary in snapshot.run.paths:
					for definition: Dictionary in maze.content.enemies:
						if definition.path_id == path.path_id:
							path.merge(definition.previous_formations[0], true)
							path.erase("spells")
			check(maze.validate_state(JSON.parse_string(JSON.stringify(snapshot))), "兼容旧档第%d天已发出的路径" % day)
			snapshot.run.first_floor_pack = Run.TOMB
			check(not maze.validate_state(snapshot), "拒绝错误的第一层")
		for path: Dictionary in maze.run.paths:
			_duel(path, pack, maze)
	shell.start_menu.refresh()
	for index: int in 2:
		var pack := Run.FOREST if index == 0 else Run.TOMB
		var picture: Texture2D = shell.start_menu._machines[index]._screen_material.get_shader_parameter("picture")
		check(picture == Monitor.STAGE_PICTURES[pack] and picture.get_size() == Vector2(488, 273), "存档机绑定对应原图 " + pack)
	check(battles == 48, "全部新阵容可完成战斗")
	for index: int in 3: slots.delete_slot(index)
	shell.free()
	print("关卡卡包：%d 项检查，%d 场结算，%d 失败" % [checks, battles, failures])
	quit(1 if failures else 0)


func _duel(path: Dictionary, pack: String, maze: ShortMazeController) -> void:
	var builder := Builder.new()
	var encounter := builder.restore(builder.build(path, registry, maze._enemy_revealed_count(), maze._enemy_emblem_count()), registry)
	check(not encounter.is_empty(), path.path_id + " 构建阵容")
	if encounter.is_empty(): return
	check(encounter.owned.all(func(card: OwnedCard): return card.card_data.pack_id == pack), path.path_id + " 仅取本层卡牌")
	var enemy: Array[Dictionary] = []
	for row: StringName in [&"enemy_front", &"enemy_back"]:
		for index: int in encounter.rows[row].size():
			enemy.append({"squad_data": encounter.rows[row][index], "row_key": row, "formation_index": index})
	var player: Array[Dictionary] = []
	for index: int in 5:
		var card := OwnedCard.new()
		card.initialize(registry[&"militia"], StringName("probe_%d" % index), index)
		card.apply_permanent_growth(OwnedCard.STAT_MAX_HEALTH, 100)
		card.apply_permanent_growth(OwnedCard.STAT_BASE_VALUE, 8)
		player.append({"squad_data": SquadData.from_owned_card(card), "row_key": &"player_front", "formation_index": index})
	var battle := BattleController.new()
	root.add_child(battle)
	battle.use_projectile_timing = true
	battle.start_battle(player, enemy, int(path.battle_seed), false, &"", [], encounter.spells, [], [], cards)
	for step: int in 5000:
		if battle.current_result != BattleController.Result.NONE or not battle.resolve_next_batch(): break
	if battle.current_result != BattleController.Result.NONE: battles += 1
	check(battle.current_result != BattleController.Result.NONE, path.path_id + " 真实战斗结算")
	if maze.run.day == 16:
		check(encounter.spells.any(func(card: OwnedCard): return card.card_data.id == &"styx_sacrifice") and battle.enemy_states.any(func(s: BattleSquadState): return s.get_effect_source().id == &"styx_ashmar"), path.path_id + " 献祭开棺")
	battle.clear_battle()
	battle.free()
