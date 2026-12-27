# 伊奥恩技能台

原创程序化3D道具。沿用 `art_sources/table_relief/build.py` 的显式倒角几何、线性顶点色与 BVH 顶点 AO；不依赖外部贴图。

- 运行 `build.py` 需要独立的 Blender 后台工厂进程；不能在用户的实时场景里清空重建。
- 交付 `assets/props/iaon_dais/iaon_dais.glb`，只有名为 `Dais` 的网格节点，节点没有平移、旋转或缩放。
- 1m=100桌面设计像素，源件 +Y 是画面上方，+Z向上；GLB采用标准Y-up转换。
- 圆盘直径1.04m，技能圆面高0.075m，两个空柱座中心平面高0.12m。左上/右下是断裂凹槽石柱，右上/左下为空柱座。
- 柱心位于 `(±0.57, ±0.48)`，整体范围X±0.81m、Y±0.72m，底面Z=0，最高0.395654m。
- 顶点色 `Enamel` 为线性 `FLOAT_COLOR / POINT`，GLB带 `COLOR_0`。三个预览材质分别是象牙石、鎏金和蓝釉；运行时可统一用已有浮雕shader替换，需禁用该shader针对旧地图的顶点挤压。

`preview.png` 为略斜俯视，`top.png` 为正上方。`iaon_dais.blend` 保留摄影棚和可编辑顶点色；GLB只导出道具。`geometry.json` 来自全新Blender进程回读：单网格、26776三角面、无退化面、无贴图/动画/相机/外部依赖。`uv.json` 为0失败、0警告，纯顶点色无需UV。
