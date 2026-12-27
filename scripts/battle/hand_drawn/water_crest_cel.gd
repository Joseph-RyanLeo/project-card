extends RefCounted
const Surface = preload("res://scripts/battle/hand_drawn/derived_cel_surface.gd")
const PAL := [Color("123b80"),Color("087fce"),Color("39dce3"),Color("e8ffff")]

static func draw(c: CanvasItem, points: PackedVector2Array, progress: float, elapsed: float, delay: float, sequence: int) -> void:
	var surface := build(points, progress, elapsed, delay, sequence)
	if surface != null: surface.paint(c)


static func build(points: PackedVector2Array, progress: float, elapsed: float, delay: float, sequence: int) -> Surface:
	var age := elapsed-delay
	if points.size()<2 or elapsed<=0 or age>=.54: return null
	var axis := points[0].direction_to(points[-1])
	var head := Surface.sample(points,progress) if age<0 else points[-1]
	var s := Surface.new(head,axis)
	var open := smoothstep(0,.22,progress)
	var spread := 1-pow(1-clampf(age/.31,0,1),2.4)
	var phase := sequence*.71
	# 宽浪腹朝前翻过浪底，两个回钩不等长；缺口分别在命中后 65、110ms 咬开。
	for wing: int in 2:
		var hand := -1.0 if wing==0 else 1.0
		for part: int in 3:
			var lo: float = [0.0,.39,.73][part]
			var hi: float = [.39,.73,1.0][part]
			var cut := smoothstep(.065+part*.041,.34+part*.038,age)
			lo+=cut*(.12 if part==1 else .065)
			hi-=cut*(.16 if part==1 else .09)
			var line := PackedVector3Array()
			var widths := PackedFloat32Array()
			for i: int in 23:
				var u := lerpf(lo,hi,i/22.0)
				var a := -.40+u*(3.84 if wing==0 else 3.27)
				var r := (22+16*spread)*(1-.48*pow(u,2.2))
				var curl := Vector3(cos(a)*r-17+spread*14,hand*sin(a)*r*(1.02+.17*wing),sin(u*PI)*(15+12*spread)+5*sin(a*2+phase))
				line.append(curl*open+Vector3(7*cut,hand*12*cut,3*cut))
				var notch := 1-.60*exp(-pow((u-.57)/.065,2))
				var width := (10+5*sin(u*PI))*pow(maxf(0,sin(u*PI)),.57)*notch*open*(1-cut)
				widths.append(maxf(.015,width))
			s.tube(line,widths,PAL,1.25,hand*(.35+spread*1.3),age<.19)
	s.finish()
	if age>0: s.add_flecks(head,age,PAL,7)
	return s
