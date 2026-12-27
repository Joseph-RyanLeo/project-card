class_name SquadView
extends PanelContainer

## 一个小队的显示与交互组件，BoardSlot 直接继承它作为真实战场槽。
##
## SquadData 决定卡牌水平顺序、覆盖层级、双卡布局和牌型输入；
## SquadView 只把真实数据或假设副本渲染出来，并管理随从/整队两种拖拽对象。
## `_preview_squad_data` 永远是显示副本，成功放置前不得写回真实 squad_data。

signal squad_clicked(squad_view: SquadView, card_data: CardData)
signal click_carry_requested(data: Dictionary, pointer_global_position: Vector2)
signal card_inspection_requested(card_view: CardView, card_data: CardData, owned_card: OwnedCard)

const StatusIndicatorStyle = preload("res://scripts/ui/status_indicator_style.gd")
const CrystalDragonMovementVisual = preload("res://scripts/battle/crystal_dragon_movement_visual.gd")
const CardSlotLayout = preload("res://scripts/data/card_slot_layout.gd")
const CARD_VIEW_SCENE: PackedScene = preload("res://scenes/ui/CardView.tscn")
const OwnedCard = preload("res://scripts/data/owned_card.gd")
const EQUIPMENT_INDICATOR_SCRIPT: Script = preload(
	"res://scripts/ui/equipment_indicator.gd"
)
const CARD_SNAPSHOT_VISUAL_SCRIPT: Script = preload(
	"res://scripts/ui/card_snapshot_visual.gd"
)
const DEATH_DISSOLVE_SHADER: Shader = preload(
	"res://shaders/card_death_dissolve.gdshader"
)
const BATTLE_RESULT_ACTION_TEXTURES: Array[Texture2D] = [
	preload("res://assets/actions/action_melee.png"),
	preload("res://assets/actions/action_ranged.png"),
	preload("res://assets/actions/action_magic.png"),
] # 输出伤害依次使用近战、远程、法术行动图标
const BATTLE_RESULT_HEAL_TEXTURE: Texture2D = preload("res://assets/actions/action_heal.png")
const BATTLE_RESULT_ARMOR_TEXTURE: Texture2D = preload("res://assets/actions/action_defense.png")
const BATTLE_RESULT_HEALTH_TEXTURE: Texture2D = preload("res://assets/stats/health.png")
const BATTLE_RESULT_DEATH_TEXTURE: Texture2D = preload("res://assets/stats/battle_result_death.png")
const CARD_SIZE := Vector2(99, 136) # 每张随从卡始终保持的完整裸卡尺寸
const EquipmentIndicatorStyleScript = preload(
	"res://scripts/ui/equipment_indicator_style.gd"
)
const EQUIPMENT_INDICATOR_SIZE := EquipmentIndicatorStyleScript.DISPLAY_SIZE
const PREVIEW_ALPHA: float = 0.4 # 放置预览中待加入卡牌的不透明度
const INACTIVE_ATTRIBUTE_ALPHA: float = 0.4 # 非属性来源卡牌对应图标与数字的不透明度
const MODE_SWITCH_HOVER_SECONDS: float = 0.65 # 悬停多久后在“随从/小队”操作对象之间切换
const CARD_LIFT_OFFSET: float = 7.0 # 随从优先反馈时，鼠标下卡牌向上抽出的距离
const SQUAD_LIFT_OFFSET: float = 7.0 # 小队整体反馈时，全部成员一起向上提起的距离
const SQUAD_SHAKE_ANGLE: float = 2.5 # 小队优先反馈触发时左右短促震动的角度
const SQUAD_SHAKE_DURATION: float = 0.13 # 小队优先反馈单次震动的总时长（秒）
const STACK_TARGET_MAX_ROTATION_ANGLE: float = 2.0 # 拖动卡贴近合法目标时，目标小队持续旋转颤动的最大角度
const STACK_TARGET_ROTATION_CYCLE_DURATION: float = 0.2 # 合法叠卡目标完成一次丝滑左右轻晃的总时长（秒）
const SQUAD_SHADOW_OFFSET := Vector2(5.0, 7.0) # 小队整体阴影相对小队的偏移
const SQUAD_SHADOW_COLOR := Color(0.0, 0.0, 0.0, 0.34) # 小队整体反馈阴影的颜色与透明度
const LAYOUT_TWEEN_DURATION: float = 0.15 # 小队随行布局让位、恢复和飞入的动画时长（秒）
const CRYSTAL_TRAIL_HEIGHT := 103.0 # 晶屑从立绘下沿散开
const CRYSTAL_TRAIL_DURATION := 0.32 # 卡面到位后晶屑仍短暂可见的总时长（秒）
const CRYSTAL_MINIMUM_MOVEMENT := 2.0 # 小于此距离的排版微调不出现晶屑
const PATTERN_LABEL_SIZE := Vector2(64.0, 14.0) # 小队牌型名称标签的固定显示尺寸
const PATTERN_LABEL_TOP: float = 136.0 # 牌型标签顶边相对卡牌顶边的像素位置
const REAL_PATTERN_COLOR := Color(1.0, 0.91, 0.58, 1.0) # 真实牌型名称使用的文字颜色
const PREVIEW_PATTERN_COLOR := Color(0.58, 0.9, 1.0, 0.9) # 假设牌型名称使用的文字颜色与透明度
const BATTLE_STATUS_LABEL_SIZE := Vector2(124.0, 28.0) # 疲劳等小队级 Buff 的临时显示尺寸
const BATTLE_STATUS_LABEL_TOP: float = 18.0 # 战斗状态条相对卡牌顶边的位置，避开相邻行牌型标签
const BATTLE_ACTION_LABEL_SIZE := Vector2(124.0, 16.0) # 单次行动者或目标反馈的固定显示尺寸
const BATTLE_ACTION_LABEL_TOP: float = 48.0 # 行动反馈覆盖在小队中部的垂直位置
const TARGET_PRIORITY_BADGE_SIZE := Vector2(32.0, 20.0) # 小队有效受击优先级标签的尺寸
const TARGET_PRIORITY_BADGE_TOP: float = 19.0 # 标签放在最后一张卡的右上插画区，避开标题、行动图标与状态数值
const TARGET_PRIORITY_BADGE_INSET: float = 3.0 # 标签距小队可见右边缘的留白
const BATTLE_ACTION_FEEDBACK_SECONDS: float = 0.7 # 单次行动文字保持可读的时长（秒）
const BATTLE_ACTION_LIFT_PIXELS: float = 6.0 # 小队行动时全部卡牌向上抬起的距离
const BATTLE_ACTION_LIFT_SECONDS: float = 0.18 # 小队完成抬起并回到原位的总时长（秒）
const BattleCardFlash = preload("res://scripts/battle/battle_card_flash.gd")
const BATTLE_HIT_SECONDS := 0.11 # 一倍速时闪白与轻抖的总时长
const BATTLE_HIT_MIN_SECONDS := 0.065 # 高倍速时留给反馈的最短时间
const BATTLE_HIT_SHAKE := 2.0 # 小队受击时水平轻抖的峰值逻辑像素
const BATTLE_HIT_FLASH_ALPHA := 0.83 # 瞬间白色覆盖的最高不透明度
const BATTLE_HIT_FLASH_Z := 520 # 瞬白盖住小队叠卡，弹道和其他战斗层仍可盖住瞬白
const DEATH_DISSOLVE_BODY_SECONDS: float = 0.5 # 阵亡卡牌主体按噪声阈值完全溶解所需时间（秒）
const DEATH_DISSOLVE_EDGE_SECONDS: float = 0.56 # 蓝色侵蚀区域仅比主体稍慢退场的总时长（秒）
const DEATH_DISSOLVE_FILL_COLOR := Color(0.52549, 0.905882, 1.0, 0.42) # #86e7ff 半透明侵蚀填色
const DEATH_DISSOLVE_OUTLINE_COLOR := Color(0.52549, 0.905882, 1.0, 1.0) # #86e7ff 实色侵蚀描边
const DEATH_DISSOLVE_OUTLINE_PIXELS: float = 1.0 # 死亡侵蚀实色描边固定为 1px
const BATTLE_RESULT_CARD_MODULATE := Color(0.30, 0.30, 0.30, 1.0) # 战后卡面进一步压暗，统计图标本身不受影响
const BATTLE_RESULT_CONTENT_WIDTH: float = 82.0 # 原生图标与卢恩数字在卡面中央占用的宽度
const BATTLE_RESULT_ROW_HEIGHT: float = 30.0 # 兼容治疗图标原生 28px 高度的统计行高
const BATTLE_RESULT_OVERLAY_Z_INDEX: int = 2000 # 战后统计盖住卡牌，但低于2400层的路径／天赋面板与商店、检视
const BATTLE_RESULT_DEATH_SIZE := Vector2(10.0, 10.0) # 用户提供骷髅图标保持原生像素尺寸

var squad_data: SquadData
# 真实模式和预览模式互斥；ghost_cards 标识预览中需要半透明的待加入卡。
var _preview_squad_data: SquadData
var _preview_ghost_cards: Array[CardData] = [] # 预览中半透明的卡；为空时整队都是虚影
var _show_target_priority: bool = false
var _target_priority_weight: int = -1
var _card_views: Dictionary = {}
var _drag_enabled: bool = false
var _source_row: Node
var _prefer_minion: bool = true
var _hovered_card: CardData
var _active_drag_kind: StringName = &"card"
var _locked_drag_kind: StringName = &""
var _locked_drag_card: CardData
var _drag_hidden_card: CardData
var _service_ghost_ids: Array[StringName] = []
var _last_clicked_card: CardData
var _mode_timer: Timer
var _squad_shadow: Panel
var _shake_tween: Tween
var _layout_tween: Tween
var _stack_target_feedback_strength: float = 0.0
var _stack_target_rotation_tween: Tween
var _stack_target_snapshot_layer: Control
var _squad_feedback_active: bool = false
var _displayed_pattern_result: RunePatternResult
var _battle_pattern_result: RunePatternResult
var _battle_active_rune_slots: Array[Dictionary] = [] # 战斗临时遮蔽后的生效符文顺序
var _battle_action_tween: Tween
var _battle_action_lift_tween: Tween
var _battle_hit_tween: Tween
var _battle_hit_flash: BattleCardFlash
var _death_dissolve_tween: Tween
var _death_dissolving: bool = false
var _death_dissolve_material: ShaderMaterial
var _death_dissolve_item_count: int = 0
var _death_dissolve_original_materials: Dictionary = {} # 复活取消溶解时逐节点恢复原材质
var _death_dissolve_original_mouse_filter: int = Control.MOUSE_FILTER_STOP
var _death_dissolve_original_drag_enabled: bool = false
var _battle_result_overlay: Control
var _battle_result_rows: VBoxContainer
var _battle_result_death_icon: TextureRect
var _battle_result_active: bool = false
var _battle_result_statistics_suppressed: bool = false
var _inspection_pattern_suppressed: bool = false
var _battle_result_statistics: Dictionary = {}
var _battle_result_defeated: bool = false
var _battle_result_action_type: CardData.ActionType = CardData.ActionType.MELEE
var _equipment_indicators: Dictionary = {}
var _celestial_views: Dictionary = {}
var _crystal_movement_enabled := false
var _crystal_movement_visual: Node2D

@onready var stack_feedback_layer: Control = %StackFeedbackLayer
@onready var squad_lift_layer: Control = %SquadLiftLayer
@onready var card_visual_layer: Control = %CardVisualLayer
@onready var pattern_label: Label = %PatternLabel
@onready var battle_status_label: Label = %BattleStatusLabel
@onready var battle_action_label: Label = %BattleActionLabel
@onready var target_priority_badge: Label = %TargetPriorityBadge


# --- 生命周期与真实/预览显示源 ---
func _ready() -> void:
	_create_mode_timer()
	_create_squad_shadow()
	_refresh()


func set_squad_data(value: SquadData) -> void:
	squad_data = value
	_preview_squad_data = null
	_preview_ghost_cards.clear()
	_battle_pattern_result = null
	_battle_active_rune_slots.clear()
	_target_priority_weight = -1
	if is_node_ready():
		_refresh()


func get_squad_data() -> SquadData:
	return squad_data


func set_preview_squad(
	value: SquadData,
	ghost_cards: Array[CardData] = []
) -> void:
	squad_data = null
	_preview_squad_data = value
	_preview_ghost_cards.assign(ghost_cards)
	if is_node_ready():
		_refresh()


func is_preview() -> bool:
	return _preview_squad_data != null


func _get_card_preview_alpha(card_data: CardData) -> float:
	if _is_service_ghost(card_data): return CardView.COLLECTION_DRAG_GHOST_ALPHA
	return (
		PREVIEW_ALPHA
		if is_preview()
		and (_preview_ghost_cards.is_empty() or _preview_ghost_cards.has(card_data))
		else 1.0
	)


func get_display_data() -> SquadData:
	return _preview_squad_data if is_preview() else squad_data


func get_displayed_pattern_result() -> RunePatternResult:
	return _displayed_pattern_result


func get_current_visual_squad_data() -> SquadData:
	var data := get_display_data()
	if data == null or _drag_hidden_card == null or is_preview():
		return data
	# 从小队抽出单卡时，真实数据要等成功 drop 后才修改；拖动期间的
	# 实时卡牌与颤动快照都必须使用同一份“临时移除该卡”的显示副本。
	var visible_data := data.duplicate_squad()
	visible_data.remove_card(_drag_hidden_card)
	return visible_data


func get_card_data() -> CardData:
	var data := get_display_data()
	return data.horizontal_cards[0] if data != null and not data.horizontal_cards.is_empty() else null


func get_last_clicked_card() -> CardData:
	return _last_clicked_card if _last_clicked_card != null else get_card_data()


func set_battle_status(
	current_health: int,
	current_armor: int,
	remaining_cooldown: float,
	fatigue_stacks: int = 0,
	action_value: int = -1,
	action_type: int = -1,
	pattern_result: RunePatternResult = null,
	active_rune_slots: Array[Dictionary] = [],
	masked_runes_by_card: Dictionary = {},
	spent_emblem_slots_by_card: Dictionary = {},
	rune_element_overrides_by_card: Dictionary = {},
	target_weight: int = -1,
	masked_wounds_by_card: Dictionary = {},
	stat_baselines: Vector3i = CardView.NO_STAT_BASELINES
) -> void:
	if not is_node_ready():
		return
	var display_data := get_display_data()
	# 倒计时每帧变化，牌型和参与高亮的格子通常不变。光环能单独改变牌型，不能只比元素。
	var pattern_changed := is_preview() or pattern_result == null or _battle_pattern_result == null \
		or _battle_pattern_result.pattern_type != pattern_result.pattern_type \
		or _battle_pattern_result.participating_indices != pattern_result.participating_indices \
		or _battle_active_rune_slots != active_rune_slots
	_battle_pattern_result = pattern_result
	var highlighted_runes_by_card := {}
	if pattern_changed:
		_battle_active_rune_slots.assign(active_rune_slots)
		_refresh_pattern_label(display_data, float(display_data.get_display_width()))
		highlighted_runes_by_card = _get_highlighted_runes_by_card(display_data, _displayed_pattern_result, _battle_active_rune_slots)
	else:
		_displayed_pattern_result = pattern_result
	var action_source := display_data.get_action_source()
	var vitals_source := display_data.get_vitals_source()
	_target_priority_weight = target_weight
	for card_view: CardView in get_card_views():
		card_view.set_battle_stat_baselines(stat_baselines)
		card_view.set_battle_target_weight_display_enabled(_show_target_priority)
		var masked_indices: Array[int] = []
		masked_indices.assign(masked_runes_by_card.get(card_view.card_data, []))
		card_view.set_battle_masked_runes(masked_indices)
		card_view.set_battle_rune_element_overrides(rune_element_overrides_by_card.get(card_view.card_data, {}))
		var spent_indices: Array[int] = []
		spent_indices.assign(spent_emblem_slots_by_card.get(card_view.card_data, []))
		var masked_wound_indices: Array[int] = []
		masked_wound_indices.assign(masked_wounds_by_card.get(card_view.card_data, []))
		card_view.set_battle_status_slot_states(spent_indices, masked_wound_indices)
		if pattern_changed:
			card_view.set_rune_pattern_highlights(
				_get_card_highlight_indices(highlighted_runes_by_card, card_view.card_data)
			)
		if card_view.card_data == action_source:
			if target_weight >= 0:
				card_view.set_battle_target_weight(target_weight)
			else:
				card_view.clear_battle_target_weight()
			card_view.set_battle_remaining_cooldown(remaining_cooldown)
			if action_type >= 0:
				card_view.set_battle_action_type(action_type as CardData.ActionType)
			else:
				card_view.clear_battle_action_type()
			if action_value >= 0:
				card_view.set_battle_action_value(action_value)
			else:
				card_view.clear_battle_action_value()
		else:
			card_view.clear_battle_target_weight()
			card_view.clear_battle_remaining_cooldown()
			card_view.clear_battle_action_value()
			card_view.clear_battle_action_type()
		if card_view.card_data == vitals_source:
			card_view.set_battle_vitals(current_health, current_armor)
		else:
			card_view.clear_battle_vitals()
	battle_status_label.text = "疲劳 %d" % fatigue_stacks if fatigue_stacks > 0 else ""
	battle_status_label.visible = fatigue_stacks > 0
	_refresh_target_priority_badge()


func set_target_priority_display_enabled(enabled: bool) -> void:
	if _show_target_priority == enabled:
		return
	_show_target_priority = enabled
	for card_view: CardView in get_card_views():
		card_view.set_battle_target_weight_display_enabled(enabled)
	_refresh_target_priority_badge()


func _refresh_target_priority_badge() -> void:
	if not is_instance_valid(target_priority_badge):
		return
	var display_data := get_display_data()
	target_priority_badge.text = str(_target_priority_weight)
	target_priority_badge.visible = (
		_show_target_priority
		and _target_priority_weight >= 0
		and display_data != null
		and display_data.get_action_source() != null
		and not is_preview()
		and not _battle_result_active
	)


func clear_battle_status(clear_result_statistics: bool = false) -> void:
	if not is_node_ready():
		return
	set_crystal_movement_enabled(false)
	if clear_result_statistics:
		clear_battle_result_statistics(false)
	battle_status_label.visible = false
	battle_action_label.visible = false
	_battle_pattern_result = null
	_battle_active_rune_slots.clear()
	_target_priority_weight = -1
	target_priority_badge.visible = false
	for card_view: CardView in get_card_views():
		card_view.set_art_mirrored(false)
		card_view.clear_battle_masked_runes()
		card_view.set_battle_stat_baselines(CardView.NO_STAT_BASELINES)
		card_view.clear_battle_rune_element_overrides()
		card_view.set_battle_status_slot_states([], [])
		card_view.clear_battle_vitals()
		card_view.clear_battle_target_weight()
		card_view.set_battle_target_weight_display_enabled(false)
		card_view.clear_battle_remaining_cooldown()
		card_view.clear_battle_action_value()
		card_view.clear_battle_action_type()
	if _battle_action_tween != null and _battle_action_tween.is_valid():
		_battle_action_tween.kill()
	if _battle_action_lift_tween != null and _battle_action_lift_tween.is_valid():
		_battle_action_lift_tween.kill()
	_clear_battle_hit()
	_refresh()
	if is_instance_valid(squad_lift_layer):
		squad_lift_layer.position = Vector2.ZERO


func show_battle_result_statistics(
	statistics: Dictionary,
	defeated: bool,
	action_type: CardData.ActionType
) -> void:
	_battle_result_statistics = statistics.duplicate(true)
	_battle_result_defeated = defeated
	_battle_result_action_type = action_type
	_battle_result_active = true
	var data := get_current_visual_squad_data()
	if is_node_ready() and data != null and data.is_valid():
		# 战绩只改变统计覆盖层；卡牌、符文和小队布局已经由快照恢复。
		_apply_battle_result_visual_state(float(data.get_display_width()))


func clear_battle_result_statistics(refresh: bool = true) -> void:
	_battle_result_statistics.clear()
	_battle_result_defeated = false
	_battle_result_active = false
	if refresh:
		_refresh()


func set_battle_result_statistics_suppressed(suppressed: bool) -> void:
	_battle_result_statistics_suppressed = suppressed
	if is_instance_valid(_battle_result_overlay):
		_battle_result_overlay.visible = _battle_result_active and not suppressed


func is_battle_result_statistics_suppressed() -> bool:
	return _battle_result_statistics_suppressed


func is_showing_battle_result_statistics() -> bool:
	return _battle_result_active


func get_battle_result_statistics() -> Dictionary:
	return _battle_result_statistics.duplicate(true)


func has_battle_result_death_mark() -> bool:
	return (
		_battle_result_active
		and _battle_result_defeated
		and is_instance_valid(_battle_result_death_icon)
		and _battle_result_death_icon.visible
	)


func get_battle_result_stat_row_count() -> int:
	return _battle_result_rows.get_child_count() if is_instance_valid(_battle_result_rows) else 0


func show_battle_target_action(action: CardData.ActionType, amount: int, speed_multiplier: float) -> void:
	var catalog := preload("res://scripts/battle/hand_drawn/catalog.gd")
	var damage := action in [CardData.ActionType.MELEE, CardData.ActionType.RANGED, CardData.ActionType.MAGIC]
	var message := "受到 %d" % amount if damage else "%s +%d" % [CardData.get_action_type_name_for(action), amount]
	# 给卡心的短闪留出受击闪白时间，头顶数字仍在命中时出现。
	var key := catalog.Profiles.action_kind(action)
	var style := catalog.selected(key)
	var ribbon: bool = catalog.is_tide(key, style) or (style < 0 and catalog.Profiles.get_profile(key).mask_kind == &"soul_ribbon")
	show_battle_action(message, true, _hit_duration(speed_multiplier) if ribbon else 0.0)


func show_battle_action(text_value: String, target_feedback: bool = false, delay: float = 0.0) -> void:
	if not is_node_ready():
		return
	if _battle_action_tween != null and _battle_action_tween.is_valid():
		_battle_action_tween.kill()
	battle_action_label.text = text_value
	battle_action_label.modulate = (
		Color(1.0, 0.55, 0.48, 1.0)
		if target_feedback
		else Color(1.0, 0.94, 0.68, 1.0)
	)
	battle_action_label.visible = true
	_battle_action_tween = create_tween()
	if delay > 0.0:
		battle_action_label.modulate.a = 0.0
		_battle_action_tween.tween_interval(delay)
		_battle_action_tween.tween_property(battle_action_label, "modulate:a", 1.0, 0.0)
	_battle_action_tween.tween_interval(BATTLE_ACTION_FEEDBACK_SECONDS - delay)
	_battle_action_tween.tween_property(battle_action_label, "modulate:a", 0.0, 0.15)
	_battle_action_tween.tween_callback(func() -> void:
		battle_action_label.visible = false
		battle_action_label.modulate.a = 1.0
	)


func play_battle_action_lift(speed_multiplier: float = 1.0) -> void:
	if not is_node_ready() or _death_dissolving:
		return
	if _battle_action_lift_tween != null and _battle_action_lift_tween.is_valid():
		_battle_action_lift_tween.kill()
	var duration := BATTLE_ACTION_LIFT_SECONDS / clampf(speed_multiplier, 0.5, 3.0)
	_battle_action_lift_tween = create_tween()
	_battle_action_lift_tween.set_trans(Tween.TRANS_SINE)
	_battle_action_lift_tween.set_ease(Tween.EASE_OUT)
	_battle_action_lift_tween.tween_property(
		squad_lift_layer,
		"position:y",
		-BATTLE_ACTION_LIFT_PIXELS,
		duration * 0.45
	)
	_battle_action_lift_tween.set_ease(Tween.EASE_IN_OUT)
	_battle_action_lift_tween.tween_property(
		squad_lift_layer,
		"position:y",
		0.0,
		duration * 0.55
	)


func _hit_duration(speed_multiplier: float) -> float:
	return maxf(BATTLE_HIT_SECONDS / clampf(speed_multiplier, 0.5, 3.0), BATTLE_HIT_MIN_SECONDS)


func play_battle_hit(speed_multiplier: float) -> void:
	if not is_node_ready() or _death_dissolving: return
	if is_instance_valid(_battle_hit_tween): _battle_hit_tween.kill()
	if _battle_hit_flash == null:
		_battle_hit_flash = BattleCardFlash.new()
		_battle_hit_flash.name = "BattleHitFlash"
		_battle_hit_flash.z_index = BATTLE_HIT_FLASH_Z
		card_visual_layer.add_child(_battle_hit_flash)
	_set_battle_hit_progress(0.0)
	_battle_hit_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	_battle_hit_tween.tween_method(_set_battle_hit_progress, 0.0, 1.0, _hit_duration(speed_multiplier))


func _set_battle_hit_progress(progress: float) -> void:
	var remaining := 1.0 - progress
	# 受击沿 X，行动抬起沿 Y。两个反馈同时发生时可独立归位。
	squad_lift_layer.position.x = cos(progress * TAU) * remaining * BATTLE_HIT_SHAKE
	if remaining <= 0.0:
		_battle_hit_flash.hide()
		return
	var bounds: Array[Rect2] = []
	for card: CardView in get_card_views():
		if card.visible: bounds.append(card.get_transform() * Rect2(Vector2.ZERO, card.size))
	_battle_hit_flash.show_pulse(bounds, remaining, BATTLE_HIT_FLASH_ALPHA)


func _clear_battle_hit() -> void:
	if is_instance_valid(_battle_hit_tween): _battle_hit_tween.kill()
	if is_instance_valid(_battle_hit_flash): _battle_hit_flash.hide()
	squad_lift_layer.position.x = 0.0


func play_death_dissolve(noise_seed: float = 0.0) -> void:
	if _death_dissolving or not is_node_ready():
		return
	# 首次退场伤势已经写入战斗实例，画面尚未等到下一次状态刷新。
	for card: CardView in get_card_views():
		card.refresh_status_slots()
	_death_dissolving = true
	_death_dissolve_original_mouse_filter = mouse_filter
	_death_dissolve_original_drag_enabled = _drag_enabled
	_death_dissolve_original_materials.clear()
	_drag_enabled = false
	reset_hover_feedback()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _battle_action_tween != null and _battle_action_tween.is_valid():
		_battle_action_tween.kill()
	if _battle_action_lift_tween != null and _battle_action_lift_tween.is_valid():
		_battle_action_lift_tween.kill()
	squad_lift_layer.position = Vector2.ZERO
	var material := ShaderMaterial.new()
	material.shader = DEATH_DISSOLVE_SHADER
	material.set_shader_parameter("dissolve_progress", 0.0)
	material.set_shader_parameter("edge_progress", 0.0)
	material.set_shader_parameter("dissolve_fill_color", DEATH_DISSOLVE_FILL_COLOR)
	material.set_shader_parameter("dissolve_outline_color", DEATH_DISSOLVE_OUTLINE_COLOR)
	material.set_shader_parameter("outline_pixels", DEATH_DISSOLVE_OUTLINE_PIXELS)
	material.set_shader_parameter("noise_seed", noise_seed)
	_death_dissolve_material = material
	_death_dissolve_item_count = 0
	_apply_death_dissolve_material(stack_feedback_layer, material)
	_death_dissolve_tween = create_tween().set_parallel(true)
	_death_dissolve_tween.tween_property(
		material,
		"shader_parameter/dissolve_progress",
		1.0,
		DEATH_DISSOLVE_BODY_SECONDS
	).from(0.0)
	_death_dissolve_tween.tween_property(
		material,
		"shader_parameter/edge_progress",
		1.0,
		DEATH_DISSOLVE_EDGE_SECONDS
	).from(0.0)
	await _death_dissolve_tween.finished


func cancel_death_dissolve() -> void:
	if not _death_dissolving:
		return
	# Tween 可以在后台自然结束；画面立即脱离它正在修改的临时材质，
	# 这样同一帧复活不会闪成全透明，也不会让等待中的退场协程误删槽位。
	for item_value: Variant in _death_dissolve_original_materials:
		var item := item_value as CanvasItem
		if is_instance_valid(item):
			item.material = _death_dissolve_original_materials[item_value] as Material
	_death_dissolve_original_materials.clear()
	_death_dissolving = false
	_death_dissolve_material = null
	_death_dissolve_item_count = 0
	mouse_filter = _death_dissolve_original_mouse_filter
	configure_drag_source(_death_dissolve_original_drag_enabled, _source_row)


func is_death_dissolving() -> bool:
	return _death_dissolving


func get_death_dissolve_progress() -> float:
	if not is_instance_valid(_death_dissolve_material):
		return 0.0
	return float(
		_death_dissolve_material.get_shader_parameter(
			"dissolve_progress"
		)
	)


func get_death_dissolve_item_count() -> int:
	return _death_dissolve_item_count


func _apply_death_dissolve_material(node: Node, material: ShaderMaterial) -> void:
	if node is CanvasItem:
		var item := node as CanvasItem
		_death_dissolve_original_materials[item] = item.material
		item.material = material
		_death_dissolve_item_count += 1
	for child: Node in node.get_children():
		_apply_death_dissolve_material(child, material)


func get_card_view(card_data: CardData) -> CardView:
	return _card_views.get(card_data) as CardView


func get_primary_card_view() -> CardView:
	return get_card_view(get_card_data())


# --- 合法堆叠目标的颤动快照反馈 ---
func set_stack_target_feedback(strength: float) -> void:
	var next_strength := clampf(strength, 0.0, 1.0)
	if next_strength <= 0.0:
		_stack_target_feedback_strength = 0.0
		_stop_stack_target_rotation()
		_remove_stack_target_snapshots()
		return
	_stack_target_feedback_strength = next_strength
	_ensure_stack_target_snapshots()
	_start_stack_target_rotation()


func _start_stack_target_rotation() -> void:
	if (
		_stack_target_rotation_tween != null
		and _stack_target_rotation_tween.is_valid()
	):
		return
	stack_feedback_layer.rotation_degrees = 0.0
	_stack_target_rotation_tween = create_tween()
	_stack_target_rotation_tween.set_loops()
	_stack_target_rotation_tween.set_trans(Tween.TRANS_SINE)
	_stack_target_rotation_tween.set_ease(Tween.EASE_IN_OUT)
	_stack_target_rotation_tween.tween_method(
		_apply_stack_target_rotation,
		0.0,
		-1.0,
		STACK_TARGET_ROTATION_CYCLE_DURATION * 0.25
	)
	_stack_target_rotation_tween.tween_method(
		_apply_stack_target_rotation,
		-1.0,
		1.0,
		STACK_TARGET_ROTATION_CYCLE_DURATION * 0.5
	)
	_stack_target_rotation_tween.tween_method(
		_apply_stack_target_rotation,
		1.0,
		0.0,
		STACK_TARGET_ROTATION_CYCLE_DURATION * 0.25
	)


func _apply_stack_target_rotation(normalized_rotation: float) -> void:
	stack_feedback_layer.rotation_degrees = (
		normalized_rotation
		* STACK_TARGET_MAX_ROTATION_ANGLE
		* _stack_target_feedback_strength
	)


func _stop_stack_target_rotation() -> void:
	if (
		_stack_target_rotation_tween != null
		and _stack_target_rotation_tween.is_valid()
	):
		_stack_target_rotation_tween.kill()
	_stack_target_rotation_tween = null
	if is_instance_valid(stack_feedback_layer):
		stack_feedback_layer.rotation_degrees = 0.0


func get_stack_target_feedback_strength() -> float:
	return _stack_target_feedback_strength


func is_stack_target_rotation_active() -> bool:
	return (
		_stack_target_feedback_strength > 0.0
		and _stack_target_rotation_tween != null
		and _stack_target_rotation_tween.is_valid()
	)


func has_stack_target_snapshots() -> bool:
	return (
		is_instance_valid(_stack_target_snapshot_layer)
		and _stack_target_snapshot_layer.get_child_count() > 0
	)


func get_stack_target_snapshot_count() -> int:
	return (
		_stack_target_snapshot_layer.get_child_count()
		if is_instance_valid(_stack_target_snapshot_layer)
		else 0
	)


func detach_card_view(view: CardView) -> void:
	# 服务接收后原小队不再拥有该节点，后续同步/释放不能销毁它。
	for definition: CardData in _card_views.keys():
		if _card_views[definition] == view:
			_card_views.erase(definition)
			return

func set_service_ghosts(instance_ids: Array[StringName]) -> void:
	var selected: Array[StringName] = []
	if squad_data != null:
		for definition: CardData in squad_data.horizontal_cards:
			var owned := squad_data.get_owned_card(definition)
			if owned != null and instance_ids.has(owned.instance_id): selected.append(owned.instance_id)
		for equipment: OwnedCard in squad_data.get_equipped_items():
			if instance_ids.has(equipment.instance_id): selected.append(equipment.instance_id)
	if selected == _service_ghost_ids: return
	_service_ghost_ids = selected
	_refresh()

func has_service_ghosts() -> bool:
	return not _service_ghost_ids.is_empty()

func _is_service_ghost(definition: CardData) -> bool:
	var owned := get_display_data().get_owned_card(definition) if get_display_data() != null else null
	return owned != null and _service_ghost_ids.has(owned.instance_id)


func get_card_views() -> Array[CardView]:
	var views: Array[CardView] = []
	var data := get_display_data()
	if data == null:
		return views
	for card_data: CardData in data.horizontal_cards:
		var view := get_card_view(card_data)
		if view != null:
			views.append(view)
	return views


func can_show_card_effect_on_hover(card_view: CardView) -> bool:
	# 只有当前 SquadData 中实际显示、可接收鼠标的实体 CardView 才能弹出说明。
	# 鼠标进入事件由 Control 的最终命中测试产生，因此堆叠中被遮挡的卡不会抢悬停。
	if (
		card_view == null
		or _death_dissolving
		or is_preview()
		or card_view.is_snapshot_mode()
		or card_view.card_data == null
		or card_view.card_data.card_type != CardData.CardType.MINION
		or card_view.mouse_filter == Control.MOUSE_FILTER_IGNORE
		or not card_view.is_visible_in_tree()
	):
		return false
	var display_data := get_display_data()
	return (
		display_data != null
		and display_data.horizontal_cards.has(card_view.card_data)
		and get_card_view(card_view.card_data) == card_view
	)


# --- 拖拽对象选择、来源数据与临时隐藏 ---
func configure_drag_source(enabled: bool, source_row: Node = null) -> void:
	_drag_enabled = enabled and not is_preview()
	_source_row = source_row
	for card_data: CardData in _card_views:
		var card_view := _card_views[card_data] as CardView
		card_view.configure_drag_source(_drag_enabled and not _is_service_ghost(card_data), &"board", source_row, self)
	for indicator: Control in _equipment_indicators.values():
		indicator.call("configure", indicator.get("owned_item"), _source_row, self, _drag_enabled and not has_service_ghosts())
	if not _drag_enabled:
		reset_hover_feedback()
	for view: CelestialIndicatorView in _celestial_views.values():
		view.drag_enabled = _drag_enabled and not has_service_ghosts()
		view.source_row = _source_row


func set_prefer_minion(value: bool) -> void:
	_prefer_minion = value
	if _hovered_card != null:
		_apply_immediate_hover_subject()
		if _is_single_card_squad():
			_mode_timer.stop()
		else:
			_mode_timer.start(MODE_SWITCH_HOVER_SECONDS)


func get_active_drag_kind() -> StringName:
	return _locked_drag_kind if not _locked_drag_kind.is_empty() else _active_drag_kind


func enrich_drag_data(data: Dictionary, card_data: CardData) -> Dictionary:
	var enriched := data.duplicate()
	if _locked_drag_kind.is_empty():
		_locked_drag_kind = _get_lockable_drag_kind()
		_locked_drag_card = card_data
	enriched["kind"] = _locked_drag_kind
	enriched["card_data"] = _locked_drag_card
	enriched["squad_data"] = squad_data
	enriched["source_squad"] = self
	enriched["source_card_index"] = (
		squad_data.horizontal_cards.find(_locked_drag_card)
		if squad_data != null
		else -1
	)
	if squad_data != null and _locked_drag_card != null:
		enriched["owned_card"] = squad_data.get_owned_card(_locked_drag_card)
	if _locked_drag_kind == &"squad" and squad_data != null:
		var horizontal_index := squad_data.horizontal_cards.find(_locked_drag_card)
		var squad_grab_position: Vector2 = enriched.get("grab_local_position", Vector2.ZERO)
		if horizontal_index >= 0:
			squad_grab_position.x += squad_data.get_card_x_positions()[horizontal_index]
		enriched["grab_local_position"] = squad_grab_position
		enriched["preview_offset"] = squad_grab_position * (enriched.get("preview_scale", Vector2.ONE) as Vector2)
		enriched["card_data"] = squad_data.get_effect_source()
		enriched["squad_cards"] = squad_data.horizontal_cards.duplicate()
		enriched["squad_x_positions"] = squad_data.get_card_x_positions()
		enriched["squad_layer_cards"] = squad_data.layer_cards.duplicate()
		enriched["squad_size"] = Vector2(squad_data.get_display_width(), CARD_SIZE.y)
	return enriched


func lock_drag_subject(card_data: CardData) -> void:
	if not _locked_drag_kind.is_empty():
		return
	_locked_drag_kind = _get_lockable_drag_kind()
	_locked_drag_card = card_data


func unlock_drag_subject() -> void:
	_locked_drag_kind = &""
	_locked_drag_card = null


func set_drag_hidden_card(card_data: CardData) -> void:
	_drag_hidden_card = card_data
	_refresh()


func clear_drag_hidden_card() -> void:
	if _drag_hidden_card == null:
		return
	_drag_hidden_card = null
	_refresh()


func animate_from_global_position(
	previous_global_position: Vector2,
	include_preview: bool = false,
	keep_origin_ghost: bool = false # 归还原战场位置时保留卡牌虚影；普通排版让位不创建
) -> void:
	if not visible or (is_preview() and not include_preview):
		return
	if _layout_tween != null and _layout_tween.is_valid():
		_layout_tween.kill()
	for view: CardView in get_card_views(): view.clear_return_ghost()
	if keep_origin_ghost:
		card_visual_layer.position = Vector2.ZERO
		for view: CardView in get_card_views(): view.begin_return_ghost(card_visual_layer.get_parent() as Control)
	# previous_global_position 属于画布坐标；CardVisualLayer.position 属于父节点
	# 本地坐标，不能直接相减，否则不同输出缩放下会产生错误位移。
	var visual_parent := card_visual_layer.get_parent() as CanvasItem
	if visual_parent == null:
		return
	card_visual_layer.position = (
		visual_parent
		.get_global_transform_with_canvas()
		.affine_inverse()
		* previous_global_position
	)
	if _crystal_movement_enabled and card_visual_layer.position.length() >= CRYSTAL_MINIMUM_MOVEMENT:
		if is_instance_valid(_crystal_movement_visual):
			_crystal_movement_visual.queue_free()
		var crystal_trail := CrystalDragonMovementVisual.new()
		crystal_trail.name = "CrystalDragonMovement"
		crystal_trail.position = Vector2(custom_minimum_size.x * 0.5, CRYSTAL_TRAIL_HEIGHT)
		crystal_trail.z_index = 24 # 掠光在卡面上方可见
		card_visual_layer.add_child(crystal_trail)
		crystal_trail.play(-card_visual_layer.position, CRYSTAL_TRAIL_DURATION)
		_crystal_movement_visual = crystal_trail
	_layout_tween = create_tween()
	_layout_tween.set_trans(Tween.TRANS_QUAD)
	_layout_tween.set_ease(Tween.EASE_OUT)
	_layout_tween.tween_property(
		card_visual_layer,
		"position",
		Vector2.ZERO,
		LAYOUT_TWEEN_DURATION
	)
	if keep_origin_ghost:
		_layout_tween.finished.connect(func():
			for view: CardView in get_card_views(): view.clear_return_ghost())


func set_crystal_movement_enabled(enabled: bool) -> void:
	_crystal_movement_enabled = enabled
	if not enabled and is_instance_valid(_crystal_movement_visual):
		_crystal_movement_visual.queue_free()
		_crystal_movement_visual = null


func is_layout_animating() -> bool:
	return _layout_tween != null and _layout_tween.is_valid() and _layout_tween.is_running()


func reset_hover_feedback() -> void:
	if is_instance_valid(_mode_timer):
		_mode_timer.stop()
	_hovered_card = null
	_active_drag_kind = _get_immediate_drag_kind()
	_locked_drag_kind = &""
	_locked_drag_card = null
	_set_squad_feedback(false)
	for card_view: CardView in get_card_views():
		card_view.clear_pointer_hover_feedback()
	_sync_equipment_indicator_hover_offset()


# --- 从 SquadData 重建卡牌、布局、属性来源和牌型显示 ---
func _refresh() -> void:
	if not is_node_ready():
		return
	_remove_stack_target_snapshots()

	var data := get_display_data()
	if data == null or not data.is_valid():
		_clear_card_views()
		_clear_equipment_indicator()
		refresh_celestial_indicators(null)
		_displayed_pattern_result = null
		pattern_label.visible = false
		custom_minimum_size = CARD_SIZE
		size = CARD_SIZE
		visible = false
		return
	var created_cards := _sync_card_views(data)

	var display_data := get_current_visual_squad_data()
	if display_data.horizontal_cards.is_empty():
		for card_view: CardView in _card_views.values():
			card_view.visible = false
		visible = false
		return
	visible = true
	var display_width := float(display_data.get_display_width())
	_refresh_equipment_indicator(data)
	refresh_celestial_indicators(data)
	_refresh_pattern_label(data, display_width)
	battle_status_label.position = Vector2(
		floorf((display_width - BATTLE_STATUS_LABEL_SIZE.x) * 0.5),
		BATTLE_STATUS_LABEL_TOP
	)
	battle_action_label.position = Vector2(
		floorf((display_width - BATTLE_ACTION_LABEL_SIZE.x) * 0.5),
		BATTLE_ACTION_LABEL_TOP
	)
	var visible_slots_override: Variant = (
		_battle_active_rune_slots
		if not is_preview() and _battle_pattern_result != null
		else null
	)
	var highlighted_runes_by_card := _get_highlighted_runes_by_card(
		data,
		_displayed_pattern_result,
		visible_slots_override
	)
	custom_minimum_size = Vector2(display_width, CARD_SIZE.y)
	size = custom_minimum_size
	card_visual_layer.custom_minimum_size = custom_minimum_size
	card_visual_layer.pivot_offset = custom_minimum_size * 0.5
	stack_feedback_layer.custom_minimum_size = custom_minimum_size
	stack_feedback_layer.size = custom_minimum_size
	stack_feedback_layer.pivot_offset = custom_minimum_size * 0.5
	target_priority_badge.custom_minimum_size = TARGET_PRIORITY_BADGE_SIZE
	target_priority_badge.size = TARGET_PRIORITY_BADGE_SIZE
	target_priority_badge.position = Vector2(
		floorf(display_width - TARGET_PRIORITY_BADGE_SIZE.x - TARGET_PRIORITY_BADGE_INSET),
		TARGET_PRIORITY_BADGE_TOP
	)
	squad_lift_layer.custom_minimum_size = custom_minimum_size
	_apply_squad_lift_position()
	if is_instance_valid(_squad_shadow):
		_squad_shadow.size = custom_minimum_size
		_squad_shadow.custom_minimum_size = custom_minimum_size

	var x_positions := display_data.get_card_x_positions()
	for horizontal_index: int in display_data.horizontal_cards.size():
		var card_data := display_data.horizontal_cards[horizontal_index]
		var card_view := get_card_view(card_data)
		card_view.visible = true
		card_view.set_layout_position(
			Vector2(x_positions[horizontal_index], 0.0)
		)
		if card_view.card_data != card_data:
			card_view.set_card_data(card_data)
		if not created_cards.has(card_data):
			card_view.set_owned_card(display_data.get_owned_card(card_data))
		card_view.set_battle_target_weight_display_enabled(_show_target_priority)
		card_view.set_squad_attribute_preview_from_squad(display_data)
		card_view.set_rune_pattern_highlights(
			_get_card_highlight_indices(highlighted_runes_by_card, card_data),
			is_preview(),
			_get_card_preview_alpha(card_data) < 1.0
		)
		card_view.set_attribute_source_state(
			card_data == display_data.get_action_source(),
			card_data == display_data.get_vitals_source(),
			INACTIVE_ATTRIBUTE_ALPHA
		)
		card_view.configure_drag_source(_drag_enabled and not _is_service_ghost(card_data), &"board", _source_row, self)
		card_view.modulate.a = _get_card_preview_alpha(card_data)
		card_view.mouse_filter = (
			Control.MOUSE_FILTER_IGNORE
			if is_preview() or _is_service_ghost(card_data)
			else Control.MOUSE_FILTER_STOP
		)

	for layer_index: int in display_data.layer_cards.size():
		var layer_card := display_data.layer_cards[layer_index]
		var layer_view := get_card_view(layer_card)
		if layer_view != null:
			# 每张卡内部还有卡框、名字、属性等 0～20 的相对层级。
			# 整卡之间拉开固定大间隔，才能保证下层卡的任何子节点都不会穿过上层卡。
			layer_view.set_resting_z_index(
				(display_data.layer_cards.size() - layer_index)
				* CardView.CARD_LAYER_Z_STEP
			)
	# Control 的鼠标命中在重叠时还会参考兄弟节点顺序。
	# 将下层到上层依次排列，保证玩家点到哪张可见卡，就选中视觉上的最上层卡。
	var draw_child_index: int = 0
	for layer_index: int in range(display_data.layer_cards.size() - 1, -1, -1):
		var ordered_view := get_card_view(display_data.layer_cards[layer_index])
		if ordered_view != null:
			card_visual_layer.move_child(ordered_view, draw_child_index)
			draw_child_index += 1
	if _stack_target_feedback_strength > 0.0:
		_ensure_stack_target_snapshots()
	_apply_battle_result_visual_state(display_width)
	_refresh_target_priority_badge()


func get_equipment_indicator(item: OwnedCard = null) -> Control:
	var data := get_display_data()
	if item == null and data != null:
		item = data.get_equipped_item() if data.get_equipped_item() != null else data.get_helmet()
	return _equipment_indicators.get(item.instance_id) as Control if item != null else null


func _refresh_equipment_indicator(data: SquadData) -> void:
	var retained := {}
	if data != null and not (_drag_hidden_card != null and data.get_card_count() == 1):
		for item: OwnedCard in data.get_equipped_items():
			retained[item.instance_id] = true
			var indicator := _equipment_indicators.get(item.instance_id) as Control
			if not is_instance_valid(indicator):
				indicator = EQUIPMENT_INDICATOR_SCRIPT.new() as Control
				indicator.name = "HelmetIndicator" if SquadData.is_helmet(item) else "EquipmentIndicator"
				indicator.connect("inspection_requested", _on_card_inspection_requested)
				indicator.connect("click_carry_requested", _on_card_click_carry_requested)
				card_visual_layer.add_child(indicator)
				_equipment_indicators[item.instance_id] = indicator
			indicator.set_meta("rest_position", data.get_equipment_indicator_position(item) - EQUIPMENT_INDICATOR_SIZE * 0.5)
			indicator.modulate.a = CardView.COLLECTION_DRAG_GHOST_ALPHA if _service_ghost_ids.has(item.instance_id) or has_service_ghosts() and data.get_card_count() == 1 else PREVIEW_ALPHA if is_preview() else 1.0
			indicator.call("configure", item, _source_row, self, _drag_enabled and not is_preview() and not has_service_ghosts())
			indicator.visible = true
	for id: StringName in _equipment_indicators.keys():
		if retained.has(id): continue
		_equipment_indicators[id].queue_free()
		_equipment_indicators.erase(id)
	_sync_equipment_indicator_hover_offset()


func _clear_equipment_indicator() -> void:
	for indicator: Control in _equipment_indicators.values():
		indicator.queue_free()
	_equipment_indicators.clear()


func _sync_equipment_indicator_hover_offset() -> void:
	var follows_hover_lift := _hovered_card != null and (_active_drag_kind == &"card" or _squad_feedback_active)
	var lift := Vector2(0.0, CARD_LIFT_OFFSET if follows_hover_lift else 0.0)
	for indicator: Control in _equipment_indicators.values():
		indicator.position = (indicator.get_meta("rest_position", Vector2.ZERO) as Vector2) - lift
	for view: CelestialIndicatorView in _celestial_views.values():
		view.position = (view.get_meta("rest_position", Vector2.ZERO) as Vector2) - lift


func refresh_celestial_indicators(data: SquadData) -> void:
	if _celestial_views.is_empty() and (data == null or data.indicator_attachments.is_empty()): return
	var retained: Dictionary = {}
	if data != null and not (_drag_hidden_card != null and data.get_card_count() == 1):
		for attachment: Dictionary in data.indicator_attachments:
			var item := attachment["indicator"] as CelestialIndicator
			retained[item.instance_id] = true
			var view := _celestial_views.get(item.instance_id) as CelestialIndicatorView
			if not is_instance_valid(view):
				view = CelestialIndicatorView.new()
				view.indicator_data = item
				view.source_slot = self
				card_visual_layer.add_child(view)
				view.click_carry_requested.connect(_on_card_click_carry_requested)
				_celestial_views[item.instance_id] = view
			view.drag_enabled = _drag_enabled and not is_preview() and not has_service_ghosts()
			view.source_row = _source_row
			var point: Vector2 = attachment["position"] + data._get_effect_source_horizontal_offset()
			view.set_meta("rest_position", point - view.size * 0.5)
			view.modulate.a = CardView.COLLECTION_DRAG_GHOST_ALPHA if has_service_ghosts() and data.get_card_count() == 1 else PREVIEW_ALPHA if is_preview() else 1.0
	for key: Variant in _celestial_views.keys():
		if not retained.has(key):
			(_celestial_views[key] as Control).visible = false
			(_celestial_views[key] as Control).queue_free()
			_celestial_views.erase(key)
	_sync_equipment_indicator_hover_offset()


func get_celestial_indicator(instance_id: StringName) -> CelestialIndicatorView:
	return _celestial_views.get(instance_id) as CelestialIndicatorView


func _apply_battle_result_visual_state(display_width: float) -> void:
	card_visual_layer.modulate = BATTLE_RESULT_CARD_MODULATE if _battle_result_active else Color.WHITE
	if not _battle_result_active:
		if is_instance_valid(_battle_result_overlay):
			_battle_result_overlay.visible = false
		return
	pattern_label.visible = false
	battle_status_label.visible = false
	battle_action_label.visible = false
	_ensure_battle_result_overlay()
	_refresh_battle_result_overlay(display_width)


func _ensure_battle_result_overlay() -> void:
	if is_instance_valid(_battle_result_overlay):
		return
	_battle_result_overlay = Control.new()
	_battle_result_overlay.name = "BattleResultStatistics"
	_battle_result_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_battle_result_overlay.z_index = BATTLE_RESULT_OVERLAY_Z_INDEX
	stack_feedback_layer.add_child(_battle_result_overlay)

	_battle_result_rows = VBoxContainer.new()
	_battle_result_rows.name = "StatisticsRows"
	_battle_result_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_battle_result_rows.add_theme_constant_override("separation", 1)
	_battle_result_overlay.add_child(_battle_result_rows)

	_battle_result_death_icon = TextureRect.new()
	_battle_result_death_icon.name = "DeathMark"
	_battle_result_death_icon.texture = BATTLE_RESULT_DEATH_TEXTURE
	_battle_result_death_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_battle_result_death_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_battle_result_death_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_battle_result_death_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_battle_result_overlay.add_child(_battle_result_death_icon)


func _refresh_battle_result_overlay(display_width: float) -> void:
	_battle_result_overlay.visible = not _battle_result_statistics_suppressed
	_battle_result_overlay.size = Vector2(display_width, CARD_SIZE.y)
	for child: Node in _battle_result_rows.get_children():
		_battle_result_rows.remove_child(child)
		child.queue_free()
	var entries := _get_visible_battle_result_entries()
	for entry: Dictionary in entries:
		_battle_result_rows.add_child(_make_battle_result_row(entry))
	var content_height := float(entries.size()) * BATTLE_RESULT_ROW_HEIGHT + float(maxi(entries.size() - 1, 0))
	_battle_result_rows.custom_minimum_size = Vector2(BATTLE_RESULT_CONTENT_WIDTH, content_height)
	_battle_result_rows.size = Vector2(BATTLE_RESULT_CONTENT_WIDTH, content_height)
	_battle_result_rows.position = Vector2(
		floorf((display_width - BATTLE_RESULT_CONTENT_WIDTH) * 0.5),
		floorf((CARD_SIZE.y - content_height) * 0.5)
	)
	_battle_result_death_icon.visible = _battle_result_defeated
	_battle_result_death_icon.size = BATTLE_RESULT_DEATH_SIZE
	_battle_result_death_icon.position = Vector2(
		display_width - BATTLE_RESULT_DEATH_SIZE.x - 3.0,
		3.0
	)


func _get_visible_battle_result_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var damage_dealt := float(_battle_result_statistics.get("damage_dealt", 0.0))
	var damage_by_action := (
		_battle_result_statistics.get("damage_dealt_by_action", {}) as Dictionary
	)
	var damage_taken := float(_battle_result_statistics.get("damage_taken", 0.0))
	var healing_done := float(_battle_result_statistics.get("healing_done", 0.0))
	var armor_granted := float(_battle_result_statistics.get("armor_granted", 0.0))
	for action_type: int in [
		CardData.ActionType.MELEE,
		CardData.ActionType.RANGED,
		CardData.ActionType.MAGIC,
	]:
		var action_damage := float(damage_by_action.get(action_type, 0.0))
		if action_damage <= 0.000001:
			continue
		entries.append({
			"kind": StringName("damage_dealt_%d" % action_type),
			"texture": BATTLE_RESULT_ACTION_TEXTURES[action_type],
			"value": action_damage,
		})
	var poison_damage := float(damage_by_action.get(&"poison", 0.0))
	if poison_damage > 0.000001:
		entries.append({"kind": &"poison_damage", "texture": StatusIndicatorStyle.get_texture(CardSlotLayout.Kind.WOUND, &"中毒Ⅰ"), "value": poison_damage})
	# 兼容尚未带分项字段的旧统计数据；新战斗只走上面的逐行动类型记录。
	if damage_by_action.is_empty() and damage_dealt > 0.000001:
		var damage_texture_index := clampi(int(_battle_result_action_type), 0, 2)
		entries.append({
			"kind": &"damage_dealt",
			"texture": BATTLE_RESULT_ACTION_TEXTURES[damage_texture_index],
			"value": damage_dealt,
		})
	if damage_taken > 0.000001:
		entries.append({"kind": &"damage_taken", "texture": BATTLE_RESULT_HEALTH_TEXTURE, "value": damage_taken})
	if healing_done > 0.000001:
		entries.append({"kind": &"healing_done", "texture": BATTLE_RESULT_HEAL_TEXTURE, "value": healing_done})
	if armor_granted > 0.000001:
		entries.append({"kind": &"armor_granted", "texture": BATTLE_RESULT_ARMOR_TEXTURE, "value": armor_granted})
	if entries.is_empty():
		var fallback_kind: StringName = &"damage_dealt"
		var fallback_texture: Texture2D = BATTLE_RESULT_ACTION_TEXTURES[clampi(int(_battle_result_action_type), 0, 2)]
		if _battle_result_action_type == CardData.ActionType.HEAL:
			fallback_kind = &"healing_done"
			fallback_texture = BATTLE_RESULT_HEAL_TEXTURE
		elif _battle_result_action_type == CardData.ActionType.DEFENSE:
			fallback_kind = &"armor_granted"
			fallback_texture = BATTLE_RESULT_ARMOR_TEXTURE
		entries.append({"kind": fallback_kind, "texture": fallback_texture, "value": 0.0})
	return entries


func _make_battle_result_row(entry: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = String(entry["kind"]).to_pascal_case()
	row.custom_minimum_size = Vector2(BATTLE_RESULT_CONTENT_WIDTH, BATTLE_RESULT_ROW_HEIGHT)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 4)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.set_meta("stat_kind", entry["kind"])

	var icon := TextureRect.new()
	icon.texture = entry["texture"] as Texture2D
	icon.custom_minimum_size = icon.texture.get_size()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)

	var value_display := RuneNumberDisplay.new()
	value_display.name = "Value"
	value_display.number_style = RuneNumberDisplay.NumberStyle.LARGE
	value_display.text = str(roundi(float(entry["value"])))
	value_display.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(value_display)
	return row


func _refresh_pattern_label(data: SquadData, display_width: float) -> void:
	_displayed_pattern_result = (
		_battle_pattern_result
		if not is_preview() and _battle_pattern_result != null
		else data.get_rune_pattern_result()
	)
	pattern_label.text = (
		"预览·%s" % _displayed_pattern_result.get_pattern_name()
		if is_preview()
		else _displayed_pattern_result.get_pattern_name()
	)
	pattern_label.modulate = (
		PREVIEW_PATTERN_COLOR if is_preview() else REAL_PATTERN_COLOR
	)
	pattern_label.custom_minimum_size = PATTERN_LABEL_SIZE
	pattern_label.size = PATTERN_LABEL_SIZE
	pattern_label.position = Vector2(
		floorf((display_width - PATTERN_LABEL_SIZE.x) * 0.5),
		PATTERN_LABEL_TOP
	)
	pattern_label.visible = not _inspection_pattern_suppressed and not _battle_result_active


func set_inspection_pattern_suppressed(suppressed: bool) -> void:
	_inspection_pattern_suppressed = suppressed
	if is_instance_valid(pattern_label):
		pattern_label.visible = not suppressed and not _battle_result_active


func _get_highlighted_runes_by_card(
	data: SquadData,
	result: RunePatternResult,
	visible_slots_override: Variant = null
) -> Dictionary:
	var highlighted_by_card: Dictionary = {}
	if data == null or result == null:
		return highlighted_by_card
	var visible_slots: Array = (
		visible_slots_override
		if visible_slots_override is Array
		else data.get_visible_rune_slots()
	)
	for visible_index: int in result.participating_indices:
		if visible_index < 0 or visible_index >= visible_slots.size():
			continue
		var slot := visible_slots[visible_index] as Dictionary
		var card := slot["card"] as CardData
		if not highlighted_by_card.has(card):
			highlighted_by_card[card] = []
		var card_indices := highlighted_by_card[card] as Array
		card_indices.append(int(slot["rune_index"]))
	return highlighted_by_card


func _get_card_highlight_indices(
	highlighted_by_card: Dictionary, card_data: CardData
) -> Array[int]:
	var indices: Array[int] = []
	indices.assign(highlighted_by_card.get(card_data, []))
	return indices


func _sync_card_views(data: SquadData) -> Array[CardData]:
	var created_cards: Array[CardData] = []
	# 与阶段 4 的固定 CardView 一样：已有卡牌复用原节点，只对真正
	# 加入/离开小队的卡做创建和释放，避免刷新中断鼠标与拖拽状态。
	for stored_card: CardData in _card_views.keys():
		if data.horizontal_cards.has(stored_card):
			continue
		var departing_view := get_card_view(stored_card)
		_card_views.erase(stored_card)
		if departing_view != null:
			card_visual_layer.remove_child(departing_view)
			departing_view.queue_free()

	for card_data: CardData in data.horizontal_cards:
		if get_card_view(card_data) != null:
			continue
		var card_view := CARD_VIEW_SCENE.instantiate() as CardView
		var horizontal_index := data.horizontal_cards.find(card_data)
		var x_positions := data.get_card_x_positions()
		card_view.position = Vector2(x_positions[horizontal_index], 0.0)
		card_view.set_card_data(card_data)
		card_view.set_owned_card(data.get_owned_card(card_data))
		card_view.card_clicked.connect(_on_card_clicked.bind(card_data))
		card_view.inspection_requested.connect(_on_card_inspection_requested)
		card_view.click_carry_requested.connect(_on_card_click_carry_requested)
		card_view.mouse_entered.connect(_on_card_mouse_entered.bind(card_data))
		card_view.mouse_exited.connect(_on_card_mouse_exited.bind(card_data))
		card_view.configure_drag_source(
			_drag_enabled,
			&"board",
			_source_row,
			self
		)
		card_view.modulate.a = _get_card_preview_alpha(card_data)
		card_view.mouse_filter = (
			Control.MOUSE_FILTER_IGNORE
			if is_preview()
			else Control.MOUSE_FILTER_STOP
		)
		card_visual_layer.add_child(card_view)
		_card_views[card_data] = card_view
		created_cards.append(card_data)

	for stored_view: CardView in _card_views.values():
		stored_view.visible = false
	return created_cards


func _clear_card_views() -> void:
	for card_view: CardView in _card_views.values():
		card_visual_layer.remove_child(card_view)
		card_view.queue_free()
	_card_views.clear()


# --- 目标颤动快照：仅用于反馈，绝不参与真实卡牌边界判定 ---
func _ensure_stack_target_snapshots() -> void:
	if has_stack_target_snapshots() or not is_node_ready():
		return
	var data := get_current_visual_squad_data()
	if data == null or not data.is_valid():
		return
	var snapshot_result := (
		_displayed_pattern_result
		if _displayed_pattern_result != null
		else data.get_rune_pattern_result()
	)
	var snapshot_slots_override: Variant = (
		_battle_active_rune_slots
		if not is_preview() and _battle_pattern_result != null
		else null
	)
	var highlighted_runes_by_card := _get_highlighted_runes_by_card(
		data,
		snapshot_result,
		snapshot_slots_override
	)

	_stack_target_snapshot_layer = Control.new()
	_stack_target_snapshot_layer.name = "StackTargetSnapshotLayer"
	_stack_target_snapshot_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stack_target_snapshot_layer.custom_minimum_size = custom_minimum_size
	_stack_target_snapshot_layer.size = custom_minimum_size
	squad_lift_layer.add_child(_stack_target_snapshot_layer)

	var x_positions := data.get_card_x_positions()
	for horizontal_index: int in data.horizontal_cards.size():
		var card_data := data.horizontal_cards[horizontal_index]
		var snapshot_card := CARD_VIEW_SCENE.instantiate() as CardView
		var live_card := get_card_view(card_data)
		snapshot_card.set_card_data(card_data)
		snapshot_card.set_owned_card(data.get_owned_card(card_data))
		if live_card != null:
			snapshot_card.copy_runtime_display_state_from(live_card)
		snapshot_card.set_rune_pattern_highlights(
			_get_card_highlight_indices(highlighted_runes_by_card, card_data),
			is_preview(),
			_get_card_preview_alpha(card_data) < 1.0
		)

		var snapshot := CARD_SNAPSHOT_VISUAL_SCRIPT.new() as CardSnapshotVisual
		snapshot.name = "CardSnapshot_%d" % horizontal_index
		# 先让快照容器进入场景树，随后 configure() 加入的 SubViewport 与
		# CardView 才会立即完成 _ready()，可以安全设置属性来源透明度。
		_stack_target_snapshot_layer.add_child(snapshot)
		# 目标进入反馈范围时会从实时节点切换为快照。项目默认开启像素平滑，
		# 堆叠反馈与活动拖动卡统一沿用 CardSnapshotVisual 的线性采样。
		snapshot.configure(snapshot_card, CARD_SIZE)
		# configure() 会把 CardView 加入快照 SubViewport，使它完成 _ready()；
		# 属性节点此时才存在，因此来源透明度必须在这一步之后设置。
		snapshot_card.set_attribute_source_state(
			card_data == data.get_action_source(),
			card_data == data.get_vitals_source(),
			INACTIVE_ATTRIBUTE_ALPHA
		)
		snapshot_card.modulate.a = _get_card_preview_alpha(card_data)
		# 快照纹理包含左上越界图标的留白；减去留白后，裸卡左上角仍然
		# 精确落在原卡牌的水平位置，不会改变 30px / 60px 堆叠布局。
		snapshot.position = Vector2(
			x_positions[horizontal_index],
			0.0
		) - snapshot.get_card_origin_in_texture()

	for layer_index: int in data.layer_cards.size():
		var horizontal_index := data.horizontal_cards.find(
			data.layer_cards[layer_index]
		)
		if horizontal_index < 0:
			continue
		var snapshot := _stack_target_snapshot_layer.get_node(
			"CardSnapshot_%d" % horizontal_index
		) as CardSnapshotVisual
		snapshot.z_index = (
			(data.layer_cards.size() - layer_index)
			* CardView.CARD_LAYER_Z_STEP
		)
	# 目标小队开始晃动时会隐藏真实 CardVisualLayer，改由快照绘制。
	# 装备指示物也必须进入同一快照层，否则视觉上会在切换瞬间消失。
	for equipped_item: OwnedCard in data.get_equipped_items():
		var indicator_snapshot := EquipmentIndicatorStyleScript.create_visual(
			equipped_item.card_data
		)
		indicator_snapshot.name = "EquipmentIndicatorSnapshot"
		indicator_snapshot.position = (
			data.get_equipment_indicator_position(equipped_item)
			- EQUIPMENT_INDICATOR_SIZE * 0.5
		)
		indicator_snapshot.modulate.a = PREVIEW_ALPHA if is_preview() else 1.0
		_stack_target_snapshot_layer.add_child(indicator_snapshot)
	for attachment: Dictionary in data.indicator_attachments:
		var token_snapshot := CelestialIndicatorStyle.create_visual(attachment["indicator"])
		token_snapshot.position = (attachment["position"] as Vector2) + data._get_effect_source_horizontal_offset() - token_snapshot.size * 0.5
		token_snapshot.modulate.a = PREVIEW_ALPHA if is_preview() else 1.0
		_stack_target_snapshot_layer.add_child(token_snapshot)
	card_visual_layer.visible = false


func _remove_stack_target_snapshots() -> void:
	if is_instance_valid(_stack_target_snapshot_layer):
		_stack_target_snapshot_layer.visible = false
		_stack_target_snapshot_layer.queue_free()
	_stack_target_snapshot_layer = null
	if is_instance_valid(card_visual_layer):
		card_visual_layer.visible = true


# --- 随从/整队悬停模式与整体抬起反馈 ---
func _create_mode_timer() -> void:
	_mode_timer = Timer.new()
	_mode_timer.name = "ModeSwitchTimer"
	_mode_timer.one_shot = true
	_mode_timer.wait_time = MODE_SWITCH_HOVER_SECONDS
	_mode_timer.timeout.connect(_on_mode_switch_timeout)
	add_child(_mode_timer)


func _create_squad_shadow() -> void:
	_squad_shadow = Panel.new()
	_squad_shadow.material = preload("res://shaders/pixel_shadow.tres")
	_squad_shadow.name = "SquadInteractionShadow"
	_squad_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_squad_shadow.show_behind_parent = true
	_squad_shadow.z_index = -20
	_squad_shadow.position = SQUAD_SHADOW_OFFSET
	_squad_shadow.visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = SQUAD_SHADOW_COLOR
	style.corner_radius_top_left = 3
	style.corner_radius_top_right = 3
	style.corner_radius_bottom_left = 3
	style.corner_radius_bottom_right = 3
	_squad_shadow.add_theme_stylebox_override("panel", style)
	card_visual_layer.add_child(_squad_shadow)
	card_visual_layer.move_child(_squad_shadow, 0)


func _on_card_clicked(_ignored: CardData, clicked_card: CardData) -> void:
	_last_clicked_card = clicked_card
	squad_clicked.emit(self, clicked_card)


func _on_card_inspection_requested(
	card_view: CardView,
	card_data: CardData,
	owned_card: OwnedCard
) -> void:
	if is_preview():
		return
	card_inspection_requested.emit(card_view, card_data, owned_card)


func _on_card_click_carry_requested(data: Dictionary, pointer_global_position: Vector2) -> void:
	click_carry_requested.emit(data, pointer_global_position)


func _on_card_mouse_entered(card_data: CardData) -> void:
	if not _drag_enabled or is_preview():
		return
	_hovered_card = card_data
	_apply_immediate_hover_subject()
	if _is_single_card_squad():
		_mode_timer.stop()
	else:
		_mode_timer.start(MODE_SWITCH_HOVER_SECONDS)


func _on_card_mouse_exited(card_data: CardData) -> void:
	if _hovered_card != card_data or not _locked_drag_kind.is_empty():
		return
	reset_hover_feedback()


func _apply_immediate_hover_subject() -> void:
	_set_squad_feedback(false)
	_active_drag_kind = _get_immediate_drag_kind()
	if _active_drag_kind == &"card":
		var hovered_view := get_card_view(_hovered_card)
		if hovered_view != null:
			hovered_view.set_external_lift(CARD_LIFT_OFFSET)
	else:
		_clear_member_pointer_hover_feedback()
		_set_squad_feedback(true)
	_sync_equipment_indicator_hover_offset()


func _on_mode_switch_timeout() -> void:
	if _hovered_card == null or not _locked_drag_kind.is_empty():
		return
	# 单卡小队没有“整体抽取多张卡”的含义，始终保持单卡操作。
	if _is_single_card_squad():
		_apply_immediate_hover_subject()
		return
	if _prefer_minion:
		_active_drag_kind = &"squad"
		_clear_member_pointer_hover_feedback()
		_set_squad_feedback(true)
	else:
		_set_squad_feedback(false)
		_active_drag_kind = &"card"
		var hovered_view := get_card_view(_hovered_card)
		if hovered_view != null:
			hovered_view.show_pointer_hover_feedback()
			hovered_view.set_external_lift(CARD_LIFT_OFFSET)
	_sync_equipment_indicator_hover_offset()


func _clear_member_pointer_hover_feedback() -> void:
	for card_view: CardView in get_card_views():
		card_view.clear_pointer_hover_feedback(card_view.card_data == _hovered_card)


func _get_immediate_drag_kind() -> StringName:
	if _is_single_card_squad():
		return &"card"
	return &"card" if _prefer_minion else &"squad"


func _get_lockable_drag_kind() -> StringName:
	return &"card" if _is_single_card_squad() or has_service_ghosts() else _active_drag_kind


func _is_single_card_squad() -> bool:
	return squad_data != null and squad_data.get_card_count() == 1


func _set_squad_feedback(value: bool) -> void:
	_squad_feedback_active = value
	if is_instance_valid(_squad_shadow):
		_squad_shadow.visible = value
	_apply_squad_lift_position()
	if not value:
		if _shake_tween != null and _shake_tween.is_valid():
			_shake_tween.kill()
		rotation_degrees = 0.0
		return
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	rotation_degrees = 0.0
	_shake_tween = create_tween()
	_shake_tween.set_trans(Tween.TRANS_SINE)
	_shake_tween.tween_property(self, "rotation_degrees", -SQUAD_SHAKE_ANGLE, SQUAD_SHAKE_DURATION * 0.3)
	_shake_tween.tween_property(self, "rotation_degrees", SQUAD_SHAKE_ANGLE, SQUAD_SHAKE_DURATION * 0.35)
	_shake_tween.tween_property(self, "rotation_degrees", 0.0, SQUAD_SHAKE_DURATION * 0.35)


func _apply_squad_lift_position() -> void:
	if not is_instance_valid(squad_lift_layer):
		return
	# 命中节点本身记录抽出距离，整队反馈也复用同一套稳定命中逻辑。
	# 布局刷新只重置空闲的轴，保留正在播放的受击横抖和行动抬升。
	if not is_instance_valid(_battle_hit_tween) or not _battle_hit_tween.is_running():
		squad_lift_layer.position.x = 0.0
	if not is_instance_valid(_battle_action_lift_tween) or not _battle_action_lift_tween.is_running():
		squad_lift_layer.position.y = 0.0
	var lift := SQUAD_LIFT_OFFSET if _squad_feedback_active else 0.0
	for card_view: CardView in get_card_views():
		card_view.set_external_lift(lift)
	_sync_equipment_indicator_hover_offset()
