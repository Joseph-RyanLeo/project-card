# 法术栏与方座令牌

## 法术栏顶部

![三款分类牌的斜视、俯视和正交贴图](headers.png)

双方的[准备栏](../../../scripts/ui/spell_preparation_tray.gd)使用三张独立的 168 × 172 透明贴图。保持源图比例，把方座放大到 46 × 46 设计像素，下沿另有底影留白。左右[抽屉模型](../../battle_kit/build.py)的分类槽口贴合方座切角，三列按未释放的令牌数充能，释放时边缘光沿金边亮起。展厅「法术栏」可旋转模型或点「三款并排」。

![实战法术栏调整前、贴合后与释放时](slots.png)

三件立标共用切角胡桃木色方台。底脚、凹槽和台身形成侧面层次，顶面只沿外轮廓收一道细金边。闪电、卷轴上的星形蜡印和沙漏框上的蓝绿饰石均为主体细节。

| 栏位 | 分件源文件 | GLB | 高度（米） | 三角面 |
|---|---|---|---:|---:|
| 即时 · 闪电 | [instant.blend](instant/instant.blend) | [instant.glb](../../../assets/props/indicators/spell/instant.glb) | 0.189515 | 872 |
| 条件 · 封蜡卷轴 | [conditional.blend](conditional/conditional.blend) | [conditional.glb](../../../assets/props/indicators/spell/conditional.glb) | 0.198995 | 3,516 |
| 准备 · 沙漏 | [prepared.blend](prepared/prepared.blend) | [prepared.glb](../../../assets/props/indicators/spell/prepared.glb) | 0.267028 | 3,750 |

## 下方可拖动的令牌

![五款令牌的斜视、顶视和棋盘图标](preview.png)

五个候选共用 42 × 42 设计像素的占位。第一排为斜视，第二排为顶视，末排按棋盘尺寸的两倍显示三类角标。造型、浮雕、涂装和小角标均为本项目制作，无外部素材。

| 候选 | 分件源文件 | GLB 2.0 | 高度（米） | 三角面 |
|---|---|---|---:|---:|
| 悬浮魔法书 | [book.blend](book/book.blend) | [book.glb](../../../assets/props/indicators/spell/book.glb) | 0.319788 | 10,376 |
| 魔力结晶 | [crystal.blend](crystal/crystal.blend) | [crystal.glb](../../../assets/props/indicators/spell/crystal.glb) | 0.378772 | 6,896 |
| 法阵核心 | [circle.blend](circle/circle.blend) | [circle.glb](../../../assets/props/indicators/spell/circle.glb) | 0.295921 | 16,072 |
| 封印石碑 | [seal.blend](seal/seal.blend) | [seal.glb](../../../assets/props/indicators/spell/seal.glb) | 0.374679 | 7,504 |
| 魔焰容器 | [flame.blend](flame/flame.blend) | [flame.glb](../../../assets/props/indicators/spell/flame.glb) | 0.419100 | 10,968 |

![Godot 准备栏，半叠、已释放、读秒和单枚对照](trays.png)

这张实拍在检查场景中并排摆放五个法术抽屉。上部演示半叠、已释放的透明度、读秒和单枚令牌，下方展示缩放后的十五种组合和三件顶部实物。对局中每次启用一套。

## 切换候选

在项目根目录启动。把 `crystal` 换成表中任一文件的英文主名，即可让双方准备栏、拖拽、插入虚影和落位过渡使用同一套令牌。选项只对本次启动有效。省略时临时展示图集第一行 `book`，五款均保留待选。

```sh
python3 tools/run_godot.py -- --scene res://scenes/Main.tscn -- --spell-token=crystal
```

[令牌样式](../../../scripts/ui/spell_preparation_icon_style.gd)按行列缓存 [tokens.png](../../../assets/props/indicators/spell/tokens.png) 的裁切区域。图集为 528 × 880，三列五行，单格有效区 168 × 168，四边各留 4 纹素，步长 176。实战的 `get_texture(card)` 按启动参数定行，按 `CardData.get_spell_preparation_column()` 取列。展厅可用 `get_preview_texture("book", 1)` 指定款式及列号。列号 0、1、2 依次表示即时、条件、准备。

令牌仍用闪电、问号、沙漏。角牌铜框、深色珐琅与金色符号在摄影棚内单独挤出并正交渲染，放在左上角 15 × 17 设计像素内。每隔 21 像素半叠时仍完整露出，底部留给读秒。顶部的条件标识保留封蜡卷轴。整张卡的像素角标和品级图集保持原样。

准备、手持、插入及落位均通过 `bind_visual` 按原逻辑尺寸绘制，采用线性多级采样。主体用 [indicator_light](../../../shaders/indicator_light.tres) 保留背光网点，独立投影复用 [pixel_shadow](../../../shaders/pixel_shadow.tres)，跟随父节点的柔和淡出，不接收鼠标。令牌沿用模型本色与涂装，无需独立视口。

## 调整和重建

在 Blender 5.3.1 的独立工厂后台进程执行。下列命令中的 `blender` 指本机 Blender 可执行文件。第一条会重建指定的三块分类牌，省略末尾的三个英文名时重建全部八件。手工修改过的源文件请先另存。只更新顶部立标时执行前两条。第二条回读立标 GLB 并重拍分类牌，第三条单独重拍下方五款令牌。重拍不会改写模型。分类牌保持 77° 俯角，令牌保持 52° 俯角。每个输出纹素按 2 × 2 次采样计算覆盖率，保留轮廓的半透明过渡。去掉 `--review` 将跳过斜视与顶视预览。

```sh
blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P art_sources/indicators/spell/make_spells.py -- instant conditional prepared
blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P art_sources/indicators/spell/render.py -- --headers --review --samples 48
blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P art_sources/indicators/spell/render.py -- --review
```

本机复验用临时用户目录隔离测试数据。运行下列命令时在项目根目录打开独立终端。

```sh
GODOT="$HOME/Library/Application Support/Steam/steamapps/common/Godot Engine/Godot.app/Contents/MacOS/Godot"
(
    export HOME="$(mktemp -d)"
    export CFFIXED_USER_HOME="$HOME"
    python3 tools/run_godot.py --godot "$GODOT" --check-errors -- --headless --import
    for test in d2_6b_asset_and_cards_test d2_6b_spell_preparation_and_release_test; do
        python3 tools/run_godot.py --godot "$GODOT" --check-errors -- --headless --script "res://tests/$test.gd"
    done
)
```

建模脚本复用 [森林摆件工具](../../woodland/build.py) 的分件、接触暗部、顶点色与静态导出。每个 GLB 是独立单网格，底面中心在原点，X、Z 各占 0.42 米，Y 向上，正面朝 +Z（Blender 的 −Y）。保留 `COLOR_0` 和原材质的金属度、粗糙度与自发光，使用顶点色作基础色，无需 UV。书本与星屑的悬空、魔焰的光色为静态造型。
