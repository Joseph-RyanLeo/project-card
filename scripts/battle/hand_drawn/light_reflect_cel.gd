extends RefCounted
const Surface = preload("res://scripts/battle/hand_drawn/derived_cel_surface.gd")
const PAL := [Color("8c4c19"),Color("db9c24"),Color("ffe274"),Color("fffbe0")]

static func draw(c: CanvasItem, points: PackedVector2Array, progress: float, elapsed: float, delay: float, sequence: int) -> void:
	var surface := build(points, progress, elapsed, delay, sequence)
	if surface != null: surface.paint(c)


static func build(points: PackedVector2Array, progress: float, elapsed: float, delay: float, sequence: int) -> Surface:
	var age := elapsed-delay
	if points.size()<2 or elapsed<=0 or age>=.51: return null
	var dir := points[0].direction_to(points[-1])
	if dir.is_zero_approx(): dir=Vector2.RIGHT
	var hand := -1 if sequence%2 else 1
	var s := Surface.new(Vector2.ZERO)
	var drain := smoothstep(.015,.24,age)
	# 入口薄、偏折肩部骤宽、出口收锋；折点在三维上升起，前后棱面交替遮挡。
	for part: int in 3:
		var lo := maxf(part/3.0,progress-.66)+drain*.15
		var hi := minf((part+1)/3.0,progress)-drain*.05
		if lo>=hi: continue
		var line := PackedVector3Array()
		var widths := PackedFloat32Array()
		for i: int in 21:
			var u := lerpf(lo,hi,i/20.0)
			var fold := sin(PI*u)*sin(PI*u*2.0)
			var at := Surface.sample(points,u)+dir.orthogonal()*fold*hand*17
			line.append(Vector3(at.x,at.y,absf(fold)*18))
			var belly := 1+1.3*exp(-pow((u-.39)/.12,2))
			widths.append(maxf(.01,5.4*belly*sin(PI*clampf((u-progress+.66)/.66,0,1))*(1-drain)))
		s.tube(line,widths,PAL,.85,hand*(.5+part*.7),age<.11)
	# 三棱晶在起点折出，不沿整束复制菱形；命中后只剩两片金色裂面。
	var at := points[0] if age<0 else points[-1]
	var power := smoothstep(0,.07,elapsed)*(1-smoothstep(.0,.28,age))
	for j: int in 2:
		var a := j*2.1+.3
		var line := PackedVector3Array()
		var widths := PackedFloat32Array()
		for i: int in 14:
			var u := i/13.0
			var p := at+Vector2(cos(a),sin(a))*(u-.5)*38*power
			line.append(Vector3(p.x,p.y,sin(PI*u)*14*power))
			widths.append(pow(sin(PI*u),1.5)*8*power)
		s.tube(line,widths,PAL,.8,j+.4)
	s.finish()
	s.add_flecks(points[-1],age,PAL,5)
	return s
