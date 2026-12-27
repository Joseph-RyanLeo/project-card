extends Control

## 在同一时间轴重放真实画稿。卡面以原生逻辑尺寸摆放，画布可按展示分辨率采样。
const Catalog = preload("res://scripts/battle/hand_drawn/catalog.gd")
const Visual = preload("res://scripts/battle/hand_drawn/keyword_visual.gd")
const Profiles = preload("res://scripts/battle/battle_attack_effect_profiles.gd")
const Timing = preload("res://scripts/battle/battle_projectile_timing.gd")
const Trail = preload("res://scripts/battle/battle_attack_trail_renderer.gd")
const Flight = Trail.HandFlight
const Card = preload("res://scenes/ui/CardView.tscn")
const VIEW := Vector2(512, 320) # 纵向可同时展示两张原生大小的前后排卡
const SPEED_VARIANT := Timing.TravelSpeedVariant.ACCELERATE_THEN_SLOW # 固定中段加速，便于比较各款
const DARK_INTERVAL := .2 # 预览暗连击的示范间隔秒数
const TICK := .6 # 持续灼烧预览每跳间隔秒数
const ORIGIN = preload("res://resources/cards/ember_squire.tres")
const TARGET = preload("res://resources/cards/phalanx_officer.tres")
const PRIEST = preload("res://resources/cards/town_priest.tres")
const EXAMPLES := {
	&"ranged_attack": preload("res://resources/cards/tide_archer.tres"),
	&"magic_attack": preload("res://resources/cards/spark_mage.tres"),
	&"heal_action": PRIEST, &"defense_action": TARGET,
	&"rush": preload("res://resources/cards/heavy_knight.tres"),
	&"incantation": preload("res://resources/cards/starlight_weaver.tres"),
	&"last_wish": preload("res://resources/cards/mudleg_brothers.tres"),
	&"neighbor": preload("res://resources/cards/militia.tres"),
	&"echo": preload("res://resources/cards/war_drum_musician.tres"),
	&"balance": preload("res://resources/cards/twilight_knight.tres"),
	&"glory": preload("res://resources/cards/shadowstep_assassin.tres"),
	&"quest": preload("res://resources/cards/seraphina_starsinger.tres"),
	&"dazzling": preload("res://resources/cards/berserker_vanguard.tres"),
	&"shadow": preload("res://resources/cards/darkmoon_archer.tres"),
}
const Palette = preload("res://scripts/battle/battle_action_palette.gd")
const COLOR_NAMES := ["混沌 · 白", "火 · 红", "水 · 蓝", "木 · 绿", "光 · 金", "暗 · 紫", "双环 · 火／水", "三相双鸣 · 暗／光", "同源双环 · 火", "连星 · 顺行", "连星 · 逆行"]
var color_example := 0
var release_preview := false # 持续状态演示一个完整周期后，再播放同一套解除残笔
var key: StringName
var style: int
var cards: Array[CardView] = []
var card_layer := Control.new()
var ink := Node2D.new()
var behind := Node2D.new()
var paths: Array[PackedVector2Array] = []
var duration := 0.0
var impact_delay := 0.0
var elapsed := 0.0
var _profile := {}
var _keywords: Array[Visual] = []
var _flights: Array[Flight] = []


func _ready() -> void:
	size = VIEW
	clip_contents = true
	var backdrop := ColorRect.new()
	backdrop.color = Color("131a26")
	backdrop.size = VIEW
	backdrop.z_index = -3
	add_child(backdrop)
	behind.z_index = -1
	behind.draw.connect(_paint_fire.bind(behind,true))
	add_child(behind)
	card_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(card_layer)
	for i: int in 3:
		var card := Card.instantiate() as CardView
		card.configure_drag_source(false)
		cards.append(card)
		card_layer.add_child(card)
	ink.z_index = 50
	ink.draw.connect(_paint_fire.bind(ink,false))
	add_child(ink)


func select(id: StringName, index: int, profile: Dictionary = {}) -> void:
	for fx in _keywords: fx.retire()
	_keywords.clear()
	for flight in _flights: flight.free()
	_flights.clear()
	if key == &"fire_burn":
		ink.queue_redraw()
		behind.queue_redraw()
	paths.clear()
	key = id
	style = index
	var middle := VIEW*.5
	var gap := Vector2(cards[0].size.x + BattleRules.LOGICAL_SQUAD_GAP,0)
	var example: CardData = EXAMPLES.get(key,ORIGIN)
	for card in cards:
		card.hide()
		card.modulate = Color.WHITE
	duration = Catalog.life(key, style)
	if release_preview and key in Catalog.LOOPS and Catalog.supports_release(style):
		duration += Catalog.KeywordCels.RELEASE
	impact_delay = duration*.4
	if key in Catalog.KEYWORDS:
		if Catalog.supports_release(style): impact_delay = Catalog.peak(key,style)
		var paired := key in [&"balance",&"trade"]
		var origin := _card(0, example, middle - Vector2(105 if paired else 0,0))
		var extra := {}
		if key == &"neighbor":
			_card(1,TARGET,middle+gap)
			_card(2,PRIEST,middle-gap)
		elif key == &"trade":
			extra.to = _card(1,PRIEST,middle+Vector2(105,0)) - origin
		elif key == &"balance":
			_card(1,example,middle+Vector2(105,0))
			_keyword(cards[1],{"front":false})
		elif key == &"cover":
			var rect := cards[0].get_rune_slot_rect(1)
			extra.region = Rect2(rect.position-cards[0].size*.5,rect.size)
		elif key == &"rush" and not Catalog.supports_release(style):
			impact_delay = .405
		_keyword(cards[0],extra)
	elif key == &"fire_burn":
		_card(0,TARGET,middle)
		impact_delay = TICK
		duration = TICK*4 + .29
	else:
		_profile = Profiles.get_default_profile(key) if profile.is_empty() else profile
		impact_delay = Timing.calculate_impact_delay(_profile,SPEED_VARIANT)
		duration += impact_delay
		if key == &"water_spread":
			var from := _card(0,example,middle)
			paths.append(PackedVector2Array([from,_card(1,TARGET,middle+gap)]))
			paths.append(PackedVector2Array([from,_card(2,PRIEST,middle-gap)]))
		elif key == &"dark_repeat":
			var to := _card(0,TARGET,middle)
			paths.append(PackedVector2Array([to,to]))
			duration += DARK_INTERVAL*2
		else:
			var delta := Vector2(111,-24)
			if key == &"wood_pierce": delta = Vector2(0,-77)
			var origin := _card(0,example,middle-delta)
			var dest := _card(1,ORIGIN if example == TARGET else TARGET,middle+delta)
			paths.append(Trail.sample_curve(PackedVector2Array([origin,dest]),_profile,true))
		# 与实战共用 Flight 和它的子节点。调试器直接采样时间，不启动战斗 Tween。
		for i: int in (3 if key == &"dark_repeat" else 1):
			for path in paths:
				var flight := Flight.new()
				flight.configure(key,style,path,i,_profile,impact_delay, color_palette() if key in Profiles.PIXEL_ACTIONS and style == Catalog.ACTION_STYLE else {})
				ink.add_child(flight)
				_flights.append(flight)
	seek(0.0)


func _card(index: int, data: CardData, at: Vector2) -> Vector2:
	var card := cards[index]
	card.set_card_data(data)
	card.position = (at - card.size*.5).round()
	card.show()
	return card.get_rect().get_center()


func _keyword(view: CardView, extra: Dictionary) -> void:
	var fx := Visual.new()
	fx.setup(key,style,view,extra)
	fx.position = view.get_rect().get_center()
	# 保留独立的父节点供「只看特效」使用，卡面笔触和实战共享角标遮挡顺序。
	fx.z_index = fx.card_layer_index() if key in Catalog.LOOPS or key == &"echo" else 50
	add_child(fx)
	_keywords.append(fx)


func seek(seconds: float) -> void:
	elapsed = seconds
	for fx in _keywords:
		fx.visible = seconds >= 0 and seconds < duration
		var ending := release_preview and key in Catalog.LOOPS and Catalog.supports_release(style) and seconds >= Catalog.life(key,style)
		fx.ctx.releasing = ending
		if ending:
			fx.ctx.source_time = Catalog.life(key,style)
			if key in [&"banish", &"shadow"]: fx.card.modulate = Color(fx._old_color,fx.card.modulate.a)
			fx.sample(seconds-Catalog.life(key,style))
		else:
			fx.ctx.release = 0.0
			fx.sample(maxf(0,seconds))
	for i: int in paths.size():
		var dest := paths[i][-1]
		var target := cards[0 if key == &"dark_repeat" else i+1]
		var hit := elapsed-impact_delay
		if key == &"dark_repeat" and hit > 0: hit -= mini(2,floori(hit/DARK_INTERVAL))*DARK_INTERVAL
		var force := smoothstep(0,.038,hit) - smoothstep(.038,.15,hit)
		if key in [&"heal_action",&"defense_action"]: force = 0.0
		var direction := paths[i][0].direction_to(dest)
		target.position = (dest - target.size*.5 + (direction*6+Vector2.UP*2)*force).round()
		target.modulate = Color.WHITE.lerp(Color("c2a0b1"),force)
	if key == &"fire_burn":
		ink.queue_redraw()
		behind.queue_redraw()
	if _flights.is_empty(): return
	var endpoint := Timing.remap_travel_progress(impact_delay/_profile.duration,SPEED_VARIANT,_profile.speed_variation_strength)
	for flight in _flights:
		var t := elapsed - flight.sequence*DARK_INTERVAL
		flight.visible = t > 0.0 and elapsed < duration
		if not flight.visible: continue
		var progress := Timing.remap_travel_progress(t/_profile.duration,SPEED_VARIANT,_profile.speed_variation_strength)
		flight.update_visual(progress/maxf(.00001,endpoint),t)


func _paint_fire(canvas: CanvasItem, back: bool) -> void:
	if key != &"fire_burn" or elapsed < 0 or elapsed >= duration: return
	var finisher := elapsed >= TICK*4
	var pulse := 1.0 - smoothstep(0,.28,fmod(elapsed,TICK)) if elapsed >= TICK else 0.0
	Catalog.fire(canvas,cards[0].get_rect(),elapsed,pulse,finisher,style,back)


func color_palette() -> Dictionary:
	var e := CardData.ElementType
	var samples := [[], [e.FIRE,e.FIRE], [e.WATER,e.WATER], [e.WOOD,e.WOOD], [e.LIGHT,e.LIGHT], [e.DARK,e.DARK],
		[e.FIRE,e.FIRE,e.WATER,e.WATER], [e.LIGHT,e.LIGHT,e.DARK,e.DARK,e.DARK], [e.FIRE,e.FIRE,e.WATER,e.FIRE,e.FIRE],
		[e.WATER,e.WOOD,e.FIRE,e.LIGHT,e.DARK], [e.WOOD,e.WATER,e.DARK,e.LIGHT,e.FIRE]]
	var runes: Array[CardData.ElementType] = []
	runes.assign(samples[color_example])
	# 仅预览的固定样例调用既有识别器；实战只消费控制器快照。
	return Palette.from_pattern(RunePatternRules.identify(runes))


func select_color(index: int) -> void:
	color_example = clampi(index, 0, COLOR_NAMES.size() - 1)
	for flight in _flights:
		if flight.ribbon != null: flight.action_palette = color_palette()
	seek(elapsed)
