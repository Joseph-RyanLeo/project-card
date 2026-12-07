extends Node2D

## 跟随卡面播放的像素晶屑和掠光。只读视觉位移，不参与战斗时钟。
const TRAIL_LENGTH := 33.0 # 掠光最长长度
const TRAIL_START := 27.0 # 碎晶从卡面中心向反方向偏移的距离
const TRAIL_COLOR := Color("7ddff5") # 冰青色掠光
const SPARK_COLOR := Color("eefaff") # 晶屑亮边
const SHARD_COLOR := Color("9a9de7") # 紫蓝色碎晶

var _direction: Vector2
var _distance: float
var _progress: float


func play(displacement: Vector2, duration: float) -> void:
	_direction = displacement.normalized()
	_distance = minf(displacement.length(), TRAIL_LENGTH)
	var tween := create_tween()
	tween.tween_method(_advance, 0.0, 1.0, duration)
	tween.tween_callback(queue_free)


func _advance(progress: float) -> void:
	_progress = progress
	queue_redraw()


func _draw() -> void:
	var sideways := _direction.orthogonal()
	var alpha := 1.0 - _progress
	var trail_start := -_direction * (TRAIL_START + _progress * _distance * 0.45)
	for index: int in 3:
		var start := (trail_start + sideways * (index - 1) * 5.0).round()
		var end := (start - _direction * _distance * (1.0 - index * 0.2) * alpha).round()
		draw_line(start, end, Color(TRAIL_COLOR, alpha * 0.8), 2.0)
	for index: int in 5:
		var spread := (index - 2) * (4.0 + 3.0 * _progress)
		var travel := (5.0 + index * 4.0) * (0.6 + _progress)
		var center := (trail_start + sideways * spread - _direction * travel).round()
		var color := SPARK_COLOR if index % 2 == 0 else SHARD_COLOR
		draw_rect(Rect2(center, Vector2(3, 2) if index % 2 == 0 else Vector2(2, 3)), Color(color, alpha))
