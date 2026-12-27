# 关键词特效（2026-12-26）

## 当前默认款 09 · 遗物

[手机对比](previews/arcana_relics_20261226/compare.mp4) · [战斗录像](previews/arcana_relics_20261226/battle.mp4) · [状态特写](previews/arcana_relics_20261226/states-phone.mp4) · [逐项播放](previews/holiday_20261226/index.html#keywords)

打开「攻击特效调试器 → 手绘特效 → 关键词」。未手选的类别使用第 09 款，内部索引为 `8`。已保存的选款和关闭项保持原样。第 07、08、09 款的持续状态均可勾选「演示解除」。

突击时红旗跟随枪身从左下斜冲，枪尖的金色激波先裂开，尾部红烬随后散去。遗愿从单位退场前的卡位升起，魂面展翼后细羽逐片脱离。影蔽保留人脸的透光空间，遮蔽把晶锁和解除碎片裁在实际目标内。槽内只透出玩家已知的符文。

| 触发动作 | 造型 | 持续状态 | 造型 |
| --- | --- | --- | --- |
| [突击](previews/arcana_relics_20261226/rush.mp4) | 霆枪破阵 | [影蔽](previews/arcana_relics_20261226/shadow.mp4) | 鸦羽夜幕 |
| [遗愿](previews/arcana_relics_20261226/last_wish.mp4) | 魂面归翼 | [遮蔽](previews/arcana_relics_20261226/cover.mp4) | 紫晶缄锁 |
| [启咒](previews/arcana_relics_20261226/incantation.mp4) | 浮页魔典 | [放逐](previews/arcana_relics_20261226/banish.mp4) | 离界门楔 |
| [回响](previews/arcana_relics_20261226/echo.mp4) | 青金重鸣 | [耀眼](previews/arcana_relics_20261226/dazzling.mp4) | 日冕圣器 |
| [荣耀](previews/arcana_relics_20261226/glory.mp4) | 绒冠授勋 | [乡邻](previews/arcana_relics_20261226/neighbor.mp4) | 同盟双环 |
| [均衡](previews/arcana_relics_20261226/balance.mp4) | 昼夜天平 | [休眠](previews/arcana_relics_20261226/sleep.mp4) | 月石眠铃 |
| [交易](previews/arcana_relics_20261226/trade.mp4) | 流金宝匣 | [疲劳](previews/arcana_relics_20261226/fatigue.mp4) | 沉砂负坠 |
| [任务](previews/arcana_relics_20261226/quest.mp4) | 封蜡秘卷 |  |  |

### 录制与接入

15 段对比取自选款调试器，合计 1,162 帧，30 fps。上方第 08 款、下方第 09 款，两款共用时间轴。[逐段帧数和时长](previews/arcana_relics_20261226/catalog.json)可用于定位动作。战斗与状态录像使用 `Main.tscn` 和临时阵容。演示脚本会安排触发，其中交易调用现有表现接口。持续状态展示延长了行动冷却，便于观察解除。

`catalog.gd` 复用选款、持续时长与解除时钟。原光绘图形无法表现枪刃、翼片、链条的独立转动，`relic_impacts.gd` 和 `relic_states.gd` 分别按时间重建触发动作与持续造型，暂停和倒拖仍可用。卡位、已知符文、结算及保存逻辑沿用原实现。透明视口对第 08 与 09 款做了 94 项检查，覆盖 16、23 像素小槽和卡图、影蔽透光及解除残留。

### 同期四境布景

[全桌录像](previews/arcana_relics_20261226/tables.mp4) · [手机局部](previews/arcana_relics_20261226/map-phone.mp4) · [四图三档开箱](previews/arcana_relics_20261226/chests.mp4)

四境共用 `art_sources/table_relief/build.py` 生成的四个独立场景文件，每个包含战场箱沿、事件板山谷和胜利箱底座三个网格。前两者读取现有桌面光照，奖励箱沿用自身开盖反光。场景翻到事件详情后收起山谷。每张地图仍有 3 个法术槽、19 个资源格。战败展示不加底座。嚼骨部落可在预览切换，普通路线抽取保持原设定。

```sh
python3 tools/run_godot.py --check-errors -- --audio-driver Dummy --script res://tools/preview_keyword_cels.gd -- all
python3 tools/run_godot.py --check-errors -- --audio-driver Dummy --fixed-fps 24 --write-movie /private/tmp/four-tables.avi --script res://tools/preview_table_maps.gd -- --reel
```

## 第 08 款留档

[手机实机特写](previews/keyword_states_20261226/mobile.mp4) · [整桌录像](previews/keyword_states_20261226/states.mp4) · [七种状态修改前后](previews/keyword_states_20261226/compare.mp4) · [战斗演示](previews/keyword_states_20261226/battle.mp4) · [逐项播放](previews/holiday_20261226/index.html#keywords)

### 七种持续状态

14 秒录像由 `tools/preview_keyword_states.gd` 驱动 `Main.tscn`。预设阵容使用独立存档和选款，延长行动冷却并隐藏浮字，以便对照同一张卡。竖屏版的上下画面来自同一帧。第 1 秒施加七种状态，第 6 秒解除，第 8 秒单独复看影蔽、符文遮蔽和卡图遮蔽，第 12 秒再次解除，末段触发一次防御结算。另附的战斗演示使用原有战斗夹具。

影蔽用两侧错拍的烟卷和带有缺口的烟纱。遮蔽按实际区域缩放，符文槽只叠加已揭晓符文的静态底纹，未揭晓的符文保持隐藏。卡图上的封印开口落在肩部。透明度由笔触控制，保留卡牌本身的进退场透明度。

`Status` 传递遮蔽槽位，`CardView.masked_rune_imprint` 检查可见性，`Ink.graded_strip` 复用实色条带的三角索引，逐顶点设置两侧浓淡。调试器与实战共用 `KeywordVisual.card_layer_index()`，卡面数值的层级保持一致。调试器继续单独挂载特效，支持“只看特效”。

[分项元数据](previews/keyword_states_20261226/catalog.json)对应 7 段、789 帧、30 fps。修改前后对照使用第 08 款初稿和本次同款修订，当前逐项播放页对比第 08 款和第 09 款。透明视口完成 41 项范围、半透明和解除检查。另测已知、未知、越界、解除符文及战场与检视一致性。

```sh
python3 tools/run_godot.py --check-errors -- --audio-driver Dummy --fixed-fps 30 --write-movie /private/tmp/keyword-states.avi --script res://tools/preview_keyword_states.gd
python3 tools/run_godot.py --check-errors -- --audio-driver Dummy --script res://tests/keyword_state_ink_test.gd
```

### 第 08 款全表

进入「攻击特效调试器 → 手绘特效 → 关键词」。第 08 款曾用于尚未手选的类别，索引为 `7`。已选的 01–07 款和关闭值 `-1` 均保留。持续状态可在 07、08 两款勾选「演示解除」。基础行动与元素派生仍用原选款。

| 关键词 | 第 08 款 | 动作 |
| --- | --- | --- |
| [突击](previews/keyword_magic_20261226/rush.mp4) | 朱金破阵 | 从左下蓄力，朱金锋尖越过卡顶斜冲，亮峰后风线先后断开。 |
| [启咒](previews/keyword_magic_20261226/incantation.mp4) | 星火启咒 | 卡底的法环拉起两股错拍电光，在右上角点出四芒星。 |
| [遗愿](previews/keyword_magic_20261226/last_wish.mp4) | 碧魂离枝 | 从退场前记录的卡位抽出青色魂影，尾烟晚于魂火离场。 |
| [乡邻](previews/keyword_states_20261226/neighbor.mp4) | 并焰相传 | 暖焰与青焰在种族图标两侧交错升起，焰芯与外焰错拍收拢。 |
| [回响](previews/keyword_magic_20261226/echo.mp4) | 双声共振 | 沿当前行动图标的真实轮廓剥出两拍蓝紫余像。 |
| [均衡](previews/keyword_magic_20261226/balance.mp4) | 日珥月钩 | 在卡肩区分前排的实心日轮与后排的空心月钩。 |
| [荣耀](previews/keyword_magic_20261226/glory.mp4) | 绯焰授冕 | 绯焰从两侧上翻，金冠从中央展开，卡图两侧受光，保留人物本色。 |
| [放逐](previews/keyword_states_20261226/banish.mp4) | 裂境流光 | 蓝紫折面上移错开，冷光沿折脊跳动。 |
| [遮蔽](previews/keyword_states_20261226/cover.mp4) | 紫晶封缄 | 半透明封印按槽位合拢，已揭晓的符文和人物仍可辨认。 |
| [休眠](previews/keyword_states_20261226/sleep.mp4) | 云间酣梦 | 三枚逐渐缩小的鼾字在本卡右上起伏，尾烟稍后散开。 |
| [疲劳](previews/keyword_states_20261226/fatigue.mp4) | 寒露坠息 | 寒雾贴近生命图标，水滴拉丝后坠落并分裂。 |
| [任务](previews/keyword_magic_20261226/quest.mp4) | 金桂赐印 | 领奖卡下方落印，金色对勾挑起，桂叶先后飞散。 |
| [交易](previews/keyword_magic_20261226/trade.mp4) | 流金飞渡 | 金币沿付款与收款卡之间的曲线翻面，双尾汇入收款卡。 |
| [耀眼](previews/keyword_states_20261226/dazzling.mp4) | 晨曦金羽 | 长短金羽依次从卡背探出，亮脊掠过后折回。 |
| [影蔽](previews/keyword_states_20261226/shadow.mp4) | 暮影卷烟 | 紫烟从卡肩翻卷，前景薄纱掠过胸口，面部留空。 |

### 接入和验证

`Catalog.keyword` 继续分发实战和调试器的画面。`KeywordVisual` 仍读取卡牌本地坐标、真实图标、封槽和原材质，`Presenter` 仍记录退场位置并管理状态解除。第 08 款不创建号角、书和骨壳的三维视口。旧款保持原有视口。荣耀继续用同一张染色着色器，新版根据 UV 横向位置控制边缘受光。

`keyword_magic.gd` 只根据战斗秒数派发动作。原有 `Ink` 的曲线、星芒、`Echo.outline` 和交易路径与硬币继续复用。原笔触沿整条曲线填单色，新版的 `keyword_brush.gd` 沿宽度提交渐变顶点，分别控制笔锋、背光面和亮脊。微小四边形飞屑用 `draw_primitive` 直接提交，收尾时避免重复三角化。所有变更都在表现层。

第 08 款原速分帧用 `tools/preview_keyword_cels.gd -- magic all`，将 `magic` 换为 `previous` 选择第 07 款，换为 `props` 选择第 06 款。仅取关键帧可将 `all` 改为 `poses`。下文复现命令同样通过 `tools/run_godot.py` 运行。主场景录像使用独立临时配置和预设阵容，交易仍通过已有表现接口演示，当前卡池没有自然触发来源。

第 08 款初稿留档包含[手机对照](previews/keyword_magic_20261226/compare.mp4)、[初稿总览](previews/keyword_magic_20261226/overview.jpg)和[原始录像](previews/keyword_magic_20261226/battle.mp4)，共 15 段、1,162 帧，1024×640、30 fps。[分项元数据](previews/keyword_magic_20261226/catalog.json)记录各动作时长、帧数和预览停帧比例。主场景录像为 1920×1080、203 帧。完成旧配置、几何、播放、状态、触发、主场景和调试器七组验证，均通过。调试器遍历 25 类共 160 款，新的分项与主场景图形日志均无错误。

## 第 07 款留档

15 类全部追加第 07 款，当时的默认索引为 `6`。原第 01–06 款和关闭值 `-1` 保留原编号；未指定项目升级默认，已经手选的配置继续原样使用。基础行动、元素派生、事件触发、伤害与任务存档流程沿用原实现。

查看[全套原速对照页](previews/keyword_cels_20261226/index.html)，可单独播放每个关键词、暂停、切半速及回到原速。持续状态的片尾包含解除；同页提供总览图和实机夹具录像。游戏内入口仍为攻击特效调试器→手绘特效→关键词，第 07 款仍可手选。“演示解除”可查看一个完整周期后的退场，拖动时间轴可恢复常态。

| 关键词 | 第 07 款 | 主动作与锚点 |
| --- | --- | --- |
| 突击 | 裂帛战号 | 实体号口压出短亮楔，声压沿真实号轴前冲，宽腹晚于亮芯展开，两声错拍断开 |
| 启咒 | 翻墨启章 | 实体书脊翻开，墨帛向上拔出长尖，右肩反卷、左腹深切，符字与纸片错拍退场 |
| 遗愿 | 渡骨余愿 | 骨壳露出后亡魂从下颌侧拔起，宽肩挖口，骨壳侵蚀后残魂继续向右上离开 |
| 乡邻 | 并焰同息 | 两簇火在真实种族图标两侧交接热量，根部固定，解除时缩离图标 |
| 回响 | 复奏离弦 | 读取当前真实行动轮廓，厚壳与第二声先后脱离，治疗／防御按各自原生图标归一 |
| 均衡 | 昼锋夜钩 | 前排是锐角日珥，后排是空腹长月钩；首次生效和换排各播一次 |
| 荣耀 | 绯刃授冕 | 绯刃沿两侧升起，桂叶晚于刃尖展开，原图红色映射保持人物明暗，结束交还原材质 |
| 放逐 | 断界流隙 | 两条异面界缝斜切卡缘，入场有横切，解除时收成短缝；原色即时恢复 |
| 遮蔽 | 合墨封缝 | 两片墨面在真实被封区域合拢，缝中局部流光，解除时从中央让出原槽 |
| 休眠 | 卷梦轻鼾 | 三声厚薄不同的折笔鼾字，先挤胖、后浮起、再拆尾勾，落在卡右上方 |
| 疲劳 | 坠露枯息 | 枯息围住生命图标上沿，液桥先收细、主滴后坠落，解除时落尽余滴 |
| 任务 | 契成落玺 | 印柄沿斜轴压下，接触先压扁，蜡裙稍后展开，提柄与契痕分层散开 |
| 交易 | 折金递契 | 厚金币沿付款到收款的真实双卡路径翻面，中段尾迹断开，收款处折出契痕 |
| 耀眼 | 破云曦棱 | 三片不等长曦棱在整队后方翻到卡框外，宽腹呼吸，解除时向内折回 |
| 影蔽 | 回卷晦幕 | 三层灰烟错拍翻肩，凹腹透出原图，解除向上散，死亡时向原卡两侧分离 |

主形为原创绘制。[Dmitry Sarkisov 作品集](https://dmitrysarkisov.artstation.com/)只用作动势、色块分层与节奏的参考；没有下载、搬运、描摹作品，也没有把参考素材送入生成工具。本轮的 30 fps 换形、各个接触／扩张错拍和剪影都是创作取舍，不声称是从作品集实测得出的时序。

### 第七款接入与复用

`catalog.gd` 仍是唯一选款入口。它将新默认分派到 `keyword_cels.gd`；各关键词文件仅追加名称，旧画稿继续由原脚本绘制。旧第 06 款三维识别固定为 `PROP_STYLE=5`，不再借用可变化的默认索引。

`keyword_cels.gd` 分别定义十五个动作。共用的 `keyword_cel_ink.gd` 只负责笔面分色、贯穿色层的切口、切线碎片与局部三角化。固定实色色块先在局部坐标三角化，再提交已变换顶点，避免极小收尾在屏幕空间重新三角化时退化。号角、书页与骨壳复用原 `keyword_props_3d.gd` 的真实几何与视口；号口发力点从三维相机投影取得。有厚度的界缝和日月笔面复用既有 `derived_cel_surface.gd`，未修改派生特效。

原 presenter 的身份、图标定位、均衡换排、遗愿位置记录和材质还原继续复用。原循环失效会立即删除，不能容纳解除残笔，因此新增 `_tails`，仅保存脱离卡槽后的短动画。常态状态立即撤销并还原卡色，尾笔在 0.36 个战斗秒内结束；再次生效可与旧残笔短暂交接。改款、关闭和整场清空会回收旧残笔；卡槽重建续接常态相位，不误播解除。尾笔与常态、一次触发共用 `advance()`，没有独立计时器或结算回调。

任务继续兼容 `main.gd` 的独立领奖 `Visual.sample()` 入口，时长保持 1.18 秒。交易仍只接受明确的 `present_keyword("trade", 付款方, 收款方)`；当前卡池尚无该效果，测试与实机夹具会明确调用接口，普通金币入账不会触发。

### 第七款复现

命令均从项目根目录经统一入口运行，不写真实存档或玩家选款：

```sh
python3 tools/run_godot.py --check-errors -- --headless --script res://tests/basic_action_defaults_test.gd
python3 tools/run_godot.py --check-errors -- --headless --script res://tests/keyword_cel_geometry_test.gd
python3 tools/run_godot.py --check-errors -- --headless --script res://tests/hand_drawn_presenter_test.gd
python3 tools/run_godot.py --check-errors -- --headless --script res://tests/hand_drawn_status_test.gd
python3 tools/run_godot.py --check-errors -- --headless --script res://tests/battle_keyword_moments_test.gd
python3 tools/run_godot.py --check-errors -- --audio-driver Dummy --script res://tests/battle_keyword_scene_test.gd
python3 tools/run_godot.py --check-errors -- --audio-driver Dummy --script res://tests/attack_effect_lab_test.gd
CARD_KEYWORD_PREVIEW=/private/tmp/keyword-cels-final python3 tools/run_godot.py --check-errors -- --audio-driver Dummy --script res://tools/preview_keyword_cels.gd -- previous all
python3 tools/run_godot.py --check-errors -- --audio-driver Dummy --fixed-fps 30 --write-movie /private/tmp/keyword-battle.avi --script res://tools/preview_keyword_battle.gd
```

分帧导出器使用原 `HandDrawnStage`，保存原速 30 fps PNG 与对应元数据；追加 `poses` 只导出关键格，也可用单个关键词 ID 限定导出。全套录像逐类独立编码，不改变时间轴。实机夹具加载 `Main.tscn`，复用原部署辅助函数；状态由临时夹具设置，瞬时演出经过正式效果信号、击杀链或现有领奖入口。它是接入展示，不代表一场自然卡组能同时触发十五类。

`--check-errors` 只筛选脚本和资源错误，图形验证后还须检查完整日志中的所有 `ERROR:`，尤其是多边形三角化错误。无头兼容渲染器会对项目既有着色器打印 dummy 编译器提示；可见图形渲染日志另行核对。

第七款当时的验证结果如下。缺省／旧配置通过；几何 6,329 项、播放层 68 项、状态采集 35 项、真实时刻 31 项、主场景／实验室 22 项、调试器 503 项均为 0 失败。调试器遍历全部 145 款，包含旧第 06 款三维道具、暂停、倒拖、解除预览和配置不变性。第 07 款 15 类共 1,162 帧，第 06 款共 1,085 帧，均为 1024×640、30 fps；两个版本及任务／回响补录的完整图形日志均无 `ERROR:`。主场景夹具 186 帧、30 fps、1×，完成四个阶段，记录到突击、启咒、回响、荣耀、遗愿和交易的正式信号；持续状态由同步采集、均衡由换排记录、任务由独立入口播放。渲染环境为现有 Godot 4.8 stable、macOS、Compatibility OpenGL、Apple M4。

回响轮廓归一已抽为原款式共用的 `Echo.outline()`；额外对七款×五种真实行动图标的 140 个阶段完成可见验证，日志无错误。

逐段帧数、检查统计与原始日志位置见[验证清单](previews/keyword_cels_20261226/validation.json)。无未解决的关键词脚本或渲染错误。交易卡池尚无自然触发来源是现有内容限制，仍按上述接口验证，不添加虚构卡牌或把金币动画当作交易。
