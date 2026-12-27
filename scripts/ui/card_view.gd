@tool
class_name CardView
extends Panel

## 单张卡牌的像素级显示与输入组件。
##
## CardData 是内容来源；本脚本负责把它渲染为固定 99×136 卡面，并生成统一拖拽数据。
## 小队内的水平位置、层级和牌型不在这里判断，而由 SquadView / SquadData 决定。
## `@tool` 让美术调节场景在编辑器中也能实时看到导出参数的效果。

signal card_clicked(card_data: CardData)
signal click_carry_requested(data: Dictionary, pointer_global_position: Vector2)
signal inspection_requested(card_view: CardView, card_data: CardData, owned_card: OwnedCard)
signal collection_return_requested(
	card_view: CardView,
	return_global_position: Vector2
)

const CrtProjection = preload("res://scripts/ui/crt_projection.gd")
const OwnedCard = preload("res://scripts/data/owned_card.gd")
const EventPotionRules = preload("res://scripts/data/event_potion_rules.gd")
const Appearance = preload("res://scripts/data/card_appearance.gd")
const APPEARANCE_SURFACE_SHADER = preload("res://shaders/card_preview_3d.gdshader")
const CardSlotLayout = preload("res://scripts/data/card_slot_layout.gd")
const StatusSlotLayerScript = preload("res://scripts/ui/status_slot_layer.gd")
const LineupMarkers = preload("res://scripts/data/lineup_markers.gd")
const StatusIndicatorStyle = preload("res://scripts/ui/status_indicator_style.gd")
const RuneCoverShatter = preload("res://scripts/ui/rune_cover_shatter.gd")
const RuneScrapeLight = preload("res://scripts/ui/rune_scrape_light.gd")
const RareRuneStyle = preload("res://scripts/ui/rare_rune_style.gd")
const RuneRevealCoverStyleScript = preload("res://scripts/ui/rune_reveal_cover_style.gd")
const EquipmentIndicatorStyleScript = preload(
	"res://scripts/ui/equipment_indicator_style.gd"
)
const SpellPreparationIconStyle = preload("res://scripts/ui/spell_preparation_icon_style.gd")
const RUNE_FIRE_TEXTURE: Texture2D = preload("res://assets/runes/rune_fire.png")
const RUNE_WATER_TEXTURE: Texture2D = preload("res://assets/runes/rune_water.png")
const RUNE_WOOD_TEXTURE: Texture2D = preload("res://assets/runes/rune_wood.png")
const RUNE_LIGHT_TEXTURE: Texture2D = preload("res://assets/runes/rune_light.png")
const RUNE_DARK_TEXTURE: Texture2D = preload("res://assets/runes/rune_dark.png")
const BattleRules = preload("res://scripts/battle/battle_rules.gd")
const RUNE_ACTIVE_FLOW_SHEET: Texture2D = preload(
	"res://assets/runes/rune_active_flow_sheet.png"
)
const OVERFRAME_RUNE_IDLE_SHEET: Texture2D = preload("res://assets/runes/overframe/idle.png")
const OVERFRAME_RUNE_FRAMES: Array[Texture2D] = [
	preload("res://assets/runes/overframe/frame_01.png"),
	preload("res://assets/runes/overframe/frame_02.png"),
	preload("res://assets/runes/overframe/frame_03.png"),
	preload("res://assets/runes/overframe/frame_04.png"),
	preload("res://assets/runes/overframe/frame_05.png"),
	preload("res://assets/runes/overframe/frame_06.png"),
	preload("res://assets/runes/overframe/frame_07.png"),
	preload("res://assets/runes/overframe/frame_08.png"),
	preload("res://assets/runes/overframe/frame_09.png"),
	preload("res://assets/runes/overframe/frame_10.png"),
	preload("res://assets/runes/overframe/frame_11.png"),
	preload("res://assets/runes/overframe/frame_12.png"),
	preload("res://assets/runes/overframe/frame_13.png"),
	preload("res://assets/runes/overframe/frame_14.png"),
]
const ACTION_MELEE_TEXTURE: Texture2D = preload("res://assets/actions/action_melee.png")
const ACTION_RANGED_TEXTURE: Texture2D = preload("res://assets/actions/action_ranged.png")
const ACTION_MAGIC_TEXTURE: Texture2D = preload("res://assets/actions/action_magic.png")
const ACTION_HEAL_TEXTURE: Texture2D = preload("res://assets/actions/action_heal.png")
const ACTION_DEFENSE_TEXTURE: Texture2D = preload("res://assets/actions/action_defense.png")
const HEALTH_TEXTURE: Texture2D = preload("res://assets/stats/health.png")
const SPELL_DURABILITY_TEXTURE: Texture2D = preload("res://assets/stats/spell_durability.png")
const NON_MINION_FRAME_ATLAS: Texture2D = preload("res://assets/card_frames/non_minion_frame_rarity_sheet.png")
const NON_MINION_FRAME_X := [0, 125, 250, 373, 494] # I～V 级外框各自在图集上的原生起点
const NON_MINION_FRAME_SIZE := Vector2i(99, 136) # 每个品级外框切片的原生尺寸
const NON_MINION_ART_BOTTOM := 125.0 # 新外框透明内窗底边，立绘可显示到第124行
const NON_MINION_IDENTITY_BOTTOM_INSET := 2.0 # 三类卡牌的种类图标距裸卡底边
const OVERFRAME_TEXTURE: Texture2D = preload("res://assets/card_frames/card_frame_overframe.png")
const OVERFRAME_OUTLINE_SOURCE: Texture2D = preload("res://assets/card_frames/card_frame_i.png")
const OVERFRAME_FRAME_INSET := Vector2.ONE # 97×134 的细框在 99×136 裸卡中各留 1px
const OVERFRAME_FRAME_ALPHA := 0.46 # 纯白硬光外框的混合不透明度
static var _non_minion_frames: Dictionary[int, Texture2D] = {}
static var _overframe_outline_texture: ImageTexture
const ARMOR_TEXTURE: Texture2D = preload("res://assets/stats/armor.png")
const COOLDOWN_HOURGLASS_TEXTURE: Texture2D = preload(
	"res://assets/stats/cooldown_hourglass.png"
)
const ZEAL_TEXTURE: Texture2D = preload("res://assets/stats/zeal.png")
const ResourceIndicatorStyle = preload("res://scripts/ui/resource_indicator_style.gd")
const TEMPORARY_EQUIPMENT_TINT := Color(0.66, 0.81, 1.0) # 只在临时装备的完整卡面上标示浅蓝色
const EQUIPMENT_ZEAL_POSITION := Vector2(-2, 20) # 装备热诚图标在裸卡上的左上角
const EQUIPMENT_ZEAL_VALUE_POSITION := EQUIPMENT_ZEAL_POSITION + Vector2(-1, 3) # 装备热诚数字随图标移动，保留两者间距
const EQUIPMENT_HEALTH_POSITION := Vector2(84, 110) # 装备生命图标在裸卡上的左上角
const EQUIPMENT_ARMOR_POSITION := Vector2(87, 93) # 装备护甲图标在裸卡上的左上角
const SPELL_DURABILITY_POSITION := Vector2(84, 110) # 法术耐久图标在裸卡上的左上角
const ZEAL_ZERO_VALUE_OFFSET := Vector2(3, 0) # 无正负号的0向右3px，靠近热诚火焰中心
const SPELL_RARITY_BADGE_TEXTURE: Texture2D = preload(
	"res://assets/card_ui/placeholders/spell_rarity_badges.png"
)
const SPELL_TYPE_ATLAS: Texture2D = preload(
	"res://assets/card_ui/placeholders/spell_type_atlas.png"
)
const EQUIPMENT_TYPE_ATLAS: Texture2D = preload(
	"res://assets/card_ui/placeholders/equipment_type_atlas.png"
)
const EQUIPMENT_ACTION_INCREASE_TEXTURE: Texture2D = preload(
	"res://assets/card_ui/placeholders/equipment_action_increase.png"
)
const EQUIPMENT_ACTION_DECREASE_TEXTURE: Texture2D = preload(
	"res://assets/card_ui/placeholders/equipment_action_decrease.png"
)
const SPELL_RARITY_BADGE_REGIONS := [
	Rect2(0, 0, 22, 22),
	Rect2(0, 106, 22, 22),
	Rect2(0, 80, 22, 22),
	Rect2(0, 52, 22, 22),
	Rect2(0, 26, 22, 22),
] # 法术稀有度图集视觉顺序为 I、V、IV、III、II，显式映射到 I～V
const SPELL_RARITY_BADGE_POSITION := Vector2(-6, -2) # 按法术参考图相对 99×136 卡框原点对齐
const SPELL_RARITY_BADGE_SIZE := Vector2(22, 22) # 法术稀有度角标保持原生 22×22px
const RESOURCE_BADGE_POSITION := Vector2(-5, -4) # 资源袋角标放在卡牌左上角，保持原生像素对齐
const RESOURCE_BADGE_SIZE := Vector2(21, 26) # 资源袋角标保持用户素材原生21×26像素
const EQUIPMENT_ACTION_POSITION := Vector2(-7, -9) # 装备数值增减图标在裸卡上的左上角
const EQUIPMENT_ACTION_VALUE_OFFSET := Vector2(2, 0) # 装备数值随箭头移动，保留相对间距
const CONSTRUCT_IDENTITY_REGION := Rect2(0, 0, 13, 11) # 造物原PNG第14行有2个游离像素，只读取上方完整头部，不改写原图
const EQUIPMENT_ACTION_SIZE := Vector2(28, 28) # 装备增减箭头保持原生 28×28px 画布
const SPELL_TYPE_ATLAS_X := [5, 26, 46, 67, 86] # 法术类型图集视觉列为 V、IV、III、II、I
const SPELL_TYPE_ATLAS_Y := [6, 23, 37, 52, 66] # 法术类型图集行依次为强化、召唤、伤害、支援、干扰
const SPELL_TYPE_ATLAS_W := [13, 13, 13, 13, 13] # 法术类型图标的原始裁切宽度
const SPELL_TYPE_ATLAS_H := [13, 12, 11, 10, 9] # 法术类型图标的原始裁切高度
const EQUIPMENT_TYPE_ATLAS_X := [2, 22, 40, 58, 76] # 装备类型图集视觉列为 II、III、IV、V、I
const EQUIPMENT_TYPE_ATLAS_Y := [4, 20, 36, 51, 66, 81] # 装备类型图集行依次为六种装备类型
const EQUIPMENT_TYPE_ATLAS_W := [13, 13, 13, 13, 13] # 装备类型图标的原始裁切宽度
const EQUIPMENT_TYPE_ATLAS_H := [13, 13, 10, 10, 12, 10] # 装备类型图标的原始裁切高度
const DEFAULT_ART_BACKGROUND_TEXTURE: Texture2D = CardData.BACKGROUND_TEXTURES[CardData.BackgroundStyle.ORIGINAL]
const CARD_NAME_FRAME_TEXTURE: Texture2D = preload(
	"res://assets/card_ui/card_name_frame.png"
)
const TextDisplaySettings = preload("res://scripts/ui/card_text_display_settings.gd")
const EffectPopup = preload("res://scripts/ui/card_effect_popup.gd")
const LAYOUT_TWEEN_DURATION: float = 0.15 # 卡牌让位、归位和飞入目标位置的动画时长（秒）
const INTERACTION_TWEEN_DURATION: float = 0.10 # 悬停、按压时阴影移动的动画时长（秒）
const BATTLE_NUMBER_TWEEN_DURATION: float = 0.24 # 战斗数值从旧值快速起跳、减速抵达新值的时长（秒）
const HOVER_PUNCH_ANGLE: float = 5.0 # 鼠标进入实体卡左/右半边时，同方向轻晃的最大角度
const HOVER_PUNCH_DURATION: float = 0.16 # 悬停单方向轻晃并复位的总时长（秒）
const HOVER_Z_OFFSET: int = 20 # 战场卡悬停时相对所在小队层级的提升量
const COLLECTION_DRAG_GHOST_ALPHA: float = 0.32 # 收藏卡拖起后原槽虚影的透明度
const RESTING_SHADOW_OFFSET := Vector2(6.0, 7.0) # 悬停状态下阴影相对卡牌的偏移
const PRESSED_SHADOW_OFFSET := Vector2(6.0, 8.0) # 按住状态下阴影相对卡牌的偏移
const INTERACTION_SHADOW_COLOR := Color(0.0, 0.0, 0.0, 0.28) # 悬停和按压阴影的颜色及透明度
const CARD_LAYER_Z_STEP: int = 100 # 小队相邻整卡之间的层级间隔，必须大于卡牌内部所有子图层与悬停增量
const BOARD_LANDING_Z_BOOST := 480 # 入场卡越过中线时间条时的临时绘制层级增量
const VISUAL_CAPTURE_LEFT_SAFETY: float = 1.0 # 快照在行动数字最左像素外额外保留的安全边
const ACTIVE_RUNE_FRAME_COUNT: int = 14 # 流光符文精灵表包含的动画帧数
const ACTIVE_RUNE_SHEET_COLUMN_STEP: int = 30 # 精灵表相邻元素符文起点的水平距离
const ACTIVE_RUNE_FRAME_SECONDS: Array[float] = [
	0.10, 0.08, 0.10, 0.10, 0.10, 0.10, 0.10,
	0.10, 0.10, 0.10, 0.10, 0.10, 0.10, 0.10,
] # 流光 GIF 原始 14 帧的逐帧停留时长（秒）
const PREVIEW_ACTIVE_RUNE_ALPHA: float = 0.62 # 假设牌型中流光符文相对真实结果的透明度
const ACTIVE_RUNE_CYCLE_SECONDS: float = 2.0 # 一轮完整流光动画的总时长（秒）
const ACTIVE_RUNE_START_PHASE_SECONDS: float = 1.4 # 新一轮真实流光首次出现时使用的精灵表时间相位（秒）
const ACTION_VALUE_POSITIONS := {
	&"single_other": Vector2(0, 7),
	&"single_one": Vector2(1, 7),
	&"double": Vector2(-5, 7),
	&"triple": Vector2(-10, 7),
} # 行动数值按位数和数字1使用的绝对卡面坐标
const HEALTH_VALUE_POSITIONS := {
	1: [Vector2(89, 88), Vector2(90, 88)],
	2: [Vector2(84, 88), Vector2(85, 88), Vector2(86, 88)],
	3: [Vector2(79, 88), Vector2(80, 88), Vector2(81, 88), Vector2(83, 88)],
} # 生命数值按“位数 -> 数字1数量”使用的绝对卡面坐标
const ARMOR_VALUE_POSITIONS := {
	1: [Vector2(90, 74), Vector2(90, 74)],
	2: [Vector2(86, 74), Vector2(87, 74), Vector2(88, 74)],
	3: [Vector2(82, 74), Vector2(82, 74), Vector2(84, 74), Vector2(84, 74)],
} # 护甲数值按“位数 -> 数字1数量”使用的绝对卡面坐标
const COOLDOWN_VALUE_POSITION := Vector2(-3, 24) # 冷却整数、小数点和小数位组合节点的绝对卡面坐标
const INSPECTION_VALUE_SIGN := Vector2(1, 10) # 检视数值符号的卡框坐标
const INSPECTION_HEALTH_SIGN := Vector2(90, 90) # 检视生命符号的卡框坐标
const INSPECTION_ARMOR_SIGN := Vector2(91, 77) # 检视护甲符号的卡框坐标
const INSPECTION_COOLDOWN_SIGN := Vector2(2, 27) # 检视冷却符号的卡框坐标
const NO_STAT_BASELINES := Vector3i(-1, -1, -1)
const PRIORITY_HOVER_LABEL_POSITION := Vector2(66.0, 19.0) # 悬停数字放在插画右上方，不遮卡名或行动图标
const PRIORITY_HOVER_LABEL_SIZE := Vector2(28.0, 18.0) # 悬停优先级徽标的固定尺寸
const MAX_STATS_RIGHT_EDGE: float = 109.0 # 999生命在当前绝对坐标下到达的最右边界
const ATTACHMENT_PLACEMENT_POSITION := Vector2(8, -4) # 用户白色精确区域相对卡框的左上角
const ATTACHMENT_PLACEMENT_SIZE := Vector2(81, 105) # 用户白色精确区域的原生逻辑尺寸
const ATTACHMENT_PLACEMENT_MASK: Texture2D = preload(
	"res://assets/card_ui/status/source/attachment_placement_mask.png"
)
const ATTACHMENT_FAST_PATH_MAX_BLOCKED_PIXELS: int = 64 # 遮罩少量禁放像素时改查禁区，避免逐像素扫描指示物
static var _attachment_offset_cache: Dictionary = {}
static var _attachment_fast_offset_cache: Dictionary = {}
static var _attachment_blocked_mask_cache: Dictionary = {}
@export_group("Card Pixel Layout")
@export var card_size: Vector2 = Vector2(99, 136) # 裸卡的基准像素尺寸
@export var title_area_position: Vector2 = Vector2(21, 6) # 卡名区域下移1px，在13px高名称牌内上下各留2px
@export var title_area_size: Vector2 = Vector2(61, 9) # 卡名可用区域固定61×9px，不随名称牌背景加高
@export var name_frame_position: Vector2 = Vector2(0, 4) # 卡牌名字框的左上角坐标
@export var art_area_position: Vector2 = Vector2(10, 5) # 卡框内部立绘裁切窗口的左上角坐标
@export var art_area_size: Vector2 = Vector2(79, 95) # 背景和人物只允许显示在卡框内部的区域
@export var bottom_area_position: Vector2 = Vector2(1, 106) # 底部描述叠放层左上角；贴近卡框内沿并为描边保留空间
@export var bottom_area_size: Vector2 = Vector2(97, 28) # 底部描述叠放层尺寸；覆盖卡框底栏但不压住最外框
@export var rune_area_position: Vector2 = Vector2(8, 108) # 符文行继续使用原来的卡面绝对坐标，不随文字框扩宽而移动
@export var rune_area_size: Vector2 = Vector2(83, 23) # 三枚符文继续使用原来的布局尺寸
@export var health_icon_position: Vector2 = Vector2(84, 88) # 20×17生命图标在卡面上的绝对左上角坐标
@export var health_badge_size: Vector2 = Vector2(20, 17) # 新版生命图标的原生逻辑尺寸
@export var armor_icon_position: Vector2 = Vector2(87, 71) # 14×16护甲图标在卡面上的绝对左上角坐标
@export var armor_badge_size: Vector2 = Vector2(14, 16) # 新版护甲图标的原生逻辑尺寸
@export var cooldown_icon_position: Vector2 = Vector2(-1, 22) # 沙漏图标在卡面左上区域的绝对左上角坐标
@export var cooldown_icon_size: Vector2 = Vector2(12, 16) # 沙漏保持用户素材的 12×16px 原生尺寸
@export var action_top_overhang: float = 4.0 # 行动图标超出裸卡顶边缘的像素数
@export var race_center_pixel: Vector2i = Vector2i(49, 100) # 不同尺寸种族图标共用的中心像素坐标
@export var rune_slot_size: Vector2 = Vector2(23, 23) # 每个元素符文空腔的布局尺寸
@export var rune_icon_size: Vector2 = Vector2(23, 23) # 元素符文纹理的显示尺寸
@export var rune_spacing: int = 7 # 三个元素符文布局槽之间的水平间距

@export_group("Card Font Sizes")
@export var title_font_min_size: int = 5 # 名字过长时允许缩小到的最小字号
@export var stats_font_size: int = 8 # 受击权重等尚未替换为图片数字的辅助字号

@export_group("Card Effect Popup")
@export_range(0.05, 1.0, 0.05) var hover_effect_delay_seconds: float = 0.25 # 悬停多久后显示卡牌说明弹窗（秒）

@export var card_data: CardData:
	set(value):
		set_card_data(value)
	get:
		return _card_data

var _card_data: CardData
# 拖拽来源信息由收藏或 SquadView 注入，CardView 不直接修改来源容器。
var _drag_enabled: bool = false
var _drag_source_type: StringName
var _drag_source_row: Node
var _drag_source_slot: Control
var _effect_row: StringName = &"" # 检视和快照保存来源排；场上卡实时读取所属排
var _drag_source_ghosted: bool = false
var _left_button_pressed: bool = false
var _active_drag_preview_offset: Vector2 = Vector2.ZERO
var _active_drag_visual: CardDragPreview
var _active_drag_last_position := Vector2.INF
var _layout_tween: Tween
var _return_ghost: CardView
var _hover_punch_tween: Tween
var _shadow_tween: Tween
var _hover_effect_delay_tween: Tween
var _layout_resting_position: Vector2 = Vector2.ZERO
var _mouse_hovered: bool = false
var _snapshot_mode: bool = false
var _service_stickers_detached: bool = false
var _interaction_shadow: Panel
var _status_slot_layer: Control
var _new_card_dot: Control
var _new_card_dot_breath: Tween
const NEW_DOT_PERIOD := 1.8 # 收藏新卡绿点一轮呼吸的时长
const NEW_DOT_MIN_ALPHA := 0.42 # 呼吸最暗时仍能辨认标记
var _stat_pulse_tweens: Dictionary = {}
const STAT_PULSE_SCALE: float = 1.28 # 检视中数值变化时放大的倍率
const STAT_CHANGE_SECONDS: float = 0.64 # 检视数字滚动与放大缩回共同使用的总时长
const INSPECTION_STAT_SPLIT_SECONDS := 0.36 # 当前值闪白、拆开并恢复颜色的总时长
const INSPECTION_STAT_FUSE_SECONDS := 0.24 # 基础值与差额合回当前值的总时长
var _owned_card: OwnedCard
var _finish_controller: Variant
var _overframe_outline: TextureRect
var _finish_surface: ShaderMaterial
var _finish_surface_composited := false
const BOARD_FINISH_ORBIT_SECONDS: float = 14.5 # 上场闪卡的模拟鼠标绕行一周时长
const BOARD_NORMAL_ORBIT_SECONDS: float = 12.0 # 法线闪卡略快的模拟鼠标绕行一周时长
const BOARD_FINISH_RADIUS: float = 0.8 # 模拟鼠标距离卡面中心的归一化半径
const BOARD_FINISH_FOLLOW: float = 4.0 # 真实鼠标离开后回到自动光效的平滑速度
var _finish_pointer_force := Vector2.ZERO
var _finish_orbit_seconds := 0.0
var _collection_hover_surface: Control
var _collection_hover_modulate := Color.WHITE
static var _collection_hover_owner: CardView
var _emblem_drop_handler: Callable
var _external_lift: float = 0.0
var _board_landing_lift := 0.0
var _resting_z_index: int = 0
# 高亮索引描述当前牌型参与的三个槽位；流光节点本身按需创建并等待全局周期。
var _highlighted_rune_indices: Array[int] = []
var _battle_masked_rune_indices: Array[int] = [] # 仅在本场战斗隐藏的符文槽，不修改CardData
var _battle_rune_element_overrides: Dictionary = {} # 本场临时有效元素，不写回OwnedCard
var _fusion_hidden_emblem_slot := -1
var _battle_spent_emblem_slots: Array[int] = [] # 已消耗的盾牌Ⅲ实例，仅改变本场视觉
var _battle_masked_wound_slots: Array[int] = [] # 本场被随军医者等效果临时遮蔽的伤势槽，只暗淡显示
var show_new_card_marker: bool = false
var _status_slot_signature: Array = []
var _has_status_slot_signature: bool = false
var _rune_highlight_is_preview: bool = false
var _dim_preview_active_runes: bool = true
var _active_rune_icons: Dictionary = {}
var _rune_scrape_cover_icons: Dictionary = {}
var _rune_scrape_mask_textures: Dictionary = {}
var _active_rune_join_cycles: Dictionary = {}
var _active_rune_frame: int = -1
var _battle_vitals_active: bool = false
var _battle_current_health: int = 0
var _battle_current_armor: int = 0
var _battle_cooldown_active: bool = false
var _battle_remaining_cooldown: float = 0.0
var _battle_action_value_active: bool = false
var _battle_action_value: int = 0
var _battle_action_type_override: int = -1 # 战斗中的行动方式覆盖；负数显示CardData原值
var _battle_number_tweens: Dictionary = {} # 生命、护甲、冷却与行动值各自只保留一条数值动画
var _battle_number_targets: Dictionary = {} # 保存每项动画的最终目标，避免逐帧状态刷新反复重启动画
var _squad_action_preview: int = -1 # 负值表示卡面使用自身行动值，非负值显示所在小队含装备的战前结果
var _squad_health_preview: int = -1 # 负值表示卡面使用自身生命值，非负值显示所在小队含装备的战前结果
var _squad_armor_preview: int = -1 # 负值表示卡面使用自身护甲值，非负值显示所在小队含装备的战前结果
var _squad_action_preview_target: int = -1
var _squad_health_preview_target: int = -1
var _squad_armor_preview_target: int = -1
var _target_priority_preview: int = -1 # 战斗中使用控制器的实际抽选权重；负数退回卡牌基础权重
var _battle_target_weight_display_enabled: bool = false
var _squad_cooldown_preview: float = -1.0 # 负值使用自身基础冷却，非负值显示装备热诚修正后的战前行动间隔
var _squad_cooldown_preview_target: float = -1.0
var _show_inspection_stat_breakdown := false
var _inspection_stat_tween: Tween
var inspection_stat_progress := 1.0:
	set(value):
		inspection_stat_progress = value
		if is_node_ready():
			for label: RuneNumberDisplay in [value_label, health_label, armor_label, cooldown_label]:
				label.set_stat_split_progress(value)
var _solo_stats_squad: SquadData
var _squad_stat_baselines := NO_STAT_BASELINES
var _squad_stat_baseline_targets := NO_STAT_BASELINES
var _battle_stat_baselines := NO_STAT_BASELINES

# 所有真实卡共享一条静态时间轴；新加入的符文等到下一轮再同步开始。
static var _active_rune_flow_epoch_msec: int = -1
static var _active_rune_flow_cached_process_frame: int = -1
static var _active_rune_flow_cached_elapsed_seconds: float = 0.0
static var _active_rune_flow_initial_process_frame: int = -1

@onready var name_clip: Control = %NameClip
@onready var name_label: Label = %NameLabel
@onready var action_icon: TextureRect = %ActionIcon
@onready var value_label: RuneNumberDisplay = %ValueLabel
@onready var top_row: Control = %TopRow
@onready var art_panel: Panel = %ArtPanel
@onready var art_content: Control = %ArtContent
@onready var art_background: TextureRect = %ArtBackground
@onready var art_texture: TextureRect = %ArtTexture
@onready var art_label: Label = %ArtLabel
@onready var card_frame: TextureRect = %CardFrame
@onready var card_name_frame: TextureRect = %CardNameFrame
@onready var race_icon: TextureRect = %RaceIcon
@onready var stats_row: Control = %StatsRow
@onready var health_icon: TextureRect = %HealthIcon
@onready var health_label: RuneNumberDisplay = %HealthLabel
@onready var armor_icon: TextureRect = %ArmorIcon
@onready var armor_label: RuneNumberDisplay = %ArmorLabel
@onready var cooldown_icon: TextureRect = %CooldownIcon
@onready var cooldown_label: RuneNumberDisplay = %CooldownLabel
@onready var priority_label: Label = %PriorityLabel
@onready var bottom_panel: PanelContainer = %BottomPanel
@onready var rune_row: HBoxContainer = %RuneRow
var table_light: Control


func bind_table_light(light: Control) -> void:
	if table_light == light: return
	if is_instance_valid(table_light):
		table_light.light_updated.disconnect(_sync_table_light)
	table_light = light
	if table_light: table_light.light_updated.connect(_sync_table_light)
	_sync_table_light()


func _sync_table_light() -> void:
	if not is_instance_valid(art_content): return
	var tint: Color = table_light.card_tint if table_light else Color.WHITE
	if art_content.modulate == tint: return
	# 与插画自身滤色、装备 self_modulate 和拖拽透明度相乘，不触及文字、数值或状态层。
	art_content.modulate = tint
	card_frame.modulate = tint
	card_name_frame.modulate = tint


# --- 生命周期、鼠标输入与拖拽数据 ---
func _ready() -> void:
	add_to_group("card_views")
	if table_light:
		_sync_table_light()
	else:
		var world := find_parent("WorldContent")
		if world: bind_table_light(world.get_node_or_null("WoodWorld"))
	_layout_resting_position = position
	# 普通实体卡围绕中心轻晃；尚未入树就被配置成快照的卡必须保持
	# 左上角支点，避免稍后进入 SceneTree 时重新覆盖快照捕获变换。
	pivot_offset = Vector2.ZERO if _snapshot_mode else card_size * 0.5
	_create_interaction_shadow()
	_create_status_slot_layer()
	_apply_pixel_layout()
	_ignore_mouse_on_children(self)
	if not mouse_entered.is_connected(_on_mouse_entered):
		mouse_entered.connect(_on_mouse_entered)
	if not mouse_exited.is_connected(_on_mouse_exited):
		mouse_exited.connect(_on_mouse_exited)
	_sync_visual_processing()
	_refresh()
	_refresh_new_card_dot()
	if _drag_source_type == &"collection":
		var display := get_tree().get_first_node_in_group(&"game_display_shell")
		if is_instance_valid(display): display.call("queue_collection_hover")


func _has_board_finish_motion() -> bool:
	return _drag_source_type == &"board" and not _snapshot_mode and not _finish_surface_composited and _owned_card != null and _owned_card.has_special_appearance()


func _sync_visual_processing() -> void:
	set_process(not _active_rune_icons.is_empty() or _has_board_finish_motion())


func _process(delta: float) -> void:
	if _has_board_finish_motion() and is_visible_in_tree():
		var orbit_seconds := BOARD_NORMAL_ORBIT_SECONDS if _owned_card.surface_finish == Appearance.Surface.EMBOSSED else BOARD_FINISH_ORBIT_SECONDS
		_finish_orbit_seconds = fmod(_finish_orbit_seconds + delta, orbit_seconds)
		if not _mouse_hovered:
			var angle := _finish_orbit_seconds / orbit_seconds * TAU
			var target := Vector2(cos(angle), sin(angle)) * BOARD_FINISH_RADIUS
			update_finish_pointer(_finish_pointer_force.lerp(target, 1.0 - exp(-BOARD_FINISH_FOLLOW * delta)))
	if not _active_rune_icons.is_empty(): _update_active_rune_frames()
	_sync_visual_processing()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and not _snapshot_mode:
		update_finish_pointer(((event.position / card_size - Vector2(0.5, 0.5)) * 2.0).clamp(-Vector2.ONE, Vector2.ONE))
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.pressed: _stop_collection_hover()
		if mouse_event.button_index == MOUSE_BUTTON_LEFT:
			if mouse_event.pressed:
				# 左键进入拖拽/堆叠预览时，取消尚未完成的悬停描述切换，避免预览结束后回写旧状态。
				_cancel_hover_effect_display()
				_left_button_pressed = true
				if (
					_drag_enabled
					and is_instance_valid(_drag_source_slot)
					and _drag_source_slot.has_method("lock_drag_subject")
				):
					_drag_source_slot.lock_drag_subject(card_data)
					if _drag_enabled:
						_set_interaction_shadow_visible(true)
						_animate_shadow_offset(PRESSED_SHADOW_OFFSET)
				card_clicked.emit(card_data)
			elif _left_button_pressed:
				_left_button_pressed = false
				if _drag_enabled and card_data != null:
					var pointer_global_position := (
						get_global_transform_with_canvas()
						* mouse_event.position
					)
					var drag_data := _build_drag_data(
						mouse_event.position
					)
					_reset_interaction_visual()
					_mouse_hovered = false
					click_carry_requested.emit(
						drag_data,
						pointer_global_position
					)
			accept_event()
		elif (
			mouse_event.button_index == MOUSE_BUTTON_RIGHT
			and mouse_event.pressed
		):
			_cancel_hover_effect_display()
			inspection_requested.emit(self, card_data, _owned_card)
			accept_event()


func _has_point(point: Vector2) -> bool:
	# 卡牌向上抽出后，命中区域仍覆盖抽出前的完整卡面；否则鼠标从
	# 下边缘进入时，卡牌上移会把鼠标瞬间甩出自身并打断 mouse_entered。
	return Rect2(
		Vector2.ZERO,
		Vector2(size.x, size.y + _external_lift)
	).has_point(point)


func _get_drag_data(at_position: Vector2) -> Variant:
	if not _drag_enabled or card_data == null:
		return null
	_cancel_hover_effect_display()
	_stop_collection_hover()

	var drag_data := _build_drag_data(at_position)
	# Godot 把原生拖拽预览挂在当前 SubViewport 的拖拽层，而不是
	# DesignCanvas 下。预览需要继承显示链路的实际视觉缩放；
	# 玩法判定仍继续使用逻辑 preview_scale。
	_apply_native_drag_visual_metrics(drag_data)
	_active_drag_preview_offset = (
		drag_data.get("drag_visual_offset", drag_data["preview_offset"])
		as Vector2
	)
	var preview_root := create_drag_visual(drag_data)
	drag_data["drag_visual"] = preview_root
	_active_drag_visual = preview_root
	_active_drag_last_position = Vector2.INF
	# 原生预览可能先释放，再广播DRAG_END；离树前把最后可见位置交回来源。
	preview_root.tree_exiting.connect(func(): _active_drag_last_position = preview_root.get_card_global_position(true))
	set_drag_preview(preview_root)
	return drag_data


func _apply_native_drag_visual_metrics(drag_data: Dictionary) -> void:
	var visual_scale := get_global_transform_with_canvas().get_scale()
	drag_data["drag_visual_scale"] = visual_scale
	drag_data["drag_visual_offset"] = (
		(drag_data.get("grab_local_position", Vector2.ZERO) as Vector2)
		* visual_scale
	)


func _build_drag_data(at_position: Vector2) -> Dictionary:
	clear_return_ghost()
	var drag_source_scale := scale
	var owned_card: OwnedCard = _owned_card
	if is_instance_valid(_drag_source_slot) and _drag_source_slot.has_meta("owned_card"):
		owned_card = _drag_source_slot.get_meta("owned_card") as OwnedCard
	var drag_data := {
		"kind": (
			&"equipment_card"
			if card_data.card_type == CardData.CardType.EQUIPMENT
			and _drag_source_type in [&"collection", &"card_service"]
			else &"card"
		),
		"card_data": owned_card.get_battlefield_card() if owned_card != null and _drag_source_type in [&"collection", &"card_service"] and card_data.card_type == CardData.CardType.MINION else card_data,
		"owned_card": owned_card,
		"source_type": _drag_source_type,
		"source_row": _drag_source_row,
		"source_slot": _drag_source_slot,
		"grab_local_position": at_position,
		"preview_offset": at_position * drag_source_scale,
		"preview_scale": drag_source_scale,
	}
	if card_data.card_type == CardData.CardType.SPELL and card_data.get_spell_preparation_column() >= 0:
		drag_data["spell_icon_texture"] = SpellPreparationIconStyle.get_texture(card_data)
	if (
		is_instance_valid(_drag_source_slot)
		and _drag_source_slot.has_method("enrich_drag_data")
	):
		return _drag_source_slot.enrich_drag_data(drag_data, card_data)
	return drag_data


static func create_drag_visual(drag_data: Dictionary) -> CardDragPreview:
	var preview_root := CardDragPreview.new()
	var card_view_scene := load("res://scenes/ui/CardView.tscn") as PackedScene
	var visual_scale: Vector2 = drag_data.get(
		"drag_visual_scale",
		drag_data.get("preview_scale", Vector2.ONE)
	)
	if drag_data.get("kind") == &"squad":
		var squad_visual := Control.new()
		var squad_size: Vector2 = drag_data.get("squad_size", Vector2(99, 136))
		squad_visual.size = squad_size
		squad_visual.custom_minimum_size = squad_size
		var cards: Array = drag_data.get("squad_cards", [])
		var x_positions: Array = drag_data.get("squad_x_positions", [])
		var layers: Array = drag_data.get("squad_layer_cards", [])
		var carried_squad := drag_data.get("squad_data") as SquadData
		for index: int in cards.size():
			var squad_card := card_view_scene.instantiate() as CardView
			squad_card.position = Vector2(float(x_positions[index]), 0.0)
			# CardView 会在 _ready() 记录静止位置，因此整队快照也要先放好 X 再入树。
			squad_visual.add_child(squad_card)
			squad_card.set_card_data(cards[index] as CardData)
			if carried_squad != null:
				squad_card.set_owned_card(carried_squad.get_owned_card(cards[index] as CardData))
				squad_card.set_squad_attribute_preview_from_squad(carried_squad)
			squad_card.configure_drag_source(false)
			squad_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
			squad_card.set_resting_z_index(
				(cards.size() - layers.find(cards[index]))
				* CARD_LAYER_Z_STEP
			)
		_add_attached_equipment_visual(squad_visual, drag_data)
		preview_root.configure(
			squad_visual,
			drag_data.get("grab_local_position", Vector2.ZERO),
			visual_scale,
			squad_size
		)
		return preview_root
	var preview_card := card_view_scene.instantiate() as CardView
	preview_card.modulate.a = 0.9
	preview_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_card.set_card_data(drag_data["card_data"] as CardData)
	preview_card.set_owned_card(drag_data.get("owned_card") as OwnedCard)
	var carried_single := drag_data.get("squad_data") as SquadData
	if carried_single != null and carried_single.get_card_count() == 1:
		preview_card.set_owned_card(carried_single.get_owned_card(preview_card.card_data))
		preview_card.set_squad_attribute_preview_from_squad(carried_single)
	preview_card.configure_drag_source(false)
	_add_attached_equipment_visual(preview_card, drag_data)
	var grab_local_position: Vector2 = drag_data.get(
		"grab_local_position",
		Vector2.ZERO
	)
	preview_root.configure(
		preview_card,
		grab_local_position,
		visual_scale,
		preview_card.card_size
	)
	if drag_data.has("spell_icon_texture"):
		preview_root.configure_spell_preparation_icon(
			drag_data.get("spell_icon_texture") as Texture2D,
			grab_local_position,
			preview_card.card_size,
			drag_data.get("source_type") == &"spell_preparation"
		)
	if preview_card.card_data.card_type == CardData.CardType.EQUIPMENT:
		preview_root.configure_equipment_indicator(preview_card.card_data)
	if drag_data.get("kind") == &"equipment_indicator":
		preview_root.set_equipment_indicator_grab_local_position(
			drag_data.get("indicator_grab_local_position", EquipmentIndicatorStyleScript.DISPLAY_SIZE * 0.5)
		)
	return preview_root


static func _add_attached_equipment_visual(
	visual_parent: Control,
	drag_data: Dictionary
) -> void:
	var carried_squad := drag_data.get("squad_data") as SquadData
	if carried_squad != null and (drag_data.get("kind") == &"squad" or carried_squad.get_card_count() == 1):
		for attachment: Dictionary in carried_squad.indicator_attachments:
			var token := CelestialIndicatorStyle.create_visual(attachment["indicator"])
			token.position = (attachment["position"] as Vector2) + carried_squad._get_effect_source_horizontal_offset() - token.size * 0.5
			visual_parent.add_child(token)
		# 头盔与普通装备各有落点。直接读取随队移动的实例，和战场、颤动快照一致。
		for item: OwnedCard in carried_squad.get_equipped_items():
			var indicator := EquipmentIndicatorStyleScript.create_visual(item.card_data)
			indicator.name = "AttachedHelmetIndicator" if SquadData.is_helmet(item) else "AttachedEquipmentIndicator"
			indicator.position = carried_squad.get_equipment_indicator_position(item) - indicator.size * 0.5
			visual_parent.add_child(indicator)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN:
		var drag_data: Variant = get_viewport().gui_get_drag_data()
		if (
			_drag_enabled
			and drag_data is Dictionary
			and (drag_data as Dictionary).get("source_slot") == _drag_source_slot
		):
			_left_button_pressed = false
			_mouse_hovered = false
			_reset_interaction_visual()
		if (
			_drag_enabled
			and _drag_source_type in [&"collection", &"card_service"]
			and is_instance_valid(_drag_source_slot)
			and drag_data is Dictionary
			and (drag_data as Dictionary).get("source_slot") == _drag_source_slot
		):
			if _drag_source_type == &"card_service": modulate.a = 0.0
			else: _drag_source_slot.modulate.a = COLLECTION_DRAG_GHOST_ALPHA
			_drag_source_ghosted = true
	elif what == NOTIFICATION_DRAG_END and _drag_source_ghosted:
		var should_animate_back := (
			not get_viewport().gui_is_drag_successful()
		)
		var return_global_position := (
			_active_drag_visual.get_card_global_position(true)
			if is_instance_valid(_active_drag_visual)
			else _active_drag_last_position if _active_drag_last_position.is_finite() else (
				CrtProjection.viewport_mouse(get_viewport())
				- _active_drag_preview_offset
			)
		)
		if _drag_source_type == &"card_service":
			if should_animate_back and is_instance_valid(_drag_source_slot) and _drag_source_slot._card_view == self:
				_drag_source_slot.return_card(true, return_global_position)
			should_animate_back = false
		elif is_instance_valid(_drag_source_slot): _drag_source_slot.modulate.a = 1.0
		_drag_source_ghosted = false
		if should_animate_back:
			collection_return_requested.emit(
				self,
				return_global_position
			)
		_active_drag_preview_offset = Vector2.ZERO
		_active_drag_visual = null
		_active_drag_last_position = Vector2.INF


# --- 拖拽来源配置、悬停反馈与卡牌布局动画 ---
func configure_drag_source(
	enabled: bool,
	source_type: StringName = &"",
	source_row: Node = null,
	source_slot: Control = null
) -> void:
	_drag_enabled = enabled
	_drag_source_type = source_type
	_drag_source_row = source_row
	_drag_source_slot = source_slot
	_sync_visual_processing()
	if not _drag_enabled:
		_reset_interaction_visual()
	mouse_default_cursor_shape = (
		Control.CURSOR_DRAG if _drag_enabled else Control.CURSOR_ARROW
	)


func set_snapshot_mode(value: bool) -> void:
	_snapshot_mode = value
	_refresh_new_card_dot()
	pivot_offset = Vector2.ZERO if _snapshot_mode else card_size * 0.5
	if _snapshot_mode:
		_reset_interaction_visual()
		mouse_filter = Control.MOUSE_FILTER_IGNORE


func is_snapshot_mode() -> bool:
	return _snapshot_mode


func _on_mouse_entered() -> void:
	if show_new_card_marker and _owned_card != null and _owned_card.is_new and not _snapshot_mode:
		_owned_card.is_new = false
		for view: Node in get_tree().get_nodes_in_group("card_views"):
			if view.get_owned_card() == _owned_card:
				view._refresh_new_card_dot()
	show_pointer_hover_feedback(true)
	_refresh_priority_label()
	_schedule_hover_effect_display()


func show_pointer_hover_feedback(play_rotation_punch: bool = false) -> void:
	_mouse_hovered = true
	if EffectPopup.interaction_blocked(get_tree()): return
	if _drag_enabled and not _left_button_pressed and not _snapshot_mode:
		# 收藏中的卡牌必须作为一个整体高于相邻卡牌的全部子图层；
		# 战场小队已经用 100 为整卡分层，只需要原有的小幅提升。
		var hover_z_offset := (
			CARD_LAYER_Z_STEP
			if _drag_source_type == &"collection"
			else HOVER_Z_OFFSET
		)
		_apply_visual_z(_resting_z_index + hover_z_offset)
		if _drag_source_type == &"collection":
			_set_collection_hover(true)
		else:
			_set_interaction_shadow_visible(true)
			_animate_shadow_offset(RESTING_SHADOW_OFFSET)
			if play_rotation_punch: _play_hover_rotation_punch()


func _on_mouse_exited() -> void:
	update_finish_pointer(Vector2.ZERO, true)
	_mouse_hovered = false
	_refresh_priority_label()
	_cancel_hover_effect_display()
	if _drag_enabled and not _left_button_pressed:
		_apply_visual_z(_resting_z_index)
		_set_interaction_shadow_visible(false)
		_set_collection_hover(false)


func clear_pointer_hover_feedback(preserve_effect: bool = false) -> void:
	# Godot 开始另一次拖拽或点击携带时不一定会补发旧卡的 mouse_exited。
	# 这里只清理持续反馈；已经开始的单次轻晃会自然回正，避免小队模式
	# 在同一帧切换反馈对象时把战场卡的入场轻晃截断。
	if not preserve_effect:
		_mouse_hovered = false
		_cancel_hover_effect_display()
	if not _left_button_pressed:
		_apply_visual_z(_resting_z_index)
		_set_interaction_shadow_visible(false)
		_set_collection_hover(false)


func _reset_interaction_visual() -> void:
	_stop_collection_hover()
	_cancel_hover_effect_display()
	_apply_visual_z(_resting_z_index)
	if _hover_punch_tween != null and _hover_punch_tween.is_valid():
		_hover_punch_tween.kill()
	rotation_degrees = 0.0
	_set_interaction_shadow_visible(false)
	set_external_lift(0.0)


func _set_collection_hover(value: bool) -> void:
	if not value:
		if is_instance_valid(_collection_hover_surface): _collection_hover_surface.call("return_to_rest")
		return
	if _drag_source_type != &"collection" or not _drag_enabled or _snapshot_mode or is_set_as_top_level() or is_layout_animating(): return
	if is_instance_valid(_collection_hover_surface):
		_collection_hover_surface.call("resume_hover")
		return
	if is_instance_valid(_collection_hover_owner): _collection_hover_owner._stop_collection_hover()
	# 显示壳保留一份实际分辨率画布；单独运行Main时由当前Viewport保留同一份。
	var display := get_tree().get_first_node_in_group(&"game_display_shell")
	var hover: Control
	if is_instance_valid(display):
		hover = display.get_collection_hover_surface()
	else:
		hover = get_viewport().get_node_or_null("CollectionHoverSurface") as Control
		if hover == null:
			hover = load("res://scripts/ui/collection_card_hover.gd").new()
			hover.name = "CollectionHoverSurface"
			get_viewport().add_child(hover)
	hover.setup_collection(self)
	_collection_hover_modulate = modulate
	modulate.a = 0.0
	_collection_hover_surface = hover
	_collection_hover_owner = self


func _stop_collection_hover() -> void:
	if is_instance_valid(_collection_hover_surface):
		_collection_hover_surface.call("release_collection")
		modulate = _collection_hover_modulate
	_collection_hover_surface = null
	if _collection_hover_owner == self: _collection_hover_owner = null


func _create_interaction_shadow() -> void:
	_interaction_shadow = Panel.new()
	_interaction_shadow.material = preload("res://shaders/pixel_shadow.tres")
	_interaction_shadow.name = "InteractionShadow"
	_interaction_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_interaction_shadow.z_index = -10
	_interaction_shadow.show_behind_parent = true
	_interaction_shadow.position = RESTING_SHADOW_OFFSET
	_interaction_shadow.size = card_size
	_interaction_shadow.custom_minimum_size = card_size
	_interaction_shadow.visible = false
	var shadow_style := StyleBoxFlat.new()
	shadow_style.bg_color = INTERACTION_SHADOW_COLOR
	shadow_style.corner_radius_top_left = 3
	shadow_style.corner_radius_top_right = 3
	shadow_style.corner_radius_bottom_left = 3
	shadow_style.corner_radius_bottom_right = 3
	_interaction_shadow.add_theme_stylebox_override("panel", shadow_style)
	add_child(_interaction_shadow)
	move_child(_interaction_shadow, 0)


func _set_interaction_shadow_visible(value: bool) -> void:
	if not is_instance_valid(_interaction_shadow):
		return
	_interaction_shadow.visible = value and not _snapshot_mode


func _animate_shadow_offset(target_offset: Vector2) -> void:
	if not is_instance_valid(_interaction_shadow):
		return
	if _shadow_tween != null and _shadow_tween.is_valid():
		_shadow_tween.kill()
	_shadow_tween = create_tween()
	_shadow_tween.set_trans(Tween.TRANS_QUAD)
	_shadow_tween.set_ease(Tween.EASE_OUT)
	_shadow_tween.tween_property(
		_interaction_shadow,
		"position",
		target_offset,
		INTERACTION_TWEEN_DURATION
	)


func _play_hover_rotation_punch() -> void:
	if _snapshot_mode:
		return
	if _hover_punch_tween != null and _hover_punch_tween.is_valid():
		_hover_punch_tween.kill()
	rotation_degrees = 0.0
	var punch_direction := _get_hover_punch_direction(
		CrtProjection.local_mouse(self).x
	)
	_hover_punch_tween = create_tween()
	_hover_punch_tween.set_trans(Tween.TRANS_SINE)
	_hover_punch_tween.set_ease(Tween.EASE_OUT)
	_hover_punch_tween.tween_property(
		self,
		"rotation_degrees",
		HOVER_PUNCH_ANGLE * punch_direction,
		HOVER_PUNCH_DURATION * 0.45
	)
	_hover_punch_tween.tween_property(
		self,
		"rotation_degrees",
		0.0,
		HOVER_PUNCH_DURATION * 0.55
	)


func _get_hover_punch_direction(pointer_local_x: float) -> float:
	return -1.0 if pointer_local_x < card_size.x * 0.5 else 1.0


func begin_return_ghost(ghost_parent: Control = null) -> void:
	clear_return_ghost()
	if ghost_parent == null: ghost_parent = get_parent() as Control
	var ghost := (load("res://scenes/ui/CardView.tscn") as PackedScene).instantiate() as CardView
	ghost.name = "OriginReturnGhost"
	ghost.set_card_data(card_data)
	ghost.set_owned_card(_owned_card)
	ghost.copy_runtime_display_state_from(self)
	ghost.set_snapshot_mode(true)
	ghost.configure_drag_source(false)
	ghost.modulate.a = COLLECTION_DRAG_GHOST_ALPHA
	# 只复制显示，不新增OwnedCard；挂在来源布局层，随镜头移动而不跟随飞行卡面。
	ghost_parent.add_child(ghost)
	var target_transform := ghost_parent.get_global_transform().affine_inverse() * (get_parent() as CanvasItem).get_global_transform() * Transform2D(0.0, scale, 0.0, _layout_resting_position + Vector2(0.0, -_external_lift))
	ghost.position = target_transform.origin
	ghost.scale = target_transform.get_scale()
	ghost.rotation = target_transform.get_rotation()
	var effective_z := z_index
	var ancestor := get_parent() as CanvasItem
	var relative := z_as_relative
	while relative and is_instance_valid(ancestor):
		effective_z += ancestor.z_index
		relative = ancestor.z_as_relative
		ancestor = ancestor.get_parent() as CanvasItem
	ghost.z_as_relative = false
	ghost.set_resting_z_index(effective_z - 1)
	_return_ghost = ghost


func clear_return_ghost() -> void:
	if is_instance_valid(_return_ghost):
		_return_ghost.visible = false
		_return_ghost.queue_free()
	_return_ghost = null


func _exit_tree() -> void:
	_cancel_hover_effect_display()
	_stop_collection_hover()
	clear_return_ghost()


func animate_from_global_position(previous_global_position: Vector2) -> void:
	if not visible:
		return

	if _layout_tween != null and _layout_tween.is_valid():
		_layout_tween.kill()

	# 新动画可能在旧动画尚未完成时开始。必须先回到固定静止坐标，
	# 不能把 Tween 中途的临时 position 当成下一轮目标，否则偏移会累加。
	position = _layout_resting_position
	var visual_parent := get_parent() as CanvasItem
	if visual_parent == null:
		return
	# 拖拽起点是画布坐标，position 是父节点本地坐标；显式反变换后，
	# 720p、1080p、2K 和全屏都得到同一逻辑位移。
	position = (
		visual_parent
		.get_global_transform_with_canvas()
		.affine_inverse()
		* previous_global_position
	)
	_layout_tween = create_tween()
	_layout_tween.set_trans(Tween.TRANS_QUAD)
	_layout_tween.set_ease(Tween.EASE_OUT)
	_layout_tween.tween_property(
		self,
		"position",
		_lifted_layout_position(),
		LAYOUT_TWEEN_DURATION
	)
	_layout_tween.tween_callback(func(): _set_collection_hover.call_deferred(_mouse_hovered))


func set_external_lift(pixels: float) -> void:
	_external_lift = maxf(pixels, 0.0)
	# 入树前尚未记录真实静止坐标，此时只保存状态；否则 configure_drag_source(false)
	# 会把收藏虚影预先设置好的安全边距位置误写成 (0, 0)。
	if not is_node_ready():
		return
	if _layout_tween != null and _layout_tween.is_valid():
		_layout_tween.kill()
	position = _lifted_layout_position()


func set_board_landing_lift(pixels: float) -> void:
	var was_landing := _board_landing_lift > 0.0
	_board_landing_lift = maxf(pixels, 0.0)
	if was_landing != (_board_landing_lift > 0.0):
		_apply_visual_z(z_index - (BOARD_LANDING_Z_BOOST if was_landing else 0))
	position = _lifted_layout_position()


func _lifted_layout_position() -> Vector2:
	return _layout_resting_position - Vector2(0.0, _external_lift + _board_landing_lift)


func set_layout_position(value: Vector2) -> void:
	clear_return_ghost()
	# 小队水平顺序变化时只更新长期存在的 CardView 静止坐标，
	# 不销毁节点；这样原生 mouse_entered / mouse_exited 状态不会中断。
	_layout_resting_position = value
	if _layout_tween != null and _layout_tween.is_valid():
		_layout_tween.kill()
	position = _lifted_layout_position()


func set_resting_z_index(value: int) -> void:
	_resting_z_index = value
	_apply_visual_z(_resting_z_index)


func _apply_visual_z(value: int) -> void:
	z_index = value + (BOARD_LANDING_Z_BOOST if _board_landing_lift > 0.0 else 0)


func set_attribute_source_state(
	action_active: bool,
	vitals_active: bool,
	inactive_alpha: float
) -> void:
	var action_alpha := 1.0 if action_active else inactive_alpha
	var vitals_alpha := 1.0 if vitals_active else inactive_alpha
	action_icon.modulate.a = action_alpha
	value_label.modulate.a = action_alpha
	cooldown_icon.modulate.a = action_alpha
	cooldown_label.modulate.a = action_alpha
	health_icon.modulate.a = vitals_alpha
	health_label.modulate.a = vitals_alpha
	armor_icon.modulate.a = vitals_alpha
	armor_label.modulate.a = vitals_alpha


func set_squad_attribute_preview(
	action_value: int = -1,
	max_health: int = -1,
	base_armor: int = -1,
	action_interval: float = -1.0,
	pulse_changes: bool = false,
	stat_baselines: Variant = null
) -> void:
	var baselines: Vector3i = _squad_stat_baseline_targets if stat_baselines == null else stat_baselines
	if (
		_squad_action_preview_target == action_value
		and _squad_health_preview_target == max_health
		and _squad_armor_preview_target == base_armor
		and is_equal_approx(_squad_cooldown_preview_target, action_interval)
		and _squad_stat_baseline_targets == baselines
	):
		return
	_squad_stat_baselines.x = baselines.x
	_set_squad_preview_number(&"squad_preview_action", action_value, _squad_action_preview_target, func(value: float) -> void:
		_squad_action_preview = roundi(value)
		if is_node_ready():
			_refresh_action_value_text()
	, value_label if pulse_changes else null)
	_set_squad_preview_vital(
		&"squad_preview_health",
		Vector2i(max_health, baselines.y),
		Vector2i(_squad_health_preview_target, _squad_stat_baseline_targets.y),
		Vector2i(_squad_health_preview, _squad_stat_baselines.y),
		func(values: Vector2) -> void:
			_squad_health_preview = roundi(values.x)
			_squad_stat_baselines.y = roundi(values.y)
			if is_node_ready(): _refresh_vitals_text(),
		health_label if pulse_changes else null
	)
	_set_squad_preview_vital(
		&"squad_preview_armor",
		Vector2i(base_armor, baselines.z),
		Vector2i(_squad_armor_preview_target, _squad_stat_baseline_targets.z),
		Vector2i(_squad_armor_preview, _squad_stat_baselines.z),
		func(values: Vector2) -> void:
			_squad_armor_preview = roundi(values.x)
			_squad_stat_baselines.z = roundi(values.y)
			if is_node_ready(): _refresh_vitals_text(),
		armor_label if pulse_changes else null
	)
	_set_squad_preview_number(&"squad_preview_cooldown", action_interval, _squad_cooldown_preview_target, func(value: float) -> void:
		_squad_cooldown_preview = value
		if is_node_ready():
			_refresh_cooldown_text()
	, cooldown_label if pulse_changes else null)
	_squad_action_preview_target = action_value
	_squad_health_preview_target = max_health
	_squad_armor_preview_target = base_armor
	_squad_cooldown_preview_target = action_interval
	_squad_stat_baseline_targets = baselines
	if is_node_ready() and card_data != null:
		_refresh_action_value_text()
		_refresh_vitals_text()
		_refresh_cooldown_text()


func _set_squad_preview_number(
	key: StringName,
	target_value: float,
	previous_target: float,
	apply_value: Callable,
	pulse_label: Control = null
) -> void:
	if target_value < 0:
		_kill_battle_number_tween(key)
		_battle_number_targets.erase(key)
		apply_value.call(-1.0)
		return
	if not is_node_ready() or previous_target < 0:
		_kill_battle_number_tween(key)
		_set_battle_number_target(key, float(target_value))
		apply_value.call(float(target_value))
		return
	var current_value := _squad_cooldown_preview if key == &"squad_preview_cooldown" else float(_squad_action_preview)
	_animate_battle_number(key, current_value, target_value, apply_value, pulse_label)


func _set_squad_preview_vital(
	key: StringName,
	target: Vector2i,
	previous_target: Vector2i,
	displayed: Vector2i,
	apply_values: Callable,
	pulse_label: Control
) -> void:
	if target == previous_target: return
	if not is_node_ready() or target.x < 0 or displayed.x < 0:
		_kill_battle_number_tween(key)
		apply_values.call(Vector2(target))
		return
	# 当前值和基础值同帧推进，共同增加时原本的差额保持稳定。
	if displayed.y < 0 or target.y < 0: displayed.y = target.y
	_play_number_tween(key, Vector2(displayed), Vector2(target), apply_values, pulse_label)


func set_squad_attribute_preview_from_squad(
	squad: SquadData,
	pulse_changes: bool = false,
	preparation_state: BattleSquadState = null
) -> void:
	var action_source := squad.get_action_source() if squad != null else null
	var member := squad.get_card_data_for_owned_instance(_owned_card.instance_id) if squad != null and _owned_card != null else card_data
	var provides_action := squad != null and member != null and member == action_source
	var provides_vitals := squad != null and member != null and member == squad.get_vitals_source()
	if preparation_state != null:
		var resolved_bases := preparation_state.get_display_base_stats(preparation_state.get_active_rune_slots())
		set_squad_attribute_preview(
			preparation_state.get_display_action_value() if provides_action else -1,
			preparation_state.displayed_health if provides_vitals else -1,
			preparation_state.displayed_armor if provides_vitals else -1,
			preparation_state.get_action_interval() if provides_action else -1.0,
			pulse_changes,
			Vector3i(resolved_bases.x if provides_action else -1, resolved_bases.y if provides_vitals else -1, resolved_bases.z if provides_vitals else -1)
		)
		return
	var baselines := Vector3i(
		squad.get_display_base_action(member) if provides_action else -1,
		squad.get_display_base_health(member, squad.get_visible_rune_stat_bonus(OwnedCard.STAT_MAX_HEALTH)) if provides_vitals else -1,
		squad.get_display_base_armor(member, squad.get_visible_rune_stat_bonus(OwnedCard.STAT_BASE_ARMOR)) if provides_vitals else -1
	)
	set_squad_attribute_preview(
		squad.get_preview_action_value() if provides_action else -1,
		squad.get_effective_max_health() if provides_vitals else -1,
		squad.get_effective_base_armor() if provides_vitals else -1,
		squad.get_preview_action_interval() if provides_action else -1.0,
		pulse_changes,
		baselines
	)


func set_inspection_stat_breakdown(enabled: bool) -> void:
	if _show_inspection_stat_breakdown == enabled:
		return
	_show_inspection_stat_breakdown = enabled
	if is_node_ready():
		_refresh_action_value_text()
		_refresh_vitals_text()
		_refresh_cooldown_text()


func has_inspection_stat_breakdown() -> bool:
	return _show_inspection_stat_breakdown and (
		value_label.has_stat_breakdown() or health_label.has_stat_breakdown()
		or armor_label.has_stat_breakdown() or cooldown_label.has_stat_breakdown()
	)


func animate_inspection_stats(split: bool, available_seconds: float = INF) -> float:
	if _inspection_stat_tween != null and _inspection_stat_tween.is_valid():
		_inspection_stat_tween.kill()
	var target := 1.0 if split else 0.0
	var duration := INSPECTION_STAT_SPLIT_SECONDS if split else INSPECTION_STAT_FUSE_SECONDS
	var seconds := minf(duration * absf(target - inspection_stat_progress), available_seconds)
	if not has_inspection_stat_breakdown() or is_zero_approx(seconds):
		inspection_stat_progress = target
		return 0.0
	_inspection_stat_tween = create_tween()
	_inspection_stat_tween.tween_property(self, "inspection_stat_progress", target, seconds)
	return seconds


func set_battle_stat_baselines(baselines: Vector3i) -> void:
	if _battle_stat_baselines == baselines:
		return
	_battle_stat_baselines = baselines
	if is_node_ready():
		_refresh_action_value_text()
		_refresh_vitals_text()


func _schedule_hover_effect_display() -> void:
	if EffectPopup.interaction_blocked(get_tree()): return
	var can_display_hover_effect := mouse_filter != Control.MOUSE_FILTER_IGNORE
	if (
		_drag_source_type == &"board"
		and is_instance_valid(_drag_source_slot)
		and _drag_source_slot.has_method("can_show_card_effect_on_hover")
	):
		can_display_hover_effect = bool(
			_drag_source_slot.call("can_show_card_effect_on_hover", self)
		)
	if (
		_snapshot_mode
		or not can_display_hover_effect
		or card_data == null
		or _left_button_pressed
	):
		return
	if _hover_effect_delay_tween != null and _hover_effect_delay_tween.is_valid():
		_hover_effect_delay_tween.kill()
	_hover_effect_delay_tween = create_tween()
	_hover_effect_delay_tween.tween_interval(hover_effect_delay_seconds)
	_hover_effect_delay_tween.tween_callback(_activate_hover_effect_display)


func _activate_hover_effect_display() -> void:
	if EffectPopup.interaction_blocked(get_tree()): return
	_hover_effect_delay_tween = null
	if (
		not _mouse_hovered
		or _left_button_pressed
		or _snapshot_mode
		or (
			_drag_source_type == &"board"
			and is_instance_valid(_drag_source_slot)
			and _drag_source_slot.has_method("can_show_card_effect_on_hover")
			and not bool(_drag_source_slot.call("can_show_card_effect_on_hover", self))
		)
	):
		return
	show_effect_popup()


func _cancel_hover_effect_display() -> void:
	if is_inside_tree():
		var popup := get_tree().get_first_node_in_group(&"card_effect_popup")
		if popup != null: popup.hide_card(self)
	if _hover_effect_delay_tween != null and _hover_effect_delay_tween.is_valid():
		_hover_effect_delay_tween.kill()
	_hover_effect_delay_tween = null
func is_layout_animating() -> bool:
	return (
		_layout_tween != null
		and _layout_tween.is_valid()
		and _layout_tween.is_running()
	)


# --- 卡牌数据与牌型流光公开接口 ---
func set_card_data(value: CardData) -> void:
	var card_changed := _card_data != value
	_card_data = value
	if card_changed:
		_squad_stat_baselines = NO_STAT_BASELINES
		_squad_stat_baseline_targets = NO_STAT_BASELINES
		_battle_stat_baselines = NO_STAT_BASELINES
		_battle_action_type_override = -1
		_battle_masked_rune_indices.clear()
		_battle_rune_element_overrides.clear()
		_battle_spent_emblem_slots.clear()
		_battle_masked_wound_slots.clear()
	_refresh_solo_stats_squad()

	if is_node_ready():
		if card_changed:
			art_texture.flip_h = false
		_refresh()


func set_owned_card(value: OwnedCard) -> void:
	if _owned_card != value:
		_battle_action_type_override = -1
		_battle_masked_rune_indices.clear()
		_battle_rune_element_overrides.clear()
		_battle_spent_emblem_slots.clear()
		_battle_masked_wound_slots.clear()
	_owned_card = value
	_refresh_solo_stats_squad()
	if is_node_ready():
		_refresh_new_card_dot()
		if card_data != null and card_data.card_type == CardData.CardType.MINION:
			action_icon.texture = _get_action_texture(_get_display_action_type())
		_refresh_action_value_text()
		_refresh_vitals_text()
		_refresh_cooldown_text()
		refresh_status_slots()
		_refresh_runes()
		if card_data != null: _refresh_art_tint()
		_apply_art_offset()
		_refresh_owned_appearance()


func get_owned_card() -> OwnedCard:
	return _owned_card


func _refresh_solo_stats_squad() -> void:
	_solo_stats_squad = null
	if card_data != null and card_data.card_type == CardData.CardType.MINION and _owned_card != null:
		if _owned_card.card_data == card_data or _owned_card.get_battlefield_card() == card_data:
			_solo_stats_squad = SquadData.from_owned_card(_owned_card)


func copy_snapshot_from(source: CardView) -> void:
	# 定义、实例和运行显示一次性绑定，再统一刷新，避免复用时多次重建卡面。
	_card_data = source.card_data
	_owned_card = source.get_owned_card()
	_refresh_solo_stats_squad()
	copy_runtime_display_state_from(source)
	if is_node_ready(): _refresh_new_card_dot()


func bind_finish_surface(surface: ShaderMaterial) -> void:
	_finish_surface = surface
	_finish_surface_composited = true
	_refresh_owned_appearance()


func update_finish_pointer(force: Vector2, reset_direction: bool = false) -> void:
	_finish_pointer_force = force
	if _finish_controller != null: _finish_controller.update_pointer(force, reset_direction)


func _refresh_owned_appearance() -> void:
	if _finish_surface == null and (_owned_card == null or not _owned_card.has_special_appearance()) and _finish_controller == null: return
	if _finish_controller == null:
		if _finish_surface == null:
			_finish_surface = ShaderMaterial.new()
			_finish_surface.shader = APPEARANCE_SURFACE_SHADER
			_finish_surface.set_shader_parameter("use_3d", false)
			_finish_surface.set_shader_parameter("max_tilt_degrees", 10.0)
			_finish_surface.set_shader_parameter("fov", 72.0)
			_finish_surface.set_shader_parameter("card_texture_size_px", card_size)
		# 控制器持有CardView类型，延迟载入以免两个脚本相互预载。
		_finish_controller = load("res://scripts/ui/card_finish_preview.gd").new()
		_finish_controller.setup(self, _finish_surface)
	_finish_controller.surface_finish = _owned_card.surface_finish if _owned_card != null else Appearance.Surface.PLAIN
	_finish_controller.art_finish = _owned_card.art_finish if _owned_card != null else Appearance.Art.PLAIN
	_finish_controller.bind_surface(_finish_surface, _finish_surface_composited)
	_sync_visual_processing()


func _get_tooltip(point: Vector2) -> String:
	return get_sticker_tooltip(point)


func get_sticker_tooltip(point: Vector2) -> String:
	return get_sticker_help(point).get("text", "")


func get_rune_slot_rect(index: int) -> Rect2:
	# 行容器会延迟一帧排版。检视、揭晓与战斗遮蔽均使用同一个卡面局部坐标。
	var origin := rune_area_position + Vector2(index * (rune_slot_size.x + rune_spacing), 0)
	return Rect2(origin, rune_slot_size)


func get_inspection_help(point: Vector2, show_hidden: bool = false) -> Dictionary:
	if card_data != null:
		for index: int in card_data.runes.size():
			var rect := get_rune_slot_rect(index)
			if not _rune_sticker_id(index).is_empty(): rect = Rect2(rect.position - Vector2(2, 2), Vector2(27, 27)) # 贴纸命中沿用27像素原图
			if not rect.has_point(point): continue
			if index in _battle_masked_rune_indices: return {}
			if not _is_display_rune_known(index): return {"rect": rect, "text": "符文未揭晓"} if show_hidden else {}
			var element := _get_display_rune_element(index)
			var description := ""
			match element:
				CardData.ElementType.FIRE: description = "热诚 +%d。\n凑出的牌型触发火效果时，这次行动还会附带持续伤害、持续治疗或持续加护甲。" % SquadData.FIRE_RUNE_ZEAL
				CardData.ElementType.WATER: description = "生命 +2。\n凑出的牌型触发水效果时，这次行动还会向目标同排的邻近单位扩散。"
				CardData.ElementType.WOOD: description = "护甲 +3。\n凑出的牌型触发木效果时，这次行动还可命中目标另一排同一位置的单位。"
				CardData.ElementType.LIGHT: description = "生命 +1、护甲 +1、受击优先级 +1。\n凑出的牌型触发光效果时，这次行动还会折射到其他随机目标。"
				CardData.ElementType.DARK: description = "强化 +%d、受击优先级 −1。强化在下一次行动后消耗。\n凑出的牌型触发暗效果时，这次行动还会对原目标追加效果。" % SquadData.DARK_RUNE_REINFORCEMENT
			var rare := _display_rare_rune(index)
			if rare.get("name") == "王冠":
				var values := ["热诚 +6", "生命 +6", "护甲 +9", "生命 +3、护甲 +3、受击优先级 +3", "强化 +6、受击优先级 −3"]
				description = values[element] + description.substr(description.find("。"))
			elif not rare.is_empty():
				description += "\n" + _rare_help(rare)
			if not description.is_empty(): return {"rect": rect, "text": _rune_label(element, rare) + "元素 · " + description}
	return get_sticker_help(point)


func get_sticker_help(point: Vector2) -> Dictionary:
	if _owned_card == null or card_data == null:
		return {}
	for slot: Dictionary in CardSlotLayout.get_slot_definitions(card_data, _owned_card):
		var is_emblem: bool = slot.kind == CardSlotLayout.Kind.EMBLEM
		if is_emblem and _service_stickers_detached: continue
		var rect := Rect2(slot.position, StatusIndicatorStyle.DISPLAY_SIZE)
		if not rect.has_point(point):
			continue
		var states: Array[Dictionary] = _owned_card.emblem_slots if is_emblem else _owned_card.wound_slots
		var index := int(slot.storage_index)
		if index >= states.size() or states[index].is_empty() or (is_emblem and index == _fusion_hidden_emblem_slot):
			return {}
		var id := StringName(states[index].get("emblem_id" if is_emblem else "wound_id", ""))
		var text := EmblemLibraryData.get_tooltip(id) if is_emblem else EmblemLibraryData.get_wound_tooltip(id)
		return {"rect": rect, "text": text}
	for index: int in _owned_card.rune_stickers.size():
		var origin := get_rune_slot_rect(index).position
		var rect := Rect2(origin - Vector2(2, 2), Vector2(27, 27))
		if rect.has_point(point) and not _rune_sticker_id(index).is_empty():
			return {"rect": rect, "text": EmblemLibraryData.get_tooltip(_rune_sticker_id(index))}
	return {}


func set_emblem_drop_handler(handler: Callable) -> void:
	_emblem_drop_handler = handler


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return _emblem_drop_handler.is_valid() and bool(
		_emblem_drop_handler.call("can_drop", self, _at_position, data)
	)


func _drop_data(at_position: Vector2, data: Variant) -> void:
	if _emblem_drop_handler.is_valid():
		_emblem_drop_handler.call("drop", self, at_position, data)


static func get_attachment_center_bounds(texture: Texture2D, display_size: Vector2) -> Rect2:
	# 判定可放置范围时只计算纹理实际非透明像素，不能把透明边框当成可见图案。
	if texture == null or display_size.x <= 0.0 or display_size.y <= 0.0:
		return Rect2()
	var texture_size := Vector2(texture.get_size())
	var visible := texture.get_image().get_used_rect()
	var scale := display_size / texture_size
	var visible_offset := Vector2(visible.position) * scale
	var visible_size := Vector2(visible.size) * scale
	return Rect2(
		ATTACHMENT_PLACEMENT_POSITION + display_size * 0.5 - visible_offset,
		ATTACHMENT_PLACEMENT_SIZE - visible_size
	)


static func find_nearest_attachment_center(
	texture: Texture2D,
	display_size: Vector2,
	requested_start_center: Vector2,
	drop_travel: Vector2
) -> Vector2:
	if texture == null or display_size.x <= 0.0 or display_size.y <= 0.0:
		return Vector2.INF
	var source := texture.get_image()
	var mask := ATTACHMENT_PLACEMENT_MASK.get_image()
	var cache_key := "%d:%.3f:%.3f" % [texture.get_instance_id(), display_size.x, display_size.y]
	var opaque_offsets: Array[Vector2] = []
	if _attachment_offset_cache.has(cache_key):
		opaque_offsets.assign(_attachment_offset_cache[cache_key] as Array)
	if opaque_offsets.is_empty():
		var scale := display_size / Vector2(texture.get_size())
		for y: int in source.get_height():
			for x: int in source.get_width():
				if source.get_pixel(x, y).a <= 0.01:
					continue
				var pixel_origin := Vector2(x, y) * scale - display_size * 0.5
				var pixel_size := scale
				opaque_offsets.append(pixel_origin + pixel_size * 0.5)
				opaque_offsets.append(pixel_origin)
				opaque_offsets.append(pixel_origin + Vector2(pixel_size.x, 0.0))
				opaque_offsets.append(pixel_origin + pixel_size)
				opaque_offsets.append(pixel_origin + Vector2(0.0, pixel_size.y))
		_attachment_offset_cache[cache_key] = opaque_offsets
	if opaque_offsets.is_empty():
		return Vector2.INF
	var fast_offset_data := _get_attachment_fast_offset_data(cache_key, opaque_offsets)
	var blocked_mask_points := _get_attachment_blocked_mask_points(mask)
	var wanted_end := requested_start_center + drop_travel
	var nearest_grid := Vector2i(
		roundi(wanted_end.x - ATTACHMENT_PLACEMENT_POSITION.x - 0.5),
		roundi(wanted_end.y - ATTACHMENT_PLACEMENT_POSITION.y - 0.5)
	)
	var max_radius := maxi(mask.get_width(), mask.get_height())
	var best_center := Vector2.INF
	var best_distance_squared := INF
	for radius: int in range(max_radius + 1):
		for offset_y: int in range(-radius, radius + 1):
			for offset_x: int in range(-radius, radius + 1):
				if maxi(absi(offset_x), absi(offset_y)) != radius:
					continue
				var grid_point := nearest_grid + Vector2i(offset_x, offset_y)
				if (
					grid_point.x < 0
					or grid_point.y < 0
					or grid_point.x >= mask.get_width()
					or grid_point.y >= mask.get_height()
				):
					continue
				var candidate := ATTACHMENT_PLACEMENT_POSITION + Vector2(grid_point) + Vector2(0.5, 0.5)
				var distance_squared := candidate.distance_squared_to(wanted_end)
				if distance_squared >= best_distance_squared:
					continue
				if not _attachment_path_fits_mask(
					mask,
					opaque_offsets,
					candidate,
					drop_travel,
					fast_offset_data,
					blocked_mask_points
				):
					continue
				best_center = candidate
				best_distance_squared = distance_squared
		if is_finite(best_distance_squared) and float(radius) + 0.5 > sqrt(best_distance_squared):
			break
	return best_center


static func _attachment_path_fits_mask(
	mask: Image,
	opaque_offsets: Array[Vector2],
	landing_center: Vector2,
	drop_travel: Vector2,
	fast_offset_data: Dictionary,
	blocked_mask_points: Array[Vector2i]
) -> bool:
	var step_count := maxi(1, ceili(maxf(absf(drop_travel.x), absf(drop_travel.y)) * 2.0))
	if (
	fast_offset_data.get("supports_half_pixel_grid", false)
	and blocked_mask_points.size() <= ATTACHMENT_FAST_PATH_MAX_BLOCKED_PIXELS
	):
		return _attachment_path_fits_sparse_mask(
			mask,
			landing_center,
			drop_travel,
			step_count,
			fast_offset_data,
			blocked_mask_points
		)
	for step: int in range(step_count + 1):
		var center := landing_center - drop_travel * (1.0 - float(step) / step_count)
		for offset: Vector2 in opaque_offsets:
			var mask_point := (center + offset - ATTACHMENT_PLACEMENT_POSITION).floor()
			if (
				mask_point.x < 0.0
				or mask_point.y < 0.0
				or mask_point.x >= mask.get_width()
				or mask_point.y >= mask.get_height()
			):
				return false
			var color := mask.get_pixelv(Vector2i(mask_point))
			if color.a * color.get_luminance() < 0.5:
				return false
	return true


static func _get_attachment_fast_offset_data(
	cache_key: String,
	opaque_offsets: Array[Vector2]
) -> Dictionary:
	if _attachment_fast_offset_cache.has(cache_key):
		return _attachment_fast_offset_cache[cache_key] as Dictionary
	var opaque_offset_lookup: Dictionary = {}
	var minimum_offset := Vector2(INF, INF)
	var maximum_offset := Vector2(-INF, -INF)
	var supports_half_pixel_grid := true
	for offset: Vector2 in opaque_offsets:
		minimum_offset.x = minf(minimum_offset.x, offset.x)
		minimum_offset.y = minf(minimum_offset.y, offset.y)
		maximum_offset.x = maxf(maximum_offset.x, offset.x)
		maximum_offset.y = maxf(maximum_offset.y, offset.y)
		var doubled_offset := offset * 2.0
		var doubled_key := Vector2i(roundi(doubled_offset.x), roundi(doubled_offset.y))
		if (
			not is_equal_approx(doubled_offset.x, float(doubled_key.x))
			or not is_equal_approx(doubled_offset.y, float(doubled_key.y))
		):
			supports_half_pixel_grid = false
			break
		opaque_offset_lookup[doubled_key] = true
	var result := {
		"supports_half_pixel_grid": supports_half_pixel_grid,
		"opaque_offset_lookup": opaque_offset_lookup,
		"opaque_offset_bounds": Rect2(minimum_offset, maximum_offset - minimum_offset),
	}
	_attachment_fast_offset_cache[cache_key] = result
	return result


static func _get_attachment_blocked_mask_points(mask: Image) -> Array[Vector2i]:
	var cache_key := ATTACHMENT_PLACEMENT_MASK.get_instance_id()
	if _attachment_blocked_mask_cache.has(cache_key):
		return _attachment_blocked_mask_cache[cache_key] as Array[Vector2i]
	var blocked_points: Array[Vector2i] = []
	for y: int in mask.get_height():
		for x: int in mask.get_width():
			var color := mask.get_pixel(x, y)
			if color.a * color.get_luminance() < 0.5:
				blocked_points.append(Vector2i(x, y))
	_attachment_blocked_mask_cache[cache_key] = blocked_points
	return blocked_points


static func _attachment_path_fits_sparse_mask(
	mask: Image,
	landing_center: Vector2,
	drop_travel: Vector2,
	step_count: int,
	fast_offset_data: Dictionary,
	blocked_mask_points: Array[Vector2i]
) -> bool:
	var offset_bounds: Rect2 = fast_offset_data["opaque_offset_bounds"]
	var first_center := landing_center - Vector2(
		maxf(drop_travel.x, 0.0),
		maxf(drop_travel.y, 0.0)
	)
	var last_center := landing_center + Vector2(
		maxf(-drop_travel.x, 0.0),
		maxf(-drop_travel.y, 0.0)
	)
	var minimum_mask_point := (
		first_center + offset_bounds.position - ATTACHMENT_PLACEMENT_POSITION
	).floor()
	var maximum_mask_point := (
		last_center + offset_bounds.end - ATTACHMENT_PLACEMENT_POSITION
	).floor()
	var mask_size := Vector2(mask.get_width(), mask.get_height())
	if (
		minimum_mask_point.x < 0.0
		or minimum_mask_point.y < 0.0
		or maximum_mask_point.x >= mask_size.x
		or maximum_mask_point.y >= mask_size.y
	):
		return false
	var opaque_offset_lookup := fast_offset_data["opaque_offset_lookup"] as Dictionary
	for step: int in range(step_count + 1):
		var center := landing_center - drop_travel * (1.0 - float(step) / step_count)
		for blocked_point: Vector2i in blocked_mask_points:
			var offset_start := (
				Vector2(blocked_point)
				+ ATTACHMENT_PLACEMENT_POSITION
				- center
			)
			var first_x := ceili(offset_start.x * 2.0 - 0.00001)
			var first_y := ceili(offset_start.y * 2.0 - 0.00001)
			var end_x := ceili((offset_start.x + 1.0) * 2.0 - 0.00001)
			var end_y := ceili((offset_start.y + 1.0) * 2.0 - 0.00001)
			for offset_y: int in range(first_y, end_y):
				for offset_x: int in range(first_x, end_x):
					if opaque_offset_lookup.has(Vector2i(offset_x, offset_y)):
						return false
	return true


func copy_runtime_display_state_from(source: CardView) -> void:
	if source == null:
		return
	# 颤动快照必须复制玩家此刻看见的数值，而不是重新读取 CardData 基础值。
	# 不复制 Tween 本身，快照只冻结创建瞬间的显示状态，随后随目标整体颤动。
	_effect_row = source.get_effect_row()
	_battle_vitals_active = source._battle_vitals_active
	_battle_current_health = source._battle_current_health
	_battle_current_armor = source._battle_current_armor
	_battle_cooldown_active = source._battle_cooldown_active
	_battle_remaining_cooldown = source._battle_remaining_cooldown
	_battle_action_value_active = source._battle_action_value_active
	_battle_action_value = source._battle_action_value
	_battle_action_type_override = source._battle_action_type_override
	_battle_stat_baselines = source._battle_stat_baselines
	_squad_stat_baselines = source._squad_stat_baselines
	_squad_stat_baseline_targets = source._squad_stat_baseline_targets
	_squad_action_preview = source._squad_action_preview
	_squad_health_preview = source._squad_health_preview
	_squad_armor_preview = source._squad_armor_preview
	_squad_action_preview_target = source._squad_action_preview_target
	_squad_health_preview_target = source._squad_health_preview_target
	_squad_armor_preview_target = source._squad_armor_preview_target
	_squad_cooldown_preview_target = source._squad_cooldown_preview_target
	_squad_cooldown_preview = source._squad_cooldown_preview
	_battle_masked_rune_indices.assign(source._battle_masked_rune_indices)
	_battle_rune_element_overrides = source._battle_rune_element_overrides.duplicate(true)
	_battle_spent_emblem_slots.assign(source._battle_spent_emblem_slots)
	_battle_masked_wound_slots.assign(source._battle_masked_wound_slots)
	_target_priority_preview = source._target_priority_preview
	_battle_target_weight_display_enabled = source._battle_target_weight_display_enabled
	_highlighted_rune_indices.assign(source._highlighted_rune_indices)
	_rune_highlight_is_preview = source._rune_highlight_is_preview
	_dim_preview_active_runes = source._dim_preview_active_runes
	_battle_number_targets.clear()
	if is_node_ready():
		_refresh()


func set_battle_vitals(current_health: int, current_armor: int) -> void:
	var was_active := _battle_vitals_active
	_battle_vitals_active = true
	var target_health := clampi(current_health, 0, CardData.MAXIMUM_HEALTH)
	var target_armor := clampi(current_armor, 0, CardData.MAXIMUM_ARMOR)
	if not was_active or not is_node_ready():
		_set_battle_number_target(&"health", float(target_health))
		_set_battle_number_target(&"armor", float(target_armor))
		_battle_current_health = target_health
		_battle_current_armor = target_armor
		if is_node_ready():
			_refresh_vitals_text()
		return
	_animate_battle_number(
		&"health",
		float(_battle_current_health),
		float(target_health),
		func(value: float) -> void:
			_battle_current_health = clampi(roundi(value), 0, CardData.MAXIMUM_HEALTH)
			_refresh_vitals_text()
	)
	_animate_battle_number(
		&"armor",
		float(_battle_current_armor),
		float(target_armor),
		func(value: float) -> void:
			_battle_current_armor = clampi(roundi(value), 0, CardData.MAXIMUM_ARMOR)
			_refresh_vitals_text()
	)


func clear_battle_vitals() -> void:
	if not _battle_vitals_active: return
	_kill_battle_number_tween(&"health")
	_kill_battle_number_tween(&"armor")
	_battle_number_targets.erase(&"health")
	_battle_number_targets.erase(&"armor")
	_battle_vitals_active = false
	if is_node_ready():
		_refresh_vitals_text()


func has_battle_vitals() -> bool:
	return _battle_vitals_active


func set_battle_remaining_cooldown(remaining_cooldown: float) -> void:
	var was_active := _battle_cooldown_active
	_battle_cooldown_active = true
	var target_cooldown := clampf(
		remaining_cooldown,
		0.0,
		BattleRules.MAXIMUM_ACTION_INTERVAL_SECONDS
	)
	if not was_active or not is_node_ready():
		_set_battle_number_target(&"cooldown", target_cooldown)
		_battle_remaining_cooldown = target_cooldown
		if is_node_ready():
			_refresh_cooldown_text()
		return
	_animate_battle_number(
		&"cooldown",
		_battle_remaining_cooldown,
		target_cooldown,
		_apply_battle_cooldown
	)


func _apply_battle_cooldown(value: float) -> void:
	_battle_remaining_cooldown = clampf(value, 0.0, BattleRules.MAXIMUM_ACTION_INTERVAL_SECONDS)
	# 插值照常推进，只有显示的十分位或整数变化时才排版数字。
	if card_data != null and card_data.card_type == CardData.CardType.MINION:
		var digits := format_cooldown_seconds(_battle_remaining_cooldown)
		if digits == cooldown_label.text: return
		cooldown_label.text = digits
		_layout_stat_number(cooldown_label, COOLDOWN_VALUE_POSITION, INSPECTION_COOLDOWN_SIGN)
	else:
		_refresh_cooldown_text()


func clear_battle_remaining_cooldown() -> void:
	if not _battle_cooldown_active: return
	_kill_battle_number_tween(&"cooldown")
	_battle_number_targets.erase(&"cooldown")
	_battle_cooldown_active = false
	if is_node_ready():
		_refresh_cooldown_text()


func has_battle_remaining_cooldown() -> bool:
	return _battle_cooldown_active


func set_battle_action_value(action_value: int) -> void:
	var was_active := _battle_action_value_active
	_battle_action_value_active = true
	var target_value := clampi(action_value, 0, 999)
	if not was_active or not is_node_ready():
		_set_battle_number_target(&"action_value", float(target_value))
		_battle_action_value = target_value
		if is_node_ready():
			_refresh_action_value_text()
		return
	_animate_battle_number(
		&"action_value",
		float(_battle_action_value),
		float(target_value),
		func(value: float) -> void:
			_battle_action_value = clampi(roundi(value), 0, 999)
			_refresh_action_value_text()
	)


func clear_battle_action_value() -> void:
	if not _battle_action_value_active: return
	_kill_battle_number_tween(&"action_value")
	_battle_number_targets.erase(&"action_value")
	_battle_action_value_active = false
	if is_node_ready():
		_refresh_action_value_text()


func set_battle_action_type(action_type: CardData.ActionType) -> void:
	if _battle_action_type_override == int(action_type): return
	_battle_action_type_override = int(action_type)
	if is_node_ready() and card_data != null:
		action_icon.texture = _get_action_texture(action_type)
		_refresh_priority_label()
		_apply_action_layout(action_type)
		if _finish_controller != null: _finish_controller.refresh_badge_texture(action_icon)


func clear_battle_action_type() -> void:
	if _battle_action_type_override == -1: return
	_battle_action_type_override = -1
	if is_node_ready() and card_data != null:
		action_icon.texture = _get_action_texture(_get_display_action_type())
		_refresh_priority_label()
		_apply_action_layout(_get_display_action_type())
		if _finish_controller != null: _finish_controller.refresh_badge_texture(action_icon)


func set_battle_target_weight(target_weight: int) -> void:
	if _target_priority_preview == target_weight: return
	_target_priority_preview = target_weight
	if is_node_ready():
		_refresh_priority_label()


func clear_battle_target_weight() -> void:
	if _target_priority_preview == -1: return
	_target_priority_preview = -1
	if is_node_ready():
		_refresh_priority_label()


func set_battle_target_weight_display_enabled(enabled: bool) -> void:
	if _battle_target_weight_display_enabled == enabled: return
	_battle_target_weight_display_enabled = enabled
	if is_node_ready():
		_refresh_priority_label()


func _refresh_priority_label() -> void:
	if card_data == null:
		priority_label.visible = false
		return
	var action_type := _get_display_action_type()
	priority_label.text = str(
		_target_priority_preview
		if _target_priority_preview >= 0
		else CardData.get_base_target_priority_for_action(action_type)
	)
	priority_label.visible = (
		not _snapshot_mode
		and card_data.card_type == CardData.CardType.MINION
		and _mouse_hovered
		and not _battle_target_weight_display_enabled
	)


func _get_display_action_type() -> CardData.ActionType:
	return (
		_battle_action_type_override as CardData.ActionType
		if _battle_action_type_override >= 0
		else (_owned_card.resolved_action_type as CardData.ActionType if _owned_card != null and _owned_card.resolved_action_type >= 0 else card_data.action_type)
	)


func _animate_battle_number(
	key: StringName,
	from_value: float,
	to_value: float,
	apply_value: Callable,
	pulse_label: Control = null
) -> void:
	if not _set_battle_number_target(key, to_value):
		return
	_play_number_tween(key, from_value, to_value, apply_value, pulse_label)


func _play_number_tween(key: StringName, from_value: Variant, to_value: Variant, apply_value: Callable, pulse_label: Control) -> void:
	_kill_battle_number_tween(key)
	var already_displayed: bool = from_value.is_equal_approx(to_value) if from_value is Vector2 else is_equal_approx(from_value, to_value)
	if already_displayed:
		apply_value.call(to_value)
		return
	var duration := STAT_CHANGE_SECONDS if pulse_label != null else BATTLE_NUMBER_TWEEN_DURATION
	var tween := create_tween()
	if pulse_label != null:
		tween.set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_battle_number_tweens[key] = tween
	tween.tween_method(apply_value, from_value, to_value, duration)
	if pulse_label != null:
		pulse_label.pivot_offset = pulse_label.size * 0.5
		_stat_pulse_tweens[key] = tween
		tween.tween_property(pulse_label, "scale", Vector2.ONE * STAT_PULSE_SCALE, duration * 0.5)
		tween.tween_property(pulse_label, "scale", Vector2.ONE, duration * 0.5).set_delay(duration * 0.5)
	tween.finished.connect(func() -> void:
		if _battle_number_tweens.get(key) == tween:
			_battle_number_tweens.erase(key)
			_stat_pulse_tweens.erase(key)
	)


func _set_battle_number_target(key: StringName, target_value: float) -> bool:
	if (
		_battle_number_targets.has(key)
		and is_equal_approx(float(_battle_number_targets[key]), target_value)
	):
		return false
	_battle_number_targets[key] = target_value
	return true


func _kill_battle_number_tween(key: StringName) -> void:
	var tween := _battle_number_tweens.get(key) as Tween
	if tween != null and tween.is_valid():
		tween.kill()
	_battle_number_tweens.erase(key)
	_stat_pulse_tweens.erase(key)


func set_rune_pattern_highlights(
	rune_indices: Array[int],
	is_preview_highlight: bool = false,
	dim_preview_active_runes: bool = true
) -> void:
	if not is_preview_highlight and not rune_indices.is_empty():
		_start_active_rune_flow_if_needed()
	if (
		_highlighted_rune_indices == rune_indices
		and _rune_highlight_is_preview == is_preview_highlight
		and _dim_preview_active_runes == dim_preview_active_runes
	):
		return
	_highlighted_rune_indices.assign(rune_indices)
	_rune_highlight_is_preview = is_preview_highlight
	_dim_preview_active_runes = dim_preview_active_runes
	if is_node_ready():
		_refresh_runes()


func sync_revealed_rune_flow() -> void:
	# 刮开后新成牌的镭射符文直接接入当前相位，不等下一轮，也不重置其他卡的时钟。
	for index: int in _active_rune_join_cycles:
		if _display_rare_rune(index).get("level") == 3:
			_active_rune_join_cycles[index] = _get_global_flow_cycle()
	_update_active_rune_frames()


func set_battle_masked_runes(rune_indices: Array[int]) -> void:
	if _battle_masked_rune_indices == rune_indices:
		return
	_battle_masked_rune_indices.assign(rune_indices)
	if is_node_ready():
		_refresh_runes()


func clear_battle_masked_runes() -> void:
	if _battle_masked_rune_indices.is_empty():
		return
	_battle_masked_rune_indices.clear()
	if is_node_ready():
		_refresh_runes()


func set_battle_rune_element_overrides(overrides: Dictionary) -> void:
	if _battle_rune_element_overrides == overrides:
		return
	_battle_rune_element_overrides = overrides.duplicate(true)
	if is_node_ready():
		_refresh_runes()


func clear_battle_rune_element_overrides() -> void:
	if _battle_rune_element_overrides.is_empty():
		return
	_battle_rune_element_overrides.clear()
	if is_node_ready():
		_refresh_runes()


func set_battle_status_slot_states(
	spent_emblem_indices: Array[int],
	masked_wound_indices: Array[int]
) -> void:
	_battle_spent_emblem_slots.assign(spent_emblem_indices)
	_battle_masked_wound_slots.assign(masked_wound_indices)
	if is_node_ready():
		# OwnedCard可原位新增、升级或移除贴纸；是否需要更新由完整槽位签名判断。
		refresh_status_slots()


func get_battle_masked_rune_indices() -> Array[int]:
	return _battle_masked_rune_indices.duplicate()


## 仅给战场封印描底。原图标保持隐藏、无提示且不参与流光，未揭晓的底层符文不能透出。
func masked_rune_imprint(index: int) -> TextureRect:
	if index < 0 or index >= rune_row.get_child_count(): return null
	if index not in _battle_masked_rune_indices or not _is_display_rune_known(index):
		return null
	var slot := rune_row.get_child(index)
	if slot.get_child_count() == 0: return null
	return slot.get_child(0) as TextureRect


func get_highlighted_rune_indices() -> Array[int]:
	return _highlighted_rune_indices.duplicate()


func is_rune_highlight_preview() -> bool:
	return _rune_highlight_is_preview


func get_active_rune_animation_count() -> int:
	return _active_rune_icons.size()


func get_active_rune_animation_frame() -> int:
	return _active_rune_frame


static func has_active_rune_flow_started() -> bool:
	return _active_rune_flow_epoch_msec >= 0


static func reset_active_rune_flow() -> void:
	_active_rune_flow_epoch_msec = -1
	_active_rune_flow_cached_process_frame = -1
	_active_rune_flow_cached_elapsed_seconds = 0.0
	_active_rune_flow_initial_process_frame = -1


func is_rune_using_active_animation(slot_index: int) -> bool:
	# 稀有符文与超框符文静止时也使用图集，是否发光只看参与槽与同步周期。
	return _active_rune_icons.has(slot_index) and not is_rune_waiting_for_next_flow(slot_index)


func is_rune_scheduled_for_active_animation(slot_index: int) -> bool:
	return _active_rune_icons.has(slot_index)


func is_rune_waiting_for_next_flow(slot_index: int) -> bool:
	if not _active_rune_join_cycles.has(slot_index):
		return false
	return (
		_get_global_flow_cycle()
		< int(_active_rune_join_cycles[slot_index])
	)


# --- 卡面内容刷新 ---
func _refresh() -> void:
	if card_data == null:
		_show_empty_card()
		_refresh_owned_appearance()
		return

	_set_card_name(card_data.display_name)
	var display_action_type := _get_display_action_type()
	action_icon.texture = _get_action_texture(display_action_type)
	_refresh_action_value_text()
	_refresh_card_type_visuals()
	_refresh_vitals_text()
	_refresh_cooldown_text()
	_refresh_priority_label()
	_refresh_card_frame()
	_refresh_art()
	_refresh_race_icon()
	if card_data.id in LineupMarkers.MINIONS:
		for control: Control in [race_icon, action_icon, value_label, health_icon, health_label, armor_icon, armor_label, cooldown_icon, cooldown_label]:
			control.hide()
	_refresh_rune_row()
	refresh_status_slots()
	_refresh_owned_appearance()


func _create_status_slot_layer() -> void:
	_status_slot_layer = StatusSlotLayerScript.new() as Control
	_status_slot_layer.name = "StatusSlotLayer"
	_status_slot_layer.size = card_size
	_status_slot_layer.custom_minimum_size = card_size
	_status_slot_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_slot_layer.z_index = 12
	add_child(_status_slot_layer)


func refresh_status_slots() -> void:
	if not is_instance_valid(_status_slot_layer):
		return
	var is_minion := card_data != null and card_data.card_type == CardData.CardType.MINION
	# 先用当前布局与实装数据比较，变更后才分配槽位几何和快照。深复制可识别贴纸字典原位修改。
	var layout: Array = []
	if is_minion:
		layout = [card_data.id, card_data.rarity, card_data.wound_slot_count, card_data.emblem_slot_count,
			card_data.slot_layout, _owned_card.slot_layout if _owned_card != null else [],
			_owned_card != null and _owned_card.has_forbidden_layout()]
	var signature: Array = [
		card_data, _owned_card, layout,
		_owned_card.emblem_slots if _owned_card != null else [],
		_owned_card.wound_slots if _owned_card != null else [],
		_battle_spent_emblem_slots, _fusion_hidden_emblem_slot, _battle_masked_wound_slots,
	]
	if _has_status_slot_signature and _status_slot_signature == signature: return
	var definitions: Array[Dictionary] = []
	if is_minion:
		definitions = CardSlotLayout.get_slot_definitions(card_data, _owned_card)
	_status_slot_signature = signature.duplicate(true)
	_has_status_slot_signature = true
	_status_slot_layer.call("set_slot_source", card_data, _owned_card, definitions)
	_status_slot_layer.queue_redraw()
	if not is_minion:
		_status_slot_layer.visible = false
		return
	var wanted_slots: Dictionary = {}
	for definition: Dictionary in definitions:
		var kind := int(definition["kind"])
		var storage_index := int(definition["storage_index"])
		var states: Array[Dictionary] = []
		if _owned_card != null:
			states = (
				_owned_card.emblem_slots
				if kind == CardSlotLayout.Kind.EMBLEM
				else _owned_card.wound_slots
			)
		if storage_index < 0 or storage_index >= states.size():
			continue
		var slot_state := states[storage_index]
		if _service_stickers_detached and kind == CardSlotLayout.Kind.EMBLEM: continue
		var status_id := StringName(String(
			slot_state.get(
				"emblem_id" if kind == CardSlotLayout.Kind.EMBLEM else "wound_id",
				""
			)
		))
		if status_id.is_empty():
			continue
		var texture := StatusIndicatorStyle.get_texture(kind, status_id)
		if texture == null:
			continue
		var slot_name := "Status_%d" % int(definition["slot_index"])
		wanted_slots[slot_name] = {
			"kind": kind,
			"status_id": status_id,
			"texture": texture,
			"position": definition["position"],
			"alpha": 0.0 if kind == CardSlotLayout.Kind.EMBLEM and storage_index == _fusion_hidden_emblem_slot else (0.45 if kind == CardSlotLayout.Kind.EMBLEM and storage_index in _battle_spent_emblem_slots else (0.35 if kind == CardSlotLayout.Kind.WOUND and storage_index in _battle_masked_wound_slots else 1.0)),
		}
	for child: Node in _status_slot_layer.get_children():
		if not wanted_slots.has(String(child.name)):
			_status_slot_layer.remove_child(child)
			child.queue_free()
	for slot_name: String in wanted_slots:
		var visual := _status_slot_layer.get_node_or_null(NodePath(slot_name)) as TextureRect
		if visual == null:
			visual = StatusIndicatorStyle.create_visual(
				int(wanted_slots[slot_name]["kind"]),
				StringName(wanted_slots[slot_name]["status_id"])
			)
			visual.name = slot_name
			_status_slot_layer.add_child(visual)
		visual.texture = wanted_slots[slot_name]["texture"] as Texture2D
		visual.position = wanted_slots[slot_name]["position"] as Vector2
		visual.modulate.a = float(wanted_slots[slot_name]["alpha"])
	_status_slot_layer.visible = true
	if _finish_controller != null: _finish_controller.refresh_detail_outlines()


func set_fusion_hidden_emblem_slot(slot_index: int) -> void:
	_fusion_hidden_emblem_slot = slot_index
	refresh_status_slots()


func _refresh_action_value_text() -> void:
	if card_data == null or card_data.card_type != CardData.CardType.MINION:
		value_label.set_stat_format(Color.WHITE)
	if card_data == null:
		value_label.text = ""
		return
	if card_data.card_type in [CardData.CardType.SPELL, CardData.CardType.RESOURCE]:
		value_label.text = ""
		return
	if card_data.card_type == CardData.CardType.EQUIPMENT:
		var delta := EventPotionRules.equipment_display_deltas(card_data).x
		if _owned_card != null and EventPotionRules.mask_for(card_data) == 0:
			delta += roundi(_owned_card.get_equipment_growth(&"base_value"))
		action_icon.texture = EQUIPMENT_ACTION_INCREASE_TEXTURE if delta >= 0 else EQUIPMENT_ACTION_DECREASE_TEXTURE
		value_label.text = str(absi(delta))
		_set_control_rect(value_label, _get_action_value_position(value_label.text) + EQUIPMENT_ACTION_VALUE_OFFSET, value_label.get_rendered_size())
		return
	var current := (
		_battle_action_value
		if _battle_action_value_active
		else (
			_squad_action_preview
			if card_data.card_type == CardData.CardType.MINION and _squad_action_preview >= 0
			else (
				_solo_stats_squad.get_preview_action_value()
				if _solo_stats_squad != null
				else card_data.base_value
			)
		)
	)
	var baseline := _battle_stat_baselines.x if _battle_action_value_active and _battle_stat_baselines.x >= 0 else _squad_stat_baselines.x
	if baseline < 0:
		baseline = _solo_stats_squad.get_display_base_action(_solo_stats_squad.get_action_source()) if _solo_stats_squad != null else card_data.base_value
	_set_minion_stat(value_label, current, baseline)
	_apply_action_layout(_get_display_action_type())


func _refresh_vitals_text() -> void:
	if card_data == null or card_data.card_type != CardData.CardType.MINION:
		health_label.set_stat_format(Color.WHITE)
		armor_label.set_stat_format(Color.WHITE)
	if card_data == null:
		health_label.text = ""
		armor_label.text = ""
		return
	if card_data.card_type == CardData.CardType.SPELL:
		health_label.text = "∞" if card_data.spell_durability_unlimited else str(_get_display_spell_durability())
		_layout_vitals_numbers()
		armor_label.text = ""
		return
	if card_data.card_type == CardData.CardType.RESOURCE:
		health_label.text = str(card_data.max_health)
		armor_label.text = ""
		_layout_vitals_numbers()
		return
	if card_data.card_type == CardData.CardType.EQUIPMENT:
		var deltas := EventPotionRules.equipment_display_deltas(card_data)
		if _owned_card != null and EventPotionRules.mask_for(card_data) == 0:
			deltas.y += roundi(_owned_card.get_equipment_growth(&"max_health"))
		health_label.text = str(deltas.y)
		armor_label.text = str(deltas.z)
		_layout_vitals_numbers()
		return
	var health_value := _squad_health_preview
	var armor_value := _squad_armor_preview
	var health_base := _squad_stat_baselines.y
	var armor_base := _squad_stat_baselines.z
	if _battle_vitals_active:
		health_value = _battle_current_health
		armor_value = _battle_current_armor
		if _battle_stat_baselines.y >= 0: health_base = _battle_stat_baselines.y
		if _battle_stat_baselines.z >= 0: armor_base = _battle_stat_baselines.z
	if health_value < 0: health_value = _solo_stats_squad.get_effective_max_health() if _solo_stats_squad != null else card_data.max_health
	if armor_value < 0: armor_value = _solo_stats_squad.get_effective_base_armor() if _solo_stats_squad != null else card_data.armor
	if health_base < 0: health_base = _solo_stats_squad.get_display_base_health(_solo_stats_squad.get_vitals_source(), _solo_stats_squad.get_visible_rune_stat_bonus(OwnedCard.STAT_MAX_HEALTH)) if _solo_stats_squad != null else card_data.max_health
	if armor_base < 0: armor_base = _solo_stats_squad.get_display_base_armor(_solo_stats_squad.get_vitals_source(), _solo_stats_squad.get_visible_rune_stat_bonus(OwnedCard.STAT_BASE_ARMOR)) if _solo_stats_squad != null else card_data.armor
	_set_minion_stat(health_label, health_value, health_base)
	_set_minion_stat(armor_label, armor_value, armor_base)
	_layout_vitals_numbers()


func _set_minion_stat(label: RuneNumberDisplay, current: int, baseline: int) -> void:
	var difference := current - baseline
	label.text = str(current)
	var color := _get_stat_color(difference)
	if _show_inspection_stat_breakdown and difference != 0:
		label.set_stat_format(color, str(baseline), str(absi(difference)), difference > 0)
	else:
		label.set_stat_format(color)


static func _get_stat_color(difference: float) -> Color:
	if is_zero_approx(difference): return Color.WHITE
	return RuneNumberDisplay.STAT_GAIN_COLOR if difference > 0.0 else RuneNumberDisplay.STAT_LOSS_COLOR


func _refresh_cooldown_text() -> void:
	if not _show_inspection_stat_breakdown or card_data == null or card_data.card_type != CardData.CardType.MINION:
		cooldown_label.set_stat_format(Color.WHITE)
	if card_data == null:
		cooldown_label.text = ""
		return
	if card_data.card_type in [CardData.CardType.SPELL, CardData.CardType.RESOURCE]:
		cooldown_label.text = ""
		return
	if card_data.card_type == CardData.CardType.EQUIPMENT:
		var layers := EventPotionRules.equipment_display_deltas(card_data).w
		cooldown_label.text = ("+" if layers > 0 else "-" if layers < 0 else "") + str(absi(layers))
		cooldown_icon.tooltip_text = "热诚 %s：每层改变5%%普通行动冷却速度" % cooldown_label.text
	else:
		var seconds := card_data.cooldown_seconds
		if _battle_cooldown_active:
			seconds = _battle_remaining_cooldown
		elif _squad_cooldown_preview >= 0.0:
			seconds = _squad_cooldown_preview
		elif _solo_stats_squad != null:
			seconds = _solo_stats_squad.get_preview_action_interval()
		cooldown_label.text = format_cooldown_seconds(seconds)
		if _show_inspection_stat_breakdown:
			var base_text := format_cooldown_seconds(card_data.cooldown_seconds)
			var difference := cooldown_label.text.to_float() - base_text.to_float()
			if _battle_cooldown_active or is_zero_approx(difference):
				cooldown_label.set_stat_format(Color.WHITE)
			else:
				cooldown_label.set_stat_format(_get_stat_color(-difference), base_text.trim_suffix(".0"), format_cooldown_seconds(absf(difference)).trim_suffix(".0"), difference > 0.0)
		cooldown_icon.tooltip_text = ""
	var number_position := COOLDOWN_VALUE_POSITION
	if card_data.card_type == CardData.CardType.EQUIPMENT:
		number_position = EQUIPMENT_ZEAL_VALUE_POSITION
		if cooldown_label.text == "0": number_position += ZEAL_ZERO_VALUE_OFFSET
	_layout_stat_number(cooldown_label, number_position, INSPECTION_COOLDOWN_SIGN)


static func format_cooldown_seconds(seconds: float) -> String:
	if seconds >= 10.0:
		return str(floori(minf(seconds, BattleRules.MAXIMUM_ACTION_INTERVAL_SECONDS)))
	# 显示层向上保留一位小数；减去极小误差，避免精确 3.0 因浮点误差显示 3.1。
	var tenths := clampi(
		ceili(maxf(seconds, 0.0) * 10.0 - 0.0001),
		0,
		int(CardData.MAXIMUM_COOLDOWN_SECONDS * 10.0)
	)
	return "%d.%d" % [tenths / 10, tenths % 10]


func _refresh_rune_row() -> void:
	rune_row.visible = card_data.card_type == CardData.CardType.MINION
	if rune_row.visible: _refresh_runes()


func _show_empty_card() -> void:
	if is_instance_valid(_status_slot_layer):
		_status_slot_layer.visible = false
	_active_rune_icons.clear()
	_active_rune_join_cycles.clear()
	_rune_scrape_cover_icons.clear()
	_rune_scrape_mask_textures.clear()
	_sync_visual_processing()
	_set_card_name("空卡牌")
	name_label.show()
	action_icon.texture = null
	card_name_frame.visible = false
	card_frame.texture = null
	card_frame.visible = false
	if _overframe_outline != null: _overframe_outline.hide()
	art_background.texture = null
	art_background.visible = false
	art_texture.texture = null
	art_texture.visible = false
	art_label.visible = true
	race_icon.texture = null
	race_icon.visible = false
	value_label.text = ""
	health_label.text = ""
	armor_label.text = ""
	cooldown_label.text = ""
	priority_label.text = "-"
	action_icon.visible = false
	value_label.visible = false
	health_icon.visible = false
	health_label.visible = false
	armor_icon.visible = false
	armor_label.visible = false
	cooldown_icon.visible = false
	cooldown_label.visible = false
	priority_label.visible = false
	rune_row.visible = false
	rune_row.modulate.a = 1.0


func _refresh_art() -> void:
	art_background.texture = card_data.get_background_texture()
	_apply_background_offset()
	art_background.visible = art_background.texture != null
	art_texture.texture = card_data.art_texture
	_refresh_art_tint()
	art_texture.visible = card_data.art_texture != null
	_apply_art_offset()
	art_label.visible = (
		card_data.art_texture == null
		and art_background.texture == null
	)


func _refresh_art_tint() -> void:
	art_texture.modulate = Color(0.62, 1.0, 0.62) if card_data.id == &"sour_beer_mug" else Color.WHITE # 酸啤酒杯使用绿色滤镜
	var equipment_tint := TEMPORARY_EQUIPMENT_TINT if _owned_card != null and _owned_card.is_temporary_equipment() else Color.WHITE
	art_texture.modulate *= equipment_tint
	art_background.self_modulate = equipment_tint
	# Hard Light 对纯白源像素的结果恒为白；直接用白色和该透明度即可等价合成。
	card_frame.self_modulate = Color(1.0, 1.0, 1.0, OVERFRAME_FRAME_ALPHA) if card_frame.texture == OVERFRAME_TEXTURE else equipment_tint
	card_name_frame.self_modulate = equipment_tint


func _set_card_name(display_name: String) -> void:
	name_label.text = display_name
	var name_font := name_label.get_theme_font("font")
	var profile := TextDisplaySettings.get_name_profile()
	var fitted_size := int(profile.get("size", TextDisplaySettings.NAME_FONT_SIZE))
	while bool(profile.get("fit", true)) and fitted_size > title_font_min_size:
		var text_size := name_font.get_string_size(
			display_name,
			HORIZONTAL_ALIGNMENT_CENTER,
			-1.0,
			fitted_size
		)
		if text_size.x <= title_area_size.x: break
		fitted_size -= 1
	name_label.add_theme_font_size_override("font_size", fitted_size)
	_layout_name_label()


func _layout_name_label() -> void:
	var profile := TextDisplaySettings.get_name_profile()
	var label_height := maxf(
		title_area_size.y,
		name_label.get_theme_font("font").get_height(name_label.get_theme_font_size("font_size"))
		if not profile.is_empty() else name_label.get_combined_minimum_size().y
	)
	_set_control_rect(
		name_label,
		Vector2(0, floorf((title_area_size.y - label_height) * 0.5) + float(profile.get("offset", 0))),
		Vector2(title_area_size.x, label_height)
	)


func _apply_background_offset() -> void:
	if art_background.texture == null: return
	var pixels := art_background.texture.get_size()
	var overframe := card_frame.texture == OVERFRAME_TEXTURE
	var centered := ((art_panel.size - pixels) * 0.5).floor()
	if card_data.uses_overframe_background(overframe):
		# 先按超框窗口在卡面上定位，再减掉当前裁切窗口的起点，得到背景在窗口内的坐标。
		centered = OVERFRAME_FRAME_INSET + ((OVERFRAME_TEXTURE.get_size() - pixels) * 0.5).floor() - art_panel.position
	_set_control_rect(art_background, centered + Vector2(card_data.get_background_offset(card_data.background_style, overframe)), pixels)


func _apply_art_offset() -> void:
	if art_texture.texture == null:
		return

	var texture_size := art_texture.texture.get_size()
	var centered_position := Vector2(
		floori((art_area_size.x - texture_size.x) * 0.5),
		floori((art_area_size.y - texture_size.y) * 0.5)
	)
	var offset := card_data.get_art_offset_for_finish(_owned_card.get_art_finish_key()) if _owned_card != null else card_data.art_offset
	var origin := art_area_position - art_panel.position + centered_position + Vector2(offset)
	# 关于裁切窗口中心对称，原图超出窗口时仍显示同一段立绘。
	if art_texture.flip_h:
		origin.x = art_panel.size.x - origin.x - texture_size.x
	_set_control_rect(art_texture, origin, texture_size)


func set_art_mirrored(mirrored: bool) -> void:
	if not is_node_ready() or art_texture.flip_h == mirrored:
		return
	art_texture.flip_h = mirrored
	_apply_art_offset()


func _refresh_card_frame(overframe: bool = false) -> void:
	if card_data == null: return
	var rune_finish_changed := card_data.card_type == CardData.CardType.MINION and (card_frame.texture == OVERFRAME_TEXTURE) != overframe
	name_label.visible = not overframe
	card_name_frame.visible = not overframe
	race_icon.visible = race_icon.texture != null and (not overframe or card_data.card_type != CardData.CardType.MINION)
	var frame_position := Vector2.ZERO
	var frame_size := card_size
	var window_position := art_area_position
	var window_size := art_area_size
	if overframe:
		card_frame.texture = OVERFRAME_TEXTURE
		if _overframe_outline == null:
			_overframe_outline = TextureRect.new()
			_overframe_outline.name = "OverframeOutline"
			_overframe_outline.texture = _get_overframe_outline_texture()
			_overframe_outline.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_overframe_outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_overframe_outline.z_index = card_frame.z_index
			add_child(_overframe_outline)
		frame_position = OVERFRAME_FRAME_INSET
		frame_size = Vector2(OVERFRAME_TEXTURE.get_size())
		window_position = frame_position
		window_size = frame_size
	elif card_data.card_type != CardData.CardType.MINION:
		var rarity := int(card_data.rarity)
		if not _non_minion_frames.has(rarity):
			var region := Rect2i(Vector2i(NON_MINION_FRAME_X[rarity], 0), NON_MINION_FRAME_SIZE)
			# 提取成独立纹理后，现有闪纹材质仍按每张卡的完整 0～1 UV 取样。
			_non_minion_frames[rarity] = ImageTexture.create_from_image(NON_MINION_FRAME_ATLAS.get_image().get_region(region))
		card_frame.texture = _non_minion_frames[rarity]
		window_size.y = maxf(window_size.y, NON_MINION_ART_BOTTOM - window_position.y)
	else:
		card_frame.texture = load("res://assets/card_frames/card_frame_%s.png" % card_data.get_rarity_asset_key()) as Texture2D
	if card_frame.position != frame_position or card_frame.size != frame_size:
		_set_control_rect(card_frame, frame_position, frame_size)
	card_frame.visible = card_frame.texture != null
	if _overframe_outline != null: _overframe_outline.visible = overframe
	if art_panel.position != window_position or art_panel.size != window_size:
		_set_control_rect(art_panel, window_position, window_size)
		_set_control_rect(art_content, Vector2.ZERO, window_size)
		_apply_background_offset()
		_set_control_rect(art_label, art_area_position - window_position, art_area_size)
		_apply_art_offset()
	_refresh_art_tint()
	if rune_finish_changed: _refresh_runes()


static func _get_overframe_outline_texture() -> ImageTexture:
	if _overframe_outline_texture == null:
		# 普通卡各品级共用这一圈黑色轮廓，提取一次即可供所有超框卡使用。
		var source := OVERFRAME_OUTLINE_SOURCE.get_image()
		var outline := Image.create_empty(source.get_width(), source.get_height(), false, Image.FORMAT_RGBA8)
		for y: int in source.get_height():
			for x: int in source.get_width():
				if source.get_pixel(x, y) == Color.BLACK:
					outline.set_pixel(x, y, Color.BLACK)
		_overframe_outline_texture = ImageTexture.create_from_image(outline)
	return _overframe_outline_texture


static func _get_identity_texture(definition: CardData) -> Texture2D:
	match definition.card_type:
		CardData.CardType.RESOURCE:
			return ResourceIndicatorStyle.get_card_type_texture(definition.rarity, int(definition.resource_type))
		CardData.CardType.SPELL:
			return _make_raw_atlas_texture(SPELL_TYPE_ATLAS, _get_spell_type_region(definition.spell_type, definition.rarity))
		CardData.CardType.EQUIPMENT:
			return _make_raw_atlas_texture(EQUIPMENT_TYPE_ATLAS, _get_equipment_type_region(definition.equipment_type, definition.rarity))
		CardData.CardType.MINION:
			var key := definition.get_race_asset_key()
			if key.is_empty(): return null
			var texture := load("res://assets/races/%s/race_%s_%s.png" % [key, key, definition.get_rarity_asset_key()]) as Texture2D
			if definition.race_type == CardData.RaceType.CONSTRUCT:
				return _make_raw_atlas_texture(texture, CONSTRUCT_IDENTITY_REGION)
			return texture
	return null


func _refresh_race_icon() -> void:
	race_icon.texture = _get_identity_texture(card_data)
	race_icon.visible = race_icon.texture != null
	if not race_icon.visible: return
	_set_centered_identity_icon(race_icon.texture.get_size())
	var identity_name: String
	match card_data.card_type:
		CardData.CardType.RESOURCE: identity_name = card_data.get_resource_type_name()
		CardData.CardType.SPELL: identity_name = card_data.get_spell_type_name()
		CardData.CardType.EQUIPMENT: identity_name = card_data.get_equipment_type_name()
		CardData.CardType.MINION: identity_name = card_data.get_race_name()
	race_icon.tooltip_text = "%s · 稀有度 %s" % [identity_name, card_data.get_rarity_name()]


func _refresh_card_type_visuals() -> void:
	# 共用随从节点：非随从只替换左上/中央身份图标，不复制第二套 CardView。
	var shows_zeal := card_data.card_type == CardData.CardType.EQUIPMENT
	cooldown_icon.texture = ZEAL_TEXTURE if shows_zeal else COOLDOWN_HOURGLASS_TEXTURE
	_set_control_rect(
		cooldown_icon,
		EQUIPMENT_ZEAL_POSITION if shows_zeal else cooldown_icon_position,
		ZEAL_TEXTURE.get_size() if shows_zeal else cooldown_icon_size
	)
	var shows_durability := card_data.card_type == CardData.CardType.SPELL
	health_icon.texture = SPELL_DURABILITY_TEXTURE if shows_durability else HEALTH_TEXTURE
	var health_position := health_icon_position
	if shows_durability:
		health_position = SPELL_DURABILITY_POSITION
	elif shows_zeal:
		health_position = EQUIPMENT_HEALTH_POSITION
	_set_control_rect(
		health_icon,
		health_position,
		SPELL_DURABILITY_TEXTURE.get_size() if shows_durability else health_badge_size
	)
	_set_control_rect(armor_icon, EQUIPMENT_ARMOR_POSITION if shows_zeal else armor_icon_position, armor_badge_size)
	action_icon.visible = true
	value_label.visible = true
	health_icon.visible = true
	health_label.visible = true
	armor_icon.visible = true
	armor_label.visible = true
	cooldown_icon.visible = true
	cooldown_label.visible = true
	priority_label.visible = false
	if card_data.card_type == CardData.CardType.SPELL:
		var trigger_column := SpellPreparationIconStyle.source_column_for_trigger(
			card_data.spell_trigger_kind
		)
		if trigger_column >= 0:
			var trigger_region := SpellPreparationIconStyle.get_icon_region(
				trigger_column, card_data.rarity
			)
			action_icon.texture = _make_raw_atlas_texture(
				SpellPreparationIconStyle.ICON_ATLAS, trigger_region
			)
			_set_control_rect(action_icon, _get_spell_badge_position(), trigger_region.size)
		else:
			action_icon.texture = _make_raw_atlas_texture(
				SPELL_RARITY_BADGE_TEXTURE,
				SPELL_RARITY_BADGE_REGIONS[card_data.rarity]
			)
			_set_control_rect(action_icon, SPELL_RARITY_BADGE_POSITION, SPELL_RARITY_BADGE_SIZE)
		value_label.text = ""
		value_label.visible = false
		health_icon.visible = true
		health_label.visible = true
		armor_icon.visible = false
		armor_label.visible = false
		cooldown_icon.visible = false
		cooldown_label.visible = false
	elif card_data.card_type == CardData.CardType.RESOURCE:
		action_icon.texture = _make_raw_atlas_texture(
			ResourceIndicatorStyle.BADGE_ATLAS,
			ResourceIndicatorStyle.get_badge_region(card_data.rarity)
		)
		_set_control_rect(action_icon, RESOURCE_BADGE_POSITION, RESOURCE_BADGE_SIZE)
		value_label.visible = false
		armor_icon.visible = false
		armor_label.visible = false
		cooldown_icon.visible = false
		cooldown_label.visible = false
	elif card_data.card_type == CardData.CardType.EQUIPMENT:
		_set_control_rect(
			action_icon,
			EQUIPMENT_ACTION_POSITION,
			EQUIPMENT_ACTION_SIZE
		)
	else:
		_apply_action_layout(_get_display_action_type())
		priority_label.visible = false


static func _make_raw_atlas_texture(atlas: Texture2D, region: Rect2) -> AtlasTexture:
	var atlas_texture := AtlasTexture.new()
	atlas_texture.atlas = atlas
	atlas_texture.region = region
	return atlas_texture


func _get_spell_badge_position() -> Vector2:
	var icon_size := _get_spell_trigger_region().size
	return SPELL_RARITY_BADGE_POSITION + SPELL_RARITY_BADGE_SIZE * 0.5 - icon_size * 0.5


func _get_spell_trigger_region() -> Rect2:
	var trigger_column := SpellPreparationIconStyle.source_column_for_trigger(
		card_data.spell_trigger_kind
	)
	return SpellPreparationIconStyle.get_icon_region(
		trigger_column, card_data.rarity
	)


static func _get_spell_type_region(
	spell_type: CardData.SpellType,
	rarity: CardData.Rarity,
) -> Rect2:
	var visual_column := CardData.Rarity.V - rarity # 原图从左到右为 V 到 I
	var icon_row := CardData.SpellType.SUMMON if spell_type == CardData.SpellType.ELEMENT else spell_type
	return Rect2(
		SPELL_TYPE_ATLAS_X[visual_column],
		SPELL_TYPE_ATLAS_Y[icon_row],
		SPELL_TYPE_ATLAS_W[visual_column],
		SPELL_TYPE_ATLAS_H[icon_row],
	)


static func _get_equipment_type_region(
	equipment_type: CardData.EquipmentType,
	rarity: CardData.Rarity,
) -> Rect2:
	const COLUMNS := [4, 0, 1, 2, 3] # 原图最右列为 I，左起依次为 II 到 V
	var visual_column: int = COLUMNS[rarity]
	return Rect2(
		EQUIPMENT_TYPE_ATLAS_X[visual_column],
		EQUIPMENT_TYPE_ATLAS_Y[equipment_type],
		EQUIPMENT_TYPE_ATLAS_W[visual_column],
		EQUIPMENT_TYPE_ATLAS_H[equipment_type],
	)


func _set_centered_identity_icon(icon_size: Vector2) -> void:
	if card_data.card_type != CardData.CardType.MINION:
		_set_control_rect(race_icon, _get_non_minion_identity_position(icon_size), icon_size)
		return
	_set_control_rect(
		race_icon,
		Vector2(
			race_center_pixel.x - floori(icon_size.x * 0.5),
			race_center_pixel.y - floori(icon_size.y * 0.5)
		),
		icon_size
	)


func _get_non_minion_identity_position(icon_size: Vector2) -> Vector2:
	return Vector2(floorf((card_size.x - icon_size.x) * 0.5), card_size.y - icon_size.y - NON_MINION_IDENTITY_BOTTOM_INSET)


func _refresh_runes() -> void:
	if card_data == null or card_data.card_type != CardData.CardType.MINION:
		_active_rune_icons.clear()
		_active_rune_join_cycles.clear()
		_sync_visual_processing()
		rune_row.visible = false
		return
	var previous_join_cycles := _active_rune_join_cycles.duplicate()
	_active_rune_icons.clear()
	_active_rune_join_cycles.clear()
	_active_rune_frame = -1
	_rune_scrape_cover_icons.clear()
	_rune_scrape_mask_textures.clear()
	for child: Node in rune_row.get_children():
		rune_row.remove_child(child)
		child.free()
	var current_cycle := _get_global_flow_cycle()
	var joins_initial_cycle := (
		has_active_rune_flow_started()
		and Engine.get_process_frames() == _active_rune_flow_initial_process_frame
	)
	for slot_index: int in 3:
		var rune_slot := _create_rune_slot()
		rune_row.add_child(rune_slot)
		if slot_index < card_data.runes.size():
			var has_visible_element := _is_display_rune_known(slot_index)
			var sticker_id := _rune_sticker_id(slot_index)
			var rune := _get_display_rune_element(slot_index)
			var is_masked := _battle_masked_rune_indices.has(slot_index)
			var is_active := _highlighted_rune_indices.has(slot_index) and not is_masked and has_visible_element
			var join_cycle: int = -1
			if is_active:
				join_cycle = (
					current_cycle
					if _rune_highlight_is_preview or joins_initial_cycle
					else int(previous_join_cycles.get(
						slot_index,
						current_cycle + 1
					))
				)
				_active_rune_join_cycles[slot_index] = join_cycle
			var rune_icon := _create_rune_icon(rune, slot_index, is_active)
			var show_under_cover := (
				_owned_card != null
				and not has_visible_element
				and sticker_id.is_empty()
				and not is_masked
			)
			rune_icon.visible = (has_visible_element or show_under_cover) and not is_masked
			if not has_visible_element:
				rune_icon.tooltip_text = ""
			if not sticker_id.is_empty():
				rune_icon.texture = RuneStickerStyle.get_texture_by_id(_get_rune_sticker_display_id(slot_index))
				rune_icon.size = Vector2(27, 27)
				rune_icon.custom_minimum_size = Vector2(27, 27)
				rune_icon.position = (rune_slot_size - Vector2(27, 27)) * 0.5
			rune_slot.add_child(rune_icon)
			if show_under_cover:
				_create_rune_reveal_cover(rune_slot, slot_index, rune_icon)
			if is_active:
				_active_rune_icons[slot_index] = rune_icon
	_update_active_rune_frames()
	_sync_visual_processing()
	if _finish_controller != null: _finish_controller.refresh_detail_outlines()


func refresh_rune_scrape_cover(index: int) -> void:
	var cover_value: Variant = _rune_scrape_cover_icons.get(index)
	if not is_instance_valid(cover_value) or _owned_card == null:
		return
	var image := RuneRevealCoverStyleScript.create_mask_image(
		_owned_card.get_rune_scrape_mask_bytes(index)
	)
	var stored_texture := _rune_scrape_mask_textures.get(index) as ImageTexture
	if stored_texture == null:
		return
	if stored_texture == RuneRevealCoverStyleScript.get_empty_mask_texture():
		# 首次刮除后才分配独立遮罩，不能更新其他槽共用的空纹理或材质。
		stored_texture = ImageTexture.create_from_image(image)
		_rune_scrape_mask_textures[index] = stored_texture
		var cover := cover_value as TextureRect
		if card_frame.texture == OVERFRAME_TEXTURE:
			(cover.material as ShaderMaterial).set_shader_parameter("scrape_mask", stored_texture)
		else:
			cover.material = RuneRevealCoverStyleScript.create_material(stored_texture)
		var rune_icon := cover.get_parent().get_child(0) as TextureRect
		rune_icon.material = RuneRevealCoverStyleScript.create_material(stored_texture, true)
		_attach_rune_cut_light(index, rune_icon, cover, stored_texture)
	else:
		stored_texture.update(image)


func _rune_cover_texture() -> Texture2D:
	if card_frame.texture == OVERFRAME_TEXTURE:
		return RuneRevealCoverStyleScript.get_overframe_cover_texture()
	return RuneRevealCoverStyleScript.get_cover_texture(int(card_data.rarity))


func _create_rune_reveal_cover(slot: Control, index: int, rune_icon: TextureRect) -> void:
	var cover := TextureRect.new()
	cover.name = "RuneRevealCover"
	cover.position = (rune_slot_size - Vector2(RuneRevealCoverStyleScript.SIZE, RuneRevealCoverStyleScript.SIZE)) * 0.5
	cover.size = Vector2(RuneRevealCoverStyleScript.SIZE, RuneRevealCoverStyleScript.SIZE)
	cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cover.stretch_mode = TextureRect.STRETCH_KEEP
	cover.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var overframe := card_frame.texture == OVERFRAME_TEXTURE
	cover.texture = _rune_cover_texture()
	var mask_texture := RuneRevealCoverStyleScript.create_mask_texture(_owned_card.get_rune_scrape_mask_bytes(index))
	cover.material = (
		RuneRevealCoverStyleScript.create_overframe_cover_material(mask_texture, _finish_pointer_force)
		if overframe else RuneRevealCoverStyleScript.create_material(mask_texture)
	)
	# 底层元素只在已擦除像素处绘制；整卡虚化和效果淡出不会透出未揭晓内容。
	rune_icon.material = RuneRevealCoverStyleScript.create_material(mask_texture, true)
	slot.add_child(cover)
	_rune_scrape_cover_icons[index] = cover
	_rune_scrape_mask_textures[index] = mask_texture
	if mask_texture != RuneRevealCoverStyleScript.get_empty_mask_texture():
		_attach_rune_cut_light(index, rune_icon, cover, mask_texture)


func _attach_rune_cut_light(index: int, icon: TextureRect, cover: TextureRect, mask: Texture2D) -> void:
	if _display_rare_rune(index).get("level") == 3:
		RuneScrapeLight.new(icon.texture).follow_cut(cover, mask)


func play_rune_reveal(index: int, scraped: PackedByteArray, coating: Image, seconds: float) -> int:
	var center := get_rune_slot_rect(index).get_center()
	# 挂在卡面上，多个槽同时收刀时，刷新符文行不会中断先前的碎裂。
	var shards := RuneCoverShatter.new()
	shards.name = "RuneCoverShatter%d" % index
	add_child(shards)
	shards.play(center, coating, scraped)
	var level := int(_display_rare_rune(index).get("level", 1))
	if level >= 2:
		var icon := rune_row.get_child(index).get_child(0) as TextureRect
		var light := RuneScrapeLight.new(icon.texture)
		add_child(light)
		light.burst(center, seconds, level)
	return level


# --- 符文纹理与全局流光时间轴 ---
func _create_rune_slot() -> Control:
	var slot := Control.new()
	slot.custom_minimum_size = rune_slot_size
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return slot


func _create_rune_icon(
	rune: CardData.ElementType, slot_index: int, is_active: bool
) -> TextureRect:
	var icon := TextureRect.new()
	icon.position = (rune_slot_size - rune_icon_size) * 0.5
	icon.custom_minimum_size = rune_icon_size
	icon.size = rune_icon_size
	var rare := _display_rare_rune(slot_index)
	if not rare.is_empty():
		icon.texture = RareRuneStyle.texture(RareRuneStyle.NAMES.find(rare.name), _rune_column(rune))
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if is_active:
			icon.material = RareRuneStyle.flow_material(rare.level)
	elif is_active and not is_rune_waiting_for_next_flow(slot_index):
		icon.texture = _create_active_rune_atlas(rune)
	else:
		icon.texture = _get_rune_texture(rune)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.modulate.a = (
		PREVIEW_ACTIVE_RUNE_ALPHA
		if (
			is_active
			and _rune_highlight_is_preview
			and _dim_preview_active_runes
		)
		else 1.0
	)
	icon.tooltip_text = _rune_label(rune, rare)
	return icon


func _create_active_rune_atlas(
	rune: CardData.ElementType
) -> AtlasTexture:
	var sheet := OVERFRAME_RUNE_FRAMES[0] if card_frame.texture == OVERFRAME_TEXTURE else RUNE_ACTIVE_FLOW_SHEET
	return _create_rune_atlas(sheet, rune)


func _create_rune_atlas(sheet: Texture2D, rune: CardData.ElementType) -> AtlasTexture:
	var atlas_texture := AtlasTexture.new()
	atlas_texture.atlas = sheet
	atlas_texture.region = Rect2(
		_rune_column(rune) * ACTIVE_RUNE_SHEET_COLUMN_STEP,
		0.0,
		rune_icon_size.x,
		rune_icon_size.y
	)
	return atlas_texture


func _rune_column(rune: CardData.ElementType) -> int:
	return maxi(RuneStickerStyle.RUNE_ELEMENTS.find(rune), 0)


func _update_active_rune_frames() -> void:
	if _active_rune_icons.is_empty():
		return
	var elapsed_seconds := _get_global_flow_elapsed_seconds()
	var current_cycle := floori(
		elapsed_seconds / ACTIVE_RUNE_CYCLE_SECONDS
	)
	var effect_elapsed_seconds := (
		elapsed_seconds + _get_active_rune_start_phase_seconds()
	)
	var cycle_time := fposmod(
		effect_elapsed_seconds,
		ACTIVE_RUNE_CYCLE_SECONDS
	)
	var current_frame := _get_flow_frame_at_time(cycle_time)
	_active_rune_frame = current_frame
	var frame_y := float(current_frame) * rune_icon_size.y
	var overframe := card_frame.texture == OVERFRAME_TEXTURE
	for slot_value: Variant in _active_rune_icons.keys():
		var slot_index := int(slot_value)
		var rune_icon := _active_rune_icons[slot_index] as TextureRect
		var join_cycle := int(_active_rune_join_cycles[slot_index])
		var sticker_id := _rune_sticker_id(slot_index)
		if not sticker_id.is_empty():
			var display_id := _get_rune_sticker_display_id(slot_index)
			rune_icon.texture = RuneStickerStyle.get_frame_by_id(display_id, cycle_time / ACTIVE_RUNE_CYCLE_SECONDS) if current_cycle >= join_cycle else RuneStickerStyle.get_texture_by_id(display_id)
			continue
		var material := rune_icon.material as ShaderMaterial
		if material != null and material.shader == RareRuneStyle.FLOW:
			if current_cycle >= join_cycle:
				var phase := cycle_time / ACTIVE_RUNE_CYCLE_SECONDS if material.get_shader_parameter("holographic") else float(current_frame)
				material.set_shader_parameter("phase", phase)
			continue
		if current_cycle < join_cycle:
			if overframe:
				var idle_atlas := rune_icon.texture as AtlasTexture
				if idle_atlas.atlas != OVERFRAME_RUNE_IDLE_SHEET: idle_atlas.atlas = OVERFRAME_RUNE_IDLE_SHEET
			elif rune_icon.texture is AtlasTexture:
				rune_icon.texture = _get_rune_texture(
					_get_display_rune_element(slot_index)
				)
			continue
		if not rune_icon.texture is AtlasTexture:
			rune_icon.texture = _create_active_rune_atlas(
				_get_display_rune_element(slot_index)
			)
		var atlas_texture := rune_icon.texture as AtlasTexture
		if overframe:
			if atlas_texture.atlas != OVERFRAME_RUNE_FRAMES[current_frame]: atlas_texture.atlas = OVERFRAME_RUNE_FRAMES[current_frame]
			continue
		var region := atlas_texture.region
		region.position.y = frame_y
		atlas_texture.region = region


func _get_global_flow_elapsed_seconds() -> float:
	if _active_rune_flow_epoch_msec < 0:
		return 0.0
	var process_frame := Engine.get_process_frames()
	if process_frame != _active_rune_flow_cached_process_frame:
		_active_rune_flow_cached_process_frame = process_frame
		_active_rune_flow_cached_elapsed_seconds = float(
			Time.get_ticks_msec() - _active_rune_flow_epoch_msec
		) / 1000.0
	return _active_rune_flow_cached_elapsed_seconds


static func _start_active_rune_flow_if_needed() -> void:
	if _active_rune_flow_epoch_msec >= 0:
		return
	_active_rune_flow_epoch_msec = Time.get_ticks_msec()
	_active_rune_flow_cached_process_frame = -1
	_active_rune_flow_cached_elapsed_seconds = 0.0
	_active_rune_flow_initial_process_frame = Engine.get_process_frames()


func _get_global_flow_cycle() -> int:
	return floori(
		_get_global_flow_elapsed_seconds() / ACTIVE_RUNE_CYCLE_SECONDS
	)


func _get_active_rune_start_phase_seconds() -> float:
	return fposmod(
		ACTIVE_RUNE_START_PHASE_SECONDS,
		ACTIVE_RUNE_CYCLE_SECONDS
	)


func _get_flow_frame_at_time(cycle_time: float) -> int:
	var source_cycle_seconds: float = 0.0
	for frame_seconds: float in ACTIVE_RUNE_FRAME_SECONDS:
		source_cycle_seconds += frame_seconds
	var normalized_progress := (
		fposmod(cycle_time, ACTIVE_RUNE_CYCLE_SECONDS)
		/ ACTIVE_RUNE_CYCLE_SECONDS
	)
	var source_cycle_time := normalized_progress * source_cycle_seconds
	var accumulated_seconds: float = 0.0
	for frame_index: int in ACTIVE_RUNE_FRAME_COUNT:
		accumulated_seconds += ACTIVE_RUNE_FRAME_SECONDS[frame_index]
		if source_cycle_time < accumulated_seconds:
			return frame_index
	return ACTIVE_RUNE_FRAME_COUNT - 1


func _get_rune_texture(rune: CardData.ElementType) -> Texture2D:
	if card_frame.texture == OVERFRAME_TEXTURE:
		return _create_rune_atlas(OVERFRAME_RUNE_IDLE_SHEET, rune)
	match rune:
		CardData.ElementType.FIRE:
			return RUNE_FIRE_TEXTURE
		CardData.ElementType.WATER:
			return RUNE_WATER_TEXTURE
		CardData.ElementType.WOOD:
			return RUNE_WOOD_TEXTURE
		CardData.ElementType.LIGHT:
			return RUNE_LIGHT_TEXTURE
		CardData.ElementType.DARK:
			return RUNE_DARK_TEXTURE
		_:
			return RUNE_FIRE_TEXTURE


func set_service_stickers_detached(value: bool) -> void:
	if _service_stickers_detached == value: return
	_service_stickers_detached = value
	_has_status_slot_signature = false
	if is_node_ready():
		refresh_status_slots()
		_refresh_runes()


func _display_rare_rune(index: int) -> Dictionary:
	if _owned_card == null or index >= _owned_card.rare_runes.size() or not _rune_sticker_id(index).is_empty():
		return {}
	return _owned_card.rare_runes[index]


func _rare_help(rare: Dictionary) -> String:
	match rare.name:
		"星币": return "本卡每刮出一枚同元素符文获得 3 金币，含自身和此前已刮开的同色符文。"
		"宝石": return "刮出时获得等同单卡攻击力的金币，局后声望 +500。"
		"邪异": return "刮出时单卡攻击、生命、护甲减半，向上取整。参与牌型时突击召唤自身复制体，复制体不再复制。"
		"密令":
			var goal := int(rare.get("mission", 0))
			var pattern := RunePatternResult.new()
			pattern.pattern_type = OwnedCard.RUNE_GOALS[goal]
			return "参与%s并完成一场战斗，获得 %d 金币，随后转为普通符文。" % [pattern.get_pattern_name(), OwnedCard.RUNE_GOLD[goal]]
	return "参与牌型时：" + str({
		"宝剑":"近战攻击力 +1。", "法杖":"回响对随机敌人造成 1 点法术伤害。",
		"圣杯":"第 8 秒恢复全部生命。", "巫帽":"法术强度 +3。",
		"怀表":"推迟开场突击，第 8 秒复查后突击两次。", "骷髅":"开场突击后触发一次遗愿。",
		"披风":"获得保护 1。", "十字":"过量治疗等量增加目标本场最大生命并补满，不重复转化。",
		"手铳":"首次远程行动后，以攻击力 1 额外远程行动一次。", "盾牌":"免除并反弹首次攻击，反弹不能再次反弹。",
		"锻台":"携带物品时攻击力和热诚各 +1。",
	}.get(rare.name, ""))


func _rune_label(rune: CardData.ElementType, rare: Dictionary) -> String:
	var element := card_data.get_element_type_name(rune)
	if rare.is_empty():
		return element
	return "%s %s · %s" % [rare.name, "III" if rare.level == 3 else "II", element]


func _rune_sticker_id(index: int) -> StringName:
	if _service_stickers_detached: return &""
	if _owned_card == null or index >= _owned_card.rune_stickers.size():
		return &""
	return StringName(_owned_card.rune_stickers[index].get("emblem_id", ""))


func _get_display_rune_element(index: int) -> CardData.ElementType:
	if _battle_rune_element_overrides.has(index):
		return int(_battle_rune_element_overrides[index]) as CardData.ElementType
	if not _service_stickers_detached and _owned_card != null and index < _owned_card.rune_stickers.size():
		var sticker_id := StringName(_owned_card.rune_stickers[index].get("emblem_id", ""))
		if not sticker_id.is_empty():
			var sticker_element := RuneStickerStyle.get_element_type(RuneStickerStyle.RUNE_IDS.find(sticker_id))
			if sticker_element >= 0:
				return sticker_element as CardData.ElementType
	if _owned_card != null and index < _owned_card.resolved_runes.size():
		if _service_stickers_detached: return _owned_card.resolved_runes[index] as CardData.ElementType
		return _owned_card.get_effective_rune(index)
	return card_data.runes[index] as CardData.ElementType if card_data != null and index < card_data.runes.size() else CardData.ElementType.FIRE


func _is_display_rune_known(index: int) -> bool:
	if _owned_card == null:
		# 敌方定义卡与明确的公开预览直接展示定义符文；玩家实例遵守揭晓状态。
		return card_data != null and index >= 0 and index < card_data.runes.size()
	if index >= _owned_card.rune_stickers.size():
		return false
	if not _rune_sticker_id(index).is_empty():
		return true
	return index < _owned_card.rune_revealed.size() and _owned_card.rune_revealed[index]


func _get_rune_sticker_display_id(index: int) -> StringName:
	if _battle_rune_element_overrides.has(index):
		return RuneStickerStyle.get_display_id_for_element(
			int(_battle_rune_element_overrides[index]) as CardData.ElementType
		)
	var sticker_id := _rune_sticker_id(index)
	if sticker_id != &"混沌贴纸" or _owned_card == null or index >= _owned_card.rune_stickers.size():
		return sticker_id
	var element := int(_owned_card.rune_stickers[index].get("element", -1)) as CardData.ElementType
	return RuneStickerStyle.get_display_id_for_element(element)


func _get_action_texture(action_type: CardData.ActionType) -> Texture2D:
	match action_type:
		CardData.ActionType.MELEE:
			return ACTION_MELEE_TEXTURE
		CardData.ActionType.RANGED:
			return ACTION_RANGED_TEXTURE
		CardData.ActionType.MAGIC:
			return ACTION_MAGIC_TEXTURE
		CardData.ActionType.HEAL:
			return ACTION_HEAL_TEXTURE
		CardData.ActionType.DEFENSE:
			return ACTION_DEFENSE_TEXTURE
		_:
			return ACTION_MELEE_TEXTURE


# --- 固定像素布局；集中设置 Rect 可避免场景与脚本各维护一份坐标 ---
func _apply_pixel_layout() -> void:
	# 行动、生命和护甲图标会越过 99×136 裸卡边界，根节点不能裁切。
	# 效果文字自身负责三行布局，外层不裁切，让2px黑色描边可以画入预留边距。
	clip_contents = false
	custom_minimum_size = card_size
	size = card_size

	_set_control_rect(top_row, Vector2.ZERO, card_size)
	_set_control_rect(name_clip, title_area_position, title_area_size)
	name_clip.clip_contents = true
	_set_control_rect(art_panel, art_area_position, art_area_size)
	# 人物原图保持 1:1 像素；超出插画窗口的部分由 ArtPanel 裁切。
	art_panel.clip_contents = true
	_set_control_rect(art_content, Vector2.ZERO, art_area_size)
	_set_control_rect(art_background, Vector2.ZERO, art_area_size)
	_set_control_rect(art_label, Vector2.ZERO, art_area_size)
	art_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art_background.stretch_mode = TextureRect.STRETCH_KEEP
	art_background.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art_texture.stretch_mode = TextureRect.STRETCH_KEEP
	_set_control_rect(card_frame, Vector2.ZERO, card_size)
	card_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	card_frame.stretch_mode = TextureRect.STRETCH_SCALE
	card_name_frame.texture = CARD_NAME_FRAME_TEXTURE
	_set_control_rect(
		card_name_frame,
		name_frame_position,
		CARD_NAME_FRAME_TEXTURE.get_size()
	)
	card_name_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	card_name_frame.stretch_mode = TextureRect.STRETCH_SCALE
	_set_control_rect(stats_row, Vector2.ZERO, card_size)
	_set_control_rect(
		health_icon,
		health_icon_position,
		health_badge_size
	)
	_set_control_rect(
		armor_icon,
		armor_icon_position,
		armor_badge_size
	)
	_set_control_rect(cooldown_icon, cooldown_icon_position, cooldown_icon_size)
	_set_control_rect(cooldown_label, COOLDOWN_VALUE_POSITION, cooldown_label.get_rendered_size())
	_layout_vitals_numbers()
	_set_control_rect(
		priority_label,
		PRIORITY_HOVER_LABEL_POSITION,
		PRIORITY_HOVER_LABEL_SIZE
	)
	priority_label.visible = false
	_set_control_rect(bottom_panel, bottom_area_position, bottom_area_size)
	bottom_panel.clip_contents = false
	_set_control_rect(
		rune_row,
		rune_area_position - bottom_area_position,
		rune_area_size
	)

	art_panel.z_index = 0
	card_frame.z_index = 5
	card_name_frame.z_index = 8
	top_row.z_index = 10
	bottom_panel.z_index = 10
	stats_row.z_index = 20
	priority_label.z_index = 2
	action_icon.z_index = 10
	value_label.z_index = 11
	action_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	action_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	# 三个状态图标直接使用正式 1×源图，由显示壳统一放大最终画面。
	health_icon.texture = HEALTH_TEXTURE
	health_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	health_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	armor_icon.texture = ARMOR_TEXTURE
	armor_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	armor_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cooldown_icon.texture = COOLDOWN_HOURGLASS_TEXTURE
	cooldown_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cooldown_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_apply_action_layout(CardData.ActionType.MELEE)
	name_label.add_theme_font_override("font", TextDisplaySettings.card_name_font())
	name_label.add_theme_color_override(
		"font_color",
		Color("35251c")
	)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_layout_name_label()
	priority_label.add_theme_font_size_override("font_size", stats_font_size)
	rune_row.add_theme_constant_override("separation", rune_spacing)


func _apply_action_layout(action_type: CardData.ActionType) -> void:
	var icon_rect := _get_action_icon_rect(action_type)
	_set_control_rect(action_icon, icon_rect.position, icon_rect.size)
	_layout_stat_number(value_label, _get_action_value_position(value_label.text), INSPECTION_VALUE_SIGN)


func get_visual_capture_padding_top_left() -> Vector2:
	if card_data != null:
		if card_data.card_type == CardData.CardType.SPELL:
			if card_data.spell_trigger_kind != CardData.SpellTriggerKind.UNASSIGNED:
				var trigger_region := _get_spell_trigger_region()
				return _get_rect_capture_padding(
					Rect2(_get_spell_badge_position(), trigger_region.size)
				)
			return _get_rect_capture_padding(
				Rect2(SPELL_RARITY_BADGE_POSITION, SPELL_RARITY_BADGE_SIZE)
			)
		if card_data.card_type == CardData.CardType.RESOURCE:
			return _get_rect_capture_padding(
				Rect2(RESOURCE_BADGE_POSITION, RESOURCE_BADGE_SIZE)
			)
		if card_data.card_type == CardData.CardType.EQUIPMENT:
			return _get_rect_capture_padding(
				Rect2(EQUIPMENT_ACTION_POSITION, EQUIPMENT_ACTION_SIZE)
			)
	var action_type := (
		card_data.action_type
		if card_data != null
		else CardData.ActionType.MELEE
	)
	return _get_visual_capture_padding_top_left(action_type)


func get_max_visual_capture_padding_top_left() -> Vector2:
	var padding := Vector2.ZERO
	for action_type: CardData.ActionType in [
		CardData.ActionType.MELEE,
		CardData.ActionType.RANGED,
		CardData.ActionType.MAGIC,
		CardData.ActionType.HEAL,
		CardData.ActionType.DEFENSE,
	]:
		var action_padding := _get_visual_capture_padding_top_left(action_type)
		padding.x = maxf(padding.x, action_padding.x)
		padding.y = maxf(padding.y, action_padding.y)
	for extra_rect: Rect2 in [
		Rect2(SPELL_RARITY_BADGE_POSITION, SPELL_RARITY_BADGE_SIZE),
		Rect2(Vector2(-8, -7), Vector2(26, 32)),
		Rect2(RESOURCE_BADGE_POSITION, RESOURCE_BADGE_SIZE),
		Rect2(EQUIPMENT_ACTION_POSITION, EQUIPMENT_ACTION_SIZE),
	]:
		var extra_padding := _get_rect_capture_padding(extra_rect)
		padding.x = maxf(padding.x, extra_padding.x)
		padding.y = maxf(padding.y, extra_padding.y)
	return padding


func get_visual_capture_padding_bottom_right() -> Vector2:
	return Vector2(maxf(MAX_STATS_RIGHT_EDGE - card_size.x, 0.0), 0.0)


func _get_visual_capture_padding_top_left(
	action_type: CardData.ActionType
) -> Vector2:
	var icon_rect := _get_action_icon_rect(action_type)
	var value_text := str(card_data.base_value) if card_data != null else "0"
	var value_rect := Rect2(
		_get_action_value_position(value_text),
		Vector2(20, RuneNumberDisplay.LARGE_HEIGHT)
	)
	var left_edge := minf(icon_rect.position.x, value_rect.position.x)
	var top_edge := minf(icon_rect.position.y, value_rect.position.y)
	return Vector2(
		maxf(-left_edge, 0.0) + VISUAL_CAPTURE_LEFT_SAFETY,
		maxf(-top_edge, 0.0)
	)


func _get_rect_capture_padding(rect: Rect2) -> Vector2:
	return Vector2(
		maxf(-rect.position.x, 0.0) + VISUAL_CAPTURE_LEFT_SAFETY,
		maxf(-rect.position.y, 0.0)
	)


func _get_action_icon_rect(action_type: CardData.ActionType) -> Rect2:
	var icon_size := Vector2(25, 25)
	var left_overhang: float = 4.0
	match action_type:
		CardData.ActionType.MAGIC:
			icon_size = Vector2(25, 25)
			left_overhang = 7.0
		CardData.ActionType.DEFENSE:
			icon_size = Vector2(24, 25)
			left_overhang = 6.0
		CardData.ActionType.RANGED, CardData.ActionType.MELEE:
			icon_size = Vector2(25, 25)
			left_overhang = 4.0
		CardData.ActionType.HEAL:
			icon_size = Vector2(25, 28)
			left_overhang = 8.0
	return Rect2(Vector2(-left_overhang, -action_top_overhang), icon_size)


static func get_action_value_position(value: int) -> Vector2:
	return _get_action_value_position(str(clampi(value, 0, CardData.MAXIMUM_BASE_VALUE)))


static func get_health_value_position(value: int) -> Vector2:
	return _get_position_by_digits_and_ones(
		clampi(value, 0, CardData.MAXIMUM_HEALTH),
		HEALTH_VALUE_POSITIONS
	)


static func get_armor_value_position(value: int) -> Vector2:
	return _get_position_by_digits_and_ones(
		clampi(value, 0, CardData.MAXIMUM_ARMOR),
		ARMOR_VALUE_POSITIONS
	)


static func _get_action_value_position(value_text: String) -> Vector2:
	if value_text.length() >= 3:
		return ACTION_VALUE_POSITIONS[&"triple"] as Vector2
	if value_text.length() >= 2:
		return ACTION_VALUE_POSITIONS[&"double"] as Vector2
	if value_text == "1":
		return ACTION_VALUE_POSITIONS[&"single_one"] as Vector2
	return ACTION_VALUE_POSITIONS[&"single_other"] as Vector2


static func _get_position_by_digits_and_ones(value: int, positions: Dictionary) -> Vector2:
	var value_text := str(value)
	var digit_count := clampi(value_text.length(), 1, 3)
	var one_count := mini(value_text.count("1"), digit_count)
	var positions_for_digits := positions[digit_count] as Array
	return positions_for_digits[mini(one_count, positions_for_digits.size() - 1)] as Vector2


func _layout_vitals_numbers() -> void:
	if not is_instance_valid(health_label) or not is_instance_valid(armor_label):
		return
	var health_value := _get_display_spell_durability() if health_label.text == "∞" else health_label.text.to_int()
	var armor_value := armor_label.text.to_int()
	var health_origin := get_health_value_position(health_value)
	var armor_origin := get_armor_value_position(armor_value)
	if card_data != null:
		if card_data.card_type == CardData.CardType.SPELL:
			health_origin += SPELL_DURABILITY_POSITION - health_icon_position
		elif card_data.card_type == CardData.CardType.EQUIPMENT:
			health_origin += EQUIPMENT_HEALTH_POSITION - health_icon_position
			armor_origin += EQUIPMENT_ARMOR_POSITION - armor_icon_position
	_layout_stat_number(health_label, health_origin, INSPECTION_HEALTH_SIGN)
	_layout_stat_number(armor_label, armor_origin, INSPECTION_ARMOR_SIGN)


func _layout_stat_number(label: RuneNumberDisplay, normal_origin: Vector2, sign_origin: Vector2) -> void:
	var origin := sign_origin - label.get_stat_sign_offset() if label.has_stat_breakdown() else normal_origin
	label.set_stat_single_offset(normal_origin - origin)
	label.set_stat_split_progress(inspection_stat_progress)
	_set_control_rect(label, origin, label.get_rendered_size())


func _get_display_spell_durability() -> int:
	if _owned_card != null and (_owned_card.card_data == card_data or _owned_card.get_battlefield_card() == card_data) and _owned_card.spell_durability >= 0:
		return _owned_card.spell_durability
	return int(card_data.rarity) + 1


func _set_control_rect(control: Control, position_value: Vector2, size_value: Vector2) -> void:
	control.position = position_value
	control.custom_minimum_size = Vector2.ZERO
	control.size = size_value
	control.custom_minimum_size = size_value


func _ignore_mouse_on_children(node: Node) -> void:
	for child: Node in node.get_children():
		if child is Control:
			var control := child as Control
			control.mouse_filter = Control.MOUSE_FILTER_IGNORE

		_ignore_mouse_on_children(child)


func _refresh_new_card_dot() -> void:
	if not is_instance_valid(_new_card_dot):
		var dot := make_new_content_dot()
		dot.position = Vector2(91, 3) # 新卡绿点位于卡牌右上角
		dot.z_index = 90 # 绿点显示在卡框之上
		dot.hide()
		add_child(dot)
		_new_card_dot = dot
		dot.visibility_changed.connect(_sync_new_card_dot_breath)
	_new_card_dot.visible = show_new_card_marker and _owned_card != null and _owned_card.is_new and not _snapshot_mode


func _sync_new_card_dot_breath() -> void:
	if is_instance_valid(_new_card_dot_breath): _new_card_dot_breath.kill()
	if not _new_card_dot.is_visible_in_tree(): return
	_new_card_dot_breath = start_new_content_dot_breath(_new_card_dot)


static func make_new_content_dot() -> Panel:
	var dot := Panel.new()
	dot.size = Vector2(5, 5) # 绿点像素尺寸
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color("52e879") # 新获内容的绿色标识
	style.set_corner_radius_all(3) # 绿点圆角半径
	dot.add_theme_stylebox_override("panel", style)
	return dot


static func start_new_content_dot_breath(dot: Control) -> Tween:
	dot.modulate.a = 1.0
	var breath := dot.create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	breath.tween_property(dot, "modulate:a", NEW_DOT_MIN_ALPHA, NEW_DOT_PERIOD * 0.5)
	breath.tween_property(dot, "modulate:a", 1.0, NEW_DOT_PERIOD * 0.5)
	return breath


func get_displayed_stat_texts() -> Array[String]:
	return [value_label.text, health_label.text, armor_label.text, cooldown_label.text]


func set_effect_row(row: StringName) -> void:
	_effect_row = row


func get_effect_row() -> StringName:
	# 装备弹窗在独立详情层，使用承载小队；普通卡沿父节点找到当前排。
	# 换排会 reparent，因此不读取可能仍指向旧排的拖拽配置。
	var ancestor: Node = _drag_source_slot if is_instance_valid(_drag_source_slot) else self
	while ancestor != null:
		if ancestor.has_method("get_card_effect_row"):
			return ancestor.call("get_card_effect_row")
		ancestor = ancestor.get_parent()
	return _effect_row


func apply_card_name_typography() -> void:
	if not is_node_ready(): return
	name_label.add_theme_font_override("font", TextDisplaySettings.card_name_font())
	_set_card_name(card_data.display_name if card_data != null else name_label.text)


func get_effect_popup_text() -> String:
	return _get_instance_effect_text()


func can_show_effect_popup() -> bool:
	return card_data != null

func get_effect_popup_title() -> String:
	return card_data.display_name if card_data != null else ""

func show_effect_popup(anchor_control: Control = null) -> void:
	if can_show_effect_popup():
		EffectPopup.shared(get_tree()).show_card(self, anchor_control)


func hide_effect_popup() -> void:
	if not is_inside_tree(): return
	var popup := get_tree().get_first_node_in_group(&"card_effect_popup")
	if popup != null: popup.hide_card(self)


func _get_instance_effect_text() -> String:
	if card_data == null: return ""
	return _owned_card.get_effect_text_for_row(get_effect_row()) if _owned_card != null else card_data.get_effect_text_for_row(get_effect_row())
