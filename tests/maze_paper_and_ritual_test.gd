extends "res://tests/sentry_carry_input_test.gd"

## 用真实输入验证七级柱座和书右侧的纸页。可选 -- --capture=/private/tmp/已有目录。
func _initialize() -> void:
	create_timer(48).timeout.connect(func(): quit(2))
	_run.call_deferred()


func _snapshot(file: String) -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture="):
			await RenderingServer.frame_post_draw
			shell.internal_viewport.get_texture().get_image().save_png(argument.trim_prefix("--capture=").path_join(file + ".png"))


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("SKIP: 纸面与柱座拖放检查需要窗口")
		quit()
		return
	shell = DISPLAY.instantiate()
	shell.run_slots.directory = "/private/tmp/maze-paper-ritual-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(shell.run_slots.directory)
	main = shell.get_node("RenderContainer/InternalViewport/DesignCanvas/Main")
	main.run_save_path = shell.run_slots.directory.path_join("run.json")
	main.initialize_maze_run_on_ready = false
	root.add_child(shell)
	shell.apply_display_mode(shell.DisplayMode.WINDOW_720P)
	shell.get_node("WindowCanvas/DisplayModePanel").hide()
	await create_timer(0.4).timeout
	var maze: ShortMazeController = main.maze_controller
	maze.new_run(1707)
	check(maze.choose_talent("sentry_guard"), "选择哨位天赋")
	var first: String = maze.stock[0].instance_id
	check(not maze.drop_sentry(first, "upper_right"), "未选至高天时柱座保持锁定")
	maze.hero.grant_experience("paper_fixture", 42)
	check(maze.choose_talent("sentry_needle") and maze.choose_talent("firmament_blessing"), "七级可选至高天")
	maze._add_sentry()
	var second: String = maze.stock[1].instance_id
	maze.refresh()
	main.set_world_view(main.WorldView.COLLECTION, false)
	await create_timer(0.5).timeout
	await park_panels()
	var light: Control = main.world_content.get_node("WoodWorld")
	light.set_period(1, false, "spirit_stained_forest")
	await create_timer(0.35).timeout
	var day: Color = view_for(first)._indicator_visual.self_modulate
	light.set_period(3, false, "spirit_stained_forest")
	await create_timer(0.35).timeout
	check(view_for(first)._indicator_visual.self_modulate != day, "库存哨位响应全桌昼夜灯光")
	light.set_period(1, false, "spirit_stained_forest")
	await create_timer(0.35).timeout
	var gold: int = main.run_reward_state.gold
	var bag: EmblemLibraryView = main.emblem_library
	var count := bag.get_inventory_state().size()
	await place(first, zone_center("upper_right"), "点按")
	check(maze.stock[0].get("ritual_base") == "upper_right" and not maze.can_drop_sentry(second, "upper_right"), "右上基座只接收一枚哨位")
	await place(second, zone_center("lower_left"), "长按")
	check(maze.stock[1].get("ritual_base") == "lower_left", "左下基座可长按放置")
	check(maze.stock.size() == 2 and maze.deployed.is_empty() and main.run_reward_state.gold == gold and bag.get_inventory_state().size() == count, "两个基座放满不耗哨位、不结算奖励")
	await _snapshot("filled")
	check(main.load_run_from_path(main.run_save_path) and maze.stock[0].get("ritual_base") == "upper_right" and maze.stock[1].get("ritual_base") == "lower_left", "真实读档恢复两个基座")
	main.set_world_view(main.WorldView.COLLECTION, false)
	await create_timer(0.4).timeout
	await park_panels()
	await place(second, zone_center("stock"), "点按")
	check(not maze.stock[1].has("ritual_base"), "基座上的原哨位可取回")
	await place(first, zone_center("front"), "点按")
	check(maze.deployed.size() == 1 and not maze.deployed[0].has("ritual_base"), "可从柱座转入战场")
	await place(first, zone_center("stock") + Vector2(58, 28), "点按")
	var owned: OwnedCard
	var source: CardView
	for slot: Control in main._get_collection_card_slots():
		var candidate: OwnedCard = slot.get_meta("owned_card", null)
		if candidate != null and candidate.card_data.card_type == CardData.CardType.MINION:
			owned = candidate
			source = slot.get_child(0)
			break
	check(owned != null, "取得收藏册的随从牌")
	main.scraper_count = 4
	bag.set_scraper_count(4)
	check(bag.receive_stickers([{"instance_id": "torch_a", "emblem_id": "火把"}, {"instance_id": "torch_b", "emblem_id": "火把"}, {"instance_id": "light", "emblem_id": "光贴纸"}]), "奖励进入同一张纸")
	check(bag.get_receipt_canvas_rect(&"torch_a").get_center().x > 1060, "收起时奖励飞向外露纸角")
	var pocket := bag.get_parent() as Control
	check(pocket.get_parent() == main.get_node("%BookPanel") and pocket.clip_contents and pocket.position.x > main.COLLECTION_RIGHT_PAGE_POSITION.x + main.COLLECTION_PAGE_SIZE.x and bag.position.x < 0, "纸角位于右页纸叠内侧，书页裁切遮住其余区域")
	for tray: Control in main.find_children("TableTray", "TextureRect", true, false):
		if tray.is_visible_in_tree():
			check(tray.get_node("ContactShadow").size == tray.size, "读档重建的事件板投影与托盘逻辑尺寸一致")
	var tip := bag.get_global_transform_with_canvas() * Vector2(bag.size.x, 0)
	var tail := bag.get_global_transform_with_canvas() * bag.size
	check(tip.x - pocket.global_position.x < 51 and tail.x < pocket.global_position.x, "仅右上角露出，右下角夹入页内")
	await _snapshot("book")
	await click(bag.get_receipt_canvas_rect(&"torch_a").get_center())
	await create_timer(0.4).timeout
	check(is_instance_valid(main._toolbox_overlay), "点书边外露纸角可单独整理")
	main._close_toolbox_inspection(false)
	main._open_card_inspection(owned.card_data, owned, source)
	await create_timer(0.5).timeout
	await _snapshot("folded")
	await click(bag.get_global_transform_with_canvas() * Vector2(7, 56))
	await create_timer(0.4).timeout
	check(main._inspection_library_expanded and bag._drag_enabled and bag._scraper.enabled, "点检视右侧纸边抽出，刮刀可以使用")
	await _snapshot("paper")
	var target := bag.get_global_transform_with_canvas() * Vector2(58, 49)
	for id: StringName in [&"torch_a", &"torch_b"]:
		await click(bag.get_item_canvas_rect(id).get_center())
		check(not main._click_carry_data.is_empty(), "点击拾起纸面贴纸")
		await click(target)
		await create_timer(0.32).timeout
		check(bag.get_item_canvas_rect(id).get_center().distance_to(target) < 8.0, "贴纸按鼠标位置落纸，不吸附格子")
	await _snapshot("stack")
	check(bag.get_inventory_item(&"torch_a").paper_position == bag.get_inventory_item(&"torch_b").paper_position, "两张贴纸可以叠放")
	main._close_card_inspection(true)
	await process_frame
	check(bag._tucked and bag.position == main.TOOLBOX_POSITION and bag.rotation > 0.0, "合起后重新夹回右页")
	await move(Vector2(640, 352))
	await create_timer(0.5).timeout
	main._on_escape_pause_menu_requested()
	await create_timer(1.2).timeout
	check(main.battle_seed_panel.is_visible_in_tree() and main.battle_seed_title.text.contains("1707")
		and not main.battle_seed_spin.is_visible_in_tree(), "正式局 Esc 首页显示真实随机种子，保留路径确定的结果")
	main._close_escape_pause_menu(false)
	await create_timer(0.6).timeout
	check(not main.battle_seed_panel.is_visible_in_tree(), "退出菜单后桌面不显示随机种子")
	print("Maze Arcana ", assertions, " 项，失败 ", failures)
	await create_timer(0.45).timeout
	shell.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures else 0)
