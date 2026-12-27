"""独立后台生成战后宝箱。组件以厘米制作，合并后以米导出，+Z 朝上、-Y 朝玩家。"""
from math import cos, pi, sin, tau
from pathlib import Path
import sys

import bpy
from mathutils import Matrix, Vector

SRC = Path(__file__).resolve().parent
OUT = SRC.parents[1] / "assets/props/battle_reward_chest"
sys.path.insert(0, str(SRC.parent))
from indicators.resource import build as props
from build import box, disk, prism, rings, rx, ry, rz, turn

sys.path.insert(0, str(SRC))
from contents import JUNK, TIERS, junk, treasure

GOLD = "ffca56"
LIGHT = "ffe792"
IRON = "615d62"
SILVER = "c4c2ca"
BRASS = "ffbf38"
DARK = "302030"
INK = "130c18"
TRIM = {"easy": IRON, "hard": SILVER, "boss": BRASS}
LINING = {"easy": "5a2821", "hard": "2c355d", "boss": "4d2357"}
FRONT = rx(pi / 2)
SIDE = ry(pi / 2)
HINGE = (0, 43, 68)  # 后铰链圆柱轴心
CATCH = (0, -48, 79)  # 活动搭扣的销轴


def rim(name, w, d, z, h, thickness, color, style="gold", bevel=.7):
    # 一圈倒角矩形截面。内缘不封面，箱和盖可以放入实物。
    def loop(x, y, height):
        return [(a, b, height) for a, b in [
            (-x+4, -y), (x-4, -y), (x, -y+4), (x, y-4),
            (x-4, y), (-x+4, y), (-x, y-4), (-x, -y+4)]]
    rings(name, [loop(w-i, d-i, level) for i, level in
          [(0, z), (0, z+h), (thickness, z+h), (thickness, z)]],
          color, bevel, style, closed=True)


def vault(name, x, width, inner, outer, color, style="gold", start=0, end=pi, steps=20, bevel=.55):
    # 拱顶沿 X 轴延展。侧封板由独立棱柱构成，保留下方的凹面。
    # 只倒外沿，拱面上的剖分线不另刷亮边。
    side = width*.5
    b = min(bevel, (outer-inner)*.4, side*.4)
    section = [(-side+b, inner), (side-b, inner), (side, inner+b), (side, outer-b),
               (side-b, outer), (-side+b, outer), (-side, outer-b), (-side, inner+b)]
    loops = []
    for i in range(steps+1):
        a = start + (end-start)*i/steps
        loops.append([(x+u, -r*cos(a), 76+r*sin(a)) for u, r in section])
    rings(name, loops, color, style=style)



def rivet(p, rot, color, radius=5, *, round_head=False):
    if round_head:
        turn("Iron stud", p, [(-1, radius), (.45, radius), (2.9, radius*.63), (3.5, radius*.24)],
             color, 9, rot, style="metal")
    else:
        turn("Pyramid", p, [(-1, radius), (1, radius), (4.4, .55)], color, 4, rot,
             style="gold" if color == BRASS else "metal")


def grain(p, rot, width, color):
    # 沿板长削出断续的深浅木理，细到尖端，不覆盖轮廓。
    prism("Grain", p, [(0, 0), (.31*width, -.74), (.55*width, -.06),
                      (width, .5), (.46*width, .86)], .56, color, .05, rot)


def hinge(tier, x, moving):
    metal = TRIM[tier]
    if moving:
        disk((x, 43, 68), 5.1, 11.6, metal, 12, .7, SIDE, "Knuckle")
        box("Leaf", (x, 42, 77), (12, 5, 15), metal, 1.1, style="metal")
    else:
        for u in (-9, 9):
            disk((x+u, 43, 68), 5.2, 6, metal, 12, .6, SIDE, "Hinge socket")
        disk((x, 43, 68), 2.6, 26, "9a6846", 10, .4, SIDE, "Axle")


def lock_plate(tier):
    # 方铁锁、截角银盾和双层金盾。深色锁眼及内层深色包边朝向玩家。
    outline = {
        "easy": [(-15, 16), (15, 16), (15, -16), (-15, -16)],
        "hard": [(-18, 14), (-14, 18), (14, 18), (18, 14), (18, -7), (0, -22), (-18, -7)],
        "boss": [(-21, 16), (21, 16), (21, -7), (0, -27), (-21, -7)]
    }[tier]
    metal = TRIM[tier]
    style = "gold" if tier == "boss" else "metal"
    prism("Lock socket", (0, -46, 44), [(x*1.1, y*1.03) for x, y in outline],
          9, {"easy": "49383a", "hard": "928788", "boss": "ae5d18"}[tier], 1.6, FRONT, style)
    prism("Shield", (0, -52, 44), outline, 8, metal, 1.9, FRONT, style)
    if tier == "boss":
        prism("Golden escutcheon", (0, -56, 44), [(x*.79, y*.82) for x, y in outline],
              4, "f2a92b", 1.2, FRONT, "gold")
    y = -58 if tier == "boss" else -56
    for offset, scale, c in [(.33, 1.19, "be791c" if tier == "boss" else "443942"), (1, 1, INK)]:
        disk((0, y-offset, 46.5), 6*scale, 1.35, c, 16, .27, FRONT, "Bore", "matte")
        prism("Slot", (0, y-offset-.12, 39),
              [(x*scale, z*scale) for x, z in [(-2.6, 5), (2.6, 5), (4.3, -6), (-4.3, -6)]],
              1.48, c, .2, FRONT, "matte")


def timber():
    rim("Lower stave", 68, 42, 1.8, 14, 8, "b56a3e", "wood", 1.4)
    rim("Oak rail", 71, 46, 52.8, 14.5, 11, "be7443", "wood", 1.5)
    for s in (-1, 1):
        for t in (-1, 1):
            box("Oak post", (s*56, t*37, 27), (21, 18, 54), "b26a41", 1.7, style="wood")
            for z in (13, 39):
                rivet((s*56, t*46, z), rx(-t*pi/2), IRON, 4.7, round_head=True)
        rivet((s*43, -46, 60), FRONT, IRON, 4.6, round_head=True)
        rivet((s*71, -34, 60), ry(s*pi/2), IRON, 4.3, round_head=True)
    for x, z, w in [(-42, 22, 44), (7, 24, 32), (-34, 42, 30), (9, 47, 33)]:
        grain((x, -42, z), FRONT, w, "7b3b25")
        grain((x+1, -42, z-1.3), FRONT, w*.8, "e49152")


def corner_armor(tier):
    boss = tier == "boss"
    metal = TRIM[tier]
    style = "gold" if boss else "metal"
    rim("Lower frame", 68, 44, 4, 13.5, 10, metal, style, 1.4)
    rim("Lip", 71, 45, 53, 14, 11, metal, style, 1.5)
    for s in (-1, 1):
        for t in (-1, 1):
            x = s*58
            box("Stile", (x, t*36.5, 34), (15, 16, 49), metal, 1.65, style=style)
            for z in (10, 59.5):
                box("Sabatons" if boss else "Quoin", (x, t*36, z),
                    (24 if boss else 21, 25, 21 if z > 20 else 20), metal, 1.8,
                    style=style, taper=.84 if boss and z < 20 else 1)
                rivet((x, t*48.6, z), rx(-t*pi/2), metal, 6.4 if boss else 5.6)
                rivet((s*(70 if boss else 68.5), t*36, z), ry(s*pi/2), metal, 4.4)


def case(tier):
    with props.part("Case"):
        box("Bottom", (0, 0, 10), (134, 79, 9), "4e2230", 2, style="wood")
        box("Velvet", (0, 0, 15), (120, 66, 4), LINING[tier], 1.2)
        rim("Inner wall", 65, 40, 10, 55, 6, LINING[tier], "wood")
        paint = {"easy": ("9a522c", "b96b39"), "hard": ("314e90", "4061a4"),
                 "boss": ("37225f", "45306d")}[tier]
        for i, color in enumerate(paint):
            rim("Panel", 67, 42, 15.7+i*19, 18.9, 4, color, "wood", 1.5)
        rim("Seat", 65, 40, 64, 3.9, 6, LINING[tier], "wood")
        rim("Piping", 61, 34, 60, 6.4, 2.8, TRIM[tier], "metal")
        if tier == "easy":
            timber()
        else:
            corner_armor(tier)
        for x in (-47, 47):
            hinge(tier, x, False)
        lock_plate(tier)


def staves(tier):
    # 分块木板围成弧顶，蓝钢箱用宽箍包边，Boss 用独立尖拱。
    colors = {
        "easy": ["9c502b", "c47842", "b96736", "c77941", "ad6434", "c7834f", "a45830"],
        "hard": ["4c5574", "737589", "5f6883", "696e86", "485572"],
        "boss": ["473975", "4b3c7b", "3f3268"],
    }[tier]
    w = 132 if tier == "easy" else 127
    step = pi/len(colors)
    for i, color in enumerate(colors):
        vault("Stave", 0, w, 38, 42, color, "wood", i*step+.013, (i+1)*step-.013, 6, .84)
        if tier != "easy":
            continue
        for j, x in enumerate((-37, -10, 14)):
            a = (i+.29+((i*3+j)%5)*.1)*step
            grain((x, -42*cos(a), 76+42*sin(a)), rx(pi/2-a), 22+j*3,
                  "813c24" if j == i%3 else "eea357")
    for s in (-1, 1):
        outline = [(-40*sin(pi*i/18), -40*cos(pi*i/18)) for i in range(19)]
        prism("Cheek", (62*s, 0, 76), outline, 9, {"easy": "c26d39", "hard": "364779",
              "boss": "3f2c67"}[tier], 1.35, SIDE)
        if tier == "easy":
            vault("End grain", 64*s, 6, 31.5, 42, "9c5b31", "wood", bevel=.84)
            for z in (87, 101):
                box("Cheek seam", (66.5*s, 0, z), (.8, 54 if z < 90 else 38, 1.3), "542d24", .2)
        else:
            vault("Lining trim", 57*s, 3, 33, 36, TRIM[tier], "metal")


def iron_lid():
    for x in (-43, 43):
        vault("Wrought band", x, 17, 41, 46.8, IRON, "metal", bevel=1.25)
        for i in range(7):
            a = .24 + i*(pi-.48)/6
            rivet((x, -46.8*cos(a), 76+46.8*sin(a)), rx(pi/2-a), "504e54", 4.2, round_head=True)


def silver_lid():
    for x in (-57, 0, 57):
        vault("Steel arch", x, 19 if x else 16, 39.8, 48, SILVER, "metal", bevel=1.7)
    # 正面带斜度的方托、暗色镶口和四面切割的蓝钻。
    a = .52
    rot = rx(pi/2-a)
    p = Vector((0, -48*cos(a), 76+48*sin(a)))
    for offset, r, d, color in [(0, 22.8, 7, SILVER), (3.7, 16.2, 2.4, "37364e")]:
        disk(p+rot@Vector((0, 0, offset)), r, d, color, 4, 1.1, rot, "Bezel")
    turn("Sapphire", p, [(4, 13.5), (6, 13), (12, 2.2)], "256afa", 4, rot, style="gem")


def star(p, radius, rot):
    # 四条由尖端汇聚到中央的立体金棱，保留中央折面。
    outline = [(cos(i*pi/4)*r, sin(i*pi/4)*r) for i in range(8)
               for r in [radius if i%2 == 0 else radius*.46]]
    rings("Star", [[Vector(p)+rot@Vector((x*k, y*k, z)) for x, y in outline]
          for k, z in [(1, -1), (1, 1), (.055, radius*.4)]], "ffda55", style="gold")


def royal_lid():
    # 前后各一片尖拱，沿箱盖的纵向拱面连接成高脊，内侧仍留空。
    loft = []
    for i in range(19):
        a = i*pi/18
        y = -42.7*cos(a)
        z = 76+41.5*sin(a)
        rise = 47-34*sin(a)
        loft.append([(x, y, z+h*rise) for x, h in
                    [(-48, 0), (-35, .53), (0, 1), (35, .53), (48, 0)]] +
                    [(48, y, z-2.2), (-48, y, z-2.2)])
    rings("Cathedral roof", loft, "54417f", .51, "wood")
    border = [(-50, 0), (-37, 28), (0, 52), (37, 28), (50, 0),
              (43, 0), (32, 22), (0, 43), (-32, 22), (-43, 0)]
    for s in (-1, 1):
        prism("Gable", (0, 43*s, 75), border, 7, BRASS, 1.12, FRONT, "gold")
        vault("Gilded arch", s*57, 18, 39, 49, BRASS, "gold", steps=12, bevel=1.7)
        vault("Outer bead", s*65.5, 4.5, 34, 43, "e58b21", "gold")
        trim = []
        for i in range(19):
            a = pi*i/18
            z = 76+41.5*sin(a)+.57*(47-34*sin(a))
            trim.append([(s*32+u, -(42.7+v)*cos(a), z+v*sin(a))
                         for u, v in [(-2, -1), (2, -1), (2, 2), (-2, 2)]])
        rings("Roof seam", trim, "ec9f30", .37, "gold")
    # 尖拱的中脊在上方折成一条有厚度的金冠。
    ridge = []
    for i in range(17):
        a = pi*i/16
        z = 123 + 7.5*sin(a)
        ridge.append([(x, -43*cos(a), z+h) for x, h in
                      [(-4, -4), (4, -4), (4, 1), (0, 3), (-4, 1)]])
    rings("Ridge", ridge, BRASS, .35, "gold")
    prism("Finial", (0, 0, 130), [(-15, -6), (-15, 3), (0, 9), (15, 3), (15, -6)],
          33, BRASS, 1.5, FRONT, "gold")
    star((0, -44, 100), 20.5, FRONT)


def clasp(tier):
    c = TRIM[tier]
    style = "gold" if tier == "boss" else "metal"
    with props.part("Catch", CATCH):
        disk(CATCH, 4.5, 16, c, 12, .5, SIDE, "Latch pin", style)
        if tier == "boss":
            profile = [(-25, 1), (0, 21), (25, 1), (25, -7), (-25, -7)]
            prism("Pediment", (0, -52, 66), profile, 15, BRASS, 1.25, FRONT, "gold")
            disk((0, -59, 66), 13, 3, "9f4116", 4, .85, FRONT, "Ruby bezel", "gold")
            turn("Ruby", (0, -60, 66), [(0, 10.6), (1, 10.4), (7.5, 1.8)], "ff2024", 4,
                 FRONT, style="gem")
        else:
            box("Latch", (0, -50, 69), (30 if tier == "easy" else 35, 12, 12.8),
                c, 1.7, style=style)
            box("Tongue", (0, -47, 75), (14, 6, 9), c, 1, style=style)


def lid(tier):
    with props.part("Lid", HINGE):
        rim("Seal", 67, 41, 68, 6, 7.5, LINING[tier], "wood")
        rim("Crown", 68, 43, 68.7, 8.2, 10,
            {"easy": "a35b31", "hard": "505a76", "boss": "4a3670"}[tier], "wood")
        vault("Silk interior", 0, 128, 35, 39, LINING[tier], "glaze")
        staves(tier)
        {"easy": iron_lid, "hard": silver_lid, "boss": royal_lid}[tier]()
        for s in (-1, 1):
            hinge(tier, 47*s, True)
            disk((11*s, -48, 79), 4.5, 6, TRIM[tier], 10, .5, SIDE, "Hasp mount")
            box("Hasp plate", (10*s, -43, 77), (7, 10, 13), TRIM[tier], 1.1, style="metal")
        if tier == "boss":
            star((0, 0, 105), 19, rx(pi))
            for x in (-34, -26, 26, 34):
                disk((x, 0, 110), 3.5, 3, GOLD, 4, .35, name="Diamond", style="gold")
        if tier == "hard":
            disk((0, 0, 107), 15, 6, SILVER, 4, 1.25, name="Badge")
            turn("Inlay", (0, 0, 104), [(-2.5, 3), (0, 10), (2, 8)], "3577ff", 4, style="gem")
    clasp(tier)


def assemble():
    # 调整整箱纵深和拱高，让翻起的盖顶也落在原动画的范围。销轴保留圆截面。
    proportions = Matrix.Diagonal((1.0, .82, .98))
    for obj, _, _ in props.W.parts:
        obj.location = proportions @ obj.location
        if obj.name.split(".")[0] not in {"Axle", "Knuckle", "Hinge socket", "Latch pin", "Hasp mount"}:
            obj.data.transform(proportions.to_4x4())
            obj.data.update()
    # 烘焙时分离盖与箱，避免把闭合时的接触阴影固化在打开后的金币上。
    for key in ("Lid", "Catch"):
        if key in props.groups:
            for obj in props.groups[key][1]:
                obj.location.z += 1.5
    props.paint()
    bpy.ops.object.select_all(action="DESELECT")
    parts = {}
    for name, (pivot, objects) in props.groups.items():
        pivot = proportions @ pivot
        obj = objects[0]
        for item in objects:
            item.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.join()
        if name in ("Lid", "Catch"):
            obj.location.z -= 1.5
        obj.parent = None
        obj.data.transform(Matrix.Translation(obj.location-pivot))
        obj.location = pivot
        obj.name = obj.data.name = name
        obj.select_set(False)
        parts[name] = obj
    if "Lid" in parts:
        parts["Catch"].parent = parts["Lid"]
        parts["Catch"].location -= parts["Lid"].location
    props.W.parts.clear()
    props.groups.clear()
    bpy.context.view_layer.update()
    return parts


def export(name, parts):
    props.W.scene.name = name.title() + ("Chest" if name in TIERS else "")
    for obj in parts.values():
        obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUT / (name+".glb")), export_format="GLB",
                              use_selection=True, export_vertex_color="ACTIVE", export_normals=True,
                              export_texcoords=False, export_animations=False, export_yup=True)
    bpy.ops.object.select_all(action="DESELECT")


def generate():
    props.setup("chest")
    props.W.col.name = "Battle rewards"
    OUT.mkdir(parents=True, exist_ok=True)
    # 运行时仍只取原外壳和一件陈设。源稿中同档共用外壳网格，分行陈列全部版本。
    for row, tier in enumerate(TIERS):
        case(tier)
        lid(tier)
        shell = assemble()
        export(tier, shell)
        for name, obj in shell.items():
            obj.name = obj.data.name = tier.title()+"."+name
        for version in range(3):
            label = f"{tier}_{version}"
            treasure(row, version)
            tray = assemble()
            if "Prize" in tray:
                tray["Prize"].parent = tray["Hoard"]
            export(label, tray)
            mount = bpy.data.objects.new(label, None)
            mount.empty_display_size = .05
            mount.location = ((version-1)*1.93, row*2.26, 0)
            props.W.col.objects.link(mount)
            for name, obj in tray.items():
                obj.name = obj.data.name = label+"."+name
            tray["Hoard"].parent = mount
            if "Prize" in tray:
                tray["Prize"].location.z = .27
            for name, obj in shell.items():
                item = obj if version == 0 else obj.copy()
                if version:
                    props.W.col.objects.link(item)
                if name == "Catch":
                    item.parent = lid_instance
                else:
                    item.parent = mount
                if name == "Lid":
                    lid_instance = item
                    item.rotation_euler.x = -97*pi/180

    for version, name in enumerate(JUNK):
        junk(version)
        parts = assemble()
        obj = parts["Junk"]
        center = sum((Vector(c) for c in obj.bound_box), Vector()) / 8
        obj.data.transform(Matrix.Translation(-center))
        obj.data.update()
        export(name, parts)
        obj.name = obj.data.name = name
        obj.location = ((version-1)*1.93, -1.32, center.z)

    props.W.scene.name = "Battle rewards"
    bpy.data.objects.remove(props.W.parent, do_unlink=True)
    bpy.context.view_layer.objects.active = lid_instance
    bpy.context.view_layer.update()
    for area in bpy.context.screen.areas:
        if area.type == "VIEW_3D":
            space = area.spaces.active
            space.region_3d.view_distance = 10
            space.region_3d.view_location = (0, 1.7, .56)
            space.region_3d.view_rotation = (rz(.16) @ rx(.77)).to_quaternion()
            space.overlay.show_overlays = False
            space.shading.type = "SOLID"
            space.shading.color_type = "VERTEX"
    bpy.ops.wm.save_as_mainfile(filepath=str(SRC / "reliquary.blend"), compress=True)


if __name__ == "__main__":
    generate()
