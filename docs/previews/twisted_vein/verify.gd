extends SceneTree

## 正式 GameDisplay/WoodWorld 双视角验收。存档、设置均指向本进程临时目录。
const DISPLAY = preload("res://scenes/GameDisplay.tscn")
const Run = preload("res://scripts/data/short_maze_run_state.gd")
const OUTPUT := "res://docs/previews/twisted_vein/"
const PERIOD_NAMES := ["morning", "noon", "afternoon", "night"]
var shell: Control
var main: Control
var world: Control
var map: Node3D
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(value: bool, label: String) -> void:
	if not value:
		failures += 1
		push_error(label)
	print("CHECK ", label, " ", value)

func shot(label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	for i in 4: await RenderingServer.frame_post_draw
	shell.internal_viewport.get_texture().get_image().save_png(OUTPUT + label + ".png")

func atmosphere(phase: float, weather: String, seconds: float) -> void:
	world.set_period(floori(phase), false, Run.MINE)
	world.set_process(false)
	world.set_weather_preview(["auto", "clear", "mist", "seep", "quake"].find(weather))
	map.set_atmosphere(phase, weather, seconds)
	world.table.render_target_update_mode = SubViewport.UPDATE_ONCE

func _run() -> void:
	create_timer(150.0).timeout.connect(func(): push_error("TWISTED_VEIN preview timeout"); quit(1))
	var decor = preload("res://scripts/data/event_decor.gd")
	decor._loaded = true
	decor._cache = {}
	shell = DISPLAY.instantiate()
	shell.run_slots.directory = "/private/tmp/twisted-vein-verify-%d" % OS.get_process_id()
	check(DirAccess.make_dir_recursive_absolute(shell.run_slots.directory) == OK, "独立临时存档目录可写")
	main = shell.get_node("RenderContainer/InternalViewport/DesignCanvas/Main")
	main.run_save_path = shell.run_slots.directory.path_join("run.json")
	root.add_child(shell)
	shell.apply_display_mode(shell.DisplayMode.WINDOW_720P)
	# 只在隔离验收关闭 CRT，静图与视频都使用未滤镜的真实桌面底色。
	shell._preferences.crt_enabled = false
	shell._apply_crt_preference()
	shell.get_node("WindowCanvas/DisplayModePanel").hide()
	await process_frame
	world = main.world_content.get_node("WoodWorld")
	main.maze_controller.new_run(1)
	var maze = main.maze_controller
	var choices: Array[String] = maze.hero.get_pending_choices()
	check(not choices.is_empty() and maze.choose_talent(choices[0]), "使用当前正式天赋进入流程")
	var deployed := 0
	for card: OwnedCard in main.owned_card_collection.get_cards():
		if card.card_data.card_type != CardData.CardType.MINION: continue
		var row: BattlefieldRow = main.front_row if deployed < 2 else main.back_row
		row.add_squad(SquadData.from_owned_card(card), row.get_squad_count())
		deployed += 1
		if deployed == 3: break
	main._build_collection_cards()
	# 仅让隔离视觉夹具前进到当日正式战斗候选，仍复用原有生成、选路和敌方构建。
	maze.run.round_index = 3
	maze.run.step = Run.Step.CHOOSING
	maze.run.paths.clear()
	maze._generate_paths()
	check(not maze.run.paths.is_empty() and maze.select_path(maze.run.paths[0].path_id), "正式战斗准备与卡面可见")
	await create_timer(1.2).timeout
	world.set_period(0, false, Run.MINE)
	world.set_process(false)
	map = world._map_node
	check(is_instance_valid(map) and map.get_script().resource_path.ends_with("twisted_vein.gd"), "公共桌面仅挂入本图")
	if not is_instance_valid(map):
		quit(1)
		return
	var terrain: MeshInstance3D = map._geometry.get_node("ContinuousLimestone")
	var normals: PackedVector3Array = terrain.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	check(normals[0].y > 0.99, "石灰岩正面与法线朝桌面上方")
	var camera: Camera3D = world.table.get_node("Camera")
	var reserved: Array[Rect2] = preload("res://scripts/ui/map_function_layout.gd").reserved_regions("twisted_vein")
	var clear_props := true
	for node: MeshInstance3D in map._geometry.find_children("vein_*", "MeshInstance3D", false, false):
		var box := node.get_aabb()
		var first := Vector2(INF, INF)
		var last := Vector2(-INF, -INF)
		for corner in 8:
			var pixel := camera.unproject_position(node.global_transform * box.get_endpoint(corner)) * Vector2(1280, 1240) / Vector2(world.table.size)
			first = first.min(pixel)
			last = last.max(pixel)
		for rect in reserved:
			if rect.intersects(Rect2(first, last - first)):
				clear_props = false
				push_error("功能区交叠 " + node.name)
	check(clear_props, "全部矿脉 GLB 投影避开收藏实体保留框")
	var random_state: int = main.maze_controller.run.rng.state
	for phase in 4:
		atmosphere(float(phase), "clear", 8.0)
		main.set_world_view(main.WorldView.BATTLEFIELDS, false)
		await shot(PERIOD_NAMES[phase] + "-battle")
		main.set_world_view(main.WorldView.COLLECTION, false)
		await shot(PERIOD_NAMES[phase] + "-collection")
	for weather in ["mist", "seep", "quake"]:
		atmosphere(3.0, weather, 8.0)
		main.set_world_view(main.WorldView.BATTLEFIELDS, false)
		await shot(weather + "-battle")
		main.set_world_view(main.WorldView.COLLECTION, false)
		await shot(weather + "-collection")
	if DisplayServer.get_name() != "headless":
		world.table.get_texture().get_image().save_png(OUTPUT + "whole-table-night.png")
	if "--motion" in OS.get_cmdline_user_args():
		print("TWISTED_VEIN_MOTION_START_FRAME=", Engine.get_process_frames())
		await motion()
	check(main.maze_controller.run.rng.state == random_state, "时段天气不消耗对局 RNG")
	var before: WeakRef = weakref(map)
	world.set_period(0, false, Run.FOREST)
	world.set_process(false)
	await process_frame
	check(before.get_ref() == null, "真实切图释放矿脉节点")
	world.set_period(3, false, Run.MINE)
	world.set_process(false)
	check(is_instance_valid(world._map_node) and world._map_node != before.get_ref(), "返回矿脉重建且不重复挂载")
	print("TWISTED_VEIN_FULL failures=", failures)
	shell.queue_free()
	await process_frame
	await process_frame
	quit(failures)

func motion() -> void:
	var stages := [[3.0, "clear"], [3.0, "mist"], [3.0, "seep"], [3.0, "quake"]]
	var update_usec := 0
	var draw_calls := 0.0
	var triangles := 0.0
	var frames := 0
	for stage in stages.size():
		for frame in 60:
			if frame in [0, 30]: main.set_world_view(main.WorldView.BATTLEFIELDS if frame == 0 else main.WorldView.COLLECTION, false)
			var seconds := float(stage * 60 + frame) / 30.0 + (1.0 if stage == 3 else 0.0)
			var started := Time.get_ticks_usec()
			if frame == 0: atmosphere(stages[stage][0], stages[stage][1], seconds)
			else: map.set_atmosphere(stages[stage][0], stages[stage][1], seconds)
			world.table.render_target_update_mode = SubViewport.UPDATE_ONCE
			update_usec += Time.get_ticks_usec() - started
			await process_frame
			draw_calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			triangles += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			frames += 1
	print("TWISTED_VEIN_PERF frames=", frames, " atmosphere_avg_usec=", float(update_usec) / frames, " full_game_avg_draw_calls=", draw_calls / frames, " full_game_avg_triangles=", triangles / frames)
