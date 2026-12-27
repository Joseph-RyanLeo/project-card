extends Node2D

## 一次演出或一项持续状态，坐标与卡牌局部空间一致。绘制绝不回调结算。
const Catalog = preload("res://scripts/battle/hand_drawn/catalog.gd")
const Props3D = preload("res://scripts/battle/hand_drawn/keyword_props_3d.gd")
const RED_WASH = preload("res://shaders/keyword_card_wash.gdshader")

var _prop: Props3D
var key: StringName
var style: int
var card: CardView
var time := 0.0
var ctx := {}
var _old_color := Color.WHITE
var _tints: Array[Dictionary] = []
var _restored := false


static func _icon_at(icon: TextureRect, source: CardView) -> Vector2:
	# 逐层换算到卡面即可，进场缩放为零的帧不对全局变换求逆。
	var point := icon.size * .5
	var part: CanvasItem = icon
	while part != source:
		point = part.get_transform() * point
		part = part.get_parent() as CanvasItem
	return point - source.size * .5


static func context(source: CardView, pose: Transform2D) -> Dictionary:
	return {
		"pose": pose, "action": _icon_at(source.action_icon, source),
		"health": _icon_at(source.health_icon, source), "race": _icon_at(source.race_icon, source),
		"action_size": source.action_icon.size, "action_texture": source.action_icon.texture,
		"front": true, "region": Rect2(-41.5,40,83,23),
	}


func setup(id: StringName, version: int, view: CardView, extra: Dictionary = {}) -> void:
	key = id
	style = version
	card = view
	name = "HandDrawn_" + String(key)
	ctx = context(view, Transform2D.IDENTITY) if is_instance_valid(view) else {"pose": Transform2D.IDENTITY}
	ctx.merge(extra, true)
	# 即使原卡已退场，遗愿仍在记录的位置播放。仅三个实体款需要三维视口。
	if style in [Catalog.PROP_STYLE, Catalog.CEL_STYLE] and key in [&"rush", &"incantation", &"last_wish"]:
		_prop = Props3D.new(key, Catalog.life(key, style))
		_prop.cel_edition = style == Catalog.CEL_STYLE
		add_child(_prop)
	if not is_instance_valid(card): return
	_old_color = card.modulate
	if key == &"glory":
		for part: TextureRect in [card.art_background, card.art_texture]:
			var wash := ShaderMaterial.new()
			wash.shader = RED_WASH
			wash.set_shader_parameter("backdrop", part == card.art_background)
			wash.set_shader_parameter("rim_light", style in [Catalog.MAGIC_STYLE, Catalog.KEYWORD_STYLE])
			_tints.append({"part": part, "old": part.material, "wash": wash})
			part.material = wash


func card_layer_index() -> int:
	# 角标分别位于 15、20，卡之间的层距为 100。耀眼要沉到整队最后一层以下。
	match key:
		&"dazzling": return -card.z_index - 1
		&"echo", &"shadow", &"cover", &"banish": return 18
		&"neighbor": return 14
		&"fatigue": return 20
	return 24


func attach() -> void:
	z_index = card_layer_index()
	position = card.size * .5
	card.add_child(self)


func sample(seconds: float) -> void:
	time = seconds
	if ctx.get("releasing",false):
		ctx.release = seconds / Catalog.KeywordCels.RELEASE
		queue_redraw()
		return
	if _prop != null:
		_prop.sample(seconds)
		if key == &"rush" and style == Catalog.CEL_STYLE: ctx.merge(_prop.horn_emission(),true)
		if style == Catalog.PROP_STYLE: return
	if is_instance_valid(card):
		if key in [&"banish", &"shadow"]:
			var tone := Color("8eeaff") if key == &"banish" else Color("9295a8")
			if key == &"shadow" and style in [Catalog.MAGIC_STYLE, Catalog.KEYWORD_STYLE]:
				tone = Color("cbc6ec") # 暗部由半透明烟带承担，卡名和数值只受少量冷色环境光
			var color := _old_color.lerp(_old_color * tone, smoothstep(0,.52,seconds))
			card.modulate = Color(color, card.modulate.a)
		elif key == &"glory":
			var peak := smoothstep(0,.07,time) * (1.0 - smoothstep(.34,1.0,time/Catalog.life(key)))
			for entry: Dictionary in _tints:
				entry.wash.set_shader_parameter("strength",peak)
		elif key == &"dazzling":
			z_index = card_layer_index()
	queue_redraw()


func retire() -> void:
	if is_queued_for_deletion(): return
	_restore_card()
	hide()
	queue_free()


func _notification(what: int) -> void:
	# 清空战斗展示层可能先于退场同步，荣耀节点和被染色的卡牌属于不同父节点。
	if what == NOTIFICATION_PREDELETE:
		_restore_card()


func _restore_card() -> void:
	if _restored: return
	_restored = true
	if is_instance_valid(card):
		if key in [&"banish", &"shadow"]:
			card.modulate = Color(_old_color,card.modulate.a)
		for entry: Dictionary in _tints:
			if is_instance_valid(entry.part) and entry.part.material == entry.wash:
				entry.part.material = entry.old
	_tints.clear()


func _draw() -> void:
	if _prop == null or style == Catalog.CEL_STYLE:
		Catalog.keyword(self, key, style, time, ctx)
