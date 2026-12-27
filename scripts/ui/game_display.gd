class_name GameDisplay
extends Control

## 局内按客户区的实际像素绘制。设计、命中和挂在窗口层的控件共用 1280×720 坐标。

enum DisplayMode {
	WINDOW_720P,
	WINDOW_1080P,
	WINDOW_2K,
	ADAPTIVE_FULLSCREEN,
}

const IndicatorGallery := preload("res://scripts/tools/indicator_gallery.gd")
const DESIGN_SIZE := Vector2i(1280, 720)
const CARD_ART_TUNER_SCENE: PackedScene = preload("res://scenes/tools/CardArtTuner.tscn")
const BATTLE_LAB_SCENE: PackedScene = preload("res://scenes/tools/BattleLab.tscn")
const ATTACK_EFFECT_LAB_SCENE: PackedScene = preload("res://scenes/tools/AttackEffectLab.tscn")
const PACK_EFFECT_TUNER_SCENE: PackedScene = preload("res://scenes/tools/PackEffectTuner.tscn")
const PACK_RELIEF_PREVIEW_SCENE: PackedScene = preload("res://scenes/tools/PackReliefPreview.tscn")
const CARD_FONT_LAB_SCENE: PackedScene = preload("res://scenes/tools/CardFontLab.tscn")
const RARE_SHOP_LAB_SCENE: PackedScene = preload("res://scenes/tools/RareShopLab.tscn")
const MAIN_SCENE: PackedScene = preload("res://scenes/Main.tscn")
const CardEffectPopup = preload("res://scripts/ui/card_effect_popup.gd")
const PROFILE_DATA = preload("res://scripts/data/profile_progress.gd")
const GALLERY_SCRIPT = preload("res://scripts/ui/gallery_book.gd")
const ARCADE_HUB_SCRIPT = preload("res://scripts/ui/arcade_hub.gd")
const SLOT_HUB_SCRIPT = preload("res://scripts/ui/slot_hub.gd")
const SLOT_TASK_DEBUG_SCRIPT = preload("res://scripts/ui/slot_task_debug_panel.gd")
const SETTINGS_SCRIPT = preload("res://scripts/ui/game_settings_panel.gd")
const SETTINGS_BOOK_SCRIPT = preload("res://scripts/ui/settings_book.gd")
const PREFERENCES_SCRIPT = preload("res://scripts/data/game_preferences.gd")
const CRT_SHADER = preload("res://shaders/crt_display.gdshader")
const CrtProjection = preload("res://scripts/ui/crt_projection.gd")
const CRT_LAYER := 1025 # Godot 内嵌窗口使用 1024，CRT 需要在整帧合成之后绘制
const RESUME_REVEAL_SECONDS := 0.42 # 载入完成后三段画幅错开切换的时长
const RESUME_PALETTE_HOLD_SECONDS := 1.0 # 画面稳定后保持九色的时间
const RESUME_PALETTE_FADE_SECONDS := 1.0 # 从九色渐变至原色的时间
const SAVE_SERVICE = preload("res://scripts/data/run_save_service.gd")
const START_MENU_SCRIPT = preload("res://scripts/ui/start_menu.gd")
const GAMEPAD_POINTER_SCRIPT := preload("res://scripts/ui/gamepad_pointer.gd")
const SLOT_SERVICE = preload("res://scripts/data/run_slot_service.gd")
const TRANSITION_SCRIPT = preload("res://scripts/ui/screen_transition.gd")
const WINDOW_MODE_TRANSITION_MAX_FRAMES: int = 60 # 等待 macOS 退出全屏的最长帧数
const WINDOW_SIZE_BY_MODE := {
	DisplayMode.WINDOW_720P: Vector2i(1280, 720),
	DisplayMode.WINDOW_1080P: Vector2i(1920, 1080),
	DisplayMode.WINDOW_2K: Vector2i(2560, 1440),
}
const DISPLAY_MODE_LABELS := {
	DisplayMode.WINDOW_720P: "720p 窗口",
	DisplayMode.WINDOW_1080P: "1080p 窗口",
	DisplayMode.WINDOW_2K: "2K 窗口",
	DisplayMode.ADAPTIVE_FULLSCREEN: "自适应全屏",
}

@onready var internal_viewport: SubViewport = %InternalViewport
@onready var design_canvas: Control = %DesignCanvas
@onready var render_container: Control = $WindowCanvas # 窗口控件及外层弹窗使用的逻辑坐标系
@onready var _output: SubViewportContainer = $RenderContainer # 唯一的视口呈现和输入转发节点
@onready var main_screen: Control = get_node_or_null("RenderContainer/InternalViewport/DesignCanvas/Main")
@onready var display_mode_option: OptionButton = %DisplayModeOption
@onready var display_mode_feedback: Label = %DisplayModeFeedback

var current_display_mode: DisplayMode = DisplayMode.WINDOW_1080P
var _window_resize_request_serial: int = 0
var _window_transition_in_progress: bool = false
var _card_texture_tuner: Control
var _card_art_tuner: CardArtTuner
var _battle_lab: BattleLab
var _attack_effect_lab: AttackEffectLab
var _pack_effect_tuner: Control
var _card_font_lab: Control
var _model_viewer: Control
var _decor_editor: Control
var _tuner_source: Control
var _tuner_previous_process_mode: Node.ProcessMode
var _tuner_previous_escape_input: bool
var _rare_shop: Variant
var _rare_shop_previous_main_process_mode: Node.ProcessMode
var _rare_shop_previous_escape_input: bool
var run_slots := SLOT_SERVICE.new()
var start_menu: Control
var _persistence_dialog: AcceptDialog
var screen_transition: CanvasLayer
var _collection_hover_surface: Control
var _hover_prepare_pending := false
static var _materials_warmed := false
var last_startup_timings: Dictionary = {}
var _gallery_panel: Control
var _slot_progress_panel: Control
var _slot_task_debug: Control
var slot_progress: RefCounted
var _slot_checkpoint: Dictionary = {}
var _entering_slot := false
var _quitting := false
var _preferences := PREFERENCES_SCRIPT.new()
var _crt_layer: CanvasLayer
var _crt_material: ShaderMaterial
var _crt_curvature := Vector2.ZERO
var _resume_palette_tween: Tween
var _settings_panel: Control
var _return_to_tool_settings := false
var _paused_hover_card: CardView
var _paused_spell_tray: Control
var _paused_hover_time := 0.0
var _paused_hover_popup: CanvasLayer
var _pointer_in_window := Vector2.INF
var _gamepad_pointer: Node


func _enter_tree() -> void:
	# 外层仅转发暂停中的卡面检视输入；战斗 Main 仍由场景显式设置为 PAUSABLE。
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Main 通过这个分组找到负责窗口映射的显示壳。
	add_to_group(&"game_display_shell")


func _ready() -> void:
	screen_transition = TRANSITION_SCRIPT.new()
	screen_transition.name = "ScreenTransition"
	add_child(screen_transition)
	design_canvas.size = Vector2(DESIGN_SIZE)
	design_canvas.scale = Vector2.ONE
	_warm_first_draw()
	_preferences.path = run_slots.directory.path_join("game_preferences.cfg")
	_preferences.load_settings()
	_setup_crt_overlay()
	_layout_render_container()
	if not resized.is_connected(_on_root_control_resized):
		resized.connect(_on_root_control_resized)
	if is_instance_valid(main_screen) and is_instance_valid(main_screen.battle_volume_slider):
		main_screen.battle_volume_slider.set_value_no_signal(_preferences.volume)
	preload("res://scripts/battle/battle_audio_service.gd").set_master_volume_percent(_preferences.volume)
	_setup_display_mode_option()
	if main_screen == null:
		preload("res://scripts/ui/card_text_display_settings.gd").load_settings(text_settings_path())
		run_slots.load_selection()
		start_menu = START_MENU_SCRIPT.new()
		start_menu.name = "StartMenu"
		start_menu.slots = run_slots
		start_menu.start_requested.connect(_request_start_slot, CONNECT_DEFERRED)
		start_menu.quit_requested.connect(_request_quit, CONNECT_DEFERRED)
		design_canvas.add_child(start_menu)
	else:
		_connect_main_screen()
	var window := get_window()
	window.window_input.connect(_remap_crt_window_input)
	window.mouse_exited.connect(func(): _pointer_in_window = Vector2.INF)
	get_tree().auto_accept_quit = false
	window.close_requested.connect(_request_quit)
	if not window.size_changed.is_connected(_on_root_window_size_changed):
		window.size_changed.connect(_on_root_window_size_changed)
	_gamepad_pointer = GAMEPAD_POINTER_SCRIPT.new()
	_gamepad_pointer.name = "GamepadPointer"
	_gamepad_pointer.setup(internal_viewport, _get_gamepad_gameplay_screen, _get_gamepad_menu)
	add_child(_gamepad_pointer)
	apply_display_mode(_preferences.display_mode as DisplayMode)
	display_mode_option.get_parent().visible = is_instance_valid(main_screen)


func _get_gamepad_gameplay_screen() -> Control:
	if not is_instance_valid(main_screen) or not main_screen.is_visible_in_tree():
		return null
	if main_screen._escape_pause_menu.blocks_gameplay():
		return null
	if is_instance_valid(main_screen.battle_reward_chest):
		return null
	if main_screen._task_dialogue_blocks_input():
		return null
	if is_instance_valid(main_screen._developer_console) and main_screen._developer_console.visible:
		return null
	if screen_transition.busy or is_developer_tool_open() or not get_window().get_embedded_subwindows().is_empty():
		return null
	if is_instance_valid(_settings_panel) and _settings_panel.visible:
		return null
	return main_screen


func _get_gamepad_menu() -> Control:
	if screen_transition.busy: return null
	if is_instance_valid(main_screen) and main_screen._escape_pause_menu.blocks_gameplay():
		return main_screen._escape_pause_menu.active_overlay()
	if is_instance_valid(main_screen) and is_instance_valid(main_screen.battle_reward_chest):
		return main_screen.battle_reward_chest
	for menu: Control in [_card_art_tuner, _card_texture_tuner, _battle_lab, _attack_effect_lab, _pack_effect_tuner, _card_font_lab, _model_viewer, _decor_editor, _rare_shop, _settings_panel, _task_panel, _gallery_panel, _slot_task_debug, _slot_progress_panel]:
		if is_instance_valid(menu) and menu.is_visible_in_tree(): return menu
	if is_instance_valid(start_menu) and start_menu.is_visible_in_tree():
		return start_menu
	return null


func _warm_first_draw() -> void:
	# 兼容渲染器在首次真正绘制时编译。只在启动时离屏画一次，复用正式材质。
	if _materials_warmed or DisplayServer.get_name() == "headless": return
	_materials_warmed = true
	var probe := SubViewport.new()
	probe.name = "FirstDraw"
	probe.size = Vector2i(8, 8)
	probe.own_world_3d = true
	probe.gui_disable_input = true
	probe.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(probe)
	var smoke := ColorRect.new()
	smoke.size = Vector2(probe.size)
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://scripts/ui/event_landing_dust.gd").SMOKE_SHADER
	smoke.material = ink
	probe.add_child(smoke)
	var camera := Camera3D.new()
	camera.position = Vector3(0.5, 2, 0.5)
	camera.rotation.x = -PI * 0.5
	probe.add_child(camera)
	if main_screen == null:
		# 主菜单先准备局外书。局内书需要自己的环境光组合。
		preload("res://scripts/ui/book_leaf_3d.gd").new().prewarm(probe)
	# 取出手弧和飞行段共存的一格，预先编译两套三维笔触及透明合成。没有战斗事件或 Tween。
	var flight := preload("res://scripts/battle/hand_drawn/flight.gd").new()
	probe.add_child(flight)
	flight.configure(&"melee_attack", flight.Catalog.Melee.TIDE, PackedVector2Array([Vector2.ZERO, Vector2(16, 8)]),
			0, BattleAttackEffectProfiles.get_default_profile(&"melee_attack"), .3)
	flight.update_visual(.5, .125)
	var basic := preload("res://scripts/battle/hand_drawn/flight.gd").new()
	probe.add_child(basic)
	basic.configure(&"ranged_attack", basic.Catalog.ACTION_STYLE, PackedVector2Array([Vector2.ZERO, Vector2(16, 8)]),
			0, BattleAttackEffectProfiles.get_default_profile(&"ranged_attack"), .3)
	basic.update_visual(.5, .125)
	# 号角、颅骨和翻书沿用同一着色器。预热两件高面数的共享实体，避免开场首帧建模。
	for key: StringName in [&"rush", &"last_wish"]:
		var prop := preload("res://scripts/battle/hand_drawn/keyword_props_3d.gd").new(key, basic.Catalog.life(key))
		probe.add_child(prop)
		prop.sample(.4)
	RenderingServer.frame_post_draw.connect(probe.queue_free, CONNECT_ONE_SHOT)


func _connect_main_screen() -> void:
	_layout_render_container()
	main_screen.visibility_changed.connect(_apply_crt_preference)
	main_screen.visibility_changed.connect(_layout_render_container)
	main_screen.profile_stage_changed.connect(_refresh_slot_progress_panel, CONNECT_DEFERRED)
	main_screen.card_pack_presentation_changed.connect(_on_card_pack_presentation_changed)
	main_screen._escape_pause_menu.modal_visibility_changed.connect(_on_card_pack_presentation_changed.bind(false))
	main_screen._escape_pause_menu.main_menu_requested.connect(return_to_start_menu.bind(true), CONNECT_DEFERRED)
	main_screen._escape_pause_menu.abandon_requested.connect(_abandon_slot_run, CONNECT_DEFERRED)
	main_screen._escape_pause_menu.find_child("ReturnToMainMenuButton", true, false).visible = start_menu != null
	queue_collection_hover()


func get_collection_hover_surface() -> Control:
	if not is_instance_valid(_collection_hover_surface):
		_collection_hover_surface = load("res://scripts/ui/collection_card_hover.gd").new()
		_collection_hover_surface.name = "CollectionHoverSurface"
		# 在窗口上层绘制收藏悬停面；显示模式菜单和转场仍在上层。
		add_child(_collection_hover_surface)
	return _collection_hover_surface


func queue_collection_hover() -> void:
	if _hover_prepare_pending: return
	if is_instance_valid(_collection_hover_surface) and is_instance_valid(_collection_hover_surface.get("card")): return
	_hover_prepare_pending = true
	_prepare_collection_hover.call_deferred()


func _prepare_collection_hover() -> void:
	_hover_prepare_pending = false
	if not is_instance_valid(main_screen): return
	if not main_screen.startup_complete:
		if not main_screen.startup_completed.is_connected(queue_collection_hover):
			main_screen.startup_completed.connect(queue_collection_hover, CONNECT_ONE_SHOT)
		return
	for slot: Control in main_screen._get_collection_card_slots():
		var view := slot.get_child(0) as CardView if slot.get_child_count() > 0 else null
		if view != null and view.get_owned_card() != null:
			get_collection_hover_surface().call("prewarm_collection", view)
			break


func change_screen(action: Callable, show_loading: bool = false) -> void:
	await screen_transition.change(action, show_loading)


func _request_start_slot(index: int) -> void:
	match start_menu.entry_stage(index):
		"empty", "hub":
			await screen_transition.play_in_place(start_slot.bind(index, true, true))
		"active":
			await screen_transition.play_in_place(_resume_slot.bind(index))
		_:
			await screen_transition.change(start_slot.bind(index, true), false, start_menu.play_entry.bind(index))


func _close_slot_book() -> void:
	if not is_instance_valid(main_screen) or not main_screen.is_visible_in_tree(): return
	# Esc 菜单已经把镜头带到收藏区。直接在战场关窗口时，不拉动镜头或把书提到屏幕上。
	if not main_screen.world_content.position.is_equal_approx(-main_screen.COLLECTION_VIEW_ORIGIN): return
	if main_screen._collection_book.openness == 0.0: return
	if is_instance_valid(main_screen._view_tween): main_screen._view_tween.kill()
	main_screen._escape_pause_menu.close_menu()
	main_screen._clear_page_turn_overlay()
	await main_screen._collection_book.close_on_table()


func _resume_slot(index: int) -> void:
	await start_menu.play_entry(index)
	var preview: ImageTexture
	if DisplayServer.get_name() != "headless":
		# 留住显像管实际绘制的最后一帧，用于与恢复后的局内画面作分段切换。
		await RenderingServer.frame_post_draw
		preview = ImageTexture.create_from_image(internal_viewport.get_texture().get_image())
	if not await start_slot(index, true) or not is_instance_valid(main_screen):
		return
	_crt_material.set_shader_parameter("resume_preview", preview)
	_set_resume_palette(1.0)
	_set_resume_reveal(0.0)
	_apply_crt_preference()
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		# 跨过首帧渲染对应的长帧步长，保证短转场有足够帧数呈现。
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
	var reveal := create_tween().set_ignore_time_scale(true)
	reveal.tween_method(_set_resume_reveal, 0.0, 1.0, RESUME_REVEAL_SECONDS)
	await reveal.finished
	_crt_material.set_shader_parameter("resume_preview", null)
	# 个别教学存档直接恢复在收藏区，等显像完成才展开。战场开局留到首次下移。
	if main_screen.current_world_view == main_screen.WorldView.COLLECTION:
		main_screen.set_world_view(main_screen.WorldView.COLLECTION)
		if is_instance_valid(main_screen._view_tween): await main_screen._view_tween.finished
	_resume_palette_tween = create_tween().set_ignore_time_scale(true)
	_resume_palette_tween.tween_interval(RESUME_PALETTE_HOLD_SECONDS)
	_resume_palette_tween.tween_method(_set_resume_palette, 1.0, 0.0, RESUME_PALETTE_FADE_SECONDS)


func start_slot(index: int, staged: bool = false, animate_hub: bool = false) -> bool:
	if slot_progress != null or is_instance_valid(main_screen) or _entering_slot or run_slots.get_slot_path(index).is_empty(): return false
	_entering_slot = true
	var path := run_slots.get_slot_path(index)
	var selected_error := run_slots.select_slot(index)
	if selected_error != OK: return _slot_entry_failed("无法保存存档选择（%d）" % selected_error)
	var service := SAVE_SERVICE.new()
	slot_progress = PROFILE_DATA.new()
	if run_slots.has_slot(index):
		var loaded := service.load_checkpoint(path)
		if not loaded.get("success", false): return _slot_entry_failed("存档无法读取，原文件已保留。")
		_slot_checkpoint = loaded.checkpoint
		if _slot_checkpoint.has("profile_progress"):
			if not _slot_checkpoint.profile_progress is Dictionary or not slot_progress.restore_state(_slot_checkpoint.profile_progress):
				return _slot_entry_failed("存档局外数据无法读取，原文件已保留。")
		else:
			# Demo2旧档始终交给Main的既有迁移流程，不把它误当成新大厅。
			slot_progress.start_run()
	else:
		slot_progress.profile.tutorial.skip_eligible_at_creation = run_slots.can_skip_tutorial()
		_slot_checkpoint = {"schema_version": SAVE_SERVICE.SCHEMA_VERSION, "profile_progress": slot_progress.capture_state()}
		if service.save_checkpoint(path, _slot_checkpoint) != OK: return _slot_entry_failed("新存档无法保存，请检查存储空间或权限。")
	if slot_progress.run.stage == "active":
		if not await _create_run_screen(path, true, staged): return _slot_entry_failed("本局无法读取，原文件已保留。")
	var used_error := run_slots.mark_slot_used(index)
	if used_error != OK: return _slot_entry_failed("无法记住当前存档（%d），请重试。" % used_error)
	var arrival_monitor: Control
	if animate_hub and slot_progress.run.stage == "hub":
		arrival_monitor = await start_menu.move_to_hub(index)
	start_menu.hide()
	_refresh_slot_progress_panel(arrival_monitor)
	if arrival_monitor != null:
		await _slot_progress_panel.reveal_arrival()
	_entering_slot = false
	return true


func _create_run_screen(path: String, restore: bool, staged: bool) -> bool:
	var began := Time.get_ticks_usec()
	main_screen = MAIN_SCENE.instantiate()
	last_startup_timings = {"instantiate_ms": (Time.get_ticks_usec() - began) / 1000.0}
	main_screen.name = "Main"
	main_screen.short_maze_enabled = true
	main_screen.initialize_maze_run_on_ready = not restore
	if not restore and _slot_progress_panel is ARCADE_HUB_SCRIPT:
		main_screen.maze_seed = _slot_progress_panel.next_run_seed
	main_screen.frame_budgeted_startup = staged
	main_screen.run_save_path = path
	main_screen.profile_progress.restore_state(slot_progress.capture_state())
	if restore:
		main_screen.hide()
	began = Time.get_ticks_usec()
	design_canvas.add_child(main_screen)
	if not main_screen.startup_complete:
		await main_screen.startup_completed
		await get_tree().process_frame
	last_startup_timings["initialize_ms"] = (Time.get_ticks_usec() - began) / 1000.0
	began = Time.get_ticks_usec()
	var success: bool = main_screen.load_run_from_path(path) if restore else main_screen.save_run_to_path(path) == OK
	last_startup_timings["restore_or_save_ms"] = (Time.get_ticks_usec() - began) / 1000.0
	if not success:
		_dispose_run_screen()
		return false
	slot_progress = main_screen.profile_progress
	_connect_main_screen()
	main_screen.maze_controller.show_task_hint.call_deferred()
	if staged: main_screen._capture_startup_runtime_snapshot()
	return true


func _dispose_run_screen() -> void:
	if is_instance_valid(_collection_hover_surface): _collection_hover_surface.release_collection()
	if is_instance_valid(main_screen):
		# 先让共用桌面、卡牌和子视口退出场景，再统一释放它们引用的材质。
		design_canvas.remove_child(main_screen)
		main_screen.queue_free()
	main_screen = null


func _slot_entry_failed(message: String) -> bool:
	_dispose_run_screen()
	slot_progress = null
	_slot_checkpoint.clear()
	_entering_slot = false
	start_menu.show_error(message)
	return false


func start_new_slot_run(staged: bool = false, tasks: Array[String] = []) -> bool:
	if slot_progress == null or slot_progress.run.stage != "hub" or _entering_slot: return false
	var before: Dictionary = slot_progress.capture_state()
	if not tasks.is_empty() and not slot_progress.select_catalog_tasks(tasks[0], tasks[1]): return false
	_entering_slot = true
	_dispose_run_screen()
	var success := await _create_run_screen(run_slots.get_slot_path(run_slots.selected_slot), false, staged)
	_entering_slot = false
	if not success:
		slot_progress.restore_state(before)
		_show_persistence_error("新一局保存失败，原局外进度已保留，请重试。")
	else:
		_refresh_slot_progress_panel()
	return success


func return_to_start_menu(animate := false) -> void:
	if start_menu == null or slot_progress == null or _entering_slot or screen_transition.busy: return
	if not _save_active_run(): return
	if animate:
		# 成功保存后才合书。遮黑前保留旧场景，直到书在原位扣好。
		await screen_transition.change(_show_start_menu, false, _close_slot_book)
	else:
		_show_start_menu()


func _show_start_menu() -> void:
	if is_instance_valid(main_screen):
		main_screen._escape_pause_menu.close_menu()
		_dispose_run_screen()
	get_tree().paused = false
	_close_slot_task_debug()
	_close_task_shop()
	_clear_gallery()
	if is_instance_valid(_slot_progress_panel):
		_slot_progress_panel.hide()
		_slot_progress_panel.queue_free()
		_slot_progress_panel = null
	if is_instance_valid(_settings_panel): _settings_panel.hide()
	slot_progress = null
	_slot_checkpoint.clear()
	_on_card_pack_presentation_changed(false)
	start_menu.reset()
	_apply_crt_preference()
	_layout_render_container()


func _save_active_run(exiting: bool = false) -> bool:
	if slot_progress == null and not is_instance_valid(main_screen): return true
	var error: int
	if is_instance_valid(main_screen):
		if main_screen._developer_event_test.is_active():
			var restore_error: String = main_screen._developer_event_test.stop()
			if not restore_error.is_empty():
				# 退出可保留磁盘上的原档和测试快照，测试局数据不能写回正式存档。
				if exiting:
					push_warning(restore_error)
					return true
				_show_persistence_error(restore_error)
				return false
			slot_progress = main_screen.profile_progress
		error = main_screen.save_run_to_path(main_screen.run_save_path)
	else:
		var next := _slot_checkpoint.duplicate(true)
		next.profile_progress = slot_progress.capture_state()
		error = SAVE_SERVICE.new().save_checkpoint(run_slots.get_slot_path(run_slots.selected_slot), next)
		if error == OK: _slot_checkpoint = next
	if error == OK: return true
	_show_persistence_error("保存失败（错误码 %d），请检查存储空间或文件权限后重试。" % error)
	return false


func _show_persistence_error(message: String) -> void:
	if not is_instance_valid(_persistence_dialog):
		_persistence_dialog = AcceptDialog.new()
		_persistence_dialog.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_persistence_dialog)
	_persistence_dialog.dialog_text = message
	_persistence_dialog.popup_centered()


func _request_quit() -> void:
	if _quitting: return
	_quitting = true
	if screen_transition.busy:
		await screen_transition.finished
	if _save_active_run(true):
		if slot_progress != null:
			await screen_transition.play_in_place(_close_slot_book)
		get_tree().quit()
	else:
		_quitting = false


func _on_card_pack_presentation_changed(active: bool) -> void:
	# 完整4倍包装的封口靠近窗口顶部，外层倍率菜单不能挡住撕包输入。
	display_mode_option.get_parent().visible = (
		not active and is_instance_valid(main_screen) and main_screen.visible
		and not main_screen._escape_pause_menu.blocks_gameplay()
		and not is_instance_valid(main_screen._card_pack_opening)
		and not is_instance_valid(main_screen._sticker_pack_opening)
	)


func _get_battle_table_for_paused_input() -> Control:
	if is_battle_lab_open(): return _battle_lab.get_visible_trial_table()
	if is_developer_tool_open(): return null
	return main_screen


func _process(delta: float) -> void:
	var card: CardView
	var spell_tray: Control
	if get_tree().paused and _pointer_in_window.is_finite() and not _gamepad_pointer._active and not screen_transition.busy:
		var table := _get_battle_table_for_paused_input()
		if is_instance_valid(table) and table.can_hover_paused_battle():
			var pointer := render_container.get_global_transform_with_canvas().affine_inverse() * _pointer_in_window
			var display_controls := display_mode_option.get_parent() as Control
			if Rect2(Vector2.ZERO, render_container.size).has_point(pointer) and not (display_controls.visible and display_controls.get_global_rect().has_point(_pointer_in_window)):
				spell_tray = table.find_paused_spell_tray_at(pointer)
				card = spell_tray.hover_at(pointer) if spell_tray != null else table.find_battle_card_at(pointer)
	if spell_tray != _paused_spell_tray:
		if is_instance_valid(_paused_spell_tray): _paused_spell_tray.clear_hover_card()
		_paused_spell_tray = spell_tray
	if card != _paused_hover_card or card == null:
		if is_instance_valid(_paused_hover_popup): _paused_hover_popup.hide_card(null, &"paused_battle")
		_paused_hover_card = card
		_paused_hover_time = 0.0
	if card == null: return
	_paused_hover_time += delta
	if _paused_hover_time < card.hover_effect_delay_seconds: return
	if not is_instance_valid(_paused_hover_popup): _paused_hover_popup = CardEffectPopup.shared(get_tree())
	_paused_hover_popup.show_card(card, null, true)


func _input(event: InputEvent) -> void:
	if screen_transition.busy: return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F2:
		if is_instance_valid(_slot_task_debug):
			_close_slot_task_debug()
			get_viewport().set_input_as_handled()
			return
		if _can_edit_slot_tasks():
			_open_slot_task_debug()
			get_viewport().set_input_as_handled()
			return
	var arcade := _slot_progress_panel if is_instance_valid(_slot_progress_panel) and _slot_progress_panel.is_visible_in_tree() and _slot_progress_panel.has_method("handle_cartridge_pointer") else null
	if event is InputEventMouse:
		_pointer_in_window = event.position
		if arcade != null:
			var point: Vector2 = render_container.get_global_transform_with_canvas().affine_inverse() * event.position
			if arcade.handle_cartridge_pointer(event, point):
				get_viewport().set_input_as_handled()
				return
	if event is InputEventMouseButton and event.pressed:
		_paused_hover_time = 0.0
	if event.is_action_pressed("ui_cancel"):
		if is_instance_valid(_slot_task_debug):
			_close_slot_task_debug()
			get_viewport().set_input_as_handled()
			return
		if is_instance_valid(_settings_panel) and _settings_panel.visible:
			if not _settings_panel.close_subpage(): _request_close_settings()
			get_viewport().set_input_as_handled()
			return
		if is_developer_tool_open():
			if is_battle_lab_open() and _battle_lab.close_lineup_layer():
				get_viewport().set_input_as_handled()
				return
			if is_card_art_tuner_open(): change_screen(close_card_art_tuner)
			elif is_battle_lab_open(): change_screen(close_battle_lab)
			elif is_attack_effect_lab_open(): change_screen(close_attack_effect_lab)
			return
		if is_instance_valid(_task_panel):
			_close_task_shop()
			get_viewport().set_input_as_handled()
			return
		if is_instance_valid(_gallery_panel):
			if not _gallery_panel.dismiss_top(): _request_close_gallery()
			get_viewport().set_input_as_handled()
			return
		if is_instance_valid(_slot_progress_panel) and _slot_progress_panel.visible:
			if arcade != null and arcade.cancel_cartridge():
				get_viewport().set_input_as_handled()
				return
			if slot_progress.run.stage != "hub" and _slot_progress_panel.close_inspection():
				get_viewport().set_input_as_handled()
				return
			return_to_start_menu(true)
			get_viewport().set_input_as_handled()
			return
	if not get_tree().paused or not event is InputEventMouseButton:
		return
	var mouse_event := event as InputEventMouseButton
	if mouse_event.button_index != MOUSE_BUTTON_RIGHT or not mouse_event.pressed:
		return
	var table := _get_battle_table_for_paused_input()
	if not is_instance_valid(table): return
	var internal_position := (
		render_container.get_global_transform_with_canvas().affine_inverse()
		* mouse_event.position
	)
	if table.open_paused_card_inspection_at(internal_position):
		get_viewport().set_input_as_handled()


func _remap_crt_window_input(event: InputEvent) -> void:
	if _crt_curvature == Vector2.ZERO or not is_visible_in_tree(): return
	if not (event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventGesture): return
	# window_input 在 Godot 的悬停、控件命中和 SubViewport 转发之前发出。
	var window := get_window()
	var to_window := window.get_final_transform()
	var to_viewport := to_window.affine_inverse()
	var frame_size := window.get_visible_rect().size
	if frame_size.x <= 0.0 or frame_size.y <= 0.0: return
	var point: Vector2 = event.position
	var source := to_window * CrtProjection.to_source(to_viewport * point, frame_size, _crt_curvature)
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		var previous: Vector2 = to_viewport * (point - event.relative)
		event.relative = source - to_window * CrtProjection.to_source(previous, frame_size, _crt_curvature)
	event.position = source
	if event is InputEventMouse: event.global_position = source


func apply_display_mode(mode: DisplayMode) -> void:
	if Engine.is_embedded_in_editor():
		display_mode_option.disabled = true
		display_mode_feedback.text = "编辑器嵌入模式：关闭“下次运行游戏时嵌入”后重新运行"
		display_mode_feedback.visible = true
		return
	current_display_mode = mode
	_window_resize_request_serial += 1
	_window_transition_in_progress = true
	_select_option_without_signal(mode)
	if DisplayServer.get_name() == "headless":
		_window_transition_in_progress = false
		return
	var window := get_window()
	window.unresizable = true
	if mode == DisplayMode.ADAPTIVE_FULLSCREEN:
		display_mode_feedback.visible = false
		window.mode = Window.MODE_FULLSCREEN
		call_deferred("_verify_fullscreen_mode", _window_resize_request_serial, 0)
		return
	display_mode_feedback.visible = false
	window.mode = Window.MODE_WINDOWED
	# macOS 退出全屏是异步过程；下一帧再写窗口客户区尺寸，避免系统过渡覆盖它。
	call_deferred("_apply_windowed_size", mode, _window_resize_request_serial, 0)


func get_window_size_for_mode(mode: DisplayMode) -> Vector2i:
	return WINDOW_SIZE_BY_MODE.get(mode, Vector2i.ZERO) as Vector2i


func _setup_display_mode_option() -> void:
	display_mode_option.clear()
	for mode: DisplayMode in [
		DisplayMode.WINDOW_720P,
		DisplayMode.WINDOW_1080P,
		DisplayMode.WINDOW_2K,
		DisplayMode.ADAPTIVE_FULLSCREEN,
	]:
		display_mode_option.add_item(DISPLAY_MODE_LABELS[mode], mode)
	display_mode_option.tooltip_text = "固定窗口尺寸；窗口边缘不可拖动调整"
	display_mode_option.item_selected.connect(_on_display_mode_selected)


func _select_option_without_signal(mode: DisplayMode) -> void:
	if not is_instance_valid(display_mode_option):
		return
	for item_index: int in display_mode_option.item_count:
		if display_mode_option.get_item_id(item_index) == mode:
			display_mode_option.select(item_index)
			return


func _on_display_mode_selected(item_index: int) -> void:
	change_display_preference(display_mode_option.get_item_id(item_index))


func _apply_windowed_size(mode: DisplayMode, request_serial: int, attempt: int) -> void:
	if current_display_mode != mode or request_serial != _window_resize_request_serial:
		return
	var window := get_window()
	if window.mode != Window.MODE_WINDOWED:
		if attempt < WINDOW_MODE_TRANSITION_MAX_FRAMES:
			await get_tree().process_frame
			_apply_windowed_size(mode, request_serial, attempt + 1)
		else:
			_window_transition_in_progress = false
			display_mode_feedback.text = "退出全屏未完成，请稍后重试"
			display_mode_feedback.visible = true
		return
	window.size = WINDOW_SIZE_BY_MODE[mode]
	_window_transition_in_progress = false
	_select_option_without_signal(mode)
	call_deferred("_center_window")


func _verify_fullscreen_mode(request_serial: int, attempt: int) -> void:
	if request_serial != _window_resize_request_serial:
		return
	var window := get_window()
	if window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]:
		_window_transition_in_progress = false
		current_display_mode = DisplayMode.ADAPTIVE_FULLSCREEN
		_select_option_without_signal(current_display_mode)
		display_mode_feedback.visible = false
		return
	if attempt < WINDOW_MODE_TRANSITION_MAX_FRAMES:
		await get_tree().process_frame
		_verify_fullscreen_mode(request_serial, attempt + 1)
		return
	# 原生窗口请求未被系统接受时，恢复真实档位，不把请求当作成功。
	_window_transition_in_progress = false
	current_display_mode = _get_windowed_mode_for_size(window.size)
	_select_option_without_signal(current_display_mode)
	display_mode_feedback.text = "系统尚未进入全屏，请稍后重试"
	display_mode_feedback.visible = true


func _on_root_window_size_changed() -> void:
	_layout_render_container()
	if _window_transition_in_progress or DisplayServer.get_name() == "headless":
		return
	call_deferred("_sync_display_mode_from_actual_window")


func _on_root_control_resized() -> void:
	_layout_render_container()


func _layout_render_container() -> void:
	if not is_instance_valid(render_container) or size.x < 2.0 or size.y < 2.0: return
	var in_game := is_instance_valid(main_screen) and main_screen.is_visible_in_tree()
	var fit := size / Vector2(DESIGN_SIZE)
	var content := (Vector2(DESIGN_SIZE) * minf(fit.x, fit.y)).round()
	var density := content / Vector2(DESIGN_SIZE)
	render_container.position = ((size - content) * 0.5).floor()
	render_container.scale = density
	# size_2d_override_stretch 在绘制前映射逻辑坐标，Godot 将同一变换逆用于输入。
	# 展厅打开时来源页面隐藏，仍按实际像素绘制。大厅与选档沿用原始画幅。
	var native_output := in_game or _model_viewer is IndicatorGallery
	var target := Vector2i(content) if native_output else DESIGN_SIZE
	if internal_viewport.size != target:
		internal_viewport.size = target
	_output.size = Vector2(target)
	_output.scale = Vector2.ONE if native_output else density
	_output.position = render_container.position
	# 兼容渲染器支持 3D 多重采样。只处理桌面轮廓，不对上层像素画和文字做全屏混色。
	if in_game:
		var smooth := _preferences.pixel_edge_aa and not density.is_equal_approx(density.round())
		var table := main_screen.get_node("WorldContent/WoodWorld/Table") as SubViewport
		var samples := Viewport.MSAA_2X if smooth else Viewport.MSAA_DISABLED
		if table.msaa_3d != samples:
			table.msaa_3d = samples
			table.render_target_update_mode = SubViewport.UPDATE_ONCE
	_crt_material.set_shader_parameter("output_scale", density.y)


func _setup_crt_overlay() -> void:
	_crt_layer = CanvasLayer.new()
	_crt_layer.name = "CRTOverlay"
	_crt_layer.layer = CRT_LAYER
	add_child(_crt_layer)
	var surface := ColorRect.new()
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crt_material = ShaderMaterial.new()
	_crt_material.shader = CRT_SHADER
	_crt_material.set_shader_parameter("resume_palette", 0.0)
	_set_resume_reveal(1.0)
	surface.material = _crt_material
	_crt_layer.add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_apply_crt_preference()


func _apply_crt_preference() -> void:
	var in_game := is_instance_valid(main_screen) and main_screen.is_visible_in_tree()
	if not in_game and _resume_palette_tween != null:
		_resume_palette_tween.kill()
		_resume_palette_tween = null
		_crt_material.set_shader_parameter("resume_palette", 0.0)
	var strength: float = _preferences.crt_strength * 0.01 if _preferences.crt_enabled and in_game else 0.0
	_crt_curvature = CrtProjection.MAX_CURVATURE * strength
	_crt_layer.visible = in_game and (strength > 0.0 or _crt_material.get_shader_parameter("resume_palette") > 0.0)
	_crt_material.set_shader_parameter("scanline_strength", strength)
	_crt_material.set_shader_parameter("curvature", _crt_curvature)


func _set_resume_reveal(progress: float) -> void:
	_crt_material.set_shader_parameter("resume_reveal", progress)


func _set_resume_palette(amount: float) -> void:
	_crt_material.set_shader_parameter("resume_palette", amount)
	if amount == 0.0:
		_resume_palette_tween = null
		_apply_crt_preference()


func _sync_display_mode_from_actual_window() -> void:
	if _window_transition_in_progress:
		return
	var window := get_window()
	current_display_mode = (
		DisplayMode.ADAPTIVE_FULLSCREEN
		if window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
		else _get_windowed_mode_for_size(window.size)
	)
	_select_option_without_signal(current_display_mode)


func is_developer_tool_open() -> bool:
	return is_card_texture_tuner_open() or is_card_art_tuner_open() or is_battle_lab_open() or is_attack_effect_lab_open() or is_pack_effect_tuner_open() or is_card_font_lab_open() or is_instance_valid(_model_viewer) or is_instance_valid(_decor_editor)


func open_developer_tool(tool: StringName, source: Control = null) -> void:
	match tool:
		&"card_texture_tuner": open_card_texture_tuner(source)
		&"card_art_tuner": open_card_art_tuner(source)
		&"battle_lab": open_battle_lab(source)
		&"attack_effect_lab": open_attack_effect_lab(source)
		&"pack_effect_tuner", &"pack_relief_preview": open_pack_effect_tuner(source, tool == &"pack_relief_preview")
		&"card_font_lab": open_card_font_lab(source)
		&"dice_model_viewer": _open_model_viewer(preload("res://scenes/tools/DiceModelViewer.tscn"), source)
		&"indicator_gallery": _open_model_viewer(preload("res://scenes/tools/IndicatorGallery.tscn"), source)
		&"event_decor_editor": open_decor_editor(source)
		&"hero_piece_gallery": _open_model_viewer(preload("res://scenes/tools/HeroPieceGallery.tscn"), source)


func _on_settings_tool_requested(tool: StringName) -> void:
	if screen_transition.busy or is_developer_tool_open(): return
	_settings_panel.hide()
	_return_to_tool_settings = true
	change_screen(open_developer_tool.bind(tool), true)


func open_card_texture_tuner(source: Control = null) -> void:
	if is_developer_tool_open(): return
	_suspend_tuner_source(source)
	_card_texture_tuner = preload("res://scenes/tools/CardTextureTuner.tscn").instantiate()
	_card_texture_tuner.close_requested.connect(func(): change_screen(close_card_texture_tuner))
	design_canvas.add_child(_card_texture_tuner)


func close_card_texture_tuner() -> void:
	if is_instance_valid(_card_texture_tuner): _card_texture_tuner.queue_free()
	_card_texture_tuner = null
	_restore_tuner_source()


func is_card_texture_tuner_open() -> bool:
	return is_instance_valid(_card_texture_tuner)


func open_card_art_tuner(source: Control = null) -> void:
	if is_developer_tool_open(): return
	_suspend_tuner_source(source)
	_card_art_tuner = CARD_ART_TUNER_SCENE.instantiate() as CardArtTuner
	_card_art_tuner.name = "CardArtTuner"
	_card_art_tuner.card_resource_saved.connect(_on_card_resource_saved)
	design_canvas.add_child(_card_art_tuner)
	_card_art_tuner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _on_card_resource_saved(card: CardData) -> void:
	if not is_instance_valid(main_screen): return
	# 保存后更新现有卡面；准备态重算预览，不重建正在进行的战斗。
	for view: CardView in get_tree().get_nodes_in_group(&"card_views"):
		if not main_screen.is_ancestor_of(view) or view.card_data == null or view.card_data.id != card.id: continue
		if view.card_data != card:
			view.card_data.display_name = card.display_name
			view.card_data.background_style = card.background_style
			view.card_data.background_offsets = card.background_offsets.duplicate()
			view.card_data.art_offset = card.art_offset
			view.card_data.art_finish_offsets = card.art_finish_offsets.duplicate()
		view.set_card_data(view.card_data)
	if main_screen.current_phase == main_screen.GamePhase.PREPARE:
		main_screen._refresh_preparation_effect_preview()


func close_card_art_tuner() -> void:
	if is_instance_valid(_card_art_tuner):
		_card_art_tuner.queue_free()
	_card_art_tuner = null
	_restore_tuner_source()


func is_card_art_tuner_open() -> bool:
	return is_instance_valid(_card_art_tuner)


func open_battle_lab(source: Control = null) -> void:
	if is_developer_tool_open(): return
	_suspend_tuner_source(source)
	_battle_lab = BATTLE_LAB_SCENE.instantiate() as BattleLab
	_battle_lab.name = "BattleLab"
	design_canvas.add_child(_battle_lab)
	_battle_lab.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_battle_lab.close_requested.connect(change_screen.bind(close_battle_lab))


func close_battle_lab() -> void:
	if is_instance_valid(_battle_lab):
		_battle_lab.queue_free()
	_battle_lab = null
	_restore_tuner_source()


func is_battle_lab_open() -> bool:
	return is_instance_valid(_battle_lab)


func open_attack_effect_lab(source: Control = null) -> void:
	if is_developer_tool_open(): return
	_suspend_tuner_source(source)
	_attack_effect_lab = ATTACK_EFFECT_LAB_SCENE.instantiate() as AttackEffectLab
	_attack_effect_lab.name = "AttackEffectLab"
	design_canvas.add_child(_attack_effect_lab)
	_attack_effect_lab.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_attack_effect_lab.close_requested.connect(change_screen.bind(close_attack_effect_lab))


func close_attack_effect_lab() -> void:
	if is_instance_valid(_attack_effect_lab):
		_attack_effect_lab.queue_free()
	_attack_effect_lab = null
	_restore_tuner_source()


func is_attack_effect_lab_open() -> bool:
	return is_instance_valid(_attack_effect_lab)


func open_pack_effect_tuner(source: Control = null, relief_preview: bool = false) -> void:
	if is_developer_tool_open(): return
	_suspend_tuner_source(source)
	_pack_effect_tuner = (PACK_RELIEF_PREVIEW_SCENE if relief_preview else PACK_EFFECT_TUNER_SCENE).instantiate()
	_pack_effect_tuner.close_requested.connect(change_screen.bind(close_pack_effect_tuner), CONNECT_DEFERRED)
	design_canvas.add_child(_pack_effect_tuner)
	if relief_preview:
		_pack_effect_tuner.fit_to_host(Vector2(DESIGN_SIZE))
	else:
		_pack_effect_tuner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_on_card_pack_presentation_changed(true)


func _suspend_tuner_source(source: Control) -> void:
	_tuner_source = source
	if not is_instance_valid(_tuner_source):
		if is_instance_valid(main_screen) and main_screen.visible: _tuner_source = main_screen
		elif is_instance_valid(_slot_progress_panel) and _slot_progress_panel.visible: _tuner_source = _slot_progress_panel
		else: _tuner_source = start_menu
	_tuner_previous_process_mode = _tuner_source.process_mode
	if _tuner_source.has_method("_on_escape_pause_menu_requested"):
		_tuner_previous_escape_input = _tuner_source._escape_pause_menu.is_processing_input()
		_tuner_source._escape_pause_menu.set_process_input(false)
	_tuner_source.process_mode = Node.PROCESS_MODE_DISABLED
	_tuner_source.hide()


func close_pack_effect_tuner() -> void:
	if not is_pack_effect_tuner_open(): return
	_pack_effect_tuner.prepare_close()
	design_canvas.remove_child(_pack_effect_tuner)
	_pack_effect_tuner.queue_free()
	_pack_effect_tuner = null
	_restore_tuner_source()


func _restore_tuner_source() -> void:
	_tuner_source.process_mode = _tuner_previous_process_mode
	if _tuner_source.has_method("_on_escape_pause_menu_requested"):
		_tuner_source._escape_pause_menu.set_process_input(_tuner_previous_escape_input)
	_tuner_source.show()
	_tuner_source = null
	_on_card_pack_presentation_changed(false)
	if _return_to_tool_settings:
		_return_to_tool_settings = false
		_show_settings()


func is_pack_effect_tuner_open() -> bool:
	return is_instance_valid(_pack_effect_tuner)


func open_card_font_lab(source: Control = null) -> void:
	if is_developer_tool_open(): return
	_suspend_tuner_source(source)
	_card_font_lab = CARD_FONT_LAB_SCENE.instantiate()
	_card_font_lab.close_requested.connect(change_screen.bind(close_card_font_lab), CONNECT_DEFERRED)
	design_canvas.add_child(_card_font_lab)
	_card_font_lab.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func close_card_font_lab() -> void:
	if not is_card_font_lab_open(): return
	_card_font_lab.prepare_close()
	design_canvas.remove_child(_card_font_lab)
	_card_font_lab.queue_free()
	_card_font_lab = null
	_restore_tuner_source()


func is_card_font_lab_open() -> bool:
	return is_instance_valid(_card_font_lab)


func open_decor_editor(source: Control = null) -> void:
	if is_developer_tool_open(): return
	_suspend_tuner_source(source)
	_decor_editor = preload("res://scenes/tools/EventDecorEditor.tscn").instantiate()
	if source != null and source.maze_controller != null:
		var maze: Node = source.maze_controller
		_decor_editor.start_key = preload("res://scripts/data/event_decor.gd").current(maze.run,source.is_smith_tutorial())
		_decor_editor.saved.connect(func():
			if is_instance_valid(maze._event_table): maze._event_table.refresh_decor())
	_decor_editor.close_requested.connect(change_screen.bind(close_decor_editor), CONNECT_DEFERRED)
	design_canvas.add_child(_decor_editor)


func close_decor_editor() -> void:
	if not is_instance_valid(_decor_editor): return
	design_canvas.remove_child(_decor_editor)
	_decor_editor.queue_free()
	_decor_editor = null
	_restore_tuner_source()


func _open_model_viewer(scene: PackedScene, source: Control) -> void:
	if is_developer_tool_open(): return
	_model_viewer = scene.instantiate()
	_suspend_tuner_source(source)
	_layout_render_container()
	_model_viewer.close_requested.connect(change_screen.bind(_close_model_viewer), CONNECT_DEFERRED)
	design_canvas.add_child(_model_viewer)


func _close_model_viewer() -> void:
	if not is_instance_valid(_model_viewer): return
	design_canvas.remove_child(_model_viewer)
	_model_viewer.queue_free()
	_model_viewer = null
	_restore_tuner_source()
	_layout_render_container()


func open_rare_shop() -> bool:
	if is_instance_valid(_rare_shop): return true
	if is_developer_tool_open(): return false
	_rare_shop_previous_main_process_mode = main_screen.process_mode
	_rare_shop_previous_escape_input = main_screen._escape_pause_menu.is_processing_input()
	main_screen._developer_console.set_open(false)
	main_screen._escape_pause_menu.set_process_input(false)
	main_screen.process_mode = Node.PROCESS_MODE_DISABLED
	main_screen.hide()
	_rare_shop = RARE_SHOP_LAB_SCENE.instantiate()
	_rare_shop.close_requested.connect(change_screen.bind(close_rare_shop), CONNECT_DEFERRED)
	_rare_shop.card_pack_presentation_changed.connect(_on_card_pack_presentation_changed)
	design_canvas.add_child(_rare_shop)
	_rare_shop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return true


func close_rare_shop() -> void:
	if not is_instance_valid(_rare_shop): return
	_rare_shop._close_card_inspection(true)
	design_canvas.remove_child(_rare_shop)
	_rare_shop.queue_free()
	_rare_shop = null
	_on_card_pack_presentation_changed(false)
	main_screen.process_mode = _rare_shop_previous_main_process_mode
	main_screen._escape_pause_menu.set_process_input(_rare_shop_previous_escape_input)
	main_screen.show()


func _get_windowed_mode_for_size(window_size: Vector2i) -> DisplayMode:
	var closest_mode := DisplayMode.WINDOW_1080P
	var closest_distance := INF
	for mode: DisplayMode in [
		DisplayMode.WINDOW_720P,
		DisplayMode.WINDOW_1080P,
		DisplayMode.WINDOW_2K,
	]:
		var distance := Vector2(window_size).distance_squared_to(
			Vector2(WINDOW_SIZE_BY_MODE[mode])
		)
		if distance < closest_distance:
			closest_distance = distance
			closest_mode = mode
	return closest_mode


func _center_window() -> void:
	var window := get_window()
	if window.mode != Window.MODE_WINDOWED:
		return
	var usable_rect := DisplayServer.screen_get_usable_rect(window.current_screen)
	var centered_offset := (usable_rect.size - window.size) / 2
	window.position = usable_rect.position + Vector2i(
		maxi(centered_offset.x, 0),
		maxi(centered_offset.y, 0)
	)


func _refresh_slot_progress_panel(arrival_monitor: Control = null) -> void:
	_close_slot_task_debug()
	_clear_gallery()
	if start_menu == null or slot_progress == null: return
	if is_instance_valid(main_screen): slot_progress = main_screen.profile_progress
	if is_instance_valid(_slot_progress_panel):
		_slot_progress_panel.hide()
		_slot_progress_panel.queue_free()
	_slot_progress_panel = null
	var active: bool = slot_progress.run.stage == "active"
	if is_instance_valid(main_screen):
		main_screen.visible = active
		main_screen.process_mode = Node.PROCESS_MODE_PAUSABLE if active else Node.PROCESS_MODE_DISABLED
		main_screen._escape_pause_menu.set_process_input(active)
	_on_card_pack_presentation_changed(false)
	_apply_crt_preference()
	_layout_render_container()
	if active: return
	_slot_progress_panel = ARCADE_HUB_SCRIPT.new() if slot_progress.run.stage == "hub" else SLOT_HUB_SCRIPT.new()
	_slot_progress_panel.name = "SlotProgressPanel"
	_slot_progress_panel.progress = slot_progress
	_slot_progress_panel.return_requested.connect(return_to_start_menu.bind(true), CONNECT_DEFERRED)
	if slot_progress.run.stage == "hub":
		_slot_progress_panel.monitor = arrival_monitor
		_slot_progress_panel.save_loadout = _save_hub_loadout
		_slot_progress_panel.play_requested.connect(_begin_selected_run, CONNECT_DEFERRED)
		_slot_progress_panel.task_requested.connect(_open_task_shop, CONNECT_DEFERRED)
		_slot_progress_panel.gallery_requested.connect(_request_open_gallery, CONNECT_DEFERRED)
		_slot_progress_panel.settings_requested.connect(open_settings.bind(true))
	else:
		_slot_progress_panel.slot_index = run_slots.selected_slot
		_slot_progress_panel.collection_action_requested.connect(_apply_collection_action)
		_slot_progress_panel.selection_requested.connect(_apply_collection_selection)
	design_canvas.add_child(_slot_progress_panel)


var _task_panel: Control


func _can_edit_slot_tasks() -> bool:
	return (
		OS.is_debug_build() and slot_progress != null and slot_progress.run.stage == "hub"
		and is_instance_valid(_slot_progress_panel) and _slot_progress_panel.is_visible_in_tree()
		and not _entering_slot and not is_developer_tool_open()
		and not is_instance_valid(_gallery_panel) and not is_instance_valid(_task_panel)
		and not (is_instance_valid(_settings_panel) and _settings_panel.visible)
		and not (is_instance_valid(_persistence_dialog) and _persistence_dialog.visible)
	)


func _open_slot_task_debug() -> void:
	_slot_progress_panel.cancel_cartridge()
	internal_viewport.gui_release_focus()
	_slot_task_debug = SLOT_TASK_DEBUG_SCRIPT.new()
	_slot_task_debug.name = "SlotTaskDebugPanel"
	_slot_task_debug.z_index = 20 # 局外任务清单压住货架上正在归位的卡带
	var slot := run_slots.selected_slot
	_slot_task_debug.slot_index = slot
	_slot_task_debug.task_records = slot_progress.profile.tasks.duplicate(true)
	_slot_task_debug.apply_requested.connect(_save_slot_task_debug.bind(slot))
	_slot_task_debug.close_requested.connect(_close_slot_task_debug)
	design_canvas.add_child(_slot_task_debug)


func _close_slot_task_debug() -> void:
	if not is_instance_valid(_slot_task_debug): return
	_slot_task_debug.hide()
	_slot_task_debug.queue_free()
	_slot_task_debug = null


func _save_slot_task_debug(changes: Dictionary, slot: int) -> void:
	if not _can_edit_slot_tasks() or slot != run_slots.selected_slot or changes.is_empty(): return
	var before: Dictionary = slot_progress.capture_state()
	var saved: bool = slot_progress.apply_debug_task_completion(changes) and _save_active_run()
	if saved:
		_slot_progress_panel.refresh_tasks()
		_slot_task_debug.sync_records(slot_progress.profile.tasks)
	else:
		slot_progress.restore_state(before)
	_slot_task_debug.show_save_result(saved)


func _save_hub_loadout(loadout: Dictionary) -> bool:
	if slot_progress == null or slot_progress.run.stage != "hub": return false
	var before: Dictionary = slot_progress.capture_state()
	if not slot_progress.select_catalog_tasks(loadout.main, loadout.side): return false
	slot_progress.profile.hub_hero_cartridge = loadout.hero
	if _save_active_run(): return true
	slot_progress.restore_state(before)
	return false


func _open_task_shop(id: String) -> void:
	if slot_progress == null or slot_progress.run.stage != "hub" or is_instance_valid(_task_panel) or not TaskCatalog.available(slot_progress, id): return
	_task_panel = preload("res://scripts/ui/task_shop.gd").new()
	_task_panel.name = "TaskShop"
	_task_panel.progress = slot_progress
	_task_panel.task_id = id
	_task_panel.return_requested.connect(_close_task_shop, CONNECT_DEFERRED)
	_task_panel.purchase_requested.connect(_purchase_task)
	_task_panel.skip_requested.connect(_skip_tutorial)
	design_canvas.add_child(_task_panel)


func _close_task_shop() -> void:
	if not is_instance_valid(_task_panel): return
	_task_panel.hide()
	_task_panel.queue_free()
	_task_panel = null
	if is_instance_valid(_slot_progress_panel) and slot_progress.run.stage == "hub":
		_slot_progress_panel.refresh_tasks()


func _purchase_task(id: String) -> void:
	if slot_progress == null or slot_progress.run.stage != "hub": return
	var before: Dictionary = slot_progress.capture_state()
	if not slot_progress.purchase_catalog_task(id): return
	if not _save_active_run():
		slot_progress.restore_state(before)
		return
	if is_instance_valid(_task_panel): _task_panel.refresh()


func _skip_tutorial() -> void:
	var before: Dictionary = slot_progress.capture_state()
	if not slot_progress.complete_tutorial(true): return
	if not _save_active_run():
		slot_progress.restore_state(before)
		return
	_close_task_shop()
	_refresh_slot_progress_panel()


func _begin_selected_run(main_id: String, side_id: String) -> void:
	if slot_progress == null or slot_progress.run.stage != "hub" or _entering_slot or screen_transition.busy: return
	await change_screen(_start_from_arcade.bind(main_id, side_id), true)


func _start_from_arcade(main_id: String, side_id: String) -> void:
	var tasks: Array[String] = [main_id, side_id]
	if not await start_new_slot_run(true, tasks): return
	if main_id == "tutorial":
		# 新的街机入口直接进入原有撕包体验；老存档恢复仍走原状态。
		if not main_screen.maze_controller.open_task_supply():
			_show_persistence_error("教程开包暂未进入，请点击画面中的初始包重试。")


func _request_open_gallery() -> void:
	await screen_transition.play_in_place(_open_gallery)


func _open_gallery() -> void:
	if slot_progress == null or slot_progress.run.stage != "hub" or is_instance_valid(_gallery_panel): return
	get_collection_hover_surface().release_collection()
	internal_viewport.gui_release_focus()
	_gallery_panel = GALLERY_SCRIPT.new()
	_gallery_panel.name = "GalleryBook"
	_gallery_panel.progress = slot_progress
	_gallery_panel.z_index = 10 # 暗幕覆盖局外主机和货架上的所有按钮
	_gallery_panel.return_requested.connect(_request_close_gallery, CONNECT_DEFERRED)
	design_canvas.add_child(_gallery_panel)
	await _gallery_panel.animate_book(true)


func _request_close_gallery() -> void:
	await screen_transition.play_in_place(_animate_gallery_close)


func _animate_gallery_close() -> void:
	if not is_instance_valid(_gallery_panel): return
	await _gallery_panel.animate_book(false)
	_close_gallery()


func _clear_gallery() -> void:
	if not is_instance_valid(_gallery_panel): return
	get_collection_hover_surface().release_collection()
	_gallery_panel.close_inspection(false)
	_gallery_panel.hide()
	_gallery_panel.queue_free()
	_gallery_panel = null


func _close_gallery() -> void:
	_clear_gallery()
	if is_instance_valid(_slot_progress_panel): _slot_progress_panel.show()


func _apply_collection_action(action: StringName) -> void:
	var before: Dictionary = slot_progress.capture_state()
	if not slot_progress.call(action) or not _save_active_run():
		slot_progress.restore_state(before)
		return
	_refresh_slot_progress_panel()


func _abandon_slot_run() -> void:
	if not is_instance_valid(main_screen): return
	if not main_screen.finish_maze_run("abandoned"):
		_show_persistence_error("放弃结算保存失败，当前本局已保留，请重试。")
	else:
		_refresh_slot_progress_panel()


func _apply_collection_selection(choices: Array) -> void:
	var before: Dictionary = slot_progress.capture_state()
	if not slot_progress.set_selection(choices):
		_show_persistence_error("选择不合法：最多8张，同种最多3个固定收藏位，请先取消其他选择。")
		return
	if not _save_active_run():
		slot_progress.restore_state(before)
		return
	_slot_progress_panel._draw_cards()


func text_settings_path() -> String:
	return run_slots.directory.path_join("card_text_display.cfg")


func open_settings(use_book := false) -> void:
	if screen_transition.busy: return
	var layout := SETTINGS_BOOK_SCRIPT if use_book else SETTINGS_SCRIPT
	if is_instance_valid(_settings_panel) and _settings_panel.get_script() != layout:
		_settings_panel.hide()
		_settings_panel.queue_free()
		_settings_panel = null
	if not is_instance_valid(_settings_panel):
		_settings_panel = layout.new()
		_settings_panel.name = "GameSettings"
		_settings_panel.developer_tools_enabled = true
		_settings_panel.tool_requested.connect(_on_settings_tool_requested)
		_settings_panel.text_settings_path = text_settings_path()
		_settings_panel.closed.connect(_request_close_settings)
		_settings_panel.volume_changed.connect(func(value: float): _settings_panel.show_save_result(set_volume_preference(value)))
		_settings_panel.display_changed.connect(func(mode: int): _settings_panel.show_save_result(change_display_preference(mode)))
		_settings_panel.pixel_edge_aa_changed.connect(func(enabled: bool):
			_settings_panel.show_save_result(set_pixel_edge_aa_preference(enabled)))
		_settings_panel.crt_changed.connect(func(enabled: bool, strength: float):
			_settings_panel.show_save_result(set_crt_preference(enabled, strength)))
		design_canvas.add_child(_settings_panel)
	if use_book:
		_slot_progress_panel.cancel_cartridge()
		_settings_panel.reset_chapter()
	internal_viewport.gui_release_focus()
	_show_settings()
	if use_book:
		await screen_transition.play_in_place(_settings_panel.animate_book.bind(true))


func _request_close_settings() -> void:
	if _settings_panel.get_script() == SETTINGS_BOOK_SCRIPT:
		await screen_transition.play_in_place(_animate_settings_close)
	else:
		_settings_panel.hide()


func _animate_settings_close() -> void:
	await _settings_panel.animate_book(false)
	_settings_panel.hide()


func _show_settings() -> void:
	_settings_panel.sync_values(_preferences.volume, current_display_mode, _preferences.pixel_edge_aa)
	_settings_panel.sync_crt(_preferences.crt_enabled, _preferences.crt_strength)
	_settings_panel.show()
	_settings_panel.move_to_front()


func set_volume_preference(value: float) -> Error:
	_preferences.volume = clampf(value, 0, 100)
	preload("res://scripts/battle/battle_audio_service.gd").set_master_volume_percent(_preferences.volume)
	if is_instance_valid(main_screen): main_screen.battle_volume_slider.set_value_no_signal(_preferences.volume)
	return _preferences.save_settings()


func change_display_preference(mode: int) -> Error:
	if mode < 0 or mode > 3: return ERR_INVALID_PARAMETER
	apply_display_mode(mode as DisplayMode)
	if Engine.is_embedded_in_editor(): return ERR_UNAVAILABLE
	_preferences.display_mode = mode
	return _preferences.save_settings()


func set_pixel_edge_aa_preference(enabled: bool) -> Error:
	_preferences.pixel_edge_aa = enabled
	_layout_render_container()
	return _preferences.save_settings()


func set_crt_preference(enabled: bool, strength: float) -> Error:
	_preferences.crt_enabled = enabled
	_preferences.crt_strength = clampf(strength, 0.0, 100.0)
	_apply_crt_preference()
	return _preferences.save_settings()
