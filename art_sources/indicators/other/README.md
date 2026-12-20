# 哨位、星象与任务卷轴

[模型合照](preview.jpg)取自十个导出的 GLB。四款哨位按用户提供的骑士三视图和 3/4 图重建，保留各自的盔饰。金边圆肩甲下是银色肘甲和双箍皮护腕，双手对称握住立剑，剑尖接触木座。背面为束腰蓝衣和金边下摆，正面盾徽改用银色四角星。原像素图保留在 `assets/card_ui/sentry/source/sentry_variants.png` 和 `assets/card_ui/celestial/source/celestial_indicators.png`。任务卷轴沿用三种墨色，增加扫帚、双剑和麦穗。全部为本地原创网格，使用固定色的 Principled 材质和切面亮边，无外部模型、纹理或运行时染色。

## 对应关系

源文件同名，运行时文件位于 `assets/props/indicators/other/`。每件一个 GLB 2.0 和一张四倍分辨率的透明 PNG。日月星和任务卷轴另在 `placement/` 保留原 1× PNG，专供卡面放置判定。模型以底面中心为原点，100 设计像素对应 1 米。Blender 中 Z 向上、正面朝 −Y，导入 Godot 后 Y 向上、正面朝 +Z。

| 文件名 | 游戏内对应 | 逻辑尺寸 | 显示贴图像素 | 三角面 |
| --- | --- | --- | --- | ---: |
| sentry | 外观 0 · 银脊 | 44 × 49 | 176 × 196 | 14,014 |
| sentry_2 | 外观 1 · 金翼 | 44 × 49 | 176 × 196 | 14,686 |
| sentry_3 | 外观 2 · 蓝羽 | 44 × 49 | 176 × 196 | 14,470 |
| sentry_4 | 外观 3 · 双角 | 44 × 49 | 176 × 196 | 14,410 |
| moon | 月亮 | 26 × 30 | 104 × 120 | 1,016 |
| star | 星星 | 31 × 36 | 124 × 144 | 608 |
| sun | 太阳 | 43 × 47 | 172 × 188 | 2,652 |
| cleanup | 清扫垃圾 | 30 × 32 | 120 × 128 | 5,876 |
| mercenary | 临时镖客 | 30 × 32 | 120 × 128 | 5,892 |
| supplies | 丰衣足食 | 30 × 32 | 120 × 128 | 6,292 |

## 哨位的装配与尺寸

木座直径 0.431 米，座面高 0.09 米。银脊、金翼款全高约 0.698 米，蓝羽款约 0.767 米，双角款约 0.695 米。`build.py` 中的 `DECK` 控制剑尖和靴底的高度，`GRIP_Y` 统一剑柄和手掌的纵深。左右上臂共用肘内、肘外两条曲线，护腕仅在肘甲末端和手套腕口处搭接。四款的显示和命中框均为 44 × 49。仅重建哨位时，请在以下两条 Blender 命令的末尾都指定 `sentry sentry_2 sentry_3 sentry_4`。

## 重建与验证

用 Blender 5.3.1 制作。在项目根目录运行下列命令，`blender` 可换成本机可执行文件路径。末尾的 `sentry` 可换为表内任意多个文件名，省略名称时生成全部。构建会覆盖同名源文件和 GLB，保留手工编辑时只需从 Blender 导出目标 GLB 并执行第二步。

```sh
blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P art_sources/indicators/other/build.py -- sentry
blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P art_sources/indicators/other/render.py -- --review /private/tmp/other-review --angles sentry
python3 tools/run_godot.py --check-errors -- --headless --import
```

`build.py` 保留分件可编辑的 .blend，导出时才合为单个网格。`render.py` 回读 GLB，按原正交相机的取景和角度直接渲染四倍图。棋盘小图沿用集中的主光和固定涂装，用 Blackman-Harris 滤波平滑盔甲边缘、星尖和卷轴。重渲染只更新显示图，保留 `placement/` 中的原轮廓。复核大图和六视角沿用原始涂装和棚灯，放在 `--review` 指定的目录。加 `--draft` 仅出打样图。

`SentryIndicatorStyle` 按存档中的 `visual_variant` 取图，使用 `DISPLAY_SIZE`。`CelestialIndicatorStyle` 按 `CelestialIndicator.Kind` 取图，`get_display_size()` 读取对应 1× 遮罩的尺寸。卡面吸附沿用遮罩透明度，三种卷轴各有独立轮廓。两种视图把显示图、逻辑尺寸和抓取点交给同一个 `CelestialDragPreview`。携带、库存和快照按控件尺寸定位，显示图使用线性多级采样。`indicator_light.tres` 只处理实物背光，投影单独用 `pixel_shadow.tres`。两者共享画布上的 2 × 2 网点。每枚指示物无需实时视口。

专项回归可用 `python3 tools/run_godot.py --check-errors -- --headless --script res://tests/d2_6a_celestial_indicators_test.gd`。同样运行 `d2_8_rewards_sentry_test.gd`、`sentry_visible_board_input_20261026_test.gd` 和 `d2_8_indicator_inspection_ui_test.gd`，检查哨位外观、读档、两种输入和正式显示界面中的命中范围。

