# 资源指示物 · 九件基础模型

[斜视总览](ResourceOblique.png) · [正俯视总览](ResourceTop.png)

[Godot 实际尺寸](Godot1x.png) · [四倍检查图](Godot4x.png)。在临时场景中沿用 TableLayer 的相机角度与灯光，从上到下依次是完整模型、隐藏底座的主体、透明 PNG。游戏桌面光照对比更强，固定俯视图的色调会稍柔和。

游戏目录为 `res://assets/props/indicators/resource/`。每个 GLB 2.0 实例的两个直接子节点为 `Base`（MeshInstance3D，单块底座）和 `Motif`（Node3D，整组主体）。下表的分件均为 `Motif` 的直接子网格。以各自的初始变换为基准微调。比如宝箱的 `Lid` 原点设在后侧铰链，`Lock` 单独挂在主体下。

Godot 中 +X 向右，+Z 朝观察者，+Y 向上。根节点和底座原点都在底面中心。九件共用相同的左右尖六角底座，宽 0.35、深 0.32、高 0.04 米。`Motif` 原点已在底座顶面中心，取出组合时注意不要重复加高。所有款式只用本色、固有材质和局部遮蔽，不分品质或阵营。

| 文件名 | 主体分件 | 各部件含义 | 主体宽 × 深 × 高（厘米） | 含底座三角面 |
|---|---|---|---|---:|
| crystal | Matrix, Spire, Left, Right | 岩床、主晶、左右晶簇 | 25.6 × 24.1 × 21.8 | 3,652 |
| gold | Matrix, Crown, Left, Right | 岩床、主矿块、左右矿块 | 25.4 × 22.5 × 16.3 | 4,428 |
| plant | Leaves, Sprouts, Flower | 宽叶丛、新芽、花茎和一朵花 | 25.8 × 23.4 × 16.0 | 5,106 |
| chest | Case, Lid, Lock | 箱体、拱盖、锁扣 | 25.8 × 20.8 × 18.3 | 6,716 |
| bones | Lower, Cross, Upper | 底层、斜交骨、上层长骨 | 25.8 × 22.3 × 14.4 | 4,656 |
| ham | Roast, Bone | 烤腿肉、露出的骨柄 | 23.1 × 23.9 × 15.1 | 3,184 |
| wood | Log, Branch | 木段、侧枝 | 25.8 × 24.7 × 19.2 | 5,254 |
| stone | Boulder, Left, Right, Chips | 主岩、左右副石、碎石 | 25.8 × 23.3 × 13.6 | 3,192 |
| mushroom | Large, Small, Grass | 大菇、小菇、草叶 | 25.8 × 20.5 × 17.6 | 5,714 |

同名 PNG 从 GLB 隐藏底座后正交俯视渲染，背景透明。140 × 128 源图按 35 × 32 逻辑像素居中绘制，每米对应 100 逻辑像素。保留各自的 `.glb.import` 和 `.png.import`。模型沿用项目的 [woodland_import.gd](../../../scripts/tools/woodland_import.gd) 启用各表面的顶点色，关闭自动减面以保留细小分件。

## 源文件与重建

按项目委托在本地原创建模，未使用第三方模型、贴图或在线服务。每件保留同名可编辑 Blender 5.3.1 源文件，切到顶点色视图可见 Pigment 涂装，导出后为 COLOR_0，无需 UV。构建复用[森林摆件的厘米制网格工具](../../woodland/build.py)，按装配点分别合并网格，保留各分件的独立原点。编辑模式下可用 L 选择单块相连几何。

在项目根目录用独立后台进程运行。重建会覆盖对应产物，先另存手工修改。两条 Blender 命令末尾都可加文件名（例如 `stone`）仅重建该件。渲染命令末尾只加 `--preview` 则从现有九份 GLB 更新两张总览。

```sh
BL="$HOME/Library/Application Support/Steam/steamapps/common/Blender/Blender.app/Contents/MacOS/Blender"
"$BL" -b --factory-startup --disable-autoexec --python-exit-code 1 -P art_sources/indicators/resource/build.py --
"$BL" -b --factory-startup --disable-autoexec --python-exit-code 1 -P art_sources/indicators/resource/render.py --
python3 tools/run_godot.py --check-errors -- --headless --import
```

九件合计 41,902 个三角面。独立回读核对了层级、尺寸、落地、分件接触和材质，网格各自闭合，装配处有意相交。总览使用摄影棚照明，游戏内的光照会随场景变化。透明图为固定俯视角。多格由[整件模型](../resource_cluster/README.md)生成。
