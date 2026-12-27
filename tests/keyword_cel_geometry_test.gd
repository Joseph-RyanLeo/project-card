extends SceneTree

## 用原画实际顶点核查自交、退化和切割片，避免画面漏色而功能断言仍通过。
const Cels = preload("res://scripts/battle/hand_drawn/keyword_cels.gd")
const Magic = preload("res://scripts/battle/hand_drawn/keyword_magic.gd")
const Catalog = preload("res://scripts/battle/hand_drawn/catalog.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	for key: StringName in Catalog.KEYWORDS:
		var peak := Catalog.peak(key,Catalog.KEYWORD_STYLE)
		_check(peak > 0 and peak < Catalog.life(key), "新版关键帧须在动作时间内 " + key)
	for shape: PackedVector2Array in [Magic.Auras._flame,Magic.Auras._smoke,Magic.Auras._moon,
			Magic.Signs._snore,Magic.Signs._drop,Magic.Signs._hearth]:
		_check(not Geometry2D.triangulate_polygon(shape).is_empty(), "新版状态笔面可三角化")
	for shape: PackedVector2Array in Magic.Impacts._soul_head:
		_check(not Geometry2D.triangulate_polygon(shape).is_empty(), "遗愿每个色层均可三角化")
		var n := Vector2(.8,-.6)
		for frame: int in 31:
			for side: float in [-1.0,1.0]:
				var at := n*(-3+side*7*frame/30.0)
				var a := n.orthogonal()*240
				var b := n*side*240
				var clip := PackedVector2Array([at-a,at+a,at+a+b,at-a+b])
				for part: PackedVector2Array in Geometry2D.intersect_polygons(shape,clip):
					if part.size() >= 3:
						_check(not Geometry2D.triangulate_polygon(part).is_empty(), "遗愿抽离碎片可三角化")
	for layers: Array in [Cels._pressure,Cels._ink_plume,Cels._soul_sail,Cels._dream_z,Cels._fatigue_drop,Cels._hearth_flame,Cels._smoke_lobe]:
		for shape: PackedVector2Array in layers:
			_check(not Geometry2D.triangulate_polygon(shape).is_empty(), "主形每个色层均可三角化")
			for frame: int in 31:
				var u := frame/30.0
				for n: Vector2 in [Vector2(.4,1).normalized(),Vector2(.7,1).normalized(),Vector2(.6,1).normalized(),Vector2(.5,1).normalized(),Vector2(0,1)]:
					var tangent := n.orthogonal()
					for side: float in [-1.0,1.0]:
						var at := n*(-17+side*7*u)
						var clip := PackedVector2Array([at-tangent*240,at+tangent*240,at+tangent*240+n*side*240,at-tangent*240+n*side*240])
						for part: PackedVector2Array in Geometry2D.intersect_polygons(shape,clip):
							if part.size() >= 3:
								_check(not Geometry2D.triangulate_polygon(part).is_empty(), "解除切口产生的残片可三角化")
	print("关键词主形几何：%d 项，%d 失败"%[checks,failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(label)
