"""两位棋子的共用底座。Blender 场景中 +Z 向上，踩踏面高 18 厘米。"""
import math
import bpy
from math import cos, sin, pi, tau


def _finish(name, color, rough, metal=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = next(n for n in mat.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    rgb = [int(color[i:i+2], 16) / 255.0 for i in (0, 2, 4)]
    rgba = tuple((c / 12.92 if c < 0.04045 else ((c + 0.055) / 1.055)**2.4) for c in rgb) + (1.0,)
    shader.inputs['Base Color'].default_value = rgba
    shader.inputs['Roughness'].default_value = rough
    shader.inputs['Metallic'].default_value = metal
    mat.diffuse_color = rgba
    return mat


def _mesh(parent, name, pts, faces, mat):
    geom = bpy.data.meshes.new(name)
    geom.from_pydata(pts, [], faces)
    geom.materials.append(mat)
    geom.update()
    obj = bpy.data.objects.new(name, geom)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    return obj


def _lathe(parent, name, profile, mat):
    n = 96
    pts = [(r*cos(tau*i/n), r*sin(tau*i/n), h) for r,h in profile for i in range(n)]
    sides = [(k+i, k+(i+1)%n, k+n+(i+1)%n, k+n+i)
             for k in range(0, n*(len(profile)-1), n) for i in range(n)]
    obj = _mesh(parent, name, pts, sides + [tuple(reversed(range(n))), tuple(range(len(pts)-n,len(pts)))], mat)
    for poly in obj.data.polygons:
        poly.use_smooth = len(poly.vertices) == 4
    return obj


def _clip(loop, axis, limit, direction):
    out = []
    for a,b in zip(loop[-1:]+loop[:-1],loop):
        u = (a[axis]-limit)*direction
        v = (b[axis]-limit)*direction
        if (u>0) != (v>0):
            t = u/(u-v)
            out.append(tuple(a[i]+(b[i]-a[i])*t for i in (0,1)))
        if v>0:
            out.append(b)
    return out


def _tiles(hero):
    radius = 0.499
    if hero == 'lyste':
        # 短的外圈梯形砖环绕长砖，错开径向接缝。
        for i in range(14):
            start = (i+0.17)*tau/14
            outer = [(radius*cos(start+0.004+j*(tau/14-0.008)/8),
                      radius*sin(start+0.004+j*(tau/14-0.008)/8)) for j in range(9)]
            inner = [(0.391*cos(start+0.005+j*(tau/14-0.01)/8),
                      0.391*sin(start+0.005+j*(tau/14-0.01)/8)) for j in range(8,-1,-1)]
            yield outer+inner
        radius = 0.387
    disk = [(radius*cos(tau*(i+0.29)/104),radius*sin(tau*(i+0.29)/104)) for i in range(104)]
    rows = (-1,-0.56,-0.05,0.44,1)
    dividers = ((-0.16,),(0.28,),(-0.42,0.46),(0.08,))
    angle = 0.44 if hero == 'lyste' else -0.39
    for i,splits in enumerate(dividers):
        cuts = (-1.0,)+splits+(1.0,)
        for left,right in zip(cuts,cuts[1:]):
            loop = disk
            for axis,begin,end in ((0,left,right),(1,rows[i],rows[i+1])):
                loop = _clip(_clip(loop,axis,begin*radius+0.002,1),axis,end*radius-0.002,-1)
            yield [(x*cos(angle)-y*sin(angle),x*sin(angle)+y*cos(angle)) for x,y in loop]


def make_plinth(hero):
    """返回独立静止的底座根节点。"""
    parent = bpy.data.objects.new('Plinth', None)
    bpy.context.collection.objects.link(parent)
    parent.empty_display_size = 0.12
    dark = _finish('Basalt | plinth','322d41',0.39,0.15)
    seam = _finish('Basalt | reveal','231d30',0.44)
    mortar = _finish('Fired clay | grout','784634',0.72)
    colors = ['d58b5f','e29b69','d78a57','e99766'] if hero == 'lyste' else ['b97e55','c38c60','bc8154','ce9364']
    clays = [_finish('Fired clay | %02d'%i,c,0.53) for i,c in enumerate(colors)]
    _lathe(parent,'Basalt foot', [(0.544,0),(0.555,0.002),(0.561,0.007),(0.5625,0.014),
           (0.5625,0.020),(0.559,0.030),(0.526,0.105),(0.523,0.110),(0.518,0.113),
           (0.512,0.114),(0.503,0.114)],dark)
    _lathe(parent,'Inlaid rim',[(0.502,0.114),(0.504,0.115),(0.503,0.120),(0.501,0.121)],seam)
    _lathe(parent,'Terracotta bed',[(0.489,0.121),(0.493,0.124),(0.492,0.145)],mortar)
    for i,loop in enumerate(_tiles(hero)):
        # 清掉在砖缝交点附近几乎共点的圆弧采样，给倒角留出宽度。
        while len(loop)>3:
            idx = next((j for j,p in enumerate(loop) if math.dist(loop[j-1],p)<0.011),None)
            if idx is None: break
            def turn(j):
                a,b,c = loop[j-1],loop[j],loop[(j+1)%len(loop)]
                return abs((b[0]-a[0])*(c[1]-b[1])-(b[1]-a[1])*(c[0]-b[0]))
            loop.pop(idx-1 if turn(idx-1)<turn(idx) else idx)
        n = len(loop)
        pts = [(x,y,z) for z in (0.125,0.18) for x,y in loop]
        faces = [tuple(reversed(range(n))),tuple(range(n,2*n))]
        faces.extend((j,(j+1)%n,(j+1)%n+n,j+n) for j in range(n))
        tile = _mesh(parent, 'Paving %02d'%(i+1),pts,faces,clays[(i*3+i//3)%4])
        edge = tile.modifiers.new('Eased edges','BEVEL')
        edge.width = 0.0055
        edge.segments = 3
        edge.limit_method = 'ANGLE'
        edge.angle_limit = 0.19
        edge.harden_normals = True
        tile.modifiers.new('Stone normals', 'WEIGHTED_NORMAL')
    return parent
