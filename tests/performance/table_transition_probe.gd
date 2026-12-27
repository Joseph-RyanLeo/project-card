extends SceneTree

## 正常窗口加 --disable-vsync。默认测每种天气首次与复现开销，另起进程传 --twilight 测连续昼夜。
const DISPLAY = preload("res://scenes/GameDisplay.tscn")
const LIGHT = preload("res://scripts/ui/table_lighting.gd")
const MAPS := [ShortMazeRunState.MINE, ShortMazeRunState.FOREST, ShortMazeRunState.TOMB, LIGHT.BONE_TRIBE]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("切换耗时需要真实渲染窗口")
		quit(1)
		return
	var folder := OS.get_temp_dir().path_join("maze-table-transition-%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(folder)
	var shell = DISPLAY.instantiate()
	shell.run_slots.directory = folder
	var main = shell.get_node("RenderContainer/InternalViewport/DesignCanvas/Main")
	main.run_save_path = folder.path_join("run.json")
	main.short_maze_enabled = false
	root.add_child(shell)
	main.battle_audio_service.get_node("BackgroundMusicPlayer").stop()
	shell.apply_display_mode(shell.DisplayMode.WINDOW_1080P)
	var world: LIGHT = main.world_content.get_node("WoodWorld")
	world.set_process(false)
	await create_timer(0.4).timeout
	var twilight := "--twilight" in OS.get_cmdline_user_args()
	for id: String in MAPS:
		var start := Time.get_ticks_usec()
		world.set_period(1 if twilight else 0, false, id)
		world.set_process(false)
		world.set_weather_preview(1)
		for frame in 5: await RenderingServer.frame_post_draw
		print(id, " 选图后 5 帧合计 ms ", (Time.get_ticks_usec() - start) * 0.001)
		if twilight:
			for period: int in [2, 3, 0]: await _transition(world, period)
		else:
			for index in range(2, LIGHT.WEATHER_KEYS[id].size() + 2): await _first_draw(world, index)
	shell.queue_free()
	for frame in 4: await process_frame
	quit()


func _first_draw(world: LIGHT, index: int) -> void:
	var keys: Array = LIGHT.WEATHER_KEYS[world.map_id]
	var samples: Array[float] = []
	for repeat in 6:
		world.set_period(0, false)
		world.set_process(false)
		world.set_weather_preview(1)
		for frame in 3: await RenderingServer.frame_post_draw
		var start := Time.get_ticks_usec()
		if index > keys.size(): world.set_period(3, false)
		else: world.set_weather_preview(index)
		await RenderingServer.frame_post_draw
		samples.append((Time.get_ticks_usec() - start) * 0.001)
	print(world.map_id, " ", "夜晚" if index > keys.size() else keys[index - 1], " 首次及复现 ms ", samples)


func _transition(world: LIGHT, period: int) -> void:
	world.set_period(period, true)
	world.set_process(false)
	var samples: Array[float] = []
	# 固定推进游戏时间，避免慢帧跳过某个灯光组合。按真实时钟计量到提交绘制。
	for frame in 52:
		var start := Time.get_ticks_usec()
		world._process(1.0 / 24.0)
		await RenderingServer.frame_post_draw
		samples.append((Time.get_ticks_usec() - start) * 0.001)
	samples.sort()
	print(world.map_id, " 时段 ", period, " 中位 / P95 / 最大 ms ", [samples[26], samples[49], samples.back()])
