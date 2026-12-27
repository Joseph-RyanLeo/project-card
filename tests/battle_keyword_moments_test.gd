extends SceneTree

## 只观察正式战斗信号，覆盖效果组、原生效果、重复机会和被拦截的分支。
var battle: BattleController
var moments: Array[Dictionary] = []
var sequence := 0
var failures := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_rush()
	_echo()
	_incantation()
	_last_wish()
	_attachments()
	_glory()
	battle.free()
	print("战斗瞬时关键词：%d 项，%d 失败" % [checks, failures])
	quit(1 if failures else 0)


func _check(value: bool, message: String) -> void:
	checks += 1
	if value: return
	failures += 1
	push_error(message)


func _card(id: String) -> OwnedCard:
	sequence += 1
	var card := OwnedCard.new()
	card.initialize(load("res://resources/cards/%s.tres" % id), StringName("moment_%d" % sequence), sequence)
	card.rune_revealed.fill(false)
	return card


func _squad(id: String) -> SquadData:
	return SquadData.from_owned_card(_card(id))


func _row(squads: Array[SquadData], row: StringName) -> Array[Dictionary]:
	var formation: Array[Dictionary] = []
	for squad: SquadData in squads:
		formation.append({"squad_data": squad, "row_key": row, "formation_index": formation.size()})
	return formation


func _start(allies: Array[SquadData], enemies: Array[SquadData], spells: Array[OwnedCard] = [], timed := false) -> void:
	if battle != null: battle.free()
	moments.clear()
	battle = BattleController.new()
	root.add_child(battle)
	battle.use_projectile_timing = timed
	battle.keyword_presented.connect(_record)
	battle.start_battle(_row(allies, &"player_front"), _row(enemies, &"enemy_front"), 829, false, &"moments", spells)
	while battle._opening_spell_active: battle.advance_time(BattleController.OPENING_SPELL_PRESENTATION_SECONDS)


func _record(key: StringName, source: BattleSquadState, target: BattleSquadState, card_id: StringName) -> void:
	moments.append({"key": key, "source": source, "target": target, "card": card_id})


func _events(key: StringName, card: OwnedCard = null) -> Array[Dictionary]:
	return moments.filter(func(m: Dictionary) -> bool: return m.key == key and (card == null or m.card == card.instance_id))


func _kill(victim: BattleSquadState, source: BattleSquadState = null) -> void:
	battle._death_wound_checked[victim.runtime_id] = true
	victim.pending_kill_source = source
	if source != null: victim.pending_kill_event = battle.twisted_vein.make_event(source, victim, 100, CardData.ActionType.MELEE, true, "关键词击杀")
	victim.current_health = 0.0
	battle._finalize_batch()


func _rush() -> void:
	var javelin := _card("javelin_skirmisher")
	var darter := _card("forest_reed_darter")
	_start([SquadData.from_owned_card(javelin), SquadData.from_owned_card(darter)], [_squad("militia")], [], true)
	_check(_events(&"rush", javelin).size() == 1, "标枪散兵立即攻击与切换方式只播一次突击")
	var shots := _events(&"rush", darter)
	_check(shots.size() == 1 and shots[0].target == battle.enemy_states[0], "吹箭手原生突击保留敌军目标")
	_start([_squad("formation_commander"), _squad("golden_golem")], [_squad("militia")])
	_check(_events(&"rush").is_empty(), "没有邻近小队和没有可移除纹章时都不播突击")
	var singer := _card("seraphina_starsinger")
	singer.progress_by_source[OwnedCard.SERAPHINA_PROGRESS] = OwnedCard.SERAPHINA_REQUIRED
	var knight := _card("heavy_knight")
	_start([SquadData.from_owned_card(singer), SquadData.from_owned_card(knight)], [_squad("militia")])
	_check(_events(&"rush", knight).size() == 2, "额外执行不与首次突击合并")
	var mule := _card("baggage_muleteer")
	_start([SquadData.from_owned_card(mule), _squad("militia")], [_squad("militia")])
	_check(_events(&"rush", mule).size() == 1, "驮夫乡邻开采不重复播突击")


func _echo() -> void:
	for timed: bool in [false, true]:
		var drum := _card("war_drum_musician")
		_start([_squad("militia"), SquadData.from_owned_card(drum), _squad("militia")], [_squad("militia")], [], timed)
		var actor := battle.player_states[1]
		battle.execute_immediate_action(actor, CardData.ActionType.RANGED, 0, {}, true)
		_check(_events(&"echo").is_empty(), "压制回响的行动不播效果")
		battle.execute_immediate_action(actor, CardData.ActionType.RANGED)
		var echoes := _events(&"echo", drum)
		_check(echoes.size() == 1 and echoes[0].target in [battle.player_states[0], battle.player_states[2]], "回响在主弹道发射时只播一次并保留邻居目标")
	_start([_squad("scout")], [_squad("militia")])
	battle.execute_immediate_action(battle.player_states[0], CardData.ActionType.RANGED)
	_check(_events(&"echo").is_empty(), "没有相邻远程友军的侦查员不播回响")
	var lich := _card("styx_lich")
	_start([SquadData.from_owned_card(lich)], [_squad("militia")])
	battle.execute_immediate_action(battle.player_states[0], CardData.ActionType.MAGIC)
	_check(_events(&"echo", lich).size() == 1, "巫妖发射加热诚和命中减热诚属于一次回响")
	var pistol := _card("sentry_pistol")
	var wearer := _squad("militia")
	_check(wearer.equip_item(pistol), "测试哨位短铳装备成功")
	_start([wearer], [_squad("militia")], [], true)
	for index: int in 3: battle.execute_immediate_action(battle.player_states[0], CardData.ActionType.RANGED)
	_check(_events(&"echo", pistol).size() == 2, "哨位短铳仅有两次回响机会，后续行动不误播")


func _incantation() -> void:
	var priest := _card("silvermoon_priest")
	var spell := _card("victory_prophecy")
	_start([SquadData.from_owned_card(priest)], [_squad("militia"), _squad("militia")], [spell])
	var links := _events(&"incantation", priest)
	_check(links.size() == 1 and links[0].target in battle.enemy_states, "银月祭祀成功链接才播放启咒")
	var activations: Dictionary = battle._spell_activations_by_instance[spell.instance_id]
	battle.notify_spell_triggered(spell.instance_id, int(activations.keys()[0]))
	_check(_events(&"incantation").size() == 1, "同一次释放重复通知不重复启咒")
	_start([_squad("silvermoon_priest")], [_squad("militia")], [_card("victory_prophecy")])
	_check(_events(&"incantation").is_empty(), "法术释放但无法链接两个目标时不播启咒")
	var noble := _card("styx_noble_soul")
	_start([SquadData.from_owned_card(noble)], [_squad("militia")], [_card("victory_prophecy")])
	_check(_events(&"incantation", noble).size() == 1, "贵族亡魂只在成功充能时播启咒")


func _last_wish() -> void:
	var brothers := _card("mudleg_brothers")
	brothers.rune_revealed.fill(true)
	_start([SquadData.from_owned_card(brothers)], [_squad("militia")])
	var actor := battle.player_states[0]
	for index: int in 3: _kill(actor)
	_check(_events(&"last_wish", brothers).size() == 2, "遮蔽符文与复活同组只播一次，第三次死亡已耗尽额度")
	_start([_squad("forest_moss_carrier"), _squad("militia")], [_squad("militia")])
	var carrier := battle.player_states[0]
	battle.trigger_living_last_wishes(carrier)
	_kill(carrier)
	var wishes := _events(&"last_wish")
	_check(wishes.size() == 2 and wishes[1].source == carrier and wishes[1].target == battle.player_states[1], "存活重触和阵亡遗愿各一次，来源与邻居保持死亡前身份")
	_start([_squad("booby_mine")], [_squad("militia")])
	_kill(battle.player_states[0])
	_check(_events(&"last_wish").is_empty(), "击杀来源无效的诡雷不播遗愿")


func _attachments() -> void:
	var definition := CardData.new()
	definition.id = &"test_attachments"
	definition.emblem_slot_count = 1
	definition.wound_slot_count = 1
	definition.max_health = 20
	var owner := OwnedCard.new()
	owner.initialize(definition, &"sticker_owner", 1)
	owner.set_emblem_slot(0, {"emblem_id": &"宝藏", "instance_id": &"treasure_one"})
	owner.set_wound_slot(0, {"wound_id": &"魔痕Ⅰ", "level": 1})
	_start([SquadData.from_owned_card(owner)], [_squad("militia")])
	_check(_events(&"rush").is_empty(), "普通纹章和伤势入场不会冒充突击")
	battle.notify_spell_triggered(&"test_spell", 1)
	battle.notify_spell_triggered(&"test_spell", 1)
	_check(_events(&"incantation", owner).size() == 1, "魔痕按法术释放序号去重，保留伤势所属卡")
	_kill(battle.player_states[0])
	_check(_events(&"last_wish", owner).size() == 1, "宝藏两笔奖励只展示一次遗愿")


func _glory() -> void:
	var whip := _card("blood_oath_whip")
	var assassin := _card("shadowstep_assassin")
	var team := SquadData.from_owned_card(assassin)
	_check(team.equip_item(whip), "测试血誓之鞭装备成功")
	_start([team], [_squad("militia"), _squad("militia")])
	_check(_events(&"rush", whip).size() == 1, "血誓之鞭原生突击使用装备实例")
	for victim: BattleSquadState in battle.enemy_states: _kill(victim, battle.player_states[0])
	var hits := _events(&"glory", assassin)
	_check(hits.size() == 2 and hits[1].target == battle.enemy_states[1], "刺客荣耀逐次对应被消灭的目标")
	_check(_events(&"glory", whip).size() == 1, "血誓之鞭两项成长与两次击杀仍只播一次")
	_start([_squad("damili_bloodthorn")], [_squad("militia"), _squad("militia"), _squad("militia"), _squad("militia"), _squad("militia")])
	for victim: BattleSquadState in battle.enemy_states: _kill(victim, battle.player_states[0])
	_check(_events(&"glory").size() == 4, "达米莉每次入场最多四次荣耀")
	_start([_squad("militia")], [_squad("militia")])
	_kill(battle.enemy_states[0], battle.player_states[0])
	_check(moments.is_empty(), "普通入场、击杀、死亡均不冒充关键词")
	battle.present_keyword(&"glory", null)
	_check(moments.is_empty(), "无小队且无卡牌实例的通知不能误播荣耀")
	_start([_squad("damili_bloodthorn"), _squad("militia")], [_squad("militia")])
	var killer := battle.player_states[0]
	battle._death_wound_checked[killer.runtime_id] = true
	killer.current_health = 0
	_kill(battle.enemy_states[0], killer)
	_check(_events(&"glory").is_empty(), "同批次已经致死的击杀方不能触发荣耀")
