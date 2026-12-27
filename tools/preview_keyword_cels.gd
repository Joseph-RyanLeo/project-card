extends SceneTree

## 原生卡面与正式画稿共用 HandDrawnStage。输出由 CARD_KEYWORD_PREVIEW 指定，绝不写选款或存档。
## python3 tools/run_godot.py --check-errors -- --audio-driver Dummy --script res://tools/preview_keyword_cels.gd -- poses
## 默认第九款，magic / previous / props 分别回看第八、七、六款。可附加关键词英文 ID。
const Stage = preload("res://scripts/tools/hand_drawn_stage.gd")
const Catalog = Stage.Catalog
const FPS := 30 # 原速逐帧，不作时间重映射；与主形逐格采样一致
var view := SubViewport.new()
var stage := Stage.new()
var output := "/private/tmp/keyword-cels-preview"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if OS.has_environment("CARD_KEYWORD_PREVIEW"): output = OS.get_environment("CARD_KEYWORD_PREVIEW")
	var args := OS.get_cmdline_user_args()
	var chosen := Catalog.KEYWORDS.keys().filter(func(key: StringName) -> bool: return args.has(String(key)))
	var poses := args.has("poses")
	var edition := Catalog.CEL_STYLE if args.has("previous") else Catalog.KEYWORD_STYLE
	if args.has("magic"): edition = Catalog.MAGIC_STYLE
	if args.has("props"): edition = Catalog.PROP_STYLE
	root.size = Vector2i(1024,640)
	view.size = Vector2i(Stage.VIEW)*2
	view.size_2d_override = Vector2i(Stage.VIEW)
	view.size_2d_override_stretch = true
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	view.add_child(stage)
	var display := TextureRect.new()
	display.texture = view.get_texture()
	root.add_child(display)
	for key: StringName in Catalog.KEYWORDS:
		if not chosen.is_empty() and key not in chosen and not args.has("all"): continue
		var folder := output.path_join(String(key))
		if DirAccess.make_dir_recursive_absolute(folder) != OK: quit(1); return
		stage.release_preview = Catalog.supports_release(edition)
		stage.select(key,edition)
		await process_frame
		await RenderingServer.frame_post_draw
		var life := Catalog.life(key)
		var count := ceili(stage.duration*FPS)+9
		var moments := [.12,.28,.44,.68,.88] # 起势、接触亮峰、最大扩张、破口、残片
		if key in Catalog.LOOPS: moments = [.05,.18,.43,.71,.95,1.04]
		moments[1] = Catalog.peak(key,edition)/life
		for frame: int in (moments.size() if poses else count):
			var seconds: float = moments[frame]*life if poses else frame/float(FPS)
			stage.seek(seconds)
			await RenderingServer.frame_post_draw
			var result := view.get_texture().get_image()
			if result.save_png(folder.path_join("%04d.png"%frame)) != OK: quit(2); return
		var file := FileAccess.open(folder.path_join("meta.json"),FileAccess.WRITE)
		file.store_string(JSON.stringify({"key":key,"title":Catalog.label(key),"name":Catalog.names(key)[edition],"edition":edition+1,"fps":FPS,"life":life,"duration":stage.duration,"frames":count,"poses":moments}))
		file.close()
		print("关键词预览 ",key," ", moments.size() if poses else count," 帧")
	view.queue_free()
	display.queue_free()
	await process_frame
	quit(0)
