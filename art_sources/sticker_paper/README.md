# 贴纸羊皮纸

`scripts/ui/sticker_paper.gd` 是可直接 `new()` 的 `TextureRect`。根节点固定195×148，局部原点对应纸面左上角；内部画面额外伸出6像素容纳投影，根节点尺寸和贴纸坐标不因此改变。

纸张使用原生 `SurfaceTool`，包含纸面、纸背与三层0.42像素厚的切边。右上角沿24像素斜边反卷，左上和右下另有小卷角；既有贴纸矩形x9–186/y10–138维持平直。右上x143–195/y0–66只有克制的残金月饰，供调用方叠加原生刮刀，不含刮刀、字或玩法。

材质通过 `shaders/sticker_paper.gdshader` 提供细纤维、旧纸云斑、磨损发丝边、浅金棕星月罗盘暗纹及软接触投影。亮度以收藏册 `top_spread.png` 的黄色纸面为参考。透明正交SubViewport以4倍分辨率渲染一次，拍为共享ImageTexture后释放3D场景；后续实例直接用静态缓存，主流程不保留连续渲染。

独立预览：`python3 tools/run_godot.py --check-errors -- --rendering-method gl_compatibility --resolution 1040x790 --script res://art_sources/sticker_paper/preview.gd`。预览输出 `paper.png`（含6像素投影边距的透明4倍纹理）与 `preview.png`（正式组件四倍展示的Godot截图）。
