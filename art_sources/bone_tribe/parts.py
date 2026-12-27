"""通用分件、烘焙与材质。模型局部坐标里朝前为 -Y，上为 Z。"""
import sys, bmesh
import tribe
sys.path[:0] = [str(tribe.src.parent / folder) for folder in ('woodland','market','twisted_vein')]
import build as W
from build import (V, M, I, Z, rx, ry, rz, polar, geo, box, turn, bulb, disk, rings,
                   prism, sweep, beam, leaf, hoop, pick, rnd, boulder, pi, tau, sin, cos, sqrt)
from model import move, stud, wood, gem, gbox, rgb, braid
F = rx(pi/2)
X = V((1,0,0))
Y = V((0,1,0))
O = V((0,0,0))
oak = ['985735','ae6940','a46339','9c5831','b77443']
red, ruby, blood = 'b64b36','a13e2d','7c3023'
bone, ivory, antler = 'f0c592','ffdaa5','d89d65'
rope, gold, iron, silver = 'eab874','f7ad24','6d606e','aca0ad'
dark, leather, tan = '4e2b22','965638','cb8551'
moss, lime = '729121','95b826'
slate = ['8d7681','7e6973','8e7580','907983']
lights = []

def tint(obj,k,p,t,n,c,j):
    top = max(0,n.z)
    if k in ('wood','hide','rope'):
        c *= .996+.039*cos(.48*p.x+.32*p.y+.08*p.z)+.018*sin(.95*p.x-.21*p.z)
        if k == 'hide':
            c += V((12,8,4))*top
    if k=='wood':
        c += V((8,6,3))*(.45+.55*t)
    if k in ('metal','gold','rock'):
        c += V((19,17,23))*top
    if obj.name.startswith(('Ivory','Horn','Tusk','Bone','Enamel')):
        c += V((13,11,9))*top
        c += V((1,-5,-10))*(1-t)
    if obj.name.startswith('Carved skull'):
        depth = obj.data.attributes['Hollow'].data[j].value
        c = c.lerp(rgb('512d20'),depth*.95)+V((13,11,8))*top
    if obj.name.startswith('Horn body'):
        depth = obj.data.attributes['Bore'].data[j].value
        c = c.lerp(rgb('472216'),depth)
    if obj.name.startswith(('Steel tooth','Jaw.')):
        c += V((19,17,20))
    if k == 'shell':
        c = rgb('aec9de')*(.83+.25*t)
    if k == 'glass':
        if obj.name.startswith(('Elixir','Meniscus','Bubble')):
            c = rgb(obj['enamel'])*(.84+.24*t) if obj.name.startswith('Elixir') else rgb(obj['enamel'])
        c *= .97+.17*t
        if obj.name.startswith('Glint'):
            c = rgb('fffde9')
    if k == 'sun':
        c = rgb('ffbe28').lerp(rgb('fff6a9'),1-t)
    if k == 'flare':
        c = rgb('ff6503').lerp(rgb('ffc810'),1-t)
    if k not in ('sun','flare'):
        for obj,radius,color in lights:
            v = obj.location*100-p
            c += color*max(0,1-v.length/radius)**2*(.43+.7*max(0,n.dot(v.normalized())))
    return c

def facet(k,c,n,b):
    c *= 1+(.28 if k == 'gem' else .12)*(.62*n.z-.71*n.x-.25*n.y)
    return c.lerp(rgb('fff6af' if k == 'gold' else 'ffdcd5'),.4) if b else c

def prepare():
    lights.clear()
    tribe.tint, tribe.facet = tint, facet
    W.mats.update(gold=W.mat('Merchant gold',.265,.57,.55),
                  gem=W.mat('Cut jewel',.19,.59,.21),
                  glass=W.mat('Enamel glass',.16,.58,.04),
                  flare=W.mat('Firelight',.72,.08,fire=(1,.094,.003)))
    shell = W.mat('Clear glass',.118,.68,.08)
    shell.surface_render_method = 'BLENDED'
    shell.use_backface_culling = True
    shader = next(n for n in shell.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
    shader.inputs['Alpha'].default_value = .13
    W.mats['shell'] = shell

def lift(start,floor=0):
    delta = floor*.01 - min(o.location.z+v.co.z for o,_,_ in W.parts[start:] for v in o.data.vertices)
    for obj,_,_ in W.parts[start:]:
        obj.location.z += delta

def align(a,b):
    return (V(b)-V(a)).to_track_quat('Z','Y').to_matrix()

def stone(p,r,h=None,d=None):
    boulder(p,r,d or .89*r,h or 1.18*r,rnd(-.55,.55),pick(slate),rnd(-.13,.14))

def timber(a,b,r,c=None,n=9,tip=1,edge=1.1):
    return turn('Hewn timber',a,[(0,r),((V(a)-V(b)).length,r*tip)],c or pick(oak),n,align(a,b),edge,'wood')

def plank(a,b,w,d,c=None,edge=1.45):
    # 竖板、横档与斜撑的宽面始终向前。
    a,b = V(a),V(b)
    axis = (b-a).normalized()
    side = Y.cross(axis).normalized()
    return box('Cross brace',(a+b)/2,(w,d,(b-a).length),c or pick(oak),edge,
               M([side,axis.cross(side),axis]).transposed(),'wood')

def trim(p,r,h,c=iron,m=I,k='metal',n=14,b=1):
    return disk(p,r,h,c,n,min(b,.42*h,.3*r),m,'Ferrule',k)

def sleeve(p,r,h,c=iron,m=I,k='metal',n=14,thickness=None):
    # 中空包边，端面内侧略作收口。
    t = thickness or min(r*.24,h*.39)
    bevel = min(h*.18,t*.4)
    return turn('Bound rim',p,[(-h/2,r-t),(-h/2,r),(h/2,r),(h/2,r-t)],c,n,m,bevel,k,True)

def rivets(p,r,number,size,m=I,c=silver,k='metal',phase=0):
    for j in range(number):
        a = tau*j/number+phase
        stud(V(p)+m@polar(a,r),size,m@rz(a+pi/2)@F,c,k)

def lash(p,r,t,m=I,c=rope,n=20):
    braid(p,r,t,m,n=max(n,round(5*r/t)))
    for j in (-1,-2):
        obj,_,k = W.parts[j]
        W.parts[j] = (obj,c if j==-1 else ''.join(f'{int(ch*.91):02x}' for ch in bytes.fromhex(c)),k)

def bindings(p,r,t,m=I,c=rope,cross=False):
    for s in (-1,1):
        lash(V(p)+m@Z*s*t*.80,r,t,m@ry(s*(.55 if cross else .092)),c)

def strap(p,w,h,c=red,m=I,k='hide'):
    # 一圈收边的宽皮条。
    trim(p,w,h,c,m,k,14,min(h*.17,w*.12))

def stitch(a,b,r=1.8,c=rope,out=(0,-1,0)):
    a,b = V(a),V(b)
    v = V(out)*r
    return sweep('Sinew',[a-v,a.lerp(b,.16)+v,(a+b)/2+v*1.36,a.lerp(b,.84)+v,b-v],
                 [r*.8,r,r,r,r*.8],c,7,'rope',1)

def tusk(path,r,c=bone,n=10):
    return sweep('Tusk',path,r,c,n,'matte',3,groove=.032)

def bone_shaft(a,b,r,knobs=(True,True),angle=0,c=bone):
    start = len(W.parts)
    length = (V(b)-V(a)).length
    turn('Bone shaft',O,[(0,1.38*r),(.12*length,1.11*r),(.3*length,.93*r),(.68*length,.91*r),
                          (.9*length,1.08*r),(length,1.33*r)],c,10,I,.51,'round')
    for flag,z,s in zip(knobs,[0,length],[-1,1]):
        if flag:
            for side in (-1,1):
                bulb((side*r*.81,0,z+s*r*.35),(r*1.12,r*1.27,r*1.35),c,ry(side*s*.42),9,'round','Bone joint')
        else:
            turn('Bone heel',(0,0,z),[(-r*.42,1.16*r),(-r*.35,1.32*r),(r*.39,1.29*r)],c,10,I,.57,'round')
    move(start,a,align(a,b)@rz(angle))

def flames(p,scale=1):
    # 外焰向侧边卷曲，前后各有较亮的焰心。
    start = len(W.parts)
    for x,y,h,r,bend,hot in [(0,2,51,17,11,False),(-16,0,34,11,-5,False),(17,2,28,10,7,False),
                              (-12,-8,27,9,3,True),(4,-10,38,12,8,True),(2,12,32,12,-4,True)]:
        path = [(x+dx*bend,y,h*t) for t,dx in [(0,0),(.22,.04),(.48,.04),(.79,.77),(1,.44)]]
        ob = sweep('Living flame',path,[r*v for v in [.56,1,.87,.46,.035]],'ff7a04',10,'sun' if hot else 'flare',2,axis=Z)
        if h == 51:
            lights.append((ob,73*scale,V((216,95,12))))
    move(start,p,I,scale)

def coin(p,r=14,m=I):
    turn('Doubloon',p,[(r*z,r*w) for z,w in [(-.26,.87),(-.23,.98),(.24,1),(.32,.92),
         (.32,.7),(.26,.64),(.19,.62)]],gold,16,m,.26,'gold')
    trim(V(p)+m@Z*r*.19,.55*r,.04*r,'ffd84a',m,'gold',14,.16)

def fold(name,sections,color,edge=1.1,style='hide'):
    # 布面只在折角和外缘滚边，减少布面三角面并避免连续曲面出现亮色格纹。
    ob = rings(name,sections,color,0,style)
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    edges = [e for e in bm.edges if e.calc_face_angle()>.94]
    bmesh.ops.bevel(bm,geom=edges,offset=.01*edge,segments=2,clamp_overlap=True,
                    affect='EDGES',material=1)
    bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.00001)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    assert all(e.is_manifold and e.is_contiguous for e in bm.edges),name
    if bm.calc_volume(signed=True)<0:
        bmesh.ops.reverse_faces(bm,faces=list(bm.faces))
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.update()
    return ob
