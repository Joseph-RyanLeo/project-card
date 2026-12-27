# 扭曲矿脉整桌视觉

入口：[实机预览](index.html)。静图使用正式 GameDisplay 的 1280×720 内部视口；整桌图为 1280×1240。预览使用进程独立临时存档与设置，关闭验收窗口的 CRT，便于核对真实地表和卡面底色。

## 实现与复用

地图脚本为 `scripts/ui/table_maps/twisted_vein.gd`。公共 `table_lighting.gd` 在 `WoodWorld/Table` 挂入一个本图 Node3D；本图 `_ready()` 直接读取同一 Camera 的投影，建立桌面逻辑像素与三维地面之间的映射。石灰岩面位于 y=0.211，覆盖橡木最高面，矿口、岩岸和枯手在其上形成真实体积与投影。

复用 `assets/props/twisted_vein` 的矿口、矿车、直轨/卷轨、矿石、矿灯等 11 种 GLB 及其顶点漆色和材质分区。既有资产是独立事件摆件，不能直接提供连续地表、扭曲枯手或独立天气，因此新增石灰岩着色器、分层灰岩/裂谷网格、关节式枯手和固定数量的 MultiMesh 天气。碎石批入单个网格；同类模型和材质在单张地图内缓存复用。

`map_function_layout.gd` 的 `reserved_regions("twisted_vein")` 是收藏功能区边界的唯一来源。高摆件避让这两框；蓝粒子、渗水、落石和雾带也检查保留区。收藏侧低轨与矿车位于棋盘和收藏册之间，横向枯手位于法术抽屉与收藏底座之间的桌面窄缝。

## 时段与天气接口

```gdscript
func set_atmosphere(phase: float, weather: String, seconds: float) -> void
```

`phase` 为 0/1/2/3：上午/中午/下午/晚上。矿石与裂隙的发光强度为 0/0/0.12/1；矿灯为 0/0/0/1。小数时段平滑插值，`fposmod(phase, 4)` 处理夜晚返回上午。上午湖蓝、中午浅蓝、下午靛蓝和夜间天光由公共桌面灯负责，本图只增加局部矿灯与蓝矿反射光。

`weather` 接受 `clear`、`mist`、`seep`、`quake`。灵雾为局部三维雾带；矿洞渗水包含湿石粗糙度、水滴、积水和涟漪；地震只轻震地貌，伴随少量旋转、落地弹跳的石块。夜间裂隙持续逸散蓝粒子。

本图没有自己的 `_process`、定时器或随机数源。动画只使用传入的可见秒数，依确定性正弦和实例序号计算；节点释放会同时释放模型、灯光与天气。

SurfaceTool 的正面按 Godot 的顺时针顶点顺序写入；`_tri()` 统一处理顺序，避免地面和枯手被背面剔除。相机投影按实际 SubViewport 尺寸归一化，所以采样倍率变化不会改变摆放尺寸。

## 验证入口

```sh
python3 tools/run_godot.py --check-errors -- --headless --script res://docs/previews/twisted_vein/module_verify.gd
python3 tools/run_godot.py --check-errors -- --script res://docs/previews/twisted_vein/verify.gd
```

`verify.gd` 使用正式天赋、正式战斗候选生成与选路，在独立临时存档中部署卡牌；核对四时段与三种天气的战斗/收藏双视角、地表法线、高摆件投影避让、RNG 不变和真实切图释放。`--motion` 额外产生 8 秒夜间动态：清朗、灵雾、渗水、地震各 2 秒，每段前半为战斗、后半为收藏。


## 最终结果

- 独立模块：22 项检查通过，0 失败；包括无参数挂入、四时段与跨日插值、天气互斥和释放。独立模块退出无 ObjectDB 或资源泄漏提示。
- 正式图形流程：9 项检查通过，0 失败；14 张战斗/收藏原画幅图及整桌图已更新。图形流程退出无 ObjectDB 或资源泄漏提示。
- 原速视频：1280×720、30 fps、240 帧、8 秒，无音轨；夜间清朗、灵雾、渗水、地震各 2 秒，前 1 秒战斗、后 1 秒收藏。
- 240 帧记录中，大气更新平均 0.114 毫秒；完整显示壳平均约 786 draw calls、46.5 万三角面。MovieWriter 含编码与截帧开销，不作为实际游戏帧率基准。
- 项目 lint 通过。

日志见 `module-validation.log`、`runtime-validation.log`。`headless-full-validation.log` 的 9 项检查也通过，但整壳 dummy 渲染器另有自定义采样器、系统证书及退出时 2 个 ObjectDB 实例/1 个资源的诊断；图形模式和独立地图未复现，归属留给公共显示层追踪。
