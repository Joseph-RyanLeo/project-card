extends SceneTree

## 逻辑布局、原生渲染画幅、正式运行素材与显示模式集成检查。

const DISPLAY_SCENE: PackedScene = preload("res://scenes/GameDisplay.tscn")
const TablePiece := preload("res://scripts/ui/table_piece.gd")

var _failure_count: int = 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	_test_project_window_defaults()
	await _test_display_scene()
	if _failure_count == 0:
		print("Game display checks passed.")
	else:
		push_error("Game display checks failed: %d" % _failure_count)
	quit(_failure_count)


func _test_project_window_defaults() -> void:
	_expect(
		ProjectSettings.get_setting("application/run/main_scene")
		== "res://scenes/StartMenu.tscn",
		"项目从带开始菜单的显示壳启动"
	)
	_expect(
		ProjectSettings.get_setting("display/window/size/mode")
		== DisplayServer.WINDOW_MODE_WINDOWED
		and ProjectSettings.get_setting_with_override("display/window/size/mode")
		== DisplayServer.WINDOW_MODE_WINDOWED
		and ProjectSettings.get_setting("display/window/size/window_width_override") == 1920
		and ProjectSettings.get_setting("display/window/size/window_height_override") == 1080
		and not ProjectSettings.get_setting("display/window/size/resizable"),
		"编辑器与导出版本都从真实 1080p 窗口启动，不再先进入伪全屏"
	)


func _test_display_scene() -> void:
	var display := DISPLAY_SCENE.instantiate() as GameDisplay
	display.run_slots.directory = OS.get_temp_dir().path_join("project-card-display-%s" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(display.run_slots.directory)
	root.add_child(display)
	await process_frame
	await process_frame
	await _test_direct_output_sizes(display)
	display.open_developer_tool(&"indicator_gallery")
	await process_frame
	_expect(not display.main_screen.visible and display.internal_viewport.size == Vector2i(2560, 1440)
		and display._model_viewer._table.size == Vector2i(1800, 860), "展厅隐藏主场景后仍按 2K 实际像素绘制")
	display._close_model_viewer()
	await process_frame
	_expect(display.main_screen.visible and display.internal_viewport.size == Vector2i(2560, 1440),
		"退出展厅后保持局内真实画幅")
	var render_container := display.get_node("RenderContainer") as SubViewportContainer
	var main := display.get_node("RenderContainer/InternalViewport/DesignCanvas/Main")
	var card := _find_real_card(main)
	_expect(card != null, "显示壳中的 Main 已创建真实卡牌")
	if card == null:
		display.queue_free()
		await process_frame
		return
	var first_rune := card.rune_row.get_child(0).get_child(0) as TextureRect
	var wood_world := main.get_node("WorldContent/WoodWorld") as TextureRect
	var table := wood_world.get_node("Table") as SubViewport
	_expect(
		wood_world.texture is ViewportTexture
		and wood_world.get_node((wood_world.texture as ViewportTexture).viewport_path) == table
		and table.own_world_3d and table.get_camera_3d() != null
		and table.get_node("Oak").find_children("*", "MeshInstance3D", true, false).size() >= 9
		and table.render_target_update_mode in [SubViewport.UPDATE_ONCE, SubViewport.UPDATE_DISABLED]
		and wood_world.mouse_filter == Control.MOUSE_FILTER_IGNORE and wood_world.z_index == -100,
		"桌面共用按需更新的 3D 视口，不拦截桌面输入"
	)
	var shop: Control = main._shop_board_view._background
	_expect(shop.viewport.find_world_3d() == table.find_world_3d()
		and shop.camera.environment == table.get_camera_3d().environment
		and shop.size == Vector2(902, 351) and shop.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"商店托盘复用战场灯光，保留原生范围并穿透输入")
	var camera := table.get_camera_3d()
	_expect(table.find_children("*", "Camera3D", true, false).size() == 1
		and camera.projection == Camera3D.PROJECTION_ORTHOGONAL
		and camera.rotation_degrees.is_equal_approx(Vector3(-80, 0, 0)), "桌面使用单台 80 度正交相机")
	var anchors: Array[Control] = [main.world_content.get_node("TableclothDecor"), main.world_content.get_node("BattlefieldWoodPad")]
	for i in 4:
		anchors.append(main.world_content.get_node("BattlefieldBrocade%d" % i))
	for tray: Control in [main.player_resource_tray, main.enemy_resource_tray, main.spell_preparation_tray, main.enemy_spell_preparation_tray]:
		for child in tray.get_children():
			if child is TablePiece:
				anchors.append(child)
	_expect(anchors.size() == 10, "桌布、箱体、四排内衬及四个抽屉均已绑定")
	for anchor in anchors:
		var model := anchor.get("_model") as Node3D
		_expect(not anchor.has_node("Table") and model.get_parent() == table
			and model.get_world_3d() == camera.get_world_3d()
			and anchor.mouse_filter == Control.MOUSE_FILTER_IGNORE, anchor.name + " 共用相机和深度缓冲")
		if not anchor.is_visible_in_tree(): continue
		var surface := model.position + Vector3.UP * float(anchor.get("surface"))
		var projected := camera.unproject_position(surface) * wood_world.size / Vector2(table.size)
		var target: Vector2 = anchor.get_global_rect().get_center() - main.world_content.global_position
		_expect(projected.distance_to(target) < 0.5, anchor.name + " 模型表面与像素布局对齐")
	var runner := table.get_node("TableclothDecor").find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var weave := runner.material_override as ShaderMaterial
	_expect(weave != null and weave.shader == preload("res://shaders/runner.gdshader")
		and wood_world.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "桌布在模型上处理斜纹，桌面纹理仍用最近邻")
	for index in runner.mesh.get_surface_count():
		var fabric := runner.mesh.surface_get_material(index) as StandardMaterial3D
		_expect(weave != null and weave.get_shader_parameter(fabric.resource_name.to_lower()) == fabric.albedo_color,
			"桌布保留模型底色 " + fabric.resource_name)
	var hero := table.get_node("Iaon") as Node3D
	_expect(hero.find_children("*", "MeshInstance3D", true, false).size() == 1
		and main.player_avatar_button.self_modulate.a == 0.0, "伊奥恩在桌上使用单个三维模型，原按钮保留交互")
	var case_base := table.get_node("BattlefieldWoodPad/Base") as MeshInstance3D
	_expect(case_base.material_overlay is ShaderMaterial, "箱体使用随模型移动的描边")
	var first_action_tab := main.action_filter_tabs.get_child(0) as Control
	var action_filter_icon := first_action_tab.get_node("ActionIcon") as TextureRect
	_expect(
		display.internal_viewport.size == Vector2i(2560, 1440)
		and display.internal_viewport.size_2d_override == GameDisplay.DESIGN_SIZE
		and display.internal_viewport.size_2d_override_stretch
		and display.design_canvas.size == Vector2(1280, 720)
		and display.design_canvas.scale == Vector2.ONE
		and display.internal_viewport.canvas_item_default_texture_filter == Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		and render_container.size == display.size and render_container.scale == Vector2.ONE
		and render_container.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
		and not render_container.stretch
		and ProjectSettings.get_setting("display/window/stretch/mode") == "disabled",
		"2K 画布直接逐像素输出，卡画和卡框沿用原始逻辑比例与最近邻采样"
	)
	_expect(
		display.size == Vector2(display.get_window().size)
		and render_container.mouse_filter != Control.MOUSE_FILTER_IGNORE
		and not display.internal_viewport.gui_disable_input,
		"SubViewportContainer 负责转发输入，视口按逻辑范围反映射"
	)
	_expect(
		card.card_frame.texture.get_size() == Vector2(99, 136)
		and first_rune.texture.get_size() == Vector2(23, 23),
		"显示壳内的真实 CardView 直接使用正式 1×卡框和符文"
	)
	_expect(
		card.card_size == Vector2(99, 136)
		and card.card_frame.size == Vector2(99, 136)
		and first_rune.size == Vector2(23, 23),
		"1×运行纹理不改变卡牌、符文与玩法的设计坐标"
	)
	_expect(
		card.value_label.number_style == RuneNumberDisplay.NumberStyle.LARGE
		and card.health_label.number_style == RuneNumberDisplay.NumberStyle.LARGE
		and card.armor_label.number_style == RuneNumberDisplay.NumberStyle.MEDIUM
		and card.cooldown_label.number_style
		== RuneNumberDisplay.NumberStyle.COOLDOWN,
		"运行时行动、生命、护甲与冷却使用新版1×卢恩图片数字"
	)
	_expect(
		wood_world.texture.get_size() == Vector2(2560, 2480)
		and wood_world.size == Vector2(1280, 1240),
		"2K 木桌使用双倍渲染，仍保持 1280×1240 逻辑尺寸"
	)
	_expect(
		action_filter_icon.texture == main.ACTION_FILTER_TEXTURES[CardData.ActionType.MELEE]
		and action_filter_icon.position
		== main.get_action_tab_icon_rect(CardData.ActionType.MELEE).position
		and action_filter_icon.size
		== main.get_action_tab_icon_rect(CardData.ActionType.MELEE).size
		and action_filter_icon.stretch_mode == TextureRect.STRETCH_KEEP
		and action_filter_icon.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST,
		"1×运行素材的行动筛选图标使用原图尺寸与整数像素坐标"
	)
	var grab_local_position := card.card_size * Vector2(0.75, 0.25)
	var native_drag_data := card._build_drag_data(grab_local_position)
	card._apply_native_drag_visual_metrics(native_drag_data)
	var native_drag_visual := CardView.create_drag_visual(native_drag_data)
	display.internal_viewport.add_child(native_drag_visual)
	native_drag_visual.global_position = Vector2(2560, 1440)
	await process_frame
	var native_drag_card := native_drag_visual.get_card_visual() as TextureRect
	var native_snapshot := native_drag_visual.get_node("CardSnapshotVisual")
	var transformed_grab_position: Vector2 = (
		native_drag_card.get_global_transform_with_canvas()
		* (
			grab_local_position
			+ native_snapshot.get_card_origin_in_texture()
		)
	)
	_expect(
		native_drag_data["preview_scale"] == Vector2.ONE
		and native_drag_data["drag_visual_scale"] == Vector2.ONE
		and native_drag_data["drag_visual_offset"]
		== grab_local_position
		and native_drag_card.scale == Vector2.ONE,
		"原生长按拖拽与堆叠规则保持相同逻辑尺寸"
	)
	_expect(
		transformed_grab_position.distance_to(native_drag_visual.global_position) < 1.0,
		"1×原生拖拽预览仍以实际鼠标按下位置为支点"
	)
	native_drag_visual.queue_free()
	var front_row := main.get_node("%FrontRow") as BattlefieldRow
	var animation_slot := front_row.add_card(main.collection_cards[0], 0)
	await process_frame
	await process_frame
	var slot_canvas_position := (
		animation_slot.card_visual_layer
		.get_global_transform_with_canvas()
		.origin
	)
	animation_slot.animate_from_global_position(
		slot_canvas_position - Vector2(120, 0)
	)
	_expect(
		is_equal_approx(animation_slot.card_visual_layer.position.x, -120.0),
		"逻辑画布的 120px 全局位移保持为 120px 本地让位"
	)
	var card_resting_position := card.position
	var card_canvas_position := card.get_global_transform_with_canvas().origin
	card.animate_from_global_position(card_canvas_position + Vector2(80, 0))
	_expect(
		is_equal_approx(card.position.x - card_resting_position.x, 80.0),
		"逻辑画布的收藏飞入起点保持逻辑距离"
	)
	_expect(
		display.display_mode_option.item_count == 4
		and display.get_window_size_for_mode(GameDisplay.DisplayMode.WINDOW_720P)
		== Vector2i(1280, 720)
		and display.get_window_size_for_mode(GameDisplay.DisplayMode.WINDOW_1080P)
		== Vector2i(1920, 1080)
		and display.get_window_size_for_mode(GameDisplay.DisplayMode.WINDOW_2K)
		== Vector2i(2560, 1440)
		and display.get_window_size_for_mode(GameDisplay.DisplayMode.ADAPTIVE_FULLSCREEN)
		== Vector2i.ZERO,
		"显示菜单提供 720p、1080p、2K窗口与自适应全屏四档"
	)

	display.apply_display_mode(GameDisplay.DisplayMode.WINDOW_720P)
	_expect(
		display.current_display_mode == GameDisplay.DisplayMode.WINDOW_720P,
		"无窗口测试中也能确定性切换显示模式状态"
	)
	main._on_card_art_tuner_button_pressed()
	await display.screen_transition.finished
	await process_frame
	await process_frame
	_expect(
		display.is_card_art_tuner_open()
		and not main.visible
		and display.display_mode_option.visible
		and display.display_mode_option.is_inside_tree(),
		"进入卡面调整器时保留外层显示菜单并暂停显示 Main"
	)
	var tuner := display.design_canvas.get_node("CardArtTuner") as CardArtTuner
	tuner._on_back_button_pressed()
	await display.screen_transition.finished
	await process_frame
	_expect(
		not display.is_card_art_tuner_open()
		and main.visible
		and display.display_mode_option.visible,
		"从卡面调整器返回时恢复原 Main，显示菜单与当前界面不被销毁"
	)
	main._on_battle_lab_button_pressed()
	await display.screen_transition.finished
	await process_frame
	_expect(
		display.is_battle_lab_open()
		and not main.visible
		and display.display_mode_option.visible,
		"进入战斗实验室时复用逻辑画布并保留显示菜单"
	)
	var lab := display.design_canvas.get_node("BattleLab") as BattleLab
	lab.close_requested.emit()
	await display.screen_transition.finished
	await process_frame
	_expect(
		not display.is_battle_lab_open()
		and main.visible,
		"从战斗实验室返回时恢复原 Main"
	)
	main._on_attack_effect_lab_button_pressed()
	await display.screen_transition.finished
	await process_frame
	await process_frame
	_expect(
		display.is_attack_effect_lab_open()
		and not main.visible
		and display.display_mode_option.visible,
		"进入攻击特效调试器时复用逻辑画布并保留显示菜单"
	)
	var effect_lab := display.design_canvas.get_node("AttackEffectLab") as AttackEffectLab
	effect_lab.close_requested.emit()
	await display.screen_transition.finished
	await process_frame
	_expect(
		not display.is_attack_effect_lab_open()
		and main.visible,
		"从攻击特效调试器返回时恢复原 Main"
	)
	await _test_spell_drawers(main)
	_test_table_lighting(main)
	display.queue_free()
	for frame in 4: await process_frame


func _test_table_lighting(main: Control) -> void:
	var lighting: Variant = main.get_node("WorldContent/WoodWorld")
	var maze: ShortMazeController = main.maze_controller
	var original := maze.run.round_index
	maze.run.round_index = 0
	maze._update_status(false)
	var dawn: float = lighting.sun.light_energy
	_expect(lighting.sun.basis.z.x < 0.0 and not lighting.is_processing(), "黎明从左侧照入，静止时停止重绘")
	maze.run.round_index = 1
	maze._update_status()
	lighting._process(lighting.CROSSING)
	_expect(lighting.sun.basis.z.y > 0.99, "第二轮正午日光位于天顶")
	maze.run.round_index = 2
	maze._update_status()
	lighting._process(lighting.CROSSING)
	_expect(lighting.sun.basis.z.x > 0.0 and lighting.sun.light_energy < dawn and not lighting.is_processing(), "商店进入右侧黄昏光")
	maze.run.round_index = 3
	maze._update_status()
	lighting._process(lighting.TWILIGHT * 0.5)
	_expect(lighting.sun.light_energy > 0 and lighting.torches[0].visible, "太阳下落与火光渐亮重叠")
	lighting._process(lighting.TWILIGHT * 0.5)
	_expect(lighting.torches.size() == 2 and lighting.torches[0].position.z < lighting.torches[1].position.z and lighting._embers.visible, "左上和右下火源带有火星")
	var fire: float = lighting.torches[0].light_energy
	lighting._process(0.2)
	_expect(not lighting.sun.visible and lighting.torches[0].light_energy != fire, "夜间只有火光摇曳和环境光")
	maze.run.round_index = 0
	maze._update_status()
	lighting._process(lighting.TWILIGHT * 0.5)
	_expect(lighting.sun.basis.z.x < 0 and lighting.torches[0].light_energy < fire, "次日从左侧升起，火光渐弱")
	lighting._process(lighting.TWILIGHT * 0.5)
	_expect(not lighting.torches[0].visible and is_equal_approx(lighting.sun.light_energy, dawn), "次日恢复同等亮度")
	maze.run.round_index = 3
	maze._update_status(false)
	_expect(not lighting.sun.visible and lighting.torches[0].visible, "读档直接进入夜间")
	maze.run.round_index = original
	maze._update_status(false)


func _test_spell_drawers(main: Control) -> void:
	main.set_world_view(main.WorldView.COLLECTION, false)
	var park: TextureButton = main._tabletop_park_button
	var hero := main.get_node("WorldContent/WoodWorld/Table/Iaon") as Node3D
	_expect(hero.basis.z.normalized().is_equal_approx(Vector3.BACK), "收藏视角英雄面向玩家")
	_expect(park.position == main.TABLETOP_PARK_BUTTON_POSITION, "收藏视角保留收板按钮原有锚点")
	main.set_world_view(main.WorldView.BATTLEFIELDS, false)
	_expect(hero.basis.z.normalized().is_equal_approx(Vector3.FORWARD), "战场视角英雄转身面向敌方")
	_expect(park.size == Vector2(82, 21) and park.position == main.TABLETOP_PARK_BUTTON_POSITION
		and park.disabled and park.get_global_rect().end.y > 720,
		"战场视角收板按钮固定在箱侧，允许下沿裁切")
	main._slide_side_tray(main.enemy_spell_preparation_tray, true, main.ENEMY_SPELL_TRAY_POSITION, main.ENEMY_SPELL_TRAY_STOWED)
	await create_timer(main.SIDE_TRAY_SLIDE_SECONDS + 0.1).timeout
	var spells: Array[OwnedCard] = []
	for id: String in ["side_by_side", "battle_fury", "volley_order"]:
		spells.append(main.owned_card_collection.create_card(load("res://resources/cards/%s.tres" % id)))
	for tray: Control in [main.spell_preparation_tray, main.enemy_spell_preparation_tray]:
		tray.set_prepared_cards(spells)
		await create_timer(tray.SORT_TRANSITION_DURATION + 0.15).timeout
		var drawer := tray.get_node("SpellDrawer") as TextureRect
		_expect(drawer.flip_h == tray.enemy_display and drawer.size == Vector2(195, 324)
			and drawer.mouse_filter == Control.MOUSE_FILTER_IGNORE, "法术抽屉朝向与输入层正确")
		for spell in spells:
			var icon: Control = tray._icons_by_instance_id[spell.instance_id]
			var center := icon.get_global_rect().get_center()
			var header: Control = tray._columns[spell.card_data.get_spell_preparation_column()].get_child(0)
			var preview: CardView = tray.hover_at(center)
			_expect(absf(header.get_global_rect().get_center().x - center.x) <= 1.0
				and preview != null and preview.get_owned_card() == spell,
				"%s %s 图标对齐且能悬停检视" % [tray.name, spell.card_data.display_name])
			tray.clear_hover_card()


func _find_real_card(main: Node) -> CardView:
	for node: Node in get_nodes_in_group("card_views"):
		if (
			node is CardView
			and main.is_ancestor_of(node)
			and (node as CardView).card_data != null
		):
			return node as CardView
	return null


func _test_direct_output_sizes(display: GameDisplay) -> void:
	var was_enabled: bool = display._preferences.pixel_edge_aa
	var output := display.get_node("RenderContainer") as SubViewportContainer
	var viewport := display.internal_viewport
	var world := display.main_screen.get_node("WorldContent/WoodWorld") as TextureRect
	var table := world.get_node("Table") as SubViewport
	var target := Control.new()
	target.size = Vector2(GameDisplay.DESIGN_SIZE)
	target.z_index = 4095
	display.design_canvas.add_child(target)
	var focus_target := Control.new()
	focus_target.size = Vector2(8, 8)
	target.add_child(focus_target)
	var clicks: Array[Vector2] = []
	target.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed: clicks.append(event.position))
	for extent: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440),
		Vector2i(960, 540), Vector2i(1600, 1000), Vector2i(1280, 720), Vector2i(2560, 1440)]:
		root.size = extent
		await process_frame
		var expected := Vector2i(1600, 900) if extent == Vector2i(1600, 1000) else extent
		var scale := Vector2(expected) / Vector2(GameDisplay.DESIGN_SIZE)
		var offset := (Vector2(extent) - Vector2(expected)) * 0.5
		_expect(display.size == Vector2(extent) and viewport.size == expected
			and viewport.get_texture().get_size() == Vector2(expected)
			and viewport.get_visible_rect().size == target.size and display.design_canvas.size == target.size
			and viewport.get_stretch_transform().get_scale().is_equal_approx(scale)
			and output.position == offset and output.scale == Vector2.ONE and output.size == Vector2(expected)
			and display.render_container.scale.is_equal_approx(scale) and display.render_container.position == offset,
			"%s 实际纹理与内容区逐像素对应，输入与控件保持逻辑尺寸" % extent)
		_expect(table == world.get_node("Table") and world.texture.get_size() == (world.size * scale).round()
			and not viewport.transparent_bg and not display.has_node("TabletopOutput")
			and world.self_modulate.a == 1.0, "%s 木桌与抽屉复用同一视口并在局内直接合成" % extent)
		focus_target.position = Vector2(1270, 710)
		var on_canvas: bool = display._gamepad_pointer._usable(focus_target)
		focus_target.position = Vector2(1280, 720)
		_expect(on_canvas and not display._gamepad_pointer._usable(focus_target), "%s 手柄焦点遵循逻辑边界" % extent)
		for point in [Vector2(46, 410), Vector2(585, 425), Vector2(1172, 135), Vector2(1214, 527)]:
			clicks.clear()
			var motion := InputEventMouseMotion.new()
			motion.position = (offset + point * scale).round()
			motion.global_position = motion.position
			root.push_input(motion, true)
			for pressed in [true, false]:
				var click := InputEventMouseButton.new()
				click.position = motion.position
				click.global_position = click.position
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = pressed
				root.push_input(click, true)
			_expect(clicks.size() == 1 and clicks[0].distance_to(point) < 1.0, "%s 单次命中逻辑点 %s" % [extent, point])
		for enabled in [false, true]:
			display._preferences.pixel_edge_aa = enabled
			display._layout_render_container()
			var smooth := bool(enabled) and not scale.is_equal_approx(scale.round())
			_expect(output.material == null and output.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
				and table.msaa_3d == (Viewport.MSAA_2X if smooth else Viewport.MSAA_DISABLED),
				"%s 轮廓抗锯齿 %s 时没有全屏混色" % [extent, enabled])
	target.free()
	display._preferences.pixel_edge_aa = was_enabled
	display._layout_render_container()


func _expect(condition: bool, message: String) -> void:
	if condition:
		print("PASS: %s" % message)
		return
	_failure_count += 1
	push_error("FAIL: %s" % message)
