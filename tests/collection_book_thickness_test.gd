extends "res://tests/board_ui_fixes_20261019_test.gd"

## 正式迷宫、真实输入、原生分辨率，覆盖书封、纸叠、卡位与暂停菜单。
var folder := OS.get_temp_dir().path_join("run-book-%s" % OS.get_process_id())
var cover: Control


func capture_book(label: String) -> Image:
	if DisplayServer.get_name() == "headless": return null
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame.save_png(folder.path_join(label + ".png")) == OK, "保存画面 " + label)
	return cover._view.get_texture().get_image()


func verify_stack_pixels(label: String) -> void:
	var image := await capture_book(label)
	if not image: return
	var paper := Rect2i(cover._paper)
	# 原稿下沿部分超出游戏窗口，直接量三维视口。中缝两侧的 9 像素纸口均有分层，再向外是深色皮封。
	for side: int in [-1, 1]:
		var start := paper.position.x - 1 if side < 0 else paper.end.x + paper.size.x
		var colors := {}
		for dx: int in 9:
			var pixel := image.get_pixel(start + dx * side, 236)
			colors[pixel.g8] = true
		check(colors.size() >= 3 and image.get_pixel(start + 8 * side, 236).g > 0.4
			and image.get_pixel(start + 9 * side, 236).g < 0.3, "两侧纸口的层次与宽度 " + label)
	check(image.get_pixel(223, paper.end.y + 6).g > 0.4 and image.get_pixel(223, paper.end.y + 7).g < 0.3,
		"下沿纸叠露出七像素 " + label)


func verify_binding() -> void:
	var stage: SubViewport = cover._view
	var ink: SubViewport = cover._snapshot
	var panel: Control = main.get_node("%BookPanel")
	var model: Node3D = cover._model
	var slots: Array = main.collection_card_row.get_children()
	check(stage.own_world_3d and ink.gui_disable_input and model.has_node("CoverHinge/Cover")
		and model.has_node("BackLeaves") and model.has_node("CoverHinge/FrontLeaves")
		and model.has_node("ClaspHinge/Buckle"), "实体封面、前后纸叠与独立搭扣")
	check(not panel.get_node("BookBaseArt").visible and not main.get_node("%PageStackArt").visible,
		"主画面没有原平面书皮与纸叠重影")
	check(stage.render_target_update_mode == SubViewport.UPDATE_DISABLED and ink.render_target_update_mode == SubViewport.UPDATE_DISABLED,
		"战场视角暂停书册绘制")
	# 同帧暂停镜头，首次编译材质花费的时间不能跳过闭合入画。
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.pressed = true
	root.push_input(tab, true)
	var camera: Tween = main._view_tween
	tab = tab.duplicate()
	tab.pressed = false
	root.push_input(tab, true)
	check(camera != null and camera.is_valid() and main.current_world_view == main.WorldView.COLLECTION, "Tab 带动镜头与书本")
	if not camera or not camera.is_valid(): return
	camera.pause()
	var total: float = main.VIEW_TWEEN_DURATION + main.VIEW_SETTLE_DURATION
	camera.custom_step(total * 0.25)
	check(cover.animating and cover._lid.rotation.z < 0.1 and cover._screen.is_visible_in_tree(), "闭合入画，封皮和扣舌都在")
	var lift_z: int = main._get_canvas_draw_z(cover._screen)
	check(lift_z > main._get_canvas_draw_z(maze._panel) and lift_z < main._get_canvas_draw_z(main.ordinary_shop_layer),
		"抬起时封面越过事件面板，仍处于商店下方")
	var closed := await capture_book("01-closed")
	if closed:
		check(closed.get_pixel(300, 256).a < 0.1 and closed.get_pixel(750, 256).a > 0.9,
			"合拢后左半桌面可见，右半为实体皮封")
	camera.custom_step(total * 0.32)
	check(cover._lid.rotation.z > 0.2 and cover._lid.rotation.z < PI and absf(cover._buckle.rotation.z) > 1.0,
		"解扣后封皮抬起")
	await capture_book("02-unfastened")
	camera.custom_step(total * 0.12)
	await capture_book("03-opening")
	camera.play()
	await camera.finished
	await process_frame
	check(cover.openness == 1.0 and not cover.animating and cover._model == model and main.collection_card_row.get_children() == slots,
		"展开后保留同一实体与卡位")
	check(main._get_canvas_draw_z(cover._screen) == main._get_canvas_draw_z(main.regular_pages_art),
		"落桌后恢复原纸面层级")
	check(main.world_content.position == Vector2(0, -364) and panel.position == Vector2(203, 0)
		and panel.size == Vector2(874, 361), "沿用下半视角与书皮原生坐标")
	var actions: Vector2 = main.action_filter_tabs.global_position
	var types: Vector2 = main.card_type_filter_tabs.global_position
	check(actions.is_equal_approx(Vector2(244, 371)) and types.is_equal_approx(Vector2(463, 381)),
		"两列标签按原位命中 %s %s" % [actions, types])
	if DisplayServer.get_name() != "headless":
		var axis: Vector2 = stage.get_camera_3d().unproject_position(cover._lid.global_position)
		check((axis + cover.global_position).distance_to(Vector2(640, 560.5)) < 0.1, "镜头投影与原稿书脊中点配准")
	for index: int in slots.size():
		var face: CardView = slots[index].get_child(0)
		var expected := Vector2(249 + (index / 6) * 409 + (index % 3) * 137, 419 + ((index % 6) / 3) * 153)
		check(face.global_position.is_equal_approx(expected) and face.card_size == Vector2(99, 136)
			and face.get_viewport() == shell.internal_viewport, "十二张实卡位置与战场输入视口一致 %d %s" % [index, face.global_position])
	await move_pointer(Vector2(100, 600))
	await verify_stack_pixels("04-open")
	await verify_idle_redraw()


func verify_idle_redraw() -> void:
	var stage: SubViewport = cover._view
	var ink: SubViewport = cover._snapshot
	for viewport: SubViewport in [stage, ink]:
		check(viewport.render_target_update_mode in [SubViewport.UPDATE_ONCE, SubViewport.UPDATE_DISABLED],
			"落桌后 %s 停止逐帧重画" % viewport.name)
	if DisplayServer.get_name() == "headless": return
	var label: Label = main.right_page_number_label
	var bounds := Rect2i(Vector2i(label.position - cover.position), Vector2i(label.size))
	var printed := stage.get_texture().get_image().get_region(bounds).get_data()
	label.hide()
	await RenderingServer.frame_post_draw
	check(printed != stage.get_texture().get_image().get_region(bounds).get_data(), "隐藏页码能唤醒静止书面")
	label.show()
	await RenderingServer.frame_post_draw
	check(printed == stage.get_texture().get_image().get_region(bounds).get_data(), "恢复页码时书面像素一致")
	main._play_recent_bookmark_shake()
	check(stage.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "摇动书签时连续更新")
	await main._recent_bookmark_shake_tween.finished
	await RenderingServer.frame_post_draw
	check(stage.render_target_update_mode in [SubViewport.UPDATE_ONCE, SubViewport.UPDATE_DISABLED], "摇动结束后回到按需绘制")


func verify_page_turn(forward: bool) -> void:
	var button: Button = main.right_edge_button if forward else main.left_edge_button
	await _click(button)
	check(is_instance_valid(main._page_turn_overlay), "原生鼠标点击启动前翻／后翻")
	if not is_instance_valid(main._page_turn_overlay): return
	main._page_tween.pause()
	var moving := main._page_turn_overlay.get_node("MovingPage") as CollectionPageCurl
	moving.progress = 0.38
	var texture: Texture2D = moving.get_node("PageFaces/FrontFace/PageArt").texture
	check(moving.size == Vector2(413, 309) and moving.position == main.COLLECTION_RIGHT_PAGE_POSITION
		and moving.spatial.get_parent() == cover._view and cover._leaves.size() == 1,
		"单页按原生尺寸在同一三维视口翻过书脊")
	check(cover._view.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "卷页和纸面投影连续绘制")
	check(texture == main._get_regular_page_texture(1 if forward else 0), "正反翻页使用对应的原稿裁切")
	check(cover._leaves[0].get_node("Sheet").mesh is PlaneMesh and cover._leaves[0].shadow.y > 200,
		"卷纸网格与投影随抬升移动")
	var image := await capture_book("05-forward" if forward else "06-backward")
	if image:
		var x := 680 if forward else 344
		check(image.get_pixel(x, 98).g > 0.35, "卷起的纸边覆盖上沿，图集在实体纸前完成绘制")
	main._page_tween.play()
	await main._page_tween.finished
	check(not main.is_page_turning() and cover._leaves.is_empty(), "翻页后回收活动网格")
	check(main.current_collection_page == (1 if forward else 0) and main.left_page_number_label.text == ("3" if forward else "1"),
		"翻页后显示正确物理页码")
	var slot: Control = main._get_collection_card_slots()[0]
	check(slot.get_child(0).global_position.is_equal_approx(Vector2(249, 419)), "翻页后首张实卡原位可操作")


func check_three_leaves(direction: int, label: String) -> void:
	var overlay := main._page_turn_overlay as Control
	check(overlay != null and cover._leaves.size() == 3 and overlay.get_meta("direction") == direction, label)


func verify_input() -> void:
	var slot: Control = main._get_collection_card_slots()[0]
	var face: CardView = slot.get_child(0)
	var point := face.get_global_rect().get_center()
	await move_pointer(point)
	await create_timer(0.16).timeout
	check(shell.internal_viewport.gui_get_hovered_control() == face and is_instance_valid(face._collection_hover_surface),
		"原卡命中并驱动高清悬停层")
	await _mouse(point, MOUSE_BUTTON_RIGHT)
	await create_timer(0.35).timeout
	check(main._inspection_owned_card == face.get_owned_card() and is_instance_valid(main._inspection_card_view),
		"右键检视同一实例")
	await capture_book("07-inspection")
	await press_key(KEY_ESCAPE)
	await create_timer(0.3).timeout
	check(not is_instance_valid(main._inspection_overlay) and not paused, "退出检视回到原页")
	await _mouse(point, MOUSE_BUTTON_WHEEL_DOWN)
	check(main.last_page_turn_method == &"wheel" and main.is_page_turning(), "卡面上的滚轮触发翻页")
	if main.is_page_turning(): await main._page_tween.finished
	await _mouse(point, MOUSE_BUTTON_WHEEL_UP)
	if main.is_page_turning(): await main._page_tween.finished
	check(main.current_collection_page == 0, "反向滚轮回到首页")
	await _click(main.search_edit)
	for character in "火枪":
		var event := InputEventKey.new()
		event.unicode = character.unicode_at(0)
		event.pressed = true
		root.push_input(event, true)
		await process_frame
	check(main.search_query == "火枪" and not main._get_collection_card_slots().is_empty(), "中文即时搜索")
	await _click(main.clear_search_button)
	check(main.search_query.is_empty(), "清空后恢复收藏")
	var minion_tab: Control = main.card_type_filter_tabs.get_child(0)
	await _click(minion_tab)
	check_three_leaves(1, "卡种筛选正向翻三张")
	if main.is_page_turning():
		main._page_tween.pause()
		main._page_turn_overlay.get_node("MovingPage").progress = 0.42
		await capture_book("08-filter")
		main._page_tween.play()
		await main._page_tween.finished
	await _click(minion_tab)
	check_three_leaves(-1, "取消卡种筛选反向翻三张")
	if main.is_page_turning(): await main._page_tween.finished


func _mouse(point: Vector2, button: MouseButton) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = shell.render_container.get_global_transform_with_canvas() * point
		event.global_position = event.position
		event.button_index = button
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame


func verify_return_and_recent() -> void:
	if main._can_park_tabletop_panels():
		main._park_tabletop_panels()
		await main._tabletop_park_tween.finished
	var board_slot: BoardSlot = main.front_row.get_squads()[0]
	var returned: OwnedCard = board_slot.squad_data.get_owned_card(board_slot.squad_data.horizontal_cards[0])
	await move_pointer(board_slot.get_primary_card_view().get_global_rect().get_center())
	await press_pointer(true)
	await move_pointer(pointer + Vector2(24, 4), true)
	check(shell.internal_viewport.gui_is_dragging(), "战场真实卡面启动原生拖拽")
	await move_pointer(Vector2(642, 680), true)
	await press_pointer(false)
	await create_timer(0.25).timeout
	check(main.recently_returned_owned_cards.has(returned), "书面回收记录真实卡牌")
	await _click(main.recent_bookmark_button)
	check_three_leaves(1, "蓝签正向翻三张")
	await main._page_tween.finished
	check(main.collection_bookmark_active and main.recent_left_page_art.is_visible_in_tree(), "真实书签切到最近使用页")
	check(main.recent_left_page_art.texture == main.RECENT_CARDS_LEFT_PAGE_TEXTURE
		and main.recent_right_page_art.texture == main.RECENT_CARDS_RIGHT_PAGE_TEXTURE, "最近页保留原有图案")
	check(is_instance_valid(main._find_collection_slot_for_owned_card(returned)), "最近页显示同一张返还实卡")
	await move_pointer(Vector2(100, 600))
	await verify_stack_pixels("09-recent")
	var slots: Array = main.collection_card_row.get_children()
	await _click(main.menu_bookmark_button)
	check_three_leaves(1, "红签带动三张纸与真实暂停页")
	main._page_tween.pause()
	main._page_turn_overlay.get_node("MovingPage").progress = 0.78
	await capture_book("10-menu-turn")
	main._page_tween.play()
	await main._page_tween.finished
	check(paused and main._escape_pause_menu.is_menu_open() and not main.collection_card_row.visible, "菜单落定时暂停并接管输入")
	await capture_book("11-menu")
	await press_key(KEY_ESCAPE)
	while main._escape_pause_menu.is_transitioning(): await process_frame
	check(not paused and main.collection_bookmark_active and main.collection_card_row.get_children() == slots,
		"Esc 返回最近页并归还原卡位")
	await _click(main.recent_bookmark_button)
	check_three_leaves(-1, "蓝签返回时反向翻三张")
	await main._page_tween.finished
	check(not main.collection_bookmark_active, "再次点击返回普通纸页")


func verify_interruptions() -> void:
	var model: Node3D = cover._model
	main.turn_collection_page(1)
	var target := main._get_collection_card_slots()[0] as Control
	main.set_world_view(main.WorldView.BATTLEFIELDS)
	var camera: Tween = main._view_tween
	camera.pause()
	camera.custom_step(0.18)
	check(cover._leaves.is_empty() and not main.is_page_turning() and main.collection_card_row.get_child(0) == target,
		"翻页中合书先收回目标实卡与网格")
	await capture_book("12-closing")
	var angle: float = cover._lid.rotation.z
	main.set_world_view(main.WorldView.COLLECTION)
	check(is_equal_approx(cover._lid.rotation.z, angle), "中途反向从原封面角度继续")
	await main._view_tween.finished
	check(cover._model == model and cover.openness == 1.0 and main.collection_card_row.get_child(0) == target
		and target.get_child(0)._drag_enabled, "重开复用实体、页码与拖放来源")
	main.set_world_view(main.WorldView.BATTLEFIELDS)
	await main._view_tween.finished
	check(not cover.visible and cover._view.render_target_update_mode == SubViewport.UPDATE_DISABLED
		and cover._snapshot.render_target_update_mode == SubViewport.UPDATE_DISABLED, "收起后两个书册视口均停绘")


func _run() -> void:
	create_timer(50).timeout.connect(func(): push_error("局内书册验证超时"); quit(1))
	DirAccess.make_dir_recursive_absolute(folder)
	shell = DISPLAY.instantiate()
	shell.run_slots.directory = folder
	main = shell.get_node("RenderContainer/InternalViewport/DesignCanvas/Main")
	main.run_save_path = folder.path_join("book.json")
	root.add_child(shell)
	shell.apply_display_mode(shell.DisplayMode.WINDOW_2K if "--2k" in OS.get_cmdline_user_args() else shell.DisplayMode.WINDOW_720P)
	await process_frame
	cover = main._collection_book
	maze = main.maze_controller
	_deal("loose_coins")
	await create_timer(0.4).timeout
	for index: int in 20:
		main.owned_card_collection.create_card(load("res://resources/cards/musketeer.tres"))
	main._sync_legacy_collection_cards()
	main._build_collection_cards()
	var owned: OwnedCard = main.owned_card_collection.find_first_by_definition(load("res://resources/cards/musketeer.tres"))
	main.front_row.add_squad(SquadData.from_owned_card(owned), 0)
	await verify_binding()
	var owned_before: Array = main.owned_card_collection.get_cards().duplicate()
	await verify_page_turn(true)
	await verify_page_turn(false)
	check(main.owned_card_collection.get_cards() == owned_before, "往返翻页不改变实际收藏及顺序")
	await verify_input()
	await verify_return_and_recent()
	await verify_interruptions()
	_deal("loose_coins")
	await create_timer(0.4).timeout
	main.set_world_view(main.WorldView.COLLECTION, false)
	await verify_resource_drag()
	await verify_spell_drag()
	check(main.save_run_to_path(main.run_save_path) == OK and main.load_run_from_path(main.run_save_path), "本局存读档恢复")
	paused = false
	shell.queue_free()
	await process_frame
	print("局内实体书：%d项检查，%d失败，预览 %s" % [assertions, failures, folder])
	quit(1 if failures else 0)
