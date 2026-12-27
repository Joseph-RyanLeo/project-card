# 五种基础行动的正式三维表现

[逐项试播和慢放](previews/cel_vfx_20261222/index.html) · [五种行动分帧](previews/cel_vfx_20261222/actions.png) · [九宫格染色](previews/action_palette_20261222/slow.mp4) · [后排直击与遮挡斜击](previews/cel_vfx_20261222/index.html#4-0)

在「攻击特效调试器 → 手绘特效 → 基础行动」选择第 04 款。无手选时使用正式款。按「应用当前款」只会保存当前类别。「全用新版」会同时启用五种基础行动、五种派生和十五个关键词的正式款。更多选款和触发时机见[调试器指南](ATTACK_EFFECT_LAB_GUIDE.md)。

| 行动 | 出手 | 命中 |
| --- | --- | --- |
| 潮刃 3D | 保留原有立体月牙和翻腕，前锋从破口拉出细线 | 光带收回，留下四尖短闪和方粒 |
| 弦羽 3D | 不对称的反曲弓回弹，一支带双侧箭镞的光箭离弦 | 细长穿刺，羽闪沿来路翻折 |
| 卷咒 3D | 两条咒页在近、远面翻卷，卷心留空 | 三道长度不同的星裂错开出现 |
| 生芽 3D | 根部留在卡心，四片叶从窄芽向外舒展 | 三瓣小芽上抬、分离 |
| 扣盾 3D | 两块弯盾先落肩缘，再合拢盾脊，盾尖始终朝下 | 两条光棱沿来路卸力，中心留空 |

## 从发射到回收

正式 Main 和战斗实验室收到 BattleController 的发射事件，BattleAttackTrailRenderer 将路径、命中时间、款式、颜色交给 [Flight](../scripts/battle/hand_drawn/flight.gd)。手绘调试器也直接采样同一对象。运动沿用灵魂光带与原 Tween，暂停和倍速统一按战斗秒推进，每次主行动仍只结算一次主命中。

近战复用 `tide.glb`。其余四套在 [Basic](../scripts/battle/hand_drawn/basic_action_3d.gd) 生成局部曲面，给笔画提供厚度、转面、前后遮挡与真实断口。每一阶段按归一化时间索引 48 个姿势，相同姿势的网格跨实例复用。断口去掉连接面，留下的片段沿切线前移。发出与命中共享光带的透明正交视口。光带先熄灭，新四款的局部命中形态在命中后 0.24 战斗秒内收完。

[着色器](../shaders/basic_action_3d.gdshader)用 UV 记录截面横坐标和笔画类别，UV2 记录从笔根到笔尖的位置和姿势时间。亮芯先于形体消退。原事件网点用于明暗、方粒与末段余辉，轮廓和运动保持平滑。主副色的来源、连星与旧画稿行为见[元素染色说明](BASIC_ACTION_PALETTE_20261222.md)。

## 复现

从项目根目录运行。实机脚本启动 Main，使用临时存档，保留正常选目标和结算。治疗场景预置受伤状态。设置环境变量 `CARD_PREVIEW_DIR` 可以指定分帧输出目录，默认在系统临时目录。验收在隔离的 Godot 用户目录完成。

```sh
python3 tools/run_godot.py --check-errors -- --script res://tests/hand_drawn_flight_test.gd
python3 tools/run_godot.py --check-errors -- --script res://tests/attack_effect_lab_test.gd
python3 tools/run_godot.py --check-errors -- --script res://tools/preview_basic_actions.gd -- melee_attack magic_attack rush
python3 tools/run_godot.py --check-errors -- --fixed-fps 60 --script res://tools/preview_action_palette.gd -- basic
python3 tools/run_godot.py --check-errors -- --fixed-fps 60 --script res://tools/preview_action_palette_battle.gd -- ranged natural diagonal
python3 tools/run_godot.py --check-errors -- --fixed-fps 60 --script res://tools/preview_hand_drawn_battle.gd -- latest
```

[四款动作原速](previews/basic_actions_20261222/actions-1x.mp4) · [三分之一速](previews/basic_actions_20261222/actions-slow.mp4) · [远程斜击](previews/basic_actions_20261222/ranged-diagonal-slow.mp4) · [友军治疗](previews/basic_actions_20261222/heal-straight-1x.mp4) · [自防](previews/basic_actions_20261222/defense-self-1x.mp4) · [八组目标与命中记录](previews/basic_actions_20261222/results.json)

验证使用 Godot 4.8 Compatibility 和 Apple M4。低端设备的大量并发性能尚未实测。
