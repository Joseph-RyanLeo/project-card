"""在 Blender 后台工厂进程生成黄铜疲劳计。尺寸沿用中线原稿，每米 100 逻辑像素。"""
from math import cos, sin, tau
from pathlib import Path

import bmesh
import bpy


if not bpy.app.background:
    raise RuntimeError("请在独立后台进程运行")
bpy.ops.wm.read_factory_settings(use_empty=True)
source = Path(__file__).resolve().parent
target = source.parents[1] / "assets/ui/fatigue_gauge"
target.mkdir(parents=True, exist_ok=True)
scene = bpy.context.scene
scene.unit_settings.system = "METRIC"
frame = bpy.data.collections.new("Mount")
vials = bpy.data.collections.new("Ampoules")
scene.collection.children.link(frame)
scene.collection.children.link(vials)


def paint(name, hex_color, roughness, metallic=0.0, alpha=1.0):
    mat = bpy.data.materials.new(name)
    if not mat.node_tree:
        mat.use_nodes = True
    node = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    rgb = tuple(((v / 255 + .055) / 1.055) ** 2.4 for v in bytes.fromhex(hex_color))
    node.inputs["Base Color"].default_value = (*rgb, 1)
    node.inputs["Metallic"].default_value = metallic
    node.inputs["Roughness"].default_value = roughness
    node.inputs["Alpha"].default_value = alpha
    mat.diffuse_color = (*rgb, alpha)
    if alpha < 1:
        mat.surface_render_method = "BLENDED"
    return mat


iron = paint("Blackened iron", "291a24", .77, .12)
bronze = paint("Burnished bronze", "934526", .51, .38)
gold = paint("Honey brass", "f2aa45", .41, .48)
edge = paint("Polished chamfer", "ffd87c", .33, .45)
ink = paint("Midnight enamel", "244052", .35, .16)
well = paint("Tube bed", "111320", .84)
glass = paint("Blown glass", "a1daf5", .13, alpha=.19)
sap = paint("Verdigris elixir", "1af3ad", .25)


def part(name, points, faces, mat, bevel=0, group=frame):
    data = bpy.data.meshes.new(name)
    data.from_pydata([((x - 448.5) / 100, (8 - y) / 100, z / 100)
                      for x, y, z in points], [], faces)
    obj = bpy.data.objects.new(name, data)
    group.objects.link(obj)
    data.materials.append(mat)
    bm = bmesh.new()
    bm.from_mesh(data)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    if bevel:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel / 100, segments=2,
                        affect="EDGES", clamp_overlap=True)
        for face in bm.faces:
            face.smooth = True
        obj.modifiers.new("Polished edges", "WEIGHTED_NORMAL")
    # 沿长滚边切出几处不等宽的受光区，软化黄铜由亮转暗的分界。
    if name in ("Lip", "Fillet"):
        for px in (52, 76, 121, 174, 183, 228, 304, 316, 389, 417, 481, 538, 612,
                   627, 688, 753, 799, 821, 848):
            bmesh.ops.bisect_plane(bm, geom=list(bm.verts) + list(bm.edges) + list(bm.faces),
                                   plane_co=((px - 448.5) / 100, 0, 0), plane_no=(1, 0, 0))
    assert all(e.is_manifold and e.is_contiguous for e in bm.edges), name
    assert all(f.calc_area() > 1e-12 for f in bm.faces) and bm.calc_volume(signed=True) > 0, name
    bm.to_mesh(data)
    bm.free()
    data.update()
    if group == frame:
        # 顶点色只调明度与接缝处的暖色遮蔽，材质底色保留在各自的金属和珐琅上。
        shade = data.color_attributes.new(name="Glaze", type="FLOAT_COLOR", domain="POINT")
        for v in data.vertices:
            x, y, z = v.co * 100
            value = 1.0
            if name in ("Lip", "Fillet"):
                value = .77 + .21 * sin(x * .067 + y * .04)
                value *= .64 if y < 0 else 1
                if abs(x) < 35 or abs(x) > 409:
                    value *= .43
            elif name in ("Enamel", "Stop enamel", "Wing", "Hex bolt"):
                value = min(1, .69 + y * .067)
            shade.data[v.index].color = (value ** .76, value, value ** 1.19, 1)
    return obj


def prism(name, poly, base, top, mat, bevel=0):
    n = len(poly)
    faces = [tuple(range(n)), tuple(range(n, 2 * n))]
    faces += [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    return part(name, [(x, y, z) for z in (base, top) for x, y in poly], faces, mat, bevel)


def block(name, x, end, y, height, base, top, mat, bevel, cut=0):
    d = y + height
    corners = [(x, y), (end, y), (end, d), (x, d)]
    if cut:
        corners = [(x + cut, y), (end - cut, y), (end, y + cut), (end, d - cut),
                   (end - cut, d), (x + cut, d), (x, d - cut), (x, y + cut)]
    return prism(name, corners, base, top, mat, bevel)


def barrel(name, section, mat, height=7, hollow=False, group=frame):
    # 截面绕铰链的 X 轴旋转。玻璃筒内壁反向闭合，液柱另有两端封面。
    n = 24 if group == vials else 16
    points = [(x, 8 + r * sin(tau * i / n), height + r * cos(tau * i / n))
              for x, r in section for i in range(n)]
    faces = []
    for j in range(len(section) if hollow else len(section) - 1):
        a, b = j * n, (j + 1) * n % len(points)
        for i in range(n):
            k = (i + 1) % n
            faces.append((a + i, a + k, b + k, b + i))
    if not hollow:
        faces.extend([tuple(range(n)), tuple(range(len(points) - n, len(points)))])
    obj = part(name, points, faces, mat, group=group)
    for p in obj.data.polygons:
        p.use_smooth = abs(p.normal.x) < .99
    return obj


# 底托和上下两道滚边。刻度只落在金属上，不截断六像素的液面。
block("Rail", 32, 866, 0, 16, 0, 2.3, iron, .65, 1)
block("Channel", 35, 863, 3, 10, 2.2, 2.9, well, .3)
for upper in (True, False):
    block("Bead", 34, 864, 1 if upper else 11.45, 3.55, 2, 6.3, bronze, .62)
    block("Lip", 35, 863, 1.5 if upper else 12, 2.5, 5.9, 7.7, gold, .65)
    block("Fillet", 35.5, 862.5, 1.7 if upper else 12, .67, 7.1, 7.9, edge, .25)
    for i in range(1, 12):
        for x in (420 - 383 * i / 12, 478 + 383 * i / 12):
            if i % 3:
                block("Etch", x - .55, x + .55, 2.38 if upper else 12.1, 1.48, 7, 8, bronze, 0)
            else:
                y = 2.7 if upper else 13.3
                prism("Quarter socket", [(x - 4, y), (x, y - 1.75), (x + 4, y), (x, y + 1.75)],
                      6.9, 8.25, iron, .16)
                prism("Quarter inlay", [(x - 2.4, y), (x, y - 1.12), (x + 2.4, y), (x, y + 1.12)],
                      8, 8.65, edge, .16)

# 中心留出整块素色珐琅，放置原生返回图标。两翼和外侧的黄铜套筒各自可编辑。
block("Hinge", 420, 478, 0, 16, .2, 9, iron, .52, 1.2)
block("Plaque", 426, 472, .95, 14.1, 8, 13.7, gold, 1.1, 2.1)
block("Rebate", 428, 470, 2.25, 11.5, 13, 14.6, bronze, .55, 2.1)
block("Enamel", 429, 469, 2.85, 10.3, 14, 15, ink, .44, 2)
for right in (False, True):
    def side(x):
        return 898 - x if right else x

    def sleeve(name, profile, mat, axis=7):
        return barrel(name, [(side(x), r) for x, r in profile], mat, axis)

    sleeve("Brass ferrule", [(420, 5.8), (421, 7.3), (424.5, 7.3), (425.4, 6.4)], gold, 7.4)
    sleeve("Bezel", [(420.9, 7.22), (421.25, 7.55), (422.2, 7.55), (422.5, 7.2)], edge, 7.6)
    for x, w in ((430, 3.2), (435, 2)):
        wing = [(x, 3.65), (x + w, 3.65), (x + w + 3.5, 8),
                (x + w, 12.35), (x, 12.35), (x + 3.35, 8)]
        prism("Wing", [(side(a), b) for a, b in wing], 14.7, 16.3, gold if x == 430 else edge, .35)

    sleeve("Braided joint", [(19, 4.6), (27, 5.6), (33, 5.6)], bronze)
    sleeve("Collar", [(31.9, 6), (32.5, 7), (35.9, 7), (37, 5.7)], gold)
    sleeve("Lock ring", [(28, 5.5), (28.25, 6.2), (29.8, 6.2), (30.25, 5.5)], edge)
    left = side(27) if right else 0
    end = 897 if right else 27
    block("Stop", left, end, 0, 16, .05, 8.75, iron, .65, 1.6)
    block("Stop trim", left + 1.3, end - 1.3, 1.25, 13.5, 8, 12.2, gold, 1, 2)
    block("Stop enamel", left + 3.1, end - 3.1, 3.1, 9.8, 12, 12.95, ink, .45, 1.9)
    for x in (5, 20):
        block("Clasp", side(x), side(x + 2), 2.6, 10.8, 11.8, 13.95, edge, .45)
    for r, z, mat in [(4.65, 13.75, bronze), (3.52, 14.75, gold)]:
        pin = [(side(13.5 + r * cos(tau * i / 6)), 8 + r * sin(tau * i / 6)) for i in range(6)]
        prism("Hex bolt", pin, z - 1.2, z, mat, .48)
    prism("Bolt slot", [(side(x), y) for x, y in [(11, 9), (15.4, 6), (16, 7), (11.6, 10)]],
          14.6, 14.84, bronze)

    start, end = (478, 861) if right else (37, 420)
    barrel("Glass", [(start, 4), (end, 4), (end, 3.25), (start, 3.25)],
           glass, 7.25, hollow=True, group=vials)
    barrel("Liquid", [(start, 3), (end, 3)], sap, 7.25, group=vials)


# .blend 保留分件和倒角法线。GLB 按材质合批，仅导出实体，不带摄影棚。
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(source / "gauge.blend"), compress=True)


def batch(name, objects):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.join()
    bpy.context.object.name = name


batch("Mount", list(frame.objects))
for name in ("Glass", "Liquid"):
    batch(name, [o for o in vials.objects if o.name.startswith(name)])
bpy.ops.export_scene.gltf(filepath=str(target / "gauge.glb"), export_format="GLB", export_vertex_color="ACTIVE",
                          export_yup=True, export_apply=True, export_animations=False)
