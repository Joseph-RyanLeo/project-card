extends "res://tests/d2_7_shop_presentation_test.gd"

const Inventory = preload("res://scripts/data/emblem_sticker_inventory.gd")
const Grid = preload("res://scripts/ui/emblem_library_grid.gd")

func move(point: Vector2) -> void:
	Input.warp_mouse(shell.render_container.get_global_transform_with_canvas() * point)
	await super.move(point)

func _run() -> void:
	create_timer(90.0).timeout.connect(func(): push_error("纸面库存交互验收超时"); quit(1))
	shell = DISPLAY.instantiate()
	shell.get_node("RenderContainer/InternalViewport/DesignCanvas/Main").short_maze_enabled = false
	root.add_child(shell)
	shell.apply_display_mode(DisplayScript.DisplayMode.WINDOW_2K)
	await create_timer(0.7).timeout
	main = shell.main_screen
	main.run_save_path = "/private/tmp/project-card-toolbox-overflow-save.json"
	var bag := main.emblem_library as EmblemLibraryView
	main.set_world_view(main.WorldView.BATTLEFIELDS, false)
	await process_frame
	check(main.find_child("ToolboxLauncher", true, false) == null, "普通上半战场不创建工具箱缩略入口")
	main.set_world_view(main.WorldView.COLLECTION, false)
	await process_frame
	var original_position := bag.position
	var original_scale := bag.scale
	await click(bag.get_receipt_canvas_rect(&"").get_center())
	check(is_instance_valid(main._toolbox_overlay), "收藏页可直接点击原工具箱独立展开")
	var opening := main._toolbox_tween as Tween
	check(is_instance_valid(opening) and bag.scale != Vector2(4, 4) and not bag._drag_enabled, "点击后从原倍率开始平滑展开，移动期间不启用贴纸拖拽")
	if is_instance_valid(opening):
		opening.pause()
		opening.custom_step(main.TOOLBOX_OPEN_SECONDS * 0.40)
		check(bag.scale.x > original_scale.x and bag.scale.x < 4.0 and bag.position != main.TOOLBOX_OPEN_POSITION, "真实Tween中途同时具有过渡位置与过渡缩放")
		await capture("toolbox-opening-middle")
	var expanded_scale := bag.scale
	await click(main._toolbox_overlay.get_node("CloseToolbox").get_global_rect().get_center())
	var closing := main._toolbox_tween as Tween
	check(is_instance_valid(closing) and main._toolbox_closing and is_instance_valid(main._toolbox_overlay) and not bag._drag_enabled, "收起按钮启动返回动画，不立即重挂或启用贴纸交互")
	if is_instance_valid(closing):
		closing.pause()
		closing.custom_step(main.TOOLBOX_OPEN_SECONDS * 0.40)
		check(bag.scale.x > original_scale.x and bag.scale.x < expanded_scale.x and bag.get_parent() == main._toolbox_overlay, "收起中途平滑缩小，工具箱仍留在演出层")
		await capture("toolbox-closing-middle")
		await key(KEY_ESCAPE)
		check(main._toolbox_tween == closing, "收起中再次按Esc不会重启动画")
		closing.custom_step(main.TOOLBOX_OPEN_SECONDS)
	await process_frame
	check(bag.position == original_position and bag.scale == original_scale and not is_instance_valid(main._toolbox_tween) and not is_instance_valid(main._toolbox_overlay), "收起动画结束后准确恢复原父节点、位置和倍率")
	await click(bag.get_receipt_canvas_rect(&"").get_center())
	main._close_toolbox_inspection()
	main.set_world_view(main.WorldView.BATTLEFIELDS, false)
	await create_timer(main.TOOLBOX_OPEN_SECONDS + 0.05).timeout
	check(not is_instance_valid(main._toolbox_overlay) and bag.position == original_position and bag.scale == original_scale, "收起期间切换界面立即清理补间，不会留下迟到位移或重复工具箱")
	main.set_world_view(main.WorldView.COLLECTION, false)
	main.run_reward_state.gold = 1000
	main._toggle_ordinary_shop()
	await create_timer(0.5).timeout
	check(main.find_child("ToolboxLauncher", true, false) == null, "商店不再保留工具箱缩略入口")
	var scattered := _layout(true)
	check(bag.restore_inventory_state(scattered), "建立分散的真实纸面贴纸库存")
	_set_offer()
	check(_tile(0).get_meta("purchase_enabled"), "购买资格不读取贴纸纸面位置或剩余空间")
	var before_rng: int = main.ordinary_shop_service.rng.state
	var old_positions := bag.get_inventory_state()
	var ids: Array[StringName] = main._buy_shop_sticker_pack(0, main.ordinary_shop_service.offers[0])
	check(ids.size() == 5 and main.run_reward_state.gold == 985, "纸面已有贴纸时仍购买并获得完整五枚")
	check(ids.all(func(id: StringName): return bag.get_inventory_item(id).has("paper_position")), "新贴纸全部拥有永久纸面位置，无临时库存分类")
	check(main.ordinary_shop_service.rng.state == before_rng, "分散摆放不重新抽取商品内容或消耗玩法随机流")
	check(bag.get_inventory_state().slice(0, old_positions.size()) == old_positions, "新贴纸接收不移动或重排任何原有实例")
	check(bag.restore_inventory_state(_layout(false)), "建立超过旧容量的大量纸面库存")
	_set_offer()
	var count_before := bag.get_inventory_state().size()
	await click(_tile(0).get_global_rect().get_center())
	await create_timer(0.35).timeout
	check(main.run_reward_state.gold == 970 and bag.get_inventory_state().size() == count_before + 5 and is_instance_valid(main._sticker_pack_opening), "大量库存时真实点击仍购买并启动开包，不丢失五枚奖励")
	var received := bag.get_inventory_state().slice(count_before)
	check(received.size() == 5 and received.all(func(item: Dictionary): return item.has("paper_position")), "五枚奖励直接保存为纸面实例")
	var sequence = main._sticker_pack_opening
	sequence._auto_advance = true
	sequence._click_speed.speed = 8.0
	sequence.auto_peel()
	for frame: int in 500:
		if not is_instance_valid(main._sticker_pack_opening): break
		await process_frame
	check(not is_instance_valid(main._sticker_pack_opening) and bag.get_inventory_state().size() == count_before + 5, "开包演出完整飞向纸面，结束后全部奖励继续保留")
	main._open_toolbox_inspection()
	check(bag.scale.x < 4.0, "同一贴纸页从书中原布局平滑展开")
	await create_timer(main.TOOLBOX_OPEN_SECONDS + 0.05).timeout
	check(is_instance_valid(main._toolbox_overlay) and bag._drag_enabled and bag.scale == Vector2(4, 4), "独立纸面在左侧4倍展开并启用拖拽")
	check(not bag._grid.has_node("GridCells"), "展开的纸面不再创建格子底图")
	await capture("toolbox-paper")
	await _check_dropped_feedback(bag)
	var top_state: Dictionary = bag.get_inventory_state().back()
	var top_id := StringName(String(top_state.instance_id))
	var source := _entry(top_id)
	var start := source.get_global_rect().get_center()
	var end := bag._grid.get_global_transform_with_canvas() * Vector2(35, 95)
	await _drag(start, end)
	check(bag.get_inventory_item(top_id).paper_position == [28.0, 88.0] and bag.get_inventory_state().back().instance_id == top_state.instance_id, "原生拖拽可放到已有贴纸上并把移动实例放到最上层：实际%s" % [bag.get_inventory_item(top_id).paper_position])
	var ordinary: Dictionary = received[1]
	var carry_entry := _entry(StringName(String(ordinary.instance_id)))
	var carry := carry_entry._build_drag_data(carry_entry.size * 0.5, false)
	main._on_click_carry_requested(carry, carry_entry.get_global_rect().get_center())
	var paper_pointer := bag._grid.get_global_transform_with_canvas() * Vector2(45, 95)
	main._commit_click_carry(paper_pointer)
	check(bag.get_inventory_item(StringName(String(ordinary.instance_id))).paper_position == [38.0, 88.0], "点击携带与原生拖拽共用自由纸面坐标和真实实例")
	var snapshot := bag.get_inventory_state()
	check(main.save_run_to_path(main.run_save_path) == OK, "纸面位置、叠放顺序与真实身份可共同保存")
	main._close_toolbox_inspection()
	await create_timer(main.TOOLBOX_OPEN_SECONDS + 0.05).timeout
	check(bag.get_parent() == main._emblem_library_parent and not bag._drag_enabled, "收起贴纸页恢复书中原父节点与布局")
	check(main.load_run_from_path(main.run_save_path), "包含大量重叠贴纸的存档可恢复")
	check(JSON.stringify(bag.get_inventory_state()) == JSON.stringify(snapshot), "读档保留手动位置与叠放顺序，不自动重排")
	_set_offer()
	var before := bag.get_inventory_state()
	var gold: int = main.run_reward_state.gold
	var instance_sequence: int = main._next_developer_emblem_instance
	main.run_save_path = "/private/tmp/project-card-missing-toolbox-directory/state.json"
	var failed: Array[StringName] = main._buy_shop_sticker_pack(0, main.ordinary_shop_service.offers[0])
	check(failed.is_empty() and bag.get_inventory_state() == before and main.run_reward_state.gold == gold and main._next_developer_emblem_instance == instance_sequence and not main.ordinary_shop_service.offers[0].get("sold", false), "保存失败回滚全部纸面实例、位置、层级、金币和实例序号")
	main.run_save_path = "/private/tmp/project-card-toolbox-overflow-save.json"
	main.ordinary_shop_open = true
	main._toggle_ordinary_shop()
	await create_timer(0.3).timeout
	check(not main.ordinary_shop_open and not main._hero_speech.is_confirming(main.find_child("LeaveShopButton", true, false)) and bag.get_inventory_state() == before and main.run_reward_state.gold == gold, "一次离店直接保留全部贴纸，无临时丢弃提示或销毁")
	var maze := ShortMazeController.new()
	main.add_child(maze)
	main.maze_controller = maze
	check(maze.initialize(main), "初始化真实迷宫流程验证事件与结算退出")
	check(maze.hero.choose_talent("sentry_guard"), "首级天赋完成后显示真实事件按钮")
	maze.run.initialize(43)
	maze.run.round_index = 0
	maze.run.step = ShortMazeRunState.Step.EVENT
	for event: Dictionary in maze.content.free_events:
		if event.reward == "emblem": maze.run.selected_path = event.duplicate(true); break
	bag.restore_inventory_state(_layout(false))
	count_before = bag.get_inventory_state().size()
	check(maze.complete_event() and maze.run.step == ShortMazeRunState.Step.EVENT and maze.run.selected_path.get("reward_claimed", false) and bag.get_inventory_state().size() == count_before + 1, "事件奖励完整进入纸面并停留领取结果页，不受旧容量限制")
	check(main.find_child("ToolboxLauncher", true, false) == null, "事件界面不保留旧工具箱缩略入口")
	await process_frame
	if is_instance_valid(maze._event_table._text_reveal): maze._event_table._text_reveal.custom_step(30.0)
	await process_frame
	before = bag.get_inventory_state()
	check(maze.complete_event() and maze.run.step == ShortMazeRunState.Step.CHOOSING and bag.get_inventory_state() == before, "领取后一次继续即离开事件，原有与奖励贴纸全部保留")
	bag.receive_stickers([{"instance_id": "result_retained", "emblem_id": "火把"}])
	maze.hero.pending_talent_levels.clear()
	main._last_battle_settlement_result = {"success": true}
	main.current_phase = main.GamePhase.RESULT
	maze.run.round_index = 3
	maze.run.paths.clear()
	maze.run.selected_path = maze.content.enemies[0].duplicate(true)
	maze.run.selected_path["battle_seed"] = 123
	maze.run.step = ShortMazeRunState.Step.BATTLE_ACTIVE
	maze.run.settle_battle(true)
	before = bag.get_inventory_state()
	check(maze.continue_after_battle(), "战斗结算一次继续即可推进，无库存丢弃确认")
	await process_frame
	check(main.current_phase == main.GamePhase.PREPARE and maze.run.day == 2 and bag.get_inventory_state() == before, "下一天完整保留全部纸面贴纸与自由位置")
	main._close_toolbox_inspection(false)
	DirAccess.remove_absolute(main.run_save_path)
	shell.queue_free()
	await process_frame
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw
	print("Paper toolbox failures: ", failures)
	quit(1 if failures else 0)

func _set_offer() -> void:
	main.ordinary_shop_service.offers.clear()
	main.ordinary_shop_service.offers.append({"kind": "sticker_pack", "price": 15, "offer_id": "overflow_%d" % Time.get_ticks_usec(), "stickers": [{"id": "光贴纸", "target": "rune"}, {"id": "火把"}, {"id": "长剑"}, {"id": "面包"}, {"id": "火把"}]})
	main._refresh_ordinary_shop_panel()

func _layout(scattered: bool) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	for index: int in (14 if scattered else 64):
		var point := Inventory.clamp_position(Vector2(15 + index % 8 * 20, 14 + index / 8 * 14), Vector2(14, 14))
		items.append({"instance_id": "full_%d" % index, "emblem_id": "火把", "paper_position": [point.x, point.y]})
	return items

func _entry(id: StringName) -> EmblemLibraryEntry:
	for entry: EmblemLibraryEntry in main.emblem_library._entries:
		if StringName(String(entry.definition.returned_state.instance_id)) == id: return entry
	return null

func _check_dropped_feedback(bag: EmblemLibraryView) -> void:
	var original := bag.get_inventory_state()
	check(bag.restore_inventory_state([
		{"instance_id": "overlap_a", "emblem_id": "火把", "paper_position": [25, 108]},
		{"instance_id": "overlap_b", "emblem_id": "长剑", "paper_position": [32, 108]},
	]), "建立两枚部分重叠的真实纸面贴纸")
	var grid_transform := bag._grid.get_global_transform_with_canvas()
	var drop_origin := Vector2(11, 98)
	var first := _entry(&"overlap_a")
	var second := _entry(&"overlap_b")
	check(first.get_index() < second.get_index(), "初始重叠显示顺序可供真实鼠标检验")
	var exposed := grid_transform * (drop_origin + Vector2(17, 17))
	await move(exposed)
	await create_timer(EquipmentIndicator.HOVER_LIFT_DURATION + 0.05).timeout
	var rest := (first.size - first._icon.size) * 0.5
	check(is_equal_approx(rest.y - first._icon.position.y, first.DROP_HOVER_LIFT) and first.DROP_HOVER_LIFT == 1.0, "纸面贴纸悬停只抬升一个原生像素")
	await click(exposed)
	check(main._click_carry_data.get("source_entry") == first and first.get_index() > second.get_index(), "点击下层贴纸露出的部分后，它立即移到叠放最上方")
	check(is_instance_valid(main._click_carry_preview) and main._click_carry_preview.get_parent() == main._click_carry_layer and main._click_carry_layer.z_index > main._toolbox_overlay.z_index, "点击携带的贴纸预览高于工具箱和全部纸面贴纸")
	await key(KEY_ESCAPE)
	check(_entry(&"overlap_a").visible and main._click_carry_data.is_empty(), "取消携带后贴纸恢复显示，实例不消耗")
	check(bag.move_sticker(&"overlap_a", Vector2(25, 108)), "成功放置同一位置也可保存新的叠放顺序")
	first = _entry(&"overlap_a")
	second = _entry(&"overlap_b")
	await process_frame
	var overlap := grid_transform * (drop_origin + Vector2(24, 17))
	await click(overlap)
	check(main._click_carry_data.get("source_entry") == first, "重叠处再次点击命中最近操作的贴纸")
	await key(KEY_ESCAPE)
	# 另一枚从右侧露出的部分拖动到交叠区，落下后仍应在最前面。
	await _drag(grid_transform * (drop_origin + Vector2(33, 17)), grid_transform * (drop_origin + Vector2(20, 18)), true)
	first = _entry(&"overlap_a")
	second = _entry(&"overlap_b")
	check(bag.get_inventory_state().back().instance_id == "overlap_b" and second.get_index() > first.get_index(), "原生拖拽放下并重建纸面后，刚拖动的贴纸仍在最上层")
	bag.set_scraper_count(main.scraper_count)
	bag._refresh_entries()
	check(_entry(&"overlap_b").get_index() > _entry(&"overlap_a").get_index(), "普通界面刷新不会恢复成旧的获得顺序")
	await capture("toolbox-overlap-front")
	check(bag.restore_inventory_state(original), "交互验证结束恢复原库存与纸面位置")


func _drag(from: Vector2, to: Vector2, verify_preview: bool = false) -> void:
	await move(from)
	var down := InputEventMouseButton.new()
	down.position = shell.render_container.get_global_transform_with_canvas() * from
	down.global_position = down.position
	down.button_index = MOUSE_BUTTON_LEFT
	down.button_mask = MOUSE_BUTTON_MASK_LEFT
	down.pressed = true
	root.push_input(down, true)
	for step: int in range(1, 9):
		var motion := InputEventMouseMotion.new()
		motion.position = shell.render_container.get_global_transform_with_canvas() * from.lerp(to, float(step) / 8.0)
		motion.relative = shell.render_container.get_global_transform_with_canvas().basis_xform((to - from) / 8.0)
		motion.global_position = motion.position
		Input.warp_mouse(motion.position)
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion, true)
		await process_frame
	if verify_preview:
		var data: Variant = main.get_viewport().gui_get_drag_data()
		var preview: Control = data.get("drag_visual") if data is Dictionary else null
		check(is_instance_valid(preview) and not preview.z_as_relative and preview.z_index == 4096, "原生拖拽时的贴纸预览独立绘制在全部纸面贴纸上方")
	var up := InputEventMouseButton.new()
	up.position = shell.render_container.get_global_transform_with_canvas() * to
	up.global_position = up.position
	up.button_index = MOUSE_BUTTON_LEFT
	root.push_input(up, true)
	await process_frame
	await process_frame
	await process_frame
