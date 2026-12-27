extends SceneTree

## 用透明视口读取真正的绘制结果。排除卡图底色后，直接检查烟层、封印与相邻槽的像素。
const Visual = preload("res://scripts/battle/hand_drawn/keyword_visual.gd")
const Catalog = Visual.Catalog
const ORIGIN := Vector2i(124,124) # 卡心到视口边界的距离，含烟尾与解除余量
var view := SubViewport.new()
var failures := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("透明度验证需要图形设备，使用 --audio-driver Dummy 运行")
		quit(0)
		return
	view.size = ORIGIN*2
	view.transparent_bg = true
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	for edition: int in [Catalog.MAGIC_STYLE, Catalog.KEYWORD_STYLE]:
		await _exercise(edition)
	view.queue_free()
	await process_frame
	print("持续状态透明度、范围、解除共 %d 项，%d 失败" % [checks,failures])
	quit(1 if failures else 0)


func _exercise(edition: int) -> void:
	for extent: Vector2i in [Vector2i(16,16),Vector2i(23,23),Vector2i(88,98)]:
		var bounds := Rect2i(ORIGIN-extent/2,extent)
		var rect := Rect2(bounds.position-ORIGIN,extent)
		var fx := _create(&"cover",edition,{"region":rect})
		for sec: float in [.1,.28,.63,1.13,1.79]:
			var shot := await _render(fx,sec)
			_check(bounds.encloses(shot.get_used_rect()), "封印像素越出槽位 %s @ %.2f" % [extent,sec])
			if sec < .28: continue
			var partial := 0
			for y: int in range(bounds.position.y,bounds.end.y):
				for x: int in range(bounds.position.x,bounds.end.x):
					var a := shot.get_pixel(x,y).a
					if a > .03 and a < .96: partial += 1
			_check(partial > bounds.get_area()*.60, "封印底下应仍透出原图 %s @ %.2f" % [extent,sec])
		await _release(fx,bounds if edition == Catalog.KEYWORD_STYLE else Rect2i())
	var shadow := _create(&"shadow",edition,{})
	for sec: float in [.61,1.42,2.91,4.08,5.43]:
		var shot := await _render(shadow,sec)
		var center := Rect2i(ORIGIN+Vector2i(-19,-43),Vector2i(38,33))
		var a_sum := 0.0
		var partial := 0
		for y: int in shot.get_height():
			for x: int in shot.get_width():
				var a := shot.get_pixel(x,y).a
				if center.has_point(Vector2i(x,y)): a_sum += a
				if a > .1 and a < .95: partial += 1
		_check(a_sum/center.get_area() < .22, "人物面部需要保留透光空间")
		_check(partial > 600, "影蔽应有可辨认的半透明烟层")
	await _release(shadow)


func _create(key: StringName, edition: int, ctx: Dictionary) -> Node2D:
	var fx := Visual.new()
	fx.setup(key,edition,null,ctx)
	fx.position = ORIGIN
	view.add_child(fx)
	return fx


func _render(fx: Node2D, seconds: float) -> Image:
	fx.sample(seconds)
	await RenderingServer.frame_post_draw
	return view.get_texture().get_image()


func _release(fx: Node2D, bounds := Rect2i()) -> void:
	fx.ctx.releasing = true
	fx.ctx.source_time = fx.time
	if bounds.has_area():
		for sec: float in [.06,.17,.26,.33]:
			var used := (await _render(fx,sec)).get_used_rect()
			_check(not used.has_area() or bounds.encloses(used), "晶锁解除越界 %s @ %.2f" % [bounds,sec])
	var shot := await _render(fx,Catalog.KeywordCels.RELEASE)
	_check(not shot.get_used_rect().has_area(),"解除后无残留像素")
	fx.retire()


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
