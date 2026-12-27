extends Control

signal close_requested

const Piece = preload("res://scripts/ui/hero_piece.gd")
const Style = preload("res://scripts/ui/menu_style.gd")
const STAGE := Rect2(432,48,794,624) # 展示区的设计像素
const TARGET := Vector3(0,0.91,0) # 两枚棋子取同一观察中心和比例
const SENSITIVITY := 0.009 # 每个逻辑像素对应的旋转弧度
var _view := SubViewport.new()
var _camera := Camera3D.new()
var _figure: Node3D
var _choices := {}
const HOME := Vector3(-0.24,0.15,2.36) # 初始水平角和俯角（弧度），以及正交取景高度（米）
var _angle := HOME.x
var _tilt := HOME.y


func _ready() -> void:
	theme = Style.make_theme()
	Style.add_background(self)
	_label("英雄棋子外观", 108, 33, Style.GOLD)
	_label("选择后立即替换桌上的棋子。", 167, 17)
	_label("只改外观，重启游戏后恢复伊奥恩。", 197, 17)
	for id: StringName in Piece.PIECES:
		var entry: Dictionary = Piece.PIECES[id]
		var choice := Style.button(self,entry.title,entry.node+"Button",_choose.bind(id))
		choice.position = Vector2(62,268 + 68*_choices.size())
		choice.toggle_mode = true
		_choices[id] = choice
	_label("拖动棋子旋转视角，滚轮缩放。", 449, 16)
	_label("右击恢复初始视角。", 477, 16)
	Style.button(self,"返回","CloseHeroGallery",_close).position = Vector2(62,563)
	_build_stage()
	_choose(Piece.appearance)


func _label(content: String, y: int, pixels: int, tint := Color("eee4d5")) -> void:
	var label := Label.new()
	label.text = content
	label.position = Vector2(62,y)
	label.add_theme_font_size_override("font_size",pixels)
	label.add_theme_color_override("font_color",tint)
	add_child(label)


func _build_stage() -> void:
	var panel := Panel.new()
	panel.position = STAGE.position
	panel.size = STAGE.size
	panel.add_theme_stylebox_override("panel",Style.panel(Color("202633"),Color("776548")))
	add_child(panel)
	_view.size = Vector2i(STAGE.size) * 2
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_2X
	_view.gui_disable_input = true
	panel.add_child(_view)
	var stage := TextureRect.new()
	stage.texture = _view.get_texture()
	stage.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stage.size = STAGE.size
	stage.mouse_default_cursor_shape = CURSOR_DRAG
	stage.gui_input.connect(_inspect)
	panel.add_child(stage)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = HOME.z
	_camera.environment = Environment.new()
	_camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_camera.environment.ambient_light_color = Color("e0e6ff")
	_camera.environment.ambient_light_energy = 0.365 # 给浅发、白边和银甲保留亮部层次
	_view.add_child(_camera)
	for setup: Array in [
		[Vector3(-3,5,4), Color("fff5ee"),0.38,true], # 左上主光负责投影
		[Vector3(4,3,-4), Color("c3d2ff"),0.39,false], # 冷色轮廓光
		[Vector3(3,1.8,5), Color("fff1e8"),0.092,false], # 补亮眉弓下方和指缝
	]:
		var light := DirectionalLight3D.new()
		light.light_color = setup[1]
		light.light_energy = setup[2]
		light.shadow_enabled = setup[3]
		light.shadow_opacity = 0.47 # 顶点色已包含局部遮蔽
		light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		light.directional_shadow_max_distance = 8.0
		_view.add_child(light)
		light.look_at_from_position(setup[0],Vector3.ZERO)
	_orbit()


func _choose(id: StringName) -> void:
	for key: StringName in _choices:
		_choices[key].set_pressed_no_signal(key == id)
		_choices[key].text = Piece.PIECES[key].title + ("  ·  当前使用" if key == id else "")
	if is_instance_valid(_figure):
		if id == Piece.appearance: return
		_figure.free()
	var scene: PackedScene = Piece.PIECES[id].scene
	_figure = scene.instantiate()
	_view.add_child(_figure)
	Piece.prepare_figure(_figure,ResourceCluster.CONTINUOUS_LIGHT)
	Piece.appearance = id
	get_tree().call_group(&"table_hero_pieces",&"refresh_appearance")
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func _orbit() -> void:
	var axis := Vector3(0,sin(_tilt),cos(_tilt)).rotated(Vector3.UP,_angle)
	_camera.look_at_from_position(TARGET + axis * 4, TARGET)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func _inspect(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_angle -= event.relative.x * SENSITIVITY
		_tilt = clampf(_tilt + event.relative.y * SENSITIVITY, -0.18, 1.53)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP: _camera.size = maxf(1.05,_camera.size / 1.12)
			MOUSE_BUTTON_WHEEL_DOWN: _camera.size = minf(3.4,_camera.size * 1.12)
			MOUSE_BUTTON_RIGHT:
				_camera.size = HOME.z
				_angle = HOME.x
				_tilt = HOME.y
			_: return
	else: return
	_orbit()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	if get_tree().current_scene == self:
		get_tree().quit()
	else:
		close_requested.emit()
