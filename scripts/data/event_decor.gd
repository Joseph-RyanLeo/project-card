extends RefCounted

## 项目配置可随包发布，本地布景编辑器只写独立的用户配置。
const FORMAL := "res://data/events/board_decor.json"
const LOCAL := "user://board_decor.json"
const DETAIL := "detail/"
const KINDS := {"event":"事件抽牌", "shop":"商店抽牌", "battle":"战斗抽牌"}
const MAPS := {"twisted_vein":"扭曲矿脉", "spirit_stained_forest":"灵染之森", "styx_tomb":"冥河墓穴", "tutorial":"新手教程"}
const LIMITS := {"x":[0,824], "y":[0,252], "height":[-100,300], "yaw":[-180,180], "pitch":[-180,180], "roll":[-180,180], "scale":[5,300]}
const MAX_PROPS := 96 # 每个布景的摆件上限
const MAX_LAYOUTS := 40 # 每组可保存的布景数
const MAX_BYTES := 16777216 # 导入 JSON 最大 16 MiB
const ASSETS := {
	"01_fir":"大冷杉",
	"02_fir_young":"小冷杉",
	"03_elder":"盘根古树",
	"04_oak":"弯干栎树",
	"05_sapling":"小栎树",
	"06_gateway":"青藤符文拱门",
	"07_bluff":"苔覆巨岩",
	"08_crag":"双生苔石",
	"09_cairn":"叠石路标",
	"10_waystone":"螺旋碑",
	"11_log":"空心菌木",
	"12_snag":"劈裂枯木",
	"13_stump":"年轮树桩",
	"14_stump_small":"幼树桩",
	"15_root":"拱形老根",
	"16_directions":"双向木牌",
	"17_fence":"绳扎围栏",
	"18_lantern":"提灯路柱",
	"19_briar":"环刺荆棘",
	"20_shrub":"翡翠灌木",
	"21_holly":"红果灌木",
	"22_toadstools":"赤伞菇",
	"23_glowcaps":"萤蓝菇",
	"24_daisies":"白雏菊",
	"25_bells":"紫风铃",
	"26_acorns":"橡果",
	"27_chestnuts":"栗实",
	"28_cone":"松果",
	"29_berries":"蓝莓",
	"30_herb":"阔叶草",
	"31_fern":"卷芽蕨",
	"32_satchel":"行囊",
	"33_shrine":"叶纹小祠",
	"mine_bent_double_track":"弯轨",
	"mine_prospector_wagon":"矿车",
	"mine_shipping_crate":"木箱",
	"mine_oak_barrel":"橡木桶",
	"mine_firefly_lamp":"提灯",
	"mine_scattered_crowns":"金币堆",
	"mine_golden_chanterelles":"金黄菇",
	"mine_pyrite_bed":"黄铁矿",
	"mine_sprig":"嫩芽",
	"mine_trackside_weeds":"轨边草",
	"mine_moonstone_vein":"月辉矿脉",
	"mine_fly_agaric":"红伞菇",
	"mine_agate":"玛瑙",
	"mine_survey_journal":"勘探笔记",
	"mine_claim_certificate":"契约卷",
	"mine_claim_certificate_001":"采矿卷",
	"mine_scattered_crowns_001":"金币簇",
	"mine_lost_crown":"散落金币",
	"vein_adit":"晶灯矿洞",
	"vein_reef":"裂隙晶壁",
	"vein_needles":"三峰石笋",
	"vein_arch":"苔石拱门",
	"vein_crate":"蓝晶木箱",
	"vein_cask":"铁箍酒桶",
	"vein_sack":"矿工布袋",
	"vein_handlamp":"手提矿灯",
	"vein_cart":"蓝晶矿车",
	"vein_spill":"倾覆金矿车",
	"vein_cluster":"幽蓝菌岩",
	"vein_trio":"幼菇丛",
	"vein_track":"短直轨",
	"vein_breach":"断裂轨道",
	"vein_buffer":"木挡车器",
	"vein_aurum":"金矿堆",
	"vein_azure":"蓝晶矿堆",
	"vein_skull":"遗骨岩",
	"vein_ribs":"肋骨堆",
	"vein_pick":"矿镐岩",
	"vein_post":"绳结灯柱",
	"vein_stems":"长柄萤菇",
	"vein_stump":"菌生树桩",
	"vein_spire":"双刃石笋",
	"market_freight":"铁角大木箱",
	"market_crate":"中号货箱",
	"market_parcel":"小货箱",
	"market_barrels":"三叠酒桶",
	"market_stock":"开盖百货箱",
	"market_treasury":"蓝金宝箱",
	"market_sacks":"补丁布袋",
	"market_coins":"星印金币",
	"market_bullion":"金锭堆",
	"market_ruby":"绯红圆瓶",
	"market_amethyst":"紫晶方瓶",
	"market_lime":"翡翠药瓶",
	"market_tide":"缚绳蓝瓶",
	"market_sun":"琥珀试剂",
	"market_mortar":"草药研钵",
	"market_quartz":"紫水晶簇",
	"market_tome":"紫金法典",
	"market_oath":"紫晶誓约",
	"market_swift":"银羽短锋",
	"market_moon":"赤柄双月",
	"market_meteor":"铁流星",
	"market_spire":"蓝缎银星",
	"market_lion":"金狮盾徽",
	"market_case":"羽翎皮筒",
	"market_flight":"成束羽翎",
	"market_helm":"蓝翎盔饰",
	"market_signet":"红宝石戒",
	"market_carpet":"赤金方毯",
	"market_roll":"紫绒卷毯",
	"market_snow":"雪狼皮毯",
	"market_umber":"棕熊皮毯",
	"market_chart":"藏宝图",
	"market_seal":"火漆密卷",
	"market_notes":"束绳卷轴",
	"market_counter":"商人柜台",
	"market_stool":"圆木凳",
	"market_bucket":"提环木桶",
	"market_hawser":"盘绳",
	"market_lantern":"提环方灯",
	"market_hook":"金色吊灯",
	"market_wax":"双烛台",
	"market_hearth":"炭火盆",
	"market_banner":"商队挂旗",
}
static var _cache: Dictionary
static var _loaded := false


static func asset_folder(asset: String) -> String:
	if asset.begins_with("mine_"): return "event_mine"
	if asset.begins_with("vein_"): return "twisted_vein"
	if asset.begins_with("market_"): return "market"
	return "woodland"


static func prop(asset: String, point: Vector2, percent := 100) -> Dictionary:
	return {"asset":asset, "x":point.x, "y":point.y, "height":0, "yaw":0, "pitch":0, "roll":0, "scale":percent, "locked":false, "hidden":false}


static func level(kind: String, region: String, day: int) -> String:
	return "%s/%s/%d" % ["event" if kind in ["free_event", "paid_event"] else kind, region, day]


static func current(run: ShortMazeRunState, tutorial: bool) -> String:
	var scope := level(run.get_round_kind(), "tutorial" if tutorial else run.current_pack(), run.day)
	var detail := run.step in [ShortMazeRunState.Step.EVENT, ShortMazeRunState.Step.BATTLE_PREPARE] and run.get_round_kind() != "shop"
	return on_page(scope,detail)


static func deal_key(run: ShortMazeRunState) -> String:
	return "%d:%d:%d" % [run.rng.seed, run.day, run.round_index]


static func days(region: String) -> Array:
	if region == "tutorial": return range(1, 5)
	var start := ShortMazeRunState.DAYS + 1 if region == ShortMazeRunState.TOMB else 1
	return range(start, start + ShortMazeRunState.DAYS)


static func on_page(scope: String, detail: bool) -> String:
	return (DETAIL if detail else "") + scope.trim_prefix(DETAIL)


static func global_key(key: String) -> String:
	return on_page("global",key.begins_with(DETAIL))


static func title(key: String) -> String:
	if key.begins_with(DETAIL): return "事件详情 · " + title(key.trim_prefix(DETAIL))
	if key == "global": return "全局通用池"
	var parts := key.split("/")
	if parts[0] == "map": return MAPS[parts[1]] + "通用池"
	return KINDS[parts[0]] + " · " + EnemyLineupCatalog.level_name(int(parts[2]), parts[1] == "tutorial", parts[1])


static func empty_group() -> Dictionary:
	return {"layouts":[], "global":0, "map":0}


static func map_key(key: String) -> String:
	return on_page("map/" + key.trim_prefix(DETAIL).get_slice("/", 1),key.begins_with(DETAIL))


static func is_level(key: String) -> bool:
	return KINDS.has(key.trim_prefix(DETAIL).get_slice("/", 0))


static func _valid_key(key: String) -> bool:
	if key.begins_with(DETAIL):
		key = key.trim_prefix(DETAIL)
		if key.begins_with("shop/") or key.begins_with(DETAIL): return false
	if key == "global": return true
	var parts := key.split("/")
	if parts.size() < 2 or not MAPS.has(parts[1]): return false
	if parts[0] == "map": return parts.size() == 2
	return parts.size() == 3 and is_level(key) and parts[2] == str(int(parts[2])) and int(parts[2]) in days(parts[1])


static func _number(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(value) and value >= low and value <= high


static func valid_layout(entry: Variant) -> bool:
	if not entry is Dictionary or not entry.get("name") is String or entry.name.strip_edges().is_empty() or entry.name.length() > 36: return false
	if not _number(entry.get("weight"), 0, 100) or entry.weight != int(entry.weight): return false
	if not entry.get("props") is Array or entry.props.size() > MAX_PROPS: return false
	for item: Variant in entry.props:
		if not item is Dictionary or not item.get("asset") is String or not ASSETS.has(item.asset): return false
		if not item.get("locked") is bool or not item.get("hidden") is bool: return false
		for field: String in LIMITS:
			if not _number(item.get(field), LIMITS[field][0], LIMITS[field][1]): return false
	return true


static func total(group: Dictionary) -> int:
	var value := int(group.global) + int(group.map)
	for entry: Dictionary in group.layouts: value += int(entry.weight)
	return value


static func validate(groups: Dictionary) -> String:
	for key: Variant in groups:
		if not key is String or not _valid_key(key): return "存在未知地图或关卡"
		var prefix := title(key) + " · "
		var group: Variant = groups[key]
		if not group is Dictionary or not group.get("layouts") is Array or group.layouts.size() > MAX_LAYOUTS: return prefix + "布景列表无效"
		for pool: String in ["map", "global"]:
			var weight: Variant = group.get(pool)
			if not _number(weight, 0, 100) or int(weight) != weight: return prefix + "请填写整数百分比"
			if weight == 0: continue
			if not is_level(key): return prefix + "池内不能引用其他池"
			if not groups.has(map_key(key) if pool == "map" else global_key(key)): return prefix + ("地图" if pool == "map" else "全局") + "池为空"
		var names := {}
		for entry: Variant in group.layouts:
			if not valid_layout(entry): return prefix + "名称或摆件参数无效"
			var label: String = entry.name.strip_edges()
			if names.has(label): return prefix + "布景重名"
			names[label] = true
		if total(group) != 100: return prefix + "概率合计须为 100%"
	return ""


static func read(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ) if FileAccess.file_exists(path) else null
	if not f or f.get_length() > MAX_BYTES: return {}
	var json := JSON.new()
	if json.parse(f.get_as_text()) != OK or not json.data is Dictionary or json.data.get("version") != 1: return {}
	return json.data


static func write(path: String, doc: Dictionary) -> Error:
	var data := JSON.stringify(doc, "", false)
	if data.to_utf8_buffer().size() > MAX_BYTES: return ERR_OUT_OF_MEMORY
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if not f: return FileAccess.get_open_error()
	if not f.store_string(data): return f.get_error()
	f.flush()
	var err := f.get_error()
	f.close()
	if err != OK: return err
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))


static func save(groups: Dictionary, path := LOCAL) -> String:
	var problem := validate(groups)
	if not problem.is_empty(): return problem
	var err := write(path, {"version":1, "groups":groups})
	if err != OK: return "保存失败 · " + error_string(err)
	if path == LOCAL:
		_cache = groups.duplicate(true)
		_loaded = true
	return ""


static func active() -> Dictionary:
	if not _loaded:
		for path: String in [LOCAL, FORMAL]:
			var doc := read(path)
			if doc.get("groups") is Dictionary and validate(doc.groups).is_empty():
				_cache = doc.groups
				break
		_loaded = true
	return _cache


# 关卡先抽专属布景或池，再在池内独立抽一次，不消耗战斗和发牌随机序列。
static func pick(groups: Dictionary, key: String, deal_key: String) -> Dictionary:
	var scope := key
	if is_level(key) and not groups.has(key):
		scope = map_key(key) if groups.has(map_key(key)) else global_key(key)
	var rng := RandomNumberGenerator.new()
	rng.seed = (key + ":" + deal_key).sha256_text().left(15).hex_to_int()
	for step in 2:
		if not groups.has(scope): return {}
		var group: Dictionary = groups[scope]
		var ticket := rng.randi_range(0, 99)
		for entry: Dictionary in group.layouts:
			ticket -= int(entry.weight)
			if ticket < 0: return {"scope":scope, "layout":entry}
		scope = map_key(key) if ticket < group.map else global_key(key)
	return {}

