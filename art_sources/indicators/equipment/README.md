# 六类装备指示物

![六件金质装备的 GLB 回读图](Equipment.png)

每一类只有一份几何。装备主体统一使用该卡牌的品级材质，圆片用卡牌的有效阵营色。原点在底面中心，底座直径 0.30 米，Godot 中 Y 轴向上，正面朝 +Z。每款的分件源稿、游戏模型、棋盘图集共用下表文件名。

| 装备 | 文件名 | 造型 | 总高（厘米） | 三角面 |
|---|---|---|---:|---:|
| 近战武器 | sword | 斜插的剑与前侧平放的斧 | 22.33 | 3,720 |
| 远程武器 | bow | 斜跨箭袋的弓和三支箭 | 17.58 | 3,236 |
| 饰品 | ring | 斜立戒圈与三爪镶嵌的大宝石 | 27.03 | 1,608 |
| 防具 | armor | 收腰胸甲，领口和袖洞有包边 | 22.87 | 2,412 |
| 消耗品 | potion | 短颈、宽口、带塞的圆肚瓶 | 28.78 | 1,920 |
| 法器 | orb | 顶部嵌立体四尖星的魔法球 | 30.92 | 1,200 |

## 游戏中的选择方式

[EquipmentIndicatorStyle](../../../scripts/ui/equipment_indicator_style.gd) 的 `get_texture(card_data)` 先按 `equipment_type` 选图集，再按 `rarity` 选列、按 `get_effective_faction()` 选行。显式阵营优先，其余沿用卡包映射。每格只创建一次 `AtlasTexture`，部署、拖影、阴影和快照共用。装备牌面本身、其他指示物以及拾取、吸附规则都保持原样。

- [游戏资源](../../../assets/props/indicators/equipment)中的每张 PNG 为 640×768。横向从左到右为 Ⅰ 石、Ⅱ 铜、Ⅲ 银、Ⅳ 金、Ⅴ 钻。纵向从上到下为未归属灰、辉光同盟蓝、汉萨联邦红、野性兽巢绿、寻路者协会橙、迷宫紫。
- 单格纹理为 120×120，步长 128，四周各留 4 像素隔离带。逻辑尺寸固定为 30×30，主体和投影共用线性多级采样。落点仍由原 `placement_mask.tres` 判定，武器尖端、戒圈开口和圆片透视不改变遮罩。
- 预览时可调用 `EquipmentIndicatorStyle.get_preview_texture("sword", rarity, faction)`。预览控件用 `EXPAND_IGNORE_SIZE` 和 `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS`，按 `DISPLAY_SIZE` 显示棋盘大小。要复现局内暗部，给该控件单独设置 [indicator_light.tres](../../../shaders/indicator_light.tres)。对 GLB 的实例根节点调用 `EquipmentIndicatorStyle.apply_model(model, rarity, faction)` 即可切换材质。两个整数直接使用 `CardData.Rarity` 和 `CardFaction.Id` 的枚举值，品级从 0 开始。只需在创建实例和改变选项时调用。实例之间共享网格和材质，表面覆写互相独立。

## 源文件与材质

同名 `.blend` 保存可编辑分件，默认金色涂装和蓝色底座。建模沿用项目的[厘米制网格工具](../../woodland/build.py)。六个 GLB 合计 14,096 个三角面。每个仅有一张网格，表面为 `EquipmentBody` 和 `FactionBase`，无需图片贴图或 UV。各部件为封闭实体，连接处允许内部交叠。

[材质表](../../../assets/props/indicators/equipment/finishes.json)统一定义五种底色、金属度、粗糙度和六种圆片色。GLB 在主体上嵌入 `KHR_materials_variants` 的 Stone、Copper、Silver、Gold、Diamond 五种标准材质变体，默认金和辉光蓝。支持该扩展的查看器可以切换主体。Godot 通过[原有导入脚本](../../../scripts/tools/woodland_import.gd)启用顶点色，再由[装备着色器](../../../shaders/equipment_finish.gdshader)表现材质。顶点 RGB 储存中性涂装和接触阴影，A 通道在不透明表面记录切面明暗与少量粉色反光。后者由项目着色器和离线渲染脚本解读，通用 PBR 查看器仅显示标准变体。

## 棋盘相机与采样

[WoodWorld](../../../scenes/ui/WoodWorld.tscn) 继承 [TableLayer](../../../scenes/ui/TableLayer.tscn) 的正交相机，俯角 80°，距垂直方向 10°。每款圆片保持水平。调整的是主体在三维空间里的陈列姿态，戒圈后倾 36°，胸甲和药瓶也分别斜立。旋转后按分件最低点嵌入圆片，保留净孔、领口和瓶塞。弓弦中段有独立顶点采样，避免沿整条弦铺开两端的遮蔽。

Blender 回读 GLB，逐品级和阵营以 240×240 渲染。直接使用真实材质与接触阴影，在线性预乘透明度空间平均 2×2 样本，输出带连续透明边缘的四倍图格。保留 PNG 的无损导入并启用 mipmap。图格边界对齐第 2 级采样，局内按需缓存区域引用。图集保留原色和透明度，网点只在绘制时生成。

场上、拖影、随队携带和堆叠快照都经 `bind_visual` 绑定装备图格。主体的[暗部着色器](../../../shaders/indicator_light.gdshader)用原图最亮通道和邻近像素的明暗变化估计背光，减弱平涂区，保留亮面、黑色和透明边缘。先按原色调节明暗，再乘回节点的染色与淡出系数。独立的 `IndicatorShadow` 由 `create_shadow` 建立，使用原有 [pixel_shadow.tres](../../../shaders/pixel_shadow.tres) 控制投影透明度。两者共用项目的 2×2 网点顺序。卡牌、立绘和根命中框不挂主体材质。

静态棋盘使用 1280×720 内部画布，单件仍绘制在 30×30 内。1080p 和 1440p 窗口再将整幅画布放大，局内细节仍受该画布限制。独立的大尺寸预览可以直接取 120×120 原图。

## 重建与检查

在项目根目录用独立的 Blender 后台进程执行。第一条 Blender 命令会重建同名分件源稿和 GLB，请先另存手改版本。两份脚本都可在 `--` 后指定文件名，如 `sword ring`。材质表有变化时，需要重新生成受影响的模型和图集，再运行 Godot 导入。

```sh
BL="$HOME/Library/Application Support/Steam/steamapps/common/Blender/Blender.app/Contents/MacOS/Blender"
DIR=art_sources/indicators/equipment
"$BL" -b --factory-startup --disable-autoexec --python-exit-code 1 -P "$DIR/model.py" --
"$BL" -b --factory-startup --disable-autoexec --python-exit-code 1 -P "$DIR/render.py" --
"$BL" -b --factory-startup --disable-autoexec --python-exit-code 1 -P "$DIR/render.py" -- --sheet "$DIR/Equipment.png" --finish Gold --samples 24
python3 tools/run_godot.py --check-errors -- --headless --import
python3 tools/run_godot.py --check-errors -- --headless --script res://tools/generate_equipment_indicator_catalog.gd
python3 tools/run_godot.py --check-errors -- --script res://tests/d2_6a_equipment_attachment_test.gd
```

目录工具将六列五行的四倍纹理图写到 `user://equipment_indicator_catalog.png`。列顺序同上表，行顺序由石到钻，使用辉光蓝底。
