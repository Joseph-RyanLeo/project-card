extends ColorRect

signal opened

enum Tier { EASY, HARD, BOSS }

const SHELLS := {
	Tier.EASY: "res://assets/props/battle_reward_chest/easy.glb",
	Tier.HARD: "res://assets/props/battle_reward_chest/hard.glb",
	Tier.BOSS: "res://assets/props/battle_reward_chest/boss.glb",
}
const CONTENTS := {
	Tier.EASY: ["easy_0", "easy_1", "easy_2"],
	Tier.HARD: ["hard_0", "hard_1", "hard_2"],
	Tier.BOSS: ["boss_0", "boss_1", "boss_2"],
}
const JUNK := ["fishbone", "boot", "tankard"]
const MODEL_PATH := "res://assets/props/battle_reward_chest/%s.glb"
const PAINT := preload("res://shaders/battle_reward_chest.gdshader")
const RELIEF := preload("res://scripts/ui/table_relief.gd")
const MAP_IDS := preload("res://scripts/ui/table_lighting.gd").MAP_IDS
const GLOW := preload("res://shaders/battle_reward_glow.gdshader")
const SHADOW := preload("res://shaders/pixel_shadow.tres")
const HIT_SIZE := Vector2(174, 156) # 命中区域贴合关闭的箱身
const VEIL_COLOR := Color(0.04, 0.03, 0.02, 0.72) # 战场上的暗底遮罩
const POP_START_SCALE := 0.72 # 宝箱弹出时的等比起始尺寸
const POP_SECONDS := 0.28 # 宝箱弹出到正常尺寸的时长
const OPEN_SECONDS := 1.05 # 原版在 60 帧下从点击到发奖的实测时长
const LID_SECONDS := 7.0 / 16.0 # 原版第八帧抵达全开的时间
const VIEW_SIZE := Vector2i(208, 288) # 为向后翻起的箱盖和搭扣保留透明空间
const WIDE_VIEW_SIZE := Vector2i(320, 360) # 给胜利箱两侧布景和失败抛物留空间，正交比例不变
const LIGHT_GAIN := [0.38, 0.78, 1.0] # 木、银、金箱各自的反射亮度上限
const THROW_START := 0.20 # 等待箱盖离开抛物路径
const FLIGHT := 0.48 # 到首次触地的时间
const BOUNCE := 0.12 # 回弹后留出四分之一秒静止
const RENDER_SCALE := 2 # 双倍采样，缩回逻辑尺寸时每像素平均四个样本
const PIXELS_PER_METER := 95.5 # 三款共用正交投影，匹配原宝箱的可见尺寸

var tier: Tier
var failed: bool
var version: int
var map_id: String
var _prize: MeshInstance3D
var _junk: MeshInstance3D
var _landing_shadow: Sprite2D
var _camera: Camera3D
var _view: SubViewport
var _lid: MeshInstance3D
var _catch: MeshInstance3D
var _paint: ShaderMaterial
var _glow: ColorRect


func _init(kind: Tier = Tier.EASY, defeat: bool = false, edition: int = -1, current_map: String = "") -> void:
	tier = kind
	failed = defeat
	map_id = current_map if not defeat else ""
	# 仅在弹层构造时抽取。独立生成器不消耗战斗、奖励或全局的随机序列。
	var pool: Array = JUNK if failed else CONTENTS[tier]
	version = RandomNumberGenerator.new().randi_range(0, pool.size() - 1) if edition < 0 else edition
	assert(version < pool.size())


static func tier_for(run: ShortMazeRunState) -> Tier:
	if run.is_boss_day():
		return Tier.BOSS
	# 当前正式阵容只在名称开头标注难度。读取选中时保存的名称，读档不重新查发布表。
	var lineup := String(run.battle_path().get("lineup_name", "")).strip_edges()
	return Tier.HARD if lineup.begins_with("困难") else Tier.EASY


static func create_model(kind: Tier, defeat: bool = false, edition: int = 0, current_map: String = "") -> Node3D:
	# 同一场只加载一个外壳和一件陈设。空箱从不实例化宝物。
	var model := (load(SHELLS[kind]) as PackedScene).instantiate() as Node3D
	var content: String = JUNK[edition] if defeat else CONTENTS[kind][edition]
	var goods := (load(MODEL_PATH % content) as PackedScene).instantiate()
	var item := goods.get_node("Junk" if defeat else "Hoard") as MeshInstance3D
	item.owner = null
	item.reparent(model, false)
	goods.free()
	if defeat:
		item.position.y = 0.46
		item.hide()
	var paint := ShaderMaterial.new()
	paint.shader = PAINT
	paint.set_shader_parameter(&"reveal", 0.0)
	paint.set_shader_parameter(&"samples_per_pixel", float(RENDER_SCALE))
	paint.set_shader_parameter(&"map_kind", MAP_IDS.find(current_map) if not defeat else -1)
	if not defeat and RELIEF.MAPS.has(current_map):
		var base := MeshInstance3D.new()
		base.name = "MapRewardPlinth"
		base.mesh = RELIEF.section_mesh(current_map, "Plinth")
		base.set_meta("map_id", current_map)
		model.add_child(base)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		part.material_override = paint
		if not defeat and part.name in [&"Case", &"Lid"]:
			part.set_instance_shader_parameter(&"shell_tier", kind)
	return model


func _ready() -> void:
	name = "BattleRewardChest"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 4095
	color = VEIL_COLOR
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var button := Button.new()
	button.name = "OpenBattleRewardChestButton"
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.tooltip_text = "打开宝箱"
	button.accessibility_name = "打开宝箱"
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	add_child(button)
	button.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	button.offset_left = -HIT_SIZE.x * 0.5
	button.offset_right = HIT_SIZE.x * 0.5
	button.offset_top = -HIT_SIZE.y * 0.5
	button.offset_bottom = HIT_SIZE.y * 0.5
	button.pivot_offset = HIT_SIZE * 0.5

	_add_shadow(button)
	_add_model(button)
	if not failed:
		_add_glow(button)
	button.pressed.connect(_open.bind(button), CONNECT_ONE_SHOT)
	button.grab_focus()
	button.scale = Vector2.ONE * POP_START_SCALE
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(button, "scale", Vector2.ONE, POP_SECONDS)


func _add_shadow(button: Button) -> void:
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0.0, 0.57, 1.0])
	fade.gradient.colors = PackedColorArray([Color("160d20d9"), Color("170e20a6"), Color("170d2000")])
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(0.5, 0.5)
	fade.fill_to = Vector2(1.0, 0.5)
	fade.width = 196
	fade.height = 74
	var shadow := Sprite2D.new()
	shadow.name = "ChestShadow"
	shadow.material = SHADOW
	shadow.texture = fade
	shadow.position = button.pivot_offset + Vector2(5, 47)
	shadow.rotation = 0.08
	button.add_child(shadow)
	if failed:
		_landing_shadow = shadow.duplicate() as Sprite2D
		_landing_shadow.name = "LandingShadow"
		_landing_shadow.hide()
		button.add_child(_landing_shadow)


func _add_model(button: Button) -> void:
	_view = SubViewport.new()
	_view.name = "ChestViewport"
	_view.world_3d = World3D.new()
	var canvas := WIDE_VIEW_SIZE if failed or RELIEF.MAPS.has(map_id) else VIEW_SIZE
	_view.size = canvas * RENDER_SCALE
	_view.transparent_bg = true
	_view.gui_disable_input = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	button.add_child(_view)

	var model := create_model(tier, failed, version, map_id)
	_lid = model.get_node("Lid")
	_catch = _lid.get_node("Catch")
	_paint = _lid.material_override as ShaderMaterial
	_junk = model.get_node_or_null("Junk")
	_prize = model.get_node_or_null("Hoard/Prize")
	_view.add_child(model)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_camera.size = canvas.x / PIXELS_PER_METER
	_camera.rotation_degrees = Vector3(-24, 21, 0)
	_camera.position = _camera.basis.z * 4.0 + Vector3.UP * 0.55
	_view.add_child(_camera)

	var image := Sprite2D.new()
	image.name = "ChestModel"
	image.texture = _view.get_texture()
	image.position = button.pivot_offset
	image.scale = Vector2.ONE / RENDER_SCALE
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	button.add_child(image)


func _add_glow(button: Button) -> void:
	_glow = ColorRect.new()
	_glow.name = "TreasureGlow"
	_glow.size = Vector2(392, 320)
	_glow.position = button.pivot_offset - _glow.size * Vector2(0.5, 0.67)
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.material = ShaderMaterial.new()
	_glow.material.shader = GLOW
	_glow.material.set_shader_parameter(&"tier", tier)
	_glow.material.set_shader_parameter(&"edition", version)
	_glow.hide()
	button.add_child(_glow)


func _open(button: Button) -> void:
	button.disabled = true
	button.tooltip_text = ""
	var opening := create_tween()
	opening.tween_method(_pose, 0.0, OPEN_SECONDS, OPEN_SECONDS)
	opening.tween_callback(opened.emit)


func _pose(seconds: float) -> void:
	if failed:
		var previous := _junk.transform
		_throw_junk(seconds)
		if seconds >= THROW_START + FLIGHT + BOUNCE and _junk.transform == previous:
			return # 落地定格后不再刷新三维视口
	else:
		_glow.visible = seconds > 0.0
		var light := smoothstep(0.105, 0.295, seconds) * (1.0 - 0.78 * smoothstep(0.32, 0.74, seconds))
		light *= LIGHT_GAIN[tier]
		_glow.material.set_shader_parameter(&"seconds", seconds)
		_glow.material.set_shader_parameter(&"reveal", light)
		# 反光稳定后只有画布星芒在动，无需再画三维视口。
		if seconds > 0.74 and is_equal_approx(light, _paint.get_shader_parameter(&"reveal")):
			return
		_paint.set_shader_parameter(&"reveal", light)
		if _prize:
			# 盖子让开后，金座沿托盘的套筒升起。台脚始终插在堆内。
			_prize.position.y = 0.27 * smoothstep(0.23, 0.46, seconds)
	# 搭扣先弹起，箱盖围绕模型后销转动，再轻轻回落。
	var lift := smoothstep(0.065, 0.31, seconds)
	var settle := smoothstep(0.31, LID_SECONDS, seconds)
	_catch.rotation_degrees.x = -57.0 * smoothstep(0.0, 0.09, seconds) + 44.0 * smoothstep(0.15, 0.37, seconds)
	_lid.rotation_degrees.x = -105.0 * lift + 8.0 * settle
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func _throw_junk(seconds: float) -> void:
	var t := clampf((seconds - THROW_START) / FLIGHT, 0.0, 1.0)
	var bounce := clampf((seconds - THROW_START - FLIGHT) / BOUNCE, 0.0, 1.0)
	_junk.visible = t > 0.0
	# 先从箱腔直上离开前沿，再向镜头抛出。沿地面分解左右和远近，不改相机。
	var right := _camera.basis.x
	var toward := right.cross(Vector3.UP)
	var direction := -1.0 if version == 1 else 1.0
	var travel := clampf((t - 0.11) / 0.89, 0.0, 1.0) + 0.075 * bounce
	var ground := (right * (direction * 0.87) + toward * 1.47) * travel
	var floor_y := -_junk.get_aabb().position.y
	# 匀重力抛物线通过起点和着陆点，短促回弹后，包围盒底面正好贴地。
	var height := lerpf(0.46, floor_y, t) + (5.64 + version * 0.22) * t * (1.0 - t)
	height += 0.39 * bounce * (1.0 - bounce)
	_junk.position = ground + Vector3.UP * height
	var spin := clampf((t - 0.12) / 0.88, 0.0, 1.0)
	_junk.rotation = Vector3(0.39 * sin(spin * TAU), 0.34 * spin, -direction * TAU * spin)
	_landing_shadow.visible = travel > 0.43
	if _landing_shadow.visible:
		var projected := _camera.unproject_position(ground) / RENDER_SCALE
		_landing_shadow.position = HIT_SIZE * 0.5 + projected - Vector2(WIDE_VIEW_SIZE) * 0.5
		var contact := 1.0 - smoothstep(floor_y, 1.82, height)
		_landing_shadow.modulate.a = contact
		_landing_shadow.scale = Vector2(0.57 if version == 0 else 0.48, 0.27 if version == 0 else 0.44) * (1.35 - 0.35 * contact)
