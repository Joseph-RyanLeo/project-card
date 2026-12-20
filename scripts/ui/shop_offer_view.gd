class_name ShopOfferView
extends Control

## 商品图面独立倾斜，价格与原始点击区域保持固定。
signal purchase_requested
signal purchase_hold_started
signal purchase_hold_cancelled
signal inspection_requested

const CrtProjection = preload("res://scripts/ui/crt_projection.gd")
const TILE_SIZE := Vector2(112, 212) # 单行商品仅预留图片与独立价格的高度
const REFLOW_SECONDS: float = 0.24 # 售出商品后剩余图片和价格横向补位的秒数
const ART_HEIGHT: float = 188.0 # 锦缎从棋盘y79至y267，商品在此固定高度内上下居中
const PRICE_TOP: float = 198.0 # 价格左上角位于锦缎底边下方10像素
const IDLE_FORCE_LIMIT: float = 0.22 # 闲置透视倾斜强度，为检视最大倾斜的22%
const IDLE_SECONDS_MIN: float = 1.8 # 一次随机倾斜变化的最短秒数
const IDLE_SECONDS_MAX: float = 3.4 # 一次随机倾斜变化的最长秒数
const PACK_RENDER_SCALE: float = 2.0 # 商店卡包凹凸和贴纸封皮按2倍精度计算光影，适配2K窗口
const SCRAPER_HOP_HEIGHT := 10.0 # 刮刀指向时图面弹起的像素数
const SCRAPER_HOP_UP := 0.11 # 刮刀弹起的秒数
const SCRAPER_HOP_DOWN := 0.17 # 刮刀落回原货位的秒数
const PACK_PURCHASE_HOLD_SECONDS := 0.8 # 免费卡包的确认时长，也是颤抖达到最大幅度的时间
const PACK_PURCHASE_SHAKE_PIXELS := 4.0 # 长按完成前包装颤抖的最大逻辑像素幅度
const SCRAPER_PURCHASE_HOP_HEIGHT := 18.0 # 购买后刀身弹起的像素数
const SCRAPER_PURCHASE_FLASH := Color(1.55, 1.35, 1.0) # 购买后刀身短暂提亮的色调
const PackArt = preload("res://scripts/ui/pack_tear_art.gd")
const BattleStartButton = preload("res://scripts/ui/battle_start_button.gd")

var _reflow_tween: Tween
var _scraper_hop: Tween
var _reflow_offset := 0.0
var _visual: Control
var _hovered := false
var _gamepad_look := Vector2.INF
var _left_pressed := false
var _purchase_elapsed := 0.0
var _purchase_shake := Vector2.ZERO
var _hover_surface: InspectionCardSurface
var _idle_rng := RandomNumberGenerator.new()
var _idle_from := Vector2.ZERO
var _idle_target := Vector2.ZERO
var _idle_elapsed := 0.0
var _idle_duration := 1.0
var inspectable := false


func configure(art: Control, price: Control, is_inspectable: bool, enabled: bool, stacked: bool = false, service_name: String = "") -> void:
	var compact := not service_name.is_empty()
	if compact: art.size = Vector2(32, 32) # 棋盘下沿服务图标缩至32像素，点击与价格保持独立
	var art_height := ART_HEIGHT
	var footprint := Vector2(148, 48) if compact else (Vector2(art.size.x, art_height) if stacked else Vector2(maxf(TILE_SIZE.x, art.size.x), art_height + TILE_SIZE.y - ART_HEIGHT))
	custom_minimum_size = footprint
	size = footprint
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN # 高包装只扩大所在行，不拉高旁边单卡的实际命中范围
	mouse_filter = Control.MOUSE_FILTER_IGNORE if stacked else Control.MOUSE_FILTER_STOP
	inspectable = is_inspectable
	_visual = Control.new()
	_visual.size = Vector2(40, footprint.y) if compact else Vector2(footprint.x, art_height)
	_visual.pivot_offset = _visual.size * 0.5
	_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_visual)
	art.position = ((_visual.size - art.size) * 0.5).round()
	_visual.add_child(art)
	if is_inspectable:
		_hover_surface = InspectionCardSurface.new()
		_hover_surface.name = "ShopHoverSurface"
		_visual.add_child(_hover_surface)
	if stacked:
		price.free()
	else:
		price.position = Vector2(40, 22) if compact else Vector2(0, PRICE_TOP)
		price.size = Vector2(footprint.x - 40, 28) if compact else Vector2(footprint.x, 14)
		add_child(price)
		if compact:
			var caption := Label.new()
			caption.text = service_name
			caption.position = Vector2(40, 0)
			caption.size = Vector2(footprint.x - 40, 26)
			caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			caption.add_theme_font_size_override("font_size", 14) # 独立服务区的名称字号
			caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(caption)
	_set_mouse_ignore_recursive(art)
	set_purchase_enabled(enabled)
	if not stacked and not compact:
		mouse_entered.connect(set_pointer_hover.bind(true))
		mouse_exited.connect(set_pointer_hover.bind(false))
	set_process(false)


func _ready() -> void:
	if _hover_surface != null:
		var art := _visual.get_child(0) as Control
		var art_position := art.position
		var padding := InspectionCardSurface.PADDING if art is CardView else Vector2.ZERO
		if not art is CardView and not art.has_method("configure_inspection"):
			var pack := PackArt.new()
			_visual.add_child(pack)
			pack.setup(art)
			art = pack
		# 单卡留边容纳数值角标；向外扩展画布，不改变原商品占位和价格。
		_hover_surface.card = art as CardView
		var texture_scale := PACK_RENDER_SCALE if art.has_method("configure_inspection") else 1.0
		if art is CardView: texture_scale = 4.0 # 卡名保留高分辨率采样
		_hover_surface.setup_art(art, padding, texture_scale)
		_hover_surface.position = art_position - padding
		_hover_surface.effect.set_shader_parameter("use_flash", false)
		if art.has_method("configure_inspection"):
			art.configure_inspection(_hover_surface)
		_hover_surface.set_process(false)
		_set_mouse_ignore_recursive(_hover_surface)
		# 外观使用独立随机源，不能推进报价、开包或战斗的随机序列。
		_idle_rng.randomize()
		_next_idle_tilt()
	visibility_changed.connect(_sync_activity)
	_sync_activity()
	if requires_purchase_hold(): get_window().focus_exited.connect(cancel_purchase)


func _sync_activity() -> void:
	var active := is_visible_in_tree()
	if not active: cancel_purchase()
	set_process(active and _hover_surface != null)
	if _hover_surface != null:
		# 商品退出屏幕后，视口内的包装仍有独立的逐帧回调，需要一起暂停。
		_hover_surface.viewport.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED


func requires_purchase_hold() -> bool:
	return get_meta("offer", {}).get("kind") == "card_pack"


func begin_purchase() -> void:
	if _left_pressed or not get_meta("purchase_enabled", true): return
	_left_pressed = true
	if requires_purchase_hold() and int(get_meta("offer").get("price", 0)) > 0:
		purchase_hold_started.emit()


func finish_purchase(inside: bool) -> void:
	var clicked := _left_pressed and inside and not requires_purchase_hold()
	cancel_purchase()
	if clicked and get_meta("purchase_enabled", true): purchase_requested.emit()


func cancel_purchase() -> void:
	var was_pressed := _left_pressed
	_left_pressed = false
	_purchase_elapsed = 0.0
	if was_pressed and requires_purchase_hold(): purchase_hold_cancelled.emit()
	_visual.position -= _purchase_shake
	_purchase_shake = Vector2.ZERO


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _hover_surface != null and get_viewport().gui_get_hovered_control() == self:
		set_pointer_hover(true)
	if not event is InputEventMouseButton:
		return
	var mouse := event as InputEventMouseButton
	if mouse.pressed and _hover_surface != null and is_instance_valid(_hover_surface.card):
		_hover_surface.card.hide_effect_popup()
	if mouse.button_index == MOUSE_BUTTON_RIGHT and mouse.pressed:
		cancel_purchase()
		if inspectable:
			inspection_requested.emit()
		accept_event()
	elif mouse.button_index == MOUSE_BUTTON_LEFT:
		if mouse.pressed: begin_purchase()
		else: finish_purchase(Rect2(Vector2.ZERO, size).has_point(mouse.position))
		accept_event()


func set_pointer_hover(entered: bool) -> void:
	if _gamepad_look.is_finite() or (entered and Input.mouse_mode == Input.MOUSE_MODE_HIDDEN): return
	_set_hovered(entered)


func set_gamepad_hover(entered: bool) -> void:
	_gamepad_look = Vector2.ZERO if entered else Vector2.INF
	if entered and _hovered and _hover_surface != null and is_instance_valid(_hover_surface.card):
		_hover_surface.card.hide_effect_popup()
	_set_hovered(entered)


func set_gamepad_look(look: Vector2) -> void:
	_gamepad_look = look


func _set_hovered(entered: bool) -> void:
	if _hovered == entered:
		return
	_hovered = entered
	if not entered: cancel_purchase()
	if entered and get_meta("offer", {}).get("kind") == "scraper":
		_hop_scraper(SCRAPER_HOP_HEIGHT)
	if _hover_surface != null and is_instance_valid(_hover_surface.card):
		if entered and not _gamepad_look.is_finite(): _hover_surface.card.show_effect_popup(self)
		else: _hover_surface.card.hide_effect_popup()
	if not entered and _hover_surface != null:
		_next_idle_tilt()


func play_scraper_purchase() -> void:
	_hop_scraper(SCRAPER_PURCHASE_HOP_HEIGHT)
	_visual.modulate = SCRAPER_PURCHASE_FLASH
	_scraper_hop.parallel().tween_property(_visual, "modulate", Color.WHITE, SCRAPER_HOP_DOWN)


func _hop_scraper(height: float) -> void:
	if is_instance_valid(_scraper_hop): _scraper_hop.kill()
	_visual.modulate = Color.WHITE
	_scraper_hop = create_tween().set_trans(Tween.TRANS_QUAD)
	_scraper_hop.tween_property(_visual, "position:y", -height, SCRAPER_HOP_UP).set_ease(Tween.EASE_OUT)
	_scraper_hop.tween_property(_visual, "position:y", 0.0, SCRAPER_HOP_DOWN).set_ease(Tween.EASE_IN)


func _next_idle_tilt() -> void:
	_idle_from = _hover_surface.force
	_idle_target = Vector2(_idle_rng.randf_range(-IDLE_FORCE_LIMIT, IDLE_FORCE_LIMIT), _idle_rng.randf_range(-IDLE_FORCE_LIMIT, IDLE_FORCE_LIMIT))
	_idle_elapsed = 0.0
	_idle_duration = _idle_rng.randf_range(IDLE_SECONDS_MIN, IDLE_SECONDS_MAX)


func _process(delta: float) -> void:
	var target := _gamepad_look
	if not target.is_finite() and _hovered and Input.mouse_mode == Input.MOUSE_MODE_HIDDEN:
		_set_hovered(false)
	if not _hovered:
		_idle_elapsed = minf(_idle_elapsed + delta, _idle_duration)
		target = _idle_from.lerp(_idle_target, smoothstep(0.0, _idle_duration, _idle_elapsed))
		if _idle_elapsed >= _idle_duration:
			_next_idle_tilt()
	elif not target.is_finite():
		# 从固定商品区域取鼠标坐标，视觉倾斜不能反过来移动命中区域。
		var pointer := CrtProjection.local_mouse(self) - Vector2(_visual.position.x, 0.0) - _hover_surface.position - _hover_surface.content_padding
		var art_size := _hover_surface.size - _hover_surface.content_padding * 2.0
		target = ((pointer / art_size - Vector2.ONE * 0.5) * 2.0).clamp(-Vector2.ONE, Vector2.ONE)
	_hover_surface.update_pointer_force(target, delta)
	if not _left_pressed or not requires_purchase_hold(): return
	_purchase_elapsed += delta
	var progress := clampf(_purchase_elapsed / PACK_PURCHASE_HOLD_SECONDS, 0.0, 1.0)
	var offset := BattleStartButton.shake_offset(_purchase_elapsed, PACK_PURCHASE_SHAKE_PIXELS * progress)
	_visual.position += offset - _purchase_shake
	_purchase_shake = offset
	if progress >= 1.0 and int(get_meta("offer").get("price", 0)) <= 0:
		cancel_purchase()
		purchase_requested.emit()


func _set_mouse_ignore_recursive(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child: Node in node.get_children():
		_set_mouse_ignore_recursive(child)


func set_purchase_enabled(enabled: bool) -> void:
	if not enabled: cancel_purchase()
	set_meta("purchase_enabled", enabled)
	modulate.a = 1.0 if enabled else 0.5


func animate_reflow_from(previous_canvas_origin: Vector2) -> void:
	if is_instance_valid(_reflow_tween):
		_reflow_tween.kill()
	var delta := get_global_transform_with_canvas().basis_xform_inv(previous_canvas_origin - _visual.get_global_transform_with_canvas().origin)
	_set_reflow_offset(_reflow_offset + delta.x)
	_reflow_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_reflow_tween.tween_method(_set_reflow_offset, _reflow_offset, 0.0, REFLOW_SECONDS)


func _set_reflow_offset(value: float) -> void:
	# 所有直系可视子节点一起补位；图面的独立旋转不干扰价格。
	for child: Node in get_children():
		if child is Control:
			child.position.x += value - _reflow_offset
	_reflow_offset = value
