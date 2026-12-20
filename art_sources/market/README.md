# 商店货摊 · 43 组事件板摆件

![GLB 回读总览](Market.png)

依据委托人提供的商店示意图 `codex-clipboard-6c516ab4-f27a-4798-b4e2-283a1cacda76.png` 在本地用 Blender 5.3.1 建模，供本项目使用。无外部图片或模型依赖。按图中摆放的组合拆分，三叠酒桶、补丁布袋和柜台各算一组，五种药瓶分开。背面、内侧与底面按可旋转的棋子补全。皮毯毛束和徽记做了造型简化。火光为静态发光涂装。

[可编辑总场景](Market.blend) 按组保存集合和父级，分件源文件与总场景互相独立。图鉴通过重新导入 43 份 GLB 渲染，和游戏里的俯视镜头、光照会略有差异。按参考图每 100 像素约 1 米设置尺寸，GLB 使用 Y 向上、底部中心原点，正面大致朝 +Z，保留图中的摆放方向。每份 GLB 是单网格，分表面保留材质，不带摄影棚和动画。局部颜色和环境遮蔽写入 Pigment 顶点色，导出为 COLOR_0，无需 UV。部件接合处允许内部重叠，药液在透明壳内部独立建模。

## 使用

通过开发工具打开事件板布景编辑器，在左下「商店」分类单独摆放，或点击右侧「商店货摊」创建一套布景。编辑位置、角度和概率后保存。详见[编辑器说明](../../docs/EVENT_DECOR_EDITOR.md)。

| 材质 | Blender 粗糙度 | 事件板处理 |
|---|---:|---|
| 木、皮、布、绳、纸、蜡 | 0.78 | 高光系数 0.06 |
| 石材 | 0.94 | 高光系数 0.012 |
| 金色包边、抛光金属 | 0.265、0.33 | 高光系数 1.0 |
| 宝石、药液 | 0.19、0.16 | 高光系数 1.0 |
| 透明瓶壁 | 0.118 | 独立透明着色器，强化边缘和高光 |

## 重建与检查

生成器复用森林摆件的网格、涂装和导出工具。在项目根目录运行下列命令。第一条末尾可加编号，如 `-- 10 11`。重建会覆盖所选源文件和 GLB，手工修改的文件请先另存。总场景和图鉴需另行更新。

```sh
blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P art_sources/market/model.py --
blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P art_sources/woodland/gallery.py -- --source --market
blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P art_sources/woodland/gallery.py -- art_sources/market/Market.png --market
python3 tools/run_godot.py --check-errors -- --headless --import
python3 tools/run_godot.py --check-errors -- --script res://tests/event_decor_editor_test.gd
```

GLB 回读合计 214,524 个三角面，未发现近零面积三角面，底面高度均为零。每组文件的尺寸、材质及 SHA-256 见 [manifest.json](manifest.json)。

| 编号 | 摆件 | 文件 | 三角面 |
|---:|---|---|---:|
| 1 | 铁角大木箱 | [market_freight](market_freight/market_freight.blend) · [GLB](../../assets/props/market/market_freight/market_freight.glb) | 6,384 |
| 2 | 中号货箱 | [market_crate](market_crate/market_crate.blend) · [GLB](../../assets/props/market/market_crate/market_crate.glb) | 6,384 |
| 3 | 小货箱 | [market_parcel](market_parcel/market_parcel.blend) · [GLB](../../assets/props/market/market_parcel/market_parcel.glb) | 3,648 |
| 4 | 三叠酒桶 | [market_barrels](market_barrels/market_barrels.blend) · [GLB](../../assets/props/market/market_barrels/market_barrels.glb) | 19,860 |
| 5 | 开盖百货箱 | [market_stock](market_stock/market_stock.blend) · [GLB](../../assets/props/market/market_stock/market_stock.glb) | 10,520 |
| 6 | 蓝金宝箱 | [market_treasury](market_treasury/market_treasury.blend) · [GLB](../../assets/props/market/market_treasury/market_treasury.glb) | 10,372 |
| 7 | 补丁布袋 | [market_sacks](market_sacks/market_sacks.blend) · [GLB](../../assets/props/market/market_sacks/market_sacks.glb) | 6,252 |
| 8 | 星印金币 | [market_coins](market_coins/market_coins.blend) · [GLB](../../assets/props/market/market_coins/market_coins.glb) | 4,000 |
| 9 | 金锭堆 | [market_bullion](market_bullion/market_bullion.blend) · [GLB](../../assets/props/market/market_bullion/market_bullion.glb) | 180 |
| 10 | 绯红圆瓶 | [market_ruby](market_ruby/market_ruby.blend) · [GLB](../../assets/props/market/market_ruby/market_ruby.glb) | 5,656 |
| 11 | 紫晶方瓶 | [market_amethyst](market_amethyst/market_amethyst.blend) · [GLB](../../assets/props/market/market_amethyst/market_amethyst.glb) | 1,772 |
| 12 | 翡翠药瓶 | [market_lime](market_lime/market_lime.blend) · [GLB](../../assets/props/market/market_lime/market_lime.glb) | 1,772 |
| 13 | 缚绳蓝瓶 | [market_tide](market_tide/market_tide.blend) · [GLB](../../assets/props/market/market_tide/market_tide.glb) | 9,868 |
| 14 | 琥珀试剂 | [market_sun](market_sun/market_sun.blend) · [GLB](../../assets/props/market/market_sun/market_sun.glb) | 2,676 |
| 15 | 草药研钵 | [market_mortar](market_mortar/market_mortar.blend) · [GLB](../../assets/props/market/market_mortar/market_mortar.glb) | 6,736 |
| 16 | 紫水晶簇 | [market_quartz](market_quartz/market_quartz.blend) · [GLB](../../assets/props/market/market_quartz/market_quartz.glb) | 3,166 |
| 17 | 紫金法典 | [market_tome](market_tome/market_tome.blend) · [GLB](../../assets/props/market/market_tome/market_tome.glb) | 1,364 |
| 18 | 紫晶誓约 | [market_oath](market_oath/market_oath.blend) · [GLB](../../assets/props/market/market_oath/market_oath.glb) | 2,076 |
| 19 | 银羽短锋 | [market_swift](market_swift/market_swift.blend) · [GLB](../../assets/props/market/market_swift/market_swift.glb) | 1,848 |
| 20 | 赤柄双月 | [market_moon](market_moon/market_moon.blend) · [GLB](../../assets/props/market/market_moon/market_moon.glb) | 3,120 |
| 21 | 铁流星 | [market_meteor](market_meteor/market_meteor.blend) · [GLB](../../assets/props/market/market_meteor/market_meteor.glb) | 3,284 |
| 22 | 蓝缎银星 | [market_spire](market_spire/market_spire.blend) · [GLB](../../assets/props/market/market_spire/market_spire.glb) | 1,892 |
| 23 | 金狮盾徽 | [market_lion](market_lion/market_lion.blend) · [GLB](../../assets/props/market/market_lion/market_lion.glb) | 2,332 |
| 24 | 羽翎皮筒 | [market_case](market_case/market_case.blend) · [GLB](../../assets/props/market/market_case/market_case.glb) | 10,504 |
| 25 | 成束羽翎 | [market_flight](market_flight/market_flight.blend) · [GLB](../../assets/props/market/market_flight/market_flight.glb) | 2,832 |
| 26 | 蓝翎盔饰 | [market_helm](market_helm/market_helm.blend) · [GLB](../../assets/props/market/market_helm/market_helm.glb) | 9,400 |
| 27 | 红宝石戒 | [market_signet](market_signet/market_signet.blend) · [GLB](../../assets/props/market/market_signet/market_signet.glb) | 1,872 |
| 28 | 赤金方毯 | [market_carpet](market_carpet/market_carpet.blend) · [GLB](../../assets/props/market/market_carpet/market_carpet.glb) | 6,040 |
| 29 | 紫绒卷毯 | [market_roll](market_roll/market_roll.blend) · [GLB](../../assets/props/market/market_roll/market_roll.glb) | 6,074 |
| 30 | 雪狼皮毯 | [market_snow](market_snow/market_snow.blend) · [GLB](../../assets/props/market/market_snow/market_snow.glb) | 2,546 |
| 31 | 棕熊皮毯 | [market_umber](market_umber/market_umber.blend) · [GLB](../../assets/props/market/market_umber/market_umber.glb) | 2,914 |
| 32 | 藏宝图 | [market_chart](market_chart/market_chart.blend) · [GLB](../../assets/props/market/market_chart/market_chart.glb) | 2,400 |
| 33 | 火漆密卷 | [market_seal](market_seal/market_seal.blend) · [GLB](../../assets/props/market/market_seal/market_seal.glb) | 5,192 |
| 34 | 束绳卷轴 | [market_notes](market_notes/market_notes.blend) · [GLB](../../assets/props/market/market_notes/market_notes.glb) | 4,816 |
| 35 | 商人柜台 | [market_counter](market_counter/market_counter.blend) · [GLB](../../assets/props/market/market_counter/market_counter.glb) | 8,684 |
| 36 | 圆木凳 | [market_stool](market_stool/market_stool.blend) · [GLB](../../assets/props/market/market_stool/market_stool.glb) | 1,584 |
| 37 | 提环木桶 | [market_bucket](market_bucket/market_bucket.blend) · [GLB](../../assets/props/market/market_bucket/market_bucket.glb) | 4,926 |
| 38 | 盘绳 | [market_hawser](market_hawser/market_hawser.blend) · [GLB](../../assets/props/market/market_hawser/market_hawser.glb) | 4,916 |
| 39 | 提环方灯 | [market_lantern](market_lantern/market_lantern.blend) · [GLB](../../assets/props/market/market_lantern/market_lantern.glb) | 1,940 |
| 40 | 金色吊灯 | [market_hook](market_hook/market_hook.blend) · [GLB](../../assets/props/market/market_hook/market_hook.glb) | 2,344 |
| 41 | 双烛台 | [market_wax](market_wax/market_wax.blend) · [GLB](../../assets/props/market/market_wax/market_wax.glb) | 7,052 |
| 42 | 炭火盆 | [market_hearth](market_hearth/market_hearth.blend) · [GLB](../../assets/props/market/market_hearth/market_hearth.glb) | 7,606 |
| 43 | 商队挂旗 | [market_banner](market_banner/market_banner.blend) · [GLB](../../assets/props/market/market_banner/market_banner.glb) | 5,720 |
