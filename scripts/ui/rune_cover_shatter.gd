extends MultiMeshInstance2D

const Cover = preload("res://scripts/ui/rune_reveal_cover_style.gd")
const SHATTER = preload("res://shaders/rune_cover_shatter.gdshader")
const LIFETIME := 0.56 # 从残片分离到最后的细粉消失，单位为秒
static var _grid: MultiMesh


func play(center: Vector2, coating: Image, scraped: PackedByteArray) -> void:
	position = center
	scale = Vector2.ONE / Cover.MASK_SCALE
	z_index = 96 # 残片压在符文和镭射上，跟随检视卡面一起震动
	if _grid == null:
		# 所有槽共享同一张检视像素网格，各自的最后一刀只写入独立材质。
		_grid = MultiMesh.new()
		_grid.transform_format = MultiMesh.TRANSFORM_2D
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE
		_grid.mesh = quad
		_grid.instance_count = Cover.MASK_SIZE * Cover.MASK_SIZE
		for i in _grid.instance_count:
			var pixel := Vector2(i % Cover.MASK_SIZE, i / Cover.MASK_SIZE)
			var offset := pixel + Vector2.ONE * (0.5 - Cover.MASK_SIZE * 0.5)
			_grid.set_instance_transform_2d(i, Transform2D(0.0, offset))
	multimesh = _grid
	var effect := ShaderMaterial.new()
	effect.shader = SHATTER
	effect.set_shader_parameter("remaining_mask", ImageTexture.create_from_image(Cover.create_mask_image(scraped, true)))
	if coating != null:
		effect.set_shader_parameter("coating", ImageTexture.create_from_image(coating))
	effect.set_shader_parameter("progress", 0.0)
	material = effect
	var tween := create_tween()
	tween.tween_property(effect, "shader_parameter/progress", 1.0, LIFETIME)
	tween.tween_callback(queue_free)
