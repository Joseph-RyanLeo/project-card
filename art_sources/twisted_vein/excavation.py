"""带回钩、裂隙和旋涡的矿具。独立资产按委托参考顺序登记。"""
import build as W
from build import (V,pi,tau,sin,cos,sqrt,rx,ry,rz,I,Z,polar,rings,box,turn,disk,
                   beam,sweep,prism,pick,rnd)
from vein_shapes import (steel,iron,rim,oak,slate,brass,front,lights,stone,crystal,
                         shroom,crescent,wave_beam,rounded,rivet,cleft,hemp_twist)

def sleeper(p,rot,w=128):
    """枕木顺着弯轨的切线转向，铆钉落在钢轨两侧。"""
    def at(x,y,z):return V(p)+rot@V((x,y,z))
    box('Oak tie',at(0,0,7),(28,w,14),pick(oak),2,rot,'wood')
    for x in (-7,4):
        path=[at(x+1.3*sin(t*4+x),t*w*.475,13.97) for t in (-1,-.57,-.09,.32,.68,1)]
        sweep('Cleft grain',path,[.12,.51,.75,.52,.37,.06],'7f4525',5,'wood',1)
    for y in (-42,-17,17,42):
        disk(at(0,y,14),5.8,2.5,iron,10,.43,rot,'Cup washer')
        rivet(at(0,y,15),4.75,rot)


def gate():
    # 矿门有内拱、背墙和延伸进洞的真实铁轨。
    for k in range(3):
        y=8+39*k
        for a in (-1,1):
            stone(a*(96-8*k),y,42,141-10*k,32,tilt=.07*a)
        if k:
            stone(0,y,90,64,38,111-8*k,tilt=.08)
    stone(0,107,102,172,33)
    for x,y,r,h in [(-108,45,45,154),(-126,-2,32,103),(-150,-23,22,57),
                    (-107,-60,17,42),(-94,-77,16,17),(108,45,54,161),
                    (121,-7,39,91),(153,10,19,48),(112,-61,28,27),(153,-41,14,13),
                    (-47,88,49,215),(38,88,53,193)]:
        stone(x,y,r,h)
    cleft((0,-19,128),1.04)
    stone(-29,54,50,71,41,z=181,tilt=.07)
    stone(-83,44,34,52,36,z=170,tilt=-.15)
    for a in (-1,1):
        box('Sloping support',(a*78,-48,73),(34,42,146),'aa673c',2.6,ry(-.056*a),'wood',.96)
        for u in (-7,6):
            sweep('Hewn fibres',[(a*(81-.05*z)+u+1.2*sin(.14*z),-68.7,z)
                                 for z in (6,24,42,67,89,105)],[.05,.61,.92,.48,.8,.06],'7f4026',5,'wood',1)
        box('Iron collar',(a*76,-48,110),(42,50,24),steel,2.6,I,'metal')
        rivet((a*76,-73,110),6.5,front)
        box('Tenon cap',(a*75,-49,148),(35,62,51),'b37043',4,ry(-.11*a),'wood')
    wave_beam((0,-52,149),168,41,36,26)
    for y in (-111,-70,-30,10,50):
        box('Sleeper',(0,y,5),(101,21,10),'9e5c32',1.4,I,'wood')
        for x in (-39,39):rivet((x,y,10),2.8)
    for x in (-27,27):
        box('Guide rail',(x,-35,16),(13,205,14),steel,1.9,I,'metal')
    box('Inky floor',(0,28,2),(135,123,5),'213656',1,I,'rock')
    # 冷光流进洞底，轨道从暗部伸出。
    path=[(-15,17,129),(-31,10,106),(-49,7,79),(-51,10,48),(-43,14,27),(-30,22,12)]
    core=sweep('Gallery rift',path,[1,4,6,6,4,1],'10bce8',8,'rune',3)
    lights.append((core,127,V((0,104,173))))
    for spec in [(109,-43,5,17,80,.27),(128,-45,4,13,64,.73),(97,-56,6,10,37,-.28)]:
        x,y,z,w,h,lean=spec
        crystal((x,y,z),w,h,lean,.18)


def moon_cart():
    # 偏载的岩料车比原蓝晶斗车狭长。外侧木板及轮框都顺着裂口抬起。
    box('Carriage',(0,0,44),(167,95,14),'77432a',2,I,'wood')
    for sign in (-1,1):
        axle=sign*55
        disk((axle,0,24),8,131,iron,10,.82,front,'Axle')
        box('Axle box',(axle,0,34),(21,93,17),iron,2,I,'metal')
        for face in (-1,1):
            m=rx(-face*pi/2)
            p=V((axle,face*57,24))
            disk(p,23.8,15,steel,22,2,m,'Wheel')
            disk(p+m@Z*7,18.6,3,'384765',20,.8,m,'Recess')
            disk(p+m@Z*9,10,5,'a26840',16,.86,m,'Hub')
            rivet(p+m@Z*11,7,m)
        for k in range(3):
            box('Sideboard',(0,sign*(46+2*k),61+k*22),(172+6*k,10,22),pick(oak),1.6,rx(-.094*sign),'wood')
            box('Tailgate',(sign*(81+3*k),0,61+k*22),(10,92+4*k,22),pick(oak),1.54,ry(.13*sign),'wood')
            for x in (-21,35):
                y=sign*(51+2*k)
                sweep('Side grain',[(x+t*43,y,61+k*22+3*sin(4*t)) for t in (-1,-.4,0,.68,1)],
                      [.12,.55,.83,.44,.06],'874623',5,'wood',1)
        box('Chassis',(0,sign*48,45),(179,13,14),iron,1.7,I,'metal')
        box('Rim',(sign*91,0,121),(16,104,16),steel,1.8,I,'metal')
        if sign==1:
            box('Rail',(0,55,121),(178,16,16),steel,1.7,I,'metal')
        else:
            for x,w in [(-41,97),(57,64)]:
                box('Split rail',(x,-55,121),(w,16,16),steel,2,I,'metal')
            path=[(-41,-52,52),(-19,-56,66),(9,-58,86),(17,-59,108),(17,-57,127),(34,-46,137)]
            sweep('Prismatic cleft',path,[.3,3,6,8,7,1],'0dc4ee',8,'gem',3)
        for b in (-1,1):
            box('Corner post',(sign*86,50*b,82),(14,15,84),steel,1.55,ry(.106*sign)@rx(-b*.1),'metal')
            box('Bronze shoe',(sign*91,55*b,121),(23,24,23),'ac7956',2.5,I,'metal')
            rivet((sign*91,55*b,132),4)
            rivet((sign*91,67*b,121),4,rx(-b*pi/2))
            rivet((sign*102,55*b,121),4,ry(sign*pi/2))
    for x,y,r,h in [(-55,18,25,89),(-57,-18,19,76),(-11,12,28,105),(-14,-18,21,88),(37,14,25,93),(61,-17,22,76)]:
        stone(x,y,r,h,d=min(21,r*.88),z=50)
    crescent((41,-10,100),94,16)
    crystal((22,-8,99),14,74,.25)
    crystal((24,-27,105),10,52,.85,.46)
    crystal((6,-35,100),8,39,.16,.32)


def rails(coiled=False):
    # 平面回弯和向上卷翘各用一组导线，成对钢轨共享截面与连接尺寸。
    for x in (-98,-36,26,88) if coiled else (-145,-84,-23,38):
        sleeper((x,0,0),I)
    if not coiled:
        for t in (.77,1.50):
            sleeper((38+91*sin(t),91-91*cos(t),0),rz(t))
    for side in (-1,1):
        frames=[]
        def add(p,m):frames.append((V(p),m))
        y=side*30
        if coiled:
            for i in range(19):
                u=i/18
                add((-124+213*u,y+10*sin(u*pi)**2,22.5),rz(.15*sin(2*u*pi)))
            r=34 if side==-1 else 24
            for j in range(1,31):
                t=j*3.77/30
                add((89+r*sin(t),y,22.5+r*(1-cos(t))),ry(-t))
        else:
            for x in (-167,-144,-89,-32,38):add((x,y,22.5),I)
            for j in range(1,28):
                t=j*2.04/27
                rise=31*max(0,(t-1.50)/.54)**2
                add((38+(91-y)*sin(t),91-(91-y)*cos(t),22.5+rise),rz(t)@ry(-.81*rise/31))
        loops=[]
        for j,(p,m) in enumerate(frames):
            if j in (0,len(frames)-1):
                offset=m@V(((-1 if j==0 else 1)*1.45,0,0))
                cap=[p+offset+m@V((0,u,v)) for u,v in rounded(6.1,7.1,1.35)]
                if j==0:loops.append(cap)
            loops.append([p+m@V((0,u,v)) for u,v in rounded(7.5,8.5,2.3)])
            if j==len(frames)-1:loops.append(cap)
        rings('Rolled rail',loops,steel,0,'metal')
        if not coiled and side<0:
            path=[p+m@V((0,-7.4,1)) for p,m in frames[-18:]]
            glow=sweep('Luminous seam',path,[.18+2.1*sin(pi*j/17) for j in range(18)],'14d5fc',6,'rune',1)
            lights.append((glow,61,V((0,72,127))))


def winch():
    axis=ry(pi/2)
    for a in (-1,1):
        x=a*68
        box('Footing',(x,0,9),(44,83,18),steel,2.8,I,'metal')
        rivet((x,-41,9),5,front)
        rings('Oak trestle',[[V((x+u,v,z)) for u,v in rounded(w,d,2.7)]
                             for z,w,d in [(15,16,36),(85,14,21),(123,14,23)]],
              'a76337',1.2,'wood')
        for u in (-7,4):
            sweep('Fibre',[(x+u, -36,17),(x+u+1,-32,35),(x+u-1,-27,57),(x+u,-22,82)],
                  [.15,.93,.52,.08],'804026',5,'wood')
        box('Wedge',(x,0,107),(32,58,45),'bb7440',4.8,I,'wood')
        box('Peg',(x,0,129),(23,46,4),'cd8854',1.5,I,'wood')
        for j in (-1,1):box('Check',(x+j*6,0,131),(1.1,44,.55),'855239',.18,I,'wood')
        turn('Spool flange',(a*46,0,101),[(-7,29),(-5,35),(5,35),(7,33)],
             steel,22,axis,1.1,'metal')
        disk((a*85,0,101),13,12,iron,16,1.6,axis,'Bearing')
        disk((a*91,0,101),8,13,rim,14,.94,axis,'Pin')
    disk((0,0,101),21,90,'854c2c',20,1,axis,'Windlass','wood')
    # 绳子从同一根螺旋线离开卷筒，接外部的扭环和挂钩。
    path=[]
    for j in range(133):
        t=j/132
        a=t*6*tau
        path.append(V((-36+t*72,-26*cos(a),101-26*sin(a))))
    path += [V(p) for p in [(38,-28,84),(25,-36,69),(9,-43,67),(-8,-45,70),
                              (-17,-48,82),(-9,-47,91),(4,-49,91),(11,-58,80),
                              (13,-68,69),(10,-69,58),(-3,-82,48),(-6,-82,39)]]
    # 三股绳的截面随卷绕距离扭转，外缘和芯线共享一张闭合网格。
    rope=sweep('Hemp coil',path,[5.16]*133+[4.6]*12,'f1bc76',15,'round',2)
    vertices=rope.data.vertices
    for start in range(0,len(vertices),15):
        row=vertices[start:start+15]
        mid=sum((v.co for v in row),V())/15
        for v in row:
            v.co=mid+(v.co-mid)*(1+.12*hemp_twist(v.index))
    rope.data.update()
    turn('Swivel',(-6,-82,37),[(-6,5),(-3,8),(3,8),(5,6)],brass,12,I,.75,'metal')
    sweep('Steel hook',[(-6,-82,34),(-7,-82,28),(-14,-82,19),(-13,-82,10),(-7,-82,5),
                        (1,-82,5),(9,-82,12),(11,-82,20),(9,-82,24)],
          [4.4,5.5,5.4,5.2,4.4,4.1,3.5,2.3,.55],steel,10,'metal',3)
    # 外露摇柄，连杆两端都有转轴和止退铜帽。
    beam('Crank',(97,0,103),(97,-15,70),10,11,steel,2,'metal')
    for y,z in [(0,101),(-15,70)]:
        disk((97,y,z),7.5,12,steel,12,1,axis,'Crank eye')
        rivet((103,y,z),4,axis)
    turn('Ash grip',(123,-15,70),[(-21,7),(-17,9),(17,9),(23,8)],'ae6538',14,axis,1,'wood')
    disk((145,-15,70),10,6,brass,14,1.15,axis,'Grip cap')
    for j in (-1,1):
        sweep('Ash grain',[(x,-23,70+3*j) for x in (106,117,137,142)],[.1,.59,.47,.08],'85432a',5,'wood')


def shaft():
    # 向下收束的四面井壁、底部冷光和梯子都在木框之内。
    for i in range(4):
        m=rz(i*pi/2)
        loops=[[m@V((u*w,y,z)) for u,y in [(-1,-89),(1,-89),(1,-w),(-1,-w)]]
               for z,w in [(1,48),(18,55),(59,73)]]
        rings('Pit lining',loops,'273953',1.64,'rock')
        for j in range(2):
            box('Timber',m@V((0,-88,56+j*14)),(196,29,15),pick(oak),2,m,'wood')
            path=[m@V((x,-102.35,56+j*14+1.7*sin(x*.082))) for x in (-76,-59,-33,-5,22,42,70)]
            sweep('Age checks',path,[.1,.95,.86,.22,.7,.95,.08],'7b3e24',5,'wood',1)
        for y in (-94,-84):
            path=[m@V((x,y+1.5*sin(x*.087),77.24)) for x in (-78,-47,-33,0,26,47,68)]
            sweep('Growth line',path,[.13,.7,.78,.52,1,.73,.08],'8b4728',5,'wood',1)
        box('Foundation',m@V((0,-89,28)),(163,19,39),'844725',2.7,m,'wood')
        box('Base rail',m@V((0,-89,8)),(178,22,14),iron,1.4,m,'metal')
        for sign in (-1,1):rivet(m@V((sign*64,-99,25)),4.1,m@front)
        box('Corner block',m@V((88,-88,25)),(28,28,48),'90502d',2.1,m,'wood')
        box('Square cuff',m@V((88,-88,65)),(42,42,38),steel,3.7,m,'metal')
        box('Bronze key',m@V((88,-88,86)),(17,17,6),brass,1.58,m,'metal')
    beam('Crossbeam',(-86,34,78),(-33,88,78),17,12,'c37a3f',1.6,'wood')
    box('Dark floor',(0,0,3),(151,151,6),'152848',1.9,I,'rock')
    pool=turn('Cold well',(0,0,6),[(-1,47),(0,42),(1,31),(2,18),(3,7)],'09e6fa',24,I,0,'gem')
    spiral=[polar(j*.29,4+j*.75,9.18-.064*j) for j in range(45)]
    sweep('Eddy',spiral,[.13+1.6*sin(pi*j/44) for j in range(45)],'28ecff',7,'rune',1)
    lights.append((pool,138,V((0,138,194))))
    for x in (-20,20):
        beam('Ladder upright',(x,38,5),(x,62,69),6,5,steel,1,'metal')
    for j in range(5):
        box('Rung',(0,39+j*5,11+j*12),(42,6,5),iron,1.1,I,'metal')
    # 井气凝结成两条相反方向的晶旋，外嵌螺旋光丝。
    for size,offset,hand in [(1,V((13,7,2)),1),(.51,V((-29,-14,1)),-1)]:
        profile=[(29,9,6),(23,36,9),(32,61,8),(56,82,10),(56,103,11),
                 (28,121,11),(12,140,11),(15,162,9),(34,174,7.6),
                 (53,170,6),(61,157,5),(54,147,4),(44,149,2.8),(42,155,.64)]
        path=[offset+V((hand*x,9*sin(z*.05),z))*size for x,z,r in profile]
        radii=[r*size for x,z,r in profile]
        o=sweep('Whorl',path,radii,'10daf4',10,'gem',3)
        sweep('Spun light',[p+V((.25,-.91,.09))*r for p,r in zip(path,radii)],
              [r*.107 for r in radii],'4fefff',5,'rune',3)
        lights.append((o,113*size,V((0,74,117))))
    for x,y,z,r,h,tilt in [(61,7,79,6,16,1.13),(63,1,104,7,20,.72),
                             (26,8,139,5,16,-1.14),(31,12,159,5,15,-.64),(-39,-13,77,3,12,.83)]:
        crystal((x,y,z),r,h,tilt)


def long_pick():
    # 横放的长镐，两刃渐尖，分出刃脊和斜面。镐头与柄之间留出包铁。
    loops=[]
    for j in range(-14,15):
        t=j/14
        w=13*(1-t*t)+.5
        h=12*(1-.82*t*t)
        loops.append([V((-60+46*t*t+w*x,101*t,20+z*h)) for x,z in
                      [(-1,-.48),(-.79,-1),(.58,-1),(1,-.45),(1,.39),(.56,.94),(-.26,1),(-1,.51)]])
    rings('Sharpened steel',loops,'7b90b4',0,'metal')
    axis=ry(pi/2)
    box('Forged socket',(-60,0,20),(34,33,38),steel,5,I,'metal')
    turn('Hickory',(-60,0,20),[(-18,10),(-15,13),(8,14),(18,12),(45,11),
                     (138,11),(190,13),(197,12.5),(200,11)],'b37240',14,axis,.97,'wood')
    for j in range(9):
        a=tau*j/9
        path=[]
        for x,r in [(-39,11.9),(-18,11),(25,11),(68,11),(87,11.3),(135,12.8)]:
            path.append(V((x,0,20))+axis@polar(a+.08*sin(.057*x),r*.98))
        sweep('Wood fibre',path,[.08,.49,.71,.6,.51,.06],'864928',5,'wood',1)
    for x,w in [(92,12),(107,13),(119,8)]:
        disk((x,0,20),14,w,'854932',16,1.6,axis,'Leather wrap','matte')
    # 木柄末端也压向地面。宽钝的镐脊支在破裂的石块上。
    axis=ry(.031)
    pivot=V((-.60,0,.20))
    for o,_,_ in W.parts:
        o.location=pivot+axis@(o.location-pivot)
        o.data.transform(axis.to_4x4())
    # 裂纹从六片独立岩面之间露出，向外逐渐收窄。
    p=V((-38,-38,0))
    centre=p+V((0,0,6.5))
    core=disk(centre,26,9.8,'1ae8ff',14,1,I,'Crack light','rune')
    lights.append((core,54,V((0,98,163))))
    for i in range(6):
        t=i*pi/3+.28
        b=t+pi/3
        loops=[]
        for z,k in [(0,.92),(6,1),(13.5,.82)]:
            pts=[polar(t+.26,5),polar(t+.074,16),polar(t+.012,34*k),
                 polar(t+.42,41*k),polar(b-.02,35*k),polar(b-.074,16),polar(b-.23,5)]
            loops.append([p+q+Z*(z*(1+.08*cos(i*2))) for q in pts])
        rings('Split cobble',loops,pick(slate),.66,'rock')


def spiral(p,r,rot=I):
    # 沿玻璃面的内收螺线，首端细到几乎消失。
    path=[]
    radii=[]
    for j in range(31):
        t=j/30
        a=t*2.99*pi-.65
        path.append(V(p)+rot@V((r*(1-t*.9)*cos(a),0,r*(1-t*.9)*sin(a))))
        radii.append(r*(.029+.067*sin(t*pi)))
    sweep('Swirl of fire',path,radii,'fff596',7,'ember',2)


def vortex_lamp():
    # 六棱灯体正对一个完整的灯窗，腰间三条铜筋随灯罩转动。
    bronze='896453'
    for z,r,h in [(12,54,17),(88,51,14)]:
        turn('Hex casing',(0,0,z),[(-h/2,r-3),(-h/2+3,r),(h/2-3,r),(h/2,r-3)],
             bronze,6,I,1.1,'metal')
        for face in (-1,1):
            turn('Warm edge',(0,0,z+face*(h/2-1.2)),[(-1,r-2),(1,r-2)],'ba8b66',6,I,.48,'metal')
    disk((0,0,4),43,8,iron,6,1.2,I,'Lamp foot')
    disk((0,0,95),40,5,iron,6,.93,I,'Inset hood')
    box('Cap',(0,0,101),(30,30,10),'a87a51',2,rz(.54),'metal')
    box('Knob',(0,0,112),(21,21,18),bronze,3,rz(.54),'metal',.91)
    turn('Forged handle',(0,0,127),[(-5,17),(-5,24),(4,24),(6,22),(6,17)],
         steel,26,front,1.2,'metal',True)
    glass=turn('Amber lantern',(0,0,0),[(18,39),(27,41),(45,41.5),(53,41.5),(76,40),(84,39)],
               'ff9123',6,I,.65,'sun')
    lights.append((glass,132,V((243,117,7))))
    for j in range(6):
        m=rz(j*pi/3)
        box('Brass mullion',m@V((39.6,0,50)),(7,7,68),bronze,1.3,m,'metal')
        rivet(m@V((0,-44,88)),4.6,m@front)
        if j%2:
            # 不让铜枝遮住主灯芯。
            path=[polar(j*pi/3+.86*(t-.35),42,19+65*t) for t in (0,.13,.27,.46,.65,.86,1)]
            sweep('Spiral guard',path,[4.1,3.9,3.8,3.5,3.4,3.3,3.8],'90604b',8,'metal',3)
        else:
            spiral(m@V((0,-36.1,51)),16.6,m)
    stone(-61,-12,15,23)
    stone(-46,-35,9,11)


def ore_keg():
    # 桶口指向 -Y。沿圆周逐块塑形，口部剖面、内壁和后盖均为实体。
    centre=V((0,7,64))
    axis=rx(-pi/2)
    def at(a,r,y):return centre+axis@polar(a,r,y)
    n=12
    for j in range(n):
        a=tau*j/n
        edge=-65+rnd(-3,2)
        loops=[]
        for y,r in [(edge,55),(-31,59),(1,60),(40,58),(65,54)]:
            loops.append([at(a+d*pi/n,r+dr,y) for d,dr in
                          [(-.986,-9),(-.986,-2),(-.88,0),(.89,0),(.986,-2),(.986,-9)]])
        rings('Split stave',loops,pick(oak),1.38,'wood')
        for t in (-.094,.081):
            path=[at(a+t+.018*sin(y*.095),r-.6,y) for y,r in
                  [(edge+2,55),(-46,57),(-31,59),(1,60),(40,58),(63,54)]]
            sweep('Stave grain',path,[.12,.59,.78,.65,.48,.15],'7c4328',5,'wood',1)
    disk(centre+V((0,59,0)),52,8,'91512e',18,1.3,axis,'Cask head','wood')
    for x in (-29,-9,15,34):
        box('Head seam',centre+V((x,63,0)),(1.8,1,2*sqrt(49**2-x*x)),'603624',.34)
    for y,r in [(-22,61),(51,58)]:
        p=centre+V((0,y,0))
        turn('Iron band',p,[(-9,r-5),(-9,r+3),(8,r+3),(8,r-5)],steel,24,axis,1.3,'metal',True)
        for j in range(7):
            a=j*tau/7-.36
            if sin(a)>.8:continue
            rivet(at(a,r+3,y),4.5,axis@rz(a)@ry(pi/2))
    # 裂开的一段箍在地上回卷，弧末贴住桶壁。
    loops=[]
    for j in range(23):
        t=j/22
        a=-1.43+1.53*t
        p=V((2+(78-21*t*t)*cos(a),-32+81*sin(a),7+60*t*t))
        side=polar(a,1)
        up=V((0,0,1))
        loops.append([p+side*u+up*v for u,v in rounded(3.4,6.5*(.15+.85*sin(t*pi)**.58),.7)])
        if j==12:rivet(p+side*3.1,3.9,rz(a)@ry(pi/2))
    rings('Uncoiled band',loops,steel,0,'metal')
    for x,y,r,h in [(-21,-47,19,42),(12,-50,20,41),(-6,-36,24,73),(-35,-86,19,34),
                    (16,-64,23,39),(-79,-101,11,14),(78,-61,15,17)]:
        stone(x,y,r,h)
    for x,y,z,r,h,t in [(-10,-100,0,18,33,.25),(-87,-35,0,14,27,-.21),(-16,-25,45,12,21,.34)]:
        crystal((x,y,z),r,h,t,.03,True)


def helm():
    # 内外两层帽壳和下卷帽檐。中心线跨过帽顶接到后箍。
    base=16
    def shell(a,t,offset=0):
        return V(((77+offset)*cos(t)*cos(a),(72+offset)*cos(t)*sin(a),base+(71+offset)*sin(t)))
    angles=[j*tau/32 for j in range(32)]
    profile=[(1.53,-7),(1.33,-7),(.96,-7),(.59,-7),(.11,-7),(.025,-8)]
    profile += [(.025,0),(.19,0),(.45,0),(.72,0),(.98,0),(1.21,0),(1.43,0),(1.53,0)]
    rings('Hard hat',[[shell(a,t,b) for a in angles] for t,b in profile],
          '51668e',0,'metal')
    # 剖面的底面从内壁伸展到帽檐外唇，前方有一道缺口。
    brim=[]
    for j in range(40):
        a=j*tau/40
        lip=19+8*max(0,-sin(a))**2-(13 if j==34 else 0)
        brim.append([V(((77+r)*cos(a),(72+r)*sin(a),z+2*cos(2*a))) for r,z in
                     [(-7,4),(-7,21),(2,20),(lip-2,16),(lip,14),(lip,7),(lip-3,3),(0,2)]])
    rings('Turned brim',brim,'647aa6',0,'rock',True)
    bronze='97705a'
    loops=[]
    for j in range(37):
        t=.055+(pi-.11)*j/36
        p=shell(-pi/2,t,1.4)
        loops.append([p+V((u,-cos(t)*v,sin(t)*v)) for u,v in rounded(12,3.7,1.6)])
    rings('Crown band',loops,bronze,0,'metal')
    for x in (-10,10):
        path=[V((x,-77*cos(t),base+76*sin(t))) for t in [.09+j*(pi-.18)/28 for j in range(29)]]
        sweep('Bronze piping',path,.95,'c2936d',6,'metal',1)
    rings('Hat band',[[shell(a,t,d) for t,d in [(.06,-2),(.06,4),(.09,6),(.27,6),(.29,4),(.29,-2)]]
                      for a in angles],bronze,0,'metal',True)
    for j in (-2,-1,1,2,3):
        a=-pi/2+j*pi/3
        rivet(shell(a,.18,5.5),4.3,rz(a)@ry(pi/2-.18))
    rivet(shell(-pi/2,.69,5.2),4.5,rx(pi/2-.69))
    # 裂口按同一椭球取样，小分叉爬上盔顶。
    for side in (-1,1):
        def at(u,t):return shell(-pi/2+side*u,t,.13)
        path=[at(u,t) for u,t in [(.48,.25),(.63,.42),(.60,.57),(.82,.70),(.78,.88),(1.21,1.18)]]
        sweep('Blue fissure',path,[.17,1.8,2.5,1.86,1.06,.13],'0dddf6',7,'rune',3)
        sweep('Crack fork',[path[2],at(.41,.72),at(.38,.87)],[1.21,.95,.13],'15bfff',6,'rune',3)
    # 正面铜镜筒内嵌晶眼，瞳孔由两片切面组成。
    p=V((0,-77,33))
    eye=rx(pi/2-.24)
    turn('Ocular housing',p,[(-6,24),(8,25),(13,23),(15,19),(11,17),(-6,17)],bronze,
         22,eye,1.02,'metal',True)
    lens=turn('Iris',p,[(6,17.5),(10,17.6),(13,13),(14,6),(14.2,1)],
              '0cd9ff',22,eye,0,'gem')
    turn('Eye light',p,[(10,16.9),(11,17.8),(11.6,17),(10.9,16.3)],'0dffff',22,eye,0,'rune',True)
    lights.append((lens,57,V((0,73,113))))
    pupil=[(0,14),(6,0),(0,-14),(-6,0)]
    prism('Dark pupil',p+eye@Z*14.8,pupil,2.4,'092d54',.54,eye,'metal')
    for a in (-1,1):
        sweep('Cut crystal line',[p+eye@V((a*x,y,16)) for x,y in [(0,-14),(6,0),(0,14)]],
              [.16,.65,.16],'95ffff',5,'rune',1)
    for x,y,h,r,k in [(77,3,27,18,.32),(76,-16,17,11,-.21)]:shroom((x,y,15),h,r,k)
    stone(-62,-64,15,13)
    stone(69,33,10,12)


models=[gate,moon_cart,rails,winch,shaft,long_pick,vortex_lamp,ore_keg,helm,lambda:rails(True)]
