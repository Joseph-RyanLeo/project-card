extends Node2D

## 同一个检视浮层收集所有刀头碎屑，快速拖刮也只需要一个绘制节点。
const MAX_CHIPS := 48 # 连续刮擦时同时存活的碎屑上限
const CHIP_GRAVITY := 245.0 # 碎屑下坠加速度
const MAX_PER_CONTACT := 3 # 单次斜刃接触最多扬起三粒
var _rng := RandomNumberGenerator.new()
var _chips: Array[Dictionary] = []


func emit_pixels(surface: InspectionCardSurface, origin: Vector2, pixel_size: Vector2, pixels: Array[Vector2i], coating: Image) -> void:
	var to_local_canvas := get_global_transform_with_canvas().affine_inverse()
	# 沿新刮掉的像素分段取样，碎屑的出生点和颜色始终来自同一格。
	var count := mini(MAX_PER_CONTACT, ceili(pixels.size() / 12.0)) # 窄擦痕约每十二格扬起一粒
	for index: int in count:
		var pixel := pixels[_rng.randi_range(index * pixels.size() / count, (index + 1) * pixels.size() / count - 1)]
		var color := coating.get_pixelv(pixel)
		if color.a == 0.0:
			continue
		var contact := origin + (Vector2(pixel) + Vector2.ONE * 0.5) * pixel_size
		var point := to_local_canvas * surface.card_canvas_point(contact)
		var direction := Vector2.UP.rotated(_rng.randf_range(-1.42, 1.42)) # 刀锋两侧展开约 160 度，兼有低飞和上扬
		var velocity := direction * _rng.randf_range(52.0, 123.0) # 每粒独立初速，单位为画布像素每秒
		var lifetime := _rng.randf_range(0.22, 0.41) # 随机错开落下和消失的时间
		if _chips.size() >= MAX_CHIPS:
			_chips.pop_front()
		var side := _rng.randi_range(2, 3) # 先扬起两至三像素的方块，末段缩成单像素
		_chips.append({"origin": point, "velocity": velocity, "age": 0.0, "life": lifetime, "side": side, "color": color})
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	for index: int in range(_chips.size() - 1, -1, -1):
		_chips[index].age += delta
		if _chips[index].age >= _chips[index].life: _chips.remove_at(index)
	set_process(not _chips.is_empty())
	queue_redraw()


func _draw() -> void:
	for chip: Dictionary in _chips:
		var age := float(chip.age)
		var point: Vector2 = chip.origin + (chip.velocity as Vector2) * age + Vector2.DOWN * CHIP_GRAVITY * age * age * 0.5
		var shrink := smoothstep(0.35, 1.0, age / chip.life)
		var size := Vector2.ONE * roundi(lerpf(chip.side, 1.0, shrink))
		draw_rect(Rect2((point - size * 0.5).round(), size), chip.color)
