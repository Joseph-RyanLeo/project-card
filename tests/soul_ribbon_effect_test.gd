extends SceneTree

## 灵魂光带：调试器配置、保存读回、命中对齐、暂停倍速与真实画布检查。
## 加 -- --capture 可在图形模式下输出预览和飞行／吸收截图到 /private/tmp。

const Profiles = preload("res://scripts/battle/battle_attack_effect_profiles.gd")
const Renderer = preload("res://scripts/battle/battle_attack_trail_renderer.gd")
const Timing = preload("res://scripts/battle/battle_projectile_timing.gd")
const LAB = preload("res://scenes/tools/AttackEffectLab.tscn")
const SNAPSHOT := "/private/tmp/project-card-soul-ribbon-test.cfg"

var failures: int = 0
var hits: int = 0


func _init() -> void:
	call_deferred("run_checks")


func run_checks() -> void:
	root.size = Vector2i(1280, 720)
	Profiles.reload_profiles(false)
	var lab := LAB.instantiate() as AttackEffectLab
	root.add_child(lab)
	await process_frame
	await process_frame
	lab._auto_play = false
	lab._on_profile_selected(Profiles.PROFILE_IDS.find(&"magic_attack"))
	var old_profile := (lab._drafts[&"magic_attack"] as Dictionary).duplicate(true)
	# 使用非默认时长与拖尾，确认预设没有改动参与结算的参数。
	old_profile.merge({"duration": 0.91, "trail_length": 0.63, "trail_softness": 0.04, "speed_variation_strength": 0.46}, true)
	lab._drafts[&"magic_attack"] = old_profile
	var preset_button: Button
	for button: Button in lab.find_children("*", "Button", true, false):
		if button.text == "应用灵魂光带预设":
			preset_button = button
	check(preset_button != null, "调试器提供可点击的光带预设入口")
	if preset_button == null:
		quit(1)
		return
	preset_button.pressed.emit()
	await process_frame
	var profile := lab._drafts[&"magic_attack"] as Dictionary
	check(profile["mask_kind"] == &"soul_ribbon" and lab.mask_option.get_item_text(lab.mask_option.selected) == "灵魂光带", "预设选中灵魂光带样式")
	for variant: int in Timing.TRAVEL_SPEED_VARIANT_COUNT:
		check(is_equal_approx(Timing.calculate_impact_delay(old_profile, variant), Timing.calculate_impact_delay(profile, variant)), "变速%d的命中时刻保持一致" % variant)
	check(lab._drafts[&"melee_attack"] == Profiles.get_default_profile(&"melee_attack") and lab._drafts[&"ranged_attack"] == Profiles.get_default_profile(&"ranged_attack"), "预设只作用于当前行动，其他行动参数保持原值")
	var controls := lab._numeric_controls[&"soul_taper"] as Dictionary
	(controls["slider"] as HSlider).value = 1.25
	await process_frame
	var preview := lab.effect_layer.get_child(-1) as Node2D
	var material := (preview as Renderer.SoulRibbon).ink
	check(material.shader == Renderer.SoulRibbon.INK and is_equal_approx(float(material.get_shader_parameter("soul_taper")), 1.25) and is_equal_approx(float(material.get_shader_parameter("soul_core_width")), profile.soul_core_width), "亮芯和收尾参数接入实际预览材质")
	# 保存到临时路径并从真实 ConfigFile 读回，不覆盖开发者的 user:// 配置。
	Profiles._profiles[&"magic_attack"] = profile.duplicate(true)
	check(Profiles.save_snapshot(SNAPSHOT) == OK, "光带配置写入临时快照")
	var config := ConfigFile.new()
	check(config.load(SNAPSHOT) == OK and config.get_value("magic_attack", "mask_kind") == "soul_ribbon" and is_equal_approx(float(config.get_value("magic_attack", "soul_taper")), 1.25), "光带样式与专用参数可以保存读回")
	var loaded := Profiles.get_default_profile(&"magic_attack")
	for key: String in config.get_section_keys("magic_attack"):
		loaded[key] = config.get_value("magic_attack", key)
	profile = Profiles.normalize_profile(&"magic_attack", loaded)
	check(Profiles.get_profile(&"magic_attack") == profile, "正式战斗的共用入口读取相同光带配置")
	var points := PackedVector2Array([Vector2(60, 170), Vector2(360, 80)])
	profile["end_padding"] = 64.0
	var sampled := Renderer.sample_curve(points, profile)
	check(sampled[0] == points[0] and sampled[-1] == points[-1], "光带始终从攻击方到目标中心，不越过吸收点")
	for child: Node in lab.effect_layer.get_children():
		child.queue_free()
	await process_frame
	for variant: int in Timing.TRAVEL_SPEED_VARIANT_COUNT:
		hits = 0
		var delay := Timing.calculate_impact_delay(profile, variant)
		var effect := Renderer.play(lab.effect_layer, points, profile, Color.WHITE, Color.CYAN, func() -> void: hits += 1, 1.0, variant, delay)
		var tween := effect.get_meta("flight_tween") as Tween
		Renderer.set_flight_paused(effect, true)
		await process_frame
		material = (effect as Renderer.SoulRibbon).ink
		check(not effect.visible and is_zero_approx(tween.get_total_elapsed_time()) and hits == 0, "暂停不推进光带或提前触发命中")
		Renderer.set_flight_speed(effect, 3.0)
		tween.custom_step(0.01)
		var expected_progress := Timing.remap_travel_progress(0.03 / float(profile["duration"]), variant, float(profile["speed_variation_strength"])) * (1.0 + float(profile["trail_length"]) + float(profile["trail_softness"]))
		check(is_equal_approx(float(material.get_shader_parameter("travel_progress")), expected_progress), "光带三倍速实际推进三倍距离时间")
		Renderer.set_flight_speed(effect, 1.0)
		tween.custom_step(delay - 0.03 - 0.001)
		check(hits == 0, "逻辑命中前不触发光带回调")
		tween.custom_step(0.002)
		check(hits == 1 and absf(float(material.get_shader_parameter("travel_progress")) - 1.0) < 0.02, "变速%d在逻辑命中时刻抵达目标且仅命中一次" % variant)
		check(material.get_shader_parameter("hit_age") >= 0.0 and material.get_shader_parameter("head_color") == Color.WHITE
			and material.get_shader_parameter("tail_color") == Color.CYAN, "短闪与逻辑命中同拍，保留独立的元素头尾色")
		tween.custom_step(Renderer.SoulRibbon.IMPACT_SECONDS * 0.5)
		check(hits == 1 and float(material.get_shader_parameter("travel_progress")) > 1.0 and not effect.is_queued_for_deletion(), "命中后继续吸收尾迹，不重复结算")
		tween.custom_step(float(profile["duration"]))
		await process_frame
		check(not is_instance_valid(effect) and hits == 1, "播放结束完整清理光带节点")
	Renderer.Catalog.set_live(&"magic_attack", -1)
	check(not Renderer.legacy_impact(func(): hits += 1, points[-1], &"magic_attack", Color.WHITE).is_valid(), "独立光带命中没有旧的菱形叠层")
	if DisplayServer.get_name() != "headless":
		await _check_ribbon_pixels(profile)
		await _check_rear_tail()
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await capture_preview(lab)
	lab.queue_free()
	await process_frame
	Profiles.reload_profiles(false)
	print("Soul ribbon failures: %d" % failures)
	quit(1 if failures else 0)


func capture_preview(lab: AttackEffectLab) -> void:
	lab._drafts[&"magic_attack"] = Profiles.make_soul_ribbon_profile(&"magic_attack", Profiles.get_default_profile(&"magic_attack"))
	lab._load_profile_into_controls(&"magic_attack")
	lab.head_color_option.select(0)
	lab.tail_color_option.select(4)
	lab._play_preview(true)
	await process_frame
	var effect := lab.effect_layer.get_child(-1) as Node2D
	var tween := effect.get_meta("flight_tween") as Tween
	tween.pause()
	var delay := float(effect.get_meta("logical_impact_delay"))
	var previous := 0.0
	for progress: float in [delay * .45, delay * .88, delay + .01, delay + .06, delay + .135]:
		tween.custom_step(progress - previous)
		previous = progress
		await process_frame
		await RenderingServer.frame_post_draw
		var path := "/private/tmp/project-card-soul-ribbon-%.2f.png" % progress
		check(root.get_texture().get_image().save_png(path) == OK, "输出真实画布：%s" % path)


# 预览窗口被其他窗口遮住时也要完成本次视口绘制，避免卡在 frame_post_draw。
func _draw(view: Viewport) -> Image:
	await process_frame
	RenderingServer.force_draw(false)
	return view.get_texture().get_image()


func _check_ribbon_pixels(profile: Dictionary) -> void:
	var view := SubViewport.new()
	view.size_2d_override = Vector2i(360, 224)
	view.size_2d_override_stretch = true
	view.transparent_bg = true
	root.add_child(view)
	var points := PackedVector2Array([Vector2(28.5, 151), Vector2(322.5, 109)])
	var layer := Node2D.new()
	view.add_child(layer)
	var ribbon := Renderer.play(layer, points, profile, Color.CYAN, Color.DODGER_BLUE) as Renderer.SoulRibbon
	Renderer.set_flight_paused(ribbon, true)
	var delay := float(ribbon.get_meta("logical_impact_delay"))
	var frames: PackedVector4Array = ribbon.ink.get_shader_parameter("frames")
	check(frames.size() == 65 and Vector2(frames[0].x,-frames[0].y) == points[0] and
		Vector2(frames[-1].x,-frames[-1].y) == points[-1], "等弧长重采样保留两端半像素卡心")
	check(ribbon.view.own_world_3d and ribbon.body.mesh.get_aabb().size.z > 1.9
		and ribbon.view.msaa_3d == Viewport.MSAA_4X and ribbon.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR,
		"光带具有闭合截面和独立三维深度，连续采样")
	ribbon.update_visual(.74, delay * .78, delay)
	for edge: int in [2,3,4]:
		view.size = view.size_2d_override * edge / 2
		var shots: Array[Image] = []
		for step: int in 3:
			ribbon.ink.set_shader_parameter("paint", step > 0)
			ribbon.ink.set_shader_parameter("sparks", step == 2)
			ribbon.view.render_target_update_mode = SubViewport.UPDATE_ONCE
			view.render_target_update_mode = SubViewport.UPDATE_ONCE
			shots.append(await _draw(view))
		var diff := preload("res://tests/helpers/cel_layers.gd").measure(shots, edge)
		check(diff.outline == 0 and diff.shade > 32, "明暗网点不改变实心光带轮廓 %s" % view.size)
		check(diff.squares >= 3, "方粒与事件网格对齐，每点边长 %d" % edge)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	ribbon.update_visual(1.0, delay, delay)
	var hit := await _draw(view)
	check(hit.get_pixel(645,218).a > .99 and hit.get_used_rect().end.x <= 680, "亮芯命中实际卡心，短闪不越过半张牌")
	ribbon.update_visual(1.1, delay + .085, delay)
	var tail := (await _draw(view)).get_used_rect()
	check(tail.position.x > hit.get_used_rect().position.x + 90 and tail.end.x <= 706, "命中后短闪收束，尾迹向卡心吸收")
	view.queue_free()
	await process_frame


# 使用实战后排的两端高度。关闭方粒，直接检查三维视口，排除后处理光晕。
func _check_rear_tail() -> void:
	var profile := Profiles.make_soul_ribbon_profile(&"magic_attack", Profiles.get_default_profile(&"magic_attack"))
	profile.trail_length = 0.74 # 潮刃后排实战的拖尾长度
	profile.trail_softness = 0.001 # 采用同一行动的头尾柔化
	var points := PackedVector2Array([Vector2(80, 598), Vector2(80, 109)])
	var ribbon := Renderer.SoulRibbon.new()
	root.add_child(ribbon)
	ribbon.configure(points, profile, Color.CYAN, Color.BLUE)
	ribbon.ink.set_shader_parameter("sparks", false)
	var delay := 0.34
	# 比较同一截面在前锋掠过时与断开前的宽度，排除整条光带同时切成小段的情况。
	ribbon.update_visual(0.42, delay * 0.42, delay)
	var full := await _draw(ribbon.view)
	var y := floori((points[0].lerp(points[1], 0.30).y - ribbon.position.y) * Renderer.SoulRibbon.DENSITY)
	var row := Rect2i(0, y, full.get_width(), 1)
	var shots: Array[Image] = []
	var tips: Array[float] = [0.59, 0.75, 0.84, 0.96] # 收细、主缝、尾部再断、前端脱开
	for tip: float in tips:
		ribbon.update_visual(tip, delay * tip, delay)
		shots.append(await _draw(ribbon.view))
	var strand := shots[0].get_region(row).get_used_rect().size.x
	check(strand > 0 and strand * 2 < full.get_region(row).get_used_rect().size.x, "断开前旧弧已经拉成连续细线")
	for i in shots.size():
		var gaps := _strokes(shots[i]).size() - 1
		check(gaps == i, "飞行第 %d 个采样点应有 %d 处断口，实际 %d 处" % [i + 1, i, gaps])
	_check_alignment(ribbon, shots[-1], 0)
	var first := shots[1].get_used_rect()
	var last := shots[-1].get_used_rect()
	# 从前端往后量圆弧、肩部和中段。圆弧要很快展开，肩部之后不能再鼓起来。
	var widths: Array[int] = []
	for offset: int in [8, 26, 40]:
		var slice := Rect2i(0, last.position.y + offset * Renderer.SoulRibbon.DENSITY, full.get_width(), 1)
		widths.append(shots[-1].get_region(slice).get_used_rect().size.x)
	check(widths[0] > widths[1] * 0.55 and widths[0] < widths[1] * 0.94, "前端以短圆弧过渡到肩部")
	check(widths[2] > widths[1] * 0.72 and widths[2] <= widths[1]
		and widths[2] < profile.beam_height * Renderer.SoulRibbon.DENSITY * 0.58, "子弹形中段略收窄且不外鼓")
	var travel := points[0].distance_to(points[1]) * (tips[-1] - tips[1]) * Renderer.SoulRibbon.DENSITY
	var follow := first.end.y - last.end.y
	check(absf(first.position.y - last.position.y - travel) < 4 and follow > travel * 0.18 and follow < travel * 0.6,
		"前锋保持弹道进度，余线以较慢的速度跟进")
	var previous: Array[Rect2i] = []
	for age: float in [0.020, 0.045]:
		ribbon.update_visual(1.1, delay + age, delay)
		var current := _strokes(await _draw(ribbon.view))
		check(current.size() == 5, "命中后长线再次断开，保留四截余线")
		# 第一段包含命中短闪。其余每段都要整体前移，单看尾端会把原地收短误判为跟进。
		for i in range(1, mini(current.size(), previous.size())):
			check(current[i].get_center().y < previous[i].get_center().y - 2 * Renderer.SoulRibbon.DENSITY
				and current[i].size.y < previous[i].size.y, "第 %d 截余线沿弹道前移并收短" % i)
		previous = current
	ribbon.update_visual(1.3, delay + 0.145, delay)
	check(not (await _draw(ribbon.view)).get_used_rect().has_area(), "消散结束时没有悬空碎片")
	ribbon.update_visual(tips[-1], delay * tips[-1], delay)
	check(shots[-1].get_data() == (await _draw(ribbon.view)).get_data(), "时间轴倒拖后断口与余辉位置一致")
	ribbon.queue_free()
	for side: int in [-1, 1]:
		profile.arc_height = side * 150.0
		ribbon = Renderer.SoulRibbon.new()
		root.add_child(ribbon)
		ribbon.configure(Renderer.sample_curve(points, profile), profile, Color.CYAN, Color.BLUE)
		ribbon.ink.set_shader_parameter("sparks", false)
		ribbon.update_visual(tips[-1], delay * tips[-1], delay)
		_check_alignment(ribbon, await _draw(ribbon.view), side)
		ribbon.queue_free()
	await process_frame


func _check_alignment(ribbon: Renderer.SoulRibbon, image: Image, side: int) -> void:
	# 用原弹道的后半截取横切片。断口跳过，余线只能贴着原弧向外收，直线保持共线。
	var frames: PackedVector4Array = ribbon.ink.get_shader_parameter("frames")
	var scale := Renderer.SoulRibbon.DENSITY
	var samples := 0
	var aligned := true
	for i in range(18, 43):
		var y := floori((-frames[i].y - ribbon.position.y) * scale)
		var row := image.get_region(Rect2i(0, y, image.get_width(), 1)).get_used_rect()
		if not row.has_area(): continue
		var offset := ribbon.position.x + (row.position.x + row.size.x * 0.5) / scale - frames[i].x
		if side == 0:
			aligned = aligned and absf(offset) < 1.0
		else:
			aligned = aligned and offset * side > 0.0 and absf(offset) < 9.0
		samples += 1
	check(samples >= 8 and aligned, "余线沿%s方向收细，保留原弧度" % ["左弧", "直线", "右弧"][side + 1])


func _strokes(image: Image) -> Array[Rect2i]:
	# 从目标往出手卡扫描。连续四个逻辑像素露出背景才分段，忽略末端网点的小孔。
	var bounds := image.get_used_rect()
	var strokes: Array[Rect2i] = []
	for y in range(bounds.position.y, bounds.end.y):
		var row := image.get_region(Rect2i(0, y, image.get_width(), 1)).get_used_rect()
		if not row.has_area(): continue
		row.position.y = y
		if strokes.is_empty() or y - strokes[-1].end.y >= 4 * Renderer.SoulRibbon.DENSITY:
			strokes.append(row)
		else:
			strokes[-1] = strokes[-1].merge(row)
	# 末端熄灭时可能只剩一颗孤立网点，它不构成一段余线。
	for i in range(strokes.size() - 1, -1, -1):
		if strokes[i].size.y <= 2 * Renderer.SoulRibbon.DENSITY:
			strokes.remove_at(i)
	return strokes


func check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: %s" % description)
	else:
		failures += 1
		push_error("FAIL: %s" % description)
