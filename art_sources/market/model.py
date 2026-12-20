"""商队货栈。仅新开的工厂后台进程运行，以厘米造型，输出米制静态棋子。"""
import sys
from pathlib import Path
from math import sqrt,sin,cos,pi,tau,atan2
src=Path(__file__).resolve().parent
sys.path[:0]=[str(src),str(src.parent/'woodland')]
import market_catalog as pack
import build as W
from build import (V,M,I,Z,rx,ry,rz,polar,box,turn,bulb,disk,rings,prism,sweep,beam,
                   leaf,hoop,pick,rnd,boulder)
F=rx(pi/2)
gold='f3a734'
brass='bb7127'
pale='ffd563'
iron='645967'
silver='ada4a6'
dark='4d2c24'
oak=['995536','a05d39','b16a42','9b5a37','a56139']
hide='814333'
cream='f6d49c'
twine='cb8b49'
wine='a92e3e'
violet='7b3d90'
blue='3d4a98'
lamps=[]
def rgb(c):return V(tuple(bytes.fromhex(c)))
def tint(o,k,p,t,n,c,j):
    if k=='wood':c*=.98+.036*cos(p.x*.33+p.y*.41+p.z*.04)
    if k in ('metal','gold'):c+=V((19,16,14))*max(0,n.z)
    if k=='shell':
        c=rgb('8398ca')*(.7+.46*t)
    if k=='glass':
        if o.name.startswith('Elixir'):
            c=rgb({'ruby':'ec0023','amethyst':'bd00e6','lime':'87ff00','tide':'0279ff','sun':'ffb000'}[W.parent.name[7:]])
        if o.name.startswith('Meniscus'):
            c=rgb({'ruby':'ec2c2a','amethyst':'bd45ec','lime':'a4ee24','tide':'3491de','sun':'ffcd1e'}[W.parent.name[7:]])
        if o.name.startswith(('Crystal edge','Glaze')):c=rgb('fffaff')
        c=c*(.89+t*.24)
        c=c.lerp(rgb('eefaff'),.09*max(0,n.z)**3)
    if k=='gem':c=c*(.79+t*.42)
    if o.name.startswith('Heraldry'):c*=.86
    if k=='rope':c*=.93+.12*t
    if k=='sun':c=rgb('ffc542').lerp(rgb('fff3ab'),t)
    for center,r in lamps:
        v=center-p
        c+=V((207,94,10))*max(0,1-v.length/r)**2*(.51+.71*max(0,n.dot(v.normalized())))
    return c
def facet(k,c,n,b):
    c*=1+(.34 if k=='gem' else .11)*(.55*n.z-.92*n.x-.21*n.y)
    if b:c=c.lerp(rgb('fff6b3' if k=='gold' else 'f9e6ff'),.38)
    return c
pack.tint=tint
pack.facet=facet
def make(i):
    W.setup(i,pack.code(i))
    lamps.clear()
    W.mats.update(gold=W.mat('Merchant gold',.265,.57,.55),glass=W.mat('Enamel glass',.16,.58,.04),
        gem=W.mat('Cut jewel',.19,.59,.21),flare=W.mat('Firelight',.78,.05,fire=(1,.085,.004)),
        sun=W.mat('Lamplight',.64,.1,fire=(1,.46,.03)))
    shell=W.mat('Clear glass',.118,.68,.08)
    shell.surface_render_method='BLENDED'
    shell.use_backface_culling=True
    shader=next(n for n in shell.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
    shader.inputs['Alpha'].default_value=.155
    W.mats['shell']=shell
    globals()[pack.items[i-1][0]]()
    W.finish(i,pack)
def move(start,p=(0,0,0),m=I,s=1):
    for obj,_,_ in W.parts[start:]:
        obj.location=V(p)*.01+m@obj.location*s
        obj.data.transform(m.to_4x4())
        for v in obj.data.vertices:v.co*=s
def wood(p,d,c=None,b=1.6,m=I):
    return box('Hewn oak',p,d,c or pick(oak),b,m,'wood')
def gbox(p,d,b=1.2,m=I,c=gold):return box('Gilt trim',p,d,c,b,m,'gold')
def stud(p,r=4,m=F,c=silver,k='metal'):
    turn('Rivet',p,[(-r*.41,r*.98),(r*.27,r),(r*.66,r*.69)],c,8,m,r*.12,k)
def band(p,r,h,c=iron,k='metal',m=I,n=18):
    turn('Band',p,[(-h*.5,r*.83),(-h*.5,r),(h*.5,r),(h*.5,r*.83)],c,n,m,min(.85,h*.14,r*.045),k,True)
def gem(p,r,h,c='b447e4',n=6,m=I,phase=0):
    turn('Cut stone',p,[(-h*.21,r*.82),(0,r),(h*.7,r*.59),(h,r*.045)],c,n,m,.34,'gem',False,phase)
def cord(pts,r,c=twine,sub=2):
    return sweep('Cord',pts,r,c,8,'rope',sub)
def braid(p,r,t,m=I,loops=1,pitch=0,n=48):
    # 两股扭绳，封闭环或螺旋卷
    for j in [0,1]:
        sections=[]
        for i in range(round(n*loops)+int(bool(pitch))):
            a=tau*i/n
            b=pi*j+a*round(.95*r/t)
            sections.append([V(p)+m@polar(a,r+t*(.39*cos(b)+.69*cos(v)),pitch*i/n+t*(.39*sin(b)+.69*sin(v))) for v in [tau*q/7 for q in range(7)]])
        rings('Twisted fibre',sections,[twine,'e4ac5e'][j],0,'rope',not pitch)
def motif(p,m,s,c=pale,k='matte'):
    for path in [[(-.22,-.22),(.25,-.22),(.25,.25),(-.58,.25),(-.58,-.62),(.66,-.62),(.66,.65),(-1,.65),(-1,-1),(.05,-1)],[(.05,-1),(.05,-1.36)],[(.01,.65),(.01,1.05)]]:
        for a,b in zip(path,path[1:]):
            u=V((a[0],a[1],0))*s
            v=V((b[0],b[1],0))*s
            box('Woven spiral',V(p)+m@((u+v)/2+Z*(.21 if a[0]==b[0] else 0)),((u-v).length+.13*s,.145*s,.98),c,.21,m@rz(atan2((u-v).y,(u-v).x)),k)
def treasury():
    # 弧盖由独立木板及包边组合
    box('Chest core',(0,0,41),(150,110,75),'242248',3)
    for j in range(4):
        box('Indigo boards',(0,0,15+j*18),(153,113,17.8),pick([blue,'393d81','444d92']),1.3,I,'wood')
    for j in range(10):
        a=(j+.5)*pi/10
        box('Lacquered lid',(0,54*cos(a),78+54*sin(a)),(150,17.15,9),pick([blue,'454a8c','353f84']),1.05,rx(a-pi/2),'wood')
    def arch(x,w,outer,inner,c,k):
        rings('Arched binding',[[V((x+side*w/2,r*cos(a),77+r*sin(a))) for side,r in [(-1,inner),(1,inner),(1,outer),(-1,outer)]] for a in [j*pi/16 for j in range(17)]],c,1,k)
    for a in (-1,1):
        arch(a*71,12,54,1.5,blue,'wood')
        for b in (-1,1):
            gbox((a*62,b*51,41),(17,14,71))
            gbox((a*66,b*51,13),(24,22,24),2)
            stud((a*66,b*62,13),4,rx(-b*pi/2),pale,'gold')
            stud((a*78,b*51,13),4,ry(a*pi/2),gold,'gold')
        arch(a*62,19,63,52,gold,'gold')
        for j in (1,3,5,7):
            t=pi*j/8
            gbox((a*62,63*cos(t),77+63*sin(t)),(6,6,4),.6,rx(t-pi/2)@rz(.785),pale)
    for z in (9,73):
        gbox((0,0,z),(159,120,16 if z==9 else 21),2)
        for a in (-1,1):stud((a*63,-61,z),5,F,silver if z>10 else pale,'metal' if z>10 else 'gold')
    arch(0,25,63,53,'843f43','matte')
    gbox((0,-56,106),(33,33,12),1.9,rx(1.08)@rz(.785))
    gem((0,-61,109),15,9,'ae3ce2',4,rx(1.08))
    disk((0,-64,63),21,11,brass,12,1.2,F,'Lock','gold')
    disk((0,-69,63),19,8,gold,12,1,F,'Lock','gold')
    gbox((0,-66,46),(32,13,16))
    disk((0,-73,64),7,2,'2b1720',12,.3,F,'Keyhole','matte')
    prism('Keyhole',(0,-73,62),[(-4,0),(4,0),(6,-14),(-6,-14)],2,'2b1720',.3,F,'matte')

def flask(i):
    # 透明壳包裹独立的彩液，留出瓶肩和瓶塞下方的空气。
    profiles=[
      [(0,26),(5,33),(13,41),(29,45),(39,44),(47,41),(57,33),(66,17),(74,15),(84,15)],
      [(0,28),(6,32),(67,33),(75,33),(85,16),(97,16)],
      [(0,43),(7,48),(47,49),(55,48),(65,18),(77,18)],
      [(0,24),(6,33),(16,40),(28,43),(39,42),(50,37),(63,18),(75,17)],
      [(0,15),(3,18),(58,18),(69,18),(76,14),(83,14)]]
    prof=profiles[i]
    color=['ce152a','9f27b7','74c615','1468d1','ffbf0d'][i]
    n=[24,4,4,24,14][i]
    lip=[5,3,3,5,2][i]
    phase=pi/n
    turn('Flint glass',(0,0,0),prof,'9baacd',n,I,.74,'shell',False,phase)
    z,r=prof[lip]
    level=z-[1,8,6,2,6][i]
    liquid=[(a+1.8,b*.88) for a,b in prof[:lip] if a+5<level]+[(level,r*.89)]
    turn('Elixir',(0,0,0),liquid,color,n,I,.75,'glass',False,phase)
    disk((0,0,level),r*.88,1.5,['ff6876','dc6afc','b5ff52','79caff','ffe866'][i],n,.52,rz(phase),'Meniscus','glass')
    # 瓶底与液面做一圈窄亮边，斜看时仍能读出透明的瓶壁。
    turn('Glass foot',(0,0,0),[(.35,prof[0][1]*.88),(.35,prof[0][1]),(2.8,prof[0][1]*1.02),(2.8,prof[0][1]*.88)],['ef9670','c470ff','aaff4e','61b6ff','ffcc45'][i],n,I,.25,'glass',True,phase)
    if n==4:
        for j in range(4):
            a=phase+j*pi/2
            sweep('Crystal edge',[polar(a,r*.977,z) for z,r in prof[1:]],.65,'dfcfff',6,'glass',1)
    z,r=prof[-1]
    disk((0,0,z-5),r*.68,18,'76503c',12,.65,I,'Plug','wood')
    metal=i in [0,4]
    disk((0,0,z),r+4,10,gold if metal else silver,16,1,I,'Collar','gold' if metal else 'metal')
    turn('Cork',(0,0,z),[(3,r*.68),(17,r*.82),(20,r*.96),(24,r*.94)],'ba7542',11,I,.7,'wood')
    disk((0,0,z+24),r*.82,1,'e2a267',11,.22,I,'Cork top','wood')
    for a in (1.5,3.6,5.4):
        p=polar(a,r*.78,z+24.45)
        sweep('Notch',[p,polar(a+.05,r*.53,z+24.6)],[.76,.16],'74432a',5,'wood',1)
    if i==0:disk((0,0,4),32,9,gold,20,1,I,'Foot','gold')
    if i==3:
        for a in [-.72,.72]:
            braid((0,0,32),43,3.35,ry(a),n=68)
        braid((0,0,65),21,3.3)
    if n>4:
        for a,b in [(-1.06,1.0 if i==4 else 2.6),(-2.54,.85)]:
            path=[polar(a,r*.999,z) for z,r in prof[max(0,lip-2):lip+3]]
            sweep('Glaze',path,[.2,b*.38,b,b*.75,.18],'ffeed2',6,'glass',1)
    else:
        for a in [0,-pi/2]:
            sweep('Glaze',[polar(a,r*.706,z) for z,r in prof[1:4]],[.08,.27,1.95],'fff9ed',6,'glass',1)
def ruby():flask(0)
def amethyst():flask(1)
def lime():flask(2)
def tide():flask(3)
def sun():flask(4)


def crate_frame(kind):
    # 四面独立拼板和榫框
    for side in range(4):
        a=rz(side*pi/2)
        for j in [-1,0,1]:
            wood(a@V((j*32,-46,57)),(31.7,8,89),m=a)
        wood(a@V((-48,-48,57)),(17,17,106),m=a)
        for z in (10,104):wood(a@V((0,-49,z)),(109,16,17),m=a)
        if kind<3:
            wood(a@V((0,-53,57)),(108,10,15),'ae693f',1.3,a@ry((1 if (side+kind)%2==1 else -1)*.76))
        for z in (12,102):
            if kind<3:
                box('Corner shoe',a@V((-46,-46,z)),(27,27,26),silver,2.1,a,'metal')
                for v,m in [((-46,-60,z),F),((-60,-46,z),ry(-pi/2)),((-46,-46,z+13),I)]:
                    stud(a@V(v),4.1,a@m,iron)
            else:
                stud(a@V((-48,-57,z)),2.5,a@F,brass)
                wood(a@V((-48,-48,8 if z==12 else 105)),(17,17,11),b=.8)
    for z in (5,105):
        for j in (-1.5,-.5,.5,1.5):wood((0,20*j,z),(87,19.9,10),b=.9)
def freight():crate_frame(1)
def crate():crate_frame(2)
def parcel():crate_frame(3)

def tub(p,open_top=False):
    first=len(W.parts)
    profile=[(1,42),(12,45),(44,51),(66,51),(96,45),(108,42)] if not open_top else [(0,39),(86,50)]
    for i in range(14):
        a=tau*i/14
        loops=[]
        for z,r in profile:
            loops.append([polar(a+j*pi/14,r+d,z) for j,d in [(-.98,-7),(-.98,0),(0,.8),(.98,0),(.98,-7)]])
        rings('Stave',loops,pick(oak),0,'wood')
    disk((0,0,6),40,8,dark,16,1,I,'Base','wood')
    if not open_top:
        disk((0,0,98),37,7,'82432c',20,1,I,'Oak lid','wood')
        for j in (-16,0,16):
            wood((0,j,101),(60 if j else 70,15.7,4),b=.65)
        band((0,0,103),38,8,dark,'wood')
    for z,r in ([(14,45),(69,52)] if open_top else [(18,50),(90,50)]):
        direction=1 if open_top or z<50 else -1
        turn('Ironbound',(0,0,z),[(-8,r-2*direction), (8,r+2*direction),(8,r-6+2*direction),(-8,r-6-2*direction)],iron if z<50 else '958c94',18,I,0,'metal',True)
        for j in range(10):
            a=tau*j/10
            stud(polar(a,r-.2,z),3,rz(a+pi/2)@F,silver)
    if open_top:
        for x in (-1,1):
            box('Hinge',(49*x,0,69),(8,19,27),iron,2,I,'metal')
            stud((55*x,0,69),6,ry(x*pi/2))
        sweep('Bail',[(54*cos(a),-54*sin(a),68-32*sin(a)) for a in [pi*j/20 for j in range(21)]],3,silver,8,'metal',1)
        sweep('Grip',[(54*cos(a),-54*sin(a),68-32*sin(a)) for a in [pi*j/20 for j in range(8,13)]],5,iron,9,'metal',1)
    move(first,p)
def bucket():tub((0,0,0),True)
def barrels():
    tub((-50,0,0))
    tub((50,7,0))
    tub((0,0,100))
def stock():
    wood((0,0,7),(149,101,12),dark)
    for a in range(4):
        m=rz(a*pi/2)
        l,d=(144,46) if a%2==0 else (92,69)
        for j in range(5):wood(m@V(((j-2)*l/5,-d,36)),(l/5-.35,9,61),m=m)
        for z in [12,67]:
            wood(m@V((0,-d-2,z)),(l+6,15,13),m=m)
    for a in (-1,1):
        for b in (-1,1):
            for z in (12,67):
                box('Shoe',(a*68,b*47,z),(22,22,20),silver,1.6,I,'metal')
                stud((a*68,b*58,z),3.4,rx(-b*pi/2),iron)
                stud((a*79,b*47,z),3.4,ry(a*pi/2),iron)
    start=len(W.parts)
    for j in range(5):wood((0,0,12+j*17),(139,10,16.9))
    for a in [-1,1]:
        wood((a*68,-4,48),(12,19,98))
        wood((0,-4,48+a*41),(145,19,14))
        box('Corner',(a*68,-4,89),(16,20,16),silver,1,I,'metal')
    box('Latch',(0,-5,99),(32,16,8),iron,1,I,'metal')
    move(start,(0,42,71),rx(-.38))
    wood((0,0,44),(126,70,19),dark)
    wood((0,-44,72),(138,14,13))
    braid((-42,-12,55),18,5,loops=4,pitch=9,n=30)
    for j in range(3):
        m=ry(.2+.18*j)
        p=V((j*18-14,16,45))
        disk(p+m@Z*33,7,68,pick([hide,iron,silver]),10,1,m)
        gbox(p+m@Z*67,(16,16,9),1,m)
    box('Caddy',(20,-17,71),(51,29,33),silver,2,ry(.12),'metal',1.12)
    disk((21,-16,93),9,29,'f05016',7,1,I,'Pigment','glass')
    pennant((6,-60,78),50,47,wine,27)
def pennant(p,w,h,c,fold=0):
    def panel(x,z):return V(p)+V((x*w,.17*cos(x*11),-h*z))
    for a,b,k in [(.5,1,gold),(.441,.84,c)]:
        loops=[]
        for j in range(-6,7):
            x=j*a/6
            tip=b+(.12 if fold else -.20)*abs(j/6)
            ridge=panel(x,0)
            if k==c:ridge+=V((0,-1.1,1.2))
            points=[ridge+V((0,y,z)) for y,z in [(fold,0),(3,0),(0,-4),(0,-h*tip)]] if fold else [ridge,ridge+V((0,0,-h*tip))]
            loops.append(points+[u+V((0,2,-1)) for u in reversed(points)])
        rings('Velvet',loops,k,0)
def purse(x,s,patch):
    start=len(W.parts)
    loops=[]
    for z,r in [(0,37),(6,49),(19,55),(38,55),(60,49),(90,30),(102,18),(113,21),(131,32),(139,34),(138,28),(116,13),(108,10)]:
        loops.append([polar(a,r*(1+.095*cos(a*6)*min(1,(z/100)**3)),z+max(0,z-107)*.13*cos(5*a)) for a in [tau*j/30 for j in range(30)]])
    rings('Sackcloth',loops,'c79764',0,'round')
    braid((0,0,106),23,7)
    for j in (0,1):
        cord([(12,-13,108),(19,-22,101),(28+j*6,-26,92),(31+j*9,-33,74-10*j)],[5,6,5,4])
        bulb((31+j*9,-33,74-10*j),(5,5,6),twine)
    for a in (3.5,4.2,4.83,5.36):
        sweep('Fold',[polar(a,r,z) for z,r in [(78,37),(92,29),(103,17)]],[.3,3,4],'ab764b',7)
    if patch:
        box('Patch',(-6,-53,42),(29,5,29),hide,2,F@rz(.7)@rx(pi/2))
        for j in range(4):
            a=j*pi/2+.7
            for side in [-1,1]:
                v=V((-6,-56,42))+ry(a)@V((14,0,side*5))
                sweep('Stitch',[v+ry(a)@V((u,dy,0)) for u,dy in [(-4,2),(0,-1),(5,3)]],1.15,cream,6)
    move(start,(x,0,0),I,s)
def sacks():
    purse(-31,1,True)
    purse(48,.57,False)
def coins():
    for x,y,n,r in [(-49,-4,3,21),(-23,32,5,22),(24,21,3,21),(0,-38,1,22),(51,-19,1,15),(69,29,1,14)]:
        for j in range(n):
            z=(j+.5)*11.85
            disk((x,y,z),r,12,gold,14,.72,I,'Coin','gold')
        hoop((x,y,z+6),r*.79,1.1,pale)
        prism('Mint mark',(x,y,z+6),[(r*f*cos(a),r*f*sin(a)) for a,f in [(i*pi/4,.49 if i%2==0 else .19) for i in range(8)]],2,pale,.3,rz(.3),'gold')
def bullion():
    for x,z in ((-26,0),(26,0),(0,31)):
        box('Gold bar',(x,0,z+16),(52,88,32),gold,2.4,rz(-.31),'gold',.71)
def mortar():
    turn('Bowl',(0,0,0),[(0,29),(5,35),(11,34),(15,28),(22,39),(39,49),(55,52),(61,51),(62,40),(55,37),(34,25),(27,10)],'857981',18,I,1,'rock')
    m=ry(.69)
    turn('Pestle',(3,0,39),[(-6,15),(6,17),(28,11),(73,10),(76,14),(89,14),(93,10)],'aca09a',12,m,1,'rock')
    for i in range(7):
        leaf((-14,0,42),1.1+i*.57,32,10,25+i%3*12,10,pick(['62912a','76a327','8bac31']))
    for a in (2.7,3.6):leaf((-29,-32,.25),a,39,11,1,6,'74a331')
def quartz():
    for j in range(10):
        a=tau*j/10
        boulder(polar(a,37),18,16,18+8*(j%3),a,pick(['786781','574962','70576c']))
    for x,y,r,h,m in [(0,4,25,98,.18),(-30,1,15,59,-.16),(30,6,15,58,.42)]:
        turn('Amethyst',(x,y,6),[(0,r*.8),(h*.66,r),(h,1)],'ae49e2',5,ry(m),.7,'gem')
def book(p,c,s=1,tilt=0,rich=False):
    start=len(W.parts)
    for j in range(5):
        box('Page block',(4,0,10+j*5),(94,123,5.2),pick([cream,'deb17f','f0c88f']),.68)
    for z in (4,36):
        box('Binding',(0,0,z),(111,135,8),c,2)
        for x in [-1,1]:
            for y in [-1,1]:
                if rich:gbox((46*x,58*y,z),(21,21,9))
    rings('Spine',[[V((x,y,20+z)) for x,z in [(-49,20),(-60,18),(-67,10),(-67,-10),(-60,-18),(-49,-20)]] for y in (-67,67)],c,1.3)
    if rich:
        box('Leather inset',(1,0,40),(81,109,4),'73374d',1.1)
        gbox((0,0,43),(29,29,4),1.2,rz(.785))
        gem((0,0,45),13,4,'bc56e1',4)
        prism('Ribbon',(-9,-78,17),[(-10,20),(-10,-19),(0,-10),(10,-19),(10,20)],2,'ca3038',.55,rx(.35),'matte')
    for y in [-45,45]:
        box('Spine band',(-61,y,20),(17,7,38),gold,1,I,'gold')
    move(start,p,rz(tilt),s)
def tome():book((0,0,0),'733249',rich=True)



def charms(shape):
    # 静态玩具陈列件。平面轮廓与凸脊、圆钝镶边分别上色。
    wrap=['405096','704134','b3393c','723a29','4471ab'][shape]
    length=[53,48,78,90,99][shape]
    disk((0,-length/2,0),9,length+5,wrap if shape<3 else '9b5836',12,1,F,'Inlay','matte')
    for j in range(4):
        y=-8-10*j if shape!=3 else -length+12+j*10
        disk((0,y,0),10.5,9.8,wrap,10,.75,F@rx(.08)@ry(.1),'Binding','matte')
    for y in [-length,-2]:
        disk((0,y,0),12,12,gold if shape!=2 else silver,12,.98,F,'End', 'gold' if shape!=2 else 'metal')
    if shape in (0,1,4):
        if shape!=4:
            w=36 if shape==0 else 24
            prism('Wings',(0,0,0),[(-w,10),(-w+13,6),(w-13,6),(w,10),(w,-4),(w-14,-6),(-w+14,-6),(-w,-4)],15,gold,1.4,I,'gold')
        else:disk((0,7,0),14,12,gold,10,1,F,'Cuff','gold')
        if shape==0:
            gbox((0,1,7),(20,20,10),1,rz(.785))
            gem((0,1,13),11,5,'b147dd',4)
        profile=[[(4,13),(27,16),(95,16),(129,1.3)],[(4,10),(24,14),(45,11),(73,1.4)],[(11,8),(27,22),(72,1.1)]][[0,1,4].index(shape)]
        rings('Silver kite',[[V((x*r,y,z*min(7,r*.65))) for x,z in [(-1,0),(-.68,.64),(0,1),(.68,.64),(1,0),(.69,-.65),(0,-1),(-.69,-.65)]] for y,r in profile],'d0c5ce',.63,'metal')
        if shape==0:sweep('Flute',[(0,21,7),(0,37,7),(0,88,7)],[.1,1,.13],iron,6,'metal')
    if shape==2:
        for a in (-1,1):
            profile=[(0,21),(13,18),(29,20),(48,32),(57,44),(64,33),(69,20),(71,1.5)]
            rings('Moon',[[V((a*x,h*y+17,z*min(h*.7,(72-x)*.49,9))) for y,z in [(-1,0),(-.69,.9),(0,1),(.69,.9),(1,0),(.69,-.9),(0,-1),(-.69,-.9)]] for x,h in profile],'aa9da6',.56,'metal')
        disk((0,16,0),15,41,iron,10,1.2,F)
        stud((0,15,14),5,I)
        disk((0,40,0),10,9,gold,10,1,F,'Cap','gold')
    if shape==3:
        bulb((0,32,0),(37,37,37),'746773',I,14,'metal')
        for j in range(13):
            z=(j-6)/6.7
            d=polar(j*2.4,sqrt(1-z*z),z)
            if d.y<-.85:continue
            turn('Stud',(V((0,32,0))+d*32),[(0,9),(6,9),(20,2)],silver,7,d.to_track_quat('Z','Y').to_matrix(),.71,'metal')
    move(0,m=rz(-[.695,.51,.47,.49,.62][shape])@rx([.67,.65,.87,.7,.68][shape]))
def oath():charms(0)
def swift():charms(1)
def moon():charms(2)
def meteor():charms(3)
def spire():charms(4)
def lion():
    outline=[(0,-94),(30,-68),(56,-27),(64,8),(67,63),(0,86),(-67,63),(-64,8),(-56,-27),(-30,-68)]
    prism('Royal blue',(0,0,0),outline,14,blue,3,I,'wood')
    rings('Escutcheon',[[V((x*s,y*s,z)) for x,y in outline] for z,s in [(-8,1.01),(9,1.01),(11,.83),(-8,.83)]],gold,1.5,'gold',True)
    for x,y in outline[::2]+[outline[5]]:
        stud((.91*x,.91*y,10),5,I,pale,'gold')
    crest=[(-25,-43),(-37,-29),(-36,-16),(-28,-4),(-5,8),(-20,6),(-32,11),(-26,14),(-14,13),(-7,18),(-14,27),(-32,24),(-37,33),(-18,40),(-16,46),(1,46),(12,56),(13,44),(30,48),(22,35),(40,33),(26,23),(39,13),(24,12),(32,-6),(18,1),(15,-17),(4,-9),(-1,-26),(-6,-18),(-21,-27)]
    prism('Heraldry',(0,0,8),crest,3,gold,.49,I,'gold')
    disk((-10,39,9.8),2.8,1,blue,6,.22,I,'Enamel','matte')
    move(0,m=rx(.72))
def plumage(p,m,h=104,tip=False):
    disk(V(p)+m@Z*h*.5,3.3,h,'b77748',8,.4,m,'Shaft','wood')
    for a in [0,pi/2,pi,pi*1.5]:
        rot=m@rz(a)
        prism('Plume',V(p)+m@Z*(h-5),[(1,-3),(12,-12),(12,-36),(1,-30)],2,cream,.45,rot@F,'matte')
        sweep('Etch',[V(p)+rot@V((x,-1,z+h)) for x,z in [(1,-20),(11,-27)]],.55,'945b3d',5,'wood',1)
    if tip:turn('Cap',p,[(-17,2),(-4,7),(2,6)],silver,7,m,.55,'metal')
def case():
    turn('Leather',(0,0,0),[(0,26),(93,33),(113,35),(113,30),(80,25),(72,17)],hide,16,I,1,'matte')
    for z,r in [(8,29),(61,34),(108,37)]:
        band((0,0,z),r,14 if z==61 else 10,'9c5938','matte')
        for a in range(6):
            t=a*pi/3
            stud(polar(t,r,z),3,rz(t+pi/2)@F,gold,'gold')
    for a in (-1,1):
        gbox((11*a,-33,61),(3,4,25),.65)
        gbox((0,-33,61+11*a),(23,4,3),.65)
    gbox((7,-35,61),(12,3,3),.48)
    for i in range(6):
        a=tau*i/6
        plumage(polar(a,12,69),rz(a)@ry(.25),88+6*(i%3))
    move(0,m=ry(.31)@rx(-.39))
def flight():
    for i in range(4):
        plumage(polar(i*pi*.5,5.4),ry(.204*(i-1.5))@rx(-.11*i),135+5*(i%2),True)
    for z in (6,17,28):band((0,0,z),13+z*.14,11.65,twine,'rope',I,10)
    move(0,m=rz(-.83)@rx(-1.13))
def helm():
    disk((0,0,42),43,78,'251f2c',22,2,I,'Inset','matte')
    turn('Dome',(0,0,0),[(58,49),(70,50),(88,43),(102,29),(108,14)],silver,20,I,1.1,'metal')
    for s in [-1,1]:
        rings('Gilt sweep',[[V((s*x,r*cos(t),60+r*sin(t))) for x,r in [(13,47),(21,47),(21,51),(13,51)]] for t in [i*pi/14 for i in range(15)]],gold,.6,'gold')
    prism('Crest',(0,0,0),[(-47,72),(-39,113),(-28,123),(16,121),(39,105),(43,73)],21,blue,3,rz(pi/2)@F,'wood')
    rings('Cheeks',[[polar(a-pi/2,r,z) for a in [f+(tau-2*f)*i/22 for i in range(23)]] for z,r,f in [(0,54,.39),(9,53,.39),(34,49,.42),(40,49,.83),(65,49,.84),(65,44,.84),(40,44,.83),(34,44,.42),(9,44,.39),(0,44,.39)]], '948991',1.1,'metal',True)
    band((0,0,65),52,12,gold,'gold',I,24)
    for s in (-1,1):
        sweep('Cheek edge',[polar(s*a-pi/2,r,z) for a,r,z in [(.39,54,1),(.42,49,33),(.81,49,40),(.84,49,61)]],2.4,silver,7,'metal',1)
    prism('Brow',(0,-52,53),[(-6,-40),(6,-40),(6,4),(16,13),(0,34),(-16,13),(-6,4)],10,gold,1.5,F,'gold')
def signet():
    turn('Band',(0,0,39),[(-10,38),(-7,42),(7,42),(10,38),(10,29),(6,27),(-6,27),(-10,29)],gold,26,F,.7,'gold',True)
    disk((0,0,76),32,14,gold,6,1,I,'Setting','gold')
    turn('Ruby',(0,0,83),[(-1,27),(4,27),(15,16)],'de143d',6,I,.72,'gem')
    move(0,(0,0,0),rx(.21))



def carpet():
    box('Pile',(0,0,5),(272,266,10),'a02f3f',3)
    for side in [-1,1]:
        for j in range(22):
            p=V((side*135,j*12-126,5))
            for k in [-1,1]:
                sweep('Fringe',[p,p+V((14*side,k*1.7,0)),p+V((side*rnd(20,32),k*3+rnd(-1,1),-1))],[4,3.2,2.2],pick(['de9444','ffbc5c','f5ae50']),6)
        box('Binding',(side*130,0,9),(11,268,5),'fabe53',1)
        for m in [I,rz(pi/2)]:
            box('Stripe',m@V((side*108,0,10+(0 if m==I else .28))),(5,220,1.5),'e99939',.32,m)
    for j in range(4):
        m=rz(j*pi/2)
        prism('Arrow weave',m@V((80,80,10)),[(-18,9),(9,9),(9,-18),(-1,-6),(-1,-1),(-6,-1)],1.6,'f9b754',.3,m,'matte')
    motif((12,10,10),I,64,'ffbd54')
def coil(p,r,h,m,c,thick,twists=1.5):
    loops=[]
    for i in range(round(twists*30)+1):
        a=tau*i/30
        radius=r-(twists-i/30)*thick*1.29
        loops.append([V(p)+m@polar(a,radius+q*thick,z*h/2) for q,z in [(-.5,-1),(.5,-1),(.5,1),(-.5,1)]])
    rings('Rolled edge',loops,c,0,'matte')
def roll():
    coil((0,0,41),36,196,F,violet,10,2.08)
    for y in [-70,70]:band((0,y,41),39,12,'e29346','matte',F,32)
    for a,b,c,d in [(-1.1,-46,1.06,-46),(1.06,-46,1.06,42),(1.06,42,-.73,42),(-.73,42,-.73,-13),(-.73,-13,.36,-13),(.36,-13,.36,12),(-.55,-46,-.55,-68)]:
        steps=max(1,round(abs(a-c)*12))
        pts=[]
        for j in range(steps+1):
            t=j/steps
            u=a+(c-a)*t
            r=38.8-u*2.15
            pts.append((r*sin(u),b+(d-b)*t,41+r*cos(u)))
        sweep('Trim',pts,3.9,'e89344',7,'matte',1)
def pelt(bear):
    c,d,t,s=['854e37','643629','975a3b','bd7341'] if bear else ['e2c2a6','bd9780','f2d9b6','f4dab3']
    # 四肢与背部用一体起伏轮廓，齿形边缘交替长短。
    side=[(0,-148),(45,-138),(67,-159),(89,-171),(86,-153),(118,-171),(113,-150),(131,-144),(110,-116),(84,-83),(93,-81),(77,-57),(88,-59),(72,-28),(79,-27),(75,13),(91,55),(110,79),(133,105),(118,104),(121,129),(98,126),(91,148),(64,126),(39,145),(25,140),(12,163),(0,170)]
    outline=side+[(-x,y+rnd(-1.2,1.2)) for x,y in reversed(side[1:-1])]
    rings('Fleece',[[V((x*k,y*k,z+f*(sin(x*.19+y*.14)*2+cos(y*.14)*1.7))) for x,y in outline] for k,z,f in [(.91,0,0),(1,5,.43),(.97,10,1),(.81,19,1),(.47,24,.8),(.24,25,.2)]],c,0,'round')
    for side in [-1,1]:
        for x,y,l in [(12,76,119),(21,142,96),(29,13,113),(14,-63,65),(43,89,79),(55,-32,88)]:
            rings('Fur lock',[[V((side*(x+u*x*.42)+w*cos(v),y-u*l,z+.14*w*sin(v)-.0005*(y-u*l)**2)) for v in [tau*i/10 for i in range(10)]] for u,w,z in [(0,4,19),(.33,20,25),(.63,17,25),(1,1,25)]],pick([c,d,d]),0,'round')
    bulb((0,-150,28),(46,54,30),c,I,14)
    for side in [-1,1]:
        if bear:
            bulb((side*33,-135,46),(15,10,17),t)
            bulb((side*33,-141,49),(10,8,10),d)
        else:
            prism('Ear',(side*30,-141,47),[(-14,0),(14,0),(8*side,29)],12,t,2,rx(.95),'matte')
            prism('Ear lining',(side*31,-147,50),[(-8,0),(8,0),(5*side,17)],4,d,1,rx(.95),'matte')
        for k in [-1,1]:
            sweep('Cross stitch',[(side*19+j*7,-178+j*k*7,50+j*(2.9*k-side*2)) for j in [-1,0,1]],2.7,'3c2322',6)
    bulb((0,-189,28),(20,36,18),s,rx(.42),12)
    bulb((0,-219,21),(12,10,8),'38232a',I,9)
    for side in [-1,1]:
        sweep('Muzzle',[(0,-225,21),(0,-225,13),(side*11,-215,11)],1.32,'472826',6)
def snow():pelt(False)
def umber():pelt(True)
def chart():
    sheet=[(-89,-99),(-57,-99),(-51,-87),(-50,-99),(5,-99),(10,-91),(13,-99),(73,-99),(90,-100),(90,102),(23,102),(20,89),(15,101),(-46,101),(-48,95),(-55,99),(-89,99)]
    prism('Parchment',(0,0,3),sheet,6,cream,1.1,I,'matte')
    for side in (-1,1):
        coil((side*88,0,17),16,206,F@ry(pi if side==1 else 0),'edb778',4.4,1.8)
    for path in [[(-59,60),(-2,60),(-2,40),(31,40),(31,5),(-24,5),(-24,-42),(12,-42),(12,-73)], [(-41,72),(-41,37),(-20,37),(-20,60)], [(-61,5),(-44,5),(-44,-61),(-6,-61)], [(-58,22),(-12,22),(-12,0)], [(16,74),(49,74),(49,31),(63,31)], [(18,40),(18,22)], [(52,10),(52,-13),(24,-13),(24,-25)], [(-4,3),(-4,-22),(6,-22)]]:
        for (x,y),(u,v) in zip(path,path[1:]):
            box('Trail',((x+u)/2,(y+v)/2,6+(.32 if x==u else 0)),(abs(u-x)+5,abs(v-y)+5,.95),'ac7545',.14)
    for a in [-1,1]:box('Treasure',(39,-54,6+.18*a),(36,8,1.4),'c53020',.29,rz(a*pi/4))
def scrolls(red):
    for a in [-1,1]:
        coil((a*20,0,22),21,190 if a==-1 else 167,F,'f2c793',5,2.36)
    for y in [-6,6]:
        rings('Twine',[[V((cos(a)*x,y+w,sin(a)*z+22)) for a in [tau*i/24 for i in range(24)]] for w,x,z in [(-6,41,25),(-6,49,36),(6,49,36),(6,41,25)]],'a05d37',1,'matte',True)
    if red:
        disk((-6,0,58),23,9,'bf2925',13,1.4,I,'Wax','matte')
        turn('Wax lip',(-6,0,62),[(0,15),(3,16),(3,19),(-1,21)],'e94130',16,I,0,'matte',True)
        prism('Stamp',(-6,0,62),[(-9,2),(-3,5),(0,11),(3,5),(9,2),(4,-2),(4,-9),(-4,-9),(-4,-2)],1.3,'811c21',.26,I,'matte')
    else:
        for side in (-1,1):cord([(0,0,55),(-25,-9,54),(-44,-14,43),(-52,-25+19*side,29)],4,'8b4925')
    move(0,m=rx(.32))
def seal():scrolls(True)
def notes():scrolls(False)



def counter():
    for x in (-102,102):
        for y in (-48,48):
            wood((x,y,55),(30,32,102),m=ry(-x*.001))
            for z in (12,80):wood((x,y,z),(40,40,19))
            stud((x,y*1.56,106),8,rx(-pi*y/96))
    for x in [-1,1]:wood((x*105,0,81),(23,110,22),dark)
    for y in [-1,1]:wood((0,y*48,81),(212,18,20),dark)
    for j in range(5):wood((0,(j-2)*29.6,106),(258,29.4,23),b=2.25)
    pennant((6,-78,120),108,85,violet,150)
    motif((10,-79.18,82),F,24,'ffc35d')
    book((72,6,117),'883a33',.58,-.18)
    book((66,7,140),'363f81',.52,.089)
    for x,y in [(43,-31),(28,-51),(29,-19)]:
        disk((x,y,122),12,7,gold,14,.75,I,'Coin','gold')
        hoop((x,y,125),9,1,pale)
    turn('Inkwell',(0,-19,121),[(0,17),(11,16),(17,8),(23,9),(23,4),(16,4)],iron,9,I,.6,'metal')
    sweep('Quill',[(0,-19,137),(6,-19,166),(39,-19,202)],1.27,cream,6)
    prism('Feather',(6,-19,156),[(-2,-6),(-7,12),(-5,25),(-1,20),(-2,31),(6,42),(21,55),(35,60),(34,49),(25,42),(34,45),(29,33),(18,28),(27,29),(17,13),(11,10),(5,2)],4,'f4e4c4',.56,F,'matte')
    sweep('Spine',[(5,-21,156),(8,-21,176),(24,-21,200),(38,-21,214)],1.15,'996849',6)
    x=-81
    turn('Balance',(x,0,117),[(0,24),(8,24),(12,13),(19,11),(26,5),(68,5),(70,8),(79,4)],gold,14,I,.7,'gold')
    gbox((x,0,182),(69,7,7))
    for side in [-1,1]:
        a=x+side*31
        stud((a,-4,182),5,F,pale,'gold')
        turn('Pan',(a,0,141),[(0,6),(9,19),(11,19),(6,7)],gold,14,I,.35,'gold')
        for j in range(3):sweep('Chain',[(a,0,183),V((a,0,151))+polar(j*tau/3,17)],1.1,pale,5,'gold',1)
def stool():
    for i in range(3):
        a=tau*i/3-pi/2
        wood(polar(a,33,39),(24,24,81),m=rz(a)@ry(-.22))
    for lo,hi in [(-.999,-.34),(-.334,.334),(.34,.999)]:
        profile=[]
        for side in [1,-1]:
            for j in range(9):
                x=lo+(hi-lo)*j/8 if side==1 else hi-(hi-lo)*j/8
                profile.append((x*52,side*52*sqrt(1-x*x)))
        prism('Seat',(0,0,86),profile,25,pick(oak),1,I,'wood')
def hawser():
    braid((0,11,9),39,9,I,3.02,16,44)
    path=[(39,10,57),(29,-20,53),(10,-37,33),(3,-53,10),(1,-80,9)]
    cord(path,9)
    for j in range(6):
        p=polar(tau*j/6,6)
        cord([(3+p.x,-72,9+p.y),(1+p.x*1.3,-83,9+p.y),(p.x*1.9,-96,9+p.y)],3.4,twine)
    band((1,-76,9),11,7,twine,'rope',F)
def lamp(p,fancy=False):
    start=len(W.parts)
    k='gold' if fancy else 'metal'
    c=gold if fancy else '807074'
    sides=6 if fancy else 4
    a=pi/sides
    def shape(name,profile,tone,kind):
        turn(name,(0,0,0),profile,tone,sides,I,1,kind,False,a)
    shape('Bottom',[(0,6),(19,25),(25,26)] if fancy else [(0,47),(19,47),(22,38)],c,k)
    shape('Light',[(18,20 if fancy else 35),(71,30 if fancy else 35)],'ffd254','sun')
    r=34 if fancy else 48
    shape('Canopy',[(68,r),(76,r),(94,14),(105,13)],c,k)
    for j in range(sides):
        u=tau*j/sides
        sweep('Frame',[polar(u+a,22 if fancy else 36,16),polar(u+a,31 if fancy else 36,72)],3.1,c,6,k,1)
        for z in [11,73]:
            if not fancy or z>60:stud(polar(u,r*cos(a),z),3.6,rz(pi/2+u)@F,pale if fancy else silver,k)
    hoop((0,0,118),16,3.8,c,F)
    move(start,p,I,.67 if fancy else 1)
def lantern():lamp((0,0,0))
def hook():
    wood((-41,0,78),(23,23,150))
    for z,h in [(12,24),(147,15)]:gbox((-41,0,z),(32,32,h),2,I,brass)
    path=[(-45,109),(5,155),(16,158),(29,156),(39,148),(42,138),(40,127),(32,123),(31,133),(28,140),(23,143),(14,144),(6,141),(-45,90)]
    rings('Crook',[[V((x,y,z)) for (x,z),y in [(p,-8),(p,8),(q,8),(q,-8)]] for p,q in zip(path[:7],reversed(path[7:]))],'aa6033',0,'wood')
    lamp((30,0,43),True)
    hoop((32,0,124),8,3,gold,ry(pi/2))
def flame(p,s,hot=False):
    sweep('Glow',[V(p)+V((x,0,z))*s for x,z in [(0,0),(2,9),(0,18),(-5,28),(0,40)]],[v*s for v in [7,12,9,5,.6]],'ffb538' if hot else 'ff4b0a',9,'sun' if hot else 'flare',3,axis=Z)
    lamps.append((V(p),s*70))
def wax():
    disk((0,0,8),56,16,'66545c',12,2,I,'Dish','rock')
    for x,y,h in [(13,10,89),(-18,-19,46)]:
        turn('Beeswax',(x,y,14),[(0,22),(6,22),(15,17),(h,16),(h+1,12),(h-4,6)],'ffd589',16,I,1,'round')
        for j in range(6):
            a=tau*j/6
            bulb(V((x,y,19))+polar(a,19),(11,10,6),'f6c476')
            sweep('Drip',[V((x,y,14))+polar(a,r,z) for r,z in [(13,h-1),(16,h-4),(16,h-rnd(9,29))]],[2,3.6,2.3],'ffdd9a',7)
        disk((x,y,h+17),1.6,17,'452935',8,.4,I,'Wick','matte')
        flame((x,y,20+h),.59)
        flame((x,y-4,h+20),.37,True)
def hearth():
    for j in range(3):
        a=tau*j/3+pi/2
        box('Foot',polar(a,42,23),(25,24,48),'75606a',2,rz(a)@ry(-.32),'rock',.76)
    turn('Copper bowl',(0,0,0),[(25,31),(38,39),(67,58),(92,58),(92,49),(59,40),(53,24)],'7b4330',14,I,1.5,'metal')
    band((0,0,80),62,23,iron,'metal')
    for j in range(12):
        a=j*pi/6
        stud(polar(a,62,80),4.7,rz(a+pi/2)@F,silver)
        bulb(polar(a,41,87+rnd(-3,3)),(11,10,12),pick(['6b3936','ad4424','e76529']),rz(a),7,'rock')
    disk((0,0,85),44,10,'ff7628',12,1,I,'Embers','flare')
    for x,y,s in [(-19,0,1.25),(8,4,2.13),(24,-7,1.11),(-3,-16,1.45)]:flame((x,y,89),s)
    flame((1,-32,88),.92,True)
def banner():
    wood((71,0,125),(26,26,187),b=2)
    for z,w,h in [(18,72,36),(50,48,32),(211,42,44)]:
        box('Plinth',(71,0,z),(w,w,h),'907772',3,I,'rock' if z<100 else 'metal',.77)
    wood((-9,0,211),(164,22,23))
    for x in [-50,28]:
        band((x,0,211),18,11,gold,'gold',ry(pi/2))
        hoop((x,-10,190),10,3,gold,F)
        band((x,-10,174),12,12,gold,'gold',ry(pi/2))
    disk((-14,-10,174),8,123,twine,12,.8,ry(pi/2),'Rod','wood')
    disk((-91,0,211),16,10,gold,10,1,ry(pi/2),'Knob','gold')
    pennant((-12,-14,176),107,141,violet)
    motif((-9,-15.18,111),F,35,'ffb431')


if __name__=='__main__':
    for i in [int(s) for s in sys.argv[sys.argv.index('--')+1:]] or range(1,len(pack.items)+1):make(i)
