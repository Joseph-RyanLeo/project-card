extends SceneTree

## 覆盖全部 1–5 格定向连通形状，以及从真实实例到棋盘、拖影和服务幽灵的身份传递。
const Cluster := preload("res://scripts/ui/resource_cluster.gd")
const Layout := preload("res://scripts/data/resource_hex_layout.gd")
const Tray := preload("res://scripts/ui/resource_preparation_tray.gd")
const BENT: Array[Vector2i] = [Vector2i.ZERO, Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2), Vector2i(2, 2)]
const COMPACT: Array[Vector2i] = [Vector2i.ZERO, Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 1), Vector2i(1, 2)]
const FORK: Array[Vector2i] = [Vector2i.ZERO, Vector2i(1, 1), Vector2i(1, 2), Vector2i(2, 1)]
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if ok: return
	push_error("FAIL: " + label)
	failures += 1


func _run() -> void:
	for kind: StringName in Cluster.KINDS:
		var prefix := Cluster.DIRECTORY + String(kind)
		_check(ResourceLoader.exists(prefix + ".glb"), "需先导入基础模型 %s" % kind)
		var image := load(prefix + ".png") as Texture2D if ResourceLoader.exists(prefix + ".png") else null
		_check(image != null and image.get_size() == Vector2(140, 128), "主体预览四倍原图 %s" % kind)
	if failures:
		quit(1)
		return
	_test_kinds()
	_test_all_shapes()
	_test_clearance()
	await _test_board()
	await _test_drag_output()
	if failures == 0: print("Resource cluster checks passed.")
	quit(failures)


func _signature(model: Node3D) -> Array:
	var signature := []
	for group: Node3D in model.get_node("Motif").get_children():
		signature.append([group.name, group.transform])
		for part: MeshInstance3D in group.get_children():
			signature.append([part.name, part.transform, hash(part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])])
	return signature


func _test_kinds() -> void:
	var expected := {
		"rainbow_gold_ore": &"gold", "stone_of_greed": &"stone", "styx_bones": &"bones",
		"forest_roadblock_stump": &"wood", "styx_rose": &"plant", "styx_gold_coffin": &"chest",
		"abandoned_toolbox": &"chest", "gear_scrap": &"chest", "moondew": &"crystal",
		"crystallized_remains": &"crystal", "wood_element_shard": &"crystal", "fire_element_shard": &"crystal",
		"water_element_shard": &"crystal", "light_element_shard": &"crystal", "dark_element_shard": &"crystal",
	}
	for id: String in expected:
		var card := load("res://resources/cards/%s.tres" % id) as CardData
		_check(Cluster.kind_for(card.id, card.resource_type) == expected[id], "正式资源映射 %s" % id)
	_check(Cluster.kind_for(&"meal", CardData.ResourceType.FOOD) == &"ham", "食物默认使用烤火腿")
	_check(Cluster.build(&"gold", [], &"empty") == null, "拒绝空形状")
	_check(Cluster.build(&"gold", [Vector2i.ZERO, Vector2i(2, 0)], &"gap") == null, "拒绝断开的形状")
	seed(813)
	var expected_roll := randi()
	seed(813)
	for kind: StringName in Cluster.KINDS:
		var a := Cluster.build(kind, BENT, &"sample_1")
		_check(a != null, "可加载 %s" % kind)
		if not a: continue
		var shifted: Array[Vector2i] = []
		for cell in BENT: shifted.push_front(cell + Vector2i(-5, 3))
		var b := Cluster.build(kind, shifted, &"sample_1")
		var c := Cluster.build(kind, BENT, &"sample_2")
		_check(_signature(a) == _signature(b), "%s 平移和更改数组顺序保持造型" % kind)
		_check(_signature(a) != _signature(c), "%s 实例变化" % kind)
		var rotated: Array[Vector2i] = []
		for cell in BENT: rotated.append(Vector2i(cell.x - cell.y, cell.x))
		var d := Cluster.build(kind, rotated, &"sample_1")
		var source := a.get_node("Motif")
		var turned := d.get_node("Motif")
		for i in source.get_child_count():
			var first := source.get_child(i) as Node3D
			var second := turned.get_child(i) as Node3D
			_check(first.name == second.name and first.scale.is_equal_approx(second.scale), "%s 转向后主次稳定" % kind)
			_check(first.get_child_count() == second.get_child_count(), "%s 转向后网格数量稳定" % kind)
		d.free()
		var line := Cluster.build(kind, Layout.create_migration_shape(5), &"sample_1")
		var mass := Cluster.build(kind, COMPACT, &"sample_1")
		var fork := Cluster.build(kind, FORK, &"sample_1")
		_check(source.has_node("Peak") and source.get_child_count() == 1, "%s 弯链共享一个完整主体" % kind)
		if kind in [&"wood", &"chest", &"ham"]:
			_test_props(kind, a, line, mass, fork)
		else:
			_check(a.has_node("Motif/Peak/Reach"), "%s 弯链使用长身" % kind)
			_check(fork.has_node("Motif/Branch/Spur") and fork.get_node("Motif").get_child_count() == 2, "%s 三叉形只引出一条侧枝" % kind)
			var narrow := (line.get_node("Motif/Peak/Reach") as MeshInstance3D).get_aabb()
			var wide := (mass.get_node("Motif/Peak/Crest") as MeshInstance3D).get_aabb()
			_check(narrow.size.z > 1.3 and wide.size.z < 0.83 and wide.size.x > 1.35 * narrow.size.x,
					"%s 五连同排纵长、两排紧凑宽厚，实测 %s / %s" % [kind, narrow.size, wide.size])
		line.free()
		mass.free()
		fork.free()
		_check(a.find_children("*", "SubViewport", true, false).is_empty(), "组合网格不创建视口")
		var single := Cluster.build(kind, [Vector2i.ZERO], &"sample_1")
		_check_paint(single)
		_check_paint(a)
		single.free()
		a.free()
		b.free()
		c.free()
	_check(randi() == expected_roll, "组合未消耗全局随机流")


func _check_paint(model: Node3D) -> void:
	Cluster.prepare_miniature(model)
	var base := model.get_node("Base") as MeshInstance3D
	var shared := base.get_active_material(0)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface in part.mesh.get_surface_count():
			var original := part.mesh.surface_get_material(surface) as StandardMaterial3D
			var paint := part.get_active_material(surface) as ShaderMaterial
			_check(original != null and paint != null and paint.shader == Cluster.PAINT.shader, "%s 的底座和造型共用资源受光，保留源材质" % model.name)
			if not original or not paint: continue
			var finish := Vector3(original.roughness, original.metallic_specular, original.metallic)
			_check(paint.get_shader_parameter("finish") == finish, "%s 沿用原始粗糙度、反射强度和金属度" % part.name)
	Cluster.prepare_miniature(model, 1.5)
	_check(base.get_active_material(0).get_shader_parameter("sample_scale") == 1.5, "独立检视按取样倍率换算阴影")
	Cluster.prepare_miniature(model)
	_check(base.get_active_material(0) == shared and shared.get_shader_parameter("sample_scale") == 0.0, "切回桌面不会改写或复制共享涂装")


func _test_props(kind: StringName, bent: Node3D, line: Node3D, mass: Node3D, fork: Node3D) -> void:
	for sample in [bent, line, mass, fork]: _check_rigid(sample, kind)
	if kind == &"wood":
		for part in ["Log3", "Bough", "Litter", "Billets"]:
			_check(bent.has_node("Motif/Peak/" + part), "弯折木材含 " + part)
		_check_timber(bent.get_node("Motif/Peak/Bough").mesh, 1, "落地折枝")
		_check_timber(bent.get_node("Motif/Peak/Billets").mesh, 3, "柴捆", true)
		_check(fork.has_node("Motif/Peak/Log2"), "三叉只留一截直木")
		_check(mass.has_node("Motif/Peak/Stump") and mass.has_node("Motif/Peak/Root"), "密排使用带板根的树桩")
		for count in range(2, 6):
			var log_model := Cluster.build(kind, Layout.create_migration_shape(count), &"sample_1")
			var body := log_model.get_node_or_null("Motif/Peak/Log%d" % count) as MeshInstance3D
			_check(body != null and body.get_aabb().size.x > (count - 1) * 0.32, "%d 格直线装入对应尺寸的伐木场景" % count)
			if body: _check_timber(body.mesh, 2 if count >= 4 else 1, "木材 %d 格" % count)
			_check(log_model.get_node("Motif/Peak").get_child_count() == 1, "整组倒木只使用一个共享网格")
			log_model.free()
	elif kind == &"chest":
		_check(line.has_node("Motif/Peak/Hoard"), "直线宝箱沿边散落金币")
		var box := (line.get_node("Motif/Peak/Coffer") as MeshInstance3D).get_aabb().size
		_check(maxf(box.x, box.z) < 1.65 * minf(box.x, box.z), "箱盖打开时箱体保持短宽")
	else:
		_check(line.has_node("Motif/Peak/Slices"), "长形食物有独立的切片")


# 按真实焊接位置检查，避免把单独封口的树皮条、刺片误认成完整木段。
func _check_timber(mesh: Mesh, expected: int, label: String, bundled := false) -> void:
	# 直接取导入顶点。get_faces() 会将微小的叶尖和年轮吸附到碰撞网格精度。
	var data := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var faces := PackedVector3Array()
	for index in data[Mesh.ARRAY_INDEX]: faces.append(vertices[index])
	_check(_closed(faces), "%s 的树皮、年轮和配景无边界或退化面" % label)
	var neighbors := {}
	for i in range(0, faces.size(), 3):
		for j in 3:
			var p := faces[i + j]
			if not neighbors.has(p): neighbors[p] = []
			neighbors[p].append(faces[i + (j + 1) % 3])
	var sections: Array[AABB] = []
	while not neighbors.is_empty():
		var start: Vector3 = neighbors.keys()[0]
		var stack: Array[Vector3] = [start]
		var box := AABB(start, Vector3.ZERO)
		var points := {}
		while not stack.is_empty():
			var p: Vector3 = stack.pop_back()
			if not neighbors.has(p): continue
			points[p] = true
			box = box.expand(p)
			stack.append_array(neighbors[p])
			neighbors.erase(p)
		# 断枝和倒木长于 25 厘米。柴捆内三根短柴长约 18 厘米，剥皮条短于 16 厘米。
		if box.size.x <= (0.16 if bundled else 0.25): continue
		sections.append(box)
		_check_saw_planes(faces, points, "%s 第 %d 截" % [label, sections.size()])
		if not bundled:
			_check(box.size.z > 0.085 and box.size.y > 0.08, "%s 的长木芯与树皮相连" % label)
			_check(absf(box.position.y) < 0.009, "%s 各截木料独立落地" % label)
	_check(sections.size() == expected, "%s 包含 %d 截完整木料，实测 %d" % [label, expected, sections.size()])
	if sections.size() == 2:
		var a := sections[0]
		var b := sections[1]
		_check(a.end.x < b.position.x or b.end.x < a.position.x, "%s 两段锯口之间留出空隙" % label)
		_check(maxf(a.size.y, b.size.y) > 1.18 * minf(a.size.y, b.size.y), "%s 粗细有别" % label)


# 每个连通木段分别取两端的三角面。Godot 顶点按顺时针排列，叉积反序得到朝外的面积法线。
func _check_saw_planes(faces: PackedVector3Array, points: Dictionary, label: String) -> void:
	var cuts: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	var normals := [Vector3.ZERO, Vector3.ZERO]
	for i in range(0, faces.size(), 3):
		var a := faces[i]
		if not points.has(a): continue
		var area := (faces[i + 2] - a).cross(faces[i + 1] - a)
		if absf(area.x) < 0.9 * area.length(): continue # 木料大致沿局部 X 轴，跳过侧面和倒角
		var side := int(area.x > 0.0)
		normals[side] += area
		cuts[side].append_array(faces.slice(i, i + 3))
	var centers := [Vector3.ZERO, Vector3.ZERO]
	for i in 2:
		if cuts[i].is_empty():
			_check(false, "%s 缺少近似垂直木轴的锯面" % label)
			return
		normals[i] = normals[i].normalized()
		var plane := Plane(normals[i], cuts[i][0])
		var error := 0.0
		for p in cuts[i]:
			centers[i] += p
			error = maxf(error, absf(plane.distance_to(p)))
		centers[i] /= cuts[i].size()
		_check(error < 0.00001, "%s 同端木芯和外圈应共面，偏差 %s 米" % [label, error])
	var axis: Vector3 = centers[0].direction_to(centers[1])
	_check(normals[0].angle_to(-normals[1]) < deg_to_rad(0.1), "%s 两锯面应平行且外法线相反" % label)
	_check(normals[1].angle_to(axis) < deg_to_rad(11.0), "%s 锯面应近似垂直于自身木轴并朝外" % label)


func _check_rigid(model: Node3D, kind: StringName) -> void:
	var masters := Cluster.Sculpt._masters_for(kind)
	var peak := model.get_node("Motif/Peak") as Node3D
	_check(peak.get_parent().get_child_count() == 1, "%s 道具只有一组" % kind)
	var primary := 0
	var used := {}
	var names := {&"wood": [&"Stump", &"Log2", &"Log3", &"Log4", &"Log5"], &"chest": [&"Coffer"], &"ham": [&"Roast"]}
	for part: MeshInstance3D in peak.get_children():
		var original = masters.find_key(part.mesh)
		if kind == &"wood" and original != &"Root":
			_check(not used.has(original), "%s 不按格重复" % original)
			used[original] = true
		_check(original != null, "%s 直接复用原始网格" % part.name)
		var size := (peak.transform * part.transform).basis.get_scale()
		_check(size.is_equal_approx(Vector3.ONE * size.x), "%s 保留三轴比例" % part.name)
		if original in names[kind]:
			primary += 1
	_check(primary == 1, "%s 每件只放一个主体" % kind)


func _wood_parts(model: Node3D) -> Array:
	var names := []
	for part in model.get_node("Motif/Peak").get_children():
		names.append(part.mesh.resource_name)
	return names


func _test_all_shapes() -> void:
	var single: Array[Vector2i] = [Vector2i.ZERO]
	var shapes := {single: true}
	var total := 0
	var exhaustive := "--all-sculpts" in OS.get_cmdline_user_args()
	var inspected := 0
	for count in range(1, 6):
		var next := {}
		for shape: Array[Vector2i] in shapes:
			total += 1
			var model := Cluster.build(&"crystal", shape, &"topology")
			if not model:
				_check(false, "未载入水晶模型")
				return
			var base := model.get_node("Base") as MeshInstance3D
			var box := base.get_aabb()
			var extent := Cluster.Base.bounds(shape).size * 0.01
			var expected := Vector3(extent.x, 0.04, extent.y)
			_check(box.size.distance_to(expected) < 0.0001 and box.get_center().distance_to(Vector3(0, 0.02, 0)) < 0.0001, "底面尺寸和居中 %s" % [shape])
			if count > 1:
				_check(_closed(base.mesh.get_faces()), "底座是无裂口、无退化面且方向一致的网格 %s" % [shape])
			if exhaustive:
				for kind: StringName in Cluster.KINDS:
					var sample := model if kind == &"crystal" else Cluster.build(kind, shape, &"topology")
					if count > 1 and kind in [&"wood", &"chest", &"ham"]: _check_rigid(sample, kind)
					if kind == &"wood" and count > 1:
						var rotated := Cluster.Sculpt._turn(shape)
						var turned := Cluster.build(kind, rotated, &"topology")
						_check(_wood_parts(sample) == _wood_parts(turned), "旋转后保留木段和配景 %s" % [shape])
						turned.free()
					_check_outline(sample, shape)
					inspected += 1
					if sample != model: sample.free()
			model.free()
			if count == 5: continue
			for cell in shape:
				for adjacent in Layout.neighbors(cell):
					if shape.has(adjacent): continue
					var grown := shape.duplicate()
					grown.append(adjacent)
					next[Layout.normalize_shape(grown)] = true
		shapes = next
	if exhaustive: print("核对 %d 件资源的实际顶点与外轮廓。" % inspected)
	_check(total == 245, "定向连通组合应覆盖 245 种，实际 %d" % total)
	print("核对 %d 种连续六边格的底座尺寸、中心与封闭性。" % total)


func _closed(faces: PackedVector3Array) -> bool:
	var edges := {}
	for i in range(0, faces.size(), 3):
		var a := faces[i]
		var b := faces[i + 1]
		var c := faces[i + 2]
		if (b - a).cross(c - a).length_squared() < 1e-15: return false
		for j in 3:
			var start := faces[i + j]
			var end := faces[i + (j + 1) % 3]
			if edges.has([start, end]): return false
			if not edges.erase([end, start]): edges[[start, end]] = true
	return edges.is_empty()


func _test_clearance() -> void:
	# 宽分件曾从公共边两端的凹角伸向相邻卡。固定这些实例，逐顶点检查实际网格。
	for sample: Array in [
		[&"crystal", &"sampleA", [Vector2i(0, 0), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(2, 2)]],
		[&"gold", &"sampleA", [Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2)]],
		[&"plant", &"roll5", [Vector2i.ZERO, Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1), Vector2i(2, 1)]],
		[&"stone", &"roll10", [Vector2i.ZERO, Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(2, 2)]],
		[&"mushroom", &"roll20", [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 3)]],
		[&"wood", &"roll218", [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 2), Vector2i(3, 2)]],
	]:
		var shape: Array[Vector2i] = []
		shape.assign(sample[2])
		var model := Cluster.build(sample[0], shape, sample[1])
		_check_outline(model, shape)
		model.free()


func _check_outline(model: Node3D, shape: Array[Vector2i]) -> void:
	var center := Cluster.Base.bounds(shape).get_center()
	var cells := PackedVector2Array()
	for cell in shape: cells.append(Layout.center(cell))
	for group: Node3D in model.get_node("Motif").get_children():
		for part: MeshInstance3D in group.get_children():
			var pose := group.transform * part.transform
			for surface in part.mesh.get_surface_count():
				for vertex: Vector3 in part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
					var p := pose * vertex
					var xy := center + Vector2(p.x, p.z) * Cluster.Base.PIXELS_PER_METER
					if _inside(cells, xy): continue
					_check(false, "%s 的 %s 越过资源外轮廓 %s 位置 %s" % [model.name, part.name, shape, xy])
					return


func _inside(cells: PackedVector2Array, point: Vector2) -> bool:
	# 凹多边形的射线可能恰好穿过顶点。直接按 Base.CORNERS 的水平边和斜边检查六角格并集。
	for center in cells:
		var d := (point - center).abs()
		if d.y <= 16.0 and 16.0 * d.x + 9.0 * d.y <= 288.0: return true
	return false


func _test_board() -> void:
	var board := ResourceBoardState.new()
	var definition := load("res://resources/cards/fire_element_shard.tres") as CardData
	var items: Array[OwnedCard] = []
	var pair: Array[Vector2i] = [Vector2i.ZERO, Vector2i(0, 1)]
	for i in 2:
		var card := OwnedCard.new()
		card.initialize(definition, StringName("piece%d" % i), i)
		card.resource_shape = pair.duplicate()
		items.append(card)
		_check(board.try_deploy("player", String(card.instance_id), pair, Vector2i(i, 0), pair[0]), "放置相邻独立资源")
	var tray := Tray.new()
	tray.configure(board, "player")
	root.add_child(tray)
	tray.set_owned_cards(items)
	await process_frame
	var a := tray._tile_nodes_by_id["piece0"] as Node3D
	var b := tray._tile_nodes_by_id["piece1"] as Node3D
	_check(a != b and a.get_parent() == b.get_parent(), "相邻资源各自保留完整底座，共用三维场景")
	_check(tray.find_children("*", "SubViewport", true, false).size() == 1, "独立抽屉只有原有的一个桌面视口")
	var restored := OwnedCard.new()
	_check(restored.restore_state(items[0].capture_state()), "还原实例")
	var recovered := Cluster.build(&"crystal", restored.resource_shape, restored.instance_id)
	_check(_signature(recovered) == _signature(a), "读档还原主体分布")
	recovered.free()
	var old := a.position
	_check(board.try_deploy("player", "piece0", pair, Vector2i(2, 0), pair[0]), "移位成功")
	tray.refresh()
	_check(a == tray._tile_nodes_by_id["piece0"] and a.position != old, "移位复用原有模型")
	tray.set_service_ghosts([&"piece0"])
	var ghost := tray.get_node("ResourceGhost") as TextureRect
	_check(not a.visible and b.visible and is_equal_approx(ghost.modulate.a, 0.28), "只对指定资源应用服务幽灵")
	var camera_view := ghost.get_node("Table") as SubViewport
	_check(ghost.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR and ghost.material == null
		and Vector2(camera_view.size) == ghost.size * 2.0 and camera_view.msaa_3d == Viewport.MSAA_4X
		and camera_view.render_target_update_mode in [SubViewport.UPDATE_ONCE, SubViewport.UPDATE_DISABLED],
		"快照以两倍分辨率和多重采样绘制一次，仍按原本抓取尺寸显示")
	var ghost_base := ghost.get_node("Table/crystal/Base") as MeshInstance3D
	_check(ghost.size == Cluster.Base.bounds(pair).size and ghost_base.get_active_material(0) == a.get_node("Base").get_active_material(0),
		"幽灵保持格位包围盒并复用原位材质")
	_check(_signature(ghost.get_node("Table/crystal")) == _signature(a), "幽灵保留实例造型")
	tray.set_service_ghosts([])
	await process_frame
	_check(a.visible and not is_instance_valid(ghost), "清除服务幽灵恢复模型并回收快照")
	tray.queue_free()
	await process_frame


func _test_drag_output() -> void:
	var host := SubViewportContainer.new()
	var canvas := SubViewport.new()
	canvas.size = Vector2i(1280, 720)
	host.add_child(canvas)
	root.add_child(host)
	var layer := Cluster.snapshot(Cluster.build(&"wood", BENT, &"drag"), BENT)
	layer.position = Vector2(46.5, 71)
	layer.modulate.a = 0.65
	canvas.add_child(layer)
	var output := host.get_node_or_null("ResourceDragOutput") as Cluster.DragOutput
	_check(output != null, "拖影附着到窗口输出层")
	if output:
		for density in [1.0, 1.5, 2.0, 1.0]:
			host.scale = Vector2.ONE * density
			output._sync() # 无窗口的逻辑测试没有渲染回调
			_check(output.visible == (density > 1.0) and is_zero_approx(layer.self_modulate.a) == output.visible,
				"倍率切换时拖影只显示一份")
			if not output.visible: continue
			_check(output.texture == layer.texture and output.size == layer.size and output.position == layer.position
				and output.modulate == layer.modulate and output.mouse_filter == Control.MOUSE_FILTER_IGNORE,
				"高清拖影沿用原纹理、逻辑尺寸、抓取位置和透明度，不接管输入")
		layer.free()
		await process_frame
		_check(not is_instance_valid(output), "结束拖动后回收窗口上对应的快照")
	host.queue_free()
	await process_frame
