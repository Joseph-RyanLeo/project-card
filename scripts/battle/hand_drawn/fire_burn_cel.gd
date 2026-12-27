extends RefCounted
const Surface = preload("res://scripts/battle/hand_drawn/derived_cel_surface.gd")
const PAL := [Color("7d2030"),Color("e6491c"),Color("ffac35"),Color("fff0ac")]

static func draw(c: CanvasItem, rect: Rect2, elapsed: float, pulse: float, finisher: bool, back: bool) -> void:
	if not rect.has_area() or elapsed<0: return
	# 前后层沿用调用方同一 elapsed/pulse；卡面仍为原生 99×136 比例。
	c.draw_set_transform(Vector2(rect.get_center().x,rect.end.y),0,rect.size/Vector2(99,136))
	var s := Surface.new(Vector2.ZERO)
	var heat := clampf(pulse,0,1)*(1.7 if finisher else .65)
	var appear := smoothstep(0,.12,elapsed)
	for j: int in (3 if back else 2):
		var seed: float = j*2.3+(0 if back else 1.7)
		var cycle := fposmod(elapsed/(.83+j*.19)+j*.31,1.0)
		var lift := sin(PI*cycle)
		var root_x: float = [-43,44,12][j] if back else [-47,46][j]
		var h := (67+32*lift+heat*35) if back else (14+8*lift+heat*10)
		var width := (15+5*lift+heat*3) if back else (6+2*lift+heat*2)
		for part: int in 2:
			var split := smoothstep(.50,.96,cycle)
			var lo := .0 if part==0 else .73+split*.06
			var hi := .73-split*.13 if part==0 else 1.0
			var line := PackedVector3Array()
			var widths := PackedFloat32Array()
			for i: int in 24:
				var u := lerpf(lo,hi,i/23.0)
				var sway := sin(seed+elapsed*4.3-u*6)*u*13+sin(u*9+seed)*u*7
				var hook := sin(u*PI*1.8)*u*12
				line.append(Vector3(root_x+sway+hook,-u*h-(part*split*12),sin(u*PI)*12+cos(seed)*u*9))
				var shoulder := .55+.75*sin(PI*pow(u,.7))
				var bite := 1-.66*exp(-pow((u-(.47+.05*sin(seed+elapsed*3)))/.075,2))
				var w := width*pow(1-u,.64)*shoulder*bite*appear
				if part==1: w*=1-smoothstep(.63,1,cycle)
				widths.append(maxf(.01,w))
			s.tube(line,widths,PAL,.9,sin(seed+elapsed*2)*.7,back or heat>.1)
	s.finish()
	if not back:
		var tick_age := (1-clampf(pulse,0,1))*.28
		if pulse>0: s.add_flecks(Vector2(0,-41),tick_age,PAL,7 if finisher else 4)
	s.paint(c)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
