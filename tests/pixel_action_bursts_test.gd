extends SceneTree

## python3 tools/run_godot.py --check-errors -- --script res://tests/pixel_action_bursts_test.gd
## 命令末尾加 -- /private/tmp/目录，可另存 30 款并排的透明逐帧图。无窗口模式验证轮廓、接口和绘制调用。
const Bursts := preload("res://scripts/battle/pixel_action_bursts.gd")
const KINDS := [&"melee_attack", &"ranged_attack", &"defense_action", &"heal_action", &"magic_attack"]
const TILE := 136 # 留出一张卡的高度，防止相邻样本重叠
const SIZE := Vector2i(TILE * 6, TILE * 5)
const AIM := Vector2(0.6, -0.8)
var failed := false


class Sheet extends Node2D:
	var t := 0.0
	var direction := AIM
	var tint := Color.WHITE
	var offset := Vector2.ZERO
	var draws := 0

	func _draw() -> void:
		for y in KINDS.size():
			for x in 6:
				var center := Vector2(x + 0.5, y + 0.5) * TILE + Vector2.ONE + offset
				Bursts.draw_burst(self, KINDS[y], x % 3, x >= 3, center, direction, t, tint)
		draws += 1


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func _render(vp: SubViewport, sheet: Sheet, t: float) -> Image:
	sheet.t = t
	sheet.queue_redraw()
	await process_frame
	if DisplayServer.get_name() == "headless": return null
	await RenderingServer.frame_post_draw
	return vp.get_texture().get_image()


func _check_grid(image: Image) -> bool:
	for y in range(0, image.get_height(), 2):
		for x in range(0, image.get_width(), 2):
			var c := image.get_pixel(x, y)
			if c.a != 0.0 and c.a != 1.0: return false
			if c != image.get_pixel(x + 1, y) or c != image.get_pixel(x, y + 1) or c != image.get_pixel(x + 1, y + 1):
				return false
	return true


func _check_sheet(image: Image, t: float) -> void:
	var samples := {}
	for y in KINDS.size():
		for x in 6:
			var name := Bursts.names_for(KINDS[y], x >= 3)[x % 3]
			var tile := image.get_region(Rect2i(x * TILE, y * TILE, TILE, TILE))
			var bounds := tile.get_used_rect()
			_check(bounds.has_area() == (t < 1), "%s 在 %.2f 帧可见性错误" % [name, t])
			if t >= 1: continue
			_check(bounds.position.x > 0 and bounds.position.y > 0 and bounds.end.x < TILE and bounds.end.y < TILE, "%s 在 %.2f 触及样本边缘 %s" % [name, t, bounds])
			if t <= 0.35:
				var key := hash(tile.get_data())
				_check(not samples.has(key), name + " 与其他款逐像素相同")
				samples[key] = true


func _check_oval_rows() -> void:
	const CELL := Bursts.Grid.CELL
	for radius: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(4, 4), Vector2i(13, 8)]:
		var rows := Bursts.Grid._oval_rows(radius.x, radius.y)
		var y := -radius.y
		var last_width := -1
		for rect in rows:
			_check(rect.position.y == y * CELL and rect.size.x != last_width, "椭圆色块断行或相邻等宽行没有合并")
			last_width = int(rect.size.x)
			for _row in int(rect.size.y / CELL):
				var x := floori((radius.x + 0.45) * sqrt(1.0 - pow(y / (radius.y + 0.45), 2)))
				_check(rect.position.x == -x * CELL and rect.size.x == (2 * x + 1) * CELL, "合并后的椭圆轮廓改变")
				y += 1
		_check(y == radius.y + 1, "椭圆缺行或越界")


func _run() -> void:
	_check_oval_rows()
	var names := {}
	for kind: StringName in KINDS:
		for hit: bool in [false, true]:
			var options := Bursts.names_for(kind, hit)
			_check(options.size() == 3, "%s 款数错误" % kind)
			for name in options:
				_check(not name.is_empty() and not names.has(name), name + " 名称重复或为空")
				names[name] = true
	var vp := SubViewport.new()
	vp.size = SIZE
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var sheet := Sheet.new()
	vp.add_child(sheet)
	var output := OS.get_cmdline_user_args()
	var export_frames := not output.is_empty() and DisplayServer.get_name() != "headless"
	if export_frames: _check(DirAccess.make_dir_recursive_absolute(output[0]) == OK, "无法创建预览目录")
	var reference: Image
	for frame in 21:
		var t := frame / 20.0
		var image := await _render(vp, sheet, t)
		if image == null: continue
		_check_sheet(image, t)
		_check(_check_grid(image), "%.2f 时斜向图像含半透明像素或跨格色块" % t)
		if frame == 4:
			reference = image
		if export_frames:
			_check(image.save_png(output[0].path_join("frame_%02d.png" % frame)) == OK, "无法写入预览")
	_check(sheet.draws >= 20, "没有逐帧调用绘制函数")
	if reference != null:
		sheet.offset = Vector2(-0.43, 0.34)
		var repeat := await _render(vp, sheet, 0.2)
		_check(reference.get_data() == repeat.get_data(), "倒放到相同一帧或同格内移动后画面发生变化")
		sheet.tint = Color("b05dff")
		var tinted := await _render(vp, sheet, 0.2)
		_check(reference.get_data() != tinted.get_data(), "元素提示色未生效")
		sheet.tint = Color.WHITE
		for axis: Vector2 in [Vector2.ZERO, Vector2.LEFT, Vector2.DOWN]:
			sheet.direction = axis
			var other := await _render(vp, sheet, 0.2)
			_check_sheet(other, 0.2)
			_check(_check_grid(other), "转向后色块未对齐或出现半透明边缘")
			if export_frames:
				_check(other.save_png(output[0].path_join("axis_%d_%d.png" % [axis.x, axis.y])) == OK, "无法写入方向预览")
			_check_sheet(await _render(vp, sheet, 0.85), 0.85)
	vp.queue_free()
	await process_frame
	print("像素发出与命中 | %d 款 | %s | %s" % [names.size(), "无窗口调用" if reference == null else "实际渲染", "失败" if failed else "通过"])
	quit(1 if failed else 0)
