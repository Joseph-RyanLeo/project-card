extends TextureRect

signal light_updated
signal atmosphere_updated
signal map_changed(map_id: String)

## 轮次只决定目标时段。桌面独立推进过渡，不消耗游戏随机数。
const Period = ShortMazeRunState.Period
const Atmosphere = preload("res://scripts/ui/table_atmosphere.gd")
const CROSSING := 1.6 # 日光走过半个白天的秒数
const TWILIGHT := 2.0 # 日落或日出的秒数
const FIRE_STEP := 1.0 / 24.0 # 地图、天气、火光共用一次桌面刷新
const BONE_TRIBE := "bone_tribe" # 仅提供完整地图视觉，不加入普通路线抽取
const MAP_IDS := [ShortMazeRunState.FOREST, ShortMazeRunState.MINE, ShortMazeRunState.TOMB, BONE_TRIBE]
const MAP_SCRIPTS := {
	ShortMazeRunState.FOREST: preload("res://scripts/ui/table_maps/spirit_stained_forest.gd"),
	ShortMazeRunState.MINE: preload("res://scripts/ui/table_maps/twisted_vein.gd"),
	ShortMazeRunState.TOMB: preload("res://scripts/ui/table_maps/styx_tomb.gd"),
	BONE_TRIBE: preload("res://scripts/ui/table_maps/bone_tribe.gd"),
}
const WEATHER_KEYS := {
	ShortMazeRunState.FOREST: ["clear", "rain", "sunbreak"],
	ShortMazeRunState.MINE: ["clear", "mist", "seep", "quake"],
	ShortMazeRunState.TOMB: ["clear", "ice_wind", "ghosts"],
	BONE_TRIBE: ["clear", "sand", "blood_rain"],
}
const WEATHER_SECONDS := 48.0 # 沿用森林细雨、雨后放晴的可见时间周期
const WET_WEATHER := ["rain", "seep", "blood_rain"] # 会改变公共家具湿润度的天气
# 每个时段依次为环境色、环境强度、直射色、直射强度；0/1/2/3 为上午/中午/下午/晚上。
const LIGHTS := {
	ShortMazeRunState.MINE: [
		[Color("6096b8"), 0.33, Color("91d6e7"), 0.23],
		[Color("809fbf"), 0.36, Color("c0e3ee"), 0.28],
		[Color("6867ad"), 0.31, Color("9c9cdd"), 0.19],
		[Color("5366b6"), 0.32, Color("7d8ad9"), 0.0]],
	ShortMazeRunState.FOREST: [
		[Color("66aea5"), 0.32, Color("a2d2bc"), 0.29],
		[Color("b1c8bd"), 0.36, Color("e1dcc0"), 0.35],
		[Color("6c99b0"), 0.32, Color("9cc3cc"), 0.26],
		[Color("497d93"), 0.30, Color("78a4bc"), 0.0]],
	ShortMazeRunState.TOMB: [
		[Color("568b79"), 0.30, Color("83bea4"), 0.22],
		[Color("8bae98"), 0.34, Color("b6d7ba"), 0.29],
		[Color("628c79"), 0.29, Color("8cb69a"), 0.20],
		[Color("427b62"), 0.28, Color("78a98c"), 0.0]],
	BONE_TRIBE: [
		[Color("bc9671"), 0.32, Color("e4bd83"), 0.29],
		[Color("cab490"), 0.36, Color("ebd4a6"), 0.35],
		[Color("b57b60"), 0.31, Color("e4a16f"), 0.25],
		[Color("a15359"), 0.29, Color("ba6370"), 0.0]],
}
const DAY_FIRE := {ShortMazeRunState.MINE: 0.0, ShortMazeRunState.TOMB: 0.08, ShortMazeRunState.FOREST: 0.0, BONE_TRIBE: 0.12} # 矿灯只在下午微亮、晚上点亮
const SUN_ANGLES := [36.0, 7.0, -37.0, -72.0] # 相对天顶的横向入射角
const SUN_TILT := 13.0 # 从屏幕上方照入，正午也能看到下沿投影
const ORIGINS := [Vector2(178, 126), Vector2(1102, 594)] # 两位英雄旁的火源，设计像素
const CENTER := Vector2(640, 360) # 战场中心
const EMBER_SPAN := Vector2(322, 260) # 两个角沿横边、竖边的入场范围，单位为设计像素
const LAMP_PIXELS := Vector4(ORIGINS[0].x, ORIGINS[0].y, ORIGINS[1].x, ORIGINS[1].y) # 两盏火把的桌面像素坐标
var tarot_gold := ShaderMaterial.new()
var card_tint := Color.WHITE # 桌面纸牌的漫反射调制，不含局部火光和金墨反射
var _embers := Node2D.new()
var _fire := 0.0

@onready var table: SubViewport = $Table
@onready var sun: DirectionalLight3D = $Table/Window
var torches: Array[OmniLight3D] = []
# 卡牌和前景在 light_updated 时读取已乘强度的光色，和三维场景共用同一组灯。
var sky_tint: Vector3:
	get:
		var tint := _sky.ambient_light_color
		return Vector3(tint.r, tint.g, tint.b) * _sky.ambient_light_energy
var sun_tint: Vector3:
	get:
		var tint := sun.light_color
		return Vector3(tint.r, tint.g, tint.b) * sun.light_energy
var torch_energy: Vector2:
	get: return Vector2(torches[0].light_energy, torches[1].light_energy)
var _sky: Environment
var _pack := ShortMazeRunState.MINE
var _target := -1
var _phase := 0.0
var _start := 0.0
var _end := 0.0
var _duration := 0.0
var _elapsed := 0.0
var _fire_time := 0.0
var _since_draw := 0.0
var woodland_time := 0.0 # 仅在林地可见时推进，抽牌、翻牌和详情共用同一段天气
var map_id: String:
	get: return _pack
var weather_preview_index := 0 # 0 自动，其余按 WEATHER_KEYS 中的顺序选择
var weather := "clear" # 当前地图交付给布景的英文天气键
var forest_rain := 0.0 # 原森林自动阵雨强度，事件布景直接复用
var forest_clearing := 0.0 # 原雨后放晴强度，不随时段选择重置
var atmosphere_seconds: float:
	get: return woodland_time if _pack == ShortMazeRunState.FOREST else _fire_time
var _map_node: Node3D
var _drawer_openness := Vector4.ZERO # 左上资源、左下法术、右上法术、右下资源的实际展开量
var _surface_materials: Array[Dictionary] = []
var _atmosphere_views: Array[WeakRef] = []
var _canvas_surfaces: Array[Dictionary] = []


func _enter_tree() -> void:
	get_viewport().size_changed.connect(_fit_table)


func _exit_tree() -> void:
	# 退出布景编辑器时，恢复主界面会在释放预览节点之前调整视口大小。
	get_viewport().size_changed.disconnect(_fit_table)


func _ready() -> void:
	var camera: Camera3D = $Table/Camera
	tarot_gold.shader = preload("res://shaders/event_tarot_gold.gdshader")
	tarot_gold.set_shader_parameter("lamps", LAMP_PIXELS)
	sun.layers = 7 # 战场、事件托盘、商店托盘共用光源
	_sky = camera.environment.duplicate()
	camera.environment = _sky
	# 使用主视口的设计坐标与裁切，独立于世界滚动、托盘取景和桌面采样倍率。
	var overlay := CanvasLayer.new()
	overlay.name = "EdgeEmbers"
	overlay.layer = 1 # 高于游戏主画布，仍由暂停菜单和换场遮罩覆盖
	add_child(overlay)
	overlay.add_child(_embers)
	_embers.draw.connect(_draw_embers)
	visibility_changed.connect(func(): overlay.visible = is_visible_in_tree())
	overlay.visible = is_visible_in_tree()
	_fit_table()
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
	if table.has_node("Oak"):
		style_table_model(table.get_node("Oak"))
	_mount_map()
	_draw_light()
	set_process(true)


func set_period(period: int, animate: bool = true, pack: String = _pack) -> void:
	if not LIGHTS.has(pack): pack = ShortMazeRunState.MINE
	period = posmod(period, 4)
	if pack != _pack:
		_pack = pack
		weather_preview_index = 0
		_mount_map()
		map_changed.emit(_pack)
		animate = false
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
	set_process(true)


func _process(delta: float) -> void:
	if not _clock_visible(): return
	_fire_time += delta
	if _pack == ShortMazeRunState.FOREST: woodland_time += delta
	if _elapsed < _duration:
		_elapsed = minf(_duration, _elapsed + delta)
		_phase = lerpf(_start, _end, smoothstep(0.0, _duration, _elapsed))
		if _elapsed >= _duration:
			_phase = float(_target)
	else:
		_since_draw += delta
		if _since_draw < FIRE_STEP: return
		_since_draw = fmod(_since_draw, FIRE_STEP)
		_draw_weather()
		return
	_draw_light()


func register_atmosphere_view(view: Control) -> void:
	# 编辑器灯光容器自身不可见，但其独立托盘仍需要同一个可见时钟。
	for existing in _atmosphere_views:
		if existing.get_ref() == view: return
	_atmosphere_views.append(weakref(view))


func bind_canvas_surface(view: CanvasItem, weight: float = 0.65) -> void:
	# 只登记未受三维光照的装饰贴图；self_modulate 不传给子节点中的文字、数值或提示。
	for entry in _canvas_surfaces:
		if entry.view.get_ref() == view:
			entry.weight = clampf(weight, 0.0, 1.0)
			_sync_canvas_surfaces()
			return
	_canvas_surfaces.append({"view": weakref(view), "base": view.self_modulate, "weight": clampf(weight, 0.0, 1.0)})
	_sync_canvas_surfaces()


func surface_tint_at(world_pixel: Vector2, weight: float = 0.65) -> Color:
	# 烘焙图没有法线，只接收同一组灯的平面漫反射；保留原图体积，暗部有有限可读补偿。
	var reach := Vector2(1.0 - smoothstep(0.0, 540.0, world_pixel.distance_to(ORIGINS[0])),
		1.0 - smoothstep(0.0, 540.0, world_pixel.distance_to(ORIGINS[1])))
	var incident := sky_tint + sun_tint + Vector3(0.19, 0.09, 0.025) * torch_energy.dot(reach)
	var diffuse := Color(sqrt(clampf(0.18 + 0.70 * incident.x, 0.0, 1.0)),
		sqrt(clampf(0.18 + 0.70 * incident.y, 0.0, 1.0)), sqrt(clampf(0.18 + 0.70 * incident.z, 0.0, 1.0)))
	return Color.WHITE.lerp(diffuse, clampf(weight, 0.0, 1.0))


func _sync_canvas_surfaces() -> void:
	for i in range(_canvas_surfaces.size() - 1, -1, -1):
		var entry := _canvas_surfaces[i]
		var view := entry.view.get_ref() as CanvasItem
		if not is_instance_valid(view):
			_canvas_surfaces.remove_at(i)
			continue
		var local_center: Vector2 = view.size * 0.5 if view is Control else Vector2.ZERO
		var pixel := get_global_transform_with_canvas().affine_inverse() * view.get_global_transform_with_canvas() * local_center
		view.self_modulate = entry.base * surface_tint_at(pixel, entry.weight)


func emission_weight(role: StringName) -> float:
	# 事件模型与整桌矿脉使用同一时段：矿石下午微亮，矿灯仅在入夜后点亮。
	if role not in [&"mine_ore", &"mine_lamp"]: return 1.0
	return Atmosphere.cycle_weight(Atmosphere.MINE_LAMP_GLOW if role == &"mine_lamp" else Atmosphere.MINE_ORE_GLOW, _phase)


func _clock_visible() -> bool:
	if is_visible_in_tree() and get_global_rect().intersects(get_viewport_rect()): return true
	for i in range(_atmosphere_views.size() - 1, -1, -1):
		var view := _atmosphere_views[i].get_ref() as Control
		if not is_instance_valid(view):
			_atmosphere_views.remove_at(i)
		elif view.is_visible_in_tree() and view.get_global_rect().intersects(view.get_viewport_rect()):
			return true
	return false


func set_weather_preview(index: int) -> void:
	weather_preview_index = clampi(index, 0, WEATHER_KEYS[_pack].size())
	_draw_weather()


func _draw_weather() -> void:
	if not is_zero_approx(_fire):
		_draw_light()
		return
	# 日照固定时，起雾等干燥天气只改变布景。干湿切换才需要刷新独立托盘的家具。
	var was_wet := weather in WET_WEATHER
	_update_weather()
	var wet_changed := was_wet != (weather in WET_WEATHER)
	if wet_changed: _refresh_surfaces()
	_draw_atmosphere()
	if wet_changed: light_updated.emit()


func _update_weather() -> void:
	var t := fmod(woodland_time, WEATHER_SECONDS)
	forest_rain = smoothstep(10.0, 16.0, t) * (1.0 - smoothstep(21.0, 28.0, t))
	forest_clearing = smoothstep(23.0, 29.0, t) * (1.0 - smoothstep(30.0, 41.0, t))
	var keys: Array = WEATHER_KEYS[_pack]
	if weather_preview_index > 0:
		weather = keys[weather_preview_index - 1]
		if _pack == ShortMazeRunState.FOREST:
			forest_rain = float(weather == "rain")
			forest_clearing = float(weather == "sunbreak")
	elif _pack == ShortMazeRunState.FOREST:
		weather = "rain" if forest_rain > 0.05 else ("sunbreak" if forest_clearing > 0.05 else "clear")
	else:
		# 地下与部落按固定可见时间轮换天气，布局和对局随机源都不参与。
		var slot := floori(fmod(_fire_time, 80.0) / 20.0)
		weather = keys[mini(slot, keys.size() - 1)]


func _mount_map() -> void:
	if is_instance_valid(_map_node):
		table.remove_child(_map_node)
		_map_node.queue_free()
		_map_node = null
	# 编辑器的同脚本预览只有灯光，没有真实 Oak；由编辑器自身负责布局。
	if not table.has_node("Oak"): return
	# 四图正式引用随场景一起检查和导出，不把缺失脚本静默回退成空桌面。
	var script: GDScript = MAP_SCRIPTS[_pack]
	_map_node = script.new() as Node3D
	_map_node.name = "MapEnvironment"
	table.add_child(_map_node)
	if _map_node.has_method("set_drawer_openness"):
		_map_node.set_drawer_openness(_drawer_openness)
	if DisplayServer.get_name() != "headless":
		_warm_table.call_deferred()


func _warm_table() -> void:
	Atmosphere.warm_table(self)


func bind_drawer(slot: int, tray: Control, shown_x: float, hidden_x: float) -> void:
	# 取真实位移，半途反向或在编队编辑器直接切边时也能回到正确姿态。
	var sync := func() -> void:
		# Control 对近似相等的位置不再发 item_rect_changed，末帧也要精确落在端点。
		var x := tray.position.x
		var amount := clampf(inverse_lerp(hidden_x, shown_x, x), 0.0, 1.0)
		if not tray.visible or is_equal_approx(x, hidden_x): amount = 0.0
		elif is_equal_approx(x, shown_x): amount = 1.0
		if _drawer_openness[slot] == amount: return
		_drawer_openness[slot] = amount
		if is_instance_valid(_map_node) and _map_node.has_method("set_drawer_openness"):
			_map_node.set_drawer_openness(_drawer_openness)
			table.render_target_update_mode = SubViewport.UPDATE_ONCE
	tray.item_rect_changed.connect(sync)
	tray.visibility_changed.connect(sync)
	sync.call()


func _draw_atmosphere() -> void:
	if is_instance_valid(_map_node) and _map_node.has_method("set_atmosphere"):
		_map_node.set_atmosphere(_phase, weather, atmosphere_seconds)
	table.render_target_update_mode = SubViewport.UPDATE_ONCE
	_sync_canvas_surfaces()
	atmosphere_updated.emit()


func _refresh_surfaces() -> void:
	for i in range(_surface_materials.size() - 1, -1, -1):
		var entry := _surface_materials[i]
		if not is_instance_valid(entry.node.get_ref()):
			_surface_materials.remove_at(i)
			continue
		var paint: ShaderMaterial = entry.paint
		if paint.shader == preload("res://shaders/runner.gdshader"):
			paint.set_shader_parameter("map_has_ground", is_instance_valid(_map_node))
		paint.set_shader_parameter("map_kind", MAP_IDS.find(_pack))
		paint.set_shader_parameter("map_wet", float(weather in WET_WEATHER))


func style_table_model(model: Node3D) -> void:
	# 只替换公共家具的表面；英雄、资源、摆件保持原模型材质。重复挂入不叠加材质。
	if model.has_meta("table_map_styled"): return
	model.set_meta("table_map_styled", true)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if part.material_override is ShaderMaterial and part.material_override.shader == preload("res://shaders/runner.gdshader"):
			_register_map_surface(part, part.material_override)
			continue
		for index in part.mesh.get_surface_count():
			var active := part.get_active_material(index)
			if active is ShaderMaterial and active.shader == preload("res://shaders/tray_shadow.gdshader"):
				_register_map_surface(part, active)
				continue
			var source := part.get_active_material(index) as StandardMaterial3D
			if not source: continue
			var title := source.resource_name.to_lower()
			if not (title.begins_with("chestnut") or title.begins_with("carved") or title in ["burnished oak", "end grain", "felt", "royal blue felt"]): continue
			var paint := ShaderMaterial.new()
			paint.shader = preload("res://shaders/table_map_surface.gdshader")
			paint.set_shader_parameter("base_color", source.albedo_color)
			paint.set_shader_parameter("base_roughness", source.roughness)
			paint.set_shader_parameter("use_vertex_color", source.vertex_color_use_as_albedo)
			paint.set_shader_parameter("fabric", "felt" in title)
			paint.set_shader_parameter("has_texture", source.albedo_texture != null)
			if source.albedo_texture: paint.set_shader_parameter("base_texture", source.albedo_texture)
			part.set_surface_override_material(index, paint)
			_register_map_surface(part, paint)
	_refresh_surfaces()


func _register_map_surface(part: MeshInstance3D, paint: ShaderMaterial) -> void:
	var bounds := part.get_aabb()
	paint.set_shader_parameter("map_center", Vector2(bounds.get_center().x, bounds.get_center().z))
	paint.set_shader_parameter("map_half_extent", Vector2(bounds.size.x, bounds.size.z) * 0.5)
	_surface_materials.append({"node": weakref(part), "paint": paint})


func _draw_light() -> void:
	_update_weather()
	var p := fposmod(_phase, 4.0)
	var i := floori(p)
	var t := p - i
	# 夜间太阳熄灭后才换到左侧地平线。
	var angle := lerpf(-SUN_ANGLES[Period.NIGHT], SUN_ANGLES[0], t) if i == Period.NIGHT else lerpf(SUN_ANGLES[i], SUN_ANGLES[i + 1], t)
	sun.basis = Basis(Vector3.RIGHT, deg_to_rad(-SUN_TILT)) * Basis(Vector3.BACK, deg_to_rad(angle)) * Basis(Vector3.RIGHT, -PI / 2.0)
	var cycle: Array = LIGHTS[_pack]
	var a: Array = cycle[i]
	var b: Array = cycle[(i + 1) % cycle.size()]
	_sky.ambient_light_color = a[0].lerp(b[0], t)
	_sky.ambient_light_energy = lerpf(a[1], b[1], t)
	sun.light_color = a[2].lerp(b[2], t)
	sun.light_energy = lerpf(a[3], b[3], t)
	sun.visible = sun.light_energy > 0.0
	_fire = 1.0 - smoothstep(0.03, 0.88, absf(p - 3.0))
	material.set_shader_parameter("night", _fire)
	material.set_shader_parameter("night_bounce", Vector3(_sky.ambient_light_color.r, _sky.ambient_light_color.g, _sky.ambient_light_color.b) * 0.10)
	_embers.visible = _fire > 0.0
	if _embers.visible:
		_embers.queue_redraw()
	var flame := lerpf(DAY_FIRE[_pack], 1.0, _fire)
	if _pack == ShortMazeRunState.MINE and i == Period.SUNSET: flame = lerpf(0.08, 1.0, t)
	for j in torches.size():
		var lamp := torches[j]
		lamp.visible = flame > 0.0
		var clock := _fire_time * (1.0 + j * 0.073) + j * 2.31
		var flicker := 1.0 + 0.09 * sin(clock * 3.7) + 0.047 * sin(clock * 6.3) + 0.023 * sin(clock * 10.7)
		lamp.light_energy = 2.6 * flame * lerpf(1.0, flicker, _fire)
	_refresh_surfaces()
	var incident := sky_tint + sun_tint
	card_tint = Color.WHITE.lerp(Color(incident.x, incident.y, incident.z), 0.22) # 只混入 22% 环境光，保留插画底色
	tarot_gold.set_shader_parameter("night", _fire)
	tarot_gold.set_shader_parameter("sky", sky_tint)
	tarot_gold.set_shader_parameter("sunlight", sun_tint)
	tarot_gold.set_shader_parameter("sun_x", sun.basis.z.x)
	tarot_gold.set_shader_parameter("flame", torch_energy)
	_draw_atmosphere()
	light_updated.emit()


# 直接把唯一桌面视口画入主场景。视角滚动只移动 WoodWorld，不重建纹理或相机。
func _fit_table() -> void:
	var target := Vector2i((size * get_viewport().get_stretch_transform().get_scale()).round())
	if target == table.size: return
	table.size = target
	table.render_target_update_mode = SubViewport.UPDATE_ONCE


# 独立取景的托盘和书不能向主桌面深度缓冲写入阴影。直接复用各自的透明轮廓。
func contact_shadow(source: TextureRect) -> TextureRect:
	var shade := TextureRect.new()
	shade.name = "ContactShadow"
	# 先解除视口贴图的最小尺寸约束，再用实体的逻辑尺寸。离树建板时
	# FULL_RECT 的参照尚不存在，读档重建会把纹理像素当成桌面尺寸。
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.texture = source.texture
	shade.size = source.size
	source.resized.connect(func(): shade.size = source.size)
	shade.texture_filter = TEXTURE_FILTER_NEAREST
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	shade.material = preload("res://shaders/pixel_shadow.tres")
	shade.self_modulate = Color(0.03, 0.015, 0.06, 0.55)
	shade.show_behind_parent = true
	source.add_child(shade)
	return shade


func shadow_offset() -> Vector2:
	# 夜里双火把分居两侧，横向分量抵消，保留落桌接触影。
	return Vector2(-sun.basis.z.x * 20.0 * (1.0 - _fire), 9.0).round()


func _draw_embers() -> void:
	if _fire <= 0.0: return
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
			_embers.draw_rect(Rect2((point - Vector2.ONE * width * 0.5).round(), Vector2(width, width)), tint)
