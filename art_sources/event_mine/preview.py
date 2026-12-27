"""沿用月辉场景的相机和灯光，渲染整板或默认的 18 件 GLB 回读图。"""
from pathlib import Path
import bpy
import sys

assert bpy.app.background
scene = bpy.context.scene
here = Path(__file__).resolve().parent
whole = "--whole" in sys.argv
for ob in scene.objects:
    if ob.type == "MESH":
        ob.hide_render = True
source = here.parents[1] / "assets/ui/event_mine" / ("moonstone.glb" if whole else "mine_parts.glb")
bpy.ops.import_scene.gltf(filepath=str(source))
objects = [o for o in bpy.context.selected_objects if o.type == "MESH"]
assert len(objects) == (1 if whole else 18)
# 将深色背景单独放在接触阴影下。展示用地面不参与导出。
bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, -.01))
floor = bpy.context.object
mat = bpy.data.materials.new("Backdrop")
mat.use_nodes = True
shader = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
shader.inputs["Base Color"].default_value = (.005, .008, .043, 1)
shader.inputs["Roughness"].default_value = 1
shader.inputs["Specular IOR Level"].default_value = .02
floor.data.materials.append(mat)
scene.render.engine = "CYCLES"
scene.cycles.samples = 8
scene.view_settings.exposure -= .95
scene.cycles.use_denoising = True
scene.render.resolution_x, scene.render.resolution_y = 2304, 832
scene.render.resolution_percentage = 100
scene.camera.data.ortho_scale = 8.85
scene.render.filepath = str(here / ("Moonstone-board.png" if whole else "Moonstone.png"))
bpy.ops.render.render(write_still=True)
