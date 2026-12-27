extends "res://scripts/ui/map_drawer.gd"

## 随木抽屉一起进出箱体。所有资源都使用桌面现有的灯、相机、深度和刷新节奏。
const Cluster := preload("res://scripts/ui/resource_cluster.gd")
const LIP := 0.08 # 蜂窝槽底到木板上沿的高度差（米）
const RESOURCE_LIGHT := 1 << 3 # 前三层由战场、事件、商店占用，第四层只标记接受补光的棋子
var _pieces: Node3D
var _edges: BackBufferCopy
var _slide_mask: Control


func _is_resource_drawer() -> bool:
	return true


func _ready() -> void:
	super._ready()
	if not _table:
		# 独立预览也沿用 TablePiece 生成的唯一视口。换用正向模型以免把资源一并镜像。
		var preview := get_child(0) as TextureRect
		preview.flip_h = false
		preview.texture_filter = TEXTURE_FILTER_LINEAR
		_table = preview.get_node("Table")
		_table.size = Vector2i(size) * 2
		_table.msaa_3d = Viewport.MSAA_4X
		_model = _table.get_child(-1)
		_mount()
		return
	# 共享桌面只有一个深度缓冲。只复制本抽屉，按拼块外缘在火星和 UI 下方消除斜边锯齿。
	_slide_mask = find_parent("*DrawerClip") as Control
	_edges = BackBufferCopy.new()
	_edges.copy_mode = BackBufferCopy.COPY_MODE_RECT
	_edges.rect = Rect2(Vector2.ZERO, size)
	_edges.z_index = -1
	var aa := ShaderMaterial.new()
	aa.shader = preload("res://shaders/resource_edge_aa.gdshader")
	_edges.material = aa
	_edges.draw.connect(_draw_edges)
	_table.add_child(_edges)


func _sync() -> void:
	super._sync()
	if not _edges: return
	# 进出箱体时由原 3D 深度负责遮挡，防止滤到箱盖上的其他摆件。
	# 桌面开启多重采样时直接使用几何边缘，不再叠加斜边混色。
	var shown := _table.msaa_3d == Viewport.MSAA_DISABLED and _model.visible \
		and _pieces.get_child_count() > 1 and not (_slide_mask and _slide_mask.clip_contents)
	if _edges.visible != shown:
		_edges.visible = shown
		_table.render_target_update_mode = SubViewport.UPDATE_ONCE
	if not _edges.visible: return
	_edges.scale = Vector2(_table.size) / _world.size
	_edges.position = (_last_center - size * 0.5) * _edges.scale


func _draw_edges() -> void:
	for model: Node3D in _pieces.get_children():
		if not model.visible or not model.has_meta("shape"): continue
		var shape: Array[Vector2i] = model.get_meta("shape")
		var origin := size * 0.5 + Vector2(model.position.x, model.position.z) * Cluster.Base.PIXELS_PER_METER
		var pose := Transform2D(0.0, origin - Cluster.Base.bounds(shape).get_center())
		_edges.draw_colored_polygon(pose * Cluster.Base.outline(shape), Color.WHITE)


func _exit_tree() -> void:
	if is_instance_valid(_edges): _edges.queue_free()
	super._exit_tree()


func _mount() -> void:
	if _pieces:
		_model.remove_child(_pieces)
	else:
		_pieces = Node3D.new()
		_pieces.name = "ResourcePieces"
		# 夜间木框和石堆容易连成一片。整个抽屉共用一盏不投影的中性补光，不改变模型材质。
		var fill := OmniLight3D.new()
		fill.light_cull_mask = RESOURCE_LIGHT
		fill.position = Vector3(-0.27, 0.95, 0.32)
		fill.light_energy = 0.18 # 保留火把色温，同时让暗部可读
		fill.omni_range = 2.5 # 覆盖本抽屉的十九个槽位
		fill.omni_attenuation = 0.8
		_pieces.add_child(fill)
	super._mount()
	_model.add_child(_pieces)
	var camera := _table.get_node("Camera") as Camera3D
	# 模型以槽底对位。沿相机光线把整块抬到木框上沿，补偿俯视造成的纵深压缩。
	var ray := camera.basis.z
	_pieces.position = Vector3.UP * surface + ray * (LIP / ray.y)
	_pieces.scale.z = 1.0 / ray.y


func place(model: Node3D, center: Vector2) -> void:
	var attached := model.get_parent() != null
	if not attached:
		Cluster.prepare_miniature(model)
		for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			part.layers |= RESOURCE_LIGHT
		_pieces.add_child(model)
	var offset := (center - size * 0.5) / Cluster.Base.PIXELS_PER_METER
	var target := Vector3(offset.x, 0.0, offset.y)
	if attached and model.visible and model.position == target and _mirrored == flip_h: return
	model.show()
	model.position = target
	redraw()


func redraw() -> void:
	if _mirrored != flip_h: _mount()
	if _edges: _edges.queue_redraw()
	_table.render_target_update_mode = SubViewport.UPDATE_ONCE
