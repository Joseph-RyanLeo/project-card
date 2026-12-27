# 事件板少量装饰

在 [正式布景表](../../../data/events/board_decor.json) 追加四个缺失地图池，使用项目已有模型和事件板渲染链。森林、矿脉原手摆已经较满，本次不追加、不移动，也不调整其概率。关卡与商店玩法保持不变。

| 分组 | 布景 | 件数 | 构图 |
| --- | --- | ---: | --- |
| `map/styx_tomb` | 碑灯与彼岸花 | 5 | 左侧墓碑、霜骨与花，右侧烛台、碎瓮；中央牌堆留白 |
| `detail/map/styx_tomb` | 纸边的守陵灯 | 3 | 左侧烛台与花，牌下遗骨；整张说明纸留白 |
| `map/bone_tribe` | 牙骨与余烬 | 5 | 左侧图腾、兽骨与号角，右侧骨火与战鼓；中央牌堆留白 |
| `detail/map/bone_tribe` | 图腾旁的骨火 | 3 | 左侧图腾与骨火，牌下号角；整张说明纸留白 |

新增池各一套、权重 100%。原 21 组全部数据及其原有 JSON 字节不变，校验记录见 [data-preservation.json](data-preservation.json)。本次共增加 16 件，不建立骨部落路线。

## 正常机位实机截图

截图来自正式 `GameDisplay → EventCardTable → EventMine`，采用正常相机、真实事件牌堆和白骨塔牌面/文案。测试只在进程内加载随包布景，存档与偏好使用独立临时目录，没有写入用户配置。说明页按钮仅在夹具中响应点击，不提交事件结果。

| 页面 | 上午 | 夜间 |
| --- | --- | --- |
| 冥河墓穴抽牌 | [截图](styx_tomb-draw-morning.png) | [截图](styx_tomb-draw-night.png) |
| 冥河墓穴详情 | [截图](styx_tomb-detail-morning.png) | [截图](styx_tomb-detail-night.png) |
| 嚼骨部落抽牌 | [截图](bone_tribe-draw-morning.png) | [截图](bone_tribe-draw-night.png) |
| 嚼骨部落详情 | [截图](bone_tribe-detail-morning.png) | [截图](bone_tribe-detail-night.png) |

既有满景原样对照：[灵染之森](spirit_stained_forest-draw-morning.png)、[扭曲矿脉](twisted_vein-draw-morning.png)。[竖屏实机视频](../atmosphere_final/phone.mp4) 每张地图开头展示抽牌页。

## 兼容与验证

复用 `EventDecor.active()/pick()` 的原有整表选择及两级池抽取逻辑，未增加运行时默认覆盖。有效 `user://board_decor.json` 仍整份优先；其中没配置新地图池时，继续在本机表内按原规则回退。空 `groups`、权重 100% 且 `props:[]` 的自定义空布局继续保持原义，不自动补景、不自动回写。本机若已有旧表，这次随包新增不会替换其手摆。

[短测试](../../../tests/atmosphere_event_test.gd) **92 项检查、0 失败**；实际投影包围框避开牌堆、完整牌面、整张纸面和顶栏，真实鼠标核对牌堆命中及详情选项，校验布局稳定、用户空布局/回退、地图类型与玩法/RNG 不变。[verification.json](verification.json) 保存每件摆件的投影包围框。原完整布景测试的正式布景计数同步增加四套。

```sh
python3 tools/run_godot.py --check-errors -- --headless --script res://tests/atmosphere_event_test.gd -- --matrix
python3 tools/run_godot.py --check-errors -- --audio-driver Dummy --script res://tests/atmosphere_event_test.gd -- --matrix --capture
```

复测使用正式 GameDisplay 和独立临时存档。预览提前停止背景音乐，退出时未再报告音频流占用。
