extends RefCounted

## 第九款持续遗物。硬边色块按原卡局部像素对齐，时间只取战斗秒；绘制不修改结算。
const Signs = preload("res://scripts/battle/hand_drawn/keyword_signs.gd")
const GOLD := [Color("261c2f"), Color("725034"), Color("c89752"), Color("f2d58d"), Color("fff3c6")]
const SILVER := [Color("182336"), Color("354b61"), Color("71909e"), Color("b7d4ce"), Color("ecf5d8")]
const AMETHYST := [Color("25182f"), Color("5a387a"), Color("9a67bd"), Color("deb0e2"), Color("fff0d4")]
const NIGHT := [Color("101828"), Color("26324a"), Color("455069"), Color("737b99"), Color("c6b4d7")]
const ICE := [Color("172b3e"), Color("2c5368"), Color("438e9b"), Color("8ed6cf"), Color("d8f7dc")]
static var _clip_region := Rect2() # 仅在本次遮蔽绘制中裁切所有几何，逐次重设，不保存演出状态


static func draw(c: CanvasItem, key: StringName, seconds: float, ctx: Dictionary, release: float) -> void:
	if seconds < 0.0 or release >= 1.0: return
	var t := floorf(seconds * 30.0) / 30.0
	var r := clampf(release, 0.0, 1.0)
	_clip_region = ctx.get("region", Rect2(-11.5,40,23,23)) if key == &"cover" else Rect2()
	match key:
		&"shadow": _shadow(c, t, ctx, r)
		&"cover": _cover(c, t, ctx, r)
		&"banish": _banish(c, t, r)
		&"neighbor": _neighbor(c, t, ctx, r)
		&"fatigue": _fatigue(c, t, ctx, r)
		&"sleep": _sleep(c, t, r)
		&"dazzling": _dazzling(c, t, r)
	_clip_region = Rect2()


static func _points(values: Array, at: Vector2, turn := 0.0, size := Vector2.ONE) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i: int in range(0, values.size(), 2):
		points.append((at + (Vector2(values[i], values[i+1]) * size).rotated(turn)).round())
	return points


static func _face(c: CanvasItem, values: Array, at: Vector2, col: Color,
		turn := 0.0, size := Vector2.ONE) -> void:
	var points := _points(values, at, turn, size)
	if points.size() < 3 or absf(size.x * size.y) < .01: return
	var pieces: Array[PackedVector2Array] = [points]
	if _clip_region.has_area():
		var corner := _clip_region.position
		var end := _clip_region.end
		pieces = Geometry2D.intersect_polygons(points, PackedVector2Array([
			corner, Vector2(end.x,corner.y), end, Vector2(corner.x,end.y)]))
	for piece: PackedVector2Array in pieces:
		# 小收尾和被槽边截掉的碎片可以退化，直接略过，不制造槽外细长三角。
		var indices := Geometry2D.triangulate_polygon(piece)
		if indices.is_empty(): continue
		RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), indices, piece, PackedColorArray([col]))


static func _line(c: CanvasItem, a: Vector2, b: Vector2, col: Color, width := 1.0) -> void:
	var start := a.round()
	var end := b.round()
	if _clip_region.has_area():
		# 线宽的一半也算可见像素；先收进半像素，再做线段裁切。
		var safe := _clip_region.grow(-width*.5)
		var cut := Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([start,end]),
			PackedVector2Array([safe.position, Vector2(safe.end.x,safe.position.y),
				safe.end, Vector2(safe.position.x,safe.end.y)]))
		for segment: PackedVector2Array in cut:
			if segment.size() > 1: c.draw_polyline(segment,col,width,false)
		return
	c.draw_line(start, end, col, width, false)


static func _pixel(c: CanvasItem, at: Vector2, col: Color, size := Vector2.ONE) -> void:
	var block := Rect2(at.round(), size)
	if _clip_region.has_area(): block = block.intersection(_clip_region)
	if block.has_area(): c.draw_rect(block, col)


static func _cut_gem(c: CanvasItem, at: Vector2, size: Vector2, p: Array,
		turn := 0.0, alpha := 1.0, gleam := .0) -> void:
	var body := [-1,-.42, -.42,-1, .45,-1, 1,-.35, 1,.4, .25,1, -.52,.84, -1,.25]
	_face(c, body, at+Vector2(1,2), Color(p[0], alpha), turn, size+Vector2.ONE)
	_face(c, body, at, Color(p[1], alpha), turn, size)
	_face(c, [-1,-.42, -.42,-1, .05,-.18, -.13,.2, -1,.25], at, Color(p[3], alpha), turn, size)
	_face(c, [-.42,-1, .45,-1, 1,-.35, .05,-.18], at, Color(p[2], alpha), turn, size)
	_face(c, [.05,-.18, 1,-.35, 1,.4, .25,1, -.13,.2], at, Color(p[1].lerp(p[2], .45), alpha), turn, size)
	_face(c, [-1,.25, -.13,.2, .25,1, -.52,.84], at, Color(p[2], alpha), turn, size)
	_face(c, [-.42,-1, -.06,-.67, -.13,.2, -.40,-.16], at, Color(p[4], alpha*(.55+.45*gleam)), turn, size)
	if gleam > .7: _pixel(c, at+Vector2(-1,-2).rotated(turn), Color(p[4], alpha), Vector2(2,1))


static func _link(c: CanvasItem, at: Vector2, turn: float, p: Array, alpha := 1.0, scale_value := 1.0) -> void:
	# 中孔是真透明；四块金属棱面各自留出孔，不铺实心底片。
	var sc := Vector2.ONE*scale_value
	_face(c, [-3,-3, 0,-5, 3,-3, 1,-1, 0,-2, -1,-1], at+Vector2(1,1), Color(p[0],alpha), turn, sc)
	_face(c, [-3,-3, -1,-1, -1,2, 0,3, 0,5, -3,3], at+Vector2(1,1), Color(p[0],alpha), turn, sc)
	_face(c, [3,-3, 3,3, 0,5, 0,3, 1,2, 1,-1], at+Vector2(1,1), Color(p[0],alpha), turn, sc)
	_face(c, [-3,-3, 0,-5, 3,-3, 1,-1, 0,-2, -1,-1], at, Color(p[3],alpha), turn, sc)
	_face(c, [-3,-3, -1,-1, -1,2, 0,3, 0,5, -3,3], at, Color(p[2],alpha), turn, sc)
	_face(c, [3,-3, 3,3, 0,5, 0,3, 1,2, 1,-1], at, Color(p[1],alpha), turn, sc)
	_line(c, at+Vector2(-2,-3).rotated(turn)*scale_value, at+Vector2(0,-4).rotated(turn)*scale_value, Color(p[4],alpha))


static func _chips(c: CanvasItem, at: Vector2, t: float, r: float, p: Array,
		direction: Vector2, count := 3, alpha := 1.0) -> void:
	for i: int in count:
		var u := fposmod(t/2.7 + i*.31, 1.0) if r <= 0 else clampf(r*1.2-i*.09,0,1)
		var life := sin(PI*u)*alpha
		if life < .2: continue
		var q := at + direction*(4+18*u) + Vector2((i%2*2-1)*(2+3*u), -4*u*u)
		_pixel(c, q, Color(p[2+i%2],life), Vector2(1+(i%2),1))
		if i == 0 and u < .55: _pixel(c,q+Vector2(1,1),Color(p[0],life))


# 乌羽沿卡图两侧缓慢翻面，穿过人物的那一片保持低透明度，避免压住读图。
static func _shadow(c: CanvasItem, t: float, _ctx: Dictionary, r: float) -> void:
	var born := smoothstep(0,.42,t)
	var live := born*(1-smoothstep(.06,1,r))
	if live < .01: return
	for i: int in 3:
		var phase := t*TAU/5.6+i*2.08
		var side := -1 if i == 0 else 1
		var at := Vector2([-44.0,46.0,4.0][i]+3*sin(phase)+side*18*r,
				[-19.0,-25.0,5.0][i]+4*cos(phase*.7)-23*r)
		var turn: float = [-.46,.53,-.9][i] + .12*sin(phase)
		var scale_value: float = [1.10,.96,.83][i]
		var flat := .76+.18*cos(phase)
		var sc := Vector2(scale_value*flat,scale_value)
		var shape := [0,-25, 4,-20, 7,-12, 6,-8, 9,-4, 7,1, 8,5, 4,13, 1,17, 0,25,
				-2,18, -6,14, -7,7, -6,4, -9,0, -7,-7, -8,-12, -4,-21]
		var alpha := live*(.63 if i<2 else .25)
		_face(c,shape,at+Vector2(1,2),Color(NIGHT[0],alpha),turn,sc)
		_face(c,shape,at,Color(NIGHT[1],alpha),turn,sc)
		_face(c,[0,-25, 4,-20, 7,-12, 6,-8, 9,-4, 7,1, 8,5, 4,13, 1,17, 0,23, 1,7, -1,-9],
				at,Color(SILVER[2],alpha*.74),turn,sc)
		var shaft_a := at+Vector2(0,-19).rotated(turn)*sc.y
		var shaft_b := at+Vector2(0,23).rotated(turn)*sc.y
		_line(c,shaft_a,shaft_b,Color(SILVER[4],alpha*.88))
		for j: int in 4:
			var y := -13+7*j
			var inner := at+Vector2(0,y+5).rotated(turn)*sc.y
			for s: int in [-1,1]:
				var outer := at+(Vector2(s*(4+2*sin((j+1)*.7)),y)*sc).rotated(turn)
				_line(c,inner,outer,Color(NIGHT[0],alpha*.8))
		_chips(c,at+Vector2(0,-20),t+i*.7,r,NIGHT,Vector2(side*.3,-1),2,live*.54)


# 两截银链在原区域合上紫晶锁。透明的晶面与真正的中孔保留底纹。
static func _cover(c: CanvasItem, t: float, ctx: Dictionary, r: float) -> void:
	var rect: Rect2 = ctx.get("region",Rect2(-11.5,40,23,23))
	if not rect.has_area(): return
	Signs.draw_rune_imprint(c,ctx,rect)
	var born := smoothstep(0,.30,t)
	var live := born*(1-smoothstep(.02,1,r))
	if live < .01: return
	var unit := minf(rect.size.x,rect.size.y)
	var large := unit > 35
	var sc := clampf((unit-4.0)/23.0,.48,1.25)
	var center := rect.get_center()+Vector2(0,rect.size.y*.19 if large else 0)
	var sway := sin(t*2.2)*.065
	var release_offset := 7*r
	# 极薄晶格铺满目标区域，底纹处处可读；两块不同明度的切面说明厚度。
	_face(c,[-1,-1, 1,-1, 1,1, -1,1],rect.get_center(),
			Color(AMETHYST[1],.12*live),0,rect.size*.5)
	_face(c,[-.46,-1, .34,-1, 1,-.23, .71,.46, .11,1, -.8,.60, -1,-.23],
			rect.get_center(),Color(AMETHYST[1],.17*live),0,rect.size*.48)
	_face(c,[-.46,-1, .34,-1, .08,-.07, -.8,.60, -1,-.23],
			rect.get_center(),Color(AMETHYST[3],.13*live),0,rect.size*.48)
	for s: int in [-1,1]:
		var n := 4 if large else 2
		for j: int in n:
			var u := (j+1.0)/(n+1.0)
			var root := center+Vector2(s*(7*sc+release_offset),-2*sc-4*r)
			var edge := Vector2(rect.position.x+2 if s<0 else rect.end.x-2,rect.position.y+rect.size.y*.22)
			var q := root.lerp(edge,u)+Vector2(0,sin(PI*u)*2*sc)
			_link(c,q,s*.70+sway,SILVER,.64*live,sc*.58)
	# 锁梁先扣合，解除时银梁抬起，左右链条分别离开。
	var lock_at := center+Vector2(0,-6*r)
	for j: int in 5:
		var angle := PI+j*PI/4
		var q := lock_at+Vector2(cos(angle)*4,sin(angle)*5-2-5*(1-born))*sc
		_pixel(c,q,Color(SILVER[0],.8*live),Vector2(2,2)*sc)
		_pixel(c,q+Vector2(0,-1),Color(SILVER[3],.8*live),Vector2(1,1)*sc)
	_cut_gem(c,lock_at+Vector2(0,2*sc),Vector2(6,6.5)*sc,AMETHYST,sway,.57*live,.5+.5*sin(t*2.8))
	_face(c,[-1,-2, 1,-2, 1,0, 0,1, 1,3, -1,3, 0,1, -1,0],
			lock_at+Vector2(0,2*sc),Color(AMETHYST[0],.65*live),sway,Vector2.ONE*sc)
	_chips(c,center+Vector2(5,-5)*sc,t,r,AMETHYST,Vector2(.2,-1),2,live*.7)


# 残缺的两扇门楔悬在卡框外，青晶内芯间歇错开半格，形成离开现世的空间感。
static func _banish(c: CanvasItem, t: float, r: float) -> void:
	var born := smoothstep(0,.34,t)
	var live := born*(1-smoothstep(.0,1,r))
	if live < .01: return
	for side: int in [-1,1]:
		var phase := t*TAU/2.4+side*.8
		for j: int in 3:
			var split := sin(phase+j*1.8)
			var at := Vector2(side*(56+1.2*split+11*r),-39+31*j-3*sin(phase*.7+j)-15*r)
			var sc := Vector2(side*(1.16+.07*cos(phase)),[.95,.75,.58][j])*born
			var shape := [-4,-12, 0,-17, 5,-13, 7,-5, 4,9, 0,13, -5,9, -3,1]
			_face(c,shape,at+Vector2(side*2,3),Color(ICE[0],live),0,sc)
			_face(c,shape,at,Color(SILVER[1],live),0,sc)
			_face(c,[-4,-12, 0,-17, 1,-9, -1,9, -5,9, -3,1],at,Color(SILVER[3],live),0,sc)
			_face(c,[0,-17, 5,-13, 7,-5, 4,9, 0,13, -1,9, 1,-9],at,Color(ICE[1],live),0,sc)
			var inner := at+Vector2(-side*(1.5+maxf(0,split)*2),0)
			_cut_gem(c,inner,Vector2(3.4,10)*born,ICE,side*.08,.91*live,.5+.5*split)
			_line(c,at+Vector2(side*2,-10)*born,at+Vector2(side*3,-5)*born,Color(GOLD[2],.9*live))
			_pixel(c,at+Vector2(-side*2,8),Color(ICE[4],live))
		_chips(c,Vector2(side*57,-11),t+side*.7,r,ICE,Vector2(side*.4,-1),3,live*.8)


# 两只异色实体握环从种族角标两侧伸出，互相咬合并轮流传递一粒亮点。
static func _neighbor(c: CanvasItem, t: float, ctx: Dictionary, r: float) -> void:
	var anchor: Vector2 = ctx.get("race",Vector2(44.5,-60.5))
	var born := smoothstep(0,.25,t)
	var live := born*(1-smoothstep(.03,1,r))
	if live < .01: return
	var root := Vector2(anchor.x*.15,-79)
	for s: int in [-1,1]:
		var phase := t*TAU/2.4+s*.8
		var at := root+Vector2(s*(5+3*(1-born)+8*r),sin(phase)-3*r)
		var p: Array = GOLD if s<0 else SILVER
		var angle := s*(.47+.09*sin(phase))
		_link(c,at,angle,p,live,1.65)
		# 环扣底部的小铆钉与背侧厚度分开，避免读成两个扁平图标。
		_cut_gem(c,at+Vector2(s*2,6),Vector2(3,3.5),ICE if s>0 else AMETHYST,angle,live,.5+.5*sin(phase))
		_pixel(c,at+Vector2(-2,-3),Color(p[4],live),Vector2(2,1))
	var u := fposmod(t,2.4)/2.4
	var q := root+Vector2(-8+16*u,-5-4*sin(PI*u))
	_pixel(c,q,Color(GOLD[4],sin(PI*u)*live),Vector2(2,1))
	_chips(c,root+Vector2(0,-4),t,r,SILVER,Vector2(.2,-1),2,live*.6)


# 沉重沙漏悬在生命角标外侧，细砂持续下坠，下盘的重心随沙量变化而低垂。
static func _fatigue(c: CanvasItem, t: float, ctx: Dictionary, r: float) -> void:
	var anchor: Vector2 = ctx.get("health",Vector2(44.5,28.5))
	var born := smoothstep(0,.28,t)
	var live := born*(1-smoothstep(.0,1,r))
	if live < .01: return
	var phase := fposmod(t,2.0)/2.0
	var at := anchor+Vector2(19+8*r,-1+sin(t*PI)*1.5+8*r)
	var turn := .08*sin(t*PI)+PI*smoothstep(.79,.99,phase)
	var sc := Vector2.ONE*1.22
	var tr := Transform2D(turn,sc,0,at)
	_link(c,anchor+Vector2(11,-10),-.35,GOLD,live,.56)
	var body := [-6,-10, 6,-10, 5,-6, 2,-1, 2,1, 5,6, 6,10, -6,10, -5,6, -2,1, -2,-1, -5,-6]
	_face(c,body,at+Vector2(2,2),Color(GOLD[0],live),turn,sc)
	_face(c,body,at,Color(ICE[1],.62*live),turn,sc)
	_face(c,[-4,-7, -2,-7, 0,-1, -1,0, -3,-3],at,Color(ICE[3],.65*live),turn,sc)
	_face(c,[2,2, 4,7, 2,7, 0,2],at,Color(ICE[4],.35*live),turn,sc)
	# 两腔砂量互补；末段实体翻转半周，把原下腔交回上腔，避免凭空补砂。
	var sand := .15+.72*(1-smoothstep(0,.78,phase))
	_face(c,[-4,-7, 4,-7, 0,-1],at,Color(GOLD[2],live),turn,Vector2(1,sand)*sc)
	var fill := 1.0-sand
	_face(c,[-4,7, 4,7, 2,7-6*fill, 0,5-5*fill, -2,7-6*fill],at,Color(GOLD[3],live),turn,sc)
	for j: int in 2:
		var y := -1+fposmod(t*11+j*2.4,6)
		_pixel(c,tr*Vector2(0,y),Color(GOLD[3+j],live))
	for s: int in [-1,1]:
		_face(c,[-7,-11, 6,-11, 7,-8, -7,-8],at+Vector2(0,s*9*r),Color(GOLD[1],live),turn,Vector2(1,s)*sc)
		_face(c,[-7,-11, 6,-11, 5,-10, -6,-10],at+Vector2(0,s*9*r),Color(GOLD[3],live),turn,Vector2(1,s)*sc)
		_line(c,tr*Vector2(s*6,-8),tr*Vector2(s*6,8),Color(GOLD[2] if s<0 else GOLD[1],live))
	_chips(c,at+Vector2(0,9),t,r,GOLD,Vector2(.1,1),2,live*.65)


# 月石小铃挂在右上卡框，铃舌与钟体反相摆动，月牙由有孔的六块切面组成。
static func _sleep(c: CanvasItem, t: float, r: float) -> void:
	var born := smoothstep(0,.34,t)
	var live := born*(1-smoothstep(.02,1,r))
	if live < .01: return
	var phase := t*TAU/2.55
	var at := Vector2(47+2*sin(phase)+8*r,-73+sin(phase*2)-9*r)
	var angle := .12*sin(phase)
	var sc := Vector2.ONE*(.88+.12*born)
	_link(c,Vector2(46,-61),.3*sin(phase),SILVER,live,.48)
	_face(c,[-3,-6, 2,-7, 5,-3, 6,4, 8,6, 7,8, -8,8, -9,6, -6,4, -5,-2],
			at+Vector2(1,2),Color(AMETHYST[0],live),angle,sc)
	_face(c,[-3,-6, 2,-7, 5,-3, 6,4, 8,6, 7,8, -8,8, -9,6, -6,4, -5,-2],
			at,Color(AMETHYST[1],live),angle,sc)
	_face(c,[-3,-6, 0,-5, -2,4, -6,5, -5,-2],at,Color(AMETHYST[3],live),angle,sc)
	_face(c,[0,-5, 2,-7, 5,-3, 6,4, 2,5],at,Color(AMETHYST[2],live),angle,sc)
	_line(c,at+Vector2(-7,6).rotated(angle),at+Vector2(7,6).rotated(angle),Color(SILVER[3],live))
	_cut_gem(c,at+Vector2(0,-1),Vector2(2.5,4),ICE,angle,.9*live,.5+.5*cos(phase))
	var clapper := at+Vector2(-2*sin(phase),10)
	_cut_gem(c,clapper,Vector2(2,2.3),GOLD,0,live,.5)
	# 小月冠的内侧保持透明，不用背景色擦除。
	var moon_at := at+Vector2(-2,-12)
	_face(c,[1,-5, -3,-3, -4,1, -1,4, 3,4, 0,2, -1,-1],moon_at,Color(SILVER[0],live))
	_face(c,[1,-5, -2,-3, -3,0, -1,3, 3,4, -1,4, -4,1, -3,-3],moon_at,Color(SILVER[3],live))
	_pixel(c,moon_at+Vector2(-2,-3),Color(SILVER[4],live),Vector2(1,2))
	_chips(c,at+Vector2(6,-5),t,r,AMETHYST,Vector2(.6,-1),3,live*.75)


# 卡背日冕只露出上沿与两侧金属针，不把整张卡包进一片发光大轮廓。
static func _dazzling(c: CanvasItem, t: float, r: float) -> void:
	var born := smoothstep(0,.44,t)
	var live := born*(1-smoothstep(.03,1,r))
	if live < .01: return
	var phase := t*TAU/4.8
	var sun := Vector2(0,-77-3*sin(phase)-8*r)
	# 八块有厚度的放射刀片：根部藏在卡背，短顶面与深侧面独立闪动。
	for j: int in 8:
		var angle := TAU*j/8+phase*.08
		var at := sun+Vector2.from_angle(angle)*(13+3*r)
		var shape := [-3,0, -2,-6, 0,-12, 2,-6, 3,0, 0,4]
		var turn := angle+PI*.5
		_face(c,shape,at+Vector2(1,2),Color(GOLD[0],live),turn,Vector2(.72,.73+.12*sin(phase+j)))
		_face(c,shape,at,Color(GOLD[2],live),turn,Vector2(.72,.73+.12*sin(phase+j)))
		_face(c,[0,-12, 2,-6, 3,0, 0,4],at,Color(GOLD[1],live),turn,Vector2(.72,.73+.12*sin(phase+j)))
		_line(c,at+Vector2(0,-7).rotated(turn),at+Vector2(-1,-2).rotated(turn),Color(GOLD[4],live*.8))
	_cut_gem(c,sun,Vector2(10,10)*born,GOLD,.15,live,.5+.5*sin(phase*3))
	_cut_gem(c,sun+Vector2(0,-1),Vector2(3,5)*born,AMETHYST,-.05,live,.5+.5*cos(phase*3))
	for s: int in [-1,1]:
		for j: int in 2:
			var at := Vector2(s*(53+3*j+8*r),-32+44*j-4*sin(phase+j+s))
			var turn := s*(.25+.04*sin(phase+j))
			_face(c,[-3,13, -4,-7, 0,-19, 4,-7, 3,13, 0,20],at+Vector2(1,2),Color(GOLD[0],live),turn)
			_face(c,[-3,13, -4,-7, 0,-19, 0,20],at,Color(GOLD[2],live),turn)
			_face(c,[0,-19, 4,-7, 3,13, 0,20],at,Color(GOLD[1],live),turn)
			_line(c,at+Vector2(0,-13).rotated(turn),at+Vector2(-1,9).rotated(turn),Color(GOLD[3],live))
			_cut_gem(c,at+Vector2(0,-3),Vector2(2,4),AMETHYST,turn,live,.5+.5*sin(phase*2+j))
		_chips(c,Vector2(s*57,-53),t+s*.6,r,GOLD,Vector2(s*.15,-1),2,live*.75)
