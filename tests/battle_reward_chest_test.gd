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
	_check_encounters()
	_check_randomness()
	_check_themes()
	for kind in [CHEST.Tier.EASY, CHEST.Tier.HARD, CHEST.Tier.BOSS]:
		for lost: bool in [false, true]:
			for edition in 3:
				_check_edition(kind, lost, edition)
			await _check_chest(kind, lost)
	paused = false
	quit(0 if _failures == 0 else 1)


func _check_themes() -> void:
	for map_id: String in CHEST.MAP_IDS:
		for kind: int in CHEST.Tier.values():
			var chest := CHEST.new(kind, false, 0, map_id)
			root.add_child(chest)
			var base := chest._view.find_child("MapRewardPlinth", true, false)
			_check(base and base.get_meta("map_id") == map_id, "胜利箱使用当前地图底座 " + map_id)
			_check(chest._paint.get_shader_parameter("map_kind") == CHEST.MAP_IDS.find(map_id), "箱体与底座地图一致 " + map_id)
			chest.free()
	var failed := CHEST.new(CHEST.Tier.BOSS, true, 0, ShortMazeRunState.MINE)
	root.add_child(failed)
	_check(not failed._view.find_child("MapRewardPlinth", true, false), "失败箱保留原底座")
	_check(failed._paint.get_shader_parameter("map_kind") == -1, "失败箱保留原材质")
	failed.free()


func _check_encounters() -> void:
	var run := ShortMazeRunState.new()
	for name: String in ["简单树魁", "中等空洞", "自选阵容", "并非困难", ""]:
		run.selected_path = {"lineup_name": name}
		_check(CHEST.tier_for(run) == CHEST.Tier.EASY, "无困难标记显示木箱 " + name)
	run.selected_path = {"lineup_name": "困难树傀"}
	_check(CHEST.tier_for(run) == CHEST.Tier.HARD, "阵容的难度标记优先于关卡日期")
	run.day = run.route_days
	_check(CHEST.tier_for(run) == CHEST.Tier.BOSS, "Boss 判定优先于困难标记")
	run.selected_path["event_battle"] = {"kind": "battle"}
	_check(CHEST.tier_for(run) == CHEST.Tier.EASY, "终点日额外事件战不继承日末或外层标记")


func _check_randomness() -> void:
	seed(14062026)
	var next := randi()
	seed(14062026)
	for lost: bool in [false, true]:
		var seen := {}
		for i in 90:
			var chest := CHEST.new(CHEST.Tier.EASY, lost)
			seen[chest.version] = true
			chest.free()
		_check(seen.size() == 3 and seen.has_all([0, 1, 2]), "独立外观随机源覆盖三版，失败 %s" % lost)
	_check(randi() == next, "演出选择不消耗全局随机源")


func _check_edition(kind: CHEST.Tier, lost: bool, edition: int) -> void:
	var label := "%s / %s / %d" % [CHEST.Tier.keys()[kind], "失败" if lost else "胜利", edition]
	var chest := CHEST.new(kind, lost, edition)
	root.add_child(chest)
	var content: String = CHEST.JUNK[edition] if lost else CHEST.CONTENTS[kind][edition]
	var item := chest._view.find_child("Junk" if lost else "Hoard", true, false) as MeshInstance3D
	var expected: MeshInstance3D
	var reference := (load(CHEST.MODEL_PATH % content) as PackedScene).instantiate()
	expected = reference.get_node("Junk" if lost else "Hoard")
	_check(is_instance_valid(item) and item.mesh == expected.mesh, "实际网格与指定内容一致 " + label)
	reference.free()
	if not is_instance_valid(item):
		chest.free()
		return
	var other := chest._view.find_child("Hoard" if lost else "Junk", true, false)
	_check(not is_instance_valid(other) and lost == (chest._glow == null), "宝物、胜利光效与旧物互斥 " + label)
	chest._pose(0.0)
	var initial := item.transform
	var closed: bool = not item.visible
	chest._pose(0.44)
	var apex := item.position.y
	if lost:
		_check(closed and item.visible and apex > 1.6 and is_zero_approx(chest._paint.get_shader_parameter(&"reveal")), "无胜利反光，单件从空箱飞出 " + label)
		chest._pose(0.68)
		_check(is_zero_approx(item.position.y + item.get_aabb().position.y), "首次触地 " + label)
		chest._pose(0.74)
		_check(item.position.y + item.get_aabb().position.y > 0.06, "落地后小幅回弹 " + label)
	else:
		_check(chest._glow.material.get_shader_parameter(&"tier") == kind and chest._glow.material.get_shader_parameter(&"edition") == edition, "特效跟随款式和版号 " + label)
		_check(initial == item.transform and (kind == CHEST.Tier.BOSS) == is_instance_valid(chest._prize), "固定托盘，仅 Boss 升起主件 " + label)
	chest._pose(0.82)
	var end := item.transform
	chest._pose(1.04)
	_check(end.is_equal_approx(item.transform) and chest.version == edition and chest.failed == lost, "演出末段停留且款式锁定 " + label)
	if lost:
		_check(is_zero_approx(end.origin.y + item.get_aabb().position.y) and chest._landing_shadow.visible, "最终贴地并显示网点投影 " + label)
	elif kind == CHEST.Tier.BOSS:
		_check(chest._prize.position.y > 0.20, "盖子打开后金座升出 " + label)
	chest.free()


func _check_chest(kind: CHEST.Tier, lost: bool) -> void:
	_signals = 0
	var chest := CHEST.new(kind, lost)
	chest.opened.connect(func() -> void: _signals += 1)
	root.add_child(chest)
	var button := chest.get_node("OpenBattleRewardChestButton") as Button
	var view := button.get_node("ChestViewport") as SubViewport
	var lid := view.find_child("Lid", true, false) as MeshInstance3D
	var body := view.find_child("Case", true, false) as MeshInstance3D
	var item := view.find_child("Junk" if lost else "Hoard", true, false) as MeshInstance3D
	var latch := lid.get_node("Catch") as MeshInstance3D
	_check(lid.get_parent().scene_file_path == CHEST.SHELLS[kind], "加载当前难度的独立外壳 " + CHEST.Tier.keys()[kind])
	var edition := chest.version
	var hinge := lid.global_position
	var base := body.global_transform
	var treasure := item.global_transform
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
		if lid.basis.y.y < 0.0 and _signals == 0 and (item.position.y > 1.4 if lost else chest._paint.get_shader_parameter(&"reveal") > 0.30):
			revealed = true
	_check(half_open and revealed, "先松搭扣、转过半开并展示内容，再发信号")
	_check(lid.global_position.is_equal_approx(hinge) and body.global_transform.is_equal_approx(base) and (lost or item.global_transform.is_equal_approx(treasure)), "开合只绕后铰链，箱体和托盘未移位")
	print("点击至 opened 耗时 %.5f 秒，最大帧间隔 %.5f 秒" % [elapsed, biggest_step])
	_check(_signals == 1 and absf(elapsed - 1.05) <= biggest_step + 0.0001, "单次揭晓约 1.05 秒，误差不超过一个处理帧")
	button.pressed.emit()
	await create_timer(1.1).timeout
	_check(_signals == 1 and chest.version == edition, "反复触发不会切换版本或重复开箱")
	chest.free()
	_check(not is_instance_valid(view), "销毁弹层时释放独立视口")
	var cancelled := CHEST.new(kind, lost)
	cancelled.opened.connect(func() -> void: _signals += 1)
	root.add_child(cancelled)
	cancelled.get_node("OpenBattleRewardChestButton").pressed.emit()
	await process_frame
	cancelled.free()
	await create_timer(1.1).timeout
	_check(_signals == 1, "中途关闭弹层不会补发 opened")
