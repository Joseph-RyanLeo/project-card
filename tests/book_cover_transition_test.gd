extends "res://tests/d3_3_gallery_test.gd"

## 在两种原稿尺寸下验证书页配准、实时贴图、翻页中收书和再次打开。
func _run() -> void:
	create_timer(30).timeout.connect(func(): push_error("立体书册专项检查超时"); quit(1))
	root.size = Vector2i(1280, 720)
	var gallery := preload("res://scripts/ui/gallery_book.gd").new()
	gallery.progress = fixture(Catalog.new())
	await _exercise(gallery, gallery.change_page.bind(1), 1)
	var settings := preload("res://scripts/ui/settings_book.gd").new()
	await _exercise(settings, settings._select_chapter.bind(3), 3)
	print("3D book checks: %d, failures: %d" % [checks, failures])
	quit(1 if failures else 0)


func _exercise(panel: Control, turn: Callable, count: int) -> void:
	root.add_child(panel)
	var cover = panel._cover
	var original: Control = panel._book
	var paper: Control = panel._paper
	var stage: SubViewport = cover._view
	var paint: SubViewport = original.get_viewport()
	var model: Node3D = cover._model
	panel.animate_book(true)
	check(cover.animating and stage.own_world_3d and cover._lid != cover._buckle, "独立三维视口、封面轴与搭扣轴")
	check(paint == cover._snapshot and original.mouse_behavior_recursive == Control.MOUSE_BEHAVIOR_DISABLED,
		"合成真实双页时屏蔽交互")
	while cover.animating: await process_frame
	await frames()
	check(original.get_viewport() == paint and original.scale == Vector2.ONE and original.position == Vector2.ZERO,
		"展开不搬移原控件")
	check(cover._view == stage and cover._model == model and cover._screen.visible and paint.render_target_update_mode == SubViewport.UPDATE_ALWAYS,
		"落平时保留同一模型和实时画布")
	if DisplayServer.get_name() != "headless":
		_check_alignment(cover)
		await RenderingServer.frame_post_draw
		var rendered := stage.get_texture().get_image()
		check(rendered.get_pixel(760, 360).a > 0.9 and rendered.get_pixel(255, 360).a > 0.9, "静止阅读时双页均由三维场景渲染")
		_check_stack(rendered, int(cover._paper.position.x), 16 if count == 3 else 18)
		# 原稿的中缝比纸面暗。跨轴成对采样，避免只验证贴图矩形而漏掉偏向一侧的压条。
		var mid := rendered.get_width() / 2
		var y := int(cover._paper.position.y) - 9
		var left := rendered.get_pixel(mid - 23, y)
		var right := rendered.get_pixel(mid + 22, y)
		check(left.a > 0.9 and right.a > 0.9 and absf(left.r - right.r) < 0.08,
			"封皮上缘深色压条在中缝两侧对称")
		var fold := rendered.get_pixel(mid, 360)
		check(fold.r < rendered.get_pixel(mid + 3, 360).r and fold.is_equal_approx(rendered.get_pixel(mid - 1, 360)),
			"像素原稿的深色折痕平分在画面中心两侧")
	if count == 3:
		check(cover._scraps.size() == 6 and cover._scraps[0].mesh is PlaneMesh, "视频设置六枚剪贴纸有独立网格")
		var popup: PopupMenu = panel.display_option.get_popup()
		panel.display_option.show_popup()
		await frames()
		check(popup.visible and cover._scraps.any(func(item: MeshInstance3D): return not item.visible), "弹窗遮住纸片且不会被阴影切断")
		popup.hide()
		await frames()
		check(cover._scraps.all(func(item: MeshInstance3D): return item.visible), "关闭弹窗恢复剪贴纸")
	turn.call()
	check(is_instance_valid(panel._turn_overlay), "正常翻页")
	panel._page_tween.pause()
	panel._page_tween.custom_step(0.21)
	await frames()
	var curl: CollectionPageCurl = panel._turn_overlay.get_node("MovingPage")
	check(curl.position + Vector2(0, curl.size.y * 0.5) == Vector2(stage.size) * 0.5,
		"翻页轴中点与画面中心重合")
	check(curl.spatial and cover._leaves.size() == count and cover._leaves[0].get_node("Sheet") is MeshInstance3D,
		"每张活动纸拥有独立三维网格")
	check(cover._leaves[0].shadow.y > 0 and cover._leaves[0].has_node("Bookmark"), "纸边抬高并携带三维书签")
	if count == 3:
		check(cover._leaves[0].has_node("PaperSlip") and cover._leaves[-1].has_node("PaperSlip"), "旧页正面和新页背面的剪贴纸随网格弯曲")
		if DisplayServer.get_name() != "headless":
			curl.progress = 0.5
			await RenderingServer.frame_post_draw
			var turning := stage.get_texture().get_image()
			var dotted := false
			for x: int in range(640, 1040, 2):
				if _has_dots(turning, x, 416):
					dotted = true
					break
			check(dotted, "连翻时空白纸面接住活动纸的网点投影")
	panel.animate_book(false)
	check(not is_instance_valid(panel._turn_overlay) and paper.visible and cover._leaves.is_empty(), "翻页中合书先收回卷页")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		check(stage.get_texture().get_image().get_pixel(760, 360).a > 0.9, "合书首帧右页可见")
	while cover.animating: await process_frame
	await frames()
	check(not cover._screen.visible and stage.render_target_update_mode == SubViewport.UPDATE_DISABLED and paint.render_target_update_mode == SubViewport.UPDATE_DISABLED,
		"合上后停止两层视口绘制")
	await panel.animate_book(true)
	await frames()
	check(panel._paper == paper and original.is_visible_in_tree() and original.mouse_behavior_recursive == Control.MOUSE_BEHAVIOR_INHERITED and cover._model == model,
		"重开复用模型与控件并恢复输入")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var reopened := stage.get_texture().get_image()
		var edge := int(cover._paper.position.x)
		check(_has_dots(reopened, edge - 4, 132) and not _has_dots(reopened, edge - 18, 132),
			"翻到左侧的首枚书签只在纸边下方出现点阵阴影")
	panel.queue_free()
	await frames()


func _has_dots(image: Image, x: int, y: int) -> bool:
	var first := image.get_pixel(x, y)
	var second := image.get_pixel(x, y + 2)
	return absf(first.get_luminance() - second.get_luminance()) > 0.08 \
		and first == image.get_pixel(x + 1, y + 1) and second == image.get_pixel(x + 1, y + 3) \
		and first == image.get_pixel(x, y + 8)


func _check_stack(image: Image, edge: int, width: int) -> void:
	# 避开书签，在两侧书口分别量旧稿宽度和各层分界。
	for side: int in [-1, 1]:
		var start := edge - 1 if side < 0 else image.get_width() - edge
		var lines := 0
		var previous := image.get_pixel(start, 420).r
		for i: int in range(1, width):
			var red := image.get_pixel(start + side * i, 420).r
			if previous - red > 0.06: lines += 1
			previous = red
		check(lines >= 3 and previous > image.get_pixel(start + side * width, 420).r + 0.07,
			"书口按原稿露出 %d 像素并显示分层，方向 %d" % [width, side])


func _check_alignment(cover: Control) -> void:
	var camera: Camera3D = cover._view.get_camera_3d()
	var spine: float = cover._paper.end.x
	var canvas := Vector2(cover._view.size)
	check(Vector2(spine, cover._paper.get_center().y) == canvas * 0.5
		and camera.unproject_position(cover._lid.global_position).distance_to(canvas * 0.5) < 0.1,
		"书脊、封面铰链与画面中心重合")
	for side: int in 2:
		var board: MeshInstance3D = cover._boards[side]
		var quad := board.mesh as QuadMesh
		var corner := quad.size * Vector2(-0.5, 0.5)
		var top := camera.unproject_position(board.to_global(Vector3(corner.x, corner.y, 0.0)))
		var bottom := camera.unproject_position(board.to_global(Vector3(-corner.x, -corner.y, 0.0)))
		var left := side == 1
		check(top.distance_to(Vector2(0.0 if left else spine, 0)) < 0.1 and bottom.distance_to(Vector2(spine if left else canvas.x, canvas.y)) < 0.1,
			"原稿四角和书脊投影误差小于0.1像素")
	var stack: MeshInstance3D = cover._model.get_node("BackLeaves")
	var height: float = stack.get_aabb().size.z * stack.global_basis.z.length() / cover.MODEL_PX
	check(absf(height - cover._paper.size.y) < 0.1, "纸叠高度与各自书页原稿对齐")
