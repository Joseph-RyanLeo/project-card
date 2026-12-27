extends SceneTree

const DISPLAY_SCENE: PackedScene = preload("res://scenes/GameDisplay.tscn")
const GameDisplayScript = preload("res://scripts/ui/game_display.gd")
const OwnedCard = preload("res://scripts/data/owned_card.gd")
const ResourceHexLayout = preload("res://scripts/data/resource_hex_layout.gd")
const CardDragPreview = preload("res://scripts/ui/card_drag_preview.gd")
const ResourcePreparationTray = preload("res://scripts/ui/resource_preparation_tray.gd")
const BattleResourceState = preload("res://scripts/battle/battle_resource_state.gd")

var failures := 0
var viewport: SubViewport
var pointer := Vector2.ZERO
var transform := Transform2D.IDENTITY

func _initialize() -> void:
	_run.call_deferred()

func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		failures += 1
		push_error("FAIL: " + message)

func mouse_move(point: Vector2, held := false) -> void:
	var event := InputEventMouseMotion.new()
	event.position = transform * point
	event.global_position = event.position
	event.relative = (point - pointer) * transform.get_scale()
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	pointer = point
	Input.warp_mouse(event.position)
	root.push_input(event, true)
	await process_frame

func mouse_button(pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = transform * pointer
	event.global_position = event.position
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.pressed = pressed
	root.push_input(event, true)
	await process_frame

func tap_key(keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("SKIP: 原生资源拖放需要实际窗口的鼠标命中，请以 720p、1080p 或 2K 窗口运行。")
		quit()
		return
	create_timer(20).timeout.connect(func():
		push_error("资源板原生鼠标输入测试超时")
		quit(1))
	var args := OS.get_cmdline_user_args()
	var mode := GameDisplayScript.DisplayMode.WINDOW_720P
	var label := "720p"
	if args.has("2k"):
		mode = GameDisplayScript.DisplayMode.WINDOW_2K
		label = "2k"
	elif args.has("1080"):
		mode = GameDisplayScript.DisplayMode.WINDOW_1080P
		label = "1080p"
	var expected_window: Vector2i = GameDisplayScript.WINDOW_SIZE_BY_MODE[mode]
	root.size = expected_window
	var shell := DISPLAY_SCENE.instantiate()
	var fixture_directory := OS.get_temp_dir().path_join("project-card-resource-input-%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(fixture_directory)
	shell.run_slots.directory = fixture_directory
	var main: Control = shell.get_node("RenderContainer/InternalViewport/DesignCanvas/Main")
	main.run_save_path = fixture_directory.path_join("run.json")
	main.initialize_maze_run_on_ready = false
	root.add_child(shell)
	main.battle_audio_service.get_node("BackgroundMusicPlayer").stop() # 纯输入测试无需持续播放，避免退出时音频流仍被占用
	shell.apply_display_mode(mode)
	for _frame: int in 90:
		await process_frame
		if shell.get_window().size == expected_window: break
	viewport = shell.internal_viewport
	check(viewport.size == root.size and viewport.get_visible_rect().size == Vector2(1280, 720), "按原生大小绘制，命中保留逻辑尺寸")
	viewport.notify_mouse_entered()
	transform = shell.render_container.get_global_transform_with_canvas()
	check(
		transform.get_scale().is_equal_approx(Vector2(expected_window) / Vector2(GameDisplayScript.DESIGN_SIZE)),
		"%s运行真实显示壳且逻辑画布缩放倍率正确" % label
	)
	var maze: ShortMazeController = main.maze_controller
	maze.new_run(47007)
	var talent_selected := maze.choose_talent("sentry_guard")
	# 跳过当天的事件测试数据，经正式路线入口进入战前准备。
	maze.run.round_index = ShortMazeRunState.ROUND_KINDS.find("battle")
	maze.run.paths.clear()
	maze._generate_paths()
	var battle_selected := not maze.run.paths.is_empty() and maze.select_path(String(maze.run.paths[0].path_id))
	check(talent_selected and battle_selected and maze.can_start_battle(), "通过正式遭遇入口进入可操作的战前准备")
	if not battle_selected or not maze.can_start_battle():
		quit(1)
		return
	await tap_key(KEY_TAB)
	if main._view_tween != null and main._view_tween.is_running():
		await main._view_tween.finished
	await process_frame
	check(main.current_world_view == main.WorldView.COLLECTION, "按Tab从战场切换到普通收藏视角")
	check(is_equal_approx(main._collection_book.openness, 1.0) and not main._collection_book.animating, "收藏书完全摊开并交回真实卡面输入后再拖起")
	var fixture_rng := RandomNumberGenerator.new()
	fixture_rng.seed = 60730
	var resource_data := load("res://resources/cards/rainbow_gold_ore.tres") as CardData
	var resource: OwnedCard = main.owned_card_collection.create_card(resource_data, fixture_rng)
	var blocker_data := load("res://resources/cards/fire_element_shard.tres") as CardData
	var blocker: OwnedCard = main.owned_card_collection.create_card(blocker_data, fixture_rng)
	var enemy_resource: OwnedCard = OwnedCard.new()
	enemy_resource.initialize(load("res://resources/cards/wood_element_shard.tres") as CardData, &"ui_enemy_resource", 99, fixture_rng)

	var player_disabled := _disabled_cells(main.resource_board_state.disabled_by_side.player)
	if main.resource_board_state.get_level_resource_cards("player").is_empty():
		var auto_resource := OwnedCard.new()
		auto_resource.initialize(load("res://resources/cards/wood_element_shard.tres") as CardData, &"ui_auto_resource_fixture", 999, fixture_rng)
		var auto_anchor := _find_anchor(auto_resource.resource_shape, _occupied_cells(main.resource_board_state, "player"), Vector2i(-99, -99), player_disabled)
		check(main.resource_board_state.deploy_level_resource("player", auto_resource, auto_anchor), "为真实输入验收补一个固定的关卡资源夹具")
	main._refresh_resource_preparation_trays()
	var blocker_anchor := _find_anchor(blocker.resource_shape, _occupied_cells(main.resource_board_state, "player"), Vector2i(-99, -99), player_disabled)
	check(
		main.resource_board_state.try_deploy("player", String(blocker.instance_id), blocker.resource_shape, blocker_anchor, blocker.resource_shape[0]),
		"测试先在资源板建立占格阻挡与敌方资源"
	)
	var rarity_one_resource: OwnedCard = main.owned_card_collection.create_card(load("res://resources/cards/stone_of_greed.tres") as CardData, fixture_rng)
	var rarity_one_anchor := _find_anchor(
		rarity_one_resource.resource_shape,
		_occupied_cells(main.resource_board_state, "player"),
		Vector2i(-99, -99),
		player_disabled
	)
	check(
		main.resource_board_state.try_deploy("player", String(rarity_one_resource.instance_id), rarity_one_resource.resource_shape, rarity_one_anchor, rarity_one_resource.resource_shape[0]),
		"真实资源板同时放置单格石堆和双格碎晶供截图核对"
	)
	main._refresh_resource_preparation_trays()
	main._sync_legacy_collection_cards()
	var display_cards: Array[CardData] = main.get_displayed_collection_cards()
	var filtered_index := display_cards.find(resource_data)
	if filtered_index >= 0:
		main.current_collection_page = filtered_index / main.COLLECTION_SLOTS_PER_PAGE
	main._build_collection_cards()
	main._refresh_resource_preparation_trays()
	var player_tray: ResourcePreparationTray = main.player_resource_tray
	check(
		player_tray._tile_nodes_by_id[String(rarity_one_resource.instance_id)].get_meta("kind") == &"stone"
		and player_tray._tile_nodes_by_id[String(blocker.instance_id)].get_meta("kind") == &"crystal"
		and player_tray.find_children("ResourceHealth*", "Label", true, false).is_empty(),
		"资源板按卡号装配整块三维资源，且没有剩余生命数字节点"
	)
	await process_frame
	await process_frame
	var source_slot: Control = main._find_collection_slot_for_owned_card(resource)
	check(is_instance_valid(source_slot), "收藏页显示彩金矿实例")
	if not is_instance_valid(source_slot):
		main.queue_free()
		quit(1)
		return
	var source_view := source_slot.get_child(0) as CardView
	var tray := player_tray
	var mapping_shape_cases: Array = [
		[Vector2i.ZERO],
		[Vector2i.ZERO, Vector2i(1, 0)],
		[Vector2i.ZERO, Vector2i(0, 1)],
	]
	for shape_value: Variant in mapping_shape_cases:
		var test_shape: Array[Vector2i] = []
		for cell_value: Variant in shape_value as Array:
			test_shape.append(cell_value as Vector2i)
		var mapped_corner: Dictionary = tray._map_card_grab_to_shape(test_shape, Vector2(91, 9))
		check(
			test_shape.has(mapped_corner.get("cell", Vector2i(-1, -1)))
			and mapped_corner.get("pixel_offset", Vector2.INF) == Vector2.ZERO,
			"单格/横向/纵向测试形状均映射到合法抓取格且不继承卡面偏移"
		)
	var actual_drop_resolutions: Array[Dictionary] = []
	tray.drop_requested.connect(func(_data: Dictionary, resolution: Dictionary) -> void: actual_drop_resolutions.append(resolution))
	var target_anchor := _find_anchor(resource.resource_shape, _occupied_cells(main.resource_board_state, "player"), Vector2i(-99, -99), player_disabled)
	var source_rect := source_view.get_global_rect()
	var source_point := source_rect.position + Vector2(source_rect.size.x - 8.0, 8.0)
	check(viewport.get_visible_rect().has_point(source_point), "拖拽起点在收藏视口内")
	await mouse_move(source_point)
	check(viewport.gui_get_hovered_control() == source_view, "收藏卡右上角原生悬停命中真实卡面")
	await mouse_button(true)
	await mouse_move(source_point + Vector2(24, 4), true)
	check(viewport.gui_is_dragging(), "收藏卡片按住并移动触发原生拖拽")
	if viewport.gui_is_dragging():
		var drag_data := viewport.gui_get_drag_data() as Dictionary
		var mapped_grab: Dictionary = tray._map_card_grab_to_shape(resource.resource_shape, drag_data.get("grab_local_position", Vector2(49.5, 68.0)))
		var grab: Vector2i = mapped_grab.cell
		var drop_point: Vector2 = tray.get_global_transform_with_canvas() * (
			tray.LAYOUT_ORIGIN + ResourceHexLayout.center(target_anchor + grab) + mapped_grab.pixel_offset
		)
		await mouse_move(drop_point, true)
		var preview := (viewport.gui_get_drag_data() as Dictionary).get("drag_visual") as CardDragPreview
		await create_timer(0.15).timeout
		check(
			is_instance_valid(preview)
			and preview._resource_puzzle_mode
			and preview._resource_puzzle_shape == resource.resource_shape
			and preview._resource_instance_id == resource.instance_id
			and preview._resource_puzzle.get_node("Table").render_target_update_mode in [SubViewport.UPDATE_ONCE, SubViewport.UPDATE_DISABLED]
			and preview._resource_puzzle.get_node("Table/gold/Motif").has_node("Peak")
			and preview.find_child("ResourcePuzzleHealth", true, false) == null,
			"原生拖影以本实例完整金矿成像一次，无生命数字"
		)
		var icon_center := _preview_point(preview, grab)
		check(
			icon_center.distance_to(pointer) <= 1.0,
			"收藏卡整块拖影按抓取格保持鼠标锚点"
		)
		if args.has("capture"):
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("/private/tmp/project-card-resource-drag-%s.png" % label)
		await mouse_button(false)
	check(
		viewport.gui_is_drag_successful() and actual_drop_resolutions.size() == 1
		and actual_drop_resolutions[0].anchor == target_anchor
		and main.resource_board_state.deployments.player.has(String(resource.instance_id)),
		"收藏到资源板的原生松手只提交一次，并部署到目标格"
	)
	if not main.resource_board_state.deployments.player.has(String(resource.instance_id)):
		shell.queue_free()
		quit(maxi(failures, 1))
		return
	var placement: Dictionary = main.resource_board_state.deployments.player.get(String(resource.instance_id), {})
	if not placement.is_empty() and resource.resource_shape.size() > 1:
		var moved: Dictionary = {}
		var old_anchor := Vector2i(int(placement.anchor[0]), int(placement.anchor[1]))
		var relative_grab: Vector2i = resource.resource_shape.back()
		var source_cell := old_anchor + relative_grab
		var source_pixel: Vector2 = tray.get_global_transform_with_canvas() * (tray.LAYOUT_ORIGIN + ResourceHexLayout.center(source_cell) + Vector2(4, 3))
		await mouse_move(source_pixel)
		await mouse_button(true)
		await mouse_move(source_pixel + Vector2(24, 3), true)
		check(viewport.gui_is_dragging(), "板内从资源拼图第二格按住触发原生拖拽")
		if viewport.gui_is_dragging():
			var board_drag := viewport.gui_get_drag_data() as Dictionary
			var saved_offset: Vector2 = board_drag.get("resource_grab_pixel_offset", Vector2.ZERO)
			var new_anchor := _find_anchor(resource.resource_shape, _occupied_cells(main.resource_board_state, "player", [String(resource.instance_id)]), old_anchor, player_disabled)
			var second_target: Vector2 = tray.get_global_transform_with_canvas() * (
				tray.LAYOUT_ORIGIN + ResourceHexLayout.center(new_anchor + relative_grab) + saved_offset
			)
			await mouse_move(second_target, true)
			await mouse_button(false)
			moved = main.resource_board_state.deployments.player.get(String(resource.instance_id), {})
			check(
				Vector2i(int(moved.get("anchor", [-1, -1])[0]), int(moved.get("anchor", [-1, -1])[1])) == new_anchor
				and (moved.get("grab_pixel_offset", []) as Array).size() == 2
				and Vector2(float(moved.grab_pixel_offset[0]), float(moved.grab_pixel_offset[1])).distance_to(saved_offset) < 1.1,
				"板內從第二格移动后部署锚点变化且抓取像素偏移保留"
			)
		var before_invalid: Dictionary = moved.duplicate(true)
		var moved_anchor := Vector2i(int(moved.anchor[0]), int(moved.anchor[1]))
		var moved_grab: Vector2i = Vector2i(int(moved.grab_anchor[0]), int(moved.grab_anchor[1]))
		var invalid_point: Vector2 = tray.get_global_transform_with_canvas() * (
			tray.LAYOUT_ORIGIN + ResourceHexLayout.center(blocker_anchor + blocker.resource_shape[0])
		)
		var moved_source_cell := moved_anchor + moved_grab
		var moved_source_point: Vector2 = tray.get_global_transform_with_canvas() * (tray.LAYOUT_ORIGIN + ResourceHexLayout.center(moved_source_cell))
		await mouse_move(moved_source_point)
		await mouse_button(true)
		await mouse_move(moved_source_point + Vector2(22, 3), true)
		if viewport.gui_is_dragging():
			await mouse_move(invalid_point, true)
			await mouse_button(false)
		var after_invalid: Dictionary = main.resource_board_state.deployments.player.get(String(resource.instance_id), {})
		check(after_invalid.get("anchor", []) == before_invalid.get("anchor", []), "真实鼠标拖到占用格被拒绝并保留原部署")
		var clicked_cell := after_invalid.get("anchor", []) as Array
		var click_anchor := Vector2i(int(clicked_cell[0]), int(clicked_cell[1]))
		var click_point: Vector2 = tray.get_global_transform_with_canvas() * (tray.LAYOUT_ORIGIN + ResourceHexLayout.center(click_anchor + moved_grab))
		await mouse_move(click_point)
		await mouse_button(true)
		await mouse_button(false)
		check(not main._click_carry_data.is_empty(), "鼠标轻点资源拼图拾起后进入点击携带状态")
		await mouse_move(click_point + Vector2(25, 9))
		var click_grab: Vector2i = main._click_carry_data.get("resource_grab_cell", Vector2i.ZERO)
		var click_icon_center := _preview_point(main._click_carry_preview, click_grab)
		check(
			click_icon_center.distance_to(pointer) <= 1.0,
			"点击携带模式下抓取格随鼠标锚定"
		)
		await tap_key(KEY_ESCAPE)
		check(main._click_carry_data.is_empty() and main.resource_board_state.deployments.player.has(String(resource.instance_id)), "ESC取消拾起并恢复原位")
		# 通过原生拖拽把资源退回收藏格。
		var return_source_point: Vector2 = click_point
		await mouse_move(return_source_point)
		await mouse_button(true)
		await mouse_move(return_source_point + Vector2(24, 4), true)
		if viewport.gui_is_dragging():
			var return_target: Vector2 = main.collection_drop_zone.get_global_rect().get_center()
			await mouse_move(return_target, true)
			await mouse_button(false)
		check(
			not main.resource_board_state.deployments.player.has(String(resource.instance_id))
			and main.owned_card_collection.get_by_instance_id(resource.instance_id) == resource,
			"资源板拖回收藏的真实鼠标操作收回部署且保留卡牌"
		)
		var lower_left_display_cards: Array[CardData] = main.get_displayed_collection_cards()
		var lower_left_card_index := lower_left_display_cards.find(resource.card_data)
		if lower_left_card_index >= 0:
			main.current_collection_page = lower_left_card_index / main.COLLECTION_SLOTS_PER_PAGE
			main._build_collection_cards()
			await process_frame
			source_slot = main._find_collection_slot_for_owned_card(resource)
		check(is_instance_valid(source_slot), "真实鼠标左下角抓取前卡牌位于当前收藏页")
		if is_instance_valid(source_slot):
			source_view = source_slot.get_child(0) as CardView
			var lower_left_rect := source_view.get_global_rect()
			var lower_left_point := lower_left_rect.position + Vector2(8.0, lower_left_rect.size.y - 8.0)
			await mouse_move(lower_left_point)
			await mouse_button(true)
			await mouse_move(lower_left_point + Vector2(24, 4), true)
			if viewport.gui_is_dragging():
				var lower_left_data := viewport.gui_get_drag_data() as Dictionary
				var lower_left_preview := lower_left_data.get("drag_visual") as CardDragPreview
				var lower_left_grab: Dictionary = tray._map_card_grab_to_shape(resource.resource_shape, lower_left_data.get("grab_local_position", Vector2(2, 134)))
				var lower_left_anchor := _find_anchor(resource.resource_shape, _occupied_cells(main.resource_board_state, "player"), Vector2i(-99, -99), player_disabled)
				var lower_left_drop: Vector2 = tray.get_global_transform_with_canvas() * (
					tray.LAYOUT_ORIGIN + ResourceHexLayout.center(lower_left_anchor + lower_left_grab.cell) + lower_left_grab.pixel_offset
				)
				await mouse_move(lower_left_drop, true)
				await create_timer(0.12).timeout
				check(
					is_instance_valid(lower_left_preview)
					and _preview_point(lower_left_preview, lower_left_grab.cell).distance_to(pointer) <= 1.0,
					"收藏卡左下角抓取切换拼图后对应格仍锚定鼠标"
				)
				await mouse_button(false)
				check(main.resource_board_state.deployments.player.has(String(resource.instance_id)), "左下角真实鼠标拖放仍按同一映射完成资源部署")
	# 真实移动事件触发双方资源悬停卡；悬停卡忽略鼠标，输入仍落在托盘。
	main.set_world_view(main.WorldView.BATTLEFIELDS, false)
	main.resource_board_state.try_deploy("player", String(resource.instance_id), resource.resource_shape, target_anchor, resource.resource_shape[0])
	main._refresh_resource_preparation_trays()
	var automatic_card: OwnedCard = main.resource_board_state.get_level_resource_cards("player")[0]
	var automatic_id := String(automatic_card.instance_id)
	var automatic_before: Dictionary = main.resource_board_state.deployments.player[automatic_id].duplicate(true)
	var automatic_point := _first_cell(player_tray, automatic_card)
	await mouse_move(automatic_point)
	await mouse_button(true)
	await mouse_move(automatic_point + Vector2(28, 4), true)
	check(not viewport.gui_is_dragging(), "关卡自动资源按住移动不会触发原生拖拽")
	await mouse_button(false)
	await mouse_move(automatic_point)
	await mouse_button(true)
	await mouse_button(false)
	check(main._click_carry_data.is_empty() and main.resource_board_state.deployments.player[automatic_id] == automatic_before, "自动资源不能点按拾取或移动且部署原位保留")
	await mouse_move(automatic_point)
	check(is_instance_valid(player_tray._hover_card) and player_tray._hover_card.card_data == automatic_card.card_data, "不可移动的自动资源仍可悬停检视")
	await mouse_move(_first_cell(player_tray, resource))
	var player_hover = player_tray._hover_card
	check(is_instance_valid(player_hover) and player_hover.card_data == resource.card_data and player_hover.mouse_filter == Control.MOUSE_FILTER_IGNORE, "玩家资源悬停显示完整卡面且不截获输入")
	var enemy_tray: ResourcePreparationTray = main.enemy_resource_tray
	var enemy_placement_anchor := _find_anchor(enemy_resource.resource_shape, _occupied_cells(main.resource_board_state, "enemy"), Vector2i(-99, -99), _disabled_cells(main.resource_board_state.disabled_by_side.enemy))
	check(main.resource_board_state.deploy_level_resource("enemy", enemy_resource, enemy_placement_anchor), "添加一个敌方关卡资源用于悬停输入验收")
	main._refresh_resource_preparation_trays()
	check(enemy_tray.visible and not main.enemy_spell_preparation_tray.visible, "准备时可见敌方资源，法术仍收在箱内")
	var fighter: OwnedCard = main.owned_card_collection.create_card(load("res://resources/cards/militia.tres") as CardData)
	main.front_row.add_squad(SquadData.from_owned_card(fighter), 0)
	check(main.start_battle(20260930, false), "真实显示壳启动包含双方资源的战斗")
	main.set_world_view(main.WorldView.BATTLEFIELDS, false)
	await create_timer(main.SIDE_TRAY_SLIDE_SECONDS + 0.08).timeout
	check(enemy_tray.visible and enemy_tray.position == main.ENEMY_RESOURCE_TRAY_POSITION
		and main.enemy_spell_preparation_tray.visible and main.enemy_spell_preparation_tray.position == main.ENEMY_SPELL_TRAY_POSITION,
		"开战后敌方抽屉从中轴两侧的原槽位展开")
	var tray_rect := enemy_tray.get_global_rect()
	var hover_rect := Rect2()
	var enemy_point: Vector2
	for enemy_card: OwnedCard in main.resource_board_state.get_level_resource_cards("enemy"):
		enemy_point = _first_cell(enemy_tray, enemy_card)
		await mouse_move(enemy_point)
		var enemy_hover := enemy_tray._hover_card
		var card_rect: Rect2 = enemy_hover.get_global_rect() if is_instance_valid(enemy_hover) else Rect2()

		check(is_instance_valid(enemy_hover) and enemy_hover.card_data == enemy_card.card_data and enemy_hover.mouse_filter == Control.MOUSE_FILTER_IGNORE, "敌方资源%s悬停显示对应完整卡面" % enemy_card.card_data.display_name)
		check(card_rect.position.x >= 0.0 and card_rect.end.x <= 1280.0 and card_rect.position.y >= 0.0 and card_rect.end.y <= 720.0, "敌方资源卡面在%s画布内完整可见" % label)
		hover_rect = card_rect
	await create_timer(0.2).timeout
	check(is_instance_valid(enemy_tray._hover_card) and enemy_tray._hover_card.is_visible_in_tree(), "敌方资源完整详情卡绘制在现有全局悬停层")
	check(not tray_rect.intersects(hover_rect), "敌方资源托盘与完整悬停卡面不重叠")
	await mouse_move(Vector2(600, 350))
	check(not is_instance_valid(enemy_tray._hover_card), "鼠标离开敌方资源板后关闭详情卡")
	await mouse_move(enemy_point)
	check(is_instance_valid(enemy_tray._hover_card) and enemy_tray._hover_card.card_data == enemy_resource.card_data, "重新悬停另一张敌方资源时切换到对应卡面")
	var overlap_with_controls := false
	for control: Control in [main.start_battle_button, main.phase_label]:
		if is_instance_valid(control) and control.is_visible_in_tree() and hover_rect.intersects(control.get_global_rect()): overlap_with_controls = true
	check(not overlap_with_controls and not main.battle_seed_panel.is_visible_in_tree(), "悬停卡面不覆盖开战和阶段控件，桌面不显示 Esc 内的种子")
	var bookmark_rect: Rect2 = main.menu_bookmark_button.get_global_rect()
	var mode_rect: Rect2 = shell.display_mode_option.get_parent().get_global_rect()
	var physical_hover := Rect2(transform * hover_rect.position, hover_rect.size * transform.get_scale())
	check(
		not bookmark_rect.intersects(tray_rect) and not bookmark_rect.intersects(hover_rect)
		and not mode_rect.intersects(physical_hover),
		"收藏菜单书签与显示模式入口在真实窗口中避开资源板和悬停卡"
	)
	if args.has("capture"):
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/private/tmp/project-card-resource-hover-%s.png" % label)
	check(
		root.get_texture().get_size() == Vector2(expected_window),
		"真实窗口视口截图尺寸匹配%s" % label
	)
	await mouse_move(Vector2(500, 350))
	enemy_point = _first_cell(enemy_tray, enemy_resource)
	await mouse_move(enemy_point)
	check(
		main.current_phase == main.GamePhase.BATTLE and not enemy_tray._enabled
		and is_instance_valid(enemy_tray._hover_card)
		and enemy_tray._hover_card.card_data == enemy_resource.card_data,
		"战斗中关闭资源部署后，真实鼠标仍可查看敌方完整资源卡"
	)
	if args.has("capture"):
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/private/tmp/project-card-resource-combat-%s.png" % label)
	for state: BattleResourceState in main.battle_controller.enemy_resource_states:
		if state.owned_card != enemy_resource: continue
		state.apply_damage(state.current_health)
		main.enemy_resource_tray.set_battle_health(main.battle_controller.enemy_resource_states)
		break
	check(not is_instance_valid(enemy_tray._hover_card) and not enemy_tray._tile_nodes_by_id.has(String(enemy_resource.instance_id)), "敌方资源被击碎后刷新托盘并关闭已失效详情卡")
	shell.queue_free()
	for frame in 4: await process_frame
	if failures == 0: print("D2-6C native resource input checks passed.")
	quit(failures)

func _first_cell(tray: ResourcePreparationTray, owned: OwnedCard) -> Vector2:
	var anchor: Array = tray.board_state.deployments[tray.side][String(owned.instance_id)].anchor
	var cell := Vector2i(anchor[0], anchor[1]) + owned.resource_shape[0]
	return tray.get_global_transform_with_canvas() * (tray.LAYOUT_ORIGIN + ResourceHexLayout.center(cell))


func _preview_point(preview: CardDragPreview, grab: Vector2i) -> Vector2:
	if not is_instance_valid(preview) or not preview._resource_puzzle: return Vector2.INF
	var low := ResourceHexLayout.center(preview._resource_puzzle_shape[0])
	for cell in preview._resource_puzzle_shape: low = low.min(ResourceHexLayout.center(cell))
	var point := ResourceHexLayout.center(grab) - low + Vector2(17.5, 16)
	return preview._resource_puzzle.get_global_transform_with_canvas() * point


func _find_anchor(shape: Array[Vector2i], occupied: Dictionary, skip := Vector2i(-99, -99), disabled: Dictionary = {}) -> Vector2i:
	for cell: Vector2i in ResourceHexLayout.valid_cells():
		for grab: Vector2i in shape:
			var anchor := cell - grab
			if anchor == skip: continue
			if ResourceHexLayout.can_place(shape, anchor, occupied, disabled): return anchor
	return Vector2i(-99, -99)

func _disabled_cells(cells: Array) -> Dictionary:
	var result: Dictionary = {}
	for cell: Vector2i in cells: result[cell] = true
	return result

func _occupied_cells(board, side: String, excluded: Array = []) -> Dictionary:
	var result: Dictionary = {}
	for instance_id: Variant in board.deployments[side]:
		if String(instance_id) in excluded: continue
		var placement: Dictionary = board.deployments[side][instance_id]
		var anchor := Vector2i(int(placement.anchor[0]), int(placement.anchor[1]))
		for pair: Array in placement.shape:
			result[anchor + Vector2i(int(pair[0]), int(pair[1]))] = true
	return result
