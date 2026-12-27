# 四张地图的抽屉和光照

[手机竖屏实录](phone.mp4) 以 24 帧每秒录制，共 24 秒。上方展示实战机位，下方同步放大玩家的法术区和资源区。每段先展示事件抽牌，再回到中午的战场，过渡到夜间。

| 起点 | 地图 | 双方抽屉放入卡牌 | 事件板 | 中午 | 夜间 |
| --- | --- | --- | --- | --- | --- |
| 0 秒 | 灵染之森 | [操作区](../atmosphere_drawers/spirit_stained_forest.png) | [抽牌](mobile/spirit_stained_forest-event.png) | [中午](mobile/spirit_stained_forest-day.png) | [夜间](mobile/spirit_stained_forest-night.png) |
| 6 秒 | 扭曲矿脉 | [操作区](../atmosphere_drawers/twisted_vein.png) | [抽牌](mobile/twisted_vein-event.png) | [中午](mobile/twisted_vein-day.png) | [夜间](mobile/twisted_vein-night.png) |
| 12 秒 | 冥河墓穴 | [操作区](../atmosphere_drawers/styx_tomb.png) | [抽牌](mobile/styx_tomb-event.png) | [中午](mobile/styx_tomb-day.png) | [夜间](mobile/styx_tomb-night.png) |
| 18 秒 | 嚼骨部落 | [操作区](../atmosphere_drawers/bone_tribe.png) | [抽牌](mobile/bone_tribe-event.png) | [中午](mobile/bone_tribe-day.png) | [夜间](mobile/bone_tribe-night.png) |

[图册](../holiday_20261226/index.html) 可横向比较四图，也能单看某一地图的时段、天气、收藏、事件与抽屉。嚼骨部落可在视觉预览中选择，正式路线的抽取范围保持原样。

## 受光范围

局内 WoodWorld 统一驱动环境光、主光、英雄附近的火光和时段。立体模型共用桌面的灯。事件板的独立视口、敌方二维人物与局内收藏书同步读取这些光照参数。卡面插画和边框保留轻度受光，名称、数值和操作提示保留原色。局外主机灯光独立。

[四图切换记录](switch-report.json) · [抽屉与拖放验证](../atmosphere_drawers/validation-summary.json) · [事件板投影及点击](../atmosphere_event/verification.json) · [光照分层对照](../atmosphere_light/light-report.json)

## 复查

在项目根目录运行以下命令打开可交互的实机预览。使用独立临时存档。选定地图后，可切换四个时段、天气与视角。

```sh
python3 tools/run_godot.py --check-errors -- --resolution 1280x720 --script res://tools/preview_table_maps.gd -- --hold --output=/private/tmp/ember-table-review
```
