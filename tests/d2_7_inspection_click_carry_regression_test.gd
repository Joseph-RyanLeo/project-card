extends SceneTree

const MainScript = preload("res://scripts/main.gd")
const StickerInventory = preload("res://scripts/data/emblem_sticker_inventory.gd")

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var main: MainScript = load("res://scenes/Main.tscn").instantiate() as MainScript
	root.add_child(main)
	await process_frame
	await process_frame
	main.scraper_count = 8
	main.emblem_library.set_scraper_count(main.scraper_count)
	main.emblem_library.return_sticker({"instance_id": &"click_torch", "emblem_id": &"火把"})
	main.emblem_library.return_sticker({"instance_id": &"click_sword", "emblem_id": &"长剑"})
	main.emblem_library.return_sticker({"instance_id": &"click_light", "emblem_id": &"光贴纸", "element": CardData.ElementType.LIGHT})
	main.emblem_library.return_sticker({"instance_id": &"click_toast", "emblem_id": &"烤面包"})
	main.emblem_library.return_sticker({"instance_id": &"click_coin_a", "emblem_id": &"金币"})
	main.emblem_library.return_sticker({"instance_id": &"click_coin_b", "emblem_id": &"金币"})
	main._on_developer_console_command_submitted("wound add 中毒Ⅰ")
	# 固定初始纸面位置以隔离点击携带行为；自动分散算法由库存专项验证。
	var initial_positions := {"click_torch": [20, 70], "click_sword": [55, 70], "click_light": [90, 70], "click_toast": [20, 108], "click_coin_a": [55, 108], "click_coin_b": [90, 108]}
	var initial_states: Array = main.emblem_library.get_inventory_state()
	for state: Dictionary in initial_states:
		state["paper_position"] = initial_positions.get(String(state.instance_id), [125, 108])
	main.emblem_library.restore_inventory_state(initial_states)
	var owned: OwnedCard
	var source: CardView
	for slot: Control in main._get_collection_card_slots():
		var candidate := slot.get_meta("owned_card", null) as OwnedCard
		if (
			candidate != null
			and candidate.card_data.card_type == CardData.CardType.MINION
			and candidate.card_data.runes.size() >= 2
		):
			owned = candidate
			source = slot.get_child(0) as CardView
			break
	main._open_card_inspection(owned.card_data, owned, source)
	await create_timer(0.3).timeout
	main._toggle_inspection_library()
	await create_timer(0.3).timeout
	main._inspection_surface.set_process(false)
	main._inspection_surface.force = Vector2.ZERO
	var first_coin_entry := _entry_for_id(main, &"金币") as EmblemLibraryEntry
	var first_coin_state: Dictionary = main.emblem_library.get_inventory_item(&"click_coin_a")
	var second_coin_state_before: Dictionary = main.emblem_library.get_inventory_item(&"click_coin_b")
	var first_coin_position: Array = first_coin_state.paper_position
	var first_coin_target := Vector2(30, 85)
	var first_coin_target_global := _inventory_point_center_global(main, first_coin_target)
	await _click(first_coin_entry.get_global_rect().get_center())
	_expect(
		main._click_carry_data.get("kind") == &"emblem_library"
		and is_instance_valid(main._click_carry_preview)
		and main._click_carry_preview.get_parent() == main._inspection_carry_layer,
		"检视工作包单击会进入携带状态并将预览挂入前景图层"
	)
	await _move_mouse(first_coin_target_global)
	var carry_preview_matches_source := false
	if is_instance_valid(main._click_carry_preview):
		carry_preview_matches_source = is_equal_approx(
			main._click_carry_preview.get_global_rect().size.x,
			first_coin_entry.get_node("Icon").get_global_rect().size.x
		)
	_expect(
		carry_preview_matches_source,
		"移动鼠标时点击携带预览与工作包图标保持同一缩放"
	)
	await _click(first_coin_target_global)
	_expect(
		main._click_carry_data.is_empty()
		and main._click_carry_preview == null
		and main.emblem_library.get_inventory_item(&"click_coin_a").paper_position == [first_coin_target.x, first_coin_target.y]
		and main.emblem_library.get_inventory_item(&"click_coin_b").paper_position == second_coin_state_before.paper_position
		and first_coin_position != [first_coin_target.x, first_coin_target.y],
		"单击选中再单击纸面只移动所选金币实例，另一枚同名实例仍独立存在"
	)
	var second_coin_entry := _entry_for_instance_id(main, &"click_coin_b") as EmblemLibraryEntry
	var second_coin_target := Vector2(55, 85)
	await _click(second_coin_entry.get_global_rect().get_center())
	await _click(_inventory_point_center_global(main, second_coin_target))
	_expect(
		main.emblem_library.get_inventory_item(&"click_coin_b").paper_position == [second_coin_target.x, second_coin_target.y]
		and main.emblem_library.get_inventory_item(&"click_coin_a").paper_position == [first_coin_target.x, first_coin_target.y],
		"第二次点击移动另一枚同名金币时不串改第一枚实例"
	)
	var element_entry := _entry_for_instance_id(main, &"click_light") as EmblemLibraryEntry
	var grid: Control = main.emblem_library._grid
	_expect(
		element_entry.size == Vector2(31, 31)
		and element_entry._icon.size == Vector2(27, 27)
		and element_entry._icon.position == Vector2(2, 2),
		"元素贴纸保留31×31实体，27×27图案居中并留2像素内边距"
	)
	var corner_grabs: Array[Vector2] = [Vector2(15.5, 15.5), Vector2(3, 27), Vector2(28, 3)]
	var target_point := Vector2(90, 85)
	for grab: Vector2 in corner_grabs:
		element_entry = _entry_for_instance_id(main, &"click_light") as EmblemLibraryEntry
		var drag_data := element_entry._build_drag_data(grab, false)
		var target_origin := grid.get_global_transform_with_canvas() * target_point
		var drop_pointer: Vector2 = target_origin - (drag_data.placement_offset as Vector2)
		await _click(element_entry.get_global_transform_with_canvas() * grab)
		await _move_mouse(drop_pointer)
		_expect(main.emblem_library.preview_sticker_move_global(&"click_light", drop_pointer, drag_data), "中心与角落抓取都接受同一任意纸面落点")
		await _click(drop_pointer)
		var moved_light: Dictionary = main.emblem_library.get_inventory_item(&"click_light")
		_expect(moved_light.paper_position == [target_point.x, target_point.y], "各抓取锚点均保存同一纸面坐标，不吸附旧格位")
	var free_entry := _entry_for_instance_id(main, &"click_light") as EmblemLibraryEntry
	var free_drag := free_entry._build_drag_data(Vector2(15.5, 15.5), false)
	var free_target := Vector2(49.3, 85.7)
	var free_pointer: Vector2 = grid.get_global_transform_with_canvas() * free_target - (free_drag.placement_offset as Vector2)
	await _click(free_entry.get_global_transform_with_canvas() * Vector2(15.5, 15.5))
	await _move_mouse(free_pointer)
	_expect(main.emblem_library.preview_sticker_move_global(&"click_light", free_pointer, free_drag), "纸面任意连续位置都可投放，即使覆盖另一枚贴纸")
	await _click(free_pointer)
	_expect(main.emblem_library.get_inventory_item(&"click_light").paper_position == [49.0, 86.0], "自由坐标仅按原生像素取整，保留非17像素格距落点")
	var scraper: Control = main.emblem_library._scraper
	var blank := Vector2(380, 600)

	await _click(scraper.get_global_rect().get_center())
	_expect(
		main._rune_scraper_mode
		and main._click_carry_data.is_empty()
		and main._click_carry_preview == null
		and not root.gui_is_dragging(),
		"真实点击刮刀进入行动模式且不启动携带预览或原生拖拽"
	)
	await _click(blank)
	_expect(
		main._rune_scraper_mode
		and main._click_carry_data.is_empty()
		and main._click_carry_preview == null
		and owned.emblem_slots.all(func(slot: Dictionary) -> bool: return slot.is_empty())
		and owned.rune_stickers.all(func(slot: Dictionary) -> bool: return slot.is_empty()),
		"行动模式点击空白无效区不误删贴纸或改变槽位"
	)
	var escape := InputEventKey.new()
	escape.pressed = true
	escape.keycode = KEY_ESCAPE
	root.push_input(escape, true)
	await process_frame
	_expect(not main._rune_scraper_mode and not main._escape_pause_menu.is_menu_open() and is_instance_valid(main._inspection_overlay) and main._click_carry_data.is_empty() and main._click_carry_preview == null, "Esc只退出刮刀模式、不关闭检视或打开暂停菜单")
	var first_emblem_position: Vector2 = _first_empty_emblem_position(owned)
	var first_emblem_index: int = main._find_empty_emblem_slot_at(first_emblem_position)
	var emblem_entry: Control = _entry_for_id(main, &"长剑")
	main.emblem_library.get_node("Scroll").ensure_control_visible(emblem_entry)
	await process_frame
	await _click(emblem_entry.get_global_rect().get_center())
	await _click(blank)
	_expect(
		owned.emblem_slots[first_emblem_index].is_empty()
		and not main._inspection_placement_in_progress
		and main._click_carry_data.is_empty(),
		"普通纹章落到非法区域会取消且不写入卡牌"
	)
	emblem_entry = _entry_for_id(main, &"长剑")
	main.emblem_library.get_node("Scroll").ensure_control_visible(emblem_entry)
	await process_frame
	await _click(emblem_entry.get_global_rect().get_center())
	_expect(main._click_carry_data.get("emblem_id") == &"长剑", "再次点击工具箱长剑会进入携带状态")
	var empty_emblem_slot := first_emblem_position
	var emblem_target := main._inspection_surface.get_global_transform_with_canvas() * (
		main._inspection_surface.PADDING + empty_emblem_slot
	)
	await _click(emblem_target)
	var emblem_flight: Polygon2D = main._inspection_placement_visual
	var emblem_start_polygon := emblem_flight.polygon.duplicate() if is_instance_valid(emblem_flight) else PackedVector2Array()
	_expect(
		not owned.emblem_slots[first_emblem_index].is_empty()
		and main._inspection_placement_in_progress
		and emblem_flight != null
		and main._inspection_card_view.get_node("StatusSlotLayer").get_child_count() == 1,
		"点击普通纹章只提交一次数据，静态卡面暂不刷新并由飞入节点接管显示"
	)
	var emblem_polygon_changed := false
	for frame: int in 12:
		await process_frame
		if is_instance_valid(emblem_flight) and emblem_flight.polygon != emblem_start_polygon:
			emblem_polygon_changed = true
			break
	_expect(
		emblem_polygon_changed
		and main._inspection_placement_in_progress,
		"普通纹章动画中间帧从真实携带四角连续移动"
	)
	for frame: int in 20:
		if not main._inspection_placement_in_progress:
			break
		await process_frame
	_expect(
		not main._inspection_placement_in_progress
		and main._inspection_card_view.get_node("StatusSlotLayer").get_child_count() == 2,
		"普通纹章到达槽位后才交接给静态卡面"
	)

	var rune_entry: Control = _entry_for_id(main, &"光贴纸")
	var native_rune_data: Dictionary = rune_entry._build_drag_data(rune_entry.size * 0.5, false)
	await _click(rune_entry.get_global_rect().get_center())
	var rune_target := main._inspection_surface.get_global_transform_with_canvas() * (
		main._inspection_surface.PADDING + Vector2(19, 119)
	)
	await _click(rune_target)
	var rune_flight: Polygon2D = main._inspection_placement_visual
	var rune_start_polygon := rune_flight.polygon.duplicate() if is_instance_valid(rune_flight) else PackedVector2Array()
	_expect(
		owned.rune_stickers[0].get("emblem_id", &"") == &"光贴纸"
		and main._inspection_placement_in_progress
		and rune_flight != null
		and rune_flight.texture.get_size() == Vector2(27, 27),
		"点击元素贴纸以原生27×27图像开始飞入，没有压缩成格子尺寸"
	)
	var rune_polygon_changed := false
	for frame: int in 12:
		await process_frame
		if is_instance_valid(rune_flight) and rune_flight.polygon != rune_start_polygon:
			rune_polygon_changed = true
			break
	_expect(
		rune_polygon_changed
		and rune_flight.texture.get_size() == Vector2(27, 27),
		"元素贴纸飞入中间帧持续改变四角且仍使用原生纹理"
	)
	for frame: int in 20:
		if not main._inspection_placement_in_progress:
			break
		await process_frame
	_expect(
		not main._inspection_placement_in_progress
		and main._inspection_card_view.rune_row.get_child_count() > 0,
		"元素贴纸抵达符文槽后再刷新卡面"
	)
	var emblems_before_long_drag := owned.emblem_slots.duplicate(true)
	var returned_rune_state := {
		"instance_id": &"returned_long_drag_rune",
		"emblem_id": native_rune_data.emblem_id,
		"element": int(CardData.ElementType.WATER),
		"temporary": false,
	}
	main.emblem_library.return_sticker(returned_rune_state)
	var returned_rune_definition: Dictionary = native_rune_data.definition.duplicate(true)
	returned_rune_definition["returned_state"] = returned_rune_state
	native_rune_data["definition"] = returned_rune_definition
	rune_entry = _entry_for_id(main, &"光贴纸")
	var drag_origin: Vector2 = rune_entry.get_global_transform_with_canvas() * (rune_entry.size * 0.5)
	var long_drag_visual := main._create_click_carry_preview(native_rune_data, drag_origin)
	native_rune_data["drag_visual"] = long_drag_visual
	var occupied_rune_global: Vector2 = main._inspection_surface.get_global_transform_with_canvas() * (
		main._inspection_surface.PADDING
		+ main._inspection_card_view.rune_area_position
		+ main._inspection_card_view.rune_slot_size * 0.5
	)
	_expect(
		not main._inspection_surface.drop_global(occupied_rune_global, native_rune_data)
		and not main._inspection_placement_in_progress
		and _has_returned_item(main.emblem_library.get_inventory_state(), &"returned_long_drag_rune"),
		"真实检视卡牌投放入口返回占用位失败，且不消耗返还贴纸"
	)
	var second_rune_position: Vector2 = main._inspection_card_view.rune_area_position + Vector2(
		main._inspection_card_view.rune_slot_size.x + main._inspection_card_view.rune_spacing,
		0
	)
	var second_rune_global: Vector2 = main._inspection_surface.get_global_transform_with_canvas() * (
		main._inspection_surface.PADDING + second_rune_position + main._inspection_card_view.rune_slot_size * 0.5
	)
	_expect(
		main._inspection_surface.drop_global(second_rune_global, native_rune_data)
		and not owned.rune_stickers[1].is_empty()
		and main._inspection_placement_in_progress
		and not _has_returned_item(main.emblem_library.get_inventory_state(), &"returned_long_drag_rune"),
		"长按拖放提交时将元素贴纸写入第二个空符文位并同步从背包移除"
	)
	await create_timer(0.24).timeout
	_expect(
		not main._inspection_placement_in_progress
		and owned.emblem_slots == emblems_before_long_drag
		and not _has_returned_item(main.emblem_library.get_inventory_state(), &"returned_long_drag_rune"),
		"长按拖放动画完成后保持已提交的消耗状态，纹章仍留在原槽"
	)
	if is_instance_valid(long_drag_visual):
		long_drag_visual.queue_free()

	var toast_entry := _entry_for_id(main, &"烤面包") as EmblemLibraryEntry
	_expect(toast_entry != null, "纹章工作包包含烤面包")
	if toast_entry == null:
		main.queue_free()
		await process_frame
		quit(1)
		return
	var toast_origin := toast_entry.get_global_rect().get_center()
	main._on_click_carry_requested(
		toast_entry._build_drag_data(toast_entry.size * 0.5, false),
		toast_origin
	)
	var second_emblem_position := _status_slot_center(owned, CardSlotLayout.Kind.EMBLEM, 1)
	var second_emblem_target := main._inspection_surface.get_global_transform_with_canvas() * (
		main._inspection_surface.PADDING + second_emblem_position
	)
	await _click(second_emblem_target)
	_expect(
		owned.emblem_slots[1].get("emblem_id", &"") == &"烤面包"
		and main._inspection_placement_in_progress
		and is_instance_valid(main._inspection_placement_visual),
		"右侧烤面包纹章粘贴后安全结束携带并启动飞入"
	)
	main._close_card_inspection(true)
	_expect(
		not main._inspection_placement_in_progress
		and main._inspection_placement_visual == null
		and main._inspection_overlay == null
		and owned.emblem_slots[1].get("emblem_id", &"") == &"烤面包",
		"动画中立即关闭检视会交接已提交状态并清掉动画节点与悬空引用"
	)
	main._open_card_inspection(owned.card_data, owned, source)
	await create_timer(0.3).timeout
	main._toggle_inspection_library()
	await create_timer(0.3).timeout
	main._inspection_surface.set_process(false)

	await _click(scraper.get_global_rect().get_center())
	_expect(main._rune_scraper_mode, "关闭检视前刮刀模式确实处于启用状态")
	main._close_card_inspection(true)
	await process_frame
	_expect(not main._rune_scraper_mode and main._click_carry_data.is_empty() and main._click_carry_preview == null, "关闭检视会退出刮刀模式并清理路径，不执行来源强转")
	await _click(scraper.get_global_rect().get_center())
	_expect(not main._rune_scraper_mode and main._click_carry_data.is_empty(), "关闭检视后不能残留旧刮刀行动状态")

	main.queue_free()
	await process_frame
	print("Inspection click-carry regression failures: ", failures)
	quit(1 if failures else 0)


func _click(position: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = position
	motion.global_position = position
	root.push_input(motion, true)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = position
		event.global_position = position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, true)
	await process_frame
	await process_frame


func _pointer_for_blade_center(surface: InspectionCardSurface, data: Dictionary, card_point: Vector2) -> Vector2:
	var transform := surface.get_global_transform_with_canvas()
	var scale := transform.get_scale()
	var offset := (data.get("hit_rect_offset", Vector2.ZERO) as Vector2) / scale
	var hit_size := (data.get("hit_rect_size", Vector2.ZERO) as Vector2) / scale
	var blade_center_offset := offset + hit_size * 0.5
	var surface_point := surface.PADDING + card_point - blade_center_offset
	for _iteration: int in 8:
		var sample_point := surface_point + blade_center_offset
		var projected := surface.card_point(sample_point)
		var error := card_point - projected
		if error.length() < 0.001:
			break
		var dx := surface.card_point(sample_point + Vector2.RIGHT) - projected
		var dy := surface.card_point(sample_point + Vector2.DOWN) - projected
		surface_point += Transform2D(dx, dy, Vector2.ZERO).affine_inverse() * error
	return transform * surface_point


func _move_mouse(position: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = position
	motion.global_position = position
	root.push_input(motion, true)
	await process_frame


func _inventory_point_center_global(main: MainScript, point: Vector2) -> Vector2:
	var grid: Control = main.emblem_library.get_node("Scroll/Grid")
	var local_point := point + Vector2(7.0, 7.0)
	return grid.get_global_transform_with_canvas() * local_point


func _expect(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: " + message)


func _first_empty_emblem_position(owned: OwnedCard) -> Vector2:
	for definition: Dictionary in CardSlotLayout.get_slot_definitions(owned.card_data, owned):
		if int(definition.get("kind", -1)) != CardSlotLayout.Kind.EMBLEM:
			continue
		var index := int(definition.get("storage_index", -1))
		if index >= 0 and index < owned.emblem_slots.size() and owned.emblem_slots[index].is_empty():
			return (definition.get("position", Vector2.ZERO) as Vector2) + Vector2(7, 7)
	return Vector2.INF


func _status_slot_center(owned: OwnedCard, kind: int, storage_index: int) -> Vector2:
	for definition: Dictionary in CardSlotLayout.get_slot_definitions(owned.card_data, owned):
		if int(definition.kind) == kind and int(definition.storage_index) == storage_index:
			return definition.position + Vector2(7, 7)
	return Vector2(-100, -100)


func _has_returned_item(items: Array[Dictionary], instance_id: StringName) -> bool:
	for item: Dictionary in items:
		if item.get("instance_id") == instance_id:
			return true
	return false


func _entry_for_id(main: MainScript, emblem_id: StringName) -> Control:
	for entry: Control in main.emblem_library._entries:
		if StringName(String(entry.definition.get("id", ""))) == emblem_id:
			return entry
	return null


func _entry_for_instance_id(main: MainScript, instance_id: StringName) -> Control:
	for entry: Control in main.emblem_library._entries:
		var state: Dictionary = entry.definition.get("returned_state", {})
		if StringName(String(state.get("instance_id", ""))) == instance_id:
			return entry
	return null


func _inventory_definition(main: MainScript, emblem_id: StringName, state: Dictionary) -> Dictionary:
	for definition: Dictionary in main.emblem_library.get_definitions():
		if StringName(String(definition.get("id", ""))) == emblem_id:
			var result := definition.duplicate(true)
			result["returned_state"] = state.duplicate(true)
			return result
	return {}
