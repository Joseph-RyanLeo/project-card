class_name BattleAttackTrailRenderer
extends RefCounted

## 根据统一配置生成曲线路径、带状网格和 ShaderMaterial。
## 正式战斗与调试器都调用 play()，避免预览效果与实战实现分叉。

const BATTLE_ENERGY_BEAM_SHADER: Shader = preload("res://shaders/battle_energy_beam.gdshader")

const SampleVisual = preload("res://scripts/battle/battle_element_sample_visual.gd")
const SoulRibbon = preload("res://scripts/battle/soul_ribbon_3d.gd")
const PixelVisual = preload("res://scripts/battle/pixel_action_visual.gd")
const HandFlight = preload("res://scripts/battle/hand_drawn/flight.gd")
const Catalog = preload("res://scripts/battle/hand_drawn/catalog.gd")

const BattleProjectileTiming = preload("res://scripts/battle/battle_projectile_timing.gd")
const TravelSpeedVariant = BattleProjectileTiming.TravelSpeedVariant
const TRAVEL_SPEED_VARIANT_COUNT: int = BattleProjectileTiming.TRAVEL_SPEED_VARIANT_COUNT
const WATER_DEPTH_RATIO := 0.48 # 刚发出时圆弧两端落后波心的距离，相对波面宽度
const WATER_MAX_STRETCH_RATIO := 0.60 # 两端随行进后拖的最大距离，相对波面宽度
const WATER_FRONT_PADDING_RATIO := 0.04 # 圆弧前端的透明留白，避免像素对齐裁掉波心


static func play(
	parent: CanvasItem,
	control_points: PackedVector2Array,
	profile: Dictionary,
	head_color: Color,
	tail_color: Color,
	impact_callback: Callable = Callable(),
	speed_scale: float = 1.0,
	speed_variant: int = -1,
	logical_impact_delay: float = -1.0,
	sequence_index: int = 0,
	card_height: float = 136.0,
	target_bounds: Rect2 = Rect2(),
	revised_sample: bool = false,
	profile_id: StringName = &"",
	action_palette: Dictionary = {}
) -> Node2D:
	if not is_instance_valid(parent) or control_points.size() < 2:
		return null
	# 只有实战和战斗实验室传入类别。原攻击调试器仍按自己的草稿预览。
	var style := Catalog.selected(profile_id) if profile_id != &"" else -1
	var hand := style >= 0
	var mask_kind: StringName = &"hand_drawn" if hand else profile["mask_kind"]
	if mask_kind == &"water_shockwave":
		control_points = control_points.duplicate()
		control_points[-1] = water_contact_point(control_points[0], control_points[-1], target_bounds, float(profile["water_contact_offset"]))
	var sample := is_sample_style(mask_kind)
	var pixel := mask_kind == &"pixel_action"
	var soul := mask_kind == &"soul_ribbon"
	var straight := (sample and not pixel) or mask_kind == &"water_flow" or (hand and profile_id == &"water_spread")
	var path_points := PackedVector2Array([control_points[0], control_points[-1]]) if straight else sample_curve(control_points, profile, hand)
	if not hand and not sample and polyline_length(path_points) < 1.0:
		return null
	var resolved_speed_variant := (
		randi_range(0, TRAVEL_SPEED_VARIANT_COUNT - 1)
		if speed_variant < 0
		else clampi(speed_variant, 0, TRAVEL_SPEED_VARIANT_COUNT - 1)
	)
	var duration := float(profile["duration"])
	var impact_delay := logical_impact_delay
	if impact_delay < 0.0 and (hand or pixel or soul or mask_kind in [&"wood_thorns", &"water_shockwave"]):
		impact_delay = BattleProjectileTiming.calculate_impact_delay(profile, resolved_speed_variant)
	var effect_root: Node2D
	if hand:
		var flight := HandFlight.new()
		flight.configure(profile_id, style, path_points, sequence_index, profile, impact_delay, action_palette)
		effect_root = flight
	elif soul:
		effect_root = SoulRibbon.new()
	else:
		effect_root = PixelVisual.new() if pixel else SampleVisual.new() if sample else Node2D.new()
	effect_root.name = "ElementEnergyBeam"
	effect_root.process_mode = Node.PROCESS_MODE_PAUSABLE
	parent.add_child(effect_root)
	var material: ShaderMaterial
	if pixel or soul:
		effect_root.configure(path_points, profile, head_color, tail_color)
	elif sample:
		(effect_root as SampleVisual).configure(mask_kind, control_points, profile, sequence_index, card_height, revised_sample)
	elif not hand:
		material = _add_water_wave(effect_root, path_points, profile, head_color, tail_color)
	var uses_wood_frames := mask_kind == &"wood_thorns"
	if uses_wood_frames:
		var remaining_frames := BattleProjectileTiming.WOOD_FRAME_COUNT - BattleProjectileTiming.WOOD_IMPACT_FRAME
		duration = impact_delay + remaining_frames * BattleProjectileTiming.WOOD_FRAME_SECONDS
	elif mask_kind == &"water_shockwave":
		# 飞行沿用逻辑命中时刻；水花按原帧时长完整展开、消散，不压缩进原尾迹寿命。
		duration = maxf(duration, impact_delay + (SampleVisual.WATER_FRAME_COUNT - float(profile["water_impact_frame"])) * SampleVisual.WATER_FRAME_SECONDS / float(profile["water_playback_speed"]))
	effect_root.set_meta("logical_impact_delay", impact_delay)
	var terminal_progress := (
		1.0
		+ float(profile["trail_length"])
		+ float(profile["trail_softness"])
	)
	if not uses_wood_frames and impact_delay >= 0.0 and duration > 0.0:
		var logical_time_progress := clampf(
			impact_delay / duration,
			0.0,
			1.0
		)
		var remapped_at_impact := remap_travel_progress(
			logical_time_progress,
			resolved_speed_variant,
			float(profile.get("speed_variation_strength", 0.78))
		)
		if remapped_at_impact > 0.0:
			# 所有样式都以路径末端为接触点。固定逻辑命中时刻，避免尾迹寿命反过来改变飞行速度。
			terminal_progress = 1.0 / remapped_at_impact
	# 单独计算命中后的留场时间，弹头沿用发射时的原始时间曲线。
	if hand:
		duration = impact_delay + Catalog.life(profile_id, style)
	elif pixel:
		duration = maxf(duration, impact_delay + PixelVisual.IMPACT_SECONDS)
	elif soul:
		duration = impact_delay + SoulRibbon.IMPACT_SECONDS
	effect_root.set_meta("visual_duration", duration)
	effect_root.set_meta("travel_speed_variant", resolved_speed_variant)
	effect_root.set_meta("impact_emitted", false)
	var tween := effect_root.create_tween()
	tween.set_speed_scale(clampf(speed_scale, 0.01, 3.0))
	effect_root.set_meta("flight_tween", tween)
	tween.tween_method(
		_apply_travel_progress.bind(
			material,
			terminal_progress,
			resolved_speed_variant,
			float(profile.get("speed_variation_strength", 0.78)),
			effect_root,
			impact_callback,
			duration,
			control_points,
			impact_delay,
			uses_wood_frames
		),
		0.0,
		1.0,
		duration
	)
	tween.tween_callback(_emit_impact_once.bind(effect_root, impact_callback))
	tween.tween_callback(effect_root.queue_free)
	return effect_root


static func is_sample_style(mask_kind: StringName) -> bool:
	return mask_kind in [&"wood_thorns", &"dark_slash", &"water_shockwave", &"pixel_action"]


static func legacy_impact(callback: Callable, center: Vector2, kind: StringName, color: Color) -> Callable:
	# 在发射时决定是否附加旧菱形。飞行中改款也不会给已含命中的手绘再叠一次。
	if Catalog.selected(kind) >= 0 or Catalog.Profiles.get_profile(kind).mask_kind != &"water_flow":
		return Callable()
	return callback.bind(center, kind, color)


static func water_contact_point(from: Vector2, center: Vector2, bounds: Rect2, offset: float = 0.0) -> Vector2:
	var direction := (center - from).normalized()
	var edge_distance := 0.0
	if bounds.has_area():
		var half := bounds.size * 0.5
		edge_distance = minf(half.x / maxf(absf(direction.x), 0.0001), half.y / maxf(absf(direction.y), 0.0001))
	return center + direction * (offset - edge_distance)


static func _add_water_wave(effect_root: Node2D, path_points: PackedVector2Array, profile: Dictionary, head_color: Color, tail_color: Color) -> ShaderMaterial:
	var beam_mesh := MeshInstance2D.new()
	beam_mesh.name = "BeamMesh"
	var height := float(profile["beam_height"])
	beam_mesh.mesh = build_ribbon(PackedVector2Array([Vector2(-height * WATER_DEPTH_RATIO, 0), Vector2(height * WATER_FRONT_PADDING_RATIO, 0)]), height)
	effect_root.position = path_points[0]
	effect_root.rotation = (path_points[-1] - path_points[0]).angle()
	var material := ShaderMaterial.new()
	material.shader = BATTLE_ENERGY_BEAM_SHADER
	material.set_shader_parameter("wave_width", height)
	material.set_shader_parameter("wave_depth", height * WATER_DEPTH_RATIO)
	material.set_shader_parameter("head_color", head_color)
	material.set_shader_parameter("tail_color", tail_color)
	material.set_shader_parameter("noise_seed", float(Time.get_ticks_msec() % 997) * 0.013)
	for parameter_name: StringName in [
		&"pixel_size",
		&"flow_speed",
		&"flow_frequency",
		&"flow_strength",
		&"warp_strength",
		&"mask_cutoff",
		&"mask_power",
		&"edge_threshold",
		&"edge_softness",
	]:
		material.set_shader_parameter(parameter_name, float(profile[String(parameter_name)]))
	beam_mesh.material = material
	effect_root.add_child(beam_mesh)
	return material


static func remap_travel_progress(
	time_progress: float,
	speed_variant: int,
	variation_strength: float
) -> float:
	return BattleProjectileTiming.remap_travel_progress(
		time_progress,
		speed_variant,
		variation_strength
	)


static func _apply_travel_progress(
	time_progress: float,
	material: ShaderMaterial,
	terminal_progress: float,
	speed_variant: int,
	variation_strength: float,
	effect_root: Node2D,
	impact_callback: Callable,
	effect_duration: float,
	control_points: PackedVector2Array,
	impact_delay: float,
	uses_wood_frames: bool
) -> void:
	if not is_instance_valid(effect_root):
		return
	var elapsed := time_progress * effect_duration
	var uses_flight_duration := effect_root is HandFlight or effect_root is PixelVisual or effect_root is SoulRibbon
	if uses_flight_duration:
		time_progress = elapsed / effect_root.flight_duration
	var visual_progress := (
		0.0 if uses_wood_frames
		else remap_travel_progress(time_progress, speed_variant, variation_strength) * terminal_progress
	)
	if effect_root is HandFlight:
		effect_root.update_visual(visual_progress, elapsed)
	elif effect_root is PixelVisual or effect_root is SoulRibbon:
		effect_root.update_visual(visual_progress, elapsed, impact_delay)
	elif effect_root is SampleVisual:
		(effect_root as SampleVisual).update_visual(visual_progress, terminal_progress, elapsed, impact_delay)
	elif is_instance_valid(material):
		material.set_shader_parameter("effect_time", elapsed)
		# 波心按真实弹道前进；只把两端向后拉长，命中后保持形状消散。
		effect_root.position = control_points[0].lerp(control_points[-1], clampf(visual_progress, 0.0, 1.0))
		var width := float(material.get_shader_parameter("wave_width"))
		var distance := effect_root.position.distance_to(control_points[0])
		var stretch := minf(distance * float(material.get_shader_parameter("flow_strength")), width * WATER_MAX_STRETCH_RATIO)
		var depth := width * WATER_DEPTH_RATIO + stretch
		var mesh := effect_root.get_node("BeamMesh") as MeshInstance2D
		mesh.scale.x = (depth + width * WATER_FRONT_PADDING_RATIO) / (width * (WATER_DEPTH_RATIO + WATER_FRONT_PADDING_RATIO))
		mesh.position.x = width * WATER_FRONT_PADDING_RATIO * (1.0 - mesh.scale.x)
		material.set_shader_parameter("wave_depth", depth)
		material.set_shader_parameter("wave_stretch", stretch)
		var dissolve := smoothstep(1.0, maxf(terminal_progress, 1.001), visual_progress)
		material.set_shader_parameter("wave_opacity", clampf(time_progress / 0.08, 0.0, 1.0) * (1.0 - dissolve))
	var hit := elapsed >= impact_delay if uses_wood_frames or uses_flight_duration else visual_progress + 0.0001 >= 1.0
	if hit:
		_emit_impact_once(effect_root, impact_callback)


static func _emit_impact_once(effect_root: Node2D, impact_callback: Callable) -> void:
	if not is_instance_valid(effect_root) or bool(effect_root.get_meta("impact_emitted", false)):
		return
	effect_root.set_meta("impact_emitted", true)
	if impact_callback.is_valid():
		impact_callback.call()


static func set_flight_speed(effect_root: Node, speed_scale: float) -> void:
	if not is_flight_root(effect_root):
		return
	var tween := effect_root.get_meta("flight_tween", null) as Tween
	if tween != null and tween.is_valid():
		tween.set_speed_scale(clampf(speed_scale, 0.01, 3.0))


static func set_flight_paused(effect_root: Node, paused: bool) -> void:
	if not is_flight_root(effect_root):
		return
	var tween := effect_root.get_meta("flight_tween", null) as Tween
	if tween == null or not tween.is_valid():
		return
	if paused:
		tween.pause()
	else:
		tween.play()


static func is_flight_root(effect_root: Node) -> bool:
	return is_instance_valid(effect_root) and effect_root.has_meta("flight_tween")


static func sample_curve(
	control_points: PackedVector2Array,
	profile: Dictionary,
	exact_endpoints: bool = false
) -> PackedVector2Array:
	var start := control_points[0]
	var finish := control_points[-1]
	var direct_delta := finish - start
	if direct_delta.length() < 1.0:
		return PackedVector2Array([start, finish])
	var direction := direct_delta.normalized()
	# 手绘、光带及像素行动必须精确结束在目标中心。
	var end_padding := 0.0 if exact_endpoints or profile["mask_kind"] in [&"soul_ribbon", &"pixel_action"] else float(profile["end_padding"])
	start -= direction * end_padding
	finish += direction * end_padding
	var control := (start + finish) * 0.5
	if control_points.size() >= 3:
		control = control_points[1]
	else:
		var normal := Vector2(-direction.y, direction.x)
		var is_soul: bool = profile["mask_kind"] == &"soul_ribbon"
		# 光带把控制点靠近发射端，形成先弯出、再向目标拉长的轮廓。
		if is_soul:
			control = start.lerp(finish, 0.20)
		var maximum_arc := direct_delta.length() * (0.65 if is_soul else 0.32)
		control += normal * clampf(float(profile["arc_height"]), -maximum_arc, maximum_arc)
	var segment_count := maxi(roundi(float(profile["curve_segments"])), 4)
	var sampled := PackedVector2Array()
	for sample_index: int in range(segment_count + 1):
		var t := float(sample_index) / float(segment_count)
		var inverse_t := 1.0 - t
		sampled.append(
			inverse_t * inverse_t * start
			+ 2.0 * inverse_t * t * control
			+ t * t * finish
		)
	return sampled


static func polyline_length(points: PackedVector2Array) -> float:
	var result := 0.0
	for point_index: int in range(1, points.size()):
		result += points[point_index - 1].distance_to(points[point_index])
	return result


static func build_ribbon(path_points: PackedVector2Array, ribbon_height: float) -> ArrayMesh:
	var vertices := PackedVector2Array()
	var texture_uvs := PackedVector2Array()
	var distances: Array[float] = [0.0]
	for point_index: int in range(1, path_points.size()):
		distances.append(distances[-1] + path_points[point_index - 1].distance_to(path_points[point_index]))
	var total_length := maxf(distances[-1], 1.0)
	for point_index: int in path_points.size():
		var previous := path_points[maxi(point_index - 1, 0)]
		var following := path_points[mini(point_index + 1, path_points.size() - 1)]
		var tangent := (following - previous).normalized()
		if tangent.is_zero_approx():
			tangent = Vector2.RIGHT
		var normal := Vector2(-tangent.y, tangent.x)
		var half_width := normal * ribbon_height * 0.5
		var uv_x := distances[point_index] / total_length
		vertices.append(path_points[point_index] - half_width)
		vertices.append(path_points[point_index] + half_width)
		texture_uvs.append(Vector2(uv_x, 0.0))
		texture_uvs.append(Vector2(uv_x, 1.0))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = texture_uvs
	var ribbon := ArrayMesh.new()
	ribbon.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrays)
	return ribbon
