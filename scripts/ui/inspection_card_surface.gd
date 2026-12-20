class_name InspectionCardSurface
extends TextureRect

## 整张卡先合成后倾斜；命中点使用与着色器相同的逆投影，避免贴纸错位。
const CrtProjection = preload("res://scripts/ui/crt_projection.gd")
const SHADER = preload("res://shaders/card_preview_3d.gdshader")
const REVEAL_SHAKE_SECONDS := 0.26 # 符文揭晓后整卡震动衰减时间
const REVEAL_SHAKE_PIXELS := Vector2(7, 5) # 检视画面上横纵最大位移，单位为逻辑像素
const SHAKE_STRENGTH := [0.36, 0.60, 1.0] # I、II、III 级相对震幅
const FocusOutline = preload("res://scripts/ui/focus_outline.gd")
const EffectPopup = preload("res://scripts/ui/card_effect_popup.gd")
const PADDING := Vector2(18, 18) # 容纳卡面外角标和贴纸
const STAT_BREAKDOWN_PADDING := Vector2(30, 18) # 左右各预留三位基础值或三位差额越过卡框的空间
var content_padding := PADDING # 合成画布边距；翻皮演出可扩大，普通卡牌保持默认边距
var render_scale := 1.0 # 合成纹理相对原生尺寸的分辨率倍率；贴纸包检视使用4倍精度
const TILT := 10.0 # 检视鼠标倾斜最大角度
var card: CardView
var viewport: SubViewport
var effect: ShaderMaterial
const FOLLOW_SPEED := 12.0 # 检视倾斜跟随鼠标的平滑速度
var force := Vector2.ZERO
var tilt_locked := false
var drop_handler: Callable
var sticker_help_handler: Callable
var _sticker_popup: CanvasLayer
var _reveal_shake: Tween
var _shake_strength := 0.0 # 同帧收刀时只播放最强一档
var _drop_preview: TextureRect
var _fusion_highlights: Control
var _fusion_targets: Array[Dictionary] = []
var _gamepad_point := Vector2.INF
const FUSION_HALO_MARGIN := 2.5 # 检视放大前的紫光边距，四倍检视时约10像素
const FUSION_HALO_COLOR := Vector3(0.78, 0.40, 1.0) # 沿用可合成纹章的紫色

func setup(value: CardView, handler: Callable, sticker_help: Callable, padding: Vector2 = PADDING) -> void:
	card = value
	content_padding = padding
	render_scale = maxf(render_scale, 4.0) # 卡名以4倍分辨率合成，检视放大时保留字形细节
	drop_handler = handler
	sticker_help_handler = sticker_help
	_setup_content(card, card.card_size)
	card.bind_finish_surface(effect)
	_drop_preview = TextureRect.new()
	_drop_preview.name = "InspectionStickerPreview"
	_drop_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_drop_preview.stretch_mode = TextureRect.STRETCH_KEEP
	_drop_preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_drop_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drop_preview.modulate = Color(1.0, 1.0, 1.0, 0.45)
	_drop_preview.z_index = 100
	_drop_preview.visible = false
	card.add_child(_drop_preview)
	_fusion_highlights = Control.new()
	_fusion_highlights.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fusion_highlights.z_index = 99
	card.add_child(_fusion_highlights)

func setup_art(value: Control, padding: Vector2 = PADDING, texture_scale: float = 1.0) -> void:
	content_padding = padding
	render_scale = texture_scale
	_setup_content(value, value.size)


func _sync_viewport_resolution() -> void:
	viewport.size = Vector2i((size * render_scale).round())
	viewport.canvas_transform = Transform2D.IDENTITY.scaled(Vector2.ONE * render_scale)

func _setup_content(value: Control, content_size: Vector2) -> void:
	size = content_size + content_padding * 2.0
	viewport = SubViewport.new()
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST # 内层放大原画仍保留硬像素；不能只设置最终纹理的采样
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(viewport)
	value.reparent(viewport)
	value.position = content_padding
	value.scale = Vector2.ONE
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 内容入树后画布才已注册；位置和命中仍用原生像素，只提高采样密度。
	_sync_viewport_resolution()
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture = viewport.get_texture()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	effect = ShaderMaterial.new()
	effect.shader = SHADER
	effect.set_shader_parameter("use_3d", true)
	effect.set_shader_parameter("use_flash", true)
	effect.set_shader_parameter("max_tilt_degrees", TILT)
	effect.set_shader_parameter("fov", 72.0)
	effect.set_shader_parameter("inset", 0.0)
	effect.set_shader_parameter("flash_type", 1)
	effect.set_shader_parameter("card_texture_size_px", size)
	effect.set_shader_parameter("texture_render_scale", render_scale)
	material = effect
	mouse_filter = Control.MOUSE_FILTER_STOP

func _process(delta: float) -> void:
	var pointer := CrtProjection.local_mouse(self)
	var target := Vector2.ZERO
	var hover_rect := Rect2(content_padding - PADDING, size - (content_padding - PADDING) * 2.0)
	if not tilt_locked and _gamepad_point.is_finite():
		target = (_gamepad_point / gamepad_look_size() - Vector2(0.5, 0.5)) * 2.0
	elif not tilt_locked and hover_rect.has_point(pointer):
		target = ((pointer - hover_rect.position) / hover_rect.size - Vector2(0.5, 0.5)) * 2.0
	update_pointer_force(target, delta)
	if not sticker_help_handler.is_valid(): return
	# 弹窗打开后由它跟踪投影与文字，卡面只负责首次命中。
	if is_instance_valid(_sticker_popup) and _sticker_popup.source == self: return
	if get_hovered_sticker_help().is_empty(): return
	if not is_instance_valid(_sticker_popup): _sticker_popup = EffectPopup.shared(get_tree())
	_sticker_popup.show_sticker(self)


func capture_rune_coating(origin: Vector2) -> Image:
	# 每槽只在首次动刀、刷新遮罩前读取一次。合成画面已包含超框叠底和浮雕明暗。
	if DisplayServer.get_name() == "headless":
		return null
	var frame := viewport.get_texture().get_image()
	if frame == null or frame.is_empty():
		return null
	var corner := Vector2i(((card.position + origin) * render_scale).round())
	var coat := frame.get_region(Rect2i(corner, Vector2i((card.rune_slot_size * render_scale).round())))
	if coat.get_size() != Vector2i.ONE * RuneRevealCoverStyle.MASK_SIZE:
		coat.resize(RuneRevealCoverStyle.MASK_SIZE, RuneRevealCoverStyle.MASK_SIZE, Image.INTERPOLATE_NEAREST)
	return coat


func play_rune_reveal(index: int, scraped: PackedByteArray, coating: Image) -> void:
	if not is_instance_valid(card): return
	var level := card.play_rune_reveal(index, scraped, coating, REVEAL_SHAKE_SECONDS)
	var strength: float = SHAKE_STRENGTH[level - 1]
	# 与卡包撕封共用合成后位移。只移动整张卡的画面，刀头、命中和检视开合布局保持原位。
	if is_instance_valid(_reveal_shake) and _reveal_shake.is_valid():
		if _reveal_shake.get_total_elapsed_time() == 0.0:
			_shake_strength = maxf(_shake_strength, strength)
			return
		_reveal_shake.kill()
	_shake_strength = strength
	_reveal_shake = create_tween()
	_reveal_shake.tween_method(_set_reveal_shake, 0.0, 1.0, REVEAL_SHAKE_SECONDS)


func _set_reveal_shake(progress: float) -> void:
	var seconds := progress * REVEAL_SHAKE_SECONDS
	var shake := Vector2(sin(seconds * 83.0), -sin(seconds * 107.0)) * REVEAL_SHAKE_PIXELS
	effect.set_shader_parameter("visual_offset", (shake * _shake_strength * (1.0 - progress)).round() / scale)


func get_hovered_sticker_help() -> Dictionary:
	if not sticker_help_handler.is_valid() or not is_processing() or not is_visible_in_tree() or tilt_locked or not is_instance_valid(card):
		return {}
	var help: Dictionary
	if _gamepad_point.is_finite():
		help = card.get_inspection_help(_gamepad_point, true)
	else:
		if Input.mouse_mode == Input.MOUSE_MODE_HIDDEN or get_viewport().gui_get_hovered_control() != self: return {}
		var overlay := get_parent() as CardInspectionOverlay
		var local_pointer := CrtProjection.local_mouse(self)
		if overlay != null:
			local_pointer = get_global_transform_with_canvas().affine_inverse() * overlay.pointer_position
		help = sticker_help_handler.call(card_point(local_pointer))
	if not help.is_empty(): help.rect = card_canvas_rect(help.rect)
	return help


func gamepad_look_size() -> Vector2:
	return card.card_size if is_instance_valid(card) else size - content_padding * 2.0


func set_gamepad_point(point: Vector2) -> void:
	if _gamepad_point == point: return
	_gamepad_point = point
	effect.set_shader_parameter("gamepad_light_on", point.is_finite() and is_instance_valid(card))
	if point.is_finite(): effect.set_shader_parameter("gamepad_light_center", point + content_padding)

func update_pointer_force(target: Vector2, delta: float) -> void:
	# 商店从固定商品区域提供归一化坐标，检视从自身区域提供；共用同一套平滑。
	set_pointer_force(force.lerp(target, 1.0 - exp(-FOLLOW_SPEED * delta)))

func set_pointer_force(value: Vector2) -> void:
	force = value
	effect.set_shader_parameter("pointer_force", force)
	if is_instance_valid(card): card.update_finish_pointer(force)

func card_point(point: Vector2) -> Vector2:
	var perspective := tan(deg_to_rad(72.0) * 0.5)
	var uv := (point / size - Vector2(0.5, 0.5)) / (1.0 + perspective) + Vector2(0.5, 0.5)
	var y := deg_to_rad(force.x * TILT)
	var x := deg_to_rad(-force.y * TILT)
	var rotation := Basis(Vector3(cos(y), 0, -sin(y)), Vector3(sin(y)*sin(x), cos(x), cos(y)*sin(x)), Vector3(sin(y)*cos(x), -sin(x), cos(y)*cos(x)))
	var projected := rotation * Vector3(uv.x - 0.5, uv.y - 0.5, 0.5 / perspective)
	var distance := 0.5 / perspective + 0.5
	var sample_uv := Vector2(projected.x, projected.y) * distance * rotation.z.z / projected.z - Vector2(rotation.z.x, rotation.z.y) * distance + Vector2(0.5, 0.5)
	return sample_uv * size - content_padding

func _can_drop_data(point: Vector2, data: Variant) -> bool:
	if not drop_handler.is_valid():
		return false
	var context := _drop_context(point, data)
	var legal := bool(drop_handler.call(&"can_drop", card, context.point, context.data))
	if legal:
		_update_drop_preview(context.point, context.data)
	else:
		clear_drop_preview()
	return legal

func _drop_data(point: Vector2, data: Variant) -> void:
	if not drop_handler.is_valid():
		return
	var context := _drop_context(point, data)
	clear_drop_preview()
	drop_handler.call(&"animate_drop", card, context.point, context.data)

func can_drop_global(pointer_global: Vector2, data: Dictionary) -> bool:
	var point := get_global_transform_with_canvas().affine_inverse() * pointer_global
	return _can_drop_data(point, data)

func drop_global(pointer_global: Vector2, data: Dictionary) -> bool:
	var point := get_global_transform_with_canvas().affine_inverse() * pointer_global
	if not _can_drop_data(point, data):
		clear_drop_preview()
		return false
	var context := _drop_context(point, data)
	clear_drop_preview()
	return bool(drop_handler.call(&"animate_drop", card, context.point, context.data))

func clear_drop_preview() -> void:
	if is_instance_valid(_drop_preview):
		_drop_preview.visible = false
		_drop_preview.texture = null

func _update_drop_preview(point: Vector2, data: Dictionary) -> void:
	if not is_instance_valid(_drop_preview):
		return
	var preview := drop_handler.call(&"get_preview", card, point, data) as Dictionary
	if preview.is_empty():
		clear_drop_preview()
		return
	_drop_preview.texture = preview.get("texture") as Texture2D
	_drop_preview.position = preview.get("position", Vector2.ZERO) as Vector2
	_drop_preview.size = preview.get("size", Vector2.ZERO) as Vector2
	_drop_preview.visible = _drop_preview.texture != null

func _drop_context(point: Vector2, data: Variant) -> Dictionary:
	var adjusted_data: Dictionary = data.duplicate() if data is Dictionary else {}
	return {"point": card_point(point), "data": adjusted_data}

func set_fusion_targets(targets: Array[Dictionary]) -> void:
	if _fusion_targets == targets or not is_instance_valid(_fusion_highlights):
		return
	_fusion_targets.assign(targets)
	for child: Node in _fusion_highlights.get_children():
		_fusion_highlights.remove_child(child)
		child.queue_free()
	var pixel := 1.0 / get_global_transform_with_canvas().get_scale().x
	for target: Dictionary in targets:
		var rect: Rect2 = target.rect
		var glow := ColorRect.new()
		glow.position = rect.position - Vector2.ONE * FUSION_HALO_MARGIN
		glow.size = rect.size + Vector2.ONE * FUSION_HALO_MARGIN * 2.0
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var shader_material := FocusOutline.make_glow(target.texture, true)
		shader_material.set_shader_parameter("panel_size", glow.size)
		shader_material.set_shader_parameter("spread", FUSION_HALO_MARGIN)
		shader_material.set_shader_parameter("inner_pixel", pixel)
		shader_material.set_shader_parameter("glow_color", FUSION_HALO_COLOR)
		shader_material.set_shader_parameter("silhouette_rect", Vector4(FUSION_HALO_MARGIN, FUSION_HALO_MARGIN, rect.size.x, rect.size.y))
		glow.material = shader_material
		_fusion_highlights.add_child(glow)


func card_canvas_point(card_local: Vector2) -> Vector2:
	# card_point()的正向投影：把原卡面像素映射回当前倾斜纹理的画布位置。
	var perspective := tan(deg_to_rad(72.0) * 0.5)
	var y := deg_to_rad(force.x * TILT)
	var x := deg_to_rad(-force.y * TILT)
	var rotation := Basis(Vector3(cos(y), 0, -sin(y)), Vector3(sin(y)*sin(x), cos(x), cos(y)*sin(x)), Vector3(sin(y)*cos(x), -sin(x), cos(y)*cos(x)))
	var distance := 0.5 / perspective + 0.5
	var uv := (card_local + content_padding) / size
	var projected_xy := (uv - Vector2(0.5, 0.5) + Vector2(rotation.z.x, rotation.z.y) * distance) / (distance * rotation.z.z)
	var ray := rotation.inverse() * Vector3(projected_xy.x, projected_xy.y, 1.0)
	ray *= (0.5 / perspective) / ray.z
	var point := (Vector2(ray.x, ray.y) * (1.0 + perspective) + Vector2(0.5, 0.5)) * size
	return get_global_transform_with_canvas() * point


func card_canvas_rect(rect: Rect2) -> Rect2:
	var bounds := Rect2(card_canvas_point(rect.position), Vector2.ZERO)
	for point: Vector2 in [rect.position + Vector2(rect.size.x, 0), rect.end, rect.position + Vector2(0, rect.size.y)]:
		bounds = bounds.expand(card_canvas_point(point))
	return bounds
