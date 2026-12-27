"""王室遗物、盾徽、烛火及金面。与石棺、祭坛和狮像共用雕件。"""
from atelier import *

def cushion(p,w,d,h,c=plum):
    loops=[]
    for z,s in [(0,.73),(.09,.91),(.32,.99),(.48,1),(.67,.996),(.87,.931),(.98,.77),(1.03,.53),(1.05,.26)]:
        row=[]
        for j in range(48):
            u=j*tau/48
            a,b=cos(u),sin(u)
            pleat=(cos(12*u+.5)*.5+.5)**4
            k=s*(1-.023*pleat*(1 if z>.5 else .36))
            row.append(V(p)+V((copysign(abs(a)**.48,a)*w*k/2,copysign(abs(b)**.48,b)*d*k/2,
                                  h*(z-.059*pleat*min(1,z)*s))))
        loops.append(row)
    rings('Silk cushion',loops,c,0,'round')
    return loops

def coronet(p,r,m=I,c=gold,gem=True,k='gold'):
    # 圆冠有通孔、内斜壁和四个主峰。
    with group(p,m,r/40):
        rings('Coronet',[[polar(t,radius,z+height*f) for radius,z,f in
                         [(40,0,0),(40,8,0),(42,19,1),(38,19,1),(35,8,0),(35,0,0)]]
                         for i in range(48) for t in [i*tau/48] for height in [max(0,1-min(i%12,12-i%12)/2.7)*21]],
              c,.63,k,True)
        turn('Fillet',O,[(.4,41.5),(7,41.5),(7,39),(.4,39)],c,32,I,.74,k,True)
        if gem:
            badge((0,-42,17),[(0,18),(14,0),(0,-18),(-14,0)],4,gold,.88)
            lozenge((0,-44,17),10)

def crown():
    loops=cushion(O,125,117,41,'692c7b')
    path=loops[3]
    rings('Corded edge',[[V((p.x*f,p.y*f,p.z+dz)) for f,dz in [(1.019,-1.8),(1.019,1.8),(.974,2),(.974,-2)]]
                         for p in path],gold,.45,'gold',True)
    for x in [-52,52]:
        for y in [-49,49]:
            p=V((x*1.08,y*1.08,0))
            turn('Tassel',p,[(0,8),(3,8),(15,3.1),(17,4.2)],gold,8,I,.61,'gold')
            bulb(p+Z*18,(6,6,6),light,n=8,style='gold',name='Knot')
    coronet((0,0,38),40,rz(.28))

def sword(p,m=I,s=1,stonework=False):
    c=pearl if stonework else 'd4cada'
    k='rock' if stonework else 'metal'
    with group(p,m,s):
        rings('Fullered blade',[[(x*w,y*d,z) for x,y in [(0,-1),(.89,-.23),(1,0),(.88,.22),(0,1),(-.88,.22),(-1,0),(-.89,-.23)]]
              for z,w,d in [(0,.45,.4),(25,11.7,4.5),(105,13,5.2),(112,13,5.3)]],c,.29,k)
        outline=[(-23,-5),(-25,1),(-19,6),(18,6),(25,1),(23,-6),(18,-6),(15,-2),(-15,-2),(-18,-5)]
        badge((0,0,110),outline,12,c if stonework else gold,1.36,F,'rock' if stonework else 'gold')
        disk((0,0,131),6.85,35,dusk if stonework else '6a2a68',10,.63,I,'Grip','rock' if stonework else 'matte')
        for j in range(4):
            disk((0,0,120+j*7),7.15,2,ash if stonework else '49305e',10,.3,ry(.13),'Wrap','rock' if stonework else 'matte')
        if stonework:
            disk((0,0,150),9.4,11,ash,8,1.4,I,'Pommel','rock')
        else:
            for z in [116,146]:
                disk((0,0,z),8.9,5,gold,10,.69,I,'Ferrule','gold')
            finial((0,0,153),12,light,rz(.75))

def sword_shield():
    for x in [-54,54]:
        for side in [-1,1]:
            beam('Trestle',(x,side*29,3),(x,0,61),16,16,'9f8378',1.45,'rock')
            block((x,side*26,10),(20,23,20),'a38c81',1.67,I,.86)
        block((x,0,9),(14,56,11),'927869',1.24)
    block((0,-17,6),(114,13,12),'886f66',1.37)
    block((0,4,45),(109,16,15),'755b5b')
    shield((-12,-12,65),52,rx(1.28)@rz(-.15))
    for j in [-1,1]:
        sweep('Enarme',[(j*18,2,46),(j*18,16,62),(j*18,9,84)],4.1,'825445',8)
    with group((-52,-48,0),ry(.795)@rx(-.14),1.26,floor=0):
        sword(O)

def ivy(p,m=I,s=1):
    with group(p,m,s):
        sweep('Ivy',[(0,0,0),(-3,-4,18),(5,1,37),(0,6,54)], [3.3,3.7,2.7,1],'4d621e',7)
        for x,y,z,angle in [(-4,-2,11,-.34),(12,-1,14,.7),(-9,-6,26,-.64),(6,-5,33,.26),(3,1,48,-.21)]:
            with group((x,y,z),ry(-angle)@rx(-.64),rnd(.86,1.17)):
                xy=[(0,-18),(-6,-6),(-13,-9),(-12,0),(-7,5),(0,4),(7,5),(12,0),(13,-9),(6,-6)]
                loops=[[(x*k,d-.087*abs(x),z*k) for x,z in xy] for k,d in [(.2,2),(.95,1.7),(1,0),(.88,-1.7),(.28,-4)]]
                rings('Ivy leaf',loops,pick(green),0,'leaf')
                sweep('Vein',[(0,-2,4),(0,-4.42,0),(0,-3,-6),(0,-.52,-17)],[.39,.76,.57,.15],'94af4b',5,'leaf',1)

def urn():
    disk((0,0,5),33,10,gold,18,1.2,I,'Foot','gold')
    turn('Collar',O,[(9,33),(16,29),(19,27)],gold,18,I,1,'gold')
    o=turn('Funerary urn',O,[(14,26),(23,33),(39,43),(54,48),(66,48),(78,45),(91,34),(98,30),
           (106,30),(106,24),(88,23),(78,33),(61,40),(43,38),(25,23)],'3e6572',18,I,0,'matte')
    trace(o,[(-13,-30,14),(-13,-34,27),(-7,-47,38),(-5,-48,51),(5,-47,60),(6,-47,67),(12,-44,77),(11,-35,86),(15,-30,103)],
          1.11,'102535',direction=-Y)
    disk((0,0,103),36,11,gold,18,1.11,I,'Collar','gold')
    turn('Cover',O,[(108,31),(113,30),(118,21),(120,7)],'44667b',16,I,0,'round')
    finial((0,0,126),12)
    scroll=[(30,89),(37,95),(59,95),(68,82),(65,63),(54,59),(48,63),(48,77),(56,77),(56,71),
            (59,73),(60,82),(55,86),(32,86)]
    for side in [-1,1]:
        badge((0,-1,0),[(x*side,z) for x,z in scroll],13,gold,1.5)
    ivy((22,-32,1),rz(.4)@rx(-.19),.76)

def fleur(p,m=I,s=1,c=gold,k='gold'):
    with group(p,m,s):
        rings('Spear lily',[[polar(i*tau/6,r,z) for i in range(6)] for z,r in [(-18,.3),(-10,4),(0,3.5),(11,8),(17,7),(29,.32)]],c,.36,k)
        for a in [-1,1]:
            sweep('Lily scroll',[(x*a,0,z) for x,z in [(0,-5),(6,4),(13,9),(19,7),(22,1),(21,-3),(19,-5)]],
                  [2,3,4.69,4.28,3.26,1.85,.51],c,7,k,3)
            sweep('Lily return',[(a*3,0,-4),(a*6,0,-10),(a*10,0,-12),(a*13,0,-9)],[1.2,2.5,2.1,.42],c,6,k,2)
        box('Knot',(0,-1,-5),(19,10,5),c,1,I,k)

def candle(p,s=1,lit=True):
    with group(p,I,s):
        turn('Wax',O,[(0,12),(21,12),(26,13),(29,13),(30,11),(29,7),(27,4)],'ffe2a5',16,I,.81,'round')
        for i in range(4):
            a=i*pi/2-.95
            length=rnd(8,17)
            sweep('Drip',[polar(a,r,z) for r,z in [(10,29),(12,26),(12,24),(12,29-length),(12,27-length)]],
                  [2,3,2.7,2.6,.48],'ffe8ae',8,'round',2,axis=Z)
        disk((0,0,31),1.12,9,'4b2c20',7,.2,I,'Wick','matte')
        if lit:
            f=sweep('Candlelight',[(0,0,32),(0,0,36),(.4,0,40),(-1,0,44),(.5,0,50)],
                    [1.33,4.64,3.64,1.71,.25],'ff951f',9,'sun',2,axis=Z)
            sweep('Heart',[(0,-2,33),(0,-3,36),(.21,-2.5,41)],[1.15,2.31,.24],'ffe6a4',8,'ember',2,axis=Z)
            lamps.append((f,40,V((105,50,7))))
        else:
            bulb((0,0,35),(1.79,1.78,4.2),'af622c',n=7,name='Char')

def candelabrum():
    turn('Candlestick',O,[(0,33),(7,32),(14,22),(16,13),(20,16),(25,12),(26,9),(43,8),(60,11),(72,9)],'d99436',8,I,1,'gold',False,pi/8)
    for a in [-1,1]:
        sweep('Branch',[(x*a,0,z) for x,z in [(5,45),(17,41),(31,39),(39,42),(43,52),(43,59)]],
              [7,6,5,5.4,5.84,6.2],'d68d33',8,'gold',3)
    fleur((0,-10,51),s=.72)
    for x,z in [(-43,59),(0,76),(43,59)]:
        turn('Socket',(x,0,z),[(-7,7),(-1,18),(6,18),(6,13),(3,12)],gold,10,I,1,'gold')
        candle((x,0,z+3),1 if x else 1.1)

def paw(p,m=I,s=1):
    with group(p,m,s):
        turn('Leg',O,[(0,10),(9,12),(19,10),(26,16),(32,15)],stone,9,I,1.3,'rock')
        for j in [-1,0,1]:
            box('Toe',(j*8,-11+3*abs(j),7),(9,16,14-2*abs(j)),ash,1.96,rz(.14*j),'rock',.81)

def soul_fire():
    for i in range(4):
        a=i*tau/4+.075
        paw(rz(a)@V((0,-56,0)),rz(a),1.14)
    turn('Brazier',O,[(10,31),(15,49),(34,62),(46,67),(46,53),(25,44),(21,26)],'5a586e',12,I,1.3,'rock')
    for j in range(10):
        t=j*tau/10-pi/2
        pts=[polar(t+.994*a,r).xy for a,r in [(-pi/10,55),(pi/10,55),(pi/10,72),(-pi/10,72)]]
        prism('Dressed rim',(0,0,46),pts,20,pick(['8c849d','918da8','7d7a94']),1.7,I,'rock')
    disk((0,0,25),45,6,'185051',16,.73,I,'Embers','matte')
    shapes=[
        ('159d83',[(0,9,27,11),(4,9,50,21),(11,9,73,14),(-3,9,94,9),(0,9,105,4),(11,9,114,.24)]),
        ('11bf9b',[(-9,0,29,7),(-22,0,53,11),(-26,0,70,8),(-21,0,81,5),(-11,0,87,.27)]),
        ('0ca37d',[(6,0,28,6),(21,0,49,12),(29,0,61,7),(31,0,73,.32)]),
        ('35edc4',[(0,-8,27,12),(-4,-8,51,19),(1,-8,65,17),(17,-8,81,10),(21,-8,94,4),(18,-8,101,.31)]),
        ('a0ffeb',[(0,-22,30,6),(3,-22,49,12),(10,-22,64,7),(11,-22,74,.28)])]
    for j,(c,profile) in enumerate(shapes):
        f=sweep('Wisp',[(x,y,z) for x,y,z,r in profile],[r for x,y,z,r in profile],c,10,'spirit',4,.064,axis=Z)
        if j==3:
            lamps.append((f,102,V((0,103,83))))


def lock(p,s=1):
    with group(p,I,s):
        badge(O,[(-12,13),(12,13),(12,-8),(0,-16),(-12,-8)],6,gold,1.24)
        badge((0,-3.14,0),[(5,5),(4,2),(2,0),(3,-7),(-3,-7),(-2,0),(-4,2),(-5,5),(-3,8),(0,9),(3,8)],1,'432323',.31,F,'matte')

def treasure():
    for h in [8,23,38]:
        for a in [-1,1]:
            box('Plank',(0,a*38,h),(119,10,15),pick(['754237','804a3d','6f4139']),1.32,I,'wood')
            box('End',(a*55,0,h),(10,77,15),'744031',1.32,I,'wood')
    box('Chest bottom',(0,0,5),(112,78,10),'603433',1,I,'wood')
    for a in [-1,1]:
        for b in [-1,1]:
            box('Post',(a*54,b*37,24),(16,16,44),'8f5843',1.41,I,'wood')
            for z in [7,42]:
                trim((a*54,b*37,z),(20,20,15),1.52)
    lock((0,-44,35))
    cushion((0,0,12),105,73,28,'673073')
    with group((0,39,46),rx(-1.97)):
        # 开启的拱盖，包角与木板分别挤出。
        section=[(-82,0),(-82,13),(-69,22),(-12,22),(0,13),(0,0)]
        for x in [-55,55]:
            prism('End cap',(x,0,0),section,9,'704033',1.45,rz(pi/2)@F,'wood')
        for i,((y,z),(v,w)) in enumerate(zip(section,section[1:])):
            m=rx(atan2(w-z,v-y))
            for f in ([.25,.75] if i==2 else [.5]):
                pos=V((0,y+(v-y)*f,z+(w-z)*f))
                d=hypot(w-z,v-y)/ (2 if i==2 else 1)
                box('Lid board',pos,(112,d+1.5,8),'784434' if f!=.75 else '905741',.91,m,'wood')
                for x in [-53,53]:
                    trim(pos+X*x,(17,d+3,12),1.1,m)
        trim((0,-81,9),(22,13,15),1.32)
        box('Lining',(0,-41,12),(99,60,7),'491f4d',2.3)
    for x,y,c in [(-27,6,jade),(-8,-14,'a33bd1')]:
        turn('Gem',(x,y,44),[(-11,6),(0,15),(10,10),(14,1)],c,7,ry(.19)@rx(.4),.4,'gem')
    with group((20,-18,39),rz(-.25)@rx(-1.01),.86):
        turn('Cup',O,[(0,14),(4,14),(8,6),(17,6),(20,9),(23,9),(26,15),(48,22),(49,19),(32,12),(28,6)],'d18a31',16,I,.68,'gold')
        turn('Cup rim',O,[(46,23),(50,23),(50,19),(46,19)],gold,16,I,.49,'gold',True)
        crown_mark((0,-19,36),11,rx(1.84),True,False,light)
    coin((-30,-22,41),10,rx(.65)@ry(.2))
    coin((79,-20,-.5),11)
    coin((82,2,-.5),10)

def regalia():
    block((-35,-3,13),(73,62,26),stone,2.2,I,.94)
    block((-45,3,39),(54,59,28),ash,2.1,rz(-.13),.93)
    boulder((-64,-29,0),13,9,18,.03,'708031',-.11)
    with group((51,-59,9),rz(.17)@ry(-.89)@rx(-.44),.99,floor=0):
        turn('Purple staff',O,[(0,7),(13,9),(17,7),(71,7),(94,10)],plum,10,I,.73,'matte')
        for t,r,h in [(12,10,9),(66,10,9),(85,14,10),(98,19,9)]:
            disk((0,0,t),r,h,gold,10,1.07,I,'Ferrule','gold')
        finial((0,0,0),14,m=rx(pi))
        for i in range(5):
            with group((0,0,97),rz(i*tau/5)):
                badge((0,-1,0),[(9,1),(22,10),(26,31),(21,27),(15,11),(7,6)],10,gold,.27)
        turn('Emerald',(0,0,118),[(-18,9),(-7,22),(10,21),(22,8),(23,1)],jade,7,rz(.13),.32,'gem')
    with group((42,19,33),floor=0):
        bulb(O,(32,32,33),'344289',n=18,style='matte',name='Globus')
        for i in range(4):
            with group(O,rz(i*pi/2)):
                rings('Arc',[[V((x,r*cos(a),r*sin(a))) for r,x in [(31,-4),(34,-4),(34,4),(31,4)]]
                             for a in [j*pi/20 for j in range(11)]],gold,.53,'gold')
        disk(O,34.2,10,gold,20,1,I,'Equator','gold')
        disk((0,0,-22),26,5,gold,16,.86,I,'Band','gold')
        disk((0,0,33),9.4,6,gold,12,.82,I,'Cross foot','gold')
        badge((0,0,48),[(-4,-13),(4,-13),(4,-2),(14,-4),(14,6),(4,4),(6,14),(-6,14),(-4,4),(-14,6),(-14,-4),(-4,-2)],7)

def visage(statue=False):
    # 人面由颧骨、眉山、眼睑、鼻梁、胡须和鬓角的折面构成，原点在鼻根之后。
    c,k,high,shadow=(ash,'rock',pearl,'86737a') if statue else ('d58a2e','gold',gold,'8b4f1d')
    ring=[(-1,-.16),(-.84,-.69),(-.47,-.92),(0,-1),(.47,-.92),(.84,-.69),(1,-.16),(.88,.65),(.5,.96),(-.5,.96),(-.88,.65)]
    def form(name,profile,tone):
        return rings(name,[[(x*w,y*d+dy,z) for x,y in ring] for z,w,d,dy in profile],tone,.68,k)
    form('Visage',[(-39,23,12,-2),(-30,34,16,0),(-8,39,21,0),(8,38,16,0),(28,40,19,0),(43,28,14,2),(49,11,6,1)],c)
    for side in [-1,1]:
        with group((side*18,-16,6),rz(.247*side)@ry(.12*side)):
            bulb((0,-.8,0),(13,4.21,7),shadow,n=10,style=k,name='Orbit')
            bulb((0,-2.1,-1.6),(10.7,2.68,3.3),high,n=9,style=k,name='Eyelid')
            badge((0,-4,8),[(-14,-3),(-10,4),(1,7),(11,4),(16,-3)],10,high,1.23,F,k)
        with group((side*26,1,-7),ry(-.07*side)):
            badge(O,[(side*x,z) for x,z in [(-15,1),(-8,-4),(2,-4),(12,3),(10,-23),(2,-29),(-13,-25)]],31,c,1.13,F,k)
    form('Nose',[(-12,6,5,-26),(-8,7,7,-25),(12,5.7,5,-18),(20,4,4,-16)],high)
    form('Beard',[(-56,12,7,-13),(-50,23,11,-13),(-31,24,13,-14),(-18,16,12,-13)],c)
    for j in [-1,0,1]:
        with group((j*12,-24,-37),ry(-j*.21)):
            badge(O,[(0,-19),(8,-12),(8,16),(-8,16),(-8,-12)],9,high if j==0 else c,1.1,F,k)
    rings('Moustache',[[V((x,y-26,z+h)) for y,h in [(-7,0),(-6,5),(1,7),(7,1),(3,-6),(-5,-5)]]
                         for x,z in [(-27,-36),(-22,-27),(-13,-20),(0,-17),(13,-20),(22,-27),(27,-36)]],high,0,k)
    band=[(-40,21),(-39,43),(-31,33),(-16,35),(0,53),(16,35),(31,33),(39,43),(40,21),(20,24),(0,23),(-20,24)]
    badge((0,-11,0),band,20,high,.4,F,k)
    if not statue:
        badge((0,-22,29),[(0,23),(17,1),(0,-19),(-17,1)],7,light,1.24)
        lozenge((0,-26,30),10.8)
    else:
        for side in [-1,1]:
            with group((side*38,0,1),ry(.22*side)):
                badge(O,[(-9,-28),(10,-36),(8,16),(2,28),(-9,22)],25,ash,2,F,'rock')

def mask():
    for p,d,a in [((-38,2,17),(65,59,34),-.15),((28,20,17),(73,61,34),.08),((10,20,52),(87,56,38),.13)]:
        block(p,d,stone,2.7,rz(a),.92)
    loops=[]
    for i in range(24):
        t=i/23
        offset=4.67*sin(24*t)+1.67*sin(51*t)
        coords=[(17,43),(-4,43),(-16,37),(-22,13),(-32,6),(-55-7*cos(17*t),4)]
        row=[]
        for sign,seq in [(1,coords),(-1,coords[::-1])]:
            for y,z in seq:
                row.append((t*48+12,y+offset*.38*(z>7)-sign,z+offset*.55+1.11*sign))
        loops.append(row)
    rings('Mantle torn',loops,plum,0,'round')
    with group((-7,-20,0),rz(-.07)@rx(-.68),.96,floor=0):
        visage()

