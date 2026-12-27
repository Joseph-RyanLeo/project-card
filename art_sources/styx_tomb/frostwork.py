"""冻结的器物与守护雕像。"""
from atelier import *

def hourglass():
    with group((0,0,38),rx(-pi/2)):
        for side in [-1,1]:
            with group((0,0,side*60),rx(pi if side<0 else 0)):
                disk(O,46,13,gold,8,1.6,rz(pi/8),'Octagon','gold')
                disk((0,0,6),39,4,'844d34',8,.74,rz(pi/8),'Wood inset','matte')
                crown_mark((0,0,9),16,I if side<0 else rz(pi))
                disk((0,0,-6),30,4,bronze,16,.75,I,'Bezel','gold')
        for j in range(4):
            a=pi/4+j*pi/2
            x,y,_=polar(a,38)
            turn('Post',(x,y,0),[(-56,6.4),(-47,6),(-42,4.8),(42,4.8),(47,6),(56,6.4)],gold,12,I,.7,'gold')
            for z in [-46,46,-6,6]:
                disk((x,y,z),7.2,5,gold,12,.85,I,'Ferrule','gold')
        turn('Glass waist',O,[(-54,21),(-51,24),(-44,26),(-31,26),(-22,24),(-14,17),(-5,8),(-2,5.7),(2,5.7),
                (5,8),(14,17),(22,24),(31,26),(44,26),(51,24),(54,21)],'c0e6ff',22,I,0,'shell')
        turn('Sapphire sand',O,[(-52,20),(-47,23),(-41,24),(-33,23),(-30,21),(-28,9),(-26,1.4),
                 (0,1.15),(6,3),(14,14),(22,21),(31,23),(35,22),(36,13),(35,2)],'5bb4fa',20,I,0,'round')
    frost([(-39,54,56,10),(-20,51,78,20),(0,51,80,21),(22,51,76,19),(39,54,54,12)],[(.08,11,.041),(.73,10,.06)],h=4)
    frost([(-41,-67,55,12),(-25,-68,71,18),(-18,-69,81,21),(-3,-69,81,14),(10,-69,80,9)],
          [(.18,14,.045),(.53,9,.06)],h=4.2)
    frost([(-24,-67,14,6),(-14,-69,12,5),(9,-69,11,5),(17,-68,14,4)],
          [(.32,8,.062),(.79,9,.055)],h=2.66,n=22)

def wing(p,side,s=1,frozen=False):
    with group(p,I,s):
        for a,b,w,thick,c in [
            ((9,3,1),(27,6,-51),14,8,'786b89'),((23,6,14),(55,10,-58),16,8,stone),
            ((17,1,23),(64,3,-32),16,9,'a091aa'),((14,-3,27),(61,-2,-3),15,10,'ac9cb5'),
            ((17,-5,27),(22,-8,-11),11,8,stone)]:
            start=V(a)
            end=V(b)
            v=end-start
            axis=V((-v.z,0,v.x)).normalized()
            rows=[]
            for t,r in [(0,.32),(.19,.82),(.47,1),(.74,.77),(.93,.38),(1,.067)]:
                center=start.lerp(end,t)+axis*5*sin(pi*t)
                row=[]
                for u,d in [(-1,.13),(-.79,-.65),(-.16,-1),(.68,-.86),(1,-.18),(.86,.67),(.08,1),(-.68,.75)]:
                    q=center+axis*w*r*u+Y*d*thick*(.1+.9*r)
                    row.append((q.x*side,q.y,q.z))
                rows.append(row)
            rings('Pinion',rows,c,.65,'rock')
        if frozen:
            frost([(side*11,-10,24,12),(side*25,-13,28,19),(side*44,-12,22,20),(side*56,-10,12,13),(side*64,-8,1,7)],
                  [(.33,8,.06),(.72,15,.04),(.95,23,.056)],h=4.6)

def angel():
    # 外袍的纵褶沿裙摆扩散。
    rows=[]
    for z,r,offset in [(0,51,0),(12,48,0),(29,35,2),(51,29,3),(73,34,2),(84,30,0),(99,14,1)]:
        rows.append([polar(t,r*(1+.098*cos(8*t+.01*z)),z)+V((0,offset,0)) for t in [j*tau/40 for j in range(40)]])
    rings('Mantle stone',rows,'8d7f9b',.92,'rock')
    for side in [-1,1]:
        wing((side*15,6,91),side,1.05,side>0)
        a=V((side*23,-14,72))
        b=V((side*31,-31,43))
        sweep('Habit',[a,(side*27,-26,69),b],[15,14,1.66],stone,8,'rock',1,axis=Z)
        sweep('Forearm',[a,(side*19,-28,68),(side*7,-39,71)],[10,11,6],stone,9,'rock',2)
        bulb((side*5,-39,75),(5,8,12),ash,ry(-side*.33),9,'round','Palm')
        for j in range(3):
            sweep('Fingers',[(side*(7-j),-43+j*2,73),(side*(5-j),-45+j*1.8,80),(side*1.8,-40+j*2,86)],
                  [2.5,2.38,1.09],'ab9cac',6,'round',2)
    crown_mark((0,-31,44),13.5,F)
    # 兜帽有内衬、深腔和向外翻起的前檐。
    xy=[(0,30),(18,23),(29,9),(32,-7),(22,-18),(0,-24),(-22,-18),(-32,-7),(-29,9),(-18,23)]
    def hood(row,name,c,k):
        return rings(name,[[(x*r,y,98+h*r+z) for x,h in xy] for y,r,z in row],c,1.32,k)
    hood([(21,.42,-2),(13,.79,0),(-6,1,4),(-23,1.02,4),(-39,1.07,-1),(-39,.89,-1),(-24,.82,2),(-5,.62,3)],'Cowl','a494b1','rock')
    hood([(-5,.71,1),(-30,.89,-1),(-32,.62,1)],'Hood shadow','2c233b','matte')
    frost([(-15,-20,124,20),(-4,-29,132,37),(14,-29,128,37),(28,-28,115,31),(34,-29,99,27),
           (39,-27,97,20)],[(.63,8,.066),(.93,27,.043)],h=4.8)

def frozen_pool():
    for i in range(5):
        a=-pi/2+i*tau/5
        with group(polar(a,64),rz(a)):
            block((0,0,15),(29,31,26),stone,1.66,I,.75)
            trim((0,0,4),(32,34,8),1.6)
    turn('Pool',O,[(21,58),(28,74),(43,79),(45,80),(45,60),(37,53)],dusk,10,I,1.2,'rock',False,pi/10)
    disk((0,0,30),82,7,gold,10,1.12,rz(pi/10),'Gold band','gold')
    for i in range(10):
        a=pi/10+i*tau/10
        pts=[polar(a+t,r).xy for t,r in [(0,65),(0,81),(tau/10,81),(tau/10,65)]]
        prism('Coping',(0,0,44),pts,20,pick(['988ba9','a093ad','968aa8']),1.44,I,'rock')
    disk((0,0,42),67,7,'2b7597',10,.42,rz(pi/10),'Deep water','gem')
    outer=[polar(pi/10+i*tau/10,66).xy for i in range(10)]
    a=(-4,5)
    b=(7,-18)
    c=(11,22)
    d=(-26,-16)
    for path in [[a,c,outer[2],outer[3],outer[4],outer[5],d],[d,outer[5],outer[6],b,a],
                 [b,outer[6],outer[7],outer[8],(29,-22)],[a,b,(29,-22),outer[8],outer[9],outer[0],c],[c,outer[0],outer[1],outer[2]]]:
        center=sum((V(v) for v in path),V((0,0)))/len(path)
        coords=[center.lerp(V(v),.944) for v in path]
        prism('Floe',(0,0,46),coords,5,pick(['5dc4d9','4ebed7','5acde4']),.78,I,'gem')
        prism('Frozen film',(0,0,48.58),coords,1.29,'92dafa',.46,I,'shell')
    frost([(-56,-60,51,12),(-33,-72,54,19),(-18,-75,54,18),(11,-78,54,21),(28,-75,54,15)],
          [(.07,15,.051),(.26,24,.041),(.51,13,.034),(.73,33,.048),(.92,16,.037)],h=4.8,n=42)
    boulder((58,-63,0),9,11,10,.51,'93b6e0',-.22)

