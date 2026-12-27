extends "res://tools/preview_table_maps.gd"

## 正式事件布景短验证：复用正常 GameDisplay、事件板和公共光照，仅用临时进度。
const NEW_POOLS := ["map/styx_tomb", "detail/map/styx_tomb", "map/bone_tribe", "detail/map/bone_tribe"]
const NEW_MAPS := ["styx_tomb", "bone_tribe"]
var _checks := 0
var _bounds_records: Array = []
var _pressed_option := false


func _initialize() -> void:
	_output = "res://docs/previews/atmosphere_event"
	super._initialize()


func _check(value: bool, message: String) -> void:
	_checks += 1
	if not value:
		_failures.append(message)
		push_error(message)


func _box(view: Control, node: MeshInstance3D) -> Rect2:
	var rect := Rect2()
	for i in 8:
		var point: Vector2 = view.to_board(node.transform * node.get_aabb().get_endpoint(i))
		rect = Rect2(point,Vector2.ZERO) if i == 0 else rect.expand(point)
	return rect


func _silhouettes(detail: bool, map_id: String) -> void:
	var view: Control = _event_preview._board.get_node("EventMine")
	var zones := [Rect2(46,6,288,32),Rect2(650,6,252,32)]
	if detail:
		zones.append(Rect2(EVENT_TABLE.SELECTED_POSITION,Vector2(166,153)).grow(8))
		# 连纸框边缘也保留，文字、选项和它们的命中矩形全部在此范围内。
		zones.append(Rect2(311,57,555,244).grow(3))
	else: zones.append(Rect2(EVENT_TABLE.DECK_POSITION,Vector2(166,153)).grow(14))
	for i in view.instances.size():
		var node: MeshInstance3D = view.instances[i]
		var rect := _box(view,node)
		var blocked := false
		for zone: Rect2 in zones:
			if zone.intersects(rect): blocked = true
		var asset: String = DECOR.pick(DECOR.active(),_event_preview._decor_key,"atmosphere-event").layout.props[i].asset
		_bounds_records.append({"map":map_id,"detail":detail,"asset":asset,"rect":[rect.position.x,rect.position.y,rect.size.x,rect.size.y],"blocked":blocked})
		_check(not blocked,"新布景留白 %s/%s %s %s" % [map_id,detail,asset,rect])
		_check(Rect2(-40,0,982,382).encloses(rect),"新摆件完整处于正常事件板取景 %s" % asset)
		_check(asset.begins_with("tomb_") if map_id == "styx_tomb" else asset.begins_with("tribe_"),"按地图使用现有模型 "+asset)
	_check(view.mouse_filter == Control.MOUSE_FILTER_IGNORE,"正式摆件不拦截输入")
	_check(view._tray.lighting == world,"摆件与正式事件托盘共用当前地图光照")


func _input_point(control: Control) -> Vector2:
	return shell.render_container.get_global_transform_with_canvas() * control.get_global_rect().get_center()


func _hover(control: Control) -> void:
	var event := InputEventMouseMotion.new()
	event.position = _input_point(control)
	event.global_position = event.position
	root.push_input(event,true)
	await process_frame
	await process_frame


func _click(control: Control) -> void:
	await _hover(control)
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = _input_point(control)
		event.global_position = event.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event,true)
		await process_frame


func _selection_contract(groups: Dictionary) -> void:
	_check(DECOR.validate(groups).is_empty(),"随包全部配置合法")
	for scope: String in NEW_POOLS:
		var group: Dictionary = groups.get(scope,{})
		_check(group.get("layouts",[]).size() == 1 and group.get("map") == 0 and group.get("global") == 0,"新增地图池独立分组 "+scope)
		if group.is_empty(): continue
		_check(group.layouts[0].weight == 100 and group.layouts[0].props.size() <= 5,"少量摆件且不改变已有概率 "+scope)
	for map_id: String in NEW_MAPS:
		var key := "event/%s/10" % map_id
		var draw := DECOR.pick(groups,key,"same-round")
		var detail := DECOR.pick(groups,DECOR.on_page(key,true),"same-round")
		_check(draw.scope == "map/"+map_id and detail.scope == "detail/map/"+map_id,"缺省抽牌和详情分别取本页地图池 "+map_id)
		_check(draw == DECOR.pick(groups,key,"same-round"),"同一轮不重抽 "+map_id)
	# 只给 pick 传独立本机表，不合并正式池；显式空布局也照常被选中。
	var local := {"global":groups.global.duplicate(true)}
	_check(DECOR.pick(local,"event/styx_tomb/10","local").scope == "global","本机缺池仍回退其自己的全局池")
	_check(DECOR.pick(local,"detail/event/styx_tomb/10","local").is_empty(),"未配详情仍为空白，不借抽牌池")
	_check(DECOR.pick({},"event/styx_tomb/10","local").is_empty(),"空配置不强行补随包池")
	local["map/styx_tomb"] = {"layouts":[{"name":"用户空布局","weight":100,"props":[]}],"map":0,"global":0}
	var blank: Dictionary = DECOR.pick(local,"event/styx_tomb/10","local")
	_check(not blank.is_empty() and blank.layout.props.is_empty(),"本机自定义空布局保持被选中")
	var custom := local.duplicate(true)
	custom["map/styx_tomb"].layouts[0].props = [DECOR.prop("tomb_stele",Vector2(72,88),37)]
	custom["map/styx_tomb"].layouts[0].props[0].locked = true
	custom["map/styx_tomb"].layouts[0].props[0].hidden = true
	_check(DECOR.pick(custom,"event/styx_tomb/10","local").layout == custom["map/styx_tomb"].layouts[0],"本机摆件位置、隐藏和锁定原样保留")
	_check(not DECOR._valid_key("event/bone_tribe/1") and DECOR._valid_key("map/bone_tribe"),"部落仅增加布景池，不创建路线")


func _show_page(map_id: String, detail: bool) -> void:
	_set_event_tray(true)
	var key := "event/%s/10" % map_id
	if detail:
		_event_preview.show_detail_immediately()
		var sample: Dictionary = _preview_paths[0].duplicate(true)
		_event_preview.show_selected(sample,false,"atmosphere-event",DECOR.on_page(key,true))
		_event_preview.detail_body.add_child(EVENT_TABLE.paper_label(sample.description))
		for caption: String in [sample.options[0].label,sample.options[1].label]:
			var button := Button.new()
			button.text = caption
			button.custom_minimum_size.y = 36
			button.add_theme_font_size_override("font_size",16)
			button.pressed.connect(func(): _pressed_option = true)
			_event_preview.detail_body.add_child(button)
	else: _event_preview.show_choices(_preview_paths,false,"atmosphere-event",-1,key)
	await process_frame
	await process_frame


func _matrix() -> void:
	_toolbar.hide()
	_records.clear()
	_failures.clear()
	var groups: Dictionary = DECOR.read(DECOR.FORMAL).groups
	_check(not main.maze_controller.story_events.config.events.is_empty(),"预览采用已有真实事件定义")
	_check(_preview_paths.size() == 3 and _preview_paths[0].path_id == "bone_tower","正常事件塔罗牌堆与白骨塔详情")
	_selection_contract(groups)
	DECOR._loaded = true
	DECOR._cache = groups
	var run_before := JSON.stringify(main.maze_controller.capture_state())
	for map_id: String in LIGHT.MAP_IDS:
		_map.select(LIGHT.MAP_IDS.find(map_id))
		world.set_period(0,false,map_id)
		world.set_weather_preview(1)
		for detail: bool in [false,true]:
			if map_id not in NEW_MAPS and detail: continue
			await _show_page(map_id,detail)
			var decor: Control = _event_preview._board.get_node("EventMine")
			var relief: MeshInstance3D = decor._relief
			if detail:
				_check(not relief or not relief.mesh, "详情页收起布景，保留说明纸 " + map_id)
			else:
				_check(relief and relief.mesh and relief.get("_current") == map_id, "抽牌时加载对应的立体布景 " + map_id)
			if map_id in NEW_MAPS:
				_silhouettes(detail,map_id)
				if detail:
					_pressed_option = false
					await _click(_event_preview.detail_body.get_child(1))
					_check(_pressed_option,"正式详情选项的真实鼠标命中完整 "+map_id)
				else:
					await _hover(_event_preview._deck)
					_check(shell.internal_viewport.gui_get_hovered_control() == _event_preview._deck,"正式牌堆命中区留白 "+map_id)
			for period: int in ([0,3] if map_id in NEW_MAPS else [0]):
				_period.select(period)
				world.set_period(period,false,map_id)
				await process_frame
				if "--capture" in OS.get_cmdline_user_args():
					await _capture("%s-%s-%s" % [map_id,"detail" if detail else "draw","morning" if period == 0 else "night"])
				_check(world.map_id == map_id and world._target == period,"正常地图时段接口只读预览")
	_check(JSON.stringify(main.maze_controller.capture_state()) == run_before,"布景预览不改变玩法、存档数据或对局随机流")
	_write_report()
	var report := {"checks":_checks,"failures":_failures,"bounds":_bounds_records,"source":"formal board_decor.json; in-process override only; normal GameDisplay camera"}
	var file := FileAccess.open(_output.path_join("verification.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t"))
	print("事件板少量装饰：%d 检查，%d 失败" % [_checks,_failures.size()])
