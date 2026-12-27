extends SceneTree

## 正式局外场景、真实输入和独立存档。capture输出正常镜头；movie参数可同时交给MovieWriter。
const SCENE := preload("res://scenes/StartMenu.tscn")
const Monitor := preload("res://scripts/ui/arcade_monitor.gd")
const DIR := "/private/tmp/project-card-arcade-polish-test"
const PREVIEWS := "res://docs/previews/arcade_polish_20261226"
var shell: Control
var checks := 0
var failures := 0
var _sample := false
var _frame_ms: Array[float] = []


func _initialize() -> void: _run.call_deferred()


func _process(delta: float) -> bool:
	if _sample: _frame_ms.append(delta * 1000.0)
	return false


func check(ok: bool, message: String) -> void:
	checks += 1
	if ok: print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: " + message)


func frames(count := 3) -> void:
	for i: int in count: await process_frame


func pause(seconds := 0.25) -> void:
	await create_timer(seconds).timeout


func hover(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = shell.render_container.get_global_transform_with_canvas() * at
	root.push_input(event, true)
	await frames()


func mouse(at: Vector2, pressed: bool, key := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.position = shell.render_container.get_global_transform_with_canvas() * at
	event.button_index = key
	event.pressed = pressed
	root.push_input(event, true)
	await frames()


func click(button: Control) -> void:
	var at := button.get_global_rect().get_center()
	await hover(at)
	await mouse(at, true)
	await mouse(at, false)
	await pause(0.65)
	if shell.screen_transition.busy: await shell.screen_transition.finished


func key_escape() -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.pressed = pressed
		root.push_input(event, true)
		await frames()
	await pause(0.6)
	if shell.screen_transition.busy: await shell.screen_transition.finished


func capture(title: String) -> void:
	if not "capture" in OS.get_cmdline_user_args(): return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PREVIEWS))
	root.get_texture().get_image().save_png(PREVIEWS.path_join(title + ".png"))


func _run() -> void:
	create_timer(90).timeout.connect(func(): push_error("局外精修专项超时"); quit(1))
	DirAccess.make_dir_recursive_absolute(DIR)
	var preferences := ConfigFile.new()
	preferences.set_value("settings", "display_mode", 0)
	preferences.save(DIR.path_join("game_preferences.cfg"))
	shell = SCENE.instantiate()
	shell.run_slots.directory = DIR
	for i: int in 3: shell.run_slots.delete_slot(i)
	var profile := ProfileProgress.new()
	check(profile.complete_tutorial(), "临时档通过原接口完成教程")
	check(profile.purchase_catalog_task("supply_first") and profile.complete_task("supply_first", TaskCatalog.rewards_for("supply_first")), "临时档沿前置链开放主支线")
	profile.credit_once("polish_test", 100000)
	check(profile.purchase_catalog_task("witch_cauldron") and profile.purchase_catalog_task("portable_runes") and profile.purchase_catalog_task("deep_survey"), "临时档使用正式任务ID购买卡带")
	profile.select_catalog_tasks("deep_survey", "")
	check(RunSaveService.new().save_checkpoint(shell.run_slots.get_slot_path(0), {"schema_version": RunSaveService.SCHEMA_VERSION, "profile_progress": profile.capture_state()}) == OK, "测试数据只写独立临时目录")
	shell.run_slots.select_slot(0)
	root.add_child(shell)
	await frames(12)
	await hover(Vector2(640, 10))
	await capture("01_slot_picker")
	check(shell.start_menu._machines[0].has_node("SurfaceFinish") and shell.main_screen == null, "正式选档使用精修主机且不创建本局")
	await click(shell.start_menu._slot_buttons[0])
	var hub: Control = shell._slot_progress_panel
	check(hub != null and hub.get_script() == preload("res://scripts/ui/arcade_hub.gd"), "中央机沿原存档路由进入正式大厅")
	if hub == null: quit(1); return
	hub.next_run_seed = 47009 # 实机验收固定抽到矿脉，避免随机预览遮蔽表面层次对比
	hub.refresh_tasks()
	await hover(Vector2(640, 160))
	await pause(0.3)
	await capture("02_hub_heroes")
	var initial: Dictionary = shell.slot_progress.capture_state()
	for node_name: String in ["HubSettingsButton", "GalleryButton", "HubReturnButton"]:
		var button := hub.find_child(node_name, true, false) as Button
		var prop: Control = hub._props[button]
		var origin: Rect2 = button.get_global_rect()
		await hover(origin.get_center())
		await pause(0.25)
		check(prop.amount > 0.99 and button.get_global_rect() == origin, node_name + "悬停反馈到位，命中矩形不移动")
		check(shell.slot_progress.capture_state() == initial and not is_instance_valid(shell._gallery_panel) and not is_instance_valid(shell._settings_panel), node_name + "仅悬停不触发点击或存档变化")
		await capture("03_hover_" + node_name)
		await hover(Vector2(640, 160))
		await pause(0.2)
		check(prop.amount == 0.0 and prop._art.position == Vector2.ZERO, node_name + "移出后回到原稿位置")
		button.grab_focus()
		await pause(0.25)
		check(prop.amount > 0.99, node_name + "键盘与手柄焦点复用实物反馈")
		button.release_focus()
		await pause(0.2)
	var settings := hub.find_child("HubSettingsButton", true, false) as Button
	await click(settings)
	check(shell._settings_panel.visible and hub._props[settings].amount == 0.0, "点击规则书仍打开原设置，切页立即复位背景书脊")
	await key_escape()
	var gallery := hub.find_child("GalleryButton", true, false) as Button
	await click(gallery)
	check(is_instance_valid(shell._gallery_panel) and hub._props[gallery].amount == 0.0, "点击珍藏册仍打开原书，遮罩期间背景实物复位")
	await key_escape()
	await hover(Vector2(640, 160))
	await _verify_labels_and_carry(hub)
	await _switch(hub, true)
	await capture("04_hub_tasks")
	var source := hub.find_child("Owned_witch_cauldron", true, false) as Control
	check(source != null and source.get_node("CartridgeArt").size == Vector2(75, 95), "支线卡带保持原生75×95轮廓")
	await _drag(hub, source, hub.find_child("CartridgeSlot_side", true, false))
	check(hub._installed.side == "witch_cauldron" and hub.find_child("CartridgeSlot_side", true, false).get_node("CartridgeArt").size == Vector2(75, 78), "短卡带沿原规则插入，保留78像素插入态")
	await capture("05_inserted_cartridges")
	check(shell.run_slots.preview_slot(0).cartridges.side == "witch_cauldron", "有效插入沿原存档接口保存类型与路由")
	await _switch(hub, false)
	var power := hub.find_child("HubReturnButton", true, false) as Button
	await hover(power.get_global_rect().get_center())
	await pause(0.3)
	await click(power)
	check(shell.start_menu.visible and shell.slot_progress == null, "电源只在实际点击后返回选档")
	await capture("06_saved_slot")
	await click(shell.start_menu._slot_buttons[0])
	hub = shell._slot_progress_panel
	hub.next_run_seed = 47009 # 重进后继续用同一张正式关卡预览核对物件
	hub.refresh_tasks()
	check(hub._installed.side == "witch_cauldron", "重进档位恢复原卡带配置")
	await hover(Vector2(640, 160))
	_sample = not "movie" in OS.get_cmdline_user_args()
	await pause(1.5)
	await _switch(hub, true)
	await pause(1.5)
	_sample = false
	if not _frame_ms.is_empty():
		_frame_ms.sort()
		print("Frame timing (ms): median=%.2f p95=%.2f max=%.2f samples=%d" % [_frame_ms[_frame_ms.size()/2], _frame_ms[int(_frame_ms.size()*0.95)], _frame_ms[-1], _frame_ms.size()])
	await _verify_independent_artwork(hub)
	shell.free()
	await frames()
	print("Arcade polish: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _switch(hub: Control, right: bool) -> void:
	await hover(Vector2(1272 if right else 8, 360))
	await pause(0.4)
	check(hub._task_view == right and hub._rack.position.x == (hub.TASK_VIEW_X if right else 0.0), "左右切区沿用原货架横移")
	await hover(Vector2(640, 160))


func _verify_labels_and_carry(hub: Control) -> void:
	var hero := hub.find_child("Hero_lyste", true, false) as Control
	var art := hero.get_node("CartridgeArt") as TextureRect
	check(art.has_node("SurfaceFinish") and art.size == Monitor.HERO_ART.lyste.get_size() and art.material == null, "英雄壳细节覆盖原稿，保持原尺寸和原材质")
	await hover(hero.get_global_rect().position + Vector2(12, 48))
	await mouse(hero.get_global_rect().position + Vector2(12, 48), true)
	check(not art.visible and hub._carried_art.has_node("SurfaceFinish") and hub._carried_art.get_parent() == shell, "按下拿起时复用精修外观，原位隐藏并保留窗口携带层")
	await mouse(hero.get_global_rect().position + Vector2(12, 48), false)
	await hover(Vector2(455, 336))
	await pause(0.3)
	await capture("07_carry_hero")
	check(hub._drag.gesture == hub.CarryGesture.CLICK_CARRY, "轻按松手继续携带，悬停实物不触发点击")
	await mouse(Vector2(455, 336), true, MOUSE_BUTTON_RIGHT)
	await mouse(Vector2(455, 336), false, MOUSE_BUTTON_RIGHT)
	await pause(0.4)
	check(hub._drag.is_empty() and art.visible and hub._flights == 0, "右键沿原飞回动画复位卡带")


func _drag(hub: Control, source: Control, destination: Control) -> void:
	var from := source.get_global_rect().get_center()
	var to := destination.get_global_rect().get_center()
	await hover(from)
	await mouse(from, true)
	for i: int in range(1, 25):
		await hover(from.lerp(to, i / 24.0))
	await mouse(to, false)
	await pause(0.4)
	check(hub._drag.is_empty() and hub._flights == 0, "长按拖放结束后只有正式插槽中的一张卡带")


func _verify_independent_artwork(hub: Control) -> void:
	var hero_texture := AtlasTexture.new()
	hero_texture.atlas = Monitor.HERO_ART.six_eyed_raven
	hero_texture.region = Monitor.Finish.HERO_LABEL
	var task_texture := AtlasTexture.new()
	task_texture.atlas = Monitor.TASK_ATLAS
	task_texture.region = Rect2(6 * 75 + 8, 10, 59, 64)
	var artwork: Resource = Monitor.artwork
	artwork.hero_labels["lyste"] = hero_texture
	artwork.task_labels["witch_cauldron"] = task_texture
	var before: Dictionary = shell.slot_progress.capture_state()
	hub.refresh_tasks()
	var side: TextureRect = hub.find_child("CartridgeSlot_side", true, false).get_node("CartridgeArt")
	check(side.get_node("LabelArtwork").position == Vector2(8, 10) and side.get_node("LabelArtwork").get_child(0).texture == task_texture, "支线中央标签独立换图，短壳标签上移8像素")
	var hero: TextureRect = hub.find_child("Hero_lyste", true, false).get_node("CartridgeArt")
	check(hero.get_node("LabelArtwork").get_child(0).texture == hero_texture and not hub.find_child("Hero_six_eyed_raven", true, false).get_node("CartridgeArt").has_node("LabelArtwork"), "英雄按ID独立换图，其他英雄保留原稿")
	var moving: TextureRect = hub._make_moving_art("side", "witch_cauldron", Vector2.ZERO)
	check(moving.get_node("LabelArtwork").get_child(0).texture == task_texture and moving.size == Vector2(75, 95), "拿起短卡带时使用完整壳及同一标签贴图")
	moving.free()
	check(before == shell.slot_progress.capture_state(), "换贴图不改卡带ID、存档或任务状态")
	artwork.hero_labels.clear()
	artwork.task_labels.clear()
	var console_texture := GradientTexture2D.new()
	console_texture.width = 196
	console_texture.height = 16
	artwork.console_label = console_texture
	var machine := Monitor.new()
	root.add_child(machine)
	check(machine.get_node("LabelArtwork").position == Monitor.Finish.CONSOLE_LABEL.position and not machine.has_node("ConsoleNameplate"), "主机中央铭牌使用第三个独立贴图入口")
	machine.free()
	artwork.console_label = null
