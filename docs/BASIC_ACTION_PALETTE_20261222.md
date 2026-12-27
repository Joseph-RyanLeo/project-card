# 基础行动如何按牌型染色

[九宫格原速](previews/action_palette_20261222/overview.mp4) · [慢放](previews/action_palette_20261222/slow.mp4) · [后排双色斜击](previews/action_palette_20261222/battle-diagonal-slow.mp4) · [连星实战](previews/action_palette_20261222/straight-slow.mp4) · [调试器](previews/action_palette_20261222/debugger.png)

## 各种牌型

| 牌型 | 发出、飞行和命中用色 |
| --- | --- |
| 混沌或没有成组元素 | 白，暗面保留冷灰层次 |
| 单元素或同源双环 | 火红、水蓝、木绿、光金、暗紫，侧刃用对应的浅色 |
| 双环 | 成组顺序决定主副色。主色走主体，副色沿侧面、刃边与碎片 |
| 三相双鸣 | 三相主色、双鸣副色。即使双鸣在左也保持这个顺序 |
| 连星 | 按每一发的可见符文顺序连续变色，支持任意起点与顺逆序。命中及余辉保留末色 |

五种基础行动的第 04 款都适用，包括短距离的自疗和自防。水扩散、火灼烧、木穿刺、光折射、暗连击用本元素色。旧画稿和原有独立样式保留自己的着色方式。

## 为什么逐发记录

[控制器](../scripts/battle/battle_controller.gd)在 `_make_value_event()` 里将当次行动已有的 RunePatternResult 交给[统一色板](../scripts/battle/battle_action_palette.gd)。色板从 BattleElementResolver 读已成组的元素，或在连星时复制 `visible_runes` 对应的色序。事件持有一份颜色快照，因此发射后来源退场、符文变化、同屏其他发射都不会更改本次用色。取色不参与选敌、伤害或随机数推进。

Main 和 BattleLab 共用 `for_event()`。Flight 按当前战斗秒与实际命中延迟，驱动出手、光带、短闪及余辉。潮刃的 ShaderMaterial 用 `duplicate(false)` 逐发复制，Shader 程序与网格共享，各发材质参数独立。亮锋与暗背分配副色，刀腹保留主色，原始明暗网点随同一色板映射。四款新行动按笔画截面分色，发力处先亮，收尾再拆开。

## 预览和测试

第 04 款的染色菜单提供 11 个固定示例。更换示例保留时间轴位置，不写选款，也不会改实战符文。舞台中的卡牌用于看构图，菜单显示本次试色所用的牌型。实战使用小队可见槽位。

```sh
python3 tools/run_godot.py --check-errors -- --script res://tests/basic_action_palette_test.gd
python3 tools/run_godot.py --check-errors -- --script res://tests/stage_8_element_layered_resolution_test.gd
python3 tools/run_godot.py --check-errors -- --fixed-fps 60 --script res://tools/preview_action_palette.gd
python3 tools/run_godot.py --check-errors -- --fixed-fps 60 --script res://tools/preview_action_palette_battle.gd -- melee dual diagonal
python3 tools/run_godot.py --check-errors -- --fixed-fps 60 --script res://tools/preview_action_palette_battle.gd -- heal reverse self
```

实战采集入口的第一个参数选 `melee / ranged / magic / heal / defense`，第二个参数选 `natural / chaos / dual / straight / reverse / fire`，可追加 `diagonal` 或 `self`。脚本先排好阵容，再按可见槽位设置测试符文，逐帧检查光带主色与发射快照。见[七组实战记录](previews/action_palette_20261222/results.json)和[实战画廊](previews/cel_vfx_20261222/index.html#4-0)。

正式运行无需额外依赖。已在本机窗口验证短程、自目标、后排同列、遮挡斜击与多发材质隔离，未在低端设备做高并发压力测试。
