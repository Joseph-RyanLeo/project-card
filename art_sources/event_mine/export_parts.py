"""在 Blender 后台打开 Moonstone.blend 后运行，仅导出 18 个独立摆件。"""
import bpy
import sys
from mathutils import Matrix, Vector
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from export import write_glb

assert bpy.app.background
scene = bpy.context.scene
groups = [o for o in scene.objects if o.type == "EMPTY" and not o.parent]
meshes = []
for group in groups:
    parts = [p for p in group.children_recursive if p.type == "MESH" and not p.hide_render]
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    ob = bpy.context.active_object
    # 原稿包含偏离几何中心的原点（例如轨道），改用摆件包围框中心在桌面的投影。
    world = ob.matrix_world.copy()
    points = [world @ v.co for v in ob.data.vertices]
    pivot = Vector([0.5 * (min(p[i] for p in points) + max(p[i] for p in points)) for i in (0, 1)] + [0])
    ob.parent = None
    ob.matrix_world = Matrix.Translation(-pivot) @ world
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    ob.location = pivot
    ob.name = "mine_" + group.name.lower().replace(" ", "_").replace(".", "_")
    meshes.append(ob)

bpy.ops.object.select_all(action="DESELECT")
for ob in meshes:
    ob.select_set(True)
write_glb("mine_parts.glb")
