"""图 4。皮帐与营地，图 6、7 补充俯视造型。"""
from parts import *
from bones import skull

def hide_tent():
    # 每片兽皮绕径向弯成，两侧加厚，下摆剪出不齐的缺口。
    n = 10
    span = tau/n
    for j in range(n):
        a = -pi/2+j*span
        if j:
            strips = []
            for i in range(7):
                u = a+span*(i/6-.5)*1.025
                k = 2*cos(i*pi/3)
                strips.append([polar(u,r+k,z) for r,z in [(106,1),(96,40),(80,65),(73,63),(89,40),(99,1)]])
            fold('Oxhide wall',strips,pick([blood,'853623','9a3e2c']),1,'hide')
        edge = a+span/2
        sweep('Bent rafter',[polar(edge,r,z) for r,z in [(103,1),(90,47),(73,71),(34,98),(3,114)]],
              [10,9,7,7,6],oak[j%5],9,'wood',2)
        turn('Foot block',polar(edge,102,0),[(0,14),(16,12)],tan,7,I,1.5,'wood')
        pieces = []
        eaves = [0,1,-5,-4,2,3,-1,0]
        for i,t in enumerate([-.528,-.47,-.24,-.17,-.12,.17,.45,.52]):
            u = a+span*t
            k = 4*cos(t*pi)**2+3*(j%2)
            end = eaves[(i+j)%8]+(8 if j==0 else 0)
            pieces.append([polar(u,r+k*f,z+(end if r>=99 else 0))
                          for r,z,f in [(9,118,.1),(38,104,.75),(70,84,1),(101,56,1),
                                        (99,50,1),(67,78,1),(35,97,.75),(8,112,.1)]])
        fold('Scalloped hide',pieces,[red,ruby,'a94632','9c3e2e'][j%4],.99,'hide')
        for r,z in ((48,100),(83,77)):
            stitch(polar(edge-.103,r,z-2),polar(edge+.103,r,z-2),2.15,rope,polar(edge,.6,.74))
        stitch(polar(edge-.06,98,62),polar(edge-.04,102,52),1.94,rope,polar(edge,1,.33))
    trim((0,0,114),17,14,leather,I,'hide')
    trim((0,0,2),95,3,'462421',I,'hide',22)
    timber((-78,8,84),(78,8,84),8.5)
    for a in (-1,1):
        timber((a*83,-39,91),(-a*43,35,106),8.4)
        p = V((a*48,-102,0))
        turn('Gate post',p,[(0,19),(18,16),(26,15)],pick(oak),10,I,1.4,'wood')
        tusk([p+V((a*x,y,z)) for x,y,z in [(0,0,11),(0,-2,34),(-6,-3,57),(-14,-5,71),(-23,-7,81)]],
             [14,14,10,6,1.4],ivory)
        trim(p+Z*19,19,14,iron)
        rivets(p+Z*19,19,8,3.4)
        stone((a*103,19,.31),20,18)
        stone((a*95,49,.43),13,14)
    lash((0,0,119),16,4)
    skull((0,-30,111),rx(-.72),.46)

def totem():
    # 木柱外壁保留劈砍的棱线，眉骨、下颚包住独眼和两枚獠牙。
    turn('Heartwood',O,[(0,35),(63,33),(86,34),(115,29),(147,35),(153,31),(158,18)],'975931',10,I,1.5,'wood')
    for j in range(10):
        a = tau*j/10
        rings('Stripped bark',[[polar(a+t,r+d,z) for t,d in [(-.304,-4),(-.307,1),(-.22,3),(.24,3),(.307,1),(.30,-4)]]
              for z,r in [(.21,34),(43,32),(73,32),(90,31)]],pick(oak),.63,'wood')
    for z,angle,c in ((38,-.18,ruby),(50,.255,red),(62,-.072,ruby)):
        sleeve((0,0,z),38,13,c,ry(angle),'hide',15)
    prism('Gouged mouth',(0,-30,0),[(-32,85),(-27,110),(0,104),(26,110),(32,85)],10,dark,2,F,'wood')
    prism('Jaw',(0,-34,0),[(-38,89),(-32,75),(-14,78),(0,81),(14,78),(32,75),(38,89),(28,94),(0,97),(-28,94)],
          26,'ac693c',3,F,'wood')
    disk((0,-32,127),21,10,'62351e',12,1.6,F,'Eye recess','wood')
    bulb((0,-38,127),(15,8,14),'d89149',I,12,'wood','Single eye')
    trim((0,-46,127),5.2,2.5,'412722',F,'wood')
    for a in (-1,1):
        for y,z,w,h in [(-1,120,16,25),(-9,120,9,15)]:
            box('Carved ear',(38*a,y,z),(w,18 if w==16 else 4,h),tan if w==16 else leather,1.6,ry(a*.033),'wood')
        plank((a*33,-21,88),(a*25,-25,146),15,24,'a36337',2.53)
        plank((a*30,-35,113),(0,-39,109),10,13,'a96836',1.83)
        tusk([(a*22,-41,92),(a*21,-41,102),(a*19,-40,115)],[9,7,1.5],ivory)
        tusk([(a*7,-36,93),(a*7,-36,100)],[3.6,1.2],bone)
        stone((a*37,-17,.31),19,27)
    prism('Scowling brow',(0,-34,0),[(-32,148),(-25,154),(0,151),(25,154),(32,148),(28,139),(0,135),(-28,139)],
          28,'bf7c42',2.6,F,'wood')
    stone((1,-38,.53),19,13)
    stone((14,30,.17),15,14)

def throne():
    box('Seat base',(0,0,14),(145,92,28),'5a4954',5,I,'rock')
    box('Seat plank',(0,-7,32),(103,87,19),antler,5,I,'wood')
    for x in (-39,-19,0,19,39):
        turn('Bone back',(x,34,19),[(0,10),(49,9),(75,12),(82+(x==0)*6,14),(86+(x==0)*6,10)],
             bone,8,rx(-.11),2,'matte')
    for a in (-1,1):
        for j,y in enumerate((-36,30)):
            box('Plinth',(a*64,y,10),(39,42,21),pick(slate),4,I,'rock',.89)
            box('Pillar',(a*64,y,29),(30,33,25),pick(slate),3.4,rz(a*.078),'rock',.86)
        box('Armrest',(64*a,-5,48),(37,99,24),'8e7b87',5,I,'rock')
        tusk([(x*a,32,z) for x,z in [(65,39),(68,69),(64,99),(51,124),(29,145)]],[22,18,14,9,2.4])
        trim((a*65,32,52),21,11,antler,I,'matte',9)
        tusk([(a*23,38,81),(a*24,36,107),(a*18,34,126)],[10,12,5])
    # 一整张兽皮，从椅背往下折到座面，再从座面参差垂下。
    seams = []
    for j,x in enumerate((-45,-40,-34,-30,-26,-17,-11,-5,0,11,15,21,26,32,36,43)):
        f = 1.9*cos(.29*x)
        bottom = [23,14,21,25,24,19,6,2,3,8,17,12,15,23,25,19][j]
        top = 98+4*sin(x*.23)-.005*x*x
        profile = [(33+f,top),(28+f,80),(23,56),(13,46+f),(-32,46+f),(-51,44+f),(-56+f,38),(-57+f,bottom)]
        seams.append([V((x,y,z)) for y,z in profile]+[V((x,y+5,z-5)) for y,z in profile[::-1]])
    fold('Bear pelt',seams,leather,1.6)

def roast():
    for x in (-86,86):
        stone((x,0,0),26,22)
        timber((x,0,14),(x,0,73),12,tip=.88)
        for a in (-1,1):
            timber((x,0,60),(x+a*17,a*15,99-3*a),10,tip=.86)
        bindings((x,0,51),11.6,3.45)
    timber((-105,0,77),(105,0,77),6.24)
    start = len(W.parts)
    m = ry(pi/2)
    turn('Fire roasted shank',O,[(0,21),(9,28),(24,30),(44,28),(60,17),(68,10)],'923729',12,m,0,'round')
    trim((-1,0,0),21,12,'fa976f',m,'hide')
    trim((-7,0,0),15,1.3,blood,m,'hide')
    bone_shaft((62,0,0),(80,0,0),8.85,(False,True),.1)
    for x,r in [(24,29.4),(39,28.3)]:
        for d in (-1,1):
            ring = [V((x+r*cos(a)*.48*d,r*cos(a),r*sin(a))) for a in [tau*j/14 for j in range(15)]]
            sweep('Basted seam',ring,.49,blood,6,'hide',1)
    move(start,(-33,0,78),rz(-.14))
    for j in range(10):
        a = tau*j/10
        stone(polar(a,39),13,12+rnd(0,4))
    for j in range(6):
        a = tau*j/6+.12
        timber(polar(a,34,10),polar(a,5,23),7,'814425')
    trim((0,0,9),31,6,'ff6405',I,'flare')
    flames((1,0,11),.92)

def stew():
    turn('Iron belly',O,[(0,31),(8,43),(23,56),(44,63),(55,62),(75,54),(87,56),(88,48),
                        (73,47),(55,50),(34,45),(18,34)],'655a66',18,I,1.45,'metal')
    sleeve((0,0,84),59,15,'796d77',I,'metal',20)
    for a in (0,pi):
        m = rz(a+.78 if a==pi else a-.58)
        center = m@V((69,0,62))
        hoop(center,14,4.4,silver,m@ry(pi/2)@rx(.15),12)
        box('Bail lug',m@V((61,0,73)),(19,21,14),iron,3.8,m,'metal')
        stud(m@V((66,0,74)),4.8,m@ry(pi/2))
    for j in range(4):
        stone(polar(j*pi/2+.86,52),20,25)
    trim((0,0,75),49,9,'dc8009',I,'glass',24)
    for x,y,r,c in [(-19,4,14,'ee6d09'),(4,-17,12,'ffce6a'),(13,25,8,'ef8b0d')]:
        box('Diced vegetables',(x,y,79),(1.44*r,1.5*r,1.25*r),c,3.23,rx(rnd(-.35,.61))@ry(.39)@rz(.57),'hide')
    for j in range(11):
        a = j*tau/11
        bulb(polar(a,31+rnd(-7,5),79),(5,5,3.1),pick(['84a321','91a61b','fbb722','fac334']),n=7,style='glass',name='Simmer')
    a = -1.04
    sweep('Spill',[polar(a,r,z) for r,z in [(40,79),(47,87),(51,91),(59,91),(61,86),(61,75)]],
          [5,6,7,5,3,2.5],'f8a60a',8,'glass',2)
    bulb(polar(a,61,74),(3.5,3.5,4.6),'feb013',name='Drop',style='glass')
    # 木勺柄上的穿绳孔有真实的内壁。
    start = len(W.parts)
    timber((0,0,0),(0,0,58),7,tan,tip=1.15)
    rings('Ladle eye',[[V((r*cos(a),y,r*sin(a)+66)) for a in [tau*j/14 for j in range(14)]]
                        for r,y in [(4,-6),(10,-6),(10,6),(4,6)]],tan,1,'wood',True)
    bulb((0,0,-4),(12,7,16),tan,name='Ladle')
    move(start,(18,9,65),ry(.49))

def barricade():
    for j,(x,z,r,a) in enumerate([(-93,84,12,-.07),(-63,118,16,.13),(-29,92,13,.15),
                                   (3,109,15,.05),(33,89,11,-.038),(62,108,15,.06)]):
        start = len(W.parts)
        turn('Split post',O,[(0,r*1.06),(z-24,r)],pick(oak),8,I,1.34,'wood')
        loops = [[polar(tau*i/8,w,h+dz*cos(tau*i/8*3))+X*dx for i in range(8)]
                 for h,w,dz,dx in [(z-27,r,3,0),(z-21,r,3,0),(z,r*.084,0,3)]]
        rings('Pale cut',loops,'e7ae72',.71,'wood')
        move(start,(x,0,0),ry(a))
        lift(start)
    wood((-7,-12,52),(192,17,19))
    for x in (-62,65):
        k = len(W.parts)
        plank((x*1.23,43,2),(x,2,66),19,18)
        lift(k)
        bindings((x+4,-5,52),17,3.65,cross=True)
    panel = [(-44,63),(43,63),(43,35),(39,32),(44,30),(47,6),(29,12),(21,6),(4,10),
             (-19,0),(-25,11),(-43,5),(-39,23),(-43,26)]
    prism('Claw banner',(0,-24,0),panel,9,red,1.24,F,'hide')
    for j in (-1,0,1):
        xy = [(x+j*13,z-j*3) for x,z in [(-11,18),(-4,32),(-3,31),(1,40),(18,53),(12,43),(13,43),(3,33),(2,33)]]
        prism('Claw mark',(0,-28.66,0),xy,1.32,ivory,.22,F,'matte')
    for s in (-1,1):
        stud((s*36,-30,56),4.3)

def war_club():
    stone((-59,1,0),41,44,34)
    start = len(W.parts)
    m = ry(pi/2)
    timber((-50,0,0),(91,0,0),15,tip=.69)
    trim((88,0,0),16,14,tan,m,'wood',10,1.5)
    for j,x in enumerate((35,47,59,71)):
        strap((x,0,0),14.2,14,ruby if j%2 else red,ry(1.33+j*.16))
    turn('Ironwood',O,[(-83,27),(-77,34),(-44,37),(7,32),(17,25),(22,19)],'834725',12,m,1.5,'wood')
    for j in range(12):
        a = tau*j/12
        loops = [[m@polar(a+u*pi/12,r+d,x) for u,d in [(-1,-5),(-.97,1),(-.72,4),(.72,4),(.97,1),(1,-5)]]
                 for x,r in [(-80,28),(-70,32),(-41,34),(0,30),(15,24)]]
        rings('Oak stave',loops,pick(oak),.96,'wood')
    for x,r in [(-60,41),(-4,37)]:
        trim((x,0,0),r,22,iron,m,'metal',16,1.4)
        for j in range(6):
            a = tau*j/6
            turn('Hammered spike',m@polar(a,r-2,x),[(0,10),(3,9),(15,1.75)],silver,5,m@rz(a)@ry(pi/2),.78,'metal')
    turn('Spike cap',(-80,0,0),[(0,20),(9,18),(29,2)],silver,6,ry(-pi/2),1.5,'metal')
    move(start,(-6,-1,56),ry(.57))
    lift(start)

def war_drum():
    turn('Drum shell',O,[(11,49),(26,56),(58,63),(69,60)],dark,16,I,1.32,'wood')
    for j in range(12):
        a = tau*j/12
        rings('Scallop',[[polar(a+t,r,z) for t,r,z in [(-.28,57+d,23),(0,62+d,7+(j%2)*6),(.28,57+d,23),
              (.275,62+d,66),(0,63+d,67),(-.275,62+d,66)]] for d in (-1.6,2.8)],pick([ruby,'b04a34',red]),.87,'hide')
    turn('Drum hide',O,[(57,59),(62,65),(70,65),(76,61),(77,55)],bone,28,I,1.25,'hide')
    for j in range(4):
        a = j*pi/2-pi/2
        turn('Drum leg',polar(a,77,1),[(0,14),(36,11),(68,10)],pick(oak),8,rz(a)@ry(-.16),1.36,'wood')
        bindings(polar(a,70,42),12,3.3)
    for j in range(8):
        a = j*tau/8
        for s in (-1,1):
            sweep('Lacing',[polar(a-s*.146,58,64),polar(a-s*.126,67,68),polar(a-s*.073,68,60),
                           polar(a+s*.43,66,26),polar(a+s*.49,62,23),polar(a+s*.52,55,20)],2.79,rope,7,'rope',1)
    # 两条向内卷的红色螺旋
    for offset in (0,pi):
        rings('Spiral',[[polar(offset+t*4.52,r,z) for r,z in [(4+40*t,76.75),(4+40*t,77.4),
                        (5+40*t+12*sin(t*pi),77.4),(5+40*t+12*sin(t*pi),76.75)]]
              for t in [i/28 for i in range(29)]],ruby,0,'hide')
    for p,q in [((-4,34,85),(48,7,82)),((23,38,85),(66,11,80))]:
        timber(p,q,3.9,ivory,9)
        bulb(p,(9,9,9),ivory,name='Bone mallet')
        bulb(q,(6,6,6),bone,name='Bone knob')


def loot_crate():
    wood((0,0,6),(140,89,11),dark)
    for s in (-1,1):
        for z in (17,40,63):
            wood((0,44*s,z),(134,9,22.87),b=2)
            wood((65*s,0,z),(9,86,22.87),b=2)
        for b in (-1,1):
            wood((s*64,b*44,42.2),(18,17,83),b=1.98)
            for z in (12,67):
                box('Steel shoe',(64*s,b*44,z),(21,22,23),'8f8189',2.3,I,'metal')
                if z>20:
                    stud((s*64,b*55,z),4.4,rx(-b*pi/2),iron)
                    stud((s*75,b*44,z),4.4,ry(s*pi/2),iron)
        plank((-53,-48*s,12),(51,-48*s,57),16,10)
    box('Leather packing',(0,0,39),(118,82,56),'713a26',5.2,I,'hide')
    # 头盔面甲的空隙可透见盔内暗层。
    start = len(W.parts)
    turn('Salet',O,[(0,24),(32,27),(44,26),(56,18),(62,7)],silver,15,I,1.25,'metal')
    trim((0,0,31),27.5,21,'342634',I,'hide',18)
    for j in range(10):
        a = -pi/2+(j-4.5)*.28
        box('Visor',polar(a,27,31),(5,4,25),silver,1.3,rz(a),'metal')
    for z in (20,43):
        trim((0,0,z),29,5,'988c9a',I,'metal',18)
    sweep('Helmet ridge',[(0,29,36),(0,21,55),(0,0,63),(0,-21,55),(0,-28,36)],[4,4,4,4,5],silver,7,'metal',2)
    move(start,(-34,11,51),rz(-.45)@ry(-.22)@rx(-.27))
    start = len(W.parts)
    turn('Chalice',O,[(0,16),(5,18),(10,7),(24,6),(31,17),(55,23),(56,19),(39,14),(33,8)],gold,14,I,.82,'gold')
    for j in range(6):
        a = tau*j/6
        gem(polar(a,20,43),8,5,'bf2c13',4,rz(a)@ry(pi/2-.21))
    move(start,(31,11,53),ry(.28)@rx(-.18))
    for x,y,z in [(-31,-24,70),(0,-19,70),(31,-23,70),(2,18,70)]:
        for j in range(3 if x==31 else 2):
            coin((x,y,z+j*7),13)
    lift(0)
    for p in [(0,-75,3.9),(31,-78,3.9)]:
        k = len(W.parts)
        coin(p,15)
        lift(k)
