extends RefCounted

## 对硬质道具保留原始几何，对连续造型按格子走势取形。Blender 长轴为 X，导入后 Y 为高度，Z 为横向。
const Base := preload("res://scripts/ui/resource_cluster_base.gd")
const Layout := preload("res://scripts/data/resource_hex_layout.gd")
const LIBRARY := "res://assets/props/indicators/resource_cluster/"
const SAMPLES := 80 # 沿中心线采样，最长的五格直线每一段小于两个设计像素
# 横向半径与高度基准，单位为设计像素。实际宽度再用整圈边线约束。
const BROAD := Vector2(22.35, 15.8)
const LONG := Vector2(10.35, 9.55)
const SIDE := Vector2(7.86, 6.66)
static var _masters := {} # 按资源种类缓存原始网格，不持有场景节点
var _centers := PackedVector2Array()
var _border := PackedVector2Array()
var _links: Array[PackedInt32Array] = []
var _path := PackedInt32Array()
var _score := -1
var _compact := false
var _parts: Dictionary
var _group: Node3D
var _rng := RandomNumberGenerator.new()


static func _turn(cells: Array[Vector2i]) -> Array[Vector2i]:
	var rotated: Array[Vector2i] = []
	for cell in cells:
		rotated.append(Vector2i(cell.x - cell.y, cell.x))
	return rotated


func _init(shape: Array[Vector2i], rng: RandomNumberGenerator) -> void:
	_rng = rng
	# 先固定一个旋转方向作排序。判定等长主轴时用六角距离，避免像素取整改变选中的分支。
	var cells := Layout.normalize_shape(shape)
	var ordered := cells
	var turns := 0
	for i in range(1, 6):
		cells = Layout.normalize_shape(_turn(cells))
		if cells < ordered:
			ordered = cells
			turns = i
	for i in (6 - turns) % 6: ordered = _turn(ordered)
	var origin := Base.bounds(ordered).get_center()
	for point in Base.outline(ordered): _border.append(point - origin)
	var edges := 0
	for i in ordered.size():
		_centers.append(Layout.center(ordered[i]) - origin)
		var near := PackedInt32Array()
		for j in ordered.size():
			if Layout.AXIAL_NEIGHBORS.has(ordered[i] - ordered[j]):
				near.append(j)
				if j > i: edges += 1
		_links.append(near)
	# 三角、菱形与 2+3 密排拥有当前格数可达到的最多公共边。
	_compact = ordered.size() >= 3 and edges == 2 * ordered.size() - 3
	for i in ordered.size():
		if not _compact:
			_visit(ordered, PackedInt32Array([i]), 0)
			continue
		# 密排取最远的两个格心，向形心偏移后作为宽体两端。
		for j in i:
			var distance := _length_squared(ordered[i] - ordered[j])
			if distance > _score:
				_path = PackedInt32Array([i, j])
				_score = distance
	if _rng.randf() < 0.5: _path.reverse()


static func _length_squared(p: Vector2i) -> int:
	return p.x * p.x + p.y * p.y - p.x * p.y


func _visit(cells: Array[Vector2i], route: PackedInt32Array, bends: int) -> void:
	# 最多五格，遍历简单路径。先覆盖尽量多的格子，其次让首尾远离，避免多余回折。
	var last := route[-1]
	var distance := _length_squared(cells[last] - cells[route[0]])
	var score := 200 * route.size() + 3 * distance - bends
	if score > _score:
		_path = route
		_score = score
	for j in _links[last]:
		if route.has(j): continue
		var next := route.duplicate()
		next.append(j)
		var turn := 0
		if route.size() >= 2:
			turn = _length_squared(cells[j] + cells[route[-2]] - 2 * cells[last])
		_visit(cells, next, bends + turn * turn)


static func _masters_for(kind: StringName) -> Dictionary:
	if _masters.has(kind): return _masters[kind]
	var path := LIBRARY + String(kind) + ".glb"
	if not ResourceLoader.exists(path): return {}
	var scene := load(path) as PackedScene
	if not scene: return {}
	var model := scene.instantiate()
	var parts := {}
	for item: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		parts[item.name] = item.mesh
	model.free()
	_masters[kind] = parts
	return parts


func _centroid() -> Vector2:
	var mid := Vector2.ZERO
	for p in _centers: mid += p
	return mid / _centers.size()


# 木头、箱体和烤腿只允许平移、旋转与等比缩放。共享 GLB 网格，不重写任何顶点。
func _place(piece: StringName, at: Vector2, angle: float, size: float = 1.0) -> void:
	var node := MeshInstance3D.new()
	node.name = piece
	node.mesh = _parts[piece]
	node.position = Vector3(at.x, 0, at.y) / Base.PIXELS_PER_METER
	node.rotation.y = -angle
	node.scale = Vector3.ONE * size
	_group.add_child(node, true)


func _longest_row() -> PackedInt32Array:
	# 六角格中只有等步长且共线的一段能承托倒木。等长时优先选中间的一段。
	var row := PackedInt32Array()
	var best := -1
	for start in _path:
		for j in _links[start]:
			var delta := _centers[j] - _centers[start]
			var ids := PackedInt32Array([start])
			var score := _links[start].size()
			var i := j
			while i != -1:
				ids.append(i)
				score += _links[i].size()
				i = _centers.find(_centers[i] + delta)
			score += ids.size() * 24
			if score > best:
				best = score
				row = ids
	return row


func _wood() -> void:
	if _compact:
		var mid := _centroid()
		var size := minf(1.13, _clearance(mid) / 19.9) * _rng.randf_range(0.96, 1.0)
		_place(&"Stump", mid, _rng.randf_range(-0.49, 0.29), size)
		for point in _centers:
			var direction := point - mid
			if direction.length() <= 13.0 * size: continue
			# 板根从树皮下探出，一直延伸到外排，三格的小树桩使用等比小根。
			var start := 8.6 * size
			var reach := minf(1.26, (direction.length() - start + 5.0) / 23.0)
			_place(&"Root", mid + direction.normalized() * start, direction.angle(), reach)
		return

	var row := _longest_row()
	var a := _centers[row[0]]
	var b := _centers[row[-1]]
	_place(StringName("Log%d" % row.size()), (a + b) * 0.5, a.angle_to_point(b), _rng.randf_range(0.979, 1.012))
	# 折枝卧在主干旁边，起点让开两头的斜切口。其余侧格分别铺短柴和林下草丛。
	var trunk := row.size()
	while row.size() < _centers.size():
		for join in row.size():
			var source := row[join]
			for i in _links[source]:
				if row.has(i): continue
				var start := _centers[source]
				var step := _centers[i] - start
				var angle := step.angle()
				match row.size() - trunk:
					0:
						_place(&"Bough", start + step * 0.43, angle, step.length() * 0.022)
					1:
						_place(&"Litter", start + step * 0.55, angle, 0.76)
						_place(&"Billets", _centers[i], angle + _rng.randf_range(-0.54, 0.06))
					2:
						_place(&"Brush", start + step * 0.84, angle)
				row.append(i)


func _tableau(treasure: bool) -> void:
	# 按最少路程选一个主物落点，两排密铺时利用整片腹地。其余位置只铺配景。
	var center := _centroid()
	var anchor := _path[0]
	for i in _centers.size():
		if _centers[i].distance_squared_to(center) < _centers[anchor].distance_squared_to(center):
			anchor = i
	if not _compact: center = _centers[anchor]
	var radius := 16.9 if treasure else 15.6 # 主物在地面投影的最大半径，单位为设计像素
	var scale := minf(_clearance(center) / radius, 1.48)
	var hero: StringName = &"Coffer" if treasure else &"Roast"
	_place(hero, center, _rng.randf_range(-0.37, 0.24), scale)
	var props := [&"Key", &"Purse", &"Gems", &"Crown"] if treasure else [&"Slices", &"Bread", &"Cheese", &"Apple"]
	var link: StringName = &"Hoard" if treasure else &"Herbs"
	var used := 0
	# 从焦点向外找相邻的落点，连接处只铺一次金币或香草。一个配件在卡上至多出现一次。
	var filled := PackedInt32Array()
	if not _compact: filled.append(anchor)
	while filled.size() < _centers.size():
		var index := -1
		var source := center
		var shortest := INF
		for i in _centers.size():
			if filled.has(i): continue
			var from := center
			if not _compact:
				var near := -1
				for j in _links[i]:
					if filled.has(j):
						near = j
						break
				if near == -1: continue
				from = _centers[near]
			var distance := _centers[i].distance_squared_to(center)
			if distance < shortest:
				shortest = distance
				index = i
				source = from
		filled.append(index)
		var tip := _centers[index]
		# 密排时先给掀起的箱盖或托盘留出空间，避免只从背后露出半个配件。
		if _compact and tip.distance_to(center) < scale * 16.7: continue
		var angle := source.angle_to_point(tip)
		var side := Vector2.from_angle(angle).orthogonal()
		var mid := source.lerp(tip, _rng.randf_range(0.42, 0.58)) + side * _rng.randf_range(-0.9, 0.9)
		var spread := minf(1.0, source.distance_to(tip) / 30.0) * _rng.randf_range(0.65, 0.96)
		_place(link, mid, angle + _rng.randf_range(-0.1, 0.1), spread)
		if used == props.size(): continue
		var size := _rng.randf_range(0.88, 1.01)
		if _compact: size *= clampf((tip.distance_to(center) - scale * 10.0) / 14.0, 0.62, 1.0)
		var k := 0 if not treasure and used == 0 else _rng.randi_range(used, props.size() - 1)
		var key: StringName = props[k]
		props[k] = props[used]
		used += 1
		_place(key, tip + side * _rng.randf_range(-2.7, 2.7), angle + _rng.randf_range(-1.18, 1.18), size)


func _clearance(center: Vector2) -> float:
	var distance := INF
	for i in _border.size():
		var closest := Geometry2D.get_closest_point_to_segment(center, _border[i - 1], _border[i])
		distance = minf(distance, center.distance_to(closest))
	return distance - 1.0


func mount(root: Node3D, kind: StringName) -> bool:
	_parts = _masters_for(kind)
	if _parts.is_empty(): return false
	if kind in [&"wood", &"chest", &"ham"]:
		_group = Node3D.new()
		_group.name = "Peak"
		root.add_child(_group)
		if kind == &"wood": _wood()
		else: _tableau(kind == &"chest")
		return true
	if not _parts.has_all([&"Reach", &"Crest", &"Spur"]): return false
	var track := PackedVector2Array()
	if _compact:
		# 沿两排之间画中轴，让整副胸腔等宽体造型保留厚度。
		var mid := _centroid()
		var a := _centers[_path[0]]
		var b := _centers[_path[-1]]
		var shift := mid - (a + b) * 0.5
		track.append(a + shift * 0.18)
		track.append(mid)
		track.append(b + shift * 0.18)
	else:
		for i in _path.size():
			var p := _centers[_path[i]]
			if i > 0 and i + 1 < _path.size():
				var left := _centers[_path[i - 1]]
				var right := _centers[_path[i + 1]]
				# 120° 弯角在格内抄近路，防止岩脊或脊柱内侧翻折。
				p = p.lerp((left + right) * 0.5, 0.47 if left.distance_to(right) < 40 else 0.18)
			track.append(p)
	# 双格与宽块用短身，长链用长身。
	var body: StringName = &"Crest" if _compact or _centers.size() == 2 else &"Reach"
	_deform(root, _parts[body], track, body, &"Peak")
	if _compact: return true
	# 只对真正落在主轴外面的格子生出连体侧枝。最多五格，每条侧枝都直接邻接主轴。
	for i in _centers.size():
		if _path.has(i): continue
		var joint := Vector2.ZERO
		var count := 0
		for j in _links[i]:
			if _path.has(j):
				joint += _centers[j]
				count += 1
		assert(count > 0)
		joint /= count
		_deform(root, _parts[&"Spur"], PackedVector2Array([joint, _centers[i]]), &"Spur", &"Branch")
	return true


func _curve(track: PackedVector2Array, branch: bool) -> Curve2D:
	var first := track[0].direction_to(track[1])
	var last := track[-2].direction_to(track[-1])
	if _compact:
		# 菱形两端各多出半格，三格和五格则在两个外排的公共弦内收口。
		var reach := 5.35 if _centers.size() == 4 else 4.27
		track[0] -= first * reach
		track[-1] += last * reach
	else:
		track[0] -= first * (2.6 if branch else 7.4)
		track[-1] += last * 7.4
	var curve := Curve2D.new()
	curve.bake_interval = 0.9 # 设计像素，控制弯折处的弧长精度
	for i in track.size():
		var direction := track[maxi(0, i - 1)].direction_to(track[mini(i + 1, track.size() - 1)])
		var handle := direction * (track[0].distance_to(track[-1]) * 0.16 if _compact else 8.25)
		var offset := direction.orthogonal() * _rng.randf_range(-0.74, 0.74)
		curve.add_point(track[i] + offset, -handle, handle)
	return curve


func _radius(center: Vector2, dir: Vector2, ideal: float) -> float:
	if _compact:
		# 取中心线两侧到外轮廓的交点。纵向端盖很近，不能用端盖距离限制横向宽度。
		var width := ideal
		var side := dir.orthogonal()
		for i in _border.size():
			var a := _border[i - 1] - center
			var b := _border[i] - center
			var u := a.dot(dir)
			var v := b.dot(dir)
			# 凹角前提前收窄，防止两道截面插值时从格子交界处穿出。
			width = minf(width, absf(a.dot(side)) + 1.24 * absf(u) - 1.8)
			if (u > 0) == (v > 0): continue
			var hit := a.lerp(b, u / (u - v))
			width = minf(width, absf(hit.dot(side)) - 2.1)
		return maxf(1.0, width)

	return clampf(_clearance(center), 0.5, ideal)


func _deform(root: Node3D, master: Mesh, track: PackedVector2Array, form: StringName, label: StringName) -> void:
	var branch := form == &"Spur"
	var curve := _curve(track, branch)
	var length := curve.get_baked_length()
	var box := master.get_aabb()
	var half_depth := maxf(absf(box.position.z), absf(box.end.z))
	var proportions := BROAD if _compact else (SIDE if branch else LONG)
	var target := proportions.x * _rng.randf_range(0.962, 1.028)
	var height := proportions.y / (Base.PIXELS_PER_METER * half_depth)
	var stretch := length / (Base.PIXELS_PER_METER * box.size.x)
	var frames: Array[Transform3D] = []
	var normals: Array[Basis] = []
	var dir := track[0].direction_to(track[-1])
	for j in SAMPLES + 1:
		var distance := length * j / SAMPLES
		var center := curve.sample_baked(distance)
		if not _compact:
			var previous := curve.sample_baked(maxf(0, distance - 1.5))
			dir = previous.direction_to(curve.sample_baked(minf(length, distance + 1.5)))
		var width := _radius(center, dir, target) / (Base.PIXELS_PER_METER * half_depth)
		var frame := Basis(Vector3(dir.x, 0, dir.y) * stretch,
				Vector3.UP * height, Vector3(-dir.y, 0, dir.x) * width)
		frames.append(Transform3D(frame, Vector3(center.x, 0, center.y) / Base.PIXELS_PER_METER))
		normals.append(frame.inverse().transposed())
	# 只在卡牌首次出现时弯曲母型。按相邻截面线性插值，保持弯曲处法线和涂装连续。
	var arrays := master.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var scale_x := SAMPLES / box.size.x
	for i in vertices.size():
		var v := vertices[i]
		var s := clampf((v.x - box.position.x) * scale_x, 0, SAMPLES)
		var k := mini(int(s), SAMPLES - 1)
		v.x = 0.0
		v.y -= box.position.y
		vertices[i] = (frames[k] * v).lerp(frames[k + 1] * v, s - k)
		ns[i] = (normals[k] * ns[i]).lerp(normals[k + 1] * ns[i], s - k).normalized()
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = ns
	arrays[Mesh.ARRAY_TANGENT] = null # 纯顶点色，无切线贴图
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, master.surface_get_material(0))
	var group := Node3D.new()
	group.name = label
	group.scale.y = _rng.randf_range(0.94, 1.064)
	root.add_child(group, true)
	var sculpt := MeshInstance3D.new()
	sculpt.name = form
	sculpt.mesh = mesh
	group.add_child(sculpt)
