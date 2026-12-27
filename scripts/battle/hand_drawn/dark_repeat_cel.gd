extends RefCounted
const Surface = preload("res://scripts/battle/hand_drawn/derived_cel_surface.gd")
const PAL := [Color("211032"),Color("62379f"),Color("b582e5"),Color("ead5ff")]

static func draw(c: CanvasItem, points: PackedVector2Array, progress: float, elapsed: float, delay: float, sequence: int) -> void:
	var surface := build(points, progress, elapsed, delay, sequence)
	if surface != null: surface.paint(c)


static func build(points: PackedVector2Array, progress: float, elapsed: float, delay: float, sequence: int) -> Surface:
	var age := elapsed-delay
	if points.is_empty() or elapsed<=0 or age>=.48: return null
	# 每个真实追加事件只画一笔。序号改变锁定卡心周围的错位入刀，不自行再触发三击。
	var slot := posmod(sequence,3)
	var tilt: float = [-.58,.76,-1.21][slot]
	var axis := Vector2.from_angle(tilt)
	var s := Surface.new(points[-1],axis)
	var swing := smoothstep(0,.88,progress)
	var recoil := smoothstep(.015,.23,age)
	for part: int in 3:
		var tear := smoothstep(.048+part*.037,.29+part*.037,age)
		var lo: float = [0.0,.43,.78][part]+tear*.09
		var hi: float = [.43,.78,1.0][part]-tear*.09
		var line := PackedVector3Array()
		var widths := PackedFloat32Array()
		for i: int in 25:
			var u := lerpf(lo,hi,i/24.0)
			var a := -2.38+u*4.55+(1-swing)*.58
			var r := 40-18*pow(u,4)
			# 长背弧越过卡心，短锋回扣成钩。Z 高度让背刃从前锋下穿过。
			line.append(Vector3(cos(a)*r+9*recoil,sin(a)*r*.67+(slot-1)*6,sin(u*PI*1.6)*19+part*tear*8))
			var belly := pow(maxf(0,sin(PI*u)),.55)*(5+12*exp(-pow((u-.61)/.23,2)))
			var notch := 1-.72*exp(-pow((u-.77)/.045,2))
			widths.append(maxf(.01,belly*notch*swing*(1-tear)))
		s.tube(line,widths,PAL,1.1,-.4+u_sign(slot)*recoil,age<.12)
	s.finish()
	s.add_flecks(points[-1],age,PAL,4)
	return s

static func u_sign(slot: int) -> float:
	return -1.0 if slot==1 else 1.0
