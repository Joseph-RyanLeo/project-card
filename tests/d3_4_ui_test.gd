extends SceneTree

## 真实GPU、鼠标／键盘输入及嵌入弹窗；用独立已通关教程档验证跨档跳过资格。
const SHELL = preload("res://scenes/StartMenu.tscn")
const DIR := "/private/tmp/project-card-d3-4-ui-test"
const PREVIEWS := "/private/tmp/project-card-arcade-task-previews"
var shell
var checks := 0
var failures := 0


func _initialize() -> void: _run.call_deferred()


func check(value: bool, message: String) -> void:
	checks += 1
	if value: print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: " + message)


func frames() -> void:
	for index: int in 8: await process_frame


func click_control(control: Control, mouse_button := MOUSE_BUTTON_LEFT) -> void:
	var local := control.get_global_rect().get_center()
	var window := control.get_window()
	var at: Vector2
	if window != root:
		at = Vector2(window.position) + local * Vector2(window.size) / window.get_visible_rect().size
	else: at = shell.render_container.get_global_transform_with_canvas() * local
	var motion := InputEventMouseMotion.new()
	motion.position = at
	root.push_input(motion, true)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.button_index = mouse_button
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame
	await create_timer(0.6).timeout
	await frames()


func drag_control(source: Control, target: Control, inserts: bool = false) -> void:
	var display_transform: Transform2D = shell.render_container.get_global_transform_with_canvas()
	var hub: Control = shell._slot_progress_panel
	var target_name := str(target.name)
	var original := source.get_node("CartridgeArt") as TextureRect
	var grab_in_art := original.get_global_transform_with_canvas().affine_inverse() * source.get_global_rect().get_center()
	var from: Vector2 = display_transform * source.get_global_rect().get_center()
	var to: Vector2 = display_transform * target.get_global_rect().get_center()
	var start := InputEventMouseMotion.new()
	start.position = from
	root.push_input(start, true)
	var down := InputEventMouseButton.new()
	down.position = from
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	root.push_input(down, true)
	await process_frame
	for frame: int in range(1, 9):
		var motion := InputEventMouseMotion.new()
		motion.position = from.lerp(to, frame / 8.0)
		motion.relative = (to - from) / 8.0
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion, true)
		await process_frame
	var moving: TextureRect = hub._carried_art
	# 携带图已挂到窗口画布；从插槽拿起会露出完整下半壳，因此核对抓取点而非新图中心。
	# 整像素定位允许抓取点与鼠标相差半个显示像素。
	var under_pointer := false
	if is_instance_valid(moving):
		var difference := (moving.get_global_transform_with_canvas() * grab_in_art - to).abs()
		under_pointer = difference.x <= 0.5 and difference.y <= 0.5
	check(is_instance_valid(moving) and moving.get_parent() == shell and not original.visible and under_pointer, "拖动时原位隐藏，抓取点在鼠标下并对齐显示像素")
	var up := InputEventMouseButton.new()
	up.position = to
	up.button_index = MOUSE_BUTTON_LEFT
	root.push_input(up, true)
	await process_frame
	await process_frame
	var aligned := false
	var sank_into_slot := false
	var flight_started: bool = hub._flights > 0
	while hub._flights > 0:
		if inserts and is_instance_valid(moving):
			var seated: TextureRect = hub.find_child(target_name, true, false).get_node("CartridgeArt")
			var expected := seated.global_position
			var lift := expected.y - moving.global_position.y
			if absf(moving.global_position.x - expected.x) < 1.0:
				aligned = aligned or lift >= hub.INSERT_LIFT - 1.0
				sank_into_slot = sank_into_slot or (aligned and lift > 0.0 and lift < hub.INSERT_LIFT - 1.0)
		await process_frame
	check(flight_started and (not inserts or aligned and sank_into_slot), "松手后卡带对准接口上方，再向下插入" if inserts else "松手后原拖拽图飞回货架")


func key_escape() -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame
	await create_timer(0.6).timeout
	await frames()


func screenshot(title: String) -> void:
	await frames()
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PREVIEWS))
	root.get_texture().get_image().save_png(PREVIEWS.path_join(title + ("_2k" if "2k" in OS.get_cmdline_user_args() else "_720p") + ".png"))


func _run() -> void:
	create_timer(90).timeout.connect(func(): push_error("D3-4界面专项超时"); quit(1))
	DirAccess.make_dir_recursive_absolute(DIR)
	root.gui_embed_subwindows = true
	root.size = Vector2i(1280, 720)
	shell = SHELL.instantiate()
	shell.run_slots.directory = DIR
	for index: int in 3: shell.run_slots.delete_slot(index)
	var completed := ProfileProgress.new()
	completed.start_run()
	completed.complete_tutorial()
	completed.run.stage = "hub"
	var save := RunSaveService.new()
	var checkpoint := {"schema_version": save.SCHEMA_VERSION, "profile_progress": completed.capture_state()}
	check(save.save_checkpoint(shell.run_slots.get_slot_path(0), checkpoint) == OK, "用已有教程完成逻辑创建跳过资格来源档")
	root.add_child(shell)
	shell.apply_display_mode(shell.DisplayMode.WINDOW_2K if "2k" in OS.get_cmdline_user_args() else shell.DisplayMode.WINDOW_720P)
	await frames()
	check(await shell.start_slot(1), "新建后续存档，通过真实来源获得教程跳过资格")
	await frames()
	await click_control(shell._slot_progress_panel.find_child("CartridgeSlot_main", true, false), MOUSE_BUTTON_RIGHT)
	check(is_instance_valid(shell._task_panel), "右键检视已插入的教程卡带")
	await screenshot("01_task_shop")
	var scroll = shell._task_panel.find_child("TaskDetailScroll", true, false)
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	await frames()
	check(scroll.scroll_vertical > 0 and shell._task_panel.find_child("SkipTutorialButton", true, false).is_visible_in_tree(), "长篇教程原文可以滚动至跳过按钮")
	await click_control(shell._task_panel.find_child("SkipTutorialButton", true, false))
	var skip = shell._task_panel.get_child(shell._task_panel.get_child_count() - 1)
	check(skip is ConfirmationDialog and skip.visible, "鼠标打开整项跳过确认")
	await screenshot("01b_skip_confirmation")
	await click_control(skip.get_ok_button())
	check(shell.slot_progress.profile.points == 1000 and shell.slot_progress.profile.tutorial.skipped, "实际确认跳过只发一次1000引导积分")
	var hub: Control = shell._slot_progress_panel
	check(hub.find_child("Owned_tutorial", true, false) != null, "已完成教程仍在下方收纳")
	var viewport_bounds := Rect2(0, 0, 1280, 720)
	check(viewport_bounds.has_point(hub.find_child("Hero_lyste", true, false).get_global_rect().get_center()) and not viewport_bounds.has_point(hub.find_child("Offer_supply_first", true, false).get_global_rect().get_center()), "进大厅只显示英雄区和主机区")
	await screenshot("06_heroes_and_console")
	await move_to_shelf_edge(true)
	check(hub._task_view and not viewport_bounds.has_point(hub.find_child("Hero_lyste", true, false).get_global_rect().get_center()) and viewport_bounds.has_point(hub.find_child("Offer_supply_first", true, false).get_global_rect().get_center()), "鼠标移至右缘只显示主机区和任务卡带区")
	check(_native_art(hub.find_child("Offer_supply_first", true, false), Vector2(75, 103)), "待售主线显示原稿尺寸、最近邻采样与原色")
	await click_control(hub.find_child("Offer_supply_first", true, false))
	check(shell._task_panel.task_id == "supply_first", "点击上架M2卡带打开任务详情")
	scroll = shell._task_panel.find_child("TaskDetailScroll", true, false)
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	await frames()
	await screenshot("02a_purchase_detail")
	await click_control(shell._task_panel.find_child("PurchaseTaskButton", true, false))
	var dialog = shell._task_panel.get_node_or_null("TaskPurchaseConfirmation")
	if dialog == null:
		await screenshot("02b_purchase_missing")
		check(false, "真实点击应打开购买确认")
		shell.free()
		quit(1)
		return
	check(dialog.visible and shell.slot_progress.profile.points == 1000, "真实购买弹窗出现，尚未扣款")
	await screenshot("02_purchase_confirmation")
	await click_control(dialog.get_cancel_button())
	check(shell.slot_progress.profile.points == 1000 and not shell.slot_progress.profile.tasks.has("supply_first"), "鼠标取消购买保持余额与资格")
	var slot_path: String = shell.run_slots.get_slot_path(1)
	var prior_bytes := FileAccess.get_file_as_bytes(slot_path)
	DirAccess.make_dir_absolute(slot_path + ".tmp")
	shell._purchase_task("supply_first")
	check(shell.slot_progress.profile.points == 1000 and not shell.slot_progress.profile.tasks.has("supply_first") and FileAccess.get_file_as_bytes(slot_path) == prior_bytes, "购买存盘失败时回滚余额和资格")
	DirAccess.remove_absolute(slot_path + ".tmp")
	shell._persistence_dialog.hide()
	await click_control(shell._task_panel.find_child("PurchaseTaskButton", true, false))
	dialog = shell._task_panel.get_node_or_null("TaskPurchaseConfirmation")
	if dialog == null:
		check(false, "保存失败后可以再次打开同一购买确认")
		shell.free()
		quit(1)
		return
	await click_control(dialog.get_ok_button())
	check(shell.slot_progress.profile.points == 0 and shell.slot_progress.profile.tasks.supply_first.purchased, "鼠标确认购买按目录扣款并保存")
	await key_escape()
	check(not is_instance_valid(shell._task_panel) and shell._slot_progress_panel.visible, "Esc从任务商店返回大厅")
	check(shell.slot_progress.profile.points == 0 and hub.find_child("PointsBalance", true, false) == null, "大厅顶部省去积分文字，档内余额已扣款")
	check(hub.find_child("Offer_supply_first", true, false) == null, "购买后卡带离开商品货架")
	await drag_control(hub.find_child("Owned_supply_first", true, false), hub.find_child("CartridgeSlot_main", true, false), true)
	check(hub._installed.main == "supply_first", "已购M2卡带可拖入主线槽")
	check(_native_art(hub.find_child("CartridgeSlot_main", true, false), Vector2(75, 86)), "已插主线显示原画遮去金手指后的尺寸")
	await screenshot("03_task_installed")
	await move_to_shelf_edge(false)
	check(not hub._task_view and hub._installed.main == "supply_first", "鼠标移至左缘切回英雄区和主机区，插槽内容保持")
	await click_control(hub.find_child("NewRunButton", true, false))
	while shell.screen_transition.busy or shell._entering_slot: await process_frame
	await frames()
	var main = shell.main_screen
	check(is_instance_valid(main) and TaskCatalog.selected(main.profile_progress, "main") == "supply_first", "鼠标确认后手动开始携带M2的新局")
	if not is_instance_valid(main): shell.free(); quit(1); return
	var hint = main.get_node_or_null("TaskHint")
	if hint != null:
		await screenshot("04_task_hint")
		while is_instance_valid(hint): await create_timer(0.1).timeout
	await key_escape()
	while main._escape_pause_menu.is_transitioning(): await process_frame
	var task_side: Control = main._escape_pause_menu._tasks
	var home: Control = main._escape_pause_menu._home
	check(task_side.is_visible_in_tree() and home.is_visible_in_tree(), "Esc打开时直接并列显示菜单和本局任务")
	check(not task_side.get_global_rect().intersects(home.get_global_rect()) and Rect2(0, 0, 1280, 720).encloses(task_side.get_global_rect()), "任务侧栏不覆盖菜单且完整位于720p逻辑画布内")
	check(home.find_child("RunTasksButton", true, false) == null and task_side.find_child("TaskHelpBackButton", true, false) == null, "固定展开的任务侧栏没有重复入口或收起按钮")
	await click_control(home.find_child("PauseSettingsButton", true, false))
	await key_escape()
	check(task_side.is_visible_in_tree() and home.is_visible_in_tree(), "从设置返回后任务侧栏仍默认展开")
	check(not main.task_help_text(false).contains("后勤机器人：“"), "任务侧栏只列目标进度奖励，不附带整段剧情脚本")
	await screenshot("05_run_task_page")
	await key_escape()
	while main._escape_pause_menu.is_transitioning(): await process_frame
	check(not main._escape_pause_menu.is_menu_open() and not paused, "一次Esc关闭侧栏及暂停菜单，恢复游戏")
	shell.return_to_start_menu()
	await frames()
	check(shell.run_slots.preview_slot(1).cartridges.main == "supply_first", "进行中的档位显示该局实际选中的M2")
	await _verify_side_art()
	shell.free()
	print("D3-4 UI: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _native_art(parent: Control, expected: Vector2) -> bool:
	if parent == null: return false
	var image: TextureRect = parent.get_node_or_null("CartridgeArt")
	return image != null and image.size == expected and image.texture.get_size() == expected and image.material == null and image.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST


func _verify_side_art() -> void:
	if not await shell.start_slot(2):
		check(false, "支线卡带测试进入独立档位")
		return
	var profile: ProfileProgress = shell.slot_progress
	profile.complete_tutorial(true)
	profile.purchase_catalog_task("supply_first")
	profile.complete_task("supply_first", TaskCatalog.rewards_for("supply_first"))
	profile.credit_once("shelf_art_test", 10000)
	profile.purchase_catalog_task("witch_cauldron")
	var hub: Control = shell._slot_progress_panel
	hub.refresh_tasks()
	await frames()
	await move_to_shelf_edge(true)
	var owned: Control = hub.find_child("Owned_witch_cauldron", true, false)
	check(_native_art(owned, Vector2(75, 95)) and _native_art(hub.find_child("Offer_portable_runes", true, false), Vector2(75, 95)), "待售与已购支线保留原图比例")
	await drag_control(owned, hub.find_child("CartridgeSlot_side", true, false), true)
	check(_native_art(hub.find_child("CartridgeSlot_side", true, false), Vector2(75, 78)), "已插支线保留原画的短卡带轮廓")
	await screenshot("06_native_cartridges")
	await drag_control(hub.find_child("CartridgeSlot_side", true, false), hub.find_child("OwnedTaskShelf", true, false))
	check(hub._installed.side.is_empty() and _native_art(hub.find_child("Owned_witch_cauldron", true, false), Vector2(75, 95)), "取出的支线回到原收纳格")
	check(shell.run_slots.preview_slot(2).cartridges.side.is_empty(), "移除卡带后，磁盘上的档位预览也清空支线")


func move_to_shelf_edge(right: bool) -> void:
	var transform: Transform2D = shell.render_container.get_global_transform_with_canvas()
	var hub: Control = shell._slot_progress_panel
	var start_x: float = hub._rack.position.x
	var motion := InputEventMouseMotion.new()
	motion.position = transform * Vector2(1272 if right else 8, 360)
	root.push_input(motion, true)
	await process_frame
	var saw_intermediate := false
	var target_x: float = hub.TASK_VIEW_X if right else hub.RACK_POSITION.x
	while is_instance_valid(hub._view_tween) and hub._view_tween.is_running():
		saw_intermediate = saw_intermediate or (hub._rack.position.x != start_x and hub._rack.position.x != target_x and hub._shelf_art.modulate.a == 1.0)
		await process_frame
	check(saw_intermediate, "货架连续横移，途中保持亮度")
