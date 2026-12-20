extends SceneTree

const MAIN := preload("res://scenes/Main.tscn")
const KNIGHT := preload("res://resources/cards/heavy_knight.tres")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var main := MAIN.instantiate()
	main.run_save_path = "/private/tmp/rare-rune-scrape-test.json"
	root.add_child(main)
	await process_frame
	await process_frame
	main.scraper_count = 3
	main.emblem_library.set_scraper_count(3)
	var owned := OwnedCard.new()
	owned.initialize(KNIGHT, &"rare_scrape", 1)
	owned.is_new = false
	owned.resolved_runes.assign([CardData.ElementType.DARK, CardData.ElementType.WATER, CardData.ElementType.WATER])
	owned.rare_runes.assign([{"name":"宝剑","level":2}, {"name":"王冠","level":3}, {"name":"怀表","level":3}])
	main._open_card_inspection(KNIGHT, owned)
	await create_timer(0.32).timeout
	main.set_inspection_library_expanded(true)
	await create_timer(0.32).timeout
	main._toggle_rune_scraper_mode()
	var surface: InspectionCardSurface = main._inspection_surface
	var card := surface.card
	surface.tilt_locked = true
	surface.set_pointer_force(Vector2.ZERO)
	var rest := surface.position
	var center := card.rune_area_position + card.rune_slot_size * 0.5
	var step := Vector2(card.rune_slot_size.x + card.rune_spacing, 0)
	var point := surface.card_canvas_point(center + step)
	main.move_gamepad_scraper(point)
	var cover := card._rune_scrape_cover_icons[1] as TextureRect
	_check(not cover.has_node("RuneCutLight"), "悬停不发光")
	var rendered := DisplayServer.get_name() != "headless"
	var before := surface.viewport.get_texture().get_image() if rendered else null
	main.set_rune_scrape_pressed(true, point)
	if rendered:
		_check_dust(main, surface, before, 1)
	var light := cover.get_node_or_null("RuneCutLight") as ColorRect
	_check(light != null and not owned.rune_revealed[1] and surface._reveal_shake == null, "首次有效刮擦只透光，不震动")
	_check(main.scraper_count == 2, "首次擦除只扣一把刮刀")
	_check(main._rune_scraper_visual.get_global_rect().size == Vector2(59, 59) and owned.get_rune_scraped_pixel_count(1) > 9 and owned.get_rune_scraped_pixel_count(1) <= 144, "原生斜刃按检视像素命中，落在12×12刀头范围内")
	# 小刀单击可能只露出暗底，横刮一笔让王冠亮纹也露出来。
	main.move_gamepad_scraper(surface.card_canvas_point(center + step + Vector2(-7, 0)))
	main.move_gamepad_scraper(surface.card_canvas_point(center + step + Vector2(7, 0)))
	main.move_gamepad_scraper(point)
	await create_timer(0.34).timeout
	main.move_gamepad_scraper(point)
	_check(cover.get_node_or_null("RuneCutLight") == light and cover.get_child_count() == 1, "停刀时边光沿切口保留，重复刮擦不叠加")
	if DisplayServer.get_name() != "headless":
		await _check_cut_pixels(surface, cover, light, owned)
	card.set_owned_card(owned)
	cover = card._rune_scrape_cover_icons[1]
	_check(cover.has_node("RuneCutLight"), "刷新卡面时保留未刮完的边光")
	for row in range(-10, 12, 2):
		for side in [-1, 1]:
			main.move_gamepad_scraper(surface.card_canvas_point(center + step + Vector2(side * 10, row)))
			if owned.rune_revealed[1]: break
		if owned.rune_revealed[1]: break
	main.set_rune_scrape_pressed(false, point)
	_check(owned.rune_revealed[1] and main.scraper_count == 2, "达到阈值揭晓，原槽没有重复扣费")
	_check(not is_instance_valid(cover) and card.has_node("RuneRevealLight"), "刮完由双侧边光切换为符文爆亮")
	var pieces := card.get_node_or_null("RuneCoverShatter1") as MultiMeshInstance2D
	_check(pieces != null and owned.rune_scrape_masks[1].is_empty(), "揭晓时清空逻辑擦痕并保留碎裂动画")
	if pieces != null and DisplayServer.get_name() != "headless":
		var mask := (pieces.material.get_shader_parameter("remaining_mask") as Texture2D).get_image()
		var remaining := mask.get_data().count(255)
		_check(remaining > 0 and remaining <= 1308, "碎裂遮罩排除透明角和跨过80%门槛的最后一刀")
		_check_coating(pieces, before, surface, 1)
	var shake := surface._reveal_shake
	var full_strength := surface._shake_strength
	_check(is_instance_valid(shake), "三级揭晓触发整卡震动")
	if is_instance_valid(shake):
		shake.pause()
		shake.custom_step(0.018)
		_check(surface.effect.get_shader_parameter("visual_offset") != Vector2.ZERO, "合成卡面有震动位移")
		_check(surface.position == rest and surface.card_canvas_point(center + step).is_equal_approx(point), "刮刀坐标与布局不漂移")
		shake.play()
	var peak: Image
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		peak = surface.viewport.get_texture().get_image()
	await create_timer(0.28).timeout
	_check(surface.effect.get_shader_parameter("visual_offset") == Vector2.ZERO and card.has_node("RuneRevealLight"), "整卡停震后符文余光仍在淡出")
	await create_timer(0.72).timeout
	_check(not is_instance_valid(pieces), "细粉散尽后移除碎片网格")
	_check(card.has_node("RuneRevealLight"), "揭晓一秒时仍有镭射余光")
	var afterglow: Image
	if peak != null:
		afterglow = surface.viewport.get_texture().get_image()
	await create_timer(1.08).timeout
	if peak != null:
		var normal := surface.viewport.get_texture().get_image()
		_check_flash_pixels(peak, afterglow, normal, card.get_global_rect().position + center + step, surface.render_scale)
	_check(surface.effect.get_shader_parameter("visual_offset") == Vector2.ZERO and not card.has_node("RuneRevealLight"), "震动归零且余光已回收")
	_check(card.get_highlighted_rune_indices().is_empty() and card.rune_row.get_child(1).get_child(0).material == null, "单枚未成牌回归原色")
	var second := surface.card_canvas_point(center)
	main.set_rune_scrape_pressed(true, second)
	main.set_rune_scrape_pressed(false, second)
	_check(not card._rune_scrape_cover_icons[0].has_node("RuneCutLight"), "二级动刀时没有三级切口镭射")
	var partial := owned.get_rune_scrape_mask_bytes(0)
	_exit_tool(true, second)
	_check(owned.rune_revealed[0] and surface._reveal_shake != shake and not main._rune_scraper_mode, "Esc 收刀时二级也震动")
	var second_pieces := card.get_node_or_null("RuneCoverShatter0") as MultiMeshInstance2D
	var glow := card.get_node_or_null("RuneRevealLight") as ColorRect
	var mid_strength := surface._shake_strength
	_check(second_pieces != null and glow != null and glow.material.get_shader_parameter("elemental") and not owned.rune_revealed[2], "二级揭晓叠加元素光，未动刀的槽不揭晓")
	_check(mid_strength > 0 and mid_strength < full_strength, "二级震幅弱于三级")
	if second_pieces != null and DisplayServer.get_name() != "headless":
		var mask := (second_pieces.material.get_shader_parameter("remaining_mask") as Texture2D).get_image()
		_check(mask.get_data() == RuneRevealCoverStyle.create_mask_image(partial, true).get_data(), "收刀碎裂沿用本槽准确刮痕")
	shake = surface._reveal_shake
	CardView._start_active_rune_flow_if_needed()
	await process_frame
	await process_frame
	main._toggle_rune_scraper_mode()
	var third := surface.card_canvas_point(center + step * 2.0)
	main.set_rune_scrape_pressed(true, third)
	main.set_rune_scrape_pressed(false, third)
	_check(not owned.rune_revealed[2] and main.scraper_count == 0, "三级轻刮待补全")
	_exit_tool(false, third)
	_check(owned.rune_revealed[2] and surface._reveal_shake != shake and card.has_node("RuneCoverShatter2"), "右键收刀也触发震动和碎裂")
	_check(card.get_highlighted_rune_indices() == [1, 2] and card.is_rune_using_active_animation(1) and card.is_rune_using_active_animation(2), "双鸣两枚立即接入已有流光周期")
	var foil := card.rune_row.get_child(2).get_child(0).material as ShaderMaterial
	var phase: float = foil.get_shader_parameter("phase")
	await create_timer(2.08).timeout
	_check(not card.has_node("RuneRevealLight") and foil.get_shader_parameter("holographic") and foil.get_shader_parameter("phase") != phase, "外扩结束后保持流动镭射")
	main._close_card_inspection(true)
	await process_frame
	var plain := OwnedCard.new()
	plain.initialize(KNIGHT, &"plain_scrape", 2)
	plain.is_new = false
	plain.art_finish = CardAppearance.Art.OVERFRAME
	main.scraper_count = 2
	main.emblem_library.set_scraper_count(2)
	main._open_card_inspection(KNIGHT, plain)
	await create_timer(0.32).timeout
	main.set_inspection_library_expanded(true)
	await create_timer(0.32).timeout
	main._toggle_rune_scraper_mode()
	surface = main._inspection_surface
	card = surface.card
	if rendered:
		before = surface.viewport.get_texture().get_image()
	for index in 2:
		point = surface.card_canvas_point(center + step * index)
		main.set_rune_scrape_pressed(true, point)
		if index == 0 and rendered:
			main.move_gamepad_scraper(surface.card_canvas_point(center + Vector2(8, 0)))
			_check_dust(main, surface, before, index)
		main.set_rune_scrape_pressed(false, point)
	_exit_tool(false, point)
	_check(plain.rune_revealed == [true, true, false] and main.scraper_count == 0, "右键同时补完两枚已付费普通符文，不重复扣刀")
	_check(card.has_node("RuneCoverShatter0") and card.has_node("RuneCoverShatter1") and not card.has_node("RuneCoverShatter2") and not card.has_node("RuneRevealLight"), "普通符文各自碎裂，且无镭射爆亮")
	_check(surface._shake_strength > 0 and surface._shake_strength < mid_strength, "一级轻震，多个槽同时收刀不会叠加震幅")
	if rendered:
		for index in 2:
			_check_coating(card.get_node("RuneCoverShatter%d" % index), before, surface, index)
	await create_timer(0.65).timeout
	_check(not card.has_node("RuneCoverShatter0") and not card.has_node("RuneCoverShatter1") and surface.effect.get_shader_parameter("visual_offset") == Vector2.ZERO, "同时碎裂后回收干净")
	main._close_card_inspection(true)
	main.queue_free()
	await process_frame
	print("Rare rune scrape: %d failures" % failures)
	quit(failures)


func _check_coating(pieces: MultiMeshInstance2D, before: Image, surface: InspectionCardSurface, index: int) -> void:
	var texture := pieces.material.get_shader_parameter("coating") as Texture2D
	# 揭晓刚重建的 HBox 尚未排版，直接核对实际碎片网格落在卡面的区域。
	var size := Vector2i.ONE * RuneRevealCoverStyle.MASK_SIZE
	var rect := Rect2i(Vector2i(pieces.global_position * surface.render_scale) - size / 2, size)
	_check(texture != null and texture.get_image().get_data() == before.get_region(rect).get_data(), "残片和粉末保留动刀前整槽合成色，槽位 %d" % index)


func _check_dust(main: Node, surface: InspectionCardSurface, before: Image, index: int) -> void:
	var dust := main._inspection_overlay.get_node("RuneScrapeDust") as Node2D
	var cover := surface.card._rune_scrape_cover_icons[index] as TextureRect
	var valid: bool = not dust._chips.is_empty()
	for chip in dust._chips:
		var canvas_point: Vector2 = dust.get_global_transform_with_canvas() * chip.origin
		var local := surface.card_point(surface.get_global_transform_with_canvas().affine_inverse() * canvas_point)
		var at := Vector2i((surface.card.position + local) * surface.render_scale)
		var pixel := at - Vector2i(cover.get_global_rect().position * surface.render_scale)
		valid = valid and main._inspection_owned_card.has_rune_scraped_pixel(index, pixel)
		valid = valid and chip.color == before.get_pixelv(at) and chip.side in [2, 3]
	_check(valid, "刀头方粒逐粒对应实际刮掉的像素和动刀前的合成色，槽位 %d" % index)


func _exit_tool(escape: bool, point: Vector2) -> void:
	var event: InputEvent
	if escape:
		var key := InputEventKey.new()
		key.keycode = KEY_ESCAPE
		event = key
	else:
		var button := InputEventMouseButton.new()
		button.button_index = MOUSE_BUTTON_RIGHT
		button.position = point
		event = button
	event.set("pressed", true)
	root.push_input(event, true)
	event.set("pressed", false)
	root.push_input(event, true)


func _check_flash_pixels(peak: Image, fading: Image, normal: Image, center: Vector2, scale: float) -> void:
	# 流动色带会改变单点明暗，按整枚水系王冠的亮纹统计亮度与色相。
	var samples := 0
	var hues := {}
	var gain := 0.0
	var remaining := 0.0
	for y in range(-11, 12):
		for x in range(-11, 12):
			if not OwnedCard.is_rune_cover_pixel(Vector2i(x + 11, y + 11)): continue
			var at := Vector2i((center + Vector2(x, y)) * scale)
			var base := normal.get_pixelv(at)
			if base.b <= 0.65: continue
			var flash := peak.get_pixelv(at)
			samples += 1
			gain += flash.get_luminance() - base.get_luminance()
			remaining += fading.get_pixelv(at).get_luminance() - base.get_luminance()
			if flash.s > 0.35 and flash.v > 0.8:
				hues[int(flash.h * 6.0)] = true
	_check(hues.size() >= 4 and gain > samples * 0.12, "爆亮时纹样同时保留多种高亮镭射色")
	_check(remaining > 0.0 and remaining < gain, "一秒时余光减弱，两秒后恢复原色")


func _check_cut_pixels(surface: InspectionCardSurface, cover: TextureRect, light: ColorRect, owned: OwnedCard) -> void:
	await RenderingServer.frame_post_draw
	var lit := surface.viewport.get_texture().get_image()
	await create_timer(0.24).timeout
	await RenderingServer.frame_post_draw
	var later := surface.viewport.get_texture().get_image()
	light.hide()
	await process_frame
	await RenderingServer.frame_post_draw
	var unlit := surface.viewport.get_texture().get_image()
	light.show()
	var covered := 0
	var exposed := 0
	var moving_ink := 0
	var spill := 0
	# 水纹的红通道为零。切口两侧都有白芯，离开柔边后只保留水纹的呼吸镭射。
	var bounds := Rect2i(Vector2i(cover.get_global_rect().position * surface.render_scale), Vector2i.ONE * RuneRevealCoverStyle.MASK_SIZE)
	var mask := RuneRevealCoverStyle.create_mask_image(owned.get_rune_scrape_mask_bytes(1))
	var mask_rect := Rect2i(Vector2i.ZERO, mask.get_size())
	var inner := 0
	var outer := 0
	var mismatches := 0
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			var p := Vector2i(x, y) - bounds.position
			if not RuneRevealCoverStyle.is_mask_pixel(p): continue
			var open := mask.get_pixelv(p).r > 0.5
			var near := false
			for step in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				var neighbor: Vector2i = p + step
				if RuneRevealCoverStyle.is_mask_pixel(neighbor) and (mask.get_pixelv(neighbor).r > 0.5) != open:
					near = true
					break
			if near:
				if open: inner += 1
				else: outer += 1
				if minf(lit.get_pixel(x, y).r, later.get_pixel(x, y).r) < 0.72: mismatches += 1
			elif maxf(lit.get_pixel(x, y).r, later.get_pixel(x, y).r) > 0.81 and unlit.get_pixel(x, y).r < 0.81:
				# 斜线和白芯外的过渡像素可以泛白，超过三格的光粒不能叠白。
				var region := Rect2i(p - Vector2i(3, 3), Vector2i(7, 7)).intersection(mask_rect)
				if not mask.get_region(region).get_data().has(0 if open else 255):
					mismatches += 1
	_check(inner > 0 and outer > 0 and mismatches == 0, "三级切口两侧白芯连续，外侧逸散光和光粒保留水纹颜色")
	for y in range(-1, 24):
		for x in range(-1, 24):
			var point := Vector2i(x, y)
			var at := Vector2i((cover.get_global_rect().position + Vector2(point) + Vector2(0.5, 0.5)) * surface.render_scale)
			if lit.get_pixelv(at) == unlit.get_pixelv(at): continue
			if not OwnedCard.is_rune_cover_pixel(point):
				spill += 1
			elif owned.has_rune_scraped_pixel(1, point * 4 + Vector2i(2, 2)):
				exposed += 1
				if unlit.get_pixelv(at).b > 0.65 and later.get_pixelv(at) != lit.get_pixelv(at):
					moving_ink += 1
			else:
				covered += 1
	_check(covered > 12 and covered < 260 and exposed > 0 and spill == 0, "切口两侧透光，圆形轮廓外无残光")
	_check(moving_ink > 0, "停刀时已露出的水系亮纹仍有镭射变化")
