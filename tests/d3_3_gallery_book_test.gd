extends "res://tests/d3_3_gallery_test.gd"

const BOOK_DIR := "/private/tmp/project-card-d3-3-complete-book"
const BOOK_PREVIEWS := "/private/tmp/project-card-gallery-visuals"

func capture_book(title: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await frames()
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(BOOK_PREVIEWS))
	var mode := "2k" if "2k" in OS.get_cmdline_user_args() else "720p"
	root.get_texture().get_image().save_png(BOOK_PREVIEWS.path_join(title + "_" + mode + ".png"))

func click(target: Control, mouse_button: int = MOUSE_BUTTON_LEFT) -> void:
	await super.click(target, mouse_button)
	await wait_turn()


func key(code: Key, viewport: Viewport = root) -> void:
	await super.key(code, viewport)
	await wait_turn()


func wait_turn() -> void:
	if is_instance_valid(shell._gallery_panel) and is_instance_valid(shell._gallery_panel._page_tween):
		await shell._gallery_panel._page_tween.finished
		await process_frame


func rarity_press(button: TextureButton, selected: bool) -> void:
	var light := button.get_node("Light") as TextureRect
	var from_alpha := 0.0 if selected else 1.0
	var at: Vector2 = shell.render_container.get_global_transform_with_canvas() * button.get_global_rect().get_center()
	await motion(button.get_global_rect().get_center())
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event, true)
	await create_timer(0.20).timeout
	check(light.modulate.a == from_alpha and button.button_pressed != selected, "按住品级筛选时保留旧亮度和旧选中状态")
	event = event.duplicate()
	event.pressed = false
	root.push_input(event, true)
	check(light.modulate.a == from_alpha and button.button_pressed == selected, "松手才提交筛选，亮度仍从旧值起步")
	var overlay: Control = shell._gallery_panel._turn_overlay
	var curl := overlay.get_node_or_null("MovingPage") as CollectionPageCurl if overlay != null else null
	check(curl != null and curl._leaf_count == CollectionPageCurl.SECTION_LEAVES, "切换或取消稀有度触发三张卷页")
	await create_timer(0.07).timeout
	check(light.modulate.a > 0.0 and light.modulate.a < 1.0, "亮起或熄灭期间经过中间透明度")
	await create_timer(0.16).timeout
	check(light.modulate.a == 1.0 - from_alpha, "品级筛选渐变到所选端点")
	await wait_turn()


func choose_pack(gallery: Control, id: StringName) -> void:
	await motion(gallery._pack_button.get_global_rect().get_center())
	await click(gallery._pack_button)
	await create_timer(0.20).timeout
	check(gallery._pack_popup.visible and gallery._pack_popup.position.y < gallery._pack_button.position.y, "卡包列表从按钮上方弹出")
	var row: Button = gallery._pack_choices[gallery._pack_ids.find(id)]
	await click(row)
	check(gallery._pack == id and not gallery._pack_popup.visible, "点击条目后单选卡包并收起列表")


func choose_type(gallery: Control, type: int) -> void:
	await click(gallery.find_child("GalleryType%d" % type, true, false))


func query(gallery: Control, text: String) -> void:
	await click(gallery._search)
	gallery._search.clear()
	for character: String in text:
		for pressed: bool in [true, false]:
			var event := InputEventKey.new()
			event.unicode = character.unicode_at(0)
			event.pressed = pressed
			root.push_input(event, true)
			await process_frame
	await frames()
	check(gallery._search.text == text, "真实键盘输入搜索文字")

func richer_fixture(catalog: RefCounted) -> ProfileProgress:
	var progress := fixture(catalog)
	# 仅配置隔离测试档的开放范围，不把它冒充D3-4解锁流程。
	progress.profile.unlocks.packs = ["ash_ledger", "ironwall_inscription", "silvermoon_chapter", "twisted_vein", "labyrinth"]
	check(progress.start_run(), "收藏册大目录夹具继续真实新局")
	var collection := OwnedCardCollection.new()
	var cards: Array[OwnedCard] = []
	var choices: Array = []
	for id: String in ["musketeer", "militia", "recycling_robot", "silvermoon_priest", "crystal_shell_beetle"]:
		var owned := collection.create_card(load("res://resources/cards/" + id + ".tres"))
		owned.acquisition_source = {"kind": "pack", "name": CardPackRegistry.get_display_name(owned.card_data.pack_id)}
		owned.recruited_by = "ioann_warden"
		owned.lifetime_stats = {"damage_dealt": 245.5, "battles": 11}
		cards.append(owned)
		progress.note_discovery("cards", id)
		choices.append({"candidate_id": String(owned.instance_id), "slot": 0})
	for action: int in [CardData.ActionType.MAGIC, CardData.ActionType.HEAL]:
		var owned := collection.create_card(load("res://resources/cards/fireman.tres"))
		owned.set_acquired_action_type(action)
		cards.append(owned)
		choices.append({"candidate_id": String(owned.instance_id), "slot": 0 if action == CardData.ActionType.MAGIC else 1})
	progress.note_discovery("cards", "fireman")
	check(progress.finish_run(cards, [], 20, "abandoned", 3, [], 2) and progress.show_selection() and progress.set_selection(choices) and progress.show_preview() and progress.confirm_collection(), "后续页及其他卡包的真实实例经正式流程入藏")
	return progress

func wait_gallery() -> Control:
	await frames()
	while shell.screen_transition.busy: await process_frame
	await frames()
	return shell._gallery_panel

func _run() -> void:
	create_timer(180).timeout.connect(func(): push_error("完整收藏册验证超时"); quit(1))
	DirAccess.make_dir_recursive_absolute(BOOK_DIR)
	root.size = Vector2i(1280, 720)
	root.gui_embed_subwindows = true
	var catalog := Catalog.new()
	var fresh := ProfileProgress.new()
	check(catalog.unlocked_packs(fresh.profile) == [&"ash_ledger"], "新档分类只出现灰烬，未开放分类没有菜单占位")
	check(catalog.count_total() > catalog.visible_cards(fresh.profile, &"ash_ledger").size() and catalog.count_discovered(fresh.profile) == 0, "全册分母包含锁包中的正式可入藏定义")
	var humans := catalog.filtered_cards(fresh.profile, &"ash_ledger", CardData.RaceType.HUMAN)
	check(not humans.is_empty() and humans.all(func(card: CardData): return card.card_type == CardData.CardType.MINION and card.race_type == CardData.RaceType.HUMAN), "种族筛选只包含适用随从，不读取非随从的默认种族")
	check(catalog.filtered_cards(fresh.profile, &"ash_ledger", CardData.RaceType.HUMAN, CardData.CardType.EQUIPMENT).is_empty(), "互斥种族和类型条件不会泄漏或混入物品")
	check(catalog.filtered_cards(fresh.profile, &"ash_ledger", -1, -1, "火枪手").is_empty(), "未知卡名搜索不揭晓隐藏卡")
	check(catalog.filtered_cards(fresh.profile, &"ash_ledger", -1, -1, "乡邻").is_empty(), "未知效果搜索不揭晓隐藏卡")
	shell = SHELL.instantiate()
	shell.run_slots.directory = BOOK_DIR
	for index: int in 3: shell.run_slots.delete_slot(index)
	var progress := richer_fixture(catalog)
	save_fixture(0, progress)
	save_fixture(1, ProfileProgress.new())
	var empty := ProfileProgress.new()
	empty.profile.unlocks.packs = []
	save_fixture(2, empty)
	var other1 := FileAccess.get_file_as_string(shell.run_slots.get_slot_path(1))
	var other2 := FileAccess.get_file_as_string(shell.run_slots.get_slot_path(2))
	root.add_child(shell)
	shell.apply_display_mode(shell.DisplayMode.WINDOW_2K if "2k" in OS.get_cmdline_user_args() else shell.DisplayMode.WINDOW_720P)
	await frames()
	check(await shell.start_slot(0), "真实存档路由进入大目录档")
	var before: Dictionary = shell.slot_progress.capture_state()
	var disk := FileAccess.get_file_as_string(shell.run_slots.get_slot_path(0))
	await open_gallery_from_hub()
	var gallery = await wait_gallery()
	check(gallery._pack_ids.size() == 6 and gallery._pack == &"" and gallery.filtered_cards == catalog.visible_cards(progress.profile, &""), "默认全部卡包，五种已开卡包与全部选项在菜单内")
	await choose_pack(gallery, &"ash_ledger")
	check(gallery.page_count() == 5 and gallery.page_index == 0 and gallery._previous.disabled and not gallery._next.disabled, "30种灰烬卡分为五张双页，首尾按钮状态准确")
	var cards_tab: Button = gallery._section_buttons[0]
	check(gallery._section_buttons.size() == 3 and gallery._section_buttons.all(func(tab: Button): return tab.position.x > 640)
		and cards_tab.z_index > gallery._paper.z_index, "初始只显示右侧三枚书签，卡牌签压住右页")
	check(gallery._progress_label.text.contains("/ %d" % catalog.count_total()), "全册发现进度不因分页或卡包切换改变")
	for control: Control in [gallery._pack_button, gallery._search, gallery._previous, gallery._next, gallery._page_label]:
		check(Rect2(Vector2.ZERO, Vector2(1280, 720)).encloses(control.get_global_rect()), "新浏览控件处于720p逻辑画布：" + String(control.name))
	var native_action_sizes := [Vector2(25, 25), Vector2(25, 25), Vector2(25, 25), Vector2(25, 28), Vector2(24, 25)]
	for index: int in native_action_sizes.size():
		var tab: TextureButton = gallery._action_buttons[index]
		var icon := tab.get_node("ActionIcon") as TextureRect
		check((tab.texture_normal as AtlasTexture).atlas == gallery.FILTER_ART, "行动签以新版原稿的底板和坐标显示")
		check(icon.size == native_action_sizes[index] and icon.size == icon.texture.get_size()
			and icon.stretch_mode == TextureRect.STRETCH_KEEP and icon.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
			and icon.z_index < gallery._paper.z_index,
			"行动图标%d保留原生尺寸，由书页遮住下缘" % (index + 1))
	await motion(Vector2(40, 110))
	await capture_book("01_complete_book")
	var first: CardView = gallery.views[String(gallery.shown_cards[0].id) + ":1"]
	var first_definition: CardView = gallery.views[String(gallery.shown_cards[0].id) + ":base"]
	var pocket := gallery._pocket_sheets[0].material as ShaderMaterial
	check(first.position.x - first_definition.position.x == 148 and float(pocket.get_shader_parameter("first_column_extra")) == 24.0,
		"图鉴与收藏首列间距按新稿调整，塑料卡袋对齐新间距")
	await motion(first.get_global_rect().position + first.card_size * Vector2(0.8, 0.25))
	await create_timer(0.25).timeout
	var hover = shell.get_collection_hover_surface()
	check(first._external_lift == gallery.POCKET_HOVER_LIFT and not hover.visible, "翻页前悬停沿袋口抽出卡牌")
	await super.click(gallery._page_edges[1])
	var curl := gallery._turn_overlay.get_node("MovingPage") as CollectionPageCurl
	check(curl._leaf_count == 1 and curl._direction == 1 and not gallery._paper.visible, "点击右侧纸边，复用卷页控件绘制单张活动纸面")
	check(curl.z_index == CollectionPageCurl.MOVING_Z and curl.z_index > first.stats_row.z_index, "卷页绘制在静止纸面里的卡框、数字之上")
	check(curl._edge_attachments.has(0) and not cards_tab.visible, "卡牌签随右页卷动，原位不留副本")
	check(curl._reflection_faces.get_child_count() == 2 and curl._reflection_faces.size == curl._faces.size,
		"正反两面塑料反光遮罩都与卷页纹理对齐")
	var front_coating: ShaderMaterial = curl._faces.find_child("GalleryPocketSheet1", true, false).material
	check(front_coating.get_shader_parameter("sweep_visibility") == 0.0, "活动页的底图没有烘入平铺扫光")
	var sweep_phase: float = gallery._pocket_sweep_time
	await process_frame
	check(is_equal_approx(gallery._pocket_sweep_time, sweep_phase), "翻页时暂停平铺扫光相位")
	await capture_book("10_edge_turn")
	await wait_turn()
	await create_timer(0.20).timeout
	check(gallery._pocket_sweep_visibility >= 0.99 and not is_equal_approx(gallery._pocket_sweep_time, sweep_phase),
		"落平后自动扫光继续移动并淡入")
	check(cards_tab.visible and cards_tab.position.x < 108 and cards_tab.z_index < gallery._paper.z_index, "翻过卡牌首页后同一枚签落在左页后方")
	await capture_book("13_bookmark_left")
	check(gallery.page_index == 1 and not is_instance_valid(first) and not hover.visible, "翻页释放旧卡和共享悬停，不残留透视画布")
	await wheel(Vector2(640, 347))
	check(gallery.page_index == 2, "书页中间向下滚轮翻到下一张")
	await wait_turn()
	await wheel(Vector2(242, 170), false)
	check(gallery.page_index == 1, "纸面卡格上向上滚轮翻到上一张")
	await wait_turn()
	await key(KEY_PAGEDOWN)
	check(gallery.page_index == 2, "PageDown从第二张翻到第三张")
	await key(KEY_PAGEUP)
	check(gallery.page_index == 1, "PageUp返回上一张")
	await click(gallery._page_edges[0])
	check(gallery.page_index == 0 and gallery._previous.disabled and gallery._page_edges[0].disabled, "点击左侧纸边回到首张，首张不再向前翻")
	check(cards_tab.position.x > 640 and cards_tab.z_index > gallery._paper.z_index, "反翻回首页恢复右侧上层卡牌签")
	await click(gallery._next)
	await click(cards_tab)
	check(gallery.page_index == 0 and cards_tab.position.x > 640 and cards_tab.z_index > gallery._paper.z_index, "点击已翻到左侧的卡牌签返回章节首页")

	var all_ids: Dictionary = {}
	var slots_art: int = gallery._card_slots.get_instance_id()
	for pack_index: int in range(1, gallery._pack_ids.size()):
		var pack: StringName = gallery._pack_ids[pack_index]
		await choose_pack(gallery, pack)
		var expected: Array = catalog.visible_cards(shell.slot_progress.profile, pack)
		var visited: Array[String] = []
		check(gallery.page_index == 0, "切换分类回到第一页")
		for page: int in gallery.page_count():
			for card: CardData in gallery.shown_cards:
				check(card.pack_id == pack and not all_ids.has(String(card.id)), "分类分页无跨包混排或重复：" + String(card.id))
				all_ids[String(card.id)] = true
				visited.append(String(card.id))
			check(gallery.shown_cards.size() <= 6 and gallery._entries.get_child_count() <= 24 and gallery.views.size() <= 24, "只绘制当前双页六种及固定三位，不创建全册渲染")
			if page + 1 < gallery.page_count(): await click(gallery._next)
		check(visited == expected.map(func(card: CardData): return String(card.id)), "完整遍历该包，保持品级降序与稳定ID次序")
		check(gallery._next.disabled and gallery.page_index + 1 == gallery.page_count(), "末页不继续翻出空页")
		if pack == &"ironwall_inscription":
			check(gallery.shown_cards.size() == 4, "34种目录末页仅四种，不补造两行卡")
			await capture_book("02_last_page")
	check(all_ids.size() == catalog.visible_cards(progress.profile, &"").size(), "已开放目录全部可达且无重复")
	check(slots_art == gallery._card_slots.get_instance_id(), "全册翻页复用双页面板和表头")

	await choose_pack(gallery, &"ash_ledger")
	await click(gallery._next)
	var rarity_button := gallery.find_child("GalleryRarity1", true, false) as TextureButton
	await rarity_press(rarity_button, true)
	check(gallery.page_index == 0 and rarity_button.button_pressed and gallery.filtered_cards.all(func(card: CardData): return card.rarity == CardData.Rarity.II), "卡牌稀有度单选并采用原稿亮态")
	await rarity_press(rarity_button, false)
	check(gallery._rarity == -1 and not rarity_button.button_pressed, "再点已选卡牌稀有度清除筛选")
	var magic_tab := gallery.find_child("GalleryAction2", true, false) as TextureButton
	var rest_y := magic_tab.position.y
	await super.click(magic_tab)
	var action_curl := gallery._turn_overlay.get_node("MovingPage") as CollectionPageCurl
	check(action_curl._leaf_count == CollectionPageCurl.SECTION_LEAVES, "行动方式筛选触发三张卷页")
	check(action_curl._reflection_faces.size * Vector2i(2, 1) == action_curl._faces.size,
		"连翻三张纸时只合成有反光的首尾两面，空白页不分配遮罩")
	check(is_instance_valid(gallery._action_tween) and magic_tab.get_meta("tab_overshoot_target_y") < rest_y - 8, "选中行动方式沿用局内抽出及越位回弹")
	await gallery._action_tween.finished
	await wait_turn()
	check(magic_tab.position.y == rest_y - 8 and magic_tab.get_node("ActionIcon").size == Vector2(25, 25), "选中行动标签时按局内间距上提且图标保持原生像素")
	check(gallery.page_index == 0 and gallery._type == CardData.CardType.MINION and gallery.filtered_cards.all(func(card: CardData): return card.supports_action(CardData.ActionType.MAGIC)), "行动筛选按卡种的原生候选方式命中，同时选中随从")
	await query(gallery, "伙夫")
	var magic_slot: CardView = gallery.views.get("fireman:1")
	var healing_slot: CardView = gallery.views.get("fireman:2")
	check(magic_slot != null and healing_slot != null and magic_slot.modulate == Color.WHITE and healing_slot.modulate == gallery.MUTED_CARD and magic_slot.position.x < healing_slot.position.x, "不同实际行动实例保持原收藏位，仅未匹配位压暗")
	var base: CardView = gallery.views["fireman:base"]
	var icon := base.action_icon.texture
	await create_timer(Unknown.ACTION_SECONDS + Unknown.ACTION_FADE_SECONDS + 0.08).timeout
	check(base.action_icon.texture != icon, "基础图鉴行动图标淡入淡出轮换")
	await query(gallery, "")
	var equipment_tab := gallery.find_child("GalleryType%d" % CardData.CardType.EQUIPMENT, true, false) as TextureButton
	await super.click(equipment_tab)
	check(is_instance_valid(gallery._type_tween) and is_instance_valid(gallery._action_tween), "换卡种时新类型抽出，旧行动签缩回")
	await wait_turn()
	check(magic_tab.position.y == rest_y and equipment_tab.position.y == gallery.TYPE_TAB_REST_Y - 8, "行动与类型标签回弹结束后准确对齐")
	check(gallery._action == -1 and gallery.filtered_cards.all(func(card: CardData): return card.card_type == CardData.CardType.EQUIPMENT), "切到物品类型回到第一页并清空随从行动条件")
	await capture_book("04_equipment_filter")
	await choose_pack(gallery, &"ironwall_inscription")
	check(gallery._type == CardData.CardType.EQUIPMENT and gallery.filtered_cards.all(func(card: CardData): return card.pack_id == &"ironwall_inscription" and card.card_type == CardData.CardType.EQUIPMENT), "单选卡包时保留卡牌类型筛选")
	await choose_type(gallery, CardData.CardType.EQUIPMENT)
	await choose_pack(gallery, &"ash_ledger")
	await query(gallery, "火枪手")
	check(gallery.filtered_cards.size() == 1 and gallery.shown_cards[0].id == &"musketeer" and gallery.views.has("musketeer:1"), "已发现卡名搜索找到基础图鉴及同排真实实例")
	await capture_book("05_search")
	var inspected: CardView = gallery.views["musketeer:1"]
	await motion(inspected.get_global_rect().get_center())
	check(gallery._pocket_hover == inspected and not hover.visible, "右键之前使用书页内的平移悬停")
	await click(inspected, MOUSE_BUTTON_RIGHT)
	await wait_inspection_opened(gallery)
	var inspection := gallery._inspection as Control
	check(is_instance_valid(inspection) and text_rows(inspection.find_child("CardDetails", true, false)).contains("245.5"), "筛选后右键检视仍读取该实例完整战绩")
	hover.setup_collection(inspected, true)
	await motion(inspected.get_global_rect().get_center())
	check(not hover.visible and hover.source == null, "检视中后台卡位无法重新激活窗口上的1倍悬停")
	await capture_book("12_inspection_no_hover")
	var page_before: int = gallery.page_index
	await key(KEY_PAGEDOWN)
	check(gallery.page_index == page_before and is_instance_valid(gallery._inspection), "检视期间PageDown不翻动后方收藏册")
	await key(KEY_ESCAPE)
	await wait_inspection_closed(gallery)
	await motion(inspected.get_global_rect().get_center())
	check(gallery._pocket_hover == inspected and not hover.visible, "插回大卡后原卡恢复平移悬停")
	await query(gallery, "")
	await query(gallery, "乡邻")
	check(not gallery.filtered_cards.is_empty() and gallery.filtered_cards.all(func(card: CardData): return catalog.discovered(card, shell.slot_progress.profile)), "效果搜索只检查已发现定义，未知卡不因效果命中出现")
	await query(gallery, "")
	var unknown: CardData
	for card: CardData in gallery.filtered_cards:
		if not catalog.discovered(card, shell.slot_progress.profile): unknown = card; break
	await query(gallery, unknown.display_name)
	check(gallery.shown_cards.is_empty(), "输入未知卡的精确名称仍不能找到其隐藏占位")
	await query(gallery, "")
	await click(gallery._next)
	await click(gallery._next)
	await click(gallery.find_child("GalleryReturnButton", true, false))
	await wait_gallery()
	check(not is_instance_valid(shell._gallery_panel) and shell._slot_progress_panel.visible and not hover.visible, "从后续页返回大厅释放页面与悬停")
	check(shell.slot_progress.capture_state() == before and FileAccess.get_file_as_string(shell.run_slots.get_slot_path(0)) == disk, "全目录、筛选、搜索、检视与翻页前后内存和磁盘字节一致")
	check(FileAccess.get_file_as_string(shell.run_slots.get_slot_path(1)) == other1 and FileAccess.get_file_as_string(shell.run_slots.get_slot_path(2)) == other2, "浏览大目录不写其他两档")

	shell.return_to_start_menu()
	await frames()
	check(await shell.start_slot(1), "切换新档")
	await open_gallery_from_hub()
	gallery = await wait_gallery()
	check(gallery._pack_ids == [&"", &"ash_ledger"] and gallery.views.is_empty() and gallery.page_count() == 5, "新档只展示本档开放的完整灰烬卡包，未借用全解锁档发现")
	await capture_book("06_locked_profile")
	await query(gallery, "火枪手")
	check(gallery.shown_cards.is_empty() and gallery._progress_label.text.contains("0 / %d" % catalog.count_total()), "未知搜索为空且仍显示全册分母")
	shell._close_gallery()
	shell.return_to_start_menu()
	await frames()
	check(await shell.start_slot(2), "切换无开放卡包档")
	await open_gallery_from_hub()
	gallery = await wait_gallery()
	check(gallery._pack_ids == [&""] and gallery.shown_cards.is_empty() and gallery.page_count() == 0 and gallery._empty.visible, "没有开放卡包时列表只有全部项并显示空目录，不自动开放灰烬")
	await capture_book("07_empty_catalog")
	shell._close_gallery()
	shell.free()
	await frames()
	print("D3-3 complete book checks: %d, failures: %d" % [checks, failures])
	quit(1 if failures else 0)
