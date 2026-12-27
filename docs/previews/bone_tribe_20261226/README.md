# 嚼骨部落 · 整桌微缩地图

实现入口：`scripts/ui/table_maps/bone_tribe.gd`。新增内容全部按 `bone_tribe` 隔离，没有修改公共灯光、场景、其他地图、模型源文件、路线或概率数据。

## 布景与流程

直接复用 `assets/props/bone_tribe` 中的兽骨堆、巨兽肋骨、兽皮帐、图腾、晾肉架、战鼓、木栅、战旗、獠牙盾、骨篱笆、骨斧及颅骨火盆。原模型保留不动，实例使用本地图专有材质识别骨色和火焰发光色。

`_ready()` 一次性建立橘色岩土、两个挖坑剖面、原有摆件、少量枯草和五段贴地拖血痕。主坑位于敌方英雄和我方法术抽屉之间；右上有副坑；收藏视角保留库存框上沿的小型营地。英雄底座下方降回原木接触高度。坑壁与底床相差约 0.45 米，使用真实网格和遮挡。地面的细砂、土层与裂纹在岩土材质上计算。

公共加载器只需在 `WoodWorld/Table` 下挂载一个无必填构造参数的节点，再持续调用：

```gdscript
map.set_atmosphere(phase, weather, seconds)
```

`phase` 的 0/1/2/3 为上午/中午/下午/晚上，支持小数过渡，4 回到上午。`weather` 为 `clear`、`sand` 或 `blood_rain`；独立的 `seconds` 控制火焰形变、局部灯光、草叶、火星、扬沙、血雨与落点。白天岩土略压暗，夜间保留血色和骨层明暗。公共天光、卡牌和家具的整体着色继续由公共集成负责。

直接读取 `map_function_layout.gd` 的 `reserved_regions("bone_tribe")`；在两个收藏功能框内保留平地底色，移除原有下侧骨坑、草和高摆件。GLB 以实际投影包围盒加四像素余量检查；岩块、草叶及四种动态实例也避开保留区。英雄外侧不再添加实体。八处火盆均有真实局部光，其中两处开启阴影。岩块按三种材质合批，另以 `MultiMesh` 绘制零散长骨和天气。这里的实例变换在独立秒数下直接计算，不注册额外 `_process()`、定时器或全局渲染回调；节点释放时连同局部材质、灯光和实例一起释放。布局只用自身固定种子的 `RandomNumberGenerator`，天气刷新不再取随机数。

## 实机预览

原画幅截图为 1280×720，来自真实 `Main.tscn`、`WoodWorld` 与正常两种镜头。`battle-0/1/2/3-clear.png` 和 `collection-0/1/2/3-clear.png` 对应四时段；额外的 `collection-1-sand.png` 和 `collection-1-blood_rain.png` 对应独立天气。

`bone_tribe_realtime.mp4` 是联调避让后的 1280×720、30 fps、2 秒无声原速短预览，前一秒为中午扬沙，后一秒为夜间血雨及火光。天气秒数每帧前进 1/30 秒，未加速。按联调要求停止长录制；四时段和收藏视角见原画幅截图。

## 复现与验证

存档只指向 `/private/tmp/bone-tribe-preview-<进程号>.json`；不保存或修改用户设置。所有 Godot 命令使用项目统一入口：

```sh
python3 tools/run_godot.py --check-errors -- --headless --script res://docs/previews/bone_tribe_20261226/verify.gd
python3 tools/run_godot.py --check-errors -- --resolution 1280x720 --script res://docs/previews/bone_tribe_20261226/preview.gd -- --profile
python3 tools/run_godot.py --check-errors -- --resolution 1280x720 --fixed-fps 30 --script res://docs/previews/bone_tribe_20261226/preview.gd -- --short-clip
```

`verify.gd` 检查地表法线、坑深、四时段与独立天气、动态实例坐标、随机源隔离、节点/材质数量稳定及释放。`preview.gd` 通过已有公共地图接口加载，检查真实切图后旧地图释放；`--profile` 在正常运行中记录三种天气的帧间隔和地图更新成本。运行结果见 `validation.txt`。
