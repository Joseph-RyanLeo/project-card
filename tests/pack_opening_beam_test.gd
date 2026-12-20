extends SceneTree

## 实际 GPU 读取开口金光。用透明底分开检查连续光束和原像素光点，不写配置或存档。
const Glow := preload("res://scripts/ui/pack_opening_glow.gd")
const Settings := preload("res://scripts/ui/pack_opening_effect_settings.gd")
var viewport: SubViewport
var glow: Glow
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if ok:
		print("通过 ", label)
	else:
		failures += 1
		push_error(label)


func _render() -> Image:
	glow.queue_redraw()
	await process_frame
	RenderingServer.force_draw(false)
	return viewport.get_texture().get_image()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("开包光束验收需要实际 GPU，跳过无窗口模式")
		quit()
		return
	viewport = SubViewport.new()
	viewport.size = Vector2i(512, 400)
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	glow = Glow.new()
	viewport.add_child(glow)
	glow.size = Vector2(viewport.size)
	glow.set_process(false)
	glow.origin = Vector2(256, 382)
	glow.effects = Settings.defaults()
	var values := glow.effects
	values.normal_flare_width = 0
	values.rare_flare_width = 0
	values.particle_count = 0
	_check(not (await _render()).get_used_rect().has_area(), "封口未撕开时不发光")
	glow.strength = 1.0
	var normal := await _render()
	_check(normal.get_pixel(256, 350).a > 0.5 and normal.get_pixel(256, 195).a == 0.0, "普通包从开口发光，在设定高度内收尾")
	glow.strength = 0.5
	_check(absf((await _render()).get_pixel(256, 350).a - normal.get_pixel(256, 350).a * 0.5) < 0.01, "跟随退壳亮度衰减")
	glow.strength = 1.0
	values.normal_height_ratio = 0.0
	_check(not (await _render()).get_used_rect().has_area(), "普通包高度比例可调至零")
	values.normal_height_ratio = 1.0
	values.normal_width_ratio = 0.0
	_check(not (await _render()).get_used_rect().has_area(), "普通包宽度比例可调至零")
	glow.rare = true
	var rare := await _render()
	_check(rare.get_pixel(256, 0).a > 0.2 and rare.get_used_rect().size.x > normal.get_used_rect().size.x, "稀有包光束更宽并到达画面顶部")
	var coverage := rare.get_used_rect()
	_check(coverage.position.x >= 76 and coverage.end.x <= 436 and coverage.end.y <= 382, "光束不越过半宽或落到开口下方")
	var levels := {}
	var max_step := 0.0
	var last := 0.0
	for x in viewport.size.x:
		var alpha := rare.get_pixel(x, 80).a
		levels[alpha] = true
		max_step = maxf(max_step, absf(last - alpha))
		last = alpha
	_check(levels.size() >= 60 and max_step < 0.12, "横截面连续渐变，%d 个透明度级别，最大相邻变化 %.3f" % [levels.size(), max_step])
	values.pixel = 16
	_check((await _render()).get_data() == rare.get_data(), "光点对齐步长不改动光束")
	glow.origin.x += 0.5
	_check((await _render()).get_data() != rare.get_data(), "光源随封口连续移动，不吸附到光点格")
	glow.origin.x -= 0.5
	glow.elapsed = 0.6
	_check((await _render()).get_data() != rare.get_data(), "开包计时推动束内流动")
	glow.elapsed = 0.0
	_check((await _render()).get_data() == rare.get_data(), "相同进度可复现")
	values.beam_taper = 0.0
	var narrow := await _render()
	values.beam_taper = 1.0
	var wide := await _render()
	_check(narrow.get_pixel(312, 355).a == 0.0 and wide.get_pixel(312, 355).a > 0.05, "底宽两端即时生效")
	values.beam_layers = 1.0
	var single := await _render()
	values.beam_layers = 12.0
	var full := await _render()
	_check(full.get_pixel(312, 355).a > single.get_pixel(312, 355).a, "增减渐变层数改变侧光")
	values.beam_outer_alpha = 0.0
	values.core_r = 0.0
	var cyan := (await _render()).get_pixel(256, 350)
	_check(cyan.r == 0.0 and cyan.g > 0.5 and cyan.a > 0.5, "关外围后只保留核心调色")
	values.beam_core_alpha = 0.0
	_check(not (await _render()).get_used_rect().has_area(), "内外透明度同时归零无残光")
	values.beam_outer_alpha = 0.6
	values.gold_g = 0.0
	var pink := (await _render()).get_pixel(256, 350)
	_check(pink.g == 0.0 and pink.r > 0.5, "关核心后只保留外围调色")
	values.beam_width = 0.0
	_check(not (await _render()).get_used_rect().has_area(), "光束半宽可调至零")
	values.beam_width = 180.0
	values.beam_height = 0.0
	_check(not (await _render()).get_used_rect().has_area(), "光束高度可调至零")
	values.beam_height = 640.0
	await _render()
	glow.card_reveal = true
	values.halo_count = 0
	_check(not (await _render()).get_used_rect().has_area(), "进入检视首帧即关闭光束")
	values.halo_count = 1
	values.halo_radius = 40
	values.pixel = 4
	_check((await _render()).get_used_rect() == Rect2i(264, 380, 8, 8), "IV 光环保留像素对齐、半径与尺寸")
	glow.card_reveal = false
	values.beam_outer_alpha = 0.0
	values.particle_count = 1
	values.particle_speed = 0.5
	glow.elapsed = 1.0
	var spark := await _render()
	_check(spark.get_used_rect() == Rect2i(256, 64, 4, 4) and absf(spark.get_pixel(256, 64).a - 0.5) < 0.01, "上升光点保留尺寸、相位和透明度")
	values.particle_count = 0
	values.rare_flare_width = 100
	_check((await _render()).get_used_rect() == Rect2i(156, 380, 200, 8), "横闪保留封口像素对齐与宽度")
	glow.strength = 0.0
	_check(not (await _render()).get_used_rect().has_area(), "归零后不留光点或光束")
	viewport.queue_free()
	await process_frame
	print("开包光束实渲失败数 ", failures)
	quit(1 if failures else 0)
