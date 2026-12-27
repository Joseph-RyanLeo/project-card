extends Control

signal close_requested
signal saved

const Data = preload("res://scripts/data/event_decor.gd")
const Stage = preload("res://scripts/tools/event_decor_stage.gd")
const Style = preload("res://scripts/ui/menu_style.gd")
const GOLD := Color("f4cc89")
const LIGHT := Color("f3eadd")
const MUTED := Color("9cb2bf")
const GREEN := Color("7ae0be")
const HISTORY := 30 # 保留最近三十次布景修改
const CATEGORIES := {
	"":"全部", "woodland":"灵染之森", "twisted_vein":"扭曲矿脉",
	"bone_tribe":"嚼骨部落", "styx_tomb":"冥河墓穴", "plants":"通用植物", "market":"商店",
}
const FIELDS := ["水平 X", "纵向 Y", "高度", "旋转 °", "俯仰 °", "侧倾 °", "缩放 %"]
var save_path := Data.LOCAL
var start_key := ""
var groups := {}
var key := ""
var layout_id := -1
var stage: Stage
var _saved := {}
var _before := []
var _after := []
var _preview := false
var _page: OptionButton
var _scope: OptionButton
var _kind: OptionButton
var _region: OptionButton
var _day: OptionButton
var _io: OptionButton
var _list: VBoxContainer
var _scroll: ScrollContainer
var _title: LineEdit
var _total: Label
var _status: Label
var _breadcrumb: Label
var _save_button: Button
var _preview_button: Button
var _time_button: Button
var _weather: OptionButton
const PERIOD_NAMES := ["上午", "中午", "下午", "晚上"]
var _tools: Array[Button] = []
var _picker: OptionButton
var _fields := {}
var _actions: Array[Button] = []
var _library: HBoxContainer
var _search: LineEdit
var _category: OptionButton
var _atlas: SubViewport
var _ghost: TextureRect
var _drag_start: Vector2
var _syncing := false
var _undo_button: Button
var _redo_button: Button
var _preview_map: OptionButton
var _select_tool: Button
var _place_tool: Button
var _selection_label: Label
var _palette_asset := ""
var _clipboard: Array = []
var _world_popup: PopupPanel
var _world_image: TextureRect
var _world_caption: Label
var _world_map: OptionButton
var _world_weather: OptionButton
var _world_time: OptionButton


func _ready() -> void:
	if get_tree().current_scene == self:
		get_window().content_scale_size = Vector2i(1280,720)
		get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = Style.make_theme()
	theme.default_font_size = 15
	for state in ["normal", "hover", "focus", "pressed", "disabled"]:
		var box := Style.panel(Color("23313f") if state in ["normal","disabled"] else Color("39505a"), Color("465866") if state == "normal" else Color("293642") if state == "disabled" else GOLD)
		box.set_border_width_all(1)
		box.set_corner_radius_all(4)
		box.set_content_margin_all(3)
		theme.set_stylebox(state, "Button", box)
	theme.set_color("font_color", "Button", LIGHT)
	theme.set_color("font_disabled_color","Button",Color("62707c"))
	_panel(0,0,1280,720,"101923")
	_panel(0,0,1280,55,"1e2935")
	_panel(938,66,326,631,"192532")
	_panel(16,450,906,106,"192532")
	_panel(16,564,906,133,"192532")
	_build_header()
	stage = Stage.new()
	stage.position = Vector2(18,92)
	add_child(stage)
	stage.before_edit.connect(_remember)
	stage.changed.connect(_sync_item)
	stage.selected.connect(_stage_selected)
	stage.place_requested.connect(_place_brush)
	stage.brush_cancelled.connect(_selection_mode)
	_build_inspector()
	_build_library()
	_build_sidebar()
	groups = Data.active().duplicate(true)
	if groups.is_empty() and not FileAccess.file_exists(save_path):
		var base := Data.empty_group()
		base.layouts.append({"name":"月辉矿脉", "weight":100, "props":stage.view.mine_template()})
		groups["global"] = base
	_saved = groups.duplicate(true)
	_navigate(start_key if not start_key.is_empty() else "global")


func _panel(x: int, y: int, w: int, h: int, tint: String) -> void:
	var bg := ColorRect.new()
	bg.color = Color(tint)
	bg.mouse_filter = MOUSE_FILTER_IGNORE
	_put(bg, x,y,w,h)


func _put(node: Control, x: int, y: int, w: int, h := 32) -> void:
	node.position = Vector2(x,y)
	node.size = Vector2(w,h)
	add_child(node)


func _label(value: String, x: int, y: int, w: int, color := MUTED, pixels := 14) -> Label:
	var node := Label.new()
	node.text = value
	node.clip_text = true
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.add_theme_font_size_override("font_size",pixels)
	node.add_theme_color_override("font_color",color)
	_put(node,x,y,w,26)
	return node


func _button(value: String, x: int, y: int, w: int, action: Callable, accent := false) -> Button:
	var node := Button.new()
	node.text = value
	node.focus_mode = FOCUS_NONE
	if accent:
		var fill := Style.panel(Color("e9be79"),GOLD)
		fill.set_content_margin_all(2)
		fill.set_corner_radius_all(4)
		node.add_theme_stylebox_override("normal",fill)
		node.add_theme_color_override("font_color",Color("27211d"))
	node.pressed.connect(action)
	_put(node,x,y,w)
	return node


func _options(labels: Array, x: int, y: int, w: int, action: Callable) -> OptionButton:
	var node := OptionButton.new()
	node.fit_to_longest_item = false
	node.clip_text = true
	for text: String in labels: node.add_item(text)
	if action.is_valid(): node.item_selected.connect(action)
	_put(node,x,y,w)
	return node


func _build_header() -> void:
	_page = _options(["事件板布景","事件详情"],16,11,142,_switch)
	_page.name = "DecorPage"
	_page.add_theme_color_override("font_color",GOLD)
	_page.add_theme_font_size_override("font_size",18)
	_page.tooltip_text = "两页独立设置布景和概率。商店翻牌后直接进店，没有详情页。"
	_scope = _options(["关卡布景","地图通用池","全局通用池"],166,11,140,_switch)
	_kind = _options(Data.KINDS.values(),314,11,128,_switch)
	_region = _options(Data.MAPS.values(),450,11,142,_change_map)
	_day = _options([],600,11,86,_switch)
	_io = _options(["单个布景","当前组","全部配置"],746,11,130,Callable())
	_io.select(2)
	_io.tooltip_text = "当前组只含当前页所选组，全部配置包含事件板和事件详情两个页面"
	_button("导入",884,11,70,_file_dialog.bind(false)).name = "ImportDecor"
	_button("导出",961,11,70,_file_dialog.bind(true)).name = "ExportDecor"
	_save_button = _button("保存并应用",1043,11,120,_save,true)
	_save_button.name = "SaveDecor"
	_button("返回",1172,11,92,_close)
	_breadcrumb = _label("",20,62,270,LIGHT,16)
	_weather = _options([],296,58,114,_change_weather)
	_weather.name = "PreviewWeather"
	_weather.tooltip_text = "天气独立于地图布局和时段；仅作用于本编辑器，自动以外为固定预览"
	_undo_button = _button("撤销",416,58,60,_history.bind(false))
	_redo_button = _button("重做",482,58,60,_history.bind(true))
	var snap := _button("吸附",549,58,66,func(): stage.snap = not stage.snap)
	snap.toggle_mode = true
	var guides := _button("安全区",622,58,78,func():
		stage.guides = not stage.guides
		stage.layer.queue_redraw())
	guides.toggle_mode = true
	guides.button_pressed = true
	_time_button = _button("时间 · " + PERIOD_NAMES[0],708,58,104,_cycle_time)
	_time_button.name = "PreviewTime"
	_time_button.tooltip_text = "点击切换上午、中午、下午、晚上，仅影响当前预览"
	_time_button.add_theme_color_override("font_color", GOLD)
	_preview_button = _button("随机预览",820,58,98,_random_preview)
	_status = _label("",20,694,1240,GREEN,14)


func _cycle_time() -> void:
	stage.set_period((stage.period + 1) % PERIOD_NAMES.size())
	_time_button.text = "时间 · " + PERIOD_NAMES[stage.period]
	_update_world_caption()


func _build_sidebar() -> void:
	_label("布景与概率",952,78,156,GOLD,18)
	_total = _label("",1108,78,140,GREEN,16)
	_total.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_put(_scroll,952,117,298,225)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	_button("＋ 新建",952,353,94,_new_layout,true)
	_button("均分概率",1053,353,96,_balance)
	_button("重置本组",1156,353,94,_reset_group)
	_label("当前布景",952,402,245)
	_title = LineEdit.new()
	_title.max_length = 36
	_title.placeholder_text = "选择或新建一套布景"
	_title.text_changed.connect(_rename)
	_put(_title,952,434,298)
	_tools.append(_button("复制",952,476,84,_duplicate_layout))
	_tools.append(_button("复制到…",1043,476,116,_copy_dialog))
	_tools.append(_button("删除",1166,476,84,_delete_layout))
	var templates := {"月辉矿脉":_from_mine, "林间小径":_from_forest, "扭曲矿脉":_from_vein, "商店货摊":_from_market}
	var x := 952
	for title: String in templates:
		var button := _button(title,x,523,70,templates[title])
		button.add_theme_font_size_override("font_size",14)
		button.tooltip_text = "从%s模板新建布景" % title
		x += 76
	_preview_map = _options(Data.PREVIEW_MAPS.values(),952,570,200,_change_preview_map)
	_preview_map.name = "PreviewMap"
	_preview_map.tooltip_text = "实景预览地图，独立于正在编辑的关卡或地图池，不会切换或重抽布局"
	_button("全桌实景",1160,570,90,_show_world)
	_select_tool = _button("选择 V",952,611,72,_selection_mode)
	_select_tool.toggle_mode = true
	_select_tool.button_pressed = true
	_place_tool = _button("布置 B",1031,611,72,_placement_mode)
	_place_tool.toggle_mode = true
	_button("全选",1110,611,62,_select_all)
	_button("帮助 ?",1179,611,71,_help)
	_selection_label = _label("",952,650,298,GOLD)
	_selection_label.tooltip_text = "Shift 点选增减，空白拖框；Alt 点选可轮换重叠物件。锁定或隐藏物件从列表选取。"
	_label("空白拖框 · Shift 多选 · 方向键微移",952,674,300)


func _build_inspector() -> void:
	_label("物件",28,458,42,GOLD,16)
	_picker = _options([],72,455,202,_select_item)
	_actions.append(_button("复制物件",284,455,100,_duplicate_item))
	_actions.append(_button("锁定",392,455,80,_toggle_item.bind("locked")))
	_actions.append(_button("隐藏",480,455,80,_toggle_item.bind("hidden")))
	_actions.append(_button("删除物件",568,455,100,_delete_item))
	_label("多选时数值按差量调整",705,458,210)
	var i := 0
	for field: String in Data.LIMITS:
		var x := 28 + i * 127
		_label(FIELDS[i],x,489,118)
		var spin := SpinBox.new()
		spin.min_value = Data.LIMITS[field][0]
		spin.max_value = Data.LIMITS[field][1]
		spin.step = 0.1 if field in ["x","y","height"] else 1.0
		spin.value_changed.connect(_adjust.bind(field))
		_put(spin,x,515,118)
		_fields[field] = spin
		i += 1


func _build_library() -> void:
	_label("素材库",28,575,120,GOLD,17)
	_category = _options(CATEGORIES.values(),26,605,122,func(_id): _filter())
	_search = LineEdit.new()
	_search.placeholder_text = "名称 / ID"
	_search.text_changed.connect(func(_s): _filter())
	_put(_search,26,645,122)
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_put(scroll,160,573,752,118)
	_library = HBoxContainer.new()
	scroll.add_child(_library)
	_atlas = stage.thumbnails()
	var i := 0
	for asset: String in Data.ASSETS:
		var icon := AtlasTexture.new()
		icon.atlas = _atlas.get_texture()
		icon.region = Stage.thumbnail_region(i)
		var button := Button.new()
		button.name = asset
		button.custom_minimum_size = Vector2(102,98)
		button.text = Data.ASSETS[asset]
		button.add_theme_font_size_override("font_size",14)
		button.icon = icon
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		button.expand_icon = true
		button.focus_mode = FOCUS_NONE
		button.tooltip_text = "点击选择后可连续布置；也可拖入桌面一次放置 · " + button.text
		button.pressed.connect(_choose_asset.bind(asset))
		button.gui_input.connect(_drag_asset.bind(button))
		_library.add_child(button)
		i += 1


# 用按钮捕获的逻辑坐标跨过嵌套视口，避免用窗口坐标定位落点。
func _drag_asset(event: InputEvent, button: Button) -> void:
	if not event is InputEventMouse or _preview: return
	var point: Vector2 = button.get_global_transform() * event.position
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_drag_start = point
		elif is_instance_valid(_ghost):
			button.set_pressed_no_signal(false)
			_ghost.queue_free()
			_ghost = null
			var pos := stage.get_global_transform().affine_inverse() * point
			if Rect2(Vector2.ZERO,stage.size).has_point(pos):
				_add_prop(button.name,stage.placement(pos - Stage.View.INNER.position))
				_selection_mode()
			button.accept_event()
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		if not is_instance_valid(_ghost):
			if point.distance_to(_drag_start) < 6: return
			_ghost = TextureRect.new()
			_ghost.texture = button.icon
			_ghost.mouse_filter = MOUSE_FILTER_IGNORE
			_ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_ghost.size = Vector2(78,78)
			add_child(_ghost)
		_ghost.global_position = point - _ghost.size / 2


func _filter() -> void:
	var query := _search.text.strip_edges()
	var category: String = CATEGORIES.keys()[_category.selected]
	for node: Button in _library.get_children():
		node.visible = (category.is_empty() or category == Data.asset_folder(node.name)) and (query.is_empty() or node.text.containsn(query) or String(node.name).containsn(query))
	(_library.get_parent() as ScrollContainer).scroll_horizontal = 0


func _fill_days() -> void:
	var previous := maxi(_day.selected,0)
	_day.clear()
	var region: String = _region.get_selected_metadata()
	for day: int in Data.days(region):
		_day.add_item("%d-%d" % [2 if day > ShortMazeRunState.DAYS else 1, (day-1)%ShortMazeRunState.DAYS+1], day)
	_day.select(mini(previous,_day.item_count-1))


func _change_map(_index: int) -> void:
	_fill_days()
	_switch(0)


func _switch(_index: int) -> void:
	var region: String = _region.get_selected_metadata()
	if _page.selected == 1 and Data.KINDS.keys()[_kind.selected] == "shop": _kind.select(0)
	if _scope.selected == 0 and not Data.MAPS.has(region):
		region = Data.MAPS.keys()[0]
	var next := Data.level(Data.KINDS.keys()[_kind.selected], region, maxi(1,_day.get_selected_id()))
	if _scope.selected == 1: next = "map/" + region
	if _scope.selected == 2: next = "global"
	_navigate(Data.on_page(next,_page.selected == 1))


func _navigate(next: String, layout := 0, item := -1) -> void:
	_selection_mode()
	key = next
	var scope := key.trim_prefix(Data.DETAIL)
	var detail := key.begins_with(Data.DETAIL)
	_page.select(int(detail))
	_kind.set_item_disabled(Data.KINDS.keys().find("shop"),detail)
	stage.set_page(key)
	var level := Data.is_level(key)
	_scope.select(0 if level else 2 if scope == "global" else 1)
	_kind.disabled = not level
	_day.disabled = not level
	_region.disabled = scope == "global"
	var chosen_map: String = scope.get_slice("/",1) if scope != "global" else stage.preview_map
	_region.clear()
	var regions := Data.MAPS.duplicate()
	if not level: regions.merge(Data.PREVIEW_MAPS)
	for region: String in regions:
		_region.add_item(regions[region])
		_region.set_item_metadata(_region.item_count-1,region)
		if region == chosen_map: _region.select(_region.item_count-1)
	_fill_days()
	_sync_preview_map()
	if level:
		_kind.select(Data.KINDS.keys().find(scope.get_slice("/",0)))
		_day.select(_day.get_item_index(int(scope.get_slice("/",2))))
	_scroll.scroll_vertical = 0
	_show(layout,item)


func _group() -> Dictionary:
	return groups.get(key,Data.empty_group())


func _layout() -> Dictionary:
	return _group().layouts[layout_id] if layout_id >= 0 else {}


func _message(message: String, error := false) -> void:
	_status.text = message
	_status.tooltip_text = message
	_status.add_theme_color_override("font_color",Color("ff987e") if error else GREEN)


func _show(layout: int, item := -1) -> void:
	_preview = false
	_preview_button.text = "随机预览"
	var group := _group()
	layout_id = mini(layout,group.layouts.size()-1)
	var editing := layout_id >= 0
	_breadcrumb.text = Data.title(key)
	_title.editable = editing
	_title.text = _layout().get("name","")
	for tool in _tools: tool.disabled = not editing
	var choice := Data.pick(groups,key,"default")
	_display_layout(_layout() if editing else choice.get("layout",{}), editing, key if editing else choice.get("scope",""))
	_relist(item)
	_selection_mode()
	_rebuild_rows()
	_totals()
	if editing: _message("详情页以示例牌面和选项预览，实际内容随事件变化。摆件可盖住 UI，不拦截点击。" if _page.selected == 1 else "点击素材后在画布连续布置；空白拖框，Shift 多选。保存后在游戏中生效。")
	else:
		var source := Data.title(choice.scope) if not choice.is_empty() else ("空白详情页" if _page.selected == 1 else "原矿脉")
		_message("当前预览来自%s。新建布景后可编辑，或直接设置通用池概率。" % source if Data.is_level(key) else "通用池为空，新建布景或从模板开始。")


func _display_layout(layout: Dictionary, editing: bool, scope: String) -> void:
	stage.show_layout(layout, editing, scope)
	_refresh_weather()


func _rebuild_rows() -> void:
	for node in _list.get_children():
		_list.remove_child(node)
		node.queue_free()
	var group := _group()
	if Data.is_level(key):
		for pool: String in ["map","global"]:
			var dest := Data.map_key(key) if pool == "map" else Data.global_key(key)
			var count: int = groups.get(dest,Data.empty_group()).layouts.size()
			_row(("地图池" if pool == "map" else "全局池") + " · %d 套  ›" % count,group[pool],_navigate.bind(dest),pool,count==0)
	for i in group.layouts.size():
		var entry: Dictionary = group.layouts[i]
		_row(entry.name,entry.weight,_show.bind(i),i,false)
	if _list.get_child_count() == 0:
		var hint := Label.new()
		hint.text = "这个池还没有布景\n从空白或下方模板开始"
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.custom_minimum_size.y = 166
		hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_list.add_child(hint)


func _row(label: String, weight: int, action: Callable, field: Variant, empty: bool) -> void:
	var row := HBoxContainer.new()
	_list.add_child(row)
	var button := Button.new()
	button.text = label
	button.tooltip_text = label if field is int else "进入通用池编辑，关卡按池内概率再次抽取"
	button.clip_text = true
	button.custom_minimum_size.y = 38
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.pressed.connect(action)
	if field is int and layout_id == field:
		button.add_theme_color_override("font_color",GREEN)
		var selected_style := Style.panel(Color("20423f"),Color("5caf9a"))
		selected_style.set_content_margin_all(2)
		button.add_theme_stylebox_override("normal",selected_style)
	row.add_child(button)
	var spin := SpinBox.new()
	spin.suffix = "%"
	spin.max_value = 100
	spin.value = weight
	spin.custom_minimum_size.x = 99
	spin.editable = not empty or weight > 0
	spin.value_changed.connect(_weight.bind(field))
	row.add_child(spin)


func _weight(value: float, field: Variant) -> void:
	_remember()
	if not groups.has(key): groups[key] = Data.empty_group()
	var group := _group()
	if field is int: group.layouts[field].weight = int(value)
	else: group[field] = int(value)
	if group.layouts.is_empty():
		if Data.total(group) == 0: groups.erase(key)
		if not _preview:
			var choice := Data.pick(groups,key,"default")
			_display_layout(choice.get("layout",{}),false,choice.get("scope",""))
	_totals()


func _totals() -> void:
	var sum := Data.total(_group())
	_total.text = "合计 %d%%" % sum if groups.has(key) else "未设置"
	_total.add_theme_color_override("font_color",GREEN if sum == 100 or not groups.has(key) else Color("ff9278"))
	_save_button.text = "保存并应用" + (" *" if groups != _saved else "")
	_undo_button.disabled = _before.is_empty()
	_redo_button.disabled = _after.is_empty()


func _balance() -> void:
	var group := _group()
	var choices: Array = group.layouts.duplicate()
	if Data.is_level(key):
		if groups.has(Data.map_key(key)): choices.append("map")
		if groups.has(Data.global_key(key)): choices.append("global")
	if choices.is_empty(): return
	_remember()
	groups[key] = group
	for i in choices.size():
		var pct := floori(100.0/choices.size()) + int(i < 100%choices.size())
		if choices[i] is String: group[choices[i]] = pct
		else: choices[i].weight = pct
	_show(layout_id)


func _rename(value: String) -> void:
	if layout_id < 0: return
	_remember()
	_layout().name = value
	var row := _list.get_child(layout_id + (2 if Data.is_level(key) else 0))
	var button := row.get_child(0) as Button
	button.text = value
	button.tooltip_text = value
	_totals()


func _add_layout(title: String, items: Array, dest: String) -> void:
	var group: Dictionary = groups.get(dest,Data.empty_group())
	if group.layouts.size() >= Data.MAX_LAYOUTS:
		_message("本组布景已满",true)
		return
	_remember()
	var label := title.left(32)
	var n := 2
	while group.layouts.any(func(entry): return entry.name == label):
		label = title.left(32) + " " + str(n)
		n += 1
	group.layouts.append({"name":label, "weight":100 if Data.total(group) == 0 else 0, "props":items.duplicate(true)})
	groups[dest] = group
	_navigate(dest, group.layouts.size()-1)
	_scroll.set_deferred("scroll_vertical",99999)
	if _layout().weight == 0: _message("新布景的初始概率为 0%，请分配概率或点击均分。")


func _new_layout() -> void:
	_add_layout("新布景",[],key)


func _from_mine() -> void:
	if _page.selected == 0:
		_add_layout("月辉矿脉",stage.view.mine_template(),key)
	else:
		_add_layout("月辉矿脉",_props_from([
			["mine_moonstone_vein",28,59,55], ["mine_oak_barrel",36,161,68],
			["mine_shipping_crate",48,225,65], ["mine_firefly_lamp",115,238,72],
			["mine_scattered_crowns",201,234,75], ["mine_fly_agaric",268,210,65],
		]),key)


func _props_from(specs: Array) -> Array:
	var props := []
	for spec: Array in specs:
		props.append(Data.prop(spec[0],Vector2(spec[1],spec[2]),spec[3]))
	return props


func _from_vein() -> void:
	var props := _props_from([
		["vein_adit",41,52,19], ["vein_stems",26,140,26], ["vein_crate",45,208,31],
		["vein_cart",124,238,31], ["vein_aurum",190,231,31], ["vein_post",272,225,29],
		["vein_trio",243,239,22],
	] if _page.selected == 1 else [
		["vein_adit",99,110,32], ["vein_stems",53,210,36], ["vein_crate",140,204,40],
		["vein_cart",223,151,42], ["vein_track",251,62,42], ["vein_buffer",268,218,27],
		["vein_arch",708,92,41], ["vein_reef",758,191,36], ["vein_aurum",555,70,41],
		["vein_spill",619,169,37], ["vein_trio",688,219,37], ["vein_post",535,204,35],
	])
	props[0].pitch = -16 # 让洞内晶簇在俯视镜头下可见
	_add_layout("扭曲矿脉",props,key)


func _from_market() -> void:
	var props := _props_from([
		["market_stock",40,60,32], ["market_sacks",30,137,28], ["market_hook",52,221,35],
		["market_tome",105,232,27], ["market_seal",165,229,24], ["market_ruby",219,242,32],
		["market_lime",257,238,33],
	] if _page.selected == 1 else [
		["market_counter",99,105,46], ["market_barrels",238,65,42], ["market_sacks",265,127,36],
		["market_stool",64,182,46], ["market_tome",147,194,41], ["market_ruby",205,218,48],
		["market_amethyst",241,200,49], ["market_lime",272,224,48],
		["market_carpet",661,139,65], ["market_banner",771,90,43], ["market_treasury",640,105,52],
		["market_hook",548,87,46], ["market_coins",593,171,44], ["market_bullion",685,183,42],
		["market_helm",750,188,48], ["market_signet",632,211,35],
	])
	for item: Dictionary in props:
		if item.asset in ["market_ruby","market_lime","market_amethyst"]:
			item.pitch = -32 # 露出药瓶侧面，避免瓶塞遮住液面
		elif item.asset in ["market_counter","market_stock","market_banner","market_hook","market_treasury","market_helm","market_signet"]:
			item.pitch = -22 # 俯视角下露出招牌和箱扣
	_add_layout("商店货摊",props,key)


func _from_forest() -> void:
	var props := _props_from([
		["03_elder",31,65,31], ["02_fir_young",92,40,26], ["20_shrub",30,128,43],
		["07_bluff",35,211,37], ["22_toadstools",91,236,40], ["11_log",179,236,42],
		["18_lantern",272,211,36], ["24_daisies",247,235,44], ["21_holly",823,251,30],
	] if _page.selected == 1 else [
		["03_elder",104,138,52], ["02_fir_young",234,88,43], ["07_bluff",224,178,55],
		["22_toadstools",123,210,50], ["20_shrub",42,194,43], ["24_daisies",269,136,42],
		["06_gateway",669,110,54], ["01_fir",761,136,49], ["11_log",652,190,53],
		["21_holly",758,209,42], ["23_glowcaps",548,174,64], ["18_lantern",548,88,46],
	])
	_add_layout("林间小径",props,key)


func _duplicate_layout() -> void:
	_add_layout(_layout().name,_layout().props,key)


func _delete_layout() -> void:
	_remember()
	var group := _group()
	group.layouts.remove_at(layout_id)
	if group.layouts.is_empty() and Data.total(group) == 0: groups.erase(key)
	_show(layout_id)


func _reset_group() -> void:
	if not groups.has(key): return
	_confirm("清空 %s 的布景及概率？可撤销。" % Data.title(key),func():
		_remember()
		groups.erase(key)
		_show(0))


func _random_preview() -> void:
	_selection_mode()
	if _preview:
		_show(layout_id)
		return
	var problem := Data.validate(groups)
	if problem:
		_message(problem,true)
		return
	var choice := Data.pick(groups,key,str(Time.get_ticks_usec()))
	_preview = true
	_preview_button.text = "返回编辑"
	_display_layout(choice.get("layout",{}),false,choice.get("scope",""))
	_relist(-1)
	_title.editable = false
	for tool in _tools: tool.disabled = true
	_message("抽中  %s  /  %s" % [Data.title(choice.scope),choice.layout.name] if choice else ("空白详情页" if _page.selected == 1 else "原矿脉布景"))


func _relist(item: int) -> void:
	_picker.clear()
	if stage.editing:
		for i in stage.props.size():
			_picker.add_item("%02d  %s%s%s" % [i+1,Data.ASSETS[stage.props[i].asset]," [锁]" if stage.props[i].locked else ""," [隐]" if stage.props[i].hidden else ""])
	_select_item(item)


func _select_item(item: int) -> void:
	stage.select(item)
	_picker.select(item)
	_sync_item()


func _stage_selected(item: int) -> void:
	_picker.select(item)
	_sync_item()


func _sync_item() -> void:
	var active := stage.editing and stage.index >= 0
	var editable := not stage.editable_selection().is_empty()
	var prop: Dictionary = stage.props[stage.index] if active else {}
	for i in _picker.item_count:
		var item: Dictionary = stage.props[i]
		_picker.set_item_text(i,"%02d  %s%s%s" % [i+1,Data.ASSETS[item.asset]," [锁]" if item.locked else ""," [隐]" if item.hidden else ""])
	_syncing = true
	for field: String in _fields:
		var spin: SpinBox = _fields[field]
		spin.editable = active and editable and not prop.locked
		spin.set_value_no_signal(prop.get(field,100 if field=="scale" else 0))
	_syncing = false
	for button in _actions: button.disabled = not active
	_actions[1].text = "解锁" if active and stage.selection.all(func(i): return stage.props[i].locked) else "锁定"
	_actions[2].text = "显示" if active and stage.selection.all(func(i): return stage.props[i].hidden) else "隐藏"
	_actions[3].disabled = not active or not editable
	if is_instance_valid(_selection_label):
		_selection_label.text = ("布置 · " + Data.ASSETS.get(_palette_asset,"请选择素材")) if not stage.brush.is_empty() else "已选 %d / %d 件 · 可编辑 %d" % [stage.selection.size(),stage.props.size(),stage.editable_selection().size()]
	_totals()


func _adjust(value: float, field: String) -> void:
	if _syncing or stage.index < 0 or stage.props[stage.index].locked: return
	if is_equal_approx(value,float(stage.props[stage.index][field])): return
	_remember()
	stage.adjust_selection(field,value)


func _toggle_item(field: String) -> void:
	if stage.index < 0: return
	_remember()
	var value := not stage.selection.all(func(i): return stage.props[i][field])
	for i in stage.selection: stage.props[i][field] = value
	stage.update_item()


func _delete_item() -> void:
	var items := stage.editable_selection()
	if items.is_empty() or not stage.editing: return
	_remember()
	items.sort()
	items.reverse()
	for i in items: stage.props.remove_at(i)
	_show(layout_id)


func _duplicate_item() -> void:
	if stage.selection.is_empty() or not stage.editing: return
	var copies: Array = []
	for i in stage.selection:
		var prop: Dictionary = stage.props[i].duplicate(true)
		prop.locked = false
		copies.append(prop)
	_insert_many(copies,Vector2(20,0))


func _insert_many(items: Array, offset := Vector2.ZERO) -> void:
	if stage.props.size() + items.size() > Data.MAX_PROPS:
		_message("整批未放置：本布景最多容纳 %d 个物件" % Data.MAX_PROPS,true)
		return
	if items.is_empty(): return
	var was_empty: bool = stage.props.is_empty()
	_remember()
	var selected_items: Array = []
	var low := Vector2(-INF,-INF)
	var high := Vector2(INF,INF)
	for prop: Dictionary in items:
		low = low.max(Vector2(Data.LIMITS.x[0]-prop.x,Data.LIMITS.y[0]-prop.y))
		high = high.min(Vector2(Data.LIMITS.x[1]-prop.x,Data.LIMITS.y[1]-prop.y))
	offset = offset.clamp(low,high)
	for source: Dictionary in items:
		var prop := source.duplicate(true)
		prop.x += offset.x
		prop.y += offset.y
		prop.locked = false
		selected_items.append(stage.props.size())
		stage.props.append(prop)
		if not was_empty:
			var node := stage.view.make_instance(prop.asset)
			stage.view.get_node("TableView/Mine").add_child(node)
			stage.view.instances.append(node)
	if was_empty:
		# 首件需要建立该布局的地表与风动材质；后续摆放只追加实例。
		stage.show_layout(_layout(),true,key)
	else:
		stage.view.original.hide()
		stage.update_item()
	_relist(-1)
	stage.set_selection(selected_items)
	_stage_selected(stage.index)


func _add_prop(asset: String, point: Vector2) -> void:
	if _preview:
		_message("请先返回编辑，再放置摆件。",true)
		return
	if layout_id < 0: _new_layout()
	_insert(_asset_prop(asset,point))


func _asset_prop(asset: String, point: Vector2) -> Dictionary:
	var span := stage.view.asset_mesh(asset).get_aabb().get_longest_axis_size()
	var scale_pct := 100 if asset.begins_with("mine_") else mini(100,roundi(96.0/span))
	return Data.prop(asset,point,scale_pct)


func _insert(prop: Dictionary) -> void:
	_insert_many([prop])


func _snapshot() -> Dictionary:
	return {"groups":groups.duplicate(true),"key":key,"layout":layout_id,"item":stage.index,"selection":stage.selection.duplicate()}


func _remember() -> void:
	_after.clear()
	_before.append(_snapshot())
	if _before.size() > HISTORY: _before.pop_front()


func _history(forward: bool) -> void:
	var source := _after if forward else _before
	if source.is_empty(): return
	var target := _before if forward else _after
	target.append(_snapshot())
	var state: Dictionary = source.pop_back()
	var preview_map: String = stage.preview_map
	var preview_weather: int = stage.weather_preview
	groups = state.groups
	_navigate(state.key,state.layout,state.item)
	stage.set_preview_map(preview_map)
	stage.set_weather_preview(preview_weather)
	_sync_preview_map()
	stage.set_selection(state.get("selection",[state.item] if state.item >= 0 else []))
	_stage_selected(stage.index)

func _copy_dialog() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "复制到其他关卡或通用池"
	var dest := OptionButton.new()
	for detail: bool in [_page.selected == 1,_page.selected != 1]:
		var targets := ["global"]
		var regions := Data.MAPS.duplicate()
		regions.merge(Data.PREVIEW_MAPS)
		for region: String in regions:
			targets.append("map/" + region)
			if not Data.MAPS.has(region): continue
			for kind: String in Data.KINDS:
				if detail and kind == "shop": continue
				for day: int in Data.days(region):
					targets.append(Data.level(kind,region,day))
		for target: String in targets:
			var scope := Data.on_page(target,detail)
			dest.add_item(("" if detail else "事件板 · ") + Data.title(scope))
			dest.set_item_metadata(dest.item_count-1,scope)
	dest.get_popup().max_size.y = 410
	dialog.add_child(dest)
	dialog.confirmed.connect(func(): _add_layout(_layout().name,_layout().props,dest.get_selected_metadata()))
	_popup(dialog)


func _popup(dialog: ConfirmationDialog) -> void:
	dialog.ok_button_text = "确认"
	dialog.cancel_button_text = "取消"
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	Style.popup_for_display(dialog,Vector2i(510,164))


func _confirm(message: String, action: Callable) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.dialog_text = message
	dialog.confirmed.connect(action)
	_popup(dialog)


func _save() -> void:
	var focus := get_viewport().gui_get_focus_owner()
	if is_instance_valid(focus): focus.release_focus()
	var problem := Data.save(groups,save_path)
	if problem:
		_message(problem,true)
		return
	_saved = groups.duplicate(true)
	_totals()
	_message("配置已保存，返回游戏即可查看 · " + ProjectSettings.globalize_path(save_path))
	saved.emit()


func _file_dialog(exporting: bool) -> void:
	if exporting and _io.selected == 0 and layout_id < 0:
		_message("请先选择需要导出的布景",true)
		return
	if exporting and _io.selected == 1 and not groups.has(key):
		_message("当前组还没有配置",true)
		return
	var picker := FileDialog.new()
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.file_mode = FileDialog.FILE_MODE_SAVE_FILE if exporting else FileDialog.FILE_MODE_OPEN_FILE
	picker.filters = PackedStringArray(["*.json ; 事件板布景"])
	picker.title = ("导出" if exporting else "导入") + _io.get_item_text(_io.selected)
	picker.file_selected.connect(_transfer.bind(exporting,_io.selected),CONNECT_DEFERRED)
	picker.visibility_changed.connect(func():
		if not picker.visible: picker.queue_free())
	add_child(picker)
	var dir := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	if DirAccess.dir_exists_absolute(dir): picker.current_dir = dir
	if exporting: picker.current_file = ["layout","group","board_decor"][_io.selected] + ".json"
	picker.popup_centered_clamped(Vector2i(850,550))


func _transfer(path: String, exporting: bool, mode: int) -> void:
	if exporting:
		if path.get_extension().is_empty(): path += ".json"
		if path.get_extension().to_lower() != "json":
			_message("仅支持 JSON 文件",true)
			return
		var doc := {"version":1}
		var problem := ""
		match mode:
			0:
				doc.layout = _layout()
				if not Data.valid_layout(doc.layout): problem = "请检查布景名称和摆件参数"
			1:
				doc.group = _group()
				doc.level = Data.is_level(key)
				problem = Data.validate(groups)
			2:
				doc.groups = groups
				problem = Data.validate(groups)
		if problem:
			_message(problem,true)
			return
		var err := Data.write(path,doc)
		_message("已导出 · " + path if err == OK else "导出失败 · " + error_string(err),err != OK)
		return
	var incoming := Data.read(path)
	var next := groups.duplicate(true)
	if mode == 0 and Data.valid_layout(incoming.get("layout")):
		_add_layout(incoming.layout.name,incoming.layout.props,key)
		return
	elif mode == 1 and incoming.get("group") is Dictionary and incoming.get("level") == Data.is_level(key):
		next[key] = incoming.group
	elif mode == 2 and incoming.get("groups") is Dictionary:
		next = incoming.groups
	else:
		_message("文件无效或导入范围不一致，请检查选择的单个布景、当前组或全部配置。",true)
		return
	var issue := Data.validate(next)
	if issue:
		_message("导入失败 · " + issue,true)
		return
	_confirm("即将替换%s。确认后可以撤销，保存才会生效。" % (Data.title(key) if mode==1 else "全部布景配置"),func():
		_remember()
		groups = next
		_show(0)
		_message("已导入，请检查后保存并应用。"))


func _close() -> void:
	if _preview:
		_show(layout_id)
	elif groups != _saved:
		_confirm("放弃未保存的布景修改并返回？",_leave)
	else: _leave()


func _leave() -> void:
	if get_tree().current_scene == self: get_tree().quit()
	else: close_requested.emit()


# 文本和数值输入拥有键盘时，编辑快捷键不抢走光标、选择或删除操作。
func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed: return
	var focus := get_viewport().gui_get_focus_owner()
	if (focus is LineEdit or focus is TextEdit) and not ((event.ctrl_pressed or event.meta_pressed) and event.keycode == KEY_S): return
	if event.is_action("ui_cancel"):
		if not stage.brush.is_empty() or not stage.selection.is_empty():
			_selection_mode()
			stage.select(-1)
			_stage_selected(-1)
		else: _close()
	elif event.ctrl_pressed or event.meta_pressed:
		if event.echo: return
		match event.keycode:
			KEY_S: _save()
			KEY_Z: _history(event.shift_pressed)
			KEY_Y: _history(true)
			KEY_D: _duplicate_item()
			KEY_A: _select_all()
			KEY_C: _copy_items()
			KEY_V: _paste_items()
			_: return
	elif event.keycode in [KEY_DELETE,KEY_BACKSPACE]: _delete_item()
	elif event.keycode in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
		if stage.editable_selection().is_empty() or not stage.editing: return
		_remember()
		var delta := Vector2(-1,0) if event.keycode == KEY_LEFT else Vector2(1,0) if event.keycode == KEY_RIGHT else Vector2(0,-1) if event.keycode == KEY_UP else Vector2(0,1)
		stage.translate_selection(delta * (8 if event.shift_pressed or stage.snap else 1))
	elif not event.echo:
		match event.keycode:
			KEY_V: _selection_mode()
			KEY_B: _placement_mode()
			KEY_ESCAPE: _selection_mode()
			KEY_F1, KEY_QUESTION: _help()
			_: return
	else: return
	get_viewport().set_input_as_handled()


func _choose_asset(asset: String) -> void:
	var focus := get_viewport().gui_get_focus_owner()
	if is_instance_valid(focus): focus.release_focus()
	_palette_asset = asset
	_placement_mode()


func _placement_mode() -> void:
	if _preview:
		_message("请先返回编辑，再放置摆件。",true)
		return
	if _palette_asset.is_empty():
		_message("先点击素材库里的摆件，再到画布连续点击布置。")
		return
	if layout_id < 0: _new_layout()
	stage.set_brush(_asset_prop(_palette_asset,Vector2.ZERO))
	_select_tool.button_pressed = false
	_place_tool.button_pressed = true
	for node: Button in _library.get_children():
		node.modulate = Color.WHITE if node.name == _palette_asset else Color("b7c5d0")
	_sync_item()
	_message("布置 %s：画布连续点击放置，滚轮旋转，Ctrl / ⌘ 滚轮缩放，右键或 Esc 返回选择。" % Data.ASSETS[_palette_asset])


func _selection_mode() -> void:
	if not is_instance_valid(stage): return
	stage.set_brush({})
	stage.dragging = 0
	if is_instance_valid(_select_tool):
		_select_tool.button_pressed = true
		_place_tool.button_pressed = false
	if is_instance_valid(_library):
		for node: Button in _library.get_children(): node.modulate = Color.WHITE
	if is_instance_valid(_selection_label): _sync_item()


func _place_brush(point: Vector2) -> void:
	if stage.brush.is_empty() or _preview: return
	var brush := stage.brush.duplicate(true)
	brush.x = point.x
	brush.y = point.y
	_insert(brush)
	stage.set_brush(brush)
	_select_tool.button_pressed = false
	_place_tool.button_pressed = true
	_sync_item()


func _select_all() -> void:
	if not stage.editing: return
	_selection_mode()
	var values: Array = []
	for i in stage.props.size():
		if not stage.props[i].hidden and not stage.props[i].locked: values.append(i)
	stage.set_selection(values)
	_stage_selected(stage.index)


func _copy_items() -> void:
	_clipboard.clear()
	for i in stage.selection: _clipboard.append(stage.props[i].duplicate(true))
	if not _clipboard.is_empty(): _message("已复制 %d 件，可在其他布景使用 Ctrl / ⌘ + V 粘贴。" % _clipboard.size())


func _paste_items() -> void:
	if _clipboard.is_empty() or _preview: return
	if layout_id < 0: _new_layout()
	_insert_many(_clipboard,Vector2(20,0))


func _change_preview_map(value: int) -> void:
	var available := stage.set_preview_map(Data.PREVIEW_MAPS.keys()[value])
	_refresh_weather()
	_update_world_caption()
	if not available: _message("该地图的全桌光照接口尚未接入；摆件可编辑，暂用矿脉光照。",true)


func _sync_preview_map() -> void:
	_preview_map.select(Data.PREVIEW_MAPS.keys().find(stage.preview_map))
	_refresh_weather()
	_update_world_caption()


func _refresh_weather() -> void:
	_weather.clear()
	for value: String in Data.PREVIEW_WEATHER[stage.preview_map]: _weather.add_item("天气 · " + value)
	_weather.select(stage.weather_preview)
	_weather.disabled = false


func _change_weather(value: int) -> void:
	stage.set_weather_preview(value)
	_update_world_caption()


func _show_world() -> void:
	if not is_instance_valid(_world_popup):
		_world_popup = PopupPanel.new()
		_world_popup.name = "FullTablePreview"
		var panel := Style.panel(Color("192532"),GOLD)
		panel.set_content_margin_all(8)
		panel.set_border_width_all(1)
		_world_popup.add_theme_stylebox_override("panel",panel)
		add_child(_world_popup)
		var column := VBoxContainer.new()
		_world_popup.add_child(column)
		_world_caption = Label.new()
		column.add_child(_world_caption)
		var controls := HBoxContainer.new()
		column.add_child(controls)
		_world_map = OptionButton.new()
		for label: String in Data.PREVIEW_MAPS.values(): _world_map.add_item(label)
		_world_map.item_selected.connect(func(value: int):
			_preview_map.select(value)
			_change_preview_map(value))
		controls.add_child(_world_map)
		_world_weather = OptionButton.new()
		_world_weather.item_selected.connect(func(value: int):
			_weather.select(value)
			_change_weather(value))
		controls.add_child(_world_weather)
		_world_time = OptionButton.new()
		for label: String in PERIOD_NAMES: _world_time.add_item(label)
		_world_time.item_selected.connect(func(value: int):
			stage.set_period(value)
			_time_button.text = "时间 · " + PERIOD_NAMES[value]
			_update_world_caption())
		controls.add_child(_world_time)
		_world_image = TextureRect.new()
		_world_image.texture = stage.lighting.texture
		_world_image.material = stage.lighting.material
		_world_image.texture_filter = TEXTURE_FILTER_NEAREST
		_world_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_world_image.custom_minimum_size = Vector2(560,543)
		column.add_child(_world_image)
		var close := Button.new()
		close.text = "返回布景编辑 · Esc"
		close.pressed.connect(_world_popup.hide)
		column.add_child(close)
	_update_world_caption()
	stage.lighting.table.size = Vector2i(1280,1240) # 全桌窗口使用正式桌面完整采样和相机
	stage.lighting.table.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_world_popup.popup_hide.connect(func():
		stage.lighting.table.size = Vector2i(128,124)
		stage.lighting.table.render_target_update_mode = SubViewport.UPDATE_ONCE,CONNECT_ONE_SHOT)
	_world_popup.popup_centered(Vector2i(580,675))


func _update_world_caption() -> void:
	if is_instance_valid(_world_caption):
		_world_map.select(Data.PREVIEW_MAPS.keys().find(stage.preview_map))
		_world_weather.clear()
		for label: String in Data.PREVIEW_WEATHER[stage.preview_map]: _world_weather.add_item("天气 · " + label)
		_world_weather.select(stage.weather_preview)
		_world_time.select(stage.period)
		_world_caption.text = "%s · %s · %s（正式相机）" % [Data.PREVIEW_MAPS[stage.preview_map],PERIOD_NAMES[stage.period],Data.PREVIEW_WEATHER[stage.preview_map][stage.weather_preview]]


func _help() -> void:
	var dialog := AcceptDialog.new()
	dialog.title = "布景编辑操作"
	dialog.dialog_text = "1. 点击素材 → 到画布连续点击布置；也可直接拖入一次放置。\n2. V 选择 / B 布置；右键或 Esc 结束布置。\n3. 空白拖框；Shift 点选增减；Alt 点选轮换重叠物件。\n4. 拖动整组选中物件；方向键移动 1 像素，Shift 移动 8 像素。\n5. 滚轮旋转；Shift 滚轮微调；Ctrl / ⌘ 滚轮缩放；右拖倾斜。\n6. 多选数值按主选物件的差量同步调整，角度和缩放逐件生效。\n7. Ctrl / ⌘ + A 全选，C / V 复制粘贴，D 复制，Z 撤销，Shift Z 重做，S 保存。\n8. 地图、时段和天气为独立预览；全桌实景使用正式镜头。\n锁定和隐藏物件可从物件列表选取；锁定物件不参与变换和删除。"
	dialog.confirmed.connect(dialog.queue_free)
	add_child(dialog)
	Style.popup_for_display(dialog,Vector2i(770,370))
