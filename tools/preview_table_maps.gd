extends SceneTree

## 正式 GameDisplay 桌面预览：独立存档，保持正常相机、材质、卡面和两侧抽屉。
## -- --matrix：四图×四时段截图并验证切换；--hold：保留交互窗口。
## --map=bone_tribe --period=3 --weather=2 --seconds=4：直接查看指定状态。
## --output=/绝对路径：截图与报告目录；--clip：每格停留 1 秒供 --write-movie 录制原速预览。
## --reel 配合 --fixed-fps 24 展示四图的昼夜、备战、战斗和收藏。加 --frames 输出无工具栏的原尺寸帧序列。
const DISPLAY = preload("res://scenes/GameDisplay.tscn")
const LIGHT = preload("res://scripts/ui/table_lighting.gd")
const EVENT_TABLE = preload("res://scripts/ui/event_card_table.gd")
const DECOR = preload("res://scripts/data/event_decor.gd")
const MAP_LABELS := ["灵染之森", "扭曲矿脉", "冥河墓穴", "嚼骨部落"]
const PERIOD_LABELS := ["上午", "中午", "下午", "晚上"]
const WEATHER_LABELS := {
	"clear": "正常", "rain": "细雨", "sunbreak": "雨后放晴", "mist": "灵雾", "seep": "矿洞渗水",
	"quake": "轻微地震", "ice_wind": "冰风", "ghosts": "幽灵", "sand": "扬沙", "blood_rain": "血雨",
}
var shell: Control
var main: Control
var world: Control
var _map: OptionButton
var _period: OptionButton
var _weather: OptionButton
var _view: OptionButton
var _event_preview: Control
var _preview_paths: Array[Dictionary] = []
var _toolbar: CanvasLayer
var _info: Label
var _output := "res://docs/previews/christmas_01_table"
var _temporary := "/private/tmp/project-card-table-preview-%d" % OS.get_process_id()
var _records: Array[Dictionary] = []
var _benchmarks: Array[Dictionary] = []
var _failures: Array[String] = []
var _running := false
var _loaded_source_hashes := {}
var _clip_start_frame := 0


func _initialize() -> void:
	_run.call_deferred()


func _argument(key: String, fallback: String) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--" + key + "="): return argument.get_slice("=", 1)
	return fallback


func _run() -> void:
	_loaded_source_hashes = _source_hashes()
	_output = _argument("output", _output)
	DirAccess.make_dir_recursive_absolute(_temporary)
	DirAccess.make_dir_recursive_absolute(_output)
	root.size = Vector2i(1280, 720)
	shell = DISPLAY.instantiate()
	shell.run_slots.directory = _temporary
	shell._preferences.display_mode = shell.DisplayMode.WINDOW_720P
	main = shell.get_node("RenderContainer/InternalViewport/DesignCanvas/Main")
	main.run_save_path = _temporary.path_join("run.json")
	root.add_child(shell)
	if not is_instance_valid(main.maze_controller) or not is_instance_valid(main.celestial_indicators._tray):
		push_error("正式桌面依赖模块尚未完成初始化，请先解决前面的脚本错误")
		quit(1)
		return
	shell.apply_display_mode(shell.DisplayMode.WINDOW_720P)
	shell.get_node("WindowCanvas/DisplayModePanel").hide()
	if "--hold" not in OS.get_cmdline_user_args():
		# 静音截图不需要持续播放的音乐流，提前停止，让音频线程在关闭预览前释放它。
		main.battle_audio_service.get_node("BackgroundMusicPlayer").stop()
	main.maze_controller.new_run(1)
	main.maze_controller.choose_talent("sentry_guard")
	await create_timer(1.25).timeout
	# 预览夹具借用正式战斗准备状态，地图显示选择不写入路线或本局数据。
	var maze = main.maze_controller
	maze.run.round_index = 3
	maze.run.step = ShortMazeRunState.Step.CHOOSING
	maze.run.paths.clear()
	maze._generate_paths()
	# 战斗路径没有事件牌背。用本局已加载的事件定义做固定样本，不触发发牌或消耗对局随机数。
	for event: Dictionary in maze.story_events.config.events:
		if event.path_id == "bone_tower":
			_preview_paths.append(event.duplicate(true))
			break
	for event: Dictionary in maze.story_events.config.events:
		if _preview_paths.size() == 3: break
		if event.kind == "free_event" and event.path_id != "bone_tower": _preview_paths.append(event.duplicate(true))
	if not maze.run.paths.is_empty(): maze.select_path(maze.run.paths[0].path_id)
	await create_timer(1.0).timeout
	for row in [main.front_row, main.back_row]: row.clear_squads()
	for index in 3:
		var owned: OwnedCard = main.owned_card_collection.create_card(load("res://resources/cards/%s.tres" % ["militia", "musketeer", "town_priest"][index]))
		owned.rune_revealed.fill(true)
		(main.front_row if index < 2 else main.back_row).add_squad(SquadData.from_owned_card(owned), index if index < 2 else 0)
	main._sync_legacy_collection_cards()
	main._build_collection_cards()
	# 只在预览夹具摆放固定敌阵，移开遭遇说明板，核对正常棋盘焦点与完整英雄轮廓。
	maze._panel.hide()
	main._gameplay_teaching_toast.clear()
	for row in [main.enemy_front_row, main.enemy_back_row]: row.clear_squads()
	for index in 4:
		var definition := load("res://resources/cards/%s.tres" % ["guard_remains", "militia", "forest_hollow_priest", "musketeer"][index]) as CardData
		(main.enemy_front_row if index < 2 else main.enemy_back_row).add_squad(SquadData.from_card(definition), index % 2)
	# 正式开战但不自动推进战斗时间，双方真实参战卡面显现，地图天气仍按原速运行。
	if not main.start_battle(1, false):
		push_error("正式桌面预览未能进入双方参战状态")
		quit(1)
		return
	await create_timer(1.0).timeout
	# 只在隔离夹具隐藏通知的父层，后续教学通知也不会重新盖住录像；正式教学与剧情照常。
	main.get_node("GameplayTeachingLayer").hide()
	main.set_world_view(main.WorldView.BATTLEFIELDS, false)
	world = main.world_content.get_node("WoodWorld")
	_build_toolbar()
	var map_index: int = maxi(0, LIGHT.MAP_IDS.find(_argument("map", "spirit_stained_forest")))
	_map.select(map_index)
	_period.select(clampi(int(_argument("period", "0")), 0, 3))
	_select_map(map_index)
	_weather.select(clampi(int(_argument("weather", "0")), 0, _weather.item_count - 1))
	world.set_weather_preview(_weather.selected)
	await create_timer(0.5).timeout
	if await _run_preview_mode():
		pass
	elif "--matrix" in OS.get_cmdline_user_args():
		await _matrix()
	else:
		await create_timer(float(_argument("seconds", "1.0"))).timeout
		await _capture("%s-%s" % [world.map_id, PERIOD_LABELS[_period.selected]])
		_write_report()
	if "--hold" not in OS.get_cmdline_user_args():
		shell.queue_free()
		await process_frame
		quit(int(not _failures.is_empty()))


func _run_preview_mode() -> bool:
	# 专项验收复用同一正式实战夹具，只接管截图与测量流程。
	if "--reel" not in OS.get_cmdline_user_args(): return false
	_toolbar.hide()
	var capture := "--frames" in OS.get_cmdline_user_args()
	const CLIP_FRAMES := 180 # 每张地图在 24 帧每秒下展示 7.5 秒
	for id: String in LIGHT.MAP_IDS:
		_select_view(0)
		_period.select(1)
		var index := LIGHT.MAP_IDS.find(id)
		_map.select(index)
		_select_map(index)
		world.set_weather_preview(1)
		_select_view(2)
		for n in 12: await process_frame
		print("桌面片段起始帧 ", id, " ", Engine.get_process_frames())
		for frame in CLIP_FRAMES:
			if frame == 24: world.set_period(3,true)
			if frame == 91: _select_view(3)
			if frame == 110: _select_view(0)
			if frame == 129: main.set_world_view(main.WorldView.COLLECTION, true)
			await process_frame
			if capture:
				await RenderingServer.frame_post_draw
				var path := _output.path_join("%04d.png" % (index * CLIP_FRAMES + frame))
				if shell.internal_viewport.get_texture().get_image().save_png(path) != OK:
					push_error("无法写入录像帧 " + path)
					_failures.append(path)
					return true
	return true


func _build_toolbar() -> void:
	_toolbar = CanvasLayer.new()
	_toolbar.layer = 1100
	root.add_child(_toolbar)
	var panel := PanelContainer.new()
	panel.position = Vector2(8, 8)
	_toolbar.add_child(panel)
	var row := HBoxContainer.new()
	panel.add_child(row)
	_map = OptionButton.new()
	for label: String in MAP_LABELS: _map.add_item(label)
	row.add_child(_map)
	_map.item_selected.connect(_select_map)
	_period = OptionButton.new()
	for label: String in PERIOD_LABELS: _period.add_item(label)
	row.add_child(_period)
	_period.item_selected.connect(func(index: int): world.set_period(index, true, LIGHT.MAP_IDS[_map.selected]))
	_weather = OptionButton.new()
	row.add_child(_weather)
	_weather.item_selected.connect(func(index: int): world.set_weather_preview(index))
	_view = OptionButton.new()
	for label in ["战场", "收藏与抽屉", "事件托盘", "备战抽屉"]: _view.add_item(label)
	row.add_child(_view)
	_view.item_selected.connect(_select_view)
	var capture := Button.new()
	capture.text = "四图×四时段验收"
	row.add_child(capture)
	capture.pressed.connect(_matrix)
	_info = Label.new()
	row.add_child(_info)
	root.title = "迷宫牌 · 正式桌面地图预览（独立临时存档）"


func _select_map(index: int) -> void:
	world.set_period(_period.selected, false, LIGHT.MAP_IDS[index])
	world.set_weather_preview(0)
	_weather.clear()
	_weather.add_item("天气 · 自动")
	for key: String in LIGHT.WEATHER_KEYS[world.map_id]: _weather.add_item(WEATHER_LABELS[key])
	_info.text = "地图已挂载" if is_instance_valid(world._map_node) else "地图脚本待接入"
	if is_instance_valid(_event_preview): _select_view(2)


func _select_view(index: int) -> void:
	_view.select(index)
	# 只切换预览中的抽屉，不改变已经建立的参战快照。
	main._set_side_drawers(index != 2, index == 0 or index == 1)
	main.set_world_view(main.WorldView.COLLECTION if index == 1 else main.WorldView.BATTLEFIELDS, false)
	_set_event_tray(index == 2)
	if index == 2:
		_event_preview.show_choices(_preview_paths, false, "public-map-preview", -1, "event/%s/10" % world.map_id)


func _set_event_tray(shown: bool) -> void:
	if is_instance_valid(_event_preview):
		_event_preview.free()
		_event_preview = null
	if not shown: return
	_event_preview = EVENT_TABLE.new()
	_event_preview.main = main
	_event_preview.name = "MapEventTrayPreview"
	_event_preview.position = Vector2(189, 0)
	_event_preview.z_index = 2400 # 同正式流程层级，避免战斗标记压到牌和说明纸上
	main.add_child(_event_preview)


func _wait_for_drawers(expected: Vector4) -> void:
	var deadline := Time.get_ticks_msec() + 5000 # 给首次材质编译留出时间，卡死时报告失败
	while not main._side_tray_tweens.is_empty() and Time.get_ticks_msec() < deadline:
		await process_frame
	if world._drawer_openness != expected:
		_failures.append("%s 抽屉展开量为 %s，预期 %s" % [world.map_id, world._drawer_openness, expected])


func _matrix() -> void:
	if _running: return
	_running = true
	_clip_start_frame = Engine.get_process_frames()
	if "--clip" in OS.get_cmdline_user_args(): _toolbar.hide()
	_select_view(0)
	_records.clear()
	_benchmarks.clear()
	_failures.clear()
	_clear_generated_captures()
	_write_report(false)
	if main.current_phase != main.GamePhase.BATTLE or main.battle_controller.player_states.is_empty() or main.battle_controller.enemy_states.is_empty():
		_failures.append("主图不是双方真实参战状态")
	var maze = main.maze_controller
	var before := JSON.stringify(maze.capture_state())
	var sources_before := _loaded_source_hashes
	var camera_pose: Transform3D = world.table.get_node("Camera").transform
	for map_index in LIGHT.MAP_IDS.size():
		var requested_map: String = LIGHT.MAP_IDS[map_index]
		_map.select(map_index)
		_select_map(map_index)
		_weather.select(1)
		world.set_weather_preview(1) # 四时段对比固定正常天气，另组截图专门核对天气
		var node: Node3D = world._map_node
		for period in 4:
			_period.select(period)
			world.set_period(period, false, LIGHT.MAP_IDS[map_index])
			await create_timer(1.0 if "--clip" in OS.get_cmdline_user_args() else 0.18).timeout
			await _capture("%02d-%s-%d" % [map_index + 1, requested_map, period])
		for weather in range(LIGHT.WEATHER_KEYS[requested_map].size() + 1):
			_weather.select(weather)
			world.set_weather_preview(weather)
			if world._map_node != node: _failures.append("天气重建地图 " + world.map_id)
			if weather > 0:
				_period.select(1)
				world.set_period(1, false)
				await create_timer(1.0 if "--clip" in OS.get_cmdline_user_args() else 0.18).timeout
				await _capture("%02d-%s-weather-%s" % [map_index + 1, requested_map, LIGHT.WEATHER_KEYS[requested_map][weather - 1]])
		_weather.select(1)
		world.set_weather_preview(1)
		if world.table.get_node("Camera").transform != camera_pose: _failures.append("地图改变相机 " + world.map_id)
		main.set_world_view(main.WorldView.COLLECTION, false)
		await create_timer(0.2).timeout
		await _capture(world.map_id + "-collection")
		main.set_world_view(main.WorldView.BATTLEFIELDS, false)
		_select_view(2)
		await _wait_for_drawers(Vector4.ZERO)
		await _capture(world.map_id + "-event-tray")
		_select_view(3)
		await _wait_for_drawers(Vector4(1, 1, 0, 1))
		await _capture(world.map_id + "-prepare")
		_select_view(0)
		await _wait_for_drawers(Vector4.ONE)
		if "--benchmark" in OS.get_cmdline_user_args(): await _benchmark()
		await process_frame
	if JSON.stringify(maze.capture_state()) != before: _failures.append("视觉预览改变本局状态或随机数")
	if _source_hashes() != sources_before: _failures.append("地图脚本在截图期间更新，需要重拍本轮素材")
	_write_report()
	_running = false
	print("正式桌面切换：%d 张截图，%d 个错误" % [_records.size(), _failures.size()])


func _capture(tag: String) -> void:
	_toolbar.hide()
	main._gameplay_teaching_toast.clear()
	var requested_map: String = LIGHT.MAP_IDS[_map.selected]
	if world.map_id != requested_map or not is_equal_approx(world._phase, float(_period.selected)):
		_failures.append("预览上下文被覆盖，拒绝写入 %s；实际 %s/%s" % [tag, world.map_id, world._phase])
		return
	if DisplayServer.get_name() != "headless":
		for frame in 3: await RenderingServer.frame_post_draw
		var path := _output.path_join(tag + ".png")
		var error: Error = shell.internal_viewport.get_texture().get_image().save_png(path)
		if error != OK: _failures.append("截图写入失败 " + path)
	if "--clip" not in OS.get_cmdline_user_args(): _toolbar.show()
	_records.append({"tag": tag, "map": world.map_id, "phase": world._phase, "weather": world.weather, "seconds": world.atmosphere_seconds,
		"battle_states": main.battle_controller.player_states.size() + main.battle_controller.enemy_states.size(),
		"map_attached": is_instance_valid(world._map_node), "fps": Performance.get_monitor(Performance.TIME_FPS), "process_ms": Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		"event_decor_scope": DECOR.pick(DECOR.active(), "battle/%s/1" % world.map_id, "public-map-preview").get("scope", "") if is_instance_valid(_event_preview) else ""})


func _clear_generated_captures() -> void:
	# 仅清理本工具保留的地图截图文件名，避免错误轮次继续读到旧图，不触碰目录中的说明等文件。
	var directory := DirAccess.open(_output)
	for file: String in directory.get_files():
		if not (file.ends_with(".png") or file.ends_with(".png.import")): continue
		var generated := false
		for map_id: String in LIGHT.MAP_IDS:
			generated = generated or file.begins_with(map_id + "-")
			for index in 4: generated = generated or file.begins_with("%02d-%s-" % [index + 1, map_id])
		if generated: directory.remove(file)


func _benchmark() -> void:
	# 排除切图构建、截图磁盘写入与首次材质编译，采集正常动态画面的真实帧间隔。
	var weather_index: int = 2 if world.map_id == ShortMazeRunState.FOREST else LIGHT.WEATHER_KEYS[world.map_id].size()
	world.set_weather_preview(weather_index)
	await create_timer(0.6).timeout
	var samples: Array[float] = []
	var start := Time.get_ticks_usec()
	var previous := start
	while Time.get_ticks_usec() - start < 1500000:
		await process_frame
		var now := Time.get_ticks_usec()
		samples.append(float(now - previous) / 1000.0)
		previous = now
	samples.sort()
	_benchmarks.append({"map": world.map_id, "phase": world._phase, "weather": world.weather, "frames": samples.size(),
		"median_ms": samples[samples.size() / 2], "p95_ms": samples[floori(samples.size() * 0.95)], "max_ms": samples.back()})
	world.set_weather_preview(1)


func _write_report(complete: bool = true) -> void:
	var report := FileAccess.open(_output.path_join("switch-report.json"), FileAccess.WRITE)
	report.store_string(JSON.stringify({"screens": _records, "benchmarks": _benchmarks, "failures": _failures, "temporary_save": _temporary,
		"map_sources": _source_hashes(), "captured_utc": Time.get_datetime_string_from_system(true), "clip_start_frame": _clip_start_frame,
		"status": ("complete" if _failures.is_empty() else "failed") if complete else "capturing"}, "\t"))


func _source_hashes() -> Dictionary:
	var result := {}
	for map_id: String in LIGHT.MAP_IDS:
		result[map_id] = FileAccess.get_sha256(LIGHT.MAP_SCRIPTS[map_id].resource_path)
	return result
