extends SceneTree

## 一次短拍四图双方抽屉；正常机位、少量真实实例、独立临时存档，不推进战斗或路线。
const DISPLAY = preload("res://scenes/GameDisplay.tscn")
const BODY = preload("res://scripts/ui/map_drawer_body.gd")
const OUTPUT := "res://docs/previews/atmosphere_drawers/"
var assertions := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(value: bool, message: String) -> void:
	assertions += 1
	if not value:
		failures += 1
		push_error(message)


func _check_insets(drawer: Control, body: MeshInstance3D, camera: Camera3D) -> void:
	var props := body.find_children("*", "MeshInstance3D", true, false)
	var resource: bool = drawer._is_resource_drawer()
	check(props.size() == (2 if resource or not drawer.flip_h else 0), "对手法术槽通到底部，其他抽屉各有两件摆件")
	var origin := camera.unproject_position(body.to_global(Vector3.UP * drawer.surface)) - drawer.size * 0.5
	for part: MeshInstance3D in props:
		var bounds := Rect2(camera.unproject_position(part.global_position) - origin, Vector2.ZERO)
		for corner in 8:
			bounds = bounds.expand(camera.unproject_position(part.to_global(part.get_aabb().get_endpoint(corner))) - origin)
		if resource:
			var clear := true
			for cell in ResourceHexLayout.valid_cells():
				var point: Vector2 = drawer.get_parent().LAYOUT_ORIGIN + ResourceHexLayout.center(cell)
				if bounds.grow(12).has_point(point): clear = false
			check(clear, "资源角饰为每格中心留出操作区 " + str(bounds))
		else:
			var tray := drawer.get_parent()
			check(not bounds.intersects(Rect2(tray.SENTRY_ORIGIN, Vector2(44, 49))), "法术区摆件避开哨位 " + str(bounds))


func _run() -> void:
	create_timer(45).timeout.connect(func(): push_error("抽屉本体短拍超时"); quit(2))
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	var fixture := "/private/tmp/project-card-atmosphere-drawers-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(fixture)
	var shell: Control = DISPLAY.instantiate()
	shell.run_slots.directory = fixture
	var main: Control = shell.get_node("RenderContainer/InternalViewport/DesignCanvas/Main")
	main.run_save_path = fixture.path_join("run.json")
	main.initialize_maze_run_on_ready = false
	root.add_child(shell)
	main.battle_audio_service.get_node("BackgroundMusicPlayer").stop()
	shell.apply_display_mode(shell.DisplayMode.WINDOW_720P)
	shell.get_node("WindowCanvas/DisplayModePanel").hide()
	await process_frame
	var maze: ShortMazeController = main.maze_controller
	maze.new_run(1707)
	maze.choose_talent("sentry_guard")
	maze.run.round_index = 3
	maze.run.paths.clear()
	maze._generate_paths()
	check(not maze.run.paths.is_empty() and maze.select_path(String(maze.run.paths[0].path_id)), "正式入口进入准备状态")
	await create_timer(0.25).timeout
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261226
	var spells: Array[OwnedCard] = []
	for id: String in ["battle_fury", "volley_order", "side_by_side"]:
		var owned := OwnedCard.new()
		owned.initialize(load("res://resources/cards/"+id+".tres"),StringName("drawer_spell_"+id),spells.size(),rng)
		spells.append(owned)
	main.spell_preparation_tray.set_prepared_cards(spells)
	main.enemy_spell_preparation_tray.set_prepared_cards(spells)
	var board := ResourceBoardState.new()
	board.initialize_level(&"drawer_preview",rng)
	board.disabled_by_side = {"player":[],"enemy":[]}
	board.resources_generated = true
	for side: String in ["player","enemy"]:
		var resource := OwnedCard.new()
		resource.initialize(load("res://resources/cards/stone_of_greed.tres"),StringName("drawer_resource_"+side),1,rng)
		check(board.deploy_level_resource(side,resource,Vector2i(2,2)), "资源夹具使用原十九格部署")
	var empty_cards: Array[OwnedCard] = []
	main.player_resource_tray.sync_preparation(board,"player",empty_cards,true)
	main.player_resource_tray.set_owned_cards(board.get_level_resource_cards("player"))
	main.enemy_resource_tray.sync_preparation(board,"enemy",empty_cards,true)
	main.enemy_resource_tray.set_owned_cards(board.get_level_resource_cards("enemy"))
	main.set_world_view(main.WorldView.BATTLEFIELDS,false)
	maze._panel.hide() # 固定的遭遇说明会遮挡对手抽屉，四图对照时单独收起
	main._set_side_drawers(true, true)
	while not main._side_tray_tweens.is_empty(): await process_frame
	var lighting: Node = main.world_content.get_node("WoodWorld")
	var camera_pose: Transform3D = lighting.get_node("Table/Camera").transform
	var records: Array[Dictionary] = []
	for map_id: String in BODY.MAPS:
		lighting.set_period(1,false,map_id)
		await process_frame
		await RenderingServer.frame_post_draw
		var rims := lighting.get_node("Table").find_children("CaseRelief","MeshInstance3D",true,false)
		check(rims.size() == 1, "双方共用一个战场箱，不重复叠加浮雕 " + map_id)
		for rim: MeshInstance3D in rims:
			check(rim.get("_current") == map_id and rim.mesh != null, "战场箱与抽屉地图一致 " + map_id)
		for drawer: Node in [main.player_resource_tray._drawer,main.enemy_resource_tray._drawer,main.spell_preparation_tray.get_child(0),main.enemy_spell_preparation_tray.get_child(0)]:
			var body: MeshInstance3D = drawer._model.get_node(BODY.NAME)
			_check_insets(drawer, body, lighting.get_node("Table/Camera"))
			for crystal: StandardMaterial3D in drawer._model.get_meta("drawer_crystals"):
				check(is_zero_approx(crystal.emission_energy_multiplier), "抽屉矿晶中午关闭自发光")
			check(body.get_meta("source_body_replaced") and body.get_meta("map_id")==map_id,"本体由当前地图真实网格替换")
			check(body.get_meta("well_count")== (19 if drawer._is_resource_drawer() else 3),"槽位数量不变")
			check(body.mesh.get_surface_count()>=4,"框、槽底、槽壁和把手均有专属表面")
			for paint: ShaderMaterial in drawer._model.get_meta("drawer_materials"):
				check(paint.shader==BODY.SURFACE and paint.get_shader_parameter("map_kind")==BODY.MAPS.find(map_id),"公共表面没有覆盖抽屉自有材质")
			for mesh: MeshInstance3D in drawer._model.find_children("*","MeshInstance3D",true,false):
				if mesh!=body and not mesh.is_ancestor_of(body) and mesh.get_parent()==drawer._model:
					check(not mesh.visible,"原GLB的木板与把手不可见")
		check(lighting.get_node("Table/Camera").transform==camera_pose,"保持正常相机")
		if DisplayServer.get_name()!="headless":
			var path := OUTPUT+map_id+".png"
			check(shell.internal_viewport.get_texture().get_image().save_png(path)==OK,"保存正常机位四图双方抽屉实机图")
			records.append({"map_id":map_id,"image":path})
		lighting.set_period(3,false,map_id)
		for drawer: Node in [main.player_resource_tray._drawer,main.enemy_resource_tray._drawer,main.spell_preparation_tray.get_child(0),main.enemy_spell_preparation_tray.get_child(0)]:
			for paint: ShaderMaterial in drawer._model.get_meta("drawer_materials"):
				check(is_equal_approx(float(paint.get_shader_parameter("night_amount")),1.0),"抽屉跟随公共日夜时段")
			for crystal: StandardMaterial3D in drawer._model.get_meta("drawer_crystals"):
				check(is_equal_approx(crystal.emission_energy_multiplier, 1.0), "抽屉矿晶夜晚点亮")
		lighting.set_weather_preview(3 if map_id in ["twisted_vein","bone_tribe"] else 2)
		var wet := float(String(lighting.get("weather")) in ["rain","seep","blood_rain"])
		for paint: ShaderMaterial in main.player_resource_tray._drawer._model.get_meta("drawer_materials"):
			check(is_equal_approx(float(paint.get_shader_parameter("wetness")),wet),"抽屉湿润来自当前地图公共天气")
	var report := FileAccess.open(OUTPUT+"report.json",FileAccess.WRITE)
	report.store_string(JSON.stringify({"checks":assertions,"failures":failures,"images":records,"fixture":fixture},"\t"))
	print("地图抽屉本体：%d项检查，%d失败"%[assertions,failures])
	shell.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures==0 else 1)
