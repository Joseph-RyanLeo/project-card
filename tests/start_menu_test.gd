extends SceneTree

## 四层菜单以真实显示壳、控件输入与临时存档验证。空档先到大厅，手动开启本局。
const SCENE = preload("res://scenes/StartMenu.tscn")
const DIR := "/private/tmp/project-card-four-menu-test"
const PREVIEWS := "/private/tmp/project-card-arcade-previews"
var failures := 0
var checks := 0
var shell: Control


func _initialize() -> void:
	_run.call_deferred()


func check(value: bool, message: String) -> void:
	checks += 1
	if value: print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: " + message)


func _run() -> void:
	create_timer(90).timeout.connect(func(): push_error("街机入口测试超时"); quit(1))
	DirAccess.make_dir_recursive_absolute(DIR)
	var slots := RunSlotService.new()
	slots.directory = DIR
	for index: int in 3: slots.delete_slot(index)
	for filename: String in ["run_slots.cfg", "game_preferences.cfg", "card_text_display.cfg"]:
		if FileAccess.file_exists(DIR.path_join(filename)): DirAccess.remove_absolute(DIR.path_join(filename))
	root.size = Vector2i(1280, 720)
	shell = SCENE.instantiate()
	shell.run_slots.directory = DIR
	root.add_child(shell)
	await frames()
	check(shell.main_screen == null and shell.slot_progress == null and shell.start_menu.visible, "启动只显示主菜单，不预建本局")
	check(ProjectSettings.get_setting("application/config/name") == "迷宫牌" and ProjectSettings.get_setting("application/config/name_localized").get("en") == "Maze Arcana", "项目配置统一保存迷宫牌与Maze Arcana中英文名称")
	check(shell.start_menu.get_node("GameTitle").text == "迷宫牌" and shell.start_menu.get_node("GameSubtitle").text == "Maze Arcana", "选档上方沿用项目配置显示中英文标题")
	check(shell.start_menu._machines.all(func(machine: Control): return machine.get_node("ConsoleNameplate").text == "MAZE ARCANA"), "三台主机铭牌沿用同一英文名称")
	check(ProjectSettings.get_setting("application/config/custom_user_dir_name") == "Godot/app_userdata/Project Card" and ProjectSettings.get_setting("application/config/custom_user_dir_name.linuxbsd") == "godot/app_userdata/Project Card", "改名继续使用原存档目录，兼容原存档和设置")
	var dock := shell.start_menu._slot_decorations[0].get_node("CartridgeSlots/hero") as Control
	shell.start_menu.refresh()
	check(is_instance_valid(dock) and shell.start_menu._slot_decorations[0].get_node("CartridgeSlots/hero") == dock, "重复刷新时保留未变的机身卡带插槽")
	check(not shell._gamepad_pointer.is_processing() and shell._gamepad_pointer.is_processing_input(), "未操作手柄时仅监听输入，不逐帧轮询")
	check(shell.start_menu.find_child("SlotSummary", true, false) == null, "选档顶部没有额外的状态和积分标题")
	var original_window_size := root.size
	root.size = Vector2i(1280, 800)
	await frames()
	check(shell.render_container.scale.is_equal_approx(Vector2.ONE) and shell.render_container.position.is_equal_approx(Vector2(0, 40)), "16:10窗口内选档保持等比居中")
	root.size = original_window_size
	await frames()
	check(button(shell.start_menu, "QuitButton") != null and button(shell.start_menu, "DeleteSlotButton").disabled and not shell._crt_layer.visible, "选档画面有退出入口，空档不能删除，整屏CRT关闭")
	await capture("01_slots")
	await wheel(Vector2(640, 250), MOUSE_BUTTON_WHEEL_UP)
	if is_instance_valid(shell.start_menu._motion) and shell.start_menu._motion.is_running(): await shell.start_menu._motion.finished
	check(shell.run_slots.selected_slot == 2 and slot_monitor(2).position.x == 358 and not slots.has_slot(2), "选档滚轮上滑把左侧主机移到中央")
	await wheel(Vector2(640, 250), MOUSE_BUTTON_WHEEL_DOWN)
	if is_instance_valid(shell.start_menu._motion) and shell.start_menu._motion.is_running(): await shell.start_menu._motion.finished
	check(shell.run_slots.selected_slot == 0 and slot_monitor(0).position.x == 358 and shell.slot_progress == null, "选档滚轮下滑回到右侧原档且不进入")
	await center_slot(2)
	check(not slots.has_slot(2) and shell.main_screen == null and slot_monitor(2).position.x == 358, "点可见的侧机只切到中央，不创建存档")
	var monitor_button: Button = shell.start_menu._slot_buttons[2]
	var glow: ColorRect = shell.start_menu._slot_decorations[2].get_node("HoverGlow")
	await hover_at(monitor_button.get_global_rect().get_center())
	check(glow.visible and glow.material.get_shader_parameter("pulse_weight") == 1.0 and glow.material.get_shader_parameter("use_silhouette"), "指向主机使用已存在的轮廓呼吸光")
	await capture("02_slot_hover")
	await hover_at(Vector2(640, 20))
	check(not glow.visible and monitor_button.get_theme_stylebox("focus") is StyleBoxEmpty, "指针移开后没有呼吸光，切档后也没有矩形焦点框")
	await center_slot(0)
	await click(shell.start_menu._slot_buttons[0])
	check(shell.slot_progress != null and shell.slot_progress.run.stage == "hub" and shell.main_screen == null and shell.run_slots.selected_slot == 0, "点击中央空档创建并进入轻量大厅")
	var path: String = shell.run_slots.get_slot_path(0)
	var service := RunSaveService.new()
	var fresh: Dictionary = service.load_checkpoint(path).checkpoint
	check(not fresh.has("collection") and fresh.profile_progress.profile.discoveries.cards.is_empty() and fresh.profile_progress.profile.points == 0, "大厅新档没有提前赠卡、发现或积分")
	check(not shell._crt_layer.visible and button(shell._slot_progress_panel, "GalleryButton").visible, "局外书架显示珍藏册，CRT只限游戏机玻璃")
	await click(button(shell._slot_progress_panel, "GalleryButton"))
	check(is_instance_valid(shell._gallery_panel) and not shell._crt_layer.visible, "珍藏册沿用原入口，整屏CRT关闭")
	await escape()
	if shell.screen_transition.busy: await shell.screen_transition.finished
	var play := button(shell._slot_progress_panel, "NewRunButton")
	var hover := InputEventMouseMotion.new()
	hover.position = shell.render_container.get_global_transform_with_canvas() * play.get_global_rect().get_center()
	root.push_input(hover, true)
	await frames()
	check(shell._slot_progress_panel._play_art.visible and shell._slot_progress_panel._play_glow.visible, "指向PLAY保持常亮并显示字形高亮")
	await capture("03_hub")
	var first_hub: Control = shell._slot_progress_panel
	await wheel(Vector2(640, 250), MOUSE_BUTTON_WHEEL_RIGHT)
	if is_instance_valid(first_hub._view_tween) and first_hub._view_tween.is_running(): await first_hub._view_tween.finished
	check(first_hub._task_view and first_hub._rack.position.x == first_hub.TASK_VIEW_X, "大厅横向滚轮向右切到主机与任务区")
	await wheel(Vector2(640, 250), MOUSE_BUTTON_WHEEL_LEFT)
	if is_instance_valid(first_hub._view_tween) and first_hub._view_tween.is_running(): await first_hub._view_tween.finished
	check(not first_hub._task_view and first_hub._rack.position.x == 0.0, "大厅横向滚轮向左切回英雄与主机区")
	await click(button(first_hub, "HubSettingsButton"))
	await wheel(Vector2(640, 250), MOUSE_BUTTON_WHEEL_DOWN)
	var settings: Control = shell._settings_panel
	check(settings.visible and settings.display_option.is_visible_in_tree() and not first_hub._task_view, "设置书默认打开视频页，滚轮不会切换背后的货架")
	check(settings._tabs[0].z_index > settings._paper.z_index
		and settings._tabs[1].z_index < settings._paper.z_index
		and settings.find_child("ReservedSettingsTab", true, false).z_index < settings._paper.z_index,
		"默认只有当前书签压住纸面，其他书签和空白签压在纸面后")
	var feature_tab := settings._tabs[3] as TextureButton
	var feature_label := feature_tab.get_child(0) as Label
	check(feature_tab.get_global_rect().encloses(feature_label.get_global_rect()),
		"最长的游戏功能设置标签留在原尺寸书签内")
	await click_at(shell.render_container.get_global_transform_with_canvas() * (feature_tab.global_position + Vector2(2, 16)))
	check(settings.display_option.is_visible_in_tree(), "被纸面盖住的书签内缘不会响应点击")
	var original_aa: bool = settings.pixel_edge_aa_option.button_pressed
	await click(settings.pixel_edge_aa_option)
	check(shell._preferences.pixel_edge_aa != original_aa, "视频页抗锯齿开关实际生效")
	await click(settings.pixel_edge_aa_option)
	var original_crt: bool = settings.crt_option.button_pressed
	await click(settings.crt_option)
	check(shell._preferences.crt_enabled != original_crt and settings.crt_strength_slider.editable == not original_crt, "视频页CRT开关和强度交互同步")
	await click(settings.crt_option)
	await switch_settings_tab(settings, 1)
	check(settings.volume_slider.is_visible_in_tree() and not settings.display_option.is_visible_in_tree(), "音频书签切换整张双页")
	settings.volume_slider.value = 42
	check(FileAccess.file_exists(DIR.path_join("game_preferences.cfg")) and shell._preferences.volume == 42, "大厅设置音量实际生效并保存本机偏好")
	await capture("04b_settings_audio")
	await switch_settings_tab(settings, 2)
	var keys: Label = settings.find_child("BattleKeyHints", true, false)
	check(keys.is_visible_in_tree() and not settings.volume_slider.is_visible_in_tree(), "操作页显示战斗键位说明")
	check(Rect2(settings.PAGE_ORIGIN, settings.PAGE_SIZE).encloses(keys.get_parent().get_global_rect()), "操作页的双行键位纸片完整位于新版左页")
	await capture("04c_settings_controls")
	await switch_settings_tab(settings, 3)
	check(settings.name_font_option.is_visible_in_tree(), "游戏功能页显示卡名字体")
	settings.name_font_option.select(1)
	settings.name_font_option.item_selected.emit(1)
	check(FileAccess.file_exists(DIR.path_join("card_text_display.cfg")), "卡牌文字设置保存到独立本机偏好")
	var reserved = settings.find_child("ReservedSettingsTab", true, false)
	await click_at(shell.render_container.get_global_transform_with_canvas() * reserved.get_global_rect().get_center())
	check(reserved is TextureRect and settings.name_font_option.is_visible_in_tree(), "第六枚书签留空并且点击不切页")
	await capture("04d_settings_features")
	await switch_settings_tab(settings, 0)
	settings.display_option.select(0)
	settings.display_option.item_selected.emit(0)
	await frames()
	check(shell.current_display_mode == 0 and shell._preferences.display_mode == 0, "设置页切换实际窗口模式并保存偏好")
	await capture("04_settings")
	await escape()
	if shell.screen_transition.busy: await shell.screen_transition.finished
	check(not shell._settings_panel.visible and shell._slot_progress_panel.visible and not shell.start_menu.visible, "设置页Esc只返回来源大厅")
	await click(button(first_hub, "HubSettingsButton"))
	await click(button(settings, "SettingsBackButton"))
	check(not settings.visible and first_hub.visible, "设置书的返回按钮关闭书并回到大厅")
	await click(button(shell._slot_progress_panel, "HubReturnButton"))
	check(shell.start_menu.visible and not shell._crt_layer.visible and slots.preview_slot(0).stage == "hub", "主机电源返回选档，已建档恢复为白屏")
	await center_slot(2)
	await click(shell.start_menu._slot_buttons[2])
	check(shell.slot_progress.run.stage == "hub" and shell.main_screen == null and shell.run_slots.selected_slot == 2, "显式进入第三空档，同样先到大厅")
	var other_path: String = shell.run_slots.get_slot_path(2)
	await click(button(shell._slot_progress_panel, "HubReturnButton"))
	await center_slot(0)
	check(shell.run_slots.last_used_slot == 2, "仅点选另一档不改变上次正式使用档")
	var other_bytes := FileAccess.get_file_as_string(other_path)
	await click(shell.start_menu._slot_buttons[0])
	var hub: Control = shell._slot_progress_panel
	await check_cartridge_press(hub)
	DirAccess.make_dir_absolute(path + ".tmp")
	await drag(hub.find_child("Hero_lyste", true, false), hub.find_child("CartridgeSlot_hero", true, false))
	check(hub._installed.hero == ProfileProgress.INITIAL_HERO and slots.preview_slot(0).cartridges.hero == ProfileProgress.INITIAL_HERO and shell._persistence_dialog.visible, "卡带保存失败时回原货架，档位仍显示旧配置")
	DirAccess.remove_absolute(path + ".tmp")
	shell._persistence_dialog.hide()
	await drag(hub.find_child("Hero_lyste", true, false), hub.find_child("CartridgeSlot_hero", true, false), Vector2(8, 50), Vector2(-6, 50))
	check(hub._installed.hero == "lyste", "指针留在插槽外时，覆盖插槽的卡带仍可飞入")
	await click(button(hub, "NewRunButton"))
	check(shell.main_screen == null and hub._status.text.contains("暂未开放"), "锁定英雄可以插入，但PLAY不能开局")
	var hero_in_hub: TextureRect = hub.find_child("CartridgeSlot_hero", true, false).get_node("CartridgeArt")
	var hero_edge := hero_in_hub.get_node_or_null("BottomEdge") as TextureRect
	check(hero_in_hub.is_visible_in_tree() and hero_edge != null and hero_edge.size.y == 2.0 and hero_edge.position.y + hero_edge.size.y == hero_in_hub.get_parent().size.y, "插入动画结束后英雄卡带露出原稿两像素底边")
	var hero_texture := hero_in_hub.texture
	var hero_position: Vector2 = hero_in_hub.position + hero_in_hub.get_parent().position
	await click(button(hub, "HubReturnButton"))
	var slot_hero: TextureRect = shell.start_menu._slot_decorations[0].get_node("CartridgeSlots/hero/CartridgeArt")
	check(slot_hero.texture == hero_texture and slot_hero.get_node_or_null("BottomEdge") != null and slot_hero.position + slot_hero.get_parent().position == hero_position and not shell.start_menu._slot_decorations[0].has_node("CartridgeSlots/side/CartridgeArt"), "选档主机复用大厅英雄卡面、插槽和底边，空支线槽一致")
	await capture("02_slot_matching_cartridges")
	await click(shell.start_menu._slot_buttons[0])
	hub = shell._slot_progress_panel
	check(hub._installed.hero == "lyste" and hub._installed.main == "tutorial" and hub._installed.side.is_empty(), "重进同档恢复保存的三槽配置")
	await drag(hub.find_child("Hero_six_eyed_raven", true, false), hub.find_child("CartridgeSlot_hero", true, false))
	check(hub._installed.hero == "six_eyed_raven", "六目血鸦占位也可插入")
	await drag(hub.find_child("Hero_ioann_warden", true, false), hub.find_child("CartridgeSlot_main", true, false))
	check(hub._installed.hero == "six_eyed_raven" and hub._installed.main == "tutorial", "英雄卡带不能插进主线任务槽")
	await drag(hub.find_child("Hero_ioann_warden", true, false), hub.find_child("CartridgeSlot_hero", true, false))
	check(hub._installed.hero == "ioann_warden", "拖回伊奥恩后可用")
	await click(button(hub, "NewRunButton"))
	var main = shell.main_screen
	check(main != null and main.visible and main.owned_card_collection.size() == 5 and shell.slot_progress.run.stage == "active", "PLAY通过原教程补给发放五张初始卡")
	check(is_instance_valid(main._card_pack_opening) and shell._crt_layer.visible, "PLAY直达教程初始包撕开界面，局内启用CRT")
	await capture("04_tutorial_pack")
	main._close_card_inspection(true)
	await frames()
	var hint = main.get_node_or_null("TaskHint")
	if is_instance_valid(hint): hint.free()
	check(main.profile_progress.profile.discoveries.cards.size() == 5, "开局初始发现只提交一次")
	var run_id: String = main.profile_progress.run.id
	main.run_reward_state.gold = 87
	await escape()
	while main._escape_pause_menu.is_transitioning(): await process_frame
	check(paused and main._escape_pause_menu.is_menu_open() and button(main._escape_pause_menu, "ContinueGameButton").is_visible_in_tree(), "对局Esc打开精简首页并沿用暂停机制")
	await capture("05_pause")
	await click(button(main._escape_pause_menu, "PauseSettingsButton"))
	check(paused and main._escape_pause_menu._settings.visible and not main._escape_pause_menu._home.visible, "对局设置为暂停子页")
	check(main.battle_volume_slider.value == 42 and main._escape_pause_menu._settings.name_font_option.selected == 1, "大厅设置书与对局设置共用音量与卡名字体偏好")
	main.battle_volume_slider.value = 55
	await escape()
	check(paused and main._escape_pause_menu._home.visible and not main._escape_pause_menu._settings.visible, "设置页Esc回暂停首页，战斗保持暂停")
	await click(button(main._escape_pause_menu, "DeveloperToolsButton"))
	check(main._escape_pause_menu._tools.visible and button(main._escape_pause_menu, "CardFontLabButton").is_visible_in_tree(), "原调试工具保留在独立子页")
	check(Rect2(Vector2.ZERO, Vector2(1280, 720)).encloses(button(main._escape_pause_menu, "CardFontLabButton").get_global_rect()), "调试工具入口位于720p逻辑画布内")
	await escape()
	await click(button(main._escape_pause_menu, "ContinueGameButton"))
	while main._escape_pause_menu.is_transitioning(): await process_frame
	check(not paused and not main._escape_pause_menu.is_menu_open(), "继续游戏正确释放暂停")
	await escape()
	while main._escape_pause_menu.is_transitioning(): await process_frame
	await click(button(main._escape_pause_menu, "ReturnToMainMenuButton"))
	check(shell.main_screen == null and shell.slot_progress == null and not paused and shell.start_menu.visible, "对局保存返回只到主菜单，不进入局外大厅")
	await click(shell.start_menu._slot_buttons[0])
	main = shell.main_screen
	check(main != null and main.run_reward_state.gold == 87 and main.profile_progress.run.id == run_id, "继续游戏优先恢复原本局与金币，不新开局")
	check(main.begin_run_collection(), "真实本局保存待完成收藏阶段")
	await frames()
	check(not main.visible and not shell._crt_layer.visible and not main._escape_pause_menu.is_processing_input() and button(shell._slot_progress_panel, "NewRunButton") == null, "待收藏阶段屏蔽本局Esc与新一局入口")
	await click(button(shell._slot_progress_panel, "CollectionPreviewButton"))
	check(shell.slot_progress.run.stage == "preview", "集合按钮保存预览阶段")
	await click(button(shell._slot_progress_panel, "HubReturnButton"))
	await click(shell.start_menu._slot_buttons[0])
	check(shell.main_screen == null and shell.slot_progress.run.stage == "preview" and shell.slot_progress.run.id == run_id, "待完成集合由轻量界面直接恢复，不预建另一局")
	await click(button(shell._slot_progress_panel, "CollectionBackButton"))
	check(shell.slot_progress.run.stage == "selection", "集合可返回选卡并保存")
	await click(button(shell._slot_progress_panel, "CollectionPreviewButton"))
	await click(button(shell._slot_progress_panel, "CollectionConfirmButton"))
	check(shell.slot_progress.run.stage == "hub" and shell.main_screen == null, "零张最终确认回存档内大厅")
	var before_failure := FileAccess.get_file_as_string(path)
	DirAccess.make_dir_absolute(path + ".tmp")
	await click(button(shell._slot_progress_panel, "NewRunButton"))
	check(shell.main_screen == null and shell.slot_progress.run.stage == "hub" and shell._persistence_dialog.visible, "新局保存失败回大厅，保留原局外状态")
	check(FileAccess.get_file_as_string(path) == before_failure, "失败的新局初始化不覆盖有效原档")
	DirAccess.remove_absolute(path + ".tmp")
	shell._persistence_dialog.hide()
	await click(button(shell._slot_progress_panel, "NewRunButton"))
	check(shell.main_screen != null and shell.slot_progress.run.id != run_id and shell.main_screen.owned_card_collection.size() == 5, "保存失败后可正常重试新一局")
	shell.main_screen._close_card_inspection(true)
	await frames()
	hint = shell.main_screen.get_node_or_null("TaskHint")
	if is_instance_valid(hint): hint.free()
	await escape()
	while shell.main_screen._escape_pause_menu.is_transitioning(): await process_frame
	# 保存返回失败必须留在原对局和暂停页。
	DirAccess.make_dir_absolute(path + ".tmp")
	await click(button(shell.main_screen._escape_pause_menu, "ReturnToMainMenuButton"))
	check(shell.main_screen != null and paused and shell._persistence_dialog.visible, "对局保存失败保留游戏及暂停状态")
	DirAccess.remove_absolute(path + ".tmp")
	shell._persistence_dialog.hide()
	await click(button(shell.main_screen._escape_pause_menu, "ReturnToMainMenuButton"))
	check(FileAccess.get_file_as_string(other_path) == other_bytes, "所有切换/重开不修改另一档进度")
	await click(button(shell.start_menu, "DeleteSlotButton"))
	check(shell.start_menu._delete_dialog.visible, "删除仍需明确确认")
	shell.start_menu._delete_dialog.confirmed.emit()
	shell.start_menu._delete_dialog.hide()
	check(not shell.run_slots.has_slot(0) and shell.run_slots.has_slot(2), "删除只清所选档，保留其他档")
	await center_slot(2)
	await click(shell.start_menu._slot_buttons[2])
	await click(button(shell._slot_progress_panel, "HubSettingsButton"))
	check(shell._settings_panel.volume_slider.value == 55, "对局修改的音量同步回规则书设置")
	await escape()
	if shell.screen_transition.busy: await shell.screen_transition.finished
	var restarted = SCENE.instantiate()
	restarted.run_slots.directory = DIR
	root.add_child(restarted)
	await frames()
	check(restarted._preferences.volume == 55 and restarted._preferences.display_mode == 0 and restarted.run_slots.get_continue_slot() == 2, "重建显示壳恢复本机设置与剩余可继续档位")
	restarted.queue_free()
	await frames()
	for index: int in 3: shell.run_slots.delete_slot(index)
	shell.queue_free()
	await frames()
	print("Arcade menu checks: %d, failures: %d" % [checks, failures])
	quit(1 if failures else 0)


func button(parent: Node, node_name: String) -> BaseButton:
	return parent.find_child(node_name, true, false) as BaseButton if parent != null else null


func frames() -> void:
	await process_frame
	await process_frame


func click(target: BaseButton) -> void:
	if target == null:
		check(false, "目标按钮存在")
		return
	await frames()
	var at: Vector2 = shell.render_container.get_global_transform_with_canvas() * target.get_global_rect().get_center()
	await click_at(at)


func switch_settings_tab(settings: Control, target: int) -> void:
	var previous: int = settings._chapter
	await click(button(settings, "SettingsBookTab%d" % target))
	var curl := settings.find_child("MovingPage", true, false) as CollectionPageCurl
	check(is_instance_valid(curl) and curl._leaf_count == CollectionPageCurl.SECTION_LEAVES and not settings._paper.visible,
		"书签切换使用收藏的三张卷页，活动时隐藏真实设置控件")
	if is_instance_valid(curl):
		var forward := target > previous
		var carried_count := 0
		for layer: Array in curl._edge_attachments.values(): carried_count += layer.size()
		var moving_tabs_hidden := true
		for index: int in range(mini(previous, target), maxi(previous, target)):
			moving_tabs_hidden = moving_tabs_hidden and not settings._tabs[index].visible
		check(curl._direction == (1 if forward else -1)
			and carried_count == absi(target - previous) and moving_tabs_hidden,
			"跨过的书签各自贴着活动纸边，原位没有副本")
		if target == 1 and OS.get_cmdline_user_args().has("screenshots"):
			while is_instance_valid(curl) and curl.progress < 0.28: await process_frame
			await capture("04e_settings_turn")
	while is_instance_valid(settings._turn_overlay): await process_frame
	var correct_stack := true
	var correct_sides := true
	for index: int in settings._tabs.size():
		var tab: TextureButton = settings._tabs[index]
		correct_stack = correct_stack and (tab.z_index > settings._paper.z_index) == (index == target)
		correct_sides = correct_sides and tab.visible and (tab.position.x < settings.PAGE_ORIGIN.x) == (index < target)
	check(correct_stack and correct_sides, "切换结束后之前的签在左页下方，当前签压住右页")


func click_at(at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	root.push_input(motion, true)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame
	await frames()
	if shell.screen_transition.busy: await shell.screen_transition.finished
	await frames()


func slot_monitor(index: int) -> Control:
	return shell.start_menu._machines[index]


func center_slot(index: int) -> void:
	if shell.run_slots.selected_slot == index: return
	var machine := slot_monitor(index)
	var at := machine.get_global_rect().intersection(Rect2(0, 0, 1280, 720)).get_center()
	await click_at(shell.render_container.get_global_transform_with_canvas() * at)
	if is_instance_valid(shell.start_menu._motion) and shell.start_menu._motion.is_running(): await shell.start_menu._motion.finished


func wheel(at: Vector2, direction: MouseButton) -> void:
	await hover_at(at)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = shell.render_container.get_global_transform_with_canvas() * at
		event.button_index = direction
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame
	await frames()


func check_cartridge_press(hub: Control) -> void:
	var source := hub.find_child("Hero_lyste", true, false) as Control
	var original := source.get_node("CartridgeArt") as TextureRect
	var viewport: Transform2D = shell.render_container.get_global_transform_with_canvas()
	var at := viewport * (source.get_global_rect().position + Vector2(8, 50))
	await hover_at(source.get_global_rect().position + Vector2(8, 50))
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event, true)
	await process_frame
	check(not original.visible and is_instance_valid(hub._carried_art) and hub._carried_art.get_parent() == shell, "左键按下后立即隐藏原位，以窗口画布绘制手上的卡带")
	if not is_instance_valid(hub._carried_art): return
	var held := hub._carried_art as TextureRect
	check(held.position.is_equal_approx((viewport * original.get_global_rect().position).round()) and held.size == original.size, "拾取时保留点击偏移与卡带原生尺寸")
	var move := InputEventMouseMotion.new()
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	move.position = at + Vector2(1, 0)
	var was := held.position
	root.push_input(move, true)
	check(held.position == was + Vector2(1, 0), "卡带随窗口移动一个显示像素")
	event = event.duplicate()
	event.position = move.position
	event.pressed = false
	root.push_input(event, true)
	check(hub._carried_art == held and not original.visible, "第一次单击松手后，卡带仍在手中")
	move.button_mask = 0
	move.position = at + Vector2(32, 3)
	root.push_input(move, true)
	check(held.position == was + Vector2(32, 3), "无需按住左键即可继续移动卡带")
	var pointer_in_view := viewport.affine_inverse() * move.position
	await wheel(pointer_in_view, MOUSE_BUTTON_WHEEL_DOWN)
	if is_instance_valid(hub._view_tween) and hub._view_tween.is_running(): await hub._view_tween.finished
	check(hub._task_view and hub._carried_art == held, "携带卡带时可向右滚动切区")
	await wheel(pointer_in_view, MOUSE_BUTTON_WHEEL_UP)
	if is_instance_valid(hub._view_tween) and hub._view_tween.is_running(): await hub._view_tween.finished
	check(not hub._task_view and hub._carried_art == held, "向左滚动切回后仍携带同一卡带")
	event.position = move.position
	event.pressed = true
	root.push_input(event, true)
	check(hub._carried_art == held, "第二次按下时等待松手确认落点")
	event.pressed = false
	root.push_input(event, true)
	while hub._flights > 0: await process_frame
	check(hub._carried_art == null and original.visible and hub._installed.hero == ProfileProgress.INITIAL_HERO, "第二次点击无效落点时飞回，同一卡带只出现一次")
	check(shell.internal_viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "放下卡带后恢复后台画布实时更新")

	event.position = at
	await hover_at(viewport.affine_inverse() * at)
	for pressed: bool in [true, false]:
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame
	var slot := hub.find_child("CartridgeSlot_hero", true, false) as Control
	await hover_at(slot.get_global_rect().position + Vector2(8, 50))
	check(hub._cartridge_receiver() == "hero", "右键取消前卡带已对准可插入的英雄槽")
	var path: String = shell.run_slots.get_slot_path(shell.run_slots.selected_slot)
	var before := FileAccess.get_file_as_bytes(path)
	event.position = viewport * (slot.get_global_rect().position + Vector2(8, 50))
	event.button_index = MOUSE_BUTTON_RIGHT
	for pressed: bool in [true, false]:
		event.pressed = pressed
		root.push_input(event, true)
		if pressed: check(hub._carried_art == null and hub._flights == 1, "右键拿着的卡带立即开始飞回")
		await process_frame
	while hub._flights > 0: await process_frame
	check(original.visible and hub._installed.hero == ProfileProgress.INITIAL_HERO and FileAccess.get_file_as_bytes(path) == before, "右键结束后卡带回到原位且存档未变")


func drag(source: Control, target: Control, from: Vector2 = Vector2.INF, to: Vector2 = Vector2.INF) -> void:
	var viewport: Transform2D = shell.render_container.get_global_transform_with_canvas()
	var start: Vector2 = viewport * (source.get_global_rect().position + from) if from.is_finite() else viewport * source.get_global_rect().get_center()
	var finish: Vector2 = viewport * (target.get_global_rect().position + to) if to.is_finite() else viewport * target.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = start
	root.push_input(motion, true)
	var down := InputEventMouseButton.new()
	down.position = start
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	root.push_input(down, true)
	await process_frame
	for frame: int in range(1, 9):
		var moved := InputEventMouseMotion.new()
		moved.button_mask = MOUSE_BUTTON_MASK_LEFT
		moved.position = start.lerp(finish, frame / 8.0)
		moved.relative = (finish - start) / 8.0
		root.push_input(moved, true)
		await process_frame
	var up := InputEventMouseButton.new()
	up.position = finish
	up.button_index = MOUSE_BUTTON_LEFT
	root.push_input(up, true)
	await frames()
	while shell._slot_progress_panel._flights > 0:
		await process_frame


func escape() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	root.push_input(event, true)
	await frames()
	event = InputEventKey.new()
	event.keycode = KEY_ESCAPE
	root.push_input(event, true)


func hover_at(at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = shell.render_container.get_global_transform_with_canvas() * at
	root.push_input(motion, true)
	await frames()


func capture(filename: String) -> void:
	if not OS.get_cmdline_user_args().has("screenshots"): return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PREVIEWS))
	shell.internal_viewport.get_texture().get_image().save_png(PREVIEWS.path_join(filename + ".png"))
