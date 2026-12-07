extends SceneTree

const Catalog = preload("res://scripts/flow/enemy_lineup_catalog.gd")
const Builder = preload("res://scripts/flow/enemy_encounter_builder.gd")
const Dragon = preload("res://scripts/battle/crystal_dragon_runtime.gd")

var failures := 0
var assertions := 0
var registry: Dictionary
var encounter: Dictionary
var battle: BattleController
var effects: Array[BattleEffectEvent] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	registry = Builder.load_card_definitions()
	var paths := Catalog.base_paths(Catalog.load_base_content(), 8, false)
	check(paths.size() == 3, "1-8 保留三条战斗路径")
	var shared_art: Texture2D = registry[Dragon.HEAD].art_texture
	check(shared_art != null and shared_art.get_size() == Vector2(200, 150)
		and registry[Dragon.BODY].art_texture == shared_art and registry[Dragon.TAIL].art_texture == shared_art,
		"三张卡引用同一张原尺寸立绘")
	for path: Dictionary in paths:
		check(path.front.size() == 7 and path.back.size() == 7 and path.spells == [String(Dragon.SPELL)], "每条路径都使用满编地龙和同一张法术")
		check(path.previous_formations.any(func(old: Dictionary) -> bool: return old.has("spells") and not old.spells.is_empty()), "旧版矿脉阵容仍可恢复")
		path.battle_seed = 1234
		var builder := Builder.new()
		encounter = builder.restore(builder.build(path, registry, 1, 3), registry)
		check(not encounter.is_empty(), "正式遭遇可生成并通过存档解码")
	if encounter.is_empty():
		quit(1)
		return
	test_formation_and_swaps()
	test_natural_action()
	test_body_and_tail_deaths()
	test_last_body_and_fatigue()
	battle.clear_battle()
	battle.free()
	await test_main_encounter()
	await test_lineup_trial()
	print("碎晶地龙：%d 条断言，%d 失败" % [assertions, failures])
	quit(1 if failures else 0)


func test_formation_and_swaps() -> void:
	start()
	var dragon := battle.crystal_dragon
	check(dragon.parts.size() == 14 and dragon.head.get_max_health() == 55 and dragon.head.current_armor == 5.0, "满编地龙，头部装备提供生命与护甲")
	check(encounter.spells[0].card_data.get_spell_type_name() == "元素", "法术为元素类型")
	check(dragon.parts.all(func(part: BattleSquadState) -> bool:
		var owned := part.squad_data.get_effect_source_instance()
		return owned.rune_revealed.size() == 3 and not owned.rune_revealed.has(true) and owned.emblem_slots.all(func(slot: Dictionary) -> bool: return slot.is_empty())
	), "十四张卡都有三个未刮符文，开场无随机纹章")
	check(dragon.tail.is_sleeping(0.0) and not dragon.tail.is_sleeping(60.0), "初始尾部休眠60秒")
	dragon.tail.apply_sleep(BattleSquadState.INITIAL_CONTENT_SLEEP_SOURCE, 60.0)
	var head_row := dragon.head.row_key
	var tail_row := dragon.tail.row_key
	var body := part_at(&"enemy_front", 0)
	var other := part_at(&"enemy_back", 0)
	check(battle.silvermoon.swap(body, other), "从正式双目标换位入口触发首尾互换")
	check(dragon.head.row_key == tail_row and dragon.tail.row_key == head_row and dragon.direction == 1, "交换首尾并反转后续移动方向")
	check(body.formation_index == 0 and body.row_key == &"enemy_front" and other.row_key == &"enemy_back", "原换位双方保持原位")
	check(effects.filter(func(event: BattleEffectEvent) -> bool: return event.log_qualifier == "碎晶地龙之尾换排").size() == 2, "尾部休眠中换排仍各攻击一个敌方随从")
	check(battle.silvermoon.swap_other_row(body) and dragon.head.row_key == head_row and dragon.direction == -1, "从单目标跨排换位入口再反转一次")
	var head_only: Array[BattleSquadState] = [dragon.head]
	check(battle.choose_base_target(battle.player_states[0], head_only, CardData.ActionType.RANGED) == null, "普通攻击不能以龙头为主目标")
	check(battle.choose_base_target(body, head_only, CardData.ActionType.DEFENSE) == null, "友军普通防御也不能以龙头为主目标")
	var secondary := battle.twisted_vein.make_event(battle.player_states[0], dragon.head, 1.0, CardData.ActionType.RANGED, false, "专项副伤")
	battle._apply_effect_event(secondary)
	check(dragon.head.current_armor == 4.0, "副伤可以命中龙头")


func test_natural_action() -> void:
	start(true)
	var dragon := battle.crystal_dragon
	var head_row := dragon.head.row_key
	var head_index := dragon.head.formation_index
	var tail_row := dragon.tail.row_key
	var tail_index := dragon.tail.formation_index
	battle.advance_time(8.0)
	check(dragon.head.row_key == head_row and dragon.head.formation_index == head_index, "龙头发射时仍在原位")
	battle.advance_time(2.0)
	check(dragon.head.row_key == tail_row and dragon.head.formation_index == tail_index
		and count_in(&"enemy_front") == 7 and count_in(&"enemy_back") == 7, "首发弹道结算后走向龙尾原槽，全阵仍是7＋7")
	check(effects.any(func(event: BattleEffectEvent) -> bool: return event.log_qualifier == "碎晶地龙之躯移动"), "真实弹道流程结算了休眠躯干的移动远程攻击")

	start(true, true)
	dragon = battle.crystal_dragon
	battle.advance_time(10.0)
	check(dragon.direction == 1 and dragon.head.row_key == &"enemy_back" and dragon.head.formation_index == 0,
		"镜像阵容从左端跨排走向龙尾，开场方向由摆位决定")


func test_body_and_tail_deaths() -> void:
	start()
	var dragon := battle.crystal_dragon
	part_at(&"enemy_front", 0).current_health = 0.0
	part_at(&"enemy_front", 3).current_health = 0.0
	battle._finalize_batch()
	check(spell_releases() == 2 and resource_count() == 4, "两节躯干各触发一次条件法术和一次地龙之核遗愿")
	check(not battle.get_spell_display_states(BattleSquadState.Side.ENEMY)[0].spent, "可重复触发的元素碎晶释放后继续待命")
	check(effects.any(func(event: BattleEffectEvent) -> bool: return event.log_qualifier == "碎晶地龙之躯移动"), "阵亡引发的重新居中也触发躯干伤害")
	var holes: Array[BattleSquadState] = dragon._occupied_slots()
	dragon.after_action(dragon.head)
	var moved: Array[BattleSquadState] = dragon._occupied_slots()
	check(holes.find(null) != moved.find(null), "空位随第一次旋转移动")
	for _step: int in 14:
		dragon.after_action(dragon.head)
		check(count_in(&"enemy_front") == 5 and count_in(&"enemy_back") == 7, "含空位旋转后仍是5＋7")
	check(not dragon.core_grants.has(battle.player_states[0]), "地龙之核只给佩戴方随从")

	start()
	dragon = battle.crystal_dragon
	var old_tail := dragon.tail
	# 老尾巴在环末端，先消灭紧邻的躯干，遗愿应跳过这个空位。
	part_at(&"enemy_back", 5).current_health = 0.0
	battle._finalize_batch()
	var successor := part_at(&"enemy_back", 4)
	successor.current_health = 2.0
	successor.current_armor = 0.0
	old_tail.current_health = 0.0
	battle._finalize_batch()
	check(not old_tail.alive and dragon.tail == successor and successor.get_effect_source().id == Dragon.TAIL, "尾部沿龙身跳过空位，原地转换第一节存活躯干")
	check(successor.current_health == 5.0 and successor.current_armor == 5.0 and successor.is_sleeping(battle.elapsed_seconds), "新尾以基础生命、护甲和休眠开始")
	check(successor.displayed_health == 5 and successor.displayed_armor == 5, "新尾卡面同步显示5生命和5护甲")
	check(spell_releases() == 1 and resource_count() == 3, "旧尾只触发地龙之核，转化本身不施法或触发遗愿")


func test_last_body_and_fatigue() -> void:
	start()
	var dragon := battle.crystal_dragon
	var last_body := part_at(&"enemy_back", 4)
	for part: BattleSquadState in dragon.parts:
		if part != dragon.head and part != last_body:
			part.current_health = 0.0
	battle._finalize_batch()
	check(battle.current_result == BattleController.Result.PLAYER_VICTORY and count_in(&"enemy_front") + count_in(&"enemy_back") == 0, "最后一节转为尾部时龙头消灭，全龙退场并直接判胜")
	check(last_body.get_effect_source().id == Dragon.TAIL, "最终退场的最后一节已变成尾部")
	check(resource_count() == 0 and spell_releases() == 0, "直接判胜时停止本批碎晶与遗愿")

	start(true)
	dragon = battle.crystal_dragon
	dragon.head.current_health = 1.0
	battle.fatigue_start_seconds = 0.0
	battle._next_fatigue_damage_seconds = 1.0
	battle.player_states[0].remaining_cooldown = 1.0
	battle.advance_time(1.1)
	check(battle.current_result == BattleController.Result.PLAYER_VICTORY and not dragon.tail.alive and not dragon.head.alive, "真实疲劳风暴击杀龙头并直接带走其余部位")
	check(resource_count() == 0 and spell_releases() == 0, "疲劳风暴击杀龙头不补触发遗愿和法术")


func test_main_encounter() -> void:
	var packed: PackedScene = load("res://scenes/Main.tscn")
	var main: Control = packed.instantiate()
	var save_path := "/private/tmp/project-card-dragon-main-%d.json" % OS.get_process_id()
	main.run_save_path = save_path
	main.short_maze_enabled = true
	root.add_child(main)
	await process_frame
	var maze: ShortMazeController = main.maze_controller
	maze.new_run(47007)
	maze.choose_talent("sentry_guard")
	maze.run.day = 8
	maze.run.route_days = 8
	maze.run.round_index = 3
	maze.run.step = ShortMazeRunState.Step.CHOOSING
	maze.run.paths.clear()
	for day: int in range(1, 8):
		maze.run.battle_results.append({"day": day, "won": true, "ending": ""})
	maze._generate_paths()
	check(maze.run.paths.size() == 3 and maze.run.paths.all(func(path: Dictionary) -> bool:
		return path.spells == [String(Dragon.SPELL)]
	), "实际主场景的1-8三条路径都发出地龙遭遇")
	var saved := maze.capture_state()
	check(maze.validate_state(saved), "正式校验接受新的1-8备选路径快照")
	var original := Catalog.read_document("res://data/demo2/short_maze_content.json")
	for path: Dictionary in saved.run.paths:
		for old: Dictionary in original.enemies:
			if old.path_id == path.path_id: path.merge(old, true)
	check(maze.validate_state(saved), "正式校验仍接受已发出的旧1-8备选路径")
	if not maze.run.paths.is_empty():
		var selected: bool = maze.select_path(maze.run.paths.front().path_id)
		check(selected and main.enemy_front_row.get_squad_count() == 7 and main.enemy_back_row.get_squad_count() == 7, "选择路径后主场景摆出完整的7＋7阵容")
		if selected:
			var player: OwnedCard = main.owned_card_collection.find_first_by_definition(registry[&"militia"])
			if player == null:
				player = main.owned_card_collection.get_cards().front()
			main.front_row.add_squad(SquadData.from_owned_card(player), 0)
			var started: bool = main.start_battle(8436, false)
			check(started, "正式战斗入口能启动1-8")
			if started:
				var controller: BattleController = main.battle_controller
				var dragon := controller.crystal_dragon
				var spell_states := controller.get_spell_display_states(BattleSquadState.Side.ENEMY)
				check(spell_states.size() == 1 and spell_states[0].spell.card_data.id == Dragon.SPELL, "实际开战后敌方条件法术栏显示元素碎晶")
				test_art_facing(main, controller)
				await process_frame
				await process_frame
				var head_slot := main._battle_state_slots[dragon.head] as BoardSlot
				check(head_slot.card_visual_layer.get_node_or_null("CrystalDragonMovement") != null, "正式战场移动也播放同一晶屑特效")
				controller.enemy_states[0].current_health = 0.0
				controller.enemy_states[3].current_health = 0.0
				controller._finalize_batch()
				dragon.after_action(dragon.head)
				for row: BattlefieldRow in [main.enemy_front_row, main.enemy_back_row]:
					var indices: Array[int] = []
					for slot: BoardSlot in row.get_squads():
						var state := main._battle_state_slots.find_key(slot) as BattleSquadState
						if state != null and state.alive: indices.append(state.formation_index)
					var ordered := indices.duplicate()
					ordered.sort()
					check(indices == ordered and indices.size() == (5 if row == main.enemy_front_row else 7), "有逻辑空位时实际卡面顺序仍对应5＋7")
	main.free()
	if FileAccess.file_exists(save_path): DirAccess.remove_absolute(save_path)


func test_art_facing(main: Control, controller: BattleController) -> void:
	var dragon := controller.crystal_dragon
	var head_slot := main._battle_state_slots[dragon.head] as BoardSlot
	var tail_slot := main._battle_state_slots[dragon.tail] as BoardSlot
	var front_slot := main._battle_state_slots[controller.enemy_states[2]] as BoardSlot
	var back_slot := main._battle_state_slots[controller.enemy_states[9]] as BoardSlot
	var head_view := head_slot.get_primary_card_view()
	var tail_view := tail_slot.get_primary_card_view()
	var front_view := front_slot.get_primary_card_view()
	var back_view := back_slot.get_primary_card_view()
	check(not head_view.art_texture.flip_h and not tail_view.art_texture.flip_h, "开战时头尾沿用配置桌上的原图朝向")
	var image_origin := back_view.art_texture.position
	var frame_position := front_view.card_frame.position
	var title_position := front_view.name_label.position
	dragon.after_action(dragon.head)
	check(front_view.art_texture.flip_h and not back_view.art_texture.flip_h, "龙身左移使用原图，右移使用镜像")
	check(not head_view.art_texture.flip_h, "龙头纯纵向换排保留上一次朝向")
	controller.silvermoon.swap_other_row(controller.enemy_states[2])
	check(not head_view.art_texture.flip_h and tail_view.art_texture.flip_h, "首尾发生横向换位时分别更新立绘朝向")
	dragon.after_action(dragon.head)
	check(not front_view.art_texture.flip_h and back_view.art_texture.flip_h, "反向旋转后同一节躯干切换镜像")
	var art := back_view.art_texture
	check(is_equal_approx(art.position.x + image_origin.x + art.size.x, back_view.art_panel.size.x)
		and art.position.y == image_origin.y, "镜像保持原裁切区域与纵向取景")
	check(front_view.card_frame.position == frame_position and front_view.name_label.position == title_position, "镜像不移动卡框和文字")


func test_lineup_trial() -> void:
	var scene := load("res://scenes/tools/BattleLab.tscn") as PackedScene
	var lab := scene.instantiate() as BattleLab
	root.add_child(lab)
	lab._open_lineup_editor()
	var editor := lab._lineup_editor
	editor._drafts.clear()
	editor._sessions.clear()
	editor.level_picker.select(7)
	editor._select_level(7)
	var table: Control = editor.workspace.table
	check(table.enemy_back_row.position.y < table.enemy_front_row.position.y
		and table.enemy_resource_tray.position.x < table.enemy_spell_preparation_tray.position.x,
		"配置桌按正式敌方视角排列，后排在上，资源左、法术右")
	editor._test_button.pressed.emit()
	var ally: OwnedCard
	for card: OwnedCard in editor.workspace._palette:
		if card.card_data.id != &"ember_squire": continue
		ally = card
		break
	ally.apply_permanent_growth(OwnedCard.STAT_BONUS_MAX_HEALTH, 900)
	table._transfer_card({"kind": &"card", "source_type": &"collection", "owned_card": ally, "card_data": ally.card_data}, &"board", table.front_row, 0)
	editor._start_trial(false)
	var controller: BattleController = table.battle_controller
	var dragon := controller.crystal_dragon
	check(editor.visible and dragon != null and dragon.parts.size() == 14, "从关卡编辑的试打按钮启动满编地龙")
	if dragon == null or dragon.head == null:
		lab.free()
		return
	await process_frame
	var head_slot := table._battle_state_slots[dragon.head] as BoardSlot
	var tail_slot := table._battle_state_slots[dragon.tail] as BoardSlot
	controller.advance_time(8.0)
	check(dragon.head.row_key == &"enemy_front" and dragon.head.formation_index == 6
		and head_slot.get_parent() == table.enemy_front_row.squad_row and head_slot.get_index() == 6, "试打首击发射时，龙头仍处于原位")
	controller.advance_time(2.0)
	await process_frame
	await process_frame
	check(dragon.head.row_key == &"enemy_back" and head_slot.get_parent() == table.enemy_back_row.squad_row
		and dragon.head.formation_index == 6 and head_slot.get_index() == 6, "试打首击结算后，龙头的逻辑槽和卡面一同跨到旧尾槽")
	check(dragon.tail.row_key == &"enemy_back" and dragon.tail.formation_index == 5 and tail_slot.get_index() == 5
		and table._battle_state_slots[dragon.head] == head_slot, "龙尾同步左移，龙头跨排保留原有卡位节点")
	check(head_slot.card_visual_layer.get_node_or_null("CrystalDragonMovement") != null
		and tail_slot.card_visual_layer.get_node_or_null("CrystalDragonMovement") != null, "龙头跨排和尾巴左移都播放晶屑特效")
	var body := controller.enemy_states[2]
	var body_slot := table._battle_state_slots[body] as BoardSlot
	body.current_health = 0.0
	controller.resolve_content_batch([])
	check(controller.player_resource_states.size() + controller.enemy_resource_states.size() == 2,
		"试打中一节躯干阵亡会实际生成法术和遗愿的两个碎晶")
	await create_timer(0.8).timeout
	check(not is_instance_valid(body_slot) or not body_slot.is_visible_in_tree(), "试打阵亡的躯干从战场腾位")
	var old_tail := dragon.tail
	old_tail.current_health = 0.0
	controller.resolve_content_batch([])
	await process_frame
	var new_tail_slot := table._battle_state_slots[dragon.tail] as BoardSlot
	check(dragon.tail != old_tail and new_tail_slot.get_primary_card_view().card_data.id == Dragon.TAIL,
		"试打换尾时，同一卡位刷成龙尾卡面")
	editor._return_to_formation()
	editor._start_trial(false)
	check(controller.crystal_dragon.parts.size() == 14 and controller.crystal_dragon.head.formation_index == 6,
		"重置同种子后复原 1-8 阵容与龙头位置")
	editor._return_to_formation()
	editor._select_level(7)
	var head_entry: Dictionary = editor._working.front.pop_back()
	editor._working.front.append(editor._working.back.pop_front())
	editor._working.back.append(head_entry)
	editor._load_table()
	check(table.enemy_back_row.get_squads().back().get_squad_data().get_effect_source().id == Dragon.HEAD,
		"将龙头配置在后排右端时，编辑桌实际显示在上排右端")
	editor._start_trial(false)
	var rear_head := controller.crystal_dragon.head
	var rear_slot := table._battle_state_slots[rear_head] as BoardSlot
	check(rear_slot.get_parent() == table.enemy_back_row.squad_row
		and rear_slot.get_index() == 6 and not rear_slot.get_primary_card_view().art_texture.flip_h,
		"后排右端的龙头进入试打时，排位及原画朝向与配置桌一致")
	check(controller.crystal_dragon.tail.row_key == &"enemy_back" and controller.crystal_dragon.tail.formation_index == 5,
		"复现截图中后排最右是龙头、左邻是龙尾的配置")
	controller.advance_time(10.0)
	check(rear_head.row_key == &"enemy_back" and rear_head.formation_index == 5
		and rear_slot.get_parent() == table.enemy_back_row.squad_row and rear_slot.get_index() == 5
		and not rear_slot.get_primary_card_view().art_texture.flip_h, "截图阵容中，首发命中后龙头沿后排向左走进龙尾原来的槽位")
	var rear_dragon := controller.crystal_dragon
	check(controller.silvermoon.swap_other_row(controller.enemy_states[2]) and rear_head.formation_index == 4,
		"截图阵容中任一躯干收到换位时，龙头换到龙尾所在槽位")
	rear_dragon.after_action(rear_head)
	check(rear_head.row_key == &"enemy_back" and rear_head.formation_index == 5
		and rear_slot.get_primary_card_view().art_texture.flip_h, "首尾换位后龙头向右走，卡画随之镜像")
	rear_head.current_health = 0.0
	controller.resolve_content_batch([])
	await create_timer(0.8).timeout
	check(editor.visible and editor._battle_status.text == "试打胜利" and not table.battle_result_panel.visible
		and table._last_battle_settlement_result.is_empty(), "击杀龙头后在同一战场显示胜利，跳过正式结算")
	editor._return_to_formation()
	check(table.enemy_back_row.get_squads().back().get_squad_data().get_effect_source().id == Dragon.HEAD,
		"胜利后返回布阵恢复阵亡的龙头与初始位置")
	lab.free()
	await process_frame


func start(timed: bool = false, mirror_formation: bool = false) -> void:
	if battle != null:
		battle.clear_battle()
		battle.free()
	effects.clear()
	battle = BattleController.new()
	root.add_child(battle)
	battle.use_projectile_timing = timed
	battle.effect_resolved.connect(func(event: BattleEffectEvent) -> void: effects.append(event))
	var enemy: Array[Dictionary] = []
	for row: StringName in [&"enemy_front", &"enemy_back"]:
		for index: int in encounter.rows[row].size():
			var slot := Dragon.ROW_SLOTS - 1 - index if mirror_formation else index
			enemy.append({"squad_data": encounter.rows[row][index], "row_key": row, "formation_index": slot})
	var player: Array[Dictionary] = []
	for index: int in 2:
		var owned := OwnedCard.new()
		owned.initialize(registry[&"militia"], StringName("test_player_%d" % index), index)
		owned.apply_permanent_growth(OwnedCard.STAT_MAX_HEALTH, 500)
		player.append({"squad_data": SquadData.from_owned_card(owned), "row_key": &"player_front", "formation_index": index, "base_cooldown_override": 99.0})
	var resource_catalog: Array[CardData] = []
	resource_catalog.assign(registry.values())
	battle.start_battle(player, enemy, 8436, false, &"crystal_dragon_test", [], encounter.spells, [], [], resource_catalog)


func count_in(row: StringName) -> int:
	return battle.enemy_states.filter(func(state: BattleSquadState) -> bool: return state.row_key == row and state.alive).size()


func part_at(row: StringName, index: int) -> BattleSquadState:
	for state: BattleSquadState in battle.enemy_states:
		if state.alive and state.current_health > 0.0 and state.row_key == row and state.formation_index == index:
			return state
	return null


func resource_count() -> int:
	return battle.player_resource_states.size() + battle.enemy_resource_states.size()


func spell_releases() -> int:
	var activations: Dictionary = battle._spell_activations_by_instance.get(encounter.spells[0].instance_id, {})
	return activations.size()


func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures += 1
		push_error(message)
