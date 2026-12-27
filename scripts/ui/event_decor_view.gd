extends TextureRect

## 抽牌与编辑预览共用同一个正交相机。保存坐标为内框的逻辑像素，原点在左上。
const Data = preload("res://scripts/data/event_decor.gd")
const INNER := Rect2(39,48,824,252) # 保留旧布景的落点原点，视口向四周扩展以容纳跨框的模型
const MINE := "res://assets/ui/event_mine/mine_parts.glb"
const PROP_PATH := "res://assets/props/%s/%s/%s.glb"
@onready var viewport: SubViewport = $TableView
@onready var camera: Camera3D = $TableView/TableCamera
@onready var original: MeshInstance3D = $TableView/Mine/Moonstone
var instances: Array[MeshInstance3D] = []
const Tray = preload("res://scripts/ui/table_tray.gd")
const WIND_TREES := [
	"01_fir", "02_fir_young", "03_elder", "04_oak", "05_sapling",
	"20_shrub", "21_holly", "42_curl_fir", "43_hollow_tree", "44_willow",
]
const WIND_HERBS := ["24_daisies", "30_herb", "31_fern"] # 软茎从根部弯曲，花冠和蕨尖跟随叶丛
const Relief = preload("res://scripts/ui/table_relief.gd")
var _relief: Relief
var _tray: Tray
var _paints: Array[ShaderMaterial] = []
var _leaf_paint: ShaderMaterial
var _herb_paint: ShaderMaterial
var _woodland := false
var _layout_props: Array = [] # 引用当前摆放数据，重挂后恢复原投影，不重新抽布局
enum Weather { AUTO, CLEAR, RAIN, SUNBREAK }
var weather_mode := Weather.AUTO:
	get:
		return _tray.lighting.weather_preview_index if is_instance_valid(_tray) and _tray.lighting else Weather.AUTO
	set(value):
		if is_instance_valid(_tray) and _tray.lighting: _tray.lighting.set_weather_preview(value)
var _grove_time: float:
	get: return _tray.lighting.woodland_time
var _rain := 0.0
var _sunbreak := 0.0
var _meshes := {}
var _mine_positions := {}
var _shadow: QuadMesh
var _glass: ShaderMaterial
var _scene_sun: DirectionalLight3D
var _scene_torches: Array[OmniLight3D] = []
var _lights := {}
var _active_lights := {}
enum LightKind { RUNE, FLAME, MUSHROOM }
var _light_time := 0.0
const BREATH_SECONDS := 3.2 # 亮到暗再回到亮的秒数
const SPARK_COUNT := 5 # 每个发光面仅保留少量独立飘动的粒子
var _spark_time := 0.0
const SPARK_FRAME := 1.0 / 15.0 # 树冠风动、流水、天气和发光共用一次视口刷新
const WEATHER_SECONDS := preload("res://scripts/ui/table_lighting.gd").WEATHER_SECONDS # 原自动天气周期兼容入口


func bind_tray(tray: Tray) -> void:
	# 所有摆件共用一个深度缓冲。托盘保留原有像素投影和昼夜光源。
	_tray = tray


func _ready() -> void:
	set_process(false)
	if _tray and _tray.lighting:
		for surface in range(4):
			original.set_surface_override_material(surface, original.get_surface_override_material(surface).duplicate())
			if surface > 0: _paints.append(original.get_surface_override_material(surface))
		# 已由槽底接收投影，关闭矿脉网格自带的接触阴影。
		original.get_surface_override_material(0).set_shader_parameter("projected", true)
		_tray.lighting.atmosphere_updated.connect(_sync_light)
		visibility_changed.connect(_sync_visibility)
		_sync_visibility()


func _sync_visibility() -> void:
	$TableView/Mine.visible = is_visible_in_tree()
	_sync_processing()
	if is_visible_in_tree() and camera.is_inside_tree(): place_all(_layout_props)


func _has_inlay() -> bool:
	return _woodland and is_instance_valid(_tray) and is_instance_valid(_tray._inlay)


func _sync_processing() -> void:
	set_process(is_visible_in_tree() and (_has_inlay() or not _active_lights.is_empty()))


func _sync_light() -> void:
	if not is_instance_valid(_tray) or not is_visible_in_tree(): return
	if not camera.is_inside_tree() or not viewport.is_inside_tree() or not _tray.is_inside_tree(): return
	var world := _tray.lighting
	if not is_instance_valid(world) or not world.is_inside_tree(): return
	var key: Vector3 = camera.basis.inverse() * world.sun.basis.z
	var sunlight: Vector3 = world.sun_tint
	var ambient: Vector3 = world.sky_tint
	var fire: Vector2 = world.torch_energy
	var torch_tint: Color = world.torches[0].light_color.srgb_to_linear()
	_sync_scene_light(world)
	for mat in _paints:
		mat.set_shader_parameter("sun_dir", key)
		mat.set_shader_parameter("sun_tint", sunlight)
		mat.set_shader_parameter("sky_tint", ambient)
		mat.set_shader_parameter("lamps", world.LAMP_PIXELS)
		mat.set_shader_parameter("torch_energy", fire)
		mat.set_shader_parameter("torch_tint", Vector3(torch_tint.r, torch_tint.g, torch_tint.b))
	_update_lights()
	if _has_inlay(): _update_weather()
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _sync_scene_light(world: Control) -> void:
	# 手绘面使用上面的统一参数；标准发光材质的底漆使用真实灯，关闭自发光后仍有正确的日照。
	if not _scene_sun:
		_scene_sun = DirectionalLight3D.new()
		viewport.add_child(_scene_sun)
		for _source in world.torches:
			var torch := OmniLight3D.new()
			viewport.add_child(torch)
			_scene_torches.append(torch)
	camera.environment = world._sky
	_scene_sun.basis = world.sun.basis
	_scene_sun.light_color = world.sun.light_color
	_scene_sun.light_energy = world.sun.light_energy
	_scene_sun.visible = world.sun.visible
	var floor_height: float = _tray._root.global_position.y + _tray.FLOOR
	var table_camera: Camera3D = world.table.get_camera_3d()
	if not is_instance_valid(table_camera) or not table_camera.is_inside_tree(): return
	for index in _scene_torches.size():
		var source: OmniLight3D = world.torches[index]
		var torch := _scene_torches[index]
		var floor_position := Vector3(source.position.x, floor_height, source.position.z)
		var pixel := table_camera.unproject_position(floor_position) * world.size / Vector2(world.table.size)
		var on_tray := _tray.get_global_transform_with_canvas().affine_inverse() * world.get_global_transform_with_canvas() * pixel
		torch.position = floor_point(on_tray - INNER.position) + Vector3.UP * (source.position.y - floor_height)
		torch.light_color = source.light_color
		torch.light_energy = source.light_energy
		torch.visible = source.visible
		torch.omni_range = source.omni_range
		torch.omni_attenuation = source.omni_attenuation


func _update_weather() -> void:
	# 短阵雨结束时天光先透进来，随后散去薄雾。太阳落山时不出现光柱。
	_rain = _tray.lighting.forest_rain
	var clearing: float = _tray.lighting.forest_clearing
	var sun: DirectionalLight3D = _tray.lighting.sun
	var light := smoothstep(0.0, 0.52, sun.light_energy) * (1.0 - 0.65 * _rain)
	_sunbreak = light * (1.0 - _rain) * lerpf(0.36, 1.0, clearing)
	for mat in _paints:
		mat.set_shader_parameter("sun_x", sun.basis.z.x)
		_set_weather_uniforms(mat, light)
	_set_weather_uniforms(_tray.material, light)
	_set_weather_uniforms(_tray._inlay.paint, light)
	_tray.refresh()
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _set_weather_uniforms(mat: ShaderMaterial, light: float) -> void:
	mat.set_shader_parameter("grove_time", _grove_time)
	mat.set_shader_parameter("grove_rain", _rain)
	mat.set_shader_parameter("grove_light", light)
	mat.set_shader_parameter("grove_sunbreak", _sunbreak)


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE and is_node_ready():
		# 托盘跨画布重挂时，父级先发可见通知，子相机稍后才入树；全树就绪后再做投影。
		_sync_visibility.call_deferred()
	# 收放面板时整棵树暂时离开场景树，视图自身没有被拆下，保留托盘里的投影与地景。
	if what == NOTIFICATION_UNPARENTED and is_instance_valid(_tray) and _tray.is_node_ready():
		_tray.project_props([], self)


func to_board(point: Vector3) -> Vector2:
	return position + camera.unproject_position(point) * size / Vector2(viewport.size)


func _load_mine() -> void:
	if not _mine_positions.is_empty(): return
	var scene: Node = load(MINE).instantiate()
	for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		_meshes[String(node.name)] = node.mesh
		_mine_positions[String(node.name)] = to_board(node.position) - INNER.position
	scene.free()


func mine_template() -> Array:
	_load_mine()
	var result := []
	for asset: String in _mine_positions:
		result.append(Data.prop(asset, _mine_positions[asset]))
	return result


func asset_mesh(asset: String) -> Mesh:
	if not _meshes.has(asset):
		if asset.begins_with("mine_"):
			_load_mine()
		else:
			var folder := Data.asset_folder(asset)
			var source: Node = load(PROP_PATH % [folder, asset, asset]).instantiate()
			_meshes[asset] = source.find_children("*", "MeshInstance3D", true, false)[0].mesh
			source.free()
	return _meshes[asset]


func make_instance(asset: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = asset_mesh(asset)
	var paints := {"Ground contact":0, "Dry paint":1, "Stone":2, "Polished":3, "Crystal":3, "Native gold":3,
			"Merchant gold":3, "Enamel glass":3, "Cut jewel":3}
	for i in node.mesh.get_surface_count():
		var source := node.mesh.surface_get_material(i) as StandardMaterial3D
		var paint := source.resource_name
		if paint == "Clear glass":
			if not _glass:
				_glass = ShaderMaterial.new()
				_glass.shader = preload("res://shaders/event_decor_glass.gdshader")
				_paints.append(_glass)
			node.set_surface_override_material(i, _glass)
		elif paint == "Dry paint" and _woodland and asset in WIND_TREES:
			node.set_surface_override_material(i, _leaf_paint)
		elif paint == "Dry paint" and _woodland and asset in WIND_HERBS:
			node.set_surface_override_material(i, _herb_paint)
		elif source.emission_enabled:
			_add_sparks(node, i, asset)
		elif paints.has(paint):
			node.set_surface_override_material(i, original.get_surface_override_material(paints[paint]))
	# 月辉矿脉自带接触阴影。其余摆件使用随物件缩放的椭圆，两者按同一逻辑像素网格着色。
	if not is_instance_valid(_tray) and not asset.begins_with("mine_"):
		if not _shadow:
			_shadow = QuadMesh.new()
			_shadow.orientation = PlaneMesh.FACE_Y
			_shadow.size = Vector2.ONE
			var mat := ShaderMaterial.new()
			mat.shader = preload("res://shaders/event_decor_shadow.gdshader")
			_shadow.material = mat
		var shade := MeshInstance3D.new()
		shade.mesh = _shadow
		var extent := node.get_aabb().size
		shade.scale = Vector3(extent.x, 1, extent.z) * 1.22
		node.add_child(shade)
	return node


func _light_kind(asset: String, paint: String) -> LightKind:
	# 萤蓝菇的斑点和符文共用 Verdigris，整株要使用相同的微光。
	if asset == "23_glowcaps" or paint in ["Gill", "Firefly"]: return LightKind.MUSHROOM
	if paint in ["Lantern", "Lamplight", "Firelight"]: return LightKind.FLAME
	return LightKind.RUNE


func _add_sparks(node: MeshInstance3D, surface: int, asset: String) -> void:
	if not _lights.has(node.mesh): _lights[node.mesh] = {}
	if not _lights[node.mesh].has(surface):
		var points: PackedVector3Array = node.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		var source := node.mesh.surface_get_material(surface) as StandardMaterial3D
		var kind := _light_kind(asset, source.resource_name)
		var mine := asset.begins_with("mine_") or Data.asset_folder(asset) == "twisted_vein"
		var tint := Color("23efff") if source.emission.b > source.emission.r else Color("ffbc43")
		var builder := SurfaceTool.new()
		builder.begin(Mesh.PRIMITIVE_TRIANGLES)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/event_decor_sparks.gdshader")
		builder.set_material(mat)
		for j in SPARK_COUNT:
			var point := points[int((j + 0.5) * points.size() / SPARK_COUNT)]
			for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
				builder.set_color(tint)
				builder.set_uv(corner)
				builder.set_uv2(Vector2(float(j) / SPARK_COUNT, fmod(j * 0.618, 1.0)))
				builder.add_vertex(point + Vector3(corner.x, corner.y, 0) * 0.0001)
		# 标准材质保留源色与反射；新补的场景灯负责底漆，时段只门控自发光。
		var light := source.duplicate() as StandardMaterial3D
		_lights[node.mesh][surface] = {
			"particles": builder.commit(), "light": light,
			"energy": source.emission_energy_multiplier, "kind": kind,
			"role": (&"mine_lamp" if kind == LightKind.FLAME else &"mine_ore") if mine else &"ambient_magic",
			"offset": (asset.hash() % 1000) * TAU / 1000.0
		}
	var entry: Dictionary = _lights[node.mesh][surface]
	node.set_surface_override_material(surface, entry.light)
	var sparks := MeshInstance3D.new()
	sparks.name = "GlowSparks"
	sparks.set_meta("emission_surface", surface)
	sparks.mesh = entry.particles
	sparks.extra_cull_margin = 1.2
	node.add_child(sparks, true)


func _update_lights() -> void:
	for surfaces: Dictionary in _active_lights.values():
		for entry: Dictionary in surfaces.values():
			var gate := 1.0
			if is_instance_valid(_tray) and _tray.lighting: gate = _tray.lighting.emission_weight(entry.role)
			var energy := _emission_pulse(entry)
			entry.light.emission_energy_multiplier = entry.energy * energy * gate
			entry.particles.surface_get_material(0).set_shader_parameter("strength", gate)


func _emission_pulse(entry: Dictionary) -> float:
	var offset: float = entry.offset
	var phase := TAU * _light_time / BREATH_SECONDS
	var pulse := 0.5 + 0.5 * cos(phase + offset)
	match entry.kind:
		LightKind.FLAME:
			var sway := sin(phase * 2.5 + offset) * 0.65 + sin(phase * 4.6 + offset) * 0.35
			var flicker := 0.5 + 0.24 * sway + 0.17 * sin(phase * 6.6 + offset) + 0.09 * cos(phase * 10.2 - offset)
			entry.particles.surface_get_material(0).set_shader_parameter("sway", sway)
			return lerpf(0.88, 1.14, flicker)
		LightKind.MUSHROOM:
			return 0.70 + 0.02 * cos(phase * 0.5 + offset)
	return lerpf(0.54, 1.20, pulse)


func _process(delta: float) -> void:
	# 用木框计算收板位置；移至收藏区上方时，前景视口仍可能有几行透明边留在屏内。
	if not is_visible_in_tree() or (_tray and not _tray.get_global_rect().intersects(get_viewport_rect())): return
	_light_time = fmod(_light_time + delta, BREATH_SECONDS * 10.0) # 所有频率在此处连续循环
	_spark_time += delta
	if _spark_time >= SPARK_FRAME:
		_spark_time = fmod(_spark_time, SPARK_FRAME)
		_update_lights()
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func show_layout(layout: Dictionary, scope := "") -> void:
	for node in instances:
		# 同帧连续切换模板时，等渲染器处理完材质更新再释放旧实例。
		node.hide()
		node.queue_free()
	instances.clear()
	original.visible = layout.is_empty()
	var props: Array = layout.get("props", [])
	# 按实际抽中的池识别地图。森林关卡回退到全局月辉时保留原木槽。
	_woodland = not props.is_empty() and scope.trim_prefix(Data.DETAIL).get_slice("/", 1) == ShortMazeRunState.FOREST and not _paints.is_empty()
	if _woodland and not _leaf_paint:
		_leaf_paint = _paints[0].duplicate()
		_leaf_paint.set_shader_parameter("grove_foliage", true)
		_paints.append(_leaf_paint)
		_herb_paint = _leaf_paint.duplicate()
		_herb_paint.set_shader_parameter("grove_herb", true)
		_paints.append(_herb_paint)
	for mat in _paints: mat.set_shader_parameter("grove_enabled", _woodland)
	for item: Dictionary in props:
		var node := make_instance(item.asset)
		$TableView/Mine.add_child(node)
		instances.append(node)
	# 事件牌翻面后整张说明纸留白。自定义空摆放、隐藏摆件和全局池不挂地图背景。
	var map_id := scope.get_slice("/",1) if not scope.begins_with(Data.DETAIL) else ""
	if not props.any(func(prop: Dictionary) -> bool: return not prop.hidden): map_id = ""
	if is_instance_valid(_tray) and _tray.lighting and Relief.MAPS.has(map_id):
		if not _relief:
			_relief = Relief.new()
			viewport.add_child(_relief)
			_relief.bind(_tray.lighting,"Valley")
		_relief.position = floor_point(INNER.size * .5) - Vector3.UP * .018
		_relief.select_map(map_id)
	elif _relief:
		_relief.select_map("")
	place_all(props)


func floor_point(point: Vector2) -> Vector3:
	# 内框坐标确定地面交点。抬高摆件时只改世界 Y，脚下的 XZ 不变。
	var pixel := (INNER.position + point - position) * Vector2(viewport.size) / size
	var origin := camera.project_ray_origin(pixel)
	var ray := camera.project_ray_normal(pixel)
	return origin - ray * (origin.y / ray.y)


func place_all(props: Array) -> void:
	_layout_props = props
	_active_lights.clear()
	for i in props.size():
		var item: Dictionary = props[i]
		var node := instances[i]
		node.visible = not item.hidden
		if not node.visible: continue
		node.position = floor_point(Vector2(item.x,item.y)) + Vector3.UP * float(item.height) * 0.01
		node.rotation_degrees = Vector3(item.pitch,item.yaw,item.roll)
		node.scale = Vector3.ONE * float(item.scale) * 0.01
		if _lights.has(node.mesh): _active_lights[node.mesh] = _lights[node.mesh]
	if is_instance_valid(_tray):
		_tray.project_props([original] if original.visible else instances, self, props if _woodland else [])
	_sync_processing()
	_sync_light()
	if _has_inlay(): _update_weather()
	_update_lights()
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

