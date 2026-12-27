extends Sprite2D

## 旧光带与「潮刃」共用一条三维弹道。网格和材质程序只建一次，每次发射传入各自的路径与颜色。
const Action = preload("res://scripts/battle/hand_drawn/action_ink.gd")
const INK = preload("res://shaders/soul_ribbon_3d.gdshader")
const DENSITY := 2 # 每个逻辑像素用两倍采样，事件网点占 4 个视口像素
const PERIOD := 8 # 事件明暗的逻辑像素周期
const PART_RINGS := [7, 9, 9, 9, 14] # 从尾到头分配 48 段，前锋较宽，多留几圈截面
const SIDES := 12 # 椭圆截面周向的分段数
const MOTES := 7 # 细尾两侧的方粒上限
const IMPACT_SECONDS := .15 # 吸收和最后几颗方粒的最长战斗秒数
const FIELDS := [&"beam_height", &"soul_taper", &"soul_core_width", &"trail_length", &"trail_softness",
	&"flow_speed", &"flow_frequency", &"flow_strength", &"warp_speed", &"warp_frequency",
	&"twirl_frequency", &"warp_strength"]

static var _mesh: ArrayMesh
static var _paint := ShaderMaterial.new()
var view := SubViewport.new()
var body := MeshInstance3D.new()
var ink := ShaderMaterial.new()
var flight_duration: float


static func _build_mesh() -> ArrayMesh:
	# UV.x 标识主形、方粒和短闪，三个部分在一次提交中共用深度和同一组路径数据。
	var vertices := PackedVector3Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	# UV.y 是沿弧线的片段序号。每道接缝两侧的截面初始重合，拉开时没有面跨过裂口。
	for part: int in PART_RINGS.size():
		var rings: int = PART_RINGS[part]
		for i: int in rings + 1:
			var t := float(i) / rings
			var u := lerpf(t, 0.5 - 0.5 * cos(PI * t), 0.55) # 两端加密，给断口留下截面
			if part == PART_RINGS.size() - 1:
				u = 1.0 - pow(1.0 - u, 1.6) # 同样的分段数，前端多留几圈刻画短圆弧
			var first := vertices.size()
			for j: int in SIDES:
				var section := Vector2.from_angle(TAU * j / SIDES)
				vertices.append(Vector3(u, section.x, section.y))
				uv.append(Vector2(0, part))
				if i == rings: continue
				var a := first + j
				var b := first + (j + 1) % SIDES
				indices.append_array([a, b, a + SIDES, b, b + SIDES, a + SIDES])
	# 每颗粒子四角共享三维中心，投影后再展开成事件用的一整格。
	for i: int in MOTES:
		var a := vertices.size()
		for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
			vertices.append(Vector3(corner.x, corner.y, 0))
			uv.append(Vector2(1, i))
		indices.append_array([a,a+1,a+2, a,a+2,a+3])
	# 四尖短闪，凹边按曲线收尖，中心向镜头拱起。
	var center := vertices.size()
	vertices.append(Vector3(0, 0, .3))
	uv.append(Vector2(2, 0))
	for i: int in 32:
		var p := Vector2.from_angle(TAU * i / 32.0)
		p = p * p * p
		vertices.append(Vector3(p.x, p.y, 0))
		uv.append(Vector2(2, 1))
		indices.append_array([center,center+1+i,center+1+(i+1)%32])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func configure(points: PackedVector2Array, profile: Dictionary, head: Color, tail: Color, cast_radius := 0.0, impact_radius := 0.0) -> void:
	if _mesh == null:
		_mesh = _build_mesh()
		_paint.shader = preload("res://shaders/tide_3d.gdshader")
	flight_duration = profile.duration
	var path := Action.track(points)
	var bounds := Rect2(path[0], Vector2.ZERO)
	var frames := PackedVector4Array()
	for i: int in path.size():
		bounds = bounds.expand(path[i])
		var tangent := (path[mini(i+1,Action.STEPS)] - path[maxi(i-1,0)]).normalized()
		frames.append(Vector4(path[i].x, -path[i].y, -tangent.y, -tangent.x))
	# 只对齐透明视口，路径保留亚像素。发出弧的留白只加在起点一侧。
	bounds = bounds.grow(maxf(34, profile.beam_height * .65 + 19))
	if cast_radius > 0.0: bounds = bounds.merge(Rect2(path[0], Vector2.ZERO).grow(cast_radius))
	if impact_radius > 0.0: bounds = bounds.merge(Rect2(path[-1], Vector2.ZERO).grow(impact_radius))
	position = (bounds.position / PERIOD).floor() * PERIOD
	var extent := (bounds.end / PERIOD).ceil() * PERIOD - position
	view.own_world_3d = true
	view.transparent_bg = true
	view.gui_disable_input = true
	view.size = Vector2i(extent) * DENSITY
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = extent.y
	var center := position + extent * .5
	camera.position = Vector3(center.x, -center.y, 256)
	view.add_child(camera)
	ink.shader = INK
	ink.set_shader_parameter("frames", frames)
	ink.set_shader_parameter("head_color", head)
	ink.set_shader_parameter("tail_color", tail)
	ink.set_shader_parameter("density", DENSITY)
	for field: StringName in FIELDS: ink.set_shader_parameter(field, float(profile[field]))
	body.mesh = _mesh
	body.custom_aabb = AABB(Vector3(position.x, -position.y - extent.y, -180), Vector3(extent.x, extent.y, 360))
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.material_override = ink
	view.add_child(body)
	material = _paint
	centered = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	texture = view.get_texture()
	scale = Vector2.ONE / DENSITY
	hide()


func update_visual(progress: float, elapsed: float, impact_delay: float, release := 1.0) -> void:
	var age := elapsed - impact_delay
	visible = elapsed >= 0 and age < IMPACT_SECONDS
	if not visible: return
	ink.set_shader_parameter("release", release)
	ink.set_shader_parameter("travel_progress", progress)
	ink.set_shader_parameter("effect_time", elapsed)
	ink.set_shader_parameter("hit_age", age)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
