@tool
class_name CardArtTuner
extends Control

## 自动发现卡牌、筛选卡包与类型、编辑基础资料及立绘的辅助工具。
## 所有交互先修改预览副本；只有显式点击保存才会写回 .tres 资源。

const CrtProjection = preload("res://scripts/ui/crt_projection.gd")
const MAIN_SCENE_PATH := "res://scenes/Main.tscn"
const CARD_PREVIEW_SHADER: Shader = preload(
	"res://shaders/card_preview_3d.gdshader"
)
const FINISH_PREVIEW = preload("res://scripts/ui/card_finish_preview.gd")
const PREVIEW_EFFECT_PADDING_BOTTOM_RIGHT := Vector2(4.0, 4.0) # 在卡面真实越界范围外为 3D 投影额外保留的右下透明边
const PREVIEW_POINTER_RESPONSE: float = 12.0 # 鼠标进入、离开时 3D 倾斜追随与回正速度
const PREVIEW_MAX_TILT_DEGREES: float = 10.0 # 4× 预览跟随鼠标时的最大倾斜角度
const PREVIEW_FOV_DEGREES: float = 72.0 # 整卡与全息层共用的相机视野角，越大近大远小越明显
const PREVIEW_PROJECTION_INSET: float = 0.0 # 透视补偿内缩量；0 保持开关 3D 前后的卡面尺寸一致
const FINISH_RENDER_SCALE := 4.0 # 内层动态压纹按4倍采样计算，源图仍使用最近邻保持像素边缘
const DEPTH_STEP := 0.01 # 每次微调的图层景深倍率
const DEPTH_NAME_WIDTH := 140.0 # 图层名称栏宽，滑杆占用中间剩余空间
const DEPTH_FIELD_WIDTH := 92.0 # 景深数字输入框的宽度
const CARD_RESOURCE_DIRECTORY := "res://resources/cards"
const ALL_PACK_ID: StringName = &"__all_packs__"
const ALL_CARD_TYPES: int = -2 # 全部种类的选项ID；避开OptionButton把-1解释为自动编号
const SELECTABLE_CARD_TYPES := [
	CardData.CardType.MINION, CardData.CardType.EQUIPMENT,
	CardData.CardType.SPELL, CardData.CardType.RESOURCE,
]

signal card_resource_saved(resource: CardData)

# 原资源与每张卡的预览草稿分开，切换筛选时不丢失尚未保存的编辑。
var _catalog: Array[CardData] = []
var _drafts: Dictionary = {}
var _preview_data: CardData
var _active_pack_id: StringName = ALL_PACK_ID

@export_group("Card Art Preview")
@export var card_data: CardData:
	# 检查器切换卡牌时，同时重置预览偏移并刷新运行时控件。
	set(value):
		_card_data = value
		if value != null:
			var key := _draft_key(value)
			if not _drafts.has(key):
				var draft := value.duplicate() as CardData
				draft.art_finish_offsets = value.art_finish_offsets.duplicate()
				draft.inspection_art_depths = value.inspection_art_depths.duplicate()
				draft.background_offsets = value.background_offsets.duplicate()
				draft.background_overframe_offsets = value.background_overframe_offsets.duplicate()
				_drafts[key] = draft
			_preview_data = _drafts[key]
		else: _preview_data = null
		_preview_art_offset = _preview_data.get_art_offset_for_finish(_selected_finish_key()) if _preview_data != null else Vector2i.ZERO
		_sync_runtime_controls()
		_queue_preview_refresh()
		notify_property_list_changed()
	get:
		return _card_data

@export var preview_art_offset: Vector2i = Vector2i.ZERO:
	# 只编辑当前取景类别的草稿坐标，保存前不会修改真实资源。
	set(value):
		_preview_art_offset = value
		if _preview_data != null: _preview_data.set_art_offset_for_finish(_selected_finish_key(), value)
		_sync_offset_controls()
		_queue_preview_refresh()
	get:
		return _preview_art_offset

@export_tool_button("保存卡牌修改", "Save")
var save_card_button: Callable = _save_card_to_resource

@export_tool_button("从卡牌资源重新载入", "Reload")
var reload_card_button: Callable = _reload_card_from_resource

@export_tool_button("预览偏移归零", "Clear")
var reset_offset_button: Callable = _reset_preview_offset

var _card_data: CardData
var _preview_art_offset: Vector2i = Vector2i.ZERO
var _refresh_queued: bool = false
var _preview_effect_material: ShaderMaterial
var _preview_pointer_force := Vector2.ZERO
var _active_selector_card_type: int = -1
var _finish_preview: CardFinishPreview

@onready var preview_card: CardView = %PreviewCard
@onready var preview_viewport: SubViewport = %PreviewViewport
@onready var preview_display: TextureRect = %PreviewDisplay
@onready var preview_caption: Label = %PreviewCaption
@onready var status_label: Label = %StatusLabel
@onready var card_type_selector: OptionButton = %CardTypeSelector
@onready var card_selector: ItemList = %CardSelector
@onready var pack_selector: OptionButton = %PackSelector
@onready var search_input: LineEdit = %SearchInput
@onready var refresh_catalog_button: Button = %RefreshCatalogButton
@onready var apply_same_pack_background_button: Button = %ApplySamePackBackgroundButton
@onready var save_shared_background_button: Button = %SaveSharedBackgroundButton
@onready var name_input: LineEdit = %NameInput
@onready var value_spin_box: SpinBox = %ValueSpinBox
@onready var health_spin_box: SpinBox = %HealthSpinBox
@onready var armor_spin_box: SpinBox = %ArmorSpinBox
@onready var cooldown_spin_box: SpinBox = %CooldownSpinBox
@onready var value_title: Label = %ValueTitle
@onready var health_title: Label = %HealthTitle
@onready var armor_title: Label = %ArmorTitle
@onready var background_selector: OptionButton = %BackgroundSelector
@onready var background_x_spin_box: SpinBox = %BackgroundXSpinBox
@onready var background_y_spin_box: SpinBox = %BackgroundYSpinBox
@onready var offset_x_spin_box: SpinBox = %OffsetXSpinBox
@onready var offset_y_spin_box: SpinBox = %OffsetYSpinBox
@onready var back_button: Button = %BackButton
@onready var nudge_left_button: Button = %NudgeLeftButton
@onready var nudge_right_button: Button = %NudgeRightButton
@onready var nudge_up_button: Button = %NudgeUpButton
@onready var nudge_down_button: Button = %NudgeDownButton
@onready var save_button: Button = %SaveButton
@onready var save_all_finishes_button: Button = %SaveAllFinishesButton
@onready var reload_button: Button = %ReloadButton
@onready var reset_button: Button = %ResetButton
@onready var use_3d_check: CheckButton = %Use3DCheck
@onready var use_flash_check: CheckButton = %UseFlashCheck
@onready var flash_type_selector: OptionButton = %FlashTypeSelector
@onready var finish_selector: OptionButton = %FinishSelector
@onready var edit_tabs: TabBar = %CardEditTabs
@onready var card_field_page: Control = %CardFieldPage
@onready var depth_page: Control = %DepthPage
@onready var depth_rows: VBoxContainer = %DepthRows
@onready var reset_layer_depths_button: Button = %ResetLayerDepths


func _ready() -> void:
	# 场景节点就绪后再连接信号，避免 @tool 属性 setter 访问空节点。
	# 所有工艺按4倍采样，保证图标法线与投影细腻；显示尺寸仍是4倍原生卡面，
	# 最后整卡统一透视，保证边框、立绘和文字不会分别倾斜。
	preview_card.pivot_offset = Vector2.ZERO
	_setup_effect_preview()
	edit_tabs.add_tab("资料与取景")
	edit_tabs.add_tab("图层景深")
	_reload_catalog()
	_populate_card_type_selector()
	_populate_pack_selector()
	_populate_card_selector()
	_populate_effect_controls()
	for title: String in CardData.BACKGROUND_NAMES: background_selector.add_item(title)
	_sync_effect_controls_to_material()
	_connect_runtime_controls()
	_sync_runtime_controls()
	_refresh_preview()
	set_process(true)


func _process(delta: float) -> void:
	if not is_instance_valid(_preview_effect_material):
		return
	var target_force := Vector2.ZERO
	var local_pointer := CrtProjection.local_mouse(preview_display)
	if Rect2(Vector2.ZERO, preview_display.size).has_point(local_pointer):
		target_force = Vector2(
			(local_pointer.x / preview_display.size.x - 0.5) * 2.0,
			(local_pointer.y / preview_display.size.y - 0.5) * 2.0
		)
		target_force = target_force.clamp(Vector2(-1.0, -1.0), Vector2.ONE)
	var response := 1.0 - exp(-PREVIEW_POINTER_RESPONSE * delta)
	_preview_pointer_force = _preview_pointer_force.lerp(target_force, response)
	_preview_effect_material.set_shader_parameter(
		"pointer_force",
		_preview_pointer_force
	)
	_finish_preview.update_pointer(_preview_pointer_force)


func _input(event: InputEvent) -> void:
	# 运行调整器时方向键与四个 1px 按钮共用同一事务入口；
	# @tool 编辑器预览不截获编辑器自身的方向键。
	if Engine.is_editor_hint() or depth_page.visible or not (event is InputEventKey):
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit or focus is SpinBox or focus is ItemList or focus is OptionButton:
		return
	var key_event := event as InputEventKey
	if not key_event.pressed:
		return
	var direction := Vector2i.ZERO
	match key_event.keycode:
		KEY_LEFT:
			direction = Vector2i.LEFT
		KEY_RIGHT:
			direction = Vector2i.RIGHT
		KEY_UP:
			direction = Vector2i.UP
		KEY_DOWN:
			direction = Vector2i.DOWN
		_:
			return
	_nudge_preview(direction)
	get_viewport().set_input_as_handled()


func _setup_effect_preview() -> void:
	var shadow_padding := Vector2.ONE * CardFinishPreview.BADGE_SHADOW_PADDING
	var card_padding := preview_card.get_max_visual_capture_padding_top_left() + shadow_padding
	var render_size := (
		card_padding
		+ preview_card.card_size
		+ preview_card.get_visual_capture_padding_bottom_right()
		+ PREVIEW_EFFECT_PADDING_BOTTOM_RIGHT
		+ shadow_padding
	)
	preview_card.set_layout_position(card_padding)
	preview_viewport.size = Vector2i(render_size)
	preview_display.size = render_size
	preview_display.texture = preview_viewport.get_texture()
	_preview_effect_material = ShaderMaterial.new()
	_preview_effect_material.shader = CARD_PREVIEW_SHADER
	_preview_effect_material.set_shader_parameter("use_3d", false)
	_preview_effect_material.set_shader_parameter("fov", PREVIEW_FOV_DEGREES)
	_preview_effect_material.set_shader_parameter(
		"card_texture_size_px",
		render_size
	)
	_preview_effect_material.set_shader_parameter(
		"max_tilt_degrees",
		PREVIEW_MAX_TILT_DEGREES
	)
	_preview_effect_material.set_shader_parameter(
		"inset",
		PREVIEW_PROJECTION_INSET
	)
	preview_display.material = _preview_effect_material
	_finish_preview = FINISH_PREVIEW.new()
	_finish_preview.setup(preview_card, _preview_effect_material)


func _populate_effect_controls() -> void:
	flash_type_selector.clear()
	flash_type_selector.add_item("白光", 0)
	flash_type_selector.add_item("金色", 1)
	flash_type_selector.add_item("彩虹", 2)
	flash_type_selector.select(1)
	finish_selector.clear()
	for index: int in CardFinishPreview.LABELS.size():
		finish_selector.add_item(CardFinishPreview.LABELS[index], index)
	finish_selector.select(CardFinishPreview.Finish.PLAIN)


func _sync_effect_controls_to_material() -> void:
	_on_use_3d_toggled(use_3d_check.button_pressed)
	_on_use_flash_toggled(use_flash_check.button_pressed)
	_on_flash_type_selected(flash_type_selector.selected)
	_on_finish_controls_changed()


static func discover_card_resource_paths(directory: String = CARD_RESOURCE_DIRECTORY) -> Array[String]:
	# ResourceLoader保留导出前的资源名，导出后转换为remap也能扫描；子目录同样自动收录。
	var result: Array[String] = []
	var filenames := ResourceLoader.list_directory(directory)
	filenames.sort()
	for filename: String in filenames:
		var path := directory.path_join(filename)
		if filename.ends_with("/"): result.append_array(discover_card_resource_paths(path))
		elif filename.get_extension() == "tres" and ResourceLoader.load(path) is CardData: result.append(path)
	return result


func _reload_catalog() -> void:
	_catalog.clear()
	for path: String in discover_card_resource_paths(): _catalog.append(load(path) as CardData)
	_catalog.sort_custom(func(a: CardData, b: CardData) -> bool:
		if a.pack_id != b.pack_id: return String(a.pack_id) < String(b.pack_id)
		if a.card_type != b.card_type: return a.card_type < b.card_type
		if a.rarity != b.rarity: return a.rarity < b.rarity
		return String(a.id) < String(b.id))


func _populate_card_type_selector() -> void:
	card_type_selector.clear()
	card_type_selector.add_item("全部种类", ALL_CARD_TYPES)
	for selectable_type: int in SELECTABLE_CARD_TYPES:
		card_type_selector.add_item(["随从", "装备", "法术", "资源"][selectable_type], selectable_type)
	_sync_card_type_selector()


func _populate_pack_selector() -> void:
	pack_selector.clear()
	pack_selector.add_item("全部卡包")
	pack_selector.set_item_metadata(0, ALL_PACK_ID)
	var packs: Array[StringName] = []
	for card: CardData in _catalog:
		if not packs.has(card.pack_id): packs.append(card.pack_id)
	packs.sort()
	for pack_id: StringName in packs:
		pack_selector.add_item(CardPackRegistry.get_display_name(pack_id) if not pack_id.is_empty() else "未指定卡包")
		pack_selector.set_item_metadata(pack_selector.item_count - 1, pack_id)
	var selected := 0
	for index: int in pack_selector.item_count:
		if pack_selector.get_item_metadata(index) == _active_pack_id: selected = index
	pack_selector.select(selected)
	_active_pack_id = pack_selector.get_item_metadata(selected)


func _populate_card_selector() -> void:
	card_selector.clear()
	var query := search_input.text.strip_edges().to_lower()
	for available_card: CardData in _catalog:
		if _active_selector_card_type >= 0 and available_card.card_type != _active_selector_card_type: continue
		if _active_pack_id != ALL_PACK_ID and available_card.pack_id != _active_pack_id: continue
		var preview := _drafts.get(_draft_key(available_card), available_card) as CardData
		if not query.is_empty() and not query in (preview.display_name + " " + String(available_card.id)).to_lower(): continue
		var suffix := " · 衍生" if available_card.is_derived else (" · 停用" if not available_card.is_available else "")
		card_selector.add_item(preview.display_name + (" *" if _has_unsaved_changes(available_card) else "") + suffix)
		card_selector.set_item_metadata(card_selector.item_count - 1, available_card.resource_path)
	var current_index := -1
	for index: int in card_selector.item_count:
		if card_data != null and card_selector.get_item_metadata(index) == card_data.resource_path: current_index = index
	if current_index >= 0: card_selector.select(current_index)
	elif card_selector.item_count > 0: _on_card_selected(0)
	else: card_data = null


func _on_pack_selected(index: int) -> void:
	_active_pack_id = pack_selector.get_item_metadata(index)
	_populate_card_selector()
	_queue_preview_refresh()


func _on_search_changed(_query: String) -> void:
	_populate_card_selector()
	_queue_preview_refresh()


func _on_refresh_catalog_pressed() -> void:
	_reload_catalog()
	_populate_pack_selector()
	_populate_card_selector()
	_queue_preview_refresh()


func _draft_key(card: CardData) -> String:
	return card.resource_path if not card.resource_path.is_empty() else "instance:%d" % card.get_instance_id()


func _editable_fields(card: CardData) -> Array[StringName]:
	var fields: Array[StringName] = [&"display_name", &"background_style"]
	match card.card_type:
		CardData.CardType.MINION: fields.append_array([&"base_value", &"max_health", &"armor", &"cooldown_seconds"])
		CardData.CardType.EQUIPMENT: fields.append_array([&"equipment_action_delta", &"equipment_health_delta", &"equipment_armor_delta"])
		CardData.CardType.RESOURCE: fields.append_array([&"max_health", &"armor"])
	return fields


func _has_unsaved_changes(source: CardData) -> bool:
	var draft := _drafts.get(_draft_key(source)) as CardData
	if draft == null: return false
	for field: StringName in _editable_fields(source):
		if draft.get(field) != source.get(field): return true
	for finish_key: StringName in CardData.ART_OFFSET_KEYS:
		if draft.get_art_offset_for_finish(finish_key) != source.get_art_offset_for_finish(finish_key): return true
	return (
		draft.background_offsets != source.background_offsets
		or draft.background_overframe_offsets != source.background_overframe_offsets
		or draft.inspection_art_depths != source.inspection_art_depths
	)


func _selected_finish_key() -> StringName:
	return &"overframe" if _finish_preview != null and _finish_preview.finish == CardFinishPreview.Finish.OVERFRAME else &"plain"


func _on_name_changed(value: String) -> void:
	if _preview_data == null: return
	_preview_data.display_name = value
	_queue_preview_refresh()


func _on_stat_changed(value: float, stat: StringName) -> void:
	if _preview_data == null: return
	var field := stat
	if _preview_data.card_type == CardData.CardType.EQUIPMENT and stat != &"cooldown_seconds":
		field = {&"base_value": &"equipment_action_delta", &"max_health": &"equipment_health_delta", &"armor": &"equipment_armor_delta"}[stat]
	if not _editable_fields(_preview_data).has(field): return
	_preview_data.set(field, value if field == &"cooldown_seconds" else roundi(value))
	_queue_preview_refresh()


func _connect_runtime_controls() -> void:
	# bind() 把方向参数预先绑定到四个按钮，共用一个微调函数。
	card_type_selector.item_selected.connect(_on_card_type_selected)
	pack_selector.item_selected.connect(_on_pack_selected)
	search_input.text_changed.connect(_on_search_changed)
	refresh_catalog_button.pressed.connect(_on_refresh_catalog_pressed)
	name_input.text_changed.connect(_on_name_changed)
	value_spin_box.value_changed.connect(_on_stat_changed.bind(&"base_value"))
	health_spin_box.value_changed.connect(_on_stat_changed.bind(&"max_health"))
	armor_spin_box.value_changed.connect(_on_stat_changed.bind(&"armor"))
	cooldown_spin_box.min_value = CardData.MINIMUM_COOLDOWN_SECONDS
	cooldown_spin_box.max_value = CardData.MAXIMUM_COOLDOWN_SECONDS
	cooldown_spin_box.value_changed.connect(_on_stat_changed.bind(&"cooldown_seconds"))
	card_selector.item_selected.connect(_on_card_selected)
	apply_same_pack_background_button.pressed.connect(_apply_background_to_same_pack)
	save_shared_background_button.pressed.connect(_save_shared_background_position)
	background_selector.item_selected.connect(_on_background_selected)
	background_x_spin_box.value_changed.connect(_on_background_offset_changed)
	background_y_spin_box.value_changed.connect(_on_background_offset_changed)
	offset_x_spin_box.value_changed.connect(_on_offset_x_changed)
	offset_y_spin_box.value_changed.connect(_on_offset_y_changed)
	back_button.pressed.connect(_on_back_button_pressed)
	nudge_left_button.pressed.connect(_nudge_preview.bind(Vector2i.LEFT))
	nudge_right_button.pressed.connect(_nudge_preview.bind(Vector2i.RIGHT))
	nudge_up_button.pressed.connect(_nudge_preview.bind(Vector2i.UP))
	nudge_down_button.pressed.connect(_nudge_preview.bind(Vector2i.DOWN))
	save_button.pressed.connect(_save_card_to_resource)
	save_all_finishes_button.pressed.connect(_save_card_to_resource.bind(true))
	reload_button.pressed.connect(_reload_card_from_resource)
	reset_button.pressed.connect(_reset_preview_offset)
	use_3d_check.toggled.connect(_on_use_3d_toggled)
	use_flash_check.toggled.connect(_on_use_flash_toggled)
	flash_type_selector.item_selected.connect(_on_flash_type_selected)
	finish_selector.item_selected.connect(func(_index: int) -> void: _on_finish_controls_changed())
	edit_tabs.tab_changed.connect(_on_edit_tab_changed)
	reset_layer_depths_button.pressed.connect(_reset_layer_depths)


func _sync_runtime_controls() -> void:
	if not is_node_ready():
		return
	_sync_card_selector()
	_sync_offset_controls()
	_sync_background_controls()
	_sync_card_fields()
	_sync_layer_depth_controls()


func _on_edit_tab_changed(index: int) -> void:
	var editing_depth := index == 1
	depth_page.visible = editing_depth
	card_field_page.visible = not editing_depth
	preview_caption.text = "4× 全息景深预览" if editing_depth else "4× 像素预览"
	for control: Control in [use_3d_check, use_flash_check, finish_selector, flash_type_selector]:
		control.visible = not editing_depth
	reset_button.visible = not editing_depth
	save_all_finishes_button.visible = not editing_depth
	if editing_depth:
		finish_selector.select(CardFinishPreview.Finish.HOLOGRAPHIC)
		use_3d_check.set_pressed_no_signal(true)
		use_flash_check.set_pressed_no_signal(true)
		_preview_effect_material.set_shader_parameter("use_3d", true)
		_finish_preview.enabled = true
		_on_finish_controls_changed()


func _sync_layer_depth_controls() -> void:
	var has_layers := _preview_data != null and not _preview_data.inspection_art_layers.is_empty()
	if not has_layers and edit_tabs.current_tab == 1: edit_tabs.current_tab = 0
	edit_tabs.set_tab_disabled(1, not has_layers)
	for row: Node in depth_rows.get_children():
		depth_rows.remove_child(row)
		row.queue_free()
	if not has_layers: return
	for index: int in _preview_data.inspection_art_layers.size() + 1:
		var row := HBoxContainer.new()
		row.name = "LayerDepth%d" % index
		depth_rows.add_child(row)
		var label := Label.new()
		label.custom_minimum_size.x = DEPTH_NAME_WIDTH
		if index == 0:
			label.text = "背景"
		elif index <= _preview_data.inspection_art_layer_names.size():
			label.text = _preview_data.inspection_art_layer_names[index - 1]
		else:
			label.text = "立绘层 %d" % index
		row.add_child(label)
		var slider := HSlider.new()
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(slider)
		var spin := SpinBox.new()
		spin.name = "DepthValue"
		spin.custom_minimum_size.x = DEPTH_FIELD_WIDTH
		spin.min_value = 0.0
		spin.max_value = CardData.INSPECTION_MAX_DEPTH
		spin.step = DEPTH_STEP
		spin.suffix = "×"
		spin.value = _preview_data.get_inspection_layer_depth(index)
		row.add_child(spin)
		spin.share(slider)
		spin.value_changed.connect(_on_layer_depth_changed.bind(index))


func _on_layer_depth_changed(value: float, index: int) -> void:
	var key := _preview_data.get_inspection_layer_key(index)
	if is_equal_approx(value, _preview_data.get_default_inspection_layer_depth(index)):
		_preview_data.inspection_art_depths.erase(key)
	else:
		_preview_data.inspection_art_depths[key] = value
	_queue_preview_refresh()


func _reset_layer_depths() -> void:
	for index: int in _preview_data.inspection_art_layers.size() + 1:
		_preview_data.inspection_art_depths.erase(_preview_data.get_inspection_layer_key(index))
	_sync_layer_depth_controls()
	_queue_preview_refresh()


func _sync_card_selector() -> void:
	if not is_instance_valid(card_selector) or card_data == null:
		return
	for item_index: int in card_selector.item_count:
		if card_selector.get_item_metadata(item_index) == card_data.resource_path:
			card_selector.select(item_index)
			card_selector.ensure_current_is_visible()
			return


func _sync_card_type_selector() -> void:
	if not is_instance_valid(card_type_selector):
		return
	for item_index: int in card_type_selector.item_count:
		if card_type_selector.get_item_id(item_index) == (ALL_CARD_TYPES if _active_selector_card_type < 0 else _active_selector_card_type):
			card_type_selector.select(item_index)
			return


func _sync_offset_controls() -> void:
	# 程序回填 SpinBox 时临时阻断信号，避免 setter 递归刷新。
	if not is_instance_valid(offset_x_spin_box):
		return
	offset_x_spin_box.set_block_signals(true)
	offset_y_spin_box.set_block_signals(true)
	offset_x_spin_box.value = preview_art_offset.x
	offset_y_spin_box.value = preview_art_offset.y
	offset_x_spin_box.set_block_signals(false)
	offset_y_spin_box.set_block_signals(false)


func _sync_background_controls() -> void:
	var enabled := _preview_data != null
	background_selector.disabled = not enabled
	save_shared_background_button.disabled = not enabled
	apply_same_pack_background_button.disabled = not enabled
	var use_overframe := enabled and _preview_data.uses_overframe_background(_is_overframe_preview())
	save_shared_background_button.text = "保存超框共用" if use_overframe else "保存普通共用"
	save_shared_background_button.tooltip_text = "超框位置也用于装备、法术和资源的全部外观。" if use_overframe else "保存非超框随从卡的共用背景位置。"
	background_selector.select(int(_preview_data.background_style) if enabled else -1)
	var offset := _preview_data.get_background_offset(_preview_data.background_style, _is_overframe_preview()) if enabled else Vector2i.ZERO
	background_x_spin_box.editable = enabled
	background_y_spin_box.editable = enabled
	background_x_spin_box.set_value_no_signal(offset.x)
	background_y_spin_box.set_value_no_signal(offset.y)


func _on_background_selected(index: int) -> void:
	if _preview_data == null: return
	_preview_data.background_style = index as CardData.BackgroundStyle
	_sync_background_controls()
	_queue_preview_refresh()


func _on_background_offset_changed(_value: float) -> void:
	if _preview_data == null: return
	var offset := Vector2i(int(background_x_spin_box.value), int(background_y_spin_box.value))
	_preview_data.set_background_offset(_preview_data.background_style, offset, _is_overframe_preview())
	_queue_preview_refresh()


func _is_overframe_preview() -> bool:
	return _finish_preview != null and _finish_preview.finish == CardFinishPreview.Finish.OVERFRAME


func _apply_background_to_same_pack() -> void:
	if _preview_data == null:
		return
	if card_data.pack_id.is_empty():
		_set_status("当前卡牌没有所属卡包，未执行批量应用。")
		return
	var style := _preview_data.background_style
	var overframe := _is_overframe_preview()
	var offset := _preview_data.get_background_offset(style, overframe)
	var changed := 0
	for catalog_card: CardData in _catalog:
		if catalog_card.pack_id != card_data.pack_id:
			continue
		var path := catalog_card.resource_path
		var target := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as CardData
		if target == null:
			continue
		target.background_style = style
		target.set_background_offset(style, offset, overframe)
		if ResourceSaver.save(target, path) != OK:
			continue
		catalog_card.background_style = style
		catalog_card.set_background_offset(style, offset, overframe)
		var existing_draft := _drafts.get(path) as CardData
		if existing_draft != null:
			existing_draft.background_style = style
			existing_draft.set_background_offset(style, offset, overframe)
		if card_data != catalog_card and card_data.resource_path == path:
			card_data.background_style = style
			card_data.set_background_offset(style, offset, overframe)
		changed += 1
	if changed == 0:
		_set_status("没有卡牌成功保存；请确认目标资源可写。")
		return
	_refresh_preview()
	_set_status("已将背景 %s 及位置 %s 应用到卡包“%s”的 %d 张卡牌。" % [CardData.BACKGROUND_NAMES[style], offset, CardPackRegistry.get_display_name(card_data.pack_id), changed])


func _save_shared_background_position() -> void:
	if _preview_data == null:
		_set_status("请先选择一张卡牌和背景。")
		return
	var style := _preview_data.background_style
	var overframe := _preview_data.uses_overframe_background(_is_overframe_preview())
	var offset := _preview_data.get_background_offset(style, overframe)
	var previous := CardData.BACKGROUND_SETTINGS.get_offset(style, overframe)
	CardData.BACKGROUND_SETTINGS.set_offset(style, offset, overframe)
	var error := ResourceSaver.save(CardData.BACKGROUND_SETTINGS, "res://resources/ui/card_background_settings.tres")
	if error != OK:
		CardData.BACKGROUND_SETTINGS.set_offset(style, previous, overframe)
		_set_status("共用背景位置保存失败（错误码%d）。" % error)
		return
	_refresh_preview()
	_set_status("已保存%s卡共用的%s背景位置：%s。" % ["超框" if overframe else "普通", CardData.BACKGROUND_NAMES[style], offset])


func _on_card_selected(item_index: int) -> void:
	var resource_path := str(card_selector.get_item_metadata(item_index))
	var selected_resource := load(resource_path) as CardData
	if selected_resource == null:
		_set_status("无法载入卡牌资源：%s" % resource_path)
		return
	card_data = selected_resource


func _on_card_type_selected(item_index: int) -> void:
	_active_selector_card_type = card_type_selector.get_item_id(item_index)
	if _active_selector_card_type == ALL_CARD_TYPES: _active_selector_card_type = -1
	_populate_card_selector()
	_queue_preview_refresh()


func _sync_card_fields() -> void:
	if not is_instance_valid(name_input): return
	name_input.set_block_signals(true)
	name_input.text = _preview_data.display_name if _preview_data != null else ""
	name_input.editable = _preview_data != null
	name_input.set_block_signals(false)
	var equipment := _preview_data != null and _preview_data.card_type == CardData.CardType.EQUIPMENT
	value_title.text = "攻击力修正" if equipment else "基础攻击力"
	health_title.text = "生命修正" if equipment else "生命值"
	cooldown_spin_box.editable = _preview_data != null and _preview_data.card_type == CardData.CardType.MINION
	cooldown_spin_box.visible = cooldown_spin_box.editable
	%CooldownTitle.visible = cooldown_spin_box.editable
	if cooldown_spin_box.editable:
		cooldown_spin_box.set_value_no_signal(_preview_data.cooldown_seconds)
	armor_title.text = "护甲修正" if equipment else "护甲"
	for entry: Array in [[value_spin_box, &"base_value", &"equipment_action_delta", -99, CardData.MAXIMUM_BASE_VALUE], [health_spin_box, &"max_health", &"equipment_health_delta", -99, CardData.MAXIMUM_HEALTH], [armor_spin_box, &"armor", &"equipment_armor_delta", 0, CardData.MAXIMUM_ARMOR]]:
		var spin: SpinBox = entry[0]
		var field: StringName = entry[2] if equipment else entry[1]
		spin.set_block_signals(true)
		spin.min_value = entry[3] if equipment else 0
		spin.max_value = 99 if equipment else entry[4]
		spin.editable = _preview_data != null and _editable_fields(_preview_data).has(field)
		spin.value = _preview_data.get(field) if spin.editable else 0
		spin.tooltip_text = "法术卡按各自的效果说明结算。" if _preview_data != null and _preview_data.card_type == CardData.CardType.SPELL else ""
		spin.set_block_signals(false)
	save_button.disabled = _preview_data == null
	save_all_finishes_button.disabled = _preview_data == null


func _on_offset_x_changed(value: float) -> void:
	preview_art_offset = Vector2i(int(value), preview_art_offset.y)


func _on_offset_y_changed(value: float) -> void:
	preview_art_offset = Vector2i(preview_art_offset.x, int(value))


func _nudge_preview(direction: Vector2i) -> void:
	preview_art_offset += direction


func _on_use_3d_toggled(enabled: bool) -> void:
	_preview_effect_material.set_shader_parameter("use_3d", enabled)
	_finish_preview.refresh()


func _on_use_flash_toggled(enabled: bool) -> void:
	_finish_preview.enabled = enabled
	_update_finish_render_scale()
	_refresh_preview()


func _on_finish_controls_changed() -> void:
	_finish_preview.finish = finish_selector.get_selected_id() as CardFinishPreview.Finish
	_preview_art_offset = _preview_data.get_art_offset_for_finish(_selected_finish_key()) if _preview_data != null else Vector2i.ZERO
	_sync_offset_controls()
	_sync_background_controls()
	_update_finish_render_scale()
	flash_type_selector.disabled = _finish_preview.finish not in [CardFinishPreview.Finish.FOIL, CardFinishPreview.Finish.OVERFRAME]
	_refresh_preview()


func _update_finish_render_scale() -> void:
	var render_scale := FINISH_RENDER_SCALE
	preview_viewport.size = Vector2i((preview_display.size * render_scale).round())
	preview_viewport.canvas_transform = Transform2D.IDENTITY.scaled(Vector2.ONE * render_scale)
	_preview_effect_material.set_shader_parameter("texture_render_scale", render_scale)


func _on_flash_type_selected(item_index: int) -> void:
	_preview_effect_material.set_shader_parameter(
		"flash_type",
		flash_type_selector.get_item_id(item_index)
	)
	if _finish_preview.finish in [CardFinishPreview.Finish.FOIL, CardFinishPreview.Finish.OVERFRAME]:
		_finish_preview.surface_finish = (CardAppearance.Surface.SILVER + flash_type_selector.get_item_id(item_index)) as CardAppearance.Surface
		_finish_preview.refresh()


func _on_back_button_pressed() -> void:
	if Engine.is_editor_hint():
		_set_status("请运行场景后使用“返回主界面”。")
		return
	var display_shell := get_tree().get_first_node_in_group(&"game_display_shell")
	if (
		is_instance_valid(display_shell)
		and display_shell.is_ancestor_of(self)
		and display_shell.has_method("close_card_art_tuner")
	):
		display_shell.change_screen(Callable(display_shell, "close_card_art_tuner"))
		return
	preload("res://scripts/ui/screen_transition.gd").change_scene(get_tree(), MAIN_SCENE_PATH)


func _queue_preview_refresh() -> void:
	# 同一帧多个属性变化只排队一次刷新，减少 @tool 模式重复重建卡面。
	if not is_inside_tree() or _refresh_queued:
		return

	_refresh_queued = true
	call_deferred("_refresh_preview")


func _refresh_preview() -> void:
	_refresh_queued = false
	if not is_instance_valid(preview_card):
		return

	if card_data == null:
		preview_card.set_card_data(null)
		_finish_preview.refresh()
		status_label.text = "当前筛选没有卡牌。可更换卡包、种类或搜索条件。"
		return

	# 每张卡保留独立草稿，刷新只重画草稿，不改写真实资源。
	# 预览副本把当前取景写入 art_offset，草稿分别保存非超框和超框坐标。
	var preview_data := _preview_data.duplicate() as CardData
	preview_data.art_offset = preview_art_offset
	preview_card.set_card_data(preview_data)
	preview_card.configure_drag_source(false)
	_finish_preview.refresh()
	var offset_label := "超框取景" if _selected_finish_key() == &"overframe" else "非超框共用取景"
	status_label.text = "%s · %s · %s | %s %s | %s" % [
		preview_data.display_name, CardPackRegistry.get_display_name(card_data.pack_id) if not card_data.pack_id.is_empty() else "未指定卡包",
		card_data.get_card_type_name(), offset_label, preview_art_offset,
		("有未保存卡牌修改 · " if _has_unsaved_changes(card_data) else "") + _finish_preview.get_description(),
	]
	_update_current_list_label()


func _update_current_list_label() -> void:
	if card_data == null: return
	for index: int in card_selector.item_count:
		if card_selector.get_item_metadata(index) == card_data.resource_path:
			var suffix := " · 衍生" if card_data.is_derived else (" · 停用" if not card_data.is_available else "")
			card_selector.set_item_text(index, _preview_data.display_name + (" *" if _has_unsaved_changes(card_data) else "") + suffix)
			return


func _save_card_to_resource(all_finishes: bool = false) -> void:
	if card_data == null or card_data.resource_path.is_empty():
		_set_status("请选择有独立资源文件的卡牌。")
		return
	if _preview_data.display_name.strip_edges().is_empty():
		_set_status("卡牌名称不能为空；尚未保存。")
		return
	# 先读磁盘最新定义，仅叠加本次真正改动的字段，保留效果ID、关键词与其他资料。
	var saved := ResourceLoader.load(card_data.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE) as CardData
	if saved == null:
		_set_status("无法读取卡牌资源，尚未保存。")
		return
	for field: StringName in _editable_fields(card_data):
		if _preview_data.get(field) != card_data.get(field): saved.set(field, _preview_data.get(field))
	for style: int in _preview_data.background_offsets:
		var offset: Vector2i = _preview_data.background_offsets[style]
		if card_data.background_offsets.get(style) != offset:
			saved.background_offsets[style] = offset
	for style: int in _preview_data.background_overframe_offsets:
		var offset: Vector2i = _preview_data.background_overframe_offsets[style]
		if card_data.background_overframe_offsets.get(style) != offset:
			saved.background_overframe_offsets[style] = offset
	if not _preview_data.inspection_art_layers.is_empty():
		for index: int in _preview_data.inspection_art_layers.size() + 1:
			var key := _preview_data.get_inspection_layer_key(index)
			var depth: Variant = _preview_data.inspection_art_depths.get(key)
			if depth == card_data.inspection_art_depths.get(key): continue
			if depth == null: saved.inspection_art_depths.erase(key)
			else: saved.inspection_art_depths[key] = depth
	if all_finishes:
		saved.set_art_offset_for_all_finishes(preview_art_offset)
	else:
		# 只写调整过的取景，同时保留磁盘上另一类的新坐标。
		for finish_key: StringName in CardData.ART_OFFSET_KEYS:
			var offset := _preview_data.get_art_offset_for_finish(finish_key)
			if offset != card_data.get_art_offset_for_finish(finish_key): saved.set_art_offset_for_finish(finish_key, offset)
	var error := ResourceSaver.save(saved, card_data.resource_path)
	if error != OK:
		_set_status("保存失败（错误码%d）；预览草稿仍保留。" % error)
		return
	for property: Dictionary in saved.get_property_list():
		if int(property.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE: card_data.set(property.name, saved.get(property.name))
	card_data.emit_changed()
	_drafts.erase(_draft_key(card_data))
	card_data = _card_data
	card_resource_saved.emit(card_data)
	_refresh_preview()
	_set_status("已保存：%s（%s）" % [card_data.display_name, "两类取景已统一" if all_finishes else "非超框与超框取景已保存"])


func _reload_card_from_resource() -> void:
	if card_data == null: return
	var loaded := ResourceLoader.load(card_data.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE) as CardData if not card_data.resource_path.is_empty() else card_data
	if loaded == null:
		_set_status("无法重新读取资源，草稿仍保留。")
		return
	for property: Dictionary in loaded.get_property_list():
		if int(property.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE: card_data.set(property.name, loaded.get(property.name))
	_drafts.erase(_draft_key(card_data))
	card_data = _card_data
	_refresh_preview()
	_set_status("已从资源重新载入，放弃当前卡牌未保存修改。")


func _reset_preview_offset() -> void:
	preview_art_offset = Vector2i.ZERO
	_set_status("预览偏移已归零；点击保存后才会写入资源。")


func _set_status(message: String) -> void:
	if is_instance_valid(status_label):
		status_label.text = message
