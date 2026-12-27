extends SceneTree

## 03 编辑器输入与预览专项：仅写独立临时文件，不启动对局或读取本机布景。
const Data = preload("res://scripts/data/event_decor.gd")
const Editor = preload("res://scenes/tools/EventDecorEditor.tscn")
const Stage = preload("res://scripts/tools/event_decor_stage.gd")
var lab: Control
var failures := 0
var assertions := 0
var output := "res://docs/previews/editor_03_20261226"
var temp := "/private/tmp/event-decor-03-%d.json" % OS.get_process_id()
var demo := false
var _pointer: Control
var _pointer_at := Vector2.ZERO
var _pointer_down := false


func _initialize() -> void:
	call_deferred("_run")


func check(value: bool, label: String) -> void:
	assertions += 1
	if not value:
		failures += 1
		push_error("03 FAIL · " + label)
	else: print("03 PASS · ",label)


func pause(seconds := 0.4) -> void:
	await create_timer(seconds if demo else 0.025).timeout


func capture(label: String) -> void:
	if not demo or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output + "/" + label + ".png")


func mouse(point: Vector2, down: bool, shift := false, alt := false, button := MOUSE_BUTTON_LEFT) -> void:
	_pointer_at = point
	_pointer_down = down
	if is_instance_valid(_pointer): _pointer.queue_redraw()
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = button
	event.button_mask = (MOUSE_BUTTON_MASK_LEFT if button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT) if down else 0
	event.pressed = down
	event.shift_pressed = shift
	event.alt_pressed = alt
	root.push_input(event,true)
	await process_frame


func motion(point: Vector2, held := false) -> void:
	_pointer_at = point
	if is_instance_valid(_pointer): _pointer.queue_redraw()
	var event := InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(event,true)
	await process_frame


func click(point: Vector2, shift := false, alt := false) -> void:
	await motion(point)
	await mouse(point,true,shift,alt)
	await mouse(point,false,shift,alt)


func keypress(code: Key, command := false, shift := false) -> void:
	for down: bool in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		event.ctrl_pressed = command
		event.shift_pressed = shift
		root.push_input(event,true)
		await process_frame


func drag(from: Vector2, to: Vector2, shift := false) -> void:
	await motion(from)
	await mouse(from,true,shift)
	for i in (15 if demo else 3):
		await motion(from.lerp(to,float(i+1)/(15 if demo else 3)),true)
	await mouse(to,false,shift)
	await pause(0.3)


func at(point: Vector2) -> Vector2:
	return lab.stage.global_position + Stage.View.INNER.position + point


func _run() -> void:
	create_timer(150).timeout.connect(func(): push_error("03 测试超时"); quit(1))
	demo = "--demo" in OS.get_cmdline_user_args()
	root.size = Vector2i(1280,720)
	root.content_scale_size = Vector2i(1280,720)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.gui_embed_subwindows = true
	root.title = "迷宫牌 · 布景编辑器 03 验证"
	if demo: DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	Data._cache = {}
	Data._loaded = true
	lab = Editor.instantiate()
	lab.save_path = temp
	root.add_child(lab)
	if demo:
		_pointer = Control.new()
		_pointer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pointer.z_index = 100
		root.add_child(_pointer)
		_pointer.draw.connect(func():
			if _pointer_down: _pointer.draw_circle(_pointer_at,11,Color(1.0,0.8,0.4,0.5))
			_pointer.draw_line(_pointer_at,_pointer_at+Vector2(4,15),Color.WHITE,2.0)
			_pointer.draw_line(_pointer_at,_pointer_at+Vector2(12,10),Color.WHITE,2.0)
			_pointer.draw_line(_pointer_at+Vector2(4,15),_pointer_at+Vector2(12,10),Color.WHITE,2.0))
	await pause(0.8)
	lab.groups.clear()
	lab._navigate("map/spirit_stained_forest")
	lab._new_layout()
	lab._rename("连续布置演示")
	var stage: Control = lab.stage
	lab._category.select(lab.CATEGORIES.keys().find("woodland"))
	lab._filter()
	var asset_button: Button = lab._library.get_node("20_shrub")
	# 滚动到目标素材，真正点击素材库进入布置，不在固定位置偷偷添加。
	var library_scroll := lab._library.get_parent() as ScrollContainer
	library_scroll.scroll_horizontal = int(asset_button.position.x)
	await process_frame
	await click(asset_button.get_global_rect().get_center())
	check(not stage.brush.is_empty() and stage.props.is_empty(),"点击调色板进入布置，尚未新增物件")
	for point: Vector2 in [Vector2(130,145),Vector2(235,145),Vector2(340,145)]:
		await motion(at(point))
		await pause(0.3)
		await click(at(point))
		await pause(0.4)
	check(stage.props.size() == 3 and not stage.brush.is_empty(),"画布连续点击三次，保留当前笔刷")
	check(stage.view._woodland and is_instance_valid(stage.view._tray._inlay),"空白森林布局首件放置后立即建立地表与风动")
	await capture("01-place")
	await motion(Vector2(1000,90))
	check(not stage._brush_node.visible,"指针离开画布后隐藏笔刷幽灵")
	await keypress(KEY_ESCAPE)
	check(stage.brush.is_empty() and stage.selection.is_empty(),"Esc 取消布置且不退出编辑器")
	stage.hide()
	stage.show()
	await process_frame
	check(not stage.lighting.get_node("EdgeEmbers").visible,"编辑器重新显示后仍不叠加全屏火星")
	var history_size: int = lab._before.size()
	await drag(at(Vector2(80,55)),at(Vector2(390,180)))
	check(stage.selection.size() == 3,"空白拖框精确选中三件")
	check(lab._before.size() == history_size,"框选不进入数据历史")
	var original: Array = stage.props.duplicate(true)
	var box: Rect2 = stage._bounds(stage.view.instances[0])
	var hit: Vector2 = stage.global_position + box.get_center()
	check(stage._hit(box.get_center()) == 0,"模型几何命中前景")
	await drag(hit,hit+Vector2(24,16))
	check(stage.selection.size() == 3 and stage.props[0].x == original[0].x+24 and stage.props[2].y == original[2].y+16,"拖选中物件整体移动")
	check(lab._before.size() == history_size+1,"一次整体拖动只记一次撤销")
	await keypress(KEY_Z,true)
	await pause(0.35)
	check(stage.props == original and stage.selection.size() == 3,"撤销整体移动并恢复多选")
	await keypress(KEY_Z,true,true)
	check(stage.props[0].x == original[0].x+24,"重做整体移动")
	await pause(0.5)
	# Shift 增减和锁定、隐藏只选可编辑物件。
	await click(stage.global_position+stage._bounds(stage.view.instances[1]).get_center(),true)
	check(stage.selection.size() == 2 and not stage.selection.has(1),"Shift 点选从已有多选中移除")
	await click(stage.global_position+stage._bounds(stage.view.instances[1]).get_center(),true)
	check(stage.selection.size() == 3,"Shift 点选重新加入")
	var before_scale: float = stage.props[0].scale
	lab._adjust(before_scale+5,"scale")
	check(stage.props[0].scale == before_scale+5 and stage.props[2].scale == before_scale+5,"多选缩放按差量同步")
	lab._adjust(15,"yaw")
	check(stage.props.all(func(item): return item.yaw == 15),"多选角度同步")
	await keypress(KEY_RIGHT,false,true)
	await capture("02-multi")
	await pause(0.65)
	var pair_gap: float = stage.props[2].x-stage.props[0].x
	stage.snap = true
	stage.translate_selection(Vector2(4000,20))
	check(stage.props[2].x == Data.LIMITS.x[1] and is_equal_approx(stage.props[2].x-stage.props[0].x,pair_gap),"整组吸附触边保留相对间距")
	var exact_x: float = stage.props[stage.index].x - 11.0
	stage.adjust_selection("x",exact_x)
	check(stage.props[stage.index].x == exact_x,"吸附开启时数值输入仍保留精确坐标")
	stage.snap = false
	# 该直接调用仅验证舞台限界，不进入编辑历史，恢复原移动结果继续操作。
	stage.props.assign(original.duplicate(true))
	stage.update_item()
	lab._sync_item()
	await keypress(KEY_D,true)
	await pause(0.35)
	check(stage.props.size() == 6 and stage.selection.size() == 3,"批量复制一次生成三件")
	await keypress(KEY_Z,true)
	await pause(0.35)
	check(stage.props.size() == 3 and stage.selection.size() == 3,"批量复制可整批撤销")
	lab._copy_items()
	lab._paste_items()
	await pause(0.35)
	check(stage.props.size() == 6 and stage.selection.size() == 3,"剪贴板整批粘贴")
	await keypress(KEY_DELETE)
	await pause(0.35)
	check(stage.props.size() == 3,"Delete 删除整组选中物件")
	await keypress(KEY_Z,true)
	await pause(0.35)
	check(stage.props.size() == 6 and stage.selection.size() == 3,"撤销删除恢复物件与选择")
	lab._history(false)
	stage.select(0)
	lab._toggle_item("locked")
	stage.props[1].hidden = true
	stage.update_item()
	lab._select_all()
	check(stage.selection == [2],"全选排除锁定和隐藏物件")
	lab._select_item(0)
	lab._toggle_item("locked")
	stage.props[1].hidden = false
	stage.update_item()
	# 文本拥有焦点时不拦截按键。
	lab._title.grab_focus()
	var focus_before: Array = stage.props.duplicate(true)
	await keypress(KEY_A,true)
	await keypress(KEY_DELETE)
	check(stage.props == focus_before,"文本焦点下全选和删除不操作画布")
	lab._title.release_focus()
	lab._rename("连续布置演示")
	await pause(0.4)
	# 实际素材拖放一次，不能在释放后又进入重复点击添加。
	library_scroll.scroll_horizontal = 0
	await process_frame
	var fir := lab._library.get_child(0) as Button
	var count: int = stage.props.size()
	await drag(fir.get_global_rect().get_center(),at(Vector2(120,105)))
	check(stage.props.size() == count+1,"从素材库真实拖放仅添加一次")
	check(stage.brush.is_empty(),"单次拖放结束后返回选择")
	await capture("03-drag")
	# 四图各自的天气、时段与全桌镜头，保持布局和历史不变。
	var before: Dictionary = lab.groups.duplicate(true)
	var history_before: int = lab._before.size()
	var first_instance: Object = stage.view.instances[0]
	for map_id: String in Data.PREVIEW_MAPS:
		var map_index: int = Data.PREVIEW_MAPS.keys().find(map_id)
		lab._preview_map.select(map_index)
		lab._change_preview_map(map_index)
		check(stage.lighting.map_id == map_id and stage.lighting.table.has_node("Oak"),"真实全桌切图 " + map_id)
		check(is_instance_valid(stage.lighting._map_node),"已挂入当前地图环境 " + map_id)
		for weather_index in Data.PREVIEW_WEATHER[map_id].size():
			lab._weather.select(weather_index)
			lab._change_weather(weather_index)
			check(stage.lighting.weather_preview_index == weather_index,"天气独立索引 " + map_id + str(weather_index))
		for period in 4:
			stage.set_period(period)
			stage.lighting._process(2.1)
			check(stage.lighting._target == period,"四时段 " + map_id + str(period))
		stage.set_period(1)
		stage.lighting._process(2.1)
		lab._time_button.text = "时间 · 中午"
		lab._change_weather(2)
		await pause(0.5)
		await capture("map-" + map_id)
		lab._show_world()
		await pause(0.7)
		await capture("world-" + map_id)
		lab._world_popup.hide()
		await pause(0.2)
	check(lab.groups == before and lab._before.size() == history_before and stage.view.instances[0] == first_instance,"切图天气时段不重抽、不改布局或历史")
	check(not Data._valid_key("event/bone_tribe/1") and Data._valid_key("map/bone_tribe"),"嚼骨部落仅增加地图池，未新增游戏关卡")
	lab._navigate("map/bone_tribe")
	lab._new_layout()
	lab._add_prop("tribe_hide_tent",Vector2(120,140))
	check(Data.validate(lab.groups).is_empty(),"嚼骨部落地图池可编辑保存")
	lab._navigate("map/spirit_stained_forest")
	lab._title.grab_focus()
	await keypress(KEY_S,true)
	check(FileAccess.file_exists(temp),"名称框有焦点时 Ctrl S 仍可保存")
	var saved: Dictionary = Data.read(temp)
	check(saved.get("groups") == JSON.parse_string(JSON.stringify(lab.groups)) and Data.validate(saved.groups).is_empty(),"保存到临时路径并完整重读")
	check(not JSON.stringify(saved).contains("weather_preview") and not JSON.stringify(saved).contains("selection"),"预览状态与选择不写入布局文件")
	await capture("04-save")
	lab._select_item(0)
	var saved_x: float = stage.props[0].x
	lab._adjust(saved_x+32,"x")
	await pause(0.5)
	lab._transfer(temp,false,2)
	await pause(0.5)
	var confirmation: ConfirmationDialog = lab.find_children("*","ConfirmationDialog",false,false).back()
	await click(Vector2(confirmation.position)+confirmation.get_ok_button().get_global_rect().get_center())
	await pause(0.6)
	check(stage.props[0].x == saved_x and lab.groups == saved.groups,"通过导入全部配置重载已保存布局")
	await capture("05-reload")
	# 重叠物件用 Alt 真实轮换网格，普通点击仍被锁定前景挡住。
	var previous_groups: Dictionary = lab.groups.duplicate(true)
	var back := Data.prop("20_shrub",Vector2(150,140),70)
	var front := back.duplicate(true)
	front.height = 20
	front.y += front.height * stage.view.camera.basis.y.y
	lab._add_layout("重叠选择",[front,back],lab.key)
	var overlap := Vector2(150,120)+Stage.View.INNER.position
	await click(stage.global_position+overlap)
	check(stage.index == 0,"普通点击选择最近表面")
	await click(stage.global_position+overlap,false,true)
	check(stage.index == 1,"Alt 点击轮换到背后网格")
	await click(stage.global_position+overlap,false,true)
	check(stage.index == 0,"Alt 再次点击回到前景")
	stage.props[0].locked = true
	check(stage._hit(overlap) == -1 and stage._hit(overlap,true) == 1,"锁定前景阻挡普通点击，Alt 可主动穿选")
	lab.groups = previous_groups
	lab._show(0)
	# 整批容量检查不允许部分复制。
	var original_props: Array = stage.props.duplicate(true)
	while stage.props.size() < Data.MAX_PROPS: stage.props.append(Data.prop("20_shrub",Vector2(20,20),20))
	stage.set_selection([0,1])
	var capacity_before: int = stage.props.size()
	lab._duplicate_item()
	check(stage.props.size() == capacity_before,"容量不足时整批拒绝，不部分复制")
	stage.props.assign(original_props)
	lab._show(0)
	lab._choose_asset("20_shrub")
	lab._show(0)
	check(stage.brush.is_empty() and lab._select_tool.button_pressed and not lab._place_tool.button_pressed,"重建布局后模式按钮与真实画布保持一致")
	lab.queue_free()
	await process_frame
	DirAccess.remove_absolute(temp)
	print("03 编辑器工作流：%d 断言，%d 失败" % [assertions,failures])
	quit(0 if failures == 0 else 1)
