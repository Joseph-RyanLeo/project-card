# 灵魂光带 3D

[左弧、直线与右弧慢放](../art_sources/cel_vfx_3d/soul-ribbon-arcs.gif) · [断口放大](../art_sources/cel_vfx_3d/soul-ribbon-tail.gif) · [后排实战原速与四分之一速](../art_sources/cel_vfx_3d/soul-ribbon-rear.mp4) · [直击与斜击对照](../art_sources/cel_vfx_3d/soul-ribbon-rear.png) · [三维转面](../art_sources/cel_vfx_3d/soul-ribbon.mp4) · [卡面分解](../art_sources/cel_vfx_3d/soul-ribbon.png) · [光带参数页](../art_sources/cel_vfx_3d/soul-ribbon-lab.png)

跨阵营攻击默认看我方后排打敌方后排，完整保留出手和目标卡。录像用同一张余烬侍从出手。同列卡心相距 489 个逻辑像素，斜向跨四列约 677 个逻辑像素。先看光带在长距离下的弯曲和收尾，再看经过双方前排时能否辨认方向和落点。

## 试播

从局内 Esc 的开发工具打开攻击特效调试器。

- **潮刃配光带**。进入「手绘特效 160 款 → 基础行动 → 近战攻击 → 04 潮刃 3D」。默认预览约 0.09 秒可看出手的满弧，约 0.26 秒可看前锋拉出细线，继续拖动时间轴观察分段。点「命中帧」看短闪，拖动时间轴可检查吸收和收势。「应用当前款」保留原行动的路径、拖尾长度和时序。这一款按发射时的牌型染色，光带高度取 22。上方旧录像展示的是初版青蓝配色。见[正式款色板与连星](ATTACK_EFFECT_LAB_GUIDE.md#在同一发行动上看染色)。
- **独立光带**。在原调试器为当前行动选「灵魂光带」，保留当前参数。也可以点「应用灵魂光带预设」试用高度 28、上弯、亮芯宽度 0.30 的样式。两张卡支持原速、半速和四分之一速预览。预览的头尾色只用于观察，实战继续读取元素色。

原调试器点击「保存并应用」会把有改动的行动切回其草稿样式。手绘选款已经生效时，如果只想启用已保存的光带，可以在该行动的手绘页点「沿用原特效」。原配置 ID 仍为 `soul_ribbon`。不需要改存档或导入 JSON。火灼烧仍走自己的持续效果。

最初的曲线、带状轮廓和吸收思路参考[《五星地牢》灵魂光带制作演示](https://www.bilibili.com/video/BV1x4hk6CE7S/)。当前造型由项目的三维网格与材质生成。

## 画面和时序

1. [弹道渲染器](../scripts/battle/battle_attack_trail_renderer.gd)按二次贝塞尔曲线取样。光带默认控制点偏向起点，弧度限制在直距的 0.65 倍，起终点不做延伸。有明确控制点时沿用该点。复用 [Action.track](../scripts/battle/hand_drawn/action_ink.gd) 按弧长均分成 64 段。
2. [潮刃发出](../scripts/battle/hand_drawn/tide_3d.gd)固定在出手卡。12 格姿势在最多 0.24 秒内播放完，短弹道压缩至命中前时长的 82%。GLB 原来的 Contact 只用于找出手弧最亮的一格。光带在弧光刚裂开时展开，飞行时钟从发射起就已推进。
3. [光带](../scripts/battle/soul_ribbon_3d.gd)把中心和宽轴装进 `PackedVector4Array`，每发传一次。卡面坐标向下为正，三维 Y 轴向上，所以传入时翻转 Y。一个静态网格包含 48 段十二边椭圆截面、7 颗方粒和小四尖闪光。每帧只更新进度、展开量与时间。[空间着色器](../shaders/soul_ribbon_3d.gdshader)将截面沿曲线扭转、压薄。前端截面排得更密，保持原有面数。亮芯、背面和遮挡随曲面变化。
4. 前端用短圆弧接上窄中段，形成细长的子弹形。圆弧长度随光带粗细调整，后排斜击时也不会随路程拉长。飞行中，前锋先把旧弧拉细。中间先露出背景，较长的余线再从内部断开。每段以低于前锋的速度沿原弧跟进，同时从两端收短。三路慢放已关闭方粒，便于观察余线能否拼回原来的弧。左弧余线贴左侧，右弧贴右侧，直线保持共线。
5. 头部到达目标时，亮点定在卡心。大弧不会出现在目标上。短闪约 0.105 秒，四截余线继续前移并减速，和剩下的 4 颗方粒一起在 0.15 秒内消失。保留受击闪白、抖动和头顶伤害数字，短暂错开卡内提示条。弹道控制器继续决定实际命中时刻，画面回调至多触发一次。暂停、倍速、预览倒拖共用同一段时间。
6. 出手与光带共用局部透明正交视口、深度和 4 倍多重采样。取景边界按 8 个逻辑像素的周期向外取整，模型坐标保留小数。[事件网点](../shaders/cel_marks.gdshaderinc)用于背光过渡、方粒和最后几格余辉，单点为 2×2 逻辑像素，边长是卡牌原画像素的两倍。两倍输出时，暗面网点为 4×4 输出像素，原画一格为 2×2。轮廓、亮芯和光晕连续采样。游戏启动时在 GameDisplay 已有的离屏预热步骤画一格，减少首次出手时编译着色器的停顿。

### 断口怎样沿弧线打开

网格的 48 个纵向分段依次分给五段光带。每道接缝的两圈顶点初始重合，`UV.y` 标记所属片段。两侧先在同一个位置收成尖，随后沿原曲线分开。断口间没有三角面。四处接缝只多用 48 个顶点，仍用同一份网格和材质绘制。

着色器比较曲线上的点与两张卡心连线上的对应点，向截面宽轴投影，确定弧线外侧。带身收细时向这侧略偏，直线的偏移为零。前锋与各处细线的距离决定断开的先后。先按原来的弧长算裂口和粗细，再把跟进距离加到路径采样位置。相邻两段在接缝处位移一致，前锋位移为零。命中后跟进速度逐渐降为零，亮点仍在目标卡心。消散网格固定在屏幕上，暂停和倒拖都能复现同一帧。

## 验证

在项目根目录通过统一入口分别运行以下命令。截图输出到 /private/tmp，测试只写临时配置。

```sh
python3 tools/run_godot.py --check-errors -- --audio-driver Dummy --fixed-fps 60 --script res://tests/soul_ribbon_effect_test.gd -- --capture
python3 tools/run_godot.py --check-errors -- --audio-driver Dummy --fixed-fps 60 --script res://tests/hand_drawn_flight_test.gd
python3 tools/run_godot.py --check-errors -- --audio-driver Dummy --fixed-fps 60 --script res://tests/attack_effect_lab_test.gd
python3 tools/run_godot.py --check-errors -- --audio-driver Dummy --fixed-fps 60 --script res://tools/preview_hand_drawn_battle.gd -- tide
python3 tools/run_godot.py --check-errors -- --audio-driver Dummy --fixed-fps 60 --script res://tools/preview_hand_drawn_battle.gd -- tide diagonal
```

三档分辨率分别对比底色、加阴影、加方粒。前两次绘制的透明轮廓应逐点一致。孤立方粒的输出边长分别为 2、3、4。光带测试关闭方粒，沿后排垂直弹道统计完整的透明间隙，检查圆头到中段的宽度变化、飞行中各处先后断开、最终清空及倒拖复现。比较命中后 20 和 45 毫秒各段的中心和长度，确认四段都向前飞并收短。横切片检查左右弧的余迹偏向和直线共线。命中测试使用三种变速曲线和暂停后的三倍速，检查光带收拢、一次回调及视口回收。
