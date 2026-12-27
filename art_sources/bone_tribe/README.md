# 嚼骨部落 · 27 件事件板摆件

[可编辑总场景](BoneTribe.blend) 按图 3、4、5 从上到下分成三行，每行按照对应九宫格从左到右、从上到下排列。独立源文件在各自的 ID 子目录。总场景由这些文件拷入，修改一份不会自动同步到另一份。

以委托人提供的图 3 至图 7 为本项目本地建模依据。图 6 和图 7 仅用于补足俯视和侧面细节。没有外传原图，也没有使用外部模型或贴图。图中不可见的帐内地面、盾后握把、椅背、车架底部与器皿内壁按可旋转摆件补齐。火焰、药液、车轮和夹具均为静态造型。

## GLB 回读

以下三张正面图分别对应原图 3、4、5。预览用 Blender 正交相机俯视 23°，对单件缩放取景。实际摆放比例见下表。摄影棚灯光与事件板着色器的高光、点阵阴影、火光变化会有差异。

![图 3 骨饰与器物](tribe_3_front.png)

![图 4 兽皮营地](tribe_4_front.png)

![图 5 绿篷商队与机械](tribe_5_front.png)

[查看 27 件背面总览](tribe_rear.png)

## 结构和涂装

- 每个 GLB 2.0 含一个网格，按用料分表面。底面包围盒中心为原点，Y 轴向上，整体正面朝 +Z，带有参考图的展示偏角。无摄影棚、动画、图片或外部依赖。
- 局部颜色、明暗和遮蔽写入 `Pigment`，导出为 `COLOR_0`。木、皮、骨、绳用 `Dry paint`，岩块用 `Stone`，金属、金饰和宝石分别用 `Polished`、`Merchant gold`、`Cut jewel`。玻璃瓶壁用 `Clear glass`，液体、液面和镜片用 `Enamel glass`。无图像采样，模型省略 UV。
- 第 6、13、19、21、22 件的焰心、焰边、炉窗或灯芯使用独立发光材质 `Lantern` 和 `Firelight`，供[事件板渲染器](../../scripts/ui/event_decor_view.gd)识别。瓶中药液只使用彩色涂装。
- [生成入口](make.py)按[清单](catalog.json)调用 [骨饰](bones.py)、[营地](camp.py)和[商队](trade.py)的造型函数。[尺寸表](tribe.py)保留各格投影宽高和偏角。九宫格里各物件为独立构图，尺寸按现有矿脉、市场、林地同类资产标定，药臼宽 1.08 米，大帐宽 4.78 米。
- [公用分件](parts.py)复用 [森林网格工具](../woodland/build.py)的建面、法线、遮蔽和导出，以及[商队造型](../market/model.py)的木板、铆钉、绞绳和局部变换。长吻兽颅和火盆有各自的隐式曲面，复用[矿脉骨雕](../twisted_vein/bone_relief.py)的曲面提取。皮片和篷顶按截面折弯，只在折角和外缘做倒角，避免曲面产生网格状亮线。

## 重建与验证

在项目根目录用 Blender 5.3.1 的独立工厂后台进程执行。重建会覆盖指定的独立源文件和 GLB，手工改过的源文件需先另存。第一条建模命令的 `--` 后可追加序号，例如 `2 10 25`。导入配置与编辑器注册由项目统一处理。

```sh
BL="$HOME/Library/Application Support/Steam/steamapps/common/Blender/Blender.app/Contents/MacOS/Blender"
base=art_sources/bone_tribe
tribe_blender() {
    "$BL" -b --factory-startup --disable-autoexec -t 2 --python-exit-code 1 "$@"
}
tribe_blender -P "$base/make.py" --
tribe_blender -P "$base/check_parts.py" --
tribe_blender -P "$base/review.py" --
tribe_blender -P "$base/review.py" -- --source
for group in 3 4 5
do
    tribe_blender -P "$base/review.py" -- --view front --group "$group"
done
tribe_blender -P "$base/review.py" -- --view rear
```

[分件检查](check_parts.py)检查 1,402 个可编辑网格的流形边、法线方向、孤立顶点、完全重合面和支撑关系。分件连接处保留内部交叠。检查将距地不足 1 毫米的分件视为落地，再通过三角面相交检查其他分件是否相连。

[回读脚本](review.py)检查 27 个 GLB 的网格、材质、发光、顶点色、底心与尺寸，合计 339,648 个三角面，未发现近零面积三角面。各件字节数、SHA-256 和实测数据见 [manifest.json](manifest.json)。视角还可选 `left`、`high`、`top` 和 `under`，用 `--draft --dest 输出目录` 可快速预览。

## 资产索引

尺寸按宽 × 深 × 高排列，单位为米。源文件编号与图序相同。

| 序号 | 名称 | 源文件与模型 | 尺寸 | 三角面 |
| ---: | --- | --- | --- | ---: |
| 01 | 兽骨堆 | [tribe_bone_pile](tribe_bone_pile/tribe_bone_pile.blend) · [GLB](../../assets/props/bone_tribe/tribe_bone_pile/tribe_bone_pile.glb) | 1.71 × 1.43 × 1.11 | 12,052 |
| 02 | 晾肉架 | [tribe_drying_rack](tribe_drying_rack/tribe_drying_rack.blend) · [GLB](../../assets/props/bone_tribe/tribe_drying_rack/tribe_drying_rack.glb) | 2.48 × 1.37 × 1.29 | 10,460 |
| 03 | 巨兽肋骨 | [tribe_ribcage](tribe_ribcage/tribe_ribcage.blend) · [GLB](../../assets/props/bone_tribe/tribe_ribcage/tribe_ribcage.glb) | 1.69 × 1.11 × 0.99 | 6,540 |
| 04 | 骨斧木墩 | [tribe_bone_axe](tribe_bone_axe/tribe_bone_axe.blend) · [GLB](../../assets/props/bone_tribe/tribe_bone_axe/tribe_bone_axe.glb) | 1.14 × 0.94 × 1.25 | 9,358 |
| 05 | 集结号角 | [tribe_war_horn](tribe_war_horn/tribe_war_horn.blend) · [GLB](../../assets/props/bone_tribe/tribe_war_horn/tribe_war_horn.glb) | 1.58 × 1.27 × 0.79 | 10,064 |
| 06 | 颅骨火盆 | [tribe_skull_brazier](tribe_skull_brazier/tribe_skull_brazier.blend) · [GLB](../../assets/props/bone_tribe/tribe_skull_brazier/tribe_skull_brazier.glb) | 1.37 × 1.29 × 1.41 | 16,630 |
| 07 | 长骨篱笆 | [tribe_bone_fence](tribe_bone_fence/tribe_bone_fence.blend) · [GLB](../../assets/props/bone_tribe/tribe_bone_fence/tribe_bone_fence.glb) | 2.16 × 1.34 × 1.46 | 16,196 |
| 08 | 獠牙盾 | [tribe_tusk_shield](tribe_tusk_shield/tribe_tusk_shield.blend) · [GLB](../../assets/props/bone_tribe/tribe_tusk_shield/tribe_tusk_shield.glb) | 1.55 × 0.98 × 1.24 | 9,692 |
| 09 | 骨杵药臼 | [tribe_mortar](tribe_mortar/tribe_mortar.blend) · [GLB](../../assets/props/bone_tribe/tribe_mortar/tribe_mortar.glb) | 1.08 × 1.06 × 0.97 | 8,516 |
| 10 | 兽皮大帐 | [tribe_hide_tent](tribe_hide_tent/tribe_hide_tent.blend) · [GLB](../../assets/props/bone_tribe/tribe_hide_tent/tribe_hide_tent.glb) | 4.78 × 5.00 × 2.43 | 23,194 |
| 11 | 独眼图腾 | [tribe_totem](tribe_totem/tribe_totem.blend) · [GLB](../../assets/props/bone_tribe/tribe_totem/tribe_totem.glb) | 1.45 × 1.28 × 2.00 | 9,380 |
| 12 | 巨牙王座 | [tribe_throne](tribe_throne/tribe_throne.blend) · [GLB](../../assets/props/bone_tribe/tribe_throne/tribe_throne.glb) | 2.41 × 1.99 × 1.77 | 6,260 |
| 13 | 篝火烤肉 | [tribe_roast](tribe_roast/tribe_roast.blend) · [GLB](../../assets/props/bone_tribe/tribe_roast/tribe_roast.glb) | 2.27 × 1.05 × 1.41 | 12,604 |
| 14 | 炖肉锅 | [tribe_stew](tribe_stew/tribe_stew.blend) · [GLB](../../assets/props/bone_tribe/tribe_stew/tribe_stew.glb) | 1.48 × 1.39 × 1.16 | 10,584 |
| 15 | 爪痕木栅 | [tribe_barricade](tribe_barricade/tribe_barricade.blend) · [GLB](../../assets/props/bone_tribe/tribe_barricade/tribe_barricade.glb) | 2.36 × 1.31 × 1.43 | 5,916 |
| 16 | 尖刺战棍 | [tribe_war_club](tribe_war_club/tribe_war_club.blend) · [GLB](../../assets/props/bone_tribe/tribe_war_club/tribe_war_club.glb) | 1.77 × 1.10 × 1.30 | 11,430 |
| 17 | 旋纹战鼓 | [tribe_war_drum](tribe_war_drum/tribe_war_drum.blend) · [GLB](../../assets/props/bone_tribe/tribe_war_drum/tribe_war_drum.glb) | 1.64 × 1.64 × 0.97 | 13,416 |
| 18 | 战利品箱 | [tribe_loot_crate](tribe_loot_crate/tribe_loot_crate.blend) · [GLB](../../assets/props/bone_tribe/tribe_loot_crate/tribe_loot_crate.glb) | 1.68 × 1.59 × 0.98 | 20,052 |
| 19 | 绿顶工坊 | [tribe_workshop](tribe_workshop/tribe_workshop.blend) · [GLB](../../assets/props/bone_tribe/tribe_workshop/tribe_workshop.glb) | 3.51 × 3.15 × 2.37 | 13,288 |
| 20 | 瞭望塔 | [tribe_lookout](tribe_lookout/tribe_lookout.blend) · [GLB](../../assets/props/bone_tribe/tribe_lookout/tribe_lookout.glb) | 2.71 × 2.42 × 3.06 | 17,116 |
| 21 | 绿篷货车 | [tribe_market_cart](tribe_market_cart/tribe_market_cart.blend) · [GLB](../../assets/props/bone_tribe/tribe_market_cart/tribe_market_cart.glb) | 2.90 × 2.02 × 1.92 | 24,440 |
| 22 | 炼金蒸馏器 | [tribe_still](tribe_still/tribe_still.blend) · [GLB](../../assets/props/bone_tribe/tribe_still/tribe_still.glb) | 2.20 × 1.25 × 1.62 | 14,424 |
| 23 | 狞笑战旗 | [tribe_banner](tribe_banner/tribe_banner.blend) · [GLB](../../assets/props/bone_tribe/tribe_banner/tribe_banner.glb) | 2.10 × 1.00 × 2.02 | 9,546 |
| 24 | 投石车 | [tribe_catapult](tribe_catapult/tribe_catapult.blend) · [GLB](../../assets/props/bone_tribe/tribe_catapult/tribe_catapult.glb) | 2.49 × 2.46 × 1.65 | 17,882 |
| 25 | 捕兽夹 | [tribe_jaw_trap](tribe_jaw_trap/tribe_jaw_trap.blend) · [GLB](../../assets/props/bone_tribe/tribe_jaw_trap/tribe_jaw_trap.glb) | 1.36 × 0.67 × 0.73 | 12,268 |
| 26 | 药剂提篮 | [tribe_potion_carrier](tribe_potion_carrier/tribe_potion_carrier.blend) · [GLB](../../assets/props/bone_tribe/tribe_potion_carrier/tribe_potion_carrier.glb) | 1.17 × 0.71 × 0.91 | 10,418 |
| 27 | 短刀钱袋 | [tribe_coin_sack](tribe_coin_sack/tribe_coin_sack.blend) · [GLB](../../assets/props/bone_tribe/tribe_coin_sack/tribe_coin_sack.glb) | 1.43 × 1.12 × 0.84 | 7,922 |
