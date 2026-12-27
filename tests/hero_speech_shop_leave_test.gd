extends "res://tests/sticker_toolbox_overflow_test.gd"

## 真实离店按钮、通用英雄台词与存档事务；无限纸面库存不再触发丢弃确认。
var assertions := 0


func check(condition: bool, message: String) -> void:
	assertions += 1
	super.check(condition, message)


func click(point: Vector2, button: int = MOUSE_BUTTON_LEFT) -> void:
	if DisplayServer.get_name() != "headless": Input.warp_mouse(shell.render_container.get_global_transform_with_canvas() * point)
	await super.click(point, button)


func _run() -> void:
	create_timer(80).timeout.connect(func(): push_error("纸面库存离场验收超时"); quit(1))
	shell = DISPLAY.instantiate()
	main = shell.get_node("RenderContainer/InternalViewport/DesignCanvas/Main")
	main.short_maze_enabled = false
	main.run_save_path = "/private/tmp/project-card-hero-speech-run.json"
	root.add_child(shell)
	shell.apply_display_mode(DisplayScript.DisplayMode.WINDOW_720P)
	await create_timer(0.7).timeout
	main._toggle_ordinary_shop()
	await create_timer(0.5).timeout
	var leave: Button = main.find_child("LeaveShopButton", true, false)
	var speech = main._hero_speech
	var bag := main.emblem_library as EmblemLibraryView
	check(not speech.visible, "英雄默认不显示空白气泡")
	check(bag.restore_inventory_state(_layout(false)), "建立大量可重叠纸面库存")
	bag.receive_stickers([{"instance_id": "hero_speech_retained", "emblem_id": "火把"}])
	var inventory := bag.get_inventory_state()
	var gold: int = main.run_reward_state.gold
	var rng_state: int = main.ordinary_shop_service.rng.state
	await click(leave.get_global_rect().get_center())
	await create_timer(0.4).timeout
	check(not main.ordinary_shop_open and not speech.is_confirming(leave), "大量库存时一次真实点击即可离店，无贴纸丢弃确认")
	check(main.find_child("TemporaryStickerDiscardConfirmation", true, false) == null and not speech.visible, "离店不显示旧临时丢弃对话或英雄提示")
	check(bag.get_inventory_state() == inventory and main.run_reward_state.gold == gold and main.ordinary_shop_service.rng.state == rng_state, "离店完整保留纸面库存、金币和商店随机流")
	main.hero_say("所有贴纸都已经收好，我们继续前往迷宫深处")
	check(speech.size.x == 178 and speech.size.y < 142 and speech._background.texture.resource_path == "res://assets/ui/hero/speech_bubble.png", "通用台词保留用户178px宽底板并按行数收紧高度")
	check(speech.mouse_filter == Control.MOUSE_FILTER_IGNORE and speech.text_label.mouse_filter == Control.MOUSE_FILTER_IGNORE, "气泡和文字都不阻挡原有操作")
	check(speech.get_rect().end.y < main.player_avatar_button.get_global_rect().position.y + speech.HEAD_INSET and Rect2(Vector2.ZERO, main.size).encloses(speech.get_rect()), "气泡默认朝上并保持在720p画布内")
	await capture("hero-speech-720p")
	for mode: int in [DisplayScript.DisplayMode.WINDOW_1080P, DisplayScript.DisplayMode.WINDOW_2K]:
		shell.apply_display_mode(mode)
		await process_frame
		check(speech.size.x == 178 and speech.size.y < 142 and Rect2(Vector2.ZERO, main.size).encloses(speech.get_rect()), "切换窗口尺寸仍保持原生气泡与英雄锚点")
	await capture("hero-speech-2k")
	shell.apply_display_mode(DisplayScript.DisplayMode.WINDOW_720P)
	main.hero_say("我会在这里等你。", 0.1)
	check(speech.text_label.text == "我会在这里等你。" and not speech.is_confirming(leave), "通用英雄台词继续可用，不引入库存离场确认")
	await create_timer(0.1 + speech.FADE_SECONDS + 0.08).timeout
	check(not speech.visible, "通用台词同样按时渐隐收起")
	main._toggle_ordinary_shop()
	await create_timer(0.5).timeout
	main.run_save_path = "/private/tmp/project-card-hero-speech-no-directory/run.json"
	await click(leave.get_global_rect().get_center())
	check(main.ordinary_shop_open and bag.get_inventory_state() == inventory and not speech.is_confirming(leave), "一次离店保存失败时保留商店与完整纸面库存")
	main.run_save_path = "/private/tmp/project-card-hero-speech-run.json"
	await create_timer(0.5).timeout
	await click(leave.get_global_rect().get_center())
	await create_timer(0.4).timeout
	check(not main.ordinary_shop_open and not speech.is_confirming(leave) and bag.get_inventory_state() == inventory and main.run_reward_state.gold == gold, "修正保存路径后一次重试即可离店，所有贴纸继续保存")
	await _check_maze_leave()
	shell.queue_free()
	await process_frame
	print("纸面库存与离店：%d项，%d失败" % [assertions, failures])
	quit(1 if failures else 0)


func _check_maze_leave() -> void:
	var maze := ShortMazeController.new()
	main.add_child(maze)
	main.maze_controller = maze
	check(maze.initialize(main), "建立正式短迷宫流程")
	maze.run.initialize(45)
	maze.run.round_index = 2
	maze.run.step = ShortMazeRunState.Step.EVENT
	main.emblem_library.receive_stickers([{"instance_id": "maze_speech_retained", "emblem_id": "火把"}])
	var inventory: Array = main.emblem_library.get_inventory_state()
	main._toggle_ordinary_shop()
	await create_timer(0.5).timeout
	var leave: Button = main.find_child("LeaveShopButton", true, false)
	await click(leave.get_global_rect().get_center())
	await create_timer(0.4).timeout
	check(not main.ordinary_shop_open and not main._hero_speech.is_confirming(leave) and maze.run.step == ShortMazeRunState.Step.CHOOSING, "正式迷宫一次离店就沿原保存事务推进路径，无丢弃确认")
	check(main.emblem_library.get_inventory_state() == inventory, "正式迷宫离店保留全部贴纸及纸面叠放状态")
