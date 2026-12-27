"""通用植物，在独立后台 Blender 进程中构建。截面尺寸沿用参考图像素，finish 统一定标。"""
import sys
from math import atan2, cos, pi, sin, sqrt, tau
from pathlib import Path

sys.dont_write_bytecode = True
src = Path(__file__).resolve().parent
sys.path[:0] = [str(src), str(src.parent / "woodland")]
import plant_catalog as pack
import build as W
from build import V, I, Z, polar, rx, ry, rz

X, Y = V((1, 0, 0)), V((0, 1, 0))
paints = {}
lights = []


def rgb(c):
    return V(tuple(bytes.fromhex(c))) if isinstance(c, str) else c


def ramp(stops, t):
    f = min(1, max(0, t)) * (len(stops) - 1)
    a = min(len(stops) - 2, int(f))
    return rgb(stops[a]).lerp(rgb(stops[a + 1]), f - a)


def tint(o, style, p, t, n, color, j):
    if o in paints:
        # 以中性浅灰算出林间遗迹的射线遮蔽，再叠加每个截面的指定色。
        ao = min(1, color.y / (224 * (.87 + .18 * t)))
        color = paints[o][j] * (.18 + .82 * ao)
        # 轻微的同色明度变化保留截面转折，薄叶背光处补一圈冷色。
        color *= 1 + .031*sin(p.x*1.71+p.z*1.17)*cos(p.y*1.31-j*.74)
        if style == "blade":
            color += V((3, 14, 12)) * max(0, n.z)
    for source, reach, shine in lights:
        delta = source.location * 100 - p
        if o != source and delta.length < reach:
            color += shine * (1 - delta.length / reach)**2 * (.35 + .8 * max(0, delta.normalized().dot(n)))
    return color


pack.tint = tint


def loft(name, rows, style="round", closed=False):
    """每圈传入 (顶点, sRGB) 对，保留环向沟槽及沿生长方向的分色。"""
    loops = [[p for p, _ in row] for row in rows]
    o = W.rings(name, loops, "e0e0e0", style=style, closed=closed)
    paints[o] = [rgb(c) for row in rows for _, c in row]
    assert len(paints[o]) == len(o.data.vertices), name
    return o


def profile(name, origin, sections, n, rot=I, style="round", deform=None):
    rows = []
    for k, (z, r, c) in enumerate(sections):
        row = []
        for j in range(n):
            a = tau * j / n
            v, paint = (polar(a, r, z), rgb(c)) if not deform else deform(k, a, z, r, rgb(c))
            row.append((V(origin) + rot @ v, paint))
        rows.append(row)
    return loft(name, rows, style)


def spline(path, cuts=2):
    points = [V(q) for q in path]
    for i in range(len(points) - 1):
        a, b, c, d = [points[min(len(points)-1, max(0, i+j))] for j in (-1, 0, 1, 2)]
        for j in range(cuts):
            t = j / cuts
            yield b + .5*t*((c-a) + t*((2*a - 5*b + 4*c - d) + t*(3*b - a - 3*c + d)))
    yield points[-1]


def tendril(name, path, hues, n=10, cuts=2, flat=0, base=False, flutes=0, style="round"):
    """沿四维样条移动截面，第四项控制粗细。flat 令卷芽形成圆角方形截面。"""
    line = list(spline(path, cuts))
    rows = []
    u = -Y
    for i, q in enumerate(line):
        t = i / (len(line)-1)
        p, r = q.xyz, q.w
        d = (line[min(i+1, len(line)-1)].xyz - line[max(i-1, 0)].xyz).normalized()
        if base and i < 2:
            d = Z
        u = (u - u.dot(d)*d).normalized()
        v = d.cross(u)
        row = []
        for j in range(n):
            a = j*tau/n
            f = 1 + flutes * cos(5*a + 2*t)
            k = 1 + flat * (1 - cos(4*a))
            pos = p + (u*cos(a) + v*sin(a))*r*f*k
            c = ramp(hues, t) * (.96 + .058*cos(3*a+.65) + .06*cos(a-.9) + 1.3*(f-1))
            row.append((pos, c))
        rows.append(row)
    return loft(name, rows, style)


def cap(center, r, tilt, curl, spots):
    """不对称伞沿上翻，菌褶向下张开。斑点的每一圈都贴合对应的伞面曲率。"""
    center = V(center)
    rot = ry(tilt) @ rx(-.049)
    def at(a, u, z):
        lift = curl * (.122*cos(2*a+.54) + .08*cos(a+.7) - .035*sin(a)
                       - .35*sin(a)*max(0, cos(a)+.25) + .03*sin(3*a))
        rim = u * (1+.024*cos(3*a-.8) + .014*sin(5*a+.2))
        return center + rot @ (r*V((rim*cos(a), .91*rim*sin(a), z + lift*u**3)))

    def dome(u):
        return .68 * max(0, 1-u*u)**1.23

    rows = []
    for u, z, c in [(.2, -.135, "003d78"), (.77, -.094, "005983"), (.91, -.081, "092873"),
                    (.975, -.052, "14378e"), (1, .008, "2147bd"), (.98, .054, "305ce1"),
                    (.88, dome(.88), "3865e8"), (.73, dome(.73), "3159df"),
                    (.54, dome(.54), "3761e7"), (.34, dome(.34), "4771ef"),
                    (.16, dome(.16), "628bf8"), (.055, dome(.055), "6994ff")]:
        row = []
        for j in range(30):
            a = tau*j/30
            row.append((at(a, u, z), rgb(c)*(.985+.05*cos(5*a+u)-.04*cos(a))))
        rows.append(row)
    loft("Cobalt canopy", rows, "blue")
    rows = []
    for u, z, c in [(.18, -.307, "058e91"), (.39, -.283, "09ffd0"),
                    (.69, -.209, "1dffcb"), (.835, -.136, "00cea8"), (.866, -.036, "005167"),
                    (.67, .027, "038888"), (.24, .051, "018d8b")]:
        row = []
        for j in range(36):
            a = tau*j/36
            scallop = cos(12*a)
            row.append((at(a, u, z + .026*scallop), rgb(c)*(.89 - .25*scallop)))
        rows.append(row)
    gills = loft("Luminous lamellae", rows, "gills")
    lights.append((gills, 36*r/125, V((0, 131, 121))))
    for x, y, size in spots:
        rows = []
        for rad, dz, c in [(.91, -.33, "0382bb"), (1, .006, "07c3da"),
                           (.92, .17, "31f4fc"), (.70, .25, "4cfcff"), (.27, .30, "76fcff")]:
            row = []
            for j in range(12):
                a = tau*j/12
                k = .32 * (x*cos(a)+y*sin(a))/(x*x+y*y)
                xx, yy = x + size*rad*(cos(a)-k*x), y + size*rad*(sin(a)-k*y)/.91
                u = sqrt(xx*xx+yy*yy)
                row.append((at(atan2(yy, xx), u, dome(u)+size*dz), c))
            rows.append(row)
        loft("Cyan pearl", rows, "gills")


def azure_caps():
    ivory = ["95a9c7", "c2deff", "e2f3ff", "c3fcfd", "78dbcd"]
    tendril("Swaying stem", [(-14, 1, 0, 29), (-14, 1, 7, 40), (-15, 1, 36, 42),
             (-3, 4, 64, 38), (24, 8, 93, 32), (37, 11, 130, 29), (34, 10, 167, 34),
             (36, 9, 192, 43)], ivory, 14, base=True, flutes=.019)
    cap((35, 10, 195), 125, -.125, 1, [
        (-.28, -.41, .205), (.19, -.67, .132), (-.50, -.65, .102), (-.83, -.15, .117),
        (.25, .20, .134), (.54, .45, .083), (-.47, .45, .145), (-.03, .81, .089)])
    tendril("Slanted stem", [(-78, 27, 0, 20), (-77, 27, 7, 26), (-78, 26, 28, 29),
             (-95, 27, 60, 24), (-104, 28, 89, 23), (-102, 28, 107, 29)], ivory, 12, base=True)
    cap((-104, 28, 105), 73, -.26, .37, [
        (-.23, -.49, .251), (.50, -.08, .145), (-.8, -.29, .108),
        (-.27, .53, .16), (.37, .59, .105)])
    tendril("Button stem", [(47, -44, 0, 18), (47, -44, 5, 23), (48, -45, 20, 24),
             (65, -46, 40, 18), (73, -48, 68, 22)], ivory, 12, base=True)
    cap((74, -48, 68), 55, .29, .25, [
        (.15, -.34, .235), (-.37, -.61, .155), (.64, -.51, .129), (.25, .52, .174), (-.53, .30, .128)])
    for x, y, r, tilt in [(-106, -13, 30, .7), (85, -56, 24, -.32)]:
        outline = [polar(k*tau/7+tilt, r*W.rnd(.90, 1.12)) for k in range(7)]
        W.rings("Plum pebble", [[V((x+r*.1*h, y, r*h))+V((p.x, .78*p.y, 0))*w
                                for p in outline] for w, h in [(.96, 0), (1, .24), (.75, .85), (.49, 1)]],
                "89799c", 2.2, "rock")


# 叶柄、叶腰和叶缘的三段涂色。花瓣与叶片共享有厚度的折面和叶脉凹槽。
JADE = ("034344", "05736c", "159383", "38c2a6")
DEEP = ("072f39", "045551", "067269", "209987")
LIME = ("063940", "056054", "20a46e", "84d548", "baf050")
BUD = ("054439", "178f65", "54dca6")
PETAL = ("078d93", "00f5dc", "1998d4", "6550e2", "9462ed", "aa80fa")
GOLD = ("42550d", "90ad1c", "c1eb23", "dbf858")


def blade(path, w, colors=JADE, *, roll=0, side=None, name="Spear leaf", lobes=False, plump=1):
    """贝塞尔弧线决定叶尖指向与下垂。卷蕨两侧叶裂和中脉在同一闭合面上。"""
    p, b, c, q = [V(v) for v in path]
    if side is None:
        side = Z.cross(q-p).normalized()
    # 横截面依次经过左卷边、脉沟、右卷边和叶背。
    cross = [(-1, -.085, .9), (-.96, .015, 1.21), (-.64, .20, .94), (-.36, .278, 1.01),
             (-.096, .294, 1.07), (0, .195, .59), (.096, .294, 1.01), (.36, .26, .95),
             (.64, .20, .89), (.96, .015, 1.16), (1, -.085, .82), (.91, -.186, .68),
             (.40, -.295, .66), (0, -.322, .78), (-.4, -.295, .64), (-.91, -.186, .74)]
    steps = [(0, .16), (.14, .56), (.32, .92), (.50, 1), (.64, .91), (.78, .68),
             (.91, .35), (.98, .158), (1, .046)]
    if lobes:
        steps = [(0, .15), (.15, .55), (.255, .9), (.297, .98), (.33, .98), (.36, .92),
                 (.372, .74), (.442, 1.0), (.474, 1.06), (.51, 1.05), (.53, .98), (.541, .72),
                 (.61, .92), (.652, .95), (.681, .91), (.696, .80), (.706, .59), (.77, .66),
                 (.88, .49), (.98, .17), (1, .04)]
    rows = []
    for t, width in steps:
        s = 1-t
        center = s**3*p + 3*s*s*t*b + 3*s*t*t*c + t**3*q
        d = (s*s*(b-p) + 2*s*t*(c-b) + t*t*(q-c)).normalized()
        h = (side - d*d.dot(side)).normalized()
        h = h*cos(roll) + d.cross(h)*sin(roll)
        normal = d.cross(h)
        row = []
        for x, y, tone in cross:
            lift = .035 * sin(t*6.2 + .3)*x
            pos = center + w*width*(x*h + (y*plump+lift)*normal)
            f = t + (.055 if colors == PETAL else .096)*abs(x)
            shade = ramp(colors, f) * tone
            if y > 0 and abs(x) == .96:
                shade = shade.lerp(rgb("c4fff1" if colors != PETAL else "f4caff"), .21)
            if name == "Spear leaf" and y > .15:
                # 次脉与叶片共用顶点，向两边和叶尖斜展。
                vein = max(0, 1 - abs(t-.45-.35*abs(x))*8)
                shade = shade.lerp(rgb("88ffd0"), .19*vein)
            row.append((pos, shade))
        rows.append(row)
    return loft(name, rows, "blade")


def rosette(start, leaves):
    for x, y, z, height, w, roll, colors in leaves:
        end = V((x, y, z))
        base = V(start)
        b = base.lerp(end, .21) + Z*(height*.66)
        c = base.lerp(end, .78) + Z*(height*.96)
        blade([base, b, c, end], w, colors, roll=roll)


def lantern(center, scale):
    center = V(center)
    # 果灯的六条橙色深沟收向尖端，中间的金黄色凸瓣透光。
    shape = [(-69, 1.5, "ffdf4c"), (-63, 8, "ffed57"), (-50, 16, "ffea37"),
             (-32, 40, "ffd320"), (-10, 55, "ffb708"), (12, 56, "ff9704"),
             (32, 49, "ff8b00"), (48, 35, "dc6202"), (61, 18, "a04200")]
    def lobes(i, a, z, r, paint):
        k = (.5 + .5*cos(a*6 + .1))**1.4
        col = paint.lerp(rgb("d94a00"), k*.86)
        if i in (2, 3, 4, 5):
            col = col.lerp(rgb("ffff8a"), (1-k)*max(0, -sin(a))**4)
        return polar(a, r*scale*(1-.118*k), z*scale), col
    fruit = profile("Golden heart", center, shape, 30, style="sun", deform=lobes)
    lights.append((fruit, scale*42, V((186, 94, 4))))
    for j in range(5):
        a = tau*j/5 - pi/2 + .067
        path = [center + scale*polar(a, r, z) for r, z in [(3, 54), (22, 81), (67, 43), (73, 3)]]
        blade(path, 26*scale, ("07504a", "138676", "1c9783", "228970"), name="Hanging sepal")


def lantern_bloom():
    rosette((-32, 4, 3), [
        (-106, 84, 134, 85, 43, -.30, LIME), (85, 101, 59, 115, 47, .26, DEEP),
        (-62, -68, 14, 40, 48, -.2, DEEP), (-25, 93, 36, 46, 52, .12, JADE),
        (-170, 20, 40, 132, 58, -.40, JADE), (146, 21, 18, 63, 52, .36, LIME),
        (-160, -62, 46, 99, 59, -.53, LIME), (38, -102, 16, 72, 53, .23, LIME)])
    hues = ("063536", "07675f", "19b6a6", "5fe375", "b8fe42", "65ae25")
    tendril("Tall crook", [(-28, 4, 0, 25), (-29, 4, 14, 29), (-30, 5, 97, 27),
            (-22, 5, 173, 22), (-5, 4, 225, 19), (32, 3, 266, 16), (77, 3, 279, 15),
            (117, 3, 267, 15), (134, 3, 243, 16), (129, 3, 213, 17)], hues, 12, 3, flat=.022)
    tendril("Low crook", [(-23, -12, 13, 15), (-17, -26, 67, 13), (-1, -32, 112, 10),
            (22, -37, 136, 9), (48, -42, 133, 8), (60, -44, 120, 8), (60, -44, 102, 9)],
            hues, 10, 3)
    lantern((129, 3, 156), 1)
    lantern((60, -44, 75), .52)


def shelf(p, r, turn, lean):
    """同一菌托由根部放射的奶油色褶片、粉色翻边和紫色隆起组成。"""
    # 后侧收窄并向岩壁延伸，前半圈的唇线起伏更明显。
    sections = [
        (-.57, .13, "d9aa78"), (-.51, .24, "f4c492"), (-.325, .49, "ffdda8"),
        (-.185, .72, "ffefd0"), (-.117, .9, "c49084"),
        (-.094, .97, "96588e"), (-.034, 1, "d78bcc"), (.03, .99, "ffc4e2"),
        (.069, .938, "ffe2ef"), (.081, .867, "edb9ed"), (.065, .816, "bc79dc"),
        (.096, .70, "8b56cf"), (.155, .55, "6444be"), (.288, .384, "5543bd"),
        (.366, .214, "6054da"), (.38, .085, "7865eb")]
    def shape(i, a, z, u, c):
        ripple = .135*sin(3*a-.65) + .06*cos(4*a+1.78) + .081*cos(a+1)
        if i < 5:
            fold = cos(16*a)
            z += fold * .022
            c *= 1.02 + .21*fold
        if i > 9:
            z += .024*cos(8*a)*u
            c *= .99 + .064*cos(8*a) + .043*sin(5*a)
        w = u*(1 + .028*sin(3*a+.25) + .014*sin(5*a+.9))
        x = w*cos(a) + lean*max(0, -z-.09)
        y = (.73 if sin(a) < 0 else .62)*w*sin(a) + .43*max(0, -z)
        return V((x, y, z+ripple*u**1.57))*r, c
    profile("Fluted bracket", p, sections, 32, rz(turn) @ rx(.027) @ ry(-.115), deform=shape)


def violet_shelf():
    W.boulder((-96, 54, 0), 55, 59, 168, -.29, "6c739a", -.42)
    W.boulder((-128, -2, 0), 52, 52, 104, .52, "696f99", -.41)
    W.boulder((-28, 41, 0), 78, 55, 119, .1, "555e84", -.19)
    W.boulder((-144, -33, 0), 33, 31, 63, -.46, "7077a4", -.47)
    W.boulder((-60, 94, 0), 37, 32, 79, -.75, "65648d", -.56)
    # 小片团苔沿石缝成串生长，压入裂隙。
    for p, size in [((-146, -36, 81), 21), ((-98, 15, 132), 21), ((-66, -40, 18), 26),
                    ((-59, 105, 72), 20)]:
        for j, (u, v, z, f) in enumerate([(-.85, .17, -.28, .52), (-.44, -.06, .29, .7),
                (.1, -.25, .1, .75), (.66, .18, .5, .65), (1, -.11, -.22, .48)]):
            q = V(p) + size*V((u, v, z))
            q.z = max(q.z, size*f*1.11)
            c = ["799521", "91b71d", "8bb526", "78a524", "659221"][j]
            W.bulb(q, size*f*V((1, 1.1, 1.04)), c, ry(.37), 7, name="Chartreuse moss")
    shelf((49, 26, 202), 138, -.16, -.76)
    shelf((-40, -52, 132), 99, .19, -.21)
    shelf((84, 19, 107), 86, -.18, -.8)
    shelf((17, -61, 57), 70, .17, -.48)


def fiddlehead(side, x, z, s):
    # 向内逐渐缩小螺距和截面，末端圆收。两株卷向相反，保留卷心空隙。
    y = 9 if side == 1 else -14
    path = [(6, y, 0, 17), (6, y, 8, 21), (3, y, 57, 22), (-13, y, 88, 24)] if side == 1 else [
        (17, y, 0, 10), (18, y, 8, 14), (36, y, 40, 16), (79, y, 66, 16)]
    for j in range(26):
        t = j/25
        a = -2.24 - 11.26*t
        r = 88*(1-t)**1.23 + 6
        w = (4.4+.229*r) if j != 25 else 3.7
        path.append((x+side*s*r*cos(a), y-7*t, z+s*r*sin(a), s*w))
    hues = ("02423f", "0a8865", "5cd853", "8eee58", "32b448", "55d54d", "8bf459", "4bd248")
    tendril("Scroll frond", path, hues, 12, 2, flat=.11, base=True, style="metal")


def curl_fern():
    fiddlehead(1, -17, 186, 1)
    fiddlehead(-1, 93, 136, .59)
    for q, b, c, w, angle, colors, cuts in [
        ((-138, 89, 29), (-30, 26, 89), (-76, 94, 99), 51, -.13, DEEP, True),
        ((126, 85, 30), (39, 42, 59), (102, 73, 87), 43, .21, JADE, True),
        ((-192, -43, 107), (-8, -16, 69), (-119, -45, 158), 56, -.57, LIME, True),
        ((-179, -67, 12), (-20, -19, 92), (-147, -37, 68), 70, -.24, LIME, True),
        ((194, 0, 18), (33, 1, 70), (155, 4, 116), 55, .65, LIME, True),
        ((93, -77, 10), (36, -22, 44), (78, -43, 61), 39, .26, BUD, False)]:
        blade([(7, -4, 3), b, c, q], w, colors, roll=angle, lobes=cuts, name="Pinnate blade")


def star_bloom():
    rosette((-9, 3, 5), [
        (-70, 113, 14, 44, 48, -.13, DEEP), (70, 85, 18, 51, 48, .24, DEEP),
        (-170, 91, 75, 79, 59, -.38, JADE), (-28, 151, 107, 83, 55, -.17, DEEP),
        (138, 111, 149, 34, 52, .4, JADE), (192, 10, 28, 46, 52, .45, DEEP),
        (-179, -70, 23, 45, 63, -.34, JADE), (130, -87, 23, 64, 64, .49, JADE),
        (-59, -140, 21, 46, 58, -.11, JADE)])
    base = V((-22, -15, 123))
    N = V((0, -.68, .734))
    tendril("Flower axis", [(-11, 5, 0, 26), (-11, 5, 6, 30), (-9, 12, 64, 22),
             (-20, 2, 101, 32), (*base, 34)], DEEP, 13, base=True)
    # 两片直立，侧瓣外展，一片向前翻下。沿花冠的法向抬起瓣肩。
    for a, b, c, w, bank in [(-131, 91, 109, 65, .04), (74, 108, 132, 63, -.07),
                              (144, -15, 11, 55, .1), (-138, -32, -37, 56, -.11),
                              (18, -112, -72, 52, .03)]:
        d = V((a, b, c))
        p = base + d*.18 + 46*N
        q = base + d*.72 + 35*N
        blade((base-6*N, p, q, base+d), .92*w, PETAL, side=N.cross(d).normalized(), roll=bank,
              name="Aurora petal", plump=1.17)
        # 花萼从花茎背侧承接每瓣，斜后方也能看到瓣基的过渡。
        blade((base-42*N, base-47*N+.21*d, base-20*N+.39*d, base-6*N+.51*d),
              23, DEEP, side=d.cross(N).normalized(), name="Calyx")
    for x, y, z, size in [(-30, -54, 57, .91), (1, -49, 82, 1), (32, -56, 51, .91)]:
        d = V((x, y, z))
        tendril("Filament", [(*base, 7), (*(base+.52*d-4*X), 5), (*(base+d), 5)],
                ("025653", "00b196", "88f3ad"), 8)
        rot = ry(.014*x) @ rx(.22)
        sections = [(-22, 4, "1fe5b2"), (-17, 12, "20d79a"), (-8, 16, "46ff9b"),
                    (7, 15, "8effae"), (16, 10, "d5ffcc"), (21, 4, "fffde7"), (22, 1, "ffffff")]
        pearl = profile("Luminous pollen", base+d, [(h*size, r*size, col) for h, r, col in sections],
                        12, rot, "blue")
        lights.append((pearl, 34, V((0, 90, 72))))
    tendril("Bud shoot", [(7, 9, 18, 17), (77, 12, 31, 11), (126, 14, 55, 9), (147, 18, 90, 7)],
            ("09433d", "16845d", "4eb15c"), 9)
    bud = V((143, 17, 76))
    rot = ry(.415)
    profile("Unopened flower", bud, [(2, 13, "056160"), (23, 32, "3169b3"), (44, 29, "7152d4"),
            (61, 16, "9359ee"), (74, 4, "b887fa")], 14, rot)
    for j in range(4):
        a = -.51*pi + j*pi/2
        blade([bud + rot @ polar(a, r, z) for r, z in [(3, 2), (27, -4), (39, 30), (25, 54)]],
              21, BUD, side=rot @ polar(a+pi/2, 1), name="Bud bract")


def arch_frame(t):
    a = pi*t
    def curve(x):
        return V((-136*cos(x) + 20*sin(x)**3, 5-22*cos(x), 198*sin(x)*(1-.05*cos(x))))
    p = curve(a)
    d = (curve(a+.001) - curve(a-.001)).normalized()
    u = (-Y + d.dot(Y)*d).normalized()
    v = u.cross(d)
    return p, u, v, d, 34+3.5*cos(4*a)+3*sin(7*a+.5)


def briar_trunk():
    rows = []
    steps = [0, .006, .022, .048, .078, .111, .144] + [.18+.032*i for i in range(21)]
    steps += [1-t for t in reversed(steps[:7])]
    for t in steps:
        p, u, v, d, r = arch_frame(t)
        h = min(t, 1-t)
        row = []
        for j in range(35):
            a = tau*j/35
            twist = .78*sin(7*t-.8) + .23*sin(17*t)
            flute = cos(5*a+twist)
            toe = (.5 + .5*cos(5*a+(.12 if t < .5 else 1.06)))**.93
            flare = max(0, 1-11*h)
            root = flare**1.1 * (5 + toe*(34 + 11*sin(3*a+.6)))
            radius = r*(1+.071*flute+.038*sin(9*a+twist)) + root
            if h < .023:
                radius *= .943 if h < .003 else 1.01
            point = p + radius*(u*cos(a)+v*sin(a))
            if h < .08:
                point.z = max(0, point.z + 23*flare**2*max(0, 1-toe*1.45))
            paint = ramp(("3f233d", "643958", "9c617f"), .5+.38*flute+.18*sin(11*a+twist))
            row.append((point, paint*(.82+.18*sin(t*pi)**.4)))
        rows.append(row)
    # 根趾之间拱起，底部在同一圈小截面收拢，避免用非共面的多边形直接封底。
    for k in (0, -1):
        p, u, v, d, r = arch_frame(0 if k == 0 else 1)
        lower = [(p+19*(u*cos(a)+v*sin(a))+Z*4, "391f3b") for a in (tau*j/35 for j in range(35))]
        if k == 0:
            rows.insert(0, lower)
        else:
            rows.append(lower)
    loft("Rooted brier", rows)


def thorn_arch():
    briar_trunk()
    for t, a, lean, scale in [(.126, 1.05, 1, .79), (.348, 1.27, 1.72, 1),
                              (.611, 1.84, -1.73, .94), (.77, .90, -1.4, .95)]:
        p, u, v, d, r = arch_frame(t)
        axis = u*cos(a) + v*sin(a)
        rot = axis.to_track_quat("Z", "Y").to_matrix()
        profile("Thorn collar", p+axis*(r-5), [(z*scale, rad*scale, c) for z, rad, c in [
                (-16, 29, "522d4a"), (1, 33, "794666"), (10, 28, "9b657e"),
                (13, 23, "6d3d5f"), (14, 16, "4e2b47")]], 15, rot)
        path = [(*(p+axis*(r+z*scale)+lean*d*b*scale), w*scale) for z, b, w in
                [(2, 0, 13), (9, 0, 20), (24, 0, 18), (39, 4, 12), (51, 12, 6), (56, 17, 2)]]
        tendril("Curved ivory", path, ("a97459", "eac497", "ffedc6", "fff5db"), 12, style="metal")
    wrap = []
    for i in range(43):
        t = .068+.665*i/42
        p, u, v, d, r = arch_frame(t)
        a = 2.95*cos(8.6*(t-.369))
        w = min(1, i*.6, (42-i)*.5)
        wrap.append((*(p+(u*cos(a)+v*sin(a))*r*(.69+.39*w)), 5+6*w))
    tendril("Living twine", wrap, ("57980a", "c4de24", "709f11", "c6eb28", "71aa12"), 10, 2)
    for t, ends in [(.252, [(-185, -11, 146), (-159, 12, 216)]),
                    (.861, [(221, 15, 62), (213, 45, 111)]), (.759, [(39, -18, 65)])]:
        p, u, v, d, r = arch_frame(t)
        for end in ends:
            diff = V(end)-p
            blade((p, p+.25*diff+21*Z, p+.73*diff+24*Z, V(end)), 25, ("1a5824", "679b1d", "a4d838"),
                  side=(-Y).cross(diff).normalized(), name="Wild shoot")


def cavity(o, first):
    """内腔保留成一组，便于在源文件里选中上色，也供回读时检查穿插。"""
    group = o.vertex_groups.new(name="Cavity")
    group.add(list(range(first, len(o.data.vertices))), 1, "REPLACE")


def puff(center, r, rot, pearls):
    # 外壳、翻唇和内腔连续封闭，内壁沿深度过渡到暗橄榄色。
    sections = [(-.99, .30, "627111"), (-.89, .54, "879121"), (-.67, .76, "b4c031"),
                (-.34, .927, "c8d93f"), (-.06, 1, "d6e542"), (.22, .952, "dbeb53"),
                (.48, .84, "e1ee68"), (.68, .65, "e5f064"), (.755, .517, "e4d84b"),
                (.82, .51, "eada34"), (.965, .448, "ffed50"), (1, .407, "ffff94"),
                (1, .333, "fff784"), (.963, .29, "e5c942"), (.859, .288, "ad8a12"),
                (.73, .31, "816e0b"), (.57, .40, "6e6510"), (.42, .43, "46450a"),
                (.24, .32, "272b0b"), (.19, .15, "1e1f09")]
    def shell(i, a, z, u, c):
        stripe = cos(7*a-.42)
        k = .009 + (.019 if 7 <= i <= 14 else 0)
        w = u*(1+k*stripe+.017*cos(3*a+.21))
        return polar(a, r*w, r*(z+.014*sin(a*4+.7))), c*(.99+.033*stripe)
    cavity(profile("Hollow spore case", center, sections, 21, rot, deform=shell), 13*21)
    for a, z, size in pearls:
        w = sqrt(1-z*z)*.975
        axis = polar(a, w, z).normalized()
        seat = V(center) + rot @ polar(a, (w-.036)*r, r*z)
        rho = r*size
        profile("Resin bead", seat, [(h*rho, rad*rho, c) for h, rad, c in [
            (-.44, .59, "b69c26"), (.06, .99, "f8db40"), (.53, .91, "ffee57"),
            (.82, .63, "ffff82"), (.93, .31, "fffeb0")]], 10, rot @ axis.to_track_quat("Z", "Y").to_matrix(),
            "metal")


def puff_pods():
    rosette((-3, 0, 8), [
        (-127, 99, 60, 53, 40, -.27, JADE), (128, 78, 52, 48, 50, .32, JADE),
        (-186, 8, 78, 52, 46, -.29, JADE), (186, -8, 23, 39, 48, .34, JADE),
        (-158, -73, 11, 61, 49, -.39, DEEP), (-89, -120, 11, 36, 38, -.18, JADE),
        (82, -122, 10, 50, 52, .25, JADE)])
    puff((-23, 53, 116), 106, ry(.29) @ rx(.116), [
        (-2.87, .1, .169), (-2.32, .11, .105), (-2.05, .55, .143), (-1.22, .51, .099),
        (-2.99, .6, .142), (.11, .43, .115), (1.21, .67, .108), (2.3, .55, .107),
        (1.82, -.01, .124), (1.09, -.44, .102), (.72, .24, .14)])
    puff((82, -32, 83), 73, ry(.24) @ rx(.27), [
        (-2.24, .46, .185), (-1.29, .06, .176), (-.36, .41, .158), (-.94, -.64, .103), (1.4, .49, .138)])
    puff((-39, -80, 69), 62, ry(-.18) @ rx(.16), [
        (-2.14, .22, .155), (-.87, .40, .156), (-.2, -.06, .116), (2.6, .28, .146)])


def ruby(center, r, rot, tint):
    # 果顶内收，五角果萼的金色叶尖沿果体的球面下弯。
    sections = [(-.967, .22, "811532"), (-.84, .55, "ac1635"), (-.57, .825, "d52643"),
                (-.28, .964, "ea2241"), (.016, 1, "fa354a"), (.31, .946, "ff4351"),
                (.59, .819, "ff5861"), (.8, .583, "ff6374"), (.883, .372, "f23c54"),
                (.85, .219, "bf1934"), (.80, .115, "9c1830")]
    def globe(i, a, z, u, c):
        k = cos(5*a+.5*z)
        return polar(a, r*u*(1+.021*k), r*(z+.018*k)), c*(1+.035*k)*tint
    profile("Ruby berry", center, sections, 15, rot, "metal", globe)
    def sepals(i, a, z, u, c):
        tip = (.5+.5*cos(5*a+.11))**.70
        w = u*(.52+.51*tip)
        return polar(a, r*w, r*(z-.37*w*w+.039*tip)), c*(.85+.19*tip)
    profile("Star calyx", center, [(.797, .195, "963616"), (.893, .492, "bf5817"),
            (.992, .53, "e78c1c"), (1.06, .428, "ffd249"), (1.075, .275, "ffc439"),
            (1.01, .139, "b36717")], 25, rot, deform=sepals)


def ruby_berries():
    rosette((-5, 0, 7), [
        (-142, 95, 178, 38, 52, -.63, JADE), (-23, 137, 139, 59, 47, .13, DEEP),
        (170, 87, 157, 43, 52, .61, JADE), (206, 27, 52, 69, 56, .53, DEEP),
        (-207, 6, 58, 78, 58, -.52, JADE), (-154, -82, 18, 69, 54, -.29, DEEP),
        (150, -96, 24, 84, 72, .36, JADE), (-41, -141, 16, 48, 67, -.11, JADE)])
    stem = ("193612", "728e12", "a3bd23", "648311")
    tendril("Rhizome", [(-6, 0, 0, 27), (-6, 0, 8, 33), (-6, 0, 29, 28),
             (-6, 0, 50, 17)], stem, 12, base=True)
    for x, y, z, r, tilt, face, f in [(-55, 60, 165, 29, -.33, .54, .95),
             (30, 19, 184, 53, .24, .45, 1), (89, -10, 123, 34, .48, .76, .99),
             (-72, -43, 104, 49, -.53, .77, .97), (-3, -85, 89, 28, .23, .87, 1)]:
        p = V((x, y, z))
        start = V((-6+.09*x, .115*y, 22+.02*z))
        bend = V((-.08*x, -.06*y, 11))
        tendril("Berry stalk", [(*start, 12), (*(p*.54+bend), 11),
                (*(p*.84+Z*8), 8), (*p, 5)], stem, 9, 3)
        ruby(p, r, ry(tilt) @ rx(face) @ rz(x*.013), f)


def pitcher(center, s, side):
    # offset 指截面向外偏移的距离。四道起棱沿瓶肚旋至口沿，腔内保留深色底。
    center = V(center)
    sections = [
        (0, 19, 0, "204621"), (12, 31, 3, "315b19"), (43, 50, 13, "639719"),
        (74, 57, 22, "91c322"), (102, 54, 27, "a8d930"), (130, 45, 32, "95c120"),
        (161, 43, 40, "7dad15"), (184, 51, 45, "79a522"), (202, 61, 47, "588423"),
        (214, 59, 47, "69396c"), (215, 48, 47, "62215b"), (192, 44, 45, "48174e"),
        (166, 34, 40, "360f42"), (146, 31, 37, "260e35"), (126, 28, 32, "1d0d27"),
        (111, 16, 29, "1d0f23")]
    def point(a, z, r, offset):
        tilt = .10*max(0, (z-120)/90)
        return center + s*V((side*offset + r*cos(a), r*sin(a),
                             z+tilt*r*(1.15*sin(a)-side*cos(a))))
    rows = []
    for i, (z, r, off, color) in enumerate(sections):
        row = []
        for j in range(24):
            a = tau*j/24
            furrow = (.5+.5*cos(4*a+side*(z*.013+.51)))**6
            depth = furrow*(1 if i < 8 else .07)
            p = point(a, z, r*(1-.098*depth+.014*sin(3*a)), off)
            row.append((p, rgb(color)*(1-.29*depth+.06*cos(4*a+.76+z*.009))))
        rows.append(row)
    cavity(loft("Fluted pitcher", rows), 11*24)
    # 独立湿润的卷边，截面包过内外两壁。
    rows = []
    for z, r, c in [(196, 55, "732654"), (196, 67, "a5296b"), (201, 73, "dc408d"),
                    (209, 75, "e9569d"), (219, 73, "ff6eba"), (225, 67, "fc7bbd"),
                    (226, 57, "f271b4"), (222, 51, "cb418f"), (216, 48, "a33475"),
                    (205, 49, "792363"), (199, 53, "6d1855")]:
        row = []
        for j in range(30):
            a = tau*j/30
            crimp = cos(10*a)
            row.append((point(a, z+.57*crimp, r+.73*crimp, 47), rgb(c)*(.97+.061*crimp)))
        rows.append(row)
    loft("Rose peristome", rows, "metal", closed=True)
    p = center + s*V((side*91, 32, 212))
    leaf = [p + s*V((x*side, y, z)) for x, y, z in [(0, 0, 0), (17, -1, 67),
            (-55, -17, 101), (-100, -29, 68)]]
    blade(leaf, 43*s, GOLD, roll=-side*.58, name="Trap lid", plump=1.25)


def twin_pitchers():
    rosette((-9, 3, 5), [
        (-124, 72, 40, 69, 53, -.25, DEEP), (122, 96, 65, 54, 51, .16, DEEP),
        (177, 18, 32, 80, 58, .46, JADE), (-176, -27, 12, 62, 56, -.53, JADE),
        (-86, -102, 10, 57, 45, -.18, JADE), (116, -99, 8, 73, 66, .32, JADE)])
    pitcher((-11, 15, 0), 1, 1)
    pitcher((-61, -27, 0), .72, -1)


def make(i):
    W.setup(i, pack.code(i))
    paints.clear()
    lights.clear()
    # 让发光层保留涂装的明暗。色值为线性 RGB，能量和呼吸交给布景视图。
    W.mats.update(gills=W.mat("Gill", .44, .27, fire=(.001, .22, .19)))
    glow = (.041, .262, .133) if pack.code(i) == "plant_star_bloom" else (.002, .009, .076)
    for key, dst in [("blue", glow), ("sun", (.46, .102, .001))]:
        node = next(n for n in W.mats[key].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        node.inputs["Emission Color"].default_value = (*dst, 1)
    # Polished 在植物上表示果皮、树脂、捕虫唇和具有蜡质光泽的卷芽或尖刺。
    wet = next(n for n in W.mats["metal"].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    wet.inputs["Metallic"].default_value = .04
    if pack.code(i) in ("plant_curl_fern", "plant_thorn_arch"):
        wet.inputs["Roughness"].default_value = .48
        wet.inputs["Specular IOR Level"].default_value = .31
    for key, roughness in [("matte", .55), ("blue", .47)]:
        shader = next(n for n in W.mats[key].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        shader.inputs["Roughness"].default_value = roughness
        shader.inputs["Specular IOR Level"].default_value = .30
    globals()[pack.items[i - 1][0]]()
    W.finish(i, pack)


if __name__ == "__main__":
    for index in [int(n) for n in sys.argv[sys.argv.index("--")+1:]] or range(1, len(pack.items)+1):
        make(index)
