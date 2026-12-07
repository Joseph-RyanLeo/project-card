# 余烬秘渊 Antigravity 音效与画面交接

《余烬秘渊》（Embersea Arcana）是一款像素风卡牌自走棋。Antigravity 主要负责音效与画面设计、素材制作、动效打样和已授权的表现层接入。交付时应让项目负责人能在实际游戏入口复现、比较和调参。

这份交接分为全局补充和项目级约定，可按需合并进对应的 `AGENTS.md`。项目事实以 2026-12-01 的本机工作区为准。文中的协作默认值和素材交付建议供负责人确认，具体任务的授权以当次指令为准。

## 一、全局补充

- **任务权限**。设计、评审或打样任务可读取相关工程并制作约定的预览或素材。用户明确委托接入时，可在任务范围内修改对应的表现层与资源。批量替换、删除或重命名共享资源、跨模块重构、升级引擎、引入依赖以及修改发布配置前，先确认具体范围。
- **Git 权限建议**。默认由负责人决定何时提交和推送。开始前查看当前目录、分支、工作区状态及目标文件的差异。保留其他任务的未提交修改。遇到正在修改的同一文件时，先对齐改动顺序。创建分支或 worktree、提交、推送和回退均由负责人明确授权。
- **验证与交付**。复用已有场景、节点、信号、材质和工具。交付时附相关文件、复现入口、预览、可调参数、已执行的验证与未核实项。仅获得本机工具中的预览结果时，记录具体设备和环境。

## 二、卡牌项目根目录补充

### 工程与职责

- 主项目目录为 `/Users/Zhuanz/Documents/Codex/Project Card`，默认在 `main` 分支顺序开发。进入工程后先读现有 `AGENTS.md`，同一工作区由一方完成当前修改后再交接。
- 使用 **GDScript**。`project.godot` 声明 Godot 4.7，本机 Steam 版的 `--version` 返回 **`4.7.2.stable.steam.ed1daf0bf`**。渲染器为 **Compatibility**（`gl_compatibility`）。项目逻辑画布为 **1280×720**，最终窗口缩放通过显示壳处理。 [项目配置](../project.godot) · [项目约定](../AGENTS.md) · [界面规格](GAMEPLAY_RULE_DETAILS.md#卡面规格与检视)
- 启动入口为 `scenes/StartMenu.tscn`，`game_display.gd` 调度显示、设置和开发工具，`scenes/Main.tscn` 与 `scripts/main.gd` 承载对局场景和界面接线。通用界面在 `scenes/ui/` 与 `scripts/ui/`，开发预览在 `scenes/tools/` 与 `scripts/tools/`。 [启动场景](../scenes/StartMenu.tscn) · [显示壳](../scripts/ui/game_display.gd) · [对局场景](../scenes/Main.tscn) · [开发工具入口](START_MENU_IMPLEMENTATION.md)
- `scripts/battle/battle_controller.gd` 驱动自动战斗和运行中状态。`scripts/battle/effects/` 维护效果定义、运行时、事件队列及修正；`scripts/flow/` 组织迷宫流程和敌方阵容。音画演出接入现有展示回调或信号。战斗伤害、弹道命中判定、暂停、随机序列和存档由原逻辑负责。 [战斗控制器](../scripts/battle/battle_controller.gd) · [效果运行时](../scripts/battle/effects/battle_effect_runtime.gd) · [效果事件队列](../scripts/battle/effects/battle_event_queue.gd)

### 卡牌数据与资源维护

- `resources/cards/*.tres` 存独立的 `CardData` 卡牌定义，可绑定卡图、背景及法线等资源。`OwnedCard` 存每张实际持有卡的外观、符文、伤势和永久成长等实例变化；`BattleSquadState` 存当前战斗状态。换图和动效可沿用现有资源绑定，卡牌 ID、牌池、数值和实例记录涉及玩法变更。 [卡牌定义](../scripts/data/card_data.gd) · [持有卡实例](../scripts/data/owned_card.gd) · [战斗状态](../scripts/battle/battle_squad_state.gd)
- `data/events/`、`data/tasks/`、`data/demo2/` 的 JSON 由对应事件、任务和效果代码读取。`tools/` 中有特定生成脚本，例如从 TSV 清单生成占位卡资源，从游戏同一合成逻辑生成装备指示物图鉴。改到生成物时，先查脚本的输入和输出，修改对应源数据或生成逻辑，再按任务范围重跑并检查差异。正式 `CardData` 资源可按现有工作流定向编辑。 [事件读取入口](../scripts/data/maze_story_event_service.gd) · [任务目录](../scripts/data/task_catalog.gd) · [占位卡生成器](../tools/generate_placeholder_card_resources.gd) · [装备图鉴生成器](../tools/generate_equipment_indicator_catalog.gd)
- `.tscn` 和 `.tres` 是 Godot 文本场景／资源。定向编辑时保持现有节点名、节点路径、引用 ID 和资源 UID 的对应关系。移动资源优先用 Godot 文件系统面板，并检查引用者。随脚本、Shader 或素材保留对应的 `.uid`、`.import` 文件，由 Godot 生成或更新标识和导入设置。
- `.godot/` 是本机缓存和导入产物，`builds/` 是本机构建输出，均由 Git 忽略。`art_handoff/`、`assets/2x/`、`assets/4x/` 也是本机可选目录。交接素材时写明哪些源文件需要另行提供，正式运行时资源应放到任务约定的受版本控制目录。`user://` 下的本机调参值和存档需单独处理，验证使用临时测试数据或专用测试档。 [忽略规则](../.gitignore) · [攻击特效本机配置](../scripts/battle/battle_attack_effect_profiles.gd)

### 音效与音乐

- 素材在 `assets/audio/`，现用短音效有 WAV 和 MP3，背景音乐在 `assets/audio/bgm/`。`battle_audio_service.gd` 管理战斗 SFX 池和背景音乐，近战、远程和法术攻击分别有发起与命中音效，防御目前有发起音效，治疗暂无对应池。`event_coin_presentation.gd` 另有事件金币播放入口。 [战斗音效服务](../scripts/battle/battle_audio_service.gd) · [事件金币演出](../scripts/ui/event_coin_presentation.gd)
- 战斗音效各池有 3 个可轮用声部。同类变体与背景音乐均使用独立随机源。音效和音乐代码里的起始音量分别为 −8 dB 和 −12 dB，设置的总音量走 `Master`。局内打开设置时，音乐继续播放并渐入低通滤波。增加音效时优先复用触发点，尤其核对连续触发、叠音、静音、暂停和 1×／2×／3× 倍速。 [播放与总线实现](../scripts/battle/battle_audio_service.gd) · [局内接线](../scripts/main.gd)
- **交付建议**。短音效优先导出 WAV，音乐沿用现有可导入格式，并保留可编辑工程或无损母版。每个音频写明用途、场景、触发阶段、音量建议、变体、循环点或自然结束方式，以及素材来源和使用许可。用游戏内混音试听叠音和清晰度。菜单、开包、符文等新增音效先确认本批覆盖的场景和触发点。

### 像素画面与动效

- 画面用素材原生像素尺寸和比例、整数定位与最近邻采样。空间不足先调整容器或间距，改素材显示尺寸前先确认。卡牌悬停和检视使用多层合成与透视，先检查内层 `SubViewport` 采样、轮廓裁切和覆盖层对齐。呼吸光复用 `gamepad_focus_glow.gdshader`，使用素材透明轮廓，`use_silhouette = true`、`pulse_weight = 1.0`。 [卡面视效与采样](CARD_FINISH_PREVIEW.md) · [卡面检视合成](../scripts/ui/inspection_card_surface.gd) · [呼吸光 Shader](../shaders/gamepad_focus_glow.gdshader)
- 素材按职责分在 `assets/card_art/`、`assets/card_backgrounds/`、`assets/card_frames/`、`assets/card_ui/`、`assets/ui/` 与 `assets/effects/`，着色器在 `shaders/`。制作时优先交付可编辑的 `.aseprite` 源稿与实际可导入的透明 PNG 或序列。附原始尺寸、帧数、播放节奏、对齐点和安全边，按需提供前景／人物／背景、遮罩或法线，并注明混合模式和透明度。新素材同步写明来源及使用许可。 [视觉参考](VISUAL_REFERENCES.md) · [卡面调整器](CARD_ART_TUNER_REFACTOR_20261013.md)
- 主菜单或存档内大厅可从 **设置 → 开发工具** 打开攻击特效、开包特效、卡包凹凸、卡面、卡牌纹理、卡名字体和战斗实验室。局内也有开发工具，F2 可打开开发面板。攻击特效优先用调试器复用现有配置和渲染器；卡面工艺用卡牌纹理调整器，单卡分层和取景用卡面调整器。区分本机保存的调参值与项目默认值。新增可调常量同一行写中文 `#` 注释，注明参数作用。 [工具导航](START_MENU_IMPLEMENTATION.md#2026-11-06主界面设置中的开发工具) · [攻击特效指南](ATTACK_EFFECT_LAB_GUIDE.md) · [卡牌纹理调整器](CARD_TEXTURE_TUNER.md)

### 验证入口

工程已有 `tests/` 下直接运行的 GDScript `SceneTree` 测试。每个自动启动的 Godot 进程显式指定 `/private/tmp/project-card-<用途>.log`，串行运行。首次启动或新增素材可用导入命令，平时按改动选相关测试。

```zsh
project_card_dir='/Users/Zhuanz/Documents/Codex/Project Card'
project_card_godot='/Users/Zhuanz/Library/Application Support/Steam/steamapps/common/Godot Engine/Godot.app/Contents/MacOS/Godot'

"$project_card_godot" --headless --path "$project_card_dir" \
  --log-file /private/tmp/project-card-antigravity-import.log --import

"$project_card_godot" --headless --path "$project_card_dir" \
  --log-file /private/tmp/project-card-antigravity-audio.log \
  --script res://tests/d2_12_wounds_audio_runtime_test.gd

"$project_card_godot" --headless --path "$project_card_dir" \
  --log-file /private/tmp/project-card-antigravity-attack-effect.log \
  --script res://tests/attack_effect_lab_test.gd
```

- **音效验收**。脚本覆盖对应音效池、设置暂停、音乐滤波和音量路径。使用真实窗口试听，按实际场景确认同步、循环接缝和重复操作。 [现有音效测试](../tests/d2_12_wounds_audio_runtime_test.gd)
- **画面验收**。从开发工具预览后进入真实界面，检查常态／悬停／检视，核对像素采样、图层、输入命中和退出恢复。涉及 Shader、烟尘或开包等性能时，在相同设备、分辨率与操作路径录前后对照，记录帧时间或 FPS 以及窗口模式。卡面采样测试用真实渲染窗口运行。 [现有攻击特效测试](../tests/attack_effect_lab_test.gd) · [卡面采样测试](../tests/card_finish_sampling_test.gd) · [Windows 性能复现与日志](WINDOWS_BATTLE_PERFORMANCE.md)

## 三、每批任务交接单

- **任务与边界**。入口、参考素材、属性或动效目标、当前允许修改的场景与文件。
- **素材与参数**。提供源稿、运行时文件、路径及授权信息。音效附触发点和建议增益，视觉附尺寸、图层和可调时长。
- **验收记录**。提供同一入口的前后对照，写明实际运行过的命令、场景、日志及预览位置。涉及其它协作者的共享文件时，交接改动列表和后续接手位置。

规则资料随交接稿一并提供。先读开发者入门，需确认通用规则时查底层玩法设计，界面规格与时序看通用规则详则，具体角色、卡牌、纹章和伤势看角色与卡牌设计。 [规则入门](DEVELOPER_GAME_RULES.md) · [底层玩法设计](../GAMEPLAY_DESIGN.md) · [通用规则详则](GAMEPLAY_RULE_DETAILS.md) · [角色与卡牌设计](CARD_CHARACTER_DESIGN.md)
