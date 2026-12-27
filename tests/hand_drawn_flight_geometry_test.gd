extends SceneTree

## 并行计算和同步参考使用相同路径，覆盖同帧多次采样、倒拖、提前移除与参数原地修改。
const Flight = preload("res://scripts/battle/hand_drawn/flight.gd")
const Catalog = Flight.Catalog
const PATH := [Vector2(67.5, 155), Vector2(140, 22), Vector2(283.5, 86)]
const DELAY := .31 # 固定到达时刻，前后均取样
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if ok: return
	failures += 1
	push_error(label)


func _run() -> void:
	var layer := Node2D.new()
	root.add_child(layer)
	for key: StringName in [&"dark_repeat", &"water_spread", &"wood_pierce", &"light_reflect"]:
		for index: int in 3:
			var shot := Flight.new()
			shot.configure(key, Catalog.ACTION_STYLE, PackedVector2Array(PATH), index, Catalog.Profiles.get_profile(key), DELAY)
			layer.add_child(shot)
	for seconds: float in [.12, .31, .4, .63, 1.2, .08]:
		for shot: Flight in layer.get_children():
			shot.update_visual(.5, DELAY*.5)
			shot.update_visual(seconds/DELAY, seconds)
		await process_frame
		for shot: Flight in layer.get_children():
			# 无窗口模式未必有绘制回调，显式等待本次采样。
			shot._cel.join()
			var got := shot._cel.surface
			var expected: Flight.Surface = Catalog.ART[shot.key].Cel.build(shot.points, shot.progress, seconds, DELAY, shot.sequence)
			var label := "%s 第 %d 发，%.2f 秒" % [shot.key, shot.sequence, seconds]
			if expected == null or got == null:
				_check(expected == got, label + " 消散后不得残留旧面")
				continue
			_check(got._vertices == expected._vertices and got._indices == expected._indices
				and got._colors == expected._colors and got._glows == expected._glows
				and got._particles == expected._particles and got._tints == expected._tints, label + " 同帧笔面不一致")
	for shot: Flight in layer.get_children():
		shot.update_visual(.75, DELAY*.75)
		var pending := shot._cel
		shot.free()
		_check(pending.task == -1, "移除时必须收回未绘制的任务")
	var profile := Catalog.Profiles.get_profile(&"magic_attack")
	for length: float in [.35, .71, .35]:
		profile.trail_length = length
		var shot := Flight.new()
		shot.configure(&"magic_attack", Catalog.ACTION_STYLE, PackedVector2Array(PATH), 0, profile, DELAY)
		_check(is_equal_approx(shot.ribbon.ink.get_shader_parameter("trail_length"), length), "草稿改动须立即刷新光带参数")
		shot.free()
	layer.free()
	print("手绘并行笔面及光带参数：", failures, " 项失败")
	quit(1 if failures else 0)
