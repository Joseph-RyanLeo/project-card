extends "res://tests/d3_4_ui_test.gd"

const Catalog = preload("res://scripts/ui/developer_tool_catalog.gd")
const TEMP := "/private/tmp/project-card-start-menu-tools"


func _run() -> void:
	create_timer(100).timeout.connect(func(): push_error("主界面开发工具专项超时"); quit(1))
	DirAccess.make_dir_recursive_absolute(TEMP)
	root.gui_embed_subwindows = true
	shell = SHELL.instantiate()
	shell.run_slots.directory = TEMP
	root.add_child(shell)
	shell.apply_display_mode(shell.DisplayMode.WINDOW_720P)
	await frames()
	check(shell.main_screen == null and shell.start_menu.visible, "启动只显示存档选择")
	shell.run_slots.delete_slot(0)
	check(await shell.start_slot(0), "进入空档局外大厅")
	var hub: Control = shell._slot_progress_panel
	var selection := FileAccess.get_file_as_bytes(TEMP.path_join("run_slots.cfg"))
	await click_control(hub.find_child("HubSettingsButton", true, false))
	if shell.screen_transition.busy: await shell.screen_transition.finished
	var settings: Control = shell._settings_panel
	var tools_tab: TextureButton = settings.find_child("SettingsBookTab4", true, false)
	var tools_page: Control = settings.find_child("SettingsBookPage4", true, false)
	check(settings.visible and tools_tab.is_visible_in_tree(), "规则书设置显示开发者工具书签")
	await click_control(tools_tab)
	check(tools_tab.button_pressed and tools_page.is_visible_in_tree(), "实际点击进入开发者工具双页")
	for entry: Array in Catalog.ENTRIES:
		var button: Button = settings.find_child(entry[1], true, false)
		check(button.is_visible_in_tree() and Rect2(0, 0, 1280, 720).encloses(button.get_global_rect()), "工具入口完整位于画布：" + entry[0])
		await click_control(button)
		while shell.screen_transition.busy: await process_frame
		check(shell.is_developer_tool_open() and shell.main_screen == null and not settings.visible and not hub.visible, "从规则书直接打开工具：" + entry[0])
		await key_escape()
		while shell.screen_transition.busy: await process_frame
		check(not shell.is_developer_tool_open() and settings.visible and tools_page.is_visible_in_tree() and hub.visible and shell.main_screen == null, "Esc退出回到设置工具页且未进入对局：" + entry[0])
	if DisplayServer.get_name() != "headless":
		var preview_dir := "/private/tmp/project-card-arcade-previews"
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(preview_dir))
		await RenderingServer.frame_post_draw
		shell.internal_viewport.get_texture().get_image().save_png(preview_dir.path_join("01_tools_in_settings.png"))
	await key_escape()
	while is_instance_valid(settings._turn_overlay): await process_frame
	check(settings.visible and settings.display_option.is_visible_in_tree() and not tools_page.visible, "Esc从开发者工具页回到视频设置")
	await key_escape()
	if shell.screen_transition.busy: await shell.screen_transition.finished
	check(not settings.visible and hub.visible, "再按Esc关闭设置，返回书架")
	check(shell.slot_progress.run.stage == "hub" and shell.main_screen == null, "全过程不创建本局")
	var after := FileAccess.get_file_as_bytes(TEMP.path_join("run_slots.cfg"))
	check(after == selection, "调试不改变存档选择记录")
	shell.free()
	print("Start menu developer tools: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
