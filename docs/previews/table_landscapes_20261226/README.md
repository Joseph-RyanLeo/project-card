# 迷宫牌 · 四张桌布及性能回测

[昼夜全景](index.html)　·　[30 秒实机演示](four-maps.mp4)

全景直接取自 WoodWorld 的 1280 × 1240 桌面视口，隐藏上方棋盘与收藏册，方便沿河道和轨道检查标注。录像使用 GameDisplay 的 1280 × 720 内部画面，24 帧每秒，无声。七张参战卡停在开场，布景时间正常推进。每段从事件桌入夜，随后展开备战和战斗抽屉，再移到收藏册。录像用于看动作，性能数据来自单独的不锁帧运行。

| 起点 | 地图 | 可核对的画面 |
|---|---|---|
| 0 秒 | 灵染之森 | 右上瀑布接弯溪，花瓣和叶子漂向左下。两岸芦苇随风摆动，抽屉经过的部分倒伏。草地、蘑菇、苔石与下方两棵树分开布置。 |
| 7.5 秒 | 扭曲矿脉 | 伸出裂隙的手臂分别舞动并随抽屉倒下。夜里裂口和矿物发光，弯轨延伸到收藏册左下的断口。 |
| 15 秒 | 冥河墓穴 | 宽河从右上流向左下，白天漂花，夜里浮颅破水。左上与左下结冰，右下红花与白骨散落在石砖和木板上。 |
| 22.5 秒 | 嚼骨部落 | 右上骨坑有下沉的坑壁。左侧泥潭的油膜反光、气泡破裂和波纹随时间变化，收藏册左右各有一座火盆。 |

树与火盆按收藏视角下沿调整了落点，维持现有素材比例、相机和操作区尺寸。沿用部落只供桌面预览的设置，未改普通路线抽取、牌数值或存档格式。

## 接入与交互

- 正式入口为 `scenes/GameDisplay.tscn`。主场景的 `WorldContent/WoodWorld/Table` 共用相机、Oak、主光、火把和天气时钟。`scripts/ui/table_lighting.gd` 通过 `MAP_SCRIPTS` 挂载 `scripts/ui/table_maps/` 下对应地图。已有模型和材质用于布景，新增网格表达标注中的弯曲岸线、裂口与坑壁。重复物件用 MultiMesh 合批。
- `scripts/main.gd` 的 `_refresh_side_trays()` 处理对局阶段。选路、事件、商店和领战利品收起四处抽屉，正式备战展开双方资源与我方法术，开战再展开敌方法术。补给先行的法术拖入教学会临时展开左下抽屉。收起开始便取消悬停和放置命中。
- 原有滑动补间驱动实际坐标。`bind_drawer()` 以 `inverse_lerp` 把滑动距离换成展开比例，四个分量按左上资源、左下法术、右上法术、右下资源排列。这样在半开时反向或换图，布景也保留当前位置。动画结束时通知一次最终位置，避免亚像素变化被合并。
- `atmosphere_updated` 负责布景的时钟，稳定日照不会反复要求整套卡面和家具刷新灯光。兼容渲染器要等到材质真正绘制时才编译部分灯光组合。`table_atmosphere.gd` 首次装入每张图时用 32 × 32 临时视口绘制这些组合，完成后释放。隐藏的浮颅和降雨没有有效实例坐标，临时批次在桌心和灯下各画一个样本。
- 战斗沿用原有目标、邻位、耀眼和符文判定，减少同轮重复扫描，跳过空槽与已消耗的强化。手绘笔触共用截面顶点与索引，按深度调用原生数组排序，保留原来的遮挡、网点与动作时序。

## 实测

Apple M4，Godot 4.8 Compatibility，窗口实测关闭垂直同步。下表为毫秒，越低越好。P95 表示 95% 的采样帧耗时不超过该值。界面有两次最终回放，列出范围。各次调度与天气出现时间有差异。

| 场景与指标 | 修改前 | 修改后 |
|---|---:|---:|
| 1080p 矿洞首次强制起雾 | 94.1 | 4.7–5.1 |
| 1080p 矿洞由上午直接切至夜晚 | 754.4 | 97.0–103.6 |
| 1080p 收藏 72 张卡，空闲 P95 | 13.9 | 4.7 |
| 1080p 拖动装备，最长一帧 | 104.7 | 7.9–22.1 |
| 1080p 拖动随从，P95 | 18.0 | 18.8–22.0 |
| 1080p 打开商店到首帧，中位数 | 37.7 | 21.5–30.0 |
| 1080p 翻页输入到首帧，中位数 | 28.2 | 41.2–53.1 |
| 2K 三倍速，密集弹道，中位数 / P95 | 55.9 / 186.0 | 37.4 / 111.5 |
| 2K 三倍速，弹道加换位，中位数 / P95 | 57.1 / 160.3 | 40.1 / 112.1 |

拖动回放每轮都是 633 个装备移动采样，修改后可能在自动起雾前结束，故另开进程单测首次天气。矿洞直接切夜的数值用于测冷切换。按正常时序从中午推进到黄昏、夜晚、日出，矿洞首次黄昏和入夜最慢帧约 93 和 73 毫秒，其余三图各段均在 23 毫秒以内。预绘增加了加载时间，界面探针启动前三帧合计由约 2.39 秒变为 3.73–3.77 秒。翻页响应和随从拖动仍有波动，密集战斗也未达到稳定 60 帧。

四图固定七张参战卡，预热后每图连续采样 1.5 秒。这里的帧间隔包含没有重画三维桌面的帧，地图时钟仍是每秒 24 次。结果不代表实战推进中的帧率。

| 地图天气 | P95 前 → 后 | 修改后最长一帧 |
|---|---:|---:|
| 森林细雨 | 8.25 → 2.86 | 10.82 |
| 矿洞地震 | 9.21 → 2.98 | 8.44 |
| 墓穴幽灵 | 18.78 → 3.22 | 7.73 |
| 部落血雨 | 17.36 → 1.85 | 9.20 |

## 回归与复现

- 正式显示场景 41 张截图覆盖 16 个时段画面、13 个天气画面和每图各一张收藏、事件、备战。相机、存档状态和随机状态一致。公共桌面 545 项、抽屉 291 项、灯光 23 项、资源鼠标操作 50 项、法术检视 30 项、教程 88 项、手绘弹道 388 项通过。
- 四图专项图形测试分别通过 56、38、147、384 项检查。战斗每组 28 张随从，固定输入 240 帧，规则、完整时间轴、随机终态和最终阵容逐项相同。五种手绘效果逐像素对照 24 帧，无差异。
- 项目 lint 和 Git 空白检查通过。无窗口模式仍出现采样器与系统证书诊断，部分性能探针退出时还有资源释放提示。

在项目根目录运行以下命令。第一条可直接手动预览部落，其他命令使用独立测试数据。首次天气和连续昼夜各启动一个进程，以免已编译的材质影响对照。

```sh
python3 tools/run_godot.py --check-errors -- --script res://tools/preview_table_maps.gd -- --hold --map=bone_tribe --output=/private/tmp/maze-table-review
python3 tools/run_godot.py --check-errors -- --audio-driver Dummy --disable-vsync --script res://tools/preview_table_maps.gd -- --matrix --benchmark --output=/private/tmp/maze-table-matrix
python3 tools/run_godot.py --check-errors -- --audio-driver Dummy --disable-vsync --script res://tests/performance/table_transition_probe.gd
python3 tools/run_godot.py --check-errors -- --audio-driver Dummy --disable-vsync --script res://tests/performance/table_transition_probe.gd -- --twilight
python3 tools/run_godot.py --check-errors -- --audio-driver Dummy --disable-vsync --script res://tests/performance/ui_performance_probe.gd -- --resource-fixture --output=/private/tmp/maze-table-ui.json --save=/private/tmp/maze-table-save.json
python3 tools/run_godot.py --check-errors -- --audio-driver Dummy --disable-vsync --script res://tests/performance/battle_load_probe.gd -- --2k --speed=3 --output=/private/tmp/maze-table-battle.json
```
