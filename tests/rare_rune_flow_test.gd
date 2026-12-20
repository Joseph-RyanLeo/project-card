extends SceneTree

const Style = preload("res://scripts/ui/rare_rune_style.gd")
const SaveService = preload("res://scripts/data/run_save_service.gd")
const SLOT := preload("res://scenes/ui/BoardSlot.tscn")
const DEFINITION := preload("res://resources/cards/heavy_knight.tres")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _icon(card: CardView, index: int) -> TextureRect:
	return card.rune_row.get_child(index).get_child(0) as TextureRect


func _run() -> void:
	var sheet := Style.SHEET.get_image()
	var regions := {}
	for row in Style.NAMES.size():
		for column in 5:
			var tile := Style.texture(row, column)
			var region := Rect2i(tile.region)
			var image := sheet.get_region(region)
			var rim := image.get_pixel(11, 0)
			_check(rim.a == 1.0 and rim.v > 0.65, "二级揭晓用的顶边取色点是元素亮纹")
			_check(not regions.has(region) and image.get_used_rect() == Rect2i(0, 0, 23, 23), "图案错位或重复 %s %d" % [Style.NAMES[row], column])
			regions[region] = true
			for y in 23:
				for x in 23:
					_check((image.get_pixel(x, y).a > 0.5) == OwnedCard.is_rune_cover_pixel(Vector2i(x,y)), "符文轮廓与刮层不一致")
	_check(regions.size() == 80, "十六种图案各有五种元素")
	var owned := OwnedCard.new()
	owned.initialize(DEFINITION, &"rare_flow", 1)
	owned.rune_revealed.assign([true, true, true])
	owned.resolved_runes.assign([CardData.ElementType.WATER, CardData.ElementType.WATER, CardData.ElementType.FIRE])
	# 测试样本分别驱动两档材质。
	owned.rare_runes.assign([{"name":"宝剑", "level":2}, {"name":"王冠", "level":3}, {"name":"密令", "level":3}])
	_check_save(owned)
	CardView.reset_active_rune_flow()
	var slot := SLOT.instantiate() as BoardSlot
	root.add_child(slot)
	slot.set_squad_data(SquadData.from_owned_card(owned))
	var card := slot.card_view
	_check(card.get_highlighted_rune_indices() == [0, 1], "水水火仅双鸣的两枚水符文成牌")
	var second := _icon(card, 0).material as ShaderMaterial
	var third := _icon(card, 1).material as ShaderMaterial
	_check(second.shader == Style.FLOW and not second.get_shader_parameter("holographic"), "II 级使用普通流光")
	_check(third.shader == Style.FLOW and third.get_shader_parameter("holographic"), "III 级使用镭射流光")
	_check(_icon(card, 2).material == null, "未参与槽位静止")
	_check(_icon(card, 1).texture.region == Rect2(65, 64, 23, 23), "王冠水列")
	_check("王冠" in card.get_inspection_help(card.rune_area_position + Vector2(35, 10)).text, "检视显示稀有图案")
	card.set_battle_rune_element_overrides({1: CardData.ElementType.WOOD})
	_check(_icon(card, 1).texture.region == Rect2(124, 64, 23, 23), "临时元素切列，保留图案")
	card.clear_battle_rune_element_overrides()
	card.set_battle_masked_runes([1])
	_check(not _icon(card, 1).visible and not card.is_rune_scheduled_for_active_animation(1), "战斗遮蔽关闭流光")
	card.clear_battle_masked_runes()
	owned.set_rune_sticker(1, {"emblem_id":"火贴纸", "element":0})
	card.set_owned_card(owned)
	_check(_icon(card, 1).texture.get_size() == Vector2(27, 27) and _icon(card, 1).material == null, "贴纸覆盖稀有图案")
	owned.set_rune_sticker(1, {})
	owned.rune_revealed[1] = false
	card.set_owned_card(owned)
	_check(_icon(card, 1).material.shader != Style.FLOW and _icon(card, 1).tooltip_text.is_empty(), "未刮状态不播放也不泄露图案名")
	owned.rune_revealed[1] = true
	owned.art_finish = CardAppearance.Art.OVERFRAME
	card.set_owned_card(owned)
	card.set_rune_pattern_highlights([0, 1], true)
	_check(_icon(card, 1).material.shader == Style.FLOW and is_equal_approx(_icon(card, 1).modulate.a, CardView.PREVIEW_ACTIVE_RUNE_ALPHA), "超框预览保留图案并减淡")
	card.set_rune_pattern_highlights([])
	_check(_icon(card, 1).material == null and _icon(card, 1).texture.atlas == Style.SHEET, "取消预览恢复稀有原图")
	await process_frame
	await process_frame
	card.set_rune_pattern_highlights([0, 1])
	_check(card.is_rune_waiting_for_next_flow(1) and not card.is_rune_using_active_animation(1), "中途成牌等待下一轮")
	CardView._active_rune_flow_cached_elapsed_seconds += CardView.ACTIVE_RUNE_CYCLE_SECONDS
	card._update_active_rune_frames()
	_check(card.is_rune_using_active_animation(1) and _icon(card, 1).material.get_shader_parameter("phase") >= 0.0, "进入下一轮后同步点亮")
	slot.free()
	CardView.reset_active_rune_flow()
	print("Rare rune flow: %d failures" % failures)
	quit(failures)


func _check_save(owned: OwnedCard) -> void:
	var service := SaveService.new()
	var encoded: Dictionary = JSON.parse_string(JSON.stringify(service._encode_collection_state({"cards":[owned.capture_state()]})))
	var registry := {String(DEFINITION.id):DEFINITION}
	var decoded := service._decode_collection_state(encoded, registry)
	var copy := OwnedCard.new()
	_check(decoded.success and copy.restore_state(decoded.state.cards[0]) and copy.rare_runes == owned.rare_runes, "存档往返保留稀有符文")
	encoded.cards[0].rare_runes[0].level = 2.1
	_check(not service._decode_collection_state(encoded, registry).success, "拒绝非整数等级")
	encoded.cards[0].rare_runes[0].level = 2
	encoded.cards[0].rare_runes[0].name = "未知"
	_check(not service._decode_collection_state(encoded, registry).success, "拒绝未知图案")
	encoded.cards[0].erase("rare_runes")
	decoded = service._decode_collection_state(encoded, registry)
	_check(decoded.success and copy.restore_state(decoded.state.cards[0]) and copy.rare_runes.is_empty(), "旧档仍按普通符文显示")
