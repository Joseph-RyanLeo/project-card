extends Sprite2D

## 三件瞬时道具跟随关键词的战斗时钟，暂停和倒拖由 sample 统一处理。
## 每件演出一个透明视口；原卡心变换、z_index 与销毁由既有 KeywordVisual 继承。
const EXTENT := 192.0 # 固定逻辑取景范围；不改变卡面尺寸
const RESOLUTION := 384 # 两倍采样，只对轮廓抗锯齿，主形不像素化
static var _glyphs := [
	PackedVector2Array([Vector2(-.6, .55), Vector2(0, 0), Vector2(.6, .55), Vector2(0, 1), Vector2(0, -1)]),
	PackedVector2Array([Vector2(-.7, 0), Vector2(0, 1), Vector2(.7, 0), Vector2(0, -1), Vector2(-.7, 0), Vector2(.7, 0)]),
	PackedVector2Array([Vector2(-.45, 1), Vector2(.6, .4), Vector2(-.45, -.1), Vector2(.6, -.6), Vector2(-.45, -1), Vector2(-.45, 1)]),
]
static var _solid_meshes := {} # 号角、骨壳跨演出复用几何；每帧只改变姿态、切口和副形
const INK := preload("res://shaders/keyword_prop.gdshader")
const BOOK_FPS := 60 # 翻页顶点形变按实战秒取样，重复施放时复用同一姿势
static var _pages := {}
static var _composite := CanvasItemMaterial.new()
var cel_edition := false # 新款沿用实体几何，声压、墨流与亡魂交给独立逐帧笔形
var kind: StringName
var life: float
var _used := 0
var _debris := ShaderMaterial.new()
var view: SubViewport
var body: Node3D
var parts: Array[MeshInstance3D] = []
var ink: ShaderMaterial
var last_time := -100.0
var vertices := PackedVector3Array()
var colors := PackedColorArray()
var normals := PackedVector3Array()


func _init(key: StringName, duration: float) -> void:
	kind = key
	life = duration
	name = "KeywordProps3D"


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_composite.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	material = _composite
	view = SubViewport.new()
	view.size = Vector2i(RESOLUTION, RESOLUTION)
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = EXTENT
	camera.position = Vector3(0,155,105)
	view.add_child(camera)
	camera.look_at(Vector3(0,8,0))
	body = Node3D.new()
	view.add_child(body)
	ink = ShaderMaterial.new()
	ink.shader = INK
	ink.set_shader_parameter("density", RESOLUTION / EXTENT)
	_debris.shader = INK
	_debris.set_shader_parameter("density", RESOLUTION / EXTENT)
	view.gui_disable_input = true
	texture = view.get_texture()
	scale = Vector2.ONE * (EXTENT / RESOLUTION)
	hide()


func _tri(a: Vector3,b: Vector3,c: Vector3,col: Color) -> void:
	var n := (c-a).cross(b-a).normalized()
	var light := n.dot(Vector3(-.45,.8,.6).normalized())
	var tone := .48 if light < -.25 else (.72 if light < .20 else (1.0 if light < .72 else 1.15))
	var linear := col.srgb_to_linear()
	for p: Vector3 in [a,c,b]:
		vertices.append(p)
		normals.append(n)
		colors.append(Color(linear.r*tone, linear.g*tone, linear.b*tone, 1))


func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,col: Color) -> void:
	_tri(a,b,c,col)
	_tri(a,c,d,col)


func _place(mesh: Mesh, mat: ShaderMaterial) -> void:
	if _used == parts.size():
		var extra := MeshInstance3D.new()
		extra.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(extra)
		parts.append(extra)
	var part := parts[_used]
	part.mesh = mesh
	part.material_override = mat
	part.show()
	_used += 1


func _flush(mat: ShaderMaterial = null) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_place(mesh, mat if mat != null else ink)
	vertices = PackedVector3Array()
	normals = PackedVector3Array()
	colors = PackedColorArray()
	return mesh


func _box(center: Vector3, size: Vector3, col: Color, pose := Transform3D.IDENTITY) -> void:
	var p: Array[Vector3] = []
	for i: int in 8: p.append(pose*(center+Vector3(1 if i&1 else -1,1 if i&2 else -1,1 if i&4 else -1)*size*.5))
	for face: Array in [[0,1,3,2],[5,4,6,7],[4,0,2,6],[1,5,7,3],[2,3,7,6],[4,5,1,0]]:
		_quad(p[face[0]],p[face[1]],p[face[2]],p[face[3]],col)


func sample(seconds: float) -> void:
	if not is_node_ready() or is_equal_approx(last_time, seconds): return
	last_time = seconds
	visible = seconds > 0.0 and seconds < life
	if not visible: return
	_used = 0
	body.transform = Transform3D.IDENTITY
	match kind:
		&"rush": _horn(seconds)
		&"incantation": _book(seconds)
		&"last_wish": _skull(seconds)
	for i: int in range(_used, parts.size()):
		parts[i].hide()
	view.render_target_update_mode = SubViewport.UPDATE_ONCE


func horn_emission() -> Dictionary:
	# 以实际三维号口和管轴投影到透明视口，副笔不会猜测模型的屏幕落点。
	if view == null or body == null: return {}
	var camera := view.get_camera_3d()
	if camera == null: return {}
	var mouth := body.to_global(_horn_center(1.0))
	var forward := body.to_global(_horn_center(1.0) + (_horn_center(1.0)-_horn_center(.96)).normalized()*20)
	var at := camera.unproject_position(mouth)*EXTENT/RESOLUTION-Vector2.ONE*EXTENT*.5
	var axis := (camera.unproject_position(forward)-camera.unproject_position(mouth)).normalized()
	return {"mouth":at,"axis":axis}


func _horn_center(u: float) -> Vector3:
	return Vector3(-29+57*u,-8+12*u+22*u*u,5+8*sin(u*PI))


func _horn(t: float) -> void:
	var rise := smoothstep(0,.32,t)
	body.rotation=Vector3(-.35,.65-.8*rise,1.1*(1-rise)-.17*sin(10*t)*rise)
	body.position=Vector3(-7, -24+30*rise,0)
	# 整体淡出预乘后的视口，保留号口、内壁与声浪彼此的深度遮挡。
	var alpha := 1.0 - smoothstep(.91, 1.28, t)
	self_modulate = Color(alpha, alpha, alpha, alpha)
	var gold := Color("d99a39")
	if _solid_meshes.has(kind):
		_place(_solid_meshes[kind], ink)
	else:
		for j: int in 44:
			var u := j/44.0
			var v := (j+1)/44.0
			var ca := _horn_center(u)
			var cb := _horn_center(v)
			var tangent := (cb-ca).normalized()
			var axis := tangent.cross(Vector3.FORWARD).normalized()
			var r0 := 2.4+15*pow(u,4)
			var r1 := 2.4+15*pow(v,4)
			for i: int in 32:
				var a := i*TAU/32
				var b := (i+1)*TAU/32
				var na := axis*cos(a)+Vector3.BACK*sin(a)
				var nb := axis*cos(b)+Vector3.BACK*sin(b)
				var band := j in [6,7,20,21,41,42,43]
				var col := Color("ffe8a1") if band else gold
				_quad(ca+na*r0,cb+na*r1,cb+nb*r1,ca+nb*r0,col)
				# 真正向内收拢的暗内膛，不以黑椭圆贴在口上。
				if j>32:
					_quad(ca+nb*(r0-1.2),cb+nb*(r1-1.2),cb+na*(r1-1.2),ca+na*(r0-1.2),Color("70402b"))
				if j==43:
					_quad(cb+na*r1,cb+na*(r1-1.2),cb+nb*(r1-1.2),cb+nb*r1,Color("fff0af"))
		_box(Vector3(-27,-8,5),Vector3(6,8,8),Color("f6cf73"))
		_solid_meshes[kind] = _flush()
	if cel_edition: return
	# 三声不等拍，卷口弧带有真实空口；最后一声分成两段。
	for j: int in 3:
		var u: float = (t-.28-[0.0,.18,.43][j])/.58
		if u<=0 or u>=1: continue
		var center := Vector3(25+40*u,30+13*u,5)
		var radius := 13+23*u
		for segment: int in 2:
			var start := -.92+segment*3.1 + .7*u
			var span := (2.8 if segment==0 else 1.7)*(1-.62*smoothstep(.45,1,u))
			_ribbon(center,radius,start,span,(5.0-j)*sin(PI*u),Color("f4cb66"),u)
	if not vertices.is_empty(): _flush()


func _ribbon(center: Vector3,r: float,start: float,span: float,width: float,col: Color,phase: float) -> void:
	for i: int in 32:
		var a := i/32.0
		var b := (i+1)/32.0
		var p := start+span*a
		var q := start+span*b
		var wa := width*pow(sin(PI*a),.65)*(1+.25*sin(a*9))
		var wb := width*pow(sin(PI*b),.65)*(1+.25*sin(b*9))
		var curl := 7*pow(a,7)*(1-phase)
		var aa := center+Vector3(cos(p)*(r-curl),sin(p)*(r-curl),6*sin(p*1.4))
		var bb := center+Vector3(cos(q)*(r-curl),sin(q)*(r-curl),6*sin(q*1.4))
		var n := Vector3(cos(p),sin(p),0)
		var m := Vector3(cos(q),sin(q),0)
		_quad(aa-n*wa,bb-m*wb,bb+m*wb,aa+n*wa,col)


func _page(side: float,angle: float,t: float,index: int,fly: float) -> void:
	var trans := Transform3D(Basis(Vector3.BACK,side*angle),Vector3.ZERO)
	var move := Vector3(side*fly*(38+index*12),fly*(20+index*8),fly*(-24+index*11))
	var col := Color("f3dfa0") if index%2==0 else Color("d7bd7d")
	for ix: int in 12:
		for iz: int in 8:
			var p: Array[Vector3]=[]
			for uv: Vector2 in [Vector2(ix,iz),Vector2(ix+1,iz),Vector2(ix+1,iz+1),Vector2(ix,iz+1)]:
				var u := uv.x/12
				var v := uv.y/8
				var at := Vector3(side*(1+29*u),2+index*.65+3*sin(u*PI)+fly*7*sin(u*4+t*9+index),-21+40*v+1.8*sin(u*3+v*4))
				p.append(trans*at+move)
			_quad(p[0],p[1],p[2],p[3],col)
	# 墨线跟随纸页平面，飞散后仍保留书页身份。
	for row: int in 5:
		var a := trans*Vector3(side*7,6+index*.65,-13+row*6)+move
		var b := trans*Vector3(side*(23-row%2*4),6+index*.65,-13+row*6)+move
		_quad(a,b,b+Vector3(0,.1,1),a+Vector3(0,.1,1),Color("94734a"))


func _glyph_point(at: Vector3, p: Vector2, layer: int) -> Vector3:
	return at + Vector3(p.x, .56 * p.y + .15 * layer, -.83 * p.y + .10 * layer)


func _book(t: float) -> void:
	var frame := floori(t * BOOK_FPS)
	t = frame / float(BOOK_FPS)
	var rise := smoothstep(0,.25,t)
	var opening := smoothstep(.10,.48,t)
	var shed := smoothstep(.83,1.38,t)
	body.position=Vector3(0,-15+22*rise,0)
	body.rotation=Vector3(.08,-.22+.18*opening,-.10)
	if _pages.has(frame):
		if _pages[frame] != null: _place(_pages[frame], ink)
		return
	# 书脊与带扣先脱开，封面按铰链翻开；不把整本书横向缩放。
	if shed<.6:
		_box(Vector3(0,1,0),Vector3(5,7,46),Color("563755"))
		for side: float in [-1.0,1.0]:
			var cover := Transform3D(Basis(Vector3.BACK,side*(1-opening)*1.48),Vector3.ZERO)
			_box(Vector3(side*16,0,0),Vector3(29,4,46),Color("543e69"),cover)
			_box(Vector3(side*29,2,0),Vector3(3,3,44),Color("cda24a"),cover)
			_box(Vector3(side*(25+10*opening),7+7*opening,2),Vector3(8,3,5),Color("efc979"))
	for side: float in [-1.0,1.0]:
		for j: int in 4:
			var fly := smoothstep(.79+j*.066,1.22+j*.06,t)
			if fly>=1: continue
			var flip := (1-opening)*1.43 + .52*sin(clampf((t-.16-j*.05)/.40,0,1)*PI)
			_page(side,flip+fly*(.9+j*.31),t,j,fly)
	# 三枚符文错拍升起，暗色底边让亮笔在近白的纸上也清晰。
	for j: int in 3:
		var u := (t - .32 - j * .07) / .72
		if u <= 0.0 or u >= 1.0: continue
		var at := Vector3((j - 1) * 17, 8 + 41 * u, 3 + 3 * sin(j * 2.0))
		var height := 6.8 * sin(PI * u)
		var path: PackedVector2Array = _glyphs[j]
		for layer: int in 2:
			var width := height * (.25 if layer == 0 else .13)
			var color := Color("155065") if layer == 0 else Color("a4ffeb")
			for i: int in path.size() - 1:
				var a := _glyph_point(at, path[i] * height, layer)
				var b := _glyph_point(at, path[i+1] * height, layer)
				var n := (b - a).cross(Vector3(0, .83, .56)).normalized() * width
				_quad(a-n, b-n, b+n, a+n, color)
	_pages[frame] = null if vertices.is_empty() else _flush()


func _skull_point(lat: float,lon: float) -> Vector3:
	var y := 8+27*cos(lat)
	var width := 25.0*(.78+.22*smoothstep(-14,12,y))
	return Vector3(width*sin(lat)*cos(lon),y,19*sin(lat)*sin(lon))


func _skull(t: float) -> void:
	var rise := smoothstep(0,.38,t)
	var decay := smoothstep(.61,1.25,t)
	body.position=Vector3(0,-30+36*rise,0)
	body.rotation=Vector3(-.36,.22-.24*rise,-.18*(1-rise))
	ink.set_shader_parameter("cut",33-70*decay)
	ink.set_shader_parameter("floor_y",34-66*rise)
	var bone := Color("dfd2b1")
	if _solid_meshes.has(kind):
		_place(_solid_meshes[kind], ink)
	else:
		for row: int in 40:
			for column: int in 72:
				var a := row*PI/40
				var b := (row+1)*PI/40
				var c := column*TAU/72
				var d := (column+1)*TAU/72
				var mid := _skull_point((a+b)*.5,(c+d)*.5)
				# 真空眼窝、梨形鼻孔；背面头壳保留，孔内有暗处深度。
				if mid.z>7:
					var eye := pow((absf(mid.x)-10)/7.6,2)+pow((mid.y-7)/7.0,2)
					if eye<1 or (mid.y<4 and mid.y> -6 and absf(mid.x)<3.8*(1-(mid.y+6)/16)): continue
				if mid.y< -9 and mid.z>0: continue
				_quad(_skull_point(a,c),_skull_point(b,c),_skull_point(b,d),_skull_point(a,d),bone)
		for side: float in [-1.0,1.0]:
			var center := Vector3(side*10,7,5)
			for i: int in 32:
				var a := i*TAU/32
				var b := (i+1)*TAU/32
				var aa := Vector3(side*10+7.8*cos(a),7+7.3*sin(a),16)
				var bb := Vector3(side*10+7.8*cos(b),7+7.3*sin(b),16)
				_tri(center,aa,bb,Color("302c39"))
		# 上牙床与马蹄形下颌，牙齿有可见缝隙。
		for i: int in 9:
			var angle := -.95+i*1.9/8
			var x := 15*sin(angle)
			var z := 13*cos(angle)
			_box(Vector3(x,-9,z),Vector3(2.7,6+(i%3)*.5,4),Color("eee0ba"))
			_box(Vector3(x,-18,z-1),Vector3(2.6,4,4),bone)
		for j: int in 22:
			var a := -.5+j*4.14/22
			var b := -.5+(j+1)*4.14/22
			var p := Vector3(18*cos(a),-21,13*sin(a))
			var q := Vector3(18*cos(b),-21,13*sin(b))
			_quad(p,q,q+Vector3(0,5,0),p+Vector3(0,5,0),Color("b3a382"))
		_solid_meshes[kind] = _flush()
	# 碎渣从当前侵蚀前沿出生；各自寿命不同，不整层透明淡出。
	for i: int in 46:
		var birth := .64+i*.0105
		var u := (t-birth)/(.25+.12*fmod(i*.61,1))
		if u<=0 or u>=1: continue
		var seed := sin(i*17.17)
		var at := Vector3(26-54*(birth-.64)/.50+u*42,-8+34*fmod(i*.618,1)+u*(8+seed*12),9+seed*10+u*9)
		var r := (1.1+fmod(i*.37,1)*1.5)*(1-u)
		_tri(at+Vector3(-r,-r,0),at+Vector3(r,.5*r,r),at+Vector3(0,r,-r),bone if i%3 else Color("85b4ad"))
	if not vertices.is_empty(): _flush(_debris)
