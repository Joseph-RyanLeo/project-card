"""资源棋子。用独立 Blender 后台工厂进程执行，在项目的厘米制网格工具上建模。"""
import json
import sys
from contextlib import contextmanager
from math import cos, pi, sin, sqrt, tau
from pathlib import Path

import bpy
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree

SRC = Path(__file__).resolve().parent
OUT = SRC.parents[2] / 'assets/props/indicators/resource'
sys.path.insert(0, str(SRC.parents[1] / 'woodland'))
import build as W
from build import Z, box, bulb, disk, leaf, polar, prism, rings, rx, ry, rz, sweep, turn

if not bpy.app.background or '--factory-startup' not in sys.argv:
    raise RuntimeError('请用独立 Blender 工厂后台进程执行。')


@contextmanager
def part(name, pivot=(0, 0, 0)):
    """登记分件的装配点，导出时将该分件合成一个网格。"""
    start = len(W.parts)
    yield
    objects = [o for o, _, _ in W.parts[start:]]
    groups[name] = V(pivot)*.01, objects


def rgb(value):
    return V(tuple(bytes.fromhex(value)))


def base():
    # 圆化六角，宽深仍精确落在 35 × 32 厘米。整块车削边、包边与内衬共用闭合网格。
    corners = [V((x, y, 0)) for x, y in (
        (17.5, 0), (8.75, 16), (-8.75, 16), (-17.5, 0), (-8.75, -16), (8.75, -16))]
    outline = []
    for i, q in enumerate(corners):
        u, v = q.lerp(corners[i-1], .061), q.lerp(corners[(i+1) % 6], .061)
        outline.extend((u, (u + 2*q + v) * .25, v))
    kx = 17.5 / max(v.x for v in outline)
    # 终点高度、缩放、上一道边到本道边的涂色。
    levels = [(0, .93, '31212a'), (.48, .978, '553030'), (1.25, .982, '945337'),
              (1.56, .965, '382536'), (2.71, 1, '946041'), (3.21, 1, 'c0894c'),
              (3.95, .951, 'efbe71'), (4, .905, 'cc8b42'), (3.67, .866, '724036'),
              (3.67, .821, '292234'), (4, .775, '485061'), (4, .5, '394152')]
    obj = rings('Base', [[(v.x*kx*s, v.y*s, z) for v in outline] for z, s, _ in levels],
                '524f4a', style='matte')
    obj.parent = None
    mesh = obj.data
    mesh.transform(W.M.Translation(obj.location))
    obj.location = (0, 0, 0)
    mesh.update()
    layer = mesh.color_attributes.new(name='Pigment', type='FLOAT_COLOR', domain='CORNER')
    mesh.color_attributes.active_color = layer
    for f in mesh.polygons:
        band = min(f.index // len(outline) + 1, len(levels)-1)
        tint = rgb(levels[band][2] if f.loop_total == 4 else ('372631' if f.center.z < .02 else '33384b'))
        for j in f.loop_indices:
            p = mesh.vertices[mesh.loops[j].vertex_index].co
            paint = tint * (.95 - .47*p.x + .32*p.y + .039*cos(61*p.x+22*p.y))
            layer.data[j].color_srgb = (*[v/255 for v in paint], 1)
    W.parts.pop()  # 底座固定涂装，不参与各款主体的遮蔽烘焙。


def frame(name):
    # 所有分件等比例缩放、居中并落在底盘上，木材和烤腿允许略长的斜向轮廓。
    pts = [o.location + v.co for o, _, _ in W.parts for v in o.data.vertices]
    low, high = (V([func(p[i] for p in pts) for i in range(3)]) for func in (min, max))
    offset = (low + high) * .5
    offset.z = low.z
    size = high - low
    span = max(size.x, size.y)
    k = min(.258 / span, .144 / max((p-offset).xy.length for p in pts))
    for o, _, _ in W.parts:
        o.location = (o.location - offset) * k
        for v in o.data.vertices:
            v.co *= k
        o.data.update()
    for key, (center, objs) in groups.items():
        groups[key] = ((center-offset)*k, objs)
    print(name, 'footprint cm', size*k*100)


def paint():
    # 与林间摆件一样将小尺度接触阴影画进 Pigment。分件重复使用时不带底座投影。
    points, faces = [], []
    for o, _, _ in W.parts:
        start = len(points)
        points.extend((v.co + o.location)*100 for v in o.data.vertices)
        faces.extend(tuple(i+start for i in f.vertices) for f in o.data.polygons)
    tree = BVHTree.FromPolygons(points, faces)
    rays = [polar(i*2.4, sqrt(1-z*z), z) for i in range(32) for z in [(i+.5)/16-1]]
    for obj, color, style in W.parts:
        mesh = obj.data
        pigment = mesh.color_attributes.new(name='Pigment', type='FLOAT_COLOR', domain='CORNER')
        mesh.color_attributes.active_color = pigment
        pts = [(v.co + obj.location)*100 for v in mesh.vertices]
        low = min(p.z for p in pts)
        height = max(.001, max(p.z for p in pts)-low)
        hard = style in ('rock', 'gold', 'gem', 'metal', 'wood')
        normals = [V() for _ in pts]
        for f in mesh.polygons:
            f.use_smooth = True
            normal = f.normal * f.area**(.61 if hard else .21)
            for idx in f.vertices:
                normals[idx] += normal
        normals = [n.normalized() for n in normals]
        tints = []
        for i, (p, n) in enumerate(zip(pts, normals)):
            blocked = 0
            for d in rays:
                facing = d.dot(n)
                if facing <= .01:
                    continue
                distance = tree.ray_cast(p+n*.026, d, 6)[3]
                if distance is not None:
                    blocked += facing*(1-distance/6)
            t = (p.z-low) / height
            c = rgb(color)*(.79+.24*t)
            if obj.name.startswith('Cap'):
                c = rgb('982739').lerp(rgb(color), .27+.93*t)
                c += V((24, 31, 7))*max(0, n.z)
            if obj.name.startswith('Petal'):
                c = rgb('b32234').lerp(rgb(color), .21+t)
                c += V((23, 40, 36))*t*t
            if obj.name.startswith('Crackle'):
                c = rgb('792333').lerp(rgb('dc5720'), .15+.87*t)
            if obj.name.startswith('Knuckle'):
                c = rgb('b47153').lerp(rgb(color), .59+.53*t)
            if style == 'leaf':
                c = rgb('183f44').lerp(rgb(color), .44+.55*t)
                if obj.name.startswith('Folded leaf') and i % 10 == 3:
                    c = c.lerp(rgb('edfd89'), .30)
            if style == 'rock':
                c = rgb('382940').lerp(rgb(color), .54+.50*t)
                c += V((11, 13, 14))*max(0, n.z)
            if obj.name.startswith('Glint'):
                c = rgb('ddfeff')
            elif style == 'gem':
                c = rgb('27116d').lerp(rgb(color), min(1, t*1.34))
                c += V((120, 47, 21))*max(0, 3*t-2)
            if style == 'gold':
                c = rgb('984224').lerp(rgb(color), .41+.62*t)
            if style == 'wood':
                c += V((16, 9, 3))*max(0, n.z)
                if obj.name.startswith('Bark ridge'):
                    c *= 1+.074*sin(i*.89)
            # 林间摆件的暖顶光、冷色暗部和短距离接触阴影。
            c = rgb('221c34').lerp(c, 1-min(.54, .078*blocked))
            c = c.lerp(rgb('696377'), .08)
            c += V((13, 9, 1))*max(0, n.z*.68 - n.x*.32)
            tints.append(c)
        custom = []
        for f in mesh.polygons:
            bevel = f.material_index == 1
            f.material_index = 0
            blend = .88 if bevel else {'rock':.25, 'gem':.06, 'gold':.15, 'leaf':.72}.get(style, .57 if hard else .96)
            for j in f.loop_indices:
                idx = mesh.loops[j].vertex_index
                normal = f.normal.lerp(normals[idx], blend).normalized()
                custom.append(normal[:])
                c = tints[idx]
                if style in ('gem', 'gold'):
                    c = c * (.92+.37*(.53*f.normal.z-.38*f.normal.x+.17*f.normal.y))
                    if bevel:
                        c = c.lerp(rgb('ffef91' if style == 'gold' else 'a9ffff'), .33)
                elif bevel:
                    c = c.lerp(rgb('fff2cb'), .115)
                pigment.data[j].color_srgb = (*[min(255, max(v, 0))/255 for v in c], 1)
        mesh.normals_split_custom_set(custom)
        mesh.update()


def assemble(name):
    bpy.ops.object.select_all(action='DESELECT')
    for key, (pivot, objects) in groups.items():
        obj = objects[0]
        for item in objects:
            item.select_set(True)
        bpy.context.view_layer.objects.active = obj
        if len(objects) > 1:
            bpy.ops.object.join()
        obj.data.transform(W.M.Translation(obj.location - pivot))
        obj.location = pivot
        obj.name = key
        obj.data.name = key
        obj.select_set(False)
    W.parent.location.z = .04
    W.parent.empty_display_size = .035
    bpy.context.view_layer.update()
    for area in bpy.context.screen.areas:
        if area.type == 'VIEW_3D':
            space = area.spaces.active
            space.region_3d.view_distance = .65
            space.region_3d.view_location = (0, 0, .09)
            space.region_3d.view_rotation = rx(.8).to_quaternion()
            space.overlay.show_overlays = False
            space.shading.type = 'SOLID'
            space.shading.color_type = 'VERTEX'
    bpy.ops.wm.save_as_mainfile(filepath=str(SRC/(name+'.blend')), compress=True)
    path = OUT/(name+'.glb')
    bpy.ops.export_scene.gltf(filepath=str(path), export_format='GLB', export_vertex_color='ACTIVE',
                              export_normals=True, export_texcoords=False, export_animations=False, export_yup=True)
    data = path.read_bytes()
    doc = json.loads(data[20:20+int.from_bytes(data[12:16], 'little')])
    roots = {doc['nodes'][n]['name']: doc['nodes'][n] for n in doc['scenes'][0]['nodes']}
    assert roots.keys() == {'Base', 'Motif'}
    assert {doc['nodes'][n]['name'] for n in roots['Motif']['children']} == groups.keys()
    assert all({'NORMAL', 'COLOR_0'} <= p['attributes'].keys()
               for mesh in doc['meshes'] for p in mesh['primitives'])
    print('EXPORTED', path.name, sum(len(o.data.loop_triangles) for o in W.col.objects if o.type == 'MESH'), flush=True)


def rock(x, y, a, b, h, color, rot=0, slope=0, z=0):
    W.boulder((x, y, z), a, b, h, rot, color, slope)
    return W.parts[-1][0]


def stroke(obj, path, width, color, style):
    """沿已有曲面落笔。两头收尖，中间埋入原表面，避免两张面重叠闪烁。"""
    mesh = obj.data
    tree = BVHTree.FromPolygons([(v.co+obj.location)*100 for v in mesh.vertices],
                                [tuple(f.vertices) for f in mesh.polygons])
    points = []
    for x, y in path:
        p = tree.ray_cast(V((x, y, 40)), -Z)[0]
        assert p is not None, (obj.name, x, y)
        points.append(p)
    radii = [width*(.16+.84*sin(i*pi/(len(points)-1))) for i in range(len(points))]
    sweep('Brush', points, radii, color, 5, style=style, sub=1)


def matrix(gold):
    colors = ('534050', '7a6060', '443342', '614852') if gold else ('344364', '516894', '302647', '49557a')
    with part('Matrix'):
        slab = rock(-.2, .5, 8.3, 8.7, 5.7, colors[0], -.27, .05)
        if gold:
            stroke(slab, [(4.1, -.6), (2, -2), (2.3, -3.2), (.6, -4.0), (.5, -5.5),
                          (-.7, -6.5)], .32, 'fdb439', 'gold')
            stroke(slab, [(2.3, -3.2), (3.6, -4.3), (3.6, -5.3), (5, -5.86)], .22, 'ffda59', 'gold')
        for i, (x, y, w, h) in enumerate([(-6.2, 3, 4.9, 5), (5, 4.3, 5, 6.5), (8, -1, 3.7, 4),
                        (4, -6, 4.7, 4.6), (-3.6, -6.3, 5, 4.1), (-8, -2.5, 3.9, 3.7),
                        (.1, -9.2, 2.3, 2.7), (8.7, -5.3, 1.6, 1.9), (-8, -6.6, 1.8, 1.8)]):
            rock(x, y, w, w*.89, h, colors[i % 4], i*.65, .21*cos(i), i*.006)
        sprig((6.72,-5.33,3.57), 5.33, -.89)
        W.moss((-5.47, 4.1, 4.82), 3.72, 2.85, 0, '718f36')


def crystal():
    def prism_tip(p, w, h, lean, tilt, spin, tint):
        rot = ry(lean) @ rx(tilt) @ rz(spin)
        outline = [polar(i*tau/6, w*r) for i, r in enumerate((.88, 1, .91, 1.02, 1, .96))]
        profile = [(0, .82), (.65, 1), (1, .065)]
        loops = [[V(p) + rot @ (v*r + V((-.12*w*t, 0, t*h+(.17*v.x if r == 1 else 0))))
                  for v in outline] for t, r in profile]
        rings('Fluorite', loops, tint, w*.049, 'gem')
        if w > 4.2:
            # 沿晶面横扫两道窄高光。四点在同一侧面，用斜切线拉开亮色。
            for j in (1, 4):
                a, b = loops[1][j:j+2]
                c, d = loops[2][j:j+2]
                for shift, thickness in ((.12, .026), (.24, .014)):
                    line = [a.lerp(c, shift).lerp(b.lerp(d, shift+.26), t)
                            for t in (.1, .35, .62, .90)]
                    sweep('Glint', line, [w*thickness*k for k in (.3, 1.38, 1, .16)],
                          'cbffff', 5, 'gem', 1)

    matrix(False)
    with part('Spire', (-.8, .3, 3.4)):
        prism_tip((-.8, .3, 3.4), 6.34, 18.4, -.16, -.41, .22, '24d4ff')
    with part('Left', (-4, -.8, 2.9)):
        prism_tip((-4, -.8, 2.9), 3.5, 12.3, -.65, .32, .51, '2687ff')
        prism_tip((-5.3, 2, 3.2), 2.25, 8.8, -.59, -.52, -.33, '43eeff')
    with part('Right', (3.8, .1, 3.2)):
        prism_tip((3.8, .1, 3.2), 4, 13.3, .69, -.06, -.28, '17bfff')
        prism_tip((.1, -3.7, 3), 3.45, 10.7, .21, .67, .03, '13e7f3')
        prism_tip((5.8, -5, 2.8), 1.8, 5.6, .48, .43, .64, '3396ff')


def gold():
    def nugget(p, w, h, rot):
        outline = [(-1, -.38), (-.4, -1), (.46, -.94), (1, -.31), (.78, .75), (-.26, .95), (-.97, .48)]
        loops = []
        for z, r, bend in [(0, .67, 0), (.39, 1, .13), (.81, .87, -.04), (1, .55, -.16)]:
            loops.append([V(p) + rot @ V((w*(x*r+bend), w*.88*r*y, h*z+w*.21*(x+y*.44)*r)) for x, y in outline])
        rings('Nugget', loops, 'ffcb24', w*.064, 'gold')

    matrix(True)
    with part('Crown', (-2, .5, 3)):
        nugget((-2, .5, 3), 6.45, 11.92, ry(-.19) @ rx(-.26) @ rz(.72))
        nugget((-5, 5.9, 4), 2.55, 4.6, ry(-.42) @ rz(.22))
    with part('Left', (-5, -3.4, 3)):
        nugget((-5, -3.4, 3), 3.1, 6, ry(-.51) @ rx(.32) @ rz(.26))
        nugget((-.9, -6, 2.7), 2.5, 4.7, ry(.05) @ rx(.44))
        nugget((-7.3, -.5, 3), 1.72, 3.6, ry(-.44))
    with part('Right', (4.6, .8, 4)):
        nugget((4.6, .8, 4), 3.8, 7.4, ry(.38) @ rx(.19) @ rz(-.56))
        nugget((5.4, 4.8, 4.6), 2.5, 4.6, ry(.33) @ rx(-.42))
        nugget((5.5, -5.9, 3.4), 1.85, 2.9, ry(.34) @ rx(.48))


def plant():
    with part('Leaves'):
        bulb((0, 0, 1.4), (5, 5, 1.5), '227247', n=9, name='Root')
        for i, (h, tint) in enumerate([(4.2, '5cb740'), (7, '1e9a54'), (10, '116f59'),
                                        (5, '14975a'), (3, '46ab3e'), (2.8, '148d5f'),
                                        (2.1, '55b839'), (3.5, '168963')]):
            a = i*tau/8+.12
            leaf((0, 0, 1.1), a, 11.4+cos(i*2.7), 3.86+.3*sin(i), h, 2.8,
                 tint, .24*cos(i*3), cut=i in (2, 4), rib=i % 2 == 0)
    with part('Sprouts', (0, 0, 1.2)):
        for i, tint in enumerate(('88d729', '73bf15', '78c643', '97d832', '9fcc2b')):
            leaf((0, 0, 1.2), i*tau/5+.48, 8.5, 2.5, 7+3.1*sin(i*1.4), 2.2,
                 tint, .39*sin(i*2.3), rib=i in (0, 2, 3))
        for a in (.02, 3.35):
            leaf(polar(a, 3, 1), a-.24, 9.7, .96, 5.4+4*sin(a+.6), 2.9, 'afd733', .32)
    with part('Flower', (0, 0, 1.2)):
        p = V((1.35, 1.23, 10.85))
        sweep('Stem', [(0, 0, 1.1), (-.4, .26, 5), (.3, .75, 9), p], [.9, .79, .68, .65], '75bb33')
        m = rx(.32) @ ry(-.09)
        bulb(p, (2.4, 2.2, 1.45), '88aa24', m, n=9, name='Calyx')
        for i in range(6):
            r = m @ rz(i*tau/6+.16) @ rx(.13)
            loops = []
            for x, w, h in [(0, .41, .35), (2.1, 1.58, .52), (4.3, 2.02, 1.23),
                            (5.45, 1.52, 1.8), (5.93, .64, 2.03)]:
                loops.append([p+r @ V((x*1.24, 1.2*w*cos(t), h + w*(.39*sin(t)+.24*cos(t)**2)))
                              for t in [j*tau/10 for j in range(10)]])
            rings('Petal', loops, 'e7444c' if i % 2 else 'ff6647', style='round')
        bulb(p+m@V((0, 0, 1.09)), (2.38, 2.38, 1.35), 'ffbc13', m, n=12, name='Pollen')
        for i in range(5):
            bulb(p+m@polar(i*tau/5, 1.22, 2.1), (.45, .45, .51), 'ffed76', m, n=6, name='Pollen')


def mushroom():
    def grow(center, r, tilt, big):
        m = ry(tilt) @ rx(.11 if big else .2)
        p = V(center)
        cap = p + m @ (Z*r*1.26)
        loops = []
        for z, w in [(0, .32), (.12, .42), (.41, .38), (.94, .25), (1.27, .33)]:
            loops.append([p+polar(a, w*r, z*r)+V((r*z*z*.8*sin(tilt), -r*z*z*.08, 0))
                          for a in [i*tau/12 for i in range(12)]])
        rings('Stipe', loops, 'ffe1a5', style='round')
        turn('Veil', cap, [(-.48*r, .41*r), (-.43*r, .45*r), (-.29*r, .23*r)],
             'fff4c7', 12, m, 0, 'round')
        turn('Gills', cap, [(-.23*r, .26*r), (-.11*r, .79*r), (.04*r, .94*r)],
             'f49a4f', 18, m, 0, 'round')
        for i in range(12 if big else 9):
            a = i*tau/(12 if big else 9)
            sweep('Gill ridge', [cap+m@polar(a, r*t, r*z) for t, z in [(.22, -.23), (.72, -.125), (.9, .01)]],
                  [r*.027, r*.038, r*.014], 'ffce7d', 5, sub=1)
        profile = [(-.09, .70), (-.05, .93), (.045, 1), (.22, .96),
                   (.48, .80), (.69, .57), (.82, .32), (.86, .1)]
        rings('Cap', [[cap + m @ polar(a, r*w*(1+.025*cos(5*a)), r*(z+.027*w*cos(3*a)))
                       for a in [j*tau/20 for j in range(20)]] for z, w in profile],
              'd62f23' if big else 'ed6027', style='glaze')
        count = 7 if big else 5
        for i in range(count):
            a = tau*i/count+.22
            u, z, slope = [(.76, .51, .82), (.57, .69, .59), (.83, .43, .94)][i%3]
            w = [.173, .127, .108, .115, .196][i%5]
            bulb(cap + m@polar(a, r*u, r*(z+.021*cos(3*a))), (r*w, r*w, r*.062),
                 'fff0bd', m @ rz(a) @ ry(slope), 8, 'round', 'Spot')
        bulb(cap+m @ V((-.04*r, .06*r, .852*r)), (r*.23, r*.202, r*.067), 'fff7cd', m, 10, name='Spot')

    with part('Large', (-3.4, 2.3, 0)):
        grow((-3.4, 2.3, 0), 8.1, -.16, True)
    with part('Small', (5.6, -4.6, 0)):
        grow((5.6, -4.6, 0), 5.24, .23, False)
    with part('Grass'):
        for x, y, a, count in ((-3.4, -2.9, 4.25, 5), (4.5, 1.3, .9, 4)):
            bulb((x, y, .74), (3.3, 2.5, .74), '397434', n=9, name='Moss')
            for i in range(count):
                leaf((x, y, .38), a+(i-2)*.55, 7.4+.93*cos(i*3.1), 1.6,
                     4.4+2.6*sin(i*1.63), 1.33, ['137559', '56ad39', '8fcd24'][i%3], .26*sin(i*2))
        bulb((-.2, -.9, .74), (6.8, 3.4, .75), '286a49', rz(-.47), 10, name='Moss')


def sprig(p, length, a):
    for i, tint in enumerate(['398143', '95c437', '5bad36']):
        leaf(p, a + (i - 1)*.94, length*(1 if i == 1 else .71),
             length*.27, length*(.28 if i == 1 else .52), length*.17, tint, .24*(i-1))


def stone():
    with part('Boulder', (-2, 2, 0)):
        # 朝天的风化面比矿床浅，缩成一格时与深色底座分开。
        main = rock(-1.9, 2.3, 7.9, 7.5, 11.6, '96a5b8', -.22, .36)
        stroke(main, [(-4, 4.4), (-4.3, 3.2), (-3.36, 2.41), (-2.3, 1.4),
                      (-.9, 1.17), (-.45, -.8), (2, -2.56)], .26, '34314a', 'rock')
        stroke(main, [(-2.3, 1.4), (-3.1, .44), (-3.05, -.4), (-3.77, -1.4)], .165, '363349', 'rock')
        stroke(main, [(-4.3, 3), (-3.36, 2.18), (-2.43, 1.13)], .118, 'ccd7cd', 'rock')
        stroke(main, [(-.9, 6.5), (-.12, 5.7), (.56, 5), (.39, 4.2), (1.5, 3.2), (3.9, 2.17)], .33, 'c7d2d8', 'rock')
        stroke(main, [(.8, 5.44), (.89, 4.38), (1.9, 3.7), (2.7, 3.32)], .12, 'd7e4df', 'rock')
    with part('Left', (-6.7, -2.8, 0)):
        rock(-7.3, -2.8, 4.6, 4.55, 6.1, '79859e', -.48, -.23)
        rock(-7.7, 3.7, 3.3, 4.5, 5.1, '45536d', -.68, -.32)
    with part('Right', (5.7, -.5, 0)):
        right = rock(6.6, 1.2, 4.9, 5.7, 7.7, '71849e', .2, .41)
        stroke(right, [(5.5, 3.8), (6.4, 2.1), (7.56, 1.87), (8.7, -.6)], .21, 'a3b6bb', 'rock')
        rock(2.8, -5.6, 5.3, 4.5, 5, 'adb6b4', .36, -.31)
        W.moss((5.9, 1.34, 7.56), 4.14, 3.63, 0, '83a736')
    with part('Chips'):
        sprig((-3,-6.8,3.05),4.6,-1.72)
        for i, (x, y, w) in enumerate([(-2.6, -7.5, 3.2), (8.4, -5.8, 2.2), (1.7, 8.2, 2.6),
                                       (5.3, 6.4, 1.9), (-6.4, -8.0, 1.35), (10.9, -3.2, 1.18)]):
            rock(x, y, w, .87*w, w*1.14, ['798ca3', 'a1b2be', '586885'][i%3], i*.9, -.22)


def knuckle(p, m, r, color):
    # 两个相互包合的关节头，中间的凹口从正上方也能看清。
    for sign in (-1, 1):
        bulb(V(p)+m@V((.13*r, sign*r*.73, sign*r*.09)),
             (r*1.16, r, r*.96), color, m @ rz(sign*.15), 9, name='Knuckle')


def bones():
    def bone(p, length, width, angle, pitch, roll, color):
        m = rz(angle) @ ry(pitch) @ rx(roll)
        sweep('Shaft', [V(p)+m @ V(((t-.5)*length, .7*sin(t*pi), -.45*sin(2*t*pi)))
                        for t in (0, .14, .45, .79, 1)],
              [width*r for r in (1.03, .74, .6, .77, 1.02)], color, 10)
        for sign in (-1, 1):
            knuckle(V(p)+m@V((sign*length*.5, 0, 0)), m @ rz(0 if sign>0 else pi), width, color)

    with part('Lower', (0, 0, 2)):
        W.moss((0,0,1.02), 7.56, 5.5, 0, '687e37')
        sprig((-3.62,2.51,2.32),6.7,1.98)
        bone((.1, -.3, 1.94), 19.8, 2, -.72, -.015, .23, 'efd7a5')
        bone((-.9, -3.3, 1.87), 15.4, 1.54, -.66, .04, -.31, 'ccaf88')
        bone((2.2, 2.8, 1.81), 13.9, 1.55, -.86, -.06, .09, 'ebcb99')
    with part('Cross', (.9, .2, 4.6)):
        bone((.9, .2, 4.6), 17.6, 2.12, .97, .11, -.24, 'ffedbd')
    with part('Upper', (-.6, -.7, 7.3)):
        bone((-.6, -.7, 7.3), 19.46, 2.4, .42, -.20, .17, 'fff4d2')


def ham():
    # 烤腿的骨柄斜向右后，左前的切面往上翻，使得俯视时也能看到脂肪与肉心。
    m = rz(.72)
    count = 24
    profile = [(-10.8, 5.36, .6), (-9.75, 6.65, .52), (-8.33, 7.33, .43),
               (-6.6, 7.76, .28), (-4.6, 7.83, .16), (-2.6, 7.51, .09),
               (-.5, 6.9, .05), (2, 5.57, 0), (4.2, 3.86, 0), (5.2, 3.31, 0),
               (5.64, 2.81, 0), (5.75, 1.52, 0)]

    def surface(x, r, bevel, a):
        z = r*cos(a)
        return m @ V((x+bevel*z, .08*x+r*sin(a), z+.062*x))

    with part('Roast'):
        rings('Crackle', [[surface(x, r, b, i*tau/count) for i in range(count)]
                           for x, r, b in profile], 'c03917', style='glaze')
        for t in (-.57, -.03, .52):
            path = []
            for x, r, b in profile[2:9]:
                a = t-.083*(x+2)
                path.append(surface(x, r-.075, b, a))
            sweep('Score', path, [.055, .25, .38, .45, .38, .28, .057], '732113', 7, sub=1)
            sweep('Crisp', [surface(x, r-.06, b, t-.083*(x+2)-.078) for x, r, b in profile[2:9]],
                  [.032, .08, .15, .19, .18, .13, .03], 'ff9733', 6, sub=1)
        # 斜切面的乳白脂圈、粉色肉芯与髓骨。
        def cut(name, values, color):
            rings(name, [[surface(x, r*(1+.027*cos(3*a)), .6, a) for a in [i*tau/count for i in range(count)]]
                         for x, r in values], color, style='round')
        cut('Fat', [(-10.46, 5.4), (-10.96, 5.34), (-11.19, 4.89), (-11.23, 4.15)], 'ffce84')
        cut('Slice', [(-11, 4.14), (-11.29, 4.14), (-11.42, 3.7), (-11.41, 2.46)], 'ef5b52')
        for i, a in enumerate((-.78, 1.17, 2.16)):
            sweep('Marbling', [surface(-11.39, 3.38+.25*cos(t+i), .6, a+t) for t in (0, .29, .64, 1)],
                  [.055, .16, .11, .026], 'ff9c69', 6, sub=1)
        cut('Marrow', [(-11.2, 1.34), (-11.52, 1.29), (-11.6, .98)], 'fff1b6')
        cut('Core', [(-11.52, .74), (-11.65, .67)], 'bf7060')
    with part('Bone', m @ V((4.5, .43, .28))):
        sprig(m@V((4.4,1.4,1.69)), 6.31, 2.27)
        end = V((11.97, 1.02, 1.48))
        sweep('Shank', [m@V(p) for p in ((4.5, .43, .28), (6.5, .73, .66), (9, .91, .88), end)],
              [1.81, 1.45, 1.34, 2.1], 'ffdfa0', 11)
        knuckle(m@end, m @ ry(-.13), 2.28, 'fff1c3')


def wood():
    # 略带锥度的整木。截面与带皮圆周共面衔接，斜锯面朝左前。
    m = rz(.81)
    n = 20
    def point(x, r, a, slope):
        return m @ V((x+slope*r*cos(a), r*sin(a), r*cos(a)))

    with part('Log'):
        for i in range(10):
            a = i*tau/10
            loops = []
            for x, w, k, t in [(-10.3, 6.45, .68, 0), (-9.8, 6.94, .65, 0),
                               (-7, 7.2, .55, .056), (-1.7, 7.18, .32, .098),
                               (3.6, 6.67, .13, -.032), (8, 6.44, .01, .047), (9.5, 6.06, -.08, 0)]:
                loops.append([point(x, (w+b)*(.979+.029*sin(4*a)), a+t+da, k)
                              for da, b in [(-.326, -1.29), (-.298, -.37), (-.21, .055), (.07, .29),
                                            (.248, 0), (.30, -.37), (.319, -1.23), (0, -1.86)]])
            rings('Bark ridge', loops, ['a75125', '7c351e', 'c66d29', '944420', '723120'][i%5], style='wood')
            if i % 3 == 0 or i == 1:
                grain = [row[2].lerp(row[3], .51+.32*sin(j*1.75+i)) for j, row in enumerate(loops[1:6])]
                sweep('Grain', grain, [.037, .16, .18, .14, .031], '68301c', 5, 'wood', 1)
                sweep('Edge', [row[3].lerp(row[4], .15) for row in loops[1:5]],
                      [.034, .135, .1, .023], 'e49244', 5, 'wood', 1)
        rings('Bark', [[point(x, w, i*tau/n, k) for i in range(n)]
                       for x, w, k in [(-10.32, 6.16, .68), (-7.5, 6.35, .59), (1, 6.1, .22), (9.51, 5.38, -.08)]],
              '4c231e', style='wood')
        for sign, x, slope, r in [(-1, -10.37, .68, 6.04), (1, 9.6, -.08, 5.6)]:
            rings('Heartwood', [[point(x+t*sign, r*k, i*tau/n, slope) for i in range(n)]
                               for t, k in [(-.48, 1.01), (.18, 1), (.42, .93), (.43, .73)]],
                  'ffb854', style='wood')
            for rr in (.23, .53, .79):
                rings('Growth ring', [[point(x+sign*t, r*(rr+offset+.031*cos(3*a+rr)), a, slope)
                                      for a in [i*tau/n for i in range(n)]]
                                     for t, offset in [(.35, -.037), (.51, -.034), (.56, .012), (.37, .033)]],
                      'aa5322', style='wood', closed=True)
            for a in (-.64, 2.25):
                sweep('Split', [point(x+sign*.43, r*s, a+da, slope)
                                for s, da in [(.91, .025), (.73, -.08), (.52, -.045), (.43, .07)]],
                      [.21, .18, .089, .028], '60251b', 5, sub=1)
    with part('Branch', m@V((2.6, -3, 3.3))):
        axis = m@V((.22, -.72, .8)).normalized()
        p = m@V((3.48, -3.67, 3.33))
        rot = axis.to_track_quat('Z', 'Y').to_matrix()
        turn('Branch stub', p, [(0, 2.4), (2.1, 2.84), (3.7, 2.22), (5.91, 1.96), (6.2, 1.84)],
             '8d3f1b', 10, rot, 0, 'wood')
        disk(p+axis*6.22, 1.55, .29, 'f9a448', 10, .06, rot, 'Sapwood', 'wood')
        disk(p+axis*6.34, .62, .16, 'ae511b', 10, .05, rot, 'Pith', 'wood')
        sprig(p+axis*4.23, 4.96,-.38)
        W.moss(m@V((-2.53,1.4,6.84)),4.83,3.08,0,'8fba39')
        W.mushroom(m@V((-3.08,1.11,7.06)),1.92,-.21,small=True)


def chest():
    gold, shade, trim = 'f7b445', '914926', 'ffc653'
    bands = (-7.56, 7.56)
    with part('Case'):
        box('Carcass', (0, 0, 4.3), (21.7, 13.8, 8.6), '462431', .68, style='wood')
        for j, tint in enumerate(['8a301c', 'ac3f19', 'be511e']):
            box('Timber', (0, 0, 2.03+j*2.36), (21.95, 14.12, 2.35), tint, .27, style='wood')
        box('Plinth', (0, 0, .71), (22.42, 14.8, 1.42), 'bb6726', .38, style='metal')
        box('Rim', (0, 0, 8.22), (22.47, 14.77, 1.12), gold, .24, style='metal')
        for x in bands:
            box('Bindings', (x, 0, 4.46), (3.65, 14.79, 8.22), '522633', .36, style='wood')
            box('Brass', (x, 0, 4.47), (2.78, 15.14, 8.21), gold, .34, style='metal')
            for side in (-1, 1):
                for z in (2.47, 6.69):
                    disk((x, side*7.56, z), .48, .31, shade, 8, .09, rx(pi/2), 'Nail')
            disk((x, 7.37, 8.75), .73, 2.75, shade, 10, .12, ry(pi/2), 'Hinge')
        for sign in (-1, 1):
            box('Corner', (sign*10.61, 0, 4.36), (.92, 14.34, 7.23), '76271d', .19, style='wood')

    def arch(name, x, width, r1, r2, start, stop, steps, tint, bevel, style):
        angles = [start+(stop-start)*i/steps for i in range(steps+1)]
        profile = [(-r2*cos(a), r2*sin(a)) for a in angles]
        if r1:
            profile.extend([(-r1*cos(a), r1*sin(a)) for a in reversed(angles)])
        rings(name, [[(x+dx, y, z+9.16) for y, z in profile] for dx in (-width/2, width/2)],
              tint, bevel, style)

    with part('Lid', (0, 7.37, 8.75)):
        box('Lid lip', (0, 0, 9.12), (22.37, 14.52, .84), '602633', .16, style='wood')
        arch('Arch', 0, 21.68, 0, 6.67, 0, pi, 16, '521f25', .17, 'wood')
        for i, tint in enumerate(('ac3819', 'bf4018', 'd1531e', 'bd4017', 'd65421', 'b13918', '922319')):
            arch('Stave', 0, 21.94, 6.22, 7.03, i*pi/7+.003, (i+1)*pi/7-.003, 2, tint, .17, 'wood')
            if i in (1, 2, 3, 4, 5):
                a = (i+.63)*pi/7
                path = [(x, -6.98*cos(t), 9.16+6.98*sin(t)) for x in (-5.7, -2.7, 1.1, 4.8)
                        for t in [a+.031*cos(x+i)]]
                sweep('Grain', path, [.023, .123, .097, .028], 'f07a2c' if i % 2 else '803018', 5, 'wood', 1)
        for x in bands:
            arch('Binding', x, 3.82, 6.34, 7.31, 0, pi, 16, '491b22', .17, 'wood')
            arch('Brass strap', x, 2.96, 6.84, 7.68, 0, pi, 16, gold, .26, 'metal')
            for a in (.34, 1.1, 2, 2.79):
                disk((x, -7.64*cos(a), 9.16+7.64*sin(a)), .53, .37, shade, 8, .09, rx(pi/2-a), 'Nail')
            arch('End trim', 10.79 if x>0 else -10.79, .83, 5.77, 7.26, 0, pi, 14, 'db832a', .16, 'metal')
        arch('Clasp', 0, 3.28, 6.8, 7.42, .20, 1.37, 6, shade, .2, 'metal')
        arch('Tab', 0, 2.24, 6.84, 7.61, .32, 1.34, 6, trim, .21, 'metal')
        box('Escutcheon', (0,0,16.34), (5.64,5.64,.95), 'fcbe53', .41, rz(pi*.25), 'metal')
        turn('Enchanted latch', (0,0,16.63), [(0,2.78),(.74,2.64),(1.69,1.16)], '19eced', 4, style='gem')
        disk((0, -2.5, 16.34), .51, .42, shade, 8, .06, rx(.34), 'Rivet')

    with part('Lock', (0, -7.25, 10.4)):
        lock = V((0, -7.33, 10.07))
        m = rx(.91)
        outline = [(-3.25, -1.93), (0, -3.87), (3.25, -1.93),
                   (3.25, 2.19), (2.04, 3.24), (-2.04, 3.24), (-3.25, 2.19)]
        prism('Backplate', lock, outline, 1.81, '552135', .37, m, 'metal')
        prism('Lock', lock+m@Z*1.04, [(x*.92, y*.92) for x,y in outline], 1.03, trim, .3, m, 'metal')
        disk(lock+m@V((0, .51, 1.6)), 1.01, .24, '32172a', 12, .065, m, 'Keyhole', 'wood')
        prism('Key bit', lock+m@Z*1.67, [(-.74, -1.69), (.74, -1.69), (.35, .29), (-.35, .29)],
              .18, '32172a', .05, m, 'wood')
    tilt = rz(.31)
    for o, _, _ in W.parts:
        o.location = tilt@o.location
        o.data.transform(tilt.to_4x4())
        o.data.update()
    for key, (center, objects) in groups.items():
        groups[key] = (tilt@center, objects)


MAKERS = [crystal, gold, plant, stone, mushroom, bones, ham, wood, chest]


def setup(name):
    global groups
    groups = {}
    W.setup([f.__name__ for f in MAKERS].index(name)+1, 'Motif')
    W.scene.name = name
    W.mats.update(wood=W.mat('Satin wood', .78, .22), gold=W.mat('Native gold', .46, .38, .28),
                  gem=W.mat('Fluorite', .34, .37, .06), glaze=W.mat('Glaze', .68, .27))


if __name__ == '__main__':
    OUT.mkdir(parents=True, exist_ok=True)
    for name in sys.argv[sys.argv.index('--')+1:] or [item.__name__ for item in MAKERS]:
        setup(name)
        base()
        next(item for item in MAKERS if item.__name__ == name)()
        frame(name)
        paint()
        assemble(name)
