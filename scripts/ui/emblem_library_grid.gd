extends Control

## 在纸面的本地坐标里投放，点击携带与长按拖动都由同一个库存提交。
var inventory_view: Control


func layout_entries(entries: Array[Variant]) -> void:
	size = inventory_view.get_board_size()
	custom_minimum_size = size
	for entry: Control in entries:
		var state: Dictionary = entry.definition.returned_state
		var point: Array = state.paper_position
		entry.position = Vector2(point[0], point[1])
		entry.size = EmblemStickerInventory.item_size(state)
		entry.custom_minimum_size = entry.size
		entry.update_layout_visuals()


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if not data is Dictionary or data.get("kind") != &"emblem_library": return false
	var id := StringName(String(data.get("definition", {}).get("returned_state", {}).get("instance_id", "")))
	return inventory_view.preview_sticker_move_global(id, get_global_transform_with_canvas() * at_position, data)


func _drop_data(at_position: Vector2, data: Variant) -> void:
	if not _can_drop_data(at_position, data): return
	var id := StringName(String(data.definition.returned_state.instance_id))
	inventory_view.try_move_sticker_global(id, get_global_transform_with_canvas() * at_position, data)
