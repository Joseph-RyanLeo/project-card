extends "res://scripts/ui/table_piece.gd"

## 外观选择只活在当前进程，独立于英雄卡带、存档、天赋和战斗规则。
const PIECES := {
	&"ioann_warden": {"title":"伊奥恩", "node":"Iaon", "scene":preload("res://assets/heroes/iaon/iaon.glb")},
	&"lyste": {"title":"莉丝忒", "node":"Lyste", "scene":preload("res://assets/heroes/lyste/lyste.glb")},
}
const TABLE_SCALE := 1.2 # 仅放大桌上的我方棋子和底座，展台沿用模型原始尺寸
const LIFT := 0.033 # 悬浮最高点偏移，单位米，足尖始终与砖面分开
const CYCLE := 3.6 # 一次完整的上下起伏秒数
static var appearance := &"ioann_warden"


func _ready() -> void:
	add_to_group(&"table_hero_pieces")
	_set_asset()
	super._ready()
	if _table:
		# 关闭开发工具时立即显露换好的棋子，不依赖下一次渲染回调唤醒悬浮。
		visibility_changed.connect(_sync)


func _set_asset() -> void:
	var entry: Dictionary = PIECES[appearance]
	name = entry.node
	asset = entry.scene


func _mount() -> void:
	super._mount()
	_model.scale = Vector3.ONE * TABLE_SCALE
	prepare_figure(_model)


func refresh_appearance() -> void:
	if not is_instance_valid(_model) or name == PIECES[appearance].node: return
	# 换装时可能正在转身，保留当前脚下落点和连续朝向。
	var pose := _model.transform
	_set_asset()
	_mount()
	_model.transform = pose
	_model.visible = is_visible_in_tree()
	_table.render_target_update_mode = SubViewport.UPDATE_ONCE


static func prepare_figure(model: Node3D, sample_scale := 0.0) -> void:
	# 展台和桌面都用微缩模型的线性顶点色转换。只在实例上覆盖，保留 GLB 原材质。
	ResourceCluster.prepare_miniature(model, sample_scale)
	var body := model.find_child("Hover",true,false) as Node3D
	if not body: return
	# 只移动人物根节点。绑定在模型上的 Tween 随换装释放，底座和桌面锚点不动。
	var motion := body.create_tween().set_loops()
	motion.tween_method(_float_body.bind(body,body.position.y),0.0,TAU,CYCLE)


static func _float_body(phase: float, body: Node3D, rest: float) -> void:
	if not body.is_visible_in_tree(): return
	body.position.y = rest + LIFT * sin(phase)
	var view := body.get_viewport() as SubViewport
	if view: view.render_target_update_mode = SubViewport.UPDATE_ONCE
