"""冥河墓穴共用的涂装、分件变换和细部。模型沿用 woodland 的厘米制。"""
from pathlib import Path
from contextlib import contextmanager
import json, sys
from math import exp, copysign, atan2, sin, cos, pi, tau, sqrt, radians, hypot
import bpy as B
import bmesh
from mathutils.bvhtree import BVHTree

src = Path(__file__).resolve().parent
out = src.parents[1]/"assets/props/styx_tomb"
sys.path[:0] = [str(src.parent/"woodland"), str(src.parent/"twisted_vein")]
import build as W
from build import (V, M, I, Z, rx, ry, rz, polar, geo, rings, box, turn, bulb, disk,
                   prism, sweep, beam, leaf, boulder, hoop, pick, rnd)
F = rx(pi/2)
O = (0,0,0)
X = V((1,0,0))
Y = V((0,1,0))
gold, light, bronze = 'f6ad43','ffcb58','c8782b'
stone, ash, dusk, pearl = '96899f','a799a7','6b6078','c3b0b1'
ivory, jade, plum, silk = 'ebc7a9','18d47d','6c3488','873c99'
green = ['719335','869e3a','779742','516d29']
lamps = []
labels = json.loads((src/'labels.json').read_text())
def code(i):
    return list(labels)[i-1]

# 横向包围宽度。低矮用品、花丛和建筑按同类现有摆件分档。
widths = [151,186,174,133,156,173,145,150,169,
          142,175,121,126,166,177,151,164,151,
          204,223,158,142,222,211,166,181,217,
          200,204,181,142,177,137,146,158,176]
yaw = [0,-.53,-.61,-.63,-.31,-.15,0,-.27,-.5,
       -.51,-.31,-.13,0,0,-.45,-.19,-.26,-.79,
       -.68,-.28,-.63,-.36,-.46,-.42,-.35,-.46,-.31,
       -.69,-.66,-.49,-.37,-.45,.02,0,0,-.04]
items = [(slug[5:],name,0,0,w,0) for (slug,name),w in zip(labels.items(),widths,strict=True)]
angles = dict(enumerate(yaw,1))
revisions = {}

def rgb(s):
    return V(tuple(bytes.fromhex(s)))

def tint(o,k,p,t,n,c,j):
    # 保留森林工具的局部射线遮蔽，另外画上石粉、受光边和烛光。
    grain = .034*sin(p.x*.31+p.y*.17+p.z*.19)+.018*cos(.63*p.x-.47*p.y+.22*p.z)
    if k=='rock':
        c *= 1+grain
        c += V((10,7,6))*max(0,n.z)
        if 'Wear' in o.data.attributes:
            edge=o.data.attributes['Wear'].data[j].value
            pigment=sin(p.x*.44+p.z*.23)*cos(p.y*.37-.14*p.x)
            c += V((7,6,8))*pigment
            c = c.lerp(rgb('ffe9d7'),edge*max(.03,.23+.17*pigment+.17*n.z))
    if k in ('metal','gold'):
        c += V((20,16,12))*max(0,n.z)
        c *= 1+grain*.5
    if k=='gem':
        c *= .79+t*.41
    if k=='round':
        c *= 1+grain*.75
    if o.name.startswith('Cranium'):
        c = c.lerp(rgb('422d2b'),o.data.attributes['Hollow'].data[j].value)
    if o.name.startswith(('Petal','Silk','Mantle')):
        c += V((15,6,12))*(max(0,n.z)+grain*3)
    if k=='ice':
        c = rgb('548bdf').lerp(rgb('afcfff'),.05+.8*t)
        c += V((25,23,20))*(.28+.42*n.z+grain*4+.39*cos(.6*p.y+.3*p.z))
        if o.name.startswith('Hoarfrost') and j%12 in (3,6,7):
            c = c.lerp(rgb('f4ffff'),.48)
    if k=='shell':
        return rgb('c3deff')
    if k=='sun':
        return rgb('ffcd4e').lerp(rgb('ff6c0a'),t)
    if k=='spirit':
        return c*(.76+.39*t)
    if k=='rune':
        return rgb('47ffd6')
    if k=='ember':
        return rgb('fff7ac')
    for src_obj,radius,color in lamps:
        delta = src_obj.location*100-p
        c += color*max(0,1-delta.length/radius)**1.65*(.57+.6*max(0,n.dot(delta.normalized())))
    return c

def facet(k,c,n,bevel):
    c *= 1+(.28 if k=='gem' else .116)*(.73*n.z-.91*n.x-.37*n.y)
    return c.lerp(rgb('fff5ae' if k=='gold' else 'eaffff'),.28) if bevel else c

def start(i):
    W.setup(i,code(i))
    lamps.clear()
    W.mats.update(gold=W.mat('Native gold',.34,.47,.41), gem=W.mat('Cut jewel',.2,.56,.17),
                  ice=W.mat('Enamel glass',.4,.24,.02), shell=W.mat('Clear glass',.28,.4,.01),
                  spirit=W.mat('Firelight',.48,.14,fire=(.005,.32,.19)),
                  ember=W.mat('Lamplight',.42,.17,fire=(1,.72,.09)))
    shell=W.mats['shell']
    shell.surface_render_method='BLENDED'
    shell.use_backface_culling=True
    next(n for n in shell.node_tree.nodes if n.type=='BSDF_PRINCIPLED').inputs['Alpha'].default_value=.22
    # 发光面本身保留两种色调，神火与墓道的反光另由灯源烘入周围石块。
    for key,s in [('sun',.72),('rune',.54)]:
        m=W.mats[key]
        next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED').inputs['Emission Strength'].default_value=s

def dress_stone():
    """给大块平面留出顶点色采样点，减少长三角面跨过石阶、拱顶时的纯色区域。"""
    for o,_,k in W.parts:
        if k!='rock' or not o.name.startswith(('Ashlar','Voussoir','Keystone','Ledger','Slipped lid','Coping','Dressed rim','Foot course','Rebate')):
            continue
        bm=bmesh.new()
        bm.from_mesh(o.data)
        bmesh.ops.triangulate(bm,faces=list(bm.faces))
        for _ in range(2):
            faces=[f for f in bm.faces if f.calc_area()>.021]
            if not faces:
                break
            bmesh.ops.poke(bm,faces=faces,center_mode='MEAN')
        # 磨边处暖白。内部面不改变轮廓和尺寸。
        wear=bm.verts.layers.float.new('Wear')
        for v in bm.verts:
            v[wear]=1.0 if all(f.material_index==1 for f in v.link_faces) else .0
        bm.to_mesh(o.data)
        bm.free()
        o.data.update()

def finish(i):
    dress_stone()
    # 保持雕刻的三轴比例，以旋转后的实际投影高度交给 woodland.finish。
    a=rz(angles[i])
    pts=[a@(v.co+o.location) for o,_,_ in W.parts for v in o.data.vertices]
    h=[p.z*cos(radians(23))+p.y*sin(radians(23)) for p in pts]
    height=widths[i-1]*(max(h)-min(h))/(max(p.x for p in pts)-min(p.x for p in pts))
    items[i-1]=(*items[i-1][:-1],height)
    W.finish(i,sys.modules[__name__])

@contextmanager
def group(p=O,m=I,s=1,floor=None):
    """在小件的局部坐标造型，再作为整体变换，保留可独立编辑的部件。"""
    start = len(W.parts)
    yield
    parts = W.parts[start:]
    for o,_,_ in parts:
        o.location=V(p)*.01 + m@o.location*s
        o.data.transform((m*s).to_4x4())
        o.data.update()
    if floor is not None:
        dz=.01*floor-min(v.co.z+o.location.z for o,_,_ in parts for v in o.data.vertices)
        for o,_,_ in parts:
            o.location.z+=dz

def block(p,d,c=stone,b=2.2,m=I,taper=1):
    return box('Ashlar',p,d,c,b,m,'rock',taper)

def trim(p,d,b=1.1,m=I,c=gold):
    return box('Gilt fillet',p,d,c,b,m,'gold')

def badge(p,outline,depth,c=gold,b=.85,m=F,k='gold'):
    return prism('Relief',p,outline,depth,c,b,m,k)

def frame(p,xy,inner,d,c=gold,m=F,b=.9,k='gold'):
    return rings('Rebate',[[V(p)+m@V((x,y,z)) for (x,y),z in
                  [(a,-d/2),(a,d/2),(a2,d/2),(a2,-d/2)]] for a,a2 in zip(xy,inner,strict=True)],c,b,k,True)

def lozenge(p,r,m=F,c=jade):
    rings('Brilliant',[[V(p)+m@V((x*r*t,y*r*1.31*t,z*r)) for x,y in [(1,0),(0,1),(-1,0),(0,-1)]]
          for t,z in [(.81,-.31),(1,0),(.055,.61)]],c,.26,'gem')

def finial(p,r,c=gold,m=I):
    turn('Pyramid',p,[(-r*.73,r*.47),(-r*.12,r),(r,r*.062)],c,4,m,r*.046,'gold',False,pi/4)

def coin(p,r=10,m=I):
    turn('Obol',p,[(0,.95*r),(.09*r,r),(.32*r,r),(.42*r,.9*r),(.42*r,.77*r),(.31*r,.69*r)],gold,16,m,.29,'gold')

def scar(points,r=.86,c='47394f'):
    sweep('Fissure',points,[r*(.09 if i in (0,len(points)-1) else 1) for i in range(len(points))],c,5,'matte',1)

def trace(o,guide,r=.82,c='8a6354',origin=None,direction=None):
    """沿石面或骨面投射发丝状裂口。"""
    vs=[(v.co+o.location)*100 for v in o.data.vertices]
    tree=BVHTree.FromPolygons(vs,[tuple(f.vertices) for f in o.data.polygons])
    pts=[]
    for a,b in zip(guide,guide[1:]):
        for j in range(4):
            q=V(a).lerp(V(b),j/4)
            axis=V(direction).normalized() if direction else (q-V(origin)).normalized()
            v,n,_,_=tree.ray_cast(q+axis*145,-axis)
            if v:
                pts.append(v-n*r*.28)
    if len(pts)>2:
        scar(pts,r,c)


def ice_layers(loops,edge=.62):
    core=rings('Hoarfrost',loops,'97baff',0,'ice')
    #沿外法线膨胀一层透亮冰壳，垂尖与覆盖面连成同一个实体。
    verts=core.data.vertices
    shell=[(v.co+core.location)*100+v.normal*edge for v in verts]
    geo('Rime',shell,[tuple(f.vertices) for f in core.data.polygons],'d3e5ff',0,'shell')

def frost(path,drops,depth=Y,h=5,n=32):
    """沿搁板/石檐的前缘铺冰。路径给出檐口和向内覆盖宽度，滴挂用归一化位置与长度。"""
    loops=[]
    for i in range(n+1):
        t=i/n
        seg=min(int(t*(len(path)-1)),len(path)-2)
        a,b=path[seg:seg+2]
        q=t*(len(path)-1)-seg
        x,y,z,w=[u+(v-u)*q for u,v in zip(a,b)]
        k=.13+.87*min(1,min(t,1-t)*9)**.55
        ripple=sin(t*17)+.45*cos(t*31)+.24*sin(t*49)
        d=h*(.76+.17*ripple)+sum(amt*exp(-((t-center)/spread)**2) for center,amt,spread in drops)
        v=V(depth)
        p=V((x,y,z))
        w*=k*(1+.084*ripple)
        d*=k
        f=h*k
        cross=[(w,-.54*f),(.98*w,.28*f),(.77*w,.79*f),(.43*w,f*(1.1+.19*ripple)),
               (.09*w,1.04*f),(-.64*f,.68*f),(-.89*f,-.03*f),(-.84*f,-.48*d),
               (-.62*f,-.93*d),(-.34*f,-d),(.01*f,-.66*d),(.08*w,-.54*f)]
        loops.append([p+v*u+Z*z for u,z in cross])
    ice_layers(loops,h*.031)

def crown_mark(p,r,m=F,ornate=False,jewel=False,c=gold):
    pts=[(-.81,-.39),(-1,.42),(-.49,.03),(0,.89),(.49,.03),(1,.42),(.81,-.39)]
    if ornate:
        pts=[(-.82,-.44),(-1,.55),(-.71,.26),(-.74,.1),(-.64,.015),(-.4,.025),(-.3,.18),(-.33,.3),
             (-.43,.38),(0,.93),(.43,.38),(.33,.3),(.3,.18),(.4,.025),(.64,.015),(.74,.1),(.71,.26),(1,.55),(.82,-.44)]
    with group(p,m,r):
        badge(O,pts,.19,c,.041,I)
        if jewel:
            badge((0,-.03,.12),[(0,.51),(.41,0),(0,-.51),(-.41,0)],.19,bronze,.035,I)
            lozenge((0,-.03,.23),.32,I)

def shield(p,r,m=F,gem=False):
    shape=[(0,1.11),(.35,.94),(.68,.84),(1,.78),(.946,.02),(.85,-.38),(.56,-.8),(.28,-1.07),
           (0,-1.29),(-.28,-1.07),(-.56,-.8),(-.85,-.38),(-.946,.02),(-1,.78),(-.68,.84),(-.35,.94)]
    with group(p,m,r):
        frame(O,shape,[(x*.833,y*.833) for x,y in shape],.22,gold,I,.021)
        # 盾身折面在中轴处隆起，包边背面仍有握带。
        loops=[[(x*s,y*s,z-.13*abs(x)) for x,y in shape] for s,z in [(.842,-.069),(.88,.104),(.8,.182),(.45,.2),(.035,.25)]]
        rings('Escutcheon',loops,'622b7e',0,'matte')
        crown_mark((0,.02,.235),.595,I,True,gem)


def arch(y,z,ri,ro,d,n=5,c=stone,key=True):
    for i in range(n):
        center=key and i==n//2
        a,b=pi*i/n+.002,pi*(i+1)/n-.002
        angles=[a,(a+b)/2,b]
        lo,hi=ri-3*center,ro+4*center
        pts=[(r*cos(u),r*sin(u)) for r,arc in [(lo,angles),(hi,angles[::-1])] for u in arc]
        prism('Keystone' if center else 'Voussoir',(0,y,z),pts,d+6*center,pick([c,ash]) if not center else ash,1.53,F,'rock')

