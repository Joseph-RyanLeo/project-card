extends Control

## 使用真实卡面检视纯代码生成的攻击与命中动画。
const EFFECT = preload("res://scripts/tools/gallery_combat_effect.gd")
const CARD := preload("res://scenes/ui/CardView.tscn")
const BOARD := preload("res://assets/stage_6_5/battlefield_background.png")
const FONT := preload("res://assets/fonts/chill_7.ttf")
const STAGE_SIZE := Vector2(534, 365) # 玩家与敌方阵地各保留一排原生战场像素
const ATTACKER_POSITION := Vector2(55, 206) # 施放牌位于下方行
const DEFENDER_POSITION := Vector2(373, 30) # 受击牌位于上方行
const LOOP_FRAMES := 52 # 34帧动画后到下一次施放前保留的空拍
const SAMPLE_SECONDS := 3.0 # 窗口刷新率和帧间隔的统计周期

class Shot:
	var attacker: CardView
	var defender: CardView
	var effect: Node2D
	var timeline: HSlider
	var readout: Label
	var frame := -2

var shots: Array[Shot] = []
var _age := 0.0
var _playing := true
var _pause: Button
var _performance: Label
var _samples: Array[float] = []
var _sample_elapsed := 0.0
var _previous_usec := 0


func _ready() -> void:
	var preview_theme := Theme.new()
	preview_theme.default_font = FONT
	preview_theme.default_font_size = 16
	theme = preview_theme
	var backdrop := ColorRect.new()
	backdrop.color = Color("161616")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	center.add_child(body)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	body.add_child(header)
	var title := _label("余烬秘渊 · 战斗特效预览", 25, Color("efe2cd"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var restart := Button.new()
	restart.text = "重播"
	restart.pressed.connect(_restart)
	header.add_child(restart)
	_pause = Button.new()
	_pause.text = "暂停"
	_pause.pressed.connect(func() -> void: _set_playing(not _playing))
	header.add_child(_pause)

	var comparisons := HBoxContainer.new()
	comparisons.add_theme_constant_override("separation", 18)
	body.add_child(comparisons)
	comparisons.add_child(_build_shot("螺旋火球", false, Color("ffc491"),
		preload("res://resources/cards/starfire.tres"), preload("res://resources/cards/phalanx_officer.tres")))
	comparisons.add_child(_build_shot("分叉电弧", true, Color("adebff"),
		preload("res://resources/cards/thunderstorm_infantry.tres"), preload("res://resources/cards/old_wolf_kaspar.tres")))

	_performance = _label("24 帧／秒动画　·　原生卡牌像素", 14, Color("c5b7a5"))
	body.add_child(_performance)
	_restart()


func _build_shot(title: String, electric: bool, accent: Color, attacker_data: CardData, defender_data: CardData) -> Control:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("241f1e")
	style.border_color = accent.darkened(0.61)
	style.set_border_width_all(1)
	style.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", style)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	panel.add_child(layout)
	layout.add_child(_label(title, 20, accent))

	var stage := Control.new()
	stage.name = "Battlefield"
	stage.custom_minimum_size = STAGE_SIZE
	stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stage.clip_contents = true
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(stage)
	var texture := AtlasTexture.new()
	texture.atlas = BOARD
	texture.region = Rect2(Vector2(350, 184), STAGE_SIZE)
	var board := TextureRect.new()
	board.texture = texture
	board.modulate = Color(0.69, 0.64, 0.64)
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(board)

	var shot := Shot.new()
	shot.attacker = _make_card(stage, attacker_data, ATTACKER_POSITION)
	shot.defender = _make_card(stage, defender_data, DEFENDER_POSITION)
	shot.effect = EFFECT.new()
	shot.effect.z_index = 50 # 命中碎光可以从卡边进入卡面
	stage.add_child(shot.effect)
	shot.effect.configure(electric, ATTACKER_POSITION + Vector2(95, 47), DEFENDER_POSITION + Vector2(3, 102))

	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 10)
	layout.add_child(controls)
	shot.readout = _label("", 14, accent)
	shot.readout.custom_minimum_size.x = 78
	controls.add_child(shot.readout)
	shot.timeline = HSlider.new()
	shot.timeline.max_value = EFFECT.FRAME_COUNT - 1
	shot.timeline.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shot.timeline.tooltip_text = "拖动逐帧查看"
	controls.add_child(shot.timeline)
	shot.timeline.value_changed.connect(func(value: float) -> void:
		_set_playing(false)
		_show_frame(shot, roundi(value))
	)
	var hit := Button.new()
	hit.text = "命中帧"
	hit.pressed.connect(func() -> void:
		_set_playing(false)
		_show_frame(shot, shot.effect.contact_frame)
	)
	controls.add_child(hit)
	shots.append(shot)
	return panel


func _make_card(stage: Control, data: CardData, at: Vector2) -> CardView:
	var card := CARD.instantiate() as CardView
	card.set_card_data(data)
	card.configure_drag_source(false)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.position = at
	stage.add_child(card)
	return card


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _restart() -> void:
	_age = 0.0
	_set_playing(true)
	for shot: Shot in shots:
		_show_frame(shot, 0)


func _set_playing(value: bool) -> void:
	if _playing != value:
		_previous_usec = 0
		_samples.clear()
		_sample_elapsed = 0.0
	_playing = value
	_pause.text = "暂停" if _playing else "继续"
	if not _playing:
		_performance.text = "暂停预览　·　拖动进度条逐帧查看"


func _process(delta: float) -> void:
	if not _playing:
		return
	_age = fmod(_age + delta, LOOP_FRAMES / EFFECT.FRAME_RATE)
	var frame := floori(_age * EFFECT.FRAME_RATE)
	for shot: Shot in shots:
		_show_frame(shot, frame if frame < EFFECT.FRAME_COUNT else -1)
	var now := Time.get_ticks_usec()
	if _previous_usec == 0:
		_previous_usec = now
		return
	var interval := (now - _previous_usec) / 1_000_000.0
	_previous_usec = now
	_samples.append(interval)
	_sample_elapsed += interval
	if _sample_elapsed < SAMPLE_SECONDS:
		return
	_samples.sort()
	var p95 := _samples[ceili(_samples.size() * 0.95) - 1] * 1000.0
	_performance.text = "渲染 %.1f FPS　·　帧间隔 P95 %.2f ms　·　24 帧／秒动画　·　原生卡牌像素" % [
		_samples.size() / _sample_elapsed, p95
	]
	_samples.clear()
	_sample_elapsed = 0.0


func _show_frame(shot: Shot, frame: int) -> void:
	if shot.frame == frame:
		return
	shot.frame = frame
	var age: int = frame - shot.effect.contact_frame
	var kick := 0.0
	if frame >= 0 and age >= 0 and age < 6:
		kick = 1.0 - age / 6.0
	shot.defender.position = DEFENDER_POSITION + (Vector2(6.0, -3.0) * kick).round()
	var release := 0.0
	if frame >= 0 and frame < 9:
		release = sin(frame / 9.0 * PI)
	shot.attacker.position = ATTACKER_POSITION + (Vector2(4.0, -3.0) * release).round()
	shot.effect.show_frame(frame, shot.defender.get_rect())
	shot.timeline.set_value_no_signal(clampi(frame, 0, EFFECT.FRAME_COUNT - 1))
	shot.readout.text = "%02d  /  %02d" % [frame + 1, EFFECT.FRAME_COUNT] if frame >= 0 else "—  /  %02d" % EFFECT.FRAME_COUNT
