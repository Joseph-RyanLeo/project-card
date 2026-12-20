extends RefCounted

## 在调用者的 _draw 中按弧长重建这一帧。所有笔触都落到本地整数像素格。
## 没有逐帧历史，暂停、倒拖或跳帧不改变同一进度的画面。
const Art := preload("res://scripts/battle/pixel_action_art.gd")
const SETS := {
	&"melee_attack": [Art.CRESCENT, Art.TALON, Art.HAMMER],
	&"ranged_attack": [Art.ARROW, Art.GLAIVE, Art.SHELL],
	&"defense_action": [Art.AEGIS, Art.HONEY, Art.MAIL],
	&"heal_action": [Art.HEART, Art.WINGS, Art.ELIXIR],
	&"magic_attack": [Art.PRISM, Art.STORM, Art.EYE],
}
const END_PROGRESS := 1.40 # 命中后只收回尾迹，到此完全消失
const MAX_TRAIL := 136.0 # 最长保留一张卡的高度，多人同时行动也能看清目标


# 十五张原画不随飞行改变。固定朝向存每行同色的连续区间，转动的兵器存带透明留边的索引图。
# 按原画名称缓存，不把角度、颜色或实例号当作键，连发也只保留十五份。
class Stamp:
	var size: Vector2
	var corner: Vector2
	var runs: Array[Rect2] = []
	var palette := PackedByteArray()
	var pixels := PackedByteArray()
	var stride: int
	var start: int

	func _init(art: Dictionary) -> void:
		var rows: Array = art.pixels
		var width: int = rows[0].length()
		size = Vector2(width, rows.size())
		corner = art.pivot + Vector2(0.5, 0.5)
		# 旋转包围盒的最长对角线不超过两倍图稿对角线。每侧留一个对角线，
		# 逆向查色时越出原画的采样直接读到透明点，省去逐像素四个边界判断。
		var margin := ceili(size.length()) + 2
		stride = width + 2 * margin
		start = margin * stride + margin
		pixels.resize(stride * (rows.size() + 2 * margin))
		pixels.fill(0)
		for y in rows.size():
			var row := (rows[y] as String).to_ascii_buffer()
			var run := 0
			var previous := 0
			for x in width + 1:
				var code := row[x] if x < width else 0
				if x < width: pixels[start + y * stride + x] = code
				if previous != code:
					if previous >= 48:
						runs.append(Rect2(Vector2(run, y) - art.pivot, Vector2(x - run, 1)))
						palette.append(previous - 48)
					run = x
					previous = code


static var _stamps: Dictionary[String, Stamp] = {}


static func names_for(kind: StringName) -> PackedStringArray:
	var names := PackedStringArray()
	for art: Dictionary in SETS.get(kind, []):
		names.append(art.name)
	return names


static func draw_path(
	target: CanvasItem, kind: StringName, variant_index: int,
	points: PackedVector2Array, progress: float, tint: Color = Color.WHITE, total_length := -1.0
) -> void:
	if not is_instance_valid(target) or points.size() < 2 or progress < 0.0 or progress >= END_PROGRESS:
		return
	if not SETS.has(kind) or variant_index < 0 or variant_index >= SETS[kind].size():
		return
	var art: Dictionary = SETS[kind][variant_index]
	var colors: Array[Color] = []
	colors.assign(art.colors)
	if tint != Color.WHITE:
		# 只借用元素的色相，不继承半透明度。保留本款的投影、次材质与高光。
		var accent := Color(tint, 1.0)
		colors[9] = colors[9].lerp(accent, 0.88)
		colors[3] = colors[3].lerp(accent, 0.18)
	var life := minf(1.0, (END_PROGRESS - progress) / (END_PROGRESS - 1.0))
	var path := _sample_path(points, minf(progress, 1.0), life, total_length)
	var head := path[0]
	# 锋面是命中锚点，尾迹从兵器背后接出。到达后连接处随尾迹一起收向终点。
	var inset := roundi(float(art.get("inset", 0)) * life)
	if inset > 0:
		path = path.slice(inset)
	if path.size() > 1:
		match kind:
			&"melee_attack": _melee(target, path, variant_index, progress, life, colors)
			&"ranged_attack": _ranged(target, path, variant_index, progress, life, colors)
			&"defense_action": _defense(target, path, variant_index, progress, life, colors)
			&"heal_action": _heal(target, path, variant_index, progress, life, colors)
			&"magic_attack": _magic(target, path, variant_index, progress, life, colors)
	if progress <= 1.0:
		if kind == &"magic_attack" and variant_index == 0:
			_orbit(target, head.origin, progress, colors)
		if kind == &"ranged_attack" and variant_index == 1:
			head = Transform2D(progress * TAU * 1.6, head.origin)
		elif kind in [&"defense_action", &"heal_action"] or (kind == &"magic_attack" and variant_index != 1):
			head = Transform2D(0.0, head.origin)
		_stamp(target, head, art, colors)


# 从弹头向后每一像素取一帧局部坐标系。x 指向前方，y 指向侧面。
# 每段只走一次，重合点不占弧长；首尾相同的自疗弧仍然有完整行程。
static func _sample_path(points: PackedVector2Array, travel: float, life: float, total := -1.0) -> Array[Transform2D]:
	if total < 0.0:
		total = BattleAttackTrailRenderer.polyline_length(points)
	var span := minf(total, minf(total * 0.60 + 12.0, MAX_TRAIL))
	var count := floori(minf(total * travel, span * life)) + 1
	var path: Array[Transform2D] = []
	path.resize(count)
	var centers := PackedVector2Array()
	centers.resize(count)
	var axes := PackedVector2Array()
	axes.resize(count)
	var segment := points.size() - 1
	var remaining := total * (1.0 - travel)
	var delta := points[segment] - points[segment - 1]
	var length := delta.length()
	var axis := delta / length if length > 0.0 else Vector2.RIGHT
	for i in count:
		while segment > 1 and remaining >= length:
			remaining -= length
			segment -= 1
			delta = points[segment] - points[segment - 1]
			length = delta.length()
			axis = delta / length if length > 0.0 else Vector2.RIGHT
		centers[i] = points[segment] - axis * minf(remaining, length)
		# 折返或行程不足一像素时没有平滑切线，保留该采样点所在的小段方向。
		axes[i] = axis
		remaining += 1.0
	# 弹头转向用局部切线，防止短采样段在相邻帧间突然改变兵器角度。
	for i in count:
		var tangent := centers[maxi(0, i - 3)] - centers[mini(count - 1, i + 3)]
		if tangent.is_zero_approx():
			tangent = axes[i]
		else:
			tangent = tangent.normalized()
		path[i] = Transform2D(tangent, Vector2(-tangent.y, tangent.x), centers[i])
	return path


# 在目标网格上逆向查原画像素，斜向也没有漏点或双线性混色。同行同色合并绘制。
static func _stamp(target: CanvasItem, frame: Transform2D, art: Dictionary, colors: Array[Color]) -> void:
	var key: String = art.name
	var stamp: Stamp = _stamps.get(key)
	if stamp == null:
		stamp = Stamp.new(art)
		_stamps[key] = stamp
	frame.origin = frame.origin.round()
	if frame.x == Vector2.RIGHT:
		for i in stamp.runs.size():
			var rect := stamp.runs[i]
			rect.position += frame.origin
			target.draw_rect(rect, colors[stamp.palette[i]])
		return
	var corner := stamp.corner
	var bounds := frame * Rect2(-corner, stamp.size)
	var inverse := frame.inverse()
	var pixels := stamp.pixels
	var stride := stamp.stride
	var base := stamp.start
	var step := inverse.x
	var start := ceili(bounds.position.x)
	var stop := floori(bounds.end.x) + 1
	for y in range(ceili(bounds.position.y), floori(bounds.end.y) + 1):
		var uv := inverse * Vector2(start, y) + corner
		var run := start
		var previous := -1
		for x in range(start, stop):
			var index := pixels[base + floori(uv.y) * stride + floori(uv.x)] - 48
			if previous != index:
				if previous >= 0:
					target.draw_rect(Rect2(run, y, x - run, 1), colors[previous])
				run = x
				previous = index
			uv += step
		if previous >= 0:
			target.draw_rect(Rect2(run, y, stop - run, 1), colors[previous])


static func _dot(target: CanvasItem, point: Vector2, width: int, color: Color) -> void:
	if width > 0:
		var half := width >> 1
		target.draw_rect(Rect2(roundi(point.x) - half, roundi(point.y) - half, width, width), color)


static func _disc(target: CanvasItem, point: Vector2, radius: int, color: Color) -> void:
	var center := point.round()
	for y in range(-radius, radius + 1):
		var dx := floori(sqrt((radius + 0.30) * (radius + 0.30) - y * y))
		target.draw_rect(Rect2(center.x - dx, center.y + y, dx * 2 + 1, 1), color)


static func _glint(target: CanvasItem, point: Vector2, radius: int, edge: Color, light: Color) -> void:
	var center := point.round()
	if radius < 1:
		return
	target.draw_rect(Rect2(center.x - radius, center.y, 2 * radius + 1, 1), edge)
	target.draw_rect(Rect2(center.x, center.y - radius, 1, 2 * radius + 1), edge)
	if radius >= 4:
		_dot(target, center, 3, edge)
	_dot(target, center, 1, light)
	if radius >= 3:
		target.draw_rect(Rect2(center.x - 1, center.y, 3, 1), light)
		target.draw_rect(Rect2(center.x, center.y - 1, 1, 3), light)


# 以整像素方笔沿折线扫过，各色从外到内逐层收窄。末宽为零时自然收尖。
static func _band(
	target: CanvasItem, line: PackedVector2Array, width: float, shades: Array, end_width := 0.0
) -> void:
	if line.size() < 2 or width < 0.5:
		return
	# 多层共用一次栅格化的笔触。先记录中心和外层宽度，再逐层盖上内芯。
	var pixels := PackedVector2Array()
	var widths := PackedFloat32Array()
	var taper := (end_width - width) / (line.size() - 1)
	for i in range(1, line.size()):
		var a := line[i - 1]
		var d := line[i] - a
		var steps := maxi(1, ceili(maxf(absf(d.x), absf(d.y))))
		for k in steps:
			var factor := float(k) / steps
			var t := i - 1.0 + factor
			var size := width + taper * t
			if end_width == 0.0 and i <= 3 and line.size() > 5:
				size *= minf(1.0, (t + 1.0 / steps) * 0.45)
			pixels.append((a + d * factor).round())
			widths.append(size)
	if end_width > 0.0:
		pixels.append(line[-1].round())
		widths.append(end_width)
	for layer in shades.size():
		var scale := 1.0 - float(layer) / shades.size()
		var color: Color = shades[layer]
		for i in pixels.size():
			var brush := roundi(widths[i] * scale)
			if brush <= 0: continue
			target.draw_rect(Rect2(pixels[i] - Vector2.ONE * (brush >> 1), Vector2.ONE * brush), color)


static func _track(path: Array[Transform2D]) -> PackedVector2Array:
	var line := PackedVector2Array()
	for i in range(0, path.size(), 3):
		line.append(path[i].origin)
	return line


# 赤月与铳弹都甩出熔渣。粒龄只取自进度，碎屑受已经走过的路径范围约束。
static func _embers(target: CanvasItem, path: Array[Transform2D], progress: float, life: float, c: Array[Color]) -> void:
	for k in 14:
		var age := fposmod(progress * 1.65 + k * 0.618, 1.0)
		var i := int(10.0 + age * 92.0)
		if i >= path.size():
			continue
		var side := (1.0 if k % 2 else -1.0) * (6.0 + (k % 4) + age * 13.0)
		var at := path[i].origin + path[i].y * side * life
		var size := roundi((3.5 - age * 3.0) * life)
		_dot(target, at, size + 1, c[2])
		_dot(target, at, size, c[9] if k % 3 == 0 else c[4])


static func _melee(
	target: CanvasItem, path: Array[Transform2D], style: int, progress: float, life: float, c: Array[Color]
) -> void:
	match style:
		0: # 刃背分成不等长的三束焰舌，外侧飞出熔渣。
			for side: float in [-1.0, 1.0]:
				var flame := PackedVector2Array()
				var reach := int(path.size() * (0.62 if side < 0 else 0.82))
				for i in range(0, reach, 3):
					var offset := 7.0 + 4.0 * sin(i * 0.105 - progress * 14.0) + 0.08 * i
					flame.append(path[i].origin + path[i].y * side * life * offset)
				_band(target, flame, life * 8.0, [c[1], c[2], c[3]])
			_band(target, _track(path), 16.0 * life, [c[1], c[2], c[3], c[9], c[4], c[5]])
			_embers(target, path, progress, life, c)
		1: # 三道抓痕向外扇开，冰屑横闪。
			for side: int in [-1, 1, 0]:
				var claw := PackedVector2Array()
				var reach := int(path.size() * (1.0 - absf(side) * 0.24))
				for i in range(0, reach, 3):
					var offset := side * (8.0 + 0.12 * i) + 3.0 * sin(0.07 * i + progress * 9.0) * minf(1.0, i / 15.0)
					claw.append(path[i].origin + path[i].y * life * offset)
				_band(target, claw, (7.0 if side == 0 else 5.0) * life, [c[1], c[2], c[3], c[5]])
			var shift := int(fposmod(progress * 85.0, 30.0))
			for k in range(-1, 8):
				var i := 16 + shift + k * 15
				if i >= path.size():
					break
				var shard := path[i].origin + path[i].y * (6.0 if k % 2 else -6.0) * life
				_glint(target, shard, roundi(4.0 * life * (1.0 - float(i) / path.size())), c[9], c[5])
		2: # 锤柄带出一列向前挤压的金属折纹。
			_band(target, _track(path), 10.0 * life, [c[6], c[7], c[8]])
			for i in range(12 + int(fposmod(progress * 60.0, 16.0)), path.size(), 16):
				var size := life * (1.0 - i * 0.74 / path.size())
				var tip := path[i]
				var fold := PackedVector2Array([tip * (Vector2(-8, -14) * size), tip.origin, tip * (Vector2(-8, 14) * size)])
				_band(target, fold, 7.0 * size, [c[0], c[2], c[4], c[9]], 7.0 * size)
				_dot(target, tip.origin, roundi(3.0 * size), c[5])


static func _ranged(
	target: CanvasItem, path: Array[Transform2D], style: int, progress: float, life: float, c: Array[Color]
) -> void:
	match style:
		0: # 箭杆两侧掠过短白线，拖尾保持笔直纤细。
			_band(target, _track(path), life * 5.0, [c[2], c[3], c[9], c[5]])
			for k in 6:
				var age := fposmod(progress * 2.3 + k * 0.37, 1.0)
				var i := int(16.0 + 90.0 * age)
				if i >= path.size():
					continue
				var length := mini(path.size() - i - 1, 9 + k * 3)
				var side := life * (7.0 + float(k % 3) * 4.0) * (1.0 if k % 2 else -1.0)
				var streak := PackedVector2Array()
				for j in range(i, i + length + 1, 2):
					streak.append(path[j].origin + path[j].y * side)
				_band(target, streak, 2.0 * life, [c[4] if k % 2 else c[8]])
			for i in range(11 + int(fposmod(progress * 96.0, 32.0)), path.size(), 32):
				_glint(target, path[i].origin, roundi(life * 4.0), c[4], c[5])
		1: # 旋刃的两条边在尾部交替穿插。
			for side: int in [-1, 1]:
				var ribbon := PackedVector2Array()
				for i in range(0, path.size(), 2):
					var wave := sin(i * 0.12 - progress * TAU * 1.6)
					var offset := side * wave * life * (11.0 - 7.0 * i / path.size()) * minf(1.0, i / 16.0)
					ribbon.append(path[i].origin + path[i].y * offset)
				_band(target, ribbon, life * 6.0, [c[1], c[2], c[9], c[5]] if side == 1 else [c[2], c[3], c[4]])
			for i in range(6, path.size(), 13):
				_dot(target, path[i].origin, roundi(life * 2.0), c[8])
		2: # 由炽热弹底向后，卷烟逐朵冷却、缩小。
			var shift := int(fposmod(progress * 74.0, 12.0))
			for k in range(11, -1, -1):
				var i := k * 12 + shift + 6
				if i >= path.size():
					continue
				var r := roundi(life * (10.0 - 8.0 * i / path.size()))
				var smoke := path[i].origin + path[i].y * sin(i * 0.31 + progress * 8.0) * 4.0 * life
				_disc(target, smoke, r, c[0])
				_disc(target, smoke, r - 1, c[1] if i < 54 else c[6])
				_disc(target, smoke - Vector2(1, 2), r - 3, c[2] if i < 54 else c[7])
			_band(target, _track(path).slice(0, 24), life * 15.0, [c[2], c[3], c[4], c[9], c[5]])
			_embers(target, path, progress, life, c)


static func _defense(
	target: CanvasItem, path: Array[Transform2D], style: int, progress: float, life: float, c: Array[Color]
) -> void:
	match style:
		0: # 像鱼鳞甲一样搭接。先排远处的铆片，再用近处的蓝钢覆住它。
			var shift := int(fposmod(progress * 55.0, 22.0))
			for k in range(12, -2, -1):
				var i := k * 11 + shift
				if i < 0 or i >= path.size():
					continue
				var size := life * (1.0 - 0.8 * i / path.size())
				var tile := path[i]
				var rim := PackedVector2Array()
				for p: Vector2 in [Vector2(-1, -11), Vector2(-5, -10), Vector2(-10, 0), Vector2(-5, 10), Vector2(-1, 11)]:
					rim.append(tile * (p * size))
				_band(target, rim, size * 9.0, [c[0], c[1], c[2], c[3]], size * 9.0)
				_band(target, rim, size * 2.0, [c[4]], size * 2.0)
				_dot(target, rim[2], roundi(size * 5.0), c[1])
				_dot(target, rim[2], roundi(size * 3.0), c[9] if k % 2 else c[8])
		1: # 蜂巢沿曲线铺展，两排小格交替咬合。
			var shift := int(fposmod(progress * 46.0, 18.0))
			for k in range(-1, 16):
				var i := k * 9 + shift
				if i < 0 or i >= path.size():
					continue
				var radius := life * (9.0 - 5.0 * i / path.size())
				var center := path[i].origin + path[i].y * radius * (0.68 if k % 2 else -0.68)
				var cell := PackedVector2Array()
				for j in 7:
					cell.append(center + Vector2.from_angle(j * TAU / 6.0) * radius)
				_band(target, cell, radius * 0.50, [c[1], c[3], c[4]], radius * 0.50)
				_dot(target, center, roundi(radius * 0.56), c[9] if k % 2 else c[7])
		2: # 锁环正侧交替，靠上缘用亮银刻出厚度。
			var shift := int(fposmod(progress * 44.0, 22.0))
			for k in range(12, -2, -1):
				var i := k * 11 + shift
				if i < 0 or i >= path.size():
					continue
				var link := path[i]
				var size := life * (1.0 - 0.42 * i / path.size())
				var rim := PackedVector2Array()
				for j in 13:
					var xy := Vector2.from_angle(j * TAU / 12.0) * Vector2(8.0, 2.0 if k % 2 else 5.5)
					rim.append(link * (xy * size))
				_band(target, rim, size * 5.0, [c[0], c[2], c[3]], size * 5.0)
				_band(target, rim.slice(6, 11), size * 1.7, [c[5] if k % 2 else c[9]], size * 1.7)


static func _cross(target: CanvasItem, point: Vector2, r: int, color: Color, light: Color) -> void:
	if r < 1:
		return
	var p := point.round()
	target.draw_rect(Rect2(p.x - r, p.y - 1, 2 * r + 1, 3), color)
	target.draw_rect(Rect2(p.x - 1, p.y - r, 3, 2 * r + 1), color)
	_glint(target, p, r - 1, light, light)


static func _heal(
	target: CanvasItem, path: Array[Transform2D], style: int, progress: float, life: float, c: Array[Color]
) -> void:
	# 自疗小弧的两边会靠得很近，只收拢旁枝与羽片，主体和光芯保持原尺寸。
	var spread := life * lerpf(0.36, 1.0, smoothstep(24.0, 100.0, path.size()))
	match style:
		0: # 发芽藤蔓，叶片和十字在枝条两侧交替。
			var vine := PackedVector2Array()
			var phase := progress * 3.0 * PI
			for i in path.size():
				vine.append(path[i].origin + path[i].y * spread * 5.0 * sin(i * PI / 24.0 - phase))
			_band(target, vine, life * 7.0, [c[1], c[2], c[3], c[9]])
			var shift := int(fposmod(progress * 72.0, 48.0))
			for k in range(-2, 6):
				var i := 12 + shift + 24 * k
				if i < 0 or i >= path.size():
					continue
				var size := spread * (1.0 - 0.55 * i / path.size())
				var side := -1.0 if k % 2 else 1.0
				var tip := vine[i] + (path[i].y * side - path[i].x) * 9.0 * size
				var middle := vine[i].lerp(tip, 0.5) - path[i].x * 1.4 * size
				for end: Vector2 in [tip, vine[i]]:
					_band(target, PackedVector2Array([middle, end]), 8.0 * size, [c[1], c[6], c[7], c[8]])
				var bud := vine[i] - path[i].y * side * spread * 13.0
				_cross(target, bud, roundi(5.0 * size), c[2], c[5])
		1: # 祈愿星拖出细金线，羽片向两侧掀起。
			_band(target, _track(path), 6.0 * life, [c[1], c[3], c[9], c[5]])
			for side: int in [-1, 1]:
				var wave := PackedVector2Array()
				for i in range(0, path.size(), 3):
					var height := 5.5 + sin(i * 0.10 - progress * 11.0) * 3.0
					wave.append(path[i].origin + path[i].y * side * height * spread)
				_band(target, wave, 3.0 * spread, [c[7], c[5]])
				for i in range(8 + int(fposmod(progress * 48.0, 19.0)), path.size(), 19):
					var size := spread * (1.0 - 0.72 * i / path.size())
					var base := path[i] * Vector2(0, side * 5.0 * spread)
					var feather := PackedVector2Array([base, base + (path[i].y * side - path[i].x) * size * 11.0])
					_band(target, feather, size * 6.0, [c[6], c[7], c[8], c[5]])
			for i in range(7, path.size(), 23):
				_glint(target, path[i].origin, roundi(life * (4.0 + sin(progress * 17 + i))), c[9], c[5])
		2: # 药液拉丝断成气泡，亮斑始终位于左上角。
			var syrup := PackedVector2Array()
			for i in range(0, path.size(), 2):
				var offset := sin(0.14 * i - progress * 13.0) * 3.0 * life
				syrup.append(path[i].origin + path[i].y * offset)
			_band(target, syrup, life * 8.0, [c[1], c[2], c[3], c[4]])
			for k in 15:
				var age := fposmod(progress * 1.2 + k * 0.427, 1.0)
				var i := int(age * 111.0)
				if i >= path.size():
					continue
				var radius := roundi((6.0 - k % 4) * spread * (1.0 - 0.62 * age))
				var bubble := path[i].origin + path[i].y * (9.0 + 5.0 * age) * spread * sin(2.4 * k + age * 2.0)
				_disc(target, bubble, radius, c[6])
				_disc(target, bubble, radius - 1, c[7] if k % 3 else c[3])
				_disc(target, bubble + Vector2.DOWN, radius - 2, c[8] if k % 3 else c[4])
				_dot(target, bubble - Vector2.ONE * radius * 0.30, mini(2, radius), c[5])


static func _orbit(target: CanvasItem, center: Vector2, progress: float, c: Array[Color]) -> void:
	var orbit := PackedVector2Array()
	for j in 37:
		var xy := Vector2.from_angle(j * TAU / 36.0 + progress * TAU) * Vector2(20, 7)
		orbit.append(center + xy.rotated(-0.48 + 0.25 * sin(progress * 10.0)))
	_band(target, orbit, 3.0, [c[1], c[7], c[8]], 3.0)
	_glint(target, orbit[0], 5, c[8], c[5])
	_glint(target, orbit[18], 3, c[9], c[5])


static func _magic(
	target: CanvasItem, path: Array[Transform2D], style: int, progress: float, life: float, c: Array[Color]
) -> void:
	match style:
		0: # 星尘彗尾，斜向的星环在晶体背面绕转。
			var dust := PackedVector2Array()
			for i in range(0, path.size(), 2):
				var offset := 3.0 * life * sin(i * 0.10 - progress * 9.0)
				dust.append(path[i].origin + path[i].y * offset)
			_band(target, dust, 16.0 * life, [c[0], c[1], c[2], c[3], c[4], c[5]])
			var spiral := PackedVector2Array()
			for i in range(0, path.size(), 2):
				var offset := sin(i * 0.092 - progress * TAU * 1.6) * (14.0 - 10.0 * i / path.size()) * life
				spiral.append(path[i].origin + path[i].y * offset)
			_band(target, spiral, life * 4.0, [c[6], c[7], c[8]])
			for k in 13:
				var phase := fposmod(progress * 1.3 + 0.618 * k, 1.0)
				var i := int(phase * 126.0)
				if i >= path.size():
					continue
				var star := path[i].origin + path[i].y * life * (11.0 + 4.0 * sin(k * 9.0)) * (-1 if k % 2 else 1)
				_glint(target, star, roundi((4.5 - 3.0 * phase) * life), c[9] if k % 2 else c[8], c[5])
		1: # 主电弧逐折改变方向，枝杈从折点分出，尖端不离开传入的弹道。
			var bolt := PackedVector2Array([path[0].origin])
			for i in range(8, path.size(), 8):
				var side := 1.0 if i % 16 == 0 else -1.0
				var offset := (6.0 + 4.0 * sin(i * 3.0 + floorf(progress * 11.0))) * life * side
				var corner := path[i].origin + path[i].y * offset
				bolt.append(corner)
				if i % 24 == 0 and i + 18 < path.size():
					var branch := PackedVector2Array([
						corner,
						path[i + 10].origin + path[i + 10].y * side * 16.0 * life,
						path[i + 12].origin + path[i + 12].y * side * 11.0 * life,
						path[i + 18].origin + path[i + 18].y * side * 19.0 * life,
					])
					_band(target, branch, 4.0 * life, [c[6], c[7], c[8]])
			_band(target, bolt, 11.0 * life, [c[1], c[2], c[3], c[4], c[5]])
			for i in range(1, bolt.size(), 3):
				_glint(target, bolt[i], roundi(life * 4.0), c[9], c[5])
		2: # 墨色核心向两侧卷出洋红色倒钩。
			_band(target, _track(path), 15.0 * life, [c[6], c[1], c[0]])
			for i in range(int(fposmod(progress * 64.0, 14.0)), path.size(), 14):
				var size := life * (1.0 - 0.65 * i / path.size())
				for side: int in [-1, 1]:
					var curl := PackedVector2Array()
					for point: Vector2 in [Vector2(0, 1), Vector2(-4, 9), Vector2(-14, 14), Vector2(-21, 12), Vector2(-19, 7)]:
						point.y *= side
						curl.append(path[i] * (point * size))
					_band(target, curl, 9.0 * size, [c[0], c[2], c[3], c[4]])
				_dot(target, path[i].origin, roundi(size * 5.0), c[2])
				_dot(target, path[i].origin, roundi(size * 3.0), c[9])
