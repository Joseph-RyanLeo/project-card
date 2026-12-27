"""在工厂后台进程打开 Moonstone.blend 后执行。合并仅涉及导出副本。"""
import json
import struct
from pathlib import Path

import bpy

assert bpy.app.background
OUTPUT = Path(bpy.data.filepath).resolve().parents[2] / "assets/ui/event_mine"
ORDER = ["Ground contact", "Dry paint", "Stone", "Polished"]


def write_glb(filename, whole=False):
    output = OUTPUT / filename
    bpy.ops.export_scene.gltf(
        filepath=str(output), export_format="GLB", use_selection=True,
        export_vertex_color="ACTIVE", export_normals=True, export_texcoords=False,
        export_animations=False, export_yup=True,
    )
    raw = output.read_bytes()
    end = 20 + struct.unpack_from("<I", raw, 12)[0]
    doc = json.loads(raw[20:end])
    assert len(doc["meshes"]) == (1 if whole else 18)
    for mesh in doc["meshes"]:
        surfaces = mesh["primitives"]
        assert all({"NORMAL", "COLOR_0"} <= item["attributes"].keys() for item in surfaces)
        if whole:
            # EventMine.tscn 的四个覆盖材质按表面下标引用。
            def paint(item):
                return doc["materials"][item["material"]]["name"]
            surfaces.sort(key=lambda item: ORDER.index(paint(item)))
            assert list(map(paint, surfaces)) == ORDER
    for material in doc["materials"]:
        name = material["name"]
        if name == "Ground contact":
            # Blender 的透明混合节点会被直接导成白色自发光，改用顶点 Alpha。
            material.clear()
            material.update(name=name, doubleSided=True, alphaMode="BLEND",
                            extensions={"KHR_materials_unlit": {}})
        elif whole:
            roughness = material["pbrMetallicRoughness"]["roughnessFactor"]
            material.clear()
            material.update(name=name, doubleSided=True,
                            pbrMetallicRoughness={"metallicFactor": 0, "roughnessFactor": roughness})
        elif name in ("Lantern", "Gill"):
            assert max(material["emissiveFactor"]) > 0
    extensions = set() if whole else set(doc.get("extensionsUsed", []))
    doc["extensionsUsed"] = sorted(extensions | {"KHR_materials_unlit"})
    header = json.dumps(doc, separators=(",", ":")).encode()
    header += b" " * (-len(header) % 4)
    size = 20 + len(header) + len(raw) - end
    output.write_bytes(struct.pack("<4sIII4s", b"glTF", 2, size, len(header), b"JSON") + header + raw[end:])


if __name__ == "__main__":
    bpy.ops.object.select_all(action="DESELECT")
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH" and not obj.hide_render:
            # 旧整板保留四表面，分件导出才使用独立光源。
            for slot in obj.material_slots:
                if slot.material.name in ("Lantern", "Gill"):
                    slot.material = bpy.data.materials["Dry paint"]
            obj.select_set(True)
    bpy.context.view_layer.objects.active = bpy.context.selected_objects[0]
    bpy.ops.object.join()
    bpy.context.active_object.name = "Moonstone"
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    write_glb("moonstone.glb", whole=True)
