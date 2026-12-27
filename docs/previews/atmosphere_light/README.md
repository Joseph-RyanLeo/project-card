# 全桌光照专项：接口与证据

四图 × 清晨／正午／夜晚 × 正式战斗／事件材质探针／局内收藏书，交付 36 组、72 张 1280×720 原图。专项 **239 检查、0 失败**。先看 [交互对照页](review.html)，逐层数据见 [brightness.csv](brightness.csv)，原始断言、取样矩形和 RGB 见 [light-report.json](light-report.json)。

本轮复用现有桌面环境光、主光、英雄火光和正式战斗夹具，只补漏接的表面。抽屉本体归 02、事件布局归 03、四周地图归总控；没有改这些专属实现或布局数据。素材尺寸、命中、玩法和存档保持原流程，上轮 `christmas_01_table` 证据保留。

## 覆盖检查与实际修补

| 层 | 检查结果与处理 |
| --- | --- |
| 标准三维桌面、抽屉、资源模型、玩家英雄棋子 | 已有真实场景受光，直接复用。本轮没有再叠二维着色；12 组战斗取样前后差均为 0。 |
| 卡牌插画、卡框与名字底框 | 已有 `CardView.bind_table_light` 的有限受光，保持原曲线；没有增加第二次调制。 |
| 敌方二维人物 | 原来是全亮贴片；通过 `bind_canvas_surface` 接入同一环境光、主光与英雄火光，只改自身绘图。 |
| 事件手绘涂装 | 原已手算公共灯光，但蓝色边缘补光和固定高光底值绕过时段；改为读取实际环境光。保持原手绘材质和像素阴影。 |
| 事件玻璃 | 原为固定蓝白反射；新增公共灯光参数，反射颜色和强度跟随地图与时段。 |
| 事件矿石、矿灯与粒子 | 原有发光脉动被保留；新增统一时段门控。发光 Crystal 不再误走普通涂装分支，标准材质的底漆由事件独立视口内的真实灯照明。 |
| 局内收藏书皮封、铜扣、纸边 | 原继承局外固定暖色棚灯；局内子类同步桌面的环境光、主光和火光，纸边的自发光项也按实际光色收敛。局外基类脚本与本轮基线 SHA 完全一致。 |

事件视口和书视口都复用桌面环境对象，并各自同步必要的真实灯；手绘 `unshaded` 材质仍用原来的手动受光路径，因此不会被真实灯再照一次。未加整屏色罩。

## 接口与调用约定

接口位于 `scripts/ui/table_lighting.gd`：

- `bind_canvas_surface(view: CanvasItem, weight: float = 0.65)`：仅登记尚未受光的纯装饰二维表面。保存原 `self_modulate`，重复登记不累乘；使用 WeakRef，释放后不持有旧节点。`self_modulate` 不传染子节点文字。标准三维、已绑定的 CardView、文字和功能提示不要再次登记。
- `surface_tint_at(world_pixel: Vector2, weight: float = 0.65) -> Color`：返回同一环境光、主光和英雄火光在装饰平面上的近似漫反射。坐标为 WoodWorld 的 1280×1240 逻辑画布；不是物理三维材质的替代接口。
- `emission_weight(role: StringName) -> float`：`mine_ore` 四时段为 `[0, 0, 0.12, 1]`，`mine_lamp` 为 `[0, 0, 0, 1]`；按连续相位以原矿脉的 smoothstep 曲线过渡。发光面与粒子共用门控。
- `set_period`、`map_changed`、`light_updated` 和四图 `set_atmosphere` 保持原接口。

常量与插值放在无依赖的 `scripts/ui/table_atmosphere.gd`；公共灯光和总控维护的 `twisted_vein.gd` 已共同引用 `MINE_ORE_GLOW` / `MINE_LAMP_GLOW`，避免地图与灯光相互 preload。事件中原月辉分件及 `twisted_vein` 资源按矿石／矿灯角色门控；森林魔法、蘑菇及其他原有魔法源仍沿既有脉动和语义。

流程：`TableLighting._draw_light` 更新公共灯 → 已有三维灯与卡面接线继续工作 → 二维登记表面更新自身色 → `light_updated` 同步事件和局内书的独立视口。卡牌文字、数值和功能 UI 不在这条装饰着色链上。

关键实现文件：

- `scripts/ui/table_lighting.gd` / `table_atmosphere.gd`：公共二维表面接线与纯视觉门控数据。
- `scripts/main.gd`：只给 `EnemyAvatar` 新增一次表面登记。
- `scripts/ui/event_decor_view.gd` 与 `shaders/event_decor_{paint,glass,sparks}.gdshader`：事件材质、真实灯与门控。
- `scripts/ui/run_collection_book.gd` / `shaders/book_stack.gdshader`：仅局内书同步桌面光，纸边新增默认白色参数使局外行为保持原样。
- `tests/event_decor_editor_test.gd`：既有材质断言由固定发光名字改为源材质 `emission_enabled`；发光 Crystal 应保留可门控的 StandardMaterial3D 副本，不能断言它一定是普通高光 ShaderMaterial。

事件跨画布重挂时，父级可见通知先于子相机入树。现在先检查相机与托盘是否入树，再通过 `NOTIFICATION_ENTER_TREE` 的延后调用恢复原摆件投影和灯光。`_layout_props` 引用原布局，不重新抽取或复制布局。专项在每个图／时段都实际移出、挂回并检查投影数量，未出现 `Camera is not inside tree`。

## 分层证据

数值是截图 sRGB 通道按 Rec.709 系数加权后的区域平均值，范围 0–1，不代表线性光能。区域包含背景；事件模型区域由实际 AABB 投影计算，不能将区域变暗直接解读为材质能量的同比减少。完整矩形和数值在 CSV / JSON 中。

| 地图 | 敌方人物正午，前→后 | 敌方人物夜晚，前→后 | 局内书正午，前→后 | 局内书夜晚，前→后 |
| --- | --- | --- | --- | --- |
| 灵染之森 | 0.3883→0.3326 | 0.3733→0.2982 | 0.2052→0.1789 | 0.1436→0.0638 |
| 扭曲矿脉 | 0.3990→0.3300 | 0.3874→0.3117 | 0.2263→0.1896 | 0.1682→0.0878 |
| 冥河墓穴 | 0.3946→0.3273 | 0.3859→0.3088 | 0.1835→0.1449 | 0.1443→0.0628 |
| 嚼骨部落 | 0.4056→0.3509 | 0.3767→0.2992 | 0.2384→0.2109 | 0.1423→0.0647 |

扭曲矿脉正午事件样本：矿石 0.2308→0.1978、矿灯 0.3143→0.2930、玻璃 0.2571→0.2385、手绘岩石 0.1554→0.1530；托盘底面 0.1625→0.1625。门控断言确认此时矿物、矿灯的自发光能量与粒子强度均为 0，模型底漆仍受日照。

已有受光的对照层并非固定亮度。例如矿脉中玩家三维棋子正午 0.1992、夜晚 0.1633；卡面正午 0.3312、夜晚 0.3044，说明原来就有时段响应。本轮前后取样差为 0，证明没有重复压暗。七个战斗对照层的最大前后差汇总见 [brightness-summary.json](brightness-summary.json)。

## 有意保留原绘制的层

- 卡名、生命／攻击数值、符文语义、功能图标、按钮与提示：保证原生尺寸可读。卡面插画与框按既有有限强度受光。
- 书内印刷页、页码以及已着色卡牌的离屏合成：保留内容原色，防止随书模型再受光一次；实体皮封、铜扣和纸边已受光。
- `resource_edge_aa` 等采样已渲染图像的边缘滤镜：输入本身已受光，不再另着色。
- 接触阴影、轮廓墨线：承担遮挡和轮廓功能，保持原深色；不作为额外明亮表面。
- 实际魔法、火焰等自发光源：按既有设计保留；矿物与矿灯已明确接入统一时段门控。
- 局外收藏书：不处于本局地图光照中，继续使用原暖色棚灯。

## 取证方式与验证

复用 `tools/preview_table_maps.gd` 的正式 GameDisplay / Main / 7 个实战状态，`tools/preview_atmosphere_light.gd` 仅接管专项截图。固定可见秒数 4.0、暂停构图 Tween、正常 720p 相机，不修改正式布局或本局 RNG。事件只读探针使用既有 `vein_azure`、`vein_handlamp`、`market_tide`、`vein_arch`；书固定在原有开封过程 0.24 姿态。

前后图在同一进程逐对捕获，前图临时复原本轮前的涂装、玻璃、粒子和独立书棚灯，后图恢复新接线；真实桌面灯、并行作者的几何与布局完全相同。旧源码仅为 `baseline_sources/*.txt` 审计样本，不是第二套运行时系统。地图加载时与截图结束的源码 SHA 一致，记录在两个原始报告中；审阅生成时的公共代码 SHA 见 [runtime-sources.json](runtime-sources.json)。

图名为 `<地图ID>-<morning|noon|night>-<battle|event|book>-<before|after>.png`。例如 `twisted_vein-noon-event-after.png`、`styx_tomb-night-book-after.png`。本轮不制作长视频，也不把截图阶段的耗时当作正常帧率基准。

```sh
python3 tools/run_godot.py --check-errors -- --script res://tools/preview_atmosphere_light.gd -- --output=res://docs/previews/atmosphere_light
python3 tools/build_atmosphere_light_review.py
python3 tools/run_godot.py --check-errors -- --script res://tests/event_decor_editor_test.gd
python3 tools/lint_project.py
```

- 图形专项 239 检查、0 失败；72 张原图尺寸与组合完整。日志 [audit-graphical.log](audit-graphical.log)。
- 既有事件编辑器图形回归 **2822 断言、0 失败**，含既有脉动、素材库、像素与交互流程；日志 [editor-graphical.log](editor-graphical.log)，没有脚本、材质编译或相机错误。Headless 2602 断言也通过，但启动有 Godot shader compiler / 系统证书诊断，存档为 [editor-headless.log](editor-headless.log)。
- 已有公共光照测试 21 检查通过；项目 lint 通过。
