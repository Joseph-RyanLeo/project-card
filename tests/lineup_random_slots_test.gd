extends "res://tests/enemy_lineup_editor_test.gd"

const Markers = Builder.Markers


func _run() -> void:
	create_timer(30).timeout.connect(func(): push_error("随机编队测试超时"); quit(1))
	root.size = Vector2i(1280, 720)
	var prefix := "/private/tmp/lineup-random-%d" % OS.get_process_id()
	var editor := LineupEditor.new()
	editor.draft_path = prefix + "-draft.json"
	editor.export_path = prefix + "-export.json"
	root.add_child(editor)
	var desk := editor.workspace
	var table := desk.table
	for tier: int in 5:
		table.toggle_rarity_filter(tier)
		var visible: Array = table.get_filtered_collection_cards()
		check(visible[0].id == Markers.MINIONS[tier] and visible[0].rarity == tier, "第%d档筛选置顶对应问号卡" % (tier + 1))
	table.toggle_rarity_filter(4)
	editor._select_region(1)
	editor._duplicate_lineup(true)
	await create_timer(0.4).timeout
	await _capture_screen("questions")
	var owner := _place(editor, Markers.MINIONS[2], table.enemy_front_row)
	owner.apply_permanent_growth(OwnedCard.STAT_BONUS_ARMOR, 7)
	var other := _place(editor, Markers.MINIONS[2], table.enemy_back_row)
	var stock: Array = table.emblem_library.get_inventory_state()
	var sticker_ids := Markers.EMBLEMS.keys() + [Markers.WOUND]
	for i: int in 6:
		check(stock[i].get("emblem_id", stock[i].get("wound_id")) == sticker_ids[i], "工具箱置顶 %s" % sticker_ids[i])
	for card: OwnedCard in [owner, other]:
		var row: BattlefieldRow = table.enemy_front_row if card == owner else table.enemy_back_row
		var view := row.get_squads()[0].get_primary_card_view()
		view.inspection_requested.emit(view, view.card_data, card)
		for slot: int in 3:
			var state: Dictionary = stock[slot + (0 if card == owner else 3)]
			var wound: bool = state.has("wound_id")
			var kind := CardSlotLayout.Kind.WOUND if wound else CardSlotLayout.Kind.EMBLEM
			var target: Rect2 = table._get_status_slot_rect(0 if wound else slot, kind)
			var drag := {"kind": &"emblem_library", "definition": table.emblem_library.get_item_display_definition(state), "emblem_id": state.get("emblem_id"), "wound_id": state.get("wound_id")}
			check(table._drop_emblem_on_inspection_card(table._inspection_card_view, target.get_center(), drag), "检视贴入随机标记 %d" % slot)
		if card == owner:
			await create_timer(0.35).timeout
			table._toggle_inspection_library()
			await create_timer(0.35).timeout
			await _capture_screen("random-stickers")
		table._close_card_inspection(true)
	await process_frame
	check(editor._save_draft(), "保存未揭晓的随从与贴纸")
	var source := editor._working.duplicate(true)
	var fresh := Builder.load_card_definitions()
	var result: Dictionary = editor._prepare(source)
	check(not result.has("error"), "可按森林同档生成试打阵容")
	if result.has("error"):
		print(result)
		quit(1)
		return
	var expected: OwnedCard = result.formation[0].squad_data.get_action_source_instance()
	var choices := {}
	var rarities := {}
	for emblem: Dictionary in EmblemLibraryData.get_definitions():
		if emblem.get("target") != "rune": rarities[emblem.id] = emblem.rarity
	for seed_value: int in 16:
		var path := Catalog.path_for(source, 1, false, ShortMazeRunState.FOREST)
		path.battle_seed = seed_value
		var builder := Builder.new()
		var snapshot := builder.build(path, fresh, 0)
		check(not snapshot.is_empty() and snapshot == builder.build(path, fresh, 0), "固定种子 %d 复现正式结果" % seed_value)
		var restored := builder.restore(snapshot, fresh)
		var a: OwnedCard = restored.rows.enemy_front[0].get_action_source_instance()
		var b: OwnedCard = restored.rows.enemy_back[0].get_action_source_instance()
		choices[a.card_data.id] = true
		check(a.card_data.pack_id == &"spirit_stained_forest" and b.card_data.pack_id == a.card_data.pack_id and a.card_data.rarity == 2 and b.card_data.rarity == 2 and a.instance_id != b.instance_id and a.get_permanent_growth(OwnedCard.STAT_BONUS_ARMOR) == 7, "同包同级独立实例保留绿字")
		check(rarities[a.emblem_slots[0].emblem_id] == 0 and rarities[a.emblem_slots[1].emblem_id] == 1 and rarities[a.emblem_slots[2].emblem_id] == 2 and rarities[b.emblem_slots[0].emblem_id] == 4 and rarities.has(b.emblem_slots[1].emblem_id), "纹章按档位随机且不含元素贴纸")
		check(EmblemLibraryData.get_wound_definitions().any(func(d: Dictionary): return d.id == b.wound_slots[0].wound_id), "随机伤势落入伤势池")
	check(choices.size() > 1 and source == editor._working and not fresh.has(Markers.MINIONS[2]), "不同种子变化且不会污染草稿或正式卡池")
	for pack: String in [ShortMazeRunState.MINE, ShortMazeRunState.TOMB]:
		var path := Catalog.path_for(source, 9 if pack == ShortMazeRunState.TOMB else 1, false, pack)
		path.battle_seed = 57
		var snapshot := Builder.new().build(path, fresh, 0)
		check(snapshot.collection.cards.all(func(card: Dictionary): return fresh[card.card_id].pack_id == pack and fresh[card.card_id].rarity == 2), "改用 %s 卡包仍严格匹配品级" % pack)
	desk.toggle_view()
	_place(editor, &"ember_squire", table.front_row)
	check(editor._start_trial(false), "用占位阵容试打")
	var actual: OwnedCard = table.battle_controller.enemy_states[0].squad_data.get_action_source_instance()
	check(actual.card_data.id == expected.card_data.id and actual.emblem_slots == expected.emblem_slots, "战斗与指标使用相同抽取结果")
	editor._return_to_formation()
	check(table.enemy_front_row.get_squads()[0].get_squad_data().get_action_source_instance().card_data.id == Markers.MINIONS[2], "返回编辑恢复问号")
	desk.toggle_view()
	editor._sessions.clear()
	editor._select_region(1)
	editor._select_lineup(3)
	check(table.enemy_front_row.get_squads()[0].get_squad_data().get_action_source_instance().emblem_slots[0].emblem_id == sticker_ids[0], "重开草稿仍为随机贴纸")
	for i: int in 17: editor._duplicate_lineup()
	check(editor._lineups.size() == 20 and editor._status.text.contains("20"), "能建20套并阻止第21套")
	check(editor._save_draft() and Catalog.read_document(editor.draft_path).levels.forest_1.size() == 20, "保存20套草稿")
	editor._export_level()
	var exported := Catalog.read_document(editor.export_path)
	check(exported.levels.forest_1.size() == 20, "导出20套")
	editor._select_region(0)
	editor._duplicate_lineup(true)
	_place(editor, Markers.MINIONS[4], table.enemy_front_row)
	check(editor._save_draft(), "无同级候选也可保留草稿")
	editor._export_level()
	check(editor._status.text.contains("扭曲矿脉") and editor._status.text.contains("V级") and Catalog.read_document(editor.export_path) == exported, "无候选时提示并拒绝发布")
	editor._select_region(2)
	editor._duplicate_lineup(true)
	var fixed := _place(editor, &"ember_squire", table.enemy_front_row)
	fixed.set_wound_slot(0, desk._make_sticker_state({"id": Markers.WOUND, "status_kind": "wound"}, "test_wound"))
	_place(editor, Markers.MINIONS[3], table.enemy_back_row)
	editor._capture_changes()
	var tomb := editor._prepare(editor._working)
	var revealed: OwnedCard = tomb.formation[1].squad_data.get_action_source_instance()
	check(revealed.card_data.pack_id == &"styx_tomb" and revealed.card_data.rarity == 3 and not revealed.card_data.is_derived, "冥河墓穴 IV 级问号排除战斗衍生物")
	var normal: OwnedCard = tomb.formation[0].squad_data.get_action_source_instance()
	check(normal.card_data.id == fixed.card_data.id and normal.wound_slots[0].wound_id != Markers.WOUND, "固定随从也可以独立使用随机伤势")
	await process_frame
	editor.free()
	await _published_encounter(exported.levels, prefix + "-run.json")
	for ending: String in ["-draft.json", "-export.json", "-run.json", "-run.json.bak"]:
		if FileAccess.file_exists(prefix + ending): DirAccess.remove_absolute(prefix + ending)
	print("随机编队专项：%d 项，%d 失败" % [assertions, failures])
	quit(1 if failures else 0)


func _place(editor: LineupEditor, id: StringName, row: BattlefieldRow) -> OwnedCard:
	var card := _first_template(editor.workspace, id)
	var drag := {"kind": &"card", "source_type": &"collection", "card_data": card.get_battlefield_card(), "owned_card": card}
	check(editor.workspace.table._transfer_card(drag, &"board", row, 0), "放入 %s" % id)
	return card


func _published_encounter(levels: Dictionary, save_path: String) -> void:
	var main: Control = MainScene.instantiate()
	main.short_maze_enabled = true
	main.run_save_path = save_path
	root.add_child(main)
	await process_frame
	var maze: ShortMazeController = main.maze_controller
	maze.new_run(47008)
	maze.choose_talent("sentry_guard")
	maze._named_lineup_levels = levels
	maze.run.round_index = 3
	maze.run.step = ShortMazeRunState.Step.CHOOSING
	maze.run.paths.clear()
	maze._generate_paths()
	check(maze.run.paths.size() == 3, "20套正式候选仍只发三路")
	var paths := maze.run.paths.filter(func(p: Dictionary): return p.has("visual"))
	check(not paths.is_empty(), "抽中可视化随机阵容")
	if not paths.is_empty():
		check(maze.select_path(paths[0].path_id), "正式选择森林随机阵容")
		var snapshot: Dictionary = maze.run.selected_path.encounter_state
		check(not JSON.stringify(snapshot).contains("lineup_random_") and not JSON.stringify(snapshot).contains("随机纹章") and not JSON.stringify(snapshot).contains("随机伤势"), "正式遭遇所有问号均已揭晓")
		check(main.load_run_from_path(save_path) and JSON.parse_string(JSON.stringify(snapshot)) == JSON.parse_string(JSON.stringify(maze.run.selected_path.encounter_state)), "重读关卡不重抽随从或贴纸")
	main.free()
