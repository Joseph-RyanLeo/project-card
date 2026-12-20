extends SceneTree

## 用正式场景和真实临时资源验证发现、筛选、草稿与保存；不改动正式卡牌数值。
const SCENE := preload("res://scenes/tools/CardArtTuner.tscn")
const PROBE_PATH := "res://resources/cards/_card_tuner_discovery_probe.tres"
var fixture_path := OS.get_temp_dir().path_join("project-card-tuner-edit-%d.tres" % OS.get_process_id())
var failures := 0
var assertions := 0
var tuner: CardArtTuner
func _initialize() -> void: _run.call_deferred()
func check(value: bool, message: String) -> void:
	assertions += 1
	if not value: failures += 1; push_error("FAIL: " + message)
func enter_text(input: LineEdit, value: String) -> void:
	# LineEdit程序赋值不会发出text_changed；发出与用户输入相同的控件信号。
	input.text = value
	input.text_changed.emit(value)
func select_finish(finish: int) -> void:
	tuner.finish_selector.select(finish)
	tuner.finish_selector.item_selected.emit(finish)

func select_background(style: CardData.BackgroundStyle) -> void:
	tuner.background_selector.select(style)
	tuner.background_selector.item_selected.emit(style)


func select_pack(pack: StringName) -> void:
	for index: int in tuner.pack_selector.item_count:
		if tuner.pack_selector.get_item_metadata(index) == pack:
			tuner.pack_selector.select(index)
			tuner.pack_selector.item_selected.emit(index)
			return
	check(false, "存在卡包：" + String(pack))
func select_type(type: int) -> void:
	for index: int in tuner.card_type_selector.item_count:
		if tuner.card_type_selector.get_item_id(index) == type:
			tuner.card_type_selector.select(index)
			tuner.card_type_selector.item_selected.emit(index)
			return
	check(false, "存在种类")
func _run() -> void:
	root.size = Vector2i(1280, 720)
	tuner = SCENE.instantiate()
	root.add_child(tuner)
	await process_frame
	await process_frame
	check(tuner.finish_selector.get_selected_id() == CardFinishPreview.Finish.PLAIN, "打开调整器默认编辑关卡使用的普通卡取景")
	for group: StringName in CardPackRegistry.CARD_GROUP_NAMES:
		select_pack(group)
		check(tuner.pack_selector.get_item_text(tuner.pack_selector.selected) == CardPackRegistry.CARD_GROUP_NAMES[group]
			and tuner.card_selector.item_count > 0 and not CardPackRegistry.PACKS.has(group), "事件和开发分组有中文名称，仍可筛选实际资源")
	select_pack(&"ironwall_inscription")
	check(tuner.card_selector.item_count == 38, "铁壁38张自动纳入，包含衍生与缺图卡")
	select_type(CardData.CardType.MINION)
	check(tuner.card_selector.item_count == 21, "铁壁随从筛选21张")
	select_type(CardData.CardType.EQUIPMENT)
	check(tuner.card_selector.item_count == 13, "铁壁装备筛选13张")
	select_type(CardData.CardType.SPELL)
	check(tuner.card_selector.item_count == 3 and not tuner.value_spin_box.editable and not tuner.health_spin_box.editable and not tuner.armor_spin_box.editable, "铁壁法术3张且无通用属性编辑")
	select_type(CardData.CardType.RESOURCE)
	check(tuner.card_selector.item_count == 1 and tuner.card_data.id == &"gear_scrap", "铁壁衍生资源收录")
	check(not tuner.value_spin_box.editable and tuner.health_spin_box.editable and tuner.armor_spin_box.editable, "资源只编辑生命护甲")
	select_pack(&"silvermoon_chapter")
	select_type(CardArtTuner.ALL_CARD_TYPES)
	check(tuner.card_selector.item_count == 37, "银月37张自动纳入")
	select_pack(CardArtTuner.ALL_PACK_ID)
	select_pack(&"")
	check(tuner.card_selector.item_count > 0, "未指定卡包单独可选")
	for index: int in tuner.card_selector.item_count:
		check((load(tuner.card_selector.get_item_metadata(index)) as CardData).pack_id.is_empty(), "未指定卡包不混入有归属卡")
	select_pack(CardArtTuner.ALL_PACK_ID)
	var total := tuner.card_selector.item_count
	check(total == CardArtTuner.discover_card_resource_paths().size() and total > 150, "全部卡包与全部种类")
	enter_text(tuner.search_input, "field_beer_machine")
	check(tuner.card_selector.item_count == 1 and tuner.card_data.id == &"field_beer_machine", "ID搜索")
	enter_text(tuner.search_input, "随军啤酒机")
	check(tuner.card_selector.item_count == 1, "名称搜索")
	enter_text(tuner.search_input, "没有这张卡牌_123")
	check(tuner.card_selector.item_count == 0 and tuner.card_data == null and tuner.save_button.disabled, "空筛选不残留旧卡")
	enter_text(tuner.search_input, "")
	# 在打开的调整器中新增真实资源，刷新后自动发现，不需要再维护名单。
	check(not FileAccess.file_exists(PROBE_PATH), "临时探针不覆盖已有资源")
	if FileAccess.file_exists(PROBE_PATH): tuner.queue_free(); quit(1); return
	var probe := CardData.new()
	probe.id = &"tuner_discovery_probe"
	probe.display_name = "自动发现测试卡"
	probe.pack_id = &"tuner_discovery_test"
	check(ResourceSaver.save(probe, PROBE_PATH) == OK, "新增真实卡牌资源")
	tuner.refresh_catalog_button.pressed.emit()
	select_pack(&"tuner_discovery_test")
	check(tuner.card_selector.item_count == 1 and tuner.card_data.id == probe.id, "新增卡与新增卡包刷新后自动出现")
	select_pack(CardArtTuner.ALL_PACK_ID)
	# 编辑与持久化使用独立临时文件，正式卡牌保持原值。
	var fixture := CardData.new()
	fixture.id = &"tuner_edit_fixture"
	fixture.display_name = "原始名称"
	fixture.base_value = 3
	fixture.max_health = 8
	fixture.armor = 4
	fixture.cooldown_seconds = 6
	fixture.content_effect = &"kept_effect"
	fixture.keywords = [&"kept_keyword"]
	fixture.art_texture = (load("res://resources/cards/militia.tres") as CardData).art_texture
	check(ResourceSaver.save(fixture, fixture_path) == OK, "保存独立编辑夹具")
	tuner.card_data = load(fixture_path)
	var source := tuner.card_data
	var original_bytes := FileAccess.get_file_as_bytes(fixture_path)
	var original := CardData.BackgroundStyle.ORIGINAL
	var alley := CardData.BackgroundStyle.BLUE_ALLEY
	var plaza := CardData.BackgroundStyle.SUNNY_SQUARE
	tuner.background_x_spin_box.value = 2
	select_background(alley)
	tuner.background_x_spin_box.value = 7
	tuner.background_y_spin_box.value = -5
	await process_frame
	var art := tuner.preview_card.art_background
	check(art.texture == CardData.BACKGROUND_TEXTURES[alley] and art.size == Vector2(108, 144), "蓝色街巷以108×144原图显示")
	check(art.position == ((tuner.preview_card.art_panel.size - art.size) * 0.5).floor() + Vector2(7, -5), "预览的背景按像素应用独立偏移")
	select_background(plaza)
	tuner.background_y_spin_box.value = 4
	await process_frame
	check(art.texture == CardData.BACKGROUND_TEXTURES[plaza] and art.size == Vector2(108, 144), "晴日广场以108×144原图显示")
	var previous_finish := tuner.finish_selector.selected
	select_finish(CardFinishPreview.Finish.OVERFRAME)
	tuner.background_y_spin_box.value = -4
	await process_frame
	check(art.size == Vector2(108, 144) and art.position == ((tuner.preview_card.art_panel.size - art.size) * 0.5).floor() + Vector2(0, -4), "随从超框按自己的背景位置显示原生像素")
	select_finish(previous_finish)
	check(tuner.background_y_spin_box.value == 4, "随从切回此前工艺后恢复普通背景位置")
	select_background(original)
	check(tuner.background_x_spin_box.value == 2, "切回原始背景恢复独立位置")
	await process_frame
	check(art.texture == CardData.BACKGROUND_TEXTURES[original] and art.size == Vector2(97, 102), "原始背景使用原始像素尺寸")
	select_background(alley)
	check(tuner.background_x_spin_box.value == 7 and tuner.background_y_spin_box.value == -5, "切回蓝色街巷恢复独立位置")
	check(source.background_style == original and source.background_offsets.is_empty(), "背景编辑只进入草稿")
	enter_text(tuner.name_input, "新的名称")
	tuner.value_spin_box.value = 7
	tuner.health_spin_box.value = 12
	tuner.armor_spin_box.value = 9
	check(tuner.cooldown_spin_box.value == 6 and tuner.cooldown_spin_box.editable, "读取随从基础冷却")
	tuner.cooldown_spin_box.value = 5.5
	select_finish(CardFinishPreview.Finish.FOIL)
	tuner.preview_art_offset = Vector2i(2, -3)
	await process_frame
	check(tuner.preview_card.card_data.display_name == "新的名称" and tuner.preview_card.card_data.base_value == 7 and tuner.preview_card.card_data.max_health == 12 and tuner.preview_card.card_data.armor == 9, "控件实时更新卡面草稿")
	check(source.display_name == "原始名称" and source.base_value == 3 and FileAccess.get_file_as_bytes(fixture_path) == original_bytes, "保存前内存定义与磁盘不变")
	tuner.card_data = load("res://resources/cards/field_beer_machine.tres")
	tuner.card_data = source
	check(tuner.name_input.text == "新的名称" and tuner.value_spin_box.value == 7 and tuner.preview_art_offset == Vector2i(2, -3), "切卡保留名称数值与取景草稿")
	tuner.name_input.grab_focus()
	var arrow := InputEventKey.new()
	arrow.keycode = KEY_LEFT
	arrow.pressed = true
	tuner._input(arrow)
	check(tuner.preview_art_offset == Vector2i(2, -3), "编辑文字时方向键不移动立绘")
	tuner.name_input.release_focus()
	tuner._input(arrow)
	check(tuner.preview_art_offset == Vector2i(1, -3), "无输入框焦点时方向键微调")
	tuner.save_button.pressed.emit()
	var persisted := ResourceLoader.load(fixture_path, "", ResourceLoader.CACHE_MODE_IGNORE) as CardData
	check(persisted.display_name == "新的名称" and persisted.base_value == 7 and persisted.max_health == 12 and persisted.armor == 9 and persisted.get_art_offset_for_finish(&"foil") == Vector2i(1, -3) and persisted.art_offset == Vector2i(1, -3), "从闪卡预览保存后磁盘读回非超框共用取景")
	check(persisted.background_style == alley and persisted.get_background_offset(alley) == Vector2i(7, -5) and persisted.get_background_offset(plaza) == Vector2i(0, 4) and persisted.get_background_offset(original) == Vector2i(2, 0), "选中的背景和三组位置可从磁盘读回")
	check(persisted.get_background_offset(plaza, true) == Vector2i(0, -4), "随从超框背景位置独立保存")
	check(persisted.id == &"tuner_edit_fixture" and persisted.cooldown_seconds == 5.5 and persisted.content_effect == &"kept_effect" and persisted.keywords == [&"kept_keyword"], "保存小数冷却并保留稳定ID、效果与关键词")
	check(not tuner._has_unsaved_changes(source), "保存清除当前草稿脏标记")
	enter_text(tuner.name_input, "")
	tuner.save_button.pressed.emit()
	persisted = ResourceLoader.load(fixture_path, "", ResourceLoader.CACHE_MODE_IGNORE) as CardData
	check(persisted.display_name == "新的名称" and source.display_name == "新的名称", "空名拒绝保存且保留原值")
	tuner.reload_button.pressed.emit()
	check(tuner.name_input.text == "新的名称" and not tuner._has_unsaved_changes(source), "重新载入放弃草稿")
	# 模拟外部只更改未编辑字段：保存名称不能把最新护甲或规则覆盖回旧版本。
	persisted.armor = 15
	persisted.effect_text = "外部更新规则"
	ResourceSaver.save(persisted, fixture_path)
	enter_text(tuner.name_input, "仅修改名称")
	tuner.save_button.pressed.emit()
	persisted = ResourceLoader.load(fixture_path, "", ResourceLoader.CACHE_MODE_IGNORE) as CardData
	check(persisted.display_name == "仅修改名称" and persisted.armor == 15 and persisted.effect_text == "外部更新规则", "只叠加实际编辑字段，保留磁盘新资料")
	await test_finish_offsets(source)
	var equipment := (load("res://resources/cards/sentry_pistol.tres") as CardData).duplicate() as CardData
	tuner.card_data = equipment
	tuner.value_spin_box.value = -2
	tuner.health_spin_box.value = -3
	check(not tuner.cooldown_spin_box.visible, "装备不显示随从冷却")
	tuner.armor_spin_box.value = 11
	await process_frame
	check(tuner.preview_card.card_data.equipment_action_delta == -2 and tuner.preview_card.card_data.equipment_health_delta == -3 and tuner.preview_card.card_data.equipment_armor_delta == 11, "装备编辑正确的修正字段")
	check(equipment.equipment_action_delta == 1 and equipment.equipment_health_delta == 0 and equipment.equipment_armor_delta == 0, "装备预览不污染原资源")
	check(tuner.value_title.text == "攻击力修正" and tuner.health_title.text == "生命修正", "装备字段标签明确")
	await test_shared_overframe_background()
	await test_main_save_refresh(source)
	tuner.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROBE_PATH))
	DirAccess.remove_absolute(fixture_path)
	print("卡面调整器重构：%d条断言，%d失败" % [assertions, failures])
	quit(1 if failures else 0)


func test_shared_overframe_background() -> void:
	for path: String in ["sentry_pistol", "moonfire", "moondew"]:
		var definition := (load("res://resources/cards/%s.tres" % path) as CardData).duplicate() as CardData
		tuner.card_data = definition
		select_finish(CardFinishPreview.Finish.OVERFRAME)
		select_background(CardData.BackgroundStyle.BLUE_ALLEY)
		tuner.background_x_spin_box.value = 6
		tuner.background_y_spin_box.value = -7
		await process_frame
		var art := tuner.preview_card.art_background
		var panel := tuner.preview_card.art_panel
		var overframe_location := panel.position + art.position
		var overframe_window := panel.size
		for finish: int in range(CardFinishPreview.LABELS.size()):
			if finish == CardFinishPreview.Finish.OVERFRAME: continue
			select_finish(finish)
			await process_frame
			check(panel.position + art.position == overframe_location and panel.size != overframe_window, "%s 工艺 %d 的背景与超框对齐，裁切仍由卡框决定" % [path, finish])
			check(tuner.background_x_spin_box.value == 6 and tuner.background_y_spin_box.value == -7, "%s 的各工艺显示同一背景坐标" % path)
		check(definition.background_overframe_offsets.get(CardData.BackgroundStyle.BLUE_ALLEY) != Vector2i(6, -7), "%s 的背景草稿独立于源资源" % path)


func test_finish_offsets(source: CardData) -> void:
	var disk_before := FileAccess.get_file_as_bytes(fixture_path)
	var base := source.art_offset
	var overframe_before := source.get_art_offset_for_finish(&"overframe")
	select_finish(CardFinishPreview.Finish.OVERFRAME)
	check(tuner.preview_art_offset == overframe_before, "首次调整共用取景时保留超框原位置")
	tuner.preview_art_offset = Vector2i(7, -9)
	await process_frame
	check(source.get_art_offset_for_finish(&"overframe") == overframe_before and FileAccess.get_file_as_bytes(fixture_path) == disk_before, "超框取景草稿不污染原资源字典或磁盘")
	select_finish(CardFinishPreview.Finish.FOIL)
	check(tuner.preview_art_offset == base, "切回闪卡读取非超框共用取景")
	tuner.preview_art_offset = Vector2i(2, 4)
	for finish: int in CardFinishPreview.LABELS.size():
		if finish == CardFinishPreview.Finish.OVERFRAME: continue
		select_finish(finish)
		check(tuner.preview_art_offset == Vector2i(2, 4), "非超框工艺 %d 共用本卡当前草稿" % finish)
	select_finish(CardFinishPreview.Finish.PLAIN)
	tuner.preview_art_offset = Vector2i(-2, 8)
	select_finish(CardFinishPreview.Finish.OVERFRAME)
	check(tuner.preview_art_offset == Vector2i(7, -9), "普通卡取景修改不带动超框卡")
	tuner.save_button.pressed.emit()
	var persisted := ResourceLoader.load(fixture_path, "", ResourceLoader.CACHE_MODE_IGNORE) as CardData
	check(persisted.art_offset == Vector2i(-2, 8) and persisted.art_finish_offsets == {&"overframe": Vector2i(7, -9)}, "磁盘只保存共用取景和超框取景")
	for key: StringName in [&"foil", &"holographic", &"embossed", &"fractured", &"frosted", &"fingerprint"]:
		check(persisted.get_art_offset_for_finish(key) == Vector2i(-2, 8), "从磁盘加载的非超框外观沿用共用坐标：" + String(key))
	tuner.card_data = load("res://resources/cards/militia.tres")
	tuner.card_data = source
	tuner.reload_button.pressed.emit()
	check(tuner.preview_art_offset == Vector2i(7, -9), "切卡和重新载入后，超框坐标恢复")
	# 外部调整超框后，保存非超框草稿应保留磁盘上的超框坐标。
	persisted.set_art_offset_for_finish(&"overframe", Vector2i(31, 42))
	ResourceSaver.save(persisted, fixture_path)
	select_finish(CardFinishPreview.Finish.FOIL)
	tuner.preview_art_offset = Vector2i(-6, 3)
	tuner.save_button.pressed.emit()
	persisted = ResourceLoader.load(fixture_path, "", ResourceLoader.CACHE_MODE_IGNORE) as CardData
	check(persisted.get_art_offset_for_finish(&"foil") == Vector2i(-6, 3) and persisted.get_art_offset_for_finish(&"overframe") == Vector2i(31, 42), "保存非超框时保留磁盘上独立修改的超框坐标")
	select_finish(CardFinishPreview.Finish.OVERFRAME)
	tuner.preview_art_offset = Vector2i(12, 13)
	tuner.save_all_finishes_button.pressed.emit()
	persisted = ResourceLoader.load(fixture_path, "", ResourceLoader.CACHE_MODE_IGNORE) as CardData
	for key: StringName in CardData.ART_OFFSET_KEYS:
		check(persisted.get_art_offset_for_finish(key) == Vector2i(12, 13), "批量按钮将当前坐标写到两类取景：" + String(key))
	check(not tuner._has_unsaved_changes(source), "批量保存后清除脏标记")
	select_finish(CardFinishPreview.Finish.PLAIN)
	tuner.preview_art_offset = Vector2i(-11, -12)
	tuner.save_button.pressed.emit()
	persisted = ResourceLoader.load(fixture_path, "", ResourceLoader.CACHE_MODE_IGNORE) as CardData
	check(persisted.art_offset == Vector2i(-11, -12) and persisted.get_art_offset_for_finish(&"overframe") == Vector2i(12, 13) and persisted.get_art_offset_for_finish(&"foil") == Vector2i(-11, -12), "统一后仍可调整共用取景并保留超框位置")



func test_main_save_refresh(source: CardData) -> void:
	var display := (load("res://scenes/GameDisplay.tscn") as PackedScene).instantiate() as GameDisplay
	var main = display.get_node("RenderContainer/InternalViewport/DesignCanvas/Main")
	var save_path := OS.get_temp_dir().path_join("project-card-tuner-main-%d.json" % OS.get_process_id())
	main.run_save_path = save_path
	root.add_child(display)
	await process_frame
	await process_frame
	var owned: OwnedCard = main.owned_card_collection.create_card(source)
	main.front_row.add_squad(SquadData.from_owned_card(owned), 0)
	var duplicate: OwnedCard = main.owned_card_collection.create_card(source)
	var second_slot: BoardSlot = main.front_row.add_squad(SquadData.from_owned_card(duplicate), 1)
	var second_card := second_slot.get_primary_card_view()
	var art_origin := second_card.art_texture.position
	var previous_offset := source.art_offset
	main._refresh_preparation_effect_preview()
	display.open_card_art_tuner()
	var embedded: CardArtTuner = display._card_art_tuner
	embedded.card_data = source
	enter_text(embedded.name_input, "主场景新名称")
	embedded.value_spin_box.value = 9
	embedded.preview_art_offset = Vector2i(48, -23)
	embedded.save_button.pressed.emit()
	await process_frame
	var matched := false
	for view: CardView in get_nodes_in_group(&"card_views"):
		if main.is_ancestor_of(view) and view.get_owned_card() == owned:
			matched = matched or view.card_data.display_name == "主场景新名称"
	check(matched, "显示壳保存信号刷新真实主场景卡面")
	check(second_card.card_data != source and second_card.card_data.art_offset == Vector2i(48, -23)
		and second_card.art_texture.position == art_origin + Vector2(source.art_offset - previous_offset),
		"普通卡取景保存后已部署的同名定义副本和实际立绘一起刷新")
	var found := false
	for state: BattleSquadState in main.battle_controller.player_states:
		if state.get_action_source().id == source.id: found = state.get_display_action_value() == 9
	check(found, "准备阶段保存后重算实际数值预览")
	display.close_card_art_tuner()
	check(main.visible, "保存后正常返回已有主场景")
	display.queue_free()
	await process_frame
	await process_frame
	DirAccess.remove_absolute(save_path)
