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
	vp.size = Vector2i(24 * OPACITY.size(), 24)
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
	await process_frame
	await RenderingServer.frame_post_draw
	var before := vp.get_texture().get_image()
	layer.position.x += 1
	await process_frame
	await RenderingServer.frame_post_draw
	var after := vp.get_texture().get_image()
	for i in OPACITY.size():
		var total := 0.0
		var darkest := 0.0
		var lightest := 1.0
		var stable := true
		var paired := true
		# 在色块内部取一个 8×8 周期，避开移动后的边缘。
		for y in range(4, 12):
			for x in range(i * 24 + 4, i * 24 + 12):
				var alpha := before.get_pixel(x, y).a
				total += alpha
				darkest = maxf(darkest, alpha)
				lightest = minf(lightest, alpha)
				paired = paired and alpha == before.get_pixel(x - x % 2, y - y % 2).a
				stable = stable and alpha == before.get_pixel(x + 8, y).a and alpha == after.get_pixel(x, y + 8).a
		var value: float = OPACITY[i]
		_check(paired, "同一 2×2 网点内的像素不一致")
		_check(stable, "点阵随物件移动时发生跳变")
		_check(absf(total / 64 - value) < 0.01, "阴影平均透明度偏离原值 %s" % value)
		if value == 0.0 or value == 1.0:
			_check(lightest == value and darkest == value, "透明或实色像素不应出现点阵")
		else:
			_check(darkest - lightest > 0.15, "缺少明暗交错的像素 %s" % value)
	vp.queue_free()
	await process_frame
	print("像素阴影 GPU 检查", "失败" if failed else "通过")
	quit(1 if failed else 0)
