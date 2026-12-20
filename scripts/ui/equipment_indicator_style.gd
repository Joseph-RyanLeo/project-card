class_name EquipmentIndicatorStyle
extends RefCounted

## 以真实物品的品级取列、有效阵营取行。场上、拖动与快照引用同一格。
const FINISHES = preload("res://assets/props/indicators/equipment/finishes.json")
const MATERIAL_NAMES := ["石", "铜", "银", "金", "钻"] # CardData.Rarity 的原始顺序

const TEXTURES := {
	CardData.EquipmentType.MELEE_WEAPON: preload("res://assets/props/indicators/equipment/sword.png"),
	CardData.EquipmentType.RANGED_WEAPON: preload("res://assets/props/indicators/equipment/bow.png"),
	CardData.EquipmentType.ACCESSORY: preload("res://assets/props/indicators/equipment/ring.png"),
	CardData.EquipmentType.ARMOR: preload("res://assets/props/indicators/equipment/armor.png"),
	CardData.EquipmentType.CONSUMABLE: preload("res://assets/props/indicators/equipment/potion.png"),
	CardData.EquipmentType.FOCUS: preload("res://assets/props/indicators/equipment/orb.png"),
}
# 仅取原圆片的透明轮廓判定落点。模型俯角、武器伸出部分与高光不改变吸附边界。
const PLACEMENT_MASK: Texture2D = preload("res://assets/props/indicators/equipment/placement_mask.tres")
const DISPLAY_SIZE := Vector2(30.0, 30.0) # 卡面、拖动与命中框共用的逻辑尺寸
const TEXTURE_SIZE := DISPLAY_SIZE * 4.0 # 正交图以四倍分辨率保存，允许检视和缩放
const GUTTER := Vector2(4, 4) # 每边的透明留白，隔离缩小时的相邻图格
const INDICATOR_Z_INDEX := 450 # 高于最多三张堆叠卡，叠加目标虚影层后仍低于鼠标携带实体
const SHADOW_OFFSET := Vector2(1.0, 2.0) # 指示物静止贴在卡面时，右下阴影贴近图标的偏移
const LIFTED_SHADOW_OFFSET := Vector2(3.0, 4.0) # 指示物被悬停或拖起时，阴影拉远形成离开卡面的高度感
const SHADOW_COLOR := Color(0.0, 0.0, 0.0, 0.38) # 指示物立体阴影的透明度


static var _textures_by_name: Dictionary = _index_atlases()
static var _regions: Dictionary = {}
static var _materials: Array[Material] = []
static var _bases: Array[Material] = []


static func _index_atlases() -> Dictionary:
	var result := {}
	for type: int in TEXTURES:
		var atlas := TEXTURES[type] as Texture2D
		result[atlas.resource_path.get_file().get_basename()] = type
	return result


static func get_texture(card_data: CardData) -> Texture2D:
	if card_data == null:
		return null
	return _get_region(card_data.equipment_type, card_data.rarity, card_data.get_effective_faction())


static func get_preview_texture(stem: String, rarity: int, faction: int) -> Texture2D:
	return _get_region(_textures_by_name.get(stem, -1), rarity, faction)


static func _get_region(type: int, rarity: int, faction: int) -> Texture2D:
	var key := Vector3i(type, rarity, faction)
	if _regions.has(key):
		return _regions[key]
	if not TEXTURES.has(type) or rarity < 0 or rarity >= MATERIAL_NAMES.size() or faction < 0 or faction >= CardFaction.DISPLAY_NAMES.size():
		return null
	var token := AtlasTexture.new()
	token.atlas = TEXTURES[type]
	var step := TEXTURE_SIZE + GUTTER * 2.0
	token.region = Rect2(GUTTER + Vector2(rarity, faction) * step, TEXTURE_SIZE)
	token.filter_clip = true
	_regions[key] = token
	return token


static func apply_model(model: Node3D, rarity: int, faction: int) -> void:
	# 只在首次查看三维模型时创建五种主体和六种底座。覆写留在实例上，避免并排时串色。
	if _materials.is_empty():
		for finish: Dictionary in FINISHES.data.materials:
			var body := ShaderMaterial.new()
			body.shader = preload("res://shaders/equipment_finish.gdshader")
			body.resource_name = finish.name
			body.set_shader_parameter("tint", Color(finish.color))
			body.set_shader_parameter("metallic", finish.metallic)
			body.set_shader_parameter("roughness", finish.roughness)
			body.set_shader_parameter("diamond", finish.name == "Diamond")
			_materials.append(body)
		for colour: String in FINISHES.data.bases:
			var disc := StandardMaterial3D.new()
			disc.resource_name = "FactionBase"
			disc.albedo_color = Color(colour)
			disc.vertex_color_use_as_albedo = true
			disc.roughness = 0.49 # 圆片只有轻微的塑料反光
			disc.metallic_specular = 0.05 # 让阵营色在顶灯下保持饱和
			_bases.append(disc)
	assert(rarity >= 0 and rarity < _materials.size() and faction >= 0 and faction < _bases.size())
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			match part.mesh.surface_get_material(i).resource_name:
				"EquipmentBody": part.set_surface_override_material(i, _materials[rarity])
				"FactionBase": part.set_surface_override_material(i, _bases[faction])


static func bind_visual(visual: TextureRect, shadow: TextureRect, card_data: CardData) -> void:
	# 只给装备小图加背光网点。投影单独使用同一格的透明度，不继承主体材质。
	visual.texture = get_texture(card_data)
	visual.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	visual.material = preload("res://shaders/indicator_light.tres")
	shadow.texture = visual.texture
	shadow.texture_filter = visual.texture_filter


static func create_shadow(size: Vector2, lifted: bool = false) -> TextureRect:
	var shadow := TextureRect.new()
	shadow.name = "IndicatorShadow"
	shadow.material = preload("res://shaders/pixel_shadow.tres")
	shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shadow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow.size = size
	shadow.position = LIFTED_SHADOW_OFFSET if lifted else SHADOW_OFFSET
	shadow.modulate = SHADOW_COLOR
	shadow.show_behind_parent = true
	shadow.z_index = -1
	return shadow


static func create_visual(card_data: CardData, lifted: bool = false) -> TextureRect:
	var visual := TextureRect.new()
	visual.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	visual.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visual.size = DISPLAY_SIZE
	visual.custom_minimum_size = DISPLAY_SIZE
	visual.z_index = 0 if lifted else INDICATOR_Z_INDEX
	var shadow := create_shadow(DISPLAY_SIZE, lifted)
	bind_visual(visual, shadow, card_data)
	visual.add_child(shadow)
	return visual
