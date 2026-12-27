extends RefCounted

## 断霞。原画给出挥刀的五个转折，出手时按实际弹道、刃口位置与出刀速度重建曲面。
const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const Action = preload("res://scripts/battle/hand_drawn/action_ink.gd")
const SHADE := Color("882050") # 卷回去的背面
const RED := Color("ef4961") # 红色刀身
const GOLD := Color("ff8847") # 翻过刀背的火色
const HOT := Color("ffe891") # 迎着挥刀方向的亮面
const RES := 20 # 一次转折的曲线采样数，非动画帧数
const HIT := 2.19 # 刀刃触到目标时已经走过的曲线段数
const RELEASE := .029 # 命中后最亮的刀面保留秒数
const SPAN := .336 # 砍下、折返和卷断的战斗秒数
static var _guide := Ink.shape([
	-70,24, -56,-3,-31,-34,-2,-40,
	26,-46,49,-32,52,-8,
	55,18,31,38,3,39,
	-25,40,-46,23,-46,-1,
	-46,-22,-19,-36,-3,-9],RES)


static func _at(s: float) -> Vector2:
	var index := clampf(s * RES,0,_guide.size()-1)
	var j := mini(floori(index),_guide.size()-2)
	return _guide[j].lerp(_guide[j+1],index-j)


static func draw(c: CanvasItem, points: PackedVector2Array, progress: float, elapsed: float, impact_delay: float) -> void:
	if points.size()<2 or elapsed<=0: return
	var age := elapsed-impact_delay
	if age >= .49: return
	var path := Action.track(points)
	var origin := Action.at(path,progress)
	var axis := (path[-1]-path[0]).angle()
	var incoming := Action.frame(path,progress).x.angle()
	var lift := smoothstep(.0,clampf(impact_delay,.0001,.127),elapsed)
	var follow := smoothstep(.18,.94,progress)
	var fold := clampf((age-RELEASE)/SPAN,0,1)
	var swing := lerpf(HIT,5.0,1.0-pow(1.0-fold,1.45))
	if age < 0:
		swing = .33 + .41*lift + (HIT-.74)*pow(progress,2.1)
	var start := maxf(0, swing - 2.95) + 2.96*smoothstep(.14,1,fold)
	var width := .34 + .66*lift
	var angle := lerp_angle(incoming,axis,follow) + .41*(1-lift) - .15*follow
	var cast := width * (.54 + .46*follow)
	# 刀刃在飞行期贴着真实弹头，命中后手腕继续向前送，回卷过程中不能让余痕追着新目标跑。
	var lead := _at(swing) if age<0 else _at(HIT)
	var hand := origin - lead.rotated(angle)*cast*(1.0-.76*smoothstep(-.047,.097,age))
	c.draw_set_transform(hand,angle,Vector2.ONE*cast)
	if fold < .96 and start < swing:
		_blade(c,start,swing,fold,lift,follow)
	if age > .038: _peel(c,age)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


# 沿刀面横切取样。越靠近刀头，切面越向前鼓，亮面和裂隙都贴合这条曲线。
static func _cross(a: Vector2, b: Vector2, curl: Vector2, amount: float) -> Vector2:
	return a.lerp(b,amount) + curl*(amount*(1.0-amount))


static func _blade(c: CanvasItem, start: float, end: float, fold: float, lift: float, follow: float) -> void:
	var shade := PackedVector2Array()
	var red := PackedVector2Array()
	var gold := PackedVector2Array()
	var bright := PackedVector2Array()
	var gold_inner := PackedVector2Array()
	var bright_inner := PackedVector2Array()
	var edge := PackedVector2Array()
	var power := lift*(.68+.32*follow)*(1.0-smoothstep(.24,.93,fold))
	var count := maxi(18,ceili((end-start)*34))
	for j: int in count+1:
		var u := float(j)/count
		var s := lerpf(start,end,u)
		var t := (_at(s+.012)-_at(s-.012)).normalized()
		var n := t.orthogonal()
		# 沿路径先划破薄处，再整片分开。裂隙从后往前追，不把整片一起缩小。
		var dry := smoothstep(.051,.29,fold)
		var split := 0.0
		for seam: float in [.91,1.65,2.37,3.22,4.19,4.59]:
			var cut := smoothstep(.0,.33,fold-(seam-.91)*.122)
			split = maxf(split,Ink.tooth(s,seam,.27*cut+.001,.41*cut+.001)*cut*1.72)
		var rip := maxf(0,1.0-split)
		var pressure := pow(u,.77) * (1.0+.16*sin(PI*u))
		var tip := lerpf(1.0,1.0-smoothstep(.85,1,u),smoothstep(.41,.86,fold))
		var w := 22*power*pressure*tip*rip
		var tooth := Ink.tooth(u,.33,.088,.014)+Ink.tooth(u,.65,.017,.076)+Ink.tooth(u,.94,.045,.011)
		var center := _at(s) + n * (1.8*sin(3.9*s+fold*6.2)+2.9*dry*sin(8*s))
		var outside := center+n*w*(.95+.065*tooth)
		var inside := center-n*w*(.88+.074*sin(9*s)-.116*tooth)
		var drag := t*w*pow(u,7.0)
		inside -= drag*.3
		outside += drag*.22
		var cut_back := .2*Ink.tooth(u,.51,.14,.012)+.19*Ink.tooth(u,.87,.022,.087)
		var rim := .81+.12*cos(9*u-end)-cut_back
		var facet := .63+.16*sin(7*u-4*fold)+.12*tooth
		var flash := smoothstep(.0,.78,u)*(1.0-smoothstep(.32,.76,fold))
		var shine := .22*(1-u)+.27*dry+.12*tooth
		var lit := lerpf(shine,1,flash*(.59+.12*sin(16*u-4*end)-cut_back+.28*smoothstep(.82,1,u)))
		# 卷刃外侧出现两条透到战场的细缝，随卷曲向前张开。
		var nick := maxf(Ink.tooth(s,1.32,.25,.22),Ink.tooth(s,2.28,.17,.33))
		var gap := nick*(.72*Ink.tooth(fold,.17,.21,.29)+.27*follow)
		var low := .40-gap*.22
		var high := .40+gap*.25
		var left := _cross(outside,inside,drag,low)
		var right := _cross(outside,inside,drag,high)
		shade.append(right)
		shade.append(inside)
		red.append(right)
		red.append(_cross(outside,inside,drag,maxf(high,rim)))
		gold.append(outside)
		gold.append(left)
		gold_inner.append(right)
		gold_inner.append(_cross(outside,inside,drag,maxf(high,facet)))
		bright.append(_cross(outside,inside,drag,minf(low,shine)))
		bright.append(_cross(outside,inside,drag,minf(low,lit)))
		bright_inner.append(_cross(outside,inside,drag,maxf(high,shine)))
		bright_inner.append(_cross(outside,inside,drag,maxf(high,lit)))
		edge.append(outside+n*(3.3+3.7*sin(PI*u)))
	# 底层和亮面在洞口处分开提交，保留实际牌面的底色。
	Ink.strip(c,SHADE,shade)
	Ink.strip(c,RED,red)
	Ink.strip(c,GOLD,gold)
	Ink.strip(c,GOLD,gold_inner)
	Ink.strip(c,HOT,bright)
	Ink.strip(c,HOT,bright_inner)
	Ink.stroke(c,edge,RED,2.4*power,.29+.36*fold,.79,0,.31)
	Ink.stroke(c,edge,HOT,1.34*power,.53+.16*fold,.72,0,.39)


static func _peel(c: CanvasItem, age: float) -> void:
	for i: int in 6:
		var u := (age - .045 - .036*i) / (.23 + .031*(i%2))
		if u<=0 or u>=1: continue
		var s := .57 + .69*i
		var path := PackedVector2Array()
		for j: int in 13:
			var k := s+.52*u+j*(1.0-u)*.046
			var n := (_at(k+.018)-_at(k-.018)).normalized().orthogonal()
			path.append(_at(k)+n*(9.0+i%3*3.5+18*Action.ease(u)))
		var w := 8*(1-u)*smoothstep(0,.25,u)
		Ink.stroke(c,path,RED,w,0,1,0,-.48,.52)
		Ink.stroke(c,path,GOLD,w*.53,.17,.88,.28*w,.57)
