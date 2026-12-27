extends Control

## 可直接运行或挂在 DesignCanvas 下。挂入时由宿主处理 close_requested。
## 左右方向键跨分类浏览，游戏尺寸还原桌面投影，资源变体只在本次展厅会话中保留。
signal close_requested

const Style = preload("res://scripts/ui/menu_style.gd")
const TableLayer = preload("res://scenes/ui/TableLayer.tscn")
const Layout = preload("res://scripts/data/resource_hex_layout.gd")
const ROOT := "res://assets/props/indicators/"
const Cluster := preload("res://scripts/ui/resource_cluster.gd")
const Equipment := preload("res://scripts/ui/equipment_indicator_style.gd")
const Spell := preload("res://scripts/ui/spell_preparation_icon_style.gd")
const SpellTray := preload("res://scripts/ui/spell_preparation_tray.gd")
const LIGHTING := preload("res://shaders/indicator_light.tres")
const COMPARE := {"法术": "五款并排", "法术栏": "三款并排", "装备": "六款并排", "哨位": "四款并排", "日月星": "三款并排"}
const LINE: Array[Vector2i] = [Vector2i.ZERO, Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0)]
const COMPACT: Array[Vector2i] = [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)]
const BENT: Array[Vector2i] = [Vector2i.ZERO, Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2), Vector2i(2, 2)]
const CATALOG := {
	"法术": {
		"spell/book": "悬浮魔法书", "spell/crystal": "魔力结晶", "spell/circle": "法阵核心",
		"spell/seal": "封印石碑", "spell/flame": "魔焰容器",
	},
	"法术栏": {
		"spell/instant": "即时 · 闪电", "spell/conditional": "条件 · 封蜡卷轴", "spell/prepared": "准备 · 沙漏",
	},
	"装备": {
		"equipment/sword": "剑", "equipment/bow": "弓箭", "equipment/ring": "戒指",
		"equipment/armor": "胸甲", "equipment/potion": "药剂", "equipment/orb": "四芒星",
	},
	"资源": {
		"resource/crystal": "水晶矿", "resource/gold": "金矿", "resource/plant": "花草",
		"resource/chest": "宝箱", "resource/bones": "骨堆", "resource/ham": "烤火腿",
		"resource/wood": "木材", "resource/stone": "石堆", "resource/mushroom": "蘑菇",
	},
	"哨位": {
		"other/sentry": "蓝纹尖盔", "other/sentry_2": "蓝羽冠盔",
		"other/sentry_3": "星徽盔", "other/sentry_4": "金边重盔",
	},
	"日月星": {"other/sun": "太阳", "other/moon": "月亮", "other/star": "星星"},
	"任务卷轴": {"other/cleanup": "清扫垃圾", "other/mercenary": "临时镖客", "other/supplies": "丰衣足食"},
}
const PIXELS_PER_METRE := Cluster.Base.PIXELS_PER_METER # 桌面正交相机的设计像素密度
const DRAG_SPEED := 0.012 # 每个逻辑像素的转角，单位弧度
const ZOOM_STEP := 1.15 # 滚轮单格缩放倍率
const DEFAULT_ANGLES := Vector3(0.62, -0.52, 0.0) # 从正面略偏转，同时露出顶部和侧面
const EQUIPMENT_PITCH := 65.0 # 斜视圆币时同时看清浮雕正面、币缘和底面厚度，单位为度
const SENTRY_ANGLES := Vector3(0.23, -0.32, 0.0) # 稍偏正面观察头盔、剑身与盾徽
const STAGE := Rect2(326, 168, 900, 430) # 五款法术各占180个逻辑像素
const ROW_HEIGHT := 54 # 可容纳原大哨位的列表行高
const GOLD := Color("f1ca8b") # 选中项、标题和刻度
const LIGHT := Color("f0e8da") # 主要文字
const MUTED := Color("a3b7c5") # 次要文字

var _section := ""
var _key := ""
var _shape: Array[Vector2i] = [Vector2i.ZERO]
var _instance_id := &"gallery"
var _rng := RandomNumberGenerator.new()
var _tabs := {}
var _rows := {}
var _list: Control
var _counter: Label
var _title: Label
var _detail: Label
var _scale_label: Label
var _compare: Button
var _native: Button
var _equipment: Control
var _icons := Control.new()
var _triggers := Control.new()
var _column := 0 # 默认查看即时法术的角标
var _rarity := CardData.Rarity.IV # 装备首次展示金质
var _faction := CardFaction.Id.RADIANT_ALLIANCE # 初始币底为辉光蓝
var _resources: Control
var _sizes: Array[Button] = []
var _reshape: Button
var _randomize: Button
var _captions: Control
var _backdrop: Panel
var _glow := GradientTexture2D.new()
var _view: TextureRect
var _camera: Camera3D
var _table: SubViewport
var _lights := Node3D.new()
var _sun: DirectionalLight3D
var _table_specular: float
var _rim := DirectionalLight3D.new()
var _pivots: Array[Node3D] = []
var _rotation := Basis.IDENTITY
var _zoom := 1.0
var _fit := 1.0
var _dragging := false


func _ready() -> void:
	if get_tree().current_scene == self:
		get_window().content_scale_size = Vector2i(1280, 720)
		get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	theme = Style.make_theme()
	theme.default_font_size = 17 # 按钮和列表字号
	theme.set_type_variation("GalleryRow", "Button")
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		var active := state in ["pressed", "hover_pressed"]
		var fill := Color("23303e") if state in ["normal", "disabled"] else Color("304251")
		if active: fill = Color("443b32")
		var edge := Color("43515e") if state in ["normal", "disabled"] else GOLD
		var box := Style.panel(fill, edge)
		box.draw_center = state != "focus"
		box.set_border_width_all(1)
		box.set_content_margin_all(3)
		box.set_corner_radius_all(3)
		theme.set_stylebox(state, "Button", box)
		var row := box.duplicate() as StyleBoxFlat
		row.content_margin_left = 76 # 左侧留给原大模型
		theme.set_stylebox(state, "GalleryRow", row)
	theme.set_color("font_color", "Button", LIGHT)
	theme.set_color("font_pressed_color", "Button", GOLD)
	Style.add_background(self)
	_build_menu()
	_build_stage()
	get_viewport().size_changed.connect(_sync_resolution, CONNECT_DEFERRED)
	_rotation = _default_rotation()
	_select("法术", "spell/book")


func _build_menu() -> void:
	_label(self, "指示物展厅", Rect2(40, 20, 245, 52), 33, GOLD)
	for i in CATALOG.size():
		var section: String = CATALOG.keys()[i]
		var tab := _button(self, section, "Section%d" % i, Rect2(308 + 116 * i, 27, 108, 42),
				_select.bind(section, CATALOG[section].keys()[0]))
		tab.toggle_mode = true
		_tabs[section] = tab
	_button(self, "返回", "CloseGallery", Rect2(1126, 27, 118, 42), _close)
	_panel(Rect2(36, 92, 256, 594))
	_label(self, "模型目录", Rect2(54, 103, 98, 36), 20, GOLD)
	_label(self, "1×", Rect2(146, 103, 44, 36), 15, MUTED)
	_counter = _label(self, "", Rect2(196, 103, 78, 36), 16, MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	_list = Control.new()
	_list.position = Vector2(50, 146)
	add_child(_list)
	_button(self, "上一件", "PreviousModel", Rect2(50, 636, 110, 38), _step.bind(-1))
	_button(self, "下一件", "NextModel", Rect2(168, 636, 110, 38), _step.bind(1))


func _build_stage() -> void:
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)
	_glow.gradient = Gradient.new()
	_glow.gradient.colors = PackedColorArray([Color("42586b"), Color("273a4b00")])
	_glow.width = 512 # 柔光覆盖观察区，渐变边界留在面板内
	_glow.height = _glow.width
	_backdrop = _panel(Rect2(308, 92, 936, 594))
	_backdrop.draw.connect(_draw_guides)
	_title = _label(self, "", Rect2(334, 106, 318, 36), 25, LIGHT)
	_detail = _label(self, "", Rect2(335, 142, 320, 22), 14, MUTED)
	_compare = _button(self, "五款并排", "CompareSpells", Rect2(1072, 116, 146, 40), _show_models)
	_compare.toggle_mode = true
	_triggers.position = Vector2(696, 116)
	add_child(_triggers)
	var triggers := ButtonGroup.new()
	for i in SpellTray.COLUMN_NAMES.size():
		var trigger := _button(_triggers, SpellTray.COLUMN_NAMES[i], "Trigger%d" % i,
				Rect2(i * 106, 0, 98, 40), _select_column.bind(i))
		trigger.toggle_mode = true
		trigger.button_group = triggers
		trigger.set_pressed_no_signal(i == _column)
	_build_equipment_controls()
	_build_resource_controls()
	_view = _make_table(self, STAGE)
	_view.name = "ModelView"
	_view.mouse_filter = MOUSE_FILTER_STOP
	_view.mouse_default_cursor_shape = CURSOR_DRAG
	_view.gui_input.connect(_on_view_input)
	_camera = _view.get_node("Table/Camera")
	_table = _view.get_node("Table")
	_table.add_child(_icons)
	_table.add_child(_lights)
	_sun = _table.get_node("Window")
	_table_specular = _sun.light_specular
	_sun.reparent(_lights, false)
	_rim.rotation_degrees = Vector3(-16, -142, 0) # 从左上侧后方勾亮轮廓
	_rim.light_energy = 0.42 # 放大检视的边缘补光
	_lights.add_child(_rim)
	_captions = Control.new()
	_captions.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_captions)
	_label(self, "左键拖动旋转   ·   滚轮缩放", Rect2(334, 627, 246, 38), 16, MUTED)
	_scale_label = _label(self, "", Rect2(596, 627, 98, 38), 18, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_native = _button(self, "游戏尺寸", "GameSize", Rect2(724, 625, 120, 42), _game_size)
	_native.toggle_mode = true
	_button(self, "正面", "FrontView", Rect2(856, 625, 95, 42), _align.bind(0.0))
	_button(self, "俯视", "TopView", Rect2(963, 625, 95, 42), _align.bind(PI / 2.0))
	_button(self, "重置视角", "ResetView", Rect2(1070, 625, 148, 42), _reset_view)


func _build_equipment_controls() -> void:
	_equipment = Control.new()
	_equipment.position = Vector2(478, 100)
	add_child(_equipment)
	var materials := ButtonGroup.new()
	var factions := ButtonGroup.new()
	_label(_equipment, "材质", Rect2(0, 0, 44, 30), 15, MUTED)
	_label(_equipment, "阵营", Rect2(0, 34, 44, 30), 15, MUTED)
	for i in CardData.Rarity.size():
		var title := "%s  %s" % [CardData.Rarity.keys()[i], Equipment.MATERIAL_NAMES[i]]
		var button := _button(_equipment, title, "Rarity%d" % i, Rect2(46 + i * 108, 0, 103, 30), _select_rarity.bind(i))
		button.add_theme_font_size_override("font_size", 15)
		button.toggle_mode = true
		button.button_group = materials
		button.set_pressed_no_signal(i == _rarity)
	for i in CardFaction.Id.size():
		var title := CardFaction.get_display_name(i as CardFaction.Id)
		var button := _button(_equipment, title, "Faction%d" % i, Rect2(46 + i * 90, 34, 85, 30), _select_faction.bind(i))
		button.add_theme_font_size_override("font_size", 15)
		# 恢复按原字号撑宽的长阵营名，给相邻按钮留出间距。
		button.size = button.custom_minimum_size
		button.toggle_mode = true
		button.button_group = factions
		button.set_pressed_no_signal(i == _faction)


func _select_rarity(value: CardData.Rarity) -> void:
	_rarity = value
	_refresh_appearance()


func _select_faction(value: CardFaction.Id) -> void:
	_faction = value
	_refresh_appearance()


func _select_column(value: int) -> void:
	_column = value
	_refresh_appearance()


func _board_icon(parent: Control, key: String, center: Vector2) -> void:
	# 和实战共用各类贴图、投影和逻辑尺寸。这里仅定位，不把牌面或输入节点带进目录。
	var stem := key.get_file()
	var icon: TextureRect
	match _section:
		"法术":
			icon = TextureRect.new()
			Spell.bind_visual(icon, Spell.get_preview_texture(stem, _column))
		"法术栏":
			icon = TextureRect.new()
			Spell.bind_visual(icon, SpellTray.HEADERS[_rows.keys().find(key)], SpellTray.HEADER_SIZE)
		"装备":
			var tex := Equipment.get_preview_texture(stem, _rarity, _faction)
			icon = CelestialIndicatorStyle.create_token(tex, Equipment.DISPLAY_SIZE)
		"哨位":
			var tex := SentryIndicatorStyle.get_texture(_rows.keys().find(key))
			icon = CelestialIndicatorStyle.create_token(tex, SentryIndicatorStyle.DISPLAY_SIZE)
		"日月星", "任务卷轴":
			# GLB 文件主名和正式枚举同名，展厅顺序不等于枚举顺序。
			var kind: int = CelestialIndicator.Kind[stem.to_upper()]
			icon = CelestialIndicatorStyle.create_token(CelestialIndicatorStyle.get_texture(kind), CelestialIndicatorStyle.get_display_size(kind))
	icon.name = "BoardIcon"
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	icon.pivot_offset = icon.size * 0.5
	icon.position = (center - icon.pivot_offset).round()
	parent.add_child(icon)


func _refresh_appearance() -> void:
	# 目录和舞台都只包含主体及其投影，切换角标、材质或阵营不重建模型。
	var shadow := "IndicatorShadow" if _section == "装备" else "SpellShadow"
	for key: String in _rows:
		var icon: TextureRect = _rows[key].get_node("BoardIcon")
		if _section == "装备":
			icon.texture = Equipment.get_preview_texture(key.get_file(), _rarity, _faction)
		else:
			icon.texture = Spell.get_preview_texture(key.get_file(), _column)
		icon.get_node(shadow).texture = icon.texture
	for i in _pivots.size():
		var key: String = _rows.keys()[i] if _compare.button_pressed else _key
		var icon := _icons.get_child(i) as TextureRect
		icon.texture = _rows[key].get_node("BoardIcon").texture
		icon.get_node(shadow).texture = icon.texture
		if _section == "装备" and _pivots[i].get_child_count():
			Equipment.apply_model(_pivots[i].get_child(0), _rarity, _faction)
	_table.render_target_update_mode = SubViewport.UPDATE_ONCE


func _build_resource_controls() -> void:
	_resources = Control.new()
	_resources.position = Vector2(506, 116)
	add_child(_resources)
	_label(_resources, "格数", Rect2(0, 0, 48, 40), 16, MUTED)
	for i in range(1, 6):
		var button := _button(_resources, str(i), "Cells%d" % i, Rect2(42 + (i - 1) * 44, 0, 40, 40), _change_shape.bind(i))
		button.toggle_mode = true
		_sizes.append(button)
	_button(_resources, "五格长条", "LineFive", Rect2(265, 0, 86, 40), _show_five.bind(LINE))
	_button(_resources, "五格紧凑", "CompactFive", Rect2(356, 0, 86, 40), _show_five.bind(COMPACT))
	_button(_resources, "五格弯折", "BentFive", Rect2(447, 0, 86, 40), _show_five.bind(BENT))
	_reshape = _button(_resources, "换形状", "ChangeShape", Rect2(538, 0, 75, 40), _change_shape.bind(0))
	_randomize = _button(_resources, "随机外观", "ChangeAppearance", Rect2(618, 0, 94, 40), _change_appearance)


func _panel(rect: Rect2) -> Panel:
	var panel := Panel.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.add_theme_stylebox_override("panel", Style.panel(Color("17212d"), Color("72614e")))
	add_child(panel)
	return panel


func _label(parent: Control, value: String, rect: Rect2, pixels: int, tint: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = value
	label.position = rect.position
	label.size = rect.size
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = align
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", tint)
	parent.add_child(label)
	return label


func _button(parent: Control, value: String, id: String, rect: Rect2, action: Callable) -> Button:
	var button := Style.button(parent, value, id, action)
	button.custom_minimum_size = rect.size
	button.position = rect.position
	button.size = rect.size
	return button


func _make_table(parent: Control, rect: Rect2) -> TextureRect:
	# 目录和大图用同一张桌面的正交投影，分别拥有隔离的三维空间。
	var surface := TableLayer.instantiate() as TextureRect
	# 资源直接在网格上处理光影。其余模型只在三维检视时给独立视口添加暗部网点。
	surface.material = null
	surface.texture_filter = TEXTURE_FILTER_LINEAR
	surface.position = rect.position
	surface.size = rect.size
	parent.add_child(surface)
	var table: SubViewport = surface.get_node("Table")
	# 独立视口按显示区域分配实际像素，图标、刻度和相机始终用设计坐标。
	table.size_2d_override = Vector2i(rect.size)
	table.size_2d_override_stretch = true
	_resize_table(table)
	table.msaa_3d = Viewport.MSAA_4X
	var camera := table.get_camera_3d()
	camera.position = camera.basis.z * 10.0
	camera.size = rect.size.x / PIXELS_PER_METRE
	return surface


func _resize_table(table: SubViewport) -> void:
	# 宿主的画布变换已经包含显示倍率，不再乘外层窗口与 720p 的比值。
	var transform := get_viewport().get_final_transform() * get_global_transform_with_canvas()
	var pixels := Vector2i((Vector2(table.size_2d_override) * transform.get_scale()).round())
	if pixels == table.size or pixels.x < 2 or pixels.y < 2: return
	table.size = pixels
	if _section == "资源":
		for part: Node in table.get_children():
			if part is Node3D and part.get_child_count():
				_prepare_resource(part)
	table.render_target_update_mode = SubViewport.UPDATE_ONCE


func _prepare_resource(pivot: Node3D) -> void:
	# 每个视口只按自己的实际采样倍数设置网点，滚轮改变相机视野时不重复配置。
	var table := pivot.get_viewport() as SubViewport
	Cluster.prepare_miniature(pivot, float(table.size.x) / table.size_2d_override.x)


func _sync_resolution() -> void:
	# 从大厅关闭展厅时，画幅复原的延迟通知可能在节点移出场景树之后到达。
	if not is_inside_tree(): return
	_resize_table(_table)
	var strip := _list.get_node_or_null("TableLayer/Table") as SubViewport
	if strip: _resize_table(strip)


func _select(section: String, key: String) -> void:
	if _section != section:
		var at_default := _rotation.is_equal_approx(_default_rotation())
		_section = section
		if at_default: _rotation = _default_rotation()
		_build_list()
	for tab: String in _tabs:
		_tabs[tab].set_pressed_no_signal(tab == section)
	_key = key
	_compare.set_pressed_no_signal(false)
	_show_models()


func _step(direction: int) -> void:
	var section := _section
	var index := _rows.keys().find(_key) + direction
	if index < 0 or index >= _rows.size():
		var groups := CATALOG.keys()
		section = groups[posmod(groups.find(section) + direction, groups.size())]
		index = 0 if direction > 0 else -1
	_select(section, CATALOG[section].keys()[index])


func _build_list() -> void:
	_clear(_list)
	_rows.clear()
	var items: Dictionary = CATALOG[_section]
	var height := items.size() * ROW_HEIGHT
	for key: String in items:
		var row := _button(_list, items[key], key.replace("/", "_"), Rect2(0, _rows.size() * ROW_HEIGHT, 228, ROW_HEIGHT - 3), _select.bind(_section, key))
		row.toggle_mode = true
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.theme_type_variation = "GalleryRow"
		_rows[key] = row
		if _section != "资源": _board_icon(row, key, Vector2(36, 26))
	if _section != "资源": return
	# 每个分类只渲染一张原大图集。资源栏固定显示原始单格，组合另在右侧检查。
	var strip := _make_table(_list, Rect2(4, -1, 64, height))
	var table := strip.get_node("Table") as SubViewport
	var camera := table.get_camera_3d()
	var index := 0
	for key: String in items:
		var pivot := Node3D.new()
		table.add_child(pivot)
		_mount(pivot, key, false)
		var offset := (height - ROW_HEIGHT) * 0.5 - index * ROW_HEIGHT
		pivot.position = camera.basis.y * offset / PIXELS_PER_METRE
		index += 1
	table.render_target_update_mode = SubViewport.UPDATE_ONCE


func _sync_controls(items: Dictionary, comparing: bool) -> void:
	_compare.visible = COMPARE.has(_section)
	_compare.text = "单件查看" if comparing else COMPARE.get(_section, "")
	_equipment.visible = _section == "装备"
	$FrontView.text = "侧面" if _equipment.visible else "正面"
	_resources.visible = _section == "资源"
	if _resources.visible:
		for i in _sizes.size():
			_sizes[i].set_pressed_no_signal(i + 1 == _shape.size())
		_reshape.disabled = _shape.size() == 1
	for key: String in _rows:
		_rows[key].set_pressed_no_signal(key == _key and not comparing)
	_counter.text = "全部 %d 款" % items.size() if comparing else "%02d / %02d" % [items.keys().find(_key) + 1, items.size()]
	_title.text = _section + "对比" if comparing else items[_key]


func _show_models() -> void:
	_dragging = false
	for pivot in _pivots:
		pivot.hide()
		pivot.queue_free()
	_pivots.clear()
	_clear(_captions)
	_clear(_icons)
	var items: Dictionary = CATALOG[_section]
	var comparing := _compare.button_pressed
	_sync_controls(items, comparing)
	var keys: Array = items.keys() if comparing else [_key]
	var span := 0.0
	var diagonal := 0.0
	for i in keys.size():
		var key: String = keys[i]
		var pivot := Node3D.new()
		_table.add_child(pivot)
		_pivots.append(pivot)
		var bounds := _mount(pivot, key, true)
		span = maxf(span, bounds.get_longest_axis_size())
		diagonal = maxf(diagonal, bounds.size.length())
		var center := STAGE.position.x + STAGE.size.x * (i + 0.5) / keys.size()
		if not _resources.visible:
			# 仅复制展示控件，主体和投影仍引用目录中的同一份纹理与材质。
			var icon := _rows[key].get_node("BoardIcon").duplicate() as TextureRect
			icon.position = (Vector2(center - STAGE.position.x, STAGE.size.y * 0.5) - icon.pivot_offset).round()
			_icons.add_child(icon)
		if comparing:
			_label(_captions, items[key], Rect2(center - 90, 506, 180, 34), 18, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		if not bounds.has_surface():
			_label(_captions, "模型未就绪", Rect2(center - 90, STAGE.get_center().y - 16, 180, 32), 17, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	var diameter := STAGE.size.x / keys.size() * 0.72 if comparing else 322.0 # 预留并排间距
	var limit := STAGE.size.x / keys.size() - 22.0 if comparing else 410.0 # 防止旋转后切顶或互相穿插
	_fit = minf(diameter / span, limit / diagonal) / PIXELS_PER_METRE if span > 0 else 1.0
	if not _native.button_pressed and (not _icons.visible or _resources.visible):
		_zoom = _fit
	_update_view()


func _mount(pivot: Node3D, key: String, grouped: bool) -> AABB:
	var path := ROOT + key + ".glb"
	if not ResourceLoader.exists(path): return AABB()
	var model: Node3D
	if grouped and key.begins_with("resource/"):
		model = Cluster.build(StringName(key.get_file()), _shape, _instance_id)
	else:
		var scene := load(path) as PackedScene
		if scene: model = scene.instantiate() as Node3D
	if not model: return AABB()
	pivot.add_child(model)
	if key.begins_with("resource/"): _prepare_resource(pivot)
	if _section == "装备": Equipment.apply_model(model, _rarity, _faction)
	# 先在未旋转的父节点下合并所有分件的世界包围盒，保留 GLB 内部的层级与材质。
	var bounds := AABB()
	for mesh: GeometryInstance3D in pivot.find_children("*", "GeometryInstance3D", true, false):
		if not mesh.is_visible_in_tree(): continue
		var box := mesh.global_transform * mesh.get_aabb()
		if not box.has_surface(): continue
		bounds = bounds.merge(box) if bounds.has_surface() else box
	model.position -= bounds.get_center()
	return bounds


func _clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func _change_shape(count: int) -> void:
	if count == _shape.size():
		_sizes[count - 1].set_pressed_no_signal(true)
		return
	if count == 0: count = _shape.size()
	var next := Layout.create_random_shape(count, _rng)
	while count > 1 and next == _shape:
		next = Layout.create_random_shape(count, _rng)
	_shape = next
	_show_models()


func _show_five(cells: Array[Vector2i]) -> void:
	_shape = Layout.normalize_shape(cells)
	_show_models()


func _change_appearance() -> void:
	_instance_id = StringName("gallery_%d" % _rng.randi())
	_show_models()


func _default_rotation() -> Basis:
	if _section == "装备": return _camera.basis * Basis(Vector3.RIGHT, deg_to_rad(EQUIPMENT_PITCH))
	if _section == "哨位": return _camera.basis * Basis.from_euler(SENTRY_ANGLES, EULER_ORDER_XYZ)
	return _camera.basis * Basis.from_euler(DEFAULT_ANGLES, EULER_ORDER_XYZ)


func _reset_view() -> void:
	_rotation = _default_rotation()
	_zoom = _fit
	_update_view()


func _game_size() -> void:
	if not _native.button_pressed:
		_reset_view()
		return
	_rotation = Basis.IDENTITY
	_zoom = 1.0
	_update_view()


func _align(pitch: float) -> void:
	_rotation = _camera.basis * Basis(Vector3.RIGHT, pitch)
	_update_view()


func _update_view() -> void:
	var tabletop := _rotation.is_equal_approx(Basis.IDENTITY)
	# 沿桌面相机观察时，滚轮直接缩放实战图集中的原图。转动后才切回可自由检视的三维模型。
	_icons.visible = not _resources.visible and tabletop
	_triggers.visible = _icons.visible and _section == "法术"
	var limit := 1.12 if _compare.button_pressed else 3.0 # 并排时避免放大到相互遮挡
	var maximum := maxf(1.0, _fit * limit)
	if _icons.visible:
		var first := _icons.get_child(0) as TextureRect
		maximum = first.texture.get_width() / first.size.x
	_zoom = clampf(_zoom, 0.5, maximum)
	if _icons.visible:
		_detail.text = "棋盘展示 · 80°" if _section in ["装备", "哨位"] else "棋盘展示 · 实战贴图"
	elif _equipment.visible:
		_detail.text = "浮雕斜视 · %d°" % EQUIPMENT_PITCH if _rotation.is_equal_approx(_default_rotation()) else "浮雕检视"
	else:
		_detail.text = "同步旋转与缩放" if _compare.button_pressed else "三维检视 · " + _section
	# 保持原模型的米制比例。并排时只平移各自的旋转中心，共用同一台相机。
	_camera.size = STAGE.size.x / (PIXELS_PER_METRE * _zoom)
	var native := is_equal_approx(_zoom, 1.0) and tabletop
	for i in _pivots.size():
		if _icons.visible: _icons.get_child(i).scale = Vector2.ONE * _zoom
		_pivots[i].visible = not _icons.visible
		var offset := ((i + 0.5) / _pivots.size() - 0.5) * _camera.size
		_pivots[i].position = _camera.basis.x * offset
		_pivots[i].basis = _rotation
		if tabletop and _resources.visible:
			# 与抽屉和拖动快照一致，补偿桌面相机的纵深压缩。
			_pivots[i].scale.z = 1.0 / _camera.basis.z.y
	_native.set_pressed_no_signal(native)
	_view.material = null if _icons.visible or _resources.visible else LIGHTING
	# 相机固定在桌面上方。让原有两盏灯一起转到检视角度，保留银色切面和盔顶的明暗层次。
	var soft := not native and not _icons.visible and _section in ["装备", "哨位"]
	_lights.basis = _default_rotation() if soft else Basis.IDENTITY
	_sun.shadow_enabled = not (soft and _equipment.visible)
	_sun.light_specular = 0.25 if soft else _table_specular # 放大金属时减弱反光，其他视图沿用桌面默认值
	_rim.light_specular = _sun.light_specular
	_rim.visible = not native
	_table.render_target_update_mode = SubViewport.UPDATE_ONCE
	_scale_label.text = "%.2f ×" % _zoom
	_backdrop.queue_redraw()


func _on_view_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_dragging = event.pressed
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if not event.pressed: return
				var step := ZOOM_STEP if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / ZOOM_STEP
				_zoom *= step
				_update_view()
			_:
				return
		_view.accept_event()
	elif event is InputEventMouseMotion and _dragging:
		if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			_dragging = false
			return
		# 使用镜头的屏幕轴连续旋转，经过顶部或底部时也不会锁死。
		var turn := Basis(_camera.basis.y, event.relative.x * DRAG_SPEED)
		turn = Basis(_camera.basis.x, -event.relative.y * DRAG_SPEED) * turn
		_rotation = (turn * _rotation).orthonormalized()
		_update_view()
		_view.accept_event()


func _draw_guides() -> void:
	var center := STAGE.get_center() - _backdrop.position
	var width := STAGE.size.x / _pivots.size()
	var radius := minf(76.0, width * 0.5 - 14.0) if _compare.button_pressed else 193.0
	var line := Color("455463")
	var accent := Color("978167")
	for i in _pivots.size():
		var at := center + Vector2.RIGHT * width * (i - (_pivots.size() - 1) * 0.5)
		var glow := Vector2.ONE * radius * 1.24
		_backdrop.draw_texture_rect(_glow, Rect2(at - glow, glow * 2.0), false)
		_backdrop.draw_arc(at, radius, 0, TAU, 144, line, 1, true)
		_backdrop.draw_arc(at, radius - 6, 0, TAU, 144, Color("2b3947"), 1, true)
		for n in 48:
			var axis := Vector2.from_angle(TAU * n / 48.0)
			var major := n % 12 == 0
			var tip := at + axis * (radius + (9 if major else 0))
			_backdrop.draw_line(at + axis * (radius - (10 if major else 4)), tip, accent if major else line, 1, true)
			if major:
				var cross := axis.orthogonal() * 3.0
				_backdrop.draw_colored_polygon(PackedVector2Array([tip + axis * 4, tip + cross, tip - axis * 4, tip - cross]), GOLD)
	_backdrop.draw_line(Vector2(26, 515), Vector2(910, 515), line)
	if _native.button_pressed:
		# 固定一米标尺便于与设计像素对读，细分每格10像素。
		var start := center + Vector2(-50, 116 if not _compare.button_pressed else -116)
		_backdrop.draw_line(start, start + Vector2(100, 0), GOLD)
		for i in 11:
			var point := start + Vector2(i * 10, 0)
			_backdrop.draw_line(point, point - Vector2(0, 8 if i % 5 == 0 else 4), GOLD)
		_backdrop.draw_string(Style.FONT, start + Vector2(-40, 24), "100 设计像素", HORIZONTAL_ALIGNMENT_CENTER, 180, 14, MUTED)


func _input(event: InputEvent) -> void:
	# 先处理目录快捷键，避免已获焦点的按钮把左右键用作焦点移动。
	if not is_visible_in_tree(): return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()
	elif event is InputEventKey and event.pressed and event.keycode in [KEY_LEFT, KEY_RIGHT]:
		_step(-1 if event.keycode == KEY_LEFT else 1)
		get_viewport().set_input_as_handled()


func _close() -> void:
	if get_tree().current_scene == self:
		get_tree().quit()
	else:
		close_requested.emit()
