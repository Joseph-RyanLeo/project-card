extends "res://scripts/ui/table_piece.gd"

## 外沿随箱体一起滑动，保留原木箱、操作开关和垫子间距。
func _mount() -> void:
	super._mount()
	var rim := preload("res://scripts/ui/table_relief.gd").new()
	_model.add_child(rim)
	rim.position.y = surface
	rim.bind(_world.get_node("WoodWorld"), "Case")
