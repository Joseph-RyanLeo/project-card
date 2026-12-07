extends "res://tests/card_foil_pointer_light_test.gd"

const TUNER = preload("res://scripts/tools/card_texture_tuner.gd")
const OUTPUT := "/private/tmp/project-card-film/preview"


func pointer(surface: InspectionCardSurface, value: Vector2) -> void:
	surface.set_process(false)
	surface.effect.set_shader_parameter("use_3d", false)
	surface.set_pointer_force(value)


func _run() -> void:
	create_timer(60).timeout.connect(func(): push_error("实验闪卡专项超时"); quit(1))
	root.size = Vector2i(1280, 900)
	root.gui_embed_subwindows = true
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	DirAccess.make_dir_recursive_absolute("/private/tmp/project-card-film")
	var shared: Resource = CardFinishPreview.SETTINGS
	var original := shared.duplicate(true)
	var bytes := FileAccess.get_file_as_bytes(Settings.PATH)
	var fixture := Settings.new()
	var path := "/private/tmp/project-card-film/settings.tres"
	check(ResourceSaver.save(fixture, path) == OK, "试验使用隔离配置")
	var tuner := TUNER.new()
	tuner.settings_path = path
	tuner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(tuner)
	await process_frame
	check(tuner.style_selector.item_count == 10 and tuner.tabs.get_tab_count() == 8, "星砂闪和 Poke 闪各有独立风格与调参页")
	check(is_equal_approx(tuner.sliders.frosted_shadow_visibility.value, 0.20), "磨砂闪页提供独立的暗处颗粒滑块，默认20%")
	var militia := tuner._paths.find("res://resources/cards/militia.tres")
	tuner.card_selector.select(militia)
	var all_poses := Image.create(540 * 3, 688 * 2, false, Image.FORMAT_RGBA8)
	for index: int in [6, 7]:
		tuner.style_selector.select(index)
		tuner._select_style(index)
		await process_frame
		var kind := index - 5
		var key := "frosted" if kind == 1 else "fingerprint"
		check(tuner.tabs.current_tab == index - 2, "工艺选项与参数页同步")
		check(tuner.previews.all(func(s: InspectionCardSurface): return int(s.card._finish_controller._art_material.get_shader_parameter("film_kind")) == kind and s.render_scale == 4), "三张真实卡牌使用新工艺和4倍合成")
		var surface: InspectionCardSurface = tuner.previews[0]
		var renderer = surface.card._finish_controller
		var pose_images: Array[Image] = []
		for pose: Vector2 in [Vector2(-0.75, -0.3), Vector2.ZERO, Vector2(0.8, 0.35)]:
			pointer(surface, pose)
			pose_images.append(await shot(surface))
		var lit: Image = pose_images[2]
		check(pose_images[0].get_data() != lit.get_data(), "左右检视有不同的实际GPU反光")
		check((await shot(surface)).get_data() == lit.get_data(), "静止纹理不随时间跳动")
		for column: int in 3: all_poses.blit_rect(pose_images[column], Rect2i(Vector2i.ZERO, lit.get_size()), Vector2i(column * 540, (kind - 1) * 688))
		tuner.controls[key + "_strength"].value = 0
		var unlit := await shot(surface)
		var changed := compare(unlit, lit, surface.card, surface)
		check((changed.role_changed == 0 if kind == 1 else changed.role_changed > 500) and changed.background > 50 and changed.frame > 10 and changed.title == 0, "磨砂只处理背景与框，指纹另处理人物，文字均保持原样")
		if kind == 1:
			var white_pixels := 0
			var tinted_pixels := 0
			for y: int in range(30, 80):
				for x: int in [1, 2]:
					var at := Vector2i((Vector2(x, y) + surface.card.position) * surface.render_scale)
					var delta := lit.get_pixelv(at) - unlit.get_pixelv(at)
					if delta.r + delta.g + delta.b < 0.03: continue
					white_pixels += 1
					if absf(delta.r - delta.g) > 0.009 or absf(delta.g - delta.b) > 0.009: tinted_pixels += 1
			check(white_pixels > 10 and tinted_pixels == 0, "磨砂新增的GPU反光为白色")
		tuner.controls[key + "_strength"].value = fixture.get(key + "_strength")
		if kind == 1: await _check_frosted_grain(tuner, surface)
		# 固定鼠标位置，只改变最近有效方向。旧薄膜即使移动光带也过不了此检查。
		pointer(surface, Vector2.ZERO)
		var directions: Array[Image] = []
		for direction: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
			for material: ShaderMaterial in [renderer._art_material, renderer._background_material, renderer._frame_material]:
				material.set_shader_parameter("flash_direction_force", direction)
			directions.append(await shot(surface))
		check(directions[0].get_data() != directions[1].get_data(), "仅转动反光方向就会改变实际薄膜画面")
		tuner.controls[key + "_density"].value = 60
		check((await shot(surface)).get_data() != lit.get_data(), "颗粒／曲纹密度即时改变实际画面")
		tuner.controls[key + "_density"].value = fixture.get(key + "_density")
		# 原生右键事件走预览区回调，放大后仍允许左侧参数刷新。
		var event := InputEventMouseButton.new()
		event.position = surface.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_RIGHT
		event.pressed = true
		root.push_input(event, true)
		await process_frame
		await process_frame
		check(is_instance_valid(tuner._inspection), "新工艺右键可以放大检视")
		if is_instance_valid(tuner._inspection):
			var large: InspectionCardSurface = tuner._inspection.get_node("TextureInspectionSurface")
			pointer(large, Vector2(0.8, 0.35))
			var before := await shot(large)
			tuner.controls[key + "_strength"].value = 0.15
			check((await shot(large)).get_data() != before.get_data(), "大卡无需关闭便实时响应左侧参数")
			tuner.controls[key + "_strength"].value = fixture.get(key + "_strength")
			await shot(large)
			(await root.get_texture().get_image()).save_png(OUTPUT.path_join("%02d_%s_inspection.png" % [kind, key]))
			tuner._close_inspection()
		for item: InspectionCardSurface in tuner.previews: pointer(item, Vector2(0.65, -0.35))
		await shot(surface)
		root.get_texture().get_image().save_png(OUTPUT.path_join("%02d_%s_controls.png" % [kind, key]))
	all_poses.save_png(OUTPUT.path_join("03_pointer_comparison.png"))
	await _check_starsand(tuner)
	await _check_starsand_ambient(tuner)
	await _check_painted_non_minions(tuner)
	await _check_painted_rarities(tuner)
	await _check_poke(tuner)
	tuner.style_selector.select(5)
	tuner._select_style(5)
	await process_frame
	var fractured: InspectionCardSurface = tuner.previews[0]
	pointer(fractured, Vector2(0.65, -0.35))
	check(is_equal_approx(tuner.sliders.fractured_brightness.value, 0.55), "碎闪明度滑块采用降低后的55%默认值")
	tuner.sliders.fractured_brightness.value = 1.0
	var original_brightness := await shot(fractured)
	tuner.sliders.fractured_brightness.value = 0.35
	var reduced_brightness := await shot(fractured)
	var dimmer := 0
	var brighter := 0
	for y: int in range(70, original_brightness.get_height() - 70, 4):
		for x: int in range(70, original_brightness.get_width() - 70, 4):
			var delta := reduced_brightness.get_pixel(x, y) - original_brightness.get_pixel(x, y)
			var difference := delta.r + delta.g + delta.b
			if difference < -0.01: dimmer += 1
			elif difference > 0.01: brighter += 1
	check(dimmer > 100 and brighter == 0, "降低碎闪明度实际减少亮像素，未照亮原本较暗的部分")
	original_brightness.save_png(OUTPUT.path_join("04_fractured_original_brightness.png"))
	reduced_brightness.save_png(OUTPUT.path_join("05_fractured_reduced_brightness.png"))
	# 晶片在合成表面的外层绘制，从窗口截取卡面才能测到颜色。
	var bounds := Rect2i(fractured.get_global_rect())
	tuner.sliders.fractured_saturation.value = 0.0
	await shot(fractured)
	var neutral_shards := root.get_texture().get_image().get_region(bounds)
	tuner.sliders.fractured_saturation.value = 0.85
	await shot(fractured)
	var vivid_shards := root.get_texture().get_image().get_region(bounds)
	check(neutral_shards.get_data() != vivid_shards.get_data(), "饱和度滑块改变晶片颜色")
	tuner.sliders.fractured_hue_degrees.value = 45.0
	await shot(fractured)
	var rotated_shards := root.get_texture().get_image().get_region(bounds)
	check(rotated_shards.get_data() != vivid_shards.get_data(), "色相滑块单独改变晶片颜色")
	# 保存到临时磁盘，再检查已存在和新创建的正式卡面是否同时采用参数。
	var external_card: CardView = CARD.instantiate()
	var owned := OwnedCard.new()
	owned.initialize(load("res://resources/cards/militia.tres"), &"film_shared_probe", 0)
	owned.surface_finish = CardAppearance.Surface.FINGERPRINT
	external_card.set_card_data(owned.card_data)
	external_card.set_owned_card(owned)
	root.add_child(external_card)
	external_card.hide()
	tuner.controls.frosted_strength.value = 0.3
	tuner.sliders.frosted_shadow_visibility.value = 0.35
	tuner.controls.fingerprint_strength.value = 0.35
	tuner.controls.fingerprint_angle.value = 28
	tuner.sliders.poke_regular_spacing.value = 6.25
	tuner.sliders.poke_cosmos_near_size.value = 3.0
	tuner.controls.poke_rainbow_grain_color.color_changed.emit(Color("3dabd8"))
	check(tuner.save_settings(), "实验参数走现有合并保存流程")
	var saved: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	check(is_equal_approx(saved.fractured_brightness, 0.35), "碎闪明度随其他参数一起保存并读回")
	check(is_equal_approx(saved.fractured_saturation, 0.85) and saved.fractured_hue_degrees == 45.0, "碎闪饱和度和色相分别保存并读回")
	check(is_equal_approx(saved.frosted_strength, 0.3) and is_equal_approx(saved.fingerprint_strength, 0.35) and saved.fingerprint_angle == 28, "两种工艺的参数真实写盘并读回")
	check(is_equal_approx(saved.frosted_shadow_visibility, 0.35), "暗处颗粒参数随其他工艺设置一起保存")
	check(is_equal_approx(saved.starsand_density, 0.65), "星砂闪试样配置随调整器保存和读回")
	check(is_equal_approx(saved.starsand_pattern_contrast, 0.80), "底膜纹路对比独立保存和读回")
	check(is_equal_approx(saved.starsand_grain_size, 1.25), "星砂大小独立保存和读回")
	check(is_equal_approx(saved.starsand_band_angle, 48.0) and is_equal_approx(saved.starsand_core_coverage, 0.90), "光带方向和核心覆盖率独立保存和读回")
	check(is_equal_approx(saved.starsand_ambient, 0.19) and is_equal_approx(saved.poke_glare, 0.52), "星砂外围反光和 Poke 闪柔光独立保存和读回")
	check(is_equal_approx(saved.poke_band_width, 0.60), "Poke 闪光带宽度可保存和读回")
	check(is_equal_approx(saved.poke_regular_spacing, 6.25) and is_equal_approx(saved.poke_cosmos_near_size, 3.0)
		and saved.poke_rainbow_grain_color.is_equal_approx(Color("3dabd8")), "专属滑块及颜色可保存和读回")
	check(saved.poke_variant == Settings.PokeVariant.RADIANT and tuner.draft.poke_variant == Settings.PokeVariant.RAINBOW,
		"保存数值参数后保留调整器当前款式，资源仅保存共用参数")
	check(is_equal_approx(external_card._finish_controller._art_material.get_shader_parameter("film_strength"), 0.35), "保存后已存在的正式卡面立即更新")
	var later: CardView = CARD.instantiate()
	later.set_card_data(owned.card_data)
	later.set_owned_card(owned)
	root.add_child(later)
	check(is_equal_approx(later._finish_controller._art_material.get_shader_parameter("film_angle"), 28), "保存后新卡自动读取同一组参数")
	shared.copy_values(original)
	shared.emit_changed()
	external_card.free()
	later.free()
	check(CardAppearance.is_valid(CardAppearance.Surface.FROSTED, 0) and CardAppearance.is_valid(CardAppearance.Surface.FINGERPRINT, 0), "新工艺有稳定有效的实例编号")
	check(FileAccess.get_file_as_bytes(Settings.PATH) == bytes, "未覆盖用户全局配置")
	tuner.free()
	await process_frame
	await process_frame
	print("Experimental card films GPU/UI: %d checks, %d failures" % [checks, failures])
	quit.call_deferred(1 if failures else 0)


func _check_starsand(tuner: Control) -> void:
	tuner.tabs.current_tab = 6
	await process_frame
	var surface: InspectionCardSurface = tuner.previews[0]
	var renderer: CardFinishPreview = surface.card._finish_controller
	check(
		tuner.style_selector.get_item_text(tuner.style_selector.selected) == "星砂闪"
		and int(renderer._frame_material.get_shader_parameter("film_kind")) == 3
		and surface.card.get_owned_card().surface_finish == CardAppearance.Surface.PLAIN,
		"星砂闪使用预览材质且卡牌实例仍为普通卡面"
	)
	var left := Vector2(-0.75, -0.20)
	var right := Vector2(0.75, 0.20)
	pointer(surface, left)
	var painted := await shot(surface)
	tuner.sliders.starsand_painted_mix.value = 0.0
	var finished := await shot(surface)
	var painted_regions := compare(finished, painted, surface.card, surface)
	check(
		Settings.STARSAND_BACKGROUND_PATTERN.get_size() == Vector2(99, 136)
		and painted_regions.background > 50 and painted_regions.role_changed == 0
		and painted_regions.frame > 10
		and surface.card.card_name_frame.material == renderer._preview_nameplate_material
		and surface.card.name_label.material == null,
		"同一张手绘图案覆盖背景、卡框和名牌底材，人物与字形使用前景渲染"
	)
	tuner.sliders.starsand_strength.value = 0.0
	tuner.sliders.starsand_detail.value = 0.0
	var plain := await shot(surface)
	var changed := compare(plain, finished, surface.card, surface)
	check(changed.background > 50 and changed.frame > 10 and changed.role_changed == 0, "星砂闪覆盖背景与边框，保留人物原色")

	tuner.sliders.starsand_strength.value = 0.60
	var rainbow_film := await shot(surface)
	tuner.sliders.starsand_saturation.value = 0.0
	var neutral_film := await shot(surface)
	var colorful := compare(rainbow_film, neutral_film, surface.card, surface)
	check(colorful.background > 50 and colorful.frame > 50 and colorful.role_changed == 0, "单独打开底膜时，荧光饱和度改变背景和卡框的彩光")
	tuner.sliders.starsand_pattern_contrast.value = 0.0
	var film := await shot(surface)
	var steps := {}
	for y: int in range(30, 85):
		var sample := Vector2i((surface.card.position + Vector2(2.5, y + 0.5)) * surface.render_scale)
		if plain.get_pixelv(sample).r < 0.85:
			steps[roundi((film.get_pixelv(sample).r - plain.get_pixelv(sample).r) * 255.0)] = true
	check(steps.size() >= 3 and int(steps.keys().max()) >= 38, "底膜光带在亮区有清晰的亮度抬升和多档过渡")
	tuner.sliders.starsand_pattern_contrast.value = 0.70
	var patterned := await shot(surface)
	pointer(surface, right)
	var pattern_right := await shot(surface)
	pointer(surface, left)
	var light_moves_left := 0
	var light_moves_right := 0
	for y: int in range(10, int(surface.card.card_size.y) - 4):
		for x: int in range(1, int(surface.card.card_size.x / 3.0)):
			var left_edge := Vector2i((surface.card.position + Vector2(x + 0.5, y + 0.5)) * surface.render_scale)
			var right_edge := Vector2i((surface.card.position + Vector2(surface.card.card_size.x - x - 0.5, y + 0.5)) * surface.render_scale)
			if patterned.get_pixelv(left_edge).r - pattern_right.get_pixelv(left_edge).r > 0.13: light_moves_left += 1
			if pattern_right.get_pixelv(right_edge).r - patterned.get_pixelv(right_edge).r > 0.13: light_moves_right += 1
	check(light_moves_left > 100 and light_moves_right > 100, "反向倾斜使亮区从卡面一侧扫到另一侧（%d／%d）" % [light_moves_left, light_moves_right])
	var pattern_regions := compare(film, patterned, surface.card, surface)
	check(pattern_regions.background > 50 and pattern_regions.role_changed == 0, "纹路对比改变底材像素，保留人物原色")
	var brighter_in_light := 0
	var darker_in_light := 0
	# 用整个抖动格的平均亮度选出受光区，以免只选中格内较亮的像素。
	for y: int in range(8, int(surface.card.card_size.y) - 4, 4):
		for x: int in range(0, int(surface.card.card_size.x) - 4, 4):
			var light_total := 0.0
			var brighter := 0
			var darker := 0
			for row: int in 4:
				for column: int in 4:
					var point := Vector2(x + column + 0.5, y + row + 0.5)
					var sample := Vector2i((surface.card.position + point) * surface.render_scale)
					var old := film.get_pixelv(sample).r
					light_total += old - plain.get_pixelv(sample).r
					var delta := patterned.get_pixelv(sample).r - old
					if delta > 0.012: brighter += 1
					elif delta < -0.012: darker += 1
			if light_total / 16.0 > 0.05:
				brighter_in_light += brighter
				darker_in_light += darker
	check(brighter_in_light > 60 and darker_in_light > 60, "亮区同时增加亮纹和暗纹（%d／%d）" % [brighter_in_light, darker_in_light])
	await _check_starsand_coverage(tuner, surface, plain)
	await _check_starsand_rotation(tuner, surface)
	await _check_starsand_matrix_pixels(tuner, surface)
	pointer(surface, left)

	tuner.sliders.starsand_strength.value = 0.0
	tuner.sliders.starsand_saturation.value = 0.95
	tuner.sliders.starsand_detail.value = 0.55
	tuner.sliders.starsand_core_density.value = 0.0
	var lit_left := await shot(surface)
	pointer(surface, right)
	var lit_right := await shot(surface)
	check((await shot(surface)).get_data() == lit_right.get_data(), "角度静止时星砂保持固定")
	var only_left := 0
	var only_right := 0
	var bright_left := 0
	var bright_right := 0
	var tinted := 0
	var card_bounds := Rect2i(Vector2i(surface.card.position * surface.render_scale), Vector2i(surface.card.card_size * surface.render_scale))
	for y: int in range(card_bounds.position.y, card_bounds.end.y):
		for x: int in range(card_bounds.position.x, card_bounds.end.x):
			var base := plain.get_pixel(x, y)
			if base.a < 0.99 or maxf(base.r, maxf(base.g, base.b)) > 0.78: continue
			var gain_left := lit_left.get_pixel(x, y) - base
			var gain_right := lit_right.get_pixel(x, y) - base
			var left_gain := maxf(gain_left.r, maxf(gain_left.g, gain_left.b))
			var right_gain := maxf(gain_right.r, maxf(gain_right.g, gain_right.b))
			if left_gain > 0.03 and right_gain < 0.01: only_left += 1
			if right_gain > 0.03 and left_gain < 0.01: only_right += 1
			if left_gain > 0.25 and right_gain < 0.01: bright_left += 1
			if right_gain > 0.25 and left_gain < 0.01: bright_right += 1
			for gain_at_angle: Color in [gain_left, gain_right]:
				var output := base + gain_at_angle
				if maxf(output.r, maxf(output.g, output.b)) > 0.99: continue
				if gain_at_angle.r > 0.03 and (absf(gain_at_angle.r - gain_at_angle.g) > 0.009 or absf(gain_at_angle.r - gain_at_angle.b) > 0.009): tinted += 1
	check(only_left > 20 and only_right > 20 and tinted > 20, "相反角度照亮各自的彩色颗粒（%d／%d）" % [only_left, only_right])
	check(
		bright_left > 0 and bright_right > 0 and bright_left * 2 < only_left and bright_right * 2 < only_right,
		"左右角度分别出现少量强反光颗粒（%d／%d）" % [bright_left, bright_right]
	)
	tuner.sliders.starsand_core_density.value = 0.75
	var matrix_right := await shot(surface)
	tuner.sliders.starsand_size_variation.value = 0.0
	var uniform_grains := await shot(surface)
	tuner.sliders.starsand_size_variation.value = 0.85
	tuner.sliders.starsand_grain_size.value = 0.5
	var small_grains := await shot(surface)
	tuner.sliders.starsand_grain_size.value = 2.5
	var large_grains := await shot(surface)
	var small_pixels := 0
	var large_pixels := 0
	var shifted_pixels := 0
	var density_pixels := 0
	var peripheral_changes := 0
	var variation_added := 0
	var variation_removed := 0
	for y: int in range(card_bounds.position.y, card_bounds.end.y):
		for x: int in range(card_bounds.position.x, card_bounds.end.x):
			var base := plain.get_pixel(x, y).r
			var small_lit := small_grains.get_pixel(x, y).r > base + 0.03
			var large_lit := large_grains.get_pixel(x, y).r > base + 0.03
			if small_lit: small_pixels += 1
			if large_lit: large_pixels += 1
			if small_lit and not large_lit: shifted_pixels += 1
			var varied := matrix_right.get_pixel(x, y)
			var matrix_delta := varied - lit_right.get_pixel(x, y)
			if maxf(matrix_delta.r, maxf(matrix_delta.g, matrix_delta.b)) > 0.025: density_pixels += 1
			if x < card_bounds.position.x + card_bounds.size.x * 0.2 and not matrix_delta.is_equal_approx(Color(0, 0, 0, 0)):
				peripheral_changes += 1
			var variation_delta := varied.r - uniform_grains.get_pixel(x, y).r
			if variation_delta > 0.025: variation_added += 1
			if variation_delta < -0.025: variation_removed += 1
	check(small_pixels > 0 and large_pixels > small_pixels + 20 and shifted_pixels == 0, "外围颗粒放大时覆盖面积增加且中心不换位")
	check(density_pixels > 100 and peripheral_changes == 0, "光带中心替换成更密集的点阵，光带外的星砂保持原样")
	check(variation_added > 10 and variation_removed > 10, "大小差异使同一批星砂中同时有变大和变小的亮块")
	tuner.sliders.starsand_grain_size.value = 1.5
	tuner.sliders.starsand_strength.value = 0.60
	tuner.sliders.starsand_painted_mix.value = 1.0

	var event := InputEventMouseButton.new()
	event.position = surface.get_global_rect().get_center()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = true
	root.push_input(event, true)
	await process_frame
	await process_frame
	check(is_instance_valid(tuner._inspection), "星砂闪能用实际右键打开放大检视")
	if is_instance_valid(tuner._inspection):
		var large: InspectionCardSurface = tuner._inspection.get_node("TextureInspectionSurface")
		large.set_process(false)
		var bounds := Rect2i(large.get_global_rect()).intersection(Rect2i(Vector2i.ZERO, root.size))
		var poses := Image.create(bounds.size.x * 3, bounds.size.y, false, Image.FORMAT_RGBA8)
		var angles := [left, Vector2(0.0, 0.65), right]
		for index: int in angles.size():
			large.set_pointer_force(angles[index])
			await shot(large)
			poses.blit_rect(root.get_texture().get_image(), bounds, Vector2i(index * bounds.size.x, 0))
		poses.save_png(OUTPUT.path_join("starsand-poses.png"))
		root.get_texture().get_image().save_png(OUTPUT.path_join("starsand-inspection.png"))
		var pattern_comparison := Image.create(bounds.size.x * 2, bounds.size.y, false, Image.FORMAT_RGBA8)
		pattern_comparison.blit_rect(root.get_texture().get_image(), bounds, Vector2i(bounds.size.x, 0))
		tuner.sliders.starsand_pattern_contrast.value = 0.0
		await shot(large)
		pattern_comparison.blit_rect(root.get_texture().get_image(), bounds, Vector2i.ZERO)
		pattern_comparison.save_png(OUTPUT.path_join("starsand-pattern-contrast.png"))
		tuner.sliders.starsand_pattern_contrast.value = 0.80
		var before := await shot(large)
		tuner.sliders.starsand_density.value = 0.65
		check((await shot(large)).get_data() != before.get_data(), "星砂密度实时更新四倍检视中的材质")
		var original_grains := await shot(large)
		tuner.sliders.starsand_grain_size.value = 1.25
		check((await shot(large)).get_data() != original_grains.get_data(), "星砂大小实时更新四倍检视中的材质")
		var prior_band := await shot(large)
		tuner.sliders.starsand_core_coverage.value = 0.90
		tuner.sliders.starsand_band_angle.value = 48.0
		check((await shot(large)).get_data() != prior_band.get_data(), "覆盖率和光带方向实时更新四倍检视中的材质")
		var painted_large := await shot(large)
		tuner.sliders.starsand_painted_mix.value = 0.0
		check((await shot(large)).get_data() != painted_large.get_data(), "四倍检视可实时切回原抖动比较")
		tuner.sliders.starsand_painted_mix.value = 1.0
		await _check_starsand_highres(tuner, surface, large)
		tuner._close_inspection()


func _check_starsand_ambient(tuner: Control) -> void:
	var surface: InspectionCardSurface = tuner.previews[0]
	var overrides := {"starsand_detail": 0.0, "starsand_travel_x": 0.0, "starsand_band_angle": 90.0, "starsand_band_core": 0.075, "starsand_band_feather": 0.20}
	var previous := {}
	for key: String in overrides:
		previous[key] = tuner.sliders[key].value
		tuner.sliders[key].value = overrides[key]
	pointer(surface, Vector2.LEFT * 0.75)
	var left := await shot(surface)
	pointer(surface, Vector2.RIGHT * 0.75)
	var right := await shot(surface)
	tuner.sliders.starsand_ambient.value = 0.0
	var no_ambient := await shot(surface)
	var changed_outside := 0
	var unchanged_inside := 0
	for y: int in range(20, 128):
		for x: int in range(2, 96):
			var at := Vector2i((surface.card.position + Vector2(x + 0.5, y + 0.5)) * surface.render_scale)
			var turned := right.get_pixelv(at)
			if turned.a < 0.99: continue
			if x < 20 or x > 79:
				if turned != no_ambient.get_pixelv(at) and turned != left.get_pixelv(at): changed_outside += 1
			elif x > 42 and x < 56 and turned == no_ambient.get_pixelv(at): unchanged_inside += 1
	check(changed_outside > 100 and unchanged_inside > 700, "角度会改变远离主光带的手绘纹路，外围亮度滑块独立于光带中心")
	tuner.sliders.starsand_ambient.value = 0.19
	for key: String in previous: tuner.sliders[key].value = previous[key]


func _check_poke(tuner: Control) -> void:
	tuner.tabs.current_tab = 7
	await process_frame
	var surface: InspectionCardSurface = tuner.previews[0]
	check(tuner.style_selector.get_item_text(tuner.style_selector.selected) == "Poke 闪"
		and surface.card.get_owned_card().surface_finish == CardAppearance.Surface.PLAIN
		and surface.card.card_name_frame.material.get_shader_parameter("film_kind") == 4,
		"Poke 闪为独立试样，插画背景、卡框和名牌共用试样材质")
	var event := InputEventMouseButton.new()
	event.position = surface.get_global_rect().get_center()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = true
	root.push_input(event, true)
	await process_frame
	await process_frame
	check(is_instance_valid(tuner._inspection), "Poke 闪可通过右键放大")
	if not is_instance_valid(tuner._inspection): return
	var large: InspectionCardSurface = tuner._inspection.get_node("TextureInspectionSurface")
	pointer(large, Vector2(0.75, 0.20))
	var right := await shot(large)
	check((await shot(large)).get_data() == right.get_data(), "Poke 闪固定角度时纹路稳定")
	var bounds := Rect2i(Vector2i(large.card.position * large.render_scale), Vector2i(large.card.card_size * large.render_scale))
	var poses := Image.create_empty(bounds.size.x * 3, bounds.size.y, false, Image.FORMAT_RGBA8)
	for index: int in 3:
		pointer(large, [Vector2(-0.75, -0.2), Vector2(0.0, 0.65), Vector2(0.75, 0.2)][index])
		var view := await shot(large)
		poses.blit_rect(view, bounds, Vector2i(bounds.size.x * index, 0))
		if index == 0:
			var regions := compare(view, right, large.card, large)
			check(regions.background > 100 and regions.frame > 100 and regions.role_changed == 0, "转动检视角度时，Poke 闪移动底材彩光并保留人物原色")
	poses.save_png(OUTPUT.path_join("poke-fixed-foil-three-poses.png"))
	tuner.sliders.poke_glare.value = 0.0
	var without_glare := await shot(large)
	check(without_glare.get_data() != right.get_data(), "右键检视中可以独立关闭径向高光与压暗")
	tuner.sliders.poke_detail.value = 0.0
	var without_texture := await shot(large)
	check(without_glare.get_data() != without_texture.get_data(), "可以独立调整交错刻纹")
	tuner.sliders.poke_strength.value = 0.0
	var plain := await shot(large)
	check(compare(plain, without_texture, large.card, large).background > 100, "关闭柔光和刻纹后仍能看见彩箔底层")
	tuner.sliders.poke_strength.value = 0.75
	tuner.sliders.poke_saturation.value = 0.0
	pointer(large, Vector2.ZERO)
	tuner.sliders.poke_band_width.value = 0.12
	var narrow := await shot(large)
	tuner.sliders.poke_band_width.value = 0.60
	var wide := await shot(large)
	var normal := Vector2.RIGHT.rotated(deg_to_rad(32.0))
	var widened_samples := 0
	var center_samples := 0
	var changed_center := 0
	for y: int in range(4, 132):
		for x: int in range(3, 96):
			var point := Vector2(x + 0.5, y + 0.5)
			var distance := absf((point - large.card.card_size * 0.5).dot(normal))
			var at := Vector2i((large.card.position + point) * large.render_scale)
			var difference := wide.get_pixelv(at).r - narrow.get_pixelv(at).r
			if distance > 9.0 and difference > 0.025: widened_samples += 1
			if distance < 1.3:
				center_samples += 1
				if absf(difference) >= 0.001: changed_center += 1
	check(widened_samples > 100 and center_samples > 100 and changed_center == 0, "调宽光带会扩大两侧的彩箔响应并保留中心亮度（%d）" % widened_samples)
	tuner.sliders.poke_glare.value = 0.52
	tuner.sliders.poke_detail.value = 0.65
	tuner.sliders.poke_saturation.value = 0.90
	await _check_poke_radial_glare(tuner, large)
	await _check_poke_variants(tuner, large)
	tuner._close_inspection()
	var preset: int = tuner.poke_selector.get_item_index(Settings.PokeVariant.COSMOS)
	tuner.poke_selector.select(preset)
	tuner.poke_selector.item_selected.emit(preset)
	tuner.sliders.poke_band_width.value = 0.36
	for preview: InspectionCardSurface in tuner.previews: pointer(preview, Vector2(0.68, 0.10))
	await shot(tuner.previews[0])
	root.get_texture().get_image().save_png(OUTPUT.path_join("poke-spec-editor-2x.png"))
	tuner.sliders.poke_band_width.value = 0.60
	preset = tuner.poke_selector.get_item_index(Settings.PokeVariant.RAINBOW)
	tuner.poke_selector.select(preset)
	tuner.poke_selector.item_selected.emit(preset)


func _check_poke_radial_glare(tuner: Control, large: InspectionCardSurface) -> void:
	var pose := Vector2(-0.78, 0.67)
	pointer(large, pose)
	var center := (Vector2.ONE + pose) * large.card.card_size * 0.5
	var with_glare := await shot(large)
	tuner.sliders.poke_glare.value = 0.0
	var foil_only := await shot(large)
	var bright_core := 0
	var dark_edge := 0
	for y: int in range(4, 132):
		for x: int in range(3, 96):
			var point := Vector2(x + 0.5, y + 0.5)
			var radius := point.distance_to(center) / large.card.card_size.x
			var at := Vector2i((large.card.position + point) * large.render_scale)
			var base := foil_only.get_pixelv(at)
			var delta := with_glare.get_pixelv(at) - base
			var added := delta.r + delta.g + delta.b
			if base.a < 0.99: continue
			if radius < 0.17 and added > 0.08: bright_core += 1
			if radius > 0.75 and added < -0.08: dark_edge += 1
	check(bright_core > 20 and dark_edge > 100, "径向混合同时提亮鼠标中心和压暗远侧底材（%d／%d）" % [bright_core, dark_edge])
	tuner.sliders.poke_glare.value = 0.52


func _check_poke_variants(tuner: Control, large: InspectionCardSurface) -> void:
	check(tuner.poke_selector.item_count == 6, "Poke 闪页提供六种纹样")
	var bounds := Rect2i(Vector2i(large.card.position * large.render_scale), Vector2i(large.card.card_size * large.render_scale))
	var comparison := Image.create_empty(bounds.size.x * 3, bounds.size.y * 2, false, Image.FORMAT_RGBA8)
	var reference_poses := Image.create_empty(bounds.size.x * 3, bounds.size.y * 3, false, Image.FORMAT_RGBA8)
	var revision_poses := Image.create_empty(bounds.size.x * 4, bounds.size.y * 4, false, Image.FORMAT_RGBA8)
	var revised := [Settings.PokeVariant.REGULAR, Settings.PokeVariant.REVERSE, Settings.PokeVariant.AMAZING]
	var revised_by_spec := [Settings.PokeVariant.RADIANT, Settings.PokeVariant.REGULAR, Settings.PokeVariant.COSMOS, Settings.PokeVariant.RAINBOW]
	var samples: Array[PackedByteArray] = []
	var pose := Vector2(-0.32, 0.24)
	for index: int in tuner.poke_selector.item_count:
		var variant: int = tuner.poke_selector.get_item_id(index)
		var title: String = tuner.poke_selector.get_item_text(index)
		tuner.poke_selector.select(index)
		tuner.poke_selector.item_selected.emit(index)
		check(is_instance_valid(tuner._inspection) and large == tuner._inspection.get_node("TextureInspectionSurface")
			and large.card._finish_controller._background_material.get_shader_parameter("poke_variant") == variant
			and tuner.previews[0].card._finish_controller._frame_material.get_shader_parameter("poke_variant") == variant,
			"切换款式实时更新大卡和小卡 " + title)
		tuner.sliders.poke_band_width.value = 0.36
		pointer(large, pose)
		var standard := await shot(large)
		check(not samples.has(standard.get_data()), "固定卡面、指向和宽度时，各款纹路各不相同 " + title)
		samples.append(standard.get_data())
		comparison.blit_rect(standard, bounds, Vector2i((index % 3) * bounds.size.x, (index / 3) * bounds.size.y))
		tuner.sliders.poke_band_width.value = 0.12
		var narrow := await shot(large)
		check(narrow.get_data() != standard.get_data(), "检视中缩窄光带会改变当前试样 " + title)
		tuner.sliders.poke_band_width.value = 0.36
		pointer(large, Vector2.RIGHT * 0.40)
		pointer(large, Vector2.ZERO)
		var vertical := await shot(large)
		pointer(large, Vector2(0.0, -0.40))
		pointer(large, Vector2.ZERO)
		var horizontal := await shot(large)
		check(horizontal.get_data() == vertical.get_data(), "各层的卡面方向与鼠标轨迹无关 " + title)
		pointer(large, pose)
		await _check_poke_controls(tuner, large, variant, standard)
		if variant == Settings.PokeVariant.REGULAR: await _check_regular_stripe_regions(tuner, large)
		if variant in revised_by_spec:
			var spec_row := revised_by_spec.find(variant)
			for column: int in 4:
				pointer(large, [Vector2.ZERO, Vector2(-0.8, 0.0), Vector2(0.8, 0.0), Vector2(0.0, 0.8)][column])
				var sample := await shot(large)
				revision_poses.blit_rect(sample, bounds, Vector2i(column * bounds.size.x, spec_row * bounds.size.y))
		if variant in revised:
			var row := revised.find(variant)
			for column: int in 3:
				pointer(large, [Vector2(-0.72, -0.31), Vector2(0.0, 0.62), Vector2(0.69, 0.08)][column])
				var view := await shot(large)
				reference_poses.blit_rect(view, bounds, Vector2i(column * bounds.size.x, row * bounds.size.y))
			pointer(large, pose)
			tuner.sliders.poke_strength.value = 0.0
			var plain := await shot(large)
			var regions := compare(plain, standard, large.card, large)
			var frame_matches: bool = regions.frame == 0 if variant == Settings.PokeVariant.REGULAR else regions.frame > 100 and regions.title > 10
			check(frame_matches and regions.background > 100 and regions.role_changed == 0, "光带覆盖该款指定的底材并保留人物 %s %s" % [title, regions])
			if variant == Settings.PokeVariant.REVERSE:
				tuner.sliders.poke_glare.value = 0.0
				tuner.sliders.poke_strength.value = 0.75
				var foil_only := await shot(large)
				var foil_regions := compare(plain, foil_only, large.card, large)
				check(foil_regions.frame > 100 and foil_regions.background == 0, "反闪主箔只在插画窗外，插画背景反光来自独立的柔光层")
				tuner.sliders.poke_glare.value = 0.52
			if variant == Settings.PokeVariant.AMAZING:
				var far_corner_counts := Vector2i.ZERO
				# 右上和左下位于旧晕染遮罩之外，也应当出现金属底膜。
				for y: int in range(4, 132):
					for x: int in range(3, 96):
						var at := Vector2i((large.card.position + Vector2(x + 0.5, y + 0.5)) * large.render_scale)
						var delta := standard.get_pixelv(at) - plain.get_pixelv(at)
						if delta.r + delta.g + delta.b <= 0.03: continue
						if x > 75 and y < 33: far_corner_counts.x += 1
						if x < 25 and y > 104: far_corner_counts.y += 1
				check(far_corner_counts.x > 100 and far_corner_counts.y > 100, "彩箔晕染也覆盖原遮罩之外的两个角 %s" % far_corner_counts)
			tuner.sliders.poke_strength.value = 0.75
	comparison.save_png(OUTPUT.path_join("poke-spec-six-variants.png"))
	reference_poses.save_png(OUTPUT.path_join("poke-spec-legacy-poses.png"))
	revision_poses.save_png(OUTPUT.path_join("poke-spec-4x-poses.png"))
	tuner.sliders.poke_band_width.value = 0.60


func _check_regular_stripe_regions(tuner: Control, large: InspectionCardSurface) -> void:
	tuner.sliders.poke_glare.value = 0.0
	pointer(large, Vector2(-0.72, -0.31))
	var left := await shot(large)
	pointer(large, Vector2(0.69, 0.08))
	var right := await shot(large)
	var brighter := 0
	var darker := 0
	for y: int in range(20, 101):
		for x: int in range(11, 87):
			var at := Vector2i((large.card.position + Vector2(x + 0.5, y + 0.5)) * large.render_scale)
			var delta := right.get_pixelv(at) - left.get_pixelv(at)
			var change := delta.r + delta.g + delta.b
			if change > 0.08: brighter += 1
			if change < -0.08: darker += 1
	check(brighter > 60 and darker > 60, "关闭径向柔光后移动鼠标，插画里同时有新显影和退去的条纹区（%d／%d）" % [brighter, darker])
	tuner.sliders.poke_glare.value = 0.52


func _check_poke_controls(tuner: Control, large: InspectionCardSurface, variant: int, standard: Image) -> void:
	var options := {
		Settings.PokeVariant.REGULAR: {"poke_regular_angle": 90.0, "poke_regular_spacing": 9.0, "poke_regular_travel": 0.0},
		Settings.PokeVariant.COSMOS: {"poke_cosmos_far_size": 3.5, "poke_cosmos_far_light": 0.0,
			"poke_cosmos_mid_size": 3.5, "poke_cosmos_mid_light": 0.0, "poke_cosmos_near_size": 4.0, "poke_cosmos_near_light": 0.0},
		Settings.PokeVariant.RAINBOW: {"poke_rainbow_grain_size": 4.0},
	}
	for group: int in options:
		var field_group: Dictionary = options[group]
		check(tuner.controls[field_group.keys()[0]].is_visible_in_tree() == (variant == group), "专属调参只在对应款式显示")
	for key: String in options.get(variant, {}):
		var previous: float = tuner.sliders[key].value
		tuner.sliders[key].value = options[variant][key]
		check((await shot(large)).get_data() != standard.get_data(), "专属滑块即时改变检视渲染 " + key)
		tuner.sliders[key].value = previous
	if variant == Settings.PokeVariant.RAINBOW:
		var picker: ColorPickerButton = tuner.controls.poke_rainbow_grain_color
		var original: Color = picker.color
		picker.color_changed.emit(Color("ef5764"))
		check((await shot(large)).get_data() != standard.get_data(), "选色器独立改变浅彩细闪颗粒的反光颜色")
		picker.color_changed.emit(original)


func _check_starsand_highres(tuner: Control, small: InspectionCardSurface, large: InspectionCardSurface) -> void:
	var original_texture: Texture2D = tuner.draft.starsand_background_pattern_4x
	var original_detail: float = tuner.sliders.starsand_detail.value
	var right := Vector2(0.75, 0.20)
	tuner.draft.starsand_background_pattern_4x = null
	tuner.sliders.starsand_detail.value = 0.0
	pointer(small, right)
	pointer(large, right)
	var small_coarse := await shot(small)
	var coarse := await shot(large)
	var fine_mask := Image.create_empty(396, 544, false, Image.FORMAT_RGBA8)
	for x: int in range(0, fine_mask.get_width(), 2):
		fine_mask.fill_rect(Rect2i(x, 0, 1, fine_mask.get_height()), Color.WHITE)
	tuner.draft.starsand_background_pattern_4x = ImageTexture.create_from_image(fine_mask)
	small.card._finish_controller.refresh()
	large.card._finish_controller.refresh()
	check((await shot(small)).get_data() == small_coarse.get_data(), "普通预览仍只读取一倍纹样")
	var mixed := await shot(large)
	var sample_scale := roundi(large.render_scale)
	var origin := Vector2i(large.card.position * large.render_scale)
	var fine_pixels := 0
	var far_changes := 0
	for y: int in range(20, int(large.card.card_size.y) - 2):
		for x: int in range(1, int(large.card.card_size.x) - 2):
			var first := origin + Vector2i(x * sample_scale, y * sample_scale + 1)
			var second := first + Vector2i.RIGHT
			var change := mixed.get_pixelv(first) - coarse.get_pixelv(first)
			if x < 18 and not change.is_equal_approx(Color(0, 0, 0, 0)): far_changes += 1
			if x > 60 and coarse.get_pixelv(first) == coarse.get_pixelv(second) and mixed.get_pixelv(first) != mixed.get_pixelv(second):
				fine_pixels += 1
	check(fine_pixels > 100 and far_changes == 0, "四倍纹样在光带中心显示细像素，远处继续使用一倍纹样")
	var invalid_mask := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	tuner.draft.starsand_background_pattern_4x = ImageTexture.create_from_image(invalid_mask)
	large.card._finish_controller.refresh()
	check((await shot(large)).get_data() == coarse.get_data(), "尺寸错误的四倍纹样回退到一倍图")
	tuner.draft.starsand_background_pattern_4x = ImageTexture.create_from_image(fine_mask)
	await _check_starsand_fine_coverage(tuner, large)
	tuner.draft.starsand_background_pattern_4x = original_texture
	tuner.sliders.starsand_detail.value = original_detail


func _check_starsand_fine_coverage(tuner: Control, surface: InspectionCardSurface) -> void:
	var strength: float = tuner.sliders.starsand_strength.value
	var width: float = tuner.sliders.starsand_band_core.value
	var coverage: float = tuner.sliders.starsand_core_coverage.value
	tuner.sliders.starsand_band_core.value = 0.50
	tuner.sliders.starsand_strength.value = 0.0
	var plain := await shot(surface)
	tuner.sliders.starsand_strength.value = strength
	tuner.sliders.starsand_core_coverage.value = 0.50
	var sparse := await shot(surface)
	tuner.sliders.starsand_core_coverage.value = 0.90
	var dense := await shot(surface)
	var origin := Vector2i(surface.card.position * surface.render_scale)
	var scale := roundi(surface.render_scale)
	var sparse_pixels := 0
	var added_pixels := 0
	var changed_brightness := 0
	for y: int in range(24 * scale, 108 * scale):
		for x: int in range(48 * scale, 70 * scale):
			var at := origin + Vector2i(x, y)
			var base := plain.get_pixelv(at)
			var sparse_color := sparse.get_pixelv(at)
			var dense_color := dense.get_pixelv(at)
			if sparse_color != base:
				sparse_pixels += 1
				if dense_color != sparse_color: changed_brightness += 1
			elif dense_color != base:
				added_pixels += 1
	check(sparse_pixels > 100 and added_pixels > sparse_pixels and changed_brightness == 0, "增加核心覆盖率只增加亮点数量，已点亮的细点亮度原样（%d／%d／%d）" % [sparse_pixels, added_pixels, changed_brightness])
	tuner.sliders.starsand_core_coverage.value = coverage
	tuner.sliders.starsand_band_core.value = width


func _check_painted_non_minions(tuner: Control) -> void:
	var original_card: int = tuner.card_selector.selected
	for card_id: String in ["emberbrand_sword", "damage_fireball", "moondew"]:
		var card_index: int = tuner._paths.find("res://resources/cards/%s.tres" % card_id)
		check(card_index >= 0, "纹样预览可以选择 " + card_id)
		if card_index < 0: continue
		tuner.card_selector.select(card_index)
		tuner.card_selector.item_selected.emit(card_index)
		await process_frame
		var surface: InspectionCardSurface = tuner.previews[0]
		pointer(surface, Vector2(0.54, 0.35))
		var painted := await shot(surface)
		tuner.sliders.starsand_painted_mix.value = 0.0
		var procedural := await shot(surface)
		var regions := compare(painted, procedural, surface.card, surface)
		check(regions.background > 50 and regions.frame > 0, "手绘纹样匹配此牌的背景和卡框 %s %s" % [card_id, regions])
		tuner.sliders.starsand_painted_mix.value = 1.0
	tuner.card_selector.select(original_card)
	tuner.card_selector.item_selected.emit(original_card)
	await process_frame


func _check_painted_rarities(tuner: Control) -> void:
	var surface: InspectionCardSurface = tuner.previews[0]
	var original := surface.card.get_owned_card()
	var card_size := Vector2i(surface.card.card_size * surface.render_scale)
	var comparison := Image.create(card_size.x * CardData.Rarity.size(), card_size.y, false, Image.FORMAT_RGBA8)
	for rarity: int in CardData.Rarity.size():
		var definition := original.card_data.duplicate() as CardData
		definition.rarity = rarity as CardData.Rarity
		var owned := OwnedCard.new()
		owned.initialize(definition, &"starsand_rarity_probe", 0)
		surface.card.set_card_data(definition)
		surface.card.set_owned_card(owned)
		pointer(surface, Vector2(-0.75, -0.20))
		var painted := await shot(surface)
		tuner.sliders.starsand_painted_mix.value = 0.0
		var procedural := await shot(surface)
		var regions := compare(painted, procedural, surface.card, surface)
		check(regions.background > 50 and regions.frame > 0 and regions.role_changed == 0, definition.get_rarity_name() + " 级背景与卡框均使用手绘纹样")
		comparison.blit_rect(painted, Rect2i(Vector2i(surface.card.position * surface.render_scale), card_size), Vector2i(card_size.x * rarity, 0))
		tuner.sliders.starsand_painted_mix.value = 1.0
	comparison.save_png(OUTPUT.path_join("starsand-painted-rarities.png"))
	surface.card.set_card_data(original.card_data)
	surface.card.set_owned_card(original)


func _check_starsand_coverage(tuner: Control, surface: InspectionCardSurface, plain: Image) -> void:
	pointer(surface, Vector2.ZERO)
	surface.card.update_finish_pointer(Vector2.ZERO, true)
	tuner.sliders.starsand_pattern_contrast.value = 1.0
	tuner.sliders.starsand_rest_light.value = 1.0
	tuner.sliders.starsand_band_angle.value = 90.0
	tuner.sliders.starsand_band_core.value = 0.50
	var coverage_images: Array[Image] = []
	for coverage: float in [1.0, 0.25, 0.75]:
		tuner.sliders.starsand_core_coverage.value = coverage
		coverage_images.append(await shot(surface))
	var eligible_tiles := 0
	var matching_tiles := 0
	for top: int in range(16, int(surface.card.card_size.y) - 4, 4):
		for left: int in range(0, int(surface.card.card_size.x) - 4, 4):
			var pixel_counts := [0, 0, 0]
			for row: int in 4:
				for column: int in 4:
					var point := Vector2(left + column + 0.5, top + row + 0.5)
					var at := Vector2i((surface.card.position + point) * surface.render_scale)
					var base := plain.get_pixelv(at).r
					for index: int in coverage_images.size():
						if coverage_images[index].get_pixelv(at).r - base > 0.07: pixel_counts[index] += 1
			# 满覆盖时仍有暗像素的格子与人物、文字或透明边缘相交。
			if pixel_counts[0] != 16: continue
			eligible_tiles += 1
			if pixel_counts == [16, 4, 12]: matching_tiles += 1
	check(eligible_tiles > 20 and matching_tiles == eligible_tiles, "25%／75% 在完整的 4×4 箔面格中分别显影 4／12 个像素")
	tuner.sliders.starsand_pattern_contrast.value = 0.70
	tuner.sliders.starsand_rest_light.value = 0.40
	tuner.sliders.starsand_band_angle.value = 73.0
	tuner.sliders.starsand_band_core.value = 0.075


func _check_starsand_matrix_pixels(tuner: Control, surface: InspectionCardSurface) -> void:
	pointer(surface, Vector2.ZERO)
	surface.card.update_finish_pointer(Vector2.ZERO, true)
	tuner.sliders.starsand_band_angle.value = 90.0
	tuner.sliders.starsand_band_core.value = 0.50
	tuner.sliders.starsand_rest_light.value = 1.0
	tuner.sliders.starsand_pattern_contrast.value = 0.0
	tuner.sliders.starsand_saturation.value = 0.95
	tuner.sliders.starsand_strength.value = 0.0
	var plain := await shot(surface)
	tuner.sliders.starsand_strength.value = 0.35
	var band := await shot(surface)
	tuner.sliders.starsand_detail.value = 1.0
	var matrix := await shot(surface)
	var sample_scale := roundi(surface.render_scale)
	var origin := Vector2i(surface.card.position * surface.render_scale)
	var qualified := 0
	var whole_pixels := 0
	var matching_hues := 0
	for y: int in range(20, int(surface.card.card_size.y) - 4):
		for x: int in range(1, int(surface.card.card_size.x) - 2):
			if (x + y) % 2 != 0: continue
			var at := origin + Vector2i(x, y) * sample_scale
			var base := plain.get_pixelv(at)
			if base.a < 0.99 or maxf(base.r, maxf(base.g, base.b)) > 0.80: continue
			var band_color := band.get_pixelv(at)
			var matrix_color := matrix.get_pixelv(at)
			var available := Vector3(1.0 - base.r, 1.0 - base.g, 1.0 - base.b)
			var band_gain := Vector3(band_color.r - base.r, band_color.g - base.g, band_color.b - base.b) / available
			var dot_gain := Vector3(matrix_color.r - band_color.r, matrix_color.g - band_color.g, matrix_color.b - band_color.b) / available
			if band_gain.length() < 0.08 or dot_gain.length() < 0.06: continue
			var flat_band := true
			var flat_dot := true
			for row: int in sample_scale:
				for column: int in sample_scale:
					var subpixel := at + Vector2i(column, row)
					flat_band = flat_band and band.get_pixelv(subpixel) == band_color
					flat_dot = flat_dot and matrix.get_pixelv(subpixel) == matrix_color
			if not flat_band: continue
			qualified += 1
			if flat_dot: whole_pixels += 1
			if band_gain.normalized().dot(dot_gain.normalized()) >= 0.97: matching_hues += 1
	check(qualified > 100 and whole_pixels == qualified, "中心点阵在四倍合成下覆盖完整原生像素（%d／%d）" % [whole_pixels, qualified])
	check(qualified > 100 and matching_hues * 100 >= qualified * 95, "中心点阵与底膜反光采用同一色相（%d／%d）" % [matching_hues, qualified])
	tuner.sliders.starsand_detail.value = 0.0
	tuner.sliders.starsand_strength.value = 0.60
	tuner.sliders.starsand_saturation.value = 0.0
	tuner.sliders.starsand_pattern_contrast.value = 0.70
	tuner.sliders.starsand_rest_light.value = 0.40
	tuner.sliders.starsand_band_core.value = 0.075
	tuner.sliders.starsand_band_angle.value = 73.0


func _check_starsand_rotation(tuner: Control, surface: InspectionCardSurface) -> void:
	tuner.sliders.starsand_band_angle.value = 90.0
	tuner.sliders.starsand_rest_light.value = 1.0
	tuner.sliders.starsand_travel_x.value = 0.0
	tuner.sliders.starsand_travel_y.value = 0.0
	pointer(surface, Vector2.RIGHT * 0.7)
	var vertical := await shot(surface)
	pointer(surface, Vector2.DOWN * 0.7)
	var horizontal := await shot(surface)
	pointer(surface, Vector2.ZERO)
	check((await shot(surface)).get_data() == horizontal.get_data(), "回到卡心时光带保留上一次方向")
	var vertical_samples := 0
	var horizontal_samples := 0
	for y: int in range(16, int(surface.card.card_size.y) - 2):
		for x: int in range(1, int(surface.card.card_size.x) - 2):
			var point := Vector2(x + 0.5, y + 0.5)
			var at := Vector2i((surface.card.position + point) * surface.render_scale)
			var difference := vertical.get_pixelv(at).r - horizontal.get_pixelv(at).r
			if y > 102 and x > 32 and x < 67 and difference > 0.1: vertical_samples += 1
			if y > 50 and y < 86 and (x < 20 or x > 79) and difference < -0.1: horizontal_samples += 1
	check(vertical_samples > 100 and horizontal_samples > 100, "零扫光位移下，左右指向形成竖带，上下指向形成横带")
	tuner.sliders.starsand_band_angle.value = 73.0
	tuner.sliders.starsand_rest_light.value = 0.40
	tuner.sliders.starsand_travel_x.value = 0.42
	tuner.sliders.starsand_travel_y.value = -0.30


func _check_frosted_grain(tuner: Control, surface: InspectionCardSurface) -> void:
	var grain_slider: Range = tuner.controls.frosted_detail
	var shadow_slider: Range = tuner.sliders.frosted_shadow_visibility
	var detail := grain_slider.value
	var shadow_visibility := shadow_slider.value
	var inspect_scale := surface.render_scale
	var frame: ShaderMaterial = surface.card._finish_controller._frame_material
	var pointer_light: bool = frame.get_shader_parameter("pointer_light_enabled")
	shadow_slider.value = 1.0
	frame.set_shader_parameter("pointer_light_enabled", false)
	var grain := await shot(surface)
	grain_slider.value = 0.0
	frame.set_shader_parameter("pointer_light_enabled", false)
	var smooth := await shot(surface)
	grain_slider.value = detail
	var frame_strip := Rect2i(
		Vector2i((surface.card.position + Vector2(surface.card.card_size.x - 3.0, 30.0)) * inspect_scale),
		Vector2i(Vector2(2.0, 50.0) * inspect_scale)
	)
	var crisp_edges := 0
	var blank_samples := 0
	var bright_samples: Array[int] = []
	for row: int in range(frame_strip.position.y, frame_strip.end.y):
		for column: int in range(frame_strip.position.x, frame_strip.end.x - 1):
			var left := grain.get_pixel(column, row).r - smooth.get_pixel(column, row).r
			var right := grain.get_pixel(column + 1, row).r - smooth.get_pixel(column + 1, row).r
			if absf(right - left) >= 14.0 / 255.0: crisp_edges += 1
			if smooth.get_pixel(column, row).r >= 0.8: continue
			var increment := roundi(left * 255.0)
			if increment <= 1: blank_samples += 1
			else: bright_samples.append(increment)
	check(crisp_edges > 90, "4倍卡框在扣除柔光后仍有清楚的单像素颗粒边缘：%d" % crisp_edges)
	bright_samples.sort()
	var sample_count := bright_samples.size()
	check(blank_samples > 50 and sample_count > 50, "磨砂同时保留连片颗粒和无颗粒留白")
	if sample_count > 50:
		var low := bright_samples[floori(sample_count * 0.05)]
		var high := bright_samples[floori(sample_count * 0.95)]
		check(high - low <= 2, "去掉整体光照后，颗粒只剩一个反光强度（8位通道：%d–%d）" % [low, high])
	shadow_slider.value = 0.0
	frame.set_shader_parameter("pointer_light_enabled", false)
	var spotlight := await shot(surface)
	var retained := 0
	var suppressed := 0
	for edge_x: float in [1.0, surface.card.card_size.x - 3.0]:
		var strip := Rect2i(
			Vector2i((surface.card.position + Vector2(edge_x, 30.0)) * inspect_scale),
			frame_strip.size
		)
		for row: int in range(strip.position.y, strip.end.y):
			for column: int in range(strip.position.x, strip.end.x):
				var baseline := smooth.get_pixel(column, row).r
				var uniform_gain := grain.get_pixel(column, row).r - baseline
				if baseline >= 0.8 or uniform_gain < 14.0 / 255.0: continue
				var spot_gain := spotlight.get_pixel(column, row).r - baseline
				if spot_gain <= uniform_gain * 0.4: suppressed += 1
				if absf(spot_gain - uniform_gain) <= 2.0 / 255.0: retained += 1
	check(suppressed > 50 and retained > 50, "调低暗处可见度只削弱暗区颗粒，保留光带上的强度：%d／%d" % [suppressed, retained])
	shadow_slider.value = shadow_visibility
	surface.render_scale = 1.0
	surface._sync_viewport_resolution()
	var small_grain := await shot(surface)
	grain_slider.value = 0.0
	check((await shot(surface)).get_data() == small_grain.get_data(), "原尺寸下无法分辨的细颗粒收敛为均匀反光")
	grain_slider.value = detail
	surface.render_scale = inspect_scale
	surface._sync_viewport_resolution()
	frame.set_shader_parameter("pointer_light_enabled", pointer_light)
