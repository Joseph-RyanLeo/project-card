extends Node2D

## 闪光进入镜头处理，时间轴最后绘制。隐藏操作提示不影响演出。
const Beats = preload("beats.gd")
const Ink = preload("res://scripts/battle/hand_drawn/ink.gd")
const Type = preload("res://scripts/ui/ui_typography.gd")
const IVORY := Color("fff1d1")
const BRASS := Color("ebbb78")
const PALE := Color("bac6da")
const MARGIN := 39.0 # 时间轴左右留白，按 720p 设计
@onready var demo := get_parent()
@onready var flares: Node2D = $"../Flares"


func _ready() -> void:
	flares.draw.connect(_flashes)


func _star(at: Vector2, span: Vector2, tilt: float, color: Color) -> void:
	Ink.glint(flares, at, span*1.4, tilt, Color(color,.15))
	Ink.glint(flares, at, span, tilt, color)
	Ink.glint(flares, at, span*.73, tilt, Color.WHITE)


func _flashes() -> void:
	var t: float = demo.seconds
	var cam: Camera3D = demo.eye
	var scale_y := get_viewport_rect().size.y / 720.0
	var center := cam.unproject_position(Vector3(0,.87,0))
	var slash := t - Beats.SWEEP
	var hit := t - Beats.BREAK
	var warn := t - Beats.FALL + .36
	if warn >= 0.0 and warn < .34:
		var k := 1.0 - smoothstep(.045,.34,warn)
		flares.draw_arc(center, (48+61*(1.-pow(1.-warn/.34,3.)))*scale_y,0,TAU,120,
				Color(IVORY,k),2.3*scale_y,true)
		# 长横芒和细竖芒各自收尖，预告期间可以一直看见施术者。
		_star(center, Vector2(325,24)*scale_y*k, -.24, IVORY)
		_star(center, Vector2(12,110)*scale_y*k, -.24, IVORY)
	if slash >= -.12 and slash < .14:
		_star(center, Vector2(144,37)*scale_y*Beats.after(slash+.12,.26), .31, Color("bbfffb"))
	for i: int in Beats.STONES.size():
		var spark := Beats.after(t-Beats.sweep_contact(i),.15) if i % 3 == 0 else 0.0
		if spark > 0:
			var at := cam.unproject_position(Beats.STONES[i]+Vector3.UP*.74)
			_star(at,Vector2(18+7*sin(i),48+14*cos(i))*spark*scale_y,.2+i*.11,Color("94ffe6"))
	if hit >= 0 and hit < .134:
		var k := Beats.after(hit,.134)
		_star(center,Vector2(301,66)*scale_y*k, -.14, Color("dcefff"))
	for i: int in 3:
		var at := cam.unproject_position(Beats.ember(t,i))
		_star(at, Vector2(14,21)*scale_y, t*TAU/Beats.LOOP,Color("ffce72"))


func fraction(pixel_x: float) -> float:
	var size := get_viewport_rect().size
	var margin := MARGIN * size.y / 720.0
	return clampf((pixel_x-margin)/(size.x-2*margin),0,1)


func _label(text: String, x: float, y: float, pixels: int, tint: Color) -> void:
	var pos := Vector2(roundf(x),roundf(y))
	draw_string_outline(Type.font(),pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,4,Color("060b19bb"))
	draw_string(Type.font(),pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,tint)


func _draw() -> void:
	var size := get_viewport_rect().size
	var density := size.y / 720.
	var w := size.x / density
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE*density)
	var t: float = demo.seconds
	# 暗底只留在窄边带上，飞到屏幕边缘的亮片不会盖住读数。
	for j: int in 16:
		var shade := Color(.016,.024,.059,.58*(1.-smoothstep(0,16,j)))
		draw_rect(Rect2(0,720-(j+1)*6,w,6),shade)
		draw_rect(Rect2(0,j*5,w,5),shade)
	var phase := 2 if t >= Beats.MARKS[2] else (1 if t >= Beats.MARKS[1] else 0)
	var accent: Color = [Color("87f9d7"),Color("87dfff"),Color("ffd282")][phase]
	var emblem := Vector2(MARGIN+12,46)
	draw_arc(emblem,13,0,TAU,48,BRASS,1.4,true)
	Ink.glint(self,emblem,Vector2(10,21),.31,IVORY)
	_label("烬潮", MARGIN+41, 55, 26, IVORY)
	_label("余 烬 秘 渊   /   术 式 演 练", MARGIN+115, 51, 14, BRASS)
	for i: int in 3:
		_label("%d   %s" % [i+1,Beats.NAMES[i]], w-MARGIN-270+i*100,52,16,
				accent if phase == i else PALE)
	var length := w - MARGIN*2
	var at := Vector2(MARGIN,649)
	var cursor := at + Vector2.RIGHT * length * t / Beats.LOOP
	draw_line(at,at+Vector2.RIGHT*length,Color("667186"),2)
	draw_line(at,cursor,accent,2)
	for i: int in 3:
		var pos: Vector2 = at+Vector2.RIGHT*length*Beats.CUES[i]/Beats.LOOP
		Ink.glint(self,pos,Vector2(8,10),0,IVORY)
	draw_circle(cursor,5,accent)
	draw_circle(cursor,2.4,Color("152137"))
	_label("空格  %s      R  重播      S  变速      ← →  逐帧      右拖  转视角      H  隐藏" %
			("暂停" if demo.playing else "播放"), MARGIN,685,15,PALE)
	_label("%s    /    %05.2f s" % ["1×" if demo.rate == 1.0 else "¼×",t],w-MARGIN-122,685,16,IVORY)
