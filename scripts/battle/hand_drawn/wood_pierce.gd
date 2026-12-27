extends RefCounted

## 局部 +X 从承载卡指向另一排。蓄力卷在下端，F2 刺尖恰好到达对面卡边，之后才贯穿。
const Cel = preload("res://scripts/battle/hand_drawn/wood_pierce_cel.gd")
const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const NAMES := ["龙荆", "破竹", "绯莲", "逆棘"]
const LIFE := 0.70 # 命中后十四帧的战斗秒数
const HALF_CARD := Vector2(49.5,68) # 原生卡面中心到横纵边缘距离
const BRIAR := [Color("10332d"),Color("208143"),Color("9ee32b"),Color("fff694")] # 荆棘由墨绿至嫩黄
const JADE := [Color("083746"),Color("00826e"),Color("32e2a3"),Color("e6ff9c")] # 青竹由冷青至玉白
const LOTUS := [Color("153e37"),Color("58c55c"),Color("ff4860"),Color("fff199")] # 莲茎、萼、红瓣与蕊

static var _leaf := Ink.shape([
	0,0, 7,-17,26,-9,42,-12, 38,-10,35,-6,31,-4,
	33,-4,34,-4,35,-4, 21,9,15,0,0,0])
static var _vein := Ink.shape([0,0, 14,-4,25,-4,42,-12, 30,-4,23,2,13,1, 8,0,6,-1,0,0])
static var _hook := Ink.shape([
	0,0, 25,-1,23,-24,48,-29, 38,-23,28,-7,33,6,
	26,4,21,6,14,8, 12,3,6,2,0,0])
static var _thorn := Ink.shape([
	0,0, 9,-5,18,-16,24,-26, 25,-19,24,-16,22,-12,
	44,-23,56,-13,89,-21, 69,-9,61,-2,47,10, 49,6,50,2,51,-1,
	34,4,21,14,8,20, 13,8,11,4,0,0])
static var _facet := Ink.shape([6,0, 35,-7,40,-18,89,-21,
		72,-14,58,-9,51,-6, 54,-9,55,-10,56,-11, 45,-9,26,0,6,0])
static var _blade := Ink.shape([0,0, 24,-16,51,-11,77,5, 48,-5,20,7,0,0])
static var _petal := Ink.shape([
	0,0, 21,-3,29,-27,52,-22, 49,-21,48,-20,46,-18,
	51,-20,56,-21,62,-20, 52,-15,49,4,26,6, 12,7,7,1,0,0])
static var _petal_tip := Ink.shape([10,0, 27,-6,34,-24,60,-20, 44,-15,34,-4,10,0])


static func draw(c: CanvasItem, points: PackedVector2Array, progress: float, elapsed: float,
		impact_delay: float, style: int, sequence: int) -> void:
	if style == 3:
		Cel.draw(c, points, progress, elapsed, impact_delay, sequence)
		return
	var t := elapsed-impact_delay
	if elapsed<=0 or t>=LIFE or points.size()<2: return
	var delta := points[-1]-points[0]
	var angle := delta.angle() if delta.length_squared()>.01 else -PI*.5
	var unit := Vector2.from_angle(angle).abs()
	var edge := minf(HALF_CARD.x/maxf(.001,unit.x),HALF_CARD.y/maxf(.001,unit.y))
	var dist := maxf(delta.length(),edge+6)
	var origin := points[-1]-Vector2.from_angle(angle)*dist
	var hand := -1 if sequence%2 else 1
	c.draw_set_transform(origin,angle,Vector2(1,hand))
	var pal: Array = [BRIAR,JADE,LOTUS][style]
	var bud := smoothstep(0,.45,progress)
	var lift := pow(clampf(progress,0,1),2.65)
	var burst := 1-pow(1-clampf(t/.104,0,1),3.24)
	var reach := (dist-edge)*lift + (edge+44)*burst
	var retreat := smoothstep(.16,.427,t)
	var power := bud*(1-retreat)
	if power>.01:
		match style:
			0: _briar(c,reach,power,burst,retreat)
			1: _bamboo(c,reach,power,burst,retreat)
			2: _bloom(c,reach,power,burst,t)
	if elapsed < .28:
		_sprout(c,pal,elapsed,bud,style)
	if t>=0:
		var contact := Vector2(dist-edge,0)
		_crack(c,contact,pal,t,style)
		_foliage(c,pal,t,dist,style,Vector2.DOWN.rotated(-angle)*Vector2(1,hand))
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _crack(c: CanvasItem, contact: Vector2, pal: Array, t: float, style: int) -> void:
	if t>=.162: return
	var expand := 1-pow(1-minf(1,t/.151),3.2)
	var w := 1-smoothstep(.016,.159,t)
	match style:
		0:
			# 倒钩破土，锯齿状裂口向两侧分离。
			for i: int in 5:
				var a: float = [-2.17,-1.26,.24,1.34,2.54][i]
				var v := Vector2.from_angle(a)
				var size := w*(.9+.33*sin(i*4))
				var pose := Transform2D(a+.53,Vector2(size,size),0,contact+v*(37*expand))
				if size<.06: continue
				c.draw_colored_polygon(pose*_hook,pal[2])
				c.draw_colored_polygon(pose.scaled_local(Vector2(.95,.78))*_hook,pal[3])
			Ink.glint(c,contact,Vector2(38,24)*w,-.27,pal[3])
		1:
			# 竹节崩裂，细篾沿茎斜向飞出。
			for i: int in 9:
				var side := 1 if i%2 else -1
				var a := side*(.48+.22*(i%4))
				var p := contact+Vector2.from_angle(a)*expand*(31+18*sin(1.4*i))
				var end := p+Vector2.from_angle(a)*(35+21*cos(i*3.67))
				var vein := Ink.cubic(p,p+Vector2(9,side*13),end-Vector2(9,side*5),end)
				Ink.stroke(c,vein,pal[2],9*w,expand*.57,1,0,-.6)
				Ink.stroke(c,vein,pal[3],5*w,expand*.62,1,-w,-.6)
			Ink.glint(c,contact,Vector2(57,12)*w,.12,pal[3])
		2:
			# 花蕊从合拢的苞尖抽出，随花冠上扬。
			for i: int in 7:
				var center := contact+Vector2(69*expand,0)
				var a := (i-3)*(.33+.28*expand)
				var tip := center+Vector2.from_angle(a)*(32+14*cos(4.2*i))
				var silk := Ink.cubic(center,center+Vector2(24,0),tip-Vector2(14,5),tip)
				Ink.stroke(c,silk,pal[3],4*w)
				Ink.glint(c,tip,Vector2(8,5)*w,a,pal[3])
			Ink.glint(c,contact+Vector2(69*expand,0),Vector2(24,17)*w,.52,pal[3])


static func _sprout(c: CanvasItem, pal: Array, elapsed: float, bud: float, style: int) -> void:
	var open := 1-pow(1-elapsed/.28,3)
	var w := bud*(1-smoothstep(.074,.28,elapsed))
	for side: int in [-1,1]:
		var curve := Ink.cubic(Vector2(13,-7*side),Vector2(-38,0),Vector2(-16,59*side),Vector2(39+12*open,side*(8+28*open)))
		Ink.stroke(c,curve,pal[0],16*w,open*.24,open,0,.56)
		Ink.stroke(c,curve,pal[1],10*w,open*.25,open,side*3*w,.52)
		Ink.stroke(c,curve,pal[3],3*w,open*.32,open,side*5*w)
		_spray(c,Vector2(-7,13*side),side*(1.39+open*.87),w*.72,pal,style)


static func _briar(c: CanvasItem, reach: float, power: float, burst: float, retreat: float) -> void:
	var tip := Vector2(reach,0)
	var root := Vector2(-35+reach*retreat*.8,8)
	var curl := Ink.cubic(root,Vector2(reach*.31,-64+30*burst),Vector2(reach*.56,53-14*burst),tip,48)
	var twist := Ink.cubic(root,Vector2(reach*.32,70-26*burst),Vector2(reach*.63,-59),tip,48)
	for branch: PackedVector2Array in [twist,curl]:
		var shift := 1 if branch == curl else -1
		var width := power*(1.0 if shift>0 else .59)
		Ink.stroke(c,branch,BRIAR[0],33*width,0,1,0,-.46)
		Ink.stroke(c,branch,BRIAR[1],24*width,0,1,3*width,-.4)
		Ink.stroke(c,branch,BRIAR[2],10*width,.06,.98,8*width,-.52)
		Ink.stroke(c,branch,BRIAR[3],3*width,.12,.9,10*width,-.35)
		Ink.stroke(c,branch,BRIAR[0],3*width,.32,.65,5*width,.48)
		for j: int in 3:
			var k := 8+12*j
			var anchor := branch[k]
			var a := (branch[k+1]-branch[k-1]).angle()
			var base := Transform2D(a-.24*shift,Vector2(.7+.14*j,shift)*width,0,anchor)
			if width>.09:
				c.draw_colored_polygon(base*_hook,BRIAR[0])
				c.draw_colored_polygon(base.scaled_local(Vector2(.99,.82))*_hook,BRIAR[1])
				Ink.stroke(c,base*Ink.cubic(Vector2(16,0),Vector2(26,-5),Vector2(30,-22),Vector2(48,-29)),BRIAR[2],6*width)
			if j==1: _spray(c,anchor,a+shift*(1.88-burst*.83),power*.9,BRIAR,0)
	# 刀叶背刺的尖端是固定的接触点，叶背先收束再伸直。
	var head := Transform2D(.24+.41*(1-burst), Vector2(.62+.58*burst,power)*power,0,tip)
	head = head.translated_local(Vector2(-89,21))
	c.draw_colored_polygon(head*_thorn,BRIAR[0])
	c.draw_colored_polygon(head.translated_local(Vector2(0,2)).scaled_local(Vector2(.96,.88))*_thorn,BRIAR[1])
	c.draw_colored_polygon(head*_facet,BRIAR[2])
	Ink.stroke(c,head*Ink.cubic(Vector2(22,-7),Vector2(51,-19),Vector2(69,-15),Vector2(89,-21)),BRIAR[3],5*power)


static func _bamboo(c: CanvasItem, reach: float, power: float, burst: float, retreat: float) -> void:
	# 侧枝从主节后方抽出，竹节随新梢从基部依次露出。
	for branch: int in [-1,1,0]:
		var stem := Vector2(-34,branch*6)
		var side := absf(branch)
		var end := Vector2(reach*(1-side*(.26+.086*branch)),branch*(16+burst*31)-side*7)
		var thick := (12-4*side)*power
		var length := stem.distance_to(end)
		var axis := stem.direction_to(end)
		var n := Vector2(-axis.y,axis.x)
		var start := length*retreat*.87
		if thick<.34: continue
		var a := stem+axis*start
		var b := end-axis*minf((length-start)*.72,44)
		for band: int in 4:
			var down: float = [-1,-.8,.04,.57][band]
			var up: float = [1,.84,.84,.74][band]
			var lo := n*thick*down
			var hi := n*thick*up
			c.draw_colored_polygon(PackedVector2Array([a+lo,b+lo,end,b+hi,a+hi]),JADE[band])
		for k: int in range(1,ceili(length/52.0)):
			var at := stem+axis*(52*k)
			var sprig := smoothstep(0,36,length-52*k)*power
			if 52*k < start or sprig<.04: continue
			var joint := Ink.cubic(at-n*thick*1.32,at+n*thick*.38-axis*6,at+n*thick*.63-axis*4,at+n*thick*1.42)
			Ink.stroke(c,joint,JADE[0],12*sprig)
			Ink.stroke(c,joint,JADE[2],6*sprig,.0,1,-2)
			Ink.stroke(c,joint,JADE[3],3*sprig,.25,.87,-4)
			if (k+branch)%2==0: continue
			var sign_y := branch if branch!=0 else (1 if k%4==1 else -1)
			_spray(c,at,axis.angle()+sign_y*(1.82-burst*.92),sprig*(.84-side*.24),JADE,1)
		Ink.stroke(c,Ink.cubic(b-n*thick,end-axis*22,end-axis*13,end),JADE[3],4*power)


static func _bloom(c: CanvasItem, reach: float, power: float, burst: float, t: float) -> void:
	var unfold := smoothstep(.018,.166,t)
	var fall := smoothstep(.185,.42,t)
	var crown := Vector2(reach-(60-4*burst)*power,0)
	var stem := Ink.cubic(Vector2(-38,12),Vector2(51,-51),Vector2(reach*.6,41),crown,42)
	Ink.stroke(c,stem,LOTUS[0],28*power,fall*.68,1,0,-.55)
	Ink.stroke(c,stem,LOTUS[1],15*power,fall*.68,1,4*power,-.71)
	Ink.stroke(c,stem,LOTUS[3],4*power,.04+fall*.68,.93,8*power,-.4)
	for side: int in [-1,1]:
		var base := stem[15 if side==1 else 26]
		var tendril := Ink.cubic(base,base+Vector2(55,side*10),crown+Vector2(11,side*85),crown+Vector2(-5,side*29))
		Ink.stroke(c,tendril,LOTUS[0],14*power,fall*.4,.4+.6*burst)
		Ink.stroke(c,tendril,LOTUS[1],8*power,fall*.45,.4+.6*burst,side*3*power)
		_spray(c,base,side*(1.79-.97*burst),1.15*power,LOTUS,2)
	# 先合蕾顶穿卡边，花冠随后锁在目标，外瓣错开绽放。
	for i: int in 9:
		var side := -1 if i%2==1 else 1
		var rank := 8-i
		var spread := smoothstep(.014+.004*i,.149+.007*i,t)
		var angle := side*rank*(.026+.353*spread)+.22*unfold
		var s := (1-.034*i)*power
		var center := crown+Vector2.from_angle(angle)*(fall*42)
		var pose := Transform2D(angle,Vector2(.90+.34*spread,side*(.58+.57*spread))*s,0,center)
		c.draw_colored_polygon(pose*_petal,LOTUS[2])
		c.draw_colored_polygon(pose*_petal_tip,LOTUS[3])
		Ink.stroke(c,pose*Ink.cubic(Vector2(1,1),Vector2(19,2),Vector2(35,-7),Vector2(43,-9)),LOTUS[0],3*s)
	for side: int in [-1,1]:
		var sepal := Transform2D(side*(.45+1.4*unfold),Vector2(1.32,side*1.28)*power,0,crown-Vector2(36,0))
		c.draw_colored_polygon(sepal*_leaf,LOTUS[0])
		c.draw_colored_polygon(sepal*_vein,LOTUS[1])
	Ink.glint(c,crown,Vector2(23,31)*unfold*power,.45,LOTUS[3])


static func _spray(c: CanvasItem, at: Vector2, tilt: float, s: float, pal: Array, style: int) -> void:
	for i: int in 3:
		var v := Vector2(1-.19*i,.94-.14*i)*s
		_draw_leaf(c,Transform2D(tilt+[-.24,.35,.92][i],v,0,at),pal,style)


static func _draw_leaf(c: CanvasItem, pose: Transform2D, pal: Array, style: int) -> void:
	if absf(pose.determinant())<.004: return
	if style==1:
		c.draw_colored_polygon(pose*_blade,pal[0])
		c.draw_colored_polygon(pose.scaled_local(Vector2(.97,.68))*_blade,pal[2])
		Ink.stroke(c,pose*Ink.cubic(Vector2.ZERO,Vector2(24,-10),Vector2(56,-3),Vector2(76,4)),pal[3],2*pose.y.length())
	else:
		c.draw_colored_polygon(pose*_leaf,pal[0])
		c.draw_colored_polygon(pose.scaled_local(Vector2(.96,.86))*_leaf,pal[1])
		c.draw_colored_polygon(pose*_vein,pal[2 if style==0 else 3])
		Ink.stroke(c,pose*Ink.cubic(Vector2.ZERO,Vector2(13,-8),Vector2(22,-3),Vector2(40,-11)),pal[3],2*pose.y.length())


static func _foliage(c: CanvasItem, pal: Array, t: float, dist: float, style: int, down: Vector2) -> void:
	# 叶片先被气流掀起，随后绕中脉翻面；重力始终指向屏幕下方。
	for i: int in 13:
		var u := (t-.013*(i%6))/(.43+.2*absf(sin(2.64*i)))
		if u<=0 or u>=1: continue
		var side := -1 if i%2==0 else 1
		var a := side*(.54+1.66*absf(sin(2.11*i)))
		var dir := Vector2.from_angle(a)
		var start := Vector2(dist-57+34*sin(i*4.6),0)
		var pos := start+dir*(41+51*absf(sin(5.7*i)))*(1-pow(1-u,3.62))+down*74*u*u
		pos.y += 14*sin(9*u+i)*u
		var roll := cos(8*u+3*i)
		var s := (1-smoothstep(.54,1,u))*minf(1,u*8)*(.43+.43*absf(sin(6.1*i)))
		var pose := Transform2D(a+side*(1.63*u+.72*sin(6*u)),Vector2(.61 if style==1 else 1,1.3*roll)*s,0,pos)
		if style==2 and i%3==1:
			if absf(pose.determinant())>.007:
				c.draw_colored_polygon(pose*_petal,pal[2])
				c.draw_colored_polygon(pose*_petal_tip,pal[3])
		else: _draw_leaf(c,pose,pal,style)
