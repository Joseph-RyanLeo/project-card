# 灵染之森 · 01–47

[总场景](Woodland.blend)　[全组预览](Woodland.png)　[图一对照](Forest_I.png)　[图二对照](Forest_II.png)　[实测清单](manifest.json)

![47 件 GLB 的回读总览](Woodland.png)

总览按编号分七排，以相同的米制比例拍摄。两页九宫格按参考图逐格排列，每格等比放大到适合观察的大小。三张图均在独立的 Blender 进程中从游戏 GLB 回读渲染。图中的地面、灯光和相机仅供预览。

## 参考图与分件

两页参考图由用户提供，本次在本地重新建模。保留原 01–33 的全部 ID、品名和三轴尺寸。01–33 的初始造型另参考用户提供的 `codex-clipboard-ab284fb2-dce6-4c9a-aeb0-f662c4fd0fba.png`。未上传或随包附带原图，未引入外部模型。背面、底部、井壁、木壳内侧、车轴和颅骨内腔依照可旋转摆件的用途补全。

|图序|左|中|右|
|---|---|---|---|
|图一上排|34 灵火林舍|06 青藤符文拱门|35 守林石鸮|
|图一中排|36 引路灯牌|37 灵泉井|38 断盾誓剑|
|图一下排|39 苔木推车|40 鹿骨灵火|41 花间符径|
|图二上排|42 卷顶冷杉|43 藏火古树|44 垂叶灵柳|
|图二中排|13 年轮树桩|11 空心菌木|45 萤火苔岩|
|图二下排|46 白斑青菇|47 露珠莓丛|25 紫风铃|

- **原位升级**　06 用五块拱券和单侧盘根，11 增加破裂内壁、蓝菌和发光树液，13 增加断面符纹与层架菌，25 改为垂坠花瓣和发光花心。四件的尺寸由 [catalog.py](catalog.py) 的 `bounds` 固定。11 后端木刺按「雨后伐木记」的投影边界收短，保留原有底心。
- **独立造型**　36 将曲枝、双向指示牌和吊灯组合，原 16、18 仍可单独使用。42 的三层反卷树冠、43 的藏火树洞、44 的垂叶枝组与原树种并存。46 的白色斑点为哑光，47 以蓝莓和青色露珠区别于 21 的红果。
- **编辑**　用 Blender 5.3.1 打开总场景，选中与编号同名的空物体即可移动整组。各目录有独立的可编辑源文件。总场景装入分件的副本，手工编辑不会自动双向同步。03–05、20、21 的 `Canopy` 已焊接，面属性 `leaf_index` 记录来源。苔面与石体共边的部分直接在宿主网格的 `Pigment` 层编辑。

## 游戏资源与涂装

每件 GLB 2.0 位于 `res://assets/props/woodland/ID/ID.glb`。单位为米，原点在底面中心，Y 向上，正面朝 +Z。每件只有一个网格，按材质分表面。没有相机、灯具、碰撞体、动画、贴图或外部依赖。顶点色 `Pigment` 导出到 `COLOR_0`，无需 UV。已有的 [导入脚本](../../scripts/tools/woodland_import.gd) 与 [布景视图](../../scripts/ui/event_decor_view.gd) 负责应用顶点色、发光与粒子。

[build.py](build.py) 提供网格、挤出、树干、岩块、定标、法线、遮蔽和导出。[spirit.py](spirit.py) 处理两图的 18 款造型，包括沿树干和颅骨切出的真实凹腔。[pigment.py](pigment.py) 在森林生成时将旧色映射到青绿、灰紫、灰褐和黄绿，并按发光部件的实际位置给相邻顶点加上冷色反光。其他系列沿用各自的调色回调。

|材质|用途|
|---|---|
|`Dry paint`、`Stone`、`Polished`|木材、植被、骨、皮革、岩石和抛光金属，粗糙度依次为 0.78、0.94、0.33|
|`Verdigris`|青色嵌纹和裂隙，23 保留原有独立发光斑点|
|`Gill`、`Firefly`|11、39 的蓝菌和 23 的发光菌盖|
|`Firelight`、`Lamplight`、`Lantern`|灵火、灯窗、发光花心、露珠及 33 的暖色烛火|

## 重建与检查

从项目根目录运行下列命令。构建会覆盖选择的源文件和导出文件，手工编辑应另存。第一条构建命令在末尾加 `6 34` 可只生成拱门和林舍。构建和渲染都只需 Blender。最后一条检查复用本机 `blender-game-art` 的 `check_glb.py`，若安装目录不同，可加 `--checker /绝对路径/check_glb.py`。

```sh
BL="$HOME/Library/Application Support/Steam/steamapps/common/Blender/Blender.app/Contents/MacOS/Blender"
woodland_blender() {
    "$BL" -b --factory-startup --disable-autoexec -t 2 --python-exit-code 1 -P "art_sources/woodland/$1.py" -- "${@:2}"
}
woodland_blender build
woodland_blender gallery --source
woodland_blender gallery art_sources/woodland/Woodland.png
woodland_blender gallery art_sources/woodland/Forest_I.png --sheet 1
woodland_blender gallery art_sources/woodland/Forest_II.png --sheet 2
woodland_blender verify
```

[gallery.py](gallery.py) 支持 `--draft` 低采样预览、`--inspect 6,11,13` 选件以及 `--view left`、`reverse`、`back`、`top`、`under` 逐向检查。[verify.py](verify.py) 默认只读，检查总场景、分件网格和 GLB 回读结果。主动更新版本后用 `woodland_blender verify --write` 刷新清单，仍会核对既有尺寸。

本版回读 47 份 GLB，共 346,296 个三角面、1,781 个可编辑网格部件。检查了法线、底心、材质、顶点色、三角面面积、非流形边、单部件自交以及分件接触。木榫、植被和嵌纹在连接处保留内部交叠。37 井面的灵火和 43 树洞里的灵火有意悬空。两次相反斜视、背面、顶底及九宫格用来核对轮廓和遮挡。UV 检查未报告错误或警告。清单里的 `size_xyz_m` 是 Blender 回读坐标，依次为宽、深、高。引擎导入和关卡验收由项目统一执行。

## 资产索引

|编号|品名|源文件|游戏模型|宽 × 深 × 高（米）|三角面|版本|
|---|---|---|---|---|---:|---|
|01|大冷杉|[BLEND](01_fir/01_fir.blend)|[GLB](../../assets/props/woodland/01_fir/01_fir.glb)|1.91 × 1.94 × 2.69|7,518|v4|
|02|小冷杉|[BLEND](02_fir_young/02_fir_young.blend)|[GLB](../../assets/props/woodland/02_fir_young/02_fir_young.glb)|1.35 × 1.40 × 2.05|5,594|v4|
|03|盘根古树|[BLEND](03_elder/03_elder.blend)|[GLB](../../assets/props/woodland/03_elder/03_elder.glb)|2.94 × 1.87 × 2.60|10,374|v4|
|04|弯干栎树|[BLEND](04_oak/04_oak.blend)|[GLB](../../assets/props/woodland/04_oak/04_oak.glb)|1.82 × 1.10 × 1.84|8,362|v4|
|05|小栎树|[BLEND](05_sapling/05_sapling.blend)|[GLB](../../assets/props/woodland/05_sapling/05_sapling.glb)|1.33 × 0.88 × 1.36|7,096|v4|
|06|青藤符文拱门|[BLEND](06_gateway/06_gateway.blend)|[GLB](../../assets/props/woodland/06_gateway/06_gateway.glb)|2.71 × 1.11 × 2.15|5,560|v4|
|07|苔覆巨岩|[BLEND](07_bluff/07_bluff.blend)|[GLB](../../assets/props/woodland/07_bluff/07_bluff.glb)|2.48 × 1.64 × 1.12|4,898|v4|
|08|双生苔石|[BLEND](08_crag/08_crag.blend)|[GLB](../../assets/props/woodland/08_crag/08_crag.glb)|1.21 × 0.82 × 0.74|3,754|v4|
|09|叠石路标|[BLEND](09_cairn/09_cairn.blend)|[GLB](../../assets/props/woodland/09_cairn/09_cairn.glb)|1.13 × 0.94 × 1.09|2,230|v4|
|10|螺旋碑|[BLEND](10_waystone/10_waystone.blend)|[GLB](../../assets/props/woodland/10_waystone/10_waystone.glb)|1.23 × 1.23 × 1.19|6,438|v4|
|11|空心菌木|[BLEND](11_log/11_log.blend)|[GLB](../../assets/props/woodland/11_log/11_log.glb)|2.21 × 1.77 × 1.44|9,198|v4|
|12|劈裂枯木|[BLEND](12_snag/12_snag.blend)|[GLB](../../assets/props/woodland/12_snag/12_snag.glb)|1.93 × 1.86 × 1.15|12,838|v4|
|13|年轮树桩|[BLEND](13_stump/13_stump.blend)|[GLB](../../assets/props/woodland/13_stump/13_stump.glb)|1.96 × 1.95 × 0.92|10,924|v4|
|14|幼树桩|[BLEND](14_stump_small/14_stump_small.blend)|[GLB](../../assets/props/woodland/14_stump_small/14_stump_small.glb)|1.08 × 1.05 × 0.44|9,616|v4|
|15|拱形老根|[BLEND](15_root/15_root.blend)|[GLB](../../assets/props/woodland/15_root/15_root.glb)|2.35 × 0.57 × 1.34|4,392|v4|
|16|双向木牌|[BLEND](16_directions/16_directions.blend)|[GLB](../../assets/props/woodland/16_directions/16_directions.glb)|1.36 × 0.91 × 1.81|6,596|v4|
|17|绳扎围栏|[BLEND](17_fence/17_fence.blend)|[GLB](../../assets/props/woodland/17_fence/17_fence.glb)|2.17 × 0.77 × 1.31|7,790|v4|
|18|提灯路柱|[BLEND](18_lantern/18_lantern.blend)|[GLB](../../assets/props/woodland/18_lantern/18_lantern.glb)|1.56 × 0.87 × 1.84|6,552|v4|
|19|环刺荆棘|[BLEND](19_briar/19_briar.blend)|[GLB](../../assets/props/woodland/19_briar/19_briar.glb)|2.07 × 1.17 × 1.12|15,302|v4|
|20|翡翠灌木|[BLEND](20_shrub/20_shrub.blend)|[GLB](../../assets/props/woodland/20_shrub/20_shrub.glb)|1.49 × 1.49 × 0.99|1,832|v4|
|21|红果灌木|[BLEND](21_holly/21_holly.blend)|[GLB](../../assets/props/woodland/21_holly/21_holly.glb)|1.42 × 1.44 × 1.08|4,374|v4|
|22|赤伞菇|[BLEND](22_toadstools/22_toadstools.blend)|[GLB](../../assets/props/woodland/22_toadstools/22_toadstools.glb)|1.27 × 1.06 × 1.22|7,966|v4|
|23|萤蓝菇|[BLEND](23_glowcaps/23_glowcaps.blend)|[GLB](../../assets/props/woodland/23_glowcaps/23_glowcaps.glb)|0.98 × 0.86 × 0.89|7,806|v4|
|24|白雏菊|[BLEND](24_daisies/24_daisies.blend)|[GLB](../../assets/props/woodland/24_daisies/24_daisies.glb)|1.18 × 1.00 × 1.00|5,564|v4|
|25|紫风铃|[BLEND](25_bells/25_bells.blend)|[GLB](../../assets/props/woodland/25_bells/25_bells.glb)|1.14 × 0.94 × 1.46|5,154|v4|
|26|橡果|[BLEND](26_acorns/26_acorns.blend)|[GLB](../../assets/props/woodland/26_acorns/26_acorns.glb)|1.13 × 0.83 × 0.84|4,098|v4|
|27|栗实|[BLEND](27_chestnuts/27_chestnuts.blend)|[GLB](../../assets/props/woodland/27_chestnuts/27_chestnuts.glb)|1.00 × 0.92 × 0.60|2,016|v4|
|28|松果|[BLEND](28_cone/28_cone.blend)|[GLB](../../assets/props/woodland/28_cone/28_cone.glb)|0.67 × 0.64 × 0.71|5,260|v4|
|29|蓝莓|[BLEND](29_berries/29_berries.blend)|[GLB](../../assets/props/woodland/29_berries/29_berries.glb)|0.94 × 0.85 × 0.79|2,168|v4|
|30|阔叶草|[BLEND](30_herb/30_herb.blend)|[GLB](../../assets/props/woodland/30_herb/30_herb.glb)|1.07 × 1.02 × 0.80|2,668|v4|
|31|卷芽蕨|[BLEND](31_fern/31_fern.blend)|[GLB](../../assets/props/woodland/31_fern/31_fern.glb)|1.46 × 1.46 × 1.32|13,488|v4|
|32|行囊|[BLEND](32_satchel/32_satchel.blend)|[GLB](../../assets/props/woodland/32_satchel/32_satchel.glb)|1.30 × 1.28 × 1.19|5,472|v4|
|33|叶纹小祠|[BLEND](33_shrine/33_shrine.blend)|[GLB](../../assets/props/woodland/33_shrine/33_shrine.glb)|2.32 × 2.14 × 1.62|7,604|v4|
|34|灵火林舍|[BLEND](34_spirit_cottage/34_spirit_cottage.blend)|[GLB](../../assets/props/woodland/34_spirit_cottage/34_spirit_cottage.glb)|2.64 × 2.64 × 1.95|14,980|v1|
|35|守林石鸮|[BLEND](35_owl/35_owl.blend)|[GLB](../../assets/props/woodland/35_owl/35_owl.glb)|1.41 × 1.46 × 1.55|14,912|v1|
|36|引路灯牌|[BLEND](36_trail_lamp/36_trail_lamp.blend)|[GLB](../../assets/props/woodland/36_trail_lamp/36_trail_lamp.glb)|1.66 × 0.72 × 1.90|5,574|v1|
|37|灵泉井|[BLEND](37_spring/37_spring.blend)|[GLB](../../assets/props/woodland/37_spring/37_spring.glb)|1.96 × 1.99 × 0.95|9,260|v1|
|38|断盾誓剑|[BLEND](38_oathblade/38_oathblade.blend)|[GLB](../../assets/props/woodland/38_oathblade/38_oathblade.glb)|1.75 × 1.11 × 1.80|6,736|v1|
|39|苔木推车|[BLEND](39_handcart/39_handcart.blend)|[GLB](../../assets/props/woodland/39_handcart/39_handcart.glb)|2.14 × 2.06 × 1.09|14,488|v1|
|40|鹿骨灵火|[BLEND](40_stag/40_stag.blend)|[GLB](../../assets/props/woodland/40_stag/40_stag.glb)|1.58 × 1.38 × 1.14|12,874|v1|
|41|花间符径|[BLEND](41_rune_path/41_rune_path.blend)|[GLB](../../assets/props/woodland/41_rune_path/41_rune_path.glb)|1.71 × 1.88 × 0.48|8,678|v1|
|42|卷顶冷杉|[BLEND](42_curl_fir/42_curl_fir.blend)|[GLB](../../assets/props/woodland/42_curl_fir/42_curl_fir.glb)|1.94 × 1.94 × 2.30|5,068|v1|
|43|藏火古树|[BLEND](43_hollow_tree/43_hollow_tree.blend)|[GLB](../../assets/props/woodland/43_hollow_tree/43_hollow_tree.glb)|2.93 × 2.10 × 2.17|6,018|v1|
|44|垂叶灵柳|[BLEND](44_willow/44_willow.blend)|[GLB](../../assets/props/woodland/44_willow/44_willow.glb)|2.55 × 1.39 × 2.33|7,964|v1|
|45|萤火苔岩|[BLEND](45_wisp_rock/45_wisp_rock.blend)|[GLB](../../assets/props/woodland/45_wisp_rock/45_wisp_rock.glb)|1.71 × 1.22 × 1.10|6,698|v1|
|46|白斑青菇|[BLEND](46_spotted_caps/46_spotted_caps.blend)|[GLB](../../assets/props/woodland/46_spotted_caps/46_spotted_caps.glb)|1.19 × 0.90 × 0.99|5,682|v1|
|47|露珠莓丛|[BLEND](47_dewberry/47_dewberry.blend)|[GLB](../../assets/props/woodland/47_dewberry/47_dewberry.glb)|1.32 × 1.38 × 0.83|6,862|v1|
