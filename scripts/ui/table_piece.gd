extends TextureRect

## 2D 节点只保留交互布局和镜像方向。模型按接触面高度反投影到同一张桌上。
@export var asset: PackedScene # 对应的 Blender 模型
@export var right_asset: PackedScene # 右侧抽屉烘焙镜像，保留正向法线
@export var elevation: float # 模型底面离地高度，单位米
@export var surface: float # 用来对齐图标的局部表面高度，单位米
@export var edge_cut := 0.0 # 木框切角的设计像素，零表示不描边
var _model: Node3D
var _table: SubViewport
var _world: Control
var _last_center := Vector2.INF
var _mirrored := false


func _ready() -> void:
	_world = find_parent("WorldContent") as Control
	if not _world or not _world.has_node("WoodWorld/Table"):
		# 独立法术调光预览不在战场内。
		var preview := preload("res://scenes/ui/TableLayer.tscn").instantiate() as TextureRect
		preview.size = size
		preview.flip_h = flip_h and not right_asset
		add_child(preview)
		var viewport := preview.get_node("Table") as SubViewport
		viewport.size = Vector2i(size)
		var camera := viewport.get_node("Camera") as Camera3D
		camera.size = size.x / 100.0
		camera.position.y += surface - 0.17
		viewport.add_child((right_asset if flip_h and right_asset else asset).instantiate())
		return
	_table = _world.get_node("WoodWorld/Table")
	_mount()
	_world.get_node("WoodWorld").style_table_model(_model)
	_sync()
	RenderingServer.frame_pre_draw.connect(_sync)


func _mount() -> void:
	if is_instance_valid(_model):
		_table.remove_child(_model)
		_model.queue_free()
	_mirrored = flip_h
	_model = (right_asset if flip_h and right_asset else asset).instantiate()
	_model.name = name
	_table.add_child(_model, true)
	if edge_cut > 0:
		for part: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
			if part.name not in [&"Base", &"Lid", &"Drawer"]: continue
			outline_part(part, edge_cut)
	if modulate != Color.WHITE:
		for part: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
			for index in part.mesh.get_surface_count():
				var mat := part.get_active_material(index) as StandardMaterial3D
				if mat and mat.resource_name.begins_with("Felt"):
					var cloth := mat.duplicate() as StandardMaterial3D
					cloth.disable_receive_shadows = true # 大面积平布不采样阴影贴图，边缘靠模型顶点色压暗
					cloth.metallic_specular = 0.0 # 布面保持哑光，避免移动光源扫出高光带
					cloth.albedo_color = modulate.darkened(0.20) # 补偿受光后的布面亮度
					part.set_surface_override_material(index, cloth)


static func outline_part(part: MeshInstance3D, edge_cut: float) -> void:
	var outline := ShaderMaterial.new()
	outline.shader = preload("res://shaders/table_edge.gdshader")
	outline.set_shader_parameter("center", part.get_aabb().get_center())
	outline.set_shader_parameter("half_extent", part.get_aabb().size * 0.5)
	outline.set_shader_parameter("corner", edge_cut)
	part.material_overlay = outline


func turn_to(angle: float) -> void:
	_model.rotation.y = angle
	_table.render_target_update_mode = SubViewport.UPDATE_ONCE


func _sync() -> void:
	var shown := is_visible_in_tree()
	if shown != _model.visible:
		_model.visible = shown
		_table.render_target_update_mode = SubViewport.UPDATE_ONCE
	if not shown: return
	var center := global_position - _world.global_position + size * 0.5
	if center == _last_center and _mirrored == flip_h: return
	_last_center = center
	if _mirrored != flip_h:
		_mount()
		_world.get_node("WoodWorld").style_table_model(_model)
	var camera := _table.get_camera_3d()
	var pixel := center * Vector2(_table.size) / _world.size
	var ray := camera.project_ray_normal(pixel)
	var origin := camera.project_ray_origin(pixel)
	var point := origin + ray * ((elevation + surface - origin.y) / ray.y)
	_model.position = Vector3(point.x, elevation, point.z)
	_table.render_target_update_mode = SubViewport.UPDATE_ONCE


func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_sync):
		RenderingServer.frame_pre_draw.disconnect(_sync)
	if is_instance_valid(_model):
		_model.queue_free()
