extends SceneTree

## 在项目根目录运行 python3 tools/run_godot.py --check-errors -- --script res://art_sources/cel_vfx_3d/pixel/render.gd -- 新目录 [movie]
## 默认展示格沿用事件板的两倍采样。movie 按 25 fps 输出 1080p 并排预览所需的正面、对照和环视。
const INK = preload("res://shaders/cel_ink.gdshader")
const SHOTS := {"tide": [4, 4.15], "nova": [5, 5.45]} # 展示帧与正交取景宽度
const SIZE := 960 # 正方形渲染区边长，单位为输出像素
const ORBIT_FRAMES := 100 # 环视一周用 4 秒，25 fps
var vp := SubViewport.new()
var camera := Camera3D.new()
var paper := ShaderMaterial.new()
var sparks := ShaderMaterial.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		push_error("请指定新目录，并在带 GPU 的环境运行")
		quit(1)
		return
	var folder := args[0]
	var movie := args.has("movie")
	if DirAccess.dir_exists_absolute(folder) or DirAccess.make_dir_recursive_absolute(folder) != OK:
		push_error("请使用新目录")
		quit(1)
		return
	vp.size = Vector2i(SIZE, SIZE)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	root.add_child(vp)
	vp.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.position.z = 9
	paper.shader = INK
	sparks.shader = INK
	sparks.set_shader_parameter("sparks", true)
	if movie:
		# 两个 640 游戏像素宽的视图并排，直接输出 1080p 的 3 像素网点。
		for mat: ShaderMaterial in [paper, sparks]:
			mat.set_shader_parameter("density", 1.5)
	for key: String in SHOTS:
		var file: String = get_script().resource_path.get_base_dir().path_join(key + ".glb")
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(file, state) != OK:
			push_error("无法读取 " + file)
			quit(1)
			return
		var model := doc.generate_scene(state, 25.0) as Node3D
		vp.add_child(model)
		var particles: Array[MeshInstance3D] = []
		for piece: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			if piece.name.ends_with("_Pixels"):
				particles.append(piece)
				piece.material_override = sparks
			else:
				piece.material_override = paper
		var player: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
		player.play(key)
		player.pause()
		camera.size = SHOTS[key][1]
		var hero: int = SHOTS[key][0]
		var frames := roundi(player.current_animation_length * 25)
		var dest := folder.path_join(key)
		DirAccess.make_dir_recursive_absolute(dest)
		for painted in [true, false]:
			paper.set_shader_parameter("paint", painted)
			for piece: MeshInstance3D in particles:
				piece.visible = painted
			for f in (range(frames) if movie else [hero]):
				player.seek((f + 0.01) / 25.0, true)
				await _capture(dest.path_join(("paint" if painted else "base") + "%02d.png" % f))
			if movie and painted:
				player.seek((hero + 0.01) / 25.0, true)
				for i in ORBIT_FRAMES:
					model.rotation = Vector3(0, TAU * i / ORBIT_FRAMES, 0)
					await _capture(dest.path_join("turn%02d.png" % i))
				model.rotation = Vector3.ZERO
		model.free()
		print(key, "  ", frames, " 帧，展示格 F", hero)
	quit()


func _capture(path: String) -> void:
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await process_frame
	await RenderingServer.frame_post_draw
	var picture := vp.get_texture().get_image()
	if picture.save_png(path) != OK:
		push_error("导出失败 " + path)
		quit(1)
