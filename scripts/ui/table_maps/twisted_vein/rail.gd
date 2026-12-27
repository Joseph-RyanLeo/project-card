extends RefCounted

## 从收藏侧向右上量距，断裂处内外两轨各自翘起，枕木、轨头和道钉合并绘制。
## 坐标为桌面逻辑像素，离地高度为厘米。最高点低于抽屉底部。
const GAUGE := 32.0 # 轨心距的一半
const OAK := Color("915333")
const IRON := Color("566277")
const EDGE := Color("bfc5cb")
const RUST := Color("c78148")
var _path := Curve2D.new()
var _st := SurfaceTool.new()


func bake() -> ArrayMesh:
	_path.add_point(Vector2(-65, 1088), Vector2.ZERO, Vector2(164, -24))
	_path.add_point(Vector2(345, 874), Vector2(-138, 86), Vector2(190, -118))
	_path.add_point(Vector2(992, 605), Vector2(-275, 153), Vector2(119, -66))
	_path.add_point(Vector2(1183, 292), Vector2(0, 115))
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var total := _path.get_baked_length()
	for i in range(0, int(total - 6), 32):
		if i > 132 and i < 222: continue
		var center := _path.sample_baked(i)
		var direction := _tangent(i).rotated(0.043 * sin(i * 3.17))
		_sleeper(center, direction, i)
	# 掉在断轨之间的枕木转过角度，旁边散着一截劈断的短木。
	_beam(Vector2(96, 1056), Vector2(0.87, 0.49), 29, 5, 1, 5.6, OAK)
	_beam(Vector2(124, 992), Vector2(0.08, 0.99), 13, 4.5, 1, 4, OAK.darkened(0.29))
	for side: float in [-1.0, 1.0]:
		var snapped := 148.0 if side > 0.0 else 136.0
		var broken := 210.0 if side > 0.0 else 189.0
		_rail(side, 0.0, snapped, 1.0)
		_rail(side, broken, total, -1.0)
	_buffer()
	_st.generate_normals()
	return _st.commit()


func _buffer() -> void:
	# 上端是嵌在矿口的止轮木，左右卡箍包住轨头。下端才是没有挡块的断轨。
	var p := _path.sample_baked(_path.get_baked_length())
	_beam(p + Vector2(0, -6), Vector2.RIGHT, 52, 10.5, 0.7, 9.0, OAK.darkened(0.24))
	_beam(p, Vector2.RIGHT, 49, 7.5, 9.0, 15.0, OAK.lightened(0.13))
	_beam(p + Vector2(0, 6), Vector2.RIGHT, 46.5, 1.4, 15.0, 15.4, OAK.darkened(0.18))
	for sign_value: float in [-1.0, 1.0]:
		var seat := p + Vector2(sign_value * GAUGE, 0.0)
		_beam(seat, Vector2.UP, 13.5, 7.3, 4.0, 16.5, IRON.darkened(0.25))
		_beam(seat, Vector2.UP, 6.3, 5.0, 16.5, 17.9, RUST)
		_beam(seat, Vector2(0.71, 0.71), 2.5, 2.5, 17.9, 18.7, EDGE)
		for j in 3:
			var chevron := p + Vector2(sign_value * (3.5 + j * 7.0), -1)
			_beam(chevron, Vector2(0.68 * sign_value, -0.73), 5.4, 1.9, 15.0, 15.9, Color("e9ba61"))


func _tangent(distance: float) -> Vector2:
	return (_path.sample_baked(distance + 4.0) - _path.sample_baked(distance - 4.0)).normalized()


func _sleeper(center: Vector2, along: Vector2, index: int) -> void:
	var axis := along.orthogonal()
	var wood := OAK.lightened(0.085 * sin(index * 1.1) + 0.07)
	_beam(center, axis, 46.5 + 2.0 * cos(index), 6.4, 0.7, 5.7, wood)
	# 木纹和黄铜道钉的宽度在原生机位仍有一至三像素。
	_beam(center + along * 2.3, axis.rotated(0.026), 32, 0.7, 5.7, 5.92, wood.darkened(0.42))
	for side: float in [-1.0, 1.0]:
		var seat := center + axis * GAUGE * side
		_beam(seat, along, 5.7, 8.8, 5.7, 6.9, IRON.darkened(0.39))
		for sign_value: float in [-1.0, 1.0]:
			_beam(seat + axis * sign_value * 6.4, along.rotated(0.4), 1.6, 1.6, 6.9, 8.3, RUST.lightened(0.19))


func _rail(side: float, start: float, end: float, broken_end: float) -> void:
	var last := PackedVector3Array()
	var steps := ceili((end - start) / 12.0)
	for i in steps + 1:
		var d := lerpf(start, end, float(i) / steps)
		var gap := end - d if broken_end > 0.0 else d - start
		var twist := 1.0 - smoothstep(0.0, 31.0, gap)
		var axis := _tangent(d).orthogonal()
		var center := _path.sample_baked(d) + axis * side * (GAUGE + twist * (9.0 if broken_end > 0.0 else -10.0))
		var lift := twist * (6.4 if side * broken_end > 0.0 else -3.6)
		var cross_section := PackedVector3Array()
		for offset in [Vector2(-4.5, 5.9), Vector2(-2.4, 7.1), Vector2(-3.6, 10), Vector2(-2, 11.3), Vector2(2.7, 11.3), Vector2(3.5, 9.7), Vector2(2.2, 7.2), Vector2(4.5, 5.9)]:
			var point := center + axis * float(offset.x)
			if is_zero_approx(gap):
				point += _tangent(d) * broken_end * (offset.x + 1.8 * sin(offset.y * 3.0))
			cross_section.append(_lift(point, offset.y + lift))
		if i > 0:
			var finishes := [RUST.darkened(0.31), IRON.darkened(0.4), EDGE, IRON.lightened(0.12), IRON, IRON.darkened(0.65), IRON.darkened(0.48)]
			for j in finishes.size():
				_quad(last[j], cross_section[j], cross_section[j + 1], last[j + 1], finishes[j])
		if i == 0 or i == steps:
			for j in range(1, cross_section.size() - 1):
				_tri(cross_section[0], cross_section[j], cross_section[j + 1], RUST)
		last = cross_section


func _beam(center: Vector2, axis: Vector2, half_length: float, half_width: float, low: float, high: float, tint: Color) -> void:
	var along := axis * half_length
	var across := axis.orthogonal() * half_width
	var a := center - along - across
	var b := center + along - across
	var c := center + along + across
	var d := center - along + across
	_quad(_lift(a, high), _lift(b, high), _lift(c, high), _lift(d, high), tint)
	if high - low < 0.4: return
	var ring := [a, b, c, d]
	for i in 4:
		var p: Vector2 = ring[i]
		var q: Vector2 = ring[(i + 1) % 4]
		_quad(_lift(p, low), _lift(q, low), _lift(q, high), _lift(p, high), tint.darkened(0.31))


func _lift(p: Vector2, height: float) -> Vector3:
	return Vector3(p.x, height, p.y)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	_tri(a, b, c, tint)
	_tri(a, c, d, tint)


func _tri(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	_st.set_color(tint)
	_st.add_vertex(a)
	_st.add_vertex(c)
	_st.add_vertex(b)
