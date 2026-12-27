extends "res://tools/preview_hand_drawn_battle.gd"

## 七种持续状态的主场景实机夹具；不修改正式玩法、共享卡牌、用户存档或表现偏好。
## python3 tools/run_godot.py --check-errors -- --audio-driver Dummy --fixed-fps 30 --write-movie /private/tmp/keyword-states.avi --script res://tools/preview_keyword_states.gd
## 固定30fps时，正式画面展示420帧；开场初始化约十余帧。报告会打印影片中的实际帧号。
const Status = preload("res://scripts/battle/hand_drawn/status.gd")
const SHOWCASE_FRAMES := 420 # 14秒，包括原卡、七状态、解除、影蔽与遮蔽复看、再次解除
const QUIET_COOLDOWN := 99.0 # 仅覆盖本场行动冷却，让原生尺寸的卡面和持续状态保持可读
const PREVIEW_SOURCE := -612260 # 独立的临时关键词来源；解除时不会碰到卡牌自身来源

var _actors: Dictionary = {}
var _failures: Array[String] = []
var _records: Array[Dictionary] = []
var _first_frame := 0
var _defense_hits := 0
var _caption_label: Label


func _run() -> void:
	create_timer(35.0).timeout.connect(func(): push_error("持续状态实机夹具超时"); quit(2))
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i(1280, 720)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	Catalog.reload_choices(_temporary_path("choices.cfg"))
	for key: StringName in Catalog.KEYWORDS:
		if key not in Catalog.LOOPS: Catalog.set_live(key, -1)
	main = Main.instantiate()
	main.short_maze_enabled = false
	main.run_save_path = _temporary_path("run.json")
	# 只在本次实例标记符文教学已读，避免教学遮挡卡面；退出时整份临时实例直接销毁。
	for pattern: int in RunePatternResult.PatternType.values():
		var key := TaskCatalog.rune_teaching_key(pattern)
		if not key.is_empty():
			main.profile_progress.record_hint_read(key, TaskCatalog.teaching_hint(key), {"story": false, "teaching": true})
	root.add_child(main)
	while not main.startup_complete: await process_frame
	for row: BattlefieldRow in [main.front_row, main.back_row, main.enemy_front_row, main.enemy_back_row]:
		row.clear_squads()
	main.resource_board_state.clear_level_resources()
	# 前排从左到右：影蔽、放逐、耀眼、乡邻。后排：符文遮蔽、卡图遮蔽、休眠、疲劳。
	for id: String in ["scout", "heavy_knight", "rune_engraver", "armorsmith"]:
		_place(main.front_row, id, 152 + main.front_row.get_squad_count())
	for id: String in ["musketeer", "tide_archer", "field_medic", "silvermoon_priest"]:
		_place(main.back_row, id, 263 + main.back_row.get_squad_count())
	_place(main.enemy_front_row, "armorsmith", 381, true)
	main.set_world_view(main.WorldView.BATTLEFIELDS, false)
	main.set_battle_speed(0)
	main._show_battle_target_priority = false
	_caption_label = Label.new()
	_caption_label.position = Vector2(224, 100)
	_caption_label.size = Vector2(832, 56)
	_caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption_label.add_theme_font_override("font", main.BATTLE_LOG_FONT)
	_caption_label.add_theme_font_size_override("font_size", 16)
	_caption_label.add_theme_color_override("font_color", Color("e0e9e4"))
	_caption_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption_label.z_index = 300
	main.add_child(_caption_label)
	for index: int in 12: await process_frame
	var battle: BattleController = main.battle_controller
	battle.effect_resolved.connect(func(event: BattleEffectEvent):
		if event.source == battle.enemy_states[0] and event.action_type == CardData.ActionType.DEFENSE:
			_defense_hits += 1
	)
	if not main.start_battle(612260, true):
		push_error("持续状态主场景夹具开战失败")
		quit(1)
		return
	for state: BattleSquadState in battle.get_all_states():
		state.runtime_base_cooldown_override = QUIET_COOLDOWN
		state.reset_action_cooldown()
	_actors = {
		&"shadow": battle.player_states[0], &"banish": battle.player_states[1],
		&"dazzling": battle.player_states[2], &"neighbor": battle.player_states[3],
		&"rune_cover": battle.player_states[4], &"art_cover": battle.player_states[5],
		&"sleep": battle.player_states[6], &"fatigue": battle.player_states[7],
	}
	# 旧标签的visible会由正式状态刷新重设，self_modulate只在这份临时画面隐藏旧文字。
	for slot: SquadView in main._battle_state_slots.values():
		slot.battle_status_label.self_modulate.a = 0.0
		slot.battle_action_label.self_modulate.a = 0.0
	_first_frame = Engine.get_process_frames()
	print("持续状态展示起始影片帧：", _first_frame)
	for frame: int in SHOWCASE_FRAMES:
		match frame:
			0:
				_check_clear()
				_caption("前排从左到右为影蔽、放逐、耀眼、乡邻　｜　后排为符文遮蔽、卡图遮蔽、休眠、疲劳")
				_record("原卡", frame)
			30:
				_apply_focus(true)
				_caption("前排从左到右为影蔽、放逐、耀眼、乡邻　｜　后排为符文遮蔽、卡图遮蔽、休眠、疲劳")
				_record("七状态施加", frame)
			90:
				_check_active(true)
				_record("七状态稳定", frame)
			180:
				_clear_states()
				_caption("解除对照 · 同一批卡牌恢复原本外观")
				_record("七状态解除", frame)
			210:
				_check_clear()
			240:
				_apply_focus(false)
				_caption("影蔽在前排左一，符文遮蔽和卡图遮蔽在后排左一、左二")
				_record("影蔽与两种遮蔽复看", frame)
			300:
				_check_active(false)
			360:
				_clear_states()
				_caption("再次解除 · 影蔽、符文槽与卡图均回到原卡")
				_record("重点状态解除", frame)
			390:
				_check_clear()
				# 最后只让敌方铸甲师完成一次真实防御，不让弹幕遮挡前面的状态对照。
				battle.execute_immediate_action(battle.enemy_states[0], CardData.ActionType.DEFENSE)
		await process_frame
	_check_clear()
	_check(_defense_hits > 0, "末段真实防御未抵达结算")
	_check(battle.is_running() and battle.elapsed_seconds > 13.0, "战斗时钟没有正常推进")
	var report := {
		"start_movie_frame": _first_frame, "showcase_frames": SHOWCASE_FRAMES,
		"fps": 30, "segments": _records, "failures": _failures,
		"presenter_keys": Catalog.LOOPS, "defense_hits": _defense_hits,
		"battle_seconds": battle.elapsed_seconds,
		"front_left_to_right": ["scout", "heavy_knight", "rune_engraver", "armorsmith"],
		"back_left_to_right": ["musketeer", "tide_archer", "field_medic", "silvermoon_priest"],
	}
	var report_path := _temporary_path("report.json")
	var report_file := FileAccess.open(report_path, FileAccess.WRITE)
	if report_file != null: report_file.store_string(JSON.stringify(report, "\t"))
	print("持续状态实机验证：", JSON.stringify(report), "；报告：", report_path)
	main.queue_free()
	await process_frame
	quit(0 if _failures.is_empty() else 1)


func _temporary_path(suffix: String) -> String:
	return OS.get_temp_dir().path_join("keyword-states-%d-%s" % [OS.get_process_id(), suffix])


func _caption(text_value: String) -> void:
	_caption_label.text = text_value


func _apply_focus(all_states: bool) -> void:
	var shadow: BattleSquadState = _actors[&"shadow"]
	var rune: BattleSquadState = _actors[&"rune_cover"]
	var art: BattleSquadState = _actors[&"art_cover"]
	shadow.moon_shadowed = true
	_check(rune.mask_rune_slot(rune.get_effect_source(), 1), "无法遮蔽火枪手的中间符文")
	art.grant_runtime_keyword(&"styx_suppressed", PREVIEW_SOURCE)
	if all_states:
		var battle: BattleController = main.battle_controller
		var banish: BattleSquadState = _actors[&"banish"]
		var dazzling: BattleSquadState = _actors[&"dazzling"]
		var sleeping: BattleSquadState = _actors[&"sleep"]
		var fatigue: BattleSquadState = _actors[&"fatigue"]
		banish.is_banished = true
		dazzling.grant_runtime_keyword(&"dazzling", PREVIEW_SOURCE)
		sleeping.apply_sleep(&"keyword_state_preview", battle.elapsed_seconds + 99.0)
		fatigue.add_buff_stacks(BattleRules.FATIGUE_BUFF_ID, 1)
		# 复用并肩作战的正式授予记录，只给后邻仍在场的铸甲师；不伪造关键词播放信号。
		battle._side_by_side_grants.append({"spell_instance_id": &"keyword_state_preview", "state": _actors[&"neighbor"]})
	main._on_battle_states_changed()


func _clear_states() -> void:
	var battle: BattleController = main.battle_controller
	for state: BattleSquadState in _actors.values():
		state.moon_shadowed = false
		state.is_banished = false
		state.revoke_runtime_keyword(&"dazzling", PREVIEW_SOURCE)
		state.revoke_runtime_keyword(&"styx_suppressed", PREVIEW_SOURCE)
		state.sleep_source_until.erase(&"keyword_state_preview")
		state.add_buff_stacks(BattleRules.FATIGUE_BUFF_ID, -state.get_buff_stacks(BattleRules.FATIGUE_BUFF_ID))
	var rune: BattleSquadState = _actors[&"rune_cover"]
	rune.unmask_rune_slot(rune.get_effect_source(), 1)
	battle._side_by_side_grants.clear()
	main._on_battle_states_changed()


func _check_active(all_states: bool) -> void:
	var expected: Array[StringName] = [&"shadow", &"cover"]
	if all_states: expected.assign(Catalog.LOOPS)
	var counts := {}
	for effect: Variant in main._keyword_fx._loops.values():
		if is_instance_valid(effect): counts[effect.key] = int(counts.get(effect.key, 0)) + 1
	for key: StringName in expected:
		_check(int(counts.get(key, 0)) > 0, "正式Presenter没有接入%s" % key)
	_check(int(counts.get(&"cover", 0)) == 2, "遮蔽应同时显示一个符文槽和一块卡图")
	for id: StringName in [&"rune_cover", &"art_cover"]:
		var state: BattleSquadState = _actors[id]
		var slot: SquadView = main._battle_state_slots[state]
		var entries := Status.collect(main.battle_controller, state, slot)
		var covers := entries.filter(func(entry: Dictionary) -> bool: return entry.key == &"cover")
		_check(covers.size() == 1, "%s没有唯一的正式遮蔽区域" % id)
		if covers.size() != 1: continue
		var cover: Dictionary = covers[0]
		var view: CardView = cover.card
		var expected_rect := view.get_rune_slot_rect(1) if id == &"rune_cover" else Rect2(view.art_area_position, view.art_area_size)
		expected_rect.position -= view.size * 0.5
		_check(cover.region == expected_rect, "%s没有锚定真实卡面区域" % id)
	print("持续状态接入：", counts)


func _check_clear() -> void:
	_check(main._keyword_fx._loops.is_empty(), "解除后正式Presenter仍保留持续状态")


func _record(label: String, frame: int) -> void:
	var movie_frame := Engine.get_process_frames()
	_records.append({"label": label, "showcase_frame": frame, "movie_frame": movie_frame})
	print("持续状态影片帧 %d（展示帧%d）：%s" % [movie_frame, frame, label])


func _check(value: bool, message: String) -> void:
	if value: return
	_failures.append(message)
	push_error(message)
