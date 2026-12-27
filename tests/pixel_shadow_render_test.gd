extends SceneTree

## 在真实 GPU 上检查点阵周期、透明边界、亮度和移动后的稳定性。
const SHADOW := preload("res://shaders/pixel_shadow.tres")
const OPACITY := [0.0, 0.08, 0.28, 0.32, 0.38, 0.56, 1.0]
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("像素阴影需要真实 GPU，跳过无窗口模式")
		quit()
		return
	var vp := SubViewport.new()
	vp.size_2d_override = Vector2i(24 * (OPACITY.size() + 1), 24)
	vp.size_2d_override_stretch = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var layer := Node2D.new()
	vp.add_child(layer)
	for i in OPACITY.size():
		var rect := ColorRect.new()
		rect.size = Vector2(24, 24)
		rect.position.x = i * 24
		rect.color = Color(Color.BLACK, OPACITY[i])
		rect.material = SHADOW
		layer.add_child(rect)
	# 使用恒定暗色图格检查装备背光，避免节点染色提前进入明度计算。
	var tile := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	tile.fill(Color(0.32, 0.32, 0.32))
	var icon := TextureRect.new()
	icon.texture = ImageTexture.create_from_image(tile)
	icon.position.x = 24 * OPACITY.size()
	icon.material = preload("res://shaders/indicator_light.tres")
	layer.add_child(icon)
	for dot_size in [2, 3, 4]:
		vp.size = vp.size_2d_override * dot_size / 2
		layer.position.x = 0
		await process_frame
		await RenderingServer.frame_post_draw
		var before := vp.get_texture().get_image()
		layer.position.x += 1
		await process_frame
		await RenderingServer.frame_post_draw
		_check_pattern(before, vp.get_texture().get_image(), dot_size)
	vp.queue_free()
	await process_frame
	print("像素阴影 GPU 检查", "失败" if failed else "通过")
	quit(1 if failed else 0)



func _check_pattern(before: Image, after: Image, dot_size: int) -> void:
	var period := dot_size * 4
	var tile := dot_size * 12
	for i in OPACITY.size() + 1:
		var light := i == OPACITY.size()
		var total := 0.0
		var darkest := 0.0
		var lightest := 1.0
		var stable := true
		var paired := true
		# 在每块内部取一个完整的 4×4 网点周期，避开移动后的边缘。
		for y in range(dot_size * 2, dot_size * 6):
			for x in range(i * tile + dot_size * 2, i * tile + dot_size * 6):
				var sample := before.get_pixel(x, y)
				var level := sample.r if light else sample.a
				total += level
				darkest = maxf(darkest, level)
				lightest = minf(lightest, level)
				paired = paired and sample == before.get_pixel(x - x % dot_size, y - y % dot_size)
				stable = stable and sample == before.get_pixel(x + period, y) and sample == after.get_pixel(x, y + period)
		_check(paired, "同一 %d 像素网点内的颜色不一致" % dot_size)
		_check(stable, "点阵随物件移动时发生跳变")
		var mean := total / (period * period)
		if light:
			_check(absf(mean - 0.32) < 0.01 and darkest - lightest > 0.01, "装备暗面保留网点与平均亮度")
			continue
		var value: float = OPACITY[i]
		_check(absf(mean - value) < 0.01, "阴影平均透明度偏离原值 %s" % value)
		if value == 0.0 or value == 1.0:
			_check(lightest == value and darkest == value, "透明或实色像素不应出现点阵")
		else:
			_check(darkest - lightest > 0.15, "缺少明暗交错的像素 %s" % value)
	print("已核对投影与装备暗部，网点边长 %d，周期 %d" % [dot_size, period])
