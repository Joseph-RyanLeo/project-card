extends "res://tests/d2_7_shop_presentation_test.gd"

## 原生输入验收：失败购买保留轮播，成功交易补位，检视往返及开包只结算一次。
func _run() -> void:
	create_timer(60.0).timeout.connect(func(): push_error("商店动画验收超时"); quit(1))
	shell = DISPLAY.instantiate()
	shell.get_node("RenderContainer/InternalViewport/DesignCanvas/Main").short_maze_enabled = false
	root.add_child(shell)
	shell.apply_display_mode(DisplayScript.DisplayMode.WINDOW_2K if OS.get_cmdline_user_args().has("2k") else DisplayScript.DisplayMode.WINDOW_720P)
	await create_timer(0.7).timeout
	main = shell.main_screen
	main.run_save_path = "/private/tmp/project-card-shop-animation-state.json"
	main.run_reward_state.gold = 200
	main.ordinary_shop_service.rng.seed = 12
	await click(main.ordinary_shop_entry_button.get_global_rect().get_center())
	await create_timer(0.45).timeout
	var original: Array = main.ordinary_shop_service.offers.duplicate(true)
	var definition: CardData
	for card: CardData in main._get_shop_card_definitions():
		if card.card_type == CardData.CardType.MINION and card.rarity == CardData.Rarity.I:
			definition = card
			break
	check(definition != null, "真实卡池提供暗单测试随从")
	if definition == null: quit(1); return
	var pack: Dictionary
	var sticker: Dictionary
	var scraper: Dictionary
	for offer: Dictionary in original:
		if offer.kind == "card_pack" and pack.is_empty(): pack = offer
		if offer.kind == "sticker_pack" and sticker.is_empty(): sticker = offer
		if offer.kind == "scraper": scraper = offer
	check(not pack.is_empty() and not sticker.is_empty(), "真实生成商品提供卡包及贴纸包")
	var hidden := {"kind": "single_card", "card_id": String(definition.id), "hidden": true, "hint": "card_type", "price": 8, "instance_seed": "13", "offer_id": "animation_hidden"}
	var visible: Dictionary = hidden.duplicate(true)
	visible.hidden = false
	visible.offer_id = "animation_visible"
	main.ordinary_shop_service.offers.clear()
	for offer: Dictionary in [pack, hidden, sticker, visible, scraper]:
		main.ordinary_shop_service.offers.append(offer)
	main._refresh_ordinary_shop_panel()
	await create_timer(1.2).timeout
	var dark_tile := _tile(1) as ShopOfferView
	var dark := dark_tile._hover_surface.card as ShopCardView
	var timer := dark._carousel_timer
	check(dark._carousel_index > 0, "暗单轮播已经离开初始形态")
	main.run_reward_state.gold = 0
	var before_rng: int = main.ordinary_shop_service.rng.state
	var previous_frame := dark._carousel_index
	await click(dark_tile.get_global_rect().get_center())
	check(_tile(1) == dark_tile and dark._carousel_timer == timer and dark._carousel_index >= previous_frame, "金币不足点击暗卡不会重建节点或重置轮播")
	check(main.run_reward_state.gold == 0 and main.ordinary_shop_service.rng.state == before_rng and not hidden.get("sold", false), "失败购买不扣款或推进商品随机流")
	main.run_reward_state.gold = 200
	main._refresh_ordinary_shop_panel()
	var gold_before: int = main.run_reward_state.gold
	await click(_tile(4).get_global_rect().get_center())
	check(_tile(1) == dark_tile and dark._carousel_timer == timer and dark._carousel_index >= previous_frame, "购买刮刀后暗单继续使用原轮播节点")
	check(main.run_reward_state.gold == gold_before - int(scraper.price), "服务购买正确结算")
	check(main._shop_board_view._header._gold_icon.visible and _tile(4)._visual.modulate.r > 1.0, "买刮刀同时播放金币与刀身反馈")
	# 明暗单均从商店图片实际位置放大，关闭时仍保留表面用于回退。
	for index: int in [1, 3]:
		var source := main._shop_offer_art(index) as Control
		await click(_tile(index).get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
		check(is_instance_valid(main._inspection_surface) and main._inspection_surface.scale.x < 4.0 and not source.visible, "单卡检视从商品原尺寸开始放大")
		if index == 1:
			check(main._inspection_card_view._carousel_index == dark._carousel_index and main._inspection_card_view.card_data.rarity == dark.card_data.rarity, "暗单放大沿用当前公开轮播形态")
		await create_timer(0.3).timeout
		check(main._inspection_surface.scale.is_equal_approx(Vector2(4, 4)), "单卡检视到达基础4倍")
		await key(KEY_ESCAPE)
		check(is_instance_valid(main._inspection_overlay) and main._inspection_closing, "取消单卡检视进入回退动画")
		await create_timer(0.25).timeout
		check(not is_instance_valid(main._inspection_overlay) and source.visible, "单卡回退后恢复原商品")
	for index: int in [0, 2]:
		var source := main._shop_offer_art(index) as Control
		await click(_tile(index).get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
		check(is_instance_valid(main._inspection_surface) and main._inspection_surface.scale.x < 4.0 and not source.visible, "包装检视从商品原尺寸开始放大")
		await create_timer(0.3).timeout
		check(main._inspection_surface.scale.is_equal_approx(Vector2(4, 4)), "包装检视到达基础4倍")
		await key(KEY_ESCAPE)
		check(is_instance_valid(main._inspection_overlay) and main._inspection_closing, "包装取消检视有回退而非立即消失")
		await create_timer(0.25).timeout
		check(not is_instance_valid(main._inspection_overlay) and source.visible, "包装回退结束恢复陈列图片")
	var point := shop_pack_press_point(_tile(0))
	var canvas_point: Vector2 = shell.render_container.get_global_transform_with_canvas() * point
	Input.warp_mouse(canvas_point)
	await move(point)
	await create_timer(ShopPackStackView.OPEN_SECONDS + 0.05).timeout
	gold_before = main.run_reward_state.gold
	before_rng = main.ordinary_shop_service.rng.state
	# 同一帧按下并松开时，下一帧也不能再弹金币。
	send_shop_pack_button(canvas_point, true)
	var clicked: Node2D = main._shop_pack_payment
	send_shop_pack_button(canvas_point, false)
	await process_frame
	check(is_instance_valid(clicked) and clicked._emitted == 0 and not is_instance_valid(main._shop_pack_payment) and main.run_reward_state.gold == gold_before, "快速点一下卡包不扣款，也不会在松手后弹出金币")
	# 松手时同时覆盖空中和已经到达包装的金币。
	var pressed_pack := _tile(0) as ShopOfferView
	var stack := pressed_pack.get_parent() as ShopPackStackView
	# 固定叠包焦点，退款的时序不受系统窗口真实光标的重新定位干扰。
	stack.set_gamepad_offer(pressed_pack)
	pressed_pack.set_gamepad_hover(true)
	pressed_pack.begin_purchase()
	var cancelled: Node2D = main._shop_pack_payment
	if not is_instance_valid(cancelled):
		check(false, "按住卡包立即开始金币付款")
		quit(1)
		return
	while cancelled._landed == 0 and is_instance_valid(main._shop_pack_payment): await process_frame
	var withdrawn: int = cancelled._emitted
	var mixed: bool = cancelled._landed > 0 and withdrawn > cancelled._landed
	check(mixed and main.run_reward_state.gold == gold_before - withdrawn and not pack.get("sold", false), "松手前同时有已入包及空中的金币，每枚飞出时已扣款")
	var header: Control = main._shop_board_view._header
	check(int(header._gold.text) == gold_before and header._gold_delta == -withdrawn, "付款金币逐枚加入红色待扣额，余额保持原值")
	check(header._gold_impacts.is_empty(), "付款金币飞出余额时不触发落袋的圆形脉冲")
	if not mixed: quit(1); return
	var saved_during: int = main.save_run_to_path(main.run_save_path)
	var temporary_save: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(main.run_save_path))
	check(saved_during == OK and temporary_save.reward_state.gold == gold_before and not temporary_save.ordinary_shop_state.offers[0].get("sold", false), "付款途中保存仍记录未成交余额和报价")
	pressed_pack.finish_purchase(true)
	stack.set_gamepad_offer(null)
	pressed_pack.set_gamepad_hover(false)
	await process_frame
	check(cancelled._return_elapsed >= 0.0 and cancelled._return_from.size() == withdrawn and main.run_reward_state.gold == gold_before - withdrawn, "松手后每枚已扣金币都进入退回序列，停留时余额不变")
	var airborne: int = cancelled._landed
	var hover_point: Vector2 = cancelled._returning_position(airborne)
	var turn_age: float = cancelled._return_turning_age(airborne)
	var from: Vector2 = cancelled._origin
	var to: Vector2 = cancelled._return_pack
	var midpoint: Vector2 = cancelled._flight_position(from, to, 0.5)
	var line_y := lerpf(from.y, to.y, inverse_lerp(from.x, to.x, midpoint.x))
	check(midpoint.y > line_y and cancelled._outbound_start(airborne).y >= from.y, "付款轨迹向下弯，余额附近的起飞点不越过顶栏")
	await create_timer(0.07).timeout
	var hover_next: Vector2 = cancelled._returning_position(airborne)
	check(cancelled._return_flight_age(airborne) < 0.0 and is_equal_approx(hover_next.x, hover_point.x) and not is_equal_approx(hover_next.y, hover_point.y) and cancelled._return_turning_age(airborne) > turn_age, "空中金币撤回前持续自转并上下浮动")
	var refund := {"count": 0, "per_coin": true}
	cancelled.coin_returned.connect(func():
		refund.count += 1
		refund.per_coin = refund.per_coin and main.run_reward_state.gold == gold_before - withdrawn + refund.count \
			and header._gold_delta == -withdrawn + refund.count and int(header._gold.text) == gold_before \
			and not header._gold_impacts.is_empty())
	await cancelled.finished
	check(refund.count == withdrawn and refund.per_coin and main.run_reward_state.gold == gold_before and not pack.get("sold", false) and main.ordinary_shop_service.rng.state == before_rng, "全部金币逐枚退回余额图标，卡包报价和随机流未成交")
	check(not header._pending_gold.visible and int(header._gold.text) == gold_before, "退款清零红色待扣额且余额始终不跳动")
	# 真实长按成交保存失败时，也由同一个退回流程返还已扣的金币。
	main.run_save_path = "/private/tmp/project-card-shop-missing-directory/state.json"
	await hold_shop_pack(_tile(0))
	if is_instance_valid(main._shop_pack_payment): await main._shop_pack_payment.finished
	check(not is_instance_valid(main._inspection_overlay) and not pack.get("sold", false) and main.run_reward_state.gold == gold_before and main.ordinary_shop_service.rng.state == before_rng, "存档失败逐枚退回预付款，不误播放开包")
	main.run_save_path = "/private/tmp/project-card-shop-animation-state.json"
	pack.price = 80 # 高价付款覆盖密集发射，退款仍用上面的实际报价
	for index: int in [0, 2]:
		# 检视关闭后仍可能播放入藏动画，结束信号发出后再进行下一笔购买。
		if is_instance_valid(main._card_acquisition):
			await main._card_acquisition.finished
		var offer: Dictionary = main.ordinary_shop_service.offers[index]
		gold_before = main.run_reward_state.gold
		if index == 0:
			point = shop_pack_press_point(_tile(index))
			Input.warp_mouse(shell.render_container.get_global_transform_with_canvas() * point)
			await move(point)
			await create_timer(ShopPackStackView.OPEN_SECONDS + 0.05).timeout
		var old_origin := dark_tile._visual.get_global_transform_with_canvas().origin
		var reflow := {}
		if index == 0:
			# 付费完成同一帧检查补位起点，避开开包首帧编译着色器的时间差。
			_tile(index).purchase_hold_started.connect(func():
				var flight: Node2D = main._shop_pack_payment
				if not is_instance_valid(flight): return
				reflow.uncommitted = main.run_reward_state.gold == gold_before and not offer.get("sold", false)
				reflow.emitted = 0
				reflow.landed = 0
				flight.coin_emitted.connect(func(_remaining: int):
					reflow.emitted += 1
					reflow.uncommitted = reflow.uncommitted and main.run_reward_state.gold == gold_before - reflow.emitted and not offer.get("sold", false))
				flight.coin_landed.connect(func(_remaining: int):
					reflow.landed += 1
					reflow.duration = flight._elapsed
					reflow.uncommitted = reflow.uncommitted and not offer.get("sold", false))
				flight.finished.connect(func():
					reflow.position = dark_tile._visual.get_global_transform_with_canvas().origin
					reflow.offset = dark_tile._reflow_offset
					reflow.displayed_gold = int(header._gold.text)
					reflow.pending_gold = header._gold_delta, CONNECT_ONE_SHOT), CONNECT_ONE_SHOT)
		var card_count: int = main.owned_card_collection.get_cards().size()
		var sticker_count: int = main.emblem_library.get_inventory_state().size()
		if index == 0:
			await hold_shop_pack(_tile(index))
			if is_instance_valid(main._shop_pack_payment): await main._shop_pack_payment.finished
		else:
			await click(_tile(index).get_global_rect().get_center())
		check(main._shop_pack_opening and main._inspection_surface.scale.x < 4.0, "成功购买从点击的包装位置放大进入开包")
		check(main.run_reward_state.gold == gold_before - int(offer.price) and offer.get("sold", false), "动画开始前已完成单次扣款并标记售出")
		check(_tile(1) == dark_tile and dark._carousel_timer == timer, "成功买包后未购买暗卡仍保留原节点和计时器")
		if index == 0:
			check(reflow.get("uncommitted", false) and reflow.get("emitted", 0) == int(offer.price) and reflow.get("landed", 0) == int(offer.price), "金币飞出时逐枚扣款，最后一枚抵达才成交")
			check(not reflow.is_empty() and absf(reflow.offset) > 1.0 and absf(reflow.position.x - old_origin.x) < 2.0, "售出商品后通过位置补偿平滑补位")
			check(reflow.get("duration", INF) <= 1.5 and reflow.landed == 80, "80枚付款含悬浮和飞行在1.5秒内全部抵达")
			check(reflow.get("displayed_gold", -1) == gold_before and reflow.get("pending_gold", 0) == -int(offer.price), "成交时余额保持原值并显示完整红色待扣额")
			await create_timer(header.GOLD_SETTLE_DELAY - 0.12).timeout
			check(int(header._gold.text) == gold_before and header._gold_delta == -int(offer.price), "最后一枚付款金币抵达后等待两秒才滚动扣款")
			await create_timer(0.12 + header.GOLD_SETTLE_SECONDS * 0.5).timeout
			check(header._gold_delta < 0 and int(header._gold.text) < gold_before
				and int(header._gold.text) + header._gold_delta == main.run_reward_state.gold, "付款余额向下滚动与红色待扣额减少同步")
		var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(main.run_save_path))
		check(not saved.is_empty(), "动画开始时交易已经写入真实存档")
		main._on_ordinary_shop_offer_pressed(index)
		await key(KEY_ESCAPE)
		check(main._shop_pack_opening and is_instance_valid(main._inspection_overlay), "开包期间重复购买与关闭不会中断或二次结算")
		if index == 0:
			await create_timer(0.35).timeout
			check(main._card_pack_opening.phase == CardPackOpening.Phase.SEALED, "卡包放大后等待玩家撕开")
			await click(Vector2(640, 340), MOUSE_BUTTON_RIGHT)
			await create_timer(1.7).timeout
			var sequence: CardPackOpening = main._card_pack_opening
			for card_index: int in sequence.cards.size():
				check(main._inspection_owned_card == sequence.cards[card_index], "揭卡绑定本次购买的实际实例")
				await click(main._inspection_surface.get_global_rect().get_center())
				await create_timer(1.05).timeout
		else:
			await create_timer(0.35).timeout
			var sequence = main._sticker_pack_opening
			check(sequence != null and sequence.phase == sequence.Phase.SEALED, "贴纸包等待揭开上半封皮")
			await click(main._inspection_surface.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
			await create_timer(1.5).timeout
			check(sequence.phase == sequence.Phase.REVEALED, "贴纸包卷起封皮并抽出整张贴纸")
			await capture("opening-" + str(index))
			await click(main._inspection_surface.get_global_rect().get_center())
			await create_timer(0.07).timeout
			await click(Vector2(640, 340))
			var deadline := Time.get_ticks_msec() + 5000
			while is_instance_valid(main._inspection_overlay) and Time.get_ticks_msec() < deadline:
				await process_frame
		check(not is_instance_valid(main._inspection_overlay) and not main._shop_pack_opening and main.ordinary_shop_open, "开包结束自动回到商店")
		check(main.run_reward_state.gold == gold_before - int(offer.price), "开包结束没有额外扣款")
		check(main.owned_card_collection.get_cards().size() == card_count + (offer.cards.size() if index == 0 else 0) and main.emblem_library.get_inventory_state().size() == sticker_count + (offer.stickers.size() if index == 2 else 0), "开包奖励只入库一次")
	check(is_zero_approx(dark_tile._reflow_offset), "补位动画结束回到逻辑位置")
	main._close_card_inspection(true)
	main._toggle_ordinary_shop()
	await create_timer(0.3).timeout
	DirAccess.remove_absolute(main.run_save_path)
	shell.queue_free()
	await process_frame
	print("D2-7 shop animation failures: ", failures)
	quit(1 if failures else 0)
