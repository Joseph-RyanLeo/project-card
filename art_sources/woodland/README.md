# 林间遗迹 · 森林摆件 01–33

![GLB 回读总览](Woodland.png)

用 Blender 5.3.1 打开 [Woodland.blend](Woodland.blend) 可查看五排分件。大纲中每组都有一个同名父级空物体，移动整组时选它。各编号目录也有独立源文件。总场景把每组作为独立副本载入，两边手动修改不会互相同步。

源自本次用户上传的参考图 `codex-clipboard-ab284fb2-dce6-4c9a-aeb0-f662c4fd0fba.png`，按用户委托在本地重新建模供本项目使用，未向外部服务上传。未附带参考图或第三方模型。背部、底部、树冠内侧、背带走向和空心木内壁按可旋转摆件补全。编号按参考图逐排从左向右。一个编号为一组，包含图中相邻的小配件。按参考图约 100 像素对应 1 米定标，目的是保留相对大小。正交预览俯角 23°，正式摆放时可整组等比缩放。

## 在 Godot 里使用

将 `res://assets/props/woodland/编号_资源名/编号_资源名.glb` 拖入 3D 场景即可。根节点在底面中心，Y 向上，正面朝 +Z。每份 GLB 2.0 合并为一个网格，保留独立材质表面，未带相机、地面、灯具或碰撞体。这 33 组模型已加入[事件板布景编辑器](../../docs/EVENT_DECOR_EDITOR.md)，可按关卡选用。

沿用月辉矿脉系列的顶点色涂装和柔化法线。木器、叶片和菌盖粗糙度 0.78，石材 0.94，金属 0.33。符文、灯芯和萤蓝菇有自发光。Pigment 顶点色含局部遮蔽和颜色渐变，GLB 中为 COLOR_0。没有图像纹理，因此没有 UV。Godot 4.7.2 导入时可能不启用首个表面的顶点色。保留各自的 `.glb.import` 与 [导入脚本](../../scripts/tools/woodland_import.gd)，脚本只为有颜色通道的标准材质启用该选项。

## 重建

从项目根目录运行。脚本按固定种子从头生成，会覆盖对应的源文件和导出文件。先另存手工修改。第一条命令末尾可加编号，例如 `-- 6 33` 仅重建拱门和小祠。第二条从各独立源文件建立总场景，第三条重新读取 GLB 渲染总览。

```sh
BL="$HOME/Library/Application Support/Steam/steamapps/common/Blender/Blender.app/Contents/MacOS/Blender"
"$BL" -b --factory-startup --disable-autoexec --python-exit-code 1 -P art_sources/woodland/build.py --
"$BL" -b --factory-startup --disable-autoexec --python-exit-code 1 -P art_sources/woodland/gallery.py -- --source
"$BL" -b --factory-startup --disable-autoexec --python-exit-code 1 -P art_sources/woodland/gallery.py -- art_sources/woodland/Woodland.png
python3 tools/run_godot.py --check-errors -- --headless --import
```

## 第二版修改与验证

依据用户在总览上的圈注调整 11 组模型。03–05 的树干和根脊使用同一张连续网格，03–05、20 和 21 的树冠采用较宽的叶片并减少截面。07–10、15 和 33 的青苔从各自的表面切分并隆起，边界与石面或树根共享顶点。修改这部分颜色时，在宿主网格的 Pigment 顶点色层选取苔面。小祠前的烛底落在新增的矮石台上。01、02 两棵冷杉和其他未标注的 20 组源文件及 GLB 与第一版逐字节相同。

用 blender-game-art 的 check_glb、uv_check、review_renders 回读。检查了几何、底部枢轴、分件接触和苔面边缘。Godot 直接从内存解析 11 份新 GLB，核对网格数量、三角面数、顶点色、法线和落地高度。重新导入后，全部 33 份模型通过 Godot 项目加载、材质顶点色和底面高度检查，并在临时场景中完成渲染。表中尺寸按宽 × 深 × 高排列，具体文件校验值见 [manifest.json](manifest.json)。

## 第三版树冠

03–05、20、21 沿用第二版各叶簇的布局。生成器先为原叶片涂色，再裁掉相互遮挡的内部面并焊接交界，最后根据原叶片恢复法线并柔化接缝。每组的树冠现在是一个可编辑的 Canopy 网格。面属性 `leaf_index` 记录来源，包含内层填充体。修改单片形状时注意与相邻片共用的边。需调整整片朝向时，可在 `build.py` 的 `leafy_crown` 调整焊接前的排布再重建。

五份导出的 GLB 经回读后，树冠均为封闭网格，未检测到不共享顶点的三角面相交。分离的树枝、树干、果实与叶簇仍按原设计接触。五组总三角面从 33,108 降至 32,038。其余 28 组的独立源文件和 GLB 与第二版逐字节相同。全部 33 组通过 Blender 几何与 UV 检查及 Godot 导入检查。

|编号|品名|源文件|游戏模型|尺寸（米）|三角面|版本|
|---|---|---|---|---|---:|---|
|01|大冷杉|[BLEND](01_fir/01_fir.blend)|[GLB](../../assets/props/woodland/01_fir/01_fir.glb)|1.91 × 1.94 × 2.69|7,518|v1|
|02|小冷杉|[BLEND](02_fir_young/02_fir_young.blend)|[GLB](../../assets/props/woodland/02_fir_young/02_fir_young.glb)|1.35 × 1.40 × 2.05|5,594|v1|
|03|盘根古树|[BLEND](03_elder/03_elder.blend)|[GLB](../../assets/props/woodland/03_elder/03_elder.glb)|2.94 × 1.87 × 2.60|10,374|v3|
|04|弯干栎树|[BLEND](04_oak/04_oak.blend)|[GLB](../../assets/props/woodland/04_oak/04_oak.glb)|1.82 × 1.10 × 1.84|8,362|v3|
|05|小栎树|[BLEND](05_sapling/05_sapling.blend)|[GLB](../../assets/props/woodland/05_sapling/05_sapling.glb)|1.33 × 0.88 × 1.36|7,096|v3|
|06|青藤符文拱门|[BLEND](06_gateway/06_gateway.blend)|[GLB](../../assets/props/woodland/06_gateway/06_gateway.glb)|2.71 × 1.11 × 2.15|8,220|v1|
|07|苔覆巨岩|[BLEND](07_bluff/07_bluff.blend)|[GLB](../../assets/props/woodland/07_bluff/07_bluff.glb)|2.48 × 1.64 × 1.12|4,898|v2|
|08|双生苔石|[BLEND](08_crag/08_crag.blend)|[GLB](../../assets/props/woodland/08_crag/08_crag.glb)|1.21 × 0.82 × 0.74|3,754|v2|
|09|叠石路标|[BLEND](09_cairn/09_cairn.blend)|[GLB](../../assets/props/woodland/09_cairn/09_cairn.glb)|1.13 × 0.94 × 1.09|2,230|v2|
|10|螺旋碑|[BLEND](10_waystone/10_waystone.blend)|[GLB](../../assets/props/woodland/10_waystone/10_waystone.glb)|1.23 × 1.23 × 1.19|6,438|v2|
|11|空心菌木|[BLEND](11_log/11_log.blend)|[GLB](../../assets/props/woodland/11_log/11_log.glb)|2.21 × 1.77 × 1.44|17,988|v1|
|12|劈裂枯木|[BLEND](12_snag/12_snag.blend)|[GLB](../../assets/props/woodland/12_snag/12_snag.glb)|1.93 × 1.86 × 1.15|12,838|v1|
|13|年轮树桩|[BLEND](13_stump/13_stump.blend)|[GLB](../../assets/props/woodland/13_stump/13_stump.glb)|1.96 × 1.95 × 0.92|12,896|v1|
|14|幼树桩|[BLEND](14_stump_small/14_stump_small.blend)|[GLB](../../assets/props/woodland/14_stump_small/14_stump_small.glb)|1.08 × 1.05 × 0.44|9,616|v1|
|15|拱形老根|[BLEND](15_root/15_root.blend)|[GLB](../../assets/props/woodland/15_root/15_root.glb)|2.35 × 0.57 × 1.34|4,392|v2|
|16|双向木牌|[BLEND](16_directions/16_directions.blend)|[GLB](../../assets/props/woodland/16_directions/16_directions.glb)|1.36 × 0.91 × 1.81|6,596|v1|
|17|绳扎围栏|[BLEND](17_fence/17_fence.blend)|[GLB](../../assets/props/woodland/17_fence/17_fence.glb)|2.17 × 0.77 × 1.31|7,790|v1|
|18|提灯路柱|[BLEND](18_lantern/18_lantern.blend)|[GLB](../../assets/props/woodland/18_lantern/18_lantern.glb)|1.56 × 0.87 × 1.84|6,616|v1|
|19|环刺荆棘|[BLEND](19_briar/19_briar.blend)|[GLB](../../assets/props/woodland/19_briar/19_briar.glb)|2.07 × 1.17 × 1.12|15,302|v1|
|20|翡翠灌木|[BLEND](20_shrub/20_shrub.blend)|[GLB](../../assets/props/woodland/20_shrub/20_shrub.glb)|1.49 × 1.49 × 0.99|1,832|v3|
|21|红果灌木|[BLEND](21_holly/21_holly.blend)|[GLB](../../assets/props/woodland/21_holly/21_holly.glb)|1.42 × 1.44 × 1.08|4,374|v3|
|22|赤伞菇|[BLEND](22_toadstools/22_toadstools.blend)|[GLB](../../assets/props/woodland/22_toadstools/22_toadstools.glb)|1.27 × 1.06 × 1.22|7,966|v1|
|23|萤蓝菇|[BLEND](23_glowcaps/23_glowcaps.blend)|[GLB](../../assets/props/woodland/23_glowcaps/23_glowcaps.glb)|0.98 × 0.86 × 0.89|9,384|v1|
|24|白雏菊|[BLEND](24_daisies/24_daisies.blend)|[GLB](../../assets/props/woodland/24_daisies/24_daisies.glb)|1.18 × 1.00 × 1.00|5,564|v1|
|25|紫风铃|[BLEND](25_bells/25_bells.blend)|[GLB](../../assets/props/woodland/25_bells/25_bells.glb)|1.14 × 0.94 × 1.46|5,904|v1|
|26|橡果|[BLEND](26_acorns/26_acorns.blend)|[GLB](../../assets/props/woodland/26_acorns/26_acorns.glb)|1.13 × 0.83 × 0.84|4,098|v1|
|27|栗实|[BLEND](27_chestnuts/27_chestnuts.blend)|[GLB](../../assets/props/woodland/27_chestnuts/27_chestnuts.glb)|1.00 × 0.92 × 0.60|2,016|v1|
|28|松果|[BLEND](28_cone/28_cone.blend)|[GLB](../../assets/props/woodland/28_cone/28_cone.glb)|0.67 × 0.64 × 0.71|5,260|v1|
|29|蓝莓|[BLEND](29_berries/29_berries.blend)|[GLB](../../assets/props/woodland/29_berries/29_berries.glb)|0.94 × 0.85 × 0.79|2,152|v1|
|30|阔叶草|[BLEND](30_herb/30_herb.blend)|[GLB](../../assets/props/woodland/30_herb/30_herb.glb)|1.07 × 1.02 × 0.80|2,668|v1|
|31|卷芽蕨|[BLEND](31_fern/31_fern.blend)|[GLB](../../assets/props/woodland/31_fern/31_fern.glb)|1.46 × 1.46 × 1.32|13,488|v1|
|32|行囊|[BLEND](32_satchel/32_satchel.blend)|[GLB](../../assets/props/woodland/32_satchel/32_satchel.glb)|1.30 × 1.28 × 1.19|5,472|v1|
|33|叶纹小祠|[BLEND](33_shrine/33_shrine.blend)|[GLB](../../assets/props/woodland/33_shrine/33_shrine.glb)|2.32 × 2.14 × 1.62|7,604|v2|
