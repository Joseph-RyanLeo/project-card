extends "res://tests/shop_event_materials_20261020_test.gd"

const Decor = preload("res://scripts/data/event_decor.gd")
const View = preload("res://scripts/ui/event_decor_view.gd")
const FOREST := "event/spirit_stained_forest/3"
const MAP := "map/spirit_stained_forest"
var tmp := "/private/tmp/project-card-decor-%d" % OS.get_process_id()


func _key(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event,true)
		await process_frame


func _capture_lab(tag: String) -> void:
	if DisplayServer.get_name() == "headless" or not "--capture" in OS.get_cmdline_user_args(): return
	await RenderingServer.frame_post_draw
	shell.internal_viewport.get_texture().get_image().save_png("/private/tmp/wood-layout-" + tag + ".png")


func _right(point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = shell.render_container.get_global_transform_with_canvas() * point
	event.global_position = event.position
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = pressed
	event.button_mask = MOUSE_BUTTON_MASK_RIGHT if pressed else 0
	root.push_input(event,true)
	await process_frame


func _test_layers(lab: Control) -> void:
	var stage: Control = lab.stage
	var original: Array = stage.props.duplicate(true)
	lab._select_item(0)
	lab._adjust(784,"x")
	lab._adjust(47,"y")
	lab._adjust(45,"scale")
	var tree: Dictionary = stage.props[0].duplicate()
	var point: Vector2 = stage.global_position + View.INNER.position + Vector2(784,18)
	await _motion(point)
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var image: Image = stage.view.texture.get_image()
		check(image.get_used_rect().position.y < 2*(View.INNER.position.y - stage.view.position.y),"树冠越过内框上沿")
	await _capture_lab("edge")
	for step: Array in [[0,1],[1,0],[2,12],[3,0]]:
		await _motion(point)
		await _right(point,true)
		await _right(point,false)
		check(lab._layer_menu.visible and not lab._layer_actions[step[0]].disabled,"右击弹出可操作的层级菜单")
		if not lab._layer_menu.visible: return
		if step[0] == 0: await _capture_lab("layers")
		await _click(lab._layer_actions[step[0]])
		check(stage.index==step[1] and stage.props[stage.index]==tree,"层级按钮保持物件位置和选择 %d" % step[0])
		check(stage.view.to_board(stage.view.instances[stage.index].position).distance_to(View.INNER.position + Vector2(784,47)) < 0.1,"前后顺序不引起投影漂移")
	lab._history(false)
	check(stage.index==12 and stage.props.back()==tree,"撤销置底")
	lab._history(true)
	check(stage.index==0 and stage.props.front()==tree,"重做置底")
	await _motion(point)
	await _right(point,true)
	await _motion(point+Vector2(9,6))
	await _right(point+Vector2(9,6),false)
	check(not lab._layer_menu.visible and stage.props[0].pitch==6 and stage.props[0].roll==-9,"右拖仍可倾斜")
	for i in 8: lab._history(false)
	check(stage.props==original,"撤销全部层级与位移修改")
	# 完全重叠时命中最前一件，也可以在列表选择背后的物件并右击提到最前。
	lab._add_layout("重叠",[
		Decor.prop("20_shrub",Vector2(110,120),80),
		Decor.prop("21_holly",Vector2(110,120),80),
	],lab.key)
	var center := Vector2(110,100) + Vector2(View.INNER.position)
	check(stage._hit(center)==1,"重叠命中最前层")
	lab._select_item(0)
	check(stage._hit(center,true)==0,"右击优先操作被盖住的已选物件")
	var front: MeshInstance3D = stage.view.instances[1]
	var back: MeshInstance3D = stage.view.instances[0]
	var difference := front.position - back.position
	check(difference.dot(stage.view.camera.basis.z)>0.5,"重叠摆件深度沿镜头分离")
	lab._reorder(2)
	check(stage.props[stage._hit(center)].asset=="20_shrub","置顶后命中顺序同步刷新")
	lab._history(false)
	lab._history(false)


func _test_pages(lab: Control) -> void:
	var draw_group: Dictionary = lab._group().duplicate(true)
	var detail := Decor.DETAIL + FOREST
	lab._page.select(1)
	lab._page.item_selected.emit(1)
	check(lab.key==detail and lab.stage.detail_ui.visible and not lab.stage.draw_ui.visible,"左上切换详情保留所选关卡")
	check(not lab.stage.view.original.visible and Decor.pick(lab.groups,detail,"default").is_empty(),"详情不继承抽牌布景")
	lab._navigate("detail/battle/spirit_stained_forest/3")
	check(lab.stage.detail_ui.get_node("SelectedEventCard").definition.kind=="battle","战斗详情显示备战样例")
	lab._navigate("detail/event/twisted_vein/3")
	lab._from_market()
	check(lab.stage.view.instances.size()==7,"商店货摊的详情版")
	await _click(lab._time_button)
	check(lab.stage.period == 1 and lab.stage.detail_ui.visible, "详情页也可切换光照")
	await _capture_lab("market-detail")
	lab._navigate("detail/global")
	lab._from_mine()
	await _capture_lab("detail-mine")
	lab._navigate(Decor.map_key(detail))
	lab._from_vein()
	await _capture_lab("detail-vein")
	lab._navigate(detail)
	lab._from_forest()
	lab._weight(50,0)
	lab._weight(25,"global")
	lab._weight(25,"map")
	lab._show(0)
	await process_frame
	await _capture_lab("detail")
	check(lab._group().layouts[0].props.size()==9 and Decor.validate(lab.groups).is_empty(),"详情独立设置关卡和两级池")
	var scopes := {}
	for n in 2000:
		var result := Decor.pick(lab.groups,detail,str(n))
		scopes[result.scope] = scopes.get(result.scope,0)+1
	for scope: String in [detail,"detail/global",Decor.map_key(detail)]:
		check(abs(scopes.get(scope,0)-(1000 if scope==detail else 500))<90,"详情概率 " + scope)
	var wrong: Dictionary = lab.groups.duplicate(true)
	wrong.erase("detail/global")
	check(not Decor.validate(wrong).is_empty(),"详情池为空时不能借用抽牌池补齐权重")
	lab._page.select(0)
	lab._page.item_selected.emit(0)
	check(lab.key==FOREST and lab._group()==draw_group,"切回原关卡保留独立布景")


func _check_library(lab: Control, category: int, prefix: String, total: int, count: int) -> void:
	lab._category.select(category)
	lab._filter()
	await process_frame
	check(lab.stage.view.instances.size()==count and Decor.validate(lab.groups).is_empty(),prefix+"模板可用")
	var visible_parts := 0
	for button: Button in lab._library.get_children():
		if not button.visible: continue
		visible_parts += 1
		var asset := String(button.name)
		check(asset.begins_with(prefix) and Rect2(Vector2.ZERO,lab._atlas.size).encloses(button.icon.region),"缩略图在图集内 " + asset)
		var prop: MeshInstance3D = lab.stage.view.make_instance(asset)
		check(absf(prop.get_aabb().position.y)<0.002,"底部落地 " + asset)
		for idx in prop.mesh.get_surface_count():
			var mat := prop.mesh.surface_get_material(idx) as StandardMaterial3D
			check(mat.vertex_color_use_as_albedo, "顶点涂装 " + asset)
			if mat.resource_name in ["Lantern","Lamplight","Gill","Firelight"]:
				check(mat.emission_enabled,"灯火自发光 " + asset)
				continue
			if mat.resource_name == "Clear glass":
				var shell_mat := prop.get_surface_override_material(idx) as ShaderMaterial
				check(shell_mat != null and shell_mat.shader == preload("res://shaders/event_decor_glass.gdshader"),"瓶壁透明材质 " + asset)
				continue
			var gloss := 1.0 if mat.resource_name in ["Crystal","Native gold","Polished","Merchant gold","Enamel glass","Cut jewel"] else (0.012 if mat.resource_name=="Stone" else 0.06)
			var paint := prop.get_surface_override_material(idx) as ShaderMaterial
			check(paint!=null and is_equal_approx(paint.get_shader_parameter("gloss_strength"),gloss),"材质高光 " + asset)
		prop.free()
	check(visible_parts==total,prefix+"分类包含全部分件")


func _run() -> void:
	create_timer(75).timeout.connect(func(): push_error("事件板布景测试超时"); quit(1))
	# 测试进程不读取或修改开发者已保存的布景和存档。
	Decor._cache = {}
	Decor._loaded = true
	shell = DISPLAY.instantiate()
	main = shell.get_node("RenderContainer/InternalViewport/DesignCanvas/Main")
	main.run_save_path = tmp + "-run.json"
	root.add_child(shell)
	shell.apply_display_mode(shell.DisplayMode.WINDOW_1080P if "--hd" in OS.get_cmdline_user_args() else shell.DisplayMode.WINDOW_720P)
	await create_timer(0.55).timeout
	maze = main.maze_controller
	var chosen := _deal("so_close")
	await create_timer(1.1).timeout
	var seed_before := maze.run.rng.state
	await _key(KEY_ESCAPE)
	while main._escape_pause_menu.is_transitioning(): await process_frame
	await _click(main._escape_pause_menu.find_child("DeveloperToolsButton",true,false))
	var entry := main._escape_pause_menu.find_child("EventDecorEditorButton",true,false) as Button
	check(entry != null and entry.is_visible_in_tree() and Rect2(0,0,1280,720).encloses(entry.get_global_rect()),"暂停菜单可见布景入口")
	await _capture_lab("menu")
	await _click(entry)
	while shell.screen_transition.busy: await process_frame
	var lab: Control = shell._decor_editor
	check(is_instance_valid(lab) and not main.visible,"真实点击进入布景编辑器")
	if not is_instance_valid(lab): quit(1); return
	lab.save_path = tmp + ".json"
	check(lab.key == Decor.current(maze.run,main.is_smith_tutorial()),"自动定位抽牌关卡")
	lab._navigate("global")
	lab.groups.clear()
	lab._show(0)
	lab._from_mine()
	check(lab.stage.props.size()==18 and lab.stage.view.instances.size()==18,"矿脉各分件独立")
	lab._navigate("map/twisted_vein")
	lab._from_vein()
	await _check_library(lab,3,"vein_",24,12)
	await _capture_lab("vein")
	var initial_props: Array = lab.stage.props.duplicate(true)
	var first_prop: MeshInstance3D = lab.stage.view.instances[0]
	var live_light: Variant = main.world_content.get_node("WoodWorld")
	var actual_period: int = live_light._target
	var preview_light: Variant = lab.stage.lighting
	for period in [1, 2, 3, 0]:
		await _click(lab._time_button)
		await process_frame
		check(lab.stage.period == period and lab.stage.lighting._target == period, "时间按钮切换到 " + lab.PERIOD_NAMES[period])
		var duration: float = preview_light.CROSSING if period in [1, 2] else preview_light.TWILIGHT
		check(preview_light._duration == duration and preview_light._elapsed > 0 and preview_light._elapsed < duration, "时间按钮按正式对局时长启动渐变")
		if "--capture" in OS.get_cmdline_user_args():
			await create_timer(duration * 0.5).timeout
		else:
			preview_light._process(maxf(0.0, duration * 0.5 - preview_light._elapsed))
		check(preview_light._phase > preview_light._start and preview_light._phase < preview_light._end, "光源经过两个时段之间的角度")
		if period in [3, 0]:
			check(preview_light.sun.visible and preview_light.torches[0].visible, "日出日落时日光和火光交接")
		await _capture_lab("transition-" + str(period))
		if "--capture" in OS.get_cmdline_user_args():
			await create_timer(duration * 0.5).timeout
		else:
			preview_light._process(duration)
		check(preview_light._phase == period, "光照到达所选时段")
		check(lab.stage.lighting.torches[0].visible == (period == 3), "仅晚上开启火光")
		check(lab.stage.props == initial_props and lab.stage.view.instances[0] == first_prop and live_light._target == actual_period, "时间预览不重抽、不修改对局")
		if DisplayServer.get_name() != "headless":
			for frame in 8: await RenderingServer.frame_post_draw
			var preview: Image = lab.stage.view.viewport.get_texture().get_image()
			check(preview.get_used_rect().size.x > 800, "切换时段后摆件仍然可见")
		await _capture_lab("period-" + str(period))
	lab._navigate("shop/twisted_vein/3")
	lab._from_market()
	await _check_library(lab,4,"market_",43,16)
	await _capture_lab("market")
	lab._transfer(tmp+"-market.json",true,0)
	# JSON 数字读回后统一为浮点，用相同的解析方式比较导入前后的摆件。
	var expected: Array = JSON.parse_string(JSON.stringify(lab._layout().props))
	lab._transfer(tmp+"-market.json",false,0)
	check(lab._group().layouts.size()==2 and lab._layout().props == expected,"商店模板导出后可重新导入全部摆件")
	lab._history(false)
	lab._category.select(0)
	lab._filter()
	lab._navigate(MAP)
	lab._from_forest()
	lab._rename("森林通用")
	lab._navigate(FOREST)
	lab._navigate(MAP)
	lab._scope.select(0)
	lab._switch(0)
	check(lab.key == FOREST,"查看通用池后保留关卡")
	lab._from_forest()
	lab._rename("灵染之森 1-3A")
	lab._duplicate_layout()
	lab._rename("灵染之森 1-3B")
	lab._weight(25,0)
	lab._weight(25,1)
	lab._weight(50,"global")
	lab._show(0)
	await process_frame
	await _capture_lab("example")
	check(Decor.validate(lab.groups) == "", "关卡、地图池和全局池配置有效")
	var counts := {}
	for i in 10000:
		var choice := Decor.pick(lab.groups,FOREST,str(i))
		var title: String = choice.layout.name
		counts[title] = counts.get(title,0)+1
	print("ROLLS ",counts)
	for title: String in ["灵染之森 1-3A","灵染之森 1-3B","月辉矿脉"]:
		check(absi(counts.get(title,0) - (5000 if title == "月辉矿脉" else 2500)) < 200,"概率符合配置 " + title)
	for kind: String in ["shop","battle"]:
		check(Decor.pick(lab.groups,Decor.level(kind,"spirit_stained_forest",3),"test").scope == MAP,"未配置的其他抽牌先取地图池")
	check(Decor.pick(lab.groups,"event/styx_tomb/10","test").scope == "global","无地图池回退全局池")
	lab._weight(25,"global")
	lab._weight(25,"map")
	var mixed: Dictionary = lab.groups.duplicate(true)
	mixed[MAP].layouts[0].weight = 60
	mixed[MAP].layouts.append({"name":"池内二号","weight":40,"props":[]})
	check(Decor.validate(mixed).is_empty(),"地图池、全局池和关卡可共存")
	var hits := {}
	for i in 10000:
		var pick := Decor.pick(mixed,FOREST,str(i))
		hits[pick.layout.name] = hits.get(pick.layout.name,0) + 1
	check(hits.size()==5 and absi(hits.get("森林通用",0)-1500)<150 and absi(hits.get("池内二号",0)-1000)<150,"先抽池再按 60/40 取景")
	lab._random_preview()
	check(lab._preview and not lab.stage.editing,"随机预览隔离编辑")
	lab._random_preview()
	lab._weight(0,"global")
	check(not Decor.save(lab.groups,lab.save_path).is_empty() and not FileAccess.file_exists(lab.save_path),"非百分之百不写盘")
	lab._weight(50,"map")
	lab._duplicate_layout()
	lab._delete_layout()
	lab._show(0)
	var start: Vector2 = lab.stage.global_position + View.INNER.position + Vector2(104,106)
	await _motion(start)
	await _mouse(start,true)
	await _motion(start+Vector2(12,10),true)
	await _mouse(start+Vector2(12,10),false)
	check(lab.stage.index == 0 and is_equal_approx(lab.stage.props[0].x,116.0), "真实指针选中并移动树冠")
	var wheel := InputEventMouseButton.new()
	wheel.position = shell.render_container.get_global_transform_with_canvas() * (start + Vector2(12,10))
	wheel.global_position = wheel.position
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	root.push_input(wheel,true)
	wheel = wheel.duplicate()
	wheel.pressed = false
	root.push_input(wheel,true)
	await process_frame
	check(lab.stage.props[0].yaw == 15,"滚轮旋转")
	lab._history(false)
	check(lab.stage.props[0].yaw == 0,"撤销旋转")
	lab._history(true)
	check(lab.stage.props[0].yaw == 15,"恢复旋转")
	var source: Vector2 = lab._library.get_child(0).get_global_rect().get_center()
	var target: Vector2 = lab.stage.global_position + View.INNER.position + Vector2(290,186)
	await _motion(source)
	await _mouse(source,true)
	await _motion(source+Vector2(15,-24),true)
	await _motion(target,true)
	await _mouse(target,false)
	check(lab.stage.props.size()==13 and lab.stage.props.back().asset=="01_fir" and absf(lab.stage.props.back().x-290)<2,"从素材库拖入冷杉")
	await _test_layers(lab)
	await _test_pages(lab)
	lab._save()
	var saved: Dictionary = Decor.read(lab.save_path)
	check(saved.has("groups") and Decor.validate(saved.groups).is_empty(),"保存后重新读入")
	if not saved.has("groups"): quit(1); return
	for i in 100:
		check(Decor.pick(saved.groups,FOREST,str(i)).layout.name == Decor.pick(lab.groups,FOREST,str(i)).layout.name, "回读不改变同轮抽取")
	for mode in 3:
		var path := tmp + "-%d.json" % mode
		lab._transfer(path,true,mode)
		check(not Decor.read(path).is_empty(),"导出范围 %d" % mode)
		lab._transfer(path,false,mode)
		if mode == 0:
			check(lab._group().layouts.size()==3 and lab._layout().weight==0,"单套导入追加，保留原有比例")
			lab._history(false)
		else:
			var confirm: ConfirmationDialog = lab.find_children("*","ConfirmationDialog",false,false).back()
			confirm.confirmed.emit()
			await process_frame
		check(Decor.validate(lab.groups).is_empty(),"导入范围 %d" % mode)
	var wrong := saved.duplicate(true)
	wrong.groups[FOREST].layouts[0].props[0].asset = "res://scenes/Main.tscn"
	check(not Decor.validate(wrong.groups).is_empty(),"拒绝非素材清单路径")
	check(maze.run.rng.state==seed_before,"布景编辑、预览不动局内随机流")
	var live_key := Decor.current(maze.run,main.is_smith_tutorial())
	var live: Dictionary = saved.groups.duplicate(true)
	live[live_key] = {"layouts":[{"name":"测试森林","weight":100,"props":live[MAP].layouts[0].props}], "map":0, "global":0}
	Decor._cache = live
	maze._event_table.refresh_decor()
	var view: TextureRect = maze._event_table._board.get_node("EventMine")
	var tray: Control = maze._event_table._board.get_node("TableTray")
	check(tray.viewport.find_world_3d() == main.world_content.get_node("WoodWorld/Table").find_world_3d()
		and view.viewport.find_world_3d() != tray.viewport.find_world_3d()
		and tray._casters.size() == view.instances.size() and tray._casters[0].mesh == view.instances[0].mesh,
		"正式布景前景独立取景，在共享世界的槽底投射同一网格的阴影")
	check(view.instances.size() == 12 and not view.original.visible and view.mouse_filter==Control.MOUSE_FILTER_IGNORE,"正式抽牌桌应用配置并穿透点击")
	check(lab.groups == saved.groups, "全部配置导入后与磁盘结果一致")
	lab._save()
	await _key(KEY_ESCAPE)
	await create_timer(0.6).timeout
	check(not shell.is_developer_tool_open() and main.visible,"返回原对局")
	await _capture_lab("live")
	if DisplayServer.get_name() != "headless":
		live_light.set_period(ShortMazeRunState.Period.NIGHT, false)
		for frame in 4: await RenderingServer.frame_post_draw
		var night_image: Image = view.viewport.get_texture().get_image()
		check(night_image.get_used_rect().size.x > 800, "夜间正式森林摆件保持可见")
		await _capture_lab("forest-night")
		live_light.set_period(actual_period, false)
	live[live_key] = saved.groups["map/twisted_vein"]
	maze._event_table.refresh_decor()
	await process_frame
	check(view.instances.size()==12 and view.instances[0].mesh == view.asset_mesh("vein_adit"),"正式抽牌桌显示扭曲矿脉")
	await _capture_lab("vein-live")
	live[live_key] = saved.groups["shop/twisted_vein/3"]
	maze._event_table.refresh_decor()
	await process_frame
	check(view.instances.size()==16 and view.instances[0].mesh == view.asset_mesh("market_counter"),"正式抽牌桌显示商店货摊")
	await _capture_lab("market-live")
	var spark_props := [Decor.prop("10_waystone", Vector2(210,160), 100), Decor.prop("market_treasury", Vector2(620,160), 100)]
	spark_props.append(Decor.prop("market_lantern", Vector2(380,160), 100))
	spark_props.append(Decor.prop("23_glowcaps", Vector2(490,160), 100))
	view.show_layout({"props":spark_props})
	check(view.is_processing() and view.instances[0].has_node("GlowSparks"), "符文按发光面生成粒子并定时刷新")
	var rune: MeshInstance3D = view.instances[0]
	var source_energy := 0.0
	var light: StandardMaterial3D
	for index in rune.mesh.get_surface_count():
		var emitter := rune.mesh.surface_get_material(index) as StandardMaterial3D
		if emitter.emission_enabled:
			source_energy = emitter.emission_energy_multiplier
			light = rune.get_surface_override_material(index) as StandardMaterial3D
			check(light != emitter, "呼吸亮度不改写源材质")
			break
	var particles := rune.get_node("GlowSparks").mesh as Mesh
	check(particles.surface_get_array_len(0) == View.SPARK_COUNT * 6, "发光面只生成少量飘动粒子")
	var minimum := INF
	var maximum := 0.0
	var fire_levels: Array[float] = []
	var cap_levels: Array[float] = []
	for tick in 96:
		view._process(View.SPARK_FRAME)
		var ratio: float = light.emission_energy_multiplier / source_energy
		minimum = minf(minimum, ratio)
		maximum = maxf(maximum, ratio)
		for index in [2, 3]:
			var prop: MeshInstance3D = view.instances[index]
			for surface in prop.mesh.get_surface_count():
				var base := prop.mesh.surface_get_material(surface) as StandardMaterial3D
				if not base.emission_enabled: continue
				var lit := prop.get_surface_override_material(surface) as StandardMaterial3D
				var levels := fire_levels if index == 2 else cap_levels
				levels.append(lit.emission_energy_multiplier / base.emission_energy_multiplier)
	check(not fire_levels.is_empty() and fire_levels.min() >= 0.87 and fire_levels.max() - fire_levels.min() > 0.08, "灯火摇曳且保留暖亮底光")
	check(not cap_levels.is_empty() and cap_levels.min() >= 0.67 and cap_levels.max() <= 0.73 and cap_levels.max() - cap_levels.min() > 0.03, "蘑菇的菌盖和光斑都只有微弱呼吸")
	check(minimum > 0.5 and minimum < 0.56 and maximum > 1.18, "呼吸周期内保留底光并达到亮峰")
	var chest: MeshInstance3D = view.instances[1]
	var polished := view.original.get_surface_override_material(3) as ShaderMaterial
	for surface in chest.mesh.get_surface_count():
		if chest.mesh.surface_get_material(surface).resource_name in ["Merchant gold", "Cut jewel"]:
			check(chest.get_surface_override_material(surface) == polished, "金边与宝石复用平滑反光材质")
	for index in [0, 2, 3]: spark_props[index].hidden = true
	view.place_all(spark_props)
	check(not view.is_processing(), "隐藏最后一个发光摆件后停止刷新")
	maze._event_table.refresh_decor()
	var detail_key := Decor.on_page(live_key,true)
	live[detail_key] = {"layouts":[{"name":"详情预览","weight":100,"props":live[Decor.DETAIL+FOREST].layouts[0].props}],"map":0,"global":0}
	await _click(maze._event_table._deck)
	if maze._event_table.busy: await maze._event_table.choices_ready
	await _click(maze._event_table.cards[chosen])
	var deadline := Time.get_ticks_msec()+2000
	while not maze._event_table.has_node("IncomingEventBoard") and Time.get_ticks_msec() < deadline:
		await process_frame
	var incoming: Node = maze._event_table.get_node_or_null("IncomingEventBoard/EventMine")
	check(incoming != null and incoming.instances.size()==9,"翻牌入场展示详情专属布景")
	await create_timer(1.3).timeout
	var board: Control = maze._event_table._board
	var detail: Control = board.get_node_or_null("EventMine")
	check(Decor.current(maze.run,main.is_smith_tutorial())==detail_key and detail!=null and detail.instances.size()==9,"正式详情落位保持同套布景")
	check(detail != null and detail.z_index>0 and detail.mouse_filter==Control.MOUSE_FILTER_IGNORE,"正式详情摆件在纸面上方，且不拦截点击")
	while not maze._event_table.gamepad_options_ready(): await process_frame
	await _capture_lab("detail-live")
	Decor._cache = {}
	maze._event_table.refresh_decor()
	check(not board.has_node("EventMine"),"清空配置后详情即时还原为空白")
	Decor._cache = live
	maze._event_table.refresh_decor()
	check(board.has_node("EventMine"),"详情保存后可即时补挂布景")
	var choice_button := maze._event_table.detail_body.find_children("*","Button",true,false)[0] as Button
	var center: Vector2 = choice_button.get_global_rect().get_center() - board.global_position - View.INNER.position
	live[detail_key].layouts[0].props = [Decor.prop("03_elder",center+Vector2(0,32),55)]
	maze._event_table.refresh_decor()
	await process_frame
	await _click(choice_button)
	check(maze.run.selected_path.has("story_result"),"摆件覆盖正式选项时点击仍能触发事件")
	shell.queue_free()
	await process_frame
	await create_timer(0.15).timeout
	print("事件板布景：%d 断言，%d 失败" % [assertions,failures])
	quit(0 if failures==0 else 1)
