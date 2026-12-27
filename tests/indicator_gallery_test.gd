extends SceneTree

## 检查全部正式模型和组合脚本。图形模式下可加 -- --capture=/绝对路径 导出预览。
const Scene = preload("res://scenes/tools/IndicatorGallery.tscn")
const Gallery = preload("res://scripts/tools/indicator_gallery.gd")
const Layout = preload("res://scripts/data/resource_hex_layout.gd")
const SpellTray = preload("res://scripts/ui/spell_preparation_tray.gd")
const Spell := preload("res://scripts/ui/spell_preparation_icon_style.gd")
const Equipment := preload("res://scripts/ui/equipment_indicator_style.gd")
const TYPES := [
	CardData.EquipmentType.MELEE_WEAPON, CardData.EquipmentType.RANGED_WEAPON, CardData.EquipmentType.ACCESSORY,
	CardData.EquipmentType.ARMOR, CardData.EquipmentType.CONSUMABLE, CardData.EquipmentType.FOCUS,
]
const COUNT := 33
const EXPECTED := {
	"spell": "book crystal circle seal flame instant conditional prepared",
	"equipment": "sword bow ring armor potion orb",
	"resource": "crystal gold plant chest bones ham wood stone mushroom",
	"other": "sentry sentry_2 sentry_3 sentry_4 sun moon star cleanup mercenary supplies",
}
var _gallery: Gallery
var _canvas := SubViewport.new()
var _output := ""
var _closed := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			_output = arg.trim_prefix("--capture=")
			_check(_output.is_absolute_path() and DirAccess.make_dir_recursive_absolute(_output) == OK, "可写的截图目录")
	_canvas.size = Vector2i(1280, 720)
	_canvas.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_canvas)
	_check_catalog()
	if _failures:
		quit(1)
		return
	_gallery = Scene.instantiate()
	_gallery._rng.seed = 20261220
	_gallery.close_requested.connect(func(): _closed += 1)
	_canvas.add_child(_gallery)
	await process_frame
	_check(_gallery.size == Vector2(1280, 720), "挂入逻辑画布后铺满显示区")
	await _capture("single")
	await _test_browse()
	await _test_camera()
	await _test_compare()
	await _test_equipment()
	await _test_sentries()
	await _test_other_icons()
	await _test_resources()
	await _test_resolution()
	await _click(_gallery.get_node("CloseGallery"))
	_key(KEY_ESCAPE)
	_check(_closed == 2 and is_instance_valid(_gallery), "返回按钮与 Esc 各发出一次关闭信号，由宿主回收")
	_canvas.queue_free()
	await process_frame
	print("指示物展厅 · %d 款正式模型 · 失败 %d 项" % [COUNT, _failures])
	quit(1 if _failures else 0)


func _check_catalog() -> void:
	var keys := []
	for group: Dictionary in Gallery.CATALOG.values():
		keys.append_array(group.keys())
	_check(keys.size() == COUNT, "模型数")
	var headers := Gallery.CATALOG["法术栏"].keys()
	_check(headers == ["spell/instant", "spell/conditional", "spell/prepared"], "法术栏按即时、条件、准备排列")
	for i in SpellTray.HEADERS.size():
		var icon := SpellTray.HEADERS[i]
		var expected := Gallery.ROOT + "spell/header_" + String(headers[i]).get_file() + ".png"
		_check(icon.resource_path == expected and icon.get_size() == Vector2(168, 172), "法术栏四倍源图和映射 " + expected)
	_check(SpellTray.HEADER_SIZE.is_equal_approx(Vector2(46, 46 * 43.0 / 42.0)), "法术栏方座按原比例贴合 46 像素槽口")
	for folder: String in EXPECTED:
		for kind: String in EXPECTED[folder].split(" "):
			var key := folder + "/" + kind
			_check(key in keys, "收录 " + key)
			var path := Gallery.ROOT + key + ".glb"
			if not ResourceLoader.exists(path):
				_check(false, "未导入 " + path)
			elif folder == "resource":
				var model: Node = load(path).instantiate()
				_check(model.has_node("Base") and model.has_node("Motif"), key + " 含独立底座、主体")
				model.free()


func _test_browse() -> void:
	var visited := {}
	for i in COUNT:
		visited[_gallery._key] = true
		var pivot := _gallery._pivots[0]
		_check(not pivot.find_children("*", "MeshInstance3D", true, false).is_empty(), "模型含网格 " + _gallery._key)
		_check(_gallery._captions.get_child_count() == 0, "模型成功载入 " + _gallery._key)
		_check(_gallery._resources.visible == (_gallery._section == "资源"), "仅资源显示拼图操作")
		_check(_gallery._compare.visible == (_gallery._section in ["法术", "法术栏", "装备", "哨位", "日月星"]), "五类可并排")
		_check(_gallery._equipment.visible == (_gallery._section == "装备"), "仅装备显示材质和阵营")
		var lighting: Material = null if _gallery._resources.visible else Gallery.LIGHTING
		_check(_gallery._view.material == lighting and _gallery._table.msaa_3d == Viewport.MSAA_4X, "三维模型保留轮廓抗锯齿和暗部网点")
		_check(not _gallery._triggers.visible, "旋转模型时隐藏法术角标选择")
		await _click(_gallery.get_node("NextModel"))
	_check(visited.size() == COUNT and _gallery._key == "spell/book", "通过下一件循环逐个浏览全部模型")
	await _click(_gallery.get_node("PreviousModel"))
	_check(_gallery._key == "other/supplies", "上一件反向跨分类")
	await _click(_gallery._tabs["法术"])
	await _click(_gallery._tabs["法术"])
	_check(_gallery._tabs["法术"].button_pressed, "重复选择当前分类时保留高亮")
	await _click(_gallery._rows["spell/crystal"])
	_check(_gallery._key == "spell/crystal", "缩略图可直接选中")
	_key(KEY_LEFT)
	_check(_gallery._key == "spell/book", "按钮获得焦点后左方向键浏览")
	_key(KEY_RIGHT)
	_check(_gallery._key == "spell/crystal", "按钮获得焦点后右方向键浏览")


func _drag_model() -> void:
	var center := Gallery.STAGE.get_center()
	_mouse(center, MOUSE_BUTTON_LEFT, true)
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(70, 52)
	motion.position = center + motion.relative
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	_canvas.push_input(motion, true)
	_mouse(motion.position, MOUSE_BUTTON_LEFT, false)


func _test_camera() -> void:
	var center := Gallery.STAGE.get_center()
	var initial := _gallery._rotation
	var zoom := _gallery._zoom
	_drag_model()
	_check(not initial.is_equal_approx(_gallery._rotation) and is_equal_approx(_gallery._rotation.determinant(), 1.0), "双轴旋转保持正交")
	_mouse(center, MOUSE_BUTTON_WHEEL_UP, true)
	_mouse(center, MOUSE_BUTTON_WHEEL_UP, false)
	_check(_gallery._zoom > zoom, "滚轮放大")
	_mouse(center, MOUSE_BUTTON_WHEEL_DOWN, true)
	_mouse(center, MOUSE_BUTTON_WHEEL_DOWN, false)
	_check(is_equal_approx(_gallery._zoom, zoom), "滚轮缩小")
	await _click(_gallery.get_node("FrontView"))
	_check(_gallery._rotation.is_equal_approx(_gallery._camera.basis), "正面沿 +Z 观察")
	await _click(_gallery.get_node("TopView"))
	_check(_gallery._rotation.y.is_equal_approx(_gallery._camera.basis.z), "俯视沿 +Y 观察")
	await _click(_gallery.get_node("ResetView"))
	_check(_gallery._rotation.is_equal_approx(initial) and is_equal_approx(_gallery._zoom, zoom), "重置视角和倍率")


func _check_board_icon(index: int, key: String, tex: Texture2D, size: Vector2) -> void:
	var icon := _gallery._icons.get_child(index) as TextureRect
	var row := _gallery._rows[key].get_node("BoardIcon") as TextureRect
	_check(_gallery._icons.visible and _gallery._view.material == null and not _gallery._pivots[index].visible, "每次只显示一种实物 " + key)
	for view: TextureRect in [row, icon]:
		var source_size := Vector2(168, 172) if tex in SpellTray.HEADERS else size * 4.0
		_check(view.size.is_equal_approx(size) and view.texture == tex and tex.get_size() == source_size, "目录与实战共用高清图及显示尺寸 " + key)
		_check(view.material == Gallery.LIGHTING and view.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, "平滑采样和背光网点 " + key)
		_check(view.mouse_filter == Control.MOUSE_FILTER_IGNORE and view.expand_mode == TextureRect.EXPAND_IGNORE_SIZE, "缩略图不抢输入或撑大控件 " + key)
		var offset := Spell.SHADOW_OFFSET if key.begins_with("spell/") else Equipment.SHADOW_OFFSET
		_check(view.get_child_count() == 1, "只叠一层投影 " + key)
		var shade := view.get_node("SpellShadow" if key.begins_with("spell/") else "IndicatorShadow") as TextureRect
		_check(shade.texture == tex and shade.size == size and shade.position == offset, "投影同步及偏移 " + key)
		_check(shade.material == preload("res://shaders/pixel_shadow.tres") and shade.show_behind_parent and shade.z_index == 0, "投影保留独立网点及预览层级 " + key)
		_check(shade.texture_filter in [CanvasItem.TEXTURE_FILTER_PARENT_NODE, view.texture_filter], "投影跟随主体采样 " + key)


func _test_compare() -> void:
	await _click(_gallery._compare)
	_check(_gallery._pivots.size() == 5 and _gallery._captions.get_child_count() == 5, "五款法术和对应名称同时呈现")
	var camera := _gallery._camera
	for i in _gallery._pivots.size():
		var pivot := _gallery._pivots[i]
		var pixel := camera.unproject_position(pivot.position)
		_check(is_equal_approx(pixel.x, 90.0 + 180.0 * i) and pivot.basis.is_equal_approx(_gallery._rotation), "等距同向 %d" % i)
	await _capture("compare")
	await _click(_gallery._native)
	var width := camera.unproject_position(Vector3.RIGHT) - camera.unproject_position(Vector3.ZERO)
	_check(width.is_equal_approx(Vector2(100, 0)) and _gallery._rotation.is_equal_approx(Basis.IDENTITY), "桌面视角下每米精确显示100逻辑像素")
	_check(_gallery._triggers.visible and not _gallery._rim.visible, "法术棋盘贴图可选择角标")
	var poses := _gallery._pivots.duplicate()
	for column in 3:
		await _click(_gallery._triggers.get_child(column))
		_check(_gallery._pivots == poses and _gallery._native.button_pressed and _gallery._column == column, "切换角标不重建模型或改变倍率")
		for i in Spell.TOKEN_ROWS.size():
			var stem: String = Spell.TOKEN_ROWS[i]
			_check_board_icon(i, "spell/" + stem, Spell.get_preview_texture(stem, column), Vector2(42, 42))
		await _capture("spell-column-%d" % column)
	await _capture("game-size")
	await _click(_gallery._compare)
	_check(_gallery._key == "spell/crystal" and _gallery._pivots.size() == 1 and _gallery._native.button_pressed, "退出并排时保留选中项与游戏尺寸")
	await _click(_gallery._native)
	await _click(_gallery._tabs["法术栏"])
	await _click(_gallery._compare)
	_check(_gallery._pivots.size() == 3 and _gallery._captions.get_child_count() == 3, "三种栏头和对应名称同时呈现")
	await _capture("headers")
	await _click(_gallery._native)
	_check(not _gallery._triggers.visible, "三件立标不显示令牌角标选择")
	for i in SpellTray.HEADERS.size():
		_check_board_icon(i, _gallery._rows.keys()[i], SpellTray.HEADERS[i], SpellTray.HEADER_SIZE)
	await _capture("headers-native")
	_drag_model()
	_check(not _gallery._icons.visible and _gallery._pivots[0].visible and _gallery._view.material == Gallery.LIGHTING, "立标从原图切回三维")
	await _click(_gallery.get_node("ResetView"))


func _test_equipment() -> void:
	await _click(_gallery._tabs["装备"])
	var controls := _gallery._equipment
	_check(Gallery.CATALOG["装备"].values() == ["剑", "弓箭", "戒指", "胸甲", "药剂", "四芒星"], "六种浮雕与装备类型同序")
	_check(_gallery.get_node("FrontView").text == "侧面", "圆币正视按钮标明侧面")
	_check(Equipment.MATERIAL_NAMES == ["石", "铜", "银", "金", "钻"], "五档材质顺序")
	_check(_gallery._rarity == CardData.Rarity.IV and _gallery._faction == CardFaction.Id.RADIANT_ALLIANCE, "金质蓝底默认外观")
	_check(_gallery._rotation.is_equal_approx(_gallery._camera.basis * Basis(Vector3.RIGHT, deg_to_rad(65.0))), "装备在正向俯角下展示")
	_check(not _gallery._sun.shadow_enabled and _gallery._lights.basis.is_equal_approx(_gallery._rotation), "放大装备复用正向检视光")
	var occupied := [_gallery._compare.get_global_rect()]
	for button: Button in controls.find_children("*", "Button", false, false):
		var rect := button.get_global_rect()
		for other: Rect2 in occupied:
			_check(not rect.intersects(other), "装备操作按钮不重叠 " + button.text)
		occupied.append(rect)
	await _capture("equipment-single")
	var single := _gallery._pivots[0]
	_mouse(Gallery.STAGE.get_center(), MOUSE_BUTTON_WHEEL_UP, true)
	_mouse(Gallery.STAGE.get_center(), MOUSE_BUTTON_WHEEL_UP, false)
	var zoom := _gallery._zoom
	await _click(controls.get_node("Rarity1"))
	await _click(controls.get_node("Faction2"))
	_check(_gallery._pivots[0] == single and _gallery._zoom == zoom, "单件换装保留模型和倍率")
	_check(_gallery._rarity == CardData.Rarity.II and _gallery._faction == CardFaction.Id.HANSA_FEDERATION, "铜质红底")
	await _click(_gallery.get_node("ResetView"))
	await _capture("equipment-copper")
	await _click(_gallery._compare)
	_check(_gallery._pivots.size() == 6 and _gallery._captions.get_child_count() == 6, "六类装备并排有对应名称")
	await _click(_gallery.get_node("FrontView"))
	await _capture("equipment-side")
	await _click(_gallery.get_node("TopView"))
	await _capture("equipment-top")
	await _click(_gallery.get_node("ResetView"))
	var poses := _gallery._pivots.duplicate()
	var models := {}
	var icons := {}
	for rarity in 5:
		await _click(controls.get_node("Rarity%d" % rarity))
		for faction in 6:
			await _click(controls.get_node("Faction%d" % faction))
			_check(_gallery._rarity == rarity and _gallery._faction == faction and _gallery._pivots == poses, "并排切换不重建模型")
			await _capture("equipment-%d-%d" % [rarity, faction])
			var stage := _gallery._table.get_texture().get_image() if DisplayServer.get_name() != "headless" else null
			for i in TYPES.size():
				var card := CardData.new()
				card.card_type = CardData.CardType.EQUIPMENT
				card.equipment_type = TYPES[i]
				card.rarity = rarity as CardData.Rarity
				card.faction = faction as CardFaction.Id
				var expected := Equipment.get_texture(card)
				var key: String = _gallery._rows.keys()[i]
				var icon: TextureRect = _gallery._icons.get_child(i)
				var thumb: TextureRect = _gallery._rows[key].get_node("BoardIcon")
				_check(icon.texture == expected and thumb.texture == expected, "展厅与上板同图 " + key)
				_check(icon.size == Vector2(30, 30) and thumb.size == icon.size and expected.get_size() == Equipment.TEXTURE_SIZE, "棋盘占位与源图尺寸分离")
				_check(icon.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS and thumb.texture_filter == icon.texture_filter, "装备使用线性多级采样")
				icons[hash(expected.get_image().get_data())] = true
				if stage:
					models[hash(stage.get_region(Rect2i(i * 150, 0, 150, 430)).get_data())] = true
	_check(icons.size() == 180, "六类装备各有五档材质和六种底座小图")
	if DisplayServer.get_name() != "headless":
		_check(models.size() == 180, "六类装备的三维画面均随材质和底座选择变化")
	await _click(_gallery._native)
	await _click(controls.get_node("Faction1"))
	await _click(controls.get_node("Rarity3"))
	_check(_gallery._icons.visible and not _gallery._pivots[0].visible and _gallery._view.material == null, "游戏尺寸直接显示棋盘图")
	_check(_gallery._detail.text.contains("80°") and is_equal_approx(_gallery._camera.rotation_degrees.x, -80.0), "实战展示对应桌面 80°")
	for i in _gallery._pivots.size():
		var key: String = _gallery._rows.keys()[i]
		_check_board_icon(i, key, Equipment.get_preview_texture(key.get_file(), 3, 1), Vector2(30, 30))
	await _capture("equipment-native")
	if DisplayServer.get_name() != "headless":
		var board := _gallery._table.get_texture().get_image()
		for icon: TextureRect in _gallery._icons.get_children():
			var area := Rect2i(icon.get_rect())
			var bounds := board.get_region(area.grow(4)).get_used_rect()
			var projected := Rect2i(Vector2i(4, 4), area.size + Vector2i(Equipment.SHADOW_OFFSET))
			_check(icon.scale == Vector2.ONE and bounds.has_area() and projected.encloses(bounds), "原大图像可见，含独立投影在内无溢出")
	for i in 12:
		_mouse(Gallery.STAGE.get_center(), MOUSE_BUTTON_WHEEL_UP, true)
		_mouse(Gallery.STAGE.get_center(), MOUSE_BUTTON_WHEEL_UP, false)
	_check(_gallery._icons.visible and not _gallery._native.button_pressed and _gallery._view.material == null, "放大棋盘贴图不切回三维或加像素化后处理")
	for icon: TextureRect in _gallery._icons.get_children():
		_check(icon.size * icon.scale == Equipment.TEXTURE_SIZE and icon.size == Equipment.DISPLAY_SIZE, "放大上限为源图，保留逻辑框")
	await _capture("equipment-table-detail")
	await _click(_gallery._compare)
	_check(_gallery._icons.visible and _gallery._icons.get_child_count() == 1 and _gallery._icons.get_child(0).scale.x == _gallery._zoom, "单件与并排保留棋盘细节倍率")
	_drag_model()
	_check(not _gallery._icons.visible and _gallery._pivots[0].visible and not _gallery._rotation.is_equal_approx(Basis.IDENTITY), "拖动棋盘图恢复三维旋转")
	await _click(_gallery.get_node("ResetView"))
	_check(not _gallery._icons.visible and _gallery._pivots[0].visible and _gallery._detail.text.contains("65°"), "重置回到三维检视")
	await _click(_gallery._native)
	await _click(_gallery._rows["equipment/orb"])
	_check(_gallery._icons.get_child_count() == 1 and _gallery._native.button_pressed, "选中单件时保持实机尺寸")
	await _click(controls.get_node("Faction4"))
	await _click(controls.get_node("Rarity2"))
	await _click(_gallery._tabs["法术栏"])
	_check_board_icon(0, "spell/instant", SpellTray.HEADERS[0], SpellTray.HEADER_SIZE)
	_check(_gallery._lights.basis == Basis.IDENTITY and _gallery._sun.shadow_enabled, "法术栏恢复桌面光照")
	await _click(_gallery._tabs["装备"])
	_check(_gallery._faction == 4 and _gallery._rarity == 2 and _gallery._native.button_pressed, "切回装备保留设置")
	await _click(_gallery.get_node("ResetView"))


func _test_sentries() -> void:
	await _click(_gallery._tabs["哨位"])
	_check(_gallery.get_node("FrontView").text == "正面", "哨位恢复正面按钮")
	_check(_gallery._rotation.is_equal_approx(_gallery._default_rotation()), "哨位采用接近正面的独立检视角度")
	_check(_gallery._sun.shadow_enabled and _gallery._sun.light_specular < _gallery._table_specular, "哨位保留投影并收弱盔甲反光")
	for key: String in _gallery._rows:
		await _click(_gallery._rows[key])
		await _click(_gallery.get_node("ResetView"))
		await _capture(key.get_file() + "-oblique")
		await _click(_gallery.get_node("FrontView"))
		await _capture(key.get_file() + "-front")
		await _click(_gallery.get_node("TopView"))
		await _capture(key.get_file() + "-top")
	await _click(_gallery.get_node("ResetView"))


func _test_other_icons() -> void:
	await _click(_gallery._native)
	for section: String in ["哨位", "日月星", "任务卷轴"]:
		await _click(_gallery._tabs[section])
		if section != "任务卷轴":
			await _click(_gallery._compare)
			var count := 4 if section == "哨位" else 3
			_check(_gallery._pivots.size() == count and _gallery._icons.get_child_count() == count, "全部实物同屏 " + section)
			for i in count:
				var name: String = _gallery._rows.keys()[i]
				var icon := _gallery._icons.get_child(i) as TextureRect
				_check_board_icon(i, name, _gallery._rows[name].get_node("BoardIcon").texture, icon.size)
			await _capture("sentries-group" if count == 4 else "sky-group")
		for key: String in _gallery._rows:
			await _click(_gallery._rows[key])
			_check(_gallery._native.button_pressed and not _gallery._triggers.visible, "跨类保持棋盘实物 " + key)
			if section == "哨位":
				var index := _gallery._rows.keys().find(key)
				_check_board_icon(0, key, SentryIndicatorStyle.get_texture(index), Vector2(44, 49))
			else:
				var kind: int = CelestialIndicator.Kind[key.get_file().to_upper()]
				_check_board_icon(0, key, CelestialIndicatorStyle.get_texture(kind), CelestialIndicatorStyle.get_display_size(kind))
			var icon := _gallery._icons.get_child(0) as TextureRect
			_check(icon.texture.resource_path == Gallery.ROOT + key + ".png", "类别与正式文件一致 " + key)
			await _capture(key.get_file() + "-native")
	await _click(_gallery.get_node("ResetView"))


func _check_resource_lighting(node: Node, density := 1.0) -> void:
	var meshes := node.find_children("*", "MeshInstance3D", true, false)
	_check(not meshes.is_empty(), "资源视口已装入底座和主体")
	for part: MeshInstance3D in meshes:
		for surface in part.mesh.get_surface_count():
			var paint := part.get_active_material(surface) as ShaderMaterial
			_check(paint != null and paint.shader == Gallery.Cluster.PAINT.shader and is_equal_approx(paint.get_shader_parameter("sample_scale"), density), "资源网点按展厅视口像素换算 " + part.name)


func _test_resources() -> void:
	await _click(_gallery._tabs["资源"])
	_check(_gallery._lights.basis == Basis.IDENTITY and _gallery._sun.light_specular == _gallery._table_specular, "资源恢复原有灯光")
	_check(not _gallery._randomize.disabled, "组合接口可用")
	_check_resource_lighting(_gallery._list)
	_check_resource_lighting(_gallery._pivots[0])
	_check(_gallery._reshape.disabled, "单格无需换形状")
	for i in range(1, 6):
		await _click(_gallery._sizes[i - 1])
		var shape := _gallery._shape.duplicate()
		var id := _gallery._instance_id
		_check(shape.size() == i and Layout.find_any_placement(shape), "%d 格形状可部署" % i)
		if i > 1:
			await _click(_gallery._reshape)
			_check(_gallery._shape != shape and _gallery._instance_id == id, "更换形状保留外观编号")
			shape = _gallery._shape.duplicate()
		await _click(_gallery._randomize)
		_check(_gallery._instance_id != id and _gallery._shape == shape, "更换外观保留形状")
		var pivot := _gallery._pivots[0]
		_check(pivot.get_child_count() == 1, "资源组合已生成")
		if pivot.get_child_count():
			var motif := pivot.get_child(0).get_node_or_null("Motif")
			_check(motif != null and motif.has_node("Peak") and motif.get_child_count() <= 2, "一张卡共享一个主体，三叉有侧枝")
	await _capture("resource")
	var appearance := _gallery._instance_id
	await _click(_gallery.get_node("TopView"))
	var forms := {
		"resource/wood": ["Log5", "Stump", "Log3"],
		"resource/chest": ["Coffer", "Coffer", "Coffer"],
		"resource/ham": ["Roast", "Roast", "Roast"],
		"resource/bones": ["Reach", "Crest", "Reach"],
	}
	var presets := ["LineFive", "CompactFive", "BentFive"]
	for key: String in forms:
		await _click(_gallery._rows[key])
		for i in presets.size():
			var preset: String = presets[i]
			await _click(_gallery._resources.get_node(preset))
			var model := _gallery._pivots[0].get_child(0)
			var form: String = forms[key][i]
			_check(_gallery._shape.size() == 5 and Layout.find_any_placement(_gallery._shape), preset + " 可在棋盘部署")
			_check(model.has_node("Motif/Peak/" + form) and _gallery._instance_id == appearance, preset + " 更换整件造型，保留实例")
			await _capture(key.get_file() + "-" + preset)
	await _click(_gallery._native)
	_check(not _gallery._icons.visible and _gallery._icons.get_child_count() == 0 and _gallery._view.material == null, "资源直接使用三维网格上的背光网点，不叠加外层滤镜")
	_check(_gallery._table.msaa_3d == Viewport.MSAA_4X and is_equal_approx(_gallery._pivots[0].scale.z * _gallery._camera.basis.z.y, 1.0), "资源原大轮廓抗锯齿与抽屉投影比例")
	_check_resource_lighting(_gallery._pivots[0])
	await _capture("resource-size")
	_drag_model()
	_check(_gallery._pivots[0].scale.is_equal_approx(Vector3.ONE), "拖动资源恢复原模型比例")


func _test_resolution() -> void:
	# 与宿主相同，逻辑坐标恒定，单独改变实际绘制像素。
	_canvas.size_2d_override = Vector2i(1280, 720)
	_canvas.size_2d_override_stretch = true
	var rotation := _gallery._rotation
	var zoom := _gallery._zoom
	var strip := _gallery._list.get_node("TableLayer/Table") as SubViewport
	for density: float in [1.5, 2.0, 1.0]:
		_canvas.size = Vector2i(Vector2(1280, 720) * density)
		await process_frame
		await process_frame
		_check(_gallery.size == Vector2(1280, 720) and _gallery._view.get_rect() == Gallery.STAGE, "展厅逻辑区域不变")
		_check(_gallery._table.size == Vector2i(Gallery.STAGE.size * density), "舞台按实际输出像素分配")
		_check(strip.size == Vector2i(Vector2(64, 9 * Gallery.ROW_HEIGHT) * density), "资源目录使用原生分辨率")
		_check(_gallery._rotation == rotation and _gallery._zoom == zoom, "变更分辨率时保持旋转及倍率")
		_check_resource_lighting(_gallery._list, density)
		_check_resource_lighting(_gallery._pivots[0], density)
		await _capture("resolution-%d" % _canvas.size.y)
	await _click(_gallery._tabs["装备"])
	await _click(_gallery._compare)
	await _click(_gallery._native)
	for density: float in [1.5, 2.0, 1.0]:
		_canvas.size = Vector2i(Vector2(1280, 720) * density)
		await process_frame
		await process_frame
		_check(_gallery._native.button_pressed and _gallery._icons.visible, "改分辨率后沿用原大贴图")
		_check(_gallery._table.size == Vector2i(Gallery.STAGE.size * density), "装备观察区匹配输出分辨率")
		_check(_gallery._table.size_2d_override == Vector2i(Gallery.STAGE.size), "图格保持逻辑坐标")
		await _capture("coins-%d" % _canvas.size.y)
		if DisplayServer.get_name() != "headless":
			var shot := _gallery._table.get_texture().get_image()
			var cell := shot.get_width() / 6
			for i in 6:
				var pixels := shot.get_region(Rect2i(i * cell, 0, cell, shot.get_height())).get_used_rect()
				var width := 30.0 * density
				_check(pixels.size.x >= width - 3 and pixels.size.x <= width + 3 * density, "币缘及阴影随输出倍率绘制")


func _click(button: Button) -> void:
	var point := button.get_global_rect().get_center()
	_mouse(point, MOUSE_BUTTON_LEFT, true)
	_mouse(point, MOUSE_BUTTON_LEFT, false)
	await process_frame


func _mouse(at: Vector2, index: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = index
	event.pressed = down
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down and index == MOUSE_BUTTON_LEFT else 0
	_canvas.push_input(event, true)


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		_canvas.push_input(event, true)


func _capture(tag: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	var stage := _gallery._table.get_texture().get_image()
	var columns := _gallery._pivots.size()
	var width := stage.get_width() / columns
	for i in columns:
		var region := stage.get_region(Rect2i(i * width, 0, width, stage.get_height())).get_used_rect()
		_check(region.has_area(), "%s 第 %d 件实际渲染可见" % [tag, i + 1])
		_check(region.position.x > 0 and region.end.x < width and region.position.y > 0 and region.end.y < stage.get_height(), tag + " 轮廓完整")
	if _output.is_empty(): return
	var image := _canvas.get_texture().get_image()
	_check(image.save_png(_output.path_join(tag + ".png")) == OK, "导出 " + tag)


func _check(ok: bool, message: String) -> void:
	if ok: return
	_failures += 1
	push_error("展厅检查失败 · " + message)
