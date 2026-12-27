extends RefCounted

## 纯视觉共用数据，不引用地图脚本或对局状态，避免地图与公共灯光相互 preload。
const MINE_ORE_GLOW := [0.0, 0.0, 0.12, 1.0] # 上午/中午熄灭，下午微亮，夜晚全亮
const MINE_LAMP_GLOW := [0.0, 0.0, 0.0, 1.0] # 矿灯仅入夜点亮
static var _warmed := {} # 每个进程每张地图只在首次装入时预绘一次


static func cycle_weight(values: Array, phase: float) -> float:
	var p := fposmod(phase, 4.0)
	var index := floori(p)
	# 各处矿物和矿灯沿用矿脉缓入缓出的曲线，避免时段交界时亮度突变。
	return lerpf(values[index], values[(index + 1) % 4], smoothstep(0.0, 1.0, p - index))


static func warm_table(world: Control) -> void:
	# Compatibility 首次显示雾、雨或夜间点光时才编译对应程序。用加载期的小视口
	# 提交已挂载的材质，包含天气隐藏的批次，不切换正式画面的灯光或天气。
	if not world.is_inside_tree() or _warmed.has(world.map_id): return
	_warmed[world.map_id] = true
	var probe := SubViewport.new()
	probe.size = Vector2i(32, 32)
	probe.own_world_3d = true
	probe.gui_disable_input = true
	probe.positional_shadow_atlas_size = 256
	probe.render_target_update_mode = SubViewport.UPDATE_ONCE
	world.add_child(probe)
	var camera: Camera3D = world.table.get_camera_3d().duplicate(0)
	camera.cull_mask = world.sun.layers
	probe.add_child(camera)
	var sun: DirectionalLight3D = world.sun.duplicate(0)
	sun.visible = true
	probe.add_child(sun)
	var torches: Array[OmniLight3D] = []
	var has_local_glow := false
	for light: OmniLight3D in world.table.find_children("*", "OmniLight3D", true, false):
		var lamp: OmniLight3D = light.duplicate(0)
		lamp.transform = light.global_transform
		lamp.visible = true
		lamp.light_energy = 1.0
		probe.add_child(lamp)
		if lamp.shadow_enabled: torches.append(lamp)
		else: has_local_glow = true
	# 矿洞白天由正式视口绘制日光与矿灯，临时视口只需补画隐藏的天气。
	# 从黄昏或夜间存档开始时，仍然要为日出准备日光下的整桌模型。
	var scenery := Node3D.new()
	scenery.visible = not has_local_glow or world.torches[0].visible
	probe.add_child(scenery)
	var torch_bounds: Array[AABB] = []
	var torch_lit: Array[GeometryInstance3D] = []
	if has_local_glow:
		for lamp in torches: torch_bounds.append(lamp.transform * lamp.get_aabb())
	# 仅共享网格和材质，避免复制节点脚本或触发布景逻辑。保留原位置以命中实际使用的灯光组合。
	for part: GeometryInstance3D in world.table.find_children("*", "GeometryInstance3D", true, false):
		# 已被地图抽屉替换的原板和把手只保留挂点。父节点收起的真实抽屉仍需覆盖。
		if not part.visible and not world._map_node.is_ancestor_of(part): continue
		var sample: GeometryInstance3D
		if part is MultiMeshInstance3D and part.multimesh:
			sample = MultiMeshInstance3D.new()
			sample.multimesh = part.multimesh if part.is_visible_in_tree() else _hidden_batch(part.multimesh, torches)
		elif part is MeshInstance3D and part.mesh:
			sample = MeshInstance3D.new()
			sample.mesh = part.mesh
			for i in part.mesh.get_surface_count():
				sample.set_surface_override_material(i, part.get_surface_override_material(i))
		else:
			continue
		sample.material_override = part.material_override
		sample.material_overlay = part.material_overlay
		sample.cast_shadow = part.cast_shadow
		sample.extra_cull_margin = part.extra_cull_margin
		sample.transform = part.global_transform
		if part.is_visible_in_tree(): scenery.add_child(sample)
		else: probe.add_child(sample)
		if has_local_glow:
			var bounds := sample.transform * sample.get_aabb().grow(sample.extra_cull_margin)
			for area in torch_bounds:
				if bounds.intersects(area):
					torch_lit.append(sample)
					break
	if has_local_glow:
		for lamp in torches: lamp.hide()
		await RenderingServer.frame_post_draw
		if not is_instance_valid(probe): return
		scenery.show()
		for lamp in torches: lamp.show()
		probe.render_target_update_mode = SubViewport.UPDATE_ONCE
	# 矿洞混合光下，火把范围内的模型已绘制点光和叠加日光两遍。
	# 熄灭太阳时只补画火把范围外的模型。正式视口的光源和投影不变。
	await RenderingServer.frame_post_draw
	if not is_instance_valid(probe): return
	sun.hide()
	for sample in torch_lit: sample.hide()
	probe.render_target_update_mode = SubViewport.UPDATE_ONCE
	RenderingServer.frame_post_draw.connect(probe.queue_free, CONNECT_ONE_SHOT)


static func _hidden_batch(source: MultiMesh, torches: Array[OmniLight3D]) -> MultiMesh:
	# 白天的浮颅和未开始的降雨还没有有效坐标。在桌心与灯下各试画一件。
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = source.use_colors
	batch.use_custom_data = source.use_custom_data
	batch.mesh = source.mesh
	batch.instance_count = torches.size() + 1
	batch.set_instance_transform(0, Transform3D.IDENTITY)
	for index in torches.size():
		var pos := torches[index].position
		pos.y = 0
		batch.set_instance_transform(index + 1, Transform3D(Basis.IDENTITY, pos))
	return batch
