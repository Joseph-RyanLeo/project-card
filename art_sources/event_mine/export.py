"""在 Blender 后台打开 Moonstone.blend 后执行。只合并导出副本，不保存当前场景。"""
import json
import struct
from pathlib import Path

import bpy

scene = bpy.context.scene
root = Path(bpy.data.filepath).resolve().parents[2]
output = root / "assets/ui/event_mine/moonstone.glb"
# 分件合并时保留三种漆面和独立的接触阴影。
bpy.ops.object.select_all(action="DESELECT")
for obj in scene.objects:
    if obj.type == "MESH" and not obj.hide_render:
        obj.select_set(True)
bpy.context.view_layer.objects.active = bpy.context.selected_objects[0]
bpy.ops.object.join()
bpy.context.active_object.name = "Moonstone"
bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
roughness = {}
for mat in bpy.context.active_object.data.materials:
    if mat.name != "Ground contact":
        shader = next(node for node in mat.node_tree.nodes if node.type == "BSDF_PRINCIPLED")
        roughness[mat.name] = shader.inputs["Roughness"].default_value
bpy.ops.export_scene.gltf(
    filepath=str(output), export_format="GLB", use_selection=True,
    export_vertex_color="ACTIVE", export_normals=True, export_texcoords=False,
    export_animations=False,
)

# 保留 Blender 的漆面粗糙度，接触阴影单独使用透明混合。
raw = output.read_bytes()
end = 20 + struct.unpack_from("<I", raw, 12)[0]
doc = json.loads(raw[20:end])
# 固定 Godot 场景中材质覆盖的顺序，与 Blender 的选中顺序无关。
surfaces = doc["meshes"][0]["primitives"]
order = ["Ground contact", "Dry paint", "Stone", "Polished"]
surfaces.sort(key=lambda item: order.index(doc["materials"][item["material"]]["name"]))
assert [doc["materials"][item["material"]]["name"] for item in surfaces] == order
assert all({"NORMAL", "COLOR_0"} <= item["attributes"].keys() for item in surfaces)
for material in doc["materials"]:
    name = material["name"]
    material.clear()
    material.update(name=name, doubleSided=True)
    if name == "Ground contact":
        material.update(alphaMode="BLEND", extensions={"KHR_materials_unlit": {}})
    else:
        material["pbrMetallicRoughness"] = {"metallicFactor": 0, "roughnessFactor": roughness[name]}
doc["extensionsUsed"] = ["KHR_materials_unlit"]
header = json.dumps(doc, separators=(",", ":")).encode()
header += b" " * (-len(header) % 4)
size = 20 + len(header) + len(raw) - end
output.write_bytes(struct.pack("<4sIII4s", b"glTF", 2, size, len(header), b"JSON") + header + raw[end:])
