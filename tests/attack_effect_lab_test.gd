extends SceneTree

## 攻击特效调试器：配置完整性、实时预览、Shader 参数与持久化检查。

const BattleAttackEffectProfiles = preload("res://scripts/battle/battle_attack_effect_profiles.gd")
const BattleAttackTrailRenderer = preload("res://scripts/battle/battle_attack_trail_renderer.gd")
const LAB_SCENE: PackedScene = preload("res://scenes/tools/AttackEffectLab.tscn")
const Samples = preload("res://scripts/tools/hand_drawn_preview.gd")
const SNAPSHOT_PATH := "/private/tmp/project-card-attack-effect-lab-test.cfg"

var _failure_count: int = 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	BattleAttackEffectProfiles.reload_profiles(false)
	_expect(
		BattleAttackEffectProfiles.MASK_IDS == [&"soul_ribbon", &"water_flow", &"wood_thorns", &"dark_slash", &"water_shockwave", &"pixel_action"]
		and not FileAccess.file_exists("res://assets/effects/battle_trail_energy.png")
		and not FileAccess.file_exists("res://assets/effects/battle_trail_projectile.png"),
		"两种旧尾迹的样式入口和素材已删除"
	)
	for profile_id: StringName in BattleAttackEffectProfiles.PROFILE_IDS:
		var defaults := BattleAttackEffectProfiles.get_default_profile(profile_id)
		for removed_style: StringName in [&"energy", &"projectile"]:
			var old_profile := defaults.duplicate(true)
			old_profile["mask_kind"] = removed_style
			old_profile["duration"] = 0.91
			var normalized := BattleAttackEffectProfiles.normalize_profile(profile_id, old_profile)
			_expect(normalized["mask_kind"] == defaults["mask_kind"] and is_equal_approx(float(normalized["duration"]), 0.91), "旧本机样式恢复行动默认值并保留时长：%s/%s" % [profile_id, removed_style])
	var lab := LAB_SCENE.instantiate() as AttackEffectLab
	root.add_child(lab)
	await process_frame
	await process_frame
	_expect(
		lab.profile_option.item_count == BattleAttackEffectProfiles.PROFILE_IDS.size()
		and lab.mask_option.item_count == BattleAttackEffectProfiles.MASK_IDS.size()
		and lab._numeric_controls.size() == BattleAttackEffectProfiles.NUMERIC_FIELDS.size(),
		"页面展示全部攻击类型、特效样式和全部数值参数"
	)
	_expect(
		lab.effect_layer.get_child_count() > 0,
		"打开页面后无需点击即可播放实时预览"
	)
	var pixel_visual := preload("res://scripts/battle/pixel_action_visual.gd")
	_expect(lab.effect_layer.get_child(-1).get_script() == pixel_visual, "打开页面自动播放像素行动组合")
	for key: StringName in [&"pixel_launch", &"pixel_path", &"pixel_impact"]:
		var option := lab._numeric_controls[key].option as OptionButton
		_expect(option.is_visible_in_tree() and option.item_count == 15, "%s 可跨类型组合全部十五款" % key)
		option.select(14)
		option.item_selected.emit(14)
		_expect(lab._drafts[lab._current_profile_id][key] == 14, "选款修改对应草稿并立即重播")
	lab._on_mask_selected(BattleAttackEffectProfiles.MASK_IDS.find(&"soul_ribbon"))
	var warp_controls := lab._numeric_controls[&"warp_strength"] as Dictionary
	var warp_slider := warp_controls["slider"] as HSlider
	warp_slider.value = 0.275
	await process_frame
	var current_profile := lab._drafts[lab._current_profile_id] as Dictionary
	var newest_effect := lab.effect_layer.get_child(lab.effect_layer.get_child_count() - 1) as Node2D
	var ribbon := newest_effect as BattleAttackTrailRenderer.SoulRibbon
	var material := ribbon.ink
	_expect(
		is_equal_approx(float(current_profile["warp_strength"]), 0.275)
		and current_profile.has("speed_variation_strength")
		and is_equal_approx(float(material.get_shader_parameter("warp_strength")), 0.275)
		and ribbon.body.material_override == material and ribbon.view.own_world_3d
		and lab._preview_speed.visible and lab._preview_card.visible and lab._wood_target_card.visible
		and not lab._numeric_controls[&"pixel_size"].row.visible
		and not lab._numeric_controls[&"edge_threshold"].row.visible,
		"灵魂光带用真卡与三维材质实时预览，不对主形提供像素化滑杆"
	)
	lab._on_mask_selected(1)
	await process_frame
	newest_effect = lab.effect_layer.get_child(lab.effect_layer.get_child_count() - 1) as Node2D
	var beam_mesh := newest_effect.get_node("BeamMesh") as MeshInstance2D
	material = beam_mesh.material as ShaderMaterial
	_expect(
		material.shader == BattleAttackTrailRenderer.BATTLE_ENERGY_BEAM_SHADER
		and lab.mask_option.get_item_text(1) == "像素水流",
		"切换现存样式立即使用程序水流预览"
	)
	var save_error := BattleAttackEffectProfiles.save_snapshot(SNAPSHOT_PATH)
	var saved_config := ConfigFile.new()
	var load_error := saved_config.load(SNAPSHOT_PATH)
	_expect(
		save_error == OK
		and load_error == OK
		and saved_config.has_section(String(BattleAttackEffectProfiles.PROFILE_IDS[0]))
		and saved_config.has_section_key(String(BattleAttackEffectProfiles.PROFILE_IDS[0]), "warp_strength")
		and saved_config.has_section_key(
			String(BattleAttackEffectProfiles.PROFILE_IDS[0]),
			"speed_variation_strength"
		),
		"统一配置可以写入并重新读取 ConfigFile"
	)
	await _check_hand_drawn(lab)
	lab.queue_free()
	await process_frame
	if _failure_count == 0:
		print("Attack effect lab checks passed.")
	else:
		push_error("Attack effect lab checks failed: %d" % _failure_count)
	quit(_failure_count)


func _check_hand_drawn(lab: AttackEffectLab) -> void:
	var before := BattleAttackEffectProfiles.get_profiles()
	var drafts := lab._drafts.duplicate(true)
	var entry := lab.find_child("HandDrawnSamples", true, false) as Button
	entry.pressed.emit()
	await process_frame
	var samples := lab.get_node("HandDrawnPreview") as Samples
	_expect(not lab.preview_canvas.is_visible_in_tree() and samples.is_visible_in_tree(), "手绘选款独占预览区")
	var isolate := samples.find_child("EffectOnly", true, false) as CheckButton
	var selection := Samples.Catalog.choices()
	var keys := Samples.Catalog.all()
	var total := 0
	_expect(keys.size() == 25 and keys.size() == Samples.Catalog.ART.size(), "目录与 25 类画稿一一对应")
	for index: int in keys.size():
		var key: StringName = keys[index]
		samples.select(index)
		await process_frame
		var stage := samples.stage
		var variants := Samples.Catalog.names(key)
		var count := 9 if key in Samples.Catalog.KEYWORDS else 4
		_expect(variants.size() == count and stage.key == key and samples._styles.filter(
				func(b: Button) -> bool: return b.visible).size() == count, "%s 选款数与分类匹配" % key)
		var visible := stage.cards.filter(func(card: CardView) -> bool: return card.visible)
		_expect(not visible.is_empty() and stage.cards[0].size == Vector2(99, 136), "%s 使用原生卡面" % key)
		if key == &"water_spread":
			var origin := stage.cards[0].get_rect().get_center()
			_expect(visible.size() == 3 and stage.paths.size() == 2 and stage.paths[0][0] == origin
					and stage.paths[1][0] == origin and stage.paths[0][-1].x > origin.x
					and stage.paths[1][-1].x < origin.x, "水扩散共用中心锚点并命中左右邻卡")
		if key == &"rush":
			_expect(&"rush" in stage.cards[0].card_data.keywords, "号角展示在拥有突击的随从上")
		if not stage.paths.is_empty():
			var profile := BattleAttackEffectProfiles.get_default_profile(key)
			_expect(is_equal_approx(stage.impact_delay, BattleProjectileTiming.calculate_impact_delay(
					profile, Samples.Stage.SPEED_VARIANT)), "%s 预览使用战斗实际命中延迟" % key)
		for version: int in variants.size():
			samples._styles[version].pressed.emit()
			samples._key_frame.pressed.emit()
			await process_frame
			await process_frame
			_expect(stage.style == version and is_equal_approx(stage.elapsed, stage.impact_delay)
					and stage.duration > stage.impact_delay and variants.find(variants[version]) == version,
					"%s / %s 名称唯一且可停在关键帧" % [key, variants[version]])
			var official := version == Samples.Catalog.default_style(key)
			_expect(samples._colors.visible == (official and key in BattleAttackEffectProfiles.PIXEL_ACTIONS),
					"只有支持染色的正式基础行动显示预览色板 " + key)
			if key in [&"rush", &"incantation", &"last_wish"]:
				var prop := stage._keywords[0]._prop
				_expect((prop != null) == (version in [Samples.Catalog.PROP_STYLE, Samples.Catalog.CEL_STYLE]), "只有第六、七款道具创建三维视口 " + key)
				if prop != null:
					_expect(prop.visible and prop.parts.size() > 0 and prop.parts[0].mesh.get_aabb().size.z > 1.0,
							"三维道具有实体厚度 " + key)
					var pose := prop.parts[0].mesh
					samples.seek(stage.duration)
					_expect(not prop.visible, "道具在收尾时隐藏 " + key)
					samples.seek(stage.impact_delay)
					_expect(prop.visible and prop.parts[0].mesh == pose, "倒拖复用对应的道具网格 " + key)
			if key == &"melee_attack" and version == Samples.Catalog.Melee.TIDE:
				var flight := stage._flights[0]
				var tide := flight.tide
				var band := flight.ribbon
				_expect(tide != null and not tide.visible and band.is_visible_in_tree()
						and absf(band.ink.get_shader_parameter("hit_age")) < .0001, "命中帧只保留光带和短闪")
				samples.seek(stage.impact_delay + .06)
				_expect(not tide.visible and band.ink.get_shader_parameter("travel_progress") > 1.0, "命中后光带收回，出手卡不再起刀")
				samples.seek(stage.duration)
				_expect(not flight.visible, "尾迹和方粒收尾无残留")
				samples.seek(.087)
				_expect(tide.visible and tide.mesh == flight.Tide._poses[4], "倒拖回发射时恢复完整弧面")
				samples.seek(.001)
				_expect(tide._particles.mesh == null and band.ink.get_shader_parameter("release") == 0.0, "起刀时没有方粒或多余笔画")
				samples.seek(stage.impact_delay)
				_expect(not tide.visible and band.ink.get_shader_parameter("release") == 1.0, "再次跳到命中时无出手残影")
			total += 1
		samples._timeline.value = 0.09
		await process_frame
		_expect(is_equal_approx(stage.elapsed, 0.09), "时间轴可倒拖并保持暂停")
		isolate.button_pressed = true
		await process_frame
		_expect(not stage.cards[0].is_visible_in_tree() and stage.ink.is_visible_in_tree()
				and is_equal_approx(stage.elapsed, 0.09), "只看特效不重置播放位置")
		isolate.button_pressed = false
		samples.seek(stage.duration)
		await process_frame
	# 持续状态的新解除演示仍复用同一舞台，倒拖恢复常态且不写配置。
	for key: StringName in Samples.Catalog.LOOPS:
		samples.stage.release_preview = true
		samples.stage.select(key,Samples.Catalog.KEYWORD_STYLE)
		var life := Samples.Catalog.life(key)
		samples.seek(life+.18)
		var fx := samples.stage._keywords[0]
		_expect(fx.ctx.releasing and is_equal_approx(fx.ctx.release,.5), "持续状态可预览解除 " + key)
		samples.seek(.25)
		_expect(not fx.ctx.releasing and fx.ctx.release == 0.0, "解除可倒拖恢复常态 " + key)
		samples.stage.release_preview = false
	# 解除开关不改变原第六款的连续循环周期。
	samples.stage.release_preview = true
	samples.stage.select(&"sleep",Samples.Catalog.PROP_STYLE)
	samples.stage.seek(samples.stage.duration-.05)
	samples._pause.button_pressed = false
	samples._process(.10)
	_expect(samples.stage.elapsed < .11, "第六款不受新解除演示开关影响，仍连续循环")
	samples._pause.button_pressed = true
	samples.stage.release_preview = false
	_expect(total == 175 and total == Samples.Catalog.style_count() and Samples.Catalog.choices() == selection,
			"浏览全部款式不改变实战选择")
	var path := OS.get_temp_dir().path_join("project-card-hand-drawn-lab-%d.cfg" % OS.get_process_id())
	_expect(Samples.Catalog.apply({&"melee_attack": 3, &"rush": 4, &"water_spread": 2, &"shadow": -1}, path) == OK,
			"可单独选款或关闭关键词")
	Samples.Catalog.reload_choices(path)
	_expect(Samples.Catalog.selected(&"rush") == 4 and Samples.Catalog.selected(&"water_spread") == 2
			and Samples.Catalog.selected(&"shadow") == -1 and Samples.Catalog.selected(&"melee_attack") == 3,
			"选择保存后可恢复")
	_expect(Samples.Catalog.apply({&"melee_attack": -1}, path) == OK, "允许近战手动切回原特效")
	Samples.Catalog.reload_choices(path)
	_expect(Samples.Catalog.selected(&"melee_attack") == -1, "保留主动选择的原特效")
	_expect(Samples.Catalog.apply({&"rush": 2, &"water_spread": 4}, path) == ERR_INVALID_PARAMETER
			and Samples.Catalog.selected(&"rush") == 4, "越界选款不部分覆盖配置")
	Samples.Catalog.reload_choices()
	DirAccess.remove_absolute(path)
	samples.closed.emit()
	await process_frame
	_expect(lab.preview_canvas.is_visible_in_tree() and not is_instance_valid(samples)
			and lab._drafts == drafts and BattleAttackEffectProfiles.get_profiles() == before,
			"退出选款后原草稿和正式配置不变")


func _expect(condition: bool, description: String) -> void:
	if condition:
		print("PASS: %s" % description)
		return
	_failure_count += 1
	push_error("FAIL: %s" % description)
