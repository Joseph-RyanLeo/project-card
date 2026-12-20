class_name ResourceCluster
extends RefCounted

## 展厅、抽屉和鼠标拖影都从同一张卡的形状和实例号装配。模型原点在包围盒底面中心。
const PAINT := preload("res://shaders/resource_paint.tres")
const Layout := preload("res://scripts/data/resource_hex_layout.gd")
const Base := preload("res://scripts/ui/resource_cluster_base.gd")
const DIRECTORY := "res://assets/props/indicators/resource/"
const KINDS := [&"crystal", &"gold", &"plant", &"chest", &"bones", &"ham", &"wood", &"stone", &"mushroom"]
const DEFAULTS := [&"crystal", &"plant", &"chest", &"ham"] # 对应 CardData.ResourceType 的矿物、植物、遗物和食物
const Sculpt := preload("res://scripts/ui/resource_sculpt.gd")
static var _paints := {} # 同一涂装、取样倍率只创建一份材质，避免按格复制
static var _scenes: Dictionary[StringName, PackedScene] = {}


static func kind_for(card_id: StringName, resource_type: int) -> StringName:
	match card_id:
		&"rainbow_gold_ore": return &"gold"
		&"stone_of_greed": return &"stone"
		&"styx_bones": return &"bones"
		&"forest_roadblock_stump": return &"wood"
	return DEFAULTS[resource_type] if resource_type >= 0 and resource_type < DEFAULTS.size() else &"crystal"


static func _model(kind: StringName) -> Node3D:
	if not _scenes.has(kind):
		var path := DIRECTORY + String(kind) + ".glb"
		if not ResourceLoader.exists(path): return null
		var scene := load(path) as PackedScene
		if not scene: return null
		_scenes[kind] = scene
	return _scenes[kind].instantiate() as Node3D


static func build(kind: StringName, shape: Array[Vector2i], instance_id: StringName) -> Node3D:
	if not KINDS.has(kind) or not Layout.is_connected_shape(shape): return null
	var model := _model(kind)
	if not model: return null
	var rng := RandomNumberGenerator.new()
	rng.seed = (String(kind) + "/" + String(instance_id)).hash()
	var parts := model.get_node("Motif") as Node3D
	if shape.size() == 1:
		var single := Node3D.new()
		single.name = "Peak"
		single.rotation.y = rng.randf_range(-0.32, 0.32)
		single.scale = Vector3.ONE * rng.randf_range(0.963, 1.025)
		var originals := parts.get_children()
		parts.add_child(single)
		for part: MeshInstance3D in originals:
			part.owner = null
			part.reparent(single, false)
	else:
		var base := model.get_node("Base") as MeshInstance3D
		base.mesh = Base.build(shape, base.get_active_material(0))
		for part in parts.get_children(): part.free()
		if not Sculpt.new(shape, rng).mount(parts, kind):
			model.free()
			return null
	return model


# 底座和主体一起接收落影。沿用原网格的分面、涂装和高光参数，不改基础 GLB。
static func prepare_miniature(model: Node3D, sample_scale := 0.0) -> void:
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface in part.mesh.get_surface_count():
			var original := part.mesh.surface_get_material(surface) as StandardMaterial3D
			if not original: continue
			var finish := Vector3(original.roughness, original.metallic_specular, original.metallic)
			var key := Vector4(finish.x, finish.y, finish.z, sample_scale)
			if not _paints.has(key):
				var paint := PAINT.duplicate() as ShaderMaterial
				paint.set_shader_parameter("finish", finish)
				paint.set_shader_parameter("sample_scale", sample_scale)
				_paints[key] = paint
			part.set_surface_override_material(surface, _paints[key])


# 拖拽和服务幽灵按需拍一次完整拼图。快照随携带结束释放，静止的棋盘不分配额外视口。
static func snapshot(model: Node3D, shape: Array[Vector2i], moving := true) -> TextureRect:
	var layer := preload("res://scenes/ui/TableLayer.tscn").instantiate() as TextureRect
	layer.name = "ResourceSnapshot"
	layer.size = Base.bounds(shape).size
	layer.material = null # 快照已经包含三维背光网点，无需重复经过桌面暗部调色。
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var viewport := layer.get_node("Table") as SubViewport
	viewport.size = Vector2i(layer.size) * 2 # 最高输出每格 70×64，逻辑尺寸和抓取位置不变
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	var camera := viewport.get_node("Camera") as Camera3D
	camera.size = layer.size.x / Base.PIXELS_PER_METER
	camera.position = camera.basis.z * 3.0
	var key := viewport.get_node("Window") as DirectionalLight3D
	key.rotation_degrees = Vector3(-54, 32, 0)
	key.light_energy = 0.96
	key.directional_shadow_max_distance = 5.0
	prepare_miniature(model)
	model.position = Vector3.ZERO
	model.scale.z = 1.0 / camera.basis.z.y
	viewport.add_child(model)
	if moving: layer.ready.connect(_present_drag.bind(layer), CONNECT_ONE_SHOT)
	return layer


# 拖动时沿用逻辑画布上的抓取点和渐变。高清窗口直接绘制同一张快照，跳过 720p 中转。
static func _present_drag(layer: TextureRect) -> void:
	var host := layer.get_viewport().get_parent() as SubViewportContainer
	if host: host.add_child(DragOutput.new(layer))


class DragOutput extends TextureRect:
	var source: TextureRect

	func _init(layer: TextureRect) -> void:
		source = layer
		name = "ResourceDragOutput"
		mouse_filter = MOUSE_FILTER_IGNORE
		expand_mode = EXPAND_IGNORE_SIZE
		texture_filter = TEXTURE_FILTER_LINEAR
		texture = source.texture
		size = source.size
		source.tree_exiting.connect(queue_free)
		RenderingServer.frame_pre_draw.connect(_sync)

	func _sync() -> void:
		if not is_instance_valid(source) or not source.is_inside_tree():
			hide()
			return
		var high_resolution := (get_parent() as SubViewportContainer).scale.x > 1.0 and source.can_process()
		source.self_modulate.a = 0.0 if high_resolution else 1.0
		visible = high_resolution and source.is_visible_in_tree()
		if not visible: return
		var pose := source.get_global_transform_with_canvas()
		position = pose.origin
		scale = pose.get_scale()
		rotation = pose.get_rotation()
		modulate = source.modulate
