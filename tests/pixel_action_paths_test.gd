extends SceneTree

## 无窗口时验证弧长与图稿。图形模式再核对逐格渲染，传 -- --preview-dir=绝对路径 导出 1× 透明分镜。
const Paths := preload("res://scripts/battle/pixel_action_paths.gd")
const KINDS: Array[StringName] = [&"melee_attack", &"ranged_attack", &"defense_action", &"heal_action", &"magic_attack"]
const CELL := Vector2i(248, 100)
const GRID := Vector2i(3, 5)
const ROUTE := [Vector2(48.25, 71.5), Vector2(70.25, 71.5), Vector2(70.25, 71.5), Vector2(214.25, 29.5)]
const SHORT_ARC := [Vector2(120, 65), Vector2(104, 53), Vector2(120, 41), Vector2(136, 53), Vector2(120, 65)]
var _failed := 0
var _preview_dir := ""
var _view: SubViewport
var _layer: Node2D
var _progress: float
var _tint: Color
var _route := ROUTE


func _initialize() -> void:
	_run.call_deferred()


func _expect(value: bool, description: String) -> void:
	if not value:
		_failed += 1
		push_error(description)


func _run() -> void:
	_check_geometry()
	var names := PackedStringArray()
	for kind in KINDS:
		var variants := Paths.names_for(kind)
		_expect(variants.size() == 3, "%s 缺少变体" % kind)
		for i in variants.size():
			_expect(not variants[i].is_empty() and not names.has(variants[i]), "名称缺失或重复")
			names.append(variants[i])
			var art: Dictionary = Paths.SETS[kind][i]
			var pivot: Vector2i = Vector2i(art.pivot)
			_expect(art.pixels[pivot.y][pivot.x] != ".", "%s 命中锚点为空" % variants[i])
			for row: String in art.pixels:
				_expect(row.length() == art.pixels[0].length(), "%s 行长不一致" % variants[i])
			_check_stamp(art)
	if DisplayServer.get_name() != "headless":
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--preview-dir="):
				_preview_dir = arg.trim_prefix("--preview-dir=")
				_expect(DirAccess.make_dir_recursive_absolute(_preview_dir) == OK, "预览目录不可写")
		await _check_render()
	else:
		print("无窗口模式仅检查折线与原画，实际渲染需图形模式")
	print("像素行动路径 15 款检查", "通过" if _failed == 0 else "失败 %d 项" % _failed)
	quit(mini(_failed, 1))


func _check_stamp(art: Dictionary) -> void:
	# 无窗口也逐格反查原画，顺便覆盖水平直射走的同色区间分支。
	var stamp := Paths.Stamp.new(art)
	var pivot: Vector2 = art.pivot
	for y in art.pixels.size():
		var row: String = art.pixels[y]
		var rebuilt := ""
		for i in stamp.runs.size():
			var run := stamp.runs[i]
			var start := Vector2i(run.position + pivot)
			if start.y != y: continue
			rebuilt = rebuilt.rpad(start.x, ".") + str(stamp.palette[i]).repeat(int(run.size.x))
		var base: int = stamp.start + y * stamp.stride
		var indexed := stamp.pixels.slice(base, base + row.length()).get_string_from_ascii()
		_expect(row == rebuilt.rpad(row.length(), ".") and row == indexed, "%s 直立或转向时第 %d 行与原画不符" % [art.name, y])


func _check_geometry() -> void:
	# 22 水平 + 150 斜向，中途和末尾故意插入重复点。
	var points := PackedVector2Array(ROUTE)
	points.append(points[-1])
	var halfway := Paths._sample_path(points, 0.5, 1.0)
	_expect(halfway == Paths._sample_path(points, 0.5, 1.0, 172.0), "复用弧长后转向或采样位置改变")
	_expect(halfway[0].origin.is_equal_approx(Vector2(131.69, 53.58)), "未按总弧长推进")
	_expect(halfway[64].origin.is_equal_approx(points[1]), "尾迹没有经过折点")
	_expect(halfway[-1].origin.is_equal_approx(points[0]), "尾迹越过起点")
	_expect(Paths._sample_path(points, 1.0, 1.0)[0].origin == points[-1], "终点重复时未能命中")
	var arc := PackedVector2Array([Vector2.ZERO, Vector2(0, -12), Vector2(9, -12), Vector2.ZERO])
	_expect(Paths._sample_path(arc, 0.5, 1.0)[0].origin == Vector2(6, -12), "自疗短弧被拉直")
	_expect(Paths._sample_path(arc, 1.0, 1.0)[0].origin == arc[-1], "自疗弧未返回起点")
	var still := Paths._sample_path(PackedVector2Array([Vector2.ONE, Vector2.ONE]), 1.0, 1.0)
	_expect(still.size() == 1 and still[0].origin == Vector2.ONE, "零长路径未保留主体")
	var fold := Paths._sample_path(PackedVector2Array([Vector2.ZERO, Vector2.UP * 3.0, Vector2.ZERO]), 1.0, 1.0)
	_expect(fold[3].x == Vector2.UP, "折返点两侧重合时应保留原来的局部方向")


func _draw_grid() -> void:
	for row in KINDS.size():
		for col in 3:
			var points := PackedVector2Array(_route)
			for i in points.size():
				points[i] += Vector2(CELL * Vector2i(col, row))
			Paths.draw_path(_layer, KINDS[row], col, points, _progress, _tint)


func _frame(progress: float, zoom := 1, tint := Color.WHITE) -> Image:
	_view.size = CELL * GRID * zoom
	_layer.scale = Vector2.ONE * zoom
	_progress = progress
	_tint = tint
	_layer.queue_redraw()
	await RenderingServer.frame_post_draw
	return _view.get_texture().get_image()


func _check_render() -> void:
	_view = SubViewport.new()
	_view.transparent_bg = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	_layer = Node2D.new()
	_layer.draw.connect(_draw_grid)
	_view.add_child(_layer)
	var flight: Image
	var sizes := PackedInt32Array()
	var outlines := {}
	for p: float in [0.0, 0.75, 1.0, 1.16, 1.32, 1.40]:
		var picture := await _frame(p)
		if p == 0.75:
			flight = picture
		if not _preview_dir.is_empty():
			_expect(picture.save_png(_preview_dir.path_join("paths_%03d.png" % roundi(p * 100))) == OK, "预览写入失败")
		for row in KINDS.size():
			for col in 3:
				var tile := picture.get_region(Rect2i(CELL * Vector2i(col, row), CELL))
				var name := Paths.names_for(KINDS[row])[col]
				var rect := tile.get_used_rect()
				if p == 1.40:
					_expect(not rect.has_area(), "%s 未消失" % name)
					continue
				_expect(rect.has_area(), "%s 进度 %s 为空" % [name, p])
				if p == 1.0:
					_expect(tile.get_pixelv(Vector2i(ROUTE[-1].round())).a == 1.0, "%s 未命中" % name)
					if Paths.SETS[KINDS[row]][col].has("inset"):
						_check_front(tile, name)
					sizes.append(rect.size.x)
				if p > 1.0:
					_expect(rect.size.x < sizes[row * 3 + col], "%s 命中后尾迹未缩短" % name)
				if p == 0.75:
					var rgba := tile.get_data()
					var mask := PackedByteArray()
					for index in range(3, rgba.size(), 4):
						mask.append(rgba[index])
					_expect(not outlines.has(hash(mask)), "%s 轮廓重复" % name)
					outlines[hash(mask)] = true
					_expect(mask.count(0) + mask.count(255) == mask.size(), "%s 有半透明边缘" % name)
	var repeated := await _frame(0.75)
	_expect(flight.get_data() == repeated.get_data(), "相同进度重绘发生变化")
	var colored := await _frame(0.75, 1, Color("0095ff"))
	for row in KINDS.size():
		for col in 3:
			var rect := Rect2i(CELL * Vector2i(col, row), CELL)
			var changed := flight.get_region(rect).get_data() != colored.get_region(rect).get_data()
			_expect(changed, "%s 元素提示色未生效" % Paths.names_for(KINDS[row])[col])
	var enlarged := await _frame(0.75, 2)
	flight.resize(enlarged.get_width(), enlarged.get_height(), Image.INTERPOLATE_NEAREST)
	_expect(flight.get_data() == enlarged.get_data(), "放大后存在不完整的逻辑像素")
	_route = SHORT_ARC
	for p: float in [0.5, 1.0]:
		var arc := await _frame(p)
		if not _preview_dir.is_empty():
			_expect(arc.save_png(_preview_dir.path_join("arc_%03d.png" % roundi(p * 100))) == OK, "短弧预览写入失败")
		for col in 3:
			var origin := CELL * Vector2i(col, KINDS.find(&"heal_action"))
			var at := origin + Vector2i(SHORT_ARC[2 if p == 0.5 else 4])
			_expect(arc.get_pixelv(at).a == 1.0, "自疗第 %d 款偏离短弧" % col)
	_view.queue_free()
	await process_frame


func _check_front(tile: Image, name: String) -> void:
	# 允许取整误差，检查拖尾方笔不会穿过兵器锋面。
	var tip: Vector2 = ROUTE[-1].round()
	var direction: Vector2 = ROUTE[-2].direction_to(ROUTE[-1])
	for x in range(int(tip.x) - 12, CELL.x):
		for y in CELL.y:
			if tile.get_pixel(x, y).a > 0 and (Vector2(x, y) - tip).dot(direction) > 1.0:
				_expect(false, "%s 拖尾超出锋面" % name)
				return
