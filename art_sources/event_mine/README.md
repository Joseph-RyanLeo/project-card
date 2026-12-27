# 月辉矿脉 · 事件抽牌桌

![从 18 个 GLB 分件回读，沿用 66° 镜头](Moonstone.png)

[Moonstone.blend](Moonstone.blend) 保留原场景的模型、相机、灯光和三组分件。选中大纲中的父级空物体，可以连同接触阴影一起移动整件摆件。原正交镜头向下俯视 66°。上图由 Blender Cycles 重新载入分件渲染，背景和曝光用于核对色彩，游戏光照由事件板控制。

此版按用户提供的图 16、17 在本地重涂 18 件摆件。深蓝岩面、青色矿晶、暖棕木料和蓝灰金属与[扭曲矿脉](../twisted_vein/README.md)共用色调，保留金黄菇、红伞菇及两份卷轴的识别色。涂装、局部明暗和边缘磨损保存在网格角点的 `Pigment` 中，GLB 使用 `COLOR_0` 和自定义法线，无外部贴图。

## 两种导出

[整板](../../assets/ui/event_mine/moonstone.glb)保留一个名为 `Moonstone` 的节点。[EventMine.tscn](../../scenes/ui/EventMine.tscn) 按下标覆盖四个表面，导出时固定为以下顺序。

| 表面 | 材质 | 用途 | 游戏高光系数 |
|---|---|---|---:|
| 0 | Ground contact | 透明接触阴影 | 无 |
| 1 | Dry paint | 木器、钢轨、蘑菇、灯芯、纸张及植被 | 0.06 |
| 2 | Stone | 岩块、碎石、晶洞外壳 | 0.012 |
| 3 | Polished | 矿晶、金矿、金币、金属包角及铆钉 | 1.0 |

[分件](../../assets/ui/event_mine/mine_parts.glb)含 18 个 `mine_` 网格。父级名称决定资源 ID，分件的桌面坐标由包围框底面中心决定。保留各父级名称和模型原点。分件把灯玻璃导为 `Lantern`，菌褶和菌斑导为 `Gill`，分别触发事件板的灯火和菌菇微光。整板导出时将这两种材质合入 `Dry paint`。两种文件都按顶点 Alpha 处理接触阴影，避免通用阅读器将阴影误读为白色光源。

## 重建

在项目根目录逐条运行。每次从保存的源场景加载，仅覆盖相应导出和预览。调整源文件后请同时刷新两种导出。

```sh
BL="$HOME/Library/Application Support/Steam/steamapps/common/Blender/Blender.app/Contents/MacOS/Blender"
M=art_sources/event_mine
"$BL" -b -t 2 --factory-startup --disable-autoexec --python-exit-code 1 "$M/Moonstone.blend" -P "$M/export.py"
"$BL" -b -t 2 --factory-startup --disable-autoexec --python-exit-code 1 "$M/Moonstone.blend" -P "$M/export_parts.py"
"$BL" -b -t 2 --factory-startup --disable-autoexec --python-exit-code 1 "$M/Moonstone.blend" -P "$M/preview.py"
```

## 回读记录

Blender 5.3.1 中，整板和分件各 97,750 个三角面。按三角面逐角点对比原文件，两份导出的顶点、法线、接触阴影和节点坐标均保持一致。18 个分件均已换色。

旧版已有部分枕木、玛瑙和卷轴铆钉略低于桌面，最低点为 −0.00834 米。以面积不超过 10⁻¹⁴ 平方米统计，整板有 179 个近零面积三角面，分件有 145 个，与原文件一致。这次保留原拓扑和落点。
