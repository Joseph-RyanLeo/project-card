class_name EmblemStickerInventory
extends RefCounted

## 纸面坐标与叠放顺序随真实实例保存；容量无限，贴纸可以相互重叠。

const PAPER_AREA := Rect2(9, 10, 177, 128) # 195×148原稿内允许放置贴纸的纸面
const SCRAPER_AREA := Rect2(143, 0, 52, 66) # 右上角刮刀与数量的独立保留区域
const SMALL_ITEM_SIZE := Vector2(14, 14) # 纹章、伤势沿用原生逻辑像素
const ELEMENT_ITEM_SIZE := Vector2(31, 31) # 元素贴纸沿用原来的可见尺寸
const PLACEMENT_SAMPLES := 64 # 新入库时比较分散候选点，优先不重叠再选空旷位置

var _items: Array[Dictionary] = []


func get_items() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item: Dictionary in _items:
		result.append(item.duplicate(true))
	return result


func get_item(instance_id: StringName) -> Dictionary:
	for item: Dictionary in _items:
		if StringName(String(item.get("instance_id", ""))) == instance_id:
			return item.duplicate(true)
	return {}


func can_add(state: Dictionary) -> bool:
	return _is_valid_identity(state) and not _contains_instance(state.get("instance_id", "")) and _saved_position(state) != null


func add(state: Dictionary) -> bool:
	if not can_add(state): return false
	var candidate := state.duplicate(true)
	var point: Variant = _saved_position(candidate)
	# 没有保存位置的新实例从整张纸上选空位；纸满后继续接收并允许叠放。
	if point is bool: point = _find_position(item_size(candidate))
	for key: String in ["grid_x", "grid_y", "grid_span", "storage", "drop_position"]:
		candidate.erase(key)
	candidate["paper_position"] = [point.x, point.y]
	_items.append(candidate)
	return true


func restore(states: Array) -> bool:
	var restored := EmblemStickerInventory.new()
	for value: Variant in states:
		if not value is Dictionary or not restored.add(value as Dictionary): return false
	_items = restored._items
	return true


func receive(states: Array) -> bool:
	# 在副本完成整批校验与放置，失败时真实库存及叠放顺序都不变。
	var trial := EmblemStickerInventory.new()
	trial._items = get_items()
	for value: Variant in states:
		if not value is Dictionary or not trial.add(value as Dictionary): return false
	_items = trial._items
	return true


func remove(instance_id: StringName) -> Dictionary:
	for index: int in _items.size():
		if StringName(String(_items[index].get("instance_id", ""))) == instance_id:
			return _items.pop_at(index)
	return {}


func move(instance_id: StringName, point: Vector2) -> bool:
	if not can_move(instance_id, point): return false
	var item := remove(instance_id)
	var target := clamp_position(point, item_size(item))
	item["paper_position"] = [target.x, target.y]
	# 数组末项绘制在最上层；移动不改变实例身份、等级或累计成长。
	_items.append(item)
	return true


func can_move(instance_id: StringName, point: Vector2) -> bool:
	return point.is_finite() and _contains_instance(instance_id)


static func item_size(state: Dictionary) -> Vector2:
	return ELEMENT_ITEM_SIZE if bool(state.get("element_sticker", false)) else SMALL_ITEM_SIZE


static func clamp_position(point: Vector2, sticker_size: Vector2) -> Vector2:
	var target := point.clamp(PAPER_AREA.position, PAPER_AREA.end - sticker_size)
	if not Rect2(target, sticker_size).intersects(SCRAPER_AREA): return target
	# 右上角占满纸边，只需比较刮刀左侧与下方两个最近合法位置。
	var left := Vector2(SCRAPER_AREA.position.x - sticker_size.x, target.y)
	var below := Vector2(target.x, SCRAPER_AREA.end.y)
	return left if target.distance_squared_to(left) <= target.distance_squared_to(below) else below


func fuse_onto_card(source_id: StringName, owned: OwnedCard, slot_index: int, target_id: StringName) -> Dictionary:
	if owned == null or not owned.is_valid() or slot_index < 0 or slot_index >= owned.emblem_slots.size():
		return {}
	var source := get_item(source_id)
	var target := owned.emblem_slots[slot_index]
	if source_id == target_id or StringName(String(target.get("instance_id", ""))) != target_id or not is_fusion_material(source) or not is_fusion_material(target):
		return {}
	var recipe := EmblemFusionRecipes.resolve(StringName(String(source.emblem_id)), StringName(String(target.emblem_id)))
	if recipe.is_empty():
		return {}
	# 结果是全新附着实例，只占原卡槽，不继承纸面位置或累计成长。
	var result := {
		"instance_id": StringName("fusion_%s_%d" % [String(target_id), Time.get_ticks_usec()]),
		"emblem_id": recipe.result, "kind": "emblem", "element_sticker": false,
		"temporary": false, "source": "emblem_fusion",
	}
	# 两步都已完成身份和边界校验，且不等待帧／不触发信号，提交期间无其他输入介入。
	if not owned.set_emblem_slot(slot_index, result):
		return {}
	remove(source_id)
	return result.duplicate(true)


static func is_fusion_material(state: Dictionary) -> bool:
	return not state.is_empty() and String(state.get("kind", "emblem")) == "emblem" and not bool(state.get("element_sticker", false)) and not String(state.get("emblem_id", "")).is_empty()


func _contains_instance(raw_id: Variant) -> bool:
	var instance_id := String(raw_id)
	for item: Dictionary in _items:
		if String(item.get("instance_id", "")) == instance_id: return true
	return false


func _is_valid_identity(state: Dictionary) -> bool:
	var raw_kind: Variant = state.get("kind", "emblem")
	var raw_instance: Variant = state.get("instance_id", "")
	if not (raw_kind is String or raw_kind is StringName) or not (raw_instance is String or raw_instance is StringName): return false
	var kind := String(raw_kind)
	var raw_id: Variant = state.get("wound_id", "") if kind == "wound" else state.get("emblem_id", "")
	if not (raw_id is String or raw_id is StringName): return false
	return not String(raw_instance).strip_edges().is_empty() and not String(raw_id).strip_edges().is_empty() and kind in ["emblem", "wound"]


func _saved_position(state: Dictionary) -> Variant:
	# Vector2表示已有位置，true表示需要自动放置，null表示旧档或坐标无效。
	var sticker_size := item_size(state)
	if state.has("paper_position"):
		var point: Variant = _decode_point(state.paper_position)
		return null if point == null else clamp_position(point, sticker_size)
	# 迁移只读取旧字段；成功入库后只留下新的绝对纸面坐标。
	if state.get("storage", "grid") == "drop" or state.has("drop_position"):
		var point: Variant = _decode_point(state.get("drop_position", [0.0, 0.0]))
		return null if point == null else clamp_position(Vector2(10, 98) + point, sticker_size)
	if state.has("grid_x") or state.has("grid_y"):
		if not state.has("grid_x") or not state.has("grid_y"): return null
		var cell: Variant = _decode_point([state.grid_x, state.grid_y])
		var span := 2 if bool(state.get("element_sticker", false)) else 1
		if cell == null or cell != cell.round() or cell.x < 0 or cell.y < 0 or cell.x + span > 4 or cell.y + span > 7: return null
		return clamp_position(Vector2(114, 16) + cell * 17.0, sticker_size)
	return true


static func _decode_point(value: Variant) -> Variant:
	if not value is Array or value.size() != 2: return null
	for component: Variant in value:
		if not (component is float or component is int) or not is_finite(float(component)): return null
	return Vector2(float(value[0]), float(value[1]))


func _find_position(sticker_size: Vector2) -> Vector2:
	var available := PAPER_AREA.size - sticker_size
	var candidates: Array[Vector2] = [PAPER_AREA.position + available * 0.5, PAPER_AREA.position, PAPER_AREA.position + available, PAPER_AREA.position + Vector2(available.x, 0), PAPER_AREA.position + Vector2(0, available.y)]
	for index: int in PLACEMENT_SAMPLES:
		# 两个无共同周期的步幅在整张纸上分散取样，不产生可见格位或移动吸附。
		var seed_index := float(index + _items.size() * 7 + 1)
		candidates.append(PAPER_AREA.position + available * Vector2(fposmod(seed_index * 0.61803398875, 1.0), fposmod(seed_index * 0.41421356237, 1.0)))
	var best := clamp_position(candidates[0], sticker_size)
	var best_overlap := INF
	var best_distance := -INF
	for candidate: Vector2 in candidates:
		var point := clamp_position(candidate.round(), sticker_size)
		var bounds := Rect2(point, sticker_size)
		var overlap := 0.0
		var distance := INF
		for item: Dictionary in _items:
			var saved: Array = item.paper_position
			var other := Rect2(Vector2(float(saved[0]), float(saved[1])), item_size(item))
			if bounds.intersects(other): overlap += bounds.intersection(other).get_area()
			distance = minf(distance, bounds.get_center().distance_squared_to(other.get_center()))
		if overlap < best_overlap or (is_equal_approx(overlap, best_overlap) and distance > best_distance):
			best = point
			best_overlap = overlap
			best_distance = distance
	return best
