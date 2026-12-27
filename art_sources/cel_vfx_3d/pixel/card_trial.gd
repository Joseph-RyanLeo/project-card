extends SceneTree

## 在项目根目录运行。默认截取 1080p 卡面和预乘透明图集。其他模式在同一战斗上叠加额外负载。
## python3 tools/run_godot.py --check-errors -- --audio-driver Dummy --disable-vsync --script res://art_sources/cel_vfx_3d/pixel/card_trial.gd -- 新目录 [capture|base|live1|live8|atlas8] [small]
const DISPLAY = preload("res://scenes/GameDisplay.tscn")
const INK = preload("res://shaders/cel_ink.gdshader")
const SIZE := 160 # 每个特效局部视口的逻辑边长
const DENSITY := 1.5 # 1080p，在 1280 × 720 逻辑画布上输出
const SCALE := 30.5 # 每米对应的游戏像素
const FPS := 25 # 模型的阶跃姿势帧率
const SAMPLE := 360 # 按每步 1/60 秒推进六秒战斗
const COLS := 4 # 透明图集每行格数
const LINE_A := ["moon_dancer","twilight_guard","starmoon_leopard","heavy_knight","moon_hawk","shadowstep_assassin","moon_singer"]
const LINE_B := ["spark_mage","darkmoon_archer","starlight_weaver","tide_archer","war_drum_musician","town_priest","ember_squire"]
var output: String
var display: GameDisplay
var main: Control
var slots: Array[BoardSlot] = []
var poses: Array[Array] = []
var contact: Vector2
var hit: int
var frames: int
var cells: Array[Dictionary] = []
var atlas: ImageTexture
var model_ms: float
var small := false # 附加 small 参数时使用 12 张卡和原始冷却，默认压测 28 张卡


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var mode := args[1] if args.size() > 1 else "capture"
	if args.is_empty() or DisplayServer.get_name() == "headless" or mode not in ["capture","base","live1","live8","atlas8"]:
		push_error("请指定新目录和试播模式，并使用图形环境")
		quit(1)
		return
	output = args[0]
	small = args.has("small")
	if DirAccess.dir_exists_absolute(output) or DirAccess.make_dir_recursive_absolute(output) != OK:
		push_error("需要新的试播目录")
		quit(1)
		return
	create_timer(100.0).timeout.connect(func(): push_error("试播超时"); quit(2))
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await _board(mode != "capture")
	if display.internal_viewport.size != Vector2i(1920,1080) or slots.size() != 8:
		push_error("场景尺寸或卡位错误")
		quit(1)
		return
	if not _load_poses():
		push_error("无法加载潮刃")
		quit(1)
		return
	for i in 8:
		_make_cell(slots[i])
	await _bake()
	if mode == "capture":
		await _capture()
	else:
		await _measure(mode)
	main.battle_controller.clear_battle()
	for audio: AudioStreamPlayer in main.battle_audio_service.get_children():
		audio.stop()
	# 等待音频线程释放最后一批正在播放的音源，时间不计入采样。
	await create_timer(.35).timeout
	slots.clear()
	cells.clear()
	poses.clear()
	atlas = null
	display.queue_free()
	await process_frame
	await process_frame
	quit()


func _board(stress: bool) -> void:
	display = DISPLAY.instantiate()
	display.run_slots.directory = output
	main = display.get_node("RenderContainer/InternalViewport/DesignCanvas/Main")
	main.short_maze_enabled = false
	main.run_save_path = output.path_join("trial.json")
	root.add_child(display)
	display.apply_display_mode(GameDisplay.DisplayMode.WINDOW_1080P)
	display._preferences.crt_enabled = false
	display._apply_crt_preference()
	await process_frame
	await process_frame
	var rng := RandomNumberGenerator.new()
	rng.seed = 210100
	var rows: Array[BattlefieldRow] = [main.front_row,main.back_row,main.enemy_front_row,main.enemy_back_row]
	for r in 4:
		rows[r].clear_squads()
		for i in (3 if small else 7):
			var id: String = (LINE_A if r%2 == 0 else LINE_B)[(i + (2 if small else 0) + (3 if r < 2 else 0)) % 7]
			var data: CardData = load("res://resources/cards/%s.tres" % id).duplicate()
			if stress:
				if not small: data.cooldown_seconds = .78 + .05 * i
				data.max_health = 99
				data.armor = 99
				data.base_value = 1
			var owned: OwnedCard
			if r < 2:
				owned = main.owned_card_collection.create_card(data,rng)
			else:
				owned = OwnedCard.new()
				owned.initialize(data,StringName("trial:%d:%d" % [r,i]),i,rng)
			rows[r].add_squad(SquadData.from_owned_card(owned),i)
	# 单独固定资源板，避免初始矿点随机变化影响目标选择和战斗负载。
	var resources := RandomNumberGenerator.new()
	resources.seed = 210099
	if not main.start_new_resource_level(&"tide_trial",resources): return
	main.set_world_view(main.WorldView.BATTLEFIELDS,false)
	main.set_battle_speed(0)
	if not main.start_battle(210101,false): return
	main.battle_controller.set_process(false)
	for index: int in ([1,0,2] if small else [3,1,5,0,6,2,4]):
		slots.append(main.enemy_front_row.get_squads()[index])
	if small:
		slots.append_array(main.enemy_back_row.get_squads())
		slots.append_array(main.front_row.get_squads().slice(0,2))
	else:
		slots.append(main.front_row.get_squads()[3])
	for n in 24: await process_frame
	print("卡位 ",slots[0].get_global_rect()," 视口 ",display.internal_viewport.size," GPU ",RenderingServer.get_video_adapter_name())


func _load_poses() -> bool:
	var start := Time.get_ticks_usec()
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var path: String = get_script().resource_path.get_base_dir().path_join("tide.glb")
	if doc.append_from_file(path,state) != OK: return false
	var model := doc.generate_scene(state,FPS)
	var anchor := model.find_child("Contact",true,false) as Node3D
	contact = Vector2(anchor.position.x,-anchor.position.y) * SCALE
	hit = roundi(float(anchor.get_meta("extras").impact_seconds)*FPS)
	var ink := ShaderMaterial.new()
	ink.shader = INK
	ink.set_shader_parameter("density",DENSITY)
	var sparks := ink.duplicate() as ShaderMaterial
	sparks.set_shader_parameter("sparks",true)
	# 所有卡共用网格。按 GLB 的 Fxx_ 图层名分格，仅提交当前姿势。
	for piece: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var f := String(piece.name).substr(1,2).to_int()
		while poses.size() <= f: poses.append([])
		piece.mesh.surface_set_material(0,sparks if piece.name.ends_with("_Pixels") else ink)
		poses[f].append(piece.mesh)
	frames = poses.size()
	model.free()
	model_ms = (Time.get_ticks_usec()-start)*.001
	print("GLB 读取与分格 ",model_ms," ms，活动格 ",frames," 命中 F",hit)
	return frames > hit


func _make_cell(target: BoardSlot) -> void:
	var layer: Control = main.battle_effect_layer
	var rect := TextureRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.size = Vector2.ONE*SIZE
	var center := layer.get_global_transform_with_canvas().affine_inverse() * target.get_global_rect().get_center()
	# 命中星落在卡图右侧，给左侧的数值和下方符文留空。
	rect.position = ((center + Vector2(20,-8) - contact - rect.size*.5)*.5).round()*2
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	rect.material = mat
	layer.add_child(rect)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_2X
	vp.size = Vector2i.ONE*roundi(SIZE*DENSITY)
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	rect.add_child(vp)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = SIZE/SCALE
	camera.position.z = 9
	vp.add_child(camera)
	var pieces: Array[MeshInstance3D] = []
	for f: Array in poses:
		while pieces.size() < f.size():
			var piece := MeshInstance3D.new()
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			vp.add_child(piece)
			pieces.append(piece)
	rect.hide()
	cells.append({"rect":rect,"vp":vp,"pieces":pieces,"last":-1,"tile":AtlasTexture.new()})


func _show(cell: Dictionary, f: int, baked: bool = false) -> void:
	if f < 0 or f >= frames:
		cell.rect.hide()
		cell.last = -1
		return
	if cell.last == f + (frames if baked else 0): return
	cell.last = f + (frames if baked else 0)
	cell.rect.show()
	if baked:
		var px := roundi(SIZE*DENSITY)
		cell.tile.atlas = atlas
		cell.tile.region = Rect2((f%COLS)*px, floori(float(f)/COLS)*px,px,px)
		cell.rect.texture = cell.tile
	else:
		for i in cell.pieces.size():
			cell.pieces[i].mesh = poses[f][i] if i < poses[f].size() else null
		cell.rect.texture = cell.vp.get_texture()
		cell.vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _bake() -> void:
	var px := roundi(SIZE*DENSITY)
	var image := Image.create_empty(px*COLS,px*ceili(float(frames)/COLS),false,Image.FORMAT_RGBA8)
	for f in frames:
		_show(cells[0],f)
		await process_frame
		await RenderingServer.frame_post_draw
		var part: Image = cells[0].vp.get_texture().get_image()
		image.blit_rect(part,Rect2i(0,0,px,px),Vector2i((f%COLS)*px,floori(float(f)/COLS)*px))
	_show(cells[0],-1)
	atlas = ImageTexture.create_from_image(image)
	if image.save_png(output.path_join("tide-atlas.png")) != OK:
		push_error("图集保存失败")
		quit(1)


func _save(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	if display.internal_viewport.get_texture().get_image().save_png(output.path_join(name+".png")) != OK:
		push_error("截图失败")
		quit(1)


func _capture() -> void:
	await _save("board")
	var target := slots[0]
	for f in frames:
		_show(cells[0],f)
		if f == hit:
			target.play_battle_hit(1.0)
			target._battle_hit_tween.pause()
		if f >= hit: target._set_battle_hit_progress(minf(1.0,(f-hit)/float(FPS)/target.BATTLE_HIT_SECONDS))
		await _save("f%02d" % f)
	target._clear_battle_hit()
	_show(cells[0],4)
	await _save("live")
	_show(cells[0],4,true)
	await _save("atlas")
	for cell: Dictionary in cells: _show(cell,4)
	await _save("eight")


func _measure(mode: String) -> void:
	var count := 0 if mode == "base" else (1 if mode == "live1" else 8)
	var cache := mode == "atlas8"
	var battle: BattleController = main.battle_controller
	var times: Array[float] = []
	var calls: Array[int] = []
	var start_clock := 0.0
	for i in range(-48,SAMPLE):
		if i == 0: start_clock = battle.elapsed_seconds
		var started := Time.get_ticks_usec()
		battle.advance_time(1.0/60.0)
		for j in count:
			# 错开八个起点，跳过收尾留白，持续压测有笔画的部分。
			_show(cells[j],floori((i+48+j*5)*FPS/60.0)%frames,cache)
		await process_frame
		if i < 0: continue
		times.append((Time.get_ticks_usec()-started)*.001)
		calls.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	times.sort()
	calls.sort()
	# 对照战斗到达时刻、目标和实际结算量，采样后再读取，以免干扰时间。
	var record: Dictionary = main._battle_diagnostic_recorder.get_record_copy()
	var hits := []
	for event: Dictionary in record.get("timeline",[]):
		if event.record_type == "effect_event":
			hits.append([event.logical_time_seconds,event.source.get("runtime_id",0),event.target.get("runtime_id",0),event.qualifier,event.amounts.effective_amount])
	var report := {"hits":hits,"mode":mode,"cards":12 if small else 28,"load_ms":model_ms,"window":str(display.internal_viewport.size),
		"median":times[SAMPLE/2],"p95":times[int(SAMPLE*.95)],"p99":times[int(SAMPLE*.99)],"max":times.back(),
		"over_budget":times.filter(func(t): return t>1000.0/60.0).size(),"draw_calls":calls[SAMPLE/2],
		"frames":SAMPLE,"clock":battle.elapsed_seconds,"start_clock":start_clock,"active":battle.current_result==BattleController.Result.NONE,
		"seed_end":str(battle._random.state),"times_ms":times}
	print("PERF ",mode," ",report.median," ",report.p95," ",report.p99," ",report.over_budget," ",report.draw_calls," ",report.active)
	var file := FileAccess.open(output.path_join("result.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report))
	file.close()
