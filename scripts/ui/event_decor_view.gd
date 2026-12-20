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
var _tray: Tray
var _meshes := {}
var _mine_positions := {}
var _shadow: QuadMesh
var _glass: ShaderMaterial
var _lights := {}
var _active_lights := {}
enum LightKind { RUNE, FLAME, MUSHROOM }
var _light_time := 0.0
const BREATH_SECONDS := 3.2 # 亮到暗再回到亮的秒数
const SPARK_COUNT := 5 # 每个发光面仅保留少量独立飘动的粒子
var _spark_time := 0.0
const SPARK_FRAME := 1.0 / 15.0 # 只在可见的发光布景中刷新粒子


func bind_tray(tray: Tray) -> void:
	# 排序后的前景独立取景，避免夜间阴影遮掉摆件。投影网格仍在托盘的真实位置。
	_tray = tray


func _ready() -> void:
	set_process(false)
	if _tray and _tray.lighting:
		for surface in range(4):
			original.set_surface_override_material(surface, original.get_surface_override_material(surface).duplicate())
		# 已由槽底接收投影，关闭矿脉网格自带的接触阴影。
		original.get_surface_override_material(0).set_shader_parameter("projected", true)
		_tray.lighting.light_updated.connect(_sync_light)
		visibility_changed.connect(_sync_visibility)
		_sync_visibility()


func _sync_visibility() -> void:
	$TableView/Mine.visible = is_visible_in_tree()
	if is_visible_in_tree(): _sync_light()


func _sync_light() -> void:
	if not is_instance_valid(_tray) or not is_visible_in_tree(): return
	var world := _tray.lighting
	var sky: Environment = _tray.camera.environment
	var sun: DirectionalLight3D = world.sun
	var tint := sky.ambient_light_color
	var key := camera.basis.inverse() * sun.basis.z
	var sunlight := Vector3(sun.light_color.r, sun.light_color.g, sun.light_color.b) * sun.light_energy
	var ambient := Vector3(tint.r, tint.g, tint.b) * sky.ambient_light_energy
	var torch_tint: Color = world.torches[0].light_color.srgb_to_linear()
	var fire := Vector2(world.torches[0].light_energy, world.torches[1].light_energy)
	for surface in range(1, 4):
		var mat := original.get_surface_override_material(surface) as ShaderMaterial
		mat.set_shader_parameter("sun_dir", key)
		mat.set_shader_parameter("sun_tint", sunlight)
		mat.set_shader_parameter("sky_tint", ambient)
		mat.set_shader_parameter("lamps", world.LAMP_PIXELS)
		mat.set_shader_parameter("torch_energy", fire)
		mat.set_shader_parameter("torch_tint", Vector3(torch_tint.r, torch_tint.g, torch_tint.b))
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _exit_tree() -> void:
	if is_instance_valid(_tray) and _tray.is_node_ready(): _tray.project_props([], [])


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
		var paint := node.mesh.surface_get_material(i).resource_name
		if paint == "Clear glass":
			if not _glass:
				_glass = ShaderMaterial.new()
				_glass.shader = preload("res://shaders/event_decor_glass.gdshader")
			node.set_surface_override_material(i, _glass)
		elif paints.has(paint):
			node.set_surface_override_material(i, original.get_surface_override_material(paints[paint]))
		elif (node.mesh.surface_get_material(i) as StandardMaterial3D).emission_enabled:
			_add_sparks(node, i, asset)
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
		# 保留源材质的发光颜色和能量，副本只供当前视口内的同款摆件共享。
		_lights[node.mesh][surface] = {
			"particles": builder.commit(), "light": source.duplicate(),
			"energy": source.emission_energy_multiplier, "kind": _light_kind(asset, source.resource_name),
			"offset": (asset.hash() % 1000) * TAU / 1000.0
		}
	var entry: Dictionary = _lights[node.mesh][surface]
	node.set_surface_override_material(surface, entry.light)
	var sparks := MeshInstance3D.new()
	sparks.name = "GlowSparks"
	sparks.mesh = entry.particles
	sparks.extra_cull_margin = 1.2
	node.add_child(sparks, true)


func _update_lights() -> void:
	for surfaces: Dictionary in _active_lights.values():
		for entry: Dictionary in surfaces.values():
			var offset: float = entry.offset
			var phase := TAU * _light_time / BREATH_SECONDS
			var pulse := 0.5 + 0.5 * cos(phase + offset)
			var energy := lerpf(0.54, 1.20, pulse)
			match entry.kind:
				LightKind.FLAME:
					# 叠加不同频率的起伏，火苗左右偏移，灯芯始终明亮。
					var sway := sin(phase * 2.5 + offset) * 0.65 + sin(phase * 4.6 + offset) * 0.35
					var flicker := 0.5 + 0.24 * sway + 0.17 * sin(phase * 6.6 + offset) + 0.09 * cos(phase * 10.2 - offset)
					energy = lerpf(0.88, 1.14, flicker)
					entry.particles.surface_get_material(0).set_shader_parameter("sway", sway)
				LightKind.MUSHROOM:
					var slow := cos(phase * 0.5 + offset)
					energy = 0.70 + 0.02 * slow # 菌盖和斑点共用微光，保持原呼吸幅度
			entry.light.emission_energy_multiplier = entry.energy * energy


func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	_light_time = fmod(_light_time + delta, BREATH_SECONDS * 10.0) # 所有频率在此处连续循环
	_spark_time += delta
	if _spark_time >= SPARK_FRAME:
		_spark_time = fmod(_spark_time, SPARK_FRAME)
		_update_lights()
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func show_layout(layout: Dictionary) -> void:
	for node in instances:
		# 同帧连续切换模板时，等渲染器处理完材质更新再释放旧实例。
		node.hide()
		node.queue_free()
	instances.clear()
	original.visible = layout.is_empty()
	var props: Array = layout.get("props", [])
	for item: Dictionary in props:
		var node := make_instance(item.asset)
		$TableView/Mine.add_child(node)
		instances.append(node)
	place_all(props)


func place_all(props: Array) -> void:
	# 正交镜头沿视线移动不改变投影。按数组从前景往后分配互不相交的深度，
	# 保留每件模型内部的深度测试，旋转、缩放和高度不会反转层级。
	_active_lights.clear()
	var depth := 2.0
	for i in range(props.size()-1,-1,-1):
		var item: Dictionary = props[i]
		var node := instances[i]
		node.visible = not item.hidden
		if not node.visible: continue
		var pixel := (INNER.position + Vector2(item.x,item.y) - position) * Vector2(viewport.size) / size
		var origin := camera.project_ray_origin(pixel) + Vector3.UP * float(item.height) * 0.01
		node.rotation_degrees = Vector3(item.pitch,item.yaw,item.roll)
		node.scale = Vector3.ONE * float(item.scale) * 0.01
		if _lights.has(node.mesh): _active_lights[node.mesh] = _lights[node.mesh]
		var bounds := node.get_aabb()
		var radius := bounds.size.length() * node.scale.x * 0.5
		var center := origin + node.basis * bounds.get_center()
		var distance := camera.basis.z.dot(camera.position - center)
		node.position = origin + camera.basis.z * (distance - depth - radius)
		depth += radius * 2.0 + 0.02
	if is_instance_valid(_tray):
		_tray.project_props([original] if original.visible else instances, props)
	set_process(not _active_lights.is_empty())
	_update_lights()
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

