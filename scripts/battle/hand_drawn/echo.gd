extends RefCounted

## 在行动角标与卡面之间画空心灵体，轮廓跟随正在显示的行动方式（包括均衡覆盖）。
const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const NAMES := ["潮声", "出窍", "裂音", "暮钟", "蝶梦", "灵相脱壳", "复奏离弦", "双声共振", "青金重鸣"]
const LIFE := .94 # 发射到末道余波消失的战斗秒数

# 依五枚原角标的外形重勾曲线，保留剑格、弓弦、法球与杖钩。每段等分便于分段剥离。
static var _contours := {
	"action_melee": Ink.shape([0,25, 0,22,0,18,0,14, 3,11,7,7,10,5,
		7,3,6,0,9,0, 11,0,13,3,15,5, 17,3,18,1,20,1,
		21,1,24,4,24,5, 24,6,21,8,19,10, 23,13,27,16,23,18,
		22,18,21,17,20,16, 17,19,14,22,11,25, 8,25,4,25,0,25], 7),
	"action_ranged": Ink.shape([0,0, 5,0,8,2,7,6, 8,7,8,7,9,8,
		4,-3,17,-1,22,4, 23,2,23,1,25,0, 26,7,22,9,16,14,
		17,16,21,15,23,19, 20,19,19,20,19,23, 16,22,16,19,15,17,
		9,23,7,26,0,25, 2,23,3,23,4,22, -1,17,-3,4,8,9,
		7,8,7,8,6,7, 2,8,0,5,0,0], 7),
	"action_magic": Ink.shape([12,6, 17,0,21,2,25,5, 25,7,25,8,25,10,
		20,5,17,10,18,14, 19,17,24,21,25,25, 20,25,17,19,13,18,
		9,16,4,20,10,25, 3,25,-2,19,6,13, -3,13,-2,0,6,0, 10,0,12,3,12,6], 8),
	"action_defense": Ink.shape([0,0, 5,0,6,5,12,0, 18,5,19,0,24,0,
		24,8,20,10,24,17, 22,22,16,22,12,25, 8,22,2,22,0,17, 4,10,0,8,0,0], 11),
	"action_heal": Ink.shape([8,7, 8,4,7,0,12.5,0, 18,0,17,4,17,7,
		21,7,25,6,25,12, 25,18,21,17,17,17, 17,23,18,28,12.5,28,
		7,28,8,23,8,17, 4,17,0,18,0,12, 0,6,4,7,8,7], 9)
}
static var _bell := Ink.shape([-15,4, -8,1,-14,-15,-3,-16, -5,-22,5,-22,3,-16,
	13,-15,8,-1,15,4, 8,8,-7,8,-15,4], 7)
static var _wing := Ink.shape([0,0, 2,-14,18,-21,25,-19, 23,-16,24,-10,19,-8,
	20,-8,21,-8,22,-8, 17,-1,11,-5,8,-1, 21,-3,17,8,13,14,
	12,9,9,8,6,8, 2,8,1,4,0,0], 6)


## 所有回响款共用真实图标的居中轮廓。防御、治疗原生尺寸不同，不能统一减12.5。
static func outline(tex: Texture2D, size: Vector2) -> PackedVector2Array:
	var key := tex.resource_path.get_file().get_basename() if tex != null else "action_melee"
	var native := Vector2(24,25) if key == "action_defense" else Vector2(25,28) if key == "action_heal" else Vector2(25,25)
	var path: PackedVector2Array = _contours.get(key,_contours.action_melee).duplicate()
	for i: int in path.size(): path[i] = (path[i]/native-Vector2(.5,.5))*size
	path.append(path[0])
	return path


static func draw(c: CanvasItem, style: int, t: float, ctx: Dictionary) -> void:
	if style == 5:
		_true_echo(c,t,ctx)
		return
	if c.material is ShaderMaterial and SOUL_SHELL != null and c.material.shader == SOUL_SHELL:
		c.material = null
	if t < 0 or t >= LIFE: return
	var u := t/LIFE
	var o: Vector2 = ctx.get("action",Vector2(-42,-61))
	if style == 3:
		_chime(c,o,u)
		return
	if style == 4:
		_dream(c,o,u)
		return
	var tex := ctx.get("action_texture") as Texture2D
	var key := tex.resource_path.get_file().get_basename() if tex != null else "action_melee"
	var size: Vector2 = ctx.get("action_size",Vector2(25,25))
	var path := outline(tex,size)
	match style:
		0: _waves(c,o,u,path)
		1: _ascend(c,o,u,path)
		2: _shatter(c,o,u,path)
	if key in ["action_ranged","action_magic"]:
		_inlay(c,o,u,style,key,size)


static func _inlay(c: CanvasItem, o: Vector2, u: float, style: int, key: String, size: Vector2) -> void:
	# 弓弦内的箭杆与法杖宝珠都是独立内轮廓，随第一道灵体升离，碎裂之前先消散。
	var up := smoothstep(.04,.72,u)
	var k := smoothstep(.04,.16,u)*(1-smoothstep(.34,.6,u))
	if k < .03: return
	var scale := .89+(1-pow(1-u/.79,4))*1.12+.42*u/.79
	var tint := Color("6cfff7")
	var at := o
	if style == 1:
		at += Vector2(-11*up,-23*up-8*u)
		scale = .94+(1-pow(1-u,6))*.73
		tint = Color("ffca87")
	elif style == 2:
		scale = .84+1.03*(1-pow(1-u,6))
		tint = Color("ffcd4d")
	var tr := Transform2D(0,size*scale/25,0,at)
	if key == "action_ranged":
		var shaft := tr*Ink.cubic(Vector2(-11,-11),Vector2(-4,-4),Vector2(3,3),Vector2(8,8))
		Ink.stroke(c,shaft,tint,3.8*k)
		Ink.stroke(c,shaft,Color("fffdea"),1.5*k)
		Ink.stroke(c,tr*Ink.cubic(Vector2(-7,9),Vector2(-2,4),Vector2(4,-2),Vector2(10,-8)),tint,1.8*k)
	else:
		Ink.stroke(c,tr*Ink.arc(Vector2(-6,-6),Vector2(3.7,3.7),-.31,5.74),tint,2.4*k)
		Ink.glint(c,tr*Vector2(-6,-6),Vector2(3,5)*k,.18,Color("fffdea"))


static func _waves(c: CanvasItem, o: Vector2, u: float, path: PackedVector2Array) -> void:
	# 第一声猛烈撞开，第二声迟到。尾端撕成三段长短不同的水纹。
	for k: int in 2:
		var f := (u-.21*k)/(.79-.04*k)
		if f <= 0 or f >= 1: continue
		var burst := 1-pow(1-f,4)
		var scale := .89+burst*(1.12-.37*k)+.42*f
		var contour := Transform2D(0,Vector2.ONE*scale,0,o)*path
		var w := smoothstep(0,.1,f)*(1-smoothstep(.44,1,f))*(5.8-1.8*k)
		for j: int in 3:
			var tail := smoothstep(.28+.11*j,1,f)
			var a := j/3.0+.18*tail
			var z := (j+1)/3.0-.14*tail
			Ink.stroke(c,contour,Color("31307c"),w+1.6*(1-tail),a,z,0,.23,.29)
			Ink.stroke(c,contour,Color("279ae4"),w,a,z,0,-.22,.28)
			Ink.stroke(c,contour,Color("6cfff7"),w*.59,a,z,-.62,.28,.39)
			Ink.stroke(c,contour,Color("fafff1"),w*.29,a+.03,z-.05,-1,-.5)
		for j: int in 4:
			var angle := j*1.65+.4*k-1.31
			var at := o+Vector2.from_angle(angle)*(scale*14+f*9)
			Ink.glint(c,at,Vector2(w*1.6,w*.67),angle,Color("fafff1"))


static func _ascend(c: CanvasItem, o: Vector2, u: float, path: PackedVector2Array) -> void:
	# 同形灵体斜向升离，头部先伸展，底部仍被角标牵住，再松开三根丝带。
	var lift := smoothstep(.04,.72,u)
	var open := 1-pow(1-u,6)
	var off := Vector2(-11*lift,-23*lift-8*u)
	var w := smoothstep(0,.09,u)*(1-smoothstep(.48,1,u))
	for i: int in 3:
		var at := o+Vector2(-10+i*10,-1)
		var end := at+off+Vector2((i-1)*13,-18*open)
		var trail := Ink.cubic(at,at+Vector2(14,-14),end+Vector2(-18,7),end)
		Ink.stroke(c,trail,Color("633298"),10*w,lift*.69,open)
		Ink.stroke(c,trail,Color("fc84cb"),4*w,lift*.69,open,2,-.42)
		Ink.stroke(c,trail,Color("fff4be"),1.6*w,lift*.73,open,3)
	for i: int in path.size():
		var pt := path[i]
		var drift := smoothstep(14,-14,pt.y)
		path[i] = o+pt*(.94+open*.73)+off*(1-(1-drift)*(1-lift)*.8)
		path[i].x += sin(pt.y*.17+7*u)*3*lift
	var cut := smoothstep(.52,1,u)
	Ink.stroke(c,path,Color("633298"),8*w,cut*.58,1-cut*.42,0,.4,.36)
	Ink.stroke(c,path,Color("fc84cb"),6*w,cut*.58,1-cut*.42,-1,.31,.43)
	Ink.stroke(c,path,Color("ffca87"),4*w,cut*.58,1-cut*.42,-2,.15,.5)
	Ink.stroke(c,path,Color("fff4be"),2*w,.05+cut*.43,.86-cut*.38,-2.6)
	Ink.glint(c,o+off+Vector2(-10,-16),Vector2(6,15)*w,.27,Color("fff4be"))


static func _shatter(c: CanvasItem, o: Vector2, u: float, path: PackedVector2Array) -> void:
	# 逆时针描出完整的角标，随后在七个断点各自折射。
	for i: int in 7:
		var f := clampf((u-i*.026)/.84,0,1)
		var split := smoothstep(.36,.98,f)
		var w := smoothstep(0,.15,f)*(1-smoothstep(.52,1,f))
		if w < .01: continue
		var dir := path[roundi((path.size()-1)*(i+.5)/7)].normalized()
		var scale := .84+1.03*(1-pow(1-f,6))
		var at := o+dir.rotated(.39*split)*(13+7*cos(i*4.3))*split
		var tr := Transform2D(split*(.17+.21*sin(i*5)),Vector2.ONE*scale,0,at)
		var edge := tr*path
		var tail := i/7.0+.075*split
		var head := (i+1)/7.0-.05*split
		Ink.stroke(c,edge,Color("852456"),9*w,tail,head,0,.25,.34)
		Ink.stroke(c,edge,Color("fd694f"),6.5*w,tail,head,-1,.45,.48)
		Ink.stroke(c,edge,Color("ffcd4d"),4.2*w,tail,head,-2,.45)
		Ink.stroke(c,edge,Color("fffddd"),2*w,tail,head,-2.6)
		var cut := tr*path[roundi((path.size()-1)*tail)]
		Ink.glint(c,cut,Vector2(13,3)*w*(.4+split),dir.angle()-.44,Color("fffddd"))


static func _chime(c: CanvasItem, o: Vector2, u: float) -> void:
	var hit := smoothstep(.05,.2,u)
	var strength := hit*(1-smoothstep(.5,.86,u))
	var h := sin(16*u)*(1-u)
	if strength > .04:
		var tr := Transform2D(.53*h,Vector2(1+.12*h,1-.15*h)*strength,0,o+Vector2(-5,-28)*hit)
		c.draw_circle(tr*Vector2(-6*h,7),3.9*strength,Color("ffb934"))
		c.draw_colored_polygon(tr*_bell,Color("8b304a"))
		c.draw_colored_polygon(tr.scaled_local(Vector2(.85,.9))*_bell,Color("ffb934"))
		Ink.stroke(c,tr*Ink.cubic(Vector2(-7,0),Vector2(-5,-3),Vector2(-9,-11),Vector2(1,-14)),Color("fffacc"),3*strength)
		Ink.stroke(c,tr*Ink.arc(Vector2(0,1),Vector2(13,3),0,PI),Color("fa6337"),3*strength)
	for i: int in 4:
		var f := (u-.12-.095*i)/.59
		if f <= 0 or f >= 1: continue
		var s := 1.0 if i%2 else -1.0
		var r := 10+30*(1-pow(1-f,3))
		var arc := Ink.arc(o+Vector2(-4,-18+14*f),Vector2(s*r,r*.78),-1.25,1.3,.19*s)
		var w := 7*sin(f*PI)
		Ink.stroke(c,arc,Color("8b304a"),w,0,1,0,.65)
		Ink.stroke(c,arc,Color("ffb934"),w*.72,.1,1,-.94*s,.5)
		Ink.stroke(c,arc,Color("fffacc"),w*.32,.16,.92,-1.36*s)
		Ink.glint(c,arc[27],Vector2(9,3)*sin(PI*f),s*.5,Color("fffacc"))


static func _dream(c: CanvasItem, o: Vector2, u: float) -> void:
	for i: int in 3:
		var f := (u-.123*i)/.75
		if f <= 0 or f >= 1: continue
		var s := 1.0 if i==1 else -1.0
		var k := (1-.3*i)*smoothstep(0,.18,f)*(1-smoothstep(.64,1,f))
		if k < .03: continue
		var at := o+Vector2(s*(33*sqrt(f)+8*sin(6*f)), -46*f+13*i*f)
		var wake := Ink.cubic(o,o+Vector2(0,-32),at+Vector2(15*s,20),at)
		Ink.stroke(c,wake,Color("7956d7"),4*k,f*.8,1)
		Ink.stroke(c,wake,Color("a9ffee"),1.8*k,f*.82,1,1)
		for side: float in [-1.0,1.0]:
			var flap := .21+.89*absf(cos(11*f+i))
			var tr := Transform2D(.48*s+.25*sin(5*f),Vector2(flap*side,1)*k,0,at)
			c.draw_colored_polygon(tr*_wing,Color("442462"))
			c.draw_colored_polygon(tr.scaled_local(Vector2(.87,.86))*_wing,Color("7956d7"))
			c.draw_colored_polygon(tr.scaled_local(Vector2(.66,.7))*_wing,Color("a9ffee"))
			Ink.glint(c,tr*Vector2(15,-12),Vector2(4,8)*k,.7*side,Color("fffed7"))


# 直接采样上下文的行动纹理，连弓弦、法球内部空隙也保留；没有另画近似轮廓。
const SOUL_SHELL := preload("res://shaders/keyword_echo.gdshader")


static func _true_echo(c: CanvasItem, t: float, ctx: Dictionary) -> void:
	if t < 0 or t >= LIFE: return
	var tex := ctx.get("action_texture") as Texture2D
	if tex == null: return
	var mat := c.material as ShaderMaterial
	if mat == null or mat.shader != SOUL_SHELL:
		mat = ShaderMaterial.new()
		mat.shader = SOUL_SHELL
		c.material = mat
	mat.set_shader_parameter("icon",tex)
	mat.set_shader_parameter("icon_size",ctx.get("action_size",Vector2(25,25)))
	mat.set_shader_parameter("phase",t/LIFE)
	var o: Vector2 = ctx.get("action",Vector2(-42,-61))
	c.draw_texture_rect(tex,Rect2(o-Vector2(46,46),Vector2(92,92)),false)
