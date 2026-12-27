extends SceneTree

const OUTPUT := "res://docs/previews/bone_tribe_20261226/"
var main: Control
var world: TextureRect
var stage: Node3D

func _initialize() -> void:
	_run.call_deferred()

func _shot(tag: String) -> void:
	for i in 5: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUTPUT + tag + ".png"))

func _run() -> void:
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i(1280, 720)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	main = load("res://scenes/Main.tscn").instantiate()
	main.short_maze_enabled = false
	main.run_save_path = "/private/tmp/bone-tribe-preview-%d.json" % OS.get_process_id()
	root.add_child(main)
	while not main.startup_complete: await process_frame
	await create_timer(0.7).timeout
	world = main.world_content.get_node("WoodWorld")
	world.set_period(0, false, "bone_tribe")
	world.set_weather_preview(1)
	world.set_process(false)
	stage = world._map_node
	for period in 4:
		world.set_period(period, false, "bone_tribe")
		world.set_process(false)
		stage.set_atmosphere(float(period), "clear", 3.0)
		main.set_world_view(main.WorldView.BATTLEFIELDS, false)
		await _shot("battle-%d-clear" % period)
		main.set_world_view(main.WorldView.COLLECTION, false)
		await _shot("collection-%d-clear" % period)
	for weather in ["sand", "blood_rain"]:
		world.set_period(1, false, "bone_tribe")
		world.set_process(false)
		stage.set_atmosphere(1.0, weather, 3.0)
		await _shot("collection-1-" + weather)
	if "--movie" in OS.get_cmdline_user_args():
		await _movie()
	if "--short-clip" in OS.get_cmdline_user_args():
		await _short_clip()
	if "--profile" in OS.get_cmdline_user_args():
		await _profile()
	var weak: WeakRef = weakref(stage)
	world.set_period(0, false, "spirit_stained_forest")
	await process_frame
	print("BONE_TRIBE_RELEASED ", weak.get_ref() == null)
	quit()

func _movie() -> void:
	var directory := "/private/tmp/bone-tribe-frames-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(directory)
	var shot := 0
	var clips := [
		[0, "clear", main.WorldView.BATTLEFIELDS], [1, "sand", main.WorldView.BATTLEFIELDS],
		[2, "blood_rain", main.WorldView.BATTLEFIELDS], [3, "clear", main.WorldView.BATTLEFIELDS],
		[1, "sand", main.WorldView.COLLECTION], [3, "blood_rain", main.WorldView.COLLECTION]]
	for clip: Array in clips:
		world.set_period(clip[0], false, "bone_tribe")
		world.set_process(false)
		main.set_world_view(clip[2], false)
		for frame in 75:
			stage.set_atmosphere(float(clip[0]), clip[1], shot / 30.0)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(directory.path_join("frame-%04d.png" % shot))
			shot += 1
	print("BONE_TRIBE_MOVIE_FRAMES ", directory)

func _short_clip() -> void:
	var directory := "/private/tmp/bone-tribe-final-frames-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(directory)
	main.set_world_view(main.WorldView.BATTLEFIELDS, false)
	world.set_period(1, false, "bone_tribe")
	world.set_process(false)
	for frame in 60:
		if frame == 30:
			world.set_period(3, false, "bone_tribe")
			world.set_process(false)
		stage.set_atmosphere(1.0 if frame < 30 else 3.0, "sand" if frame < 30 else "blood_rain", frame / 30.0)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(directory.path_join("frame-%04d.png" % frame))
	print("BONE_TRIBE_FINAL_FRAMES ", directory)

func _profile() -> void:
	main.set_world_view(main.WorldView.BATTLEFIELDS, false)
	for weather: String in ["clear", "sand", "blood_rain"]:
		var frames := PackedFloat64Array()
		var updates := PackedFloat64Array()
		for i in 150:
			var before := Time.get_ticks_usec()
			stage.set_atmosphere(1.0, weather, i / 60.0)
			var cost := Time.get_ticks_usec() - before
			await process_frame
			if i > 29:
				frames.append((Time.get_ticks_usec() - before) / 1000.0)
				updates.append(cost / 1000.0)
		frames.sort()
		updates.sort()
		print("BONE_TRIBE_LIVE weather=%s frame_p50_ms=%.2f frame_p95_ms=%.2f update_p95_ms=%.3f draws=%d" % [weather, frames[60], frames[114], updates[114], world.table.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)])
