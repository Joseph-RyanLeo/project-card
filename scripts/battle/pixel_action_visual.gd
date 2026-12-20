extends Node2D

## 每次行动只用一个绘制节点。发出、飞行和命中共用弹道 Tween，暂停和倍速同步生效。
const Profiles = preload("res://scripts/battle/battle_attack_effect_profiles.gd")
const Paths = preload("res://scripts/battle/pixel_action_paths.gd")
const Bursts = preload("res://scripts/battle/pixel_action_bursts.gd")
const LAUNCH_SECONDS := 0.18 # 发出亮光寿命，单位为战斗秒
const IMPACT_SECONDS := 0.32 # 命中碎片消失前保留的战斗秒
const TRAIL_SECONDS := 0.16 # 弹头抵达后尾迹收拢的战斗秒

var points: PackedVector2Array
var flight_duration: float
var _launch: Bursts.Grid
var _path: int
var _impact: Bursts.Grid
var _length: float
var _head: Color
var _elapsed := 0.0
var _since_hit := -1.0
var _progress := 0.0


static func style_names(stage: StringName) -> PackedStringArray:
	var result := PackedStringArray()
	for kind: StringName in Profiles.PIXEL_ACTIONS:
		var names := Paths.names_for(kind) if stage == &"pixel_path" else Bursts.names_for(kind, stage == &"pixel_impact")
		for title: String in names:
			result.append("%s · %s" % [Profiles.PROFILE_NAMES[kind], title])
	return result


static func _kind(style: int) -> StringName:
	return Profiles.PIXEL_ACTIONS[floori(float(style) / Profiles.STYLES_PER_ACTION)]


func configure(path: PackedVector2Array, profile: Dictionary, head: Color, tail: Color) -> void:
	points = path
	flight_duration = profile.duration
	_path = int(profile.pixel_path)
	_head = head
	if points.size() < 2: return
	_length = BattleAttackTrailRenderer.polyline_length(points)
	var launch := int(profile.pixel_launch)
	var impact := int(profile.pixel_impact)
	_launch = Bursts.Grid.new(self, points[0], points[0].direction_to(points[1]),
		_kind(launch), launch % Profiles.STYLES_PER_ACTION, tail)
	_impact = Bursts.Grid.new(self, points[-1], points[-2].direction_to(points[-1]),
		_kind(impact), impact % Profiles.STYLES_PER_ACTION, head)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func update_visual(progress: float, elapsed: float, impact_delay: float) -> void:
	var since_hit := elapsed - impact_delay
	if _elapsed == elapsed and _since_hit == since_hit and (since_hit >= 0.0 or _progress == progress):
		return
	var finished := _since_hit >= IMPACT_SECONDS
	_elapsed = elapsed
	_since_hit = since_hit
	_progress = progress if _since_hit < 0.0 else lerpf(1.0, Paths.END_PROGRESS, _since_hit / TRAIL_SECONDS)
	# 自定义长弹道可能比命中余光活得久。首次空帧清屏后只继续推进原 Tween。
	if not finished or _since_hit < IMPACT_SECONDS:
		queue_redraw()


func _draw() -> void:
	if points.size() < 2: return
	if _elapsed >= 0.0 and _elapsed < LAUNCH_SECONDS:
		Bursts.draw_grid(_launch, false, _elapsed / LAUNCH_SECONDS)
	if _since_hit < TRAIL_SECONDS:
		Paths.draw_path(self, _kind(_path), _path % Profiles.STYLES_PER_ACTION, points, _progress, _head, _length)
	if _since_hit >= 0.0 and _since_hit < IMPACT_SECONDS:
		Bursts.draw_grid(_impact, true, _since_hit / IMPACT_SECONDS)
