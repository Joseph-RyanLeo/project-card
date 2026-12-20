class_name CelestialDragPreview
extends Control

## 点击携带和原生拖动共用逻辑尺寸与抓取位置，贴图分辨率不参与输入计算。
var visual: TextureRect
var lifted_grab: Vector2


func configure(data: Dictionary) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = CardDragPreview.DRAG_PREVIEW_Z_INDEX
	visual = CelestialIndicatorStyle.create_token(data["texture"], data["display_size"], true)
	visual.scale = data["scale"]
	visual.position = -(data["grab"] as Vector2) * visual.scale
	lifted_grab = data["lifted_grab"]
	add_child(visual)


func continue_pickup() -> void:
	create_tween().tween_property(visual, "position", -lifted_grab * visual.scale, EquipmentIndicator.HOVER_LIFT_DURATION).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func get_visual_center() -> Vector2:
	return visual.get_global_transform_with_canvas() * (visual.size * 0.5)
