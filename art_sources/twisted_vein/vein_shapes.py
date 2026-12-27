"""两代矿脉共用的矿岩、木作、卷曲晶体和菌盖。厘米建模，涂装使用 sRGB 色号。"""
import build as W
from build import (V,pi,tau,cos,sin,ry,rx,rz,polar,I,Z,rings,turn,sweep,
                   bulb,rnd,pick,boulder)
steel='7388ae'
iron='46577d'
rim='a3b9d5'
oak=['a75f36','ba7540','ac6237','bd7441','9d572e']
slate=['525f8a','64759d','485881','63739e','52608a','546893']
brass='e5a24f'
bone='ecd8b7'
front=rx(pi/2)
lights=[]

def rgb(h):
    return V(tuple(bytes.fromhex(h)))

def hemp_twist(index):
    return cos(tau*(index%15)/5-1.49*(index//15))


def tint(obj,k,p,t,n,c,index):
    if obj.name=='Ivory relief':
        depth=obj.data.attributes['Hollow'].data[index].value
        c=c.lerp(rgb('493e44'),.95*depth)
    if k=='gem':
        c=rgb('004482').lerp(rgb('02dff5'),min(1,t*1.38))
        c+=V((91,34,15))*max(0,t-.72)*3.5
        c+=V((8,23,12))*max(0,-n.x-.22*n.y)
    if k=='gold':
        c=rgb('c26708').lerp(rgb('ffbe1e'),min(1,t*1.25))+V((42,15,2))
    if k=='cap':
        # 蓝绿翻边、紫冠，保留面对光源的浅青高光。
        c=rgb('19dffb').lerp(rgb('8050da'),min(1,max(0,(t-.19)*1.53)))
        c+=V((33,31,24))*max(0,n.z)
    if k=='stem':
        c=rgb('bce9e3').lerp(rgb('36cce8'),t)
        c+=V((10,25,23))*sin(pi*t)
    if k=='sun':
        c=rgb('da4603').lerp(rgb('ffbe13'),max(0,1-abs(t-.56)*1.63))
    if obj.name.startswith('Hemp coil'):
        c*=.92+.21*hemp_twist(index)
    if k=='wood':
        c*=1+.034*sin(p.x*.17+p.z*.21+sin(.076*p.y)*2)
        c+=V((13,7,5))*max(0,n.z)
    if k=='rock':
        c=c.lerp(rgb('243354'),.27*(1-t))
        c+=V((26,32,40))*max(0,n.z)**1.3
        c*=1+.045*cos(p.x*.16+p.z*.24+sin(.28*p.y))
    if k=='metal':
        c+=V((18,20,29))*max(0,n.z)
        c*=.96+.09*t
    if obj.name.startswith('Gathered canvas'):
        c=c.lerp(rgb('704640'),.28*(1-t)**2)
        c+=V((13,11,6))*max(0,n.z)
    if obj.name.startswith('Tie'):
        c*=.92+.14*cos(tau*index/3+.5)
    if obj.name.startswith('Ivory tooth'):
        c=c.lerp(rgb('8f7367'),.45*max(0,t-.47)*1.8)
    if obj.name.startswith('Forged crescent'):c+=V((23,25,44))
    if k in ('gem','gold','rune','sun','gill','cap'):return c
    for o,r,color in lights:
        delta=o.location*100-p
        c+=color*(max(0,1-delta.length/r)**2*(.47+.68*max(0,n.dot(delta.normalized()))))
    return c

def facet(k,c,n,bevel):
    bright=.48*n.z-.36*n.x-.18*n.y
    c=c*(.95+.36*bright)
    if bevel:c=c.lerp(rgb('fff6ad' if k=='gold' else 'baffff'),.63)
    return c

def stone(x,y,r,h=None,d=None,z=0,cover=0,tilt=None):
    boulder((x,y,z),r,d or r*rnd(.75,.96),h or rnd(.92,1.4)*r,
            rnd(-.45,.45),pick(slate),rnd(-.24,.25) if tilt is None else tilt,cover)

def crystal(p,r,h,lean=0,tip=0,gold=False):
    rot=ry(lean)@rx(tip)@rz(rnd(-.4,.4))
    n=5 if gold else 6
    angles=[(j+rnd(-.12,.12))*tau/n for j in range(n)]
    pts=[polar(a,r*rnd(.91,1.09)) for a in angles]
    ringset=[]
    profile=[(0,.75,0),(.39,1,0),(.76,.84,.08),(1,.49,.15)] if gold else [(0,.76,0),(.73,1,0),(1,.045,.17)]
    for z,s,x in profile:
        ringset.append([V(p)+rot@(v*s+V((r*x,0,z*h+v.x*.19*(z==.73 or (gold and z>.4))))) for v in pts])
    o=rings('Sun gold' if gold else 'Azure prism',ringset,'fcb728' if gold else '19def9',
            min(.72,r*.064),'gold' if gold else 'gem')
    if p[2]==0 or (p[2]==5 and W.parent.name=='vein_adit'):
        o.location.z=p[2]*.01-min(v.co.z for v in o.data.vertices)
    if not gold:lights.append((o,r*5,V((0,93,145))))
    return o

def bloom(x,y,z,r):
    for a,b,d,h in [(-.58,.05,-.65,1.88),(.04,.21,.18,3.32),(.72,.19,.78,2.08),(.03,-.55,-.1,1.31)]:
        crystal((x+a*r,y+b*r,z),r*(.72 if h>2 else .54),h*r,d,.22 if b<0 else -.09)

def shroom(p,h,r,slant=0,a=0,mint=False):
    m=rz(a)
    def loc(t):
        sway=0 if mint else sin(t*pi*2)*max(-.28,min(.28,slant))*h*.42
        return V(p)+m@V((slant*h*t-sway,.096*h*sin(t*pi),h*t))
    path=[loc(t) for t in [0,.12,.29,.55,.78,1]]
    sweep('Bent stem',path,[r*k for k in [.3,.37,.24,.18,.23,.31]],'bcffff',10,'stem',2)
    rot=m@ry(slant*.85)@rx(-.22)
    def pt(x,y,z):return loc(1)+rot@V((x*r,y*r,z*r))
    n=20
    profile=[(-.18,.22),(-.12,.58),(.015,.93),(.064,1),(.135,.994),(.225,.89),(.47,.62),(.615,.35),(.65,.09)]
    cap=[]
    for z,b in profile:
        cap.append([pt(b*cos(t),b*sin(t),z+b*(.125*sin(3*t+.3)+.047*cos(5*t))) for t in [i*tau/n for i in range(n)]])
    o=rings('Velvet cap',cap,'53dfed' if mint else '6784d6',0,'gill' if mint else 'cap')
    for j in range(10):
        t=j*tau/10
        sweep('Gill',[cap[k][j*2] for k in range(3)],[r*.023,r*.039,r*.012],'52cded',5,'gill',1)
    for j in range(5):
        t=tau*j/5+.1
        c=(cap[5][4*j]+cap[6][4*j])*.5
        bulb(c,V((.12,.105,.041))*r,('aaffeb' if mint else '75def6'),rot@rz(t)@ry(.76),7,'gill','Freckle')
    loops=[]
    for j,q in enumerate(cap[3]):
        radial=rot@polar(tau*j/n,1)
        loops.append([q+.033*r*(radial*cos(a*pi/3)+(rot@Z)*sin(a*pi/3)) for a in range(6)])
    rings('Cyan frill',loops,'49eaff',0,'gill',True)
    lights.append((o,2*r,V((0,60,95))))

def rounded(w,h,b):
    """矩形截面半宽、半高和四角圆弧。"""
    return [(sx*(w-b+b*cos(a)),sy*(h-b+b*sin(a)))
            for sx,sy in [(1,1),(-1,1),(-1,-1),(1,-1)]
            for a in ([0,pi/4,pi/2] if sx==sy else [pi/2,pi/4,0])]


def rivet(p,r,rot=I,c=brass):
    return turn('Dome rivet',p,[(-.18*r,r),(.25*r,r),(.54*r,.81*r),(.68*r,.44*r)],
                c,10,rot,0,'metal')


def crescent(p,h,r,hand=1,rot=I,rock=False):
    # 从陡峭晶根弯入回勾的月牙，截面沿弧线旋转，尖端继续渐细。
    path=[(0,0,.75,.16),(.11,.25,1,.52),(.28,.45,.92,.64),
          (.38,.63,.79,.22),(.37,.76,.63,-.36),(.29,.88,.46,-.82),
          (.18,.96,.25,-1.13),(.08,1,.047,-1.42)]
    if rock:
        path=[(0,0,1,.05),(.025,.24,.92,.12),(.025,.44,.77,-.16),
              (-.03,.63,.65,-.39),(-.12,.80,.51,-.64),(-.26,.93,.36,-1.02),
              (-.39,.99,.20,-1.31),(-.52,1,.075,-1.63)]
    # 在轮廓急转处插值，棱线沿晶体走向贯通，避免出现横向白箍。
    controls=[V(v) for v in path]
    stations=[]
    for i in range(len(controls)-1):
        a,b,d,e=(controls[max(i-1,0)],controls[i],controls[i+1],controls[min(i+2,len(controls)-1)])
        stations.extend([b, (b+d)*.5625-(a+e)*.0625])
    stations.append(controls[-1])
    loops=[]
    for x,z,s,tilt in stations:
        pivot=V(p)+rot@V((hand*h*x,0,h*z))
        cross=rot@ry(hand*tilt)
        hexagon=[polar(pi/6+j*tau/6,r*s*(1+.06*sin(j*13))) for j in range(6)]
        loops.append([pivot+cross@v.lerp(hexagon[(j+u)%6],.052) for j,v in enumerate(hexagon) for u in (-1,1)])
    o=rings('Basalt hook' if rock else 'Crescent crystal',loops,
            '6679a6' if rock else '00ccf0',0,'rock' if rock else 'gem')
    if not rock:lights.append((o,r*4.4,V((0,78,135))))
    return o


def wave_beam(p,length,depth,height,wave,rot=I):
    """沿实际梁身分出两层木料，起伏同时带动正面纹理和顶面裂纹。"""
    def at(t,y,z):
        return V(p)+rot@V((length*t/2,y,z+wave*sin(t*pi)*(.80+.20*cos(pi*t))))
    steps=[-1,-.98]+[j/10 for j in range(-9,10)]+[.98,1]
    for side in (-1,1):
        loops=[]
        for t in steps:
            factor=.88 if abs(t)==1 else 1
            loops.append([at(t,y*factor,height*.25*side+z*factor) for y,z in rounded(depth*.5,height*.25,height*.052)])
        rings('Twisted oak',loops,'ac5d31' if side<0 else 'c37a40',0,'wood')
        for face in (-1,1):
            path=[at(t,face*depth*.5,height*(side*.25+.041*sin(7*t+side))) for t in steps[1:-1]]
            sweep('Rippled grain',path,[height*(.004+.017*(1-abs(t))) for t in steps[1:-1]],'884625',5,'wood',1)
    for y in (-.25,.12):
        path=[at(t,depth*(y+.037*cos(6*t)),height*.5) for t in steps[1:-1]]
        sweep('Crown grain',path,[height*(.004+.018*(1-abs(t))) for t in steps[1:-1]],'95522a',5,'wood',1)


def cleft(p,scale=1):
    """按同一条裂口的两岸分别塑岩，荧光脉藏在岩唇之后。"""
    levels=[(-67,0,0,105),(-57,-4,17,117),(-29,-9,31,120),(-4,-11,49,121),
            (8,-10,65,112),(21,-7,78,102),(40,2,87,96),(50,16,96,87),(41,33,101,75)]
    def at(x,y,z):return V(p)+scale*V((x,y,z))
    for side in (-1,1):
        loops=[]
        for j,(x,y,z,w) in enumerate(levels):
            wall=side*w
            lip=x+side*(5+2.1*sin(.76*j))
            edge=[(lip,y+5),(lip+side*5,y),(lip*.50+wall*.50,y-4+5*cos(1.7*j)),
                  (wall-side*6,y+12),(wall,53),(wall-side*13,75),(lip+side*4,79)]
            loops.append([at(u,v,z) for u,v in edge])
        rings('Fissured basalt',loops,'576e98' if side==1 else '63769d',0,'rock')
    path=[at(x,y+5,z) for x,y,z,w in levels]
    sweep('Fissure mantle',path,[scale*r for r in (5,8,9,8,7,6,5,5,4)],'057fba',8,'gem',2)
    light=sweep('Fissure core',[q+V((0,-4.2*scale,0)) for q in path],
                [scale*r for r in (2,4,4,4,3.6,3,2.7,2,.5)],'41eaff',7,'rune',2)
    lights.append((light,91*scale,V((0,83,146))))
