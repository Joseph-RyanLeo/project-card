extends ColorRect

const STORM_SHADER := preload("res://shaders/battle_fatigue_storm.gdshader")
const STORM_TINT := Color("#49ffff") # 风雾和微粒共用的青色
const FLASH_SECONDS := 0.28 # 红条单次亮起到熄灭的战斗秒数
const LEAD_SECONDS := 0.72 # 倒计时归零前启动风雾预兆的战斗秒数
const LAST_BAND_DELAY := 0.39 # 最晚一团风带相对风雾预兆的延迟
const LAST_BAND_SECONDS := 1.18 # 最晚一团风带从屏外扫过棋盘的时长
const REVEAL_END := LAST_BAND_DELAY + LAST_BAND_SECONDS
const MIST_SETTLE_SECONDS := 0.55 # 最后一团风带通过后，余雾继续铺开的战斗秒数
const CLEAR_SECONDS := 0.42 # 战斗结束后的散雾时长
const FAR_MIST_Z := -42 # 后层雾的绝对层级，位于棋盘绒面与随从阴影之间
const NEAR_MIST_Z_OFFSET := -2 # 前层薄雾随父级战斗特效层绘制，在卡牌上方、命中特效下方
const FAR_SWEEP_X := Vector2(-0.29, 1.67) # 远雾从屏外左侧到右侧的相对位置
const NEAR_SWEEP_X := Vector2(-0.53, 1.46) # 近雾前沿在画布上的起点和终点
const FAR_BANDS: Array[Vector4] = [
	Vector4(0.23, 0.27, 0.00, 1.28),
	Vector4(0.60, 0.26, 0.25, 1.22),
] # 后层各风带的相对高度、半宽、入场延迟和扫场时长
const NEAR_BANDS: Array[Vector4] = [
	Vector4(0.36, 0.22, 0.16, 1.24),
	Vector4(0.79, 0.21, LAST_BAND_DELAY, LAST_BAND_SECONDS),
] # 前层各风带的相对高度、半宽、入场延迟和扫场时长
const MOTE_GRID := Vector2i(6, 5) # 横纵分散微粒的区域数，每区安排一条微粒轨迹
const MOTE_SMALL_HALOS := Vector2i(4, 7) # 普通光点的外光半径范围（像素）
const MOTE_LARGE_HALOS := Vector2i(11, 14) # 少量光点的较大外光半径范围（像素）
const MOTE_LARGE_EVERY := 5 # 每隔几条轨迹安排一个较大的微粒
const MOTE_EDGE_FADE := 0.022 # 粒子在四周自然淡出的距离，按画布比例
const MOTE_HALO_ALPHA := 0.37 # 单层粒子外光在紧贴核心处的最高透明度
const MOTE_LIFETIMES := Vector2(0.55, 1.55) # 微粒从出生到淡出的战斗秒数范围
const MOTE_DRIFT_X := Vector2(0.055, 0.145) # 微粒每战斗秒前移的画布宽度比例范围
const MOTE_DRIFT_Y := Vector2(-0.06, 0.035) # 微粒每战斗秒升降的画布高度比例范围
const MOTE_TURN := Vector2(0.009, 0.013) # 微粒在随风漂移时轻微摆动的画布比例


class FogMote:
	var origin: Vector2
	var velocity: Vector2
	var start_at: float
	var lifetime: float
	var rest: float
	var texture: ImageTexture


var _clock: BattleController
var _time_bar: Control
var _mist_layers: Array[ShaderMaterial] = []
var _motes: Node2D
var _mote_tracks: Array[FogMote] = []
var _started_at := 0.0
var _elapsed := 0.0
var _damage_started_at := INF
var _fade_started_at := INF


func play(bounds: Vector2, clock: BattleController, time_bar: Control, started_at: float) -> void:
	_clock = clock
	_time_bar = time_bar
	_started_at = started_at
	_elapsed = maxf(0.0, _clock.elapsed_seconds - _started_at)
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_configure_mist(self, bounds, true)
	var backdrop := ColorRect.new()
	backdrop.name = "FarMist"
	add_child(backdrop)
	_configure_mist(backdrop, bounds, false)
	_motes = Node2D.new()
	_motes.name = "FogMotes"
	_motes.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_motes.draw.connect(_draw_motes)
	add_child(_motes)
	_prepare_motes()
	_update_visuals()


func start_damage() -> void:
	_elapsed = maxf(0.0, _clock.elapsed_seconds - _started_at)
	_damage_started_at = _elapsed
	_time_bar.set_storm_flash(1.0)
	_update_visuals()


func _configure_mist(layer: ColorRect, bounds: Vector2, near: bool) -> void:
	layer.size = bounds
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.z_as_relative = near
	layer.z_index = NEAR_MIST_Z_OFFSET if near else FAR_MIST_Z
	var mist := ShaderMaterial.new()
	mist.shader = STORM_SHADER
	mist.set_shader_parameter("board_size", bounds)
	mist.set_shader_parameter("storm_tint", STORM_TINT)
	mist.set_shader_parameter("near_layer", near)
	var sweep_path := NEAR_SWEEP_X if near else FAR_SWEEP_X
	mist.set_shader_parameter("wind_travel", sweep_path.y - sweep_path.x)
	layer.material = mist
	_mist_layers.append(mist)


func finish() -> void:
	_elapsed = maxf(_elapsed, _clock.elapsed_seconds - _started_at)
	_fade_started_at = maxf(_elapsed, REVEAL_END) if is_finite(_damage_started_at) else _elapsed


func _process(delta: float) -> void:
	# 平时对齐结算时钟，结算后只接着播放散雾动画。
	if is_finite(_fade_started_at):
		_elapsed += delta * _clock.battle_speed_multiplier
	else:
		_elapsed = maxf(0.0, _clock.elapsed_seconds - _started_at)
	_update_visuals()


func _update_visuals() -> void:
	if is_finite(_damage_started_at):
		_time_bar.set_storm_flash(1.0 - smoothstep(0.0, FLASH_SECONDS, _elapsed - _damage_started_at))
	var progress := minf(_elapsed / REVEAL_END, 1.0)
	var opacity := 1.0 - smoothstep(0.0, CLEAR_SECONDS, _elapsed - _fade_started_at)
	var settled := smoothstep(REVEAL_END, REVEAL_END + MIST_SETTLE_SECONDS, _elapsed)
	for mist: ShaderMaterial in _mist_layers:
		mist.set_shader_parameter("visual_age", _elapsed)
		mist.set_shader_parameter("progress", progress)
		mist.set_shader_parameter("opacity", opacity)
		mist.set_shader_parameter("settled", settled)
	if settled < 1.0:
		_update_wind_bands(_mist_layers[0], NEAR_BANDS, NEAR_SWEEP_X)
		_update_wind_bands(_mist_layers[1], FAR_BANDS, FAR_SWEEP_X)
	_motes.modulate.a = opacity
	_motes.queue_redraw()
	if opacity <= 0.0: queue_free()


func _update_wind_bands(mist: ShaderMaterial, bands: Array[Vector4], path: Vector2) -> void:
	var moving_bands := PackedVector4Array()
	for band: Vector4 in bands:
		var progress := clampf((_elapsed - band.z) / band.w, 0.0, 1.0)
		moving_bands.append(Vector4(lerpf(path.x, path.y, progress), band.x, band.y, progress))
	mist.set_shader_parameter("wind_bands", moving_bands)


func _near_band(height: float) -> Vector4:
	return NEAR_BANDS[0] if absf(height - NEAR_BANDS[0].x) < absf(height - NEAR_BANDS[1].x) else NEAR_BANDS[1]


func _prepare_motes() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 0x49FFFF # 视觉专用种子，重看时的微粒节奏一致。
	var textures: Dictionary[int, ImageTexture] = {}
	for row: int in MOTE_GRID.y:
		for column: int in MOTE_GRID.x:
			var mote := FogMote.new()
			var jitter := Vector2(random.randf_range(0.18, 0.82), random.randf_range(0.18, 0.82))
			mote.origin = (Vector2(column, row) + jitter) / Vector2(MOTE_GRID)
			mote.velocity = Vector2(random.randf_range(MOTE_DRIFT_X.x, MOTE_DRIFT_X.y), random.randf_range(MOTE_DRIFT_Y.x, MOTE_DRIFT_Y.y))
			var wind_arrival := inverse_lerp(NEAR_SWEEP_X.x, NEAR_SWEEP_X.y, mote.origin.x)
			var band := _near_band(mote.origin.y)
			mote.start_at = band.z + wind_arrival * band.w + random.randf_range(-0.11, 0.41)
			mote.lifetime = random.randf_range(MOTE_LIFETIMES.x, MOTE_LIFETIMES.y)
			mote.rest = random.randf_range(0.18, 0.9)
			var halos := MOTE_LARGE_HALOS if _mote_tracks.size() % MOTE_LARGE_EVERY == 0 else MOTE_SMALL_HALOS
			var radius := roundi(random.randf_range(halos.x, halos.y))
			if not textures.has(radius): textures[radius] = _make_mote_texture(radius)
			mote.texture = textures[radius]
			_mote_tracks.append(mote)


func _make_mote_texture(halo_radius: int) -> ImageTexture:
	var side := halo_radius * 2 + 1
	var center := Vector2(halo_radius, halo_radius)
	var image := Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	for y: int in side:
		for x: int in side:
			# 按到中心方形像素边缘的距离平滑衰减，四周共用同一条亮度曲线。
			var outside := (Vector2(x, y) - center).abs() - Vector2(0.5, 0.5)
			var distance := outside.max(Vector2.ZERO).length()
			var alpha := MOTE_HALO_ALPHA * (1.0 - smoothstep(0.0, float(halo_radius), distance))
			image.set_pixel(x, y, Color(STORM_TINT, alpha))
	image.set_pixel(halo_radius, halo_radius, STORM_TINT)
	return ImageTexture.create_from_image(image)


func _draw_motes() -> void:
	for mote: FogMote in _mote_tracks:
		var elapsed := _elapsed - mote.start_at
		if elapsed < 0.0: continue
		var period := mote.lifetime + mote.rest
		var age := fposmod(elapsed, period)
		if age >= mote.lifetime: continue
		var cycle := floorf(elapsed / period)
		var origin := mote.origin + Vector2(sin(cycle * 2.4), sin(cycle * 3.8)) * MOTE_TURN
		var phase := age * 4.1 + mote.origin.y * TAU
		# 最亮时掠过各自的区域中心，让向右漂移的微粒也留在左侧边缘附近。
		var uv := origin + mote.velocity * (age - mote.lifetime * 0.42)
		uv += Vector2(sin(phase), cos(phase * 0.83)) * MOTE_TURN
		var life := age / mote.lifetime
		var alpha := smoothstep(0.0, 0.21, life) * (1.0 - smoothstep(0.48, 1.0, life))
		var edge_distance := minf(minf(uv.x, 1.0 - uv.x), minf(uv.y, 1.0 - uv.y))
		alpha *= smoothstep(0.0, MOTE_EDGE_FADE, edge_distance)
		var origin_px := (uv * size - mote.texture.get_size() * 0.5).round()
		_motes.draw_texture(mote.texture, origin_px, Color(Color.WHITE, alpha))
