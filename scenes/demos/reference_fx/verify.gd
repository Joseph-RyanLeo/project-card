extends SceneTree

## 可独立运行。设置 CARD_PREVIEW_DIR 时在真实渲染器下顺序输出无声预览帧。
const Demo = preload("EmberTide.tscn")
const Beats = preload("beats.gd")
const FPS := 60 # 与演示的单帧步长一致
var stage := Demo.instantiate()
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failed = true
		push_error(msg)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	stage._input(event)


func _run() -> void:
	root.add_child(stage)
	stage.set_process(false)
	await process_frame
	var shards: MultiMesh = stage.get_node("Shards").multimesh
	for i: int in Beats.STONES.size():
		_check(is_equal_approx(Beats.sweep_radius(Beats.sweep_contact(i)),Beats.STONES[i].length()), "回刃与靶石脱节")
	_key(KEY_SPACE)
	stage._process(1.)
	_check(not stage.playing and stage.seconds == 0., "暂停时钟仍在走")
	_key(KEY_RIGHT)
	_check(is_equal_approx(stage.seconds, 1.0 / FPS), "单帧推进")
	_key(KEY_LEFT)
	_check(is_zero_approx(stage.seconds), "倒退单帧")
	_key(KEY_S)
	_key(KEY_2)
	stage._process(.2)
	_check(is_equal_approx(stage.seconds, Beats.MARKS[1]+.05), "跳段或慢放错误")
	_key(KEY_S)
	stage.seek(Beats.LOOP-.025)
	stage._process(.05)
	_check(is_equal_approx(stage.seconds, .025), "末帧没有正确回卷")
	var click := InputEventMouseButton.new()
	click.position = root.get_visible_rect().size * Vector2(.5,.91)
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	stage._input(click)
	_check(not stage.playing and is_equal_approx(stage.seconds, Beats.LOOP*.5), "时间轴定位")
	click.pressed = false
	stage._input(click)
	var sample := Beats.BREAK+.09
	stage.seek(sample)
	var shape := shards.get_instance_transform(shards.visible_instance_count-1)
	var peak_count := shards.visible_instance_count
	_key(KEY_R)
	_check(stage.seconds == 0. and stage.playing, "重播未复位")
	stage.seek(sample)
	_check(peak_count == shards.visible_instance_count and
			shape.is_equal_approx(shards.get_instance_transform(peak_count-1)), "重播碎片不一致")
	for t: float in [.68, 2.50, 2.92, 4.21]:
		stage.seek(t)
		_check(stage.get_node("Waves").get_children().any(func(part):
			return part.visible and part.mesh != null and part.mesh.get_surface_count() > 0
		), "关键帧缺少曲面 %.3f" % t)
	var out := OS.get_environment("CARD_PREVIEW_DIR")
	if out:
		if DisplayServer.get_name() == "headless" or DirAccess.make_dir_recursive_absolute(out) != OK:
			push_error("预览需要图形渲染器和可写目录")
			quit(1)
			return
		stage.playing = false
		stage.get_node("Overlay").hide()
		stage.seek(2.5)
		await RenderingServer.frame_post_draw
		var original := root.get_texture().get_image()
		stage.angles = Vector2(-1.06,.44)
		stage.seek(2.5)
		await RenderingServer.frame_post_draw
		var side := root.get_texture().get_image()
		_check(side.get_data() != original.get_data(), "侧视机位没有切换")
		side.save_png(out.path_join("side.png"))
		_key(KEY_HOME)
		stage.seek(.1)
		await RenderingServer.frame_post_draw
		stage.seek(2.5)
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().get_data() == original.get_data(), "同机位回放出现像素差异")
		_key(KEY_G)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("raw.png"))
		_key(KEY_G)
	var peak := 0
	var costs := PackedInt64Array()
	for frame: int in roundi(Beats.LOOP*FPS):
		var start := Time.get_ticks_usec()
		stage.seek(float(frame)/FPS)
		costs.append(Time.get_ticks_usec()-start)
		peak = maxi(peak,shards.visible_instance_count)
		if out:
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			_check(image.save_jpg(out.path_join("%04d.jpg"%frame), .975) == OK, "预览帧写入失败")
			if frame%60 == 0: print("render ", frame, " ", image.get_size())
	_check(peak < shards.instance_count, "碎片池容量不足")
	stage.seek(Beats.LOOP)
	for part in stage.get_node("Waves").get_children():
		_check(not part.visible, "末帧残留波面")
	costs.sort()
	print("EmberTide ", "FAIL" if failed else "PASS", " | 帧数 ", costs.size(), " | 碎片峰值 ",
			peak, " | seek CPU 中位数及 P95 微秒 ", costs[costs.size()/2]," / ",costs[floori(costs.size()*.95)])
	stage.queue_free()
	await process_frame
	quit(1 if failed else 0)
