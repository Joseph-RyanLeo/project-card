extends Node3D

const Beats = preload("beats.gd")
const PAINT = preload("res://shaders/resource_paint.tres")
const STEP := 1.0 / 60.0 # 方向键每次移动一个 60 Hz 演示帧
const HOME := Vector2(0, .64) # 正面机位的方位角和俯角，单位为弧度

var seconds := 0.0
var playing := true
var rate := 1.0 # S 在原速与四分之一速之间切换
var angles := HOME
var _scrubbing := false
@onready var eye: Camera3D = $Eye
@onready var lens: ShaderMaterial = $Lens.material
@onready var floor_ink: ShaderMaterial = $Slate.material_override


func _ready() -> void:
	# 只给演示实例上色。悬浮由 seek 采样，避免展台的常驻 Tween 在暂停时继续动。
	var miniature := PAINT.duplicate() as ShaderMaterial
	miniature.set_shader_parameter("sample_scale", -1.0) # 按英雄展台的连续明暗采样
	$Lyste/Hover.material_override = miniature
	$Lyste/Plinth.material_override = miniature
	floor_ink.set_shader_parameter("stones", PackedVector3Array(Beats.STONES))
	get_viewport().size_changed.connect(_refresh)
	seek(0.0)


func _process(delta: float) -> void:
	if playing:
		seek(fposmod(seconds + delta * rate, Beats.LOOP))


func _refresh() -> void:
	seek(seconds)


func seek(at: float) -> void:
	seconds = clampf(at, 0.0, Beats.LOOP)
	var t := seconds
	var surge := t - Beats.SURGE
	var hit := t - Beats.BREAK
	var gold := t - Beats.FALL
	var slash := t - Beats.SWEEP
	var green := smoothstep(-.05, .09, slash) * (1.0 - smoothstep(.20, .44, slash))
	var blue := smoothstep(.0, .70, surge) * (1.0 - smoothstep(-.012, .21, hit))
	var impact := Beats.after(hit, .155)
	var fire := Beats.after(gold, .42) + .64 * Beats.after(gold - Beats.STAGGER, .40)
	var pulse := impact + fire * .69 + .30 * Beats.after(slash + .03, .17)
	var charge := smoothstep(-.70, -.02, hit) * (1.0 - smoothstep(.0, .27, hit))
	$Lyste/Hover.position.y = .046 * sin(2.0 * TAU * t / Beats.LOOP) + .30 * charge - .12 * pulse
	$Lyste/Hover.rotation.y = -.32 * green + .19 * charge + .22 * fire
	$Bounce.light_color = Color("ffad49") if gold >= 0 else Color("64dfff")
	$Bounce.light_energy = green * .86 + blue * .65 + pulse * 1.8
	var orbit := PackedVector3Array()
	for i: int in 3:
		orbit.append(Beats.ember(t, i))
	floor_ink.set_shader_parameter("embers", orbit)
	floor_ink.set_shader_parameter("wave", Vector4(Beats.sweep_radius(t), green, Beats.tide_radius(t), blue))
	floor_ink.set_shader_parameter("moment", Vector3(t, impact, charge))
	floor_ink.set_shader_parameter("strikes", PackedVector3Array([
		Beats.STONES[Beats.STRIKES[0]] + Vector3.UP * Beats.after(gold, .90),
		Beats.STONES[Beats.STRIKES[1]] + Vector3.UP * Beats.after(gold - Beats.STAGGER, .90)]))
	var target := Vector3(0, .31, 0) + Vector3(sin(t * 182.0), cos(t * 151.0), 0) * (.060 * pulse)
	var axis := Vector3(0, sin(angles.y), cos(angles.y)).rotated(Vector3.UP, angles.x)
	eye.look_at_from_position(target + axis * 16.0, target)
	eye.size = 8.42 + .36 * pulse - .41 * charge
	var size := get_viewport().get_visible_rect().size
	var center := eye.unproject_position(Vector3(0,.68,0)) / size
	lens.set_shader_parameter("center", center)
	lens.set_shader_parameter("pulse", pulse)
	lens.set_shader_parameter("shock", hit)
	$Waves.sample(t, size.y / 720.0)
	$Shards.sample(t)
	$Flares.queue_redraw()
	$Overlay.queue_redraw()


func _input(event: InputEvent) -> void:
	var size := get_viewport().get_visible_rect().size
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_scrubbing = event.pressed and $Overlay.visible and event.position.y > size.y * .88
		elif event.button_index == MOUSE_BUTTON_MIDDLE and event.pressed:
			angles = HOME
			_refresh()
	if _scrubbing and event is InputEventMouse:
		playing = false
		seek(Beats.LOOP * $Overlay.fraction(event.position.x))
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		angles.x -= event.relative.x * .008
		angles.y = clampf(angles.y + event.relative.y * .005, .37, 1.43)
		_refresh()
	elif event is InputEventKey and event.pressed:
		if event.echo and event.keycode not in [KEY_LEFT, KEY_RIGHT]:
			return
		match event.keycode:
			KEY_R:
				playing = true
				seek(0)
			KEY_SPACE:
				playing = not playing
			KEY_LEFT, KEY_RIGHT:
				playing = false
				seek(seconds + (STEP if event.keycode == KEY_RIGHT else -STEP))
			KEY_1, KEY_2, KEY_3:
				playing = true
				seek(Beats.MARKS[event.keycode - KEY_1])
			KEY_S:
				rate = .25 if rate == 1.0 else 1.0
			KEY_H:
				$Overlay.visible = not $Overlay.visible
			KEY_G:
				$Lens.visible = not $Lens.visible
			KEY_HOME:
				angles = HOME
				_refresh()
		$Overlay.queue_redraw()
