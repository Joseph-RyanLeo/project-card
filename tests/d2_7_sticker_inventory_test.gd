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


func item(id: String, element := false) -> Dictionary:
	return {"instance_id": id, "emblem_id": "光贴纸" if element else "火把", "element_sticker": element}


func bounds(state: Dictionary) -> Rect2:
	var saved: Array = state.paper_position
	return Rect2(Vector2(float(saved[0]), float(saved[1])), Inventory.item_size(state))


func _run() -> void:
	check(Inventory.item_size(item("ordinary")) == Vector2(14, 14) and Inventory.item_size(item("element", true)) == Vector2(31, 31), "普通纹章和元素贴纸保留14与31逻辑像素")
	var bag := Inventory.new()
	var incoming: Array = []
	for index: int in 160: incoming.append(item("unlimited_%03d" % index, index % 3 == 0))
	check(bag.receive(incoming) and bag.get_items().size() == 160, "无格子纸面一次接收160枚混合贴纸，无容量限制")
	check(bag.can_add(item("one_more")) and bag.add(item("one_more", true)) and bag.get_items().size() == 161, "纸面重叠后仍然允许继续获得元素贴纸")
	check(bag.get_items().all(func(state: Dictionary): return Inventory.PAPER_AREA.encloses(bounds(state)) and not bounds(state).intersects(Inventory.SCRAPER_AREA)), "全部新实例留在纸面内并避开刮刀与数字")
	check(bag.get_items().all(func(state: Dictionary): return state.has("paper_position") and not state.has("grid_x") and not state.has("grid_y") and not state.has("storage")), "库存仅保存绝对纸面位置，不再输出格位或临时区")
	var positioned := Inventory.new()
	var first := item("first")
	first["paper_position"] = [32.5, 71.25]
	first["saved_progress"] = {"turns": 3}
	var second := item("second", true)
	second["paper_position"] = [32.5, 71.25]
	check(positioned.receive([first, second]), "普通贴纸与元素贴纸可以精确重叠")
	check(positioned.get_items()[0].instance_id == "first" and positioned.get_items()[1].instance_id == "second", "数组顺序保留从底到顶的叠放关系")
	check(positioned.can_move(&"first", Vector2(45.5, 80.25)) and positioned.move(&"first", Vector2(45.5, 80.25)), "自由移动接受纸上任意位置，不吸附格位")
	check(positioned.get_item(&"first").paper_position == [45.5, 80.25] and positioned.get_items().back().instance_id == "first", "移动保存精确坐标并把所选实例放到最上层")
	check(positioned.get_item(&"first").saved_progress.turns == 3 and positioned.get_item(&"second").paper_position == [32.5, 71.25], "移动保留身份与成长，不挤动其他贴纸")
	check(positioned.move(&"first", Vector2(-999, 999)) and positioned.get_item(&"first").paper_position == [9.0, 124.0], "普通贴纸拖出纸面后按自身大小夹回左下边缘")
	check(positioned.move(&"second", Vector2(-999, 999)) and positioned.get_item(&"second").paper_position == [9.0, 107.0], "元素贴纸按31像素大小完整留在纸面")
	check(positioned.move(&"first", Vector2(172, 10)) and positioned.get_item(&"first").paper_position == [129.0, 10.0], "指向刮刀上侧时选择最近的左侧合法位置")
	check(positioned.move(&"first", Vector2(160, 60)) and positioned.get_item(&"first").paper_position == [160.0, 66.0], "指向刮刀下缘时选择最近的下方合法位置")
	var before := positioned.get_items()
	check(not positioned.can_move(&"missing", Vector2.ZERO) and not positioned.move(&"missing", Vector2.ZERO), "不存在的实例不能移动或创建替身")
	check(not positioned.can_move(&"first", Vector2(NAN, 10)) and not positioned.move(&"first", Vector2(INF, 10)) and positioned.get_items() == before, "非有限移动坐标被拒绝且库存及层级不变")
	var mirror := Inventory.new()
	var decoded: Array = JSON.parse_string(JSON.stringify(before))
	check(mirror.restore(decoded) and mirror.get_items() == decoded, "JSON保存恢复完整保留位置、层级、身份和累计状态")
	var mirrored := mirror.get_items()
	var snapshot := mirror.get_items()
	snapshot.back().paper_position[0] = -999
	check(mirror.get_items() == mirrored, "读取库存提供独立快照，不允许外部绕过合法位置校验")
	var wound := {"kind": "wound", "instance_id": "wound_one", "wound_id": "中毒Ⅱ", "level": 2, "paper_position": [21, 31]}
	check(mirror.add(wound) and mirror.get_item(&"wound_one").level == 2 and Inventory.item_size(wound) == Vector2(14, 14), "伤势与纹章共用无限纸面，保留等级及独立实例")
	check(mirror.remove(&"wound_one").wound_id == "中毒Ⅱ" and mirror.get_item(&"wound_one").is_empty(), "消耗或移出只删除指定实例")
	check(not mirror.has_method("is_dropped") and not mirror.has_method("free_cell_count") and not mirror.has_method("discard_dropped"), "旧格位容量与临时丢弃机制已移除")
	print("Paper inventory checks: %d, failures: %d" % [checks, failures])
	quit(1 if failures else 0)
