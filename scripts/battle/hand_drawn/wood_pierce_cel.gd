extends RefCounted
const Surface = preload("res://scripts/battle/hand_drawn/derived_cel_surface.gd")
const PAL := [Color("17362d"),Color("357a37"),Color("99ce42"),Color("f0ed9a")]

static func draw(c: CanvasItem, points: PackedVector2Array, progress: float, elapsed: float, delay: float, sequence: int) -> void:
	var surface := build(points, progress, elapsed, delay, sequence)
	if surface != null: surface.paint(c)


static func build(points: PackedVector2Array, progress: float, elapsed: float, delay: float, sequence: int) -> Surface:
	var age := elapsed-delay
	if points.size()<2 or elapsed<=0 or age>=.70: return null
	var delta := points[-1]-points[0]
	var dist := delta.length()
	var dir := delta.normalized()
	var edge := minf(49.5/maxf(.001,absf(dir.x)),68/maxf(.001,absf(dir.y)))
	var hit := maxf(1,dist-edge)
	var reach := hit*pow(clampf(progress,0,1),2.65)+(edge+27)*smoothstep(0,.095,age)
	var retreat := smoothstep(.14,.49,age)
	var hand := -1.0 if sequence%2 else 1.0
	var s := Surface.new(points[0],dir)
	# 主根在后，抬升的脊与下扎的刺形成穿排的扭转木质体。
	for segment: int in 3:
		var lo := segment/3.0+retreat*.045
		var hi := (segment+1)/3.0-retreat*.09
		var line := PackedVector3Array()
		var widths := PackedFloat32Array()
		for i: int in 22:
			var u := lerpf(lo,hi,i/21.0)
			line.append(Vector3(reach*u,hand*sin(u*7.3)*11*sin(PI*u),sin(PI*u)*16*(1-retreat)))
			widths.append(maxf(.01,(13*(1-u)+6*sin(PI*u))*(1-retreat)*smoothstep(0,.25,progress)))
		s.tube(line,widths,PAL,1.6,.65+segment*.31,age<.18)
	for j: int in 4:
		var u := .27+j*.167
		var x := reach*u
		var branch := smoothstep(.14+j*.12,.40+j*.12,progress)*(1-retreat)
		var sign_y := hand*(-1 if j%2 else 1)
		var line := PackedVector3Array()
		var widths := PackedFloat32Array()
		for i: int in 17:
			var t := i/16.0
			# 刺尖向前回扣，根粗而肩部突然缩颈。
			line.append(Vector3(x+branch*(23*t-10*sin(PI*t)),sign_y*branch*(29*sin(t*1.9)),branch*(9+24*t-15*t*t)))
			widths.append(maxf(.01,branch*(7+3*sin(PI*t))*pow(1-t,.72)))
		s.tube(line,widths,PAL,1.1,-sign_y*.6)
	# 飞叶是弯曲叶面，离茎后独自翻转，不把整根荆藤缩走。
	if age>0:
		for j: int in 5:
			var t := age-.018*j
			if t<0 or t>.44: continue
			var line := PackedVector3Array()
			var widths := PackedFloat32Array()
			for i: int in 12:
				var u := i/11.0
				line.append(Vector3(hit+sin(j*2.7)*t*110+u*22,cos(j*2.7)*t*85+sin(PI*u)*8,12+65*t-140*t*t+u*8))
				widths.append(sin(PI*u)*(5+j%2)* (1-smoothstep(.23,.44,t)))
			s.tube(line,widths,PAL,.45,j+age*8,false)
	s.finish()
	s.add_flecks(points[-1]-dir*edge,age,PAL,4)
	return s
