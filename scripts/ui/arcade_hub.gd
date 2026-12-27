extends Control

signal play_requested(main_id: String, side_id: String)
signal task_requested(id: String)
signal gallery_requested
signal settings_requested
signal return_requested

enum CarryGesture { PICKING_UP, DRAGGING, CLICK_CARRY, PLACING }

const Style = preload("res://scripts/ui/menu_style.gd")
const Monitor = preload("res://scripts/ui/arcade_monitor.gd")
const PropFeedback = preload("res://scripts/ui/arcade_prop_feedback.gd")
const SHELF_PROPS_SHADER := preload("res://shaders/arcade_shelf_props.gdshader")
const SHELVES := preload("res://assets/ui/arcade/shelves.png")
const PLAY := preload("res://assets/ui/arcade/play.png")
const HERO_NAMES := {"ioann_warden": "伊奥恩", "lyste": "莉丝忒", "six_eyed_raven": "六目血鸦"}
const VIEW_SIZE := Vector2(1280, 720) # 16:9视窗一次只截取相邻两区
const RACK_POSITION := Vector2(0, -2) # 初始截取英雄区和主机区，上下只裁木框边缘
const TASK_VIEW_X := -523.0 # 从原稿左侧内立柱开始，截取主机区和卡带区
const SWITCH_EDGE := 23.0 # 鼠标进入屏幕左右边缘多少逻辑像素时切换
const SWITCH_SECONDS := 0.32 # 货架从一组区域平滑移到另一组的时长
const DRAG_THRESHOLD := 6.0 # 按住时超过多少逻辑像素才从单击拾取转为拖放
const CARTRIDGE_FLIGHT_SECONDS := 0.15 # 和局内卡牌归位一致的飞入时长
const INSERT_LIFT := 32.0 # 卡带入槽前停在接口上方的距离
const INSERT_SECONDS := 0.13 # 卡带对准后向下插入的时长
const ARRIVAL_REVEAL_SECONDS := 0.29 # 主机入位后货架和卡带淡入的时间
const ARRIVAL_FLASH_SECONDS := 0.25 # 周围亮起后显像管切为大厅信号的时间
const MONITOR_POSITION := Vector2(576, 194) # 主机相对货架原稿左上角的位置
const RACK_SIZE := Vector2(1803, 725) # 货架原稿的裁切范围
const HERO_POSITIONS := [Vector2(68, 47), Vector2(304, 47), Vector2(70, 220)] # 左侧英雄在原稿货架的落点
const TASKS_PER_PAGE := 8 # 下方卡带收纳格每页的数量
const BLINK_SECONDS := 1.02 # 街机PLAY一亮一暗的周期
const GLOW_MARGIN := 8.0 # PLAY高亮向字形外扩散的范围
const GLOW_COLOR := Vector3(1.0, 0.95, 0.75) # 指向PLAY时的暖白高亮色

var next_run_seed := randi() # 大厅预览和点击 PLAY 共用本次抽签
var progress: ProfileProgress
var save_loadout: Callable
var monitor: Control
var _installed := {"hero": ProfileProgress.INITIAL_HERO, "main": "", "side": ""}
var _page := 0
var _rack: Control
var _shelf_art: TextureRect
var _library: Control
var _dock: Control
var _play_button: Button
var _play_art: TextureRect
var _play_glow: ColorRect
var _status: Label
var _blink_time := 0.0
var _view_tween: Tween
var _task_view := false
var _arriving := false
var _display: Control
var _drag := {}
var _carried_art: TextureRect
var _flights := 0
var _props: Dictionary[Button, Control] = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	theme = Style.make_theme()
	var background := ColorRect.new()
	background.color = Color.BLACK
	background.size = VIEW_SIZE
	add_child(background)
	_rack = Control.new()
	_rack.position = RACK_POSITION
	_rack.size = RACK_SIZE
	_rack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rack)
	_shelf_art = Monitor.picture(_rack, SHELVES, Rect2(Vector2.ZERO, RACK_SIZE))
	var shelf_material := ShaderMaterial.new()
	shelf_material.shader = SHELF_PROPS_SHADER
	_shelf_art.material = shelf_material
	_arriving = monitor != null
	if not _arriving: monitor = Monitor.new()
	monitor.position = MONITOR_POSITION
	_rack.add_child(monitor)
	_build_play()
	_status = _label(monitor, "", Rect2(62, 69, 440, 36), 18)
	_status.add_theme_color_override("font_outline_color", Color("25131a"))
	_status.add_theme_constant_override("outline_size", 4) # 提示文字在主机屏幕上的描边
	_build_prop(monitor, Monitor.BODY, Rect2(482, 435, 46, 46), PropFeedback.Finish.Kind.POWER,
		Rect2(479, 432, 52, 52), "HubReturnButton", "返回存档选择", return_requested.emit)
	_build_prop(_rack, SHELVES, Rect2(594, 66, 555, 43), PropFeedback.Finish.Kind.RULEBOOK,
		Rect2(592, 64, 557, 46), "HubSettingsButton", "规则书 · 设置", settings_requested.emit)
	_build_prop(_rack, SHELVES, Rect2(1140, 66, 99, 635), PropFeedback.Finish.Kind.COLLECTION,
		Rect2(1156, 67, 79, 631), "GalleryButton", "珍藏册", gallery_requested.emit)
	_library = Control.new()
	_library.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rack.add_child(_library)
	_dock = Control.new()
	_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	monitor.add_child(_dock)
	_build_view_switch()
	_display = get_tree().get_first_node_in_group(&"game_display_shell") as Control
	get_window().focus_exited.connect(cancel_cartridge)
	refresh_tasks()
	if _arriving:
		_set_scenery_alpha(0.0)
		_play_art.hide()


func _set_scenery_alpha(alpha: float) -> void:
	_shelf_art.modulate.a = alpha
	_library.modulate.a = alpha
	_dock.modulate.a = alpha
	for button: Button in _props:
		if button.name != "HubReturnButton": _props[button].modulate.a = alpha


func _build_prop(parent: Control, atlas: Texture2D, region: Rect2, kind: PropFeedback.Finish.Kind, bounds: Rect2, node_name: String, hint: String, action: Callable) -> void:
	var texture := AtlasTexture.new()
	texture.atlas = atlas
	texture.region = region
	texture.filter_clip = true
	var prop := PropFeedback.new()
	prop.name = node_name + "Prop"
	prop.texture = texture
	prop.kind = kind
	prop.position = region.position
	parent.add_child(prop)
	var button := Monitor.hotspot(parent, bounds, node_name, hint, _activate_prop.bind(action))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_props[button] = prop


func _activate_prop(action: Callable) -> void:
	if not _drag.is_empty() or _flights > 0 or _arriving: return
	_reset_prop_feedback()
	action.call()


func _reset_prop_feedback() -> void:
	for prop: Control in _props.values(): prop.reset()


func _update_prop_feedback() -> void:
	var enabled := _drag.is_empty() and _flights == 0 and not _arriving and get_window().has_focus()
	if is_instance_valid(_view_tween) and _view_tween.is_running(): enabled = false
	if is_instance_valid(_display): enabled = enabled and _display._get_gamepad_menu() == self
	for button: Button in _props:
		if enabled: _props[button].highlight(button.is_hovered() or button.has_focus())
		else: _props[button].reset()


func reveal_arrival() -> void:
	var reveal := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	reveal.tween_method(_set_scenery_alpha, 0.0, 1.0, ARRIVAL_REVEAL_SECONDS)
	await reveal.finished
	var flash := create_tween()
	flash.tween_method(monitor.flash, 0.0, 0.5, ARRIVAL_FLASH_SECONDS * 0.5)
	flash.tween_callback(_show_stage)
	flash.tween_method(monitor.flash, 0.5, 1.0, ARRIVAL_FLASH_SECONDS * 0.5)
	await flash.finished
	monitor.flash(0.0)
	_arriving = false


func _build_view_switch() -> void:
	for right: bool in [false, true]:
		var edge := Control.new()
		edge.position.x = VIEW_SIZE.x - SWITCH_EDGE if right else 0.0
		edge.size = Vector2(SWITCH_EDGE, VIEW_SIZE.y)
		edge.mouse_filter = Control.MOUSE_FILTER_PASS
		edge.mouse_entered.connect(_switch_view.bind(right))
		add_child(edge)


func _gui_input(event: InputEvent) -> void:
	var step := Style.horizontal_wheel_step(event)
	if step == 0: return
	_switch_view(step > 0)
	accept_event()


func _switch_view(show_tasks: bool) -> void:
	if _arriving or show_tasks == _task_view: return
	_reset_prop_feedback()
	_task_view = show_tasks
	if is_instance_valid(_view_tween): _view_tween.kill()
	_view_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var target := TASK_VIEW_X if show_tasks else RACK_POSITION.x
	_view_tween.tween_method(_position_rack, _rack.position.x, target, SWITCH_SECONDS)
	_view_tween.tween_callback(_release_offscreen_focus)
	_view_tween.finished.connect(_refresh_cartridge_backdrop)
	_refresh_cartridge_backdrop()


func _position_rack(x: float) -> void:
	_rack.position.x = roundf(x)


func _release_offscreen_focus() -> void:
	var focused := get_viewport().gui_get_focus_owner()
	if is_instance_valid(focused) and is_ancestor_of(focused) and not Rect2(Vector2.ZERO, VIEW_SIZE).has_point(focused.get_global_rect().get_center()):
		focused.release_focus()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		_reset_prop_feedback()
		return
	_update_prop_feedback()
	if _arriving: return
	_blink_time = fposmod(_blink_time + delta, BLINK_SECONDS)
	var highlighted := _drag.is_empty() and (_play_button.is_hovered() or _play_button.has_focus())
	var play_visible := highlighted or _blink_time < BLINK_SECONDS * 0.68
	if _play_art.visible != play_visible:
		_play_art.visible = play_visible
		_refresh_cartridge_backdrop()
	_play_glow.visible = highlighted
	if highlighted: _blink_time = 0.0


func _build_play() -> void:
	var bounds := Rect2(195, 260, 166, 21) # 原稿的PLAY字样位置与尺寸
	_play_art = Monitor.picture(monitor, PLAY, bounds)
	_play_glow = Monitor.silhouette_glow(monitor, PLAY, bounds, GLOW_MARGIN, false)
	_play_glow.material.set_shader_parameter("glow_color", GLOW_COLOR)
	_play_button = Monitor.hotspot(monitor, bounds.grow(12), "NewRunButton", "开始本局", _play)
	_play_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _label(parent: Control, text: String, bounds: Rect2, pixels: int) -> Label:
	var label := Label.new()
	label.text = text
	label.position = bounds.position
	label.size = bounds.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", pixels)
	parent.add_child(label)
	return label


func refresh_tasks() -> void:
	_installed = progress.cartridge_loadout()
	_redraw()


func _clear(parent: Control) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func _show_stage() -> void:
	monitor.show_stage(ShortMazeRunState.roll_first_floor(next_run_seed, _installed.main == "tutorial"), false)


func _redraw() -> void:
	if not _arriving: _show_stage()
	_clear(_library)
	_clear(_dock)
	_build_hero_shelf()
	_build_task_shelves()
	for kind: String in Monitor.SLOTS:
		var id: String = _installed[kind]
		var slot := _target(_dock, Monitor.SLOTS[kind], "CartridgeSlot_" + kind)
		Monitor.draw_slot(slot, kind, id)
		if not slot.has_node("CartridgeArt"): continue
		if kind == "hero":
			slot.tooltip_text = HERO_NAMES[id]
		else:
			slot.tooltip_text = _task_name(id)
			slot.gui_input.connect(_inspect_task.bind(id))
		_allow_drag(slot, kind, id, true)


func _build_hero_shelf() -> void:
	_target(_library, Rect2(39, 29, 479, 665), "HeroShelf")
	var index := 0
	for id: String in Monitor.HERO_ART:
		var at: Vector2 = HERO_POSITIONS[index]
		index += 1
		if id == _installed.hero: continue
		var texture: Texture2D = Monitor.HERO_ART[id]
		var hero := _target(_library, Rect2(at, texture.get_size()), "Hero_" + id)
		Monitor.cartridge_art(hero, texture, Vector2.ZERO, "hero", id)
		hero.tooltip_text = HERO_NAMES[id] if id == ProfileProgress.INITIAL_HERO else "%s · 暂未开放" % HERO_NAMES[id]
		_allow_drag(hero, "hero", id)


func _build_task_shelves() -> void:
	var offers: Array[Dictionary] = []
	var owned: Array[Dictionary] = []
	for task: Dictionary in TaskCatalog.visible_tasks(progress):
		if progress.profile.tasks.get(task.id, {}).get("purchased", false):
			owned.append(task)
		else:
			offers.append(task)
	owned.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.code < b.code)
	offers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.code < b.code)
	for index: int in mini(offers.size(), 6):
		var task := offers[index]
		var art_size := Monitor.task_size(task.category)
		var at := Vector2(1339 + (index % 3) * 145, 140 + (index / 3) * 142 - art_size.y) # 底边贴齐原稿货架
		var bounds := Rect2(at, art_size)
		var button := Monitor.hotspot(_library, bounds, "Offer_" + task.id, "%s · %d 声望" % [_task_name(task.id), task.price], task_requested.emit.bind(task.id))
		_draw_task(button, Vector2.ZERO, task, Monitor.TaskArt.FOR_SALE)
	if offers.is_empty():
		_label(_library, "暂无可购买的任务", Rect2(1300, 175, 444, 74), 21)
	_target(_library, Rect2(1340, 406, 366, 285), "OwnedTaskShelf")
	var last_page := maxi(0, ceili(float(owned.size()) / TASKS_PER_PAGE) - 1)
	_page = mini(_page, last_page)
	for cell: int in TASKS_PER_PAGE:
		var index := _page * TASKS_PER_PAGE + cell
		if index >= owned.size(): break
		var task := owned[index]
		if task.id == _installed[task.category]: continue
		var art_size := Monitor.task_size(task.category)
		var at := Vector2(1348 + (cell % 4) * 90, 431 + (cell / 4) * 125 + Monitor.MAIN_HEIGHT - art_size.y) # 主支线贴齐同一收纳底边
		var target := _target(_library, Rect2(at, art_size), "Owned_" + task.id)
		var done: bool = progress.profile.tasks[task.id].completed
		_draw_task(target, Vector2.ZERO, task, Monitor.TaskArt.OWNED, done)
		target.tooltip_text = _task_name(task.id) + (" · 已完成" if done else " · 拖入插槽")
		target.gui_input.connect(_inspect_task.bind(task.id))
		if not done: _allow_drag(target, task.category, task.id)
	_page_button(Rect2(1295, 508, 41, 72), "OwnedPrevious", "◀", -1, _page == 0)
	_page_button(Rect2(1707, 508, 41, 72), "OwnedNext", "▶", 1, _page >= last_page)
	_label(_library, "%d / %d" % [_page + 1, last_page + 1], Rect2(1470, 667, 100, 20), 15)


func _page_button(bounds: Rect2, node_name: String, glyph: String, step: int, disabled: bool) -> void:
	var button := Monitor.hotspot(_library, bounds, node_name, "上一页" if step < 0 else "下一页", _change_page.bind(step))
	button.disabled = disabled
	var caption := _label(button, glyph, Rect2(Vector2.ZERO, bounds.size), 27)
	caption.add_theme_color_override("font_color", Color("746d60") if disabled else Color("4a382e"))


func _task_name(id: String) -> String:
	var task := TaskCatalog.get_task(id)
	return "%s · %s" % [task.code, task.source["名称"]]


func _draw_task(parent: Control, at: Vector2, task: Dictionary, art: Monitor.TaskArt = Monitor.TaskArt.OWNED, done: bool = false) -> void:
	var atlas := Monitor.task_texture(task, art)
	var bounds := Rect2(at, atlas.get_size())
	var image := Monitor.cartridge_art(parent, atlas, at, task.category, task.id)
	if done:
		# 编号跟随原稿纹理置灰，绿勾单独绘制。
		image.material = preload("res://resources/ui/arcade_task_completed.tres")
		var check := _label(parent, "✓", Rect2(bounds.end.x - 27, bounds.position.y + 1, 27, 25), 24)
		check.add_theme_color_override("font_color", Color("83ed86"))
		check.add_theme_color_override("font_outline_color", Color("203720"))
		check.add_theme_constant_override("outline_size", 3) # 绿勾描边宽度


func _target(parent: Control, bounds: Rect2, node_name: String) -> Control:
	var target := Control.new()
	target.name = node_name
	target.position = bounds.position
	target.size = bounds.size
	target.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(target)
	return target


func _allow_drag(source: Control, kind: String, id: String, installed: bool = false) -> void:
	source.gui_input.connect(_grab_cartridge.bind(source, kind, id, installed))
	source.mouse_default_cursor_shape = Control.CURSOR_DRAG


func _grab_cartridge(event: InputEvent, source: Control, kind: String, id: String, installed: bool) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT or not event.pressed: return
	if not _drag.is_empty() or _flights > 0 or _arriving: return
	_reset_prop_feedback()
	source.accept_event()
	get_viewport().gui_release_focus()
	var original := source.get_node("CartridgeArt") as TextureRect
	var to_local := get_global_transform_with_canvas().affine_inverse()
	var at := to_local * original.get_global_transform_with_canvas().origin
	var pointer: Vector2 = to_local * (source.get_global_transform_with_canvas() * event.position)
	_drag = {
		"kind": kind, "id": id, "installed": installed, "original": original,
		"grab": pointer - at, "start": pointer, "gesture": CarryGesture.PICKING_UP,
	}
	original.hide()
	_carried_art = _make_moving_art(kind, id, at)
	if is_instance_valid(_display):
		# 只把手上的卡带移到窗口画布，货架仍以可对齐原稿的 720p 坐标绘制。
		_carried_art.reparent(_display, false)
	_move_cartridge(pointer)
	_refresh_cartridge_backdrop()


func _make_moving_art(kind: String, id: String, at: Vector2) -> TextureRect:
	var texture: Texture2D = Monitor.HERO_ART[id] if kind == "hero" else Monitor.task_texture(TaskCatalog.get_task(id))
	var image := Monitor.cartridge_art(self, texture, at, kind, id)
	image.z_index = 5
	return image


func _move_cartridge(pointer: Vector2) -> void:
	var at: Vector2 = pointer - _drag.grab
	if is_instance_valid(_display):
		var to_display: Transform2D = (
			_display.get_global_transform_with_canvas().affine_inverse()
			* _display.render_container.get_global_transform_with_canvas()
			* get_global_transform_with_canvas()
		)
		# 最近邻保留原图像素，用窗口的一像素来定位，而不是先在内部视口取整。
		_carried_art.position = (to_display * at).round()
		_carried_art.scale = to_display.get_scale()
		# 松手判定沿用画出来的位置，包括窗口像素对齐造成的偏移。
		at = to_display.affine_inverse() * _carried_art.position
	else:
		_carried_art.position = at
	_drag.position = at


func handle_cartridge_pointer(event: InputEventMouse, viewport_point: Vector2) -> bool:
	if _drag.is_empty(): return false
	var pointer := get_global_transform_with_canvas().affine_inverse() * viewport_point
	_move_cartridge(pointer)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		return cancel_cartridge()
	var wheel_step := Style.horizontal_wheel_step(event)
	if wheel_step != 0 and Rect2(Vector2.ZERO, VIEW_SIZE).has_point(pointer):
		_switch_view(wheel_step > 0)
		return true
	if _drag.gesture == CarryGesture.PICKING_UP and pointer.distance_squared_to(_drag.start) > DRAG_THRESHOLD * DRAG_THRESHOLD:
		_drag.gesture = CarryGesture.DRAGGING
	if event is InputEventMouseMotion and Rect2(Vector2.ZERO, VIEW_SIZE).has_point(pointer):
		if pointer.x >= VIEW_SIZE.x - SWITCH_EDGE: _switch_view(true)
		elif pointer.x < SWITCH_EDGE: _switch_view(false)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and _drag.gesture == CarryGesture.CLICK_CARRY:
			_drag.gesture = CarryGesture.PLACING
		elif not event.pressed:
			match _drag.gesture:
				CarryGesture.PICKING_UP: _drag.gesture = CarryGesture.CLICK_CARRY
				CarryGesture.DRAGGING, CarryGesture.PLACING: _finish_drag(_cartridge_receiver())
	return true


func _refresh_cartridge_backdrop() -> void:
	if not is_instance_valid(_display) or _drag.is_empty(): return
	# 手中的卡带由窗口画布独立绘制。原画布只需在切区和 PLAY 灯状态变化时更新。
	_display.internal_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if is_instance_valid(_view_tween) and _view_tween.is_running(): return
	if not RenderingServer.frame_post_draw.is_connected(_freeze_cartridge_backdrop):
		RenderingServer.frame_post_draw.connect(_freeze_cartridge_backdrop, CONNECT_ONE_SHOT)


func _freeze_cartridge_backdrop() -> void:
	if not is_instance_valid(_display) or _drag.is_empty(): return
	if is_instance_valid(_view_tween) and _view_tween.is_running(): return
	_display.internal_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _input(event: InputEvent) -> void:
	if not is_instance_valid(_display) and event is InputEventMouse:
		if handle_cartridge_pointer(event, event.position): get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	if is_instance_valid(_carried_art):
		_restore_backdrop_updates()
		_carried_art.queue_free()


func _restore_backdrop_updates() -> void:
	if is_instance_valid(_display) and is_instance_valid(_display.internal_viewport):
		_display.internal_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func cancel_cartridge() -> bool:
	if _drag.is_empty(): return false
	_finish_drag("")
	return true


func _cartridge_receiver() -> String:
	var kind: String = _drag.kind
	var id: String = _drag.id
	var art_bounds := Rect2(_drag.position, _carried_art.size)
	if _drag.installed:
		if id == "tutorial": return ""
		var shelf := _library.get_node("HeroShelf" if kind == "hero" else "OwnedTaskShelf") as Control
		return "shelf" if _visible_bounds(shelf).intersects(art_bounds) else ""
	if kind != "hero" and not progress.can_equip_cartridge_task(id): return ""
	var best_slot: String
	var best_overlap := 0.0
	for slot_kind: String in Monitor.SLOTS:
		var slot := _dock.get_node("CartridgeSlot_" + slot_kind) as Control
		var overlap := _visible_bounds(slot).intersection(art_bounds).get_area()
		if overlap > best_overlap:
			best_slot = slot_kind
			best_overlap = overlap
	return kind if best_slot == kind else ""


func _visible_bounds(target: Control) -> Rect2:
	return _to_local_rect(target.get_global_rect()).intersection(Rect2(Vector2.ZERO, VIEW_SIZE))


func _to_local_rect(bounds: Rect2) -> Rect2:
	return get_global_transform_with_canvas().affine_inverse() * bounds


func _finish_drag(receiver: String) -> void:
	if _drag.is_empty(): return
	var data := _drag
	var art := _carried_art
	_drag = {}
	_carried_art = null
	_restore_backdrop_updates()
	if art.get_parent() != self:
		art.reparent(self, false)
		art.scale = Vector2.ONE
	art.position = data.position
	if receiver.is_empty():
		_fly_cartridge(art, data.original, data.installed)
		return
	var kind: String = data.kind
	var id: String = data.id
	var inserting := receiver == kind
	var next := _installed.duplicate()
	next[kind] = id if inserting else ""
	if not save_loadout.call(next):
		_fly_cartridge(art, data.original, data.installed)
		return
	var outgoing: TextureRect
	var vacant_id: String = _installed[kind] if inserting else ""
	if not vacant_id.is_empty():
		var old_art := _cartridge_at(kind, vacant_id, true)
		if old_art != null:
			outgoing = _make_moving_art(kind, vacant_id, _to_local_rect(old_art.get_global_rect()).position)
	_installed = next
	_status.text = "%s暂未开放" % HERO_NAMES[id] if inserting and kind == "hero" and id != ProfileProgress.INITIAL_HERO else ""
	_redraw()
	_fly_cartridge(art, _cartridge_at(kind, id, inserting), inserting)
	if outgoing != null:
		_fly_cartridge(outgoing, _cartridge_at(kind, vacant_id, false))


func _cartridge_at(kind: String, id: String, inserted: bool) -> TextureRect:
	var holder: Control
	if inserted:
		holder = _dock.get_node_or_null("CartridgeSlot_" + kind)
	else:
		holder = _library.get_node_or_null(("Hero_" if kind == "hero" else "Owned_") + id)
	return holder.get_node_or_null("CartridgeArt") as TextureRect if holder != null else null


func _fly_cartridge(art: TextureRect, destination: TextureRect, insert: bool = false) -> void:
	if not is_instance_valid(destination):
		art.queue_free()
		return
	# 回到货架画布坐标后，飞行终点会随左右移动一起走。
	art.reparent(_rack, true)
	var at := _rack.get_global_transform_with_canvas().affine_inverse() * destination.get_global_rect().position
	destination.hide()
	_flights += 1
	var flight := art.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if insert:
		var above := at - Vector2(0, INSERT_LIFT)
		var lip := Control.new()
		lip.position = above
		lip.size = Vector2(art.size.x, INSERT_LIFT + minf(destination.size.y, destination.get_parent().size.y))
		lip.clip_contents = true
		lip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_rack.add_child(lip)
		flight.tween_property(art, "position", above, CARTRIDGE_FLIGHT_SECONDS)
		flight.tween_callback(art.reparent.bind(lip, true))
		flight.tween_property(art, "position:y", INSERT_LIFT, INSERT_SECONDS).set_ease(Tween.EASE_IN)
		flight.tween_callback(lip.queue_free)
	else:
		flight.tween_property(art, "position", at, CARTRIDGE_FLIGHT_SECONDS)
	flight.tween_callback(_finish_cartridge_flight.bind(art, destination))


func _finish_cartridge_flight(art: TextureRect, destination: TextureRect) -> void:
	if is_instance_valid(destination): destination.show()
	art.queue_free()
	_flights -= 1


func _inspect_task(event: InputEvent, id: String) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		task_requested.emit(id)
		get_viewport().set_input_as_handled()


func _change_page(step: int) -> void:
	if not _drag.is_empty() or _flights > 0: return
	_page += step
	_redraw.call_deferred()


func _play() -> void:
	if not _drag.is_empty() or _flights > 0: return
	if _installed.hero != ProfileProgress.INITIAL_HERO:
		_status.text = "请插入英雄卡带" if _installed.hero.is_empty() else "%s暂未开放，无法开始本局" % HERO_NAMES.get(_installed.hero, "当前英雄")
		return
	_status.text = ""
	play_requested.emit(_installed.main, _installed.side)
