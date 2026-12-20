"""哨位、星象和委托。仅限独立的 Blender 工厂后台进程，建模坐标单位为设计像素。"""
import sys
from contextlib import contextmanager
from math import cos, sin, pi, tau, radians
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
    "ink": ("10142b", .08, .75), "steel": ("455881", .38, .43),
    "blue steel": ("879ecc", .36, .37), "silver": ("c6d8f3", .36, .35),
    "edge": ("f5f9ff", .32, .29), "ivory": ("fff8dc", .05, .4),
    "bronze": ("944118", .36, .45), "amber": ("df781e", .38, .39),
    "gold": ("ffbf33", .42, .32), "glint": ("ffe88b", .4, .29),
    "navy": ("102c75", .06, .59), "royal": ("1254c7", .07, .56),
    "azure": ("358dff", .07, .48), "cyan": ("79faff", .2, .2),
    "buff": ("ffbd73", .15, .45),  # 分节护指的浅金皮革
    "cocoa": ("411f25", 0, .72), "walnut": ("783826", .03, .6),
    "chestnut": ("a8542c", .03, .58), "honey": ("df8748", .04, .52),
    "paper": ("ffdc91", 0, .74), "deckle": ("cf8642", 0, .7),
    "parchment": ("f2b960", 0, .72), "seal": ("982132", .03, .55),
    "ruby": ("f51916", .12, .25), "flame": ("ff5231", .16, .24),
    "plum": ("45207a", .11, .26), "violet": ("9842fd", .1, .24),
    "lavender": ("e196ff", .09, .26), "pine": ("085e45", .1, .51),
    "jade": ("14ad72", .1, .42), "lake": ("188ad3", .1, .41),
    "sapphire": ("1559e2", .14, .21),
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
GRIP_Y = -12.9  # 双手、剑刃和剑柄对齐的纵深


def pedestal():
    with part("Turned walnut"):
        # 两阶车削木座，顶面完整，前缘为盾章留出安装面。
        wood = ["walnut" if i % 11 in (3, 8) else "chestnut" for i in range(64)]
        lathe([(0, 20.98), (.24, 21.55), (3.24, 21.03), (3.47, 20.72), (3.55, 20.15),
               (3.81, 20.06), (7.48, 19.38), (7.72, 19.21), (8.76, 18.42), (DECK, 18.07)],
              ["cocoa", "walnut", "chestnut", "honey", "cocoa", "walnut", wood,
               "honey", "chestnut", "honey", "chestnut"], 64)
    with part("Shield and compass star"), place((0, -20.08, 4.75), rx=-13):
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
              ["cocoa", "bronze", "walnut", "chestnut", "cocoa"], 32, .776)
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
            row.append((s*(xf + (xs-xf)*k), .43-d*cos(a), z))
        rings.append(row)
    colors = ["bronze", "glint", "gold", "glint", "amber", "silver", "silver",
              "blue steel", "amber", "glint", "gold", "amber", "bronze", "steel"]
    with part("Rolled pauldron"):
        loft(rings, ["gold"] + [colors]*(len(rings)-1) + ["gold"])


def arms():
    for s in (-1, 1):
        pauldron(s)
        with part("Leather sleeve"), place((s*13.58, .46, 42.75), rx=-15, ry=-4*s):
            lathe([(-3.11, 4.92), (-2.96, 5.08), (-2.82, 5.19), (-1.3, 5.16), (2.7, 5.07)],
                  ["cocoa", "walnut", "chestnut", "walnut", "walnut", "cocoa"], 18, 1.086)
        # 上臂先向下、再向前转肘。沿肘弯的公共切线收口，甲片不穿过腕箍。
        with part("Silver upper arm"):
            rings = []
            # 分别约束肘内、肘外的曲线，使内弯的截面顺序始终一致。
            for x, r, turn, yi, zi, yo, zo in (
                    (13.97, 3.02, 0, -3.59, 42.69, 4.86, 42.69),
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
                  ((-2.91, 3.43, 2.08), (-2.51, 3.99, 2.7), (-.64, 4.29, 3.3),
                   (.93, 3.94, 3.24), (2.07, 3.42, 2.79), (3.31, 2.66, 2.55))],
                 ["navy", "royal", "royal", "royal", "royal", "navy", "navy"])
        with part("Articulated knuckles"):
            for j in range(4):
                z = 33.41 + 2.15*j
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
    # 帽檐的 V 形线在前方压低，往后抬至枕部。下沿在颈前给剑首留空。
    def brow(a):
        return 50.84 + 7.85*abs(sin(a)) + .94*(1-cos(a)) if cos(a)>0 else 59.63 + .45*abs(cos(a))

    def curve(a, r, h):
        wedge = max(0, 1-abs(sin(a))*1.37)*max(0, cos(a))
        return (r*sin(a), -1.033*r*cos(a)-wedge*1.14-max(0, -cos(a))**2*max(0, h-59.5)*.179, h)

    with part("Visor lining"):
        loft([[(r*sin(a), -r*cos(a)*(1.106 if cos(a)>0 else .948), z) for a in circle(40)]
              for z, r in ((43.82, 7.97), (47.85, 8.57), (51.63, 8.94), (55.88, 9.26), (59.68, 8.65))], "ink")
    with part("Visor and cheek plates"):
        for s in (-1, 1):
            path = []
            for angle in (10, 14, 21, 28, 35, 41, 44, 45, 46, 49, 55, 63, 72, 81, 90, 99, 108,
                          117, 126, 135, 144, 153, 162, 171, 179.96):
                a = radians(s*angle)
                lo = 43.04 + 3.95*abs(sin(a)) + 1.6*(1-cos(a))
                hi = brow(a) - (4.28 if angle<=41 else 4.11 if angle==44 else .31)
                path.append([curve(a, r, h) for r, h in
                             [(8.12, lo+.31), (8.57, lo), (9.3, lo+.15), (10.45, hi-.32),
                              (10.43, hi-.07), (10.25, hi+.1), (8.53, hi+.17)]])
            loft(path, ["silver"]+[["steel", "steel", "silver", "silver", "edge", "blue steel", "steel"]]*(len(path)-1)+["steel"])
            # 眼睛沿黑色衬甲切线嵌入，和两侧银色下颊之间留一道完整暗缝。
            eyes = []
            for angle, depth, half in ((10, 1.34, .085), (14, 1.65, .71), (20, 2.03, 1.17),
                                       (25, 2.21, 1.28), (31, 2.02, 1.21), (35, 1.57, .81), (37, 1.03, .06)):
                a = radians(angle*s)
                eyes.append([(r*sin(a), -r*cos(a)*1.039, brow(a)-depth+w)
                             for r, w in ((8.66, -half), (10.27, -half), (10.27, half), (8.66, half))])
            loft(eyes, "ivory")
            with place((s*9.4, 1.23, 54.36), ry=90*s):
                lathe([(-1.23, 3.81), (.65, 3.97), (1.32, 3.88), (1.53, 3.72)],
                      ["bronze", "amber", "gold", "glint", "gold"], 24)
                disc(2.91, 1.42, 1.72, "amber", .12, 24)

    with part("Silver sallet"):
        path = circle(48)
        loft([[curve(a, r, brow(a)+dz) for a in path]
              for r, dz in ((10.17, -.15), (10.94, .1), (11.19, 2.44), (10.97, 2.78), (10.43, 2.87))]
             + [[(r*sin(a), -r*cos(a)*1.059, h-(max(0,cos(a))**2)*max(0,66.94-h)*.98) for a in path]
                for h, r in ((63.38, 9.39), (66.26, 6.41), (67.93, 3.81), (68.31, 1.75))],
             ["steel", "blue steel", "silver", "edge", "edge", "silver", "silver", "silver", "silver", "edge"])
    with part("Crown ridge"):
        def ridge(x, width, gilded):
            rings = []
            for y, z, slope, rise in (
                    (-12.43, 53.16, 1.5, 1.93), (-12.34, 55.34, 8, 1.34), (-11.31, 60.67, 23, .39),
                    (-7.94, 65.37, 51, .09), (-3.72, 68.1, 74, .04), (0, 68.78, 90, 0),
                    (3.87, 68.19, 107, 0), (7.38, 66.09, 123, 0), (10.98, 62.42, 151, 0),
                    (11.62, 60.54, 174, 0), (10.61, 54.62, 177, 0), (9.46, 49.38, 179, 0)):
                def p(u, h):
                    return (x+u*width, y-h*cos(radians(slope)), z+h*sin(radians(slope))+rise*abs(u)-.033*x*x)
                rings.append([p(-1, -2.1), p(-1, .28), p(-.91, .43), p(0, .97),
                              p(.91, .43), p(1, .28), p(1, -2.1)])
            stripe = (["bronze", "amber", "glint", "gold", "gold", "glint", "amber"]
                      if gilded else ["steel", "blue steel", "edge", "silver", "silver", "edge", "blue steel"])
            loft(rings, ["silver"]+[stripe]*(len(rings)-1)+["blue steel"])
        if variant == 3:
            ridge(-2.54, 1.26, False)
            ridge(2.54, 1.26, False)
        else:
            ridge(0, 2.87 if not variant else 2.26, variant == 1)


    if variant == 1:
        with part("Pair of gilded wings"):
            for s in (-1, 1):
                with place((s*11.27, 1.56, 53.75), rz=42*s, rx=-21):
                    for i in range(3):
                        h = 9.25-2.18*i
                        with place((s*1.26*i, 0, 0), ry=s*(8+13*i)):
                            wing = [(s*x, z) for x, z in
                                    [(-1.48, .6), (-1.33, h*.65), (1.21, h), (1.93, h*.5), (.89, -.86)]]
                            badge(wing, -1, 1, "gold", .29)
                            badge(shape(wing, .57, 0, .89), .93, 1.24, "glint", .07)
    if variant == 2:
        with part("Swept crest"), place((0, 0, 17.53)):
            disc(2.77, 50.96, 53.39, "gold", .34, 14)
            for i, width in enumerate((1, .86, .67)):
                tuft = []
                for y, z, r in ((.1, 51.86, 1.43), (.8, 54.3, 2.75), (3.91, 56.1, 3.66),
                                (8, 56.67, 3.67), (12.83, 55.14, 2.96), (16.4, 51.71, .26)):
                    tuft.append([(width*r*sin(a)+(i-1)*1.42, y+i*.36, z+r*.69*cos(a)-i*.63)
                                 for a in circle(10)])
                loft(tuft, ("royal", "azure", "navy")[i])
    if variant == 3:
        with part("Horns"), place((0, 0, 15.69)):
            for s in (-1, 1):
                rings = []
                for x, y, z, r, turn in ((8.81, 1, 42.11, 2.19, 0), (12.29, 1.4, 42.67, 3.19, 14),
                                           (13.4, 1.55, 43.05, 3.16, 24), (15.42, 1.8, 44.72, 2.21, 51),
                                           (16.57, 2.25, 47.12, 1.21, 78), (16.66, 3, 51.1, .16, 93)):
                    rings.append([(s*(x-r*sin(radians(turn))*cos(a)), y+r*sin(a),
                                   z+r*cos(radians(turn))*cos(a)) for a in circle(10)])
                loft(rings, ["bronze", "amber", "gold", "edge", "silver", "edge", "edge"])


def sentry(variant):
    pedestal()
    uniform()
    arms()
    sword()
    with place((0, 1.37, 0)):
        helm(variant)
    # 只柔化哨位的曲面。保留剑脊、棱顶、切面盔饰和换色处的硬边。
    for obj in bpy.context.scene.objects:
        if obj.name in ("Sword blade", "Shield and compass star", "Crown ridge", "Horns", "Swept crest"):
            continue
        hull = bmesh.new()
        hull.from_mesh(obj.data)
        hull.normal_update()
        for f in hull.faces:
            f.smooth = len(f.verts) == 4
        for e in hull.edges:
            a, b = e.link_faces
            e.smooth = a.material_index == b.material_index and e.calc_face_angle() < radians(32)
        hull.to_mesh(obj.data)
        hull.free()


def rays(n, radius, waist, stretch, height, secondary):
    """射线沿中线隆起，朝侧边收尖，背面留平底。"""
    angles = circle(2*n)
    def section(k, z, crown=0):
        loop = []
        for j, a in enumerate(angles):
            r = waist if j%2 else radius * (secondary if j%4 else 1)
            loop.append((k*r*sin(a), -k*r*cos(a)*stretch, z+(0 if j%2 else crown)))
        return loop
    planes = ["gold" if i%2 else "amber" for i in range(2*n)]
    loft([section(.93, .5), section(1, 1.18), section(1, height*.64, -.43),
          section(.947, height*.72), section(.926, height*.84), section(.39, height*.94, 2.58)],
         ["bronze", "walnut", "bronze", "amber", "glint", planes, "gold"])


def starlet(x, y, z, r, color, depth=.32):
    points = [(sin(a)*r*(.26 if j%2 else .78), cos(a)*r*(.26 if j%2 else 1))
              for j, a in enumerate(circle(8))]
    plate(shape(points, 1, x, y), z-depth, z, color)


def sun():
    with part("Eight sunbeams"):
        rays(8, 21.5, 13.99, 1.158, 6.6, .855)
        disc(12.93, 0, 4, "bronze", .62, 32)
        # 镜背的刻纹和圆足。
        disc(10.2, -.1, .18, "amber", .08, 32)
        disc(9.36, -.18, .05, "bronze", .08, 32)
    with part("Solar circlet"):
        lathe([(3.96, 13.73), (5.62, 14.16), (6.36, 14.06), (6.67, 13.48),
               (7.15, 13.28), (8.66, 12.21), (8.93, 11.29), (9.36, 10.84)],
              ["bronze", "amber", "gold", "glint", "bronze", "gold", "glint", "gold", "bronze"], 32)
        for j in range(8):
            with place(rz=45*j):
                with place((0, -12.56, 8.18), rx=49):
                    plate(diamond(.99, 1.03), -.42, .49, "amber", .14)
                    plate(diamond(.58, .71), .37, .58, "glint", .06)
        disc(10.33, 8.53, 9.64, "amber", .21, 24)
        disc(9.77, 9.21, 9.95, "seal", .18, 24)
    with part("Heart of fire"):
        stone(9.1, 9.42, 6.53, ("seal", "ruby", "flame"), 12)
        with place((-2.61, 1.87, 15.91), rx=0):
            starlet(0, 0, .19, 1.97, "ivory")


def star():
    with part("Polar cross"):
        rays(4, 17.95, 7.67, 1.077, 5.85, .858)
        # 交叉星芒间露出一圈较深的金边。
        disc(6.78, 0, 4.33, "bronze", .51, 24)
        disc(5.77, -.15, .23, "amber", .11, 24)
    with part("Diamond setting"):
        disc(7.04, 5.74, 7.7, "gold", .49, 4)
        disc(5.84, 7.11, 8.16, "glint", .34, 4)
        disc(5.11, 7.86, 8.37, "navy", .15, 4)
        stone(4.72, 8.03, 3.81, ("sapphire", "lake", "cyan"), 4)
        with place((-.99, .77, 11.81)):
            starlet(0, 0, .19, .94, "edge")


def moon():
    with part("Silver crescent"):
        rows = []
        for j in range(33):
            t = .015+.97*j/32
            a, b = radians(90+270*t), radians(147+156*t)
            outer = Vector((13*cos(a), 13*sin(a)))
            inner = Vector((7.9+9.404*cos(b), 7.9+9.404*sin(b)))
            def p(k, z):
                x, y = outer.lerp(inner, k)
                return (x, 1.12*y, z)
            rows.append([p(.07, 0), p(0, 1.27), p(0, 4.22), p(.045, 5.14), p(.2, 6.15),
                         p(.65, 6.86+sin(t*pi)*.63), p(.91, 6.19), p(1, 5.57), p(1, 1.42), p(.87, 0)])
        bands = ["steel", "steel", "blue steel", "silver", "edge",
                 "silver", "blue steel", "silver", "steel", "blue steel"]
        loft(rows, ["edge"]+[bands]*(len(rows)-1)+["edge"])
        # 银桥藏在月牙与宝石下方，把月珠固定到内弧。
        with place(rz=-42):
            plate([(-1.9, -6), (1.9, -6), (1.9, 10), (-1.9, 10)], .74, 3.5, "steel", .51)
        with place((-6.2, -6.36, 6.8), rx=7, ry=-7):
            starlet(0, 0, .22, 2.51, "steel", .71)
            starlet(0, 0, .32, 1.65, "gold")
    with part("Amethyst"), place((5.37, 6.29, 0)):
        lathe([(0, 4.06), (.88, 5.12), (3.73, 5.53), (4.71, 5.48), (5.06, 5.13)],
              ["steel", "steel", "blue steel", "silver", "edge", "plum"], 16)
        stone(4.93, 4.44, 4.69, ("plum", "violet", "lavender"), 10)
        with place((-1.18, .93, 9.11)):
            starlet(0, 0, .26, 1.24, "edge")


def astral(key):
    {"sun": sun, "moon": moon, "star": star}[key]()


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

