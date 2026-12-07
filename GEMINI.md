# 余烬秘渊（Embersea Arcana）Antigravity 项目约定

本文件整理自 `docs/ANTIGRAVITY_HANDOFF.md`（项目事实基准：2026-12-01），作为 Antigravity 在本项目中的工作区规则，并与同目录 `AGENTS.md` 协同生效。**若与 `AGENTS.md` 中的早期开发阶段描述或 Codex 专属流程存在差异，当前工程事实与 Antigravity 职责边界以本文件及 `docs/ANTIGRAVITY_HANDOFF.md` 为准**；具体任务授权仍以用户当次指令为准。

## 职责定位与工程基础

- **职责分工**：Antigravity 主要负责音效与画面设计、素材制作、动效打样及已授权的表现层接入，交付时需保证项目负责人可在实际游戏入口复现、比较与调参。战斗伤害、弹道命中判定、暂停、随机序列和存档由原逻辑负责，音画演出接入现有展示回调或信号。
- **工作区与分支**：主项目目录为 `/Users/Zhuanz/Documents/Codex/Project Card`，默认在 `main` 分支按顺序开发；同一工作区由一方完成当前修改后再交接。
- **引擎与渲染**：使用 **GDScript**；`project.godot` 声明 Godot 4.7，本机 Steam 版 `--version` 为 **`4.7.2.stable.steam.ed1daf0bf`**；渲染器为 **Compatibility**（`gl_compatibility`）；项目逻辑画布为 **1280×720**，最终窗口缩放由显示壳处理。
- **核心入口与目录职责**：
  - 启动与显示壳：`scenes/StartMenu.tscn`、`scripts/ui/game_display.gd`
  - 对局场景与接线：`scenes/Main.tscn`、`scripts/main.gd`
  - 通用界面与开发预览：`scenes/ui/`、`scripts/ui/`、`scenes/tools/`、`scripts/tools/`
  - 战斗与流程：`scripts/battle/battle_controller.gd`、`scripts/battle/effects/`（`battle_effect_runtime.gd`、`battle_event_queue.gd` 等）、`scripts/flow/`

## 卡牌数据与资源维护

- **卡牌与状态数据**：`resources/cards/*.tres` 存储独立的 `CardData` 定义（可绑定卡图、背景及法线等资源）；`OwnedCard`（`scripts/data/owned_card.gd`）保存持有卡外观、符文、伤势与永久成长等实例变化；`BattleSquadState`（`scripts/battle/battle_squad_state.gd`）保存当前战斗状态。换图与动效可沿用现有资源绑定；卡牌 ID、牌池、数值与实例记录涉及玩法变更，非授权不改。
- **JSON 与生成脚本**：`data/events/`、`data/tasks/`、`data/demo2/` 的 JSON 由对应服务与效果代码读取。修改 `tools/` 下脚本的生成产物（如 `tools/generate_placeholder_card_resources.gd`、`tools/generate_equipment_indicator_catalog.gd`）时，须先核对输入输出，改源数据或生成逻辑后按任务范围重跑并检查差异。正式 `CardData` 资源可按现有工作流定向编辑。
- **Godot 文本资源与引用完整性**：定向编辑 `.tscn` / `.tres` 时，保持现有节点名、节点路径、引用 ID 和资源 UID 的对应关系；移动资源优先使用 Godot 文件系统面板并检查引用者；随脚本、Shader 或素材保留对应的 `.uid`、`.import` 文件，交由 Godot 生成或更新标识与导入设置。
- **忽略目录与本机数据**：`.godot/`、`builds/`、`art_handoff/`、`assets/2x/`、`assets/4x/` 等在 `.gitignore` 中忽略。交接素材时写明哪些源文件需另行提供，正式运行时资源应放入约定的受版本控制目录。区分 `user://` 下的本机调参值与项目默认值，验证使用临时测试数据或专用测试档。

## 音效与音乐规范

- **路径与服务**：素材位于 `assets/audio/`（短音效为 WAV/MP3，BGM 在 `assets/audio/bgm/`）。`scripts/battle/battle_audio_service.gd` 管理战斗 SFX 池与背景音乐（近战/远程/法术均分发起与命中音效，防御目前仅发起音效，治疗暂无对应池）；`scripts/ui/event_coin_presentation.gd` 为事件金币播放入口。
- **混音与倍速约束**：各战斗音效池有 3 个可轮用声部；同类变体与 BGM 使用独立随机源；代码内起始音量分别为 SFX `-8 dB`、BGM `-12 dB`，总音量走 `Master`；局内打开设置时音乐继续播放并渐入低通滤波。新增音效优先复用现有触发点，重点核对连续触发、叠音、静音、暂停及 `1× / 2× / 3×` 倍速表现。
- **交付建议**：短音效优先导出 WAV，音乐沿用现有可导入格式，并保留可编辑工程或无损母版；每个音频写明用途、场景、触发阶段、建议音量、变体、循环点/自然结束方式及素材来源与使用许可；新增菜单、开包、符文等音效前先确认本批覆盖的场景与触发点。

## 像素画面与动效规范

- **像素保真原则**：画面严格使用素材原生像素尺寸与比例、整数定位和最近邻采样。空间不足优先调整容器或间距，禁止擅自缩放/拉伸/压扁素材；确需调整素材显示尺寸时先向用户确认。
- **悬停、检视与呼吸光**：卡牌悬停与检视使用多层合成与透视（先核对内层 `SubViewport` 采样、轮廓裁切与覆盖层对齐，见 `scripts/ui/inspection_card_surface.gd`）。呼吸光统一复用 `shaders/gamepad_focus_glow.gdshader`，使用素材透明轮廓并设置 `use_silhouette = true`、`pulse_weight = 1.0`。
- **美术资源分类与交付**：素材按职责放在 `assets/card_art/`、`assets/card_backgrounds/`、`assets/card_frames/`、`assets/card_ui/`、`assets/ui/`、`assets/effects/`，着色器在 `shaders/`。优先交付可编辑 `.aseprite` 源稿与实际可导入的透明 PNG 或序列，并附原始尺寸、帧数、播放节奏、对齐点、安全边、分层/遮罩/法线、混合模式、透明度以及来源与使用许可。
- **开发工具与参数注释**：主菜单或局内大厅可通过 **设置 → 开发工具**（局内亦可按 `F2`）打开攻击特效、开包特效、卡包凹凸、卡面、卡牌纹理、卡名字体与战斗实验室。新增可调常量必须在**同一行**写中文 `#` 注释说明其控制的效果，并区分本机保存的调参值与项目默认值。

## 验证与命令入口

- **Godot CLI 运行约束**：通过终端启动的所有 Godot 进程必须串行执行，并显式指定 `--log-file /private/tmp/project-card-<用途>.log`（避免受限环境或日志轮转触发原生崩溃）。
- **常用命令行**：

```zsh
project_card_dir='/Users/Zhuanz/Documents/Codex/Project Card'
project_card_godot='/Users/Zhuanz/Library/Application Support/Steam/steamapps/common/Godot Engine/Godot.app/Contents/MacOS/Godot'

# 导入刷新（首次启动或新增素材后）
"$project_card_godot" --headless --path "$project_card_dir" \
  --log-file /private/tmp/project-card-antigravity-import.log --import

# 音效运行时测试
"$project_card_godot" --headless --path "$project_card_dir" \
  --log-file /private/tmp/project-card-antigravity-audio.log \
  --script res://tests/d2_12_wounds_audio_runtime_test.gd

# 攻击特效测试
"$project_card_godot" --headless --path "$project_card_dir" \
  --log-file /private/tmp/project-card-antigravity-attack-effect.log \
  --script res://tests/attack_effect_lab_test.gd
```

- **真机与窗口验收**：音效需在真实窗口试听并发、循环接缝与重复操作；画面与 Shader/卡面采样（如 `tests/card_finish_sampling_test.gd`）需在真实渲染窗口检查常态/悬停/检视、图层、输入命中与退出恢复；涉及性能的改动须在相同设备、分辨率与操作路径下做前后对照并记录帧时间/FPS 及窗口模式。

## 设计资料读取与批交付要求

- **资料按需读取**：入门看 `docs/DEVELOPER_GAME_RULES.md`；底层通用规则查 `GAMEPLAY_DESIGN.md`；时序/倍率/界面规格查 `docs/GAMEPLAY_RULE_DETAILS.md`；具体角色、卡牌、纹章与伤势查 `docs/CARD_CHARACTER_DESIGN.md`；视觉/工具按需查 `docs/VISUAL_REFERENCES.md`、`docs/CARD_FINISH_PREVIEW.md`、`docs/ATTACK_EFFECT_LAB_GUIDE.md`、`docs/CARD_TEXTURE_TUNER.md`、`docs/CARD_ART_TUNER_REFACTOR_20261013.md`、`docs/START_MENU_IMPLEMENTATION.md` 与 `docs/WINDOWS_BATTLE_PERFORMANCE.md`。
- **每批任务交付清单**：须明确本次任务边界（入口、参考、目标与可改文件）、素材与参数（源稿/运行时文件/路径/授权/触发点增益或尺寸图层可调时长）、以及验收记录（同一入口前后对照、实际运行过的命令/场景/日志/预览位置与共享文件接手说明）。
