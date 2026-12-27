extends RefCounted

## 只存表现选择。弹道数值、伤害时钟和旧版 JSON 始终由 BattleAttackEffectProfiles 管理。
const Profiles = preload("res://scripts/battle/battle_attack_effect_profiles.gd")
const Melee = preload("res://scripts/battle/hand_drawn/melee_attack.gd")
const PATH := "user://hand_drawn_effects.cfg"
const KEYWORDS := {
	&"rush": "突击", &"incantation": "启咒", &"last_wish": "遗愿", &"neighbor": "乡邻",
	&"echo": "回响", &"balance": "均衡", &"glory": "荣耀", &"banish": "放逐",
	&"cover": "遮蔽", &"sleep": "休眠", &"fatigue": "疲劳", &"quest": "任务",
	&"trade": "交易", &"dazzling": "耀眼", &"shadow": "影蔽",
}
const LOOPS := [&"neighbor", &"banish", &"cover", &"sleep", &"fatigue", &"dazzling", &"shadow"]
const BEHIND := [&"dazzling", &"echo"]
const ART := {
	&"melee_attack": Melee,
	&"ranged_attack": preload("res://scripts/battle/hand_drawn/ranged_attack.gd"),
	&"magic_attack": preload("res://scripts/battle/hand_drawn/magic_attack.gd"),
	&"heal_action": preload("res://scripts/battle/hand_drawn/heal_action.gd"),
	&"defense_action": preload("res://scripts/battle/hand_drawn/defense_action.gd"),
	&"water_spread": preload("res://scripts/battle/hand_drawn/water_crest.gd"),
	&"dark_repeat": preload("res://scripts/battle/hand_drawn/dark_repeat.gd"),
	&"wood_pierce": preload("res://scripts/battle/hand_drawn/wood_pierce.gd"),
	&"light_reflect": preload("res://scripts/battle/hand_drawn/light_reflect.gd"),
	&"fire_burn": preload("res://scripts/battle/hand_drawn/fire_burn.gd"),
	&"rush": preload("res://scripts/battle/hand_drawn/rush.gd"),
	&"incantation": preload("res://scripts/battle/hand_drawn/incantation.gd"),
	&"last_wish": preload("res://scripts/battle/hand_drawn/last_wish.gd"),
	&"neighbor": preload("res://scripts/battle/hand_drawn/neighbor.gd"),
	&"echo": preload("res://scripts/battle/hand_drawn/echo.gd"),
	&"balance": preload("res://scripts/battle/hand_drawn/balance.gd"),
	&"glory": preload("res://scripts/battle/hand_drawn/glory.gd"),
	&"banish": preload("res://scripts/battle/hand_drawn/banish.gd"),
	&"cover": preload("res://scripts/battle/hand_drawn/cover.gd"),
	&"sleep": preload("res://scripts/battle/hand_drawn/sleep.gd"),
	&"fatigue": preload("res://scripts/battle/hand_drawn/fatigue.gd"),
	&"quest": preload("res://scripts/battle/hand_drawn/quest.gd"),
	&"trade": preload("res://scripts/battle/hand_drawn/trade.gd"),
	&"dazzling": preload("res://scripts/battle/hand_drawn/dazzling.gd"),
	&"shadow": preload("res://scripts/battle/hand_drawn/shadow.gd"),
}
# 保留原有编号，正式款固定在各分类的指定位置，新增试做款不会自动替换实战选择。
const ACTION_STYLE := 3 # 基础行动和派生的第四款，近战沿用潮刃
const PROP_STYLE := 5 # 原第六款的实体道具编号，独立于可升级的默认选款
const CEL_STYLE := 6 # 第七款保留实体道具和逐帧原画
const MAGIC_STYLE := 7 # 第八款光绘保留原有手选编号
const KEYWORD_STYLE := 8 # 第九款遗物作为未手选的默认款
const RelicImpacts = preload("res://scripts/battle/hand_drawn/relic_impacts.gd")
const RelicStates = preload("res://scripts/battle/hand_drawn/relic_states.gd")
const KeywordMagic = preload("res://scripts/battle/hand_drawn/keyword_magic.gd")
const KeywordCels = preload("res://scripts/battle/hand_drawn/keyword_cels.gd")
static var _live := {}
static var _specified := {}


static func all() -> Array:
	return Profiles.PROFILE_IDS.duplicate() + KEYWORDS.keys()


static func label(key: StringName) -> String:
	return KEYWORDS.get(key, Profiles.PROFILE_NAMES.get(key, ""))


static func names(key: StringName) -> Array:
	var art: GDScript = ART.get(key)
	return art.NAMES if art != null else []


static func style_count() -> int:
	var total := 0
	for key: StringName in ART:
		total += names(key).size()
	return total


static func default_style(key: StringName) -> int:
	if key in KEYWORDS: return KEYWORD_STYLE
	if key in Profiles.PROFILE_IDS: return ACTION_STYLE
	return -1


static func is_tide(key: StringName, style: int) -> bool:
	return key == &"melee_attack" and style == Melee.TIDE


static func is_basic_3d(key: StringName, style: int) -> bool:
	return style == ACTION_STYLE and key != &"melee_attack" and key in Profiles.PIXEL_ACTIONS


static func life(key: StringName, style := -1) -> float:
	if is_basic_3d(key, style): return preload("res://scripts/battle/hand_drawn/basic_action_3d.gd").LIFE
	if is_tide(key, style):
		return preload("res://scripts/battle/soul_ribbon_3d.gd").IMPACT_SECONDS
	var art: GDScript = ART.get(key)
	return art.LIFE if art != null else .6


static func _valid(key: StringName, style: int) -> bool:
	return ART.has(key) and style >= -1 and style < names(key).size()


static func reload_choices(path := PATH) -> void:
	_live.clear()
	_specified.clear()
	var saved := ConfigFile.new()
	if FileAccess.file_exists(path):
		saved.load(path)
	for id: StringName in all():
		# 只读取真正存在的选项。原始弹道参数文件不代表手选了旧款。
		if saved.has_section_key("styles", String(id)):
			var value: Variant = saved.get_value("styles", String(id))
			if value is int and _valid(id, value):
				_specified[id] = value
		_live[id] = _specified.get(id, default_style(id))


static func selected(key: StringName) -> int:
	if _live.is_empty(): reload_choices()
	return _live.get(key, -1)


static func choices() -> Dictionary:
	if _live.is_empty(): reload_choices()
	return _live.duplicate()


static func set_live(key: StringName, style: int) -> void:
	if _live.is_empty(): reload_choices()
	if _valid(key, style): _live[key] = style


static func apply(changes: Dictionary, path := PATH) -> Error:
	if _live.is_empty(): reload_choices(path)
	var proposed := _specified.duplicate()
	for key: StringName in changes:
		if not changes[key] is int or not _valid(key, changes[key]): return ERR_INVALID_PARAMETER
		proposed[key] = changes[key]
	var saved := ConfigFile.new()
	for key: StringName in proposed:
		saved.set_value("styles", String(key), proposed[key])
	var result := saved.save(path)
	if result == OK:
		_specified = proposed
		for key: StringName in changes: _live[key] = changes[key]
	return result


static func projectile(c: CanvasItem, key: StringName, style: int, points: PackedVector2Array,
		progress: float, elapsed: float, impact_delay: float, sequence: int) -> void:
	var art: GDScript = ART.get(key)
	if art == null or style < 0: return
	art.draw(c, points, progress, elapsed, impact_delay, style, sequence)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func fire(c: CanvasItem, rect: Rect2, elapsed: float, pulse: float, finisher: bool, style: int, back: bool) -> void:
	var art: GDScript = ART[&"fire_burn"]
	if art == null or style < 0: return
	art.draw(c, rect, elapsed, pulse, finisher, style, back)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func supports_release(style: int) -> bool:
	return style in [CEL_STYLE, MAGIC_STYLE, KEYWORD_STYLE]


static func peak(key: StringName, style: int) -> float:
	return KeywordMagic.PEAK[key] if style in [MAGIC_STYLE, KEYWORD_STYLE] else KeywordCels.PEAK[key]


static func keyword(c: CanvasItem, key: StringName, style: int, time: float, ctx: Dictionary) -> void:
	var art: GDScript = ART.get(key)
	if art == null or style < 0 or time < 0: return
	ctx["back"] = key in BEHIND
	c.draw_set_transform_matrix(ctx.pose)
	if key in KEYWORDS and style == KEYWORD_STYLE:
		if key in LOOPS:
			var release := 0.0
			if ctx.get("releasing", false):
				release = clampf(ctx.get("release", 0.0), 0, 1)
				time = float(ctx.get("source_time", 0.0)) + release * .24
			if release < 1: RelicStates.draw(c, key, time, ctx, release)
		else:
			RelicImpacts.draw(c, key, time, ctx)
	elif key in KEYWORDS and style == MAGIC_STYLE:
		KeywordMagic.draw(c,key,time,ctx)
	elif key in KEYWORDS and style == CEL_STYLE:
		KeywordCels.draw(c, key, time, ctx)
	else:
		art.draw(c, style, time, ctx)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
