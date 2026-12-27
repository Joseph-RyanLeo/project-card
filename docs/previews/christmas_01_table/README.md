# 01 公共桌面集成与统一预览

本轮在主工作区增量修改，不改路线概率、玩法与存档结构。地图专用脚本由 06～09 维护；四图交齐后，公共层已改为明确的 `preload` 正式引用，随场景检查和导出，缺失脚本不会再静默回退。

## 对接接口

- `lighting.set_period(period, animate, map_id)`：保留原签名。0/1/2/3 为上午/中午/下午/晚上，夜晚到上午经过 3→4→0。
- `lighting.map_id` 与 `map_changed(map_id)`：02 读取当前正式桌面地图。未知地图回退矿脉；`bone_tribe` 只作为视觉和编辑预览键，不进入路线。
- `lighting.set_weather_preview(index)`：0 自动，后续按任务约定的英文天气顺序。选天气只更新同一个地图节点，不改布局、时钟或对局 RNG。
- 地图脚本挂在真实 `WoodWorld/Table` 下，已有相机、Oak、主光和两处英雄火光均保留。地图收到 `set_atmosphere(phase, weather, seconds)`，时钟由公共层推进，不要另起计时器。
- `lighting.style_table_model(model)`：公共家具表面登记接口；保留模型、尺寸、木纹和顶点色，按地图切换表面纹理。公共桌布、战场盒、软垫、托盘与通用抽屉已通过既有挂载入口登记。
- `lighting.register_atmosphere_view(control)`：独立可见托盘登记其可见性。编辑器可以隐藏灯光 TextureRect，同时由屏内托盘唤醒唯一时钟。已由 `table_tray.setup` 自动调用。

公共层在带 Oak 的场景中挂载整桌地图，无 Oak 的容器只提供灯光。布景编辑器使用独立的 `WoodWorld`，让事件托盘和全桌预览共用同一个时钟。打开「全桌实景」时桌面视口为 1280×1240，关闭后降到 128×124，事件托盘保持原精度。森林的 `view.weather_mode` 仍转发天气选择。测试推进 `stage.lighting._process` 后再刷新 view。

森林自动细雨的 48 秒曲线保留在公共灯光，`forest_rain` / `forest_clearing` 和 `woodland_time` 同时供事件槽底、树冠、软茎和整桌地图使用，不因打开详情或切换天气而重复计时。

## 重复验收

```sh
python3 tools/run_godot.py --check-errors -- --headless --script res://tests/table_atmosphere_test.gd
python3 tools/run_godot.py --check-errors -- --script res://tools/preview_table_maps.gd -- --matrix
python3 tools/run_godot.py --check-errors -- --script res://tools/preview_table_maps.gd -- --hold --map=bone_tribe --period=3 --weather=2
```

预览入口复用正式 `GameDisplay` / `Main`、正常 1280×720 镜头、真实棋盘与卡牌，独立临时存档目录为 `/private/tmp/project-card-table-preview-<PID>`，不写真实档位或本机偏好。夹具调用正式 `start_battle(..., false)`，双方进入真实参战状态，战斗数值时间停留在开场，地图天气继续原速运行。只在夹具移开说明板、隐藏通知父层，不改教程或剧情。工具条可直接切四图、时段、天气、收藏视角和独立事件托盘。截图会暂时隐藏工具条。`--output=/绝对路径` 可另存结果，`--matrix --clip` 每个时段停留一秒供 Godot `--write-movie` 录制原速动态。时段对比固定正常天气，另组画面单独核对天气。

`switch-report.json` 记录地图实际挂入情况、双方参战数量、时段、天气、可见时间和命中的事件布景池，并核对连续切图不改变本局状态（包括 RNG）。`--benchmark` 排除切图构建、首次编译和截图写盘后，采集真实帧间隔的中位数、95 分位和最大值；截图瞬间的 `process_ms` 不能当作稳定帧率结论。报告附地图脚本哈希，文件在截图期间更新会要求重新拍摄。

主图中，桌旗在棋盘侧边让出完整地貌，避免斜纹切断河流；森林溪流叶脉、矿轨和蓝色矿纹、冥河霜晶、成对骨节与细刮痕延伸到公共毡面及棋盘边沿，中央读牌区保留原底色。表面用原网格的局部 AABB 边界定位嵌纹，不改用户素材或显示尺寸。

事件托盘额外预览按当前所选地图的 `battle/<地图>/1` 显示键选取布景，不复用固定矿脉对局的说明文字。正式流程仍由 `Decor.current(run, tutorial)` 传入当前路线地图，没有发现正式切层误残留矿脉上下文。当前正式配置含森林、矿脉地图池；墓穴和部落仍会按现有规则命中全局池，这属于 03 配置范围，报告会明确记为 `global`，公共层不擅自编造对应布局。

## 实现与验证记录

复用了原 `set_period`、`light_updated`、接触投影、同一三维世界与事件托盘森林天气。新增公共地图容器、时钟以及地图表面着色器，是因为旧灯光表只支持三图调色，不能承载四图整桌地貌与独立天气。

`short_maze_controller.gd` 将仅更新数值的 `_sync_status` 从路线时段同步中分出。战斗的 `update_battle_display` 复用前者，不再经由 HUD 每次刷新把预览推回正式路线地图；正常阶段变化、读档和新局继续经过原 `_update_status` / `set_period`。这也避免了地图信号→侧区重排→战斗 HUD→路线地图的重入覆盖。

最终结果：公共隔离测试 85 项通过；原灯光、旧档和托盘流程回归 21 项通过；真实参战矩阵及独立录像均为 37 个画面位、0 个错误。16 张正常天气时段图、13 张天气图、4 张收藏侧、4 张事件托盘均保留 7 个真实参战单位。正式矩阵与录像的四张地图脚本哈希一致，也与最终文件逐一核对一致。项目 lint 通过。图形矩阵和录像日志没有脚本或渲染错误。

从 [review.html](review.html) 查看全部图片、[原速视频](table-atmosphere-1x.mp4) 和 [切换报告](switch-report.json)。视频为 1280×720、30 FPS、34.4 秒，去掉启动部分，保持 Godot 固定 30 FPS 的 1 倍可见时间；录像包含正常 CRT 呈现，PNG 是显示壳内部视口的原生像素。错误命名的旧图片已清除；`rejected-context-reset-report.json` 仅保留被撤回轮次的诊断，不由验收页读取。

稳定动态采样（720p，排除切图构建、首次编译和截图写盘）：

| 地图与天气 | 中位帧间隔 | 95 分位 | 最大 |
| --- | ---: | ---: | ---: |
| 森林细雨 | 8.34 ms | 11.45 ms | 12.18 ms |
| 矿脉地震 | 8.80 ms | 12.22 ms | 16.58 ms |
| 墓穴幽灵 | 9.77 ms | 25.74 ms | 32.56 ms |
| 部落血雨 | 9.28 ms | 28.59 ms | 33.45 ms |

墓穴与部落重天气仍有约 33 毫秒的较长帧，不能据此宣称全程 60 FPS。`table_lighting_test.gd` 断言全部通过，但 headless 退出仍报告 2 个 ObjectDB 对象和 1 个资源未释放；公共隔离测试和图形矩阵未出现该提示。该完整 UI 退出链未在本模块进一步扩大修改，详见 [lighting-regression.log](lighting-regression.log)。

已核对[布景编辑器的实景预览](../editor_03_20261226/README.md)。`event_decor_workflow_03_test.gd` 检查了四图的 Oak、独立天气和地图节点，并验证切图、切时段及天气时保留摆件实例、布局和撤销历史。

主要修改位置：`scripts/ui/table_lighting.gd`（四图引用、时钟、天气、公共家具登记），`table_piece.gd` / `table_tray.gd`（复用原模型挂载入口），`event_decor_view.gd`（森林天气转发，移除重复计时），`shaders/table_map_surface.gdshader*` / `runner.gdshader` / `tray_shadow.gdshader` / `tabletop_toy.gdshader`（边缘嵌纹、桌旗让出侧边地貌、地图夜间补光），`scripts/flow/short_maze_controller.gd`（分离战斗数值刷新与路线时段同步），`tools/preview_table_maps.gd`（可重复正式验收夹具）。专有地图脚本、侧区布局、编辑器数据、关键词未由 01 修改。

不直观写法：家具登记用 `WeakRef`，旧模型释放后不会被材质表强持有；网格 AABB 只用于定位嵌纹边带，不改模型尺度；夜晚到上午用 3→4 的连续相位后取模回 0。
