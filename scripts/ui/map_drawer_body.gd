extends RefCounted

## 完整替换抽屉可见本体；原模型根节点、反投影、资源棋子与2D槽位仍由原抽屉管理。
const SURFACE := preload("res://shaders/map_drawer_surface.gdshader")
const DECOR := preload("res://scripts/data/event_decor.gd")
const MAPS := preload("res://scripts/ui/table_lighting.gd").MAP_IDS
const NAME := "AtmosphereDrawerBody"
const PPM := 100.0 # 与原GLB、资源拼块共用的每米设计像素数
const CAMERA_COS := 0.984807753 # WoodWorld相机离垂直方向十度，Z向保持原生投影尺寸
const HEX := [Vector2(-9, -16), Vector2(9, -16), Vector2(18, 0), Vector2(9, 16), Vector2(-9, 16), Vector2(-18, 0)]
# 每套前两件落在法术槽下沿，后两件落在蜂窝的两个对角。使用场景原模型与涂装。
const INSETS := {
	"spirit_stained_forest": ["22_toadstools", "24_daisies", "46_spotted_caps", "29_berries"],
	"twisted_vein": ["vein_cart", "vein_azure", "vein_azure", "vein_ore_keg"],
	"styx_tomb": ["tomb_frost_bones", "tomb_lilies", "tomb_frost_lily", "tomb_rose_skull"],
	"bone_tribe": ["tribe_ribcage", "tribe_war_drum", "tribe_bone_pile", "tribe_war_horn"],
}


static func apply(model: Node3D, map_id: String, size: Vector2, surface: float, mirrored: bool, resource: bool) -> void:
	var previous := model.get_node_or_null(NAME)
	if previous != null:
		model.remove_child(previous)
		previous.queue_free()
	# 旧GLB只作为原挂点，不允许原木板、槽底和把手遮住新本体。
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.hide()
	var kind := maxi(0, MAPS.find(map_id))
	var materials: Array[Material] = []
	for role: int in 4:
		var paint := ShaderMaterial.new()
		paint.shader = SURFACE
		paint.set_shader_parameter("map_kind", kind)
		paint.set_shader_parameter("surface_kind", role)
		materials.append(paint)
	var accent := [Color("7c9953"), Color("677eaa"), Color("537b68"), Color("dac292")][kind] as Color
	materials.append(_paint(accent, 0.45 if kind == 1 else 0.0))
	materials.append(_paint([Color("79502d"), Color("8c6036"), Color("574630"), Color("65371f")][kind]))
	materials.append(_paint([Color("326d3b"), Color("52a7bb"), Color("972e41"), Color("a33224")][kind]))
	var tools: Array[SurfaceTool] = []
	var counts: Array[int] = []
	for material: Material in materials:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(material)
		tools.append(tool)
		counts.append(0)
	var state := {"size": size, "mirrored": mirrored, "tools": tools, "counts": counts}
	_prism(state, 0, _outline(size, kind), 0.0, surface - 0.045)
	if resource:
		_resource_board(state, kind, surface)
	else:
		_spell_board(state, kind, surface, mirrored)
	_rim(state, kind, surface)
	_handle(state, kind, surface)
	var combined := ArrayMesh.new()
	for index: int in tools.size():
		if counts[index] > 0: tools[index].commit(combined)
	var body := MeshInstance3D.new()
	body.name = NAME
	body.mesh = combined
	body.set_meta("map_id", MAPS[kind])
	body.set_meta("native_size", size)
	body.set_meta("well_count", 19 if resource else 3)
	body.set_meta("source_body_replaced", true)
	model.add_child(body)
	var props: Array = INSETS[MAPS[kind]]
	var crystals: Array[StandardMaterial3D] = []
	if resource:
		_inset(body, state, props[2], Vector2(43, 32), 32, -11, surface, crystals)
		_inset(body, state, props[3], Vector2(161, 169), 26, 9, surface, crystals)
	elif not mirrored:
		# 对手的三条槽直达底端；只有玩家侧在哨位左右留有台面。
		_inset(body, state, props[0], Vector2(49, 285), 43, -12, surface, crystals)
		_inset(body, state, props[1], Vector2(154, 284), 36, 15, surface, crystals)
	model.set_meta("drawer_crystals", crystals)
	model.set_meta("map_id", MAPS[kind])
	model.set_meta("table_map_styled", true) # 自有材质已完整接光，阻止公共家具表面再次盖上来。
	model.set_meta("drawer_materials", materials.slice(0, 4))


static func _inset(body: MeshInstance3D, state: Dictionary, asset: String, pixel: Vector2, span: float, yaw: float, surface: float, crystals: Array[StandardMaterial3D]) -> void:
	var source: PackedScene = load("res://assets/props/%s/%s/%s.glb" % [DECOR.asset_folder(asset), asset, asset])
	var miniature := source.instantiate() as Node3D
	var part := miniature.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var bounds := part.get_aabb()
	miniature.position = _world(state, Vector3(pixel.x, surface - 0.036, pixel.y))
	miniature.scale = Vector3.ONE * span / (PPM * maxf(bounds.size.x, bounds.size.z))
	miniature.rotation_degrees.y = -yaw if state.mirrored else yaw
	body.add_child(miniature)
	# 矿晶单独复制发光材质，白天关灯不会改变同资产在事件板上的材质。
	if asset.begins_with("vein_"):
		for i in part.mesh.get_surface_count():
			var source_mat := part.get_active_material(i) as StandardMaterial3D
			if not source_mat or not source_mat.emission_enabled: continue
			var crystal := source_mat.duplicate() as StandardMaterial3D
			crystal.emission_energy_multiplier = 0.0
			part.set_surface_override_material(i, crystal)
			crystals.append(crystal)


static func set_atmosphere(model: Node3D, wetness: float, night: float, seconds: float, mineral_light: float) -> void:
	for crystal: StandardMaterial3D in model.get_meta("drawer_crystals", []):
		crystal.emission_energy_multiplier = mineral_light
	for paint: ShaderMaterial in model.get_meta("drawer_materials", []):
		paint.set_shader_parameter("wetness", wetness)
		paint.set_shader_parameter("night_amount", night)
		paint.set_shader_parameter("seconds", seconds)


static func _outline(size: Vector2, kind: int) -> PackedVector2Array:
	var w := size.x
	var h := size.y
	if kind == 0:
		return PackedVector2Array([Vector2(22, 6), Vector2(57, 2), Vector2(85, 8), Vector2(116, 3), Vector2(148, 8), Vector2(w-16, 3), Vector2(w-3, 15), Vector2(w-7, h*0.29), Vector2(w-1, h*0.48), Vector2(w-7, h*0.72), Vector2(w-2, h-32), Vector2(w-15, h-14), Vector2(w*0.66, h-18), Vector2(w*0.45, h-12), Vector2(53, h-18), Vector2(18, h-13), Vector2(12, h-31), Vector2(18, h*0.65), Vector2(11, h*0.48), Vector2(17, h*0.29), Vector2(12, 28)])
	if kind == 1:
		return PackedVector2Array([Vector2(24, 3), Vector2(w-18, 3), Vector2(w-3, 18), Vector2(w-3, h*0.33), Vector2(w-9, h*0.33+8), Vector2(w-3, h*0.66), Vector2(w-3, h-28), Vector2(w-19, h-13), Vector2(25, h-13), Vector2(13, h-25), Vector2(13, h*0.69), Vector2(18, h*0.69-6), Vector2(13, h*0.32), Vector2(13, 14)])
	if kind == 2:
		return PackedVector2Array([Vector2(20, 3), Vector2(w-9, 3), Vector2(w-9, 12), Vector2(w-2, 12), Vector2(w-2, h-31), Vector2(w-12, h-31), Vector2(w-12, h-15), Vector2(18, h-15), Vector2(18, h-22), Vector2(12, h-22), Vector2(12, 16), Vector2(20, 16)])
	return PackedVector2Array([Vector2(21, 6), Vector2(46, 3), Vector2(70, 9), Vector2(99, 3), Vector2(126, 9), Vector2(w-20, 2), Vector2(w-3, 15), Vector2(w-7, h*0.28), Vector2(w-1, h*0.48), Vector2(w-9, h*0.7), Vector2(w-1, h-32), Vector2(w-20, h-12), Vector2(w*0.62, h-18), Vector2(w*0.42, h-11), Vector2(25, h-14), Vector2(11, h-30), Vector2(18, h*0.75), Vector2(12, h*0.5), Vector2(19, h*0.24), Vector2(12, 23)])


static func _resource_board(state: Dictionary, kind: int, surface: float) -> void:
	var mirrored: bool = state.mirrored
	# 原轴向十九格的几何中心。左侧烘焙镜像多补一像素，准确对齐LAYOUT_ORIGIN=26/30。
	for q: int in 5:
		for row: int in 5 - absi(q - 2):
			var center := Vector2(47 + (1 if mirrored else 0) + 27*q, 68 + 32*(row + maxi(q-2, 0)) - 16*q)
			var outer := PackedVector2Array()
			var inner := PackedVector2Array()
			for corner: Vector2 in HEX:
				outer.append(center + corner)
				inner.append(center + corner * 0.86)
			_ring(state, 0, 2, outer, inner, surface + 0.078, surface + 0.002)
			_poly(state, 1, inner, surface + 0.002)
			if kind == 2 and q == 1 and row == 1:
				_petal(state,center+Vector2(4,3),surface+0.005)
	# 蜂窝外是本地岩土承托面；不是原木底板上摆十九枚小点缀。
	if kind == 0:
		_tube(state, 5, [Vector2(24, 32), Vector2(20, 69), Vector2(25, 116), Vector2(20, 162), Vector2(48, 183), Vector2(103, 187), Vector2(155, 183)], surface + 0.066, 5.5)
		_leaves(state, Vector2(179, 32), surface + 0.055, 0.78)
		_leaves(state, Vector2(181, 178), surface + 0.055, 0.85)
	elif kind == 1:
		for x: float in [20.0, 181.0]:
			_box(state, 4, Rect2(x, 27, 3.3, 151), surface + 0.025, 0.10)
		for y: int in [37, 171]: _prism(state, 5, _cut(Rect2(16, y, 13, 7), 1.5), surface + 0.018, surface + 0.09)
	elif kind == 2:
		for x: float in [18.0, 177.0]:
			for y: int in range(26, 178, 27): _prism(state, 4 if y % 2 == 0 else 0, _cut(Rect2(x, y, 10, 24), 2), surface+0.035, surface+0.12)
		_bone_chain(state,Vector2(33,183),65,surface+0.08)
	else:
		_tube(state, 4, [Vector2(25, 35), Vector2(22, 82), Vector2(27, 122), Vector2(23, 166)], surface + 0.08, 4.1)
		_tube(state, 4, [Vector2(179, 35), Vector2(184, 80), Vector2(180, 128), Vector2(183, 169)], surface + 0.08, 4.1)
		for x: int in range(48, 171, 22): _box(state, 6, Rect2(x, 180, 9, 4), surface + 0.06, 0.055)


static func _spell_board(state: Dictionary, kind: int, surface: float, mirrored: bool) -> void:
	var bottom := 302.0 if mirrored else 254.0
	for column: int in 3:
		var rect := Rect2(17+58*column, 60, 51, bottom-60)
		var outside := _cut(rect.grow(2.8), 7.0 if kind == 0 else 4.0)
		var inside := _cut(rect, 6.0 if kind == 0 else 3.0)
		_ring(state, 0, 2, outside, inside, surface + 0.078, surface + 0.003)
		_poly(state, 1, inside, surface + 0.003)
		# 分类牌原生46×46座与原素材相合，牌面继续由原控件显示。
		var header := Rect2(19+58*column, 7, 46, 46)
		_ring(state, 0, 2, _cut(header.grow(2), 6), _cut(header, 5), surface + 0.078, surface)
		_poly(state, 1, _cut(header, 5), surface)
		if kind == 0:
			_tube(state, 5, [Vector2(rect.position.x-2, 62), Vector2(rect.position.x-3, 111), Vector2(rect.position.x, 167), Vector2(rect.position.x-3, bottom-4)], surface + 0.084, 2.7)
			_grass(state, Vector2(rect.end.x, bottom-7), surface + 0.08, 2)
		elif kind == 1:
			for x: float in [rect.position.x-1.5, rect.end.x+1.5]: _box(state, 4, Rect2(x-1.7, 61, 3.4, bottom-63), surface + 0.06, 0.09)
			for y: int in [int(bottom)-13]: _prism(state, 5, _cut(Rect2(rect.position.x+4,y,43,8),1.8),surface+0.006,surface+0.075)
		elif kind == 2:
			for y: int in range(64, int(bottom)-15, 64):
				_box(state, 4 if y % 3 == 1 else 0, Rect2(rect.position.x-3.0, y, 3.2, 58), surface+0.08, 0.035)
				_box(state, 0, Rect2(rect.end.x, y+3, 3.1, 58), surface+0.08, 0.03)
			if column==2: _petal(state,Vector2(rect.position.x+23,176),surface+0.006)
		else:
			for x: float in [rect.position.x+2, rect.end.x-3]:
				for y: int in range(69, int(bottom)-5, 16): _box(state, 4, Rect2(x, y, 1.6, 6), surface+0.007, 0.008)
	if not mirrored:
		# 原底部哨位保持78,259的44×49空位，宽置物台沿两侧形成整体，而非盖住哨位。
		if kind == 0:
			_tube(state, 5, [Vector2(22, 303), Vector2(50, 307), Vector2(94, 311), Vector2(143, 307), Vector2(178, 302)], surface+0.08, 5.0)
			_leaves(state,Vector2(40,280),surface+0.03,1.1)
			_leaves(state,Vector2(164,294),surface+0.03,0.95)
		elif kind == 1:
			_box(state, 4, Rect2(24, 308, 151, 4), surface+0.035, 0.075)
		elif kind == 2:
			_bone_chain(state,Vector2(26,310),146,surface+0.08)
			_petal(state,Vector2(164,287),surface+0.008)
		else:
			_tube(state, 4, [Vector2(28, 307), Vector2(68, 309)], surface+0.08, 4.1)
			_tube(state, 4, [Vector2(135, 309), Vector2(176, 305)], surface+0.08, 4.1)
	elif kind == 0:
		_leaves(state,Vector2(183,205),surface+0.04,0.75)
		_leaves(state,Vector2(185,290),surface+0.04,0.7)


static func _rim(state: Dictionary, kind: int, surface: float) -> void:
	var size: Vector2 = state.size
	var h := size.y
	# 外沿只占原抽屉边框；大块岩石和连续木梁给出微缩布景的主轮廓，槽位中央保持空净。
	if kind == 0:
		_tube(state, 5, [Vector2(18, 19), Vector2(15, h*0.34), Vector2(18, h*0.67), Vector2(22, h-24)], surface+0.065, 6.6)
		_tube(state, 5, [Vector2(size.x-9, 20), Vector2(size.x-12, h*0.36), Vector2(size.x-8, h*0.71), Vector2(size.x-16, h-24)], surface+0.075, 7.2)
		for point: Vector2 in [Vector2(size.x-12, 30),Vector2(17,h*0.56),Vector2(size.x-14,h-31)]:
			_leaf_crown(state, point, surface+0.09, 0.62)
	elif kind == 1:
		for side: int in 2:
			var x := 13.0 if side == 0 else size.x-14.0
			for row: int in 4:
				var y := 12.0+float(row)*(h-29.0)/4.0
				var rect := Rect2(x-4.0,y,15.0,(h-29.0)/4.0-3.0)
				_prism(state,0,_rock_outline(rect,row+side),surface-0.012,surface+0.19+float(row%2)*0.045)
		# 真正连贯的矿架木梁，金属包角只落在两端。
		for x: float in [22.0,size.x-15.0]:
			_prism(state,5,_cut(Rect2(x-2.5,57,5.0,h-82),1.0),surface+0.035,surface+0.115)
			for y: float in [61.0,h-30.0]: _prism(state,4,_cut(Rect2(x-3.8,y,7.6,5),1.4),surface+0.10,surface+0.13)
	elif kind == 2:
		for side: int in 2:
			var x := 15.0 if side == 0 else size.x-10.0
			for row: int in 4:
				var y := 12.0+float(row)*(h-30.0)/4.0
				_prism(state,0,_rock_outline(Rect2(x-5,y,12,(h-30.0)/4.0-2),row+side),surface-0.008,surface+0.18)
			# 两座尖角墓石，避免重复的小砖拼成锯齿边。
			for y: float in [29.0,h-37.0]:
				_spire(state,Vector2(x,y),surface+0.16,5.5,0.30)
	else:
		for side: int in 2:
			var x := 17.0 if side == 0 else size.x-10.0
			for row: int in 4:
				var y := 13.0+float(row)*(h-29.0)/4.0
				_prism(state,0,_rock_outline(Rect2(x-5,y,13,(h-29.0)/4.0-3),row+side),surface-0.01,surface+0.18)
			_tube(state,5,[Vector2(x,30),Vector2(x,h-32)],surface+0.13,4.0)
			for y: float in [42.0,h-47.0]:
				_prism(state,6,_cut(Rect2(x-5,y-5,10,10),1.5),surface+0.14,surface+0.17)
				_spire(state,Vector2(x,y+12),surface+0.15,3.2,0.09,4)


static func _spire(state: Dictionary, point: Vector2, height: float, radius: float, rise: float, material: int = 0) -> void:
	for face: int in 5:
		var a := point+Vector2.from_angle(TAU*float(face)/5.0)*radius
		var b := point+Vector2.from_angle(TAU*float(face+1)/5.0)*radius
		_tri(state,material,[Vector3(a.x,height,a.y),Vector3(b.x,height,b.y),Vector3(point.x-1.4,height+rise,point.y-1.4)],true)


static func _rock_outline(rect: Rect2, seed: int) -> PackedVector2Array:
	var a := rect.position
	var b := rect.end
	var shift := float(seed%3)*0.8
	return PackedVector2Array([Vector2(a.x+3,a.y+1),Vector2(b.x-4,a.y),Vector2(b.x,a.y+6+shift),Vector2(b.x-1,b.y-8),Vector2(b.x-4,b.y),Vector2(a.x+2,b.y-2),Vector2(a.x,b.y-10-shift),Vector2(a.x+1,a.y+7)])


static func _leaf_crown(state: Dictionary, point: Vector2, height: float, scale: float) -> void:
	# 三团八面厚叶盖住藤根接头，不把叶子做成纸片。
	for i: int in 3:
		var at := point+Vector2(float(i-1)*8.0,float(i%2)*7.0)*scale
		var material := 6 if i==1 else 4
		for side: int in 8:
			var angle_a := TAU*float(side)/8.0
			var angle_b := TAU*float(side+1)/8.0
			var a := at+Vector2(cos(angle_a)*8.5,sin(angle_a)*7.5)*scale
			var b := at+Vector2(cos(angle_b)*8.5,sin(angle_b)*7.5)*scale
			var aa := at.lerp(a,0.66)
			var bb := at.lerp(b,0.66)
			_quad(state,material,Vector3(a.x,height,a.y),Vector3(b.x,height,b.y),Vector3(bb.x,height+0.065,bb.y),Vector3(aa.x,height+0.065,aa.y),true)
			_tri(state,material,[Vector3(aa.x,height+0.065,aa.y),Vector3(bb.x,height+0.065,bb.y),Vector3(at.x,height+0.10,at.y)],true)


static func _handle(state: Dictionary, kind: int, surface: float) -> void:
	var y: float = (state.size as Vector2).y * 0.5 - 5
	var height := surface * 0.46
	if kind == 0:
		_tube(state, 3, [Vector2(17,y-23),Vector2(7,y-26),Vector2(3,y-13),Vector2(3,y+13),Vector2(8,y+26),Vector2(17,y+22)], height, 4.3)
	elif kind == 1:
		for rect: Rect2 in [Rect2(2,y-27,15,8),Rect2(2,y+19,15,8),Rect2(1,y-19,6,38)]: _box(state, 3, rect, height-0.06, 0.13)
		for yy: float in [y-23,y+23]: _box(state, 4, Rect2(9,yy-2,4,4), height+0.07, 0.035)
	elif kind == 2:
		_tube(state, 3, [Vector2(17,y-25),Vector2(6,y-24),Vector2(3,y-12),Vector2(3,y+12),Vector2(8,y+25),Vector2(17,y+24)], height, 3.8)
		for yy: float in [y-26,y+25]: _box(state, 4, Rect2(7,yy-4,11,8), height-0.04, 0.11)
	else:
		_tube(state, 3, [Vector2(17,y-24),Vector2(5,y-25),Vector2(1,y-10),Vector2(4,y+14),Vector2(9,y+26),Vector2(17,y+23)], height, 4.6)
		for yy: float in [y-21,y+20]: _box(state, 6, Rect2(5,yy-3,11,6), height+0.035, 0.025)


static func _paint(color: Color, metal: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.91
	material.metallic = metal
	return material


static func _cut(rect: Rect2, cut: float) -> PackedVector2Array:
	var a := rect.position
	var b := rect.end
	return PackedVector2Array([a+Vector2(cut,0),Vector2(b.x-cut,a.y),Vector2(b.x,a.y+cut),Vector2(b.x,b.y-cut),b-Vector2(cut,0),Vector2(a.x+cut,b.y),Vector2(a.x,b.y-cut),a+Vector2(0,cut)])


static func _world(state: Dictionary, vertex: Vector3) -> Vector3:
	var size: Vector2 = state.size
	var x := size.x-vertex.x if state.mirrored else vertex.x
	return Vector3((x-size.x*0.5)/PPM, vertex.y, (vertex.z-size.y*0.5)/(PPM*CAMERA_COS))


static func _tri(state: Dictionary, kind: int, vertices: Array[Vector3], up: bool = false) -> void:
	var order: Array[int] = [0, 1, 2]
	if state.mirrored: order.reverse()
	var a := _world(state,vertices[order[0]])
	var b := _world(state,vertices[order[1]])
	var c := _world(state,vertices[order[2]])
	var normal := (c-a).cross(b-a).normalized()
	if up and normal.y < 0:
		order.reverse()
		normal = -normal
	var tool: SurfaceTool = state.tools[kind]
	tool.set_normal(normal)
	for index: int in order:
		tool.set_uv(Vector2(vertices[index].x,vertices[index].z)/PPM)
		var rect: Rect2 = state.get("slot_rect",Rect2(Vector2.ZERO,state.size))
		tool.set_uv2((Vector2(vertices[index].x,vertices[index].z)-rect.position)/PPM)
		tool.set_color(Color(rect.size.x/512.0,rect.size.y/512.0,0.0,1.0))
		tool.add_vertex(_world(state,vertices[index]))
	state.counts[kind] += 3


static func _quad(state: Dictionary, kind: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3, up: bool = false) -> void:
	_tri(state,kind,[a,b,c],up)
	_tri(state,kind,[a,c,d],up)


static func _poly(state: Dictionary, kind: int, points: PackedVector2Array, height: float) -> void:
	var old_rect: Rect2 = state.get("slot_rect",Rect2(Vector2.ZERO,state.size))
	if kind == 1:
		var bounds := Rect2(points[0],Vector2.ZERO)
		for point: Vector2 in points: bounds=bounds.expand(point)
		state.slot_rect=bounds
	var indices := Geometry2D.triangulate_polygon(points)
	for index: int in range(0,indices.size(),3):
		var vertices: Array[Vector3] = []
		for i: int in 3:
			var point := points[indices[index+i]]
			vertices.append(Vector3(point.x,height,point.y))
		_tri(state,kind,vertices,true)
	state.slot_rect=old_rect


static func _prism(state: Dictionary, kind: int, points: PackedVector2Array, bottom: float, top: float) -> void:
	# 真几何倒角接收桌面斜光；薄板/针脚保持原面，厚岩块不再只有垂直盒边。
	var center := Vector2.ZERO
	var bounds := Rect2(points[0],Vector2.ZERO)
	for point: Vector2 in points:
		center += point
		bounds=bounds.expand(point)
	center /= float(points.size())
	var bevel := minf(1.65,minf(bounds.size.x,bounds.size.y)*0.18)
	var rise := minf(0.028,maxf(0.0,top-bottom)*0.28)
	var top_points := PackedVector2Array()
	for point: Vector2 in points: top_points.append(point.move_toward(center,bevel))
	_poly(state,kind,top_points,top)
	for i: int in points.size():
		var j := (i+1)%points.size()
		var a := points[i]
		var b := points[j]
		var ta := top_points[i]
		var tb := top_points[j]
		_quad(state,kind,Vector3(a.x,bottom,a.y),Vector3(b.x,bottom,b.y),Vector3(b.x,top-rise,b.y),Vector3(a.x,top-rise,a.y))
		_quad(state,kind,Vector3(a.x,top-rise,a.y),Vector3(b.x,top-rise,b.y),Vector3(tb.x,top,tb.y),Vector3(ta.x,top,ta.y),true)


static func _box(state: Dictionary, kind: int, rect: Rect2, bottom: float, height: float) -> void:
	_prism(state,kind,PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)]),bottom,bottom+height)


static func _ring(state: Dictionary, top_kind: int, wall_kind: int, outer: PackedVector2Array, inner: PackedVector2Array, height: float, floor: float) -> void:
	for i: int in outer.size():
		var j := (i+1)%outer.size()
		# 槽内壁上部真实磨出斜肩，去掉原先悬浮的细亮描边。
		var lip_a := inner[i].lerp(outer[i],0.42)
		var lip_b := inner[j].lerp(outer[j],0.42)
		_quad(state,top_kind,Vector3(outer[i].x,height,outer[i].y),Vector3(outer[j].x,height,outer[j].y),Vector3(lip_b.x,height,lip_b.y),Vector3(lip_a.x,height,lip_a.y),true)
		_quad(state,top_kind,Vector3(lip_a.x,height,lip_a.y),Vector3(lip_b.x,height,lip_b.y),Vector3(inner[j].x,height-0.027,inner[j].y),Vector3(inner[i].x,height-0.027,inner[i].y),true)
		_quad(state,wall_kind,Vector3(inner[j].x,floor,inner[j].y),Vector3(inner[i].x,floor,inner[i].y),Vector3(inner[i].x,height-0.027,inner[i].y),Vector3(inner[j].x,height-0.027,inner[j].y))


static func _tube(state: Dictionary, kind: int, path: Array[Vector2], height: float, radius: float) -> void:
	for segment: int in path.size()-1:
		var a := path[segment]
		var b := path[segment+1]
		var side := (b-a).normalized().orthogonal()
		for ring: int in 8:
			var aa := TAU*float(ring)/8.0
			var bb := TAU*float(ring+1)/8.0
			var pa := a+side*cos(aa)*radius
			var pb := b+side*cos(aa)*radius
			var pc := b+side*cos(bb)*radius
			var pd := a+side*cos(bb)*radius
			_quad(state,kind,Vector3(pa.x,height+sin(aa)*radius/PPM,pa.y),Vector3(pb.x,height+sin(aa)*radius/PPM,pb.y),Vector3(pc.x,height+sin(bb)*radius/PPM,pc.y),Vector3(pd.x,height+sin(bb)*radius/PPM,pd.y))


static func _grass(state: Dictionary, point: Vector2, height: float, count: int) -> void:
	for i: int in count:
		var x := float(i)*2.8-float(count)*1.4
		var base := point+Vector2(x,0)
		_tri(state,4,[Vector3(base.x-1.6,height,base.y+3),Vector3(base.x+2.2,height,base.y+2),Vector3(base.x+sin(float(i)*2.0)*3,height+0.05,base.y-9-float(i%2)*5)],true)


static func _leaves(state: Dictionary, point: Vector2, height: float, scale: float) -> void:
	for i: int in 7:
		var angle := -2.9+float(i)*0.83
		var length := (14.0+float(i%3)*4.0)*scale
		var end := point+Vector2(cos(angle),sin(angle))*length
		var side := (end-point).orthogonal().normalized()*3.6*scale
		var mid := point.lerp(end,0.56)
		var tip := Vector3(end.x,height+0.035,end.y)
		var center := Vector3(mid.x,height+0.095,mid.y)
		_tri(state,4,[Vector3(point.x,height,point.y),Vector3(mid.x+side.x,height+0.04,mid.y+side.y),center],true)
		_tri(state,4,[Vector3(mid.x+side.x,height+0.04,mid.y+side.y),tip,center],true)
		_tri(state,6,[Vector3(point.x,height,point.y),center,Vector3(mid.x-side.x,height+0.04,mid.y-side.y)],true)
		_tri(state,6,[center,tip,Vector3(mid.x-side.x,height+0.04,mid.y-side.y)],true)


static func _bone_chain(state: Dictionary, start: Vector2, length: float, height: float) -> void:
	for i: int in int(length/19.0):
		var a := start+Vector2(float(i)*19, float(i%2)*1.8)
		_tube(state,4,[a,a+Vector2(13,-1.5)],height,2.8)
		_box(state,0,Rect2(a+Vector2(-2,-4),Vector2(5,7)),height-0.02,0.045)


static func _petal(state: Dictionary, point: Vector2, height: float) -> void:
	_poly(state,6,PackedVector2Array([point+Vector2(-2,-1),point+Vector2(0,-4),point+Vector2(2,0),point+Vector2(0,3)]),height)
