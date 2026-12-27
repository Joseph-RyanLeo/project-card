extends Control

## 每帧只准备一个相邻页的真实卡位。未就绪时，翻页直接走正常建卡路径。
var _main: Control
var _cards: Array[CardData] = []
var _pending: Array[int] = []
var _ready_slots: Dictionary[OwnedCard, Control] = {}
var _outgoing: Array[Control] = []
var _planned_frame: int


func _init(main: Control) -> void:
	_main = main
	name = "AdjacentPages"
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	hide()
	set_process(false)


func plan(cards: Array[CardData], distance: int = 1, previous: Array[Node] = []) -> void:
	_planned_frame = Engine.get_process_frames()
	_pending.clear()
	_outgoing.clear()
	_cards = cards
	var per_page: int = _main.COLLECTION_SLOTS_PER_PAGE
	var direction := signi(distance)
	for offset: int in [direction, -direction]:
		var page: int = _main.current_collection_page + offset
		if page < 0 or page >= _main.COLLECTION_MAX_SPREADS: continue
		for index in range(page * per_page, mini((page + 1) * per_page, cards.size())):
			_pending.append(index)
	# 筛选、读档或入藏都会改变索引。只保留同一位置的同一张单卡。
	for owned: OwnedCard in _ready_slots.keys():
		var slot := _ready_slots[owned]
		var index: int = slot.get_meta("prepared_index")
		if index in _pending and cards[index] == owned.card_data and _main._get_owned_card_for_collection_index(cards, index) == owned:
			_pending.erase(index)
			continue
		_ready_slots.erase(owned)
		slot.queue_free()
	# 连续翻页时，反向那一页就在旧纸面上。等动画结束再收回，不重复创建。
	if absi(distance) == 1:
		var start: int = (_main.current_collection_page - distance) * per_page
		for i in previous.size():
			if start + i not in _pending: continue
			var slot := previous[i] as Control
			if not slot.visible or not slot.has_meta("owned_card"): continue
			var view := slot.get_child(0) as CardView
			if view.is_layout_animating(): continue
			slot.set_meta("prepared_index", start + i)
			_outgoing.append(slot)
			_pending.erase(start + i)
	set_process(not _pending.is_empty())


func collect_previous() -> void:
	for slot in _outgoing:
		slot.remove_meta("page_turn_position")
		slot.process_mode = Node.PROCESS_MODE_DISABLED
		slot.reparent(self, false)
		_ready_slots[slot.get_meta("owned_card")] = slot
	_outgoing.clear()


func _process(_delta: float) -> void:
	# 点击当帧先画出书页，拖放也优先于相邻页准备。
	if Engine.get_process_frames() == _planned_frame or not _main.is_visible_in_tree(): return
	if _main.current_phase != _main.GamePhase.PREPARE or _main._is_collection_drag_active(): return
	var index: int = _pending.pop_front()
	if _pending.is_empty(): set_process(false)
	var owned: OwnedCard = _main._get_owned_card_for_collection_index(_cards, index)
	if not owned or owned.card_data != _cards[index] or _ready_slots.has(owned): return
	var slot: Control = _main._create_collection_card_slot(owned.card_data, _main._collection_ghost(owned), true, owned)
	slot.process_mode = Node.PROCESS_MODE_DISABLED
	slot.set_meta("prepared_index", index)
	add_child(slot)
	_ready_slots[owned] = slot


func take(owned: OwnedCard, ghost: bool) -> Control:
	if not _ready_slots.has(owned): return null
	var slot := _ready_slots[owned]
	_ready_slots.erase(owned)
	# 同一实例的成长、符文、耐久和贴纸均可原位变化。取用前沿用已有快照核对。
	if slot.get_meta("is_deployed_ghost") != ghost or slot.get_meta("prepared_state") != owned.capture_state():
		slot.queue_free()
		return null
	remove_child(slot)
	slot.remove_meta("prepared_index")
	slot.process_mode = Node.PROCESS_MODE_INHERIT
	return slot
