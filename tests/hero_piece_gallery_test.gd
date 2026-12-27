extends "res://tests/shop_event_materials_20261020_test.gd"

const Hero = preload("res://scripts/ui/hero_piece.gd")


func _check_paint(model: Node3D, sample_scale: float) -> void:
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var paint := part.get_active_material(i) as ShaderMaterial
			check((part.mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR) != 0, "%s 保留顶点涂装" % part.name)
			check(paint and paint.shader == ResourceCluster.PAINT.shader and
				is_equal_approx(paint.get_shader_parameter("sample_scale"),sample_scale),
				"%s 使用对应视口的微缩模型材质" % part.name)


func _escape() -> void:
	for pressed in [true,false]:
		var key := InputEventKey.new()
		key.keycode = KEY_ESCAPE
		key.pressed = pressed
		root.push_input(key,true)
		await process_frame
	while main._escape_pause_menu.is_transitioning() or shell.screen_transition.busy:
		await process_frame


func _open_gallery() -> void:
	await _escape()
	await _click(main._escape_pause_menu.find_child("DeveloperToolsButton",true,false))
	var panel: Control = main._escape_pause_menu._tools
	var button := panel.find_child("HeroPieceGalleryButton",true,false) as Button
	check(panel.visible and button.is_visible_in_tree(),"局内开发工具显示英雄棋子外观")
	check(main._escape_pause_menu.book_rect.encloses(panel.get_rect()),"开发工具全部留在书页内")
	await _click(button)
	while shell.screen_transition.busy: await process_frame
	check(is_instance_valid(shell._model_viewer) and not main.visible,"从局内进入棋子展台")


func _run() -> void:
	create_timer(50).timeout.connect(func(): push_error("棋子展台测试超时"); quit(1))
	shell = DISPLAY.instantiate()
	main = shell.get_node("RenderContainer/InternalViewport/DesignCanvas/Main")
	main.run_save_path = "/private/tmp/hero-gallery-%d.json" % OS.get_process_id()
	root.add_child(shell)
	shell.apply_display_mode(shell.DisplayMode.WINDOW_720P)
	await create_timer(0.65).timeout
	var piece: Control = main._hero_piece
	var table: SubViewport = piece._table
	var base_rect: Rect2 = main.player_avatar_button.get_rect()
	check(piece._model == table.get_node("Iaon") and Hero.appearance==&"ioann_warden","默认棋子为伊奥恩")
	check(piece._model.scale.is_equal_approx(Vector3.ONE * Hero.TABLE_SCALE),"我方桌面棋子与底座等比放大")
	var old_body: MeshInstance3D = piece._model.get_node("Iaon")
	var box := old_body.get_aabb()
	check(absf(box.size.x-1.125)<0.001 and absf(box.size.y-1.865)<0.002 and is_zero_approx(box.position.y),"伊奥恩尺寸和落点")
	check(not piece._model.has_node("Hover"),"伊奥恩姿势固定")
	_check_paint(piece._model,0.0)
	await _open_gallery()
	var gallery: Control = shell._model_viewer
	if not gallery: quit(1); return
	_check_paint(gallery._figure,ResourceCluster.CONTINUOUS_LIGHT)
	var pose: Transform3D = piece._model.transform
	await _click(gallery.get_node("LysteButton"))
	check(gallery._figure.has_node("Hover") and table.has_node("Lyste") and not table.has_node("Iaon"),"预览与局内同步更换模型")
	check(gallery._figure != piece._model and piece._model.transform.is_equal_approx(pose),"预览实例独立，原桌面朝向与落点不变")
	_check_paint(gallery._figure,ResourceCluster.CONTINUOUS_LIGHT)
	_check_paint(piece._model,0.0)
	var actor: MeshInstance3D = gallery._figure.get_node("Hover")
	var plinth: MeshInstance3D = gallery._figure.get_node("Plinth")
	check(absf(actor.get_aabb().end.y-1.86)<0.002 and is_zero_approx(plinth.get_aabb().position.y),"莉丝忒高度和底座落点")
	check(absf(plinth.get_aabb().size.x-box.size.x)<0.001,"两枚底座同直径")
	var rest := actor.position.y
	var base := plinth.transform
	await create_timer(0.62).timeout
	check(absf(actor.position.y-rest)>0.008 and plinth.transform.is_equal_approx(base),"展台人物浮动，底座静止")
	var turn := InputEventMouseMotion.new()
	turn.button_mask = MOUSE_BUTTON_MASK_LEFT
	turn.relative = Vector2(85,15)
	var initial: Transform3D = gallery._camera.transform
	gallery._inspect(turn)
	check(not gallery._camera.transform.is_equal_approx(initial),"拖动只转动展台视角")
	await _escape()
	check(main.visible and not shell.is_developer_tool_open(),"退出展台后回到对局")
	main.set_world_view(main.WorldView.COLLECTION,false)
	var hover: MeshInstance3D = piece._model.get_node("Hover")
	var foot: MeshInstance3D = piece._model.get_node("Plinth")
	var last := hover.position.y
	var moved := false
	for n in 60:
		await process_frame
		moved = moved or absf(hover.position.y-last)>0.003
		check(absf(hover.position.y)<=Hero.LIFT+0.0001 and foot.transform.is_equal_approx(base),"悬浮范围和人物分离")
	check(moved,"桌面悬浮生效")
	check(hover.get_aabb().position.y-Hero.LIFT>foot.get_aabb().end.y,"最低点脚尖仍然离地")
	check(piece._model.basis.z.is_equal_approx(Vector3.BACK * Hero.TABLE_SCALE),"收藏视角面向玩家并保持桌面倍率")
	main.set_world_view(main.WorldView.BATTLEFIELDS,false)
	check(piece._model.basis.z.is_equal_approx(Vector3.FORWARD * Hero.TABLE_SCALE),"战场视角转身面向对面并保持桌面倍率")
	check(main.player_avatar_button.get_rect().size==base_rect.size and piece.mouse_filter==Control.MOUSE_FILTER_IGNORE,"原交互范围不变")
	await _open_gallery()
	gallery = shell._model_viewer
	for n in 3:
		await _click(gallery.get_node("IaonButton"))
		await _click(gallery.get_node("LysteButton"))
	await _click(gallery.get_node("IaonButton"))
	await _click(gallery.get_node("CloseHeroGallery"))
	while shell.screen_transition.busy: await process_frame
	check(table.has_node("Iaon") and not table.has_node("Lyste") and Hero.appearance==&"ioann_warden","重复切换后仅保留一枚棋子")
	shell.queue_free()
	await process_frame
	await process_frame
	print("棋子展台：%d 断言，%d 失败" % [assertions,failures])
	quit(1 if failures else 0)
