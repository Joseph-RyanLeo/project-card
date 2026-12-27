extends Control

signal card_pack_presentation_changed(active: bool)

const CrtProjection = preload("res://scripts/ui/crt_projection.gd")
const ShortMazeScript = preload("res://scripts/flow/short_maze_controller.gd")
const PROPHECY_EFFECTS: Array[StringName] = [&"victory_prophecy", &"failure_prophecy"]
@export var short_maze_enabled: bool = false # GameDisplay开启迷宫；Main独立场景保留开发实验入口
@export var initialize_maze_run_on_ready: bool = true # 读档时不预先开局，避免临时赠卡和发现
@export var frame_budgeted_startup: bool = false # 正式加载时将初始化分摊到多帧，独立开发场景仍同步初始化
signal startup_completed
var startup_complete := false
var maze_controller: ShortMazeScript
var maze_seed := randi() # 大厅开局时沿用街机预览的种子

## 主场景的流程协调器。
##
## 这里把收藏、两条战场行、阶段切换和两种拖拽入口连接起来；
## 小队布局与牌型显示分别下放给 BattlefieldRow / SquadView。
## 拖动期间只维护预览，只有 _transfer_* 系列函数会提交真实数据变更。

const CARD_VIEW_SCENE: PackedScene = preload("res://scenes/ui/CardView.tscn")
const SHOP_CARD_VIEW_SCENE: PackedScene = preload("res://scenes/ui/ShopCardView.tscn")
const ShopCardViewScript = preload("res://scripts/ui/shop_card_view.gd")
const ShopCoins = preload("res://scripts/ui/event_coin_presentation.gd")
const ShopOfferViewScript = preload("res://scripts/ui/shop_offer_view.gd")
const ShopPackStackViewScript = preload("res://scripts/ui/shop_pack_stack_view.gd")
const ShopPriceViewScript = preload("res://scripts/ui/shop_price_view.gd")
const ActionPackArtScript = preload("res://scripts/ui/action_card_pack_art.gd")
const PackEffectSettings = preload("res://scripts/ui/pack_opening_effect_settings.gd")
const CardPackOpeningScript = preload("res://scripts/ui/card_pack_opening.gd")
const StickerPackArtScript = preload("res://scripts/ui/sticker_pack_art.gd")
const StickerPackOpeningScript = preload("res://scripts/ui/sticker_pack_opening.gd")
const SHOP_OPEN_OFFSET: float = -380.0 # 商店从屏幕上方落下时的初始纵向位移
const SHOP_OPEN_OVERSHOOT: float = 12.0 # 下落越过终点后回弹的距离
const SHOP_OPEN_DURATION: float = 0.24 # 商店下降到越过点的秒数
const SHOP_REBOUND_DURATION: float = 0.13 # 越过后回弹到原位的秒数
const SHOP_CLOSE_DURATION: float = 0.22 # 商店回收至屏幕上方的秒数
const SHOP_INSPECTION_OPEN_SECONDS: float = 0.25 # 商品从陈列位置放大到检视位置的秒数
const SHOP_PACK_INSPECTION_SCALE: float = 4.0 # 包装检视相对原生商品画布的整数放大倍率
const BATTLEFIELD_ROW_SCENE: PackedScene = preload("res://scenes/ui/BattlefieldRow.tscn")
const COLLECTION_DROP_ZONE_SCRIPT: Script = preload("res://scripts/ui/collection_drop_zone.gd")
const CollectionPageBuffer = preload("res://scripts/ui/collection_page_buffer.gd")
const RunCollectionBook = preload("res://scripts/ui/run_collection_book.gd")
const SPELL_PREPARATION_TRAY_SCRIPT: Script = preload("res://scripts/ui/spell_preparation_tray.gd")
const DEVELOPER_CONSOLE_SCRIPT: Script = preload("res://scripts/ui/developer_console.gd")
const CardLanding = preload("res://scripts/ui/card_landing.gd")
const RUN_DIAGNOSTIC_SCRIPT = preload("res://scripts/data/run_diagnostic_recorder.gd")
const ESCAPE_PAUSE_MENU_SCRIPT: Script = preload("res://scripts/ui/escape_pause_menu.gd")
const BattleSquadState = preload("res://scripts/battle/battle_squad_state.gd")
const BattleController = preload("res://scripts/battle/battle_controller.gd")
const BattleRules = preload("res://scripts/battle/battle_rules.gd")
const ActionPalette = preload("res://scripts/battle/battle_action_palette.gd")
const BattleLogEntry = preload("res://scripts/battle/battle_log_entry.gd")
const BattleLogPanelScript = preload("res://scripts/ui/battle_log_panel.gd")
const BattleRewardChest = preload("res://scripts/ui/battle_reward_chest.gd")
const BattleFormulaPresenter = preload("res://scripts/battle/battle_formula_presenter.gd")
const BattleAttackEffectProfiles = preload("res://scripts/battle/battle_attack_effect_profiles.gd")
const BattleAttackTrailRenderer = preload("res://scripts/battle/battle_attack_trail_renderer.gd")
const BattleFireVisualScript = preload("res://scripts/battle/battle_fire_visual.gd")
const BattleDamageNumber = preload("res://scripts/battle/battle_damage_number.gd")
const DAMAGE_NUMBER_START_GAP := 16.0 # 伤害数字从卡面上缘往上留出的像素数
const DAMAGE_NUMBER_TOP_LIMIT := 96.0 # 为顶栏与伤害字上升留出的安全起始高度
var _fire_burn_visuals: Dictionary = {}
var _keyword_fx := preload("res://scripts/battle/hand_drawn/presenter.gd").new()
const BattlePermanentGrowthLedger = preload("res://scripts/battle/battle_permanent_growth_ledger.gd")
const BattleRunRewardLedger = preload("res://scripts/battle/battle_run_reward_ledger.gd")
const BattlePreparationSnapshot = preload("res://scripts/data/battle_preparation_snapshot.gd")
const OwnedCard = preload("res://scripts/data/owned_card.gd")
const CardAppearance = preload("res://scripts/data/card_appearance.gd")
const OwnedCardCollection = preload("res://scripts/data/owned_card_collection.gd")
const CardSlotLayout = preload("res://scripts/data/card_slot_layout.gd")
const EmblemLibraryData = preload("res://scripts/data/emblem_library_data.gd")
const StatusIndicatorStyle = preload("res://scripts/ui/status_indicator_style.gd")
const RuneRevealCoverStyleScript = preload("res://scripts/ui/rune_reveal_cover_style.gd")
const EmblemFusionOverlayScript = preload("res://scripts/ui/emblem_fusion_overlay.gd")
const EmblemRecipeDiscoveryScript = preload("res://scripts/data/emblem_recipe_discovery.gd")
const EmblemLibraryViewScript = preload("res://scripts/ui/emblem_library_view.gd")
const CardInspectionOverlayScript = preload("res://scripts/ui/card_inspection_overlay.gd")
const CardAcquisition = preload("res://scripts/ui/card_acquisition_presentation.gd")
const RunSettlementJournal = preload("res://scripts/data/run_settlement_journal.gd")
const RunRewardState = preload("res://scripts/data/run_reward_state.gd")
const BattleSettlementService = preload("res://scripts/data/battle_settlement_service.gd")
const BattleDiagnosticRecorderScript = preload("res://scripts/battle/battle_diagnostic_recorder.gd")
const BattleDiagnosticSerializerScript = preload("res://scripts/battle/battle_diagnostic_serializer.gd")
const BattleAudioServiceScript = preload("res://scripts/battle/battle_audio_service.gd")
const RunSaveService = preload("res://scripts/data/run_save_service.gd")
const OrdinaryShopServiceScript = preload("res://scripts/data/ordinary_shop_service.gd")
const CardServiceSlotScript = preload("res://scripts/ui/card_service_slot.gd")
const CardExchangeAnimationScript = preload("res://scripts/ui/card_exchange_animation.gd")
const ResourceBoardState = preload("res://scripts/data/resource_board_state.gd")
const RESOURCE_PREPARATION_TRAY_SCRIPT = preload("res://scripts/ui/resource_preparation_tray.gd")
const PAGE_NUMBER_FONT: Font = preload("res://assets/fonts/pixel_numbers_large.fnt")
static var BATTLE_LOG_FONT: Font = preload("res://scripts/ui/ui_typography.gd").font()
const WOOD_WORLD := preload("res://scenes/ui/WoodWorld.tscn")
const TABLECLOTH := preload("res://scenes/ui/TableclothDecor.tscn")
const BATTLE_CASE := preload("res://scenes/ui/BattlefieldWoodPad.tscn")
const BATTLE_TIME_BAR_SCRIPT = preload("res://scripts/ui/battle_time_bar.gd")
const FATIGUE_STORM_VISUAL = preload("res://scripts/battle/fatigue_storm_visual.gd")
const BATTLE_SPEED_BAR_SCRIPT = preload("res://scripts/ui/battle_speed_bar.gd")
const BATTLE_START_BUTTON_SCRIPT = preload("res://scripts/ui/battle_start_button.gd")
const BATTLE_CUSHION := preload("res://scenes/ui/BattleCushion.tscn")
const COLLECTION_BOOK_BASE_TEXTURE: Texture2D = preload("res://assets/ui/board_revision_20261019/collection_book_cover.png")
const COLLECTION_PAGE_STACK_TEXTURE: Texture2D = preload("res://assets/ui/board_revision_20261019/collection_page_stack.png")
const COLLECTION_LEFT_PAGE_FRONT_TEXTURE: Texture2D = preload("res://assets/ui/board_revision_20261019/collection_left_page_front.tres")
const COLLECTION_RIGHT_PAGE_FRONT_TEXTURE: Texture2D = preload("res://assets/ui/board_revision_20261019/collection_right_page_front.tres")
const RECENT_CARDS_BOOKMARK_TEXTURE: Texture2D = preload("res://assets/ui/board_revision_20261019/recent_bookmark.png")
const RECENT_CARDS_LEFT_PAGE_TEXTURE: Texture2D = preload("res://assets/stage_6_5/recent_cards_left_page.png")
const RECENT_CARDS_RIGHT_PAGE_TEXTURE: Texture2D = preload("res://assets/stage_6_5/recent_cards_right_page.png")
const MENU_BOOKMARK_TEXTURE: Texture2D = preload("res://assets/ui/board_revision_20261019/menu_bookmark.png")
const CHARACTER_SHEET_TEXTURE: Texture2D = preload("res://assets/stage_6_5/character_front_back.png")
const PLAYER_AVATAR_TURN_TEXTURE: Texture2D = preload("res://assets/stage_6_5/player_avatar_turn.png")
const CollectionActionTabStyle = preload("res://scripts/ui/collection_action_tab_style.gd")
const CARD_TYPE_TABS_TEXTURE: Texture2D = preload("res://assets/stage_6_5/card_type_tabs.png")
const RARITY_FILTER_TEXTURE: Texture2D = preload("res://assets/stage_6_5/rarity_filter_icons.png")
const ELEMENT_FILTER_TEXTURE: Texture2D = preload("res://assets/stage_6_5/element_filter_icons.png")
const ACTION_FILTER_TEXTURES := CollectionActionTabStyle.ICONS
const COLLECTION_FILTER_ICONS_TEXTURE: Texture2D = preload("res://assets/stage_6_5/collection_filter_icons.png")
const CHARACTER_FRONT_REGION := Rect2(449, 256, 161, 187) # 人物正面在原始透明图中的像素区域
const CHARACTER_BACK_REGION := Rect2(642, 256, 165, 187) # 人物背面在原始透明图中的像素区域
const PLAYER_AVATAR_FRAME_SIZE := Vector2(180.0, 180.0) # 我方人物转身图集中单帧的原始像素尺寸
const PLAYER_AVATAR_FRAME_COUNT: int = 8 # 用户动图前八帧为正面转背面的有效动作帧
const PLAYER_AVATAR_POSITION := Vector2(886.0, 200.5) # 保持转身原大小，以背面帧可见中心对齐原稿人物中心
const ACTION_TAB_REGION := CollectionActionTabStyle.BOARD_REGION
const CARD_TYPE_FILTER_REGIONS: Array[Rect2] = [
	Rect2(0, 0, 30, 40),
	Rect2(39, 0, 30, 40),
	Rect2(79, 0, 30, 40),
	Rect2(119, 0, 30, 40),
] # 四个独立书签在新素材中的裁切区域
const CARD_TYPE_FILTER_TYPES: Array[int] = [
	CardData.CardType.MINION,
	CardData.CardType.SPELL,
	CardData.CardType.EQUIPMENT,
	CardData.CardType.RESOURCE,
] # 书签视觉顺序：随从、法术、装备、资源
const CARD_TYPE_FILTER_NAMES: Array[String] = ["随从", "法术", "装备", "资源"] # 卡牌种类书签提示文字
const RARITY_FILTER_REGIONS: Array[Rect2] = [
	Rect2(0, 23, 13, 18),
	Rect2(21, 23, 13, 18),
	Rect2(42, 23, 13, 18),
	Rect2(63, 23, 15, 18),
	Rect2(86, 23, 15, 18),
] # I～V 五个未选中暗版稀有度图标
const RARITY_FILTER_SELECTED_REGIONS: Array[Rect2] = [
	Rect2(0, 0, 13, 18),
	Rect2(21, 0, 13, 18),
	Rect2(42, 0, 13, 18),
	Rect2(63, 0, 15, 18),
	Rect2(86, 0, 15, 18),
] # I～V 五个选中亮版稀有度图标
const ELEMENT_FILTER_REGIONS: Array[Rect2] = [
	Rect2(0, 21, 16, 16),
	Rect2(24, 21, 16, 16),
	Rect2(48, 21, 16, 16),
	Rect2(71, 21, 16, 16),
	Rect2(95, 21, 16, 16),
] # 水、木、火、光、暗五个未选中暗版元素筛选图标
const ELEMENT_FILTER_SELECTED_REGIONS: Array[Rect2] = [
	Rect2(0, 0, 16, 16),
	Rect2(24, 0, 16, 16),
	Rect2(48, 0, 16, 16),
	Rect2(71, 0, 16, 16),
	Rect2(95, 0, 16, 16),
] # 水、木、火、光、暗五个选中亮版元素筛选图标
const ELEMENT_FILTER_TYPES: Array[int] = [
	CardData.ElementType.WATER,
	CardData.ElementType.WOOD,
	CardData.ElementType.FIRE,
	CardData.ElementType.LIGHT,
	CardData.ElementType.DARK,
] # 元素图标的视觉顺序与 CardData 枚举顺序不同，在这里集中映射
const ELEMENT_FILTER_NAMES: Array[String] = ["水", "木", "火", "光", "暗"] # 与元素筛选图标顺序一致的提示文字
const SEARCH_FILTER_ART_REGION := Rect2(457, 0, 112, 40) # 从筛选图集单独裁出的完整搜索栏
const SEARCH_FILTER_SIZE := Vector2(83, 40) # 只缩短搜索框中间空白，两端边框与图标保持原像素
const SEARCH_ICON_HOTSPOT_REGION := Rect2(0, 10, 17, 14) # 相对搜索栏图片的放大镜点击范围
const SEARCH_TEXT_HOTSPOT_REGION := Rect2(17, 10, 50, 14) # 缩短后的中部文字输入范围
const SEARCH_CLEAR_HOTSPOT_REGION := Rect2(67, 10, 16, 14) # 右端X随边框左移，保持原生宽度
# 收藏放大到最大交互比例时，也要容纳左侧 8px、顶部 4px、
# 右侧 5px 的越界图标，避免 ScrollContainer 把它们裁掉。
const COLLECTION_CARD_SAFE_PADDING := Vector2(14, 11) # 收藏槽四周预留空间，避免放大和越界图标被裁切
const WORLD_SECTION_HEIGHT: float = 360.0 # 战场逻辑半区高度；素材使用原稿世界坐标，不按半区压缩
const COLLECTION_WORLD_TOP: float = 747.0 # 收藏、指示物和英雄板从原稿位置整体上移3像素
const BATTLEFIELD_VIEW_ORIGIN := Vector2.ZERO # 上半视角从原稿顶部开始，避免重复裁切顶栏
const VIEW_VERTICAL_TRAVEL: float = 364.0 # 从上半视角到下半视角实际向下移动的像素距离
const COLLECTION_VIEW_ORIGIN := Vector2(0, BATTLEFIELD_VIEW_ORIGIN.y + VIEW_VERTICAL_TRAVEL) # 下半只纵向移动364像素，取消旧稿带来的1像素横移
const SIDE_TRAY_Z_INDEX: int = -75 # 抽屉图标位于统一桌面之上、卡牌之下
const ENEMY_RESOURCE_TRAY_POSITION := Vector2(6.0, 152.0) # 敌方资源区在敌方世界段内的位置；x向右、y向下
const PLAYER_RESOURCE_TRAY_POSITION := Vector2(1075.0, WORLD_SECTION_HEIGHT+7) # 玩家资源区在玩家世界段内的位置；整体视角会随我方世界段平移
const SPELL_PREPARATION_TRAY_POSITION := Vector2(6.0, 367.0) # 法术板位于我方战场左侧
const TOOLBOX_POSITION := Vector2(-132, 104) # 相对书口藏入右页，右上角露出约49像素
const PAPER_TUCK_DEGREES := 22.0 # 纸张斜插，右下角完全藏进书页
const DEVELOPER_CONSOLE_CANVAS_LAYER: int = 1 # 控制台绘制在主界面普通 CanvasLayer 上方
const ESCAPE_PAUSE_MENU_Z_INDEX: int = 4000 # 暂停菜单高于结算统计与常规卡牌层
const VIEW_TWEEN_DURATION: float = 0.32 # 视角移动到略超出目标位置的时长
const VIEW_OVERSHOOT_PIXELS: float = 6.0 # 上下切换时沿移动方向越过目标的像素距离
const VIEW_SETTLE_DURATION: float = 0.12 # 越过目标后回弹到准确位置的时长
const DRAG_VIEW_BOTTOM_MARGIN: float = 32.0 # 携带卡牌时触发向下切换的屏幕底边范围
const DRAG_VIEW_HOLD_SECONDS: float = 1.0 # 卡牌在屏幕底边持续停留多久后切换下半视角
const TABLETOP_PARK_BUTTON_POSITION := Vector2(599, 713) # 收起事件／商店板按钮在世界中的左上角
const TABLETOP_PARK_SECONDS: float = 0.30 # 面板移回上半世界的时长
const PLAYER_AVATAR_TURN_DURATION: float = 0.32 # 完整转身动作的时长，与战场视角切换同步
const COLLECTION_MAX_PHYSICAL_PAGES: int = 100 # 收藏最多显示 100 个物理单页
const COLLECTION_MAX_SPREADS: int = COLLECTION_MAX_PHYSICAL_PAGES / 2 # 两个物理页组成一组展开页
const COLLECTION_SLOTS_PER_PAGE: int = 12 # 每组左右书页合计固定卡位数
const COLLECTION_MAX_CARDS: int = COLLECTION_MAX_PHYSICAL_PAGES * 6 # 每个物理页 6 张，100 页合计 600 张
const SPELL_CAST_PRESENTATION_MAX_SCALE: float = 2.2 # 战斗法术卡面放大后的最大视觉倍率
const SPELL_CAST_PRESENTATION_REST_SCALE: float = 1.8 # 卡面收束阶段的视觉倍率
const SPELL_CAST_PRESENTATION_FADE_RATIO: float = 0.18 # 法术卡淡入时长占整段演出的比例
const SPELL_CAST_PRESENTATION_GROW_RATIO: float = 0.52 # 法术卡放大时长占整段演出的比例
const RECENT_CARDS_LIMIT: int = 12 # 最近使用书签固定保留一组左右页，共 12 张
const COLLECTION_SLOT_STEP := Vector2(137.0, 153.0) # 高清收藏底图中相邻卡位的横向与纵向步长
const COLLECTION_PAGE_STEP_X: float = 409.0 # 图层9两页首卡的横向差值，比三个页内步长少2像素
# 排垫可见高度 153，裸卡高 136，取整留 8 像素上边距，行动图标不参与居中。
const ENEMY_BACK_CARD_TOP_Y: float = 41.0 # 敌方后排卡牌居中于原稿33～188的底板
const ENEMY_FRONT_CARD_TOP_Y: float = 196.0 # 敌方前排卡牌居中于原稿188～343的底板
const PLAYER_FRONT_CARD_TOP_Y: float = 375.0 # 我方前排卡牌居中于原稿367～522的底板
const PLAYER_BACK_CARD_TOP_Y: float = 530.0 # 我方后排卡牌居中于原稿522～677的底板
const BATTLEFIELD_ROW_CONTENT_INSET_Y: float = 24.0 # BattlefieldRow 会把卡牌内容在 184px 行高中居中产生的内部顶边距离
const ACTION_TABS_POSITION := Vector2(41, -12) # 新书皮左上角外扩1像素，补偿局部坐标以保持标签世界位置
const ACTION_TAB_REST_Y: float = CollectionActionTabStyle.SELECTED_LIFT # 未选中行动标签的静止 Y 位置
const ACTION_TAB_SELECTED_Y: float = 0.0 # 选中行动标签向上抬起后的 Y 位置
const CARD_TYPE_TABS_POSITION := Vector2(260, -2) # 补偿新书皮外扩，保留种类标签此前确认的世界位置
const CARD_TYPE_TAB_REST_Y: float = -2.0 # 未选中卡牌种类书签的静止 Y 位置
const CARD_TYPE_TAB_SELECTED_Y: float = CARD_TYPE_TAB_REST_Y - CollectionActionTabStyle.SELECTED_LIFT # 选中种类签的 Y 位置
const TAB_OVERSHOOT_DURATION: float = CollectionActionTabStyle.OVERSHOOT_SECONDS
const ACTION_TAB_TWEEN_DURATION: float = CollectionActionTabStyle.MOTION_SECONDS
const CARD_TYPE_TAB_TWEEN_DURATION: float = CollectionActionTabStyle.MOTION_SECONDS
const RARITY_FILTER_POSITION := Vector2(663, 6) # 五个品级的可见像素对齐原稿756～774，保留裁切内透明边
const ELEMENT_FILTER_POSITION := Vector2(786, 6) # 原稿元素组(806,756)相对收藏区的位置
const SEARCH_FILTER_POSITION := Vector2(908, -3) # 搜索框可见像素从图集内部Y=10起，实际顶边对齐原稿757
const COLLECTION_VIEWPORT_POSITION := Vector2(32, 25) # 补偿新书皮外扩，图层9的12张裸卡世界位置不变
const COLLECTION_PAGE_SIZE := Vector2(413, 309) # 单张活动书页与书签页素材的原始尺寸
const COLLECTION_PAGE_STACK_POSITION := Vector2(15, 23) # 原稿纸叠相对书皮的位置，包含左右侧边及底部厚度
const COLLECTION_LEFT_PAGE_POSITION := Vector2(24, 23) # 左纸面在纸叠内向右留9像素厚度
const COLLECTION_RIGHT_PAGE_POSITION := Vector2(437, 23) # 右纸面左沿固定在原稿书脊位置
const LEFT_PAGE_NUMBER_POSITION := Vector2(31, 311) # 补偿新书皮外扩，左下页码保持原世界位置
const RIGHT_PAGE_NUMBER_POSITION := Vector2(795, 311) # 补偿新书皮外扩，右下页码保持原世界位置
const PAGE_NUMBER_SIZE := Vector2(48, 24) # 左右物理页码各自的显示区域
const PAGE_NUMBER_FONT_SIZE: int = 12 # 页码复用卡牌基础数值的原生数字字号
const RECENT_BOOKMARK_POSITION := Vector2(793, -5) # 蓝色书签左边缘对齐参考黄线，红色书签共用基准
const MENU_BOOKMARK_GAP := 5.0 # 红色菜单书签与最近使用书签的横向间隔
const BOOKMARK_TIP_HEIGHT := COLLECTION_RIGHT_PAGE_POSITION.y - RECENT_BOOKMARK_POSITION.y # 被右页压住时，露在纸面上方的高度
const BOOKMARK_REST_Z := -48 # 收回的书签在纸页后面
const BOOKMARK_PAGE_Z := 80 # 当前页的书签压在静止纸面前方
const BOOK_HEADER_OVERHANG := 12.0 # 暗幕给书皮上方露出的筛选标签留出高度
const RECENT_BOOKMARK_SHAKE_ANGLE: float = 2.5 # 新卡收录时最近使用书签左右抖动的最大角度
const RECENT_BOOKMARK_SHAKE_STEP_DURATION: float = 0.045 # 最近使用书签每次小幅摆动的时间（秒）
const PAGE_TURN_DURATION: float = CollectionPageCurl.TURN_SECONDS
const PAGE_TURN_SECTION_DURATION: float = CollectionPageCurl.SECTION_SECONDS
const PAGE_TURN_SECTION_LEAVES: int = CollectionPageCurl.SECTION_LEAVES
const START_BATTLE_BUTTON_WORLD_POSITION := Vector2(999, 674) # 原稿开战按钮(1019,674)统一X减20后的世界位置
const START_BATTLE_BUTTON_SIZE := Vector2(83, 29) # 正式开始战斗按钮的可点击尺寸
const BATTLE_SPEED_BAR_POSITION := Vector2(558, 14) # 暂停与三档速度共用像素条的左上角位置
const BATTLE_SPEED_MULTIPLIERS: Array[float] = [1.0, 2.0, 3.0] # 三档播放速度；暂停由独立暂停状态控制
const BATTLE_TRACE_MAX_FRAMES: int = 36000 # 性能采样最多保留10分钟@60fps，达到上限后停止记录
const BATTLE_TIMER_POSITION := Vector2(191, 347) # 原稿中线进度条世界Y=347，眼睛位于350
const BATTLE_SEED_PANEL_SIZE := Vector2(202, 62) # 一行标题与一行可编辑种子、随机按钮的固定区域
const BATTLE_SEED_MAX: int = 999999999 # 与战斗实验室统一使用九位非负种子，便于手工抄录
const BATTLE_LOG_ICON: Texture2D = preload("res://assets/ui/board_revision_20261019/battle_log_icon.png")
const BATTLE_LOG_BUTTON_POSITION := Vector2(521, 7) # 日志位于DAY轨道结束处与播放条之间
const BATTLE_LOG_BUTTON_SIZE := Vector2(36, 30) # 点击范围大于原生23×19图标
const BATTLE_LOG_POSITION := Vector2(521, 39) # 展开面板与顶栏入口左对齐
const BATTLE_LOG_SIZE := Vector2(202, 246) # 战斗日志容器的固定显示尺寸
const BATTLE_LOG_MAX_ENTRIES: int = 100 # 日志最多保留的行动条数，避免长战斗无限增长
const FORMULA_POPUP_MIN_WIDTH: float = 210.0 # 短公式弹窗的最小阅读宽度
const FORMULA_POPUP_MAX_WIDTH: float = 340.0 # 长公式弹窗在换行前允许使用的最大宽度
const FORMULA_POPUP_MAX_HEIGHT: float = 300.0 # 长公式弹窗无需占满画面的最大高度
const FORMULA_POPUP_CONTENT_PADDING := Vector2(18.0, 18.0) # 弹窗两侧各 9 像素内边距合计占用的横纵空间
const FORMULA_POPUP_MOUSE_GAP: float = 10.0 # 弹窗底边与鼠标之间的垂直间距
const EFFECT_LAYER_Z_INDEX: int = 1200 # 高于三卡堆最高卡面、低于公式弹窗与结算框的元素特效层级
const FIRE_BACKGROUND_Z_INDEX: int = -10 # 灼烧火团位于卡牌后、桌布与木垫前的独立绘制层级
const EFFECT_IMPACT_RADIUS := Vector2(24.0, 32.0) # 元素命中目标时菱形脉冲的横纵半径
const EFFECT_COLOR_NONE := Color("ffffff") # 无有效元素组合时的纯白攻击颜色
const EFFECT_COLOR_LIGHT := Color("ffd70f") # 光元素的纯黄色攻击颜色
const EFFECT_COLOR_DARK := Color("b05dff") # 暗元素的纯紫色攻击颜色
const EFFECT_COLOR_FIRE := Color("e51414") # 火元素的纯红色攻击颜色
const EFFECT_COLOR_WATER := Color("0095ff") # 水元素的纯蓝色攻击颜色
const EFFECT_COLOR_WOOD := Color("3ac330") # 木元素的纯绿色攻击颜色
const BATTLE_RESULT_PANEL_POSITION := Vector2(460, 144) # 结算页放在1280×720设计画布正中央
const BATTLE_RESULT_PANEL_SIZE := Vector2(360, 432) # 居中结算页容纳奖励、导出、其他单位统计、查看战场和继续按钮
const OTHER_BATTLE_STATISTICS_DIALOG_SIZE := Vector2i(700, 400) # 其他单位统计窗尺寸，内容较多时滚动查看
signal battle_departure_requested(state: BattleSquadState)

enum WorldView { BATTLEFIELDS, COLLECTION }
enum BookPage { REGULAR, RECENT, MENU }

enum GamePhase {
	PREPARE,
	BATTLE,
	RESULT,
}

var current_phase: GamePhase = GamePhase.PREPARE
var selected_card: CardData
var selected_board_row: BattlefieldRow
var selected_board_slot: BoardSlot
# 点击携带与 Godot 原生拖拽共用同一种拖拽数据字典，避免两套规则分叉。
var _click_carry_data: Dictionary = {}
var gamepad_carry_position := Vector2.INF
var _click_carry_preview: Control
var _native_carry_data: Dictionary = {} # 统一跟踪原生卡牌/装备拖拽的当前目标
var _rune_scrape_last_pointer: Vector2 = Vector2.INF # 连续刮擦的上一画布坐标；脱离检视卡后会清空
var _rune_scrape_last_inside_surface: bool = false # 只有连续留在检视面内才插值，避免从贴纸页跨屏连线
var _rune_scraper_mode: bool = false # 只有主动进入刮刀模式后才接收刮擦输入
var _rune_scrape_button_held: bool = false # 左键按住时才沿鼠标路径连续刮擦
var _rune_scrape_locked_index: int = -1
var _rune_scrape_sticker_consumed_this_stroke: bool = false # 移除贴纸后要求下一次独立按键再刮底层
var _rune_scraper_paid_slots: Dictionary = {} # 当前刮刀模式内已付费槽；退出时统一完整揭晓
var _rune_scraper_drag_data: Dictionary = {} # 刀头相对鼠标的固定命中形状
var gamepad_scraper_position := Vector2.INF
var _rune_scraper_visual: TextureRect
var _rune_scraper_return_tween: Tween
var _rune_scraper_previous_mouse_mode := Input.MOUSE_MODE_VISIBLE
const SCRAPER_RETURN_DURATION: float = 0.22 # 手持刮刀取消后飞回凹槽的秒数
var _native_carry_update_frame := -1
var _native_carry_update_pointer := Vector2.INF
var _native_carry_last_target: Dictionary = {}
var _native_carry_pointer := Vector2.ZERO
var _secret_mission_check_queued := false
var _battlefield_clock_check_queued: bool = false
var _equipment_drop_profile_started_usec := 0
var _equipment_drop_profile_last_usec := 0
var _equipment_drop_profile_sections: Dictionary = {}
var _equipment_drop_profile_active := false
var _battle_performance_trace_enabled: bool = false
var _battle_trace_frame_samples: Array[Dictionary] = []
var _battle_trace_drag_preview_usec: int = 0
var _battle_trace_state_sync_usec: int = 0
var _battle_trace_effect_dispatch_usec: int = 0
var _battle_trace_last_advance_total_usec: int = 0
var _battle_trace_last_exact_snap_total_usec: int = 0
var _battle_trace_previous_frame_usec: int = 0
var _battle_trace_page_turn_usec: int = 0
var _battle_trace_start_usec: int = 0
var _battle_trace_result_usec: int = 0
var current_world_view: WorldView = WorldView.COLLECTION
var _tabletop_panels_parked := false
var _tabletop_park_tween: Tween
var _tabletop_park_button: TextureButton
var current_collection_page: int = 0
var active_rarity_filters: Array[int] = []
var active_element_filters: Array[int] = []
var active_action_filters: Array[int] = []
var active_card_type_filters: Array[int] = []
var search_query: String = ""
var recently_returned_cards: Array[CardData] = []
var recently_returned_owned_cards: Array[OwnedCard] = [] # 最近页与卡面定义并行保存，避免同名卡错绑实例
var collection_bookmark_active: bool = false
var _regular_collection_page_before_bookmark: int = 0
var last_page_turn_method: StringName = &""
var _view_tween: Tween
var _drag_view_hold_seconds := 0.0
var _player_avatar_turn_tween: Tween
var _player_avatar_frame_index: int = 0
var _hero_piece := preload("res://scripts/ui/hero_piece.gd").new()
const HeroSpeech = preload("res://scripts/ui/hero_speech_bubble.gd")
const GameplayTeachingToast = preload("res://scripts/ui/gameplay_teaching_toast.gd")
const RUNE_TEACHING_SAVE_RETRY_MS := 1500 # 教学保存失败后再次尝试的间隔
var _hero_speech: HeroSpeech
var _gameplay_teaching_toast: GameplayTeachingToast
var _discovered_rune_teachings: Dictionary = {}
var _rune_teaching_announcements: Array[Dictionary] = []
var _rune_teaching_retry_at := 0
var _page_tween: Tween
var _action_tab_tween: Tween
var _card_type_tab_tween: Tween
var _recent_bookmark_shake_tween: Tween
var _page_turn_overlay: Control
var _battle_snapshot: BattlePreparationSnapshot
var _battle_state_slots: Dictionary = {}
var _battle_display_refresh_queued := false
var _battle_log_refresh_queued := false
var battle_departure_count: int = 0
var battle_speed_index: int = 0
var _active_battle_departures: int = 0
var _pending_battle_result: BattleController.Result = BattleController.Result.NONE
var _battle_log_entries: Array[BattleLogEntry] = []
var _next_direct_effect_log_id: int = 1
var _battle_log_by_group: Dictionary = {}
var _battle_generation: int = 0
var _pending_battle_damage_numbers: Dictionary = {}
var _completed_battle_departures: Array[Dictionary] = []
var _battle_departure_flush_queued: bool = false
var _next_battle_instance_sequence: int = 1
var _resume_battle_instance_id: StringName = &"" # 战斗中退出读档后，下一次开战复用原战斗身份

var owned_card_collection := OwnedCardCollection.new()
var lineup_workspace: Control # 隔离编队桌复用准备操作和卡面，不进入玩家存档流程
var _card_definition_resources: Dictionary = {} # 本局共用项目原定义，实例变体只写到本次查询的副本
@export_range(0, 20, 1) var spell_preparation_capacity: int = 10 # 当前英雄可准备的法术实例上限；英雄容量系统接入前由此处配置
var spell_header_light_settings := SpellHeaderLightSettings.new()
var prepared_spell_instance_ids: Array[StringName] = []
var settlement_journal := RunSettlementJournal.new()
var run_reward_state := RunRewardState.new()
var battle_settlement_service := BattleSettlementService.new()
signal profile_stage_changed

const ProfileProgressData = preload("res://scripts/data/profile_progress.gd")
var profile_progress := ProfileProgressData.new()
var _profile_before_battle: Dictionary = {}
var run_save_service := RunSaveService.new()
var resource_board_state := ResourceBoardState.new()
var player_resource_tray: Control
const SIDE_TRAY_SLIDE_SECONDS: float = 0.32 # 两侧资源和法术托盘向中央收起、向两边展开的秒数
const ENEMY_SPELL_TRAY_POSITION := Vector2(1079, 38) # 敌方法术托盘展开时的世界坐标
const ENEMY_RESOURCE_TRAY_STOWED := Vector2(189, ENEMY_RESOURCE_TRAY_POSITION.y) # 资源区收进棋盘左缘，把手也进入棋盘后方
const ENEMY_SPELL_TRAY_STOWED := Vector2(896, ENEMY_SPELL_TRAY_POSITION.y) # 195像素宽的法术区收至棋盘右缘内
const PLAYER_SPELL_TRAY_STOWED := Vector2(ENEMY_RESOURCE_TRAY_STOWED.x, SPELL_PREPARATION_TRAY_POSITION.y) # 左下沿同一箱边收起
const PLAYER_RESOURCE_TRAY_STOWED := Vector2(ENEMY_SPELL_TRAY_STOWED.x - 4, PLAYER_RESOURCE_TRAY_POSITION.y) # 资源板比法术板宽 4 像素
var _side_tray_tweens: Dictionary = {}
var enemy_resource_tray: Control
var _last_battle_settlement_result: Dictionary = {}
var battle_reward_chest: BattleRewardChest
var _last_run_persistence_result: Dictionary = {}
var _startup_runtime_snapshot: Dictionary = {}

@export var collection_cards: Array[CardData] = [] # 场景初始定义及旧UI派生数组；可变所有权以OwnedCardCollection为准
@export var collection_card_scale: float = 1.0 # 收藏区域中卡牌的基础缩放倍率

var phase_label: Label
var play_area_label: Label
var world_content: Control
var front_row: BattlefieldRow
var back_row: BattlefieldRow
var enemy_back_row: BattlefieldRow
var enemy_front_row: BattlefieldRow
var collection_viewport: Control
var _collection_book: RunCollectionBook
var _adjacent_pages: CollectionPageBuffer
var collection_card_row: Control
var collection_drop_zone: Control
var spell_preparation_tray: Control
var spell_cast_presentation: CardView
var spell_cast_presentation_tween: Tween
var drag_mode_button: Button
var enemy_avatar: TextureRect
var battle_speed_bar: Control
var battle_time_bar: Control
var enemy_spell_preparation_tray: Control
var battle_seed_panel: PanelContainer
var battle_seed_title: Label
var battle_seed_spin: SpinBox
var battle_seed_random_button: Button
var battle_log_panel: PanelContainer
var battle_log_button: Button
var battle_log_text: RichTextLabel
var formula_popup: PanelContainer
var formula_popup_text: RichTextLabel
var _formula_popup_hide_generation: int = 0
var battle_effect_layer: Control
var _fatigue_storm_visual: ColorRect
var player_avatar_button: TextureButton
var battle_volume_slider: HSlider
var battle_audio_service: Variant
var celestial_indicators: CelestialIndicatorController
var start_battle_button: Button
var _viewing_result_battlefield: bool = false
var _return_to_result_button: Button
var _other_battle_statistics_button: Button
var _other_battle_statistics_dialog: AcceptDialog
var _other_battle_statistics_text: RichTextLabel
var battle_result_panel: Panel
var battle_result_label: Label
var battle_result_summary_label: RichTextLabel
var export_battle_data_button: Button
var battle_export_status_label: Label
var restart_battle_button: Button
var continue_next_level_button: Button
var battle_diagnostic_file_dialog: FileDialog
var battle_diagnostic_message_dialog: AcceptDialog
var battle_controller: BattleController
var _battle_diagnostic_recorder: BattleDiagnosticRecorder
var search_edit: LineEdit
var search_button: Button
var clear_search_button: Button
var search_filter_art: NinePatchRect
var rarity_buttons: Control
var card_type_filter_tabs: Control
var element_buttons: Control
var action_filter_tabs: Control
var left_edge_button: Button
var right_edge_button: Button
var left_page_number_label: Label
var right_page_number_label: Label
var recent_bookmark_button: TextureButton
var menu_bookmark_button: TextureButton
var regular_pages_art: Control
var regular_left_page_art: TextureRect
var regular_right_page_art: TextureRect
var recent_left_page_art: TextureRect
var recent_right_page_art: TextureRect
var emblem_library: Variant
var _emblem_library_parent: Control
var _emblem_fusion_overlay: Control
var _emblem_recipe_discovery = EmblemRecipeDiscoveryScript.new()
var _inspection_overlay: Variant
var _inspection_carry_layer: Control
var _inspection_card_view: CardView
var _inspection_owned_card: OwnedCard
var _inspection_card_data: CardData
var _inspection_previous_tree_paused := false
var _manual_pause_requested: bool = false
var _inspection_pause_requested: bool = false
var _special_spell_pause_requested: bool = false
var _inspection_effect_layer_was_visible := true
var _inspection_surface: InspectionCardSurface
var _inspection_source_view: Control
var _shop_pack_opening := false
var _shop_pack_payment: ShopCoins
var _shop_sale_coins: ShopCoins
var _shop_pack_pending_gold := 0
var _card_pack_opening: CardPackOpeningScript
var _sticker_pack_opening: StickerPackOpeningScript
var _toolbox_overlay: Control
var _toolbox_layout := {}
var _toolbox_tween: Tween
var _toolbox_closing := false
const TOOLBOX_OPEN_SECONDS := 0.28 # 独立贴纸页展开和收起时，位置与缩放过渡的时长
const TOOLBOX_OPEN_POSITION := Vector2(24, 64) # 独立贴纸页在画面左侧完整展开的位置
const TOOLBOX_BACKDROP_ALPHA := 0.25 # 贴纸页展开时背景压暗的不透明度
var _click_carry_layer: Control
var _inspection_statistics_suppression_snapshot: Array[Dictionary] = []
var _inspection_dim: ColorRect
var _inspection_library_toggle: Button
var _inspection_library_expanded := false
var _last_minion_inspection_library_expanded: bool = false
var _inspection_has_library_toolbox: bool = false
var _inspection_read_only: bool = false
var _show_battle_target_priority: bool = false
var _inspection_tween: Tween
var _inspection_entrance: Tween
var _inspection_library_original_parent: Control
var _inspection_library_original_canvas_transform := Transform2D.IDENTITY
var _inspection_library_original_layout: Dictionary = {}
var _inspection_library_original_z_index := 0
var _inspection_library_original_scroll := 0
var _inspection_library_transform_saved := false
var _inspection_placement_tween: Tween
var _inspection_placement_visual: Polygon2D
var _inspection_placement_in_progress := false
var _inspection_closing := false
var _next_developer_emblem_instance: int = 1
var _developer_console: Variant
var _developer_event_test: RefCounted
var _escape_pause_menu: EscapePauseMenu
var _escape_menu_pause_requested := false
var _world_view_before_escape_menu: WorldView
var _search_text_before_escape_menu := ""
var _task_hint_pause_requested := false
const INSPECTION_STICKER_FLIGHT_DURATION: float = 0.18 # 纹章与元素贴纸从抓取位置飞入槽位的动画时长
const INSPECTION_LIBRARY_SCALE: float = 4.0 # 检视贴纸页与卡牌同为局部4倍显示
const INSPECTION_LIBRARY_REVEAL: float = 72.0 # 收起时贴纸页露出可点击的边缘宽度
const INSPECTION_LIBRARY_GAP: float = 24.0 # 展开贴纸页与卡牌实体可见边界之间的间隔
const INSPECTION_LIBRARY_TOGGLE_DURATION: float = 0.24 # 贴纸页收展和卡牌让位的动画时长
const INSPECTION_STAT_RETURN_HOLD := 0.04 # 数字合拢后，单值与原卡交接前的最短停留时间
const INSPECTION_EFFECT_BOX_WIDTH: float = 260.0 # 长文本说明框的逻辑宽度，高度随正文增长
const INSPECTION_EFFECT_BOX_TOP: float = 88.0 # 效果与关键词说明避开右上角分辨率栏和检视翻面按钮
var _last_chaos_reroll_day_token: StringName = &""
var ordinary_shop_service: Variant
var ordinary_shop_layer: Control
var ordinary_shop_panel: PanelContainer
var ordinary_shop_offer_list: Control
var _shop_open_tween: Tween
var _shop_motion_root: Control
var ordinary_shop_status: Label
var ordinary_shop_entry_button: Button
var debug_new_shop_button: Button
var _shop_card_service_panel: Control
var _shop_service_slot: PanelContainer
var _shop_board_view: Control
var _shop_service_card_id: StringName = &""
var _shop_service_sticker_id: StringName = &""
var _shop_service_undo: Dictionary = {} # 当前服务页上一笔交易；离页、放新卡或使用提取结果后清空
var _shop_procurement_action: int = -1
var _shop_procurement_button: Button
var _shop_action_filters: HBoxContainer
var _shop_exchange_panel: Control
var _shop_exchange_slots: Array[PanelContainer] = []
var _shop_exchange_ids: Array[StringName] = []
var _shop_exchange_confirm: Button
var _shop_exchange_status: Label
var _shop_exchange_animation: Control
var _card_acquisition: CardAcquisition
var ordinary_shop_open := false
var _ordinary_shop_previous_world_view: WorldView = WorldView.COLLECTION
var scraper_count: int = 0
const DEFAULT_RUN_SAVE_PATH := "user://project_card_run.json"
var run_save_path: String = DEFAULT_RUN_SAVE_PATH
var _run_diagnostics: RefCounted
var _run_diagnostic_dialog: FileDialog
var _run_diagnostic_pending := false


func _build_scene_structure() -> void:
	# 三段世界使用同一坐标系；切视角只移动 WorldContent，不分别搬动卡牌。
	var background := ColorRect.new()
	background.name = "Background"
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.color = Color("18252a")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.z_index = -1000
	add_child(background)
	var world := Control.new()
	world.name = "WorldContent"
	world.unique_name_in_owner = true
	world.mouse_filter = Control.MOUSE_FILTER_IGNORE # 世界节点只负责布局，不截断父级的令牌中心拖放判定
	world.size = Vector2(1280, 1240) # 保留原稿世界高度，屏幕视口仍为1280×720
	add_child(world)
	world.add_child(WOOD_WORLD.instantiate())
	world.add_child(TABLECLOTH.instantiate())
	world.add_child(BATTLE_CASE.instantiate())
	_build_battle_brocade(world)
	_build_board_section(world, "EnemyBoardSection", 0.0, true)
	_build_board_section(world, "PlayerBoardSection", WORLD_SECTION_HEIGHT, false)
	_build_resource_preparation_trays(world)
	_build_spell_preparation_tray(world)
	_build_collection_section(world)
	_build_enemy_avatar(world)
	_build_battle_hud(world)
	_build_battle_result_panel()
	_assign_runtime_owner(world)
	_build_ordinary_shop_interface()
	_build_tabletop_park_button(world)
	_build_developer_console()
	_build_escape_pause_menu()
	_build_click_carry_layer()


func _build_battle_brocade(parent: Control) -> void:
	var target_y: Array[int] = [33, 188, 367, 522] # 沿用四排锦缎的世界顶边，编队编辑器可独立隐藏
	for index: int in 4:
		var row := BATTLE_CUSHION.instantiate() as TextureRect
		row.name = "BattlefieldBrocade%d" % index
		row.position = Vector2(222, target_y[index])
		row.z_index = -60
		row.modulate = Color("ab5264") if index < 2 else Color("577acc") # 敌我软垫涂装
		parent.add_child(row)


func _build_developer_console() -> void:
	var console_layer := CanvasLayer.new()
	console_layer.name = "DeveloperConsoleLayer"
	console_layer.layer = DEVELOPER_CONSOLE_CANVAS_LAYER
	add_child(console_layer)
	_developer_event_test = preload("res://scripts/flow/developer_event_test.gd").new(self)
	_developer_console = DEVELOPER_CONSOLE_SCRIPT.new()
	_developer_console.host = self
	_developer_console.name = "DeveloperConsole"
	_developer_console.visible = false
	_developer_console.command_submitted.connect(_on_developer_console_command_submitted)
	console_layer.add_child(_developer_console)


func _build_ordinary_shop_interface() -> void:
	ordinary_shop_layer = Control.new()
	ordinary_shop_layer.name = "OrdinaryShopLayer"
	ordinary_shop_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ordinary_shop_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ordinary_shop_layer.theme = Theme.new()
	ordinary_shop_layer.theme.default_font = BATTLE_LOG_FONT
	ordinary_shop_layer.z_index = 2500 # 商店高于战场，低于检视、资源详情与暂停
	add_child(ordinary_shop_layer)
	_shop_motion_root = Control.new()
	_shop_motion_root.name = "ShopMotionRoot"
	_shop_motion_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shop_motion_root.z_as_relative = false
	_shop_motion_root.z_index = ordinary_shop_layer.z_index # 换到WorldContent收板时仍保留商店绘制层，不被战场卡穿透
	ordinary_shop_layer.add_child(_shop_motion_root)
	ordinary_shop_panel = PanelContainer.new()
	ordinary_shop_panel.name = "OrdinaryShopPanel"
	ordinary_shop_panel.position = preload("res://scripts/ui/tabletop_art.gd").SCREEN_POSITION
	ordinary_shop_panel.size = Vector2(902, 351) # 新商店棋盘保持902×351原生尺寸
	ordinary_shop_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	ordinary_shop_panel.visible = false
	_shop_motion_root.add_child(ordinary_shop_panel)
	_shop_board_view = preload("res://scripts/ui/shop_board_view.gd").new()
	ordinary_shop_panel.add_child(_shop_board_view)
	# 状态文字先建立，棋盘组件的同步方法始终可以读取它。
	ordinary_shop_status = Label.new()
	ordinary_shop_status.name = "OrdinaryShopStatus"
	ordinary_shop_status.position = Vector2(68, 311) # 提示放在棋盘下沿，不挤占商品和服务槽
	ordinary_shop_status.size = Vector2(795, 26) # 下沿单行状态可用范围
	ordinary_shop_status.clip_text = true
	ordinary_shop_status.add_theme_font_size_override("font_size", 13) # 棋盘状态提示字号
	ordinary_shop_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shop_board_view.initialize(self)
	_shop_board_view.add_child(ordinary_shop_status)
	var close := preload("res://scripts/ui/tabletop_art.gd").button(_shop_board_view, "离店", Vector2(780, 308), load("res://assets/ui/shop_event_20261020/service_button.png"), _toggle_ordinary_shop)
	close.name = "LeaveShopButton"
	ordinary_shop_status.size.x = 440 # 状态提示右侧留出刮刀、刷新和离店操作行
	ordinary_shop_entry_button = Button.new()
	ordinary_shop_entry_button.name = "OrdinaryShopEntryButton"
	ordinary_shop_entry_button.text = "商店"
	ordinary_shop_entry_button.position = Vector2(1160, 74) # 保留原商店入口，避开棋盘
	ordinary_shop_entry_button.size = Vector2(92, 32) # 商店入口命中尺寸
	ordinary_shop_entry_button.pressed.connect(_toggle_ordinary_shop)
	ordinary_shop_layer.add_child(ordinary_shop_entry_button)
	debug_new_shop_button = Button.new()
	debug_new_shop_button.name = "DebugNewShopButton"
	debug_new_shop_button.visible = false
	debug_new_shop_button.pressed.connect(_start_new_ordinary_shop)
	ordinary_shop_layer.add_child(debug_new_shop_button)
	ordinary_shop_panel.visibility_changed.connect(func():
		if not ordinary_shop_panel.visible:
			if is_instance_valid(_shop_open_tween): _shop_open_tween.kill()
			_shop_motion_root.position.y = 0.0
		(get_node("%EnemyBoardSection") as Control).visible = not ordinary_shop_panel.visible
	)


func _toggle_ordinary_shop() -> void:
	if is_instance_valid(_shop_pack_payment): return
	if current_phase != GamePhase.PREPARE or ordinary_shop_service == null: return
	var before_inventory: Array[Dictionary] = emblem_library.get_inventory_state()
	if ordinary_shop_open:
		_hero_speech.dismiss()
	_close_toolbox_inspection(false)
	if maze_controller != null:
		if ordinary_shop_open:
			if not maze_controller.leave_shop(true):
				return
		elif maze_controller.run.step != ShortMazeRunState.Step.EVENT or maze_controller.run.get_round_kind() != "shop":
			return
	if current_phase != GamePhase.PREPARE or ordinary_shop_service == null:
		return
	_close_shop_card_services()
	ordinary_shop_open = not ordinary_shop_open
	if ordinary_shop_open:
		if not ordinary_shop_panel.visible:
			_ordinary_shop_previous_world_view = current_world_view
		set_world_view(WorldView.BATTLEFIELDS)
	else:
		_play_shop_close_animation()
	if ordinary_shop_open:
		ordinary_shop_panel.visible = true
	if ordinary_shop_open and ordinary_shop_service.offers.is_empty():
		_generate_ordinary_shop(false, false)
	elif not ordinary_shop_open and maze_controller == null:
		var save_error := save_run_to_path(run_save_path)
		ordinary_shop_status.text = "已保存本局" if save_error == OK else "离店存档失败（错误码 %d）" % save_error
		if save_error != OK:
			emblem_library.restore_inventory_state(before_inventory)
			ordinary_shop_open = true
			_play_shop_open_animation()
		play_area_label.text = ordinary_shop_status.text
	if ordinary_shop_open:
		_refresh_ordinary_shop_panel()
		_play_shop_open_animation()
	if maze_controller != null:
		maze_controller.refresh()
	_refresh_side_trays()


func _play_shop_open_animation() -> void:
	if is_instance_valid(_shop_open_tween):
		_shop_open_tween.kill()
	_shop_motion_root.position.y = SHOP_OPEN_OFFSET
	_shop_open_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_shop_open_tween.tween_property(_shop_motion_root, "position:y", SHOP_OPEN_OVERSHOOT, SHOP_OPEN_DURATION)
	_shop_open_tween.tween_property(_shop_motion_root, "position:y", 0.0, SHOP_REBOUND_DURATION)


func _play_shop_close_animation() -> void:
	if is_instance_valid(_shop_open_tween):
		_shop_open_tween.kill()
	_shop_open_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_shop_open_tween.tween_property(_shop_motion_root, "position:y", SHOP_OPEN_OFFSET, SHOP_CLOSE_DURATION)
	_shop_open_tween.tween_callback(func():
		ordinary_shop_panel.visible = false
		set_world_view(WorldView.BATTLEFIELDS if maze_controller != null else _ordinary_shop_previous_world_view)
		if maze_controller != null:
			maze_controller.refresh()
	)


func _get_shop_card_definitions() -> Array[CardData]:
	var result: Array[CardData] = []
	for value: Variant in _build_card_definition_registry(true).values():
		if value is CardData:
			result.append(value as CardData)
	return result


func task_help_text(tutorial_only: bool) -> String:
	var lines: Array[String] = []
	if tutorial_only:
		for key: String in profile_progress.profile.tutorial.get("read_hints", []):
			if profile_progress.profile.tutorial.get("hint_texts", {}).has(key):
				# 已阅资格仍读存档，正文使用当前目录，避免旧快照继续显示过期称谓。
				var hint := TaskCatalog.teaching_hint(key)
				if key.begins_with("tutorial:step:") and hint.is_empty(): continue
				lines.append(TaskCatalog.teaching_archive(hint) if not hint.is_empty() else profile_progress.profile.tutorial.hint_texts[key])
		return "\n\n".join(lines) if not lines.is_empty() else "暂无已阅操作教学。"
	for category: String in ["main", "side"]:
		var selected: Dictionary = profile_progress.run.tasks.get(category, {})
		if selected.is_empty(): continue
		var task := TaskCatalog.get_task(selected.id)
		if task.is_empty(): continue
		var state := "已完成" if selected.completed else "挑战中"
		var progress := "已完成"
		if selected.progress.get("five_elements_pending", false) and not selected.completed:
			progress = "待本场结算"
		elif category == "main":
			progress = "已完成%d天" % int(selected.progress.get("completed_days", 0))
		elif not selected.completed:
			progress = "成功融合%d／5次" % int(selected.progress.get("fusion_count", 0)) if selected.id == "witch_cauldron" else "等待五元素小队正式参战"
		lines.append("%s · %s · %s\n目标：%s\n进度：%s\n永久奖励：%s" % [
			"主线" if category == "main" else "支线", task.source["名称"], state, task.source["目标"], progress, task.source["永久奖励"]
		])
	return "\n\n".join(lines) if not lines.is_empty() else "本局未携带任务。"


func character_definition(speaker_name: String) -> CardData:
	if speaker_name.is_empty(): return null
	if _card_definition_resources.is_empty(): _build_card_definition_registry()
	for definition: CardData in _card_definition_resources.values():
		if definition.display_name == speaker_name or definition.display_name.contains(speaker_name): return definition
	return null


func character_portrait(speaker_name: String) -> Texture2D:
	if speaker_name.begins_with("伊奥恩") or speaker_name == "主角": return player_avatar_button.texture_normal
	var definition := character_definition(speaker_name)
	return definition.art_texture if definition != null else null


func show_gameplay_teaching(key: String, seconds: float = GameplayTeachingToast.DEFAULT_SECONDS, run_while_paused: bool = false) -> bool: # seconds控制非必要教学横条的停留时长
	var hint := TaskCatalog.teaching_hint(key)
	if hint.is_empty() or not profile_progress.hint_pending(key, hint).teaching: return false
	if not _save_gameplay_teachings({key: hint}): return false
	_gameplay_teaching_toast.notify(key, hint.title, seconds, run_while_paused)
	return true


func _save_gameplay_teachings(hints: Dictionary) -> bool:
	var before: Dictionary = profile_progress.profile.tutorial.duplicate(true)
	var before_battle: Dictionary = {}
	for key: String in hints:
		profile_progress.record_hint_read(key, hints[key], {"story": false, "teaching": true})
	if not _profile_before_battle.is_empty():
		before_battle = _profile_before_battle.profile.tutorial
		_profile_before_battle.profile.tutorial = profile_progress.profile.tutorial.duplicate(true)
	if _save_gameplay_teaching_archive() != OK:
		profile_progress.profile.tutorial = before
		if not _profile_before_battle.is_empty(): _profile_before_battle.profile.tutorial = before_battle
		return false
	return true


func _save_gameplay_teaching_archive() -> Error:
	var saved := run_save_service.load_checkpoint(run_save_path)
	if not saved.success:
		# 正式对局已有检查点；独立预览或首次创建时沿用普通存档入口。
		return save_run_to_path(run_save_path) if saved.reason == "save_file_missing" else ERR_FILE_CORRUPT
	var checkpoint: Dictionary = saved.checkpoint
	if not checkpoint.has("profile_progress"): return save_run_to_path(run_save_path)
	# 只更新知识记录，刮符文、贴纸及战斗运行态仍由原有存档时机处理。
	var progress: Variant = checkpoint.profile_progress
	if not progress is Dictionary or not progress.get("profile") is Dictionary or not progress.profile.get("tutorial") is Dictionary:
		return ERR_INVALID_DATA
	var tutorial: Dictionary = progress.profile.tutorial
	tutorial["read_hints"] = profile_progress.profile.tutorial.read_hints
	tutorial["hint_texts"] = profile_progress.profile.tutorial.hint_texts
	return run_save_service.save_checkpoint(run_save_path, checkpoint)


func _observe_rune_teaching(pattern: RunePatternResult) -> void:
	# 全空或全未揭晓也显示「混沌」，有实际生效的符文才算首次达成。
	if pattern.element_counts.is_empty(): return
	var key := TaskCatalog.rune_teaching_key(pattern.pattern_type)
	if not profile_progress.profile.tutorial.read_hints.has(key):
		_discovered_rune_teachings[key] = true


func _update_rune_teachings() -> void:
	# 刮擦和拖拽都可能正在改写阵容；等操作结束再保存，避免打断输入或保存临时状态。
	if (
		not _discovered_rune_teachings.is_empty()
		and Time.get_ticks_msec() >= _rune_teaching_retry_at
		and not _rune_scrape_button_held and _rune_scraper_paid_slots.is_empty()
		and _click_carry_data.is_empty() and _native_carry_data.is_empty()
	):
		var hints := {}
		for key: String in _discovered_rune_teachings:
			if not profile_progress.profile.tutorial.read_hints.has(key):
				hints[key] = TaskCatalog.teaching_hint(key)
		if not hints.is_empty() and not _save_gameplay_teachings(hints):
			_rune_teaching_retry_at = Time.get_ticks_msec() + RUNE_TEACHING_SAVE_RETRY_MS
		else:
			_discovered_rune_teachings.clear()
			for key: String in hints:
				_rune_teaching_announcements.append({"key": key, "title": hints[key].title, "hero_line": hints[key].hero_line})
	if _rune_teaching_announcements.is_empty():
		return
	if not player_avatar_button.is_visible_in_tree() or is_instance_valid(_inspection_overlay):
		return
	var task_hint := get_node_or_null("TaskHint")
	if task_hint != null:
		var step := String(task_hint.get_meta("hint_key", "")).trim_prefix("tutorial:step:")
		if not task_hint._hero_done or not task_hint._narrative_done or step == "squad_sources" or step in ShortMazeController.SQUAD_TEACHING_STEPS:
			return
	for announcement: Dictionary in _rune_teaching_announcements:
		if not announcement.get("shown", false):
			_gameplay_teaching_toast.notify(announcement.key, announcement.title)
			announcement["shown"] = true
	if _hero_speech.visible: return
	var announcement: Dictionary = _rune_teaching_announcements.pop_front()
	if not String(announcement.hero_line).is_empty(): hero_say(announcement.hero_line)


func gameplay_teaching_entries() -> Array[Dictionary]:
	var entries := TaskCatalog.teaching_entries()
	for key: String in profile_progress.profile.tutorial.hint_texts:
		if key in TaskCatalog.RETIRED_TEACHING_KEYS: continue
		if entries.any(func(entry: Dictionary): return entry.key == key): continue
		var archived := String(profile_progress.profile.tutorial.hint_texts[key]).split("\n", true, 1)
		entries.append({"key": key, "title": archived[0], "text": archived[1] if archived.size() > 1 else ""})
	return entries


func _open_gameplay_teaching(key: String) -> void:
	_hero_speech.dismiss(true)
	if is_instance_valid(_inspection_overlay):
		get_viewport().gui_release_focus()

		_escape_pause_menu.open_teaching_book(key)
		_sync_battle_pause_owners()
	else:
		_show_collection_menu(key)


func _close_inspection_teaching() -> void:
	_escape_pause_menu.close_teaching_book()
	_sync_battle_pause_owners()


func _build_gameplay_teaching_toast() -> void:
	var layer := CanvasLayer.new()
	layer.name = "GameplayTeachingLayer"
	layer.layer = 3900 # 教学通知高于普通弹层，低于Esc暂停菜单
	add_child(layer)
	visibility_changed.connect(func(): layer.visible = is_visible_in_tree())
	_gameplay_teaching_toast = GameplayTeachingToast.new()
	_gameplay_teaching_toast.name = "GameplayTeachingToast"
	_gameplay_teaching_toast.entry_requested.connect(_open_gameplay_teaching)
	layer.add_child(_gameplay_teaching_toast)


func _track_task_battle_progress() -> void:
	if current_phase != GamePhase.BATTLE or TaskCatalog.selected(profile_progress, "side") != "portable_runes": return
	var task: Dictionary = profile_progress.run.tasks.side
	if task.completed or task.progress.get("five_elements_pending", false): return
	for state: BattleSquadState in battle_controller.player_states:
		if not state.alive or state.current_health <= 0.0 or state.is_banished: continue
		var elements := {}
		for slot: Dictionary in state.get_active_rune_slots():
			var element := int(slot.get("element", -1))
			if element in range(5): elements[element] = true
		if elements.size() == 5:
			task.progress["five_elements_pending"] = true
			hero_say("便携符文已达标，待本场结算。")
			return


func commit_pending_side_task(target: ProfileProgress = null) -> void:
	if target == null: target = profile_progress
	var id := TaskCatalog.selected(target, "side")
	if id != "portable_runes" or target.run.tasks.side.completed: return
	if target.run.tasks.side.progress.get("five_elements_pending", false): target.complete_task(id, TaskCatalog.rewards_for(id))


func is_smith_tutorial() -> bool:
	return short_maze_enabled and TaskCatalog.selected(profile_progress, "main") == "tutorial"


func run_pack_enabled(id: String) -> bool:
	if not short_maze_enabled or profile_progress.run.get("enabled_unlocks", {}).is_empty(): return true
	return profile_progress.enabled("packs", id) or (id == "emblem_pack" and TaskCatalog.selected(profile_progress, "main") == "supply_first")


func run_item_enabled(id: String) -> bool:
	if not short_maze_enabled or profile_progress.run.get("enabled_unlocks", {}).is_empty(): return true
	if id == "scraper" and unlimited_scraper(): return true
	return profile_progress.enabled("items", id) or (id == "emblem_fusion" and TaskCatalog.selected(profile_progress, "side") == "witch_cauldron") or (id == "scraper" and profile_progress.run.tasks.get("main", {}).get("id", "") == "tutorial" and profile_progress.run.tasks.main.progress.get("smith_received", false))


func unlimited_scraper() -> bool:
	if is_instance_valid(lineup_workspace): return true
	return bool(profile_progress.run.get("secret_mission_unlimited_scraper", false)) or TaskCatalog.selected(profile_progress, "main") == "tutorial" and profile_progress.run.tasks.main.progress.get("smith_received", false)


func apply_run_unlocks() -> void:
	if not short_maze_enabled or profile_progress.run.get("enabled_unlocks", {}).is_empty(): return
	var allowed: Array = profile_progress.run.enabled_unlocks.packs.duplicate()
	ordinary_shop_service.config.allowed_pack_ids = allowed
	ordinary_shop_service.config.exclude_resource_related_cards = is_smith_tutorial()
	ordinary_shop_service.config.exclude_spell_cards = is_smith_tutorial()
	ordinary_shop_service.config.scraper.always_available = run_item_enabled("scraper")
	var unlocks := {}
	for pair: Array in [["光贴纸", "light"], ["暗贴纸", "dark"], ["水贴纸", "water"], ["火贴纸", "fire"], ["木贴纸", "wood"], ["万能贴纸", "universal"], ["混沌贴纸", "chaos"]]:
		unlocks[pair[1]] = run_item_enabled(pair[0])
	ordinary_shop_service.config.sticker_unlocks = unlocks
	ordinary_shop_service.sticker_packs_enabled = run_pack_enabled("emblem_pack")
	if not run_item_enabled("scraper"):
		scraper_count = 0
		emblem_library.set_scraper_count(0)


func _get_shop_sticker_definitions() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for definition: Dictionary in EmblemLibraryData.get_definitions():
		if String(definition.get("target", "emblem")) != "rune" and int(definition.get("rarity", -1)) < 0:
			continue
		result.append(definition)
	return result


func _get_all_held_stickers() -> Array[Dictionary]:
	var result := emblem_library.get_inventory_state() as Array[Dictionary]
	for owned: OwnedCard in owned_card_collection.get_cards():
		for states: Array[Dictionary] in [owned.emblem_slots, owned.wound_slots, owned.rune_stickers]:
			for state: Dictionary in states:
				if not state.is_empty():
					result.append(state.duplicate(true))
	for item: Dictionary in run_reward_state.pending_ground_items:
		if item.get("item_kind") == "emblem": result.append({"emblem_id": item.get("item_id", "")})
	for item: Dictionary in run_reward_state.pending_emblem_instances:
		result.append({"emblem_id": item.get("emblem_id", "")})
	return result


func _generate_ordinary_shop(is_refresh: bool, refresh_panel_on_success: bool = true) -> bool:
	var success: bool = ordinary_shop_service.refresh(
		_get_shop_card_definitions(),
		owned_card_collection.get_cards(),
		_get_shop_sticker_definitions(),
		_get_all_held_stickers(),
		maze_controller != null and maze_controller.story_shop_discount
	)
	if success and is_refresh:
		ordinary_shop_service.refresh_count += 1
	# 选路或首次开店成功后由开店入口刷新；失败仍即时保留原来的显示处理。
	if not success or refresh_panel_on_success:
		_refresh_ordinary_shop_panel()
	if not success:
		ordinary_shop_status.text = "当前卡池无法生成完整商品，商店状态没有改变"
	return success


func _refresh_ordinary_shop() -> void:
	if is_instance_valid(_shop_pack_payment): return
	if not ordinary_shop_open or ordinary_shop_service == null:
		return
	var price: int = ordinary_shop_service.refresh_price()
	if run_reward_state.gold < price:
		ordinary_shop_status.text = "金币不足：刷新需要%d金币" % price
		return
	if not _generate_ordinary_shop(true):
		return
	run_reward_state.gold -= price
	ordinary_shop_status.text = "商店已刷新，花费%d金币" % price
	_refresh_ordinary_shop_panel()


func _start_new_ordinary_shop() -> void:
	if not ordinary_shop_open:
		return
	var old_refresh_count: int = ordinary_shop_service.refresh_count
	ordinary_shop_service.refresh_count = 0
	if not _generate_ordinary_shop(false):
		ordinary_shop_service.refresh_count = old_refresh_count
		return
	ordinary_shop_status.text = "已生成新商店报价"
	var save_error := save_run_to_path(run_save_path)
	if save_error != OK:
		ordinary_shop_status.text = "新商店已生成；保存失败（错误码 %d）" % save_error
	_refresh_ordinary_shop_panel()


func _resolve_pending_random_cards() -> Dictionary:
	if ordinary_shop_service == null or run_reward_state.pending_random_card_requests.is_empty():
		return {"success": true, "cards": []}
	var all_definitions: Array[CardData] = []
	for value: Variant in _build_card_definition_registry().values():
		if value is CardData:
			all_definitions.append(value as CardData)
	var next_rng := RandomNumberGenerator.new()
	next_rng.seed = ordinary_shop_service.rng.seed
	next_rng.state = ordinary_shop_service.rng.state
	var current_owned := owned_card_collection.get_cards()
	var pending_cards: Array[CardData] = []
	var pending_sources: Array[StringName] = []
	var held_counts: Dictionary = ordinary_shop_service.count_owned_cards(current_owned)
	for request: Dictionary in run_reward_state.pending_random_card_requests:
		var parameters: Dictionary = request.get("parameters", {}) as Dictionary
		var requested_type := _random_reward_card_type(parameters)
		var requested_pack := String(parameters.get("pack_id", parameters.get("theme_id", "")))
		var minimum_rarity := _random_reward_rarity(parameters.get("minimum_rarity", "I"))
		var exact_rarity := _random_reward_rarity(parameters.get("rarity", "")) if parameters.has("rarity") else -1
		if requested_type < 0 or minimum_rarity < 0 or (parameters.has("rarity") and exact_rarity < 0):
			return {"success": false, "reason": "invalid_random_card_filter"}
		var held_unique: Dictionary = {}
		for owned: OwnedCard in current_owned:
			if owned.card_data.is_unique_while_owned():
				held_unique[owned.card_data.id] = true
		for chosen_card: CardData in pending_cards:
			if chosen_card.is_unique_while_owned():
				held_unique[chosen_card.id] = true
		# 无指定主题的奖励复用本局开放卡池；明确主题的特殊奖励仍遵守其自身规则。
		var reward_pool: Array[CardData] = ordinary_shop_service._eligible_cards(all_definitions, current_owned, held_unique) if requested_pack.is_empty() else all_definitions
		for _draw: int in int(request.get("amount", 0)):
			var candidates: Array[CardData] = []
			for definition: CardData in reward_pool:
				if not definition.is_available or definition.is_derived or definition.card_type != requested_type:
					continue
				if not requested_pack.is_empty() and String(definition.pack_id) != requested_pack:
					continue
				if int(definition.rarity) < minimum_rarity or (exact_rarity >= 0 and int(definition.rarity) != exact_rarity) or (definition.is_unique_while_owned() and held_unique.has(definition.id)):
					continue
				candidates.append(definition)
			var selected: CardData = ordinary_shop_service._draw_by_rarity_weights(candidates, next_rng, minimum_rarity, held_counts)
			if selected == null:
				return {"success": false, "reason": "no_random_card_candidate"}
			pending_cards.append(selected)
			pending_sources.append(StringName(request.entry_id))
			held_counts[selected.id] = int(held_counts.get(selected.id, 0)) + 1
			if selected.is_unique_while_owned():
				held_unique[selected.id] = true
	var previous_collection := owned_card_collection.capture_state()
	var previous_rng_state: int = ordinary_shop_service.rng.state
	var awards: Dictionary = {}
	for index: int in pending_cards.size():
		var awarded := owned_card_collection.create_card(pending_cards[index], next_rng, pending_cards)
		if awarded == null:
			owned_card_collection.restore_state(previous_collection)
			ordinary_shop_service.rng.state = previous_rng_state
			return {"success": false, "reason": "random_card_creation_failed"}
		var source := pending_sources[index]
		if not awards.has(source): awards[source] = []
		awards[source].append(awarded.instance_id)
	run_reward_state.pending_random_card_requests.clear()
	ordinary_shop_service.rng.state = next_rng.state
	return {"success": true, "cards": _shop_card_names(pending_cards), "awards": awards}


func _claim_pending_random_cards() -> void:
	# 旧存档待解析奖励复用同一个自动入库事务，不再提供商店领取按钮。
	var previous_cards := owned_card_collection.get_cards()
	var before_collection := owned_card_collection.capture_state()
	var before_reward := run_reward_state.capture_state()
	var before_rng: int = ordinary_shop_service.rng.state
	var result := _resolve_pending_random_cards()
	if not result.success:
		ordinary_shop_status.text = "随机卡奖励暂未入库：" + String(result.reason)
		return
	if result.cards.is_empty(): return
	if save_run_to_path(run_save_path) != OK:
		owned_card_collection.restore_state(before_collection)
		run_reward_state.restore_state(before_reward)
		ordinary_shop_service.rng.state = before_rng
		ordinary_shop_status.text = "奖励保存失败，已回退"
		return
	_sync_legacy_collection_cards()
	_play_card_acquisitions(_new_card_acquisition_entries(previous_cards))
	_build_collection_cards()
	ordinary_shop_status.text = "战后卡牌已入收藏：" + "、".join(result.cards)


func _random_reward_card_type(parameters: Dictionary) -> int:
	var value: Variant = parameters.get("card_type", parameters.get("type", "minion"))
	if value is int and int(value) >= 0 and int(value) < CardData.CardType.size():
		return int(value)
	var names := {"minion": CardData.CardType.MINION, "随从": CardData.CardType.MINION, "equipment": CardData.CardType.EQUIPMENT, "装备": CardData.CardType.EQUIPMENT, "spell": CardData.CardType.SPELL, "法术": CardData.CardType.SPELL, "resource": CardData.CardType.RESOURCE, "资源": CardData.CardType.RESOURCE}
	return int(names[String(value)]) if names.has(String(value)) else -1


func _random_reward_rarity(value: Variant) -> int:
	if value is int:
		return int(value) if int(value) >= 0 and int(value) < CardData.Rarity.size() else -1
	return ["I", "II", "III", "IV", "V"].find(String(value))


func _refresh_ordinary_shop_panel() -> void:
	if not is_instance_valid(ordinary_shop_offer_list) or ordinary_shop_service == null:
		return
	debug_new_shop_button.visible = false
	# 自由布局承载旧商品组件，卡面、叠包与购买报价仍保持原节点。
	var wallet := ordinary_shop_offer_list.get_node_or_null("ShopWallet") as HBoxContainer
	var display_row := ordinary_shop_offer_list.get_node_or_null("ShopDisplayRow") as Control
	if wallet == null:
		wallet = HBoxContainer.new()
		wallet.name = "ShopWallet"
		wallet.position = Vector2(160, 43) # 行动方向按钮位于定向采购按钮右侧
		ordinary_shop_offer_list.add_child(wallet)
		_shop_action_filters = HBoxContainer.new()
		_shop_action_filters.name = "ProcurementActions"
		_shop_action_filters.add_theme_constant_override("separation", 4) # 五类定向按钮之间的间距
		for action: int in CardData.ActionType.size():
			var button := Button.new()
			button.name = "ProcurementAction_%d" % action
			button.text = CardData.get_action_type_name_for(action as CardData.ActionType)
			button.toggle_mode = true
			button.add_theme_font_size_override("font_size", 14) # 定向分类按钮字号
			button.pressed.connect(_select_action_procurement.bind(action))
			_shop_action_filters.add_child(button)
		wallet.add_child(_shop_action_filters)
		display_row = Control.new()
		display_row.name = "ShopDisplayRow"
		display_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		display_row.position = Vector2(78, 79) # 商品顶部对齐原稿绸缎，保留卡图的完整原生高度
		display_row.size = Vector2(775, 214) # 图片与价格共用绸缎及其下沿空间
		ordinary_shop_offer_list.add_child(display_row)
		var grid := Control.new()
		grid.name = "OrdinaryShopOfferGrid"
		grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid.size = display_row.size
		display_row.add_child(grid)
		var services := VBoxContainer.new()
		services.name = "ShopServices"
		services.mouse_filter = Control.MOUSE_FILTER_IGNORE
		services.position = _shop_board_view.SCRAPER_POSITION
		ordinary_shop_offer_list.add_child(services)
	_shop_board_view.sync_page()
	_shop_action_filters.visible = _shop_procurement_action >= 0
	_shop_procurement_button.text = "普通商品" if _shop_procurement_action >= 0 else "定向采购"
	for action: int in _shop_action_filters.get_child_count():
		(_shop_action_filters.get_child(action) as Button).set_pressed_no_signal(action == _shop_procurement_action)
	var offer_grid := display_row.get_node("OrdinaryShopOfferGrid") as Control
	var services := ordinary_shop_offer_list.get_node("ShopServices") as VBoxContainer
	var retained: Dictionary = {}
	var old_positions: Dictionary = {}
	for existing: ShopOfferView in ordinary_shop_offer_list.find_children("ShopOffer_*", "Control", true, false):
		retained[int(existing.get_meta("shop_offer_index"))] = existing
		old_positions[existing] = existing._visual.get_global_transform_with_canvas().origin
	var existing_stacks: Dictionary = {}
	for stack: ShopPackStackView in offer_grid.get_children().filter(func(node: Node): return node is ShopPackStackView):
		existing_stacks[String(stack.name)] = stack
	# 本次刷新共用定义和合法候选；不把持有资格长期缓存，购买时仍重新验证。
	var definitions := _build_card_definition_registry(true)
	var catalog: Array[CardData] = []
	for definition: CardData in definitions.values():
		catalog.append(definition)
	var candidates: Array[CardData] = ordinary_shop_service._eligible_cards(catalog, owned_card_collection.get_cards())
	var pack_stacks: Dictionary = {}
	var desired_grid: Array[Control] = []
	for index: int in ordinary_shop_service.offers.size():
		var offer: Dictionary = ordinary_shop_service.offers[index]
		if offer.get("kind") == "single_card":
			var offered_card := definitions.get(StringName(offer.get("card_id", ""))) as CardData
			if offered_card != null and (not offered_card.is_available or (is_smith_tutorial() and offered_card.card_type == CardData.CardType.SPELL)): continue
		if bool(offer.get("sold", false)) or offer.get("kind") == "tear_service" or (offer.get("kind") != "scraper" and int(offer.get("procurement_action", -1)) != _shop_procurement_action):
			continue
		var is_pack: bool = offer.get("kind") in ["card_pack", "sticker_pack"]
		var tile := retained.get(index) as ShopOfferView
		if tile != null and tile.get_meta("offer") != offer:
			_remove_shop_offer_tile(tile)
			tile = null
		if tile == null:
			tile = _create_shop_offer_tile(index, offer, is_pack, definitions, candidates)
		else:
			tile.set_purchase_enabled((offer.get("kind") != "sticker_pack" or _can_accept_shop_sticker_offer(offer)) and (offer.get("kind") != "card_pack" or _can_buy_shop_card_pack(offer, definitions, candidates)))
			tile.tooltip_text = _ordinary_shop_offer_text(offer, definitions)
		retained.erase(index)
		if is_pack:
			var key := String(offer.get("size", "small")) if offer.get("kind") == "card_pack" else "sticker_pack"
			if offer.has("procurement_action"): key += ":%d" % int(offer.procurement_action)
			if not pack_stacks.has(key):
				var stack_name := "ShopPackStack_" + key.replace(":", "_")
				var stack := existing_stacks.get(stack_name) as ShopPackStackView
				if stack == null:
					stack = ShopPackStackViewScript.new()
					stack.name = stack_name
					stack.configure(_shop_price([int(offer.get("price", 0))]))
					stack.opening_changed.connect(_shop_board_view.set_offer_opening)
					stack.set_meta("price", int(offer.get("price", 0)))
					offer_grid.add_child(stack)
				if stack.get_meta("price", -1) != int(offer.get("price", 0)):
					stack.set_price(_shop_price([int(offer.get("price", 0))]))
					stack.set_meta("price", int(offer.get("price", 0)))
				pack_stacks[key] = stack
			if tile.get_parent() == null:
				pack_stacks[key].add_offer(tile)
		elif offer.get("kind") in ["scraper", "tear_service"]:
			if tile.get_parent() == null:
				services.add_child(tile)
		else:
			if tile.get_parent() == null:
				offer_grid.add_child(tile)
			desired_grid.append(tile)
	for tile: ShopOfferView in retained.values():
		_remove_shop_offer_tile(tile)
	for stack: ShopPackStackView in existing_stacks.values():
		if stack._offers.is_empty():
			offer_grid.remove_child(stack)
			stack.queue_free()
	for stack: ShopPackStackView in pack_stacks.values():
		stack.reorder_offers()
	# 普通商品按大包、小包、纹章包、单卡陈列；定向采购只有一组卡包。
	var stacks: Array[Control] = []
	for size: String in ["large", "small", "sticker_pack"]:
		var key := "%s:%d" % [size, _shop_procurement_action] if _shop_procurement_action >= 0 else size
		if pack_stacks.has(key): stacks.append(pack_stacks[key])
	desired_grid = stacks + desired_grid
	for index: int in desired_grid.size():
		offer_grid.move_child(desired_grid[index], index)
	# 商品货位同步计算；其余容器先同步布局，再补偿图片位置，避免补位先闪跳一帧。
	for container: Container in [wallet, services]:
		container.notification(Container.NOTIFICATION_SORT_CHILDREN)
	_shop_board_view.layout_offer_groups(desired_grid, display_row.position.x)
	for tile: ShopOfferView in old_positions:
		if tile.is_inside_tree():
			tile.animate_reflow_from(old_positions[tile])
	# GUI按兄弟节点顺序命中，不能用z_index代替；商品刷新后把操作按钮放回输入最前层。
	ordinary_shop_offer_list.move_child(_shop_board_view._refresh, -1)


func _remove_shop_offer_tile(tile: ShopOfferView) -> void:
	var parent := tile.get_parent()
	if parent is ShopPackStackView:
		parent.remove_offer(tile)
	elif parent != null:
		parent.remove_child(tile)
	tile.queue_free()


func _create_shop_offer_tile(index: int, offer: Dictionary, stacked: bool, definitions: Dictionary, candidates: Array[CardData]) -> ShopOfferView:
	var tile := ShopOfferViewScript.new()
	tile.name = "ShopOffer_%d" % index
	tile.set_meta("shop_offer_index", index)
	tile.set_meta("offer", offer.duplicate(true))
	var art: Control
	if offer.get("kind") == "single_card":
		art = _create_shop_single_card_view(offer, definitions)
	elif offer.get("kind") == "sticker_pack":
		art = _create_shop_sticker_pack_art()
	elif offer.get("kind") == "card_pack" and offer.has("procurement_action"):
		art = _create_action_pack_art(int(offer.procurement_action))
	else:
		var image := TextureRect.new()
		image.size = Vector2(99, 136) # 卡包商品保持单卡大小的画布
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		image.texture = _ordinary_shop_offer_icon(offer)
		if offer.get("kind") == "card_pack":
			image.size = image.texture.get_size() # 卡包1倍画布保留整张原图，不再塞进99×136的卡牌框
		elif offer.get("kind") == "scraper":
			# 裁去原素材的透明外边，刀身仍按原像素四倍显示，热区也跟着可见刀身。
			var blade_art := AtlasTexture.new()
			blade_art.atlas = image.texture
			blade_art.region = Rect2(14, 15, 29, 28) # 刮刀原图的有色像素边界
			image.texture = blade_art
			image.size = blade_art.get_size() * 4.0 # 商店刮刀固定以四倍像素展示
		elif offer.get("kind") == "tear_service":
			image.size = Vector2(44, 60) # 撕卡服务图标的紧凑显示尺寸
		art = image
	var enabled: bool = (
		(offer.get("kind") != "sticker_pack" or _can_accept_shop_sticker_offer(offer))
		and (offer.get("kind") != "card_pack" or _can_buy_shop_card_pack(offer, definitions, candidates))
	)
	var service_name := "撕卡" if offer.get("kind") == "tear_service" else ""
	tile.tooltip_text = _ordinary_shop_offer_text(offer, definitions)
	var prices: Array[int] = [int(offer.get("price", 0))]
	if offer.get("kind") == "tear_service":
		var config_prices: Dictionary = ordinary_shop_service.config.get("tear_service", {}).get("prices_by_return_count", {})
		prices = [int(config_prices.get("1", 0)), int(config_prices.get("2", 0)), int(config_prices.get("3", 0))]
	tile.configure(art, _shop_price(prices, "刮刀" if offer.get("kind") == "scraper" else ""), offer.get("kind") in ["single_card", "card_pack", "sticker_pack"], enabled, stacked, service_name)
	tile.purchase_requested.connect(_on_ordinary_shop_offer_pressed.bind(index))
	if offer.get("kind") == "card_pack": tile.purchase_hold_started.connect(_begin_shop_pack_payment.bind(index, tile))
	tile.inspection_requested.connect(_preview_shop_offer.bind(index))
	return tile


func _create_shop_sticker_pack_art() -> Control:
	return StickerPackArtScript.new()


func _preview_shop_offer(index: int) -> void:
	if is_instance_valid(_shop_pack_payment): return
	if not ordinary_shop_open or is_instance_valid(_inspection_overlay) or _escape_pause_menu.is_menu_open() or (_developer_console != null and _developer_console.visible) or index < 0 or index >= ordinary_shop_service.offers.size():
		return
	var offer: Dictionary = ordinary_shop_service.offers[index]
	if offer.get("kind") == "single_card":
		_preview_shop_single_card(index)
	elif offer.get("kind") in ["card_pack", "sticker_pack"] and not bool(offer.get("sold", false)):
		_open_shop_pack_inspection(offer, _shop_offer_art(index), false, [], index)


func _shop_offer_art(index: int) -> Control:
	var tile := ordinary_shop_offer_list.find_child("ShopOffer_%d" % index, true, false) as ShopOfferView
	return tile._visual.get_child(0) as Control if tile != null else null


func _open_shop_pack_inspection(offer: Dictionary, source: Control = null, opening: bool = false, acquired: Array[OwnedCard] = [], offer_index: int = -1, sticker_ids: Array[StringName] = [], additional_awards: Array[Dictionary] = []) -> void:
	_finish_rune_scraper_mode()
	_cancel_click_carry()
	_inspection_closing = false
	_inspection_previous_tree_paused = get_tree().paused
	_inspection_pause_requested = false
	_inspection_effect_layer_was_visible = battle_effect_layer.visible
	_inspection_has_library_toolbox = false
	_inspection_read_only = true
	_shop_pack_opening = opening
	_build_inspection_overlay("开包" if opening else "卡包检视", "正在打开包装…" if opening else "只读检视；点击暗幕、右键或按 Esc 关闭")
	var art: Control
	if offer.get("kind") == "sticker_pack":
		art = _create_shop_sticker_pack_art()
	elif offer.has("procurement_action"):
		art = _create_action_pack_art(int(offer.procurement_action))
	else:
		var image := TextureRect.new()
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.texture = _ordinary_shop_offer_icon(offer)
		image.size = image.texture.get_size() # 检视与商品使用相同的完整1倍包装画布
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		art = image
	art.name = "InspectionPackArt"
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspection_overlay.add_child(art)
	_inspection_surface = preload("res://scripts/ui/inspection_card_surface.gd").new() as InspectionCardSurface
	_inspection_surface.name = "InspectionSurface"
	_inspection_overlay.add_child(_inspection_surface)
	var preview_scale := SHOP_PACK_INSPECTION_SCALE
	var open_seconds: float = PackEffectSettings.get_values().inspect_seconds if offer.get("kind") == "card_pack" else SHOP_INSPECTION_OPEN_SECONDS
	_inspection_surface.setup_art(art, StickerPackArtScript.FLIP_PADDING if opening and art is StickerPackArtScript else InspectionCardSurface.PADDING, StickerPackArtScript.INSPECTION_RENDER_SCALE if art is StickerPackArtScript else CardPackOpeningScript.TearArt.INSPECTION_RENDER_SCALE)
	if art is StickerPackArtScript:
		art.configure_inspection(_inspection_surface)
	else:
		# 卡牌包的凹凸与烫金由下方控制器接入原图UV，外层只负责透视和颤动。
		_inspection_surface.effect.set_shader_parameter("use_flash", false)
	# 放大途中保持包装平面稳定，抵达后再恢复鼠标倾斜。
	_inspection_surface.set_process(false)
	var target_scale := Vector2.ONE * preview_scale
	var target_position: Vector2 = ((_inspection_overlay.size - _inspection_surface.size * preview_scale) * 0.5 - Vector2(0, 0 if offer.get("kind") == "card_pack" else 25)).round() # 卡牌包居中显示完整原图；贴纸包仍给底部名称留位
	if opening and offer.get("kind") == "card_pack":
		target_position = CardPackOpeningScript.tear_position_for(_inspection_surface, _inspection_overlay.size, target_scale)
	_inspection_surface.scale = Vector2.ONE
	_inspection_surface.position = target_position + _inspection_surface.size * (preview_scale - 1.0) * 0.5
	if is_instance_valid(source):
		var origin: Transform2D = _inspection_overlay.get_global_transform_with_canvas().affine_inverse() * source.get_global_transform_with_canvas()
		_inspection_source_view = source
		_inspection_surface.scale = origin.get_scale()
		_inspection_surface.position = origin.origin - origin.basis_xform(_inspection_surface.content_padding)
		_inspection_surface.rotation = origin.get_rotation()
		source.visible = false
	_inspection_dim.modulate.a = 0.0
	_inspection_tween = _inspection_overlay.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_inspection_tween.tween_property(_inspection_surface, "position", target_position, open_seconds)
	_inspection_tween.tween_property(_inspection_surface, "scale", target_scale, open_seconds)
	_inspection_tween.tween_property(_inspection_surface, "rotation", 0.0, open_seconds)
	_inspection_tween.tween_property(_inspection_dim, "modulate:a", 1.0, open_seconds)
	var pack_name := "纹章贴纸包" if offer.get("kind") == "sticker_pack" else "%s · %s卡包" % [CardPackRegistry.get_display_name(StringName(offer.get("pack_id", "ash_ledger"))), "大" if offer.get("size") == "large" else "小"]
	if offer.has("procurement_action"): pack_name = CardData.get_action_type_name_for(int(offer.procurement_action) as CardData.ActionType) + "定向小包"
	if not opening and offer.get("kind") == "card_pack":
		pack_name += " · %d金币" % int(offer.get("price", 0))
	var name_label := _make_label(pack_name, Vector2(260, 645), Vector2(760, 34)) # 贴纸包名称保持底部居中
	name_label.name = "InspectionPackName"
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if offer.get("kind") == "card_pack":
		name_label.position = Vector2(24, 310) # 完整包装占满高度后，名称与价格改放左侧
		name_label.size = Vector2(300, 100) # 左侧名称区域允许换行，避免覆盖包装
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.add_theme_font_size_override("font_size", 24) # 检视卡包名称的字号
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspection_overlay.add_child(name_label)
	name_label.modulate.a = 0.0
	_inspection_tween.tween_property(name_label, "modulate:a", 1.0, open_seconds)
	if offer.get("kind") == "card_pack" and (not opening or not acquired.is_empty()):
		_card_pack_opening = CardPackOpeningScript.new()
		_card_pack_opening.additional_awards = additional_awards
		add_child(_card_pack_opening)
		_card_pack_opening.card_requested.connect(_present_opened_pack_card)
		_card_pack_opening.finished.connect(_finish_opened_card_pack)
		_card_pack_opening.begin(acquired, self, _inspection_surface)
		_inspection_overlay.input_handler = _handle_card_pack_opening_input
		card_pack_presentation_changed.emit(true)
		_inspection_tween.chain().tween_callback(_card_pack_opening.allow_tearing)
		if not opening:
			var purchase := _make_button("InspectionPackPurchase", "购买 · %d金币" % int(offer.get("price", 0)), Vector2(62, 426), Vector2(224, 48), false) # 左侧购买按钮位于卡包名称下方
			purchase.add_theme_font_size_override("font_size", 22) # 检视购买按钮字号
			purchase.z_index = 30
			purchase.disabled = true
			purchase.pressed.connect(_purchase_inspected_card_pack.bind(offer_index))
			_inspection_overlay.add_child(purchase)
			_inspection_tween.tween_callback(func():
				if is_instance_valid(purchase): purchase.disabled = not _can_purchase_inspected_card_pack(offer_index)
			)
	elif opening:
		_sticker_pack_opening = StickerPackOpeningScript.new()
		add_child(_sticker_pack_opening)
		_sticker_pack_opening.surface_changed.connect(func(value: InspectionCardSurface): _inspection_surface = value)
		_sticker_pack_opening.finished.connect(_finish_opened_sticker_pack)
		_sticker_pack_opening.begin(art, _inspection_surface, _inspection_overlay, offer, emblem_library, sticker_ids)
		_sticker_pack_opening.animation = _inspection_tween # 放大途中也复用连点加速，后续Tween由演出接管
		_inspection_overlay.input_handler = _sticker_pack_opening.handle_input
		card_pack_presentation_changed.emit(true)
		_inspection_tween.chain().tween_callback(_sticker_pack_opening.allow_peeling)
	else:
		_inspection_tween.chain().tween_callback(func(): _inspection_surface.set_process(true))


func _can_purchase_inspected_card_pack(index: int) -> bool:
	if _inspection_closing or not ordinary_shop_open or index < 0 or index >= ordinary_shop_service.offers.size():
		return false
	var offer: Dictionary = ordinary_shop_service.offers[index]
	return not bool(offer.get("sold", false)) and run_reward_state.gold >= int(offer.get("price", 0)) and _can_buy_shop_card_pack(offer)


func _purchase_inspected_card_pack(index: int) -> void:
	if not is_instance_valid(_card_pack_opening) or not _card_pack_opening.cards.is_empty() or _card_pack_opening.phase != CardPackOpeningScript.Phase.SEALED:
		return
	var acquired: Array[OwnedCard] = []
	var previous_cards := owned_card_collection.get_cards()
	if _can_purchase_inspected_card_pack(index):
		acquired = _buy_shop_card_pack(index, ordinary_shop_service.offers[index])
	_card_pack_opening.accept_purchase(acquired)
	if acquired.is_empty():
		(_inspection_overlay.get_node("InspectionHelp") as Label).text = ordinary_shop_status.text
		return
	_card_pack_opening.additional_awards = _new_card_acquisition_entries(previous_cards, acquired)
	# 购买成功后保留同一个包装画布，下移到撕口居中；售出商品不再作为回退目标。
	_inspection_source_view = null
	_inspection_read_only = false
	_shop_pack_opening = true
	(_inspection_overlay.get_node("InspectionPackPurchase") as Button).hide()
	_card_pack_opening.move_to_tearing_position()
	_shop_board_view._header.bump_gold_icon()
	_refresh_ordinary_shop_panel()


func _handle_card_pack_opening_input(event: InputEvent) -> bool:
	if not is_instance_valid(_card_pack_opening):
		return false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if _cancel_inspection_carry_from_overlay(): return true
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if _cancel_inspection_carry_from_overlay(): return true
	return _card_pack_opening.handle_input(event)


func _present_opened_pack_card(owned: OwnedCard) -> void:
	if not is_instance_valid(_card_pack_opening) or owned not in owned_card_collection.get_cards():
		return
	var next_surface: InspectionCardSurface = _card_pack_opening.take_next_surface()
	if _card_pack_opening.current_index == 0:
		_close_card_inspection(true, true)
		_open_card_inspection(owned.card_data, owned, null, false, {}, next_surface)
	else:
		# 只有前层实例切换；暗幕、贴纸页与已经绘好的卡面保留在同一个检视外壳。
		_inspection_card_view.set_emblem_drop_handler(Callable())
		_inspection_surface = next_surface
		_inspection_card_view = next_surface.card
		_inspection_card_data = owned.card_data
		_inspection_owned_card = owned
		next_surface.name = "InspectionSurface"
		next_surface.set_process(true)
		next_surface.mouse_filter = Control.MOUSE_FILTER_STOP
		next_surface.drop_handler = _handle_inspection_emblem_drop
		next_surface.sticker_help_handler = _inspection_card_view.get_inspection_help
		_inspection_card_view.set_emblem_drop_handler(_handle_inspection_emblem_drop)
		_refresh_inspection_markers()
	_shop_pack_opening = true
	_inspection_overlay.input_handler = _handle_card_pack_opening_input
	_inspection_surface.gui_input.connect(_on_opened_pack_card_input)
	_card_pack_opening.show_card(_inspection_surface, _inspection_library_expanded)
	if _card_pack_opening.current_index > 0:
		_update_inspection_effect_box(_inspection_surface.position, _inspection_surface.scale)
		_finish_inspection_library_open()


func _on_opened_pack_card_input(event: InputEvent) -> void:
	if not is_instance_valid(_card_pack_opening) or _inspection_library_expanded or _rune_scraper_mode or not _click_carry_data.is_empty() or get_viewport().gui_is_dragging() or _inspection_placement_in_progress or is_instance_valid(_emblem_fusion_overlay):
		return
	if _inspection_has_library_toolbox and is_instance_valid(_inspection_tween) and _inspection_tween.is_running():
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var point := _inspection_surface.card_point(event.position)
		if Rect2(Vector2.ZERO, _inspection_card_view.card_size).has_point(point):
			_inspection_surface.accept_event()
			_card_pack_opening.collect_current()


func _finish_opened_card_pack() -> void:
	var last := _card_pack_opening.cards.back() as OwnedCard
	var entries: Array[Dictionary] = [{"owned": last, "inspection": _inspection_surface}]
	entries.append_array(_card_pack_opening.additional_awards)
	_play_card_acquisitions(entries, func(): card_pack_presentation_changed.emit(false))
	_shop_pack_opening = false
	_close_card_inspection(true)


func _finish_opened_sticker_pack() -> void:
	_shop_pack_opening = false
	_close_card_inspection(true)


func _ordinary_shop_offer_icon(offer: Dictionary) -> Texture2D:
	match String(offer.get("kind", "")):
		"card_pack":
			if offer.get("pack_id") == "gilded_commission":
				return CardPackOpeningScript.TearArt.GILDED_WRAPPER
			if offer.get("pack_id", "ash_ledger") == "ironwall_inscription":
				return preload("res://assets/card_ui/shop/ironwall_large.png") if offer.get("size") == "large" else preload("res://assets/card_ui/shop/ironwall_small.png")
			if offer.get("pack_id", "ash_ledger") == "silvermoon_chapter":
				return preload("res://assets/card_ui/shop/silvermoon_large.png") if offer.get("size") == "large" else preload("res://assets/card_ui/shop/silvermoon_small.png")
			return preload("res://assets/card_ui/shop/ash_ledger_large.png") if offer.get("size") == "large" else preload("res://assets/card_ui/shop/ash_ledger_small.png")
		"sticker_pack": return preload("res://assets/card_ui/shop/sticker_pack_base.png")
		"tear_service":
			return preload("res://assets/card_backgrounds/card_background_placeholder.png")
		"scraper": return RuneStickerStyle.get_scraper_texture()
	return null


func _create_shop_single_card_view(offer: Dictionary, definitions: Dictionary = {}) -> CardView:
	if definitions.is_empty():
		definitions = _build_card_definition_registry()
	var definition := definitions.get(StringName(String(offer.get("card_id", "")))) as CardData
	var view := SHOP_CARD_VIEW_SCENE.instantiate() as CardView
	view.bind_table_light(world_content.get_node("WoodWorld"))
	if definition == null:
		return view
	if bool(offer.get("hidden", false)):
		view.configure_hidden(ShopCardViewScript.public_definition(definition, offer), offer)
	else:
		view.set_card_data(definition)
		view.set_owned_card(_create_shop_preview_owned(definition, offer))
	view.configure_drag_source(false)
	return view


func _create_shop_preview_owned(definition: CardData, offer: Dictionary) -> OwnedCard:
	var seed_text := String(offer.get("instance_seed", ""))
	if not seed_text.is_valid_int():
		return null
	var preview_owned := OwnedCard.new()
	var preview_rng := RandomNumberGenerator.new()
	preview_rng.seed = int(seed_text)
	preview_owned.initialize(definition, &"ordinary_shop_preview", -1, preview_rng)
	if offer.has("resolved_action_type"): preview_owned.set_acquired_action_type(int(offer.resolved_action_type))
	return preview_owned


func _preview_shop_single_card(index: int) -> void:
	if not ordinary_shop_open or is_instance_valid(_inspection_overlay) or index < 0 or index >= ordinary_shop_service.offers.size():
		return
	var offer: Dictionary = ordinary_shop_service.offers[index]
	if offer.get("kind") != "single_card" or bool(offer.get("sold", false)):
		return
	var definition := _build_card_definition_registry().get(StringName(String(offer.get("card_id", "")))) as CardData
	if definition == null:
		return
	if bool(offer.get("hidden", false)):
		var public_card := ShopCardViewScript.public_definition(definition, offer)
		_open_card_inspection(public_card, null, _shop_offer_art(index), true, offer)
	else:
		var preview_owned := _create_shop_preview_owned(definition, offer)
		if preview_owned != null:
			_open_card_inspection(definition, preview_owned, _shop_offer_art(index), true)


func _shop_price(values: Array[int], caption: String = "") -> Control:
	var price := ShopPriceViewScript.new()
	price.configure(values, caption)
	return price


func _ordinary_shop_offer_text(offer: Dictionary, definitions: Dictionary = {}) -> String:
	var kind := String(offer.get("kind", ""))
	match kind:
		"card_pack":
			if offer.has("procurement_action"): return "%s定向小包：3张 · %d金币\n长按购买" % [CardData.get_action_type_name_for(int(offer.procurement_action) as CardData.ActionType), int(offer.price)]
			return "%s卡包：%d张 · %d金币%s\n长按购买" % ["大" if offer.get("size") == "large" else "小", int((ordinary_shop_service.config.get("card_pack_sizes", {}) as Dictionary).get(offer.get("size", "small"), 0)), int(offer.get("price", 0)), "（至少一张II级）" if offer.get("size") == "large" else ""]
		"sticker_pack": return "贴纸包：5枚 · %d金币" % int(offer.get("price", 0))
		"single_card":
			if definitions.is_empty(): definitions = _build_card_definition_registry()
			if bool(offer.get("sold", false)) and ordinary_shop_service.reveal_by_offer.has(String(offer.get("offer_id", ""))):
				var revealed_card := definitions.get(StringName(String(ordinary_shop_service.reveal_by_offer[String(offer.get("offer_id", ""))]))) as CardData
				return "已揭晓：%s" % (revealed_card.display_name if revealed_card != null else "卡牌")
			if bool(offer.get("hidden", false)):
				var hint_names := {"rarity": "稀有度", "action_type": "行动方式", "race": "种族", "card_type": "卡牌类型", "spell_trigger_kind": "准备方式", "spell_type": "法术种类", "equipment_type": "装备种类", "resource_type": "资源种类"}
				return "暗牌（%s：%s）· %d金币" % [hint_names.get(String(offer.get("hint", "")), "提示"), String(offer.get("hint_value", "")), int(offer.get("price", 0))]
			var card := definitions.get(StringName(String(offer.get("card_id", "")))) as CardData
			return "%s · %d金币" % [card.display_name if card != null else "明牌", int(offer.get("price", 0))]
		"scraper": return "刮刀 ×1 · %d金币（现有%d把）" % [int(offer.get("price", 0)), scraper_count]
		"tear_service":
			var prices: Dictionary = (ordinary_shop_service.config.get("tear_service", {}) as Dictionary).get("prices_by_return_count", {})
			return "撕卡：返还1/2/3枚 · %d/%d/%d金币" % [int(prices.get("1", 0)), int(prices.get("2", 0)), int(prices.get("3", 0))]
	return "商品"


func _begin_shop_pack_payment(index: int, tile: ShopOfferView) -> void:
	if is_instance_valid(_shop_pack_payment) or is_instance_valid(_card_acquisition) or is_instance_valid(_inspection_overlay) or _escape_pause_menu.blocks_gameplay() or (_developer_console != null and _developer_console.visible):
		tile.cancel_purchase()
		return
	if not _can_purchase_inspected_card_pack(index):
		if index >= 0 and index < ordinary_shop_service.offers.size() and run_reward_state.gold < int(ordinary_shop_service.offers[index].get("price", 0)):
			ordinary_shop_status.text = "金币不足"
		tile.cancel_purchase()
		return
	var offer: Dictionary = ordinary_shop_service.offers[index]
	var price := int(offer.get("price", 0))
	var header: Control = _shop_board_view._header
	var flight := ShopCoins.new()
	flight.name = "ShopPackPayment"
	flight.top_level = true
	flight.process_mode = Node.PROCESS_MODE_PAUSABLE
	flight.z_index = 2750 # 付费金币飞过货架商品，Esc菜单仍显示在它上面
	add_child(flight)
	_shop_pack_payment = flight
	header.begin_gold_transfer(run_reward_state.gold)
	tile.purchase_hold_cancelled.connect(flight.return_payment)
	flight.coin_emitted.connect(func(_remaining: int):
		run_reward_state.gold -= 1
		_shop_pack_pending_gold += 1
		header.set_gold_delta(-_shop_pack_pending_gold)
		header.bump_gold_icon())
	flight.coin_returned.connect(func():
		_shop_pack_pending_gold -= 1
		run_reward_state.gold += 1
		header.set_gold_delta(-_shop_pack_pending_gold)
		header.land_gold_coin())
	var target: Array[Vector2] = [tile._visual.get_global_rect().get_center()]
	flight.payment_ready.connect(func():
		if not is_instance_valid(tile) or not tile.is_visible_in_tree() or not tile._left_pressed or index >= ordinary_shop_service.offers.size() or not is_same(offer, ordinary_shop_service.offers[index]) or int(offer.get("price", 0)) != _shop_pack_pending_gold:
			flight.return_payment()
			return
		tile.purchase_hold_cancelled.disconnect(flight.return_payment)
		tile.cancel_purchase()
		# 提交前清掉暂扣标记，本次存盘才会保留实扣余额。提交失败则继续退币。
		var paid := _shop_pack_pending_gold
		_shop_pack_pending_gold = 0
		if _on_ordinary_shop_offer_pressed(index, paid):
			header.settle_gold_transfer()
			flight.confirm_payment()
		else:
			_shop_pack_pending_gold = paid
			flight.return_payment(), CONNECT_ONE_SHOT)
	flight.finished.connect(func():
		_shop_pack_payment = null
		if flight._return_elapsed >= 0.0: header.reset_gold_transfer()
		if is_instance_valid(tile):
			if tile.purchase_hold_cancelled.is_connected(flight.return_payment): tile.purchase_hold_cancelled.disconnect(flight.return_payment)
			tile.cancel_purchase(), CONNECT_ONE_SHOT)
	# 成交后商品节点先移走，最后一批金币碎光仍从原货位淡出。
	var tile_ref: WeakRef = weakref(tile)
	flight.play(price, header.gold_target(), func() -> Vector2:
		var current_tile := tile_ref.get_ref() as ShopOfferView
		if current_tile != null and current_tile.is_visible_in_tree(): target[0] = current_tile._visual.get_global_rect().get_center()
		return target[0], true)


func _on_ordinary_shop_offer_pressed(index: int, prepaid: int = 0) -> bool:
	if is_instance_valid(_shop_pack_payment) and prepaid == 0: return false
	if not ordinary_shop_open or is_instance_valid(_card_acquisition) or is_instance_valid(_inspection_overlay) or (_developer_console != null and _developer_console.visible) or _escape_pause_menu.blocks_gameplay() or index < 0 or index >= ordinary_shop_service.offers.size():
		return false
	var offer: Dictionary = ordinary_shop_service.offers[index]
	if bool(offer.get("sold", false)):
		return false
	var pack_source := _shop_offer_art(index)
	var before_scrapers := scraper_count
	var acquired: Array[OwnedCard] = []
	var sticker_ids: Array[StringName] = []
	var additional_awards: Array[Dictionary] = []
	match String(offer.get("kind", "")):
		"card_pack":
			var previous_cards := owned_card_collection.get_cards()
			acquired = _buy_shop_card_pack(index, offer, prepaid)
			if acquired.is_empty(): return false
			additional_awards = _new_card_acquisition_entries(previous_cards, acquired)
		"sticker_pack": sticker_ids = _buy_shop_sticker_pack(index, offer)
		"single_card": _buy_shop_single_card(index, offer)
		"scraper": _buy_shop_scraper(offer)
		"tear_service": _open_shop_card_services()
	if bool(offer.get("sold", false)) and offer.get("kind") in ["card_pack", "sticker_pack"]:
		_open_shop_pack_inspection(offer, pack_source, true, acquired, -1, sticker_ids, additional_awards)
	if bool(offer.get("sold", false)) or scraper_count > before_scrapers:
		_shop_board_view._header.bump_gold_icon()
		if offer.get("kind") == "scraper":
			var tile := ordinary_shop_offer_list.find_child("ShopOffer_%d" % index, true, false) as ShopOfferView
			if is_instance_valid(tile): tile.play_scraper_purchase()
		_refresh_ordinary_shop_panel()
	return bool(offer.get("sold", false))


func _buy_shop_card_pack(index: int, offer: Dictionary, prepaid: int = 0) -> Array[OwnedCard]:
	var price := int(offer.get("price", 0)) - prepaid
	if run_reward_state.gold < price:
		ordinary_shop_status.text = "金币不足"
		return []
	var definitions := _build_card_definition_registry(true)
	var catalog: Array[CardData] = []
	catalog.assign(definitions.values())
	var candidates: Array[CardData] = ordinary_shop_service._eligible_cards(catalog, owned_card_collection.get_cards())
	var resolved := _resolve_shop_card_pack(offer, definitions, candidates)
	if resolved.is_empty():
		ordinary_shop_status.text = "当前卡池无法组成完整卡包或满足保底；未执行交易"
		return []
	var chosen: Array[CardData] = resolved.cards
	var mission_owners := owned_card_collection.get_cards()
	var mission_transaction: Dictionary = {}
	if maze_controller != null and mission_owners.any(func(item: OwnedCard) -> bool: return item.tracks_mission(OwnedCard.MissionGoal.PACKS)):
		mission_transaction = maze_controller._capture_transaction()
	var before_cards: Array = (offer.cards as Array).duplicate()
	var before_collection := owned_card_collection.capture_state()
	var before_rng: int = ordinary_shop_service.rng.state
	var before_gold := run_reward_state.gold
	ordinary_shop_service.rng.state = int(resolved.rng_state)
	var acquired_cards: Array[OwnedCard] = []
	for card: CardData in chosen:
		var acquired := owned_card_collection.create_card(card, ordinary_shop_service.rng, chosen, true, {"kind": "pack", "pack_id": String(offer.get("pack_id", card.pack_id)), "name": CardPackRegistry.get_display_name(card.pack_id)})
		if acquired == null:
			owned_card_collection.restore_state(before_collection)
			ordinary_shop_service.rng.state = before_rng
			ordinary_shop_status.text = "卡牌实例创建失败，交易已回滚"
			return []
		if offer.has("procurement_action"): acquired.set_acquired_action_type(int(offer.procurement_action))
		acquired_cards.append(acquired)
	run_reward_state.gold -= price
	ordinary_shop_service.offers[index]["cards"] = Array(chosen.map(func(card: CardData): return String(card.id)))
	ordinary_shop_service.offers[index]["sold"] = true
	if not mission_transaction.is_empty():
		record_secret_mission_progress(OwnedCard.MissionGoal.PACKS, mission_owners)
		maze_controller.resolve_secret_missions()
	var save_error := save_run_to_path(run_save_path)
	if not mission_transaction.is_empty():
		maze_controller.finish_card_quest_rewards(save_error == OK)
	if save_error != OK:
		if not mission_transaction.is_empty():
			maze_controller._rollback_transaction(mission_transaction)
		else:
			owned_card_collection.restore_state(before_collection)
			run_reward_state.gold = before_gold
			ordinary_shop_service.rng.state = before_rng
			ordinary_shop_service.offers[index].erase("sold")
			ordinary_shop_service.offers[index]["cards"] = before_cards
		ordinary_shop_status.text = "存档失败，卡包交易已回滚（错误码 %d）" % save_error
		return []
	_sync_legacy_collection_cards()
	_build_collection_cards(null, null, true)
	ordinary_shop_status.text = "已开包并获得：%s" % "、".join(_shop_card_names(chosen))
	if maze_controller != null: maze_controller.show_task_hint.call_deferred()
	return acquired_cards


func _buy_shop_single_card(index: int, offer: Dictionary) -> void:
	var price := int(offer.get("price", 0))
	var definition := _build_card_definition_registry(true).get(StringName(String(offer.get("card_id", "")))) as CardData
	var eligible_now: Array[CardData] = ordinary_shop_service._eligible_cards(_get_shop_card_definitions(), owned_card_collection.get_cards())
	if run_reward_state.gold < price or definition == null or not eligible_now.has(definition):
		ordinary_shop_status.text = "金币不足或卡牌定义已失效"
		return
	var before_collection := owned_card_collection.capture_state()
	var before_cards := owned_card_collection.get_cards()
	var before_rng: int = ordinary_shop_service.rng.state
	var before_gold := run_reward_state.gold
	var instance_rng := RandomNumberGenerator.new()
	instance_rng.seed = int(String(offer.get("instance_seed", "0")))
	var no_reserved_cards: Array[CardData] = []
	var purchased_card := owned_card_collection.create_card(definition, instance_rng, no_reserved_cards, false, {"kind": "shop"})
	if purchased_card == null:
		ordinary_shop_status.text = "卡牌实例创建失败，未扣款"
		return
	if offer.has("resolved_action_type"):
		purchased_card.set_acquired_action_type(int(offer["resolved_action_type"]))
	run_reward_state.gold -= price
	var hidden := bool(offer.get("hidden", false))
	ordinary_shop_service.offers[index]["sold"] = true
	if hidden:
		ordinary_shop_service.reveal_by_offer[String(offer.get("offer_id", ""))] = String(definition.id)
	var save_error := save_run_to_path(run_save_path)
	if save_error != OK:
		owned_card_collection.restore_state(before_collection)
		run_reward_state.gold = before_gold
		ordinary_shop_service.rng.state = before_rng
		ordinary_shop_service.offers[index].erase("sold")
		ordinary_shop_service.reveal_by_offer.erase(String(offer.get("offer_id", "")))
		ordinary_shop_status.text = "存档失败，单卡交易已回滚"
		return
	var source := _shop_offer_art(index) as CardView
	var entries := _new_card_acquisition_entries(before_cards)
	for entry: Dictionary in entries:
		if entry.owned != purchased_card: continue
		if is_instance_valid(source):
			entry.origin = source.get_global_transform_with_canvas().translated_local(source.card_size * 0.5)
		if hidden:
			entry.preview = _create_shop_single_card_view(offer)
			entry.shop_source = source
		break
	_sync_legacy_collection_cards()
	ordinary_shop_status.text = "暗牌揭晓中…" if hidden else "已购入：%s" % definition.display_name
	_play_card_acquisitions(entries, func():
		if hidden: ordinary_shop_status.text = "暗牌揭晓：%s" % definition.display_name)
	_build_collection_cards()
	if maze_controller != null: maze_controller.show_task_hint.call_deferred()


func _buy_shop_sticker_pack(index: int, offer: Dictionary) -> Array[StringName]:
	var raw_stickers := offer.get("stickers", []) as Array
	if raw_stickers.size() != int((ordinary_shop_service.config.get("sticker_pack", {}) as Dictionary).get("sticker_count", 5)):
		ordinary_shop_status.text = "贴纸包候选不完整"
		return []
	var price := int(offer.get("price", 0))
	if run_reward_state.gold < price:
		ordinary_shop_status.text = "金币不足"
		return []
	var before_inventory: Array[Dictionary] = emblem_library.get_inventory_state()
	var before_next_id := _next_developer_emblem_instance
	var before_rng: int = ordinary_shop_service.rng.state
	var before_gold := run_reward_state.gold
	var states: Array[Dictionary] = []
	for sticker: Dictionary in raw_stickers:
		var id := StringName(String(sticker.get("id", "")))
		if id == &"万能贴纸" and _has_universal_sticker_in_collection_or_bag():
			ordinary_shop_status.text = "万能贴纸唯一性已变化，未执行交易"
			return []
		var state := {"instance_id": "shop_sticker_%06d" % _next_developer_emblem_instance, "emblem_id": id, "temporary": false, "source": "ordinary_shop", "element_sticker": sticker.get("target", "emblem") == "rune"}
		_next_developer_emblem_instance += 1
		if id == &"混沌贴纸":
			state["element"] = ordinary_shop_service.rng.randi_range(0, 4)
		states.append(state)
	if not emblem_library.receive_stickers(states):
		_next_developer_emblem_instance = before_next_id
		ordinary_shop_service.rng.state = before_rng
		ordinary_shop_status.text = "贴纸数据无效，交易未执行"
		return []
	run_reward_state.gold -= price
	ordinary_shop_service.offers[index]["sold"] = true
	var save_error := save_run_to_path(run_save_path)
	if save_error != OK:
		emblem_library.restore_inventory_state(before_inventory)
		_next_developer_emblem_instance = before_next_id
		ordinary_shop_service.rng.state = before_rng
		run_reward_state.gold = before_gold
		ordinary_shop_service.offers[index].erase("sold")
		ordinary_shop_status.text = "存档失败，贴纸包交易已回滚"
		return []
	ordinary_shop_status.text = "贴纸包已揭晓，已放到贴纸页：%s" % "、".join(_shop_sticker_names(states))
	emblem_library.set_scraper_count(scraper_count)

	var acquired_ids: Array[StringName] = []
	for state: Dictionary in states:
		acquired_ids.append(StringName(String(state.instance_id)))
	return acquired_ids


func _buy_shop_scraper(offer: Dictionary) -> void:
	var price := int(offer.get("price", 0))
	if run_reward_state.gold < price:
		ordinary_shop_status.text = "金币不足"
		return
	run_reward_state.gold -= price
	scraper_count += 1
	emblem_library.set_scraper_count(scraper_count)
	ordinary_shop_status.text = "已购买刮刀；现有%d把" % scraper_count


func _can_buy_shop_card_pack(offer: Dictionary, definitions: Dictionary = {}, candidates: Array[CardData] = []) -> bool:
	return not _resolve_shop_card_pack(offer, definitions, candidates).is_empty()


func _resolve_shop_card_pack(offer: Dictionary, definitions: Dictionary = {}, candidates: Array[CardData] = []) -> Dictionary:
	var cards_value: Variant = offer.get("cards", null)
	if not cards_value is Array:
		return {}
	if definitions.is_empty():
		definitions = _build_card_definition_registry(true)
		var catalog: Array[CardData] = []
		for definition: CardData in definitions.values():
			catalog.append(definition)
		candidates = ordinary_shop_service._eligible_cards(catalog, owned_card_collection.get_cards())
	var selected: Array[CardData] = []
	var used_unique: Dictionary = {}
	var stale := false
	for card_id_value: Variant in cards_value:
		var card := definitions.get(StringName(String(card_id_value))) as CardData
		if card == null or (card.is_unique_while_owned() and used_unique.has(card.id)): return {}
		if offer.has("procurement_action") and not ordinary_shop_service.supports_action(card, int(offer.procurement_action)): return {}
		if not offer.has("procurement_action") and card.pack_id != StringName(offer.get("pack_id", "ash_ledger")): return {}
		if not candidates.has(card): stale = true
		selected.append(card)
		if card.is_unique_while_owned():
			used_unique[card.id] = true
	var size_key := String(offer.get("size", ""))
	var card_count := int((ordinary_shop_service.config.get("card_pack_sizes", {}) as Dictionary).get(size_key, 0))
	if card_count <= 0 or selected.size() != card_count:
		return {}
	var minimum_rarity: int = ordinary_shop_service._configured_minimum_pack_rarity()
	if stale:
		# 商品预抽后可能又获得同名唯一卡；在当前合法池中重新去重，不能让整包永久变成虚影。
		# 预览只复制随机状态，实际购买且保存成功后才提交这一轮抽取。
		var pool: Array[CardData] = []
		for card: CardData in candidates:
			var matches_pack := card.pack_id == StringName(offer.get("pack_id", "ash_ledger"))
			if offer.has("procurement_action"): matches_pack = ordinary_shop_service.supports_action(card, int(offer.procurement_action))
			if matches_pack: pool.append(card)
		var preview_rng := RandomNumberGenerator.new()
		preview_rng.seed = ordinary_shop_service.rng.seed
		preview_rng.state = ordinary_shop_service.rng.state
		var result: Dictionary = ordinary_shop_service.draw_card_pack(pool, size_key == "large", card_count, preview_rng, owned_card_collection.get_cards())
		return {"cards": result.cards, "rng_state": preview_rng.state} if result.get("success", false) else {}
	if size_key == "large" and not ordinary_shop_service._contains_rarity_at_least(selected, minimum_rarity):
		return {}
	return {"cards": selected, "rng_state": ordinary_shop_service.rng.state}


func _execute_shop_tear(instance_id: StringName, selected_states: Array[Dictionary], price: int) -> void:
	var owned := owned_card_collection.get_by_instance_id(instance_id)
	var squad := _get_squad_for_owned_instance(instance_id)
	if not ordinary_shop_open or current_phase != GamePhase.PREPARE or owned == null or run_reward_state.gold < price or (squad != null and squad.get_card_count() > 1 and not _is_owned_card_in_service(owned)):
		ordinary_shop_status.text = "撕卡条件已变化；没有扣费或销毁卡牌"
		return
	var allowed := _tearable_stickers(owned)
	var ids: Array[StringName] = []
	if selected_states.size() < 1 or selected_states.size() > 3: return
	if price != int(ordinary_shop_service.config.tear_service.prices_by_return_count.get(str(selected_states.size()), -1)): return
	for state: Dictionary in selected_states:
		var id := StringName(state.get("instance_id", ""))
		if id.is_empty() or id in ids or state not in allowed: return
		ids.append(id)
	var before := _capture_shop_card_transaction()
	_return_service_cards()
	for state: Dictionary in selected_states:
		var sticker_id := StringName(String(state.get("instance_id", "")))
		var found := _remove_owned_sticker_instance(owned, sticker_id)
		if found.is_empty():
			_restore_shop_card_transaction(before)
			ordinary_shop_status.text = "贴纸实例已变化，交易回滚"
			return
	if not emblem_library.receive_stickers(selected_states):
		_restore_shop_card_transaction(before)
		ordinary_shop_status.text = "贴纸页接收失败，交易回滚"
		return
	_remove_owned_instance_from_rows(instance_id)
	prepared_spell_instance_ids.erase(instance_id)
	resource_board_state.deployments.get("player", {}).erase(String(instance_id))
	owned_card_collection.remove_by_instance_id(instance_id)
	run_reward_state.gold -= price
	if save_run_to_path(run_save_path) != OK:
		_restore_shop_card_transaction(before)
		ordinary_shop_status.text = "撕卡存档失败，卡牌、贴纸与金币已恢复"
		return
	_shop_board_view._header.bump_gold_icon()
	_remove_missing_equipment_from_board()
	_sync_legacy_collection_cards()
	_remember_shop_card_service(before, instance_id, -price, selected_states)
	_build_collection_cards(null, null, true)
	_refresh_spell_preparation_tray()
	ordinary_shop_status.text = "已销毁卡牌并返还贴纸：%s" % "、".join(_shop_sticker_names(selected_states))
	_refresh_shop_card_services()


func _tearable_stickers(owned: OwnedCard) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if owned == null:
		return result
	for state: Dictionary in owned.emblem_slots + owned.rune_stickers:
		if not state.is_empty() and not String(state.get("emblem_id", "")).is_empty():
			result.append(state.duplicate(true))
	return result


func _remove_owned_sticker_instance(owned: OwnedCard, instance_id: StringName) -> Dictionary:
	for index: int in owned.emblem_slots.size():
		if StringName(String(owned.emblem_slots[index].get("instance_id", ""))) == instance_id:
			var removed := owned.emblem_slots[index].duplicate(true)
			owned.set_emblem_slot(index, {})
			return removed
	for index: int in owned.rune_stickers.size():
		if StringName(String(owned.rune_stickers[index].get("instance_id", ""))) == instance_id:
			var removed := owned.rune_stickers[index].duplicate(true)
			owned.set_rune_sticker(index, {})
			return removed
	return {}


func _shop_card_names(cards: Array[CardData]) -> PackedStringArray:
	var names := PackedStringArray()
	for card: CardData in cards:
		names.append(card.display_name)
	return names


func _shop_sticker_names(states: Array[Dictionary]) -> PackedStringArray:
	var names := PackedStringArray()
	for state: Dictionary in states:
		names.append(String(state.get("emblem_id", "")))
	return names


func _open_shop_card_services() -> void:
	if is_instance_valid(_shop_pack_payment): return
	if not ordinary_shop_open or current_phase != GamePhase.PREPARE: return
	if _shop_card_service_panel.visible: return
	ordinary_shop_offer_list.visible = false
	_shop_card_service_panel.visible = true
	_shop_exchange_panel.visible = true
	set_world_view(WorldView.COLLECTION)
	_refresh_shop_card_services()
	_refresh_shop_exchange()
	_shop_board_view.sync_page()
	_refresh_drag_availability()


func _close_shop_card_services() -> void:
	_clear_shop_service_sticker()
	_shop_board_view.set_sale_overlay()
	_finish_shop_card_service_undo()
	_close_shop_exchange()
	_shop_card_service_panel.visible = false
	ordinary_shop_offer_list.visible = true
	_shop_service_card_id = &""
	_shop_service_slot.show_card(null)
	_shop_board_view.sync_service(null)
	_shop_board_view.sync_page()
	_refresh_drag_availability()
	_build_collection_cards()


func _can_select_shop_service_card(data: Dictionary) -> bool:
	if data.get("kind") == &"emblem_library": return _can_select_shop_sticker(data)
	var owned := data.get("owned_card") as OwnedCard
	return ordinary_shop_open and current_phase == GamePhase.PREPARE and _shop_card_service_panel.is_visible_in_tree() and data.get("source_slot") != _shop_service_slot and data.get("kind") in [&"card", &"equipment_card", &"equipment_indicator"] and owned != null and (not _shop_exchange_ids.has(owned.instance_id) or _is_service_card_transfer(data, owned)) and owned_card_collection.get_by_instance_id(owned.instance_id) == owned


func _is_service_card_transfer(data: Dictionary, owned: OwnedCard) -> bool:
	var source := data.get("source_slot") as Control
	return data.get("source_type") == &"card_service" and source in _card_service_slots() and source._selected_card == owned and is_instance_valid(source._card_view)


func _select_shop_service_card(data: Dictionary) -> void:
	if data.get("kind") == &"emblem_library":
		_select_shop_sticker(data)
		return
	if not _can_select_shop_service_card(data):
		return
	_clear_shop_service_sticker()
	if _shop_service_card_id == (data.owned_card as OwnedCard).instance_id:
		return
	_finish_shop_card_service_undo()
	var entry_position: Vector2 = CardServiceSlotScript.get_entry_position(data)
	_shop_service_card_id = (data.owned_card as OwnedCard).instance_id
	_refresh_shop_card_services()
	_shop_service_slot.animate_entry_from_global_position(entry_position)

func _on_shop_service_card_returned() -> void:
	_shop_service_card_id = &""
	_refresh_shop_card_services.call_deferred()

func _shop_sticker_sale_available() -> bool:
	return ordinary_shop_open and current_phase == GamePhase.PREPARE and current_world_view == WorldView.COLLECTION and not _tabletop_panels_parked and _shop_card_service_panel.visible and is_instance_valid(_toolbox_overlay) and not _toolbox_closing and not is_instance_valid(_toolbox_tween)

func _shop_sticker_sale_price(state: Dictionary) -> int:
	if state.is_empty() or state.get("kind", "emblem") != "emblem": return -1
	for definition: Dictionary in EmblemLibraryData.get_definitions():
		if String(definition.id) == String(state.get("emblem_id", "")):
			return ordinary_shop_service.sticker_sale_price(definition)
	return -1

func _can_select_shop_sticker(data: Dictionary) -> bool:
	if not _shop_sticker_sale_available() or data.get("kind") != &"emblem_library": return false
	var requested: Dictionary = data.get("definition", {}).get("returned_state", {})
	var state: Dictionary = emblem_library.get_inventory_item(StringName(String(requested.get("instance_id", ""))))
	return not state.is_empty() and state.instance_id != String(_shop_service_sticker_id) and _shop_sticker_sale_price(state) >= 0

func _select_shop_sticker(data: Dictionary) -> void:
	if not _can_select_shop_sticker(data): return
	var visual := data.get("drag_visual") as Control
	var entry_center := visual.get_global_transform_with_canvas() * (visual.size * 0.5) if is_instance_valid(visual) else Vector2.INF
	_shop_service_slot.return_card()
	_clear_shop_service_sticker()
	_finish_shop_card_service_undo()
	_shop_service_sticker_id = StringName(String(data.definition.returned_state.instance_id))
	emblem_library.set_reserved_item_ids([_shop_service_sticker_id])
	_refresh_shop_card_services()
	_shop_board_view._sale_sticker.play_return_feedback(entry_center)

func _clear_shop_service_sticker() -> void:
	_shop_service_sticker_id = &""
	if is_instance_valid(emblem_library): emblem_library.set_reserved_item_ids([])

func _return_shop_service_sticker(release_center: Vector2) -> void:
	var id := _shop_service_sticker_id
	_clear_shop_service_sticker()
	_refresh_shop_card_services()
	emblem_library.animate_sticker_return(id, release_center)

func _execute_shop_sticker_sale() -> void:
	if not _shop_sticker_sale_available(): return
	var state: Dictionary = emblem_library.get_inventory_item(_shop_service_sticker_id)
	var price := _shop_sticker_sale_price(state)
	if price < 0: return
	var inventory: Array = emblem_library.get_inventory_state()
	var gold: int = run_reward_state.gold
	if not emblem_library.consume_returned(state): return
	run_reward_state.add_gold(price)
	if save_run_to_path(run_save_path) != OK:
		emblem_library.restore_inventory_state(inventory)
		run_reward_state.gold = gold
		ordinary_shop_status.text = "纹章出售存档失败，原纹章与金币已恢复，可重试"
		_refresh_shop_card_services()
		return
	_clear_shop_service_sticker()
	_shop_service_undo = {"sold_sticker": state.duplicate(true), "gold_delta": price}
	ordinary_shop_status.text = "已出售%s，获得%d金币" % [String(state.emblem_id), price]
	_refresh_shop_card_services()

func _undo_shop_sticker_sale() -> void:
	var undo := _shop_service_undo.duplicate(true)
	var state: Dictionary = undo.sold_sticker
	var price := int(undo.gold_delta)
	if run_reward_state.gold < price: return
	var inventory: Array = emblem_library.get_inventory_state()
	if not emblem_library.return_sticker(state):
		ordinary_shop_status.text = "纹章原位置被占用，请腾出后重试撤销"
		return
	run_reward_state.gold -= price
	if save_run_to_path(run_save_path) != OK:
		emblem_library.restore_inventory_state(inventory)
		run_reward_state.gold += price
		ordinary_shop_status.text = "撤销存档失败，保留成交结果，可重试"
		return
	_finish_shop_card_service_undo()
	if _shop_sticker_sale_available():
		_shop_service_sticker_id = StringName(String(state.instance_id))
		emblem_library.set_reserved_item_ids([_shop_service_sticker_id])
	ordinary_shop_status.text = "已撤销纹章出售，返还原实例并扣回%d金币" % price
	_refresh_shop_card_services()

func _find_service_card_view(owned: OwnedCard) -> CardView:
	for row: BattlefieldRow in [front_row, back_row]:
		for slot: BoardSlot in row.get_squads():
			for view: CardView in slot.get_card_views():
				if view.get_owned_card() == owned: return view
	var collection_slot := _find_collection_slot_for_owned_card(owned)
	return collection_slot.get_child(0) as CardView if is_instance_valid(collection_slot) and collection_slot.get_child_count() > 0 else null


func _show_card_quest_reward(owned: OwnedCard) -> void:
	var style := _keyword_fx.Catalog.selected(&"quest")
	if style < 0 or owned == null or owned.card_data == null: return
	var view := _find_service_card_view(owned)
	var stamp := Node2D.new()
	stamp.name = "QuestReward"
	stamp.z_index = 3650 # 越过商店和结算面板，检视与暂停界面仍可盖住印章
	add_child(stamp, true)
	if is_instance_valid(view) and view.is_visible_in_tree() and not view.is_queued_for_deletion():
		stamp.transform = get_global_transform_with_canvas().affine_inverse() * view.get_global_transform_with_canvas()
		stamp.position = stamp.transform * (view.size * .5)
	if current_phase == GamePhase.RESULT or ordinary_shop_panel.visible or not Rect2(Vector2.ZERO, size).grow(-70).has_point(stamp.position):
		# 结算时任务卡可能已被回收，或在商店下方。用同一张原生卡面短暂展示，不重建持有实例。
		var index := find_children("QuestReward*", "Node2D", false, false).size() - 1
		stamp.transform = Transform2D(0, Vector2(104 + 116 * (index % 10), 142 + 154 * floori(index / 10.0)))
		view = CARD_VIEW_SCENE.instantiate() as CardView
		view.configure_drag_source(false)
		view.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		stamp.add_child(view)
		view.set_card_data(owned.card_data)
		view.set_owned_card(owned)
		view.position = (-view.size * .5).round()
	var fx := _keyword_fx.Visual.new()
	fx.setup(&"quest", style, view)
	fx.z_index = 25
	stamp.add_child(fx)
	var duration := _keyword_fx.Catalog.life(&"quest")
	var tween := stamp.create_tween()
	tween.tween_method(fx.sample, 0.0, duration, duration)
	tween.tween_callback(stamp.queue_free)


func _take_service_card_view(owned: OwnedCard) -> CardView:
	for service: PanelContainer in _card_service_slots():
		if service._selected_card == owned and is_instance_valid(service._card_view):
			return service.take_card_view()
	var view := _find_service_card_view(owned)
	var origin: Dictionary = {}
	if is_instance_valid(view):
		if view._drag_source_slot is SquadView:
			var source := view._drag_source_slot as SquadView
			origin = {"source_type": &"board", "source_row": source._source_row, "source_slot": source, "source_squad": source, "squad_data": source.get_squad_data(), "card_data": view.card_data}
			source.detach_card_view(view)
		view.reparent(_click_carry_layer)
	else:
		view = CARD_VIEW_SCENE.instantiate() as CardView
		_click_carry_layer.add_child(view)
		view.set_card_data(owned.card_data)
		view.set_owned_card(owned)
	view.set_meta("service_origin", origin)
	for signal_name: String in ["card_clicked", "inspection_requested", "click_carry_requested", "mouse_entered", "mouse_exited"]:
		for connection: Dictionary in view.get_signal_connection_list(signal_name):
			if connection.callable.get_object() != view: view.disconnect(signal_name, connection.callable)
	view.inspection_requested.connect(_on_card_inspection_requested)
	view.click_carry_requested.connect(_on_click_carry_requested)
	view.card_clicked.connect(_on_collection_card_clicked)
	if not view.collection_return_requested.is_connected(_animate_collection_card_entry):
		view.collection_return_requested.connect(_animate_collection_card_entry)
	view.clear_pointer_hover_feedback()
	_refresh_drag_availability()
	_build_collection_cards.call_deferred()
	_refresh_spell_preparation_tray()
	_refresh_resource_preparation_trays()
	return view


func _release_service_card_view(owned: OwnedCard, entry: Vector2) -> void:
	if owned == null or owned_card_collection.get_by_instance_id(owned.instance_id) != owned: return
	_refresh_drag_availability()
	for row: BattlefieldRow in [front_row, back_row]:
		for slot: BoardSlot in row.get_squads():
			var data := slot.get_squad_data()
			var definition := data.get_card_data_for_owned_instance(owned.instance_id)
			if definition != null:
				slot.set_squad_data(data)
				var target_view := slot.get_card_view(definition)
				_animate_collection_card_entry(target_view, entry)
				return
	_build_collection_cards()
	_refresh_spell_preparation_tray()
	_refresh_resource_preparation_trays()
	var target := _find_collection_slot_for_owned_card(owned)
	if is_instance_valid(target) and target.get_child_count() > 0:
		_animate_collection_card_entry(target.get_child(0), entry)


func _is_owned_card_in_service(owned: OwnedCard) -> bool:
	for slot: PanelContainer in _card_service_slots():
		if slot._selected_card == owned: return true
	return false


func _card_service_slots() -> Array[PanelContainer]:
	var slots: Array[PanelContainer] = []
	if is_instance_valid(_shop_service_slot): slots.append(_shop_service_slot)
	slots.append_array(_shop_exchange_slots)
	if maze_controller != null and is_instance_valid(maze_controller._enhancement_slot): slots.append(maze_controller._enhancement_slot)
	return slots


func _return_service_cards() -> void:
	if is_instance_valid(_shop_exchange_animation): _shop_exchange_animation.cancel()
	for slot: PanelContainer in _card_service_slots(): slot.return_card(false)


func _refresh_shop_card_services() -> void:
	if not is_instance_valid(_shop_card_service_panel): return
	var owned := owned_card_collection.get_by_instance_id(_shop_service_card_id)
	if owned == null: _shop_service_card_id = &""
	_shop_service_slot.show_card(owned)
	_shop_board_view.sync_service(owned)
	if _shop_card_service_panel.visible: _refresh_shop_exchange()


func _create_action_pack_art(action: int) -> Control:
	var art := ActionPackArtScript.new() as Control
	art.configure(action)
	return art


func _toggle_action_procurement() -> void:
	if is_instance_valid(_shop_pack_payment): return
	if not ordinary_shop_open or current_phase != GamePhase.PREPARE: return
	_close_shop_card_services()
	_shop_procurement_action = 0 if _shop_procurement_action < 0 else -1
	_refresh_ordinary_shop_panel()
	ordinary_shop_status.text = "选择行动方式采购；商品内容在进店或刷新时固定。" if _shop_procurement_action >= 0 else "普通商品；也可选择定向采购或置换。"


func _select_action_procurement(action: int) -> void:
	_shop_procurement_action = action
	_refresh_ordinary_shop_panel()
	ordinary_shop_status.text = CardData.get_action_type_name_for(action as CardData.ActionType) + "定向采购；售罄或旧商店无定向商品时，刷新即可补货。"


func _close_shop_exchange() -> void:
	if is_instance_valid(_shop_exchange_animation):
		_shop_exchange_animation.cancel()
	if is_instance_valid(_shop_exchange_panel): _shop_exchange_panel.visible = false
	for index: int in _shop_exchange_slots.size():
		_shop_exchange_slots[index].return_card(false)
		_shop_exchange_ids[index] = &""


func _can_select_exchange_card(data: Dictionary, index: int) -> bool:
	var owned := data.get("owned_card") as OwnedCard
	if not ordinary_shop_open or current_phase != GamePhase.PREPARE or not _shop_exchange_panel.is_visible_in_tree() or owned == null or data.get("source_slot") == _shop_exchange_slots[index] or data.get("kind") != &"card" or owned_card_collection.get_by_instance_id(owned.instance_id) != owned: return false
	var transferring := _is_service_card_transfer(data, owned)
	if owned.instance_id == _shop_service_card_id and not transferring: return false
	if owned.card_data.card_type != CardData.CardType.MINION or owned.card_data.is_derived or int(owned.card_data.rarity) > _random_reward_rarity(ordinary_shop_service.config.card_exchange.maximum_input_rarity): return false
	var squad := _get_squad_for_owned_instance(owned.instance_id)
	if squad != null and squad.get_card_count() > 1: return false
	for other: int in _shop_exchange_ids.size():
		if other == index: continue
		var selected := owned_card_collection.get_by_instance_id(_shop_exchange_ids[other])
		if selected != null and selected.instance_id == owned.instance_id and not (transferring and data.source_slot == _shop_exchange_slots[other]): return false
	return true


func _select_exchange_card(data: Dictionary, index: int) -> void:
	if not _can_select_exchange_card(data, index): return
	if _shop_exchange_ids[index] != (data.owned_card as OwnedCard).instance_id:
		_finish_shop_card_service_undo()
	var entry_position: Vector2 = CardServiceSlotScript.get_entry_position(data)
	_shop_exchange_ids[index] = (data.owned_card as OwnedCard).instance_id
	_refresh_shop_exchange()
	_shop_exchange_slots[index].animate_entry_from_global_position(entry_position)


func _on_exchange_card_returned(index: int) -> void:
	_shop_exchange_ids[index] = &""
	_refresh_shop_exchange.call_deferred()


func _exchange_candidates() -> Array[CardData]:
	var pool: Array[CardData] = []
	var rarity := -1
	var remaining: Array[OwnedCard] = []
	for owned: OwnedCard in owned_card_collection.get_cards():
		if _shop_exchange_ids.has(owned.instance_id):
			if rarity >= 0 and rarity != int(owned.card_data.rarity): return pool
			rarity = int(owned.card_data.rarity)
		else: remaining.append(owned)
	# 尚可撤销的唯一卡仍保留取得资格，避免本页融合产出同名IV后无法返还。
	for entry: Dictionary in _shop_service_undo.get("cards", []):
		remaining.append(entry.state.owned_card_ref as OwnedCard)
	if rarity < 0 or rarity > _random_reward_rarity(ordinary_shop_service.config.card_exchange.maximum_input_rarity): return pool
	for definition: CardData in ordinary_shop_service._eligible_cards(_get_shop_card_definitions(), remaining):
		if definition.card_type == CardData.CardType.MINION and int(definition.rarity) == rarity + 1: pool.append(definition)
	return pool


func _refresh_shop_exchange() -> void:
	if not is_instance_valid(_shop_exchange_panel): return
	var selected := 0
	for index: int in _shop_exchange_ids.size():
		var owned := owned_card_collection.get_by_instance_id(_shop_exchange_ids[index])
		if owned == null: _shop_exchange_ids[index] = &""
		else: selected += 1
		_shop_exchange_slots[index].show_card(owned)
	_shop_exchange_confirm.disabled = selected != _shop_exchange_ids.size() or _exchange_candidates().is_empty() or run_reward_state.gold < int(ordinary_shop_service.config.card_exchange.gold_cost)
	_shop_exchange_status.text = "拖入3张同品级随从（I～III），免费换高一级随机随从。\n原卡、贴纸与成长会消耗；装备归还收藏。\n已放入%d/3张；小队成员请先拆开。" % selected
	if selected == _shop_exchange_ids.size() and _exchange_candidates().is_empty(): _shop_exchange_status.text += "\n当前没有可获得的高一级随从，不能置换。"

	_shop_board_view.sync_exchange()


func _execute_shop_exchange() -> void:
	if is_instance_valid(_shop_exchange_animation): return
	if not ordinary_shop_open or current_phase != GamePhase.PREPARE or not _shop_exchange_panel.is_visible_in_tree() or run_reward_state.gold < int(ordinary_shop_service.config.card_exchange.gold_cost): return
	for index: int in _shop_exchange_ids.size():
		var owned := owned_card_collection.get_by_instance_id(_shop_exchange_ids[index])
		if owned == null or not _can_select_exchange_card({"kind": &"card", "owned_card": owned}, index):
			_refresh_shop_exchange()
			return
	var pool := _exchange_candidates()
	if pool.is_empty():
		_refresh_shop_exchange()
		return
	var before := _capture_shop_card_transaction()
	var previous_cards := owned_card_collection.get_cards()
	var material_visuals: Array[Dictionary] = []
	for index: int in _shop_exchange_ids.size():
		var slot := _shop_exchange_slots[index]
		var view := slot._card_view as CardView
		material_visuals.append({"owned_card": owned_card_collection.get_by_instance_id(_shop_exchange_ids[index]), "center": view.get_global_transform_with_canvas() * (view.card_size * 0.5) if is_instance_valid(view) else slot.get_global_rect().get_center(), "scale": view.get_global_transform_with_canvas().get_scale() if is_instance_valid(view) else Vector2.ONE, "rotation": view.rotation if is_instance_valid(view) else 0.0})
	var remaining: Array[OwnedCard] = []
	for owned: OwnedCard in owned_card_collection.get_cards():
		if not _shop_exchange_ids.has(owned.instance_id): remaining.append(owned)
	var next_rng: RandomNumberGenerator = ordinary_shop_service._copy_rng(ordinary_shop_service.rng)
	var definition: CardData = ordinary_shop_service.draw_card_candidate(pool, next_rng, ordinary_shop_service.count_owned_cards(remaining))
	_return_service_cards()
	for id: StringName in _shop_exchange_ids:
		_remove_owned_instance_from_rows(id)
		owned_card_collection.remove_by_instance_id(id)
	run_reward_state.gold -= int(ordinary_shop_service.config.card_exchange.gold_cost)
	var awarded := owned_card_collection.create_card(definition, next_rng)
	ordinary_shop_service.rng.state = next_rng.state
	if awarded == null or save_run_to_path(run_save_path) != OK:
		_restore_shop_card_transaction(before)
		ordinary_shop_status.text = "置换保存失败，三张卡、装备与随机状态已恢复。"
		return
	_shop_exchange_ids.fill(&"")
	_shop_board_view._header.bump_gold_icon()
	_sync_legacy_collection_cards()
	_build_collection_cards(null, null, true)
	_refresh_shop_exchange()
	ordinary_shop_status.text = "置换获得：" + awarded.card_data.display_name
	_refresh_shop_card_services()
	_play_shop_exchange_animation(material_visuals, awarded, _new_card_acquisition_entries(previous_cards, [awarded]))


func _play_shop_exchange_animation(materials: Array[Dictionary], awarded: OwnedCard, additional_awards: Array[Dictionary] = []) -> void:
	_cancel_click_carry()
	var view_slot := _find_collection_slot_for_owned_card(awarded)
	if is_instance_valid(view_slot): view_slot.visible = false
	_shop_exchange_animation = CardExchangeAnimationScript.new()
	_shop_exchange_animation.name = "CardExchangeAnimation"
	add_child(_shop_exchange_animation)
	_shop_exchange_animation.finished.connect(func():
		var completed: bool = _shop_exchange_animation.stage == &"finished"
		_shop_exchange_animation = null
		var current_slot := _find_collection_slot_for_owned_card(awarded)
		if is_instance_valid(current_slot): current_slot.visible = true
		if completed: _play_card_acquisitions(additional_awards)
	)
	_shop_exchange_animation.landed.connect(func():
		var current_slot := _find_collection_slot_for_owned_card(awarded)
		if is_instance_valid(current_slot): current_slot.visible = true
	)
	_shop_exchange_animation.play(materials, awarded, self)


func _shop_card_sale_price(owned: OwnedCard) -> int:
	if owned == null or owned.card_data == null:
		return 0
	var sale_config := ordinary_shop_service.config.get("card_sale", {}) as Dictionary
	var base_prices := sale_config.get("base_prices", {}) as Dictionary
	var price := int(base_prices.get(["I", "II", "III", "IV", "V"][int(owned.card_data.rarity)], 1))
	if owned.card_data.card_type == CardData.CardType.SPELL:
		var maximum_durability := maxi(int(owned.card_data.rarity) + 1, 1)
		price = ceili(float(price * maxi(owned.spell_durability, 0)) / float(maximum_durability))
	for state: Dictionary in owned.emblem_slots + owned.rune_stickers:
		if not state.is_empty():
			price += int(sale_config.get("sticker_bonus", 1))
	var rune_bonuses: Array = sale_config.revealed_rune_bonuses
	for index in owned.rune_revealed.size():
		var level := owned.revealed_rune_level(index)
		if level > 0:
			price += int(rune_bonuses[level - 1])
	for state: Dictionary in owned.wound_slots:
		if not state.is_empty():
			price -= int(sale_config.get("wound_penalty", 1))
	var surface_bonus := int(sale_config.get("surface_bonuses", {}).get(CardAppearance.SURFACE_KEYS[owned.surface_finish], 0))
	var art_bonus := int(sale_config.get("art_bonuses", {}).get(CardAppearance.ART_KEYS[owned.art_finish], 0))
	return maxi(price, int(sale_config.get("minimum_price", 1))) + surface_bonus + art_bonus


func _execute_shop_sale(instance_id: StringName, expected_value: int) -> void:
	if not ordinary_shop_open or current_phase != GamePhase.PREPARE:
		return
	var owned := owned_card_collection.get_by_instance_id(instance_id)
	var hosted_squad := _get_squad_for_owned_instance(instance_id)
	if owned == null or _shop_card_sale_price(owned) != expected_value or (hosted_squad != null and hosted_squad.get_card_count() > 1 and not _is_owned_card_in_service(owned)):
		ordinary_shop_status.text = "出售条件已变化，没有销毁卡牌"
		return
	var card: CardView = _shop_service_slot._card_view
	var origin := _shop_service_slot.get_global_rect().get_center()
	if is_instance_valid(card) and card.get_owned_card() == owned:
		origin = card.get_global_transform_with_canvas() * (card.card_size * 0.5)
	var before := _capture_shop_card_transaction()
	_return_service_cards()
	var sold_value := expected_value
	_remove_owned_instance_from_rows(instance_id)
	prepared_spell_instance_ids.erase(instance_id)
	resource_board_state.deployments.get("player", {}).erase(String(instance_id))
	owned_card_collection.remove_by_instance_id(instance_id)
	run_reward_state.add_gold(sold_value)
	if save_run_to_path(run_save_path) != OK:
		_restore_shop_card_transaction(before)
		ordinary_shop_status.text = "出售存档失败，卡牌与金币已恢复"
		return
	_remove_missing_equipment_from_board()
	_sync_legacy_collection_cards()
	_remember_shop_card_service(before, instance_id, sold_value)
	_play_shop_sale_coins(origin, sold_value)
	_build_collection_cards(null, null, true)
	ordinary_shop_status.text = "已出售%s，获得%d金币" % [owned.card_data.display_name, sold_value]
	_refresh_shop_card_services()
	_refresh_ordinary_shop_panel()
	_refresh_spell_preparation_tray()


func _play_shop_sale_coins(origin: Vector2, amount: int) -> void:
	var header: Control = _shop_board_view._header
	var flight := ShopCoins.new()
	flight.name = "ShopSaleCoins"
	flight.top_level = true
	flight.z_index = 2750 # 与付款同层，覆盖服务卡面
	add_child(flight)
	_shop_sale_coins = flight
	header.begin_gold_transfer(run_reward_state.gold - amount)
	flight.coin_landed.connect(func(remaining: int):
		header.set_gold_delta(amount - remaining)
		header.land_gold_coin())
	flight.finished.connect(header.settle_gold_transfer, CONNECT_ONE_SHOT)
	flight.play(amount, origin, header.gold_target, false, Vector2.ZERO)
	flight.burst_remaining()


func _remember_shop_card_service(before: Dictionary, instance_id: StringName, gold_delta: int, stickers: Array[Dictionary] = []) -> void:
	_finish_shop_card_service_undo()
	var removed: Array[Dictionary] = []
	var original_cards: Array = before.collection.cards
	for index: int in original_cards.size():
		var state: Dictionary = original_cards[index]
		if owned_card_collection.get_by_instance_id(state.instance_id) == null:
			removed.append({"index": index, "state": state})
	_shop_service_undo = {"instance_id": instance_id, "cards": removed, "gold_delta": gold_delta, "stickers": stickers.duplicate(true)}


func _finish_shop_card_service_undo() -> void:
	if int(_shop_service_undo.get("gold_delta", 0)) > 0 and not _shop_service_undo.has("sold_sticker"):
		if is_instance_valid(_shop_sale_coins): _shop_sale_coins.free()
		_shop_board_view._header.reset_gold_transfer()
	_shop_service_undo.clear()
	if is_instance_valid(_shop_board_view) and is_instance_valid(_shop_board_view._service_action):
		_shop_board_view._update_service_action()


func _undo_shop_card_service() -> void:
	if _shop_service_undo.is_empty() or not ordinary_shop_open or current_phase != GamePhase.PREPARE or not _shop_card_service_panel.is_visible_in_tree(): return
	if _shop_service_undo.has("sold_sticker"):
		_undo_shop_sticker_sale()
		return
	var undo := _shop_service_undo.duplicate(true)
	var gold_delta := int(undo.gold_delta)
	if run_reward_state.gold < gold_delta: return
	var before := _capture_shop_card_transaction()
	var restored := owned_card_collection.capture_state()
	# 只插回本笔删除的卡（含随源卡离开的衍生卡）；其余实例及新获得卡保持当前状态。
	for entry: Dictionary in undo.cards:
		if owned_card_collection.get_by_instance_id(entry.state.instance_id) != null: return
		(restored.cards as Array).insert(mini(int(entry.index), restored.cards.size()), entry.state)
	_finish_shop_card_service_undo()
	var success := owned_card_collection.restore_state(restored)
	for sticker: Dictionary in undo.stickers:
		if not emblem_library.consume_returned(sticker): success = false
	run_reward_state.gold -= gold_delta
	if not success or save_run_to_path(run_save_path) != OK:
		_shop_service_undo = undo
		_restore_shop_card_transaction(before)
		ordinary_shop_status.text = "撤销未完成，交易结果已保留，可重试"
		return
	_shop_service_card_id = StringName(undo.instance_id)
	_sync_legacy_collection_cards()
	_refresh_shop_card_services()
	_build_collection_cards()
	_refresh_spell_preparation_tray()
	_refresh_ordinary_shop_panel()
	ordinary_shop_status.text = "已撤销：原卡与全部贴纸已返还，已反向结算本笔金币"


func _capture_shop_card_transaction() -> Dictionary:
	return {"collection": owned_card_collection.capture_state(), "reward": run_reward_state.capture_state(), "rows": _current_rows_for_save(), "resources": resource_board_state.capture_state(), "spells": prepared_spell_instance_ids.duplicate(), "inventory": emblem_library.get_inventory_state(), "indicators": celestial_indicators.capture_state(), "shop_rng": ordinary_shop_service.rng.state}


func _restore_shop_card_transaction(before: Dictionary) -> void:
	_return_service_cards()
	ordinary_shop_service.rng.state = int(before.shop_rng)
	owned_card_collection.restore_state(before.collection)
	run_reward_state.restore_state(before.reward)
	emblem_library.restore_inventory_state(before.inventory)
	celestial_indicators.restore_state(before.indicators)
	resource_board_state.restore_state(before.resources, _build_card_definition_registry())
	prepared_spell_instance_ids.assign(before.spells)
	_restore_row_from_snapshot(front_row, before.rows[&"player_front"])
	_restore_row_from_snapshot(back_row, before.rows[&"player_back"])
	_sync_legacy_collection_cards()
	_build_collection_cards()
	_refresh_spell_preparation_tray()
	_refresh_shop_card_services()


func _get_squad_for_owned_instance(instance_id: StringName) -> SquadData:
	for row: BattlefieldRow in [front_row, back_row]:
		for slot: BoardSlot in row.get_squads():
			var squad := slot.get_squad_data()
			if squad != null and squad.get_card_data_for_owned_instance(instance_id) != null:
				return squad
	return null


func _equipment_returned_by_host(instance_id: StringName) -> PackedStringArray:
	var result := PackedStringArray()
	for row: BattlefieldRow in [front_row, back_row]:
		for slot: BoardSlot in row.get_squads():
			var squad := slot.get_squad_data()
			if squad != null and squad.get_card_data_for_owned_instance(instance_id) != null:
				for item: OwnedCard in squad.get_equipped_items(): result.append(item.card_data.display_name)
	return result


func _remove_owned_instance_from_rows(instance_id: StringName) -> void:
	for row: BattlefieldRow in [front_row, back_row]:
		for slot: BoardSlot in row.get_squads().duplicate():
			var squad := slot.get_squad_data()
			if squad == null:
				continue
			var member_data := squad.get_card_data_for_owned_instance(instance_id)
			for equipped: OwnedCard in squad.get_equipped_items():
				if equipped.instance_id == instance_id or member_data != null:
					squad.unequip_item(equipped)
					slot.set_squad_data(squad)
			if member_data != null:
				row.remove_card_from_squad(slot, member_data)


func _on_sticker_inventory_changed() -> void:
	if is_instance_valid(_hero_speech) and is_instance_valid(_hero_speech.confirmation_button): _hero_speech.dismiss()
	# 只有已成功消耗本笔提取实例才结束撤销；移动格位、携带或取消合成不会移除身份。
	for sticker: Dictionary in _shop_service_undo.get("stickers", []):
		if emblem_library.get_inventory_item(StringName(String(sticker.instance_id))).is_empty():
			_finish_shop_card_service_undo()
			_refresh_shop_exchange()
			break
	if not ordinary_shop_open: return
	# 仅更新现有报价的购买资格，不刷新商品、重建卡面或消耗商店随机流。
	for tile: ShopOfferView in ordinary_shop_offer_list.find_children("ShopOffer_*", "Control", true, false):
		var offer: Dictionary = tile.get_meta("offer")
		if offer.get("kind") == "sticker_pack":
			tile.set_purchase_enabled(_can_accept_shop_sticker_offer(offer))


func _can_accept_shop_sticker_offer(offer: Dictionary) -> bool:
	var raw_stickers := offer.get("stickers", []) as Array
	if raw_stickers.size() != int((ordinary_shop_service.config.get("sticker_pack", {}) as Dictionary).get("sticker_count", 5)):
		return false
	for sticker: Dictionary in raw_stickers:
		if String(sticker.get("id", "")).is_empty(): return false
		if sticker.get("id") == "万能贴纸" and _has_universal_sticker_in_collection_or_bag(): return false
	return true


func _open_toolbox_inspection() -> void:
	if is_instance_valid(_toolbox_overlay) or is_instance_valid(_inspection_overlay) or current_phase == GamePhase.BATTLE or _viewing_result_battlefield: return
	_cancel_click_carry()
	var source_transform: Transform2D = emblem_library.get_global_transform_with_canvas()
	_toolbox_layout = {"parent": emblem_library.get_parent(), "index": emblem_library.get_index(), "position": emblem_library.position, "scale": emblem_library.scale, "rotation": emblem_library.rotation, "z_index": emblem_library.z_index}
	_toolbox_overlay = CardInspectionOverlayScript.new()
	_toolbox_overlay.name = "ToolboxInspection"
	_toolbox_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_toolbox_overlay.z_index = 4050 # 独立贴纸页高于商店与结算，低于鼠标携带层
	_toolbox_overlay.close_requested.connect(_close_toolbox_inspection)
	_toolbox_overlay.cancel_carry_if_active = _cancel_inspection_carry_from_overlay
	add_child(_toolbox_overlay)
	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0, 0, 0, 0)
	backdrop.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _click_carry_data.is_empty(): _close_toolbox_inspection())
	_toolbox_overlay.add_child(backdrop)
	emblem_library.reparent(_toolbox_overlay)
	emblem_library.set_inspect_mode(true)
	var target_scale: Vector2 = emblem_library.scale
	var start_transform: Transform2D = _toolbox_overlay.get_global_transform_with_canvas().affine_inverse() * source_transform
	emblem_library.position = start_transform.origin
	emblem_library.scale = start_transform.get_scale()
	emblem_library.rotation = start_transform.get_rotation()
	emblem_library.z_index = 1
	emblem_library.set_drag_enabled(false)
	var close := _make_button("CloseToolbox", "收起贴纸页", Vector2(24, 20), Vector2(144, 32), false)
	close.pressed.connect(_close_toolbox_inspection)
	_toolbox_overlay.add_child(close)
	if ordinary_shop_open and current_world_view == WorldView.COLLECTION and _shop_card_service_panel.visible and not _tabletop_panels_parked:
		_shop_board_view.set_sale_overlay(_toolbox_overlay)
	_toolbox_tween = _toolbox_overlay.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_toolbox_tween.tween_property(emblem_library, "position", TOOLBOX_OPEN_POSITION, TOOLBOX_OPEN_SECONDS)
	_toolbox_tween.tween_property(emblem_library, "scale", target_scale, TOOLBOX_OPEN_SECONDS)
	_toolbox_tween.tween_property(emblem_library, "rotation", 0.0, TOOLBOX_OPEN_SECONDS)
	_toolbox_tween.tween_property(backdrop, "color:a", TOOLBOX_BACKDROP_ALPHA, TOOLBOX_OPEN_SECONDS)
	if maze_controller != null: maze_controller.set_event_delivery_toolbox(_toolbox_overlay)
	_toolbox_tween.chain().tween_callback(func():
		_toolbox_tween = null
		emblem_library.set_drag_enabled(true)
		if maze_controller != null: maze_controller._refresh_event_delivery())


func _close_toolbox_inspection(animate: bool = true) -> void:
	if not is_instance_valid(_toolbox_overlay): return
	if _toolbox_closing and animate: return
	if is_instance_valid(_toolbox_tween): _toolbox_tween.kill()
	_toolbox_tween = null
	_toolbox_closing = true
	_clear_shop_service_sticker()
	_shop_board_view.set_sale_overlay()
	_refresh_shop_card_services()
	_cancel_click_carry()
	if get_viewport().gui_is_dragging(): get_viewport().gui_cancel_drag()
	if maze_controller != null: maze_controller.set_event_delivery_toolbox()
	emblem_library.set_drag_enabled(false)
	if not animate:
		_finish_toolbox_inspection()
		return
	var parent_transform: Transform2D = _toolbox_layout.parent.get_global_transform_with_canvas()
	var original_transform := Transform2D(float(_toolbox_layout.rotation), _toolbox_layout.scale as Vector2, 0.0, _toolbox_layout.position as Vector2)
	var target_transform: Transform2D = _toolbox_overlay.get_global_transform_with_canvas().affine_inverse() * parent_transform * original_transform
	(_toolbox_overlay.get_node("CloseToolbox") as Button).disabled = true
	_toolbox_tween = _toolbox_overlay.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_toolbox_tween.tween_property(emblem_library, "position", target_transform.origin, TOOLBOX_OPEN_SECONDS)
	_toolbox_tween.tween_property(emblem_library, "scale", target_transform.get_scale(), TOOLBOX_OPEN_SECONDS)
	_toolbox_tween.tween_property(emblem_library, "rotation", target_transform.get_rotation(), TOOLBOX_OPEN_SECONDS)
	_toolbox_tween.tween_property(_toolbox_overlay.get_node("Backdrop"), "color:a", 0.0, TOOLBOX_OPEN_SECONDS)
	_toolbox_tween.chain().tween_callback(_finish_toolbox_inspection)


func _finish_toolbox_inspection() -> void:
	if not is_instance_valid(_toolbox_overlay): return
	if is_instance_valid(_toolbox_tween): _toolbox_tween.kill()
	_toolbox_tween = null
	emblem_library.reparent(_toolbox_layout.parent)
	_toolbox_layout.parent.move_child(emblem_library, int(_toolbox_layout.index))
	emblem_library.set_inspect_mode(false)
	emblem_library.position = _toolbox_layout.position
	emblem_library.scale = _toolbox_layout.scale
	emblem_library.rotation = _toolbox_layout.rotation
	emblem_library.z_index = int(_toolbox_layout.z_index)
	emblem_library.set_drag_enabled(false)
	_toolbox_layout.clear()
	_toolbox_overlay.queue_free()
	_toolbox_overlay = null
	_toolbox_closing = false


func hero_say(message: String, seconds: float = HeroSpeech.DEFAULT_SECONDS, confirmation_button: BaseButton = null) -> void:
	_hero_speech.say(message, player_avatar_button, seconds, confirmation_button)


func _build_escape_pause_menu() -> void:
	# CanvasLayer 同时把绘制与鼠标命中放到流程面板上方；z_index 只改变绘制顺序。
	var menu_layer := CanvasLayer.new()
	menu_layer.name = "EscapeMenuLayer"
	menu_layer.layer = ESCAPE_PAUSE_MENU_Z_INDEX
	menu_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(menu_layer)
	visibility_changed.connect(func(): menu_layer.visible = is_visible_in_tree())
	_escape_pause_menu = ESCAPE_PAUSE_MENU_SCRIPT.new() as EscapePauseMenu
	_escape_pause_menu.name = "EscapePauseMenu"
	var pages := get_node("%CollectionViewport") as Control
	_escape_pause_menu.book_rect = Rect2(pages.get_global_rect().position - COLLECTION_VIEW_ORIGIN, pages.size)
	var book := pages.get_parent() as Control
	_escape_pause_menu.book_bounds = Rect2(book.global_position - COLLECTION_VIEW_ORIGIN, book.size).grow_individual(0, BOOK_HEADER_OVERHANG, 0, 0)
	_escape_pause_menu.book_world_origin = COLLECTION_VIEW_ORIGIN
	_escape_pause_menu.book_art = [book.get_node("BookBaseArt"), book.get_node("PageStackArt"),
		book.get_node("RegularPagesArt/RegularLeftPageArt"), book.get_node("RegularPagesArt/RegularRightPageArt")]
	_escape_pause_menu.task_text_provider = task_help_text
	_escape_pause_menu.teaching_entries_provider = gameplay_teaching_entries
	_escape_pause_menu.battle_shortcut_handler = _try_battle_playback_shortcut
	_escape_pause_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not is_instance_valid(lineup_workspace):
		_escape_pause_menu.escape_pressed.connect(_on_escape_pause_menu_requested)
	_escape_pause_menu.teaching_book_closed.connect(_close_inspection_teaching)
	_escape_pause_menu.tool_requested.connect(_on_escape_menu_tool_requested)
	_escape_pause_menu.return_requested.connect(_close_escape_pause_menu.bind(true))
	_escape_pause_menu.restore_requested.connect(_on_escape_menu_restore_requested)
	_escape_pause_menu.diagnostic_export_requested.connect(_on_export_run_diagnostics)
	_escape_pause_menu.target_priority_display_changed.connect(
		_set_battle_target_priority_display_enabled
	)
	menu_layer.add_child(_escape_pause_menu)
	_escape_pause_menu.mount_battle_seed(get_node("WorldContent/BattleSeedPanel"))
	_assign_runtime_owner(_escape_pause_menu)


func _build_click_carry_layer() -> void:
	_click_carry_layer = Control.new()
	_click_carry_layer.name = "ClickCarryLayer"
	_click_carry_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_click_carry_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_click_carry_layer.z_index = 4096
	add_child(_click_carry_layer)


func _build_resource_preparation_trays(parent: Control) -> void:
	player_resource_tray = RESOURCE_PREPARATION_TRAY_SCRIPT.new()
	player_resource_tray.configure(resource_board_state, "player")
	player_resource_tray.z_index = SIDE_TRAY_Z_INDEX
	player_resource_tray.drop_requested.connect(_on_resource_tray_drop_requested.bind("player"))
	player_resource_tray.click_carry_requested.connect(_on_click_carry_requested)
	player_resource_tray.inspection_requested.connect(_on_card_inspection_requested)
	_add_side_drawer(parent, player_resource_tray, 3, PLAYER_RESOURCE_TRAY_POSITION, PLAYER_RESOURCE_TRAY_STOWED)
	enemy_resource_tray = RESOURCE_PREPARATION_TRAY_SCRIPT.new()
	enemy_resource_tray.configure(resource_board_state, "enemy")
	enemy_resource_tray.z_index = SIDE_TRAY_Z_INDEX
	enemy_resource_tray.set_drop_enabled(false)
	enemy_resource_tray.inspection_requested.connect(_on_card_inspection_requested)
	_add_side_drawer(parent, enemy_resource_tray, 0, ENEMY_RESOURCE_TRAY_POSITION, ENEMY_RESOURCE_TRAY_STOWED)
	if is_instance_valid(lineup_workspace):
		enemy_resource_tray.drop_requested.connect(_on_resource_tray_drop_requested.bind("enemy"))
		enemy_resource_tray.click_carry_requested.connect(_on_click_carry_requested)
	elif not enemy_resource_tray.visible:
		enemy_resource_tray.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		enemy_resource_tray.set_process_input(false)


func _refresh_side_trays() -> void:
	if is_instance_valid(lineup_workspace):
		lineup_workspace.refresh_tray_visibility()
		return
	# PREPARE 也包含选路、事件与商店，只有选定遭遇后的正式备战才拉出三块。
	var battle := current_phase == GamePhase.BATTLE and not is_instance_valid(battle_reward_chest)
	if maze_controller != null:
		battle = battle and maze_controller.hero.pending_talent_levels.is_empty()
	var prepare := current_phase == GamePhase.PREPARE and (not short_maze_enabled or (maze_controller != null and maze_controller.can_start_battle()))
	_set_side_drawers(not ordinary_shop_open and (prepare or battle), battle)


func _set_side_drawers(active: bool, battle: bool) -> void:
	# 补给先行会在选路时教玩家把刚入藏的法术拖入槽中，只临时打开目标抽屉。
	var hint := get_node_or_null("TaskHint")
	var teaching_spell: bool = hint != null and hint.get_meta("hint_key", "") == ShortMazeController.SPELL_TEACHING_STEPS[2]
	_slide_side_tray(enemy_resource_tray, active, ENEMY_RESOURCE_TRAY_POSITION, ENEMY_RESOURCE_TRAY_STOWED)
	_slide_side_tray(spell_preparation_tray, active or teaching_spell, SPELL_PREPARATION_TRAY_POSITION, PLAYER_SPELL_TRAY_STOWED)
	_slide_side_tray(player_resource_tray, active, PLAYER_RESOURCE_TRAY_POSITION, PLAYER_RESOURCE_TRAY_STOWED)
	_slide_side_tray(enemy_spell_preparation_tray, active and battle, ENEMY_SPELL_TRAY_POSITION, ENEMY_SPELL_TRAY_STOWED)


func _add_side_drawer(world: Control, tray: Control, slot: int, shown: Vector2, hidden: Vector2) -> void:
	var editing := is_instance_valid(lineup_workspace)
	var expanded := editing or (not short_maze_enabled and tray != enemy_spell_preparation_tray)
	tray.position = shown if expanded else hidden
	tray.visible = expanded
	tray.set_meta("expanded", expanded)
	var right := shown.x > hidden.x
	# 槽位图标沿用世界坐标，滑动时只显示箱外部分。3D 木抽屉由深度测试遮挡。
	var mask := Control.new()
	mask.name = ["LeftDrawerClip", "LeftPlayerDrawerClip", "RightDrawerClip", "RightPlayerDrawerClip"][slot]
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := world.get_node("BattlefieldWoodPad") as Control
	var edge := frame.get_rect().end.x if right else frame.position.x
	mask.position.x = edge if right else 0.0
	mask.size = Vector2(world.size.x - edge if right else edge, world.size.y)
	world.add_child(mask)
	var origin := Node2D.new()
	origin.position = -mask.position
	mask.add_child(origin)
	origin.add_child(tray)
	world.get_node("WoodWorld").bind_drawer(slot, tray, shown.x, hidden.x)


func _slide_side_tray(tray: Control, expanded: bool, shown: Vector2, hidden: Vector2) -> void:
	if not is_instance_valid(tray): return
	var tutorial_hides_resource := tray is ResourcePreparationTray and is_smith_tutorial()
	expanded = expanded and not tutorial_hides_resource
	if bool(tray.get_meta("expanded", false)) == expanded and not (tutorial_hides_resource and tray.visible):
		return
	tray.set_meta("expanded", expanded)
	var previous := _side_tray_tweens.get(tray) as Tween
	if is_instance_valid(previous): previous.kill()
	_side_tray_tweens.erase(tray)
	# 收起即解除命中，包括法术图标等子节点。
	tray.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED if expanded else Control.MOUSE_BEHAVIOR_DISABLED
	tray.set_process_input(expanded)
	if not expanded and tray.has_method("_clear_hover_card"):
		tray._clear_hover_card(true)
		tray._set_hover_instance(&"")
	elif not expanded and tray.has_method("clear_hover_card"):
		tray.clear_hover_card()
	var mask := tray.get_parent().get_parent() as Control
	if tutorial_hides_resource:
		tray.position = hidden
		tray.hide()
		mask.clip_contents = false
		return
	mask.clip_contents = true
	tray.show()
	var slide := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_side_tray_tweens[tray] = slide
	slide.tween_property(tray, "position", shown if expanded else hidden, SIDE_TRAY_SLIDE_SECONDS)
	slide.tween_callback(func():
		tray.visible = expanded
		# 最后几个亚像素的位移有时被 Control 合并，底板和布景都要读到最终位置。
		tray.item_rect_changed.emit()
		mask.clip_contents = false
		_side_tray_tweens.erase(tray)
	)


func _initialize_resource_level_if_needed() -> void:
	# 迷宫由协调器新局／读档一次性建立资源板，避免先生成一份随即丢弃的板。
	if short_maze_enabled or is_instance_valid(lineup_workspace): return
	if resource_board_state.level_id.is_empty():
		var level_rng := RandomNumberGenerator.new()
		level_rng.randomize()
		var initial_board := ResourceBoardState.new()
		if not initial_board.initialize_level(&"level_000001", level_rng):
			push_error("无法初始化首关资源区")
			return
		var generation := initial_board.generate_level_resources(_get_resource_definitions(), level_rng)
		if not bool(generation.get("success", false)):
			push_error("首关资源生成失败：%s" % generation.get("reason", "unknown"))
			return
		resource_board_state = initial_board


func _refresh_resource_preparation_trays() -> void:
	var cards := owned_card_collection.get_cards()
	# 重开时控制器先清场，准备阶段稍后才切换。此时也要清除上一战的资源血量。
	var clear_health := current_phase != GamePhase.BATTLE or not battle_controller.is_running()
	if is_instance_valid(player_resource_tray):
		var player_cards := cards.duplicate() if is_instance_valid(lineup_workspace) else cards
		player_cards.append_array(resource_board_state.get_level_resource_cards("player"))
		player_resource_tray.sync_preparation(resource_board_state, "player", player_cards, clear_health)
		player_resource_tray.set_drop_enabled(current_phase == GamePhase.PREPARE and not _is_card_service_active() and (not is_instance_valid(lineup_workspace) or not lineup_workspace.editing_enemy()))
	if is_instance_valid(enemy_resource_tray):
		var enemy_cards := resource_board_state.get_level_resource_cards("enemy")
		if is_instance_valid(lineup_workspace): enemy_cards.append_array(cards)
		enemy_resource_tray.sync_preparation(resource_board_state, "enemy", enemy_cards, clear_health)
	if is_instance_valid(lineup_workspace): lineup_workspace.refresh_tray_visibility()


func _set_resource_trays_carry_active(active: bool) -> void:
	for tray_value in [player_resource_tray, enemy_resource_tray]:
		var tray := tray_value as ResourcePreparationTray
		if is_instance_valid(tray): tray.set_carry_active(active)


func start_new_resource_level(level_id: StringName, rng: RandomNumberGenerator) -> bool:
	var advancing_settled_run := (
		current_phase == GamePhase.RESULT and bool(_last_battle_settlement_result.get("success", false))
	) or (current_phase == GamePhase.PREPARE and not run_reward_state.pending_next_level_from_id.is_empty())
	if (current_phase != GamePhase.PREPARE and not advancing_settled_run) or level_id.is_empty() or rng == null:
		return false
	# 先在候选状态中生成完整新关；失败时保留当前关卡，不留下半生成数据。
	var candidate := ResourceBoardState.new()
	if not candidate.initialize_level(level_id, rng):
		return false
	var definitions := _get_resource_definitions()
	var generation: Dictionary
	if definitions.is_empty():
		# 新档尚无已启用资源卡时，两侧都保持空资源板，不能借用未开放包。
		candidate.resources_generated = true
		generation = {"success": true}
	else:
		generation = candidate.generate_level_resources(definitions, rng)
	if not bool(generation.get("success", false)):
		push_error("新关资源生成失败：%s" % generation.get("reason", "unknown"))
		return false
	resource_board_state = candidate
	_build_collection_cards()
	return true


func _get_resource_definitions() -> Array[CardData]:
	var result: Array[CardData] = []
	if is_smith_tutorial(): return result
	for definition: CardData in _build_card_definition_registry().values():
		if definition.card_type == CardData.CardType.RESOURCE and definition.is_available and not definition.is_derived:
			if definition.pack_id in [&"spirit_stained_forest", &"styx_tomb"]: continue
			if short_maze_enabled and not profile_progress.run.get("enabled_unlocks", {}).is_empty() and not run_pack_enabled(String(definition.pack_id)): continue
			result.append(definition)
	return result


func _on_resource_tray_drop_requested(data: Dictionary, resolution: Dictionary, owner_side: String) -> void:
	_commit_resource_preparation_drop(data, resolution, owner_side)


func _commit_resource_preparation_drop(data: Dictionary, resolution: Dictionary, owner_side: String = "player") -> bool:
	if current_phase != GamePhase.PREPARE or (owner_side != "player" and not is_instance_valid(lineup_workspace)):
		return false
	var owned := data.get("owned_card") as OwnedCard
	if owned == null or owned.card_data == null or owned.card_data.card_type != CardData.CardType.RESOURCE or owned_card_collection.get_by_instance_id(owned.instance_id) != owned:
		return false
	if is_instance_valid(lineup_workspace) and resolution.has("editor_cell"):
		return lineup_workspace.begin_resource_drop(owned, resolution.editor_cell)
	if data.get("source_type") == &"collection" and _is_owned_card_deployed(owned):
		return false
	var tray := (enemy_resource_tray if owner_side == "enemy" else player_resource_tray) as ResourcePreparationTray
	if not tray.commit_drop(data, resolution):
		return false
	_build_collection_cards()
	_refresh_resource_preparation_trays()
	return true


func _find_resource_tray_at(pointer_global_position: Vector2) -> ResourcePreparationTray:
	if is_instance_valid(lineup_workspace):
		var tray: ResourcePreparationTray = lineup_workspace.active_resource_tray()
		return tray if tray.is_visible_in_tree() and tray.is_drop_position_global(pointer_global_position) else null
	for tray_value in [player_resource_tray, enemy_resource_tray]:
		var tray := tray_value as ResourcePreparationTray
		if is_instance_valid(tray) and tray.is_drop_position_global(pointer_global_position):
			return tray
	return null


func _build_spell_preparation_tray(parent: Control) -> void:
	spell_header_light_settings.load_saved()
	spell_preparation_tray = SPELL_PREPARATION_TRAY_SCRIPT.new() as Control
	spell_preparation_tray.name = "SpellPreparationTray"
	spell_preparation_tray.header_light_settings = spell_header_light_settings
	spell_preparation_tray.z_index = SIDE_TRAY_Z_INDEX
	_add_side_drawer(parent, spell_preparation_tray, 1, SPELL_PREPARATION_TRAY_POSITION, PLAYER_SPELL_TRAY_STOWED)
	spell_preparation_tray.call(
		"set_drop_index_resolver", Callable(self, "_resolve_prepared_spell_drop_index")
	)
	spell_preparation_tray.drop_requested.connect(_on_spell_preparation_drop_requested)
	spell_preparation_tray.click_carry_requested.connect(_on_click_carry_requested)
	spell_preparation_tray.inspection_requested.connect(_on_card_inspection_requested)
	enemy_spell_preparation_tray = SPELL_PREPARATION_TRAY_SCRIPT.new()
	enemy_spell_preparation_tray.enemy_display = true
	enemy_spell_preparation_tray.header_light_settings = spell_header_light_settings
	enemy_spell_preparation_tray.name = "EnemySpellPreparationTray"
	enemy_spell_preparation_tray.z_index = SIDE_TRAY_Z_INDEX
	_add_side_drawer(parent, enemy_spell_preparation_tray, 2, ENEMY_SPELL_TRAY_POSITION, ENEMY_SPELL_TRAY_STOWED)
	enemy_spell_preparation_tray.set_drop_enabled(false)
	enemy_spell_preparation_tray.inspection_requested.connect(_on_card_inspection_requested)
	if is_instance_valid(lineup_workspace):
		enemy_spell_preparation_tray.set_drop_index_resolver(_resolve_prepared_spell_drop_index)
		enemy_spell_preparation_tray.drop_requested.connect(_on_spell_preparation_drop_requested)
		enemy_spell_preparation_tray.click_carry_requested.connect(_on_click_carry_requested)
	else:
		enemy_spell_preparation_tray.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED



func _add_texture_layer(
	parent: Control,
	node_name: String,
	texture: Texture2D,
	pos: Vector2,
	node_size: Vector2,
	depth: int
) -> TextureRect:
	var layer := TextureRect.new()
	layer.name = node_name
	layer.texture = texture
	layer.position = pos
	layer.size = node_size
	layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	layer.stretch_mode = TextureRect.STRETCH_SCALE
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.z_index = depth
	parent.add_child(layer)
	# TextureRect 入树时可能按纹理最小尺寸重算 Rect，因此入树后写回设计坐标。
	layer.position = pos
	layer.size = node_size
	return layer


func _make_character_texture(region: Rect2) -> AtlasTexture:
	return _make_atlas_texture(CHARACTER_SHEET_TEXTURE, region)


func _make_player_avatar_frame_texture(frame_index: int) -> AtlasTexture:
	return _make_atlas_texture(
		PLAYER_AVATAR_TURN_TEXTURE,
		Rect2(PLAYER_AVATAR_FRAME_SIZE.x * frame_index, 0.0, PLAYER_AVATAR_FRAME_SIZE.x, PLAYER_AVATAR_FRAME_SIZE.y)
	)


func _make_atlas_texture(atlas: Texture2D, region: Rect2) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = atlas
	texture.region = region
	return texture


func _build_enemy_avatar(parent: Control) -> void:
	var avatar := TextureRect.new()
	avatar.name = "EnemyAvatar"
	avatar.unique_name_in_owner = true
	avatar.texture = _make_character_texture(CHARACTER_FRONT_REGION)
	avatar.position = Vector2(-1.5, -26) # 按原稿完整人物中心(99,67.5)适配；保留现用头像原尺寸
	avatar.size = CHARACTER_FRONT_REGION.size
	avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar.stretch_mode = TextureRect.STRETCH_SCALE
	avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar.z_index = 100
	parent.add_child(avatar)
	avatar.position = Vector2(-1.5, -26)
	avatar.size = CHARACTER_FRONT_REGION.size
	# 对方人物仍是原生二维绘图，单独接收桌面漫反射；玩家三维棋子沿用真实灯光。
	parent.get_node("WoodWorld").bind_canvas_surface(avatar)


func _build_battle_hud(parent: Control) -> void:
	var speed_bar := BATTLE_SPEED_BAR_SCRIPT.new()
	speed_bar.name = "BattleSpeedBar"
	speed_bar.unique_name_in_owner = true
	speed_bar.position = BATTLE_SPEED_BAR_POSITION
	speed_bar.z_index = 200
	speed_bar.visible = false
	parent.add_child(speed_bar)
	speed_bar.slot_selected.connect(_on_battle_speed_slot_selected)
	var timer := BATTLE_TIME_BAR_SCRIPT.new()
	timer.name = "BattleTimeBar"
	timer.unique_name_in_owner = true
	timer.position = BATTLE_TIMER_POSITION
	timer.z_index = 200 # 时间条盖住中线底板，不遮挡卡面
	parent.add_child(timer)

	var seed_panel := PanelContainer.new()
	seed_panel.name = "BattleSeedPanel"
	seed_panel.unique_name_in_owner = true
	seed_panel.size = BATTLE_SEED_PANEL_SIZE
	seed_panel.custom_minimum_size = BATTLE_SEED_PANEL_SIZE
	seed_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var seed_style := StyleBoxFlat.new()
	seed_style.bg_color = Color(0.025, 0.035, 0.043, 0.9)
	seed_style.border_color = Color(0.31, 0.55, 0.58, 0.9)
	seed_style.set_border_width_all(1)
	seed_style.set_corner_radius_all(4)
	seed_style.content_margin_left = 6.0
	seed_style.content_margin_top = 4.0
	seed_style.content_margin_right = 6.0
	seed_style.content_margin_bottom = 4.0
	seed_panel.add_theme_stylebox_override("panel", seed_style)
	parent.add_child(seed_panel)

	var seed_layout := VBoxContainer.new()
	seed_layout.add_theme_constant_override("separation", 2)
	seed_panel.add_child(seed_layout)
	battle_seed_title = Label.new()
	battle_seed_title.text = "战斗种子"
	battle_seed_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	battle_seed_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	battle_seed_title.size_flags_vertical = Control.SIZE_EXPAND_FILL
	battle_seed_title.add_theme_font_size_override("font_size", 16) # 与书页正文接近，留够两行种子
	battle_seed_title.add_theme_color_override("font_color", Color("f5df9b"))
	seed_layout.add_child(battle_seed_title)
	var seed_controls := HBoxContainer.new()
	seed_controls.add_theme_constant_override("separation", 4)
	seed_layout.add_child(seed_controls)
	var seed_spin := SpinBox.new()
	seed_spin.name = "BattleSeedSpin"
	seed_spin.unique_name_in_owner = true
	seed_spin.min_value = 0.0
	seed_spin.max_value = float(BATTLE_SEED_MAX)
	seed_spin.step = 1.0
	seed_spin.allow_greater = false
	seed_spin.allow_lesser = false
	seed_spin.update_on_text_changed = true
	seed_spin.custom_minimum_size = Vector2(126, 26)
	seed_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_spin.tooltip_text = "下场战斗生效。相同阵容和种子可复现结果。"
	seed_controls.add_child(seed_spin)
	var seed_random := Button.new()
	seed_random.name = "BattleSeedRandomButton"
	seed_random.unique_name_in_owner = true
	seed_random.text = "随机"
	seed_random.custom_minimum_size = Vector2(54, 26)
	seed_random.tooltip_text = "随机生成战斗种子"
	seed_controls.add_child(seed_random)

	var log_panel := BattleLogPanelScript.new()
	log_panel.name = "BattleLogPanel"
	log_panel.unique_name_in_owner = true
	log_panel.position = BATTLE_LOG_POSITION
	log_panel.size = BATTLE_LOG_SIZE
	log_panel.custom_minimum_size = BATTLE_LOG_SIZE
	log_panel.pivot_offset = Vector2.ZERO # 从顶栏下方向右下放大，避免越过画面顶部
	log_panel.z_as_relative = false
	log_panel.z_index = 3900 # 高于统计、装备和其悬停预览，低于4000层检视
	log_panel.visible = false
	log_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.025, 0.035, 0.043, 1.0) # 日志底板不透明，避免背后统计图案透入正文
	panel_style.border_color = Color(0.31, 0.55, 0.58, 0.9)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(4)
	panel_style.content_margin_left = 7.0
	panel_style.content_margin_top = 5.0
	panel_style.content_margin_right = 7.0
	panel_style.content_margin_bottom = 5.0
	log_panel.add_theme_stylebox_override("panel", panel_style)
	parent.add_child(log_panel)
	battle_log_button = _make_button("BattleLogButton", "", BATTLE_LOG_BUTTON_POSITION, BATTLE_LOG_BUTTON_SIZE, true)
	battle_log_button.icon = BATTLE_LOG_ICON
	battle_log_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	battle_log_button.expand_icon = false
	battle_log_button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		battle_log_button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	battle_log_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	battle_log_button.accessibility_name = "战斗日志"
	battle_log_button.toggle_mode = true
	battle_log_button.z_index = 200
	battle_log_button.visible = false
	battle_log_button.process_mode = Node.PROCESS_MODE_ALWAYS
	battle_log_button.tooltip_text = "战斗日志（悬停放大）"
	parent.add_child(battle_log_button)
	battle_log_button.toggled.connect(func(open: bool) -> void: battle_log_panel.visible = open)

	var log_layout := VBoxContainer.new()
	log_layout.add_theme_constant_override("separation", 3)
	log_panel.add_child(log_layout)
	var log_title := Label.new()
	log_title.name = "BattleLogTitle"
	log_title.unique_name_in_owner = true
	log_title.text = "战斗日志"
	log_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	log_title.add_theme_font_override("font", BATTLE_LOG_FONT)
	log_title.add_theme_font_size_override("font_size", 16)
	log_title.add_theme_color_override("font_color", Color("f5df9b"))
	log_layout.add_child(log_title)
	var log_text := RichTextLabel.new()
	log_text.name = "BattleLogText"
	log_text.unique_name_in_owner = true
	log_text.bbcode_enabled = true
	log_text.meta_underlined = true
	log_text.fit_content = false
	log_text.scroll_active = true
	log_text.scroll_following = true
	log_text.selection_enabled = true
	log_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_text.add_theme_font_override("normal_font", BATTLE_LOG_FONT)
	log_text.add_theme_font_size_override("normal_font_size", 14) # 日志正文使用14号精细黑体，避免放大7px点阵
	log_text.add_theme_color_override("default_color", Color("d9e5df"))
	log_layout.add_child(log_text)

	var effect_layer := Control.new()
	effect_layer.name = "BattleEffectLayer"
	effect_layer.unique_name_in_owner = true
	effect_layer.position = Vector2.ZERO
	effect_layer.size = Vector2(1280, 720)
	effect_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	effect_layer.z_index = EFFECT_LAYER_Z_INDEX
	parent.add_child(effect_layer)


func _assign_runtime_owner(node: Node) -> void:
	if node.owner == null:
		node.owner = self
	if node is BattlefieldRow:
		return
	for child: Node in node.get_children():
		_assign_runtime_owner(child)


func _build_board_section(parent: Control, section_name: String, top: float, enemy: bool) -> void:
	var section := Panel.new()
	section.name = section_name
	section.unique_name_in_owner = true
	section.position = Vector2(208, top)
	section.size = Vector2(864, WORLD_SECTION_HEIGHT)
	section.mouse_filter = Control.MOUSE_FILTER_IGNORE
	section.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	parent.add_child(section)
	var upper := BATTLEFIELD_ROW_SCENE.instantiate() as BattlefieldRow
	var upper_card_top_y := ENEMY_BACK_CARD_TOP_Y if enemy else PLAYER_FRONT_CARD_TOP_Y
	upper.name = "EnemyBackRow" if enemy else "FrontRow"
	upper.unique_name_in_owner = true
	upper.position = Vector2(
		16,
		upper_card_top_y - top - BATTLEFIELD_ROW_CONTENT_INSET_Y
	)
	upper.size = Vector2(832, 136)
	upper.custom_minimum_size = Vector2(832, 136)
	upper.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	(upper.get_node("RowLayout/RowTitleLabel") as Label).visible = false
	upper.row_title = "敌方后排" if enemy else "我方前排"
	section.add_child(upper)
	var lower := BATTLEFIELD_ROW_SCENE.instantiate() as BattlefieldRow
	var lower_card_top_y := ENEMY_FRONT_CARD_TOP_Y if enemy else PLAYER_BACK_CARD_TOP_Y
	lower.name = "EnemyFrontRow" if enemy else "BackRow"
	lower.unique_name_in_owner = true
	lower.position = Vector2(
		16,
		lower_card_top_y - top - BATTLEFIELD_ROW_CONTENT_INSET_Y
	)
	lower.size = Vector2(832, 136)
	lower.custom_minimum_size = Vector2(832, 136)
	lower.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	(lower.get_node("RowLayout/RowTitleLabel") as Label).visible = false
	lower.row_title = "敌方前排" if enemy else "我方后排"
	section.add_child(lower)
	if not enemy:
		var player_avatar := TextureButton.new()
		player_avatar.name = "PlayerAvatarButton"
		player_avatar.unique_name_in_owner = true
		player_avatar.texture_normal = _make_player_avatar_frame_texture(0)
		# 原图集仍供教学轮廓和对话头像使用，桌上只显示立体棋子。
		player_avatar.self_modulate.a = 0.0
		player_avatar.ignore_texture_size = true
		player_avatar.stretch_mode = TextureButton.STRETCH_SCALE
		player_avatar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		player_avatar.tooltip_text = "战场 / 收藏（Tab）\n拖卡至屏幕底边停留 %s 秒可切到下半屏" % DRAG_VIEW_HOLD_SECONDS
		player_avatar.z_index = 100
		section.add_child(player_avatar)
		player_avatar.position = PLAYER_AVATAR_POSITION
		player_avatar.size = PLAYER_AVATAR_FRAME_SIZE
		_hero_piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hero_piece.elevation = 0.17 # 木桌表面
		_hero_piece.position = Vector2(86, 90) # 放大后的底座在战场底边内，转身时让出资源格
		player_avatar.add_child(_hero_piece)
		var phase := _make_label("准备阶段", Vector2(742, 76), Vector2(116, 24))
		phase.name = "PhaseLabel"
		phase.unique_name_in_owner = true
		phase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		phase.visible = false
		section.add_child(phase)
		var drag_button := _make_button("DragModeButton", "拖拽：优先随从", Vector2(704, 108), Vector2(150, 34), true)
		drag_button.toggle_mode = true
		drag_button.button_pressed = true
		drag_button.visible = false
		section.add_child(drag_button)
		var start_button := BATTLE_START_BUTTON_SCRIPT.new() as Button
		start_button.name = "StartBattleButton"
		start_button.unique_name_in_owner = true
		start_button.text = "开始战斗"
		start_button.position = START_BATTLE_BUTTON_WORLD_POSITION - section.position
		start_button.size = START_BATTLE_BUTTON_SIZE
		start_button.add_theme_font_size_override("font_size", 10) # 开战文字适配83像素宽按钮
		start_button.tooltip_text = "锁定阵容，开始自动战斗"
		start_button.z_index = 200
		section.add_child(start_button)


func _build_battle_result_panel() -> void:
	# 结算与战场共用已提交的数据，切换只改变可见性。
	var panel := Panel.new()
	panel.name = "BattleResultPanel"
	panel.unique_name_in_owner = true
	panel.position = BATTLE_RESULT_PANEL_POSITION
	panel.size = BATTLE_RESULT_PANEL_SIZE
	panel.z_index = 4000
	panel.visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.047, 0.055, 0.96)
	style.border_color = Color(0.82, 0.68, 0.31, 1.0)
	style.set_border_width_all(3)
	style.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var title := _make_label("战斗结算", Vector2(10, 5), Vector2(340, 30))
	title.name = "BattleResultLabel"
	title.unique_name_in_owner = true
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	panel.add_child(title)
	var placeholder := RichTextLabel.new()
	placeholder.name = "BattleResultPlaceholder"
	placeholder.unique_name_in_owner = true
	placeholder.position = Vector2(10, 36)
	placeholder.size = Vector2(340, 230)
	placeholder.text = "卡面：本局统计\n永久成长：无\n本场奖励：无"
	placeholder.fit_content = false
	placeholder.scroll_active = true
	placeholder.add_theme_font_override("normal_font", BATTLE_LOG_FONT)
	placeholder.add_theme_font_size_override("normal_font_size", 14) # 中央结算摘要字号
	placeholder.add_theme_color_override("default_color", Color("e8eee5"))
	panel.add_child(placeholder)
	var export_button := _make_button(
		"ExportBattleDataButton",
		"导出战斗数据",
		Vector2(10, 274),
		Vector2(340, 27),
		true
	)
	panel.add_child(export_button)
	var export_status := _make_label("", Vector2(10, 304), Vector2(340, 24))
	export_status.name = "BattleExportStatusLabel"
	export_status.unique_name_in_owner = true
	export_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	export_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	export_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	export_status.add_theme_font_size_override("font_size", 9)
	panel.add_child(export_status)
	var restart := _make_button(
		"RestartBattleButton",
		"重新开始",
		Vector2(120, 394),
		Vector2(120, 27),
		true
	)
	panel.add_child(restart)
	var continue_button := _make_button("ContinueNextLevelButton", "继续下一关", Vector2(120, 394), Vector2(120, 27), true)
	continue_button.visible = false
	panel.add_child(continue_button)
	_other_battle_statistics_button = _make_button("OtherBattleStatisticsButton", "其他单位战斗数据", Vector2(80, 332), Vector2(200, 27), false)
	_other_battle_statistics_button.visible = false
	_other_battle_statistics_button.pressed.connect(_show_other_battle_statistics)
	panel.add_child(_other_battle_statistics_button)
	var view_button := _make_button("ViewResultBattlefieldButton", "查看战场", Vector2(120, 363), Vector2(120, 27), true)
	view_button.pressed.connect(_set_result_battlefield_visible.bind(true))
	panel.add_child(view_button)
	_assign_runtime_owner(panel)


func _build_battle_diagnostic_file_dialog() -> void:
	if is_instance_valid(battle_diagnostic_file_dialog):
		return
	battle_diagnostic_file_dialog = FileDialog.new()
	battle_diagnostic_file_dialog.name = "BattleDiagnosticSaveDialog"
	battle_diagnostic_file_dialog.title = "导出战斗数据"
	battle_diagnostic_file_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	battle_diagnostic_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	battle_diagnostic_file_dialog.filters = PackedStringArray(["*.json ; JSON 战斗数据"])
	battle_diagnostic_file_dialog.overwrite_warning_enabled = true
	battle_diagnostic_file_dialog.file_selected.connect(_save_battle_diagnostic_file)
	add_child(battle_diagnostic_file_dialog)
	var documents_path := OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	if not DirAccess.dir_exists_absolute(documents_path):
		documents_path = OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP)
	if DirAccess.dir_exists_absolute(documents_path):
		battle_diagnostic_file_dialog.current_dir = documents_path


func _on_export_battle_data_button_pressed() -> void:
	if (
		_battle_diagnostic_recorder == null
		or not _battle_diagnostic_recorder.is_complete
		or not is_instance_valid(battle_diagnostic_file_dialog)
	):
		_refresh_battle_diagnostic_export_button()
		return
	battle_diagnostic_file_dialog.current_file = _default_battle_diagnostic_filename()
	battle_diagnostic_file_dialog.popup_centered_ratio(0.72)


func _default_battle_diagnostic_filename() -> String:
	var project_version := String(ProjectSettings.get_setting("application/config/version", "unknown"))
	if project_version.is_empty():
		project_version = "unknown"
	project_version = project_version.replace("/", "_").replace("\\", "_").replace(" ", "_")
	var date_part := Time.get_datetime_string_from_system(false)
	date_part = date_part.replace("-", "").replace(":", "").replace("T", "_")
	return "project-card-battle-%s-godot%s.json" % [date_part, project_version]


func _save_battle_diagnostic_file(path: String) -> void:
	if _battle_diagnostic_recorder == null or not _battle_diagnostic_recorder.is_complete:
		_show_battle_diagnostic_message("没有可导出的完整战斗记录。")
		return
	var result := BattleDiagnosticSerializerScript.save_to_path(
		_battle_diagnostic_recorder.get_record_copy(),
		path
	)
	if not bool(result.get("success", false)):
		var failure_path := String(result.get("path", path))
		var failure_reason := String(result.get("reason", "unknown"))
		battle_export_status_label.text = "导出失败：%s" % failure_reason
		battle_export_status_label.tooltip_text = failure_path
		_show_battle_diagnostic_message(
			"写入战斗数据失败。\n路径：%s\n错误：%s" % [failure_path, result.get("error", "未知错误")]
		)
		return
	var saved_path := String(result.get("path", path))
	battle_export_status_label.text = "已保存：%s" % saved_path.get_file()
	battle_export_status_label.tooltip_text = saved_path
	play_area_label.text = "战斗数据已导出到：%s" % saved_path


func _show_battle_diagnostic_message(message: String) -> void:
	if not is_instance_valid(battle_diagnostic_message_dialog):
		battle_diagnostic_message_dialog = AcceptDialog.new()
		battle_diagnostic_message_dialog.name = "BattleDiagnosticMessageDialog"
		battle_diagnostic_message_dialog.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(battle_diagnostic_message_dialog)
	battle_diagnostic_message_dialog.dialog_text = message
	battle_diagnostic_message_dialog.popup_centered()


func _refresh_battle_diagnostic_export_button() -> void:
	if not is_instance_valid(export_battle_data_button):
		return
	export_battle_data_button.disabled = (
		_battle_diagnostic_recorder == null
		or not _battle_diagnostic_recorder.is_complete
	)


func _capture_run_diagnostic_state() -> Dictionary:
	var cards: Dictionary = {}
	var encoded := run_save_service._encode_collection_state(owned_card_collection.capture_state())
	for card: Dictionary in encoded.get("cards", []):
		cards[String(card.instance_id)] = card
	var row_visuals: Dictionary = {}
	for pair: Array in [[front_row, "player_front"], [back_row, "player_back"], [enemy_front_row, "enemy_front"], [enemy_back_row, "enemy_back"]]:
		var visuals: Array[Dictionary] = []
		for slot: BoardSlot in pair[0].get_squads():
			var card_visuals: Array[Dictionary] = []
			for view: CardView in slot.get_card_views():
				card_visuals.append({"card_id": String(view.card_data.id) if view.card_data != null else "", "instance_id": String(view.get_owned_card().instance_id) if view.get_owned_card() != null else "", "visible": view.is_visible_in_tree(), "alpha": view.modulate.a})
			visuals.append({"visible": slot.is_visible_in_tree(), "alpha": slot.modulate.a, "dissolving": slot.is_death_dissolving(), "cards": card_visuals})
		row_visuals[pair[1]] = visuals
	return {
		"cards": cards, "rows": run_save_service._encode_rows(_current_rows_for_save()),
		"row_visuals": row_visuals, "resources": resource_board_state.capture_state(),
		"maze": maze_controller.capture_state() if maze_controller != null else {},
		"context": {"phase": int(current_phase), "view": int(current_world_view), "gold": run_reward_state.gold, "scrapers": scraper_count, "prepared_spells": prepared_spell_instance_ids.duplicate(), "committed_battles": settlement_journal.capture_state(), "shop_open": ordinary_shop_open, "filters": {"rarity": active_rarity_filters.duplicate(), "type": active_card_type_filters.duplicate(), "action": active_action_filters.duplicate(), "element": active_element_filters.duplicate(), "search": search_query}},
	}


func _record_run_diagnostic(kind: String, detail: Dictionary = {}, force: bool = false) -> void:
	if _run_diagnostics == null: return
	_run_diagnostics.observe(kind, _capture_run_diagnostic_state(), detail, force)


func _queue_run_diagnostic() -> void:
	if _run_diagnostics == null or _run_diagnostic_pending: return
	_run_diagnostic_pending = true
	_flush_run_diagnostic.call_deferred()


func _flush_run_diagnostic() -> void:
	_run_diagnostic_pending = false
	_record_run_diagnostic("state_changed")


func _on_export_run_diagnostics() -> void:
	if _run_diagnostics == null: return
	if not is_instance_valid(_run_diagnostic_dialog):
		_run_diagnostic_dialog = FileDialog.new()
		_run_diagnostic_dialog.name = "RunDiagnosticSaveDialog"
		_run_diagnostic_dialog.process_mode = Node.PROCESS_MODE_ALWAYS
		_run_diagnostic_dialog.title = "导出诊断日志"
		_run_diagnostic_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
		_run_diagnostic_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_run_diagnostic_dialog.filters = PackedStringArray(["*.json ; JSON 诊断日志"])
		_run_diagnostic_dialog.overwrite_warning_enabled = true
		_run_diagnostic_dialog.file_selected.connect(_save_run_diagnostic_file)
		add_child(_run_diagnostic_dialog)
		var documents := OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
		if DirAccess.dir_exists_absolute(documents): _run_diagnostic_dialog.current_dir = documents
	_run_diagnostic_dialog.current_file = "project-card-diagnostics-%s-v%s.json" % [Time.get_datetime_string_from_system().replace(":", "-"), ProjectSettings.get_setting("application/config/version")]
	_run_diagnostic_dialog.popup_centered_ratio(0.72)


func _save_run_diagnostic_file(path: String) -> void:
	var output := path if path.to_lower().ends_with(".json") else path + ".json"
	# 诊断导出只读取状态；不调用本局保存，避免结束正在进行的刮符文或覆盖故障存档。
	if ProjectSettings.globalize_path(output) in [ProjectSettings.globalize_path(run_save_path), ProjectSettings.globalize_path(run_save_path + ".bak"), ProjectSettings.globalize_path(_run_diagnostics.journal_path), ProjectSettings.globalize_path(_run_diagnostics.journal_path + ".previous"), ProjectSettings.globalize_path(_run_diagnostics.journal_path + ".battle.json")]:
		_show_battle_diagnostic_message("请选择其他文件名，诊断日志不能覆盖本局存档。")
		return
	_record_run_diagnostic("diagnostic_export", {}, true)
	var document: Dictionary = _run_diagnostics.build_document(_capture_run_diagnostic_state(), run_save_path)
	var error: Error = _run_diagnostics.save_export(output, document)
	_show_battle_diagnostic_message("诊断日志已导出：\n%s" % output if error == OK else "诊断日志导出失败：%s" % error_string(error))


func _build_collection_section(parent: Control) -> void:
	var section := Panel.new()
	section.name = "CollectionSection"
	section.unique_name_in_owner = true
	section.position = Vector2(0, COLLECTION_WORLD_TOP)
	section.size = Vector2(1280, WORLD_SECTION_HEIGHT)
	section.mouse_filter = Control.MOUSE_FILTER_IGNORE
	section.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	parent.add_child(section)
	var filter := Control.new()
	filter.name = "CollectionFilterLayer"
	filter.position = Vector2.ZERO
	filter.size = Vector2(1280, 360)
	filter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	filter.z_index = BOOKMARK_REST_Z # 搜索和筛选像收回的书签一样压在纸页下方
	section.add_child(filter)
	var search_art := NinePatchRect.new()
	search_art.name = "SearchFilterArt"
	search_art.texture = _make_atlas_texture(COLLECTION_FILTER_ICONS_TEXTURE, SEARCH_FILTER_ART_REGION)
	search_art.position = SEARCH_FILTER_POSITION
	search_art.size = SEARCH_FILTER_SIZE
	search_art.patch_margin_left = 17 # 保留左侧放大镜和边框的原生像素
	search_art.patch_margin_right = 16 # 保留右侧关闭图标与边框的原生像素
	search_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	search_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	search_art.unique_name_in_owner = true
	filter.add_child(search_art)
	var edit := LineEdit.new()
	edit.name = "SearchEdit"
	edit.unique_name_in_owner = true
	edit.position = SEARCH_FILTER_POSITION + SEARCH_TEXT_HOTSPOT_REGION.position
	edit.size = SEARCH_TEXT_HOTSPOT_REGION.size
	edit.placeholder_text = "搜索"
	var search_font := preload("res://assets/fonts/chill_7.ttf").duplicate() as FontFile
	search_font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	search_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	search_font.oversampling = 1.0
	edit.add_theme_font_override("font", search_font)
	edit.add_theme_font_size_override("font_size", 8)
	edit.add_theme_constant_override("outline_size", 0)
	for style_name: StringName in [&"normal", &"focus", &"read_only"]:
		edit.add_theme_stylebox_override(style_name, StyleBoxEmpty.new())
	filter.add_child(edit)
	edit.size = SEARCH_TEXT_HOTSPOT_REGION.size
	var search := _make_button(
		"SearchButton",
		"",
		SEARCH_FILTER_POSITION + SEARCH_ICON_HOTSPOT_REGION.position,
		SEARCH_ICON_HOTSPOT_REGION.size,
		true
	)
	search.flat = true
	search.tooltip_text = "搜索收藏"
	filter.add_child(search)
	var clear := _make_button(
		"ClearSearchButton",
		"X",
		SEARCH_FILTER_POSITION + SEARCH_CLEAR_HOTSPOT_REGION.position,
		SEARCH_CLEAR_HOTSPOT_REGION.size,
		true
	)
	clear.flat = true
	clear.visible = false
	clear.add_theme_font_override("font", search_font)
	clear.add_theme_font_size_override("font_size", 8)
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		clear.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	filter.add_child(clear)
	clear.size = SEARCH_CLEAR_HOTSPOT_REGION.size
	var rarities := Control.new()
	rarities.name = "RarityButtons"
	rarities.unique_name_in_owner = true
	rarities.position = RARITY_FILTER_POSITION
	rarities.size = RARITY_FILTER_TEXTURE.get_size()
	rarities.mouse_filter = Control.MOUSE_FILTER_IGNORE
	filter.add_child(rarities)
	var elements := Control.new()
	elements.name = "ElementButtons"
	elements.unique_name_in_owner = true
	elements.position = ELEMENT_FILTER_POSITION
	elements.size = ELEMENT_FILTER_TEXTURE.get_size()
	elements.mouse_filter = Control.MOUSE_FILTER_IGNORE
	filter.add_child(elements)
	# 反馈沿收藏书上方的横梁排版，避开四种指示物托盘和中间的开合扣。
	var feedback := _make_label("收藏准备就绪", Vector2(216, -37), Vector2(366, 26))
	feedback.name = "FeedbackLabel"
	feedback.unique_name_in_owner = true
	feedback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	feedback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	feedback.grow_vertical = Control.GROW_DIRECTION_BEGIN
	feedback.add_theme_font_size_override("font_size", 12)
	feedback.add_theme_color_override("font_color", Color("f7e6bf"))
	feedback.add_theme_constant_override("outline_size", 3)
	feedback.add_theme_color_override("font_outline_color", Color("211a14"))
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	section.add_child(feedback)
	var book := Panel.new()
	book.name = "BookPanel"
	book.unique_name_in_owner = true
	book.position = Vector2(203, 0) # 原稿书皮(223,750)扣除X适配及板块整体上移3像素
	book.size = COLLECTION_BOOK_BASE_TEXTURE.get_size()
	book.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	book.gui_input.connect(_on_book_gui_input)
	book.set_drag_forwarding(Callable(), _can_drop_data, _drop_data)
	section.add_child(book)
	rarities.reparent(book)
	rarities.position = RARITY_FILTER_POSITION - book.position
	rarities.z_index = -48 # 与其他书页标签一样，藏在纸叠和上层书页后面
	# 检视上方的独立教程书仍按原稿取背景，桌面书的皮封和纸叠由实体模型接替。
	var cover_art := _add_texture_layer(
		book,
		"BookBaseArt",
		COLLECTION_BOOK_BASE_TEXTURE,
		Vector2.ZERO,
		COLLECTION_BOOK_BASE_TEXTURE.get_size(),
		-50
	)
	var page_stack := _add_texture_layer(book, "PageStackArt", COLLECTION_PAGE_STACK_TEXTURE,
		COLLECTION_PAGE_STACK_POSITION, COLLECTION_PAGE_STACK_TEXTURE.get_size(), -47)
	cover_art.hide()
	page_stack.hide()
	page_stack.unique_name_in_owner = true
	var tabs := Control.new()
	tabs.name = "ActionFilterTabs"
	tabs.unique_name_in_owner = true
	tabs.position = ACTION_TABS_POSITION
	tabs.size = Vector2(202, 74)
	tabs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tabs.z_index = -48
	book.add_child(tabs)
	var type_tabs := Control.new()
	type_tabs.name = "CardTypeFilterTabs"
	type_tabs.unique_name_in_owner = true
	type_tabs.position = CARD_TYPE_TABS_POSITION
	type_tabs.size = CARD_TYPE_TABS_TEXTURE.get_size()
	type_tabs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	type_tabs.z_index = -48
	book.add_child(type_tabs)
	var bookmark := TextureButton.new()
	bookmark.name = "RecentBookmarkButton"
	bookmark.unique_name_in_owner = true
	bookmark.texture_normal = RECENT_CARDS_BOOKMARK_TEXTURE
	bookmark.position = book.position + RECENT_BOOKMARK_POSITION
	bookmark.size = RECENT_CARDS_BOOKMARK_TEXTURE.get_size()
	menu_bookmark_button = TextureButton.new()
	menu_bookmark_button.name = "CollectionMenuBookmark"
	menu_bookmark_button.texture_normal = MENU_BOOKMARK_TEXTURE
	menu_bookmark_button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	menu_bookmark_button.position = _menu_bookmark_position(book)
	menu_bookmark_button.tooltip_text = "打开本局菜单"
	menu_bookmark_button.z_index = BOOKMARK_REST_Z
	menu_bookmark_button.pressed.connect(_toggle_collection_menu)
	section.add_child(menu_bookmark_button)
	bookmark.ignore_texture_size = true
	bookmark.stretch_mode = TextureButton.STRETCH_SCALE
	bookmark.tooltip_text = "查看从战场收回的卡，再点一次返回全部收藏"
	bookmark.pivot_offset = bookmark.size * 0.5
	bookmark.z_index = BOOKMARK_REST_Z
	section.add_child(bookmark)
	bookmark.position = book.position + RECENT_BOOKMARK_POSITION
	bookmark.size = RECENT_CARDS_BOOKMARK_TEXTURE.get_size()
	var regular_pages := Control.new()
	regular_pages.name = "RegularPagesArt"
	regular_pages.unique_name_in_owner = true
	regular_pages.size = book.size
	regular_pages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	regular_pages.z_index = -47
	book.add_child(regular_pages)
	var regular_left := _add_texture_layer(
		regular_pages,
		"RegularLeftPageArt",
		COLLECTION_LEFT_PAGE_FRONT_TEXTURE,
		COLLECTION_LEFT_PAGE_POSITION,
		COLLECTION_PAGE_SIZE,
		0
	)
	regular_left.unique_name_in_owner = true
	var regular_right := _add_texture_layer(
		regular_pages,
		"RegularRightPageArt",
		COLLECTION_RIGHT_PAGE_FRONT_TEXTURE,
		COLLECTION_RIGHT_PAGE_POSITION,
		COLLECTION_PAGE_SIZE,
		0
	)
	regular_right.unique_name_in_owner = true
	var recent_left := _add_texture_layer(
		book,
		"RecentLeftPageArt",
		RECENT_CARDS_LEFT_PAGE_TEXTURE,
		COLLECTION_LEFT_PAGE_POSITION,
		COLLECTION_PAGE_SIZE,
		-47
	)
	recent_left.unique_name_in_owner = true
	recent_left.visible = false
	var recent_right := _add_texture_layer(
		book,
		"RecentRightPageArt",
		RECENT_CARDS_RIGHT_PAGE_TEXTURE,
		COLLECTION_RIGHT_PAGE_POSITION,
		COLLECTION_PAGE_SIZE,
		-47
	)
	recent_right.unique_name_in_owner = true
	recent_right.visible = false
	var left_number := _make_label("1", LEFT_PAGE_NUMBER_POSITION, PAGE_NUMBER_SIZE)
	left_number.name = "LeftPageNumberLabel"
	left_number.unique_name_in_owner = true
	left_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_apply_page_number_font(left_number)
	left_number.z_index = 25
	book.add_child(left_number)
	var right_number := _make_label("2", RIGHT_PAGE_NUMBER_POSITION, PAGE_NUMBER_SIZE)
	right_number.name = "RightPageNumberLabel"
	right_number.unique_name_in_owner = true
	right_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_apply_page_number_font(right_number)
	right_number.z_index = 25
	book.add_child(right_number)
	var left_edge := _make_button("LeftEdgeButton", "", Vector2(0, 23), Vector2(48, 316), true)
	left_edge.flat = true
	left_edge.tooltip_text = "上一页"
	left_edge.z_index = 30
	book.add_child(left_edge)
	var right_edge := _make_button("RightEdgeButton", "", Vector2(826, 23), Vector2(48, 316), true)
	right_edge.flat = true
	right_edge.tooltip_text = "下一页"
	right_edge.z_index = 30
	book.add_child(right_edge)
	var viewport := Control.new()
	viewport.name = "CollectionViewport"
	viewport.unique_name_in_owner = true
	viewport.position = COLLECTION_VIEWPORT_POSITION
	viewport.size = Vector2(822, 306)
	# 卡牌左上角图标和悬停抽出会越过卡位区域；收藏视口只负责定位，不负责裁切。
	viewport.clip_contents = false
	viewport.mouse_filter = Control.MOUSE_FILTER_IGNORE
	book.add_child(viewport)
	var card_row := Control.new()
	card_row.name = "CollectionCardRow"
	card_row.unique_name_in_owner = true
	card_row.size = viewport.size
	card_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewport.add_child(card_row)
	_adjacent_pages = CollectionPageBuffer.new(self)
	viewport.add_child(_adjacent_pages)
	var drop_zone := Control.new()
	drop_zone.name = "CollectionDropZone"
	drop_zone.unique_name_in_owner = true
	drop_zone.position = viewport.position
	drop_zone.size = viewport.size
	drop_zone.z_index = 20
	drop_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drop_zone.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_ENABLED # 自动下移时已携带的卡仍可按原位置放回
	drop_zone.set_script(COLLECTION_DROP_ZONE_SCRIPT)
	book.add_child(drop_zone)
	_collection_book = RunCollectionBook.new()
	_collection_book.z_index = regular_pages.z_index
	book.add_child(_collection_book)
	_collection_book.bind_table(book, regular_left.get_rect(), page_stack.size, viewport,
		[regular_pages, recent_left, recent_right, tabs, type_tabs, rarities, left_number, right_number],
		[filter, bookmark, menu_bookmark_button])
	var badge: Variant = EmblemLibraryViewScript.new()
	badge.name = "BadgePanel"
	badge.unique_name_in_owner = true
	badge.position = TOOLBOX_POSITION
	badge.size = EmblemLibraryViewScript.BOARD_SIZE
	badge.rotation_degrees = PAPER_TUCK_DEGREES
	var sticker_definitions := EmblemLibraryData.get_definitions()
	for wound_definition: Dictionary in EmblemLibraryData.get_wound_definitions():
		wound_definition["status_kind"] = "wound"
		sticker_definitions.append(wound_definition)
	badge.set_definitions(sticker_definitions)
	_emblem_library_parent = _collection_book.right_page_insert(regular_right.get_rect())
	_emblem_library_parent.add_child(badge)
	emblem_library = badge
	emblem_library.click_carry_requested.connect(_on_click_carry_requested)
	emblem_library.scraper_action_mode_requested.connect(_toggle_rune_scraper_mode)
	emblem_library.inventory_changed.connect(_on_sticker_inventory_changed)
	emblem_library.expand_requested.connect(_on_paper_requested)
	if not is_instance_valid(lineup_workspace): _emblem_recipe_discovery.load_discoveries()
	# 筛选保留原有点击顺序，绘制时按 z_index 压在纸页下方。
	section.move_child(filter, section.get_child_count() - 1)


func _make_button(node_name: String, text_value: String, pos: Vector2, node_size: Vector2, unique: bool) -> Button:
	var button := Button.new()
	button.name = node_name
	button.unique_name_in_owner = unique
	button.text = text_value
	button.position = pos
	button.size = node_size
	return button


func _make_label(text_value: String, pos: Vector2, node_size: Vector2) -> Label:
	var label := Label.new()
	label.text = text_value
	label.position = pos
	label.size = node_size
	return label


# --- 场景初始化、阶段与全局状态 ---
func _ready() -> void:
	add_to_group(&"card_interaction_hosts")
	theme = theme.duplicate() if theme != null else Theme.new()
	theme.default_font = BATTLE_LOG_FONT
	theme.default_font_size = 14 # 普通界面与按钮的基础字号
	_battle_performance_trace_enabled = (
		"--trace-battle-performance" in OS.get_cmdline_user_args()
		or OS.get_environment("PROJECT_CARD_TRACE_BATTLE_PERFORMANCE") == "1"
	)
	set_process(false)
	ordinary_shop_service = OrdinaryShopServiceScript.new()
	ordinary_shop_service.initialize(Time.get_ticks_usec())
	if not has_node("WorldContent"):
		_build_scene_structure()
	if frame_budgeted_startup:
		await get_tree().process_frame
	battle_audio_service = BattleAudioServiceScript.new()
	battle_audio_service.name = "BattleAudioService"
	add_child(battle_audio_service)
	_bind_scene_nodes()
	_hero_speech = HeroSpeech.new()
	add_child(_hero_speech)
	_build_gameplay_teaching_toast()
	_initialize_owned_card_collection()
	if not ordinary_shop_service.config.is_empty():
		scraper_count = int((ordinary_shop_service.config.get("scraper", {}) as Dictionary).get("starting_count", 0))
		if is_instance_valid(emblem_library):
			emblem_library.set_scraper_count(scraper_count)
	_initialize_resource_level_if_needed()
	_refresh_resource_preparation_trays()
	_build_formula_popup()
	if not _battlefield_has_active_rune_effects():
		CardView.reset_active_rune_flow()
	drag_mode_button.toggled.connect(_on_drag_mode_toggled)
	player_avatar_button.pressed.connect(_on_player_avatar_button_pressed)
	player_avatar_button.gui_input.connect(_on_hero_avatar_gui_input)
	search_edit.text_changed.connect(_on_search_text_changed)
	search_edit.text_submitted.connect(func(_text: String) -> void: apply_search())
	search_button.pressed.connect(apply_search)
	clear_search_button.pressed.connect(clear_search)
	left_edge_button.pressed.connect(func() -> void: turn_collection_page(current_collection_page - 1, &"edge"))
	right_edge_button.pressed.connect(func() -> void: turn_collection_page(current_collection_page + 1, &"edge"))
	recent_bookmark_button.pressed.connect(toggle_recent_bookmark)
	start_battle_button.pressed.connect(_on_start_battle_button_pressed)
	export_battle_data_button.pressed.connect(_on_export_battle_data_button_pressed)
	restart_battle_button.pressed.connect(_on_restart_battle_button_pressed)
	continue_next_level_button.pressed.connect(_on_continue_next_level_pressed)
	battle_seed_random_button.pressed.connect(_use_new_battle_seed)
	_use_new_battle_seed()
	battle_controller = BattleController.new() as BattleController
	battle_controller.name = "BattleController"
	battle_controller.use_projectile_timing = true
	battle_controller.performance_trace_enabled = _battle_performance_trace_enabled
	add_child(battle_controller)
	battle_controller.battle_initialized.connect(_on_battle_initialized)
	battle_controller.fatigue_storm_started.connect(_on_fatigue_storm_started)
	battle_controller.states_changed.connect(_queue_battle_display_refresh)
	battle_controller.states_changed.connect(_track_task_battle_progress)
	battle_controller.formation_changed.connect(_sync_battle_formation_positions)
	battle_controller.projectile_launched.connect(_on_battle_projectile_launched)
	battle_controller.action_resolved.connect(_on_battle_action_resolved)
	battle_controller.effect_resolved.connect(_on_battle_effect_resolved)
	battle_controller.damage_applied.connect(_on_battle_damage_applied)
	battle_controller.special_effect_resolved.connect(_on_battle_special_effect_resolved)
	_keyword_fx.bind(battle_controller, battle_effect_layer, _battle_state_slots)
	battle_controller.direct_damage_resolved.connect(_on_battle_direct_damage_resolved)
	battle_controller.squad_defeated.connect(_request_battle_squad_departure)
	battle_controller.repair_interrupted.connect(_request_battle_squad_departure)
	battle_controller.wound_gained.connect(_on_battle_wound_gained)
	battle_controller.squad_revived.connect(_cancel_battle_squad_departure)
	battle_controller.squad_summoned.connect(_cancel_battle_squad_departure)
	battle_controller.battle_finished.connect(_on_battle_finished)
	battle_controller.spell_cast_started.connect(_on_spell_cast_started)
	battle_controller.spell_cast_finished.connect(_on_spell_cast_finished)
	battle_controller.spell_released.connect(_on_spell_released)
	_build_battle_diagnostic_file_dialog()
	_apply_battle_speed()
	_build_filter_buttons()
	collection_drop_zone.connect("card_dropped", _on_collection_card_dropped)
	_connect_board_rows()
	if frame_budgeted_startup:
		await get_tree().process_frame
	if not short_maze_enabled and not is_instance_valid(lineup_workspace):
		_build_collection_cards()
		_select_first_collection_card()
		_build_enemy_test_squads()
	world_content.position = -COLLECTION_VIEW_ORIGIN
	current_world_view = WorldView.COLLECTION
	_update_phase_label()
	_on_drag_mode_toggled(drag_mode_button.button_pressed)
	celestial_indicators = CelestialIndicatorController.new()
	add_child(celestial_indicators)
	celestial_indicators.initialize(self)
	battle_controller.indicator_transferred.connect(celestial_indicators.animate_star_transfer)
	_refresh_spell_preparation_tray()
	if not is_instance_valid(lineup_workspace):
		_run_diagnostics = RUN_DIAGNOSTIC_SCRIPT.new()
		_run_diagnostics.initialize(run_save_path + ".diagnostics.jsonl")
	_record_run_diagnostic("session_start", {}, true)
	if frame_budgeted_startup:
		await get_tree().process_frame
	if short_maze_enabled:
		# 每个新建的局内世界从合上的书开始。同一世界内的存档恢复不重置书封。
		_collection_book.set_openness(0.0)
		maze_controller = ShortMazeScript.new()
		maze_controller.card_quest_rewarded.connect(_show_card_quest_reward)
		add_child(maze_controller)
		if maze_controller.initialize(self) and initialize_maze_run_on_ready:
			maze_controller.new_run(maze_seed)
	_record_run_diagnostic("startup_ready", {}, true)
	startup_complete = true
	set_process(true)
	_refresh_preparation_effect_preview.call_deferred()
	if not frame_budgeted_startup:
		_capture_startup_runtime_snapshot.call_deferred()
	startup_completed.emit()


func _capture_startup_runtime_snapshot() -> void:
	# 同帧返回大厅时，延迟的启动快照可能晚于场景退出。
	if not is_inside_tree() or not _startup_runtime_snapshot.is_empty():
		return
	var display_shell := get_tree().get_first_node_in_group(&"game_display_shell")
	var display_mode: Variant = display_shell.get("current_display_mode") if is_instance_valid(display_shell) else null
	_startup_runtime_snapshot = {
		"collection": owned_card_collection.capture_state(),
		"resource_board_state": resource_board_state.capture_state(),
		"rows": {
			&"player_front": _duplicate_row_squads(front_row),
			&"player_back": _duplicate_row_squads(back_row),
			&"enemy_front": _duplicate_row_squads(enemy_front_row),
			&"enemy_back": _duplicate_row_squads(enemy_back_row),
		},
		"prepared_spell_instance_ids": prepared_spell_instance_ids.duplicate(),
		"sticker_inventory": emblem_library.get_inventory_state().duplicate(true),
		"next_developer_emblem_instance": _next_developer_emblem_instance,
		"scraper_count": scraper_count,
		"ordinary_shop_state": ordinary_shop_service.capture_state() if ordinary_shop_service != null else {},
		"indicator_inventory": celestial_indicators.capture_state(),
		"reward_state": run_reward_state.capture_state(),
		"settlement_journal": settlement_journal.capture_state(),
		"battle_snapshot": _battle_snapshot,
		"battle_seed": clampi(roundi(battle_seed_spin.value), 0, BATTLE_SEED_MAX),
		"battle_speed_index": battle_speed_index,
		"volume_percent": battle_volume_slider.value,
		"next_battle_instance_sequence": _next_battle_instance_sequence,
		"resume_battle_instance_id": _resume_battle_instance_id,
		"phase": current_phase,
		"world_view": current_world_view,
		"collection_page": current_collection_page,
		"bookmark_active": collection_bookmark_active,
		"regular_collection_page": _regular_collection_page_before_bookmark,
		"recent_cards": recently_returned_cards.duplicate(),
		"recent_owned_cards": recently_returned_owned_cards.duplicate(),
		"rarity_filters": active_rarity_filters.duplicate(),
		"element_filters": active_element_filters.duplicate(),
		"action_filters": active_action_filters.duplicate(),
		"card_type_filters": active_card_type_filters.duplicate(),
		"search_query": search_query,
		"selected_card": selected_card,
		"toolbox_scroll": emblem_library.get_scroll_position(),
		"show_battle_target_priority": _show_battle_target_priority,
		"spell_preparation_capacity": spell_preparation_capacity,
		"manual_pause_requested": _manual_pause_requested,
		"special_spell_pause_requested": _special_spell_pause_requested,
		"tree_paused": get_tree().paused,
		"battle_effect_layer_visible": battle_effect_layer.visible,
		"chaos_reroll_day_token": _last_chaos_reroll_day_token,
		"display_mode": display_mode,
		"short_maze": maze_controller.capture_state() if maze_controller != null else {},
	}
	if is_instance_valid(_escape_pause_menu):
		_escape_pause_menu.set_restore_available(true)


func _restore_startup_runtime_snapshot() -> bool:
	if _startup_runtime_snapshot.is_empty():
		return false
	var snapshot := _startup_runtime_snapshot
	_hero_speech.dismiss(true)
	if maze_controller != null and not maze_controller.validate_state(snapshot.get("short_maze", {})):
		return false
	if not emblem_library.can_restore_inventory_state(snapshot["sticker_inventory"] as Array):
		return false
	var snapshot_shop: Dictionary = snapshot.get("ordinary_shop_state", {}) as Dictionary
	if ordinary_shop_service != null and not ordinary_shop_service.validate_saved_state(snapshot_shop):
		return false
	_close_shop_card_services()
	_return_service_cards()
	if is_instance_valid(_shop_open_tween): _shop_open_tween.kill()
	ordinary_shop_open = false
	ordinary_shop_panel.visible = false
	_shop_motion_root.position = Vector2.ZERO
	_cancel_click_carry()
	if get_viewport().gui_is_dragging():
		get_viewport().gui_cancel_drag()
	_native_carry_data = {}
	_native_carry_last_target = {}
	_clear_click_drop_feedback(false)
	_clear_page_turn_overlay()
	if _page_tween != null and _page_tween.is_valid():
		_page_tween.kill()
	if _view_tween != null and _view_tween.is_valid():
		_view_tween.kill()
	if _player_avatar_turn_tween != null and _player_avatar_turn_tween.is_valid():
		_player_avatar_turn_tween.kill()
	if _recent_bookmark_shake_tween != null and _recent_bookmark_shake_tween.is_valid():
		_recent_bookmark_shake_tween.kill()
	_close_battle_reward_chest()
	_clear_spell_cast_presentation()
	_close_card_inspection(true)
	if battle_controller != null:
		battle_controller.clear_battle()
	for child: Node in battle_effect_layer.get_children():
		child.queue_free()
	_clear_battle_log()
	_battle_generation += 1
	_completed_battle_departures.clear()
	_battle_departure_flush_queued = false
	_active_battle_departures = 0
	_pending_battle_result = BattleController.Result.NONE
	battle_departure_count = 0
	_next_direct_effect_log_id = 1
	_battle_state_slots.clear()
	_last_battle_settlement_result.clear()
	_last_run_persistence_result.clear()
	if not owned_card_collection.restore_state(snapshot["collection"] as Dictionary):
		push_error("本次启动快照中的OwnedCard集合无法恢复")
		return false
	_sync_legacy_collection_cards()
	if not emblem_library.restore_inventory_state(snapshot["sticker_inventory"] as Array):
		push_error("本次启动快照中的纹章与伤势库存无法恢复")
		return false
	emblem_library.set_scroll_position(int(snapshot.get("toolbox_scroll", 0)))
	emblem_library._refresh_entries()
	_last_minion_inspection_library_expanded = false
	_set_battle_target_priority_display_enabled(
		bool(snapshot.get("show_battle_target_priority", false))
	)
	_next_developer_emblem_instance = int(snapshot["next_developer_emblem_instance"])
	scraper_count = maxi(int(snapshot.get("scraper_count", 0)), 0)
	emblem_library.set_scraper_count(scraper_count)
	if ordinary_shop_service != null:
		var shop_snapshot := snapshot.get("ordinary_shop_state", {}) as Dictionary
		ordinary_shop_service.initialize(int(shop_snapshot.get("rng_state", Time.get_ticks_usec())), shop_snapshot)
	_last_chaos_reroll_day_token = snapshot["chaos_reroll_day_token"] as StringName
	_restore_row_from_snapshot(front_row, (snapshot["rows"] as Dictionary)[&"player_front"])
	_restore_row_from_snapshot(back_row, (snapshot["rows"] as Dictionary)[&"player_back"])
	_restore_row_from_snapshot(enemy_front_row, (snapshot["rows"] as Dictionary)[&"enemy_front"])
	_restore_row_from_snapshot(enemy_back_row, (snapshot["rows"] as Dictionary)[&"enemy_back"])
	celestial_indicators.restore_state(snapshot["indicator_inventory"] as Dictionary)
	if not resource_board_state.restore_state(snapshot.get("resource_board_state", {}) as Dictionary, _build_card_definition_registry()):
		push_error("本次启动快照中的资源板无法恢复")
		return false
	prepared_spell_instance_ids.assign(snapshot["prepared_spell_instance_ids"] as Array)
	spell_preparation_capacity = int(snapshot["spell_preparation_capacity"])
	run_reward_state.restore_state(snapshot["reward_state"] as Dictionary)
	settlement_journal.restore_state(snapshot["settlement_journal"] as Dictionary)
	_battle_snapshot = snapshot["battle_snapshot"] as BattlePreparationSnapshot
	_next_battle_instance_sequence = int(snapshot["next_battle_instance_sequence"])
	_resume_battle_instance_id = snapshot["resume_battle_instance_id"] as StringName
	battle_seed_spin.value = int(snapshot["battle_seed"])
	battle_speed_index = int(snapshot["battle_speed_index"])
	battle_volume_slider.set_value_no_signal(float(snapshot["volume_percent"]))
	battle_audio_service.set_master_volume_percent(battle_volume_slider.value)
	_apply_battle_speed()
	_manual_pause_requested = bool(snapshot["manual_pause_requested"])
	_inspection_pause_requested = false
	_special_spell_pause_requested = bool(snapshot["special_spell_pause_requested"])
	current_phase = int(snapshot["phase"]) as GamePhase
	selected_board_row = null
	selected_board_slot = null
	current_collection_page = int(snapshot["collection_page"])
	collection_bookmark_active = bool(snapshot["bookmark_active"])
	_regular_collection_page_before_bookmark = int(snapshot["regular_collection_page"])
	recently_returned_cards.assign(snapshot["recent_cards"] as Array)
	recently_returned_owned_cards.assign(snapshot["recent_owned_cards"] as Array)
	active_rarity_filters.assign(snapshot["rarity_filters"] as Array)
	active_element_filters.assign(snapshot["element_filters"] as Array)
	active_action_filters.assign(snapshot["action_filters"] as Array)
	active_card_type_filters.assign(snapshot["card_type_filters"] as Array)
	search_query = String(snapshot["search_query"])
	if _escape_menu_pause_requested: _search_text_before_escape_menu = search_query
	search_edit.text = "" if _escape_menu_pause_requested else search_query
	clear_search_button.visible = not search_edit.text.is_empty()
	_build_filter_buttons()
	_sync_minion_filter_controls()
	current_collection_page = int(snapshot["collection_page"])
	_update_collection_book_mode_visuals()
	_build_collection_cards()
	if snapshot["selected_card"] is CardData:
		_select_card(snapshot["selected_card"] as CardData)
	var restored_view := int(snapshot["world_view"]) as WorldView
	if _escape_menu_pause_requested:
		_world_view_before_escape_menu = restored_view
	else:
		current_world_view = restored_view
	_update_phase_label()
	set_world_view(current_world_view, false)
	recent_bookmark_button.rotation = 0.0
	_update_battle_timer()
	_refresh_spell_preparation_tray()
	_refresh_preparation_effect_preview()
	_escape_menu_pause_requested = _escape_pause_menu.is_menu_open()
	get_tree().paused = (
		bool(snapshot["tree_paused"])
		or _manual_pause_requested
		or _special_spell_pause_requested
		or _escape_menu_pause_requested
		or _task_hint_pause_requested
	)
	battle_effect_layer.visible = bool(snapshot["battle_effect_layer_visible"])
	_update_battle_playback_controls()
	var display_mode: Variant = snapshot.get("display_mode")
	var display_shell := get_tree().get_first_node_in_group(&"game_display_shell")
	if is_instance_valid(display_shell) and display_mode != null:
		display_shell.call("apply_display_mode", display_mode)
	if maze_controller != null:
		maze_controller.restore_state(snapshot.short_maze)
		maze_controller.restore_ui()
	_refresh_ordinary_shop_panel()
	return true


func _initialize_owned_card_collection() -> void:
	if not owned_card_collection.card_removed.is_connected(_on_owned_card_removed): owned_card_collection.card_removed.connect(_on_owned_card_removed)
	# Main.tscn 目前仍以 CardData 数组提供初始内容；入树时只转换一次，
	# 此后 OwnedCardCollection 才是可变归属的权威容器。
	if owned_card_collection.size() > 0:
		return
	for card_data: CardData in collection_cards:
		owned_card_collection.create_card(card_data)


func _sync_legacy_collection_cards() -> void:
	_bind_profile_collection()
	# 收藏 UI 的实例化与筛选仍读取 CardData。本小步只保留这层派生数组，
	# 不允许它拥有永久状态；后续 UI 迁移到 OwnedCard 时可删除此兼容入口。
	collection_cards.clear()
	for owned_card: OwnedCard in owned_card_collection.get_cards():
		collection_cards.append(owned_card.card_data)
	var retained_recent_cards: Array[CardData] = []
	var retained_recent_owned_cards: Array[OwnedCard] = []
	for index: int in mini(recently_returned_cards.size(), recently_returned_owned_cards.size()):
		var recent_owned := recently_returned_owned_cards[index]
		if recent_owned == null or owned_card_collection.get_by_instance_id(recent_owned.instance_id) != recent_owned:
			continue
		retained_recent_cards.append(recent_owned.card_data)
		retained_recent_owned_cards.append(recent_owned)
	recently_returned_cards = retained_recent_cards
	recently_returned_owned_cards = retained_recent_owned_cards


func _bind_owned_cards_to_player_squads() -> void:
	# 同一实例即使换排、换位或拆队，SquadData 中的绑定仍随卡保留。
	# 对尚未绑定的旧场景数据按收藏获得顺序补齐；已被其他小队占用的实例不会复用。
	var claimed_instance_ids: Dictionary = {}
	for row: BattlefieldRow in [front_row, back_row]:
		for slot: BoardSlot in row.get_squads():
			var squad := slot.get_squad_data()
			if squad == null:
				continue
			for card_data: CardData in squad.horizontal_cards:
				var owned_card := squad.get_owned_card(card_data)
				if owned_card == null:
					owned_card = owned_card_collection.find_first_by_definition(
						card_data,
						claimed_instance_ids
					)
					if owned_card != null:
						squad.bind_owned_card(card_data, owned_card)
				if owned_card != null:
					claimed_instance_ids[owned_card.instance_id] = true


func _take_next_battle_instance_id() -> StringName:
	if not _resume_battle_instance_id.is_empty():
		var resumed_id := _resume_battle_instance_id
		_resume_battle_instance_id = &""
		return resumed_id
	var result := StringName("run_battle_%06d" % _next_battle_instance_sequence)
	_next_battle_instance_sequence += 1
	return result


func _bind_scene_nodes() -> void:
	phase_label = get_node("%PhaseLabel") as Label
	play_area_label = get_node("%FeedbackLabel") as Label
	world_content = get_node("%WorldContent") as Control
	front_row = get_node("%FrontRow") as BattlefieldRow
	back_row = get_node("%BackRow") as BattlefieldRow
	enemy_back_row = get_node("%EnemyBackRow") as BattlefieldRow
	enemy_front_row = get_node("%EnemyFrontRow") as BattlefieldRow
	enemy_avatar = get_node("%EnemyAvatar") as TextureRect
	battle_speed_bar = get_node("%BattleSpeedBar") as Control
	battle_time_bar = get_node("%BattleTimeBar") as Control
	_return_to_result_button = battle_time_bar.return_button
	_return_to_result_button.pressed.connect(_set_result_battlefield_visible.bind(false))
	battle_seed_panel = get_node("%BattleSeedPanel") as PanelContainer
	battle_seed_spin = get_node("%BattleSeedSpin") as SpinBox
	battle_seed_random_button = get_node("%BattleSeedRandomButton") as Button
	battle_log_panel = get_node("%BattleLogPanel") as PanelContainer
	battle_log_text = get_node("%BattleLogText") as RichTextLabel
	battle_log_panel.visibility_changed.connect(_flush_battle_log_refresh)
	battle_effect_layer = get_node("%BattleEffectLayer") as Control
	collection_viewport = get_node("%CollectionViewport") as Control
	collection_card_row = get_node("%CollectionCardRow") as Control
	collection_drop_zone = get_node("%CollectionDropZone") as Control
	drag_mode_button = get_node("%DragModeButton") as Button
	player_avatar_button = get_node("%PlayerAvatarButton") as TextureButton
	battle_volume_slider = get_node("%BattleVolumeSlider") as HSlider
	battle_volume_slider.value_changed.connect(_on_battle_volume_changed)
	battle_audio_service.set_master_volume_percent(battle_volume_slider.value)
	start_battle_button = get_node("%StartBattleButton") as Button


func _build_formula_popup() -> void:
	if is_instance_valid(formula_popup):
		return
	formula_popup = PanelContainer.new()
	formula_popup.name = "BattleFormulaPopup"
	formula_popup.size = Vector2(FORMULA_POPUP_MIN_WIDTH, 1.0)
	formula_popup.custom_minimum_size = Vector2.ZERO
	formula_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	formula_popup.z_as_relative = false
	formula_popup.z_index = 3950 # 公式提示始终盖在3900层日志上方
	formula_popup.visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.035, 0.043, 0.97)
	style.border_color = Color(0.86, 0.73, 0.39, 0.95)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(9.0)
	formula_popup.add_theme_stylebox_override("panel", style)
	add_child(formula_popup)
	formula_popup_text = RichTextLabel.new()
	formula_popup_text.name = "FormulaText"
	formula_popup_text.fit_content = false
	formula_popup_text.scroll_active = true
	formula_popup_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	formula_popup_text.add_theme_font_override("normal_font", BATTLE_LOG_FONT)
	formula_popup_text.add_theme_font_size_override("normal_font_size", 12)
	formula_popup_text.add_theme_color_override("default_color", Color("e8eee5"))
	formula_popup.add_child(formula_popup_text)
	formula_popup.mouse_entered.connect(_on_formula_popup_mouse_entered)
	formula_popup.mouse_exited.connect(_schedule_formula_popup_hide)
	if not battle_log_text.meta_hover_started.is_connected(_on_battle_log_meta_hover_started):
		battle_log_text.meta_hover_started.connect(_on_battle_log_meta_hover_started)
		battle_log_text.meta_hover_ended.connect(_on_battle_log_meta_hover_ended)
	battle_result_panel = get_node("%BattleResultPanel") as Panel
	battle_result_label = get_node("%BattleResultLabel") as Label
	battle_result_summary_label = get_node("%BattleResultPlaceholder") as RichTextLabel
	restart_battle_button = get_node("%RestartBattleButton") as Button
	continue_next_level_button = get_node("%ContinueNextLevelButton") as Button
	export_battle_data_button = get_node("%ExportBattleDataButton") as Button
	battle_export_status_label = get_node("%BattleExportStatusLabel") as Label
	search_edit = get_node("%SearchEdit") as LineEdit
	search_button = get_node("%SearchButton") as Button
	clear_search_button = get_node("%ClearSearchButton") as Button
	search_filter_art = get_node("%SearchFilterArt") as NinePatchRect
	rarity_buttons = get_node("%RarityButtons") as Control
	card_type_filter_tabs = get_node("%CardTypeFilterTabs") as Control
	element_buttons = get_node("%ElementButtons") as Control
	action_filter_tabs = get_node("%ActionFilterTabs") as Control
	left_edge_button = get_node("%LeftEdgeButton") as Button
	right_edge_button = get_node("%RightEdgeButton") as Button
	left_page_number_label = get_node("%LeftPageNumberLabel") as Label
	right_page_number_label = get_node("%RightPageNumberLabel") as Label
	recent_bookmark_button = get_node("%RecentBookmarkButton") as TextureButton
	regular_pages_art = get_node("%RegularPagesArt") as Control
	regular_left_page_art = get_node("%RegularLeftPageArt") as TextureRect
	regular_right_page_art = get_node("%RegularRightPageArt") as TextureRect
	recent_left_page_art = get_node("%RecentLeftPageArt") as TextureRect
	recent_right_page_art = get_node("%RecentRightPageArt") as TextureRect


func _on_drag_mode_toggled(prefer_minion: bool) -> void:
	drag_mode_button.text = (
		"拖拽：优先随从" if prefer_minion else "拖拽：优先小队"
	)
	for row: BattlefieldRow in [front_row, back_row]:
		row.set_prefer_minion(prefer_minion)


func _on_player_avatar_button_pressed() -> void:
	if _task_dialogue_blocks_input(): return
	set_world_view(WorldView.BATTLEFIELDS if current_world_view == WorldView.COLLECTION else WorldView.COLLECTION)


func try_switch_world_view() -> bool:
	var focus_owner := get_viewport().gui_get_focus_owner()
	if not _can_switch_world_view() or focus_owner is LineEdit or focus_owner is TextEdit:
		return false
	_on_player_avatar_button_pressed()
	return true


func _can_switch_world_view() -> bool:
	return (
		startup_complete
		and not is_instance_valid(lineup_workspace)
		and not _task_dialogue_blocks_input()
		and (maze_controller == null or not is_instance_valid(maze_controller._battle_board_exit))
		and not get_tree().paused
		and not is_instance_valid(_inspection_overlay)
		and not is_instance_valid(_toolbox_overlay)
		and not is_instance_valid(_emblem_fusion_overlay)
		and not _rune_scraper_mode
		and not (_escape_pause_menu != null and _escape_pause_menu.is_menu_open())
		and not (is_instance_valid(_developer_console) and _developer_console.visible)
		and not (is_instance_valid(_other_battle_statistics_dialog) and _other_battle_statistics_dialog.visible)
	)


func _update_drag_world_view(delta: float) -> void:
	var native_carry := not _native_carry_data.is_empty() and get_viewport().gui_is_dragging()
	var data := _native_carry_data if native_carry else _click_carry_data
	var pointer := _native_carry_pointer if native_carry else gamepad_carry_position
	if not pointer.is_finite(): pointer = CrtProjection.viewport_mouse(get_viewport())
	var viewport_rect := get_viewport_rect()
	if (
		current_world_view != WorldView.BATTLEFIELDS
		or not _can_switch_world_view()
		or not _is_card_carry_drag(data)
		or not viewport_rect.has_point(pointer)
		or pointer.y < viewport_rect.end.y - DRAG_VIEW_BOTTOM_MARGIN
	):
		_drag_view_hold_seconds = 0.0
		return
	_drag_view_hold_seconds += delta
	if _drag_view_hold_seconds >= DRAG_VIEW_HOLD_SECONDS:
		_tabletop_panels_parked = true
		_sync_tabletop_panel_anchors()
		_refresh_drag_availability()
		set_world_view(WorldView.COLLECTION)


func _on_battle_volume_changed(value: float) -> void:
	if is_instance_valid(battle_audio_service):
		battle_audio_service.set_master_volume_percent(value)
	var shell := get_tree().get_first_node_in_group(&"game_display_shell")
	if shell != null:
		_escape_pause_menu.show_settings_save_result(shell.set_volume_preference(value))


func set_battle_speed(index: int) -> void:
	battle_speed_index = clampi(index, 0, BATTLE_SPEED_MULTIPLIERS.size() - 1)
	_apply_battle_speed()


func _on_battle_speed_slot_selected(slot: int) -> void:
	if current_phase != GamePhase.BATTLE or is_instance_valid(_inspection_overlay):
		return
	if maze_controller != null and maze_controller.handle_intro_playback(slot):
		return
	if slot == 0:
		_on_battle_pause_button_pressed()
	else:
		set_battle_speed(slot - 1)
		_manual_pause_requested = false
		_sync_battle_pause_owners()


func _on_battle_pause_button_pressed() -> void:
	if current_phase != GamePhase.BATTLE or is_instance_valid(_inspection_overlay):
		return
	_manual_pause_requested = not _manual_pause_requested
	_sync_battle_pause_owners()


func _try_battle_playback_shortcut(event: InputEventKey) -> bool:
	if current_phase != GamePhase.BATTLE or is_instance_valid(battle_reward_chest) or is_instance_valid(_inspection_overlay) or is_instance_valid(_toolbox_overlay):
		return false
	if (is_instance_valid(_developer_console) and _developer_console.visible) or event.ctrl_pressed or event.alt_pressed or event.meta_pressed or event.shift_pressed:
		return false
	var focused := get_viewport().gui_get_focus_owner()
	if focused is LineEdit or focused is TextEdit: return false
	var slot := [KEY_SPACE, KEY_1, KEY_2, KEY_3].find(event.keycode)
	if slot < 0: return false
	_on_battle_speed_slot_selected(slot)
	return true


func set_special_spell_pause_requested(paused: bool) -> void:
	## 特殊法术可通过此入口提出暂停；普通法术默认不提出暂停请求。
	_special_spell_pause_requested = paused
	_sync_battle_pause_owners()


func _sync_battle_pause_owners() -> void:
	if is_instance_valid(battle_audio_service):
		battle_audio_service.set_settings_music_muffled(_escape_menu_pause_requested or _escape_pause_menu.is_transitioning())
	get_tree().paused = (
		_manual_pause_requested
		or _inspection_pause_requested
		or _special_spell_pause_requested
		or _escape_menu_pause_requested
		or _task_hint_pause_requested
		or _escape_pause_menu.is_transitioning()
		or _escape_pause_menu.is_teaching_book_open()
	)
	_update_battle_playback_controls()


func _on_escape_pause_menu_requested() -> void:
	if _task_dialogue_blocks_input(): return
	if _escape_pause_menu.is_transitioning(): return
	if _escape_pause_menu.is_teaching_book_open():
		_close_inspection_teaching()
		return
	if _escape_pause_menu.is_menu_open():
		if not _escape_pause_menu.close_subpage(): _close_escape_pause_menu(true)
		return
	if is_instance_valid(_toolbox_overlay):
		if _click_carry_data.is_empty(): _close_toolbox_inspection()
		else: _cancel_click_carry()
		return
	if _rune_scraper_mode:
		_finish_rune_scraper_mode()
		return
	_finish_rune_scraper_mode()
	var display_shell := get_tree().get_first_node_in_group(&"game_display_shell")
	if is_instance_valid(display_shell):
		if bool(display_shell.call("is_card_texture_tuner_open")):
			change_screen(Callable(display_shell, "close_card_texture_tuner"))
			return
		if bool(display_shell.call("is_card_art_tuner_open")):
			change_screen(Callable(display_shell, "close_card_art_tuner"))
			return
		if bool(display_shell.call("is_battle_lab_open")):
			change_screen(Callable(display_shell, "close_battle_lab"))
			return
		if bool(display_shell.call("is_attack_effect_lab_open")):
			change_screen(Callable(display_shell, "close_attack_effect_lab"))
			return
	if is_instance_valid(_developer_console) and _developer_console.visible:
		_developer_console.set_open(false)
		return
	if is_instance_valid(_inspection_overlay):
		if not _cancel_inspection_carry_from_overlay():
			_close_card_inspection()
		return
	if not _click_carry_data.is_empty() or get_viewport().gui_is_dragging():
		_cancel_click_carry()
		if get_viewport().gui_is_dragging():
			get_viewport().gui_cancel_drag()
		_native_carry_data = {}
		_native_carry_last_target = {}
		_clear_click_drop_feedback(false)
		return
	_show_collection_menu()


func _menu_bookmark_position(book: Control) -> Vector2:
	return book.position + RECENT_BOOKMARK_POSITION + Vector2(RECENT_CARDS_BOOKMARK_TEXTURE.get_width() + MENU_BOOKMARK_GAP, 0)


func _toggle_collection_menu() -> void:
	if _escape_pause_menu.is_menu_open():
		_close_escape_pause_menu(true)
	else:
		_on_escape_pause_menu_requested()


func _show_collection_menu(teaching_key: String = "") -> void:
	if _escape_pause_menu.blocks_gameplay():
		return
	if is_instance_valid(_shop_pack_payment): _shop_pack_payment.return_payment()
	_clear_page_turn_overlay()
	_world_view_before_escape_menu = current_world_view
	_search_text_before_escape_menu = search_edit.text
	_escape_menu_pause_requested = true
	_escape_pause_menu.set_transitioning(true)
	get_viewport().gui_release_focus()
	_sync_battle_pause_owners()
	_move_escape_menu_camera(WorldView.COLLECTION, _turn_to_escape_menu.bind(teaching_key))


func _move_escape_menu_camera(view: WorldView, on_arrival: Callable, animate: bool = true) -> void:
	set_world_view(view, animate)
	if is_instance_valid(_player_avatar_turn_tween) and _player_avatar_turn_tween.is_running():
		_player_avatar_turn_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	if is_instance_valid(_view_tween):
		_view_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_view_tween.finished.connect(on_arrival, CONNECT_ONE_SHOT)
	else:
		on_arrival.call()


func _turn_to_escape_menu(teaching_key: String) -> void:
	var previous_mode := BookPage.RECENT if collection_bookmark_active else BookPage.REGULAR
	var previous_page_count := get_collection_physical_page_count()
	var previous_slots := _take_collection_turn_slots()
	search_edit.text = ""
	clear_search_button.hide()
	_update_collection_filter_visuals(false)
	_update_collection_book_mode_visuals()
	if is_instance_valid(_recent_bookmark_shake_tween): _recent_bookmark_shake_tween.kill()
	recent_bookmark_button.rotation = 0.0
	# 迷宫种子已经随路径确定。只在翻开菜单时读真实值，保留独立战斗的输入框。
	battle_seed_spin.get_parent().visible = maze_controller == null
	battle_seed_title.text = "战斗种子"
	if maze_controller != null:
		var path: Dictionary = maze_controller.run.battle_path()
		battle_seed_title.text = "本局随机种子  %d" % maze_controller.run.rng.seed
		if path.has("battle_seed"):
			battle_seed_title.text += "\n战斗种子  %d" % path.battle_seed
	_escape_pause_menu.prepare_menu_page(teaching_key)
	_escape_pause_menu.set_menu_dim(true, true)
	_play_collection_page_turn(current_collection_page, 0, previous_page_count, previous_slots, [], true,
		PAGE_TURN_SECTION_LEAVES, previous_mode, _finish_escape_menu_open)


func _finish_escape_menu_open() -> void:
	if not _escape_menu_pause_requested: return
	_escape_pause_menu.show_prepared_menu()
	_escape_pause_menu.set_transitioning(false)
	_move_bookmark_to(menu_bookmark_button, _escape_pause_menu._menu)
	_move_bookmark_to(recent_bookmark_button, _escape_pause_menu._menu)
	# 暂停菜单的输入层在实景书上方，蓝签只在这一层保留露出纸面的部分。
	var tip_size := Vector2(RECENT_CARDS_BOOKMARK_TEXTURE.get_width(), BOOKMARK_TIP_HEIGHT)
	recent_bookmark_button.texture_normal = _make_atlas_texture(RECENT_CARDS_BOOKMARK_TEXTURE, Rect2(Vector2.ZERO, tip_size))
	recent_bookmark_button.size = tip_size
	menu_bookmark_button.tooltip_text = "返回收藏卡牌"


func _move_bookmark_to(bookmark: TextureButton, parent: Control) -> void:
	var previous_parent := bookmark.get_parent() as Control
	if previous_parent == parent: return
	var position_in_view := previous_parent.get_global_transform_with_canvas() * bookmark.position
	bookmark.reparent(parent, false)
	bookmark.position = parent.get_global_transform_with_canvas().affine_inverse() * position_in_view


func _close_escape_pause_menu(animate: bool = false, select_recent: bool = false) -> void:
	if not _escape_menu_pause_requested: return
	_escape_menu_pause_requested = false
	_clear_page_turn_overlay()
	var menu_was_open := _escape_pause_menu.is_menu_open()
	var play_return := animate and menu_was_open
	if play_return: _escape_pause_menu.set_transitioning(true)
	var book := get_node("%BookPanel") as Control
	var section := book.get_parent() as Control
	if menu_was_open:
		_move_bookmark_to(menu_bookmark_button, section)
		_move_bookmark_to(recent_bookmark_button, section)
		recent_bookmark_button.texture_normal = RECENT_CARDS_BOOKMARK_TEXTURE
		recent_bookmark_button.size = RECENT_CARDS_BOOKMARK_TEXTURE.get_size()
	menu_bookmark_button.tooltip_text = "打开本局菜单"
	_escape_pause_menu.close_menu(play_return)
	search_edit.text = _search_text_before_escape_menu
	clear_search_button.visible = not search_edit.text.is_empty()
	_update_collection_filter_visuals(false)
	if select_recent and not collection_bookmark_active:
		_set_recent_bookmark(true)
	_update_collection_book_mode_visuals()
	if play_return:
		_play_collection_page_turn(0, current_collection_page, 0, [], collection_card_row.get_children(), false,
			PAGE_TURN_SECTION_LEAVES, BookPage.MENU, _finish_escape_menu_close.bind(select_recent, true))
	else:
		_finish_escape_menu_close(select_recent)


func _finish_escape_menu_close(select_recent: bool, animate: bool = false) -> void:
	if animate:
		_escape_pause_menu.prepare_menu_page()
	if not select_recent and current_world_view != _world_view_before_escape_menu:
		_move_escape_menu_camera(_world_view_before_escape_menu, _release_escape_menu_pause, animate)
	else:
		_release_escape_menu_pause()


func _release_escape_menu_pause() -> void:
	_escape_pause_menu.set_transitioning(false)
	_sync_battle_pause_owners()
	if maze_controller != null: maze_controller.show_task_hint.call_deferred()


func _on_escape_menu_tool_requested(tool: StringName) -> void:
	_close_escape_pause_menu()
	if tool == &"task_replay":
		_developer_console.open_task_replay()
		return
	var shell := get_tree().get_first_node_in_group(&"game_display_shell")
	if is_instance_valid(shell):
		change_screen(Callable(shell, "open_developer_tool").bind(tool, self), true)
		return
	match tool:
		&"attack_effect_lab": _on_attack_effect_lab_button_pressed()
		&"card_art_tuner": _on_card_art_tuner_button_pressed()
		&"battle_lab": _on_battle_lab_button_pressed()


func _on_escape_menu_restore_requested() -> void:
	if _restore_startup_runtime_snapshot():
		play_area_label.text = "已恢复本次启动时的界面、阵容与运行状态"
	else:
		play_area_label.text = "无法恢复启动状态：快照数据校验失败"


func _set_battle_target_priority_display_enabled(enabled: bool) -> void:
	_show_battle_target_priority = enabled
	if is_instance_valid(_escape_pause_menu):
		_escape_pause_menu.set_target_priority_display_enabled(enabled)
	for row: BattlefieldRow in [front_row, back_row, enemy_front_row, enemy_back_row]:
		for slot: BoardSlot in row.get_squads():
			slot.set_target_priority_display_enabled(enabled)


func _update_battle_playback_controls() -> void:
	if is_instance_valid(battle_speed_bar):
		battle_speed_bar.sync(battle_speed_index, get_tree().paused)


func _use_new_battle_seed() -> void:
	if battle_seed_spin == null:
		return
	# 用微秒时钟生成便于抄录的九位非负整数；真正的随机序列仍由
	# BattleController 自己的 RandomNumberGenerator 独立维护。
	battle_seed_spin.value = int(Time.get_ticks_usec() % (BATTLE_SEED_MAX + 1))


func _apply_battle_speed() -> void:
	var multiplier := BATTLE_SPEED_MULTIPLIERS[battle_speed_index]
	_update_battle_playback_controls()
	if battle_controller != null:
		battle_controller.set_battle_speed_multiplier(multiplier)
	if is_instance_valid(battle_effect_layer):
		for child: Node in battle_effect_layer.get_children():
			if BattleAttackTrailRenderer.is_flight_root(child):
				BattleAttackTrailRenderer.set_flight_speed(child, multiplier)


func set_world_view(view: WorldView, animate: bool = true) -> void:
	_drag_view_hold_seconds = 0.0
	if view != current_world_view: _close_toolbox_inspection(false)
	if view == WorldView.BATTLEFIELDS and not is_instance_valid(lineup_workspace) and is_page_turning():
		_clear_page_turn_overlay()
	current_world_view = view
	if is_instance_valid(_adjacent_pages):
		if view == WorldView.COLLECTION:
			_plan_collection_pages(get_displayed_collection_cards())
		else:
			_adjacent_pages.plan([])
	play_area_label.visible = view == WorldView.COLLECTION
	_update_tabletop_park_button()
	_turn_player_avatar(0 if view == WorldView.COLLECTION else PLAYER_AVATAR_FRAME_COUNT - 1, animate)
	var origin := COLLECTION_VIEW_ORIGIN if view == WorldView.COLLECTION else BATTLEFIELD_VIEW_ORIGIN
	var target := -origin
	if _view_tween != null and _view_tween.is_valid():
		_view_tween.kill()
	_view_tween = null
	if not animate or not is_inside_tree():
		world_content.position = target
		if view == WorldView.BATTLEFIELDS:
			if _collection_book.animating: _collection_book.set_openness(1.0)
			_resume_tabletop_follow()
		elif is_visible_in_tree() and _collection_book.openness < 1.0:
			_collection_book.set_openness(1.0)
		return
	if not world_content.position.is_equal_approx(target):
		var overshoot := target + Vector2(0, signf(target.y - world_content.position.y) * VIEW_OVERSHOOT_PIXELS)
		_view_tween = create_tween()
		_view_tween.tween_property(world_content, "position", overshoot, VIEW_TWEEN_DURATION).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_view_tween.tween_property(world_content, "position", target, VIEW_SETTLE_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if view == WorldView.COLLECTION:
		if _collection_book.openness < 1.0:
			if not _view_tween: _view_tween = create_tween()
			_collection_book.append_opening(_view_tween)
	elif _view_tween:
		# 折返时还没开始解扣就留到下次；已在翻开的书等完全离屏再落平。
		if _collection_book.animating: _view_tween.tween_callback(_collection_book.set_openness.bind(1.0))
		_view_tween.tween_callback(_resume_tabletop_follow)
	else:
		_resume_tabletop_follow()


func _build_tabletop_park_button(world: Control) -> void:
	_tabletop_park_button = TextureButton.new()
	_tabletop_park_button.texture_normal = preload("res://assets/ui/shop_event_20261020/tabletop_park_bright.png")
	_tabletop_park_button.texture_disabled = load("res://assets/ui/shop_event_20261020/tabletop_park_dark.png")
	_tabletop_park_button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tabletop_park_button.position = TABLETOP_PARK_BUTTON_POSITION
	_tabletop_park_button.focus_mode = Control.FOCUS_NONE
	_tabletop_park_button.pressed.connect(_park_tabletop_panels)
	world.add_child(_tabletop_park_button)
	_tabletop_park_button.name = "TabletopParkButton"
	_tabletop_park_button.z_index = 2300 # 收板按钮在战场上方，事件板或商店板盖住重叠部分
	_update_tabletop_park_button()


func _update_tabletop_park_button() -> void:
	if not is_instance_valid(_tabletop_park_button): return
	var disabled := not _can_park_tabletop_panels()
	if _tabletop_park_button.disabled != disabled:
		_tabletop_park_button.disabled = disabled
	var normal := _tabletop_park_button.texture_disabled if _tabletop_panels_parked else preload("res://assets/ui/shop_event_20261020/tabletop_park_bright.png")
	if _tabletop_park_button.texture_normal != normal:
		_tabletop_park_button.texture_normal = normal
	var hint := "移回当前视角（空格）" if _tabletop_panels_parked else "收起面板，查看战场（空格）"
	if maze_controller != null and maze_controller.run.step == ShortMazeRunState.Step.BATTLE_PREPARE:
		hint = "战斗遭遇板固定在顶部"
	if _tabletop_park_button.tooltip_text != hint:
		_tabletop_park_button.tooltip_text = hint


func world_cover_panel() -> Control:
	# 手柄焦点和指示物落点共用当前最高的面板，收板时取它移动后的真实位置。
	for panel: Control in [battle_result_panel, ordinary_shop_panel, maze_controller._panel if maze_controller != null else null]:
		if is_instance_valid(panel) and panel.is_visible_in_tree(): return panel
	return null


func _can_park_tabletop_panels() -> bool:
	if current_world_view != WorldView.COLLECTION: return false
	if maze_controller != null and maze_controller.run.step == ShortMazeRunState.Step.BATTLE_PREPARE: return false
	if is_instance_valid(_tabletop_park_tween) and _tabletop_park_tween.is_running(): return false
	var panel: Control = ordinary_shop_panel if ordinary_shop_open else (maze_controller._panel if maze_controller != null else null)
	if not is_instance_valid(panel) or not panel.is_visible_in_tree(): return false
	if _tabletop_panels_parked: return true
	if not is_instance_valid(front_row) or not is_instance_valid(back_row): return false
	return panel.get_global_rect().intersects(front_row.get_global_rect().merge(back_row.get_global_rect()))


func _sync_tabletop_panel_anchors() -> void:
	if is_instance_valid(_shop_motion_root):
		var shop_parent: Control = world_content if _tabletop_panels_parked else ordinary_shop_layer
		if _shop_motion_root.get_parent() != shop_parent:
			_shop_motion_root.reparent(shop_parent, false)
			_shop_motion_root.position = Vector2.ZERO
	if maze_controller == null or not is_instance_valid(maze_controller._panel): return
	var panel: Control = maze_controller._panel
	var panel_parent: Control = world_content if _tabletop_panels_parked or maze_controller.run.step == ShortMazeRunState.Step.BATTLE_PREPARE else self
	if panel.get_parent() != panel_parent:
		panel.reparent(panel_parent, false)
		panel.position = preload("res://scripts/ui/tabletop_art.gd").SCREEN_POSITION


func _park_tabletop_panels() -> void:
	if not _can_park_tabletop_panels(): return
	_tabletop_panels_parked = not _tabletop_panels_parked
	if is_instance_valid(_shop_open_tween): _shop_open_tween.kill()
	if is_instance_valid(_tabletop_park_tween): _tabletop_park_tween.kill()
	# 保留换父节点前的屏幕位置，再移到新父节点的原位；同一块板往返，不重建事件或服务会话。
	var shop_parent: Control = world_content if _tabletop_panels_parked else ordinary_shop_layer
	if _shop_motion_root.get_parent() != shop_parent: _shop_motion_root.reparent(shop_parent, true)
	_tabletop_park_tween = create_tween().set_parallel(true)
	_tabletop_park_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tabletop_park_tween.tween_property(_shop_motion_root, "position", Vector2.ZERO, TABLETOP_PARK_SECONDS)
	if maze_controller != null and is_instance_valid(maze_controller._panel):
		var panel: Control = maze_controller._panel
		var panel_parent: Control = world_content if _tabletop_panels_parked or maze_controller.run.step == ShortMazeRunState.Step.BATTLE_PREPARE else self
		if panel.get_parent() != panel_parent: panel.reparent(panel_parent, true)
		_tabletop_park_tween.tween_property(panel, "position", preload("res://scripts/ui/tabletop_art.gd").SCREEN_POSITION, TABLETOP_PARK_SECONDS)
	_update_tabletop_park_button()
	_refresh_drag_availability()


func _resume_tabletop_follow() -> void:
	var was_moving := is_instance_valid(_tabletop_park_tween)
	if was_moving: _tabletop_park_tween.kill()
	_tabletop_park_tween = null
	_tabletop_panels_parked = false
	_sync_tabletop_panel_anchors()
	if was_moving:
		_shop_motion_root.position = Vector2.ZERO
		if maze_controller != null and is_instance_valid(maze_controller._panel):
			maze_controller._panel.position = preload("res://scripts/ui/tabletop_art.gd").SCREEN_POSITION
	_update_tabletop_park_button()
	_refresh_drag_availability()


func _turn_player_avatar(target_frame: int, animate: bool) -> void:
	if _player_avatar_turn_tween != null and _player_avatar_turn_tween.is_valid():
		_player_avatar_turn_tween.kill()
	if not animate or not is_inside_tree() or target_frame == _player_avatar_frame_index:
		_set_player_avatar_frame(float(target_frame))
		return
	var remaining_frame_count := absi(target_frame - _player_avatar_frame_index)
	var duration := PLAYER_AVATAR_TURN_DURATION * float(remaining_frame_count) / float(PLAYER_AVATAR_FRAME_COUNT - 1)
	_player_avatar_turn_tween = create_tween().set_trans(Tween.TRANS_LINEAR)
	_player_avatar_turn_tween.tween_method(_set_player_avatar_frame, float(_player_avatar_frame_index), float(target_frame), duration)


func _set_player_avatar_frame(frame_value: float) -> void:
	_hero_piece.turn_to(PI * frame_value / (PLAYER_AVATAR_FRAME_COUNT - 1))
	var next_frame := clampi(roundi(frame_value), 0, PLAYER_AVATAR_FRAME_COUNT - 1)
	if next_frame == _player_avatar_frame_index:
		return
	_player_avatar_frame_index = next_frame
	player_avatar_button.texture_normal = _make_player_avatar_frame_texture(next_frame)


func _build_enemy_test_squads() -> void:
	if collection_cards.size() < 17:
		return
	var back_cards: Array[CardData] = [collection_cards[1], collection_cards[2]]
	var front_cards: Array[CardData] = [collection_cards[4], collection_cards[5]]
	enemy_back_row.add_squad(SquadData.from_cards(back_cards, SquadData.TwoCardLayout.COMPACT), 0)
	enemy_front_row.add_squad(SquadData.from_cards(front_cards, SquadData.TwoCardLayout.EXPANDED), 0)
	# 每排再加入两个独立伤害小队，让固定敌阵拥有更接近实战的测试压力。
	enemy_back_row.add_squad(SquadData.from_card(collection_cards[10]), 1)
	enemy_front_row.add_squad(SquadData.from_card(collection_cards[11]), 1)
	enemy_back_row.add_squad(SquadData.from_card(collection_cards[15]), 2)
	enemy_front_row.add_squad(SquadData.from_card(collection_cards[16]), 2)
	enemy_back_row.set_drag_enabled(false)
	enemy_front_row.set_drag_enabled(false)


func _build_filter_buttons() -> void:
	for child: Node in rarity_buttons.get_children():
		rarity_buttons.remove_child(child)
		child.queue_free()
	for child: Node in card_type_filter_tabs.get_children():
		card_type_filter_tabs.remove_child(child)
		child.queue_free()
	for child: Node in element_buttons.get_children():
		element_buttons.remove_child(child)
		child.queue_free()
	for child: Node in action_filter_tabs.get_children():
		action_filter_tabs.remove_child(child)
		child.queue_free()
	for rarity: int in CardData.Rarity.size():
		var region := RARITY_FILTER_REGIONS[rarity]
		var button := _create_atlas_filter_button(
			RARITY_FILTER_TEXTURE,
			region,
			"稀有度 %s" % ["I", "II", "III", "IV", "V"][rarity]
		)
		button.texture_pressed = _make_atlas_texture(
			RARITY_FILTER_TEXTURE,
			RARITY_FILTER_SELECTED_REGIONS[rarity]
		)
		button.position = region.position - RARITY_FILTER_REGIONS[0].position
		button.toggle_mode = true
		button.pressed.connect(_on_rarity_button_pressed.bind(rarity))
		rarity_buttons.add_child(button)
		button.size = region.size
	for visual_index: int in ELEMENT_FILTER_REGIONS.size():
		var element_type: int = ELEMENT_FILTER_TYPES[visual_index]
		var region := ELEMENT_FILTER_REGIONS[visual_index]
		var button := _create_atlas_filter_button(
			ELEMENT_FILTER_TEXTURE,
			region,
			"包含%s符文" % ELEMENT_FILTER_NAMES[visual_index]
		)
		button.texture_pressed = _make_atlas_texture(
			ELEMENT_FILTER_TEXTURE,
			ELEMENT_FILTER_SELECTED_REGIONS[visual_index]
		)
		button.position = region.position - ELEMENT_FILTER_REGIONS[0].position
		button.toggle_mode = true
		button.pressed.connect(_on_element_button_pressed.bind(element_type))
		element_buttons.add_child(button)
		button.size = region.size
	for visual_index: int in CARD_TYPE_FILTER_REGIONS.size():
		var card_type: int = CARD_TYPE_FILTER_TYPES[visual_index]
		var region := CARD_TYPE_FILTER_REGIONS[visual_index]
		var button := _create_atlas_filter_button(
			CARD_TYPE_TABS_TEXTURE,
			region,
			"卡牌种类：%s" % CARD_TYPE_FILTER_NAMES[visual_index]
		)
		button.name = "CardTypeTab%d" % visual_index
		button.position = Vector2(region.position.x, CARD_TYPE_TAB_REST_Y)
		button.toggle_mode = true
		button.pressed.connect(_on_card_type_filter_pressed.bind(card_type))
		card_type_filter_tabs.add_child(button)
		button.size = region.size
	for action_type: int in CardData.ActionType.size():
		var tab_root := Control.new()
		tab_root.name = "ActionTab%d" % action_type
		tab_root.position = Vector2(action_type * CollectionActionTabStyle.STEP_X, ACTION_TAB_REST_Y)
		tab_root.size = ACTION_TAB_REGION.size
		tab_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		action_filter_tabs.add_child(tab_root)
		var art := TextureRect.new()
		art.name = "Art"
		art.texture = _make_atlas_texture(CollectionActionTabStyle.BOARD, ACTION_TAB_REGION)
		art.size = ACTION_TAB_REGION.size
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_SCALE
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tab_root.add_child(art)
		art.size = ACTION_TAB_REGION.size
		var action_icon := TextureRect.new()
		action_icon.name = "ActionIcon"
		# 筛选图标按各自原图尺寸在逻辑画布定位，
		# 避免 24×25 防御图标被统一拉到 25px 宽，也避免 25×25 图标产生半像素居中。
		action_icon.texture = ACTION_FILTER_TEXTURES[action_type]
		var icon_rect := get_action_tab_icon_rect(action_type)
		action_icon.position = icon_rect.position
		action_icon.size = icon_rect.size
		action_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		action_icon.stretch_mode = TextureRect.STRETCH_KEEP
		action_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		action_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tab_root.add_child(action_icon)
		action_icon.position = icon_rect.position
		action_icon.size = icon_rect.size
		var hotspot := Button.new()
		hotspot.name = "Hotspot"
		hotspot.size = Vector2(ACTION_TAB_REGION.size.x, 28)
		hotspot.flat = true
		hotspot.toggle_mode = true
		hotspot.tooltip_text = "行动方式：%s" % CollectionActionTabStyle.NAMES[action_type]
		hotspot.pressed.connect(_on_action_filter_pressed.bind(action_type))
		tab_root.add_child(hotspot)
	_update_collection_filter_visuals(false)


func get_action_tab_icon_rect(action_type: int) -> Rect2:
	return CollectionActionTabStyle.icon_rect(action_type)


func _create_atlas_filter_button(
	atlas: Texture2D,
	region: Rect2,
	tooltip: String
) -> TextureButton:
	# 同一 TextureButton 既显示图集裁片又负责点击，视觉与命中范围天然一致。
	var button := TextureButton.new()
	button.texture_normal = _make_atlas_texture(atlas, region)
	button.size = region.size
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_SCALE
	button.tooltip_text = tooltip
	return button


func _update_action_tab_positions(animate: bool = true) -> void:
	var selected: Array[bool] = []
	for action_type: int in action_filter_tabs.get_child_count():
		selected.append(not _escape_menu_pause_requested and active_action_filters.has(action_type))
	_action_tab_tween = CollectionActionTabStyle.move_tabs(
		self, action_filter_tabs.get_children(), selected, ACTION_TAB_REST_Y, _action_tab_tween, animate
	)


func _update_card_type_tab_positions(animate: bool = true) -> void:
	var selected: Array[bool] = []
	for type: int in CARD_TYPE_FILTER_TYPES:
		selected.append(not _escape_menu_pause_requested and active_card_type_filters.has(type))
	_card_type_tab_tween = CollectionActionTabStyle.move_tabs(
		self, card_type_filter_tabs.get_children(), selected, CARD_TYPE_TAB_REST_Y, _card_type_tab_tween, animate
	)


func is_action_tab_transitioning() -> bool:
	return (
		_action_tab_tween != null
		and _action_tab_tween.is_valid()
		and _action_tab_tween.is_running()
	)


func is_card_type_tab_transitioning() -> bool:
	return (
		_card_type_tab_tween != null
		and _card_type_tab_tween.is_valid()
		and _card_type_tab_tween.is_running()
	)


func _on_rarity_button_pressed(rarity: int) -> void:
	toggle_rarity_filter(rarity)


func _on_element_button_pressed(element_type: int) -> void:
	toggle_element_filter(element_type)


func _on_card_type_filter_pressed(card_type: int) -> void:
	toggle_card_type_filter(card_type, true)


func _on_action_filter_pressed(action_type: int) -> void:
	toggle_action_filter(action_type)


func _toggle_single_filter(active_filters: Array[int], value: int) -> void:
	if active_filters.size() == 1 and active_filters[0] == value:
		active_filters.clear()
	else:
		active_filters.assign([value])


func toggle_action_filter(action_type: int) -> void:
	_toggle_single_filter(active_action_filters, action_type)
	if not active_action_filters.is_empty():
		active_card_type_filters.assign([CardData.CardType.MINION])
	elif (
		active_element_filters.is_empty()
		and active_card_type_filters == [CardData.CardType.MINION]
	):
		# 随从标签由行动筛选自动带起；最后一个行动条件弹回时一起恢复无类型筛选。
		active_card_type_filters.clear()
	_sync_minion_filter_controls()


func toggle_card_type_filter(card_type: int, animate: bool = false) -> void:
	var previous_slots: Array[Node] = []
	var previous_page := current_collection_page
	var previous_page_count := get_collection_physical_page_count()
	var previous_tab := CARD_TYPE_FILTER_TYPES.find(active_card_type_filters[0]) if not active_card_type_filters.is_empty() else -1
	if (
		animate and current_world_view == WorldView.COLLECTION and not collection_bookmark_active
		and not _escape_pause_menu.blocks_gameplay() and not _is_collection_drag_active()
	):
		_clear_page_turn_overlay()
		previous_slots = _take_collection_turn_slots()

	_toggle_single_filter(active_card_type_filters, card_type)
	if card_type != CardData.CardType.MINION:
		if active_card_type_filters.has(card_type):
			active_action_filters.clear()
			active_element_filters.clear()
	elif active_card_type_filters.is_empty():
		# 行动方式和元素只属于随从；主动弹回随从标签时也同时清空它们。
		active_action_filters.clear()
		active_element_filters.clear()
	_sync_minion_filter_controls()
	if not previous_slots.is_empty():
		var new_tab := CARD_TYPE_FILTER_TYPES.find(active_card_type_filters[0]) if not active_card_type_filters.is_empty() else -1
		_play_collection_page_turn(previous_page, 0, previous_page_count, previous_slots,
			collection_card_row.get_children(), new_tab > previous_tab, PAGE_TURN_SECTION_LEAVES)

func _sync_minion_filter_controls() -> void:
	_update_collection_filter_visuals()
	current_collection_page = 0
	_build_collection_cards()


func _update_collection_filter_visuals(animate: bool = true) -> void:
	# 书签菜单打开时只收起筛选的界面状态，实际牌页在返回前仍记住玩家选择。
	var show_selection := not _escape_menu_pause_requested
	for tab_index: int in action_filter_tabs.get_child_count():
		var hotspot := action_filter_tabs.get_child(tab_index).get_node("Hotspot") as Button
		hotspot.set_pressed_no_signal(show_selection and active_action_filters.has(tab_index))
	for visual_index: int in card_type_filter_tabs.get_child_count():
		var button := card_type_filter_tabs.get_child(visual_index) as BaseButton
		button.set_pressed_no_signal(show_selection and active_card_type_filters.has(CARD_TYPE_FILTER_TYPES[visual_index]))
	for visual_index: int in element_buttons.get_child_count():
		var element_button := element_buttons.get_child(visual_index) as BaseButton
		element_button.set_pressed_no_signal(show_selection and active_element_filters.has(ELEMENT_FILTER_TYPES[visual_index]))
	for rarity_index: int in rarity_buttons.get_child_count():
		var rarity_button := rarity_buttons.get_child(rarity_index) as BaseButton
		rarity_button.set_pressed_no_signal(show_selection and active_rarity_filters.has(rarity_index))
	_update_action_tab_positions(animate)
	_update_card_type_tab_positions(animate)


func toggle_rarity_filter(rarity: int) -> void:
	_toggle_single_filter(active_rarity_filters, rarity)
	_update_collection_filter_visuals()
	current_collection_page = 0
	_build_collection_cards()


func toggle_element_filter(element_type: int) -> void:
	if active_element_filters.has(element_type):
		active_element_filters.erase(element_type)
	else:
		active_element_filters.append(element_type)
	if not active_element_filters.is_empty():
		active_card_type_filters.assign([CardData.CardType.MINION])
	_sync_minion_filter_controls()


func apply_search() -> void:
	_on_search_text_changed(search_edit.text)


func clear_search() -> void:
	search_edit.text = ""
	_on_search_text_changed("")


func _on_search_text_changed(value: String) -> void:
	clear_search_button.visible = not value.is_empty()
	search_query = value.strip_edges().to_lower()
	current_collection_page = 0
	_build_collection_cards()


func get_filtered_collection_cards() -> Array[CardData]:
	if is_instance_valid(lineup_workspace): return lineup_workspace.filtered_palette()
	var filtered: Array[CardData] = []
	# 先按 V→I 分组，再按进入收藏时的顺序应用筛选。
	for rarity: int in range(CardData.Rarity.V, CardData.Rarity.I - 1, -1):
		for card_data: CardData in collection_cards:
			if card_data.rarity == rarity and _card_matches_collection_filters(card_data, card_data.action_type):
				filtered.append(card_data)
	return filtered


func _card_matches_collection_filters(card_data: CardData, action_type: int) -> bool:
	if not active_card_type_filters.is_empty() and not active_card_type_filters.has(card_data.card_type): return false
	if not active_rarity_filters.is_empty() and not active_rarity_filters.has(card_data.rarity): return false
	if not active_action_filters.is_empty() and (card_data.card_type != CardData.CardType.MINION or not active_action_filters.has(action_type)): return false
	if not active_element_filters.is_empty() and card_data.card_type != CardData.CardType.MINION: return false
	for element_type: int in active_element_filters:
		if not card_data.runes.has(element_type): return false
	return card_data.matches_collection_search(search_query)


func get_displayed_collection_cards() -> Array[CardData]:
	if is_instance_valid(lineup_workspace) and collection_bookmark_active: return []
	return recently_returned_cards.duplicate() if collection_bookmark_active else get_filtered_collection_cards()


func _get_acquired_card_spread(owned: OwnedCard) -> int:
	var displayed := get_displayed_collection_cards()
	for index: int in displayed.size():
		if displayed[index] == owned.card_data and _get_owned_card_for_collection_index(displayed, index) == owned:
			return floori(float(index) / COLLECTION_SLOTS_PER_PAGE)
	return -1


func _turn_collection_to_acquired_card(owned: OwnedCard) -> bool:
	var from_recent := collection_bookmark_active
	var previous_page := current_collection_page
	var previous_count := get_collection_physical_page_count()
	var previous_slots: Array[Node] = []
	if from_recent:
		previous_slots = _take_collection_turn_slots()
		collection_bookmark_active = false
		current_collection_page = _regular_collection_page_before_bookmark
	var target := _get_acquired_card_spread(owned)
	if target < 0:
		# 搜索或筛选隐藏目标时，回到无筛选的收藏，再按原有顺序翻到实例卡位。
		active_rarity_filters.clear()
		active_card_type_filters.clear()
		active_action_filters.clear()
		active_element_filters.clear()
		search_query = ""
		search_edit.text = ""
		clear_search_button.hide()
		_update_collection_filter_visuals(false)
		target = _get_acquired_card_spread(owned)
		if not from_recent: _build_collection_cards()
	if from_recent:
		current_collection_page = maxi(target, 0)
		_build_collection_cards()
		_play_collection_page_turn(previous_page, current_collection_page, previous_count, previous_slots,
			collection_card_row.get_children(), false, PAGE_TURN_SECTION_LEAVES, BookPage.RECENT)
		return true
	return target >= 0 and turn_collection_page(target, &"acquisition")


func _new_card_acquisition_entries(previous_cards: Array[OwnedCard], presented_cards: Array[OwnedCard] = []) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for owned: OwnedCard in owned_card_collection.get_cards():
		if owned not in previous_cards and owned not in presented_cards and not owned.is_temporary_equipment() and not _is_owned_card_deployed(owned):
			entries.append({"owned": owned})
	return entries


func _play_card_acquisitions(entries: Array[Dictionary], then: Callable = Callable()) -> bool:
	if entries.is_empty() or is_instance_valid(_card_acquisition): return false
	_cancel_click_carry()
	_card_acquisition = CardAcquisition.new()
	_card_acquisition.name = "CardAcquisitionPresentation"
	add_child(_card_acquisition)
	_card_acquisition.finished.connect(func():
		_card_acquisition = null
		if then.is_valid(): then.call()
		if maze_controller != null: maze_controller.show_task_hint.call_deferred())
	_card_acquisition.begin(self, entries)
	for entry: Dictionary in entries:
		var slot := _find_collection_slot_for_owned_card(entry.owned)
		if is_instance_valid(slot): slot.hide()
	return true


func _is_collection_card_arriving(owned: OwnedCard) -> bool:
	return (
		(is_instance_valid(_card_acquisition) and _card_acquisition.holds(owned))
		or (is_instance_valid(_shop_exchange_animation) and _shop_exchange_animation.holds(owned))
		or (maze_controller != null and maze_controller.event_reward_ids("card").has(owned.instance_id))
	)


func get_collection_physical_page_count(card_count: int = get_displayed_collection_cards().size()) -> int:
	if card_count == 0:
		return 1
	if is_instance_valid(lineup_workspace): return ceili(float(card_count) / 6.0)
	return mini(ceili(float(card_count) / 6.0), COLLECTION_MAX_PHYSICAL_PAGES)


func get_collection_spread_count(page_count: int = get_collection_physical_page_count()) -> int:
	# 实体页数已经按收藏上限裁过，阵容编辑器仍可展示全部模板。
	return ceili(float(page_count) / 2.0)


func toggle_recent_bookmark() -> void:
	if _escape_pause_menu.is_menu_open():
		_close_escape_pause_menu(true, true)
		return
	if _escape_pause_menu.blocks_gameplay() or _is_collection_drag_active():
		return
	_clear_page_turn_overlay()
	var previous_page := current_collection_page
	var previous_count := get_collection_physical_page_count()
	var turning := current_world_view == WorldView.COLLECTION or is_instance_valid(lineup_workspace)
	var previous_slots: Array[Node] = []
	if turning: previous_slots = _take_collection_turn_slots()
	var previous_mode := BookPage.RECENT if collection_bookmark_active else BookPage.REGULAR
	_set_recent_bookmark(not collection_bookmark_active)
	if turning:
		_play_collection_page_turn(previous_page, current_collection_page, previous_count, previous_slots,
			collection_card_row.get_children(), collection_bookmark_active, PAGE_TURN_SECTION_LEAVES, previous_mode)
	if maze_controller != null: maze_controller.show_task_hint.call_deferred()


func _set_recent_bookmark(active: bool) -> void:
	if not active:
		collection_bookmark_active = false
		current_collection_page = mini(
			_regular_collection_page_before_bookmark,
			get_collection_spread_count() - 1
		)
	else:
		_regular_collection_page_before_bookmark = current_collection_page
		collection_bookmark_active = true
		current_collection_page = 0
	_build_collection_cards()


func _update_collection_book_mode_visuals() -> void:
	var mode := BookPage.MENU if _escape_menu_pause_requested else BookPage.RECENT if collection_bookmark_active else BookPage.REGULAR
	var show_recent := mode == BookPage.RECENT
	regular_pages_art.visible = not show_recent
	recent_left_page_art.visible = show_recent
	recent_right_page_art.visible = show_recent
	CollectionPageCurl.stack_bookmarks([recent_bookmark_button, menu_bookmark_button], _bookmark_for_page(mode), BOOKMARK_REST_Z, BOOKMARK_PAGE_Z)
	_collection_book.sync_bookmarks()
	_update_page_number_labels()


func _bookmark_for_page(mode: BookPage) -> TextureButton:
	match mode:
		BookPage.RECENT: return recent_bookmark_button
		BookPage.MENU: return menu_bookmark_button
	return null


func _update_page_number_labels() -> void:
	if _escape_menu_pause_requested:
		left_page_number_label.hide()
		right_page_number_label.hide()
		return
	if collection_bookmark_active:
		if is_instance_valid(lineup_workspace):
			left_page_number_label.hide()
			right_page_number_label.hide()
			return
		# 基础数值字体只包含数字；“最近”页继续使用界面字体，避免中文缺字。
		left_page_number_label.remove_theme_font_override("font")
		right_page_number_label.remove_theme_font_override("font")
		left_page_number_label.remove_theme_font_size_override("font_size")
		right_page_number_label.remove_theme_font_size_override("font_size")
		left_page_number_label.text = "最近 1"
		right_page_number_label.text = "最近 2"
		left_page_number_label.visible = true
		right_page_number_label.visible = true
		return
	var physical_page_count := get_collection_physical_page_count()
	var left_page_number := current_collection_page * 2 + 1
	var right_page_number := left_page_number + 1
	_apply_page_number_font(left_page_number_label)
	_apply_page_number_font(right_page_number_label)
	left_page_number_label.text = str(left_page_number)
	right_page_number_label.text = str(right_page_number)
	left_page_number_label.visible = left_page_number <= physical_page_count
	right_page_number_label.visible = right_page_number <= physical_page_count


func _record_recently_returned_card(card_data: CardData, owned_card: OwnedCard = null) -> void:
	if card_data == null or is_instance_valid(lineup_workspace):
		return
	if owned_card != null:
		card_data = owned_card.card_data
	if owned_card == null:
		for candidate: OwnedCard in owned_card_collection.get_cards():
			if candidate.card_data == card_data:
				owned_card = candidate
				break
	var old_index := recently_returned_owned_cards.find(owned_card) if owned_card != null else recently_returned_cards.find(card_data)
	if old_index >= 0:
		recently_returned_cards.remove_at(old_index)
		if old_index < recently_returned_owned_cards.size():
			recently_returned_owned_cards.remove_at(old_index)
	recently_returned_cards.push_front(card_data)
	recently_returned_owned_cards.push_front(owned_card)
	if recently_returned_cards.size() > RECENT_CARDS_LIMIT:
		recently_returned_cards.resize(RECENT_CARDS_LIMIT)
		recently_returned_owned_cards.resize(mini(recently_returned_owned_cards.size(), RECENT_CARDS_LIMIT))
	_play_recent_bookmark_shake()


func _play_recent_bookmark_shake() -> void:
	if not is_instance_valid(recent_bookmark_button):
		return
	if _recent_bookmark_shake_tween != null and _recent_bookmark_shake_tween.is_valid():
		_recent_bookmark_shake_tween.kill()
	recent_bookmark_button.rotation = 0.0
	var angle := deg_to_rad(RECENT_BOOKMARK_SHAKE_ANGLE)
	_recent_bookmark_shake_tween = create_tween()
	_collection_book.track_bookmark_shake(_recent_bookmark_shake_tween)
	_recent_bookmark_shake_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_recent_bookmark_shake_tween.tween_property(
		recent_bookmark_button,
		"rotation",
		-angle,
		RECENT_BOOKMARK_SHAKE_STEP_DURATION
	)
	_recent_bookmark_shake_tween.tween_property(
		recent_bookmark_button,
		"rotation",
		angle,
		RECENT_BOOKMARK_SHAKE_STEP_DURATION * 2.0
	)
	_recent_bookmark_shake_tween.tween_property(
		recent_bookmark_button,
		"rotation",
		0.0,
		RECENT_BOOKMARK_SHAKE_STEP_DURATION
	)


func is_recent_bookmark_shaking() -> bool:
	return (
		_recent_bookmark_shake_tween != null
		and _recent_bookmark_shake_tween.is_valid()
		and _recent_bookmark_shake_tween.is_running()
	)


func turn_collection_page(page: int, method: StringName = &"direct") -> bool:
	if _is_collection_drag_active() or collection_bookmark_active or is_page_turning():
		return false
	var profile_started_usec := Time.get_ticks_usec() if _battle_performance_trace_enabled else 0
	var filtered := get_displayed_collection_cards()
	var page_count := get_collection_physical_page_count(filtered.size())
	var target := clampi(page, 0, get_collection_spread_count(page_count) - 1)
	if target == current_collection_page:
		return false
	var previous_page := current_collection_page
	var previous_slots := _take_collection_turn_slots()
	current_collection_page = target
	last_page_turn_method = method
	# 目标卡直接放到翻页纸面，落平后才接入可交互层。
	var targets: Array[Node]
	if is_instance_valid(lineup_workspace):
		# 编辑桌在翻页时还要回填已上场的模板、同步托盘。
		_build_collection_cards()
		targets = collection_card_row.get_children()
	else:
		targets = _collection_spread_slots(filtered, {}, true)
		_plan_collection_pages(filtered, target - previous_page, previous_slots)
	_play_collection_page_turn(previous_page, target, page_count, previous_slots, targets, target > previous_page)
	if profile_started_usec > 0:
		_battle_trace_page_turn_usec += Time.get_ticks_usec() - profile_started_usec
	return true


func _take_collection_turn_slots() -> Array[Node]:
	# 先从实时层取出真实卡位，当前页重建时才不会释放它们。
	var slots := collection_card_row.get_children()
	for slot: Node in slots:
		collection_card_row.remove_child(slot)
	return slots


func _play_collection_page_turn(
	previous_page: int,
	target_page: int,
	previous_page_count: int,
	previous_slots: Array[Node],
	target_slots: Array[Node],
	turns_forward: bool,
	leaf_count: int = 1,
	previous_mode: BookPage = BookPage.REGULAR,
	on_finished: Callable = Callable()
) -> void:
	var moving_side := 1 if turns_forward else 0
	var stationary_side := 1 - moving_side
	var target_mode := BookPage.MENU if _escape_menu_pause_requested else BookPage.RECENT if collection_bookmark_active else BookPage.REGULAR
	# 只有分类、最近归还与菜单会切换内容，普通翻页共用同一份筛选结果。
	var target_page_count := previous_page_count if leaf_count == 1 else get_collection_physical_page_count()
	var book := get_node("%BookPanel") as Control
	var overlay := Control.new()
	overlay.name = "PageTurnOverlay"
	overlay.size = book.size
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.z_index = 60
	overlay.set_meta("direction", 1 if turns_forward else -1)
	overlay.set_meta("on_finished", on_finished)
	book.add_child(overlay)
	_page_turn_overlay = overlay
	# 暂停书共用收藏当前卡位。翻到菜单时先把卡位画在旧纸面上，结束后归还并隐藏。
	overlay.set_meta("target_slots", previous_slots if target_mode == BookPage.MENU else target_slots)

	var old_fixed := _create_page_turn_snapshot(stationary_side, previous_page, previous_page_count, previous_mode)
	old_fixed.name = "StaticOldPage"
	overlay.add_child(old_fixed)
	_move_collection_slots_to_turn_page(previous_slots, stationary_side, old_fixed)
	var new_fixed := _create_page_turn_snapshot(moving_side, target_page, target_page_count, target_mode)
	new_fixed.name = "StaticTargetPage"
	overlay.add_child(new_fixed)
	_move_collection_slots_to_turn_page(target_slots, moving_side, new_fixed)

	var front := _create_page_turn_snapshot(moving_side, previous_page, previous_page_count, previous_mode)
	front.name = "FrontFace"
	_move_collection_slots_to_turn_page(previous_slots, moving_side, front)
	var back := _create_page_turn_snapshot(stationary_side, target_page, target_page_count, target_mode)
	back.name = "BackFace"
	_move_collection_slots_to_turn_page(target_slots, stationary_side, back)
	var menu_spread: SubViewport
	if previous_mode == BookPage.MENU or target_mode == BookPage.MENU:
		var book_on_screen := book.get_global_transform_with_canvas().origin
		var paper_rect := Rect2(book_on_screen + COLLECTION_LEFT_PAGE_POSITION, COLLECTION_PAGE_SIZE * Vector2(2, 1))
		menu_spread = _escape_pause_menu.capture_menu_spread(paper_rect)
		if target_mode == BookPage.MENU:
			_add_menu_page_texture(new_fixed, moving_side, menu_spread)
			_add_menu_page_texture(back, stationary_side, menu_spread)
		else:
			_add_menu_page_texture(old_fixed, stationary_side, menu_spread)
			_add_menu_page_texture(front, moving_side, menu_spread)

	var moving_page := CollectionPageCurl.mount(
		overlay, COLLECTION_RIGHT_PAGE_POSITION, front, back, turns_forward, leaf_count,
		_get_regular_page_texture(moving_side), _get_regular_page_texture(stationary_side), menu_spread
	)
	if previous_mode != target_mode:
		# 静止右页的书签压在本页上。随卷页更换的书签由活动右页逐步露出。
		var stationary_bookmark := _bookmark_for_page(target_mode if turns_forward else previous_mode)
		moving_page.right_bookmark = _bookmark_for_page(previous_mode if turns_forward else target_mode)
		for bookmark: TextureButton in [recent_bookmark_button, menu_bookmark_button]:
			_move_bookmark_to(bookmark, overlay)
		CollectionPageCurl.stack_bookmarks([recent_bookmark_button, menu_bookmark_button], stationary_bookmark,
			BOOKMARK_REST_Z - overlay.z_index, BOOKMARK_PAGE_Z)
	_collection_book.turn_pages(moving_page)
	collection_card_row.visible = false
	left_page_number_label.visible = false
	right_page_number_label.visible = false

	var seconds := PAGE_TURN_SECTION_DURATION if leaf_count > 1 else PAGE_TURN_DURATION
	_page_tween = moving_page.animate(self, _finish_page_turn_overlay, seconds)


func _add_menu_page_texture(page: Control, page_side: int, spread: SubViewport) -> void:
	var slice := AtlasTexture.new()
	slice.atlas = spread.get_texture()
	slice.region = Rect2(Vector2(COLLECTION_PAGE_SIZE.x * page_side, 0), COLLECTION_PAGE_SIZE)
	var content := TextureRect.new()
	content.name = "PausePageContent"
	content.texture = slice
	content.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(content)


func _move_collection_slots_to_turn_page(
	slots: Array[Node], page_side: int, page: Control
) -> void:
	var layer := page.get_node("CardLayer") as Control
	for index: int in range(page_side * 6, mini(page_side * 6 + 6, slots.size())):
		var slot := slots[index] as Control
		slot.set_meta("page_turn_position", slot.position)
		if slot.get_parent() != null:
			slot.get_parent().remove_child(slot)
		layer.add_child(slot)
		slot.position = COLLECTION_VIEWPORT_POSITION + _collection_slot_position(index) - page.position
		if slot.get_child_count() > 0:
			var view := slot.get_child(0) as CardView
			view.configure_drag_source(false)
			view.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _get_regular_page_texture(page_side: int) -> Texture2D:
	return (
		COLLECTION_LEFT_PAGE_FRONT_TEXTURE
		if page_side == 0
		else COLLECTION_RIGHT_PAGE_FRONT_TEXTURE
	)


func _create_page_turn_snapshot(page_side: int, page_index: int, physical_page_count: int, mode: BookPage) -> Control:
	var page := Control.new()
	page.position = COLLECTION_LEFT_PAGE_POSITION if page_side == 0 else COLLECTION_RIGHT_PAGE_POSITION
	page.size = COLLECTION_PAGE_SIZE
	page.clip_contents = true
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var physical_page := page_index * 2 + page_side + 1
	var art := TextureRect.new()
	art.name = "PageArt"
	if mode == BookPage.RECENT:
		art.texture = RECENT_CARDS_LEFT_PAGE_TEXTURE if page_side == 0 else RECENT_CARDS_RIGHT_PAGE_TEXTURE
	else:
		art.texture = _get_regular_page_texture(page_side)
	art.size = COLLECTION_PAGE_SIZE
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(art)
	var card_layer := Control.new()
	card_layer.name = "CardLayer"
	card_layer.size = COLLECTION_PAGE_SIZE
	card_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(card_layer)
	var page_number := _create_page_turn_number(page_side, physical_page, page.position)
	page_number.visible = mode == BookPage.RECENT or (mode == BookPage.REGULAR and physical_page <= physical_page_count)
	if mode == BookPage.RECENT:
		page_number.remove_theme_font_override("font")
		page_number.text = "最近 %d" % (page_side + 1)
	page.add_child(page_number)
	return page


func _create_page_turn_number(
	page_side: int,
	physical_page: int,
	page_position: Vector2
) -> Label:
	var number_position := (
		LEFT_PAGE_NUMBER_POSITION
		if page_side == 0
		else RIGHT_PAGE_NUMBER_POSITION
	)
	var label := _make_label(
		str(physical_page),
		number_position - page_position,
		PAGE_NUMBER_SIZE
	)
	label.name = "PageNumberLabel"
	label.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_LEFT
		if page_side == 0
		else HORIZONTAL_ALIGNMENT_RIGHT
	)
	label.z_index = 30
	_apply_page_number_font(label)
	return label


func _apply_page_number_font(label: Label) -> void:
	label.add_theme_font_override("font", PAGE_NUMBER_FONT)
	label.add_theme_font_size_override("font_size", PAGE_NUMBER_FONT_SIZE)


func _clear_page_turn_overlay() -> void:
	if _page_tween != null and _page_tween.is_valid() and _page_tween.is_running():
		_page_tween.kill()
	_finish_page_turn_overlay()


func _finish_page_turn_overlay() -> void:
	var on_finished: Callable
	if is_instance_valid(_page_turn_overlay):
		on_finished = _page_turn_overlay.get_meta("on_finished")
		# 包括被中途取消的翻页；先收回目标卡面，再销毁旧纸面。
		for slot: Control in _page_turn_overlay.get_meta("target_slots", []):
			slot.get_parent().remove_child(slot)
			collection_card_row.add_child(slot)
			slot.position = slot.get_meta("page_turn_position")
			slot.remove_meta("page_turn_position")
			if slot.get_child_count() > 0:
				var view := slot.get_child(0) as CardView
				var ghost := bool(slot.get_meta("is_deployed_ghost", false))
				view.mouse_filter = Control.MOUSE_FILTER_IGNORE if ghost else Control.MOUSE_FILTER_STOP
				view.configure_drag_source(current_phase == GamePhase.PREPARE and not ghost, &"collection", null, slot)
		var overlay_parent := _page_turn_overlay.get_parent()
		_escape_pause_menu.restore_captured_menu()
		if recent_bookmark_button.get_parent() == _page_turn_overlay:
			var section := overlay_parent.get_parent() as Control
			_move_bookmark_to(recent_bookmark_button, section)
			_move_bookmark_to(menu_bookmark_button, section)
			_update_collection_book_mode_visuals()
		if overlay_parent != null:
			overlay_parent.remove_child(_page_turn_overlay)
		_adjacent_pages.collect_previous()
		_page_turn_overlay.queue_free()
	_page_turn_overlay = null
	_page_tween = null
	if is_instance_valid(collection_card_row):
		collection_card_row.visible = not _escape_menu_pause_requested
	if is_instance_valid(left_page_number_label) and is_instance_valid(right_page_number_label):
		_update_page_number_labels()
	if on_finished.is_valid(): on_finished.call()


func is_page_turning() -> bool:
	return is_instance_valid(_page_turn_overlay)


func _on_book_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var button := (event as InputEventMouseButton).button_index
		if button == MOUSE_BUTTON_WHEEL_UP:
			turn_collection_page(current_collection_page - 1, &"wheel")
		elif button == MOUSE_BUTTON_WHEEL_DOWN:
			turn_collection_page(current_collection_page + 1, &"wheel")


func _is_collection_drag_active() -> bool:
	return not _click_carry_data.is_empty() or get_viewport().gui_is_dragging()


func _on_card_art_tuner_button_pressed() -> void:
	_cancel_click_carry()
	var display_shell := get_tree().get_first_node_in_group(&"game_display_shell")
	if (
		is_instance_valid(display_shell)
		and display_shell.is_ancestor_of(self)
		and display_shell.has_method("open_card_art_tuner")
	):
		change_screen(Callable(display_shell, "open_card_art_tuner"), true)
		return
	preload("res://scripts/ui/screen_transition.gd").change_scene(get_tree(), "res://scenes/tools/CardArtTuner.tscn")


func _on_battle_lab_button_pressed() -> void:
	_cancel_click_carry()
	var display_shell := get_tree().get_first_node_in_group(&"game_display_shell")
	if (
		is_instance_valid(display_shell)
		and display_shell.is_ancestor_of(self)
		and display_shell.has_method("open_battle_lab")
	):
		change_screen(Callable(display_shell, "open_battle_lab"), true)
		return
	preload("res://scripts/ui/screen_transition.gd").change_scene(get_tree(), "res://scenes/tools/BattleLab.tscn")


func _on_attack_effect_lab_button_pressed() -> void:
	_cancel_click_carry()
	var display_shell := get_tree().get_first_node_in_group(&"game_display_shell")
	if (
		is_instance_valid(display_shell)
		and display_shell.is_ancestor_of(self)
		and display_shell.has_method("open_attack_effect_lab")
	):
		change_screen(Callable(display_shell, "open_attack_effect_lab"), true)
		return
	preload("res://scripts/ui/screen_transition.gd").change_scene(get_tree(), "res://scenes/tools/AttackEffectLab.tscn")


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_DRAG_BEGIN:
		var drag_data: Variant = get_viewport().gui_get_drag_data()
		if drag_data is Dictionary:
			_update_inspection_fusion_feedback(drag_data)
			if is_instance_valid(_toolbox_overlay):
				_update_event_sticker_preview(drag_data, CrtProjection.viewport_mouse(get_viewport()))
		if (
			drag_data is Dictionary
			and _is_card_carry_drag(drag_data as Dictionary)
		):
			_native_carry_data = (drag_data as Dictionary).duplicate()
			_set_resource_trays_carry_active(true)
			_native_carry_update_frame = -1
			_native_carry_update_pointer = Vector2.INF
			_native_carry_pointer = CrtProjection.viewport_mouse(get_viewport())
			_update_card_carry_target.call_deferred(
				_native_carry_pointer,
				_native_carry_data
			)
	elif what == NOTIFICATION_DRAG_END:
		_update_inspection_fusion_feedback({})
		_queue_run_diagnostic()
		var failed_indicator_drag := _native_carry_data
		_native_carry_data = {}
		_set_resource_trays_carry_active(false)
		_native_carry_update_frame = -1
		_native_carry_update_pointer = Vector2.INF
		_native_carry_last_target = {}
		_clear_click_drop_feedback(false)
		if (
			not failed_indicator_drag.is_empty()
			and failed_indicator_drag.get("kind") == &"equipment_indicator"
			and not get_viewport().gui_is_drag_successful()
		):
			var drag_visual_value: Variant = failed_indicator_drag.get("drag_visual")
			var drag_visual: CardDragPreview
			if is_instance_valid(drag_visual_value) and drag_visual_value is CardDragPreview:
				drag_visual = drag_visual_value as CardDragPreview
			var preview_offset: Vector2 = failed_indicator_drag.get(
				"drag_visual_offset",
				failed_indicator_drag.get("preview_offset", Vector2.ZERO)
			)
			var return_global_position := (
				drag_visual.get_equipment_indicator_visual_global_center()
				if is_instance_valid(drag_visual)
				else CrtProjection.viewport_mouse(get_viewport()) - preview_offset
			)
			_return_failed_equipment_indicator_drag.call_deferred(
				failed_indicator_drag,
				return_global_position
			)


func _process(delta: float) -> void:
	if not get_tree().paused:
		_keyword_fx.advance(delta * (battle_controller.battle_speed_multiplier if current_phase == GamePhase.BATTLE else 1.0))
	_update_rune_teachings()
	_update_drag_world_view(delta)
	_update_tabletop_park_button()
	_sync_fire_burn_visuals()
	if is_instance_valid(_card_pack_opening) and is_instance_valid(_inspection_surface) and is_instance_valid(_inspection_card_view):
		_inspection_surface.tilt_locked = _card_pack_opening.phase != CardPackOpeningScript.Phase.INSPECTING or _rune_scraper_mode or not _click_carry_data.is_empty() or get_viewport().gui_is_dragging() or _inspection_placement_in_progress or is_instance_valid(_emblem_fusion_overlay)
	if _rune_scraper_mode and is_instance_valid(_rune_scraper_visual):
		var pointer := gamepad_scraper_position if gamepad_scraper_position.is_finite() else CrtProjection.canvas_mouse(self)
		_rune_scraper_visual.global_position = pointer - RuneStickerStyle.get_scraper_hit_point() * _rune_scraper_visual.scale
	# 接收层偶尔漏发 mouse_exited；以最近收到的鼠标坐标逐帧统一确定拖拽目标。
	if (
		not _native_carry_data.is_empty()
		and _is_card_carry_drag(_native_carry_data)
		and get_viewport().gui_is_dragging()
	):
		var live_drag_data: Variant = get_viewport().gui_get_drag_data()
		if live_drag_data is Dictionary:
			_native_carry_data["drag_visual"] = (live_drag_data as Dictionary).get("drag_visual")
		_update_card_carry_target(
			_native_carry_pointer,
			_native_carry_data
		)
	_record_battle_performance_frame(delta)


func _unhandled_input(event: InputEvent) -> void:
	if _rune_scraper_mode and _is_rune_scraper_input_blocked():
		_rune_scrape_button_held = false
		_end_rune_scrape_stroke()


func _task_dialogue_blocks_input() -> bool:
	var hint := get_node_or_null("TaskHint")
	return (is_instance_valid(hint) and hint.blocks_gameplay()) or (maze_controller != null and maze_controller._trial_robot_landing)


func _input(event: InputEvent) -> void:
	if is_instance_valid(battle_reward_chest): return
	if is_instance_valid(lineup_workspace):
		if not is_visible_in_tree(): return
		if lineup_workspace.shape_is_open():
			if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
				lineup_workspace.cancel_shape()
				get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and get_viewport().gui_is_dragging():
			# 在松手坐标提交编辑桌资源，六边格命中不依赖拖拽预览停留的位置。
			var drag_data: Variant = get_viewport().gui_get_drag_data()
			if drag_data is Dictionary and drag_data.get("card_data") is CardData and drag_data.card_data.card_type == CardData.CardType.RESOURCE:
				var resource_tray := _find_resource_tray_at(event.position)
				if resource_tray == null: return
				var resolution: Dictionary = resource_tray.resolve_drop(event.position, drag_data)
				if resolution.get("valid", false) and _commit_resource_preparation_drop(drag_data, resolution, resource_tray.side):
					get_viewport().gui_cancel_drag()
					get_viewport().set_input_as_handled()
					return
	if is_instance_valid(_card_acquisition) and _card_acquisition.handle_input(event):
		get_viewport().set_input_as_handled()
		return
	if _task_dialogue_blocks_input(): return
	if _escape_pause_menu.blocks_gameplay(): return
	if current_phase != GamePhase.BATTLE and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		var focused := get_viewport().gui_get_focus_owner()
		if not (focused is LineEdit or focused is TextEdit) and not _escape_menu_pause_requested and not is_instance_valid(_inspection_overlay) and not is_instance_valid(get_node_or_null("TaskHint")) and _can_park_tabletop_panels():
			_park_tabletop_panels()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			_record_run_diagnostic("pointer_down" if button.pressed else "pointer_up", {"button": button.button_index, "position": [button.position.x, button.position.y], "click_carry": not _click_carry_data.is_empty(), "native_drag": not _native_carry_data.is_empty(), "scraping": _rune_scraper_mode}, true)
			_queue_run_diagnostic()
	if (
		_rune_scraper_mode
		and event is InputEventKey
		and (event as InputEventKey).pressed
		and not (event as InputEventKey).echo
		and (event as InputEventKey).keycode == KEY_ESCAPE
	):
		_finish_rune_scraper_mode()
		get_viewport().set_input_as_handled()
		return
	if _rune_scraper_mode:
		if _is_rune_scraper_input_blocked():
			_rune_scrape_button_held = false
			_end_rune_scrape_stroke()
		elif event is InputEventMouseButton:
			var scrape_button := event as InputEventMouseButton
			if scrape_button.button_index == MOUSE_BUTTON_RIGHT and scrape_button.pressed:
				_finish_rune_scraper_mode()
				get_viewport().set_input_as_handled()
				return
			if scrape_button.button_index == MOUSE_BUTTON_LEFT:
				set_rune_scrape_pressed(scrape_button.pressed, scrape_button.position)
				get_viewport().set_input_as_handled()
				return
		elif event is InputEventMouseMotion and _rune_scrape_button_held:
			_update_rune_scrape_stroke((event as InputEventMouseMotion).position, _rune_scraper_drag_data)
			get_viewport().set_input_as_handled()
			return
	if (
		event is InputEventKey
		and (event as InputEventKey).pressed
		and not (event as InputEventKey).echo
		and (event as InputEventKey).keycode == KEY_F2
		and is_instance_valid(_developer_console)
	):
		if not _developer_console.visible and is_instance_valid(_shop_pack_payment): _shop_pack_payment.return_payment()
		_developer_console.set_open(not _developer_console.visible)
		get_viewport().set_input_as_handled()
		return
	if (
		_battle_performance_trace_enabled
		and event is InputEventKey
		and (event as InputEventKey).pressed
		and not (event as InputEventKey).echo
		and (event as InputEventKey).keycode == KEY_F10
	):
		_write_battle_performance_trace()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB and not event.shift_pressed and not event.ctrl_pressed and not event.alt_pressed and not event.meta_pressed:
		if (lineup_workspace.toggle_view() if is_instance_valid(lineup_workspace) else try_switch_world_view()):
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseMotion and not _native_carry_data.is_empty():
		_native_carry_pointer = (event as InputEventMouseMotion).position
		_update_card_carry_target(
			_native_carry_pointer,
			_native_carry_data
		)
	elif event is InputEventMouseMotion and is_instance_valid(_toolbox_overlay) and get_viewport().gui_is_dragging():
		var drag_data: Variant = get_viewport().gui_get_drag_data()
		if drag_data is Dictionary: _update_event_sticker_preview(drag_data, event.position)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and _native_carry_data.get("kind") == &"equipment_indicator":
		get_viewport().gui_cancel_drag()
		get_viewport().set_input_as_handled()
		return
	if _click_carry_data.is_empty():
		return

	if event is InputEventMouseMotion:
		var motion_event := event as InputEventMouseMotion
		_update_click_carry(motion_event.position)
	elif event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.pressed and mouse_event.button_index == MOUSE_BUTTON_LEFT:
			_commit_click_carry(mouse_event.position)
			get_viewport().set_input_as_handled()
		elif (
			mouse_event.pressed
			and mouse_event.button_index == MOUSE_BUTTON_RIGHT
		):
			_cancel_click_carry()
			get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and key_event.keycode == KEY_ESCAPE:
			_cancel_click_carry()
			get_viewport().set_input_as_handled()


func _set_equipment_drag_visual_mode(
	drag_data: Dictionary,
	enabled: bool
) -> void:
	if drag_data.get("kind") not in [&"equipment_card", &"equipment_indicator"]:
		return
	var drag_visual_value: Variant = drag_data.get("drag_visual")
	if is_instance_valid(drag_visual_value) and drag_visual_value is CardDragPreview:
		(drag_visual_value as CardDragPreview).set_equipment_indicator_mode(enabled)


func _set_spell_preparation_drag_visual_mode(
	drag_data: Dictionary,
	enabled: bool
) -> void:
	var drag_visual_value: Variant = drag_data.get("drag_visual")
	if is_instance_valid(drag_visual_value) and drag_visual_value is CardDragPreview:
		(drag_visual_value as CardDragPreview).set_spell_preparation_icon_mode(enabled)


func _is_card_carry_drag(drag_data: Dictionary) -> bool:
	return (
		drag_data.get("source_type") in [&"board", &"collection", &"spell_preparation", &"resource_preparation", &"card_service"]
		and drag_data.get("kind") in [
		&"card",
		&"squad",
		&"equipment_card",
		&"equipment_indicator",
		]
	)


func _update_card_carry_target(
	pointer_global_position: Vector2,
	drag_data: Dictionary
) -> Dictionary:
	# 点击携带在外层计时；原生长按拖动此前漏采，这里补齐同一落点路径。
	if not _battle_performance_trace_enabled or _native_carry_data.is_empty():
		return _update_card_carry_target_impl(pointer_global_position, drag_data)
	var began := Time.get_ticks_usec()
	var target := _update_card_carry_target_impl(pointer_global_position, drag_data)
	_battle_trace_drag_preview_usec += Time.get_ticks_usec() - began
	return target


func _update_card_carry_target_impl(
	pointer_global_position: Vector2,
	drag_data: Dictionary
) -> Dictionary:
	var spell_tray := _editable_spell_tray()
	var editable_rows := _editable_battlefield_rows()
	if is_instance_valid(_click_carry_preview):
		_click_carry_preview.global_position = pointer_global_position
	if drag_data.has("drag_visual") and not is_instance_valid(drag_data["drag_visual"]):
		drag_data.erase("drag_visual")
	var is_native_drag := (
		not _native_carry_data.is_empty()
		and _is_card_carry_drag(drag_data)
	)
	if is_native_drag:
		var frame := Engine.get_process_frames()
		if (
			frame == _native_carry_update_frame
			and pointer_global_position.is_equal_approx(_native_carry_update_pointer)
		):
			return _native_carry_last_target
		_native_carry_update_frame = frame
		_native_carry_update_pointer = pointer_global_position
	for row: BattlefieldRow in editable_rows:
		row.update_stack_target_feedback_global(pointer_global_position, drag_data)

	if maze_controller != null and maze_controller.is_enhancement_drop_at(pointer_global_position):
		for row: BattlefieldRow in editable_rows:
			row.clear_drop_preview(false)
		return {"enhancement": true, "accepted": maze_controller.can_select_enhancement_card(drag_data)}
	for index: int in _shop_exchange_slots.size():
		var slot := _shop_exchange_slots[index]
		if slot.is_visible_in_tree() and slot.get_global_rect().has_point(pointer_global_position):
			for row: BattlefieldRow in editable_rows: row.clear_drop_preview(false)
			return {"exchange_slot": index, "accepted": _can_select_exchange_card(drag_data, index)}
	if is_instance_valid(_shop_service_slot) and _shop_service_slot.is_visible_in_tree() and _shop_service_slot.get_global_rect().has_point(pointer_global_position):
		for row: BattlefieldRow in editable_rows:
			row.clear_drop_preview(false)
		return {"shop_service": true, "accepted": _can_select_shop_service_card(drag_data)}
	if drag_data.get("source_type") == &"card_service" and not drag_data.source_slot.allow_deployment:
		return {"collection": true, "accepted": pointer_global_position.y >= 351.0}
	var target := {"row": null, "collection": false, "spell_preparation": false, "resource_tray": null, "resource_resolution": {}, "accepted": false}
	if _is_card_service_active():
		_clear_click_drop_feedback(false)
		return {"collection": true, "accepted": collection_drop_zone.get_global_rect().has_point(pointer_global_position)}
	var resource_tray := _find_resource_tray_at(pointer_global_position)
	if resource_tray != null:
		for row: BattlefieldRow in editable_rows: row.clear_drop_preview(false)
		collection_drop_zone.clear_drop_preview()
		if is_instance_valid(spell_tray): spell_tray.call("_clear_insertion_preview")
		target["resource_tray"] = resource_tray
		var resolution: Dictionary = resource_tray.update_preview(pointer_global_position, drag_data)
		var puzzle_preview := drag_data.get("drag_visual") as CardDragPreview
		var puzzle_card := drag_data.get("owned_card") as OwnedCard
		if puzzle_preview != null and puzzle_card != null and resolution.has("grab_cell"):
			puzzle_preview.set_resource_puzzle_mode(puzzle_card, resolution.grab_cell, resolution.grab_pixel_offset)
		target["resource_resolution"] = resolution
		target["accepted"] = bool(resolution.get("valid", false))
		if is_native_drag: _native_carry_last_target = target
		return target
	var editable_resource_tray := player_resource_tray as ResourcePreparationTray
	if is_instance_valid(lineup_workspace): editable_resource_tray = lineup_workspace.active_resource_tray()
	if is_instance_valid(editable_resource_tray): editable_resource_tray.clear_preview()
	var departing_preview: Variant = drag_data.get("drag_visual")
	if is_instance_valid(departing_preview) and departing_preview.has_method("set_resource_puzzle_mode"):
		departing_preview.set_resource_puzzle_mode(null)
	if (
		is_instance_valid(spell_tray)
		and spell_tray.is_drop_position_global(pointer_global_position, drag_data)
	):
		for row: BattlefieldRow in editable_rows:
			row.clear_drop_preview(false)
		collection_drop_zone.clear_drop_preview()
		target["spell_preparation"] = true
		var tray_local := spell_tray.get_global_transform_with_canvas().affine_inverse() * pointer_global_position
		target["accepted"] = spell_tray.call("_can_drop_data", tray_local, drag_data)
		_set_spell_preparation_drag_visual_mode(drag_data, bool(target["accepted"]))
		if is_native_drag:
			_native_carry_last_target = target
		return target
	if is_instance_valid(spell_tray):
		spell_tray.call("_clear_insertion_preview")
	var drop_point: Vector2 = spell_tray.drop_global_position(pointer_global_position, drag_data)
	var target_row := _find_board_row_at(drop_point)
	if target_row != null:
		for row: BattlefieldRow in editable_rows:
			if row != target_row:
				row.clear_drop_preview(false)
		collection_drop_zone.clear_drop_preview()
		target["row"] = target_row
		target["accepted"] = target_row.preview_card_drop(
			_to_row_drop_position(target_row, pointer_global_position),
			drag_data
		)
	elif collection_drop_zone.get_global_rect().has_point(drop_point):
		for row: BattlefieldRow in editable_rows: row.clear_drop_preview(false)
		target["collection"] = true
		target["accepted"] = collection_drop_zone.preview_card_drop(
			pointer_global_position,
			drag_data
		)
	else:
		_clear_click_drop_feedback(false)
	if drag_data.get("kind") in [&"equipment_card", &"equipment_indicator"]:
		_set_equipment_drag_visual_mode(
			drag_data,
			target.get("row") != null and bool(target.get("accepted", false))
		)
	_set_spell_preparation_drag_visual_mode(
		drag_data,
		bool(target.get("spell_preparation", false)) and bool(target.get("accepted", false))
	)
	if is_native_drag:
		_native_carry_last_target = target
	return target


func can_gamepad_start_battle() -> bool:
	return (
		_can_switch_world_view()
		and current_phase == GamePhase.PREPARE
		and start_battle_button.is_visible_in_tree()
		and not start_battle_button.disabled
		and not ordinary_shop_open
		and not _is_collection_drag_active()
		and (maze_controller == null or maze_controller.can_start_battle())
	)


func _on_start_battle_button_pressed() -> void:
	if maze_controller != null:
		maze_controller.slide_battle_board(start_battle)
	else:
		start_battle()


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	var tray := _editable_spell_tray()
	if not data is Dictionary or not tray._is_spell_drag_data(data):
		return false
	var pointer := get_global_transform_with_canvas() * at_position
	if tray.is_drop_position_global(pointer, data):
		return tray._can_drop_data(tray.get_global_transform_with_canvas().affine_inverse() * pointer, data)
	var center: Vector2 = tray.drop_global_position(pointer, data)
	return collection_drop_zone.get_global_rect().has_point(center) and collection_drop_zone.preview_card_drop(center, data)


func _drop_data(at_position: Vector2, data: Variant) -> void:
	if not _can_drop_data(at_position, data): return
	var tray := _editable_spell_tray()
	var pointer := get_global_transform_with_canvas() * at_position
	if tray.is_drop_position_global(pointer, data):
		tray._drop_data(tray.get_global_transform_with_canvas().affine_inverse() * pointer, data)
	else:
		collection_drop_zone.commit_card_drop(tray.drop_global_position(pointer, data), data)


func start_battle(random_seed: int = -1, auto_run: bool = true) -> bool:
	if short_maze_enabled and profile_progress.run.stage != "active": return false
	if is_instance_valid(_emblem_fusion_overlay):
		return false
	if maze_controller != null and not maze_controller.can_start_battle():
		return false
	if not run_reward_state.pending_next_level_from_id.is_empty():
		play_area_label.text = "本关已经结算；请先处理奖励并进入下一关。"
		return false
	if current_phase != GamePhase.PREPARE or battle_controller == null:
		return false
	var profile_started_usec := Time.get_ticks_usec() if _battle_performance_trace_enabled else 0
	_cancel_click_carry()
	_clear_battle_presentation_for_preparation()
	_bind_owned_cards_to_player_squads()
	var resolved_seed := (
		random_seed
		if random_seed >= 0
		else clampi(roundi(battle_seed_spin.value), 0, BATTLE_SEED_MAX)
	)
	if maze_controller != null:
		resolved_seed = int(maze_controller.run.battle_path().battle_seed)
	var battle_instance_id := _take_next_battle_instance_id()
	if not is_instance_valid(lineup_workspace): _collect_progress_discoveries(profile_progress, owned_card_collection.capture_state())
	_profile_before_battle = profile_progress.capture_state()
	_battle_snapshot = _capture_battle_snapshot(battle_instance_id, resolved_seed)
	if maze_controller != null and not maze_controller.begin_battle():
		return false
	_last_battle_settlement_result.clear()
	_battle_state_slots.clear()
	_clear_battle_log(true)
	if _battle_diagnostic_recorder != null:
		_battle_diagnostic_recorder.detach()
	_battle_diagnostic_recorder = BattleDiagnosticRecorderScript.new()
	_battle_diagnostic_recorder.recording_completed.connect(
		_refresh_battle_diagnostic_export_button
	)
	_battle_diagnostic_recorder.attach(battle_controller)
	battle_export_status_label.text = ""
	battle_export_status_label.tooltip_text = ""
	_refresh_battle_diagnostic_export_button()
	_battle_generation += 1
	_completed_battle_departures.clear()
	_battle_departure_flush_queued = false
	battle_departure_count = 0
	_active_battle_departures = 0
	_pending_battle_result = BattleController.Result.NONE
	var player_formation := _build_battle_formation(front_row, &"player_front")
	player_formation.append_array(_build_battle_formation(back_row, &"player_back"))
	var enemy_formation := _build_battle_formation(enemy_front_row, &"enemy_front")
	enemy_formation.append_array(_build_battle_formation(enemy_back_row, &"enemy_back"))
	var enemy_prepared_spells: Array[OwnedCard] = []
	if maze_controller != null:
		enemy_prepared_spells.assign(maze_controller.get_enemy_prepared_spells())
	elif is_instance_valid(lineup_workspace):
		enemy_prepared_spells = _prepared_spell_instances(lineup_workspace.enemy_spell_ids)
	var battle_context := maze_controller.battle_context() if maze_controller != null else {}
	var battle_resource_layout := resource_board_state.capture_state()
	var enemy_resources := _get_deployed_resource_cards("enemy")
	var player_owned_cards := owned_card_collection.get_cards()
	if is_instance_valid(lineup_workspace):
		battle_context = lineup_workspace.trial_context
		# 先保存编辑桌快照，再用正式遭遇生成的随从和贴纸试打；返回时仍显示问号。
		enemy_formation = lineup_workspace.trial_enemy_formation
		enemy_resources = lineup_workspace.trial_enemy_resources
		player_owned_cards = lineup_workspace.get_trial_player_cards()
		battle_resource_layout = lineup_workspace.merge_trial_resource_layout(battle_resource_layout)
	current_phase = GamePhase.BATTLE
	battle_result_panel.visible = false
	_update_phase_label()
	battle_seed_spin.value = resolved_seed
	if maze_controller != null:
		if save_run_to_path(run_save_path) != OK:
			maze_controller.rollback_battle()
			_resume_battle_instance_id = battle_instance_id
			current_phase = GamePhase.PREPARE
			_update_phase_label()
			play_area_label.text = "战前保存失败，尚未开战，请重试。"
			return false
		maze_controller.award_opening_gold()
	var reward_catalog := _build_reward_card_catalog()
	var card_registry: Dictionary = {}
	for definition: CardData in reward_catalog:
		card_registry[definition.id] = definition
	var gallery_equipment_count := 0
	for id: String in profile_progress.profile.discoveries.cards:
		var definition := card_registry.get(StringName(id)) as CardData
		if definition != null and definition.card_type == CardData.CardType.EQUIPMENT:
			gallery_equipment_count += 1
	battle_controller.start_battle(
		player_formation,
		enemy_formation,
		resolved_seed,
		auto_run,
		battle_instance_id,
		_get_prepared_spell_instances(),
		enemy_prepared_spells,
		_get_deployed_resource_cards("player"),
		enemy_resources,
		reward_catalog,
		player_owned_cards,
		battle_context,
		{"frost_summons": profile_progress.run.get("frost_summons", 0), "ally_deaths": profile_progress.run.get("ally_deaths", 0), "gallery_equipment_count": gallery_equipment_count, "player_enabled_packs": profile_progress.run.get("enabled_unlocks", {}).get("packs", []), "player_sticker_unlocks": ordinary_shop_service.config.get("sticker_unlocks", {}), "held_stickers": _get_all_held_stickers(), "player_gold": run_reward_state.gold, "mining_totals": run_reward_state.mining_totals.duplicate(), "resource_board": battle_resource_layout, "card_registry": card_registry}
	)
	_update_battle_timer()
	_on_battle_states_changed()
	if maze_controller != null: maze_controller.on_battle_started()
	if battle_controller.current_result == BattleController.Result.NONE:
		play_area_label.text = "自动战斗开始：同冷却同时发射，弹道命中时结算"
	if profile_started_usec > 0:
		_battle_trace_start_usec += Time.get_ticks_usec() - profile_started_usec
	return true


func _get_deployed_resource_cards(side: String) -> Array[OwnedCard]:
	var result: Array[OwnedCard] = []
	var deployments: Dictionary = resource_board_state.deployments.get(side, {})
	for instance_id_value: Variant in deployments.keys():
		var instance_id := String(instance_id_value)
		var card := resource_board_state.get_level_resource(side, instance_id)
		if card == null and (side == "player" or is_instance_valid(lineup_workspace)):
			card = owned_card_collection.get_by_instance_id(StringName(instance_id))
		if card != null and card.card_data != null and card.card_data.card_type == CardData.CardType.RESOURCE:
			result.append(card)
	return result


func _clear_battle_presentation_for_preparation() -> void:
	_close_battle_reward_chest()
	_clear_fire_burn_visuals()
	# 结算统计保留到离开结算页；跨入准备或新战斗时，四排一起清除战斗临时卡面状态。
	for row: BattlefieldRow in [enemy_back_row, enemy_front_row, front_row, back_row]:
		for slot: BoardSlot in row.get_squads():
			slot.clear_battle_status(true)


func _build_reward_card_catalog() -> Array[CardData]:
	var result: Array[CardData] = []
	for card: CardData in _build_card_definition_registry().values(): result.append(card)
	result.sort_custom(func(left: CardData, right: CardData) -> bool: return String(left.id) < String(right.id))
	return result


func _on_restart_battle_button_pressed() -> void:
	restart_battle()


func restart_battle() -> bool:
	if _battle_snapshot == null or _battle_snapshot.is_empty() or battle_controller == null:
		return false
	if settlement_journal.is_committed(_battle_snapshot.battle_instance_id):
		# 已提交场次统一走下一关入口，避免留在旧关卡重新开战。
		var previous_level := resource_board_state.level_id
		current_phase = GamePhase.PREPARE
		_on_continue_next_level_pressed()
		return resource_board_state.level_id != previous_level
	if not _profile_before_battle.is_empty(): profile_progress.restore_state(_profile_before_battle)
	_close_card_inspection(true)
	_clear_spell_cast_presentation()
	_manual_pause_requested = false
	_special_spell_pause_requested = false
	_inspection_pause_requested = false
	_sync_battle_pause_owners()
	battle_controller.clear_battle()
	_clear_battle_log()
	_battle_generation += 1
	_completed_battle_departures.clear()
	_battle_departure_flush_queued = false
	_active_battle_departures = 0
	_pending_battle_result = BattleController.Result.NONE
	_last_battle_settlement_result.clear()
	_clear_battle_presentation_for_preparation()
	_restore_battle_snapshot(
		not settlement_journal.is_committed(_battle_snapshot.battle_instance_id)
	)
	_battle_state_slots.clear()
	if maze_controller != null:
		maze_controller.rollback_battle()
		_resume_battle_instance_id = _battle_snapshot.battle_instance_id
	current_phase = GamePhase.PREPARE
	battle_result_panel.visible = false
	battle_result_label.text = "战斗结算"
	battle_result_summary_label.text = "卡面：本局统计\n永久成长：无\n本场奖励：无"
	_update_battle_timer()
	_update_phase_label()
	_build_collection_cards()
	_receive_pending_ground_stickers()
	_refresh_preparation_effect_preview.call_deferred()
	play_area_label.text = "已精确恢复本次战斗开始前的阵容与准备状态"
	return true


func set_phase_for_test(phase: GamePhase) -> void:
	if phase != GamePhase.BATTLE:
		_close_card_inspection(true)
		_manual_pause_requested = false
		_special_spell_pause_requested = false
		_inspection_pause_requested = false
		_sync_battle_pause_owners()
	_cancel_click_carry()
	if battle_controller != null and phase != GamePhase.BATTLE:
		battle_controller.stop_battle()
	current_phase = phase
	_update_phase_label()
	if current_phase == GamePhase.PREPARE:
		_refresh_preparation_effect_preview.call_deferred()


func _exit_tree() -> void:
	if _developer_event_test != null: _developer_event_test.discard()
	if _rune_scraper_mode:
		Input.mouse_mode = _rune_scraper_previous_mouse_mode
	_clear_spell_cast_presentation()
	if is_instance_valid(battle_controller):
		battle_controller.clear_battle()
	_manual_pause_requested = false
	_inspection_pause_requested = false
	_special_spell_pause_requested = false
	if get_tree() != null:
		get_tree().paused = false


func _update_phase_label() -> void:
	match current_phase:
		GamePhase.PREPARE:
			phase_label.text = "准备阶段"
			_clear_fatigue_storm_visual()
		GamePhase.BATTLE:
			phase_label.text = "战斗阶段"
		GamePhase.RESULT:
			phase_label.text = "结算阶段"
	# 迷宫准备阶段返回路径桌面；独立开发场景仍默认显示收藏。
	var lineup_mode := is_instance_valid(lineup_workspace)
	if lineup_mode:
		lineup_workspace.refresh_view(false)
	else:
		set_world_view(WorldView.COLLECTION if current_phase == GamePhase.PREPARE and maze_controller == null else WorldView.BATTLEFIELDS)
	start_battle_button.visible = current_phase == GamePhase.PREPARE and not lineup_mode
	ordinary_shop_entry_button.visible = current_phase == GamePhase.PREPARE and not lineup_mode
	ordinary_shop_entry_button.disabled = ordinary_shop_service == null
	if current_phase != GamePhase.PREPARE and ordinary_shop_open:
		ordinary_shop_open = false
		ordinary_shop_panel.visible = false
	_update_battle_playback_controls()
	battle_speed_bar.visible = current_phase == GamePhase.BATTLE
	_update_battle_timer()
	battle_seed_panel.visible = not lineup_mode
	battle_seed_spin.get_line_edit().editable = current_phase == GamePhase.PREPARE
	battle_seed_random_button.disabled = current_phase != GamePhase.PREPARE
	# 结算页继续复用本场同一份结构化日志，直到玩家点击重新开始。
	battle_log_button.visible = current_phase in [GamePhase.BATTLE, GamePhase.RESULT]
	if not battle_log_button.visible:
		battle_log_button.set_pressed_no_signal(false)
	battle_log_panel.visible = battle_log_button.visible and battle_log_button.button_pressed
	var preparing_for_next_level := current_phase == GamePhase.PREPARE and not run_reward_state.pending_next_level_from_id.is_empty()
	if current_phase != GamePhase.RESULT:
		_viewing_result_battlefield = false
		if is_instance_valid(_other_battle_statistics_dialog):
			_other_battle_statistics_dialog.hide()
	_other_battle_statistics_button.visible = current_phase == GamePhase.RESULT and not _get_other_battle_states().is_empty()
	battle_result_panel.visible = (current_phase == GamePhase.RESULT or preparing_for_next_level) and not _viewing_result_battlefield
	_return_to_result_button.visible = current_phase == GamePhase.RESULT and _viewing_result_battlefield
	if is_instance_valid(continue_next_level_button):
		continue_next_level_button.visible = (
			(current_phase == GamePhase.RESULT and bool(_last_battle_settlement_result.get("success", false)))
			or preparing_for_next_level
		)
	if is_instance_valid(restart_battle_button):
		restart_battle_button.visible = current_phase == GamePhase.RESULT and not bool(_last_battle_settlement_result.get("success", false))
	_refresh_battle_diagnostic_export_button()
	_refresh_spell_preparation_tray()
	_refresh_drag_availability()
	if maze_controller != null:
		maze_controller.refresh()


func _capture_battle_snapshot(
	battle_instance_id: StringName,
	battle_seed: int
) -> BattlePreparationSnapshot:
	_record_run_diagnostic("battle_snapshot_capture", {"battle_id": String(battle_instance_id), "seed": battle_seed}, true)
	var snapshot := BattlePreparationSnapshot.new()
	if not snapshot.initialize(
		battle_instance_id,
		battle_seed,
		owned_card_collection,
		{
			&"player_front": _duplicate_row_squads(front_row),
			&"player_back": _duplicate_row_squads(back_row),
			&"enemy_front": _duplicate_row_squads(enemy_front_row),
			&"enemy_back": _duplicate_row_squads(enemy_back_row),
		},
		prepared_spell_instance_ids,
		resource_board_state.capture_state()
	):
		return null
	return snapshot


func _get_prepared_spell_instances() -> Array[OwnedCard]:
	return _prepared_spell_instances(prepared_spell_instance_ids)


func _prepared_spell_instances(ids: Array[StringName]) -> Array[OwnedCard]:
	var result: Array[OwnedCard] = []
	for instance_id: StringName in ids:
		var owned := owned_card_collection.get_by_instance_id(instance_id)
		if owned != null:
			result.append(owned)
	return result


func _refresh_spell_preparation_tray() -> void:
	_refresh_side_trays()
	if not is_instance_valid(spell_preparation_tray):
		return
	spell_preparation_tray.set_capacity(spell_preparation_capacity)
	var editable := current_phase == GamePhase.PREPARE and not _is_card_service_active()
	var editing_enemy: bool = is_instance_valid(lineup_workspace) and lineup_workspace.editing_enemy()
	spell_preparation_tray.set_drop_enabled(editable and not editing_enemy)
	enemy_spell_preparation_tray.set_drop_enabled(editable and editing_enemy)
	if current_phase == GamePhase.PREPARE:
		spell_preparation_tray.set_prepared_cards(_get_prepared_spell_instances())
		var hidden_enemy_spells: Array[OwnedCard] = []
		if is_instance_valid(lineup_workspace):
			enemy_spell_preparation_tray.set_capacity(spell_preparation_capacity)
			hidden_enemy_spells = _prepared_spell_instances(lineup_workspace.enemy_spell_ids)
		enemy_spell_preparation_tray.set_prepared_cards(hidden_enemy_spells)
	else:
		_update_battle_timer()


func _editable_spell_tray() -> Control:
	if is_instance_valid(lineup_workspace) and lineup_workspace.editing_enemy():
		return enemy_spell_preparation_tray
	return spell_preparation_tray


func _editable_spell_ids() -> Array[StringName]:
	if is_instance_valid(lineup_workspace) and lineup_workspace.editing_enemy():
		return lineup_workspace.enemy_spell_ids
	return prepared_spell_instance_ids


func _is_spell_prepared(owned_card: OwnedCard) -> bool:
	return owned_card != null and (prepared_spell_instance_ids.has(owned_card.instance_id) or (is_instance_valid(lineup_workspace) and lineup_workspace.enemy_spell_ids.has(owned_card.instance_id)))


func _prepared_spell_candidate_order(owned: OwnedCard, insertion_index: int) -> Array[StringName]:
	var candidate_order: Array[StringName] = _editable_spell_ids().duplicate()
	var previous_index := candidate_order.find(owned.instance_id)
	if previous_index >= 0:
		candidate_order.remove_at(previous_index)
	if owned.card_data.content_effect in PROPHECY_EFFECTS:
		for index: int in range(candidate_order.size() - 1, -1, -1):
			var prepared := owned_card_collection.get_by_instance_id(candidate_order[index])
			if prepared != null and prepared.card_data.content_effect in PROPHECY_EFFECTS and prepared.card_data.content_effect != owned.card_data.content_effect:
				candidate_order.remove_at(index)
				if index < insertion_index: insertion_index -= 1
	candidate_order.insert(clampi(insertion_index, 0, candidate_order.size()), owned.instance_id)
	return candidate_order


func _is_prepared_spell_drop_valid(owned: OwnedCard, insertion_index: int) -> bool:
	if (
		current_phase != GamePhase.PREPARE
		or owned == null
		or owned.card_data == null
		or owned.card_data.card_type != CardData.CardType.SPELL
		or owned.card_data.get_spell_preparation_column() < 0
		or owned.spell_durability <= 0
		or owned_card_collection.get_by_instance_id(owned.instance_id) != owned
	):
		return false
	return insertion_index >= 0 and _prepared_spell_candidate_order(owned, insertion_index).size() <= spell_preparation_capacity


func _resolve_prepared_spell_drop_index(owned: OwnedCard, requested_index: int) -> int:
	if not _is_prepared_spell_drop_valid(owned, requested_index):
		return -1
	return requested_index


func _on_spell_preparation_drop_requested(data: Dictionary, insertion_index: int) -> bool:
	if current_phase != GamePhase.PREPARE:
		return false
	var owned := data.get("owned_card") as OwnedCard
	if owned == null or owned.card_data == null:
		return false
	if (
		not _editable_spell_ids().has(owned.instance_id)
		and _prepared_spell_candidate_order(owned, insertion_index).size() > spell_preparation_capacity
	):
		play_area_label.text = "法术准备栏已达到%d张上限" % spell_preparation_capacity
		return false
	var resolved_index := _resolve_prepared_spell_drop_index(owned, insertion_index)
	if resolved_index < 0:
		play_area_label.text = "此法术当前不能放入准备栏"
		return false
	var candidate_order := _prepared_spell_candidate_order(owned, resolved_index)
	if is_instance_valid(_editable_spell_tray()):
		_editable_spell_tray().clear_hover_card()
	_editable_spell_ids().assign(candidate_order)
	_normalize_prepared_spell_order()
	_refresh_spell_preparation_tray()
	_build_collection_cards()
	_editable_spell_tray().animate_drop_transition(data, owned.instance_id)
	play_area_label.text = "已按触发类别调整法术准备顺序（%d/%d）" % [
		_editable_spell_ids().size(), spell_preparation_capacity
	]
	return true


func _normalize_prepared_spell_order() -> void:
	var ordered: Array[StringName] = []
	var last_prophecy_effect: StringName = &""
	for instance_id: StringName in _editable_spell_ids():
		var owned := owned_card_collection.get_by_instance_id(instance_id)
		if owned != null and owned.card_data.content_effect in PROPHECY_EFFECTS:
			last_prophecy_effect = owned.card_data.content_effect
	for column_index: int in 3:
		for instance_id: StringName in _editable_spell_ids():
			var owned := owned_card_collection.get_by_instance_id(instance_id)
			if (
				owned != null
				and owned.card_data != null
				and owned.card_data.get_spell_preparation_column() == column_index
				and (owned.card_data.content_effect not in PROPHECY_EFFECTS or owned.card_data.content_effect == last_prophecy_effect)
			):
				ordered.append(instance_id)
	_editable_spell_ids().assign(ordered)


func _duplicate_row_squads(row: BattlefieldRow) -> Array[SquadData]:
	var squads: Array[SquadData] = []
	for slot: BoardSlot in row.get_squads():
		squads.append(slot.get_squad_data().duplicate_squad())
	return squads


func _restore_battle_snapshot(restore_collection_state: bool = true) -> void:
	_record_run_diagnostic("battle_restore_begin", {}, true)
	if _battle_snapshot == null:
		return
	if restore_collection_state and not _battle_snapshot.restore_collection(owned_card_collection):
		return
	battle_seed_spin.value = _battle_snapshot.battle_seed
	if restore_collection_state:
		prepared_spell_instance_ids = _battle_snapshot.get_prepared_spell_instance_ids()
		_refresh_spell_preparation_tray()
	# 试打的正式资源盘只存在于战斗控制器，编辑盘仍保有可拖动的收藏实例。
	if not is_instance_valid(lineup_workspace) and not resource_board_state.restore_state(_battle_snapshot.get_resource_board_state(), _build_card_definition_registry()):
		_record_run_diagnostic("battle_restore_failed", {"reason": "resource_board_restore_failed"}, true)
		push_error("战斗快照中的资源板无法恢复")
		return
	_refresh_resource_preparation_trays()
	_sync_legacy_collection_cards()
	_restore_battle_rows()
	_record_run_diagnostic("battle_restore_end", {}, true)


func _restore_battle_rows(retain_removed_members: bool = false) -> void:
	_restore_row_from_snapshot(front_row, _battle_snapshot.get_row_squads(&"player_front"), retain_removed_members)
	_restore_row_from_snapshot(back_row, _battle_snapshot.get_row_squads(&"player_back"), retain_removed_members)
	_restore_row_from_snapshot(enemy_front_row, _battle_snapshot.get_row_squads(&"enemy_front"))
	_restore_row_from_snapshot(enemy_back_row, _battle_snapshot.get_row_squads(&"enemy_back"))
	celestial_indicators.sync_task_attachments()


func _restore_row_from_snapshot(row: BattlefieldRow, snapshot_value: Variant, retain_removed_members: bool = false) -> void:
	row.clear_squads()
	var squads := snapshot_value as Array
	for squad_value: Variant in squads:
		var squad := squad_value as SquadData
		if squad != null:
			var restored_squad := squad.duplicate_squad()
			if row in [front_row, back_row]:
				for equipped: OwnedCard in restored_squad.get_equipped_items():
					if owned_card_collection.get_by_instance_id(equipped.instance_id) == null:
						restored_squad.unequip_item(equipped)
			if row in [front_row, back_row] and not retain_removed_members:
				for card: CardData in restored_squad.horizontal_cards.duplicate():
					var owned := restored_squad.get_owned_card(card)
					if owned != null and owned_card_collection.get_by_instance_id(owned.instance_id) == null: restored_squad.remove_card(card)
			if restored_squad.is_valid(): row.add_squad(restored_squad, row.get_squad_count())


func save_run_to_path(path: String, commit_discoveries: bool = false) -> Error:
	if is_instance_valid(lineup_workspace): return ERR_UNAVAILABLE
	# 有付费槽时先完成结算；刚拿起且尚未付费的刮刀不因教学已阅自动存盘而收回。
	if not _rune_scraper_paid_slots.is_empty(): _finish_rune_scraper_mode()
	var use_battle_snapshot := (
		_battle_snapshot != null
		and not _battle_snapshot.is_empty()
		and current_phase != GamePhase.PREPARE
		and not settlement_journal.is_committed(_battle_snapshot.battle_instance_id)
	)
	var saved_progress := ProfileProgressData.new()
	var progress_state: Dictionary = _profile_before_battle if use_battle_snapshot and not _profile_before_battle.is_empty() else profile_progress.capture_state()
	if not saved_progress.restore_state(progress_state): return ERR_INVALID_DATA
	var before_task_cards: Dictionary = {}
	var before_task_rng: int = maze_controller.run.rng.state if maze_controller != null else 0
	if not use_battle_snapshot and saved_progress.run.stage == "active" and maze_controller != null and maze_controller.run.step == ShortMazeRunState.Step.BATTLE_RESULT:
		if maze_controller.apply_task_completions(saved_progress):
			before_task_cards = owned_card_collection.capture_state()
			var no_reserved: Array[CardData] = []
			owned_card_collection.create_card(load("res://resources/cards/edwin_ash.tres"), maze_controller.run.rng, no_reserved, false, {"kind": "task", "name": "深层勘探"})
	var collection_state := (
		_battle_snapshot.get_collection_state_for_save()
		if use_battle_snapshot
		else owned_card_collection.capture_state()
	)
	var rows := _snapshot_rows_for_save() if use_battle_snapshot else _current_rows_for_save()
	var saved_seed := (
		_battle_snapshot.battle_seed
		if use_battle_snapshot
		else clampi(roundi(battle_seed_spin.value), 0, BATTLE_SEED_MAX)
	)
	var pending_battle_id := (
		_battle_snapshot.battle_instance_id
		if use_battle_snapshot
		else &""
	)
	var checkpoint := run_save_service.create_checkpoint(
		collection_state,
		rows,
		saved_seed,
		pending_battle_id,
		_next_battle_instance_sequence,
		run_reward_state,
		settlement_journal,
		current_phase,
		celestial_indicators.capture_state(),
		(
			_battle_snapshot.get_prepared_spell_instance_ids()
			if use_battle_snapshot
			else prepared_spell_instance_ids
		),
		_resource_board_for_save(use_battle_snapshot)
	)
	if checkpoint.is_empty():
		if not before_task_cards.is_empty():
			owned_card_collection.restore_state(before_task_cards)
			maze_controller.run.rng.state = before_task_rng
		return ERR_INVALID_DATA
	if saved_progress.run.stage == "active":
		_collect_progress_discoveries(saved_progress, collection_state, not use_battle_snapshot)
		if commit_discoveries or (maze_controller != null and maze_controller.run.step == ShortMazeRunState.Step.BATTLE_RESULT):
			saved_progress.commit_discoveries()
	checkpoint["profile_progress"] = saved_progress.capture_state()
	checkpoint["developer_sticker_bag"] = {
		"inventory_version": 3,
		"items": emblem_library.get_inventory_state(),
		"next_instance": _next_developer_emblem_instance,
	}
	checkpoint["ordinary_shop_state"] = ordinary_shop_service.capture_state() if ordinary_shop_service != null else {}
	# 中途保存只记录已成交的余额。飞行与退款中的金币仍属于玩家。
	checkpoint["reward_state"]["gold"] += _shop_pack_pending_gold
	checkpoint["scraper_count"] = scraper_count
	checkpoint["chaos_reroll_day_token"] = _last_chaos_reroll_day_token
	if maze_controller != null:
		checkpoint["short_maze"] = maze_controller.capture_state(use_battle_snapshot)
		if use_battle_snapshot:
			checkpoint["reward_state"]["gold"] = maze_controller._before_battle_gold
	var error := run_save_service.save_checkpoint(path, checkpoint)
	if error == OK and not use_battle_snapshot:
		profile_progress.restore_state(saved_progress.capture_state())
	elif error != OK and not before_task_cards.is_empty():
		owned_card_collection.restore_state(before_task_cards)
		maze_controller.run.rng.state = before_task_rng
	if not before_task_cards.is_empty():
		_sync_legacy_collection_cards()
		_build_collection_cards()
	_last_run_persistence_result = {
		"success": error == OK,
		"error": error,
		"path": path,
		"pending_battle_instance_id": pending_battle_id,
	}
	_record_run_diagnostic("save_checkpoint", {"error": error, "saved_rows": checkpoint.get("rows", {}), "used_battle_snapshot": use_battle_snapshot}, true)
	return error


func _resource_board_for_save(use_battle_snapshot: bool) -> ResourceBoardState:
	if not use_battle_snapshot or _battle_snapshot == null:
		return resource_board_state
	var snapshot_board := ResourceBoardState.new()
	if snapshot_board.restore_state(_battle_snapshot.get_resource_board_state(), _build_card_definition_registry()):
		return snapshot_board
	return resource_board_state


func reroll_chaos_stickers_for_new_day(day_token: StringName, source_rng: RandomNumberGenerator = null) -> int:
	if day_token.is_empty() or day_token == _last_chaos_reroll_day_token:
		return 0
	_last_chaos_reroll_day_token = day_token
	var rerolled := 0
	for owned_card: OwnedCard in owned_card_collection.get_cards():
		var changed := false
		for rune_index: int in owned_card.rune_stickers.size():
			var sticker: Dictionary = owned_card.rune_stickers[rune_index]
			if sticker.get("emblem_id", &"") != &"混沌贴纸":
				continue
			var next_state := sticker.duplicate(true)
			next_state["element"] = source_rng.randi_range(0, 4) if source_rng != null else randi_range(0, 4)
			owned_card.set_rune_sticker(rune_index, next_state)
			rerolled += 1
			changed = true
		if changed:
			_refresh_owned_card_status_visuals(owned_card)
	return rerolled


func load_run_from_path(path: String) -> bool:
	if is_instance_valid(_shop_sale_coins): _shop_sale_coins.free()
	if is_instance_valid(_shop_pack_payment):
		run_reward_state.gold += _shop_pack_pending_gold
		_shop_pack_pending_gold = 0
		_shop_pack_payment.free()
	_shop_board_view._header.reset_gold_transfer()
	_hero_speech.dismiss(true)
	_close_toolbox_inspection(false)
	_record_run_diagnostic("load_checkpoint_begin", {}, true)
	var load_result := run_save_service.load_checkpoint(path)
	if not bool(load_result.get("success", false)):
		_last_run_persistence_result = load_result
		return false
	var loaded_checkpoint := load_result.get("checkpoint", {}) as Dictionary
	var loaded_progress := ProfileProgressData.new()
	if loaded_checkpoint.has("profile_progress"):
		if not loaded_checkpoint.profile_progress is Dictionary or not loaded_progress.restore_state(loaded_checkpoint.profile_progress):
			return false
	else:
		loaded_progress.profile.created_at = 0
		loaded_progress.profile.legacy = true
		loaded_progress.start_run()
		loaded_progress.run.id = "legacy:" + ProjectSettings.globalize_path(path).sha256_text()
	if maze_controller != null:
		if not loaded_checkpoint.get("short_maze") is Dictionary or not maze_controller.validate_state(loaded_checkpoint.short_maze):
			return false
	var migration_save_pending := (
		int(loaded_checkpoint.get("schema_version", 0)) < RunSaveService.SCHEMA_VERSION
		or int(loaded_checkpoint.get("status_slot_migration_version", 0)) < RunSaveService.STATUS_SLOT_MIGRATION_VERSION
		or int(loaded_checkpoint.get("rune_scrape_migration_version", 0)) < RunSaveService.RUNE_SCRAPE_MIGRATION_VERSION
		or loaded_checkpoint.has("developer_wound_workspace")
		or not loaded_checkpoint.has("ordinary_shop_state")
		or not loaded_checkpoint.has("scraper_count")
		or not loaded_checkpoint.has("profile_progress")
	)
	var sticker_bag_value: Variant = loaded_checkpoint.get("developer_sticker_bag", {})
	if not sticker_bag_value is Dictionary:
		return false
	var sticker_bag := sticker_bag_value as Dictionary
	var saved_shop_value: Variant = loaded_checkpoint.get("ordinary_shop_state", {})
	if not saved_shop_value is Dictionary:
		return false
	var saved_shop_state := saved_shop_value as Dictionary
	var saved_definitions := _build_card_definition_registry(true)
	var known_card_ids: Array[String] = []
	for card_id: Variant in saved_definitions:
		known_card_ids.append(String(card_id))
	var known_sticker_ids: Array[String] = []
	for definition: Dictionary in _get_shop_sticker_definitions():
		known_sticker_ids.append(String(definition.get("id", "")))
	if ordinary_shop_service != null:
		var active_shop_discount: Variant = null
		if maze_controller != null:
			var maze_state: Dictionary = loaded_checkpoint.short_maze
			var saved_run: Dictionary = maze_state.run
			if int(saved_run.step) == ShortMazeRunState.Step.EVENT and saved_run.selected_path.get("kind") == "shop":
				active_shop_discount = maze_state.get("story_shop_discount", false)
		var shop_definitions: Array[CardData] = []
		shop_definitions.assign(saved_definitions.values())
		var prepared_shop: Variant = ordinary_shop_service.prepare_saved_state(saved_shop_state, known_card_ids, known_sticker_ids, shop_definitions, active_shop_discount)
		if prepared_shop == null:
			_last_run_persistence_result = {"success": false, "reason": "save_shop_state_invalid", "path": path}
			_record_run_diagnostic("load_checkpoint_failed", {"reason": "save_shop_state_invalid"}, true)
			return false
		saved_shop_state = prepared_shop
	if int(sticker_bag.get("inventory_version", 0)) < 2:
		migration_save_pending = true
	var returned_stickers: Variant = sticker_bag.get("items", sticker_bag.get("returned", []))
	if not returned_stickers is Array:
		return false
	var saved_wounds_value: Variant = loaded_checkpoint.get("developer_wound_workspace", [])
	if not saved_wounds_value is Array:
		return false
	var candidate_stickers: Array[Dictionary] = []
	for sticker_value: Variant in returned_stickers:
		if not sticker_value is Dictionary:
			return false
		var sticker := (sticker_value as Dictionary).duplicate(true)
		if String(sticker.get("instance_id", "")).is_empty():
			return false
		candidate_stickers.append(sticker)
	var legacy_wound_index := 0
	for wound_value: Variant in saved_wounds_value:
		if not wound_value is Dictionary:
			return false
		var wound_state := (wound_value as Dictionary).duplicate(true)
		wound_state["kind"] = "wound"
		if String(wound_state.get("instance_id", "")).is_empty():
			wound_state["instance_id"] = "legacy_wound_%04d" % legacy_wound_index
		legacy_wound_index += 1
		candidate_stickers.append(wound_state)
	var previous_collection_state := owned_card_collection.capture_state()
	var previous_reward_state := run_reward_state.capture_state()
	var previous_journal_state := settlement_journal.capture_state()
	var previous_resource_board_state := resource_board_state.capture_state()
	_return_service_cards()
	var restore_result := run_save_service.restore_checkpoint(
		loaded_checkpoint,
		owned_card_collection,
		run_reward_state,
		settlement_journal,
		saved_definitions,
		# 当前主场景是开发测试模式，旧卡牌状态布局按兼容规则迁移。
		true
	)
	if not bool(restore_result.get("success", false)):
		_last_run_persistence_result = restore_result
		return false
	var migration_returns: Array = restore_result.get("slot_migration_returns", [])
	for returned_value: Variant in migration_returns:
		if not returned_value is Dictionary:
			continue
		var returned_item := returned_value as Dictionary
		var returned_state := (returned_item.get("state", {}) as Dictionary).duplicate(true)
		if returned_state.is_empty():
			continue
		var returned_kind := String(returned_item.get("kind", "emblem"))
		returned_state["kind"] = "wound" if returned_kind == "wound" else "emblem"
		var duplicate_instance := false
		for existing: Dictionary in candidate_stickers:
			if String(existing.get("instance_id", "")) == String(returned_state.get("instance_id", "")):
				duplicate_instance = true
				break
		if not duplicate_instance:
			candidate_stickers.append(returned_state)
	# 旧版格位缺少可靠的尺寸信息。当前存档直接沿用纸面坐标和叠放顺序。
	if int(sticker_bag.get("inventory_version", 0)) < 2:
		for state: Dictionary in candidate_stickers:
			state.erase("grid_x")
			state.erase("grid_y")
			state.erase("grid_span")
	if not emblem_library.can_restore_inventory_state(candidate_stickers):
		owned_card_collection.restore_state(previous_collection_state)
		run_reward_state.restore_state(previous_reward_state)
		settlement_journal.restore_state(previous_journal_state)
		resource_board_state.restore_state(previous_resource_board_state, _build_card_definition_registry())
		play_area_label.text = "存档贴纸或伤势数据无效，未载入存档"
		return false
	if not emblem_library.restore_inventory_state(candidate_stickers):
		owned_card_collection.restore_state(previous_collection_state)
		run_reward_state.restore_state(previous_reward_state)
		settlement_journal.restore_state(previous_journal_state)
		resource_board_state.restore_state(previous_resource_board_state, _build_card_definition_registry())
		return false

	var loaded_resource_board: Variant = restore_result.get("resource_board_state", null)
	resource_board_state = (
		loaded_resource_board as ResourceBoardState
		if loaded_resource_board != null
		else ResourceBoardState.new()
	)
	_initialize_resource_level_if_needed()
	_cancel_click_carry()
	_close_battle_reward_chest()
	_clear_spell_cast_presentation()
	if is_instance_valid(_card_acquisition):
		_card_acquisition.free()
		_card_acquisition = null
	_close_card_inspection(true)
	emblem_library._refresh_entries()
	_next_developer_emblem_instance = maxi(1, int(sticker_bag.get("next_instance", 1)))
	if ordinary_shop_service != null:
		var shop_seed := int(saved_shop_state.get("rng_state", Time.get_ticks_usec()))
		ordinary_shop_service.initialize(shop_seed, saved_shop_state)
	scraper_count = maxi(int(loaded_checkpoint.get("scraper_count", 0)), 0)
	emblem_library.set_scraper_count(scraper_count)
	_last_chaos_reroll_day_token = StringName(
		String((load_result.get("checkpoint", {}) as Dictionary).get("chaos_reroll_day_token", ""))
	)
	if battle_controller != null:
		battle_controller.clear_battle()
	_clear_battle_log()
	_battle_generation += 1
	_completed_battle_departures.clear()
	_battle_departure_flush_queued = false
	_active_battle_departures = 0
	_pending_battle_result = BattleController.Result.NONE
	_last_battle_settlement_result.clear()
	_battle_snapshot = null
	_battle_state_slots.clear()
	_next_battle_instance_sequence = int(restore_result.get("next_battle_instance_sequence", 1))
	_resume_battle_instance_id = restore_result.get("pending_battle_instance_id", &"") as StringName
	prepared_spell_instance_ids.assign(
		restore_result.get("prepared_spell_instance_ids", []) as Array
	)
	_normalize_prepared_spell_order()
	battle_seed_spin.value = int(restore_result.get("battle_seed", 0))
	_sync_legacy_collection_cards()
	var restored_rows := restore_result.get("rows", {}) as Dictionary
	celestial_indicators.restore_state(restore_result.get("indicator_inventory", {}))
	_restore_row_from_snapshot(front_row, restored_rows.get(&"player_front", []))
	_restore_row_from_snapshot(back_row, restored_rows.get(&"player_back", []))
	_restore_row_from_snapshot(enemy_front_row, restored_rows.get(&"enemy_front", []))
	_restore_row_from_snapshot(enemy_back_row, restored_rows.get(&"enemy_back", []))
	current_phase = GamePhase.PREPARE
	battle_result_panel.visible = false
	battle_result_label.text = "战斗结算"
	battle_result_summary_label.text = "卡面：本局统计\n永久成长：无\n本场奖励：无"
	_update_battle_timer()
	_update_phase_label()
	_build_collection_cards()
	_refresh_resource_preparation_trays()
	_receive_pending_ground_stickers()
	_refresh_preparation_effect_preview.call_deferred()
	_close_shop_card_services()
	ordinary_shop_open = false
	ordinary_shop_panel.visible = false
	_refresh_ordinary_shop_panel()
	profile_progress = loaded_progress
	_discovered_rune_teachings.clear()
	_rune_teaching_announcements.clear()
	_gameplay_teaching_toast.clear()
	_rune_teaching_retry_at = 0
	apply_run_unlocks()
	_profile_before_battle.clear()
	_bind_profile_collection()
	if maze_controller != null:
		maze_controller.restore_state(loaded_checkpoint.short_maze)
		maze_controller.restore_ui()
	if not run_reward_state.pending_random_card_requests.is_empty(): _claim_pending_random_cards()
	var migration_save_error: Error = OK
	if migration_save_pending:
		migration_save_error = save_run_to_path(path)
	play_area_label.text = (
		"已恢复存档到战前准备；槽位迁移返还%d件状态" % migration_returns.size()
		if not migration_returns.is_empty()
		else "已从本局存档恢复到安全的战前准备状态"
	)
	if migration_save_error != OK:
		play_area_label.text += "；迁移标记自动保存失败，请手动保存"
	_last_run_persistence_result = {
		"success": true,
		"path": path,
		"pending_battle_instance_id": _resume_battle_instance_id,
		"migration_saved": migration_save_error == OK,
		"migration_save_error": migration_save_error,
	}
	_record_run_diagnostic("load_checkpoint_end", {}, true)
	return true


func _current_rows_for_save() -> Dictionary:
	return {
		&"player_front": _duplicate_row_squads(front_row),
		&"player_back": _duplicate_row_squads(back_row),
		&"enemy_front": _duplicate_row_squads(enemy_front_row),
		&"enemy_back": _duplicate_row_squads(enemy_back_row),
	}


func _snapshot_rows_for_save() -> Dictionary:
	return {
		&"player_front": _battle_snapshot.get_row_squads(&"player_front"),
		&"player_back": _battle_snapshot.get_row_squads(&"player_back"),
		&"enemy_front": _battle_snapshot.get_row_squads(&"enemy_front"),
		&"enemy_back": _battle_snapshot.get_row_squads(&"enemy_back"),
	}


func _build_card_definition_registry(prefer_project_definitions: bool = false) -> Dictionary:
	# 目录在一个 Main 生命周期内固定。商店、角色和战后恢复共用原件，查询方可以改写返回表。
	if _card_definition_resources.is_empty():
		_card_definition_resources = preload("res://scripts/flow/enemy_encounter_builder.gd").load_card_definitions()
	var registry := _card_definition_resources.duplicate()
	for owned_card: OwnedCard in owned_card_collection.get_cards():
		if owned_card.card_data != null and (not prefer_project_definitions or not registry.has(owned_card.card_data.id)):
			registry[owned_card.card_data.id] = owned_card.card_data
	for row: BattlefieldRow in [front_row, back_row, enemy_front_row, enemy_back_row]:
		for slot: BoardSlot in row.get_squads():
			var squad := slot.get_squad_data()
			if squad == null:
				continue
			for card_data: CardData in squad.horizontal_cards:
				if card_data != null and (not prefer_project_definitions or not registry.has(card_data.id)):
					var owner := squad.get_owned_card(card_data)
					registry[card_data.id] = owner.card_data if owner != null else card_data
	return registry


func _build_battle_formation(
	row: BattlefieldRow,
	row_key: StringName
) -> Array[Dictionary]:
	var formation: Array[Dictionary] = []
	for index: int in row.get_squad_count():
		var slot := row.get_squads()[index]
		formation.append({
			"squad_data": slot.get_squad_data(),
			"row_key": row_key,
			"formation_index": index,
			"slot": slot,
		})
	return formation


func _map_battle_states_to_slots(
	states: Array[BattleSquadState],
	formation: Array[Dictionary]
) -> void:
	for index: int in mini(states.size(), formation.size()):
		var state := states[index]
		var slot := formation[index].get("slot") as BoardSlot
		_battle_state_slots[state] = slot
		_sync_dragon_card_art(state, slot)


func _sync_dragon_card_art(state: BattleSquadState, slot: BoardSlot) -> void:
	var dragon := battle_controller.crystal_dragon
	if dragon == null or not dragon.facing_right.has(state) or not is_instance_valid(slot):
		return
	slot.set_crystal_movement_enabled(true)
	var card_view := slot.get_primary_card_view()
	if card_view != null:
		# 共用地龙原图朝左，向右时镜像该部位的立绘。
		card_view.set_art_mirrored(dragon.facing_right[state])


func _on_battle_initialized() -> void:
	# 开场突击可能立即召唤或发射；先把原阵容映射到已有槽位。
	var player := _build_battle_formation(front_row, &"player_front")
	player.append_array(_build_battle_formation(back_row, &"player_back"))
	var enemy := _build_battle_formation(enemy_front_row, &"enemy_front")
	enemy.append_array(_build_battle_formation(enemy_back_row, &"enemy_back"))
	_map_battle_states_to_slots(battle_controller.player_states, player)
	_map_battle_states_to_slots(battle_controller.enemy_states, enemy)
	_update_battle_timer()


func _queue_battle_display_refresh() -> void:
	_sync_battle_resource_display()
	if _battle_display_refresh_queued: return
	_battle_display_refresh_queued = true
	_flush_battle_display_refresh.call_deferred()


func _flush_battle_display_refresh() -> void:
	_battle_display_refresh_queued = false
	_on_battle_states_changed()


func _on_battle_states_changed() -> void:
	if maze_controller != null:
		maze_controller.update_battle_display()
	if battle_controller == null or current_phase == GamePhase.RESULT:
		return
	var profile_started_usec := Time.get_ticks_usec() if _battle_performance_trace_enabled else 0
	_update_battle_timer()
	for state: BattleSquadState in battle_controller.get_all_states():
		var slot := _battle_state_slots.get(state) as BoardSlot
		if is_instance_valid(slot):
			var active_runes := state.get_active_rune_slots()
			var pattern := state.get_rune_pattern_result(active_runes)
			if state.side == BattleSquadState.Side.PLAYER and state.alive and state.current_health > 0.0 and not state.is_banished and not slot.has_service_ghosts():
				_observe_rune_teaching(pattern)
			# 备战预览会复制敌方装备和随从。编队桌必须保留检视、拖放与存档共用的原实例。
			if (
				(current_phase == GamePhase.BATTLE and slot.get_squad_data() != state.squad_data)
				or (lineup_workspace == null and slot.get_squad_data().get_equipped_item() != state.squad_data.get_equipped_item())
			):
				slot.set_squad_data(state.squad_data)
				_sync_dragon_card_art(state, slot)
			if current_phase == GamePhase.BATTLE and state.alive:
				var legacy := state.is_banished and _keyword_fx.Catalog.selected(&"banish") < 0
				slot.modulate.a = 0.35 if legacy else 1.0 # 手绘放逐使用青蓝着色，禁用时保留旧透明度
			slot.set_target_priority_display_enabled(_show_battle_target_priority)
			if current_phase == GamePhase.BATTLE:
				slot.refresh_celestial_indicators(state.squad_data)
			slot.set_battle_status(
				state.displayed_health,
				state.displayed_armor,
				state.remaining_cooldown,
				state.get_buff_stacks(BattleRules.FATIGUE_BUFF_ID),
				state.get_display_action_value(),
				state.runtime_action_type_override,
				pattern,
				active_runes,
				state.get_masked_rune_indices_by_card(),
				battle_controller.get_spent_emblem_slots_by_card(state),
				state.get_runtime_rune_overrides_by_card(),
				battle_controller.get_effective_target_weight(state, active_runes),
				state.get_masked_wound_indices_by_card(),
				state.get_display_base_stats(active_runes)
			)
	_keyword_fx.sync()
	_sync_battle_resource_display()
	if profile_started_usec > 0:
		_battle_trace_state_sync_usec += Time.get_ticks_usec() - profile_started_usec


func _sync_battle_resource_display() -> void:
	if battle_controller == null: return
	if battle_controller.battle_resource_board != null and current_phase in [GamePhase.BATTLE, GamePhase.RESULT]:
		for pair: Array in [[player_resource_tray, battle_controller.player_resource_states, "player"], [enemy_resource_tray, battle_controller.enemy_resource_states, "enemy"]]:
			var tray := pair[0] as ResourcePreparationTray
			if is_instance_valid(tray):
				tray.sync_battle_state(battle_controller.battle_resource_board, pair[2], pair[1])


func _on_spell_released(spell_instance_id: StringName, side: int) -> void:
	if current_phase != GamePhase.BATTLE:
		return
	var tray: Control = enemy_spell_preparation_tray if side == BattleSquadState.Side.ENEMY else spell_preparation_tray
	if is_instance_valid(tray):
		tray.sync_battle_spells(battle_controller.get_spell_display_states(side))
		tray.play_spell_release(spell_instance_id, BattleController.OPENING_SPELL_PRESENTATION_SECONDS)


func _on_spell_cast_started(
	spell: OwnedCard,
	battle_generation: int,
	presentation_seconds: float
) -> void:
	if spell == null or spell.card_data == null:
		return
	_clear_spell_cast_presentation()
	spell_cast_presentation = CARD_VIEW_SCENE.instantiate() as CardView
	spell_cast_presentation.name = "SpellCastPresentation"
	spell_cast_presentation.set_card_data(spell.card_data)
	spell_cast_presentation.set_owned_card(spell)
	spell_cast_presentation.configure_drag_source(false)
	spell_cast_presentation.process_mode = Node.PROCESS_MODE_ALWAYS
	spell_cast_presentation.pivot_offset = Vector2(49.5, 68.0)
	spell_cast_presentation.position = Vector2(590.5, 250.0)
	spell_cast_presentation.scale = Vector2.ONE * 0.55
	spell_cast_presentation.modulate.a = 0.0
	spell_cast_presentation.z_index = 3000
	add_child(spell_cast_presentation)
	spell_cast_presentation.set_meta("battle_generation", battle_generation)
	spell_cast_presentation_tween = create_tween()
	spell_cast_presentation_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	spell_cast_presentation_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	spell_cast_presentation_tween.tween_property(
		spell_cast_presentation,
		"modulate:a",
		1.0,
		presentation_seconds * SPELL_CAST_PRESENTATION_FADE_RATIO
	)
	spell_cast_presentation_tween.tween_property(
		spell_cast_presentation,
		"scale",
		Vector2.ONE * SPELL_CAST_PRESENTATION_MAX_SCALE,
		presentation_seconds * SPELL_CAST_PRESENTATION_GROW_RATIO
	)
	spell_cast_presentation_tween.tween_property(
		spell_cast_presentation,
		"scale",
		Vector2.ONE * SPELL_CAST_PRESENTATION_REST_SCALE,
		presentation_seconds * (1.0 - SPELL_CAST_PRESENTATION_FADE_RATIO - SPELL_CAST_PRESENTATION_GROW_RATIO)
	)
	spell_cast_presentation_tween.finished.connect(func() -> void:
		if not is_instance_valid(spell_cast_presentation) or battle_controller == null:
			return
		var opening_finished := battle_controller.notify_spell_presentation_finished(
			spell.instance_id,
			battle_generation
		)
		if not opening_finished:
			_on_spell_cast_finished(spell.instance_id, battle_generation)
	)


func _on_spell_cast_finished(spell_instance_id: StringName, battle_generation: int) -> void:
	if (
		is_instance_valid(spell_cast_presentation)
		and spell_cast_presentation.get_meta("battle_generation", -1) == battle_generation
		and spell_cast_presentation.get_owned_card() != null
		and spell_cast_presentation.get_owned_card().instance_id == spell_instance_id
	):
		_clear_spell_cast_presentation()


func _clear_spell_cast_presentation() -> void:
	if is_instance_valid(spell_cast_presentation_tween) and spell_cast_presentation_tween.is_running():
		spell_cast_presentation_tween.kill()
	spell_cast_presentation_tween = null
	if is_instance_valid(spell_cast_presentation):
		spell_cast_presentation.queue_free()
	spell_cast_presentation = null


func _refresh_preparation_effect_preview() -> void:
	if current_phase != GamePhase.PREPARE or battle_controller == null:
		return
	var profile_started_usec := Time.get_ticks_usec() if _equipment_drop_profile_active else 0
	# 备战态复用正式战斗的状态初始化与持续效果系统，但不会触发突击、推进时间或写入奖励账本。
	var player_formation := _build_battle_formation(front_row, &"player_front")
	player_formation.append_array(_build_battle_formation(back_row, &"player_back"))
	var enemy_formation := _build_battle_formation(enemy_front_row, &"enemy_front")
	enemy_formation.append_array(_build_battle_formation(enemy_back_row, &"enemy_back"))
	_battle_state_slots.clear()
	var story_buffs: Array[Dictionary] = []
	if maze_controller != null: story_buffs = maze_controller.story_buffs
	battle_controller.prepare_battle_preview(player_formation, enemy_formation, 0, story_buffs, int(profile_progress.run.get("frost_summons", 0)))
	_map_battle_states_to_slots(battle_controller.player_states, player_formation)
	_map_battle_states_to_slots(battle_controller.enemy_states, enemy_formation)
	_on_battle_states_changed()
	if profile_started_usec > 0:
		_record_equipment_drop_profile_duration(
			&"preparation_preview_refresh",
			Time.get_ticks_usec() - profile_started_usec
		)


func _on_fatigue_storm_started() -> void:
	if current_phase != GamePhase.BATTLE: return
	_update_battle_timer()
	_ensure_fatigue_storm_visual(battle_controller.elapsed_seconds)
	_fatigue_storm_visual.start_damage()


func _ensure_fatigue_storm_visual(started_at: float) -> void:
	if is_instance_valid(_fatigue_storm_visual): return
	_fatigue_storm_visual = FATIGUE_STORM_VISUAL.new()
	_fatigue_storm_visual.name = "FatigueStormVisual"
	battle_effect_layer.add_child(_fatigue_storm_visual)
	_fatigue_storm_visual.play(battle_effect_layer.size, battle_controller, battle_time_bar, started_at)


func _clear_fatigue_storm_visual() -> void:
	if is_instance_valid(_fatigue_storm_visual):
		_fatigue_storm_visual.hide()
		_fatigue_storm_visual.set_process(false)
		_fatigue_storm_visual.queue_free()
		_fatigue_storm_visual = null
	battle_time_bar.set_storm_flash(0.0)


func _update_battle_timer() -> void:
	if is_instance_valid(battle_time_bar) and battle_controller != null:
		var elapsed := 0.0 if current_phase == GamePhase.PREPARE else battle_controller.elapsed_seconds
		var fatigue_at := battle_controller.fatigue_start_seconds
		battle_time_bar.update_time(elapsed, fatigue_at)
		var wind_at := fatigue_at - FATIGUE_STORM_VISUAL.LEAD_SECONDS
		if current_phase == GamePhase.BATTLE and elapsed >= wind_at and elapsed < fatigue_at:
			_ensure_fatigue_storm_visual(wind_at)
	if is_instance_valid(enemy_spell_preparation_tray) and battle_controller != null and current_phase in [GamePhase.BATTLE, GamePhase.RESULT]:
		enemy_spell_preparation_tray.sync_battle_spells(battle_controller.get_spell_display_states(BattleSquadState.Side.ENEMY))
		spell_preparation_tray.sync_battle_spells(battle_controller.get_spell_display_states(BattleSquadState.Side.PLAYER))



func _on_battle_action_resolved(
	actor: BattleSquadState,
	target: BattleSquadState,
	action_type: CardData.ActionType,
	amount: int
) -> void:
	if maze_controller != null and maze_controller.run.day == 4 and action_type in [CardData.ActionType.MELEE, CardData.ActionType.RANGED]:
		maze_controller.note_tutorial_action("attack_observed")
	var actor_slot := _battle_state_slots.get(actor) as BoardSlot
	var target_slot := _battle_state_slots.get(target) as BoardSlot
	var action_name := CardData.get_action_type_name_for(action_type)
	var target_name := target.get_effect_source().display_name if target != null else "资源"
	if is_instance_valid(actor_slot):
		actor_slot.show_battle_action("%s → %s  %d" % [action_name, target_name, amount])
	if is_instance_valid(target_slot):
		target_slot.show_battle_target_action(action_type, amount, battle_controller.battle_speed_multiplier)


func _on_battle_effect_resolved(event: BattleEffectEvent) -> void:
	var profile_started_usec := Time.get_ticks_usec() if _battle_performance_trace_enabled else 0
	if (
		event != null
		and event.is_base_action
		and event.effect_kind == BattleEffectEvent.EffectKind.DAMAGE
		and not event.missed
		and is_instance_valid(battle_audio_service)
	):
		battle_audio_service.play_action_hit(event.action_type)
	_append_battle_effect(event)
	if event.visual_kind in [&"fire_burn", &"fire_tick", &"fire_finish"]:
		_play_battle_effect_visual(event)
	if profile_started_usec > 0:
		_battle_trace_effect_dispatch_usec += Time.get_ticks_usec() - profile_started_usec


func _on_battle_damage_applied(armor: float, health: float, event: BattleEffectEvent, target: BattleSquadState) -> void:
	if current_phase != GamePhase.BATTLE or armor + health <= 0.0: return
	var slot := _battle_state_slots.get(target) as BoardSlot
	if not is_instance_valid(slot) or not is_instance_valid(battle_effect_layer): return
	slot.play_battle_hit(battle_controller.battle_speed_multiplier)
	var attached := event != null and event.group_id > 0 and (event.is_base_action or event.visual_kind == &"wound_poison_action")
	if not attached and armor + health <= BattleDamageNumber.THRESHOLD: return
	if _pending_battle_damage_numbers.is_empty(): _flush_battle_damage_numbers.call_deferred()
	# 直接附在主命中上的伤势伤害共享同一个行动、目标和结算时点。
	var key: Variant = [event.group_id, target, battle_controller.elapsed_seconds] if attached else -_pending_battle_damage_numbers.size() - 1
	if not _pending_battle_damage_numbers.has(key):
		var card := slot.get_primary_card_view()
		var visual: Control = card if is_instance_valid(card) else slot
		var to_layer := battle_effect_layer.get_global_transform_with_canvas().affine_inverse() * visual.get_global_transform_with_canvas()
		var rect := to_layer * Rect2(Vector2.ZERO, visual.size)
		var local := Vector2(rect.get_center().x, maxf(DAMAGE_NUMBER_TOP_LIMIT, rect.position.y - DAMAGE_NUMBER_START_GAP))
		_pending_battle_damage_numbers[key] = {"at": local, "damage": Vector2.ZERO, "generation": _battle_generation}
	var hit: Dictionary = _pending_battle_damage_numbers[key]
	hit.damage += Vector2(armor, health)


func _flush_battle_damage_numbers() -> void:
	for hit: Dictionary in _pending_battle_damage_numbers.values():
		var split: Vector2 = hit.damage
		if int(hit.generation) != _battle_generation or split.x + split.y <= BattleDamageNumber.THRESHOLD: continue
		var popup := BattleDamageNumber.new()
		popup.name = "BattleDamageNumber"
		popup.position = hit.at
		popup.z_index = EFFECT_LAYER_Z_INDEX + 10 # 伤害数字压在弹道与撞击粒子之上
		battle_effect_layer.add_child(popup)
		popup.play(split.x, split.y)
	_pending_battle_damage_numbers.clear()


func _on_battle_projectile_launched(event: BattleEffectEvent) -> void:
	if not _battle_performance_trace_enabled:
		_handle_battle_projectile_launched(event)
		return
	var profile_started_usec := Time.get_ticks_usec()
	_handle_battle_projectile_launched(event)
	_battle_trace_effect_dispatch_usec += Time.get_ticks_usec() - profile_started_usec


func _handle_battle_projectile_launched(event: BattleEffectEvent) -> void:
	if event == null or battle_controller == null:
		return
	if event.is_base_action and is_instance_valid(battle_audio_service):
		battle_audio_service.play_action_launch(event.action_type)
	var source_slot := _battle_state_slots.get(event.source) as BoardSlot
	if event.resource_target != null:
		var target_tray := player_resource_tray if int(event.resource_target.get("side")) == BattleSquadState.Side.PLAYER else enemy_resource_tray
		if not is_instance_valid(source_slot) or not is_instance_valid(target_tray) or not is_instance_valid(battle_effect_layer):
			return
		var inverse := battle_effect_layer.get_global_transform_with_canvas().affine_inverse()
		var from_local := inverse * source_slot.get_global_rect().get_center()
		var to_local: Vector2 = inverse * target_tray.get_resource_center_global(event.resource_target)
		var visual_kind := BattleAttackEffectProfiles.action_kind(event.action_type)
		var color := _element_attack_color(-1)
		_play_element_line(
			PackedVector2Array([from_local, to_local]), visual_kind, color, color,
			BattleAttackTrailRenderer.legacy_impact(_play_element_impact, to_local, visual_kind, color),
			event.projectile_speed_variant, event.projectile_impact_delay
		)
		return
	var target_slot := _battle_state_slots.get(event.target) as BoardSlot
	if not is_instance_valid(target_slot) or not is_instance_valid(battle_effect_layer):
		return
	var visual_source_slot := source_slot
	if not event.is_base_action and event.visual_kind != &"dark_repeat":
		var anchor_slot := _battle_state_slots.get(event.anchor) as BoardSlot
		if is_instance_valid(anchor_slot):
			visual_source_slot = anchor_slot
	if not is_instance_valid(visual_source_slot):
		visual_source_slot = target_slot
	if event.is_base_action:
		visual_source_slot.play_battle_action_lift(battle_controller.battle_speed_multiplier)
	var inverse := battle_effect_layer.get_global_transform_with_canvas().affine_inverse()
	var from_local := inverse * visual_source_slot.get_global_rect().get_center()
	if event.origin_resource != null:
		var origin_tray := player_resource_tray if int(event.origin_resource.side) == 0 else enemy_resource_tray
		from_local = inverse * origin_tray.get_resource_center_global(event.origin_resource)
	var to_local := inverse * target_slot.get_global_rect().get_center()
	var points := PackedVector2Array([from_local, to_local])
	if visual_source_slot == target_slot:
		# 自疗与自我防御也沿一条短弧线回到自身，不能因起终点重合而跳过弹道。
		points = PackedVector2Array([
			from_local + Vector2(-18.0, 4.0),
			from_local + Vector2(0.0, -54.0),
			to_local,
		])
	if event.visual_kind == &"dark_repeat":
		var delta := to_local - from_local
		var normal := Vector2(-delta.y, delta.x).normalized() if not delta.is_zero_approx() else Vector2.UP
		var curve_offset := 28.0 + float(event.sequence_index) * 9.0
		var curve_direction := -1.0 if event.sequence_index % 2 == 1 else 1.0
		points = PackedVector2Array([from_local, (from_local + to_local) * 0.5 + normal * curve_offset * curve_direction, to_local])
	var visual_kind := event.visual_kind if event.visual_kind != &"" else BattleAttackEffectProfiles.action_kind(event.action_type)
	var colors := ActionPalette.for_event(event)
	_play_element_line(
		points,
		visual_kind,
		colors["head"],
		colors["tail"],
		BattleAttackTrailRenderer.legacy_impact(_play_element_impact, to_local, visual_kind, colors["head"]),
		event.projectile_speed_variant,
		event.projectile_impact_delay,
		event.sequence_index,
		inverse.basis_xform(target_slot.get_global_rect().size).y,
		Rect2(inverse * target_slot.get_global_rect().position, inverse.basis_xform(target_slot.get_global_rect().size)),
		colors
	)


func _on_battle_direct_damage_resolved(
	state: BattleSquadState,
	source_id: StringName,
	amount: int
) -> void:
	var slot := _battle_state_slots.get(state) as BoardSlot
	if not is_instance_valid(slot):
		return
	var source_name := "疲劳" if source_id == BattleRules.FATIGUE_BUFF_ID else String(source_id)
	slot.show_battle_action("%s -%d" % [source_name, amount], true)


func _on_battle_wound_gained(state: BattleSquadState, wound_id: StringName) -> void:
	var entry := BattleLogEntry.new()
	entry.group_id = battle_controller._take_group_id()
	entry.timestamp = battle_controller.elapsed_seconds
	var squad_name := BattleLogEntry.format_state_name(state)
	var message := "%s的晶体化转为结晶" % squad_name if wound_id == &"结晶" else "%s首次阵亡，获得伤势：%s" % [squad_name, String(wound_id)]
	entry.add_direct_effect_line(message)
	_append_battle_log_entry(entry)


func _append_battle_effect(event: BattleEffectEvent) -> void:
	if event == null or battle_log_text == null:
		return
	var entry := _battle_log_by_group.get(event.group_id) as BattleLogEntry
	var is_new := entry == null
	if entry == null:
		entry = BattleLogEntry.new()
		entry.group_id = event.group_id
		entry.timestamp = event.timestamp
		entry.source = event.source
	entry.add_event(event)
	if is_new:
		_append_battle_log_entry(entry)
	else:
		_queue_battle_log_refresh()


func _on_battle_special_effect_resolved(record: Dictionary) -> void:
	if record.is_empty() or battle_log_text == null:
		return
	var entry := BattleLogEntry.new()
	entry.group_id = -_next_direct_effect_log_id
	_next_direct_effect_log_id += 1
	entry.timestamp = float(record.get("logical_time_seconds", 0.0))
	if String(record.get("kind", "")) == "roll":
		var roll_source_name := String(record.get("source_card_name", "未知来源"))
		entry.add_direct_effect_line(
			"%.1f秒 · %s：%s" % [entry.timestamp, roll_source_name, String(record.get("effect_reading", "掷骰结果未知"))]
		)
		_append_battle_log_entry(entry)
		return
	var source_name := String(record.get("source_card_name", "未知来源"))
	var target_name := String(record.get("target_card_name", "未知目标"))
	var kind := String(record.get("kind", "effect"))
	var amount := float(record.get("effective_amount", 0.0))
	var calculated := float(record.get("calculated_amount", amount))
	var verb := "获得护甲" if kind == "armor" else "受到伤害"
	var reading := String(record.get("effect_reading", ""))
	var tags: Array = record.get("tags", []) as Array
	var tag_text := "、".join(_string_array_to_strings(tags))
	var details: Array[String] = ["%.1f秒" % entry.timestamp, "%s触发" % source_name]
	var trigger_name := String(record.get("trigger_name", ""))
	if not trigger_name.is_empty():
		details.append(trigger_name)
	if not tag_text.is_empty():
		details.append(tag_text)
	var source_status := String(record.get("source_status", "unknown"))
	if source_status == "unknown":
		details.append("未知来源")
	var amount_text := BattleLogEntry.format_number(amount)
	if kind == "armor":
		amount_text = "+%s" % amount_text
	else:
		amount_text = "-%s" % amount_text
	var line := "%s 对 %s：%s %s" % [" · ".join(details), target_name, verb, amount_text]
	if not is_equal_approx(calculated, amount):
		line += "（计算 %s，实际 %s）" % [BattleLogEntry.format_number(calculated), BattleLogEntry.format_number(amount)]
	if not reading.is_empty():
		line += "；来源条目：%s" % reading
	entry.add_direct_effect_line(line)
	_append_battle_log_entry(entry)


func _append_battle_log_entry(entry: BattleLogEntry) -> void:
	_battle_log_entries.append(entry)
	_battle_log_by_group[entry.group_id] = entry
	while _battle_log_entries.size() > BATTLE_LOG_MAX_ENTRIES:
		var removed: BattleLogEntry = _battle_log_entries.pop_front()
		_battle_log_by_group.erase(removed.group_id)
	_queue_battle_log_refresh()


func _queue_battle_log_refresh() -> void:
	if _battle_log_refresh_queued: return
	_battle_log_refresh_queued = true
	# 关闭时仍逐条记账，展开时再一次性生成富文本和公式链接。
	if battle_log_panel.is_visible_in_tree():
		_flush_battle_log_refresh.call_deferred()


func _flush_battle_log_refresh() -> void:
	if not _battle_log_refresh_queued or not battle_log_panel.is_visible_in_tree(): return
	_battle_log_refresh_queued = false
	_refresh_battle_log_text()


func _refresh_battle_log_text() -> void:
	var lines: Array[String] = []
	for log_entry: BattleLogEntry in _battle_log_entries:
		lines.append(log_entry.to_bbcode())
	battle_log_text.text = "\n".join(lines)


func _string_array_to_strings(values: Array) -> Array[String]:
	var result: Array[String] = []
	for value: Variant in values:
		result.append(String(value))
	return result


func _clear_battle_log(keep_rows := false) -> void:
	_keyword_fx.clear(keep_rows)
	_clear_fire_burn_visuals()
	_battle_log_refresh_queued = false
	_battle_log_entries.clear()
	_battle_log_by_group.clear()
	if is_instance_valid(formula_popup):
		formula_popup.visible = false
	if battle_log_text != null:
		battle_log_text.text = ""


func _on_battle_log_meta_hover_started(meta: Variant) -> void:
	var parts := String(meta).split(":")
	if parts.size() != 3 or parts[0] != "formula":
		return
	var entry := _battle_log_by_group.get(int(parts[1])) as BattleLogEntry
	var event := entry.events[int(parts[2])] if entry != null and int(parts[2]) >= 0 and int(parts[2]) < entry.events.size() else null
	var formula := event.formula if event != null else null
	if formula == null:
		return
	var popup_content := _format_formula_popup(formula, event)
	formula_popup_text.text = popup_content
	formula_popup.visible = true
	var mouse := CrtProjection.viewport_mouse(get_viewport())
	var viewport_size := get_viewport_rect().size
	var desired_size := _measure_formula_popup_size(popup_content, viewport_size)
	var safe_size := Vector2(minf(desired_size.x, viewport_size.x), minf(desired_size.y, viewport_size.y))
	formula_popup.size = safe_size
	formula_popup_text.scroll_active = true
	formula_popup.position = BattleFormulaPresenter.place_popup(
		mouse, viewport_size, safe_size, FORMULA_POPUP_MOUSE_GAP
	)
	_formula_popup_hide_generation += 1


func _measure_formula_popup_size(popup_content: String, viewport_size: Vector2) -> Vector2:
	return BattleFormulaPresenter.measure_popup_size(
		popup_content,
		formula_popup_text.get_theme_font("normal_font"),
		formula_popup_text.get_theme_font_size("normal_font_size"),
		FORMULA_POPUP_MIN_WIDTH,
		FORMULA_POPUP_MAX_WIDTH,
		FORMULA_POPUP_MAX_HEIGHT,
		FORMULA_POPUP_CONTENT_PADDING,
		viewport_size
	)


func _on_battle_log_meta_hover_ended(_meta: Variant) -> void:
	_schedule_formula_popup_hide()


func _schedule_formula_popup_hide() -> void:
	if not is_instance_valid(formula_popup) or not formula_popup.visible:
		return
	_formula_popup_hide_generation += 1
	_hide_formula_popup_after_pointer_transition(_formula_popup_hide_generation)


func _on_formula_popup_mouse_entered() -> void:
	_formula_popup_hide_generation += 1


func _hide_formula_popup_after_pointer_transition(generation: int) -> void:
	await get_tree().create_timer(0.2).timeout
	if generation != _formula_popup_hide_generation or not is_instance_valid(formula_popup):
		return
	if formula_popup.get_global_rect().has_point(CrtProjection.viewport_mouse(get_viewport())):
		return
	formula_popup.visible = false


func _format_formula_popup(formula: BattleFormulaData, event: BattleEffectEvent = null) -> String:
	return BattleFormulaPresenter.format_popup(formula, event)


func _play_battle_effect_visual(event: BattleEffectEvent) -> void:
	if event == null or not is_instance_valid(battle_effect_layer):
		return
	BattleFireVisualScript.play_event(event, _fire_burn_visuals, battle_controller, _battle_state_slots, battle_effect_layer, FIRE_BACKGROUND_Z_INDEX, EFFECT_LAYER_Z_INDEX)


func _sync_fire_burn_visuals() -> void:
	if current_phase != GamePhase.BATTLE or battle_controller == null:
		if not _fire_burn_visuals.is_empty(): _clear_fire_burn_visuals()
		return
	BattleFireVisualScript.sync_targets(_fire_burn_visuals, battle_controller, _battle_state_slots, battle_effect_layer, FIRE_BACKGROUND_Z_INDEX, EFFECT_LAYER_Z_INDEX)


func _clear_fire_burn_visuals() -> void:
	BattleFireVisualScript.clear_targets(_fire_burn_visuals)


func _play_element_line(
	points: PackedVector2Array,
	kind: StringName,
	head_color: Color = EFFECT_COLOR_NONE,
	tail_color: Color = EFFECT_COLOR_NONE,
	impact_callback: Callable = Callable(),
	speed_variant: int = -1,
	logical_impact_delay: float = -1.0,
	sequence_index: int = 0,
	card_height: float = 136.0,
	target_bounds: Rect2 = Rect2(),
	action_palette: Dictionary = {}
) -> Node2D:
	if not is_instance_valid(battle_effect_layer) or points.size() < 2:
		return null
	return BattleAttackTrailRenderer.play(
		battle_effect_layer,
		points,
		BattleAttackEffectProfiles.get_profile(kind),
		head_color,
		tail_color,
		impact_callback,
		battle_controller.battle_speed_multiplier if battle_controller != null else 1.0,
		speed_variant,
		logical_impact_delay,
		sequence_index,
		card_height,
		target_bounds,
		false,
		kind,
		action_palette
	)


func _element_attack_color(element_type: int) -> Color:
	return ActionPalette.element_color(element_type)


func _play_element_impact(
	center: Vector2,
	kind: StringName,
	color_override: Color = Color.TRANSPARENT
) -> void:
	# 手绘帧已包含命中闪光／碎屑，不再叠加旧菱形冲击。
	if BattleAttackTrailRenderer.is_sample_style(BattleAttackEffectProfiles.get_profile(kind)["mask_kind"]):
		return
	var pulse := Node2D.new()
	pulse.name = "ElementImpact"
	pulse.position = center
	pulse.scale = Vector2(0.55, 0.55)
	var diamond := Line2D.new()
	diamond.width = 3.0
	diamond.default_color = color_override if color_override.a > 0.0 else _effect_visual_color(kind)
	diamond.closed = true
	diamond.antialiased = false
	diamond.points = PackedVector2Array([
		Vector2(0.0, -EFFECT_IMPACT_RADIUS.y),
		Vector2(EFFECT_IMPACT_RADIUS.x, 0.0),
		Vector2(0.0, EFFECT_IMPACT_RADIUS.y),
		Vector2(-EFFECT_IMPACT_RADIUS.x, 0.0),
	])
	pulse.add_child(diamond)
	battle_effect_layer.add_child(pulse)
	var tween := pulse.create_tween()
	tween.set_parallel(true)
	var effect_duration := float(BattleAttackEffectProfiles.get_profile(kind)["duration"])
	tween.tween_property(pulse, "scale", Vector2(1.2, 1.2), effect_duration)
	tween.tween_property(pulse, "modulate:a", 0.0, effect_duration)
	tween.set_parallel(false)
	tween.tween_callback(pulse.queue_free)


func _effect_visual_color(kind: StringName) -> Color:
	match kind:
		&"melee_attack": return Color(1.0, 0.30, 0.12, 0.96)
		&"ranged_attack": return Color(1.0, 0.72, 0.18, 0.96)
		&"magic_attack": return Color(0.36, 0.52, 1.0, 0.96)
		&"water_spread": return Color(0.20, 0.72, 1.0, 0.96)
		&"dark_repeat": return Color(0.72, 0.30, 1.0, 0.96)
		&"wood_pierce": return Color(0.32, 1.0, 0.40, 0.96)
		&"light_reflect": return Color(1.0, 0.96, 0.52, 1.0)
		&"fire_finish": return Color(1.0, 0.88, 0.42, 0.68)
		_: return Color(1.0, 0.32, 0.12, 0.48)


func _request_battle_squad_departure(state: BattleSquadState) -> void:
	if state.is_repairing:
		var repair_slot := _battle_state_slots.get(state) as BoardSlot
		if is_instance_valid(repair_slot): repair_slot.modulate.a = 0.4 # 修复中的阵亡造物保留卡面与占位
		return
	# 战斗规则只发出阵亡事实；所有卡牌退场表现仍集中在这个单一入口。
	battle_departure_count += 1
	battle_departure_requested.emit(state)
	var slot := _battle_state_slots.get(state) as BoardSlot
	var row := _row_for_battle_key(state.row_key)
	_active_battle_departures += 1
	_animate_battle_squad_departure(
		state,
		slot,
		row,
		_battle_generation,
		state.life_generation
	)


func _cancel_battle_squad_departure(state: BattleSquadState) -> void:
	if state == null or not state.alive:
		return
	var slot := _battle_state_slots.get(state) as BoardSlot
	if not is_instance_valid(slot):
		var row := _row_for_battle_key(state.row_key)
		if row == null:
			return
		var insert_index := 0
		for existing_state: BattleSquadState in battle_controller.get_all_states():
			if (
				existing_state == state
				or not existing_state.alive
				or existing_state.row_key != state.row_key
				or existing_state.formation_index >= state.formation_index
			):
				continue
			var existing_slot := _battle_state_slots.get(existing_state) as BoardSlot
			if is_instance_valid(existing_slot) and existing_slot.get_parent() == row.squad_row:
				insert_index = maxi(insert_index, row.get_slot_index(existing_slot) + 1)
		slot = row.add_squad(state.squad_data, insert_index)
		if not is_instance_valid(slot):
			return
		_battle_state_slots[state] = slot
	if is_instance_valid(slot):
		slot.modulate.a = 1.0
		slot.cancel_death_dissolve()
		play_board_landing.call_deferred(slot)
	_on_battle_states_changed()


func _animate_battle_squad_departure(
	state: BattleSquadState,
	slot: BoardSlot,
	row: BattlefieldRow,
	battle_generation: int,
	departure_life_generation: int
) -> void:
	if is_instance_valid(slot):
		var noise_seed := float(state.side * 101 + state.formation_index * 17 + battle_departure_count)
		await slot.play_death_dissolve(noise_seed)
	if battle_generation != _battle_generation:
		return
	if state.alive or state.life_generation != departure_life_generation:
		_active_battle_departures = maxi(_active_battle_departures - 1, 0)
		if (
			_active_battle_departures == 0
			and _pending_battle_result != BattleController.Result.NONE
		):
			_present_battle_result(_pending_battle_result)
		return
	_completed_battle_departures.append({
		"state": state,
		"slot": slot,
		"row": row,
		"life_generation": departure_life_generation,
	})
	_active_battle_departures = maxi(_active_battle_departures - 1, 0)
	if not _battle_departure_flush_queued:
		_battle_departure_flush_queued = true
		_flush_completed_battle_departures.call_deferred()


func _flush_completed_battle_departures() -> void:
	_battle_departure_flush_queued = false
	var row_slots := {}
	for entry: Dictionary in _completed_battle_departures:
		var state := entry.get("state") as BattleSquadState
		var row := entry.get("row") as BattlefieldRow
		var slot := entry.get("slot") as BoardSlot
		if (
			state != null
			and (state.alive or state.life_generation != int(entry.get("life_generation", -1)))
		):
			if is_instance_valid(slot):
				slot.cancel_death_dissolve()
				_battle_state_slots[state] = slot
			continue
		if is_instance_valid(row) and is_instance_valid(slot):
			if not row_slots.has(row):
				row_slots[row] = []
			(row_slots[row] as Array).append(slot)
		_battle_state_slots.erase(state)
	_completed_battle_departures.clear()
	for row_value: Variant in row_slots:
		var slots: Array[BoardSlot] = []
		for slot_value: Variant in row_slots[row_value]:
			var slot := slot_value as BoardSlot
			if is_instance_valid(slot):
				slots.append(slot)
		(row_value as BattlefieldRow).remove_squad_slots(slots)
	if (
		_active_battle_departures == 0
		and _pending_battle_result != BattleController.Result.NONE
	):
		_present_battle_result(_pending_battle_result)


func _row_for_battle_key(row_key: StringName) -> BattlefieldRow:
	match row_key:
		&"player_front":
			return front_row
		&"player_back":
			return back_row
		&"enemy_front":
			return enemy_front_row
		&"enemy_back":
			return enemy_back_row
		_:
			return null


func _on_battle_finished(result: BattleController.Result) -> void:
	if is_instance_valid(_fatigue_storm_visual): _fatigue_storm_visual.finish()
	# Controller 信号连接早于采集器；先在结算改写 OwnedCard 前冻结战斗最终状态。
	if _battle_diagnostic_recorder != null:
		_battle_diagnostic_recorder.finish(result)
		if _run_diagnostics != null:
			_run_diagnostics.save_last_battle(_battle_diagnostic_recorder.get_record_copy())
	_record_run_diagnostic("battle_finished", {"result": int(result)}, true)
	_pending_battle_result = result
	if _active_battle_departures == 0:
		_present_battle_result(result)


func change_screen(action: Callable, show_loading: bool = false) -> void:
	var shell := get_tree().get_first_node_in_group(&"game_display_shell")
	if is_instance_valid(shell) and shell.is_ancestor_of(self):
		shell.change_screen(action, show_loading)
	else:
		action.call()


func _present_battle_result(result: BattleController.Result) -> void:
	_pending_battle_result = BattleController.Result.NONE
	if is_instance_valid(lineup_workspace) or maze_controller == null:
		_show_battle_result(result)
		return
	if current_phase != GamePhase.BATTLE or is_instance_valid(battle_reward_chest): return
	# 仍处在未提交的战斗阶段。点击开箱并播完后才执行正式战后结算。
	battle_speed_bar.hide()
	battle_reward_chest = BattleRewardChest.new(BattleRewardChest.tier_for(maze_controller.run), result == BattleController.Result.PLAYER_DEFEAT, -1, String(world_content.get_node("WoodWorld").map_id))
	battle_reward_chest.opened.connect(_show_battle_result.bind(result), CONNECT_ONE_SHOT)
	add_child(battle_reward_chest)
	_refresh_side_trays()


func _close_battle_reward_chest() -> void:
	if not is_instance_valid(battle_reward_chest): return
	battle_reward_chest.hide()
	battle_reward_chest.queue_free()
	battle_reward_chest = null


func _show_battle_result(result: BattleController.Result) -> void:
	_keyword_fx.clear()
	_close_battle_reward_chest()
	if is_instance_valid(lineup_workspace):
		_pending_battle_result = BattleController.Result.NONE
		lineup_workspace.trial_finished.emit(result)
		return
	var previous_cards := owned_card_collection.get_cards()
	_viewing_result_battlefield = false
	var profile_started_usec := Time.get_ticks_usec() if _battle_performance_trace_enabled else 0
	_pending_battle_result = BattleController.Result.NONE
	current_phase = GamePhase.RESULT
	_manual_pause_requested = false
	_inspection_pause_requested = false
	_special_spell_pause_requested = false
	_clear_spell_cast_presentation()
	_sync_battle_pause_owners()
	_last_battle_settlement_result = settle_current_battle(false)
	_restore_battle_result_layout(not bool(_last_battle_settlement_result.get("success", false)))
	_record_run_diagnostic("battle_settled", {"result": _last_battle_settlement_result.duplicate(true)}, true)
	if bool(_last_battle_settlement_result.get("success", false)):
		run_reward_state.pending_next_level_from_id = resource_board_state.level_id
		_add_settled_emblem_rewards_to_library()
	_sync_legacy_collection_cards()
	match result:
		BattleController.Result.PLAYER_VICTORY:
			battle_result_label.text = "胜利"
		BattleController.Result.PLAYER_DEFEAT:
			battle_result_label.text = "失败"
		BattleController.Result.DRAW:
			battle_result_label.text = "平局"
		_:
			battle_result_label.text = "战斗结算"
	_refresh_battle_result_summary()
	_update_phase_label()
	play_area_label.text = "战斗结束：%s" % battle_result_label.text
	var save_error := save_run_to_path(run_save_path)
	if maze_controller != null:
		maze_controller.finish_card_quest_rewards(save_error == OK and bool(_last_battle_settlement_result.get("success", false)))
	if save_error != OK:
		play_area_label.text += "；结算存档失败（错误码 %d）" % save_error
	else:
		_sync_legacy_collection_cards() # 保存时也可能写入刚完成的任务奖卡。
		var entries := _new_card_acquisition_entries(previous_cards)
		var show_result := battle_result_panel.visible
		if _play_card_acquisitions(entries, func(): battle_result_panel.visible = show_result):
			battle_result_panel.hide()
		elif maze_controller != null:
			maze_controller.show_task_hint.call_deferred()
	_build_collection_cards()
	if profile_started_usec > 0:
		_battle_trace_result_usec += Time.get_ticks_usec() - profile_started_usec


func _refresh_battle_result_summary() -> void:
	if battle_result_summary_label == null or battle_controller == null:
		return
	battle_result_summary_label.text = _format_battle_result_summary(
		battle_controller.permanent_growth_ledger.get_entries(),
		battle_controller.run_reward_ledger.get_entries(),
		_last_battle_settlement_result.get("status") in [
			BattleSettlementService.STATUS_COMMITTED,
			BattleSettlementService.STATUS_ALREADY_COMMITTED,
		]
	)

	var awarded_names: Array = _last_battle_settlement_result.get("random_card_names", [])
	if not awarded_names.is_empty():
		battle_result_summary_label.text += "\n已加入收藏：" + "、".join(awarded_names)
	if maze_controller != null:
		battle_result_summary_label.text += "\n" + maze_controller.reward_summary()
	battle_result_summary_label.scroll_to_line(0)


func _remove_missing_equipment_from_board() -> void:
	for row: BattlefieldRow in [front_row, back_row]:
		for slot: BoardSlot in row.get_squads():
			var squad := slot.get_squad_data()
			if squad == null: continue
			for item: OwnedCard in squad.get_equipped_items():
				if owned_card_collection.get_by_instance_id(item.instance_id) == null:
					squad.unequip_item(item)
					slot.set_squad_data(squad)


func _format_battle_result_summary(
	growth_entries: Array[Dictionary],
	reward_entries: Array[Dictionary],
	settled: bool = false
) -> String:
	var lines: Array[String] = ["卡面：本局统计"]
	var growth_totals: Dictionary = {}
	var growth_order: Array[String] = []
	for entry: Dictionary in growth_entries:
		if int(entry.get("side", BattleSquadState.Side.PLAYER)) != BattleSquadState.Side.PLAYER:
			continue
		var stat := entry.get("stat", &"") as StringName
		if stat not in [
			BattlePermanentGrowthLedger.STAT_BASE_VALUE,
			BattlePermanentGrowthLedger.STAT_BASE_ARMOR,
			BattlePermanentGrowthLedger.STAT_MAX_HEALTH,
		]:
			continue
		var key := "%d:%d:%s" % [
			int(entry.get("owner_runtime_id", -1)),
			int(entry.get("card_index", -1)),
			String(stat),
		]
		if not growth_totals.has(key):
			var card := entry.get("card_data") as CardData
			growth_totals[key] = {
				"card_name": card.display_name if card != null else String(entry.get("card_id", "未知卡牌")),
				"stat": stat,
				"amount": 0.0,
			}
			growth_order.append(key)
		var total := growth_totals[key] as Dictionary
		total["amount"] = float(total.get("amount", 0.0)) + float(entry.get("amount", 0.0))
	if growth_order.is_empty():
		lines.append("永久成长：无")
	else:
		lines.append("永久成长" if settled else "永久成长（待写回）")
		for key: String in growth_order:
			var total := growth_totals[key] as Dictionary
			var stat_name := (
				"攻击力"
				if total.get("stat") == BattlePermanentGrowthLedger.STAT_BASE_VALUE
				else ("生命" if total.get("stat") == BattlePermanentGrowthLedger.STAT_MAX_HEALTH else "基础护甲")
			)
			lines.append("• %s：%s %s" % [
				String(total.get("card_name", "未知卡牌")),
				stat_name,
				_format_positive_result_amount(float(total.get("amount", 0.0))),
			])

	var gold_total := 0
	var random_card_total := 0
	var awarded_card_names: Array[String] = []
	var random_emblem_names: Array[String] = []
	for entry: Dictionary in reward_entries:
		if int(entry.get("side", -1)) != BattleSquadState.Side.PLAYER:
			continue
		match entry.get("kind", &"") as StringName:
			BattleRunRewardLedger.KIND_GOLD:
				gold_total += int(entry.get("amount", 0))
			BattleRunRewardLedger.KIND_RANDOM_CARD_REQUEST:
				random_card_total += int(entry.get("amount", 0))
			BattleRunRewardLedger.KIND_GOLD_DELTA:
				gold_total += int((entry.get("parameters", {}) as Dictionary).get("gold_delta", 0))
			BattleRunRewardLedger.KIND_OWNED_CARD_AWARD:
				awarded_card_names.append(String((entry.get("parameters", {}) as Dictionary).get("card_name", "资源卡")))
			BattleRunRewardLedger.KIND_RANDOM_EMBLEM_INSTANCE:
				random_emblem_names.append(String((entry.get("parameters", {}) as Dictionary).get("emblem_id", "基础纹章")))
	if gold_total == 0 and random_card_total <= 0 and awarded_card_names.is_empty() and random_emblem_names.is_empty():
		lines.append("本场奖励：无")
	else:
		lines.append("本场奖励" if settled else "本场奖励（待写回）")
		if gold_total != 0:
			lines.append("• 金币 %s%d" % ["+" if gold_total > 0 else "", gold_total])
		if random_card_total > 0:
			lines.append(
				"• 随机卡牌奖励 +%d" % random_card_total
				if settled
				else "• 待抽取随从 +%d" % random_card_total
			)
		for card_name: String in awarded_card_names:
			lines.append("• 获得资源卡：%s" % card_name)
		for emblem_name: String in random_emblem_names:
			lines.append("• 基础纹章：%s" % emblem_name)
	return "\n".join(lines)


func settle_current_battle(refresh_collection: bool = true, advance_maze: bool = true) -> Dictionary:
	if _battle_snapshot == null or battle_controller == null:
		return {
			"success": false,
			"status": BattleSettlementService.STATUS_FAILED,
			"reason": "missing_main_battle_context",
		}
	var previous_shop_rng: int = ordinary_shop_service.rng.state
	var previous_profile := profile_progress.capture_state()
	owned_card_collection.acquisition_context = {"kind": "battle_reward", "battle_id": String(_battle_snapshot.battle_instance_id)}
	var result := battle_settlement_service.settle(
		_battle_snapshot,
		battle_controller.permanent_growth_ledger.get_entries(),
		battle_controller.run_reward_ledger.get_entries(),
		owned_card_collection,
		run_reward_state,
		settlement_journal,
		battle_controller.get_owned_card_change_entries_for_settlement(),
		_build_card_definition_registry(),
		resource_board_state,
		_resolve_pending_random_cards,
		battle_controller.get_owned_card_statistics()
	)
	if not bool(result.get("success", false)):
		ordinary_shop_service.rng.state = previous_shop_rng
		profile_progress.restore_state(previous_profile)
	if bool(result.get("success", false)) and result.get("status") == BattleSettlementService.STATUS_COMMITTED and battle_controller.task_cards != null:
		if not battle_controller.task_cards.commit_to_collection(owned_card_collection): return {"success": false, "reason": "task_equipment_commit_failed"}
		profile_progress.run["ally_deaths"] = battle_controller.task_cards.ally_deaths
		if battle_controller.styx != null: profile_progress.run["frost_summons"] = battle_controller.styx.frost_count
	if bool(result.get("success", false)) and maze_controller != null and advance_maze:
		battle_controller.record_settled_card_supplies(result.get("random_card_awards", {}), owned_card_collection)
		maze_controller.resolve_secret_missions(result.get("expired_mission_rewards", {}))
		if not maze_controller.settle_battle(battle_controller.current_result in [BattleController.Result.PLAYER_VICTORY, BattleController.Result.DRAW], String(_battle_snapshot.battle_instance_id), battle_controller.hero_runtime):
			return {"success": false, "status": BattleSettlementService.STATUS_FAILED, "reason": "maze_settlement_failed"}
	if result.get("status") == BattleSettlementService.STATUS_COMMITTED:
		for entry: Dictionary in battle_controller.run_reward_ledger.get_entries():
			if entry.get("kind") == &"mining_count" and int(entry.get("side", -1)) == BattleSquadState.Side.PLAYER:
				profile_progress.note_discovery("resources", String(entry.get("parameters", {}).get("resource_card_id", "")))
		run_reward_state.pending_next_level_from_id = resource_board_state.level_id
		prepared_spell_instance_ids.clear()
		if refresh_collection:
			_refresh_spell_preparation_tray()
			_sync_legacy_collection_cards()
			_build_collection_cards()
			if maze_controller != null: maze_controller.refresh()
	return result


func _add_settled_emblem_rewards_to_library() -> void:
	if _battle_snapshot == null:
		return
	var entries := run_reward_state.drain_emblem_instances_for_battle(_battle_snapshot.battle_instance_id)
	for entry: Dictionary in entries:
		var sticker_state := {
			"instance_id": entry.get("emblem_instance_id", ""),
			"emblem_id": entry.get("emblem_id", ""),
			"temporary": false,
			"source": entry.get("source", "battle_reward"),
			"element_sticker": bool(entry.get("element_sticker", false)),
		}
		emblem_library.receive_stickers([sticker_state])
	_receive_pending_ground_stickers()


func _receive_pending_ground_stickers() -> void:
	# 将旧存档／旧奖励队列迁入唯一的贴纸页实例，迁入后移除旧队列来源。
	for item: Dictionary in run_reward_state.pending_ground_items.duplicate(true):
		if item.get("item_kind") != "emblem": continue
		var state := {"instance_id": item.get("instance_id", ""), "emblem_id": item.get("item_id", ""), "temporary": false, "source": item.get("source", "ground_reward"), "element_sticker": bool(item.get("element_sticker", false))}
		if emblem_library.receive_stickers([state]):
			run_reward_state.remove_ground_item(StringName(String(item.get("ground_id", ""))))


func _on_continue_next_level_pressed(discard_confirmed: bool = false) -> void:
	if maze_controller != null:
		maze_controller.continue_after_battle(discard_confirmed)
		return
	var completed_level := run_reward_state.pending_next_level_from_id
	var from_result := current_phase == GamePhase.RESULT and bool(_last_battle_settlement_result.get("success", false))
	if (not from_result and (current_phase != GamePhase.PREPARE or completed_level.is_empty())):
		return
	_close_toolbox_inspection(false)
	if completed_level.is_empty():
		completed_level = resource_board_state.level_id
	var level_number := int(String(completed_level).get_slice("_", 1)) + 1
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	if not start_new_resource_level(StringName("level_%06d" % level_number), rng):
		return
	_clear_battle_presentation_for_preparation()
	run_reward_state.pending_next_level_from_id = &""
	if battle_controller != null: battle_controller.clear_battle()
	_battle_snapshot = null
	_last_battle_settlement_result.clear()
	current_phase = GamePhase.PREPARE
	battle_result_panel.visible = false
	_clear_battle_log()
	_update_phase_label()
	_build_collection_cards()
	_receive_pending_ground_stickers()
	play_area_label.text = "已进入%s；资源板已按新关卡规则重新生成" % resource_board_state.level_id


func _on_developer_console_command_submitted(command: String) -> void:
	if not is_instance_valid(_developer_console):
		return
	var tokens := command.strip_edges().split(" ", false)
	if tokens.is_empty():
		return
	if tokens[0].to_lower() == "help":
		_show_developer_console_help()
		return
	if (tokens[0].to_lower() == "gold" and tokens.size() >= 2 and tokens[1].to_lower() == "set") or tokens[0] == "设置金币数":
		var amount_token := tokens[2] if tokens[0].to_lower() == "gold" and tokens.size() == 3 else (tokens[1] if tokens[0] == "设置金币数" and tokens.size() == 2 else "")
		_handle_developer_gold_command(amount_token)
		return
	if tokens[0].to_lower() == "add" and tokens.size() >= 2 and tokens[1].to_lower() == "card":
		_handle_developer_card_add_command(tokens.slice(2))
		return
	if tokens[0].to_lower() == "card":
		_handle_developer_card_command(tokens)
		return
	if tokens.size() == 2 and tokens[0].to_lower() == "wound" and tokens[1].to_lower() == "list":
		var wound_ids := PackedStringArray()
		for definition: Dictionary in emblem_library.get_definitions():
			if String(definition.get("status_kind", "emblem")) == "wound":
				wound_ids.append(String(definition.get("id", "")))
		_developer_console.append_output("可用伤势：" + "、".join(wound_ids))
		return
	if tokens.size() >= 3 and tokens[0].to_lower() == "wound" and tokens[1].to_lower() == "add":
		var requested_wound := " ".join(tokens.slice(2))
		for definition: Dictionary in emblem_library.get_definitions():
			if (
				String(definition.get("status_kind", "emblem")) == "wound"
				and requested_wound in [String(definition.get("id", "")), String(definition.get("name", ""))]
			):
				_developer_console.append_output(_add_developer_wound(definition))
				return
		_developer_console.append_output("找不到伤势 ID 或名称：" + requested_wound + "；可输入 wound list 查看。")
		return
	if tokens.size() == 2 and tokens[0].to_lower() == "sticker" and tokens[1].to_lower() == "list":
		var ids := PackedStringArray()
		for definition: Dictionary in emblem_library.get_definitions():
			if String(definition.get("status_kind", "emblem")) != "wound":
				ids.append(String(definition.get("id", "")))
		_developer_console.append_output("可用贴纸：" + "、".join(ids))
		return
	if tokens.size() != 3 or tokens[0].to_lower() != "sticker" or tokens[1].to_lower() != "add":
		_developer_console.append_output("命令格式无效。输入 help 查看用法。")
		return
	var requested_id := StringName(tokens[2])
	for definition: Dictionary in emblem_library.get_definitions():
		if StringName(String(definition.get("id", ""))) == requested_id:
			_developer_console.append_output(_add_developer_sticker(definition))
			return
	_developer_console.append_output("找不到贴纸 ID：" + String(requested_id) + "；可输入 sticker list 查看。")


func _show_developer_console_help() -> void:
	_developer_console.append_output("\n".join([
		"【卡牌与资源】",
		"card list [关键词]  按名称、ID 或卡包查找卡牌（含资源）。",
		"card list resource [关键词]  只查资源卡。",
		"add card <名称或ID>[后缀] [数量或x数量]  准备阶段加入本局收藏并保存，含资源卡。",
		"card add  与 add card 用法相同。",
		"card enemy add <资源名或ID>  准备阶段部署到敌方资源板。",
		"",
		"【卡牌外观后缀】",
		"卡面  -y 银闪、-j 金闪、-c 彩闪、-f 法线闪、-s 碎闪、-m 磨砂闪、-z 指纹闪",
		"卡图  -q 全息、-ch 超框",
		"不加后缀为普通外观。卡面可与卡图组合。",
		"add card 民兵-s-ch x3  添加 3 张碎闪超框民兵。",
		"",
		"【贴纸与伤势】",
		"sticker list / sticker add <贴纸ID>",
		"wound list / wound add <伤势ID或名称>",
		"",
		"【金币】",
		"gold set <非负整数> / 设置金币数 <非负整数>",
		"准备阶段设定本局金币并保存。",
	]), true)


func _handle_developer_gold_command(amount_text: String) -> void:
	_developer_console.append_output(_set_developer_gold(amount_text))


func _set_developer_gold(amount_text: String) -> String:
	if current_phase != GamePhase.PREPARE:
		return "设置金币数只允许在准备阶段执行。"
	if amount_text.is_empty() or amount_text.length() > 16:
		return "金币数须为 0 至 9007199254740991 之间的非负整数。"
	for index: int in amount_text.length():
		var codepoint := amount_text.unicode_at(index)
		if codepoint < 48 or codepoint > 57:
			return "金币数须为非负整数。"
	if amount_text.length() == 16 and amount_text > "9007199254740991":
		return "金币数超出可精确保存范围。"
	var requested_gold := int(amount_text)
	var previous_gold := run_reward_state.gold
	run_reward_state.gold = requested_gold
	_refresh_ordinary_shop_panel()
	var save_error := save_run_to_path(run_save_path)
	if save_error != OK:
		run_reward_state.gold = previous_gold
		_refresh_ordinary_shop_panel()
		return "保存失败（%s），余额已恢复为%d金币。" % [error_string(save_error), previous_gold]
	return "余额已设置为%d金币并保存。" % requested_gold


func _handle_developer_card_command(tokens: PackedStringArray) -> void:
	var action := tokens[1].to_lower() if tokens.size() >= 2 else ""
	if action == "list":
		var resources_only := tokens.size() >= 3 and tokens[2].to_lower() == "resource"
		var query := " ".join(tokens.slice(3 if resources_only else 2)).to_lower()
		var names: PackedStringArray = []
		for card: CardData in _build_card_definition_registry().values():
			if resources_only and card.card_type != CardData.CardType.RESOURCE:
				continue
			if query.is_empty() or query in String(card.id).to_lower() or query in card.display_name.to_lower() or CardPackRegistry.belongs_to_pack(card, StringName(query)):
				names.append("%s (%s)" % [card.display_name, card.id])
		names.sort()
		var heading := "可用资源：" if resources_only else "可用卡牌："
		_developer_console.append_output(heading + "、".join(names) if not names.is_empty() else "没有匹配的卡牌：" + query)
		return
	if action == "add":
		_handle_developer_card_add_command(tokens.slice(2))
		return
	if action == "enemy" and tokens.size() >= 4 and tokens[2].to_lower() == "add":
		var requested := " ".join(tokens.slice(3))
		var definition := _find_developer_card_definition(requested, true)
		if definition != null:
			_developer_console.append_output(_add_enemy_test_resource(definition))
		else:
			_developer_console.append_output("找不到资源卡 %s。输入 card list resource 查看。" % requested)
		return
	_developer_console.append_output("输入 help 查看 card list、add card 和 card enemy add 的用法。")


func _find_developer_card_definition(requested: String, resources_only: bool = false) -> CardData:
	var query := requested.to_lower()
	for card: CardData in _build_card_definition_registry().values():
		if resources_only and card.card_type != CardData.CardType.RESOURCE:
			continue
		if String(card.id).to_lower() == query or card.display_name == requested:
			return card
	return null


func _handle_developer_card_add_command(arguments: PackedStringArray) -> void:
	if arguments.is_empty():
		_developer_console.append_output("用法为 add card <名称或ID>[后缀] [数量或x数量]。输入 help 查看全部后缀。")
		return
	var card_tokens := arguments.duplicate()
	var amount_text := "1"
	if card_tokens.size() > 1:
		var possible_count := card_tokens[card_tokens.size() - 1].to_lower().trim_prefix("x")
		if possible_count.is_valid_int():
			amount_text = possible_count
			card_tokens.remove_at(card_tokens.size() - 1)
	if not amount_text.is_valid_int() or int(amount_text) < 1 or int(amount_text) > 100:
		_developer_console.append_output("数量须为1至100的整数；例：add card 民兵-s-ch x3。")
		return
	var card_spec := _parse_developer_card_spec(" ".join(card_tokens))
	var requested := String(card_spec.get("name", ""))
	if requested.is_empty():
		_developer_console.append_output("卡牌名称不能为空；例：add card 民兵-s-ch。")
		return
	var definition := _find_developer_card_definition(requested)
	if definition == null:
		_developer_console.append_output("找不到卡牌ID或名称：%s；输入 card list <关键词> 查看。可在名称后加工艺后缀，如 -s-ch（碎闪超框）。" % requested)
		return
	_developer_console.append_output(_add_developer_cards(definition, int(amount_text), int(card_spec.surface) as CardAppearance.Surface, int(card_spec.art) as CardAppearance.Art))


func _add_developer_cards(definition: CardData, count: int, surface: CardAppearance.Surface, art: CardAppearance.Art) -> String:
	if current_phase != GamePhase.PREPARE:
		return "只能在准备阶段加入测试卡牌。"
	if definition.is_unique_while_owned() and (count > 1 or int(ordinary_shop_service.count_owned_cards(owned_card_collection.get_cards()).get(definition.id, 0)) > 0):
		return "物品卡与IV级卡同名最多持有1张，未添加。"
	var previous := owned_card_collection.capture_state()
	var source_rng := RandomNumberGenerator.new()
	if maze_controller != null:
		source_rng = maze_controller.run.rng
	else:
		source_rng.randomize()
	var previous_rng_state := source_rng.state
	var creation_failed := false
	for _index: int in count:
		# F2 是指定实例的调试入口，正常教学奖励仍经过资源内容过滤。
		var owned := owned_card_collection.create_card(definition, source_rng, [], false, {}, true)
		if owned == null:
			creation_failed = true
			break
		owned.surface_finish = surface
		owned.art_finish = art
	if creation_failed:
		owned_card_collection.restore_state(previous)
		source_rng.state = previous_rng_state
		_sync_legacy_collection_cards()
		return "加卡未完成，收藏状态已恢复。"
	_sync_legacy_collection_cards()
	var save_error := save_run_to_path(run_save_path)
	var feedback: String
	if save_error != OK:
		owned_card_collection.restore_state(previous)
		source_rng.state = previous_rng_state
		_sync_legacy_collection_cards()
		feedback = "保存失败（%s），本次加卡已回退。" % error_string(save_error)
	else:
		var appearance_text := "%s／%s" % [CardAppearance.SURFACE_LABELS[surface], CardAppearance.ART_LABELS[art]]
		feedback = "已加入真实收藏并保存：%s (%s) ×%d；%s。可用收藏类型／搜索筛选查找。" % [definition.display_name, definition.id, count, appearance_text]
	_build_collection_cards()
	_refresh_resource_preparation_trays()
	return feedback


func _parse_developer_card_spec(value: String) -> Dictionary:
	var parts := value.split("-", false)
	var surface := CardAppearance.Surface.PLAIN
	var art := CardAppearance.Art.PLAIN
	while parts.size() > 1:
		var modifier := parts[parts.size() - 1].to_lower()
		if modifier == "ch":
			art = CardAppearance.Art.OVERFRAME
			parts.remove_at(parts.size() - 1)
		elif modifier == "y":
			surface = CardAppearance.Surface.SILVER
			parts.remove_at(parts.size() - 1)
		elif modifier == "j":
			surface = CardAppearance.Surface.GOLD
			parts.remove_at(parts.size() - 1)
		elif modifier == "c":
			surface = CardAppearance.Surface.RAINBOW
			parts.remove_at(parts.size() - 1)
		elif modifier == "s":
			surface = CardAppearance.Surface.FRACTURED
			parts.remove_at(parts.size() - 1)
		elif modifier == "f":
			surface = CardAppearance.Surface.EMBOSSED
			parts.remove_at(parts.size() - 1)
		elif modifier == "q":
			art = CardAppearance.Art.HOLOGRAPHIC
			parts.remove_at(parts.size() - 1)
		elif modifier == "m":
			surface = CardAppearance.Surface.FROSTED
			parts.remove_at(parts.size() - 1)
		elif modifier == "z":
			surface = CardAppearance.Surface.FINGERPRINT
			parts.remove_at(parts.size() - 1)
		else:
			break
	return {
		"name": "-".join(parts),
		"surface": surface,
		"art": art,
	}


func _add_enemy_test_resource(definition: CardData) -> String:
	if current_phase != GamePhase.PREPARE:
		return "只能在准备阶段部署敌方测试资源。"
	var sequence: int = resource_board_state.level_resource_cards.enemy.size() + 1
	var owned := OwnedCard.new()
	owned.initialize(definition, StringName("enemy_resource_%04d" % sequence), sequence)
	var occupied: Dictionary = {}
	var disabled: Dictionary = {}
	for cell in resource_board_state.disabled_by_side["enemy"]: disabled[cell] = true
	for placement: Dictionary in resource_board_state.deployments["enemy"].values():
		var origin := Vector2i(placement.anchor[0], placement.anchor[1])
		for pair in placement.shape: occupied[origin + Vector2i(pair[0], pair[1])] = true
	var layout := preload("res://scripts/data/resource_hex_layout.gd")
	for anchor in layout.valid_cells():
		if not layout.can_place(owned.resource_shape, anchor, occupied, disabled): continue
		if resource_board_state.deploy_level_resource("enemy", owned, anchor):
			_refresh_resource_preparation_trays()
			return "已部署敌方测试资源：%s（%d格），不加入玩家收藏。" % [definition.display_name, owned.resource_shape.size()]
	return "敌方资源板没有可用位置，未改变状态。"


func _add_developer_sticker(definition: Dictionary) -> String:
	if current_phase != GamePhase.PREPARE:
		return "只能在准备阶段新增测试贴纸。"
	var emblem_id := StringName(String(definition.get("id", "")))
	if emblem_id.is_empty() or not is_instance_valid(emblem_library):
		return "贴纸定义无效。"
	if emblem_id == &"万能贴纸":
		if _has_universal_sticker_in_collection_or_bag():
			return "万能贴纸已持有，不能重复加入。"
	var instance_id := StringName(
		"dev_sticker_%s_%04d" % [String(emblem_id), _next_developer_emblem_instance]
	)
	var state := {
		"instance_id": instance_id,
		"emblem_id": emblem_id,
		"temporary": false,
		"source": "developer_console",
		"element_sticker": definition.get("target", "emblem") == "rune",
	}
	if not emblem_library.return_sticker(state):
		return "贴纸实例无效或已存在；没有新增实例。"
	_next_developer_emblem_instance += 1
	return "已加入 %s（共%d枚）" % [String(emblem_id), emblem_library.get_inventory_state().size()]


func _add_developer_wound(definition: Dictionary) -> String:
	if current_phase != GamePhase.PREPARE:
		return "只能在准备阶段新增测试伤势。"
	var wound_id := StringName(String(definition.get("id", "")))
	if wound_id.is_empty() or not is_instance_valid(emblem_library):
		return "伤势定义无效。"
	var instance_id := StringName("dev_wound_%s_%04d" % [String(wound_id), _next_developer_emblem_instance])
	var state := {
		"kind": "wound",
		"instance_id": instance_id,
		"wound_id": wound_id,
		"level": int(definition.get("level", 1)),
		"temporary": false,
		"source": "developer_console",
	}
	if not emblem_library.return_sticker(state):
		return "伤势实例无效或已存在；没有新增伤势。"
	_next_developer_emblem_instance += 1
	return "已将伤势 %s 加入贴纸页（共%d枚）" % [String(wound_id), emblem_library.get_inventory_state().size()]


func _has_universal_sticker_in_collection_or_bag() -> bool:
	for item: Dictionary in emblem_library.get_inventory_state():
		if StringName(String(item.get("emblem_id", ""))) == &"万能贴纸":
			return true
	for owned: OwnedCard in owned_card_collection.get_cards():
		for state: Dictionary in owned.rune_stickers:
			if StringName(String(state.get("emblem_id", ""))) == &"万能贴纸":
				return true
	return false


func _has_universal_sticker_on_owned_cards() -> bool:
	for owned: OwnedCard in owned_card_collection.get_cards():
		for state: Dictionary in owned.rune_stickers:
			if StringName(String(state.get("emblem_id", ""))) == &"万能贴纸":
				return true
	return false


func _sticker_instance_is_attached(instance_id: StringName) -> bool:
	if instance_id.is_empty():
		return false
	for owned: OwnedCard in owned_card_collection.get_cards():
		for state: Dictionary in owned.emblem_slots:
			if StringName(String(state.get("instance_id", ""))) == instance_id:
				return true
		for state: Dictionary in owned.rune_stickers:
			if StringName(String(state.get("instance_id", ""))) == instance_id:
				return true
		for state: Dictionary in owned.wound_slots:
			if StringName(String(state.get("instance_id", ""))) == instance_id:
				return true
	return false


func _format_positive_result_amount(amount: float) -> String:
	if is_equal_approx(amount, roundf(amount)):
		return "+%d" % roundi(amount)
	return "+%s" % BattleLogEntry.format_number(amount)


func _restore_battle_result_layout(restore_preparation_state: bool = true) -> void:
	# 当前排位会被召唤挤动；原小队按战前排位恢复，生成单位在独立统计窗中显示。
	if restore_preparation_state:
		_restore_battle_snapshot()
	elif _battle_snapshot != null:
		battle_seed_spin.value = _battle_snapshot.battle_seed
		_restore_battle_rows(true)
	_battle_state_slots.clear()
	for state: BattleSquadState in battle_controller.get_all_states():
		var row := _row_for_battle_key(state.initial_row_key)
		if row == null:
			continue
		var row_slots := row.get_squads()
		if state.initial_formation_index < 0 or state.initial_formation_index >= row_slots.size():
			continue
		var slot := row_slots[state.initial_formation_index] as BoardSlot
		_battle_state_slots[state] = slot
		slot.show_battle_result_statistics(
			state.get_battle_statistics(),
			not state.alive,
			state.get_effective_action_type()
		)


func _get_other_battle_states() -> Array[BattleSquadState]:
	var states: Array[BattleSquadState] = []
	if battle_controller != null:
		for state: BattleSquadState in battle_controller.get_all_states():
			if state.initial_formation_index < 0:
				states.append(state)
	return states


func _format_other_battle_statistics() -> String:
	var lines: PackedStringArray = ["战中生成单位的实际生效数据；同名单位分别记录。"]
	for state: BattleSquadState in _get_other_battle_states():
		var names: PackedStringArray = []
		for card: CardData in state.squad_data.horizontal_cards:
			names.append(card.display_name)
		var statistics := state.get_battle_statistics()
		lines.append("\n%s · %s · #%d · %s" % [
			"我方" if state.side == BattleSquadState.Side.PLAYER else "敌方",
			"／".join(names), state.runtime_id, "存活" if state.alive else "阵亡",
		])
		lines.append("造成伤害 %s　承受伤害 %s　治疗 %s　给予护甲 %s" % [
			BattleLogEntry.format_number(statistics.damage_dealt),
			BattleLogEntry.format_number(statistics.damage_taken),
			BattleLogEntry.format_number(statistics.healing_done),
			BattleLogEntry.format_number(statistics.armor_granted),
		])
		var damage_by_action: Dictionary = statistics.damage_dealt_by_action
		var damage_parts: PackedStringArray = []
		for action: int in [CardData.ActionType.MELEE, CardData.ActionType.RANGED, CardData.ActionType.MAGIC]:
			if float(damage_by_action.get(action, 0.0)) > 0.0:
				damage_parts.append("%s %s" % [CardData.get_action_type_name_for(action as CardData.ActionType), BattleLogEntry.format_number(damage_by_action[action])])
		if not damage_parts.is_empty():
			lines.append("伤害构成：" + "　".join(damage_parts))
	return "\n".join(lines)


func _show_other_battle_statistics() -> void:
	if current_phase != GamePhase.RESULT or _get_other_battle_states().is_empty():
		return
	if not is_instance_valid(_other_battle_statistics_dialog):
		_other_battle_statistics_dialog = AcceptDialog.new()
		_other_battle_statistics_dialog.name = "OtherBattleStatisticsDialog"
		_other_battle_statistics_dialog.title = "其他单位战斗数据"
		_other_battle_statistics_dialog.process_mode = Node.PROCESS_MODE_ALWAYS
		_other_battle_statistics_dialog.get_ok_button().text = "关闭"
		add_child(_other_battle_statistics_dialog)
		_other_battle_statistics_text = RichTextLabel.new()
		_other_battle_statistics_text.custom_minimum_size = Vector2(640, 330) # 统计正文最小尺寸，为窗口底部关闭按钮留空间
		_other_battle_statistics_text.add_theme_font_override("normal_font", BATTLE_LOG_FONT)
		_other_battle_statistics_text.add_theme_font_size_override("normal_font_size", 14) # 其他单位统计字号
		_other_battle_statistics_text.scroll_active = true
		_other_battle_statistics_dialog.add_child(_other_battle_statistics_text)
	_other_battle_statistics_text.text = _format_other_battle_statistics()
	_other_battle_statistics_text.scroll_to_line(0)
	_other_battle_statistics_dialog.popup_centered(OTHER_BATTLE_STATISTICS_DIALOG_SIZE)


func _connect_board_rows() -> void:
	for row: BattlefieldRow in _preparation_rows():
		row.squads_changed.connect(_on_battlefield_squads_changed)
		row.card_inspection_requested.connect(_on_card_inspection_requested)
		if row in [enemy_back_row, enemy_front_row] and not is_instance_valid(lineup_workspace):
			row.set_drag_enabled(false)
			continue
		row.stacking_allowed = _can_stack_cards
		row.board_slot_clicked.connect(_on_board_slot_clicked)
		row.card_dropped.connect(_on_board_card_dropped)
		row.card_click_carry_requested.connect(_on_click_carry_requested)


func _preparation_rows() -> Array[BattlefieldRow]:
	return [front_row, back_row, enemy_front_row, enemy_back_row]


func _editable_battlefield_rows() -> Array[BattlefieldRow]:
	if is_instance_valid(lineup_workspace) and lineup_workspace.editing_enemy():
		return [enemy_front_row, enemy_back_row]
	return [front_row, back_row]


func record_secret_mission_progress(goal: int, eligible: Array[OwnedCard]) -> void:
	for item: OwnedCard in eligible:
		if not item.tracks_mission(goal) or item.mission_complete(): continue
		item.progress_by_source[OwnedCard.MISSION_PROGRESS] = int(item.progress_by_source.get(OwnedCard.MISSION_PROGRESS, 0)) + 1
		_queue_secret_mission_check()


func _queue_secret_mission_check() -> void:
	if _secret_mission_check_queued or maze_controller == null: return
	_secret_mission_check_queued = true
	_check_secret_missions.call_deferred()


func _check_secret_missions() -> void:
	if current_phase != GamePhase.PREPARE or _rune_scraper_mode or _inspection_placement_in_progress:
		_secret_mission_check_queued = false
		return
	for row: BattlefieldRow in [front_row, back_row]:
		for slot: BoardSlot in row.get_squads():
			var squad := slot.get_squad_data()
			if squad == null: continue
			var item := squad.get_equipped_item()
			var wearer := squad.get_effect_source_instance()
			if item != null and wearer != null and item.tracks_mission(OwnedCard.MissionGoal.FULL_SLOTS) and wearer.has_full_mission_slots():
				item.progress_by_source[OwnedCard.MISSION_PROGRESS] = 1
	if owned_card_collection.get_cards().any(func(item: OwnedCard) -> bool: return item.mission_complete()):
		var previous: Dictionary = maze_controller._capture_transaction()
		maze_controller._commit_transaction(previous)
	_secret_mission_check_queued = false


func _on_battlefield_squads_changed() -> void:
	_queue_run_diagnostic()
	_queue_secret_mission_check()
	if _battlefield_clock_check_queued:
		return
	if maze_controller != null and current_phase == GamePhase.PREPARE: maze_controller.show_task_hint.call_deferred()
	_battlefield_clock_check_queued = true
	_reset_rune_flow_if_no_battlefield_effects.call_deferred()


func _reset_rune_flow_if_no_battlefield_effects() -> void:
	_battlefield_clock_check_queued = false
	if is_instance_valid(celestial_indicators):
		celestial_indicators._sync_tray()
	var profile_started_usec := Time.get_ticks_usec() if _equipment_drop_profile_active else 0
	# 跨排移动会先移除后加入；延迟到事务结束再检查，避免中途误重置。
	if not _battlefield_has_active_rune_effects():
		CardView.reset_active_rune_flow()
	_refresh_preparation_effect_preview()
	if profile_started_usec > 0:
		_record_equipment_drop_profile_duration(
			&"deferred_board_refresh",
			Time.get_ticks_usec() - profile_started_usec
		)


func _battlefield_has_active_rune_effects() -> bool:
	for row: BattlefieldRow in [front_row, back_row]:
		for slot: BoardSlot in row.get_squads():
			for card_view: CardView in slot.get_card_views():
				if not card_view.get_highlighted_rune_indices().is_empty():
					return true
	return false


# --- 收藏视图构建与选中状态 ---
func _build_collection_cards(
	entering_card: CardData = null,
	entry_global_position: Variant = null,
	reuse_unchanged: bool = false
) -> void:
	if is_instance_valid(lineup_workspace):
		lineup_workspace.refill_palette()
		entry_global_position = null
	var profile_started_usec := Time.get_ticks_usec() if _equipment_drop_profile_active else 0
	_clear_page_turn_overlay()
	current_collection_page = clampi(
		current_collection_page,
		0,
		get_collection_spread_count() - 1
	)
	_update_collection_book_mode_visuals()
	# 出售／撕卡只删除目标实例；其他卡面可保留。成长、存档恢复等仍完整刷新。
	var reusable_slots: Dictionary = {}
	for child: Node in collection_card_row.get_children():
		if reuse_unchanged and child.has_meta("owned_card"):
			var existing_owned := child.get_meta("owned_card") as OwnedCard
			if existing_owned != null:
				reusable_slots[existing_owned] = child
				continue
		collection_card_row.remove_child(child)
		child.queue_free()

	var filtered_cards := get_displayed_collection_cards()
	var slots := _collection_spread_slots(filtered_cards, reusable_slots)
	for index in slots.size():
		var slot := slots[index] as Control
		if slot.get_parent() == null: collection_card_row.add_child(slot)
		collection_card_row.move_child(slot, index)
		if entering_card != null and entry_global_position is Vector2 and slot.get_child_count() > 0:
			var view := slot.get_child(0) as CardView
			if view.card_data == entering_card:
				_animate_collection_card_entry.call_deferred(view, entry_global_position as Vector2)
	_plan_collection_pages(filtered_cards)
	for unused: Control in reusable_slots.values():
		collection_card_row.remove_child(unused)
		unused.queue_free()
	if profile_started_usec > 0:
		_record_equipment_drop_profile_duration(
			&"collection_rebuild_total",
			Time.get_ticks_usec() - profile_started_usec
		)
	_refresh_resource_preparation_trays()
	if is_instance_valid(_shop_exchange_panel) and _shop_exchange_panel.visible: _refresh_shop_exchange()


func _plan_collection_pages(cards: Array[CardData], distance := 1, previous: Array[Node] = []) -> void:
	if current_world_view != WorldView.COLLECTION or collection_bookmark_active or is_instance_valid(lineup_workspace):
		_adjacent_pages.plan([])
	else:
		_adjacent_pages.plan(cards, distance, previous)


func _collection_ghost(owned: OwnedCard) -> bool:
	return _is_owned_card_deployed(owned) or _is_spell_prepared(owned) or _is_owned_card_in_service(owned)


func _collection_spread_slots(cards: Array[CardData], reusable: Dictionary, turning := false) -> Array[Node]:
	var start := current_collection_page * COLLECTION_SLOTS_PER_PAGE
	var slots: Array[Node] = []
	for index in COLLECTION_SLOTS_PER_PAGE:
		var slot: Control
		var collection_index := -1
		if start + index >= cards.size():
			slot = Control.new()
			slot.custom_minimum_size = Vector2(127, 158)
			slot.size = slot.custom_minimum_size
			slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		else:
			var card := cards[start + index]
			var owned := _get_owned_card_for_collection_index(cards, start + index)
			var ghost := _collection_ghost(owned) if owned else _is_card_deployed(card)
			if turning and owned:
				slot = _adjacent_pages.take(owned, ghost)
			elif reusable.has(owned) and reusable[owned].get_meta("is_deployed_ghost") == ghost:
				slot = reusable[owned]
				reusable.erase(owned)
			if slot == null:
				slot = _create_collection_card_slot(card, ghost, true, owned)
			else:
				slot.visible = not _is_collection_card_arriving(owned)
			collection_index = collection_cards.find(card)
		slot.position = _collection_slot_position(index)
		slot.set_meta("collection_index", collection_index)
		slots.append(slot)
	return slots


func _find_collection_slot_for_owned_card(owned_card: OwnedCard) -> Control:
	if owned_card == null:
		return null
	for slot: Control in _get_collection_card_slots(true):
		if slot.has_meta("owned_card") and slot.get_meta("owned_card") == owned_card:
			return slot
	return null


func _animate_returned_equipment_entries(entries: Array[Dictionary]) -> void:
	for entry: Dictionary in entries:
		var owned_item := entry.get("owned_card") as OwnedCard
		var slot := _find_collection_slot_for_owned_card(owned_item)
		if slot == null or slot.get_child_count() == 0:
			continue
		_animate_collection_card_entry.call_deferred(
			slot.get_child(0) as CardView,
			entry.get("global_position", Vector2.ZERO) as Vector2
		)


func _capture_returned_equipment_entries(slot: BoardSlot, result_squad: SquadData) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if not is_instance_valid(slot): return entries
	var squad := slot.get_squad_data()
	if squad == null: return entries
	for item: OwnedCard in squad.get_equipped_items():
		if result_squad.has_equipped_item(item): continue
		var indicator := slot.get_equipment_indicator(item)
		entries.append({"owned_card": item, "global_position": indicator.global_position if is_instance_valid(indicator) else slot.global_position})
		squad.unequip_item(item)
	if not entries.is_empty(): slot.set_squad_data(squad)
	return entries


func _create_collection_card_slot(
	card_data: CardData,
	is_deployed_ghost: bool = false,
	interactive: bool = true,
	owned_card: OwnedCard = null
) -> Control:
	var slot := Control.new()
	slot.custom_minimum_size = (
		Vector2(99, 136) * collection_card_scale
		+ COLLECTION_CARD_SAFE_PADDING * 2.0
	)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.set_meta("is_deployed_ghost", is_deployed_ghost)
	if owned_card != null:
		slot.set_meta("owned_card", owned_card)
		# 记录卡面生成时的状态。单卡可能在翻走之前就发生变化。
		if not is_instance_valid(lineup_workspace):
			slot.set_meta("prepared_state", owned_card.capture_state())
		slot.visible = not _is_collection_card_arriving(owned_card)

	var card_view := CARD_VIEW_SCENE.instantiate() as CardView
	card_view.show_new_card_marker = true
	card_view.position = (
		COLLECTION_CARD_SAFE_PADDING
		+ Vector2(99, 136)
		* (collection_card_scale - 1.0)
		* 0.5
	)
	card_view.scale = Vector2(collection_card_scale, collection_card_scale)
	card_view.set_card_data(card_data)
	card_view.set_owned_card(owned_card)
	card_view.collection_return_requested.connect(
		_animate_collection_card_entry
	)
	if is_deployed_ghost:
		card_view.modulate.a = CardView.COLLECTION_DRAG_GHOST_ALPHA
		card_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_view.configure_drag_source(false)
	elif interactive:
		card_view.card_clicked.connect(_on_collection_card_clicked)
		card_view.inspection_requested.connect(_on_card_inspection_requested)
		card_view.click_carry_requested.connect(
			_on_click_carry_requested
		)
		card_view.configure_drag_source(
			current_phase == GamePhase.PREPARE,
			&"collection",
			null,
			slot
		)
	else:
		card_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_view.configure_drag_source(false)

	slot.add_child(card_view)
	return slot


func _get_owned_card_for_collection_index(
	filtered_cards: Array[CardData],
	filtered_index: int
) -> OwnedCard:
	if is_instance_valid(lineup_workspace): return lineup_workspace.palette_card_at(filtered_index)
	if filtered_index < 0 or filtered_index >= filtered_cards.size():
		return null
	var target := filtered_cards[filtered_index]
	var occurrence := 0
	for index: int in filtered_index:
		if filtered_cards[index] == target:
			occurrence += 1
	var seen := 0
	var candidates: Array[OwnedCard] = recently_returned_owned_cards if collection_bookmark_active else owned_card_collection.get_cards()
	for owned_card: OwnedCard in candidates:
		if owned_card.card_data != target:
			continue
		if seen == occurrence:
			return owned_card
		seen += 1
	return null


func _is_card_deployed(card_data: CardData) -> bool:
	for row: BattlefieldRow in [front_row, back_row]:
		for slot: BoardSlot in row.get_squads():
			var squad_data := slot.get_squad_data()
			if squad_data != null and squad_data.contains(card_data):
				return true
			if squad_data != null and squad_data.get_equipped_items().any(func(item: OwnedCard) -> bool: return item.card_data == card_data):
				return true
	return false


func _is_owned_card_deployed(owned_card: OwnedCard) -> bool:
	if owned_card == null:
		return false
	for side in ["player", "enemy"]:
		if resource_board_state.deployments.get(side, {}).has(String(owned_card.instance_id)):
			return true
	# 阵容编辑桌共用一套收藏模板，双方已放置的实例都必须保留。
	var rows := _preparation_rows() if is_instance_valid(lineup_workspace) else _editable_battlefield_rows()
	for row: BattlefieldRow in rows:
		for slot: BoardSlot in row.get_squads():
			var squad := slot.get_squad_data()
			if squad == null:
				continue
			if squad.has_equipped_item(owned_card):
				return true
			for member_data: CardData in squad.horizontal_cards:
				if squad.get_owned_card(member_data) == owned_card:
					return true
	return false


func _collection_slot_position(index: int) -> Vector2:
	var page_side := index / 6
	var side_index := index % 6
	return Vector2(
		float(page_side) * COLLECTION_PAGE_STEP_X + float(side_index % 3) * COLLECTION_SLOT_STEP.x,
		float(side_index / 3) * COLLECTION_SLOT_STEP.y
	)


func _select_first_collection_card() -> void:
	if collection_cards.is_empty():
		_select_card(null)
		return

	_select_card(collection_cards[0])


func _on_collection_card_clicked(card_data: CardData) -> void:
	selected_board_row = null
	selected_board_slot = null
	_select_card(card_data)
	_refresh_drag_availability()


func _on_card_inspection_requested(
	card_view: CardView,
	card_data: CardData,
	owned_card: OwnedCard
) -> void:
	if card_data == null or is_instance_valid(_inspection_overlay):
		return
	_open_card_inspection(card_data, owned_card, card_view)


func open_paused_card_inspection_at(canvas_position: Vector2) -> bool:
	if not can_hover_paused_battle(): return false
	if maze_controller != null and maze_controller._battle_intro_pending():
		return maze_controller.open_intro_card_at(canvas_position)
	var spell_tray := find_paused_spell_tray_at(canvas_position)
	if spell_tray != null and spell_tray.inspect_at(canvas_position):
		return is_instance_valid(_inspection_overlay)
	for node: Node in get_tree().get_nodes_in_group("card_indicator_views"):
		var indicator := node as Control
		if indicator == null or not indicator.is_visible_in_tree(): continue
		var local := indicator.get_global_transform_with_canvas().affine_inverse() * canvas_position
		if indicator.inspect_at(local): return is_instance_valid(_inspection_overlay)
	var target_view := find_battle_card_at(canvas_position)
	if target_view == null:
		return false
	_on_card_inspection_requested(
		target_view,
		target_view.card_data,
		target_view.get_owned_card()
	)
	return is_instance_valid(_inspection_overlay)


func can_hover_paused_battle() -> bool:
	return (
		get_tree().paused
		and current_phase == GamePhase.BATTLE
		and is_visible_in_tree()
		and not _escape_pause_menu.blocks_gameplay()
		and not is_instance_valid(battle_reward_chest)
		and not is_instance_valid(_inspection_overlay)
		and not is_instance_valid(_toolbox_overlay)
	)


func find_paused_spell_tray_at(canvas_position: Vector2) -> Control:
	if battle_log_panel.visible and battle_log_panel.get_global_rect().has_point(canvas_position): return null
	for tray: Control in [enemy_spell_preparation_tray, spell_preparation_tray]:
		if is_instance_valid(tray) and tray.has_spell_at(canvas_position): return tray
	return null


func find_battle_card_at(canvas_position: Vector2) -> CardView:
	if battle_log_panel.visible and battle_log_panel.get_global_rect().has_point(canvas_position):
		return null
	var target_view: CardView
	var target_z := RenderingServer.CANVAS_ITEM_Z_MIN
	for node: Node in get_tree().get_nodes_in_group("card_views"):
		if not node is CardView:
			continue
		var candidate := node as CardView
		if (
			candidate.get_viewport() != get_viewport()
			or not is_ancestor_of(candidate)
			or not candidate.is_visible_in_tree()
			or candidate.mouse_filter == Control.MOUSE_FILTER_IGNORE
			or candidate.card_data == null
			or candidate.is_snapshot_mode()
		):
			continue
		var slot := candidate._drag_source_slot as SquadView
		if is_instance_valid(slot) and slot.is_death_dissolving(): continue
		var local_position := (
			candidate.get_global_transform_with_canvas().affine_inverse()
			* canvas_position
		)
		if candidate._has_point(local_position):
			var candidate_z := _get_canvas_draw_z(candidate)
			# 分组查询按树顺序返回，层级相同时后绘制的卡优先。
			if target_view == null or candidate_z >= target_z:
				target_view = candidate
				target_z = candidate_z
	return target_view


func _get_canvas_draw_z(item: CanvasItem) -> int:
	var effective_z := item.z_index
	var parent := item.get_parent() as CanvasItem
	if item.z_as_relative and parent != null:
		effective_z += _get_canvas_draw_z(parent)
	return clampi(effective_z, RenderingServer.CANVAS_ITEM_Z_MIN, RenderingServer.CANVAS_ITEM_Z_MAX)


func _build_inspection_overlay(title_text: String, help_text: String) -> void:
	_close_toolbox_inspection(false)
	_inspection_overlay = CardInspectionOverlayScript.new()
	_inspection_overlay.name = "CardInspectionOverlay"
	_inspection_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_inspection_overlay.z_index = 4000
	_inspection_overlay.cancel_carry_if_active = _cancel_inspection_carry_from_overlay
	_inspection_overlay.close_requested.connect(_close_card_inspection)
	_inspection_overlay.pointer_position = CrtProjection.viewport_mouse(get_viewport())
	add_child(_inspection_overlay)

	var dim := ColorRect.new()
	dim.name = "InspectionDim"
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.015, 0.02, 0.025, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(_on_inspection_dim_gui_input)
	_inspection_overlay.add_child(dim)
	_inspection_dim = dim

	var title := _make_label(
		title_text,
		Vector2(24, 14),
		Vector2(480, 28)
	)
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color("f5df9b"))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.z_index = 20
	_inspection_overlay.add_child(title)

	var help := _make_label(
		help_text,
		Vector2(24, 42),
		Vector2(680, 22)
	)
	help.name = "InspectionHelp"
	help.add_theme_font_size_override("font_size", 10)
	help.add_theme_color_override("font_color", Color("d9e5df"))
	help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	help.z_index = 20
	_inspection_overlay.add_child(help)



func _open_card_inspection(card_data: CardData, owned_card: OwnedCard, source_view: Control = null, read_only: bool = false, hidden_offer: Dictionary = {}, prepared_surface: InspectionCardSurface = null) -> void:
	_close_toolbox_inspection(false)
	_finish_rune_scraper_mode()
	_cancel_click_carry()
	var source_card := source_view.card as CardView if source_view is InspectionCardSurface else source_view as CardView
	_inspection_closing = false
	_inspection_previous_tree_paused = get_tree().paused
	if (
		current_phase == GamePhase.BATTLE
		and _inspection_previous_tree_paused
		and not _manual_pause_requested
		and not _task_hint_pause_requested
		and not _special_spell_pause_requested
	):
		_manual_pause_requested = true
	_inspection_pause_requested = current_phase == GamePhase.BATTLE
	_inspection_effect_layer_was_visible = (
		battle_effect_layer.visible if is_instance_valid(battle_effect_layer) else true
	)
	_inspection_card_data = card_data
	_inspection_owned_card = owned_card
	_inspection_has_library_toolbox = (
		not read_only and current_phase == GamePhase.PREPARE
		and card_data != null
		and (card_data.card_type == CardData.CardType.MINION or is_instance_valid(_card_pack_opening))
		and is_instance_valid(emblem_library)
		and _emblem_library_parent != null
	)
	var retain_library := is_instance_valid(_card_pack_opening) and _inspection_library_transform_saved
	_inspection_read_only = read_only
	if _inspection_has_library_toolbox:
		_inspection_library_expanded = false if is_instance_valid(_card_pack_opening) else _last_minion_inspection_library_expanded
	_build_inspection_overlay(
		"卡牌检视" + ("（战斗中只读）" if current_phase == GamePhase.BATTLE else ""),
		("商店卡牌只读；" if read_only else ("准备阶段：拖动纹章到卡牌上的金色2×2点；" if current_phase == GamePhase.PREPARE else "战斗检视为只读；")) + "点击暗幕、右键或按 Esc 关闭"
	)

	_inspection_card_view = prepared_surface.card if prepared_surface != null else (SHOP_CARD_VIEW_SCENE if not hidden_offer.is_empty() else CARD_VIEW_SCENE).instantiate() as CardView
	_inspection_card_view.name = "InspectionCard"
	_inspection_card_view.position = Vector2.ZERO
	_inspection_card_view.pivot_offset = Vector2.ZERO
	_inspection_card_view.scale = Vector2.ONE
	_inspection_card_view.z_index = 25
	if prepared_surface == null:
		_inspection_card_view.set_card_data(card_data)
		_inspection_card_view.set_owned_card(owned_card)
	if is_instance_valid(source_card):
		_inspection_card_view.set_effect_row(source_card.get_effect_row())
	if not hidden_offer.is_empty():
		_inspection_card_view.configure_hidden(card_data, hidden_offer)
	var show_stat_breakdown := current_phase != GamePhase.BATTLE and card_data.card_type == CardData.CardType.MINION
	_inspection_card_view.set_inspection_stat_breakdown(show_stat_breakdown)
	var inspection_squad := _find_squad_for_owned_card(owned_card)
	if inspection_squad == null and current_phase in [GamePhase.PREPARE, GamePhase.BATTLE] and is_instance_valid(source_card):
		for slot: BoardSlot in _battle_state_slots.values():
			if is_instance_valid(slot) and slot.get_card_view(card_data) == source_card:
				inspection_squad = slot.get_squad_data()
				break
	_refresh_inspection_stat_preview(inspection_squad)
	var inspection_battle_state := _find_battle_state_for_squad(inspection_squad)
	if inspection_battle_state != null:
		_inspection_card_view.set_battle_stat_baselines(inspection_battle_state.get_display_base_stats(inspection_battle_state.get_active_rune_slots()))
		_inspection_card_view.set_battle_action_type(
			inspection_battle_state.runtime_action_type_override as CardData.ActionType
			if inspection_battle_state.runtime_action_type_override >= 0
			else inspection_battle_state.get_effective_action_type()
		)
		_inspection_card_view.set_battle_target_weight(
			battle_controller.get_effective_target_weight(inspection_battle_state)
		)
		_inspection_card_view.set_battle_action_value(
			inspection_battle_state.get_display_action_value()
		)
		_inspection_card_view.set_battle_vitals(
			inspection_battle_state.displayed_health,
			inspection_battle_state.displayed_armor
		)
		_inspection_card_view.set_battle_remaining_cooldown(
			inspection_battle_state.remaining_cooldown
		)
		var masked_wound_indices: Array[int] = []
		masked_wound_indices.assign(
			inspection_battle_state.get_masked_wound_indices_by_card().get(card_data, [])
		)
		var spent_emblem_indices: Array[int] = []
		spent_emblem_indices.assign(
			battle_controller.get_spent_emblem_slots_by_card(inspection_battle_state).get(card_data, [])
		)
		_inspection_card_view.set_battle_status_slot_states(spent_emblem_indices, masked_wound_indices)
		var masked_rune_indices: Array[int] = []
		masked_rune_indices.assign(
			inspection_battle_state.get_masked_rune_indices_by_card().get(card_data, [])
		)
		_inspection_card_view.set_battle_masked_runes(masked_rune_indices)
		_inspection_card_view.set_battle_rune_element_overrides(
			inspection_battle_state.get_runtime_rune_overrides_by_card().get(card_data, {})
		)
	_inspection_card_view.configure_drag_source(false)
	_inspection_card_view.set_emblem_drop_handler(
		Callable(self, "_handle_inspection_emblem_drop")
	)
	if prepared_surface == null:
		_inspection_overlay.add_child(_inspection_card_view)
	else:
		_inspection_card_view.position = prepared_surface.content_padding
	if not hidden_offer.is_empty() and source_card is ShopCardView:
		_inspection_card_view.continue_carousel_from(source_card)
	_refresh_inspection_markers()
	if prepared_surface == null:
		_inspection_surface = preload("res://scripts/ui/inspection_card_surface.gd").new() as InspectionCardSurface
		_inspection_overlay.add_child(_inspection_surface)
		var padding := InspectionCardSurface.STAT_BREAKDOWN_PADDING if show_stat_breakdown else InspectionCardSurface.PADDING
		_inspection_surface.setup(_inspection_card_view, _handle_inspection_emblem_drop, _inspection_card_view.get_inspection_help, padding)
	else:
		_inspection_surface = prepared_surface
		_inspection_surface.reparent(_inspection_overlay)
		_inspection_surface.set_process(true)
		_inspection_surface.drop_handler = _handle_inspection_emblem_drop
		_inspection_surface.sticker_help_handler = _inspection_card_view.get_inspection_help
		_inspection_surface.mouse_filter = Control.MOUSE_FILTER_STOP
	if show_stat_breakdown:
		_inspection_card_view.inspection_stat_progress = 0.0
		if prepared_surface == null: _inspection_card_view.animate_inspection_stats(true)
	_inspection_surface.name = "InspectionSurface"
	if _inspection_has_library_toolbox and not retain_library:
		_inspection_library_original_parent = emblem_library.get_parent() as Control
		# Control 没有 Node2D 的 global_scale/global_rotation；保存画布变换后，
		# 在新父节点下用 position/scale/rotation 分解回合法的 Control 属性。
		_inspection_library_original_canvas_transform = emblem_library.get_global_transform_with_canvas()
		_inspection_library_original_layout = {
			"position": emblem_library.position,
			"size": emblem_library.size,
			"scale": emblem_library.scale,
			"rotation": emblem_library.rotation,
			"pivot_offset": emblem_library.pivot_offset,
			"custom_minimum_size": emblem_library.custom_minimum_size,
		}
		_inspection_library_original_z_index = emblem_library.z_index
		_inspection_library_original_scroll = emblem_library.get_scroll_position()
		_inspection_library_transform_saved = true
	var target_scale := Vector2.ONE * CardAcquisition.CARD_SCALE
	var target_position: Vector2 = (_inspection_overlay.size - _inspection_surface.size * target_scale) * 0.5
	_inspection_surface.scale = target_scale
	_inspection_surface.position = target_position
	if is_instance_valid(source_view):
		var source_transform: Transform2D = _inspection_overlay.get_global_transform_with_canvas().affine_inverse() * source_view.get_global_transform_with_canvas()
		if source_view is InspectionCardSurface:
			source_transform.origin += source_transform.basis_xform(source_view.content_padding)
		_inspection_surface.scale = source_transform.get_scale()
		_inspection_surface.position = source_transform.origin - source_transform.basis_xform(_inspection_surface.content_padding)
		_inspection_surface.rotation = source_transform.get_rotation()
		_inspection_source_view = source_view
		source_view.visible = false
		_set_inspection_source_statistics_suppressed(true)
	if _inspection_has_library_toolbox:
		target_position = _inspection_card_position(_inspection_library_expanded, target_scale)
	var effect_box := _update_inspection_effect_box(target_position, target_scale)
	if lineup_workspace != null and _inspection_tools_enabled() and owned_card != null:
		lineup_workspace.add_stat_toolbox(_inspection_overlay, owned_card, _inspection_card_position(false, target_scale))
	if not is_instance_valid(_card_pack_opening):
		_inspection_dim.modulate.a = 0.0
	_inspection_tween = _inspection_overlay.create_tween().set_parallel(true)
	_inspection_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# 首次抽出时由开包控制器统一移动整叠，避免检视放大与抽出 Tween 争写卡面位置。
	_inspection_entrance = _inspection_tween
	if prepared_surface == null or _card_pack_opening.current_index > 0:
		_inspection_tween.tween_property(_inspection_surface, "position", target_position, 0.25)
		_inspection_tween.tween_property(_inspection_surface, "scale", target_scale, 0.25)
		_inspection_tween.tween_property(_inspection_surface, "rotation", 0.0, 0.25)
	if not is_instance_valid(_card_pack_opening):
		_inspection_tween.tween_property(_inspection_dim, "modulate:a", 1.0, 0.25)
	if is_instance_valid(effect_box):
		effect_box.modulate.a = 0.0
		_inspection_tween.tween_property(effect_box, "modulate:a", 1.0, 0.25)

	if _inspection_has_library_toolbox:
		var library_canvas_transform: Transform2D = emblem_library.get_global_transform_with_canvas()
		if emblem_library.get_parent() != null:
			emblem_library.get_parent().remove_child(emblem_library)
		_inspection_overlay.add_child(emblem_library)
		emblem_library.z_index = 15
		if not retain_library:
			emblem_library.set_inspect_mode(true)
		emblem_library.set_drag_enabled(false)
		_set_control_transform_from_canvas(
			emblem_library as Control,
			_inspection_overlay as Control,
			library_canvas_transform
		)
		var library_target_position := _inspection_library_position(_inspection_library_expanded)
		if not retain_library:
			_inspection_tween.tween_property(emblem_library, "position", library_target_position, 0.25)
			_inspection_tween.tween_property(emblem_library, "scale", Vector2.ONE * INSPECTION_LIBRARY_SCALE, 0.25)
			_inspection_tween.tween_property(emblem_library, "rotation", 0.0, 0.25)
		_inspection_tween.tween_callback(_finish_inspection_library_open).set_delay(0.25)
		_inspection_library_toggle = _make_button(
			"InspectionLibraryToggle",
			"",
			Vector2(_inspection_overlay.size.x - 30, (_inspection_overlay.size.y - 64.0) * 0.5),
			Vector2(28.0, 64.0),
			false
		)
		_inspection_library_toggle.z_index = 60
		_sync_inspection_library_toggle()
		_inspection_library_toggle.pressed.connect(_toggle_inspection_library)
		_inspection_overlay.add_child(_inspection_library_toggle)

	_inspection_carry_layer = Control.new()
	_inspection_carry_layer.name = "InspectionCarryLayer"
	_inspection_carry_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_inspection_carry_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspection_carry_layer.z_index = 40
	_inspection_overlay.add_child(_inspection_carry_layer)
	_set_inspection_pattern_labels_suppressed(true)
	if current_phase == GamePhase.BATTLE and is_instance_valid(battle_effect_layer):
		battle_effect_layer.visible = false

	if current_phase == GamePhase.BATTLE:
		_sync_battle_pause_owners()
	else:
		get_tree().paused = _inspection_previous_tree_paused
		_update_battle_playback_controls()
	_refresh_drag_availability()
	if maze_controller != null: maze_controller.show_task_hint.call_deferred()


func _update_inspection_effect_box(target_position: Vector2, target_scale: Vector2) -> PanelContainer:
	var previous: Node = _inspection_overlay.get_node_or_null("InspectionEffectSideBox")
	if previous != null:
		_inspection_overlay.remove_child(previous)
		previous.queue_free()
	var effect_box: PanelContainer = null
	var inspection_effect_text := _inspection_card_view._get_instance_effect_text()
	if _inspection_card_data != null and _inspection_card_view.can_show_effect_popup():
		var popup_style := preload("res://scripts/ui/card_effect_popup.gd")
		var inspection_panel := popup_style.InspectionPanel.new()
		inspection_panel.card_title = _inspection_card_data.display_name
		inspection_panel.effect_text = inspection_effect_text
		inspection_panel.build_content = popup_style.inspection_content
		inspection_panel.build_style = popup_style._style
		effect_box = inspection_panel
		effect_box.name = "InspectionEffectSideBox"
		effect_box.size = Vector2(INSPECTION_EFFECT_BOX_WIDTH, 0)
		effect_box.position = _inspection_effect_box_position(target_position, target_scale)
		effect_box.add_theme_stylebox_override("panel", popup_style._style(Color("252c35"), Color("ced8d5"), 2))
		effect_box.z_index = 24
		_inspection_overlay.add_child(effect_box)
	return effect_box


func _inspection_effect_box_position(card_position: Vector2, card_scale: Vector2) -> Vector2:
	const SIDE_GAP := 24.0 # 正常说明和检视卡之间的空隙，也用于滑出右边界后的停靠距离
	var right := card_position.x + _inspection_surface.size.x * card_scale.x + SIDE_GAP
	return Vector2(_inspection_overlay.size.x + SIDE_GAP if _inspection_library_expanded else right, INSPECTION_EFFECT_BOX_TOP)


func _finish_inspection_library_open() -> void:
	if _inspection_closing or not is_instance_valid(emblem_library):
		return
	emblem_library.set_drag_enabled(_inspection_library_expanded and _inspection_tools_enabled())
	if is_instance_valid(_card_pack_opening):
		_card_pack_opening.update_inspection_help(_inspection_library_expanded)


func _inspection_tools_enabled() -> bool:
	return not is_instance_valid(_emblem_fusion_overlay) and current_phase == GamePhase.PREPARE and not _inspection_closing and not _inspection_read_only and _inspection_has_library_toolbox and _inspection_card_data != null and _inspection_card_data.card_type == CardData.CardType.MINION


func _inspection_library_position(expanded: bool) -> Vector2:
	if not is_instance_valid(emblem_library) or not is_instance_valid(_inspection_overlay):
		return Vector2.ZERO
	var toolbox_x: float = _inspection_overlay.size.x - (32.0 + emblem_library.size.x * INSPECTION_LIBRARY_SCALE if expanded else INSPECTION_LIBRARY_REVEAL)
	var toolbox_y: float = (_inspection_overlay.size.y - emblem_library.size.y * INSPECTION_LIBRARY_SCALE) * 0.5
	return Vector2(toolbox_x, toolbox_y)


func _inspection_card_position(expanded: bool, card_scale: Vector2 = Vector2.ZERO) -> Vector2:
	if not is_instance_valid(_inspection_surface) or not is_instance_valid(_inspection_overlay):
		return Vector2.ZERO
	var layout_scale := _inspection_surface.scale if card_scale == Vector2.ZERO else card_scale
	var centered: Vector2 = (_inspection_overlay.size - _inspection_surface.size * layout_scale) * 0.5
	if not expanded or not is_instance_valid(emblem_library):
		return centered
	# 只按卡面真实可见框留位；合成表面的透明内边距可以压到贴纸页上方。
	var visible_card_left: float = INSPECTION_LIBRARY_GAP
	return Vector2(visible_card_left - _inspection_surface.content_padding.x * layout_scale.x, centered.y)


func _toggle_inspection_library() -> void:
	set_inspection_library_expanded(not _inspection_library_expanded)


func _on_paper_requested() -> void:
	if is_instance_valid(_inspection_overlay):
		set_inspection_library_expanded(true)
	else:
		_open_toolbox_inspection()


func set_inspection_library_expanded(expanded: bool) -> void:
	if _inspection_library_expanded == expanded or _inspection_closing or not _inspection_has_library_toolbox or not is_instance_valid(emblem_library) or not is_instance_valid(_inspection_surface):
		return
	if inspection_is_entering():
		# 先完成卡牌和贴纸页的缩放，再执行入场期间点下的收展。
		var apply_layout := set_inspection_library_expanded.bind(expanded)
		if not _inspection_entrance.finished.is_connected(apply_layout):
			_inspection_entrance.finished.connect(apply_layout, CONNECT_ONE_SHOT | CONNECT_DEFERRED)
		return
	_finish_rune_scraper_mode()
	_inspection_library_expanded = expanded
	if is_instance_valid(_inspection_tween) and _inspection_tween.is_running():
		_inspection_tween.kill()
	_inspection_tween = _inspection_overlay.create_tween().set_parallel(true)
	_inspection_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_inspection_tween.tween_property(emblem_library, "position", _inspection_library_position(_inspection_library_expanded), INSPECTION_LIBRARY_TOGGLE_DURATION)
	var card_position := _inspection_card_position(expanded)
	_inspection_tween.tween_property(_inspection_surface, "position", card_position, INSPECTION_LIBRARY_TOGGLE_DURATION)
	var effect_box := _inspection_overlay.get_node_or_null("InspectionEffectSideBox") as PanelContainer
	if effect_box != null:
		_inspection_tween.tween_property(effect_box, "position", _inspection_effect_box_position(card_position, _inspection_surface.scale), INSPECTION_LIBRARY_TOGGLE_DURATION)
	_inspection_tween.chain().tween_callback(_finish_inspection_library_open)
	_sync_inspection_library_toggle()


func _sync_inspection_library_toggle() -> void:
	if is_instance_valid(_inspection_library_toggle):
		emblem_library.set_tucked(not _inspection_library_expanded)
		_inspection_library_toggle.text = "›" if _inspection_library_expanded else "‹"
		_inspection_library_toggle.flat = true
		_inspection_library_toggle.add_theme_font_size_override("font_size", 24)
		_inspection_library_toggle.add_theme_color_override("font_color", Color("f4dfb4") if _inspection_library_expanded else Color("553116"))
		_inspection_library_toggle.tooltip_text = "收起纹章与伤势贴纸页" if _inspection_library_expanded else "展开纹章与伤势贴纸页"


func inspection_is_entering() -> bool:
	return is_instance_valid(_inspection_entrance) and _inspection_entrance.is_running()


func _set_control_transform_from_canvas(
	control: Control,
	parent: Control,
	canvas_transform: Transform2D
) -> void:
	var local_transform: Transform2D = (
		parent.get_global_transform_with_canvas().affine_inverse()
		* canvas_transform
	)
	control.position = local_transform.origin
	control.rotation = local_transform.get_rotation()
	control.scale = local_transform.get_scale()


func _on_inspection_dim_gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton:
		return
	var mouse_event := event as InputEventMouseButton
	if mouse_event.pressed and mouse_event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		_close_card_inspection()
		get_viewport().set_input_as_handled()


func _close_card_inspection(immediate: bool = false, preserve_pack_sequence: bool = false) -> void:
	if is_instance_valid(_emblem_fusion_overlay):
		if not immediate:
			_emblem_fusion_overlay.cancel()
			return
		_emblem_fusion_overlay.finish_immediately()
	if not is_instance_valid(_inspection_overlay) or _inspection_closing or (_shop_pack_opening and not immediate):
		return
	if _escape_pause_menu.is_teaching_book_open(): _close_inspection_teaching()
	_finish_rune_scraper_mode()
	_inspection_closing = true
	if is_instance_valid(_inspection_source_view):
		var source_card := _inspection_source_view.card as CardView if _inspection_source_view is InspectionCardSurface else _inspection_source_view as CardView
		if source_card is ShopCardView and is_instance_valid(_inspection_card_view) and _inspection_card_view is ShopCardView:
			_inspection_card_view._carousel_timer.paused = true
			source_card.continue_carousel_from(_inspection_card_view)
	if _inspection_has_library_toolbox and not is_instance_valid(_card_pack_opening):
		_last_minion_inspection_library_expanded = _inspection_library_expanded
	_finish_inspection_placement_animation()
	if not _click_carry_data.is_empty():
		_cancel_click_carry()
	if is_instance_valid(_inspection_tween) and _inspection_tween.is_running():
		_inspection_tween.kill()
	if is_instance_valid(_inspection_surface):
		_inspection_surface.clear_drop_preview()
		_inspection_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _inspection_overlay.has_node("InspectionPackName"):
			_inspection_surface.set_process(false)
	if is_instance_valid(_inspection_dim):
		_inspection_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	if _inspection_has_library_toolbox and is_instance_valid(emblem_library):
		emblem_library.set_drag_enabled(false)
	if immediate:
		_finish_card_inspection_close(preserve_pack_sequence)
		return
	if not is_instance_valid(_inspection_surface):
		_finish_card_inspection_close()
		return
	var target_position := _inspection_surface.position
	var target_scale := Vector2.ONE
	var target_rotation := 0.0
	if is_instance_valid(_inspection_source_view):
		var source_transform: Transform2D = (
			_inspection_overlay.get_global_transform_with_canvas().affine_inverse()
			* _inspection_source_view.get_global_transform_with_canvas()
		)
		if _inspection_source_view is InspectionCardSurface:
			source_transform.origin += source_transform.basis_xform(_inspection_source_view.content_padding)
		target_scale = source_transform.get_scale()
		target_rotation = source_transform.get_rotation()
		target_position = source_transform.origin - source_transform.basis_xform(_inspection_surface.content_padding)
	else:
		var current_center := _inspection_surface.position + _inspection_surface.size * _inspection_surface.scale * 0.5
		target_position = current_center - _inspection_surface.size * target_scale * 0.5
	var close_seconds: float = PackEffectSettings.get_values().return_seconds if _inspection_overlay.has_node("InspectionPackName") else 0.2 # 包装回店可调，其他卡牌使用原检视时长
	if is_instance_valid(_inspection_card_view) and _inspection_card_view.has_inspection_stat_breakdown():
		var fusion_seconds := _inspection_card_view.animate_inspection_stats(false)
		close_seconds = maxf(close_seconds, fusion_seconds + INSPECTION_STAT_RETURN_HOLD)
	_inspection_tween = _inspection_overlay.create_tween().set_parallel(true)
	_inspection_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_inspection_tween.tween_property(_inspection_surface, "position", target_position, close_seconds)
	_inspection_tween.tween_property(_inspection_surface, "scale", target_scale, close_seconds)
	_inspection_tween.tween_property(_inspection_surface, "rotation", target_rotation, close_seconds)
	var pack_name := _inspection_overlay.get_node_or_null("InspectionPackName") as Label
	if pack_name != null:
		_inspection_tween.tween_property(pack_name, "modulate:a", 0.0, close_seconds)
		_inspection_tween.tween_method(func(value: Vector2):
			_inspection_surface.force = value
			_inspection_surface.effect.set_shader_parameter("pointer_force", value)
		, _inspection_surface.force, Vector2.ZERO, close_seconds)
	var original_local_transform := Transform2D.IDENTITY
	if is_instance_valid(emblem_library) and emblem_library.get_parent() == _inspection_overlay and _inspection_library_transform_saved:
		original_local_transform = (
			(_inspection_overlay as Control).get_global_transform_with_canvas().affine_inverse()
			* _inspection_library_original_canvas_transform
		)
		_inspection_tween.tween_property(
			emblem_library,
			"position",
			original_local_transform.origin,
			close_seconds
		)
	if is_instance_valid(emblem_library) and emblem_library.get_parent() == _inspection_overlay:
		_inspection_tween.tween_property(
			emblem_library,
			"scale",
			original_local_transform.get_scale(),
			close_seconds
		)
		_inspection_tween.tween_property(
			emblem_library,
			"rotation",
			original_local_transform.get_rotation(),
			close_seconds
		)
	if is_instance_valid(_inspection_dim):
		_inspection_tween.tween_property(_inspection_dim, "modulate:a", 0.0, close_seconds)
	var effect_box := _inspection_overlay.get_node_or_null("InspectionEffectSideBox") as PanelContainer
	if is_instance_valid(effect_box):
		_inspection_tween.tween_property(effect_box, "modulate:a", 0.0, close_seconds)
	_inspection_tween.finished.connect(_finish_card_inspection_close)


func _finish_card_inspection_close(preserve_pack_sequence: bool = false) -> void:
	if not is_instance_valid(_inspection_overlay):
		return
	if is_instance_valid(_sticker_pack_opening):
		_sticker_pack_opening.cancel()
		_sticker_pack_opening.queue_free()
		_sticker_pack_opening = null
		card_pack_presentation_changed.emit(false)
	if not preserve_pack_sequence and is_instance_valid(_card_pack_opening):
		_card_pack_opening.cancel()
		_card_pack_opening.queue_free()
		_card_pack_opening = null
		if not is_instance_valid(_card_acquisition): card_pack_presentation_changed.emit(false)
	if is_instance_valid(_inspection_source_view):
		_set_inspection_source_statistics_suppressed(false)
		_inspection_source_view.visible = true
		if _inspection_source_view.has_meta("inspection_hover_owner"):
			var hover_owner := _inspection_source_view.get_meta("inspection_hover_owner") as Control
			if is_instance_valid(hover_owner):
				# 等检视遮罩退场后，按真实鼠标位置保留或收起来源弹窗。
				hover_owner.call_deferred("finish_hover_inspection", _inspection_source_view, _inspection_overlay.pointer_position)
	_inspection_source_view = null
	_shop_pack_opening = false
	if is_instance_valid(_inspection_card_view):
		_inspection_card_view.set_emblem_drop_handler(Callable())
	if emblem_library != null and emblem_library.get_parent() == _inspection_overlay:
		var library_canvas_transform: Transform2D = emblem_library.get_global_transform_with_canvas()
		_inspection_overlay.remove_child(emblem_library)
		var restore_parent := _inspection_library_original_parent if _inspection_library_original_parent != null else _emblem_library_parent
		if preserve_pack_sequence:
			restore_parent = self
		if restore_parent != null:
			restore_parent.add_child(emblem_library)
		if preserve_pack_sequence:
			_set_control_transform_from_canvas(emblem_library, self, library_canvas_transform)
		elif _inspection_library_transform_saved:
			emblem_library.set_inspect_mode(false)
			emblem_library.position = _inspection_library_original_layout.get("position", TOOLBOX_POSITION)
			emblem_library.size = _inspection_library_original_layout.get("size", EmblemLibraryViewScript.BOARD_SIZE)
			emblem_library.scale = _inspection_library_original_layout.get("scale", Vector2.ONE)
			emblem_library.rotation = _inspection_library_original_layout.get("rotation", 0.0)
			emblem_library.pivot_offset = _inspection_library_original_layout.get("pivot_offset", Vector2.ZERO)
			emblem_library.custom_minimum_size = _inspection_library_original_layout.get(
				"custom_minimum_size",
				EmblemLibraryViewScript.BOARD_SIZE
			)
			emblem_library.set_scroll_position(_inspection_library_original_scroll)
			emblem_library.z_index = _inspection_library_original_z_index
		else:
			emblem_library.set_inspect_mode(false)
			emblem_library.position = TOOLBOX_POSITION
			emblem_library.z_index = 0
			emblem_library.rotation_degrees = PAPER_TUCK_DEGREES
		emblem_library.set_drag_enabled(false)
	_inspection_pause_requested = false
	if current_phase == GamePhase.BATTLE:
		_sync_battle_pause_owners()
	else:
		get_tree().paused = _inspection_previous_tree_paused
		_update_battle_playback_controls()
	if is_instance_valid(battle_effect_layer):
		battle_effect_layer.visible = _inspection_effect_layer_was_visible
	_inspection_overlay.queue_free()
	_inspection_overlay = null
	_inspection_carry_layer = null
	_set_inspection_pattern_labels_suppressed(false)
	_inspection_card_view = null
	_inspection_surface = null
	_inspection_owned_card = null
	_inspection_card_data = null
	_inspection_dim = null
	_inspection_library_toggle = null
	_inspection_library_expanded = false
	_inspection_has_library_toolbox = false
	_inspection_read_only = false
	if not preserve_pack_sequence:
		_inspection_library_original_parent = null
		_inspection_library_original_layout.clear()
		_inspection_library_transform_saved = false
	_inspection_tween = null
	_inspection_entrance = null
	_inspection_closing = false
	_refresh_drag_availability()
	if maze_controller != null:
		maze_controller.on_card_inspection_closed()
		maze_controller.show_task_hint.call_deferred()


func _update_inspection_fusion_feedback(data: Dictionary) -> void:
	if not is_instance_valid(_inspection_surface):
		return
	var targets: Array[Dictionary] = []
	var raw: Dictionary = data.get("definition", {}).get("returned_state", {})
	var source: Dictionary = emblem_library.get_inventory_item(StringName(String(raw.get("instance_id", ""))))
	if run_item_enabled("emblem_fusion") and _inspection_tools_enabled() and data.get("kind") == &"emblem_library" and EmblemStickerInventory.is_fusion_material(source):
		for slot_index: int in _inspection_owned_card.emblem_slots.size():
			var target := _inspection_owned_card.emblem_slots[slot_index]
			if EmblemStickerInventory.is_fusion_material(target) and not EmblemFusionRecipes.resolve(StringName(String(source.emblem_id)), StringName(String(target.emblem_id))).is_empty():
				targets.append({"rect": _get_emblem_slot_rect(slot_index), "texture": StatusIndicatorStyle.get_texture(CardSlotLayout.Kind.EMBLEM, StringName(target.emblem_id))})
	_inspection_surface.set_fusion_targets(targets)


func _begin_emblem_fusion(source_id: StringName, slot_index: int, drag_data: Dictionary, pointer: Vector2) -> bool:
	if not run_item_enabled("emblem_fusion"): return false
	if not _inspection_tools_enabled() or get_tree().paused or is_instance_valid(_emblem_fusion_overlay):
		return false
	var source: Dictionary = emblem_library.get_inventory_item(source_id)
	var owned := _inspection_owned_card
	if slot_index < 0 or slot_index >= owned.emblem_slots.size():
		return false
	var target := owned.emblem_slots[slot_index]
	var target_id := StringName(String(target.get("instance_id", "")))
	if target_id.is_empty() or source_id == target_id or not EmblemStickerInventory.is_fusion_material(source) or not EmblemStickerInventory.is_fusion_material(target):
		return false
	var recipe := EmblemFusionRecipes.resolve(StringName(String(source.emblem_id)), StringName(String(target.emblem_id)))
	if recipe.is_empty():
		return false
	var target_rect: Rect2 = _inspection_surface.card_canvas_rect(_get_emblem_slot_rect(slot_index))
	var source_rect: Rect2 = emblem_library.get_item_canvas_rect(source_id)
	var hand_rect := Rect2(pointer + (drag_data.get("preview_offset", Vector2.ZERO) as Vector2), (drag_data.get("preview_size", Vector2(14, 14)) as Vector2) * (drag_data.get("preview_scale", Vector2.ONE) as Vector2))
	var known: bool = _emblem_recipe_discovery.is_known(String(recipe.id))
	_emblem_recipe_discovery.encounter(String(recipe.id))
	_emblem_fusion_overlay = EmblemFusionOverlayScript.new()
	_emblem_fusion_overlay.name = "EmblemFusionOverlay"
	add_child(_emblem_fusion_overlay)
	var hidden_material_ids: Array[StringName] = [source_id]
	emblem_library.set_fusion_busy(true, hidden_material_ids)
	_inspection_card_view.set_fusion_hidden_emblem_slot(slot_index)
	_inspection_surface.clear_drop_preview()
	_inspection_surface.set_fusion_targets([])
	_inspection_surface.tilt_locked = true
	_inspection_surface.set_process(false) # 演出期间冻结当前倾斜，原纹章锚点不会移走
	_emblem_fusion_overlay.finished.connect(_finish_emblem_fusion)
	_emblem_fusion_overlay.landed.connect(_on_emblem_fusion_landed)
	_emblem_fusion_overlay.begin(StringName(String(target.emblem_id)), StringName(String(source.emblem_id)), recipe.result, known, target_rect, source_rect, hand_rect, _commit_emblem_fusion.bind(source_id, owned, slot_index, target_id, recipe), _inspection_surface, emblem_library)
	return true


func _commit_emblem_fusion(source_id: StringName, owned: OwnedCard, slot_index: int, target_id: StringName, recipe: Dictionary) -> bool:
	if not run_item_enabled("emblem_fusion"): return false
	if current_phase != GamePhase.PREPARE or not is_instance_valid(_emblem_fusion_overlay) or owned != _inspection_owned_card or slot_index < 0 or slot_index >= owned.emblem_slots.size():
		return false
	var source: Dictionary = emblem_library.get_inventory_item(source_id)
	var target := owned.emblem_slots[slot_index]
	var current := EmblemFusionRecipes.resolve(StringName(String(source.get("emblem_id", ""))), StringName(String(target.get("emblem_id", ""))))
	if current.get("id", "") != recipe.id or StringName(String(target.get("instance_id", ""))) != target_id:
		return false
	var before_owned := owned.capture_state()
	var before_inventory: Array = emblem_library.get_inventory_state()
	var before_progress := profile_progress.capture_state()
	var result: Dictionary = emblem_library.commit_fusion_onto_card(source_id, owned, slot_index, target_id)
	if result.is_empty():
		return false
	if short_maze_enabled:
		if TaskCatalog.selected(profile_progress, "side") == "witch_cauldron" and not profile_progress.run.tasks.side.completed:
			var task: Dictionary = profile_progress.run.tasks.side
			task.progress["fusion_count"] = int(task.progress.get("fusion_count", 0)) + 1
			if int(task.progress.fusion_count) >= 5: profile_progress.complete_task("witch_cauldron", TaskCatalog.rewards_for("witch_cauldron"))
		if save_run_to_path(run_save_path) != OK:
			owned.restore_state(before_owned)
			emblem_library.restore_inventory_state(before_inventory)
			profile_progress.restore_state(before_progress)
			_refresh_owned_card_status_visuals(owned)
			_refresh_inspection_markers()
			play_area_label.text = "融合保存失败，材料、产物与任务进度已回退。"
			return false
	_refresh_owned_card_status_visuals(owned)
	_refresh_inspection_markers()
	var discovery_saved: bool = _emblem_recipe_discovery.discover(String(recipe.id))
	play_area_label.text = "已合成%s%s" % [String(result.emblem_id), "" if discovery_saved else "（配方发现写入失败，本局仍可查看）"]
	_record_run_diagnostic("emblem_fusion", {"recipe": recipe.id, "source": String(source_id), "target": String(target_id), "result": String(result.emblem_id)})
	return true


func _on_emblem_fusion_landed() -> void:
	if is_instance_valid(_inspection_card_view):
		_inspection_card_view.set_fusion_hidden_emblem_slot(-1)


func _finish_emblem_fusion() -> void:
	_emblem_fusion_overlay = null
	if is_instance_valid(emblem_library):
		emblem_library.set_fusion_busy(false)
	if is_instance_valid(_inspection_card_view):
		_inspection_card_view.set_fusion_hidden_emblem_slot(-1)
	if is_instance_valid(_inspection_surface):
		_inspection_surface.tilt_locked = false
		_inspection_surface.set_process(true)
	_refresh_drag_availability()


func _cancel_inspection_carry_from_overlay() -> bool:
	if is_instance_valid(_emblem_fusion_overlay):
		_emblem_fusion_overlay.cancel()
		return true
	if _rune_scraper_mode:
		_finish_rune_scraper_mode()
		return true
	if _click_carry_data.is_empty():
		return false
	_cancel_click_carry()
	return true


func _handle_inspection_emblem_drop(
	action: StringName,
	card_view: CardView,
	at_position: Vector2,
	data: Variant
) -> Variant:
	if action == &"can_drop":
		return _can_drop_emblem_on_inspection_card(card_view, at_position, data)
	if action == &"drop":
		return _drop_emblem_on_inspection_card(card_view, at_position, data)
	if action == &"animate_drop":
		return _animate_inspection_item_drop(card_view, at_position, data)
	if action == &"get_preview":
		return _get_inspection_drop_preview(card_view, at_position, data)
	return false


func _can_drop_emblem_on_inspection_card(
	card_view: CardView,
	at_position: Vector2,
	data: Variant
) -> bool:
	return not _resolve_inspection_drop_target(card_view, at_position, data).is_empty()


func _resolve_inspection_drop_target(
	card_view: CardView,
	at_position: Vector2,
	data: Variant
) -> Dictionary:
	if (
		_inspection_read_only
		or
		_inspection_placement_in_progress
		or is_instance_valid(_emblem_fusion_overlay)
		or current_phase != GamePhase.PREPARE
		or card_view != _inspection_card_view
		or _inspection_owned_card == null
		or not _inspection_owned_card.is_valid()
		or _inspection_card_data == null
		or not data is Dictionary
	):
		return {}
	var drag_data := data as Dictionary
	if _inspection_card_data.card_type != CardData.CardType.MINION:
		return {}
	if drag_data.get("kind") != &"emblem_library":
		return {}
	var definition := drag_data.get("definition", {}) as Dictionary
	if not definition.has("returned_state"):
		return {}
	var returned_state := definition.get("returned_state", {}) as Dictionary
	var instance_id := StringName(String(returned_state.get("instance_id", "")))
	var inventory_state: Dictionary = emblem_library.get_inventory_item(instance_id)
	if instance_id.is_empty() or inventory_state.is_empty():
		return {}
	var is_wound := String(inventory_state.get("kind", "emblem")) == "wound"
	var item_id := StringName(String(inventory_state.get("wound_id", "") if is_wound else inventory_state.get("emblem_id", "")))
	if (
		item_id.is_empty()
		or String(definition.get("status_kind", "emblem")) != ("wound" if is_wound else "emblem")
		or StringName(String(definition.get("id", ""))) != item_id
		or StringName(String(drag_data.get("wound_id", "") if is_wound else drag_data.get("emblem_id", ""))) != item_id
	):
		return {}
	if _sticker_instance_is_attached(instance_id):
		return {}
	if is_wound:
		var wound_slot := _find_empty_wound_slot_at(at_position)
		return {"kind": "wound", "slot_index": wound_slot, "id": item_id, "definition": definition, "inventory_state": inventory_state} if wound_slot >= 0 else {}
	var emblem_id := item_id
	if StringName(String(inventory_state.get("emblem_id", ""))) != emblem_id:
		return {}
	if emblem_id == &"万能贴纸" and not is_instance_valid(lineup_workspace) and _has_universal_sticker_on_owned_cards():
		return {}
	if definition.get("target", "emblem") == "rune":
		var rune_index := _inspection_rune_at(at_position)
		if rune_index < 0 or (
			rune_index < _inspection_owned_card.rune_stickers.size()
			and not _inspection_owned_card.rune_stickers[rune_index].is_empty()
		):
			return {}
		return {"kind": "rune", "rune_index": rune_index, "id": emblem_id, "definition": definition, "inventory_state": inventory_state}
	for slot_index: int in _inspection_owned_card.emblem_slots.size():
		var attached := _inspection_owned_card.emblem_slots[slot_index]
		if not EmblemStickerInventory.is_fusion_material(attached) or not _get_emblem_slot_rect(slot_index).has_point(at_position):
			continue
		var recipe := EmblemFusionRecipes.resolve(emblem_id, StringName(String(attached.emblem_id)))
		if not recipe.is_empty() and not is_instance_valid(lineup_workspace):
			return {"kind": "fusion", "slot_index": slot_index, "id": emblem_id, "definition": definition, "inventory_state": inventory_state}
	var emblem_slot := _find_empty_emblem_slot_at(at_position)
	return {"kind": "emblem", "slot_index": emblem_slot, "id": emblem_id, "definition": definition, "inventory_state": inventory_state} if emblem_slot >= 0 else {}


func _drop_emblem_on_inspection_card(
	card_view: CardView,
	at_position: Vector2,
	data: Variant,
	defer_visual_handoff: bool = false,
	resolved_target: Dictionary = {}
) -> bool:
	var target := resolved_target
	if target.is_empty():
		target = _resolve_inspection_drop_target(card_view, at_position, data)
	if target.is_empty() or not data is Dictionary:
		return false
	var drag_data := data as Dictionary
	if target.kind == "fusion":
		return _begin_emblem_fusion(StringName(String(target.inventory_state.instance_id)), int(target.slot_index), drag_data, _inspection_surface.card_canvas_point(at_position))
	var is_wound: bool = target.kind == "wound"
	var emblem_id := target.id as StringName
	var definition := target.definition as Dictionary
	var state := (target.inventory_state as Dictionary).duplicate(true)
	state.erase("storage")
	state.erase("drop_position")
	var instance_id := StringName(String(state.get("instance_id", "")))
	if instance_id.is_empty():
		return false
	var placed := false
	if is_wound:
		state["wound_id"] = StringName(String(state.get("wound_id", emblem_id)))
		placed = _inspection_owned_card.set_wound_slot(target.slot_index, state)
	elif target.kind == "rune":
		state["emblem_id"] = StringName(String(state.get("emblem_id", emblem_id)))
		var elements := {"火贴纸": 0, "水贴纸": 1, "木贴纸": 2, "光贴纸": 3, "暗贴纸": 4}
		if emblem_id == &"混沌贴纸":
			state["element"] = lineup_workspace.sample_rune(_inspection_owned_card, target.rune_index) if is_instance_valid(lineup_workspace) else randi_range(0, 4)
		elif not state.has("element"):
			state["element"] = elements.get(String(emblem_id), 0)
		placed = _inspection_owned_card.set_rune_sticker(target.rune_index, state)
	else:
		state["emblem_id"] = StringName(String(state.get("emblem_id", emblem_id)))
		placed = _inspection_owned_card.set_emblem_slot(target.slot_index, state)
		if state.has("saved_progress"):
			_inspection_owned_card.progress_by_source[state.instance_id] = state.saved_progress
	if not placed:
		return false
	if not emblem_library.consume_returned(state):
		if is_wound:
			_inspection_owned_card.set_wound_slot(target.slot_index, {})
		elif target.kind == "rune":
			_inspection_owned_card.set_rune_sticker(target.rune_index, {})
		else:
			_inspection_owned_card.set_emblem_slot(target.slot_index, {})
		if state.has("saved_progress"):
			_inspection_owned_card.progress_by_source.erase(instance_id)
		return false
	if not defer_visual_handoff:
		_refresh_owned_card_status_visuals(_inspection_owned_card)
		_refresh_inspection_markers()
		play_area_label.text = "已将%s贴到%s的%s" % [String(emblem_id), _inspection_card_data.display_name, "伤势槽" if is_wound else ("符文槽" if target.kind == "rune" else "纹章槽")]
	return true


func _animate_inspection_item_drop(
	card_view: CardView,
	at_position: Vector2,
	data: Variant
) -> bool:
	if _inspection_placement_in_progress or not data is Dictionary:
		return false
	var drag_data := data as Dictionary
	var target := _resolve_inspection_drop_target(card_view, at_position, drag_data)
	if target.is_empty():
		return false
	if target.kind == "fusion":
		return _drop_emblem_on_inspection_card(card_view, at_position, drag_data, false, target)
	var landing := _get_inspection_drop_preview(card_view, at_position, drag_data, target)
	var texture := landing.get("texture") as Texture2D
	if texture == null or not is_instance_valid(_inspection_carry_layer):
		return false
	var start_corners := _get_inspection_carry_corners(drag_data)
	if start_corners.size() != 4:
		return false
	var target_position := landing.get("position", Vector2.ZERO) as Vector2
	var target_size := landing.get("size", Vector2.ZERO) as Vector2
	var target_corners := PackedVector2Array([
		target_position,
		target_position + Vector2(target_size.x, 0.0),
		target_position + target_size,
		target_position + Vector2(0.0, target_size.y),
	])
	var animated_visual := Polygon2D.new()
	animated_visual.name = "InspectionStickerFlight"
	animated_visual.polygon = PackedVector2Array(start_corners)
	animated_visual.uv = PackedVector2Array([
		Vector2.ZERO,
		Vector2(texture.get_width(), 0.0),
		Vector2(texture.get_size()),
		Vector2(0.0, texture.get_height()),
	])
	animated_visual.texture = texture
	animated_visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	animated_visual.z_index = 200
	_inspection_card_view.add_child(animated_visual)
	var definition := target.get("definition", {}) as Dictionary
	if not _drop_emblem_on_inspection_card(card_view, at_position, drag_data, true, target):
		animated_visual.queue_free()
		return false
	_inspection_placement_visual = animated_visual
	_inspection_placement_in_progress = true
	_inspection_placement_tween = create_tween()
	_inspection_placement_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_inspection_placement_tween.tween_property(
		animated_visual,
		"polygon",
		target_corners,
		INSPECTION_STICKER_FLIGHT_DURATION
	)
	_inspection_placement_tween.finished.connect(_finish_inspection_placement_animation)
	return true


func _get_inspection_carry_corners(data: Dictionary) -> PackedVector2Array:
	var screen_corners := PackedVector2Array()
	var drag_visual := data.get("drag_visual") as Control
	if is_instance_valid(drag_visual) and not drag_visual.is_queued_for_deletion():
		var transform := drag_visual.get_global_transform_with_canvas()
		var visual_size := drag_visual.size
		screen_corners = PackedVector2Array([
			transform * Vector2.ZERO,
			transform * Vector2(visual_size.x, 0.0),
			transform * visual_size,
			transform * Vector2(0.0, visual_size.y),
		])
	else:
		var pointer := CrtProjection.viewport_mouse(get_viewport())
		var preview_size := data.get("preview_size", Vector2(14, 14)) as Vector2
		var preview_scale := data.get("preview_scale", Vector2.ONE) as Vector2
		var preview_offset := data.get("preview_offset", Vector2.ZERO) as Vector2
		var top_left := pointer + preview_offset
		preview_size *= preview_scale
		screen_corners = PackedVector2Array([
			top_left,
			top_left + Vector2(preview_size.x, 0.0),
			top_left + preview_size,
			top_left + Vector2(0.0, preview_size.y),
		])
	var result := PackedVector2Array()
	var surface_inverse := _inspection_surface.get_global_transform_with_canvas().affine_inverse()
	for screen_point: Vector2 in screen_corners:
		result.append(_inspection_surface.card_point(surface_inverse * screen_point))
	return result


func _finish_inspection_placement_animation() -> void:
	_queue_secret_mission_check()
	if is_instance_valid(_inspection_placement_tween) and _inspection_placement_tween.is_running():
		_inspection_placement_tween.kill()
	_inspection_placement_tween = null
	if is_instance_valid(_inspection_placement_visual):
		_inspection_placement_visual.queue_free()
	_inspection_placement_visual = null
	if _inspection_placement_in_progress:
		if is_instance_valid(_inspection_owned_card):
			_refresh_owned_card_status_visuals(_inspection_owned_card)
			_refresh_inspection_markers()
			if is_instance_valid(_inspection_card_data):
				play_area_label.text = "状态已贴到%s" % _inspection_card_data.display_name
		_inspection_placement_in_progress = false


func _inspection_rune_at(point: Vector2) -> int:
	if not is_instance_valid(_inspection_card_view):
		return -1
	for index: int in _inspection_card_data.runes.size():
		var origin := _inspection_card_view.rune_area_position + Vector2(index * (_inspection_card_view.rune_slot_size.x + _inspection_card_view.rune_spacing), 0)
		if Rect2(origin, _inspection_card_view.rune_slot_size).has_point(point):
			return index
	return -1


func _begin_rune_scrape_stroke(pointer: Vector2) -> void:
	_rune_scrape_locked_index = -1
	_rune_scrape_last_pointer = pointer
	_rune_scrape_sticker_consumed_this_stroke = false
	# 拾起刮刀时不连线；必须先在检视卡面内收到一次移动事件才开始路径。
	_rune_scrape_last_inside_surface = false


func set_rune_scrape_pressed(pressed: bool, pointer: Vector2) -> void:
	if not _rune_scraper_mode: return
	_rune_scrape_button_held = pressed and not _is_rune_scraper_input_blocked()
	if _rune_scrape_button_held:
		_begin_rune_scrape_stroke(pointer)
		_update_rune_scrape_stroke(pointer, _rune_scraper_drag_data)
	else:
		_end_rune_scrape_stroke()


func move_gamepad_scraper(pointer: Vector2) -> void:
	gamepad_scraper_position = pointer
	if _rune_scraper_mode and _rune_scrape_button_held and not _is_rune_scraper_input_blocked():
		_update_rune_scrape_stroke(pointer, _rune_scraper_drag_data)


func _end_rune_scrape_stroke() -> void:
	_rune_scrape_locked_index = -1
	_rune_scrape_last_pointer = Vector2.INF
	_rune_scrape_last_inside_surface = false


func _update_rune_scrape_stroke(pointer: Vector2, drag_data: Dictionary) -> void:
	if (
		not _rune_scraper_mode
		or current_phase != GamePhase.PREPARE
		or _inspection_read_only
		or not is_instance_valid(_inspection_surface)
		or _inspection_card_view == null
		or _inspection_owned_card == null
		or _inspection_owned_card.card_data == null
		or _inspection_owned_card.card_data.card_type != CardData.CardType.MINION
	):
		_end_rune_scrape_stroke()
		return
	if not _inspection_surface.get_global_rect().has_point(pointer):
		_rune_scrape_last_pointer = Vector2.INF
		_rune_scrape_last_inside_surface = false
		return
	var start_pointer := pointer
	if _rune_scrape_last_inside_surface and _rune_scrape_last_pointer.is_finite():
		start_pointer = _rune_scrape_last_pointer
	var distance := start_pointer.distance_to(pointer)
	var steps := maxi(ceili(distance / RuneRevealCoverStyleScript.SCRAPE_SAMPLE_SPACING), 1)
	var dirty_rune_slots: Dictionary = {}
	for step: int in range(1, steps + 1):
		var sample := start_pointer.lerp(pointer, float(step) / float(steps))
		if _inspection_surface.get_global_rect().has_point(sample):
			_apply_rune_scrape_sample(sample, drag_data, dirty_rune_slots)
	for rune_index_value: Variant in dirty_rune_slots.keys():
		var rune_index := int(rune_index_value)
		if rune_index < _inspection_owned_card.rune_revealed.size() and not _inspection_owned_card.rune_revealed[rune_index]:
			_inspection_card_view.refresh_rune_scrape_cover(rune_index)
	_rune_scrape_last_pointer = pointer
	_rune_scrape_last_inside_surface = true


func _apply_rune_scrape_sample(
	pointer: Vector2,
	drag_data: Dictionary,
	dirty_rune_slots: Dictionary
) -> void:
	if _rune_scrape_sticker_consumed_this_stroke:
		return
	var blade_polygon := _get_rune_scrape_blade_polygon(pointer, drag_data)
	if blade_polygon.size() < 3:
		return
	var bounds_min := blade_polygon[0]
	var bounds_max := bounds_min
	for vertex: Vector2 in blade_polygon:
		bounds_min = bounds_min.min(vertex)
		bounds_max = bounds_max.max(vertex)
	var blade_bounds := Rect2(bounds_min, bounds_max - bounds_min)
	var card_view := _inspection_card_view
	var owned := _inspection_owned_card
	var removable := _find_removable_sticker(blade_polygon, blade_bounds) if _rune_scrape_locked_index < 0 else {}
	if not removable.is_empty() and scraper_count > 0:
		var removed := false
		match String(removable.get("kind", "")):
			"rune": removed = owned.set_rune_sticker(int(removable.index), {})
			"wound": removed = owned.set_wound_slot(int(removable.index), {})
			"emblem": removed = owned.set_emblem_slot(int(removable.index), {})
		if removed:
			record_secret_mission_progress(OwnedCard.MissionGoal.SCRAPERS, owned_card_collection.get_cards())
			if not unlimited_scraper(): scraper_count -= 1
			emblem_library.set_scraper_count(scraper_count)
			_refresh_owned_card_status_visuals(owned)
			_refresh_inspection_markers()
			play_area_label.text = "已移除一枚贴纸或伤势；底层符文需要下一次独立点击"
			_rune_scrape_sticker_consumed_this_stroke = true
		return
	if is_instance_valid(lineup_workspace): return # 编队桌用贴纸指定显现，刮刀可移除贴纸和伤势
	for rune_index: int in owned.card_data.runes.size():
		if _rune_scrape_locked_index >= 0 and rune_index != _rune_scrape_locked_index:
			continue
		if (
			rune_index >= owned.rune_revealed.size()
			or owned.rune_revealed[rune_index]
			or rune_index >= owned.rune_stickers.size()
			or not owned.rune_stickers[rune_index].is_empty()
		):
			continue
		var origin := card_view.rune_area_position + Vector2(
			rune_index * (card_view.rune_slot_size.x + card_view.rune_spacing),
			0
		)
		var slot_rect := Rect2(origin, card_view.rune_slot_size)
		if not blade_bounds.intersects(slot_rect, true):
			continue
		var paid_key := _rune_scraper_paid_key(owned, rune_index)
		var newly_paid := not _rune_scraper_paid_slots.has(paid_key)
		if newly_paid and scraper_count <= 0:
			continue
		# 只遍历刀刃包围盒内的检视像素，卡面坐标和刀刃轮廓保持不变。
		var pixel_size := card_view.rune_slot_size / RuneRevealCoverStyleScript.MASK_SIZE
		var overlap := blade_bounds.intersection(slot_rect)
		var first := Vector2i(((overlap.position - origin) / pixel_size).floor())
		var end := Vector2i(((overlap.end - origin) / pixel_size).ceil())
		var scraped_pixels: Array[Vector2i] = []
		for y: int in range(first.y, end.y):
			for x: int in range(first.x, end.x):
				var pixel_center := origin + Vector2(x + 0.5, y + 0.5) * pixel_size
				if Geometry2D.is_point_in_polygon(pixel_center, blade_polygon):
					scraped_pixels.append(Vector2i(x, y))
		if scraped_pixels.is_empty():
			continue
		# 每次采样只解码一次。真正新增擦痕后同步扣刀，同一付费槽增量统计面积。
		var new_pixels: Array[Vector2i] = []
		var added := owned.record_rune_scrape_pixels(rune_index, scraped_pixels, new_pixels)
		if added == 0:
			continue
		if newly_paid:
			if not unlimited_scraper(): scraper_count -= 1
			emblem_library.set_scraper_count(scraper_count)
			_rune_scraper_paid_slots[paid_key] = {
				"owned": owned, "index": rune_index, "scraped": owned.get_rune_scraped_pixel_count(rune_index),
				"coating": _inspection_surface.capture_rune_coating(origin),
			}
			record_secret_mission_progress(OwnedCard.MissionGoal.SCRAPERS, owned_card_collection.get_cards())
		else:
			_rune_scraper_paid_slots[paid_key].scraped += added
		var payment: Dictionary = _rune_scraper_paid_slots[paid_key]
		_emit_rune_scrape_dust(origin, pixel_size, new_pixels, payment.coating)
		_rune_scrape_locked_index = rune_index
		if RuneRevealCoverStyleScript.is_complete(payment.scraped):
			_rune_scraper_paid_slots.erase(paid_key)
			_reveal_scraped_rune(owned, rune_index, payment.coating)
			play_area_label.text = "已刮开%s的第%d枚符文" % [owned.card_data.display_name, rune_index + 1]
		else:
			dirty_rune_slots[rune_index] = true


func _reveal_scraped_rune(owned: OwnedCard, rune_index: int, coating: Image) -> void:
	# 最后一刀可能仍在路径插值中，显示纹理尚未刷新。清空前取实际擦痕交给碎裂动画。
	var scraped := owned.get_rune_scrape_mask_bytes(rune_index)
	var squad := _find_squad_for_owned_card(owned)
	var gold := owned.reveal_rune(rune_index, squad.covered_rune_indices(owned) if squad != null else [])
	if gold > 0 and run_reward_state.add_gold(gold):
		_refresh_ordinary_shop_panel()
	if owned == _inspection_owned_card and is_instance_valid(_inspection_card_view):
		_refresh_owned_card_status_visuals(owned)
		_refresh_inspection_markers()
		_inspection_card_view.sync_revealed_rune_flow()
		if is_instance_valid(_inspection_surface):
			_inspection_surface.play_rune_reveal(rune_index, scraped, coating)
	if maze_controller != null: maze_controller.note_tutorial_action("rune_revealed")


func _emit_rune_scrape_dust(origin: Vector2, pixel_size: Vector2, pixels: Array[Vector2i], coating: Image) -> void:
	const Dust = preload("res://scripts/ui/rune_scrape_dust.gd")
	if coating == null:
		return
	var dust := _inspection_overlay.get_node_or_null("RuneScrapeDust") as Dust
	if dust == null:
		dust = Dust.new()
		dust.name = "RuneScrapeDust"
		dust.z_index = 80 # 碎屑高于检视卡面，低于鼠标上的刮刀
		_inspection_overlay.add_child(dust)
	dust.emit_pixels(_inspection_surface, origin, pixel_size, pixels, coating)


func _rune_scraper_paid_key(owned: OwnedCard, rune_index: int) -> String:
	return "%s:%d" % [String(owned.instance_id), rune_index]


func _toggle_rune_scraper_mode() -> void:
	if _rune_scraper_mode:
		_finish_rune_scraper_mode()
		return
	if (
		current_phase != GamePhase.PREPARE
		or _inspection_read_only
		or not is_instance_valid(_inspection_surface)
		or not is_instance_valid(_inspection_card_view)
		or _inspection_owned_card == null
		or not _inspection_owned_card.is_valid()
		or _inspection_card_data == null
		or _inspection_card_data.card_type != CardData.CardType.MINION
		or scraper_count <= 0
		or not _inspection_library_expanded
		or _inspection_closing
		or _is_rune_scraper_input_blocked()
	):
		return
	var scraper: TextureRect = emblem_library._scraper
	if not is_instance_valid(scraper) or scraper.texture == null:
		return
	_rune_scraper_mode = true
	if is_instance_valid(_rune_scraper_return_tween):
		_rune_scraper_return_tween.kill()
	if is_instance_valid(_rune_scraper_visual):
		_rune_scraper_visual.queue_free()
	_rune_scraper_paid_slots.clear()
	_rune_scrape_button_held = false
	_rune_scraper_visual = TextureRect.new()
	_rune_scraper_visual.name = "HeldRuneScraper"
	_rune_scraper_visual.texture = scraper.texture
	_rune_scraper_visual.size = scraper.texture.get_size() # 手持时按素材原生尺寸显示
	_rune_scraper_drag_data = scraper.build_held_hits(_rune_scraper_visual.scale)
	_rune_scraper_visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rune_scraper_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rune_scraper_visual.z_index = 4096
	_rune_scraper_visual.z_as_relative = false
	add_child(_rune_scraper_visual)
	_rune_scraper_visual.global_position = CrtProjection.canvas_mouse(self) - scraper.blade_point * _rune_scraper_visual.scale
	emblem_library.set_scraper_carried(true)
	_rune_scraper_previous_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	play_area_label.text = "刮刀已就绪：左键点击或按住移动；右键或 Esc 退出"


func _finish_rune_scraper_mode() -> void:
	_queue_secret_mission_check()
	if not _rune_scraper_mode and _rune_scraper_paid_slots.is_empty():
		return
	_rune_scraper_mode = false
	gamepad_scraper_position = Vector2.INF
	_rune_scrape_button_held = false
	_end_rune_scrape_stroke()
	Input.mouse_mode = _rune_scraper_previous_mouse_mode
	_return_rune_scraper_visual()
	for value: Variant in _rune_scraper_paid_slots.values():
		if not value is Dictionary:
			continue
		var payment := value as Dictionary
		var owned := payment.get("owned") as OwnedCard
		var rune_index := int(payment.get("index", -1))
		if (
			owned == null
			or rune_index < 0
			or rune_index >= owned.rune_revealed.size()
			or owned.rune_revealed[rune_index]
		):
			continue
		_reveal_scraped_rune(owned, rune_index, payment.get("coating"))
		if owned == _inspection_owned_card and is_instance_valid(_inspection_card_view):
			play_area_label.text = "已完成本次付费刮擦；符文已完整揭晓"
	_rune_scraper_paid_slots.clear()
	_rune_scraper_drag_data.clear()
	if maze_controller != null: maze_controller.show_task_hint.call_deferred()


func _return_rune_scraper_visual() -> void:
	if not is_instance_valid(_rune_scraper_visual):
		emblem_library.set_scraper_carried(false)
		return
	var visual := _rune_scraper_visual
	var start := visual.global_position
	var start_scale := visual.scale
	_rune_scraper_return_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_rune_scraper_return_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_rune_scraper_return_tween.tween_method(func(progress: float):
		if is_instance_valid(visual) and is_instance_valid(emblem_library._scraper):
			# 关闭检视时贴纸页也在移动，飞回目标实时读取凹槽位置与缩放。
			visual.global_position = start.lerp(emblem_library._scraper.get_global_transform_with_canvas().origin, progress)
			visual.scale = start_scale.lerp(emblem_library._scraper.get_global_transform_with_canvas().get_scale(), progress)
	, 0.0, 1.0, SCRAPER_RETURN_DURATION)
	_rune_scraper_return_tween.tween_callback(func():
		if is_instance_valid(visual):
			visual.queue_free()
		if _rune_scraper_visual == visual:
			_rune_scraper_visual = null
			emblem_library.set_scraper_carried(false)
	)


func _is_rune_scraper_input_blocked() -> bool:
	return (
		(_developer_console != null and _developer_console.visible)
		or _escape_menu_pause_requested
		or (_escape_pause_menu != null and _escape_pause_menu.is_menu_open())
		or get_tree().paused
		or _inspection_read_only
		or _inspection_closing
		or not is_instance_valid(_inspection_overlay)
	)


func _get_rune_scrape_blade_polygon(
	pointer_global: Vector2,
	drag_data: Dictionary
) -> PackedVector2Array:
	var surface := _inspection_surface
	var surface_transform := surface.get_global_transform_with_canvas()
	var surface_scale := surface_transform.get_scale()
	if is_zero_approx(surface_scale.x) or is_zero_approx(surface_scale.y):
		return PackedVector2Array()
	var to_surface := surface_transform.affine_inverse()
	var corners := PackedVector2Array()
	for offset: Vector2 in drag_data.get("blade_offsets", PackedVector2Array()):
		corners.append(surface.card_point(to_surface * (pointer_global + offset)))
	return corners


func _find_removable_sticker(blade: PackedVector2Array, bounds: Rect2) -> Dictionary:
	for rune_index: int in _inspection_owned_card.rune_stickers.size():
		if _inspection_owned_card.rune_stickers[rune_index].is_empty(): continue
		var rune_origin := _inspection_card_view.rune_area_position + Vector2(rune_index * (_inspection_card_view.rune_slot_size.x + _inspection_card_view.rune_spacing), 0)
		var rune_rect := Rect2(rune_origin - Vector2(2, 2), Vector2(27, 27))
		if _blade_intersects_rect(blade, bounds, rune_rect): return {"kind": "rune", "index": rune_index}
	for slot: Dictionary in CardSlotLayout.get_slot_definitions(_inspection_card_data, _inspection_owned_card):
		var index := int(slot.storage_index)
		var slot_rect := Rect2(slot.position as Vector2, Vector2(14, 14))
		var wound := int(slot.kind) == CardSlotLayout.Kind.WOUND
		var states: Array[Dictionary] = _inspection_owned_card.wound_slots if wound else _inspection_owned_card.emblem_slots
		if index < states.size() and not states[index].is_empty() and not states[index].get("locked", false) and _blade_intersects_rect(blade, bounds, slot_rect):
			return {"kind": "wound" if wound else "emblem", "index": index}
	return {}


func _blade_intersects_rect(blade: PackedVector2Array, bounds: Rect2, target: Rect2) -> bool:
	if not bounds.intersects(target): return false
	var corners := PackedVector2Array([target.position, Vector2(target.end.x, target.position.y), target.end, Vector2(target.position.x, target.end.y)])
	return not Geometry2D.intersect_polygons(blade, corners).is_empty()


func _get_inspection_drop_preview(
	card_view: CardView,
	point: Vector2,
	data: Variant,
	resolved_target: Dictionary = {}
) -> Dictionary:
	var target := resolved_target
	if target.is_empty():
		target = _resolve_inspection_drop_target(card_view, point, data)
	if target.is_empty() or not data is Dictionary:
		return {}
	if target.kind == "fusion":
		return {}
	var emblem_id := target.id as StringName
	if target.kind == "wound":
		var wound_rect := _get_status_slot_rect(target.slot_index, CardSlotLayout.Kind.WOUND)
		return {"texture": StatusIndicatorStyle.get_texture(CardSlotLayout.Kind.WOUND, emblem_id), "position": wound_rect.position, "size": wound_rect.size}
	if target.kind == "rune":
		var rune_index: int = target.rune_index
		var rune_origin := _inspection_card_view.rune_area_position + Vector2(rune_index * (_inspection_card_view.rune_slot_size.x + _inspection_card_view.rune_spacing), 0)
		return {"texture": RuneStickerStyle.get_texture_by_id(emblem_id), "position": rune_origin + (_inspection_card_view.rune_slot_size - Vector2(27, 27)) * 0.5, "size": Vector2(27, 27)}
	var slot_rect := _get_emblem_slot_rect(target.slot_index)
	return {"texture": StatusIndicatorStyle.get_texture(CardSlotLayout.Kind.EMBLEM, emblem_id), "position": slot_rect.position, "size": slot_rect.size}


func _get_emblem_slot_rect(storage_index: int) -> Rect2:
	return _get_status_slot_rect(storage_index, CardSlotLayout.Kind.EMBLEM)


func _get_status_slot_rect(storage_index: int, kind: int) -> Rect2:
	for slot: Dictionary in CardSlotLayout.get_slot_definitions(_inspection_card_data, _inspection_owned_card):
		if int(slot.kind) == kind and int(slot.storage_index) == storage_index:
			return Rect2(slot.position as Vector2, Vector2(14, 14))
	return Rect2()


func _find_empty_emblem_slot_at(at_position: Vector2) -> int:
	if _inspection_card_data == null or _inspection_owned_card == null:
		return -1
	for definition: Dictionary in CardSlotLayout.get_slot_definitions(_inspection_card_data, _inspection_owned_card):
		if int(definition["kind"]) != CardSlotLayout.Kind.EMBLEM:
			continue
		var storage_index := int(definition["storage_index"])
		if storage_index < 0 or storage_index >= _inspection_owned_card.emblem_slots.size():
			continue
		if not (_inspection_owned_card.emblem_slots[storage_index] as Dictionary).is_empty():
			continue
		var slot_rect := Rect2(definition["position"] as Vector2, Vector2(14, 14))
		if slot_rect.has_point(at_position):
			return storage_index
	return -1


func _find_empty_wound_slot_at(at_position: Vector2) -> int:
	if _inspection_card_data == null or _inspection_owned_card == null:
		return -1
	for definition: Dictionary in CardSlotLayout.get_slot_definitions(_inspection_card_data, _inspection_owned_card):
		if int(definition["kind"]) != CardSlotLayout.Kind.WOUND:
			continue
		var storage_index := int(definition["storage_index"])
		if storage_index >= _inspection_owned_card.wound_slots.size() or not _inspection_owned_card.wound_slots[storage_index].is_empty():
			continue
		if Rect2(definition["position"] as Vector2, Vector2(14, 14)).has_point(at_position):
			return storage_index
	return -1


func _refresh_inspection_markers() -> void:
	if not is_instance_valid(_inspection_card_view) or _inspection_card_data == null or _inspection_owned_card == null:
		return
	var inspection_squad := SquadData.from_owned_card(_inspection_owned_card)
	for row: BattlefieldRow in [front_row, back_row, enemy_front_row, enemy_back_row]:
		for slot: BoardSlot in row.get_squads():
			var squad := slot.get_squad_data()
			if squad != null and squad.get_card_data_for_owned_instance(_inspection_owned_card.instance_id) != null and not _is_owned_card_in_service(_inspection_owned_card):
				inspection_squad = squad
	var battle_state := _find_battle_state_for_squad(inspection_squad)
	var pattern := battle_state.get_rune_pattern_result() if battle_state != null else inspection_squad.get_rune_pattern_result()
	var visible_slots := battle_state.get_active_rune_slots() if battle_state != null else inspection_squad.get_visible_rune_slots()
	var highlighted: Array[int] = []
	for index: int in pattern.participating_indices:
		if inspection_squad.get_owned_card(visible_slots[index].card) == _inspection_owned_card:
			highlighted.append(int(visible_slots[index].rune_index))
	_inspection_card_view.set_rune_pattern_highlights(highlighted)


func _refresh_owned_card_status_visuals(owned_card: OwnedCard) -> void:
	_queue_run_diagnostic()
	_queue_secret_mission_check()
	if owned_card == null:
		return
	var attached_squad := _find_squad_for_owned_card(owned_card)
	# 收藏中实际刮开或贴上符文的随从也能成型；服务槽的临时单卡视图不算。
	if (
		current_phase == GamePhase.PREPARE and attached_squad == null
		and owned_card.card_data.card_type == CardData.CardType.MINION
		and not _is_owned_card_in_service(owned_card)
		and owned_card_collection.get_by_instance_id(owned_card.instance_id) == owned_card
	):
		_observe_rune_teaching(SquadData.from_owned_card(owned_card).get_rune_pattern_result())
	for slot: Control in _get_collection_card_slots():
		if slot.get_meta("owned_card", null) != owned_card:
			continue
		if slot.get_child_count() > 0:
			(slot.get_child(0) as CardView).set_owned_card(owned_card)
	for row: BattlefieldRow in [front_row, back_row, enemy_back_row, enemy_front_row]:
		for slot: BoardSlot in row.get_squads():
			var squad := slot.get_squad_data()
			if squad == null:
				continue
			for card_data: CardData in squad.horizontal_cards:
				if squad.get_owned_card(card_data) == owned_card:
					var view := slot.get_card_view(card_data)
					if view != null:
						view.set_owned_card(owned_card)
						view.set_squad_attribute_preview_from_squad(squad)
	for service: PanelContainer in _card_service_slots():
		if service._selected_card == owned_card and is_instance_valid(service._card_view):
			service._card_view.set_owned_card(owned_card)
			service._card_view.set_squad_attribute_preview_from_squad(SquadData.from_owned_card(owned_card))
	_refresh_preparation_effect_preview()
	if is_instance_valid(_inspection_card_view) and _inspection_owned_card == owned_card:
		_inspection_card_view.set_owned_card(owned_card)
		_refresh_inspection_stat_preview(attached_squad, true)


func _refresh_inspection_stat_preview(squad: SquadData, pulse_changes: bool = false) -> void:
	var preparation_state: BattleSquadState
	if current_phase == GamePhase.PREPARE and squad != null:
		# 备战效果使用小队副本，通过场上槽位找到本次结算出来的状态。
		for state: BattleSquadState in _battle_state_slots:
			var slot := _battle_state_slots[state] as BoardSlot
			if is_instance_valid(slot) and slot.get_squad_data() == squad:
				preparation_state = state
				break
	if squad != null or _inspection_owned_card != null:
		var display_squad := squad if squad != null else SquadData.from_owned_card(_inspection_owned_card)
		_inspection_card_view.set_squad_attribute_preview_from_squad(display_squad, pulse_changes, preparation_state)


func _find_squad_for_owned_card(owned_card: OwnedCard) -> SquadData:
	if owned_card == null or _is_owned_card_in_service(owned_card):
		return null
	for row: BattlefieldRow in [front_row, back_row, enemy_back_row, enemy_front_row]:
		for slot: BoardSlot in row.get_squads():
			var squad := slot.get_squad_data()
			if squad == null:
				continue
			for card_data: CardData in squad.horizontal_cards:
				if squad.get_owned_card(card_data) == owned_card:
					return squad
	return null


func _find_battle_state_for_squad(squad: SquadData) -> BattleSquadState:
	if squad == null or current_phase != GamePhase.BATTLE or battle_controller == null:
		return null
	for state: BattleSquadState in battle_controller.get_all_states():
		if state.squad_data == squad:
			return state
	return null


func _on_board_slot_clicked(row: BattlefieldRow, slot: BoardSlot) -> void:
	selected_board_row = row
	selected_board_slot = slot
	_select_card(slot.get_last_clicked_card())
	play_area_label.text = "已选择场上卡牌：%s。准备阶段可拖动换序、换排或收回收藏" % selected_card.display_name
	_refresh_drag_availability()


# --- 点击携带状态机：创建、预览、提交或取消 ---
func _on_click_carry_requested(
	drag_data: Dictionary,
	pointer_global_position: Vector2
) -> void:
	if is_instance_valid(_emblem_fusion_overlay):
		return
	if drag_data.get("kind") in [&"celestial_indicator", &"sentry_indicator"]:
		celestial_indicators.begin_click_carry(drag_data, pointer_global_position)
		return
	if (
		(current_phase != GamePhase.PREPARE and not (current_phase == GamePhase.RESULT and is_instance_valid(_toolbox_overlay) and _is_inspection_item_drag(drag_data)))
		or not _click_carry_data.is_empty()
		or (not _is_card_drag_data(drag_data) and not _is_inspection_item_drag(drag_data))
	):
		return
	if _is_inspection_item_drag(drag_data):
		_click_carry_data = drag_data.duplicate()
		_click_carry_preview = _create_click_carry_preview(
			_click_carry_data,
			pointer_global_position
		)
		_click_carry_data["drag_visual"] = _click_carry_preview
		var entry := drag_data.get("source_entry") as Control
		if is_instance_valid(entry): entry.begin_carry()
		_update_click_carry(pointer_global_position)
		return

	for card_view: Node in get_tree().get_nodes_in_group("card_views"):
		card_view.clear_pointer_hover_feedback()
	# 点击携带不会触发 Godot 的原生 DRAG_BEGIN；在这里主动完成与
	# 原生拖拽相同的战场悬停清理，避免上一张卡保持鼠标指向状态。
	for row: BattlefieldRow in _editable_battlefield_rows():
		row.reset_all_hover_feedback()
	_click_carry_data = drag_data.duplicate()
	_set_resource_trays_carry_active(true)
	_click_carry_preview = _create_click_carry_preview(
		_click_carry_data,
		pointer_global_position
	)
	_click_carry_data["drag_visual"] = _click_carry_preview
	if _click_carry_data.get("source_type") == &"resource_preparation":
		var resource_owned := _click_carry_data.get("owned_card") as OwnedCard
		if resource_owned != null:
			_click_carry_preview.set_resource_puzzle_mode(
				resource_owned,
				_click_carry_data.get("resource_grab_cell", Vector2i.ZERO),
				_click_carry_data.get("resource_grab_pixel_offset", Vector2.ZERO)
			)
	_ghost_click_carry_source()
	_update_click_carry(pointer_global_position)


func _create_click_carry_preview(
	drag_data: Dictionary,
	pointer_global_position: Vector2
) -> Control:
	if _is_inspection_item_drag(drag_data):
		var preview := drag_data.get("drag_visual") as Control
		assert(is_instance_valid(preview), "纹章库物件与刮刀必须提供统一携带预览")
		preview.name = "InspectionItemCarryPreview"
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview.modulate.a = 0.9
		var preview_layer: Control = (
			_inspection_carry_layer
			if is_instance_valid(_inspection_carry_layer)
			else _click_carry_layer
		)
		if preview.get_parent() != null:
			preview.get_parent().remove_child(preview)
		preview_layer.add_child(preview)
		_position_inspection_item_preview(preview, drag_data, pointer_global_position)
		return preview
	var preview_root := CardView.create_drag_visual(drag_data)
	_click_carry_layer.add_child(preview_root)
	preview_root.global_position = pointer_global_position
	if drag_data.get("kind") == &"equipment_indicator":
		preview_root.set_equipment_indicator_mode(true, false)
		preview_root.continue_equipment_pickup(
			drag_data.get("indicator_lifted_grab_local_position", drag_data.get("indicator_grab_local_position", EquipmentIndicatorStyle.DISPLAY_SIZE * 0.5))
		)
	return preview_root


func _ghost_click_carry_source() -> void:
	assert(_is_card_drag_data(_click_carry_data), "只有卡牌来源能进入卡牌虚化与来源恢复")
	var source_type := _click_carry_data.get("source_type") as StringName
	if source_type == &"card_service":
		var service := _click_carry_data.get("source_slot") as Control
		service._card_view.modulate.a = 0.0
	elif source_type == &"collection":
		var source_slot := _click_carry_data.get("source_slot") as Control
		if (
			is_instance_valid(source_slot)
			and source_slot.get_parent() == collection_card_row
		):
			source_slot.modulate.a = CardView.COLLECTION_DRAG_GHOST_ALPHA
	elif source_type == &"spell_preparation":
		var source_slot := _click_carry_data.get("source_slot") as Control
		if is_instance_valid(source_slot):
			source_slot.modulate.a = 0.0
	elif source_type == &"resource_preparation":
		var tray := _click_carry_data.get("source_tray") as ResourcePreparationTray
		if is_instance_valid(tray): tray.begin_carry(StringName(String(_click_carry_data.get("owned_card").instance_id)))
	elif source_type == &"board":
		var source_row := (
			_click_carry_data.get("source_row") as BattlefieldRow
		)
		if is_instance_valid(source_row):
			source_row._begin_card_drag(_click_carry_data)
		if _click_carry_data.get("kind") == &"equipment_indicator":
			var source_slot := _click_carry_data.get("source_slot") as BoardSlot
			if is_instance_valid(source_slot):
				var indicator := source_slot.get_equipment_indicator(_click_carry_data.get("owned_card") as OwnedCard)
				if is_instance_valid(indicator):
					indicator.visible = false


func _update_click_carry(pointer_global_position: Vector2) -> void:
	if not _battle_performance_trace_enabled:
		_update_click_carry_impl(pointer_global_position)
		return
	var profile_started_usec := Time.get_ticks_usec()
	_update_click_carry_impl(pointer_global_position)
	_battle_trace_drag_preview_usec += Time.get_ticks_usec() - profile_started_usec


func _update_click_carry_impl(pointer_global_position: Vector2) -> void:
	if _click_carry_data.is_empty():
		return

	if _is_inspection_item_drag(_click_carry_data):
		_update_inspection_fusion_feedback(_click_carry_data)
		_update_event_sticker_preview(_click_carry_data, pointer_global_position)
		if maze_controller != null and is_instance_valid(maze_controller._event_item_delivery):
			maze_controller._event_item_delivery.preview_item(pointer_global_position, _click_carry_data)
		if is_instance_valid(_click_carry_preview):
			_position_inspection_item_preview(
				_click_carry_preview,
				_click_carry_data,
				pointer_global_position
			)
		if is_instance_valid(_inspection_surface):
			var surface_rect := _inspection_surface.get_global_rect()
			if surface_rect.has_point(pointer_global_position):
				_inspection_surface.can_drop_global(pointer_global_position, _click_carry_data)
			else:
				_inspection_surface.clear_drop_preview()
		return

	_update_card_carry_target(pointer_global_position, _click_carry_data)


func _position_inspection_item_preview(
	preview: Control,
	drag_data: Dictionary,
	pointer_global_position: Vector2
) -> void:
	if not is_instance_valid(preview) or not preview.get_parent() is Control:
		return
	var layer_transform := (preview.get_parent() as Control).get_global_transform_with_canvas()
	if preview is InspectionItemDrag.StickerPreview:
		preview.position = layer_transform.affine_inverse() * pointer_global_position - preview.pivot_offset
	else:
		var preview_offset := drag_data.get("preview_offset", Vector2.ZERO) as Vector2
		preview.position = layer_transform.affine_inverse() * (pointer_global_position + preview_offset)


func _update_event_sticker_preview(data: Dictionary, pointer: Vector2) -> void:
	if maze_controller == null or not maze_controller._event_delivery_accepts_input(): return
	var preview := data.get("drag_visual") as InspectionItemDrag.StickerPreview
	var source := data.get("source_entry") as EmblemLibraryEntry
	if not is_instance_valid(preview) or not is_instance_valid(source): return
	var delivery := maze_controller._event_item_delivery
	var target := data.get("preview_scale", Vector2.ONE) as Vector2
	if source.drop_target == delivery and emblem_library.get_global_rect().has_point(pointer):
		target = emblem_library.get_global_transform_with_canvas().get_scale()
	elif source.get_parent() == emblem_library._grid and delivery.contains(pointer) and delivery.accepts_item.call(data):
		target = delivery.item_canvas_scale()
	preview.animate_scale(target)


func _set_inspection_pattern_labels_suppressed(suppressed: bool) -> void:
	for row: BattlefieldRow in [front_row, back_row, enemy_back_row, enemy_front_row]:
		if not is_instance_valid(row):
			continue
		for slot: BoardSlot in row.get_squads():
			slot.set_inspection_pattern_suppressed(suppressed)


func _set_inspection_source_statistics_suppressed(suppressed: bool) -> void:
	if suppressed:
		if not _inspection_statistics_suppression_snapshot.is_empty():
			return
		for row: BattlefieldRow in [front_row, back_row, enemy_back_row, enemy_front_row]:
			if not is_instance_valid(row):
				continue
			for slot: BoardSlot in row.get_squads():
				var node: Node = slot
				while is_instance_valid(node) and not (node is SquadView):
					node = node.get_parent()
				if not is_instance_valid(node):
					continue
				var squad_view := node as SquadView
				if _has_inspection_statistics_snapshot(squad_view):
					continue
				_inspection_statistics_suppression_snapshot.append({
					"view": squad_view,
					"was_suppressed": squad_view.is_battle_result_statistics_suppressed(),
				})
				squad_view.set_battle_result_statistics_suppressed(true)
		return
	for entry: Dictionary in _inspection_statistics_suppression_snapshot:
		var squad_view := entry.get("view") as SquadView
		if is_instance_valid(squad_view):
			squad_view.set_battle_result_statistics_suppressed(bool(entry.get("was_suppressed", false)))
	_inspection_statistics_suppression_snapshot.clear()


func _has_inspection_statistics_snapshot(squad_view: SquadView) -> bool:
	for entry: Dictionary in _inspection_statistics_suppression_snapshot:
		if entry.get("view") == squad_view:
			return true
	return false


func _commit_click_carry(pointer_global_position: Vector2) -> void:
	if _click_carry_data.is_empty():
		return
	if _is_inspection_item_drag(_click_carry_data):
		_update_click_carry(pointer_global_position)
		var committed := false
		var delivery := maze_controller._event_item_delivery if maze_controller != null and maze_controller._event_delivery_accepts_input() else null
		if is_instance_valid(delivery) and delivery.contains(pointer_global_position):
			committed = delivery.drop_item(_click_carry_data, pointer_global_position)
		elif _shop_sticker_sale_available() and _shop_service_slot.get_global_rect().has_point(pointer_global_position):
			committed = _can_select_shop_sticker(_click_carry_data)
			if committed: _select_shop_sticker(_click_carry_data)
		elif (
			is_instance_valid(_inspection_surface)
			and _inspection_surface.get_global_rect().has_point(pointer_global_position)
		):
			committed = _inspection_surface.drop_global(pointer_global_position, _click_carry_data)
		else:
			var definition := _click_carry_data.get("definition", {}) as Dictionary
			var state := definition.get("returned_state", {}) as Dictionary
			if not state.is_empty():
				committed = emblem_library.try_move_sticker_global(
					StringName(String(state.get("instance_id", ""))),
					pointer_global_position,
					_click_carry_data
				)
		_finish_click_carry(committed)
		get_viewport().set_input_as_handled()
		return

	var target := _update_card_carry_target(
		pointer_global_position,
		_click_carry_data
	)
	var committed := false
	var target_row := target.get("row") as BattlefieldRow
	if bool(target.get("enhancement", false)):
		if target.get("accepted", false): maze_controller.select_enhancement_card(_click_carry_data)
		_finish_click_carry(bool(target.get("accepted", false)))
		get_viewport().set_input_as_handled()
		return
	if target.has("exchange_slot"):
		if target.get("accepted", false): _select_exchange_card(_click_carry_data, int(target.exchange_slot))
		_finish_click_carry(bool(target.get("accepted", false)))
		get_viewport().set_input_as_handled()
		return
	if bool(target.get("shop_service", false)):
		if target.get("accepted", false): _select_shop_service_card(_click_carry_data)
		_finish_click_carry(bool(target.get("accepted", false)))
		get_viewport().set_input_as_handled()
		return
	if _click_carry_data.get("source_type") == &"card_service" and not (_click_carry_data.source_slot as Control).allow_deployment:
		(_click_carry_data.source_slot as Control).return_card(true, CardServiceSlotScript.get_entry_position(_click_carry_data))
		_finish_click_carry(bool(target.get("accepted", false)))
		get_viewport().set_input_as_handled()
		return
	var resource_tray := target.get("resource_tray") as ResourcePreparationTray
	if resource_tray != null and bool(target.get("accepted", false)):
		committed = _commit_resource_preparation_drop(_click_carry_data, target.get("resource_resolution", {}) as Dictionary, resource_tray.side)
	elif bool(target.get("spell_preparation", false)):
		if bool(target.get("accepted", false)):
			committed = _on_spell_preparation_drop_requested(
				_click_carry_data,
				int(_editable_spell_tray().call(
					"insertion_index_for_global_position",
					pointer_global_position,
					_click_carry_data
				))
			)
	elif target_row != null:
		var row_position := _to_row_drop_position(
			target_row,
			pointer_global_position
		)
		if bool(target.get("accepted", false)):
			target_row.commit_card_drop(row_position, _click_carry_data)
			committed = true
	elif bool(target.get("collection", false)):
		if bool(target.get("accepted", false)):
			collection_drop_zone.commit_card_drop(
				pointer_global_position,
				_click_carry_data
			)
			committed = true

	_finish_click_carry(committed)


func _cancel_click_carry() -> void:
	if not _click_carry_data.is_empty():
		_finish_click_carry(false)


func _finish_click_carry(committed: bool) -> void:
	var drag_data := _click_carry_data
	gamepad_carry_position = Vector2.INF
	_end_rune_scrape_stroke()
	_click_carry_data = {}
	_set_resource_trays_carry_active(false)
	if drag_data.get("source_type") == &"spell_preparation" and is_instance_valid(_editable_spell_tray()):
		_editable_spell_tray().end_card_carry()
	var is_inspection_item := _is_inspection_item_drag(drag_data)
	var should_return_failed_indicator: bool = (
		not committed
		and drag_data.get("kind") == &"equipment_indicator"
	)
	if drag_data.get("kind") in [&"equipment_card", &"equipment_indicator"] and not should_return_failed_indicator:
		_set_equipment_drag_visual_mode(drag_data, false)
	var return_global_position: Variant = null
	if (
		not committed
		and is_instance_valid(_click_carry_preview)
	):
		var drag_visual := _click_carry_preview as CardDragPreview
		if drag_visual != null:
			return_global_position = drag_visual.get_equipment_indicator_visual_global_center() if should_return_failed_indicator else drag_visual.get_card_global_position()
	_clear_click_drop_feedback()
	if is_instance_valid(emblem_library):
		_update_inspection_fusion_feedback({})
	if is_instance_valid(_inspection_surface):
		_inspection_surface.clear_drop_preview()
	for row: BattlefieldRow in _editable_battlefield_rows():
		row.stop_stack_target_feedback()

	var inspection_return_center := Vector2.INF
	if is_instance_valid(_click_carry_preview):
		inspection_return_center = _click_carry_preview.get_global_transform_with_canvas() * (_click_carry_preview.size * 0.5)
		_click_carry_preview.queue_free()
	_click_carry_preview = null

	if is_inspection_item:
		if maze_controller != null and is_instance_valid(maze_controller._event_item_delivery):
			maze_controller._event_item_delivery.preview_item(Vector2.INF, {})
		var entry := drag_data.get("source_entry") as Control
		if entry == _shop_board_view._sale_sticker:
			_return_shop_service_sticker(inspection_return_center)
		elif is_instance_valid(entry):
			entry.end_carry()
			if not committed: entry.play_return_feedback(inspection_return_center)
		_refresh_drag_availability()
		return
	if not _is_card_drag_data(drag_data):
		push_error("点击携带结束时收到不符合卡牌拖拽契约的数据")
		return
	var source_type := drag_data.get("source_type") as StringName
	if source_type == &"card_service":
		var service := drag_data.get("source_slot") as Control
		if is_instance_valid(service) and is_instance_valid(service._card_view):
			if not committed: service.return_card(true, return_global_position if return_global_position is Vector2 else Vector2.INF)
			else: service._card_view.modulate.a = 1.0
	elif source_type == &"collection":
		var source_slot := drag_data.get("source_slot") as Control
		if (
			is_instance_valid(source_slot)
			and source_slot.get_parent() == collection_card_row
		):
			source_slot.modulate.a = 1.0
			if (
				not committed
				and return_global_position is Vector2
				and source_slot.get_child_count() > 0
			):
				_animate_collection_card_entry.call_deferred(
					source_slot.get_child(0) as CardView,
					return_global_position as Vector2
				)
	elif source_type == &"resource_preparation":
		var source_tray := drag_data.get("source_tray") as ResourcePreparationTray
		if is_instance_valid(source_tray): source_tray.refresh()
	elif source_type == &"board":
		var source_row := drag_data.get("source_row") as BattlefieldRow
		if is_instance_valid(source_row):
			source_row._finish_card_drag(
				null if should_return_failed_indicator else return_global_position
			)
		var source_slot := drag_data.get("source_slot") as BoardSlot
		if is_instance_valid(source_slot):
			var indicator := source_slot.get_equipment_indicator(drag_data.get("owned_card") as OwnedCard)
			if is_instance_valid(indicator):
				indicator.visible = true
		if should_return_failed_indicator:
			_return_failed_equipment_indicator_drag(
				drag_data,
				return_global_position as Vector2
				if return_global_position is Vector2
				else CrtProjection.viewport_mouse(get_viewport())
			)
	elif source_type == &"spell_preparation":
		var source_slot := drag_data.get("source_slot") as Control
		if is_instance_valid(source_slot):
			source_slot.modulate.a = 1.0


func _clear_click_drop_feedback(clear_stack_feedback: bool = true) -> void:
	for row: BattlefieldRow in _editable_battlefield_rows():
		row.clear_drop_preview(clear_stack_feedback)
	collection_drop_zone.clear_drop_preview()
	if is_instance_valid(_editable_spell_tray()):
		_editable_spell_tray().call("_clear_insertion_preview")


func _find_board_row_at(
	pointer_global_position: Vector2
) -> BattlefieldRow:
	if _is_card_service_active(): return null
	for row: BattlefieldRow in _editable_battlefield_rows():
		var local_position := _to_row_drop_position(
			row,
			pointer_global_position
		)
		if Rect2(Vector2.ZERO, row.placement_overlay.size).has_point(
			local_position
		):
			return row
	return null


func _to_row_drop_position(
	row: BattlefieldRow,
	pointer_global_position: Vector2
) -> Vector2:
	return (
		row.placement_overlay
		.get_global_transform_with_canvas()
		.affine_inverse()
		* pointer_global_position
	)


# --- 原生拖拽入口与收藏重排预览 ---
func _on_board_card_dropped(
	target_row: BattlefieldRow,
	insert_index: int,
	drag_data: Dictionary,
	card_global_position: Vector2
) -> void:
	var service: Control = drag_data.get("service_slot", drag_data.get("source_slot") if drag_data.get("source_type") == &"card_service" else null)
	if is_instance_valid(service):
		drag_data = CardServiceSlotScript.board_drag_data(drag_data)
		service.return_card()
		if drag_data.get("source_type") == &"card_service":
			drag_data = drag_data.duplicate()
			drag_data["source_type"] = &"collection"
	if drag_data.get("kind") in [&"equipment_card", &"equipment_indicator"]:
		_begin_equipment_drop_profile()
		_equip_item_on_squad(target_row, drag_data)
		return
	if drag_data.has("drop_intent"):
		_transfer_drop_intent(
			drag_data,
			target_row,
			card_global_position
		)
		return
	_transfer_card(
		drag_data,
		&"board",
		target_row,
		insert_index,
		card_global_position
	)


func _on_collection_card_dropped(
	drag_data: Dictionary,
	card_global_position: Vector2
) -> void:
	if drag_data.get("source_type") == &"card_service":
		(drag_data.source_slot as Control).return_card(true, card_global_position)
		return
	if drag_data.get("source_type") == &"resource_preparation":
		var owned_resource := drag_data.get("owned_card") as OwnedCard
		var side: String = drag_data.source_tray.side if is_instance_valid(drag_data.get("source_tray")) else "player"
		if owned_resource != null and not resource_board_state.is_level_resource(side, String(owned_resource.instance_id)):
			resource_board_state.deployments[side].erase(String(owned_resource.instance_id))
			_build_collection_cards()
			_refresh_resource_preparation_trays()
			play_area_label.text = "已移除资源" if is_instance_valid(lineup_workspace) else "资源已从资源板收回收藏"
		return
	if drag_data.get("source_type") == &"spell_preparation":
		var prepared_spell := drag_data.get("owned_card") as OwnedCard
		if prepared_spell != null:
			_editable_spell_tray().clear_hover_card()
			_editable_spell_ids().erase(prepared_spell.instance_id)
			_refresh_spell_preparation_tray()
			_build_collection_cards()
			play_area_label.text = "已移除法术" if is_instance_valid(lineup_workspace) else "法术已从准备栏取回收藏"
		return
	if drag_data.get("kind") == &"equipment_indicator":
		collection_drop_zone.clear_drop_preview()
		_unequip_indicator_to_collection(drag_data, card_global_position)
		return
	if drag_data.get("kind") == &"squad":
		collection_drop_zone.clear_drop_preview()
		_transfer_squad_to_collection(drag_data, card_global_position)
		return
	if drag_data.get("source_type") == &"collection":
		# 收藏卡放回收藏等同取消拖拽，不允许借此改变收藏位置。
		collection_drop_zone.clear_drop_preview()
		return

	collection_drop_zone.clear_drop_preview()
	_transfer_card(
		drag_data,
		&"collection",
		null,
		0,
		card_global_position
	)


func _equip_item_on_squad(
	target_row: BattlefieldRow,
	drag_data: Dictionary
) -> bool:
	if current_phase != GamePhase.PREPARE or target_row == null:
		return false
	var intent := drag_data.get("drop_intent") as Dictionary
	var target_slot := intent.get("target_slot") as BoardSlot if intent != null else null
	var owned_item := drag_data.get("owned_card") as OwnedCard
	var indicator_local_position: Vector2 = intent.get(
		"indicator_local_position",
		SquadData.DEFAULT_EQUIPMENT_INDICATOR_POSITION
	) if intent != null else SquadData.DEFAULT_EQUIPMENT_INDICATOR_POSITION
	if (
		intent == null
		or intent.get("operation") != &"equip_item"
		or not is_instance_valid(target_slot)
		or target_row.get_slot_index(target_slot) < 0
		or owned_item == null
		or owned_item.card_data == null
		or owned_item.card_data.card_type != CardData.CardType.EQUIPMENT
		or owned_card_collection.get_by_instance_id(owned_item.instance_id) != owned_item
		or not indicator_local_position.is_finite()
	):
		return false
	var target_squad := target_slot.get_squad_data()
	if target_squad == null:
		return false
	var source_type := drag_data.get("source_type") as StringName
	var source_row := drag_data.get("source_row") as BattlefieldRow
	var source_slot := drag_data.get("source_slot") as BoardSlot
	var source_squad: SquadData
	if source_type == &"collection":
		if _is_owned_card_deployed(owned_item) or not target_squad.can_equip_item(owned_item):
			return false
	elif source_type == &"board":
		if (
			not is_instance_valid(source_row)
			or not is_instance_valid(source_slot)
			or source_row.get_slot_index(source_slot) < 0
		):
			return false
		source_squad = source_slot.get_squad_data()
		if source_squad == null or not source_squad.has_equipped_item(owned_item):
			return false
		if target_slot != source_slot and not target_squad.can_equip_item(owned_item):
			return false
	else:
		return false

	if target_slot == source_slot:
		if not target_squad.set_equipment_indicator_position(indicator_local_position, owned_item):
			return false
	else:
		var source_indicator_position := (
			source_squad.get_equipment_indicator_position(owned_item)
			if source_squad != null
			else SquadData.DEFAULT_EQUIPMENT_INDICATOR_POSITION
		)
		if source_squad != null and source_squad.unequip_item(owned_item) != owned_item:
			return false
		if not target_squad.equip_item(owned_item, indicator_local_position):
			if source_squad != null:
				source_squad.equip_item(owned_item, source_indicator_position)
			return false
		if source_squad != null:
			source_slot.set_squad_data(source_squad)
			source_slot.configure_drag_source(true, source_row)
	target_slot.set_squad_data(target_squad)
	target_slot.configure_drag_source(true, target_row)
	_record_equipment_drop_profile_section(&"slot_refresh")
	var placed_indicator := target_slot.get_equipment_indicator(owned_item)
	if is_instance_valid(placed_indicator):
		placed_indicator.call(
			"play_drop_feedback",
			intent.get("indicator_release_global_center", Vector2.INF)
		)
	selected_board_row = target_row
	selected_board_slot = target_slot
	_select_card(owned_item.card_data)
	_record_equipment_drop_profile_section(&"select_card")
	_build_collection_cards(null, null, true)
	_record_equipment_drop_profile_section(&"build_collection_cards")
	play_area_label.text = "%s 已以指示物形态绑定到鼠标落点" % owned_item.card_data.display_name
	_refresh_drag_availability()
	_record_equipment_drop_profile_section(&"refresh_drag_availability")
	_on_battlefield_squads_changed()
	_record_equipment_drop_profile_section(&"battlefield_changed_callback")
	if maze_controller != null and source_slot == null: maze_controller.on_equipment_attached()
	return true


func _begin_equipment_drop_profile() -> void:
	if OS.get_environment("PROJECT_CARD_TRACE_EQUIP_DROP") != "1":
		return
	_equipment_drop_profile_sections.clear()
	_equipment_drop_profile_started_usec = Time.get_ticks_usec()
	_equipment_drop_profile_last_usec = _equipment_drop_profile_started_usec
	_equipment_drop_profile_active = true


func _record_equipment_drop_profile_section(section: StringName) -> void:
	if not _equipment_drop_profile_active:
		return
	var now := Time.get_ticks_usec()
	_equipment_drop_profile_sections[section] = now - _equipment_drop_profile_last_usec
	_equipment_drop_profile_last_usec = now
	if section == &"battlefield_changed_callback":
		_report_equipment_drop_first_frame.call_deferred()


func _record_equipment_drop_profile_duration(section: StringName, duration_usec: int) -> void:
	if _equipment_drop_profile_active:
		_equipment_drop_profile_sections[section] = duration_usec


func _report_equipment_drop_first_frame() -> void:
	if not _equipment_drop_profile_active:
		return
	await RenderingServer.frame_post_draw
	if not _equipment_drop_profile_active:
		return
	var elapsed_usec := Time.get_ticks_usec() - _equipment_drop_profile_started_usec
	_equipment_drop_profile_active = false
	print(
		"EQUIPMENT_DROP_PROFILE release_signal_to_first_draw_ms=%.3f sections_us=%s"
		% [float(elapsed_usec) / 1000.0, str(_equipment_drop_profile_sections)]
	)


func _record_battle_performance_frame(delta: float) -> void:
	if not _battle_performance_trace_enabled or _battle_trace_frame_samples.size() >= BATTLE_TRACE_MAX_FRAMES:
		return
	var advance_total_usec := (
		battle_controller.performance_trace_advance_total_usec
		if is_instance_valid(battle_controller)
		else _battle_trace_last_advance_total_usec
	)
	var advance_delta_usec := maxi(advance_total_usec - _battle_trace_last_advance_total_usec, 0)
	_battle_trace_last_advance_total_usec = advance_total_usec
	var exact_snap_total_usec := 0
	for row: BattlefieldRow in [front_row, back_row]:
		if is_instance_valid(row):
			exact_snap_total_usec += row.equipment_exact_snap_total_usec
	var exact_snap_delta_usec := maxi(
		exact_snap_total_usec - _battle_trace_last_exact_snap_total_usec,
		0
	)
	_battle_trace_last_exact_snap_total_usec = exact_snap_total_usec
	var now := Time.get_ticks_usec()
	var wall_frame_ms := float(now - _battle_trace_previous_frame_usec) / 1000.0 if _battle_trace_previous_frame_usec > 0 else 0.0
	_battle_trace_previous_frame_usec = now
	_battle_trace_frame_samples.append({
		"frame_ms": delta * 1000.0,
		"wall_frame_ms": wall_frame_ms,
		"phase": int(current_phase),
		"shop_open": ordinary_shop_open,
		"collection_page": current_collection_page,
		"native_drag_active": not _native_carry_data.is_empty(),
		"click_carry_active": not _click_carry_data.is_empty(),
		"collection_page_turn_ms": float(_battle_trace_page_turn_usec) / 1000.0,
		"battle_start_ms": float(_battle_trace_start_usec) / 1000.0,
		"battle_result_ms": float(_battle_trace_result_usec) / 1000.0,
		"drag_preview_ms": float(_battle_trace_drag_preview_usec) / 1000.0,
		"release_exact_snap_ms": float(exact_snap_delta_usec) / 1000.0,
		"battle_advance_ms": float(advance_delta_usec) / 1000.0,
		"state_sync_ms": float(_battle_trace_state_sync_usec) / 1000.0,
		"effect_dispatch_ms": float(_battle_trace_effect_dispatch_usec) / 1000.0,
		"battle_effect_children": (
			battle_effect_layer.get_child_count()
			if is_instance_valid(battle_effect_layer)
			else 0
		),
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
	})
	_battle_trace_page_turn_usec = 0
	_battle_trace_start_usec = 0
	_battle_trace_result_usec = 0
	_battle_trace_drag_preview_usec = 0
	_battle_trace_state_sync_usec = 0
	_battle_trace_effect_dispatch_usec = 0


func _write_battle_performance_trace() -> void:
	if not _battle_performance_trace_enabled:
		return
	var metric_names: Array[String] = [
		"frame_ms",
		"wall_frame_ms",
		"collection_page_turn_ms",
		"battle_start_ms",
		"battle_result_ms",
		"drag_preview_ms",
		"release_exact_snap_ms",
		"battle_advance_ms",
		"state_sync_ms",
		"effect_dispatch_ms",
		"battle_effect_children",
		"draw_calls",
	]
	var summary: Dictionary = {}
	for metric: String in metric_names:
		var values: Array[float] = []
		for sample: Dictionary in _battle_trace_frame_samples:
			values.append(float(sample[metric]))
		values.sort()
		if values.is_empty():
			summary[metric] = {"p50": 0.0, "p95": 0.0, "max": 0.0}
			continue
		var p50_index := clampi(ceili(float(values.size()) * 0.50) - 1, 0, values.size() - 1)
		var p95_index := clampi(ceili(float(values.size()) * 0.95) - 1, 0, values.size() - 1)
		summary[metric] = {
			"p50": values[p50_index],
			"p95": values[p95_index],
			"max": values.back(),
		}
	var slow_frame_count := 0
	for sample: Dictionary in _battle_trace_frame_samples:
		if float(sample.frame_ms) > 33.0:
			slow_frame_count += 1
	var payload := {
		"sampling_version": 2,
		"os": OS.get_name(),
		"window_size": [int(get_viewport_rect().size.x), int(get_viewport_rect().size.y)],
		"sample_count": _battle_trace_frame_samples.size(),
		"frames_over_33ms": slow_frame_count,
		"summary": summary,
		"samples": _battle_trace_frame_samples,
	}
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var relative_path := "user://logs/battle-performance-%s.json" % stamp
	var absolute_directory := ProjectSettings.globalize_path("user://logs")
	DirAccess.make_dir_recursive_absolute(absolute_directory)
	var file := FileAccess.open(relative_path, FileAccess.WRITE)
	if file == null:
		push_error("无法写入战斗性能日志：%s" % relative_path)
		return
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	var absolute_path := ProjectSettings.globalize_path(relative_path)
	print("BATTLE_PERFORMANCE_TRACE %s" % absolute_path)
	if is_instance_valid(play_area_label):
		play_area_label.text = "性能日志已写入 logs 文件夹（F10 可再次导出）"
		play_area_label.tooltip_text = absolute_path


func _return_failed_equipment_indicator_drag(
	drag_data: Dictionary,
	entry_global_position: Vector2
) -> bool:
	var source_slot := drag_data.get("source_slot") as BoardSlot
	var owned := drag_data.get("owned_card") as OwnedCard
	if not is_instance_valid(source_slot) or not source_slot.get_squad_data().has_equipped_item(owned):
		return false
	var view := source_slot.get_equipment_indicator(owned)
	if not is_instance_valid(view):
		return false
	view.visible = true
	view.play_return_feedback(entry_global_position)
	return true


func _unequip_indicator_to_collection(
	drag_data: Dictionary,
	entry_global_position: Vector2
) -> bool:
	if current_phase != GamePhase.PREPARE:
		return false
	var source_row := drag_data.get("source_row") as BattlefieldRow
	var source_slot := drag_data.get("source_slot") as BoardSlot
	var owned_item := drag_data.get("owned_card") as OwnedCard
	if (
		not is_instance_valid(source_row)
		or not is_instance_valid(source_slot)
		or source_row not in _editable_battlefield_rows()
		or source_row.get_slot_index(source_slot) < 0
		or owned_item == null
	):
		return false
	var squad := source_slot.get_squad_data()
	if squad == null or not squad.has_equipped_item(owned_item):
		return false
	if squad.unequip_item(owned_item) != owned_item:
		return false
	source_slot.set_squad_data(squad)
	source_slot.configure_drag_source(true, source_row)
	selected_board_row = null
	selected_board_slot = null
	_select_card(owned_item.card_data)
	_build_collection_cards(owned_item.card_data, entry_global_position)
	play_area_label.text = ("已移除装备 %s" if is_instance_valid(lineup_workspace) else "%s 已从指示物恢复为装备牌") % owned_item.card_data.display_name
	_refresh_drag_availability()
	_on_battlefield_squads_changed()
	return true


func _get_collection_card_slots(include_empty: bool = false) -> Array[Control]:
	var slots: Array[Control] = []
	var children: Array = (
		_page_turn_overlay.get_meta("target_slots", [])
		if is_instance_valid(_page_turn_overlay)
		else collection_card_row.get_children()
	)
	for child: Node in children:
		var slot := child as Control
		if (
			slot != null
			and (include_empty or slot.get_child_count() > 0)
			and not slot.is_queued_for_deletion()
		):
			slots.append(slot)
	return slots


# --- 放置事务：从拖拽数据推导并提交唯一一次真实数据变更 ---
func _transfer_card(
	drag_data: Dictionary,
	target_type: StringName,
	target_row: BattlefieldRow = null,
	insert_index: int = 0,
	entry_global_position: Variant = null
) -> bool:
	if current_phase != GamePhase.PREPARE or not _is_card_drag_data(drag_data):
		return false

	var card_data := drag_data["card_data"] as CardData
	if card_data == null or card_data.card_type != CardData.CardType.MINION:
		# 法术/装备当前只有占位卡面；统一走失败返回路径，不能进入战场规则。
		return false
	var source_type := drag_data["source_type"] as StringName
	if target_type == &"board" and target_row == null:
		return false

	if source_type == &"collection":
		if target_type != &"board" or not target_row.has_capacity_for_single_card():
			return false

		var owned_card := drag_data.get("owned_card") as OwnedCard
		if owned_card == null:
			# 旧测试/旧调用点没有实例字段时，从权威收藏补齐；真实CardView会直接携带实例。
			owned_card = owned_card_collection.find_first_by_definition(card_data)
		if (
			owned_card == null
			or not collection_cards.has(owned_card.card_data)
			or owned_card_collection.get_by_instance_id(owned_card.instance_id) != owned_card
			or _is_owned_card_deployed(owned_card)
		):
			return false

		selected_board_slot = target_row.add_card(card_data, insert_index, owned_card)
		selected_board_row = target_row
		_build_collection_cards()
		if entry_global_position is Vector2:
			_animate_board_card_entry.call_deferred(
				selected_board_slot,
				entry_global_position as Vector2,
				card_data
			)
		else: play_board_landing.call_deferred(selected_board_slot, card_data)
	elif source_type == &"board":
		var source_row := drag_data.get("source_row") as BattlefieldRow
		var source_slot := drag_data.get("source_slot") as BoardSlot
		if (
			not is_instance_valid(source_row)
			or not is_instance_valid(source_slot)
			or source_row.get_slot_index(source_slot) < 0
			or not source_slot.get_squad_data().contains(card_data)
		):
			return false

		var source_squad := source_slot.get_squad_data()
		var returned_equipment_entries: Array[Dictionary] = []
		var moving_whole_single := source_squad.get_card_count() == 1
		if target_type == &"collection":
			var returns_new_owned_card := source_squad.get_owned_card(card_data) == null and not collection_cards.has(card_data)
			if returns_new_owned_card and collection_cards.size() >= COLLECTION_MAX_CARDS:
				return false
		elif (
			target_type == &"board"
			and source_row != target_row
			and not target_row.has_capacity_for_single_card()
		):
			return false
		if target_type == &"collection" or not moving_whole_single:
			returned_equipment_entries.append_array(_capture_returned_equipment_entries(source_slot, SquadData.new()))
		if target_type == &"collection":
			var returned_owned_card := source_squad.get_owned_card(card_data)
			var returned_card := returned_owned_card.card_data if returned_owned_card != null else card_data
			var returns_new_owned_card := not collection_cards.has(returned_card)
			if not source_row.remove_card_from_squad(source_slot, card_data):
				return false
			# 上场卡一直保留在 collection_cards 中；回收只解除部署状态。
			if returns_new_owned_card:
				collection_cards.append(returned_card)
			_record_recently_returned_card(returned_card, returned_owned_card)
			selected_board_row = null
			selected_board_slot = null
			_build_collection_cards(returned_card, entry_global_position)
		elif target_type == &"board":
			var moving_owned_card := source_squad.get_owned_card(card_data)
			if source_row == target_row:
				if not moving_whole_single:
					source_row.remove_card_from_squad(source_slot, card_data)
					selected_board_slot = target_row.add_card(
						card_data,
						insert_index,
						moving_owned_card
					)
				else:
					if target_row.get_slot_index(source_slot) != insert_index:
						target_row.move_card_slot(source_slot, insert_index)
					selected_board_slot = source_slot
				selected_board_row = target_row
				if entry_global_position is Vector2:
					_animate_board_card_entry.call_deferred(
						selected_board_slot,
						entry_global_position as Vector2
					)
			else:
				if not target_row.has_capacity_for_single_card():
					return false

				if moving_whole_single:
					var moved_squad := source_row.remove_squad_slot(source_slot)
					if moved_squad == null:
						return false
					selected_board_slot = target_row.add_squad(moved_squad, insert_index)
				else:
					if not source_row.remove_card_from_squad(source_slot, card_data):
						return false
					selected_board_slot = target_row.add_card(
						card_data,
						insert_index,
						moving_owned_card
					)
				selected_board_row = target_row
				if entry_global_position is Vector2:
					_animate_board_card_entry.call_deferred(
						selected_board_slot,
						entry_global_position as Vector2
					)
		else:
			return false
		if not returned_equipment_entries.is_empty():
			if target_type == &"board":
				_build_collection_cards()
			for returned_entry: Dictionary in returned_equipment_entries:
				var returned_item := returned_entry.get("owned_card") as OwnedCard
				if returned_item != null:
					_record_recently_returned_card(returned_item.card_data, returned_item)
			_animate_returned_equipment_entries(returned_equipment_entries)
	else:
		return false

	_select_card(card_data)
	if target_type == &"collection":
		play_area_label.text = "已移除随从" if is_instance_valid(lineup_workspace) else "已放回收藏"
	else:
		play_area_label.text = "已将 %s 放入%s" % [card_data.display_name, target_row.row_title]
	_refresh_drag_availability()
	_on_battlefield_squads_changed()
	return true


func _can_stack_cards() -> bool:
	return not is_instance_valid(maze_controller) or maze_controller.can_stack_cards()


func _transfer_drop_intent(
	drag_data: Dictionary,
	target_row: BattlefieldRow,
	entry_global_position: Variant = null
) -> bool:
	if current_phase != GamePhase.PREPARE or target_row == null:
		return false
	var intent := drag_data.get("drop_intent") as Dictionary
	_record_run_diagnostic("card_drop_requested", {"instance_id": String((drag_data.get("owned_card") as OwnedCard).instance_id) if drag_data.get("owned_card") is OwnedCard else "", "source": String(drag_data.get("source_type", "")), "operation": String(intent.get("operation", "")) if intent != null else "", "row": target_row.row_title}, true)
	if intent == null or intent.is_empty():
		return false
	if intent.get("operation") in [&"merge_card", &"merge_squad"] and not _can_stack_cards():
		return false
	var kind := drag_data.get("kind") as StringName
	if kind == &"squad":
		if intent.get("operation") == &"merge_squad":
			return _transfer_compact_squad_into_single(
				drag_data,
				target_row,
				intent,
				entry_global_position
			)
		return _transfer_whole_squad(
			drag_data,
			target_row,
			int(intent.get("squad_index", 0)),
			entry_global_position
		)
	if kind != &"card":
		return false

	var card_data := drag_data.get("card_data") as CardData
	if card_data == null or card_data.card_type != CardData.CardType.MINION:
		# 非随从不能生成新小队或合并到小队，原生拖拽结束后由来源恢复。
		return false
	var source_type := drag_data.get("source_type") as StringName
	var source_row := drag_data.get("source_row") as BattlefieldRow
	var source_slot := drag_data.get("source_slot") as BoardSlot
	var target_slot := intent.get("target_slot") as BoardSlot
	var result_squad := intent.get("result_squad") as SquadData
	if card_data == null or result_squad == null or not result_squad.is_valid():
		return false
	var operation := intent.get("operation") as StringName
	if operation not in [&"new_squad", &"merge_card"]:
		return false
	if operation == &"merge_card" and (
		not is_instance_valid(target_slot)
		or target_row.get_slot_index(target_slot) < 0
	):
		return false
	if (
		operation == &"merge_card"
		and target_slot != source_slot
		and not target_slot.get_squad_data().can_accept_card_at(
			card_data,
			int(intent.get("card_index", 0))
		)
	):
		return false

	if source_type == &"collection":
		var owned_card := drag_data.get("owned_card") as OwnedCard
		if owned_card == null:
			# 兼容旧拖拽字典，同时保证进入小队后仍绑定到唯一OwnedCard。
			owned_card = owned_card_collection.find_first_by_definition(card_data)
		if (
			owned_card == null
			or not collection_cards.has(owned_card.card_data)
			or owned_card_collection.get_by_instance_id(owned_card.instance_id) != owned_card
			or _is_owned_card_deployed(owned_card)
		):
			return false
		result_squad.bind_owned_card(card_data, owned_card)
	elif source_type == &"board":
		if (
			not is_instance_valid(source_row)
			or not is_instance_valid(source_slot)
			or source_row.get_slot_index(source_slot) < 0
			or not source_slot.get_squad_data().contains(card_data)
		):
			return false
	else:
		return false
	if source_type == &"board" and operation == &"new_squad":
		var live_source_squad := source_slot.get_squad_data()
		if live_source_squad.get_card_count() == 1:
			result_squad.merge_indicators_from(live_source_squad)
		if live_source_squad.get_card_count() == 1:
			for equipped: OwnedCard in live_source_squad.get_equipped_items():
				if not result_squad.has_equipped_item(equipped):
					result_squad.equip_item(equipped, live_source_squad.get_equipment_indicator_position(equipped))


	var returned_equipment_entries: Array[Dictionary] = []
	if (
		operation == &"new_squad"
		and source_type == &"board"
		and source_slot.get_squad_data().get_card_count() > 1
	):
		returned_equipment_entries.append_array(_capture_returned_equipment_entries(source_slot, result_squad))
	if operation == &"merge_card" and source_type == &"board" and source_slot != target_slot:
		for equipment_slot: BoardSlot in [target_slot, source_slot]:
			returned_equipment_entries.append_array(_capture_returned_equipment_entries(equipment_slot, result_squad))

	if operation == &"new_squad":
		if (
			source_type == &"board"
			and source_row == target_row
			and source_slot.get_squad_data().get_card_count() == 1
		):
			source_slot.get_squad_data().bring_card_to_top(card_data)
			target_row.move_squad_slot(
				source_slot,
				int(intent.get("squad_index", 0)),
				is_instance_valid(drag_data.get("drag_visual"))
			)
			selected_board_slot = source_slot
		elif source_type == &"board":
			source_row.remove_card_from_squad(source_slot, card_data)
			selected_board_slot = target_row.add_squad(
				result_squad,
				int(intent.get("squad_index", 0))
			)
		else:
			selected_board_slot = target_row.add_squad(
				result_squad,
				int(intent.get("squad_index", 0))
			)
	elif operation == &"merge_card":
		if source_type == &"board" and source_slot != target_slot:
			source_row.remove_card_from_squad(source_slot, card_data)
		target_slot.set_squad_data(result_squad)
		target_slot.configure_drag_source(true, target_row)
		selected_board_slot = target_slot
	else:
		return false

	if source_type == &"collection" or not returned_equipment_entries.is_empty():
		_build_collection_cards()
	if not returned_equipment_entries.is_empty():
		for returned_entry: Dictionary in returned_equipment_entries:
			var returned_item := returned_entry.get("owned_card") as OwnedCard
			if returned_item != null:
				_record_recently_returned_card(returned_item.card_data, returned_item)
		_animate_returned_equipment_entries(returned_equipment_entries)
	selected_board_row = target_row
	_select_card(card_data)
	if entry_global_position is Vector2 and is_instance_valid(selected_board_slot):
		_animate_board_card_entry.call_deferred(
			selected_board_slot,
			entry_global_position as Vector2,
			card_data if source_type == &"collection" else null
		)
	elif source_type == &"collection":
		play_board_landing.call_deferred(selected_board_slot, card_data)
	play_area_label.text = "已将 %s 放入%s的小队" % [card_data.display_name, target_row.row_title]
	_refresh_drag_availability()
	_on_battlefield_squads_changed()
	return true


func _transfer_compact_squad_into_single(
	drag_data: Dictionary,
	target_row: BattlefieldRow,
	intent: Dictionary,
	entry_global_position: Variant = null
) -> bool:
	var source_row := drag_data.get("source_row") as BattlefieldRow
	var source_slot := drag_data.get("source_slot") as BoardSlot
	var source_squad := drag_data.get("squad_data") as SquadData
	var target_slot := intent.get("target_slot") as BoardSlot
	if (
		not is_instance_valid(source_row)
		or not is_instance_valid(source_slot)
		or source_row.get_slot_index(source_slot) < 0
		or source_slot.get_squad_data() != source_squad
		or not is_instance_valid(target_slot)
		or target_row.get_slot_index(target_slot) < 0
		or target_slot == source_slot
	):
		return false
	var target_squad := target_slot.get_squad_data()
	var result := source_squad.merge_compact_double_with_single(
		target_squad,
		bool(intent.get("single_on_left", false))
	)
	if result == null:
		return false
	var used_units := target_row.get_used_unit_count()
	if source_row == target_row:
		used_units -= source_squad.get_unit_count()
	used_units -= target_squad.get_unit_count()
	used_units += result.get_unit_count()
	if used_units > BattlefieldRow.BATTLEFIELD_UNIT_COUNT:
		return false
	var returned_equipment_entries: Array[Dictionary] = []
	for equipment_slot: BoardSlot in [source_slot, target_slot]:
		returned_equipment_entries.append_array(_capture_returned_equipment_entries(equipment_slot, result))

	source_row.remove_squad_slot(source_slot)
	target_slot.set_squad_data(result)
	target_slot.configure_drag_source(true, target_row)
	if not returned_equipment_entries.is_empty():
		_build_collection_cards()
		for returned_entry: Dictionary in returned_equipment_entries:
			var returned_item := returned_entry.get("owned_card") as OwnedCard
			if returned_item != null:
				_record_recently_returned_card(returned_item.card_data, returned_item)
		_animate_returned_equipment_entries(returned_equipment_entries)
	selected_board_row = target_row
	selected_board_slot = target_slot
	_select_card(result.get_effect_source())
	if entry_global_position is Vector2:
		_animate_board_card_entry.call_deferred(target_slot, entry_global_position)
	play_area_label.text = "已将四符文双卡小队与%s的单卡合并" % target_row.row_title
	_refresh_drag_availability()
	_on_battlefield_squads_changed()
	return true


func _transfer_whole_squad(
	drag_data: Dictionary,
	target_row: BattlefieldRow,
	insert_index: int,
	entry_global_position: Variant = null
) -> bool:
	var source_row := drag_data.get("source_row") as BattlefieldRow
	var source_slot := drag_data.get("source_slot") as BoardSlot
	var squad_data := drag_data.get("squad_data") as SquadData
	if (
		not is_instance_valid(source_row)
		or not is_instance_valid(source_slot)
		or source_row.get_slot_index(source_slot) < 0
		or source_slot.get_squad_data() != squad_data
	):
		return false
	if source_row == target_row:
		target_row.move_squad_slot(source_slot, insert_index)
		selected_board_slot = source_slot
	else:
		if not target_row.has_capacity_for_squad(squad_data):
			return false
		source_row.remove_squad_slot(source_slot)
		selected_board_slot = target_row.add_squad(squad_data, insert_index)
	selected_board_row = target_row
	_select_card(squad_data.get_effect_source())
	if entry_global_position is Vector2 and is_instance_valid(selected_board_slot):
		_animate_board_card_entry.call_deferred(selected_board_slot, entry_global_position)
	play_area_label.text = "已整体移动小队到%s" % target_row.row_title
	_refresh_drag_availability()
	_on_battlefield_squads_changed()
	return true


func _transfer_squad_to_collection(
	drag_data: Dictionary,
	entry_global_position: Variant = null
) -> bool:
	if current_phase != GamePhase.PREPARE:
		return false
	var source_row := drag_data.get("source_row") as BattlefieldRow
	var source_slot := drag_data.get("source_slot") as BoardSlot
	if (
		not is_instance_valid(source_row)
		or not is_instance_valid(source_slot)
		or source_row.get_slot_index(source_slot) < 0
	):
		return false
	var source_squad := source_slot.get_squad_data()
	if source_squad == null:
		return false
	var missing_cards: Array[CardData] = []
	for card_data: CardData in source_squad.horizontal_cards:
		if source_squad.get_owned_card(card_data) == null and not collection_cards.has(card_data):
			missing_cards.append(card_data)
	if collection_cards.size() + missing_cards.size() > COLLECTION_MAX_CARDS:
		return false
	var squad_data := source_row.remove_squad_slot(source_slot)
	if squad_data == null:
		return false
	for card_data: CardData in missing_cards:
		collection_cards.append(card_data)
	for index: int in range(source_squad.horizontal_cards.size() - 1, -1, -1):
		_record_recently_returned_card(
			source_squad.horizontal_cards[index],
			source_squad.get_owned_card(source_squad.horizontal_cards[index])
		)
	selected_board_row = null
	selected_board_slot = null
	var entering_card := squad_data.horizontal_cards[0]
	_build_collection_cards(entering_card, entry_global_position)
	_select_card(entering_card)
	play_area_label.text = "已移除小队" if is_instance_valid(lineup_workspace) else "已按水平顺序拆开小队并放回收藏"
	_refresh_drag_availability()
	_on_battlefield_squads_changed()
	return true


# --- 拖拽可用性与移动动画 ---
func _is_card_drag_data(data: Variant) -> bool:
	if not data is Dictionary:
		return false

	var drag_data := data as Dictionary
	if drag_data.get("source_type") not in [&"collection", &"board", &"spell_preparation", &"resource_preparation", &"card_service"]:
		return false
	if drag_data.get("kind") == &"card":
		return drag_data.get("card_data") is CardData
	if drag_data.get("kind") == &"squad":
		return drag_data.get("squad_data") is SquadData
	if drag_data.get("kind") in [&"equipment_card", &"equipment_indicator"]:
		return (
			drag_data.get("card_data") is CardData
			and drag_data.get("owned_card") is OwnedCard
		)
	return false


func _is_inspection_item_drag(data: Variant) -> bool:
	return data is Dictionary and (data as Dictionary).get("kind") in [
		&"emblem_library",
		&"sticker_scraper",
	]


func _is_card_service_active() -> bool:
	if _tabletop_panels_parked: return false
	return (
		(is_instance_valid(_shop_exchange_panel) and _shop_exchange_panel.is_visible_in_tree())
		or (is_instance_valid(_shop_card_service_panel) and _shop_card_service_panel.is_visible_in_tree())
	)


func _refresh_drag_availability() -> void:
	var drag_enabled := current_phase == GamePhase.PREPARE
	var deployment_enabled := drag_enabled and not _is_card_service_active()
	var service_ids: Array[StringName] = []
	for service: PanelContainer in _card_service_slots():
		if service._selected_card != null: service_ids.append(service._selected_card.instance_id)
	if is_instance_valid(spell_preparation_tray):
		spell_preparation_tray.set_service_ghosts(service_ids)
		spell_preparation_tray.set_drop_enabled(deployment_enabled)
	if is_instance_valid(player_resource_tray):
		player_resource_tray.set_service_ghosts(service_ids)
		player_resource_tray.set_drop_enabled(deployment_enabled)
	if emblem_library != null:
		emblem_library.set_drag_enabled(_inspection_library_expanded and _inspection_tools_enabled() or (is_instance_valid(_toolbox_overlay) and not _toolbox_closing and not is_instance_valid(_toolbox_tween)))
	if is_instance_valid(lineup_workspace):
		enemy_spell_preparation_tray.set_drop_enabled(deployment_enabled and lineup_workspace.editing_enemy())
		spell_preparation_tray.set_drop_enabled(deployment_enabled and not lineup_workspace.editing_enemy())
		enemy_resource_tray.set_drop_enabled(deployment_enabled and lineup_workspace.editing_enemy())
		player_resource_tray.set_drop_enabled(deployment_enabled and not lineup_workspace.editing_enemy())
	var editable_rows := _editable_battlefield_rows()
	var rows := _preparation_rows() if is_instance_valid(lineup_workspace) else editable_rows
	for row: BattlefieldRow in rows:
		for slot: BoardSlot in row.get_squads(): slot.set_service_ghosts(service_ids)
		row.set_drag_enabled(drag_enabled and row in editable_rows)
		row.set_drop_enabled(deployment_enabled and row in editable_rows)

	for collection_slot: Control in _get_collection_card_slots():
		var is_deployed_ghost := bool(
			collection_slot.get_meta("is_deployed_ghost", false)
		)
		for child: Node in collection_slot.get_children():
			var card_view := child as CardView
			if card_view != null and not card_view.is_snapshot_mode():
				card_view.configure_drag_source(
					drag_enabled and not is_deployed_ghost,
					&"collection",
					null,
					collection_slot
				)

	collection_drop_zone.set("drop_enabled", drag_enabled)


func _animate_collection_card_entry(
	card_view_value: Variant,
	entry_global_position: Vector2
) -> void:
	if not is_instance_valid(card_view_value): return
	var card_view := card_view_value as CardView
	if card_view == null or card_view.is_queued_for_deletion(): return
	var resting_z_index := card_view.z_index
	var parent := card_view.get_parent()
	card_view.begin_return_ghost()
	# 原生拖拽恢复透明度和容器排版之间，真实卡先停在松手位置，
	# 避免先显示收藏原位一帧，然后才从释放点开始回位。
	card_view.set_resting_z_index(CardDragPreview.DRAG_PREVIEW_Z_INDEX)
	card_view.set_as_top_level(true)
	card_view.position = entry_global_position
	await get_tree().process_frame
	if not is_instance_valid(card_view) or card_view.is_queued_for_deletion(): return
	if card_view.get_parent() != parent:
		card_view.clear_return_ghost()
		return
	card_view.set_as_top_level(false)
	card_view.animate_from_global_position(entry_global_position)
	while is_instance_valid(card_view) and card_view.is_layout_animating():
		await get_tree().process_frame
	if is_instance_valid(card_view) and not card_view.is_queued_for_deletion():
		card_view.clear_return_ghost()
		card_view.set_resting_z_index(resting_z_index)


func _animate_board_card_entry(
	slot_value: Variant,
	entry_global_position: Vector2,
	landing_card: CardData = null
) -> void:
	await get_tree().process_frame
	if not is_instance_valid(slot_value):
		return

	var slot := slot_value as BoardSlot
	if (
		slot != null
		and not slot.is_queued_for_deletion()
		and slot.get_parent() != null
	):
		slot.animate_from_global_position(entry_global_position)
		if landing_card != null:
			while is_instance_valid(slot) and slot.is_layout_animating(): await get_tree().process_frame
			if is_instance_valid(slot): CardLanding.dust(slot.get_card_view(landing_card))


func play_board_landing(slot: BoardSlot, member: CardData = null) -> void:
	if not is_instance_valid(slot) or not slot.is_visible_in_tree(): return
	for view: CardView in slot.get_card_views():
		if member == null or view.card_data == member: CardLanding.play(view)


func _select_card(card_data: CardData) -> void:
	selected_card = card_data

	if selected_card == null:
		play_area_label.text = "收藏为空"
		return

	play_area_label.text = "当前选中：%s。准备阶段可按住卡牌拖动放置" % selected_card.display_name


func _on_hero_avatar_gui_input(event: InputEvent) -> void:
	if maze_controller == null or is_smith_tutorial() or not event is InputEventMouseButton:
		return
	var button := event as InputEventMouseButton
	if button.button_index != MOUSE_BUTTON_RIGHT or not button.pressed:
		return
	var dialog := AcceptDialog.new()
	dialog.title = "英雄当前状态"
	dialog.dialog_text = maze_controller.hero_description()
	dialog.get_ok_button().text = "关闭"
	add_child(dialog)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(560, 320)) # 英雄等级经验与已选强化的提示窗尺寸
	player_avatar_button.accept_event()


func _set_result_battlefield_visible(show_battlefield: bool) -> void:
	if current_phase != GamePhase.RESULT:
		return
	_viewing_result_battlefield = show_battlefield
	battle_result_panel.visible = not show_battlefield
	_return_to_result_button.visible = show_battlefield
	if show_battlefield and current_world_view != WorldView.BATTLEFIELDS:
		set_world_view(WorldView.BATTLEFIELDS)
	_refresh_side_trays()
	if maze_controller != null:
		maze_controller.refresh()


func _sync_battle_formation_positions() -> void:
	var ordered := battle_controller.get_all_states()
	ordered.sort_custom(func(a: BattleSquadState, b: BattleSquadState) -> bool: return a.formation_index < b.formation_index)
	var rows: Array[BattlefieldRow] = [front_row, back_row, enemy_front_row, enemy_back_row]
	var changed_rows: Dictionary = {}
	var destination_indices: Dictionary[BattleSquadState, int] = {}
	var row_counts: Dictionary[BattlefieldRow, int] = {}
	for state: BattleSquadState in ordered:
		if not state.alive and not state.is_repairing: continue
		var slot := _battle_state_slots.get(state) as BoardSlot
		var row := _row_for_battle_key(state.row_key)
		if not is_instance_valid(slot) or row == null: continue
		_sync_dragon_card_art(state, slot)
		# 逻辑编号可能来自带空位的地龙槽，卡面树始终采用当前可见顺序。
		var index: int = row_counts.get(row, 0)
		row_counts[row] = index + 1
		destination_indices[state] = index
		if slot.get_parent() != row.squad_row or row.get_slot_index(slot) != index:
			changed_rows[row] = true
			for previous_row: BattlefieldRow in rows:
				if slot.get_parent() == previous_row.squad_row: changed_rows[previous_row] = true
	if changed_rows.is_empty(): return
	# 一次换位只捕获每个受影响排一次；跨排起点必须在 reparent 之前保留。
	var previous_positions: Dictionary = {}
	for row: BattlefieldRow in changed_rows:
		previous_positions.merge(row._capture_visible_slot_positions())
	for state: BattleSquadState in destination_indices:
		var slot := _battle_state_slots.get(state) as BoardSlot
		var row := _row_for_battle_key(state.row_key)
		if slot.get_parent() != row.squad_row: slot.reparent(row.squad_row)
	for state: BattleSquadState in destination_indices:
		var slot := _battle_state_slots.get(state) as BoardSlot
		_row_for_battle_key(state.row_key).move_squad_slot(slot, destination_indices[state], false)
	# 复用排节点已有的动画事务，同帧多次换位保留最早的视觉起点。
	for row: BattlefieldRow in changed_rows:
		row._animate_layout_next_frame(previous_positions)


func _on_owned_card_removed(instance_id: StringName) -> void:
	prepared_spell_instance_ids.erase(instance_id)


func _bind_profile_collection() -> void:
	if not owned_card_collection.card_removing.is_connected(_on_profile_card_removing):
		owned_card_collection.card_removing.connect(_on_profile_card_removing)
	owned_card_collection.recruiting_hero = profile_progress.run.hero
	owned_card_collection.exclude_resource_related_cards = is_smith_tutorial()
	owned_card_collection.exclude_spell_cards = is_smith_tutorial()
	owned_card_collection.enabled_acquisition_packs = profile_progress.run.get("enabled_unlocks", {}).get("packs", []).duplicate() if short_maze_enabled else []
	if maze_controller != null:
		var event: Dictionary = maze_controller.run.selected_path
		owned_card_collection.acquisition_context = {"kind": "event", "event_id": String(event.get("path_id", "")), "name": String(event.get("name", ""))}


func _on_profile_card_removing(owned: OwnedCard) -> void:
	profile_progress.remember_exhausted_spell(owned)


func _collect_progress_discoveries(target: RefCounted, collection: Dictionary, include_inventory: bool = true) -> void:
	for id: String in collection.get("acquired_discoveries", {}):
		target.note_discovery(collection.acquired_discoveries[id], id)
	for state: Dictionary in collection.get("cards", []):
		var card: CardData = state.card_data
		if not card.is_derived or card.card_type == CardData.CardType.RESOURCE:
			target.note_discovery("resources" if card.card_type == CardData.CardType.RESOURCE else "cards", String(card.id))
		for slots: Array in [state.get("emblem_slots", []), state.get("wound_slots", []), state.get("rune_stickers", [])]:
			for sticker: Dictionary in slots:
				var id := String(sticker.get("emblem_id", sticker.get("wound_id", "")))
				if not id.is_empty(): target.note_discovery("stickers", id)
	if include_inventory and is_instance_valid(emblem_library):
		for sticker: Dictionary in emblem_library.get_inventory_state():
			target.note_discovery("stickers", String(sticker.get("emblem_id", sticker.get("wound_id", ""))))


func save_profile_action(action: Callable) -> bool:
	# 供局后总结、任务和收藏页复用：变更失败或落盘失败时恢复原数据。
	var before := profile_progress.capture_state()
	if not action.call() or save_run_to_path(run_save_path) != OK:
		profile_progress.restore_state(before)
		return false
	if before.run.stage != profile_progress.run.stage: profile_stage_changed.emit()
	return true


func begin_run_collection() -> bool:
	if current_phase == GamePhase.BATTLE: return false
	return save_profile_action(_freeze_run_collection)


func _freeze_run_collection() -> bool:
	_collect_progress_discoveries(profile_progress, owned_card_collection.capture_state())
	return profile_progress.begin_collection(owned_card_collection.get_cards())


func finish_maze_run(outcome: String = "") -> bool:
	if _developer_event_test.is_active(): return _developer_event_test.stop().is_empty()
	if maze_controller == null: return false
	if profile_progress.run.stage != "active": return not profile_progress.run.get("summary", {}).is_empty()
	var run = maze_controller.run
	if outcome.is_empty():
		if run.battle_results.is_empty() or String(run.battle_results.back().ending).is_empty(): return false
		outcome = "cleared" if run.battle_results.back().ending == "cleared" else "failed"
	if outcome != "abandoned" and not (outcome == "cleared" and maze_controller.can_finish_floor()) and (run.battle_results.is_empty() or String(run.battle_results.back().ending).is_empty()): return false
	var previous: Dictionary = maze_controller._capture_transaction()
	var previous_step: int = run.step
	# 确认放弃正式提交本场已产生的账本，不伪造战斗胜利、日完成或战后固定奖励。
	if current_phase == GamePhase.BATTLE:
		var settlement := settle_current_battle(false, false)
		if not settlement.get("success", false):
			maze_controller._rollback_transaction(previous)
			run.step = previous_step
			return false
		_add_settled_emblem_rewards_to_library()
		current_phase = GamePhase.RESULT
	commit_pending_side_task()
	if maze_controller.run.step == ShortMazeRunState.Step.BATTLE_RESULT and maze_controller.apply_task_completions(profile_progress):
		var no_reserved: Array[CardData] = []
		owned_card_collection.create_card(load("res://resources/cards/edwin_ash.tres"), maze_controller.run.rng, no_reserved, false, {"kind": "task", "name": "深层勘探"})
	_collect_progress_discoveries(profile_progress, owned_card_collection.capture_state())
	var covered_runes := {}
	for row: BattlefieldRow in [front_row, back_row]:
		for slot: BoardSlot in row.get_squads():
			var squad := slot.get_squad_data()
			if squad == null or not squad.has_rare_runes(): continue
			for member: CardData in squad.horizontal_cards:
				var owned := squad.get_owned_card(member)
				if owned != null: covered_runes[owned.instance_id] = squad.covered_rune_indices(owned)
	var success: bool = profile_progress.finish_run(owned_card_collection.get_cards(), emblem_library.get_inventory_state(), run_reward_state.gold, outcome, run.day, run.battle_results, run.failure_protection, maze_controller.story_score, covered_runes)
	if outcome != "abandoned" and success:
		if outcome == "cleared" and run.day < run.route_days: run.route_days = run.day; run.battle_results.back().ending = "cleared"
		run.step = ShortMazeRunState.Step.ENDED
	if not success or save_run_to_path(run_save_path) != OK:
		maze_controller._rollback_transaction(previous)
		run.step = previous_step
		play_area_label.text = "局后结算保存失败，已回退；请重试结束本局。"
		return false
	_close_battle_reward_chest()
	_close_escape_pause_menu()
	profile_stage_changed.emit()
	return true
