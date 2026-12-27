extends "res://tests/event_cards_test.gd"

## 沿用原专项入口，验证右侧实体祭坛及英雄经验/天赋数值；详情统一从头像读取。
const HERO_SAVE := "/private/tmp/project-card-hero-dais-save.json"
const MapLayout := preload("res://scripts/ui/map_function_layout.gd")
var hud: Control


func _initialize() -> void:
	create_timer(90).timeout.connect(func(): push_error("英雄祭坛与成长验证超时"); quit(2))
	_run.call_deferred()


func check_dais(map_id: String) -> void:
	var expected: Vector2 = MapLayout.for_map(map_id).hero
	check(hud._hero_panel.size == Vector2(185, 168), "英雄技能区保持185×168原生范围")
	check(hud._hero_panel.position == expected, "右侧祭坛使用当前地图的英雄区域坐标")
	check(hud._hero_panel.global_position == main.world_content.global_position + expected, "祭坛只应用一次世界原点")
	var plinth: Control = hud._hero_panel.get_node("HeroRitualMapPlinth")
	check(is_instance_valid(plinth._model), "祭坛已挂到真实三维桌面")
	if not is_instance_valid(plinth._model): return
	var dressing: Node3D = plinth._model.get_node("MapFunctionAreaDressing")
	var dais := dressing.get_node_or_null("DaisRelief") as MeshInstance3D
	check(dressing.get_meta("map_id") == map_id and dressing.get_meta("native_area_size") == Vector2(185, 168), "祭坛地图与原生命中区保持一致")
	check(dais != null and dais.mesh != null, "右侧技能区使用DaisRelief实体圆盘与断柱")
	if dais == null or dais.mesh == null: return
	var bounds := dais.mesh.get_aabb()
	check(is_equal_approx(bounds.size.x, 1.62) and is_equal_approx(bounds.size.z, 1.44), "祭坛网格保持已验收的1.62×1.44米足迹")
	check(is_equal_approx(bounds.position.y, 0.0) and bounds.size.y > 0.35, "断柱保留真实高度且模型底面为零")
	check(is_equal_approx(dais.position.y + 0.12, plinth.surface), "空柱座顶面与哨位图面对齐")
	for index: int in dais.mesh.get_surface_count():
		var paint := dais.get_surface_override_material(index) as ShaderMaterial
		check(paint != null and paint.get_shader_parameter("frame") == true, "祭坛复用浮雕材质且不受旧地图顶点挤压")


func check_avatar_progress(level: int, experience: int) -> void:
	var text: String = main.player_avatar_button.tooltip_text
	check(text.contains("当前等级：%d" % level) and text.contains("累计经验：%d" % experience), "头像详情显示正式英雄等级和累计经验")
	for id: String in maze.hero.selected_talents.values():
		check(text.contains(maze.rewards.config.talents[id].display_name), "头像详情包含已选天赋名称")


func _run() -> void:
	shell = DISPLAY.instantiate()
	shell.run_slots.directory = "/private/tmp/project-card-hero-dais-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(shell.run_slots.directory)
	main = shell.get_node("RenderContainer/InternalViewport/DesignCanvas/Main")
	main.run_save_path = HERO_SAVE
	main.initialize_maze_run_on_ready = false
	root.add_child(shell)
	shell.apply_display_mode(shell.DisplayMode.WINDOW_2K)
	await process_frame
	maze = main.maze_controller
	maze.new_run(20261019)
	check(maze.choose_talent("sentry_guard"), "实际选择1级天赋")
	main.set_world_view(main.WorldView.COLLECTION, false)
	await process_frame
	await process_frame
	hud = maze._status
	var lighting: Node = main.world_content.get_node("WoodWorld")
	check_dais(String(lighting.get("map_id")))
	check(maze.hero.level == 1 and maze.hero.get_current_level_experience() == 0 and maze.hero.get_next_level_experience_required() == 2, "开局英雄为1级0/2经验")
	check_avatar_progress(1, 0)
	check(maze.hero.grant_experience("hero_ui:level2", 2), "真实经验接口升2级")
	maze.refresh()
	check(maze.hero.level == 2 and maze.hero.get_current_level_experience() == 0 and maze.hero.get_next_level_experience_required() == 4, "升级后本级经验清零，需求取正式曲线")
	check_avatar_progress(2, 2)
	check(maze.hero.grant_experience("hero_ui:level3", 7), "真实经验接口跨级并保留余量")
	maze.refresh()
	check(maze.hero.level == 3 and maze.hero.experience == 9 and maze.hero.get_current_level_experience() == 3 and maze.hero.get_next_level_experience_required() == 6, "总经验9转换为3级本级3/6经验")
	check_avatar_progress(3, 9)
	check(main.save_run_to_path(HERO_SAVE) == OK and main.load_run_from_path(HERO_SAVE), "真实磁盘保存与读取")
	main.set_world_view(main.WorldView.COLLECTION, false)
	await process_frame
	check(maze.hero.level == 3 and maze.hero.experience == 9 and maze.hero.get_current_level_experience() == 3, "读档恢复正式英雄等级及本级经验")
	check(maze.hero.has_talent("sentry_guard"), "读档保留真实1级天赋")
	check_avatar_progress(3, 9)
	check(maze.hero.grant_experience("hero_ui:level4", 3), "真实经验达到4级")
	check(maze.choose_talent("sentry_fortify"), "实际选择4级天赋")
	maze.refresh()
	check(maze.hero.level == 4 and maze.hero.get_current_level_experience() == 0 and maze.hero.get_next_level_experience_required() == 8, "4级为本级0/8经验")
	check(maze.hero.selected_talents.get("1") == "sentry_guard" and maze.hero.selected_talents.get("4") == "sentry_fortify", "1级和4级选择保存在正式英雄状态")
	check(not maze.hero.selected_talents.has("7") and not maze.hero.selected_talents.has("10"), "未达到的7级和10级没有提前选择")
	check_avatar_progress(4, 12)
	# 独立验证完整曲线，不把满级夹具写入真实短路线英雄。
	var full_hero := HeroProgressState.new()
	var thresholds: Array[int] = []
	thresholds.assign(maze.rewards.config.experience.level_thresholds)
	check(full_hero.initialize(thresholds, maze.rewards.config.talent_choices), "独立英雄状态使用正式曲线")
	check(full_hero.grant_experience("hero_ui:level9", 89), "正式模型达到9级")
	check(full_hero.level == 9 and full_hero.get_current_level_experience() == 17 and full_hero.get_next_level_experience_required() == 18, "9级本级经验为17/18")
	check(full_hero.grant_experience("hero_ui:level10", 1), "正式模型达到10级")
	check(full_hero.level == 10 and full_hero.get_current_level_experience() == 0 and full_hero.get_next_level_experience_required() == 0, "满级本级经验清零且没有下一档需求")
	check(full_hero.grant_experience("hero_ui:overflow", 30), "满级继续记录累计经验")
	check(full_hero.level == 10 and full_hero.experience == 120 and full_hero.get_current_level_experience() == 30 and full_hero.get_next_level_experience_required() == 0, "满级溢出经验保留且等级不超过10")
	hud.sync(maze, false)
	check(maze.hero.level == 4, "独立满级验证不改变真实短路线英雄等级")
	main.set_world_view(main.WorldView.BATTLEFIELDS, false)
	await process_frame
	check_dais(String(lighting.get("map_id")))
	main.set_world_view(main.WorldView.COLLECTION, false)
	await process_frame
	check(hud._hero_panel.get_global_rect().end.y <= 720, "收藏视角右侧祭坛完整留在屏幕内")
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		check(shell.internal_viewport.get_texture().get_image().save_png("/private/tmp/project-card-hero-dais.png") == OK, "保存正式显示壳的祭坛截图")
	shell.queue_free()
	await process_frame
	await process_frame
	DirAccess.remove_absolute(HERO_SAVE)
	print("英雄祭坛与成长：%d项检查，%d失败" % [assertions, failures])
	quit(1 if failures else 0)
