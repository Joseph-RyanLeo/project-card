"""图 3。骨饰、营地器物与獠牙。"""
import numpy as np
import bpy
from parts import *
from bone_relief import surface, union

def head_shape(x,y,z,bowl):
    # 切入曲面的眼窝与鼻腔同时生成凹处涂装的深度场。
    u = np.abs(x)
    def egg(i,j,k,w,d,h,e=2.25):
        return (((np.abs(i)/w)**e+(np.abs(j)/d)**e+(np.abs(k)/h)**e)**(1/e)-1)*np.minimum(np.minimum(w,d),h)
    if bowl:
        shape = egg(x,y,z-15,53,49,45,2.3)
        shape = -union(-shape,19-z,2.5)
        shape = -union(-shape,egg(x,y,z-18,43,39,24),2.6)
        q = y+46-.26*(u-17)
        shape = union(shape,egg(u-35,q+1,z+9,13,10,9,3),4)
        shape = union(shape,egg(u,q+4,z+13,20,10,12,3.2),4)
        shape = union(shape,egg(u-22,q+4,z-10-.26*(u-21),19,9,5.8),5)
        shape = union(shape,egg(u,y+52,z+5,11,9,16),4)
        eyes = egg(u-22,q+11,z-1-.37*(u-20),14,15,8.1)
        nose = egg(u,y+62,z+8,5-.25*np.clip(z+8,-7,8),15,9)
        nose = union(nose,egg(u-4,y+62,z+14,3,12,3),1.7)
        shade = np.maximum(np.clip((q+6)/8,0,1)*(eyes<1.8),np.clip((y+60)/7,0,1)*(nose<1.6))
    else:
        shape = egg(x,y-2,z-15,37,29,37,2.55)
        q = y+23-.48*(u-23)
        shape = union(shape,egg(u-26,q+2,z-6,14,11,17,2.46),4.5)
        shape = union(shape,egg(u-23,q+3,z-21-.42*(u-22),16,10,7,3.2),4)
        shape = union(shape,egg(x,y+17+.24*z,z+9,20+.145*np.clip(z,-48,35),18,43,2.48),7)
        shape = union(shape,egg(x,y+6,z+45,14,15,18,2.37),5)
        shape = union(shape,egg(x,y+31+.23*z,z+1,7,8,38),4)
        eyes = egg(u-25,q+9,z-6-.53*(u-24),10.1,19,8.4,2.48)
        nose = egg(u-5.8,y+25,z+46-.44*(u-6),3.4,18,8.8,2.5)
        shade = np.maximum(np.clip((q+7)/9,0,1)*(eyes<2.2),np.clip((y+21)/8,0,1)*(nose<1.8))
    return -union(union(-shape,eyes,2.3),nose,1.9),shade

def skull(p,m=I,s=1,kind='bull'):
    bowl = kind=='bowl'
    origin = np.array([-62.5,-70,-72.5])
    step = 1.25
    axes = [np.arange(a,b,step,dtype=np.float32) for a,b in zip(origin,[62,61,65])]
    vertices,faces = surface(head_shape(*np.ix_(*axes),bowl)[0],origin,step)
    start = len(W.parts)
    obj = geo('Carved skull',vertices,faces,bone,0,'round')
    bpy.context.view_layer.objects.active = obj
    for typ,settings in [('SMOOTH',dict(iterations=3,factor=.62)),('DECIMATE',dict(ratio=.092,use_collapse_triangulate=True))]:
        mod = obj.modifiers.new(typ,typ)
        for key,value in settings.items():
            setattr(mod,key,value)
        bpy.ops.object.modifier_apply(modifier=mod.name)
    hollow = obj.data.attributes.new('Hollow','FLOAT','POINT')
    pts = np.array([(v.co+obj.location)*100 for v in obj.data.vertices])
    hollow.data.foreach_set('value',head_shape(*pts.T,bowl)[1].astype('float32'))
    for a in (-1,1):
        if kind=='bull':
            tusk([(a*x,y,z) for x,y,z in [(25,0,30),(48,0,30),(62,-3,39),(65,-7,55),(57,-11,70)]],[14,11.7,9.5,6.6,1.5],ivory)
        elif kind=='boar':
            tusk([(a*x,y,z) for x,y,z in [(9,-2,-35),(24,-8,-36),(33,-16,-32),(40,-19,-21)]],[10,9,6,1.2],ivory)
            tusk([(a*19,10,37),(a*24,7,51),(a*28,8,62)],[11,8,3])
        else:
            tusk([(a*x,y,z) for x,y,z in [(33,-28,-11),(49,-34,-9),(61,-34,0),(65,-31,12)]],[10,9,6,1.5],ivory)
            eye = bulb((a*22,-40,1),(10,7.5,6),'ffb507',ry(-a*.4),11,'sun','Ember eye')
            lights.append((eye,25*s,V((219,99,10))))
            for j in (0,1):
                box('Ivory incisor',(a*(4.65+8*j),-53+2*j,-24+j*3),(9.1-j*2,14,16),bone,2.8,ry(a*.14),'round',1.1)
    move(start,p,m,s)

def bone_pile():
    for a,b,r,t in [((-82,-33,0),(53,36,0),10,.1),((-42,-53,0),(64,9,0),10,-.28),
                    ((-72,14,0),(23,60,0),10,.23),((-3,-64,0),(33,-77,0),4.2,.78),
                    ((11,-29,0),(42,-37,0),5,-.34),((38,49,0),(84,21,0),6,.3)]:
        k = len(W.parts)
        bone_shaft(a,b,r,angle=t)
        lift(k)
    bone_shaft((-58,23,26),(42,42,49),10,angle=.31)
    for j in (0,1):
        x,y = -1+16*j,1+19*j
        tusk([(x+dx,y-dy,z) for dx,dy,z in [(0,0,45),(31,5,45),(52,13,35),(65,25,17),(67,30,1.7)]],
             [8.2,8.8,8,7.6,6.3])
    skull((-21,2,51),rz(-.97)@rx(-1.23),1.01,'boar')

def drying_rack():
    for a in (-1,1):
        for b in (-1,1):
            k = len(W.parts)
            plank((a*(96-7*b),b*39,1),(a*84,-b*12,129),19,18)
            lift(k)
        wood((91*a,0,38),(23,63,11),b=1.5)
        bindings((a*86,0,103),14,3.7,ry(-a*.1),cross=True)
    sweep('Smoke pole',[(-110,0,110),(-80,0,109),(0,0,105),(84,0,108),(110,0,110)],
          [8,8,7.6,8,8],pick(oak),9,'wood',2)
    for j,x in enumerate((-55,-28,-2,24,51)):
        z = 105+abs(x)*.047
        lash((x,0,z),8.9,3.3,ry(pi/2))
        sweep('Hanger',[(x,0,z-8),(x,-1,93),(x,-1,80 if j>0 else 88)],2.75,rope,8,'rope',1)
    # 火腿斜切面和骨髓
    k = len(W.parts)
    turn('Smoked ham',O,[(0,18),(6,21),(16,22),(26,19),(39,12),(48,7),(54,7)],ruby,12,I,0,'round')
    trim((0,0,0),20,7,'f39367',I,'hide')
    trim((0,0,-3.48),15,1.1,'8c3020',I,'hide',16,.38)
    trim((0,0,-4),4.3,1.1,'ed9566',I,'hide',10,.3)
    bone_shaft((0,0,46),(0,0,64),4.8,(False,True))
    move(k,(-63,-48,39),rx(-.91)@ry(.14))
    # 三条不同厚度的风干肉，脂肪边也沿起伏的切面走
    for j,x in enumerate((-28,-2,24)):
        w = [10.6,8.1,12.8][j]
        sections,edge = [],[]
        for t,width,dx in [(0,.12,-4),(.11,.65,-2),(.26,1,3),(.48,.94,3.5),(.76,.82,-1),(.92,.85,0),(1,.4,2)]:
            center = V((x+dx,cos(6*t+j)-2,14+j*1.3+t*(68-j)))
            sections.append([center+V((w*width*u,v*5*width,0)) for u,v in [(-1,-.3),(-.81,-.91),(.7,-1),(1,-.51),(.91,.64),(.55,1),(-.71,.9),(-1,.23)]])
            edge.append(center+V(((1 if j==0 else -1)*w*width*.78,-4.3*width,0)))
        rings('Jerky',sections,[red,ruby,red][j],.68,'hide')
        if j!=1:
            sweep('Marbled fat',edge,[.45,1.5,1.8,1.9,1.7,1.7,.69],'f8a773',6,'round',1)
    for z in (37,66):
        bulb((51,-2,z),(9,9,14.6),red,n=10,style='hide',name='Sausage')
        trim((51,-2,z-14),3.6,3,rope,I,'rope')
        trim((51,-2,z+14),3.6,3,rope,I,'rope')

def ribcage():
    start = len(W.parts)
    timber((-83,6,14),(92,6,14),13,'d8a572',9,.55,1.55)
    for j,(x,r,h) in enumerate([(-72,13,91),(-39,12,78),(-2,10.5,58),(30,9,37),(54,8.5,16),(76,8,13)]):
        turn('Bone vertebra',(x,6,15),[(-9,r*1.1),(-5,r*1.44),(5,r*1.4),(8,r*1.1)],bone,8,ry(pi/2),1.65,'matte')
        k = h/91
        if j<=3:
            tusk([(x+u*k,6+v*k,13+z*k) for u,v,z in [(0,12,0),(-7,32,28),(-3,26,56),(17,10,77),(41,-12,91)]],
                 [r,r*1.03,r*.76,r*.49,1.55],ivory)
            tusk([(x+u,6+v*k,z) for u,v,z in [(0,3,17),(1,-14,12),(6,-33,5)]],[r,r*.87,r*.61])
        else:
            tusk([(x,7,17),(x-2,12,24),(x-5,14,32)],[7,6,2.3])
    lift(start)
    for p,r in [((-88,-6,0),19),((-72,28,0),11),((-64,-29,0),9),((87,-18,0),16)]:
        stone(p,r,r*.97)
    start = len(W.parts)
    tusk([(-23,-49,3),(-6,-53,4),(19,-50,7),(41,-39,14),(44,-35,19)],[1.7,5,6,4.6,1.2])
    lift(start)

def bone_axe():
    turn('Heartwood',O,[(0,45),(30,38),(37,41)],dark,15,I,1,'wood')
    for j in range(13):
        a = tau*j/13
        sections = [[polar(a+b*pi/13,r+d,z) for b,d in [(-1,-8),(-.98,1),(-.63,4),(.61,5),(.99,0),(.99,-8)]]
                    for z,r in [(0,49),(12,46),(34,42),(39+rnd(-1.3,1.4),41)]]
        rings('Split bark',sections,pick(oak),1.06,'wood')
    trim((0,0,38),40,5,'e3a061',I,'wood',24,1.35)
    for r in (10,23,34):
        turn('Growth ring',(-1,0,40.55),[(-.4,r-1),(.24,r-.47),(.24,r+.43),(-.4,r+.9)],'c88750',26,I,0,'wood',True)
    timber((-17,1,72),(71,1,121),8.8,tip=1.14)
    trim((67,1,119),12.1,11,tan,align((-17,1,72),(71,1,121)),'wood')
    # 斧刃从脊到刀锋逐层减薄
    path = [(-51,85),(-39,81),(-31,82),(-26,97),(-9,94),(3,88),(12,75),(15,63),(29,60),
            (20,48),(5,39),(-12,36),(-26,40),(-38,49),(-47,66)]
    rings('Ivory cleaver',[[V(((x+10)*s-10,y,(z-66)*s+66)) for x,z in path]
          for s,y in [(.72,-12),(.84,-10),(1,-2),(1,2),(.84,10),(.72,12)]],ivory,.87,'matte')
    for j in (0,1):
        box('Rawhide binding',(-9,0,67 if j==0 else 80),(11 if j==0 else 48,29 if j==0 else 32,57 if j==0 else 9),
            ruby if j==0 else red,2.5,ry(.21 if j==0 else .31),'hide')
    for j in (0,1):
        strap((8+j*9,1,86+j*5),13,10,ruby if j==0 else red,ry(1.14-j*.16))

def war_horn():
    # 断面一直延入号角内部，喇叭口留出深色内壁。
    profile = [(-79,-11,51,39),(-65,-8,47,35),(-45,-4,40,28),(-20,0,35,23),
               (8,1,33,19),(37,3,35,16),(60,4,44,13),(76,5,57,10),(84,6,72,7)]
    def circle(x,y,z,r,a=0):
        return [V((x,y,z))+ry(pi/2+a)@polar(tau*i/18,r) for i in range(18)]
    pitch = [.29,.29,.23,.18,0,-.2,-.45,-.8,-1.13]
    outer = [circle(*p,a) for p,a in zip(profile,pitch)]
    inner = [circle(x,y,z,r*.79,a) for (x,y,z,r),a in zip(profile,pitch)]
    ob = rings('Horn body',outer+inner[::-1],bone,0,'matte',True)
    depth = ob.data.attributes.new('Bore','FLOAT','POINT')
    for j,value in enumerate(depth.data):
        value.value = .82 if j >= len(outer)*18 else 0
    m = ry(pi/2+.29)
    sleeve((-77,-11,50),42,16,gold,m,'gold',22)
    rivets((-77,-11,50),42,11,4.5,m,'f6b92e','gold')
    trim((-43,-4,40),24,2,'532b21',ry(pi/2+.23),'hide')
    for j,(x,y,z,r,a) in enumerate([(-10,0,34,26.4,.18),(6,1,33,23,-.19),(22,2,34,21,.17),(38,3,36,19,-.34)]):
        strap((x,y,z),r,24,[ruby,red,ruby,red][j],ry(pi/2+a))
    m = ry(.44)
    sleeve((84,6,72),8.5,14,gold,m,'gold')
    sleeve((87,6,78),10,5,gold,m,'gold')
    for s in (-1,1):
        wood((0,22*s,14),(94,9,10))
        for x in (-37,37):
            plank((x,26*s,0),(x,22*s,35),15,14)
            lash((x,24*s,17),11,3.2,ry(.2))
    for x in (-37,37):
        wood((x,0,12),(12,50,8))

def skull_brazier():
    skull((0,0,58),kind='bowl')
    for j in range(3):
        a = pi/2+tau*j/3
        start = len(W.parts)
        m = rz(a)@ry(-.55)
        p = polar(a,53,6)
        turn('Bone leg',p,[(0,14),(7,14),(19,10),(42,9),(47,12)],bone,10,m,1.8,'matte')
        trim(p+m@Z*21,13,10,iron,m)
        rivets(p+m@Z*21,13,6,2.59,m)
        lift(start)
    for a in (0,pi):
        rings('Iron jaw',[[polar(a+u,r,z) for u in [-.77,-.52,-.24,0,.24,.52,.77]] for r,z in [(56,59),(56,79),(38,79),(38,74),(47,71),(48,60)]],
              iron,1.49,'metal',True)
        stud(polar(a,56,69),4.9,ry(-pi/2 if a else pi/2))
    trim((0,0,67),40,4,'7e3217',I,'hide',20)
    flames((0,0,68),1.23)

def bone_fence():
    for z in (24,65):
        timber((-92,8,z),(92,8,z),8.4)
    for j,x in enumerate((-65,-32,0,32,65)):
        z = [100,84,115,91,101][j]
        k = len(W.parts)
        bone_shaft((x,-3,2),(x+.028*x,-3,z),9.7 if j==2 else 8.8,(False,True),.22*(-1)**j)
        lift(k)
        for h in (24,65):
            bindings((x,2,h),14.8,3.78,ry(.13),cross=True)
    for a in (-1,1):
        k = len(W.parts)
        plank((a*94,39,0),(a*71,10,70),17,14)
        lift(k)

def tusk_shield():
    # 五块各自弯起的板条构成盾面，背面两道横梁和挽手。
    for j in range(5):
        sections = []
        for t in range(6):
            x = (j-2)*22+(t/5-.5)*21.95
            h = 74*sqrt(1-(x/63)**2)
            y = .004*x*x
            sections.append([V((x,y+dy,s*h+76)) for s,dy in [(-1,-7),(-1,7),(1,7),(1,-7)]])
        rings('Stained board',sections,[blood,'963d2a','a64a32','943927',blood][j],1.2,'wood')
    for z in (39,106):
        wood((0,14,z),(90,13,10))
    sweep('Grip',[(0,8,48),(0,22,50),(0,26,71),(0,22,94),(0,8,96)],5.6,dark,9,'hide',2)
    for a in (-1,1):
        tusk([(a*x,y,z) for x,y,z in [(22,-2,5),(45,-3,18),(62,-2,56),(64,0,96),(52,3,129),(25,7,148)]],
             [4.2,9,11,11.6,8,1.8],ivory)
        m = ry(-a*.12)
        trim((a*63,-1,90),14.9,22,iron,m)
        stud((a*63,-15,91),5.3,F)
    box('Shield cleat',(0,-10,30),(79,11,15),red,2,I,'hide')
    for x in (-27,27):
        stud((x,-16,30),4.6)
    skull((0,-14,99),rx(-.21),.509)
    move(0,m=rx(-.26))
    lift(0)
    stone((39,54,0),32,41)
    stone((54,23,.27),17,16)

def mortar():
    turn('Ivory mortar',O,[(0,34),(7,40),(16,42),(28,54),(41,62),(57,66),(66,66),(68,53),
                           (59,51),(42,46),(31,36),(22,24),(19,12)],bone,22,I,1.27,'matte')
    for j in range(11):
        a = tau*j/11
        rings('Ochre triangle',[[polar(a+u*w,r+d,z) for u,d in [(-1,-1.6),(-1,1.7),(0,1.85),(1,1.7),(1,-1.6),(0,-1.6)]]
                                for w,r,z in [(.014,62.3,43),(.123,65,54),(.224,66,63)]],ruby,.45,'hide')
    for j,(angle,w,h) in enumerate([(2.54,41,77),(3.1,44,70),(1.91,25,71),(3.62,39,48),(1.5,34,45)]):
        leaf((-7,6,31),angle,w,15,h,6,['82a90a','91b518','668703','6e990d','65861c'][j],-.43,False,True)
    bone_shaft((-16,-14,32),(42,3,109),14.1,(False,True),.6)
    bulb((-13,-14,34),(19,18,20),bone,name='Bone grinder')
