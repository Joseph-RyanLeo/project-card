extends SceneTree

## 直接驱动实战发射入口和附着层。选款只改进程内存，不启动游戏流程或写存档。
const Main = preload("res://scripts/main.gd")
const Lab = preload("res://scripts/tools/battle_lab.gd")
const Slot = preload("res://scenes/ui/BoardSlot.tscn")
const Card = preload("res://resources/cards/ember_squire.tres")
const Renderer = preload("res://scripts/battle/battle_attack_trail_renderer.gd")
const Profiles = preload("res://scripts/battle/battle_attack_effect_profiles.gd")
const Timing = preload("res://scripts/battle/battle_projectile_timing.gd")
const Catalog = preload("res://scripts/battle/hand_drawn/catalog.gd")
const Flight = preload("res://scripts/battle/hand_drawn/flight.gd")
const Fire = preload("res://scripts/battle/battle_fire_visual.gd")

var checks := 0
var failures := 0
var hits := 0
var layer := Control.new()


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	create_timer(45.0).timeout.connect(func(): push_error("手绘实战测试超时"); quit(1))
	Profiles.reload_profiles(false)
	var original := Profiles.get_profiles()
	root.add_child(layer)
	Catalog.reload_choices(OS.get_temp_dir().path_join("empty-styles-%d.cfg" % OS.get_process_id()))
	_check(Catalog.selected(&"melee_attack") == Catalog.Melee.TIDE, "无近战选款时默认使用潮刃 3D")
	for key: StringName in Profiles.PROFILE_IDS:
		var count := 4
		_check(Catalog.names(key).size() == count, "实战画稿款式数量不符 " + key)
		if key == &"fire_burn": continue
		for style: int in count:
			await _check_flight(key, style)
	await process_frame
	_check_fallback()
	await process_frame
	if DisplayServer.get_name() != "headless":
		await _check_tide_layers()
	var actor := BattleSquadState.new()
	var target := BattleSquadState.new()
	var anchor := BattleSquadState.new()
	var slots := {}
	for state: BattleSquadState in [actor, target, anchor]:
		state.current_health = 20
		state.squad_data = SquadData.from_card(Card.duplicate(true))
		if state == target: state.squad_data.insert_card(Card.duplicate(true), 1)
		var slot := Slot.instantiate() as BoardSlot
		slot.set_squad_data(state.squad_data)
		root.add_child(slot)
		slot.position = Vector2(70 + slots.size() * 260, 80)
		slots[state] = slot
	_check_tide_feedback(slots[target])
	var controller := BattleController.new()
	for host: Control in [Main.new(), Lab.new()]:
		# 只实例化脚本，不进入大厅。接管原本在 Main._ready() 加入场景的棋子以便一并回收。
		if host is Main: host.add_child(host._hero_piece)
		host.battle_controller = controller
		host.battle_effect_layer = layer
		host._battle_state_slots = slots
		var event := BattleEffectEvent.new()
		event.source = actor
		event.anchor = anchor
		event.target = target
		event.visual_kind = &"water_spread"
		event.projectile_speed_variant = 2
		event.projectile_impact_delay = 0.147
		Catalog.set_live(event.visual_kind, 2)
		if host is Lab: host._on_projectile_launched(event)
		else: host._handle_battle_projectile_launched(event)
		var shot := layer.get_node_or_null("ElementEnergyBeam") as Flight
		_check(shot != null and shot.style == 2, "正式战斗和战斗实验室都应读取手绘选款")
		if shot != null:
			_check(shot.points[0] == slots[anchor].get_global_rect().get_center()
				and shot.points[-1] == slots[target].get_global_rect().get_center(), "水扩散必须从上一次目标飞到副目标中心")
			_check(shot.impact_delay == event.projectile_impact_delay, "发射时沿用事件命中时间")
			Catalog.set_live(event.visual_kind, -1)
			Renderer.set_flight_paused(shot, true)
			(shot.get_meta("flight_tween") as Tween).custom_step(0.15)
			_check(shot.get_meta("impact_emitted") and not layer.has_node("ElementImpact"), "飞行中改款不应叠加旧菱形冲击")
			shot.queue_free()
		host.free()
		await process_frame
	await _check_fire(controller, slots, target)
	controller.free()
	var trace := _battle_trace(slots.values(), -1)
	for style: int in Catalog.names(&"melee_attack").size():
		_check(trace.size() > 4 and trace == _battle_trace(slots.values(), style),
			"近战与水扩散第 %d 款不得改变相同种子下的发射与结算" % (style + 1))
	_check(Profiles.get_profiles() == original, "手绘选款不改动原配置及逻辑参数")
	layer.queue_free()
	for slot: BoardSlot in slots.values(): slot.queue_free()
	await process_frame
	print("手绘实战弹道及灼烧 %d 项检查，%d 项失败" % [checks, failures])
	quit(1 if failures else 0)


func _check_flight(key: StringName, style: int) -> void:
	Catalog.set_live(key, style)
	var profile := Profiles.get_profile(key)
	profile.end_padding = 35.0
	if key == &"water_spread": profile.mask_kind = &"water_shockwave"
	var variant := style % Timing.TRAVEL_SPEED_VARIANT_COUNT
	var delay := Timing.calculate_impact_delay(profile, variant)
	var path := PackedVector2Array([Vector2(120, 80), Vector2(490, 80)])
	if key in [&"heal_action", &"defense_action"]:
		path = PackedVector2Array([Vector2(80, 94), Vector2(98, 36), Vector2(98, 90)])
	var shot := Renderer.play(layer, path, profile, Color.WHITE, Color.RED,
		func(): hits += 1, 1.0, variant, delay, 2, 136.0, Rect2(450, 12, 80, 136), false, key) as Flight
	_check(shot != null and shot.style == style and shot.key == key and shot.sequence == 2, "画稿或连击序号不符 " + key)
	if shot == null: return
	_check(shot.points[0] == path[0] and shot.points[-1] == path[-1], "手绘不能继承旧路径延伸或提前撞墙 " + key)
	if key == &"water_spread": _check(shot.points == path, "水扩散须直达目标中心")
	if path.size() == 3: _check(shot.points[shot.points.size() >> 1].y < 80, "自疗、自防须保留短弧")
	if key == &"wood_pierce": _check(is_equal_approx(delay, 0.1), "木穿刺逻辑露尖时刻应为0.1秒")
	var tween := shot.get_meta("flight_tween") as Tween
	Renderer.set_flight_paused(shot, true)
	_check(not tween.is_running() and shot.process_mode == Node.PROCESS_MODE_PAUSABLE, "暂停未绑定 " + key)
	var before := hits
	Renderer.set_flight_speed(shot, 3.0)
	tween.custom_step((delay - 0.001) / 3.0)
	_check(hits == before and shot.progress < 1.0 and is_equal_approx(shot.elapsed, delay - 0.001), "倍速命中提前 " + key)
	var is_tide := Catalog.is_tide(key, style)
	if Catalog.is_basic_3d(key, style):
		_check(shot.launch != null and shot.impact != null and shot.ribbon.view == shot.launch.get_viewport()
			and shot.ribbon.view == shot.impact.get_viewport(), "新版发出命中共用原光带视口 " + key)
		shot.update_visual(.2, delay*.15)
		_check(shot.launch.visible and not shot.impact.visible and shot.launch.mesh.get_aabb().size.z > 1,
			"新版起势有真实纵深且命中未提前 " + key)
		var geometry := shot.launch.mesh
		shot.set_palette([Color.RED, Color.GREEN, Color.BLUE])
		_check(shot.launch.mesh == geometry and shot.launch.ink.get_shader_parameter("body_color") == Color.RED
			and shot.impact.ink.get_shader_parameter("edge_color") == Color.GREEN
			and shot.ribbon.ink.get_shader_parameter("tail_color") == Color.BLUE, "三通道染色覆盖发出、命中、飞行且不重建网格 " + key)
		shot.update_visual(.999, delay-.001)
	_check((shot.tide != null) == is_tide, "只有潮刃挂接出手大弧 " + key)
	if is_tide:
		_check(not shot.tide.visible and shot.ribbon.visible and shot.ribbon.ink.get_shader_parameter("hit_age") < 0,
			"命中前大弧光已收完，光带未提前短闪")
		Catalog.set_live(key, 0)
	await process_frame
	Renderer.set_flight_speed(shot, 1.0)
	tween.custom_step(0.002)
	_check(hits == before + 1 and shot.progress == 1.0 and not shot.is_queued_for_deletion(), "抵达未命中 " + key)
	if is_tide:
		var tide := shot.tide
		var band := shot.ribbon
		var frames: PackedVector4Array = band.ink.get_shader_parameter("frames")
		_check(not tide.visible and band.visible and band.ink.get_shader_parameter("hit_age") >= 0.0
				and Vector2(frames[-1].x, -frames[-1].y) == path[-1], "飞行中改款仍由原光带抵达目标，只触发一次短闪")
		_check(Vector2(tide.position.x,-tide.position.y) == path[0] + Flight.Tide.OFFSET
				and band.position == band.position.snapped(Vector2.ONE * band.PERIOD), "刀弧留在起点，透明视口对齐网点周期")
		var ink := tide.material_override as ShaderMaterial
		var sparks := tide._particles.material_override as ShaderMaterial
		_check(ink.shader == sparks.shader and not ink.get_shader_parameter("sparks")
				and sparks.get_shader_parameter("sparks") and ink.get_shader_parameter("paint"),
				"起刀方粒单独按网格投影，主刃只有明暗使用事件网点")
		_check(band.texture is ViewportTexture and band.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR
				and band.view.msaa_3d != Viewport.MSAA_DISABLED and band.view.own_world_3d
				and band.view == tide.get_viewport() and band.view == band.body.get_viewport(),
				"发出、飞行和命中共用一个三维视口")
		_check(Flight.Tide._poses.size() == 12 and Flight.Tide._poses.all(func(mesh: Mesh) -> bool:
			var mat := mesh.surface_get_material(0) as StandardMaterial3D
			return (mesh.get_surface_count() == 1 and mat != null and mat.vertex_color_use_as_albedo
				and mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED and mat.albedo_texture == null
				and mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_TEX_UV2
				and mesh.get_aabb().size.z > 0.1)), "12 格主刃保留顶点色和逐面明暗数据")
	if Catalog.is_basic_3d(key, style):
		_check(not shot.launch.visible and shot.impact.visible and shot.ribbon.ink.get_shader_parameter("impact_flash") == false,
			"专属命中接替共用短闪 " + key)
		shot.update_visual(1, delay + .19)
		_check(shot.impact.visible and not shot.ribbon.body.visible and shot.ribbon.visible, "光带先熄灭，命中继续收尾 " + key)
	await process_frame
	tween.custom_step(Catalog.life(key,style) - 0.002)
	if is_tide: _check(not shot.tide.visible, "最后一片消失后应隐藏视口")
	_check(shot.progress == 1.0 and not shot.is_queued_for_deletion(), "命中后目标漂移或提前释放 " + key)
	tween.custom_step(0.003)
	_check(hits == before + 1 and shot.is_queued_for_deletion(), "未按画稿寿命回收或重复回调 " + key)


func _check_tide_layers() -> void:
	# 在相同网格姿势下分开比较底色、网点和外飞方粒，覆盖三档游戏输出。
	var view := SubViewport.new()
	view.size_2d_override = Vector2i(160, 160)
	view.size_2d_override_stretch = true
	view.transparent_bg = true
	root.add_child(view)
	var flight := Flight.new()
	var source := Vector2(84.5, 84)
	flight.configure(&"melee_attack", Catalog.Melee.TIDE, PackedVector2Array([source, Vector2(148, 84)]),
			0, Profiles.get_profile(&"melee_attack"), .31)
	view.add_child(flight)
	flight.update_visual(.12, .083)
	var fx := flight.tide
	_check(fx.mesh == Flight.Tide._poses[4] and fx._particles.mesh == Flight.Tide._sparks[4]
		and fx.position.x == source.x and fx._particles.mesh != null, "完整刀腹在出手卡展开，方粒跟随当前格")
	var ink := fx.material_override.duplicate() as ShaderMaterial
	fx.material_override = ink
	flight.ribbon.body.hide()
	for edge: int in [2, 3, 4]:
		view.size = view.size_2d_override * edge / 2
		var frames: Array[Image] = []
		for step: int in 3:
			ink.set_shader_parameter("paint", step > 0)
			fx._particles.visible = step == 2
			flight.ribbon.view.render_target_update_mode = SubViewport.UPDATE_ONCE
			view.render_target_update_mode = SubViewport.UPDATE_ONCE
			await RenderingServer.frame_post_draw
			frames.append(view.get_texture().get_image())
		var diff := preload("res://tests/helpers/cel_layers.gd").measure(frames, edge)
		_check(diff.outline == 0 and diff.shade > 0, "网点只改变明暗，保留三维透明轮廓 %s" % view.size)
		_check(diff.squares >= 2, "独立方粒各占一个事件网点 %s" % view.size)
	view.queue_free()


func _check_tide_feedback(slot: BoardSlot) -> void:
	Catalog.set_live(&"melee_attack", Catalog.Melee.TIDE)
	slot.show_battle_target_action(CardData.ActionType.MELEE, 15, 1.0)
	var label := slot.battle_action_label
	var tween := slot._battle_action_tween
	tween.pause()
	tween.custom_step(.06)
	_check(label.modulate.a == 0.0, "命中峰值的卡内文字不遮住光带短闪")
	tween.custom_step(.06)
	_check(label.visible and label.text == "受到 15" and label.modulate.a == 1.0, "闪白后出现原伤害文字")
	slot.show_battle_target_action(CardData.ActionType.MELEE, 9, 3.0)
	slot.show_battle_target_action(CardData.ActionType.HEAL, 6, 1.0)
	_check(label.modulate.a == 1.0 and label.text.ends_with("+6"), "后续治疗即时替换等待中的近战提示")
	Catalog.set_live(&"melee_attack", 0)
	slot.show_battle_target_action(CardData.ActionType.MELEE, 5, 1.0)
	_check(label.modulate.a == 1.0 and label.text == "受到 5", "其他近战款式的提示时机不变")


func _check_fallback() -> void:
	var key := &"melee_attack"
	var path := PackedVector2Array([Vector2.ZERO, Vector2(100, 120)])
	var profile := Profiles.get_profile(key)
	Catalog.set_live(key, 1)
	var preview := Renderer.play(layer, path, profile, Color.WHITE, Color.WHITE)
	_check(preview is Renderer.PixelVisual, "原调试器不应被实战选款覆盖")
	preview.queue_free()
	Catalog.set_live(key, -1)
	var legacy := Renderer.play(layer, path, profile, Color.WHITE, Color.WHITE, Callable(), 1.0, 0, -1.0, 0, 136.0, Rect2(), false, key)
	_check(legacy is Renderer.PixelVisual, "关闭手绘应回到原像素方案")
	legacy.queue_free()
	Catalog.set_live(&"fire_burn", 2)
	var old_fire := Fire.new()
	layer.add_child(old_fire)
	old_fire.configure(Profiles.get_profile(&"fire_burn"))
	old_fire.update_visual(Rect2(120, 90, 99, 136), 0.2)
	_check(old_fire.flame.visible and old_fire.foreground.visible and old_fire._hand_front == null,
		"旧火焰预览只显示原着色器")
	old_fire.queue_free()


func _check_fire(controller: BattleController, slots: Dictionary, target: BattleSquadState) -> void:
	var visuals := {}
	var event := BattleEffectEvent.new()
	event.target = target
	event.visual_kind = &"fire_tick"
	controller.active_continuous_effects.assign([{"target": target}, {"target": target}])
	controller.elapsed_seconds = 3.0
	for style: int in Catalog.names(&"fire_burn").size():
		Catalog.set_live(&"fire_burn", style)
		Fire.play_event(event, visuals, controller, slots, layer, -10, 1200)
		var fire := visuals[target] as Fire
		_check(visuals.size() == 1 and fire._style == style and fire._cards.size() == 2, "同目标合并火焰并贴合双卡")
		_check(fire.z_index == -10 and fire._hand_front.z_index == 1200 and not fire._hand_front.z_as_relative, "火焰前后层错误")
		_check(fire._pulse_value == 1.0 and not fire.white_flash.visible, "火伤触发脉冲，不重复闪白")
		await process_frame
		controller.elapsed_seconds += Fire.PULSE_SECONDS * 0.5
		Fire.sync_targets(visuals, controller, slots, layer, -10, 1200)
		_check(is_equal_approx(fire._pulse_value, 0.5) and is_equal_approx(fire._elapsed, controller.elapsed_seconds - 3.0), "火焰应跟随战斗时钟")
	var active := visuals[target] as Fire
	var start := active._cards[0].position
	slots[target].position.x += 18
	Fire.sync_targets(visuals, controller, slots, layer, -10, 1200)
	_check(active._cards[0].position == start + Vector2(18, 0), "时钟暂停时仍须跟随卡位移动")
	target.is_banished = true
	Fire.sync_targets(visuals, controller, slots, layer, -10, 1200)
	_check(not active.visible, "放逐时火焰应隐藏")
	target.is_banished = false
	Catalog.set_live(&"fire_burn", -1)
	Fire.sync_targets(visuals, controller, slots, layer, -10, 1200)
	_check(active.flame.visible and active.foreground.visible and not active._hand_front.visible, "切回旧火焰不能叠画")
	Catalog.set_live(&"fire_burn", 1)
	event.visual_kind = &"fire_finish"
	event.effect_kind = BattleEffectEvent.EffectKind.HEALING
	controller.active_continuous_effects.clear()
	Fire.play_event(event, visuals, controller, slots, layer, -10, 1200)
	_check(active._finisher and active.white_flash.visible and not active.flame.visible, "终结治疗保留瞬白与手绘收尾")
	await process_frame
	controller.elapsed_seconds += Fire.PULSE_SECONDS + 0.001
	Fire.sync_targets(visuals, controller, slots, layer, -10, 1200)
	_check(visuals.is_empty() and active.is_queued_for_deletion() and target.current_health == 20, "终结后清理，不影响生命")


func _battle_trace(slots: Array, style: int) -> Array:
	Catalog.set_live(&"melee_attack", style)
	Catalog.set_live(&"water_spread", style)
	var controller := BattleController.new()
	controller.use_projectile_timing = true
	var lab := Lab.new()
	lab.battle_controller = controller
	lab.battle_effect_layer = layer
	var trace := []
	controller.projectile_launched.connect(lab._on_projectile_launched)
	controller.projectile_launched.connect(func(e: BattleEffectEvent):
		trace.append([e.launch_sequence, e.projectile_speed_variant, e.impact_time]))
	controller.effect_resolved.connect(func(e: BattleEffectEvent):
		trace.append([e.visual_kind, e.timestamp, e.target.runtime_id, e.effective_amount]))
	var card := CardData.new()
	card.id = &"hand_flight"
	card.base_value = 3
	card.max_health = 300
	card.cooldown_seconds = 1.0
	card.runes.assign([CardData.ElementType.WATER, CardData.ElementType.WATER, CardData.ElementType.WATER])
	var enemy: CardData = card.duplicate(true)
	enemy.cooldown_seconds = 90.0
	controller.start_battle(
		[{"squad_data": SquadData.from_card(card), "row_key": &"player_front", "formation_index": 0}],
		[{"squad_data": SquadData.from_card(enemy), "row_key": &"enemy_front", "formation_index": 0},
		{"squad_data": SquadData.from_card(enemy.duplicate(true)), "row_key": &"enemy_front", "formation_index": 1}],
		98253, false)
	for state: BattleSquadState in controller.get_all_states():
		lab._battle_state_slots[state] = slots[lab._battle_state_slots.size()]
	var before := layer.get_child_count()
	controller.advance_time(3.0)
	_check(layer.get_child_count() > before and (layer.get_child(before) is Flight) == (style >= 0), "真实控制器发射应使用选择的表现")
	lab.free()
	controller.free()
	return trace
