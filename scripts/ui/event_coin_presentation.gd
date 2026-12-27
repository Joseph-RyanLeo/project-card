extends Node2D

## 事件收款和商店付款共用金币绘制、轨迹和多音轨播放器。
signal coin_landed(remaining: int)
signal coin_emitted(remaining: int)
signal coin_returned
signal payment_ready
signal finished
const COIN_SPIN: Texture2D = preload("res://assets/ui/currency/gold_coin_spin.png")
const COIN_FRAME_SIZE := Vector2i(25, 27) # GIF 的原生帧尺寸
const COIN_FRAME_SECONDS := 0.01 # GIF 每帧的原始间隔
const COIN_FRAME_WIDTHS := [25, 25, 22, 20, 19, 19, 18, 18, 17, 15, 11, 9, 8,
	9, 11, 15, 17, 18, 18, 19, 19, 20, 22, 25, 25] # 每帧不透明轮廓的宽度，供阴影跟随
const CLINK: AudioStream = preload("res://assets/audio/ui/event_coin.mp3")
const REST_OFFSET := Vector2(89, 35) # 散布增大后把中心略往右放，给金额文字留出原有空间
const SPREAD := Vector2(45, 19) # 金币围绕金额散开的横纵范围
const REWARD_PAUSE := 0.7 # 金额文案出现后到第一枚金币飞出的停顿
const EMISSION_INTERVAL := 0.15 # 每多一枚金币，出场窗口延长的秒数
const MAX_EMISSION_WINDOW := 3.0 # 从第一枚到最后一枚离开金额文字的最长时长
const SCATTER_TIME := 0.21 # 金币从奖励位置散到桌面的时长
const HOVER_END := 0.34 # 单枚金币从文字出现，到离开桌面飞向余额栏的间隔
const FLIGHT_TIME := 0.46 # 单枚金币飞向余额栏的时长
const HOVER_HEIGHT := 24.0 # 金币展开后离桌面的浮空高度
const HOVER_BOB := 4.0 # 悬浮期间金币上下漂动的像素幅度
const HOVER_RATE := 1.75 # 悬浮期间每秒上下漂动的次数
const FLIGHT_CONTROL_POSITION := 0.45 # 弧线控制点位于起点到终点的水平比例
const FLIGHT_CONTROL_RISE := 32.0 # 弧线控制点比余额图标高出的像素数
const SHADOW_RADIUS := 9.0 # 金币正面朝向镜头时的投影半宽
const SHADOW_DEPTH := 0.31 # 投影纵向为半径的比例
const SHADOW_COLOR := Color(0.15, 0.07, 0.04, 0.33) # 悬浮金币在纸面上的阴影色
const TRAIL_SAMPLE_TIME := 0.042 # 从当前时刻回看轨迹的秒数
const TRAIL_LENGTH := 34.0 # 飞得最快时拖尾也只延伸的像素数
const TRAIL_COLOR := Color("ffcf66") # 短拖尾的暖金色
const SPARK_INTERVAL := 0.064 # 飞行中每枚金币留下碎光的间隔
const SPARK_LIFETIME := 0.19 # 碎光离开飞行轨迹后继续漂移的时长
const SPARK_DRIFT := 54.0 # 飞行碎光向轨迹两侧漂散的速度
const BURST_TIME := 0.28 # 奖励从金额文字处爆开后消散的秒数
const BURST_RADIUS := 30.0 # 扩散金环的最大半径
const BURST_SPARKS := 12 # 每次爆开的碎光数，与实际奖励枚数独立
const PITCH_STEP := 0.08 # 每枚连续抵达后提高的音调倍率
const PITCH_MAX := 1.52 # 连续金币声的音调上限
const COIN_VOLUME_DB := -10.0 # 单次钱币声响度，给连续叠音留出余量
const PURCHASE_OFFSET := Vector2(-13, 15) # 付费金币从余额图标附近跳出
const PURCHASE_SPREAD := Vector2(12, 10) # 付费金币在图标周围的散开范围
const PURCHASE_HOVER_HEIGHT := 6.0 # 余额在画面上沿，跳出时只做小幅上抬
const PURCHASE_FLIGHT_DIP := 64.0 # 商店金币的弧线向下偏离直线的控制点距离
const PURCHASE_EMISSION_WINDOW := 1.5 - HOVER_END - FLIGHT_TIME - 0.05 # 总预算扣掉展开、飞行和末帧余量
const RETURN_PAUSE := 0.16 # 取消后在空中浮动再起飞的最短等待时间
const RETURN_POP_SECONDS := 0.15 # 已入包的金币重新跃出包装的时长
const RETURN_STAGGER := 0.075 # 退回的金币逐枚起飞的间隔
const RETURN_POP_SPREAD := Vector2(18, 7) # 已入包的金币重新跳出时的纵横散布
const RETURN_POP_HEIGHT := 25.0 # 已入包的金币重新跳离包装的高度

var _shadow_layer: Node2D
var _origin := Vector2.ZERO
var _target: Callable
var _positions := PackedVector2Array()
var _launches := PackedFloat32Array()
var _landed := 0
var _emitted := 0
var _spending := false
var _elapsed := 0.0
var _burst_at := -1.0 # 快收或售卡时，未出场金币共用的爆发时刻
var _completed := false
var _audio: AudioStreamPlayer
var _awaiting_payment := false
var _return_elapsed := -1.0
var _return_from := PackedVector2Array()
var _return_pack := Vector2.ZERO
var _returned := 0


func _ready() -> void:
	set_process(false)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func play(amount: int, origin: Vector2, target: Callable, spending: bool = false, reward_offset: Vector2 = REST_OFFSET) -> void:
	_origin = origin
	_target = target
	_spending = spending
	if not spending:
		# 将桌面投影与同一帧画出的金币、光点、拖尾分开。
		_shadow_layer = Node2D.new()
		_shadow_layer.show_behind_parent = true
		_shadow_layer.material = preload("res://shaders/pixel_shadow.tres")
		_shadow_layer.draw.connect(_draw_shadows)
		add_child(_shadow_layer)
	_elapsed = 0.0 if spending else -REWARD_PAUSE
	var emission_window := minf((amount - 1) * EMISSION_INTERVAL, PURCHASE_EMISSION_WINDOW if spending else MAX_EMISSION_WINDOW)
	for index: int in amount:
		# 等角递进避免金币只落成一条线；表现不消耗迷宫随机数。
		var angle := index * 2.399963
		var spread := sqrt((index + 0.5) / amount)
		_positions.append(origin + (PURCHASE_OFFSET if spending else reward_offset) + Vector2(cos(angle), sin(angle)) * (PURCHASE_SPREAD if spending else SPREAD) * spread)
		var fraction := float(index) / maxi(1, amount - 1)
		_launches.append(HOVER_END + emission_window * (1.0 - pow(1.0 - fraction, 1.85)))
	_audio = AudioStreamPlayer.new()
	var tracks := AudioStreamPolyphonic.new()
	tracks.polyphony = clampi(amount, 1, 64) # 短促金币音可彼此重叠
	_audio.stream = tracks
	add_child(_audio)
	_audio.play()
	set_process(true)
	queue_redraw()


func burst_remaining() -> void:
	if _spending or _completed or _burst_at >= 0.0: return
	_elapsed = maxf(0.0, _elapsed)
	for index: int in range(_landed, _launches.size()):
		# 只提前尚未出现的金币，悬浮及在途金币保留自己的起飞时间。
		if _emission_time(index) > _elapsed:
			_launches[index] = _elapsed + HOVER_END
			_burst_at = _elapsed


func _process(delta: float) -> void:
	if _return_elapsed >= 0.0:
		_return_elapsed += delta
		while _returned < _emitted and _return_flight_age(_returned) >= FLIGHT_TIME:
			_play_clink(_returned)
			_returned += 1
			coin_returned.emit()
		queue_redraw()
		if _returned == _emitted: _finish()
		return
	_elapsed += delta
	if _spending:
		while _emitted < _positions.size() and _elapsed >= _emission_time(_emitted):
			_emitted += 1
			coin_emitted.emit(_positions.size() - _emitted)
			if _return_elapsed >= 0.0: return
	while _landed < _positions.size() and _elapsed >= _launches[_landed] + FLIGHT_TIME:
		# 同时抵达的金币共用一次落袋声，避免相同音轨叠加削波。
		if _landed == 0 or _launches[_landed] != _launches[_landed - 1]:
			_play_clink(_landed)
		_landed += 1
		coin_landed.emit(_positions.size() - _landed)
	queue_redraw()
	if _shadow_layer: _shadow_layer.queue_redraw()
	if _completed or _awaiting_payment or _landed < _positions.size(): return
	if _spending:
		_awaiting_payment = true
		payment_ready.emit()
	else:
		_finish()


func confirm_payment() -> void:
	_finish()


func return_payment() -> void:
	if _completed or _return_elapsed >= 0.0: return
	if _emitted == 0:
		_return_elapsed = 0.0
		set_process(false)
		_finish()
		return
	_return_pack = _target.call()
	# 记住每枚金币松手那一刻的位置，退回时不跳到路径起点。
	for index: int in _emitted:
		if index < _landed:
			var angle := index * 2.399963
			_return_from.append(_return_pack - Vector2(0, RETURN_POP_HEIGHT) + Vector2(cos(angle), sin(angle)) * RETURN_POP_SPREAD)
		else:
			var progress := _flight_progress(_elapsed - _launches[index])
			_return_from.append(_flight_position(_outbound_start(index), _return_pack, progress))
	_return_elapsed = 0.0
	queue_redraw()


func _finish() -> void:
	if _completed: return
	_completed = true
	# 最后一声金币音和余下的碎光仍有时间播放。
	get_tree().create_timer(maxf(SPARK_LIFETIME, CLINK.get_length())).timeout.connect(queue_free, CONNECT_ONE_SHOT)
	finished.emit()


func _play_clink(index: int) -> void:
	var pitch := minf(1.0 + index * PITCH_STEP, PITCH_MAX)
	var playback := _audio.get_stream_playback() as AudioStreamPlaybackPolyphonic
	if playback != null: playback.play_stream(CLINK, 0.0, COIN_VOLUME_DB - (pitch - 1.0) * 2.0, pitch)


func _draw() -> void:
	if _return_elapsed >= 0.0:
		_draw_returning_coins()
		return
	if _elapsed < 0.0 or not _target.is_valid(): return
	var destination: Vector2 = _target.call()
	var burst_age := _elapsed - maxf(0.0, _burst_at)
	if not _spending and burst_age < BURST_TIME: _draw_reward_burst(burst_age / BURST_TIME)
	for index: int in _launches.size():
		var age := _elapsed - _launches[index]
		if age > 0.0 and age < FLIGHT_TIME + SPARK_LIFETIME:
			_draw_flight_sparks(index, age, destination)
	for index: int in range(_landed, _positions.size()):
		var coin_age := _elapsed - _emission_time(index)
		if coin_age < 0.0: continue
		var age := _elapsed - _launches[index]
		# 起飞后固定使用该枚金币上一阶段最后的悬浮位置，避免飞行时起点继续摆动。
		var start := _outbound_start(index)
		var flight := _flight_progress(age)
		var point := _flight_position(start, destination, flight)
		if age > 0.0:
			var previous := _flight_position(start, destination, _flight_progress(age - TRAIL_SAMPLE_TIME))
			_draw_trail(point, previous)
		_draw_turning_coin(point, coin_age)


func _outbound_start(index: int) -> Vector2:
	return _hover_position(index, minf(_elapsed - _emission_time(index), HOVER_END))


func _return_flight_age(index: int) -> float:
	return _return_elapsed - RETURN_PAUSE - RETURN_POP_SECONDS - index * RETURN_STAGGER


func _draw_returning_coins() -> void:
	for index: int in range(_returned, _emitted):
		var age := _return_flight_age(index)
		var start := _return_from[index]
		if index < _landed and age < 0.0:
			if age < -RETURN_POP_SECONDS: continue
			var pop := smoothstep(-RETURN_POP_SECONDS, 0.0, age)
			_draw_turning_coin(_return_pack.lerp(start, pop), age + RETURN_POP_SECONDS)
		else:
			var point := _returning_position(index)
			if age > 0.0:
				var previous := _flight_position(start, _origin, _flight_progress(age - TRAIL_SAMPLE_TIME))
				_draw_trail(point, previous)
			_draw_turning_coin(point, _return_turning_age(index))


func _returning_position(index: int) -> Vector2:
	var start := _return_from[index]
	var age := _return_flight_age(index)
	if age < 0.0:
		# 从松手的位置完成一次上下浮动，再回到同一点起飞，位置不跳变。
		var phase := _return_elapsed / (_return_elapsed - age)
		return Vector2(start.x, maxf(_origin.y, start.y - sin(TAU * phase) * HOVER_BOB))
	return _flight_position(start, _origin, _flight_progress(age))


func _return_turning_age(index: int) -> float:
	if index < _landed: return _return_flight_age(index) + RETURN_POP_SECONDS
	# 松手后换用退款的计时，保留松手前的朝向并继续自转。
	return _elapsed - _emission_time(index) + _return_elapsed


func _emission_time(index: int) -> float:
	return _launches[index] - HOVER_END


func _shadow_width_scale(coin_age: float) -> float:
	return float(COIN_FRAME_WIDTHS[_turn_frame_index(coin_age)]) / COIN_FRAME_SIZE.x


func _draw_shadows() -> void:
	if _elapsed < 0.0 or not _target.is_valid(): return
	for index: int in range(_landed, _positions.size()):
		var coin_age := _elapsed - _emission_time(index)
		if coin_age >= 0.0 and _elapsed < _launches[index]:
			_draw_coin_shadow(index, coin_age)


func _draw_coin_shadow(index: int, coin_age: float) -> void:
	var scatter := _scatter_progress(coin_age)
	var ground := _origin.lerp(_positions[index], scatter)
	var width := _shadow_width_scale(coin_age)
	_shadow_layer.draw_set_transform(ground.round(), 0.0, Vector2(width, SHADOW_DEPTH))
	_shadow_layer.draw_circle(Vector2.ZERO, SHADOW_RADIUS, Color(SHADOW_COLOR, SHADOW_COLOR.a * scatter))
	_shadow_layer.draw_set_transform(Vector2.ZERO)


func _turn_frame_index(coin_age: float) -> int:
	# 每枚金币按自己的存续时间从图集取帧，飞行阶段切换时继续播放。
	return posmod(floori(coin_age / COIN_FRAME_SECONDS), COIN_FRAME_WIDTHS.size())


func _draw_turning_coin(center: Vector2, coin_age: float) -> void:
	var size := Vector2(COIN_FRAME_SIZE)
	var source := Rect2(Vector2(size.x * _turn_frame_index(coin_age), 0), size)
	var destination := Rect2((center - size * 0.5).round(), size)
	draw_texture_rect_region(COIN_SPIN, destination, source)


func _scatter_progress(seconds: float) -> float:
	return smoothstep(0.0, SCATTER_TIME, seconds)


func _hover_position(index: int, seconds: float) -> Vector2:
	var scatter := _scatter_progress(seconds)
	var ground := _origin.lerp(_positions[index], scatter)
	var bob := sin(TAU * HOVER_RATE * seconds + index * 0.87) * HOVER_BOB
	bob *= smoothstep(SCATTER_TIME * 0.65, HOVER_END, seconds)
	var height := PURCHASE_HOVER_HEIGHT if _spending else HOVER_HEIGHT
	var point := ground - Vector2(0.0, height * scatter + bob)
	if _spending: point.y = maxf(_origin.y, point.y)
	return point


func _flight_progress(age: float) -> float:
	var progress := clampf(age / FLIGHT_TIME, 0.0, 1.0)
	return progress * progress


func _flight_position(start: Vector2, destination: Vector2, progress: float) -> Vector2:
	var control_y := minf(start.y, destination.y) - FLIGHT_CONTROL_RISE
	if _spending: control_y = lerpf(start.y, destination.y, FLIGHT_CONTROL_POSITION) + PURCHASE_FLIGHT_DIP
	var control := Vector2(lerpf(start.x, destination.x, FLIGHT_CONTROL_POSITION), control_y)
	# 两段线性插值再插一次，连接起点、弧线控制点和终点。
	return start.lerp(control, progress).lerp(control.lerp(destination, progress), progress)


func _draw_flight_sparks(index: int, age: float, destination: Vector2) -> void:
	# 回算仍存活的几颗粒子，掉帧时也按时间发射，不占用迷宫随机数。
	var phase := float(index % 5) * SPARK_INTERVAL / 5.0
	var birth_age := floorf((minf(age, FLIGHT_TIME) - phase) / SPARK_INTERVAL) * SPARK_INTERVAL + phase
	var start := _hover_position(index, HOVER_END)
	while birth_age > 0.0 and age - birth_age < SPARK_LIFETIME:
		var lifetime := age - birth_age
		var alpha := 1.0 - lifetime / SPARK_LIFETIME
		var point := _flight_position(start, destination, _flight_progress(birth_age))
		var angle := birth_age * 133.0 + index * 2.4
		point += Vector2(cos(angle), sin(angle)) * (3.0 + SPARK_DRIFT * lifetime)
		var core := Color(1.0, 0.93, 0.60, alpha)
		point = point.round()
		if alpha > 0.43:
			draw_rect(Rect2(point + Vector2(-2, 0), Vector2(5, 1)), Color(TRAIL_COLOR, alpha * 0.68))
			draw_rect(Rect2(point + Vector2(0, -2), Vector2(1, 5)), Color(TRAIL_COLOR, alpha * 0.68))
		draw_rect(Rect2(point, Vector2.ONE), core)
		birth_age -= SPARK_INTERVAL


func _draw_trail(point: Vector2, previous: Vector2) -> void:
	# 在原轨迹回采上一点即可画尾迹，无需维护逐帧历史，帧率变化也不会拉长尾巴。
	var tail := (previous - point).limit_length(TRAIL_LENGTH)
	if tail.length_squared() < 1.0: return
	var near := (point + tail * 0.36).round()
	var middle := (point + tail * 0.72).round()
	draw_line(point.round(), middle, Color(0.56, 0.30, 0.08, 0.40), 3.0)
	draw_line(middle, (point + tail).round(), Color(TRAIL_COLOR, 0.22), 1.0)
	draw_line(near, middle, Color(TRAIL_COLOR, 0.45), 1.0)
	draw_line(point.round(), near, Color(TRAIL_COLOR, 0.73), 2.0)


func _draw_reward_burst(progress: float) -> void:
	var remaining := 1.0 - progress
	var spread := 1.0 - remaining * remaining * remaining
	var center := _origin.round()
	draw_arc(center, lerpf(5.0, BURST_RADIUS, spread), 0.0, TAU, 18, Color(TRAIL_COLOR, remaining * 0.76), 1.0)
	var flash := maxf(0.0, 1.0 - progress * 2.9)
	if flash > 0.0:
		var tint := Color(1.0, 0.93, 0.71, flash)
		draw_circle(center, lerpf(9.0, 4.0, flash), Color(tint, flash * 0.55))
		var size := Vector2(3.0, 15.0) * flash + Vector2.ONE * 2.0
		draw_rect(Rect2((center - size * 0.5).round(), size.round()), tint)
		size = Vector2(size.y, size.x)
		draw_rect(Rect2((center - size * 0.5).round(), size.round()), tint)
	for index: int in BURST_SPARKS:
		var angle := index * TAU / BURST_SPARKS + sin(float(index) * 5.3) * 0.13
		var radius := (BURST_RADIUS + float(index % 4) * 5.0) * spread
		var point := center + Vector2(cos(angle), sin(angle)) * radius
		var spark_size := Vector2(2, 2) if index % 3 == 0 else Vector2.ONE
		draw_rect(Rect2(point.round(), spark_size), Color(TRAIL_COLOR.lerp(Color.WHITE, flash), remaining))
