# D2-1 卡牌与效果数据

[灰烬证册效果样本](../data/demo2/ash_ledger_effect_samples.json)保存发布数据，[Godot 效果定义](../scripts/battle/effects/battle_effect_definition.gd)解释运行时字段，[同步校验器](../scripts/sync_demo2_d2_1_effect_samples.py)定义审阅表字段与选项。离线回归覆盖真实样本、无效输入及序列化往返。[Python 测试](../tests/test_d2_1_effect_data.py)

- 卡牌审阅表按卡牌记录来源与人工反馈，效果定义表按原子效果记录程序参数。卡牌规则确认和结构化拆分确认分别核对。源表摘录、原始提问及人工回复用于追溯，发布使用已确认版本。
- 卡牌与效果的稳定 ID 随原身份保留，改名、移动行列或重排效果不改变 ID。退役 ID 保留给历史记录。字段含义出现不兼容变化时更新 schema 版本。
- 飞书同步范围限审阅库，别名、选项与人工反馈保留。先前确认的热诚源表迁移只覆盖当次授权范围。
- 将来需要“指定效果结束后触发”时，先确认自然到期、取消和驱散中哪些结束原因符合条件，再按具体运行时实例建立关联。

旧批次的确认、计数和取代关系可从 `git show b743044:docs/D2_1_DATA_SCHEMA.md` 追溯。
