# 局内功能区四图实机验收

入口：[四图对照与原速预览](index.html)。每张截图都来自正式 GameDisplay，保留1280×720正常相机与真实桌面底色；使用独立临时存档和偏好目录。

本次复用 TablePiece 的唯一桌面反投影、相机、灯、深度与可见性同步；ResourceDrawer 的十九格资源棋子、SpellPreparationTray 的三列滚动与底部哨位、原英雄灯条和天赋继续负责原功能。地图装饰由 map_drawer_dressing.gd 挂到当前模型，模型释放时一起释放，没有新视口、持续处理或额外灯光。

新增 map_function_layout.gd 只保存四图的功能区位置及默认排列，并提供 reserved_regions(map_id) 世界像素避让框给地图布景：森林弧形、矿脉横排、墓穴三角、部落斜列。195×189库存、185×357英雄面板、199×208资源抽屉及195×324法术抽屉均保持既有逻辑尺寸。左右抽屉沿用原收放和裁切。英雄罗马柱与仪式底座是同一个面板下的实体，仪式只显示尚未开放状态。

保存仍使用原 tray_positions 和哨位 stock_position / spell_position。新增可选 manual_tray_ids 仅标记玩家已经手摆的日月星，避免地图默认排列覆盖手摆；旧档缺标记时，已知旧默认点可重新排列，其余位置原样保留。地图切换只读 WoodWorld.map_id/map_changed，不改变路线、关卡概率或对局随机数。

主要修改位置：

- scripts/ui/celestial_indicator_controller.gd：四图默认排列、手摆标记、库存板与命中区同步。
- scripts/ui/maze_run_hud.gd：单一英雄／仪式区与四图位置，原经验灯、天赋和提示继续复用。
- scripts/ui/map_function_plinth.gd：功能实体底座复用 TablePiece 挂入真实桌面。
- scripts/ui/map_drawer.gd、resource_drawer.gd、scenes/ui/SpellDrawer.tscn：地图切换后重挂当前抽屉，资源子树由原_mount迁回。
- scripts/ui/map_drawer_dressing.gd：四图真实几何边沿、整面功能底座及既有GLB置物。

验证命令统一使用 python3 tools/run_godot.py，全部结果见 report.json、regressions.json 和 regression-*.log。map_function_areas_test.gd 通过实际鼠标点按／长按验证四图拾取、法术区放置、回收、手摆存读、旧档落点、边界／重叠及不改变路线。其 --capture 参数输出收藏及两侧抽屉截图，--clip 增加原速日夜过渡停留供 Godot --write-movie 录制。

GDScript中值得注意的是：map_drawer._mount 先重建原抽屉再补地图装饰；资源子类在super之前暂时移出ResourcePieces，再挂回新模型，避免切图复制或丢失棋子。地图切换强制重算_last_center，因为继承的TablePiece会跳过未移动的控制节点。self_modulate只隐藏旧指示物占位底图自身，保留同一节点的原生尺寸和子标签、实体挂点。

实体版专项已覆盖两个未手摆哨位连续切图、公共天气材质注册和原生输入。最终检查数与各图实际帧采样见report.json；原速视觉检查见clip-report.json。两个报告分别以真实帧采样和固定帧率录制执行，不混用采样结果。

英雄灯条专项保留原图逐像素标准：2K实机图为2560×1440，每个1280×720逻辑像素对应的全部2×2物理像素必须与原图逐色一致；不通过缩图或修改灯条显示来适配测试。显示壳与六个专项的临时偏好/存档路径均在真实用户配置之外。横梁长反馈与战场隐藏检查已纳入四图专项。

2K英雄灯条专项：58项、0失败，日志 /private/tmp/project-card-cli-q7e5x0h7.log；哨位双输入专项：61项、0失败，日志 /private/tmp/project-card-cli-_yuv4g5b.log。

最终结果：完整四图原生专项173项、0失败（/private/tmp/project-card-cli-kcs7ti02.log），四图视觉与日夜原速专项153项、0失败（/private/tmp/project-card-cli-wugqvdfg.log）。视频为1920×1080、30fps、534帧、17.8秒，保留原速，无加速。720p与2K资源输入均通过；旧六项回归最终状态均为0，额外2K资源结果也列入regressions.json。完整汇总见validation-summary.json。

最终稳定采样共240帧，四图P95分别13.0、18.4、28.4、25.3毫秒，最大32.9毫秒；这是本机短采样，非长时压力测试。手摆指示物从小队归来时若原位已占用，会保留现存手摆物并将归来物放到最近合法空位；隔离专项验证moon=(92,140)、star=(120,140)，见return-occupied.log。

资源原生专项的启动等待已修复为等待现有_view_tween.finished，包括镜头回弹后追加的书本翻开；同时确认openness=1、非animating，及卡片右上角真实悬停命中后才用原鼠标链拖动。没有延长固定等待来掩盖动画/输入问题。
