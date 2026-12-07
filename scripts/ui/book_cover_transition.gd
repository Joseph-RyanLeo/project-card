extends Control

## 局外书册共用开合。闭合素材始终按原生像素绘制，展开书围绕自己的书脊投影。
const Art = preload("res://scripts/ui/arcade_monitor.gd")
const CLOSED_SLIDE_SECONDS := 0.26 # 闭合侧面在画面上沿与书脊位置之间滑动的时长
const PAPER_BLEND := Vector2(0.08, 0.54) # 侧面纹理融进正面纸边和书封的开合进度
const TAB_BLEND := Vector2(0.30, 0.75) # 细色条与对应纸面书签交接的开合进度

class SurfacePiece:
	var image: TextureRect
	var closed_bounds: Rect2
	var open_bounds: Rect2

class BookmarkPiece:
	var image: TextureRect
	var source: Rect2
	var tab: Control

var spread: Control
var dim: ColorRect
var animating := false
var _closed_face: Control
var _surface_pieces: Array[SurfacePiece] = []
var _bookmark_pieces: Array[BookmarkPiece] = []
var _closed_art: Texture2D
var _closed_origin: Vector2
var _open_cover: Rect2
var _open_paper_x: float
var _paper_z: int
var _dim_alpha: float


func setup(cover_bounds: Rect2, closed_art: Texture2D, dim_alpha: float) -> void:
	name = "BookCoverTransition"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim_alpha = dim_alpha
	_open_cover = cover_bounds
	_closed_art = closed_art
	dim = ColorRect.new()
	dim.name = "BookDim"
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	spread = Control.new()
	spread.name = "OpenSpread"
	spread.pivot_offset.x = cover_bounds.get_center().x
	spread.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(spread)
	spread.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var closed_size := closed_art.get_size()
	_closed_origin = (cover_bounds.get_center() - closed_size * 0.5).round()
	_closed_face = Control.new()
	_closed_face.name = "ClosedBookFace"
	_closed_face.position = _closed_origin
	_closed_face.size = closed_size
	_closed_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_closed_face)
	_closed_face.hide()
	dim.color = Color(0, 0, 0, _dim_alpha)


func map_details(closed_paper: Rect2i, paper_edges_x: Vector3i, open_paper_top: float, marks: Array[Rect2i], tabs: Array, paper_z: int) -> void:
	_open_paper_x = paper_edges_x.z
	_paper_z = paper_z
	var unmarked := _closed_art.get_image()
	for mark: Rect2i in marks:
		# 色条单独移动，从紧邻色条的同一列还原被遮住的纸纹。
		var row := unmarked.get_region(Rect2i(mark.position - Vector2i(0, 1), Vector2i(mark.size.x, 1)))
		for y: int in range(mark.position.y, mark.end.y):
			unmarked.blit_rect(row, Rect2i(Vector2i.ZERO, row.get_size()), Vector2i(mark.position.x, y))
	var surface := ImageTexture.create_from_image(unmarked)
	_build_surfaces(surface, closed_paper, paper_edges_x, open_paper_top)
	for index: int in marks.size():
		var piece := BookmarkPiece.new()
		piece.source = Rect2(marks[index])
		piece.image = _add_slice(_closed_art, piece.source)
		piece.tab = tabs[index] as Control
		_bookmark_pieces.append(piece)


func _build_surfaces(surface: Texture2D, paper: Rect2i, edges: Vector3i, open_paper_top: float) -> void:
	var size_px := Vector2i(surface.get_size())
	var middle := paper.position.x + paper.size.x / 2
	var paper_middle := (paper.position.x + middle) / 2
	var outer_cover := Rect2i(0, 0, paper.position.x, size_px.y)
	var lower_layer := Rect2i(paper.position.x, paper.position.y, paper_middle - paper.position.x, paper.size.y)
	var upper_layer := Rect2i(paper_middle, paper.position.y, middle - paper_middle, paper.size.y)
	var top_cover := Rect2i(paper.position.x, 0, middle - paper.position.x, paper.position.y)
	var bottom_cover := Rect2i(paper.position.x, paper.end.y, middle - paper.position.x, size_px.y - paper.end.y)
	var open_paper_bottom := open_paper_top + paper.size.y
	var cover_start := _open_cover.position
	var cover_bottom := _open_cover.end.y
	var closed_bounds := [outer_cover, lower_layer, upper_layer, top_cover, bottom_cover]
	var open_bounds := [
		Rect2(cover_start, Vector2(edges.x - cover_start.x, _open_cover.size.y)),
		Rect2(edges.x, open_paper_top, edges.y - edges.x, paper.size.y),
		Rect2(edges.y, open_paper_top, edges.z - edges.y, paper.size.y),
		Rect2(edges.x, cover_start.y, edges.z - edges.x, open_paper_top - cover_start.y),
		Rect2(edges.x, open_paper_bottom, edges.z - edges.x, cover_bottom - open_paper_bottom),
	]
	for side: int in 2:
		for index: int in closed_bounds.size():
			var source := Rect2(closed_bounds[index])
			var target: Rect2 = open_bounds[index]
			if side == 1:
				source.position.x = size_px.x - source.end.x
				target.position.x = 2.0 * spread.pivot_offset.x - target.end.x
			var piece := SurfacePiece.new()
			piece.closed_bounds = source
			piece.open_bounds = Rect2(target.position - _closed_origin, target.size)
			piece.image = _add_slice(surface, source)
			_surface_pieces.append(piece)


func _add_slice(source: Texture2D, bounds: Rect2) -> TextureRect:
	var texture := AtlasTexture.new()
	texture.atlas = source
	texture.region = bounds
	texture.filter_clip = true
	return Art.picture(_closed_face, texture, bounds)


func animate(opening: bool, seconds: float) -> void:
	animating = true
	spread.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	var above_screen := -_closed_face.size.y
	var start := 0.0 if opening else 1.0
	_slide_closed_face(above_screen if opening else _closed_origin.y)
	_apply_openness(start)
	var motion := create_tween()
	if opening:
		motion.tween_method(_slide_closed_face, above_screen, _closed_origin.y, CLOSED_SLIDE_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	motion.tween_method(_apply_openness, start, 1.0 - start, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if not opening:
		motion.tween_method(_slide_closed_face, _closed_origin.y, above_screen, CLOSED_SLIDE_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await motion.finished
	spread.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	animating = false


func _slide_closed_face(y: float) -> void:
	_closed_face.position.y = roundf(y)


func _apply_openness(openness: float) -> void:
	# 用同一角度推进双页投影和各条书边。每条书边收进书封或纸叠上自己的范围。
	var angle := openness * PI * 0.5
	var half_spread := roundf(_open_cover.size.x * 0.5 * sin(angle))
	spread.visible = half_spread > 0.0
	var projection := half_spread * 2.0 / _open_cover.size.x
	spread.scale.x = maxf(1.0 / _open_cover.size.x, projection)
	_closed_face.visible = openness < 1.0
	var edge_alpha := 1.0 - smoothstep(PAPER_BLEND.x, PAPER_BLEND.y, openness)
	for piece: SurfacePiece in _surface_pieces:
		_place_slice(piece.image, piece.closed_bounds, piece.open_bounds, projection, edge_alpha)
	var tab_alpha := smoothstep(TAB_BLEND.x, TAB_BLEND.y, openness)
	for piece: BookmarkPiece in _bookmark_pieces:
		var bounds := _visible_bookmark_bounds(piece.tab)
		_place_slice(piece.image, piece.source, Rect2(bounds.position - _closed_origin, bounds.size), projection, 1.0 - tab_alpha)
		piece.tab.modulate.a = tab_alpha
	dim.color = Color(0, 0, 0, _dim_alpha * smoothstep(0.0, 1.0, openness))


func _visible_bookmark_bounds(tab: Control) -> Rect2:
	var bounds := tab.get_rect()
	if tab.z_index < _paper_z:
		if bounds.get_center().x < spread.pivot_offset.x:
			bounds.end.x = _open_paper_x
		else:
			var edge := 2.0 * spread.pivot_offset.x - _open_paper_x
			bounds.size.x = bounds.end.x - edge
			bounds.position.x = edge
	return bounds


func _place_slice(image: TextureRect, start: Rect2, target: Rect2, progress: float, alpha: float) -> void:
	# 两端分别取整，让相邻纸层共用一条边，避免露出一像素的空隙。
	var top_left := start.position.lerp(target.position, progress)
	var bottom_right := start.end.lerp(target.end, progress)
	var spine_x := _closed_face.size.x * 0.5
	# 纸边余厚比纸面展开收得更快，边缘在翻开的前半程就靠近对应纸层。
	var tuck := progress * (1.0 - progress)
	top_left.x -= (start.position.x - spine_x) * tuck
	bottom_right.x -= (start.end.x - spine_x) * tuck
	image.position = top_left.round()
	image.size = bottom_right.round() - image.position
	image.modulate.a = alpha
