# 扭曲矿脉 · 34 件事件板摆件

[可编辑总场景](TwistedVein.blend) · [GLB 回读总览](TwistedVein.png) · [尺寸与校验值](manifest.json) · [月辉矿脉 18 件](../event_mine/README.md)

![图 16 九件 GLB，按原图次序排列](Reference16.png)

图 16 的九件按从左到右、从上到下的顺序对应编号 25 至 33。上图为了对照剪影，在各格内单独取景。下方总览使用统一比例。编号 34 来自图 17，两股轨道向上卷回。编号 27 则是平面转弯，末端抬升，弯道外缘留有一道发光矿纹。

![34 件 GLB 按同一比例回读](TwistedVein.png)

## 造型和兼容性

沿用最初委托图 `codex-clipboard-be98ec5e-8bfb-4e79-a1df-ccfe4011b260.png` 建立的 24 个资源 ID。本轮依据用户提供的图 16、17 在本地重塑和涂色，未上传图片或使用外部模型、纹理。矿道深处、帽壳内壁、桶底、车厢及连接件按可旋转摆件补全。

| 参考位置 | 造型处理 |
|---|---|
| 图 17 上排 | 晶灯矿洞保留悬灯与铺石，横梁随裂隙起伏。晶壁长出月牙，三峰与双刃石笋向两侧勾回。 |
| 图 17 中排 | 蓝晶矿车保留以晶簇为主的载荷。矿车、金块、蓝菇和木料分开涂色，木挡车器的双层横木共用一条波形。 |
| 图 17 下排 | 灯柱向外弯折后接回绳结。长柄萤菇、幽蓝菌岩和幼菇丛的菌柄呈反向弧线，菌盖有青色翻边和独立菌褶。 |
| 图 16 第一排 | 带轨矿洞有两岸岩唇和内拱。偏载矿车的月钩晶穿出板缝。弯轨的枕木、铆钉随曲线转向。 |
| 图 16 第二排 | 绞盘绳沿卷筒缠绕并垂到挂钩。竖井含内壁、梯级、两条晶旋和井底涡纹。长镐落在六瓣裂岩上。 |
| 图 16 第三排 | 六角铜灯的护条绕过涡火。倾倒木桶保留内壁、松脱铁箍和散矿。矿盔有内外壳、弧形铜带、嵌晶眼和菌菇。 |

每件采用米制、底心原点、GLB 2.0、Y 向上、正面朝 +Z。每个 GLB 仅含一个网格，按漆面分表面。旧件的宽度和深高在 [vein_catalog.py](vein_catalog.py) 中登记，造型变更后按成品朝向拟合旧包围框，避免影响已保存的摆放。总场景内每件以同名空物体为父级。独立源文件和总场景是分开的副本，手动编辑不会相互同步。

## 材质

[事件板布景编辑器](../../docs/EVENT_DECOR_EDITOR.md)使用 [event_decor_view.gd](../../scripts/ui/event_decor_view.gd) 按材质名称分配高光和微光。各网格的 `Pigment` 顶点色烘入了色阶、局部遮蔽和相邻光源的颜色，导出为 `COLOR_0`。模型不依赖 UV。保留项目的 [顶点色导入脚本](../../scripts/tools/woodland_import.gd)。

| 漆面 | 用途 | 游戏效果 |
|---|---|---|
| Dry paint | 木料、麻绳、皮革、植被、骨质和旧钢轨 | 高光系数 0.06 |
| Stone | 岩块、井壁、碎石和石笋 | 高光系数 0.012 |
| Crystal、Native gold、Polished | 青晶、金矿和抛光金属 | 高光系数 1.0 |
| Firefly、Gill | 菌盖、斑点和菌褶 | 菌菇微光 |
| Lantern、Firelight | 琥珀灯玻璃、灯焰和旋涡 | 灯火 |
| Verdigris | 裂纹、矿脉、晶眼光环和井底涡纹 | 符文微光 |

## 重建和验收

在项目根目录运行。第一条命令的 `--` 后可加编号，如 `25 27 34`。省略编号会覆盖 34 件独立源文件与导出。手改版本请先另存。总场景和回读图均使用本目录的 [gallery.py](gallery.py)。

```sh
BL="$HOME/Library/Application Support/Steam/steamapps/common/Blender/Blender.app/Contents/MacOS/Blender"
V=art_sources/twisted_vein
"$BL" -b -t 2 --factory-startup --disable-autoexec --python-exit-code 1 -P "$V/model.py" --
"$BL" -b -t 2 --factory-startup --disable-autoexec --python-exit-code 1 -P "$V/verify.py" -- --write
"$BL" -b -t 2 --factory-startup --disable-autoexec --python-exit-code 1 -P "$V/gallery.py" -- --source
"$BL" -b -t 2 --factory-startup --disable-autoexec --python-exit-code 1 -P "$V/gallery.py" --
"$BL" -b -t 2 --factory-startup --disable-autoexec --python-exit-code 1 -P "$V/gallery.py" -- --view reference --out "$V/Reference16.png"
```

[model.py](model.py) 复用 [woodland/build.py](../woodland/build.py) 的网格、遮蔽、法线和 GLB 导出流程。[vein_shapes.py](vein_shapes.py) 负责共用岩晶、菌菇和曲木，[excavation.py](excavation.py) 负责新增 10 件。遗骨岩沿用 [bone_relief.py](bone_relief.py) 的颅骨隐式曲面和 `Hollow` 凹陷涂装。

[verify.py](verify.py) 不带 `--write` 时只核对已有清单。核图可给 `gallery.py` 传入 `--draft --view board --out /private/tmp/vein-board.png 25 26 27`。其他视角有 `front`、`left`、`right`、`back`、`top` 和 `under`。

Blender 5.3.1 回读合计 271,148 个三角面。34 件均已核对原点、尺寸、法线、顶点色、发光材质和三角面数，未检出近零面积三角面。独立源零件的边均为流形，未检出单个零件内部自交。不同零件在拼接处保留内部交叠。游戏的视角和照明与 Cycles 总览略有差异。

## 分件清单

|编号|摆件|资源 ID|源文件|游戏模型|宽 × 深 × 高（米）|三角面|
|---|---|---|---|---|---:|---:|
|01|晶灯矿洞|`vein_adit`|[BLEND](vein_adit/vein_adit.blend)|[GLB](../../assets/props/twisted_vein/vein_adit/vein_adit.glb)|5.13 × 4.18 × 2.76|15,506|
|02|裂隙晶壁|`vein_reef`|[BLEND](vein_reef/vein_reef.blend)|[GLB](../../assets/props/twisted_vein/vein_reef/vein_reef.glb)|3.22 × 2.41 × 1.90|4,164|
|03|三峰石笋|`vein_needles`|[BLEND](vein_needles/vein_needles.blend)|[GLB](../../assets/props/twisted_vein/vein_needles/vein_needles.glb)|1.64 × 1.16 × 2.18|2,164|
|04|苔石拱门|`vein_arch`|[BLEND](vein_arch/vein_arch.blend)|[GLB](../../assets/props/twisted_vein/vein_arch/vein_arch.glb)|3.59 × 1.95 × 2.49|9,608|
|05|蓝晶木箱|`vein_crate`|[BLEND](vein_crate/vein_crate.blend)|[GLB](../../assets/props/twisted_vein/vein_crate/vein_crate.glb)|1.76 × 1.88 × 1.23|4,484|
|06|铁箍酒桶|`vein_cask`|[BLEND](vein_cask/vein_cask.blend)|[GLB](../../assets/props/twisted_vein/vein_cask/vein_cask.glb)|1.05 × 1.05 × 1.05|9,292|
|07|矿工布袋|`vein_sack`|[BLEND](vein_sack/vein_sack.blend)|[GLB](../../assets/props/twisted_vein/vein_sack/vein_sack.glb)|1.01 × 1.02 × 0.92|1,420|
|08|手提矿灯|`vein_handlamp`|[BLEND](vein_handlamp/vein_handlamp.blend)|[GLB](../../assets/props/twisted_vein/vein_handlamp/vein_handlamp.glb)|0.89 × 0.89 × 1.47|1,528|
|09|蓝晶矿车|`vein_cart`|[BLEND](vein_cart/vein_cart.blend)|[GLB](../../assets/props/twisted_vein/vein_cart/vein_cart.glb)|2.18 × 2.13 × 1.77|12,786|
|10|倾覆金矿车|`vein_spill`|[BLEND](vein_spill/vein_spill.blend)|[GLB](../../assets/props/twisted_vein/vein_spill/vein_spill.glb)|3.10 × 3.16 × 1.59|11,884|
|11|幽蓝菌岩|`vein_cluster`|[BLEND](vein_cluster/vein_cluster.blend)|[GLB](../../assets/props/twisted_vein/vein_cluster/vein_cluster.glb)|2.13 × 1.17 × 1.62|8,462|
|12|幼菇丛|`vein_trio`|[BLEND](vein_trio/vein_trio.blend)|[GLB](../../assets/props/twisted_vein/vein_trio/vein_trio.glb)|1.47 × 1.27 × 1.16|6,786|
|13|短直轨|`vein_track`|[BLEND](vein_track/vein_track.blend)|[GLB](../../assets/props/twisted_vein/vein_track/vein_track.glb)|2.28 × 1.97 × 0.37|2,430|
|14|断裂轨道|`vein_breach`|[BLEND](vein_breach/vein_breach.blend)|[GLB](../../assets/props/twisted_vein/vein_breach/vein_breach.glb)|2.63 × 2.41 × 0.54|2,428|
|15|木挡车器|`vein_buffer`|[BLEND](vein_buffer/vein_buffer.blend)|[GLB](../../assets/props/twisted_vein/vein_buffer/vein_buffer.glb)|2.67 × 2.54 × 1.07|4,876|
|16|金矿堆|`vein_aurum`|[BLEND](vein_aurum/vein_aurum.blend)|[GLB](../../assets/props/twisted_vein/vein_aurum/vein_aurum.glb)|1.83 × 1.34 × 1.43|2,870|
|17|蓝晶矿堆|`vein_azure`|[BLEND](vein_azure/vein_azure.blend)|[GLB](../../assets/props/twisted_vein/vein_azure/vein_azure.glb)|1.74 × 1.22 × 1.25|3,004|
|18|遗骨岩|`vein_skull`|[BLEND](vein_skull/vein_skull.blend)|[GLB](../../assets/props/twisted_vein/vein_skull/vein_skull.glb)|1.61 × 1.64 × 0.86|13,476|
|19|肋骨堆|`vein_ribs`|[BLEND](vein_ribs/vein_ribs.blend)|[GLB](../../assets/props/twisted_vein/vein_ribs/vein_ribs.glb)|1.46 × 1.06 × 0.72|1,430|
|20|矿镐岩|`vein_pick`|[BLEND](vein_pick/vein_pick.blend)|[GLB](../../assets/props/twisted_vein/vein_pick/vein_pick.glb)|1.62 × 1.36 × 1.73|5,858|
|21|绳结灯柱|`vein_post`|[BLEND](vein_post/vein_post.blend)|[GLB](../../assets/props/twisted_vein/vein_post/vein_post.glb)|1.72 × 1.04 × 1.97|4,778|
|22|长柄萤菇|`vein_stems`|[BLEND](vein_stems/vein_stems.blend)|[GLB](../../assets/props/twisted_vein/vein_stems/vein_stems.glb)|1.74 × 1.15 × 1.77|8,670|
|23|菌生树桩|`vein_stump`|[BLEND](vein_stump/vein_stump.blend)|[GLB](../../assets/props/twisted_vein/vein_stump/vein_stump.glb)|2.48 × 2.29 × 1.25|23,338|
|24|双刃石笋|`vein_spire`|[BLEND](vein_spire/vein_spire.blend)|[GLB](../../assets/props/twisted_vein/vein_spire/vein_spire.glb)|1.96 × 1.45 × 2.07|3,310|
|25|裂光轨道矿洞|`vein_rift_gate`|[BLEND](vein_rift_gate/vein_rift_gate.blend)|[GLB](../../assets/props/twisted_vein/vein_rift_gate/vein_rift_gate.glb)|4.05 × 3.49 × 2.56|12,362|
|26|月钩岩矿车|`vein_moon_cart`|[BLEND](vein_moon_cart/vein_moon_cart.blend)|[GLB](../../assets/props/twisted_vein/vein_moon_cart/vein_moon_cart.glb)|2.30 × 2.21 × 1.64|13,216|
|27|回弯矿轨|`vein_curl_rail`|[BLEND](vein_curl_rail/vein_curl_rail.blend)|[GLB](../../assets/props/twisted_vein/vein_curl_rail/vein_curl_rail.glb)|3.11 × 3.39 × 0.71|7,476|
|28|绳钩绞盘|`vein_winch`|[BLEND](vein_winch/vein_winch.blend)|[GLB](../../assets/props/twisted_vein/vein_winch/vein_winch.glb)|2.26 × 1.49 × 1.44|18,802|
|29|涡晶竖井|`vein_shaft`|[BLEND](vein_shaft/vein_shaft.blend)|[GLB](../../assets/props/twisted_vein/vein_shaft/vein_shaft.glb)|2.52 × 2.52 × 1.74|8,238|
|30|裂岩长镐|`vein_fissure_pick`|[BLEND](vein_fissure_pick/vein_fissure_pick.blend)|[GLB](../../assets/props/twisted_vein/vein_fissure_pick/vein_fissure_pick.glb)|2.39 × 1.94 × 0.57|5,712|
|31|涡火矿灯|`vein_vortex_lamp`|[BLEND](vein_vortex_lamp/vein_vortex_lamp.blend)|[GLB](../../assets/props/twisted_vein/vein_vortex_lamp/vein_vortex_lamp.glb)|1.22 × 0.96 × 1.44|8,768|
|32|倾倒金矿桶|`vein_ore_keg`|[BLEND](vein_ore_keg/vein_ore_keg.blend)|[GLB](../../assets/props/twisted_vein/vein_ore_keg/vein_ore_keg.glb)|2.03 × 1.83 × 1.08|14,712|
|33|晶眼矿盔|`vein_survey_helm`|[BLEND](vein_survey_helm/vein_survey_helm.blend)|[GLB](../../assets/props/twisted_vein/vein_survey_helm/vein_survey_helm.glb)|1.67 × 1.62 × 0.98|11,110|
|34|卷翘矿轨|`vein_coil_track`|[BLEND](vein_coil_track/vein_coil_track.blend)|[GLB](../../assets/props/twisted_vein/vein_coil_track/vein_coil_track.glb)|2.70 × 1.54 × 1.21|6,200|
