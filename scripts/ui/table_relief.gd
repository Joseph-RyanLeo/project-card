extends MeshInstance3D

## 每张图一个模型，事件山谷、箱沿和胜利箱底座共享配色。只有材质参数按灯光更新。
const MAPS := {
	"spirit_stained_forest": preload("res://assets/props/table_relief/spirit_stained_forest.glb"),
	"twisted_vein": preload("res://assets/props/table_relief/twisted_vein.glb"),
	"styx_tomb": preload("res://assets/props/table_relief/styx_tomb.glb"),
	"bone_tribe": preload("res://assets/props/table_relief/bone_tribe.glb"),
}
const PAINT = preload("res://shaders/table_relief.gdshader")
var _light: Control
var _section: String
var _current := ""
var _paints: Array[ShaderMaterial] = []


func bind(source: Control, section: String) -> void:
	_light = source
	_section = section
	name = section + "Relief"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for luminous: bool in [false,true]:
		var paint := ShaderMaterial.new()
		paint.shader = PAINT
		paint.set_shader_parameter("lantern", luminous)
		paint.set_shader_parameter("frame", section in ["Case", "Dais"])
		_paints.append(paint)
	_light.light_updated.connect(_shade)
	if section == "Case":
		_light.map_changed.connect(select_map)
		select_map(_light.map_id)


static func section_mesh(id: String, section: String) -> Mesh:
	if not MAPS.has(id): return null
	var source: Node3D = MAPS[id].instantiate()
	var part: Mesh = source.get_node(section).mesh
	source.free()
	return part


func select_map(id: String) -> void:
	if _current == id: return
	_current = id
	set_relief_mesh(section_mesh(id, _section))


func set_relief_mesh(surface: Mesh) -> void:
	mesh = surface
	if not mesh: return
	for i in mesh.get_surface_count():
		var beacon := mesh.surface_get_material(i).resource_name == "Beacon"
		set_surface_override_material(i, _paints[int(beacon)])
	_shade()


func _shade() -> void:
	if not mesh or not _light.is_node_ready(): return
	var night: float = _light.emission_weight(&"mine_lamp") if _current == "twisted_vein" else 1.0
	for paint: ShaderMaterial in _paints:
		paint.set_shader_parameter("daylight",_light.sun_tint)
		paint.set_shader_parameter("ambient",_light.sky_tint)
		paint.set_shader_parameter("direction",_light.sun.basis.z)
		paint.set_shader_parameter("light_power",night)
		paint.set_shader_parameter("tomb",_current == "styx_tomb")
