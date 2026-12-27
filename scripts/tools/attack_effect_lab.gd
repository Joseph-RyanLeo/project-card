class_name AttackEffectLab
extends Control

## 所有攻击尾迹配置的可视化开发页面。
## 控件编辑的是本地草稿；实时预览直接消费草稿，点击保存后正式战斗读取同一份配置。

signal close_requested

const BattleAttackEffectProfiles = preload("res://scripts/battle/battle_attack_effect_profiles.gd")
const BattleAttackTrailRenderer = preload("res://scripts/battle/battle_attack_trail_renderer.gd")
const Catalog = preload("res://scripts/battle/hand_drawn/catalog.gd")
const PixelVisual = preload("res://scripts/battle/pixel_action_visual.gd")
const PIXEL_FIELDS := {
	&"pixel_launch": "发出特效", &"pixel_path": "路径特效", &"pixel_impact": "命中特效",
	&"duration": "弹道时长", &"speed_variation_strength": "变速强度",
	&"arc_height": "路径弧度", &"curve_segments": "路径采样段数",
	&"trail_length": "命中节奏长度", &"trail_softness": "命中节奏柔化",
}
const PREVIEW_SPEEDS := [1.0, 0.5, 0.25] # 像素行动与灵魂光带预览倍速，只影响预览
const FireVisual = preload("res://scripts/battle/battle_fire_visual.gd")
const PREVIEW_CARD: PackedScene = preload("res://scenes/ui/CardView.tscn")
const PREVIEW_CARD_DATA: CardData = preload("res://resources/cards/ember_squire.tres")
const WOOD_TARGET_DATA: CardData = preload("res://resources/cards/phalanx_officer.tres")
const FIRE_FIELDS := {&"duration": "预览持续时间", &"beam_height": "火焰高度", &"pixel_size": "像素块大小", &"flow_speed": "火焰上升速度", &"flow_frequency": "焰尖噪声密度", &"warp_strength": "焰尖摆动强度"} # 火焰仅展示会生效的外观参数
const WATER_FIELDS := {&"duration": "播放时间", &"speed_variation_strength": "变速强度", &"beam_height": "波面宽度", &"pixel_size": "像素块大小", &"trail_length": "命中节奏长度", &"trail_softness": "命中节奏柔化", &"flow_strength": "两端后拖强度", &"flow_speed": "尾波流动速度", &"flow_frequency": "尾波噪声密度", &"warp_strength": "尾缘起伏强度"} # 噪声只改变半透明尾缘，节奏参数沿用既有命中计算
const SAMPLE_FIELDS := {&"duration": "播放时间", &"speed_variation_strength": "变速强度", &"beam_height": "原画显示宽度", &"trail_length": "命中节奏长度", &"trail_softness": "命中节奏柔化"} # 原画样板只展示生效参数，保留朋友的配色和像素
const WOOD_FIELDS := {&"beam_height": "木刺宽度"} # 木穿刺时序直接跟随GIF帧间隔
const WATER_SHOCKWAVE_FIELDS := {&"duration": "发射节奏时间", &"speed_variation_strength": "变速强度", &"beam_height": "命中水花大小", &"trail_length": "命中节奏长度", &"trail_softness": "命中节奏柔化", &"water_ball_size": "水球直径", &"water_tail_length": "尾流长度", &"water_contact_offset": "边界前后偏移", &"water_wall_x": "原画墙面X", &"water_impact_frame": "水花起始帧", &"water_playback_speed": "水花播放速度"} # 水球、卡边接触和水花可分别调节
const WOOD_PREVIEW_GAP := 186.0 # 木穿刺预览中上下两排目标的中心距离
const WOOD_PREVIEW_DOWN := 10.0 # 木刺向上露尖，预览为尖端留出额外空间
const DARK_PREVIEW_COUNT := 3 # 调试器示范三次真实事件的外观，正式次数由战斗规则决定
const DARK_PREVIEW_INTERVAL := 0.20 # 预览中相邻两次斩击的起始间隔（秒）
const WATER_PREVIEW_GAP := 126.0 # 水扩散预览的相邻卡位中心间距
const FIRE_PREVIEW_CARD_SCALE := 2.0 # 火焰样板卡面显示倍率
const FIRE_PREVIEW_TICK_SECONDS := 0.6 # 样板短周期内模拟一次真实灼烧跳动的间隔
const UI_FONT: Font = preload("res://assets/fonts/chill_7.ttf")
const PREVIEW_MARGIN_X: float = 92.0 # 预览起终点距离面板左右边缘的留白
const PREVIEW_REPLAY_GAP: float = 0.16 # 一次尾迹完全结束到下一次自动播放的间隔（秒）
const CONTROL_LABEL_WIDTH: float = 118.0 # 参数中文名称占用的固定宽度
const CONTROL_SPIN_WIDTH: float = 102.0 # 数值输入框的固定宽度
const FILE_DIALOG_SIZE := Vector2i(900, 560) # 配置导入／导出文件选择窗口的默认尺寸

const PREVIEW_COLOR_NAMES: Array[String] = ["无元素·白", "光·黄", "暗·紫", "火·红", "水·蓝", "木·绿"]
const PREVIEW_COLORS: Array[Color] = [
	Color("ffffff"),
	Color("ffd84a"),
	Color("963cff"),
	Color("ff3b30"),
	Color("2f9bff"),
	Color("35d04f"),
]

var _preview_card: CardView
var _wood_target_card: CardView
var _drafts: Dictionary = {}
var _current_profile_id: StringName = &"melee_attack"
var _numeric_controls: Dictionary = {}
var _loading_controls: bool = false
var _auto_play: bool = true
var _replay_seconds: float = 0.0
var _preview_start := Vector2.ZERO
var _preview_end := Vector2.ZERO
var _import_dialog: FileDialog
var _export_dialog: FileDialog
var _water_freeze_button: CheckButton
var _water_boundary_guide: ColorRect
var _revised_sample_button: CheckButton
var _preview_speed: OptionButton
var _help: Label
var _field_title: Label

var profile_option: OptionButton
var mask_option: OptionButton
var head_color_option: OptionButton
var tail_color_option: OptionButton
var auto_play_button: Button
var status_label: Label
var preview_canvas: Control
var effect_layer: Control
var source_marker: PanelContainer
var target_marker: PanelContainer


func _ready() -> void:
	var lab_theme := Theme.new()
	lab_theme.default_font = UI_FONT
	lab_theme.default_font_size = 14
	theme = lab_theme
	_load_drafts()
	_build_interface()
	_load_profile_into_controls(_current_profile_id)
	preview_canvas.resized.connect(_layout_preview)
	call_deferred("_layout_preview")
	set_process(true)


func _process(delta: float) -> void:
	if not _auto_play or not is_instance_valid(effect_layer):
		return
	_replay_seconds -= delta
	if _replay_seconds <= 0.0:
		_play_preview(false)


func _load_drafts() -> void:
	_drafts.clear()
	for profile_id: StringName in BattleAttackEffectProfiles.PROFILE_IDS:
		_drafts[profile_id] = BattleAttackEffectProfiles.get_profile(profile_id)


func _build_interface() -> void:
	var background := ColorRect.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.color = Color("10161d")
	background.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)
	var root_layout := VBoxContainer.new()
	root_layout.add_theme_constant_override("separation", 9)
	margin.add_child(root_layout)
	root_layout.add_child(_build_top_bar(root_layout))
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	body.add_child(_build_settings_panel())
	body.add_child(_build_preview_panel())
	root_layout.add_child(body)


func _build_top_bar(editor: Control) -> Control:
	var top := VBoxContainer.new()
	var bar := HBoxContainer.new()
	top.add_child(bar)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8) # 操作按钮独立一行，避开显示模式选择器
	top.add_child(actions)
	bar.custom_minimum_size.y = 40.0
	bar.add_theme_constant_override("separation", 8)
	var back := Button.new()
	back.text = "← 返回主界面"
	back.custom_minimum_size.x = 132.0
	back.pressed.connect(func() -> void: close_requested.emit())
	bar.add_child(back)
	var title := Label.new()
	title.text = "攻击特效调试器"
	title.add_theme_font_size_override("font_size", 22)
	title.custom_minimum_size.x = 172.0
	bar.add_child(title)
	profile_option = OptionButton.new()
	profile_option.custom_minimum_size.x = 148.0
	for profile_id: StringName in BattleAttackEffectProfiles.PROFILE_IDS:
		profile_option.add_item(BattleAttackEffectProfiles.PROFILE_NAMES[profile_id])
	profile_option.item_selected.connect(_on_profile_selected)
	bar.add_child(profile_option)
	var hand_drawn := Button.new()
	hand_drawn.name = "HandDrawnSamples"
	hand_drawn.text = "手绘特效 %d 款" % Catalog.style_count()
	hand_drawn.tooltip_text = "预览、比较并应用 25 类手绘特效。保留原编辑器草稿。"
	hand_drawn.pressed.connect(_show_hand_drawn_samples.bind(editor))
	bar.add_child(hand_drawn)
	var save := Button.new()
	save.text = "保存并应用"
	save.pressed.connect(_save_all_profiles)
	actions.add_child(save)
	var reset := Button.new()
	reset.text = "当前恢复默认"
	reset.pressed.connect(_reset_current_profile)
	actions.add_child(reset)
	var reload := Button.new()
	reload.text = "重新载入已保存"
	reload.pressed.connect(_reload_saved_profiles)
	actions.add_child(reload)
	var import_button := Button.new()
	import_button.name = "ImportProfilesButton"
	import_button.text = "导入配置"
	import_button.pressed.connect(_open_import_dialog)
	actions.add_child(import_button)
	var export_button := Button.new()
	export_button.name = "ExportProfilesButton"
	export_button.text = "导出配置"
	export_button.pressed.connect(_open_export_dialog)
	actions.add_child(export_button)
	status_label = Label.new()
	status_label.text = "修改任意参数会立即重播"
	status_label.add_theme_color_override("font_color", Color("9fd6ac"))
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(status_label)
	return top


func _show_hand_drawn_samples(editor: Control) -> void:
	var samples := preload("res://scripts/tools/hand_drawn_preview.gd").new()
	editor.hide()
	set_process(false)
	samples.closed.connect(func() -> void:
		samples.queue_free()
		editor.show()
		set_process(true)
		_layout_preview()
	)
	add_child(samples)
	samples.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _build_settings_panel() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 430.0
	panel.add_theme_stylebox_override("panel", _panel_style(Color("19232d"), Color("425466")))
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 6)
	panel.add_child(layout)
	var mask_title := Label.new()
	mask_title.text = "攻击特效样式"
	mask_title.add_theme_font_size_override("font_size", 17)
	layout.add_child(mask_title)
	mask_option = OptionButton.new()
	for mask_id: StringName in BattleAttackEffectProfiles.MASK_IDS:
		mask_option.add_item(BattleAttackEffectProfiles.MASK_NAMES[mask_id])
	mask_option.item_selected.connect(_on_mask_selected)
	layout.add_child(mask_option)
	var soul_preset := Button.new()
	soul_preset.name = "SoulRibbonPresetButton"
	soul_preset.text = "应用灵魂光带预设"
	soul_preset.tooltip_text = "替换当前类型的外观参数；保留播放时间、变速强度、拖尾长度与头尾柔化。保存后用于正式战斗。"
	soul_preset.pressed.connect(_apply_soul_ribbon_preset)
	layout.add_child(soul_preset)
	var water_preset := Button.new()
	water_preset.name = "WaterFlowPresetButton"
	water_preset.text = "应用水流样板"
	water_preset.tooltip_text = "圆弧头部、起伏尾部和三档纯色色块；保留当前飞行时间。保存后用于战斗。"
	water_preset.pressed.connect(_apply_water_flow_preset)
	layout.add_child(water_preset)
	var sample_preset := Button.new()
	sample_preset.name = "ElementSamplePresetButton"
	sample_preset.text = "应用朋友原画样板"
	sample_preset.tooltip_text = "木：每次一刺，随机选一种原画角度。暗：每次真实连击一斩，角度随机。保留当前命中时间。"
	sample_preset.pressed.connect(_apply_element_sample_preset)
	layout.add_child(sample_preset)
	_water_freeze_button = CheckButton.new()
	_water_freeze_button.name = "FreezeWaterImpact"
	_water_freeze_button.text = "定格命中水花"
	_water_freeze_button.tooltip_text = "停在刚接触卡边的第一张水花帧；修改尺寸、墙面X或偏移会立即更新定格画面。"
	_water_freeze_button.toggled.connect(func(value: bool) -> void:
		if value:
			_auto_play = false
			auto_play_button.text = "循环：关"
		_restart_preview()
	)
	layout.add_child(_water_freeze_button)
	var separator := HSeparator.new()
	layout.add_child(separator)
	_field_title = Label.new()
	_field_title.add_theme_font_size_override("font_size", 17)
	layout.add_child(_field_title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(scroll)
	var fields := VBoxContainer.new()
	fields.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fields.add_theme_constant_override("separation", 4)
	scroll.add_child(fields)
	for field: Dictionary in BattleAttackEffectProfiles.NUMERIC_FIELDS:
		fields.add_child(_build_numeric_row(field))
	return panel


func _build_numeric_row(field: Dictionary) -> Control:
	var key := StringName(field["key"])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var label := Label.new()
	label.text = String(field["label"])
	label.tooltip_text = String(field.get("hint", ""))
	label.custom_minimum_size.x = CONTROL_LABEL_WIDTH
	row.add_child(label)
	if field.get("choice", false):
		var option := OptionButton.new()
		option.name = String(key).to_pascal_case()
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for title: String in PixelVisual.style_names(key):
			option.add_item(title)
		row.add_child(option)
		_numeric_controls[key] = {"option": option, "row": row, "label": label}
		option.item_selected.connect(func(index: int) -> void: _update_numeric_value(key, float(index)))
		return row
	var slider := HSlider.new()
	slider.min_value = float(field["min"])
	slider.max_value = float(field["max"])
	slider.step = float(field["step"])
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(slider)
	var spin := SpinBox.new()
	spin.min_value = slider.min_value
	spin.max_value = slider.max_value
	spin.step = slider.step
	spin.custom_minimum_size.x = CONTROL_SPIN_WIDTH
	spin.suffix = String(field["suffix"])
	spin.allow_greater = false
	spin.allow_lesser = false
	row.add_child(spin)
	_numeric_controls[key] = {"slider": slider, "spin": spin, "row": row, "label": label}
	slider.value_changed.connect(_on_slider_changed.bind(key, spin))
	spin.value_changed.connect(_on_spin_changed.bind(key, slider))
	return row


func _build_preview_panel() -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _panel_style(Color("121b24"), Color("765f35")))
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 7)
	panel.add_child(layout)
	var preview_bar := HBoxContainer.new()
	preview_bar.add_theme_constant_override("separation", 7)
	var preview_title := Label.new()
	preview_title.text = "实时循环预览"
	preview_title.add_theme_font_size_override("font_size", 18)
	preview_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_bar.add_child(preview_title)
	_revised_sample_button = CheckButton.new()
	_revised_sample_button.name = "RevisedSamplePreview"
	_revised_sample_button.text = "重绘预览"
	_revised_sample_button.tooltip_text = "切换重绘版与原画。这个开关仅影响调试器。"
	_revised_sample_button.button_pressed = true
	_revised_sample_button.toggled.connect(func(_enabled: bool) -> void: _restart_preview())
	preview_bar.add_child(_revised_sample_button)
	_preview_speed = OptionButton.new()
	for speed: float in PREVIEW_SPEEDS:
		_preview_speed.add_item("预览 %s×" % str(speed))
	_preview_speed.item_selected.connect(func(_index: int) -> void: _restart_preview())
	preview_bar.add_child(_preview_speed)
	head_color_option = _make_color_option(4)
	tail_color_option = _make_color_option(2)
	head_color_option.item_selected.connect(func(_index: int) -> void: _restart_preview())
	tail_color_option.item_selected.connect(func(_index: int) -> void: _restart_preview())
	preview_bar.add_child(_labeled_preview_control("头部", head_color_option))
	preview_bar.add_child(_labeled_preview_control("尾部", tail_color_option))
	var play_once := Button.new()
	play_once.text = "播放一次"
	play_once.pressed.connect(func() -> void: _play_preview(true))
	preview_bar.add_child(play_once)
	auto_play_button = Button.new()
	auto_play_button.text = "循环：开"
	auto_play_button.pressed.connect(_toggle_auto_play)
	preview_bar.add_child(auto_play_button)
	layout.add_child(preview_bar)
	preview_canvas = Control.new()
	preview_canvas.name = "PreviewCanvas"
	preview_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_canvas.clip_contents = true
	preview_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layout.add_child(preview_canvas)
	var preview_background := ColorRect.new()
	preview_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview_background.color = Color("293e58")
	preview_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_canvas.add_child(preview_background)
	var center_guide := ColorRect.new()
	center_guide.name = "CenterGuide"
	center_guide.color = Color(0.83, 0.72, 0.43, 0.22)
	center_guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_canvas.add_child(center_guide)
	effect_layer = Control.new()
	effect_layer.name = "EffectLayer"
	effect_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	effect_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	effect_layer.z_index = 10
	preview_canvas.add_child(effect_layer)
	source_marker = _make_marker("攻击方")
	target_marker = _make_marker("目标")
	preview_canvas.add_child(source_marker)
	preview_canvas.add_child(target_marker)
	_preview_card = _make_preview_card()
	_wood_target_card = _make_preview_card()
	_water_boundary_guide = ColorRect.new()
	_water_boundary_guide.name = "WaterCardBoundary"
	_water_boundary_guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_water_boundary_guide.color = Color(0.3, 0.95, 1.0, 0.8) # 调试参考线标出真实迎面卡边，不参与正式画面
	_water_boundary_guide.z_index = 29
	_water_boundary_guide.hide()
	preview_canvas.add_child(_water_boundary_guide)
	_help = Label.new()
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help.add_theme_color_override("font_color", Color("a9bac8"))
	layout.add_child(_help)
	return panel


func _make_preview_card() -> CardView:
	var card := PREVIEW_CARD.instantiate() as CardView
	card.set_card_data(PREVIEW_CARD_DATA)
	card.configure_drag_source(false)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.z_index = 20 # 真实卡面位于背景与前景特效之间
	card.hide()
	preview_canvas.add_child(card)
	return card


func _panel_style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.set_content_margin_all(10.0)
	return style


func _make_color_option(selected_index: int) -> OptionButton:
	var option := OptionButton.new()
	option.custom_minimum_size.x = 100.0
	for color_name: String in PREVIEW_COLOR_NAMES:
		option.add_item(color_name)
	option.select(selected_index)
	return option


func _labeled_preview_control(label_text: String, control: Control) -> Control:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = label_text
	row.add_child(label)
	row.add_child(control)
	return row


func _make_marker(label_text: String) -> PanelContainer:
	var marker := PanelContainer.new()
	marker.custom_minimum_size = Vector2(86.0, 126.0)
	marker.add_theme_stylebox_override("panel", _panel_style(Color("27323e"), Color("d2b55e")))
	marker.z_index = 20
	var label := Label.new()
	label.text = label_text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	marker.add_child(label)
	return marker


func _layout_preview() -> void:
	if not is_instance_valid(preview_canvas):
		return
	var canvas_size := preview_canvas.size
	_preview_start = Vector2(PREVIEW_MARGIN_X, canvas_size.y * 0.56)
	_preview_end = Vector2(canvas_size.x - PREVIEW_MARGIN_X, canvas_size.y * 0.44)
	if _current_profile_id == &"water_spread":
		_preview_start = canvas_size * 0.5 - Vector2(WATER_PREVIEW_GAP * 0.5, 0.0)
		_preview_end = canvas_size * 0.5 + Vector2(WATER_PREVIEW_GAP * 0.5, 0.0)
	var mask: StringName = &"fire_burn" if _current_profile_id == &"fire_burn" else _drafts[_current_profile_id]["mask_kind"]
	if mask == &"wood_thorns":
		var center := canvas_size * 0.5 + Vector2(0, WOOD_PREVIEW_DOWN)
		_preview_start = center + Vector2(0, WOOD_PREVIEW_GAP * 0.5)
		_preview_end = center - Vector2(0, WOOD_PREVIEW_GAP * 0.5)
	elif mask == &"dark_slash":
		_preview_end = canvas_size * 0.5
	source_marker.position = _preview_start - source_marker.custom_minimum_size * 0.5
	target_marker.position = _preview_end - target_marker.custom_minimum_size * 0.5
	_preview_card.position = (canvas_size - _preview_card.size * FIRE_PREVIEW_CARD_SCALE) * 0.5 + _preview_card.pivot_offset * (FIRE_PREVIEW_CARD_SCALE - 1.0)
	if mask in [&"wood_thorns", &"water_shockwave", &"pixel_action", &"soul_ribbon"]:
		_preview_card.position = _preview_start - _preview_card.size * 0.5
		_wood_target_card.position = _preview_end - _wood_target_card.size * 0.5
	if mask in [&"wood_thorns", &"pixel_action", &"soul_ribbon"]:
		_preview_card.position = _preview_card.position.round()
		_wood_target_card.position = _wood_target_card.position.round()
		_preview_start = _preview_card.get_rect().get_center()
		_preview_end = _wood_target_card.get_rect().get_center()
	if mask == &"water_shockwave":
		_water_boundary_guide.position = _wood_target_card.position
		_water_boundary_guide.size = Vector2(1.0, _wood_target_card.size.y) # 1个逻辑像素宽的卡边参考线
	var center_guide := preview_canvas.get_node("CenterGuide") as ColorRect
	center_guide.visible = mask not in [&"wood_thorns", &"dark_slash", &"pixel_action", &"soul_ribbon"]
	center_guide.position = Vector2(0.0, canvas_size.y * 0.5 - 1.0)
	center_guide.size = Vector2(canvas_size.x, 2.0)
	_restart_preview()


func _on_profile_selected(index: int) -> void:
	profile_option.select(index)
	_current_profile_id = BattleAttackEffectProfiles.PROFILE_IDS[index]
	_load_profile_into_controls(_current_profile_id)


func _load_profile_into_controls(profile_id: StringName) -> void:
	_loading_controls = true
	var profile := _drafts[profile_id] as Dictionary
	var fire := profile_id == &"fire_burn"
	var water: bool = profile["mask_kind"] == &"water_flow"
	var sample := BattleAttackTrailRenderer.is_sample_style(profile["mask_kind"])
	var dark: bool = profile["mask_kind"] == &"dark_slash" and not fire
	var wood: bool = profile["mask_kind"] == &"wood_thorns" and not fire
	var shockwave: bool = profile["mask_kind"] == &"water_shockwave" and not fire
	var pixel: bool = profile["mask_kind"] == &"pixel_action" and not fire
	var soul: bool = profile["mask_kind"] == &"soul_ribbon" and not fire
	_preview_speed.visible = pixel or soul
	_field_title.text = "行动组合与弹道" if pixel else "路径、拖尾、流动与扭曲参数"
	_help.text = "发出、路径和命中各有 15 款，可以跨类型搭配。预览倍速不会改变实战速度。点击「保存并应用」后，实战将使用当前组合。" if pixel else "木刺每帧50毫秒，露尖即命中。暗在目标卡上演示三次斩击。「重绘预览」可切回原画。水冲击波的青线标出接触边界，正偏移进入卡内，负偏移停在卡外。"
	if soul:
		_field_title.text = "灵魂光带 3D"
		_help.text = "光带沿弧线翻转，抵达卡心时短闪并吸收尾迹。只有明暗网点和方粒使用事件像素。头尾色可以分别预览，实战沿用元素色。"
	mask_option.disabled = fire
	(find_child("SoulRibbonPresetButton", true, false) as Button).disabled = fire
	(find_child("WaterFlowPresetButton", true, false) as Button).disabled = fire
	(find_child("ElementSamplePresetButton", true, false) as Button).visible = profile_id in [&"wood_pierce", &"dark_repeat"]
	_water_freeze_button.visible = shockwave
	_water_boundary_guide.visible = shockwave
	_revised_sample_button.visible = dark or wood
	source_marker.visible = not fire and not sample and not soul
	target_marker.visible = source_marker.visible
	source_marker.z_index = 0 if water or sample else 20
	target_marker.z_index = 0 if water or sample else 20
	(source_marker.get_child(0) as Label).text = "承载目标" if profile["mask_kind"] == &"wood_thorns" else "攻击方"
	(target_marker.get_child(0) as Label).text = "另一排目标" if profile["mask_kind"] == &"wood_thorns" else "目标"
	_preview_card.visible = fire or sample or soul
	_preview_card.scale = Vector2.ONE * (1.0 if wood or shockwave or pixel or soul else FIRE_PREVIEW_CARD_SCALE)
	_wood_target_card.visible = wood or shockwave or pixel or soul
	_wood_target_card.set_card_data(WOOD_TARGET_DATA if wood or pixel or soul else PREVIEW_CARD_DATA)
	effect_layer.z_index = 30 if (sample or soul) and not fire else 10
	head_color_option.disabled = fire or (sample and not pixel)
	tail_color_option.disabled = head_color_option.disabled
	if profile_id == &"water_spread":
		head_color_option.select(4)
		tail_color_option.select(4)
	mask_option.select(BattleAttackEffectProfiles.MASK_IDS.find(profile["mask_kind"] as StringName))
	var field_names: Dictionary = SAMPLE_FIELDS if sample else (WATER_FIELDS if water else {})
	if fire:
		field_names = FIRE_FIELDS
	elif wood:
		field_names = WOOD_FIELDS
	elif shockwave:
		field_names = WATER_SHOCKWAVE_FIELDS
	elif pixel:
		field_names = PIXEL_FIELDS
	elif soul:
		field_names = {&"duration": "播放时间", &"speed_variation_strength": "变速强度", &"arc_height": "路径弧度", &"curve_segments": "曲线分段"}
		for field: Dictionary in BattleAttackEffectProfiles.NUMERIC_FIELDS:
			if field.key in BattleAttackTrailRenderer.SoulRibbon.FIELDS:
				field_names[field.key] = field.label
	for field: Dictionary in BattleAttackEffectProfiles.NUMERIC_FIELDS:
		var key := StringName(field["key"])
		var controls := _numeric_controls[key] as Dictionary
		(controls.row as Control).visible = (field_names.is_empty() or field_names.has(key)) and field.get("style", profile["mask_kind"]) == profile["mask_kind"]
		(controls.label as Label).text = String(field_names.get(key, field.label))
		(controls.label as Label).tooltip_text = String(field.get("hint", ""))
		if controls.has("option"):
			(controls.option as OptionButton).select(int(profile[key]))
			continue
		if wood and key == &"beam_height":
			(controls.label as Label).tooltip_text = "70为原图比例；只调整横向宽度，两段卡牌长度始终按真实卡高对齐。"
		elif profile["mask_kind"] == &"water_shockwave" and key == &"duration":
			(controls.label as Label).text = "发射节奏时间"
			(controls.label as Label).tooltip_text = "保持真实命中时刻；命中后按原GIF每帧40毫秒完整播放水花与消散。"
		(controls["slider"] as HSlider).value = float(profile[String(key)])
		(controls["spin"] as SpinBox).value = float(profile[String(key)])
	_loading_controls = false
	_layout_preview()


func _on_mask_selected(index: int) -> void:
	if _loading_controls:
		return
	var profile := _drafts[_current_profile_id] as Dictionary
	profile["mask_kind"] = BattleAttackEffectProfiles.MASK_IDS[index]
	_load_profile_into_controls(_current_profile_id)


func _apply_soul_ribbon_preset() -> void:
	_drafts[_current_profile_id] = BattleAttackEffectProfiles.make_soul_ribbon_profile(
		_current_profile_id, _drafts[_current_profile_id] as Dictionary
	)
	_load_profile_into_controls(_current_profile_id)
	status_label.text = "灵魂光带预设已应用；保存后用于战斗"


func _apply_water_flow_preset() -> void:
	var profile := BattleAttackEffectProfiles.get_default_profile(&"water_spread")
	for key: String in ["duration", "trail_length", "trail_softness", "speed_variation_strength"]:
		profile[key] = _drafts[_current_profile_id][key]
	_drafts[_current_profile_id] = profile
	head_color_option.select(4)
	tail_color_option.select(4)
	_load_profile_into_controls(_current_profile_id)
	status_label.text = "像素水流样板已应用；保存后用于战斗"


func _apply_element_sample_preset() -> void:
	_drafts[_current_profile_id] = BattleAttackEffectProfiles.make_element_sample_profile(_current_profile_id, _drafts[_current_profile_id])
	_load_profile_into_controls(_current_profile_id)
	status_label.text = "朋友原画样板已应用；保存后用于战斗"


func _on_slider_changed(value: float, key: StringName, spin: SpinBox) -> void:
	if _loading_controls:
		return
	_loading_controls = true
	spin.value = value
	_loading_controls = false
	_update_numeric_value(key, value)


func _on_spin_changed(value: float, key: StringName, slider: HSlider) -> void:
	if _loading_controls:
		return
	_loading_controls = true
	slider.value = value
	_loading_controls = false
	_update_numeric_value(key, value)


func _update_numeric_value(key: StringName, value: float) -> void:
	var profile := _drafts[_current_profile_id] as Dictionary
	profile[String(key)] = value
	_restart_preview()


func _restart_preview() -> void:
	_replay_seconds = 0.0
	if is_instance_valid(effect_layer):
		_play_preview(true)


func _play_preview(clear_previous: bool) -> void:
	if not is_instance_valid(effect_layer) or _preview_end.distance_to(_preview_start) < 20.0:
		return
	if clear_previous:
		for child: Node in effect_layer.get_children():
			child.queue_free()
	var profile := BattleAttackEffectProfiles.normalize_profile(
		_current_profile_id,
		_drafts[_current_profile_id] as Dictionary
	)
	var preview_duration := 0.0
	if _current_profile_id == &"fire_burn":
		preview_duration = float(profile["duration"])
		var fire := FireVisual.new()
		effect_layer.add_child(fire)
		fire.configure(profile)
		var bounds := _fire_preview_bounds()
		var tween := fire.create_tween()
		fire.set_meta("preview_tween", tween)
		tween.tween_method(_update_fire_preview.bind(fire, bounds, float(profile.duration)), 0.0, float(profile.duration), float(profile.duration))
		tween.tween_callback(fire.queue_free)
	else:
		var count := DARK_PREVIEW_COUNT if profile["mask_kind"] == &"dark_slash" else 1
		var preview_speed: float = PREVIEW_SPEEDS[_preview_speed.selected] if profile["mask_kind"] in [&"pixel_action", &"soul_ribbon"] else 1.0
		if profile["mask_kind"] == &"dark_slash":
			profile["beam_height"] = float(profile["beam_height"]) * FIRE_PREVIEW_CARD_SCALE # 暗斩与两倍样板卡面同比放大，草稿仍保存逻辑尺寸
		for index: int in count:
			var bounds := _water_target_bounds() if profile["mask_kind"] == &"water_shockwave" else Rect2()
			var effect := BattleAttackTrailRenderer.play(
				effect_layer,
				PackedVector2Array([_preview_start, _preview_end]),
				profile,
				PREVIEW_COLORS[head_color_option.selected],
				PREVIEW_COLORS[tail_color_option.selected],
				Callable(), preview_speed, -1, -1.0, index, _fire_preview_bounds().size.y, bounds,
				_revised_sample_button.visible and _revised_sample_button.button_pressed
			)
			if effect != null: preview_duration = maxf(preview_duration, float(effect.get_meta("visual_duration", preview_duration)) / preview_speed)
			if effect != null and profile["mask_kind"] == &"water_shockwave" and _water_freeze_button.button_pressed:
				var tween := effect.get_meta("flight_tween") as Tween
				tween.pause()
				tween.custom_step(float(effect.get_meta("logical_impact_delay")) + 0.0001)
			# 只在预览串起三个独立斩击；不创建另一套战斗次数计算。
			if count > 1 and effect != null:
				var tween := effect.get_meta("flight_tween") as Tween
				tween.pause()
				var delay := effect.create_tween()
				delay.tween_interval(float(index) * DARK_PREVIEW_INTERVAL)
				delay.tween_callback(tween.play)
	var extra := float(DARK_PREVIEW_COUNT - 1) * DARK_PREVIEW_INTERVAL if profile["mask_kind"] == &"dark_slash" and _current_profile_id != &"fire_burn" else 0.0
	_replay_seconds = preview_duration + extra + PREVIEW_REPLAY_GAP


func _fire_preview_bounds() -> Rect2:
	# CardView绕中心缩放，必须先取实际画布矩形，再转换到特效层。
	var rect := _preview_card.get_global_rect()
	var inverse := effect_layer.get_global_transform_with_canvas().affine_inverse()
	return Rect2(inverse * rect.position, inverse.basis_xform(rect.size))


func _water_target_bounds() -> Rect2:
	var rect := _wood_target_card.get_global_rect()
	var inverse := effect_layer.get_global_transform_with_canvas().affine_inverse()
	return Rect2(inverse * rect.position, inverse.basis_xform(rect.size))


func _update_fire_preview(time: float, fire: FireVisual, bounds: Rect2, duration: float) -> void:
	var index := floori(time / FIRE_PREVIEW_TICK_SECONDS)
	if time >= duration - FireVisual.PULSE_SECONDS and not fire.get_meta("finisher", false):
		fire.pulse(time, true)
		fire.set_meta("finisher", true)
	elif not fire.get_meta("finisher", false) and index > int(fire.get_meta("tick_index", 0)):
		fire.pulse(time)
		fire.set_meta("tick_index", index)
	fire.update_visual(bounds, time, 1.0, clampf((duration - time) / 0.15, 0.0, 1.0))


func _toggle_auto_play() -> void:
	_auto_play = not _auto_play
	auto_play_button.text = "循环：开" if _auto_play else "循环：关"
	if _auto_play:
		_restart_preview()


func _save_all_profiles() -> void:
	var legacy := {}
	for key: StringName in _drafts:
		if _drafts[key] != BattleAttackEffectProfiles.get_profile(key) and Catalog.selected(key) >= 0:
			legacy[key] = -1
	var error := BattleAttackEffectProfiles.save_profiles(_drafts)
	if error == OK:
		status_label.text = "已保存：%s" % BattleAttackEffectProfiles.SAVE_PATH
		if not legacy.is_empty():
			if Catalog.apply(legacy) != OK:
				status_label.text = "参数已保存，切换外观失败。请在手绘特效页选择沿用原特效。"
				status_label.add_theme_color_override("font_color", Color("ff8c82"))
				return
			status_label.text = "已保存，修改过的 %d 类行动已切回本页特效。其余手绘选款保留。" % legacy.size()
		status_label.add_theme_color_override("font_color", Color("9fd6ac"))
	else:
		status_label.text = "保存失败：%s" % error_string(error)
		status_label.add_theme_color_override("font_color", Color("ff8c82"))


func _reset_current_profile() -> void:
	_drafts[_current_profile_id] = BattleAttackEffectProfiles.get_default_profile(_current_profile_id)
	_load_profile_into_controls(_current_profile_id)
	status_label.text = "当前类型已恢复默认；点击保存才会写入文件"


func _reload_saved_profiles() -> void:
	BattleAttackEffectProfiles.reload_profiles(true)
	_load_drafts()
	_load_profile_into_controls(_current_profile_id)
	status_label.text = "已重新载入保存配置"


func _open_import_dialog() -> void:
	if not is_instance_valid(_import_dialog):
		_import_dialog = _make_profile_dialog("导入攻击特效配置", FileDialog.FILE_MODE_OPEN_FILE)
		_import_dialog.file_selected.connect(_import_profile_file)
	_import_dialog.popup_centered(FILE_DIALOG_SIZE)


func _open_export_dialog() -> void:
	if not is_instance_valid(_export_dialog):
		_export_dialog = _make_profile_dialog("导出全部攻击特效配置", FileDialog.FILE_MODE_SAVE_FILE)
		_export_dialog.current_file = "attack-effect-profiles.json"
		_export_dialog.file_selected.connect(_export_profile_file)
	_export_dialog.popup_centered(FILE_DIALOG_SIZE)


func _make_profile_dialog(title: String, mode: FileDialog.FileMode) -> FileDialog:
	var dialog := FileDialog.new()
	dialog.title = title
	dialog.file_mode = mode
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.filters = PackedStringArray(["*.json ; 攻击特效配置"])
	add_child(dialog)
	return dialog


func _import_profile_file(path: String) -> void:
	var result := BattleAttackEffectProfiles.read_profile_file(path)
	if not result.success:
		status_label.text = "导入失败：" + String(result.error)
		status_label.add_theme_color_override("font_color", Color("ff8c82"))
		return
	_drafts = result.profiles.duplicate(true)
	_load_profile_into_controls(_current_profile_id)
	status_label.text = "已导入全部特效配置；点击“保存并应用”用于正式战斗"
	status_label.add_theme_color_override("font_color", Color("9fd6ac"))


func _export_profile_file(path: String) -> void:
	var error := BattleAttackEffectProfiles.export_profiles(path, _drafts)
	status_label.text = "已导出当前全部草稿：" + path if error == OK else "导出失败：" + error_string(error)
	status_label.add_theme_color_override("font_color", Color("9fd6ac") if error == OK else Color("ff8c82"))
