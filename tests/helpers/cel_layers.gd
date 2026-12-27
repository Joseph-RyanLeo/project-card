extends RefCounted

## 对比同一姿势的底色、网点、带方粒三次绘制。只统计没有被实体遮住的完整方粒。
static func measure(frames: Array[Image], edge: int) -> Dictionary:
	var outline := 0
	var shade := 0
	var squares := {}
	for x: int in frames[0].get_size().x:
		for y: int in frames[0].get_size().y:
			var plain := frames[0].get_pixel(x, y)
			var shaded := frames[1].get_pixel(x, y)
			if plain.a != shaded.a: outline += 1
			if plain != shaded: shade += 1
			if shaded.a == 0 and frames[2].get_pixel(x, y).a > .95:
				var cell := Vector2i(x, y) / edge
				squares[cell] = squares.get(cell, 0) + 1
	return {"outline": outline, "shade": shade, "squares": squares.values().count(edge * edge)}
