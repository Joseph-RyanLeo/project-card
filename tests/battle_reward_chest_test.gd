extends SceneTree

const CHEST := preload("res://scripts/ui/battle_reward_chest.gd")

var _signals := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures += 1
		push_error(label)
	else:
		print("PASS: ", label)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	paused = true
	var chest := CHEST.new()
	chest.opened.connect(func() -> void: _signals += 1)
	root.add_child(chest)
	var button := chest.get_node("OpenBattleRewardChestButton") as Button
	var view := button.get_node("ChestViewport") as SubViewport
	var lid := view.find_child("Lid", true, false) as MeshInstance3D
	var body := view.find_child("Case", true, false) as MeshInstance3D
	var hoard := view.find_child("Hoard", true, false) as MeshInstance3D
	var latch := lid.get_node("Catch") as MeshInstance3D
	var hinge := lid.global_position
	var base := body.global_transform
	var treasure := hoard.global_transform
	_check(button.scale.is_equal_approx(Vector2.ONE * 0.72), "保留原弹出起点")
	await create_timer(0.36).timeout
	_check(button.get_global_rect().is_equal_approx(Rect2(553, 282, 174, 156)), "暂停时仍弹至画布中心并保持命中框")
	_check(button.has_focus() and chest.mouse_filter == Control.MOUSE_FILTER_STOP, "入口获得焦点且遮罩拦截穿透")
	_check(view.world_3d != root.world_3d and view.transparent_bg and view.gui_disable_input, "三维世界隔离且不拦截按钮输入")
	_check(view.size.x > 174 and view.msaa_3d != Viewport.MSAA_DISABLED, "高分辨率视口保留轮廓抗锯齿")
	_check(is_zero_approx(lid.rotation.x) and is_zero_approx(latch.rotation.x) and _signals == 0, "点击前箱盖和锁扣一直闭合")
	if DisplayServer.get_name() != "headless":
		# UPDATE_ONCE 绘制完后仍可能返回原枚举值，比较实际视口内容。
		RenderingServer.force_draw(false)
		var closed := view.get_texture().get_image()
		lid.hide()
		RenderingServer.force_draw(false)
		var cached := view.get_texture().get_image()
		_check(closed.get_used_rect().has_area() and closed.get_data() == cached.get_data(), "闭合后复用上一张画面，静止不重绘")
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
		RenderingServer.force_draw(false)
		_check(view.get_texture().get_image().get_data() != cached.get_data(), "请求更新后才会重绘模型")
		lid.show()
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await process_frame
	for down: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_ENTER
		key.pressed = down
		root.push_input(key, true)
	_check(button.disabled and button.tooltip_text.is_empty(), "暂停时回车开箱并立即锁定按钮")
	button.pressed.emit()
	var elapsed := 0.0
	var biggest_step := 0.0
	var half_open := false
	var revealed := false
	while elapsed < 1.4 and _signals == 0:
		var step := chest.get_process_delta_time()
		biggest_step = maxf(biggest_step, step)
		elapsed += step
		await process_frame
		if lid.basis.y.z < -0.25 and lid.basis.y.y > 0.1 and latch.rotation.x < -0.1:
			half_open = true
		if lid.basis.y.y < 0.0 and chest._paint.get_shader_parameter(&"reveal") > 0.3 and _signals == 0:
			revealed = true
	_check(half_open and revealed, "先松搭扣、转过半开并亮起宝物，再发信号")
	_check(lid.global_position.is_equal_approx(hinge) and body.global_transform.is_equal_approx(base) and hoard.global_transform.is_equal_approx(treasure), "开合只绕后铰链，箱体和宝物未移位")
	print("点击至 opened 耗时 %.5f 秒，最大帧间隔 %.5f 秒" % [elapsed, biggest_step])
	_check(_signals == 1 and absf(elapsed - 1.05) <= biggest_step + 0.0001, "单次揭晓约 1.05 秒，误差不超过一个处理帧")
	button.pressed.emit()
	await create_timer(1.1).timeout
	_check(_signals == 1, "反复触发不会重复开箱")
	chest.free()
	_check(not is_instance_valid(view), "销毁弹层时释放独立视口")
	var cancelled := CHEST.new()
	cancelled.opened.connect(func() -> void: _signals += 1)
	root.add_child(cancelled)
	cancelled.get_node("OpenBattleRewardChestButton").pressed.emit()
	await process_frame
	cancelled.free()
	await create_timer(1.1).timeout
	_check(_signals == 1, "中途关闭弹层不会补发 opened")
	paused = false
	quit(0 if _failures == 0 else 1)
