# 玻璃疲劳计

![战斗时钟各阶段的原尺寸截图](preview.png)

以项目原稿 `assets/ui/board_revision_20261019/battle_time_empty.png` 的轮廓、铰链和管口为基准，在 Blender 5.3.1 中原创建模。未使用外部模型或贴图。每米对应 100 个设计像素，原点位于底面中心，正面朝 Blender 的 +Z。导出的 [GLB 2.0](../../assets/ui/fatigue_gauge/gauge.glb) 为 Y 向上，包含 3 个网格、8 种材质和 8,908 个三角面。黄铜与珐琅的阴影使用顶点色，玻璃、液柱直接使用局部坐标，无需贴图 UV。

## 模型与时间轴

- [gauge.blend](gauge.blend) 保留底托、滚边、刻度、套环和两侧管体的独立分件。[build.py](build.py) 在保存源文件后才合并为 `Mount`、`Glass`、`Liquid`。从项目根目录运行下列命令会重新生成源文件和 GLB，手工修改前可另存副本。
- [FatigueGauge.tscn](../../scenes/ui/FatigueGauge.tscn) 使用独立的 1794×32 正交视口，按两倍采样输出到原 897×16 控件。每次液面或闪光变化时只重绘这个视口一次。两个管口位于横坐标 420 和 478，单管有效长度 383 像素，液柱高 6 像素。中央底座不画眼睛，查看战场时沿用原生返回图标和 42×20 命中区。
- [battle_time_bar.gd](../../scripts/ui/battle_time_bar.gd) 沿用 `update_time` 与 `set_storm_flash`。液柱按本场实际疲劳起点收拢，剩余四分之一时开始脉动。[液柱着色器](../../shaders/fatigue_liquid.gdshader) 的弯月面、气泡和脉动都跟随战斗秒数。[玻璃着色器](../../shaders/fatigue_glass.gdshader) 在管壁外侧叠加窗影。现有风暴演出仍负责提前 0.72 秒起风和首跳 0.28 秒红闪。

```sh
blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P art_sources/fatigue_gauge/build.py
python3 tools/run_godot.py --check-errors -- --headless --import
```

## 验证

在隔离的测试用户目录运行。画面回归会让双方暂时休眠，以正式战斗控制器推进到指定时刻。追加 `--2k` 可复验 2K 窗口。预览中各条均裁自 1280×720 游戏画布。

```sh
python3 tools/run_godot.py --check-errors -- --headless --script res://tests/battle_fatigue_performance_test.gd
python3 tools/run_godot.py --check-errors -- --script res://tests/battle_start_time_bar_test.gd -- --gauge-dir="$PWD/builds/fatigue_gauge/stages"
python3 tools/run_godot.py --check-errors -- --script res://tests/result_review_emblem_copy_test.gd
```
