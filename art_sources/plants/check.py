"""在全新 Blender 进程中回读项目 GLB 及分件源文件，检查接触、拓扑与导出约定。"""
import hashlib
import json
import sys
from itertools import combinations
from pathlib import Path

import bmesh
import bpy
from mathutils.bvhtree import BVHTree

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import plant_catalog as pack


def inspect_parts(slug):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    with bpy.data.libraries.load(str(pack.src / slug / (slug + ".blend"))) as (_, dst):
        dst.collections = [slug]
    coll = dst.collections[0]
    bpy.context.scene.collection.children.link(coll)
    bpy.context.view_layer.update()
    bvh = {}
    cavities = {}
    ground = set()
    failures = []
    for o in coll.objects:
        if o.type != "MESH":
            continue
        mesh = o.data
        assert mesh.color_attributes.active_color.name == "Pigment"
        bm = bmesh.new()
        bm.from_mesh(mesh)
        assert all(v.link_faces for v in bm.verts)
        assert all(e.is_manifold and e.is_contiguous for e in bm.edges)
        assert bm.calc_volume(signed=True) > 0
        bm.free()
        pts = [o.matrix_world @ v.co for v in mesh.vertices]
        if min(p.z for p in pts) < 1e-5:
            ground.add(o.name)
        faces = [tuple(t.vertices) for t in mesh.loop_triangles]
        tree = BVHTree.FromPolygons(pts, faces, all_triangles=True)
        bvh[o.name] = tree
        if "Cavity" in o.vertex_groups:
            group = o.vertex_groups["Cavity"].index
            inside = {v.index for v in mesh.vertices if any(g.group == group for g in v.groups)}
            inner_faces = [f for f in faces if inside.issuperset(f)]
            assert inner_faces
            cavities[o.name] = BVHTree.FromPolygons(pts, inner_faces, all_triangles=True)
        overlap = [(a, b) for a, b in tree.overlap(tree) if a < b and set(faces[a]).isdisjoint(faces[b])]
        if overlap:
            failures.append(("self-cross", o.name, len(overlap), overlap[0]))
    # 穿入果壳或瓶身的叶基不能从腔内露出。
    for vessel, inner in cavities.items():
        for other, tree in bvh.items():
            if vessel != other and tree.overlap(inner):
                failures.append(("pierced", vessel, other))
    # 根、果和瓣允许独立相接。每片最终必须连到一个实际落地的分件。
    contacts = [(a, b) for a, b in combinations(bvh, 2) if bvh[a].overlap(bvh[b])]
    reached = set(ground)
    while True:
        old = reached.copy()
        for a, b in contacts:
            if a in reached or b in reached:
                reached.update((a, b))
        if old == reached:
            break
    if set(bvh) - reached:
        failures.append(("detached", sorted(set(bvh) - reached)))
    print(slug, "parts", len(bvh), "ground", sorted(ground), "issues", failures, flush=True)
    return len(bvh), failures


def inspect_glb(slug):
    file = pack.out / slug / (slug + ".glb")
    data = file.read_bytes()
    assert data[:8] == b"glTF\x02\0\0\0" and len(data) == int.from_bytes(data[8:12], "little")
    doc = json.loads(data[20:20+int.from_bytes(data[12:16], "little")])
    assert len(doc["meshes"]) == 1 and sum("mesh" in node for node in doc["nodes"]) == 1
    assert len(doc["meshes"][0]["primitives"]) == len(doc["materials"]) > 1
    assert not any(doc.get(k) for k in ("images", "textures", "animations", "cameras", "skins"))
    assert all("uri" not in b for b in doc["buffers"])
    assert all({"NORMAL", "COLOR_0", "POSITION"} <= p["attributes"].keys() for p in doc["meshes"][0]["primitives"])
    for mat in doc["materials"]:
        glow = mat["name"] in ("Gill", "Firefly", "Lantern")
        assert glow == any(mat.get("emissiveFactor", []))
        assert glow or mat["name"] in ("Dry paint", "Stone", "Polished")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(file))
    bpy.context.view_layer.update()
    o, = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    v = [o.matrix_world @ p.co for p in o.data.vertices]
    lo, hi = [[func(p[i] for p in v) for i in range(3)] for func in (min, max)]
    assert abs(lo[2]) < 1e-5 and all(abs(lo[i]+hi[i]) < 1e-5 for i in range(2))
    assert all(t.area > 1e-14 for t in o.data.loop_triangles)
    triangles = [tuple(sorted(tuple(round(x, 6) for x in v[j]) for j in t.vertices))
                 for t in o.data.loop_triangles]
    assert len(set(triangles)) == len(triangles), slug + " 含重叠的三角面"
    assert all(abs(n.vector.length - 1) < .001 for n in o.data.corner_normals)
    assert not o.data.uv_layers
    return dict(file=file.name, bytes=len(data), sha256=hashlib.sha256(data).hexdigest(),
                triangles=len(o.data.loop_triangles), size_xyz_m=[round(b-a, 5) for a, b in zip(lo, hi)],
                materials=[m["name"] for m in doc["materials"]])


if __name__ == "__main__":
    if not bpy.app.background:
        raise RuntimeError("仅用于独立的后台进程")
    selected = [int(n) for n in sys.argv[sys.argv.index("--")+1:]]
    results = []
    issues = []
    for i in selected or range(1, len(pack.items)+1):
        slug = pack.code(i)
        count, errors = inspect_parts(slug)
        issues.extend(errors)
        results.append(dict(label=pack.items[i-1][1], parts=count, **inspect_glb(slug)))
    assert not issues, "分件相交或接触异常，详见上方清单"
    if not selected:
        (pack.src/"manifest.json").write_text(json.dumps(results, indent=2, ensure_ascii=False)+"\n")
