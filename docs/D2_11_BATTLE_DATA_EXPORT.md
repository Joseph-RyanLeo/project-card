# 战斗诊断数据导出

战斗结算面板的「导出战斗数据」保存单场战斗的 UTF-8 JSON。[记录器](../scripts/battle/battle_diagnostic_recorder.gd) · [序列化器](../scripts/battle/battle_diagnostic_serializer.gd) · [导出回归](../tests/battle_diagnostic_export_test.gd)

读取端按 `schema_version` 解析，跳过未知的可选字段，将显式 `unknown` 和 `available: false` 视为未知。新增可选字段沿用原版本；改变已有字段的类型、单位、语义、时间线含义或对齐键时递增版本并记录迁移方式。

把诊断功能移植到旧版时，以实际目标提交核对控制器事件、公式和序列化接口。
