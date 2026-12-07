extends "res://tests/d3_3_gallery_test.gd"

const FEEDBACK_DIR := "/private/tmp/project-card-gallery-finish-feedback"
const PREVIEW_DIR := "/private/tmp/project-card-gallery-visuals"
const SETTINGS_SCRIPT = preload("res://scripts/ui/card_finish_settings.gd")
const SETTINGS_PATH := FEEDBACK_DIR + "/card_finish_settings.tres"
const TUNER = preload("res://scenes/tools/CardTextureTuner.tscn")

func capture_feedback(title: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await frames()
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PREVIEW_DIR))
	root.get_texture().get_image().save_png(PREVIEW_DIR.path_join(title + ".png"))

func choose_finish(tuner: Control, index: int) -> void:
	var style: int = {CardFinishPreview.Finish.FRACTURED: 5, CardFinishPreview.Finish.HOLOGRAPHIC: 3}[index]
	tuner.style_selector.select(style)
	tuner.style_selector.item_selected.emit(style)
	await frames()

func _run() -> void:
	create_timer(90).timeout.connect(func(): push_error("图鉴与碎闪反馈验证超时"); quit(1))
	DirAccess.make_dir_recursive_absolute(FEEDBACK_DIR)
	root.size = Vector2i(1280, 720)
	root.gui_embed_subwindows = true
	var project_settings := FileAccess.get_file_as_bytes(SETTINGS_SCRIPT.PATH)
	var edited_card := FileAccess.get_file_as_bytes("res://resources/cards/ember_squire.tres")
	check(not project_settings.is_empty(), "读取项目当前工艺配置以核对浏览前后字节一致")
	shell = SHELL.instantiate()
	shell.run_slots.directory = FEEDBACK_DIR
	shell.run_slots.delete_slot(0)
	var progress := fixture(Catalog.new())
	save_fixture(0, progress)
	root.add_child(shell)
	shell.apply_display_mode(shell.DisplayMode.WINDOW_720P)
	await frames()
	check(await shell.start_slot(0), "从隔离存档打开真实大厅")
	await open_gallery_from_hub()
	while shell.screen_transition.busy: await process_frame
	await frames()
	var gallery = shell._gallery_panel
	var id: String = gallery.shown_cards[0].id
	var base: CardView = gallery.views[id + ":base"]
	var state: Dictionary = shell.slot_progress.capture_state()
	# 先检视没有 OwnedCard 的基础图鉴，验证放大时首次绑定普通工艺。
	await motion(base.get_global_rect().get_center())
	await motion(base.get_global_rect().position + base.card_size * Vector2(0.8, 0.25))
	await create_timer(0.3).timeout
	var hover = shell.get_collection_hover_surface()
	check(base._external_lift == gallery.POCKET_HOVER_LIFT and not hover.visible and base.get_owned_card() == null, "基础图鉴沿袋口平移，不创建拥有实例和透视悬停")
	await click(base, MOUSE_BUTTON_RIGHT)
	await wait_inspection_opened(gallery)
	var surface: InspectionCardSurface = gallery._inspection.get_node("CollectionInspectionSurface")
	check(surface.effect.get_shader_parameter("use_flash") == false and surface.effect.get_shader_parameter("use_fractured") == false, "首次放大基础图鉴关闭卡面扫光与碎闪")
	check(surface.card._finish_controller.surface_finish == CardAppearance.Surface.PLAIN and surface.card._finish_controller.art_finish == CardAppearance.Art.PLAIN, "基础图鉴材质明确重置为普通卡面和普通卡图")
	for material: ShaderMaterial in surface.card._finish_controller._badge_materials.values(): check(material.get_shader_parameter("relief_enabled") == false, "普通基础卡没有图标浮雕光泽")
	if DisplayServer.get_name() != "headless":
		gallery.set_process(false)
		surface.set_process(false)
		surface.set_pointer_force(Vector2(0.7, -0.4))
		await RenderingServer.frame_post_draw
		var plain: Image = surface.viewport.get_texture().get_image()
		# 同一张合成纹理交给相同投影，故意开启旧金光作为GPU反例。
		var shader: ShaderMaterial = surface.effect
		shader.set_shader_parameter("use_flash", true)
		await capture_feedback("01_old_flash_counterexample")
		var old: Image = root.get_texture().get_image()
		shader.set_shader_parameter("use_flash", false)
		await capture_feedback("02_plain_base_fixed")
		var fixed: Image = root.get_texture().get_image()
		check(old.get_data() != fixed.get_data() and plain.get_data() == surface.viewport.get_texture().get_image().get_data(), "真实GPU确认区别来自外层错误扫光，卡内像素内容未变")
		surface.set_process(true)
		gallery.set_process(true)
	await key(KEY_ESCAPE)
	await wait_inspection_closed(gallery)
	var gold: CardView = gallery.views[id + ":3"]
	await click(gold, MOUSE_BUTTON_RIGHT)
	await wait_inspection_opened(gallery)
	surface = gallery._inspection.get_node("CollectionInspectionSurface")
	check(surface.effect.get_shader_parameter("use_flash") == true, "真实金闪收藏检视仍保留卡面的金闪工艺")
	await key(KEY_ESCAPE)
	await wait_inspection_closed(gallery)
	await click(base, MOUSE_BUTTON_RIGHT)
	await wait_inspection_opened(gallery)
	surface = gallery._inspection.get_node("CollectionInspectionSurface")
	check(surface.effect.get_shader_parameter("use_flash") == false and surface.card.get_owned_card() == null, "特殊收藏切回4倍基础图鉴后不残留材质")
	await capture_feedback("03_plain_base_inspection")
	await key(KEY_ESCAPE)
	await wait_inspection_closed(gallery)
	check(shell.slot_progress.capture_state() == state, "检查与检视不改变发现和收藏")
	shell._close_gallery()
	shell.hide()
	var settings := SETTINGS_SCRIPT.new()
	settings.fractured_density = 32
	check(ResourceSaver.save(settings, SETTINGS_PATH) == OK, "建立原纹理32的隔离工艺文件")
	var tuner := TUNER.instantiate() as Control
	tuner.settings_path = SETTINGS_PATH
	root.add_child(tuner)
	await frames()
	var selected: int = tuner._paths.find("res://resources/cards/anvil_margaret.tres")
	tuner.card_selector.select(selected)
	tuner.card_selector.item_selected.emit(selected)
	for action: Button in [tuner.save_button, tuner.reload_button]:
		check(Rect2(Vector2.ZERO, Vector2(1280, 720)).encloses(action.get_global_rect()), "工艺保存入口在720p画布内")
		for control: Control in [tuner.style_selector, tuner.card_selector, tuner.tabs]:
			check(not action.get_global_rect().intersects(control.get_global_rect()), "全局工艺按钮不遮挡原材质／卡牌控件")
	await choose_finish(tuner, CardFinishPreview.Finish.FRACTURED)
	check(tuner.controls.fractured_density.value == 32, "调整器读取保存的工艺值，不只读取场景默认值")
	tuner.controls.fractured_density.value = 15
	check(tuner.previews[0].effect.get_shader_parameter("finish_density") == 15 and tuner.has_changes() and not tuner.save_button.disabled, "碎闪纹理15立即预览，并明确标记尚未保存")
	await choose_finish(tuner, CardFinishPreview.Finish.HOLOGRAPHIC)
	check(tuner.controls.holographic_density.value == 32, "全息和碎闪的纹理值分别保留，不互相串改")
	tuner.controls.holographic_strength.value = 0.9
	await choose_finish(tuner, CardFinishPreview.Finish.FRACTURED)
	check(tuner.controls.fractured_density.value == 15, "切换工艺后碎闪草稿仍为15")
	var latest := ResourceLoader.load(SETTINGS_PATH, "", ResourceLoader.CACHE_MODE_IGNORE)
	latest.embossed_density = 47
	check(ResourceSaver.save(latest, SETTINGS_PATH) == OK, "另一个工艺的磁盘修改作为真实合并检查")
	await click(tuner.save_button)
	var saved := ResourceLoader.load(SETTINGS_PATH, "", ResourceLoader.CACHE_MODE_IGNORE)
	check(saved.fractured_density == 15 and is_equal_approx(saved.holographic_strength, 0.9) and saved.embossed_density == 47, "真实保存按钮写入改动工艺，同时保留其他工艺的磁盘值")
	check(not tuner.has_changes() and tuner.status_label.text.contains("全体卡牌"), "保存成功才清除工艺脏标记并提示成功")
	await capture_feedback("04_fractured_saved")
	tuner.controls.fractured_density.value = 23
	await click(tuner.reload_button)
	check(tuner.controls.fractured_density.value == 15 and not tuner.has_changes(), "重载工艺配置放弃未保存的23，恢复真实磁盘15")
	tuner.free()
	tuner = TUNER.instantiate() as Control
	tuner.settings_path = SETTINGS_PATH
	root.add_child(tuner)
	await frames()
	await choose_finish(tuner, CardFinishPreview.Finish.FRACTURED)
	check(tuner.controls.fractured_density.value == 15, "重新创建开发工具仍读回15")
	# 真实OwnedCard不经过调整器，直接检查正式CardView→InspectionCardSurface链路。
	var owned := OwnedCardCollection.new().create_card(load("res://resources/cards/militia.tres"))
	owned.surface_finish = CardAppearance.Surface.FRACTURED
	owned.art_finish = CardAppearance.Art.HOLOGRAPHIC
	var view := (load("res://scenes/ui/CardView.tscn") as PackedScene).instantiate() as CardView
	view.set_snapshot_mode(true)
	view.set_card_data(owned.card_data)
	view.set_owned_card(owned)
	root.add_child(view)
	var actual := InspectionCardSurface.new()
	root.add_child(actual)
	actual.setup(view, Callable(), Callable())
	check(actual.effect.get_shader_parameter("use_fractured") == true and actual.effect.get_shader_parameter("finish_density") == 15, "实际碎闪卡读取项目全局纹理15")
	check(view._finish_controller._art_material.get_shader_parameter("texture_density") == 32, "碎闪与全息组合时，两维纹理密度互不覆盖")
	actual.free()
	tuner.free()
	check(FileAccess.get_file_as_bytes(SETTINGS_SCRIPT.PATH) == project_settings and FileAccess.get_file_as_bytes("res://resources/cards/ember_squire.tres") == edited_card, "所有保存测试隔离，项目设置与用户原有余烬侍从改动未被测试改写")
	shell.free()
	await frames()
	print("Gallery finish feedback checks: %d, failures: %d" % [checks, failures])
	quit(1 if failures else 0)
