"""墓门、石刻、守墓狮和地宫陈设。"""
from atelier import *
from frostwork import wing
from royal import ivy, coronet, fleur, paw, candle
from bones import skull

def half_round(r):
    return [(r*cos(j*pi/16),r*sin(j*pi/16)) for j in range(17)]

def vault():
    for side in [-1,1]:
        block((side*74,0,16),(36,68,32),stone,2.62,I,.89)
        block((side*72,0,51),(24,55,42),stone,1.94,I,.94)
    arch(0,71,57,86,60)
    for side in [-1,1]:
        top=[(x,z+70) for x,z in half_round(61)[:9]]+[(.73,5),(61,5)]
        badge((0,2,0),[(side*x,z) for x,z in top],40,'37354b' if side>0 else '3e3b51',.96,F,'matte')
        for x,z in [(44,52),(45,71),(21,93)]:
            bulb((side*x,-19,z),(4,3.58,4),'5a5775',n=7,style='metal',name='Rivet')
    crown_mark((0,-20,73),38,F,jewel=True)
    trim((0,-20,34),(85,6,8))
    for x in [-47,-10,10,47]:
        trim((x,-21,34),(6,9,17),1.2)
    block((0,-42,5),(132,47,12),stone,1.27)
    block((0,-34,16),(113,30,11),ash,1.31)

def monument(kind):
    arched=kind=='lily'
    ice=kind!='royal'
    for z,w,d,c in [(7,125,70,stone),(20,102,52,ash)]:
        block((0,0,z),(w,d,15),c,1.61,I,.96)
    if ice:
        scar([(8,-36,1),(8,-34,7),(11,-34,13),(7,-23,14),(5,-12,14)],1.09)
    for side in [-1,1]:
        block((side*43,0,31),(23,46,15),stone,1.68,I,.91)
        block((side*43,0,64),(14,34,61),ash,1.33)
    if arched:
        arch(0,83,37,53,43,5,stone,False)
        shape=[(x,z+83) for x,z in half_round(40)]+[(-40,26),(40,26)]
        fleur((0,-19,66),s=1.12,c='c9b2b8',k='rock')
        frost([(-52,-20,91,12),(-43,-23,111,34),(-32,-23,123,40),(-17,-23,133,42),(1,-20,135,29)],
              [(.065,27,.048),(.22,14,.042),(.56,15,.058)],h=5.1)
    else:
        shape=[(-43,26),(-43,91),(0,126),(43,91),(43,26)]
        for side in [-1,1]:
            arch_side=[(-4,117),(0,136),(43,105),(52,89),(51,82),(39,82),(29,96)]
            badge((0,0,0),[(x*side,z) for x,z in arch_side],45,ash,1.9,F,'rock')
        shield((0,-18,68),29,rx(pi/2))
        if ice:
            for side in [-1,1]:
                wing((side*34,1,86),side,.96,side<0)
            frost([(-24,-22,119,16),(-7,-22,132,26),(3,-24,136,39),(23,-24,120,37),(45,-22,103,38),
                      (51,-22,86,24)],[(.53,14,.043),(.75,18,.04),(.944,24,.045)],h=4.95)
        else:
            ivy((52,-21,1),rz(.45)@ry(-.16),1.25)
    badge(O,shape,30,'776877' if arched else '887987',1.44,F,'rock')

def stele():
    monument('royal')

def frost_lily():
    monument('lily')

def frost_wings():
    monument('wings')

def frost_cross():
    with group((0,0,1),rz(-.34)@ry(.36)):
        shape=[(-16,-7),(16,-7),(16,78),(55,78),(55,104),(16,104),(16,137),(-16,137),(-16,104),(-55,104),(-55,78),(-16,78)]
        badge(O,shape,26,ash,2.13,F,'rock')
        block((0,0,136),(39,31,9),ash,2)
        badge((0,-13,91),[(0,15),(13,0),(0,-15),(-13,0)],1.1,'6f5c74',.4,F,'rock')
        frame((0,-13.5,91),[(0,16),(14,0),(0,-16),(-14,0)],[(0,14),(12,0),(0,-14),(-12,0)],1.43,pearl,F,.3,'rock')
        scar([(-14,-13,0),(-7,-13,22),(-8,-13,29),(-3,-13,36),(-3,-13,46),(8,-13,62),(6,-13,68),(13,-13,72)],1.48)
        scar([(-2,-13,47),(-8,-13,53),(-11,-13,64)],.98)
        frost([(-56,-14,100,13),(-48,-14,105,26),(-24,-14,105,28),(-14,-15,104,16)],
              [(.085,26,.044),(.32,12,.061),(.65,8,.041)],h=5)
        frost([(-18,-16,140,24),(-5,-16,140,26),(9,-15,140,12)],[(.13,15,.065)],h=4,n=16)
    for p,r,h in [((-19,-8,-4),11,14),((18,-6,-4),13,16),((27,13,-4),10,12),((3,8,-4),14,23),((1,-17,-4),6,7)]:
        boulder(p,r,r*.94,h,.3,stone,.18)

def descent():
    # 墓道用实际踏步向里降深。在摆件的底平面以上给最后一级留出空间。
    for a in [-1,1]:
        x=a*64
        for j in range(4):
            y=-60+40*j
            block((x,y,10),(25,40,20),dusk,1.61)
            block((x,y,31),(22,40,26),'756b81',1.28)
            block((x,y,49),(25,40,13),stone,1.42)
        for y in [-65,65]:
            block((x,y,12),(35,39,24),stone,1.77,I,.94)
            block((x,y,36),(29,32,29),dusk,1.44)
            block((x,y,57),(34,36,14),ash,1.48,I,.79)
        skull((x,-82,37),.27,rx(-.18))
    for j in range(8):
        z=23-j*2.61
        block((0,-72+16*j,z/2),(109,16.05,z),('837e95' if j%2 else '9692ab'),1.38)
    block((0,62,3),(112,25,6),'2c3944',.79)
    for x in [-29,29]:
        block((x,71,24),(58,18,47),'574f66',1.3)
        block((x,71,49),(58,24,14),stone,1.51)
    badge((0,60,18),[(-32,-15),(-32,4),(-26,14),(0,18),(26,14),(32,4),(32,-15)],3,'113137',.83,F,'matte')
    for x in [-23,23]:
        block((x,56,16),(5,6,24),'2a4947',.79)
    glow=badge((0,57,11),[(-18,-9),(-18,5),(-8,9),(8,9),(18,5),(18,-9)],3,'14dbab',.8,F,'rune')
    lamps.append((glow,119,V((-53,191,117))))

def altar():
    for x in [-60,60]:
        block((x,0,10),(34,57,20),stone,2,I,.91)
        block((x,0,36),(28,47,34),'857c87',2.3)
        disk((x,0,81),13,7,gold,16,.8,I,'Cup','gold')
        candle((x,0,84),.74,False)
    block((0,0,65),(173,75,26),ash,2.52,I,.985)
    for y in [-1,1]:
        badge((0,38*y,50),[(-31,28),(31,28),(31,-14),(0,-36),(-31,-14)],4,gold,1,F,'gold')
        badge((0,40*y,50),[(-27,28),(27,28),(27,-12),(0,-31),(-27,-12)],3,plum,.72,F,'matte')
        crown_mark((0,42*y,47),15,F if y<0 else rz(pi)@F,True)
    trim((0,0,78),(62,81,4))
    box('Velvet',(0,0,80),(55,82,4),plum,1)
    with group((0,0,83),rz(.14)):
        for z in [0,13]:
            box('Leather',(0,0,z),(46,56,5),'8d5035',1.42)
            for x in [-19,19]:
                for y in [-24,24]:
                    trim((x,y,z),(10,11,6))
        box('Pages',(0,0,6),(43,52,11),'edc790',.95)
        box('Spine',(-21,0,6),(6,55,15),'784644',1.71)
        crown_mark((0,0,16),13,I,True)


def lion():
    block((0,0,10),(97,145,20),ash,2.16,I,.96)
    # 躯干截面从前胸过渡到坐下的后臀。
    rings('Haunch',[[V((cos(a)*w,y,z+sin(a)*h)) for a in [j*tau/10 for j in range(10)]]
                 for y,z,w,h in [(-42,75,23,22),(-31,74,32,33),(-6,65,34,36),(21,59,34,34),(42,50,30,29),(58,48,19,21)]],
                 '8e808a',.85,'rock')
    for side in [-1,1]:
        with group((side*17,-45,19)):
            paw((0,0,1),I,.92)
            sweep('Foreleg',[(0,2,8),(0,4,18),(1,11,35),(0,13,55)],[10.3,10.4,12.5,13.5],stone,8,'rock',2,axis=Z)
        disk((side*29,30,45),24,21,stone,9,2.24,ry(pi/2),'Haunch','rock')
        block((side*27,14,26),(19,51,14),ash,2.02,I,.95)
        for v in [-1,0,1]:
            block((side*27+v*5,-9,26),(5.6,11,12),ash,1.13)
    sweep('Tail',[(1,48,48),(15,57,34),(29,55,29),(40,40,28),(41,23,27)],[5,5.5,5,4,3],stone,8,'rock',3)
    def mane(p,m,w,l):
        with group(p,m):
            rings('Mane',[[V((w*x*r,w*y*r,z*l)) for x,y in [(-1,0),(-.5,-.67),(0,-.81),(.8,-.56),(1,0),(.48,.65),(-.6,.6)]]
                          for z,r in [(-1,.13),(-.71,.76),(-.31,1),(0,.63)]],pick([stone,'a1919c',ash]),.98,'rock')
    mane((0,-44,101),rx(-.08),22,42)
    for side in [-1,1]:
        mane((side*19,-39,102),ry(-side*.25),15,38)
        mane((side*23,-22,111),rx(.47)@ry(-side*.41),17,41)
        mane((side*15,-17,121),rx(.94)@ry(-side*.62),17,42)
        bulb((side*23,-27,112),(9,9,10),stone,n=7,style='rock',name='Ear')
    rings('Lion brow',[[V((cos(a)*w,y+sin(a)*d,z)) for a in [j*tau/10 for j in range(10)]]
                    for z,w,d,y in [(80,13,14,-49),(91,25,21,-44),(108,26,23,-41),(120,21,17,-38),(125,12,14,-36)]],
                    ash,.74,'rock')
    for side in [-1,1]:
        block((side*8,-64,90),(15,20,17),pearl,2.7,ry(.12*side),.88)
        with group((side*13,-60,104),rz(.51*side)@ry(-side*.24)):
            bulb(O,(7.7,3.9,3.7),'584957',n=8,style='rock',name='Eye ridge')
            bulb((0,-2,0),(4,2.72,2.8),ash,n=8,style='rock',name='Eye')
            block((0,-1,5),(19,11,7),'ab9aa2',1.35)
    block((0,-64,103),(13,20,11),ash,1.64,rx(.42),.86)
    badge((0,-75,98),[(-9,4),(9,4),(4,-3),(-4,-3)],7,'726571',1.41,F,'rock')
    coronet((0,-34,119),19,rz(.36),gem=False)

def column():
    block((-39,-4,11),(73,68,22),stone,2.45,rz(.12),.91)
    disk((-39,-4,31),34,21,'90818b',8,1.83,rz(pi/8),'Base','rock')
    def shaft(length):
        rows=[]
        for z,scale in [(0,1),(length*.63,1),(length,1),(length-.41,.68),(length-4,.34)]:
            row=[]
            for j in range(30):
                a=j*tau/30
                d=(1 if j%3 else .866)
                top=8*sin(a+.16)+3.1*cos(3*a)+1.7*sin(6*a)
                row.append(polar(a,24*d*scale,z+(top if z>length*.7 else 0)))
            rows.append(row)
        rings('Broken shaft',rows,ash,.73,'rock')
    with group((-39,-4,39)):
        shaft(58)
    with group((-1,18,0),ry(1.65)@rz(.11),floor=0):
        shaft(72)
    for x,y,z,r in [(-66,-26,0,13),(-58,-17,20,12),(-10,21,33,11)]:
        boulder((x,y,z),r,r*.84,r*1.28,rnd(-.3,.3),pick(['859e3c','788330','64752e']),.13)
    for x,y,r in [(13,-34,13),(38,-28,6)]:
        boulder((x,y,0),r,r*.83,r*1.14,.61,stone,.24)

def fence():
    for x in [-81,81]:
        block((x,0,10),(45,47,20),stone,1.88,I,.8)
        block((x,0,47),(26,31,58),'8e8190',1.36,I,.94)
        block((x,0,80),(34,41,16),ash,1.82,I,.89)
        finial((x,0,96),14)
    for x in [-36,0,36]:
        box('Picket',(x,0,40),(7.7,7.7,80),'3e3c56',.76,I,'metal')
        turn('Pike',(x,0,84),[(-8,5),(0,10),(21,.39)],'635d84',4,I,.37,'metal')
    for h in [21,59]:
        rings('Rail',[[V((x,y,h+dz+offset*(1 if h>30 else .23))) for y,dz in [(-3,-4),(3,-4),(3,4),(-3,4)]]
                      for x,offset in [(-75,6),(-36,-5),(-18,1),(0,4),(18,1),(36,-5),(75,6)]],'4a4564',.68,'metal')
    ivy((-84,-16,13),rz(-.24)@ry(.11),1.16)

