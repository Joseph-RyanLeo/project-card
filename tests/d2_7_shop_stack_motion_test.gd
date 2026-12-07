extends "res://tests/d2_7_shop_presentation_test.gd"


func move(point: Vector2) -> void:
	# 原生悬停需要同步系统指针，避免等待动画时真实鼠标覆盖模拟位置。
	Input.warp_mouse(shell.render_container.get_global_transform_with_canvas() * point)
	await super.move(point)


func _move_on_stack(stack: ShopPackStackView, point: Vector2) -> void:
	if DisplayServer.get_name() != "headless":
		await move(point)
		return
	# 无窗口没有系统指针。把相同位置直接交给叠包热区控制器。
	var event := InputEventMouseMotion.new()
	event.position = stack.get_global_transform_with_canvas().affine_inverse() * point
	stack._gui_input(event)
	stack.set_process(false)
	await process_frame


func _run() -> void:
	create_timer(45.0).timeout.connect(func(): push_error("卡包堆叠验收超时"); quit(1))
	shell = DISPLAY.instantiate()
	main = shell.get_node("RenderContainer/InternalViewport/DesignCanvas/Main")
	main.short_maze_enabled = false
	root.add_child(shell)
	var is_2k := OS.get_cmdline_user_args().has("2k")
	shell.apply_display_mode(DisplayScript.DisplayMode.WINDOW_2K if is_2k else DisplayScript.DisplayMode.WINDOW_720P)
	await create_timer(0.7).timeout
	main.run_save_path = "/private/tmp/project-card-stack-motion-state.json"
	main.run_reward_state.gold = 1000
	var shop: OrdinaryShopService = main.ordinary_shop_service
	shop.config.temporary_offer_weights.card_pack_count = {"4": 1}
	shop.config.temporary_offer_weights.sticker_pack_count = {"2": 1}
	shop.config.temporary_offer_weights.single_card_count = {"1": 1}
	var seeds := RandomNumberGenerator.new()
	seeds.seed = 20261201
	var chosen := false
	for attempt: int in 70:
		shop.rng.seed = seeds.randi()
		if not main._generate_ordinary_shop(false): continue
		var small: Dictionary = {}
		var large: Dictionary = {}
		for offer: Dictionary in shop.offers:
			if offer.kind == "card_pack" and not offer.has("procurement_action"):
				var themes := small if offer.size == "small" else large
				themes[offer.pack_id] = true
		if small.size() == 2 and large.size() == 2:
			chosen = true
			break
	check(chosen, "正式生成四个卡包、两个纹章包和一张单卡，同规格卡包各有两个主题")
	if not chosen: quit(1); return
	await click(main.ordinary_shop_entry_button.get_global_rect().get_center())
	await move(Vector2(40, 650))
	await create_timer(0.25).timeout
	# 商品页隐藏时也会重建报价节点。显示回来后只指向商品，不再刷新商店。
	main._open_shop_card_services()
	var saved_offers := shop.offers.duplicate(true)
	shop.offers.clear()
	main._refresh_ordinary_shop_panel()
	shop.offers.assign(saved_offers)
	main._refresh_ordinary_shop_panel()
	main._close_shop_card_services()
	main.set_world_view(main.WorldView.BATTLEFIELDS, false)
	await create_timer(0.25).timeout
	var stacks: Array[Node] = main.ordinary_shop_offer_list.find_children("ShopPackStack_*", "Control", true, false).filter(func(stack: Node) -> bool: return stack.name in [&"ShopPackStack_small", &"ShopPackStack_large"])
	check(stacks.size() == 2, "小包与大包分别归入两堆")
	var small_stack: ShopPackStackView
	var large_stack: ShopPackStackView
	for stack: ShopPackStackView in stacks:
		if "small" in stack.name: small_stack = stack
		else: large_stack = stack
	check(small_stack._offers.size() == 2 and large_stack._offers.size() == 2, "每堆保留两件独立商品而非合并购买")
	var grid := small_stack.get_parent() as Control
	check(grid.scale == Vector2.ONE and large_stack.position.x < small_stack.position.x, "拥挤时大包和小包独立分堆，商品保持一倍原生尺寸")
	var last_group := grid.get_child(grid.get_child_count() - 1) as Control
	var reserve := maxf(large_stack.maximum_opening(), small_stack.maximum_opening())
	check(grid.get_parent().position.x + last_group.position.x + last_group.size.x + reserve <= main._shop_board_view.SCRAPER_POSITION.x,
		"最拥挤的货架依然保留完整展开距离")
	var all_level := true
	for tile: ShopOfferView in main.ordinary_shop_offer_list.find_children("ShopOffer_*", "Control", true, false):
		all_level = all_level and is_zero_approx(tile._visual.position.y) and is_zero_approx(tile._visual.rotation)
	check(all_level, "开店后所有未悬停商品保持陈列高度")
	await capture("stack-normal-2k" if is_2k else "stack-normal-720p")
	var back := small_stack._offers[0]
	var front := small_stack._offers[1]
	var point := back.get_global_rect().position + Vector2(6, 65)
	var front_origin := front.position
	var groups := main._shop_board_view._offer_groups as Array[Control]
	var rest_positions: Array[float] = []
	for group: Control in groups: rest_positions.append(group.position.x)
	var selected_group := groups.find(small_stack)
	await _move_on_stack(small_stack, point)
	await create_timer(0.2).timeout
	check(small_stack._hover_offer == back and back.z_index < front.z_index and not back.get_global_rect().intersects(front.get_global_rect()), "指向后层露出的包时使右包横移")
	var opening_distance := front.position.x - front_origin.x
	for group_index: int in groups.size():
		var expected_x := rest_positions[group_index] + (opening_distance if group_index > selected_group else 0.0)
		check(is_equal_approx(groups[group_index].position.x, expected_x), "隐藏期间重建的货位展开时保持正确位置：%s" % groups[group_index].name)
	for step: int in 10:
		await _move_on_stack(small_stack, point + Vector2(step % 2, 0))
	check(small_stack._hover_offer == back, "让位后的固定目标包不会反复切换")
	await capture("stack-hover-2k" if is_2k else "stack-hover-720p")
	await _move_on_stack(small_stack, Vector2(40, 650))
	await create_timer(0.2).timeout
	check(small_stack._hover_offer == null and front.position.is_equal_approx(front_origin), "移开后右包复位")
	for group_index: int in groups.size():
		check(is_equal_approx(groups[group_index].position.x, rest_positions[group_index]), "价格与商品组退回同一货位：%s" % groups[group_index].name)
	var index := int(back.get_meta("shop_offer_index"))
	var sibling_index := int(front.get_meta("shop_offer_index"))
	var count_before: int = main.owned_card_collection.get_cards().size()
	var gold_before: int = main.run_reward_state.gold
	if DisplayServer.get_name() == "headless":
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = small_stack.get_global_transform_with_canvas().affine_inverse() * point
		event.pressed = true
		small_stack._gui_input(event)
		event.pressed = false
		small_stack._gui_input(event)
	else:
		await click(point)
	await process_frame
	check(main.owned_card_collection.get_cards().size() == count_before + 3 and main.run_reward_state.gold == gold_before - 12 and main.ordinary_shop_service.offers[index].get("sold", false) and not main.ordinary_shop_service.offers[sibling_index].get("sold", false), "露出区域点击只购买目标小包，精确扣12金币并发3张卡")
	small_stack = main.ordinary_shop_offer_list.find_child("ShopPackStack_small", true, false) as ShopPackStackView
	check(small_stack._offers.size() == 1, "购买后剩余卡包重新叠放并保留报价")
	await _check_crossfade_opacity()
	await create_timer(1.1).timeout # 等待已提交的卡包开包动画完成
	main._toggle_ordinary_shop()
	DirAccess.remove_absolute(main.run_save_path)
	shell.queue_free()
	await process_frame
	print("D2-7 shop stack motion failures: ", failures)
	quit(1 if failures else 0)


func _check_crossfade_opacity() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var viewport := SubViewport.new()
	viewport.size = Vector2i(120, 158)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var source := CardData.new()
	var view := SHOP_CARD.instantiate() as ShopCardView
	view.configure_hidden(ShopCard.public_definition(source, {}), {})
	view.position = Vector2(10, 10)
	viewport.add_child(view)
	view._carousel_timer.stop()
	await RenderingServer.frame_post_draw
	var before := viewport.get_texture().get_image().get_pixel(60, 130)
	view._advance_carousel()
	await create_timer(ShopCard.CAROUSEL_FADE * 0.5).timeout
	await RenderingServer.frame_post_draw
	var middle := viewport.get_texture().get_image().get_pixel(60, 130)
	var amount: float = (view.card_frame.material as ShaderMaterial).get_shader_parameter("blend_amount")
	check(amount > 0 and amount < 1 and middle.a > 0.99 and before.a > 0.99, "真实渐变中间帧卡框仍完全不透明")
	viewport.get_texture().get_image().save_png("/private/tmp/project-card-shop-crossfade-middle.png")
	await create_timer(ShopCard.CAROUSEL_FADE).timeout
	await RenderingServer.frame_post_draw
	var after := viewport.get_texture().get_image().get_pixel(60, 130)
	check(before != after and after.a > 0.99 and view.card_frame.material == null, "渐变完成后显示新品级且清理过渡材质")
	viewport.queue_free()
	await process_frame
