# 哨位、日月星与任务卷轴

[模型合照](preview.jpg)展示四种哨位和三枚星象，取自本目录源稿导出的 GLB。每款采用固定配色的 Principled 材质，金属亮边、盔饰和宝石都有独立几何结构。原像素图保留在 `assets/card_ui/sentry/source/sentry_variants.png` 和 `assets/card_ui/celestial/source/celestial_indicators.png`。任务卷轴沿用扫帚、双剑和麦穗三种图案。

## 文件和坐标

源稿为同名分件 `.blend`。运行时在 `assets/props/indicators/other/` 读取单网格 GLB 2.0 和四倍透明 PNG。底面中心为原点，100 设计像素对应 1 米。Blender 中 Z 向上、正面朝 −Y，导入 Godot 后 Y 向上、正面朝 +Z。

| 文件名 | 游戏内对应 | 逻辑尺寸 | 显示贴图像素 | 三角面 |
| --- | --- | --- | --- | ---: |
| sentry | 外观 0 · 蓝纹尖盔 | 44 × 49 | 176 × 196 | 15,924 |
| sentry_2 | 外观 1 · 金饰蓝羽冠 | 44 × 49 | 176 × 196 | 17,752 |
| sentry_3 | 外观 2 · 金边蓝菱四芒星额饰盔 | 44 × 49 | 176 × 196 | 17,460 |
| sentry_4 | 外观 3 · 横带宽金边重盔 | 44 × 49 | 176 × 196 | 18,202 |
| sun | 金八芒太阳与圆红宝石 | 43 × 47 | 172 × 188 | 2,360 |
| moon | 银月牙与紫宝石 | 26 × 30 | 104 × 120 | 2,518 |
| star | 金四芒星与蓝菱钻 | 31 × 36 | 124 × 144 | 628 |
| cleanup | 清扫垃圾 | 30 × 32 | 120 × 128 | 5,876 |
| mercenary | 临时镖客 | 30 × 32 | 120 × 128 | 5,892 |
| supplies | 丰衣足食 | 30 × 32 | 120 × 128 | 6,292 |

## 造型与投影

四个木座直径均为 0.431 米，座面高 0.09 米。按存档顺序，模型总高约为 0.692、0.728、0.687、0.677 米。`build.py` 中的 `DECK` 控制剑尖和靴底的高度，`GRIP_Y` 统一剑柄和手掌的纵深。蓝色内衬收在金边肩甲下方，双箍皮护腕连接银色肘甲和手套。盔壳、面甲、盔顶和额饰按款式分别成形。

`render.py` 的 `POSE` 依次记录逻辑宽高、方位角和俯角。四款哨位均以方位角 0°、俯角 80° 正交拍摄，前方盾徽居中朝屏幕下缘。相机按实际顶点投影取景，四款圆座均占约 43.5 个逻辑像素。太阳和星星以 64°、月亮以 60° 俯拍，露出金属侧面和宝石座。八芒与四芒的折面直接连到平底，月牙由内外两条圆弧围成，紫晶嵌在内弧。三种星象都没有外加底板。

`SentryIndicatorStyle` 按 `visual_variant` 取图，使用固定的 `DISPLAY_SIZE`。`CelestialIndicatorStyle` 按 `CelestialIndicator.Kind` 取图，`get_display_size()` 读取 `placement/` 中原始 1× 放置遮罩的尺寸。卡面吸附也使用该遮罩。保持遮罩与显示图分离，重渲染不会移动已有落点。

库存、棋盘、`CelestialDragPreview` 和检视快照共用显示图、逻辑尺寸及原抓取点。显示图采用线性多级采样，`indicator_light.tres` 处理背光，`pixel_shadow.tres` 单独绘制投影，共用画布上的 2 × 2 逻辑像素网点。展厅切到游戏尺寸时也使用这组贴图，旋转时显示原 GLB。

## 重建与验证

使用 Blender 5.3.1。在项目根目录执行以下命令，可将 `blender` 替换为本机可执行文件路径。下面显式列出七个文件名，保留三份任务卷轴。省略名称会处理全部十件。构建会覆盖同名源稿和 GLB。要保留手工编辑的源稿，可从 Blender 导出目标 GLB 后直接执行渲染步骤。

```sh
blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P art_sources/indicators/other/build.py -- sentry sentry_2 sentry_3 sentry_4 sun moon star
blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P art_sources/indicators/other/render.py -- --review /private/tmp/other-review --angles sentry sentry_2 sentry_3 sentry_4 sun moon star
python3 tools/run_godot.py --check-errors -- --headless --import
```

渲染程序回读 GLB，以 Blackman-Harris 滤波输出棋盘透明图。`--review` 指定独立复核目录，`--angles` 加拍正面、侧面、背面、顶面、底面及两个斜角。加 `--review-only` 只输出正式质量复核图，加 `--draft` 只输出低采样打样图，两者都保留游戏贴图。

专项回归可运行 `python3 tools/run_godot.py --check-errors -- --headless --script res://tests/d2_8_rewards_sentry_test.gd`。将脚本名依次换为 `d2_6a_celestial_indicators_test.gd`、`sentry_visible_board_input_20261026_test.gd`、`sentry_inventory_revision_20261026_test.gd` 和 `d2_8_indicator_inspection_ui_test.gd`，检查宝石颜色、放置遮罩、点击与拖动、读档和检视。
