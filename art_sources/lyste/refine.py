"""莉丝忒 • 在 Blender MCP 中定稿的四肢修形。只对 base.py 生成的初始分件运行一次。
局部坐标沿用 base.py，X 向画面右、Y 向后，d 向下。一个单位为 1/412 米。
在独立后台进程中运行时只保存习作，日常导出游戏模型请用 build.py。
"""
import bpy, bmesh
import numpy as np
from math import cos,sin,tau,pi,radians,exp,copysign,sqrt
from mathutils import Vector as V, Matrix as M
S=412.
s=bpy.context.scene
objs=s.objects
def world(p): return V((p[0],p[1],806.32-p[2]))/S
def draft(p): return V((p[0]*S,p[1]*S,806.32-p[2]*S))
def unit(v): return V(v).normalized()
def mix(a,b,u): return V(a).lerp(V(b),u)
def smooth(x):
    t=max(0.,min(1.,x))
    return t*t*(3.-2.*t)
def gauss(x,w): return exp(-((x/w)**2))
def signedpow(x,r): return copysign(abs(x)**r,x)
def array(me,prop='co'):
    arr=np.empty((len(me.vertices),3),np.float32)
    me.vertices.foreach_get(prop,arr.ravel())
    return arr
def coords(o):
    return array(o.data)*[S,S,-S]+[0,0,806.32]
def align(o,pts):
    o.data.vertices.foreach_set('co',((np.asarray(pts)-[0,0,806.32])/[S,S,-S]).astype(np.float32).ravel())
    o.data.update()
def color_layer(me):
    return me.color_attributes.get('Pigment') or me.color_attributes.new(name='Pigment',type='BYTE_COLOR',domain='CORNER')
def rgba(me):
    a=np.empty((len(me.loops),4),np.float32)
    color_layer(me).data.foreach_get('color',a.ravel())
    return a
def colorize(me,rgb):
    col=color_layer(me)
    if len(rgb)==len(me.vertices):
        ix=np.empty(len(me.loops),np.int32)
        me.loops.foreach_get('vertex_index',ix)
        rgb=rgb[ix]
    col.data.foreach_set('color',np.c_[rgb[:,:3].clip(.0002,1.),np.ones(len(me.loops))].astype(np.float32).ravel())
    me.color_attributes.active_color=col
    me.update()

class Cage:
    """各指在同一笼子内从掌端或前掌分枝，共享指蹼边。保留全部指隙。"""
    def __init__(self):
        self.xyz=[]
        self.faces=[]
    def pt(self,p):
        i=len(self.xyz)
        self.xyz.append(V(p))
        return i
    def join(self,a,b,closed=True):
        assert len(a)==len(b)
        for i in range(0 if closed else 1,len(a)):
            self.faces.append((a[i-1],a[i],b[i],b[i-1]))
    def ring(self,ring,prev=None):
        ix=[self.pt(v) for v in ring]
        if prev is not None:self.join(prev,ix)
        return ix
    def cap(self,row):
        if len(row)==8:
            v=self.pt(sum((self.xyz[i] for i in row),V())/8)
            self.faces.extend((row[i-1],row[i],row[(i+1)%8],v) for i in (1,3,5,7))
        else:self.faces.append(tuple(row))
    def branch(self,rim,shift=(0,0,0)):
        n=(len(rim)-4)//4
        assert n*4+4==len(rim)
        sep=[rim[0]]
        for i in range(1,n):
            line=2*i+1
            p=mix(self.xyz[rim[line]],self.xyz[rim[-line]],.51)
            sep.append(self.pt(p+V(shift)))
        sep.append(rim[len(rim)//2])
        return [[sep[i],rim[1+2*i],rim[2+2*i],rim[3+2*i],sep[i+1],rim[-3-2*i],rim[-2-2*i],rim[-1-2*i]] for i in range(n)]
    def bake(self,name,level=2,mat=None):
        ob=objs.get(name)
        if ob is None:
            ob=bpy.data.objects.new(name,bpy.data.meshes.new(name))
            s.collection.objects.link(ob)
            ob.parent=objs['Hover']
        old=ob.data
        oldname=old.name
        mat=mat or old.materials[0]
        m=bpy.data.meshes.new('截面 • '+name)
        m.from_pydata([world(p) for p in self.xyz],[],self.faces)
        b=bmesh.new()
        b.from_mesh(m)
        bmesh.ops.delete(b,geom=[v for v in b.verts if not v.link_faces],context='VERTS')
        bmesh.ops.recalc_face_normals(b,faces=list(b.faces))
        assert all(e.is_manifold and e.is_contiguous for e in b.edges),name
        b.to_mesh(m)
        b.free()
        m.update()
        m.materials.append(mat)
        ob.data=m
        if level:
            sub=ob.modifiers.new('指蹼与关节','SUBSURF')
            sub.levels=level
            sub.render_levels=level
            sub.quality=4
            graph=bpy.context.evaluated_depsgraph_get()
            out=bpy.data.meshes.new_from_object(ob.evaluated_get(graph))
            ob.modifiers.remove(sub)
            ob.data=out
            if not m.users:bpy.data.meshes.remove(m)
            m=out
        if not old.users:bpy.data.meshes.remove(old)
        m.name=oldname
        m.polygons.foreach_set('use_smooth',np.ones(len(m.polygons),np.bool_))
        m.update()
        return ob

def heat(me,oc=0):
    """皮肤保留红润的关节和朝上的浅色面，阴影留少量暖色反射。"""
    p=array(me)
    x,y,d=(p*[S,S,-S]+[0,0,806.32]).T
    nx,ny,nz=array(me,'normal').T
    light=np.clip(.79*nz-.49*ny-.37*nx,-1,1)
    def g(u,r): return np.exp(-(u/r)**2)
    knee=g(d-477,15)*g(x+10,26)+g(d-425,18)*g(x-54,33)*g(y+124,37)
    heel=g(d-600,11)*g(y-10,21)+g(d-497,11)*g(y+52,19)
    toes=g(d-642,10)+g(d-537,9)*g(x-34,23)
    fingers=g(d-296,21)*g(x+20,24)+g(d-315,23)*g(x-70,30)
    soft=.87*knee+.66*heel+.88*toes+.65*fingers
    blush=np.minimum(soft,1.)
    col=np.stack([.998-.025*blush,.423-.104*blush,.267-.073*blush],axis=1)
    low=np.maximum(-nz,0.)
    col[:,1]*=1.-.093*low
    col[:,2]*=1.-.065*low
    strength=.978+.177*light+.025*g(light-.54,.235)
    col*=strength[:,None]
    col*=1.-np.asarray(oc).reshape(-1,1)*[.43,.62,.59]
    colorize(me,col)
    return col

def leg(lift):
    c=Cage()
    sign=-1 if lift else 1
    prev=None
    # x、半宽、前缘 y/d、后缘 y/d。弯腿里侧压缩，外侧保持一条完整膝弧。
    if lift:
        section=[
          (21,17,-12,366,-12,415),(25,29,-26,359,-25,426),
          (32,32.5,-50,368,-45,434),(40,31,-73,378,-64,435),
          (47,28.4,-94,384,-79,433),(51,26.5,-111,391,-91,431),
          (54,25,-125,400,-98,430),(55.8,24.1,-134,409,-102,430.3),
          (56.4,23.3,-138.5,417,-102.4,431.4),
          (55.8,22.5,-138.6,426,-98.7,432.5),
          (54,21.6,-135,435,-92,434),
          (50.5,20.6,-129,442,-86,437),
          (46,21.0,-121,450,-81.4,441),
          (41.6,21.3,-111.9,458,-76.5,447),
          (37.8,20.8,-102.5,465,-72,453),
          (35,18.1,-94.7,471,-68.5,459),
          (33.7,15.45,-88.8,475.4,-65.34,465.7),
          (33.3,13.29,-85.68,479.4,-62.42,472.4)]
    else:
        section=[
          (-26,19,-16,366,18,370),(-26,30,-29,382,32,385),
          (-25,33,-35,406,34,406),(-23,32.8,-37,427,29,427),
          (-19.6,29,-39,447,19,447),(-15,24.9,-41,460,9,461),
          (-12.8,23.4,-43,469,5,470),(-11,22.9,-44,478,4,479),
          (-10.8,22,-43,485,4.6,484),(-11.7,21,-39.8,491,8,490),
          (-13.5,20.4,-35,496,11,496),(-15.8,21.5,-30.5,503,16,503),
          (-17.1,23.1,-26.6,512,22,512),(-17.1,23.3,-23,522,24,522),
          (-16.8,21.5,-20,533,22,533),(-15.7,17.8,-16.9,547,17.3,547),
          (-14.6,14.7,-14.8,559,14.8,559),(-14.3,13.5,-14.3,568,14.0,568)]
    for k,(x,width,y1,d1,y2,d2) in enumerate(section):
        row=[]
        for j in range(24):
            a=tau*j/24
            l=-cos(a)
            f=sin(a)
            u=(1-f)*.5
            yy=y1+(y2-y1)*u
            dd=d1+(d2-d1)*u
            if lift:
                dome=gauss(k-8.9,2.55)
                belly=gauss(k-13.8,2.5)
                xx=x+sign*l*width+f*(2.6*dome-1.6*belly)
                yy-=2.7*dome*max(0,f)**4
                dd+=.8*dome*max(0,f)**4
                xx-=belly*(1.18*l*l+.45*l)
                xx+=2.2*belly+.98*gauss(k-16,2.2)
                yy+=2.6*gauss(k-11,1.15)*max(0,f)**3
                # 髌骨下方略收，内侧腓肠肌比外侧更饱满。
                xx+=.8*gauss(k-11,1.6)*max(0.,l)
            else:
                dome=gauss(dd-479,13)
                belly=gauss(dd-513,18)
                xx=x+l*width+1.2*dome*f-1.65*belly*l*l
                yy-=1.35*dome*max(0,f)**6+1.1*belly*max(0,f)**9
                yy+=2.2*belly*max(0.,-f)*max(0.,l)
            row.append((xx,yy,dd))
        prev=c.ring(row,prev)
        if k==0:c.cap(prev)

    # 足背由踝骨延伸到跖趾交界。后缘先包裹跟骨，再贴向足弓。
    center=V((34.4,-70.5,486) if lift else (-14.3,0,580))
    size=.84 if lift else 1.
    roll=.268 if lift else .312
    pitch=.442 if lift else .061
    def local(p,w=1.):
        x,y,d=p
        y,d=y*cos(pitch*w)+d*sin(pitch*w), d*cos(pitch*w)-y*sin(pitch*w)
        x,y=x*cos(roll*w)-y*sin(roll*w),y*cos(roll*w)+x*sin(roll*w)
        return center+V((sign*x,y,d-(7.5*smooth(d/64) if lift else 0)))*size
    profile=[
       (0,13.5,-14,-6,14,-6),(-.3,13.5,-13.98,1,14.76,1.6),
       (-.9,14.8,-14.48,7,16.43,8.59),(-1.4,15.2,-16.15,13.7,18.32,15.68),
       (-1.7,15.2,-18.97,20.5,18.93,21.56),(-1.3,14.5,-22.96,26.7,17.15,26.67),
       (-.8,14.7,-26.93,32,12.1,30.1),(-.45,15.2,-29.19,35.5,5.19,33.81),
       (-.1,16.2,-31.34,39,-1.4,38.5),(.2,18.23,-33.15,42.8,-7.46,43.5),
       (.35,19.7,-34.57,45.9,-12.49,48.5),(.28,19.87,-35.6,49.76,-17.92,53.53)]
    spread=[-19.96,-19.52,-16.65,-13.49,-10.4,-7.11,-3.58,.03,4.04,8.26,13.71,19.14,19.87]
    for k,(cx,w,y1,d1,y2,d2) in enumerate(profile):
        row=[]
        for j in range(24):
            a=tau*j/24
            l=-cos(a)
            f=sin(a)
            L=signedpow(l,1-.28*smooth((k-5)/5))
            F=signedpow(f,1-.16*smooth((k-5)/5))
            inside=max(0,l)
            outer=max(0,-l)
            xx=cx+w*L-1.65*gauss(k-6.95,1.86)*inside**2
            yy=y1+(y2-y1)*(.5-.5*F)
            dd=d1+(d2-d1)*(.5-.5*F)
            yy+=.63*gauss(k-8.7,2.8)*outer
            yy-=3.45*gauss(k-7,1.8)*inside*max(0,-f)
            dd-=2.5*gauss(k-7.5,1.7)*inside*max(0,-f)
            dd-=4.32*outer**2*smooth((k-7)/5)
            dd+=1.*inside*smooth((k-7)/5)
            if k<4:
                xx+=1.13*inside*gauss(k-1.5,1.1)-1.23*outer*gauss(k-2.3,1.15)
            flow=smooth((k-6)/5.7)
            xx+=flow*(spread[min(j,24-j)]-xx)
            yy+=flow*(1.2*outer**2-1.13*inside)
            dd-=flow*.82
            p=local((xx,yy,dd),.42+.58*smooth((k+1)/5))
            row.append(p)
        prev=c.ring(row,prev)
    # 蹼底和前掌共面，靠足外缘的小趾根部略向内，五趾根依次向前错落。
    edges=[-19.58,-13.49,-7.11,.03,8.26,19.14]
    roots=[(-16.62,-27.36,51.62),(-10.36,-28.74,53.72),(-3.58,-29.73,55.18),
           (4.04,-30.82,56.32),(13.71,-30.76,56.77)]
    def web(x,y,z,r):
        return local((x,y-r*.943,z-r*.335))
    front=[]
    back=[]
    for j in range(11):
        i=j//2
        if j%2:
            x,y,z=roots[i]
            r=[4.72,5.36,5.94,6.26,7.16][i]
        else:
            x=edges[i]
            y=[-26.85,-28.09,-29.48,-30.3,-30.79,-30.15][i]
            z=[50.64,52.59,54.49,55.75,56.2,55.89][i]
            r=[3.29,4.59,4.95,5.51,6.07,4.86][i]
        front.append(web(x,y,z,r))
        back.append(web(x,y,z,-r*.96))
    prev=c.ring([local((-19.88,-26.61,50.74))]+front+[local((19.62,-30.1,56.1))]+back[::-1],prev)
    toes=c.branch(prev,local((0,-1.58,3.69))-center)
    tips=[(-16.11,-30.49,59.95,3.168,.64),(-9.87,-32.85,63.53,3.42,1.15),
          (-3.14,-35.26,66.01,3.81,1.54),(4.46,-37.06,67.98,4.24,1.79),
          (13.94,-38.36,67.65,5.63,1.36)]
    nails=[]
    for i,(xt,yt,zt,r,curl) in enumerate(tips):
        x0,y0,d0=roots[i]
        if lift:zt+=[-.28,.29,.36,1.06,2.1][i]
        prev=toes[i]
        def point(t):
            return V((x0+(xt-x0)*t,y0+(yt-y0)*t-curl*sin(pi*t),d0+(zt-d0)*t))
        # 近节从前掌直接延展，末节收束，趾垫偏足底一侧。
        for t,wide,deep,tilt in [(.256,.941,1.365,.43),(.38,.954,1.217,.452),
                (.519,.982,1.102,.411),(.659,.976,1.029,.294),(.771,.919,.946,.196),
                (.897,.723,.717,.11),(.966,.454,.463,.074),(1.,.16,.19,0.)]:
            x,y,z=point(t)
            row=[]
            for j in range(8):
                a=tau*j/8
                b=-signedpow(cos(a),.869)
                h=signedpow(sin(a),.842)
                offset=h*r*deep*(.925 if h>0 else 1.048)
                row.append(local((x+r*wide*b,y-offset*cos(tilt),z-offset*sin(tilt))))
            prev=c.ring(row,prev)
        c.cap(prev)
        # 由本趾末节的切线确定甲床朝向。
        pos=point(.638 if i<4 else .602)
        along=local(point(.716))-local(point(.555))
        across=local(pos+V((1,0,0)))-local(pos)
        n=across.cross(along)*sign
        nails.append((local(pos),n,across,r*size))
    obj=c.bake('抬膝' if lift else '垂足')
    return obj,nails

def legs():
    return [leg(False),leg(True)]

hem_names=('红袍 • 迎风下摆','四芒星 • 裙摆','四芒星 • 裙摆 • 芯','新月纹','翻起的内裙','菱形衣襟','衣襟 • 星','衣襟 • 星 • 芯','银踝环')
def drape():
    # 整片布和缝在其上的刺绣共享同一个变形，避免移动后分家。
    for o in list(objs):
        name=o.name.split('.')[0]
        if name not in hem_names:continue
        if name=='银踝环':
            rot=M.Rotation(-.161,3,'X')@M.Rotation(-.044,3,'Y')
            align(o,[V((-14.35,.25,573))+rot@(V(p)-V((-13,1,572))) for p in coords(o)])
            rgb=rgba(o.data)
            ix=np.empty(len(o.data.loops),np.int32)
            o.data.loops.foreach_get('vertex_index',ix)
            x,y,d=coords(o).T
            phi=np.arctan2(y,x+14.35)
            rim=np.exp(-((np.sin(phi+.82))/.285)**2)+.45*np.exp(-((np.sin(phi+2.27))/.35)**2)
            rgb[:,:3]*=(.965+.307*rim[ix])[:,None]
            colorize(o.data,rgb)
            continue
        xyz=[]
        for x,y,d in coords(o):
            if name=='翻起的内裙':
                flap=smooth((d-342)/57)*smooth((x+14)/75)*smooth((-y-12)/76)
                xyz.append((x-5.4*flap,y+12*flap+28*smooth((-x-12)/28)*smooth((d-386)/62)*smooth((-y+20)/55),d+5.5*flap+2.5*smooth((d-380)/60)))
            elif name in ('菱形衣襟','衣襟 • 星','衣襟 • 星 • 芯'):
                f=smooth((-y-46)/100)
                xyz.append((x+1.9*f,y+19*f,d+6.5*f))
            else:
                side=smooth((x-1)/55)
                front=smooth((-y+20)/116)
                high=smooth((d-347)/77)
                curl=smooth((d-388)/142)
                frontward=side*high
                dx=front*(-13*gauss(d-398,24)+19*smooth((d-411)/53)+2*curl)
                dx+=.51*(y+95)*gauss(y+83,51)*smooth((d-378)/50)
                dy=(40+16*curl)*gauss(y+53,99)+32*curl*front
                dz=4*front*curl+3*gauss(d-460,32)*gauss(y+30,48)
                rear=smooth((y+1)/105)*smooth((d-364)/145)
                xx=x+frontward*dx
                yy=y+frontward*dy+(1-side)*smooth((d-421)/109)*(67*gauss(y+51,108)+32*front)
                dd=d+frontward*dz+10*rear+5.6*(1-side)*curl*front
                xyz.append((xx,yy,dd))
        align(o,xyz)

book_names=('纸张','书页','封皮','压印','书心','银包角','铆钉','书脊','脊背覆皮','书脊银扣','银扣棱边','护角')
sleeve_names=('肩袖','宽袖 • 里衬和滚边')
def frame(long,down):
    long=unit(long)
    normal=unit(V(down).cross(long))
    down=unit(long.cross(normal))
    return M((long,normal,down)).transposed()
orig_book=frame((.779,.611,-.151),(-.17,.22,.961))
bind=frame((.793,.599,-.110),(-.134,.29,.951))
book_origin=V((77.6,-50.65,297.))
def book(p):return book_origin+bind@V(p)
def rebind():
    for o in objs:
        if o.name.split('.')[0] not in book_names:continue
        change=bind@M.Diagonal((1.,1.,1.058))@orig_book.transposed()
        align(o,[book_origin+change@(V(p)-V((82,-69,292))) for p in coords(o)])

def armring(center,lateral,dorsal,w,h,power=.955):
    return [V(center)+unit(lateral)*(-w*signedpow(cos(i*tau/20),power))+unit(dorsal)*(h*signedpow(sin(i*tau/20),power)) for i in range(20)]

def wrist(c,rows,start,j,span):
    # 大鱼际跨三到四排掌侧面，虎口在共享的边界环上回转。
    rr=[]
    for k,row in enumerate(rows):
        ix=c.ring(row)
        if k:
            old=rr[-1]
            for i in range(20):
                if start<k<=start+span and (i-j)%20<3:continue
                h=(i+1)%20
                c.faces.append((old[i],old[h],ix[h],ix[i]))
        else:c.cap(ix)
        rr.append(ix)
    outline=[(0,i) for i in range(3)]+[(i,3) for i in range(span)]+[(span,i) for i in range(3,0,-1)]+[(i,0) for i in range(span,0,-1)]
    return rr[-1],[rr[start+a][(j+b)%20] for a,b in outline]

def match(c,loop,ring):
    variants=[]
    for row in (loop,loop[::-1]):
        for k in range(len(row)):
            cand=row[k:]+row[:k]
            variants.append((sum((c.xyz[i]-p).length_squared for i,p in zip(cand,ring)),cand))
    return min(variants)[1]

def thumb_pad(c,edge,chant):
    if chant:
        path=[(-44.3,-129.8,290.9,8.55,9.06,.23,-.23),
              (-41.46,-126.85,288.35,7.89,8.42,.43,-.38),
              (-38.1,-124.63,286.72,6.84,7.03,.6,-.56),
              (-35.95,-123.16,284.79,6.17,6.14,.69,-.74),
              (-33.61,-121.76,282.34,5.84,5.82,.87,-.84),
              (-32.47,-120.93,281.04,6.12,5.92,.97,-.85),
              (-30.47,-120.42,279.61,5.52,5.35,1.24,-.7),
              (-28.46,-120.24,278.32,5.46,5.15,1.52,-.63),
              (-26.11,-120.52,277.25,5.02,4.79,1.74,-.46),
              (-24.65,-120.92,276.75,4.15,3.96,1.84,-.37),
              (-23.66,-121.28,276.44,2.93,2.69,1.9,-.31),
              (-23.12,-121.55,276.31,1.37,1.35,1.9,-.31)]
    else:
        path=[(9.86,-35.42,-1.95,9.42,7.4,.31,.09),
              (7.56,-34.67,-4.08,8.22,7.23,.62,.11),
              (5.06,-33.91,-5.87,7.01,6.48,.85,.13),
              (2.58,-33.52,-7.1,6.21,5.94,.97,.12),
              (-.42,-33.23,-8.93,5.98,5.61,.99,.14),
              (-2.13,-32.91,-9.89,6.26,5.92,.94,.18),
              (-4.27,-31.99,-11.32,5.62,5.48,.89,.34),
              (-6.46,-30.73,-13.04,5.48,5.16,.87,.37),
              (-8.08,-30.06,-14.81,5.07,4.78,.84,.38),
              (-9.48,-29.76,-15.94,4.18,4.1,.83,.36),
              (-10.27,-29.58,-16.67,2.94,2.98,.8,.34),
              (-10.65,-29.57,-17.07,1.45,1.42,.8,.34)]
    for k,(x,y,d,r,h,t,a) in enumerate(path):
        if chant:
            u=V((cos(t),-sin(t),0))
            n=V((sin(t)*sin(a),cos(t)*sin(a),-cos(a)))
        else:
            u=V((cos(t),0,-sin(t)))
            n=V((-sin(t)*sin(a),-cos(a),-cos(t)*sin(a)))
        ctr=V((x,y,d))
        if k==7: mark=(ctr,n,u,r)
        row=[]
        for j in range(len(edge)):
            angle=j*tau/len(edge)
            back=sin(angle)
            width=signedpow(cos(angle),.92)
            profile=signedpow(back,.69)*.88 if back>0 else back*1.087
            row.append(ctr+u*(r*width)+n*(h*profile))
        if k==0:edge=match(c,edge,row)
        edge=c.ring(row,edge)
    c.cap(edge)
    return mark

def finger(c,loop,root,radius,slant,roll,lengths,angles,side):
    """屈伸在每根手指自己的掌侧平面内，两个关节共用横轴，禁止人为侧掰。"""
    forward=unit((side,0,slant))
    z=unit((-side*slant,0,1))
    tilt=radians(roll)
    palm=V((0,1,0))*cos(tilt)+z*sin(tilt)
    across=z*cos(tilt)-V((0,1,0))*sin(tilt)
    def frame(angle):
        a=radians(angle)
        return forward*cos(a)+palm*sin(a),forward*sin(a)-palm*cos(a)
    base=V(root)
    l1,l2,l3=lengths
    a,b,g=angles
    b+=a
    g+=b
    u,_=frame(a)
    v,_=frame(b)
    w,n=frame(g)
    p=base+u*l1
    q=p+v*l2
    # 掌指关节之后依次是近节骨干、近侧关节、短中节、远侧关节和指垫。
    taper=1.-.058*min(1.,max(0.,5.3-radius))  # 小指的远节比食指更纤细。
    stations=[
      (base+u*2.32,a,.986,1.102,1.12),
      (base+u*(l1*.465),a,.969,.913,1.115),
      (p-u*2.34,a,.961,.963,1.005),
      (p,(a+b)*.5,1.038,1.151,.854),
      (p+v*2.62,b,.932,.902,1.019),
      (p+v*(l2*.51),b,.9,.823,1.081),
      (q-v*1.69,b,.887,.861,.952),
      (q,(b+g)*.5,.921,1.011,.82),
      (q+w*1.92,g,.834*taper,.754,.959),
      (q+w*(l3*.425),g,.811*taper,.699,1.04),
      (q+w*(l3*.612),g,.766*taper,.652,.954),
      (q+w*(l3*.817),g,.625*taper,.553,.733),
      (q+w*(l3*.941),g,.407*taper,.384,.467),
      (q+w*l3-palm*.12,g,.152,.146,.182)]
    outline=((-1.,.01),(-.782,.829),(0,1.),(.782,.829),(1.,.01),(.687,-.738),(0,-1.),(-.687,-.738))
    for center,theta,wide,back,pad in stations:
        _,normal=frame(theta)
        ring=[center+across*(radius*x*wide)+normal*(radius*y*(back if y>0 else pad)) for x,y in outline]
        loop=c.ring(ring,loop)
    c.cap(loop)
    return q+w*(.51*l3),n,across,radius*.858*taper

def palm_end(c,prev,fingers,heights,right):
    # 蹼底位于指腹一侧。掌指关节背侧有四个不同高度的面，向腕根消隐。
    def rowpoint(p,r):
        return V(p)+V((0,-r,0))
    front=[]
    inside=[]
    for i,(p,r,h) in enumerate(zip(fingers,heights,[6.5,6.99,6.67,5.68])):
        q=V(p)
        if i==0:
            q0=q-V((.30 if right else -.18,0,1))*(r*.95)
            top=q0+V((-.43 if right else .38,.22,-.6))
        else:
            q0=mix(fingers[i-1],p,.51)
        front.extend([rowpoint(q0,h*(.69 if i else .59)),rowpoint(q,h)])
        inside.extend([rowpoint(q0,-h*(.67 if i else .56)),rowpoint(q,-h*1.02)])
    q1=q+V((-.28 if right else .32,0,1))*r
    bot=q1+V((-.55 if right else .45,.27,.68))
    front.append(rowpoint(q1,h*.61))
    inside.append(rowpoint(q1,-h*.59))
    final=[top]+front+[bot]+inside[::-1]
    relief=[.2,.15,1.09,.23,1.7,.42,1.39,.23,1.12,.4,.32,.6,1.41,1.25,1.8,1.24,1.85,1.18,1.35,.56]
    row=[]
    for i,(idx,p) in enumerate(zip(prev,final)):
        v=mix(c.xyz[idx],p,.52)
        v.y+=relief[i]*(-1 if i<=10 else 1)
        if i in (0,1,19):v.z-=.55
        if i in (9,10,11):v.z+=.63
        row.append(v)
    knuckle=c.ring(row,prev)
    end=c.ring(final,knuckle)
    return c.branch(end,(1.85 if right else -1.76,.82,-.49))


def cast():
    c=Cage()
    rows=[]
    for x,y,d,w,h,tilt,angle in [
        (-91,-14,328,11,11,.02,1),(-92,-25,332,16.2,16,.085,4),
        (-91.4,-40,335,17.5,17,.14,11),(-88,-54,335,17.2,16.4,.25,21),
        (-82,-66,331,16.4,15.5,.42,30),(-74,-76,325,14.9,14.2,.53,40),
        (-65,-84,318,13.1,12.9,.62,48),(-57.5,-90,311.6,12.2,11.6,.62,53),
        (-53,-93.6,308,12.9,11.4,.605,55),
        (-49.4,-97,304.7,15.25,12.07,.576,58),
        (-45.7,-100.6,301.1,17.9,12.2,.502,63),
        (-41.5,-103.6,297.8,19.3,11.2,.381,69),
        (-38.7,-106.5,295.5,19.45,9.65,.267,76)]:
        u=unit((tilt,0,1))
        a=radians(angle)
        rows.append(armring((x,y,d),u,(-u.z*cos(a),-sin(a),u.x*cos(a)),w,h,.938))
    for row,amt in zip(rows[-4:],(2.2,4.25,5.6,6.25)):
        for j,p in enumerate(row):
            f=smooth((-cos(tau*j/20)+.04)/1.04)
            p.x-=amt*f
            p.z+=.29*amt*f
    rim,thumb=wrist(c,rows,8,15,3)
    # 先将手腕和掌根送到施法位置，再以最终掌指关节为起点构建各指。
    def reach(p):
        x,y,d=p
        forward=smooth((-y-11)/73)
        thumb_tilt=8.86*gauss(x+34,20)*gauss(y+79,17)
        tuck=14.8*gauss(x+68,37)*(1-.77*smooth((316-d)/26))
        inward=4.7*gauss(y+62,21)*smooth((-x-57)/18)
        return V((x+inward,y-(43.6-tuck)*forward-thumb_tilt,d-3.24*forward+3.57*smooth((-y-36)/64)*gauss(d-275,8)))
    c.xyz=[reach(p) for p in c.xyz]
    roots=[(-34.35,-149.1,279.5),(-31.3,-154.23,289.39),(-32.3,-153.25,299.44),(-35.74,-147.46,308.45)]
    loops=palm_end(c,rim,roots,[5.35,5.24,4.92,4.25],True)
    settings=[
      (5.29,-.312,28,(10.45,7.65,8.12),(-12,36,17)),
      (5.21,-.094,23,(11.29,8.42,8.46),(-10,48,21)),
      (4.8,.041,9,(10.54,7.82,8.12),(-5,54,24)),
      (4.31,.158,-4,(8.25,6.54,7.04),(1,49,26))]
    nails=[finger(c,lp,r,*cfg,1) for lp,r,cfg in zip(loops,roots,settings)]
    nails.append(thumb_pad(c,thumb,True))
    return c.bake('吟唱手'),nails

def hold():
    c=Cage()
    rows=[]
    # 书的局部 u 沿封面向右，w 沿封面法向向内。先绕到 u>41，再沿外盖转腕。
    for u,w,d,height,deep,angle in [
        (56.2,26,39,9,8.2,-4),(57.65,17,36.3,14.85,14.5,-3),
        (58.7,6.5,33.6,15.9,15.55,0),(58.8,-6,31.3,15.9,15.37,2),
        (58.2,-15,29.6,14.56,14.51,6),(57.1,-22.2,27.5,13.7,13.95,13),
        (55.1,-28.35,25.8,13.24,13.36,23),(51,-34.22,24.65,12.91,12.75,45),
        (45.6,-37.47,24.3,12.35,12.19,67),(39.4,-38.83,24.,12.05,11.64,83),
        (32.8,-38.88,23.83,12.35,11.58,90),(26.7,-38.54,23.53,14.04,12.18,91),
        (21.34,-38.79,22.89,16.27,13.22,88),(15.8,-39,22.19,18.58,13.48,87),
        (9.57,-38.51,21.58,20.12,12.67,86),(3.9,-37.55,21.28,20.69,11.23,86),
        (-1.64,-36.68,21.2,20.11,9.81,87)]:
        a=radians(angle)
        rows.append(armring((u,w,d),(-.04,0,1),(cos(a),-sin(a),0),height,deep,.912))
    for row,amt in zip(rows[-3:],(1.7,2.76,3.3)):
        for j,p in enumerate(row):
            p.x+=amt*smooth((-cos(j*tau/20)+.02)/1.02)
    rim,thumb=wrist(c,rows,12,18,4)
    roots=[(-10.77,-35.17,6.04),(-13.19,-36.54,16.99),(-10.83,-35.78,27.62),(-7.27,-34.26,38.06)]
    loops=palm_end(c,rim,roots,[5.45,5.32,4.93,4.34],False)
    settings=[
        (5.4,-.305,-5,(11.94,7.96,8.39),(-2.2,40.8,19.6)),
        (5.25,-.253,1,(12.49,8.56,8.73),(-.27,41.9,17.8)),
        (4.93,-.212,1,(10.6,8.24,8.53),(-.84,39.8,20.8)),
        (4.39,-.168,-5,(8.6,6.51,7.16),(-5.27,33.5,19.3))]
    nails=[finger(c,lp,r,*cfg,-1) for lp,r,cfg in zip(loops,roots,settings)]
    nails.append(thumb_pad(c,thumb,False))
    c.xyz=[book(p) for p in c.xyz]
    ob=c.bake('执书手')
    # 刻纹的台阶位于书脊和封皮之间，用连续曲面轻压接触区的指垫。
    xyz=coords(ob)
    u,w,z=((xyz-np.asarray(book_origin))@np.array(bind)).T
    edge=np.clip((u+28.83)/3.1,0.,1.)
    gap=w+23.26+2.74*edge*edge*(3.-2.*edge)-.23
    press=.497*(gap+np.sqrt(gap*gap+.055))
    fade=np.clip((38-u)/12,0.,1.)
    align(ob,xyz-(press*fade*fade*(3.-2.*fade))[:,None]*np.array(bind)[:,1])
    return ob,[(book(p),bind@n,bind@u,r) for p,n,u,r in nails]

def sleeves():
    for side in (-1,1):
        suffix='' if side<0 else '.001'
        shoulder=objs['肩袖'+suffix]
        pts=coords(shoulder)
        for p in pts:
            x,y,d=p
            k=smooth((d-254)/85)
            if side==1:
                p[0]+=k*(15+2.2*gauss(y+5,12))
                p[1]+=4.9*k
                p[2]+=4*k
                loc=bind.transposed()@(V(p)-book_origin)
                gap=31.35-loc.y
                compress=.466*(gap+sqrt(gap*gap+18.))*smooth((loc.x-53)/-10)
                p[:]=book((loc.x+10.5*gauss(d-306,29)*smooth((x-61)/34),loc.y+compress,loc.z))
            else:
                p[0]+=2.4*k
                p[1]+=4.7*k
            p[1]+=2.75*gauss(d-302,6.4)*gauss(y+36,15)
        align(shoulder,pts)
        cuff=objs['宽袖 • 里衬和滚边'+suffix]
        if side<0:
            pts=coords(cuff)
            for p in pts:
                x,y,d=p
                t=smooth((-y+2)/89)
                p[0]+=6.35-6.7*t+(1.-t)*3.4*gauss(d-336,26)
                p[1]+=2.8-14.2*t
                p[2]+=4.6*t+.77+3.25*t*gauss(x+61,15)
            align(cuff,pts)
            continue
        # 截面垂直于手腕。内外层使用同一连续弯曲函数，袖口的返折保留厚度。
        profile=[(91,18.5,327,11.,11.5),(88.5,16.7,329,22,23),
            (83.75,14.25,331,33.1,31.25),(76.5,10.31,334,40.2,36.6),
            (68.6,2.7,336.2,43.2,40.5),(61.95,-6.4,338.5,43.1,44.1),
            (55.68,-14.12,340.5,42.68,46.47),(50.4,-21.2,342,41.47,48.05),
            (47.4,-24.1,343.4,41.51,49.25),(46.15,-25.1,343.9,42.25,49.97),
            (43,-27.76,344.75,42.74,50.35),(38.5,-30.28,345.47,42.7,50.67),
            (36.41,-31.36,345.75,42.55,50.5),(35.02,-31.68,345.85,41.01,49.2),
            (34.72,-31.68,345.85,37.78,45.85),(36.15,-31.33,345.7,36.32,44.55),
            (42.32,-27.67,344.4,34.9,42),(49.65,-21.5,342,32.86,39.32),
            (57.8,-13.89,339.6,29.07,34.72),(66.1,-5.01,335.65,24.94,27.79),
            (72.4,2.1,333,13.61,15.67)]
        rows=[]
        forward=unit((bind[0][0],bind[1][0],0))
        transverse=V((-forward.y,forward.x,0))
        for along,across,d,width,h in profile:
            for j in range(32):
                t=tau*j/32
                fold=1+.021*cos(3*t+.55)+.012*cos(6*t-1.75)
                p=book_origin+forward*along+transverse*(across-width*fold*cos(t))
                p.z=d+h*fold*sin(t)+.054*(across-width*fold*cos(t))+.047*(along-58)
                loc=bind.transposed()@(p-book_origin)
                # 书口、右下两片银包角外侧留下滚边弯曲所需的距离。
                wall=52.65-loc.x
                shift=(wall+sqrt(wall*wall+12))*.394*smooth((loc.y+53)/29)
                shift-=11*smooth((61-loc.x)/25)*smooth((-loc.y-32)/38)
                p+=bind@V((shift,0,0))
                p.y+=5.5*smooth((p.y+7)/37)
                p.x-=1.65*smooth((-p.y-20)/55)
                p.x-=(9+15*smooth((p.y+73)/46))*smooth((p.z-357)/38)
                p.y-=4.25*smooth((p.z-353)/41)
                p.x+=2.5*gauss(p.z-310,15)*smooth((p.y+58)/52)
                rows.append(p)
        align(cuff,rows)

def nail_patch(body,name,mark,toe):
    center,n,across,r=mark
    n=unit(n)
    tangent=unit(n.cross(across))
    # 甲床贴末节的纵轴，外缘朝指尖。分清脚趾的镜像与两手的对向。
    tip=V((0,0,1)) if toe else (V((1,0,0)) if body.name=='吟唱手' else -bind.col[0])
    if tangent.dot(tip)<0:tangent=-tangent
    across=unit(tangent.cross(n))
    width=r*(.474 if toe else .544)
    length=r*(.52 if toe else .697)
    step=min(1.,r/4.1)
    m=Cage()
    b=None
    ray=V((-n.x,-n.y,n.z))
    # 从末节已绘制的顶点色取样，阴影沿甲沟自然过渡。
    skin=body.data
    painted=skin.color_attributes['Pigment'].data
    def pigment(loc,face):
        rgb=V()
        total=0.
        for k in skin.polygons[face].loop_indices:
            v=skin.vertices[skin.loops[k].vertex_index]
            a=1./((loc-v.co).length_squared+2.e-8)
            rgb+=V(painted[k].color[:3])*a
            total+=a
        return rgb/total
    nseg=18
    col=[]
    for rad,relief,dye in [(.2,-.32,.13),(.96,-.25,.20),(1.,-.048,.3),
                           (.986,.027,.21),(.88,.069,.49),(.715,.09,.78),(.44,.111,.91),(.175,.116,.94)]:
        row=[]
        for j in range(nseg):
            a=j*tau/nseg
            x=rad*signedpow(cos(a),.653)
            y=rad*signedpow(sin(a),.654 if sin(a)<0 else .52)
            pole=center+n*(r*1.76)+across*(width*x*(1-.044*y-.102*y*y))+tangent*length*y
            hit,loc,_,ix=body.ray_cast(world(pole),ray,distance=2.81*r/S)
            assert hit,(name,pole)
            row.append(draft(loc)+n*relief*step)
            c=pigment(loc,ix)
            c+=V((.038,.132,.119))*(dye*(.82 if toe else 1.)*(.918+.176*y))
            c+=V((.008,.065,.047))*gauss(y-.38,.28)*gauss(x-.32,.375)
            col.append(c)
        b=m.ring(row,b)
        if len(row)==len(m.xyz):m.cap(b)
    m.cap(b)
    ob=m.bake(name,0,body.data.materials[0])
    ob.hide_render=False
    ob.hide_set(False)
    colorize(ob.data,np.array(col))
    return ob

def nailwork(arms,feet):
    nails=[]
    for j,(ob,marks) in enumerate(arms):
        for i,m in enumerate(marks):
            k=i+4*j if i<4 else 8+j
            name='指甲'+('.%03d'%k if k else '')
            nails.append(nail_patch(ob,name,m,False))
    for j,(ob,marks) in enumerate(feet):
        for i,m in enumerate(marks):
            k=i+5*j
            name='趾甲'+('.%03d'%k if k else '')
            nails.append(nail_patch(ob,name,m,True))
    return nails

def polish_sleeves():
    for sfx in ('','.001'):
        ob=objs['宽袖 • 里衬和滚边'+sfx]
        old=ob.data
        name=old.name
        m=ob.modifiers.new('织边圆角','SUBSURF')
        m.levels=1
        graph=bpy.context.evaluated_depsgraph_get()
        sm=bpy.data.meshes.new_from_object(ob.evaluated_get(graph))
        ob.modifiers.remove(m)
        ob.data=sm
        if not old.users:bpy.data.meshes.remove(old)
        sm.name=name
        sm.update()

def finish_paint(occlusion):
    all_visible=[o for o in objs if o.type=='MESH' and o.parent.name=='Hover']
    skin=['吟唱手','执书手','垂足','抬膝']
    # 先做多向遮蔽，随后把肤色采样到甲缘，避免旧甲面在新甲床上留下阴影。
    bake=occlusion([o for o in all_visible if not o.name.startswith(('指甲','趾甲'))])
    for name in skin:
        o=objs[name]
        me=o.data
        oc=bake(me)
        x,y,d=coords(o).T
        nx,ny,nz=array(me,'normal').T
        face=np.maximum(0,-.87*ny+.32*nz-.31*nx)
        def g(t,r):return np.exp(-(t/r)**2)
        if name in ('抬膝','垂足'):
            # 膝弧、胫骨面和足背保留少量暖色反射。
            oc=oc*(1-.54*g(d-464,76))
            knee=g(d-471,13)*g(x+14,15)*g(y+43,22)+g(d-416,13)*g(x-50,19)*g(y+130,25)
            shank=g(d-522,34)*g(x+20,10)+g(d-455,22)*g(x-40,11)*g(y+91,28)
            sole=g(d-634,22)+g(d-539,16)*g(x-31,24)
            stroke=np.minimum(1.,face)*(.095*knee+.063*shank+.045*sole)
            accent=.48*sole+.52*g(d-482,10)*g(x+10,26)+.45*g(d-432,11)*g(x-54,26)
        else:
            local=(coords(o)-np.asarray(book_origin))@np.array(bind)
            u,w,z=local.T
            if name=='吟唱手':
                joints=(g(x+23.1,4.9)+.52*g(x+15,3.16))*g(d-293,25)*g(y+153,17)
                pad=g(x+45,13)*g(d-296,21)
                oc=oc*(1-.32*g(x+80,26))
            else:
                joints=(g(u+22.6,5.1)+.49*g(u+29.5,3.24))*g(z-14,27)*g(w+37,13)
                pad=g(u-6,15)*g(z-16,22)*g(w+48,15)
                oc=oc*(1-.48*g(u-39,17))
            stroke=(.077*pad+.052*joints)*face
            accent=.63*joints
        base=heat(me,oc)
        base[:,1]*=1.-.057*accent
        base[:,2]*=1.-.038*accent
        base+=stroke[:,None]*[.61,.54,.38]
        if name in ('吟唱手','执书手'):
            # 转折处明暗随指背的实际朝向变化，屈向掌心的侧面保留一点暖色。
            if name=='吟唱手':
                along=nx
                dorsal=-ny
                amount=g(x+20,17)*g(y+151,20)*g(d-295,31)
            else:
                bx,by,bz=bind.col[0]
                fx,fy,fz=bind.col[1]
                along=-nx*bx-ny*by+nz*bz
                dorsal=-nx*fx-ny*fy+nz*fz
                amount=g(u+23,16)*g(w+36,16)*g(z-16,32)
            form=.076*np.maximum(0.,dorsal)**3+.067*nz-.116*np.maximum(0.,along)-.027
            base*=1.+(amount*form)[:,None]*[.82,1.24,1.13]
        colorize(me,base)
    for key in all_visible:
        name=key.name.split('.')[0]
        if name not in sleeve_names:continue
        me=key.data
        col=rgba(me)
        ix=np.empty(len(me.loops),np.int32)
        me.loops.foreach_get('vertex_index',ix)
        x,y,d=coords(key).T
        nx,ny,nz=array(me,'normal').T
        oc=bake(me)
        t=d+.36*y+.22*(np.abs(x)-106)
        creases=.125*np.exp(-((t-310)/8.6)**2)-.086*np.exp(-((t-318)/5.1)**2)
        # 只叠加新姿势的褶皱和近接阴影，保留原有滚边、刺绣渐变及材质槽。
        tone=1.07+.078*(nz*.71-ny*.42-nx*.24)+creases-.245*oc
        col[:,:3]*=tone[ix,None]
        colorize(me,col)

def refine(occlusion):
    """输入为原版分件与 hero_finish.occlusion。调用后可另存，不做文件写入或合件。"""
    assert 'Hover' in objs and 'Plinth' in objs
    assert len(objs['宽袖 • 里衬和滚边'].data.vertices)==672, '请载入修形前的初版分件'
    assert objs['执书手'].data.color_attributes.get('Pigment') is not None
    drape()
    rebind()
    sleeves()
    polish_sleeves()
    feet=legs()
    arms=[cast(),hold()]
    bpy.context.view_layer.update()
    finish_paint(occlusion)
    nailwork(arms,feet)
    bpy.context.view_layer.update()


if __name__ == '__main__':
    import sys
    from pathlib import Path

    here = Path(__file__).resolve().parent
    sys.path.insert(0, str(here.parent))
    from hero_finish import occlusion

    refine(occlusion)
    if bpy.app.background:
        bpy.ops.wm.save_as_mainfile(filepath=str(here / 'lyste-study.blend'), compress=True)
