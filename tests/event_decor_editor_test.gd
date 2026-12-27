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


func _test_depth(lab: Control) -> void:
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
	check(stage.view.to_board(stage.view.instances[0].position).distance_to(View.INNER.position + Vector2(784,47)) < 0.1,"落点在真实桌面上，保留旧坐标投影")
	await _right(point,true)
	await _motion(point+Vector2(9,6))
	await _right(point+Vector2(9,6),false)
	check(is_equal_approx(stage.props[0].pitch,6.0) and is_equal_approx(stage.props[0].roll,-9.0),"右拖倾斜，顺序不变")
	lab._history(false)
	check(stage.props[0]==tree,"撤销真实倾角")
	lab._history(true)
	check(is_equal_approx(stage.props[0].roll,-9.0),"重做真实倾角")
	for i in 4: lab._history(false)
	check(stage.props==original,"撤销位移、缩放和角度")
	# 沿视线错开两株同形灌木，靠近镜头的一株必须始终可选，跟保存顺序无关。
	var low := Decor.prop("20_shrub",Vector2(110,120),80)
	var high := low.duplicate()
	high.height = 22
	high.y += high.height * stage.view.camera.basis.y.y
	lab._add_layout("立体遮挡",[high,low],lab.key)
	var center := Vector2(110,100) + Vector2(View.INNER.position)
	var front: MeshInstance3D = stage.view.instances[0]
	var back: MeshInstance3D = stage.view.instances[1]
	check(is_zero_approx(back.position.y) and is_equal_approx(front.position.y,0.22),"共用桌面，物件高度独立")
	check(stage.view.to_board(front.position).distance_to(stage.view.to_board(back.position)) < 0.1,"重叠摆件共用屏幕投影")
	check(stage._hit(center)==0,"先插入但靠前的物件遮住后插入的物件")
	var before := front.transform
	stage.props.reverse()
	stage.update_item()
	check(stage._hit(center)==1 and stage.view.instances[1].transform.is_equal_approx(before),"交换数组顺序后遮挡和几何不变")
	stage.props[1].locked = true
	check(stage._hit(center)==-1,"不会穿过锁定的前景误拖后方物件")
	stage.props[1].hidden = true
	stage.update_item()
	check(stage._hit(center)==0,"隐藏后能命中下方物件")
	check(stage.view.is_processing() and is_instance_valid(stage.view._tray._inlay),"无发光面的灌木仍可随森林风场更新")
	stage.props[0].hidden = true
	stage.update_item()
	check(not stage.view.is_processing() and not is_instance_valid(stage.view._tray._inlay),"隐藏最后一件摆件后停止更新并撤去森林地表")
	var edge: Vector2 = stage.placement(Vector2(-9,261))
	check(edge == Vector2(-9,261) and Decor.valid_layout({"name":"探出", "props":[Decor.prop("20_shrub",edge)], "weight":100}),"木框落点可保存")
	check(stage.placement(Vector2(-90,400)) == Vector2(-14,266),"木框外仍有限定范围")
	lab._history(false)


func _test_woodland(lab: Control) -> void:
	var stage: Control = lab.stage
	var view: TextureRect = stage.view
	var tray: Control = stage.get_node("TableTray")
	var props: Array = stage.props.duplicate(true)
	var tree: MeshInstance3D = view.instances[0]
	check(view._woodland and is_instance_valid(tray._inlay) and not lab._weather.disabled and view.weather_mode == View.Weather.AUTO,
		"森林地图池使用微缩地表，默认预览自动天气")
	var shadow: MeshInstance3D = tray._casters[0]
	check(tree.get_child_count() == 0 and shadow.get_child_count() == 0 and shadow.mesh == tree.mesh,
		"盘根古树及投影只使用原模型")
	var wind := false
	for surface in tree.mesh.get_surface_count():
		if tree.mesh.surface_get_material(surface).resource_name != "Dry paint": continue
		var paint := tree.get_surface_override_material(surface) as ShaderMaterial
		wind = paint != null and paint == shadow.get_surface_override_material(surface) and paint.get_shader_parameter("grove_foliage") == true
	check(wind, "原树冠和托盘投影共用风动材质")
	var flowers: int = props.find_custom(func(item: Dictionary): return item.asset == "24_daisies")
	check(flowers >= 0 and tray._casters[flowers].get_surface_override_material(0) == view._herb_paint,
		"软茎与托盘投影同时弯曲")
	for asset: String in ["30_herb", "31_fern"]:
		var plant: MeshInstance3D = view.make_instance(asset)
		var paint := plant.get_surface_override_material(0) as ShaderMaterial
		check(paint == view._herb_paint and paint.get_shader_parameter("grove_herb") == true,
			asset + " 使用软茎风动，根部固定")
		plant.free()
	var relief: MeshInstance3D = tray._inlay.get_child(0)
	var uvs: PackedVector2Array = relief.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var roots := 0
	var tips := 0
	for uv in uvs:
		if uv.y >= -1.5: continue
		if is_zero_approx(uv.x): roots += 1
		if uv.x > 0.5: tips += 1
	check(roots > 62 and tips >= roots * 3, "溪边与草坪都有根部固定、叶尖可弯曲的草簇")
	for mode: int in [View.Weather.CLEAR, View.Weather.RAIN, View.Weather.SUNBREAK, View.Weather.AUTO]:
		lab._weather.select(mode)
		lab._weather.item_selected.emit(mode)
		check(view.weather_mode == mode, "在布景编辑器切换天气 " + lab._weather.get_item_text(mode))
		match mode:
			View.Weather.CLEAR: check(is_zero_approx(view._rain), "晴天无雨")
			View.Weather.RAIN: check(view._rain > 0.0, "细雨启用降水")
			View.Weather.SUNBREAK: check(view._sunbreak > 0.0, "日间雨后有光束")
		await process_frame
		if mode != View.Weather.AUTO: await _capture_lab("wood-weather-" + str(mode))
		if mode == View.Weather.SUNBREAK:
			stage.lighting.set_period(ShortMazeRunState.Period.NIGHT, false)
			check(is_zero_approx(view._sunbreak), "夜间不出现太阳光束")
			stage.lighting.set_period(stage.period, false)
	var saw_rain := false
	var saw_sun := false
	for tick in ceili(View.WEATHER_SECONDS):
		stage.lighting._process(1.0)
		view._process(1.0)
		if view._rain > 0.5: saw_rain = true
		if view._sunbreak > 0.5: saw_sun = true
	check(saw_rain and saw_sun, "自动天气一轮内包含细雨与雨后放晴")
	for mat: ShaderMaterial in [view._herb_paint, view._leaf_paint, tray._inlay.paint]:
		check(is_equal_approx(mat.get_shader_parameter("grove_time"), view._grove_time), "软茎、树冠与地表共用风场时间")
	check(stage.props == props and view.instances[0] == tree, "预览天气不重建模型或改写摆放数据")
	stage.hide()
	var frozen: float = view._grove_time
	stage.lighting._process(0.2)
	view._process(0.2)
	check(not view.is_processing() and view._grove_time == frozen, "隐藏面板暂停森林动画")
	stage.show()
	stage.lighting._process(0.2)
	view._process(0.2)
	check(view.is_processing() and view._grove_time > frozen, "重新显示时继续森林动画")


func _test_pages(lab: Control) -> void:
	var draw_group: Dictionary = lab._group().duplicate(true)
	var detail := Decor.DETAIL + FOREST
	lab._page.select(1)
	lab._page.item_selected.emit(1)
	check(lab.key==detail and lab.stage.detail_ui.visible and not lab.stage.draw_ui.visible,"左上切换详情保留所选关卡")
	check(not lab.stage.view.original.visible and Decor.pick(lab.groups,detail,"default").is_empty(),"详情不继承抽牌布景")
	check(not is_instance_valid(lab.stage.view._tray._inlay),"无详情布景时不遗留抽牌页地表")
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
	check(is_instance_valid(lab.stage.view._tray._inlay),"编辑森林关卡详情可看到地表")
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


func _check_library(lab: Control, category: String, expected: Dictionary) -> void:
	lab._category.select(lab.CATEGORIES.keys().find(category))
	lab._filter()
	await process_frame
	var visible_parts := {}
	for button: Button in lab._library.get_children():
		if not button.visible: continue
		var asset := String(button.name)
		var prefix := asset.get_slice("_", 0)
		if prefix.is_valid_int(): prefix = "woodland"
		visible_parts[prefix] = visible_parts.get(prefix, 0) + 1
		check(Rect2(Vector2.ZERO,lab._atlas.size).encloses(button.icon.region),"缩略图在图集内 " + asset)
		var prop: MeshInstance3D = lab.stage.view.make_instance(asset)
		# 月辉沿用整板坐标，矿车原点在轨面下方，其余独立模型以自身底面居中。
		if prefix != "mine": check(absf(prop.get_aabb().position.y)<0.002,"底部落地 " + asset)
		for idx in prop.mesh.get_surface_count():
			var mat := prop.mesh.surface_get_material(idx) as StandardMaterial3D
			check(mat.vertex_color_use_as_albedo, "顶点涂装 " + asset)
			if mat.resource_name == "Ground contact":
				check(prop.get_surface_override_material(idx) == lab.stage.view.original.get_surface_override_material(0), "月辉接触阴影 " + asset)
				continue
			if mat.emission_enabled:
				# 矿石 Crystal 也保留真实发光面；不能再按名字强制当作普通高光涂装。
				var glow := prop.get_surface_override_material(idx) as StandardMaterial3D
				check(glow != null and glow != mat and prop.has_node("GlowSparks"), "发光材质与粒子 " + asset)
				continue
			if mat.resource_name == "Clear glass":
				var shell_mat := prop.get_surface_override_material(idx) as ShaderMaterial
				check(shell_mat != null and shell_mat.shader == preload("res://shaders/event_decor_glass.gdshader"),"瓶壁透明材质 " + asset)
				continue
			var gloss := 1.0 if mat.resource_name in ["Crystal","Native gold","Polished","Merchant gold","Enamel glass","Cut jewel"] else (0.012 if mat.resource_name=="Stone" else 0.06)
			var paint := prop.get_surface_override_material(idx) as ShaderMaterial
			check(paint!=null and is_equal_approx(paint.get_shader_parameter("gloss_strength"),gloss),"材质高光 " + asset)
		prop.free()
	check(visible_parts == expected, category + " 分类分件数量 " + str(visible_parts))


func _drag_from_library(lab: Control, button: Button, point: Vector2) -> void:
	await process_frame
	var source := button.get_global_rect().get_center()
	var target: Vector2 = lab.stage.global_position + View.INNER.position + point
	await _motion(source)
	await _mouse(source,true)
	await _motion(source+Vector2(15,-24),true)
	await _motion(target,true)
	await _mouse(target,false)


func _test_decor_catalog(lab: Control) -> void:
	check(not lab.CATEGORIES.values().has("月辉矿脉"), "月辉矿脉保留模板，素材并入扭曲矿脉")
	check(lab._library.get_child_count() == Decor.ASSETS.size(), "所有分件各有一个素材按钮")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var image: Image = lab._atlas.get_texture().get_image()
		for button: Button in lab._library.get_children():
			var cell := image.get_region(button.icon.region)
			var used := cell.get_used_rect()
			check(used.has_area() and Rect2i(Vector2i.ZERO, cell.get_size()).grow(-1).encloses(used), "缩略图可见且不串格 " + String(button.name))
	await _check_library(lab, "woodland", {"woodland":47})
	await _check_library(lab, "bone_tribe", {"tribe":27})
	await _check_library(lab, "plants", {"plant":9})
	await _check_library(lab, "styx_tomb", {"tomb":36})
	await _check_library(lab, "twisted_vein", {"mine":18, "vein":34})
	# 在同一套草稿中混放新旧素材，跨组导出再读回。
	lab._new_layout()
	var sample := ["mine_bent_double_track","vein_curl_rail","34_spirit_cottage","tribe_hide_tent","plant_lantern_bloom","tomb_frost_wings"]
	for asset: String in sample:
		lab._category.select(lab.CATEGORIES.keys().find(Decor.asset_folder(asset)))
		lab._search.text = Decor.ASSETS[asset]
		lab._filter()
		var button: Button = lab._library.get_node(asset)
		check(button.visible, "在本组按名搜索 " + asset)
		if asset == "plant_lantern_bloom":
			await _drag_from_library(lab, button, Vector2(237,190))
			check(absf(lab.stage.props.back().x-237)<2, "切换分组再搜索，拖入金灯花的落点准确")
		else:
			button.pressed.emit()
			lab._place_brush(Vector2(144,130))
		check(lab.stage.props.back().asset == asset, "素材加入布景 " + asset)
	lab._search.clear()
	lab._filter()
	var path := tmp + "-combined.json"
	lab._transfer(path,true,0)
	lab._transfer(path,false,0)
	var loaded: Array = lab.stage.props.map(func(item): return item.asset)
	check(loaded == sample and Decor.validate(lab.groups).is_empty(), "跨组布景导入后逐件保留 ID")
	for step in sample.size() + 2: lab._history(false)


func _test_first_floor_pools() -> void:
	# 只读随项目发布的数据，避免本地编辑器配置掩盖上线时的漏配。
	var groups: Dictionary = Decor.read(Decor.FORMAL).get("groups", {})
	check(not groups.is_empty() and Decor.validate(groups).is_empty(), "随包布景和摆件参数合法")
	if groups.is_empty(): return
	for region: String in ["spirit_stained_forest", "twisted_vein"]:
		for day: int in Decor.days(region):
			for kind: String in ["event", "battle", "shop"]:
				for detail: bool in [false, true]:
					if detail and kind == "shop": continue
					var key := Decor.on_page(Decor.level(kind, region, day), detail)
					var scope := key if kind == "shop" else Decor.map_key(key)
					var active := {}
					var count := 5 if kind == "shop" else 4
					for layout: Dictionary in groups.get(scope, {}).get("layouts", []):
						if layout.weight <= 0: continue
						active[layout.name] = layout.weight
						check(layout.weight * count == 100 and not layout.props.is_empty(), "每套布景等概率 " + scope)
					check(active.size() == count, "独立可用布景数量 " + scope)
					if not detail:
						var original := "灵森通用1" if region == "spirit_stained_forest" else "月辉矿脉"
						check(active.has(original), "抽牌仍含该地图原景 " + key)
					var picked := Decor.pick(groups, key, "first-floor")
					check(picked.get("scope") == scope and active.has(picked.layout.name), "抽取正确页面和地图 " + key)
					check(picked == Decor.pick(groups, key, "first-floor"), "同一局同轮重开不重抽 " + key)
	var forest: Array = groups[MAP].layouts
	check(forest[0].name == "灵森通用1" and forest[0].props.size() == 22 and forest[0].weight == 25, "原手搭景保留且等概率")
	check(forest[1].weight == 0, "原零权重草稿不参与抽取")


func _check_formal_silhouettes(stage: Control) -> void:
	# 用实际模型顶点核对纸面和牌堆留白，避免用投影包围盒把弧形树冠逼回内框。
	var groups: Dictionary = Decor.read(Decor.FORMAL).groups
	var seen := {}
	for key: String in groups:
		for layout: Dictionary in groups[key].layouts:
			if layout.weight == 0 or layout.name == "灵森通用1" or seen.has(layout.name): continue
			seen[layout.name] = true
			var zones := [Rect2(46,14,111,20), Rect2(170,14,164,20), Rect2(650,6,252,29)]
			if key.begins_with(Decor.DETAIL):
				zones.append(Rect2(stage.Table.SELECTED_POSITION,EventCardView.CARD_SIZE))
				zones.append(Rect2(stage.Table.DETAIL_POSITION,stage.Table.DETAIL_SIZE))
			else:
				zones.append(stage.DECK.grow_individual(0,9,0,22))
			stage.show_layout(layout,false,key)
			check(is_instance_valid(stage.view._tray._inlay) == (ShortMazeRunState.FOREST in key.split("/")),
				layout.name+" 地表与正式布景所属地图一致")
			var bounds := Rect2(stage.DECK.get_center(),Vector2.ZERO)
			var blocked := ""
			for node: MeshInstance3D in stage.view.instances:
				var basis: Basis = stage.view.camera.basis.inverse() * node.basis
				var foot: Vector2 = stage.view.to_board(node.position)
				var box: Rect2 = stage._bounds(node)
				var nearby := []
				for zone: Rect2 in zones:
					if box.intersects(zone.grow(1)): nearby.append(zone.grow(1))
				for surface in node.mesh.get_surface_count():
					if node.mesh.surface_get_material(surface).resource_name == "Ground contact": continue
					var vertices: PackedVector3Array = node.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
					for vertex: Vector3 in vertices:
						var v := basis * vertex
						var pos := foot + Vector2(v.x,-v.y)*100.0
						bounds = bounds.expand(pos)
						for zone: Rect2 in nearby:
							if zone.has_point(pos): blocked = str(pos)
			check(blocked.is_empty(),layout.name+" 避开顶栏、牌面与选项 "+blocked)
			check(stage.view.get_rect().encloses(bounds) and bounds.position.y>=0, layout.name+" 超出木框的轮廓不被裁断")
			check(not View.INNER.encloses(bounds),layout.name+" 构图突破内框")
			await process_frame
	check(seen.size()==27,"复核23套既有重摆布景与4套新增地图布景")
	# 同一个落点，拱门下保留水面，树木下补石台。拖回岸上时清掉旧的石台。
	var crossing := Vector2(241,183) - View.INNER.position
	stage.show_layout({"props":[Decor.prop("06_gateway",crossing)]},false,MAP)
	var shoals: MeshInstance3D = stage.view._tray._inlay._shoals
	check(shoals.mesh == null,"拱门中心保留水道")
	stage.show_layout({"props":[Decor.prop("01_fir",crossing)]},false,MAP)
	check(shoals.mesh != null and shoals.mesh.get_surface_count() > 0,"水中树木脚下生成石台")
	stage.props[0].y = 44
	stage.update_item()
	check(shoals.mesh == null,"摆件移回陆地后撤去石台")


func _run() -> void:
	_test_first_floor_pools()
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
	# 偶数种子在第一层进入灵染之森，覆盖正式抽牌和详情的布景切换。
	maze.new_run(2)
	check(maze.choose_talent("sentry_guard") and maze.run.current_pack() == ShortMazeRunState.FOREST, "正常进入灵染之森")
	var chosen := maze.run.paths.find_custom(func(path: Dictionary) -> bool: return path.path_id == "so_close")
	check(chosen >= 0, "首轮包含固定事件")
	if chosen < 0: quit(1); return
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
	await _check_formal_silhouettes(lab.stage)
	lab.save_path = tmp + ".json"
	check(lab.key == Decor.current(maze.run,main.is_smith_tutorial()),"自动定位抽牌关卡")
	lab._navigate("global")
	lab.groups.clear()
	lab._show(0)
	lab._from_mine()
	check(lab.stage.props.size()==18 and lab.stage.view.instances.size()==18,"矿脉各分件独立")
	lab._navigate("map/twisted_vein")
	lab._from_vein()
	await _test_decor_catalog(lab)
	check(lab.stage.view.instances.size()==12 and Decor.validate(lab.groups).is_empty(),"扭曲矿脉模板可用")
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
		check((preview_light.torches[0].light_energy > 1.0) == (period == 3) and preview_light.sun.visible == (period != 3), "矿脉上午中午不点矿灯，下午微亮，夜间增强")
		check(lab.stage.props == initial_props and lab.stage.view.instances[0] == first_prop and live_light._target == actual_period, "时间预览不重抽、不修改对局")
		if DisplayServer.get_name() != "headless":
			for frame in 8: await RenderingServer.frame_post_draw
			var preview: Image = lab.stage.view.viewport.get_texture().get_image()
			check(preview.get_used_rect().size.x > 800, "切换时段后摆件仍然可见")
		await _capture_lab("period-" + str(period))
	lab._navigate("shop/twisted_vein/3")
	lab._from_market()
	await _check_library(lab,"market",{"market":43})
	check(lab.stage.view.instances.size()==16 and Decor.validate(lab.groups).is_empty(),"商店模板可用")
	await _capture_lab("market")
	lab._transfer(tmp+"-market.json",true,0)
	# JSON 数字读回后统一为浮点，用相同的解析方式比较导入前后的摆件。
	var expected: Array = JSON.parse_string(JSON.stringify(lab._layout().props))
	lab._transfer(tmp+"-market.json",false,0)
	check(lab._group().layouts.size()==2 and lab._layout().props == expected,"商店模板导出后可重新导入全部摆件")
	lab._history(false)
	lab._category.select(0)
	lab._filter()
	lab._navigate(FOREST)
	check(not lab._weather.disabled and not is_instance_valid(lab.stage.view._tray._inlay), "森林关卡回退全局矿脉时不铺草地，独立天气预览仍可用")
	lab._navigate(MAP)
	lab._from_forest()
	lab._rename("森林通用")
	await _test_woodland(lab)
	lab._navigate("shop/spirit_stained_forest/3")
	check(is_instance_valid(lab.stage.view._tray._inlay), "商店抽牌继承灵森地图池地表")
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
	await _drag_from_library(lab, lab._library.get_child(0), Vector2(290,186))
	check(lab.stage.props.size()==13 and lab.stage.props.back().asset=="01_fir" and absf(lab.stage.props.back().x-290)<2,"从素材库拖入冷杉")
	await _test_depth(lab)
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
	check(view.weather_mode == View.Weather.AUTO and is_instance_valid(tray._inlay), "正式抽牌使用森林地表，编辑器天气不带入局内")
	main.set_world_view(main.WorldView.COLLECTION, false)
	main._park_tabletop_panels()
	await create_timer(main.TABLETOP_PARK_SECONDS + 0.05).timeout
	check(main._tabletop_panels_parked, "森林布景随事件板收起")
	var parked_time: float = view._grove_time
	var parked_glow: float = view._light_time
	await create_timer(0.16).timeout
	check(view._grove_time > parked_time and view._light_time == parked_glow, "收板暂停摆件刷新，整张地图的天气独立继续")
	main.set_world_view(main.WorldView.BATTLEFIELDS, false)
	await process_frame
	check(view.is_visible_in_tree() and is_instance_valid(tray._inlay) and tray._casters.size() == view.instances.size(),
		"收放换父节点后地表和摆件投影仍在")
	check(maze.run.rng.state == seed_before,"天气、收板和还原不消耗对局随机数")
	await _capture_lab("live")
	if DisplayServer.get_name() != "headless":
		live_light.set_period(ShortMazeRunState.Period.NIGHT, false)
		for frame in 4: await RenderingServer.frame_post_draw
		var night_image: Image = view.viewport.get_texture().get_image()
		check(night_image.get_used_rect().size.x > 800, "夜间正式森林摆件保持可见")
		await _capture_lab("forest-night")
		live_light.set_period(actual_period, false)
	live[live_key] = {"layouts":[], "map":0, "global":100}
	live.global = saved.groups["map/twisted_vein"]
	maze._event_table.refresh_decor()
	await process_frame
	check(not view._woodland and not is_instance_valid(tray._inlay), "森林关卡抽到全局矿脉后移除森林地表")
	check(view.instances.size()==12 and view.instances[0].mesh == view.asset_mesh("vein_adit"),"正式抽牌桌显示扭曲矿脉")
	await _capture_lab("vein-live")
	live.global = saved.groups["shop/twisted_vein/3"]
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
	live.erase(live_key)
	maze._event_table.refresh_decor()
	check(is_instance_valid(tray._inlay), "正式抽牌恢复灵森地图池地表")
	var before_flip: float = view._grove_time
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
	check(incoming != null and is_instance_valid(incoming._tray._inlay) and incoming._grove_time >= before_flip, "入场详情带有地表并延续抽牌天气")
	await create_timer(1.3).timeout
	var board: Control = maze._event_table._board
	var detail: Control = board.get_node_or_null("EventMine")
	check(Decor.current(maze.run,main.is_smith_tutorial())==detail_key and detail!=null and detail.instances.size()==9,"正式详情落位保持同套布景")
	check(detail != null and detail.z_index>0 and detail.mouse_filter==Control.MOUSE_FILTER_IGNORE,"正式详情摆件在纸面上方，且不拦截点击")
	var detail_tray: Control = board.get_node("TableTray")
	check(detail != null and is_instance_valid(detail_tray._inlay) and detail._grove_time > before_flip, "正式详情落位后地表仍在且天气继续推进")
	while not maze._event_table.gamepad_options_ready(): await process_frame
	await _capture_lab("detail-live")
	Decor._cache = {}
	maze._event_table.refresh_decor()
	check(not board.has_node("EventMine"),"清空配置后详情即时还原为空白")
	await process_frame
	check(not is_instance_valid(detail_tray._inlay), "单独移除布景视图后托盘不残留地表")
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
