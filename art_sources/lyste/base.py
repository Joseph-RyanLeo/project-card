"""莉丝忒的初始造型。单独生成基底，供重新雕刻，不覆盖正式的分件源文件。
建模坐标单位为参考图的像素，X 向右，Y 向后，第三坐标向下。
"""
from pathlib import Path
from math import *
from mathutils import Vector as V, Matrix
from functools import lru_cache
import bpy, bmesh, sys
assert bpy.app.background
out = Path(__file__).resolve().parent
sys.path.insert(0,str(out.parent))
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
sc.render.image_settings.file_format='PNG'
S=412
def make_mat(label, metal=0, rough=.52):
    m=bpy.data.materials.new(label)
    m.use_nodes=True
    nd=m.node_tree.nodes
    bs=next(n for n in nd if n.type=='BSDF_PRINCIPLED')
    bs.inputs['Metallic'].default_value=metal
    bs.inputs['Roughness'].default_value=rough
    c=nd.new("ShaderNodeVertexColor")
    c.layer_name="Tint"
    c.location=(-500,200)
    m.node_tree.links.new(c.outputs[0],bs.inputs[0])
    return m
satin=make_mat('Lyste • Enamel',0,.5)
metal=make_mat('Lyste • Moon silver',.38,.32)
gem=make_mat('Lyste • Amethyst',.03,.26)
@lru_cache(None)
def srgb(s):
    return V([((int(s[i:i+2],16)/255+.055)/1.055)**2.4 for i in (0,2,4)])
def rgb(x): return srgb(x) if isinstance(x,str) else x
def blend(a,b,w): return rgb(a).lerp(rgb(b), min(1,max(0,w)))
def fade(seq,t):
    i=min(len(seq)-2,int(max(0,t)*(len(seq)-1)))
    return blend(seq[i],seq[i+1],t*(len(seq)-1)-i)
def interp(data,t):
    m=len(data)-1
    u=min(m,max(0,t*m))
    k=min(m-1,int(u))
    f=u-k
    a,b,c,d=(data[min(m,max(0,i))] for i in range(k-1,k+3))
    return tuple(y+f*.5*((z-x)+f*((2*x-5*y+4*z-w)+f*(3*(y-z)+w-x))) for x,y,z,w in zip(a,b,c,d))
def seq(n):return [i/n for i in range(n+1)]
def gauss(x,w):return exp(-(x/w)**2)
def sq(x,n=.7):return copysign(abs(x)**n,x)
def ident(v):return v
xf=ident
hero=[]
def mesh(name,verts,faces,colors,mat=satin):
    me=bpy.data.meshes.new(name)
    vv=[(x/S,y/S,(806.32-d)/S) for x,y,d in [xf(V(p)) for p in verts]]
    me.from_pydata(vv,[],faces)
    b=bmesh.new()
    b.from_mesh(me)
    bmesh.ops.recalc_face_normals(b,faces=list(b.faces))
    b.to_mesh(me)
    b.free()
    me.materials.append(mat)
    me.polygons.foreach_set('use_smooth',[True]*len(me.polygons))
    col=me.color_attributes.new(name='Tint',type='BYTE_COLOR',domain='POINT')
    if isinstance(colors,str):colors=[colors]*len(vv)
    col.data.foreach_set('color',[v for c in colors for v in (*rgb(c),1)])
    me.color_attributes.active_color=col
    me.update()
    ob=bpy.data.objects.new(name,me)
    sc.collection.objects.link(ob)
    hero.append(ob)
    return ob
def rings(name,rows,colors,mat=satin,loop=False,strip=False):
    n=len(rows[0]); count=len(rows)
    faces=[]
    for j in range(count-int(not loop)):
        for i in range(n):
            h=(i+1)%n
            a=j*n;b=((j+1)%count)*n
            faces.append((a+i,a+h,b+h,b+i))
    if strip:
        for off in (0,(count-1)*n):
            faces.extend((off+i,off+i+1,off+n-2-i,off+n-1-i) for i in range(n//2-1))
    elif not loop:
        faces.extend([tuple(reversed(range(n))),tuple(range((count-1)*n,count*n))])
    if not isinstance(colors,str): colors=[c for row in colors for c in row]
    return mesh(name,[p for row in rows for p in row],faces,colors,mat)
def loft(name,points,color,n=20,sub=3,mat=satin,axis=None,shape=None,expo=1):
    # 工作截面以轴向提示向量为宽度方向。无提示时，截面与地面平行。
    rows=[];colors=[]
    for t in seq((len(points)-1)*sub):
        p=interp(points,t)
        v=V(p[:3])
        if axis is None:
            u=V((1,0,0));w=V((0,1,0))
        else:
            a=V(interp(points,t+.0001)[:3])-V(interp(points,t-.0001)[:3])
            ax=V(axis(t) if callable(axis) else axis)
            w=a.cross(ax).normalized()
            u=w.cross(a).normalized()
        row=[]; palette=[]
        for i in range(n):
            h=i*tau/n
            r=max(.035,p[3])*sq(cos(h),expo)
            b=max(.035,p[-1])*sq(sin(h),expo)
            if shape:r,b=shape(t,h,r,b)
            xyz=v+u*r+w*b
            row.append(xyz)
            palette.append(color(t,h,xyz) if callable(color) else color)
        rows.append(row);colors.append(palette)
    return rings(name,rows,colors,mat)
def stroke(name,pts,c,ax=(0,1,0),n=10,sub=3,mat=satin):
    return loft(name,pts,c,n,sub,mat,ax)
def oval(name,center,size,c,mat=satin,rot=None,n=20,k=12):
    rows=[];cols=[]
    for s in seq(k):
        a=(s-.5)*(pi-.09)
        row=[];pal=[]
        for i in range(n):
            h=tau*i/n
            v=V((size[0]*cos(a)*cos(h),size[1]*cos(a)*sin(h),size[2]*sin(a)))
            row.append(V(center)+(rot@v if rot is not None else v))
            pal.append(c(s,h,v) if callable(c) else c)
        rows.append(row);cols.append(pal)
    return rings(name,rows,cols,mat)
def box(name,p,size,c,b,mat=satin,rot=None):
    v=[V((x*size[0]/2,y*size[1]/2,z*size[2]/2)) for z in (-1,1) for y in (-1,1) for x in (-1,1)]
    ob=mesh(name,[V(p)+(rot@w if rot is not None else w) for w in v],[(0,1,3,2),(4,5,7,6),(0,4,5,1),(2,6,7,3),(0,2,6,4),(1,3,7,5)],c,mat)
    mod=ob.modifiers.new('磨圆','BEVEL')
    mod.width=min(b,.44*min(size))/S;mod.segments=3
    ob.modifiers.new('平面','WEIGHTED_NORMAL')
    return ob
def patch(name,f,c,n=24,k=8,mat=satin,inside=(0,2,0)):
    # 闭合贴合曲面的浮雕。边缘嵌入母体以防止低角度脱开。
    rows=[];colors=[]
    for t in seq(n):
        row=[];palette=[]
        for u in seq(k):
            p=V(f(t,u));row.append(p)
            palette.append(c(t,u,p) if callable(c) else c)
        rows.append(row+[p+V(inside) for p in reversed(row)])
        colors.append(palette+list(reversed(palette)))
    return rings(name,rows,colors,mat,strip=True)
skin='FFAC87'; rose='F57868'; lilac='BEAAD5'; aub='45203D'
ivory='FFF0E8'; white='FCDBDA'; pearl='D3BDE4'; steel='A49BCE'
scarlet='C32331';red='991D2C';plum='751831'
from hero_finish import sculpt

def shape_group(start,name,pitch,iterations,fraction):
    ob=sculpt(hero[start:], name, pitch/S, iterations, fraction)
    hero[start:]=[ob]
    if name=='吟唱手':
        for v in ob.data.vertices:
            # 向外探出的手，侧面留出与书口之间的空隙。
            v.co.y-=.068*(.5+.5*tanh((-v.co.y-.186)/.09))
    if name=='抬膝':
        for v in ob.data.vertices:
            d=806.32-v.co.z*S
            v.co.y-=.056*gauss(d-428,37)+.029*gauss(d-490,61)
    return ob

# 垂脚与提踵的内踝、足弓朝相反方向。用截面限定跟骨与前掌，五趾按各自跖趾关节起弯。
def foot(offset,side,scale):
    global xf
    xf=lambda p:V(offset)+Matrix.Rotation(.29*side,3,'Z')@Matrix.Rotation(-.26 if side<0 else 0,3,"X")@p*scale
    sole=[(0,0,-18,9,10),(0,0,-9,13.1,13.9),(-.9,1,-2,14,14.5),
          (-1,2,6,15,16.6),(-1.9,3,12,15.3,18),(-2,3,18,14.8,18.4),
          (-2,-1,24,14.2,16.4),(-1.3,-7,30,14.2,13.4),(-1,-14.6,37,16.1,12.7),
          (0,-20.2,42,18.8,13.5),(.4,-25.2,47,19.4,12.5),
          (1.4,-27.6,50,18.2,10.6),(2.3,-28.3,53.6,15.7,8.9),
          (4.3,-29.1,55.6,11,6.9),(6.6,-30.5,56.7,6,3.2)]
    def arch(t,a,r,b):
        inside=max(0,side*cos(a))
        return r*(1-.14*inside*gauss(t-.52,.14)),b+1.2*gauss(t-.70,.15)*cos(a*2)
    loft('足弓',[ (x*side,y,d,w,b) for x,y,d,w,b in sole],
         lambda t,a,p:blend(skin,'EC6D5B',.44*gauss(p.z-53,8)+.18*gauss(p.z-16,9)*max(0,sin(a))),28,3,shape=arch)
    # 趾根相连，末节分开。甲床朝向随大小趾的内外翻改变，涂在趾面。
    for x,rad,tip,front,roll in [(13.3,5.53,65.9,-37.5,.15),(3.57,4.35,67.1,-39,.08),(-4.97,3.92,65.3,-38,-.1),(-12.14,3.27,62.3,-36,-.32),(-17.61,2.83,58.8,-33.5,-.48)]:
        i=max(0,(14-x)/8)
        pts=[]
        for t,along,depth,width in [(0,0,0,1.05),(.24,.26,.26,1.23),(.42,.43,.46,1.2),(.54,.55,.58,1.01),(.68,.68,.75,.96),(.81,.82,.88,.94),(.92,.94,.958,.72),(.975,.99,.99,.445),(1,1,1,.13)]:
            d=42-i*.7+along*(tip-42+i*.7)
            pts.append((side*(x*(.72+.28*depth)+.38*roll*depth),-24+depth*(front+24)-1.8*sin(pi*t),d,rad*width,rad*width*(1.38-.39*t)))
        def toe_paint(t,a,p):
            co=fade(['FFAB87','FFAB86','F99073','FFA987','F48B72'],t)
            u=(cos(a)-roll*side)/.59
            v=(p.z-tip+rad*.93)/(.572*rad)
            amount=min(1,max(0,(1-u**4-v**4)*4.2)) if sin(a)<0 else 0
            return blend(co,'FFD4B3',amount*.68)
        loft('趾节',pts,toe_paint,20,3,expo=.92)
    xf=ident

def flesh(t,h,p):
    return blend(skin,'EC705A',.41*gauss(p.z-484,13)+.31*gauss(p.z-432,16)+.24*gauss(p.z-591,13))
start=len(hero)
loft('垂腿',[
 (-25,0,374,26,25),(-26,2,398,32,32),(-23,-3,426,31,31),(-17,-11,457,24,25),
 (-13,-18,478,23,23),(-13,-17,486,22,22),(-14,-13,495,20,20),(-15,-6,503,21,20),
 (-16,-2,517,22,23),(-16,0,527,21.5,23),(-14,2,548,17,17),(-13,1,570,13,13.6),
 (-13,1,583,13.8,15),(-13,1,593,10,11)],flesh,26,3)
foot((-13,1,581),1,1)
shape_group(start,'垂足',.49,13,.11)

start=len(hero)
# 大腿朝镜头，膝盖向画面右侧外展。膝窝与小腿后缘连成弧线。
loft('屈膝',[(25,-4,384,26,26),(32,-29,392,31.5,34.5),(40,-55,399,29,29),
        (49,-74,406,27,27),(52,-93,411,25,25),(55,-106,418,25,26),
        (54,-107,428,24,24),(53,-102,437,23,23),(50,-99,445,21.5,22.6),
        (46,-89,455,20.5,22.7),(41,-75,468,19.5,20),(39,-63,485,15.6,16),
        (37,-56,497,11.4,12.0),(37,-54,502,8.6,9.2)],flesh,30,4,axis=(1,0,0))
foot((37,-55,491),-1,.804)
shape_group(start,'抬膝',.447,14,.12)

def toroid(name,center,profile,c,mat):
    rows=[];colors=[]
    for i,(r,d) in enumerate(profile):
        rows.append([V(center)+V((r*cos(a*pi/20),r*sin(a*pi/20),d)) for a in range(40)])
        colors.append([c[i]]*40)
    rings(name,rows,colors,mat,True)
toroid('银踝环',(-13,1,572),[(16,-6),(19,-8),(25,-8),(27,-6),(27,3),(25,6),(22,7),(17,7),(15,5),(15,-5)],['B8A6CE',pearl,white,pearl,steel,'786691',steel,steel,steel,steel],metal)
# 高领内衫和内裙
loft('法袍上衣',[(0,0,238,24,27),(0,0,248,48,38),(0,0,261,65,42),(0,0,291,67,49),(0,0,318,60,47),(0,1,346,59,48),(0,1,372,62,45),(0,-4,394,64,51),(0,-8,411,52,47)],lambda t,h,p:fade(['AC1238',scarlet,'AC1E35','721331'],t),32,3)
def fabric(name,surface,rows,n,shade,mat=satin,wrap=False):
    r=[];cols=[]
    for t,d,c in rows:
        row=[];pal=[]
        for j in range(n+int(not wrap)):
            u=j/n
            p=surface(t,u,d)
            row.append(p)
            pal.append(shade(t,u,p,c))
        r.append(row);cols.append(pal)
    if wrap:return rings(name,r,cols,mat,True)
    nv=len(r[0]);nh=len(r)
    faces=[(j*nv+i,j*nv+i+1,((j+1)%nh)*nv+i+1,((j+1)%nh)*nv+i) for j in range(nh) for i in range(nv-1)]
    faces.extend([tuple(a*nv+b for a in range(nh)) for b in (0,nv-1)])
    return mesh(name,[p for row in r for p in row],faces,[v for row in cols for v in row],mat)
def underskirt(t,u,d):
    a=tau*u
    m=gauss(a-.69,.69)+gauss(a-tau-.69,.69)
    w=(58+25*t+19*t**.55*m+d)*(1+.029*cos(8*a+t))
    b=48+28*t+65*t**.75*m+d
    return (w*sin(a),-b*cos(a)-3-6*t,345+(103-62*m)*t)
fabric('翻起的内裙',underskirt,[(0,0,red),(.32,0,scarlet),(.6,0,scarlet),(.82,0,red),(.825,1,'AC83AC'),(.835,1,pearl),(.95,1,pearl),(1,.3,white),(1,-4,steel),(.98,-8,steel),(.7,-8,plum),(.3,-8,plum),(0,-8,plum)],64,lambda t,u,p,c:c,wrap=True)
# 外裙为一片有厚度的钟形曲面，边饰与星纹沿同一组裁片坐标缝合
def skirt(t,u,d):
    side=1 if u<=.5 else -1
    open_a=.034+.46*t**.84+(1-u)**2*(.74*(1-exp(-8*t))*gauss(t-.27,.269))
    a=pi-((1-2*u)*(pi-open_a))
    if t>1:a=pi-(1-2*u)*(pi-.494)
    fold=1+(.012+.025*t)*cos(8*a+1.1*t)+.019*t*sin(6*a-2.1*t)
    x=(57+96*t**1.25+17*gauss(t-.32,.18)*gauss(a-.89,.6))*fold+d
    y=(56+76*t**1.22+39*gauss(t-.4,.26)*gauss(a-1,.64))*fold+d
    z=337+t*(184-50*sin(a)**2+24*max(cos(a),0)**3+4*cos(6*a+.9)-4*sin(3*a))
    # 后摆在两脚上方收短，背面仍能看到屈膝足尖。
    z-=19*t**2*max(-cos(a),0)**2
    # 前襟在屈膝处外翻，露出内裙的同时保持包边连贯
    edge=gauss(min(u,1-u),.079)
    forward=gauss(t-.375,.225)*(12 if u<.5 else 21)
    return (x*sin(a)+edge*(32*gauss(t-.54,.24) if u<.5 else -3*gauss(t-.29,.2)),14*t*t-y*cos(a)-forward*edge,z)
def trim(t,u,p,c):
    if c==plum:return c
    a=min(u,1-u)
    if a<.018:return white
    if a<.022:return pearl
    return c
skirt_rows=[(t*.864,0,blend('BA1434','DC1B31',t)) for t in seq(18)]
skirt_rows.extend([(.869,.4,'CF2843'),(.873,1,pearl),(.886,1.4,white),(.956,1.5,white),(.994,1.2,white),(1,0,white),(1,-4,pearl),(.993,-8,pearl),(.975,-10,'AC7C94'),(.902,-10,plum)])
skirt_rows.extend([(.87*(1-t),-10,plum) for t in seq(11)])
fabric('红袍 • 迎风下摆',skirt,skirt_rows,120,trim)
def jewel_star(name,surface,c,inside):
    rows=[];cols=[]
    for radius,d in [(.5,-3),(1,-3),(1,.9),(.965,1.3),(.54,1.3),(.5,.85)]:
        row=[]
        for i in range(32):
            x=i%8/8
            a=1-x;b=x
            h=pi/2*(i//8)
            v=complex(a*(a+.48*b),b*(b+.48*a))*complex(cos(h),sin(h))
            row.append(surface(v.real*radius,v.imag*radius,d))
        rows.append(row);cols.append([c]*32)
    rings(name,rows,cols,satin,True)
    rows=[]
    for rad,d in [(.17,-3.7),(.2,.85),(.15,1.4)]:
        rows.append([surface(rad*cos(i*pi/2),rad*sin(i*pi/2),d) for i in range(4)])
    rings(name+' • 芯',rows,c)
for a in [.068,.366,.5,.634,.933]:
    def star_panel(u,v,d):
        t=.663+.166*v
        bend=-.074*gauss(t-.54,.232) if a<.1 else 0
        return skirt(t,a+.028*u+bend*.39,d+1.05)
    jewel_star('四芒星 • 裙摆',star_panel,white,None)
for s in (-1,1):
    patch('新月纹',lambda t,u:skirt(.76-.105*sin(pi*t)+u*(.002+.046*sin(pi*t)**.75),.5+s*(.0388+.077*t),2.25),white,20,3,inside=(0,-4,0))
# 襟片和星纹
def tab(t,u,d):
    return (12+10*t+(u-.5)*(31+34*t),-55-83*t**1.08+12*(2*u-1)**2-d-12*u*t,327+65*t+t**2*(8-18*abs(2*u-1)))
fabric('菱形衣襟',tab,[(0,0,red),(.24,0,red),(.5,0,red),(.74,0,red),(.82,0,red),(.83,1,pearl),(.97,1,pearl),(1,0,white),(1,-6,steel),(.88,-7,steel),(.55,-7,red),(.24,-7,red),(0,-7,red)],16,lambda t,u,p,c:c)
jewel_star('衣襟 • 星',lambda x,y,d:tab(.68+.176*y,.54+.29*x,d+1.5),white,None)
for s in (-1,1):
    stroke('交领',[(s*19,7,238,4,6),(s*29,-6,239,6,7),(s*32,-27,245,5,7),(s*22+6,-36,254,5,7),(10,-45,265,4,7)],pearl,n=12)
# 胸前滚边沿上衣向下，收口埋入外裙同色边带。
stroke('衣襟 • 滚边',[(13,-43,265,4.6,6),(10,-47,284,5.5,6),(7,-47,306,5.5,6),
         (2,-54,324,5.5,6),(-3,-61,337,5.3,6),(-7,-66,347,5,6),
         (-10,-69,355,4.5,6),(-12,-69,363,3.8,5),(-15,-67,369,1.2,2)],lambda t,a,p:blend(pearl,white,t*t),n=12)

# 兜帽。缝沿呈下垂的尖角，内里与外层围绕肩部相接。
def hood(t,u,d):
    a=tau*u
    back=max(0,-cos(a))
    l=abs(sin(a))
    deep=back*(1-.68*l)
    r=sin(pi*t)
    width=54+19*r+20*t-2*t*t
    z=235+42*t+deep*(10+59*t)-10*l+19*max(cos(a),0)*(1-t)
    y=4+4*t-cos(a)*(48+17*r+d+5*t+5*deep*sin(t*pi*3)+12*t**3)
    return (sin(a)*(width+d),y,z)
fabric('兜帽',hood,[(0,0,scarlet),(.13,0,scarlet),(.23,0,scarlet),(.35,0,red),(.44,0,red),(.52,0,scarlet),(.61,0,scarlet),(.7,0,red),(.72,0,red),(.73,1,pearl),(.82,2,white),(.96,3,white),(1,1,pearl),(1,-5,steel),(.98,-9,plum),(.76,-22,plum),(.5,-25,plum),(.23,-14,plum),(.09,-7,plum),(0,-4,red)],64,lambda t,u,p,c:red if u<.2 or u>.8 else c,wrap=True)
for s in (-1,1):
    stroke('兜帽肩褶',[(s*66,12,267,7,9),(s*79,-1,263,11,12),(s*85,-16,261,10,11),(s*74,-35,251,14,12),(s*51,-48,246,13,11),(s*27,-47,255,11,9),(9,-48,268,7,6)],lambda t,h,p:blend(red,'F74045',.55*(1-sin(h))),ax=lambda t:(-.73*s*(1-t),-1*t-.09,-.24),n=16)
rot=Matrix.Rotation(-pi/4,3,'Y')
for a,y,b,c in [(31,-57,8,'766487'),(28,-60,7,steel),(23,-63,6,pearl),(15,-65,4,'8978A8'),(9,-68,4,white)]:
    box('月银胸针',(13,y,265),(a,b,a),c,2,metal,rot)
# 宽袖：肘部至袖口过渡到向外敞开的钟口
for s in (-1,1):
    loft('肩袖',[(s*58,0,251,11,18),(s*63,-2,259,21,24),(s*68,-2,273,26,32),(s*77,-4,290,29,33),(s*87,-8,307,32,34),(s*92,-11,325,33,33),(s*92,-13,339,30,31),(s*91,-14,350,23,25),(s*89,-15,357,11,18)],lambda t,h,p:fade(['A71C33','DC203D','B5142A','AA1832'],t),24,3)
    rows=[];cols=[]
    for x,y,z,angle,w,h,co in [(93,11,321,6,10,11,red),(93,8,326,3,22,23,red),(95,-1,331,4,29,31,red),(96,-14,333,7,35,37,scarlet),(97,-28,333,14,39,40,scarlet),(96,-42,334,24,39,44,red),(94,-50,335,32,41,46,red),(92,-56,336,36,42,48,scarlet),(90,-61,337,42,42,49,scarlet),(89,-63,337,43,43,50,pearl),(86,-67,338,45,43,50,white),(81,-72,339,47,44,51,white),(79,-74,339,48,43,51,pearl),(78,-75,339,48,41,49,'EC99A0'),(78,-75,339,48,38,45,red),(79,-73,339,48,37,44,'A22336'),(85,-66,339,44,35,42,plum),(92,-54,336,36,33,40,'561125'),(93,-34,336,26,31,34,'651428'),(94,-15,332,14,25,27,plum),(93,-9,330,9,10,12,plum)]:
        row=[];pal=[]
        k=radians(angle+(0 if s>0 else 5))
        for j in range(32):
            a=tau*j/32
            fold=1+.024*cos(3*a+k)+.009*cos(6*a-2*k)
            shift=(max(0,-y)/75)**1.15*(38 if s>0 else -7)
            row.append((s*(x+shift+w*fold*cos(a)*cos(k)),y-w*fold*cos(a)*sin(k),z+h*fold*sin(a)+5-5*(s>0)))
            pal.append(co)
        rows.append(row);cols.append(pal)
    rings('宽袖 • 里衬和滚边',rows,cols)
# 书脊朝观察者左下，书口上端向外，拇指压在封面。
lateral=V((.779,.611,-.151)).normalized()
down=V((-.17,.22,.961))
normal=down.cross(lateral).normalized()
down=lateral.cross(normal).normalized()
bookrot=Matrix((lateral,normal,down)).transposed()
def book(v):return V((82,-69,292))+bookrot@v
xf=book
box('纸张',(0,0,0),(73,33,119),'BE7044',3)
for i in range(12):
    dy=(i-5.5)*2.68
    box('书页',(.3,dy,0),(73.2+sin(i)*.82,2.68,120+sin(i*3)*.88),['FFD197','D89B61','FFDFB3','E3AD79'][i%4],.66)
for side in (-1,1):
    box('封皮',(0,side*19,0),(82,8.5,127),'96502B',3.8)
    box('压印',(2,side*22.7,0),(59,4,100),'6B311A',2)
    box('书心',(2,side*24,0),(56,4,97),'8D4924',2)
    for x in (-1,1):
        for z in (-1,1):
            box('银包角',(x*33,side*23.6,z*58),(20,7,12),pearl,2.2,metal)
            box('银包角',(x*38,side*23.6,z*52),(10,7,20),steel,2,metal)
            oval('铆钉',(x*37,side*27,z*56),(2.1,1.3,2.1),white,metal,n=10,k=6)
box('书脊',(-37,0,0),(13,46,127),'71361D',5.5)
box('脊背覆皮',(-42.6,0,0),(4,30,117),'A45B32',1.9)
for z,r in [(-53,16),(0,10),(53,16)]:
    box('书脊银扣',(-40,0,z),(12,48,r),steel,3,metal)
    box('银扣棱边',(-44,0,z),(6,46,r-3),pearl,2,metal)
for z in (-62,62):
    for x in (-36,36):
        box('护角',(x,0,z),(11,45,5),steel,1.8,metal)
xf=ident

# 右手自然抬起，指骨由内向外逐级收短，拇指藏于掌内侧。
def digit(name,pts,ax=(0,0,1)):
    stroke(name,pts,lambda t,h,p:fade(['FFAC87','FFAA7F','FA9776','FFAB85','FF9F83'],t),ax,16,3)

start=len(hero)
loft('腕掌',[(-88,-33,326,16.5,17),(-84,-55,328,16,16.8),(-77,-73,324,16,16.2),
        (-66,-86,314,14.5,14.4),(-54,-96,305,12.2,13),(-47,-100,301,14,12.2),
        (-42,-104,296,17.3,12),(-36,-108,293,17.6,10.8),(-31,-111,292,15,9),
        (-27,-112,290,9,5.6)],skin,24,3,axis=(.54,0,.84))
digit('拇指',[(-49,-99,298,7.55),(-46,-95,289,7),(-38,-91,283,5.8),
       (-30,-90,278,5.28),(-24,-94,274,4.43),(-21,-96,273,3.26),(-20,-98,273,1.16)],(.3,0,1))
for x,y,z,r,reach,lift in [(-38,-112,281,5.2,25,-7.6),(-35,-117,289,5.1,27,1.7),(-34,-117,297,4.55,23,4.25),(-35,-114,305,3.94,18,5.81)]:
    digit('指节',[(x-5,y+6,z+3,r*1.33),(x,y+1,z,r*1.17),
             (x+reach*.29,y-2,z+lift*.42-1,r*1.04),(x+reach*.54,y-3,z+lift*.79-1.85,r*1.03),
             (x+reach*.71,y-2.5,z+lift-.7,r*.872),(x+reach*.86,y-.9,z+lift+.65,r*.86),
             (x+reach*.98,y+1.2,z+lift+2.58,r*.8),(x+reach,y+2.8,z+lift+3.5,r*.44),
             (x+reach,y+3.7,z+lift+4.2,r*.13)])
casting=shape_group(start,'吟唱手',.46,8,.16)

# 左腕绕书口伸到前盖，按书本的局部坐标塑出掌根与握持的四指。
start=len(hero)
palm=[(25,-32,26,13.5,13),(14,-34,23,14,12),(6,-35,21,16.7,11.5),
      (-6,-36,22,17.6,10.8),(-14,-36,21,16,9),(-21,-35,19,12,7)]
wrist=[(102,-24,333,15,15),(113,-43,329,14.6,15),(120,-56,324,13.6,14),(124,-65,318,13.6,14)]
wrist += [(*book(V((x,y,z))),r,h) for x,y,z,r,h in palm]
loft('抱书腕掌',wrist,skin,22,3,axis=(.05,.16,1))
xf=book
for i,(x,z,r) in enumerate([(-33,.5,4.92),(-38,9.4,4.74),(-36,18.3,4.45),(-31,26.6,4.12)]):
    digit('抱书指',[(-7,-37,z+5,r*1.4),(-14,-39,z+5,r*1.22),
        (x+14,-40,z+4,r*1.11),(x+9,-39.5,z+3,r),
        (x+5,-37,z+1,r*.97),(x+1,-32.9,z-1,r*.91),(x,-30.3,z-2.4,r*.72),(x,-29.4,z-3.2,r*.17)])
digit('压书拇指',[(9,-34,20,9.6),(6,-36,9,7.4),(4,-39,2,6.2),
        (-2,-37,-4,5.7),(-8,-34,-8,5.22),(-11,-30,-11,4.18),(-13,-29,-12.2,1.3)],(1,0,.1))
xf=ident
holding=shape_group(start,'执书手',.50,13,.16)

# 甲面贴合末节曲率，用手背方向投射，手指缩放不依赖视图。
def manicure(hand,at,pos,rot,rx,rz):
    c=V(pos)
    def surface(t,u):
        a=(2*t-1)*.998
        b=(2*u-1)*pow(1-a**4,.29)
        dx=rx*a*cos(rot)-rz*b*sin(rot)
        dz=rx*a*sin(rot)+rz*b*cos(rot)
        v=at(c+V((dx,0,dz)))
        ray=V((0,1,0))
        if at==book:
            ray=V((normal.x,normal.y,-normal.z))
        pole=V((v.x/S,v.y/S,(806.32-v.z)/S))-ray*.52
        hit,loc,n,_=hand.ray_cast(pole,ray)
        assert hit
        q=loc*S-ray*(.095+.16*sin(t*pi)*sin(u*pi))
        return (q.x,q.y,806.32-q.z)
    patch('指甲',surface,lambda t,u,p:blend('F79F84','FFC1A0',.65*sin(t*pi)**.5),9,7,inside=normal*.93 if at==book else (0,1,0))
for a,b,c,r in [(-15.2,275,.26,2.58),(-10.4,292,.46,2.65),(-13.2,302.7,.49,2.49),(-19.41,313,.59,2.1)]:
    manicure(casting,ident,(a,0,b),c,1.08*r,.8*r)
for x,z,r in [(-33,.5,4.92),(-38,9.4,4.74),(-36,18.3,4.45),(-31,26.6,4.12)]:
    manicure(holding,book,(x+1.85,-34,z-.15),.27,r*.52,r*.40)

if __name__=='__main__':
    from hero_finish import save_source
    sys.path.insert(0,str(out))
    from lyste_head import build
    save_source(out/'lyste-base.blend','lyste',build)
