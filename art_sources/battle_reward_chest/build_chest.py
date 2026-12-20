"""独立后台生成战后宝箱。组件以厘米制作，合并后以米导出，+Z 朝上、-Y 朝玩家。"""
from math import cos, pi, sin, tau
from pathlib import Path
from random import Random
import sys

import bpy
from mathutils import Matrix, Vector

SRC = Path(__file__).resolve().parent
OUT = SRC.parents[1] / "assets/props/battle_reward_chest"
sys.path.insert(0, str(SRC.parent))
from indicators.resource import build as props
from build import box, disk, prism, rings, rx, ry, rz, turn

GOLD = "ffca56"
LIGHT = "ffe792"
COPPER = "bf5630"
DARK = "392437"
INK = "190f23"
FRONT = rx(pi / 2)
SIDE = ry(pi / 2)
HINGE = (0, 43, 68)  # 后铰链圆柱轴心
CATCH = (0, -48, 79)  # 活动搭扣的销轴
RANDOM = Random(7084)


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
    loops = []
    for i in range(steps+1):
        a = start + (end-start)*i/steps
        loops.append([(x+u*width*.5, -r*cos(a), 76+r*sin(a))
                      for u, r in [(-1, inner), (1, inner), (1, outer), (-1, outer)]])
    rings(name, loops, color, bevel, style)


def head(x, y, z, rot=FRONT, size=3):
    # 深色座圈和不等大的亮面，在缩小时仍有清楚的铆钉剪影。
    turn("Stud", (x, y, z), [(-.9, size), (.3, size), (1.6, size*.66), (2, size*.42)],
         LIGHT, 8, rot, style="gold", phase=.22)


def ring_bands(x):
    box("Strap lining", (x, -42, 35), (20, 6, 54), DARK, 1.6, style="metal")
    box("Brass strap", (x, -45, 35), (15, 4, 53), GOLD, 1.5, style="gold")
    box("Back strap", (x, 43, 35), (16, 5, 53), GOLD, 1.4, style="gold")
    for z in (21, 49):
        head(x, -47.2, z)
    for s in (-1, 1):
        box("Boot", (x, 34*s, 7), (25, 22, 14), DARK, 2.4, style="metal", taper=.85)
        box("Shoe", (x, 34*s, 9), (26, 23, 9), GOLD, 1.7, style="gold", taper=.86)
    # 后背两侧的铰链叶片固定在箱上。
    for u in (-9, 9):
        disk((x+u, 43, 68), 5.2, 6, COPPER, 12, .6, SIDE, "Hinge socket", "gold")
    disk((x, 43, 68), 2.6, 26, LIGHT, 10, .4, SIDE, "Axle", "gold")


def case():
    with props.part("Case"):
        box("Bottom", (0, 0, 10), (136, 80, 9), "4e2230", 2, style="wood")
        box("Velvet", (0, 0, 15), (120, 66, 4), "432553", 1.2)
        rim("Walnut interior", 67, 40, 11, 54, 7, "582435", "wood")
        for i, c in enumerate(["ad3624", "d45126", "bb3924"]):
            rim("Lacquer", 69, 42, 12.5+16*i, 15.7, 3.5, c, "wood", 1.25)
        rim("Foot", 71, 44, 5, 9, 12, DARK, "metal", 1.9)
        rim("Fillet", 72, 45, 10, 5.5, 10, "db8039")
        rim("Throat", 71, 44, 54, 11, 10, DARK, "metal", 1.3)
        rim("Lip", 72, 45, 57.5, 9, 13, GOLD, bevel=1.45)
        rim("Seat", 68, 41, 64, 3.8, 7, "441e2b", "wood")
        rim("Inner braid", 61, 34, 60, 6.4, 2.8, LIGHT)
        for s in (-1, 1):
            ring_bands(s*47)
            box("Handle socket", (69*s, 0, 40), (5, 34, 16), DARK, 2.2, style="metal")
            box("Side grip", (73*s, 0, 38), (7, 30, 9), GOLD, 2.2, style="gold")
            for t in (-1, 1):
                box("Corner", (s*63, t*36, 34), (13, 13, 48), "903827", 1.7, style="gold")
        shield = [(-22, 18), (22, 18), (22, 8), (18, 4), (18, -10),
                  (0, -21), (-18, -10), (-18, 4), (-22, 8)]
        for y, k, c in [(-45, 1.13, DARK), (-49, 1, GOLD), (-52, .76, "843d26"), (-53, .67, "ffb639")]:
            prism("Escutcheon", (0, y, 41), [(k*x, k*z) for x, z in shield], 4, c, 1.3, FRONT, "gold" if c != DARK else "metal")
        disk((0, -55, 43), 6, 2, INK, 16, .5, FRONT, "Keyhole", "matte")
        prism("Key stem", (0, -55.4, 38), [(-2.5, 4), (2.5, 4), (4.5, -5), (-4.5, -5)],
              2, INK, .25, FRONT, "matte")
        for x in (-16, 16):
            head(x, -51, 49, size=2)


def crest():
    # 铜翼托起蓝色菱形宝石，和棋盘资源箱使用同一组暖金、绿松石色。
    a = 1.1
    rot = rx(pi/2-a)
    center = Vector((0, -42*cos(a), 76+42*sin(a)))
    def place(x, y, z):
        return center + rot @ Vector((x, y, z))
    wing = [(12, -4), (16, 6), (36, 10), (30, 2), (23, 0), (28, -3), (21, -8)]
    for s in (-1, 1):
        prism("Quill", center, [(x*s, y) for x, y in wing], 5, GOLD, .9, rot, "gold")
    for h, r, c, style in [(1, 22, DARK, "metal"), (3, 20, GOLD, "gold"), (5.4, 14, "382238", "metal")]:
        disk(place(0, 0, h), r, 5.5, c, 4, 1.3, rot, "Setting", style)
    turn("Sky crystal", place(0, 0, 7), [(-1, 9), (1, 12), (5.8, 6.2)],
         "10eadf", 4, rot, style="gem")



def lid():
    with props.part("Lid", HINGE):
        rim("Seal", 71, 44.5, 68, 5.2, 11.5, DARK, "metal")
        rim("Crown", 72, 45, 70, 7, 12, GOLD, bevel=1.25)
        vault("Silk interior", 0, 130, 35, 39, "432147", "glaze")
        segment = pi/7
        for i, c in enumerate(["ab2924", "d34322", "d65428", "ea6127", "ce4326", "b43725", "992129"]):
            vault("Cedar", 0, 135, 38.5, 42, c, "wood", i*segment+.006, (i+1)*segment-.006, 4, .65)
            # 手绘感的木纹用短而渐细的凸脊，随盖一起转动。
            for j in range(2):
                a = (i+.19+j*.53)*segment
                x = RANDOM.uniform(-35, 7)
                prism("Grain", (0, -42*cos(a), 76+42*sin(a)),
                      [(x, 0), (x+9, -.65), (x+20, .75), (x+10, .54)],
                      .5, "f87832" if j else "92212c", .08, rx(pi/2-a))
        for s in (-1, 1):
            x = s*47
            disk((x, 43, 68), 5, 11.6, LIGHT, 12, .7, SIDE, "Knuckle", "gold")
            box("Leaf", (x, 44, 76), (11, 4, 14), COPPER, 1, style="gold")
            outline = [(0, -39)] + [(-38*sin(pi*i/16), -39*cos(pi*i/16)) for i in range(1, 17)]
            prism("Cheek", (64*s, 0, 76), outline, 9, "9d292a", 1.25, SIDE)
            vault("Edge", 66*s, 7, 38, 43.5, "cd6933")
            vault("Piping", 60*s, 4, 32.5, 38, GOLD)
            vault("Strap lining", x, 21, 41, 44, DARK, "metal")
            vault("Brass strap", x, 16.5, 43, 47, GOLD, bevel=1.1)
            for delta in (-6, 6):
                vault("Braid", x+delta, 1.45, 46, 47.7, LIGHT, bevel=.23)
            for a in (.27, .94, 1.61, 2.28, 2.95):
                head(x, -47*cos(a), 76+47*sin(a), rx(pi/2-a), 3.65)
            vault("Gilt lining", x, 3, 33.5, 36, "e58b3c")
            disk((11*s, -48, 79), 4.3, 6, LIGHT, 10, .5, SIDE, "Hasp mount", "gold")
            box("Hasp plate", (10*s, -43.5, 78), (7, 9, 13), GOLD, 1.3, style="gold")
        # 针线绣星在盖内侧，完全打开时位于战利品正后方。
        star = [(cos(i*pi/8)*r, sin(i*pi/8)*r) for i in range(16)
                for r in [20 if i%4 == 0 else 11 if i%2 == 0 else 6]]
        prism("Compass", (0, 0, 105), star, 3.2, GOLD, .5, style="gold")
        disk((0, 0, 103), 7, 4, DARK, 4, .5, name="Socket")
        turn("North star", (0, 0, 101), [(-2, 3), (0, 5.5), (2, 4)], "41e5ed", 4, style="gem")
        for x in (-33, -25, 25, 33):
            disk((x, 0, 110), 4 if abs(x)==33 else 2.5, 3, GOLD, 4, .35, name="Diamond", style="gold")
        crest()
    with props.part("Catch", CATCH):
        disk(CATCH, 4.4, 15.5, COPPER, 12, .5, SIDE, "Latch pin", "gold")
        shape = [(-8, 3), (8, 3), (11, -13), (0, -21), (-11, -13)]
        prism("Latch", (0, -50, 79), shape, 7, GOLD, 1.4, FRONT, "gold")
        disk((0, -54, 68), 7.5, 2.5, DARK, 4, .6, FRONT, "Pin bezel")
        head(0, -55.4, 68, size=4)


def hoard():
    with props.part("Hoard"):
        # 底下也有箱底与侧壁。表层金币用独立圆坯和浮雕，斜放时能看到厚度。
        box("Purse", (0, 0, 52), (115, 62, 16), "ae5329", 5, style="gold")
        for row in range(4):
            for col in range(7):
                x = (col-3)*15 + RANDOM.uniform(-2, 2)
                y = (row-1.5)*14 + RANDOM.uniform(-1.5, 1.5)
                n = RANDOM.choice((1, 2, 2, 3)) + int(abs(x)<28 and row>0)
                for i in range(n):
                    c = RANDOM.choice(["eb8725", "ffd438", "ffb12e", "ffcd39"])
                    pos = Vector((x, y, 60+i*2.8))
                    rot = rz(RANDOM.random()*tau) @ rx(RANDOM.uniform(-.45, .45) if i == n-1 else 0)
                    disk(pos, 9, 3.5, c, 12, .59, rot, "Crown", "gold")
                    if i == n-1:
                        turn("Coin rim", pos, [(1, 8), (2.36, 8), (2.36, 6), (1, 6)],
                             LIGHT, 12, rot, style="gold", closed=True)
                        disk(pos+rot@Vector((0, 0, 1.9)), 4, 1, LIGHT, 4, .24, rot, "Stamp", "gold")
        for x, y, z, r, c, tilt, spin in [
                (-32, 4, 72, 13, "ff1942", .74, .48), (2, 11, 75, 16, "17ffdb", .85, -.28),
                (35, -5, 71, 12, "7790ff", .6, .58), (-9, -17, 69, 8, "ff4972", 1.2, -.2)]:
            rot = ry(spin) @ rx(tilt)
            turn("Jewel", (x, y, z), [(-r*.93, 1), (0, r), (.13*r, r), (.58*r, .51*r)],
                 c, 7, rot, style="gem")
        for i in range(8):
            disk((20+i*4.8, 14-9*sin(i*.54), 73-4*sin(i*.6)), 2.85, 5.8, "fff2ce", 8,
                 2.4, name="Pearl", style="glaze")


def save():
    # 调整整箱纵深和拱高，让翻起的盖顶也落在原动画的范围。销轴保留圆截面。
    proportions = Matrix.Diagonal((1.0, .82, 1.07))
    for obj, _, _ in props.W.parts:
        obj.location = proportions @ obj.location
        if obj.name.split(".")[0] not in {"Axle", "Knuckle", "Hinge socket", "Latch pin", "Hasp mount"}:
            obj.data.transform(proportions.to_4x4())
            obj.data.update()
    # 烘焙时分离盖与箱，避免把闭合时的接触阴影固化在打开后的金币上。
    for name in ("Lid", "Catch"):
        for obj in props.groups[name][1]:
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
    parts["Catch"].parent = parts["Lid"]
    parts["Catch"].location -= parts["Lid"].location
    bpy.data.objects.remove(props.W.parent, do_unlink=True)
    bpy.context.view_layer.objects.active = parts["Lid"]
    bpy.context.view_layer.update()
    for area in bpy.context.screen.areas:
        if area.type == "VIEW_3D":
            space = area.spaces.active
            space.region_3d.view_distance = 3.3
            space.region_3d.view_location = (0, 0, .56)
            space.region_3d.view_rotation = (rz(.19) @ rx(.96)).to_quaternion()
            space.overlay.show_overlays = False
            space.shading.type = "SOLID"
            space.shading.color_type = "VERTEX"
    OUT.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(SRC / "reliquary.blend"), compress=True)
    bpy.ops.export_scene.gltf(filepath=str(OUT / "reliquary.glb"), export_format="GLB",
                              export_vertex_color="ACTIVE", export_normals=True, export_texcoords=False,
                              export_animations=False, export_yup=True)


if __name__ == "__main__":
    props.setup("chest")
    props.W.scene.name = "Battle reward"
    case()
    lid()
    hoard()
    save()
