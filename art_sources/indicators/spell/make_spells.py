"""方座法术棋子。Blender 工厂后台执行，形体单位为设计像素（厘米）。"""
import sys
from math import cos, sin, tau, pi, radians, sqrt
from pathlib import Path
from types import SimpleNamespace

import bpy
import bmesh
from mathutils.bvhtree import BVHTree

if not bpy.app.background or bpy.data.filepath:
    raise RuntimeError('请使用 Blender 后台工厂进程')

src = Path(__file__).resolve().parent
out = src.parents[2] / 'assets/props/indicators/spell'
sys.path.insert(0, str(src.parents[1] / 'woodland'))
import build as W
from build import V, I, Z, rx, ry, rz, polar, box, prism, rings, turn, disk, sweep, bulb

BRASS, GOLD, EDGE = 'b95c29', 'efa234', 'ffdf78'
INK, NIGHT, WINE = '1b1327', '24203d', 'bd2846'
PAPER, ICE = 'ffe7ab', '88ffeb'
FRONT = rx(pi / 2)


def rgb(c):
    return V(tuple(bytes.fromhex(c)))


def tint(o, k, p, t, n, c, j):
    """逐部件刷明暗。光源颜色留在棋子上，游戏无需为小型道具加灯。"""
    if k == 'gold':
        c = c * (.87 + .20*t) + V((20, 10, -8))*max(0, n.z)
    elif k == 'gem':
        c = rgb('35215d').lerp(c, .68 + .46*t)
    elif k == 'stone':
        c *= .91 + .15*t + .038*cos(p.x*2.1 + p.z*1.2)
    if 'gradient' in o:
        start, end = o['gradient']
        c = rgb(start).lerp(rgb(end), t**.72)
    if o.name.startswith('Beryl'):
        # 晶棱和折射带用不同颜色的笔触，暗底留出对比。
        c = c.lerp(rgb('1552cd'), max(0, .42-.62*t))
        c = c.lerp(rgb('94fff1'), .27 if j%6 == 1 else .0)
    if o.name.startswith('Living flame'):
        c = c.lerp(rgb('9b0226'), (.09+.27*max(0, n.x))*t)
    if o.name == 'Sun':
        c = c.lerp(rgb('ffcd48'), .65*t*t)
    if k in ('sun', 'coal', 'heart'):
        return c
    for center, radius, glow in lamps:
        to_light = V(center) - p
        falloff = max(0, 1-to_light.length/radius)**1.7
        c += rgb(glow)*falloff*(.32 + .64*max(0, n.dot(to_light.normalized())))
    return c


def facet(k, c, n, bevel):
    # 金属留暖色亮边，晶面交替冷暖色，压低背光面。
    if k == 'gem':
        c = c*(.87+.34*n.z-.50*n.x+.22*sin(n.y*7+n.z*4))
        return c.lerp(rgb('d9ffff'), .45 if bevel else .012)
    c = c*(.95 + .16*n.z - .13*n.x + .05*n.y)
    return c.lerp(rgb('fff6ab'), .31 if bevel else .0)


def gradient(o, bottom, top):
    o['gradient'] = (bottom, top)
    return o


def ring(p, radius, width, depth, color=GOLD, k='gold', m=I, n=32, b=.12, name='Binding'):
    r, d = radius-width, depth/2
    return turn(name, p, [(-d, r), (-d, radius), (d, radius), (d, r)], color, n, m, b, k, True)


def dot(p, r, c=GOLD, m=I, k='gold', name='Boss'):
    return turn(name, p, [(-r*.32, r), (r*.19, r), (r*.53, r*.73)], c, 10, m, r*.1, k)


def jewel(p, r, h, color, m=I, k='gem', n=6, name='Cabochon'):
    return turn(name, p, [(-.29*h, .72*r), (0, r), (.68*h, .76*r), (h, .34*r)],
                color, n, m, .045*r, k, phase=pi/n)


def star(p, w, h, depth, c, m=I, k='gold', inner=.27, name='Twinkle'):
    contour = [(w*cos(a)*f, h*sin(a)*f) for j in range(8)
               for a in [j*pi/4] for f in [inner*sqrt(2) if j % 2 else 1]]
    return prism(name, p, contour, depth, c, .06*min(w, h), m, k)


def corner_square(name, side, cut, z, height, c, b, k='matte'):
    s = side/2
    if cut == 0:
        return box(name, (0, 0, z + height/2), (side, side, height), c, b, I, k)
    e = s-cut
    xy = [(-e, -s), (e, -s), (s, -e), (s, e), (e, s), (-e, s), (-s, e), (-s, -e)]
    return prism(name, (0, 0, z + height/2), xy, height, c, b, I, k)


def dais(cut, surface, stone, gem):
    # 直边保留 42 厘米占位。每个角有嵌钉，前沿有一枚菱形扣。
    corner_square('Foot', 41.3, cut, 0, 2.4, INK, .69)
    corner_square('Cast rim', 42, cut, 1.24, 2.3, BRASS, .79, 'gold')
    corner_square('Enamel', 41.65, cut, 2.7, 3.65, stone, .82)
    corner_square('Rolled lip', 41.97, cut, 5.54, 1.74, GOLD, .59, 'gold')
    corner_square('Rebate', 39.42, .92*cut, 6.6, 1.16, INK, .44)
    corner_square('Inlay', 37.16, .9*cut, 7.04, 1.05, surface, .39)
    for j in range(4):
        a = j*pi/2
        m = rz(a)
        d = 16.45 - .34*cut
        p = m@V((d, d, 7.91))
        cap = m@rz(pi/4)
        box('Corner ferrule', p, (6.25, 5.24, 1.71), GOLD, .57, cap, 'gold')
        dot(p+Z*.91, 1.76, BRASS)
        jewel(p+Z*1.28, 1.24, .74, gem, n=4)
        q = m@V((0, -20.15, 4.44))
        face = m@FRONT@rz(pi/4)
        box('Apron clasp', q, (4.51, 4.51, 1.1), GOLD, .29, face, 'gold')
        box('Clasp inset', q+m@V((0, -.56, 0)), (2.52, 2.52, .46), gem, .2, face, 'gem')


def book():
    """浮空的开本。以同一条书口曲线卷出封皮、书芯和翘起的纸页。"""
    dais(0, '352163', '57245b', '12dcc8')
    ring((0, 0, 8.16), 15.8, 1.15, .59, 'c08036')
    ring((0, 0, 8.39), 12.45, .64, .49, '5efeda', 'rune')
    for j in range(4):
        a = pi*j/2
        star(polar(a, 15.17, 8.55), 3.55, 2.5, .64, EDGE, rz(a))
    # 背部抬起，书脊略向左倾。负 Y 为读者方向。
    m = rz(-.14)@rx(.39)
    def pos(x, y, z):
        return V((.5, -1.8, 17.6)) + m@V((x, y, z))

    def page(s, label, w, d, z, height, curve, tail, taper, c, b, k='matte'):
        path = []
        for u in (0, .09, .24, .44, .64, .86, 1):
            h = z + 4*curve*u*(1-u) + tail*u
            x = s*(.08+w*u)
            path.append([pos(x, y*d, h+v*height*(1-taper*u))
                         for y, v in [(-1, 0), (1, 0), (1, 1), (-1, 1)]])
        return rings(label, path, c, b, k)

    for s in (-1, 1):
        page(s, 'Aubergine cover', 18.08, 12.72, 0, 2.2, .79, 2.08, 0, '952d4f', .36)
        page(s, 'Gilt flyleaf', 17.67, 12.23, 2, .64, .94, 2.06, 0, GOLD, .17, 'gold')
        page(s, 'Vellum', 16.51, 11.32, 2.36, 2.54, 1.25, 2.21, .22, 'e49e54', .29)
        page(s, 'Gilt edge', 16.69, 11.57, 4.6, .38, 1.29, 2.15, .11, '995039', .09)
        page(s, 'Leaf stack', 16.53, 11.39, 4.88, 1.19, 1.27, 2.21, .1, PAPER, .19)
        page(s, 'Lifting page', 16.61, 11.67, 5.61, .48, 1.61, 3.22, .06, 'd7883c', .08)
        page(s, 'Illuminated page', 16, 11.58, 5.97, .56, 1.95, 3.9, 0, 'ffedba', .09)
        for y in (-10.83, 10.83):
            box('Book corner', pos(16.44*s, y, 3.14), (3.81, 4.34, 3.02), GOLD, .38, m@ry(-.09*s), 'gold')
        # 金红色的章首与墨迹贴着页弧走向。
        def on_leaf(x, y):
            u = (x-.08)/16
            return pos(x*s, y, 6.55 + 7.8*u*(1-u) + 3.9*u)

        if s == -1:
            for y, x, length in [(7.9, 2.7, 10.85), (5.16, 2.7, 6.9), (2.61, 2.7, 10.4),
                                 (.2, 3, 9.7), (-3.12, 2.6, 10.2), (-5.66, 5.7, 7.25), (-8.12, 3, 9.8)]:
                sweep('Uncial script', [on_leaf(x+u*length, y) for u in (0, .24, .5, .75, 1)],
                      [.29, .52, .48, .42, .19], WINE if y>7 or y< -7 else '713735', 6, 'matte', 1)
        else:
            for y in (8.1, -7.99):
                sweep('Rubric', [on_leaf(x, y) for x in (3, 6, 8, 10, 13.6)], .4, WINE, 6, 'matte', 1)
            p = on_leaf(8.63, 0)
            plane = m@ry(-.17)
            disk(p, 5.5, .86, '90333f', 16, .14, plane, 'Solstice', 'matte')
            ring(p+plane@Z*.48, 5.32, .6, .25, GOLD, 'gold', plane, 20, .06)
            star(p+plane@Z*.63, 4.79, 6.34, .74, 'ffe283', plane, 'gold')
            jewel(p+plane@Z*1.13, 1.76, 1.3, '42ffed', plane, 'rune', n=5)
    disk(pos(0, 0, 2.03), 2.85, 25.5, '65223c', 12, .36, m@FRONT, 'Spine', 'matte')
    for y in (-11.5, -7.7, 7.7, 11.5):
        disk(pos(0, y, 2.03), 3.04, 1.32, GOLD, 12, .21, m@FRONT, 'Gilt cord', 'gold')
    # 书签末段垂过书脊，蜡封压在书口。
    sections = []
    for x, y, z, a in [(0, 11.74, 6.68, .19), (0, -10.78, 6.69, .14),
                       (0, -12.47, 6.12, .64), (-.3, -13.56, 4.09, 1.37),
                       (-.66, -13.74, 1.21, 1.6), (-1.61, -14.61, -2.28, 1.22)]:
        sections.append([pos(x+dx, y-sin(a)*dz, z+cos(a)*dz)
                         for dx, dz in [(-1.35, -.23), (1.35, -.23), (1.35, .23), (-1.35, .23)]])
    rings('Silk ribbon', sections, 'ed273d', .06)
    dot(pos(-.33, -13.86, 3.66), 1.76, EDGE, m@FRONT)
    for x, y, z, r in [(-11, 13, 17, 1.41), (13, 13, 23, 1.88), (-16, -9, 13, 1.16)]:
        star((x, y, z), r, r*1.7, .64, ICE, rx(.73), 'rune')
    lamps.append(((0, -2, 11), 14.5, '2185b8'))


def shard(p, r, length, m, colors, sides=6):
    """深色根与透亮切面在腰部交替折射。顶端偏心，束腰处切出一圈折光面。"""
    profile = [(.03, .57, 0, 0), (.28, 1, 0, 0), (.66, .94, .03, -.055),
               (.74, .92, .13, -.1), (.91, .42, .21, -.12), (1, .03, .25, -.16)]
    loops = []
    for j, (z, s, dx, dy) in enumerate(profile):
        loop = []
        for i in range(sides):
            a = i*tau/sides - pi/2
            cant = (.045*cos(a+.37) if j in (2, 3) else 0)
            q = polar(a+.06*j, s*r, length*(z+cant)) + V((dx*r, dy*r, 0))
            loop.append(V(p)+m@q)
        loops.append(loop)
    body = rings('Beryl', loops, colors[1], r*.016, 'gem')
    gradient(body, *colors)
    # 折光斑留在大切面上，随主晶体一起倾斜。
    if length > 15:
        q = (loops[2][0]+loops[2][-1])*.5
        star(q-m@V((0, .25, 0)), r*.31, r*.53, r*.113, 'deffff',
             m@rz(-.36)@rx(1.37), 'rune', .25, 'Facet sparkle')


def crystal():
    dais(5.5, '205066', '18354f', 'b4eeff')
    turn('Mortar', (0, 0, 7.83), [(0, 13), (1.27, 15.92), (3.71, 15.2), (4.19, 12.78),
                                (2, 10.85)], NIGHT, 12, I, .27, 'stone')
    ring((0, 0, 10.8), 15.95, 1.59, 1.29, GOLD, 'gold', I, 12, .23)
    ring((0, 0, 12.19), 14.17, 1.13, .87, '2efeff', 'rune', I, 12)
    # 大晶体向后，采光面朝玩家。侧生的小簇在顶视下展开。
    shard((-.9, -2.1, 8.9), 8.53, 31.5, rx(-.41)@ry(.13), ('291692', '6cfff9'))
    shard((-5.4, -.1, 9.1), 4.93, 21, rz(-.19)@ry(-.57), ('50148c', 'a6c6ff'), 5)
    shard((5, -3, 9.1), 4.47, 19.6, rz(-.25)@ry(.6), ('142895', '68fff2'), 5)
    shard((-.6, -7.45, 9.6), 4.44, 11.91, rx(.55)@ry(-.31), ('353093', '48faff'))
    shard((6.61, 6.1, 9.05), 3.97, 15.53, rx(-.54)@ry(.38), ('2721af', 'c088ff'))
    # 两枚半环从正前方扣住晶簇，略向后收尖。
    for s in (-1, 1):
        loops = []
        for j in range(15):
            t = j/14
            a = -pi/2+s*(.12+2.25*t)
            radius = 15.87+2.05*sin(pi*t)
            z = 11.94+1.1*sin(t*pi*2)+11.51*t*t
            loops.append([polar(a, radius+dr*(1-.73*t**5), z+dz*(1-.91*t**5))
                          for dr, dz in [(-.76, -1), (.49, -1.66), (1.06, .64), (.3, 1.76), (-.81, 1.1)]])
        rings('Crescent claw', loops, GOLD, .16, 'gold')
    m = rx(.98)
    p = V((0, -16, 12.26))
    box('Star setting', p, (7.46, 7.46, 1.8), BRASS, .55, m@rz(.785), 'gold')
    star(p+m@Z, 5.91, 6.37, 1.15, EDGE, m)
    jewel(p+m@Z*1.87, 2.18, 1.43, '8aeaff', m, 'rune', 4)
    for x, y, z, r in [(-9, 12, 22, 1.69), (10, -2, 29, 1.3), (14, 11, 18, .94), (-16, -6, 17, 1.29)]:
        turn('Satellite', (x, y, z), [(-r*1.61, .14), (0, r), (r*1.75, .12)],
             '7dfcff', 4, rx(-.38)@ry(.076*x), .053, 'rune')
    lamps.append(((0, -2, 17), 20, '1bb9cf'))


def arc(p, radius, a, span, width, h, c, k, n=12):
    loops = []
    for j in range(n+1):
        t = a+span*j/n
        loops.append([V(p)+polar(t, radius+d*width/2, z*h/2)
                      for d, z in [(-1, -1), (1, -1), (1, 1), (-1, 1)]])
    return rings('Orbit sector', loops, c, min(.19, h*.18), k)


def circle():
    """三重悬浮星盘。中央小太阳、罗盘星芒与轨道绕同一轴布置。"""
    dais(3.7, '291c53', '233667', 'ffc364')
    turn('Dome', (0, 0, 7.99), [(0, 16.8), (2.53, 19.65), (4.3, 19.25), (4.61, 17.5),
                              (3.17, 16.86), (3.17, .35)], '482580', 32, I, .19)
    ring((0, 0, 11.16), 19.69, 1.19, 1.43)
    disk((0, 0, 11.64), 17.79, 1.1, '202166', 40, .24, I, 'Star chart', 'matte')
    # 象限轨道之间留缝，与内层的细环分开。
    for j in range(4):
        a = pi*j/2
        arc((0, 0, 13.64), 16.61, a+.136, pi/2-.272, 3.81, 2.18, GOLD, 'gold')
        arc((0, 0, 14.67), 16.61, a+.19, pi/2-.38, 2.28, .71, '422979', 'matte')
        for i in range(3):
            angle = a+.43+.35*i
            if i == 1:
                box('Rune diamond', polar(angle, 16.56, 15.13), (1.94, 1.94, .5),
                    ICE, .11, rz(angle+.78), 'rune')
            else:
                box('Rune', polar(angle, 16.61, 15.06), (1.73, .85, .43), EDGE, .1, rz(angle), 'gold')
        p = polar(a, 16.57, 13.58)
        box('Compass lug', p, (5.49, 5.49, 3.48), BRASS, .45, rz(a+.785), 'gold')
        jewel(p+Z*1.55, 2.44, 1.68, '62eefa', k='rune', n=4)
    ring((0, 0, 13.3), 13.6, .88, .71, ICE, 'rune')
    ring((0, 0, 13.76), 9.78, .55, .84, 'af92ff', 'gem')
    # 正轴和对角的星芒长短交替。
    for j in range(8):
        a = j*pi/4
        length = 15.74 if j%2 else 12.43
        m = rz(a)
        p = V((0, 0, 14.76))
        xy = [(4.16, -3.32), (length, 0), (4.16, 3.32)]
        prism('Compass ray', p, xy, 1.34, GOLD, .24, m, 'gold')
        prism('Lumen', p+Z*.67, [(5.12, -1.64), (length-2.31, 0), (5.12, 1.64)],
              .37, '5fffe6' if j%2 else EDGE, .082, m, 'rune' if j%2 else 'gold')
    p = V((0, 0, 16.36))
    turn('Astrolabe', p, [(-3.4, 6.41), (-1, 7.61), (1.49, 6.82)], '52276e', 16, I, .31)
    ring(p+Z*1.08, 7.41, 1.83, 1.42)
    ring(p+Z*2.21, 5.93, .87, .93, 'fe9221', 'sun')
    bulb((0, 0, 22.75), (5.76, 5.76, 5.76), 'ff9633', I, 18, 'sun', 'Sun')
    m = rz(.29)@rx(-.62)
    ring((0, 0, 22.92), 8.35, .84, .88, EDGE, 'gold', m, 32)
    for a, r in ((.21, 1.28), (3.55, .9)):
        bulb(V((0, 0, 22.92))+m@polar(a, 7.92), (r, r, r), ICE, I, 8, 'rune', 'Moon')
    star((-1.26, -3.23, 27.39), 2.93, 3.64, .74, 'fff1ae', rx(.63), 'heart')
    lamps.append(((0, 0, 22.56), 15.9, 'ff9324'))


def seal():
    """斜立的石刻。金眼、符结与纸签从正面及桌上都能读出轮廓。"""
    dais(6.7, '284242', '30384c', '47d394')
    corner_square('Foundation', 34, 6, 7.83, 3.46, '617470', .91, 'stone')
    m = rx(.94)
    def pos(x, y, z):
        return V((0, -8.29, 7.33))+m@V((x, y, z))

    contour = [(-12.8, 0), (12.8, 0), (13.8, 18), (11.96, 19.07), (13.81, 20.67),
               (13.37, 25.37), (8.95, 30.66), (5.1, 31.2), (3.3, 33.92),
               (-3.2, 34.7), (-6.73, 31.54), (-8.89, 31.22), (-13.83, 26.11),
               (-13.53, 15.23), (-12.36, 14.31), (-13.68, 12.89)]
    stone = prism('Broken menhir', pos(0, 0, 0), contour, 8.16, '99b5a3', .89, m, 'stone')
    gradient(stone, '3a4750', 'b9cfb3')
    # 第三层深色内龛压住黄铜切口，石头外缘保留缺角。
    shrine = [(-10.9, 4.8), (10.9, 4.8), (10.87, 24.82), (6.52, 29.04),
              (-6.65, 29.04), (-10.9, 25.23)]
    prism('Gilded groove', pos(0, 0, 4.01), shrine, .98, 'dc8a3d', .26, m, 'gold')
    prism('Inner stone', pos(0, .55, 4.62), [(x*.894, y*.935) for x, y in shrine],
          .74, '183a41', .23, m, 'stone')
    eye = [(10.97, .09), (6.15, 3.23), (0, 6.15), (-6.15, 3.23), (-10.97, .09),
           (-6.02, -3.53), (0, -6.21), (6.02, -3.53)]
    for scale, d, z, c, k in [(1, 1.07, 5.37, GOLD, 'gold'), (.79, .93, 6, '83ffe6', 'rune')]:
        prism('Watchful eye', pos(0, 18.49, z), [(x*scale, y*scale) for x, y in eye], d, c, .25, m, k)
    disk(pos(0, 18.49, 6.51), 4.47, .97, INK, 16, .2, m, 'Kohl', 'matte')
    jewel(pos(0, 18.49, 7.08), 3.84, 1.51, '15c99c', m, 'gem', 12)
    prism('Slit', pos(0, 18.49, 8.51), [(0, -3.58), (1.47, 0), (0, 3.47), (-1.47, 0)],
          .71, '160f24', .14, m, 'matte')
    dot(pos(-1.5, 19.63, 8.81), .82, 'f2ffc5', m, 'rune')
    for s in (-1, 1):
        for x, y, l, a in [(7, 25.21, 4.25, -.8), (4.53, 26.31, 3.23, -.98), (6, 12.01, 4.6, .78)]:
            box('Sigil', pos(s*x, y, 5.02), (l, 1.04, .74), 'ffd059', .14, m@rz(a*s), 'gold')
    star(pos(0, 30.04, 4.32), 4, 4.15, 1.03, GOLD, m)
    jewel(pos(0, 30.04, 5), 1.65, .83, '85ebaa', m, 'rune', 4)
    for j in (-1, 1):
        # 朱绳在两侧和石背闭合。
        loop = [(-14.2, 0), (-13.67, 4.18), (-11.61, 5.49), (0, 5.72),
                (11.7, 5.49), (13.42, 4.15), (14.2, 0), (13.73, -3.6),
                (11.99, -4.74), (0, -4.96), (-11.88, -4.74), (-13.82, -3.8), (-14.2, 0)]
        path = [pos(x, 8.46+j*(1.14+x*.059), z) for x, z in loop[:-1]]
        sections = []
        for i, p in enumerate(path):
            tangent = path[(i+1)%len(path)]-path[i-1]
            u = m@V((0, 1, 0))
            v = u.cross(tangent).normalized()
            sections.append([p+(u*cos(a)+v*sin(a))*1.05 for a in (q*pi/4 for q in range(8))])
        rings('Vermilion cord', sections, 'df2436' if j == 1 else 'a31127', 0, 'round', True)
    for x, y, angle in [(-6.99, 6.37, -.34), (7.66, 6.71, .17)]:
        n = m@rz(angle)
        face = pos(x, y, 6.9)
        box('Prayer paper', face, (4.59, 9.65, .53), PAPER, .19, n)
        for dh, length in [(2.7, 3.4), (.31, 2.07), (-1.34, 3)]:
            box('Ink', face+n@V((0, dh, .28)), (length, .94, .19), WINE, .06, n)
        box('Ink stroke', face+n@V((0, -.89, .34)), (.64, 5.55, .23), WINE, .05, n)
    dot(pos(0, 8.52, 6.34), 3.35, GOLD, m)
    jewel(pos(0, 8.52, 8.02), 2.25, 1.26, 'ed273d', m, 'gem')
    # 两组短叶修饰碑根，枝叶沿石面向外侧挑起。
    for s in (-1, 1):
        for i in range(4):
            a = (.63*i-.91) if s==1 else (pi+.72-.57*i)
            W.leaf((12.19*s, -6.71+i, 11.08), a, 6.5, 1.97, [1.29, 5.69, 8.71, 3.68][i],
                   2.18, ['61a524', '44aa54', '9cd13a', '2a903d'][i], tilt=.1*s)
        dot((s*13.97, -9.05, 11.62), 1.41, 'ee4324', k='gem')
    lamps.append(((0, -3, 26.8), 12.7, '008f92'))


def tongue(p, profile, colors, k, angle=0):
    """弯曲且略带螺旋的火舌。每一层有独立圆心、宽深和起伏，顶视保留火苗的缝。"""
    loops = []
    for j, (x, y, z, width, depth) in enumerate(profile):
        loop = []
        for i in range(13):
            a = i*tau/13 + .13*j
            s = 1+.092*cos(3*a-.37*j)
            point = V((x+width*cos(a)*s, y+depth*sin(a)*s, z))
            loop.append(V(p)+rz(angle)@point)
        loops.append(loop)
    return gradient(rings('Living flame', loops, colors[1], 0, k), *colors)


def flame():
    """四瓣托盏与双耳铜炉。三层火色在顶视下错开，金色炉钩衬托亮部。"""
    dais(4.5, '491c37', '252136', 'f65d14')
    ring((0, 0, 8.12), 16.93, 1.48, .71)
    ring((0, 0, 8.31), 14.33, .83, .52, 'ff621b', 'coal')
    turn('Footed bowl', (0, 0, 8.12), [(0, 9.64), (1.27, 9.75), (2.01, 6.15),
             (3.66, 7.39), (5.09, 11), (8.56, 14.04), (12.18, 14.51),
             (12.2, 12.31), (8.18, 10.02), (6.34, 7.18)], '37213b', 16, I, .31)
    for r, z, width in [(9.86, 9.56, 1.6), (14.41, 16.57, 1.17), (15.21, 20.13, 1.75)]:
        ring((0, 0, z), r, width, 1.72, GOLD, 'gold', I, 16, .27)
    disk((0, 0, 18.32), 12.34, 1.67, 'ff4513', 20, .23, I, 'Coals', 'coal')
    for j in range(8):
        a = j*pi/4
        m = rz(a+pi/2)@rx(.87)
        q = polar(a, 13.52, 15.43)
        prism('Lotus flange', q, [(0, -6.42), (2.19, -.09), (0, 4.42), (-2.19, -.09)],
              1.48, BRASS if j%2 else GOLD, .23, m, 'gold')
        jewel(q+m@Z*.86, 1.48, 1.03, 'ff4521', m, 'coal', 4)
    for s in (-1, 1):
        # 厚铜耳上缘像弯角朝上收尖。
        path = [(13.47, 0, 15.86), (17.33, -.1, 17.69), (18.97, .2, 21.36),
                (18.64, 1, 25.47), (16.94, 2.01, 27.9), (15.41, 2.41, 30.41)]
        sweep('Horn', [(x*s, y, z) for x, y, z in path], [2.1, 1.66, 1.85, 1.34, .92, .14], GOLD, 9, 'gold', 2)
        dot((s*16.82, -1.03, 18.05), 2.61, BRASS, FRONT)
        jewel((s*16.82, -2.41, 18.05), 1.78, .98, 'ff7122', FRONT, 'sun', 5)
    # 先塑卷向左后方的外焰。较低的内焰卷向右前方。
    tongue((0, 0, 17.37), [(0, 0, 0, 7, 6), (0, -.2, 3, 10.27, 10.44), (0, .6, 6, 9.6, 9.06),
              (1.5, 2, 10.46, 8.37, 7.51), (2, 4.17, 14.35, 5.62, 6.39),
              (-.94, 5.76, 18.66, 4.53, 4.29), (-2.65, 8.67, 21.37, 2.6, 2.66),
              (-1.14, 10.43, 24.54, .12, .16)], ('ff861a', 'd90728'), 'coal')
    for s in (-1, 1):
        tongue((s*6.4, .4, 18.59), [(0, 0, 0, 3.81, 5.65), (1.12*s, .31, 3.28, 4.83, 6.66),
             (2.09*s, 1.39, 6.37, 3.29, 5.58), (1.72*s, 2, 9.61, 2.68, 3.19),
             (3.66*s, 3.74, 13.65, .17, .19)], ('ff5b10', 'be012e'), 'coal', .21*s)
    tongue((0, -4.5, 19.21), [(0, 0, 0, 6.38, 5.17), (0, -.38, 2.33, 7.25, 5.74),
              (.74, .39, 5.24, 6.32, 5.71), (1.57, .68, 8.64, 4.95, 4.23),
              (1.37, 3.56, 12.01, 3.75, 3.88), (-.44, 5.48, 15.37, 2.54, 2.71),
              (-2.61, 6.52, 18.84, .15, .12)],
             ('ffe20a', 'ff6714'), 'sun')
    tongue((0, -7.45, 20.12), [(-.66, .36, 0, 2.69, 2.93), (-.76, 0, 2.62, 4.37, 3.62),
              (-.9, .42, 5.17, 3.68, 3.02), (-.51, 1.94, 7.69, 2.32, 2.43),
              (-2.19, 2.86, 11.41, .09, .11)], ('fffcd9', 'fff884'), 'heart')
    tongue((6.63, -5.17, 19.17), [(0, 0, 0, 3.74, 3.21), (1.07, 0, 2.67, 3.31, 3.53),
              (1.32, .04, 5.74, 2.29, 2.67), (.64, 1.11, 9.09, .14, .12)],
             ('ffd311', 'ff4804'), 'sun')
    for x, y, z, r in [(10, 9, 33, 1.58), (-8, 7, 35, 1.36), (-10, -4, 29, 1.44), (7, -9, 31, 1.22)]:
        turn('Ember', (x, y, z), [(-r*1.43, .11), (0, r), (1.62*r, .09)],
             'ffe447', 5, rx(-.47)@ry(x*.055), .04, 'sun')
    lamps.append(((0, -3, 23), 24, 'ff6d12'))


def plaque(bg, gem):
    dais(5, bg, '253051', gem)
    ring((0, 0, 8.2), 16.65, 1.1, .62, BRASS)
    ring((0, 0, 8.43), 15.55, .71, .47, gem, 'rune', n=48)
    disk((0, 0, 8.3), 14.8, .69, '10142e', 40, .24, I, 'Lower dial', 'matte')
    for side in [-1,1]:
        star((side*15.44, 0, 8.91), 3.4, 2.24, .71, EDGE)


def instant():
    """棱面琥珀闪电从两圈断开的蓝色电弧中穿出。"""
    plaque('273575', '69f9ff')
    for a in [-.39, pi-.39]:
        arc((0, 0, 8.92), 12.7, a, 1.1, 1.3, .61, ICE, 'rune')
        for r, da in [(1.62, .15), (.92, .48)]:
            star(polar(a+da, 11.35, 10.62), r, r*1.45, .81, 'c3fcff', k='rune')
    m = rx(.25)
    q = V((0, -1.65, 12.6))
    glyph = [(-1.8, 15.25), (10.25, 15.25), (2.24, 3.53), (12.38, 3.53),
             (-8.44, -16.27), (-3.5, -2.48), (-12.02, -2.48)]
    for z, scale, depth, tint, bevel, style in [
            (-.86, 1.116, 3.82, '6f3228', .67, 'gold'),
            (.78, 1.055, 2.95, 'ff9b15', .33, 'gold'),
            (2.26, .929, 1.57, 'ffcf31', .42, 'sun')]:
        prism('Thunder', q+m@Z*z, [(x*scale, y*scale) for x,y in glyph],
              depth, tint, bevel, m, style)
    prism('Fulgurite', q+m@Z*3.09, [(-.18, 12.55), (5.39, 12.55), (-2, 1.23),
          (6.32, 1.23), (-4.62, -10), (.69, -.49), (-7.44, -.49)], .59, 'ffffbd', .18, m, 'heart')
    lamps.append(((0, -2, 13), 16, 'ff8d22'))


def conditional():
    """翻开的羊皮卷，雕花轴帽、双尾缎带和带星印的封蜡。"""
    plaque('482554', '45e2cf')
    m = rz(-.18) @ rx(.21)
    q = V((-.62, -.83, 12.17))
    def place(x, y, z):
        return q + m@V((x, y, z))
    # 一块带弧度的纸芯包住两根卷轴，余下的纸边从一头反卷。
    profile = [(-11, .93), (-8, -.57), (-4, -.85), (4, .21), (7, .62), (11, 1.9)]
    for h, w, c, d in [(-.76, 9.68, 'a74b22', 1.34), (.17, 9.23, PAPER, .68)]:
        rings('Vellum', [[place(x, y, z+h+o) for x,o in [(-w,0),(w,0),(w,d),(-w,d)]]
                          for y,z in profile], c, .16)
    axis = m@ry(pi/2)
    for sign in (-1,1):
        center = place(0, sign*10.91, 2.01+sign*.6)
        disk(center, 2.47, 21.97, 'ffcc75', 16, .48, axis, 'Curl', 'matte')
        for side in [-1,1]:
            def end(x): return center+m@V((side*x,0,0))
            disk(end(10.01), 2.60, 1.38, 'aa4c1f', 12, .22, axis, 'Endband','wood')
            disk(end(11.47), 2.99, 1.96, GOLD, 12, .42, axis, 'Finial','gold')
            disk(end(12.62), 1.56, 1.1, '6b2f20', 10, .21, axis, 'Axle','wood')
    for i, (x, y, length) in enumerate([(-.44,5.44,11.6),(-.97,2.32,10.5),(-2.91,-.78,6.67),(-3.93,-3.55,4.1)]):
        box('Script', place(x, y, .96+y*.138), (length, 1.26, .52),
            'a32c26' if i==0 else '673327', .22, m@rx(.131), 'matte')
    for side in (-1, 1):
        ribbon = [(-1.46,.5), (1.46,.5), (1.56,-9.2), (0,-7.65), (-1.56,-9.2)]
        prism('Silk', place(5.3+side*.7, -4.04, 4.71), ribbon, .65, 'b4173e', .16, m@rz(.32*side))
    center = place(5.3, -3.95, 4.65)
    disk(center, 4.6, 2.11, 'a01134', 12, .52, m, 'Wax', 'matte')
    disk(center+m@Z*1.24, 3.76, 1.48, 'f23832', 12, .46, m, 'Seal', 'matte')
    star(center+m@Z*2, 2.56, 2.77, .54, EDGE, m)


def prepared():
    """横卧的黄铜计时器。蓝色曲面上镶入金砂和两条冷色反光。"""
    plaque('142f48', '40e5ff')
    m = rx(.14)
    q = V((0,-1.17,15.82))
    def place(x,y,z): return q + m@V((x,y,z))
    glass = [(2.1,2.84),(6.1,7.09),(8.2,7.94),(10.41,7.09)]
    profile = [(-y,r) for y,r in reversed(glass)] + [(0,1.24)] + glass
    turn('Glass', q, profile, '149cbc', 20, m@FRONT, .08, 'glaze')
    for side in (-1,1):
        for x in [-10.28,10.28]:
            disk(place(x,side*5.87,0), .98, 11.94, 'ca7928', 8, .17, m@FRONT, 'Pillar', 'gold')
            disk(place(x,side*9.35,0), 1.59, 2.52, GOLD, 8, .19, m@FRONT, 'Knob', 'gold')
        for width, y, d, h, c in [(21.51,10.95,2.2,15.26,BRASS),(25.2,13.01,3.61,16.05,GOLD),
                                    (20.81,14.92,1.21,13.7,EDGE)]:
            box('Rail', place(0,side*y,0), (width,d,h), c, min(.77, .32*d), m, 'gold')
        for x in (-1,1):
            sweep('Glass flare', [place(x*a,side*y,h) for a,y,h in [(1.53,1.74,2.44),
                (3.62,4.34,3.99),(5.67,6.52,4.58),(6.32,9.67,4.91)]],
                [.21, .63, .93, .55], 'a6ffff', 7, 'rune', 1)
    for side, values in [(1,[(.71,0,1.51),(1.88,2.52,3.09),(5.32,6.19,7.07)]),
                         (-1,[(.36,4.68,6.25),(4.98,8.21,8.34),(5.93,10.18,8.22)])]:
        rings('Golden sand', [[place(cos(a)*w, side*y, z - 1.2*cos(a)**2 + .62*sin(a))
                                for a in [j*tau/12 for j in range(12)]] for w,y,z in values],
              'ffcc44', style='sun')
    for j in range(3):
        bulb(place(0, -1.08-j*1.37, 2.12+j*1.43), (.57,.62,.56), 'ffeb96', n=7, style='heart')
    for y in [-13,13]:
        jewel(place(0,y,8.04), 2.12, 1.06, ICE, m, 'rune', 4)


names = dict(book='悬浮魔法书', crystal='魔力结晶', circle='法阵核心', seal='封印石碑', flame='魔焰容器',
             instant='即时 · 闪电', conditional='条件 · 封蜡卷轴', prepared='准备 · 沙漏')
lamps = []


def make(slug):
    W.setup(list(names).index(slug)+1, slug)
    lamps.clear()
    W.mats.update(
        gold=W.mat('Burnished brass', .32, .46, .49),
        gem=W.mat('Prism', .21, .48, .12),
        glaze=W.mat('Skyglass', .22, .49),
        stone=W.mat('Slate', .83, .12),
        rune=W.mat('Aether', .34, .31, fire=(.045, .61, .48)),
        sun=W.mat('Amber', .53, .23, fire=(.81, .152, .004)),
        coal=W.mat('Cinder', .56, .19, fire=(.19, .009, .002)),
        heart=W.mat('Hot gold', .48, .18, fire=(1, .72, .08)),
    )
    globals()[slug]()
    # 确保体块本身封闭。不同零件可相互嵌入。
    for o, _, _ in W.parts:
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bmesh.ops.triangulate(bm, faces=list(bm.faces))
        assert min(f.calc_area() for f in bm.faces) > 1e-14, o.name
        assert bm.calc_volume(signed=True) > 0, o.name
        assert all(v.is_manifold for v in bm.verts), o.name
        tree = BVHTree.FromBMesh(bm)
        faces = [set(f.verts) for f in bm.faces]
        assert all(faces[a] & faces[b] for a, b in tree.overlap(tree) if a < b), ('Self-intersection', o.name)
        bm.free()
    xyz = [(v.co+o.location)*100 for o, _, _ in W.parts for v in o.data.vertices]
    print("Bounds", [(j, min(p[j] for p in xyz), max(p[j] for p in xyz)) for j in range(3)])
    for i in (0, 1):
        assert abs(min(p[i] for p in xyz)+21) < .002 and abs(max(p[i] for p in xyz)-21) < .002, i
    assert abs(min(p.z for p in xyz)) < .002
    # 森林工具按 23 度投影高度缩放。传入实际投影值，保持厘米尺寸和底部原点。
    elev = radians(23)
    project = [p.z*cos(elev)+p.y*sin(elev) for p in xyz]
    size = (42, max(project)-min(project))
    entry = (slug, names[slug], 0, 0, *size)
    pack = SimpleNamespace(code=lambda _:slug, items=[entry], angles={}, tint=tint, facet=facet,
                           revisions={}, src=src, out=src)
    W.finish(1, pack)
    out.mkdir(exist_ok=True, parents=True)
    (src/slug/(slug+'.glb')).replace(out/(slug+'.glb'))


if __name__ == '__main__':
    requested = sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
    for slug in requested or names:
        make(slug)
