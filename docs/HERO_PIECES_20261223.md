# 英雄棋子与事件板

[原图与新旧棋子对照](previews/hero_sculpt_20261224/index.html) · [莉斯忒三视图](previews/hero_sculpt_20261224/lyste-views.png) · [莉斯忒实机转台](previews/hero_sculpt_20261224/lyste-turntable.mp4) · [实机双人转台](previews/hero_sculpt_20261224/turntable.mp4) · [双人渲染](previews/hero_sculpt_20261224/pair.png) · [旧版棋子与布景](previews/hero_table_20261223/index.html) · [24 套布局](previews/hero_table_20261223/boards.png)

## 棋子

按三张伊奥恩参考图和一张莉斯忒三视图重建。项目内沿用「莉丝忒·碎星」这一名称和 `lyste` 标识。两张脸的眼睑、眼窝、鼻唇和口腔沿面部曲面构建，发束、耳廓、胡须分件可调。伊奥恩上手压住下手，剑尖落在砖面。莉丝忒左手扣住书，右手抬起，双脚沿足弓分出五趾。本轮保留书本、袖口和全身姿势，细调手指、脚趾和抬脚的轮廓。正侧两张原画的透视略有不同，模型采用固定握姿。侧面书页宽度、持书侧的袖口遮挡及背面抬脚露出的范围仍有差异。

| 角色 | 可编辑源文件 | 正式模型 | 三角面 | 含底座总高 |
| --- | --- | --- | ---: | ---: |
| 伊奥恩·沃登 | [182 个分件，含底座](../art_sources/iaon/iaon.blend) | [iaon.glb](../assets/heroes/iaon/iaon.glb) | 166,804 | 1.8650 |
| 莉丝忒·碎星 | [162 个角色分件及 26 个底座分件](../art_sources/lyste/lyste.blend) | [lyste.glb](../assets/heroes/lyste/lyste.glb) | 274,936 | 1.8600 |

两者底座直径 1.125 米，原点在底面中心，拼砖面高 0.18 米。Blender 使用 Z 朝上，人物朝向 −Y，导入 Godot 后 Y 朝上，正面朝 +Z。旧伊奥恩的[模型及内嵌贴图](../art_sources/iaon/legacy/iaon.glb)和[原导出脚本](../art_sources/iaon/legacy/export.py)已单独归档。

### 莉丝忒的手和脚

[近景对照](previews/hero_sculpt_20261224/index.html)默认打开[图 4 的双手对比](previews/hero_sculpt_20261224/lyste-grip-comparison.png)。点击编号或按左右方向键切换，前五个机位与圈注图一一对应。「俯看屈指」和「书脊侧」可分别检查屈指方向和手指与书封的接触。选择「灰模」会让前后两版采用同一中性材质，便于观察指节、脚趾和足弓的轮廓。

- 图 1、2、4 对照持书的左手和吟唱的右手。四指各分三段，指根控制张开方向，后两处关节沿各指的局部轴向掌心弯曲。拇指根部与掌心相连，甲面跟随末节朝向。图 4 正面有部分拇指被食指遮住，可切换到图 2 核对。手势固定在网格中，没有新增骨骼或手指动画。
- 图 3、5 对照双脚和屈膝侧面。小趾向第四趾收拢，趾根接入前掌。抬脚侧调整脚跟、足背与趾根的过渡。

### 编辑与导出

- 莉丝忒以 [lyste.blend](../art_sources/lyste/lyste.blend) 为准。这轮用 Blender MCP 和 BlendRelay 在场景里比对三视图、修改网格。编辑时保留人物分组 `Hover`、底座分组 `Plinth` 和顶点色 `Pigment`。保存后运行[导出脚本](../art_sources/lyste/build.py)，只更新游戏 GLB，直接保留场景中的造型和绘色。
- [莉丝忒初始造型脚本](../art_sources/lyste/base.py)只在需要重新起稿时使用。它生成 `lyste-base.blend`。把这份初稿作为输入，运行[四肢修形脚本](../art_sources/lyste/refine.py)可复现这轮在 Blender 场景里调好的网格和绘色。后台运行时写到 `lyste-study.blend`，保留原稿和正式文件。[伊奥恩构建脚本](../art_sources/iaon/build.py)仍会同时重建他的分件源文件和游戏 GLB。
- 两个角色的初始造型复用[拼砖底座](../art_sources/hero_plinth.py)。[面部曲面工具](../art_sources/hero_sculpt.py)读取[伊奥恩](../art_sources/iaon/iaon_head.py)与[莉丝忒](../art_sources/lyste/lyste_head.py)各自的头部截面。[绘色与导出模块](../art_sources/hero_finish.py)在起稿时写入顶点色，在导出时合并游戏网格。每枚棋子有四个绘制表面，均无外部纹理依赖。

从项目根目录用独立的 Blender 5.3 进程导出莉丝忒。若 Blender 没有加入命令路径，将 `blender` 换成对应可执行文件的路径。

```sh
blender --background --factory-startup --disable-autoexec --python-exit-code 1 -P art_sources/lyste/build.py
```

需要从初稿复现修形时，按顺序执行下列两条命令。修改正式模型后执行上面的导出命令即可。

```sh
blender --background --factory-startup --disable-autoexec --python-exit-code 1 -P art_sources/lyste/base.py
blender --background --factory-startup --disable-autoexec --python-exit-code 1 art_sources/lyste/lyste-base.blend -P art_sources/lyste/refine.py
```

## 游戏接入

- [主场景](../scripts/main.gd)继续通过原按钮接收点击。新[英雄棋子](../scripts/ui/hero_piece.gd)复用桌面反投影、照明和整枚转身。伊奥恩保持固定姿势，莉丝忒在 3.6 秒内完成一次起伏，振幅 0.033 米。
- 莉丝忒的 `Tween` 绑定在 `Hover` 上，换装移除人物时动画随之释放。`Plinth` 单独保留在原位，最低点脚尖离砖面约 0.166 米。两枚棋子由同一镜头展示。
- 从 [英雄棋子外观](../scenes/tools/HeroPieceGallery.tscn)点选外观。展台和局内各自实例化同一模型，展台旋转不影响战场方向。选择只保留在本次进程内，重启后默认伊奥恩。
- 两处都通过 `prepare_figure` 复用[微缩模型材质](../shaders/resource_paint.gdshader)，兼容渲染时将线性顶点色转换为 sRGB。展台单独使用连续明暗，桌面保留项目的网点投影。材质缓存按取样方式分开，切换外观不会更改其他桌面物品的材质。
- [事件板编辑器](EVENT_DECOR_EDITOR.md)和正式界面按模型真实位置决定遮挡。光照托盘保留原有相机，投影由同一模型的落点和高度驱动。「灵森通用1」沿用原始摆放数据，旧手动前后顺序不再生效。

## 棋子验收

- 在 Apple M4 上用 Godot 4.8 兼容渲染器开窗验证，采集[伊奥恩展台](previews/hero_sculpt_20261224/iaon-game-gallery.png)、[莉丝忒展台](previews/hero_sculpt_20261224/lyste-game-gallery.png)、收藏及战场视口。双人转台将同一展台的两组 108 帧并排，原速 30 帧每秒。伊奥恩沿用上次的帧，莉丝忒重新拍摄。对照页支持拖动和半速播放。莉斯忒的「前后对照」可选游戏展台或 Blender 同机位画面。「手脚与面部」对比手脚调整前后的同角度近景。「其他角度」中的面部仍对照初版。三视图、合照及新旧细节使用 Blender 回读 GLB 渲染，摄影棚光照与游戏有差别。
- 两个 GLB 回读均未检出退化三角形。两份源文件逐件检查，未检出非流形边、反向相邻面或单件内部非相邻三角面自交。衣物、毛发、盔甲及手与道具之间保留装配嵌接。莉丝忒持书手、肩袖和袖口均未穿过纸芯或 12 张书页。本轮手脚调整后增加 14,896 个三角面，仍为四个绘制表面。从初稿复现的分件网格与正式源文件逐件比对了坐标、面角及顶点色，结果一致。尚未测低端设备帧率。
- [棋子专项](../tests/hero_piece_gallery_test.gd)覆盖换装、动画、落点、视口对应的材质及顶点色，114 项断言通过。[开发工具](../tests/start_menu_developer_tools_test.gd)的 41 项检查通过。先前已通过回归的还有[资源微缩模型](../tests/resource_cluster_test.gd)、[指示物展厅](../tests/indicator_gallery_test.gd)和[实战弹道](../tests/hand_drawn_flight_test.gd)。无窗口测试日志仍有空渲染器的采样器和材质报错、系统证书及退出资源提示，实际开窗采集日志未见错误。

## 前一版布景与菜单验收

- 布景预览使用 Godot 场景导出的实际网格、变换和相机，在 CPU 上按深度渲染，界面为固定示例，投影与灯光为近似效果。
- [布景专项](../tests/event_decor_editor_test.gd)检查同视线遮挡、顺序互换、选取、正式抽取池及重新摆放的 23 套模型轮廓。保留的手搭原景不做避让重排。
- [菜单输入专项](../tests/escape_menu_input_test.gd)在无窗口模式使用 2K 虚拟视口，对嵌入式文件框触发实际按钮的信号。窗口模式仍按坐标点选。没有使用系统录屏、控制鼠标或切换输入法。

可用 `python3 tools/run_godot.py --check-errors -- --headless --fixed-fps 60 --script res://tests/hero_piece_gallery_test.gd` 运行棋子测试，替换脚本路径即可复测其他专项。
