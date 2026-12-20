extends Control

## 高清输出与原生像素画布共用同一个正交视口。只移动合成位置，不重复渲染模型。
const MAX_SCALE := 2.0 # 超过 2K 时限制渲染目标的显存占用
var _source: TextureRect
var _view: TextureRect
var _main: Control
var _canvas: SubViewport


func attach(main: Control, canvas: SubViewport) -> void:
	_main = main
	_canvas = canvas
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_source = main.world_content.get_node("WoodWorld")
	_view = TextureRect.new()
	_view.name = "Tabletop"
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.texture_filter = TEXTURE_FILTER_NEAREST
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.texture = _source.texture
	_view.size = _source.size
	_view.material = _source.material
	add_child(_view)
	_main.tree_exiting.connect(_detach)
	RenderingServer.frame_pre_draw.connect(_sync_position)


func fit(container: SubViewportContainer) -> void:
	position = container.position
	scale = container.scale
	size = container.size
	visible = _main.is_visible_in_tree() and maxf(scale.x, scale.y) > 1.0
	_canvas.transparent_bg = visible
	_main.get_node("Background").visible = not visible
	var density := clampf(maxf(scale.x, scale.y), 1.0, MAX_SCALE)
	var viewport := _source.get_node("Table") as SubViewport
	var target := Vector2i((_source.size * density).round())
	if viewport.size != target:
		viewport.size = target
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_source.self_modulate.a = 0.0 if visible else 1.0
	_sync_position()


func _sync_position() -> void:
	if visible:
		_view.position = _source.get_global_transform_with_canvas().origin


func _detach() -> void:
	RenderingServer.frame_pre_draw.disconnect(_sync_position)
	_canvas.transparent_bg = false
	hide()
	queue_free()
