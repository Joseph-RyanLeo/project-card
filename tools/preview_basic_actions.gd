extends SceneTree

## 按正式舞台和战斗时间导出 25 类正式款，命令末尾可用 -- 选择类别 ID 或 color_00 至 color_10。

const Stage = preload("res://scripts/tools/hand_drawn_stage.gd")
const Catalog = Stage.Catalog
const FPS := 40 # 每战斗秒导出的分帧数
var output := OS.get_temp_dir().path_join("card-cel-frames")
var view := SubViewport.new()
var stage := Stage.new()


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	if OS.has_environment("CARD_PREVIEW_DIR"): output = OS.get_environment("CARD_PREVIEW_DIR")
	root.size = Vector2i(1024, 640)
	view.size = Vector2i(Stage.VIEW) * 2
	view.size_2d_override = Vector2i(Stage.VIEW)
	view.size_2d_override_stretch = true
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	view.add_child(stage)
	var texture := TextureRect.new()
	texture.texture = view.get_texture()
	root.add_child(texture)
	var selection := OS.get_cmdline_user_args()
	var examples := {&"melee_attack":6, &"ranged_attack":1, &"magic_attack":7, &"heal_action":3, &"defense_action":9}
	var jobs := []
	for item: StringName in Catalog.all():
		jobs.append([item, String(item), examples.get(item, 0)])
	for i in Stage.COLOR_NAMES.size():
		jobs.append([&"melee_attack", "color_%02d"%i, i])
	for job: Array in jobs:
		var key: StringName = job[0]
		var tag: String = job[1]
		if selection.size() and not selection.has(tag): continue
		var folder := output.path_join(tag)
		if DirAccess.make_dir_recursive_absolute(folder) != OK:
			quit(1)
			return
		var style := Catalog.default_style(key)
		stage.color_example = job[2]
		stage.select(key, style)
		await process_frame
		await RenderingServer.frame_post_draw
		var length := stage.duration
		var count := ceili(length * FPS)
		var hold := 0 if key in Catalog.LOOPS else 10 # 单次演出末尾停留 0.25 秒
		var info := {"key": key, "demo": Stage.COLOR_NAMES[job[2]], "title": Catalog.label(key), "name": Catalog.names(key)[style], "number": style + 1,
			"duration": length, "impact":stage.impact_delay, "frames":count+hold, "fps":FPS}
		for frame in count + hold:
			stage.seek(minf(length, frame / float(FPS)))
			await RenderingServer.frame_post_draw
			var result := view.get_texture().get_image()
			if result.save_png(folder.path_join("%04d.png" % frame)) != OK:
				quit(2)
				return
		var data := FileAccess.open(folder.path_join("meta.json"), FileAccess.WRITE)
		data.store_string(JSON.stringify(info))
		data.close()
		print(folder, " ", count + hold, " 帧")
	view.queue_free()
	texture.queue_free()
	await process_frame
	quit(0)
