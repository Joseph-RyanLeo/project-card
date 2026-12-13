extends SceneTree

## 经正式迷宫选路检查商店生成、持久化、回滚及面板刷新次数。
const MAIN := preload("res://scenes/Main.tscn")
const PROFILE := preload("res://tests/performance/profiled_main.gd")
var save_path := "/private/tmp/project-card-shop-open-regression-%d.json" % OS.get_process_id()
var checks := 0
var failures := 0
var main: Control

func _initialize() -> void:
	create_timer(60.0).timeout.connect(func(): push_error("商店回归超时"); quit(2))
	_run.call_deferred()

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + message)

func _run() -> void:
	main = MAIN.instantiate()
	main.set_script(PROFILE)
	main.short_maze_enabled = true
	main.run_save_path = save_path
	root.add_child(main)
	await process_frame
	var maze: ShortMazeController = main.maze_controller
	maze.new_run(1707)
	maze.run.skip_first_day_shop = false # 测试首日普通商店路径，不更改正式路线配置。
	check(maze.choose_talent("sentry_guard"), "选择天赋")
	for kind: String in ["free_event", "paid_event"]:
		check(maze.run.get_round_kind() == kind and not maze.run.paths.is_empty(), "进入" + kind)
		if maze.run.paths.is_empty(): quit(1); return
		check(maze.select_path(maze.run.paths[0].path_id) and maze.complete_event(false), "完成" + kind)
	check(maze.run.get_round_kind() == "shop" and not maze.run.paths.is_empty(), "到达正式商店选路")
	if maze.run.paths.is_empty() or maze.run.get_round_kind() != "shop": quit(1); return
	var path_id: String = maze.run.paths[0].path_id
	var original_shop: Dictionary = main.ordinary_shop_service.capture_state()
	var original_maze: Dictionary = maze.capture_state()
	var gold: int = main.run_reward_state.gold
	var weights: Dictionary = main.ordinary_shop_service.config.temporary_offer_weights.card_pack_count
	main.ordinary_shop_service.config.temporary_offer_weights.card_pack_count = {}
	check(not maze.select_path(path_id), "商品生成失败拒绝选路")
	check(main.ordinary_shop_service.capture_state() == original_shop and maze.capture_state() == original_maze and main.run_reward_state.gold == gold and not main.ordinary_shop_open, "生成失败回滚商品、随机状态、选路和资金")
	main.ordinary_shop_service.config.temporary_offer_weights.card_pack_count = weights
	main.run_save_path = "/private/tmp/project-card-shop-open-missing-%d/failed.json" % OS.get_process_id()
	check(not maze.select_path(path_id), "保存失败拒绝选路")
	check(main.ordinary_shop_service.capture_state() == original_shop and maze.capture_state() == original_maze and main.run_reward_state.gold == gold and not main.ordinary_shop_open, "保存失败回滚商品、随机状态、选路和资金")
	main.run_save_path = save_path
	main.diagnostic_samples.clear()
	check(maze.select_path(path_id), "真实选路生成并打开商店")
	var refreshes := 0
	for sample: Dictionary in main.diagnostic_samples:
		if sample.tag == "_refresh_ordinary_shop_panel": refreshes += 1
	print("SHOP_PATH_REFRESHES=", refreshes)
	check(refreshes == 1, "正式选路面板刷新一次")
	check(main.ordinary_shop_open and main.ordinary_shop_panel.visible and not main.ordinary_shop_service.offers.is_empty(), "打开并显示真实商品")
	check(main.run_reward_state.gold == gold, "进店不改变资金")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	check(saved.get("ordinary_shop_state", {}) == JSON.parse_string(JSON.stringify(main.ordinary_shop_service.capture_state())), "保存报价与随机状态一致")
	var offers: Dictionary = main.ordinary_shop_service.capture_state()
	main.ordinary_shop_open = false
	main.diagnostic_samples.clear()
	maze.enter_selected_shop()
	refreshes = 0
	for sample: Dictionary in main.diagnostic_samples:
		if sample.tag == "_refresh_ordinary_shop_panel": refreshes += 1
	check(main.ordinary_shop_open and refreshes == 1 and main.ordinary_shop_service.capture_state() == offers, "重新打开已有报价只刷新一次且不重抽")
	main.queue_free()
	await process_frame
	await _test_standalone()
	print("商店打开回归：%d项，%d失败" % [checks, failures])
	quit(failures)

func _test_standalone() -> void:
	main = MAIN.instantiate()
	main.set_script(PROFILE)
	main.short_maze_enabled = false
	main.run_save_path = save_path
	root.add_child(main)
	await process_frame
	main.ordinary_shop_service.offers.clear()
	var before: Dictionary = main.ordinary_shop_service.capture_state()
	var weights: Dictionary = main.ordinary_shop_service.config.temporary_offer_weights.card_pack_count
	main.ordinary_shop_service.config.temporary_offer_weights.card_pack_count = {}
	main._toggle_ordinary_shop()
	check(main.ordinary_shop_service.capture_state() == before and main.ordinary_shop_status.text.contains("无法生成"), "无迷宫生成失败保留报价和随机状态并显示提示")
	main._toggle_ordinary_shop()
	main.ordinary_shop_service.config.temporary_offer_weights.card_pack_count = weights
	main.diagnostic_samples.clear()
	main._toggle_ordinary_shop()
	var refreshes := 0
	for sample: Dictionary in main.diagnostic_samples:
		if sample.tag == "_refresh_ordinary_shop_panel": refreshes += 1
	check(main.ordinary_shop_open and not main.ordinary_shop_service.offers.is_empty() and refreshes == 1, "无迷宫新商店打开只刷新一次")
	main.run_reward_state.gold = 500
	var price: int = main.ordinary_shop_service.refresh_price()
	var previous: Dictionary = main.ordinary_shop_service.capture_state()
	main._refresh_ordinary_shop()
	check(main.run_reward_state.gold == 500 - price and main.ordinary_shop_service.refresh_count == int(previous.refresh_count) + 1 and main.ordinary_shop_service.capture_state().rng_state != previous.rng_state, "付费刷新保持扣款、计数与随机推进")
	main._start_new_ordinary_shop()
	check(main.ordinary_shop_service.refresh_count == 0 and not main.ordinary_shop_service.offers.is_empty() and FileAccess.file_exists(save_path), "开发者新报价仍生成并保存")
	main.queue_free()
	await process_frame
