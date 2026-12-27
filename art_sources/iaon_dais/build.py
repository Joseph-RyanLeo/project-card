"""伊奥恩技能台：工厂后台 Blender 执行，1m=100桌面设计像素。

只有 Dais 一个静态网格。原点为圆盘中心、底面 Z=0，+Y 为画面上方。
沿用 table_relief 的显式倒角断面、线性 Enamel 顶点色与 BVH 顶点 AO，
导出普通 Y-up GLB；摄影棚对象仅用于源件和预览，不进入 GLB。
"""
from pathlib import Path
from math import sin, cos, pi, tau
import json
import random

import bpy
import bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree

assert bpy.app.background, "请使用 Blender --background --factory-startup"
SRC = Path(__file__).resolve().parent
DST = SRC.parents[1] / "assets/props/iaon_dais"
SRC.mkdir(parents=True, exist_ok=True)
DST.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
RNG = random.Random(24487)
V, F, C, M = [], [], [], []

IVORY = "d9c9a7"
LIT = "f2dfb7"
PALE = "e5d4b1"
STONE = "afa58f"
SHADOW = "737574"
BLUE = "1e3e76"
LAPIS = "285493"
INK = "11243c"
GOLD = "d8aa55"
GLINT = "f0d38b"
BRONZE = "866127"


def pigment(hex_color, gain=1):
    """sRGB 色板转线性，避免接入 table_relief shader 后重复变亮。"""
    if not isinstance(hex_color, str):
        return tuple(v * gain for v in hex_color)
    rgb = [v / 255 for v in bytes.fromhex(hex_color)]
    return tuple((v / 12.92 if v < .04045 else ((v + .055) / 1.055) ** 2.4) * gain for v in rgb)


def add(vertices, faces, color, material=0, vertex_colors=None):
    first = len(V)
    V.extend((x * .01, y * .01, z * .01) for x, y, z in vertices)
    F.extend(tuple(first + i for i in face) for face in faces)
    C.extend(vertex_colors if vertex_colors is not None else [pigment(color)] * len(vertices))
    M.extend([material] * len(faces))


def loft(loops, color, material=0, closed=False, row_colors=None):
    n = len(loops[0])
    verts = [p for row in loops for p in row]
    faces = []
    if not closed:
        faces += [tuple(range(n - 1, -1, -1)), tuple(range(len(verts) - n, len(verts)))]
    for j in range(len(loops) if closed else len(loops) - 1):
        a, b = j * n, ((j + 1) % len(loops)) * n
        faces.extend((a + i, a + (i + 1) % n, b + (i + 1) % n, b + i) for i in range(n))
    colors = None if row_colors is None else [pigment(c) for c in row_colors for _ in range(n)]
    add(verts, faces, color, material, colors)


def circle(x, y, radius, z, n=96, angle=0):
    return [(x + radius * cos(tau * i / n + angle), y + radius * sin(tau * i / n + angle), z) for i in range(n)]


def lathe(x, y, profile, color, material=0, n=96):
    loft([circle(x, y, r, z, n) for r, z in profile], color, material)


def band(x, y, profile, color, material=0, n=96):
    loft([circle(x, y, r, z, n) for r, z in profile], color, material, True)


def square(x, y, radius, z, clip=3):
    return [(x + a, y + b, z) for a, b in [
        (-radius + clip, -radius), (radius - clip, -radius),
        (radius, -radius + clip), (radius, radius - clip),
        (radius - clip, radius), (-radius + clip, radius),
        (-radius, radius - clip), (-radius, -radius + clip)]]


def plinth_box(x, y, profile, color):
    loft([square(x, y, r, z, min(3.5, r * .18)) for r, z in profile], color)


def line(points, radius, color, material=0, n=5):
    """沿三维折线扫掠封闭截面，用于实质嵌线与断裂边。"""
    path = [Vector(p) for p in points]
    rows = []
    for i, p in enumerate(path):
        t = (path[min(i + 1, len(path) - 1)] - path[max(0, i - 1)]).normalized()
        u = t.cross(Vector((0, 0, 1)) if abs(t.z) < .95 else Vector((0, 1, 0))).normalized()
        v = t.cross(u)
        size = radius[i] if isinstance(radius, (tuple, list)) else radius
        rows.append([p + (cos(tau * j / n) * u + sin(tau * j / n) * v) * size for j in range(n)])
    loft(rows, color, material)


def tile(outline, z, depth, color, material=0, bevel=.25):
    cx = sum(p[0] for p in outline) / len(outline)
    cy = sum(p[1] for p in outline) / len(outline)
    inset = []
    for x, y in outline:
        d = Vector((x - cx, y - cy))
        d -= d.normalized() * bevel
        inset.append((cx + d.x, cy + d.y))
    loft([[(x, y, z) for x, y in inset],
          [(x, y, z + bevel) for x, y in outline],
          [(x, y, z + depth - bevel) for x, y in outline],
          [(x, y, z + depth) for x, y in inset]], color, material)


def radial(x, y, theta, side, forward):
    return (x + forward * cos(theta) - side * sin(theta), y + forward * sin(theta) + side * cos(theta))


def arc_tile(inner, outer, angle, span, z, depth, color, material=0, samples=9):
    # 独立封闭的扇环石块，缝隙由真实几何留出。
    outline = [(r * cos(a), r * sin(a))
               for r, angles in [(outer, [angle - span / 2 + span * i / samples for i in range(samples + 1)]),
                                 (inner, [angle + span / 2 - span * i / samples for i in range(samples + 1)])]
               for a in angles]
    tile(outline, z, depth, color, material, .14)


def skill_disc():
    # 盘沿略抬起，中间直径73cm的暗蓝圆面可完整承载技能/文字。
    lathe(0, 0, [(48.5, 0), (51.2, .8), (52, 1.6), (52, 3.2), (51.1, 4.2)], BLUE)
    band(0, 0, [(50.9, 1.15), (52.05, 1.55), (52.05, 2.15), (50.9, 2.5)], GOLD, 1)
    band(0, 0, [(48.5, 3.8), (51.1, 3.8), (51.5, 4.2), (51.1, 5.2), (48.5, 5.2)], IVORY)
    band(0, 0, [(49.8, 5.1), (50.3, 5.1), (50.4, 5.55), (49.8, 5.55)], GOLD, 1)
    # 外圈12块蓝釉石及窄金分隔，俯视时保持安静的节奏。
    for k in range(12):
        a = tau * (k + .5) / 12
        arc_tile(42.2, 48.9, a, tau / 12 - .028, 4.6, 1.9, [LAPIS, BLUE, "234882"][k % 3], 2)
        # 每块的短菱形嵌金，远看形成完整环形而不挤进技能圆面。
        points = [radial(0, 0, a, s, f) for s, f in [(0, 47.65), (.8, 45.6), (0, 44.25), (-.8, 45.6)]]
        tile(points, 6.48, .38, GOLD, 1, .1)
    band(0, 0, [(40.35, 4.8), (42.35, 4.8), (42.35, 6.8), (41.9, 7.3), (40.35, 7.3)], GOLD, 1)
    band(0, 0, [(38.2, 5.4), (40.5, 5.4), (40.5, 7.2), (39.9, 7.75), (38.2, 7.75)], IVORY)
    band(0, 0, [(37.5, 6.0), (38.6, 6.0), (38.6, 7.65), (38.15, 8.0), (37.5, 8.0)], BRONZE, 1)
    lathe(0, 0, [(36.8, 5.7), (37.7, 6.1), (37.7, 7.2), (37.35, 7.5)], INK)
    # 深色中心只作同心的浅浮雕切边，不放额外符号。
    band(0, 0, [(34.8, 7.35), (35.15, 7.35), (35.15, 7.55), (34.8, 7.55)], "243b50")
    for k in range(4):
        a = k * pi / 2
        outline = [radial(0, 0, a, s, f) for s, f in [(-2.3, 49.0), (-1.8, 42.0), (0, 40.7), (1.8, 42.0), (2.3, 49.0)]]
        tile(outline, 6.0, 2.1, IVORY, 0, .3)
        jewel = [radial(0, 0, a, s, f) for s, f in [(-.8, 47.2), (0, 43.1), (.8, 47.2), (0, 48.5)]]
        tile(jewel, 8.0, .45, GOLD, 1, .1)


def pedestal(x, y, empty):
    # 八角切角方阶 → 紧凑圆形托盘 → 古典柱脚；两种柱位共享真实建造语汇。
    plinth_box(x, y, [(22.1, 0), (24, 1.0), (24, 2.4), (22.8, 3.4)], BLUE)
    plinth_box(x, y, [(22.7, 2.6), (23.3, 3.0), (23.3, 3.5), (22.6, 3.9)], GOLD)
    plinth_box(x, y, [(22.2, 3.7), (22.7, 4.2), (22.7, 6.2), (21.4, 7.1)], IVORY)
    lathe(x, y, [(19.0, 6.7), (20.25, 7.4), (20.25, 8.2), (19.3, 8.9), (18.1, 9.1)], PALE, n=64)
    band(x, y, [(17.8, 8.8), (18.8, 8.8), (19.15, 9.2), (18.8, 9.7), (17.8, 9.7)], GOLD, 1, 64)
    lathe(x, y, [(17.6, 9.3), (18, 10.1), (18, 11.3), (17.3, 11.8 if empty else 12)], PALE, n=64)
    if empty:
        # 哨位落点完全平坦，外沿金细圈与深蓝环保留边界；中心无凸起。
        lathe(x, y, [(15.8, 11.65), (16.7, 11.8), (16.7, 12)], "c6bea7", n=64)
        band(x, y, [(15.1, 11.9), (15.5, 11.9), (15.5, 12.03), (15.1, 12.03)], BRONZE, 1, 64)
        for k in range(8):
            a = tau * k / 8
            u, v = radial(x, y, a, 0, 17.7)
            lathe(u, v, [(.38, 11.6), (.48, 11.9), (.32, 12.12)], GOLD, 1, 8)
    else:
        lathe(x, y, [(15.8, 11.4), (16.7, 12.1), (16.8, 13.0), (15.9, 14.1), (14.9, 14.8)], LIT, n=64)
        band(x, y, [(14.7, 13.2), (15.7, 13.2), (15.9, 13.6), (15.55, 14.1), (14.7, 14.1)], GOLD, 1, 64)
    # 阶台各侧的蓝金短槽，真正有边厚，避免平面贴花的廉价感。
    for k in range(4):
        a = k * pi / 2
        u, v = radial(x, y, a, 0, 22.75)
        tangent = Vector((-sin(a), cos(a), 0))
        center = Vector((u, v, 5.3))
        line([center - tangent * 7.4, center + tangent * 7.4], .24, "8b865f", 1, 4)


def broken_column(x, y, height, rotation):
    n = 96
    top = []
    # 每根柱断在不同倾面，额外不规则齿口可从正上方读到。
    for i in range(n):
        a = tau * i / n + rotation
        jag = .36 * sin(i * 2.42) + .28 * sin(i * 1.17)
        z = height + 3.1 * cos(a + .55) + 1.8 * sin(3 * a + 1.0) + jag
        # 缺口是一段明显降低的口沿，而不是均匀齿轮。
        mouth = max(0, cos(a - rotation + .9)) ** 12
        z -= 6.8 * mouth
        top.append(z)
    loops, shades = [], []
    for r, z in [(14.3, 13.6), (14.8, 15.2), (14.4, 17.0), (13.9, height * .67)]:
        loops.append([(x + (r - 1.28 * (.5 + .5 * cos(12 * (tau * i / n)))) * cos(tau * i / n + rotation),
                       y + (r - 1.28 * (.5 + .5 * cos(12 * (tau * i / n)))) * sin(tau * i / n + rotation), z) for i in range(n)])
        shades.append(PALE if z < 17 else IVORY)
    outer = []
    for i, z in enumerate(top):
        a = tau * i / n + rotation
        r = 13.65 - 1.28 * (.5 + .5 * cos(12 * tau * i / n))
        outer.append((x + r * cos(a), y + r * sin(a), z))
    loops.append(outer)
    shades.append(IVORY)
    # 最上段压入一个不规则浅盆，使断面是完整厚石而非薄管。
    cut_rim, inner, core = [], [], []
    for i, z in enumerate(top):
        a = tau * i / n + rotation
        r = 12.4 - 1.15 * (.5 + .5 * cos(12 * tau * i / n))
        cut_rim.append((x + r * cos(a), y + r * sin(a), z - .8))
        inner.append((x + 7.7 * cos(a), y + 7.7 * sin(a), height - 3.6 + .8 * sin(a * 3 + .4)))
        core.append((x + .95 * cos(a), y + .95 * sin(a), height - 3.25 + .1 * cos(a)))
    loops += [cut_rim, inner, core]
    shades += [LIT, "c5b69b", "a19d8b"]
    loft(loops, IVORY, row_colors=shades)
    # 断面的裂缝由逐渐收尖的嵌暗线组成，延伸到侧面，不形成黑色整圈。
    for j, a in enumerate([rotation - .85, rotation + 1.6, rotation + 3.7]):
        idx = int(((a - rotation) % tau) / tau * n) % n
        zz = top[idx]
        p = [(x + 2 * cos(a), y + 2 * sin(a), height - 3.16),
             (x + 6.2 * cos(a + .08), y + 6.2 * sin(a + .08), height - 2.65),
             (x + 10.8 * cos(a - .04), y + 10.8 * sin(a - .04), zz - .5),
             (x + 13.05 * cos(a), y + 13.05 * sin(a), zz - .2),
             (x + 13.45 * cos(a), y + 13.45 * sin(a), zz - 5.6)]
        line(p, [.12, .22, .30, .38, .03], "5b605e", 0, 4)
    # 顶部两片新鲜石屑强化断裂的体积与方向，保持在柱身轮廓内。
    for a, dist, size in [(rotation + .2, 7.6, 2.2), (rotation + 3.0, 9.0, 1.7)]:
        cx, cy = x + cos(a) * dist, y + sin(a) * dist
        outline = [(cx - size, cy - size * .4), (cx + size * .4, cy - size * .8),
                   (cx + size, cy + size * .6)]
        tile(outline, height - 3.0, .8, "e9d9b6", 0, .18)


skill_disc()
for x, y, empty, height, rotation in [(-57, 48, False, 35, .13),
                                     (57, 48, True, 0, 0),
                                     (-57, -48, True, 0, 0),
                                     (57, -48, False, 28, .86)]:
    pedestal(x, y, empty)
    if not empty:
        broken_column(x, y, height, rotation)

# 真实几何、法线与拓扑检查。组件闭合但彼此可接触，保持单网格便于 section_mesh。
mesh = bpy.data.meshes.new("Dais")
mesh.from_pydata(V, [], F)
mesh.update()
bm = bmesh.new()
bm.from_mesh(mesh)
bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
bmesh.ops.triangulate(bm, faces=list(bm.faces))
assert not any(not e.is_manifold for e in bm.edges), "存在开放边"
assert min(f.calc_area() for f in bm.faces) > 1e-12, "存在退化面"
bm.to_mesh(mesh)
bm.free()
mesh.update()
ob = bpy.data.objects.new("Dais", mesh)
bpy.context.collection.objects.link(ob)

# 材质提供 Blender 与通用 GLB 预览；Godot 可整网格替换为现有顶点色 shader。
for name, metal, roughness in [("IvoryStone", 0, .76), ("Gilding", .52, .35), ("Lapis", .08, .48)]:
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.diffuse_color = (1, 1, 1, 1)
    bs = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bs.inputs["Base Color"].default_value = (1, 1, 1, 1)
    bs.inputs["Metallic"].default_value = metal
    bs.inputs["Roughness"].default_value = roughness
    vc = mat.node_tree.nodes.new("ShaderNodeVertexColor")
    vc.layer_name = "Enamel"
    mat.node_tree.links.new(vc.outputs[0], bs.inputs["Base Color"])
    mesh.materials.append(mat)

# 三角化会改变面次序，通过原始顶点首点所属组件恢复材质。
material_by_vertex = {}
for face, material in zip(F, M):
    for i in face:
        material_by_vertex[i] = material
for face in mesh.polygons:
    face.material_index = material_by_vertex[face.vertices[0]]
    face.use_smooth = False

# 继承 table_relief 的 BVH 遮挡烘入 Enamel；局部接触阴影保留体积，金属不发光。
bvh = BVHTree.FromPolygons([v.co for v in mesh.vertices], [p.vertices[:] for p in mesh.polygons], all_triangles=True)
samples = [Vector((cos(j * 2.4) * .8, sin(j * 2.4) * .8, .16 + j * .13)).normalized() for j in range(14)]
attr = mesh.color_attributes.new(name="Enamel", type="FLOAT_COLOR", domain="POINT")
mesh.color_attributes.active_color = attr
mesh.color_attributes.render_color_index = 0
for v in mesh.vertices:
    at = v.co + v.normal * .0017
    hits = sum(bvh.ray_cast(at, d, .27)[0] is not None for d in samples)
    ao = max(.40, 1.045 - hits * .055)
    attr.data[v.index].color = tuple(c * ao for c in C[v.index]) + (1,)

bpy.context.view_layer.objects.active = ob
ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(DST / "iaon_dais.glb"), export_format="GLB", use_selection=True,
                         export_yup=True, export_vertex_color="ACTIVE", export_materials="EXPORT")

scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.samples = 48
scene.cycles.use_denoising = True
world = bpy.data.worlds.new("Studio World")
world.use_nodes = True
world.node_tree.nodes.get("Background").inputs["Color"].default_value = (.23, .27, .34, 1)
world.node_tree.nodes.get("Background").inputs["Strength"].default_value = .55
scene.world = world
scene.view_settings.view_transform = "Standard"
scene.view_settings.look = "Medium High Contrast" if "Medium High Contrast" in [i.name for i in scene.view_settings.bl_rna.properties["look"].enum_items] else "None"
scene.render.image_settings.file_format = "PNG"
scene.render.film_transparent = True
scene.render.resolution_x = 1100
scene.render.resolution_y = 1000
scene.render.resolution_percentage = 100
scene.render.image_settings.color_mode = "RGBA"


def aim(object_, target):
    object_.rotation_euler = (Vector(target) - object_.location).to_track_quat("-Z", "Y").to_euler()


def area(name, location, energy, color, size):
    data = bpy.data.lights.new(name, "AREA")
    data.energy, data.color, data.shape, data.size = energy, color, "DISK", size
    light = bpy.data.objects.new(name, data)
    scene.collection.objects.link(light)
    light.location = location
    aim(light, (0, 0, .06))


area("Studio Key", (-2, -2.8, 4.0), 115, (1, .89, .74), 3)
area("Studio Fill", (2.4, -.2, 3), 65, (.56, .7, 1), 3)
area("Studio Rim", (0, 2.2, 3.8), 75, (1, .89, .66), 2)
camera_data = bpy.data.cameras.new("Preview Camera")
camera = bpy.data.objects.new("Preview Camera", camera_data)
scene.collection.objects.link(camera)
camera.location = (0, -1.5, 4.5)
aim(camera, (0, 0, .045))
camera_data.type = "ORTHO"
camera_data.ortho_scale = 1.88
scene.camera = camera
scene.render.filepath = str(SRC / "preview.png")
bpy.ops.render.render(write_still=True)
camera.location = (0, 0, 5)
aim(camera, (0, 0, 0))
scene.render.filepath = str(SRC / "top.png")
bpy.ops.render.render(write_still=True)
camera.location = (0, -1.5, 4.5)
aim(camera, (0, 0, .045))
scene.render.filepath = str(SRC / "preview.png")
bpy.ops.wm.save_as_mainfile(filepath=str(SRC / "iaon_dais.blend"), compress=True)

mins = [min(v.co[i] for v in mesh.vertices) for i in range(3)]
maxs = [max(v.co[i] for v in mesh.vertices) for i in range(3)]
report = {"mesh": "Dais", "vertices": len(mesh.vertices), "triangles": len(mesh.polygons),
          "bounds_blender_m": {"min": mins, "max": maxs}, "skill_surface_m": .075,
          "empty_pedestal_surface_m": .12, "pillar_centers_m": [[-.57, .48], [.57, .48], [-.57, -.48], [.57, -.48]],
          "color_attribute": "Enamel / FLOAT_COLOR / POINT / linear", "textures": 0,
          "source": "本项目程序化原创；沿用 table_relief 几何/AO/颜色输出规范。"}
(SRC / "manifest.json").write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n")
print(json.dumps(report, ensure_ascii=False), flush=True)
