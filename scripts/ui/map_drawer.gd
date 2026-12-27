extends "res://scripts/ui/table_piece.gd"

## 复用抽屉原挂点与反投影，本体由专用地图几何替换；资源棋子由子类迁回。
const Body = preload("res://scripts/ui/map_drawer_body.gd")
var _map_id := "twisted_vein"
var _lighting: Node


func _ready() -> void:
	var world := find_parent("WorldContent")
	var lighting: Node = world.get_node_or_null("WoodWorld") if world != null else null
	if lighting != null and lighting.has_signal("map_changed"):
		_lighting = lighting
		_map_id = String(lighting.get("map_id"))
		lighting.connect("map_changed", _map_changed)
		lighting.connect("atmosphere_updated", _sync_surface_atmosphere)
	super._ready()
	if _table == null:
		# 独立法术调光预览沿用原预览相机，不新建第二层。
		var preview := get_child(0) as TextureRect
		var viewport := preview.get_node("Table") as SubViewport
		Body.apply(viewport.get_child(-1), _map_id, size, surface, flip_h, _is_resource_drawer())
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _is_resource_drawer() -> bool:
	return false


func _mount() -> void:
	super._mount()
	Body.apply(_model, _map_id, size, surface, flip_h, _is_resource_drawer())
	_sync_surface_atmosphere()


func _sync_surface_atmosphere() -> void:
	if not is_instance_valid(_lighting) or not is_instance_valid(_model): return
	var phase := float(_lighting.get("_phase"))
	var night := 1.0 - smoothstep(0.03, 0.88, absf(fposmod(phase,4.0)-3.0))
	Body.set_atmosphere(_model, float(String(_lighting.get("weather")) in ["rain","seep","blood_rain"]),
		night, float(_lighting.get("atmosphere_seconds")), _lighting.emission_weight(&"mine_ore"))


func _map_changed(map_id: String) -> void:
	if _map_id == map_id: return
	_map_id = map_id
	if not is_instance_valid(_table): return
	_mount()
	_world.get_node("WoodWorld").style_table_model(_model)
	_last_center = Vector2.INF
	_sync()
