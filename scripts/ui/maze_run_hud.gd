extends Control

const LIFE_TRACK_POSITION := Vector2(840, 5) # 失败保护和生命值轨道的原生位置

## 顶栏只读取迷宫数据；滚轮动画不改变天数、轮次或奖励。
const MapLayout = preload("res://scripts/ui/map_function_layout.gd")
const MapPlinth = preload("res://scripts/ui/map_function_plinth.gd")
const ROLL_SECONDS: float = 0.24 # 日内与跨天图标滚动切换的时长
const MARKER_SIZE := Vector2(13, 13) # 顶栏亮点的原生尺寸与滚轮窗口大小
var _art: Dictionary = {}
var _slots: Array[Control] = []
var _fronts: Array[TextureRect] = []
var _backs: Array[TextureRect] = []
var _roll: Tween
var shown_day: int = -1
var shown_round: int = -1
var floor_number: int = 1
var protection: int = 2
var alive: bool = true
const RuneNumber = preload("res://scripts/ui/rune_number_display.gd")
var _gold: RuneNumber
var _hero_panel: Control


func initialize(main: Control) -> void:
	name = "MazeRunHud"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 2600 # 顶栏在事件面板和普通战场上方
	size = Vector2(1280, 34) # 世界顶部数值区范围，随WorldContent一起滚动
	for key: String in ["floor_track", "day_track", "floor_marker", "day_sun_red", "day_sun_gold", "day_moon", "floor_label", "day_label", "life_track", "gold_track", "life_shield", "life_heart", "gold_icon"]:
		_art[key] = preload("res://scripts/ui/tabletop_header.gd").hud_texture(key)
	for index: int in 8:
		var slot := Control.new()
		slot.name = "DaySlot%d" % (index + 1)
		slot.position = Vector2(402 + index * 14, 15) # 八天槽内亮点的左上角和间距
		slot.size = MARKER_SIZE
		slot.clip_contents = true
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(slot)
		_slots.append(slot)
		for views: Array[TextureRect] in [_fronts, _backs]:
			var marker := TextureRect.new()
			marker.size = MARKER_SIZE
			marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot.add_child(marker)
			views.append(marker)
	_gold = RuneNumber.new()
	_gold.name = "GoldAmount"
	_gold.character_spacing = -1 # 相邻数字仅重合黑色描边，七位余额仍能完整放进金币槽
	add_child(_gold)
	var hero_panel := Control.new()
	hero_panel.name = "IoannSkillArea"
	hero_panel.position = MapLayout.for_map("twisted_vein").hero
	hero_panel.size = Vector2(185, 168) # 伊奥恩的圆盘和四处柱位，英雄详情从头像查看
	hero_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	_hero_panel = hero_panel
	main.world_content.add_child(hero_panel)
	var plinth := MapPlinth.new()
	plinth.name = "HeroRitualMapPlinth"
	plinth.hero = true
	plinth.size = hero_panel.size
	hero_panel.add_child(plinth)
	var lighting: Node = main.world_content.get_node_or_null("WoodWorld")
	if lighting != null and lighting.has_signal("map_changed"):
		lighting.connect("map_changed", _apply_map_layout)
		_apply_map_layout(String(lighting.get("map_id")))


func _apply_map_layout(map_id: String) -> void:
	_hero_panel.position = MapLayout.for_map(map_id).hero
	_hero_panel.set_meta("map_id", map_id)


func sync(maze: Node, animate: bool = true) -> void:
	var tutorial: bool = maze._main.is_smith_tutorial()
	_hero_panel.visible = not tutorial
	floor_number = maze.floor_number()
	protection = maze.run.failure_protection
	alive = maze.run.battle_results.is_empty() or String(maze.run.battle_results.back().ending) not in ["ordinary_loss", "boss_loss"]
	set_displayed_gold(maze.displayed_event_gold())
	_hero_panel.tooltip_text = "至高天 · 哨位可随时取回，暂不消耗或发放祝福" if maze.hero.has_talent("firmament_blessing") else "伊奥恩 · 选择至高天后可将哨位放上柱座"
	maze._main.player_avatar_button.tooltip_text = "左键切换视角" if maze._main.is_smith_tutorial() else maze.hero_description() + "\n左键切换视角；右键查看详情"
	set_day_marker((maze.run.day - 1) % 8 + 1, maze.run.round_index, animate)
	queue_redraw()


func set_day_marker(day: int, round_index: int, animate: bool = true) -> void:
	if day == shown_day and round_index == shown_round:
		return
	if is_instance_valid(_roll):
		_roll.kill()
	for index: int in 8:
		_fronts[index].texture = _marker(shown_round) if index + 1 == shown_day else null
		_fronts[index].position = Vector2.ZERO
		_backs[index].texture = null
		_backs[index].position = Vector2.ZERO
	var previous_day := shown_day
	shown_day = day
	shown_round = round_index
	if not animate or previous_day < 1:
		_finish_roll()
		return
	_roll = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	for index: int in 8:
		if _fronts[index].texture != null:
			_roll.tween_property(_fronts[index], "position:y", -MARKER_SIZE.y, ROLL_SECONDS)
		if index + 1 == day:
			_backs[index].texture = _marker(round_index)
			_backs[index].position.y = MARKER_SIZE.y
			_roll.tween_property(_backs[index], "position:y", 0.0, ROLL_SECONDS)
	_roll.chain().tween_callback(_finish_roll)


func _marker(round_index: int) -> Texture2D:
	if round_index < 0: return null
	var period := ShortMazeRunState.period_for_round(round_index)
	if period == ShortMazeRunState.Period.NIGHT: return _art.day_moon
	if period == ShortMazeRunState.Period.DAWN: return _art.day_sun_gold
	return _art.day_sun_red


func _finish_roll() -> void:
	for index: int in 8:
		_fronts[index].texture = _marker(shown_round) if index + 1 == shown_day else null
		_fronts[index].position = Vector2.ZERO
		_backs[index].texture = null


func life_track_rect() -> Rect2:
	return get_global_transform_with_canvas() * Rect2(LIFE_TRACK_POSITION, _art.life_track.get_size()).grow(2.0)


func set_displayed_gold(amount: int) -> void:
	_gold.text = str(amount)
	_gold.position = Vector2(roundf(944 - _gold.size.x * 0.5), 12) # 金币槽内按字形的实际宽度居中


func _draw() -> void:
	if _art.is_empty(): return
	for entry: Array in [["floor_label", Vector2(238, 16)], ["floor_track", Vector2(287, 14)], ["day_label", Vector2(363, 16)], ["day_track", Vector2(395, 14)], ["life_track", LIFE_TRACK_POSITION], ["gold_track", Vector2(912, 5)]]:
		draw_texture(_art[entry[0]], entry[1])
	_draw_mirrored_icon(_art.gold_icon, Vector2(977, 4))
	draw_texture(_art.floor_marker, Vector2(294 + 14 * clampi(floor_number - 1, 0, 2), 15))
	for index: int in clampi(protection, 0, 2):
		_draw_mirrored_icon(_art.life_shield, Vector2(851 + 18 * index, 11))
	if alive:
		_draw_mirrored_icon(_art.life_heart, Vector2(889, 7))


func _draw_mirrored_icon(texture: Texture2D, at: Vector2) -> void:
	# 向右平移一个图宽再反向绘制，保持图标占位不动并统一阴影方向。
	draw_set_transform(at + Vector2(texture.get_width(), 0), 0.0, Vector2(-1, 1))
	draw_texture(texture, Vector2.ZERO)
	draw_set_transform(Vector2.ZERO)
