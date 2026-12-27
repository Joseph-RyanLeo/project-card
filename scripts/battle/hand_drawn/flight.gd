extends Node2D

## 一次发射固定一款画稿。发出、飞行、命中都由渲染器的同一个 Tween 推进。
const Catalog = preload("res://scripts/battle/hand_drawn/catalog.gd")
const Tide = preload("res://scripts/battle/hand_drawn/tide_3d.gd")
const Basic = preload("res://scripts/battle/hand_drawn/basic_action_3d.gd")
const Palette = preload("res://scripts/battle/battle_action_palette.gd")
const Ribbon = preload("res://scripts/battle/soul_ribbon_3d.gd")
const Surface = preload("res://scripts/battle/hand_drawn/derived_cel_surface.gd")
static var _ribbon_profiles := {}

# 只把路径和时间快照交给工作线程。每发独立生成笔面，主线程仍在同一帧按画布顺序提交。
class CelTask:
	var art: GDScript
	var surface: Surface
	var task := -1

	func build(path: PackedVector2Array, ratio: float, seconds: float, delay: float, index: int) -> void:
		surface = art.build(path, ratio, seconds, delay, index)

	func join() -> void:
		if task == -1: return
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1


var action_palette := {}
var key: StringName
var style: int
var points: PackedVector2Array
var sequence: int
var flight_duration: float
var progress := 0.0
var elapsed := 0.0
var impact_delay: float
var tide: Tide
var ribbon: Ribbon
var launch: Basic
var impact: Basic
var _cel: CelTask


static func _ribbon_profile(kind: StringName, profile: Dictionary) -> Dictionary:
	# 每个行动只留最近一次规范化结果。按内容比较，调试器原地改参数也会重新生成。
	var cached: Dictionary = _ribbon_profiles.get(kind, {})
	if cached.get("source") != profile:
		var paint := Catalog.Profiles.make_soul_ribbon_profile(kind, profile)
		paint.beam_height = 22.0 # 飞行时细于出手主弧，留出卡面
		cached = {"source": profile.duplicate(true), "paint": paint}
		_ribbon_profiles[kind] = cached
	return cached.paint


func configure(kind: StringName, choice: int, path: PackedVector2Array, index: int, profile: Dictionary, delay: float, palette: Dictionary = {}) -> void:
	action_palette = palette.duplicate(true)
	key = kind
	style = choice
	points = path
	sequence = index
	flight_duration = profile.duration
	impact_delay = delay
	if Catalog.is_tide(key, style) or Catalog.is_basic_3d(key, style):
		# 沿用行动的实际路径和命中节奏。实战读取发射快照，独立试播没有快照时才用造型原色。
		var paint := _ribbon_profile(key, profile)
		ribbon = Ribbon.new()
		add_child(ribbon)
		var basic := Catalog.is_basic_3d(key, style)
		var colors: Array = Basic.PALETTES[key] if basic else [Color("21dcff"), Color("2577ef")]
		ribbon.configure(points, paint, colors[0], colors[1], 76.0 if basic else 66.0, 64.0 if basic else 0.0)
		if basic:
			ribbon.ink.set_shader_parameter("impact_flash", false)
			var direction := points[0].direction_to(points[-1])
			if direction.is_zero_approx(): direction = Vector2.RIGHT
			launch = Basic.new(key, points[0], direction)
			impact = Basic.new(key, points[-1], direction, true)
			ribbon.view.add_child(launch)
			ribbon.view.add_child(impact)
		else:
			tide = Tide.new(points[0])
			ribbon.view.add_child(tide)
	elif style == Catalog.ACTION_STYLE and key in [&"dark_repeat", &"water_spread", &"wood_pierce", &"light_reflect"]:
		_cel = CelTask.new()
		_cel.art = Catalog.ART[key].Cel
	if ribbon != null and not action_palette.is_empty():
		set_palette(Palette.sample(action_palette, 0.0, impact_delay))


func set_palette(colors: Array) -> void:
	if ribbon == null or colors.size() < 3: return
	if launch != null:
		launch.set_palette(colors)
		impact.set_palette(colors)
	if tide != null: tide.set_palette(colors)
	ribbon.ink.set_shader_parameter("action_palette", true)
	ribbon.ink.set_shader_parameter("head_color", colors[0])
	ribbon.ink.set_shader_parameter("tail_color", colors[2])
	ribbon.ink.set_shader_parameter("side_color", colors[1])


func update_visual(distance_ratio: float, seconds: float) -> void:
	elapsed = seconds
	# 固定配色已在发射时写入，只有连星需要随弹道重新采样。
	if ribbon != null and action_palette.has("sequence") and not action_palette.sequence.is_empty():
		set_palette(Palette.sample(action_palette, seconds, impact_delay))
	progress = 1.0 if elapsed >= impact_delay else clampf(distance_ratio, 0.0, 1.0)
	if tide != null:
		var release := tide.sample(elapsed, impact_delay)
		ribbon.update_visual(distance_ratio, elapsed, impact_delay, release)
	elif launch != null:
		var release := launch.sample(elapsed, impact_delay)
		impact.sample(elapsed - impact_delay, impact_delay)
		ribbon.body.visible = elapsed < impact_delay + Ribbon.IMPACT_SECONDS
		ribbon.update_visual(distance_ratio, elapsed, impact_delay, release)
		# 光带先熄灭，命中图形仍在同一视口完成各自的错拍消散。
		ribbon.visible = elapsed >= 0 and elapsed < impact_delay + Basic.LIFE
		ribbon.view.render_target_update_mode = SubViewport.UPDATE_ONCE
	else:
		if _cel != null:
			# 预览可在一次绘制前反复拖动，下一次采样前先收回前次任务。
			_cel.join()
			if is_inside_tree():
				_cel.task = WorkerThreadPool.add_task(_cel.build.bind(points, progress, elapsed, impact_delay, sequence))
			else:
				_cel.build(points, progress, elapsed, impact_delay, sequence)
		queue_redraw()


func _draw() -> void:
	if _cel != null:
		_cel.join()
		if _cel.surface != null: _cel.surface.paint(self)
	elif ribbon == null:
		Catalog.projectile(self, key, style, points, progress, elapsed, impact_delay, sequence)


func _exit_tree() -> void:
	if _cel != null: _cel.join()
