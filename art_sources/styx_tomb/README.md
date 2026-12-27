# 冥河墓穴 · 事件板摆件

依据委托人提供的图 10 至 15，在本地用 Blender 5.3.1 重新建模供本项目使用。每格作为一件可旋转摆件，编号从左到右、从上到下。图 13 补充图 12 的俯视细节，图 14 补充图 11 的俯视细节。图 15 的九款冰封变体独立导出。未上传参考图，未引入外部模型或图像贴图。

打开 [StyxTomb.blend](StyxTomb.blend) 可比较 36 件摆件的实际比例。每件都有独立集合和同名空物体父级，选父级移动整件。总场景从各独立源文件载入副本，手动编辑不会双向同步。下方预览均由独立 Blender 进程重新导入 GLB 渲染，逐格适配画幅，用于看细节。游戏中使用事件板的灯光、透明材质和像素投影，显示效果会有差异。

## 结构与假设

- 每件模型保留同格的附属物。按森林与商店现有同类物品的尺度分档，保留参考图略偏转的朝向。GLB 2.0 以米为单位，底面中心为原点，Y 向上，正面朝 +Z。每件只有一个网格，按材质分表面，无相机、灯具、碰撞体和动画。
- 参考图未展示的底部、背部和内部按立体摆件补齐，包括盾牌握带、石龛背墙、棺内垫、双侧肋骨和翼背。墓道用高于地面的实心台阶表现向内下降。分件接合处允许内部搭接。
- [atelier.py](atelier.py) 调用 [森林摆件工具](../woodland/build.py) 的网格、柔化法线、局部遮蔽、顶点色烘焙和 GLB 导出。大块砌石在原有面内补采样点，绘制磨边与石纹。颜色写入 `Pigment` 并导出为 `COLOR_0`，无图像纹理，无需 UV。
- [bones.py](bones.py) 复用 [矿脉等值面提取](../twisted_vein/bone_relief.py)，按本组轮廓重塑颅骨、眼窝、鼻腔和长骨关节。[flowers.py](flowers.py) 用带厚度的弯曲瓣片组成玫瑰和彼岸花。
- [royal.py](royal.py) 中的冠饰、先王面容、剑、烛头和爪足供 [sepulchres.py](sepulchres.py) 与 [cemetery.py](cemetery.py) 复用。石棺共用棺壁与内腔，翼碑沿用 [frostwork.py](frostwork.py) 的分层翼羽。
- 金属、宝石、石材、布木和骨件使用事件板已有材质名。冰挂用连续冰芯和独立 `Clear glass` 透明壳，沙漏内另建蓝砂。烛台的 `Lantern`、`Lamplight`，火盆的 `Firelight` 及墓道的 `Verdigris` 保留各自的发光表面，供 [事件板视图](../../scripts/ui/event_decor_view.gd) 识别。

## 重建与检查

从项目根目录运行。生成器会覆盖目标分件源文件和 GLB，手工修改请先另存。第一条生成命令末尾可加序号，例如 `-- 26 30` 仅重建两款半启石棺。总场景、清单和预览需分别更新。

```sh
BL="$HOME/Library/Application Support/Steam/steamapps/common/Blender/Blender.app/Contents/MacOS/Blender"
SRC="art_sources/styx_tomb"
styx_blender() {
  "$BL" -b --factory-startup --disable-autoexec -t 2 --python-exit-code 1 -P "$@"
}
styx_blender "$SRC/model.py" --
styx_blender "$SRC/inspect_models.py" -- --manifest
styx_blender "$SRC/gallery.py" -- "$SRC/StyxTomb.blend" --source
styx_blender "$SRC/gallery.py" -- "$SRC/StyxTomb_10.png" 1 2 3 4 5 6 7 8 9 --res 386 --samples 8 --elevation 40
styx_blender "$SRC/gallery.py" -- "$SRC/StyxTomb_11.png" 10 11 12 13 14 15 16 17 18 --res 386 --samples 8 --elevation 32
styx_blender "$SRC/gallery.py" -- "$SRC/StyxTomb_12.png" 19 20 21 22 23 24 25 26 27 --res 386 --samples 8 --elevation 35
styx_blender "$SRC/gallery.py" -- "$SRC/StyxTomb_15.png" 28 29 30 31 32 33 34 35 36 --res 386 --samples 8 --elevation 37
```

编号与名称见 [labels.json](labels.json)。[inspect_models.py](inspect_models.py) 检查分件封闭性、朝向、孤立点、重叠三角形、同一分件的自相交和离地间隙，并回读导出模型核对法线、底心、材质和顶点色。36 件共有 1,193 个可编辑网格部件，导出合计 299,002 个三角面。独立 `check_glb`、`uv_check` 复查无近零面积三角面或贴图 UV 问题。另检查了相反斜角、背面、俯视及底面。Godot 导入、目录注册和场景验收由项目主流程统一处理。

[manifest.json](manifest.json) 记录逐件的字节数、材质、尺寸及 SHA-256。下表尺寸为宽 × 深 × 高，单位为米。

## 图 10 · 遗骨与花祭

![图 10 顺序的九件 GLB 回读预览](StyxTomb_10.png)

|编号|名称及分件源文件|GLB|宽 × 深 × 高|三角面|
|---:|---|---|---|---:|
|01|[遗骨金链](tomb_crown_bones/tomb_crown_bones.blend)|[tomb_crown_bones](../../assets/props/styx_tomb/tomb_crown_bones/tomb_crown_bones.glb)|1.51 × 1.24 × 0.62|8,416|
|02|[藏骨龛](tomb_ossuary/tomb_ossuary.blend)|[tomb_ossuary](../../assets/props/styx_tomb/tomb_ossuary/tomb_ossuary.glb)|1.86 × 1.51 × 1.71|11,856|
|03|[碎骨瓮](tomb_broken_urn/tomb_broken_urn.blend)|[tomb_broken_urn](../../assets/props/styx_tomb/tomb_broken_urn/tomb_broken_urn.glb)|1.74 × 1.88 × 1.08|9,378|
|04|[凝霜沙漏](tomb_hourglass/tomb_hourglass.blend)|[tomb_hourglass](../../assets/props/styx_tomb/tomb_hourglass/tomb_hourglass.glb)|1.33 × 1.42 × 0.83|14,064|
|05|[祈祷天使](tomb_angel/tomb_angel.blend)|[tomb_angel](../../assets/props/styx_tomb/tomb_angel/tomb_angel.glb)|1.56 × 1.03 × 1.33|14,032|
|06|[封冻圣池](tomb_frozen_pool/tomb_frozen_pool.blend)|[tomb_frozen_pool](../../assets/props/styx_tomb/tomb_frozen_pool/tomb_frozen_pool.glb)|1.73 × 1.75 × 0.65|5,784|
|07|[彼岸花](tomb_lilies/tomb_lilies.blend)|[tomb_lilies](../../assets/props/styx_tomb/tomb_lilies/tomb_lilies.glb)|1.45 × 1.03 × 1.32|8,938|
|08|[骷髅玫瑰](tomb_rose_skull/tomb_rose_skull.blend)|[tomb_rose_skull](../../assets/props/styx_tomb/tomb_rose_skull/tomb_rose_skull.glb)|1.50 × 1.37 × 1.12|13,674|
|09|[花藤王阶](tomb_flower_steps/tomb_flower_steps.blend)|[tomb_flower_steps](../../assets/props/styx_tomb/tomb_flower_steps/tomb_flower_steps.glb)|1.69 × 1.70 × 0.71|7,342|

## 图 11 · 王室遗物

![图 11 顺序的九件 GLB 回读预览](StyxTomb_11.png)

|编号|名称及分件源文件|GLB|宽 × 深 × 高|三角面|
|---:|---|---|---|---:|
|10|[紫绒王冠](tomb_crown/tomb_crown.blend)|[tomb_crown](../../assets/props/styx_tomb/tomb_crown/tomb_crown.glb)|1.42 × 1.40 × 0.67|7,172|
|11|[王室剑盾](tomb_sword_shield/tomb_sword_shield.blend)|[tomb_sword_shield](../../assets/props/styx_tomb/tomb_sword_shield/tomb_sword_shield.glb)|1.75 × 1.27 × 1.62|3,146|
|12|[双耳灵瓮](tomb_urn/tomb_urn.blend)|[tomb_urn](../../assets/props/styx_tomb/tomb_urn/tomb_urn.glb)|1.21 × 0.87 × 1.24|4,198|
|13|[三枝烛台](tomb_candelabrum/tomb_candelabrum.blend)|[tomb_candelabrum](../../assets/props/styx_tomb/tomb_candelabrum/tomb_candelabrum.glb)|1.26 × 0.63 × 1.39|13,590|
|14|[幽焰火盆](tomb_soul_fire/tomb_soul_fire.blend)|[tomb_soul_fire](../../assets/props/styx_tomb/tomb_soul_fire/tomb_soul_fire.glb)|1.66 × 1.66 × 1.22|7,656|
|15|[陪葬宝箱](tomb_treasure/tomb_treasure.blend)|[tomb_treasure](../../assets/props/styx_tomb/tomb_treasure/tomb_treasure.glb)|1.77 × 1.83 × 1.31|8,556|
|16|[权杖宝球](tomb_regalia/tomb_regalia.blend)|[tomb_regalia](../../assets/props/styx_tomb/tomb_regalia/tomb_regalia.glb)|1.51 × 1.16 × 0.97|5,802|
|17|[先王金面](tomb_mask/tomb_mask.blend)|[tomb_mask](../../assets/props/styx_tomb/tomb_mask/tomb_mask.glb)|1.64 × 1.36 × 1.00|3,804|
|18|[倾倒花瓶](tomb_vase/tomb_vase.blend)|[tomb_vase](../../assets/props/styx_tomb/tomb_vase/tomb_vase.glb)|1.51 × 1.64 × 0.73|12,296|

## 图 12 · 王陵与墓道

![图 12 顺序的九件 GLB 回读预览](StyxTomb_12.png)

|编号|名称及分件源文件|GLB|宽 × 深 × 高|三角面|
|---:|---|---|---|---:|
|19|[先王石棺](tomb_king/tomb_king.blend)|[tomb_king](../../assets/props/styx_tomb/tomb_king/tomb_king.glb)|2.04 × 2.26 × 1.08|9,934|
|20|[王陵石门](tomb_vault/tomb_vault.blend)|[tomb_vault](../../assets/props/styx_tomb/tomb_vault/tomb_vault.glb)|2.23 × 1.59 × 1.86|3,302|
|21|[冠狮石像](tomb_lion/tomb_lion.blend)|[tomb_lion](../../assets/props/styx_tomb/tomb_lion/tomb_lion.glb)|1.58 × 1.68 × 1.36|12,166|
|22|[王徽墓碑](tomb_stele/tomb_stele.blend)|[tomb_stele](../../assets/props/styx_tomb/tomb_stele/tomb_stele.glb)|1.42 × 1.19 × 1.43|2,602|
|23|[幽冥墓道](tomb_descent/tomb_descent.blend)|[tomb_descent](../../assets/props/styx_tomb/tomb_descent/tomb_descent.glb)|2.22 × 2.28 × 0.65|7,496|
|24|[王室祭坛](tomb_altar/tomb_altar.blend)|[tomb_altar](../../assets/props/styx_tomb/tomb_altar/tomb_altar.glb)|2.11 × 1.55 × 1.28|8,456|
|25|[苔覆断柱](tomb_column/tomb_column.blend)|[tomb_column](../../assets/props/styx_tomb/tomb_column/tomb_column.glb)|1.66 × 0.96 × 1.02|3,742|
|26|[半启石棺](tomb_open_coffin/tomb_open_coffin.blend)|[tomb_open_coffin](../../assets/props/styx_tomb/tomb_open_coffin/tomb_open_coffin.glb)|1.81 × 1.41 × 0.77|6,820|
|27|[陵园铁栏](tomb_fence/tomb_fence.blend)|[tomb_fence](../../assets/props/styx_tomb/tomb_fence/tomb_fence.glb)|2.17 × 1.07 × 1.11|2,220|

## 图 15 · 冰霜变体

![图 15 顺序的九件 GLB 回读预览](StyxTomb_15.png)

|编号|名称及分件源文件|GLB|宽 × 深 × 高|三角面|
|---:|---|---|---|---:|
|28|[霜封王冠棺](tomb_frost_crown/tomb_frost_crown.blend)|[tomb_frost_crown](../../assets/props/styx_tomb/tomb_frost_crown/tomb_frost_crown.glb)|2.00 × 2.20 × 0.73|6,594|
|29|[霜封骑士棺](tomb_frost_knight/tomb_frost_knight.blend)|[tomb_frost_knight](../../assets/props/styx_tomb/tomb_frost_knight/tomb_frost_knight.glb)|2.04 × 2.31 × 1.10|10,832|
|30|[霜封半启棺](tomb_frost_coffin/tomb_frost_coffin.blend)|[tomb_frost_coffin](../../assets/props/styx_tomb/tomb_frost_coffin/tomb_frost_coffin.glb)|1.81 × 1.42 × 0.82|9,908|
|31|[霜封百合碑](tomb_frost_lily/tomb_frost_lily.blend)|[tomb_frost_lily](../../assets/props/styx_tomb/tomb_frost_lily/tomb_frost_lily.glb)|1.42 × 1.10 × 1.43|4,354|
|32|[霜封翼碑](tomb_frost_wings/tomb_frost_wings.blend)|[tomb_frost_wings](../../assets/props/styx_tomb/tomb_frost_wings/tomb_frost_wings.glb)|1.77 × 1.14 × 1.41|8,526|
|33|[霜封十字碑](tomb_frost_cross/tomb_frost_cross.blend)|[tomb_frost_cross](../../assets/props/styx_tomb/tomb_frost_cross/tomb_frost_cross.glb)|1.37 × 0.73 × 1.77|4,254|
|34|[霜覆遗骨](tomb_frost_bones/tomb_frost_bones.blend)|[tomb_frost_bones](../../assets/props/styx_tomb/tomb_frost_bones/tomb_frost_bones.glb)|1.46 × 1.02 × 0.80|7,932|
|35|[霜覆颅堆](tomb_frost_skulls/tomb_frost_skulls.blend)|[tomb_frost_skulls](../../assets/props/styx_tomb/tomb_frost_skulls/tomb_frost_skulls.glb)|1.58 × 1.22 × 1.14|19,016|
|36|[霜覆肋骨](tomb_frost_ribs/tomb_frost_ribs.blend)|[tomb_frost_ribs](../../assets/props/styx_tomb/tomb_frost_ribs/tomb_frost_ribs.glb)|1.76 × 1.46 × 0.77|11,144|
