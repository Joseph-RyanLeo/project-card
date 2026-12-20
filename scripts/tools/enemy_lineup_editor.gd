class_name EnemyLineupEditor
extends Control

signal custom_enemy_requested

const Catalog = preload("res://scripts/flow/enemy_lineup_catalog.gd")
const Builder = preload("res://scripts/flow/enemy_encounter_builder.gd")
const Metrics = preload("res://scripts/tools/enemy_lineup_metrics.gd")
const Table = preload("res://scripts/tools/enemy_lineup_table.gd")
const EMPTY_PLAYER_HINT := "从收藏拖入我方随从"
const MAX_SEED := 999999999 # 与战斗实验室种子输入一致
const UPDATE_SECONDS := 0.16 # 连续桌面操作合并为一笔指标和撤销更新
const MAX_UNDO := 24 # 每套阵容当前编辑会话保留的撤销步骤数
const RARITY_NAMES := ["I", "II", "III", "IV", "V"]

var draft_path := Catalog.DRAFT_PATH
var export_path := Catalog.EXPORT_PATH
var registry: Dictionary = {}
var content: Dictionary = {}
var _published: Dictionary = {}
var _drafts: Dictionary = {}
var _sessions: Dictionary = {}
var _lineups: Array = []
var _working: Dictionary = {}
var _day := 1
var _tutorial := false
var _pack := ShortMazeRunState.MINE
var _loading := false
var _references: Array[Dictionary] = []
var _reference_seed := -1
var _visual_baseline: Dictionary = {}
var _undo: Array[Dictionary] = []
var workspace: Table

var region_picker: OptionButton
var level_picker: OptionButton
var lineup_picker: OptionButton
var name_edit: LineEdit
var hint_edit: LineEdit
var seed_edit: SpinBox
var _metrics: RichTextLabel
var _summary: Button
var _status: RichTextLabel
var _copy_button: Button
var _test_button: Button
var _switch_button: Button
var _start_button: Button
var _return_button: Button
var _trial_status: Label
var _battle_status: Label
var _toolbar: VBoxContainer
var _management: Control
var _detail: Control
var _measure_dirty := true


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	registry = Builder.load_card_definitions()
	Builder.Markers.register_minions(registry, true)
	content = Catalog.load_base_content()
	var published := Catalog.read_document(Catalog.FORMAL_PATH)
	if published.get("version") == 1 and published.get("levels") is Dictionary: _published = published.levels
	var saved := Catalog.read_document(draft_path)
	if saved.get("version") == 1 and saved.get("levels") is Dictionary: _drafts = saved.levels
	workspace = Table.new()
	workspace.name = "LineupVisualWorkspace"
	add_child(workspace)
	workspace.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	workspace.setup(registry)
	_build_interface()
	workspace.trial_finished.connect(_show_trial_result)
	workspace.view_changed.connect(_refresh_view_controls)
	_select_region(0)
	_refresh_view_controls()
	var refresh := Timer.new()
	refresh.wait_time = UPDATE_SECONDS
	refresh.autostart = true
	refresh.timeout.connect(_sync_display)
	add_child(refresh)
	visibility_changed.connect(func():
		if visible: _sync_display()
		else:
			workspace.cancel_shape()
			_detail.hide()
			workspace.table._close_card_inspection(true)
			workspace.table._close_toolbox_inspection(false))


func _build_interface() -> void:
	_toolbar = VBoxContainer.new()
	_toolbar.position = Vector2(24, 341) # 准备阶段的操作按钮位于战场和收藏之间
	_toolbar.z_index = 2401
	_toolbar.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_toolbar)
	_battle_status = _label(_toolbar, "")
	var actions_row := HBoxContainer.new()
	_toolbar.add_child(actions_row)
	_button(actions_row, "返回实验室", _close_editor)
	_switch_button = _button(actions_row, "", workspace.toggle_view)
	_switch_button.tooltip_text = "在两块战场之间切换，收藏留在下方"
	_start_button = _button(actions_row, "开始战斗", _start_trial)
	_return_button = _button(actions_row, "返回布阵", _return_to_formation)
	_trial_status = _label(actions_row, "")

	_management = PanelContainer.new()
	_management.name = "LineupBlueBookmarkPage"
	_management.position = Vector2(46, 42) # 管理表单放在蓝签左页内
	_management.size = Vector2(366, 262)
	_management.z_index = 80
	_management.hide()
	workspace.table.get_node("%BookPanel").add_child(_management)
	var page := VBoxContainer.new()
	_management.add_child(page)
	var header := HBoxContainer.new()
	page.add_child(header)
	_label(header, "阵容管理").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(header, "试打种子")
	seed_edit = SpinBox.new()
	seed_edit.max_value = MAX_SEED
	seed_edit.value = 12345
	seed_edit.value_changed.connect(func(value: float):
		workspace.seed_value = roundi(value)
		_capture_changes()
		if not _working.is_empty() and not _working.has("visual"): _load_table()
		else: _schedule_measure())
	header.add_child(seed_edit)
	var level_row := HBoxContainer.new()
	page.add_child(level_row)
	region_picker = OptionButton.new()
	level_row.add_child(region_picker)
	_add_region(1, ShortMazeRunState.MINE)
	_add_region(1, ShortMazeRunState.FOREST)
	_add_region(2, ShortMazeRunState.TOMB)
	_add_region(3)
	_add_region(4, "", 4)
	_add_region(1, ShortMazeRunState.MINE, 4, true)
	region_picker.item_selected.connect(_select_region)
	level_picker = OptionButton.new()
	level_row.add_child(level_picker)
	level_picker.item_selected.connect(_select_level)
	lineup_picker = OptionButton.new()
	lineup_picker.fit_to_longest_item = false
	lineup_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lineup_picker.item_selected.connect(_select_lineup)
	level_row.add_child(lineup_picker)
	name_edit = _line_edit(page, "阵容名称", 0)
	name_edit.text_changed.connect(func(value: String): _change_text("name", value))
	hint_edit = _line_edit(page, "路线提示", 0)
	hint_edit.text_changed.connect(func(value: String): _change_text("hint", value))
	var edit_row := HBoxContainer.new()
	page.add_child(edit_row)
	_copy_button = _button(edit_row, "复制阵容", _duplicate_lineup)
	_button(edit_row, "从空阵容开始", _duplicate_lineup.bind(true))
	_button(edit_row, "撤销布置", _undo_table)
	_button(edit_row, "移除草稿", _remove_lineup)
	var actions := HBoxContainer.new()
	page.add_child(actions)
	_button(actions, "保存", _save_draft)
	_test_button = _button(actions, "试打", _request_trial)
	_button(actions, "导入", _choose_import).name = "ImportLineups"
	_button(actions, "导出发布配置", _export_level)
	_button(actions, "回自定义敌方", func():
		hide()
		custom_enemy_requested.emit())
	_status = RichTextLabel.new()
	_status.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.selection_enabled = true
	page.add_child(_status)

	_summary = _button(self, "", _toggle_details)
	_summary.name = "LineupLiveMetrics"
	_summary.position = Vector2(1082, 556) # 原玩家头像区域的右下角指标卡
	_summary.size = Vector2(184, 130)
	_summary.tooltip_text = "右键查看指标明细"
	_summary.z_index = 2402
	_summary.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			_toggle_details()
			_summary.accept_event())
	_detail = PanelContainer.new()
	_detail.name = "LineupMetricDetails"
	_detail.position = Vector2(648, 175) # 明细展开到指标板左上侧，避免出屏
	_detail.size = Vector2(610, 365)
	_detail.z_index = 3950
	var body := VBoxContainer.new()
	_detail.add_child(body)
	_button(body, "收起指标", _detail.hide)
	_metrics = RichTextLabel.new()
	_metrics.bbcode_enabled = true
	_metrics.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_metrics.add_theme_constant_override("table_h_separation", 24) # 指标、当前值、参考值三列间距
	body.add_child(_metrics)
	add_child(_detail)
	_detail.hide()


func _toggle_details() -> void:
	_detail.visible = not _detail.visible


func close_active_layer() -> bool:
	var table: Control = workspace.table
	if workspace.shape_is_open(): workspace.cancel_shape()
	elif not table._click_carry_data.is_empty(): table._cancel_click_carry()
	elif table._rune_scraper_mode: table._finish_rune_scraper_mode()
	elif is_instance_valid(table._inspection_overlay): table._close_card_inspection()
	elif is_instance_valid(table._toolbox_overlay): table._close_toolbox_inspection()
	elif _detail.visible: _detail.hide()
	elif workspace.trial_is_open(): _return_to_formation()
	else: _close_editor()
	return true


func _add_region(floor_number: int, pack: String = "", count: int = ShortMazeRunState.DAYS, tutorial: bool = false) -> void:
	var title := "新手教程" if tutorial else "%d层" % floor_number
	if not tutorial and not pack.is_empty():
		title += " · " + CardPackRegistry.get_display_name(pack)
	region_picker.add_item(title)
	region_picker.set_item_metadata(region_picker.item_count - 1, {
		"floor": floor_number, "count": count, "tutorial": tutorial, "pack": pack,
	})


func _select_region(index: int, level_index: int = 0) -> void:
	region_picker.select(index)
	var region: Dictionary = region_picker.get_item_metadata(index)
	level_picker.clear()
	for offset: int in region.count:
		var day := (int(region.floor) - 1) * ShortMazeRunState.DAYS + offset + 1
		level_picker.add_item("%d-%d" % [region.floor, offset + 1], day)
	_select_level(level_index)


func _select_level(index: int) -> void:
	_capture_changes()
	level_picker.select(index)
	var region: Dictionary = region_picker.get_selected_metadata()
	_day = level_picker.get_selected_id()
	_tutorial = region.tutorial
	_pack = region.pack
	var key := Catalog.level_key(_day, _tutorial, _pack)
	if not _sessions.has(key):
		var source: Variant = _drafts.get(key, _reference_lineups())
		_sessions[key] = source.duplicate(true) if source is Array else _reference_lineups()
	_lineups = _sessions[key]
	_reference_seed = -1
	_rebuild_lineup_picker(0)
	_status.text = ""


func _load_table() -> void:
	var was_loading := _loading
	_loading = true
	var encounter: Dictionary = {}
	var resources := ResourceBoardState.new()
	var legacy := not _working.has("visual")
	if not _working.is_empty():
		var seed_value := roundi(seed_edit.value)
		var path := Catalog.path_for(_working, _day, _tutorial, _pack)
		path["battle_seed"] = seed_value
		var builder := Builder.new()
		var snapshot: Dictionary = builder.build(path, registry, Catalog.rune_reveals(content, _day, _tutorial), Catalog.emblem_count(content, _day, _tutorial)) if legacy else _working.visual.encounter
		encounter = builder.restore(snapshot, registry)
		if not _tutorial: Builder.place_level_resources(path, registry, resources)
	workspace.load_lineup(encounter, resources, _tutorial, roundi(seed_edit.value), legacy)
	_visual_baseline = workspace.capture_visual()
	_loading = was_loading
	_schedule_measure()


func _capture_changes() -> void:
	if _loading or _working.is_empty() or not is_instance_valid(workspace) or workspace.trial_is_open() or _visual_baseline.is_empty(): return
	var visual := workspace.capture_visual()
	if visual == _visual_baseline: return
	_undo.append(_visual_baseline)
	if _undo.size() > MAX_UNDO: _undo.pop_front()
	_visual_baseline = visual
	_working["visual"] = visual
	_schedule_measure()


func _undo_table() -> void:
	_capture_changes()
	if _undo.is_empty(): return
	_working["visual"] = _undo.pop_back()
	_load_table()


func _sync_display() -> void:
	if not is_visible_in_tree() or not is_instance_valid(workspace): return
	_refresh_view_controls()
	if workspace.trial_is_open(): return
	var table: Control = workspace.table
	_management.visible = table.collection_bookmark_active and not table.is_page_turning() and not table._escape_menu_pause_requested
	workspace.pack_picker.visible = not table.collection_bookmark_active
	_capture_changes()
	if _measure_dirty:
		_measure_dirty = false
		_update_measure()


func _schedule_measure() -> void:
	_measure_dirty = true


func _reference_lineups() -> Array:
	var formal: Variant = _published.get(Catalog.level_key(_day, _tutorial, _pack), [])
	if formal is Array and not formal.is_empty():
		return formal.duplicate(true)
	var results: Array = []
	for path: Dictionary in Catalog.base_paths(content, _day, _tutorial, _pack):
		results.append(Catalog.lineup_from_path(path, "原阵容 %d" % (results.size() + 1)))
	return results


func _rebuild_lineup_picker(index: int) -> void:
	lineup_picker.clear()
	for lineup: Dictionary in _lineups:
		lineup_picker.add_item(String(lineup.get("name", "")))
	lineup_picker.select(index if index < _lineups.size() else -1)
	_select_lineup(index)


func _select_lineup(index: int) -> void:
	_capture_changes()
	_working = _lineups[index] if index >= 0 and index < _lineups.size() else {}
	_copy_button.disabled = _working.is_empty()
	_loading = true
	name_edit.text = _working.get("name", "")
	hint_edit.text = _working.get("hint", "")
	name_edit.editable = not _working.is_empty()
	hint_edit.editable = not _working.is_empty()
	_loading = false
	_undo.clear()
	_load_table()


func _duplicate_lineup(blank: bool = false) -> void:
	_capture_changes()
	if _lineups.size() >= Catalog.MAX_LINEUPS:
		_status.text = "本关最多保存 %d 套阵容" % Catalog.MAX_LINEUPS
		return
	var copy := {} if blank else _working.duplicate(true)
	if copy.is_empty(): copy = Catalog.lineup_from_path({}, "新阵容")
	copy.id = "draft_%x" % Time.get_ticks_usec()
	var stem := String(copy.name) + " 副本" if not blank and not _working.is_empty() else String(copy.name)
	copy.name = stem
	var number := 2
	while _lineups.any(func(lineup: Dictionary) -> bool: return lineup.name == copy.name):
		copy.name = "%s %d" % [stem, number]
		number += 1
	_lineups.append(copy)
	_rebuild_lineup_picker(_lineups.size() - 1)


func _remove_lineup() -> void:
	_capture_changes()
	if lineup_picker.selected < 0: return
	var index := lineup_picker.selected
	_lineups.remove_at(index)
	_rebuild_lineup_picker(mini(index, _lineups.size() - 1))


func _change_text(key: String, value: String) -> void:
	if _loading or _working.is_empty(): return
	_working[key] = value
	if key == "name" and lineup_picker.selected >= 0:
		lineup_picker.set_item_text(lineup_picker.selected, value)
	_schedule_measure()


func _prepare(lineup: Dictionary, value: int = -1) -> Dictionary:
	return Metrics.prepare(lineup, registry, content, _day, _tutorial, roundi(seed_edit.value) if value < 0 else value, _pack)


func _update_measure() -> void:
	var seed_value := roundi(seed_edit.value)
	if seed_value != _reference_seed:
		_references.clear()
		for lineup: Dictionary in _reference_lineups():
			var reference := _prepare(lineup, seed_value)
			if not reference.has("error"): _references.append(Metrics.measure(reference))
		_reference_seed = seed_value
	var prepared := _prepare(_working)
	_test_button.disabled = _working.is_empty() or prepared.has("error")
	if not _test_button.disabled and _working.has("visual"): workspace.update_chaos_preview(prepared.formation)
	var result := {} if _test_button.disabled else Metrics.measure(prepared)
	var lines := PackedStringArray(["[b]阵容指标[/b]", "参考来自 %d 套正式阵容，使用相同种子。" % _references.size(), ""])
	if result.is_empty(): lines.append("当前阵容 · " + String(prepared.get("error", "")))
	var rows := PackedStringArray(["[table=3][cell][b]指标[/b][/cell][cell][b]当前[/b][/cell][cell][b]关卡参考[/b][/cell]"])
	for metric: Array in [
		["dps", "理论 DPS", true], ["healing", "每秒治疗", true], ["defense", "每秒防御", true],
		["durability", "生命＋护甲", false], ["health", "生命", false], ["armor", "护甲", false],
		["front", "前排耐久", false], ["back", "后排耐久", false],
		["visible_emblems", "显现纹章", false], ["emblems", "已贴纹章", false],
		["visible_wounds", "显现伤势", false], ["wounds", "已贴伤势", false], ["wound_levels", "显现伤势等级合计", false],
		["runes", "显现符文", false], ["patterned", "有牌型小队", false], ["spell_count", "法术张数", false],
	]:
		rows.append(_metric_row(metric[1], result.get(metric[0]), _reference_values(metric[0]), metric[2]))
	rows.append(_metric_row("[b]法术稀有度[/b]"))
	for tier: int in RARITY_NAMES.size():
		rows.append(_metric_row(RARITY_NAMES[tier], result.spell_rarities[tier] if not result.is_empty() else null, _reference_values("spell_rarities", tier)))
	var patterns: Dictionary = result.get("patterns", {}).duplicate()
	for reference: Dictionary in _references: patterns.merge(reference.patterns)
	if not patterns.is_empty():
		rows.append(_metric_row("[b]各牌型小队数[/b]"))
		for pattern_name: String in patterns:
			var counts: Array[float] = []
			for reference: Dictionary in _references: counts.append(float(reference.patterns.get(pattern_name, 0)))
			rows.append(_metric_row(pattern_name, null if result.is_empty() else result.patterns.get(pattern_name, 0), counts))
	rows.append("[/table]")
	lines.append("".join(rows))
	lines.append("")
	lines.append("理论 DPS 按小队攻击力、牌型倍率和开场冷却计算。")
	if not result.is_empty():
		lines.append("")
		lines.append("[b]小队明细[/b]")
		for entry: Dictionary in prepared.formation:
			var squad := entry.squad_data as SquadData
			var per_squad := Metrics.measure({"formation": [entry], "spells": []})
			lines.append("%s %d · %s · DPS %.2f · 耐久 %d · 纹章 %d · 伤势 %d · %s" % [
				"前排" if entry.row_key == &"enemy_front" else "后排", int(entry.formation_index) + 1,
				squad.get_effect_source().display_name, per_squad.dps, per_squad.durability,
				per_squad.visible_emblems, per_squad.visible_wounds, squad.get_rune_pattern_result().get_pattern_name()])
	_metrics.text = "\n".join(lines)
	if prepared.get("missing_candidate", false):
		_summary.text = "无法试打或发布\n" + String(prepared.error).replace("，", "\n")
		return
	var range_dps := _format_range(_reference_values("dps"), true)
	var range_life := _format_range(_reference_values("durability"), false)
	_summary.text = "阵容指标　当前 / 参考\nDPS  %s / %s\n耐久  %s / %s\n纹章 %d 伤势 %d\n牌型 %d 法术 %d" % [
		_number(result.get("dps", 0.0), true), range_dps, _number(result.get("durability", 0), false), range_life,
		result.get("visible_emblems", 0), result.get("visible_wounds", 0), result.get("patterned", 0), result.get("spell_count", 0)]


func _reference_values(key: String, tier: int = -1) -> Array[float]:
	var values: Array[float] = []
	for reference: Dictionary in _references:
		values.append(float(reference[key] if tier < 0 else reference[key][tier]))
	return values


func _metric_row(title: String, number: Variant = null, range_values: Array[float] = [], decimal: bool = false) -> String:
	var current := _number(number, decimal) if number != null else "—"
	var reference := _format_range(range_values, decimal)
	if title.begins_with("[b]"):
		current = ""
		reference = ""
	elif number != null and not range_values.is_empty() and (float(number) < float(range_values.min()) - 0.005 or float(number) > float(range_values.max()) + 0.005):
		current = "[color=#f2c583]%s[/color]" % current
	return "[cell]%s[/cell][cell]%s[/cell][cell]%s[/cell]" % [title, current, reference]


func _format_range(values: Array[float], decimal: bool) -> String:
	if values.is_empty(): return "暂无参考"
	var low := _number(values.min(), decimal)
	var high := _number(values.max(), decimal)
	return low if low == high else "%s～%s" % [low, high]


func _number(value: float, decimal: bool) -> String:
	return "%.2f" % value if decimal else str(roundi(value))


func _pool_error(pool: Array, day: int, tutorial: bool, pack: String, publishing: bool) -> String:
	var minimum := Catalog.ENCOUNTER_CHOICES if publishing else 1
	if pool.size() > Catalog.MAX_LINEUPS: return "本关最多保存 %d 套阵容" % Catalog.MAX_LINEUPS
	if pool.size() < minimum: return "本关至少需要 %d 套阵容" % minimum
	var names := {}
	var ids := {}
	for lineup: Variant in pool:
		if not lineup is Dictionary: return "阵容格式无效"
		var selection := Metrics.prepare(lineup, registry, content, day, tutorial, roundi(seed_edit.value), pack)
		if selection.has("error") and (publishing or not selection.get("missing_candidate", false)):
			return "%s · %s" % [lineup.get("name", "未命名"), selection.error]
		var label := String(lineup.name).strip_edges()
		if names.has(label) or ids.has(lineup.id): return "同关卡的阵容名称和编号须各自唯一"
		names[label] = true
		ids[lineup.id] = true
	return ""


func _choose_import() -> void:
	var picker := FileDialog.new()
	picker.name = "LineupImportPicker"
	picker.title = "导入关卡配置"
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	picker.filters = PackedStringArray(["*.json ; 关卡配置"])
	picker.file_selected.connect(_preview_import, CONNECT_DEFERRED)
	picker.visibility_changed.connect(func():
		if not picker.visible: picker.queue_free())
	add_child(picker)
	var downloads := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	if DirAccess.dir_exists_absolute(downloads): picker.current_dir = downloads
	picker.popup_centered_clamped(Vector2i(820, 520))


func _preview_import(path: String) -> void:
	var document := Catalog.read_document(path)
	if document.get("version") != 1 or not document.get("levels") is Dictionary or document.levels.is_empty():
		_status.text = "导入失败，请选择导出的关卡配置 JSON（版本 1）"
		return
	var levels: Dictionary = document.levels
	var summary: PackedStringArray = []
	var total := 0
	var first := Vector2i(-1, -1)
	# 使用选择器的关卡范围验证整份文件，确认前不切换当前编辑会话。
	for index: int in region_picker.item_count:
		var region: Dictionary = region_picker.get_item_metadata(index)
		for offset: int in region.count:
			var day := (int(region.floor) - 1) * ShortMazeRunState.DAYS + offset + 1
			var key := Catalog.level_key(day, region.tutorial, region.pack)
			if not levels.has(key): continue
			var title := Catalog.level_name(day, region.tutorial, region.pack)
			var pool: Variant = levels[key]
			var error := _pool_error(pool, day, region.tutorial, region.pack, true) if pool is Array else "阵容列表格式无效"
			if not error.is_empty():
				_status.text = "导入失败 · %s · %s" % [title, error]
				return
			if summary.is_empty(): first = Vector2i(index, offset)
			total += pool.size()
			summary.append("%s（%d 套）" % [title, pool.size()])
	if summary.size() != levels.size():
		_status.text = "导入失败，文件含无法识别的关卡"
		return
	_status.text = ""
	var dialog := ConfirmationDialog.new()
	dialog.name = "ConfirmLineupImport"
	dialog.title = "导入 %d 关，共 %d 套阵容" % [levels.size(), total]
	dialog.ok_button_text = "导入草稿"
	dialog.cancel_button_text = "取消"
	var body := VBoxContainer.new()
	dialog.add_child(body)
	_label(body, "以下关卡的草稿和未保存编辑将被替换。其他关卡和正式配置不变。")
	var list := ItemList.new()
	list.custom_minimum_size = Vector2(500, mini(260, 32 * summary.size() + 12))
	for line: String in summary: list.add_item(line)
	body.add_child(list)
	dialog.confirmed.connect(_import_levels.bind(levels, first, total))
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()


func _import_levels(levels: Dictionary, first: Vector2i, total: int) -> void:
	var next := _drafts.duplicate(true)
	next.merge(levels, true)
	var error := Catalog.write_document(draft_path, next)
	if error != OK:
		_status.text = "导入失败，无法写入草稿（%d）" % error
		return
	_drafts = next
	for key: String in levels: _sessions.erase(key)
	_select_region(first.x, first.y)
	_status.text = "已导入草稿 · %d 关，共 %d 套阵容" % [levels.size(), total]


func _save_draft() -> bool:
	_capture_changes()
	var error := _pool_error(_lineups, _day, _tutorial, _pack, false)
	if not error.is_empty():
		_status.text = error
		return false
	var next := _drafts.duplicate(true)
	next[Catalog.level_key(_day, _tutorial, _pack)] = _lineups.duplicate(true)
	var write_error := Catalog.write_document(draft_path, next)
	if write_error != OK:
		_status.text = "草稿保存失败（%d）" % write_error
		return false
	_drafts = next
	_status.text = "%s · 已保存 %d 套阵容" % [Catalog.level_name(_day, _tutorial, _pack), _lineups.size()]
	return true


func _export_level() -> void:
	_capture_changes()
	var error := _pool_error(_lineups, _day, _tutorial, _pack, true)
	if not error.is_empty():
		_status.text = error
		return
	var levels := _published.duplicate(true)
	var previous := Catalog.read_document(export_path)
	if previous.get("version") == 1 and previous.get("levels") is Dictionary: levels.merge(previous.levels, true)
	levels[Catalog.level_key(_day, _tutorial, _pack)] = _lineups.duplicate(true)
	var write_error := Catalog.write_document(export_path, levels)
	_status.text = "已导出\n" + ProjectSettings.globalize_path(export_path) if write_error == OK else "导出失败（%d）" % write_error


func _request_trial() -> void:
	_capture_changes()
	if workspace.editing_enemy():
		# 管理页的试打入口先打开可摆放我方角色的战场。
		if workspace.table.collection_bookmark_active:
			workspace.table.toggle_recent_bookmark()
		workspace.toggle_view()
	_refresh_view_controls()


func _start_trial(auto_run: bool = true) -> bool:
	if workspace.editing_enemy() or workspace.trial_is_open() or workspace.shape_is_open(): return false
	var table: Control = workspace.table
	if not workspace.has_trial_formation():
		_trial_status.text = EMPTY_PLAYER_HINT
		return false
	_capture_changes()
	var prepared := _prepare(_working)
	if prepared.has("error"):
		_trial_status.text = prepared.error
		return false
	workspace.prepare_trial(prepared, floori(float(_day - 1) / ShortMazeRunState.DAYS) + 1)
	_detail.hide()
	table._close_card_inspection(true)
	table._close_toolbox_inspection(false)
	_trial_status.text = "试打进行中"
	if not table.start_battle(roundi(seed_edit.value), auto_run):
		_trial_status.text = "无法开始试打"
		return false
	_refresh_view_controls()
	return true


func _show_trial_result(result: BattleController.Result) -> void:
	match result:
		BattleController.Result.PLAYER_VICTORY: _trial_status.text = "试打胜利"
		BattleController.Result.PLAYER_DEFEAT: _trial_status.text = "试打失败"
		_: _trial_status.text = "试打平局"
	_refresh_view_controls()


func _return_to_formation() -> void:
	if not workspace.table.restart_battle():
		_trial_status.text = "无法恢复布阵"
		return
	workspace.table.play_area_label.text = ""
	_trial_status.text = ""
	_refresh_view_controls()


func _close_editor() -> void:
	if workspace.trial_is_open(): _return_to_formation()
	_capture_changes()
	hide()


func _refresh_view_controls() -> void:
	var fighting := workspace.trial_is_open()
	_toolbar.position.y = 101 if fighting else 341 # 试打按钮在敌方资源板上方，避开中央时间条
	_switch_button.text = "我方布阵  Tab" if workspace.editing_enemy() else "敌方战场  Tab"
	_switch_button.visible = not fighting
	_start_button.visible = not fighting and workspace.player_view
	_return_button.visible = fighting
	if not fighting:
		if not workspace.has_trial_formation(): _trial_status.text = EMPTY_PLAYER_HINT
		elif _trial_status.text == EMPTY_PLAYER_HINT: _trial_status.text = ""
	_battle_status.text = _trial_status.text
	_battle_status.visible = fighting
	_trial_status.visible = not fighting and workspace.player_view
	_summary.visible = not fighting


func _button(parent: Control, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _label(parent: Control, title: String) -> Label:
	var label := Label.new()
	label.text = title
	parent.add_child(label)
	return label


func _line_edit(parent: Control, title: String, width: float) -> LineEdit:
	var edit := LineEdit.new()
	edit.placeholder_text = title
	edit.custom_minimum_size.x = width
	parent.add_child(edit)
	return edit
