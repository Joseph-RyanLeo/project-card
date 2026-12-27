# 资源块组合与资源板

[俯视总览](top.png) · [斜视总览](oblique.png)

从左到右为单格、双格、紧凑五格、直线五格与弯折五格。每行使用同一种资源。九个单格模型、可编辑 Blender 源文件和导入参数由 [基础模型](../resource/README.md) 提供。多格轮廓随实际形状生成，无需为每种拼图导出网格。

## 展厅调用

```gdscript
const Cluster := preload("res://scripts/ui/resource_cluster.gd")

var shape: Array[Vector2i] = [Vector2i.ZERO, Vector2i(1, 0), Vector2i(1, 1)]
var piece := Cluster.build(&"crystal", shape, &"showcase_01")
if piece:
    add_child(piece)
```

模型以米为单位，Y 向上，+Z 朝向观察者。底面中心位于形状包围盒中心，每米对应 100 设计像素。可整体旋转返回节点。输入应是 1–5 个相连的轴向格。非法形状、未知名称或未导入的模型返回空值。运行需要同时保留 `assets/props/indicators/resource/` 的九组单格模型与图片、`assets/props/indicators/resource_cluster/` 的九组多格模型和各自的导入文件。

| 造型 | 资源卡或入口 |
| --- | --- |
| crystal | 五种元素碎晶、晶化残躯、月露及其余矿物 |
| gold | 彩金矿 |
| plant | 血玫瑰及其余植物 |
| chest | 废弃工具箱、齿轮废料、鎏金棺椁及其余遗物 |
| bones | 骸骨堆 |
| ham | 食物默认外观，当前无对应正式资源卡 |
| wood | 拦路树桩 |
| stone | 贪欲之石 |
| mushroom | 展厅可直接调用，当前无对应正式资源卡 |

## 组合与显示

在展厅的「资源」中切换「五格长条」「五格紧凑」「五格弯折」可立即对照。同一个实例切换形状会保留编号。「随机外观」更换编号，改变朝向、细节或配件分布。

- 单格使用原装配层级。多格沿六角公共边反向抵消后生成一片连续底面和一圈铜色包边。相邻两张卡即使资源相同也独立显示。
- [整件造型](../../../scripts/ui/resource_sculpt.gd)先归一化格序。公共边达到当前格数的最大值时，三角、菱形与两排五格判为紧凑。其他形状先找覆盖格数最多的路径，优先让两端远离。
- 木材、遗物和食物的各个部件保留原始网格，只平移、转向和等比缩放。密排木材保留带斧头的树桩 `Stump` 和伸向外排的板根 `Root`。其他木材按最长直段选 `Log2` 至 `Log5`。
- 两、三格直段是一截双端封口的倒木。四、五格直段各有一粗一细两截略微错开的木料，枯枝、木屑和草叶落在两者之间，刺藤缠住细木。弯折处另放落地断枝 `Bough`，枝根有斜锯口、两片落叶和木屑。多出的侧格按顺序放柴捆 `Billets`、木屑 `Litter` 和林下枯枝 `Brush`，同一张卡各放一次。
- 遗物和食物分别以敞开的宝箱 `Coffer` 和烤腿托盘 `Roast` 为中心。沿相邻格铺金币或香草，再摆放钱袋、宝石、钥匙、王冠或肉片、面包、奶酪、苹果。每种配件在同一张卡上最多出现一次。
- 水晶矿、金矿、花草、骨头、石头和蘑菇的多格 GLB 含长身 `Reach`、短宽体 `Crest` 和侧枝 `Spur`。双格也用短身，但按窄轮廓取宽。主体长轴沿中心线弯曲，截面宽度受外轮廓约束。长骨块的头骨与脊柱贯通，宽骨块带肋骨、前爪与后肢。
- 样式只由造型、格子形状与 OwnedCard.instance_id 决定。平移、读档或交换坐标顺序保留造型。棋盘部署和战斗目标沿用原有坐标与规则。
- ResourceDrawer 让模型随实体抽屉进出，直接使用桌面相机和光照。抽屉上的弱补光只影响资源。原有 35×32 格位、命中范围、禁用格和抓取偏移保持不变。拖影和服务幽灵用两倍尺寸、4× MSAA 按需取景一次。拖影在局内原生画布上直接合成，切换窗口时复用同一张纹理。原位幽灵留在预放提示下方，用完随控件回收。
- [资源涂装](../../../shaders/resource_paint.gdshader)读取单格和多格的顶点色、法线、粗糙度、镜面反射强度和金属度。背光与遮挡复用 `pixel_light` 和 `pixel_shadow`。桌面和快照以正交范围换算 2×2 逻辑像素网点。独立检视在装配后调用 `ResourceCluster.prepare_miniature(piece, float(viewport.size.x) / display_rect.size.x)`，倍率只看渲染尺寸和逻辑尺寸，不受检视缩放影响。
- 共享视口只在可见拼块的轮廓内处理高反差斜边。混色权重随实际像素密度递减，720p 保持原值，2K 减半。若已开启桌面多重采样，省去局部混色。抽屉继续使用桌面的深度与刷新频率，无需逐格拍摄。
- 卡面类型小图与袋形角标仍由 ResourceIndicatorStyle 负责。棋子只取模型涂装和材质。

## 重新雕刻

本目录有九份同名 Blender 源文件。独立道具由 [still_life.py](still_life.py) 生成，文件里各部件沿 Y 轴分开展示。运行时按名称取局部网格，使用模型自身的原点摆放。Blender 中 X 为长轴、Z 为高度，导入后 Godot 的 Y 为高度。顶点涂装在 `COLOR_0`，底座和主体共用棋盘每米 100 像素的尺度。抽屉首次显示或更换形状时装配模型，平移复用原节点。拖拽按同一实例号和形状生成一次快照，服务幽灵复用现有网格。

每截倒木和断枝各用一对平行锯面。沿局部木轴切割时，两端只改变切面位置，保留相同的斜率。四、五格里的粗木和细木各自转向，互不影响。树皮、年轮与髓心共享网格，中心用三角扇封口。烘好接触阴影后，按面绘出年轮、细裂纹和树皮沟槽。锯口沿用真实的外法线，同一视角每截最多看到一端年轮。

[sculpt.py](sculpt.py)使用[单格](../resource/build.py)及[森林摆件](../../woodland/build.py)的造型与涂装工具。以下命令会覆盖指定源文件和 GLB，已有手工修改请先另存。下例只重建多格木材。省略末尾的 `wood` 即可重建九种。

```sh
blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P art_sources/indicators/resource_cluster/sculpt.py -- wood
```

## 验证

从项目根目录经统一入口运行。资源测试按连通网格区分每截倒木、落地断枝和柴捆内的三根短柴，根据导入后三角面的顶点检查单端共面、两端平行、法线反向和锯面与木轴的夹角。窗口输入测试会移动鼠标，可在独立测试环境执行。

```sh
python3 tools/run_godot.py --check-errors -- --headless --import
python3 tools/run_godot.py --check-errors -- --headless --script res://tests/resource_cluster_test.gd -- --all-sculpts
python3 tools/run_godot.py --check-errors -- --script res://tests/indicator_gallery_test.gd
python3 tools/run_godot.py --check-errors -- --headless --script res://tests/d2_6c_resource_layout_test.gd
python3 tools/run_godot.py --check-errors -- --script res://tests/d2_6c_resource_input_test.gd -- capture
python3 tools/run_godot.py --check-errors -- --script res://tests/d2_6c_resource_input_test.gd -- capture 2k
```
