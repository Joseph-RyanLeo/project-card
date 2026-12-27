# 冥河墓穴整桌视觉验收

入口为 `scripts/ui/table_maps/styx_tomb.gd`，挂在真实 `WoodWorld/Table` 下。没有构造参数，由 `_ready()` 建立布景，`set_atmosphere(phase, weather, seconds)` 接收公共可见时钟；释放根节点即可释放整张地图。未更改路线、关卡概率、存档、公共场景、公共灯光及共享素材。

复用了 `assets/props/styx_tomb` 的冰封翼碑、冰封半启棺、霜覆遗骨、冰封十字碑、断柱、王徽墓碑、骷髅玫瑰、遗骨金链、彼岸花、花藤王阶、半启石棺与幽焰火盆，以及现有 `resource_paint.tres` 微缩涂装。只在本图实例覆盖材质，不写回 GLB。原摆件不包含整桌地形、河道和时段演出，因此新增了本图独立的石板／湿土网格、曲线河面、碎石岸线、冰面裂纹和动态对象。

四时段为上午／中午／下午／晚上。上午河雾最浓；中午最亮且河流和花瓣最慢；下午有头骨、手臂和指骨随水漂流；夜间两排固定黑影从河中立起，近侧头部朝棋盘，外侧头部朝实际相机，脸上只有绿眼。`ice_wind` 的少量风雪与 `ghosts` 的半透明浮游幽灵独立于时段，夜间可与黑影并存。

地表按照相机反投影放置，逻辑范围为 1280×1240。原桌面约 0.17 米，土壤基底为 0.174 米，河面为 0.252 米以越过原桌布薄层，碎岸略高；全部仍低于正式 1.74 米牌垫、抽屉及操作物。河雾是贴近河道的局部三维薄层，正常接收深度遮挡。花瓣、雪片以及夜影的披肩／头部／双眼使用 MultiMesh；散骨和漂骨按实例材质合批，石板、碎岸和冰面各自合批；不使用全屏滤镜。

高件与动态对象读取 `map_function_layout.gd` 的 `reserved_regions("styx_tomb")`，避让世界坐标中的左右收藏托盘和英雄仪式盘，并额外避让原战斗抽屉与两位英雄。程序验证逐件投影完整 GLB 包围盒，确认没有侵入两处收藏功能区。地面和低水面仍保留，并由正式功能底座深度遮挡。冰封墓具集中在左侧抽屉上方，花骨簇集中在右侧抽屉上方与世界最下方空岸。

`_flow_seconds` 由注入时间的差值累计，并应用中午速度系数，保证切时段时花瓣不瞬移。私有 `RandomNumberGenerator` 只以固定美术种子散布静态细节，不读取或消耗对局 RNG。披肩、头颈、骨骼及水面都由实际体积网格构成；程序网格采用 Godot 的顺时针正面。

独立验证入口：

```sh
python3 tools/run_godot.py --check-errors -- --headless --script tests/styx_tomb_visual/preview.gd -- --bare
python3 tools/run_godot.py --check-errors -- --script tests/styx_tomb_visual/preview.gd -- --bare --capture
python3 tools/run_godot.py --check-errors -- --script tests/styx_tomb_visual/preview.gd -- --capture --movie
```

所有存档、字体设置与显示设置路径均重定向到进程独立的 `/private/tmp/styx-tomb-visual-<pid>`。`table-*.png` 为真实桌面相机的 1280×1240 原画幅；`battle-*.png` 与 `collection-*.png` 为正式显示壳的 1280×720 原画幅。动画按每秒20帧推进相同可见秒数，视频保持原速，不含音轨。

实机性能使用项目现有 Godot 4.8 Compatibility、Apple M4，关闭 PNG 截帧后采样120帧。正式显示壳的夜间幽灵场景平均15.84毫秒／帧，`set_atmosphere` 平均0.083毫秒。独立桌面在合批后的上一轮为11.07毫秒／帧、562次绘制，优化前为15.85毫秒／帧、1418次绘制；正式显示壳从2522次降至1424次。数值为本机采样，不代表所有设备的帧率保证。

预览可打开 [index.html](index.html)，两个 MP4 均为15秒、20帧／秒原速、无音轨。最终图形实机验证 **55项检查、0失败**，日志见 [validation.log](validation.log)。测试覆盖四时段与跨日小数相位、独立天气与夜影并存、中午切时段的花瓣连续性、600次刷新无节点增长、整图释放与重新挂入，以及15件GLB的两处功能区投影避让。专有文件的项目 lint 检查通过。

公共集成遗留已告知总控：当前正式 `data/events/board_decor.json` 没有冥河地图分组，事件托盘会回退至全局矿脉摆件。整桌地图、侧岸、天气与功能区避让均已使用冥河；本任务按分工没有改动公共事件配置。正式显示壳截图保留这一实际状态，未为了截图替换公共数据。
