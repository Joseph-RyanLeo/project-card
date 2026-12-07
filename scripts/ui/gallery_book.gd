extends "res://scripts/ui/read_only_card_inspector.gd"

## 局外珍藏册只浏览当前存档。页面按筛选结果重建双页，检视沿用只读入口。
signal return_requested

enum Section { CARDS, EMBLEMS, WOUNDS }

const Catalog = preload("res://scripts/data/gallery_catalog.gd")
const ReferenceBook = preload("res://scripts/ui/gallery_reference_book.gd")
const Unknown = preload("res://scripts/ui/gallery_unknown_card.gd")
const Art = preload("res://scripts/ui/arcade_monitor.gd")
const BookCoverTransition = preload("res://scripts/ui/book_cover_transition.gd")
const BOOK_ART := preload("res://assets/ui/gallery/book.png")
const CLOSED_BOOK_ART := preload("res://assets/ui/gallery/closed.png")
const PAPER_ART := preload("res://assets/ui/gallery/top_spread.png")
const FILTER_ART := preload("res://assets/ui/gallery/filters.png")
const SIDE_TABS := preload("res://assets/ui/gallery/side_tabs.png")
const CARD_SLOTS := preload("res://assets/ui/gallery/card_slots.png")
const COLLECTION_SLOTS := preload("res://assets/ui/gallery/collection_slots.png")
const STICKER_SLOTS := preload("res://assets/ui/gallery/sticker_slots.png")
const ELEMENT_SLOTS := preload("res://assets/ui/gallery/element_slots.png")
const PACK_ART := preload("res://assets/ui/gallery/pack_filter.png")
const POCKET_SHADER := preload("res://shaders/gallery_pocket_sheet.gdshader")
const PAGE_REFLECTION_SHADER := preload("res://shaders/gallery_page_reflection.gdshader")
const ActionTabStyle = preload("res://scripts/ui/collection_action_tab_style.gd")
const TYPES := [CardData.CardType.MINION, CardData.CardType.SPELL, CardData.CardType.EQUIPMENT, CardData.CardType.RESOURCE]
const TYPE_NAMES := ["随从", "法术", "装备", "资源"]
const CARD_GRADES := [CardData.Rarity.I, CardData.Rarity.II, CardData.Rarity.III, CardData.Rarity.IV, CardData.Rarity.V]
const STICKER_GRADES := [CardData.Rarity.I, CardData.Rarity.II, CardData.Rarity.III, CardData.Rarity.V]
const GRADE_NAMES := ["I", "II", "III", "IV", "V"]
const SECTIONS := ["卡牌", "纹章", "伤势"]
const CANVAS := Vector2(1280, 720) # 原稿的像素画布
const BOOK_POSITION := Vector2(66, 54) # 新原稿书封左上角
const BOOK_SECONDS := 0.32 # 从书脊打开至整体展开的时长
const CLOSE_SECONDS := 0.19 # 珍藏册双页合回闭合侧面的时长
const DIM_ALPHA := 0.68 # 珍藏册打开时大厅的压暗强度
const MUTED_CARD := Color(0.50, 0.50, 0.50) # 行动方式不匹配的收藏实例压暗强度
const PAPER_INK := Color("3c2926")
const COVER_INK := Color("ffe4bf")
const FILTER_ORIGIN := Vector2(133, 36) # 新原稿顶栏图集左上角
const ACTION_TAB_REST_Y := 59 # 行动签在原稿中的静止位置
const ACTION_TAB_ICON_DROP := 4 # 图标相对原排版下移的像素数，露出顶部金边
const ACTION_TAB_HIT_HEIGHT := 43 # 覆盖展开到越位时在纸上露出的书签部分
const TYPE_TAB_REST_Y := 59 # 卡种书签未选中时的顶边
const RARITY_FADE_SECONDS := 0.16 # 品级标记亮起与熄灭的过渡时长
const PAPER_POSITION := Vector2(107, 87) # 原稿最上方一层纸的左上角
const PAPER_SIZE := Vector2(532, 550) # 每张纸的原生尺寸，右页从 x639 的书脊开始
const PAGE_EDGE_SIZE := Vector2(42, 550) # 纸叠左右各一条整高翻页热区
const PAGE_TURN_SECONDS := 0.60 # 珍藏册正翻或反翻一页的时长
const BOOKMARK_TURN_SECONDS := 1.0 # 点击章节书签时三张纸翻动的总时长
const PAGE_Z := 1 # 首层纸叠在普通书签前，当前分类书签在首层纸前
const SECTION_TAB_Z := PAGE_Z + 1 # 当前右签高于静止纸页，仍在卷起的活动页下方
const SECTION_TAB_OVERLAP := 8 # 书签嵌入纸边的原生像素
const SECTION_TAB_SOURCE_SHADE := 35 # 原稿从嵌入端起的阴影宽度，包含被纸盖住的部分
const SECTION_TAB_TOP := 124 # 首枚章节书签的顶边位置
const SECTION_TAB_FONT_SIZE := 16 # 章节书签的原生字号
const SECTION_TAB_REGIONS := [Rect2i(0, 0, 112, 38), Rect2i(0, 49, 101, 38), Rect2i(0, 100, 107, 38)] # 原稿三枚签的像素范围
const CLOSED_PAPER := Rect2i(13, 32, 54, 550) # 闭合图里的浅色纸叠
const PAPER_EDGE_LAYERS := Vector3i(89, 98, 107) # 展开图左侧两层纸叠及顶页的原稿位置
const CLOSED_TAB_MARKS: Array[Rect2i] = [Rect2i(26, 70, 3, 38), Rect2i(35, 119, 3, 38), Rect2i(47, 170, 3, 38)] # 闭合图上卡牌、纹章和伤势的色条
const COLLECTION_COLUMNS := [125, 273, 397, 521, 658, 806, 930, 1054] # 收藏首列图鉴与后三列实例之间留宽缝
const RESOURCE_COLUMNS := [140, 262, 384, 506, 673, 795, 917, 1039] # 资源图鉴按原稿等距排布
const COLLECTION_SLOTS_ORIGIN := Vector2(118, 117) # 收藏分组底框左上角
const CARD_TOP := 124 # 卡牌和资源首行顶边
const CARD_SLOT_SIZE := Vector2(99, 136) # 原稿单个卡位的原生尺寸
const CARD_ROW_STEP := 171 # 原稿卡位的纵向间距
const CARD_GRID := Vector2i(4, 3) # 左右纸面各有四列三行卡位
const POCKET_PADDING := Vector2(8, 11) # 裸卡到卡袋热压线的留边
const POCKET_SHEET_PADDING := Vector2(7, 6) # 最外层热压线到整片塑料页的留边
const POCKET_SHEET_Z := 85 # 透明膜盖住卡面自身的闪纹，低于翻页卷起的纸面
const POCKET_SWEEP_START := Vector2(-230, 365) # 光带从左侧书外开始
const POCKET_SWEEP_END := Vector2(1510, 365) # 光带完全越过右侧书边后收光
const POCKET_SWEEP_SECONDS := 5.0 # 自动扫过整张双页的时长
const POCKET_SWEEP_PAUSE := 1.5 # 扫光结束到下一道扫光的间隔
const POCKET_SWEEP_WEIGHT := 0.78 # 自动扫光的最高强度
const POCKET_SWEEP_RESUME_SECONDS := 0.18 # 纸页落平后常态扫光淡入的时长
const POCKET_SWEEP_FADE_END := 0.13 # 平铺光在卷页开始后消失的进度
const POCKET_HOVER_LIFT := 14.0 # 悬停时卡牌露出袋口的上移像素
const POCKET_HOVER_SECONDS := 0.12 # 卡牌沿袋口轻抽和回落的时长
const POCKET_SLIDE_ANGLE := 5.0 # 抽插经过袋口时的最大斜角
const POCKET_SLIDE_DRIFT := 3.0 # 卡牌斜着经过袋口时的横向偏移像素
const POCKET_SLIDE_BEND := 3.0 # 远离袋口的卡身上端最大弯曲像素
const STICKER_COLUMNS := [136, 377, 669, 910] # 普通纹章和伤势图标格的横坐标
const STICKER_TOP := 122 # 贴纸首行顶边
const STICKER_ROW_STEP := 84 # 普通纹章和伤势格的纵向间距
const ELEMENT_COLUMNS := [135, 387] # 元素贴纸仅使用左页两列
const ELEMENT_ROWS := [111, 240, 368, 497] # 元素贴纸四行的顶边
const PACK_POSITION := Vector2(106, 642) # 卡包按钮位于封面左下角
const PACK_PANEL_SIZE := Vector2(174, 104) # 原稿向上弹出的列表外框
const PACK_ROW_SIZE := Vector2(164, 17) # 卡包名称使用原稿的单行尺寸
const PACK_OPEN_SECONDS := 0.16 # 卡包列表向上展开的时间
const SILHOUETTE_SHADER := "shader_type canvas_item; void fragment(){ vec4 pixel = texture(TEXTURE, UV); COLOR = vec4(vec3(0.20, 0.17, 0.19), pixel.a); }"

var catalog := Catalog.new()
var shown_cards: Array[CardData] = []
var filtered_cards: Array[CardData] = []
var views: Dictionary = {}
var page_index := 0
var _section := Section.CARDS
var _action := -1
var _type := -1
var _rarity := -1
var _sticker_rarity := -1
var _pack: StringName = &""
var _pack_ids: Array[StringName] = []
var _queries: Array[String] = ["", "", ""]
var _sticker_entries: Array[Dictionary] = []
var _element_entries: Array[Dictionary] = []
var _section_buttons: Array[Button] = []
var _section_tab_fronts: Array[Texture2D] = []
var _section_tab_backs: Array[Texture2D] = []
var _action_buttons: Array[TextureButton] = []
var _type_buttons: Array[TextureButton] = []
var _rarity_buttons: Array[TextureButton] = []
var _sticker_buttons: Array[TextureButton] = []
var _dim: ColorRect
var _cover: BookCoverTransition
var _book: Control
var _paper: Control
var _entries: Control
var _paper_textures: Array[Texture2D] = []
var _turn_overlay: Control
var _turn_pages: Array[Control] = []
var _page_tween: Tween
var _action_tween: Tween
var _type_tween: Tween
var _page_edges: Array[Button] = []
var _card_slots: TextureRect
var _pocket_sheets: Array[ColorRect] = []
var _pocket_sweep_time := 0.0
var _pocket_sweep_visibility := 1.0
var _pocket_hover: CardView
var _pocket_hover_tween: Tween
var _sticker_slots: TextureRect
var _element_slots: TextureRect
var _search: LineEdit
var _previous: Button
var _next: Button
var _page_label: Label
var _progress_label: Label
var _empty: Label
var _pack_button: Button
var _pack_popup: Control
var _pack_blocker: Control
var _pack_choices: Array[Button] = []
var _pack_motion: Tween
var _derived_preview: Control
var _silhouette := ShaderMaterial.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	theme = Style.make_theme()
	show_run_score = false
	derived_provider = func(card: CardData): return catalog.derived_for(card, progress.profile)
	derived_preview_requested.connect(_open_derived)
	var mask := Shader.new()
	mask.code = SILHOUETTE_SHADER
	_silhouette.shader = mask
	_cover = BookCoverTransition.new()
	add_child(_cover)
	var cover_bounds := Rect2(BOOK_POSITION, BOOK_ART.get_size())
	_cover.setup(cover_bounds, CLOSED_BOOK_ART, DIM_ALPHA)
	_dim = _cover.dim
	_book = _cover.spread
	Art.picture(_book, BOOK_ART, cover_bounds)
	_paper = Control.new()
	_paper.z_index = PAGE_Z
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_book.add_child(_paper)
	for side: int in 2:
		var offset := Vector2(side * PAPER_SIZE.x, 0)
		var face := _atlas(PAPER_ART, Rect2(offset, PAPER_SIZE))
		_paper_textures.append(face)
		Art.picture(_paper, face, Rect2(PAPER_POSITION + offset, PAPER_SIZE))
	_card_slots = Art.picture(_paper, COLLECTION_SLOTS, Rect2(COLLECTION_SLOTS_ORIGIN, COLLECTION_SLOTS.get_size()))
	_sticker_slots = Art.picture(_paper, STICKER_SLOTS, Rect2(Vector2(STICKER_COLUMNS[0], STICKER_TOP), STICKER_SLOTS.get_size()))
	_element_slots = Art.picture(_paper, ELEMENT_SLOTS, Rect2(Vector2(ELEMENT_COLUMNS[0], ELEMENT_ROWS[0]), ELEMENT_SLOTS.get_size()))
	_entries = Control.new()
	_entries.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.add_child(_entries)
	_build_pocket_sheets()
	_build_filters()
	_build_navigation()
	_build_tabs()
	_cover.map_details(CLOSED_PAPER, PAPER_EDGE_LAYERS, PAPER_POSITION.y, CLOSED_TAB_MARKS, _section_buttons, PAGE_Z)
	_build_pack_picker()
	_filter_changed(false)


func _build_pocket_sheets() -> void:
	var margin := POCKET_PADDING + POCKET_SHEET_PADDING
	for side: int in 2:
		var sheet := ColorRect.new()
		sheet.name = "GalleryPocketSheet%d" % side
		sheet.z_index = POCKET_SHEET_Z
		sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var film := ShaderMaterial.new()
		film.shader = POCKET_SHADER
		film.set_shader_parameter("grid_count", Vector2(CARD_GRID))
		film.set_shader_parameter("pocket_center", margin + CARD_SLOT_SIZE * 0.5)
		film.set_shader_parameter("pocket_half_size", CARD_SLOT_SIZE * 0.5 + POCKET_PADDING)
		film.set_shader_parameter("light_position", POCKET_SWEEP_START)
		sheet.material = film
		_paper.add_child(sheet)
		_pocket_sheets.append(sheet)


func _align_card_pockets() -> void:
	var columns := _card_columns()
	var resource_page := _type == CardData.CardType.RESOURCE
	_card_slots.texture = CARD_SLOTS if resource_page else COLLECTION_SLOTS
	_card_slots.position = Vector2(columns[0], CARD_TOP) if resource_page else COLLECTION_SLOTS_ORIGIN
	_card_slots.size = _card_slots.texture.get_size()
	var margin := POCKET_PADDING + POCKET_SHEET_PADDING
	var grid_step := Vector2(columns[2] - columns[1], CARD_ROW_STEP)
	var first_column_extra: float = columns[1] - columns[0] - grid_step.x
	var sheet_size := CARD_SLOT_SIZE + Vector2(CARD_GRID - Vector2i.ONE) * grid_step + margin * 2.0 + Vector2(first_column_extra, 0)
	for side: int in 2:
		var sheet := _pocket_sheets[side]
		sheet.position = Vector2(columns[side * CARD_GRID.x], CARD_TOP) - margin
		sheet.size = sheet_size
		var film := sheet.material as ShaderMaterial
		film.set_shader_parameter("sheet_size", sheet_size)
		film.set_shader_parameter("grid_step", grid_step)
		film.set_shader_parameter("first_column_extra", first_column_extra)
		film.set_shader_parameter("book_origin", sheet.position)


func _process(delta: float) -> void:
	if not _card_slots.is_visible_in_tree() or _turn_overlay != null: return
	var previous := _pocket_sweep_time
	_pocket_sweep_time = fposmod(previous + delta, POCKET_SWEEP_SECONDS + POCKET_SWEEP_PAUSE)
	if minf(previous, _pocket_sweep_time) > POCKET_SWEEP_SECONDS and _pocket_sweep_visibility >= 1.0: return
	_pocket_sweep_visibility = minf(1.0, _pocket_sweep_visibility + delta / POCKET_SWEEP_RESUME_SECONDS)
	var sweep := minf(_pocket_sweep_time / POCKET_SWEEP_SECONDS, 1.0)
	var light := POCKET_SWEEP_START.lerp(POCKET_SWEEP_END, sweep)
	var weight := smoothstep(0.0, 0.12, sweep) * (1.0 - smoothstep(0.88, 1.0, sweep)) * POCKET_SWEEP_WEIGHT
	for sheet: ColorRect in _pocket_sheets:
		var film := sheet.material as ShaderMaterial
		film.set_shader_parameter("light_position", light)
		film.set_shader_parameter("light_weight", weight)
		film.set_shader_parameter("sweep_visibility", _pocket_sweep_visibility)

func animate_book(opening: bool) -> void:
	if not opening:
		_close_pack()
		_cancel_turn()
		_clear_pocket_hover()
	await _cover.animate(opening, BOOK_SECONDS if opening else CLOSE_SECONDS)


func _build_tabs() -> void:
	var source := SIDE_TABS.get_image()
	var left_shade_end := SECTION_TAB_OVERLAP + ceili((SECTION_TAB_SOURCE_SHADE - SECTION_TAB_OVERLAP) * 0.5)
	for index: int in SECTIONS.size():
		var region: Rect2i = SECTION_TAB_REGIONS[index]
		var back := source.get_region(region)
		var front := source.get_region(region)
		var fill := Rect2i(40, region.position.y, 1, region.size.y)
		# 用同一行主色去掉右签阴影，左签只保留纸边外原有阴影的一半。
		for x: int in range(2, SECTION_TAB_SOURCE_SHADE):
			front.blit_rect(source, fill, Vector2i(x, 0))
			if x >= left_shade_end:
				back.blit_rect(source, fill, Vector2i(x, 0))
		back.flip_x()
		_section_tab_backs.append(ImageTexture.create_from_image(back))
		_section_tab_fronts.append(ImageTexture.create_from_image(front))
		var bounds := _section_tab_rect(index, true)
		var button := _text_button(_book, "", "GalleryTab%d" % index, bounds, _change_section.bind(index))
		button.tooltip_text = SECTIONS[index]
		Art.picture(button, _section_tab_fronts[index], Rect2(Vector2.ZERO, bounds.size)).name = "Art"
		var caption := _label(button, SECTIONS[index], Vector2.ZERO, SECTION_TAB_FONT_SIZE)
		caption.name = "Caption"
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		caption.add_theme_color_override("font_color", _section_tab_ink(index))
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_section_buttons.append(button)
	_sync_section_tabs()


func _section_tab_rect(index: int, on_right: bool) -> Rect2:
	var region: Rect2i = SECTION_TAB_REGIONS[index]
	var x := PAPER_POSITION.x + PAPER_SIZE.x * 2 - SECTION_TAB_OVERLAP if on_right else PAPER_POSITION.x - region.size.x + SECTION_TAB_OVERLAP
	return Rect2(Vector2(x, SECTION_TAB_TOP + region.position.y), Vector2(region.size))


func _section_tab_ink(index: int) -> Color:
	return COVER_INK if index == Section.WOUNDS else PAPER_INK


func _section_tab_on_left(index: int) -> bool:
	return index < _section or (index == _section and page_index > 0)


func _place_section_tab(index: int, on_right: bool) -> void:
	var button := _section_buttons[index]
	var bounds := _section_tab_rect(index, on_right)
	button.position = bounds.position
	var art := button.get_node("Art") as TextureRect
	art.texture = _section_tab_fronts[index] if on_right else _section_tab_backs[index]
	var caption := button.get_node("Caption") as Label
	caption.position.x = SECTION_TAB_OVERLAP if on_right else 0
	caption.size = bounds.size - Vector2(SECTION_TAB_OVERLAP, 0)


func _sync_section_tabs() -> void:
	for index: int in SECTIONS.size():
		var on_right := not _section_tab_on_left(index)
		_place_section_tab(index, on_right)
		var button := _section_buttons[index]
		button.z_index = SECTION_TAB_Z if index == _section and on_right else 0
		button.show()


func _draw_turning_tab(canvas: CanvasItem, on_right: bool, index: int) -> void:
	var bounds := _section_tab_rect(index, on_right)
	var paper_edge := PAPER_POSITION + Vector2(PAPER_SIZE.x * 2 if on_right else 0.0, 0.0)
	var at := bounds.position - paper_edge
	var texture := _section_tab_fronts[index] if on_right else _section_tab_backs[index]
	canvas.draw_texture(texture, at)
	var font: Font = Style.FONT
	var label_text: String = SECTIONS[index]
	var text_width := font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, SECTION_TAB_FONT_SIZE).x
	var text_x := (bounds.size.x - SECTION_TAB_OVERLAP - text_width) * 0.5 + (SECTION_TAB_OVERLAP if on_right else 0)
	var text_y := (bounds.size.y - font.get_height(SECTION_TAB_FONT_SIZE)) * 0.5 + font.get_ascent(SECTION_TAB_FONT_SIZE)
	canvas.draw_string(font, at + Vector2(floorf(text_x), floorf(text_y)), label_text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, SECTION_TAB_FONT_SIZE, _section_tab_ink(index))


func _build_filters() -> void:
	var strip := Control.new()
	strip.size = Vector2(CANVAS.x, PAPER_POSITION.y) # 书页上沿盖住顶栏图标和书签的下缘
	strip.clip_contents = true
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_book.add_child(strip)
	for i: int in ActionTabStyle.ICONS.size():
		var bounds := Rect2(FILTER_ORIGIN.x + i * ActionTabStyle.STEP_X, ACTION_TAB_REST_Y, ActionTabStyle.BOARD_REGION.size.x, ACTION_TAB_HIT_HEIGHT)
		var base := _filter_texture(Rect2(bounds.position, ActionTabStyle.BOARD_REGION.size))
		var button := _filter_button(strip, "GalleryAction%d" % i, bounds, ActionTabStyle.NAMES[i], _toggle_action.bind(i), base)
		var icon_bounds := ActionTabStyle.icon_rect(i)
		icon_bounds.position.y += ACTION_TAB_ICON_DROP - ActionTabStyle.ICON_ORIGIN.y
		var icon := Art.picture(button, ActionTabStyle.ICONS[i], icon_bounds)
		icon.name = "ActionIcon"
		icon.stretch_mode = TextureRect.STRETCH_KEEP
		_action_buttons.append(button)
	for i: int in TYPES.size():
		var x: int = 373 + [0, 39, 79, 119][i]
		var bounds := Rect2(x, TYPE_TAB_REST_Y, 30, 40)
		_type_buttons.append(_filter_button(strip, "GalleryType%d" % TYPES[i], bounds, TYPE_NAMES[i], _toggle_type.bind(TYPES[i]), _filter_texture(bounds)))
	for i: int in CARD_GRADES.size():
		var x: int = 686 + [0, 21, 42, 63, 86][i]
		var bounds := Rect2(x, 63, [13, 13, 13, 15, 15][i], 18)
		var button := _filter_button(strip, "GalleryRarity%d" % i, bounds, "卡牌稀有度 " + GRADE_NAMES[i], _toggle_rarity.bind(CARD_GRADES[i]))
		_build_rarity_art(button, bounds, Rect2(Vector2(x, 40), bounds.size))
		_rarity_buttons.append(button)
	for i: int in STICKER_GRADES.size():
		var x: int = [816, 829, 847, 870][i]
		var bounds := Rect2(x, 63, [8, 13, 18, 18][i], 18)
		var dark := Rect2(x + 2, 65, [4, 9, 14, 14][i], 16) # 原稿暗色字形的实际像素边界
		var grade: int = STICKER_GRADES[i]
		var button := _filter_button(strip, "GalleryStickerRarity%d" % grade, bounds, "纹章稀有度 " + GRADE_NAMES[grade], _toggle_sticker_rarity.bind(grade))
		_build_rarity_art(button, dark, Rect2(Vector2(x, 36), bounds.size))
		_sticker_buttons.append(button)

	var search_bounds := Rect2(917, 66, 112, 14) # 保留原稿的放大镜和外框
	Art.picture(_book, _filter_texture(search_bounds), search_bounds)
	_search = LineEdit.new()
	_search.name = "GallerySearch"
	_search.position = Vector2(930, 61) # 输入区从放大镜右侧开始
	_search.tooltip_text = "即时搜索已发现的名称、类型或效果"
	_search.add_theme_font_size_override("font_size", 11) # 短输入框使用原生可读字号
	_search.add_theme_color_override("font_color", COVER_INK)
	for state: String in ["normal", "focus", "read_only"]:
		_search.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_book.add_child(_search)
	_search.size = Vector2(97, 24) # 单行文字居中落在原稿内
	_search.text_changed.connect(func(value: String):
		_queries[_section] = value
		_filter_changed())


func _filter_texture(bounds: Rect2) -> AtlasTexture:
	return _atlas(FILTER_ART, Rect2(bounds.position - FILTER_ORIGIN, bounds.size))


func _filter_button(
	parent: Control, node_name: String, bounds: Rect2, hint: String, pressed: Callable,
	base: Texture2D = null
) -> TextureButton:
	var button := TextureButton.new()
	button.name = node_name
	button.position = bounds.position
	button.ignore_texture_size = true
	button.size = bounds.size
	button.texture_normal = base
	button.stretch_mode = TextureButton.STRETCH_KEEP
	button.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	button.toggle_mode = true
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.tooltip_text = hint
	button.pressed.connect(pressed)
	parent.add_child(button)
	return button


func _build_rarity_art(button: TextureButton, dark: Rect2, bright: Rect2) -> void:
	var centered := ((button.size - dark.size) * 0.5).floor()
	Art.picture(button, _filter_texture(dark), Rect2(centered, dark.size)).name = "Dark"
	var light := Art.picture(button, _filter_texture(bright), Rect2(Vector2.ZERO, bright.size))
	light.name = "Light"
	light.modulate.a = 0.0
	light.set_meta("selected", false)


func _sync_rarity(button: TextureButton, selected: bool, animate: bool) -> void:
	button.set_pressed_no_signal(selected)
	var light := button.get_node("Light") as TextureRect
	if light.get_meta("selected") == selected: return
	light.set_meta("selected", selected)
	var previous: Tween
	if light.has_meta("fade"): previous = light.get_meta("fade") as Tween
	if is_instance_valid(previous): previous.kill()
	var dark := button.get_node("Dark") as TextureRect
	var alpha := 1.0 if selected else 0.0
	if not animate:
		light.modulate.a = alpha
		dark.modulate.a = 1.0 - alpha
		return
	var fade := light.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fade.tween_property(light, "modulate:a", alpha, RARITY_FADE_SECONDS)
	fade.tween_property(dark, "modulate:a", 1.0 - alpha, RARITY_FADE_SECONDS)
	light.set_meta("fade", fade)


func _atlas(source: Texture2D, region: Rect2) -> AtlasTexture:
	var result := AtlasTexture.new()
	result.atlas = source
	result.region = region
	result.filter_clip = true
	return result


func _text_button(parent: Control, caption: String, node_name: String, bounds: Rect2, pressed: Callable, font_size: int = 16) -> Button:
	var result := Button.new()
	result.name = node_name
	result.text = caption
	result.position = bounds.position
	result.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		result.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	result.add_theme_color_override("font_color", COVER_INK)
	result.add_theme_color_override("font_hover_color", Color.WHITE)
	result.add_theme_color_override("font_disabled_color", Color("a78a75"))
	result.add_theme_font_size_override("font_size", font_size)
	result.pressed.connect(pressed)
	parent.add_child(result)
	result.size = bounds.size
	return result


func _build_navigation() -> void:
	_previous = _text_button(_book, "‹", "GalleryPreviousPage", Rect2(500, 638, 38, 22), change_page.bind(-1))
	_next = _text_button(_book, "›", "GalleryNextPage", Rect2(742, 638, 38, 22), change_page.bind(1))
	_previous.tooltip_text = "上一页 · PageUp"
	_next.tooltip_text = "下一页 · PageDown"
	for side: int in 2:
		var x := 90.0 if side == 0 else 1148.0 # 热区从纸叠的外边缘延伸至内容区之前
		var edge := _text_button(_book, "", "GalleryPageEdge%d" % side, Rect2(Vector2(x, PAPER_POSITION.y), PAGE_EDGE_SIZE), change_page.bind(-1 if side == 0 else 1))
		edge.focus_mode = Control.FOCUS_NONE
		edge.tooltip_text = _previous.tooltip_text if side == 0 else _next.tooltip_text
		_page_edges.append(edge)
	_page_label = _label(_book, "", Vector2(538, 639), 14)
	_page_label.size.x = 204 # 在书脊两侧均匀留出翻页按钮
	_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page_label.add_theme_color_override("font_color", COVER_INK)
	_progress_label = _label(_book, "", Vector2(890, 642), 12)
	_progress_label.size.x = 286 # 页脚发现进度与右边缘对齐
	_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_progress_label.add_theme_color_override("font_color", COVER_INK)
	var close := _text_button(_book, "×", "GalleryReturnButton", Rect2(1156, 57, 36, 26), return_requested.emit)
	close.tooltip_text = "合上珍藏册 · Esc"
	_empty = _label(_paper, "没有符合条件的条目", Vector2(460, 325), 19)
	_empty.z_index = POCKET_SHEET_Z + 1 # 空状态文字位于透明膜前面
	_empty.size.x = 360 # 空结果在书页中央显示
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.add_theme_color_override("font_color", PAPER_INK)


func _build_pack_picker() -> void:
	_pack_ids = catalog.unlocked_packs(progress.profile)
	_pack_ids.push_front(&"")
	_pack_blocker = Control.new()
	_pack_blocker.size = CANVAS
	_pack_blocker.z_index = 3
	_pack_blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	_pack_blocker.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed: _close_pack())
	_book.add_child(_pack_blocker)
	_pack_blocker.hide()

	_pack_button = _text_button(_book, "全部卡包", "GalleryPackFilter", Rect2(PACK_POSITION, Vector2(174, 19)), _toggle_pack, 12)
	_pack_button.z_index = 5
	Art.picture(_pack_button, _atlas(PACK_ART, Rect2(196, 87, 174, 18)), Rect2(0, 1, 174, 18)).show_behind_parent = true

	var popup_size := Vector2(PACK_PANEL_SIZE.x, minf(PACK_PANEL_SIZE.y, _pack_ids.size() * PACK_ROW_SIZE.y + 2))
	_pack_popup = Panel.new()
	_pack_popup.name = "GalleryPackPopup"
	_pack_popup.position = PACK_POSITION - Vector2(0, popup_size.y)
	_pack_popup.size = popup_size
	_pack_popup.pivot_offset.y = popup_size.y
	_pack_popup.z_index = PAGE_Z + POCKET_SHEET_Z + 1 # 卡包列表在透明膜和卡面上方
	_pack_popup.clip_contents = true
	(_pack_popup as Panel).add_theme_stylebox_override("panel", Style.panel(Color("342a29"), Color("221b1a")))
	_book.add_child(_pack_popup)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2.ONE
	scroll.size = popup_size - Vector2(2, 2)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_pack_popup.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 0) # 原稿卡包选项紧挨排列
	scroll.add_child(rows)
	var row_art := _atlas(PACK_ART, Rect2(Vector2(1, 1), PACK_ROW_SIZE))
	for i: int in _pack_ids.size():
		var id := _pack_ids[i]
		var title := "全部卡包" if id.is_empty() else CardPackRegistry.get_display_name(id)
		var row := _text_button(rows, title, "GalleryPackChoice%d" % i, Rect2(Vector2.ZERO, PACK_ROW_SIZE), _choose_pack.bind(id), 12)
		row.custom_minimum_size = PACK_ROW_SIZE
		Art.picture(row, row_art, Rect2(Vector2.ZERO, PACK_ROW_SIZE)).show_behind_parent = true
		_pack_choices.append(row)
	_pack_popup.hide()


func _toggle_pack() -> void:
	if _pack_popup.visible:
		_close_pack()
		return
	_clear_pocket_hover()
	_pack_blocker.show()
	_pack_popup.scale.y = 0.05
	_pack_popup.show()
	_pack_choices[_pack_ids.find(_pack)].grab_focus()
	_pack_motion = create_tween()
	_pack_motion.tween_property(_pack_popup, "scale:y", 1.0, PACK_OPEN_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _close_pack() -> bool:
	if not _pack_popup.visible: return false
	if is_instance_valid(_pack_motion): _pack_motion.kill()
	_pack_popup.hide()
	_pack_blocker.hide()
	_pack_button.grab_focus()
	return true


func _choose_pack(id: StringName) -> void:
	_pack = id
	_pack_button.text = "全部卡包" if id.is_empty() else CardPackRegistry.get_display_name(id)
	_close_pack()
	_filter_changed()


func _change_section(index: int) -> void:
	if (_section == index and page_index == 0) or _turn_overlay != null or is_instance_valid(_inspection) or is_instance_valid(_derived_preview): return
	_close_pack()
	var previous := _section
	_section = index as Section
	_search.text = _queries[index]
	_filter_changed(true, 1 if index > previous else -1, BOOKMARK_TURN_SECONDS)


func _toggle_action(action: int) -> void:
	var previous := _action
	_action = -1 if _action == action else action
	_type = CardData.CardType.MINION if _action >= 0 else -1
	_filter_changed(true, 1 if _action > previous else -1)


func _toggle_type(type: int) -> void:
	var previous_index := TYPES.find(_type)
	_type = -1 if _type == type else type
	if _type != CardData.CardType.MINION: _action = -1
	_filter_changed(true, 1 if TYPES.find(_type) > previous_index else -1)


func _toggle_rarity(rarity: int) -> void:
	var previous := _rarity
	_rarity = -1 if _rarity == rarity else rarity
	_filter_changed(true, 1 if _rarity > previous else -1)


func _toggle_sticker_rarity(rarity: int) -> void:
	var previous := _sticker_rarity
	_sticker_rarity = -1 if _sticker_rarity == rarity else rarity
	_filter_changed(true, 1 if _sticker_rarity > previous else -1)


func _sync_filters(animate: bool) -> void:
	var card_page := _section == Section.CARDS
	var selected_actions: Array[bool] = []
	for i: int in _action_buttons.size():
		var button := _action_buttons[i]
		var selected := card_page and i == _action
		button.disabled = not card_page
		button.set_pressed_no_signal(selected)
		selected_actions.append(selected)
	_action_tween = ActionTabStyle.move_tabs(self, _action_buttons, selected_actions, ACTION_TAB_REST_Y, _action_tween, animate)
	var selected_types: Array[bool] = []
	for i: int in _type_buttons.size():
		var button := _type_buttons[i]
		var selected: bool = card_page and TYPES[i] == _type
		button.disabled = not card_page
		button.set_pressed_no_signal(selected)
		selected_types.append(selected)
	_type_tween = ActionTabStyle.move_tabs(self, _type_buttons, selected_types, TYPE_TAB_REST_Y, _type_tween, animate)
	for i: int in _rarity_buttons.size():
		_rarity_buttons[i].disabled = not card_page
		_sync_rarity(_rarity_buttons[i], card_page and CARD_GRADES[i] == _rarity, animate)
	for i: int in _sticker_buttons.size():
		_sticker_buttons[i].disabled = _section != Section.EMBLEMS
		_sync_rarity(_sticker_buttons[i], _section == Section.EMBLEMS and STICKER_GRADES[i] == _sticker_rarity, animate)
	_pack_button.visible = card_page
	for i: int in _pack_choices.size():
		_pack_choices[i].self_modulate = Color.WHITE if _pack_ids[i] == _pack else Color(0.84, 0.84, 0.84)


func _filter_changed(animate: bool = true, turn_direction: int = 0, turn_seconds: float = CollectionPageCurl.SECTION_SECONDS) -> void:
	_cancel_turn()
	var before: Array[Control] = []
	if turn_direction != 0: before = _capture_pages()
	page_index = 0
	var query := _queries[_section]
	_sync_filters(animate)
	if _section == Section.CARDS:
		if _type == CardData.CardType.RESOURCE:
			filtered_cards = catalog.visible_resources(progress.profile, query, _pack, _rarity)
		else:
			filtered_cards = catalog.filtered_cards(progress.profile, _pack, -1, _type, query, _action, _rarity)
	else:
		_sticker_entries = catalog.visible_stickers(progress.profile, "emblem" if _section == Section.EMBLEMS else "wound", query, _sticker_rarity if _section == Section.EMBLEMS else -1)
		_element_entries.clear()
		if _section == Section.EMBLEMS:
			_element_entries = catalog.visible_stickers(progress.profile, "rune", query, _sticker_rarity)
	_draw_page()
	if turn_direction != 0:
		_start_turn(before, turn_direction > 0, CollectionPageCurl.SECTION_LEAVES, turn_seconds)
	else:
		_sync_section_tabs()


func _count_pages(count: int, per_spread: int) -> int:
	return ceili(float(count) / per_spread)


func page_count() -> int:
	if _section == Section.CARDS:
		var rows := 2 * CARD_GRID.y
		return _count_pages(filtered_cards.size(), rows * CARD_GRID.x if _type == CardData.CardType.RESOURCE else rows)
	return _count_pages(_sticker_entries.size(), 24) + _count_pages(_element_entries.size(), 8)


func change_page(direction: int) -> void:
	if is_instance_valid(_inspection) or is_instance_valid(_derived_preview) or _pack_popup.visible or is_instance_valid(_turn_overlay): return
	var target := clampi(page_index + direction, 0, maxi(0, page_count() - 1))
	if target == page_index: return
	var before := _capture_pages()
	page_index = target
	_draw_page()
	_start_turn(before, direction > 0, 1, PAGE_TURN_SECONDS)


func _capture_pages() -> Array[Control]:
	_clear_pocket_hover()
	var shell := get_tree().get_first_node_in_group(&"game_display_shell")
	if shell != null: shell.get_collection_hover_surface().release_collection()
	var faces: Array[Control] = []
	for side: int in 2:
		var paper := Control.new()
		paper.position = PAPER_POSITION + Vector2(side * PAPER_SIZE.x, 0)
		paper.size = PAPER_SIZE
		paper.clip_contents = true
		paper.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		Art.picture(paper, _paper_textures[side], Rect2(Vector2.ZERO, PAPER_SIZE))
		for slots: TextureRect in [_card_slots, _sticker_slots, _element_slots]:
			if not slots.visible: continue
			var slice := paper.get_rect().intersection(slots.get_rect())
			if not slice.has_area(): continue
			var atlas := _atlas(slots.texture, Rect2(slice.position - slots.position, slice.size))
			Art.picture(paper, atlas, Rect2(slice.position - paper.position, slice.size))
		var entries := Control.new()
		entries.name = "Entries"
		entries.position = -paper.position
		paper.add_child(entries)
		if _pocket_sheets[side].visible:
			# 静止页和活动页各自控制塑料反光，卡袋轮廓仍随页面一起绘制。
			var film := _pocket_sheets[side].duplicate(0) as ColorRect
			film.material = film.material.duplicate()
			film.position -= paper.position
			paper.add_child(film)
		faces.append(paper)
	for entry: Control in _entries.get_children():
		var side := int(entry.position.x >= PAPER_POSITION.x + PAPER_SIZE.x)
		_entries.remove_child(entry)
		faces[side].get_node("Entries").add_child(entry)
	return faces


func _page_film(face: Control, side: int) -> ColorRect:
	return face.get_node_or_null("GalleryPocketSheet%d" % side) as ColorRect


func _capture_page_reflection(face: Control, side: int) -> ColorRect:
	var film := _page_film(face, side)
	if film == null: return null
	var mask := film.duplicate(0) as ColorRect
	mask.material = film.material.duplicate()
	(mask.material as ShaderMaterial).set_shader_parameter("reflection_mask_only", true)
	(film.material as ShaderMaterial).set_shader_parameter("sweep_visibility", 0.0)
	return mask


func _start_turn(before: Array[Control], forward: bool, leaves: int, seconds: float) -> void:
	var turning_tabs: Array[int] = []
	for index: int in SECTIONS.size():
		var button := _section_buttons[index]
		var was_on_left := button.position.x < PAPER_POSITION.x
		var on_left := _section_tab_on_left(index)
		if was_on_left != on_left:
			turning_tabs.append(index)
			button.hide()
		else:
			button.z_index = SECTION_TAB_Z if index == _section and not on_left else 0
	if not turning_tabs.is_empty():
		# 筛选回到章节首页时，让书签所在的纸张按实际方向翻回。
		forward = _section_tab_on_left(turning_tabs[0])
	_turn_pages = _capture_pages()
	var moving := 1 if forward else 0
	var stationary := 1 - moving
	_turn_overlay = Control.new()
	_turn_overlay.name = "GalleryPageTurn"
	_turn_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_turn_overlay.z_index = PAGE_Z
	_book.add_child(_turn_overlay)
	_turn_overlay.add_child(before[stationary])
	_turn_overlay.add_child(_turn_pages[moving])
	var front_reflection := _capture_page_reflection(before[moving], moving)
	var back_reflection := _capture_page_reflection(_turn_pages[stationary], stationary)
	var curl := CollectionPageCurl.mount(
		_turn_overlay, PAPER_POSITION + Vector2(PAPER_SIZE.x, 0), before[moving], _turn_pages[stationary],
		forward, leaves, _paper_textures[moving], _paper_textures[stationary]
	)
	if front_reflection != null or back_reflection != null:
		curl.light_reflective_faces(PAGE_REFLECTION_SHADER, front_reflection, back_reflection)
	for film: ColorRect in [_page_film(before[stationary], stationary), _page_film(_turn_pages[moving], moving)]:
		if film == null: continue
		var coating := film.material as ShaderMaterial
		var visibility: float = coating.get_shader_parameter("sweep_visibility")
		curl.progress_changed.connect(func(value: float):
			coating.set_shader_parameter("sweep_visibility", visibility * (1.0 - smoothstep(0.0, POCKET_SWEEP_FADE_END, value))))
	curl.attach_bookmarks(turning_tabs, _draw_turning_tab)
	_paper.hide()
	_page_tween = curl.animate(self, _finish_turn, seconds)


func _cancel_turn() -> void:
	if not is_instance_valid(_turn_overlay): return
	_page_tween.kill()
	_finish_turn()


func _finish_turn() -> void:
	for page: Control in _turn_pages:
		var content := page.get_node("Entries")
		for entry: Control in content.get_children():
			content.remove_child(entry)
			_entries.add_child(entry)
	_book.remove_child(_turn_overlay)
	_turn_overlay.queue_free()
	_turn_overlay = null
	_turn_pages.clear()
	_page_tween = null
	_pocket_sweep_visibility = 0.0
	for film: ColorRect in _pocket_sheets:
		(film.material as ShaderMaterial).set_shader_parameter("sweep_visibility", 0.0)
	_paper.show()
	_sync_section_tabs()


func _draw_page() -> void:
	close_inspection(false)
	_clear_pocket_hover()
	var shell := get_tree().get_first_node_in_group(&"game_display_shell")
	if shell != null: shell.get_collection_hover_surface().release_collection()
	for node: Node in _entries.get_children(): node.free()
	shown_cards.clear()
	views.clear()
	var count := page_count()
	_previous.disabled = page_index == 0
	_next.disabled = count == 0 or page_index + 1 >= count
	_page_edges[0].disabled = _previous.disabled
	_page_edges[1].disabled = _next.disabled
	_empty.visible = count == 0
	_card_slots.visible = _section == Section.CARDS
	if _card_slots.visible: _align_card_pockets()
	for sheet: ColorRect in _pocket_sheets:
		sheet.visible = _card_slots.visible
	var element_page := _section == Section.EMBLEMS and page_index >= _count_pages(_sticker_entries.size(), 24) and not _element_entries.is_empty()
	_element_slots.visible = element_page
	_sticker_slots.visible = _section != Section.CARDS and not element_page
	var prefix := "元素贴纸 · " if element_page else ""
	_page_label.text = "%s第 %d / %d 页" % [prefix, page_index + 1 if count > 0 else 0, count]
	if _section == Section.CARDS:
		_draw_cards()
	else:
		_draw_stickers(element_page)


func _card_columns() -> Array:
	return RESOURCE_COLUMNS if _type == CardData.CardType.RESOURCE else COLLECTION_COLUMNS


func _card_position(column: int, row: int) -> Vector2:
	return Vector2(_card_columns()[column], CARD_TOP + row * CARD_ROW_STEP)


func _draw_cards() -> void:
	var resource_page := _type == CardData.CardType.RESOURCE
	var pockets_per_side := CARD_GRID.x * CARD_GRID.y
	var page_size := 2 * (pockets_per_side if resource_page else CARD_GRID.y)
	var offset := page_index * page_size
	shown_cards.assign(filtered_cards.slice(offset, offset + page_size))
	for index: int in shown_cards.size():
		var card := shown_cards[index]
		if resource_page:
			var side := index / pockets_per_side
			var cell := index % pockets_per_side
			_draw_definition(card, _card_position(side * CARD_GRID.x + cell % CARD_GRID.x, cell / CARD_GRID.x), catalog.resource_discovered(card, progress.profile))
		else:
			var side := index / CARD_GRID.y
			var row := index % CARD_GRID.y
			_draw_definition(card, _card_position(side * CARD_GRID.x, row), catalog.discovered(card, progress.profile))
			var slots: Array = progress.profile.collection.get(String(card.id), [])
			for slot: int in mini(slots.size(), CARD_GRID.x - 1):
				var view := _card_view(_entries, slots[slot], _card_position(side * CARD_GRID.x + slot + 1, row), 1.0)
				_bind_card(view, String(card.id) + ":%d" % (slot + 1))
	if resource_page:
		var discovered := catalog.resources.filter(func(card: CardData): return catalog.resource_discovered(card, progress.profile)).size()
		_progress_label.text = "资源发现 %d / %d" % [discovered, catalog.resources.size()]
	else:
		_progress_label.text = "卡牌发现 %d / %d" % [catalog.count_discovered(progress.profile), catalog.count_total()]


func _draw_definition(card: CardData, at: Vector2, known: bool) -> void:
	if known:
		var view := basic_view(_entries, card, at)
		views[String(card.id) + ":base"] = view
		if card.card_type == CardData.CardType.MINION:
			Unknown.cycle_action_icon(view.action_icon, card)
	else:
		var hint := Unknown.new()
		hint.name = "UnknownCard"
		_entries.add_child(hint)
		hint.position = at
		hint.setup(card)


func _bind_card(view: CardView, key: String) -> void:
	views[key] = view
	var owned := view.get_owned_card()
	var action: int = owned.resolved_action_type if owned.resolved_action_type >= 0 else owned.card_data.action_type
	var muted := _action >= 0 and action != _action
	view.modulate = MUTED_CARD if muted else Color.WHITE
	_bind_read_only_card(view, owned, not muted)


func _build_read_only_hit(view: CardView, allow_hover: bool) -> Control:
	view.set_layout_position(view.position)
	var hit := preload("res://scripts/ui/collection_card_hover.gd").add_read_only_hit(view)
	if allow_hover:
		hit.mouse_entered.connect(_begin_pocket_hover.bind(view))
		hit.mouse_exited.connect(_end_pocket_hover.bind(view))
		hit.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseMotion and _pocket_hover != view: _begin_pocket_hover(view))
	return hit


func _begin_pocket_hover(view: CardView) -> void:
	if _inspection != null or _turn_overlay != null or _pack_popup.visible: return
	if _pocket_hover != view: _clear_pocket_hover()
	_pocket_hover = view
	_tween_pocket_hover(view, POCKET_HOVER_LIFT)


func _end_pocket_hover(view: CardView) -> void:
	if _pocket_hover != view: return
	_tween_pocket_hover(view, 0.0)
	_pocket_hover_tween.tween_callback(func(): _pocket_hover = null)


func _tween_pocket_hover(view: CardView, target: float) -> void:
	if is_instance_valid(_pocket_hover_tween): _pocket_hover_tween.kill()
	_pocket_hover_tween = view.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pocket_hover_tween.tween_method(func(lift: float): _set_read_only_lift(view, roundf(lift)),
		view._external_lift, target, POCKET_HOVER_SECONDS)


func _clear_pocket_hover() -> void:
	if is_instance_valid(_pocket_hover_tween): _pocket_hover_tween.kill()
	if is_instance_valid(_pocket_hover): _set_read_only_lift(_pocket_hover, 0.0)
	_pocket_hover_tween = null
	_pocket_hover = null


func inspect_card(source: CardView, owned: OwnedCard, basic: bool = false) -> void:
	if _turn_overlay != null or _pack_popup.visible: return
	if _pocket_hover == source:
		if is_instance_valid(_pocket_hover_tween): _pocket_hover_tween.kill()
		_pocket_hover_tween = null
		_pocket_hover = null
	else:
		_clear_pocket_hover()
	super.inspect_card(source, owned, basic)


func _inspection_withdraw_distance(source: CardView) -> float:
	return source.card_size.y + POCKET_PADDING.y


func _inspection_slide_z() -> int:
	# 抽插时用整卡合成纹理，排在其余卡牌上方、透明袋面下方。
	var layer := z_index + _book.z_index + _paper.z_index + POCKET_SHEET_Z
	return layer - 1


func _move_inspection_slide(at: Vector2, surface: InspectionCardSurface) -> void:
	var transfer: Dictionary = _inspection.get_meta("pocket_transfer")
	var source := transfer.source as CardView
	var progress_along_pocket := clampf((transfer.rest.y - at.y) / _inspection_withdraw_distance(source), 0.0, 1.0)
	var lean := pow(maxf(0.0, sin(PI * progress_along_pocket)), 0.65) # 两端回正，经过袋口时卡身倾斜
	lean *= smoothstep(0.08, 0.21, progress_along_pocket)
	lean *= -1.0 if source.position.x < PAPER_POSITION.x + PAPER_SIZE.x else 1.0
	super._move_inspection_slide(Vector2(transfer.rest.x + lean * POCKET_SLIDE_DRIFT, at.y), surface)
	surface.rotation = deg_to_rad(POCKET_SLIDE_ANGLE) * lean
	var bend := POCKET_SLIDE_BEND * lean
	surface.effect.set_shader_parameter("pocket_bend_px", bend)

	# 透明膜使用卡面相同的逆变换和弯曲取样，袋口只遮住实际已经插入的部分。
	var into_card := surface.get_global_transform_with_canvas().affine_inverse() * _book.get_global_transform_with_canvas()
	var exposed_to_card := Basis(
		Vector3(into_card.x.x, into_card.x.y, 0.0),
		Vector3(into_card.y.x, into_card.y.y, 0.0),
		Vector3(into_card.origin.x, into_card.origin.y, 1.0)
	)
	var opening_y := source.position.y - POCKET_PADDING.y + 3.0 # 与卡袋上口的热压线对齐
	var padding := surface.content_padding
	_set_exposed_card(Vector4(padding.x, padding.y, source.card_size.x, source.card_size.y),
		exposed_to_card, Vector3(opening_y, surface.size.y, bend))


func _set_inspection_sliding(overlay: Control, surface: InspectionCardSurface, sliding: bool) -> void:
	super._set_inspection_sliding(overlay, surface, sliding)
	if sliding:
		surface.pivot_offset = surface.size * 0.5
		_move_inspection_slide(surface.position, surface)
	else:
		surface.rotation = 0.0
		surface.pivot_offset = Vector2.ZERO
		surface.effect.set_shader_parameter("pocket_bend_px", 0.0)
		_set_exposed_card(Vector4.ZERO)


func _finish_inspection(overlay: Control) -> void:
	super._finish_inspection(overlay)
	_set_exposed_card(Vector4.ZERO)


func _set_exposed_card(bounds: Vector4, into_card: Basis = Basis.IDENTITY, pose: Vector3 = Vector3.ZERO) -> void:
	for sheet: ColorRect in _pocket_sheets:
		var film := sheet.material as ShaderMaterial
		film.set_shader_parameter("exposed_card", bounds)
		film.set_shader_parameter("exposed_to_card", into_card)
		film.set_shader_parameter("exposed_pose", pose)


func _draw_stickers(element_page: bool) -> void:
	var entries := _element_entries if element_page else _sticker_entries
	var page_size := 8 if element_page else 24
	var page := page_index - _count_pages(_sticker_entries.size(), 24) if element_page else page_index
	var shown := entries.slice(page * page_size, (page + 1) * page_size)
	for i: int in shown.size():
		var at: Vector2
		if element_page:
			at = Vector2(ELEMENT_COLUMNS[i / 4], ELEMENT_ROWS[i % 4])
		else:
			var side := i / 12
			var cell := i % 12
			at = Vector2(STICKER_COLUMNS[side * 2 + cell % 2], STICKER_TOP + (cell / 2) * STICKER_ROW_STEP)
		_draw_sticker(shown[i], at, element_page)
	var categories := ["emblem", "rune"] if _section == Section.EMBLEMS else ["wound"]
	var total := 0
	var discovered := 0
	for entry: Dictionary in catalog.stickers:
		if entry.category not in categories: continue
		total += 1
		if catalog.sticker_discovered(entry, progress.profile): discovered += 1
	_progress_label.text = "%s发现 %d / %d" % [SECTIONS[_section], discovered, total]


func _draw_sticker(entry: Dictionary, at: Vector2, element: bool) -> void:
	var icon_size := 116 if element else 60 # 两类贴纸在原稿上的方形图标格
	var texture := catalog.sticker_texture(entry)
	var known := catalog.sticker_discovered(entry, progress.profile)
	if texture != null:
		var scale_factor := maxf(1.0, floorf(float(icon_size - 4) / maxf(texture.get_width(), texture.get_height())))
		var extent := texture.get_size() * scale_factor
		var icon := Art.picture(_entries, texture, Rect2(at + ((Vector2.ONE * icon_size - extent) * 0.5).floor(), extent))
		icon.name = "KnownStickerIcon" if known else "UnknownStickerIcon"
		if not known: icon.material = _silhouette
	if not known: return
	var text_size := Vector2(121, 108) if element else Vector2(153, 54) # 原稿用途框内的可读范围
	var at_text := at + (Vector2(123, 3) if element else Vector2(73, 3))
	var tile := Control.new()
	tile.position = at_text
	tile.size = text_size
	tile.clip_contents = true
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_entries.add_child(tile)
	var detail := _label(tile, catalog.sticker_text(entry), Vector2.ZERO, 12)
	detail.name = "StickerDescription"
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.max_lines_visible = 6 if element else 3
	detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	detail.size = text_size
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.add_theme_color_override("font_color", PAPER_INK)
	var hit := Control.new()
	hit.name = "StickerDetailsHit"
	hit.position = at
	hit.size = Vector2(247, 116) if element else Vector2(232, 60)
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hit.tooltip_text = "右键查看完整用途"
	hit.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			hit.accept_event()
			inspect_sticker.call_deferred(entry))
	_entries.add_child(hit)


func dismiss_top() -> bool:
	return _close_pack() or close_inspection()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _cover.animating or is_instance_valid(_inspection) or is_instance_valid(_derived_preview) or _pack_popup.visible: return
	if not event is InputEventMouseButton or not event.pressed or event.button_index not in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: return
	if not Rect2(BOOK_POSITION, BOOK_ART.get_size()).has_point(_book.get_global_transform_with_canvas().affine_inverse() * event.position): return
	change_page(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
	get_viewport().set_input_as_handled()


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _cover.animating or is_instance_valid(_inspection) or is_instance_valid(_derived_preview): return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_PAGEUP, KEY_PAGEDOWN]:
		change_page(-1 if event.keycode == KEY_PAGEUP else 1)
		get_viewport().set_input_as_handled()


func _open_derived(source: CardData) -> void:
	var linked := catalog.derived_for(source, progress.profile)
	if linked.is_empty() or not is_instance_valid(_inspection): return
	_inspection.set_process_input(false)
	_derived_preview = ReferenceBook.new()
	_derived_preview.name = "DerivedPreview"
	_derived_preview.progress = progress
	_derived_preview.source_name = source.display_name
	_derived_preview.derived_cards = linked
	_derived_preview.z_index = 400 # 生成结果覆盖源卡检视
	_derived_preview.return_requested.connect(_close_derived)
	add_child(_derived_preview)


func _close_derived() -> void:
	if is_instance_valid(_derived_preview):
		_derived_preview.close_inspection(false)
		_derived_preview.free()
		_derived_preview = null
	if is_instance_valid(_inspection): _inspection.set_process_input(true)
	var shell := get_tree().get_first_node_in_group(&"game_display_shell")
	if shell != null: shell.get_collection_hover_surface().release_collection()


func close_inspection(animated: bool = true) -> bool:
	if is_instance_valid(_derived_preview):
		if animated:
			if not _derived_preview.close_inspection(): _close_derived()
			return true
		_close_derived()
	return super.close_inspection(animated)
func inspect_sticker(entry: Dictionary) -> void:
	if is_instance_valid(_turn_overlay): return
	if not catalog.sticker_open(entry, progress.profile) or not catalog.sticker_discovered(entry, progress.profile): return
	close_inspection(false)
	var overlay := preload("res://scripts/ui/card_inspection_overlay.gd").new()
	overlay.name = "StickerInspection"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.z_index = 200 # 贴纸详情覆盖双页
	add_child(overlay)
	_inspection = overlay
	overlay.close_requested.connect(close_inspection)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.8) # 贴纸详情蒙版浓度
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(dim)
	var panel := Panel.new()
	panel.position = Vector2(180, 110) # 贴纸详情居中位置
	panel.size = Vector2(920, 480) # 贴纸详情可读区域
	panel.add_theme_stylebox_override("panel", Style.panel(Color("182027"), Color("74634b")))
	overlay.add_child(panel)
	var image := TextureRect.new()
	image.texture = catalog.sticker_texture(entry)
	image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	image.position = Vector2(45, 70) # 大图与正文分栏
	image.scale = Vector2.ONE * 6 # 保持整数倍像素放大
	panel.add_child(image)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(260, 40) # 右侧独立滚动详情起点
	scroll.size = Vector2(610, 350) # 长效果文本可滚动
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var text := _label(scroll, catalog.sticker_text(entry), Vector2.ZERO, 24)
	text.add_theme_font_override("font", preload("res://scripts/ui/card_text_display_settings.gd").readable_font())
	text.custom_minimum_size.x = 570 # 可读字体正文换行宽度
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_button(overlay, "关闭详情", "StickerClose", Rect2(900, 610, 220, 36), close_inspection)
