extends SceneTree

const Palette = preload("res://scripts/battle/battle_action_palette.gd")
const Stage = preload("res://scripts/tools/hand_drawn_stage.gd")
const Renderer = Stage.Trail
const Main = preload("res://scripts/main.gd")
const Lab = preload("res://scripts/tools/battle_lab.gd")
const Slot = preload("res://scenes/ui/BoardSlot.tscn")
const Card = preload("res://resources/cards/ember_squire.tres")
var checks := 0
var failures := 0


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func _initialize() -> void: _run.call_deferred()


func _run() -> void:
	var layer := Control.new()
	root.add_child(layer)
	var stage := Stage.new()
	root.add_child(stage)
	var states: Array[BattleSquadState] = []
	var slots := {}
	for i in 2:
		var state := BattleSquadState.new()
		state.squad_data = SquadData.from_card(Card.duplicate(true))
		state.current_health = 20
		states.append(state)
		var slot := Slot.instantiate() as BoardSlot
		slot.set_squad_data(state.squad_data)
		slot.position = Vector2(150, 400-i*300)
		root.add_child(slot)
		slots[state] = slot
	var controller := BattleController.new()
	var e := CardData.ElementType
	var runes: Array[CardData.ElementType] = [e.WATER, e.WOOD, e.FIRE, e.LIGHT, e.DARK]
	var pattern := RunePatternRules.identify(runes)
	var action := {"actor":states[0], "target":states[1], "action_type":CardData.ActionType.MAGIC, "pattern":pattern, "group_id":1}
	var event := controller._make_value_event(action, states[1], 1, 0, true)
	var snapshot := event.action_palette.duplicate(true)
	pattern.visible_runes.reverse()
	check(event.action_palette == snapshot, "事件颜色独立于牌型对象后续变化")
	var death := controller._make_value_event(action, states[0], 1, 0, true)
	check(death.action_palette.sequence[0] == Palette.element_color(e.DARK), "死亡／自目标沿传入行动快照，不回读来源")
	for host: Control in [Main.new(), Lab.new()]:
		if host is Main: host.add_child(host._hero_piece)
		host.battle_controller = controller
		host.battle_effect_layer = layer
		host._battle_state_slots = slots
		for key: StringName in Stage.Catalog.Profiles.PIXEL_ACTIONS:
			Stage.Catalog.set_live(key, 3)
			event.visual_kind = key
			event.projectile_impact_delay = .12
			if host is Lab: host._on_projectile_launched(event)
			else: host._handle_battle_projectile_launched(event)
			var shot := layer.get_child(-1) as Stage.Flight
			check(shot != null and shot.action_palette == snapshot, "Main/Lab 共用发射快照 "+key)
			Renderer.set_flight_paused(shot, true)
			for t in [0.0, .25, .5, .75, 1.0, 1.2]:
				shot.update_visual(t, t*.12)
				var expected: Color = Palette.sample(snapshot, t*.12, .12)[0]
				check(shot.ribbon.ink.get_shader_parameter("head_color").is_equal_approx(expected), "光带连续五色 "+key)
				var material: ShaderMaterial = shot.launch.ink if shot.launch else shot.tide.material_override
				check(material.get_shader_parameter("body_color").is_equal_approx(expected), "发出同一时钟 "+key)
			shot.free()
		host.free()
	for preset in Stage.COLOR_NAMES.size():
		stage.color_example = preset
		var colors := stage.color_palette()
		for key: StringName in Stage.Catalog.Profiles.PIXEL_ACTIONS:
			stage.select(key, 3)
			for t in [.05, .2, .5, .9, 1.0, 1.1]:
				stage.seek(t*stage.impact_delay)
				var shot := stage._flights[0]
				check(shot.action_palette == colors, "预览拖动保留完整牌型 "+key)
		if preset == 6: check(colors.head == Palette.element_color(e.FIRE) and colors.tail == Palette.element_color(e.WATER), "双环左右顺序")
		if preset == 7: check(colors.head == Palette.element_color(e.DARK) and colors.tail == Palette.element_color(e.LIGHT), "三相先于左侧双鸣")
		if preset == 8: check(colors.head == colors.tail, "同源双环单色")
		if preset >= 9: check(Palette.sample(colors, 1, 1)[0] == colors.sequence[-1], "命中收在实际末色")
	# 同屏不同色，检查所有材质以及潮刃方粒均逐发隔离。
	for key: StringName in Stage.Catalog.Profiles.PIXEL_ACTIONS:
		var a := Stage.Flight.new()
		var b := Stage.Flight.new()
		for shot in [a, b]:
			layer.add_child(shot)
			shot.configure(key, 3, PackedVector2Array([Vector2(100, 100), Vector2(118, 104)]), 0, Stage.Profiles.get_profile(key), .08)
		a.set_palette([Color.RED, Color.BLUE, Color.BLUE])
		b.set_palette([Color.GREEN, Color.YELLOW, Color.YELLOW])
		check(a.ribbon.ink != b.ribbon.ink and a.ribbon.ink.get_shader_parameter("head_color") == Color.RED, "多发光带隔离 "+key)
		if a.tide:
			check(a.tide.material_override != b.tide.material_override and a.tide._particles.material_override != b.tide._particles.material_override, "潮刃主形及方粒隔离")
		else: check(a.launch.ink != b.launch.ink and a.impact.ink != b.impact.ink, "发出命中隔离 "+key)
		a.free()
		b.free()
	event.is_base_action = false
	event.element_type = e.WOOD
	check(Palette.for_event(event).head == Palette.element_color(e.WOOD), "派生效果不继承基础行动配色")
	# 任意起点、两个方向都沿规则层已经给出的 visible_runes 连续换色。
	for start in 5:
		for direction in [-1, 1]:
			var ordered: Array[CardData.ElementType] = []
			for i in 5: ordered.append(RunePatternRules.STRAIGHT_CYCLE[posmod(start+i*direction, 5)])
			var schedule := Palette.from_pattern(RunePatternRules.identify(ordered))
			for i in 5:
				check(Palette.sample(schedule, float(i)/4, 1)[0] == Palette.element_color(ordered[i]), "连星任意起点和顺逆序")
	var preview := preload("res://scripts/tools/hand_drawn_preview.gd").new()
	root.add_child(preview)
	preview.select(1)
	preview.choose(3)
	preview._freeze(.17)
	var saved_choices := Stage.Catalog.choices().duplicate(true)
	preview._colors.item_selected.emit(10)
	check(preview.stage.color_example == 10 and is_equal_approx(preview.stage.elapsed, .17), "染色控件保留原时间轴暂停位置")
	preview._freeze(.36)
	check(is_equal_approx(preview.stage.elapsed, .36) and preview.stage._flights[0].action_palette == preview.stage.color_palette(), "连星样例可倒拖与定格")
	check(Stage.Catalog.choices() == saved_choices, "更换预览颜色不改用户选款")
	preview.free()
	controller.free()
	for slot in slots.values(): slot.free()
	stage.free()
	layer.free()
	print("基础行动整链染色 %d 项检查，%d 项失败" % [checks, failures])
	quit(1 if failures else 0)
