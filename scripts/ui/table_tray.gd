extends TextureRect

## 独立正交取景让托盘可以盖住像素卡牌，游戏内与 WoodWorld 共用灯光和三维世界。
const EVENT = preload("res://assets/ui/battle_kit/event_tray.glb")
const SHOP = preload("res://assets/ui/battle_kit/shop_tray.glb")
const SERVICE = preload("res://assets/ui/battle_kit/service_tray.glb")
const LAYER = preload("res://scenes/ui/TableLayer.tscn")
const FLOOR := 0.17 # 托盘内底相对底部的米数
const HEIGHT := 0.28 # 木框顶面
const BASE := 1.94 # 战场牌垫上方
var lighting: Control
var _model: Node3D
var _asset: PackedScene
var _root := Node3D.new()
const DECK_HEIGHT := 0.96 # 双向木牌高 1.811 米，按森林布景中的 53% 缩放
static var _shop_warmed := false
var _casters: Array[MeshInstance3D] = []
var _layer := 2 # 战场为第 1 层，事件与商店分别用第 2、3 层
@onready var viewport: SubViewport = $Table
@onready var camera: Camera3D = $Table/Camera


func setup(light_source: Control, shop: bool) -> void:
	_asset = SHOP if shop else EVENT
	lighting = light_source
	if lighting:
		material.set_shader_parameter("tray", not shop)
		var offset := Vector2(lighting.CENTER.x - size.x * 0.5, 0.0)
		material.set_shader_parameter("board_offset", offset)
		# 托盘覆盖了桌面的火星，只续画落在板内的部分，保持在卡牌和文字下方。
		clip_contents = true
		var sparks := Node2D.new()
		add_child(sparks)
		sparks.draw.connect(lighting.draw_embers.bind(sparks, offset))
		lighting.light_updated.connect(sparks.queue_redraw)
		$Table/Window.free()
		$Table.own_world_3d = false
		$Table.world_3d = lighting.table.find_world_3d()
		$Table/Camera.environment = lighting.table.get_camera_3d().environment
		lighting.light_updated.connect(refresh)
		if shop: _layer = 4


func _ready() -> void:
	viewport.size = Vector2i(size) * 2
	camera.size = size.x / 100.0
	camera.far = 13.0 # 收紧正交深度，保留浅槽投影
	camera.cull_mask = _layer
	if not lighting: $Table/Window.layers = _layer
	viewport.add_child(_root)
	_root.position = Vector3(0, BASE, -4.15)
	camera.position = _root.position + Vector3(0, HEIGHT, 0) + camera.basis.z * 10.0 + camera.basis.y * -0.025
	visibility_changed.connect(_sync_visibility)
	_sync_visibility()
	_mount()
	if lighting and _asset == SHOP and not _shop_warmed and DisplayServer.get_name() != "headless":
		_shop_warmed = true
		# 托盘有独立的相机和可见层。进局时离屏绘制一次，避免在进店时首次编译网格材质。
		if not _root.visible:
			_root.visible = true
			refresh()
			RenderingServer.frame_post_draw.connect(_sync_visibility, CONNECT_ONE_SHOT)


func _sync_visibility() -> void:
	_root.visible = is_visible_in_tree()
	refresh()


func refresh() -> void:
	if not _root.visible: return
	if lighting:
		material.set_shader_parameter("night", lighting._fire)
		if _asset == EVENT: material.set_shader_parameter("sun_x", lighting.sun.basis.z.x)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func serve(enabled: bool) -> void:
	var next := SERVICE if enabled else SHOP
	if _asset == next: return
	_asset = next
	_mount()


func _mount() -> void:
	if _model: _model.free()
	_model = _asset.instantiate()
	_root.add_child(_model)
	for part: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		part.layers = _layer
		# 托盘自身不写入阴影图，避免平整槽底的自阴影被量化成杂点。
		if lighting and _asset == EVENT: part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# 只有槽底需要接收摆件投影，斜光下平整的框顶和布面避免自阴影条纹。
		for index in part.mesh.get_surface_count():
			var paint := part.get_active_material(index) as StandardMaterial3D
			if not paint: continue
			if paint.resource_name.begins_with("Carved"):
				if not lighting or _asset != EVENT: continue
				var lamp: OmniLight3D = lighting.torches[0]
				var floor_paint := ShaderMaterial.new()
				floor_paint.shader = preload("res://shaders/tray_shadow.gdshader")
				floor_paint.set_shader_parameter("wood", paint.albedo_color)
				floor_paint.set_shader_parameter("torch_height", lamp.global_position.y)
				floor_paint.set_shader_parameter("torch_range", lamp.omni_range)
				floor_paint.set_shader_parameter("torch_decay", lamp.omni_attenuation)
				part.set_surface_override_material(index, floor_paint)
			else:
				var matte := paint.duplicate() as StandardMaterial3D
				matte.disable_receive_shadows = true
				matte.metallic_specular = 0.0
				part.set_surface_override_material(index, matte)
		if part.name == &"Tray":
			preload("res://scripts/ui/table_piece.gd").outline_part(part, 7.0)
	refresh()


func _at_height(pos: Vector2, height: float) -> Vector3:
	var ray := camera.project_ray_normal(Vector2.ZERO)
	var start := camera.project_ray_origin(pos * Vector2(viewport.size) / size)
	return start + ray * ((_root.position.y + FLOOR + height - start.y) / ray.y)


func mount_deck(face: Rect2) -> Node3D:
	var stack := Node3D.new()
	stack.name = "CardStack"
	_root.add_child(stack)
	stack.global_position = _at_height(face.get_center(), DECK_HEIGHT) - Vector3.UP * DECK_HEIGHT
	var extent := _at_height(face.end, 0.0) - _at_height(face.position, 0.0)
	# 牌背原图的底色和下沿暗色，纸层保持像素牌的配色，同时参与投影。
	var papers: Array[StandardMaterial3D] = []
	for tint in [Color("824d3a"), Color("5f3424")]:
		var paper := StandardMaterial3D.new()
		paper.roughness = 1.0 # 纸边接收桌面光照，保留两种纸色
		paper.metallic_specular = 0.0
		paper.albedo_color = tint
		papers.append(paper)
	const LAYERS := 9 # 保留现有牌堆的分层和总厚度
	for i in LAYERS:
		var slab := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(extent.x - 0.02, DECK_HEIGHT / LAYERS, extent.z - 0.02)
		box.material = papers[(i + 1) % 2]
		slab.mesh = box
		slab.layers = _layer
		slab.position.y = box.size.y * (i + 0.5)
		stack.add_child(slab)
	var footprint := Rect2(face.position + Vector2.DOWN * DECK_HEIGHT * 100.0 * camera.basis.y.y, face.size)
	stack.visibility_changed.connect(func():
		material.set_shader_parameter("deck_rect", Vector4(footprint.get_center().x, footprint.get_center().y,
			footprint.size.x * 0.5, footprint.size.y * 0.5) if stack.is_visible_in_tree() else Vector4.ZERO)
		refresh())
	stack.visibility_changed.emit()
	return stack


func project_props(nodes: Array, props: Array) -> void:
	# 编辑器按相机深度强制排序。投影使用落在真实槽底的同一份网格，不能沿用排序深度。
	while _casters.size() > nodes.size():
		_casters.pop_back().free()
	var origins := PackedVector2Array()
	for i in nodes.size():
		var source: MeshInstance3D = nodes[i]
		if i == _casters.size():
			var caster := MeshInstance3D.new()
			caster.layers = _layer
			caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			_root.add_child(caster)
			_casters.append(caster)
		var shadow := _casters[i]
		if shadow.mesh != source.mesh:
			shadow.mesh = source.mesh
			for surface in source.mesh.get_surface_count():
				var contact := source.mesh.surface_get_material(surface).resource_name == "Ground contact"
				shadow.set_surface_override_material(surface, source.get_surface_override_material(surface) if contact else null)
		shadow.visible = source.visible
		shadow.basis = source.basis
		var pos := Vector2(451, 174)
		var height := 0.0
		if not props.is_empty():
			var item: Dictionary = props[i]
			pos = Vector2(39, 48) + Vector2(item.x, item.y)
			height = item.height * 0.01
		shadow.global_position = _at_height(pos, 0.0) + Vector3.UP * height
		if shadow.visible: origins.append(pos)
	material.set_shader_parameter("origin_count", origins.size())
	if not origins.is_empty():
		origins.resize(preload("res://scripts/data/event_decor.gd").MAX_PROPS)
		material.set_shader_parameter("origins", origins)
	refresh()
