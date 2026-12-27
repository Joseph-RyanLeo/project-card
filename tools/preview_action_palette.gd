extends SceneTree

## 正式共用 Stage，60fps 原速分帧；卡面保持原生尺寸，慢放只改变视频帧延时。
const Stage = preload("res://scripts/tools/hand_drawn_stage.gd")
const KEYS := Stage.Profiles.PIXEL_ACTIONS
const EXAMPLES := [6, 6, 6, 6, 7, 0, 9, 3, 10] # 两种双色、混沌、连星和单色
var stages: Array[Stage] = []


func _initialize() -> void: _run.call_deferred()


func _run() -> void:
	var folder := OS.get_environment("CARD_PREVIEW_DIR")
	if folder.is_empty(): folder = OS.get_temp_dir().path_join("card-action-previews")
	DirAccess.make_dir_recursive_absolute(folder)
	if OS.get_cmdline_user_args().has("ui"):
		root.size = Vector2i(1280, 720)
		var preview := preload("res://scripts/tools/hand_drawn_preview.gd").new()
		root.add_child(preview)
		preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		preview.select(0)
		preview.choose(Stage.Catalog.ACTION_STYLE)
		preview._colors.select(6)
		preview._colors.item_selected.emit(6)
		preview._freeze(.08)
		for i in 4: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("debugger.png"))
		quit()
		return
	var basic := OS.get_cmdline_user_args().has("basic")
	var columns := 2 if basic else 3
	var examples := [1, 7, 3, 9] if basic else EXAMPLES
	var directory := folder.path_join("basic" if basic else "palette")
	root.size = Vector2i(Stage.VIEW) * columns
	DirAccess.make_dir_recursive_absolute(directory)
	for i: int in examples.size():
		var stage := Stage.new()
		root.add_child(stage)
		stage.position = Vector2(i % columns, floori(float(i) / columns)) * Stage.VIEW
		stage.color_example = examples[i]
		stage.select(KEYS[i + 1 if basic else i % KEYS.size()], Stage.Catalog.ACTION_STYLE)
		stages.append(stage)
		var label := Label.new()
		label.text = Stage.Catalog.label(stage.key)+" / "+Stage.COLOR_NAMES[stage.color_example]
		label.position = stage.position + Vector2(12, 12)
		root.add_child(label)
	for f in 72:
		for stage in stages: stage.seek(float(f)/60)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(directory.path_join("frame%03d.png" % f))
	print(directory)
	quit()
