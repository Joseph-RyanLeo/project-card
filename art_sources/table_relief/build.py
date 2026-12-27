"""迷宫牌 • 四境浮雕。Blender 独立进程，1m = 100个桌面设计像素，三块几何各用自己的接触面为原点。"""
from pathlib import Path
import sys, random, math
import bpy, bmesh
from math import sin, cos, pi, tau
from mathutils import Vector
from mathutils.bvhtree import BVHTree

src=Path(__file__).resolve().parent
dst=src.parents[1]/'assets/props/table_relief'
maps=['spirit_stained_forest','twisted_vein','styx_tomb','bone_tribe']
# 大岩、阴面、亮脊、木、断面、镶金、点睛石。各材质共用顶点颜料，不用外部贴图。
palettes=[
 ('516455','26433d','99a170','67432d','bb8452','e6a548','7cdabd'),
 ('334376','1a2447','697fb4','62402b','bc8050','c58842','62c8fa'),
 ('294554','132a34','417477','463125','997552','a3824e','5ff3ba'),
 ('ac5735','592b27','d68b48','5a3222','b26c3d','e5a14e','fc682a')]
rnd=random.Random()
r=rnd.uniform
pick=rnd.choice
def pigment(col,k=1):
    if type(col)!=str: return tuple(c*k for c in col)
    return tuple(((v/255+.055)/1.055)**2.4*k for v in bytes.fromhex(col))

def start(name,center,angle):
    global vertices,faces,hues,origin,tilt,part
    vertices,faces,hues=[],[],[]
    origin=center
    tilt=math.radians(angle)
    part=name

def form(loops,col,shine=False):
    n=len(loops[0])
    base=len(vertices)
    color=pigment(col)
    for line in loops:
        for x,y,z in line:
            vertices.append(((x-origin[0])*.01,(origin[1]-y)*.01/cos(tilt),z*.01))
            hues.append((color,shine))
    faces.append(tuple(range(base,base+n))[::-1])
    for j in range(len(loops)-1):
        a=base+j*n
        for i in range(n):
            b=(i+1)%n
            faces.append((a+i,a+b,a+b+n,a+i+n))
    a=base+(len(loops)-1)*n
    faces.append(tuple(range(a,a+n)))

def disc(x,y,z,w,d,h,col,n=7,rot=0,lean=0,tip=.72,shine=False):
    # 由钝到锐的同心断面，底脚略微向内削。
    def ring(t,m):
        return [(x+lean*t+w*m*cos(tau*i/n+rot),y+d*m*sin(tau*i/n+rot),z+h*t) for i in range(n)]
    form([ring(0,.85),ring(.18,1),ring(.79,.94),ring(1,tip)],col,shine)

def rock(x,y,w,d,h,col=None,z=0,sharp=False):
    n=rnd.randrange(5,9)
    angle=r(-pi,pi)
    lean=r(-.37,.37)*w
    lift=r(-.14,.14)
    raw=[(cos(angle+tau*i/n)*r(.81,1.16),sin(angle+tau*i/n)*r(.86,1.18),r(-.10,.10)) for i in range(n)]
    def ring(s,t):
        return [(x+w*(a*s+.06*t*b)+lean*t,y+d*(b*s-.12*t),z+h*(t+(lift*a+f)*s*t)) for a,b,f in raw]
    form([ring(.86,0),ring(1,.16),ring(r(.50,.78) if sharp else .94,.72),
          ring(.12 if sharp else .74,.97),ring(.05 if sharp else .51,1.0)],
         pigment(col or rockcol,r(.78,1.23)))

def timber(a,b,width,height,col,bevel=1.5,lit=False):
    a,b=Vector(a),Vector(b)
    axis=(b-a).normalized()
    u=axis.cross(Vector((0,0,1)) if abs(axis.z)<.92 else Vector((0,1,0))).normalized()
    v=u.cross(axis)
    w,d=width*.5,height*.5
    k=min(w*.55,d*.55,bevel)
    section=[(w-k,d),(-w+k,d),(-w,d-k),(-w,-d+k),(-w+k,-d),(w-k,-d),(w,-d+k),(w,d-k)]
    def ring(p,m):return [p+(u*s+v*t)*m for s,t in section]
    form([ring(a,.83),ring(a+axis*k,1),ring(b-axis*k,1),ring(b,.83)],col,lit)

def branch(points,radii,col,n=7,lit=False):
    line=list(map(Vector,points))
    last=Vector((0,0,1))
    rings=[]
    for i,(p,width) in enumerate(zip(line,radii)):
        aim=(line[min(i+1,len(line)-1)]-line[max(0,i-1)]).normalized()
        if abs(aim.dot(last))>.995: last=Vector((0,1,0))
        u=aim.cross(last).normalized()
        last=u.cross(aim)
        rings.append([p+(u*cos(tau*j/n)+last*sin(tau*j/n))*width for j in range(n)])
    form(rings,col,lit)

def crystal(x,y,z,size,dx,col,lit=False):
    n=5
    phi=r(-1,1)
    def ring(s,t):
        return [(x+size*(dx*t+cos(tau*i/n+phi)*s),y+size*(sin(tau*i/n+phi)*s-.15*t),z+size*t) for i in range(n)]
    form([ring(.20,0),ring(.235,.14),ring(.174,.76),ring(.014,1)],col,lit)

def leaves(x,y,z,s):
    base=Vector((x,y,z))
    for j in range(8):
        a=tau*j/8+r(-.25,.25)
        direct=Vector((cos(a),sin(a),0))
        across=Vector((-sin(a),cos(a),0))
        length=s*r(.68,1.12)
        def cut(t,width,rise):
            p=base+direct*length*t+Vector((0,0,rise*length))
            return [p+across*width*length,p+Vector((0,0,width*length*.49)),p-across*width*length,p-Vector((0,0,.026*length))]
        form([cut(0,.04,0),cut(.36,.16,.32),cut(.67,.17,.34),cut(1,.012,.09)],pick(['27704a','479344','286d47','68ab4b','266550']))
    for i in range(2):
        disc(x+i*3,y,z+s*.34,2.6,2.5,3,'ffc866',6)

def mushroom(x,y,z,s):
    disc(x,y,z,s*.31,s*.34,s*.78,'e0bc8e')
    disc(x,y,z+s*.60,s,s*.84,s*.68,'ce4633',9,tip=.38)
    for i in range(3):
        a=i*tau/3
        disc(x+s*.41*cos(a),y+s*.32*sin(a),z+s*1.20,s*.13,s*.12,1,'ffe1ac',5)

def web(a,b,c):
    # 放射丝、下沉弦与留空的三角薄膜，位置来自两面岩壁的接触点。
    a,b,c=map(Vector,(a,b,c))
    rays=[]
    for i in range(7):
        v=i/6
        p=b.lerp(c,v)
        p=p.lerp(a,.42*sin(pi*v))
        rays.append(p)
        branch([a,a.lerp(p,.5)+Vector((0,1.4,-2)),p],[1.5,.66,1.1],'8a97ab',4)
    for t in [.39,.67,1.0]:
        for p,q in zip(rays,rays[1:]):
            u,v=a.lerp(p,t),a.lerp(q,t)
            branch([u,u.lerp(v,.5).lerp(a,.065),v],[1,.48,1],'9facc3',4)

def lamp(x,y,z,size,ghost=False):
    # 六棱玻璃，外罩有上下叠边，侧面压细铜条。
    h=size
    core='56ffca' if ghost else 'ffad38'
    for dz,w,d,col in [(0,.58,.18,'252038'),(.13,.51,.14,brass),(.23,.39,.73,core),(.91,.52,.16,wood),(1.04,.46,.19,brass),(1.22,.28,.22,'382829')]:
        disc(x,y,z+h*dz,h*w,h*w,h*d,col,6,rot=.22,tip=.84 if dz<1 else .43,shine=col==core)
    for i in range(3):
        a=tau*i/3+.22
        disc(x+h*.38*cos(a),y+h*.38*sin(a),z+h*.22,h*.045,h*.047,h*.7,'452730',5)
    # 俯视时也能看到灯芯。灯顶窗朝向前侧，铜条不挡住颜色。
    disc(x,y+h*.38,z+h*.69,h*.32,h*.23,h*.20,core,6,shine=True)

def charms(x,y,z,s):
    if idx==0:
        leaves(x,y,z,s)
        mushroom(x+s*.45,y+3,z,s*.38)
    elif idx==1:
        for k in range(3):
            crystal(x+s*(k-1)*.28,y+r(-2,2),z,s*[.81,1.6,1][k],(k-1)*.54,['3b7fc0','72c8ff','549ede'][k])
    elif idx==2:
        for k in range(3):
            crystal(x+s*(k-1)*.33,y+r(-2,2),z,s*[1.3,2,.84][k],(k-1)*.43,['448e9a','46b8a3','34727b'][k])
    else:
        for d in [-1,1]:
            branch([(x+d*s*.51,y,z),(x+d*s*.6,y,z+s*.7),(x+d*s*.41,y-3,z+s*1.3),(x+d*s*.14,y-6,z+s*1.60)],[s*.21,s*.18,s*.11,.17],'ffe3b2')
        disc(x,y,z,s*.36,s*.36,s*.78,'ac231a')

def frame():
    # 以木箱上表面为零。外沿30像素，避开顶部指令栏、底部开关和中间折轴。
    start('Case', (451,369.5),10)
    for side in [-1,1]:
        x=451+side*434
        for a,b in [(30,333),(373,678)]:
            timber((x,a,3),(x,b,3),26,8,dark)
            for k in range(6):
                yy=a+24+k*50
                if idx in (1,2):
                    rock(x+r(-2,2),yy,14,r(25,32),r(10,22))
                    if k%3==0:
                        rock(x+side*8,yy+10,7,12,22,edge)
                else:
                    timber((x,yy-24,6),(x,yy+24,6),24,11,wood,2.4)
                    if idx==0: branch([(x,yy-20,12),(x+8,yy-7,12),(x-3,yy+17,12)],[3.2,2.1,1.45],'4c7736')
                    else: timber((x-11,yy,11),(x+11,yy+4,11),12,6,'a92b1c')
            for j in range(3):
                y=a+22+j*(b-a-42)*.5
                if j==1: lamp(x,y,15,12,idx==2)
                else: charms(x,y,12,14)
            for y in [a,b]:
                timber((x-13,y,7),(x+13,y,7),13,12,brass,2)
                disc(x,y,13,4,4,3,'fae1a5',6)
        for row in [16,692]:
            for k in range(4 if row==16 else 6):
                x2=451+side*(402-k*55)
                if row==16 and k>=1:continue
                if idx in (1,2):rock(x2,row,30,12,14)
                else:timber((x2-26,row,5),(x2+26,row,5),18,12,wood)
                if k%3==0:charms(x2,row,13,13)
    finish()

def scaffold(x,y,sign,ghost=False):
    for i in [-1,1]:
        x1=x+sign*(i*40)
        timber((x1,y+30,3),(x1-i*8,y-18,59),12,15,wood,1.6)
        timber((x1,y+36,9),(x1-i*16,y+2,38),7,9,grain)
    timber((x-51,y-20,51),(x+52,y-12,55),15,15,grain)
    for i in [-1,1]:
        disc(x+35*i,y-16+i*3,61,3,3,2,brass)
    for j in range(4):
        timber((x-31,y+5+j*11,3),(x+30,y+6+j*11,3),10,5,pigment(wood,1.6+r(-.3,.3)))
    lamp(x-sign*36,y+11,26,16,ghost)

def tomb_gate(x,y,d):
    # 石门后是发出青绿光的断层。尖碑指向河床，墓门立面有鎏金封条。
    for i in range(7):
        crystal(x+d*(i-3)*12,y+8,4,r(46,88),d*(i-3)*.11,'43d0a3',True)
    for i in [-1,1]:
        for j in range(3):
            rock(x+i*(55-j*6),y+7-j*10,24,23,24,edge,j*16)
        crystal(x+i*52,y+14,18,53,i*.41,rockcol)
    for i in range(9):
        a=-1.32+i*.33
        xx=x+57*sin(a)
        yy=y+12-41*cos(a)
        rock(xx,yy,15,20,26,edge,26+13*cos(a))
    disc(x,y-26,65,14,15,6,brass,6)
    disc(x,y-26,70,9,9,7,gem,5,shine=True)
    for j in range(5):
        timber((x-27-j*4,y+26+j*10,21-j*4),(x+29+j*4,y+27+j*10,21-j*4),12,8,edge,2)
    for i in [-1,1]:lamp(x+i*42,y+56,10,12,True)

def atlas():
    start('Valley',(451,174),24)
    for sign in (-1,1):
        def pos(offset): return 451+sign*(451-offset)
        # 不相等的高低节奏，避开上方计数器和下方分隔条。
        for k in range(8):
            x=pos(10+k*41+r(-6,6))
            z=r(30,55)
            a=61+sin(k*1.36+sign)*8
            rock(x,a,r(29,42),r(23,36),z)
            if k%2==0:rock(x+19,a+22,17,14,21,edge)
            if idx==0: leaves(x,a,z*.72,30)
            if idx==3 and k%3==0: charms(x,a,z*.73,20)
        for i in range(7):
            x=pos(17+r(-7,6))
            y=92+i*35
            h=r(29,62)
            rock(x,y,r(23,36),r(25,37),h)
            rock(x-sign*24,y+19,16,20,h*.52,edge)
            if idx==0:leaves(x,y,h*.73,36)
            if idx==2:rock(x-sign*9,y,16,17,h*1.4,edge,h*.32,True)
            if i%3==0:charms(x,y,h*.59,20)
        for k in range(11):
            x=pos(22+k*29)
            y=(320 if idx==1 else 313)+7*sin(k*1.22+sign)
            rock(x,y,r(17,32),r(13,26),r(21,38)*(.61 if idx==1 else 1))
            if k%3==1:charms(x,y,24,18)
            elif idx==0: leaves(x,y,15,24)
        for j in range(22):
            x=pos(r(25,327))
            y=pick([r(69,92),r(280,306)])
            rock(x,y,r(3,12),r(4,10),r(5,14),edge)
        if idx==1:
            scaffold(pos(130 if sign<0 else 212),102,sign)
            web((pos(39),84,50),(pos(60),170,26),(pos(174),76,55))
            web((pos(78),308,41),(pos(36),237,38),(pos(169),308,19))
            for k in range(4):
                charms(pos(42+k*88),r(53,80),29,r(18,28))
            for i in range(5):
                timber((pos(59+37*i),278+i,6),(pos(61+37*i),324+i,6),13,7,grain)
            for i in [291,312]:
                timber((pos(29),i,11),(pos(243),i+3,11),6,6,'86959d')
            lamp(pos(247),277,22,27)
        elif idx==2:
            if sign>0:
                tomb_gate(pos(143),97,sign)
            else:
                # 冥河另一岸是封住的旧渡口，沿斜裂口长出石笋，留出两岸不同剪影。
                for j in range(6):
                    x=pos(111+27*j)
                    h=[74,94,55,62,89,57][j]
                    rock(x,76,26,23,h,edge,4,True)
                    crystal(x+5,96,6,h*.72,.26,'359e99' if j%2==0 else '39636c')
                scaffold(pos(221),110,sign,True)
                timber((134,92,16),(205,143,20),15,10,wood)
                lamp(282,132,4,21,True)
            web((pos(27),133,71),(pos(47),218,36),(pos(160),74,47))
            web((pos(312),47,51),(pos(248),114,47),(pos(216),58,57))
            for k in range(8):
                x=pos(33+31*k)
                y=r(270,301)
                rock(x,y,14,22,r(36,75),edge,5,True)
            for j in range(6):
                x=pos(205+18*j)
                timber((x,250-4*j,5),(x+10,302-6*j,6),16,6,pigment(grain,r(.64,1.1)))
            for i in [0,1]:
                x=pos(213+83*i)
                disc(x,290-26*i,1,9,9,30,wood)
                lamp(x,290-26*i,30,14)
        elif idx==0:
            for i in range(3):
                x=pos(65+78*i)
                y=65+3*i
                disc(x,y,23,17,16,24,wood,8)
                for j in range(3):
                    rock(x+19*cos(j*2.1),y+13*sin(j*2.1),32,28,31,pick(['3f9048','306e40','297653']),36)
                leaves(x,y,57,21)
            mushroom(pos(41),181,31,19)
            mushroom(pos(68),193,18,14)
            lamp(pos(293),310,22,15)
        elif idx==3:
            for k in range(7):
                xx=pos(48+36*k)
                hh=r(45,81)
                timber((xx,91,0),(xx+r(-9,9),70,hh),26,23,wood,4)
                disc(xx,70,hh-1,12,12,20,grain,7,tip=.05)
            for y in (62,92):
                timber((pos(28),y,36),(pos(274),y+5,32),13,13,grain)
            for k in range(3):
                charms(pos(93+68*k),97,39,22)
            # 营地牛角和赤色旌旗
            for k in range(1 if sign<0 else 2):
                x=pos(146 if sign<0 else 91+k*157)
                timber((x,109,4),(x,116,78),7,8,'643629')
                for j in range(7):
                    timber((x-21+7*j,116,74),(x-16+7*j,167+(16 if j in (0,6) else 0),62),7.2,2,pick(['ac2320','ba2f1d']),.4)
                timber((x-33,113,78),(x+33,113,78),7,7,grain)
                for d in [-1,1]:
                    branch([(x+d*12,110,78),(x+d*28,103,81),(x+d*36,89,84),(x+d*33,74,88)],[8,6,4,.3],'f8dfae')
                    timber((x+d*15,132,76),(x,157,71),5,4,brass)
                disc(x,137,75,8,10,3,brass,4)
            lamp(pos(234),283,23,24)
            for k in range(4):charms(pos(12+k*77),311,17,18)
    finish()

def plinth():
    # 箱体宽约150，正面朝+y。两角高，锁眼、翻盖和中间上升的战利品保持净空。
    start('Plinth',(0,0),0)
    disc(0,0,-23,134,85,18,edge,12,tip=.94)
    disc(0,0,-12,135,86,12,rockcol,12,tip=.94)
    for i in range(19):
        a=i*tau/19
        rock(118*cos(a),71*sin(a),r(9,16),r(8,16),r(12,22),pick([edge,rockcol]),-13)
    for d in (-1,1):
        for i in range(4):
            rock(d*(99+r(-6,7)),45-i*26,20,21,17+i*10,pick([rockcol,edge]),-7)
        if idx==0:
            branch([(d*44,68,0),(d*91,54,12),(d*114,20,21),(d*103,-21,49),(d*115,-38,92)],[4,12,15,19,12],wood)
            for xx,yy,zz,s in [(102,16,31,31),(105,-28,67,31),(116,-38,93,25),(55,63,1,19),(86,44,14,20)]:
                leaves(d*xx,yy,zz,s)
            mushroom(96*d,44,18,17)
            mushroom(68*d,68,6,10)
            mushroom(114*d,-8,46,11)
        elif idx==1:
            for i in range(3):
                timber((d*(84+i*14),-59,-1),(d*(84+i*14),42,3),10,11,grain)
            for x,y,z,s,dx,c in [(86,-47,26,78,.22,'52a1ff'),(110,-24,24,59,.30,'218de1'),(91,0,19,53,-.12,'89eaff'),(111,12,12,28,.62,'42beff')]:
                crystal(d*x,y,z,s,d*dx,c)
            timber((d*37,68,0),(d*105,38,8),13,9,wood)
            for i in range(3):
                rock(d*(57+i*16),65-i*7,9,10,18,'eda932',5)
            if d<0:lamp(-101,47,12,33)
            else: charms(111,45,12,26)
        elif idx==2:
            for i in range(3):
                rock(d*(106+i*6),-43+i*24,16,18,105-i*28,edge,12,True)
            for x,y,z,s in [(88,-36,21,66),(105,-4,15,50),(119,21,16,38),(52,65,0,26)]:
                crystal(d*x,y,z,s,.14*d,'45ecc6',True)
            # 缓坡石阶、残碑和绿色引魂灯。
            for i in range(3):
                timber((d*68,70-i*10,i*6),(d*110,55-i*10,i*6),13,7,rockcol)
            timber((d*93,26,12),(d*95,19,63),26,17,edge)
            timber((d*74,23,60),(d*111,23,60),14,12,rockcol)
            lamp(d*93,48,13,23,True)
            web((d*107,-44,109),(d*131,21,55),(d*88,23,62))
        else:
            for i in range(3):
                x=d*(92+9*i)
                disc(x,-45+i*25,12,15,14,75-13*i,wood)
                disc(x,-45+i*25,64-13*i,16,16,13,'c03226',8,tip=1.0)
            for xx,yy,z,s in [(89,27,8,1.),(69,57,3,.56),(106,-15,56,.74)]:
                branch([(d*xx,yy,z),(d*(xx+26*s),yy-6,z+22*s),(d*(xx+36*s),yy-19,z+54*s),(d*(xx+30*s),yy-29,z+89*s)],[15*s,12*s,7*s,.6],'ffe8bb')
            lamp(108*d,51,8,24)
            disc(d*62,62,0,14,17,12,'b12412')
    finish()

def finish():
    mesh=bpy.data.meshes.new(part)
    mesh.from_pydata(vertices,[],faces)
    bm=bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bmesh.ops.triangulate(bm,faces=list(bm.faces))
    assert not any(not e.is_manifold for e in bm.edges)
    assert min(f.calc_area() for f in bm.faces)>1e-12
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    ob=bpy.data.objects.new(part,mesh)
    bpy.context.collection.objects.link(ob)
    for mat in mats:mesh.materials.append(mat)
    # 10方向的顶点环境遮挡与斜上方反射，遮挡完全烘进可编辑的顶点色。
    bvh=BVHTree.FromPolygons([v.co for v in mesh.vertices],[p.vertices[:] for p in mesh.polygons],all_triangles=True)
    samples=[Vector((cos(j*2.4)*.8,sin(j*2.4)*.8,.16+j*.15)).normalized() for j in range(10)]
    attr=mesh.color_attributes.new(name='Enamel',type='FLOAT_COLOR',domain='POINT')
    mesh.color_attributes.active_color=attr
    mesh.color_attributes.render_color_index=0
    for v in mesh.vertices:
        rgb,lit=hues[v.index]
        at=v.co+v.normal*.005
        count=sum(bvh.ray_cast(at,d,.40)[0] is not None for d in samples)
        ao=1 if lit else max(.29,1.07-count*.083)
        attr.data[v.index].color=tuple(c*ao for c in rgb)+(1.,)
    for f in mesh.polygons:
        f.material_index=int(hues[f.vertices[0]][1])
    print(part,len(vertices),len(mesh.polygons),flush=True)

for idx,mapid in enumerate(maps):
    if '--' in sys.argv and mapid not in sys.argv[sys.argv.index('--')+1:]:continue
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rnd.seed(3839+idx)
    rockcol,dark,edge,wood,grain,brass,gem=palettes[idx]
    mats=[]
    for title in ['Slate','Beacon']:
        m=bpy.data.materials.new(title)
        m.use_nodes=True
        m.diffuse_color=(1,1,1,1)
        bs=next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
        bs.inputs['Base Color'].default_value=(1,1,1,1)
        bs.inputs['Roughness'].default_value=.78
        v=m.node_tree.nodes.new('ShaderNodeVertexColor')
        v.layer_name='Enamel'
        m.node_tree.links.new(v.outputs[0],bs.inputs['Base Color'])
        mats.append(m)
    frame()
    atlas()
    plinth()
    bpy.context.scene.render.engine='CYCLES'
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(src/(mapid+'.blend')),compress=True)
    bpy.ops.export_scene.gltf(filepath=str(dst/(mapid+'.glb')),export_format='GLB',
      export_yup=True,export_vertex_color='ACTIVE',export_materials='EXPORT')
