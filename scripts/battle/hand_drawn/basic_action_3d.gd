extends MeshInstance3D

## 四种行动逐姿势重画封闭曲面。缓存只含局部几何，不含路径、时钟或实例颜色。
const INK = preload("res://shaders/basic_action_3d.gdshader")
const POSES := 48 # 每阶段的姿势数，约每5毫秒换形，避免低帧率跳动
const LAUNCH := .24 # 发出上限；短程按真实抵达时刻压缩
const LIFE := .24 # 命中后的完整收尾秒数
const PALETTES := {
	&"ranged_attack": [Color("e9a52c"), Color("fff2b6"), Color("ef783a")],
	&"magic_attack": [Color("9453ed"), Color("ffd7ff"), Color("f373d6")],
	&"heal_action": [Color("30c883"), Color("eeffd1"), Color("a9e755")],
	&"defense_action": [Color("299eb7"), Color("fff0ba"), Color("73dce3")],
}
static var _cache := {}
var kind: StringName
var hit: bool
var ink := ShaderMaterial.new()


func _init(action: StringName, anchor: Vector2, direction: Vector2, impact := false) -> void:
	kind = action
	hit = impact
	position = Vector3(anchor.x, -anchor.y, 0)
	# 花芽向上生长，出手的盾尖始终朝下。受击的光棱跟着来路旋转。
	var upright := kind == &"heal_action" or (kind == &"defense_action" and not hit)
	rotation.z = 0.0 if upright else -direction.angle()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ink.shader = INK
	set_palette(PALETTES[kind])
	material_override = ink
	hide()


func set_palette(colors: Array) -> void:
	# 供整体染色统一入口调用：主体、侧刃、碎片独立，不改共享姿势缓存。
	for i: int in 3:
		ink.set_shader_parameter(["body_color", "edge_color", "fragment_color"][i], colors[i])


func sample(seconds: float, delay: float) -> float:
	var duration := LIFE if hit else minf(LAUNCH, delay * .78)
	var t := seconds / maxf(.001, duration)
	visible = t >= 0 and t < 1
	if visible:
		var frame := mini(POSES - 1, floori(t * POSES))
		var id := "%s:%s:%d" % [kind, hit, frame]
		if not _cache.has(id): _cache[id] = _pose(kind, hit, float(frame) / (POSES - 1))
		mesh = _cache[id]
	return smoothstep(.22, .56, t)


class Brush:
	# 每个姿势沿用相同的八边截面。两圈间的三角形只取决于首顶点，裂口仍逐段判断。
	static var _joins: Array[PackedInt32Array] = []
	static var _cosines := PackedFloat64Array()
	static var _sines := PackedFloat64Array()
	var vertices := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var indices := PackedInt32Array()
	var contact := false

	static func _static_init() -> void:
		for j: int in 8:
			var angle := TAU * j / 8
			_cosines.append(cos(angle))
			_sines.append(sin(angle))

	static func _join(first: int) -> PackedInt32Array:
		var ring := first / 8
		while _joins.size() <= ring:
			var start := _joins.size() * 8
			var faces := PackedInt32Array()
			for j: int in 8:
				var a := start + j
				var b := start + (j + 1) % 8
				faces.append_array([a,b,a+8,b,b+8,a+8])
			_joins.append(faces)
		return _joins[ring]

	func stroke(path: PackedVector3Array, width: float, role: int, age: float, bias := .5) -> void:
		# 截面绕切向扭转，非共面中心线带真实厚度。裂口删去整段面，内层不会补满。
		# 发出时笔锋向前展开。命中第一格已有实形，碎段沿各自的切线向外翻。
		var lead := 1.0 if contact else smoothstep(.0, .25, age)
		var erosion := smoothstep(.42, .98, age)
		var cut_a := .3 + .13 * bias
		var cut_b := .77 + .08 * sin(bias * 6.0 + role)
		var gap_a := erosion * .12
		var gap_b := maxf(0, erosion - .3) * .15
		for i: int in path.size():
			var t := float(i) / (path.size() - 1)
			var tangent := (path[mini(i+1,path.size()-1)] - path[maxi(0,i-1)]).normalized()
			var across := Vector3.BACK.cross(tangent).normalized()
			var depth := tangent.cross(across).normalized()
			var turn := .38 * sin(t * 4.8 + bias * 3)
			var axis := across * cos(turn) + depth * sin(turn)
			var thick := depth * cos(turn) - across * sin(turn)
			var belly := pow(maxf(.002, sin(PI * t)), .65) * lerpf(.62, 1.35, smoothstep(bias-.2,bias+.3,t))
			var split := absf(t - cut_a) < gap_a or absf(t - cut_b) < gap_b
			var taper := smoothstep(-.01, .11, minf(absf(t - cut_a) - gap_a, absf(t - cut_b) - gap_b))
			var w := width * belly * (1.0 - smoothstep(.63, 1, age)) * lerpf(1.0, taper, erosion)
			w *= 1.0 - smoothstep(lead, lead + .18, t)
			var drift := (tangent * (4.0 + 7.0 * t) + across * (role - 1) * 2.8) * erosion
			var center := path[i] + drift
			if i < path.size()-1 and not split:
				indices.append_array(_join(vertices.size()))
			for j: int in 8:
				vertices.append(center + axis * _cosines[j] * w + thick * _sines[j] * w * .26)
				# 传几何坐标而非颜色。UV 给出截面位置与笔画类别，UV2 记录笔长和时间。
				uv.append(Vector2(_cosines[j], role))
				uv2.append(Vector2(t, age))

	func curve(a: Vector3, b: Vector3, c: Vector3, d: Vector3, width: float, role: int, age: float, bias := .5) -> void:
		var path := PackedVector3Array()
		for i: int in 29:
			var u := float(i)/28
			path.append(a*pow(1-u,3)+b*3*u*pow(1-u,2)+c*3*u*u*(1-u)+d*u*u*u)
		stroke(path,width,role,age,bias)

	func finish() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
		arrays[Mesh.ARRAY_INDEX] = indices
		var result := ArrayMesh.new()
		if not vertices.is_empty(): result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return result


static func _pose(action: StringName, impact: bool, t: float) -> ArrayMesh:
	var b := Brush.new()
	b.contact = impact
	match action:
		&"ranged_attack": _bow(b, t, impact)
		&"magic_attack": _spell(b, t, impact)
		&"heal_action": _flower(b, t, impact)
		&"defense_action": _shield(b, t, impact)
	return b.finish()


static func _bow(b: Brush, t: float, impact: bool) -> void:
	var snap := smoothstep(.18,.42,t)
	if not impact:
		var pull := sin(PI * minf(1,t/.42)) * 17
		# 上短下长的反曲弓，两端真正回勾；弦先回弹，弓腹迟一拍。
		b.curve(Vector3(2,34,-5),Vector3(30,47,2),Vector3(22,8,8),Vector3(9,-2,3),5,0,t)
		b.curve(Vector3(9,-2,3),Vector3(28,-22,9),Vector3(15,-51,-5),Vector3(-1,-39,-7),6,0,t,.7)
		b.curve(Vector3(2,34,-5),Vector3(-pull,17,2),Vector3(-pull,-16,2),Vector3(-1,-39,-7),1.2,1,t)
		var tip := Vector3(39 + snap * 24, 0, 11)
		b.curve(Vector3(-22,0,4),Vector3(-10-pull,1,5),Vector3(15+snap*19,0,7),tip,3,1,t)
		for s: int in [-1, 1]:
			b.curve(tip - Vector3(18, s * 8, 4), tip - Vector3(11, s * 3, 2),
				tip - Vector3(7, s * 4, 0), tip, 2.7, 2, t)
	else:
		# 接触是窄穿刺，晚到羽闪沿来路翻折，不画圆形爆炸。
		b.curve(Vector3(-29+t*15,0,-2),Vector3(-5,2,8),Vector3(17,0,4),Vector3(31+t*16,0,0),3.8,1,t)
		for s: int in [-1,1]:
			b.curve(Vector3(7,0,3),Vector3(-4,s*10,10),Vector3(-19,s*16,-2),Vector3(-12-t*9,s*24,0),3.2,2,t)


static func _spell(b: Brush, t: float, impact: bool) -> void:
	if not impact:
		# 咒页两条不同曲率的翻边穿过近远面；尾端收回内侧，保留卷心空洞。
		for i: int in 2:
			var path := PackedVector3Array()
			var flip := smoothstep(.05,.5,t)
			for j: int in 45:
				var u := float(j)/44
				var angle := -.7 + u*4.9 + i*2.7 + flip*.55
				var r := lerpf(34.0,9.0,u) * (.65+.35*flip)
				path.append(Vector3(cos(angle)*r,sin(angle)*r*.82,sin(angle*1.3+i)*12))
			b.stroke(path,7.8-i*2, i, t, .65)
	else:
		# 星裂以三条长短错开的裂隙打开，非等角放射。
		for i: int in 3:
			var a: float = [-.18,1.36,3.72][i]
			var ray := Vector3(cos(a),sin(a),.12)
			var side := Vector3(-sin(a),cos(a),.1)
			var reach: float = [31.0,23.0,18.0][i] * (.6+.4*smoothstep(0,.3,t))
			b.curve(-ray*7,side*5+Vector3(0,0,8),ray*reach*.6-side*4,ray*reach,3.8-i*.6,1 if i==0 else 2,clampf(t-i*.09,0,1))


static func _flower(b: Brush, t: float, impact: bool) -> void:
	# 花瓣从窄芽舒展向上，根留原地；四瓣长度和开拍均不同，不作整团缩放。
	var count := 3 if impact else 4
	for i: int in count:
		var lag := i*.055
		var opening := smoothstep(lag,.46+lag,t)
		var side: float = [-1.0, .76, -.28, 1.2][i]
		var h: float = [25.0, 37.0, 45.0, 16.0][i] * (.62 if impact else 1.0)
		var rise := maxf(0,t-.45)*14
		var unfurl := opening * (23.0 if impact else 31.0)
		b.curve(Vector3(0,-16+rise,0),Vector3(side*4,-9+rise,9+i),
			Vector3(side*(7+unfurl*.6),h+rise-7,6-i*3),Vector3(side*(6+unfurl),h+rise-4,-5),
			(5.2 if impact else 8.0),0 if i%2==0 else 2,clampf(t-lag,0,1),.52)
	b.curve(Vector3(0,-17,0),Vector3(2,0,7),Vector3(-2,15+t*13,5),Vector3(0,29+t*10,0),1.8,1,t)


static func _shield(b: Brush, t: float, impact: bool) -> void:
	if not impact:
		# 两块弯盾从左右滑入，中央脊线晚起；拱面和相扣缺口均在几何中。
		var lock := smoothstep(.04, .4, t)
		var ridge := clampf(t - .12, 0, 1)
		b.curve(Vector3(0, 33, 6), Vector3(0, 14, 20), Vector3(0, -19, 19),
			Vector3(0, -37, 5), 5.2 * lock, 1, ridge, .32)
		for s: int in [-1, 1]:
			var gap := (1.0 - lock) * 12
			var age := clampf(t - (.045 if s == 1 else 0.0), 0, 1)
			# 肩缘先落，侧面由肩部向下扣紧，左右各留一道透出卡面的狭缝。
			var corner := Vector3(s * (31 + gap), 23, -3)
			b.curve(Vector3(s * gap, 32, 8), Vector3(s * (9 + gap), 25, 9),
				Vector3(s * (22 + gap), 22, 4), corner, 5.7, 1, age, .32)
			b.curve(corner, Vector3(s * (25 + gap), 0, 10), Vector3(s * (30 + gap), -13, 7),
				Vector3(s * gap, -37, 0), 9.4, 0, age, .28)
			b.curve(Vector3(s * (22 + gap), 19, 4), Vector3(s * (13 + gap), 9, 15),
				Vector3(s * (19 + gap), -9, 13), Vector3(s * gap, -28, 7), 6, 0, age, .27)
			b.curve(Vector3(0, 6, 16), Vector3(s * 7, 14, 18), Vector3(s * 11, 13, 16),
				Vector3(s * 19, 13, 12), 2.4 * lock, 2, ridge)
	else:
		# 格挡光棱：侧向受压后沿两条斜面卸力，中间留空。
		for s: int in [-1,1]:
			var push := smoothstep(0,.3,t)*8
			b.curve(Vector3(-8-push,s*20,-4),Vector3(7-push,s*15,12),
				Vector3(12-push,s*4,14),Vector3(4-push,s*1,0),4,1,t)
			b.curve(Vector3(5,s*7,5),Vector3(13+t*10,s*10,8),Vector3(19+t*13,s*17,1),Vector3(24+t*14,s*21,-3),2.2,2,clampf(t-.13,0,1))
