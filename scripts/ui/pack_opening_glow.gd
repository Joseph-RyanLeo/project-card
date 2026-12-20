extends Control

## 撕口光束单独柔化。像素光点、横闪与 IV 卡光环继续使用原绘制坐标和计时。
const BEAM_SHADER := preload("res://shaders/pack_opening_beam.gdshader")
const Settings = preload("res://scripts/ui/pack_opening_effect_settings.gd")
var _beam := ColorRect.new()
var _light := ShaderMaterial.new()
var effects: Dictionary = Settings.get_values()
var origin := Vector2.ZERO
var strength := 0.0
var elapsed := 0.0
var rare := false
var card_reveal := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_light.shader = BEAM_SHADER
	_beam.material = _light
	_beam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_beam.show_behind_parent = true
	_beam.size = Vector2.ONE # 缩放单位矩形即可跟随光束，避免每帧重建几何
	_beam.hide()
	add_child(_beam)


func _process(delta: float) -> void:
	elapsed += delta
	queue_redraw()


func _draw() -> void:
	if strength <= 0.0 or card_reveal:
		_beam.hide()
	if strength <= 0.0:
		return
	var pixel: float = effects.pixel
	var gold := Color(effects.gold_r / 255.0, effects.gold_g / 255.0, effects.gold_b / 255.0)
	var core := Color(effects.core_r / 255.0, effects.core_g / 255.0, effects.core_b / 255.0)
	var center := origin.snapped(Vector2.ONE * pixel)
	if card_reveal:
		var radius: float = effects.halo_radius * (1.0 - strength * (1.0 - effects.halo_start_ratio))
		for index: int in int(effects.halo_count):
			var angle := TAU * float(index) / maxf(1.0, effects.halo_count)
			var point := (center + Vector2.from_angle(angle) * radius).snapped(Vector2.ONE * pixel)
			draw_rect(Rect2(point - Vector2.ONE * pixel * effects.halo_point_scale * 0.5, Vector2.ONE * pixel * effects.halo_point_scale), Color(gold, strength))
	else:
		var height: float = effects.beam_height if rare else effects.beam_height * effects.normal_height_ratio
		var width: float = effects.beam_width if rare else effects.beam_width * effects.normal_width_ratio
		_sync_beam(width, height, gold, core)
		for index: int in int(effects.particle_count):
			var phase := fmod(elapsed * effects.particle_speed + float(index) * effects.particle_spacing, 1.0)
			var x := sin(float(index) * effects.particle_spread) * width
			var point := (center + Vector2(x * phase, -phase * height)).snapped(Vector2.ONE * pixel)
			draw_rect(Rect2(point, Vector2.ONE * pixel), Color(core, strength * (1.0 - phase)))
	var flare: float = (effects.rare_flare_width if rare else effects.normal_flare_width) * strength
	draw_rect(Rect2(center - Vector2(flare, pixel), Vector2(flare * 2.0, pixel * 2.0)), Color(core, strength))


func _sync_beam(half_width: float, height: float, gold: Color, core: Color) -> void:
	# 单独保留连续的原点。仅计算开口上方的局部矩形，避免稀有长光束填充整屏。
	var shown := minf(origin.y, height)
	_beam.visible = half_width > 0.0 and shown > 0.0
	if not _beam.visible: return
	_beam.position = origin - Vector2(half_width, shown)
	_beam.scale = Vector2(half_width * 2.0, shown)
	_beam.self_modulate.a = strength
	_light.set_shader_parameter("gold", Color(gold, effects.beam_outer_alpha))
	_light.set_shader_parameter("core", Color(core, effects.beam_core_alpha))
	_light.set_shader_parameter("taper", effects.beam_taper)
	_light.set_shader_parameter("reach", shown / height)
	_light.set_shader_parameter("layers", int(effects.beam_layers))
	_light.set_shader_parameter("seconds", elapsed)
