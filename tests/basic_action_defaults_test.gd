extends SceneTree

const Catalog = preload("res://scripts/battle/hand_drawn/catalog.gd")
var failed := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failed += 1
		push_error(message)


func _initialize() -> void:
	var path := OS.get_temp_dir().path_join("basic-defaults-%d.cfg" % OS.get_process_id())
	Catalog.reload_choices(path)
	for key: StringName in Catalog.all():
		var default_index := Catalog.KEYWORD_STYLE if key in Catalog.KEYWORDS else 3
		check(Catalog.selected(key) == default_index, "未选款应使用正式新版 " + key)
	check(Catalog.apply({&"ranged_attack":-1, &"magic_attack":0}, path) == OK, "保存明确选择")
	var saved := ConfigFile.new()
	saved.load(path)
	check(saved.get_section_keys("styles").size() == 2, "只保存明确选择，未指定项保持可升级默认")
	Catalog.reload_choices(path)
	check(Catalog.selected(&"ranged_attack") == -1 and Catalog.selected(&"magic_attack") == 0, "保留明确旧版与关闭选择")
	check(Catalog.selected(&"heal_action") == 3 and Catalog.selected(&"defense_action") == 3, "未指定项仍默认新版")
	# 模拟旧版全量选款，必须逐编号原样恢复。
	for key: StringName in Catalog.all(): saved.set_value("styles", String(key), 0)
	saved.save(path)
	Catalog.reload_choices(path)
	check(Catalog.choices().values().all(func(x): return x == 0), "旧版全量保存的编号全部保留")
	check(Catalog.apply({&"defense_action":3}, path) == OK, "仅更新防御")
	Catalog.reload_choices(path)
	check(Catalog.selected(&"ranged_attack") == 0 and Catalog.selected(&"defense_action") == 3, "改单项不覆盖其他手选")
	for key: StringName in Catalog.KEYWORDS:
		saved.set_value("styles",String(key),Catalog.PROP_STYLE)
	saved.save(path)
	Catalog.reload_choices(path)
	check(Catalog.KEYWORDS.keys().all(func(key): return Catalog.selected(key) == Catalog.PROP_STYLE), "原第六款全量手选保持原编号，不自动改成新默认")
	for key: StringName in Catalog.KEYWORDS:
		saved.set_value("styles",String(key),Catalog.CEL_STYLE)
	saved.save(path)
	Catalog.reload_choices(path)
	check(Catalog.KEYWORDS.keys().all(func(key): return Catalog.selected(key) == 6 and Catalog.default_style(key) == 8), "第七款手选保持不变，未选项使用第九款")
	for key: StringName in Catalog.KEYWORDS:
		saved.set_value("styles",String(key),Catalog.MAGIC_STYLE)
	saved.save(path)
	Catalog.reload_choices(path)
	check(Catalog.KEYWORDS.keys().all(func(key): return Catalog.selected(key) == 7 and Catalog.names(key).size() == 9), "第八款手选原样保留，新增遗物可选")
	# 越界或错误类型的值按类别恢复缺省，其余合法手选原样保留。
	saved.set_value("styles", "fire_burn", 4)
	saved.set_value("styles", "quest", "bad")
	saved.set_value("styles", "last_wish", -1)
	saved.save(path)
	Catalog.reload_choices(path)
	check(Catalog.selected(&"fire_burn") == 3 and Catalog.selected(&"quest") == Catalog.KEYWORD_STYLE, "无效旧档逐项回退正式款")
	check(Catalog.selected(&"last_wish") == -1, "显式关闭持续有效")
	DirAccess.remove_absolute(path)
	print("战斗特效缺省与旧档检查，失败 ", failed)
	quit(failed)
