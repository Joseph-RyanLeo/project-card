extends "res://scripts/ui/read_only_card_inspector.gd"

## 已发现生成源的只读衍生卡列表，作为珍藏册检视的次级弹层。
signal return_requested

const PAGE_SIZE := Vector2(580, 526) # 衍生卡预览的单侧页宽高
const COLUMNS := 4 # 每页四列
const ROWS := 3 # 每页三行
const COLUMN_STEP := 134.0 # 相邻卡位的横向间距
const ROW_STEP := 154.0 # 相邻卡位的纵向间距

var derived_cards: Array[CardData] = []
var source_name := ""
var page_index := 0
var views: Array[CardView] = []
var _pages: Array[Control] = []
var _page_label: Label
var _previous: Button
var _next: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	show_run_score = false
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.05, 1.0)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_label(self, source_name + " · 衍生卡预览", Vector2(48, 24), 28)
	_label(self, "仅预览基础版本 · 查看不会增加发现或收藏", Vector2(48, 78), 18)
	_button("返回生成源", "DerivedReturn", Vector2(990, 64), return_requested.emit)
	for side: int in 2:
		var page := Panel.new()
		page.position = Vector2(48 + side * 604, 120) # 衍生预览双页外框位置
		page.size = PAGE_SIZE
		page.add_theme_stylebox_override("panel", Style.panel(Color("182027"), Color("74634b")))
		add_child(page)
		_pages.append(page)
		_label(page, "衍生卡 · 基础版本", Vector2(28, 13), 16)
	_previous = _button("上一页", "ReferencePrevious", Vector2(818, 660), change_page.bind(-1))
	_page_label = _label(self, "", Vector2(946, 666), 18)
	_page_label.size = Vector2(154, 36) # 固定页码区域，留出翻页按钮宽度
	_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_next = _button("下一页", "ReferenceNext", Vector2(1108, 660), change_page.bind(1))
	_draw_page()


func _button(title: String, id: String, at: Vector2, action: Callable) -> Button:
	var button := Style.button(self, title, id, action)
	button.position = at
	button.custom_minimum_size = Vector2(124, 44) # 标准衍生预览导航按钮大小
	button.size = button.custom_minimum_size
	button.add_theme_font_size_override("font_size", 18)
	return button


func page_count() -> int:
	return ceili(float(derived_cards.size()) / (COLUMNS * ROWS * 2))


func change_page(direction: int) -> void:
	if is_instance_valid(_inspection): return
	var target := clampi(page_index + direction, 0, maxi(0, page_count() - 1))
	if target == page_index: return
	page_index = target
	_draw_page()


func _draw_page() -> void:
	var shell := get_tree().get_first_node_in_group(&"game_display_shell")
	if shell != null: shell.get_collection_hover_surface().release_collection()
	for view: CardView in views: view.free()
	views.clear()
	var first := page_index * COLUMNS * ROWS * 2
	var shown := derived_cards.slice(first, first + COLUMNS * ROWS * 2)
	for index: int in shown.size():
		var parent := _pages[index / (COLUMNS * ROWS)]
		var local := index % (COLUMNS * ROWS)
		var at := Vector2(28 + (local % COLUMNS) * COLUMN_STEP, 54 + (local / COLUMNS) * ROW_STEP)
		views.append(basic_view(parent, shown[index], at))
	var count := page_count()
	_page_label.text = "第 %d / %d 页" % [page_index + 1 if count > 0 else 0, count]
	_previous.disabled = page_index == 0
	_next.disabled = page_index + 1 >= count


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or is_instance_valid(_inspection): return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_PAGEUP, KEY_PAGEDOWN]:
		change_page(-1 if event.keycode == KEY_PAGEUP else 1)
		get_viewport().set_input_as_handled()
