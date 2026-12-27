extends RefCounted

## 战场、战斗实验室共用同一表现层。短动画锚定触发位置，持续效果跟随实际 CardView。
const Catalog = preload("res://scripts/battle/hand_drawn/catalog.gd")
const Visual = preload("res://scripts/battle/hand_drawn/keyword_visual.gd")
const Status = preload("res://scripts/battle/hand_drawn/status.gd")

var enabled := true
var _controller: BattleController
var _layer: CanvasItem
var _slots := {}
var _loops := {}
var _rows := {}
var _departures := {}
var _bursts: Array[Visual] = []
var _tails: Array[Visual] = []


func bind(controller: BattleController, layer: CanvasItem, slots: Dictionary) -> void:
	if is_instance_valid(_controller):
		_controller.keyword_presented.disconnect(_trigger)
		_controller.squad_defeated.disconnect(_remember)
	clear()
	_controller = controller
	_layer = layer
	_slots = slots
	controller.keyword_presented.connect(_trigger)
	controller.squad_defeated.connect(_remember)


func _card(state: BattleSquadState, id: StringName = &"", action := false) -> CardView:
	var slot := _slots.get(state) as SquadView
	if not is_instance_valid(slot) or state == null or state.squad_data == null: return null
	var data := state.squad_data.get_card_data_for_owned_instance(id) if not id.is_empty() else null
	if action: data = state.get_action_source()
	if data == null: data = state.get_effect_source()
	var view := slot.get_card_view(data)
	return view if is_instance_valid(view) else slot.get_primary_card_view()


func _pose(view: CardView) -> Transform2D:
	var target := view.get_global_transform_with_canvas().translated_local(view.size*.5)
	return _layer.get_global_transform_with_canvas().affine_inverse() * target


func _remember(state: BattleSquadState) -> void:
	if not enabled or not is_instance_valid(_layer): return
	var slot := _slots.get(state) as SquadView
	_departures.erase(state.runtime_id)
	if not is_instance_valid(slot): return
	# 退场会复位抬升、重排卡槽并记录溶解前材质。先锁定各张卡的位置，撤下荣耀染色。
	var cards := slot.get_card_views()
	var poses := {}
	for view: CardView in cards:
		var pose := _pose(view)
		if view.card_data == state.get_effect_source(): poses[&""] = pose
		var owner := state.squad_data.get_owned_card(view.card_data)
		if owner != null: poses[owner.instance_id] = pose
	_departures[state.runtime_id] = poses
	# 死亡前锁定持续状态的残笔。卡面染色立即还原，尾笔独立于稍后销毁的卡槽。
	for token: Array in _loops.keys():
		var fx: Variant = _loops[token]
		if is_instance_valid(fx) and fx.card in cards:
			_tail(fx, true)
			_release(fx)
			_loops.erase(token)
	for i: int in range(_bursts.size()-1,-1,-1):
		var fx := _bursts[i]
		if is_instance_valid(fx) and fx.key in [&"glory", &"echo"] and fx.card in cards:
			_release(fx)
			_bursts.remove_at(i)


func _trigger(key: StringName, source: BattleSquadState, target: BattleSquadState, id: StringName) -> void:
	if not enabled or source == null or not is_instance_valid(_layer): return
	var style := Catalog.selected(key)
	if style < 0: return
	var view: CardView
	var pose: Transform2D
	var poses: Dictionary = _departures.get(source.runtime_id, {})
	if key == &"last_wish" and not source.alive and (poses.has(id) or poses.has(&"")):
		pose = poses[id] if poses.has(id) else poses[&""]
	else:
		view = _card(source,id,key == &"echo")
		if not is_instance_valid(view): return
		pose = _pose(view)
	var extra := {}
	if key == &"trade":
		var receiver := _card(target)
		if not is_instance_valid(receiver) or receiver == view: return
		extra.to = pose.affine_inverse() * _pose(receiver).origin
	_burst(key,style,view,pose,extra)


func _burst(key: StringName, style: int, view: CardView, pose: Transform2D, extra: Dictionary) -> void:
	# 同卡多次触发荣耀时复用已挂的红色映射，避免结束时相互覆盖材质。
	if key == &"glory":
		for old: Variant in _bursts:
			if is_instance_valid(old) and old.key == key and old.card == view:
				old.transform = pose
				old.style = style
				old.sample(0.0)
				return
	var fx := Visual.new()
	fx.setup(key,style,view,extra)
	if key == &"echo" and is_instance_valid(view):
		fx.attach()
	else:
		fx.transform = pose
		_layer.add_child(fx)
	fx.sample(0.0)
	_bursts.append(fx)


static func _identity(state: BattleSquadState, data: CardData) -> Array:
	var owner := state.squad_data.get_owned_card(data)
	# 实验室生成的队伍允许没有 OwnedCard；在当前战斗中按小队和成员区分同名卡。
	if owner == null: return [state.side, state.runtime_id, data.get_instance_id()]
	return [state.side, owner.instance_id]


func sync() -> void:
	if not enabled or not is_instance_valid(_controller) or not is_instance_valid(_layer): return
	# 手动关闭或换款时同步撤下旧残笔，避免预览/实战选择已变而旧款仍挂着。
	for i: int in range(_tails.size()-1,-1,-1):
		var fx := _tails[i]
		if not is_instance_valid(fx) or Catalog.selected(fx.key) != fx.style:
			_release(fx)
			_tails.remove_at(i)
	var next := {}
	var sun_active := _controller._has_active_sun_indicator()
	for state: BattleSquadState in _slots:
		var slot := _slots.get(state) as SquadView
		if not is_instance_valid(slot) or slot.is_queued_for_deletion() or not state.alive: continue
		for entry: Dictionary in Status.collect(_controller, state, slot, sun_active):
			var key: StringName = entry.key
			var style := Catalog.selected(key)
			var card: CardView = entry.card
			if style < 0 or not is_instance_valid(card): continue
			if key == &"balance":
				# 记录机制来源，不依赖可能重建的行动卡节点。放逐、禁制和拖起不改变所在排。
				var uid := _identity(state, state.get_effect_source())
				if _rows.get(uid) != entry.front:
					_rows[uid] = entry.front
					_burst(key,style,card,_pose(card),{"front": entry.front})
				continue
			var token := [_identity(state, card.card_data), key, entry.get("region", Rect2()), style]
			next[token] = entry
	# 先撤掉失效的着色，再读取新状态的基础色。
	for token: Array in _loops.keys():
		var old: Variant = _loops[token]
		if next.has(token) and is_instance_valid(old):
			if old.card == next[token].card: continue
			# 重建了卡槽但还是同一实例，续播原时间，避免开场渐变反复重来。
			next[token].elapsed = old.time
		if not next.has(token) and Catalog.selected(token[1]) == token[3]: _tail(old)
		_release(old)
		_loops.erase(token)
	for token: Array in next:
		if is_instance_valid(_loops.get(token)): continue
		var entry: Dictionary = next[token]
		var fx := Visual.new()
		fx.setup(entry.key,token[3],entry.card,entry)
		fx.attach()
		fx.sample(entry.get("elapsed", 0.0))
		_loops[token] = fx


func advance(seconds: float) -> void:
	if not enabled or seconds <= 0: return
	for fx: Variant in _loops.values():
		if is_instance_valid(fx): fx.sample(fx.time + seconds)
	for i: int in range(_bursts.size()-1,-1,-1):
		var fx := _bursts[i]
		if not is_instance_valid(fx) or fx.time + seconds >= Catalog.life(fx.key, fx.style):
			_release(fx)
			_bursts.remove_at(i)
		else:
			fx.sample(fx.time + seconds)

	for i: int in range(_tails.size()-1,-1,-1):
		var fx := _tails[i]
		if not is_instance_valid(fx) or fx.time + seconds >= Catalog.KeywordCels.RELEASE:
			_release(fx)
			_tails.remove_at(i)
		else:
			fx.sample(fx.time + seconds)


func _tail(old: Variant, departing := false) -> void:
	if not is_instance_valid(old) or not Catalog.supports_release(old.style): return
	if not is_instance_valid(old.card) or old.card.is_queued_for_deletion(): return
	var extra: Dictionary = old.ctx.duplicate()
	extra.erase("card")
	extra.pose = Transform2D.IDENTITY
	extra.releasing = true
	extra.source_time = old.time
	extra.departing = departing
	var fx := Visual.new()
	fx.setup(old.key, old.style, null, extra)
	fx.transform = _layer.get_global_transform_with_canvas().affine_inverse() * old.get_global_transform_with_canvas()
	# 耀眼残笔仍在整张卡后；其它状态沿用卡槽相对于画布的实际深度。
	var depth: int = old.z_index
	var parent := old.get_parent() as CanvasItem
	while parent != null and parent != _layer:
		depth += parent.z_index
		parent = parent.get_parent() as CanvasItem
	parent = _layer
	while parent != null:
		depth -= parent.z_index
		parent = parent.get_parent() as CanvasItem
	fx.z_index = clampi(depth,-4096,4096)
	_layer.add_child(fx)
	fx.sample(0.0)
	_tails.append(fx)


func clear(keep_rows := false) -> void:
	for fx: Variant in _loops.values(): _release(fx)
	for fx: Variant in _bursts: _release(fx)
	for fx: Variant in _tails: _release(fx)
	_tails.clear()
	_loops.clear()
	if not keep_rows: _rows.clear()
	_bursts.clear()
	_departures.clear()


static func _release(fx: Variant) -> void:
	if is_instance_valid(fx) and not fx.is_queued_for_deletion(): fx.retire()
