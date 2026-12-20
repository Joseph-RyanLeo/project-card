"""在独立 Blender 后台进程运行。厘米建模，独立文件内以米为单位。"""
import bpy as B, bmesh, math, random, sys, json
from math import pi,cos,sin,atan2,sqrt,radians
from mathutils import Vector as V, Matrix as M
from mathutils.bvhtree import BVHTree
from mathutils.geometry import barycentric_transform
from pathlib import Path
src=Path(__file__).resolve().parent
sys.path.insert(0,str(src))
from catalog import items,code
if not B.app.background: raise RuntimeError("仅用于后台新场景")
out=src.parents[1]/"assets/props/woodland"
R=random.Random()
rnd=R.uniform
pick=R.choice
tau=pi*2
def rx(a):return M.Rotation(a,3,'X')
def ry(a):return M.Rotation(a,3,'Y')
def rz(a):return M.Rotation(a,3,'Z')
I=M.Identity(3)
Z=V((0,0,1))
def polar(a,r,z=0):return V((cos(a)*r,sin(a)*r,z))
def mat(name,rough,shine,metal=0,fire=None):
    m=B.data.materials.new(name)
    m.use_nodes=True
    n=m.node_tree.nodes
    v=n.new('ShaderNodeVertexColor')
    v.layer_name='Pigment'
    v.location=(-470,200)
    p=next(x for x in n if x.type=='BSDF_PRINCIPLED')
    m.node_tree.links.new(v.outputs[0],p.inputs['Base Color'])
    p.inputs['Roughness'].default_value=rough
    p.inputs['Specular IOR Level'].default_value=shine
    p.inputs['Metallic'].default_value=metal
    if fire:
        p.inputs['Emission Color'].default_value=(*fire,1)
        p.inputs['Emission Strength'].default_value=1.2
    return m
def setup(i,asset_id=None):
    global scene,col,parts,mats,parent
    B.ops.wm.read_factory_settings(use_empty=True)
    B.context.preferences.filepaths.save_version=0
    scene=B.context.scene
    scene.unit_settings.system='METRIC'
    scene.view_settings.view_transform='Standard'
    scene.world=B.data.worlds.new('Soft ambient')
    scene.world.color=(.45,.5,.6)
    col=B.data.collections.new(asset_id or code(i))
    scene.collection.children.link(col)
    parent=B.data.objects.new(asset_id or code(i),None)
    parent.empty_display_size=.05
    col.objects.link(parent)
    parts=[]
    R.seed(336+i)
    stone_rand.seed(864+i)
    mats=dict(matte=mat('Dry paint',.78,.14),rock=mat('Stone',.94,.04),
              metal=mat('Polished',.33,.49,.42),sun=mat('Lantern',.57,.2,fire=(1,.37,.025)),
              rune=mat('Verdigris',.52,.26,fire=(.002,.60,.76)),blue=mat('Firefly',.72,.13,fire=(.006,.16,.58)))
def geo(name,verts,faces,c,b=0,style='matte'):
    mesh=B.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    bm=bmesh.new()
    bm.from_mesh(mesh)
    if name=='Buttress':
        bmesh.ops.bisect_plane(bm,geom=list(bm.verts)+list(bm.edges)+list(bm.faces),
             plane_co=(0,0,.25),plane_no=(0,0,1),clear_inner=True,dist=.0001)
        bmesh.ops.holes_fill(bm,edges=[e for e in bm.edges if e.is_boundary])
    if style=='rock' and b:
        bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=b*.92)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    if b:
        bmesh.ops.bevel(bm,geom=list(bm.edges)+list(bm.verts),offset=b,segments=2 if b>=.8 else 1,affect='EDGES',clamp_overlap=True,material=1)
    if name=='Fractured stone' and parent.name in ('10_waystone','33_shrine'):
        # 扁平基石的窄角倒角可能反折，只保留外凸轮廓。
        bmesh.ops.delete(bm,geom=list(bm.faces),context='FACES_ONLY')
        bmesh.ops.delete(bm,geom=list(bm.edges),context='EDGES_FACES')
        bmesh.ops.convex_hull(bm,input=list(bm.verts))
        bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
        bmesh.ops.dissolve_limit(bm,angle_limit=.01,verts=list(bm.verts),edges=list(bm.edges))
    bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.001)
    bmesh.ops.dissolve_degenerate(bm,edges=list(bm.edges),dist=.001)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    assert all(e.is_manifold and e.is_contiguous for e in bm.edges),name
    assert all(v.link_edges for v in bm.verts),name
    if bm.calc_volume(signed=True)<0: bmesh.ops.reverse_faces(bm,faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    o=B.data.objects.new(name,mesh)
    col.objects.link(o)
    o.parent=parent
    centre=sum((v.co for v in mesh.vertices),V())/len(mesh.vertices)
    for v in mesh.vertices:v.co=(v.co-centre)*.01
    o.location=centre*.01
    mesh.materials.append(mats.get(style,mats['matte']))
    mesh.update()
    parts.append((o,c,style))
    return o
def rings(name,loops,c,b=0,style='matte',closed=False):
    n=len(loops[0])
    fs=[]
    for j in range(len(loops) if closed else len(loops)-1):
        k=(j+1)%len(loops)
        fs.extend([(j*n+i,j*n+(i+1)%n,k*n+(i+1)%n,k*n+i) for i in range(n)])
    if not closed:fs.extend([tuple(reversed(range(n))),tuple(range((len(loops)-1)*n,len(loops)*n))])
    return geo(name,sum(loops,[]),fs,c,b,style)
def box(name,p,d,c,b=1,rot=I,style='matte',taper=1):
    return rings(name,[[V(p)+rot@V((x*d[0]*k/2,y*d[1]*k/2,z*d[2]/2)) for x,y in [(-1,-1),(1,-1),(1,1),(-1,1)]] for z,k in [(-1,1),(1,taper)]],c,b,style)
def turn(name,p,profile,c,n=12,rot=I,b=0,style='matte',closed=False,phase=0):
    return rings(name,[[V(p)+rot@V((r*cos(i*2*pi/n+phase),r*sin(i*2*pi/n+phase),z)) for i in range(n)] for z,r in profile],c,b,style,closed)
def disk(p,r,h,c,n=12,b=.6,rot=I,name='Stud',style='metal'):
    return turn(name,p,[(-h/2,r),(h/2,r)],c,n,rot,b,style)
def beam(name,p,q,w,d,c,b=1,style='matte'):
    v=V(q)-V(p)
    return box(name,(V(p)+V(q))/2,(w,d,v.length),c,b,v.to_track_quat('Z','Y').to_matrix(),style)
def line(name,p,q,r,c,n=7):
    v=V(q)-V(p)
    return disk((V(p)+V(q))/2,r,v.length,c,n,0,v.to_track_quat('Z','Y').to_matrix(),name,'matte')
def hoop(p,r,t,c,rot=I,n=16):
    return turn('Rim',p,[(t*sin(j*pi/3),r+t*cos(j*pi/3)) for j in range(6)],c,n,rot,0,'metal',True)
from itertools import combinations
stone_rand=random.Random(960)
def grow_moss(obj,field,span,origin=None):
    """沿宿主三角面切出苔缘，苔面与原表面共用边界，不留第二层底面。"""
    mesh=obj.data
    bm=bmesh.new()
    bm.from_mesh(mesh)
    for v in bm.verts:
        v.co=(v.co+obj.location)*100
    # 保留原有石块的斜面和倒角，仅在苔线附近加密。
    bmesh.ops.triangulate(bm,faces=list(bm.faces))
    base=parent.name in ('10_waystone','33_shrine')
    for _ in range(1 if base else 3):
        edges=[e for e in bm.edges if e.calc_length()>span*.49
               and max(field(v.co) for v in e.verts)>-span*.19]
        if not edges:break
        bmesh.ops.subdivide_edges(bm,edges=edges,cuts=1,use_grid_fill=True)
        bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>3])
    # 把高度差暂作 Z 轴，在每个三角面上插值求交后恢复其三维坐标。
    rest=bm.verts.layers.float_vector.new('rest')
    for v in bm.verts:
        v[rest]=v.co.copy()
        v.co.z=field(v.co)
    for band in ((0,.11) if base else (0,.052,.14)):
        bmesh.ops.bisect_plane(bm,geom=list(bm.verts)+list(bm.edges)+list(bm.faces),
                              plane_co=(0,0,band*span),plane_no=(0,0,1),dist=.001)
    for f in bm.faces:
        if f.calc_center_median().z>0:
            f.material_index=2
    for v in bm.verts:
        # 苔缘厚度连续减到零，内侧随高度轻微隆起。
        t=min(1,max(0,v.co.z/(span*.14)))
        p=v[rest].copy()
        if origin is not None:
            offset=p-V(origin)
            offset.z=0
            p+=offset.normalized()*(span*.059*min(1,2.45*t)*(1-.24*t))
        p.z+=span*.079*t*t
        v.co=p
    bm.verts.layers.float_vector.remove(rest)
    bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.012)
    bmesh.ops.dissolve_degenerate(bm,edges=list(bm.edges),dist=.006)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    assert all(e.is_manifold and e.is_contiguous for e in bm.edges),obj.name
    assert any(f.material_index==2 for f in bm.faces),obj.name
    assert any(len({f.material_index==2 for f in e.link_faces})==2 for e in bm.edges)
    for v in bm.verts:
        v.co=v.co*.01-obj.location
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    obj['moss']=True
    if mesh.materials[0]!=mats['matte']:
        mesh.materials.append(mats['matte'])


def stone_moss(obj,origin,w,d,h,rot,normal,depth):
    # 跟随石头自身的顶面坡度，让苔线沿棱角自然向下延伸。
    local=rot.transposed()
    def field(p):
        x,y,z=local@(p-V(origin))
        u=(x-(.12*z if w>35 else 0))/w
        v=y/d
        a=atan2(v,u)
        t=z/h+normal.x*u+normal.y*v
        wave=.075*sin(5*a+.07*w)+.047*cos(8*a+1.7)+.032*sin(3*a)
        return h*(t-1+depth+wave*min(1,u*u+v*v))
    grow_moss(obj,field,min(w,d,h*1.35),origin)


def boulder(p,w,d,h,angle,c,tilt=0.0,cover=0):
    # Intersect the base and irregular fracture planes in local space.
    uniform=stone_rand.uniform
    planes=[((0,0,-1),0),((tilt,uniform(-.17,.16),1),1)]
    for j in range(4):
        a=j*pi/2+uniform(-.1,.1)
        planes.append(((cos(a),sin(a),uniform(-.1,.25)),uniform(.9,1.04)))
        a+=uniform(.57,.9)
        planes.append(((cos(a),sin(a),uniform(-.13,.24)),uniform(.98,1.24)))
    for j in range(4):
        a=(j+uniform(-.35,.35))*pi/2
        t=uniform(.62,1.21) if w>26 else uniform(.44,1.06)
        planes.append(((cos(a)*t,sin(a)*t,1),uniform(.95,1.16)+(.30 if w>26 else .44)*t))
    planes=[(V(normal),v) for normal,v in planes]
    vs=[]
    for subset in combinations(planes,3):
        mat=M([n for n,v in subset])
        if abs(mat.determinant())<.0001:continue
        q=mat.inverted()@V([v for n,v in subset])
        if all(n.dot(q)<=v+1e-5 for n,v in planes) and all((q-j).length>.0001 for j in vs):vs.append(q)
    faces=[]
    for n,v in planes:
        ids=[i for i,q in enumerate(vs) if abs(n.dot(q)-v)<.00005]
        if len(ids)<3:continue
        centre=sum((vs[i] for i in ids),V())/len(ids)
        u=n.orthogonal().normalized()
        t=n.normalized().cross(u)
        faces.append(sorted(ids,key=lambda i:atan2((vs[i]-centre).dot(t),(vs[i]-centre).dot(u))))
    rot=rz(angle)
    points=[V(p)+rot@V((q.x*w+(.12*q.z*h if w>35 else 0),q.y*d,q.z*h)) for q in vs]
    bevel=min(2.2,.113*min(w,d))
    if parent.name in ('10_waystone','33_shrine'):
        bevel=min(bevel,h*.06)
    obj=geo('Fractured stone',points,faces,c,bevel,'rock')
    if cover:
        stone_moss(obj,p,w,d,h,rot,planes[1][0],cover)
def rock(p,r,h=None,c=None,cover=0):
    h=h or r*stone_rand.uniform(.97,1.53)
    boulder(p,r,r*stone_rand.uniform(.75,.99),h,stone_rand.uniform(-pi,pi),c or stone_rand.choice(stone),stone_rand.uniform(-.21,.21),cover)


stone=['878184','817b79','a09485','89837d','858081','988e7d']
greens=['75c63e','9cd33c','59b839','82bc2c']
jade=['289558','239862','1c8a61','4eaa43','3cae57']
bark=['ab5e32','985532','bb6d36','96532b']
def bulb(p,d,c,rot=I,n=10,style='round',name='Seed'):
    loops=[]
    for a in [-1.36,-.94,-.48,0,.48,.94,1.36]:
        loops.append([V(p)+rot@(V((d[0]*cos(t)*cos(a),d[1]*sin(t)*cos(a),d[2]*sin(a)))) for t in [i*tau/n for i in range(n)]])
    return rings(name,loops,c,0,style)
def prism(name,p,xy,d,c,b=1,rot=I,style='wood'):
    return rings(name,[[V(p)+rot@V((x,y,z)) for x,y in xy] for z in (-d/2,d/2)],c,b,style)
def sweep(name,path,r,c,n=9,style='round',sub=2,groove=0,axis=None):
    # 平行移动截面，沿弯曲中心线雕出根、枝和藤蔓。
    pts=[V(p) for p in path]
    rs=r if isinstance(r,(list,tuple)) else [r]*len(pts)
    ls=[]
    for i in range(len(pts)-1):
        a,b,d,e=pts[max(i-1,0)],pts[i],pts[i+1],pts[min(i+2,len(pts)-1)]
        for j in range(sub):
            t=j/sub
            ls.append((b+.5*t*((d-a)+t*((2*a-5*b+4*d-e)+t*(3*b-a-3*d+e))),rs[i]+(rs[i+1]-rs[i])*t))
    ls.append((pts[-1],rs[-1]))
    loops=[]
    for k,(p,w) in enumerate(ls):
        # 急弯的拱根使用平行截面，内侧不会折返。
        v=axis if axis is not None else (ls[min(k+1,len(ls)-1)][0]-ls[max(0,k-1)][0]).normalized()
        if k==0:u=V((0,-1,0)) if abs(v.y)<.91 else V((1,0,0))
        u=(u-v*u.dot(v)).normalized()
        y=v.cross(u)
        l=[]
        for j in range(n):
            a=tau*j/n
            t=a+groove*.43*k
            l.append(p+(cos(t)*u+sin(t)*y)*w*(1+groove*cos(5*a)))
        loops.append(l)
    return rings(name,loops,c,0,style)
def leaf(p,a,length,w,h,arch,c,tilt=0,cut=False,rib=False):
    # 饱满叶背、折脊以及叶缘缺口，叶尖和叶根都有厚度。
    m=rz(a)@rx(tilt)
    loops=[]
    prof=[(0,.14),(.19,.68),(.42,1),(.57,.98),(.61,.92),(.67,.87),(.81,.61),(.97,.18),(1,.045)]
    for j,(t,k) in enumerate(prof):
        centre=V(p)+m@V((length*t,0,h*t+4*t*(1-t)*arch))
        cross=[(-1,-.09),(-.91,.06),(-.32,.24),(0,.34),(.33,.22),(.94,.04),(1,-.10),(.68,-.29),(0,-.36),(-.66,-.27)]
        loops.append([centre+m@V((0,w*k*y*(.58 if cut and j==4 and y<-.5 else 1),w*k*z)) for y,z in cross])
    rings('Folded leaf',loops,c,0,'leaf')
    if rib:
        sweep('Midrib',[l[3] for l in loops[:-1]],[w*f for f in [.02,.04,.045,.042,.038,.03,.02,.008]],'b6d952',5,'leaf',1)
def tuft(p,l,n=5,a=0):
    for i in range(n):
        leaf(p,a+tau*i/n,l*rnd(.64,1.04),l*.28,l*rnd(.18,.82),l*.23,pick(jade+greens),rnd(-.32,.32))
def pad(x,y,r,h=10,carpet=False):
    rock((x,y,0),r*.76,h,'7a7264',.31 if carpet else 0)
    for i in range(9):
        a=i*tau/9
        p=V((x,y,.12+i*.064))+polar(a,r*.72)
        rock(p,r*rnd(.23,.35),h*rnd(.6,1.12),cover=.33 if carpet and i%3!=1 else 0)
        if i%3!=1:
            tint=pick(['80a132','699235','799730'])
            if not carpet:bulb(p+Z*h*.73,(r*.25,r*.24,h*.5),tint,n=8,name='Moss')
    if not carpet:bulb((x,y,h*.73),(r*.9,r*.89,h*.62),'779934',n=14,name='Moss')
def mushroom(p,r,a,blue=False,small=False):
    m=ry(a)
    cream='9cf6f8' if blue else 'ffdb9b'
    turn('Stem',p,[(0,.26*r),(.14*r,.39*r),(.55*r,.34*r),(.96*r,.23*r),(1.33*r,.3*r),(1.49*r,.43*r)],cream,13,m,0,'round')
    turn('Gills',p,[(1.32*r,.27*r),(1.46*r,.74*r),(1.56*r,.9*r)],'48e9ff' if blue else 'ffa452',16,m,0,'round')
    prof=[(1.48,.62),(1.5,.94),(1.59,1),(1.74,.97),(1.92,.8),(2.13,.58),(2.25,.36),(2.3,.13)]
    rings('Velvet cap',[[V(p)+m@polar(t,r*k*(1+.027*cos(5*t)),r*(z+.037*cos(3*t)*k)) for t in [i*tau/18 for i in range(18)]] for z,k in prof],
          '187ff8' if blue else ('ff7524' if small else 'e43829'),0,'blue' if blue else 'round')
    if small:return
    for j in range(7):
        t=tau*j/7-.42
        k=.78 if j%2==0 else .56
        s=r*rnd(.103,.191)
        bulb(V(p)+m@polar(t,r*k,r*(1.9 if k>.7 else 2.10)),(s,s,r*.062),'7cffff' if blue else 'ffdf89',m@rz(t)@ry(.77 if k>.7 else .57),8,'rune' if blue else 'round','Spot')
    bulb(V(p)+m@V((0,0,r*2.28)),(r*.24,r*.2,.06*r),'8dffff' if blue else 'ffe499',m,10,'rune' if blue else 'round','Spot')
def caps(blue):
    pad(0,0,48,14)
    mushroom((-15,5,13),39 if blue else 40,-.09,blue)
    mushroom((21,-14,11),22,.29,blue)
    if blue:mushroom((4,-26,12),11,-.2,True)
    tuft((-29,-16,15),17,4)
    tuft((25,16,14),18,4)


def roots(r,count=7):
    for j in range(count):
        a=tau*j/count+.14
        l=r*rnd(1.62,2.28)
        sweep('Buttress',[polar(a+.22,r*.48,r*1.45),polar(a+.15,r*.73,r*.77),polar(a,r*1.24,.42*r),polar(a-.09,l,.09*r)],
              [r*.51,r*.55,r*.43,r*.105],pick(bark),11,'bark',3,.095)
def pine(young):
    r=18 if young else 25
    roots(r,6)
    turn('Fluted trunk',(0,0,0),[(0,r*1.2),(14,r),(38,r*.8),(85,r*.7),(183,9)],'935130',13,I,0,'bark')
    # 每一层针叶分成独立翘起的枝尖。
    tiers=[(54,64,89,10),(99,52,75,9),(144,39,77,8)] if young else [(70,94,103,12),(127,76,92,11),(181,56,73,9),(220,40,75,8)]
    for j,(z,w,h,n) in enumerate(tiers):
        color=['16736b','13896b','23a066','44b966'][j+int(young)]
        peak=j==len(tiers)-1
        origin=V((-j*2,0,z))
        turn('Crown',origin,[(10,w*.32),(20,w*.48),(.49*h,w*.19),(.78*h,w*.066),(h,.6)],color,16,I,0,'leaf')
        for m in range(n):
            a=m*tau/n+j*.64
            length=w*rnd(.80,1.12)
            z0=rnd(-14,11)
            layers=[]
            for t,k in [(0,.04),(.19,.31),(.45,.68),(.68,1),(.83,.94),(.94,.51),(1,.07)]:
                center=origin+polar(a,length*(.002+.99*t**1.73),h*(1-t)**1.28+z0*t+5*t**8)
                wide=k*w*3.89/n
                loops=[]
                for i in range(10):
                    v=i*tau/10
                    loops.append(center+rz(a)@V((cos(v)*wide*.34,sin(v)*wide,wide*(cos(v)*.42-.38*sin(v)**2))))
                layers.append(loops)
            rings('Fir bough',layers,pick([color,color,['17696f','138466','219263','36ab58'][j]]),0,'leaf')
def crown(p,r,a):
    bulb(p,(.72*r,.73*r,.43*r),'146e55',n=13,name='Canopy')
    for j,(z,h,ln,wide,n) in enumerate([(.16,-.54,1,.38,10),(.39,-.36,.93,.37,9),(.56,-.23,.71,.31,7)]):
        for k in range(n):
            angle=a+tau*k/n+j*.36+rnd(-.09,.09)
            c=pick([['167768','148678','1c9260'],['289c5a','269e6f','4bc349'],['80cf38','59c646','62bb49']][j])
            leaf(V(p)+Z*z*r,angle,ln*r*rnd(.87,1.11),wide*r,h*r*rnd(.82,1.21),r*.13,c,rnd(-.24,.24),True,j==2)
def leafy_crown(p,r,a):
    # 用宽厚的大片叶围合树冠。每片只有五道六边截面，脊线由涂装表现。
    layers=[(.23,-.65,1.02,.49,8),(.54,-.40,.84,.44,6)]
    bulb(p,(.62*r,.62*r,.37*r),'177454',n=9,name='Inner foliage')
    for j,(z,h,length,width,count) in enumerate(layers):
        palette=[('187c69','1b8f68','269464'),('56b746','72c83c','43b855')][j]
        for k in range(count):
            m=rz(a+tau*k/count+j*.46+rnd(-.075,.075))@rx(rnd(.04,.16))
            ln=length*rnd(.93,1.09)
            drop=h*rnd(.84,1.15)
            sections=[]
            for t,w in [(0,.14),(.34,.83),(.62,1),(.85,.62),(1,.065)]:
                center=V(p)+Z*z*r+m@V((ln*r*t,0,r*(drop*t+.54*t*(1-t))))
                sections.append([center+m@V((0,y*width*w*r,d*width*w*r))
                    for y,d in [(-1,-.04),(-.74,.27),(0,.45),(.79,.22),(1,-.08),(0,-.51)]])
            rings('Canopy leaf',sections,pick(palette),0,'leaf')


def trunk(path,r):
    # 七条根脊在同一张连续表面上收束成扭干，靠地的截面展开为不等长的根须。
    reach=[rnd(.83,1.24) for _ in range(7)]
    loops=[]
    def section(center,waist,ridge,phase):
        ring=[]
        for k in range(42):
            a=k*tau/42
            crest=(.5+.5*cos(7*a))**1.6
            size=waist+ridge*crest*reach[((k+3)//6)%7]
            ring.append(center+polar(a+phase,size))
        loops.append(ring)
    origin=V(path[1])*.64
    for z,w,d,spin in [(0,1.25,1.03,0),(.13,1.24,.95,.02),(.36,1.13,.76,.07),
                       (.67,1,.4,.15),(1,.91,.23,.23),(1.23,.89,.16,.30)]:
        center=origin*(z/1.23)**1.6
        center.z=z*r
        section(center,w*r,d*r,spin)
    # 对树干中心线做分段插值，木纹一直延续到枝杈内。
    points=[V(p) for p in path[1:]]
    points[0]=center
    for j in range(len(points)-1):
        a,b,c,d=(points[max(0,j-1)],points[j],points[j+1],points[min(j+2,len(points)-1)])
        for step in range(1,4):
            t=step/3
            p=b+.5*t*((c-a)+t*((2*a-5*b+4*c-d)+t*(3*b-a-3*c+d)))
            u=(j+t)/(len(points)-1)
            section(p,r*(.87-.54*u),r*(.16-.083*u),.33+u*1.44)
    rings('Rooted trunk',loops,'a95c31',0,'trunk')


def oak(i):
    r=[31,20,14][i]
    path=[(0,0,0),(-3,0,24),(12,0,68),(-14,2,110),(-6,5,156),(16,0,193)]
    if i==1:path=[(0,0,0),(7,1,36),(-14,4,68),(-5,4,110),(20,2,140)]
    if i==2:path=[(0,0,0),(5,0,24),(-9,0,42),(7,0,66),(6,0,97)]
    trunk(path,r)
    clusters=[ [(-87,0,164,63),(84,7,175,65),(-58,33,214,61),(58,31,218,56),(2,-25,202,76),(-4,1,242,73)],
        [(-45,-4,110,49),(40,8,130,50),(-4,-12,143,45),(6,11,169,43)],
        [(-29,0,82,35),(29,2,83,36),(3,2,104,41)] ][i]
    for j,(x,y,z,w) in enumerate(clusters):
        start=V(path[2 if j<2 else 3])
        if j<4:
            sweep('Bough',[start,(x*.38,y*.55,z*.64),(x*.8,y*.76,z*.72),(x,y,z*.91),(x,y,z)],
                  [r*.58,r*.5,r*.37,r*.27,r*.19],pick(bark),9,'bark',2,.11)
        leafy_crown((x,y,z),w,rnd(0,3))
    for k in range(7):
        a=tau*k/7+.54
        p=polar(a,r*rnd(1.30,1.52))
        rock(p,r*rnd(.32,.49))
        if k%2:tuft(p+Z*r*.1,r*.7,3,a)
def moss(p,r,d,z,c='8fb632'):
    phases=[(i*tau/32) for i in range(32)]
    loops=[]
    for w,h in [(.54,-.32),(.96,-.19),(1,-.05),(.89,.065),(.61,.18),(.22,.23)]:
        loop=[]
        for a in phases:
            rad=w*(1+.059*sin(5*a)+.05*cos(3*a))
            low=(.17*cos(6*a)+.072*cos(9*a))*(w**3 if h<0 else .18)
            loop.append(V(p)+V((r*rad*cos(a),d*rad*sin(a),z+r*(h+low))))
        loops.append(loop)
    rings('Dripping moss',loops,c,0,'leaf')
def bluff(i):
    if i==9:
        for j,(x,y,r,d,h,z) in enumerate([(0,2,43,33,33,0),(-4,0,32,24,29,30),(0,-1,17,15,21,56)]):
            boulder((x,y,z),r,d,h,j*.48,'a69e8c',-.07,.32 if j==0 else 0)
        rock((1,-27,.3),18,19)
        rock((-32,7,.52),17,20)
        return
    stones=[(-36,12,55,49,110),(46,-4,42,39,79),(-12,-41,33,25,31),(-96,-22,15,17,22),(78,16,19,22,30)] if i==7 else [(9,8,27,25,57),(-19,-9,22,20,30),(35,-8,15,19,19)]
    for j,(x,y,r,d,h) in enumerate(stones):
        cover=(.235 if j<2 else .41) if j<3 and (j!=1 or i==7) else 0
        boulder((x,y,j*.12),r,d,h,.25-j*.49,pick(stone),-.15,cover)
    tuft((-20,-16,5),18)


def vine(path,r):
    sweep('Ivy',path,r,'7e6029')
    for j in range(1,len(path)-1):
        p=V(path[j])
        for side,k in [(1 if j%2 else -1,1),(-1 if j%2 else 1,.68)]:
            m=ry(-side*.56)
            loops=[]
            for z,w in [(0,.3),(.65,1.9),(1.65,2.26),(2.78,1.98),(4,1.12),(5.6,.09)]:
                loops.append([p+m@V((w*cos(a),-.43*w*sin(a)-1-.39*z,-z))*r*k for a in [t*tau/10 for t in range(10)]])
            rings('Ivy heart',loops,pick(greens if k==1 else jade),0,'leaf')
            sweep('Ivy vein',[p+m@V((0,d,-z))*r*k for z,d in [(0,-1),(1.65,-2.53),(2.78,-2.82),(4,-3),(5.34,-3.08)]],[.22,.97,.77,.5,.09],'b6dc50',6,'leaf',1)
def spiral(p,r,t,tail=False):
    pts=[]
    for j in range(33):
        a=(pi*.99 if tail else pi*.36)+j*.215
        d=r*(.09+j*.028)
        pts.append(V(p)+V((cos(a)*d,0,sin(a)*d)))
    if tail:pts.append(V(p)+V((-.15*r,0,-1.63*r)))
    sweep('Spiral relief',pts,[t*(.33+.67*min(j/5,1,(len(pts)-j)/4)) for j in range(len(pts))],'16f5fc',9,'rune',1)
def arch():
    for side in (-1,1):
        x=side*86
        for j,(z,w,d,h) in enumerate([(14,70,72,28),(43,54,56,35),(79,44,49,39)]):
            box('Abutment',(x,0,z),(w,d,h),pick(stone),4.6,rz(.055*side*j),'rock',.9)
        moss((x,1,1),36,36,19,'7e9b2e')
        rock((side*112,-24,.6),15,19)
        tuft((side*103,16,8),23)
    for i in range(7):
        key=i==3
        a=(i+.5)*pi/7
        verts=[]
        for t,r in [(-1,60 if key else 66),(-1,121 if key else 108),(0,126 if key else 111),(1,121 if key else 108),(1,60 if key else 66)]:
            theta=a+t*(pi/14+.005)
            verts.append((r*cos(theta),96+r*sin(theta)))
        prism('Keystone' if key else 'Voussoir',(0,0,0),verts,68 if key else 50,'b9afa2' if key else pick(stone),4,rx(pi/2),'rock')
    spiral((0,-34,186),19,3.5)
    vine([(-114,-19,6),(-101,-31,39),(-75,-24,76),(-98,-24,115),(-84,-23,146),(-49,-26,171),(-21,-26,177)],4.6)
    vine([(119,-17,9),(94,-28,47),(77,-26,85),(95,-25,124),(81,-25,151),(63,-21,169)],4.4)
def monolith():
    pad(0,0,54,17,carpet=True)
    prism('Rune slab',(0,1,0),[(-34,7),(-37,64),(-28,98),(11,124),(32,94),(35,34),(22,6)],39,'a19990',5,rx(pi/2),'rock')
    spiral((-3,-19,74),21,3.5,True)
    for j,x in enumerate([-37,37]):
        rock((x,-4,.1*j+.25),17,33)
        tuft((x,-14,10),17)



def stump(i):
    small=i==14
    snapped=i==12
    r=31 if small else 42
    h=46 if small else (102 if snapped else 82)
    roots(r,7 if small else 8)
    def at(a,k,z):
        return polar(a,r*k,z*h)+V((-24*z*z if snapped else 0,0,0))
    n=14
    top=[rnd(.59,1.34) if snapped else rnd(.97,1.04) for j in range(n)]
    if snapped:
        for j in range(7,14):top[j]*=.68
    rings('Heart',[[at(j*tau/n,radius,z*(top[j] if snapped and z>.5 else 1)) for j in range(n)] for z,radius in [(0,1.14),(.4,.95),(.96,.9)]],'a15930',0,'bark')
    for j in range(n):
        a=j*tau/n
        loops=[]
        for z,k,width in [(0,1.13,1),(.22,1.05,1),(.62,.89,1),(.94,.88,.94),(1,.86,.32 if snapped else .91)]:
            loops.append([at(a+t*width*pi/n,k+d,z*top[j]) for t,d in [(-1,-.11),(-.99,.075),(-.64,.15),(.46,.18),(.98,.08),(1,-.11)]])
        rings('Split bark',loops,pick(bark),.84,'wood')
    if not snapped:
        disk((0,0,h*.964),r*.883,h*.064,'f5b764',28,1.2,I,'Cut face','wood')
        for j in range(3):
            a=(.2+j*.256)*r
            turn('Growth ring',(-1,0,h*.996),[(-.45,a-1),(0,a-1),(.32,a),(.18,a+1),(-.44,a+1)],'c67b37',32,I,0,'wood',True)
    if not small:
        for a in [.3,3.43,4.53]:
            p=polar(a,r*1.46,21)
            tuft(p,32 if snapped else 25,5,a)
            bulb(p,(15,14,10),'78a337',name='Lichen')
    if snapped:
        for a in [0,pi]:
            p=polar(a,46,9)
            sweep('Shoot',[p,p+polar(a,13,27),p+polar(a,20,48)],[3.5,3,1],'6a9437')
            for j in range(3):leaf(p+polar(a,7*j+7,16+14*j),a+j*2.6,23,9,12,7,pick(greens))
        moss((32,-21,0),25,21,42)
def hollow():
    center=V((0,0,43))
    m=rz(-.48)@ry(pi/2)
    # 空心木壳，两端均有内壁。
    turn('Hollow core',center,[(-84,32),(-84,40),(81,40),(81,32)],'71371e',24,m,1,'wood',True)
    for j in range(14):
        a=tau*j/14
        loops=[]
        for z in [rnd(-99,-85),-70,2,65,rnd(84,91)]:
            loops.append([center+m@polar(a+da*pi/14+.022*sin(z*.08),r,z) for da,r in [(-1,36),(-.99,43),(-.62,46),(.57,46),(.985,44),(1,36)]])
        rings('Riven wood',loops,pick(bark),1.22,'wood')
        if j in [6,7,8,9,10,11,12]:
            sweep('Bark grain',[center+m@polar(a+.04*sin(z*.06+j),45.4,z) for z in [-61,-38,-18,12,38,60]],[.15,1.05,1.45,1.1,.76,.14],'7b3f28',6)
    for end in (-1,1):
        turn('Cut rim',center,[(end*z,r) for z,r in [(79,32),(83,32),(85,37),(84,41),(79,41)]],'de9349',24,m,.8,'wood',True)
    moss((0,0,0),65,31,87)
    tuft((-41,-24,12),26)
    mushroom((-40,17,87),10,-.15,False,True)
    mushroom((8,-5,91),16,.08,False,True)
    for p in [(-51,-18,5),(66,-46,2),(7,-46,1)]:tuft(p,25)
    sweep('Broken branch',[(-34,17,56),(-65,21,84),(-90,26,95)],[12,11,8],'99512b',10,'bark',2,.08)
def bridge():
    pts=[(-104,0,4),(-84,4,15),(-69,4,40),(-43,3,50),(-19,2,78),(4,0,82),(32,2,50),(62,4,42),(85,3,15),(107,0,2)]
    arch=sweep('Root arch',pts,[3,12,15,19,21,22,20,15,11,2],'965030',16,'bark',3,.10,axis=V((1,0,0)))
    for j in range(2):
        sweep('Grain',[(x,-6-5*j,z+5-9*j) for x,y,z in pts[1:-1]],[2,4,5,6,6,5,4,1],pick(bark),8)
    for j in (2,3,5,7):
        x,y,z=pts[j]
        s=1 if j>4 else -1
        sweep('Tendril',[(x,y,z),(x+s*6,-4,z*.55),(x+s*2,-8,z*.18),(x+12*s,-9,1)],[8,6,3,.6],pick(bark))
    def root_cover(p):
        x,y,z=p
        crest=min(81+.013*(x+6)**2,46+.046*(x+64)**2,49+.044*(x-59)**2)
        return z-crest+2.3*sin(.43*x)+1.7*cos(.38*y)
    grow_moss(arch,root_cover,19)
    rock((-32,-14,.7),16,19)
    tuft((-15,-3,2),14)
def timber(p,l,w,h,rot,c):
    box('Timber',p,(l,w,h),c,1.7,rot,'wood')
    for j in [-1,1]:
        sweep('Carved grain',[V(p)+rot@V((x*l,-w*.5,h*(j*.23+rnd(-.076,.076)))) for x in [-.4,-.15,.13,.37]],[.1,.78,.56,.08],'844021',5)
def nail(p,r=6):
    disk(p,r,4,'747985',10,1,rx(pi/2),'Forged nail')
def base(x,y,r):
    for j in range(6):
        p=V((x,y,.22*j))+polar(tau*j/6,r*.68)
        rock(p,r*.39,r*rnd(.36,.73))
        if j%2==0:tuft(p+Z*3,r*.68,4)
def post(i):
    if i==16:
        box('Signpost',(0,0,82),(25,25,164),'a35b30',2.5,rz(.18),'wood')
        base(0,0,37)
        for j,s in enumerate([-1,1]):
            p=V((s*10,-20,125-j*47))
            m=ry(-.089*s*-1)@rx(pi/2)
            prism('Arrow',p,[(s*x,y) for x,y in [(-49,-19),(36,-19),(55,-2),(36,19),(-49,19)]],14,'c9813e',2.2,m)
            nail((0,-28,p.z),7)
            for d in (-1,1):
                sweep('Growth line',[p+m@V((s*x,y*d,7)) for x,y in [(-44,11),(-8,8),(20,11),(38,6)]],[.4,.91,.72,.18],'985223',6)
        vine([(12,0,157),(31,-22,146),(25,-29,117),(10,-18,103)],3.4)
        vine([(4,-16,76),(-10,-24,54),(-9,-15,36),(-21,-3,4)],3.2)
    elif i==17:
        for j in [0,1]:
            timber((0,-5,36+j*49),205,18,23,ry(.045-j*.08),pick(bark))
        for s in [-1,1]:
            x=79*s
            box('Fence post',(x,-10,59),(27,27,118),pick(bark),2.9,rz(.15),'wood')
            for z in (35,85):
                for d in [-1,1]:
                    sweep('Hemp lashing',[(x-13,3,z-12*d),(x-17,-20,z-15*d),(x-13,-27,z-12*d),(x+13,-27,z+12*d),(x+17,-20,z+15*d),(x+11,2,z+10*d)],3.4,'d39b52',8)
            if s==-1:base(x,-10,25)
            else:tuft((x+3,-15,3),19,5)
        vine([(-6,4,90),(-17,-14,98),(-31,-19,63),(-26,-17,32),(-41,-5,13)],4)
    else:
        box('Lamp post',(38,0,80),(24,24,160),'ab6030',2.1,rz(.1),'wood')
        timber((0,-8,144),132,19,19,ry(-.04),'ae6737')
        beam('Brace',(34,0,95),(-9,0,143),13,14,'8e4b27',1.6)
        nail((38,-19,145))
        base(38,0,39)
        tuft((55,3,7),38)
        p=V((-40,-9,80))
        hoop(p+Z*50,12,4,'586278',rx(pi/2))
        nail((-40,-18,141),7)
        m=rz(-.44)
        box('Amber glass',p,(39,39,47),'ffce44',2,m,'sun')
        for side in [-1,1]:
            box('Mullion',p+m@V((0,side*20,0)),(3,4,43),'4c5261',.7,m,'metal')
            box('Mullion',p+m@V((side*20,0,0)),(4,3,43),'4c5261',.7,m,'metal')
        for z in [-26,0,26]:
            box('Iron band',p+Z*z,(51,51,8 if z else 4),'4c5261',1,m,'metal')
        for j in range(4):
            box('Frame',p+m@polar(pi*.25+j*pi*.5,28),(5,5,50),'51515b',.9,m,'metal')
        box('Pitched cap',p+Z*35,(51,51,15),'697184',1.5,m,'metal',.24)



def bush(berries):
    leafy_crown((0,0,39),64,.19)
    leafy_crown((0,0,68),48,.60)
    if berries:
        for x,y,z in [(-42,-35,50),(-12,-47,69),(21,-52,40),(46,-31,61)]:
            for k in range(3):
                a=tau*k/3+pi/2
                p=V((x+7*cos(a),y-k,z+7*sin(a)))
                bulb(p,(8,8,9),pick(['ed3923','d52c26','fd4533']),name='Holly berry')
                bulb(p+V((0,-3,7)),(2.3,2.5,1.8),'7a2420',n=6,name='Dimple')
def briar():
    for j,(x,y,z,r) in enumerate([(-37,4,44,38),(2,23,51,41),(45,0,47,41),(0,-27,39,36)]):
        m=rz(.35*(-1)**j)@rx(1.43)
        pts=[V((x,y,z))+m@polar(-1.77+k*.32,r) for k in range(20)]
        sweep('Briar',pts,9,'59822c',12,'bark',2,.068)
        for k in [2,5,8,11,14,17]:
            v=(pts[k]-V((x,y,z))).normalized()
            sweep('Thorn',[pts[k]+v*6,pts[k]+v*13,pts[k]+v*21+V((5,0,1))],[8,5,.45],'ec983c',9)
    for x in [-47,0,45]:
        tuft((x,-17,7),39,8)
    crown((0,-31,18),32,.9)
def flowers(bells):
    tuft((0,0,3),31 if bells else 39,9)
    for j in range(6):
        leaf((0,0,2),j*tau/6+.28,43,13,rnd(18,41),15,pick(jade+greens),.11,False,True)
    if bells:
        for j,x in enumerate([-33,1,35]):
            z=[91,118,104][j]
            sweep('Stem',[(0,0,0),(0,0,48),(x*.34,3,z-4),(x*.76,0,z+8),(x,-5,z)],[4.5,3.8,3,2.4,2.2],'46942e',8,'round',4)
            p=V((x,-5,z))
            bulb(p,(7,7,5),'86b635',name='Calyx')
            rings('Bell',[[p+polar(a,r,-h+f*cos(5*a)) for a in [k*tau/25 for k in range(25)]] for h,r,f in [(1,4,0),(6,10,0),(18,10,1),(27,16,4),(29,14,4),(24,9,2),(9,6,0)]],'9262ef',0,'round')
            sweep('Pistil',[p,p-Z*37],2,'ffd671')
            bulb(p-Z*37,(4,4,5),'ffac39',name='Pollen')
    else:
        for j,p in enumerate([V((15,0,69)),V((-25,-14,42))]):
            sweep('Stem',[(0,0,0),p*.6+V((3,4,0)),p],[3.7,3.2,2.9],'499828')
            m=rz(-.27 if j else .18)@rx(.84)
            for k in range(6):
                a=k*tau/6
                bulb(p+m@polar(a,14), (15,9.5,6.5),'ffedb9',m@rz(a)@ry(-.13),12,name='Petal')
            bulb(p+m@Z*6,(10,10,8),'ffae24',m,12,name='Pollen')
def acorn(p,m,s):
    turn('Acorn',p,[(z*s,r*s) for z,r in [(-24,1.7),(-19,11),(-10,18),(3,21),(13,19),(19,11)]],'e49541',14,m,0,'round')
    turn('Cupule',p,[(z*s,r*s) for z,r in [(9,18),(10,23),(14,23),(22,19),(27,10),(28,5)]],'834327',15,m,0,'round')
    for j in range(10):
        a=j*tau/10
        bulb(V(p)+m@polar(a,18*s,18*s),(5*s,6*s,8*s),'9d552e',m@rz(a)@ry(-.49),7,name='Cap scale')
    sweep('Stem',[V(p)+m@V((x*s,0,z*s)) for x,z in [(0,25),(0,31),(5,37)]],[4*s,3*s,2*s],'704026')
def fruit(i):
    if i==26:
        acorn((-20,-11,25),rx(-.49)@ry(-.36),1.09)
        acorn((18,-7,20),rx(-.26)@ry(.81),.85)
        acorn((0,17,25),ry(-.14),.83)
    if i==27:
        for j,p in enumerate([V((-20,8,24)),V((17,6,24)),V((0,-21,20))]):
            bulb(p,(23,22,23),'b35e2a',n=14,name='Chestnut')
            for k in range(5):
                a=tau*k/5+j*.5
                m=rz(a)
                rings('Burr',[[p+m@V((x+r*cos(t),w*sin(t),z)) for t in [l*tau/10 for l in range(10)]] for x,r,w,z in [(9,5,7,-22),(18,8,16,-11),(22,6,15,3),(22,4,10,14),(17,1,1,23)]],pick(['b97031','ce8940','df963a']),0,'bark')
    if i==28:
        m=ry(.44)
        bulb((0,0,30),(20,20,32),'6c351e',m,name='Cone core')
        for j in range(6):
            for k in range(7):
                a=tau*k/7+.45*j
                w=[11,16,19,17,13,7][j]
                p=V((0,0,30))+m@polar(a,w,j*10-22)
                bulb(p,(6,10-j*.64,13-j*.55),pick(['97522a','b56d36','c27b3b','a6602b']),m@rz(a)@ry(.57-j*.09),9,'bark','Pine scale')
    if i==29:
        tuft((0,0,2),49,7,.24)
        for j,p in enumerate([(-23,-4,23),(3,-20,20),(24,1,18),(-2,4,38)]):
            m=rx(rnd(.38,1.14))@ry(rnd(-.65,.65))
            bulb(p,(17,17,16),pick(['7746d4','6742c1','8755e2']),m,13,name='Blueberry')
            turn('Calyx',p,[(14,6),(17,5),(15,3),(13,1)],'482077',7,m,0,'round')
def sprout(fern):
    tuft((0,0,3),34 if fern else 42,8)
    if not fern:
        for j in range(5):
            leaf((0,0,2),tau*j/5+.25,34,15,rnd(26,57),16,pick(jade+greens),rnd(-.49,.46),True,True)
        return
    pts=[(0,0,0),(1,0,29),(13,0,56)]
    for j in range(23):
        a=-.66+.43*j
        r=20-.8*j
        pts.append((r*cos(a),0,72+r*sin(a)))
    sweep('Fiddlehead',pts,[6,6,5.6]+[5.6-.115*k for k in range(23)],'95c231',10,'round',2)
    for j in range(4):
        a=j*pi*.5+.33
        path=[polar(a,64*t,35*t+14*4*t*(1-t)) for t in [k/8 for k in range(9)]]
        sweep('Frond',path,[4-.4*k for k in range(9)],'6b9b29')
        for k in range(1,8):
            for side in [-1,1]:
                leaf(path[k],a+side*.74,24-k,8-k*.45,4,4,pick(greens))


def pack():
    leather='96522e'
    edge='6c3721'
    for x in [-32,32]:
        sweep('Shoulder strap',[(x,18,73),(x*1.32,40,58),(x*1.44,40,13),(x,16,10)],5,edge,9,'round',4)
    box('Russet hide',(0,0,37),(88,58,74),leather,10,I,'round',.88)
    box('Pocket',(0,-27,28),(78,16,48),'a86136',7,I,'round')
    box('Flap',(0,-29,59),(82,21,39),'bc7443',7,rx(-.12),'round')
    for x in [-31,31]:
        for z in range(13,42,7):
            line('Stitch',(x,-35,z),(x,-35,z+4),.88,'ecae62')
    for x in range(-30,31,8):
        line('Stitch',(x,-40.7,47),(x+4,-40.7,47),.89,'e9a85f')
    box('Clasp strap',(0,-41,43),(14,6,60),'753d26',2)
    for s in [-1,1]:
        box('Brass buckle',(11*s,-46,44),(4,6,26),'ffc258',1.3,I,'metal')
        box('Brass buckle',(0,-46,44+11*s),(22,6,4),'ffc258',1.3,I,'metal')
    box('Buckle pin',(0,-48,39),(3,4,12),'ffcb51',1,I,'metal')
    m=ry(pi/2)
    p=V((0,-3,92))
    disk(p,21,92,'709642',20,2,m,'Bedroll','round')
    for s in [-1,1]:
        disk(p+V((s*22,0,0)),22.5,10,'9f542e',20,1,m,'Tie','wood')
        pts=[p+V((s*45,0,0))+m@polar(j*.44,1.5+j*.58) for j in range(27)]
        sweep('Rolled canvas',pts,2.2,'355d31')
        nail((s*22,-25,90),2)

def shrine():
    pad(0,0,96,21,carpet=True)
    box('Plinth',(0,0,30),(114,83,26),'958775',4,I,'rock',.93)
    prism('Wayside shrine',(0,0,0),[(-49,36),(-45,126),(0,165),(45,126),(49,36)],66,'b09c85',4,rx(pi/2),'rock')
    prism('Inset',(0,-33,0),[(-28,44),(-28,101),(-21,114),(0,132),(21,114),(28,101),(28,44)],7,'414a4d',2,rx(pi/2),'rock')
    for s in [-1,1]:
        m=ry(s*.72)
        box('Eave',(s*32,0,144),(95,91,16),'9b5228',3,m,'wood')
        for y in [-42,42]:box('Bargeboard',(s*32,y,145),(98,14,22),'dc8d36',3,m,'wood')
        for j in range(3):
            box('Shingle',(s*32,-25+j*25,149),(80,24,14),pick(['8d9853','af884b','95a553']),3,m,'wood')
        for j in range(2):
            pts=[(s*x,-38,z-24*j) for x,z in [(2,93),(12,102),(14,87),(2,78)]]
            prism('Leaf inlay',(0,-37,0),[(x,z) for x,y,z in pts],3,'26e9ec',.75,rx(pi/2),'rune')
        tuft((s*76,1,10),41)
    prism('Bud',(0,-37,0),[(0,120),(-9,105),(0,96),(9,105)],3,'28ffff',.9,rx(pi/2),'rune')
    sweep('Vein',[(0,-37,51),(0,-37,97)],1.55,'18eff8',8,'rune')
    box('Ridge',(0,0,175),(28,106,19),'ea9d3a',3,I,'wood')
    # 由石台承托蜡烛，顶面和烛底相接。
    box('Candle ledge',(21,-56,13),(48,28,16),'908777',3.1,rz(.06),'rock',.94)
    for x,h in [(30,33),(10,17)]:
        disk((x,-56,21+h/2),10 if h>20 else 7,h,'ffd882',13,1.3,I,'Wax','round')
        sweep('Flame',[(x,-56,h+20),(x,-56,h+26),(x+2,-56,h+37)],[2,4,.35],'ffce37',9,'sun')

def make(i):
    if i<=2:pine(i==2)
    elif i<=5:oak(i-3)
    elif i==6:arch()
    elif i<=9:bluff(i)
    elif i==10:monolith()
    elif i in (22,23):caps(i==23)
    elif i==11:hollow()
    elif i<=14:stump(i)
    elif i==15:bridge()
    elif i<=18:post(i)
    elif i==19:briar()
    elif i in (20,21):bush(i==21)
    elif i in (24,25):flowers(i==25)
    elif i<=29:fruit(i)
    elif i<=31:sprout(i==31)
    elif i==32:pack()
    elif i==33:shrine()

def weld_canopy(i):
    # 将树冠相交处裁至共同边界，叶面保留原来的涂装与各自的法线。
    B.ops.object.select_all(action='DESELECT')
    leaves=[o for o in B.context.scene.objects if o.name.startswith(('Canopy leaf','Inner foliage'))]
    target=leaves[0]
    sources=[]
    for ob in leaves:
        mesh=ob.data
        points=[v.co+ob.location-target.location for v in mesh.vertices]
        faces=[t.vertices[:] for t in mesh.loop_triangles]
        shading=[tuple(mesh.corner_normals[j].vector.copy() for j in t.loops) for t in mesh.loop_triangles]
        sources.append((BVHTree.FromPolygons(points,faces,all_triangles=True),points,faces,shading))
    group=B.data.collections.new('Cutters')
    for j,ob in enumerate(leaves):
        m=ob.data
        attr=m.attributes.new('leaf_index','INT','FACE')
        for v in attr.data:v.value=j
        if j:group.objects.link(ob)
    target.select_set(True)
    B.context.view_layer.objects.active=target
    mod=target.modifiers.new('Crown','BOOLEAN')
    mod.operation='UNION'
    mod.operand_type='COLLECTION'
    mod.collection=group
    mod.solver='MANIFOLD'
    B.ops.object.modifier_apply(modifier=mod.name)
    B.data.collections.remove(group)
    removed=set(leaves[1:])
    parts[:]=[part for part in parts if part[0] not in removed]
    for ob in leaves[1:]:
        B.data.objects.remove(ob,do_unlink=True)
    target.name='Canopy'
    m=target.data
    m.name='Canopy'
    bm=bmesh.new()
    bm.from_mesh(m)
    dist={3:.0003,4:.0002}.get(i,.00015)  # 合并裁切产生的短边，单位为米。
    bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=dist)
    bmesh.ops.dissolve_degenerate(bm,edges=list(bm.edges),dist=dist*.15)
    bmesh.ops.triangulate(bm,faces=list(bm.faces))
    # 排除树冠内部封闭的微小空腔。
    stack=[max(bm.verts,key=lambda v:v.co.z)]
    seen=set(stack)
    while stack:
        v=stack.pop()
        for e in v.link_edges:
            u=e.other_vert(v)
            if u not in seen:
                seen.add(u)
                stack.append(u)
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if v not in seen],context='VERTS')
    bm.to_mesh(m)
    bm.free()
    m.update()
    reduce=target.modifiers.new('Simplify seams','DECIMATE')
    reduce.ratio=.66 if i in (3,4) else .80  # 小树和灌木的叶间缝隙较窄，少折叠一些边。
    reduce.use_collapse_triangulate=True
    B.ops.object.modifier_apply(modifier=reduce.name)
    m=target.data
    colors=m.color_attributes['Pigment'].data
    origin=m.attributes['leaf_index'].data
    corners=[{} for v in m.vertices]
    for f in m.polygons:
        for j in f.loop_indices:
            corners[m.loops[j].vertex_index].setdefault(origin[f.index].value,[]).append(j)
    # 在原叶面上插值法线，平缓的接缝混色，较深的折角保留分界。
    normals=[None]*len(m.loops)
    for v,groups in zip(m.vertices,corners):
        for idx,group_ids in groups.items():
            tree,pts,faces,shading=sources[idx]
            point,_,face,_=tree.find_nearest(v.co)
            n=barycentric_transform(point,*(pts[j] for j in faces[face]),*shading[face]).normalized()
            for j in group_ids:normals[j]=n
        if len(groups)<2:continue
        ids=[j for g in groups.values() for j in g]
        n=sum((normals[j] for j in ids),V()).normalized()
        color=sum((V(colors[j].color[:3]) for j in ids),V())/len(ids)
        mix=max(0,min(1,(min(n.dot(normals[j]) for j in ids)-.68)*4.2))
        for j in ids:
            colors[j].color=(*V(colors[j].color[:3]).lerp(color,.14+.86*mix),1)
            normals[j]=normals[j].lerp(n,.88*mix).normalized()
    m.normals_split_custom_set(normals)
    m.update()
    bm=bmesh.new()
    bm.from_mesh(m)
    assert all(v.is_manifold for v in bm.verts) and all(e.is_contiguous for e in bm.edges)
    assert bm.calc_volume(signed=True)>0 and min(f.calc_area() for f in bm.faces)>1e-13
    tree=BVHTree.FromBMesh(bm)
    faces=[set(f.verts) for f in bm.faces]
    assert all(faces[a]&faces[b] for a,b in tree.overlap(tree) if a<b),('Canopy intersection',i)
    bm.free()


def finish(i,pack=None):
    slug=pack.code(i) if pack else code(i)
    name,label,x,y,w,h=(pack.items if pack else items)[i-1]
    # 以参考俯角下的剪影标定统一尺寸，再将底部移至原点。
    angle={6:-.12,10:-.24,16:.13,17:-.13,18:-.20,32:-.42,33:-.38}.get(i,0)
    if pack:angle=pack.angles.get(i,0)
    if angle:
        for o,c,k in parts:
            o.location=rz(angle)@o.location
            o.data.transform(rz(angle).to_4x4())
    xyz=[v.co+o.location for o,c,k in parts for v in o.data.vertices]
    elevation=radians(23)
    screen=[v.z*cos(elevation)+v.y*sin(elevation) for v in xyz]
    sx=w*.01/(max(p.x for p in xyz)-min(p.x for p in xyz))
    sz=h*.01/(max(screen)-min(screen))
    scale=V((sx,sx,max(.73*sx,min(1.31*sx,sz+.24*(sz-sx)))))
    shift=V([.5*(min(p[j] for p in xyz)+max(p[j] for p in xyz)) for j in range(2)]+[min(p.z for p in xyz)])
    verts=[]
    faces=[]
    positions={}
    for o,c,k in parts:
        o.location=(o.location-shift)*scale
        for v in o.data.vertices:v.co=v.co*scale
        o.data.update()
        points=[(v.co+o.location)*100 for v in o.data.vertices]
        positions[o]=points
        offset=len(verts)
        verts.extend(points)
        faces.extend([tuple(j+offset for j in f.vertices) for f in o.data.polygons])
    B.context.view_layer.update()
    tree=BVHTree.FromPolygons(verts,faces)
    rgb=lambda s:V(tuple(bytes.fromhex(s)))
    rays=[polar(j*2.4,sqrt(1-z*z),z) for j in range(24) for z in [(j+.5)/12-1]]
    for o,c,k in parts:
        mesh=o.data
        points=positions[o]
        low=min(p.z for p in points)
        height=max(.01,max(p.z for p in points)-low)
        co=mesh.color_attributes.new(name='Pigment',type='FLOAT_COLOR',domain='CORNER')
        mesh.color_attributes.active_color=co
        soft=k in ['round','leaf','blue','bark']
        norms=[V() for _ in points]
        for f in mesh.polygons:
            f.use_smooth=True
            area=f.area**(.22 if soft else .59)
            for j in f.vertices:norms[j]+=f.normal*area
        norms=[n.normalized() for n in norms]
        colors=[]
        for j,p in enumerate(points):
            n=norms[j]
            q=p+n*.15
            occ=0
            for u in rays:
                dot=n.dot(u)
                if dot<.03:continue
                hit=tree.ray_cast(q,u,22)[3]
                if hit is not None:occ+=dot*(1-hit/22)
            t=(p.z-low)/height
            base=rgb(c)
            color=base*(.87+.18*t)
            if k=='leaf':
                color=rgb('0c4546').lerp(base,.52+t*.58)
                color+=V((11,10,-1))*max(0,n.z)
                if o.name.startswith('Folded leaf') and j%10==3:
                    color=color.lerp(rgb('d6ed84'),.16)
                if o.name.startswith('Fir bough'):
                    color+=V((0,15,21))*(1-t)+V((15,13,0))*max(0,n.z)
            if k=='trunk':
                ridge=(.5+.5*cos(tau*j/6))**1.6
                color=base*(.85+.14*ridge+.06*t)
            if o.name.startswith('Canopy leaf') and j%6==2:
                color=color.lerp(rgb('d5f179'),.11)
            if k=='bark':color*=1+.089*cos(j*.65)
            if k=='wood':color+=V((17,11,3))*max(0,n.z)
            if k=='rock':color=rgb('47425b').lerp(base,.76+.33*t)
            if k not in ('rune','sun','blue'):
                color=rgb('21172a').lerp(color,1-min(.48,.074*occ))
            if pack:color=pack.tint(o,k,p,t,n,color,j)
            colors.append(color)
        custom=[]
        moss_faces={f.index for f in mesh.polygons if f.material_index==2}
        exposed={j for f in mesh.polygons if f.index not in moss_faces for j in f.vertices}
        for f in mesh.polygons:
            green=f.index in moss_faces
            bevel=f.material_index==1
            f.material_index=1 if green and len(mesh.materials)>1 else 0
            for j in f.loop_indices:
                idx=mesh.loops[j].vertex_index
                mix={'round':.97,'bark':.88,'leaf':.86 if o.name.startswith('Canopy leaf') else .79,'trunk':.96,'rock':.22,'blue':.98}.get(k,.72)
                n=f.normal.lerp(norms[idx],.94 if bevel or green else mix).normalized()
                custom.append(n[:])
                color=colors[idx]
                if green:
                    color=rgb('668934') if idx in exposed else rgb('91b537')*(.95+.07*n.z+.035*cos(points[idx].x*.26))
                if bevel:color=color.lerp(rgb('ffeebf'),.08)
                if pack and not green and k in ('gem','gold'):
                    color=pack.facet(k,color,f.normal,bevel)
                co.data[j].color_srgb=(*[min(1,max(v/255,0)) for v in color],1)
        mesh.normals_split_custom_set(custom)
        mesh.update()
    for area in B.context.screen.areas:
        if area.type=='VIEW_3D':
            a=area.spaces.active
            a.region_3d.view_distance=max(w,h)*.022
            a.region_3d.view_location=(0,0,max(p.z for p in verts)*.005)
            a.region_3d.view_rotation=rx(radians(67)).to_quaternion()
            a.overlay.show_overlays=False
            a.shading.type='SOLID'
            a.shading.light='STUDIO'
            a.shading.color_type='VERTEX'
            a.shading.show_specular_highlight=False
    parent['label']=label
    if pack:
        parent['version']=pack.revisions.get(i,1)
    elif i in (3,4,5,20,21):
        weld_canopy(i)
        parent['version']=3
    else:
        parent['version']=2 if i in (7,8,9,10,15,33) else 1
    folder=(pack.src if pack else src)/slug
    folder.mkdir(exist_ok=True)
    B.ops.wm.save_as_mainfile(filepath=str(folder/(slug+'.blend')),compress=True)
    B.ops.object.select_all(action='SELECT')
    B.context.view_layer.objects.active=parts[0][0]
    B.ops.object.join()
    o=B.context.active_object
    o.name=slug+'-mesh'
    B.ops.object.transform_apply(location=True,rotation=True,scale=True)
    target=(pack.out if pack else out)/slug
    target.mkdir(parents=True,exist_ok=True)
    file=target/(slug+'.glb')
    B.ops.export_scene.gltf(filepath=str(file),export_format='GLB',use_selection=True,export_vertex_color='ACTIVE',export_normals=True,export_texcoords=False,export_animations=False,export_yup=True)
    data=file.read_bytes()
    doc=json.loads(data[20:20+int.from_bytes(data[12:16],'little')])
    assert all({'NORMAL','COLOR_0'}<=p['attributes'].keys() for p in doc['meshes'][0]['primitives'])
    print('EXPORTED',slug,len(parts),len(o.data.loop_triangles),flush=True)

if __name__=='__main__':
    for i in [int(n) for n in sys.argv[sys.argv.index('--')+1:]] or range(1,len(items)+1):
        setup(i)
        make(i)
        finish(i)
