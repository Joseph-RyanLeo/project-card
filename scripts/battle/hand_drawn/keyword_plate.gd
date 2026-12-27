extends RefCounted

## 关键词原画的分色版。每条路径首位是色号，坐标对表示直线，C 后三对为三次曲线。
## 只在脚本加载时展开路径，各部件可独立翻面、透视变形或脱落。
const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")

var paths: Array[PackedVector2Array] = []
var slots := PackedInt32Array()


func _init(layers: Array[String]) -> void:
	for layer: String in layers:
		var nums := layer.split(" ", false)
		slots.append(nums[0].to_int())
		var points := PackedVector2Array()
		var j := 1
		while j < nums.size():
			if nums[j] == "C":
				var b := Vector2(float(nums[j+1]), float(nums[j+2]))
				var d := Vector2(float(nums[j+3]), float(nums[j+4]))
				var e := Vector2(float(nums[j+5]), float(nums[j+6]))
				var length := points[-1].distance_to(b) + b.distance_to(d) + d.distance_to(e)
				var steps := clampi(ceili(length * .35), 3, 26)
				points.append_array(Ink.cubic(points[-1], b, d, e, steps).slice(1))
				j += 7
			else:
				points.append(Vector2(float(nums[j]), float(nums[j+1])))
				j += 2
		if points[-1].is_equal_approx(points[0]):
			points.resize(points.size() - 1)
		paths.append(points)


func paint(c: CanvasItem, pose: Transform2D, colors: PackedColorArray) -> void:
	for i: int in paths.size():
		c.draw_colored_polygon(pose * paths[i], colors[slots[i]])


static func at(x: float, y: float, angle := 0.0, sx := 1.0, sy := 1.0) -> Transform2D:
	return Transform2D(angle, Vector2(sx, sy), 0.0, Vector2(x,y))


## 把连续变形的布带、风刃等沿笔势分为底色、亮面与残锋。
static func sweep(c: CanvasItem, path: PackedVector2Array, colors: PackedColorArray,
		width: float, head := 1.0, tail := 0.0, side := 1.0) -> void:
	var span := head - tail
	Ink.stroke(c, path, colors[1], width, tail, head, 0, .51, .63)
	Ink.stroke(c, path, colors[2], width*.59, tail + span*.15, head, side*width*.11, .43)
	Ink.stroke(c, path, colors[3], width*.24, tail + span*.25, head - span*.03, side*width*.19, .58)
	Ink.stroke(c, path, colors[2], width*.12, tail + span*.12, tail + span*.73, -side*width*.52, .32)

