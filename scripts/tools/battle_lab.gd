class_name BattleLab
extends Control

## 可视化战斗实验室：编辑测试输入、驱动正式控制器、观察分层事件，
## 并把同一份场景用于保存、自动断言和批量组合回归。

signal close_requested

const CrtProjection = preload("res://scripts/ui/crt_projection.gd")
const BattleLabScenario = preload("res://scripts/tools/battle_lab_scenario.gd")
const BattleLabEffectLibrary = preload("res://scripts/tools/battle_lab_effect_library.gd")
const BattleController = preload("res://scripts/battle/battle_controller.gd")
const BattleLogEntry = preload("res://scripts/battle/battle_log_entry.gd")
const BattleFormulaPresenter = preload("res://scripts/battle/battle_formula_presenter.gd")
const BattleElementResolver = preload("res://scripts/battle/battle_element_resolver.gd")
const BattleAttackEffectProfiles = preload("res://scripts/battle/battle_attack_effect_profiles.gd")
const BattleAttackTrailRenderer = preload("res://scripts/battle/battle_attack_trail_renderer.gd")
const LineupEditor = preload("res://scripts/tools/enemy_lineup_editor.gd")
const BOARD_SLOT_SCENE: PackedScene = preload("res://scenes/ui/BoardSlot.tscn")
const BATTLE_LOG_FONT: Font = preload("res://assets/fonts/chill_7.ttf")
const SCENARIO_SAVE_PATH := "user://battle_lab_scenario.json"
const ACTION_NAMES: Array[String] = ["近战", "远程", "法术", "治疗", "防御"]
const ELEMENT_NAMES: Array[String] = ["火", "水", "木", "光", "暗"]
const RACE_NAMES: Array[String] = ["人类", "精灵", "矮人", "造物", "元素", "亡灵", "魔族", "野兽", "植物", "无种族"]
const PRESET_IDS: Array[StringName] = [&"light_water", &"wood_fire", &"fire_heal", &"water_boundary", &"light_targets"]
const PRESET_NAMES: Array[String] = ["3光＋2水", "2木＋2火", "五火治疗", "五水边界", "五光目标不足"]
const SPEED_VALUES: Array[float] = [1.0, 2.0, 3.0] # 实验室连续播放可选择的战斗时间倍率
const SIDE_DRAWER_WIDTH: float = 282.0 # 左右配置抽屉展开后的宽度，不再永久挤占中央战场
const CARD_PREVIEW_SCALE: float = 1.0 # 战斗实验室按正式卡牌原始尺寸显示，便于读取图标与数值
const CARD_PREVIEW_CONTENT_HEIGHT: float = 150.0 # 含 136 像素卡面与牌型标签的正式小队视觉高度
const OUTPUT_DRAWER_HEIGHT: float = 245.0 # 底部日志抽屉展开后的高度
const DRAWER_TOP_OFFSET: float = 56.0 # 侧抽屉避开顶部工具栏的距离
const DRAWER_EDGE_MARGIN: float = 12.0 # 弹出抽屉与画布边缘之间的间距
const FORMULA_POPUP_MIN_WIDTH: float = 210.0 # 实验室公式弹窗的最小阅读宽度
const FORMULA_POPUP_MAX_WIDTH: float = 340.0 # 实验室公式弹窗允许的最大内容宽度
const FORMULA_POPUP_MAX_HEIGHT: float = 300.0 # 实验室公式弹窗允许的最大内容高度
const FORMULA_POPUP_CONTENT_PADDING := Vector2(18.0, 18.0) # 弹窗两侧各 9 像素内边距的合计尺寸
const FORMULA_POPUP_MOUSE_GAP: float = 10.0 # 公式弹窗与鼠标之间的垂直间距
const EFFECT_LAYER_Z_INDEX: int = 1200 # 战斗特效覆盖卡面，但仍位于配置抽屉与公式弹窗之下
const FIRE_BACKGROUND_Z_INDEX: int = -10 # 与正式战斗一致，火团在卡后，前景火舌与瞬白仍在卡前
const EFFECT_IMPACT_RADIUS := Vector2(24.0, 32.0) # 命中菱形脉冲的横纵半径
const EFFECT_COLOR_NONE := Color("ffffff") # 无元素组合时的攻击颜色
const EFFECT_COLOR_LIGHT := Color("ffd70f") # 光元素攻击颜色
const EFFECT_COLOR_DARK := Color("b05dff") # 暗元素攻击颜色
const EFFECT_COLOR_FIRE := Color("e51414") # 火元素攻击颜色
const EFFECT_COLOR_WATER := Color("0095ff") # 水元素攻击颜色
const EFFECT_COLOR_WOOD := Color("3ac330") # 木元素攻击颜色

var scenario: BattleLabScenario
var battle_controller: BattleController
var _side_controls: Dictionary = {}
var _selected_slot: Dictionary = {"player": 0, "enemy": 0}
var _loading_editor: bool = false
var _playing: bool = false
var _paused: bool = true
var _speed_index: int = 0
var _log_entries: Array[BattleLogEntry] = []
var _log_by_group: Dictionary = {}
var _trace_lines: Array[String] = []
var _battle_state_slots: Dictionary = {}
var _visuals_enabled: bool = true
var _fire_burn_visuals: Dictionary = {}
var _lineup_editor: LineupEditor

var scenario_name_edit: LineEdit
var preset_option: OptionButton
var seed_spin: SpinBox
var max_batches_spin: SpinBox
var expected_option: OptionButton
var speed_button: Button
var pause_button: Button
var status_label: Label
var validation_label: Label
var battle_log_text: RichTextLabel
var trace_text: RichTextLabel
var report_text: RichTextLabel
var state_rows: Dictionary = {}
var formula_popup: PanelContainer
var formula_popup_text: RichTextLabel
var _formula_popup_hide_generation: int = 0
var player_drawer: Control
var enemy_drawer: Control
var output_drawer: Control
var player_drawer_button: Button
var enemy_drawer_button: Button
var output_drawer_button: Button
var battle_effect_layer: Control
var _lab_interface: Control


func _ready() -> void:
	var lab_theme := Theme.new()
	lab_theme.default_font = BATTLE_LOG_FONT
	lab_theme.default_font_size = 14
	theme = lab_theme
	_build_interface()
	battle_controller = BattleController.new() as BattleController
	battle_controller.name = "BattleLabController"
	add_child(battle_controller)
	battle_controller.battle_initialized.connect(_refresh_state_view)
	battle_controller.formation_changed.connect(_sync_battle_formation_positions)
	battle_controller.states_changed.connect(_on_states_changed)
	battle_controller.action_resolved.connect(_on_action_resolved)
	battle_controller.projectile_launched.connect(_on_projectile_launched)
	battle_controller.effect_resolved.connect(_on_effect_resolved)
	battle_controller.damage_applied.connect(_on_damage_applied)
	battle_controller.direct_damage_resolved.connect(_on_direct_damage_resolved)
	battle_controller.effect_trace_emitted.connect(_on_effect_trace_emitted)
	battle_controller.battle_finished.connect(_on_battle_finished)
	scenario = BattleLabScenario.create_default()
	_load_scenario_into_controls()
	set_process(true)


func _process(delta: float) -> void:
	_sync_fire_burn_visuals()
	if _playing and not _paused and battle_controller.is_running():
		battle_controller.advance_time(delta * SPEED_VALUES[_speed_index])
		_refresh_status()


func _exit_tree() -> void:
	if is_instance_valid(battle_controller):
		battle_controller.clear_battle()


func _build_interface() -> void:
	_lab_interface = Control.new()
	_lab_interface.name = "LabInterface"
	_lab_interface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_lab_interface)
	_lab_interface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.color = Color("10161d")
	background.mouse_filter = Control.MOUSE_FILTER_STOP
	_lab_interface.add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	_lab_interface.add_child(margin)
	var root_layout := VBoxContainer.new()
	root_layout.add_theme_constant_override("separation", 8)
	margin.add_child(root_layout)
	root_layout.add_child(_build_top_bar())

	var observer := _build_battle_observer()
	observer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_layout.add_child(observer)
	battle_effect_layer = Control.new()
	battle_effect_layer.name = "BattleEffectLayer"
	battle_effect_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	battle_effect_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battle_effect_layer.z_index = EFFECT_LAYER_Z_INDEX
	_lab_interface.add_child(battle_effect_layer)
	_build_drawers()
	_build_formula_popup()


func _build_top_bar() -> Control:
	var bar := HBoxContainer.new()
	bar.custom_minimum_size.y = 38.0
	bar.add_theme_constant_override("separation", 7)
	var back := Button.new()
	back.text = "← 返回"
	back.custom_minimum_size.x = 92.0
	back.pressed.connect(func() -> void: close_requested.emit())
	bar.add_child(back)
	var title := Label.new()
	title.text = "战斗实验室"
	title.add_theme_font_size_override("font_size", 22)
	title.custom_minimum_size.x = 104.0
	bar.add_child(title)
	scenario_name_edit = LineEdit.new()
	scenario_name_edit.placeholder_text = "场景名称"
	scenario_name_edit.custom_minimum_size.x = 126.0
	bar.add_child(scenario_name_edit)
	preset_option = OptionButton.new()
	preset_option.custom_minimum_size.x = 108.0
	for index: int in PRESET_NAMES.size():
		preset_option.add_item(PRESET_NAMES[index], index)
	bar.add_child(preset_option)
	var apply_preset := Button.new()
	apply_preset.text = "应用预设"
	apply_preset.pressed.connect(_on_apply_preset_pressed)
	bar.add_child(apply_preset)
	var save_button := Button.new()
	save_button.text = "保存配置"
	save_button.pressed.connect(_save_scenario)
	bar.add_child(save_button)
	var load_button := Button.new()
	load_button.text = "载入配置"
	load_button.pressed.connect(_load_saved_scenario)
	bar.add_child(load_button)
	player_drawer_button = _make_drawer_button("我方配置")
	player_drawer_button.toggled.connect(func(open: bool) -> void: _set_drawer_open("player", open))
	bar.add_child(player_drawer_button)
	enemy_drawer_button = _make_drawer_button("敌方配置")
	enemy_drawer_button.toggled.connect(func(open: bool) -> void: _set_drawer_open("enemy", open))
	bar.add_child(enemy_drawer_button)
	var lineups := Button.new()
	lineups.name = "EncounterLineupsButton"
	lineups.text = "关卡阵容"
	lineups.pressed.connect(_open_lineup_editor)
	bar.add_child(lineups)
	output_drawer_button = _make_drawer_button("日志与轨迹")
	output_drawer_button.toggled.connect(func(open: bool) -> void: _set_drawer_open("output", open))
	bar.add_child(output_drawer_button)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(spacer)
	return bar


func _open_lineup_editor() -> void:
	if _playing and not _paused: _toggle_pause()
	if not is_instance_valid(_lineup_editor):
		_lineup_editor = LineupEditor.new()
		_lineup_editor.name = "EnemyLineupEditor"
		add_child(_lineup_editor)
		_lineup_editor.visibility_changed.connect(func(): _lab_interface.visible = not _lineup_editor.visible)
		_lineup_editor.custom_enemy_requested.connect(_return_to_configuration_preview)
	_lineup_editor.show()
	_lab_interface.hide()


func close_lineup_layer() -> bool:
	return is_instance_valid(_lineup_editor) and _lineup_editor.visible and _lineup_editor.close_active_layer()


func get_visible_trial_table() -> Control:
	if not is_instance_valid(_lineup_editor) or not _lineup_editor.is_visible_in_tree():
		return null
	var workspace := _lineup_editor.workspace
	return workspace.table if workspace.trial_is_open() else null


func _make_drawer_button(label_text: String) -> Button:
	var button := Button.new()
	button.text = label_text
	button.toggle_mode = true
	return button


func _build_drawers() -> void:
	player_drawer = _build_side_editor("player", "我方阵容")
	_configure_side_drawer(player_drawer, true)
	_lab_interface.add_child(player_drawer)
	enemy_drawer = _build_side_editor("enemy", "敌方阵容")
	_configure_side_drawer(enemy_drawer, false)
	_lab_interface.add_child(enemy_drawer)
	output_drawer = _build_output_tabs()
	output_drawer.anchor_left = 0.0
	output_drawer.anchor_right = 1.0
	output_drawer.anchor_top = 1.0
	output_drawer.anchor_bottom = 1.0
	output_drawer.offset_left = DRAWER_EDGE_MARGIN
	output_drawer.offset_right = -DRAWER_EDGE_MARGIN
	output_drawer.offset_top = -OUTPUT_DRAWER_HEIGHT - DRAWER_EDGE_MARGIN
	output_drawer.offset_bottom = -DRAWER_EDGE_MARGIN
	output_drawer.z_index = 2000
	output_drawer.visible = false
	_lab_interface.add_child(output_drawer)


func _configure_side_drawer(drawer: Control, on_left: bool) -> void:
	drawer.anchor_left = 0.0 if on_left else 1.0
	drawer.anchor_right = 0.0 if on_left else 1.0
	drawer.anchor_top = 0.0
	drawer.anchor_bottom = 1.0
	if on_left:
		drawer.offset_left = DRAWER_EDGE_MARGIN
		drawer.offset_right = DRAWER_EDGE_MARGIN + SIDE_DRAWER_WIDTH
	else:
		drawer.offset_left = -DRAWER_EDGE_MARGIN - SIDE_DRAWER_WIDTH
		drawer.offset_right = -DRAWER_EDGE_MARGIN
	drawer.offset_top = DRAWER_TOP_OFFSET
	drawer.offset_bottom = -DRAWER_EDGE_MARGIN
	drawer.z_index = 2100
	drawer.visible = false


func _set_drawer_open(drawer_key: String, open: bool) -> void:
	var drawer: Control
	var button: Button
	match drawer_key:
		"player":
			drawer = player_drawer
			button = player_drawer_button
		"enemy":
			drawer = enemy_drawer
			button = enemy_drawer_button
		_:
			drawer = output_drawer
			button = output_drawer_button
	if drawer != null:
		drawer.visible = open
	if button != null and button.button_pressed != open:
		button.set_pressed_no_signal(open)


func _build_side_editor(side_key: String, title_text: String) -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = SIDE_DRAWER_WIDTH
	var style := StyleBoxFlat.new()
	style.bg_color = Color("19232d")
	style.border_color = Color("425466")
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.set_content_margin_all(9.0)
	panel.add_theme_stylebox_override("panel", style)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 5)
	panel.add_child(layout)
	var title := Label.new()
	title.text = title_text
	title.add_theme_font_size_override("font_size", 18)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(title)

	var slot_selector := OptionButton.new()
	for index: int in BattleLabScenario.SIDE_SLOT_COUNT:
		slot_selector.add_item("小队 %d" % (index + 1), index)
	layout.add_child(_labeled_row("编辑对象", slot_selector))
	var enabled := CheckBox.new()
	enabled.text = "启用该小队"
	layout.add_child(enabled)
	var name_edit := LineEdit.new()
	name_edit.placeholder_text = "小队名称"
	layout.add_child(_labeled_row("名称", name_edit))

	var row_option := OptionButton.new()
	row_option.add_item("前排", 0)
	row_option.add_item("后排", 1)
	var position_spin := _make_spin(0.0, float(BattleLabScenario.SIDE_SLOT_COUNT - 1), 1.0)
	var row_line := HBoxContainer.new()
	row_line.add_child(_fixed_label("排与位置", 72.0))
	row_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_line.add_child(row_option)
	position_spin.custom_minimum_size.x = 64.0
	row_line.add_child(position_spin)
	layout.add_child(row_line)

	var action_option := OptionButton.new()
	for index: int in ACTION_NAMES.size():
		action_option.add_item(ACTION_NAMES[index], index)
	layout.add_child(_labeled_row("行动方式", action_option))
	var race_option := OptionButton.new()
	for index: int in RACE_NAMES.size():
		race_option.add_item(RACE_NAMES[index], index)
	layout.add_child(_labeled_row("种族", race_option))
	var base_spin := _make_spin(0.0, 99.0, 1.0)
	var cooldown_spin := _make_spin(
		BattleRules.MINIMUM_COOLDOWN_SECONDS,
		BattleRules.MAXIMUM_ACTION_INTERVAL_SECONDS,
		0.1
	)
	layout.add_child(_double_spin_row("基础攻击力", base_spin, "冷却", cooldown_spin))
	var health_spin := _make_spin(1.0, 999.0, 1.0)
	var armor_spin := _make_spin(0.0, 999.0, 1.0)
	layout.add_child(_double_spin_row("生命", health_spin, "护甲", armor_spin))
	var effect_option := OptionButton.new()
	for preset: Dictionary in BattleLabEffectLibrary.PRESETS:
		effect_option.add_item(String(preset["name"]))
	layout.add_child(_labeled_row("测试效果", effect_option))
	var effect_description := Label.new()
	effect_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	effect_description.custom_minimum_size.y = 34.0
	effect_description.add_theme_color_override("font_color", Color("d9c878"))
	layout.add_child(effect_description)

	var rune_caption := Label.new()
	rune_caption.text = "可见符文顺序（无会被压缩）"
	rune_caption.add_theme_color_override("font_color", Color("d9c878"))
	layout.add_child(rune_caption)
	var rune_row := HBoxContainer.new()
	rune_row.add_theme_constant_override("separation", 3)
	var rune_options: Array[OptionButton] = []
	for _index: int in BattleLabScenario.MAX_VISIBLE_RUNES:
		var option := OptionButton.new()
		option.add_item("无", 0)
		for element_index: int in ELEMENT_NAMES.size():
			option.add_item(ELEMENT_NAMES[element_index], element_index + 1)
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rune_options.append(option)
		rune_row.add_child(option)
	layout.add_child(rune_row)
	var summary := Label.new()
	summary.text = "牌型：混沌"
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.add_theme_color_override("font_color", Color("9fd6ac"))
	layout.add_child(summary)

	_side_controls[side_key] = {
		"slot": slot_selector,
		"enabled": enabled,
		"name": name_edit,
		"row": row_option,
		"position": position_spin,
		"action": action_option,
		"race": race_option,
		"base": base_spin,
		"cooldown": cooldown_spin,
		"health": health_spin,
		"armor": armor_spin,
		"effect": effect_option,
		"effect_description": effect_description,
		"runes": rune_options,
		"summary": summary,
	}
	slot_selector.item_selected.connect(_on_slot_selected.bind(side_key))
	enabled.toggled.connect(func(_value: bool) -> void: _on_editor_changed(side_key))
	name_edit.text_changed.connect(func(_value: String) -> void: _on_editor_changed(side_key))
	row_option.item_selected.connect(func(_value: int) -> void: _on_editor_changed(side_key))
	position_spin.value_changed.connect(func(_value: float) -> void: _on_editor_changed(side_key))
	action_option.item_selected.connect(func(_value: int) -> void: _on_editor_changed(side_key))
	race_option.item_selected.connect(func(_value: int) -> void: _on_editor_changed(side_key))
	for spin: SpinBox in [base_spin, cooldown_spin, health_spin, armor_spin]:
		spin.value_changed.connect(func(_value: float) -> void: _on_editor_changed(side_key))
	effect_option.item_selected.connect(func(_value: int) -> void: _on_editor_changed(side_key))
	for option: OptionButton in rune_options:
		option.item_selected.connect(func(_value: int) -> void: _on_editor_changed(side_key))
	return panel


func _build_battle_observer() -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color("111a22")
	style.border_color = Color("695d37")
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.set_content_margin_all(4.0)
	panel.add_theme_stylebox_override("panel", style)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 2)
	panel.add_child(layout)

	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 4)
	seed_spin = _make_spin(0.0, 999999999.0, 1.0)
	seed_spin.custom_minimum_size.x = 118.0
	max_batches_spin = _make_spin(1.0, 999.0, 1.0)
	max_batches_spin.custom_minimum_size.x = 72.0
	expected_option = OptionButton.new()
	expected_option.add_item("任意结果", 0)
	expected_option.add_item("预期我方胜利", BattleController.Result.PLAYER_VICTORY)
	expected_option.add_item("预期我方失败", BattleController.Result.PLAYER_DEFEAT)
	expected_option.add_item("预期平局", BattleController.Result.DRAW)
	toolbar.add_child(_fixed_label("种子", 38.0))
	toolbar.add_child(seed_spin)
	toolbar.add_child(_fixed_label("批次上限", 64.0))
	toolbar.add_child(max_batches_spin)
	expected_option.custom_minimum_size.x = 120.0
	toolbar.add_child(expected_option)

	var controls := toolbar
	for button_data: Dictionary in [
		{"text": "开始", "call": _start_battle},
		{"text": "重置同种子", "call": _start_battle},
		{"text": "单步批次", "call": _step_batch},
	]:
		var button := Button.new()
		button.text = String(button_data["text"])
		button.pressed.connect(button_data["call"] as Callable)
		controls.add_child(button)
	pause_button = Button.new()
	pause_button.text = "暂停"
	pause_button.pressed.connect(_toggle_pause)
	controls.add_child(pause_button)
	speed_button = Button.new()
	speed_button.text = "速度 1×"
	speed_button.pressed.connect(_cycle_speed)
	controls.add_child(speed_button)
	var new_seed := Button.new()
	new_seed.text = "新种子"
	new_seed.pressed.connect(_use_new_seed)
	controls.add_child(new_seed)
	var assertion := Button.new()
	assertion.text = "运行并校验"
	assertion.pressed.connect(_run_assertion)
	controls.add_child(assertion)
	var matrix := Button.new()
	matrix.text = "批量组合"
	matrix.pressed.connect(_run_combination_matrix)
	controls.add_child(matrix)

	status_label = Label.new()
	status_label.text = "尚未开始"
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	controls.add_child(status_label)
	validation_label = Label.new()
	validation_label.text = "配置就绪"
	validation_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	validation_label.add_theme_color_override("font_color", Color("9fd6ac"))
	validation_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	validation_label.visible = false
	controls.add_child(validation_label)
	layout.add_child(toolbar)

	for row_key: String in ["enemy_back", "enemy_front", "player_front", "player_back"]:
		var row_panel := PanelContainer.new()
		row_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var row_style := StyleBoxFlat.new()
		row_style.bg_color = Color("1a2833") if row_key.begins_with("enemy") else Color("1b2d2a")
		row_style.set_corner_radius_all(3)
		row_style.set_content_margin_all(0.0)
		row_panel.add_theme_stylebox_override("panel", row_style)
		var row_layout := HBoxContainer.new()
		row_layout.add_theme_constant_override("separation", 4)
		var caption := Label.new()
		caption.text = {"enemy_back": "敌后", "enemy_front": "敌前", "player_front": "我前", "player_back": "我后"}[row_key]
		caption.custom_minimum_size.x = 35.0
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row_layout.add_child(caption)
		var cards := HBoxContainer.new()
		cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cards.add_theme_constant_override("separation", 4)
		cards.alignment = BoxContainer.ALIGNMENT_CENTER
		row_layout.add_child(cards)
		row_panel.add_child(row_layout)
		layout.add_child(row_panel)
		state_rows[row_key] = cards
	return panel


func _build_output_tabs() -> Control:
	var tabs := TabContainer.new()
	tabs.custom_minimum_size.y = OUTPUT_DRAWER_HEIGHT
	battle_log_text = _make_output_text("结构化日志")
	trace_text = _make_output_text("分层轨迹")
	report_text = _make_output_text("自动校验")
	tabs.add_child(battle_log_text)
	tabs.add_child(trace_text)
	tabs.add_child(report_text)
	battle_log_text.meta_hover_started.connect(_on_log_meta_hover_started)
	battle_log_text.meta_hover_ended.connect(_on_log_meta_hover_ended)
	return tabs


func _build_formula_popup() -> void:
	formula_popup = PanelContainer.new()
	formula_popup.name = "BattleLabFormulaPopup"
	formula_popup.visible = false
	formula_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	formula_popup.z_index = 4000
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.035, 0.043, 0.98)
	style.border_color = Color(0.86, 0.73, 0.39, 0.95)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(9.0)
	formula_popup.add_theme_stylebox_override("panel", style)
	_lab_interface.add_child(formula_popup)
	formula_popup_text = RichTextLabel.new()
	formula_popup_text.fit_content = false
	formula_popup_text.scroll_active = true
	formula_popup_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	formula_popup_text.add_theme_font_override("normal_font", BATTLE_LOG_FONT)
	formula_popup_text.add_theme_font_size_override("normal_font_size", 12)
	formula_popup_text.add_theme_color_override("default_color", Color("e8eee5"))
	formula_popup.add_child(formula_popup_text)
	formula_popup.mouse_entered.connect(_on_formula_popup_mouse_entered)
	formula_popup.mouse_exited.connect(_schedule_formula_popup_hide)


func _load_scenario_into_controls() -> void:
	_loading_editor = true
	scenario_name_edit.text = scenario.scenario_name
	seed_spin.value = scenario.random_seed
	max_batches_spin.value = scenario.max_batches
	_speed_index = _closest_speed_index(scenario.speed_multiplier)
	speed_button.text = "速度 %d×" % int(SPEED_VALUES[_speed_index])
	expected_option.select(0)
	if scenario.expected_result >= 0:
		_select_option_by_id(expected_option, scenario.expected_result)
	for side_key: String in ["player", "enemy"]:
		_selected_slot[side_key] = 0
		var controls := _side_controls[side_key] as Dictionary
		(controls["slot"] as OptionButton).select(0)
	_loading_editor = false
	_load_editor("player")
	_load_editor("enemy")
	_validate_current_scenario()
	_return_to_configuration_preview()


func _load_editor(side_key: String) -> void:
	var specs := _get_side_specs(side_key)
	var spec := specs[int(_selected_slot[side_key])]
	var controls := _side_controls[side_key] as Dictionary
	_loading_editor = true
	(controls["enabled"] as CheckBox).button_pressed = bool(spec.get("enabled", false))
	(controls["name"] as LineEdit).text = String(spec.get("name", "实验小队"))
	(controls["row"] as OptionButton).select(1 if String(spec.get("row", "front")) == "back" else 0)
	(controls["position"] as SpinBox).value = int(spec.get("position", 0))
	_select_option_by_id(controls["action"] as OptionButton, int(spec.get("action", CardData.ActionType.MELEE)))
	_select_option_by_id(controls["race"] as OptionButton, int(spec.get("race", CardData.RaceType.HUMAN)))
	(controls["base"] as SpinBox).value = int(spec.get("base_value", 10))
	(controls["cooldown"] as SpinBox).value = float(spec.get("cooldown", 2.0))
	(controls["health"] as SpinBox).value = int(spec.get("health", 100))
	(controls["armor"] as SpinBox).value = int(spec.get("armor", 0))
	var effect_id := StringName(spec.get("effect_card", BattleLabEffectLibrary.NONE))
	(controls["effect"] as OptionButton).select(BattleLabEffectLibrary.get_option_index(effect_id))
	(controls["effect_description"] as Label).text = BattleLabEffectLibrary.get_description(effect_id)
	var runes: Array = spec.get("runes", []) as Array
	var rune_options := controls["runes"] as Array[OptionButton]
	for index: int in rune_options.size():
		var selected_id := int(runes[index]) + 1 if index < runes.size() else 0
		_select_option_by_id(rune_options[index], selected_id)
	_loading_editor = false
	_refresh_editor_summary(side_key)


func _commit_editor(side_key: String) -> void:
	if _loading_editor or scenario == null:
		return
	var controls := _side_controls[side_key] as Dictionary
	var runes: Array[int] = []
	for option: OptionButton in controls["runes"] as Array[OptionButton]:
		var element := option.get_selected_id() - 1
		if element >= 0:
			runes.append(element)
	var spec := {
		"enabled": (controls["enabled"] as CheckBox).button_pressed,
		"name": (controls["name"] as LineEdit).text,
		"row": "back" if (controls["row"] as OptionButton).selected == 1 else "front",
		"position": roundi((controls["position"] as SpinBox).value),
		"action": (controls["action"] as OptionButton).get_selected_id(),
		"race": (controls["race"] as OptionButton).get_selected_id(),
		"base_value": roundi((controls["base"] as SpinBox).value),
		"cooldown": (controls["cooldown"] as SpinBox).value,
		"health": roundi((controls["health"] as SpinBox).value),
		"armor": roundi((controls["armor"] as SpinBox).value),
		"effect_card": String(BattleLabEffectLibrary.get_preset_id((controls["effect"] as OptionButton).selected)),
		"runes": runes,
	}
	_get_side_specs(side_key)[int(_selected_slot[side_key])] = spec


func _commit_global_controls() -> void:
	_commit_editor("player")
	_commit_editor("enemy")
	scenario.scenario_name = scenario_name_edit.text
	scenario.random_seed = roundi(seed_spin.value)
	scenario.speed_multiplier = SPEED_VALUES[_speed_index]
	scenario.max_batches = roundi(max_batches_spin.value)
	scenario.expected_result = -1 if expected_option.selected == 0 else expected_option.get_selected_id()


func _on_slot_selected(slot_index: int, side_key: String) -> void:
	if _loading_editor:
		return
	_commit_editor(side_key)
	_selected_slot[side_key] = slot_index
	_load_editor(side_key)


func _on_editor_changed(side_key: String) -> void:
	if _loading_editor:
		return
	_commit_editor(side_key)
	_refresh_editor_summary(side_key)
	_validate_current_scenario()
	_return_to_configuration_preview()


func _refresh_editor_summary(side_key: String) -> void:
	var controls := _side_controls[side_key] as Dictionary
	var spec := _get_side_specs(side_key)[int(_selected_slot[side_key])]
	var squad: SquadData = BattleLabScenario._build_squad(spec, "preview")
	var pattern := squad.get_rune_pattern_result()
	var rune_names: Array[String] = []
	for rune: CardData.ElementType in pattern.visible_runes:
		if int(rune) >= 0:
			rune_names.append(ELEMENT_NAMES[int(rune)])
	(controls["summary"] as Label).text = "牌型：%s　可见：%s　堆叠：%d 卡" % [pattern.get_pattern_name(), "".join(rune_names) if not rune_names.is_empty() else "无", squad.get_card_count()]
	var effect_id := StringName(spec.get("effect_card", BattleLabEffectLibrary.NONE))
	(controls["effect_description"] as Label).text = BattleLabEffectLibrary.get_description(effect_id)


func _validate_current_scenario() -> bool:
	if scenario == null:
		return false
	var errors := scenario.validate()
	if errors.is_empty():
		validation_label.text = "配置就绪：正式规则可运行"
		validation_label.visible = false
		validation_label.add_theme_color_override("font_color", Color("9fd6ac"))
		return true
	validation_label.text = "；".join(errors)
	validation_label.visible = true
	validation_label.add_theme_color_override("font_color", Color("f19a8a"))
	return false


func _start_battle() -> void:
	_commit_global_controls()
	if not _validate_current_scenario():
		return
	_clear_outputs()
	battle_controller.use_projectile_timing = true
	battle_controller.set_battle_speed_multiplier(SPEED_VALUES[_speed_index])
	battle_controller.start_battle(scenario.build_player_formation(), scenario.build_enemy_formation(), scenario.random_seed, false)
	_register_effect_test_cards(true)
	_playing = true
	_paused = false
	pause_button.text = "暂停"
	_update_live_state_visuals()
	_refresh_status()


func _toggle_pause() -> void:
	if not _playing:
		_start_battle()
		return
	_paused = not _paused
	pause_button.text = "继续" if _paused else "暂停"
	_set_effect_flights_paused(_paused)
	_refresh_status()


func _step_batch() -> void:
	if not _playing or battle_controller.get_all_states().is_empty():
		_start_battle()
	_paused = true
	pause_button.text = "继续"
	if battle_controller.is_running():
		var starting_batch := battle_controller.batch_count
		var event_steps := 0
		while (
			battle_controller.is_running()
			and battle_controller.batch_count == starting_batch
			and event_steps < 8
		):
			battle_controller.resolve_next_batch()
			event_steps += 1
	_update_live_state_visuals()
	_refresh_status()


func _cycle_speed() -> void:
	_speed_index = (_speed_index + 1) % SPEED_VALUES.size()
	speed_button.text = "速度 %d×" % int(SPEED_VALUES[_speed_index])
	if scenario != null:
		scenario.speed_multiplier = SPEED_VALUES[_speed_index]
	if battle_controller != null:
		battle_controller.set_battle_speed_multiplier(SPEED_VALUES[_speed_index])
	if is_instance_valid(battle_effect_layer):
		for child: Node in battle_effect_layer.get_children():
			if BattleAttackTrailRenderer.is_flight_root(child):
				BattleAttackTrailRenderer.set_flight_speed(child, SPEED_VALUES[_speed_index])


func _use_new_seed() -> void:
	seed_spin.value = int(Time.get_ticks_usec() % 1000000000)
	if scenario != null:
		scenario.random_seed = roundi(seed_spin.value)


func _on_apply_preset_pressed() -> void:
	scenario = BattleLabScenario.create_preset(PRESET_IDS[preset_option.selected])
	_load_scenario_into_controls()
	_clear_outputs()
	status_label.text = "已应用预设：%s" % scenario.scenario_name


func _save_scenario() -> void:
	_commit_global_controls()
	var file := FileAccess.open(SCENARIO_SAVE_PATH, FileAccess.WRITE)
	if file == null:
		validation_label.text = "保存失败：无法写入用户目录"
		validation_label.visible = true
		return
	file.store_string(JSON.stringify(scenario.to_dictionary(), "\t"))
	validation_label.text = "已保存：%s" % SCENARIO_SAVE_PATH
	validation_label.visible = true
	validation_label.add_theme_color_override("font_color", Color("9fd6ac"))


func _load_saved_scenario() -> void:
	if not FileAccess.file_exists(SCENARIO_SAVE_PATH):
		validation_label.text = "尚未保存过实验室配置"
		validation_label.visible = true
		return
	var file := FileAccess.open(SCENARIO_SAVE_PATH, FileAccess.READ)
	var parsed: Variant = JSON.parse_string(file.get_as_text()) if file != null else null
	if not (parsed is Dictionary):
		validation_label.text = "载入失败：配置文件格式无效"
		validation_label.visible = true
		return
	scenario = BattleLabScenario.from_dictionary(parsed as Dictionary)
	_load_scenario_into_controls()
	_clear_outputs()
	validation_label.text = "已载入：%s" % scenario.scenario_name
	validation_label.visible = true


func _on_states_changed() -> void:
	_update_live_state_visuals()
	_sync_fire_burn_visuals()
	_refresh_status()


func _on_effect_resolved(event: BattleEffectEvent) -> void:
	var entry := _log_by_group.get(event.group_id) as BattleLogEntry
	if entry == null:
		entry = BattleLogEntry.new()
		entry.group_id = event.group_id
		entry.timestamp = event.timestamp
		entry.source = event.source
		_log_by_group[event.group_id] = entry
		_log_entries.append(entry)
	entry.add_event(event)
	_trace_lines.append(_format_trace_line(event))
	_refresh_log_text()
	trace_text.text = "\n".join(_trace_lines)
	if _visuals_enabled and event.visual_kind in [&"fire_burn", &"fire_tick", &"fire_finish"]:
		_play_effect_visual(event)


func _on_action_resolved(
	actor: BattleSquadState,
	target: BattleSquadState,
	action_type: CardData.ActionType,
	amount: int
) -> void:
	if not _visuals_enabled:
		return
	var actor_slot := _battle_state_slots.get(actor) as BoardSlot
	var target_slot := _battle_state_slots.get(target) as BoardSlot
	var action_source := actor.get_action_source() if actor != null else null
	var target_source := target.get_effect_source() if target != null else null
	var action_name := action_source.get_action_type_name() if action_source != null else "行动"
	var target_name := target_source.display_name if target_source != null else "目标"
	if is_instance_valid(actor_slot):
		actor_slot.show_battle_action("%s → %s  %d" % [action_name, target_name, amount])
	if is_instance_valid(target_slot):
		var target_text := (
			"受到 %d" % amount
			if action_type in [CardData.ActionType.MELEE, CardData.ActionType.RANGED, CardData.ActionType.MAGIC]
			else "%s +%d" % [action_name, amount]
		)
		target_slot.show_battle_action(target_text, true)


func _on_direct_damage_resolved(
	state: BattleSquadState,
	source_id: StringName,
	amount: int
) -> void:
	if not _visuals_enabled:
		return
	var slot := _battle_state_slots.get(state) as BoardSlot
	if not is_instance_valid(slot):
		return
	var source_name := "疲劳" if source_id == BattleRules.FATIGUE_BUFF_ID else String(source_id)
	slot.show_battle_action("%s -%d" % [source_name, amount], true)


func _on_projectile_launched(event: BattleEffectEvent) -> void:
	if not _visuals_enabled or event == null or battle_controller == null:
		return
	var source_slot := _battle_state_slots.get(event.source) as BoardSlot
	var target_slot := _battle_state_slots.get(event.target) as BoardSlot
	if not is_instance_valid(target_slot) or not is_instance_valid(battle_effect_layer):
		return
	var visual_source_slot := source_slot
	if not event.is_base_action and event.visual_kind != &"dark_repeat":
		var anchor_slot := _battle_state_slots.get(event.anchor) as BoardSlot
		if is_instance_valid(anchor_slot):
			visual_source_slot = anchor_slot
	if not is_instance_valid(visual_source_slot):
		return
	if event.is_base_action:
		visual_source_slot.play_battle_action_lift(battle_controller.battle_speed_multiplier)
	var inverse := battle_effect_layer.get_global_transform_with_canvas().affine_inverse()
	var from_local := inverse * visual_source_slot.get_global_rect().get_center()
	var to_local := inverse * target_slot.get_global_rect().get_center()
	var points := PackedVector2Array([from_local, to_local])
	if visual_source_slot == target_slot:
		points = PackedVector2Array([
			from_local + Vector2(-18.0, 4.0),
			from_local + Vector2(0.0, -54.0),
			to_local,
		])
	if event.visual_kind == &"dark_repeat":
		var delta := to_local - from_local
		var normal := Vector2(-delta.y, delta.x).normalized() if not delta.is_zero_approx() else Vector2.UP
		var curve_offset := 28.0 + float(event.sequence_index) * 9.0
		var curve_direction := -1.0 if event.sequence_index % 2 == 1 else 1.0
		points = PackedVector2Array([
			from_local,
			(from_local + to_local) * 0.5 + normal * curve_offset * curve_direction,
			to_local,
		])
	var visual_kind := event.visual_kind if event.visual_kind != &"" else _action_visual_kind(event.action_type)
	var colors := _attack_element_colors(event.source) if event.is_base_action else {
		"head": _element_attack_color(event.element_type),
		"tail": _element_attack_color(event.element_type),
	}
	BattleAttackTrailRenderer.play(
		battle_effect_layer,
		points,
		BattleAttackEffectProfiles.get_profile(visual_kind),
		colors["head"],
		colors["tail"],
		func() -> void: _play_element_impact(to_local, visual_kind, colors["head"]),
		battle_controller.battle_speed_multiplier,
		event.projectile_speed_variant,
		event.projectile_impact_delay,
		event.sequence_index,
		inverse.basis_xform(target_slot.get_global_rect().size).y,
		Rect2(inverse * target_slot.get_global_rect().position, inverse.basis_xform(target_slot.get_global_rect().size))
	)


func _play_effect_visual(event: BattleEffectEvent) -> void:
	if event == null or not is_instance_valid(battle_effect_layer):
		return
	BattleFireVisual.play_event(event, _fire_burn_visuals, battle_controller, _battle_state_slots, battle_effect_layer, FIRE_BACKGROUND_Z_INDEX, EFFECT_LAYER_Z_INDEX)


func _on_damage_applied(armor: float, health: float, _event: BattleEffectEvent, target: BattleSquadState) -> void:
	if not _visuals_enabled or armor + health <= 0.0: return
	var slot := _battle_state_slots.get(target) as BoardSlot
	if is_instance_valid(slot): slot.play_battle_hit(battle_controller.battle_speed_multiplier)


func _sync_fire_burn_visuals() -> void:
	if not _visuals_enabled or battle_controller == null or battle_controller.get_all_states().is_empty():
		if not _fire_burn_visuals.is_empty(): BattleFireVisual.clear_targets(_fire_burn_visuals)
		return
	BattleFireVisual.sync_targets(_fire_burn_visuals, battle_controller, _battle_state_slots, battle_effect_layer, FIRE_BACKGROUND_Z_INDEX, EFFECT_LAYER_Z_INDEX)


func _action_visual_kind(action_type: CardData.ActionType) -> StringName:
	match action_type:
		CardData.ActionType.RANGED: return &"ranged_attack"
		CardData.ActionType.MAGIC: return &"magic_attack"
		CardData.ActionType.HEAL: return &"heal_action"
		CardData.ActionType.DEFENSE: return &"defense_action"
		_: return &"melee_attack"


func _attack_element_colors(actor: BattleSquadState) -> Dictionary:
	var result := {"head": EFFECT_COLOR_NONE, "tail": EFFECT_COLOR_NONE}
	if actor == null or actor.squad_data == null:
		return result
	var groups := BattleElementResolver.get_element_groups(actor.get_rune_pattern_result())
	if groups.is_empty():
		return result
	result["head"] = _element_attack_color(int(groups[0]["element"]))
	result["tail"] = (
		_element_attack_color(int(groups[1]["element"]))
		if groups.size() >= 2
		else result["head"]
	)
	return result


func _element_attack_color(element_type: int) -> Color:
	match element_type:
		CardData.ElementType.LIGHT: return EFFECT_COLOR_LIGHT
		CardData.ElementType.DARK: return EFFECT_COLOR_DARK
		CardData.ElementType.FIRE: return EFFECT_COLOR_FIRE
		CardData.ElementType.WATER: return EFFECT_COLOR_WATER
		CardData.ElementType.WOOD: return EFFECT_COLOR_WOOD
		_: return EFFECT_COLOR_NONE


func _play_element_impact(
	center: Vector2,
	kind: StringName,
	color_override: Color = Color.TRANSPARENT
) -> void:
	if not is_instance_valid(battle_effect_layer):
		return
	if BattleAttackTrailRenderer.is_sample_style(BattleAttackEffectProfiles.get_profile(kind)["mask_kind"]):
		return
	var pulse := Node2D.new()
	pulse.name = "ElementImpact"
	pulse.position = center
	pulse.scale = Vector2(0.55, 0.55)
	var diamond := Line2D.new()
	diamond.width = 3.0
	diamond.default_color = color_override if color_override.a > 0.0 else _effect_visual_color(kind)
	diamond.closed = true
	diamond.antialiased = false
	diamond.points = PackedVector2Array([
		Vector2(0.0, -EFFECT_IMPACT_RADIUS.y),
		Vector2(EFFECT_IMPACT_RADIUS.x, 0.0),
		Vector2(0.0, EFFECT_IMPACT_RADIUS.y),
		Vector2(-EFFECT_IMPACT_RADIUS.x, 0.0),
	])
	pulse.add_child(diamond)
	battle_effect_layer.add_child(pulse)
	var tween := pulse.create_tween()
	tween.set_parallel(true)
	var duration := float(BattleAttackEffectProfiles.get_profile(kind)["duration"])
	tween.tween_property(pulse, "scale", Vector2(1.2, 1.2), duration)
	tween.tween_property(pulse, "modulate:a", 0.0, duration)
	tween.set_parallel(false)
	tween.tween_callback(pulse.queue_free)


func _effect_visual_color(kind: StringName) -> Color:
	match kind:
		&"melee_attack": return Color(1.0, 0.30, 0.12, 0.96)
		&"ranged_attack": return Color(1.0, 0.72, 0.18, 0.96)
		&"magic_attack": return Color(0.36, 0.52, 1.0, 0.96)
		&"water_spread": return Color(0.20, 0.72, 1.0, 0.96)
		&"dark_repeat": return Color(0.72, 0.30, 1.0, 0.96)
		&"wood_pierce": return Color(0.32, 1.0, 0.40, 0.96)
		&"light_reflect": return Color(1.0, 0.96, 0.52, 1.0)
		&"fire_finish": return Color(1.0, 0.88, 0.42, 0.68)
		_: return Color(1.0, 0.32, 0.12, 0.48)


func _set_effect_flights_paused(paused: bool) -> void:
	if not is_instance_valid(battle_effect_layer):
		return
	for child: Node in battle_effect_layer.get_children():
		BattleAttackTrailRenderer.set_flight_paused(child, paused)


func _on_effect_trace_emitted(entry: BattleEffectTraceEntry) -> void:
	var source_name := _runtime_state_name(entry.source_runtime_id)
	var target_name := _runtime_state_name(entry.target_runtime_id)
	_trace_lines.append("[效果][t=%.3f] %s → %s　%s/%s　%s" % [
		BattleEventQueue.us_to_seconds(entry.logical_time_us),
		source_name,
		target_name,
		entry.effect_id,
		entry.phase,
		entry.result if entry.detail.is_empty() else "%s（%s）" % [entry.result, entry.detail],
	])
	trace_text.text = "\n".join(_trace_lines)


func _register_effect_test_cards(include_rush: bool) -> void:
	for side_key: String in ["player", "enemy"]:
		var specs := _get_side_specs(side_key)
		var states := battle_controller.player_states if side_key == "player" else battle_controller.enemy_states
		var state_index := 0
		for spec: Dictionary in specs:
			if not bool(spec.get("enabled", false)):
				continue
			if state_index >= states.size():
				break
			var source := states[state_index] as BattleSquadState
			var preset_id := StringName(spec.get("effect_card", BattleLabEffectLibrary.NONE))
			for definition: BattleEffectDefinition in BattleLabEffectLibrary.create_definitions(preset_id):
				battle_controller.effect_runtime.register_definition(
					definition,
					BattleEffectOwnerRef.for_state(source, BattleEffectDefinition.OwnerKind.MINION_CARD_INSTANCE)
				)
			state_index += 1
	if battle_controller.effect_runtime.bindings.is_empty():
		return
	if include_rush:
		battle_controller.effect_runtime.emit_trigger(BattleEffectDefinition.Trigger.RUSH)
	battle_controller.effect_runtime.emit_trigger(BattleEffectDefinition.Trigger.CONTINUOUS)
	battle_controller.effect_runtime.process_due(battle_controller.elapsed_seconds)


func _runtime_state_name(runtime_id: int) -> String:
	if runtime_id <= 0:
		return "系统"
	for state: BattleSquadState in battle_controller.get_all_states():
		if state.runtime_id == runtime_id:
			return state.get_action_source().display_name
	return "#%d" % runtime_id


func _on_battle_finished(_result: BattleController.Result) -> void:
	_playing = false
	_paused = true
	pause_button.text = "继续"
	_update_live_state_visuals()
	_refresh_status()


func _refresh_log_text() -> void:
	var lines: Array[String] = []
	for entry: BattleLogEntry in _log_entries:
		lines.append("[color=#7faec9][t=%s][/color] %s" % [BattleLogEntry.format_number(entry.timestamp), entry.to_bbcode()])
	battle_log_text.text = "\n".join(lines)


func _refresh_status() -> void:
	if battle_controller == null:
		return
	var result_name := _result_name(battle_controller.current_result)
	var play_state := "已暂停" if _paused and battle_controller.is_running() else ("播放中" if battle_controller.is_running() else "已结束")
	status_label.text = "%s　时间 %.2fs　批次 %d　种子 %d　结果 %s" % [play_state, battle_controller.elapsed_seconds, battle_controller.batch_count, scenario.random_seed if scenario != null else 0, result_name]


func _refresh_state_view() -> void:
	_battle_state_slots.clear()
	for row_value: Variant in state_rows.values():
		_clear_children(row_value as Control)
	if scenario == null:
		return
	if battle_controller != null and not battle_controller.get_all_states().is_empty():
		var live_by_row: Dictionary = {}
		for state: BattleSquadState in battle_controller.get_all_states():
			var row_key := String(state.row_key)
			if not live_by_row.has(row_key):
				live_by_row[row_key] = []
			(live_by_row[row_key] as Array).append(state)
		for row_key: String in live_by_row:
			var states := live_by_row[row_key] as Array
			states.sort_custom(func(left: BattleSquadState, right: BattleSquadState) -> bool: return left.formation_index < right.formation_index)
			for state: BattleSquadState in states:
				var row := state_rows[row_key] as HBoxContainer
				row.add_child(_make_squad_visual(state.squad_data, state))
				_update_state_visual(state, _battle_state_slots[state])
		return
	var preview_formations: Array[Dictionary] = []
	preview_formations.append_array(scenario.build_enemy_formation())
	preview_formations.append_array(scenario.build_player_formation())
	preview_formations.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
		var left_row := String(left["row_key"])
		var right_row := String(right["row_key"])
		return left_row < right_row if left_row != right_row else int(left["formation_index"]) < int(right["formation_index"])
	)
	for entry: Dictionary in preview_formations:
		var row_key := String(entry["row_key"])
		(state_rows[row_key] as HBoxContainer).add_child(_make_squad_visual(entry["squad_data"] as SquadData))


func _make_squad_visual(squad: SquadData, state: BattleSquadState = null) -> Control:
	var wrapper := Control.new()
	var visual_width := float(squad.get_display_width()) * CARD_PREVIEW_SCALE
	wrapper.custom_minimum_size = Vector2(visual_width, CARD_PREVIEW_CONTENT_HEIGHT * CARD_PREVIEW_SCALE)
	wrapper.set_meta("unscaled_squad_width", squad.get_display_width())
	var slot := BOARD_SLOT_SCENE.instantiate() as BoardSlot
	slot.name = "VirtualSquad"
	slot.scale = Vector2.ONE * CARD_PREVIEW_SCALE
	slot.set_squad_data(squad)
	wrapper.add_child(slot)
	if state == null:
		wrapper.tooltip_text = _format_configuration_tooltip(squad)
		var action_source := squad.get_action_source()
		var vitals_source := squad.get_vitals_source()
		var preview_cooldown := float(action_source.get_meta(
			"battle_lab_cooldown_seconds",
			action_source.cooldown_seconds
		))
		slot.call_deferred(
			"set_battle_status",
			vitals_source.max_health,
			vitals_source.armor,
			preview_cooldown,
			0,
			action_source.base_value
		)
		return wrapper
	_battle_state_slots[state] = slot
	var continuous_count := 0
	for status: Dictionary in battle_controller.active_continuous_effects:
		if status.get("target") == state:
			continuous_count += 1
	var runtime_effect_count := 0
	for instance: BattleEffectInstance in battle_controller.effect_runtime.active_instances:
		if instance.active and instance.target == state:
			runtime_effect_count += 1
	wrapper.tooltip_text = _format_state_tooltip(state, continuous_count)
	wrapper.tooltip_text += "\nD2-3实例 %d　热诚 %d　强化 %.1f" % [runtime_effect_count, state.get_zeal_layers(), state.modifiers.get_additive(BattleModifier.Stat.REINFORCEMENT)]
	return wrapper


func _sync_battle_formation_positions() -> void:
	var states := battle_controller.get_all_states()
	states.sort_custom(func(left: BattleSquadState, right: BattleSquadState) -> bool:
		return left.formation_index < right.formation_index
	)
	var placements: Array[Dictionary] = []
	var row_counts: Dictionary[HBoxContainer, int] = {}
	var changed_rows: Dictionary[HBoxContainer, bool] = {}
	for state: BattleSquadState in states:
		if not state.alive and not state.is_repairing:
			continue
		var slot := _battle_state_slots.get(state) as BoardSlot
		if not is_instance_valid(slot):
			continue
		var wrapper := slot.get_parent() as Control
		var row := state_rows[String(state.row_key)] as HBoxContainer
		var index: int = row_counts.get(row, 0)
		row_counts[row] = index + 1
		placements.append({"slot": slot, "wrapper": wrapper, "row": row, "index": index})
		if wrapper.get_parent() != row or wrapper.get_index() != index:
			changed_rows[wrapper.get_parent() as HBoxContainer] = true
			changed_rows[row] = true
	if changed_rows.is_empty():
		return
	var previous_positions: Dictionary[BoardSlot, Vector2] = {}
	for placement: Dictionary in placements:
		var slot: BoardSlot = placement.slot
		var wrapper: Control = placement.wrapper
		if _visuals_enabled:
			previous_positions[slot] = slot.card_visual_layer.get_global_transform_with_canvas().origin
		if wrapper.get_parent() != placement.row:
			wrapper.reparent(placement.row, false)
	for placement: Dictionary in placements:
		placement.row.move_child(placement.wrapper, placement.index)
	for row: HBoxContainer in changed_rows:
		row.notification(Container.NOTIFICATION_SORT_CHILDREN)
	# 复用正式战场的卡面补间，同时保留弹道仍在使用的卡位节点。
	for slot: BoardSlot in previous_positions:
		var parent := slot.card_visual_layer.get_parent() as CanvasItem
		if not previous_positions[slot].is_equal_approx(parent.get_global_transform_with_canvas().origin):
			slot.animate_from_global_position(previous_positions[slot])


func _update_live_state_visuals() -> void:
	if battle_controller == null:
		return
	var states := battle_controller.get_all_states()
	if states.is_empty():
		_refresh_state_view()
		return
	if _battle_state_slots.size() != states.size():
		_refresh_state_view()
		return
	for state: BattleSquadState in states:
		var slot := _battle_state_slots.get(state) as BoardSlot
		if not is_instance_valid(slot):
			_refresh_state_view()
			return
		_update_state_visual(state, slot)


func _update_state_visual(state: BattleSquadState, slot: BoardSlot) -> void:
	var wrapper := slot.get_parent() as Control
	wrapper.visible = state.alive or state.is_repairing
	slot.modulate = Color(1.0, 0.42, 0.42, 0.62) if state.is_repairing else Color.WHITE
	if slot.get_squad_data() != state.squad_data:
		slot.set_squad_data(state.squad_data)
		wrapper.custom_minimum_size.x = state.squad_data.get_display_width() * CARD_PREVIEW_SCALE
		wrapper.set_meta("unscaled_squad_width", state.squad_data.get_display_width())
	var dragon := battle_controller.crystal_dragon
	if dragon != null and dragon.facing_right.has(state):
		slot.set_crystal_movement_enabled(true)
		var card_view := slot.get_primary_card_view()
		if card_view != null:
			card_view.set_art_mirrored(dragon.facing_right[state])
	slot.set_battle_status(
		state.displayed_health,
		state.displayed_armor,
		state.remaining_cooldown,
		state.get_buff_stacks(BattleRules.FATIGUE_BUFF_ID),
		state.get_display_action_value(),
		-1, null, [], {}, {}, {}, -1, {}, state.get_display_base_stats(state.get_active_rune_slots())
	)


func _format_configuration_tooltip(squad: SquadData) -> String:
	var action_source := squad.get_action_source()
	var vitals_source := squad.get_vitals_source()
	var preview_cooldown := float(action_source.get_meta(
		"battle_lab_cooldown_seconds",
		action_source.cooldown_seconds
	))
	return "%s｜%s｜%d 卡｜实际宽度 %d\n基础攻击力 %d　冷却 %.1f　生命 %d　护甲 %d\n测试效果：%s" % [action_source.display_name, ACTION_NAMES[action_source.action_type], squad.get_card_count(), squad.get_display_width(), action_source.base_value, preview_cooldown, vitals_source.max_health, vitals_source.armor, action_source.effect_text]


func _format_state_tooltip(state: BattleSquadState, continuous_count: int) -> String:
	var remainders := state.fractional_accumulators
	return "%s｜%s\n精确生命 %.2f/%d　护甲 %.2f　冷却 %.2f\n小数余量：伤 %.2f／破甲 %.2f／治疗 %.2f／加甲 %.2f\n持续状态 %d　Buff %s\n逻辑范围 %.1f～%.1f" % [state.get_action_source().display_name, "存活" if state.alive else "退场", float(state.current_health), state.get_max_health(), float(state.current_armor), state.remaining_cooldown, float(remainders.get(BattleSquadState.CHANNEL_HEALTH_DAMAGE, 0.0)), float(remainders.get(BattleSquadState.CHANNEL_ARMOR_DAMAGE, 0.0)), float(remainders.get(BattleSquadState.CHANNEL_HEALING, 0.0)), float(remainders.get(BattleSquadState.CHANNEL_ARMOR_GAIN, 0.0)), continuous_count, state.buff_stacks, state.logical_left, state.logical_right]


func _return_to_configuration_preview() -> void:
	if battle_controller == null or scenario == null:
		_refresh_state_view()
		return
	_playing = false
	_paused = true
	pause_button.text = "暂停"
	battle_controller.prepare_battle_preview(
		scenario.build_player_formation(),
		scenario.build_enemy_formation(),
		scenario.random_seed
	)
	_register_effect_test_cards(false)
	_clear_outputs()
	_refresh_state_view()
	_update_live_state_visuals()
	status_label.text = "配置预览（持续光环已重算）"


func _run_assertion() -> void:
	_start_battle()
	if not _playing:
		return
	_paused = true
	_visuals_enabled = false
	var event_steps := 0
	var maximum_event_steps := scenario.max_batches * 8
	while (
		battle_controller.is_running()
		and battle_controller.batch_count < scenario.max_batches
		and event_steps < maximum_event_steps
	):
		battle_controller.resolve_next_batch()
		event_steps += 1
	var problems := _collect_invariant_problems(battle_controller)
	if battle_controller.is_running() and battle_controller.batch_count >= scenario.max_batches:
		problems.append("达到 %d 批次上限后仍未结束" % scenario.max_batches)
	elif battle_controller.is_running():
		problems.append("弹道事件步数异常：%d" % event_steps)
	if scenario.expected_result >= 0 and battle_controller.current_result != scenario.expected_result:
		problems.append("预期%s，实际%s" % [_result_name(scenario.expected_result), _result_name(battle_controller.current_result)])
	var heading := "[color=#9fd6ac]PASS[/color]" if problems.is_empty() else "[color=#f19a8a]FAIL[/color]"
	report_text.text = "%s　%s\n执行批次：%d　最终时间：%.2f\n%s" % [heading, scenario.scenario_name, battle_controller.batch_count, battle_controller.elapsed_seconds, "未发现状态异常" if problems.is_empty() else "\n".join(problems)]
	_playing = false
	_visuals_enabled = true
	_update_live_state_visuals()
	_refresh_status()


func _run_combination_matrix() -> void:
	var runner := BattleController.new() as BattleController
	runner.name = "BattleLabMatrixRunner"
	add_child(runner)
	var total := 0
	var passed := 0
	var failures: Array[String] = []
	for action_type: int in CardData.ActionType.values():
		for element_type: int in CardData.ElementType.values():
			for count: int in range(2, 6):
				total += 1
				var matrix_scenario := BattleLabScenario.create_preset(&"water_boundary")
				var runes: Array[int] = []
				for _index: int in count:
					runes.append(element_type)
				matrix_scenario.player_squads[0]["action"] = action_type
				matrix_scenario.player_squads[0]["runes"] = runes
				matrix_scenario.random_seed = 100000 + action_type * 1000 + element_type * 100 + count
				runner.start_battle(matrix_scenario.build_player_formation(), matrix_scenario.build_enemy_formation(), matrix_scenario.random_seed, false)
				var batches := 0
				while runner.is_running() and batches < matrix_scenario.max_batches:
					runner.resolve_next_batch()
					batches += 1
				var problems := _collect_invariant_problems(runner)
				if runner.is_running():
					problems.append("未在上限内结束")
				if problems.is_empty():
					passed += 1
				else:
					failures.append("%s/%s/%d枚：%s" % [ACTION_NAMES[action_type], ELEMENT_NAMES[element_type], count, "；".join(problems)])
	runner.clear_battle()
	remove_child(runner)
	runner.free()
	report_text.text = "批量矩阵：5 种行动 × 5 种元素 × 2～5 枚\n[color=%s]%d / %d 通过[/color]\n%s" % ["#9fd6ac" if passed == total else "#f19a8a", passed, total, "所有组合满足生命、护甲、有限数值与结束条件。" if failures.is_empty() else "\n".join(failures)]


func _collect_invariant_problems(controller: BattleController) -> Array[String]:
	var problems: Array[String] = []
	for state: BattleSquadState in controller.get_all_states():
		if not is_finite(float(state.current_health)) or not is_finite(float(state.current_armor)):
			problems.append("%s 出现非有限生命或护甲" % state.get_action_source().display_name)
		if float(state.current_armor) < -0.0001 or float(state.current_armor) > CardData.MAXIMUM_ARMOR + 0.0001:
			problems.append("%s 护甲越界：%s" % [state.get_action_source().display_name, state.current_armor])
		# 生命上限加成丢失后，当前生命允许暂时高于新上限。
		if float(state.current_health) > CardData.MAXIMUM_HEALTH + 0.0001:
			problems.append("%s 生命超过全局数值上限" % state.get_action_source().display_name)
	return problems


func _on_log_meta_hover_started(meta: Variant) -> void:
	var parts := String(meta).split(":")
	if parts.size() != 3 or parts[0] != "formula":
		return
	var entry := _log_by_group.get(int(parts[1])) as BattleLogEntry
	var event := entry.events[int(parts[2])] if entry != null and int(parts[2]) >= 0 and int(parts[2]) < entry.events.size() else null
	var formula := event.formula if event != null else null
	if formula == null:
		return
	var content := BattleFormulaPresenter.format_popup(formula, event)
	formula_popup_text.text = content
	var viewport_size := get_viewport_rect().size
	var desired_size := BattleFormulaPresenter.measure_popup_size(content, formula_popup_text.get_theme_font("normal_font"), formula_popup_text.get_theme_font_size("normal_font_size"), FORMULA_POPUP_MIN_WIDTH, FORMULA_POPUP_MAX_WIDTH, FORMULA_POPUP_MAX_HEIGHT, FORMULA_POPUP_CONTENT_PADDING, viewport_size)
	var safe_size := Vector2(minf(desired_size.x, viewport_size.x), minf(desired_size.y, viewport_size.y))
	formula_popup.size = safe_size
	formula_popup_text.scroll_active = true
	var mouse := CrtProjection.viewport_mouse(get_viewport())
	formula_popup.position = BattleFormulaPresenter.place_popup(
		mouse, viewport_size, safe_size, FORMULA_POPUP_MOUSE_GAP
	)
	formula_popup.visible = true
	_formula_popup_hide_generation += 1


func _on_log_meta_hover_ended(_meta: Variant) -> void:
	_schedule_formula_popup_hide()


func _schedule_formula_popup_hide() -> void:
	if not is_instance_valid(formula_popup) or not formula_popup.visible:
		return
	_formula_popup_hide_generation += 1
	_hide_formula_popup_after_pointer_transition(_formula_popup_hide_generation)


func _on_formula_popup_mouse_entered() -> void:
	_formula_popup_hide_generation += 1


func _hide_formula_popup_after_pointer_transition(generation: int) -> void:
	await get_tree().create_timer(0.2).timeout
	if generation != _formula_popup_hide_generation or not is_instance_valid(formula_popup):
		return
	if not formula_popup.get_global_rect().has_point(CrtProjection.viewport_mouse(get_viewport())):
		formula_popup.visible = false


func _clear_outputs() -> void:
	BattleFireVisual.clear_targets(_fire_burn_visuals)
	_log_entries.clear()
	_log_by_group.clear()
	_trace_lines.clear()
	battle_log_text.text = ""
	trace_text.text = ""
	report_text.text = ""
	formula_popup.visible = false
	if is_instance_valid(battle_effect_layer):
		for child: Node in battle_effect_layer.get_children():
			child.queue_free()


func _format_trace_line(event: BattleEffectEvent) -> String:
	var source_name := event.source.get_action_source().display_name if event.source != null and event.source.get_action_source() != null else "系统"
	var target_name := event.target.get_action_source().display_name if event.target != null and event.target.get_action_source() != null else "未知目标"
	var element_name := ELEMENT_NAMES[event.element_type] if event.element_type >= 0 and event.element_type < ELEMENT_NAMES.size() else "基础"
	return "[t=%s][层%d:%s] %s → %s　%s %s　实际生效 %s" % [BattleLogEntry.format_number(event.timestamp), event.logical_layer, element_name, source_name, target_name, event.log_qualifier, BattleLogEntry.format_number(event.exact_amount), BattleLogEntry.format_number(event.effective_amount)]


func _result_name(result: int) -> String:
	match result:
		BattleController.Result.PLAYER_VICTORY: return "我方胜利"
		BattleController.Result.PLAYER_DEFEAT: return "我方失败"
		BattleController.Result.DRAW: return "平局"
		_: return "未结束"


func _get_side_specs(side_key: String) -> Array[Dictionary]:
	return scenario.player_squads if side_key == "player" else scenario.enemy_squads


func _labeled_row(label_text: String, control: Control) -> Control:
	var row := HBoxContainer.new()
	row.add_child(_fixed_label(label_text, 72.0))
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	return row


func _double_spin_row(left_label: String, left_spin: SpinBox, right_label: String, right_spin: SpinBox) -> Control:
	var row := HBoxContainer.new()
	row.add_child(_fixed_label(left_label, 38.0))
	left_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left_spin)
	row.add_child(_fixed_label(right_label, 38.0))
	right_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(right_spin)
	return row


func _fixed_label(text_value: String, width: float) -> Label:
	var label := Label.new()
	label.text = text_value
	label.custom_minimum_size.x = width
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _make_spin(minimum: float, maximum: float, step: float) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = minimum
	spin.max_value = maximum
	spin.step = step
	spin.allow_greater = false
	spin.allow_lesser = false
	return spin


func _make_output_text(tab_name: String) -> RichTextLabel:
	var text := RichTextLabel.new()
	text.name = tab_name
	text.bbcode_enabled = true
	text.meta_underlined = true
	text.fit_content = false
	text.scroll_active = true
	text.scroll_following = true
	text.selection_enabled = true
	text.add_theme_font_override("normal_font", BATTLE_LOG_FONT)
	text.add_theme_font_size_override("normal_font_size", 12)
	return text


func _select_option_by_id(option: OptionButton, item_id: int) -> void:
	for index: int in option.item_count:
		if option.get_item_id(index) == item_id:
			option.select(index)
			return


func _closest_speed_index(speed: float) -> int:
	var result := 0
	var distance := INF
	for index: int in SPEED_VALUES.size():
		var next_distance := absf(SPEED_VALUES[index] - speed)
		if next_distance < distance:
			distance = next_distance
			result = index
	return result


func _clear_children(parent: Control) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
