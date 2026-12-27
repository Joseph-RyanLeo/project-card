"""骨件。沿用矿脉的等值面提取器，另塑圆颅、钝齿与眼鼻凹腔。"""
from atelier import *
import numpy as np
from bone_relief import surface, union

def skull(p,s=1,m=I,frozen=False,split=False,floor=None,open_top=False):
    with group(p,m,s,floor):
        origin=np.array([-45,-54,-40],dtype=np.float32)
        st=1.22 if open_top else 1.34
        x,y,z=np.ix_(*[np.arange(a,b,st,dtype=np.float32) for a,b in zip(origin,(45,46,47))])
        u=np.abs(x)
        def egg(i,j,k,a,b,c,n=2.2):
            return ((np.abs(i/a)**n+np.abs(j/b)**n+np.abs(k/c)**n)**(1/n)-1)*np.minimum(a,min(b,c))
        field=egg(x,y-3,z-6,34,36,32)
        q=y+34-.015*(u-14)**2
        field=union(field,egg(x,y+19,z,31,20,21,2.62),6)
        field=union(field,egg(x,y+28,z+18,15,10.5,10.7,3.3),6)
        for t in [0,10]:
            field=union(field,egg(u-t,y+32-.016*t*t,z+26,4.88,6.1,6.1,4.0),1.4)
        field=union(field,egg(u-16,q+1.65,z-9+.073*(u-16),12,2.6,3.2),3.9)
        field=union(field,egg(u-17,q-.2,z+9,13,4.7,4.4),4.1)
        eye=egg(u-16,q+8,z+.2+.072*(u-16),10.22,16.2,7.3,2.58)
        field=-union(-field,eye,2.1)
        nose=egg(x,y+40,z+11,4.1-.26*np.clip(z+11,-5,5),11,6.1,2.35)
        nose=union(nose,egg(u-3.3,y+40,z+15,2.15,8,2.35),1.25)
        field=-union(-field,nose,1.61)
        field=-union(-field,egg(u-5,y+37,z+32,1.1,9,6.3,2.9),.82)
        if open_top:
            field=-union(-field,egg(x,y-5,z-37,23,23,24,3.3),2.3)
        verts,faces=surface(field,origin,st)
        o=geo('Cranium',verts,faces,ivory,0,'matte')
        B.context.view_layer.objects.active=o
        mod=o.modifiers.new('Silhouette','DECIMATE')
        mod.ratio=.072 if open_top else .05
        mod.use_collapse_triangulate=True
        B.ops.object.modifier_apply(modifier=mod.name)
        a=o.data.attributes.new('Hollow','FLOAT','POINT')
        for v in o.data.vertices:
            x,y,z=(o.location+v.co)*100
            u=abs(x)
            q=y+34-.015*(u-14)**2
            f=0
            if 3<u<29 and abs(z+.2+.072*(u-16))<8.35 and y<-19:
                f=min(1,max(0,(q+2.9)/7))
            if u<7 and -19<z<-4 and y<-25:
                f=max(f,min(1,max(0,(y+38)/6)))
            if z<-23 and y<-28 and abs(u-5)<2:
                f=max(f,min(.87,max(0,(y+38)/4)))
            a.data[v.index].value=f
        if split:
            trace(o,[(3,-37,14),(3,-34,20),(9,-28,25),(7,-19,28),(11,-14,34),(8,-2,36),(6,4,39)],.81,'a47256',(0,0,4))
            trace(o,[(8,-29,22),(14,-24,22),(18,-22,25)],.53,'a47256',(0,0,4))
        if frozen:
            ice_crown(o)

def ice_crown(o):
    # 逐经线投到真实头骨表面，鬓部有较长的冰凌。
    vs=[(v.co+o.location)*100 for v in o.data.vertices]
    tree=BVHTree.FromPolygons(vs,[tuple(f.vertices) for f in o.data.polygons])
    loops=[]
    for j in range(41):
        t=j*tau/41
        angle=1.03+.35*sin(t)+.21*cos(t+.53)+.068*sin(8*t)+.058*cos(13*t)
        drip=sum(v*exp(-((t-u)/.11)**2) for u,v in [(.19,19),(1.97,8),(3.7,16),(5.94,18)])
        row=[]
        for d,e,k in [(.06,-1,0),(.06,4.2,0),(.39,4.6+.73*cos(t*9),0),(.63,4.1+.55*sin(t*6),0),(.82,3.4+.45*cos(t*9),0),
                      (.95,3.3,0),(1,2.7,.28),(1.045,2.4,.72),(1.09,2,.99),(1.1,.84,1),(1.06,-.5,.53),(.93,-2,0)]:
            axis=polar(t,sin(angle*d),cos(angle*d))
            p,n,_,_=tree.ray_cast(V((0,0,6))+axis*62,-axis)
            row.append(p+n*e-Z*drip*k)
        loops.append(row)
    # 与球极相邻的两个小孔在此封口。
    verts=sum(loops,[])
    faces=[(i*12+j,(i+1)%41*12+j,(i+1)%41*12+(j+1)%12,i*12+(j+1)%12) for i in range(41) for j in range(1,12)]
    faces.extend([tuple(i*12+j for i in range(41)) for j in (0,1)])
    core=geo('Glacial cap',verts,faces,'a9caff',0,'ice')
    geo('Rime',[(v.co+core.location)*100+v.normal*.53 for v in core.data.vertices],faces,'e0efff',0,'shell')

def bone(p,q,r=5,m=0,floor=None):
    v=V(q)-V(p)
    orient=v.to_track_quat('Z','Y').to_matrix()@rz(m)
    with group(p,orient,r,floor):
        length=v.length/r
        origin=np.array([-2.6,-2.,-2.],dtype=np.float32)
        st=.18
        x,y,z=np.ix_(*[np.arange(a,b,st,dtype=np.float32) for a,b in zip(origin,(2.6,2.,length+2))])
        h=np.minimum(z,length-z)
        field=np.maximum(np.sqrt((x-.22*np.sin(z*pi/length))**2+y*y)-1+.1*np.sin(z*pi/length),.31-h)
        end=np.sqrt(((np.abs(x)-.79)/1.08)**2+(y/1.22)**2+((h-.21)/1.31)**2)-1.
        field=union(field,end,.58)
        vv,ff=surface(field,origin,st)
        obj=geo('Femur',vv,ff,ivory,0,'round')
        B.context.view_layer.objects.active=obj
        mod=obj.modifiers.new('Knuckles','DECIMATE')
        mod.ratio=560/len(obj.data.loop_triangles)
        B.ops.object.modifier_apply(modifier=mod.name)

def rib(p,m=I,s=1):
    with group(p,m,s):
        sweep('Rib',[(0,0,0),(3,-8,1),(6,-24,-2),(7,-42,-11),(6,-52,-25),(4,-54,-40),(2,-51,-52),(1,-46,-58)],
              [4.2,6,5.9,5.5,5.3,4.6,3.6,1.22],ivory,9,'round',2)

def frost_bones():
    bone((-56,15,5),(48,-29,6),5.3,.38,0)
    bone((-26,-48,7),(32,22,8),5.48,-.29,0)
    bone((-63,-16,12),(24,-47,15),5.4,.23,5)
    for j in range(2):
        x=34+13*j
        y=24+15*j
        sweep('Rib fragment',[(x-13,y,4),(x-3,y,13),(x+8,y-3,18),(x+19,y-13,17),
             (x+24,y-24,12),(x+24,y-34,4),(x+22,y-37,1)],[5.2,5.7,5.4,5,4.1,3.7,1.2],ivory,9,'round',2)
    skull((-5,7,39),.94,rz(-.43)@ry(.12)@rx(-.096),True,True)
    frost([(-64,-22,20,7),(-56,-24,20,15),(-43,-29,18,11),(-36,-31,18,7)],[(.32,13,.086),(.69,7,.05)],h=3.46,n=20)
    frost([(21,-27,15,7),(26,-29,15,10),(38,-33,16,12),(44,-34,17,9)],[(.38,12,.1),(.82,8,.1)],h=3,n=20)


def crown_bones():
    bone((-69,12,7),(18,-44,9),5.55,-.36,0)
    bone((-43,-31,7),(64,2,6),5.38,.14,0)
    bone((-64,-19,9),(-15,19,14),5.46,.55,6)
    bone((-63,23,12),(8,-49,12),5.36,.27,9)
    for i in range(2):
        with group((17+i*10,39+i*9,0),floor=0):
            sweep('Arching rib',[(0,0,0),(14,0,6),(24,-3,7),(36,-6,3),(44,-13,-5),(46,-22,-18)],
                  [2.5,5.3,5.6,5.1,4.8,1.7],ivory,9,'round',2)
    skull((-17,22,32),.82,rz(-.42)@rx(-.19),False,True)
    skull((29,-8,29),.8,rz(.54)@rx(-.25),False,True)
    for j in range(8):
        a=rz(-.3)@rx(.24)@ry(.79*(1 if j%2 else -1))
        p=V((-29+.305*j*8,-56+8*j,8+2.5*j))
        rings('Link',[[p+a@(V((4*cos(u),7.2*sin(u),0))+polar(u,1.93*cos(t),1.93*sin(t)))
                       for t in [i*tau/6 for i in range(6)]] for u in [i*tau/14 for i in range(14)]],gold,0,'gold',True)
    with group((-30,-60,0),rz(-.28)@rx(.23),floor=0):
        crown_mark(O,16,I)
    coin((21,-60,0),10.4)

def ossuary():
    block((0,0,8),(146,63,16),dusk)
    block((0,21,50),(130,15,87),'635677')
    prism('Vault back',(0,20,80),[(65*cos(j*pi/16),61*sin(j*pi/16)) for j in range(17)],14,'544968',1,F,'rock')
    for side in [-1,1]:
        block((side*66,-1,14),(32,71,28))
        block((side*65,1,48),(24,58,42))
        block((side*65,0,72),(31,65,15),ash,1.6)
    arch(0,79,52,78,61,5,'93819d')
    for layer in (0,1):
        h=layer*44
        for side in [-1,1]:
            skull((side*21,-7,32+h),.609,rz(.085*side)@rx(-.24),floor=15+h)
        bone((-46,-21,54+h),(46,-22,54+h),4.4,.21)
        bone((-45,3,55+h),(45,4,57+h),4.5,.28)
    badge((0,-36,143),[(-19,10),(19,10),(15,-10),(-15,-10)],7,gold,1.4)
    crown_mark((0,-40,142),12.5,F,False,False,'9f5520')
    bone((-38,-52,6),(11,-67,5),4.77,.38,0)
    bone((-19,-77,7),(12,-40,12),4.64,-.42,6)

def handle(p,s,m,c):
    with group(p,m,s):
        turn('Ear',O,[(-6,18),(-6,9),(6,9),(6,18)],c,18,I,1.3,'matte',True)

def broken_urn():
    with group((0,47,42),rx(pi/2+.038),floor=0):
        turn('Gourd',O,[(-11,29),(-4,35),(12,39),(22,40)],'83378d',20,I,1,'round')
        disk((0,0,19),42,8,gold,20,1.13,I,'Collar','gold')
        levels=[79,80,86,88,87,87,81,86,87,84,72,76,79,85,84,82,85,78,75,76]
        def rim(radius_z):
            return [[polar(j*tau/20,r,z(levels[j])) for r,z in radius_z] for j in range(20)]
        o=rings('Broken belly',rim([(41,lambda v:20),(45,lambda v:43),(43,lambda v:v-4),
                (37,lambda v:v-4),(39,lambda v:43),(35,lambda v:20)]),'803991',0,'matte',True)
        rings('Jagged lip',rim([(44,lambda v:v-6),(45,lambda v:v+1),(36,lambda v:v+1),(36,lambda v:v-6)]),
              gold,.78,'gold',True)
        trace(o,[(5,43,20),(11,44,29),(10,44,36),(17,44,44),(16,44,57),(24,42,61),(22,41,74)],.98,'44214e',direction=Y)
        for side in [-1,1]:
            handle((side*49,0,41),.94,F,'804193')
    bone((-22,-17,32),(-34,-77,8),5.22,.25,0)
    bone((18,-16,29),(38,-70,8),5.34,-.26,0)
    bone((6,-19,44),(10,-80,30),5,.31)
    skull((1,-77,28),.7,rz(-.08)@rx(-.12),False,True,0)
    for p,angle,s in [((61,-46,0),-.36,1),((72,-12,0),.51,1.34)]:
        with group(p,rz(angle),s,floor=0):
            shape=[(-12,-7),(0,-10),(12,-7),(6,5),(-3,13)]
            prism('Potsherd',O,shape,4,'803994',1,I,'matte')
            prism('Broken trim',O,[(-12,-7),(0,-10),(12,-7),(11,-4),(0,-7),(-11,-4)],4.6,gold,.5,I,'gold')

def frost_skulls():
    for x,y,scale,angle,tilt,icy in [(-38,6,.76,-.65,.3,True),(1,-21,.77,.19,-.17,False),
                                     (39,4,.82,.39,-.15,True),(1,27,.79,.21,.19,False)]:
        skull((x,y,0),scale,rz(angle)@ry(tilt)@rx(-.19),icy,not icy,0)
    skull((-23,8,49),.78,rz(-.18)@ry(.22)@rx(-.08),True)
    skull((14,14,71),.82,rz(-.35)@ry(.09)@rx(-.14),True,True)
    bone((-70,-33,4),(-24,-26,4),4.1,-.33,0)
    bone((21,-47,4),(64,-20,4),4.42,.27,0)

def frost_ribs():
    # 脊椎逐节沿拱线偏转。肋骨的两侧都雕出，背面保留对称肋弓。
    for j in range(15):
        t=(j-7)/7
        x=82*t
        z=63-50*t*t
        m=ry(.86*t)
        with group((x,6,z),m):
            turn('Vertebra',O,[(-9.8,8),(-6,9),(0,8),(6,9),(9.8,8)],ivory,9,ry(pi/2),.65,'round')
            if j%2==0:
                box('Process',(0,0,9),(9,12,13),ivory,2,I,'round',.67)
    for j in range(4):
        x=-42+j*24
        z=61-50*(x/82)**2
        for side in (-1,1):
            with group((x,6,z),rz((pi if side==1 else 0)+.03*j),s=z/58,floor=0):
                rib(O)
    frost([(-79,-4,23,17),(-67,-7,43,23),(-47,-10,60,26),(-24,-11,72,28),(0,-11,78,24),(23,-7,69,15)],
          [(.17,23,.033),(.36,27,.04),(.65,25,.038),(.84,17,.042)],h=5.2,n=42)
    bone((-60,-70,4),(-22,-86,4),5,-.28,0)
    bone((29,-62,4),(68,-46,4),4.47,.21,0)
    bone((58,-33,5),(92,-4,7),5.4,-.2,0)

