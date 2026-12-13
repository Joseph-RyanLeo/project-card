class_name BattleElementSampleVisual
extends Node2D

## 手绘序列只负责画面；外部共用弹道 Tween 负责命中、暂停、倍速与释放。
const WOOD_ATLAS: Texture2D = preload("res://assets/effects/hand_drawn/wood_pierce.png")
const DARK_ATLAS: Texture2D = preload("res://assets/effects/hand_drawn/dark_slash.png")
const WATER_ATLAS: Texture2D = preload("res://assets/effects/hand_drawn/water_shockwave.png")
const WATER_SHADER: Shader = preload("res://shaders/battle_water_shockwave.gdshader")
const WOOD_SHADER: Shader = preload("res://shaders/battle_wood_card_spacing.gdshader")
const DARK_PREVIEW_SHADER: Shader = preload("res://shaders/battle_dark_slash.gdshader")
const Timing = preload("res://scripts/battle/battle_projectile_timing.gd")
const WOOD_CELL_SIZE := Vector2(160, 450) # 每个角度保留完整纵向轨迹、两段卡牌留白及所有残影
const WOOD_ORIGINS: Array[Vector2] = [Vector2(78, 342), Vector2(53, 342), Vector2(71, 342)] # 原图下方卡牌中心在三个角度列内的位置
const WOOD_CARD_HEIGHT := 136.0 # 原图每段卡牌占用的纵向长度，不能按两排中心距整体压缩
const WOOD_REFERENCE_WIDTH := 70.0 # 调整器默认尺寸的参考值，默认保留原图像素比例
const WOOD_ROW_DISTANCE := 160.0 # 原图上下两张卡牌的中心距：136卡高＋24排间空隙
const DARK_CELL_SIZE := Vector2(224, 200) # 每击暗斩使用四张原画帧
const DARK_ORIGINS: Array[Vector2] = [Vector2(104, 100), Vector2(105, 75), Vector2(104, 125)] # 每击白闪的原画中心，随机转动时仍围绕目标
const DARK_SOURCE_ANGLES := [-18.0, 54.0, -3.0] # 重绘前各行主划方向，旋转前先从目标角度扣除
const DARK_PREVIEW_ANGLES := [-32.0, 48.0, -6.0] # 首击与第二击交叉，第三击横向切开
const DARK_ANGLE_JITTER := 6.0 # 重绘预览每击最大随机变化角度，单位度
const WATER_CELL_SIZE := Vector2(128, 128) # 保留GIF每帧的完整透明画布和原画像素
const WATER_FRAME_COUNT := 24 # 冲击波完整帧数，含尾部水滴消散
const WATER_IMPACT_FRAME := 4 # 原画从此帧开始展开水花，对齐实际命中时刻
const WATER_FRAME_SECONDS := 0.04 # 命中后沿用原GIF的40毫秒帧时长
const WATER_BALL_RECT := Rect2(35, 58, 12, 12) # 第一帧右端的小水球，保留原球蓝白像素

var sprite: Sprite2D
var _kind: StringName
var _strike_index: int = 0
var _water_points := PackedVector2Array()
var water_ball: Sprite2D
var _water_profile := {}
var _revised_material: ShaderMaterial


func configure(kind: StringName, points: PackedVector2Array, profile: Dictionary, sequence_index: int, card_height: float = WOOD_CARD_HEIGHT, revised_sample: bool = false) -> void:
	_kind = kind
	_strike_index = randi_range(0, 2) if kind == &"wood_thorns" else posmod(sequence_index, 3)
	sprite = Sprite2D.new()
	sprite.name = "SampleSprite"
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.hframes = 4
	var width := float(profile["beam_height"])
	if kind == &"wood_thorns":
		sprite.texture = WOOD_ATLAS
		sprite.hframes = Timing.WOOD_FRAME_COUNT
		sprite.vframes = 3
		sprite.frame = _strike_index * Timing.WOOD_FRAME_COUNT
		position = points[0]
		var delta := points[-1] - points[0]
		rotation = delta.angle() + PI * 0.5
		var card_scale := card_height / WOOD_CARD_HEIGHT
		var row_distance := maxf(delta.length(), card_height)
		var extra_gap := row_distance - WOOD_ROW_DISTANCE * card_scale
		var canvas_height := WOOD_CELL_SIZE.y * card_scale + extra_gap
		sprite.scale = Vector2(width / WOOD_REFERENCE_WIDTH * card_scale, canvas_height / WOOD_CELL_SIZE.y)
		sprite.position = Vector2((WOOD_CELL_SIZE.x * 0.5 - WOOD_ORIGINS[_strike_index].x) * sprite.scale.x, canvas_height * 0.5 - WOOD_ORIGINS[_strike_index].y * card_scale - extra_gap)
		var material := ShaderMaterial.new()
		material.shader = WOOD_SHADER
		material.set_shader_parameter("card_scale", card_scale)
		material.set_shader_parameter("row_gap", row_distance - card_height)
		material.set_shader_parameter("canvas_height", canvas_height)
		sprite.material = material
		if revised_sample:
			sprite.texture = load("res://assets/effects/hand_drawn/wood_pierce_preview.png") as Texture2D
			_revised_material = material
	elif kind == &"water_shockwave":
		_water_profile = profile.duplicate()
		_water_points = PackedVector2Array([points[0], points[-1]])
		position = points[0]
		rotation = (points[-1] - points[0]).angle()
		sprite.texture = WATER_ATLAS
		sprite.hframes = WATER_FRAME_COUNT
		sprite.scale = Vector2.ONE * width / WATER_CELL_SIZE.x
		sprite.position = Vector2(64.0 - float(profile["water_wall_x"]), 0) * sprite.scale
		var material := ShaderMaterial.new()
		material.shader = WATER_SHADER
		material.set_shader_parameter("wall_x", float(profile["water_wall_x"]))
		material.set_shader_parameter("tail_length", float(profile["water_tail_length"]) / sprite.scale.x)
		sprite.material = material
		sprite.hide()
		water_ball = Sprite2D.new()
		water_ball.name = "WaterBall"
		water_ball.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		water_ball.scale = Vector2.ONE * float(profile["water_ball_size"]) / WATER_BALL_RECT.size.y
		var tail := minf(WATER_BALL_RECT.position.x, float(profile["water_tail_length"]) / water_ball.scale.x)
		var ball_texture := AtlasTexture.new()
		ball_texture.atlas = WATER_ATLAS
		ball_texture.region = Rect2(WATER_BALL_RECT.position - Vector2(tail, 0), WATER_BALL_RECT.size + Vector2(tail, 0))
		water_ball.texture = ball_texture
		water_ball.position.x = -tail * water_ball.scale.x * 0.5
		add_child(water_ball)
	else:
		sprite.texture = DARK_ATLAS
		sprite.vframes = 3
		sprite.scale = Vector2.ONE * width / DARK_CELL_SIZE.x
		sprite.position = (DARK_CELL_SIZE * 0.5 - DARK_ORIGINS[_strike_index]) * sprite.scale
		position = points[-1]
		if revised_sample:
			sprite.texture = load("res://assets/effects/hand_drawn/dark_slash_preview.png") as Texture2D
			_revised_material = ShaderMaterial.new()
			_revised_material.shader = DARK_PREVIEW_SHADER
			sprite.material = _revised_material
			var angle := float(DARK_PREVIEW_ANGLES[_strike_index]) - float(DARK_SOURCE_ANGLES[_strike_index])
			rotation = deg_to_rad(angle + randf_range(-DARK_ANGLE_JITTER, DARK_ANGLE_JITTER))
		else:
			rotation = randf_range(-PI, PI)
		sprite.frame = _strike_index * 4
		sprite.hide()
	add_child(sprite)


func update_visual(progress: float, terminal_progress: float, elapsed: float, impact_delay: float) -> void:
	if _kind == &"wood_thorns":
		# 原帧自身表现跨越两张卡牌的穿刺，不再额外平移整张图或丢弃分段残影。
		var hit := elapsed >= impact_delay
		var frame_progress := (
			Timing.WOOD_IMPACT_FRAME + (elapsed - impact_delay) / Timing.WOOD_FRAME_SECONDS
			if hit else elapsed / maxf(impact_delay, 0.001) * Timing.WOOD_IMPACT_FRAME
		)
		sprite.frame = _strike_index * Timing.WOOD_FRAME_COUNT + clampi(floori(frame_progress), 0, Timing.WOOD_FRAME_COUNT - 1)
		if _revised_material != null:
			var flash := 1.0 - smoothstep(3.0, 5.0, frame_progress) if hit else 0.0
			_revised_material.set_shader_parameter("impact_flash", flash)
			_revised_material.set_shader_parameter("dissolve", smoothstep(11.0, 15.0, frame_progress))
	elif _kind == &"water_shockwave":
		var hit := elapsed >= impact_delay
		water_ball.visible = not hit
		sprite.visible = hit
		var frame_progress := float(_water_profile["water_impact_frame"]) + maxf(elapsed - impact_delay, 0.0) / WATER_FRAME_SECONDS * float(_water_profile["water_playback_speed"])
		sprite.frame = clampi(floori(frame_progress), 0, WATER_FRAME_COUNT - 1)
		var direction := (_water_points[-1] - _water_points[0]).normalized()
		var ball_end := _water_points[-1] - direction * float(_water_profile["water_ball_size"]) * 0.5
		position = _water_points[-1] if hit else _water_points[0].lerp(ball_end, clampf(progress, 0.0, 1.0))
	else:
		# 每个真实事件只展示一击：白闪→紫色斩痕→斩痕淡出。
		var phase := clampf((progress - 1.0) / maxf(terminal_progress - 1.0, 0.001), 0.0, 1.0)
		sprite.visible = progress >= 1.0 and phase < 1.0
		sprite.frame = _strike_index * 4 + mini(floori(phase * 8.0), 3)
		if _revised_material != null:
			_revised_material.set_shader_parameter("dissolve_phase", smoothstep(0.45, 1.0, phase))
		else:
			sprite.modulate.a = 1.0 - smoothstep(0.5, 1.0, phase)
