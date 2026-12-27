# 装备浮雕硬币

![六种金质浮雕的 GLB 回读图](Equipment.png)

六种装备都由一块实心币坯向上形成图案。每枚直径 30 厘米，底面中心为原点，币面高 3.2 厘米。Godot 中 Y 轴向上，+Z 朝玩家。侧壁从下往上略收，顶面平区半径 13.78 厘米，边缘有光滑倒角。币边和背面保持素面。

| 装备 | 文件名 | 轮廓 | 总高（厘米） | 三角面 |
|---|---|---|---:|---:|
| 近战武器 | sword | 单把朝右上的宽刃剑 | 6.38 | 1,656 |
| 远程武器 | bow | 反曲弓与一支箭 | 6.32 | 2,002 |
| 饰品 | ring | 梯形截面戒圈与阶梯宝石座 | 6.58 | 2,182 |
| 防具 | armor | 收腰胸甲 | 6.34 | 1,668 |
| 消耗品 | potion | 带塞的圆肚药剂瓶 | 6.52 | 1,696 |
| 法器 | orb | 一颗四芒星 | 6.28 | 1,680 |

## 造型与实体

同名 `.blend` 是可编辑的单网格源稿。脚本保留手工设计的轮廓、截面和高低关系。改动造型时先编辑 [reliefs.py](reliefs.py)，第三个坐标表示高出币面的厘米数。弓弦与弓梢、箭羽共边，箭杆在握把处逐级升高，两侧弓臂沿同一组边向下过渡。戒圈中心和弓弦内侧露出完整的底盘。

[model.py](model.py) 复用 [woodland 构建工具](../../woodland/build.py) 的场景与材质设置。每款先描述唯一的顶面，再从边界向下、向外展开上倒角、侧壁和根部倒角。币面只填充浮雕之外的区域，和根部共享顶点，再连接锥形币边及底面。导出的每枚硬币只有一个网格，按 `EquipmentBody` 浮雕和 `FactionBase` 币坯分配材质。全套 10,884 个三角面。顶点色直接记录涂装，无需贴图和 UV。

戒孔中心位于币心下方 25.7 毫米。戒圈平顶从内半径 54.9 毫米延至外半径 83.1 毫米，向下沿两侧等距放坡，上下各有小倒角。平顶两端经一级台阶升入宝石座。九点方向沿直径剖开，GLB 实测顶宽 28.20 毫米、底宽 48.04 毫米、高出币面 20.40 毫米，底宽约为顶宽的 1.70 倍。每次校验会沿戒身取 39 道径向截面，检查平顶、宽度比、左右对称和斜肩直线度。

[verify.py](verify.py) 在新进程中读回 GLB，按 0.0000001 米容差焊接材质和法线拆点。检查面数、流形、朝向、连通性、欧拉示性数、自交、投影面积与体积。所有高于底部倒角的面都须朝上，排除悬垂和倒扣。每枚在平底范围做 66,966 条垂直穿透测试，另沿四道剖线每 0.1 毫米取样。射线只应击中最高表面与底面。检验图的浅色切口只标出截面，游戏模型保持完整。

## 材质与图集

[finishes.json](../../../assets/props/indicators/equipment/finishes.json) 是三维模型、检视和棋盘的共同色表。颜色为 sRGB 基色，光照、材质、接触阴影会改变最终像素。

| 图集方向 | 顺序 |
|---|---|
| 从左到右按品级 | Ⅰ 石 `#5c5c6f`、Ⅱ 铜 `#a25d36`、Ⅲ 银 `#a5bccc`、Ⅳ 金 `#d18f38`、Ⅴ 钻 `#a9d9f4` |
| 从上到下按阵营 | 未归属 `#808798`、辉光同盟 `#427efe`、汉萨联邦 `#dd3133`、野性兽巢 `#44cc2c`、寻路者协会 `#f97717`、迷宫 `#ac2ccc` |

GLB 默认为蓝底金质，保留五种 `KHR_materials_variants` 标准材质。顶点 RGB 储存中性明暗和接触阴影。A 通道按面角记录折光权重，表面全不透明。`reliefs.py` 的 `FACETS` 在各自的局部坐标内选取成组的面，让冷白高光和蓝色暗面顺着剑脊、弓臂、戒圈、甲片、瓶腹和星芒转折。粉彩只在局部边缘显现。修改折光时可调整选区的中心、半径及权重。检验脚本从 GLB 回读，按投影面积核对亮面与暗面覆盖率。

[检视着色器](../../../shaders/equipment_finish.gdshader) 和 [离线渲染](render.py) 只在钻质上使用折光权重。展厅灯光下额外压低正对主灯的亮面反射，保留相邻亮面之间的明暗差。通用 GLB 查看器只显示标准变体。

[EquipmentIndicatorStyle](../../../scripts/ui/equipment_indicator_style.gd) 按装备类型选择文件，按品级选列，按有效阵营选行。显式阵营优先，其余沿用卡包映射。`apply_model(model, rarity, faction)` 只覆写当前实例的材质。`get_preview_texture(stem, rarity, faction)` 和局内的 `get_texture(card_data)` 共用缓存的图格，品级及阵营均沿用从零开始的枚举值。

棋盘沿用 [TableLayer](../../../scenes/ui/TableLayer.tscn) 的 80° 正交俯角。[render.py](render.py) 逐款读回 GLB，按真实阵营底色与品级渲染 240×240 图像，在线性预乘空间平均 2×2 样本。每张 [图集](../../../assets/props/indicators/equipment) 为 640×768，单格 120×120，四周各留 4 像素，步长 128。棋盘显示 30×30 逻辑像素。落点沿用原来的 `placement_mask.tres`。主体和投影共用同一格及线性多级采样，背光与投影在绘制时分别通过 `indicator_light.tres` 和 `pixel_shadow.tres` 生成网点。

## 重建与验证

从项目根目录运行。每次使用独立的 Blender 工厂后台进程。建模会覆盖同名源稿与 GLB，需保留的手工改动请先另存。三份入口脚本都能在 `--` 后指定文件名，例如 `sword bow`。色表或几何有变化时重新构建并导入受影响的资源。

```sh
BL="$HOME/Library/Application Support/Steam/steamapps/common/Blender/Blender.app/Contents/MacOS/Blender"
DIR=art_sources/indicators/equipment
"$BL" -b --factory-startup --disable-autoexec --python-exit-code 1 -P "$DIR/model.py" --
"$BL" -b --factory-startup --disable-autoexec --python-exit-code 1 -P "$DIR/verify.py" --
"$BL" -b --factory-startup --disable-autoexec --python-exit-code 1 -P "$DIR/render.py" --
"$BL" -b --factory-startup --disable-autoexec --python-exit-code 1 -P "$DIR/render.py" -- --sheet "$DIR/Equipment.png" --finish Gold --angle 66 --pixels 512 --samples 20
"$BL" -b --factory-startup --disable-autoexec --python-exit-code 1 -P "$DIR/render.py" -- bow --sheet /tmp/bow-section.png --angle 30 --yaw -45 --cut 3.1 --pixels 1260
"$BL" -b --factory-startup --disable-autoexec --python-exit-code 1 -P "$DIR/render.py" -- ring --sheet /tmp/ring-section.png --angle 17 --cut -25.7 --pixels 1024
"$BL" -b --factory-startup --disable-autoexec --python-exit-code 1 -P "$DIR/render.py" -- --sheet /tmp/diamond.png --finish Diamond --angle 66
python3 tools/run_godot.py --check-errors -- --headless --import
python3 tools/run_godot.py --check-errors -- --headless --script res://tools/generate_equipment_indicator_catalog.gd
python3 tools/run_godot.py --check-errors -- --script res://tests/d2_6a_equipment_attachment_test.gd
python3 tools/run_godot.py --check-errors -- --script res://tests/d2_6b_formal_equipment_effect_test.gd
```

`--sheet` 单独导出检验图，默认俯角 80°。`--cut` 指定旋转后切平面相对中心的毫米偏移。Godot 目录工具从实际图格生成六列五行的蓝底预览，写入 `user://equipment_indicator_catalog.png`。列顺序同造型表，行顺序由石到钻。
