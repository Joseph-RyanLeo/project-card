extends Control

## 书册共用同一副铰链。纸面实时取样原控件，开合、阅读、翻页均在同一三维视口。
const Leaf = preload("res://scripts/ui/book_leaf_3d.gd")
const LEDGER := preload("res://assets/props/book/ledger.glb")
const SCRAP := preload("res://shaders/book_scrap.gdshader")
const PAPER := preload("res://shaders/book_spread.gdshader")
const STACK := preload("res://shaders/book_stack.gdshader")
const CANVAS := Vector2(1280, 720) # 局外两本书共用的逻辑画布，不计伸出封面的书签
const CENTER := CANVAS * 0.5 # 封皮、纸面与翻页轴共用的书脊中点
const MODEL_PX := 0.0005 # 建模时每像素对应的米数
const HALF_SIZE := Vector2(573, 612) # 模型单侧书封尺寸
const SURFACE := 0.25 # 原稿离纸叠顶层的距离，避免深度冲突
const HINGE := 36.0 # 书脊转轴距封底的像素数
const CAMERA_DISTANCE := 4300.0 # 垂直俯视时的透视距离，控制翻起时外边的放大率
const ARRIVAL := 0.24 # 闭合的书从下沿入画的秒数
const RELEASE := 0.17 # 搭扣独立翻起的秒数
const SWING := 0.34 # 硬封沿书脊转到左侧的秒数
const SETTLE := 0.32 # 落桌后回弹直至静止的秒数
const REBOUND := 0.58 # 第一次反弹角度的上界，单位为弧度
const CLOSE := 0.23 # 回收左半本的秒数
const DEPART := 0.20 # 扣紧后离开屏幕的秒数
const REST_ANGLE := Vector3(-0.29, -0.018, 0.12) # 合起时稍微斜放，露出下面和右边的纸层
const BUCKLE_HEIGHT := 78.0 # 与 Blender 中扣舌转轴对齐，单位为建模像素
const BUCKLE_TUCK := 63.0 # 旋到右侧后沿书口收下的距离
const TANNED := {"Cordovan": Color("64412c"), "Raised_hide": Color("845234"), "Oxblood": Color("412518")} # 规则书棕色皮革

var spread: Control
var dim: ColorRect
var animating := false
var _paper: Rect2
var _stack_margin := Vector2(18, 0) # 完全展开时沿左右书口和下沿露出的纸叠宽度
var _input_surface: SubViewportContainer
var _snapshot: SubViewport
var _dim_alpha: float
var _brown: bool
var _view: SubViewport
var _model: Node3D
var _lid: Node3D
var _buckle: Node3D
var _band: Node3D
var _front: ShaderMaterial
var _right: ShaderMaterial
var _screen: TextureRect
var _boards: Array[MeshInstance3D] = []
var _stack_inks: Array[ShaderMaterial] = []
var _scraps: Array[MeshInstance3D] = []
var _leaves: Array[Leaf] = []
var _travel := 0.0


func setup(cover_size: Vector2, left_page: Rect2, dim_alpha: float, brown := false) -> void:
	name = "BookCoverTransition"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim_alpha = dim_alpha
	_paper = left_page
	_brown = brown
	if brown: _stack_margin.x = 16.0 # 规则书的原稿书口略窄
	dim = ColorRect.new()
	dim.name = "BookDim"
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, dim_alpha)
	# 容器只负责原生鼠标、键盘与弹窗路由，图像只在下面的三维纸面显示一次。
	_input_surface = SubViewportContainer.new()
	_input_surface.name = "BookInput"
	_input_surface.self_modulate = Color.TRANSPARENT
	_input_surface.mouse_force_pass_scroll_events = false
	add_child(_input_surface)
	_prepare(cover_size, _input_surface)


func _prepare(cover_size: Vector2, canvas_host: Node) -> void:
	_snapshot = SubViewport.new()
	_snapshot.name = "SpreadTexture"
	_snapshot.disable_3d = true
	_snapshot.transparent_bg = true
	_snapshot.size = Vector2i(size)
	_snapshot.gui_embed_subwindows = true
	_snapshot.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	canvas_host.add_child(_snapshot)
	spread = Control.new()
	spread.name = "OpenSpread"
	spread.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spread.theme = get_parent_control().theme
	_snapshot.add_child(spread)
	spread.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view = SubViewport.new()
	_view.name = "LedgerStage"
	_view.size = _snapshot.size
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.gui_disable_input = true
	add_child(_view)
	_screen = TextureRect.new()
	_screen.name = "BoundBook"
	_screen.texture = _view.get_texture()
	_screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_screen)
	_light_stage()
	_bind_model(_snapshot.get_texture(), cover_size)
	_turn(PI)
	_unfasten(1.0)
	visibility_changed.connect(_sync_rendering)
	_sync_rendering()


func _sync_rendering() -> void:
	var active := is_visible_in_tree() and _screen.visible
	var mode := _paint_mode() if active else SubViewport.UPDATE_DISABLED
	_snapshot.render_target_update_mode = mode
	_view.render_target_update_mode = mode


func _paint_mode() -> SubViewport.UpdateMode:
	# 局外卡袋有持续扫光，设置页含弹窗，都需要实时合成。
	return SubViewport.UPDATE_ALWAYS


func _light_stage() -> void:
	var camera := Camera3D.new()
	camera.position.y = (CAMERA_DISTANCE + SURFACE) * MODEL_PX
	camera.rotation.x = -PI * 0.5
	camera.fov = rad_to_deg(2.0 * atan(size.y * 0.5 / CAMERA_DISTANCE))
	camera.near = 1.0 # 收紧深度范围，避免金箔与压纹重叠闪烁
	camera.far = 4.0
	_view.add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-54, -35, 0)
	light.light_color = Color("fff1dc")
	light.light_energy = 0.97 # 左上主光在转动时掠过铜扣
	_view.add_child(light)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ffe6d8")
	env.ambient_light_energy = 0.52 # 皮革暗部的环境光
	camera.environment = env


func _bind_model(texture: Texture2D, cover_size: Vector2) -> void:
	_model = LEDGER.instantiate()
	_view.add_child(_model)
	_lid = _model.get_node("CoverHinge")
	_buckle = _model.get_node("ClaspHinge")
	_band = _model.get_node("ClaspBand")
	for piece: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		for index: int in piece.mesh.get_surface_count():
			var mat := piece.get_active_material(index) as StandardMaterial3D
			if TANNED.has(mat.resource_name):
				var leather := ShaderMaterial.new()
				leather.shader = preload("res://shaders/book_leather.gdshader")
				leather.set_shader_parameter("dye", TANNED[mat.resource_name] if _brown else mat.albedo_color)
				piece.set_surface_override_material(index, leather)
	var ratio := cover_size / Vector2(2.0, 1.0) / HALF_SIZE
	_model.scale = Vector3(ratio.x, 1.0, ratio.y)
	_bind_stack(_model.get_node("BackLeaves"), false, ratio)
	_bind_stack(_lid.get_node("FrontLeaves"), true, ratio)
	_right = _face(texture, false, ratio)
	_front = _face(texture, true, ratio)


func _bind_stack(leaves: MeshInstance3D, left: bool, ratio: Vector2) -> void:
	var bounds := leaves.get_aabb()
	leaves.scale.z = _paper.size.y * MODEL_PX / (bounds.size.z * ratio.y)
	var depth := Vector2(bounds.position.y, bounds.end.y)
	var width := bounds.end.x * ratio.x / MODEL_PX
	var perspective := 1.0 + (bounds.size.y / MODEL_PX + SURFACE) / CAMERA_DISTANCE
	var outer := (_paper.size.x + _stack_margin.x) * perspective
	for i: int in leaves.mesh.get_surface_count():
		var mat := leaves.get_active_material(i) as StandardMaterial3D
		var ink := ShaderMaterial.new()
		ink.shader = STACK
		ink.set_shader_parameter("dye", mat.albedo_color)
		ink.set_shader_parameter("depth_range", depth if left else Vector2(depth.y, depth.x))
		ink.set_shader_parameter("edge_scale", Vector2(_paper.size.x, outer) / width)
		if _stack_margin.y > 0.0:
			# 远离相机的纸层会缩短，补回透视差，使下沿保留原稿纸叠厚度。
			ink.set_shader_parameter("foot_scale", (perspective * (1.0 + 2.0 * _stack_margin.y / _paper.size.y)) - 1.0)
		leaves.set_surface_override_material(i, ink)
		_stack_inks.append(ink)


func _face(texture: Texture2D, left: bool, ratio: Vector2) -> ShaderMaterial:
	# 用书脊切分整幅画布，纸外的签和顶栏也在原坐标，不裁在皮封边缘。
	var width := size.x * 0.5
	var face := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(width, size.y) / ratio * MODEL_PX
	face.mesh = quad
	var ink := ShaderMaterial.new()
	ink.shader = PAPER
	ink.set_shader_parameter("spread", texture)
	ink.set_shader_parameter("region", Vector2(0.0 if left else 0.5, 0.5))
	ink.set_shader_parameter("left_page", left)
	ink.set_shader_parameter("page_width", _paper.size.x)
	face.material_override = ink
	# 模型局部 Y 向上、Z 向屏幕下方。左页印在封面的内侧，展开后字正读。
	face.basis = Basis(Vector3.LEFT if left else Vector3.RIGHT, Vector3.FORWARD, Vector3.DOWN if left else Vector3.UP)
	face.position = Vector3(width * 0.5 / ratio.x, -SURFACE if left else HINGE + SURFACE, 0) * MODEL_PX
	(_lid if left else _model).add_child(face)
	_boards.append(face)
	return ink


func _place(arrival: float) -> void:
	_travel = 1.0 - arrival
	_pose()
	dim.color.a = _dim_alpha * arrival


func _pose() -> void:
	var tilt := 1.0 - smoothstep(0.0, PI * 0.22, _lid.rotation.z)
	# 倾斜的上角给画框留边，书扣翻开后右半本固定在原稿位置。
	_model.position = Vector3(-_travel * 95.0 - 24.0 * tilt, -HINGE, _travel * size.y + 9.0 * tilt) * MODEL_PX
	_model.rotation = REST_ANGLE * tilt + Vector3(-0.12, 0.08, 0.06) * _travel


func _unfasten(value: float) -> void:
	_buckle.rotation.z = -value * 1.49 * PI
	var height := BUCKLE_HEIGHT - BUCKLE_TUCK * smoothstep(0.55, 1.0, value)
	_buckle.position.y = height * MODEL_PX
	_band.scale.y = height / BUCKLE_HEIGHT


func _turn(angle: float) -> void:
	_lid.rotation.z = angle
	_pose()
	_front.set_shader_parameter("angle", angle)
	_right.set_shader_parameter("angle", angle)
	for ink: ShaderMaterial in _stack_inks:
		ink.set_shader_parameter("opening", smoothstep(0.0, PI * 0.9, angle))
	for cutout: MeshInstance3D in _scraps:
		var ink := cutout.material_override as ShaderMaterial
		ink.set_shader_parameter("cover_angle", angle)
		(ink.next_pass as ShaderMaterial).set_shader_parameter("cover_angle", angle)


func _swing(t: float) -> void:
	# 开始提起较慢，越过中线后仍留有落桌速度。
	_turn(PI * t * t * (2.5 - 1.5 * t))


func _settle(t: float) -> void:
	_turn(PI - REBOUND * absf(sin(t * TAU)) * (1.0 - t) ** 2)


func animate(opening: bool) -> void:
	if animating: return
	animating = true
	spread.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_screen.show()
	_input_surface.show()
	_sync_rendering()
	var start := 0.0 if opening else 1.0
	_place(start)
	_unfasten(start)
	_turn(PI * start)
	var motion := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	if opening:
		motion.tween_method(_place, 0.0, 1.0, ARRIVAL).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		motion.tween_method(_unfasten, 0.0, 1.0, RELEASE).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		motion.tween_method(_swing, 0.0, 1.0, SWING)
		motion.tween_method(_settle, 0.0, 1.0, SETTLE)
	else:
		motion.tween_method(_turn, PI, 0.0, CLOSE).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		motion.tween_method(_unfasten, 1.0, 0.0, RELEASE * 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		motion.tween_method(_place, 1.0, 0.0, DEPART).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await motion.finished
	_screen.visible = opening
	_input_surface.visible = opening
	_sync_rendering()
	spread.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	animating = false


func turn_pages(curl: CollectionPageCurl) -> void:
	var stack := Node3D.new()
	curl.spatial = stack
	stack.name = "TurningLeaves"
	stack.scale = Vector3.ONE * MODEL_PX
	var origin := Vector2(_paper.end.x, _paper.position.y) - size * 0.5
	stack.position = Vector3(origin.x, SURFACE + (2.5 if _brown else 0.2), origin.y) * MODEL_PX
	_view.add_child(stack)
	_leaves.clear()
	for index: int in curl._leaf_count:
		var leaf := Leaf.new()
		stack.add_child(leaf)
		leaf.bind(curl, index)
		_leaves.append(leaf)
	var update := func(_progress: float):
		var shadows := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
		for i: int in _leaves.size():
			_leaves[i].pose()
			shadows[i] = _leaves[i].shadow
		_cast_shadows(shadows)
	curl.progress_changed.connect(update)
	update.call(0.0)
	curl.tree_exiting.connect(func():
		_leaves.clear()
		stack.hide()
		stack.queue_free()
		_cast_shadows(null), CONNECT_ONE_SHOT)


func _cast_shadows(shadows: Variant) -> void:
	_front.set_shader_parameter("shadows", shadows)
	_right.set_shader_parameter("shadows", shadows)
	for ink: ShaderMaterial in _stack_inks:
		ink.set_shader_parameter("shadows", shadows)
	# 静止页上凸起的纸条和底衬也要接住同一片投影。
	for slip: MeshInstance3D in _scraps:
		var ink := slip.material_override as ShaderMaterial
		ink.set_shader_parameter("shadows", shadows)
		(ink.next_pass as ShaderMaterial).set_shader_parameter("shadows", shadows)


func mount_scraps(content: Control, curl: CollectionPageCurl, paper: Texture2D, outline: Texture2D) -> void:
	for item: MeshInstance3D in _scraps:
		item.hide()
		item.queue_free()
	_scraps.clear()
	for control: Control in content.find_children("*", "Control", true, false):
		if not control.has_meta("book_scrap") or not control.is_visible_in_tree(): continue
		var bounds := control.get_global_rect()
		if curl:
			var clipped := control.get_parent_control()
			while clipped and not clipped.clip_contents:
				clipped = clipped.get_parent_control()
			if not clipped or not clipped.get_global_rect().encloses(bounds): continue
		var moving := curl != null and control.get_viewport() == curl._faces
		var page_index := 0
		var left := bounds.get_center().x < _paper.end.x
		var origin := _paper.position + Vector2(0.0 if left else _paper.size.x, 0)
		if moving:
			page_index = floori(bounds.get_center().x / _paper.size.x)
			if page_index not in [0, 1]: continue
			origin = Vector2(_paper.size.x * page_index, 0)
			left = (page_index == 0) == (curl._direction < 0)
		# 副本包含左右两栏控件，先剔除裁切框外的另一栏。
		if not Rect2(origin, _paper.size).encloses(bounds): continue
		var slip := MeshInstance3D.new()
		slip.name = "PaperSlip"
		var grid := PlaneMesh.new()
		grid.subdivide_width = CollectionPageCurl.STRIPS - 1
		grid.subdivide_depth = 6 # 纵向分段表现右下角翘起
		grid.size = bounds.size
		slip.mesh = grid
		slip.extra_cull_margin = _paper.size.x
		var ink := ShaderMaterial.new()
		ink.shader = SCRAP
		ink.set_shader_parameter("text_layer", control.get_viewport().get_texture())
		ink.set_shader_parameter("outline", outline)
		ink.set_shader_parameter("paper", paper)
		ink.set_shader_parameter("left", left)
		ink.set_shader_parameter("page_size", _paper.size)
		ink.set_shader_parameter("source", Vector4(bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y))
		ink.set_shader_parameter("on_page", bounds.position - origin)
		ink.set_shader_parameter("half_width", CENTER.x)
		ink.set_shader_parameter("moving", moving)
		var backing := ink.duplicate() as ShaderMaterial
		backing.set_shader_parameter("backing", true)
		ink.next_pass = backing
		slip.material_override = ink
		if moving:
			var leaf := _leaves[0 if page_index == 0 else -1]
			leaf.add_child(slip)
			leaf.register_material(ink)
			leaf.register_material(backing)
		else:
			var board := _boards[int(left)]
			board.add_child(slip)
			var center := Vector2(CENTER.x * (0.5 if left else 1.5), CENTER.y)
			var delta := bounds.get_center() - center
			var ratio := _model.scale
			slip.scale = Vector3(1.0 / ratio.x, 1.0 / ratio.z, 1.0) * MODEL_PX
			slip.position = Vector3(delta.x, -delta.y, 0) * slip.scale
			_scraps.append(slip)
	for leaf: Leaf in _leaves: leaf.pose()


func occlude_scraps(popup: PopupMenu) -> void:
	# 弹窗已经合成在实时贴图上，暂时让出与之重叠的凸起区域。
	var area := Rect2(popup.position, popup.size)
	for slip: MeshInstance3D in _scraps:
		var ink := slip.material_override as ShaderMaterial
		var source: Vector4 = ink.get_shader_parameter("source")
		var bounds := Rect2(source.x, source.y, source.z, source.w).grow(5.0)
		slip.visible = not popup.visible or not bounds.intersects(area)
