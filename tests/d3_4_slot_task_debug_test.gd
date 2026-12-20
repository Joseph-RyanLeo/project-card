extends "res://tests/d3_4_ui_test.gd"

const SLOT_DEBUG_DIR := "/private/tmp/project-card-slot-task-debug"


func _check_task_copies() -> void:
	var p := ProfileProgress.new()
	var initial := TaskCatalog.all()
	var copy := TaskCatalog.all()
	copy.tutorial.source["名称"] = "修改外部副本"
	var single := TaskCatalog.get_task("tutorial")
	single.rewards.routes.clear()
	var rewards := TaskCatalog.rewards_for("tutorial")
	rewards.items.clear()
	for task: Dictionary in TaskCatalog.visible_tasks(p):
		task.source.clear()
	check(initial == TaskCatalog.all() and TaskCatalog.get_task("tutorial") == initial.tutorial, "修改全表、单项、奖励与可见列表的嵌套字段均不污染任务目录")
	check(not TaskCatalog.available(p, "unknown") and TaskCatalog.get_task("unknown").is_empty(), "缺失任务不产生资格或伪造条目")
	check(not TaskCatalog.available(p, "supply_first") and p.complete_tutorial() and TaskCatalog.available(p, "supply_first"), "资格依据当前进度变化，不缓存玩家状态")


func _run() -> void:
	_check_task_copies()
	create_timer(60).timeout.connect(func(): push_error("局外任务调试测试超时"); quit(1))
	DirAccess.make_dir_recursive_absolute(SLOT_DEBUG_DIR)
	root.gui_embed_subwindows = true
	shell = SHELL.instantiate()
	shell.run_slots.directory = SLOT_DEBUG_DIR
	for slot: int in 3: shell.run_slots.delete_slot(slot)
	root.add_child(shell)
	await frames()
	await press_debug_key(KEY_F2)
	check(shell._slot_task_debug == null, "未进入存档时F2不创建任务调试面板")
	var save := RunSaveService.new()
	var path: String = shell.run_slots.get_slot_path(0)
	var other: String = shell.run_slots.get_slot_path(1)
	var other_progress := ProfileProgress.new()
	check(save.save_checkpoint(other, {"schema_version": save.SCHEMA_VERSION, "profile_progress": other_progress.capture_state()}) == OK, "准备另一个独立档位")
	var other_bytes := FileAccess.get_file_as_bytes(other)
	check(await shell.start_slot(0), "进入待编辑档位的局外大厅")
	var initial_disk := FileAccess.get_file_as_bytes(path)
	var progress: ProfileProgress = shell.slot_progress
	await press_debug_key(KEY_F2)
	var panel: Control = shell._slot_task_debug
	check(panel != null and panel._checks.size() == 7 and panel.find_child("SlotTaskDebugTitle", true, false).text.contains("01"), "F2打开当前档的主线和支线任务清单")
	if panel == null: quit(1); return
	check(Rect2(0, 0, 1280, 720).encloses(panel._apply.get_global_rect()), "保存按钮完整位于逻辑画布中")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		shell.internal_viewport.get_texture().get_image().save_png(SLOT_DEBUG_DIR.path_join("task-panel.png"))
	await click_control(panel._checks["tutorial"])
	check(not progress.profile.tasks.tutorial.completed and initial_disk == FileAccess.get_file_as_bytes(path), "勾选只更新草稿并等候保存")
	await press_debug_key(KEY_F2)
	await press_debug_key(KEY_F2)
	panel = shell._slot_task_debug
	check(not panel._checks["tutorial"].button_pressed, "F2关页后重新打开，未提交草稿已丢弃")
	for id: String in ["tutorial", "supply_first", "witch_cauldron"]:
		await click_control(panel._checks[id])
	await click_control(panel._apply)
	var restored := ProfileProgress.new()
	var loaded := save.load_checkpoint(path)
	check(loaded.success and restored.restore_state(loaded.checkpoint.profile_progress), "应用后可通过正式读档恢复当前档数据")
	for id: String in ["tutorial", "supply_first", "witch_cauldron"]:
		check(restored.profile.tasks.get(id, {}).get("completed", false), "任务完成状态已写入：" + id)
	check(restored.profile.unlocks.routes.has("eight_days") and restored.profile.unlocks.packs.has("emblem_pack") and restored.profile.unlocks.items.has("emblem_fusion"), "复用任务的正式内容解锁")
	check(restored.profile.points == 0 and not restored.profile.tutorial.actually_completed and not shell.run_slots.can_skip_tutorial(), "开发标记未发教程引导积分或授予跨档跳过资格")
	var hub: Control = shell._slot_progress_panel
	check(hub._installed.main.is_empty() and hub.find_child("Owned_tutorial", true, false) != null, "任务保存后完成卡带立即退回收纳区")
	check(panel._apply.disabled, "已保存状态成为新草稿起点")

	var disk_before_retry := FileAccess.get_file_as_bytes(path)
	DirAccess.make_dir_absolute(path + ".tmp")
	await click_control(panel._checks["tutorial"])
	await click_control(panel._apply)
	check(progress.profile.tasks.tutorial.completed and disk_before_retry == FileAccess.get_file_as_bytes(path), "保存失败回滚内存且保留原存档")
	check(not panel._checks["tutorial"].button_pressed and not panel._apply.disabled, "失败后保留勾选草稿可重试")
	DirAccess.remove_absolute(path + ".tmp")
	if is_instance_valid(shell._persistence_dialog): shell._persistence_dialog.hide()
	await click_control(panel._apply)
	check(not progress.profile.tasks.tutorial.completed and progress.profile.unlocks.routes.has("eight_days"), "取消完成可以重试，已解锁路线保留")
	await press_debug_key(KEY_ESCAPE)
	check(shell._slot_task_debug == null and shell._slot_progress_panel == hub, "Esc只关闭调试清单并返回当前大厅")
	check(progress.complete_tutorial() and progress.profile.points == 1000 and progress.profile.tutorial.actually_completed, "首次实际完成教程时发放一次引导积分")
	check(progress.apply_debug_task_completion({"tutorial": false}) and progress.complete_tutorial() and progress.profile.points == 1000, "已领引导积分的教程可重试，积分不重复发放")
	check(FileAccess.get_file_as_bytes(other) == other_bytes, "全过程未改动另一个档位")
	shell.free()
	await frames()
	print("Slot task debug: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func press_debug_key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame
	await frames()
