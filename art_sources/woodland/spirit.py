"""用户参考图两页九宫格。各部件用厘米造型，Blender -Y 为正面。"""
from math import tau,pi,cos,sin,sqrt
import build as W
from build import (I,V,Z,rx,ry,rz,polar,pick,rnd,box,prism,rings,turn,disk,
                   sweep,bulb,hoop,beam,boulder)

front=rx(pi/2)
wood=('80675e','937467','745954','86675b')
slate=('928199','887890','9c8ba3','86788b','938699')
fern=('4f9796','579c98','639e9e','5dada9','417f80')
lichen='a5b554'
gold='eabb6c'
bone='edd5b8'


def sprig(p,a,l,w,h,arch,c,tilt=0,bow=0):
    # 拱形、弯曲和渐薄叶缘分别控制。窄叶柄接宿主，中央折脊贯穿到尖端。
    m=rz(a)@rx(tilt)
    cross=[(-1,-.06),(-.73,.16),(0,.33),(.72,.15),(1,-.06),
           (.94,-.19),(.53,-.32),(0,-.35),(-.59,-.29),(-.96,-.16)]
    loops=[]
    for t,k in ((0,.09),(.16,.61),(.35,.94),(.54,1),(.71,.83),(.86,.53),(.96,.21),(1,.028)):
        center=V(p)+m@V((l*t,bow*t*t,h*t+4*arch*t*(1-t)))
        loops.append([center+m@V((0,w*u*k,w*v*k)) for u,v in cross])
    return rings('Blade',loops,c,0,'blade')


def spray(p,s,a=0,lift=0):
    for b,l,w,h,k in ((-.85,.9,.29,-.19,.32),(.08,1,.34,.015,.42),(.87,.9,.31,.52,.27)):
        sprig(p,a+b,l*s,w*s,(h+lift)*s,k*s,pick(fern),-.21*b)


def flame(p,h,lean=.13):
    # 尖端回卷的实心火苗。
    loops=[]
    for z,r,x in ((0,.07,0),(.05,.20,0),(.20,.27,0),(.34,.24,-.05),(.46,.17,-.05),
                  (.59,.123,.045),(.71,.096,.126),(.82,.068,.16),(.92,.037,.127),(1,.006,.049)):
        loops.append([V(p)+h*(polar(j*tau/11,r,z)+V((x+lean*z,0,0))) for j in range(11)])
    return rings('Soul flame',loops,'6cebf6',0,'wisp')


def root(path,r,c=None,n=11,sub=2):
    ob=sweep('Twisted limb',path,r,c or pick(wood),n,'limb',sub,.08)
    ob['grooves']=n/5
    return ob


def patch(p,w,d,h,m=I,c=lichen):
    # 苔垫外缘呈叶瓣状，边缘向基面下垂。
    loops=[]
    phase=rnd(0,tau)
    for k,z in ((.52,-.65),(.90,-.57),(1,-.20),(.92,.18),(.67,.54),(.21,.69)):
        loop=[]
        for i in range(26):
            a=i*tau/26
            wavy=.14*sin(5*a+phase)+.08*cos(7*a+phase)+.042*sin(9*a)
            r=k*(1+k*wavy)
            loop.append(V(p)+m@V((w*r*cos(a),d*r*sin(a),h*(z-2.3*wavy*k*k))))
        loops.append(loop)
    return rings('Lichen',loops,c,0,'matte')


def sigil(p,r,m=front,tail=1):
    # 尖尾由内向外，暗槽托住青色嵌线。m 将绘制平面转至石面。
    pts=[]
    for i in range(30):
        a=-.48-i*.233
        pts.append(polar(a,r*(.148+i*.029)))
    pts.extend([V((r*.19,-r*1.12,0)),V((-.34*r,-r*1.42,0))])
    if tail>1:pts.append(V((-.33*r,-r*tail,0)))
    for dy,size,col,style in ((-.14,.239,'495764','matte'),(.059,.158,'50eafa','rune')):
        sweep('Spiral inlay',[V(p)+m@(q+Z*dy*r) for q in pts],
              [r*size*min(1,.52+j*.14,.15+(len(pts)-j-1)*.39) for j in range(len(pts))],col,8,style,1)


def arch():
    # 水平分缝略错开。每一块拱券在正反两侧都保留圆钝的楔形棱。
    for s in (-1,1):
        for j,(z,w,d,h) in enumerate(((22,71,70,44),(65,55,53,47),(98,64,60,23))):
            box('Pier',(s*(91-j*2),0,z),(w,d,h),pick(slate),4.6,rz(s*(.04,-.09,.035)[j]),'rock',.91)
    for j in range(5):
        key=j==2
        a=pi*(j+.5)/5
        xy=[]
        for t,r in ((-1,58),(-1,111),(-.47,115),(.34,116),(1,110),(1,58),(0,59)):
            k=r+((8 if r>90 else -9) if key else 0)
            xy.append((k*cos(a+t*.316),106+k*sin(a+t*.316)))
        prism('Keystone' if key else 'Voussoir',(0,0,0),xy,70 if key else 54,
              'a899b1' if key else pick(slate),4.5,front,'rock')
    sigil((0,-35,192),18)
    root([(-87,-23,10),(-97,-38,44),(-87,-38,73),(-66,-34,97),(-76,-34,119),
          (-85,-28,145),(-65,-30,163),(-52,-28,188),(-36,-12,210),(-33,24,211)], [7,11,11,10,9,8,7,6,5,2],'906e5e',12,3)
    spray((-45,-27,205),42,3.83,.34)
    spray((-70,-29,160),41,3.58,.22)
    patch((-87,-37,12),29,20,18)
    patch((90,-20,46),26,23,12)
    patch((93,-15,169),24,23,15,ry(.62))
    spray((102,-31,39),41,-.58,-.26)
    spray((-114,14,28),24,2.2,.32)


def cut_stump(r,h,runic=False):
    # 母芯上长出不等长的板根，裂开的皮层分块延伸到顶缘。
    n=12
    step=tau/n
    turn('Heartwood',(0,0,0),[(0,r*1.19),(h*.22,r*1.06),(h*.82,r*.91),(h*.96,r*.91)],
         '664f4b',n,I,1.5,'bark',phase=-pi/2)
    for i in range(n):
        a=i*step-pi/2
        long=i%2==1
        length=rnd(.58,.96) if long else rnd(.13,.42)
        tip=rnd(.99,1.12) if runic else rnd(.97,1.016)
        width=1.018
        loops=[]
        for z,t,k,spin in ((0,1.13,1,-.21),(.11,1.12,.89,-.20),(.25,1.03,.53,-.15),
                           (.45,.99,.20,-.09),(.68,.965,.05,-.04),(.90,.983,.017,0),(1,.98,0,.02)):
            ring=[]
            for u,b in ((-.5,-.21),(-.496,.044),(-.27,.078),(.09,.102),(.49,.058),(.5,-.21)):
                e=a+step*(.5+u*width)+spin
                v=r*(t+b+length*k*(1.04-1.64*u*u) if b>0 else t+b)
                ring.append(polar(e,v,z*tip*h))
            loops.append(ring)
        rings('Cleft root',loops,pick(wood),.43,'wood')
        if i in (1,5,9,11):
            loc=polar(a+step*.5-.17,r*(1.12+.59*length),h*.245)
            patch(loc,r*.30,r*.235,h*.16,rz(a)@ry(.58))
        if runic:
            # 裸露切口沿纹理保留几道窄裂。
            face=loops[-1]
            mid=sum(face,V())/len(face)
            rings('Sapwood lip',[[mid+(v-mid)*.93+Z*d for v in face] for d in (-1.4,.54)],
                  'cb9e71',.52,'wood')
    z=h*.967
    disk((0,0,z-2),r*.931,4,'dbb589',28,.94,I,'Cross cut','wood')
    for j in range(3 if runic else 2):
        w=r*(.25+j*.235)
        turn('Growth ring',(0,1,z),[(-.8,w-1.12),(.13,w-1.12),(.26,w+.5),(-.8,w+.5)],'a47b56',30,I,0,'wood',True)
    return z


def stump():
    z=cut_stump(54,78,True)
    sigil((0,-1,z),14,I,2.2)
    sweep('Fissure',[(-4,-28,z+.2),(-1,-40,z+.1),(1,-50,z+5),(1,-55,81),
                     (0,-57,66),(-5,-58,52),(-7,-62,41)], [2,2.3,2.6,2.8,2.6,1.6,.08],
          '45ebf6',8,'rune',1)
    for a in (.54,1.62,3.58,5.83):
        sweep('Radial split',[polar(a+d,r,z+.04) for d,r in ((-.07,21),(-.02,33),(0,47))],
              [.03,.54,1.26],'86644d',5,'matte',1)
    for x,y,t,r in ((-54,-20,46,19),(-62,-18,32,16)):
        m=rz(.49)@ry(.15)
        bulb((x,y,t),(r,r*.91,r*.31),'86a0b8',m,14,'round','Shelf fungus')
        turn('Pale rim',(x,y,t),[(-.94,r*.99),(0,r),(1.03,r*.97),(1.1,r*.89)],'c2d4d9',16,m,.32,'round')
        bulb((x+2,y,t+2),(r*.82,r*.74,r*.18),'7891a7',m,14,'round','Shelf fungus')


def bluecap(p,r,tilt):
    m=ry(tilt)
    turn('Ivory stem',p,[(z*r,k*r) for z,k in ((0,.37),(.23,.43),(.71,.28),(1.04,.33),(1.21,.46))],
         'c9b4a0',10,m,0,'round')
    turn('Azure cap',p,[(z*r,k*r) for z,k in ((1,.41),(1.05,.87),(1.15,1),(1.35,.92),(1.62,.59),(1.74,.28))],
         '6990ed',12,m,0,'gill')


def log():
    # 一圈纵向开裂的木壳，每瓣自带内外壁和断面，远端残片高低错开。
    m=rz(.74)@ry(pi/2-.015)
    p=V((0,0,48))
    def at(a,r,z):
        return p+m@polar(a,r,z)
    n=12
    for i in range(n):
        a=tau*(i+.5)/n
        start=(-101,-104,-96,-105,-99,-81,-107,-97,-94,-106,-103,-87)[i]
        end=(95,99,96,72,75,79,86,73,92,79,96,101)[i]
        loops=[]
        for z,k,twist in ((start,1,0),(-60,.995,.037),(0,1,.025),(49,.97,-.05),(end-16,.94,-.02),(end,.93,0)):
            split=.41 if z==end and i in (3,4,6,7,8,9,10) else 1.016
            loops.append([at(a+u*split*pi/n+twist,r*k,z+(u*13 if z==end else 0)) for u,r in
                          ((-1,33),(-.993,45),(-.69,47),(.33,48),(.989,46),(1,33),(0,32))])
        rings('Riven bark',loops,pick(wood),.52,'wood')
        face=loops[0]
        mid=sum(face,V())/len(face)
        rings('Hewn lip',[[mid+(v-mid)*.94+m@Z*s for v in face] for s in (-.95,2)],
              'c6986c',.8,'wood')
    turn('Shadowed hollow',p,[(-85,32),(-85,37),(69,37),(69,32)],'523f3f',24,m,.72,'wood',True)
    sweep('Luminous sap',[at(t-.15,31,z) for t,z in ((-.04,-101),(0,-86),(.16,-79),(-.12,-73),(-.12,-49))],
              [.21,2.2,3.4,2.8,.04],'49e7f1',7,'rune')
    patch((-12,-11,92),54,36,13,rz(.83))
    patch((12,-40,84),34,24,10,rz(.78)@rx(.89))
    bluecap((-23,-15,92),19,-.27)
    bluecap((-4,-1,94),13,.2)
    boulder((29,-28,0),23,18,27,.52,'69584e',-.05,.38)
    bluecap((34,-35,21),15,.31)
    root([(46,17,35),(67,7,19),(96,15,14),(116,23,21)],[15,14,12,4])


def bells():
    for i,(a,l,h) in enumerate(((-.88,47,12),(-2.54,58,24),(-.14,47,37),(2.45,46,69),
                                  (1.05,35,53),(3.48,32,53),(-1.66,44,14))):
        sprig((0,0,2),a,l,14,h,14 if h>40 else 19,pick(('488477','4d897b','447873','376861')),.14*(-1)**i)
    for x,y,z,lean in ((-31,-14,74,-.12),(14,6,100,.02),(53,-8,64,.14)):
        sweep('Bent stalk',[(0,0,0),(x*.12-8,1,z*.37),(x*.65-18,y*.63,z*.79),
                            (x-19,y,z+5),(x-7,y,z+6),(x,y,z-1)],
              [3.45,3.37,2.82,2.38,2.18,2.05],'558c5e',9,'round',4)
        p=V((x,y,z))
        m=ry(lean)@rx(-.32)
        bulb(p,(4,4,2.4),'64976d',m,9,'round','Calyx')
        loops=[]
        for h,r,scallop in ((1,3,0),(3,7,.4),(8,10,.73),(15,11,1),(19,13,1.25),
                            (21,16,1.5),(22,16,1.5),(23,14,1.2),(22,11,1),(13,8,.6),(4,4,0)):
            loops.append([p+m@polar(a,1.11*r+1.02*scallop*cos(5*a),-.91*h-1.57*scallop*cos(5*a))
                          for a in (tau*k/30 for k in range(30))])
        rings('Bellflower',loops,'9daaf2',0,'round')
        sweep('Stamen',[p,p-m@Z*26],1.4,'519496',7)
        bulb(p-m@Z*24,(7.5,7.5,7.3),'73dbe8',m,12,'wisp','Spirit dew')


def band(name,p,m,inside,outside,start,end,depth,c,style='wood',n=8,b=.8):
    # 沿拱或轮辋切出单段环形构件。接头处留细暗缝。
    pts=[start+(end-start)*j/n for j in range(n+1)]
    xy=[(r*cos(a),r*sin(a)) for r,angles in ((outside,pts),(inside,reversed(pts))) for a in angles]
    return prism(name,p,xy,depth,c,b,m,style)


def cottage():
    prism('Gable',(0,0,0),[(-73,2),(73,2),(73,89),(0,158),(-73,89)],151,'594645',3,front)
    for s in (-1,1):
        for t in (-1,1):
            x,y=69*s,72*t
            box('Corner stud',(x,y,50),(17,18,94),'84695f',2.4,I,'wood')
            for z in (10,81):
                box('Post collar',(x,y,z),(24,25,20),'b18c72',2.64,I,'wood',.94)
        for j in range(7):
            x=(j-3)*19.4
            h=143-abs(x)*.93
            box('Upright board',(x,s*75,h/2+2),(19,4,h),pick(('6e5650','735851','695450')),.7,I,'wood')
        for z in (14,69):
            box('Sill',(s*73,0,z),(8,143,9),'7b6055',1.3,I,'wood')
        for j in range(8):
            y=-62+18*j
            box('Side plank',(s*73,y,38),(5,17.8,67),pick(('6d554e','634e49')),.75,I,'wood')
        # 琉璃窗与十字棂，左右窗均有窗台。
        box('Lit pane',(s*76,-24,48),(4,42,33),'46d5ea',.7,I,'wisp')
        for off in (-1,0,1):
            box('Crossbar',(s*80,-24+21*off,48),(8,5,39),'92715c',.87,I,'wood')
            box('Crossbar',(s*80,-24,48+off*18),(8,48,5),'92715c',.87,I,'wood')
        box('Windowsill',(s*82,-24,28),(13,57,8),'a27d63',1.1,I,'wood')
        box('Lintel',(0,s*78,88),(145,13,13),'896959',1.8,I,'wood')
    # 拱形双开门，发光只从门缝和底沿露出。
    box('Door light',(0,-83,25),(2.2,3,46),'53ecf0',.48,I,'wisp')
    box('Luminous threshold',(0,-84,2),(48,2,2),'53ecf0',.41,I,'wisp')
    for s in (-1,1):
        box('Jamb',(30*s,-82,23),(10,14,44),'98725e',1.6,I,'wood')
        for j in range(2):
            x0=1.1+j*12
            x1=x0+11.87
            top=lambda x:45+sqrt(max(0,26**2-x*x))
            prism('Oak door',(0,-82,0),[(s*x0,3),(s*x1,3),(s*x1,top(x1)),(s*x0,top(x0))],
                  7,'816355' if j==0 else '79594f',.57,front)
    for j in range(4):
        band('Arched lintel',(0,-84,45),front,24,36,j*pi/4,(j+1)*pi/4,15,'b28d73',n=4,b=1.4)
    disk((-11,-87,27),3.7,4,'5b555b',8,.67,front,'Latch')
    for side in (-1,1):
        # 两排错缝的厚瓦沿屋面下垂，檐口外挑。
        for row,(base,stop,n) in enumerate(((39,100,7),(0,57,8))):
            for i in range(n):
                d=183/n
                y=-91.5+(i+.5)*d
                end=stop+rnd(-2.4,2.8)
                sections=[]
                for t in (0,.48,.83,1):
                    x=base+t*(end-base)
                    z=166-1.12*x+.00275*x*x+row*7
                    sections.append([V((x*side,y+u*d,z+v)) for u,v in
                                     ((-.51,-5),(-.51,1),(-.4,4),(.35,4.8),(.50,1),(.5,-5))])
                rings('Cedar shingle',sections,pick(('498188','53898d','457d83','5c9699')),.78,'wood')
        for s in (-1,1):
            sections=[]
            for x in (0,20,54,76,103):
                z=166-1.12*x+.00275*x*x
                sections.append([V((x*side,s*94+u,z+v)) for u,v in
                                 ((-8,-13),(-8,5),(-4,10),(7,10),(10,-8),(6,-14))])
            rings('Bargeboard',sections,'a57f69',.59,'wood')
    box('Ridgepole',(0,0,170),(26,215,22),'ae8770',4,I,'wood')
    for j in range(3):
        box('Chimney',(52,45,116+j*20),(34,34,23),pick(slate),2.6,rz(.024*j),'rock')
    box('Firebox',(52,45,166),(28,28,4),'382d38',.47)
    for s in (-1,1):
        box('Chimney lip',(52+16*s,45,176),(11,43,21),pick(slate),2.1,I,'rock')
        box('Chimney lip',(52,45+s*16,176),(23,11,21),pick(slate),2.1,I,'rock')
    root([(-71,49,73),(-52,46,128),(-19,22,173),(3,8,185),(24,-5,172),
          (54,21,139),(87,10,111),(96,19,84),(86,28,55),(90,39,19),(82,66,4)],
         [6,9,12,12,11,12,13,12,9,9,2],'826256',13,3)
    root([(-15,24,178),(0,39,186),(19,39,172),(30,20,152)],[4,9,7,1])
    patch((0,-50,179),27,28,13)
    patch((71,-33,103),23,21,9,ry(.63))
    patch((36,47,142),24,19,10,ry(.72))
    patch((-78,-87,7),20,14,14)
    patch((79,37,9),19,23,14)
    spray((0,-21,182),37,2.39,.16)
    spray((79,-58,9),41,-.45,.13)
    spray((-79,34,6),37,2.7,.26)


def gem_eye(p,r,m=I):
    turn('Eye socket',p,[(-.22*r,.70*r),(.17*r,r),(.46*r,.86*r),(.42*r,.48*r),(.24*r,.34*r)],
         'ab9aab',12,m@front,.78,'rock')
    disk(V(p)+m@V((0,-.37*r,0)),r*.60,2.7,'42394a',12,.53,m@front,'Hollow','rock')
    bulb(V(p)+m@V((0,-.44*r,0)),(r*.391,r*.28,r*.409),'4ff5ff',m,10,'wisp','Iris')


def owl():
    z=cut_stump(47,46)
    # 尖角、眼眶与喙成一个 V 字形，翅端和胸羽按三排嵌合。
    p=V((0,0,z))
    turn('Owl torso',p,[(10,16),(14,26),(27,36),(46,40),(59,37),(74,27),(78,13)],
         '84798b',11,I,1.65,'rock')
    bulb(p+Z*84,(44,36,37),'98899f',I,13,'rock','Owl head')
    for s in (-1,1):
        m=rz(s*.17)
        gem_eye(p+V((s*18,-31,87)),18,m)
        rings('Ear tuft',[[p+V((s*x,y+d,z+u)) for d,u in ((-w,0),(-w*.61,h*.82),(0,h),
                    (w,.36*h),(.85*w,-.64*h),(0,-h),(-w*.86,-h*.61))]
                 for x,y,z,w,h in ((.5,-39,91,4,5),(10,-37,101,7,8),(27,-29,110,11,10),
                                    (42,-20,119,9,9),(52,-16,134,1.1,1.6))],
              'b8a9b8',.47,'rock')
        m=rz(s*.14)@rx(.31)@ry(-s*.48)
        center=p+V((s*39,-3,43))
        rings('Wing',[[center+m@polar(a,r,h) for a in (k*tau/9 for k in range(9))]
               for h,r in ((-37,2),(-27,10),(-16,17),(5,21),(22,18),(31,10),(33,5))],'948699',.74,'rock')
        for j in range(2):
            q=center+V((s*(5-j*5),-15+j*2,-2+14*j))
            bulb(q,(11,6,17),('837588','9b8c9c')[j],m,8,'rock','Pinion')
        for i in range(2):
            q=p+V((s*(11+10*i),-15,5))
            rings('Talon',[[q+V((6*cos(a),y,6.8*sin(a)+h)) for a in (k*tau/8 for k in range(8))]
                 for y,h in ((8,0),(-4,2),(-12,1),(-16,-3))],'ab9ba8',.62,'rock')
    for x,z,w in ((-15,48,11),(15,48,11),(0,44,13),(0,57,11)):
        y=-36+abs(x)*.16
        prism('Ruff',p+V((x,y,z)),[(-w,7),(0,11),(w,7),(.82*w,-4),(0,-14),(-.8*w,-4)],
              9,'b3a1ac' if x==0 else 'a592a6',2,front,'rock')
    q=p+V((0,-43,75))
    rings('Beak',[[q+polar(a,r,h) for a in (k*tau/5 for k in range(5))] for h,r in
                    ((-14,.76),(2,9),(11,4))],'c5b2ae',.66,'rock')
    for s in (-1,1):
        patch((s*42,-22,42),14,13,9)
    root([(60,15,5),(69,12,21),(58,11,39),(57,13,63),(48,7,77)],[3,8,6,5,2])
    spray((58,11,55),28,.04,.08)
    spray((56,9,75),32,-.25,.44)


def lamp():
    root([(-26,0,0),(-34,1,26),(-25,2,59),(-21,0,96),(-19,2,133),(-14,1,166)],
         [20,17,14,14,14,13],'806358',13,3)
    for i,(d,x) in enumerate(((-26,-72),(21,-63),(-30,20),(27,10))):
        root([(-28,0,29),(-28+(x+28)*.32,d*.34,19),(-28+(x+28)*.67,d*.73,13),(x,d,3)],
             [12,11,9,3])
    disk((-14,1,166),13,3,'d1a57b',12,1,ry(.2),'Cut end','wood')
    root([(-23,0,110),(-4,1,134),(25,2,151),(52,2,148),(75,1,154)],[12,10,8,8,7])
    for j,s in enumerate((-1,1)):
        p=V((-18+14*s,-14,121-41*j))
        m=ry(s*.12)@front
        shape=[(-36,13),(18,13),(17,19),(27,17),(46,0),(21,-18),(16,-18),(17,-13),(-36,-13)]
        prism('Arrow',p,[(s*x,y) for x,y in shape],10,'b88b6c' if s==1 else 'ad856c',1.44,m)
        for f in (-1,1):
            sweep('Grain',[p+m@V((s*x,f*y,5)) for x,y in ((-32,7),(-10,5),(11,7),(38,2))],
                  [.09,.59,.67,.1],'765142',5,'wood',2)
        disk(p+m@V((-22*s,0,1)),4.1,14,'79717a',9,.78,m,'Rivet')
    p=V((62,1,97))
    hoop(p+Z*44,12,2.85,'a67e49',front)
    for z,r in ((-17,19),(15,18),(32,7)):
        disk(p+Z*z,r,6,'b48852',6,1.25,I,'Lantern rim')
    turn('Lantern hood',p,[(15,19),(20,21),(29,7),(31,5)],'ab824f',6,I,1,'metal')
    for j in range(6):
        a=j*tau/6
        box('Lamp bar',p+polar(a+.13,16),(3,3,33),'95704a',.61,rz(a),'metal')
    flame(p-Z*14,24)
    patch((16,13,7),22,15,12)
    patch((-25,-26,6),14,15,10)
    patch((-21,-3,165),9,8,5)
    spray((-48,-4,12),43,3.28,.38)
    spray((-6,10,9),28,.93,.38)


def spring():
    # 三道错缝石圈，中间留出井口、内壁和有厚度的水面。
    for j,(n,a,b,z,h) in enumerate(((9,59,98,11,22),(8,64,88,32,22),(10,62,92,55,26))):
        for i in range(n):
            u=(i+.39*j)*tau/n
            w=tau/n
            corners=[polar(t,r)[:2] for t,r in ((u,a),(u,b-1),(u+.46*w,b+2),
                                                 (u+w,b),(u+w,a),(u+w*.55,a+2))]
            prism('Well coping',(0,0,z+rnd(.1,.9)),corners,h,pick(slate),2.94,I,'rock')
    disk((0,0,41),65,10,'215f66',32,1,I,'Basin','round')
    for i in range(4):
        r=7+i*13
        turn('Ripple',(0,0,46),[(-1,r-3),(.22,r-3),(.44,r+1),(-1,r+2)],('56b4bc','357e87','347781','296e77')[i],
             32,I,0,'round',True)
    flame((1,-1,47),29)
    root([(1,-89,1),(-10,-96,17),(5,-99,37),(35,-88,32),(60,-75,47),
          (80,-55,51),(94,-13,45),(87,20,41),(70,51,58),(56,63,70),(11,80,66)],
         [5,8,10,9,9,8,7,7,8,7,3],'836358',12,3)
    root([(-78,29,9),(-93,1,15),(-95,-26,29),(-81,-39,54),(-67,-43,69)],
         [3,6,7,8,3])
    for p,w in (((-76,-31,66),16),((16,78,68),17),((53,-56,67),13),((77,-61,11),23),
                ((-32,-93,12),18),((-78,29,11),24)):
        patch(p,w,w*.84,w*.66)
    spray((67,55,72),35,-.49,.21)
    spray((-78,-56,26),38,-1.42,.08)
    boulder((45,-83,0),19,11,11,.42,'7d7085')


def oathblade():
    # 崖面两半留出折线裂隙，发光矿纹贴在裂隙内。
    for x,y,w,d,h,a in ((-40,16,43,34,61,-.3),(6,11,43,42,47,.35),(-1,-38,28,23,22,.17),
                        (35,-21,12,12,11,.61),(68,1,17,19,19,-.22)):
        boulder((x,y,0),w,d,h,a,pick(slate),-.10)
    for s in (-1,1):
        spine=[(-47,1),(-43,20),(-41,34),(-34,45)]
        walls=[(-82,0),(-83,17),(-73,42),(-68,49)] if s<0 else [(-16,0),(-12,15),(-12,35),(-17,44)]
        profile=[(x+s*1.15,z) for x,z in spine]+list(reversed(walls))
        prism('Cleft stone',(0,-23,0),profile,48,pick(slate),2.3,front,'rock')
    sweep('Ghost seam',[(-47,-47,3),(-43,-47,20),(-41,-47,34),(-34,-47,45),(-32,-29,46),(-33,-15,47)],
          [.21,1.25,1.46,1.57,1.61,.7],'36ebf4',7,'rune',1)
    m=ry(.46)@rz(-.12)
    p=V((-38,-15,34))
    def at(x,z,y=0):return p+m@V((x,y,z))
    # 双刃钢剑的中脊用菱形截面贯穿剑身。
    rings('Steel blade',[[at(w*x,z,w*y) for x,y in ((-1,0),(-.74,-.21),(0,-.36),(.78,-.22),
                    (1,0),(.76,.21),(0,.36),(-.72,.20))] for z,w in ((-13,9),(22,15),(80,15),(91,14))],
          'e2d6e6',.6,'metal')
    for s,z in ((-1,45),(1,23)):
        sweep('Edge nick',[at(s*x,z+h,y) for x,h,y in ((14,0,-.62),(10,-4,-3.6),(6,-3,-4.5),(2,-6,-5.3))],
              [1.1,.92,.77,.05],'6b5d69',5,'matte',1)
    box('Crossguard',at(0,87),(77,18,12),gold,2.21,m,'metal')
    for s in (-1,1):
        box('Guard quillon',at(37*s,87),(11,20,21),'e1a555',2.24,m@ry(s*.18),'metal',.8)
    turn('Guard jewel',at(0,87,-11),[(-6,12),(0,12),(7,1)],'ffcc76',4,m@front,.78,'metal')
    turn('Leather grip',at(0,87),[(4,10),(9,10),(16,8.7),(53,9),(57,11)],'394f51',10,m,1,'wood')
    for i in range(4):
        disk(at(0,104+9*i),9.6,7.3,'425457' if i%2 else '485a5b',10,.76,m@rx(.18)@ry(.14),'Grip wrap','matte')
    turn('Pommel',at(0,139),[(-2,11),(5,11),(8,16),(16,15),(23,6)],gold,7,m,1.33,'metal')
    sweep('Ivy runner',[(0,-34,18),(-5,-42,44),(10,-44,60),(10,-27,81),(-8,-17,85),
                        (-2,-8,99),(22,-6,103),(36,-21,106),(29,-27,124),(12,-28,121),(3,-27,132)],
          [2,5,5,4,4,4,4,4,4,3,1],'7f9745',9,'round',3)
    spray(at(0,112),31,.13,.34)
    spray((-55,3,32),42,2.65,.53)
    # 残盾为三块纵向裂木，压边跟随不完整的盾底。
    q=V((56,-21,37))
    m=ry(-.48)@rx(-.25)@front
    outline=[(-25,-21),(-31,0),(-31,27),(-11,29),(0,34),(24,26),(30,21),(30,-12),
             (25,-22),(10,-9),(3,-22),(-8,-7),(-17,-14)]
    prism('Broken shield',q,outline,10,'4d6768',1.4,m)
    for x,h in ((-13,-11),(0,-17),(13,-10)):
        sweep('Shield seam',[q+m@V((x,v,5)) for v in (h,25)],[.7,.69],'263f46',5)
    for a,b in zip(outline[:8],outline[1:9]):
        u,v=V((*a,3)),V((*b,3))
        ext=(v-u).normalized()*1.91
        beam('Gilt border',q+m@(u-ext),q+m@(v+ext),10,13,gold,1.18,'metal')
    for x in (-18,18):
        disk(q+m@V((x,24,7)),2.5,9,'b67d3c',7,.33,m,'Stud')


def cart():
    # 车轮两面均有外箍、榫接辐条和轮毂。车把逐渐下降，前端与轮缘共面落地。
    for s in (-1,1):
        x=47*s
        for i in range(3):
            y=5+i*2
            box('Side board',(x,y,33+16*i),(12,146,16),pick(wood),1.74,rx(.016*i),'wood')
        for y in (-55,62):
            box('Cleat',(x+s*4,y,50),(11,11,57),'8f6c5b',1.2,I,'wood')
            for z in (34,70):
                disk((x+s*10,y,z),3,3,'6d6267',8,.43,ry(pi/2),'Rivet')
        x=34*s
        rings('Drawbar',[[V((x+u,y,z+v)) for u,v in ((-7,-7),(-7,7),(7,7),(7,-7))]
                for y,z in ((-141,8),(-130,13),(-82,19),(-44,24),(64,30))],'a17a61',1.6,'wood')
        p=V((65*s,8,47))
        m=ry(pi/2)
        turn('Wheel rim',p,[(-7,36),(-7,47),(7,47),(7,36)],'835f50',24,m,1.35,'wood',True)
        for i in range(8):
            a=tau*i/8
            band('Felloe',p+V((s*6,0,0)),m,36,47,a+.006,a+pi/4-.006,5,pick(('ae8266','a07b66','997561')),n=3,b=1)
            beam('Spoke',p+m@polar(a,6),p+m@polar(a,40),7.5,8.5,'956f58',1.1,'wood')
        disk(p,13,24,'b08a72',12,1.52,m,'Wheel hub','wood')
        disk(p+V((13*s,0,0)),9.5,5,'c39a7c',11,.9,m,'Axle end','wood')
        patch(p+V((s*4,-33,32)),9,13,13,rx(.65))
        patch(p+V((s*4,25,-36)),9,11,11,rx(.43))
    disk((0,8,47),5,135,'735446',10,.69,ry(pi/2),'Axle','wood')
    for j in range(5):
        box('Floor plank',((j-2)*16.6,7,34),(16.5,131,9),pick(wood),1,I,'wood')
    for z in (43,63):
        box('Tailboard',(0,72,z),(94,10,20),pick(wood),1.56,I,'wood')
    box('Yoke',(0,-103,14),(74,12,9),'846451',1.3,I,'wood')
    patch((47,-24,72),12,29,9)
    patch((-47,-49,72),12,19,10)
    patch((-5,15,41),28,35,9)
    bluecap((-13,-4,43),15,-.24)
    bluecap((-7,23,44),17,.2)
    spray((-22,53,40),41,3.55,.83)
    spray((53,-39,8),32,-.42,.14)


def carve(host,center,d,m,n=12):
    # 以椭球做实心差集。刀体不参与涂色和导出。
    cutter=bulb(center,d,bone,m,n)
    W.B.context.view_layer.objects.active=host
    mod=host.modifiers.new('Cavity','BOOLEAN')
    mod.operation='DIFFERENCE'
    mod.solver='MANIFOLD'
    mod.object=cutter
    W.B.ops.object.modifier_apply(modifier=mod.name)
    W.parts.pop()
    W.B.data.objects.remove(cutter,do_unlink=True)


def skull():
    # 吻部收细，额骨在眉脊处向两侧变宽。用实心刀体切出眼窝与鼻腔。
    sections=[]
    for y,z,w,h in ((44,52,15,13),(36,53,35,21),(17,55,42,29),(-2,51,38,28),
                    (-22,43,31,23),(-40,34,20,18),(-70,23,17,15),(-89,16,14,11),(-97,12,9,6)):
        loop=[]
        for j in range(16):
            a=j*tau/16
            loop.append(V((w*cos(a)*(1-.13*sin(a)),y,z+h*(sin(a)+.14*max(0,sin(a))**16))))
        sections.append(loop)
    cranium=rings('Cranium',sections,bone,0,'ivory')
    # 只对本件颅骨进行差集，保留结果为独立可编辑网格。
    for s in (-1,1):
        for center,d,m in (((s*32,-12,53),(16,21,17),rz(s*.45)@rx(.35)),
                            ((s*9,-88,23),(5.7,16,9),rz(s*.12)@rx(.54))):
            carve(cranium,center,d,m)
        bulb((s*25.6,-11,50),(9,17,12),'352e33',rz(s*.35)@rx(.32),12,'matte','Orbit')
        bulb((s*8,-88,19),(4.7,12,4.3),'514036',rz(s*.12)@rx(.54),10,'matte','Naris')
        flame((s*33,-19,50),14,.07)
        sweep('Supraorbital ridge',[(s*23,-32,48),(s*26,-20,62),(s*32,1,72),(s*38,13,65)],
              [2.7,5.6,6.2,3.2],'e6c9aa',10,'ivory',3)
        sweep('Zygoma',[(s*16,-47,35),(s*24,-33,32),(s*28,-20,34),(s*36,-4,40),(s*35,13,59)],
              [3,6.5,6.5,6,7],'dbc09e',9,'ivory',2)
        sweep('Burr',[(s*25,16,67),(s*37,14,77),(s*45,12,83)],
              [12,10,8],bone,12,'ivory',2,.04)
        # 枝角从额骨沿外弧生长，每根分叉独立收尖。
        for path,radii in (
            ([(32,15,70),(49,11,85),(72,12,86),(90,15,95),(98,18,112),(95,21,128),(84,24,141)],
             [10,9,8,7,6,4,1]),
            ([(50,11,84),(59,2,92),(62,-1,104),(60,-6,113)],[6,5,3,1]),
            ([(73,12,86),(80,6,99),(81,5,112),(75,1,122)],[6,6,4,1]),
            ([(91,16,98),(104,19,102),(114,22,108),(119,24,120)],[6,6,4,1])):
            sweep('Antler',[(x*s,y,z) for x,y,z in path],radii,'e6c7a4',10,'ivory',3,.028)
    sweep('Nasal bridge',[(0,-90,25),(0,-68,43),(0,-42,56),(0,-20,74),(0,7,86),(0,29,77)],
          [.7,2,2.4,3,2,.42],'f7dfbd',7,'ivory',2)


def fiddle(p,h,side):
    def at(x,z):
        return V(p)+V((x*side*h*.01,0,z*h*.01))
    points=[at(0,0),at(-4,32),at(-10,57)]
    for i in range(22):
        r=21-i*.87
        a=-pi-i*.402
        points.append(at(11+r*cos(a),68+r*sin(a)))
    sweep('Curled fern',points,[h*.07,h*.068,h*.06]+[h*(.06-.0016*i) for i in range(22)],
          '519575',9,'round',2)
    for j in range(2,13,2):
        d=(points[j+1]-points[j]).normalized()
        outward=V((-d.z*side,0,d.x*side))
        start=points[j]
        sweep('Pinna',[start,start+(d*.08+outward*.048)*h,start+(d*.13+outward*.043)*h],
              [h*.029,h*.04,h*.008],'69ab87',7,'round',2)


def stag():
    for s in (-1,1):
        root([(s*39,-85,5),(s*48,-64,21),(s*70,-42,23),(s*68,-15,33),
              (s*48,12,35),(s*54,45,21),(s*70,53,5)],[5,12,14,15,19,13,3])
        root([(s*59,-68,4),(s*74,-39,14),(s*87,-15,14),(s*82,14,30),(s*61,32,44),(s*24,40,28)],
             [2,9,11,15,13,7])
        spray((s*68,22,31),49,0 if s>0 else pi,.4)
        spray((s*45,33,37),36,1.66 if s>0 else 2.1,.83)
        patch((s*46,-36,24),21,16,10)
    root([(-60,12,11),(-26,16,26),(-1,-2,26),(35,-12,20),(52,-22,9)],[9,21,20,18,7])
    skull()
    for x,y,h,s in ((-26,39,95,-1),(8,42,124,1),(19,43,79,1)):
        fiddle((x,y,31),h,s)
    spray((11,46,31),52,1.43,1.08)


def blossom(p,r,m):
    for j in range(5):
        a=tau*j/5
        bulb(V(p)+m@polar(a,r*.67),(.58*r,.405*r,.232*r),pick(('91afef','a0c4fe','859de6')),
             m@rz(a)@ry(-.27),8,'round','Periwinkle')
    bulb(V(p)+m@Z*r*.26,(r*.26,r*.26,r*.24),'99f8fd',m,8,'round','Flower heart')


def path():
    for j,(x,y,w,d,z,a) in enumerate(((-58,-61,43,50,19,.13),(0,0,49,49,30,-.22),(56,65,45,41,28,.31))):
        m=rz(a)
        loop=[(t,rnd(.94,1.08)) for t in (tau*i/8+.25 for i in range(8))]
        rings('Paving slab',[[V((x,y,z*t))+m@V((k*w*s*cos(b),k*d*s*sin(b),0)) for b,s in loop]
              for t,k in ((0,1),(.72,.99),(1,.91))],pick(slate),2.18,'rock')
        if j!=1:
            sweep('Fracture',[V((x,y,z))+m@V((u*w,v*d,0)) for u,v in
                              ((-.53,.41),(-.04,.04),(.03,-.38),(.25,-.85))],[.16,.69,.76,.2],
                  '685a70',5,'matte',1)
    sigil((0,0,30),19,rz(-.27))
    root([(-35,-106,4),(-19,-78,12),(7,-64,14),(24,-45,10),(55,-15,16),(54,8,23),
          (38,25,27),(10,41,24),(8,64,19),(18,89,22),(55,110,12)],
         [3,6,7,9,9,8,9,8,7,6,3],'806154',10,3)
    for j,p in enumerate(((-46,18,12),(29,-53,9),(76,7,7),(73,93,10))):
        spray(p,33 if j!=2 else 22,3.32 if j==0 else -.58,.17)
        if j==3:continue
        for k in range(2 if j==0 else 1):
            q=V(p)+V((19*k-7,-5+14*k,21+8*k))
            sweep('Stem',[p,q-V((2,2,8)),q],[2.2,1.7,1.4],'579477',7)
            blossom(q,10 if j==2 else 12,rx(.49)@ry(.28*(-1)**j))
    for p in ((-44,-33,16),(-30,-91,11),(2,53,18),(43,13,12)):
        patch(p,17,16,9)


def twisted_trunk(points,r):
    W.trunk(points,r)
    ob,_,k=W.parts[-1]
    W.parts[-1]=(ob,'7b625b',k)
    return ob


def fir():
    twisted_trunk([(0,0,0),(0,0,28),(-3,1,62),(3,1,97),(0,3,136)],28)
    # 单层是一张闭合的波瓣曲面，外缘反卷，背面沿相同波瓣收回枝心。
    for j,(x,z,r,h,n,c) in enumerate(((0,60,98,95,8,'397885'),(4,115,69,71,7,'609c84'),(13,161,44,53,6,'7ea8c1'))):
        loops=[]
        for t,k,q in ((0,.065,0),(.19,.156,0),(.42,.283,0),(.65,.443,0),(.83,.652,0),
                      (.96,.846,0),(1,.957,0),(1.024,1,.16),(1.027,.969,.51),(1.057,.80,.68),
                      (1.031,.44,.87),(.83,.19,1)):
            ring=[]
            for i in range(n*7):
                a=tau*i/(n*7)
                u=a+j*.55-.18
                lobe=(.5+.5*cos(n*a))**.66
                d=r*k*(1+(.355*lobe-.226)*k+.039*cos(u*3)+.035*sin(u*7))
                wave=k**1.9*(.078-.175*lobe+.061*sin(u*3)+.043*cos(u*5))
                y=1-t+wave+max(0,k-.806)**2*3.65-.219*q
                ring.append(V((x+(1-k)**2*(11 if j==2 else 5),0,z))+polar(u+.21*k,d,y*h))
            loops.append(ring)
        rings('Scalloped fir',loops,c,0,'needle')
    sweep('Curled leader',[(24,0,202),(25,0,213),(21,0,222),(12,0,228),(4,0,226),
                           (-1,0,222),(-1,-1,217),(2,-2,216)],[7,7,6,5,4,3,1.7,.34],
          '8fb8cf',10,'needle',2)


def crown(p,w,d,h,phase,c):
    # 以多瓣连续轮廓形成云状树冠，大面转折随叶团高低变化。
    count=24
    dirs=[]
    for j in range(count):
        a=tau*(j+rnd(-.17,.17))/count
        r=1+.117*sin(6*a+phase)+.052*cos(a*3)+rnd(-.06,.06)
        dirs.append((a,r))
    loops=[]
    for i,(k,z) in enumerate(((.24,-.74),(.72,-.69),(.98,-.23),(.94,.28),(.69,.74),(.27,1))):
        loop=[]
        for a,r in dirs:
            t=a+.048*i
            y=z+.165*cos(5*a-phase)+.092*sin(3*a)+rnd(-.09,.11)
            if i in (0,5):y=z+.065*cos(4*a)
            loop.append(V(p)+V((w*k*r*cos(t)+w*.079*z,d*k*r*sin(t),h*y)))
        loops.append(loop)
    rings('Cloud crown',loops,c,0,'canopy')


def elder():
    trunk=twisted_trunk([(0,0,0),(-7,0,43),(-14,0,84),(4,3,127),(-14,6,156),(-28,2,181)],42)
    # 洞口切入主干，后壁保留厚度，两侧盘根从实木边缘汇合。
    carve(trunk,(1,-32,66),(27,33,30),ry(-.15),14)
    bulb((0,-7,65),(23,10,25),'28232b',ry(.12),12,'matte','Hollow wall')
    flame((3,-28,53),24)
    root([(32,-67,6),(20,-56,20),(8,-50,34),(-22,-41,48),(-36,-28,70),
          (-31,-27,99),(1,-18,129),(4,-8,145),(-13,1,169)],
         [5,14,15,15,14,14,15,13,10],'876a60',13,3)
    root([(84,-14,6),(58,-24,20),(41,-23,40),(34,-20,69),(26,-18,96),
          (43,-13,111),(81,-11,112),(104,-9,133),(127,-5,151)],
         [4,13,17,14,16,19,15,11,9],'755950',13,3)
    root([(10,3,120),(53,-2,119),(87,-13,102),(104,-8,88),(132,-3,87)],
         [19,13,10,7,5])
    root([(-29,7,55),(-47,3,86),(-65,1,97),(-71,-3,106),(-61,-4,118)],
         [17,12,9,7,3])
    root([(-39,-5,77),(-49,-21,54),(-61,-28,37),(-86,-35,25),(-96,-36,3)],
         [15,14,16,12,6])
    root([(32,0,110),(4,0,112),(-6,6,140),(-41,8,172)],[14,21,18,13])
    root([(49,13,111),(86,8,109),(111,13,117),(144,14,146)],[13,13,9,8])
    for p,m in (((-56,-40,26),ry(-.38)),((48,-35,24),ry(.39)),((60,28,25),ry(.46))):
        patch(p,19,22,10,m,'879647')
    crown((-19,2,177),81,59,42,1.25,'4d8b8c')
    crown((117,2,151),56,43,29,.3,'549998')
    crown((138,-1,90),31,25,18,2.8,'447f7d')


def tassel(p,s,rot):
    # 环绕枝端的下垂叶，正面长，侧背短，沿纵向渐变。
    for j,(l,w,d) in enumerate(((1,.20,.31),(.73,.16,.37),(.65,.164,.38),
                               (.88,.22,.27),(.73,.20,.34),(.79,.15,.40))):
        m=rz(rot+j*tau/6-pi/2)
        loops=[]
        for t,k in ((0,.08),(.13,.59),(.32,1),(.54,.91),(.78,.54),(.95,.17),(1,.021)):
            dist=d*(.84*sin(t*2.1)+.27*t)
            center=V(p)+s*(m@V((dist,.05*sin(t*pi),-l*t)))
            loops.append([center+s*(m@V((u*k*w,v*k*w,0))) for u,v in
                          ((-.36,-1),(.05,-.78),(.35,0),(.05,.78),(-.36,1),(-.48,.57),(-.51,0),(-.48,-.57))])
        rings('Willow frond',loops,pick(('589497','508789','609da0','3f787b')),0,'pendant')


def willow():
    twisted_trunk([(0,0,0),(10,0,37),(-11,1,68),(-28,0,91),(-5,2,124),(28,0,153),
                   (40,1,184),(29,0,204),(9,0,209)],33)
    root([(-33,-9,94),(-18,-7,114),(15,-4,136),(52,-3,152),(80,-3,153),(98,-5,142),(103,-7,127)],
         [21,18,13,9,8,5,2],'80635a',13,3)
    root([(-11,0,128),(-39,6,139),(-65,8,149),(-89,5,145),(-96,1,131)],[12,9,6,4,2])
    root([(7,0,142),(38,1,177),(34,4,203),(15,5,211),(0,0,210),
          (-13,-8,224),(-30,-14,222),(-43,-17,206)],[12,9,8,7,7,6,4,2])
    root([(-36,-3,145),(-57,8,171),(-69,12,188),(-82,17,180),(-85,17,170)],[9,6,5,3,2])
    root([(-5,-1,54),(19,1,77),(31,-1,102),(48,-8,111),(61,-16,103)],[14,10,7,5,2])
    root([(44,1,148),(57,6,145),(62,15,130)],[8,6,3])
    for p,s,a in (((-43,-17,206),89,.10),((-86,17,171),67,-.05),((-96,1,131),91,-.27),
                  ((61,-16,103),78,.25),((103,-7,127),87,.12),((62,15,130),67,-.33)):
        tassel(p,s,a)
    patch((-24,-41,21),19,16,11,rx(.58),'8d9d4a')


def wisp_rock():
    # 主岩和侧石直接沿切面生苔，过渡处的短蕨沿石缝展开。
    boulder((-19,14,0),54,47,98,.17,'95859b',-.11,.237)
    top=W.parts[-1][0]
    boulder((40,18,0),38,38,70,-.22,'83758e',.21,.238)
    boulder((-68,-22,0),29,27,50,.15,'87788f',.23,.215)
    boulder((63,-27,0),31,22,28,.25,'8e8298',-.08)
    boulder((-22,-42,0),23,17,16,.05,'76677b',-.06,.41)
    # 从苔面上空起焰。最高竖直射线取的是隆起后的实际苔面。
    tree=W.BVHTree.FromPolygons([(v.co+top.location)*100 for v in top.data.vertices],
                                [list(f.vertices) for f in top.data.polygons])
    surface=tree.ray_cast(V((-14,12,200)),-Z)[0]
    flame(surface+Z*.33,31,.28)
    stems=[(-24,-49,7),(-23,-51,25),(-15,-50,45),(-1,-47,64),(14,-45,77)]
    sweep('Fern stem',stems,[3.1,3,2.6,2,.47],'417578',7)
    for i,p in enumerate(stems[:-1]):
        for s in (-1,1):
            sprig(p,-.09 if s==1 else 3.32,34-2*i if s==1 else 17-i,10.5-i,
                  (8+3*i) if s==1 else 24,8,pick(fern),.61*s)


def mushroom(p,r,m):
    # 菌柄从水平底圈弯向伞盖，三朵各自落地。
    profile=((0,.27),(.09,.37),(.24,.39),(.52,.29),(.81,.24),(1,.27),(1.2,.43))
    rings('Pleated stem',[[V(p)+polar(tau*j/11,r*w,z*r).lerp(
        m@polar(tau*j/11,r*w,z*r),min(1,z)) for j in range(11)] for z,w in profile],'dac7b2',0,'wood')
    turn('Gills',p,[(z*r,w*r) for z,w in ((.97,.23),(1.02,.55),(1.14,.95),(1.23,.89))],
         '42717a',16,m,0,'round')
    loops=[]
    for z,k in ((1.07,.55),(1.10,.9),(1.18,1),(1.3,.96),(1.47,.84),(1.66,.63),(1.78,.38),(1.83,.14)):
        loop=[]
        for j in range(24):
            a=tau*j/24
            wave=.032*cos(7*a)
            loop.append(V(p)+m@polar(a,r*k*(1+wave*k),r*(z+k*wave)))
        loops.append(loop)
    cap=rings('Jade cap',loops,'518d99',0,'round')
    # 按每朵弯曲的帽面求交，圆斑贴合局部法线。
    tree=W.BVHTree.FromPolygons([(v.co+cap.location)*100 for v in cap.data.vertices],
                                [list(f.vertices) for f in cap.data.polygons])
    for j in range(6):
        a=tau*j/6-.96
        d=V(p)+m@polar(a,r*(.76 if j%2==0 else .61),r*2)
        q,n,_,_=tree.ray_cast(d,-(m@Z))
        s=r*(.125 if j%2==0 else .202)
        bulb(q-n*r*.013,(s,s*.95,.044*r),'ece8d3',n.to_track_quat('Z','Y').to_matrix(),10,'round','Cream spot')
    bulb(V(p)+m@Z*r*1.815,(r*.226,r*.22,r*.05),'f0ead7',m,12,'round','Cream spot')


def caps():
    for p,r,m in (((-13,6,0),39,ry(-.14)@rx(-.12)),((24,7,0),25,ry(.21)@rx(-.06)),((3,-16,0),19,ry(-.12))):
        mushroom(p,r,m)
    for a,l,h in ((3.32,48,18),(2.78,44,10),(-2.04,32,10),(-.18,43,11),(.58,47,22)):
        sprig((-9,6,3),a,l,16,h,14,pick(('67895e','557853','789953')),.11)


def dewberry():
    # 中层托住三簇果实。弧形叶端向外舒展，露珠单独受光。
    for j,(z,h,l,w,n) in enumerate(((24,-18,69,17,11),(34,-9,64,17,8),(45,6,45,16,6))):
        for i in range(n):
            a=tau*i/n+j*.57
            sprig((0,0,z),a,l*rnd(.83,1.08),w*rnd(.87,1.1),h+rnd(-6,8),rnd(8,15),
                  pick((('385b52','305655','47776a'),('497e69','4b7f75','5a8871'),
                        ('659679','759f7d','679777'))[j]),rnd(-.23,.23),rnd(-7,7))
    bulb((0,0,32),(23,24,16),'39584f',I,10,'round','Leaf heart')
    for x,y,z in ((-18,-24,68),(-24,-52,40),(30,-26,58)):
        for j in range(3):
            a=tau*j/3+pi/2
            p=V((x+7.2*cos(a),y+6*sin(a),z+5.7*sin(a)))
            m=rx(.67)@ry(rnd(-.28,.28))
            turn('Bilberry',p,[(h,d) for h,d in ((-7,3),(-5,5.7),(0,7.5),(4,6.5),(6,4.8),
                                            (6.6,2.9),(6.3,1.7),(4.3,1.34))],
                 pick(('615d9e','726baa','6563a1')),12,m,0,'round')
            disk(p+m@Z*5.15,1.64,1.2,'34305f',8,.17,m,'Calyx','round')
    sprig((0,-6,42),-1.23,49,17,1,11,'598b82',.1)
    bulb((12,-42,57),(5.8,5.7,5.9),'64ebfa',I,11,'wisp','Morning dew')


# 两张参考图按行排列。四个沿用编号的模型按 catalog.bounds 约束外形尺寸。
models={
    34:cottage, 6:arch, 35:owl,
    36:lamp, 37:spring, 38:oathblade,
    39:cart, 40:stag, 41:path,
    42:fir, 43:elder, 44:willow,
    13:stump, 11:log, 45:wisp_rock,
    46:caps, 47:dewberry, 25:bells,
}
