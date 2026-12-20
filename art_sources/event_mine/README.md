# 月辉矿脉 · 事件抽牌桌

`Moonstone.blend` 是 Blender 5.3 的可编辑源文件。物件按运输、矿脉和勘探记录分组。移动整件摆件时，在大纲里选它的父级空物体，接触阴影和零件会一起移动。正交镜头从水平面向下俯视 66°，对应事件板内框的 824 × 252 像素。Blender 中按 F12 可查看柔光下的树脂漆面。Pigment 顶点色保留涂装和局部遮蔽，修改结构后可用顶点绘制模式补色。导出时保留自定义法线，让高光沿倒角过渡。

在项目根目录运行以下命令，可用本机 Steam 版 Blender 从保存好的源文件再次导出。脚本会在后台合并模型并覆盖游戏用的 GLB，保留源文件的分件结构。

```sh
"$HOME/Library/Application Support/Steam/steamapps/common/Blender/Blender.app/Contents/MacOS/Blender" --background --factory-startup --disable-autoexec --python-exit-code 1 art_sources/event_mine/Moonstone.blend --python art_sources/event_mine/export.py
```

`assets/ui/event_mine/moonstone.glb` 按下表顺序导出四个表面。改动源文件时给新零件指定对应材质，保留材质名称。GLB 保留 Blender 的粗糙度，游戏中由 `scenes/ui/EventMine.tscn` 的共享着色器按法线计算柔光，各材质使用独立的高光强度。

| 表面 | Blender 材质 | 用途 | 游戏高光强度 |
| --- | --- | --- | --- |
| 0 | Ground contact | 接触阴影 | 无 |
| 1 | Dry paint | 木器、钢轨、蘑菇、纸张及植被 | 0.06 |
| 2 | Stone | 岩块、碎石、晶洞外壳 | 0.012 |
| 3 | Polished | 矿晶、金矿、金币、金属包角及铆钉 | 1.0 |

独立视口以 1868 × 704 渲染，保持两倍采样和原有内框坐标，允许模型跨过木框。抽牌和事件详情独立取景，未配置详情时保持空白。

```sh
python3 tools/run_godot.py --check-errors -- --headless --import
python3 tools/run_godot.py --check-errors -- --script res://tests/event_cards_test.gd -- --capture-events
```

实机抽牌截图位于 `/private/tmp/project-card-event-mine-deck.png`。

## 布景编辑器分件

[事件板布景编辑器](../../docs/EVENT_DECOR_EDITOR.md) 从 `assets/ui/event_mine/mine_parts.glb` 读取独立的 18 个网格。分件按 Blender 父级分组，包含原有接触阴影。保留父级名称，编辑器按名称引用。重新制作时同时更新上面的整板和下面的分件。两条导出命令都不会覆盖 Blender 源文件。

```sh
"$HOME/Library/Application Support/Steam/steamapps/common/Blender/Blender.app/Contents/MacOS/Blender" --background --factory-startup --disable-autoexec --python-exit-code 1 art_sources/event_mine/Moonstone.blend -P art_sources/event_mine/export_parts.py
python3 tools/run_godot.py --check-errors -- --headless --import
```
