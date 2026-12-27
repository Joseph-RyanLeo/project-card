extends SceneTree

const Catalog = preload("res://scripts/flow/enemy_lineup_catalog.gd")
const Metrics = preload("res://scripts/tools/enemy_lineup_metrics.gd")
const LineupEditor = preload("res://scripts/tools/enemy_lineup_editor.gd")
const DisplayScene = preload("res://scenes/GameDisplay.tscn")
const LabScene = preload("res://scenes/tools/BattleLab.tscn")
const MainScene = preload("res://scenes/Main.tscn")
const Builder = preload("res://scripts/flow/enemy_encounter_builder.gd")
const DRAFT := "/private/tmp/project-card-lineup-editor-drafts.json"
const EXPORT := "/private/tmp/project-card-lineup-editor-export.json"
const SAVE := "/private/tmp/project-card-lineup-editor-run.json"

var failures := 0
var assertions := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	create_timer(28).timeout.connect(func(): push_error("阵容调试专项超时"); quit(1))
	for path: String in [DRAFT, EXPORT, SAVE, SAVE + ".bak"]: DirAccess.remove_absolute(path)
	root.size = Vector2i(1280, 720)
	await _repeat_cards()
	var levels := await _editor_workflow()
	await _test_lineup_trial_playback()
	await _real_encounter(levels)
	for path: String in [DRAFT, EXPORT, SAVE, SAVE + ".bak"]: DirAccess.remove_absolute(path)
	print("阵容调试专项：%d 项，%d 失败" % [assertions, failures])
	quit(1 if failures else 0)


func _repeat_cards() -> void:
	var draft := "/private/tmp/project-card-repeat-%d.json" % OS.get_process_id()
	var editor := LineupEditor.new()
	editor.draft_path = draft
	editor.export_path = draft + ".export"
	root.add_child(editor)
	editor._duplicate_lineup(true)
	var workspace := editor.workspace
	var table := workspace.table
	var ids := {}
	for row: BattlefieldRow in [table.enemy_front_row, table.enemy_back_row]:
		var member := _first_template(workspace, &"forest_chief")
		var drag := {"kind": &"card", "source_type": &"collection", "owned_card": member, "card_data": member.get_battlefield_card()}
		check(table._transfer_card(drag, &"board", row, 0), "从模板放入同名随从")
		var item := _first_template(workspace, &"forest_chief_amulet")
		check(table._equip_item_on_squad(row, {"source_type": &"collection", "owned_card": item, "drop_intent": {"operation": &"equip_item", "target_slot": row.get_squads()[0]}}), "两队装备同名护符")
		for instance: OwnedCard in [member, item]:
			ids[instance.instance_id] = true
	check(ids.size() == 4, "同名随从和同名装备都拥有独立实例")
	await _edit_minion_stats(table)
	var saved := editor._save_draft()
	check(saved, "重复卡草稿保存 " + editor._status.text)
	if saved:
		editor._export_level()
		var levels: Dictionary = Catalog.read_document(editor.export_path).get("levels", {})
		check(levels.has("maze_1"), "同名卡阵容可以导出")
		var prepared := editor._prepare(levels.maze_1[3])
		var metrics := Metrics.measure(prepared)
		check(metrics.health == 39 and metrics.armor == 11, "正式导出重建后耐久指标包含生命和护甲差额")
		await process_frame
		editor.free()
		editor = LineupEditor.new()
		editor.draft_path = draft
		root.add_child(editor)
		editor._select_lineup(3)
		workspace = editor.workspace
		table = workspace.table
		var loaded: SquadData = table.enemy_front_row.get_squads()[0].get_squad_data()
		check(loaded.get_preview_action_value() == 5 and loaded.get_effective_max_health() == 19 and loaded.get_effective_base_armor() == 6 and is_equal_approx(loaded.get_preview_action_interval(), BattleRules.get_action_interval(6, 1)), "重开草稿保留四项绿字")
		var another := _first_template(workspace, &"forest_chief")
		check(not ids.has(another.instance_id), "重开后新模板编号与已有随从不冲突")
		check(table._transfer_card({"kind": &"card", "source_type": &"collection", "owned_card": another, "card_data": another.get_battlefield_card()}, &"board", table.enemy_front_row, 1) and editor._save_draft(), "重开后继续添加第三张并保存")
		var reopened: Dictionary = Catalog.read_document(draft).levels.maze_1[3]
		var encounter: Dictionary = Builder.new().restore(reopened.visual.encounter, editor.registry)
		check(encounter.get("owned", []).size() == 5, "读回三名随从与两件装备")
		workspace.toggle_view()
		var ally := _first_template(workspace, &"ember_squire")
		table._transfer_card({"kind": &"card", "source_type": &"collection", "owned_card": ally, "card_data": ally.get_battlefield_card()}, &"board", table.front_row, 0)
		check(editor._start_trial(false), "读档后可用调整后的阵容试打")
		var state: BattleSquadState = table.battle_controller.enemy_states[0]
		check(state.get_zeal_layers() == 1 and is_equal_approx(state.get_action_interval(), loaded.get_preview_action_interval()) and state.current_armor == 6 and state.get_max_health() == 19, "实际试打采用调节后的热诚、护甲与生命")
		check(state.get_display_action_value() == 15, "试打攻击包含原始 4、手调 1 和酋长保护加成 10")
		editor._return_to_formation()
	await process_frame
	editor.free()
	for path: String in [draft, draft + ".export"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)


func _edit_minion_stats(table: Control) -> void:
	var slot: BoardSlot = table.enemy_front_row.get_squads()[0]
	var squad := slot.get_squad_data()
	var owned := squad.get_action_source_instance()
	var other: OwnedCard = table.enemy_back_row.get_squads()[0].get_squad_data().get_action_source_instance()
	var view := slot.get_primary_card_view()
	view.inspection_requested.emit(view, view.card_data, owned)
	await create_timer(0.32).timeout
	var panel := table._inspection_overlay.get_node_or_null("LineupStatToolbox") as PanelContainer
	check(panel != null and panel.is_visible_in_tree(), "布阵右键检视随从显示数值工具箱")
	if panel == null: return
	(panel.find_child("bonus_zeal_minus", true, false) as Button).pressed.emit()
	check(squad.get_preview_action_interval() > owned.card_data.cooldown_seconds, "减少热诚会延长冷却")
	(panel.find_child("ResetStats", true, false) as Button).pressed.emit()
	check(owned.permanent_growth.is_empty() and squad.get_effective_base_armor() == 5, "重置只移除本卡调整并保留装备")
	for key: String in ["bonus_value_plus", "bonus_armor_plus", "bonus_max_health_minus", "bonus_zeal_plus"]:
		var point := (panel.find_child(key, true, false) as Button).get_global_rect().get_center()
		_pointer_motion(point, point, false)
		_pointer_button(point, true)
		_pointer_button(point, false)
	await create_timer(CardView.STAT_CHANGE_SECONDS + 0.1).timeout
	var card: CardView = table._inspection_card_view
	check(card.value_label._stat_base_text == "4" and card.value_label._stat_delta_text == "1" and card.armor_label._stat_base_text == "0" and card.armor_label._stat_delta_text == "6", "攻击与护甲只改差额，装备加成继续叠加")
	check(card.health_label._stat_base_text == "20" and not card.health_label._stat_positive and card.health_label.text == "19" and card.cooldown_label._stat_color == RuneNumberDisplay.STAT_GAIN_COLOR, "生命减益与冷却加速实时反映在检视卡面")
	check(other.permanent_growth.is_empty() and owned.card_data.cooldown_seconds == 6.0, "同名随从及共享基础冷却不受影响")
	var stacked := SquadData.from_owned_card(owned)
	var right := _first_template(table.lineup_workspace, &"ember_squire")
	var member := right.get_battlefield_card()
	stacked.horizontal_cards.append(member)
	stacked.layer_cards.append(member)
	stacked.bind_owned_card(member, right)
	check(stacked.get_preview_action_value() == 5 and stacked.get_action_source_zeal() == 1 and stacked.get_effective_max_health() == right.card_data.max_health and stacked.get_effective_base_armor() == right.card_data.armor, "横叠左卡只贡献攻击和热诚")
	stacked.horizontal_cards.reverse()
	check(stacked.get_preview_action_value() == right.card_data.base_value and stacked.get_action_source_zeal() == 0 and stacked.get_effective_max_health() == 19 and stacked.get_effective_base_armor() == 1, "横叠右卡只贡献生命和护甲")
	await _capture_screen("stat-toolbox")
	table._toggle_inspection_library()
	await create_timer(0.3).timeout
	check(not panel.visible, "展开贴纸工具箱不会与调节面板重叠")
	table._close_card_inspection(true)


func _editor_workflow() -> Dictionary:
	var lab := LabScene.instantiate() as BattleLab
	root.add_child(lab)
	(lab.find_child("EncounterLineupsButton", true, false) as Button).pressed.emit()
	var editor := lab.find_child("EnemyLineupEditor", true, false) as LineupEditor
	check(editor != null and editor.visible and editor.lineup_picker.item_count >= 3, "战斗实验室入口加载本关正式阵容")
	if editor == null: return {}
	editor._drafts.clear()
	editor._sessions.clear()
	editor.draft_path = DRAFT
	editor.export_path = EXPORT
	editor._select_level(0)
	await create_timer(0.2).timeout
	check(editor._references.size() >= 3 and editor._metrics.text.contains("理论 DPS") and editor._metrics.text.contains("法术稀有度"), "实时面板展示正式关卡参考与各项指标")
	var before := Metrics.measure(editor._prepare(editor._working))
	editor._duplicate_lineup()
	editor.name_edit.text = "夹击编队"
	editor.name_edit.text_changed.emit("夹击编队")
	var workspace: Control = editor.workspace
	var table: Control = workspace.table
	check(not editor._management.visible and table.recent_bookmark_button.is_visible_in_tree(), "正常桌面仅显示蓝色书签，管理独立于收藏")
	table.recent_bookmark_button.pressed.emit()
	await create_timer(0.7).timeout
	check(editor._management.visible and table.get_displayed_collection_cards().is_empty(), "蓝签翻到阵容管理而非最近使用")
	var import_button := editor._management.find_child("ImportLineups", true, false) as Button
	check(import_button.is_visible_in_tree() and editor._management.get_global_rect().encloses(import_button.get_global_rect()), "导入按钮位于蓝签管理页内")
	var windows_path := "C:/Users/DevelopmentUser2026/AppData/Roaming/Godot/app_userdata/Project Card/enemy_lineups.json"
	editor._status.text = "已导出\n" + windows_path
	await process_frame
	await process_frame
	check(editor._status.get_content_height() <= editor._status.size.y and editor._status.get_content_width() <= editor._status.size.x and editor._management.get_global_rect().encloses(editor._status.get_global_rect()), "Windows 长路径在管理页内完整换行显示")
	await _capture_screen("blue")
	editor._status.text = ""
	table.recent_bookmark_button.pressed.emit()
	await create_timer(0.7).timeout
	var right_click := InputEventMouseButton.new()
	right_click.position = editor._summary.get_global_rect().get_center()
	right_click.button_index = MOUSE_BUTTON_RIGHT
	right_click.pressed = true
	root.push_input(right_click)
	right_click.pressed = false
	root.push_input(right_click)
	check(editor._detail.visible, "右键右下角指标板打开明细")
	editor._detail.hide()
	var variants: Array = workspace._palette.filter(func(owned: OwnedCard) -> bool: return owned.card_data.id == &"crystal_shell_beetle")
	check(variants.size() == 2 and variants[0].resolved_action_type != variants[1].resolved_action_type and variants.all(func(owned: OwnedCard) -> bool: return not owned.rune_revealed.has(true)), "每种合法行动有一张未刮开的收藏模板")
	var pack: StringName = variants[0].card_data.pack_id
	var picker: OptionButton = workspace.pack_picker
	var forest_options: Array[int] = []
	for index: int in range(1, picker.item_count):
		if picker.get_item_metadata(index) == pack:
			picker.item_selected.emit(index)
		if picker.get_item_metadata(index) == &"spirit_stained_forest":
			forest_options.append(index)
	check(not pack.is_empty() and workspace._pack == pack and table.get_filtered_collection_cards().all(func(card: CardData) -> bool: return card.pack_id == pack), "按所属卡包筛选收藏")
	check(forest_options.size() == 1, "阵容调试根据资源归属自动列出一项灵染之森")
	if forest_options.size() == 1:
		var index := forest_options[0]
		check(picker.get_item_text(index) == "灵染之森", "阵容调试使用卡包登记的中文名称")
		picker.select(index)
		picker.item_selected.emit(index)
		var expected := {}
		for card_id: StringName in workspace.registry:
			if String(card_id).begins_with("forest_"):
				expected[card_id] = true
		var shown := {}
		for definition: CardData in table.get_filtered_collection_cards():
			shown[definition.id] = true
		check(not expected.is_empty() and shown == expected, "选择灵染之森显示全包卡牌，且不夹带迷宫通用卡")
	picker.select(0)
	picker.item_selected.emit(0)
	var sticker_pages: Array = workspace._sticker_pages
	var categories := {"基础纹章": 0, "合成纹章": 1, "符文贴纸": 2, "伤势": 3}
	var category_order: Array = sticker_pages.map(func(page: Dictionary): return categories[page.title])
	var sorted_order := category_order.duplicate()
	sorted_order.sort()
	check(not sticker_pages.is_empty() and category_order == sorted_order and sticker_pages[0].title == "基础纹章", "贴纸目录按用途排序，分页由纸面初次可见范围决定")
	var fusion_ids := {}
	for recipe: Dictionary in EmblemFusionRecipes.RECIPES: fusion_ids[recipe.result] = true
	var shown_fusions := {}
	for page: Dictionary in sticker_pages:
		if page.title != "合成纹章": continue
		for definition: Dictionary in page.definitions: shown_fusions[definition.id] = true
	check(shown_fusions == fusion_ids, "所有合成产物完整集中在合成分类页")
	var shown_ids := {}
	for page_index: int in sticker_pages.size():
		workspace._set_sticker_page(page_index)
		var page_items: Array = table.emblem_library.get_inventory_state()
		var layout_valid: bool = page_items.size() == sticker_pages[page_index].definitions.size()
		var rectangles: Array[Rect2] = []
		for item: Dictionary in page_items:
			var id := String(item.get("emblem_id", item.get("wound_id", "")))
			shown_ids[id] = page_index
			var point: Array = item.paper_position
			var rectangle := Rect2(Vector2(float(point[0]), float(point[1])), EmblemStickerInventory.item_size(item))
			layout_valid = layout_valid and EmblemStickerInventory.PAPER_AREA.encloses(rectangle) and not rectangle.intersects(EmblemStickerInventory.SCRAPER_AREA)
			for previous: Rect2 in rectangles: layout_valid = layout_valid and not rectangle.intersects(previous)
			rectangles.append(rectangle)
		check(layout_valid, "第 %d 页全部贴纸在纸面内且初次展示不重叠" % (page_index + 1))
	check(shown_ids.size() == table.emblem_library.get_definitions().size() - 1 and Builder.RUNE_MARKERS.keys().all(func(id: String): return shown_ids.has(id) and sticker_pages[int(shown_ids[id])].title == "符文贴纸"), "目录保留全部开放项目，五种元素与混沌属于符文贴纸分类")
	var rune_page := int(shown_ids.get("火贴纸", -1))
	check(rune_page >= 0, "符文贴纸分类保留火贴纸")
	workspace._set_sticker_page(rune_page)
	var fire: Callable = func(item: Dictionary) -> bool: return item.get("emblem_id") == "火贴纸"
	var stock: Array = table.emblem_library.get_inventory_state().filter(fire)
	check(stock.size() == 1 and table.emblem_library.consume_returned(stock[0]), "使用纸面目录中的元素贴纸")
	await process_frame
	var restock: Array = table.emblem_library.get_inventory_state().filter(fire)
	check(restock.size() == 1 and not stock.is_empty() and restock[0].instance_id != stock[0].instance_id and restock[0].paper_position == stock[0].paper_position, "消耗后在原纸面位置补充同类贴纸的新实例")
	workspace._set_sticker_page(0)
	table._open_toolbox_inspection()
	await create_timer(table.TOOLBOX_OPEN_SECONDS + 0.05).timeout
	check(workspace._sticker_page_button.is_visible_in_tree() and workspace._sticker_page_button.text == "基础纹章 1/%d" % sticker_pages.size(), "展开贴纸页显示分类与实际页数")
	workspace._sticker_next.pressed.emit()
	check(workspace._sticker_page_button.text == "%s 2/%d" % [sticker_pages[1].title, sticker_pages.size()], "翻页按钮显示下一页分类与实际页数")
	await _capture_screen("sticker-pages")
	table._close_toolbox_inspection(false)
	var member: OwnedCard = variants.front()
	var drops := {"kind": &"card", "source_type": &"collection", "card_data": member.card_data, "owned_card": member}
	check(table._transfer_card(drops, &"board", table.enemy_front_row, 0), "用正式收藏到前排的摆放入口布置新小队")
	check(workspace._palette.any(func(owned: OwnedCard) -> bool: return owned != member and owned.card_data == member.card_data and owned.resolved_action_type == member.resolved_action_type), "用掉模板后补发同行动的无限副本")
	var spell := _first_template(workspace, &"side_by_side")
	check(table._on_spell_preparation_drop_requested({"owned_card": spell}, 0), "用正式法术栏入口加入法术")
	var spell_template := _first_template(workspace, &"side_by_side")
	check(spell_template != spell, "部署法术后收藏立即补发副本")
	var collection_point: Vector2 = table.collection_drop_zone.get_global_rect().get_center()
	table.collection_drop_zone.commit_card_drop(collection_point, {"kind": &"card", "source_type": &"spell_preparation", "owned_card": spell, "card_data": spell.card_data})
	check(_removed_from_editor(workspace, spell) and not table._is_spell_prepared(spell) and _first_template(workspace, &"side_by_side") == spell_template, "法术拖回收藏直接移除，原模板留在原位")
	check(table._on_spell_preparation_drop_requested({"owned_card": spell_template}, 0), "移除法术后仍可重新从模板取用")
	await _check_resources(workspace, table)
	var emblem := {"instance_id": "test_authored_fire", "emblem_id": "火贴纸", "element": 0, "temporary": false, "element_sticker": true}
	member.set_rune_sticker(0, emblem)
	var slot: BoardSlot = table.enemy_front_row.get_squads().front()
	var returned := {"kind": &"card", "source_type": &"board", "source_row": table.enemy_front_row, "source_slot": slot, "card_data": slot.get_squad_data().get_action_source()}
	table.collection_drop_zone.commit_card_drop(collection_point, returned)
	check(_removed_from_editor(workspace, member) and not table.recently_returned_owned_cards.has(member), "随从拖回收藏后移除实例，蓝签不记录回收")
	var replacement: Array = workspace._palette.filter(func(owned: OwnedCard) -> bool: return owned.card_data == member.card_data and owned.resolved_action_type == member.resolved_action_type)
	check(replacement.size() == 1 and replacement[0].rune_stickers[0].is_empty(), "同行动模板只保留一张，卡面保持空白")
	member = replacement[0]
	drops["owned_card"] = member
	check(table._transfer_card(drops, &"board", table.enemy_front_row, 0), "移除随从后仍可重新从模板取用")
	member.set_rune_sticker(0, emblem)
	member.set_rune_sticker(1, emblem.merged({"instance_id": "test_authored_chaos", "emblem_id": "混沌贴纸"}, true))
	await create_timer(0.2).timeout
	var after := Metrics.measure(editor._prepare(editor._working))
	check(after.durability > before.durability and after.spell_count == before.spell_count + 1 and editor._metrics.text != "", "增添小队和法术即时重算耐久和法术分档")
	var inspected: Dictionary = editor._prepare(editor._working)
	var authored_member: OwnedCard = inspected.formation[0].squad_data.get_action_source_instance()
	check(authored_member.rune_revealed[0] and authored_member.resolved_runes[0] == 0 and authored_member.rune_revealed[1] and not authored_member.rune_revealed[2], "指定元素和混沌显现，空槽保持未刮开")
	var undo_steps := editor._undo.size()
	editor.seed_edit.value += 1
	await create_timer(0.2).timeout
	authored_member = editor._prepare(editor._working).formation[0].squad_data.get_action_source_instance()
	check(member.rune_stickers[1].element == authored_member.resolved_runes[1] and editor._undo.size() == undo_steps, "改种子更新混沌卡面和试打，且不产生布置撤销步骤")
	var authored := editor._working.visual.duplicate(true) as Dictionary
	slot = table.enemy_front_row.get_squads().front()
	var squad_drag := {"kind": &"squad", "source_type": &"board", "source_row": table.enemy_front_row, "source_slot": slot, "squad_data": slot.get_squad_data()}
	table.collection_drop_zone.commit_card_drop(collection_point, squad_drag)
	check(_removed_from_editor(workspace, member), "整个小队拖回收藏也直接移除")
	editor._undo_table()
	check(editor._working.visual == authored, "撤销移除可恢复原小队及贴纸")
	check(editor._save_draft(), "命名阵容保存草稿")
	editor._duplicate_lineup()
	editor.name_edit.text = "掩护编队"
	editor.name_edit.text_changed.emit("掩护编队")
	check(editor._save_draft(), "同关卡保存第五套独立阵容")
	editor._export_level()
	check(editor._status.text == "已导出\n" + ProjectSettings.globalize_path(EXPORT) and editor._status.selection_enabled, "导出显示可选中复制的完整实际文件路径")
	var saved := Catalog.read_document(DRAFT)
	var exported := Catalog.read_document(EXPORT)
	var level: Array = saved.get("levels", {}).get("maze_1", [])
	check(level.size() == 5 and level[3].name == "夹击编队" and level[4].name == "掩护编队", "独立名称和阵容按同一关卡保存")
	check(exported.get("version") == 1 and exported.get("levels", {}).get("maze_1", []) == level, "导出正式可读取的版本与配置结构")
	_check_level_groups(editor, level)
	editor._sessions.clear()
	editor._select_level(0)
	check(editor.lineup_picker.item_count == 5, "从已保存的草稿恢复五套阵容")
	editor.lineup_picker.select(3)
	editor.lineup_picker.item_selected.emit(3)
	var book := table.get_node("%BookPanel") as Control
	var book_y := book.global_position.y
	check(table.enemy_back_row.is_visible_in_tree() and not table.front_row.is_visible_in_tree()
		and book_y > 360 and editor._switch_button.visible, "默认视图上方显示敌方战场，下方固定收藏")
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.pressed = true
	root.push_input(tab)
	await process_frame
	check(workspace.player_view and editor._start_button.visible, "Tab 进入我方布阵并显示开始战斗")
	await create_timer(0.18).timeout
	check(is_equal_approx(book.global_position.y, book_y), "滑动途中收藏保持在同一屏幕位置")
	await create_timer(0.35).timeout
	check(table.front_row.is_visible_in_tree() and not table.enemy_front_row.is_visible_in_tree()
		and table._find_board_row_at(table.front_row.placement_overlay.global_position + Vector2(30, 30)) == table.front_row,
		"滑动结束后只有我方战场可点击和摆放")
	check(not editor._start_trial(false), "空我方阵容无法开始试打")
	editor._switch_button.pressed.emit()
	check(workspace.editing_enemy() and not editor._start_button.visible, "切换按钮返回敌方编辑")
	editor._request_trial()
	await create_timer(0.5).timeout
	var enemy_draft: Dictionary = workspace.capture_visual()
	var ally := _first_template(workspace, &"ember_squire")
	table._on_search_text_changed(ally.card_data.display_name)
	await process_frame
	var ally_view: CardView = table._find_collection_slot_for_owned_card(ally).get_child(0)
	var card_point := ally_view.get_global_rect().get_center()
	var field_panel: Control = table.front_row.placement_overlay
	var deploy_point := field_panel.get_global_rect().get_center()
	_pointer_motion(card_point, card_point, false)
	_pointer_button(card_point, true)
	_pointer_motion(card_point, card_point + Vector2(20, 0), true)
	_pointer_motion(card_point + Vector2(20, 0), deploy_point, true)
	await process_frame
	_pointer_button(deploy_point, false)
	check(table.front_row.get_squad_count() == 1 and workspace.capture_visual() == enemy_draft,
		"鼠标从收藏拖入我方试打角色，敌方草稿保持一致")
	table.clear_search()
	await create_timer(0.45).timeout
	await _capture_screen("trial-formation")
	editor._start_button.pressed.emit()
	var controller: BattleController = table.battle_controller
	var original := controller.enemy_states[0].get_action_source().id if not controller.enemy_states.is_empty() else &""
	check(editor.visible and not lab._lab_interface.visible and original != &"" and controller.player_states.size() == 1
		and controller._enemy_prepared_spell_instances.size() == 1 and controller.enemy_resource_states.size() == 2,
		"原桌开战并加载双方随从、敌方法术和手摆资源")
	check(table.front_row.is_visible_in_tree() and table.enemy_front_row.is_visible_in_tree() and not book.is_visible_in_tree(),
		"开战显示木桌上的双方战场")
	check(controller.battle_resource_board.disabled_by_side.enemy.size() == 4 and controller.battle_resource_board.deployments.enemy.size() == 2,
		"战斗资源棋盘保留手摆资源形状、格位和占位")
	await create_timer(0.7).timeout
	await _capture_screen("trial-fight")
	table._on_battle_pause_button_pressed()
	check(paused and editor._return_button.can_process(), "暂停时仍可返回布阵")
	editor._return_button.pressed.emit()
	check(workspace.player_view and table.front_row.get_squad_count() == 1 and workspace.capture_visual() == enemy_draft,
		"返回布阵恢复双方开战前阵容")
	check(editor._start_trial(false) and not controller.enemy_states.is_empty()
		and controller.enemy_states[0].get_action_source().id == original, "在桌上重开复用同种子与所选命名阵容")
	editor._return_button.pressed.emit()
	editor._switch_button.pressed.emit()
	await create_timer(0.5).timeout
	await _capture_screen("desk")
	await _check_import(editor)
	lab.free()
	await process_frame
	return exported.get("levels", {})


func _check_import(editor: LineupEditor) -> void:
	var before := FileAccess.get_file_as_bytes(DRAFT)
	var incoming: Dictionary = Catalog.read_document(Catalog.FORMAL_PATH).levels
	var invalid := EXPORT + ".invalid.json"
	var bad := incoming.duplicate(true)
	bad.forest_4[0].visual.encounter.collection.cards[0].card_id = "unknown_minion"
	Catalog.write_document(invalid, bad)
	editor._preview_import(invalid)
	check(editor._status.text.contains("导入失败") and not editor.has_node("ConfirmLineupImport") and FileAccess.get_file_as_bytes(DRAFT) == before, "后续关卡无效时整份拒绝且不改草稿")
	DirAccess.remove_absolute(invalid)
	var button := editor._management.find_child("ImportLineups", true, false) as Button
	button.pressed.emit()
	var picker := editor.get_node("LineupImportPicker") as FileDialog
	check(picker.visible and picker.access == FileDialog.ACCESS_FILESYSTEM and picker.file_mode == FileDialog.FILE_MODE_OPEN_FILE, "导入按钮打开文件选择器")
	picker.current_path = ProjectSettings.globalize_path(Catalog.FORMAL_PATH)
	await process_frame
	picker.get_ok_button().pressed.emit()
	await process_frame
	await process_frame
	var confirm := editor.get_node_or_null("ConfirmLineupImport") as ConfirmationDialog
	check(confirm != null and confirm.visible, "导入前确认关卡范围 " + editor._status.text)
	if confirm == null: return
	confirm.get_cancel_button().pressed.emit()
	await process_frame
	check(FileAccess.get_file_as_bytes(DRAFT) == before and editor._pack == ShortMazeRunState.MINE, "取消导入不改变关卡和文件")
	editor._sessions["forest_2"] = []
	editor._preview_import(Catalog.FORMAL_PATH)
	confirm = editor.get_node("ConfirmLineupImport")
	confirm.get_ok_button().pressed.emit()
	await process_frame
	var saved: Dictionary = Catalog.read_document(DRAFT).levels
	check(saved.forest_2 == incoming.forest_2 and saved.forest_4 == incoming.forest_4 and saved.maze_1.size() == 5 and saved.has("forest_8"), "多关导入完整保留可视化数据与其他关卡草稿")
	check(editor._pack == ShortMazeRunState.FOREST and editor._day == 2 and editor.lineup_picker.item_count == incoming.forest_2.size() and editor._working == incoming.forest_2[0], "导入后刷新已有会话并打开首关")
	editor._select_level(3)
	check(editor._lineups == incoming.forest_4 and not editor._prepare(editor._working).has("error"), "切换到第二个导入关卡可试打")


func _check_level_groups(editor: LineupEditor, mine: Array) -> void:
	var regions := editor.region_picker
	var levels := editor.level_picker
	var titles := ["1层 · 扭曲矿脉", "1层 · 灵染之森", "2层 · 冥河墓穴", "3层", "4层", "新手教程"]
	var first_days := [1, 1, 9, 17, 25, 1]
	var counts := [8, 8, 8, 8, 4, 4]
	check(regions.item_count == titles.size(), "按楼层排列两个一层区域、后续楼层和教程")
	for index: int in titles.size():
		regions.select(index)
		regions.item_selected.emit(index)
		check(regions.get_item_text(index) == titles[index] and levels.item_count == counts[index] and editor._day == first_days[index] and editor._tutorial == (index == 5), "%s 仅显示本组关卡并定位首关" % titles[index])
		if editor._pack != ShortMazeRunState.FOREST: continue
		for offset: int in levels.item_count:
			levels.select(offset)
			levels.item_selected.emit(offset)
			var day := offset + 1
			var expected := editor._reference_lineups()
			check(levels.get_item_text(offset) == "1-%d" % day and editor._day == day and editor.lineup_picker.item_count == expected.size() and editor._working.id == expected[0].id, "灵染之森 1-%d 可选且载入对应正式阵容" % day)
		check(editor._save_draft(), "灵染之森 1-8 可保存草稿")
		editor._export_level()
		var exported: Dictionary = Catalog.read_document(editor.export_path).levels
		check(exported.has("forest_8") and exported.forest_8 == Catalog.read_document(editor.draft_path).levels.forest_8 and exported.maze_1 == mine, "森林末关独立保存和导出，不覆盖矿脉配置")
	editor._select_region(0)


func _test_lineup_trial_playback() -> void:
	var shell: Control = DisplayScene.instantiate()
	var main: Control = shell.get_node("RenderContainer/InternalViewport/DesignCanvas/Main")
	main.short_maze_enabled = false
	root.add_child(shell)
	await process_frame
	shell.open_battle_lab(main)
	var lab: BattleLab = shell._battle_lab
	lab._open_lineup_editor()
	var editor: EnemyLineupEditor = lab._lineup_editor
	editor._drafts.clear()
	editor._sessions.clear()
	editor._select_level(0)
	await _click_in_display(shell, editor._switch_button)
	await create_timer(0.5).timeout
	var table: Control = editor.workspace.table
	var ally: OwnedCard
	for owned: OwnedCard in editor.workspace._palette:
		if owned.card_data.id == &"ember_squire":
			ally = owned
			break
	ally.apply_permanent_growth(OwnedCard.STAT_MAX_HEALTH, 300)
	table._transfer_card({"kind": &"card", "source_type": &"collection", "owned_card": ally, "card_data": ally.card_data}, &"board", table.front_row, 0)
	await create_timer(0.3).timeout
	await _click_in_display(shell, table.front_row.get_squads()[0].get_primary_card_view(), MOUSE_BUTTON_RIGHT)
	await create_timer(0.3).timeout
	var reduce := table.find_child("bonus_armor_minus", true, false) as Button
	check(is_instance_valid(reduce), "显示壳内右键我方随从也能调整数值")
	if is_instance_valid(reduce):
		await _click_in_display(shell, reduce)
		check(ally.get_effective_base_armor() == ally.card_data.armor - 1, "我方调节只影响试打实例")
		table._close_card_inspection(true)
	await _click_in_display(shell, editor._start_button)
	await create_timer(0.3).timeout
	var controller: BattleController = table.battle_controller
	check(controller.elapsed_seconds > 0.0, "显示壳内同桌试打正常推进")
	var bar: Control = table.battle_speed_bar
	await _click_in_display(shell, bar.buttons[0])
	var frozen := controller.elapsed_seconds
	await create_timer(0.30).timeout
	check(paused and bar.selected_slot == 0 and controller.elapsed_seconds == frozen,
		"同桌试打点击暂停会冻结实际战斗时间")
	await _click_in_display(shell, bar.buttons[0])
	await create_timer(0.1).timeout
	check(not paused and controller.elapsed_seconds > frozen, "同桌试打再次点击暂停档继续")
	await _press_trial_key(KEY_SPACE)
	frozen = controller.elapsed_seconds
	await create_timer(0.15).timeout
	check(paused and controller.elapsed_seconds == frozen, "同桌试打按空格会冻结实际战斗时间")
	await _press_trial_key(KEY_SPACE)
	check(not paused and bar.selected_slot == 1, "同桌试打暂停时按空格恢复原速")
	await _press_trial_key(KEY_SPACE)
	await _press_trial_key(KEY_2)
	check(not paused and controller.battle_speed_multiplier == 2.0, "同桌试打数字键按指定倍速继续")
	await _click_in_display(shell, bar.buttons[0])
	var slot: BoardSlot = table.front_row.get_squads().front()
	await _click_in_display(shell, slot.get_primary_card_view(), MOUSE_BUTTON_RIGHT)
	check(paused and is_instance_valid(table._inspection_overlay), "同桌试打暂停时仍可右键检视战场卡牌")
	check(not table._inspection_overlay.has_node("LineupStatToolbox"), "试打中检视为只读")
	await _press_trial_key(KEY_ESCAPE)
	await create_timer(0.45).timeout
	check(paused and not is_instance_valid(table._inspection_overlay), "试打退出检视后保留手动暂停")
	for state: BattleSquadState in controller.get_living_states(BattleSquadState.Side.PLAYER) + controller.get_living_states(BattleSquadState.Side.ENEMY):
		state.apply_sleep(&"trial_storm_test", controller.fatigue_start_seconds + 3.0)
	controller.advance_time(controller.fatigue_start_seconds - controller.elapsed_seconds - 0.34)
	await process_frame
	var warning_storm: ColorRect = table._fatigue_storm_visual
	check(is_instance_valid(warning_storm) and table.battle_time_bar.remaining_ratio > 0.0
		and table.battle_time_bar._storm_flash == 0.0 and not is_finite(warning_storm._damage_started_at),
		"归零前已起风，扣血和倒计时红闪仍等到归零")
	if is_instance_valid(warning_storm):
		var bands: PackedVector4Array = warning_storm.material.get_shader_parameter("wind_bands")
		check(bands.size() == 2 and bands[0].x - bands[1].x > 0.12,
			"同一层两团风带各自推进，前缘在横向错开")
	var ally_state: BattleSquadState = controller.get_living_states(BattleSquadState.Side.PLAYER)[0]
	var health_before_storm := ally_state.current_health
	controller.advance_time(controller.fatigue_start_seconds - controller.elapsed_seconds)
	var storm: ColorRect = table._fatigue_storm_visual
	check(is_instance_valid(storm) and storm == warning_storm and table.battle_time_bar.remaining_ratio == 0.0
		and table.battle_time_bar._storm_flash == 1.0,
		"首跳在已有风带上继续播放，空条短暂闪红")
	if is_instance_valid(storm):
		check(storm.size == table.battle_effect_layer.size and storm.mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"风雾覆盖双方且鼠标透过特效")
		var single_pixel_cores := true
		var checked_sizes := {}
		for mote in storm._mote_tracks:
			var bitmap: Image = mote.texture.get_image()
			var dimensions := bitmap.get_size()
			if checked_sizes.has(dimensions): continue
			checked_sizes[dimensions] = true
			var opaque_pixels := 0
			var data := bitmap.get_data()
			for alpha_index: int in range(3, data.size(), 4):
				if data[alpha_index] == 255: opaque_pixels += 1
			var center := Vector2i(Vector2(dimensions) * 0.5)
			single_pixel_cores = single_pixel_cores and opaque_pixels == 1 and bitmap.get_pixelv(center).a == 1.0
		check(single_pixel_cores and checked_sizes.size() > 1 and storm._motes.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST,
			"大小不同的柔光都只包含一个完全不透明的中心像素")
		var far_mist: ColorRect = storm.get_node("FarMist")
		var effects_z: int = table.battle_effect_layer.z_index
		var near_mist_z := effects_z + storm.z_index
		var top_card_z: int = table.front_row.z_index + SquadData.MAX_CARD_COUNT * CardView.CARD_LAYER_Z_STEP
		check(not far_mist.z_as_relative and storm.z_as_relative
			and far_mist.z_index < table.front_row.z_index and top_card_z < near_mist_z and near_mist_z < effects_z,
			"后层雾在卡牌下方，前层雾在卡牌上方、命中特效下方")
		check(ally_state.current_health < health_before_storm, "风暴首跳在归零时实际扣血")
		var health_after_first_tick := ally_state.current_health
		var frozen_storm_age: float = storm._elapsed
		await create_timer(0.15).timeout
		check(storm._elapsed == frozen_storm_age and table.battle_time_bar._storm_flash == 1.0, "暂停时红闪和风雾一起冻结")
		await _press_trial_key(KEY_SPACE)
		await create_timer(0.3).timeout
		check(storm._elapsed > frozen_storm_age and table.battle_time_bar._storm_flash == 0.0, "继续后风雾推进，红条只闪一次")
		await create_timer(0.86).timeout
		check(storm.is_visible_in_tree() and storm.material.get_shader_parameter("progress") == 1.0,
			"风带退出后，棋盘保留两层薄雾")
		check(ally_state.current_health < health_after_first_tick and not storm.has_node("StormElectricity"),
			"余雾期间继续结算扣血，战场只播放风雾和光点")
		await _press_trial_key(KEY_SPACE)
	await _click_in_display(shell, editor._return_button)
	check(not paused and editor.workspace.player_view and not editor.workspace.trial_is_open(),
		"同桌试打暂停时点击返回布阵会解除暂停")
	check(not is_instance_valid(table._fatigue_storm_visual) and table.battle_time_bar._storm_flash == 0.0,
		"返回布阵清除旧战斗的风雾和红闪")
	shell.queue_free()
	await process_frame


func _click_in_display(shell: Control, control: Control, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var point: Vector2 = shell.render_container.get_global_transform_with_canvas() * control.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = button
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame


func _press_trial_key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)
	await process_frame
	event.pressed = false
	root.push_input(event)
	await process_frame


func _first_template(workspace: Control, id: StringName) -> OwnedCard:
	for owned: OwnedCard in workspace._palette:
		if owned.card_data.id == id: return owned
	return null


func _removed_from_editor(workspace: Control, owned: OwnedCard) -> bool:
	return workspace.table.owned_card_collection.get_by_instance_id(owned.instance_id) == null and not workspace._filtered.has(owned)


func _check_resources(workspace: Control, table: Control) -> void:
	var resource: OwnedCard = null
	for owned: OwnedCard in workspace._palette:
		if owned.card_data.card_type == CardData.CardType.RESOURCE and owned.card_data.rarity == CardData.Rarity.II:
			resource = owned
			break
	var cells: Array[Vector2i] = ResourceHexLayout.valid_cells().filter(func(cell: Vector2i) -> bool: return workspace._cell_available(cell))
	var start := Vector2i.ZERO
	var next := Vector2i.ZERO
	for cell: Vector2i in cells:
		var neighbors := ResourceHexLayout.neighbors(cell)
		var valid := neighbors.filter(func(neighbor: Vector2i) -> bool: return neighbor in cells)
		if not valid.is_empty():
			start = cell
			next = valid.front()
			break
	var tray: Control = table.enemy_resource_tray
	var drop_point: Vector2 = tray.get_global_transform_with_canvas() * (tray.LAYOUT_ORIGIN + ResourceHexLayout.center(start))
	table._on_search_text_changed(resource.card_data.display_name)
	await process_frame
	var source: Control = table._find_collection_slot_for_owned_card(resource).get_child(0)
	var start_point := source.get_global_rect().get_center()
	_pointer_motion(start_point, start_point, false)
	_pointer_button(start_point, true)
	_pointer_motion(start_point, start_point + Vector2(20, 0), true)
	check(root.gui_is_dragging(), "在可视化桌面使用原生鼠标拖起资源卡")
	_pointer_motion(start_point + Vector2(20, 0), drop_point, true)
	await process_frame
	var drop_ready: Dictionary = tray.resolve_drop(drop_point, root.gui_get_drag_data()) if root.gui_is_dragging() else {}
	var hovered := root.gui_get_hovered_control()
	_pointer_button(drop_point, false)
	check(workspace.shape_is_open() and workspace._shape_confirm.disabled, "首次放下资源进入拼图编辑，格数不足时不可确认（%s，%s）" % [drop_ready, hovered])
	table.clear_search()
	if not workspace.shape_is_open(): return
	await _capture_screen("shape")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = tray.get_global_transform_with_canvas() * (tray.LAYOUT_ORIGIN + ResourceHexLayout.center(next))
	click.pressed = true
	root.push_input(click)
	click.pressed = false
	root.push_input(click)
	check(not workspace._shape_confirm.disabled, "实际点击选够相连六边格后允许确认")
	workspace.confirm_shape()
	check(table.resource_board_state.deployments.enemy.has(String(resource.instance_id)) and resource.resource_shape.size() == 2, "保存资源形状和格位")
	if not table.resource_board_state.deployments.enemy.has(String(resource.instance_id)):
		workspace.cancel_shape()
		return
	var placed: Dictionary = table.resource_board_state.deployments.enemy[String(resource.instance_id)].duplicate(true)
	check(workspace._resource_context_click(start) and workspace.shape_is_open(), "右键手摆资源重新编辑形状")
	workspace.cancel_shape()
	check(table.resource_board_state.deployments.enemy[String(resource.instance_id)] == placed, "取消形状编辑保留原拼图")
	var resource_template := _first_template(workspace, resource.card_data.id)
	var resource_drag: Dictionary = tray._build_piece_drag_data(resource, start, tray.LAYOUT_ORIGIN + ResourceHexLayout.center(start))
	table.collection_drop_zone.commit_card_drop(table.collection_drop_zone.get_global_rect().get_center(), resource_drag)
	check(_removed_from_editor(workspace, resource) and workspace._cell_available(start) and _first_template(workspace, resource.card_data.id) == resource_template, "资源拖回收藏后清空原格，原模板留在原位")
	check(workspace.begin_resource_drop(resource_template, start) and workspace.select_shape_cell(next), "重新取用资源模板时可重新选择拼图")
	workspace.confirm_shape()
	var blocker := _first_template(workspace, workspace.BLOCK_ID)
	for cell: Vector2i in cells:
		if workspace._cell_available(cell): workspace.begin_resource_drop(blocker, cell)
		if table.resource_board_state.disabled_by_side.enemy.size() == 4: break
	check(table.resource_board_state.disabled_by_side.enemy.size() == 4, "资源占位卡可标记超过自动禁用格上限的手摆格")


func _capture_screen(page: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/private/tmp/project-card-lineup-editor-%s.png" % page)


func _pointer_motion(previous: Vector2, current: Vector2, held: bool) -> void:
	var event := InputEventMouseMotion.new()
	event.position = current
	event.global_position = current
	event.relative = current - previous
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(event, true)


func _pointer_button(position: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = position
	event.global_position = position
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.pressed = pressed
	root.push_input(event, true)


func _real_encounter(levels: Dictionary) -> void:
	var main: Control = MainScene.instantiate()
	main.short_maze_enabled = true
	main.run_save_path = SAVE
	root.add_child(main)
	await process_frame
	var maze: ShortMazeController = main.maze_controller
	check(maze != null, "正式迷宫控制器已初始化")
	if maze == null:
		main.free()
		return
	maze.new_run(47007)
	maze.choose_talent("sentry_guard")
	maze._named_lineup_levels = levels
	maze.run.round_index = 3
	maze.run.step = ShortMazeRunState.Step.CHOOSING
	maze.run.paths.clear()
	var state_before: int = maze.run.rng.state
	maze._generate_paths()
	check(maze.run.paths.size() == 3 and maze.run.paths.all(func(path: Dictionary) -> bool: return path.has("lineup_id") and path.has("battle_seed")), "正式跑图从五套抽出三个已锁定的不同遭遇")
	if maze.run.paths.size() != 3 or not maze.run.paths.front().has("lineup_id"):
		main.free()
		return
	var picked: Array[Dictionary] = maze.run.paths.duplicate(true)
	var authored: Array[Dictionary] = picked.filter(func(path: Dictionary) -> bool: return path.has("visual"))
	check(not authored.is_empty(), "正式抽选池包含可视化发布的阵容")
	if authored.is_empty():
		main.free()
		return
	var chosen: Dictionary = authored.front()
	var automatic_board := ResourceBoardState.new()
	var automatic := OwnedCard.new()
	automatic.initialize(load("res://resources/cards/stone_of_greed.tres") as CardData, &"automatic_overlap", 0)
	var blocked: Array = chosen.visual.blocked
	if not blocked.is_empty():
		var overlap := Vector2i(blocked[0][0], blocked[0][1])
		check(automatic_board.deploy_level_resource("enemy", automatic, overlap), "自动资源先占据待禁用的格子")
		var built_board := Builder.place_level_resources(chosen, main._build_card_definition_registry(), automatic_board)
		var automatic_tile: Dictionary = automatic_board.deployments.enemy.get("automatic_overlap", {})
		check(built_board and not automatic_tile.is_empty() and automatic_tile.anchor != [overlap.x, overlap.y] and overlap in automatic_board.disabled_by_side.enemy, "手摆占位优先，自动资源重新落到可用格")
	maze.run.paths.clear()
	maze.run.rng.state = state_before
	maze._generate_paths()
	check(maze.run.paths == picked, "同随机状态生成相同阵容和战斗种子")
	check(main.save_run_to_path(SAVE) == OK, "三条未选择的命名遭遇可以先保存")
	maze._named_lineup_levels.clear()
	check(main.load_run_from_path(SAVE) and maze.run.paths.size() == 3 and maze.run.paths.front().lineup_id == picked.front().lineup_id, "调整正式配置后仍保留旧档已生成的备选阵容")
	check(maze.select_path(String(chosen.path_id)), "用正式地图入口选择已锁定的可视化阵容")
	var original: Dictionary = maze.run.selected_path
	check(original.has("encounter_state") and original.lineup_name == chosen.lineup_name, "正式战前保存阵容身份、名字与已生成实例")
	var resource_state: Dictionary = main.resource_board_state.capture_state()
	var placed: Dictionary = resource_state.deployments.enemy.get("authored_resource_0001", {})
	var shapes: Array = chosen.visual.resources
	var shape: Dictionary = shapes[1] if shapes.size() > 1 else {}
	var exact_layout: bool = JSON.parse_string(JSON.stringify(placed.get("shape"))) == shape.get("shape") and JSON.parse_string(JSON.stringify(placed.get("anchor"))) == shape.get("anchor")
	check(exact_layout and resource_state.disabled_by_side.enemy.size() >= 4, "正式遭遇保留手摆形状、格位和四个占位格（手摆 %s，正式 %s，禁用格 %d）" % [shape, placed, resource_state.disabled_by_side.enemy.size()])
	var loaded: bool = main.load_run_from_path(SAVE)
	var recovered := maze.run.selected_path
	var same_encounter: bool = JSON.parse_string(JSON.stringify(recovered.get("encounter_state"))) == JSON.parse_string(JSON.stringify(original.encounter_state))
	check(loaded and recovered.get("lineup_id") == original.lineup_id and recovered.get("battle_seed") == original.battle_seed and same_encounter, "重读已选择遭遇复用实例快照和种子（读档 %s，实例一致 %s）" % [loaded, same_encounter])
	check(main.resource_board_state.capture_state() == resource_state, "读档完整恢复手摆资源、禁用格和自动资源")
	var invalid := picked.front().duplicate(true) as Dictionary
	invalid["lineup_day"] = 2
	check(not maze._valid_saved_named_battle(invalid, 1, 3, false), "拒绝归属日期不一致的命名阵容快照")
	main.free()


func check(condition: bool, message: String) -> void:
	assertions += 1
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: " + message)
