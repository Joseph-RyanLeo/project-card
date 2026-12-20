# 局内收藏册、珍藏册与规则书

三本书共用原创分件模型。封皮、书口配色和比例取自项目的 gallery 与 settings_book 书册原稿。封面浮雕、包角和扣舌为原创设计。视频仅用于观察开合与翻页节奏。没有使用外部模型或贴图。

## 改模型

- 用 Blender 打开同目录的 `ledger.blend`。闭合原型约宽 29.8 厘米、高 30.6 厘米、厚 5.05 厘米，含金属装饰。7 个网格，8,684 个三角面，12 个纯色材质。模型本身无贴图，内页 UV 在游戏中按当前书脊切分。
- `CoverHinge` 带动封皮、星盘和上半叠纸，`ClaspHinge` 带动搭扣，`ClaspBand` 随扣舌一起收进封底。保留这些节点名、原点和材质名。Blender 的本地负 Y 轴导出后对应 Godot 的正 Z 轴。
- 常规 GLB 2.0 导出至 `assets/props/book/ledger.glb`。动画由 Godot 驱动。每个原稿像素对应 0.0005 米。若从参数重新生成，在项目根目录用 Blender 后台工厂进程运行 `blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P art_sources/book/build.py`。该步骤会重新写入源文件与 GLB，手工编辑前请保留副本。

## 局内收藏册

在 `Main` 的 `BookPanel` 下，`scripts/ui/run_collection_book.gd` 复用 `book_cover_transition.gd` 的模型、灯光、铰链和卷页。用 Tab 或头像切换视角时，`scripts/main.gd` 的 `set_world_view` 用原镜头的 0.32 秒移动和 0.12 秒回弹同步驱动书册。入画后先解扣，再掀封、落桌。中途切回时从当前角度合拢。回到战场后停止绘制纸面和模型。编队工作台保持摊开。

局内书皮沿用 874 × 361 的画框，单页 413 × 309。三维视口为 1024 × 513，奇数高度与单页配对，让像素边界对齐。阅读时书脊中心在逻辑画面 (640, 560.5)，左右各露出 9 像素纸口，下沿露出 7 像素。改纸口时检查 `PageStackArt` 的原稿尺寸。它和 `BookBaseArt` 只给检视上方独立打开的教程提供背景，桌面上隐藏这两层。

`RenderingServer.canvas_item_set_parent` 只改变绘制位置。纸张、筛选、搜索和页码画进 `SpreadTexture`，控件仍留在战场的输入视口。开合时实卡一起印在纸上，落平后回到主画布，允许高清悬停、检视和跨书口拖拽。翻页时 `PageFaces` 先绘制正反面图集，再由同一台三维相机绘制活动纸张。普通翻页用一张，切换筛选、最近页和暂停菜单用三张。蓝签与红签固定在右上方，签带按卷页遮挡范围显示。

## 局外书册

大厅点击珍藏册或规则书，由 `game_display.gd` 进入对应书册。两本书都把原来的双页交给 `scripts/ui/book_cover_transition.gd`。原控件一直在 SpreadTexture 视口中绘制。BookInput 负责鼠标和键盘输入，画面交给 LedgerStage 中的两张 QuadMesh。打开、阅读和合书使用同一个模型，原控件无需换父节点。隐藏时两个视口暂停绘制。

镜头按纸面深度标定，使 1280 × 720 的原始控件坐标与投影像素重合。两本书的封面铰链、内页中缝和翻页轴都以画布中心 (640, 360) 为基准，书签伸出部分不参与居中。珍藏册单页 532 × 550，规则书单页 400 × 512。封底压条与展开后的前封压条分居中缝两侧。

`FrontLeaves` 和 `BackLeaves` 随开合角度逐层错开。完全展开时，珍藏册每侧露出 18 像素，规则书每侧露出 16 像素。书签正反面复用去掉原稿阴影的底色。压在左页下的签根和活动纸的投影共用 `pixel_shadow.gdshaderinc` 的 2×2 网点。

## 共用翻页与动作参数

每张活动页由 `book_leaf_3d.gd` 创建一个分段 PlaneMesh。`book_curve.gdshaderinc` 从书根到纸边读取 41 个等弧长采样，实际改变三维顶点。改 STRIPS 时同步更新 columns 的长度。正反面按朝向从同一图集取样，局外书签跟随末端切线。规则书的剪贴纸读取真实控件矩形和原撕边素材，用独立网格表现翘角，翻页时复用同一条截线。`next_pass` 在纸片下方补回白纸和接触阴影，避免翘起的文字残影。

| 调整部位 | 位置 |
| --- | --- |
| 局内随镜头开合、抬升高度 | run_collection_book.gd 的 ENTER_END、RELEASE_END、SWING_END、LIFT |
| 局外入画、解扣、开封、回弹 | book_cover_transition.gd 的 ARRIVAL、RELEASE、SWING、SETTLE、REBOUND |
| 局外合书和收起 | 同文件的 CLOSE、DEPART |
| 皮革颗粒、纸面压暗与书根投影 | shaders/book_leather.gdshader 和 shaders/book_spread.gdshader |
| 纸口宽度、层数和分界 | book_cover_transition.gd 的 _bind_stack 和 shaders/book_stack.gdshader |
| 书签根部阴影和翻页投影 | shaders/book_shadow.gdshaderinc 的 tab_shadow 和 page_shadow |
| 单页弯度、书签滞后、三页间隔 | scripts/ui/collection_page_curl.gd 的 CURL_RADIANS、TAB_LAG、LEAF_DELAY |
| 立体透视、书页层间距 | book_cover_transition.gd 的 CAMERA_DISTANCE 和 book_leaf_3d.gd 的 GAP |
| 纸条翘角和接触阴影 | shaders/book_scrap.gdshader 的 rise 和 offset |

## 图形检查

首次打开工作区先运行 `python3 tools/run_godot.py --check-errors -- --headless --import`。在项目根目录依次运行下列检查。局内测试会输出本次临时截图目录。

```sh
python3 tools/run_godot.py --check-errors -- --script res://tests/collection_book_thickness_test.gd
python3 tools/run_godot.py --check-errors -- --script res://tests/collection_book_thickness_test.gd -- --2k
python3 tools/run_godot.py --check-errors -- --script res://tests/book_cover_transition_test.gd
```
