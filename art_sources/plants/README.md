# 通用植物

![图 8 对应视角，GLB 回读，俯角 18°](Plants.png)

[查看较高视角（图 9，俯角 46°）](Plants_high.png) · [实测尺寸、分件、材质和文件校验值](manifest.json)

本组按用户提供的图 8、图 9 在 Blender 5.3.1 本地重新建模，供《迷宫牌》使用。两张图对应同一组九款植物，顺序均从左到右、从上到下。未上传原图，也未使用外部模型或贴图。两张参考的局部比例略有不同，以低角度的剪影为主，结合俯视图安排叶片、伞面斑点和开口。背面、根部、花萼和腔深按可旋转摆件补全。

## 模型清单

尺寸按宽 × 深 × 高排列，单位为米。以项目已有的蘑菇、蕨类、花丛、拱根等摆件的实际宽度为标尺。预览按参考图逐格取景，未改变游戏模型的尺寸。

|图位|植物|分件源文件|游戏模型|尺寸|三角面|
|---|---|---|---|---|---:|
|1|蓝斑菇|[BLEND](plant_azure_caps/plant_azure_caps.blend)|[plant_azure_caps](../../assets/props/plants/plant_azure_caps/plant_azure_caps.glb)|1.24 × 0.84 × 0.98|7,500|
|2|金灯花|[BLEND](plant_lantern_bloom/plant_lantern_bloom.blend)|[plant_lantern_bloom](../../assets/props/plants/plant_lantern_bloom/plant_lantern_bloom.glb)|1.15 × 0.66 × 0.94|7,228|
|3|紫缘层菌|[BLEND](plant_violet_shelf/plant_violet_shelf.blend)|[plant_violet_shelf](../../assets/props/plants/plant_violet_shelf/plant_violet_shelf.glb)|1.42 × 0.97 × 0.96|7,464|
|4|双卷蕨|[BLEND](plant_curl_fern/plant_curl_fern.blend)|[plant_curl_fern](../../assets/props/plants/plant_curl_fern/plant_curl_fern.glb)|1.45 × 0.79 × 1.01|6,448|
|5|星辉花|[BLEND](plant_star_bloom/plant_star_bloom.blend)|[plant_star_bloom](../../assets/props/plants/plant_star_bloom/plant_star_bloom.glb)|1.34 × 1.05 × 0.78|7,740|
|6|荆棘拱门|[BLEND](plant_thorn_arch/plant_thorn_arch.blend)|[plant_thorn_arch](../../assets/props/plants/plant_thorn_arch/plant_thorn_arch.glb)|2.09 × 0.93 × 1.18|7,326|
|7|黄泡荚|[BLEND](plant_puff_pods/plant_puff_pods.blend)|[plant_puff_pods](../../assets/props/plants/plant_puff_pods/plant_puff_pods.glb)|1.24 × 1.00 × 0.81|6,416|
|8|红玉果|[BLEND](plant_ruby_berries/plant_ruby_berries.blend)|[plant_ruby_berries](../../assets/props/plants/plant_ruby_berries/plant_ruby_berries.glb)|1.29 × 0.87 × 0.76|6,426|
|9|双生瓶草|[BLEND](plant_twin_pitchers/plant_twin_pitchers.blend)|[plant_twin_pitchers](../../assets/props/plants/plant_twin_pitchers/plant_twin_pitchers.glb)|1.26 × 0.76 × 1.05|5,120|

## 编辑与材质

每份 BLEND 的同名空物体带动整株，子物体保留可编辑截面。打开源文件可直接选中菌盖、叶片、果萼等分件。在黄泡荚和双生瓶草的主体上，选择顶点组 `Cavity` 可单独修改内壁和腔底。

[生成器](model.py) 复用 [woodland/build.py](../woodland/build.py) 的闭合网格、岩石、柔化法线、环境遮蔽、底心定位和 GLB 导出。叶缘、中脉和叶背用同一圈截面塑形，卷芽与荆棘按曲线改变粗细，菌褶、瓶唇和荚壳用不同轮廓收口。色带在截面上指定，再叠加局部遮蔽和发光部位映在周围表面的颜色。源文件的 `Pigment` 顶点色导出为 `COLOR_0`，无图像纹理或 UV。

游戏文件为普通 GLB 2.0，根节点在包围盒底心，Y 向上，正面朝 +Z。每份仅有一个静态网格，保留 2 到 4 个表面。[事件布景视图](../../scripts/ui/event_decor_view.gd) 按材质名选取涂装或发光逻辑。

|材质|部位|
|---|---|
|`Dry paint`、`Stone`|叶片、木质部、花瓣、哑光果壳与岩石|
|`Polished`|卷芽、象牙刺、果皮、树脂珠、瓶草唇缘|
|`Firefly`、`Gill`|蓝斑菇的伞面、菌褶和斑点，以及星辉花的三枚花蕊|
|`Lantern`|金灯花的两颗灯果|

两张预览均从 GLB 重新载入模型，在独立的 Cycles 摄影棚渲染。正式布景中的涂装、光照、粒子和呼吸效果由引擎控制。

## 重建和检查

在项目根目录用独立后台进程运行。重建会覆盖所选模型的源文件和 GLB，请先另存手工编辑。给 `model.py` 末尾的 `--` 追加图位可只做指定款，例如 `-- 3 7 9`。全量检查通过后会更新 `manifest.json`。

```sh
BL="$HOME/Library/Application Support/Steam/steamapps/common/Blender/Blender.app/Contents/MacOS/Blender"
"$BL" -b --factory-startup --disable-autoexec -t 2 --python-exit-code 1 -P art_sources/plants/model.py --
"$BL" -b --factory-startup --disable-autoexec -t 2 --python-exit-code 1 -P art_sources/plants/check.py --
"$BL" -b --factory-startup --disable-autoexec -t 2 --python-exit-code 1 -P art_sources/plants/preview.py -- art_sources/plants/Plants.png --elevation 18
"$BL" -b --factory-startup --disable-autoexec -t 2 --python-exit-code 1 -P art_sources/plants/preview.py -- art_sources/plants/Plants_high.png --elevation 46
```

本次回读九款共 201 个源分件、61,668 个三角面。分件网格封闭，检查了法线、孤立点、零面积面、重复三角面、不共顶点的自交、底部接触和内腔穿插。叶基、果梗、苔块和岩石允许彼此嵌接。另用 `blender-game-art` 的 `check_glb`、`uv_check`、`review_renders` 检查独立文件、UV 需求、前方、相反斜角、顶面和底面。Godot 的导入与布景验收由主项目统一执行。
