# 局外实物精修 · 实机验收

正式场景为`scenes/StartMenu.tscn`，使用现有选档主机、书架大厅和交互控件。静帧为1280×720正常镜头；[原速动态预览](original_speed.mp4)为1920×1080、60 FPS，保持原始动画时间，不加速。预览固定使用正式矿脉待机图，便于核对物件层次。所有测试均使用独立临时存档与本机设置文件。

## 查看画面

- [三台选档主机](01_slot_picker.png)
- [英雄区与主机](02_hub_heroes.png)
- [规则书悬停](03_hover_HubSettingsButton.png)、[珍藏册悬停](03_hover_GalleryButton.png)、[电源悬停](03_hover_HubReturnButton.png)
- [任务区主线／支线完整卡带](04_hub_tasks.png)
- [三类插槽装入后的状态](05_inserted_cartridges.png)
- [保存后的选档主机](06_saved_slot.png)
- [窗口画布上的携带状态](07_carry_hero.png)

![大厅插入态](05_inserted_cartridges.png)

## 换贴图与调用链

换贴图的字段、ID和原生尺寸见[菜单实现说明](../../START_MENU_IMPLEMENTATION.md#2026-12-26局外实物精修与换贴图)。入口是`resources/ui/arcade_artwork.tres`，英雄、任务与主机铭牌互相独立。空项保留原稿；换图不会改任务、英雄或存档数据。

原`ArcadeMonitor.cartridge_art()`增加标签内页与结构细节，货架、选档、插槽、拿起和飞行统一使用它。原图集、主支线长短、英雄两像素底边、已完成任务的置灰材质、抓取点、两段插入与保存接口均复用。

现有货架将书脊画在同一张静态图内，无法单独位移或换标签，因此新增`arcade_surface_finish.gd`负责原图上方的像素结构与光影、`arcade_prop_feedback.gd`负责实物悬停，`arcade_artwork.gd`只保存美术贴图。书脊仍取原图的`AtlasTexture`，不是另一套美术资源。

`amount`属性赋值器集中更新位移、阴影和高光，`Tween`负责推进时间；物件按整像素移动，命中控件保持原位。卡带内页和压边用`use_parent_material`继承已完成任务的置灰。共享美术资源用`static var`读取，避免编译时把空标签字典折叠为常量。

## 验证记录

- 新增`tests/arcade_polish_test.gd`：38项通过，覆盖实物悬停与焦点、移出复位、设置／珍藏册切页、悬停不误点、不改存档、轻按携带、右键归位、支线拖入和保存重进、三处独立换图。
- 原`tests/start_menu_test.gd`：98项通过，覆盖三档轮选、档位路由、读档、删除确认、英雄插槽、携带抓取点、PLAY与教程开包、暂停与局后流程、保存失败回滚。
- 原`tests/d3_4_ui_test.gd`：42项通过，覆盖购买与失败回滚、主线／支线长短、实际拖入与取出、任务状态和任务路由。旧拖动断言已改为比较窗口画布上的抓取点，并允许整像素定位带来的半像素误差；从插槽拿起后会露出完整下半壳，不能拿新图中心代替抓取点。
- 透明标签GPU像素补验：7项通过。给不同原稿贴同一张全透明标签，分别采样英雄与任务内页的三个位置，确认像素一致且露出独立纸底，不再透出旧图案。[补验脚本](label_alpha_probe.gd.txt)以文本归档，复制到临时路径即可复验。
- 本轮修改范围和最终全项目lint均通过（最终检查6635个文件）；GPU验证无GDScript或着色器错误。早先并行模块尚未生成的UID已由对应模块补齐，本轮没有越界修改。

完整输出见[验证日志](verification.log)。

正常GPU运行的独立采样为Apple M4、Godot 4.8 Compatibility：413帧，逻辑帧间隔中位数／P95／最大值均为8.33ms。采样只覆盖静置与左右横移，不包含启动、截图写盘或MovieWriter编码。离线录制的墙钟耗时不作为交互帧率；动态文件按原60 FPS时间轴播放。

测试目录：`/private/tmp/project-card-arcade-polish-test`、`/private/tmp/project-card-four-menu-test`、`/private/tmp/project-card-d3-4-ui-test`。没有使用真实玩家存档或设置文件。

## 复验命令

```sh
python3 tools/run_godot.py --check-errors -- --script tests/arcade_polish_test.gd -- capture
python3 tools/run_godot.py --check-errors -- --script tests/start_menu_test.gd
python3 tools/run_godot.py --check-errors -- --script tests/d3_4_ui_test.gd
python3 tools/lint_project.py
cp docs/previews/arcade_polish_20261226/label_alpha_probe.gd.txt /private/tmp/arcade_label_alpha_probe.gd
python3 tools/run_godot.py --check-errors -- --script /private/tmp/arcade_label_alpha_probe.gd
```

原速视频由同一专项录制，再转为便于查看的H.264；没有重定时或另加音乐：

```sh
python3 tools/run_godot.py --check-errors -- --script tests/arcade_polish_test.gd --write-movie /private/tmp/project-card-arcade-polish-final.avi --fixed-fps 60 -- capture movie
ffmpeg -y -i /private/tmp/project-card-arcade-polish-final.avi -an -c:v libx264 -preset medium -crf 20 -pix_fmt yuv420p -movflags +faststart docs/previews/arcade_polish_20261226/original_speed.mp4
```
