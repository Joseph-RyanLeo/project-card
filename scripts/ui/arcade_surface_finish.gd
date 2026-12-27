extends Control

## 原稿上方的整像素结构细节；不烘焙或缩放用户素材，也不接收输入。
enum Kind { CONSOLE, HERO, TASK, RULEBOOK, COLLECTION, POWER }

const CONSOLE_LABEL := Rect2(184, 414, 196, 16) # 主机前面板中央铭牌，位于卡带接口下方且不遮挡玻璃
const HERO_LABEL := Rect2(32, 5, 118, 94) # 蓝色横卡带中央内页，避开原稿压边
const TASK_LABEL := Rect2(8, 18, 59, 64) # 棕色主线卡带中央内页；支线向上8像素

var kind: Kind = Kind.CONSOLE
var short_task := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	match kind:
		Kind.CONSOLE: _console()
		Kind.HERO: _hero()
		Kind.TASK: _task()
		Kind.RULEBOOK: _book(false)
		Kind.COLLECTION: _book(true)
		Kind.POWER: _power()


func _line(from: Vector2, to: Vector2, color: String) -> void:
	draw_line(from, to, Color(color), 1.0, false)


func _bevel(bounds: Rect2, light: String, dark: String) -> void:
	_line(bounds.position, Vector2(bounds.end.x - 1, bounds.position.y), light)
	_line(bounds.position, Vector2(bounds.position.x, bounds.end.y - 1), light)
	_line(Vector2(bounds.position.x, bounds.end.y - 1), bounds.end - Vector2.ONE, dark)
	_line(Vector2(bounds.end.x - 1, bounds.position.y), bounds.end - Vector2.ONE, dark)


func _wash(bounds: Rect2, top: Color, bottom: Color) -> void:
	draw_polygon(PackedVector2Array([bounds.position, Vector2(bounds.end.x, bounds.position.y), bounds.end, Vector2(bounds.position.x, bounds.end.y)]), PackedColorArray([top, top, bottom, bottom]))


func _screw(at: Vector2, brass := false) -> void:
	draw_rect(Rect2(at - Vector2(3, 3), Vector2(7, 7)), Color("44363d"))
	draw_rect(Rect2(at - Vector2(2, 2), Vector2(5, 5)), Color("af9361" if brass else "9eabb0"))
	_line(at - Vector2(2, 2), at + Vector2(1, -2), "e9d4a1" if brass else "dee5d6")
	_line(at - Vector2(1, 0), at + Vector2(1, 0), "655142" if brass else "555660")


func _console() -> void:
	_wash(Rect2(4, 8, 556, 370), Color(1, 0.91, 0.72, 0.10), Color(0.11, 0.08, 0.13, 0.20))
	_wash(Rect2(23, 22, 518, 337), Color(1, 0.72, 0.60, 0.11), Color(0.10, 0.02, 0.09, 0.20))
	_bevel(Rect2(22, 22, 520, 337), "ffb6a46b", "74162b")
	_bevel(Rect2(40, 39, 486, 279), "5d343f", "f0a28680")
	_bevel(Rect2(45, 44, 476, 269), "1e1720", "7f4653")
	_line(Vector2(26, 367), Vector2(537, 367), "7e6e6860")
	_line(Vector2(26, 369), Vector2(537, 369), "fff3d080")
	_wash(Rect2(4, 430, 555, 59), Color(1, 0.91, 0.72, 0.14), Color(0.10, 0.08, 0.14, 0.18))
	for row: int in 6:
		var y := 439 + row * 8
		_line(Vector2(118, y), Vector2(167, y), "4b3e4260")
		_line(Vector2(179, y), Vector2(398, y), "4b3e4270")
		_line(Vector2(119, y + 1), Vector2(167, y + 1), "fff4cf70")
		_line(Vector2(180, y + 1), Vector2(399, y + 1), "fff4cf70")
	for bounds: Rect2 in [Rect2(96, 397, 188, 15), Rect2(295, 400, 81, 8), Rect2(388, 400, 81, 8)]:
		_bevel(bounds, "80716c", "fff1cc")
		_line(bounds.position + Vector2(3, 2), Vector2(bounds.end.x - 4, bounds.position.y + 2), "4b404b")
	for at: Vector2 in [Vector2(32, 32), Vector2(533, 32), Vector2(32, 348), Vector2(533, 348)]: _screw(at)
	_bevel(CONSOLE_LABEL.grow(3), "6e313a", "ffc3a087")
	draw_rect(CONSOLE_LABEL.grow(2), Color("302a32"))
	_bevel(CONSOLE_LABEL.grow(1), "b99b70", "6d5250")
	for x: int in [177, 387]: _screw(Vector2(x, CONSOLE_LABEL.get_center().y), true)
	_line(Vector2(24, 490), Vector2(538, 490), "aaa58c")
	_line(Vector2(24, 492), Vector2(538, 492), "272633a0")


func _hero() -> void:
	_wash(Rect2(3, 3, 24, 103), Color(0.70, 0.93, 1.0, 0.13), Color(0.01, 0.06, 0.20, 0.16))
	_wash(Rect2(153, 3, 24, 103), Color(0.70, 0.93, 1.0, 0.06), Color(0.01, 0.06, 0.20, 0.28))
	_bevel(Rect2(3, 3, 174, 103), "9bd9ee99", "242947")
	_bevel(Rect2(30, 3, 122, 99), "263346", "a4c5d5")
	_line(Vector2(33, 101), Vector2(148, 101), "22263b")
	for x: int in [6, 156]:
		for y: int in range(36, 89, 8):
			_line(Vector2(x, y), Vector2(x + 16, y), "1a255870")
			_line(Vector2(x, y + 2), Vector2(x + 16, y + 2), "a0c6f14d")
	_bevel(Rect2(36, 110, 108, 8), "202d59", "6e91b5")
	_line(Vector2(6, 123), Vector2(171, 123), "b5d8e58c")
	for at: Vector2 in [Vector2(16, 18), Vector2(164, 18)]:
		draw_rect(Rect2(at, Vector2(2, 8)), Color("c9e5df80"))


func _task() -> void:
	var top := 8.0 if short_task else 16.0
	var label := Rect2(7, top, 61, 67)
	# 顶部触点、下方触点和主支线长度继续使用各自图集；只描壳与贴纸接缝。
	_wash(Rect2(3, top - 3, 69, 73), Color(1, 0.83, 0.59, 0.10), Color(0.10, 0.04, 0.10, 0.23))
	_bevel(Rect2(3, top - 3, 69, 73), "aa897a", "2d222e")
	_bevel(label, "38282d", "cfb081")
	_line(Vector2(10, top + 2), Vector2(63, top + 2), "fff0c04d")
	_line(Vector2(10, top + 65), Vector2(63, top + 65), "4b332970")
	for x: int in [5, 69]:
		draw_rect(Rect2(x, top + 4, 1, 51), Color("211e2d60"))
	if top + 81 < size.y - 2:
		_bevel(Rect2(30, top + 74, 15, 4), "211d29", "b3917b")
		for x: int in range(10, 67, 8): _line(Vector2(x, size.y - 5), Vector2(x, size.y - 2), "f6d27990")


func _book(vertical: bool) -> void:
	var bounds := Rect2(Vector2(3, 2), size - Vector2(6, 5))
	_bevel(bounds, "f2c17c80", "241b29c0")
	_wash(bounds, Color(1, 0.84, 0.63, 0.08), Color(0.12, 0.04, 0.09, 0.17))
	if vertical:
		for y: int in [21, 26, 580, 585]:
			_line(Vector2(21, y), Vector2(size.x - 7, y), "ffdf9a88")
		_line(Vector2(24, 40), Vector2(24, size.y - 42), "58232b70")
		_line(Vector2(size.x - 9, 40), Vector2(size.x - 9, size.y - 42), "f7ce8360")
	else:
		for x: int in [22, 29, 526, 533]: _line(Vector2(x, 5), Vector2(x, size.y - 5), "e5d4a36b")


func _power() -> void:
	# 方形像素轮廓沿原稿圆钮分段，保留红色键帽与金色电源符号。
	for y: int in 6:
		var inset: int = [13, 8, 5, 3, 2, 1][y]
		_line(Vector2(inset + 3, y + 4), Vector2(44 - inset, y + 4), "ffdc8d65")
	_line(Vector2(11, 40), Vector2(34, 40), "5d263b90")
