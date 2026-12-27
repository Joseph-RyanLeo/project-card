"""图 5。绿篷商队与机械，参照图 6 和 7 补全顶视。"""
from parts import *

def corner(p,r=9,signs=(1,-1)):
    x,y,z = p
    box('Iron corner',p,(r*2,r*2,r*1.8),'897583',r*.19,I,'metal')
    a,b = signs
    if a:
        stud((x+r*a,y,z),r*.34,ry(a*pi/2))
    if b:
        stud((x,y+r*b,z),r*.34,rx(-b*pi/2))

def arch(p,r,leg,d,c,k='wood',w=8):
    sections = []
    for a in [pi]+[pi*(1-j/12) for j in range(13)]+[0]:
        z = 0 if len(sections) in (0,14) else leg
        sections.append([V(p)+V((u*cos(a),y,z+u*sin(a))) for u,y in
                         [(r,-d/2),(r+w,-d/2),(r+w,d/2),(r,d/2)]])
    fold('Door surround',sections,c,1.6,k)

def workshop():
    for j in range(5):
        turn('Hut cladding',(0,0,8+j*13),[(-7,83-j*3),(7,80-j*3)],pick(oak),8,I,1.14,'wood',False,0)
    for j in range(8):
        a = j*pi/4
        m = rz(a)
        box('Iron foot',polar(a,83,10),(24,26,20),'887580',2.41,m,'metal',.81)
        stud(polar(a,95,9),4.21,m@ry(pi/2))
        timber(polar(a,84,13),polar(a,66,68),11,tip=.86)
    # 嵌门和窗占相邻两面。
    start = len(W.parts)
    for i in range(5):
        x = (i-2)*10
        h = 28+sqrt(25**2-x*x)
        wood((x,0,h/2+.14),(10.1,14,h))
    arch((0,-5,.37),24,27,14,tan,'wood',11)
    box('Hinge',(0,-9,23),(47,8,12),iron,1.2,I,'metal')
    for x in (-15,15):
        stud((x,-14,23),3.1)
    move(start,polar(-pi*.625,74,0),rz(-pi/8))
    start = len(W.parts)
    ob = box('Forge window',(0,-5,0),(33,7,32),'ffc339',1.5,I,'sun')
    lights.append((ob,49,V((181,79,1))))
    for x in (-16,0,16):
        wood((x,-10,0),(4 if x==0 else 6,8,39),leather,b=.74)
        wood((0,-10,x),(37,8,4 if x==0 else 6),leather,b=.74)
    move(start,polar(-pi*.375,70,34),rz(pi/8))
    for s in (-1,1):
        sweep('Long ear',[(s*x,-16,z) for x,z in [(68,44),(85,55),(98,67),(108,87)]],[15,14,9,1.7],
              tan,7,'wood',2)
        stud((s*80,-29,54),4.3,F)
    # 错层绿顶。屋面中缝有两道交叉缝线，折转的铁片贴住坡面。
    for j in range(16):
        a = -pi/2+j*pi/8
        strips = []
        for u in (-1,-.83,0,.76,1):
            z = 2*cos(u*pi*.5)+(j%3)*2.5
            end = -5 if j%4==0 else 0
            strips.append([polar(a+u*.201,r,h+z+(end if r>84 else 0)) for r,h in
                           [(10,124),(41,95),(68,78),(93,67),(91,60),(65,71),(37,88),(8,119)]])
        fold('Green shingle',strips,[moss,'83a125','69831b','91a72b'][j%4],1.33)
    trim((0,0,122),14,8,moss,I,'wood',8)
    for a in (-1,1):
        stitch((-12*a,-75,76),(10*a,-48,92),2.63,rope,(0,-.65,.7))
    for x,y,z,rot,w,d in [(-12,-3,129,ry(-.4)@rx(.15),50,35),(-54,-22,91,ry(-.48)@rz(.2),31,29),
                          (52,-61,83,rz(.7)@rx(.47),39,28)]:
        box('Roof patch',(x,y,z),(w,d,6.5),'8b7985',1.69,rot,'metal')
        for i in (-1,1):
            stud(V((x,y,z))+rot@V((w*.31*i,-d*.18,3.6)),3.1,rot)
    path = [(39,-6,78),(47,-6,106),(59,-6,112),(74,-6,114),(78,-6,122),(78,-6,140)]
    sweep('Crook flue',path,[11,11,10,10,10,9],'d48c25',12,'gold',3)
    for p,m in [((46,-6,100),ry(.42)),((65,-6,113),ry(1.39)),((78,-6,133),I)]:
        trim(p,12,6,gold,m,'gold')
    turn('Chimney cap',(78,-6,140),[(0,18),(2,18),(19,1.2)],gold,8,I,.69,'gold')

def lookout():
    for s in (-1,1):
        for b in (-1,1):
            p,q = V((s*41,b*41,0)),V((s*34,b*34,90))
            timber(p,q,11,tip=.77)
            bindings(p.lerp(q,.32),11,3.49)
            corner((s*35,b*35,79),10,(s,b))
            wood((s*35,b*35,97),(13,13,36))
        plank((-37,38*s,26),(35,37*s,75),10,8)
        plank((37,38*s,26),(-35,37*s,75),10,8)
        wood((0,35*s,80),(76,10,11))
        wood((35*s,0,80),(10,69,11))
        for j in range(5):
            wood((11.6*(j-2),35*s,96),(11.6,9,31+rnd(-6,4)),m=ry(rnd(-.05,.05)))
    for j in range(5):
        wood(((j-2)*14,0,83),(13.92,68,8))
        wood((-35,11.6*(j-2),96),(9,11.6,27+rnd(-4,4)))
    for y in (-16,16):
        plank((75,y,2),(39,y,90),9,10,tan)
    for j in range(4):
        box('Ladder rung',(74-8*j,0,17+j*19),(9,41,6.5),tan,1.55,ry(-.23),'wood')
        for s in (-1,1):
            stud((78-8*j,s*16,17+j*19),1.7,ry(pi/2),leather,'wood')
    timber((13,19,85),(21,20,159),5.3)
    prism('Signal pennon',(0,20,0),[(18,153),(63,136),(17,125)],5,lime,1.1,F,'hide')
    for z in (125,155):
        trim((19,20,z),7.5,6,tan,I,'wood')
    for s in (-1,1):
        plank((-15*s,-7,85),(-3,-7,127),9,11)
    trim((-4,-11,124),8,16,gold,F,'gold')
    stud((-4,-20,124),4.1)
    start = len(W.parts)
    turn('Telescope',O,[(-30,7),(-6,8),(7,12),(17,14),(38,15),(45,18)],leather,14,I,1,'wood')
    for z,r,h in [(-28,9,7),(11,15,11),(41,20,12)]:
        trim((0,0,z),r,h,gold,I,'gold',16,1.2)
    sleeve((0,0,49),20,11,gold,I,'gold',20)
    trim((0,0,48),16,4,'344551',I,'metal')
    bulb((0,0,50),(14.9,14.9,4),'68999a',n=16,style='glass',name='Lens')
    bulb((-4,6,53.5),(2.3,4.6,.63),ivory,n=8,style='glass',name='Glint')
    move(start,(-6,-5,135),rz(1.16)@ry(-1.34))

def wheel(p,r,m,solid=False):
    start = len(W.parts)
    if solid:
        trim(O,r*.93,11,'9d5934',I,'wood',16)
        for j in range(8):
            a = j*pi/4
            box('Wheel plank',polar(a,r*.41,4.6),(r*.98,2.65,2.8),leather,.65,rz(a),'wood')
    else:
        for j in range(8):
            a = j*pi/4
            box('Spoke',polar(a,r*.46),(r*.78,r*.17,6.8),pick(oak),1.12,rz(a),'wood')
    sleeve(O,r,13,'b97643',I,'wood',18,r*.202)
    trim((0,0,3),r*.32,14,iron,I,'metal',10)
    trim((0,0,11),r*.22,5,'978695',I,'metal',10)
    move(start,p,m)

def bottle(p,c,s=1,cork=True):
    # 外壁、液体、液面和瓶塞互相独立。颜色由瓶内液体给出。
    start = len(W.parts)
    light = {'bd0026':'ff5536','87da02':'e7ff2a','a016be':'f479ff'}[c]
    profile = [(0,13),(3,20),(10,26),(19,29),(28,28),(36,24),(43,16),(47,11),(57,11)]
    turn('Blown glass',O,profile,'c2cce1',18,I,0,'shell')
    elixir = turn('Elixir',O,[(1,12),(4,18),(11,24),(19,26),(26,25.3),(28,25.3)],c,16,I,0,'glass')
    elixir['enamel'] = {'bd0026':'f1112a','87da02':'8be900','a016be':'ca08e4'}[c]
    surface = disk((0,0,28),25.4,1.7,light,18,.54,I,'Meniscus','glass')
    surface['enamel'] = light
    for x,y,z,r in [(10,5,29,3.4),(-7,8,28.5,2.1),(7,-25.5,18,3),(-8,-23.25,12,2.6)]:
        bulb((x,y,z),(r,r,r),light,n=8,style='glass',name='Bubble')['enamel'] = light
    bulb((-11,-21,36),(3.6,1.34,4.8),'ffffee',rz(-.44)@rx(-.5),9,'glass','Glint')
    if cork:
        trim((0,0,56),14,6,'cdc6bd',I,'metal',14)
        turn('Cork',O,[(49,8.5),(57,9),(68,11),(71,10)],'b47040',11,I,.83,'wood')
    move(start,p,I,s)

def pouch(p,s,patch=False):
    start = len(W.parts)
    sections = []
    for z,r in [(0,41),(7,54),(21,62),(38,60),(56,49),(71,32),(78,29),(84,34),(96,42),(99,42),(98,35),(81,26),(79,22)]:
        sections.append([polar(a,r*(1+.072*cos(a*5+.023*z)+.051*cos(a*7)),z+max(0,z-75)*.21*sin(5*a+.5))
                         for a in [tau*j/24 for j in range(24)]])
    fold('Worn leather',sections,leather if patch else 'bc824d',1.8,'hide')
    lash((0,0,77),32,6,m=ry(-.09),c=moss if patch else tan,n=38)
    coin((-11,-4,89),16,ry(.37)@rx(.65))
    coin((11,3,92),17,ry(-.29)@rx(.46))
    if patch:
        for j in (-1,1):
            sweep('Loose end',[(11,-32,77),(12+6*j,-43,70),(12+12*j,-53,54+6*j),(13+13*j,-63,49-9*j)],
                  [5,5,5,6],moss,9,'rope',2)
            trim((13+13*j,-63,50-9*j),7,8,moss,ry(-j*.5),'rope',9)
        for j in (-1,1):
            bulb((11+j*3,-32,77),(8,7,10),moss,ry(j*.66),8,'rope','Tie')
        # 补片跟随袋身鼓起的曲面
        def point(x,z,d=0):
            h = 29+z-.19*x
            return polar(-2.04+.016*x,62.2-.016*(h-27)**2+d,h)
        fold('Mended patch',[[point(x,z,d) for z,d in [(-17,-4),(-17,2.6),(0,2.6),(17,2.6),(17,-4),(0,-4)]]
                               for x in (-19,-11,0,11,19)],moss,1.12)
        for x,z,dx,dz in [(-16,11,6,0),(-17,-9,6,0),(19,8,6,0),(19,-9,6,0),(-7,17,0,5),(8,17,0,5)]:
            stitch(point(x-dx,z-dz,2),point(x+dx,z+dz,2),1.7,rope,polar(-2.04+.016*x,1))
    move(start,p,I,s)

def market_cart():
    for s in (-1,1):
        for x in (-44,44):
            wheel((x,43*s,35),35,rx(-s*pi/2))
            if s==1:
                timber((x,-44,35),(x,44,35),7.4)
        wood((0,32*s,45),(142,10,26))
        wood((-89,24*s,40),(103,11,11),tan)
        wood((0,36*s,64),(152,12,13),tan)
        for x in (-66,66):
            corner((x,s*36,64),9,(1 if x>0 else -1,s))
            wood((x,s*31,104),(12,12,84))
        wood((66*s,0,64),(12,78,13))
        wood((65*s,0,147),(11,90,11))
    for j in range(6):
        wood((0,11*(j-2.5),61),(141,10.91,9))
    for j in range(5):
        x = 32*(j-2)
        strips = []
        for i in range(13):
            a = -.09+3.32*i/12
            strips.append([V((x+dx,r*cos(a),139+.85*r*sin(a)+(2 if j%2==0 else 0)))
                          for dx,r in [(-16,44),(-16,50),(16,50),(16,44)]])
        fold('Striped awning',strips,ivory if j%2==0 else moss,1.41)
    for a in (-1,1):
        for x in (-68,68):
            stud((x,49*a,145),4.6,rx(-a*pi/2))
    pouch((36,-14,66),.443)
    bottle((-32,-20,66),'bd0026',.54)
    bottle((-5,-10,66),'87da02',.62)
    wood((85,-17,139),(61,9,10))
    trim((112,-17,139),8,10,gold,ry(pi/2),'gold')
    hoop((109,-17,131),7,2.5,gold,F,12)
    ob = box('Lantern',(109,-17,105),(21,21,24),'ffc02c',1,I,'sun')
    lights.append((ob,45,V((202,101,8))))
    for a in (-1,1):
        for b in (-1,1):
            gbox((109+a*10,-17+b*10,105),(3,3,22),.61)
    gbox((109,-17,92),(27,27,6))
    box('Canopy',(109,-17,120),(29,29,11),gold,1.4,I,'gold',.39)


def still():
    # 铜锅的炉门、立管与冷凝瓶构成一组。
    p = V((-46,0,0))
    turn('Copper boiler',p,[(5,34),(13,43),(34,49),(56,47),(71,38),(80,26)],'c18431',18,I,0,'gold')
    trim(p+Z*51,50,14,gold,I,'gold',16)
    rivets(p+Z*51,50,10,4.3,I,'ffbc30','gold')
    trim(p+Z*79,34,10,iron,I,'metal',16)
    for j in range(7):
        stud(p+polar(tau*j/7,26,85),4.3,I)
    for j in range(4):
        a = j*pi/2+.79
        box('Forge foot',p+polar(a,46,9),(21,18,19),'83717d',2.3,rz(a),'rock',.74)
    m = ry(-.94)
    trim(p+V((-43,-10,61)),14,11,gold,m,'gold')
    trim(p+V((-47,-10,64)),10,6,ivory,m,'metal')
    arch((-46,-45,2),18,14,13,iron,'metal',7)
    prism('Firebox',(-46,-47,0),[(-19,3),(19,3),(19,18),(14,28),(0,35),(-14,28),(-19,18)],5,'6c2013',1.1,F,'hide')
    box('Sill',(-46,-47,4),(38,11,7),silver,1,I,'metal')
    for x,h in [(-10,13),(0,20),(10,13)]:
        path = [(-46+x,-51,z*h+8) for z in (0,.28,.60,1)]
        ob = sweep('Burner',path,[2.5,4.8,3.6,.29],'ff8f05',9,'sun' if x==0 else 'flare',2)
        lights.append((ob,37,V((180,59,0))))
    path = [(-46,0,84),(-46,0,99),(-39,0,112),(-28,0,117),(-13,0,116),
            (13,0,105),(31,0,104),(43,0,99),(47,0,90),(47,0,73)]
    sweep('Copper pipe',path,9.7,'db9127',11,'gold',3)
    for pt,m in [((-46,0,94),I),((22,0,105),ry(1.62)),((47,0,79),I)]:
        trim(pt,14,12,gold,m,'gold')
        rivets(pt,14,5,2.27,m,'ffe16c','gold')
    bottle((47,0,7),'87da02',1.21,False)
    for z in (9,18):
        sleeve((47,0,z),36,8.93,pick(oak),I,'wood')
    for j in range(6):
        a = tau*j/6
        m = rz(a)
        box('Stand bracket',V((47,0,13))+polar(a,35),(9,14,25),tan if j%2 else iron,1.5,m,'wood' if j%2 else 'metal')
        stud(V((47,0,16))+polar(a,40),4,m@ry(pi/2))

def banner():
    for j in range(6):
        a = j*tau/6
        stone(V((-62,0,.12*j))+polar(a,17),14,14+rnd(-4,7))
    m = ry(.137)
    timber((-62,0,1),(-43,0,142),8,tip=.88)
    timber((-56,0,112),(74,0,112),7.2)
    bindings((-54,0,59),9,3.58,m)
    bindings((-47,0,112),12,3.9,m,cross=True)
    turn('Spear point',(-45,0,125),[(0,9),(9,17),(35,1.4)],gold,5,m,.83,'gold')
    for x in (-23,22,57):
        lash((x,0,112),9,3.38,ry(pi/2))
    contour = [(-37,106),(63,106),(62,74),(65,55),(60,58),(64,28),(43,35),(41,48),(26,45),
               (26,33),(17,20),(4,27),(0,44),(-19,43),(-23,28),(-38,24),(-38,52),(-30,60),(-37,57)]
    # 旗面弯度按横向坐标取样。徽记和两面旗帜沿同一条曲线弯折。
    start = len(W.parts)
    prism('Ragged banner',(0,0,0),contour,5,moss,1.18,F,'hide')
    for side in (-1,1):
        y = side*2.76
        def mark(xy):
            prism('Cream stencil',(14,y,68),xy,1.09,ivory,.22,F,'matte')
        for a in (-1,1):
            mark([(a*x,z) for x,z in [(13,15),(46,28),(30,5),(18,4),(20,8),(28,9),(36,20),(16,11)]])
        trim((14,y,68),21,1.15,ivory,F,'matte',22,.27)
        for a in (-1,1):
            prism('Eye slit',(14,y+.58*side,68),[(a*x,z) for x,z in [(4,7),(17,12),(15,5),(9,3)]],.94,moss,.18,F,'hide')
        prism('Grin',(14,y+.58*side,68),[(-17,2),(-13,-6),(-8,-12),(0,-15),(8,-12),(13,-6),(17,2),
                                       (9,0),(0,-2),(-9,0)],1,moss,.21,F,'hide')
        for x in (-10,0,10):
            z = -1 if x else -2
            prism('Fang',(14,y+side*1.23,68),[(x-2.2,z),(x+2.2,z),(x,z-4.15)],.89,ivory,.19,F,'matte')
    for ob,_,_ in W.parts[start:]:
        # 大面先切片，徽记的小面沿用原始边。
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        for x in range(-30,63,8):
            bmesh.ops.bisect_plane(bm,geom=list(bm.verts)+list(bm.edges)+list(bm.faces),
                                   plane_co=(.01*x-ob.location.x,0,0),plane_no=X,dist=.000001)
        for v in bm.verts:
            x = (v.co.x+ob.location.x)*100
            v.co.y += .039*sin(x*.073)
        bm.to_mesh(ob.data)
        bm.free()
        ob.data.update()

def catapult():
    # 车架为双三角支架，横向转轴穿过斜臂，绳圈缠绕前绞盘。
    for s in (-1,1):
        for b in (-1,1):
            wheel((s*52,b*54,25),25,ry(s*pi/2),True)
            if s==1:
                timber((-54,b*54,25),(54,b*54,25),8)
            wood((s*35,b*42,28),(17,32,24))
        wood((s*33,0,28),(17,126,21))
        for b in (-1,1):
            beam('Trestle',(s*33,b*53,31),(s*33,0,82),17,17,pick(oak),1.92,'wood')
        box('Bearing',(s*33,-7,77),(21,22,21),tan,2.34,rx(.26),'wood')
        for y,z in [(-62,32),(-18,74)]:
            box('Plate',(s*33,y,z),(19,7,17),iron,1.54,rx(-.47),'metal')
            stud((s*33,y-3,z+1),4)
    wood((0,54,29),(82,16,14))
    wood((0,0,73),(85,15,15))
    for j in range(5):
        lash(((j-2)*9,-54,26),10,4.78,ry(pi/2+.11),n=15)
    m = rx(-.95)
    timber((0,-46,38),(0,81,128),9.5,tip=.82)
    bindings((0,48,105),10,4.29,m)
    cup = V((0,84,129))
    turn('Sling',cup,[(-17,10),(-12,21),(0,28),(11,31),(11,24),(0,20),(-7,13)],pick(oak),13,rx(.36),1.43,'wood')
    bulb((0,82,143),(19,18,18),'8c7c8b',ry(.37),8,'rock','Shot')

def jaw_trap():
    # 每扇夹口由半圆铁环和五枚实心斜齿组成。
    p = V((-12,0,13))
    for moving in (False,True):
        m = rx(1.38)@rz(pi) if moving else I
        rings('Jaw',[[p+m@polar(a,r,z) for r,z in [(55,-11),(69,-11),(69,7),(55,7)]]
                     for a in [-pi+j*pi/20 for j in range(21)]],'887687',1.06,'metal')
        for j in range(5):
            a = -pi+(j+.5)*pi/5
            loops = [[p+m@polar(a+s*w,r,z) for s,r in [(-1,ri),(-1,ro),(1,ro),(1,ri)]]
                     for w,ri,ro,z in [(.305,55,69,5),(.29,55,69,8),(.025,34 if moving else 54,40 if moving else 59,25 if moving else 27)]]
            fold('Steel tooth',loops,'b09ba7',.73,'metal')
    trim(p,7,147,iron,ry(pi/2))
    for s in (-1,1):
        trim(p+X*64*s,15,19,'7d6877',ry(pi/2))
        trim(p+X*76*s,10,6,gold,ry(pi/2),'gold')
    trim(p+Z*3,12,24,'b57c31',I,'gold')
    gbox(p+Z*15,(50,41,8),2.71)
    for a in (-1,1):
        for b in (-1,1):
            stud(p+V((16*a,13*b,20)),4,I,'ffcf4d','gold')
    for j,(x,y,angle) in enumerate([(71,4,.2),(90,1,-.45),(98,-15,-1.4),(91,-34,-2.3),(74,-46,-2.98)]):
        m = rz(angle)@rx((j%2)*.91)
        rings('Chain link',[[V((x,y,4.2+5.21*(j%2)))+m@V((r*cos(a)+(7 if cos(a)>0 else -7),r*sin(a),z))
                           for a in [(i+.5)*tau/16 for i in range(16)]]
                          for r,z in [(4,-3.41),(11,-3.41),(11,3.41),(4,3.41)]],silver,1.31,'metal',True)

def potion_carrier():
    for j in range(4):
        wood((0,13*(j-1.5),8),(143,12.9,12))
    for a in (-1,1):
        wood((0,27*a,23),(139,9,29))
        wood((69*a,0,23),(11,55,29))
        for b in (-1,1):
            box('Foot',(69*a,26*b,9),(18,16,18),pick(oak),1.74,I,'wood',.84)
            corner((69*a,26*b,30),10,(a,b))
        plank((69*a,0,31),(61*a,0,95),14,14)
        wood((60*a,0,94),(21,18,21),tan)
        stud((0,a*32,24),8.4,rx(-a*pi/2),gold,'gold')
    fold('Handle',[[V((x,y,z+v)) for y,v in [(-7,-7),(-7,7),(7,7),(7,-7)]]
                   for x,z in [(-62,94),(-46,97),(-16,107),(11,109),(48,96),(62,94)]],pick(oak),1.7,'wood')
    for x,c,s in [(-45,'bd0026',.707),(0,'87da02',.888),(45,'a016be',.708)]:
        bottle((x,0,14),c,s)

def coin_sack():
    pouch((-12,0,0),1,True)
    start = len(W.parts)
    trim((0,0,21),8.5,47,moss,I,'hide',10)
    for j in range(4):
        strap((0,0,8+9*j),9.6,9.14,'688320' if j%2 else moss,ry(.12))
    trim((0,0,46),13,9,gold,I,'gold',10)
    gbox((0,0,1),(39,18,11),2.81)
    # 弯刃有前后锋脊，末端向外收尖。
    rings('Curved blade',[[V((x+w*u,y*t,z)) for u,y in [(-1,0),(-.34,-1),(.98,-.12),(1,0),(.37,1),(-.27,1)]]
                           for x,z,w,t in [(0,-2,11,5),(-2,-20,11,5),(-5,-33,14,5.1),(0,-44,12,4),(7,-52,8,3),(17,-57,1,1)]],
          'b7a9b5',.52,'metal')
    move(start,(56,-30,45),ry(-.57)@rz(.18))
    lift(start)
