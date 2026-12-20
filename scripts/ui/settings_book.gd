extends "res://scripts/ui/game_settings_panel.gd"

enum Chapter { VIDEO, AUDIO, CONTROLS, FEATURES, TOOLS }

const Art = preload("res://scripts/ui/arcade_monitor.gd")
const BookCoverTransition = preload("res://scripts/ui/book_cover_transition.gd")
const SPREAD = preload("res://assets/ui/settings_book/spread.png")
const PAGES = preload("res://assets/ui/settings_book/pages.png")
const TAB_ART = preload("res://assets/ui/settings_book/tabs.png")
const OPTION_PAPER = preload("res://assets/ui/settings_book/option_paper.png")
const CHAPTERS := ["视频设置", "音频设置", "操作设置", "游戏功能设置", "开发者工具"]
const PAGE_SIZE := Vector2(400, 512) # 单张活动纸面的原生尺寸
const PAGE_ORIGIN := BookCoverTransition.CENTER - PAGE_SIZE * Vector2(1.0, 0.5) # 左页左上角
const TAB_OVERLAP := 20 # 新原稿书签藏在右页边缘下的像素宽度
const TAB_TOP := PAGE_ORIGIN.y + 20 # 第一枚书签距纸页顶边的距离
const TAB_LABEL_MARGIN := 2 # 书签文字与右侧像素边框的最小距离
const TAB_REST_Z := 1 # 普通书签在书封之前、纸面之后
const PAPER_Z := 2 # 首层静止纸面与翻页底层
const TAB_ACTIVE_Z := 3 # 当前章的书签盖住静止纸面，活动纸张仍可以遮住它
const TAB_ACTIVE_COLOR := Color(1.24, 1.21, 1.16) # 当前章书签的亮度
const TAB_RECTS := [
	Rect2(0, 0, 103, 32), Rect2(0, 46, 87, 32), Rect2(0, 91, 98, 32),
	Rect2(0, 137, 87, 32), Rect2(0, 182, 113, 32), Rect2(0, 227, 105, 32),
] # 六枚原稿书签的像素范围
const COLUMN_WIDTH := 332 # 每页内容宽度，与原稿纸片宽度一致
const LEFT_COLUMN := PAGE_ORIGIN + Vector2(44, 57) # 保留撕边纸片在页内的位置
const RIGHT_COLUMN := Vector2(BookCoverTransition.CANVAS.x - LEFT_COLUMN.x - COLUMN_WIDTH, LEFT_COLUMN.y) # 两栏距书脊等宽
const ROW_HEIGHT := 52 # 设置项目背景的最小高度，足够容纳纸片上下撕边
const ROW_GAP := 12 # 同一页内设置项目的间距
const FOOTER_Y := PAGE_ORIGIN.y + PAGE_SIZE.y - ROW_HEIGHT - 14 # 页脚纸片下沿留白
const DIM_ALPHA := 0.48 # 打开书时的大厅压暗程度，沿用原稿暗幕透明度
const INK := Color("382319") # 书上的文字颜色

var _pages: Array[Control] = []
var _tabs: Array[TextureButton] = []
var _tab_fronts: Array[Texture2D] = []
var _tab_backs: Array[Texture2D] = []
var _paper_textures: Array[Texture2D] = []
var _cover: BookCoverTransition
var _book: Control
var _paper: Control
var _footer: Control
var _turn_overlay: Control
var _page_tween: Tween
var _chapter := Chapter.VIDEO


func _build_layout() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_force_pass_scroll_events = false
	theme = _make_paper_theme()
	_cover = BookCoverTransition.new()
	add_child(_cover)
	_cover.setup(SPREAD.get_size(), Rect2(PAGE_ORIGIN, PAGE_SIZE), DIM_ALPHA, true)
	_book = _cover.spread
	_build_tabs()
	_paper = Control.new()
	_paper.z_index = PAPER_Z
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_book.add_child(_paper)
	for side: int in 2:
		var offset := Vector2(side * PAGE_SIZE.x, 0)
		var face := _atlas_region(PAGES, Rect2(offset, PAGE_SIZE))
		_paper_textures.append(face)
		Art.picture(_paper, face, Rect2(PAGE_ORIGIN + offset, PAGE_SIZE))
	for index: int in CHAPTERS.size():
		_build_chapter(index)
	_footer = Control.new()
	_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.add_child(_footer)
	var status_paper := _paper_panel(_footer)
	status_paper.position = Vector2(LEFT_COLUMN.x, FOOTER_Y)
	status_paper.size.x = COLUMN_WIDTH
	status_paper.set_meta("book_scrap", true)
	_build_status(status_paper)
	var back := Style.button(_footer, "返回", "SettingsBackButton", closed.emit)
	back.custom_minimum_size = Vector2(144, ROW_HEIGHT) # 返回按钮宽度，保留完整纸边
	back.position = Vector2(RIGHT_COLUMN.x + COLUMN_WIDTH - back.custom_minimum_size.x, FOOTER_Y)
	back.size = back.custom_minimum_size
	back.set_meta("book_scrap", true)
	for option: OptionButton in [display_option, name_font_option]:
		var popup := option.get_popup()
		popup.visibility_changed.connect(_cover.occlude_scraps.bind(popup))
	reset_chapter()


func _build_tabs() -> void:
	var tab_art := TAB_ART.get_image()
	for index: int in TAB_RECTS.size():
		var region: Rect2 = TAB_RECTS[index]
		var bounds := _tab_bounds(index, true)
		var texture := _atlas_region(TAB_ART, region)
		if index == CHAPTERS.size():
			var blank := Art.picture(_book, texture, bounds)
			blank.name = "ReservedSettingsTab"
			blank.z_index = TAB_REST_Z
			break
		var tab := TextureButton.new()
		tab.name = "SettingsBookTab%d" % index
		_tab_fronts.append(texture)
		var back := tab_art.get_region(Rect2i(region))
		back.flip_x()
		_tab_backs.append(ImageTexture.create_from_image(back))
		tab.tooltip_text = CHAPTERS[index]
		tab.toggle_mode = true
		tab.size = bounds.size
		tab.pressed.connect(_select_chapter.bind(index))
		_book.add_child(tab)
		_tabs.append(tab)
		var label := Label.new()
		label.name = "Caption"
		label.text = CHAPTERS[index]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 10 if index == Chapter.FEATURES else 13) # 六字书签适应原稿露在纸外的宽度
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tab.add_child(label)
		label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		label.add_theme_color_override("font_outline_color", Color("e4bd91")) # 焦点文字描边使用亮纸色
		tab.focus_entered.connect(label.add_theme_constant_override.bind("outline_size", 2)) # 书签焦点的描边宽度
		tab.focus_exited.connect(label.remove_theme_constant_override.bind("outline_size"))


func _tab_bounds(index: int, on_right: bool) -> Rect2:
	var region: Rect2 = TAB_RECTS[index]
	var x := PAGE_ORIGIN.x + PAGE_SIZE.x * 2 - TAB_OVERLAP if on_right else PAGE_ORIGIN.x - region.size.x + TAB_OVERLAP
	return Rect2(Vector2(x, TAB_TOP + region.position.y), region.size)


func _atlas_region(texture: Texture2D, region: Rect2) -> AtlasTexture:
	var result := AtlasTexture.new()
	result.atlas = texture
	result.region = region
	return result


func _build_chapter(index: int) -> void:
	var page := Control.new()
	page.name = "SettingsBookPage%d" % index
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.add_child(page)
	_pages.append(page)
	var title := Label.new()
	title.text = CHAPTERS[index]
	title.position = LEFT_COLUMN - Vector2(0, 42) # 章节标题位于第一项设置的上方
	title.add_theme_font_size_override("font_size", 23) # 双页章节标题的字号
	page.add_child(title)
	var left := _column(page, LEFT_COLUMN)
	var right := _column(page, RIGHT_COLUMN)
	match index:
		Chapter.VIDEO:
			_build_display_options(left)
			_build_crt_toggle(right)
			var row := HBoxContainer.new()
			_paper_panel(right).add_child(row)
			var strength := Label.new()
			strength.text = "CRT 强度"
			row.add_child(strength)
			_build_crt_strength(row)
		Chapter.AUDIO:
			_build_volume(_paper_panel(left), "主音量")
			volume_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		Chapter.CONTROLS:
			_build_key_hints(_paper_panel(left), "\n")
		Chapter.FEATURES:
			_build_name_font(left)
		Chapter.TOOLS:
			var rows_per_page := ceili(ToolCatalog.ENTRIES.size() / 2.0)
			for tool_index: int in ToolCatalog.ENTRIES.size():
				_build_tool_button(left if tool_index < rows_per_page else right, ToolCatalog.ENTRIES[tool_index])
	for column: VBoxContainer in [left, right]:
		for control: Control in column.get_children():
			control.custom_minimum_size.y = ROW_HEIGHT
			control.set_meta("book_scrap", true)


func _column(parent: Control, origin: Vector2) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.position = origin
	column.size.x = COLUMN_WIDTH
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", ROW_GAP)
	parent.add_child(column)
	return column


func _paper_panel(parent: Control) -> PanelContainer:
	var paper := PanelContainer.new()
	paper.custom_minimum_size.y = ROW_HEIGHT
	parent.add_child(paper)
	return paper


func _make_paper_theme() -> Theme:
	var book_theme := Style.make_book_theme()
	var paper := StyleBoxTexture.new()
	paper.texture = OPTION_PAPER
	# 固定四边像素。原稿平直段只保留一列和一行，由 Godot 按控件尺寸平铺。
	paper.set_texture_margin(SIDE_LEFT, 116)
	paper.set_texture_margin(SIDE_TOP, 44)
	paper.set_texture_margin(SIDE_RIGHT, 5)
	paper.set_texture_margin(SIDE_BOTTOM, 4)
	paper.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	paper.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	paper.set_content_margin_all(12) # 文字和控件与撕边的安全距离
	paper.content_margin_top = 8 # 文字盒上方的留白
	paper.content_margin_bottom = 8 # 文字盒下方的留白
	var hover := paper.duplicate() as StyleBoxTexture
	hover.modulate_color = Color(1.10, 1.08, 1.06) # 选项可操作时的悬停亮度
	var pressed := paper.duplicate() as StyleBoxTexture
	pressed.modulate_color = Color(0.93, 0.88, 0.82) # 按下时的纸面颜色
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = INK
	focus.set_border_width_all(1) # 键盘焦点边框的像素厚度
	focus.set_expand_margin_all(-4) # 焦点边框缩进纸片边缘
	book_theme.set_stylebox("panel", "PanelContainer", paper)
	book_theme.set_stylebox("panel", "PopupMenu", paper)
	book_theme.set_color("font_color", "PopupMenu", INK)
	book_theme.set_color("font_hover_color", "PopupMenu", INK)
	book_theme.set_stylebox("hover", "PopupMenu", Style.panel(Color("e4bd91"), Color("e4bd91")))
	for kind: String in ["Button", "OptionButton", "CheckButton"]:
		book_theme.set_stylebox("normal", kind, paper)
		book_theme.set_stylebox("hover", kind, hover)
		book_theme.set_stylebox("pressed", kind, pressed)
		book_theme.set_stylebox("hover_pressed", kind, hover)
		book_theme.set_stylebox("disabled", kind, pressed)
		book_theme.set_stylebox("focus", kind, focus)
		book_theme.set_color("font_hover_pressed_color", kind, INK)
	return book_theme


func reset_chapter() -> void:
	if is_instance_valid(_page_tween): _page_tween.kill()
	_chapter = Chapter.VIDEO
	_finish_chapter_turn()


func animate_book(opening: bool) -> void:
	if not opening and is_instance_valid(_page_tween):
		_page_tween.kill()
		_finish_chapter_turn()
	await _cover.animate(opening)


func _select_chapter(index: int) -> void:
	if _turn_overlay != null or index == _chapter:
		_tabs[index].set_pressed_no_signal(index == _chapter)
		return
	var previous := _chapter
	_chapter = index as Chapter
	var forward := index > previous
	var moving := int(forward)
	var stationary := 1 - moving
	_turn_overlay = Control.new()
	_turn_overlay.name = "SettingsPageTurn"
	_turn_overlay.z_index = PAPER_Z
	_turn_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_book.add_child(_turn_overlay)
	_turn_overlay.add_child(_turn_face(previous, stationary))
	_turn_overlay.add_child(_turn_face(index, moving))
	var curl := CollectionPageCurl.mount(
		_turn_overlay, PAGE_ORIGIN + Vector2(PAGE_SIZE.x, 0),
		_turn_face(previous, moving), _turn_face(index, stationary), forward, CollectionPageCurl.SECTION_LEAVES,
		_paper_textures[moving], _paper_textures[stationary]
	)
	_sync_bookmarks()
	var turning_tabs: Array[int] = []
	for crossed: int in range(mini(previous, index), maxi(previous, index)):
		turning_tabs.append(crossed)
		_tabs[crossed].hide()
	curl.attach_bookmarks(turning_tabs, _draw_turning_tab)
	_cover.turn_pages(curl)
	_paper.hide()
	_refresh_scraps.call_deferred()
	_page_tween = curl.animate(self, _finish_chapter_turn, CollectionPageCurl.SECTION_SECONDS)


func _turn_face(index: int, side: int) -> Control:
	var face := Control.new()
	face.position = PAGE_ORIGIN + Vector2(side * PAGE_SIZE.x, 0)
	face.size = PAGE_SIZE
	face.clip_contents = true
	face.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	face.theme = theme
	Art.picture(face, _paper_textures[side], Rect2(Vector2.ZERO, PAGE_SIZE))
	# 标题、选项列和页脚均以双页为坐标系。只复制本侧的子树，避免另一整栏复制后又被裁掉。
	for content: Control in [_pages[index], _footer]:
		for column: Control in content.get_children():
			if not face.get_rect().has_point(column.position): continue
			var snapshot := column.duplicate(0) as Control
			snapshot.position = column.position - face.position
			# 手柄会枚举可点击控件，纸面副本也必须从可选目标中排除。
			snapshot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			for control: Control in snapshot.find_children("*", "Control", true, false):
				control.mouse_filter = Control.MOUSE_FILTER_IGNORE
			face.add_child(snapshot)
	return face


func _finish_chapter_turn() -> void:
	if _turn_overlay != null:
		_book.remove_child(_turn_overlay)
		_turn_overlay.queue_free()
		_turn_overlay = null
	_page_tween = null
	for i: int in _pages.size():
		_pages[i].visible = i == _chapter
	_sync_bookmarks()
	_paper.show()
	_refresh_scraps.call_deferred()


func _refresh_scraps() -> void:
	# 容器完成排版后，读取真实选项的边界。翻页期间改用静止页和活动页的快照。
	var curl := _turn_overlay.get_node("MovingPage") as CollectionPageCurl if _turn_overlay != null else null
	_cover.mount_scraps(_turn_overlay if curl else _paper, curl, PAGES, OPTION_PAPER)


func _sync_bookmarks() -> void:
	CollectionPageCurl.stack_bookmarks(_tabs, _tabs[_chapter], TAB_REST_Z, TAB_ACTIVE_Z)
	for i: int in _tabs.size():
		var tab := _tabs[i]
		var on_right := i >= _chapter
		var bounds := _tab_bounds(i, on_right)
		tab.position = bounds.position
		tab.texture_normal = _tab_fronts[i] if on_right else _tab_backs[i]
		var hit := BitMap.new()
		hit.create(Vector2i(bounds.size))
		hit.set_bit_rect(Rect2i(TAB_OVERLAP if on_right else 0, 0, int(bounds.size.x) - TAB_OVERLAP, int(bounds.size.y)), true)
		tab.texture_click_mask = hit
		var label := tab.get_node("Caption") as Label
		label.offset_left = TAB_OVERLAP if on_right else TAB_LABEL_MARGIN
		label.offset_right = -TAB_LABEL_MARGIN if on_right else -TAB_OVERLAP
		tab.set_pressed_no_signal(i == _chapter)
		tab.self_modulate = TAB_ACTIVE_COLOR if i == _chapter else Color.WHITE
		tab.show()


func _draw_turning_tab(canvas: CanvasItem, on_right: bool, index: int) -> void:
	var bounds := _tab_bounds(index, on_right)
	var paper_edge := PAGE_ORIGIN + Vector2(PAGE_SIZE.x * 2 if on_right else 0.0, 0.0)
	var at := bounds.position - paper_edge
	var texture := _tab_fronts[index] if on_right else _tab_backs[index]
	canvas.draw_texture(texture, at, TAB_ACTIVE_COLOR if on_right and index == _chapter else Color.WHITE)
	var label := _tabs[index].get_node("Caption") as Label
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	var caption_size := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var label_left := TAB_OVERLAP if on_right else TAB_LABEL_MARGIN
	var text_x := label_left + (bounds.size.x - TAB_OVERLAP - TAB_LABEL_MARGIN - caption_size.x) * 0.5
	var text_y := (bounds.size.y - font.get_height(font_size)) * 0.5 + font.get_ascent(font_size)
	canvas.draw_string(font, at + Vector2(text_x, text_y).floor(), label.text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, label.get_theme_color("font_color"))


func close_subpage() -> bool:
	if _turn_overlay != null: return true
	if _chapter != Chapter.TOOLS: return false
	_select_chapter(Chapter.VIDEO)
	return true
