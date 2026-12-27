"""伊奥恩·沃登。工厂后台 Blender 执行本文件，输出可编辑源件与桌游静态模型。
造型依据用户给出的三张转面图。以正视图的双脚之间为坐标原点，+Y 为背，+Z 为上。
"""
from pathlib import Path
from math import sin, cos, pi, copysign, exp, radians
import sys
import bpy, bmesh
from mathutils import Vector as V

assert bpy.app.background, '请使用 Blender --background --factory-startup'
OUT = Path(__file__).resolve().parent
sys.path.insert(0,str(OUT.parent))
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
S = 1.685 / 635
Z0 = .18
tau = 2*pi
X,Y,Z=V((1,0,0)),V((0,1,0)),V((0,0,1))

def mat(name,color,metal=0.,rough=.46):
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    rgb=[int(color[j:j+2],16)/255 for j in (0,2,4)]
    val=tuple(x/12.92 if x<.04045 else ((x+.055)/1.055)**2.4 for x in rgb)+(1.,)
    m.diffuse_color=val
    b=next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
    for k,v in (('Base Color',val),('Metallic',metal),('Roughness',rough)):
        b.inputs[k].default_value=v
    if not metal: b.inputs['Specular IOR Level'].default_value=.11 if rough>.58 else .23
    return m

skin=mat('Honey','EF955F',0,.65)
nail=mat('Shell','F89F71',0,.47)
dark=mat('Stamped leather','3D1F15')
steel=mat('Silver','9C99B7',.42,.34)
edge=mat('Silver trim','CDC9E4',.43,.29)
shade=mat('Blue steel','5F5B7C',.34,.38)
slate=mat('Lining','323048')
jet=mat('Padding','292338')
blue=mat('Royal blue','193DCC',0,.61)
azure=mat('Cobalt','122FAD',0,.60)
navy=mat('Midnight','0B145D',0,.7)
crystal=mat('Sapphire','1155FF',.14,.23)
gold=mat('Sun','FFAB11',.54,.27)
cloth=mat('Muslin','FFE7CD')
cloth2=mat('Linen','F5D7B7')
leather=mat('Leather','754123',0,.43)

def group(name):
    global coll
    coll=bpy.data.collections.new(name)
    scene.collection.children.link(coll)

def mesh(name,m,v,f,smooth=True,bv=0,ang=30):
    data=bpy.data.meshes.new(name)
    data.from_pydata([(a*S,b*S,c*S+Z0) for a,b,c in v],[],f)
    data.materials.append(m)
    bm=bmesh.new()
    bm.from_mesh(data)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    if bm.calc_volume(signed=True)<0:
        bmesh.ops.reverse_faces(bm,faces=list(bm.faces))
    for poly in bm.faces:
        poly.smooth=smooth and len(poly.verts)<6
    bm.to_mesh(data)
    bm.free()
    ob=bpy.data.objects.new(name,data)
    coll.objects.link(ob)
    if bv:
        mod=ob.modifiers.new('Rounded edge','BEVEL')
        mod.width=bv*S
        mod.segments=2
        mod.limit_method='ANGLE'
        mod.angle_limit=radians(ang)
        mod.harden_normals=True
        ob.modifiers.new('切面','WEIGHTED_NORMAL')
        mod.use_clamp_overlap=False
    return ob

def rings(name,m,rows,smooth=True,bv=0,ang=30):
    n=len(rows[0])
    v=[v for row in rows for v in row]
    f=[list(reversed(range(n))),list(range(len(v)-n,len(v)))]
    for i in range(0,len(v)-n,n):
        for j in range(n):
            a,b=i+j,i+(j+1)%n
            f.append([a,b,b+n,a+n])
    return mesh(name,m,v,f,smooth,bv,ang)

def sp(a,p):
    return copysign(abs(a)**p,a)

def hoop(center,u,v,n=20,p=1):
    return [V(center)+V(u)*sp(sin(t*tau/n),p)-V(v)*sp(cos(t*tau/n),p) for t in range(n)]

def loft(name,m,keys,n=20,p=1,warp=None,**kw):
    rows=[]
    for k in keys:
        x,y,z,w,d=k[:5]
        row=hoop((x,y,z),X*w,Y*d,n,p)
        if warp:
            row=[warp(pt,i*tau/n,k) for i,pt in enumerate(row)]
        rows.append(row)
    return rings(name,m,rows,**kw)

def interp(keys,step):
    out=[]
    for i in range(len(keys)-1):
        a,b,c,d=[keys[min(max(j,0),len(keys)-1)] for j in (i-1,i,i+1,i+2)]
        for s in range(step):
            t=s/step
            out.append([v+.5*t*((w-u)+t*((2*u-5*v+4*w-x)+t*(3*v-3*w+x-u))) for u,v,w,x in zip(a,b,c,d)])
    return out+[keys[-1]]

def flow(name,m,keys,axis=Y,n=12,p=1,step=1,**kw):
    path=interp(keys,step) if step>1 else keys
    rows=[]
    for j,key in enumerate(path):
        normal=(V(path[min(j+1,len(path)-1)][:3])-V(path[max(0,j-1)][:3])).normalized()
        if name in ('Bicep','Padded arm','Wrist','Arch'):
            def vec(i):return V(path[min(max(i,0),len(path)-1)][:3])
            normal=(vec(j+4)-vec(j-4)).normalized()
        u=normal.cross(axis).normalized()
        v=normal.cross(u)
        rows.append(hoop(key[:3],u*key[3],v*key[-1],n,p))
    return rings(name,m,rows,**kw)

def orb(name,m,c,r,n=16,l=9,rot=None):
    rows=[]
    for j in range(l+1):
        a=pi*((j+.08)/(l+.16)-.5)
        row=hoop(Z*(r[2]*sin(a)),X*(r[0]*cos(a)),Y*(r[1]*cos(a)),n)
        rows.append([V(c)+(rot@pt if rot else pt) for pt in row])
    return rings(name,m,rows)

def panel(name,m,outline,y,th,bv=0,**kw):
    return rings(name,m,[[(x,(y(x,z) if callable(y) else y)+offset,z) for x,z in outline] for offset in (-th/2,th/2)],bv=bv,**kw)

def gem(name,m,outline,c,back,bv=0):
    n=len(outline)
    v=outline+[c]+[(x,y+back,z) for x,y,z in outline]
    f=[(j,(j+1)%n,n) for j in range(n)]+[(j,n+1+j,n+1+(j+1)%n,(j+1)%n) for j in range(n)]+[tuple(range(n+1,n*2+1))]
    return mesh(name,m,v,f,False,bv)

def grid(name,m,w,h,fn,thick,bv=0):
    # 参数曲面依给定厚度封边，保持布料、甲片两侧可见。
    v=[V(fn(i/w,j/h)) for j in range(h+1) for i in range(w+1)]
    a=lambda i,j:j*(w+1)+i
    f=[(a(i,j),a(i+1,j),a(i+1,j+1),a(i,j+1)) for j in range(h) for i in range(w)]
    n=len(v)
    v += [pt+(V(thick(i/w,j/h)) if callable(thick) else V(thick)) for j in range(h+1) for i in range(w+1) for pt in (v[a(i,j)],)]
    f += [tuple(n+k for k in reversed(face)) for face in f]
    border=[a(i,0) for i in range(w)]+[a(w,j) for j in range(h)]+[a(i,h) for i in range(w,0,-1)]+[a(0,j) for j in range(h,0,-1)]
    f += [(u,v,n+v,n+u) for u,v in zip(border,border[1:]+border[:1])]
    return mesh(name,m,v,f,True,bv)

def mirror(keys,s):
    return [(s*x,*row) for x,*row in keys]

group('03 · Greaves and sabatons')
for s in (-1,1):
    loft('Breeches',jet,mirror([(80,-9,127,30,37),(83,-12,141,37,41),(87,-9,151,38,42),(84,-11,157,43,46),(84,-10,163,42,48),(79,-9,169,45,47),(78,-8,182,46,47),(73,-4,203,45,47),(60,0,240,39,44),(48,1,281,35,43),(44,1,298,39,48)],s),20,.87)
    def foot(pt,t,k):
        x,y,z=pt
        x=x*(1-.17*(y/75))
        a=s*.443
        return (s*111+x*cos(a)-y*sin(a),1+x*sin(a)+y*cos(a),z)
    loft('Outsole',jet,[(0,-20,0,39,66),(0,-20,2,40,67),(0,-20,7,40,67)],24,.68,foot)
    loft('Foot rim',steel,[(0,-20,4,40,66),(0,-20,6,41.5,68),(0,-20,14,41.5,68),(0,-20,16,40,66)],24,.68,foot)
    loft('Boot',shade,[(0,-20,14,38,65),(0,-20,24,38,63),(0,-17,32,36,55),(0,-11,37,34,47),(0,0,44,32,35),(0,4,51,32,33),(0,5,70,28,32)],24,.68,foot)
    loft('Toe cap',steel,[(0,-49,15,39,37),(0,-49,18,39.4,38.5),(0,-49,27,38,37),(0,-47,37,36,35),(0,-46,39,34,34),(0,-41,42,29,29),(0,-38,43,23,26)],24,.67,foot)
    def instep(u,t,dy=0,add=0):
        q=pi*(u-.5)
        x=(39.6-3*t+add)*sin(q)
        y=-52+44*t+dy-1.2*abs(sin(q))
        z=16+(31+22*t+add)*sp(cos(q),.78)
        return foot((x,y,z),0,())
    def arch_depth(u,d):
        a=s*.443
        q=pi*(u-.5)
        return (-d*sin(q)*cos(a),-d*sin(q)*sin(a),-d*cos(q))
    grid('Vamp plate',steel,22,9,instep,lambda u,t:arch_depth(u,3.5),.38)
    for t0 in (.12,.45,.91):
        grid('Arch seam',shade,22,2,lambda u,t:instep(u,t0+.057*t,0,1.04), lambda u,t:arch_depth(u,1.94),.22)
    def shin(pt,t,k):
        x,y,z=pt
        h=k[5] if len(k)>5 else 5
        return x,y,z+h*(1-abs(sp(sin(t),.84)))*max(0,cos(t))
    loft('Greave',steel,mirror([(111,5,54,32,36),(111,5,68,32,35),(107,4,85,31,33),(99,2,110,34,37),(96,1,125,39,41),(94,0,143,40,40)],s),20,.88,shin)
    def ankle(p,t,k):
        x,y,z=p
        return (x,y,z+k[5]*max(0,cos(t))**1.6)
    loft('Sollerets',slate,mirror([(111,4,42,37,42,11),(111,4,46,39,43,11),(111,4,57,37,41,11)],s),28,.94,ankle)
    loft('Heel cuff',steel,mirror([(111,4,50,39,43,12),(111,4,52,40,44,12),(111,4,62,37,42,13),(111,4,64,35,40,13)],s),28,.94,ankle)
    loft('Knee cuff',steel,mirror([(96,2,117,39,41,-22),(96,2,120,42,44,-22),(94,0,138,43,46,-19),(94,0,140,40,43,-19)],s),24,.88,shin)
    for d in (-1,1):
        orb('Knee stud',edge,(s*(94+d*39),-15,128),(5,5,5),10,6)
        orb('Ankle stud',edge,(s*(111+d*36),-11,58),(4.5,4.5,4.5),10,6)
    # 膝甲从护胫中线向两侧折回，顶峰朝外，内侧暗边包住护腿。
    def plate(x,y,z):
        a=.487
        return V((s*(91+x*cos(a)-y*sin(a)), -47+x*sin(a)+y*cos(a), z))
    points=[(-39,157),(-15,173),(1,206),(18,181),(41,174),(30,150),(15,124),(-15,140)]
    rim=[plate(x, -13+.006*x*x, z) for x,z in points]
    pole=plate(4,-36,162)
    back=plate(1,13,160)
    border=[p.lerp(pole,.062) for p in rim]
    plateverts=border+rim+[p+V((-s*10,24,0)) for p in rim]+[pole,back]
    faces=[]
    for i in range(8):
        j=(i+1)%8
        faces.extend([[i,j,24],[i,8+i,8+j,j],[8+i,16+i,16+j,8+j],[16+i,25,16+j]])
    shell=mesh('Knee crest',steel,plateverts,faces,False,.66)
    shell.data.materials.append(edge); shell.data.materials.append(shade)
    for i,f in enumerate(shell.data.polygons):
        if i%4==1 or (i%4==0 and i//4 in (0,1,3)):f.material_index=1
        if i%4==3:f.material_index=2
    # 一道收口分隔胫甲、衬皮与铆接的上沿。
    loft('Knee welt',edge,mirror([(96,1,116,39.6,41.6,-22),(96,1,119,42.3,44.3,-22),(96,1,123,42.6,44.6,-22),(96,1,125,41.9,43.9,-22)],s),24,.88,shin)
    loft('Collar joint',slate,mirror([(94,1,135,42,45,-19),(93,1,139,43.6,46.6,-19),(93,1,144,41,43,-19)],s),24,.88,shin)
group('04 · Cuirass and straps')
loft('Waist',slate,[(0,3,222,86,50),(0,3,280,82,59),(0,3,346,82,53)])
def chest(pt,t,k):
    x,y,z=pt
    return x,y if y<0 else y*.78,z+min(18,abs(x)*.6)*max(0,cos(t))
loft('Cuirass',steel,[(0,3,268,73,48),(0,3,286,74,51),(0,3,308,79,55),(0,3,347,104,68),(0,3,379,110,72),(0,3,408,108,71),(0,3,439,97,58),(0,3,457,60,49)],28,.82,chest)
for i in range(3):
    z=302+i*24
    w=88+i*9
    d=59+i*6
    loft('Lame',steel,[(0,3,z,w-5,d-4),(0,3,z+3,w,d),(0,3,z+16,w+6,d+5),(0,3,z+30,w+8,d+6)],24,.8,chest)
def strap(u,t):
    x=-108+192*t+(u-.5)*15
    z=455-145*t+(u-.5)*19
    y=-89+31*(1-t)**4+42*t**3.6
    return x,y+max(0,1-4*t)**2*20,z
grid('Cross belt',leather,5,24,strap,(0,10,0),1.2)
flow('Baldric pin',edge,[(-45,-89,403,3.7),(-35,-89,414,3.7)],Y,8,bv=.5)
loft('Belt',leather,[(0,1,286,84,61),(0,1,288,89,64),(0,1,308,89,64),(0,1,311,85,60)],32,.8)
panel('Clasp',steel,[(-21,280),(21,280),(21,313),(-21,313)],-66,9,2)
panel('Clasp inset',leather,[(-12,286),(12,286),(12,307),(-12,307)],-70,5,1)
for s in (-1,1):
    for x in (32,43,54):
        orb('Belt pin',dark,(s*x,1-64*(1-(x/89)**2.5)**.4,298),(1.6,1.6,1.6),8,5)
    def tasset(u,t,offset=0):
        a=.47+.078*t+1.49*u
        r=82+38*t+offset
        return (s*r*sin(a),-(66+25*t+offset)*cos(a)+2,
                303-87*t-6*sin(pi*u)**2*t+12*cos(a)*t+11*abs(2*u-1)*t)
    grid('Tasset rim',edge,14,8,tasset,lambda u,t:(-s*10*sin(.46+1.58*u),10*cos(.46+1.58*u),1),1.1)
    grid('Tasset',steel,14,8,lambda u,t:tasset(.087+u*.81,t*.868,3),lambda u,t:(-s*7*sin(.57+1.25*u),7*cos(.57+1.25*u),1),.85)
    orb('Stud',edge,tasset(.08,.18,3),(4.4,4.4,4.4),10,6)
panel('Tabard',azure,[(-34,297),(-34,181),(0,157),(34,181),(34,297)],-58,11,2)

group('05 · Mantle')
# 以背脊、两道深褶、卷边为经线，控制后视三角形褶与侧面向里扣的下摆。
def cloak(u,t):
    side=2*u-1
    k=abs(side)
    def seam(x1,y1,z1,x2,y2,z2,bow=0):
        return (x1+(x2-x1)*t+bow*sin(pi*t),y1+(y2-y1)*t,z1+(z2-z1)*t)
    flare=sin(pi*t**4)
    corners=[seam(0,69,466,0,108,58),seam(41,61,461,56,135,75,-5),
             seam(68,56,456,96,94,97,-10),seam(81,48,452,125,92,92,-5),
             seam(91,39,451,143,100,126,3),seam(101,29,448,163-10*side,80,108,16),
             seam(103,22,444,163-9*side,50,90,24),
             seam(103,16,437,166-8*side,19,94,18),
             seam(105,11,432,133-12*side,10,106+21*side,23)]
    if side<0:
        corners[-1]=seam(104,12,432,151,5,72,25)
        corners[-2]=seam(105,15,440,157,19,82,28)
    j=min(7,int(k*8))
    a=k*8-j
    row=[]
    for i in range(3):
        p,b,c,q=[corners[max(0,min(8,l))][i] for l in (j-1,j,j+1,j+2)]
        row.append(b+.5*a*((c-p)+a*((2*p-5*b+4*c-q)+a*(3*b-3*c+q-p))))
    x,y,z=row
    x+=23*flare*k**4
    d=t+.53*k**1.31
    y+=(21*exp(-((d-.31)/.107)**2)-6*exp(-((d-.47)/.08)**2)+16*exp(-((d-.66)/.22)**2))*max(0,1-k*1.5)
    z-=11*exp(-((k-.2)/.23)**2)*t**5
    return (x if side>=0 else -x,y,z)
def inward(u,t):
    direction=V(cloak(min(1,u+.002),t))-V(cloak(max(0,u-.002),t))
    inner=V((direction.y,-direction.x,0)).normalized()
    return inner*3.5+V((0,0,.35))

mantle=grid('Cloak',blue,80,26,cloak,inward)
mantle.data.materials.append(navy)
for i,f in enumerate(mantle.data.polygons):
    if 80*26<=i<80*52:f.material_index=1
# 贴甲的V领，胸口留出胡子、下颌和星月徽章的空间。
# 上沿与内衬都是闭合环。V 口沿纵向封边，避免用一张非平面多边形盖住颈部。
def collar():
    n=48
    sections=[(54,61,465),(60,67,468),(60,67,486),(59,66,490),
              (56,63,492),(50,56,492),(49,55,489),(48,54,465)]
    vertices=[]
    for w,d,z in sections:
        for i in range(n):
            a=tau*i/n
            x=w*sp(sin(a),.9)
            y=1-d*sp(cos(a),.94)
            vertices.append((x,y,z-21*max(0,cos(a))**2+min(abs(x)*.22,5)))
    quads=[]
    for j in range(len(sections)):
        for i in range(n):
            a,b=j*n+i,j*n+(i+1)%n
            quads.append((a,b,(b+n)%len(vertices),(a+n)%len(vertices)))
    neck=mesh('Gorget',steel,vertices,quads)
    neck.data.materials.append(edge)
    neck.data.materials.append(slate)
    for i,f in enumerate(neck.data.polygons):
        f.material_index=2 if i//n>=5 else 1 if i//n>=3 else 0
collar()
def shawl(pt,t,k):
    x,y,z=pt
    front=max(0,cos(t))
    back=max(0,-cos(t))
    z+=min(abs(x)*.23,21)*abs(cos(t))**.65
    if k[5]:
        z-=(18 if k[5]==9 else 14)*(1-front**2)
        z+=k[5]*(1 if round(t*36/tau)%2 else -1)*front**.4
    if back>0:
        z-=min(49,max(0,1.18*(467-z)))*back**3
        y+=(7+max(0,(470-z)*.14))*back**2
    return (x,y,z)
loft('Mantle',blue,[(0,1,411,107,77,9),(0,1,415,112,83,9),(0,1,421,115,84,5),(0,1,429,119,85,0),(0,1,440,117,80,0),(0,1,448,111,75,0),(0,1,454,95,74,0),(0,1,459,77,71,0),(0,1,465,58,65,0),(0,1,460,52,61,0)],36,.95,shawl)
# 左右衣角下方露出浅银色胸甲。
def gorget_plate(u,t):
    x=(u-.5)*184
    z=360+67*t+abs(x)*.21
    return x,-76+39*(x/92)**2+3*abs(x/92),z
grid('Breastplate',steel,28,8,gorget_plate,(0,10,0),.43)
def scarf(p,t,k):
    x,y,z=p
    return x,y,z-23*abs(cos(t))**2+min(abs(x)*.15,6)
loft('Collar fold',blue,[(0,1,445,93,71),(0,1,461,104,79),(0,1,478,86,74),(0,1,484,69,69),(0,1,485,62,68),(0,1,480,56,64)],44,1,scarf)
def emblem(x,z):
    return -75+.427*(x-52)+.14*(z-448)
def moon(u,t):
    a=radians(119+223*u)
    w=2.5+12.5*sin(pi*u)**.78
    x=57+(26-w*t)*cos(a)
    z=450+(26-w*t)*sin(a)
    return x,emblem(x,z)-4,z
grid('Crescent',edge,32,2,moon,(0,12,0),.37)
def spark(x,z,w,y):
    return [(x+sin(i*pi/4)*r,y(x+sin(i*pi/4)*r,z+cos(i*pi/4)*r),z+cos(i*pi/4)*r) for i in range(8) for r in [w*(.46 if i%2 else 1)]]
gem('Stella',edge,spark(62,454,14,lambda x,z:emblem(x,z)-5),(62,emblem(62,454)-11,457),11,.42)
group('06 · Sword')
# 双面剑刃棱线、深浅两级切削斜面。入砖处采用平口。
H=-122
def blade(z,w,t):
    return [(w*dx,H+t*dy,z) for dx,dy in [(0,-1),(.73,-.52),(1,-.14),(1,.14),(.73,.52),(0,1),(-.73,.52),(-1,.14),(-1,-.14),(-.73,-.52)]]
sword=rings('Fuller',steel,[blade(*k) for k in [(0,16,6),(77,21,7),(164,23,9),(177,27,10),(187,30,10),(196,26,10),(208,23,10),(218,23,10),(229,25,10),(236,29,11),(243,25,11),(256,24,11)]],False,.75)
sword.data.materials.append(edge)
flow('Blade ridge',edge,[(0,H-6,1,.55),(0,H-7,77,.91),(0,H-9,164,.96),(0,H-10,210,.85)],X,6,.75)
for f in sword.data.polygons:
    if f.center.x and abs(f.normal.x)>.32:f.material_index=1
for cz,w,h in [(68,7,27),(187,10,26)]:
    for d in (1,-1):
        y=H+d*(8 if cz<100 else 10)
        gem('Blade inlay',crystal,[(0,y,cz+h),(w,y-d*1.8,cz),(0,y,cz-h),(-w,y-d*1.8,cz)],(0,y+d*3,cz),-d*5,.3)
loft('Grip',azure,[(0,H,253,11,11),(0,H,331,11,11)],16)
for i in range(6):
    z=270+10*i
    loft('Bound grip',blue,[(0,H,z,10.9,10.9),(0,H,z+1,11.8,11.8),(0,H,z+8.5,11.8,11.8),(0,H,z+9.5,11,11)],16)
loft('Pommel',gold,[(0,H,323,12,12),(0,H,338,17,17),(0,H,344,14,14),(0,H,347,7,7)],16)
loft('Collar',gold,[(0,H,251,17,15),(0,H,274,12,12)],12,bv=1)
# 护手的两道弧线均按截面收尖
for s in (-1,1):
    keys=[(0,241,20,16),(9,244,17,15),(15,246,14.5,14),(22,249,11.5,13),(29,250,9.5,13),(35,250,9,12),(40,249,10,11),(44,247,13,10),(47,245,17,10),(49,247,21,9),(51,249,24,8),(54,249,20,7),(57,249,13,5),(58,249,5,3)]
    rings('Crossguard',gold,[[(x*s,H+d*v,z+h*u) for u,v in [(1,0),(.88,.74),(.5,1),(-.58,1),(-1,.5),(-1,-.5),(-.58,-1),(.5,-1),(.88,-.74)]] for x,z,h,d in keys],False,.72)
for d in (-1,1):
    def diamond(name,m,y,w,z0,z1,z2,h):
        gem(name,m,[(0,y,z0),(w,y,z1),(0,y,z2),(-w,y,z1)],(0,y+d*h,z1),-d*9,.55)
    diamond('Guard tail',gold,H+d*14,10.5,243,218,169,5)
    diamond('Setting',gold,H+d*18,18,284,258,235,5)
    diamond('Jewel',crystal,H+d*23,11,273,258,244,7)

group('07 · Arms')
from hero_finish import sculpt
flow('Padded arm',jet,[(-92,4,431,40),(-111,4,405,49),(-120,0,382,45),(-125,-7,366,45),(-120,-17,348,48),(-118,-28,340,45),(-117,-42,339,34)],X,20,.84,2)
arm1=flow('Bicep',skin,[(90,1,425,35),(101,3,411,39),(109,1,393,39),(115,-6,375,40),(118,-17,362,36),(118,-29,351,33),(117,-39,348,25)],X,24,.96,3)
def sleeve(p,t,k):
    x,y,z=p
    return x,y,z-(1-abs((t*7/pi)%2-1))*k[5]+(x-110)*-.39+10
loft('Short sleeve',blue,[(110,0,399,48,51,23),(110,0,403,49,52,23),(106,2,424,46,49,0),(97,4,441,40,46,0),(90,4,455,34,37,0),(85,4,461,25,26,0),(85,4,466,15,16,0),(85,4,468,5,6,0)],42,.91,sleeve)
arm2=flow('Forearm',skin,[(118,-9,345,19),(118,-21,348,32),(114,-40,352,36),(106,-53,354,36),(93,-75,355,34),(72,-93,356,31),(53,-109,358,25),(46,-114,358,21)],Z,24,.89,3)
arm=sculpt([arm1,arm2],'裸臂',1.35*S,9,.12)
# 星印沿小臂表面铺开。纹样厚度小于 1 毫米。
def tattoo(u,v):
    w=2*v-1
    r=(1-abs(w))**1.84
    x=123+16*w
    z=357+.6*w+(2*u-1)*(14*r+.25)
    point=V((x,-165,z))*S+V((0,0,Z0))
    hit,loc,n,_=arm.ray_cast(point,V((0,1,0)))
    assert hit
    return (loc-V((0,0,Z0)))/S+n*.37
grid('Northstar',blue,8,24,tattoo,(0,2,0))
for i in range(4):
    x=80-i*11
    y=-85-i*8.7
    r=35.8-i*2.37
    flow('Bandage',cloth if i%2==0 else cloth2,[(x+8,y+6,356+i,r-3),(x+6,y+5,356+i,r-.4),(x+3,y+2,356+i,r),(x-4,y-3,356+i,r-1),(x-7,y-5,356+i,r-3)],Z,26,.91)
def tie(u,t):
    x=76+24*u+8*sin(pi*t*.69)-3*t
    y=-75-67*sin(min(1,t*1.83)*pi/2)+10*u+6*t
    return x,y-3*sin(u*pi),391-104*t**1.46+9*(1-abs(2*u-1))*t**5-1.8*cos(pi*u)
grid('Bandage end',cloth,8,22,tie,(1,3,-1),.67)
# 护臂用三组连续的斜截面。外肘为尖棱，腕口保留深色衬皮。
def vambrace(name,m,keys,p=.8):
    rows=[]
    for x,y,z,r,angle in keys:
        a=radians(angle)
        row=hoop((x,y,z),V((sin(a),cos(a),0))*r,Z*r,16,p)
        rows.append(row)
    ob=rings(name,m,rows)
    if name not in ('Wrist','Inner cuff'):
        for e in ob.data.edges:
            a,b=e.vertices
            if abs(a-b)==16 and a%16 in (1,5,9,13):e.use_edge_sharp=True
    return ob
vambrace('Gauntlet',steel,[(-117,-53,348,38,45),(-109,-64,351,42,43),(-103,-73,353,42,41),(-93,-84,355,37,39),(-69,-105,360,30,34),(-51,-118,362,26,29),(-40,-124,363,24,25)])
vambrace('Couter',steel,[(-146,-27,342,8,53),(-140,-37,343,26,51),(-129,-50,346,39,49),(-116,-63,350,46,44),(-110,-69,352,46,43),(-108,-71,352,44,43)])
vambrace('Couter ridge',shade,[(-131,-47,346,38,49),(-130,-48,346,41,49),(-128,-50,347,42,49),(-127,-51,347,41,49)])
vambrace('Vambrace edge',shade,[(-110,-69,352,45,43),(-109,-70,352,46,43),(-106,-73,353,45,43),(-105,-74,353,41,43)])
vambrace('Wrist',steel,[(-67,-108,360,29,30),(-64,-110,360,31,30),(-52,-118,362,30,29),(-49,-120,362,28,28)],.96)
vambrace('Inner cuff',slate,[(-51,-119,362,28,28),(-48,-121,362,28,27),(-43,-123,363,26,26),(-41,-124,363,25,26)],.95)
# 外翻肩甲，沿肩斜度做拱洞和内沿。
def shoulder(p,t,k):
    x,y,z=p
    return x,y,z+(x+122)*.45-9*abs(cos(t))**5
loft('Pauldron',steel,[(-120,0,408,54,60),(-120,0,433,59,67),(-121,0,455,56,63),(-122,0,472,45,52),(-124,0,487,33,40),(-123,0,492,22,23),(-123,0,494,10,12)],32,.92,shoulder)
loft('Shoulder rim',edge,[(-122,0,397,67,74),(-122,0,401,70,83),(-122,0,405,69,85),(-122,0,419,63,82),(-122,0,423,56,70)],32,.9,shoulder,bv=.87)
for s in (-1,1):
    arch=[(-164,52,393),(-169,51,425),(-164,55,444),(-153,58,463),(-137,62,479),(-125,64,471),(-118,69,456),(-116,71,439),(-117,70,411)]
    flow('Arch',edge,[(x,y*s,z,8.6,13) for x,y,z in arch],Y,10,.55,3)
    panel('Arch recess',shade,[(x+.5,z-3) for x,y,z in arch],lambda x,z:s*(45+(x+169)*.35),21,1)
fin_keys=[(-85,434,18,70),(-81,451,22,69),(-87,478,20,59),(-97,501,16,45),(-109,520,10,31),(-125,546,1.05,2)]
wing=loft('Shoulder fin',steel,[(x,0,z,w,d) for x,z,w,d in fin_keys],12,.68)
wing.data.materials.append(edge)
for f in wing.data.polygons:
    if f.normal.x>.60:f.material_index=1
for ed in wing.data.edges:
    a,b=ed.vertices
    if abs(a-b)==12 and a%3==0:ed.use_edge_sharp=True

group('08 · Hands')
# 左手贴剑，四指绕过剑首。右手掌指关节呈扇形，越靠拇指越远离观察者。
lo=[flow('Lower palm',skin,[(55,-105,358,17,18),(43,-115,357,22,22),(33,-121,354,22,23),(22,-122,348,22,22),(9,-121,345,20,22),(-6,-119,345,19,19),(-19,-119,344,14,12),(-24,-119,345,6,6)],Z,24,.82,3)]
for i,(x,z,r) in enumerate([(-27,344,5.7),(-15,339,6.18),(-2.6,336,6.34),(10.3,335,6.56)]):
    lo.append(flow('Lower finger',skin,[
        (x+12,-122,z+16,r*1.36),(x+5,-132,z+9,r*1.26),(x,-140,z+2,r*1.08),
        (x-1,-141,z-4,r*.96),(x+.4,-139,z-9,r),(x+1,-135,z-12,r*.91),
        (x+1,-130,z-14,r*.88),(x+3,-126,z-15,r*.71),(x+4,-123,z-14,r*.24)],X,14,.87,3))
lo.append(flow('Lower thumb',skin,[(39,-111,354,13),(30,-103,358,11),(20,-100,360,10),(10,-100,359,9),(-3,-103,356,8),(-11,-108,352,7),(-15,-111,351,3)],Z,14,step=3))
lower=sculpt(lo,'扶剑手',.745*S,7,.235)
for vertex in lower.data.vertices:
    x,y,z=(vertex.co-V((0,0,Z0)))/S
    vertex.co.y += S*5*exp(-((x-25)/22)**2-((z-363)/12)**2)*max(0,min(1,(-y-113)/20))
hi=[flow('Upper palm',skin,[(-54,-117,362,16,17),(-43,-124,363,17,18),(-34,-130,368,18,21),(-25,-132,375,19,26),(-16,-130,380,16,26),(-7,-127,383,13,24),(3,-121,388,9,18),(11,-117,386,6,9)],Z,26,.80,3)]
for i,(x,y,z,r,reach) in enumerate([(-23,-150,369,6.0,24),(-15,-144,378,6.62,27),(-5,-137,386,6.95,28),(7,-130,391,6.68,26)]):
    hi.append(flow('Upper finger',skin,[
        (x-8,y+7,z-2,r*1.2),(x,y,z,r*1.21),(x+5,y-3,z-2,r*1.09),
        (x+13,y-7,z-8,r*.96),(x+16,y-7.8,z-11,r*1.05),
        (x+reach-3,y-8,z-16,r*.89),(x+reach-1,y-8,z-20,r*.91),
        (x+reach+1,y-7.7,z-24,r*.86),(x+reach+1.5,y-7,z-26.6,r*.66),
        (x+reach+1.5,y-6.5,z-27.9,1.45)],Y,16,.83,3))
hi.append(flow('Upper thumb',skin,[(-37,-117,366,12),(-29,-108,369,12),(-21,-101,368,11),(-12,-97,364,9),(-3,-97,361,8),(5,-98,355,6),(6,-99,352,2.2)],Z,12,step=3))
glove=sculpt(hi,'叠剑手',.62*S,7,.14)
def nailplate(cx,cz,r,slope):
    def surface(u,v):
        a=(2*u-1)*r
        b=(2*v-1)*r*1.05*(1-abs(2*u-1)**3)**.3
        x=cx+a*cos(slope)+b*sin(slope)
        z=cz-a*sin(slope)+b*cos(slope)
        hit,loc,n,_=glove.ray_cast(V((x,-210,z))*S+V((0,0,Z0)),V((0,1,0)))
        assert hit
        return (x,loc.y/S-.105-.18*sin(u*pi)*sin(v*pi),z)
    grid('指甲',nail,10,8,lambda a,b:surface(.001+.998*a,b),(0,.8,0))
for x,z,r,s in [(1.8,346,3.25,-.46),(13.3,355,3.5,-.48),(24.3,363,3.7,-.47),(34.1,368,3.4,-.39)]:
    nailplate(x,z,r,s)

for ob in scene.objects:
    key=ob.name.partition('.')[0]
    if key in ('Knee cuff','Heel cuff','Sollerets','Vamp plate','Couter','Shoulder rim','Arch','Bandage','Foot rim','Tasset','Tasset rim','Gorget','Wrist','Belt','Boot','Couter ridge','Cloak'):
        bm=bmesh.new()
        bm.from_mesh(ob.data)
        for e in bm.edges:
            if e.calc_face_angle(0)>radians(37):e.smooth=False
        bm.to_mesh(ob.data)
        bm.free()


if __name__=='__main__':
    from hero_finish import publish
    sys.path.insert(0,str(OUT))
    from iaon_head import build
    publish(OUT,'iaon',build)
