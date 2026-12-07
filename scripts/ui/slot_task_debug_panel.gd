extends Control

## 此面板只保存草稿。GameDisplay 确认当前档位并提交。
signal apply_requested(changes: Dictionary)
signal close_requested

const Style = preload("res://scripts/ui/menu_style.gd")
const PANEL_RECT := Rect2(296, 62, 688, 596) # 局外任务清单在逻辑画布上的位置和尺寸
const LIST_HEIGHT := 320 # 任务列表一次露出当前七项，后续增加时可独立滚动

var slot_index: int
var task_records: Dictionary
var _saved: Dictionary = {}
var _checks: Dictionary[String, CheckBox] = {}
var _qualifications: Dictionary[String, Label] = {}
var _apply: Button
var _status: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = Style.make_theme()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7) # 保留书架轮廓以提示正在编辑局外档位
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var panel := PanelContainer.new()
	panel.position = PANEL_RECT.position
	panel.size = PANEL_RECT.size
	add_child(panel)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 14) # 页头、列表和操作栏之间的距离
	panel.add_child(layout)
	var title := _label(layout, "存档 %02d · 任务完成情况" % (slot_index + 1), 26)
	title.name = "SlotTaskDebugTitle"
	_label(layout, "勾选表示已完成，保存时授予任务资格并应用内容解锁。\n取消勾选后可重试，保留已有资格和解锁。", 16)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = LIST_HEIGHT
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	layout.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 5) # 各任务的垂直间隔
	scroll.add_child(rows)
	var tasks: Array = TaskCatalog.all().values()
	tasks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.code.naturalnocasecmp_to(b.code) < 0)
	for task: Dictionary in tasks:
		if not task.implemented: continue
		var id: String = task.id
		var row := HBoxContainer.new()
		rows.add_child(row)
		var check := CheckBox.new()
		check.name = "TaskComplete_" + id
		check.text = "%s  %s" % [task.code, task.source["名称"]]
		check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		check.custom_minimum_size.y = 38 # 单行任务触控区高度
		check.add_theme_font_size_override("font_size", 20)
		check.toggled.connect(_draft_changed.unbind(1))
		row.add_child(check)
		_checks[id] = check
		_qualifications[id] = _label(row, "", 16)

	_status = _label(layout, "", 16)
	_status.name = "SlotTaskDebugStatus"
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 12) # 提交和关闭之间的距离
	layout.add_child(actions)
	_apply = Style.button(actions, "应用并保存", "ApplySlotTaskDebug", func(): apply_requested.emit(_changes()))
	var close := Style.button(actions, "关闭 · F2", "CloseSlotTaskDebug", close_requested.emit)
	for button: Button in [_apply, close]:
		button.custom_minimum_size.x = 184 # 两个操作按钮各自的宽度
		button.add_theme_font_size_override("font_size", 20)
	sync_records(task_records)


func _label(parent: Control, caption: String, pixels: int) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", pixels)
	parent.add_child(label)
	return label


func _changes() -> Dictionary:
	var changes := {}
	for id: String in _checks:
		if _checks[id].button_pressed != _saved[id]:
			changes[id] = _checks[id].button_pressed
	return changes


func _draft_changed() -> void:
	_apply.disabled = _changes().is_empty()
	_status.text = "" if _apply.disabled else "有未保存的修改"


func sync_records(records: Dictionary) -> void:
	for id: String in _checks:
		var task: Dictionary = records.get(id, {})
		_saved[id] = task.get("completed", false)
		_checks[id].set_pressed_no_signal(_saved[id])
		_qualifications[id].text = "已获资格" if task.get("purchased", false) else "未获资格"
	_draft_changed()


func show_save_result(success: bool) -> void:
	_status.text = "当前存档的任务状态已保存" if success else "保存失败，草稿仍可重试"
