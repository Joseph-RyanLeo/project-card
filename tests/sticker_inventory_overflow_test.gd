extends SceneTree

const Inventory = preload("res://scripts/data/emblem_sticker_inventory.gd")
var checks := 0
var failures := 0


func _initialize() -> void: _run.call_deferred()


func check(ok: bool, message: String) -> void:
	checks += 1
	if ok: print("PASS: ", message)
	else:
		failures += 1
		push_error(message)


func item(id: String, position: Variant = null) -> Dictionary:
	var state := {"instance_id": id, "emblem_id": "火把"}
	if position != null: state["paper_position"] = position
	return state


func bounds(state: Dictionary) -> Rect2:
	var point: Array = state.paper_position
	return Rect2(Vector2(float(point[0]), float(point[1])), Inventory.item_size(state))


func _run() -> void:
	var legacy: Array = []
	for row: int in 7:
		for column: int in 4:
			legacy.append({"instance_id": "old_%d_%d" % [column, row], "emblem_id": "火把", "grid_x": column, "grid_y": row, "grid_span": 1})
	legacy.append({"instance_id": "old_drop", "emblem_id": "光贴纸", "element_sticker": true, "storage": "drop", "drop_position": [7.5, 4.25], "source": "pack"})
	legacy.append({"instance_id": "old_drop_no_position", "emblem_id": "火把", "storage": "drop"})
	var migrated := Inventory.new()
	check(migrated.restore(legacy) and migrated.get_items().size() == 30, "完整迁移28枚格内贴纸及全部旧临时贴纸，不丢弃溢出实例")
	check(migrated.get_item(&"old_0_0").paper_position == [114.0, 16.0] and migrated.get_item(&"old_3_6").paper_position == [165.0, 118.0], "旧格位按原稿首格与17像素格距还原到绝对纸面位置")
	check(migrated.get_item(&"old_drop").paper_position == [17.5, 102.25] and migrated.get_item(&"old_drop_no_position").paper_position == [10.0, 98.0], "旧临时贴纸按原临时区域原点迁移，缺省偏移沿用零")
	check(migrated.get_items().all(func(state: Dictionary): return not state.has("grid_x") and not state.has("grid_y") and not state.has("grid_span") and not state.has("storage") and not state.has("drop_position")), "迁移完成后清除所有旧格位及临时掉落字段")
	check(migrated.get_items().all(func(state: Dictionary): return Inventory.PAPER_AREA.encloses(bounds(state)) and not bounds(state).intersects(Inventory.SCRAPER_AREA)), "旧格位碰到刮刀时自动夹取到合法纸面，不改身份或来源")
	check(migrated.get_item(&"old_drop").source == "pack" and migrated.get_items()[28].instance_id == "old_drop", "迁移保留获得来源与原数组叠放顺序")
	var before := migrated.get_items()
	check(not migrated.receive([item("new_valid"), item("old_0_0")]) and migrated.get_items() == before, "批量接收遇到已有重复身份时整批回滚")
	check(not migrated.receive([item("new_valid"), item("new_valid")]) and migrated.get_items() == before, "同一批重复实例被拒绝，不提前提交第一枚")
	check(not migrated.receive([item("new_valid"), "invalid"]) and migrated.get_items() == before, "非字典条目使整批失败并保留原库存")
	var invalid_states: Array = [item(""), {"instance_id": "missing_definition"}, {"instance_id": "bad_kind", "emblem_id": "火把", "kind": "invalid"}, item("bad_shape", [1]), item("bad_type", ["10", 20]), item("nan", [NAN, 10]), item("inf", [10, INF]), {"instance_id": "partial_grid", "emblem_id": "火把", "grid_x": 1}, {"instance_id": "invalid_grid", "emblem_id": "火把", "grid_x": 4, "grid_y": 0}, {"instance_id": "invalid_drop", "emblem_id": "火把", "storage": "drop", "drop_position": [NAN, 0]}]
	var all_rejected := true
	for state: Dictionary in invalid_states:
		all_rejected = not migrated.add(state) and all_rejected
	check(all_rejected and migrated.get_items() == before, "保留身份、种类、坐标结构、有限数值和旧格位有效性校验")
	check(not migrated.restore([item("restored_valid"), item("bad", [INF, 0])]) and migrated.get_items() == before, "坏存档恢复保持原库存，避免半批替换")
	var plain: Array = []
	for index: int in 60: plain.append(item("unpositioned_%02d" % index))
	check(migrated.restore(plain) and migrated.get_items().size() == 60, "旧版没有位置且超出28枚的库存全部迁移到无限纸面")
	var mirror := Inventory.new()
	var encoded := JSON.stringify(migrated.get_items())
	check(mirror.restore(JSON.parse_string(encoded)) and JSON.stringify(mirror.get_items()) == encoded, "迁移后的新格式可以稳定往返保存")
	var spaced := Inventory.new()
	var fresh: Array = []
	for index: int in 12: fresh.append(item("spaced_%02d" % index))
	check(spaced.receive(fresh), "新获得贴纸使用自动分散放置")
	var no_overlap := true
	var spread := Rect2()
	var states := spaced.get_items()
	for i: int in states.size():
		spread = bounds(states[i]) if i == 0 else spread.merge(bounds(states[i]))
		for j: int in i:
			if bounds(states[i]).intersects(bounds(states[j])): no_overlap = false
	check(no_overlap and spread.size.x > 140 and spread.size.y > 100, "纸面尚空时新贴纸优先不重叠并分散到整张纸")
	check(spaced.move(&"spaced_00", Vector2(50, 80)) and spaced.move(&"spaced_01", Vector2(50, 80)), "玩家可以把自动分散贴纸自由叠到同一位置")
	var old_score: Array = [{"instance_id": "score_old_drop", "emblem_id": "宝石", "storage": "drop"}, {"instance_id": "score_normal", "emblem_id": "宝石", "paper_position": [10, 70]}]
	var cards: Array[OwnedCard] = []
	var score := RunScoreService.calculate(cards, {}, old_score, 0, "abandoned", 3, [], 0)
	check(score.toolbox.size() == 2 and score.base == 2 * RunScoreService.sticker_score(old_score[0]), "旧临时贴纸与纸面贴纸全部计入库存积分，不再有丢弃区例外")
	print("Paper migration checks: %d, failures: %d" % [checks, failures])
	quit(1 if failures else 0)
