extends TextureRect

signal light_updated

## 轮次只决定目标时段。桌面独立推进过渡，不消耗游戏随机数。
const Period = ShortMazeRunState.Period
const CROSSING := 1.6 # 日光走过半个白天的秒数
const TWILIGHT := 2.0 # 日落或日出的秒数
const FIRE_STEP := 1.0 / 24.0 # 夜间火光与火星同步刷新
# 清晨、正午、黄昏、夜间、次日清晨。环境色决定背光面的色调。
const SKY := [Color("bed7ff"), Color("fffdf7"), Color("ad90fa"), Color("6189f0"), Color("bed7ff")]
const SUN := [Color("ffdf9e"), Color("fffef9"), Color("dfafff"), Color("946bdc"), Color("ffdf9e")]
const SKY_POWER := [0.51, 0.66, 0.46, 0.52, 0.51] # 环境光强度
const SUN_POWER := [1.04, 0.54, 0.73, 0.0, 1.04] # 直射光强度
const SUN_ANGLES := [46.0, 0.0, -49.0, -94.0] # 相对天顶的角度，正值从左侧照入
const ORIGINS := [Vector2(178, 126), Vector2(1102, 594)] # 两位英雄旁的火源，设计像素
const CENTER := Vector2(640, 360) # 战场中心
const EMBER_SPAN := Vector2(322, 260) # 两个角沿横边、竖边的入场范围，单位为设计像素
const LAMP_PIXELS := Vector4(ORIGINS[0].x, ORIGINS[0].y, ORIGINS[1].x, ORIGINS[1].y) # 两盏火把的桌面像素坐标
var tarot_gold := ShaderMaterial.new()
var _embers := Node2D.new()
var _fire := 0.0

@onready var table: SubViewport = $Table
@onready var sun: DirectionalLight3D = $Table/Window
var torches: Array[OmniLight3D] = []
var _sky: Environment
var _target := -1
var _phase := 0.0
var _start := 0.0
var _end := 0.0
var _duration := 0.0
var _elapsed := 0.0
var _fire_time := 0.0
var _since_draw := 0.0


func _ready() -> void:
	var camera: Camera3D = $Table/Camera
	tarot_gold.shader = preload("res://shaders/event_tarot_gold.gdshader")
	tarot_gold.set_shader_parameter("lamps", LAMP_PIXELS)
	sun.layers = 7 # 战场、事件托盘、商店托盘共用光源
	_sky = camera.environment.duplicate()
	camera.environment = _sky
	table.add_child(_embers)
	table.size_changed.connect(_fit_embers)
	_fit_embers()
	_embers.draw.connect(draw_embers.bind(_embers))
	for origin: Vector2 in ORIGINS:
		var light := OmniLight3D.new()
		light.layers = sun.layers
		light.name = "Torch%d" % torches.size()
		var ground := camera.project_ray_origin(origin * Vector2(table.size) / size)
		var ray := camera.project_ray_normal(Vector2.ZERO)
		light.position = ground + ray * ((0.17 - ground.y) / ray.y) + Vector3.UP * 3.6
		light.shadow_enabled = true
		light.shadow_opacity = 0.85
		light.light_color = Color("ff8044")
		light.omni_range = 5.4 # 火把只照亮英雄附近，远处保留蓝色环境光
		light.omni_attenuation = 1.25
		table.add_child(light)
		torches.append(light)
	_draw_light()
	set_process(false)


func set_period(period: int, animate: bool = true) -> void:
	if period == _target and animate: return
	if _target < 0 or not animate:
		_phase = float(period)
		_duration = 0.0
		_draw_light()
	else:
		_start = fposmod(_phase, 4.0)
		_end = float(period)
		if _end < _start: _end += 4.0
		_duration = CROSSING if period in [Period.NOON, Period.SUNSET] else TWILIGHT
	_elapsed = 0.0
	_target = period
	set_process(_duration > 0.0 or period == Period.NIGHT)


func _process(delta: float) -> void:
	_fire_time += delta
	if _elapsed < _duration:
		_elapsed = minf(_duration, _elapsed + delta)
		_phase = lerpf(_start, _end, smoothstep(0.0, _duration, _elapsed))
		if _elapsed >= _duration:
			_phase = float(_target)
			set_process(_target == Period.NIGHT)
	else:
		_since_draw += delta
		if _since_draw < FIRE_STEP: return
		_since_draw = fmod(_since_draw, FIRE_STEP)
	_draw_light()


func _draw_light() -> void:
	var p := fposmod(_phase, 4.0)
	var i := floori(p)
	var t := p - i
	# 夜间太阳熄灭后才换到左侧地平线。
	var angle := lerpf(94.0, SUN_ANGLES[0], t) if i == Period.NIGHT else lerpf(SUN_ANGLES[i], SUN_ANGLES[i + 1], t)
	sun.basis = Basis(Vector3.BACK, deg_to_rad(angle)) * Basis(Vector3.RIGHT, -PI / 2.0)
	sun.light_color = SUN[i].lerp(SUN[i + 1], t)
	sun.light_energy = lerpf(SUN_POWER[i], SUN_POWER[i + 1], t)
	sun.visible = sun.light_energy > 0.0
	_sky.ambient_light_color = SKY[i].lerp(SKY[i + 1], t)
	_sky.ambient_light_energy = lerpf(SKY_POWER[i], SKY_POWER[i + 1], t)
	_fire = 1.0 - smoothstep(0.03, 0.88, absf(p - 3.0))
	material.set_shader_parameter("night", _fire)
	_embers.visible = _fire > 0.0
	if _embers.visible:
		_embers.queue_redraw()
	for j in torches.size():
		var lamp := torches[j]
		lamp.visible = _fire > 0.0
		var clock := _fire_time * (1.0 + j * 0.073) + j * 2.31
		var flicker := 1.0 + 0.09 * sin(clock * 3.7) + 0.047 * sin(clock * 6.3) + 0.023 * sin(clock * 10.7)
		lamp.light_energy = 3.15 * _fire * flicker
	table.render_target_update_mode = SubViewport.UPDATE_ONCE
	var sky := _sky.ambient_light_color * _sky.ambient_light_energy
	var direct := sun.light_color * sun.light_energy
	tarot_gold.set_shader_parameter("night", _fire)
	tarot_gold.set_shader_parameter("sky", Vector3(sky.r, sky.g, sky.b))
	tarot_gold.set_shader_parameter("sunlight", Vector3(direct.r, direct.g, direct.b))
	tarot_gold.set_shader_parameter("sun_x", sun.basis.z.x)
	tarot_gold.set_shader_parameter("flame", Vector2(torches[0].light_energy, torches[1].light_energy))
	light_updated.emit()


func _fit_embers() -> void:
	_embers.scale = Vector2(table.size) / size


func draw_embers(canvas: Node2D, offset := Vector2.ZERO) -> void:
	if _fire <= 0.0: return
	# 桌面比视口高，切换到收藏视角时仍从可见画面的边缘入场。托盘使用自己的裁切偏移。
	if canvas == _embers:
		offset = (get_parent() as Control).position.round()
	for side in ORIGINS.size():
		var sign_in := 1.0 if side == 0 else -1.0
		var corner := Vector2.ZERO if side == 0 else CENTER * 2.0
		for n in 29:
			var seed := float(n + side * 31)
			var life := _fire_time * (0.36 + 0.07 * sin(seed)) + seed * 0.618
			var age := fposmod(life, 1.0)
			# 从相邻两条屏幕边外各退 8 像素，横向飘动只沿边缘切线，确保入场时穿过边线。
			var along := Vector2.RIGHT if n % 2 == 0 else Vector2.DOWN
			var normal := Vector2.DOWN if n % 2 == 0 else Vector2.RIGHT
			var spread := fposmod(seed * 0.7549 + floorf(life) * 0.29, 1.0)
			var start := corner + sign_in * (along * EMBER_SPAN * spread - normal * 8.0)
			var inward := (start.direction_to(CENTER) + normal * sign_in * 0.35).normalized()
			var travel := age * (242.0 + 55.0 * sin(seed * 7.3))
			var drift := 28.0 * sin(seed * 2.4 + age * 5.0) * sin(age * PI)
			var point := start + inward * travel + along * drift
			var tint := Color("ffb381").lerp(Color("ff3824"), age)
			tint.a = _fire * (1.0 - smoothstep(0.16, 1.0, age))
			var width := 4 if n % 4 == 0 else 3
			canvas.draw_rect(Rect2((point - Vector2.ONE * width * 0.5).round() - offset, Vector2(width, width)), tint)
