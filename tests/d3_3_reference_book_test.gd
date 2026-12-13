extends "res://tests/d3_3_gallery_book_test.gd"

const REFERENCE_DIR := "/private/tmp/project-card-reference-book"
const REFERENCE_PREVIEWS := "/private/tmp/project-card-gallery-visuals"

func capture_reference(title: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await motion(Vector2(30, 110))
	await frames()
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(REFERENCE_PREVIEWS))
	root.get_texture().get_image().save_png(REFERENCE_PREVIEWS.path_join(title + ("_2k" if "2k" in OS.get_cmdline_user_args() else "_720p") + ".png"))

func select_section(gallery: Control, index: int) -> void:
	var previous: int = gallery._section
	var tab: Button = gallery._section_buttons[index]
	await click_section(tab, gallery, index, previous)
	check(gallery._section == index, "鼠标从书签所在纸边进入章节%d" % index)


func click_section(tab: Control, gallery: Control, index: int, previous: int) -> void:
	# 调用基础用例的按键事件，并在动画结束前检查实际卷页。
	var at: Vector2 = shell.render_container.get_global_transform_with_canvas() * tab.get_global_rect().get_center()
	await motion(tab.get_global_rect().get_center())
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame
	if previous == index:
		check(not is_instance_valid(gallery._turn_overlay), "点击当前分类原地停留")
		return
	check(is_instance_valid(gallery._turn_overlay), "点击另一分类开始卷页")
	if not is_instance_valid(gallery._turn_overlay): return
	var curl := gallery._turn_overlay.get_node("MovingPage") as CollectionPageCurl
	check(curl._leaf_count == CollectionPageCurl.SECTION_LEAVES and curl._direction == (1 if index > previous else -1), "切换分类复用错开三张的卷页")
	if previous == 0 and index == 2:
		check(curl._edge_attachments.size() == 2, "从卡牌直接跳伤势时，卡牌和纹章各随一张纸翻过")
		await capture_book("14_bookmarks_skip_to_wounds")
	if index == 1: await capture_book("11_section_turn")
	await wait_turn()
	for i: int in gallery._section_buttons.size():
		var bookmark: Button = gallery._section_buttons[i]
		var above: bool = bookmark.z_index > gallery._paper.z_index
		check(above == (i == index) and (bookmark.position.x < 640) == (i < index),
			"先于当前章节的签在左页后面，仅当前签压在右页上")



func _run() -> void:
	create_timer(150).timeout.connect(func(): push_error("资源贴纸预览验证超时"); quit(1))
	root.size = Vector2i(1280, 720)
	root.gui_embed_subwindows = true
	var catalog := Catalog.new()
	var fresh := ProfileProgress.new()
	check(catalog.count_total() > 0 and catalog.resources.size() == 15 and catalog.stickers.size() == EmblemLibraryData.get_definitions().size() + EmblemLibraryData.get_wound_definitions().size(), "三个正式目录均可读取")
	check(catalog.visible_resources(fresh.profile).is_empty(), "未开放资源卡包没有占位")
	fresh.profile.unlocks.packs = ["twisted_vein"]
	check(catalog.visible_resources(fresh.profile).size() == 4, "共享的四种资源可经扭曲矿脉开放，不依赖迷宫主归属")
	check(catalog.visible_resources(fresh.profile, "金").is_empty(), "资源名称搜索不揭示未知条目")
	check(catalog.visible_stickers(fresh.profile, "emblem").is_empty() and catalog.visible_stickers(fresh.profile, "rune").is_empty(), "未开放纹章及元素贴纸不显示占位")
	check(catalog.visible_stickers(fresh.profile, "wound").size() == EmblemLibraryData.get_wound_definitions().size(), "伤势独立分区，未发现保留原图剪影")
	var poison: Dictionary = catalog.visible_stickers(fresh.profile, "wound").filter(func(entry: Dictionary): return entry.id == &"中毒Ⅰ")[0]
	fresh.profile.discoveries.stickers.poison_1 = true
	check(catalog.sticker_discovered(poison, fresh.profile), "旧英文伤势发现ID映射到正式图鉴")
	var source := load("res://resources/cards/stargazer.tres") as CardData
	check(catalog.derived_for(source, fresh.profile).is_empty(), "未开放未发现生成源不可揭示预言")
	var progress := richer_fixture(catalog)
	check(progress.start_run(), "图鉴专项夹具开启正式新局")
	for id: StringName in catalog.DERIVED_SOURCES: progress.note_discovery("cards", String(id))
	progress.note_discovery("resources", "rainbow_gold_ore")
	progress.note_discovery("resources", "gear_scrap")
	for id: String in ["火把", "混沌贴纸", "poison_1"]: progress.note_discovery("stickers", id)
	progress.commit_discoveries()
	progress.run.stage = "hub"
	var item_ids: Array[String] = []
	for entry: Dictionary in catalog.stickers:
		if entry.category != "wound": item_ids.append(String(entry.id))
	progress.profile.tasks["reference_fixture"] = {"purchased": true, "completed": false}
	check(progress.complete_task("reference_fixture", {"items": item_ids}), "使用正式任务奖励接口配置隔离档贴纸开放范围")
	for id: StringName in catalog.DERIVED_SOURCES:
		var preview_profile := progress.profile.duplicate(true)
		var pack := String(catalog.definitions[id].pack_id)
		if not preview_profile.unlocks.packs.has(pack):
			check(catalog.derived_for(catalog.definitions[id], progress.profile).is_empty(), "锁定主题不泄露衍生物")
			preview_profile.unlocks.packs.append(pack)
		var generated := catalog.derived_for(catalog.definitions[id], preview_profile)
		check(generated.size() == catalog.DERIVED_SOURCES[id].size(), "已发现生成源预览全部结果：" + String(id))
	check(not catalog.DERIVED_SOURCES.has(&"sentry_machine"), "警戒机械已取消废料遗愿，不恢复失效生成关系")
	check(catalog.visible_resources(progress.profile).size() == 11, "原五包可见11种资源，包含两种衍生资源")
	for entry: Dictionary in catalog.stickers:
		check(catalog.sticker_texture(entry) != null, "正式贴纸原图存在：" + String(entry.id))
		check(not catalog.sticker_text(entry).contains("资料状态：") and not catalog.sticker_text(entry).contains("待确认："), "玩家详情排除审阅元数据：" + String(entry.id))
	shell = SHELL.instantiate()
	shell.run_slots.directory = REFERENCE_DIR
	DirAccess.make_dir_recursive_absolute(REFERENCE_DIR)
	for index: int in 3: save_fixture(index, progress if index == 0 else ProfileProgress.new())
	root.add_child(shell)
	shell.apply_display_mode(shell.DisplayMode.WINDOW_2K if "2k" in OS.get_cmdline_user_args() else shell.DisplayMode.WINDOW_720P)
	await frames()
	check(await shell.start_slot(0), "经正式存档入口恢复资源贴纸档")
	await open_gallery_from_hub()
	var gallery = await wait_gallery()
	var before: Dictionary = shell.slot_progress.capture_state()
	var disk := FileAccess.get_file_as_string(shell.run_slots.get_slot_path(0))
	await select_section(gallery, 2)
	await capture_reference("14_bookmark_wounds")
	await select_section(gallery, 0)
	var hint: Control
	for node: Node in gallery._entries.get_children():
		if node.get_script() == Unknown:
			hint = node
			check(node.get_node("HintRarityFrame").texture != null, "未知卡使用稀有度卡框原图")
			check(node.find_children("*", "Label", true, false).is_empty(), "未知卡不泄露名称数值")
	check(hint != null, "测试页包含暗卡")
	await capture_reference("01_unknown_frames")
	await choose_type(gallery, CardData.CardType.RESOURCE)
	check(gallery.filtered_cards.size() == 11 and gallery.views.size() == 2 and gallery.page_count() == 1, "资源每行四个卡种，只有发现条目可检视")
	check(gallery._progress_label.text.contains("2 / %d" % catalog.resources.size()), "资源发现计数独立于生成源预览")
	await choose_pack(gallery, &"twisted_vein")
	check(gallery.filtered_cards.size() == 4, "选择扭曲矿脉后只显示所属的四种共享资源")
	await choose_pack(gallery, &"")
	check(gallery.filtered_cards.size() == 11, "全部卡包按资源ID去重")
	await capture_reference("02_resources")
	var resource: CardView = gallery.views["gear_scrap:base"]
	await click(resource.get_node("ReadOnlyHoverHit"), MOUSE_BUTTON_RIGHT)
	await wait_inspection_opened(gallery)
	check(is_instance_valid(gallery._inspection), "资源原生卡面右键4倍检视")
	if not is_instance_valid(gallery._inspection): quit(1); return
	await key(KEY_ESCAPE)
	await wait_inspection_closed(gallery)
	await select_section(gallery, 1)
	check(gallery._sticker_entries == catalog.visible_stickers(progress.profile, "emblem") and gallery.page_count() == 3, "普通纹章两页后接元素贴纸一页")
	check(gallery.views.is_empty(), "贴纸目录不创建拥有实例卡面")
	var silhouette := 0
	for node: Node in gallery._entries.get_children():
		if node is TextureRect and node.material is ShaderMaterial: silhouette += 1
	check(silhouette > 0 and gallery._entries.find_children("StickerDescription", "Label", false, false).is_empty(), "未发现纹章首屏沿用原图剪影及内容保密")
	await capture_reference("03_emblems")
	await click(gallery._next)
	check(gallery.page_index == 1, "普通纹章下一页可达")
	await key(KEY_PAGEUP)
	check(gallery.page_index == 0, "贴纸PageUp翻页")
	for button: TextureButton in gallery._sticker_buttons:
		var dark := button.get_node("Dark") as TextureRect
		var light := button.get_node("Light") as TextureRect
		check(dark.get_rect().get_center().distance_to(light.get_rect().get_center()) <= 0.5
			and dark.size == dark.texture.get_size() and light.size == light.texture.get_size(), "纹章亮暗态居中并保持原生尺寸")
	var sticker_filter := gallery.find_child("GalleryStickerRarity4", true, false) as TextureButton
	await rarity_press(sticker_filter, true)
	check(gallery._sticker_rarity == CardData.Rarity.V and gallery._sticker_entries.all(func(entry: Dictionary): return entry.rarity == CardData.Rarity.V) and gallery._element_entries.all(func(entry: Dictionary): return entry.rarity == CardData.Rarity.V), "第四个纹章稀有度筛选同时筛选纹章和元素贴纸")
	await rarity_press(sticker_filter, false)
	check(gallery._sticker_rarity < 0 and gallery.find_child("GalleryStickerRarity3", true, false) == null, "再次点击取消等级，四个选项无IV级")
	await click(gallery._next)
	await click(gallery._next)
	check(gallery._element_slots.visible and gallery._element_entries.size() == 7 and gallery._entries.get_children().all(func(node: Control): return node.position.x < 640), "翻完普通纹章后七种元素贴纸排在左页，右页留白")
	await capture_reference("06_runes")
	await select_section(gallery, 2)
	check(gallery._sticker_entries.size() == EmblemLibraryData.get_wound_definitions().size(), "切换伤势分区")
	await capture_reference("04_wounds")
	await query(gallery, "中毒")
	check(gallery._sticker_entries.size() == 1, "贴纸搜索仅命中已发现内容，包括旧别名")
	await click(gallery.find_child("StickerDetailsHit", true, false), MOUSE_BUTTON_RIGHT)
	await frames()
	check(is_instance_valid(gallery._inspection), "已发现贴纸显示用途并可跳到原有完整详情")
	await capture_reference("05_sticker_details")
	await key(KEY_ESCAPE)
	await frames()
	check(not is_instance_valid(gallery._inspection), "贴纸详情Esc只退一层")
	await select_section(gallery, 0)
	await choose_type(gallery, CardData.CardType.RESOURCE)
	await choose_pack(gallery, &"silvermoon_chapter")
	await query(gallery, source.display_name)
	check(gallery.shown_cards.size() == 1, "已发现生成源可搜索定位")
	var view: CardView = gallery.views["stargazer:base"]
	await click(view.get_node("ReadOnlyHoverHit"), MOUSE_BUTTON_RIGHT)
	await wait_inspection_opened(gallery)
	var related := gallery._inspection.find_child("DerivedPreviewButton", true, false) as Button
	check(related != null, "生成源4倍详情有衍生入口")
	await click(related)
	check(is_instance_valid(gallery._derived_preview) and gallery._derived_preview.views.size() == 2, "打开两种预言基础版本，不要求预言已生成")
	await capture_reference("07_derived")
	var derived: Control = gallery._derived_preview
	await click(derived.views[0].get_node("ReadOnlyHoverHit"), MOUSE_BUTTON_RIGHT)
	await create_timer(0.65).timeout
	check(is_instance_valid(derived._inspection), "衍生结果可继续4倍检视")
	await capture_reference("08_derived_inspection")
	await key(KEY_ESCAPE)
	await wait_inspection_closed(derived)
	check(is_instance_valid(gallery._derived_preview), "嵌套Esc先关结果4倍检视")
	await key(KEY_ESCAPE)
	await frames()
	check(not is_instance_valid(gallery._derived_preview) and is_instance_valid(gallery._inspection), "再次Esc回到生成源检视")
	await key(KEY_ESCAPE)
	await wait_inspection_closed(gallery)
	await query(gallery, (catalog.definitions[&"moon_tears"] as CardData).display_name)
	view = gallery.views["moon_tears:base"]
	await click(view.get_node("ReadOnlyHoverHit"), MOUSE_BUTTON_RIGHT)
	await wait_inspection_opened(gallery)
	var moon_preview := gallery._inspection.find_child("DerivedPreviewButton", true, false) as Button
	await motion(moon_preview.get_global_rect().get_center())
	await click(moon_preview)
	check(is_instance_valid(gallery._derived_preview) and gallery._derived_preview.views.size() == 1 and gallery._derived_preview.views[0].card_data.id == &"moondew", "未发现月露仍可经已发现的生成源预览")
	if not is_instance_valid(gallery._derived_preview):
		print("衍生入口命中控件：", shell.internal_viewport.gui_get_hovered_control())
		await capture_reference("09_derived_input")
		quit(1)
		return
	await capture_reference("09_derived_resource")
	await key(KEY_ESCAPE)
	await frames()
	await key(KEY_ESCAPE)
	await wait_inspection_closed(gallery)
	await choose_type(gallery, CardData.CardType.RESOURCE)
	check(gallery._progress_label.text.contains("2 / %d" % catalog.resources.size()) and not catalog.resource_discovered(catalog.definitions[&"moondew"], gallery.progress.profile), "衍生资源预览不会揭晓独立资源图鉴")
	await select_section(gallery, 0)
	check(gallery.progress.capture_state() == before and FileAccess.get_file_as_string(shell.run_slots.get_slot_path(0)) == disk, "资源贴纸衍生全部浏览前后存档状态与磁盘字节完全相同")
	await key(KEY_ESCAPE)
	while shell.screen_transition.busy: await process_frame
	check(not is_instance_valid(shell._gallery_panel), "最后Esc正常返回大厅")
	shell.free()
	await frames()
	print("D3-3 reference book checks: %d, failures: %d" % [checks, failures])
	quit(1 if failures else 0)
