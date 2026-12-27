# 灵染之森整桌布景

本目录只属于任务 06。正式入口为 `scripts/ui/table_maps/spirit_stained_forest.gd`，由 01 挂在真实 `WoodWorld/Table` 下；不改玩法、路线概率、存档、共享模型或其尺寸。

- `set_atmosphere(phase, weather, seconds)`：phase 0/1/2/3 是上午、中午、下午、夜晚，支持小数与 3→4→0。weather 仅 clear/rain/sunbreak，seconds 为公共可见秒数。节点自己没有 `_process`。
- 复用 woodland 资源库中的团状树冠、灵柳、藏火古树、苔岩、菌木、蓝菇、蕨与叶草；复用 `woodland_inlay.Relief`、七边石苔网格、已有风场与水光／雨滴环算法。独立材质适配真实 3D 灯与深度缓冲，不使用托盘的双倍采样光照编码。
- 主河沿左岸，右岸窄溪；中央不另复制事件小溪。地面是低起伏的腐殖土、苔斑、湿岸石，不是整块草皮。树群与低层点景绕开两位英雄、左右抽屉和资源板。
- 收藏区直接复用 `map_function_layout.reserved_regions("spirit_stained_forest")`。高摆件按真实相机投影后的完整包围盒避让两个实体托盘，不只检查树根；两框内不放幽魂、雾和雨丝。英雄外侧不添高物件。收藏只在棋盘与书脊之间的真实空隙留一条细支流，不覆盖指示物或仪式盘。
- 上午青绿雾最浓，中午最亮、蓝绿染色最弱，下午偏青蓝；夜间有 5 个闭合圆头、褶裙实体的原创幽魂缓慢漂移。细雨用一批真实 3D 雨丝及水面雨环，雨后只有局部光斑与湿润反射。

高度核查：Oak 顶面约 0.17 米，原斜纹桌布顶面为 0.22 米。地图河床最低约 0.23 米、水面约 0.255 米、林床约 0.276 米，因此河道不会埋在布下；英雄与抽屉的预留落点处降回 0.17 米。林床接收树影但不向自身投影，避免浅三角剖分产生长斜条。GLB 的线性 COLOR_0 在 Compatibility 中恢复 sRGB，保留林冠涂装与背光体积，避免重复压黑。

验证入口：

```sh
python3 tools/run_godot.py --check-errors -- --headless --script res://tests/spirit_stained_forest_isolated_test.gd
python3 tools/run_godot.py --check-errors -- --script res://tests/spirit_stained_forest_table_test.gd --resolution 1280x720 -- --record
```

`01-battle-*`、`02-collection-*` 与 `03-weather-*` 是正式显示壳截图；`04-desk-*` 是同一真实桌面 1280×1240 的完整 3D 画幅。测试将存档和偏好目录改为 `/private/tmp/spirit-stained-forest-<pid>`，不会读写真实存档。视频每秒 30 帧，seconds 每帧推进 1/30 秒，保持动作原速；依次为上午晴天、中午细雨、下午雨后、夜间战斗视角、夜间收藏视角。时段和天气之间为切换展示。

`performance.json` 记录逐帧 PNG 回读与压缩期间的开销，不能作为游戏帧率；`live-performance.json` 关闭截图压缩，测完整 UI 与事件托盘同时存在时的连续渲染。日志另报地图本身 480 次 `set_atmosphere` 的平均 CPU 耗时。

最终正式显示壳验证 **16 项通过、0 失败**，包含完整摆件投影对功能区的避让、水面高于桌布、四时段、独立天气、不消耗对局 RNG、反复挂载释放和根节点释放。首轮隔离结构验证为 14 项通过。源文件专项 lint 通过。

Apple M4 / Godot 4.8 Compatibility，完整 UI 与事件托盘同时存在、关闭逐帧 PNG 压缩后，107 个有效帧的帧间隔中位 **9.069 ms**、95 分位 **12.566 ms**；该帧 291 draw calls、270,514 三角面。地图 `set_atmosphere` 480 次平均 **0.00545 ms**。这组结果针对当前验收场景，不代表所有战斗特效和设备。

- [上午战斗视角](01-battle-morning.png)、[中午收藏视角](02-collection-noon.png)、[夜间战斗视角](01-battle-night.png)、[夜间收藏视角](02-collection-night.png)
- [整桌原画幅](04-desk-morning.png)、[细雨](03-weather-rain.png)、[雨后](03-weather-sunbreak.png)
- [12 秒原速视频，1280×720 / 30 fps](spirit-stained-forest-realtime.mp4)
- [最终验证日志](validation.log)、[连续渲染性能](live-performance.json)、[测试结果](integration-result.txt)
