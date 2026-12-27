extends SceneTree

## 真实窗口诊断：正式收藏、商店和拖放路径；仅测试夹具增加计时，不接入正常游戏。
const DISPLAY = preload("res://scenes/GameDisplay.tscn")
const DisplayScript = preload("res://scripts/ui/game_display.gd")
const COLLECTION_TARGET: int = 72 # 本轮伙伴反馈的收藏卡数量
const FIXTURE_SEED: int = 1331915 # 固定收藏和资源实例的初始化随机序列
const FRAME_SETTLE_WAIT: float = 0.4 # 等待布局和抬起动画稳定后的采样间隔
const PAGE_SETTLE_WAIT: float = 0.55 # 两次翻页之间等待动画完成的间隔
const DRAG_STEPS: int = 70 # 每次横穿战场提交的鼠标移动次数
const DRAG_REPEATS: int = 3 # 对同种卡牌横穿战场的次数
const TEST_TIMEOUT: float = 150.0 # 整个真实窗口测试的最长等待秒数
var shell: Control
var main: Control
var frames: Array[Dictionary] = []
var stage := "startup"
var previous_usec := 0
var operations: Array[Dictionary] = []
var rows: Array[Node] = []
var failures := 0
var output_path := "/private/tmp/project-card-ui-performance-local.json"
var save_path := "/private/tmp/project-card-ui-performance-save.json"
var use_2k := false
var legacy_extras := false
var page_repeats := 1
var page_only := false
var page_pointer := false
var resource_fixture := false

func _initialize() -> void:
	process_frame.connect(record_frame)
	run.call_deferred()

func record_frame() -> void:
	var now := Time.get_ticks_usec()
	if previous_usec > 0:
		frames.append({"stage": stage, "wall_ms": (now - previous_usec) / 1000.0, "frame": Engine.get_process_frames(), "draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), "nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT)})
	previous_usec = now

func mark(value: String) -> void:
	stage = value
	if page_pointer: return
	main.diagnostic_stage = value
	for row: Node in rows: row.diagnostic_stage = value
	print("PERF_STAGE ", stage)

func move(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = shell.render_container.get_global_transform_with_canvas() * point
	event.global_position = event.position
	var began := Time.get_ticks_usec()
	root.push_input(event, true)
	operations.append({"stage": stage, "tag": "mouse_motion", "cpu_ms": (Time.get_ticks_usec() - began) / 1000.0})
	await process_frame

func first_draw(tag: String, began: int) -> void:
	await RenderingServer.frame_post_draw
	operations.append({"stage": stage, "tag": tag, "to_draw_ms": (Time.get_ticks_usec() - began) / 1000.0})

func run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output_path = arg.trim_prefix("--output=")
		elif arg.begins_with("--save="): save_path = arg.trim_prefix("--save=")
		elif arg == "--2k": use_2k = true
		elif arg == "--legacy-extras": legacy_extras = true
		elif arg == "--page-only": page_only = true
		elif arg == "--page-pointer": page_pointer = true
		elif arg == "--resource-fixture": resource_fixture = true
		elif arg.begins_with("--page-repeats="): page_repeats = maxi(1, int(arg.trim_prefix("--page-repeats=")))
	output_path = output_path.simplify_path()
	save_path = save_path.simplify_path()
	if DisplayServer.get_name() == "headless":
		push_error("界面性能测试必须使用原生窗口")
		quit(1)
		return
	if not output_path.begins_with("/private/tmp/") or not save_path.begins_with("/private/tmp/") or output_path == save_path:
		push_error("探针输出和存档必须是不同的 /private/tmp/ 文件")
		quit(1)
		return
	create_timer(TEST_TIMEOUT).timeout.connect(func(): push_error("性能测试超时"); export_data(); quit(1))
	shell = DISPLAY.instantiate()
	main = shell.get_node("RenderContainer/InternalViewport/DesignCanvas/Main")
	if not page_pointer:
		main.set_script(preload("res://tests/performance/profiled_main.gd"))
	main.run_save_path = save_path
	main.short_maze_enabled = false
	root.add_child(shell)
	if page_pointer:
		rows = [main.front_row, main.back_row, main.enemy_front_row, main.enemy_back_row]
	else:
		rows = main.diagnostic_rows
	if rows.size() != 4:
		push_error("计时夹具必须包含完整四排战场")
		quit(1)
		return
	shell.apply_display_mode(DisplayScript.DisplayMode.WINDOW_2K if use_2k else DisplayScript.DisplayMode.WINDOW_1080P)
	main._battle_performance_trace_enabled = not page_pointer
	main.battle_controller.performance_trace_enabled = not page_pointer
	await create_timer(1.0).timeout
	var expected_size := Vector2i(2560, 1440) if use_2k else Vector2i(1920, 1080)
	if DisplayServer.window_get_size() != expected_size:
		push_error("实际窗口尺寸与请求不一致：%s" % str(DisplayServer.window_get_size()))
		quit(1)
		return
	var fixture_rng := RandomNumberGenerator.new()
	fixture_rng.seed = FIXTURE_SEED
	var definitions: Array[CardData] = main._get_shop_card_definitions()
	var index := 0
	while main.owned_card_collection.get_cards().size() < COLLECTION_TARGET:
		main.owned_card_collection.create_card(definitions[index % definitions.size()], fixture_rng)
		index += 1
	if resource_fixture:
		var board := ResourceBoardState.new()
		board.level_id = &"ui_performance_resources"
		board.resources_generated = true
		var definition := load("res://resources/cards/stone_of_greed.tres") as CardData
		for side: String in ["player", "enemy"]:
			for slot_index: int in 3:
				var owned := OwnedCard.new()
				owned.initialize(definition, StringName("ui_resource_%s_%d" % [side, slot_index]), slot_index, fixture_rng)
				if not board.deploy_level_resource(side, owned, Vector2i(0, slot_index)):
					push_error("资源托盘性能夹具部署失败")
					failures += 1
		main.resource_board_state = board
	main._sync_legacy_collection_cards()
	var deployed := 0
	for owned: OwnedCard in main.owned_card_collection.get_cards():
		if owned.card_data.card_type != CardData.CardType.MINION: continue
		var row: BattlefieldRow = main.front_row if deployed < 3 else main.back_row
		row.add_squad(SquadData.from_owned_card(owned), row.get_squad_count())
		deployed += 1
		if deployed == 6: break
	var enemy_count := 0
	for owned: OwnedCard in main.owned_card_collection.get_cards():
		if owned.card_data.card_type != CardData.CardType.MINION: continue
		var row: BattlefieldRow = main.enemy_front_row if enemy_count < 3 else main.enemy_back_row
		row.add_squad(SquadData.from_card(owned.card_data), row.get_squad_count())
		enemy_count += 1
		if enemy_count == 6: break
	main._build_collection_cards()
	print("PERF_SETUP cards=", main.owned_card_collection.get_cards().size(), " squads=", main.front_row.get_squad_count(), "/", main.back_row.get_squad_count(), " rows=", rows.size())
	await create_timer(0.5).timeout
	mark("idle72")
	await create_timer(1.0).timeout
	if page_pointer:
		for wheel: bool in [false, true]:
			for direction: int in [1,1,1,1,1,-1,-1,-1,-1,-1]:
				await pointer_turn(direction, wheel)
				if failures: break
			if failures: break
		export_data()
		shell.queue_free()
		for frame in 4: await process_frame
		quit(failures)
		return
	for repeat: int in page_repeats:
		for target: int in [1, 2, 3, 4, 5, 0, 1, 0]:
			mark("page72")
			var began := Time.get_ticks_usec()
			if not main.turn_collection_page(target):
				push_error("收藏翻页失败")
				failures += 1
			await first_draw("page_input", began)
			await create_timer(PAGE_SETTLE_WAIT).timeout
	if page_only:
		export_data()
		shell.queue_free()
		await process_frame
		quit(failures)
		return
	for repeat: int in 3:
		mark("shop_prepare")
		main.ordinary_shop_service.offers.clear()
		main.ordinary_shop_service.rng.seed = 12
		await create_timer(FRAME_SETTLE_WAIT).timeout
		mark("shop_default_new")
		var began := Time.get_ticks_usec()
		main._toggle_ordinary_shop()
		await first_draw("shop_open", began)
		if not main.ordinary_shop_panel.visible or main.ordinary_shop_service.offers.is_empty():
			push_error("默认商店没有生成并打开")
			failures += 1
		await create_timer(FRAME_SETTLE_WAIT).timeout
		mark("shop_close")
		main._toggle_ordinary_shop()
		await create_timer(FRAME_SETTLE_WAIT).timeout
	mark("shop_default_existing")
	var began := Time.get_ticks_usec()
	main._toggle_ordinary_shop()
	await first_draw("shop_open", began)
	await create_timer(FRAME_SETTLE_WAIT).timeout
	mark("shop_close")
	main._toggle_ordinary_shop()
	await create_timer(FRAME_SETTLE_WAIT).timeout
	await drag_cards(CardData.CardType.MINION, "drag_minion")
	for repeat: int in 3:
		await drag_cards(CardData.CardType.EQUIPMENT, "drag_equipment")
	if legacy_extras:
		await legacy_stress_probes()
	export_data()
	shell.queue_free()
	await process_frame
	quit(failures)

func pointer_button(point: Vector2, button: MouseButton, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = shell.render_container.get_global_transform_with_canvas() * point
	event.global_position = event.position
	event.button_index = button
	event.pressed = pressed
	root.push_input(event, true)


func pointer_turn(direction: int, wheel: bool) -> void:
	var edge: Button = main.right_edge_button if direction > 0 else main.left_edge_button
	var point := edge.get_global_rect().get_center()
	var button := MOUSE_BUTTON_LEFT
	if wheel:
		point = main._get_collection_card_slots()[0].get_child(0).get_global_rect().get_center()
		button = MOUSE_BUTTON_WHEEL_DOWN if direction > 0 else MOUSE_BUTTON_WHEEL_UP
	mark("wheel" if wheel else "edge")
	await move(point)
	await create_timer(0.1).timeout
	await process_frame
	var target: int = main.current_collection_page + direction
	var press := Time.get_ticks_usec()
	pointer_button(point, button, true)
	if not wheel: await process_frame
	var began := press if wheel else Time.get_ticks_usec()
	pointer_button(point, button, false)
	var cpu := Time.get_ticks_usec() - began
	await RenderingServer.frame_pre_draw
	var render := Time.get_ticks_usec()
	var book = main._collection_book
	var drawn := 0
	var moved := 0
	var count := 0
	while main.is_page_turning():
		await RenderingServer.frame_post_draw
		if book._leaves.is_empty(): break
		count += 1
		if not drawn: drawn = Time.get_ticks_usec()
		# 三维折线末端投影到书册视口。只测首次移动一像素，避免逐帧回读纹理影响计时。
		if not moved:
			var leaf = book._leaves[0]
			var tip: Vector2 = leaf.shadow
			var cam: Camera3D = book._view.get_camera_3d()
			var lifted := cam.unproject_position(leaf.to_global(Vector3(tip.x, tip.y, 0)))
			var flat := cam.unproject_position(leaf.to_global(Vector3(direction * main.COLLECTION_PAGE_SIZE.x, 0, 0)))
			if lifted.distance_to(flat) >= 1.0: moved = Time.get_ticks_usec()
	if not moved or main.current_collection_page != target or main.last_page_turn_method != StringName(stage) \
			or not main.collection_card_row.visible or main.collection_card_row.get_child_count() != 12:
		failures += 1
		push_error("鼠标翻页或落平失败 %s → %d" % [stage, target])
		return
	operations.append({"stage": stage, "tag": "page_input", "target": target, "cpu_ms": cpu / 1000.0,
		"to_draw_ms": (drawn - began) / 1000.0, "render_ms": (drawn - render) / 1000.0,
		"press_to_draw_ms": (drawn - press) / 1000.0, "press_to_pixel_ms": (moved - press) / 1000.0,
		"turn_frames": count})


func drag_cards(kind: int, label: String) -> void:
	mark(label + "_prepare")
	main.active_card_type_filters.assign([kind])
	main.current_collection_page = 0
	main._build_collection_cards()
	await create_timer(FRAME_SETTLE_WAIT).timeout
	var source: Control
	var owned: OwnedCard
	for slot: Control in main._get_collection_card_slots():
		var candidate: OwnedCard = slot.get_meta("owned_card", null)
		if candidate != null and not bool(slot.get_meta("is_deployed_ghost", false)):
			source = slot
			owned = candidate
			break
	if owned == null:
		push_error("没有可拖动实卡 " + label)
		failures += 1
		return
	mark(label + "_pickup")
	var data := {"kind": &"equipment_card" if kind == CardData.CardType.EQUIPMENT else &"card", "card_data": owned.card_data, "owned_card": owned, "source_type": &"collection", "source_slot": source, "grab_offset": Vector2(40, 40)}
	var began := Time.get_ticks_usec()
	main._on_click_carry_requested(data, source.get_global_rect().get_center())
	if main._click_carry_data.get("owned_card") != owned:
		push_error("携带未启动 " + label)
		failures += 1
	await first_draw("pickup", began)
	mark(label)
	var rect: Rect2 = main.front_row.get_global_rect()
	for repeat: int in DRAG_REPEATS:
		for step: int in DRAG_STEPS:
			var t := float(step) / float(DRAG_STEPS - 1)
			if repeat % 2: t = 1.0 - t
			var point := Vector2(lerpf(rect.position.x + 5, rect.end.x - 5, t), rect.get_center().y)
			await move(point)
	if kind == CardData.CardType.EQUIPMENT:
		var target: BoardSlot
		for candidate: BoardSlot in main.front_row.get_squads():
			if candidate.get_squad_data().get_equipped_item() == null:
				target = candidate
				break
		if target == null:
			push_error("没有空闲装备目标")
			failures += 1
			return
		var target_card := target.get_primary_card_view()
		var pointer: Vector2 = target_card.get_global_transform_with_canvas() * Vector2(49.5, 55.0)
		main._update_card_carry_target(pointer, main._click_carry_data)
		await process_frame
		mark("equipment_release")
		var release_began := Time.get_ticks_usec()
		main._commit_click_carry(pointer)
		await first_draw("equipment_release", release_began)
		if target.get_squad_data().get_equipped_item() != owned:
			push_error("装备松手未成功")
			failures += 1
	else:
		main._cancel_click_carry()
	mark(label + "_cleanup")
	main.active_card_type_filters.clear()
	main._build_collection_cards()
	await create_timer(FRAME_SETTLE_WAIT).timeout

func export_data() -> void:
	var data: Array[Dictionary] = []
	if not page_pointer:
		data.assign(main.diagnostic_samples)
		for row: Node in rows:
			for sample: Dictionary in row.diagnostic_samples:
				var item := sample.duplicate()
				item.tag = "row." + String(item.tag)
				data.append(item)
	var payload := {"os": OS.get_name(), "processor": OS.get_processor_name(), "adapter": RenderingServer.get_video_adapter_name(), "display": DisplayServer.get_name(), "window": [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y], "collection_cards": main.owned_card_collection.get_cards().size(), "fixture_seed": FIXTURE_SEED, "operations": operations, "frames": frames, "modules": data, "existing_trace": main._battle_trace_frame_samples, "failures": failures}
	var file := FileAccess.open(output_path, FileAccess.WRITE)
	if file == null:
		push_error("无法写入性能报告：" + output_path)
		failures += 1
		return
	file.store_string(JSON.stringify(payload))
	file.close()
	print("PERF_EXPORTED ", output_path)


func legacy_stress_probes() -> void:
	# 历史 32 卡包压力悬停与符文覆盖测试独立运行，不混入正常交互对照。
	mark("legacy_shop32_prepare")
	main.ordinary_shop_service.config.temporary_offer_weights.card_pack_count = {"32": 1}
	main.ordinary_shop_service.config.temporary_offer_weights.card_pack_size = {"small": 1, "large": 1}
	var found := false
	for seed_value: int in range(1, 200):
		main.ordinary_shop_service.rng.seed = seed_value
		var generated: bool = main.ordinary_shop_service.refresh(main._get_shop_card_definitions(), main.owned_card_collection.get_cards(), main._get_shop_sticker_definitions(), main._get_all_held_stickers())
		var small_count := 0
		for offer: Dictionary in main.ordinary_shop_service.offers:
			if offer.get("kind") == "card_pack" and offer.get("size") == "small": small_count += 1
		if generated and small_count == 16:
			found = true
			break
	if not found:
		push_error("32 包压力场景生成失败")
		failures += 1
		return
	main._refresh_ordinary_shop_panel()
	mark("legacy_shop32")
	var began := Time.get_ticks_usec()
	main._toggle_ordinary_shop()
	await first_draw("shop_open", began)
	await create_timer(FRAME_SETTLE_WAIT).timeout
	await hover_packs()
	mark("legacy_shop32_close")
	main._toggle_ordinary_shop()
	await create_timer(FRAME_SETTLE_WAIT).timeout
	await card_refresh_probe()

func hover_packs() -> void:
	mark(stage + "_hover")
	var stacks: Array[Node] = main.ordinary_shop_offer_list.find_children("ShopPackStack_*", "Control", true, false)
	for stack: ShopPackStackView in stacks:
		print("PERF_PACK_COUNT ", stack._offers.size())
		for repeat: int in DRAG_REPEATS:
			for offer: ShopOfferView in stack._offers:
				await move(offer.get_global_rect().position + Vector2(5, 60))
				await create_timer(0.035).timeout
	await move(Vector2(30, 650))
	await create_timer(0.3).timeout


func card_refresh_probe() -> void:
	mark("card_refresh")
	var owned: OwnedCard
	for candidate: OwnedCard in main.owned_card_collection.get_cards():
		if candidate.card_data.card_type == CardData.CardType.MINION and candidate.card_data.runes.size() == 3:
			owned = candidate
			break
	var view := preload("res://scenes/ui/CardView.tscn").instantiate() as CardView
	var probe := OwnedCard.new()
	probe.initialize(owned.card_data, &"diagnostic_probe", -1, RandomNumberGenerator.new())
	view.set_card_data(probe.card_data)
	view.set_owned_card(probe)
	main.add_child(view)
	view.position = Vector2(20, 20)
	await process_frame
	for repeat: int in 20:
		var began := Time.get_ticks_usec()
		RuneRevealCoverStyle.create_mask_image(probe.get_rune_scrape_mask_bytes(0))
		operations.append({"stage": stage, "tag": "mask_image", "cpu_ms": (Time.get_ticks_usec() - began) / 1000.0})
	for revealed: bool in [false, true]:
		probe.rune_revealed.assign([revealed, revealed, revealed])
		for repeat: int in 20:
			var began := Time.get_ticks_usec()
			view._refresh_runes()
			operations.append({"stage":stage,"tag":"runes_revealed" if revealed else "runes_hidden", "cpu_ms":(Time.get_ticks_usec() - began) / 1000.0})
			await process_frame
	view.queue_free()
	await process_frame
