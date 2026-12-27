extends CenterContainer

## 手绘特效选款。浏览、拖动和试播不会写配置，只有按下应用按钮才会生效。
signal closed

const Stage = preload("res://scripts/tools/hand_drawn_stage.gd")
const Catalog = Stage.Catalog
const ACCENT := Color("efbf73") # 当前组、应用状态和时间轴的强调色
const TEXT := Color("f4ead7") # 主文字
const MUTED := Color("99adc3") # 次要信息
const HOLD := .32 # 单次演出之间的空拍秒数
const GROUPS := ["基础行动", "元素", "关键词"]
const CUTS := [0,5,10,25] # 与通用行动表和关键词表的分组边界一致
const HINTS := {
	&"water_spread": "同排左右邻位各接收一道水流",
	&"dark_repeat": "连续演示三击，实战次数由暗元素决定",
	&"wood_pierce": "前后排穿刺，刺尖接触卡边时命中",
	&"fire_burn": "持续灼烧，每跳增强，最后一跳收焰",
	&"balance": "左侧为前排日相，右侧为后排月相",
	&"neighbor": "同族相邻时，火光围绕种族图标呼吸",
	&"cover": "演示中间符文槽被遮蔽",
	&"fatigue": "随从疲劳减益，雾气与液滴定位到生命图标",
	&"trade": "仅明确的交易效果触发，左侧付款，右侧收款",
	&"quest": "任务实际授奖时触发",
	&"dazzling": "卡背金光，随状态持续",
	&"shadow": "影蔽生效时优先于耀眼",
}
var _colors := OptionButton.new()
var stage := Stage.new()
var speed := 1.0
var _viewport := SubViewport.new()
var _timeline := HSlider.new()
var _pause := Button.new()
var _key_frame := Button.new()
var _clock := Label.new()
var _title := Label.new()
var _hint := Label.new()
var _current := Label.new()
var _previous := Button.new()
var _message := Label.new()
var _groups: Array[Button] = []
var _buttons: Array[Button] = []
var _styles: Array[Button] = []
var _ids := Catalog.all()


func _label(txt: String, font_size: int, color: Color = MUTED, label := Label.new()) -> Label:
	label.text = txt
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color)
	return label


func _button(txt: String, fn: Callable, button := Button.new(), grouped := false) -> Button:
	button.text = txt
	button.toggle_mode = grouped
	button.add_theme_font_size_override("font_size",15)
	button.custom_minimum_size.y = 30
	if fn.is_valid(): button.pressed.connect(fn)
	for state: String in ["normal","hover","pressed","hover_pressed"]:
		var box := StyleBoxFlat.new()
		var active := state.ends_with("pressed")
		box.bg_color = Color("394d5d") if active else (Color("283849") if state == "hover" else Color("1d2936"))
		box.set_corner_radius_all(4)
		box.content_margin_left = 10
		box.content_margin_right = 10
		if active:
			box.border_width_left = 3
			box.border_color = ACCENT
		button.add_theme_stylebox_override(state,box)
		button.add_theme_color_override("font_color" if state == "normal" else "font_"+state+"_color", ACCENT if active else TEXT)
	return button


func _ready() -> void:
	name = "HandDrawnPreview"
	theme = Theme.new()
	theme.default_font = preload("res://scripts/ui/ui_typography.gd").font()
	theme.default_font_size = 15
	var body := VBoxContainer.new()
	body.custom_minimum_size = Vector2(1192,643)
	body.add_theme_constant_override("separation",12)
	add_child(body)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation",12)
	body.add_child(header)
	header.add_child(_button("← 返回调试器",func() -> void: closed.emit()))
	header.add_child(_label("手绘战斗特效",23,TEXT))
	var count := _label("  %d 类    /    %d 款" % [_ids.size(), Catalog.style_count()],15)
	count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(count)
	var tabs := ButtonGroup.new()
	for i: int in GROUPS.size():
		var tab := _button(GROUPS[i],select.bind(CUTS[i]),Button.new(),true)
		tab.button_group = tabs
		tab.custom_minimum_size.x = 105
		_groups.append(tab)
		header.add_child(tab)
	body.add_child(HSeparator.new())
	var row := HBoxContainer.new()
	body.add_child(row)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation",19)
	var topics := VBoxContainer.new()
	topics.custom_minimum_size.x = 164
	topics.add_theme_constant_override("separation",5)
	row.add_child(topics)
	var choices := ButtonGroup.new()
	for i: int in _ids.size():
		var item := _button("%02d    %s" % [i+1,Catalog.label(_ids[i])],select.bind(i),Button.new(),true)
		item.button_group = choices
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_buttons.append(item)
		topics.add_child(item)
	var center := VBoxContainer.new()
	center.add_theme_constant_override("separation",10)
	row.add_child(center)
	var heading := HBoxContainer.new()
	heading.add_child(_label("",19,TEXT,_title))
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(_label("",14,MUTED,_clock))
	center.add_child(heading)
	# 3 倍整数采样，显示时线性二合一。兼容渲染器不支持 2D MSAA。
	_viewport.size = Vector2i(Stage.VIEW)*3
	_viewport.size_2d_override = Stage.VIEW
	_viewport.size_2d_override_stretch = true
	_viewport.disable_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_viewport)
	_viewport.add_child(stage)
	var screen := TextureRect.new()
	screen.custom_minimum_size = Stage.VIEW*1.5
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	screen.texture = _viewport.get_texture()
	center.add_child(screen)
	_timeline.step = .001 # 战斗毫秒
	_timeline.value_changed.connect(_freeze)
	center.add_child(_timeline)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation",9)
	center.add_child(bar)
	_pause.toggle_mode = true
	_pause.toggled.connect(func(stop: bool) -> void: _pause.text = "继续" if stop else "暂停")
	bar.add_child(_button("暂停",Callable(),_pause,true))
	bar.add_child(_button("重播",_replay))
	bar.add_child(_button("关键帧",func() -> void: _freeze(stage.impact_delay),_key_frame))
	var rates := OptionButton.new()
	for rate: float in [1.0,.5,.25]: rates.add_item("%s×" % rate)
	rates.item_selected.connect(func(i: int) -> void: speed = pow(.5,i))
	bar.add_child(rates)
	var release := CheckButton.new()
	release.name = "ReleasePreview"
	release.text = "演示解除"
	release.tooltip_text = "第七、八款持续状态在完整一周后演示解除；仍可暂停或倒拖。"
	release.toggled.connect(func(enabled: bool) -> void:
		stage.release_preview = enabled
		_show(stage.key,stage.style)
	)
	bar.add_child(release)
	var isolate := CheckButton.new()
	isolate.name = "EffectOnly"
	isolate.text = "只看特效"
	isolate.toggled.connect(func(enabled: bool) -> void:
		stage.card_layer.visible = not enabled
		seek(stage.elapsed)
	)
	isolate.size_flags_horizontal = Control.SIZE_SHRINK_END | Control.SIZE_EXPAND
	bar.add_child(isolate)
	var menu := VBoxContainer.new()
	menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.add_theme_constant_override("separation",7)
	row.add_child(menu)
	for item: String in Stage.COLOR_NAMES: _colors.add_item(item)
	_colors.item_selected.connect(func(i: int) -> void:
		stage.select_color(i)
		seek(stage.elapsed)
	)
	menu.add_child(_colors)
	menu.add_child(_label("款式",17,ACCENT))
	var group := ButtonGroup.new()
	var max_styles := 0
	for key: StringName in _ids: max_styles = maxi(max_styles, Catalog.names(key).size())
	for i: int in max_styles:
		var option := _button("",choose.bind(i),Button.new(),true)
		option.button_group = group
		option.custom_minimum_size.y = 36
		option.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_styles.append(option)
		menu.add_child(option)
	menu.add_child(_label("",14,MUTED,_hint))
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu.add_child(_label("",15,ACCENT,_current))
	menu.add_child(_button("应用当前款",_save.bind(false)))
	menu.add_child(_button("",_save.bind(true),_previous))
	menu.add_child(HSeparator.new())
	var apply_row := HBoxContainer.new()
	menu.add_child(apply_row)
	for latest: bool in [false, true]:
		var apply_all := _button("全用新版" if latest else "全用首款", _apply_set.bind(latest))
		apply_all.tooltip_text = "保存并应用全部 25 类的" + ("正式新版" if latest else "原有首款")
		apply_all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		apply_row.add_child(apply_all)
	body.add_child(_label("选款可预览。应用后自动保存，在下一次特效触发时使用。",14,MUTED,_message))
	select(0)


func select(index: int) -> void:
	var group := 0 if index < CUTS[1] else 1 if index < CUTS[2] else 2
	_groups[group].button_pressed = true
	for i: int in _buttons.size():
		_buttons[i].visible = i >= CUTS[group] and i < CUTS[group+1]
	_buttons[index].button_pressed = true
	var key: StringName = _ids[index]
	var variants := Catalog.names(key)
	for i: int in _styles.size():
		_styles[i].visible = i < variants.size()
		if _styles[i].visible:
			var mark := "    自由" if group == 2 and i in [3, 4] else ""
			if i == Catalog.default_style(key): mark = "    默认"
			_styles[i].text = "%02d    %s%s" % [i+1,variants[i],mark]
	_previous.text = "关闭这项表现" if group == 2 else "沿用原特效"
	_hint.text = HINTS.get(key,"持续状态生效时循环播放" if key in Catalog.LOOPS else "第 8 款为新版，前七款可随时回看" if group == 2 else "发出、路径与命中使用同一款式")
	_key_frame.text = "关键帧" if group == 2 or key == &"fire_burn" else "命中帧"
	_show(key,maxi(0,Catalog.selected(key)))


func choose(version: int) -> void:
	_show(stage.key,version)


func _show(key: StringName, version: int) -> void:
	_colors.visible = Catalog.is_tide(key, version) or Catalog.is_basic_3d(key, version)
	_styles[version].button_pressed = true
	stage.select(key,version)
	_title.text = Catalog.label(key) + "   /   " + Catalog.names(key)[version]
	_timeline.max_value = stage.duration
	_current_style()
	_replay()


func _replay() -> void:
	_pause.button_pressed = false
	seek(0)


func _process(delta: float) -> void:
	if _pause.button_pressed: return
	var looping := stage.key in Catalog.LOOPS and not (stage.release_preview and Catalog.supports_release(stage.style))
	seek(fmod(stage.elapsed + delta * speed,stage.duration + (0.0 if looping else HOLD)))


func _freeze(value: float) -> void:
	_pause.button_pressed = true
	seek(value)


func seek(seconds: float) -> void:
	stage.seek(seconds)
	_timeline.set_value_no_signal(seconds)
	_clock.text = "%.2f  /  %.2f s" % [minf(seconds,stage.duration),stage.duration]
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _current_style() -> void:
	var live := Catalog.selected(stage.key)
	var displayed: String = ("已关闭" if stage.key in Catalog.KEYWORDS else "原特效") if live < 0 else Catalog.names(stage.key)[live]
	_current.text = "实战    " + displayed


func _save(disable: bool) -> void:
	_commit({stage.key: -1 if disable else stage.style})


func _apply_set(latest: bool) -> void:
	var selection := {}
	for key: StringName in _ids: selection[key] = Catalog.default_style(key) if latest else 0
	_commit(selection)


func _commit(selection: Dictionary) -> void:
	var error := Catalog.apply(selection)
	if error != OK:
		_message.text = "保存失败，原设置保留。%s" % error_string(error)
		return
	if selection.size() > 1:
		choose(Catalog.selected(stage.key))
		_message.text = "已保存全部 %d 项%s。每项都可以单独换款。" % [_ids.size(), "首款" if stage.style == 0 else "新版"]
	else:
		_current_style()
		_message.text = "已保存「%s」的实战选择。" % Catalog.label(stage.key)
