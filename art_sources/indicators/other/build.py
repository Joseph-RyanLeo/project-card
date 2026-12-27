"""哨位、星象和委托。仅限独立的 Blender 工厂后台进程，建模坐标单位为设计像素。"""
import sys
from contextlib import contextmanager
from math import acos, atan2, cos, sin, pi, tau, radians
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

assert bpy.app.background and "--factory-startup" in sys.argv
SOURCE = Path(__file__).resolve().parent
DEST = SOURCE.parents[2] / "assets/props/indicators/other"
UNIT = .01  # 每个设计像素对应的米数
SENTRIES = ("sentry", "sentry_2", "sentry_3", "sentry_4")
ASTRAL = ("sun", "moon", "star")
TASKS = ("cleanup", "mercenary", "supplies")
PAINT = {
    # 同一套手涂颜料。暗边、折面、倒角亮边是固定涂装的一部分。
    "ink": ("0b0a12", .08, .67), "steel": ("455881", .38, .43),
    "blue steel": ("879ecc", .36, .37), "silver": ("c6d8f3", .36, .35),
    "edge": ("f5f9ff", .32, .29), "ivory": ("fff8dc", .05, .4),
    "bronze": ("944118", .36, .45), "amber": ("df781e", .38, .39),
    "gold": ("ffbf33", .42, .32), "glint": ("ffe88b", .4, .29),
    "navy": ("102c75", .06, .59), "royal": ("104ebb", .10, .46),
    "azure": ("358dff", .07, .48), "cyan": ("79faff", .2, .2),
    "buff": ("ffbd73", .15, .45),  # 分节护指的浅金皮革
    "cocoa": ("411f25", 0, .72), "walnut": ("783826", .03, .6),
    "chestnut": ("a8542c", .03, .58), "honey": ("df8748", .04, .52),
    "paper": ("ffdc91", 0, .74), "deckle": ("cf8642", 0, .7),
    "parchment": ("f2b960", 0, .72), "seal": ("982132", .03, .55),
    "ruby": ("f51916", .12, .25), "plum": ("45207a", .11, .26),
    "pine": ("085e45", .1, .51), "jade": ("14ad72", .1, .42),
    "lake": ("188ad3", .1, .41), "sapphire": ("1559e2", .14, .21),
    "warm gold": ("df8016", .38, .35), "saffron": ("f5a21c", .41, .31),
    "moon silver": ("8599c8", .42, .36), "ice": ("9ceaff", .12, .16),
    "turquoise": ("13b5fb", .18, .16), "lapis": ("0366c7", .18, .22),
    "garnet": ("8b1006", .18, .2), "scarlet": ("e3270b", .19, .24),
    "cinnabar": ("ff4830", .16, .14), "grape": ("480775", .15, .22),
    "amethyst": ("8f1bdf", .18, .24), "orchid": ("b344fa", .18, .2),
}
paint = {}
frame = Matrix.Identity(4)


def material(name):
    if name not in paint:
        rgb, metal, rough = PAINT[name]
        m = bpy.data.materials.new(name)
        m.diffuse_color = tuple((int(rgb[i:i+2], 16) / 255)**2.2 for i in (0, 2, 4)) + (1,)
        shader = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
        shader.inputs["Base Color"].default_value = m.diffuse_color
        shader.inputs["Metallic"].default_value = metal
        shader.inputs["Roughness"].default_value = rough
        paint[name] = m
    return paint[name]


@contextmanager
def place(pos=(0, 0, 0), rx=0, ry=0, rz=0):
    """分件局部坐标。写入网格时一起变换，所有物体共享底面原点。"""
    global frame
    old = frame
    frame = frame @ Matrix.Translation(pos)
    for axis, deg in zip("ZYX", (rz, ry, rx)):
        if deg:
            frame = frame @ Matrix.Rotation(radians(deg), 4, axis)
    yield
    frame = old


@contextmanager
def part(name):
    global bm, slots
    bm = bmesh.new()
    slots = []
    yield
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    assert all(e.is_manifold for e in bm.edges), name
    assert all(v.link_faces for v in bm.verts), name
    assert all(f.calc_area() > 1e-7 for f in bm.faces), name
    for v in bm.verts:
        v.co *= UNIT
    mesh = bpy.data.meshes.new(name)
    for color in slots:
        mesh.materials.append(material(color))
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)


def face(verts, color):
    if color not in slots:
        slots.append(color)
    f = bm.faces.new(verts)
    f.material_index = slots.index(color)
    return f


def loft(rings, colors, bevel=0):
    """闭合截面之间逐带指定涂色。每条带也可逐面指定颜色。"""
    rows = [[bm.verts.new(frame @ Vector(v)) for v in ring] for ring in rings]
    if isinstance(colors, str):
        colors = [colors] * (len(rows) + 1)
    assert len(colors) == len(rows) + 1
    faces = [face(rows[0][::-1], colors[0]), face(rows[-1], colors[-1])]
    for a, b, band in zip(rows, rows[1:], colors[1:]):
        assert len(a) == len(b)
        for j in range(len(a)):
            color = band if isinstance(band, str) else band[j]
            faces.append(face([a[j-1], a[j], b[j], b[j-1]], color))
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    if bevel:
        edges = list({e for f in faces for e in f.edges})
        bmesh.ops.bevel(bm, geom=edges + [v for row in rows for v in row],
                        offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)


def circle(n=16):
    return [tau*i/n for i in range(n)]


def lathe(profile, colors, n=16, aspect=1):
    loft([[(r*sin(a), -aspect*r*cos(a), z) for a in circle(n)] for z, r in profile], colors)


def disc(radius, lo, hi, color, bevel=0, n=16, aspect=1):
    profile = [(lo, radius), (hi, radius)]
    if bevel:
        profile = [(lo, radius-bevel), (lo+bevel, radius),
                   (hi-bevel, radius), (hi, radius-bevel)]
    lathe(profile, color, n, aspect)


def plate(points, lo, hi, color, bevel=0):
    loft([[(x, y, z) for x, y in points] for z in (lo, hi)], color, bevel)


def badge(points, back, front, color, bevel=0):
    """从正面看，输入为 x、z 平面坐标，正深度朝向镜头。"""
    with place(rx=90):
        plate(points, back, front, color, bevel)


def shape(points, scale, x=0, y=0):
    return [(x + u*scale, y + v*scale) for u, v in points]


def mirror(half):
    return half + [(-x, z) for x, z in reversed(half) if x]


def diamond(w, h):
    return [(0, h), (w, 0), (0, -h), (-w, 0)]


def stone(r, bottom, depth, bands, n=8):
    """小颗粒的切面宝石。交错的刻面交替涂明色与暗色。"""
    dark, mid, light = bands
    def ring(size, turn, h):
        return [(r*size*sin(a+turn), -r*size*cos(a+turn), bottom+h*depth) for a in circle(n)]
    facets = [light if .53 <= j/n <= .81 else mid if j/n < .9 else dark for j in range(n)]
    loft([ring(.8, 0, 0), ring(1, 0, .29), ring(.73, pi/n, .72), ring(.47, pi/n, 1)],
         [dark, dark, [mid if j % 3 else dark for j in range(n)], facets, light])


# 下列尺寸基于哨位正投影三视图，木座直径 43.1，靴底和剑尖共用同一落地面。
DECK = 9.0  # 座面高度
GRIP_Y = -13.17  # 双手、剑刃和剑柄对齐的纵深


def pedestal():
    with part("Turned walnut"):
        # 两阶车削木座，顶面完整，前缘为盾章留出安装面。
        wood = ["walnut" if i % 11 in (3, 8) else "chestnut" for i in range(64)]
        lathe([(0, 20.98), (.24, 21.55), (3.24, 21.03), (3.47, 20.72), (3.55, 20.15),
               (3.81, 20.06), (7.48, 19.38), (7.72, 19.21), (8.76, 18.42), (DECK, 18.07)],
              ["cocoa", "walnut", "chestnut", "honey", "cocoa", "walnut", wood,
               "honey", "chestnut", "honey", "chestnut"], 64)
    with part("Shield and compass star"), place((0, -19.63, 4.54), rx=-24):
        shield = mirror([(0, 5.03), (2.14, 4.33), (4.94, 4.11), (4.72, 2.33),
                         (4.07, -.33), (3.04, -2.22), (1.64, -3.53), (0, -4.58)])
        badge(shield, -1.93, 1.34, "bronze", .21)
        badge(shape(shield, .986), 1.19, 1.89, "gold", .18)
        badge(shape(shield, .797, 0, .17), 1.76, 1.96, "navy", .07)
        badge(shape(shield, .745, 0, .17), 1.93, 2.06, "royal", .048)
        star = [(sin(a)*(.98 if j%2 else 2.74), cos(a)*(.98 if j%2 else 2.88)+.28)
                for j, a in enumerate(circle(8))]
        badge(shape(star, 1.055), 2, 2.13, "navy", .05)
        # 四个银色尖角在同一个棱顶相交。
        ring = [bm.verts.new(frame @ Vector((x, -2.106, z))) for x, z in star]
        apex = bm.verts.new(frame @ Vector((0, -2.99, .28)))
        face(ring, "steel")
        for j, tone in enumerate(("edge", "silver", "blue steel", "edge", "silver", "blue steel", "edge", "silver")):
            face([ring[j-1], ring[j], apex], tone)


def uniform():
    with part("Tunic and leather belt"), place((0, 1.38, 0)):
        # 后背露出收腰短衣，金边下摆在两侧提高，让开膝甲。
        def skirt(r, z, dip):
            return [(r*sin(a), -.77*r*cos(a), z-dip*abs(cos(a))**3) for a in circle(32)]
        loft([skirt(r, z, dip) for r, z, dip in (
            (13.67, 24.03, 2.23), (14.23, 24.26, 2.23), (13.41, 26.17, 2.11),
            (13.18, 26.36, 2.11), (12.98, 26.42, 2.06), (11.65, 29.17, 1.51),
            (9.95, 32.07, .62), (9.28, 33.47, 0))],
            ["navy", "amber", "gold", "glint", "navy", "royal", "royal", "navy", "navy"])
        lathe([(32, 9.26), (35.48, 9.39), (41.63, 10.67), (45.44, 9.72), (47.03, 6.67)],
              ["navy", "navy", "royal", "royal", "navy", "navy"], 32, .751)
        lathe([(32.13, 9.9), (32.31, 10.22), (34.62, 10.13), (34.91, 9.87)],
              ["cocoa", "bronze", "amber", "gold", "cocoa"], 32, .776)
        # 金领先在背面包住后颈，再向前收进下颊后方。
        def collar(r, z):
            return [(r*sin(a)*(1-.47*max(0, cos(a))), -1.057*r*cos(a)*(1-.51*max(0, cos(a))), z-7.43*max(0, cos(a))) for a in circle(40)]
        loft([collar(8.22, 45.14), collar(9.73, 46.06), collar(10.32, 48.95), collar(10.16, 49.18)],
             ["navy", "bronze", "gold", "glint", "amber"])
    with part("Split point tabard"), place((0, -8.87, 24.12), rx=10):
        flap = mirror([(0, 7.25), (5.04, 7.25), (7.68, -1.46), (0, -4.78)])
        badge(flap, -2.54, .53, "gold", .18)
        badge(shape(flap, .765, 0, .71), .39, .66, "royal", .11)
    for s in (-1, 1):
        with part("Boot and greave"), place((s*8.43, 1.4, 0), rz=10*s):
            # 皮靴鞋尖外撇，脚踝收细，左右膝甲各自压在靴筒上。
            def boot(r, depth, z, cy):
                return [(r*sin(a), cy-depth*cos(a), z) for a in circle(20)]
            loft([boot(*p) for p in ((5.35, 7.29, DECK-.02, -1.99), (5.62, 7.55, 9.29, -1.99),
                                     (5.68, 7.6, 10.65, -1.99), (5.47, 7.47, 10.9, -1.99),
                                     (5.35, 7.41, 11.07, -1.99), (5.17, 7.12, 13.14, -1.87),
                                     (4.87, 6.27, 14.08, -1.26), (4.41, 5.13, 15.14, -.61),
                                     (4.18, 4.24, 16.28, -.15))],
                 ["cocoa", "walnut", "cocoa", "walnut", "cocoa", "walnut", "chestnut",
                  "chestnut", "walnut", "walnut"])
            # 一体截面沿靴口转为上翘的金色护边，银色膝甲在正面形成浅 V。
            def greave(x, y, r, depth, z, dip):
                return [(x*s+r*sin(a), y-depth*cos(a), z-dip*max(0, 1-abs(sin(a)))) for a in circle(20)]
            loft([greave(*row) for row in (
                (0, -.13, 4.36, 4.71, 13.74, 0), (0, -.26, 5.27, 5.68, 15.12, .27),
                (0, -.31, 5.48, 5.86, 15.37, .27), (0, -.38, 5.22, 5.49, 16.76, .24),
                (0, -.39, 4.96, 5.22, 16.94, .24), (-.18, -.46, 4.7, 5.05, 17.34, .37),
                (-.27, -.55, 5.09, 5.68, 19.82, 1.68), (-.31, -.55, 5.26, 5.95, 20.1, 1.68),
                (-.35, -.58, 5.27, 6, 20.64, 1.68), (-.4, -.59, 5.08, 5.78, 20.77, 1.56),
                (-.62, -.72, 5.5, 6.39, 21.85, .53), (-.73, -.55, 4.49, 5.71, 23.37, 0),
                (-.78, -.26, 3.64, 4.18, 25.6, 0), (-.83, -.1, 3.15, 3.83, 27.58, 0))],
                 ["walnut", "walnut", "amber", "gold", "glint", "bronze", "amber", "amber", "gold",
                  "glint", "blue steel", "silver", "silver", "steel", "navy"])


def pauldron(s):
    # 由前缘沿肩峰扫到后缘，包边与银色弧面共用一张闭合壳体。
    # 每个节点给出正面 x、z、半深和侧面 x、z，末尾两点为藏在袖口内的内壁。
    profile = [
        (6.34, 44.55, 7.92, 12.12, 52.1), (6.5, 44.93, 8.16, 12.38, 52.47),
        (8.18, 45.43, 8.04, 14.41, 51.14), (8.35, 45.22, 7.79, 14.59, 50.83),
        (8.41, 44.99, 7.38, 13.78, 50.32), (8.62, 44.56, 7.36, 16.62, 48.81),
        (9.17, 43.88, 7.39, 18.58, 46.38), (9.86, 43.09, 7.18, 19.58, 43.43),
        (10.22, 42.86, 7.6, 20.04, 43.52), (10.18, 42.55, 7.82, 20.29, 43.17),
        (9.31, 40.58, 7.74, 20.68, 41.11), (9.11, 40.39, 7.47, 20.49, 40.87),
        (9.02, 40.5, 6.19, 18.32, 41.02), (7.68, 43.7, 6.31, 13.46, 49.95)]
    rings = []
    for i in range(21):
        a = i*pi/20
        row = []
        for j, (xf, zf, d, xs, zs) in enumerate(profile):
            k = sin(a)
            z = zf + (zs-zf)*k + (.76*sin(2*a)**2 if 7 <= j <= 12 else 0)
            row.append((s*(xf + (xs-xf)*k), .33-1.065*d*cos(a), z))
        rings.append(row)
    colors = ["bronze", "glint", "gold", "glint", "amber", "silver", "silver",
              "blue steel", "amber", "glint", "gold", "amber", "bronze", "steel"]
    with part("Rolled pauldron"):
        loft(rings, ["gold"] + [colors]*(len(rings)-1) + ["gold"])


def arms():
    for s in (-1, 1):
        pauldron(s)
        # 蓝衣肩缝延伸到甲片下方，从高处可见，遮住肩甲内缘下方的空隙。
        with part("Quilted shoulder"), place((s*9.86, .05, 0)):
            lathe([(43.15, 3.46), (44.01, 4.49), (45.22, 4.68), (47.96, 3.75), (49.69, 2.29)],
                  ["navy", "navy", "royal", "royal", "royal", "navy"], 24, 1.49)
        with part("Leather sleeve"), place((s*13.58, .46, 42.75), rx=-15, ry=-4*s):
            lathe([(-3.11, 4.92), (-2.96, 5.08), (-2.82, 5.19), (-1.3, 5.16), (2.7, 5.07)],
                  ["cocoa", "walnut", "chestnut", "walnut", "walnut", "cocoa"], 18, 1.086)
        # 上臂先向下、再向前转肘。沿肘弯的公共切线收口，甲片不穿过腕箍。
        with part("Silver upper arm"):
            rings = []
            # 分别约束肘内、肘外的曲线，使内弯的截面顺序始终一致。
            for x, r, turn, yi, zi, yo, zo in (
                    (13.97, 3.16, 0, -3.59, 42.69, 4.86, 42.69),
                    (14.27, 3.77, 3, -4.04, 40.64, 3.94, 38.32),
                    (14.21, 4.05, 7, -4.33, 40.03, 2.95, 35.68),
                    (14.01, 4.06, 14, -4.68, 39.78, 1.01, 33.15),
                    (13.59, 4.03, 25, -5.08, 39.56, -1.51, 31.95),
                    (13.29, 3.89, 36, -5.49, 39.48, -4.23, 31.76),
                    (12.01, 3.65, 43, -6.86, 39.21, -6.36, 32.06)):
                b = radians(turn)
                rings.append([(s*(x+r*cos(b)*sin(a)), (yi+yo+(yi-yo)*cos(a))*.5-r*sin(b)*sin(a),
                               (zi+zo+(zi-zo)*cos(a))*.5) for a in circle(16)])
            loft(rings, ["steel", "blue steel", "silver", "silver", "silver", "blue steel", "blue steel", "steel"])
        with part("Leather bracer with gold cuffs"), place((s*5.87, -11.99, 36.58), rz=s*43, ry=s*96):
            lathe([(0, 3.02), (.13, 3.48), (.33, 3.62), (1.58, 3.64), (1.83, 3.48),
                   (1.95, 3.28), (4.73, 3.59), (6.56, 4.1), (6.72, 4.39),
                   (6.95, 4.53), (8.68, 4.57), (8.94, 4.39), (9.32, 3.68)],
                  ["navy", "amber", "glint", "gold", "amber", "cocoa", "walnut", "walnut",
                   "bronze", "glint", "gold", "amber", "walnut", "walnut"], 20)
        with part("Blue glove"), place((s*3.86, GRIP_Y, 36.67), rz=10*s, ry=90*s):
            # 手背略鼓，腕口收窄，两侧掌心扣住剑柄。
            loft([[(r*sin(a), -d*cos(a), x) for a in circle(18)] for x, r, d in
                  ((-2.91, 3.43, 2.08), (-2.51, 3.99, 2.7), (-.64, 4.35, 3.38),
                   (.93, 3.94, 3.24), (2.07, 3.42, 2.79), (3.31, 2.66, 2.55))],
                 ["navy", "royal", "royal", "royal", "royal", "navy", "navy"])
        with part("Articulated knuckles"):
            for j in range(4):
                z = 33.36 + 2.16*j
                lift = (.4, 0, 0, .33)[j]
                w = (2.33, 2.54, 2.55, 2.39)[j]
                # 四道蓝色指根和四枚金皮护片分别环抱剑柄，两只手保留中缝。
                with place((s*.99, GRIP_Y+lift, z), rz=1*s):
                    badge([(-s*.29, -.98), (s*2.81, -.94), (s*3.49, -.74),
                           (s*3.54, .7), (s*2.67, .99), (-s*.29, .99)], 1.24, 3.56, "royal", .23)
                # 弧形护指中缝沿剑柄中心线排列，指腹在蓝色皮革里收口。
                with place((s*(w*.5+.02), GRIP_Y-3.31+lift, z)):
                    def pad(a, scale, h):
                        def rounded(v):
                            return abs(v)**.56 * (1 if v>=0 else -1)
                        x = rounded(sin(a))*scale
                        return (s*w*.5*x, -.92*rounded(cos(a))*scale+.15*x, h)
                    loft([[pad(a, k, h) for a in circle(12)] for k, h in
                          ((.68, -1.039), (.91, -.89), (1, -.53), (1, .53), (.91, .89), (.68, 1.039))], "buff")


def sword():
    with part("Sword blade"), place((0, GRIP_Y, 0)):
        # 两侧开刃，剑脊与锋尖连续，尖端恰好落在木座的顶面。
        def blade(z, w, d):
            return [(x*w, y*d, z) for x, y in
                    [(0, -1), (.58, -.76), (1, -.19), (1, .19), (.58, .76),
                     (0, 1), (-.58, .76), (-1, .19), (-1, -.19), (-.58, -.76)]]
        facets = ["silver", "blue steel", "silver", "edge", "silver",
                  "blue steel", "silver", "edge", "silver", "edge"]
        loft([blade(DECK, .048, .09), blade(11.18, 1.57, 1.21), blade(14.06, 2.8, 1.69),
              blade(30.62, 3.36, 1.89)], ["steel", facets, facets, facets, "steel"])
    with part("Sword hilt"), place((0, GRIP_Y, 0)):
        disc(1.22, 30.01, 42.74, "cocoa", .14, 20)
        lathe([(40.75, 1.42), (41.36, 1.57), (41.73, 2.12), (42.92, 3.03),
               (43.12, 3.03), (44.25, 1.85), (44.87, .44)],
              ["bronze", "amber", "bronze", "gold", "glint", "gold", "gold", "glint"], 16)
        guard = mirror([(0, 32.23), (3.64, 32.03), (6.56, 31.61), (6.56, 29.62), (0, 30.14)])
        badge(guard, -2.18, 2.23, "gold", .18)
        badge([(-2.06, 30.5), (2.06, 30.5), (0, 26.75)], 1.45, 2.13, "gold", .12)


def helm(variant):
    # 从眼缝到后脑连续放样。帽沿高度、后脑宽度、盔顶弧率随盔型独立变化。
    heavy = variant == 3
    rx = (9.52, 9.37, 9.52, 9.32)[variant]
    ry = (10.63, 10.17, 10.57, 10.02)[variant]
    top = (67.56, 65.42, 67.17, 65.63)[variant]
    peak = (1.42, 1.06, 1.22, .94)[variant]

    def brow(a):
        front = (51.97, 53.01, 52.22, 55.36)[variant]
        rise = (5.91, 4.96, 5.79, 3.28)[variant]
        return front + rise*(abs(sin(a)) if cos(a)>0 else 1) + .72*max(0, -cos(a))

    def curve(a, scale, z):
        nose = peak*max(0, cos(a)-1.42*abs(sin(a)))
        return (rx*scale*sin(a), -(ry*cos(a)+nose)*scale, z)

    with part("Blackened inner helm"):
        loft([[(r*sin(a), -r*cos(a)*1.115, z) for a in circle(48)]
              for z, r in ((44.75, 7.6), (47, 8.06), (52.5, 8.47), (58, 8.65), (60, 7.55))], "ink")

    # 脸甲的内边随视缝折向太阳穴。尖盔下巴闭合，另三顶为 T 形开口。
    for side in (-1, 1):
        with part("Faceted bevor"):
            path = []
            cutoff = (48, 55, 53, 49)[variant]
            angles = [(.04 if not variant else 7.7), 12, 18, 24, 30, 36, 41, cutoff-1, cutoff,
                      cutoff+2, cutoff+5, 61, 66, 73, 80, 87, 94, 102, 110, 118, 126, 134, 142, 150, 158, 166, 174, 179.96]
            for t in angles:
                a = radians(t*side)
                base = (43.09, 43.38, 43.17, 43.31)[variant]
                lo = base + (3.91 if not heavy else 3.17)*abs(sin(a)) + 2.38*(1-cos(a))
                lip = (4.13, 4.61, 4.45, 4.26)[variant] if t <= cutoff else (.99 if t == cutoff+2 else .03)
                hi = brow(a)-lip
                cheek = .953 if variant else .97
                path.append([curve(a, r, z) for r, z in (
                    (.81, lo+.2), (.923, lo), (cheek, lo+.29), (1.002, hi-.42),
                    (1.006, hi-.18), (.986, hi), (.80, hi+.14))])
            loft(path, ["edge"]+[["steel", "steel", "blue steel", "silver", "edge", "silver", "blue steel"]]*(len(path)-1)+["silver"])
        with part("Ivory eye"):
            rows = []
            for t, mid, half in ((10, 1.37, .06), (14, 1.76, .73), (20, 2.15, 1.22), (26, 2.19, 1.25),
                                 (32, 1.96, 1.14), (37, 1.62, .74), (40, 1.19, .07)):
                a = radians(t*side)
                rows.append([curve(a, r, brow(a)-mid+h) for r, h in ((.73, -half), (.938, -half), (.938, half), (.73, half))])
            loft(rows, "ivory")
        if variant == 1:
            with part("Gilded hinge"), place((side*9.13, .79, 53.56), ry=90*side):
                lathe([(-1.3, 3.32), (.28, 3.54), (.68, 3.22), (.89, 2.95), (1.0, 2.49), (1.21, 2.26)],
                      ["bronze", "amber", "gold", "glint", "amber", "gold", "gold"], 32)
        if variant in (2, 3):
            # 眼缝外的金框从眉檐延伸到颊部，边线始终贴着曲面。
            path = []
            for t0, t1, z0, z1 in ([(22, 23, 50.01, 49.89), (29, 32, 51.08, 50.37), (45, 50, 53.09, 51.71),
                                  (52, 62, 53.69, 52.66), (55, 66, 55.26, 55.24), (56, 69, 58.45, 58.69)] if not heavy else
                                 [(23, 24, 46.03, 46.26), (24, 31, 47.97, 47.82), (25, 33, 50.36, 50.02),
                                  (37, 48, 51.73, 51.24), (45, 60, 52.65, 52.29), (50, 64, 56.1, 55.81), (51, 65, 59, 59.43)]):
                def stripe(u, r, h=0):
                    return curve(radians(side*(t0+u*(t1-t0))), r, z0+u*(z1-z0)+h)
                path.append([stripe(0, .876), stripe(0, 1.013), stripe(.08, 1.035), stripe(.91, 1.034), stripe(1, 1.013), stripe(1, .87)])
            with part("Golden cheek rail"):
                loft(path, ["gold"]+[["bronze", "amber", "glint", "gold", "amber", "bronze"]]*(len(path)-1)+["gold"])

    def dome(x, y, up, lift=0):
        # 以单位半球为参数，冠脊和嵌条随同一曲面弯曲，正上方和侧面都可读。
        a = atan2(x, -y)
        neck = 60.88
        rim = brow(a)+2.27
        z = neck+(top-neck)*up+(rim-neck)*(1-up)**2
        nose = peak*max(0, -y-1.42*abs(x))*(1-up)
        return (x*(rx+lift), y*(ry+lift)-nose, z+lift*up)

    with part("Visor brim and vaulted crown"):
        rings = []
        for r, dz in ((.95, -.18), (1.032, .025), (1.045, 2.05), (1.025, 2.29), (1, 2.27)):
            rings.append([curve(a, r, brow(a)+dz) for a in circle(56)])
        for angle in (6, 13, 21, 30, 39, 48, 57, 66, 75, 84):
            t = radians(angle)
            rings.append([dome(sin(a)*cos(t), -cos(a)*cos(t), sin(t)) for a in circle(56)])
        trim = (["blue steel", "silver", "edge", "silver"] if variant<2 else
                ["amber", "gold", "glint", "amber"] if not heavy else
                ["blue steel", ["gold" if cos(a)>0 else "blue steel" for a in circle(56)],
                 ["glint" if cos(a)>0 else "silver" for a in circle(56)], "blue steel"])
        loft(rings, ["steel"]+trim+["silver"]*(len(rings)-4))

    def band(name, left, right, height, tint, first=0, last=180):
        # 沿前额—头顶—后颈扫掠一条变宽的封闭脊。左右边界按冠弧参数求值。
        with part(name):
            path = []
            for j in range(33):
                u = j/32
                t = radians(first+(last-first)*u)
                def p(k, h):
                    x = (left(u)*(1-k)+right(u)*k)/rx
                    r = (1-x*x)**.5
                    return dome(x, -r*cos(t), r*sin(t), h)
                path.append([p(0, -.72), p(0, height*.59), p(.065, height*.83), p(.5, height),
                             p(.935, height*.83), p(1, height*.59), p(1, -.72)])
            loft(path, [tint[3]]+[tint]*(len(path)-1)+[tint[3]])

    steel = ["steel", "blue steel", "edge", "silver", "silver", "edge", "blue steel"]
    gold = ["bronze", "amber", "glint", "gold", "gold", "glint", "amber"]
    if not variant:
        def rib(u):
            return .19+2.32*sin(pi*u)**.67
        band("Tapered blade comb", lambda u:-rib(u), rib, 1.36, steel)
        for s in (-1, 1):
            band("Sapphire inlay", lambda u:s*(rib(u)-.07), lambda u:s*(rib(u)+.17+3.43*sin(pi*u)**.87), .31,
                 ["navy", "navy", "royal", "royal", "royal", "navy", "navy"])
    elif variant == 1:
        def width(u):
            return .16 + 4.8*sin(min(1, u*1.93)*pi*.5)**.63
        band("Gold plume channel", lambda u:-width(u), width, .98, gold, 0, 166)
        for s in (-1, 1):
            band("Fluted gold rail", lambda u:s*(width(u)-.67), lambda u:s*(width(u)+.22), 1.3, gold, 13, 159)
        # 三道独立弧羽伏在鎏金槽内，前视为扇面，侧视为后掠的弓形。
        for i in (-1, 0, 1):
            with part("Swept cobalt plume"):
                path = []
                for y, z, width, depth, turn, spread in (
                     (-7.8, 63.36, .98, .61, 8, 1.7), (-7.49, 65.68, 1.48, 1.24, 19, 2.37),
                     (-6.2, 68.04, 2.08, 1.62, 40, 3.04), (-4.18, 69.71, 2.43, 1.86, 63, 3.55),
                     (-1.37, 70.6, 2.6, 1.99, 81, 3.91), (1.74, 70.65, 2.59, 1.94, 99, 3.94),
                     (4.63, 69.91, 2.41, 1.86, 116, 3.89), (7.82, 67.93, 1.85, 1.46, 134, 3.24),
                     (10.11, 65.02, 1.19, 1.02, 151, 1.8), (11.38, 61.91, .11, .11, 164, .52)):
                    side = abs(i)
                    path.append([(i*spread+width*(1-.13*side)*sin(a), y+side*.52-depth*cos(a)*cos(radians(turn)),
                                  z-1.62*side+depth*cos(a)*sin(radians(turn))) for a in circle(18)])
                plumes = ["navy" if cos(a)<-.1 else "royal" for a in circle(18)]
                loft(path, ["navy"]+[plumes]*(len(path)-1)+["navy"])
    elif variant == 2:
        band("Silver crown spine", lambda u:-.16-1.56*min(u*7, 1), lambda u:.16+1.56*min(u*7, 1), 1.25, steel, 74, 180)
        for s in (-1, 1):
            band("Swept silver flute", lambda u:s*(3.85+3.62*sin(pi*u)), lambda u:s*(4.05+4.26*sin(pi*u)), .44, steel, 19, 162)
        # 徽记随帽壳弯曲。金边、蓝底和星脊用相同的角坐标，隆起的银脊在徽记上端收口。
        def emblem(x, v, depth):
            t = radians(39+v*37.5-5.9*(1-v*v))
            u = x/rx
            c = (1-u*u)**.5
            return dome(u, -c*cos(t), c*sin(t), depth)

        def raised_polygon(angles, radius, levels, finish):
            border = []
            for i, p in enumerate(angles):
                a, b = Vector(p), Vector(angles[(i+1)%len(angles)])
                border += [a.lerp(b, t/8) for t in range(8)]
            loft([[emblem(x*r*radius, y*r, h) for x, y in border] for r, h in levels], finish)

        with part("Cobalt lozenge"):
            raised_polygon(diamond(1, 1), 5.72, [(1, -.88), (1, .52), (.967, .78), (.895, .78), (.842, .64),
                          (.72, .64), (.59, .65), (.44, .66), (.29, .66), (.12, .66)],
                           ["steel", "amber", "glint", "gold", "navy"]+["royal"]*6)
        with part("Raised compass star"):
            points = [(sin(a)*(.33 if j%2 else 1), cos(a)*(.25 if j%2 else .857)) for j, a in enumerate(circle(8))]
            rays = [c for c in ("gold", "amber", "gold", "amber", "warm gold", "gold", "glint", "gold") for _ in range(8)]
            raised_polygon(points, 4.91, [(1, .23), (1, .79), (.91, .96), (.66, 1.29), (.38, 1.67), (.048, 2.04)],
                           ["bronze", "amber", "gold", rays, rays, rays, "gold"])
    else:
        with part("Wide golden brow"):
            path = []
            for j in range(49):
                a = radians(-74+148*j/48)
                def lip(k, z):
                    return curve(a, k, brow(a)+z)
                path.append([lip(.91, -.08), lip(1.061, -.08), lip(1.095, .14), lip(1.095, 2.19),
                             lip(1.067, 2.43), lip(.942, 3.83), lip(.911, 3.92), lip(.855, 3.7), lip(.806, 2.11)])
            loft(path, ["amber"]+[["bronze", "amber", "gold", "gold", "glint", "gold", "glint", "amber", "bronze"]]*48+["amber"])

        # 重盔上方的横箍贴着冠壳，侧面的阶差在高俯角下仍能辨识。
        with part("Raised crown band"):
            angles = circle(56)
            def shell_ring(theta, lift):
                t = radians(theta)
                return [dome(sin(a)*cos(t), -cos(a)*cos(t), sin(t), lift) for a in angles]
            loft([shell_ring(t, h) for t, h in ((16, -.23), (16, .28), (18, .36), (27, .43), (28, .31), (30, -.31))],
                 ["steel", "steel", "silver", "silver", "edge", "blue steel", "steel"])
        # 圆筒盔后部由两道横向银箍和下缘金箍扣紧。
        with part("Horizontal reinforcement bands"):
            for h, r, color in ((50.27, 1.033, "gold"), (53.6, 1.008, "silver"), (57.29, 1.004, "blue steel")):
                rings = []
                for i in range(41):
                    a=radians(53+254*i/40)
                    rings.append([curve(a, k, z) for k, z in
                                  ((.87, h), (r, h+.04), (r+.023, h+.27), (r+.023, h+2.03), (r, h+2.21), (.87, h+2.23))])
                loft(rings, [color]+[["steel", "amber" if color=="gold" else "steel", color, color,
                            "glint" if color=="gold" else "silver", "steel"]]*(len(rings)-1)+[color])
        band("Heavy silver bar", lambda u:-2.66-.67*sin(pi*u), lambda u:2.66+.67*sin(pi*u), 1.88, steel, 24, 180)
        with part("Nape guard"):
            loft([[(x, y, z) for x, y in ((-2.72, 8.68), (-2.73, 10.87), (-2.46, 11.24), (0, 11.68),
                                       (2.46, 11.24), (2.73, 10.87), (2.72, 8.68))] for z in (50.19, 61.11)],
                 ["steel", ["steel", "blue steel", "edge", "silver", "silver", "edge", "blue steel"], "silver"])



def sentry(variant):
    pedestal()
    uniform()
    arms()
    sword()
    with place((0, 1.37, 0)):
        helm(variant)
    # 保留剑脊和两处金属星徽的硬边，盔甲弧面按面夹角柔化。
    for obj in bpy.context.scene.objects:
        if obj.name in ("Sword blade", "Shield and compass star", "Raised compass star"):
            continue
        smooth_plates(obj, 32)


def smooth_plates(obj, angle):
    hull = bmesh.new()
    hull.from_mesh(obj.data)
    hull.normal_update()
    for f in hull.faces:
        f.smooth = len(f.verts) == 4
    for e in hull.edges:
        a, b = e.link_faces
        e.smooth = a.material_index == b.material_index and e.calc_face_angle() < radians(angle)
    hull.to_mesh(obj.data)
    hull.free()


def starlet(x, y, z, r, color, depth=.32):
    points = [(sin(a)*r*(.26 if j%2 else .78), cos(a)*r*(.26 if j%2 else 1))
              for j, a in enumerate(circle(8))]
    plate(shape(points, 1, x, y), z-depth, z, color)


def rays(count, radius, waist, height, aspect, diagonal=1):
    """厚实星体的平底、圆尖倒角和正面折坡共用轮廓，正面直接收向宝石。"""
    vertices = []
    for i, a in enumerate(circle(2*count)):
        r = waist if i%2 else radius*(diagonal if i%4 else 1)
        vertices.append(Vector((r*sin(a), -r*aspect*cos(a))))
    shape = []
    facets = []
    for i, v in enumerate(vertices):
        prev = vertices[i-1]
        nxt = vertices[(i+1)%len(vertices)]
        cut = (.54 if i%2 else 1.32) if count == 4 else (.35 if i%2 else 1.74)
        a = v+(prev-v).normalized()*cut
        b = v+(nxt-v).normalized()*cut
        for j in range(5):
            t = j/4
            shape.append((1-t)**2*a+2*t*(1-t)*v+t*t*b)
            facets.append("gold" if (i+(j>2))%2 else "saffron")
    def path(scale, z):
        return [(v.x*scale, v.y*scale, z) for v in shape]
    loft([path(.95, 0), path(.988, .16), path(1, .46), path(1, height-.43),
          path(.993, height-.15), path(.977, height), path(.185, height+radius*(.208 if count==8 else .219))],
         ["amber", "bronze", "amber", "warm gold", "gold", "glint", facets, "gold"])


def jewel(r, z, h, hues):
    """圆形台面和交错冠部。每一大刻面连接上下两圈的半边，完全依靠真实切面反光。"""
    dark, body, hot = hues
    def ring(k, d, turn):
        return [(r*k*sin(a+turn), -r*k*cos(a+turn), z+d*h) for a in circle(10)]
    # 除台面外，以偏转小半格的截面形成斜切棱。
    def colors(offset):
        return [hot if i in (6, 7) else dark if i in offset else body for i in range(10)]
    loft([ring(.85, 0, 0), ring(1, .26, 0), ring(.963, .49, .02), ring(.773, .806, .04), ring(.483, 1, .085)],
         [dark, dark, colors((0, 1, 2, 3)), colors((0, 1, 2)), colors(()), body])


def sun():
    with part("Eight rounded solar rays"):
        rays(8, 21.75, 13.59, 8.22, 1.033, .924)
    with part("Burnished circular bezel"), place((0, 0, 1.77)):
        # 内缘下沉包围圆红宝石，外缘只留一圈连续素金。
        lathe([(7.39, 11.95), (8.44, 12.08), (10.57, 12.08), (10.99, 11.87),
               (11.06, 11.71), (11.06, 9.15), (10.91, 8.98), (10.04, 8.73)],
              ["amber", "amber", "warm gold", "gold", "glint", "gold", "glint", "amber", "garnet"], 72)
    with part("Round vermilion corundum"):
        jewel(8.68, 10.59, 5.46, ("garnet", "scarlet", "cinnabar"))


def star():
    with part("Four bevelled gold points"):
        rays(4, 15.88, 7.96, 8.13, 1.076)
    with part("Recessed diamond seat"), place((0, 0, .99)):
        lathe([(9.42, 5.85), (10.2, 5.79), (10.38, 5.56), (10.38, 4.77),
               (10.19, 4.49), (10.16, 4.26)],
              ["amber", "warm gold", "glint", "gold", "amber", "ink", "navy"], 4, 1.11)
    with part("Azure diamond"), place((0, 0, .99)):
        def layer(r, z):
            return [(x, y, z) for x, y in diamond(r, r*1.11)]
        loft([layer(4.19, 10.06), layer(4.15, 10.43), layer(3.46, 11.13), layer(.28, 12.42)],
             ["navy", "sapphire", ["cyan", "azure", "sapphire", "lake"],
              ["ice", "turquoise", "lapis", "azure"], "cyan"])


def moon():
    # 将两个相交圆的长弧成对配准，天然形成两端渐窄的月牙。紫宝石坐在内弧里。
    radius, inside = 13.06, 8.0
    center = Vector((5.04, 3.45))
    d = center.length
    direction = atan2(center.y, center.x)
    start = acos((radius**2+d**2-inside**2)/(2*radius*d))
    inset = acos((radius**2-d**2-inside**2)/(2*inside*d))
    with part("Hammered silver crescent"):
        sections = []
        for i in range(65):
            t = .009+.982*i/64
            a, b = direction+start+t*(tau-2*start), direction+inset+t*(tau-2*inset)
            outer = Vector((radius*cos(a), radius*sin(a)))
            inner = center+Vector((inside*cos(b), inside*sin(b)))
            def point(u, z):
                x, y = outer.lerp(inner, u)
                return x, y, z
            rise = sin(pi*t)**.54
            sections.append([point(.055, 0), point(.008, .37), point(0, .62), point(0, 7.6),
                             point(.017, 7.92), point(.052, 8.2), point(.187, 8.34+.55*rise),
                             point(.4, 8.55+1.01*rise), point(.604, 8.55+.96*rise),
                             point(.82, 8.38+.56*rise), point(.95, 8.25), point(.987, 8.03),
                             point(1, 7.64), point(1, .51), point(.944, 0)])
        bands = ["steel", "steel", "blue steel", "moon silver", "silver", "edge",
                 "silver", "silver", "silver", "silver", "silver", "edge", "blue steel", "steel", "steel"]
        loft(sections, ["silver"]+[bands]*(len(sections)-1)+["silver"])
    with place((center.x-.47, center.y-.34, 0)):
        with part("Lunar inner socket"):
            lathe([(.43, 6.94), (.77, 7.51), (6.33, 7.57), (6.59, 7.31), (6.67, 6.68)],
                  ["steel", "steel", "moon silver", "steel", "plum", "plum"], 48)
        with part("Inset amethyst"):
            jewel(6.97, 5.41, 5.74, ("grape", "amethyst", "orchid"))


def astral(key):
    {"sun":sun, "moon":moon, "star":star}[key]()
    for ob in bpy.context.scene.objects:
        if ob.name in ("Hammered silver crescent", "Burnished circular bezel", "Lunar inner socket"):
            smooth_plates(ob, 40)



def parchment(dark, dye):
    # 羊皮纸从两卷内侧向上弯，正面压印图案在中间的平整区域。
    with part("Vellum and illuminated margins"):
        path = []
        for y, z, w in [(-13.6, 3.01, 10.39), (-12, 2.07, 10.44), (-10.25, 1.61, 10.5),
                        (-8.37, 1.48, 10.48), (8.37, 1.48, 10.48), (10.25, 1.61, 10.5),
                        (12, 2.07, 10.44), (13.6, 3.01, 10.39)]:
            path.append([(x, y, h) for x, h in [(-w, z-.7), (-w, z-.17), (-w+.29, z),
                                                (w-.29, z), (w, z-.17), (w, z-.7)]])
        loft(path, ["deckle"]+[["parchment", "deckle", "ivory", "paper", "ivory", "deckle"]]*7+["deckle"])
        for s in (-1, 1):
            with place(rz=90-90*s):
                plate([(8.76, -9.64), (9.03, -9.64), (9.03, 9.64), (8.76, 9.64)], 1.24, 1.59, "deckle")
                for x, y, length in ((-7.89, 6.74, 5.27), (-1.82, 6.74, 4.66), (4.15, 6.74, 3.72),
                                     (-7.9, 5.35, 4.33), (4.75, 5.35, 3.05), (-7.78, 3.62, 1.82)):
                    plate([(x, y-.14), (x+.18, y+.25), (x+length, y+.17), (x+length-.2, y-.18)],
                          1.36, 1.56, "walnut")
                plate(shape(diamond(.74, .89), 1, 8.89, 0), 1.39, 1.69, dye, .05)
                for y in (-8.03, 8.03):
                    plate(shape(diamond(.74, .68), 1, 8.89, y), 1.39, 1.69, "amber", .05)
    with part("Rolled ends and ferrules"):
        for side in (-1, 1):
            with place((0, side*12.89, 3.29), ry=90):
                lathe([(-11.89, 2.81), (-11.49, 3.24), (-11.22, 3.29), (11.22, 3.29),
                       (11.49, 3.24), (11.89, 2.81)],
                      ["deckle", "parchment", "ivory", "paper", "ivory", "parchment", "deckle"], 20)
                for s in (-1, 1):
                    with place(rx=90-90*s):
                        disc(3.39, 9.61, 10.16, "deckle", .12, 20)
                        disc(3.55, 10.12, 11.14, "gold", .18, 20)
                        disc(3.67, 10.38, 10.93, dye, .1, 20)
                        disc(2.04, 11.45, 12.64, "walnut", .21, 14)
                        disc(2.28, 12.35, 13.46, "gold", .34, 14)
                        disc(1.63, 13.34, 13.83, dark, .13, 12)
                        stone(1.4, 13.47, 1.03, (dark, dye, "glint"), 8)


def wax(dark, dye):
    with part("Forked ribbon"):
        for s in (-1, 1):
            with place((s*2, -4, 2.5), rx=-8, rz=14*s):
                plate([(-2, 2.8), (2, 2.8), (2, -5.9), (.21, -4.73), (-2, -6.3)], -.83, -.04, dark, .14)
                plate([(-1.66, 2.43), (1.64, 2.44), (1.67, -5.2), (.25, -4.31), (-1.64, -5.5)], -.19, .12, dye, .05)
    with part("Wax seal"):
        def roundel(z, r):
            return [((r+.29*cos(9*a)+.12*sin(5*a))*sin(a), (r+.27*cos(9*a)+.13*sin(5*a))*cos(a), z)
                    for a in circle(36)]
        loft([roundel(1.4, 6.74), roundel(2.17, 7.23), roundel(3.25, 7.02), roundel(3.61, 6.47)],
             [dark, dark, dye, dye, dye])
        disc(6.27, 3.06, 4.29, "gold", .28, 32)
        disc(5.54, 3.79, 4.55, dye, .23, 32)
        disc(5.08, 4.16, 4.64, dark, .14, 32)


def broom():
    with place(rz=-37):
        plate([(-.49, -.18), (.49, -.18), (.49, 4.12), (0, 4.6), (-.49, 4.12)], 4.49, 5.27, "glint", .16)
        plate([(-.94, .23), (.94, .23), (1.92, -3.44), (1.08, -3.68), (.65, -2.87),
               (.67, -3.83), (-.43, -3.87), (-.69, -3.09), (-.91, -3.74), (-2.13, -3.39)],
              4.59, 5.39, "ivory", .12)
        plate([(-1.34, .06), (1.34, .06), (1.41, -.79), (-1.41, -.79)], 5.06, 5.62, "amber", .11)
    starlet(-2.33, 2.16, 4.94, 1.23, "ivory")
    starlet(2.99, -1.54, 4.92, .91, "ivory")


def crossed_blades():
    for s in (-1, 1):
        with place((0, 0, .28*s), rz=44*s):
            # 刃、柄和护手在交叉处高低错开。
            plate([(-.71, -1.92), (.71, -1.92), (.71, 3.07), (0, 4.41), (-.71, 3.07)],
                  4.28, 5.06, "edge", .16)
            plate([(-.44, -1.76), (.44, -1.76), (.49, -4.41), (-.49, -4.41)], 4.28, 5.24, "glint", .13)
            plate([(-1.76, -1.69), (1.76, -1.69), (1.72, -2.48), (-1.72, -2.48)],
                  4.49, 5.51, "gold", .14)


def wheat():
    plate([(-.37, -4.53), (.37, -4.53), (.29, 3), (-.29, 3)], 4.51, 5.06, "glint", .09)
    leaf = mirror([(0, 1.57), (.71, .48), (.81, -.4), (.54, -1.04), (0, -1.42)])
    plate(shape(leaf, 1, 0, 2.96), 4.53, 5.41, "ivory", .16)
    for s in (-1, 1):
        for j in range(3):
            with place((1.49*s, 1.69-2*j, 0), rz=-s*50):
                plate(leaf, 4.53, 5.39, "glint" if j%2 else "gold", .16)


def commission(key):
    dark, dye, device = {"cleanup": ("pine", "jade", broom), "mercenary": ("seal", "ruby", crossed_blades),
                         "supplies": ("navy", "lake", wheat)}[key]
    parchment(dark, dye)
    wax(dark, dye)
    with part("Stamped device"):
        device()


def build(key):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    paint.clear()
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    if key in SENTRIES:
        sentry(SENTRIES.index(key))
    elif key in ASTRAL:
        astral(key)
    else:
        commission(key)
    bpy.context.view_layer.update()
    meshes = list(scene.objects)
    low = min(v.co.z for ob in meshes for v in ob.data.vertices)
    for ob in meshes:
        for v in ob.data.vertices:
            v.co.z -= low
        ob.data.update()
    for area in bpy.context.screen.areas:
        if area.type == 'VIEW_3D':
            view = area.spaces.active
            view.region_3d.view_distance = 1.06 if key in SENTRIES else .66
            view.region_3d.view_location = (0, 0, .24 if key in SENTRIES else .06)
            view.region_3d.view_rotation = Vector((.4, 1, -.7)).to_track_quat('-Z', 'Y')
            view.shading.color_type = 'MATERIAL'
    bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE / (key + ".blend")), compress=True)
    # 源文件保留可拆解的组件，只合并运行时网格，让同色面共用一次绘制。
    bpy.ops.object.select_all(action='SELECT')
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes)>1:
        bpy.ops.object.join()
    ob = bpy.context.object
    ob.name = ob.data.name = key
    bpy.ops.export_scene.gltf(filepath=str(DEST / (key + ".glb")), export_format="GLB",
                              export_yup=True, export_animations=False, export_texcoords=False)


if __name__ == "__main__":
    DEST.mkdir(parents=True, exist_ok=True)
    names = SENTRIES + ASTRAL + TASKS
    for key in sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else names:
        assert key in names
        build(key)

