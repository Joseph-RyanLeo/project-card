extends RefCounted

## 单只矿化枯手的静止网格。造型坐标为横向、从腕底到指尖的长度、手背高度，单位厘米。
## 同一个截面同时连接前后两段骨节，弯指时没有分离的切口。
const BONE := Color("d4d5c8")
const COLD := Color("7787a2")
const SHALE := Color("354467")
const INLAY := Color("40ccef00") # alpha 用作蓝晶嵌线标记，整只手保持不透明
var _st := SurfaceTool.new()


func bake() -> ArrayMesh:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 桡尺骨从裂隙里长出，末端被碎裂的矿壳包裹。掌背是扁平的拱面。
	_bone([Vector3(0, 0, 0), Vector3(-2, 12, 0), Vector3(-1, 24, 0), Vector3(0, 39, 0), Vector3(0, 44, 0)],
		[10, 8, 6, 5, 7], [SHALE, SHALE, COLD, COLD, BONE], 0.68)
	for side: int in [-1, 1]:
		_bone([Vector3(6 * side, 2, 3), Vector3(5 * side - 2, 16, 4), Vector3(4 * side, 35, 2), Vector3(3 * side, 42, 2)],
			[3, 3.2, 2.4, 3.2], [SHALE, COLD, BONE, COLD])
	_bone([Vector3(0, 24, 0), Vector3(0, 27, 0), Vector3(0, 31, 0), Vector3(0, 32, 0)],
		[8, 9.5, 8, 7], [SHALE, Color("c38b5a"), Color("684936"), SHALE], 0.72)
	_bone([Vector3(0, 39, 0), Vector3(-1, 45, 0), Vector3(-1, 55, 0), Vector3(0, 63, 0), Vector3(1, 67, 0)],
		[6, 10, 14.8, 14, 10], [COLD, BONE, COLD, COLD, BONE], 0.36)
	for f in 4:
		var x := (f - 1.5) * 7.25
		var root := Vector3(x, 67.0 - absf(x) * 0.33, 1)
		var length: float = [36.0, 41.0, 37.0, 29.0][f]
		var first := root + Vector3(x * 0.41, length * 0.47, 2.7)
		var second := first + Vector3(x * 0.33, length * 0.32, -1.4)
		var tip := second + Vector3(-2.5, length * 0.21, -3.5)
		_bone([Vector3(x * 0.31, 43, 1.3), Vector3(x * 0.68, 54, 3.1), root],
			[2, 2.4, 3.7], [COLD, BONE, BONE], 0.84)
		var uv := Vector2(f + 1, first.y * 0.01)
		_bone([root, root.lerp(first, 0.25), first, first.lerp(second, 0.22), second, tip],
			[3.75, 2.8, 3.25, 2.42, 2.68, 1.08], [BONE, COLD, BONE, COLD, BONE, BONE], 0.91, uv)
		_bone([second + Vector3.UP * 0.4 + Vector3(0, 0, 2), tip + Vector3(0, 0, 1), tip + Vector3(-1, 2, -1)],
			[1.9, 1.45, 0.2], [COLD, Color("b9f8ff"), INLAY], 0.56, uv)
	# 外展拇指有独立的鱼际与反勾末节。
	_bone([Vector3(-4, 44, 0), Vector3(-12, 51, 0), Vector3(-22, 58, 2), Vector3(-26, 68, 3), Vector3(-23, 75, -1)],
		[5, 5.5, 4, 3, 1.15], [COLD, BONE, COLD, BONE, BONE], 0.79)
	_bone([Vector3(-4, 4, 6), Vector3(1, 13, 5.7), Vector3(-3, 19, 4.8), Vector3(-1, 25, 4.7)],
		[1.4, 1.2, 0.97, 0.4], [INLAY, INLAY, INLAY, INLAY])
	_bone([Vector3(0, 46, 4), Vector3(0, 52, 6), Vector3(-1, 59, 5)],
		[0.5, 3.4, 0.4], [INLAY, INLAY, INLAY], 0.62)
	_st.generate_normals()
	return _st.commit()


func _bone(path: Array[Vector3], widths: Array, colors: Array, depth: float = 1.0, uv: Vector2 = Vector2.ZERO) -> void:
	var previous := PackedVector3Array()
	_st.set_uv(uv)
	for i in path.size():
		var center := path[i]
		var axis := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var across := Vector3(axis.y, -axis.x, 0).normalized()
		var ring := PackedVector3Array()
		for j in 7:
			var angle := TAU * j / 7.0
			var offset := across * cos(angle) + across.cross(axis) * sin(angle) * depth
			ring.append(center + offset * float(widths[i]))
		for j in 7:
			var k := (j + 1) % 7
			if i > 0:
				_vertex(previous[j], colors[i - 1])
				_vertex(ring[k], colors[i])
				_vertex(ring[j], colors[i])
				_vertex(previous[j], colors[i - 1])
				_vertex(previous[k], colors[i - 1])
				_vertex(ring[k], colors[i])
			if i == 0 or i == path.size() - 1:
				_vertex(center, colors[i])
				_vertex(ring[k if i == 0 else j], colors[i])
				_vertex(ring[j if i == 0 else k], colors[i])
		previous = ring


func _vertex(p: Vector3, tint: Color) -> void:
	_st.set_color(tint)
	_st.add_vertex(Vector3(p.x, p.z, -p.y) * 0.01)
