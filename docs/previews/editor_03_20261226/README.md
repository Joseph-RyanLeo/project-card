# 事件板布景编辑器 03 验收

本目录来自 Godot 正式渲染器的独立编辑器实例。布局仅写 `/private/tmp/event-decor-03-<进程号>.json`；不读取本机布景，不启动正式对局，不修改真实存档或显示偏好。截图保留项目实际底色与原事件板镜头。全桌窗口引用带 Oak 的 WoodWorld 纹理，使用正式桌面相机。

- [原速编辑流程](workflow.mp4)（18.9 秒，1920×1080 / 30 FPS，无声）：调色板选物、三次连续摆放、空白框选、整体移动、撤销重做、Shift 增减选择、批量缩放旋转与复制删除、素材拖放、四图天气预览、保存后从文件重载。录像指针是测试输入位置的可见标记。
- [连续布置](01-place.png)、[多选批量调整](02-multi.png)、[素材拖放](03-drag.png)、[保存](04-save.png)、[重载](05-reload.png)。

| 地图 | 事件板编辑画面 | 同一独立灯光的全桌实景 |
| --- | --- | --- |
| 灵染之森 | [画布](map-spirit_stained_forest.png) | [全桌](world-spirit_stained_forest.png) |
| 扭曲矿脉 | [画布](map-twisted_vein.png) | [全桌](world-twisted_vein.png) |
| 冥河墓穴 | [画布](map-styx_tomb.png) | [全桌](world-styx_tomb.png) |
| 嚼骨部落 | [画布](map-bone_tribe.png) | [全桌](world-bone_tribe.png) |

编辑截图故意保留同一套摆件，验证切图、天气与时段不会重抽或修改布局。嚼骨部落增加编辑器地图池键，不增加游戏关卡。

独立输入专项使用 [event_decor_workflow_03_test.gd](../../../tests/event_decor_workflow_03_test.gd)，旧完整集成回归使用 [event_decor_editor_test.gd](../../../tests/event_decor_editor_test.gd)。执行均通过项目统一入口：

```sh
python3 tools/run_godot.py --check-errors -- --headless --script res://tests/event_decor_workflow_03_test.gd
python3 tools/run_godot.py --check-errors -- --headless --script res://tests/event_decor_editor_test.gd
python3 tools/run_godot.py --check-errors -- --audio-driver Dummy --write-movie /private/tmp/event-decor-03-workflow.avi --fixed-fps 30 --script res://tests/event_decor_workflow_03_test.gd -- --demo
```

录像以引擎固定 30 FPS 的原始时间轴录制后无声编码，不加速。全桌弹窗关闭时底图降采样，事件板托盘与摆件仍使用原精度。连续摆放只追加实例，每次整体拖动只记一次撤销。

最终输入专项已通过 **82 项断言，0 失败**，日志 `/private/tmp/project-card-cli-53ea_hhd.log`。

原有完整集成回归已通过 **2586 项断言，0 失败**，日志 `/private/tmp/project-card-cli-4oqz83nj.log`。无头模式仍会输出项目现有的 Godot shader-compiler custom-samplers 和 macOS CA 读取提示；没有脚本错误或资源导入失败。

具体操作与职责见 [编辑器说明](../../EVENT_DECOR_EDITOR.md)。

实现仍沿用 `EventDecorEditor.tscn → event_decor_editor.gd → event_decor_stage.gd → event_decor_view.gd / event_decor.gd`：

- [编辑器](../../../scripts/tools/event_decor_editor.gd)沿用原布局管理、导入导出与概率行，增加工具状态、内部剪贴板和多选历史。
- [舞台](../../../scripts/tools/event_decor_stage.gd)沿用真实三角网格射线命中，增加选择集合、框选和半透明笔刷；整组移动先求共同吸附位移，再统一限界。
- [数据](../../../scripts/data/event_decor.gd)继续使用版本 1 的 `groups / layouts / props`。新预览表与正式 `MAPS / days()` 分离，只允许新增地图池键，拒绝新增嚼骨关卡键。

GDScript 的数组和字典按引用共享，因此舞台 `props` 始终绑定当前布局；历史使用原有的深拷贝，在重新绑定布局后恢复选择索引。类型数组通过 `assign()` 接收条件生成的空数组，避免普通 `Array` 赋给 `Array[int]` 的运行时类型错误。预览字段和剪贴板都不写入 JSON。

录制包含 PNG 截帧和视频编码开销，使用固定 30 FPS 的实机渲染时间轴；导出耗时不作为目标设备的实时帧率结论。当前无未解决的编辑器功能问题。
