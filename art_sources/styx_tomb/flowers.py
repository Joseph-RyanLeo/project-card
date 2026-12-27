"""花与枝蔓。花瓣用带翻边的厚截面，保留背面花萼和枝梗。"""
from atelier import *
from bones import skull,bone

def frond(p,a,l,w,h,arch,c=None,tilt=0):
    leaf(p,a,l,w,h,arch,c or pick(green),tilt,False,True)

def rose(p,r,m=I,faded=False,bud=False):
    colors=['76283d','943047','963949','ad4256'] if faded else ['bb1631','ce1833','e61e36','fa3041']
    with group(p,m,r):
        bulb((0,0,-.04),(.64,.64,.43),colors[0],n=10,name='Hip')
        for i in range(4):
            a=i*pi/2
            leaf((0,0,-.38),a,.76,.21,.27,.07,'57742c')
        # 每圈起笔与上一圈错开。根部收紧，瓣缘向外卷。
        for j,(count,outer,low,height) in enumerate([(5,1,-.39,.33),(4,.78,-.13,.52),(3,.52,.02,.59),(2,.29,.17,.61)]):
            if bud and j==0:
                continue
            for q in range(count):
                phi=tau*q/count+j*1.61
                rows=[]
                for i in range(9):
                    t=i/8
                    a=phi+tau/count*(t-.5)*1.33
                    k=sin(pi*t)**.58
                    radius=outer*(.69+.32*t+.13*k)
                    peak=height+(.205 if j<2 else .12)*k+.076*cos(phi+1.7*j)
                    if bud:
                        peak+=.35
                    prof=[(.42,0),(.78,.21),(.93,.67),(1,.91),(.995,.99),(.877,1),(.787,.846),(.63,.41),(.33,.13)]
                    rows.append([polar(a,radius*b*(1-.36*z if bud else 1),low+(peak-low)*z*(.81+.19*k)) for b,z in prof])
                rings('Petal scroll',rows,colors[j],0,'round')
        bulb((0,0,.36),(.16,.145,.238),colors[1],n=7,name='Rose heart')

def petal(p,m,s,c):
    with group(p,m,s):
        rings('Fallen petal',[[V((u,y*w,z*w+v)) for y,z in [(-1,.16),(-.86,.22),(-.47,.08),(0,.06),
              (.54,.12),(.84,.24),(1,.17),(.7,-.03),(0,-.16),(-.7,-.03)]]
              for u,w,v in [(0,.11,0),(.3,.44,-.02),(.7,.61,.04),(.95,.51,.15),(1.08,.21,.26)]],c,0,'round')

def rose_skull():
    bone((-73,-6,6),(64,18,8),6,-.3,0)
    skull((-4,-6,35),1.13,rx(-.32),split=True,floor=0,open_top=True)
    for x,y,z in [(-26,-24,70),(21,6,83),(-10,8,95)]:
        sweep('Stem',[(0,5,40),(x*.52,y*.54,56),(x,y,z)],2.7,'506b26',7)
    for x,y,z,a,r in [(8,7,66,.52,45),(-8,7,63,2.92,40),(3,6,65,.11,54),(-1,8,65,2.1,47)]:
        frond((x,y,z),a,r,r*.338,8,14)
    rose((-26,-24,69),29,rz(-.24)@rx(.36))
    rose((23,8,84),28,rz(.21)@rx(.24))
    rose((-10,8,95),16,ry(-.41),bud=True)
    for x,y,a,r in [(47,-46,2.92,22),(27,-62,-.54,18)]:
        with group((x,y,0),floor=0):
            petal(O,rz(a),r,'e82c41')

def blossom(p,r,m=I):
    with group(p,m,r):
        for i in range(5):
            v=rz(i*tau/5)
            bulb(v@V((.54,0,.16)),(.52,.424,.24),'ee2936',v@ry(-.25),9,'round','Petal')
            bulb(v@V((.17,0,.39)),(.14,.13,.13),'ffb721',v,7,'round','Pollen')

def flower_steps():
    block((0,0,13),(126,128,26),stone,2.4,I,.964)
    block((0,31,39),(124,67,27),ash,2.1,I,.965)
    crown_mark((-8,24,54),18,I)
    path=[(-29,-90,2),(-17,-72,4),(1,-68,18),(9,-60,29),(18,-40,28),
          (23,-19,31),(25,-7,36),(26,-4,51),(32,8,55),(31,38,55),(43,52,55)]
    sweep('Rambling vine',path,[2,3,2.6,3,3.1,2.9,2.7,2.8,2.5,2.6,2.4],'587323',8,'round',3)
    sweep('Tendril',[(-22,-82,3),(-7,-81,5),(1,-73,11),(7,-68,21),(11,-59,29)],
          [1.4,2,2,1.9,1.2],'668c2f',7)
    for p,r,a in [((-19,-79,6),14,.32),((10,-58,32),13,.56),((26,-4,49),15,.91),((40,49,57),15,.47)]:
        for side in [-1,1]:
            frond(V(p)-Z*3,-.18 if side>0 else 2.81,27+side*3,9,-2,5)
        blossom(V(p)+V((0,-3,2)),r,rx(a)@rz(rnd(-.4,.4)))

def lily(p,m,s):
    with group(p,m,s):
        bulb((0,0,-3),(5,5,8),'578328',n=7,name='Calyx')
        for i in range(6):
            with group(O,rz(i*tau/6)@rx(rnd(-.13,.13))@ry(rnd(-.07,.08))):
                rows=[]
                for j,(x,z,w) in enumerate([(0,0,1.8),(6,6,5.6),(15,11,8.3),(23,11,9.5),(29,8,8.43),
                                               (32,3,6.7),(31,-1,4.4),(28,-3,2.53),(25,-2,1.05),(24,0,.32)]):
                    a=(-.61,-.42,-.11,.32,.84,1.51,2.0,2.66,3.33,4.15)[j]
                    rows.append([V((x,0,z))+ry(a)@V((0,u*w,v*w)) for u,v in
                                 [(-1,.1),(-.83,.24),(-.3,.17),(0,.28),(.3,.17),(.85,.24),(1,.08),(.66,-.05),(0,-.18),(-.66,-.05)]])
                rings('Petal lily',rows,pick(['e01431','f12332','ff253c']),0,'round')
        for i in range(5):
            a=i*1.29
            r=rnd(9,18)
            p=polar(a,r,rnd(19,28))
            sweep('Filament',[O,polar(a,r*.51,11),p],[.78,1.04,.67],'ffab20',6,'round',3)
            bulb(p,(2.37,2.62,3),'ffbf1f',rz(a),7,'round','Anther')

def lilies():
    for x,y,z,s in [(-34,-9,53,.94),(4,8,83,1.07),(32,-16,43,.95)]:
        sweep('Stem',[(x*.33,-6,0),(x*.8,y,z*.46),(x,y,z-2)], [3.6,3,2.4],'586d1c',8,'round',3)
        lily((x,y,z),rz(.012*x)@rx(.12)@ry(.008*x),s)
    for x,y,a,l,h in [(0,2,0,53,53),(-5,-6,3,53,17),(-9,-1,2.9,45,42),(9,1,.36,49,24),(4,1,.03,26,48)]:
        frond((x,y,2),a,l,6,h,9)
    for x,y,r,h in [(-12,-18,16,17),(-32,-13,8,8),(8,-28,9,6),(22,-10,8,8),(3,-4,10,12)]:
        boulder((x,y,0),r,r*.76,h,rnd(-.5,.5),stone,.18)

def vase():
    with group((0,37,33),F,floor=0):
        turn('Vase',O,[(-23,23),(-14,21),(-8,28),(11,37),(34,36),(48,24),(59,23),(59,19),(45,19),(29,31),(8,30),(0,22)],
             stone,10,I,1.13,'rock')
        turn('Marble rim',O,[(55,24),(58,28),(65,28),(68,25),(68,20),(55,19)],ash,16,I,1,'rock',True)
        disk((0,0,-22),26,8,gold,16,.93,I,'Foot','gold')
    for x,y,z in [(-16,-66,22),(19,-82,23),(-30,-50,17),(32,-61,13)]:
        sweep('Stem',[(0,-16,31),(x*.48,-40,29),(x,y,z)],2.54,'354d1b',8,'round',2)
    for p,a,l,h in [((-6,-42,27),2.97,44,-16),((7,-42,23),-.35,48,-16),((-6,-57,19),-1.87,42,-13),
                      ((8,-29,28),-1.06,46,-4),((-11,-40,23),-2.95,42,2)]:
        frond(p,a,l,11,h,8)
    rose((-19,-66,22),22,rz(-.38)@rx(.9),True)
    rose((19,-82,19),23,rz(.37)@rx(.91),True)
    for x,y,a in [(52,-56,.03),(61,-28,.33)]:
        with group((x,y,0),floor=0):
            petal(O,rz(a),19,'933240')

