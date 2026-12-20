extends Control

signal return_requested
signal purchase_requested(id: String)
signal skip_requested

const Style = preload("res://scripts/ui/menu_style.gd")
var progress: ProfileProgress
var task_id: String
var _body: VBoxContainer
var _balance: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Style.make_theme()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.64) # 任务详情打开时货架仍可辨认
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var panel := Panel.new()
	panel.position = Vector2(303, 85) # 任务详情盖在中间，右侧货架仍露出
	panel.size = Vector2(674, 550) # 详情及返回按钮所在的面板大小
	panel.add_theme_stylebox_override("panel", Style.panel(Color("222030"), Color("b08458")))
	add_child(panel)
	_balance = Label.new()
	_balance.position = Vector2(31, 24) # 余额在详情面板上方
	panel.add_child(_balance)
	var scroll := ScrollContainer.new()
	scroll.name = "TaskDetailScroll"
	scroll.position = Vector2(31, 71) # 长篇任务说明的滚动区起点
	scroll.size = Vector2(610, 403) # 详情滚动区宽高
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 14) # 任务说明各段间距
	scroll.add_child(_body)
	var back := Style.button(panel, "返回", "TaskShopBackButton", return_requested.emit)
	back.custom_minimum_size = Vector2(144, 40) # 关闭任务详情的按钮大小
	back.position = Vector2(31, 488) # 返回按钮与滚动区之间留白
	refresh()


func refresh() -> void:
	_balance.text = "声望余额 %d" % int(progress.profile.points)
	show_detail(task_id)


func _text(value: String) -> void:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_child(label)


func show_detail(id: String) -> void:
	if not TaskCatalog.available(progress, id): return
	task_id = id
	for child: Node in _body.get_children(): child.free()
	var task := TaskCatalog.get_task(id)
	var source: Dictionary = task.source
	_text("%s · %s\n%s" % [task.code, source["名称"], source["任务介绍"]])
	_text("目标：%s\n永久奖励：%s\n资格价格：%d声望\n试用物资与进程：\n%s" % [source["目标"], source["永久奖励"], int(task.price), TaskCatalog.progress_text(id)])
	var state: Dictionary = progress.profile.tasks.get(id, {})
	if not state.get("purchased", false):
		var buy := Style.button(_body, "购买资格 · %d声望" % int(task.price), "PurchaseTaskButton", _confirm_purchase.bind(id))
		buy.disabled = progress.profile.points < int(task.price)
		if progress.profile.points < int(task.price): _text("声望不足；完成迷宫可获得声望。")
	elif state.get("completed", false): _text("已完成，永久奖励将在后续新局启用。")
	else: _text("已拥有资格，失败后可免费重试；在开局前选择携带。")
	if id == "tutorial" and not state.get("completed", false) and progress.profile.tutorial.skip_eligible_at_creation:
		Style.button(_body, "整项跳过教程…", "SkipTutorialButton", _confirm_skip)


func _confirm_purchase(id: String) -> void:
	var task := TaskCatalog.get_task(id)
	var dialog := ConfirmationDialog.new()
	dialog.name = "TaskPurchaseConfirmation"
	dialog.title = "确认购买任务资格"
	dialog.dialog_text = "%s\n花费%d声望购买一次挑战资格，失败可免费重试。\n购买后可将任务卡带拖入对应插槽。" % [task.source["名称"], int(task.price)]
	dialog.ok_button_text = "确认购买"
	dialog.cancel_button_text = "取消"
	add_child(dialog)
	dialog.confirmed.connect(func(): purchase_requested.emit(id); dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	Style.popup_for_display(dialog, Vector2i(680, 240)) # 购买确认弹窗尺寸


func _confirm_skip() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "跳过教程"
	dialog.ok_button_text = "确认跳过"
	dialog.cancel_button_text = "返回"
	dialog.dialog_text = "本档将开放第一层与刮刀，并获得一次1000引导声望。\n跳过不算实际通关，不发正常通关声望，也不进入选卡。"
	add_child(dialog)
	dialog.confirmed.connect(func(): skip_requested.emit(); dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	Style.popup_for_display(dialog, Vector2i(680, 230)) # 教程跳过确认尺寸
