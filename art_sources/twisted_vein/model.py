"""扭曲矿脉。复用林间遗迹的厘米制网格工具、法线和顶点遮蔽烘焙。"""
import sys
import bmesh
from pathlib import Path
src=Path(__file__).resolve().parent
sys.path[:0]=[str(src),str(src.parent/'woodland')]
import vein_catalog as pack
import build as W
from build import (V,M,pi,tau,radians,cos,sin,sqrt,atan2,rx,ry,rz,I,Z,polar,
                   geo,rings,box,turn,disk,beam,line,hoop,bulb,prism,sweep,leaf,
                   pick,rnd,boulder,grow_moss)
steel='8294ab'
iron='48536a'
rim='a2afc7'
oak=['9f5d38','b37248','a36843','b8794d','945938']
slate=['676b88','777c96','555e7f','687590','596781','626d8c']
bone='ecd8b7'
front=rx(pi/2)
lights=[]

def rgb(h):
    return V(tuple(bytes.fromhex(h)))

def tint(obj,k,p,t,n,c,index):
    if obj.name=='Ivory relief':
        depth=obj.data.attributes['Hollow'].data[index].value
        c=c.lerp(rgb('493e44'),.95*depth)
    if k=='gem':
        c=rgb('0753a6').lerp(rgb('02e4ff'),min(1,t*1.26))
        c+=V((135,36,9))*max(0,t-.67)*2.9
        if obj.name.startswith('Blue fluorite'):
            c=rgb('005ba9').lerp(rgb('00a6ff'),min(t*1.9,1))
            c+=V((45,57,19))*max(0,1-abs(t-.68)*3)
            c+=V((34,4,5))*max(0,t-.82)*5
    if k=='gold':c=rgb('aa530d').lerp(rgb('ffcc43'),.05+t)+V((49,31,5))
    if k=='cap':
        c=rgb('43dbff').lerp(rgb('6650bc'),t**.72)
        c+=V((23,20,16))*max(0,n.z)
    if k=='stem':c=rgb('a1b7b5').lerp(rgb('79faff'),t)
    if obj.name.startswith('Ivory tooth'):
        c=c.lerp(rgb('8f7367'),.45*max(0,t-.47)*1.8)
    if k=='rock':c+=V((7,9,14))*max(0,n.z)
    if obj.name.startswith('Vein matrix'):
        c=c.lerp(rgb('313b52'),.2*(1-t))
        c+=V((7,11,16))*max(0,n.z)
        c*=1+.036*sin(p.x*.25+p.z*.18)
    if k=='metal':c+=V((18,19,22))*max(0,n.z)
    if obj.name.startswith('Forged crescent'):c+=V((23,25,44))
    for o,r,color in lights:
        delta=o.location*100-p
        c+=color*(max(0,1-delta.length/r)**2*(.47+.68*max(0,n.dot(delta.normalized()))))
    return c

def facet(k,c,n,bevel):
    bright=.48*n.z-.36*n.x-.18*n.y
    c=c*(.93+.29*bright)
    if bevel:c=c.lerp(rgb('fff6ad' if k=='gold' else 'baffff'),.63)
    return c

pack.tint=tint
pack.facet=facet

def stone(x,y,r,h=None,d=None,z=0,cover=0,tilt=None):
    boulder((x,y,z),r,d or r*rnd(.75,.96),h or rnd(.92,1.4)*r,
            rnd(-.45,.45),pick(slate),rnd(-.24,.25) if tilt is None else tilt,cover)

def crystal(p,r,h,lean=0,tip=0,gold=False):
    rot=ry(lean)@rx(tip)@rz(rnd(-.4,.4))
    n=5 if gold else 6
    angles=[(j+rnd(-.12,.12))*tau/n for j in range(n)]
    pts=[polar(a,r*rnd(.91,1.09)) for a in angles]
    ringset=[]
    for z,s,x in ((0,.76,0),(.73 if not gold else .61,1,0),(1,.045,.17)):
        ringset.append([V(p)+rot@(v*s+V((r*x,0,z*h+v.x*.19*(z==.73)))) for v in pts])
    o=rings('Sun gold' if gold else 'Azure prism',ringset,'fcb728' if gold else '19def9',
            min(.72,r*.064),'gold' if gold else 'gem')
    if p[2]==0 or (p[2]==5 and W.parent.name=='vein_adit'):
        o.location.z=p[2]*.01-min(v.co.z for v in o.data.vertices)
    if not gold:lights.append((o,r*5,V((0,93,145))))
    return o

def bloom(x,y,z,r):
    for a,b,d,h in [(-.58,.05,-.65,1.88),(.04,.21,.18,3.32),(.72,.19,.78,2.08),(.03,-.55,-.1,1.31)]:
        crystal((x+a*r,y+b*r,z),r*(.72 if h>2 else .54),h*r,d,.22 if b<0 else -.09)

def reef():
    for x,y,r,h in [(-101,6,36,58),(-68,31,43,128),(-21,53,57,193),(56,57,37,150),
                    (95,35,37,65),(106,0,29,32),(-45,-16,27,73),(-14,7,27,141),
                    (70,-8,20,55),(44,8,24,79),(12,-45,41,37)]:
        stone(x,y,r,h)
    crystal((21,9,63),24,130,.27,.21)
    crystal((30,-4,65),17,86,.91,.13)
    crystal((14,-12,23),13,66,.23,.37)
    crystal((-13,-36,9),8,27,-.28)
    crystal((68,-24,12),7,15,.52)

def studs(p,r,rot=front):
    disk(p,r,3,'47516b',12,.44,rot,'Washer')
    disk(V(p)+rot@Z*2,r*.72,5,rim,6,.72,rot,'Bolt')

def lantern(p,s=1,handle=False):
    def pt(x,y,z):return V(p)+V((x,y,z))*s
    def plate(z,w,h,col,t=1):
        box('Hammered cap',pt(0,0,z),V((w,w,h))*s,col,1.4*s,I,'metal',t)
    plate(5,53,10,iron)
    plate(11,46,4,steel)
    flame=box('Honey glass',pt(0,0,34),V((35,35,48))*s,'ffbd36',2*s,I,'sun',1.1)
    lights.append((flame,154*s,V((240,114,4))))
    for a in [-1,1]:
        for b in [-1,1]:
            beam('Corner',pt(17*a,17*b,9),pt(20*a,20*b,58),5*s,5*s,iron,.73*s,'metal')
    plate(58,56,6,steel)
    plate(67,52,14,iron,.38)
    plate(75,20,7,steel)
    if handle:hoop(pt(0,0,94),17*s,3*s,steel,front,18)
    for x in (-16,16):disk(pt(x,-26,5),2*s,1.8*s,rim,8,.25,front)

def adit():
    # 矿口三道向内收窄的岩壁，底部铺石，尽头保留真实凹腔。
    for j in range(3):
        y=14+j*46
        for side in (-1,1):
            stone(side*(122-j*10),y,44,176-j*17,36,tilt=side*.13)
        stone(0,y,111-j*9,69,39,157-j*14)
    stone(0,143,113,163,23)
    for x,y,r,h in [(-179,12,57,154),(-141,45,65,220),(-35,134,92,283),
                    (68,147,66,224),(137,49,53,209),(171,5,51,127),(211,-7,31,65),
                    (-222,-4,31,39),(185,-53,24,28),(78,-67,17,14),(-84,-80,11,9)]:
        stone(x,y,r,h,54 if h>215 else None,tilt=.05 if h>215 else None)
    for j in range(5):
        for a in range(3):
            box('Paver',((a-1)*56,-48+40*j,3),(55,39,6),pick(slate),1.7,I,'rock')
    for a in (-1,1):
        rot=ry(-a*.105)
        box('Pier',(112*a,-36,99),(37,45,195),pick(oak),3.1,rot,'wood',.91)
        box('Shoe',(121*a,-36,22),(53,57,44),steel,3.1,I,'metal',.92)
        studs((a*121,-65,21),8)
        beam('Brace',(105*a,-28,125),(39*a,-28,197),24,25,'b37238',2.7,'wood')
        for j in (-1,1):
            sweep('Woodcut',[(114*a+8*j,-58,63),(111*a+7*j,-58.1,113),(105*a+9*j,-57.2,162)],
                  [.12,1.18,.1],'744029',5,'wood')
    box('Lintel',(0,-43,205),(291,56,49),'b97745',3.4,I,'wood',.97)
    for j in (-1,1):
        box('Band',(j*105,-43,205),(43,62,56),steel,3,I,'metal')
        studs((j*105,-75,206),11)
    for j in (-1,1):
        sweep('Grain',[(-81,-71,204+j*9),(-19,-71,203+j*12),(29,-71,206+j*10),(79,-71,206+j*11)],
              [.16,.97,.87,.16],'8f512e',5,'wood')
    disk((44,-71,189),5,14,iron,10,.6,front)
    hoop((44,-74,180),9,2.4,iron,front)
    disk((44,-73,174),4,9,steel)
    lantern((44,-73,111),.81)
    bloom(-157,-79,0,32)
    stone(-188,-88,30,17)
    stone(-135,-107,16,10)
    bloom(12,68,5,20)
    bloom(-46,55,5,10)
    bloom(54,42,5,8)

def make(i):
    W.setup(i,pack.code(i))
    lights.clear()
    W.mats['gill']=W.mat('Gill',.88,.06,fire=(.015,.36,.52))
    W.mats.update(gem=W.mat('Crystal',.21,.58,.18,fire=(.002,.065,.11)),gold=W.mat('Native gold',.26,.54,.46))
    models[i-1]()
    W.finish(i,pack)



def spires(pair=False):
    for x,y,r,h in ([(-22,18,43,201),(37,0,28,112)] if pair else [(0,24,34,205),(-46,-21,31,93),(52,-5,27,127)]):
        for j in range(3):
            s=1-.24*j
            z=[0,.29,.62][j]
            loops=[]
            phase=rnd(0,.7)
            for a,b in [(0,1),(.12,.97),(.87,.69),(1,.53 if j<2 else .34)]:
                loops.append([V((x+6*(z+.38*a),y,h*(z+a*.38)))+polar(phase+i*tau/7,r*s*b*rnd(.87,1.08),h*.025*cos(i*2) if a else 0) for i in range(7)])
            o=rings('Basalt column',loops,pick(slate),1.3,'rock')
            if pair and j==1:
                grow_moss(o,lambda p:p.z-h*(.61+.045*sin(p.x*.23))-.37*(p.y-y),r,(x,y,0))
    if pair:
        for x,y,r in [(-63,22,19),(-52,-17,12),(-5,-37,31),(79,2,18)]:stone(x,y,r)
    else:stone(-2,-30,10,7)

def shroom(p,h,r,slant=0,a=0,mint=False):
    m=rz(a)
    def loc(t):return V(p)+m@V((slant*h*t*t,0,h*t))
    path=[loc(t) for t in [0,.12,.36,.63,.84,1]]
    sweep('Bent stem',path,[r*k for k in [.3,.37,.24,.18,.23,.31]],'bcffff',10,'stem',2)
    rot=m@ry(slant*.65)@rx(-.16)
    def pt(x,y,z):return loc(1)+rot@V((x*r,y*r,z*r))
    n=20
    profile=[(-.18,.22),(-.12,.58),(.015,.93),(.064,1),(.135,.994),(.225,.89),(.47,.62),(.615,.35),(.65,.09)]
    cap=[]
    for z,b in profile:
        cap.append([pt(b*cos(t),b*sin(t),z+b*(.071*sin(3*t+.3)+.047*cos(5*t))) for t in [i*tau/n for i in range(n)]])
    o=rings('Velvet cap',cap,'53dfed' if mint else '6784d6',0,'mint' if mint else 'cap')
    for j in range(10):
        t=j*tau/10
        sweep('Gill',[cap[k][j*2] for k in range(3)],[r*.023,r*.039,r*.012],'52cded',5,'gill',1)
    for j in range(5):
        t=tau*j/5+.1
        c=(cap[5][4*j]+cap[6][4*j])*.5
        bulb(c,V((.14,.12,.045))*r,('aaffeb' if mint else '75def6'),rot@rz(t)@ry(.76),7,'gill','Freckle')
    lights.append((o,2*r,V((0,60,95))))

def arch():
    for a in [-1,1]:
        stone(111*a,1,40,68,53)
        stone(116*a,0,38,83,47,49,tilt=-.24*a)
        stone(147*a,-28,33,56 if a==1 else 43,cover=.28)
        stone(172*a,-39,16,17)
    for j in range(5):
        a=pi*(j+.5)/5
        loops=[]
        for t in [a-pi*.101,a+pi*.101]:
            loops.append([V((cos(t)*b,d,103+sin(t)*b)) for b,d in [(74,-32),(86,-43),(134+rnd(-8,7),-46),(145,-32),(147,35),(135,46),(87,42),(76,35)]])
        o=rings('Vault',loops,pick(slate),6,'rock')
        if j==2:grow_moss(o,lambda p:p.z-227-.34*p.x+7*cos(.14*p.x)+.35*p.y,49,(0,0,0))
    stone(-116,-53,28,16,cover=.13)
    shroom((-109,-58,12),30,19,-.14,mint=True)
    shroom((-95,-56,5),18,12,.1,mint=True)

def cluster(i):
    tall=i==22
    w=48 if i==12 else 67
    stone(0,0,w,46 if tall else 36,42,cover=.24,tilt=-.19)
    for x,y in [(-w,-17),(w*.83,16),(-15,-41),(w*.63,-34)]:stone(x,y,rnd(13,24),rnd(14,27))
    if i==11:
        shroom((21,4,23),93,57,.37)
        shroom((-25,-18,23),48,36,-.32)
        shroom((-42,-37,11),20,14,.12)
        shroom((-6,-37,12),27,11,.25)
    if i==12:
        shroom((0,1,29),62,38,-.07)
        shroom((-31,-21,15),34,21,-.51)
        shroom((32,-8,21),35,23,.4)
    if tall:
        for x,y,h,r,k in [(-4,5,107,38,-.21),(19,1,84,23,.29),(-33,-14,47,22,-.47),(-20,-32,43,14,-.23)]:
            shroom((x,y,23),h,r,k)

def crag(x,y,w,d,h,z,angle,slope):
    # 底足略宽，沿不规则切角向上收，保留清楚的大色面和薄倒角。
    m=rz(angle)
    outline=[(-.97,-.51),(-.62,-1),(.37,-.98),(1,-.40),(.88,.59),(.52,.91),(-.65,.9),(-1,.45)]
    outline=[(a+rnd(-.1,.1),b+rnd(-.10,.10),rnd(.48,.87)) for a,b in outline]
    loops=[]
    for j in range(3):
        ring=[]
        for a,b,k in outline:
            t=[0,k,1][j]
            f=[1,.84,.64][j]
            ring.append(V((x,y,z))+m@V((w*(f*a+.21*t),d*(b*f+.12*t),t*(h+w*slope*f*a+.09*b*d))))
        loops.append(ring)
    o=rings('Vein matrix',loops,pick(['526180','62728c','57637e','717c93','525e78']),0,'rock')
    # 仅在转角明显处磨边，保留自然的断面。
    bm=bmesh.new()
    bm.from_mesh(o.data)
    edges=[e for e in bm.edges if e.calc_face_angle()>.51]
    bmesh.ops.bevel(bm,geom=edges,offset=min(1.45,w*.055)*.01,segments=2,
                     affect='EDGES',clamp_overlap=True,material=1)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    assert all(e.is_manifold and e.is_contiguous for e in bm.edges)
    bm.to_mesh(o.data)
    bm.free()
    o.data.update()

def shard(p,r,h,lean,tilt,crown):
    m=ry(lean)@rx(tilt)@rz(rnd(-.34,.34))
    outline=[polar(tau*j/6+.12,r*rnd(.94,1.08)) for j in range(6)]
    loops=[]
    for z,k in [(0,.84),(1-crown,1),(1,.034)]:
        loops.append([V(p)+m@(v*k+V((-.085*r*z,0,h*z+(.095*v.y if k==1 else 0)))) for v in outline])
    o=rings('Blue fluorite',loops,'10e2ff',min(.74,r*.057),'gem')
    # 切面中段只增加涂色采样点，不添加几何棱线。
    if h>30:
        bm=bmesh.new()
        bm.from_mesh(o.data)
        edges=[e for e in bm.edges if e.calc_length()>h*.0048]
        bmesh.ops.subdivide_edges(bm,edges=edges,cuts=1,use_grid_fill=True)
        bm.to_mesh(o.data)
        bm.free()
        o.data.update()
    if p[2]==0:o.location.z=-min(v.co.z for v in o.data.vertices)
    lights.append((o,r*4.15,V((0,78,133))))

def azure():
    for spec in [(-43,12,31,29,57,0,.29,-.14),(24,27,31,24,78,0,-.13,-.25),
                 (55,13,21,26,45,0,.29,.19),(-3,10,43,33,47,0,-.18,.17),
                 (-26,-21,26,23,47,0,-.18,.24),(34,-8,22,25,59,0,.21,-.24),
                 (23,-36,22,18,30,0,-.16,.12),(-45,-38,20,18,18,0,.34,-.17),
                 (50,-29,17,19,16,0,-.19,.14)]:
        crag(*spec)
    for x,y,z,r,h,k,t,top in [(-9,8,30,22,92,-.08,.015,.29),
            (5,-12,10,13.1,68,.17,.17,.21),(15,18,53,11.5,36,.5,.18,.31),
            (-32,-7,43,10.5,32,-.47,.14,.42),(-23,-23,44,6.5,11,-.13,.2,.28),
            (24,-38,22,10.6,24,.27,.20,.4)]:
        shard((x,y,z),r,h,k,t,top)

    crag(8,-27,16,12,28,0,-.25,-.1)

def ores():
    for x,y,r,h in [(-51,4,24,45),(-31,24,27,77),(22,26,36,85),(51,3,24,40),
                    (-46,-23,20,28),(-7,-17,31,51),(39,-24,19,34)]:
        stone(x,y,r,h)
    for x,y,z,r,h,k in [(-11,1,45,26,83,-.13),(-35,-8,33,13,31,-.65),(25,-3,36,15,44,.48),
                        (41,-25,25,11,18,.37),(-3,-42,24,12,18,.19),(-47,6,29,12,33,-.33)]:
        crystal((x,y,z),r,h*.81,k,.35,True)

def crate():
    for j in range(4):
        m=rz(pi*j/2)
        for k in [-1,0,1]:
            box('Plank',m@V((k*27,-41,46)),(26.8,8,73),pick(oak),1.2,m,'wood')
        for z in [8,87]:
            box('Frame',m@V((0,-46,z)),(92,15,16),'ba7b50',1.6,m,'wood')
            box('Clasp',m@V((46,-46,z)),(21,21,21),steel,1.5,m,'metal')
            for t in (0,pi/2):
                disk(m@V((46+11*sin(t),-46-11*cos(t),z)),3.5,3,rim,7,.43,m@rz(t)@front)
        box('Upright',m@V((-46,-46,47)),(15,15,76),'a86942',1.4,m,'wood')
        box('Cross brace',m@V((0,-49,47)),(12,8,96),'9d633d',1.2,m@ry(.70),'wood')
    box('Bottom',(0,0,7),(83,83,11),pick(oak))
    stone(0,0,32,79,32)
    bloom(1,2,64,20)
    crystal((66,-15,0),18,44,.14)
    crystal((76,-37,0),12,19,.3)

def barrel():
    for j in range(12):
        a=tau*j/12
        rings('Curved stave',[[polar(a+u*pi/12,r+dr,z) for u,dr in [(-.99,-8),(-.99,0),(.99,0),(.99,-8)]] for z,r in [(0,42),(25,48),(62,51),(102,47),(124,41)]],pick(oak),.97,'wood')
    for z,r,h in [(19,49,13),(98,50,15),(122,42,5)]:
        turn('Iron hoop',(0,0,z),[(-h/2,r-5),(-h/2,r+1),(h/2,r+1),(h/2,r-5)],steel,16,I,1,'metal',True)
        if z<120:
            for j in range(8):disk(polar(j*pi/4,r+1,z),2.5,2,rim,7,.5,rz(j*pi/4+pi/2)@front)
    for z in [5,116]:
        disk((0,0,z),39,6,'b3754a',16,1,I,'Lid','wood')
        for x in [-20,0,20]:
            box('Seam',(x,0,z+3),(1,sqrt(34**2-x*x)*2,.7),'653b29',.17)
    disk((0,0,120),7,4,steel,8)

def sack():
    profile=[(0,29),(5,41),(21,49),(42,44),(62,32),(76,16),(82,16),(94,26),(103,31),(104,25),(91,17),(84,10)]
    rings('Gathered canvas',[[polar(t,r*(1+(.085 if z>61 else .035)*cos(7*t)),z+(3.8*cos(7*t) if z>89 else 0)) for t in [i*tau/28 for i in range(28)]] for z,r in profile],'c49a70',0,'round')
    for j in range(2):
        turn('Tie',(0,0,76+j*5),[(3.6*sin(a),19+3.6*cos(a)) for a in [i*pi/3 for i in range(6)]],'87603d',22,I,0,'round',True)
    for a in (1,-1):
        sweep('Badge',[(a*16,-45,26),(0,-46,42),(-a*12,-35,58)],2.6,'494156',6,'matte')
        sweep('Stamp',[(-a*3,-36,61),(-a*10,-38,55),(-a*20,-38,46)],[1,4,1],'494156',6,'matte')


def cart(spill):
    # 四块外张木壁，内面也可从倾倒车厢里看见。
    box('Bed',(0,0,38),(118,86,12),'754635',1.7,I,'wood')
    for a in (-1,1):
        for j in range(3):
            z=53+19*j
            box('Side plank',(0,a*(41+j*3),z),(114+j*6,9,19),pick(oak),1.05,rx(-a*.16),'wood')
            box('End plank',(a*(54+3*j),0,z),(9,77+j*6,19),pick(oak),1.05,ry(a*.16),'wood')
        box('Lip',(0,a*50,106),(148,14,16),steel,1.6,I,'metal')
        box('Lip',(a*67,0,106),(14,87,16),steel,1.6,I,'metal')
        box('Axle block',(a*39,0,24),(13,89,20),iron,1,I,'metal')
        disk((a*39,0,21),6,119,iron,10,.5,front)
        for b in (-1,1):
            box('Strap',(61*a,46*b,71),(14,13,72),iron,1.25,ry(a*.16)@rx(-b*.15),'metal')
            for z in [48,106]:
                disk(((58 if z==48 else 67)*a,b*(48 if z==48 else 57),z),4,6,rim,7,.6,front)
            p=V((a*39,53*b,21))
            rot=rx(-b*pi/2)
            turn('Wheel',p,[(-7,15),(-7,21),(5,21),(8,19),(8,15)],steel,16,rot,1,'metal',True)
            disk(p,16,9,'574a44',16,1,rot,'Hub','wood')
            disk(p+V((0,6*b,0)),8,7,iron,10,.6,rot)
            disk(p+V((0,10*b,0)),5,3,rim,6,.4,rot)
    if not spill:
        stone(0,0,44,49,34,z=39)
        bloom(0,0,82,22)
        for j in range(10):
            a=j*tau/10
            crystal((38*cos(a),29*sin(a),72),rnd(8,14),rnd(22,44),.28*cos(a),-.2*sin(a))
        return
    rot=ry(-pi/2)@rz(pi/2)
    for o,c,k in W.parts:
        o.location=rot@o.location+V((1.14,0,.645))
        o.data.transform(rot.to_4x4())
    for x,y,z,r in [(38,6,8,30),(3,18,8,22),(-1,-19,3,20),(-21,0,0,17),(-56,-16,0,16),(-54,11,0,9),(-79,26,0,8),(-20,-50,0,9),(10,-7,33,17),(30,14,49,15)]:
        crystal((x,y,z),r,r*1.59,0,0,True)

def tracks(broken):
    for j in range(2 if broken else 3):
        x=j*68-68
        rot=rz(.1 if broken and j==0 else 0)
        box('Sleeper',(x,0,7),(28,141,14),pick(oak),1.53,rot,'wood')
        for b in (-1,1):
            for side in (-1,1):
                p=V((x,b*37+side*13,14))
                box('Clip',p,(14,10,4),iron,.8,I,'metal')
                disk(p+Z*3,4,4,steel,6,.46)
    for y in (-37,37):
        if broken and y<0:
            for w,z,dz in [(10,16,4),(5,22,10),(8,29,5)]:
                loops=[]
                for j in range(9):
                    t=j/8
                    rot=rz(.58-t*1.12)
                    pos=V((-13+149*t,y-17+46*t*(1-t),z+13*sin(pi*t)))
                    loops.append([pos+rot@V((0,a*w,b*dz*.5)) for a,b in [(-1,-1),(1,-1),(1,1),(-1,1)]])
                rings('Bent rail',loops,steel,.7,'matte')
            continue
        for w,z,dz in [(21,16,4),(10,22,10),(17,29,6)]:
            box('Rail',(-20 if broken else 0,y,z),(168 if broken else 209,w,dz),steel,1.15,I,'matte')
    if broken:
        box('Splintered sleeper',(117,-40,7),(29,64,14),'875539',1.4,rz(.16),'wood')
        for j in range(3):
            m=rz(-.62+j*.47)
            box('Splinter',(90+j*11,21,9),(12,46,13),pick(oak),1.2,m@rx(.12),'wood',.83)
        box('Broken tie',(-72,-50,8),(13,51,16),pick(oak),1,rz(-.2),'wood')
    else:
        stone(-7,-82,12,9)
        stone(-41,-88,6,5)

def buffer():
    # 横梁保留端面起伏，腿脚按真实斜度削平底面。
    def section(x,y,z,w,d):
        return [V((x+a*w/2,y+b*d/2,z)) for a,b in [(-1,-1),(1,-1),(1,1),(-1,1)]]
    for x in (-60,60):
        rings('Raked feet',[section(x,-35+.4*z,z,29,31) for z in [0,73]],'905c3f',1.85,'wood')
        prism('Rear strut',(x,0,0),[(48,0),(89,0),(89,11),(19,82),(-5,65)],28,
              'af7041',2.1,rz(pi/2)@rx(pi/2),'wood')
        # 放在支脚内侧的两根半埋枕木。
        box('Chock',(x+5,36,8),(30,49,16),'755546',2.9,I,'wood',.82)
        for u in [-9,-4,7]:
            nodes=[(x+u+rnd(-1,1),-50.42+.4*z,z) for z in [rnd(2,13),17,31,44,rnd(50,56)]]
            sweep('Fibre',nodes,[.16,.39,.55,.41,.13],pick(['7b4b32','9f663e','854e2e']),5,'wood')
        for u in [-6,4]:
            sweep('Checks',[(x+u+z*.08,89,z) for z in [1,4,6,9]],
                  [.14,.82,.53,.12],'69412e',5,'wood')
        for j in (-1,1):
            sweep('Worn brace',[(x+j*13.92,78-t,9+t*.91) for t in [0,12,27,44,58]],
                  [.12,.94,.81,.44,.14],'bd7f47',5,'wood')
        # 上箍裹住横梁，下箍顺支腿倾斜，两个铆钉分别铆在金属上。
        box('Saddle',(x,0,90),(34,42,36),'7889a3',2.05,I,'metal')
        rings('Lower cuff',[section(x,-35+.4*z,z,36,39) for z in [54,76]],'687e9a',1.75,'metal')
        for z,y in [(90,-22),(65,-29)]:
            disk((x,y,z),4.7,4,'91a1b7',6,.88,front if z==90 else rx(1.95),'Square nail')
    for j in [-1,1]:
        box('Bumper plank',(0,0,90+j*7.64),(208 if j==1 else 204,35,15.4),
            'ac6941' if j==1 else 'a2613b',1.8,I,'wood',.995)
    for j in [-1,1]:
        for k in [-1,1]:
            sweep('Growth line',[(x,j*17.46,90+7*k+rnd(-2,2)) for x in [-99,-52,-19,8,19,46,99]],
                  [.13,.31,.55,.73,.40,.27,.08],'804529',5,'wood',1)
    for j in [-9,4]:
        sweep('Top grain',[(x,j+rnd(-1.5,1.5),105.28) for x in [-101,-46,-22,21,52,98]],
              [.07,.13,.35,.34,.18,.1],'945331',5,'wood')
    for j in [-1,1]:
        sweep('Heart check',[(103.9*j,1,90),(103.9*j,2,94),(103.9*j,5,103)],[1.2,.7,.16],'693d2b',5,'wood')

def post():
    stone(-14,0,32,36)
    stone(16,-15,26,21)
    stone(1,-37,17,15)
    box('Post',(-12,0,98),(34,34,190),'a46738',2.4,I,'wood',.94)
    box('Foot',(-12,0,28),(46,46,34),steel,2,I,'metal')
    beam('Bracket',(-13,0,105),(40,0,159),14,15,'ae713d',1.3,'wood')
    box('Arm',(30,0,162),(124,26,23),'bb7946',2,I,'wood')
    box('Strap',(64,0,161),(19,32,30),steel,1.8,I,'metal')
    studs((64,-17,161),5)
    hoop((64,0,139),8,2.4,iron,front)
    lantern((64,0,72),.79)
    for z in [137,178]:
        turn('Binding',(-12,0,z),[(4*sin(a),24+4*cos(a)) for a in [j*pi/3 for j in range(6)]],'d3aa78',10,I,0,'round',True)
    for a in (-1,1):
        sweep('Hemp',[(-12-17*a,-13,138),(-12,-20,159),(-12+16*a,-14,176)],3.9,'e0be91',8)
        for j in range(5):
            t=(j-2)/2
            bulb((-12+16*a*t,-20+6*t*t,157+t*18),(4.4,4.6,4.8),'d2ac7b',n=6)
    sweep('Grain',[(-16,-17,44),(-14,-17,77),(-18,-16,124)],[.13,1,.13],'81462c')

def tool():
    # 岩台由几块倾斜的断面咬合，前沿保留小晶簇的落脚处。
    crag(-8,12,50,44,66,0,.04,-.14)
    crag(-11,10,44,40,66,26,.2,-.13)
    crag(34,22,23,27,69,0,.1,.26)
    crag(-47,-7,23,20,35,0,.09,-.11)
    crag(48,3,16,20,31,0,-.24,.15)
    crag(-15,-24,29,20,39,0,.42,-.18)
    # 两端保持宽钝外轮廓，内外两道弧线分别取样。
    m=rx(-.30)@ry(-.46)
    origin=V((-9,-30,106))
    def at(z):return origin+m@Z*z
    turn('Maple',origin,[(-118,11),(-115,12.5),(-103,12.2),(-66,10.8),
         (-25,10.7),(-9,11.7),(23,11.7),(26,10.8)],'bd7b48',12,m,1.15,'wood')
    turn('Leather grip',origin,[(-109,12.55),(-70,11.5)],'945847',12,m,1.2,'matte')
    for z,r in [(-104,13.25),(-83,12.7),(-73,12.3)]:
        disk(at(z),r,7 if z!=-83 else 3,'617b9d',12,.76,m,'Ferrule','metal')
    # 轮廓有意保留厚重的端部和浅棱线。
    loops=[]
    for x in [-82,-76,-63,-47,-28,-12,12,28,47,63,76,82]:
        u=abs(x)/82
        top=15-27*u*u
        base=-14.5-7.5*u*u
        d=10.5-3*u
        loops.append([origin+m@V((x,y,z)) for y,z in [(-d+2,base),(-d,base+2),
                      (-d,top-2),(-d+2,top),(d-2,top),(d,top-2),(d,base+2),(d-2,base)]])
    rings('Forged crescent',loops,'abbad0',.88,'metal')
    box('Socket',origin,(29,29,32),'93a8c5',2.2,m,'metal')
    disk(origin+m@V((0,-15,0)),5.8,4,'9baec7',7,.86,m@front)
    for x,y,r,h,k in [(-32,-44,10,27,-.06),(-46,-45,8,10,-.30),(-19,-44,8.6,12,.21)]:
        shard((x,y,0),r,h,k,.04,.36 if h>20 else .28)

def ribs():
    for j in range(3):
        r=40-6*j
        p=V((j*33-33,0,0))
        sweep('Rib',[p+V((0,-r*cos(t),r*(1+sin(t)))) for t in [-1.52,-1.04,-.51,0,.51,1,1.48]],
              [6,8,8,7,6,4,1.5],bone,9,'round',2)
    stone(57,-9,16,13)
    for o,c,k in W.parts:
        if o.name.startswith('Rib'):o.location.z-=min(v.co.z+o.location.z for v in o.data.vertices)
    line('Bone',(-49,-54,6),(9,-54,6),5,bone,9)
    for x in [-50,9]:
        for y in [-58,-50]:bulb((x,y,6.844),(7,6,7),bone,n=8)

def skull():
    from bone_relief import sculpt
    for x,y,r,h in [(-40,16,27,30),(21,18,34,29),(-60,-12,18,12),(-32,-25,22,20),
                    (38,-18,17,20),(12,-47,21,16),(-32,-58,8,6),(0,0,31,26),(46,4,25,19),(-20,-36,15,14)]:
        stone(x,y,r,h,tilt=-.13)
    sculpt()

def stump():
    # 青苔沿树皮切边，年轮用独立闭环。
    W.roots(39,8)
    disk((0,0,46),44,91,'69505a',16,1.5,I,'Core','bark')
    for j in range(14):
        a=j*tau/14
        loops=[]
        for h,r in [(0,59),(23,49),(54,40),(94,42)]:
            loops.append([polar(a+k*pi/14,r+d,h) for k,d in [(-1,-5),(-.97,5),(-.60,9),(.63,8),(.98,6),(.99,-5)]])
        o=rings('Fluted bark',loops,pick(['68505a','75564c','735353','594752']),1,'wood')
        if j in [9,10,11,12]:
            grow_moss(o,lambda p:p.z-83+12*cos(.172*p.x)+14*sin(.11*p.x),18,(0,0,0))
    for j,(o,c,k) in enumerate(W.parts):
        if o.name.startswith('Buttress'):
            W.parts[j]=(o,'69535a',k)
    disk((0,0,91),39,5,'ce9f78',24,.9,I,'Cut','wood')
    for r in [10,23,35]:
        turn('Ring',(-2,0,93.5),[(-.5,r-1),(.3,r-1),(.5,r),(.2,r+1),(-.4,r+1)],'996951',26,I,0,'wood',True)
    for a in [2.7,3.3,4.03,.39]:
        for j in range(4):
            leaf(polar(a,57,10),a+(j-2)*.5,39,12,4+j*8,11,pick(['318a8c','276c78','43898e']))
    for x,y,h,r,d in [(60,-5,52,24,.27),(66,-26,31,12,.34),(31,-68,36,18,.12),(54,-70,18,11,.27)]:
        stone(x,y,15,13)
        shroom((x,y,9),h,r,d)
models=[adit,reef,spires,arch,crate,barrel,sack,lambda:lantern((0,0,0),1,True),
        lambda:cart(False),lambda:cart(True),lambda:cluster(11),lambda:cluster(12),
        lambda:tracks(False),lambda:tracks(True),lambda:buffer(),ores,azure,
        lambda:skull(),lambda:ribs(),lambda:tool(),lambda:post(),lambda:cluster(22),lambda:stump(),lambda:spires(True)]
if __name__=='__main__':
    for i in [int(n) for n in sys.argv[sys.argv.index('--')+1:]] or range(1,len(pack.items)+1):
        make(i)
