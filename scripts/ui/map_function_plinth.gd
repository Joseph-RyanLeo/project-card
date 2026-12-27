extends "res://scripts/ui/table_piece.gd"

## 功能区的完整实体底座挂在真实桌面上；原2D控件继续负责原生尺寸和命中。
const Dressing = preload("res://scripts/ui/map_drawer_dressing.gd")
var hero := false
var _map_id := "twisted_vein"


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var world := find_parent("WorldContent")
	if world == null or not world.has_node("WoodWorld/Table"): return
	var lighting: Node = world.get_node("WoodWorld")
	_map_id = String(lighting.get("map_id"))
	lighting.connect("map_changed", _map_changed)
	# 空场景只作为 TablePiece 的挂点，原反投影、显示同步和释放仍由父类处理。
	asset = PackedScene.new()
	var mount := Node3D.new()
	asset.pack(mount)
	mount.free()
	elevation = 0.32 if hero else 0.26 # 高于四张地图的地形，避免矿石地表切掉圆盘和左槽底
	surface = 0.08 # 功能底座图面对齐的米制高度，浮雕略高于图面
	super._ready()


func _mount() -> void:
	super._mount()
	Dressing.apply_function_area(_model, _map_id, size, surface, hero)
	if hero:
		var source := preload("res://assets/props/iaon_dais/iaon_dais.glb").instantiate()
		var dais := preload("res://scripts/ui/table_relief.gd").new()
		_model.get_node(Dressing.FUNCTION_DRESSING_NAME).add_child(dais)
		dais.bind(_world.get_node("WoodWorld"), "Dais")
		dais.set_relief_mesh(source.get_node("Dais").mesh)
		source.free()
		dais.scale.z = 1.0 / Dressing.CAMERA_COS
		dais.position.y = surface - 0.12 # 柱座顶部与两枚哨位的命中面共面


func _map_changed(map_id: String) -> void:
	if map_id == _map_id: return
	_map_id = map_id
	_mount()
	_last_center = Vector2.INF
	_sync()
