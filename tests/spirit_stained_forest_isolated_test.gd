extends SceneTree

## 公共模块并行修改期间的隔离入口：直接使用真实 WoodWorld、Oak、相机和灯，不启动存档或配置。
const WOOD = preload("res://scenes/ui/WoodWorld.tscn")
const FOREST = preload("res://scripts/ui/table_maps/spirit_stained_forest.gd")
const OUT := "res://docs/previews/spirit_stained_forest_20261226"
const LIGHTS := [
	[Color("80b9aa"), 0.36, Color("c1ddc8"), 0.34],
	[Color("b4c8ba"), 0.39, Color("e3e4cb"), 0.42],
	[Color("77a6b7"), 0.35, Color("b1d1db"), 0.31],
	[Color("5d819f"), 0.35, Color("82a8bf"), 0.0],
] # 隔离预览使用低照度的上午／中午／下午／夜晚，正式光源由 01 统一
var world: TextureRect
var table: SubViewport
var camera: Camera3D
var sun: DirectionalLight3D
var forest: Node3D
var failures := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)


func atmosphere(phase: float, weather: String, seconds: float) -> void:
	var p := fposmod(phase, 4.0)
	var i := floori(p)
	var t := p - i
	var a: Array = LIGHTS[i]
	var b: Array = LIGHTS[(i + 1) % 4]
	camera.environment.ambient_light_color = a[0].lerp(b[0], t)
	camera.environment.ambient_light_energy = lerpf(a[1], b[1], t)
	sun.light_color = a[2].lerp(b[2], t)
	sun.light_energy = lerpf(a[3], b[3], t)
	var angle := lerpf([36.0, 7.0, -37.0, -72.0][i], [36.0, 7.0, -37.0, -72.0][(i + 1) % 4], t)
	sun.basis = Basis(Vector3.RIGHT, deg_to_rad(-13.0)) * Basis(Vector3.BACK, deg_to_rad(angle)) * Basis(Vector3.RIGHT, -PI / 2.0)
	forest.set_atmosphere(phase, weather, seconds)
	table.render_target_update_mode = SubViewport.UPDATE_ONCE


func capture(tag: String) -> void:
	if DisplayServer.get_name() == "headless": return
	for i in 3: await RenderingServer.frame_post_draw
	var image := table.get_texture().get_image()
	image.save_png(OUT.path_join("isolated-" + tag + "-full.png"))
	image.get_region(Rect2i(0, 0, 1280, 720)).save_png(OUT.path_join("isolated-" + tag + "-battle.png"))
	image.get_region(Rect2i(0, 364, 1280, 720)).save_png(OUT.path_join("isolated-" + tag + "-collection.png"))


func _run() -> void:
	create_timer(50.0).timeout.connect(func(): push_error("森林隔离验收超时"); quit(1))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	world = WOOD.instantiate()
	world.get("_embers").free() # 公共脚本构造时预建但尚未入树的画布，在解除脚本前一并释放
	world.set_script(null) # 仅解除公共加载器，保留真实场景及其镜头；不写回场景文件
	root.add_child(world)
	table = world.get_node("Table")
	camera = table.get_node("Camera")
	sun = table.get_node("Window")
	camera.environment = camera.environment.duplicate()
	await process_frame
	forest = FOREST.new()
	table.add_child(forest)
	check(forest._ready_to_draw, "真实 WoodWorld 相机反投影成功")
	check(forest._spirits.size() == 5 and forest._paints.size() < 30, "五个夜间幽魂与共享实例材质")
	check(not forest.is_processing(), "没有地图独立帧处理或额外时钟")
	for i in 4:
		atmosphere(float(i), "clear", 8.0)
		check(forest._spirits[0].visible == (i == 3), "幽魂夜间可见 " + str(i))
		await capture(["morning", "noon", "afternoon", "night"][i])
	for weather in ["clear", "rain", "sunbreak"]:
		atmosphere(0.0, weather, 14.0)
		check(forest._paints[0].get_shader_parameter("grove_rain") == float(weather == "rain"), "独立天气 " + weather)
		await capture("weather-" + weather)
	for p in [0.25, 1.5, 2.75, 3.5, 4.0, -0.25]: atmosphere(p, "rain", 2.0)
	check(forest._phase == -0.25, "跨 3→4→0 与负相位均可循环")
	var before: Vector3 = forest._spirits[0].position
	atmosphere(3.0, "clear", 16.0)
	check(before != forest._spirits[0].position, "显式秒数驱动风场与幽魂")
	var started := Time.get_ticks_usec()
	for i in 480: forest.set_atmosphere(float(i % 4), ["clear", "rain", "sunbreak"][i % 3], float(i) / 24.0)
	print("FOREST_ISOLATED_UPDATE_MEAN_MS=", float(Time.get_ticks_usec() - started) / 480000.0)
	if DisplayServer.get_name() != "headless" and "--record" in OS.get_cmdline_user_args():
		await record()
	var baseline := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	for i in 4:
		var copy := FOREST.new()
		table.add_child(copy)
		copy.set_atmosphere(float(i), "rain", 18.0)
		copy.queue_free()
		await process_frame
	await process_frame
	check(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) <= baseline + 2, "反复挂载释放不残留节点")
	var weak: WeakRef = weakref(forest)
	forest.queue_free()
	await process_frame
	check(weak.get_ref() == null, "根释放时完整释放地图")
	print("FOREST_ISOLATED_RESULT checks=%d failures=%d" % [checks, failures])
	quit(int(failures > 0))


func record() -> void:
	var frames := OUT.path_join("isolated_frames")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(frames))
	var process_ms: Array[float] = []
	for i in 360:
		var segment: int = i / 90
		var phase := 0.0 if segment == 0 else (1.0 if segment == 1 else 3.0)
		var weather := "rain" if segment == 1 else ("sunbreak" if segment == 2 else "clear")
		atmosphere(phase, weather, float(i) / 30.0 + 10.0)
		await RenderingServer.frame_post_draw
		table.get_texture().get_image().save_png(frames.path_join("%04d.png" % i))
		process_ms.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	process_ms.sort()
	var report := {"capture_fps": 30, "frames": 360, "process_median_ms": process_ms[180], "process_p95_ms": process_ms[342],
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), "rendered_objects": Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)}
	FileAccess.open(OUT.path_join("isolated-performance.json"), FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print("FOREST_ISOLATED_PERFORMANCE ", JSON.stringify(report))
