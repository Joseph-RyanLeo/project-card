extends Control

## 新棋盘顶栏读取真实迷宫状态，不维护另一份金币、天数或失败保护。
const HUD_DIR := "res://assets/ui/board_revision_20261019/"
const RuneNumber = preload("res://scripts/ui/rune_number_display.gd")
const GOLD_ICON: Texture2D = preload("res://assets/ui/board_revision_20261019/gold_icon.png")
const GOLD_TRACK: Texture2D = preload("res://assets/ui/board_revision_20261019/gold_track.png")
const GOLD_DELTA_PLUS: Texture2D = preload("res://assets/ui/currency/gold_delta_plus.png")
const GOLD_DELTA_MINUS: Texture2D = preload("res://assets/ui/currency/gold_delta_minus.png")
const GOLD_FLASH_SHADER = preload("res://shaders/emblem_fusion_white.gdshader")
const GOLD_ICON_POSITION := Vector2(788, 7) # 棋盘原图上金币的左上角，与镜像金币素材像素对齐
const GOLD_TRACK_POSITION := Vector2(723, 8) # 底板原图中金额槽的左上角
const GOLD_BUMP_HEIGHT := 3.0 # 落袋时金币图标向上弹起的整数像素数
const GOLD_BUMP_SCALE := 1.16 # 落袋时金币图标保持比例放大的峰值
const GOLD_BUMP_TIME := 0.15 # 金币图标从轻弹到回位的秒数
const GOLD_FLASH_TIME := 0.075 # 白色闪光消退的秒数，比轻弹短
const GOLD_PULSE_TIME := 0.26 # 圆形脉冲与白色碎光的存续时长
const GOLD_PULSE_PIXEL_SIZE := 2 # 每个光圈像素占顶栏素材的 2×2 像素
# 每帧依次记录内半径、外半径（像素格）及内缘保留像素的比例。
const GOLD_PULSE_SHAPES: Array[Vector3] = [
	Vector3(5, 8, 1.0),
	Vector3(6, 9, 1.0),
	Vector3(7, 10, 0.92),
	Vector3(8, 11, 0.70),
	Vector3(9, 12, 0.44),
	Vector3(10, 13, 0.22),
	Vector3(11, 14, 0.08),
]
const GOLD_PULSE_FRONT_WIDTH := 1.45 # 波前连续发光的厚度，单位为像素格
const GOLD_PULSE_RIM_WIDTH := 0.5 # 波前最外侧白金描边的厚度，单位为像素格
const GOLD_PULSE_WHITE_DEPTH := 0.9 # 纯白到此深度结束，扣除白金描边后占 0.4 像素格
const GOLD_PULSE_AMBER_DEPTH := 2.0 # 浅琥珀色向内延伸的最大深度，单位为像素格
const GOLD_PULSE_FADE_START := 0.71 # 光圈推进到末段时整体淡出的起始进度
const GOLD_PULSE_CORE := Color("ffffff") # 外圈波前和白色碎光的高亮
const GOLD_PULSE_HALO := Color("ffffd4") # 波前最外侧的白金色
const GOLD_PULSE_PALE_GOLD := Color("fff1b6") # 纯白内侧、连续波前末端的浅金色
const GOLD_PULSE_AMBER := Color("ffdc8e") # 从波前过渡到内圈碎光的浅琥珀色
const GOLD_PULSE_TRAIL := Color("f4c46a") # 波前内侧逐点消散的金色余光
const GOLD_SPARK_FADE_START := 0.82 # 碎光保持到脉冲末段，再开始淡出
const GOLD_SPARK_RADIUS := Vector3(12, 20, 37) # 碎光起点、最近终点和最远终点的半径
const GOLD_SPARK_COUNT := 11 # 每次落币飞散的白色碎光颗数
const GOLD_SPARK_CROSS_START := 0.30 # 部分碎光从方形亮点展开为十字的进度
const GOLD_SPARK_CROSS_RADIUS := Vector2(2, 1) # 十字展开和收尾时，中心到尖端的像素长度
const GOLD_PULSE_LIMIT := 3 # 连续落币时同时显示的脉冲上限
const GOLD_PULSE_PHASE_STEP := 0.53 # 相邻落币的碎光方向错开的弧度
const GOLD_NUMBER_Y := 15 # 左右两组金币数字共用的顶边
const GOLD_DELTA_POSITION := Vector2(818, GOLD_NUMBER_Y) # 待入账或待扣金额从金币图标右侧开始
const GOLD_DELTA_GAP := 2 # 正负号和同字号数字之间的像素间距
const GOLD_SETTLE_DELAY := 2.0 # 最后一枚抵达后，待结算金额停留的秒数
const GOLD_SETTLE_SECONDS := 0.36 # 余额与本笔金额同步滚动的时长
static var _gold_pulse_frames: Array[ImageTexture] = []
var main: Control
var _signature: Array = []
var _preview_day := 0
var _preview_marker: Texture2D
var _tracks := {}
var _marker: Texture2D
var _day_rolling := false
var _shield: Texture2D
var _gold: RuneNumber
var _pending_gold: RuneNumber
var _gold_delta := 0
var _transfer_balance := -1
var _gold_settlement: Tween
var _gold_icon: TextureRect
var _gold_flash := ShaderMaterial.new()
var _gold_bump: Tween
var _gold_impacts: Array[Vector2] = [] # 每圈脉冲的经过时间与碎光起始角度
var _gold_spark_phase := 0.0

static func hud_texture(key: String) -> Texture2D:
	var original: Texture2D = load(HUD_DIR + key + ".png")
	if not key.ends_with("_label"): return original
	# 两层顶栏共用原生像素字的轮廓，深色岩面和夜晚用浅金保持对比。
	var mask := original.get_image()
	mask.convert(Image.FORMAT_RGBA8)
	for y in mask.get_height():
		for x in mask.get_width():
			mask.set_pixel(x, y, Color(Color("ffda8a"), mask.get_pixel(x,y).a))
	return ImageTexture.create_from_image(mask)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _gold_pulse_frames.is_empty(): _gold_pulse_frames = _make_gold_pulse_frames()
	size = Vector2(902, 39) # 顶栏只占用棋盘顶部，不遮挡内容输入
	for key: String in ["floor_label", "floor_track", "day_label", "day_track", "life_track", "life_heart"]:
		_tracks[key] = hud_texture(key)
	_marker = load(HUD_DIR + "floor_marker.png")
	_shield = load(HUD_DIR + "life_shield.png")
	_gold = RuneNumber.new()
	_gold.name = "GoldAmount"
	_gold.character_spacing = -1 # 相邻数字仅重合黑色描边，七位余额仍能完整放进金币槽
	add_child(_gold)
	_pending_gold = RuneNumber.new()
	_pending_gold.name = "PendingGoldAmount"
	_pending_gold.number_style = _gold.number_style
	_pending_gold.character_spacing = _gold.character_spacing
	_pending_gold.position = GOLD_DELTA_POSITION + Vector2(GOLD_DELTA_PLUS.get_width() + GOLD_DELTA_GAP, 0)
	_pending_gold.hide()
	add_child(_pending_gold)
	_gold_icon = TextureRect.new()
	_gold_icon.name = "GoldLandingIcon"
	_gold_icon.texture = GOLD_ICON
	_gold_icon.flip_h = true
	_gold_icon.position = GOLD_ICON_POSITION
	_gold_icon.size = GOLD_ICON.get_size()
	_gold_icon.pivot_offset = _gold_icon.size * 0.5
	_gold_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gold_flash.shader = GOLD_FLASH_SHADER
	_gold_icon.material = _gold_flash
	_gold_icon.hide()
	add_child(_gold_icon)

# 编辑器没有运行中的迷宫，静态样例只复用正式的图标和数字布局。
func preview_day(day: int, period: int) -> void:
	_preview_day = day
	_reset_gold_transfer(30)
	preview_period(period)


func preview_period(period: int) -> void:
	var icon := "day_sun_red.png"
	if period == ShortMazeRunState.Period.DAWN: icon = "day_sun_gold.png"
	if period == ShortMazeRunState.Period.NIGHT: icon = "day_moon.png"
	_preview_marker = load(HUD_DIR + icon)
	queue_redraw()


func _process(delta: float) -> void:
	if not _gold_impacts.is_empty():
		for index: int in range(_gold_impacts.size() - 1, -1, -1):
			_gold_impacts[index].x += delta
			if _gold_impacts[index].x >= GOLD_PULSE_TIME: _gold_impacts.remove_at(index)
		queue_redraw()
	if not is_visible_in_tree() or main == null: return
	_update_gold_amount()
	if main.maze_controller == null: return
	var maze: Node = main.maze_controller
	var signature: Array = [maze.run.day, maze.run.round_index, int(maze.content.get("floor", 1)), main.run_reward_state.gold, maze.run.failure_protection]
	var hud: Control = maze._status
	var rolling: bool = is_instance_valid(hud._roll) and hud._roll.is_running()
	if rolling or _day_rolling: queue_redraw()
	_day_rolling = rolling
	if signature == _signature: return
	_signature = signature
	queue_redraw()

func gold_target() -> Vector2:
	return get_global_transform_with_canvas() * (GOLD_ICON_POSITION + GOLD_ICON.get_size() * 0.5)

func _update_gold_amount() -> void:
	var amount := _transfer_balance
	if amount < 0:
		amount = int(main.maze_controller.displayed_event_gold() if main.maze_controller != null else main.run_reward_state.gold)
	_gold.text = str(amount)
	_gold.position = Vector2(roundf(755 - _gold.size.x * 0.5), GOLD_NUMBER_Y) # 大卢恩金额按实际字形宽度居中

func begin_gold_transfer(balance: int) -> void:
	_reset_gold_transfer(balance)

func set_gold_delta(amount: int) -> void:
	if amount == _gold_delta: return
	_gold_delta = amount
	_pending_gold.visible = amount != 0
	_pending_gold.text = str(absi(amount))
	_pending_gold.set_stat_format(RuneNumber.STAT_GAIN_COLOR if amount > 0 else RuneNumber.STAT_LOSS_COLOR)
	queue_redraw()

func settle_gold_transfer() -> void:
	var amount := _gold_delta
	_gold_settlement = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_gold_settlement.tween_interval(GOLD_SETTLE_DELAY)
	_gold_settlement.tween_method(_roll_gold_settlement.bind(_transfer_balance, amount), 0.0, float(amount), GOLD_SETTLE_SECONDS)
	_gold_settlement.finished.connect(reset_gold_transfer, CONNECT_ONE_SHOT)

func _roll_gold_settlement(moved: float, balance: int, amount: int) -> void:
	# 两处数字使用同一帧算出的整枚金币数，确保从一侧移出的金额等于另一侧增加或扣除的金额。
	var posted := roundi(moved)
	_transfer_balance = balance + posted
	set_gold_delta(amount - posted)
	_update_gold_amount()

func reset_gold_transfer() -> void:
	_reset_gold_transfer(-1)

func _reset_gold_transfer(balance: int) -> void:
	if is_instance_valid(_gold_settlement): _gold_settlement.kill()
	_gold_settlement = null
	_transfer_balance = balance
	set_gold_delta(0)
	_update_gold_amount()

func bump_gold_icon() -> void:
	_update_gold_amount()
	if is_instance_valid(_gold_bump): _gold_bump.kill()
	_gold_icon.show()
	_set_gold_icon_impact(0.0)
	_gold_bump = create_tween()
	_gold_bump.tween_method(_set_gold_icon_impact, 0.0, GOLD_BUMP_TIME, GOLD_BUMP_TIME)
	_gold_bump.tween_callback(func():
		_gold_icon.hide()
		queue_redraw())

func land_gold_coin() -> void:
	bump_gold_icon()
	# 同一帧多枚同时落袋时共用一圈，避免瞬间把整块顶栏刷白。
	if not _gold_impacts.is_empty() and _gold_impacts[-1].x == 0.0: return
	_gold_spark_phase = fposmod(_gold_spark_phase + GOLD_PULSE_PHASE_STEP, TAU)
	_gold_impacts.append(Vector2(0.0, _gold_spark_phase))
	if _gold_impacts.size() > GOLD_PULSE_LIMIT: _gold_impacts.pop_front()

static func _make_gold_pulse_frames() -> Array[ImageTexture]:
	var frames: Array[ImageTexture] = []
	var radius := int(GOLD_PULSE_SHAPES[-1].y)
	var diameter := radius * 2
	var center := Vector2.ONE * (radius - 0.5)
	var noise := RandomNumberGenerator.new()
	for shape: Vector3 in GOLD_PULSE_SHAPES:
		var image := Image.create_empty(diameter, diameter, false, Image.FORMAT_RGBA8)
		# 每帧用同一组格点阈值。随着保留比例下降，像素逐颗散掉。
		noise.seed = 917
		for y: int in diameter:
			for x: int in diameter:
				var threshold := noise.randf()
				var offset := Vector2(x, y) - center
				var distance := offset.length()
				if distance < shape.x or distance >= shape.y: continue
				var depth := shape.y - distance
				# 波前保留完整的一圈。越靠近内缘，留存的像素越少。
				var coverage := lerpf(1.0, shape.z, smoothstep(GOLD_PULSE_FRONT_WIDTH, shape.y - shape.x, depth))
				if threshold > coverage: continue
				var tint := GOLD_PULSE_TRAIL
				if depth <= GOLD_PULSE_RIM_WIDTH:
					tint = GOLD_PULSE_HALO
				elif depth <= GOLD_PULSE_WHITE_DEPTH:
					tint = GOLD_PULSE_CORE
				elif depth <= GOLD_PULSE_FRONT_WIDTH:
					tint = GOLD_PULSE_PALE_GOLD
				elif depth <= GOLD_PULSE_AMBER_DEPTH:
					tint = GOLD_PULSE_AMBER
				image.set_pixel(x, y, tint)
		frames.append(ImageTexture.create_from_image(image))
	return frames

func _draw_gold_impacts() -> void:
	var center := (GOLD_ICON_POSITION + GOLD_ICON.get_size() * 0.5).round()
	for impact: Vector2 in _gold_impacts:
		var progress := impact.x / GOLD_PULSE_TIME
		var fade := 1.0 - progress
		var travel := 1.0 - fade * fade
		# 每帧贴图的显示尺寸相同，扩散时只有亮起的像素格发生变化。
		var frame_index := mini(floori(progress * _gold_pulse_frames.size()), _gold_pulse_frames.size() - 1)
		var frame := _gold_pulse_frames[frame_index]
		var frame_size := frame.get_size() * GOLD_PULSE_PIXEL_SIZE
		var wave_opacity := 1.0 - smoothstep(GOLD_PULSE_FADE_START, 1.0, progress)
		draw_texture_rect(frame, Rect2(center - frame_size * 0.5, frame_size), false, Color(Color.WHITE, wave_opacity))
		var brightness := lerpf(0.58, 1.0, smoothstep(0.25, 0.68, progress))
		brightness *= 1.0 - smoothstep(GOLD_SPARK_FADE_START, 1.0, progress)
		var spark_color := Color(GOLD_PULSE_CORE, brightness)
		for spark: int in GOLD_SPARK_COUNT:
			var angle := TAU * float(spark) / GOLD_SPARK_COUNT + float(spark % 3 - 1) * 0.14
			var direction := Vector2.from_angle(impact.y + angle)
			# 错开各颗的飞行距离，让结束时的碎光分布在不同半径上。
			var reach := float(spark * 7 % GOLD_SPARK_COUNT) / (GOLD_SPARK_COUNT - 1)
			var outer_radius := lerpf(GOLD_SPARK_RADIUS.y, GOLD_SPARK_RADIUS.z, reach)
			var distance := lerpf(GOLD_SPARK_RADIUS.x, outer_radius, travel)
			var point := (center + direction * distance).round()
			if spark % 3 == 0 and progress >= GOLD_SPARK_CROSS_START:
				var arm := GOLD_SPARK_CROSS_RADIUS.x if progress < GOLD_SPARK_FADE_START else GOLD_SPARK_CROSS_RADIUS.y
				draw_rect(Rect2(point - Vector2(arm, 0), Vector2(arm * 2.0 + 1.0, 1.0)), spark_color)
				draw_rect(Rect2(point - Vector2(0, arm), Vector2(1.0, arm * 2.0 + 1.0)), spark_color)
			else:
				draw_rect(Rect2(point - Vector2.ONE, Vector2(2, 2)), spark_color)

func _set_gold_icon_impact(elapsed: float) -> void:
	var bump := 1.0 - elapsed / GOLD_BUMP_TIME
	var flash := maxf(0.0, 1.0 - elapsed / GOLD_FLASH_TIME)
	_gold_icon.position.y = GOLD_ICON_POSITION.y - roundf(GOLD_BUMP_HEIGHT * bump * bump)
	_gold_icon.scale = Vector2.ONE * lerpf(1.0, GOLD_BUMP_SCALE, bump * bump)
	_gold_flash.set_shader_parameter("white_amount", flash * flash)
	queue_redraw()

func _draw() -> void:
	if _tracks.is_empty(): return
	# 只画透明图标，让木框本身接收昼夜光照。
	draw_texture(_tracks.floor_label, Vector2(49, 16))
	draw_texture(_tracks.floor_track, Vector2(98, 17))
	draw_texture(_tracks.day_label, Vector2(174, 16))
	draw_texture(_tracks.day_track, Vector2(206, 17))
	draw_texture(_tracks.life_track, Vector2(651, 8))
	draw_texture(GOLD_TRACK, GOLD_TRACK_POSITION)
	draw_set_transform(Vector2(700 + _tracks.life_heart.get_width(), 10), 0, Vector2(-1, 1))
	draw_texture(_tracks.life_heart, Vector2.ZERO)
	if not _gold_icon.visible:
		draw_set_transform(GOLD_ICON_POSITION + Vector2(GOLD_ICON.get_width(), 0), 0, Vector2(-1, 1))
		draw_texture(GOLD_ICON, Vector2.ZERO)
	draw_set_transform(Vector2.ZERO)
	if _gold_delta != 0:
		var sign_texture := GOLD_DELTA_PLUS if _gold_delta > 0 else GOLD_DELTA_MINUS
		var sign_color: Color = RuneNumber.STAT_GAIN_COLOR if _gold_delta > 0 else RuneNumber.STAT_LOSS_COLOR
		var sign_y := floorf((RuneNumber.LARGE_HEIGHT - sign_texture.get_height()) * 0.5)
		draw_texture(sign_texture, GOLD_DELTA_POSITION + Vector2(0, sign_y), sign_color)
	if not _gold_impacts.is_empty(): _draw_gold_impacts()
	if _preview_day > 0:
		var slot := (_preview_day - 1) % ShortMazeRunState.DAYS
		draw_texture(_marker, Vector2(119 if _preview_day > ShortMazeRunState.DAYS else 105,18))
		draw_texture(_preview_marker,Vector2(213 + 14 * slot,18))
		for i in 2: draw_texture_rect(_shield,Rect2(663 + i * 17,14,14,14),false)
		return
	if _signature.is_empty(): return
	draw_texture(_marker, Vector2(105 + 14 * clampi(int(_signature[2]) - 1, 0, 2), 18))
	# 复用世界顶栏同一份滚轮进度；棋盘重建也不会重启或跳过日内切换。
	var hud: Control = main.maze_controller._status
	for index: int in hud._slots.size():
		for marker: TextureRect in [hud._fronts[index], hud._backs[index]]:
			if marker.texture == null: continue
			var offset := Vector2(0, roundf(marker.position.y))
			var clipped := Rect2(offset, hud.MARKER_SIZE).intersection(Rect2(Vector2.ZERO, hud.MARKER_SIZE))
			if clipped.has_area():
				draw_texture_rect_region(marker.texture, Rect2(Vector2(213 + 14 * index, 18) + clipped.position, clipped.size), Rect2(clipped.position - offset, clipped.size))
	for index: int in clampi(int(_signature[4]), 0, 2):
		draw_texture_rect(_shield, Rect2(663 + index * 17, 14, 14, 14), false)
