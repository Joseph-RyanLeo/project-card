extends RefCounted

## 只解释已有牌型快照；不判牌、不选目标、不访问随机数。
const Resolver = preload("res://scripts/battle/battle_element_resolver.gd")
const COLORS := {CardData.ElementType.FIRE: Color("e51414"), CardData.ElementType.WATER: Color("0095ff"),
	CardData.ElementType.WOOD: Color("3ac330"), CardData.ElementType.LIGHT: Color("ffd70f"), CardData.ElementType.DARK: Color("b05dff")}


static func element_color(element: int) -> Color:
	return COLORS.get(element, Color.WHITE)


static func from_pattern(pattern: RunePatternResult) -> Dictionary:
	var sequence: Array[Color] = []
	var primary := Color.WHITE
	var secondary := Color.WHITE
	if pattern != null:
		if pattern.pattern_type == RunePatternResult.PatternType.STRAIGHT:
			for element in pattern.visible_runes: sequence.append(element_color(element))
			if not sequence.is_empty(): primary = sequence[0]
			secondary = primary
		else:
			var groups := Resolver.get_element_groups(pattern)
			if not groups.is_empty():
				primary = element_color(groups[0].element)
				secondary = element_color(groups[1].element) if groups.size() > 1 else primary
	return {"head": primary, "tail": secondary, "sequence": sequence}


static func for_event(event: BattleEffectEvent) -> Dictionary:
	if event.is_base_action:
		return event.action_palette if not event.action_palette.is_empty() else from_pattern(null)
	var color := element_color(event.element_type)
	return {"head": color, "tail": color, "sequence": []}


static func sample(palette: Dictionary, seconds: float, delay: float) -> Array:
	var primary: Color = palette.get("head", Color.WHITE)
	var secondary: Color = palette.get("tail", primary)
	var sequence: Array = palette.get("sequence", [])
	if not sequence.is_empty():
		# 同一战斗时钟走完实际顺序；命中与余辉固定为末色，倒拖可重现。
		var phase := clampf(seconds / maxf(.001, delay), 0, 1) * (sequence.size()-1)
		var i := mini(floori(phase), sequence.size()-1)
		primary = (sequence[i] as Color).lerp(sequence[mini(i+1, sequence.size()-1)], smoothstep(0, 1, phase-i))
		secondary = primary
	var edge := secondary if secondary != primary else primary.lerp(Color("e2eaff"), .38)
	return [primary, edge, secondary]
