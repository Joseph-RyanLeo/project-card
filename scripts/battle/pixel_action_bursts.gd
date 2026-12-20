extends RefCounted

## 只在调用方的 _draw() 内绘制这一帧。发出约 180 ms、命中约 320 ms，时钟由弹道持有。
## 每行依次为发出名、命中名，以及描边、暗部、主色、亮部、饰色、光芯。第 0 行为实战首选。
const _STYLES := {
	&"melee_attack": [
		["赤弧出鞘", "裂焰交斩", Color("45132e"), Color("a31c39"), Color("f14135"), Color("ff913a"), Color("ffda6c"), Color("fffde1")],
		["霜爪探锋", "狼牙撕裂", Color("171c4a"), Color("3440a0"), Color("347fe3"), Color("57d9ff"), Color("adfff5"), Color("ffffff")],
		["熔锤回旋", "撼地崩岩", Color("321c29"), Color("673833"), Color("ba6342"), Color("ff9838"), Color("ffe053"), Color("fff6ac")],
	],
	&"ranged_attack": [
		["穿云开弦", "金羽破甲", Color("532344"), Color("a64623"), Color("f18a17"), Color("ffce2d"), Color("fff065"), Color("ffffe4")],
		["枪口迸火", "焰雷爆破", Color("362338"), Color("76505a"), Color("f34023"), Color("ff8c28"), Color("ffcf43"), Color("fff7d0")],
		["旋刃离手", "回风四刃", Color("122549"), Color("28546b"), Color("249e8d"), Color("3ae7c7"), Color("c3ff80"), Color("eeffff")],
	],
	&"defense_action": [
		["振翼授盾", "金翼圣盾", Color("282049"), Color("174197"), Color("3086ed"), Color("7debff"), Color("ffbd34"), Color("fffbd1")],
		["晶格结阵", "六棱晶壁", Color("0b3148"), Color("075471"), Color("0aa595"), Color("23edcc"), Color("afef66"), Color("dbfff0")],
		["铆钢合榫", "铁壁升城", Color("272239"), Color("474568"), Color("898eb1"), Color("d6e2ee"), Color("ff5544"), Color("fff7d9")],
	],
	&"heal_action": [
		["嫩芽吐露", "春叶回生", Color("10383b"), Color("087457"), Color("15c778"), Color("8df84d"), Color("ffec63"), Color("ffffdc")],
		["心灯初燃", "怦然心动", Color("631a4d"), Color("ae1b62"), Color("fa4376"), Color("ff92a4"), Color("ffc96e"), Color("fff9ec")],
		["月露祈愿", "星泉甘霖", Color("272464"), Color("5646b9"), Color("779dff"), Color("6ff2ff"), Color("ffdc65"), Color("ffffe6")],
	],
	&"magic_attack": [
		["紫曜启星", "虚星坍缩", Color("1d0c39"), Color("4c1fa4"), Color("9b44fb"), Color("f074ff"), Color("7ef7ff"), Color("fffaff")],
		["电弧引雷", "苍雷裁落", Color("192353"), Color("2e45cc"), Color("249cff"), Color("6af6ff"), Color("ffec3b"), Color("ffffff")],
		["绯火唤印", "红莲焚印", Color("471042"), Color("a30e54"), Color("f8225b"), Color("ff6c3d"), Color("ffc241"), Color("fff4ae")],
	],
}


static func names_for(kind: StringName, impact: bool) -> PackedStringArray:
	var names := PackedStringArray()
	for style: Array in _STYLES.get(kind, []):
		names.append(style[1 if impact else 0])
	return names


static func draw_burst(
	target: CanvasItem, kind: StringName, variant_index: int, impact: bool,
	center: Vector2, direction: Vector2, progress: float, tint: Color = Color.WHITE
) -> void:
	if progress < 0.0 or progress >= 1.0 or not _STYLES.has(kind):
		return
	draw_grid(Grid.new(target, center, direction, kind, variant_index, tint), impact, progress)


static func draw_grid(g: Grid, impact: bool, progress: float) -> void:
	var variant := g.style_index
	match g.kind:
		&"melee_attack":
			match variant:
				0: _slash(g, impact, progress)
				1: _claws(g, impact, progress)
				2: _hammer(g, impact, progress)
		&"ranged_attack":
			match variant:
				0: _arrow(g, impact, progress)
				1: _powder(g, impact, progress)
				2: _spinner(g, impact, progress)
		&"defense_action":
			match variant:
				0: _aegis(g, impact, progress)
				1: _hive(g, impact, progress)
				2: _fort(g, impact, progress)
		&"heal_action":
			match variant:
				0: _bloom(g, impact, progress)
				1: _heart(g, impact, progress)
				2: _dew(g, impact, progress)
		&"magic_attack":
			match variant:
				0: _void_star(g, impact, progress)
				1: _thunder(g, impact, progress)
				2: _lotus(g, impact, progress)


## 一次发出或命中共用固定坐标系和调色板。整帧只提交实色矩形，不改变宿主的绘制变换。
class Grid:
	const CELL := 2 # 每个色块占用的逻辑像素边长，原生卡面约为 50×68 格
	static var _ovals: Dictionary[Vector2i, Array] = {}
	var kind: StringName
	var style_index: int
	var target: CanvasItem
	var origin: Vector2
	var d: Vector2
	var n: Vector2
	var ink: Color
	var shade: Color
	var body: Color
	var light: Color
	var trim: Color
	var hot: Color
	var accent: Color

	func _init(canvas: CanvasItem, center: Vector2, direction: Vector2, action: StringName, index: int, tint: Color) -> void:
		kind = action
		style_index = clampi(index, 0, 2)
		var style: Array = _STYLES[kind][style_index]
		target = canvas
		origin = center.round() - Vector2.ONE * (CELL * 0.5)
		d = Vector2.UP if direction.is_zero_approx() else direction.normalized()
		n = Vector2(-d.y, d.x)
		ink = style[2]
		shade = style[3]
		body = style[4]
		light = style[5]
		trim = style[6]
		hot = style[7]
		# 元素色只染局部反光与碎屑，白色保留原配色。丢弃传入的透明度，保持硬边。
		accent = trim if tint == Color.WHITE else trim.lerp(Color(tint, 1.0), 0.76)

	func box(corner: Vector2, w: int, h: int, color: Color) -> void:
		target.draw_rect(Rect2(origin + (corner + Vector2(0.5, 0.5)).floor() * CELL, Vector2(w, h) * CELL), color)

	func dot(at: Vector2, color: Color, width: int = 1) -> void:
		var p := (at - Vector2.ONE * (width >> 1) + Vector2(0.5, 0.5)).floor()
		target.draw_rect(Rect2(origin + p * CELL, Vector2.ONE * (width * CELL)), color)

	# 沿长轴逐格填色。斜线和尖刺不会因角度或缩放而生成半个色块。
	func stroke(start: Vector2, end: Vector2, color: Color, width: int = 1, tip: int = -1) -> void:
		var a := start.round()
		var delta := end.round() - a
		var steps := maxi(absi(int(delta.x)), absi(int(delta.y)))
		if steps == 0:
			dot(a, color, width)
			return
		if tip < 0 and (delta.x == 0 or delta.y == 0):
			box(a.min(a + delta) - Vector2.ONE * floorf(width * 0.5), absi(int(delta.x)) + width, absi(int(delta.y)) + width, color)
			return
		var step := delta / float(steps)
		# 每个格点只取整一次。偏置放在取整之前，保留负半格向右落格的规则。
		var offset := Vector2(0.5, 0.5)
		for i in steps + 1:
			var brush := width if tip < 0 else roundi(lerpf(width, tip, float(i) / steps))
			var p := (a + step * i - Vector2.ONE * (brush >> 1) + offset).floor()
			target.draw_rect(Rect2(origin + p * CELL, Vector2.ONE * (brush * CELL)), color)

	func oval(at: Vector2, rx: int, ry: int, color: Color) -> void:
		if rx < 0 or ry < 0: return
		var radii := Vector2i(rx, ry)
		if not _ovals.has(radii):
			_ovals[radii] = _oval_rows(rx, ry)
		var center := origin + at.round() * CELL
		for rect: Rect2 in _ovals[radii]:
			rect.position += center
			target.draw_rect(rect, color)

	# 烟团、水滴和星核反复用到相同的整数半径。只缓存局部轮廓，连续同宽行共用一次绘制。
	static func _oval_rows(rx: int, ry: int) -> Array[Rect2]:
		var rows: Array[Rect2] = []
		var previous := -1
		for y in range(-ry, ry + 1):
			var x := floori((rx + 0.45) * sqrt(1.0 - pow(y / (ry + 0.45), 2)))
			if x == previous:
				rows[-1].size.y += CELL
			else:
				rows.append(Rect2(-x * CELL, y * CELL, (x * 2 + 1) * CELL, CELL))
				previous = x
		return rows

	func gem(at: Vector2, r: int, color: Color) -> void:
		var center := origin + at.round() * CELL
		for y in range(-r, r + 1):
			var x := r - absi(y)
			target.draw_rect(Rect2(center.x - x * CELL, center.y + y * CELL, (x * 2 + 1) * CELL, CELL), color)

	# 描边和亮芯共用采样点。相邻弧段的端点只画一次，段内沿长轴补格，取整同 stroke。
	func arc(
		at: Vector2, axis: Vector2, rx: float, ry: float, begin: float, sweep: float,
		color: Color, width: int = 1, inner: Color = Color.TRANSPARENT, inner_width: int = 1
	) -> void:
		var side := Vector2(-axis.y, axis.x)
		var count := maxi(2, ceili(absf(sweep) * maxf(rx, ry) * 0.55))
		var last := (at + axis * (rx * cos(begin)) + side * (ry * sin(begin))).round()
		var points := PackedVector2Array([last])
		for i in range(1, count + 1):
			var angle := begin + sweep * i / count
			var next := (at + axis * (rx * cos(angle)) + side * (ry * sin(angle))).round()
			if next == last: continue
			var delta := next - last
			var steps := maxi(absi(int(delta.x)), absi(int(delta.y)))
			if steps > 1:
				var step := delta / steps
				for j in range(1, steps):
					points.append((last + step * j + Vector2(0.5, 0.5)).floor())
			points.append(next)
			last = next
		_arc_layer(points, color, width)
		if inner.a > 0.0:
			_arc_layer(points, inner, inner_width)

	func _arc_layer(points: PackedVector2Array, color: Color, width: int) -> void:
		var base := origin - Vector2.ONE * ((width >> 1) * CELL)
		var size := Vector2.ONE * (width * CELL)
		for point in points:
			target.draw_rect(Rect2(base + point * CELL, size), color)

	func glint(at: Vector2, r: int, color: Color) -> void:
		if r < 1: return
		var p := at.round()
		if r > 1:
			box(p - Vector2(r - 1, 0), 2 * r - 1, 1, color)
			box(p - Vector2(0, r), 1, 2 * r + 1, color)
		gem(p, floori(r * 0.36), hot if r > 1 else color)

	func flare(at: Vector2, r: int) -> void:
		if r < 1: return
		gem(at, r, body)
		gem(at, roundi(r * 0.77), light)
		glint(at, r + 2, accent)
		gem(at, roundi(r * 0.52), hot)

	# 按固定角序向外飞散，长短与收尾时刻错开。传入扩散轴即可区分向前穿透和向后溅射。
	func sparks(at: Vector2, axis: Vector2, t: float, count: int, reach: float, fan: float = TAU, drop: float = 0.0) -> void:
		for i in count:
			var age := t / (1.0 - (i * 7 % 6) * 0.065)
			if age < 0 or age >= 1: continue
			var ray := axis.rotated(fan * ((i + 0.5 + sin(i * 3.7) * 0.25) / count - 0.5))
			var distance := reach * (1.0 - (i * 5 % 7) * 0.064)
			var p := at + ray * distance * (1.0 - 0.80 * pow(1.0 - age, 2.6)) + Vector2.DOWN * drop * age * age
			var size := roundi((1.0 - age) * (2 + i % 4))
			var color := accent if i % 3 == 0 else (light if i % 3 == 1 else body)
			if i % 4 == 1:
				glint(p, maxi(size, 1), color)
			elif size > 1:
				stroke(p - ray * size, p, color, 2, 1)
				dot(p, hot)
			else:
				dot(p, color)


static func _out(t: float) -> float:
	return 1.0 - (1.0 - t) * (1.0 - t)


# 弧刃内缘留暗面，最亮的一线贴着外刃跑。起点追上终点时只剩刀尖。
static func _sickle(g: Grid, p: Vector2, axis: Vector2, radius: float, begin: float, end: float, width: float) -> void:
	if end <= begin or width < 0.5: return
	var count := ceili((end - begin) * radius * 1.3)
	for i in count + 1:
		var u := float(i) / count
		var ray := axis.rotated(lerpf(begin, end, u))
		var edge := p + ray * radius
		var w := width * sin(u * PI) * (0.55 + u)
		g.stroke(edge - ray * w, edge, g.shade)
		g.stroke(edge - ray * (w * 0.76), edge, g.body)
		if w > 1.25: g.stroke(edge - ray * (w * 0.4), edge, g.light)
		if w > 2.1: g.dot(edge, g.hot)


static func _slash(g: Grid, hit: bool, t: float) -> void:
	var u := _out(t)
	if not hit:
		var origin := g.d * (-10.0 + u * 3.0)
		var end := -0.14 + u * 2.35
		var start := -1.35 + t * t * 3.8
		var r := 13.0 + 3.0 * u
		if end > start: g.arc(origin, g.d, r, r, start, end - start, g.ink, 3)
		_sickle(g, origin, g.d, r, start, end, 7.0 * (1 - t * t))
		_sickle(g, origin, g.d, 19, start - 0.28, end - 0.74, 2.4 * (1 - t))
		g.glint(origin + g.d.rotated(end - 0.18) * 16.0, roundi(4 * (1 - t)), g.trim)
		g.sparks(Vector2.ZERO, -g.n, t, 9, 17, 3.7)
		g.flare(Vector2.ZERO, roundi(4 - 11 * t))
		return
	# 刀口只略偏向来袭方向，斜向命中也保留 X 形。反手刃比重斩晚约一帧。
	g.sparks(Vector2.ZERO, g.d, t, 19, 28, TAU, 3.0)
	for i in 2:
		var age := t + 0.045 - i * 0.09
		if age < 0.0 or age > 0.72: continue
		var ray := Vector2.UP.rotated((0.78 if i == 0 else -0.74) + g.d.x * 0.18)
		var side := Vector2(-ray.y, ray.x)
		var length := (29.0 - 5 * i) * (0.52 + 0.48 * _out(minf(age * 4.6, 1)))
		var rift := smoothstep(0.28, 0.72, age)
		var w := roundi((8 - i) * (1 - age / 0.78))
		for sign_dir: int in [-1, 1]:
			var end := ray * sign_dir * length * (0.86 if sign_dir < 0 else 1.0)
			var base := end * rift
			g.stroke(base + side, end + side, g.ink, w + 1, 1)
			g.stroke(base, end, g.body, w, 1)
			if w > 2: g.stroke(base, end * 0.96, g.light, w - 2, 1)
			if w > 3: g.stroke(base, end * 0.88, g.hot, w - 3, 1)
			if age < 0.34: g.stroke(end * 0.54 - side * 4, end - side * 2, g.accent)
	g.flare(Vector2.ZERO, roundi(7.5 - t * 21))


static func _claws(g: Grid, hit: bool, t: float) -> void:
	var axis := g.d.rotated(-0.57) if hit else g.d
	var side := Vector2(-axis.y, axis.x)
	var span := 24.0 if hit else 15.0
	for i in range(-1, 2):
		var age := clampf(t * 1.14 - (i + 1) * 0.07, 0, 1)
		var a := axis if hit else axis.rotated(i * 0.28)
		var origin := side * i * (6.0 if hit else 3.0)
		var tip := span * (1 - 0.22 * absi(i))
		var head := origin + a * tip * (0.23 + 0.77 * _out(minf(age * 2.5, 1.0)))
		var tail := origin + a * tip * (-0.8 + 1.82 * smoothstep(0.08, 0.86, age))
		if age < 0.86:
			var bend := tail.lerp(head, 0.67) + side * (1.0 - age) * 2.4
			var w := roundi((6 if hit else 4) * (1 - age))
			g.stroke(tail + side, bend + side, g.ink, 1, w + 1)
			g.stroke(bend + side, head + side, g.ink, w + 1, 1)
			g.stroke(tail, bend, g.body, 1, w)
			g.stroke(bend, head, g.light, w, 1)
			g.stroke(tail.lerp(bend, 0.35), bend, g.hot, 1, maxi(w - 2, 1))
			g.stroke(bend, head, g.hot, maxi(w - 2, 1), 1)
			if hit:
				g.stroke(bend + side, bend + side * 3 - a * 6, g.light, 2, 1)
				g.stroke(bend - a * 5, bend - a * 11 - side * 3, g.body, 2, 1)
		g.glint(head, roundi(4 - age * 5), g.accent)
		if hit: g.glint(origin + a * (-2 + i * 3), roundi(5 - t * 15), g.hot)
	g.sparks(Vector2.ZERO, -side, t, 13 if hit else 7, span, 4.6, 4.0)


static func _rock(g: Grid, p: Vector2, r: int) -> void:
	g.oval(p, r + 1, r, g.ink)
	g.oval(p, r, r, g.shade)
	g.oval(p + Vector2(-1, -1), r, r - 1, g.body)
	g.stroke(p + Vector2(-r, -1), p + Vector2(0, -r), g.light)


static func _hammer(g: Grid, hit: bool, t: float) -> void:
	var u := _out(t)
	if not hit:
		var pivot := -g.d * 7
		var angle := -0.82 + u * 2.48
		var shaft := g.d.rotated(angle)
		var head := g.n.rotated(angle)
		var p := pivot + shaft * 13
		_sickle(g, pivot, g.d, 17, -1.67 + t * t * 3.5, angle, 7 * (1 - t))
		if t < 0.78:
			var w := roundi(8 - 7 * t * t)
			g.stroke(pivot, p, g.ink, 3)
			g.stroke(pivot, p, g.light)
			g.stroke(p - head * 6, p + head * 6, g.ink, w + 1)
			g.stroke(p - head * 6, p + head * 6, g.body, w - 1)
			g.stroke(p - head * 5, p + head * 5, g.shade, maxi(1, w - 3))
			g.stroke(p - shaft * 3, p + shaft * 3, g.light, 2)
			g.stroke(p + head * 6 - shaft * 3, p + head * 6 + shaft * 3, g.trim, 3)
			g.glint(p + head * 6 + shaft * 2, 3, g.hot)
		g.sparks(Vector2.ZERO, g.n, t, 9, 19, PI)
		return
	# 碎石有向下的加速度。先勾出裂缝，再从中心挤出熔光。
	var radius := 14.0 + 12 * u
	if t < 0.65:
		for i in 7:
			var ray := g.d.rotated(i * TAU / 7.0 + sin(i * 3.5) * 0.11)
			var elbow := ray.rotated(0.28 if i % 2 == 0 else -0.24) * radius * 0.51
			var end := ray * radius * (1.0 - (i % 3) * 0.11)
			var base := elbow * smoothstep(0.29, 0.61, t)
			g.stroke(base, elbow, g.ink, 4, 2)
			g.stroke(elbow, end, g.ink, 3, 1)
			g.stroke(base, elbow, g.light, 2, 1)
			g.stroke(elbow, end, g.trim if t < 0.37 else g.body)
		for s: int in [-1, 1]:
			g.arc(Vector2.ZERO, g.n * s, radius, radius * 0.42, -1.24 + t, 2.74 - 3.7 * t, g.body, 3, g.trim)
	for i in 8:
		var r := roundi((2 + i % 3) * (1 - t * t)) - 1
		if r <= 0: continue
		var ray := g.d.rotated(i * 2.4)
		var pos := ray * (4.0 + (15.0 + i % 3 * 3) * u) + Vector2.DOWN * (17 * t * t - 10 * t)
		_rock(g, pos, r)
	g.sparks(Vector2.ZERO, g.d, t, 15, 26, TAU, 5.0)
	if t < 0.46:
		var r := roundi(10 - 19 * t)
		g.oval(Vector2.ZERO, r + 2, r, g.light)
		g.oval(Vector2.ZERO, r, roundi(r * 0.63), g.hot)
		g.glint(Vector2.ZERO, r + 4, g.trim)


static func _arrow(g: Grid, hit: bool, t: float) -> void:
	var u := _out(t)
	if not hit:
		# 弓弦越过弓身后轻微反弹，弓梢同时向外舒展。
		var pull := -10.0 + 11.0 * _out(minf(t * 3, 1)) - 4.0 * smoothstep(0.34, 0.64, t)
		for s: int in [-1, 1]:
			var limb := g.n * s
			var p := -g.d * 6.0 + limb * (12 + 6 * u)
			var bend := g.d * 2.0 + limb * 8.0
			var base := g.d * 4 + limb * (1 + 15 * t * t)
			if t < 0.68:
				g.stroke(g.d * pull, p, g.ink, 3)
				g.stroke(g.d * pull, p, g.trim)
				g.stroke(base, bend, g.ink, 5, 4)
				g.stroke(bend, p, g.ink, 4, 3)
				g.stroke(base, bend, g.body, 3, 2)
				g.stroke(base, bend, g.light, 2, 1)
				g.stroke(bend, p, g.hot)
				g.stroke(p, p + limb * 2 + g.d * 2, g.body, 2, 1)
			g.glint(p, roundi(4.5 * (1 - t)), g.accent)
		var tip := g.d * (6.0 + 16.0 * u)
		if t < 0.85:
			var tail := tip - g.d * (16 * (1 - t * t))
			g.stroke(tail, tip, g.ink, 4, 2)
			g.stroke(tail, tip, g.body, 3, 1)
			g.stroke(tail, tip, g.hot)
			for s: int in [-1, 1]:
				var wing := tip - g.d * 6 + g.n * s * 3
				g.stroke(wing, tip, g.ink, 4, 2)
				g.stroke(wing, tip, g.light, 2, 1)
				g.stroke(tail - g.n * s * 2, tail + g.d * 3, g.trim)
			g.stroke(tip - g.d * 5, tip, g.hot, 2, 1)
		g.sparks(Vector2.ZERO, g.d, t, 8, 19, 1.45)
		g.flare(Vector2.ZERO, roundi(4 - 8 * t))
		return
	# 偏扁的冲击环垂直于入射方向，后方崩出金屑，前方留下贯穿亮线。
	g.sparks(Vector2.ZERO, -g.d, t, 17, 29, 3.85, 3.0)
	var radius := 6 + 17 * u
	for s: int in [-1, 1]:
		var p := g.n * s
		var arc_len := maxf(0, 3.32 - t * 4.45)
		if arc_len > 0.1:
			g.arc(g.d * (u * 3), p, radius, radius * 0.45, -arc_len * 0.5, arc_len, g.body, 3 if t < 0.44 else 1, g.hot if t < 0.32 else g.trim)
		g.glint(p * radius + g.d * 3, roundi(4 - t * 5), g.accent)
		for k in 3:
			var ray := (-g.d).rotated(s * (0.42 + 0.36 * k))
			var point := ray * (9 + (17 - 4 * k) * u)
			if t < 0.64:
				g.stroke(point * u, point, g.body, roundi(4 - t * 4), 1)
				g.stroke(point * u, point, g.trim)
	if t < 0.73:
		var end := g.d * (18 + 10 * _out(minf(t * 3, 1.0)))
		var start := g.d * lerpf(-17, 28, smoothstep(0.12, 0.73, t))
		g.stroke(start, end, g.body, roundi(7 - t * 8), 1)
		g.stroke(start, end, g.hot if t < 0.44 else g.light, roundi(4 - t * 4), 1)
		if t < 0.46:
			for s: int in [-1, 1]:
				var wing := end - g.d * 9 + g.n * (s * 4)
				g.stroke(wing, end, g.light, 3, 1)
				g.stroke(wing - g.d, end, g.hot)
	g.flare(Vector2.ZERO, roundi(6 - t * 18))


static func _powder(g: Grid, hit: bool, t: float) -> void:
	# 先画整片烟云的暗轮廓，再统一填色。烟团在爆心熄灭之后仍然上浮。
	var u := _out(t)
	var count := 9 if hit else 5
	for layer in 4:
		for i in count:
			var age := t + (i % 3) * 0.055
			var r := roundi((5.5 + (i * 3 % 4)) * (1 - age * age) * (1.0 if hit else 0.66))
			if r <= layer: continue
			var axis := g.d.rotated(i * TAU / 9.0 + 0.09 * sin(i * 4.2)) if hit else -g.d.rotated((i - 2) * 0.84)
			var at := axis * (3 + u * (12 + i % 4 * 2 if hit else 8))
			at += Vector2.UP * (t * t * (5 + i % 4))
			match layer:
				0: g.oval(at, r + 1, r + 1, g.ink)
				1: g.oval(at, r, r, g.shade)
				2: g.oval(at - axis * 1.5, r - 1, r - 1, g.body if age < 0.62 else g.ink)
				3:
					if age < 0.48: g.oval(at - axis * 2.5, r - 2, r - 2, g.light)
					else: g.stroke(at + Vector2(-2, -r), at + Vector2(0, -r), g.body)
	if hit:
		if t < 0.49:
			for i in 9:
				var axis := g.d.rotated((i + 0.5) * TAU / 9.0)
				var end := axis * (14 + i % 3 * 3 + 7 * u)
				g.stroke(end * t, end, g.light, 6, 1)
				g.stroke(end * t, end * 0.93, g.trim, 4, 1)
			g.oval(Vector2.ZERO, roundi(13 - t * 25), roundi(13 - t * 25), g.trim)
		g.sparks(Vector2.ZERO, g.d, t, 19, 27, TAU, 4)
		if t < 0.42:
			var r := roundi(10 - 23 * t)
			g.oval(Vector2.ZERO, r, r, g.hot)
	else:
		for i in range(-1, 2):
			var axis := g.d.rotated(i * 0.77)
			var end := axis * (13 + 9 * u - absi(i) * 9)
			if t < 0.78:
				var start := end * smoothstep(0.32, 0.79, t)
				g.stroke(start, end, g.body, roundi(11 - 10 * t), 1)
				g.stroke(start, end * 0.9, g.trim, roundi(8 - 8 * t), 1)
				g.stroke(start, end * 0.71, g.hot, roundi(6 - 6 * t), 1)
		g.sparks(Vector2.ZERO, g.d, t, 11, 23, PI)
		g.flare(Vector2.ZERO, roundi(7 - 10 * t))


static func _spinner(g: Grid, hit: bool, t: float) -> void:
	var u := _out(t)
	var p := Vector2.ZERO if hit else g.d * (8 * u - 2)
	var radius := 7.0 + u * 18.0 if hit else 11.0
	var split := smoothstep(0.10, 0.88, t) if hit else smoothstep(0.47, 0.90, t)
	var count := 4 if hit else 3
	for i in count:
		var blade := g.d.rotated(TAU * i / count + 2.65 * u)
		var edge := Vector2(-blade.y, blade.x)
		var end := p + blade * radius
		var base := p + blade * radius * split
		var elbow := base.lerp(end, 0.56) - edge * 4.0 * (1 - split)
		if t < 0.85:
			_sickle(g, p, blade, radius + 2, -1.32 + 1.40 * t, 0.04, 3.5 - 3 * t)
			var w := roundi((7.0 if hit else 5.0) * (1 - t))
			g.stroke(base, elbow, g.ink, w, w + 1)
			g.stroke(elbow, end, g.body, w + 1, 1)
			g.stroke(base, elbow, g.body, w, w)
			g.stroke(base, end, g.light, w, 1)
			g.stroke(base + edge, end, g.hot, 2, 1)
			g.stroke(elbow, end - edge, g.trim)
		g.glint(end, roundi(3.5 - t * 3), g.accent)
	g.sparks(p, g.d, t, 12 if hit else 6, 27 if hit else 15)
	if t < 0.51:
		g.oval(p, 4, 4, g.ink)
		g.oval(p, 3, 3, g.trim)
		g.oval(p, 2, 2, g.shade)
		g.flare(p, roundi((8 if hit else 4) * (1 - 2 * t)))


# 防御的徽记保持直立。两翼、阵壁与铆钉的运动仍取弹道方向。
static func _aegis(g: Grid, hit: bool, t: float) -> void:
	var u := _out(t)
	var p := Vector2.DOWN * (3.0 - 4.0 * u) if hit else g.d * (u * 7.0)
	for s: int in [-1, 1]:
		for i in 3:
			var age := t - i * 0.055
			if age < 0 or age > 0.75: continue
			var wing := Vector2(s, 0)
			var root := p + wing * (8.0 if hit else 2.0) + Vector2.DOWN * (i * 3 - 1)
			var tip := root + wing * ((9 + (9 if hit else 6) * _out(age * 1.4)) - 2 * i) + Vector2.UP * (7 - 2 * i + age * 5)
			root = root.lerp(tip, smoothstep(0.27, 0.76, age))
			var w := roundi(5.0 - age * 5)
			g.stroke(root + Vector2.DOWN, tip + Vector2.DOWN, g.ink, w, 1)
			g.stroke(root, tip, g.trim, w, 1)
			g.stroke(root + Vector2.UP, tip, g.hot, maxi(1, w - 2), 1)
		g.glint(p + Vector2(s * ((16 if hit else 10) + u * 10), -10), roundi(4 - t * 4), g.accent)
	g.sparks(p, g.d, t, 10, 22 if hit else 15, TAU, -6)
	if not hit:
		var r := roundi(7 * (1.0 - t * t))
		g.gem(p, r, g.ink)
		g.gem(p, r - 1, g.trim)
		g.gem(p, r - 2, g.body)
		g.glint(p, r, g.hot)
		return
	# 盾牌中缝分出明暗两个釉面，扫光越过金边后从底尖开始解体。
	var size := 0.62 + 0.38 * _out(minf(1, t * 6))
	var top := roundi(-11 * size)
	var bottom := roundi(12 * size)
	var shine := roundi(-14 + t * 48)
	for y in range(top, bottom + 1):
		if y > bottom - 27 * smoothstep(0.58, 0.93, t): continue
		var h := y / size
		var w := roundi(size * minf(10.0, minf(2 + (h + 11) * 2.6, (12.5 - h) * 1.15)))
		var at := p + Vector2(0, y)
		g.box(at - Vector2(w + 1, 0), 2 * w + 3, 1, g.ink)
		g.box(at - Vector2(w, 0), 2 * w + 1, 1, g.hot if y == shine or y == top else g.trim)
		if w < 4 or y == top: continue
		g.box(at - Vector2(w - 2, 0), 2 * w - 3, 1, g.ink)
		g.box(at - Vector2(w - 3, 0), w - 2, 1, g.light if y <= -5 or y == shine else g.body)
		g.box(at + Vector2.RIGHT, w - 3, 1, g.body if y == shine else g.shade)
	if t < 0.65:
		g.gem(p, 5, g.ink)
		g.gem(p, 4, g.trim)
		g.glint(p, 6, g.hot)
	g.flare(p, roundi(8 - 34 * t))
	g.glint(p + Vector2(-8, -7), roundi(5 * sin(PI * t)), g.hot)


static func _hex(g: Grid, p: Vector2, r: int, age: float) -> void:
	if r < 2: return
	var h := roundi(r * 0.85)
	for y in range(-r, r + 1):
		var x := mini(h, roundi((r - absi(y)) * 1.73))
		var at := p + Vector2(0, y)
		var edge := g.hot if y < 0 else g.light
		if age > 0.42:
			g.dot(at + Vector2(x, 0), edge)
			g.dot(at - Vector2(x, 0), g.body)
			if absi(y) > r * 0.5:
				g.dot(at + Vector2(x + 1, 0), edge)
				g.dot(at - Vector2(x + 1, 0), g.body)
			continue
		g.box(at - Vector2(x, 0), x * 2 + 1, 1, g.shade)
		g.box(at - Vector2(x, 0), x + 1, 1, g.body if y >= 0 else g.light)
		g.dot(at + Vector2(x, 0), edge)
		g.dot(at - Vector2(x, 0), edge)
		if age < 0.09 and x > 1: g.box(at - Vector2(x - 1, 0), x * 2 - 1, 1, g.hot)


static func _hive(g: Grid, hit: bool, t: float) -> void:
	var u := _out(t)
	var center := Vector2.ZERO if hit else g.d * (6.0 * u)
	var r := 6 if hit else 4
	for i in 6:
		var age := t - (0.07 + (i % 2) * 0.07 if hit else i * 0.022)
		if age < 0.0: continue
		var ray := Vector2.from_angle(i * PI / 3.0 + (0.0 if hit else g.d.angle() + u * 0.54))
		var spread := _out(minf(age * 4.5, 1.0)) if hit else 1.4 - minf(0.64, u)
		var dist := (12 if hit else 10) * spread + 9 * smoothstep(0.4, 0.77, age)
		var size := roundi(r * (1.0 - smoothstep(0.5, 0.80, age)))
		var at := center + ray * dist
		_hex(g, at, size, age)
		g.glint(at + ray * (size + 1), roundi(3.4 - 3.3 * age), g.accent)
	if t < 0.76:
		_hex(g, center, roundi((r + 1) * (1 - smoothstep(0.36, 0.76, t))), t)
		g.gem(center, roundi(3 - 4 * t), g.trim)
		g.glint(center, roundi(5 - 7 * t), g.hot)
	g.sparks(center, g.d, t, 8, 23 if hit else 15)


static func _tower(g: Grid, p: Vector2, half: int, rise: int, banner: bool) -> void:
	var roof := p + Vector2.UP * rise
	g.box(roof - Vector2(half + 1, 1), 2 * half + 3, rise + 2, g.ink)
	g.box(roof - Vector2(half, 0), 2 * half + 1, rise, g.shade)
	g.box(roof - Vector2(half, 0), half + 2, rise, g.body)
	for y in range(4, rise, 4):
		g.box(roof + Vector2(-half, y), half * 2 + 1, 1, g.ink)
		g.box(roof + Vector2(-2 if y % 8 == 0 else 2, y - 3), 1, 3, g.shade)
	g.box(roof - Vector2(half + 1, 0), half * 2 + 3, 2, g.light)
	for i in range(-1, 2):
		var corner := roof + Vector2(i * half - 1, -3)
		g.box(corner - Vector2.ONE, 5, 4, g.ink)
		g.box(corner, 3, 3, g.body)
		g.box(corner, 3, 1, g.hot)
	if banner and rise > 7:
		g.box(roof + Vector2(-2, 2), 5, 6, g.trim)
		g.gem(roof + Vector2(0, 7), 2, g.trim)
		g.glint(roof + Vector2(0, 5), 2, g.hot)


static func _fort(g: Grid, hit: bool, t: float) -> void:
	var u := _out(t)
	if not hit:
		for s: int in [-1, 1]:
			var along := g.n * s
			var p := along * (10 - 8 * _out(minf(1.0, 3.0 * t)) + 10 * t * t)
			var tip := p + g.d * (9 + u * 3) + along * 5
			if t < 0.8:
				var w := roundi(6 - t * 5)
				for end: Vector2 in [tip, p - g.d * 8 + along * 6]:
					g.stroke(p, end, g.ink, w + 2, 3)
					g.stroke(p, end, g.body, w, 2)
					g.stroke(p + along, end, g.hot)
					g.stroke(p - along, end - along * 2, g.shade)
				g.dot(p, g.trim, 3)
				g.dot(p, g.hot)
			g.glint(tip, roundi(4 - 4 * t), g.accent)
		g.glint(Vector2.ZERO, roundi(9 - absf(t - 0.29) * 27), g.trim)
	else:
		for i: int in [-1, 1, 0]:
			var age := t - absi(i) * 0.085
			if age < 0 or age > 0.81: continue
			var rise := roundi((18 - absi(i) * 5) * (0.42 + 0.58 * _out(minf(1, 5 * age))) * (1 - smoothstep(0.48, 0.82, age)))
			if rise > 1: _tower(g, Vector2(i * 9, 9), 4 if i == 0 else 3, rise, i == 0)
		if t < 0.8:
			var x := roundi(9 + 9 * u)
			g.box(Vector2(-x, 9), x * 2 + 1, 3, g.ink)
			g.box(Vector2(-x, 9), x * 2 + 1, 1, g.hot)
			g.glint(Vector2(-x, 9), 3, g.trim)
			g.glint(Vector2(x, 9), 3, g.trim)
		g.glint(Vector2(0, -10), roundi(8 - t * 12), g.hot)
	g.sparks(Vector2.ZERO, g.d, t, 12, 23 if hit else 16, TAU, 4)


static func _plus(g: Grid, p: Vector2, r: int) -> void:
	if r < 1: return
	var w := floori(r * 0.35)
	for i in mini(4, w + 1):
		var color := g.ink if i == 0 else (g.body if i == 1 else g.hot)
		if r <= 4: color = g.hot if i > 0 else g.light
		g.box(p - Vector2(r - i, w - i), 2 * (r - i) + 1, 2 * (w - i) + 1, color)
		g.box(p - Vector2(w - i, r - i), 2 * (w - i) + 1, 2 * (r - i) + 1, color)


static func _leaf(g: Grid, root: Vector2, tip: Vector2, width: int) -> void:
	var normal := root.direction_to(tip).orthogonal()
	var center := root.lerp(tip, 0.58)
	g.stroke(root, center, g.ink, 1, width + 1)
	g.stroke(center, tip, g.ink, width + 1, 1)
	g.stroke(root, center, g.body, 1, width)
	g.stroke(center, tip, g.body, width, 1)
	g.stroke(root, center + normal, g.light, 1, maxi(1, width - 2))
	g.stroke(center + normal, tip, g.light, maxi(1, width - 2), 1)
	g.stroke(root, center, g.hot)


static func _bloom(g: Grid, hit: bool, t: float) -> void:
	var u := _out(t)
	var p := Vector2.UP * (u * 8 - 3) if hit else g.d * (10 * u - 1)
	var scale := 1.0 if hit else 0.70
	for s: int in [-1, 1]:
		var root := Vector2(0, 12 * scale - t * 5)
		for i in 3:
			var age := t - 0.067 * i
			if age < 0 or age >= 0.78: continue
			var k := _out(minf(1, 4 * age))
			var rise := smoothstep(0.36, 0.8, age)
			var base := root + Vector2(s * (6 * i), -i * (i + 1)) * scale
			var end := base + Vector2(s * (8 - 2 * i), -(3 + 6 * i)) * scale
			var tip := base.lerp(end, 0.38 + 0.62 * k) + Vector2(s * 3, -5) * rise
			_leaf(g, base.lerp(tip, rise), tip, roundi((6 - i) * scale * (1 - rise)) + 1)
			root += Vector2.UP * rise * 2
		var mote := Vector2(s * (10 + 9 * u), 6 - 22 * u + s * 5)
		_plus(g, mote, roundi(4.2 * sin((0.1 + 0.9 * t) * PI)))
	g.sparks(Vector2.ZERO, g.d, t, 11 if hit else 7, 21 * scale, TAU, -8)
	if hit:
		var r := roundi((7 + 4 * _out(minf(t * 6, 1))) * (1 - smoothstep(0.47, 0.88, t)))
		_plus(g, p, r)
		g.glint(p + Vector2(3, -8), roundi(4.2 * sin(PI * t)), g.trim)
	else:
		g.gem(p, roundi(6 * (1 - t)), g.shade)
		g.glint(p, roundi(7 * (1 - t)), g.trim)
	g.flare(p, roundi(6 - t * 25))


# 上面两瓣之间留出凹口，左上角保留高光。横行长度随心跳一起变化。
static func _heart_icon(g: Grid, p: Vector2, r: int) -> void:
	if r <= 0: return
	if r < 3:
		g.gem(p, r, g.light)
		return
	var peak := roundi(r * 0.73)
	for y in range(-peak, r):
		var h := float(y) / r
		var w := mini(r, roundi((1.0 - h) * r))
		if h < -0.4: w -= roundi((-0.4 - h) * r)
		var notch := maxi(0, roundi((-0.38 - h) * r))
		for s: int in [-1, 1]:
			var a := p + Vector2(notch * s, y)
			var b := p + Vector2(w * s, y)
			g.stroke(a, b, g.ink)
			if y == -peak or w - notch < 2: continue
			g.stroke(a + Vector2(s if notch > 0 else 0, 0), b - Vector2(s, 0), g.shade if s > 0 or y > 2 else g.body)
			if w - notch > 4: g.stroke(a + Vector2(s if notch > 0 else 0, 0), b - Vector2(3 * s, 0), g.light if y < -peak + 3 else g.body)
	g.glint(p + Vector2(-r * 0.52, -r * 0.36), maxi(1, roundi(r * 0.3)), g.hot)


static func _heart(g: Grid, hit: bool, t: float) -> void:
	var u := _out(t)
	var p := Vector2.UP * (u * 6 - 1) if hit else g.d * 8 * u
	var beat := 0.78 + 0.29 * sin(minf(t * 5, PI * 0.5)) + 0.12 * sin(t * 6 * PI)
	for s: int in [-1, 1]:
		# 横向施法也让两颗小心分居主心两侧，避免三颗叠成一团。
		var at := Vector2(s * (8 + (10 if hit else 6) * u), 7 + s * 5 - 14 * u)
		if not hit: at += p * 0.5
		if t < 0.82: _heart_icon(g, at, roundi(5 * sin(PI * (0.22 + t * 0.91))))
		g.glint(at + Vector2(1, -4), roundi(3 * sin(t * PI)), g.accent)
	g.sparks(Vector2.ZERO, g.d, t, 9, 22 if hit else 14, TAU, -9)
	_heart_icon(g, p, roundi((10 if hit else 6) * beat * (1 - smoothstep(0.46, 0.87, t))))
	if hit and t < 0.71:
		var span := 10 + 13 * u
		var pulse := PackedVector2Array([Vector2(-span, 1), Vector2(-5, 1), Vector2(-3, -2), Vector2(-1, 5), Vector2(2, -4), Vector2(4, 1), Vector2(span, 1)])
		for layer in 2:
			for i in range(1, pulse.size()):
				g.stroke(p + pulse[i - 1], p + pulse[i], g.shade if layer == 0 else g.hot, 3 if layer == 0 else 1)
	g.flare(p, roundi(6 - t * 29))


static func _drop(g: Grid, p: Vector2, r: int) -> void:
	if r <= 0: return
	g.stroke(p, p + Vector2.UP * (r * 2), g.body, 2 * r, 1)
	g.oval(p, r, r, g.body)
	g.oval(p + Vector2.LEFT, r - 1, r - 1, g.light)
	g.dot(p + Vector2(-1, -1), g.hot)


static func _dew(g: Grid, hit: bool, t: float) -> void:
	var u := _out(t)
	g.sparks(Vector2.ZERO, g.d, t, 9, 19 if hit else 14, TAU, -9.0)
	if not hit:
		var p := g.d * (u * 7)
		var axis := Vector2.LEFT.rotated(0.42 + u * 0.6)
		_sickle(g, p, axis, 10.5, -2.2 + 3 * t * t, 1.86, 6.3 * (1 - t * t))
		g.glint(p - axis * 5, roundi(6 - t * 6), g.trim)
		_drop(g, p + Vector2.UP * (10 * u - 5), roundi(4 * (1 - t)))
		return
	for i in 2:
		var age := t - i * 0.16
		if age < 0 or age >= 0.75: continue
		var p := Vector2.DOWN * (10 - age * 25)
		var r := 9 + 12 * _out(age)
		var span := 3.28 - 3.94 * age
		for s: int in [-1, 1]:
			g.arc(p, Vector2.RIGHT * s, r, r * 0.31, -span * 0.5, span, g.shade, 3, g.light if i == 0 else g.trim)
			g.glint(p + Vector2(r * s, 0), roundi(4 - 4 * age), g.hot)
	for i in range(-2, 3):
		var age := t - absi(i) * 0.097
		if age < 0: continue
		var p := Vector2(i * 7, -19 + 29 * minf(1, age * 2.3))
		if age < 0.44:
			g.stroke(p, p + Vector2.UP * 8, g.light if i % 2 == 0 else g.trim)
			_drop(g, p, 3 if i == 0 else 2)
		else:
			g.glint(p - Vector2.DOWN * (age - 0.44) * 24, roundi(5 - (age - 0.44) * 14), g.accent)
	_plus(g, Vector2.UP * (6 * u), roundi(7.5 * (1 - smoothstep(0.48, 0.88, t))))
	g.flare(Vector2.ZERO, roundi(7 - t * 22))


# 星核在明亮尖芒之间塌成暗心。椭圆分两段绘制，让近侧星带从暗心前方掠过。
static func _void_star(g: Grid, hit: bool, t: float) -> void:
	var u := _out(t)
	var p := Vector2.ZERO if hit else g.d * (6 * u)
	var fall := 1 - smoothstep(0.34, 0.86, t)
	var r := roundi((5 + 6 * _out(minf(t * 4, 1))) * fall)
	var orbit := Vector2.RIGHT.rotated(-0.65 + 0.46 * u)
	g.sparks(p, g.d, t, 14 if hit else 8, 28 if hit else 17)
	if hit and r > 0:
		g.arc(p, orbit, 2 * r, r * 0.68, PI, PI, g.body, 3, g.hot)
	for i in 4:
		var axis := Vector2.UP.rotated(i * PI * 0.5 + (0.34 * (u - 0.6) if hit else u * 1.65))
		var length := (r * 1.5 + 4) if hit else (14.0 - t * t * 7)
		var tip := p + axis * length * (0.78 if i % 2 == 1 else 1.0)
		var w := roundi((11 if hit else 8) * fall)
		if w > 0:
			g.stroke(p, tip, g.shade, w + 2, 1)
			g.stroke(p, tip, g.body, w, 1)
			g.stroke(p, tip, g.light, maxi(1, w - 3), 1)
			g.stroke(p, tip, g.hot, maxi(1, w - 6), 1)
		var satellite := p + axis.rotated(0.78) * ((11 + u * 9) if hit else (14 - u * 3))
		var size := roundi((3 if hit else 2) * (1 - t * t))
		if size > 0:
			g.gem(satellite, size + 1, g.shade)
			g.gem(satellite, size, g.accent)
			g.dot(satellite, g.hot)
	if not hit:
		g.gem(p, roundi(6 * fall), g.shade)
		g.glint(p, roundi(7 * fall), g.hot)
		return
	if r > 0:
		g.oval(p, r, r, g.light)
		g.oval(p, r - 1, r - 1, g.hot)
		g.oval(p + Vector2.UP, r - 2, r - 2, g.ink)
		g.arc(p, orbit, r * 2, r * 0.68, 0, PI, g.body, 4, g.light, 2)
		g.arc(p, orbit, r * 2, r * 0.68, 0.05, PI - 0.25, g.hot)
		g.glint(p + orbit * (r * 2), roundi(5 * fall), g.accent)
		g.glint(p - orbit * (r * 2), roundi(4 * fall), g.accent)
	g.flare(p, roundi(10 - t * 43))
	g.glint(p, roundi(7 - absf(t - 0.74) * 31), g.hot)


static func _bolt(g: Grid, start: Vector2, end: Vector2, bend: Vector2, width: int) -> void:
	var a := start.lerp(end, 0.54) + bend
	var b := start.lerp(end, 0.45) - bend * 0.4
	for i in 3:
		var w := maxi(1, width - 2 * i)
		var color := g.shade if i == 0 else (g.light if i == 1 else g.hot)
		g.stroke(start, a, color, w)
		g.stroke(a, b, color, w)
		g.stroke(b, end, color, w, 1)


static func _thunder(g: Grid, hit: bool, t: float) -> void:
	var u := _out(t)
	var p := Vector2.ZERO if hit else g.d * u * 8
	var tick := floori(t * 11)
	g.sparks(p, g.d, t, 17 if hit else 8, 27 if hit else 14)
	for i in (6 if hit else 4):
		var age := t + (i % 3) * 0.075
		if age > 0.75: continue
		var ray := g.d.rotated(i * TAU / (6 if hit else 4) + 0.15 * sin(tick + i))
		var side := Vector2(-ray.y, ray.x)
		var tip := p + ray * (8 + (13 if hit else 6) * u)
		var start := p.lerp(tip, smoothstep(0.3, 0.8, age))
		var bend := side * (3 + 2 * sin(i + tick * 3)) * (1 - age)
		_bolt(g, start, tip, bend, 4 if age < 0.36 else 2)
		if hit and t < 0.4:
			var branch := p.lerp(tip, 0.52) + bend
			g.stroke(branch, branch + ray * 3 - side * 6, g.trim)
		g.glint(tip, roundi(3 - age * 3), g.accent)
	if hit and t < 0.69:
		var flicker := 2 if tick in [0, 1, 4] else 0
		var top := Vector2(11 - tick % 3 * 2, -27 + 19 * t * t)
		var bottom := Vector2(-9, 23 - 17 * t * t)
		_bolt(g, top, p, Vector2(-9 + tick % 3, -1), roundi(6 - t * 6) + flicker)
		_bolt(g, p, bottom, Vector2(8 - tick % 3, 1), roundi(5 - t * 5) + flicker)
		for s: int in [-1, 1]:
			g.stroke(Vector2.ZERO, Vector2(s * (19 - 20 * t), -s * 3), g.trim, 3, 1)
	if not hit and t < 0.78:
		var r := roundi(6 - 5 * t)
		g.oval(p, r, r, g.shade)
		g.arc(p, g.d, r, r, tick * 0.42, 4.6, g.trim)
		_bolt(g, p + Vector2(3, -5), p + Vector2(-3, 5), Vector2(-3, 0), 3)
	g.flare(p, roundi((8 if hit else 5) - t * 24))


static func _petal(g: Grid, root: Vector2, tip: Vector2, bend: Vector2, w: int) -> void:
	var knee := root.lerp(tip, 0.44) + bend
	g.stroke(root, knee, g.shade, 2, w + 1)
	g.stroke(knee, tip, g.shade, w + 1, 1)
	g.stroke(root, knee, g.body, 2, w)
	g.stroke(knee, tip, g.body, w, 1)
	g.stroke(root, knee, g.light, 1, maxi(w - 3, 1))
	g.stroke(knee, tip.lerp(knee, 0.4), g.light, maxi(w - 3, 1), 1)
	g.stroke(root, knee, g.trim, 2, 1)


static func _lotus(g: Grid, hit: bool, t: float) -> void:
	var u := _out(t)
	var p := Vector2.DOWN * (6 - 6 * u) if hit else g.d * 7 * u
	var spread := smoothstep(0.24, 0.91, t)
	if hit:
		for s: int in [-1, 1]:
			var angle := -1.54 + t * PI
			var length := 3.04 - t * 4
			if length > 0:
				g.arc(p + Vector2.DOWN * 5, Vector2.RIGHT * s, 14 + u * 10, 5 + u * 3, angle, length, g.shade, 3, g.trim)
		for i: int in [-2, 2, -1, 1, 0]:
			var ray := Vector2.UP.rotated(i * (0.44 + 0.21 * u))
			var tip := p + ray * (13 + 14 * _out(minf(t * 3.6, 1)) - absi(i) * 2)
			var bend := Vector2(signi(i) * 1.5 + sin(t * 12 + i) * 2, 2)
			var width := roundi((10 - absi(i)) * (1 - spread))
			if width > 1:
				_petal(g, p.lerp(tip, spread), tip, bend, width)
			g.glint(tip + Vector2(1, -2), roundi(3.2 * (1 - t)), g.accent)
	else:
		for i in 3:
			var ray := g.d.rotated(u * 2.3 + TAU * i / 3)
			var tip := p + ray * 12
			var bend := ray.orthogonal() * (4.5 - 3 * t)
			if t < 0.85: _petal(g, p.lerp(tip, spread), tip, bend, roundi(7 - 6 * t))
			g.glint(tip, roundi(3 - t * 3), g.trim)
	g.sparks(p, Vector2.UP if hit else g.d, t, 16 if hit else 8, 25 if hit else 14, 4.2 if hit else TAU, -5)
	g.flare(p, roundi((10 if hit else 5) - t * 17))
