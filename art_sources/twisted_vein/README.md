# 扭曲矿脉 · 24 组事件板摆件

![GLB 回读总览](TwistedVein.png)

[总场景](TwistedVein.blend) 用 Blender 5.3.1 制作。每组摆件的父级为空物体，按下表名称整理。总场景与各自的独立源文件是副本，修改一处不会同步到其他文件。

按委托人的示意图 `codex-clipboard-be98ec5e-8bfb-4e79-a1df-ccfe4011b260.png` 在本地重新建模，用于本项目。未上传参考图，未使用外部模型或纹理。矿洞深度、车厢内部、背面与底面按可旋转的实心玩具分件补全。单件尺度约为参考图每 100 像素对应 1 米。GLB 2.0 根节点底面居中，Y 向上，正面朝 +Z。每组导出一个网格，独立表面保留涂装，不含摄影棚。

## 在游戏里试摆

在「开发工具 → 事件板布景编辑器」中，左下素材库选择「扭曲矿脉」。右侧同名按钮会在当前组新建 12 件摆件的模板。选择关卡或通用池后可再编辑位置、旋转、比例和出现概率。[使用说明](../../docs/EVENT_DECOR_EDITOR.md)

| 表面 | Blender 粗糙度 | 事件板高光系数 |
|---|---:|---:|
| 蓝晶、金矿、抛光金属 | 0.21、0.26、0.33 | 1.0 |
| 石材 | 0.94 | 0.012 |
| 木器、旧钢轨、菌盖、布袋、苔藓、骨质 | 0.78 | 0.06 |

灯芯和萤菇斑点及菌褶使用独立发光材质。游戏里沿用事件板正交相机与柔光着色器，和总览的 Cycles 摄影棚照明有差别。涂装、局部遮蔽和部分色光保存在 Pigment 顶点色中，导出为 COLOR_0，不依赖 UV。保留各文件的 .glb.import 和项目已有的 [顶点色导入脚本](../../scripts/tools/woodland_import.gd)。

## 第二版局部修订

只替换了 15、17、18、20 号的源文件和游戏模型，沿用原有资源 ID 和投影宽度。木挡车器增加后斜撑、枕木和两段式铁箍。蓝晶矿堆重新排列主晶、侧晶和岩层。矿镐岩重做弧面、握柄和岩台。遗骨岩由 [bone_relief.py](bone_relief.py) 在同一张网格上塑造眉骨、眼窝、鼻腔、颧弓及齿槽，牙齿单独保留。颅骨的 Hollow 属性记录凹处深度，导出前转换成 Pigment 顶点色。

只重建四件时，在生成命令的 `--` 后加 `15 17 18 20`。背面、底部和看不到的接合结构按可旋转摆件补全。

## 重建与检查

在项目根目录运行。生成器复用森林摆件的网格工具、顶点涂装和图鉴脚本。第一条 Blender 命令末尾可加编号，例如 `-- 1 9` 仅生成晶灯矿洞和蓝晶矿车。重建会覆盖所选文件，手工调整过的版本请另存。

```sh
BL="$HOME/Library/Application Support/Steam/steamapps/common/Blender/Blender.app/Contents/MacOS/Blender"
"$BL" -b --factory-startup --disable-autoexec --python-exit-code 1 -P art_sources/twisted_vein/model.py --
"$BL" -b --factory-startup --disable-autoexec --python-exit-code 1 -P art_sources/woodland/gallery.py -- --source --vein
"$BL" -b --factory-startup --disable-autoexec --python-exit-code 1 -P art_sources/woodland/gallery.py -- art_sources/twisted_vein/TwistedVein.png --vein
python3 tools/run_godot.py --check-errors -- --headless --import
python3 tools/run_godot.py --check-errors -- --script res://tests/event_decor_editor_test.gd
```

24 份 GLB 全部经 Blender 独立进程回读，合计 155,542 个三角面。未检出近零面积三角面，底面高度为零。分件接合处保留内部交叠。数据与 SHA-256 校验值见 [manifest.json](manifest.json)。

|编号|摆件|源文件|游戏模型|宽 × 深 × 高（米）|三角面|
|---|---|---|---|---:|---:|
|01|晶灯矿洞|[BLEND](vein_adit/vein_adit.blend)|[GLB](../../assets/props/twisted_vein/vein_adit/vein_adit.glb)|5.13 × 4.18 × 2.76|12,410|
|02|裂隙晶壁|[BLEND](vein_reef/vein_reef.blend)|[GLB](../../assets/props/twisted_vein/vein_reef/vein_reef.glb)|3.22 × 2.41 × 1.90|3,742|
|03|三峰石笋|[BLEND](vein_needles/vein_needles.blend)|[GLB](../../assets/props/twisted_vein/vein_needles/vein_needles.glb)|1.64 × 1.16 × 2.18|4,006|
|04|苔石拱门|[BLEND](vein_arch/vein_arch.blend)|[GLB](../../assets/props/twisted_vein/vein_arch/vein_arch.glb)|3.59 × 1.95 × 2.49|9,128|
|05|蓝晶木箱|[BLEND](vein_crate/vein_crate.blend)|[GLB](../../assets/props/twisted_vein/vein_crate/vein_crate.glb)|1.76 × 1.88 × 1.23|4,484|
|06|铁箍酒桶|[BLEND](vein_cask/vein_cask.blend)|[GLB](../../assets/props/twisted_vein/vein_cask/vein_cask.glb)|1.05 × 1.05 × 1.05|9,292|
|07|矿工布袋|[BLEND](vein_sack/vein_sack.blend)|[GLB](../../assets/props/twisted_vein/vein_sack/vein_sack.glb)|1.01 × 1.02 × 0.92|1,420|
|08|手提矿灯|[BLEND](vein_handlamp/vein_handlamp.blend)|[GLB](../../assets/props/twisted_vein/vein_handlamp/vein_handlamp.glb)|0.89 × 0.89 × 1.47|984|
|09|蓝晶矿车|[BLEND](vein_cart/vein_cart.blend)|[GLB](../../assets/props/twisted_vein/vein_cart/vein_cart.glb)|2.18 × 2.13 × 1.77|12,430|
|10|倾覆金矿车|[BLEND](vein_spill/vein_spill.blend)|[GLB](../../assets/props/twisted_vein/vein_spill/vein_spill.glb)|3.10 × 3.16 × 1.59|11,468|
|11|幽蓝菌岩|[BLEND](vein_cluster/vein_cluster.blend)|[GLB](../../assets/props/twisted_vein/vein_cluster/vein_cluster.glb)|2.13 × 1.17 × 1.62|7,502|
|12|幼菇丛|[BLEND](vein_trio/vein_trio.blend)|[GLB](../../assets/props/twisted_vein/vein_trio/vein_trio.glb)|1.47 × 1.27 × 1.16|5,982|
|13|短直轨|[BLEND](vein_track/vein_track.blend)|[GLB](../../assets/props/twisted_vein/vein_track/vein_track.glb)|2.28 × 1.97 × 0.37|2,430|
|14|断裂轨道|[BLEND](vein_breach/vein_breach.blend)|[GLB](../../assets/props/twisted_vein/vein_breach/vein_breach.glb)|2.63 × 2.41 × 0.54|2,428|
|15|木挡车器|[BLEND](vein_buffer/vein_buffer.blend)|[GLB](../../assets/props/twisted_vein/vein_buffer/vein_buffer.glb)|2.67 × 2.54 × 1.07|2,836|
|16|金矿堆|[BLEND](vein_aurum/vein_aurum.blend)|[GLB](../../assets/props/twisted_vein/vein_aurum/vein_aurum.glb)|1.83 × 1.34 × 1.43|2,618|
|17|蓝晶矿堆|[BLEND](vein_azure/vein_azure.blend)|[GLB](../../assets/props/twisted_vein/vein_azure/vein_azure.glb)|1.74 × 1.22 × 1.25|3,004|
|18|遗骨岩|[BLEND](vein_skull/vein_skull.blend)|[GLB](../../assets/props/twisted_vein/vein_skull/vein_skull.glb)|1.61 × 1.64 × 0.86|13,476|
|19|肋骨堆|[BLEND](vein_ribs/vein_ribs.blend)|[GLB](../../assets/props/twisted_vein/vein_ribs/vein_ribs.glb)|1.46 × 1.06 × 0.72|1,430|
|20|矿镐岩|[BLEND](vein_pick/vein_pick.blend)|[GLB](../../assets/props/twisted_vein/vein_pick/vein_pick.glb)|1.62 × 1.36 × 1.73|5,858|
|21|绳结灯柱|[BLEND](vein_post/vein_post.blend)|[GLB](../../assets/props/twisted_vein/vein_post/vein_post.glb)|1.72 × 1.04 × 1.97|3,652|
|22|长柄萤菇|[BLEND](vein_stems/vein_stems.blend)|[GLB](../../assets/props/twisted_vein/vein_stems/vein_stems.glb)|1.74 × 1.15 × 1.77|7,710|
|23|菌生树桩|[BLEND](vein_stump/vein_stump.blend)|[GLB](../../assets/props/twisted_vein/vein_stump/vein_stump.glb)|2.48 × 2.29 × 1.25|22,378|
|24|双刃石笋|[BLEND](vein_spire/vein_spire.blend)|[GLB](../../assets/props/twisted_vein/vein_spire/vein_spire.glb)|1.96 × 1.45 × 2.07|4,874|
