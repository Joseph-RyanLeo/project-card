extends RefCounted

## 局内收藏和局外珍藏册共用行动签原图、像素对齐及两类筛选书签的回弹。
const BOARD := preload("res://assets/stage_6_5/page_tabs.png")
const BOARD_REGION := Rect2(34, 22, 34, 66) # 局内图集里的原尺寸行动签底板
const ICONS: Array[Texture2D] = [
	preload("res://assets/actions/action_melee.png"),
	preload("res://assets/actions/action_ranged.png"),
	preload("res://assets/actions/action_magic.png"),
	preload("res://assets/actions/action_heal.png"),
	preload("res://assets/actions/action_defense.png"),
]
const NAMES: Array[String] = ["近战", "远程", "法术", "治疗", "防御"]
const STEP_X := 42 # 相邻行动书签左边缘的间距
const SELECTED_LIFT := 8 # 选中时向上抬起的原生像素数
const ICON_ORIGIN := Vector2(5, 5) # 图标对齐框在单个书签里的起点
const ICON_FRAME_SIZE := Vector2(25, 28) # 以最长的图标为对齐框，各纹理保持自己的尺寸
const OVERSHOOT_PIXELS := 2.0 # 抽出与缩回时越过目标的像素数
const OVERSHOOT_SECONDS := 0.14 # 书签到达越位位置的时长
const SETTLE_SECONDS := 0.08 # 从越位位置回弹到目标的时长
const MOTION_SECONDS := OVERSHOOT_SECONDS + SETTLE_SECONDS


static func icon_rect(action: int) -> Rect2:
	var native_size := ICONS[action].get_size()
	# 奇数差值向左、向上取整，避免最近邻采样出现半像素偏移。
	var centered_offset := ((ICON_FRAME_SIZE - native_size) * 0.5).floor()
	return Rect2(ICON_ORIGIN + centered_offset, native_size)


static func move_tabs(
	host: Node, tabs: Array, selected: Array[bool], rest_y: float,
	previous: Tween, animate: bool
) -> Tween:
	if is_instance_valid(previous): previous.kill()
	var motion: Tween
	for i: int in tabs.size():
		var tab := tabs[i] as Control
		var target := rest_y - SELECTED_LIFT if selected[i] else rest_y
		var beyond := target + (-OVERSHOOT_PIXELS if selected[i] else OVERSHOOT_PIXELS)
		tab.set_meta("tab_overshoot_target_y", beyond)
		if not animate:
			tab.position.y = target
		elif not is_equal_approx(tab.position.y, target):
			if motion == null: motion = host.create_tween().set_parallel()
			motion.tween_method(_move_tab.bind(tab, tab.position.y, beyond, target), 0.0, MOTION_SECONDS, MOTION_SECONDS)
	return motion


static func _move_tab(elapsed: float, tab: Control, start: float, beyond: float, target: float) -> void:
	if not is_instance_valid(tab): return
	if elapsed <= OVERSHOOT_SECONDS:
		tab.position.y = lerpf(start, beyond, smoothstep(0.0, OVERSHOOT_SECONDS, elapsed))
	else:
		tab.position.y = lerpf(beyond, target, smoothstep(OVERSHOOT_SECONDS, MOTION_SECONDS, elapsed))
