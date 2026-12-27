extends Control

signal start_requested(slot: int)
signal quit_requested

const Style = preload("res://scripts/ui/menu_style.gd")
const Monitor = preload("res://scripts/ui/arcade_monitor.gd")
const Hub = preload("res://scripts/ui/arcade_hub.gd")
const CANVAS := Vector2(1280, 720) # 存档选择的逻辑画布大小
const MACHINE_X := Vector3(-306, 358, 1022) # 左、中、右机器沿用原稿位置
const MACHINE_Y := 100.0 # 三台机器离画布上缘的距离
const SLIDE_SECONDS := 0.30 # 相邻存档滑到中间的时长
const FLASH_SECONDS := 0.26 # 恢复对局前显像管闪亮和收束的时间
const ENTER_SECONDS := 0.48 # 主机进入大厅落点或放大屏幕的时间
const RESUME_GLASS_OVERSCAN := 1.04 # 续局放大后把弧形显像管边缘移到画布外
const SIDE_EXIT_SECONDS := 0.32 # 两侧主机分别飞出画面的时间
const PICKER_FADE_SECONDS := 0.18 # 进大厅时档号、示意卡带和选档按钮淡出的时间
const MONITOR_GLOW_SPREAD := 17.0 # 指向主机时，轮廓呼吸光扩散的逻辑像素距离

var slots: RunSlotService
var _machines: Array[Control] = []
var _slot_decorations: Array[Control] = []
var _slot_buttons: Array[Button] = []
var _slot_badges: Array[Label] = []
var _previews: Array[Dictionary] = []
var _status: Label
var _actions: Control
var _delete_button: Button
var _delete_dialog: ConfirmationDialog
var _delete_target := -1
var _shade: ColorRect
var _motion: Tween
var _busy := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	theme = Style.make_theme()
	var background := ColorRect.new()
	background.color = Color.BLACK
	background.size = CANVAS
	add_child(background)
	var title := _label(self, ProjectSettings.get_setting("application/config/name"), Rect2(0, 12, CANVAS.x, 44), 34)
	title.name = "GameTitle"
	var localized: Dictionary = ProjectSettings.get_setting("application/config/name_localized", {})
	var subtitle := _label(self, localized.get("en", title.text), Rect2(0, 58, CANVAS.x, 26), 17)
	subtitle.name = "GameSubtitle"
	_machines.resize(RunSlotService.SLOT_COUNT)
	_slot_decorations.resize(RunSlotService.SLOT_COUNT)
	_slot_buttons.resize(RunSlotService.SLOT_COUNT)
	_slot_badges.resize(RunSlotService.SLOT_COUNT)
	for index: int in RunSlotService.SLOT_COUNT:
		_previews.append({})
		_build_machine(index)
	_actions = Control.new()
	_actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_actions)
	_status = _label(_actions, "", Rect2(265, 624, 748, 74), 17)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_delete_button = _action("删除存档", "DeleteSlotButton", Vector2(32, 641), _request_delete)
	_action("退出游戏", "QuitButton", Vector2(1088, 641), quit_requested.emit)
	_delete_dialog = ConfirmationDialog.new()
	_delete_dialog.title = "删除存档"
	_delete_dialog.ok_button_text = "删除"
	_delete_dialog.cancel_button_text = "取消"
	_delete_dialog.confirmed.connect(_delete_selected)
	add_child(_delete_dialog)
	_shade = ColorRect.new()
	_shade.size = CANVAS
	_shade.color = Color(0, 0, 0, 0)
	_shade.hide()
	add_child(_shade)
	refresh()
	_place_carousel()


func _build_machine(index: int) -> void:
	var machine := Monitor.new()
	machine.name = "Monitor%d" % (index + 1)
	add_child(machine)
	_machines[index] = machine
	var decoration := Control.new()
	decoration.mouse_filter = Control.MOUSE_FILTER_IGNORE
	machine.add_child(decoration)
	_slot_decorations[index] = decoration
	var bounds := Rect2(Vector2.ZERO, Monitor.BODY_SIZE)
	var glow := Monitor.silhouette_glow(decoration, Monitor.BODY, bounds, MONITOR_GLOW_SPREAD, true)
	glow.name = "HoverGlow"
	var dock := Control.new()
	dock.name = "CartridgeSlots"
	dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	decoration.add_child(dock)
	var button := Monitor.hotspot(decoration, bounds, "Slot%d" % (index + 1), "", _activate.bind(index))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.mouse_entered.connect(func():
		if not _busy: glow.show())
	button.mouse_exited.connect(glow.hide)
	_slot_buttons[index] = button
	var badge := _label(decoration, "存档 %02d" % (index + 1), Rect2(60, 74, 180, 38), 22)
	badge.add_theme_color_override("font_color", Color("ffe5af"))
	badge.add_theme_color_override("font_outline_color", Color("231820"))
	badge.add_theme_constant_override("outline_size", 4) # 雪花和白屏上均能看清档位
	_slot_badges[index] = badge


func _draw_slot_cartridges(index: int, loadout: Dictionary) -> void:
	var dock := _slot_decorations[index].get_node("CartridgeSlots")
	var previous: Dictionary = _previews[index].get("cartridges", {})
	for kind: String in Monitor.SLOTS:
		var current := dock.get_node_or_null(kind)
		if current != null:
			if previous.get(kind, "") == loadout.get(kind, ""): continue
			current.free()
		var bounds: Rect2 = Monitor.SLOTS[kind]
		var holder := Control.new()
		holder.name = kind
		holder.position = bounds.position
		holder.size = bounds.size
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dock.add_child(holder)
		Monitor.draw_slot(holder, kind, loadout.get(kind, ""))


func _label(parent: Control, word: String, bounds: Rect2, pixels: int) -> Label:
	var label := Label.new()
	label.text = word
	label.position = bounds.position
	label.size = bounds.size
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_shadow_color", Color("211417"))
	label.add_theme_constant_override("shadow_offset_y", 2) # 存档文字的像素阴影偏移
	parent.add_child(label)
	return label


func _action(title: String, node_name: String, at: Vector2, callback: Callable) -> Button:
	var button := Style.button(_actions, title, node_name, callback)
	button.custom_minimum_size = Vector2(160, 45) # 选档界面操作按钮尺寸
	button.size = button.custom_minimum_size
	button.position = at
	button.add_theme_font_size_override("font_size", 20) # 选档界面操作文字大小
	return button


func refresh() -> void:
	for index: int in RunSlotService.SLOT_COUNT:
		_refresh_slot(index)
	_sync_selection()


func _refresh_slot(index: int) -> void:
	var preview := slots.preview_slot(index)
	# 大厅会借走机身，回到选档时即使存档没变，新机身也要第一次装上卡带。
	if preview == _previews[index] and _slot_decorations[index].has_node("CartridgeSlots/hero"): return
	_draw_slot_cartridges(index, preview.get("cartridges", {}))
	_previews[index] = preview
	_slot_buttons[index].tooltip_text = "存档 %d · %s" % [index + 1, preview.description]
	match preview.stage:
		"empty": _machines[index].show_signal(Monitor.PictureSignal.SNOW)
		"active": _machines[index].show_stage(preview.pack)
		"error": _machines[index].show_signal(Monitor.PictureSignal.ERROR)
		_: _machines[index].show_signal(Monitor.PictureSignal.WHITE)


func _sync_selection() -> void:
	var preview: Dictionary = _previews[slots.selected_slot]
	_delete_button.disabled = preview.stage == "empty" or _busy


func _position_of(index: int) -> int:
	return posmod(index - slots.selected_slot + 1, RunSlotService.SLOT_COUNT)


func _place_carousel() -> void:
	for index: int in _machines.size():
		_machines[index].position = Vector2(MACHINE_X[_position_of(index)], MACHINE_Y)
	_layout_badges()


func _layout_badges() -> void:
	for index: int in _slot_badges.size():
		var where := _position_of(index)
		_slot_badges[index].position.x = [322.0, 192.0, 66.0][where]
		_slot_badges[index].show()


func _activate(index: int) -> void:
	if _busy or is_instance_valid(_motion) and _motion.is_running(): return
	if index == slots.selected_slot:
		_busy = true
		_slot_decorations[index].get_node("HoverGlow").hide()
		_sync_selection()
		start_requested.emit(index)
		return
	var old_center := slots.selected_slot
	var direction := _position_of(index) - 1
	var error := slots.select_slot(index)
	if error != OK:
		show_error("无法保存存档选择（错误码 %d）" % error)
		return
	_status.text = ""
	_sync_selection()
	_motion = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var step := MACHINE_X.z - MACHINE_X.y
	for other: int in _machines.size():
		var machine := _machines[other]
		var destination := MACHINE_X[_position_of(other)]
		if other == index or other == old_center:
			_motion.tween_property(machine, "position:x", destination, SLIDE_SECONDS)
		else:
			# 第三台先从原侧滑出去，随后从相反方向滑回露出的边缘。
			var origin := machine.position.x
			_motion.tween_method(_wrap_machine.bind(machine, origin, destination, step, direction), 0.0, 1.0, SLIDE_SECONDS)
	for badge: Label in _slot_badges: badge.hide()
	_motion.finished.connect(_layout_badges)
	_slot_buttons[index].grab_focus()


func _wrap_machine(amount: float, machine: Control, origin: float, destination: float, step: float, direction: int) -> void:
	if amount < 0.5:
		machine.position.x = lerpf(origin, origin - 2.0 * step * direction, amount)
	else:
		machine.position.x = lerpf(destination + step * direction, destination, (amount - 0.5) * 2.0)


func entry_stage(index: int) -> String:
	return _previews[index].stage


func move_to_hub(index: int) -> Control:
	var machine := _machines[index]
	machine.z_index = 2
	_slot_buttons[index].release_focus()
	var departure := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC)
	for other: int in _machines.size():
		if other == index: continue
		var edge := -Monitor.BODY_SIZE.x if _position_of(other) == 0 else CANVAS.x
		departure.tween_property(_machines[other], "position:x", edge, SIDE_EXIT_SECONDS).set_ease(Tween.EASE_IN)
	departure.tween_property(_actions, "modulate:a", 0.0, PICKER_FADE_SECONDS)
	departure.tween_property(_slot_decorations[index], "modulate:a", 0.0, PICKER_FADE_SECONDS)
	departure.tween_property(machine, "position", Hub.RACK_POSITION + Hub.MONITOR_POSITION, ENTER_SECONDS).set_ease(Tween.EASE_IN_OUT)
	await departure.finished
	# 档号和示意卡带属于选档界面，移交保留原来的机身和显像管节点。
	_slot_decorations[index].free()
	remove_child(machine)
	machine.z_index = 0
	_build_machine(index)
	return machine


func play_entry(index: int) -> void:
	var machine := _machines[index]
	var active := entry_stage(index) == "active"
	machine.z_index = 2
	_slot_badges[index].hide()
	_slot_buttons[index].release_focus()
	_shade.z_index = 1
	_shade.color = Color(0, 0, 0, 0)
	_shade.show()
	var power := create_tween().set_parallel(true)
	power.tween_method(machine.flash, 0.0, 1.0, FLASH_SECONDS)
	power.tween_property(_shade, "color:a", 1.0, FLASH_SECONDS)
	if active:
		power.tween_property(_slot_decorations[index], "modulate:a", 0.0, PICKER_FADE_SECONDS)
	await power.finished
	machine.flash(0.0)
	var goal_position := Hub.RACK_POSITION + Hub.MONITOR_POSITION
	var goal_scale := 1.0 # 局外画面直接使用原稿像素
	if active:
		# 放大到玻璃覆盖画布，保留游戏机画面与局内CRT之间的视觉联系。
		goal_scale = maxf(CANVAS.x / Monitor.GLASS.size.x, CANVAS.y / Monitor.GLASS.size.y) * RESUME_GLASS_OVERSCAN
		goal_position = CANVAS * 0.5 - Monitor.GLASS.get_center() * goal_scale
	var movement := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	movement.tween_property(machine, "position", goal_position, ENTER_SECONDS)
	movement.tween_property(machine, "scale", Vector2.ONE * goal_scale, ENTER_SECONDS)
	await movement.finished


func show_error(message: String) -> void:
	_reset_visuals()
	_status.text = message


func reset() -> void:
	_reset_visuals()
	_status.text = ""
	refresh()
	show()


func _reset_visuals() -> void:
	_busy = false
	_actions.modulate.a = 1.0
	_shade.hide()
	if is_instance_valid(_motion): _motion.kill()
	for machine: Control in _machines:
		machine.z_index = 0
		machine.scale = Vector2.ONE
		machine.flash(0.0)
	for decoration: Control in _slot_decorations:
		decoration.modulate.a = 1.0
	_place_carousel()
	_sync_selection()


func _request_delete() -> void:
	if _busy or not slots.has_slot(slots.selected_slot): return
	_delete_target = slots.selected_slot
	_delete_dialog.dialog_text = "确定删除存档 %d？本局、声望、发现、解锁与收藏将全部清除。" % (_delete_target + 1)
	Style.popup_for_display(_delete_dialog, Vector2i(550, 206))


func _delete_selected() -> void:
	var error := slots.delete_slot(_delete_target)
	if _delete_target >= 0: _refresh_slot(_delete_target)
	_delete_target = -1
	_sync_selection()
	if error != OK:
		show_error("删除失败（错误码 %d）" % error)


func _gui_input(event: InputEvent) -> void:
	if _busy or _delete_dialog.visible: return
	var step := Style.horizontal_wheel_step(event)
	if step == 0: return
	_activate(posmod(slots.selected_slot + step, RunSlotService.SLOT_COUNT))
	accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or _busy: return
	if event.is_action_pressed("ui_left"):
		_activate(posmod(slots.selected_slot - 1, RunSlotService.SLOT_COUNT))
	elif event.is_action_pressed("ui_right"):
		_activate(posmod(slots.selected_slot + 1, RunSlotService.SLOT_COUNT))
	else:
		return
	get_viewport().set_input_as_handled()
