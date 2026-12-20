extends SceneTree

const CoverStyle = preload("res://scripts/ui/rune_reveal_cover_style.gd")
const OwnedCardScript = preload("res://scripts/data/owned_card.gd")
const OwnedCardCollectionScript = preload("res://scripts/data/owned_card_collection.gd")
const SaveService = preload("res://scripts/data/run_save_service.gd")
const RunRewardStateScript = preload("res://scripts/data/run_reward_state.gd")
const SettlementJournalScript = preload("res://scripts/data/run_settlement_journal.gd")

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(value: bool, message: String) -> void:
	if value:
		print("PASS: " + message)
	else:
		failures += 1
		push_error(message)


func _run() -> void:
	for rarity: int in 5:
		var texture := CoverStyle.get_cover_texture(rarity)
		check(
			texture != null
			and texture.get_width() == 23
			and texture.get_height() == 23
			and texture.resource_path.ends_with("rarity_%s.png" % ["i", "ii", "iii", "iv", "v"][rarity]),
			"品级%d使用对应23×23覆盖素材" % (rarity + 1)
		)
	check(CoverStyle.is_cover_pixel(Vector2i(11, 11)), "覆盖圆心属于可刮除实际面积")
	check(not CoverStyle.is_cover_pixel(Vector2i(0, 0)), "PNG透明角落不计入擦除面积")
	check(CoverStyle.get_opaque_pixel_count() == 409 * 16, "四倍检视下409个原画不透明像素展开成6544个可刮像素")
	var owned := OwnedCardScript.new()
	var card_data := load("res://resources/cards/heavy_knight.tres") as CardData
	owned.initialize(card_data, &"cover_save_test", 0)
	var first := [Vector2i(46, 46), Vector2i(0, 0)] as Array[Vector2i]
	var fresh: Array[Vector2i] = []
	check(owned.record_rune_scrape_pixels(0, first, fresh) == 1 and fresh == [Vector2i(46, 46)], "只记录和返回实际擦除的不透明像素")
	check(owned.record_rune_scrape_pixels(0, [Vector2i(46, 46)], fresh) == 0 and fresh.is_empty(), "重复擦同一像素不会重复计数或扬起碎屑")
	var mask := CoverStyle.create_mask_image(owned.get_rune_scrape_mask_bytes(0))
	check(mask.get_pixel(46, 46).r > 0.5 and mask.get_pixel(0, 0).r < 0.5, "着色器遮罩只透明化真实擦除像素")
	check(mask.get_size() == Vector2i(92, 92) and mask.get_pixel(45, 46).r == 0.0, "同一原画像素内的相邻检视像素各自独立")
	var legacy := PackedByteArray()
	legacy.resize(67)
	legacy[33] = 1 # 旧 23×23 位图的第 264 位，原图圆心 (11, 11)
	owned.rune_scrape_masks[1] = Marshalls.raw_to_base64(legacy)
	check(OwnedCardScript.is_rune_scrape_mask_valid(owned.rune_scrape_masks[1]) and owned.get_rune_scraped_pixel_count(1) == 16, "旧档刮痕面积等比展开")
	check(owned.has_rune_scraped_pixel(1, Vector2i(44, 44)) and owned.has_rune_scraped_pixel(1, Vector2i(47, 47)) and not owned.has_rune_scraped_pixel(1, Vector2i(48, 47)), "旧档圆心刮痕位置不漂移")
	check(owned.record_rune_scrape_pixels(1, [Vector2i(48, 47)]) == 1 and owned.get_rune_scraped_pixel_count(1) == 17, "旧档继续按单个检视像素刮擦")
	legacy[0] = 1
	check(not OwnedCardScript.is_rune_scrape_mask_valid(Marshalls.raw_to_base64(legacy)), "仍拒绝旧档透明角落的越界擦痕")
	var threshold := 5236 # 6544 个有效像素的 80% 向上取整
	check(not CoverStyle.is_complete(4581), "原先的70%不再提前揭晓")
	check(CoverStyle.is_complete(threshold), "恰好达到80%检视覆盖像素即可通过揭晓阈值")
	check(not CoverStyle.is_complete(threshold - 1), "低于80%一个像素时不能揭晓")
	owned.rune_revealed[0] = true
	var snapshot := owned.capture_state()
	var restored := OwnedCardScript.new()
	check(restored.restore_state(snapshot), "实例快照接受有效擦除位图")
	check(
		restored.get_rune_scraped_pixel_count(0) == 1
		and restored.rune_revealed[0]
		and restored.resolved_runes == owned.resolved_runes,
		"快照保留擦除进度、揭晓状态和底层固定符文"
	)
	var encoded := SaveService.new()._encode_collection_state({"next_instance_sequence": 2, "cards": [snapshot]})
	var old_card: Dictionary = (encoded.get("cards", []) as Array)[0]
	old_card.erase("rune_scrape_masks")
	var old_decoded := SaveService.new()._decode_collection_state(
		{"next_instance_sequence": 2, "cards": [old_card]},
		{String(card_data.id): card_data},
		true,
		false,
		SaveService.SCHEMA_VERSION,
		true
	)
	var old_state: Dictionary = old_decoded.get("state", {})
	var migrated_card := OwnedCardScript.new()
	var migrated_card_state: Dictionary = (old_state.get("cards", []) as Array)[0] if not old_state.is_empty() else {}
	var migrated_card_restored := not migrated_card_state.is_empty() and migrated_card.restore_state(migrated_card_state)
	check(
		bool(old_decoded.get("success", false))
		and migrated_card_restored
		and migrated_card.rune_revealed == [true, false, false]
		and migrated_card.get_rune_scraped_pixel_count(0) == 0
		and migrated_card.resolved_runes == owned.resolved_runes,
		"旧版存档只清除免费擦痕：保留已经揭晓的槽和底层符文"
	)
	if migrated_card != null:
		migrated_card.record_rune_scrape_pixels(0, [Vector2i(46, 46)])
		migrated_card.rune_revealed[0] = true
		old_state["cards"] = [migrated_card.capture_state()]
		var checkpoint := SaveService.new().create_checkpoint(
			old_state,
			{},
			0,
			&"",
			1,
			RunRewardStateScript.new(),
			SettlementJournalScript.new(),
			0
		)
		var current_collection := OwnedCardCollectionScript.new()
		var current_reward_state := RunRewardStateScript.new()
		var current_journal := SettlementJournalScript.new()
		var current_decoded := SaveService.new().restore_checkpoint(
			checkpoint,
			current_collection,
			current_reward_state,
			current_journal,
			{String(card_data.id): card_data},
			true
		)
		var current_card: OwnedCard = current_collection.get_by_instance_id(&"cover_save_test")
		check(
			int(checkpoint.get("rune_scrape_migration_version", 0)) == SaveService.RUNE_SCRAPE_MIGRATION_VERSION
			and bool(current_decoded.get("success", false))
			and current_card != null
			and current_card.rune_revealed[0]
			and current_card.get_rune_scraped_pixel_count(0) == 1
			and current_card.resolved_runes == migrated_card.resolved_runes,
			"迁移后的新揭晓与擦痕在再次存档读取时完整保留"
		)
	print("Rune cover save failures: ", failures)
	quit(1 if failures else 0)
