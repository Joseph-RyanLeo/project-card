extends Control

enum PictureSignal { SNOW, WHITE, STAGE, ERROR }
enum TaskArt { OWNED, INSERTED, FOR_SALE }

const BODY := preload("res://assets/ui/arcade/monitor.png")
const MINE := preload("res://assets/ui/arcade/twisted_vein.png")
const STAGE_PICTURES := {
	ShortMazeRunState.MINE: MINE,
	ShortMazeRunState.FOREST: preload("res://assets/ui/arcade/spirit_stained_forest.png"),
	ShortMazeRunState.TOMB: preload("res://assets/ui/arcade/styx_tomb.png"),
}
const SCREEN_SHADER := preload("res://shaders/arcade_screen.gdshader")
const FocusOutline := preload("res://scripts/ui/focus_outline.gd")
const TASK_ATLAS := preload("res://assets/ui/arcade/tasks.png")
const SAVE_CARTRIDGES := preload("res://assets/ui/arcade/save_cartridges.png")
const HERO_ART := {
	"ioann_warden": preload("res://assets/ui/arcade/ioann.png"),
	"lyste": preload("res://assets/ui/arcade/lyste.png"),
	"six_eyed_raven": preload("res://assets/ui/arcade/raven.png"),
}
const TASK_ICONS := ["M1", "M2", "M3", "M4", "M5", "S1", "S2"]
const SLOTS := {"hero": Rect2(95, 300, 190, 109), "main": Rect2(293, 316, 85, 96), "side": Rect2(386, 324, 85, 88)} # 三种卡带的原稿插槽范围
const HERO_BOTTOM_EDGE := Rect2(0, 107, 180, 2) # 选档原稿里插入态英雄卡带的两排底边像素
const TASK_WIDTH := 75 # 主支线卡带的原稿宽度
const MAIN_HEIGHT := 103 # 主线卡带在货架上的完整长度
const SIDE_HEIGHT := 95 # 支线卡带在货架上的完整长度
const INSERTED_DEPTH := 17 # 插入后藏进主机的卡带长度
const BODY_SIZE := Vector2(564, 507) # 原稿中单台主机的大小
const GLASS := Rect2(56, 54, 454, 247) # 主机图上显像玻璃的边界

var _glass: ColorRect
var _screen_material: ShaderMaterial


func _ready() -> void:
	size = BODY_SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture(self, BODY, Rect2(Vector2.ZERO, BODY_SIZE))
	_glass = ColorRect.new()
	_glass.position = GLASS.position
	_glass.size = GLASS.size
	_glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen_material = ShaderMaterial.new()
	_screen_material.shader = SCREEN_SHADER
	_glass.material = _screen_material
	add_child(_glass)
	flash(0.0)
	show_signal(PictureSignal.ERROR)


func show_stage(pack_id: String, use_crt: bool = true) -> void:
	show_signal(PictureSignal.STAGE, STAGE_PICTURES.get(pack_id, MINE), use_crt)


func show_signal(kind: PictureSignal, stage_picture: Texture2D = MINE, use_crt: bool = true) -> void:
	_screen_material.set_shader_parameter("signal_type", kind)
	_screen_material.set_shader_parameter("picture", stage_picture)
	_screen_material.set_shader_parameter("use_crt", use_crt)
	var aspect := GLASS.size.x / GLASS.size.y
	var picture_aspect := stage_picture.get_size().aspect()
	_screen_material.set_shader_parameter("picture_scale", Vector2(minf(aspect / picture_aspect, 1.0), minf(picture_aspect / aspect, 1.0)))


func flash(amount: float) -> void:
	_screen_material.set_shader_parameter("power_on", amount)


static func task_size(category: String, art: TaskArt = TaskArt.OWNED) -> Vector2:
	var height := MAIN_HEIGHT if category == "main" else SIDE_HEIGHT
	if art == TaskArt.INSERTED: height -= INSERTED_DEPTH
	return Vector2(TASK_WIDTH, height)


static func task_texture(task: Dictionary, art: TaskArt = TaskArt.OWNED) -> AtlasTexture:
	if task.is_empty(): return null
	var column := maxi(0, TASK_ICONS.find(task.code))
	var atlas := AtlasTexture.new()
	atlas.atlas = TASK_ATLAS
	atlas.region = Rect2(Vector2(column * TASK_WIDTH, art * MAIN_HEIGHT), task_size(task.category, art))
	atlas.filter_clip = true
	return atlas


static func cartridge_art(parent: Control, texture: Texture2D, at: Vector2) -> TextureRect:
	var image := picture(parent, texture, Rect2(at, texture.get_size()))
	image.name = "CartridgeArt"
	return image


static func draw_slot(slot: Control, kind: String, id: String) -> void:
	var texture: Texture2D = HERO_ART.get(id) if kind == "hero" else task_texture(TaskCatalog.get_task(id), TaskArt.INSERTED)
	if texture != null:
		slot.clip_contents = kind == "hero"
		var art := cartridge_art(slot, texture, Vector2(5, 0 if kind == "hero" else 5))
		if kind == "hero":
			# 全长英雄卡带裁进机器时，用插入态原稿封住裁切线。
			var edge := AtlasTexture.new()
			edge.atlas = SAVE_CARTRIDGES
			edge.region = HERO_BOTTOM_EDGE
			edge.filter_clip = true
			var at := Vector2(0, slot.size.y - edge.get_height())
			picture(art, edge, Rect2(at, edge.get_size())).name = "BottomEdge"
		return
	var label := Label.new()
	label.text = {"hero": "英雄", "main": "主线", "side": "支线"}[kind]
	label.position.y = slot.size.y - 36 # 空槽说明贴在接口上方
	label.size = Vector2(slot.size.x, 27) # 空槽说明的行高
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 17) # 三个空槽说明统一字号
	label.add_theme_color_override("font_color", Color("685045"))
	slot.add_child(label)


static func silhouette_glow(parent: Control, texture: Texture2D, shape: Rect2, spread: float, pulse: bool) -> ColorRect:
	var bounds := shape.grow(spread)
	var glow := ColorRect.new()
	glow.position = bounds.position
	glow.size = bounds.size
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := FocusOutline.make_glow(texture, pulse)
	material.set_shader_parameter("panel_size", bounds.size)
	material.set_shader_parameter("spread", spread)
	material.set_shader_parameter("silhouette_rect", Vector4(spread, spread, shape.size.x, shape.size.y))
	glow.material = material
	glow.hide()
	parent.add_child(glow)
	return glow


static func picture(parent: Control, texture: Texture2D, bounds: Rect2) -> TextureRect:
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.position = bounds.position
	image.size = bounds.size
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(image)
	return image


static func hotspot(parent: Control, bounds: Rect2, node_name: String, hint: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.position = bounds.position
	button.size = bounds.size
	button.tooltip_text = hint
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty := StyleBoxEmpty.new()
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, empty)
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color.TRANSPARENT
	focus.border_color = Color("ffdf94")
	focus.set_border_width_all(2) # 键盘焦点描边宽度
	button.add_theme_stylebox_override("focus", focus)
	if action.is_valid(): button.pressed.connect(action)
	parent.add_child(button)
	return button
