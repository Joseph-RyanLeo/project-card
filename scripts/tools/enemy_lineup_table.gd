extends Control

signal trial_finished(result: BattleController.Result)
signal view_changed

## 独立准备桌复用 Main 的牌堆、落点、检视、工具箱和法术栏。此节点只管理编辑数据。
const GameTable = preload("res://scenes/Main.tscn")
const Builder = preload("res://scripts/flow/enemy_encounter_builder.gd")
const Markers = Builder.Markers
const Layout = preload("res://scripts/data/resource_hex_layout.gd")
const SAVE = preload("res://scripts/data/run_save_service.gd")
const BLOCK_ID := &"lineup_resource_block"
const SHAPE_MODAL_ALPHA := 0.40 # 编辑拼图期间压暗桌面的程度
const STAT_LARGE_STEP := 5 # 按住 Shift 时每次增减的点数或热诚层数
const STAT_TITLES := {
	OwnedCard.STAT_BONUS_VALUE: "攻击力",
	OwnedCard.STAT_BONUS_ARMOR: "护甲",
	OwnedCard.STAT_BONUS_MAX_HEALTH: "生命值",
	OwnedCard.STAT_BONUS_ZEAL: "基础热诚",
}

var table: Control
var pack_picker: OptionButton
var registry: Dictionary
var seed_value := 12345
var tutorial := false
var player_view := false
var enemy_spell_ids: Array[StringName] = []
var trial_context: Dictionary = {}
var trial_enemy_formation: Array[Dictionary] = []
var trial_enemy_resources: Array[OwnedCard] = []
var _trial_resource_layout: Dictionary = {}
var _collection_section: Control
var _collection_origin: Vector2
var _palette: Array[OwnedCard] = []
var _filtered: Array[OwnedCard] = []
var _palette_session := Crypto.new().generate_random_bytes(8).hex_encode() # 新模板不能与重开的草稿共用实例编号
var _palette_sequence := 0
var _pack: StringName
var _sticker_page := 0
var _sticker_sequence := 0
var _sticker_pages: Array[Dictionary] = []
var _sticker_page_button: Button
var _sticker_previous: Button
var _sticker_next: Button
var _stat_toolbox: PanelContainer
var _refilling_stickers := false
var _shape_modal: Control
var _shape_card: OwnedCard
var _shape_cells: Array[Vector2i] = []
var _shape_confirm: Button
var _shape_count: Label
var _shape_grid: Control


func setup(definitions: Dictionary) -> void:
	registry = definitions
	table = GameTable.instantiate()
	table.name = "LineupBattleTable"
	table.lineup_workspace = self
	# 显示壳在暂停时仍处理输入，试打桌的战斗时钟和演出随暂停冻结。
	table.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(table)
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for item: Control in [table.ordinary_shop_entry_button, table.start_battle_button, table.battle_seed_panel, table.player_avatar_button, table.enemy_avatar]:
		item.hide()
	table._tabletop_park_button.hide()
	table.menu_bookmark_button.hide()
	_collection_section = table.world_content.get_node("CollectionSection")
	_collection_origin = _collection_section.position
	table.world_content.item_rect_changed.connect(_anchor_collection)
	_setup_board_captions()
	refresh_view(false)
	table.scraper_count = 1
	table.emblem_library.set_scraper_count(table.scraper_count)
	table.resource_board_state = ResourceBoardState.new()
	for tray: ResourcePreparationTray in [table.player_resource_tray, table.enemy_resource_tray]:
		tray.authored_drop = resource_resolution
		tray.authored_context_click = _resource_context_click
	table.recent_bookmark_button.tooltip_text = "阵容管理"
	_build_pack_filter()
	_build_sticker_pages()


func _setup_board_captions() -> void:
	for row: BattlefieldRow in [table.enemy_front_row, table.enemy_back_row, table.front_row, table.back_row]:
		var is_enemy: bool = row in [table.enemy_front_row, table.enemy_back_row]
		var is_front: bool = row in [table.enemy_front_row, table.front_row]
		var caption := Label.new()
		caption.text = "前排" if is_front else "后排"
		caption.position = Vector2(-9, row.position.y + 29) # 排名位于牌列左侧木边
		caption.add_theme_font_size_override("font_size", 10) # 排名的点阵字号
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.get_parent().add_child(caption)
		if row in [table.enemy_back_row, table.front_row]:
			var title := Label.new()
			title.text = "敌方战场" if is_enemy else "我方试打阵容"
			title.position = Vector2(-9, 8) if is_enemy else Vector2(16, 317) # 场名放在木边，避开首排卡牌和侧托盘
			title.add_theme_font_size_override("font_size", 10) # 标题的点阵字号
			title.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.get_parent().add_child(title)


func editing_enemy() -> bool:
	return not player_view


func trial_is_open() -> bool:
	return table.current_phase == table.GamePhase.BATTLE


func has_trial_formation() -> bool:
	return table.front_row.get_squad_count() + table.back_row.get_squad_count() > 0


func toggle_view() -> bool:
	if trial_is_open() or shape_is_open() or get_viewport().gui_is_dragging():
		return false
	var focused := get_viewport().gui_get_focus_owner()
	if focused is LineEdit or focused is TextEdit or is_instance_valid(table._inspection_overlay) or is_instance_valid(table._toolbox_overlay) or table._rune_scraper_mode:
		return false
	table._cancel_click_carry()
	player_view = not player_view
	table._build_collection_cards()
	_set_sticker_page(_sticker_page)
	refresh_view(true)
	table._refresh_drag_availability()
	view_changed.emit()
	return true


func refresh_view(animate: bool) -> void:
	if not is_instance_valid(_collection_section): return
	var fighting := trial_is_open()
	table.battle_time_bar.visible = fighting
	table.get_node("%EnemyBoardSection").visible = fighting or editing_enemy()
	table.get_node("%PlayerBoardSection").visible = fighting or player_view
	for index: int in 4:
		table.world_content.get_node("BattlefieldBrocade%d" % index).visible = fighting or (index < 2) == editing_enemy()
	if fighting or editing_enemy():
		table.set_world_view(table.WorldView.BATTLEFIELDS, animate)
	else:
		table.set_world_view(table.WorldView.COLLECTION, animate)
	_anchor_collection()
	refresh_tray_visibility()


func _anchor_collection() -> void:
	if trial_is_open():
		_collection_section.hide()
		return
	# 收藏依旧是原来的桌面节点，抵消 WorldContent 的相机位移就能保持书和落点固定。
	_collection_section.position = _collection_origin - table.COLLECTION_VIEW_ORIGIN - table.world_content.position
	_collection_section.show()


func refresh_tray_visibility() -> void:
	var fighting := trial_is_open()
	if is_instance_valid(table.enemy_resource_tray): table.enemy_resource_tray.visible = not tutorial and (fighting or editing_enemy())
	if is_instance_valid(table.player_resource_tray): table.player_resource_tray.visible = not tutorial and (fighting or player_view)
	if is_instance_valid(table.enemy_spell_preparation_tray): table.enemy_spell_preparation_tray.visible = fighting or editing_enemy()
	if is_instance_valid(table.spell_preparation_tray): table.spell_preparation_tray.visible = fighting or player_view


func prepare_trial(encounter: Dictionary, floor_number: int) -> void:
	update_chaos_preview(encounter.formation)
	trial_enemy_formation.assign(encounter.formation)
	trial_context = {"floor": floor_number}
	trial_enemy_resources.assign(encounter.resources)
	_trial_resource_layout = encounter.resource_board


func merge_trial_resource_layout(layout: Dictionary) -> Dictionary:
	# 敌方沿用正式遭遇的资源实例，我方保留本次试打手摆的资源。
	for key: String in ["disabled_by_side", "deployments", "level_resource_cards"]:
		layout[key]["enemy"] = _trial_resource_layout[key]["enemy"]
	layout["authored_enemy_layout"] = _trial_resource_layout["authored_enemy_layout"]
	return layout


func _resource_side() -> String:
	return "enemy" if editing_enemy() else "player"


func active_resource_tray() -> ResourcePreparationTray:
	return table.enemy_resource_tray if editing_enemy() else table.player_resource_tray


func load_lineup(encounter: Dictionary, resources: ResourceBoardState, is_tutorial: bool, seed: int, legacy: bool) -> void:
	cancel_shape()
	table._close_card_inspection(true)
	table._close_toolbox_inspection(false)
	table._cancel_click_carry()
	tutorial = is_tutorial
	seed_value = seed
	enemy_spell_ids.clear()
	table._restore_row_from_snapshot(table.enemy_front_row, [])
	table._restore_row_from_snapshot(table.enemy_back_row, [])
	table.resource_board_state.deployments.enemy.clear()
	refill_palette()
	for owned: OwnedCard in encounter.get("owned", []):
		table.owned_card_collection.add_existing(owned)
		if legacy:
			for index: int in owned.rune_revealed.size():
				if not owned.rune_revealed[index]: continue
				owned.rune_revealed[index] = false
				owned.set_rune_sticker(index, {"emblem_id": "混沌贴纸", "instance_id": "%s:rune:%d" % [owned.instance_id, index], "element": owned.resolved_runes[index], "temporary": false, "element_sticker": true})
	for side: Dictionary in [{"row": table.enemy_front_row, "key": &"enemy_front"}, {"row": table.enemy_back_row, "key": &"enemy_back"}]:
		table._restore_row_from_snapshot(side.row, encounter.get("rows", {}).get(side.key, []))
	for spell: OwnedCard in encounter.get("spells", []): enemy_spell_ids.append(spell.instance_id)
	table.resource_board_state.disabled_by_side.enemy.assign(resources.disabled_by_side.enemy)
	for owned: OwnedCard in resources.get_level_resource_cards("enemy"):
		table.owned_card_collection.add_existing(owned)
		table.resource_board_state.deployments.enemy[String(owned.instance_id)] = resources.deployments.enemy[String(owned.instance_id)].duplicate(true)
	if _palette.is_empty(): _build_palette()
	table._sync_legacy_collection_cards()
	table._build_collection_cards()
	table._refresh_spell_preparation_tray()
	table._refresh_drag_availability()
	_set_sticker_page(_sticker_page)


func _build_palette() -> void:
	var block := CardData.new()
	block.id = BLOCK_ID
	block.display_name = "资源占位卡"
	block.card_type = CardData.CardType.RESOURCE
	block.max_health = 0
	block.art_texture = table.player_resource_tray.DISABLED_TEXTURE
	block.effect_text = "拖到资源区，标记一个禁用格。右键格子可移除。"
	var definitions: Array = registry.values()
	definitions.sort_custom(func(a: CardData, b: CardData) -> bool: return a.rarity > b.rarity if a.rarity != b.rarity else String(a.id) < String(b.id))
	definitions.push_front(block)
	for id: StringName in Markers.MINIONS:
		definitions.erase(registry[id])
		definitions.push_front(registry[id])
	for card: CardData in definitions:
		var actions: Array = card.acquisition_action_types if card.card_type == CardData.CardType.MINION and not card.acquisition_action_types.is_empty() else [card.action_type]
		for action: int in actions: _palette.append(_new_palette_card(card, action))


func _new_palette_card(card: CardData, action: int) -> OwnedCard:
	_palette_sequence += 1
	var owned := OwnedCard.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(card.id))
	owned.initialize(card, StringName("lineup_palette_%s_%06d" % [_palette_session, _palette_sequence]), _palette_sequence, rng)
	if card.card_type == CardData.CardType.MINION:
		owned.set_acquired_action_type(action)
	table.owned_card_collection.add_existing(owned)
	return owned


func refill_palette() -> void:
	# 上场的实例留在桌上，原收藏位立即补一张同定义、同行动的空白副本。
	var templates := {}
	for index: int in _palette.size():
		var owned := _palette[index]
		if _is_placed(owned):
			_palette[index] = _new_palette_card(owned.card_data, owned.resolved_action_type)
		templates[_palette[index]] = true
	# 原拖放入口先解除部署，刷新收藏时一起清理离场的编辑实例。
	for owned: OwnedCard in table.owned_card_collection.get_cards():
		if not templates.has(owned) and not _is_placed(owned):
			table.owned_card_collection.remove_by_instance_id(owned.instance_id)


func _is_placed(owned: OwnedCard) -> bool:
	return table._is_spell_prepared(owned) or table._is_owned_card_deployed(owned)


func filtered_palette() -> Array[CardData]:
	_filtered.clear()
	var cards: Array[CardData] = []
	for owned: OwnedCard in _palette:
		var card := owned.card_data
		if card.id in Markers.MINIONS:
			if player_view or (not _pack.is_empty() and table.active_rarity_filters.is_empty()): continue
		elif not _pack.is_empty() and card.pack_id != _pack: continue
		if not table._card_matches_collection_filters(card, owned.resolved_action_type): continue
		_filtered.append(owned)
		cards.append(card)
	return cards


func palette_card_at(index: int) -> OwnedCard:
	return _filtered[index] if index >= 0 and index < _filtered.size() else null


func _build_pack_filter() -> void:
	var picker := OptionButton.new()
	pack_picker = picker
	picker.name = "LineupPackFilter"
	picker.add_item("全部卡包")
	picker.set_item_metadata(0, &"")
	picker.fit_to_longest_item = false
	picker.position = Vector2(78, -25) # 卡包筛选在收藏纸页上缘，与原筛选区错开
	picker.size = Vector2(150, 22)
	picker.z_index = 45
	var packs := {}
	for definition: CardData in registry.values():
		if not definition.pack_id.is_empty(): packs[definition.pack_id] = true
	for id: StringName in packs:
		picker.add_item(CardPackRegistry.get_display_name(id))
		picker.set_item_metadata(picker.item_count - 1, id)
	picker.item_selected.connect(func(index: int):
		_pack = picker.get_item_metadata(index)
		table.current_collection_page = 0
		table._build_collection_cards())
	table.get_node("%BookPanel").add_child(picker)


func _build_sticker_pages() -> void:
	var fusion_ids := {}
	for recipe: Dictionary in EmblemFusionRecipes.RECIPES: fusion_ids[recipe.result] = true
	var basic: Array[Dictionary] = []
	var fused: Array[Dictionary] = []
	var runes: Array[Dictionary] = []
	var wounds: Array[Dictionary] = []
	var definitions: Array[Dictionary] = table.emblem_library.get_definitions()
	for id: StringName in Markers.EMBLEMS:
		basic.append({"id": id, "name": String(id), "rarity": Markers.EMBLEMS[id], "random_slot": true})
	basic.append({"id": Markers.WOUND, "name": String(Markers.WOUND), "status_kind": "wound", "random_slot": true})
	table.emblem_library.set_definitions(definitions + basic)
	for definition: Dictionary in definitions:
		if definition.get("status_kind") == "wound":
			wounds.append(definition)
		elif definition.get("target") == "rune":
			if Builder.RUNE_MARKERS.has(String(definition.id)): runes.append(definition)
		elif fusion_ids.has(definition.id):
			fused.append(definition)
		else:
			basic.append(definition)
	_add_sticker_pages("基础纹章", basic)
	_add_sticker_pages("合成纹章", fused)
	# 符文贴纸后继续排伤势；目录分页只保证初次展示时不重叠，不限制真实库存。
	runes.append_array(wounds)
	_add_sticker_pages("符文贴纸", runes, "伤势")
	table.emblem_library.inventory_changed.connect(_replenish_stickers.call_deferred)
	var position := Vector2(6, 40) # 翻页控件紧凑排在工具箱左页内
	var arrow_size := Vector2(12, 12) # 左右箭头的原生像素尺寸
	_sticker_previous = _label_button(table.emblem_library, "‹", position, arrow_size, func(): _set_sticker_page(_sticker_page - 1))
	_sticker_page_button = _label_button(table.emblem_library, "", position + Vector2(15, 0), Vector2(48, 12), func(): _set_sticker_page(_sticker_page + 1))
	_sticker_next = _label_button(table.emblem_library, "›", position + Vector2(66, 0), arrow_size, func(): _set_sticker_page(_sticker_page + 1))
	for control: Button in [_sticker_previous, _sticker_page_button, _sticker_next]:
		control.add_theme_font_size_override("font_size", 7) # 工具箱展开时原生像素文字随画布放大
		control.z_index = 80
		control.hide()
	set_process(true)


func _add_sticker_pages(title: String, definitions: Array[Dictionary], wound_title: String = "") -> void:
	var page: Array[Dictionary] = []
	var positions := {}
	var occupied: Array[Rect2] = [Rect2(6, 40, 78, 12)] # 编辑器翻页控件仍占工具箱左页的一条窄区
	for definition: Dictionary in definitions:
		var state := _make_sticker_state(definition, String(definition.id))
		var sticker_size := EmblemStickerInventory.item_size(state)
		var point := _palette_position(sticker_size, occupied)
		if point.x < 0:
			_sticker_pages.append({"title": title, "definitions": page, "positions": positions})
			page = []
			positions = {}
			occupied = [Rect2(6, 40, 78, 12)]
			point = _palette_position(sticker_size, occupied)
			if not wound_title.is_empty() and definition.get("status_kind") == "wound": title = wound_title
		page.append(definition)
		positions[String(definition.id)] = [point.x, point.y]
		occupied.append(Rect2(point, sticker_size))
	if not page.is_empty(): _sticker_pages.append({"title": title, "definitions": page, "positions": positions})


func _palette_position(sticker_size: Vector2, occupied: Array[Rect2]) -> Vector2:
	var area := EmblemStickerInventory.PAPER_AREA
	for y: int in range(int(area.position.y), int(area.end.y - sticker_size.y) + 1):
		var x := int(area.position.x)
		while x <= int(area.end.x - sticker_size.x):
			var point := Vector2(x, y)
			var bounds := Rect2(point, sticker_size)
			if bounds.intersects(EmblemStickerInventory.SCRAPER_AREA):
				x = int(EmblemStickerInventory.SCRAPER_AREA.end.x)
				continue
			var conflict := false
			for other: Rect2 in occupied:
				if not bounds.grow(1).intersects(other): continue
				x = maxi(x + 1, ceili(other.end.x) + 2)
				conflict = true
				break
			if not conflict: return point
	return Vector2(-1, -1)


func _process(_delta: float) -> void:
	var expanded: bool = table._inspection_library_expanded or is_instance_valid(table._toolbox_overlay)
	for control: Button in [_sticker_previous, _sticker_page_button, _sticker_next]: control.visible = expanded
	if is_instance_valid(_stat_toolbox):
		_stat_toolbox.visible = not expanded and not table._inspection_closing


func add_stat_toolbox(overlay: Control, owned: OwnedCard, card_position: Vector2) -> void:
	const Popup = preload("res://scripts/ui/card_effect_popup.gd")
	(overlay.get_node("InspectionHelp") as Label).text = "点击右侧纸页切换数值工具箱和贴纸页，右键或按 Esc 关闭"
	_stat_toolbox = PanelContainer.new()
	_stat_toolbox.name = "LineupStatToolbox"
	_stat_toolbox.z_index = 24
	_stat_toolbox.visible = not table._inspection_library_expanded
	_stat_toolbox.custom_minimum_size.x = table.INSPECTION_EFFECT_BOX_WIDTH
	_stat_toolbox.position = Vector2(card_position.x - table.INSPECTION_EFFECT_BOX_WIDTH - table.INSPECTION_LIBRARY_GAP, table.INSPECTION_EFFECT_BOX_TOP)
	var style := Popup._style(Color("252c35"), Color("ced8d5"), 2)
	style.set_content_margin_all(14) # 给加减按钮和边框留出内距
	_stat_toolbox.add_theme_stylebox_override("panel", style)
	overlay.add_child(_stat_toolbox)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10) # 分隔标题、调节区和说明
	_stat_toolbox.add_child(column)
	var title := Label.new()
	title.text = "数值工具箱"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", Popup.TITLE_SIZE)
	title.add_theme_color_override("font_color", Color("f5df9b"))
	column.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("v_separation", 8) # 避免相邻行误触
	column.add_child(grid)
	for stat: StringName in STAT_TITLES:
		var caption := Label.new()
		caption.text = STAT_TITLES[stat]
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(caption)
		var extent := Vector2(36, 34) # 单次调节按钮的点击区域
		var minus := _label_button(grid, "−", Vector2.ZERO, extent, _edit_stat.bind(owned, stat, -1))
		minus.name = String(stat) + "_minus"
		var value := Label.new()
		value.name = stat
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.custom_minimum_size.x = 56 # 容纳带符号的三位差额
		grid.add_child(value)
		var plus := _label_button(grid, "+", Vector2.ZERO, extent, _edit_stat.bind(owned, stat, 1))
		plus.name = String(stat) + "_plus"
	var hint := Label.new()
	hint.text = "每层热诚改变 %d%% 冷却速度\n按住 Shift 每次调 %d 点" % [roundi(BattleRules.ZEAL_SPEED_PER_LAYER * 100), STAT_LARGE_STEP]
	hint.add_theme_color_override("font_color", Color("b9c9d0"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(hint)
	_label_button(column, "重置本卡加成", Vector2.ZERO, Vector2(0, 32), _edit_stat.bind(owned, &"", 0)).name = "ResetStats"
	_refresh_stat_toolbox(owned)


func _edit_stat(owned: OwnedCard, stat: StringName, direction: int) -> void:
	if not table._inspection_tools_enabled() or table._inspection_owned_card != owned: return
	if direction == 0:
		for key: StringName in STAT_TITLES: owned.permanent_growth.erase(key)
	else:
		var current := owned.get_permanent_growth(stat)
		var next := current + direction * (STAT_LARGE_STEP if Input.is_key_pressed(KEY_SHIFT) else 1)
		match stat:
			OwnedCard.STAT_BONUS_VALUE: next = clampf(next, -CardData.MAXIMUM_BASE_VALUE, CardData.MAXIMUM_BASE_VALUE)
			OwnedCard.STAT_BONUS_ARMOR: next = clampf(next, -CardData.MAXIMUM_ARMOR, CardData.MAXIMUM_ARMOR)
			OwnedCard.STAT_BONUS_MAX_HEALTH: next = clampf(next, 1 - owned.get_base_stat_with_permanent_growth(OwnedCard.STAT_MAX_HEALTH), CardData.MAXIMUM_HEALTH)
			OwnedCard.STAT_BONUS_ZEAL:
				var fastest := owned.card_data.cooldown_seconds / BattleRules.MINIMUM_ACTION_INTERVAL_SECONDS
				next = clampf(next, roundi((BattleRules.MINIMUM_ACTION_SPEED - 1) / BattleRules.ZEAL_SPEED_PER_LAYER), ceili((fastest - 1) / BattleRules.ZEAL_SPEED_PER_LAYER))
		if not owned.apply_permanent_growth(stat, next - current): return
		if is_zero_approx(next): owned.permanent_growth.erase(stat)
	_refresh_stat_toolbox(owned)
	table._refresh_owned_card_status_visuals(owned)


func _refresh_stat_toolbox(owned: OwnedCard) -> void:
	var changed := false
	for stat: StringName in STAT_TITLES:
		var value := _stat_toolbox.find_child(stat, true, false) as Label
		var amount := roundi(owned.get_permanent_growth(stat))
		value.text = "%+d" % amount if amount != 0 else "0"
		value.add_theme_color_override("font_color", CardView._get_stat_color(amount))
		if amount != 0: changed = true
	(_stat_toolbox.find_child("ResetStats", true, false) as Button).disabled = not changed


func _set_sticker_page(page: int) -> void:
	var pages := _sticker_pages.size()
	_sticker_page = posmod(page, pages)
	_sticker_page_button.text = "%s %d/%d" % [_sticker_pages[_sticker_page].title, _sticker_page + 1, pages]
	_refilling_stickers = true
	table.emblem_library.restore_inventory_state([])
	_refilling_stickers = false
	_replenish_stickers()


func _replenish_stickers() -> void:
	if _refilling_stickers or not is_instance_valid(table): return
	_refilling_stickers = true
	var current: Array = table.emblem_library.get_inventory_state()
	var missing: Array[Dictionary] = []
	for definition: Dictionary in _sticker_pages[_sticker_page].definitions:
		if player_view and definition.get("random_slot", false): continue
		var id := String(definition.id)
		if current.any(func(item: Dictionary) -> bool: return String(item.get("emblem_id", item.get("wound_id", ""))) == id): continue
		_sticker_sequence += 1
		var state := _make_sticker_state(definition, "lineup_sticker_%s_%d" % [_palette_session, _sticker_sequence])
		state["paper_position"] = _sticker_pages[_sticker_page].positions[id].duplicate()
		missing.append(state)
	if not missing.is_empty(): table.emblem_library.receive_stickers(missing)
	_refilling_stickers = false


func _make_sticker_state(definition: Dictionary, instance_id: String) -> Dictionary:
	var id := String(definition.id)
	var state := {"instance_id": instance_id, "source": "lineup", "temporary": false}
	if definition.get("status_kind") == "wound":
		state["wound_id"] = id
		state["kind"] = "wound"
		state["level"] = int(definition.get("level", 3 if id.ends_with("Ⅲ") else 2 if id.ends_with("Ⅱ") else 1))
	else:
		state["emblem_id"] = id
		state["element_sticker"] = definition.get("target") == "rune"
	return state


func sample_rune(owned: OwnedCard, index: int) -> int:
	# 与正式遭遇按同样的成员顺序初始化。混沌标记显示本次试打会使用的值。
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for row: BattlefieldRow in table._editable_battlefield_rows():
		for slot: BoardSlot in row.get_squads():
			var squad := slot.get_squad_data()
			for card: CardData in squad.horizontal_cards:
				var member := squad.get_owned_card(card)
				if member == null: continue
				var sample := OwnedCard.new()
				sample.initialize(member.card_data, &"lineup_rune_preview", 0, rng)
				if member == owned: return int(sample.resolved_runes[index])
	return 0


func get_trial_player_cards() -> Array[OwnedCard]:
	var rows: Array[BattlefieldRow] = [table.front_row, table.back_row]
	var owned := _get_formation_cards(rows)
	owned.append_array(table._get_prepared_spell_instances())
	owned.append_array(table._get_deployed_resource_cards("player"))
	return owned


func _get_formation_cards(rows: Array[BattlefieldRow]) -> Array[OwnedCard]:
	var owned: Array[OwnedCard] = []
	for row: BattlefieldRow in rows:
		for slot: BoardSlot in row.get_squads():
			var squad := slot.get_squad_data()
			for card: CardData in squad.horizontal_cards:
				var member := squad.get_owned_card(card)
				if member != null: owned.append(member)
			owned.append_array(squad.get_equipped_items())
	return owned


func capture_visual() -> Dictionary:
	var rows := {&"enemy_front": table._duplicate_row_squads(table.enemy_front_row), &"enemy_back": table._duplicate_row_squads(table.enemy_back_row)}
	var enemy_rows: Array[BattlefieldRow] = [table.enemy_front_row, table.enemy_back_row]
	var owned := _get_formation_cards(enemy_rows)
	var spells: Array[OwnedCard] = table._prepared_spell_instances(enemy_spell_ids)
	owned.append_array(spells)
	var states: Array[Dictionary] = []
	for instance: OwnedCard in owned:
		var state := instance.capture_state()
		# 混沌的试打预览值不属于布置数据，切种子不会产生撤销步骤。
		for sticker: Dictionary in state.rune_stickers:
			if sticker.get("emblem_id") == "混沌贴纸": sticker["element"] = CardData.ElementType.FIRE
		states.append(state)
	var serializer := SAVE.new()
	var board: ResourceBoardState = table.resource_board_state
	var resources: Array[Dictionary] = []
	for id: String in board.deployments.enemy:
		var instance: OwnedCard = table.owned_card_collection.get_by_instance_id(StringName(id))
		if instance == null: continue
		var placement: Dictionary = board.deployments.enemy[id]
		resources.append({"card_id": String(instance.card_data.id), "shape": placement.shape.duplicate(true), "anchor": placement.anchor.duplicate()})
	var blocked: Array = board.capture_state().disabled_by_side.enemy
	return {"encounter": {
		"status_slot_migration_version": SAVE.STATUS_SLOT_MIGRATION_VERSION,
		"collection": serializer._encode_collection_state({"cards": states}),
		"rows": serializer._encode_rows(rows),
		"spell_ids": Array(spells.map(func(spell: OwnedCard) -> String: return String(spell.instance_id))),
	}, "resources": resources, "blocked": blocked}


func update_chaos_preview(formation: Array) -> void:
	for entry: Dictionary in formation:
		var squad: SquadData = entry.squad_data
		for card: CardData in squad.horizontal_cards:
			var resolved := squad.get_owned_card(card)
			if resolved == null: continue
			var owned: OwnedCard = table.owned_card_collection.get_by_instance_id(resolved.instance_id)
			if owned == null: continue
			var changed := false
			for index: int in owned.rune_stickers.size():
				var sticker: Dictionary = owned.rune_stickers[index]
				if sticker.get("emblem_id") != "混沌贴纸" or sticker.element == resolved.resolved_runes[index]: continue
				sticker["element"] = resolved.resolved_runes[index]
				changed = true
			if changed: table._refresh_owned_card_status_visuals(owned)


func resource_resolution(owned: OwnedCard, cell: Vector2i) -> Dictionary:
	return {"valid": not tutorial and _cell_available(cell) and _can_add_blocker(owned), "editor_cell": cell, "has_target": true}


func _cell_available(cell: Vector2i, except_id: StringName = &"") -> bool:
	var board: ResourceBoardState = table.resource_board_state
	if not Layout.is_valid_cell(cell) or cell in board.disabled_by_side[_resource_side()]: return false
	for id: String in board.deployments[_resource_side()]:
		if id == String(except_id): continue
		var placement: Dictionary = board.deployments[_resource_side()][id]
		var relative := cell - Vector2i(placement.anchor[0], placement.anchor[1])
		if [relative.x, relative.y] in placement.shape: return false
	return true


func _can_add_blocker(owned: OwnedCard) -> bool:
	return owned.card_data.id != BLOCK_ID or editing_enemy() or table.resource_board_state.disabled_by_side.player.size() < 3


func begin_resource_drop(owned: OwnedCard, cell: Vector2i) -> bool:
	if trial_is_open() or tutorial or not _cell_available(cell) or not _can_add_blocker(owned): return false
	if owned.card_data.id == BLOCK_ID:
		table.resource_board_state.disabled_by_side[_resource_side()].append(cell)
		table._refresh_resource_preparation_trays()
		return true
	_begin_shape(owned, [cell])
	return true


func _resource_context_click(cell: Vector2i) -> bool:
	if trial_is_open(): return false
	var board: ResourceBoardState = table.resource_board_state
	if cell in board.disabled_by_side[_resource_side()]:
		board.disabled_by_side[_resource_side()].erase(cell)
		table._refresh_resource_preparation_trays()
		return true
	var id: StringName = active_resource_tray()._piece_by_cell.get(cell, &"")
	var owned: OwnedCard = table.owned_card_collection.get_by_instance_id(id)
	if owned == null: return false
	var placement: Dictionary = board.deployments[_resource_side()][String(id)]
	var cells: Array[Vector2i] = []
	for piece: Array in placement.shape: cells.append(Vector2i(placement.anchor[0] + piece[0], placement.anchor[1] + piece[1]))
	_begin_shape(owned, cells)
	return true


func _begin_shape(owned: OwnedCard, cells: Array[Vector2i]) -> void:
	cancel_shape()
	_shape_card = owned
	_shape_cells.assign(cells)
	_shape_modal = ColorRect.new()
	_shape_modal.name = "LineupResourceShapeEditor"
	_shape_modal.color = Color(0, 0, 0, SHAPE_MODAL_ALPHA)
	_shape_modal.z_index = 4015
	_shape_modal.gui_input.connect(_shape_input)
	add_child(_shape_modal)
	_shape_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shape_grid = Control.new()
	_shape_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tray := active_resource_tray()
	_shape_grid.position = _shape_modal.get_global_transform_with_canvas().affine_inverse() * (tray.get_global_transform_with_canvas() * tray.LAYOUT_ORIGIN)
	_shape_grid.size = Vector2(Layout.BOARD_SIZE)
	_shape_modal.add_child(_shape_grid)
	_shape_grid.draw.connect(_draw_shape_grid)
	var strip := PanelContainer.new()
	strip.position = Vector2(204, _shape_grid.position.y) if editing_enemy() else Vector2(793, _shape_grid.position.y) # 形状提示放在资源板内侧
	_shape_modal.add_child(strip)
	var controls := VBoxContainer.new()
	strip.add_child(controls)
	_shape_count = Label.new()
	controls.add_child(_shape_count)
	_shape_confirm = _label_button(controls, "确定形状", Vector2.ZERO, Vector2.ZERO, confirm_shape)
	_label_button(controls, "取消", Vector2.ZERO, Vector2.ZERO, cancel_shape)
	_refresh_shape()


func _shape_input(event: InputEvent) -> void:
	if event is not InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT: return
	var point: Vector2 = event.position - _shape_grid.position
	for cell: Vector2i in Layout.valid_cells():
		if table.player_resource_tray._contains_hex_point(Layout.center(cell), point):
			select_shape_cell(cell)
			return


func select_shape_cell(cell: Vector2i) -> bool:
	if _shape_card == null or not _cell_available(cell, _shape_card.instance_id): return false
	var candidate := _shape_cells.duplicate()
	if cell in candidate:
		candidate.erase(cell)
	else:
		if candidate.size() >= int(_shape_card.card_data.rarity) + 1: return false
		candidate.append(cell)
	if not candidate.is_empty() and not Layout.is_connected_shape(candidate): return false
	_shape_cells.assign(candidate)
	_refresh_shape()
	return true


func _draw_shape_grid() -> void:
	for cell: Vector2i in Layout.valid_cells():
		if not _cell_available(cell, _shape_card.instance_id): continue
		var center := Layout.center(cell)
		var points := PackedVector2Array([Vector2(-8, -15), Vector2(8, -15), Vector2(16, 0), Vector2(8, 15), Vector2(-8, 15), Vector2(-16, 0)])
		for index: int in points.size(): points[index] += center
		_shape_grid.draw_colored_polygon(points, Color("947643") if cell in _shape_cells else Color("344f58"))
		points.append(points[0])
		_shape_grid.draw_polyline(points, Color("f1ce83") if cell in _shape_cells else Color("85a4a5"), 1.0)


func _refresh_shape() -> void:
	var need := int(_shape_card.card_data.rarity) + 1
	_shape_confirm.disabled = _shape_cells.size() != need
	_shape_count.text = "%s · 选取相连格 %d/%d" % [_shape_card.card_data.display_name, _shape_cells.size(), need]
	_shape_grid.queue_redraw()


func confirm_shape() -> void:
	if _shape_card == null or _shape_cells.size() != int(_shape_card.card_data.rarity) + 1: return
	var shape := Layout.normalize_shape(_shape_cells)
	var sorted: Array[Vector2i] = _shape_cells.duplicate()
	sorted.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y if a.y != b.y else a.x < b.x)
	var anchor := sorted[0] - shape[0]
	if not table.resource_board_state.try_deploy(_resource_side(), String(_shape_card.instance_id), shape, anchor, shape[0]): return
	_shape_card.resource_shape.assign(shape)
	cancel_shape()
	table._build_collection_cards()


func cancel_shape() -> void:
	if is_instance_valid(_shape_modal):
		_shape_modal.hide()
		_shape_modal.queue_free()
	_shape_modal = null
	_shape_card = null
	_shape_cells.clear()


func shape_is_open() -> bool:
	return is_instance_valid(_shape_modal)


func _label_button(parent: Control, text: String, position: Vector2, extent: Vector2, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.position = position
	button.custom_minimum_size = extent
	button.pressed.connect(action)
	parent.add_child(button)
	return button
