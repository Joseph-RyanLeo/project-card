extends MeshInstance3D

## 潮刃。每个姿势是真实的封闭网格，曲面裂开后拓扑也会改变。
## 同屏共用导入的 Mesh，每道刀光只提交当前一格，局部视口负责深度和抗锯齿。
const MODEL: PackedScene = preload("res://assets/effects/hand_drawn/tide.glb")
const INK: Shader = preload("res://shaders/cel_ink.gdshader")
const FPS := 25 # GLB 的逐格帧率，用于从 Contact 读取原闪光格
const DURATION := .24 # 发出弧最多停留的战斗秒数，短弹道在抵达前收完
const SCALE := 30.5 # 模型一米对应的逻辑长度
const OFFSET := Vector2(0, -8) # 弧心偏上，避开发牌角色的符文槽

static var _poses: Array[Mesh] = []
static var _sparks: Array[Mesh] = []
static var _peak_frame: int
static var _ink := ShaderMaterial.new()
static var _spark_ink: ShaderMaterial
var _particles := MeshInstance3D.new()


static func _load_poses() -> void:
	_ink.shader = INK
	_ink.set_shader_parameter("paint", true)
	_ink.set_shader_parameter("sparks", false)
	_spark_ink = _ink.duplicate()
	_spark_ink.set_shader_parameter("sparks", true)
	var model := MODEL.instantiate()
	# 原模型闪芒后的下一格是最大刀腹。
	_peak_frame = roundi(float(model.get_node("Contact").get_meta("extras").impact_seconds) * FPS) + 1
	# 按帧号分开存放 Fxx_Body 和 Fxx_Pixels，起刀格没有方粒。
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var index := String(part.name).substr(1, 2).to_int()
		if _poses.size() <= index:
			_poses.resize(index + 1)
			_sparks.resize(index + 1)
		if part.name.ends_with("_Pixels"):
			_sparks[index] = part.mesh
		else:
			_poses[index] = part.mesh
	model.free()


func _init(source: Vector2) -> void:
	if _poses.is_empty(): _load_poses()
	var anchor := source + OFFSET
	position = Vector3(anchor.x, -anchor.y, 0)
	scale = Vector3.ONE * SCALE
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = _ink.duplicate(false)
	_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_particles.material_override = _spark_ink.duplicate(false)
	add_child(_particles)
	hide()


func sample(elapsed: float, delay: float) -> float:
	# 弧光只在出手卡上翻腕，十二格收势也在原战斗时钟内完成。
	var phase := elapsed / maxf(.001, minf(DURATION, delay * .82))
	visible = phase >= 0.0 and phase < 1.0
	if not visible: return 1.0 if phase >= 1.0 else 0.0
	var pose := phase * _poses.size()
	var frame := floori(pose)
	rotation.y = .65 * (1.0 - smoothstep(0.0, float(_peak_frame), pose))
	mesh = _poses[frame]
	_particles.mesh = _sparks[frame]
	# 完整刀腹先读一格，随后让光带从破口中抽出。
	return smoothstep(float(_peak_frame), _peak_frame + 3.0, pose)


func set_palette(colors: Array) -> void:
	# Mesh 共用，材质逐发独立；方粒也必须更新，不能残留青色。
	for material: ShaderMaterial in [material_override, _particles.material_override]:
		material.set_shader_parameter("action_palette", true)
		material.set_shader_parameter("body_color", colors[0])
		material.set_shader_parameter("side_color", colors[1])
