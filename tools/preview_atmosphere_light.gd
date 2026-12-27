extends "res://tools/preview_table_maps.gd"

## 沿用正式双方参战夹具；同进程复原旧材质/旧棚灯，隔离光照改动与其他作者的几何修改。
const BASELINE := "res://docs/previews/atmosphere_light/baseline_sources/"
const PERIODS := {0: "morning", 1: "noon", 3: "night"}
const OLD_PAINTS := {"Ground contact": 0, "Dry paint": 1, "Stone": 2, "Polished": 3, "Crystal": 3,
	"Native gold": 3, "Merchant gold": 3, "Enamel glass": 3, "Cut jewel": 3}
var _legacy_paint: Shader
var _legacy_glass: Shader
var _legacy_sparks: Shader
var _audit_rows: Array[Dictionary] = []
var _restore_materials: Array[Dictionary] = []
var _current_shaders: Array[Dictionary] = []
var _checks := 0
var _audit_failures: Array[String] = []
var _audit_view: Control


func _load_legacy(file: String) -> Shader:
	var result := Shader.new()
	result.code = FileAccess.get_file_as_string(BASELINE + file + ".txt")
	return result


func _run_preview_mode() -> bool:
	_output = _argument("output", "res://docs/previews/atmosphere_light")
	DirAccess.make_dir_recursive_absolute(_output)
	_legacy_paint = _load_legacy("event_decor_paint.gdshader")
	_legacy_glass = _load_legacy("event_decor_glass.gdshader")
	_legacy_sparks = _load_legacy("event_decor_sparks.gdshader")
	_toolbar.hide()
	main.set_process(false)
	main.maze_controller.set_process(false)
	for motion in get_processed_tweens(): motion.pause()
	var saved := JSON.stringify(main.maze_controller.capture_state())
	var avatar: CanvasItem = main.world_content.get_node("EnemyAvatar")
	var first_tint := avatar.self_modulate
	world.bind_canvas_surface(avatar)
	world._sync_canvas_surfaces()
	_check(avatar.self_modulate == first_tint, "二维装饰重复登记不累乘变黑")
	for map_index in LIGHT.MAP_IDS.size():
		_map.select(map_index)
		_select_map(map_index)
		for period: int in PERIODS:
			_period.select(period)
			world.set_period(period, false, LIGHT.MAP_IDS[map_index])
			world.set_weather_preview(1)
			world.set_process(false)
			world._fire_time = 4.0
			world.woodland_time = 4.0
			world._draw_light()
			_check(main.front_row.get_squad_count() > 0 and main.enemy_front_row.get_squad_count() > 0, "双方保持参战")
			await _scene_pair("battle", period)
			_select_view(2)
			_audit_view = _event_preview._board.get_node("EventMine")
			# 附加只读受光探针：矿石、矿灯、玻璃与手绘岩石均来自项目既有资源，不写布局配置。
			_audit_view.show_layout({"props": [DECOR.prop("vein_azure", Vector2(128, 144), 60),
				DECOR.prop("vein_handlamp", Vector2(350, 144), 70), DECOR.prop("market_tide", Vector2(570, 144), 80),
				DECOR.prop("vein_arch", Vector2(730, 174), 54)]}, "map/" + world.map_id)
			_audit_view._light_time = 4.0
			_audit_view.set_process(false)
			_audit_view._sync_light()
			var holder := _audit_view.get_parent()
			var order := _audit_view.get_index()
			holder.remove_child(_audit_view)
			holder.add_child(_audit_view)
			holder.move_child(_audit_view, order)
			await process_frame
			_audit_view.set_process(false)
			_check(_audit_view.camera.is_inside_tree() and _audit_view._tray._casters.size() == _audit_view.instances.size(), "重挂后相机与原摆件投影恢复")
			await _scene_pair("event", period)
			_audit_view = null
			_select_view(1)
			main._collection_book.set_openness(0.24) # 固定在正常开封过程的同一姿态，露出皮封和铜扣
			await _scene_pair("book", period)
			main._collection_book.set_openness(1.0)
			_select_view(0)
	for period in 4:
		world.set_period(period, false)
		_check(is_equal_approx(world.emission_weight(&"mine_ore"), [0.0, 0.0, 0.12, 1.0][period]), "矿物四时段门控")
		_check(is_equal_approx(world.emission_weight(&"mine_lamp"), [0.0, 0.0, 0.0, 1.0][period]), "矿灯四时段门控")
	_check(JSON.stringify(main.maze_controller.capture_state()) == saved, "测量和时段切换不改本局状态或 RNG")
	_check(_source_hashes() == _loaded_source_hashes, "地图脚本在同轮截图期间保持不变")
	_failures.append_array(_audit_failures)
	var report := FileAccess.open(_output.path_join("light-report.json"), FileAccess.WRITE)
	report.store_string(JSON.stringify({"checks": _checks, "failures": _failures, "rows": _audit_rows,
		"method": "同一实战进程、固定可见秒数4.0、暂停构图Tween；before只复原本轮改动前的材质/独立棚灯，不改变真实桌面灯光",
		"map_sources": _loaded_source_hashes, "map_sources_at_end": _source_hashes()}, "\t"))
	_write_report()
	print("全桌光照专项：%d 检查，%d 失败，%d 张同构截图" % [_checks, _failures.size(), _records.size()])
	return true


func _check(value: bool, message: String) -> void:
	_checks += 1
	if not value: _audit_failures.append("%s/%d %s" % [world.map_id, _period.selected, message])


func _scene_pair(scene: String, period: int) -> void:
	var prefix := "%s-%s-%s" % [world.map_id, PERIODS[period], scene]
	_apply_legacy(scene)
	await _capture(prefix + "-before")
	var before := _metrics(scene)
	_restore_current(scene)
	await _capture(prefix + "-after")
	var after := _metrics(scene)
	_audit_rows.append({"map": world.map_id, "period": period, "scene": scene, "before": before, "after": after})
	var card: CardView = main.front_row.get_squads()[0].get_card_views()[0]
	_check(card.art_content.modulate == world.card_tint and card.card_frame.modulate == world.card_tint, "卡面只使用原有受光，不叠第二层")
	_check(card.name_label.modulate == Color.WHITE and card.value_label.modulate == Color.WHITE, "文字与数值保留原色")
	if scene == "event":
		_check(_audit_view.camera.environment == world._sky, "独立事件标准材质使用同一环境光")
		_check(_audit_view._scene_sun.light_energy == world.sun.light_energy, "独立事件主光同步")
		for surfaces: Dictionary in _audit_view._active_lights.values():
			for entry: Dictionary in surfaces.values():
				var gate: float = world.emission_weight(entry.role)
				_check(is_equal_approx(entry.light.emission_energy_multiplier, entry.energy * _audit_view._emission_pulse(entry) * gate), "事件自发光跟随统一时段")
				_check(is_equal_approx(entry.particles.surface_get_material(0).get_shader_parameter("strength"), gate), "粒子与发光面一起关闭")
	if scene == "book":
		var book = main._collection_book
		_check(book._view.get_camera_3d().environment == world._sky and book._scene_sun.light_energy == world.sun.light_energy, "局内书三维棚灯已替换为桌面光")


func _apply_legacy(scene: String) -> void:
	main.world_content.get_node("EnemyAvatar").self_modulate = Color.WHITE
	if scene == "event":
		for paint: ShaderMaterial in _audit_view._paints:
			_current_shaders.append({"paint": paint, "shader": paint.shader})
			paint.shader = _legacy_glass if paint == _audit_view._glass else _legacy_paint
		_audit_view._scene_sun.hide()
		for light: OmniLight3D in _audit_view._scene_torches: light.hide()
		_audit_view.camera.environment = null
		for node: MeshInstance3D in _audit_view.instances:
			for surface in node.mesh.get_surface_count():
				var source := node.mesh.surface_get_material(surface) as StandardMaterial3D
				if not source.emission_enabled: continue
				_restore_materials.append({"node": node, "surface": surface, "paint": node.get_surface_override_material(surface)})
				if OLD_PAINTS.has(source.resource_name):
					node.set_surface_override_material(surface, _audit_view.original.get_surface_override_material(OLD_PAINTS[source.resource_name]))
				else:
					var entry: Dictionary = _audit_view._lights[node.mesh][surface]
					entry.light.emission_energy_multiplier = entry.energy * _audit_view._emission_pulse(entry)
			for spark: MeshInstance3D in node.get_children():
				if not spark.has_meta("emission_surface"): continue
				var source := node.mesh.surface_get_material(spark.get_meta("emission_surface")) as StandardMaterial3D
				spark.visible = not OLD_PAINTS.has(source.resource_name)
				var paint := spark.mesh.surface_get_material(0) as ShaderMaterial
				_current_shaders.append({"paint": paint, "shader": paint.shader})
				paint.shader = _legacy_sparks
		_audit_view.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	if scene == "book":
		var book = main._collection_book
		book._scene_sun.show()
		book._scene_sun.rotation_degrees = Vector3(-54, -35, 0)
		book._scene_sun.light_color = Color("fff1dc")
		book._scene_sun.light_energy = 0.97
		for light: OmniLight3D in book._scene_torches: light.hide()
		var warm := Environment.new()
		warm.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		warm.ambient_light_color = Color("ffe6d8")
		warm.ambient_light_energy = 0.52
		book._view.get_camera_3d().environment = warm
		for ink: ShaderMaterial in book._stack_inks: ink.set_shader_parameter("paper_edge_light", Vector3.ONE)
		book._view.render_target_update_mode = SubViewport.UPDATE_ONCE


func _restore_current(scene: String) -> void:
	for entry in _restore_materials: entry.node.set_surface_override_material(entry.surface, entry.paint)
	_restore_materials.clear()
	for entry in _current_shaders: entry.paint.shader = entry.shader
	_current_shaders.clear()
	world._sync_canvas_surfaces()
	if scene == "event":
		for node: MeshInstance3D in _audit_view.instances:
			for child in node.get_children():
				if child.has_meta("emission_surface"): child.show()
		_audit_view._sync_light()
	if scene == "book": main._collection_book._sync_scene_light()


func _metrics(scene: String) -> Dictionary:
	if DisplayServer.get_name() == "headless": return {}
	var frame: Image = shell.internal_viewport.get_texture().get_image()
	var areas := {"enemy_flat_figure": Rect2i(5, 2, 140, 150), "player_3d_figure": Rect2i(1125, 585, 105, 110),
		"player_spell_drawer": Rect2i(28, 430, 132, 190), "player_resource_drawer": Rect2i(1105, 410, 135, 120),
		"enemy_spell_drawer": Rect2i(1105, 108, 140, 220), "enemy_resource_drawer": Rect2i(28, 194, 132, 136),
		"battle_felt": Rect2i(300, 405, 160, 80), "card_art": Rect2i(554, 411, 56, 62)}
	if scene == "event":
		areas["event_tray_floor"] = Rect2i(220, 300, 300, 24)
		for index in _audit_view.instances.size():
			areas[["event_ore", "event_lamp", "event_glass", "event_handpaint"][index]] = _prop_rect(_audit_view.instances[index])
	if scene == "book":
		areas = {"book_cover_and_clasp": Rect2i(340, 315, 560, 250), "book_paper_edge": Rect2i(1040, 370, 28, 180)}
	var result := {}
	for key: String in areas:
		var area: Rect2i = areas[key]
		var sum := Vector3.ZERO
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				var color := frame.get_pixel(x, y)
				sum += Vector3(color.r, color.g, color.b)
		sum /= float(area.get_area())
		result[key] = {"rgb": [sum.x, sum.y, sum.z], "luma": sum.dot(Vector3(0.2126, 0.7152, 0.0722)),
			"rect": [area.position.x, area.position.y, area.size.x, area.size.y]}
	return result


func _prop_rect(node: MeshInstance3D) -> Rect2i:
	var box := node.get_aabb()
	var bounds := Rect2()
	for index in 8:
		var pixel: Vector2 = _audit_view.camera.unproject_position(node.global_transform * box.get_endpoint(index))
		pixel = _audit_view.get_global_transform_with_canvas() * (pixel * _audit_view.size / Vector2(_audit_view.viewport.size))
		bounds = Rect2(pixel, Vector2.ONE) if index == 0 else bounds.expand(pixel)
	return Rect2i(bounds).intersection(Rect2i(0, 0, 1280, 720))
