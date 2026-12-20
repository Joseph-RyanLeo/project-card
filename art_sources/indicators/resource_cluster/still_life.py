"""木材、遗物和食物的独立道具。用 sculpt.py 构建，局内保留每个道具的比例与轮廓。"""
from functools import partial
from math import cos, sin, pi, tau
from mathutils import Vector as V
from build import I, Z, box, bulb, disk, leaf, moss, polar, prism, rings, rx, ry, rz, sweep, turn

BARK = ('91431f', 'bd6430', '894022', 'a74d23', 'cf6f2c', '823922', 'ae5828')
GOLD = 'ffbd39'
INK = '492132'


def end_grain(center, size, rotation=I):
    # 锯面单独雕刻，带髓心、三道不规则的年轮、亮边和三条长短不同的干裂纹。
    def point(a, r, z):
        wave = 1 + .03*sin(a*5+.73) + .054*cos(3*a+r)
        shift = V((-.071,.038,0))*(1-r)
        return V(center) + rotation@((polar(a,r*wave,z)+shift)*size)
    def loop(r,z):
        return [point(i*tau/24,r,z) for i in range(24)]
    rings('Sapwood',[loop(1,-.16),loop(1,.005),loop(.968,.056),loop(.84,.06)],'ffd071',style='wood')
    rings('Heartwood',[loop(.868,.019),loop(.859,.064),loop(.71,.066)],'f4a543',style='wood')
    for j,r in enumerate((.235,.51,.777)):
        rings('Year band',[loop(r+s,h) for s,h in [(-.051,.052),(-.048,.069),(-.004,.078),(.02,.051)]],
              'a34d1b' if j!=1 else 'cf691b',style='wood',closed=True)
        arc=[point(-1.85+.135*i+j*.71,r+.022,.076) for i in range(16)]
        sweep('Amber',arc,[size*.016*(.17+sin(i*pi/15)) for i in range(16)],'ffda6a',5,'wood',1)
    disk(V(center)+rotation@Z*(size*.07),size*.091,size*.017,'b25122',8,0,rotation,'Pith','wood')
    for a,f in [(-.72,1),(2.58,.72),(1.06,.48)]:
        pts=[point(a+da,1-.51*f*t,.079) for t,da in [(0,0),(.41,.01),(.55,.137),(1,.09)]]
        sweep('Split',pts,[size*x*f for x in (.055,.036,.028,.003)],'58291d',6,'wood',1)


def axe():
    # 斜劈进树桩的短柄斧。蓝钢斧刃和缠带的斧柄分开刻出，手柄穿过斧眼。
    anchor=V((-5.91,2.42,19.06))
    orient=rz(.39)@ry(-.19)@rx(.73)
    def pt(x,y,z=0): return anchor+orient@V((x,y,z))
    silhouette=[(-2.5,1.57),(-2.4,-.8),(-3.24,-3.76),(-5.46,-5.63),
                (-3.64,-6.82),(.1,-7.43),(4.53,-6.63),(5.88,-5.32),
                (3.16,-4.26),(2.21,-1.23),(2.25,1.57)]
    prism('Steel',anchor,silhouette,2.89,'344963',.34,orient,'metal')
    inner = [(-2.04,.6),(-2,-1.05),(-2.82,-3.59),(-4.41,-5.02),(-1.21,-5.75),
             (1.18,-5.79),(4.38,-5.06),(2.77,-3.72),(1.73,-.66),(1.67,.6)]
    prism('Cheek',pt(0,0,1.48),inner,.35,'6697b6',.16,orient,'metal')
    blade=[(-5.45,-5.55),(-3.66,-6.98),(.1,-7.62),(4.53,-6.8),(5.9,-5.3),
           (4.4,-4.81),(.58,-5.73),(-2.91,-5.38),(-4.25,-4.79)]
    prism('Honed edge',pt(0,0,1.54),blade,.4,'dbf5fa',.145,orient,'metal')
    box('Poll',pt(0,1.39),(5.1,1.98,3.74),'759ab5',.37,orient,'metal')
    sweep('Haft',[pt(x,y) for x,y in [(-3.43,0),(4,0),(9.79,-.14),(16.4,-1.12),(20.53,.06)]],
          [1.04,1.41,1.17,1.28,1.63],'c6732c',10,'wood')
    for x,y,h,r,c in [(-2.59,0,1,1.5,GOLD),(2.79,0,1.45,1.98,GOLD),(12.2,-.57,.99,1.65,GOLD),
                       (19.38,-.28,1.66,1.88,GOLD)]:
        disk(pt(x,y),r,h,c,10,.13,orient@ry(pi/2),'Ferrule','gold')
    for i in range(4):
        disk(pt(13.43+i*1.54,-.74-.27*sin(i)),1.58,1.58,'6a2b26' if i%2 else '943e22',
             9,.12,orient@rz(.09)@ry(pi/2),'Leather','wood')
    disk(pt(.14,-.52,1.75),1.38,.75,GOLD,8,.11,orient,'Boss','gold')
    turn('Rivet',pt(.14,-.52,2.12),[(0,.94),(.27,.88),(.68,.42)],'62f4ff',4,orient,style='gem')


def bracket(p,r,a):
    # 寄生在树皮上的橙色层孔菌，奶油色菌缘。
    m=rz(a)@ry(.19)
    for j,(t,c) in enumerate([(0,'ffdf94'),(.22,'fa6220')]):
        bulb(V(p)+V((0,0,t*r)),(r*(1-.09*j),r*(.75-.08*j),r*(.23+.12*j)),c,m,11,
             'round','Shelf')


def stump(R):
    # 古树桩的横断面保持近圆，略微外翻的根颈在年轮外圈形成深浅交错的齿。
    turn('Bole',(0,0,0),[(0,14.82),(2.2,15.1),(9.34,12.24),(15.12,12.55)],'512221',20,style='wood')
    for i in range(13):
        a=i*tau/13
        k=cos(3.3*i)
        sections=[]
        for z,w,da in [(0,16.52+1.31*k,.09),(2,16.36+k,.078),(7.4,14.1,.025),
                       (12.67,13.67,-.023),(14.92+.44*k,13.98,0),(15.46+.52*k,13.37,0)]:
            sections.append([polar(a+q+da,w+v,z) for q,v in
                [(-.26,-2.23),(-.222,-.55),(-.14,.16),(.077,.47),(.21,-.34),(.261,-2.05),(.04,-3.29)]])
        rings('Bark ridge',sections,BARK[i%len(BARK)],style='wood')
        sweep('Chisel mark',[row[2] for row in sections[1:5]],[.05,.27,.23,.02],'f18d39',5,'wood',1)
    end_grain((0,0,15.32),11.98)
    axe()
    moss((-10,-8.89,9.99),3.68,2.36,0,'75a437')
    bracket((-9.29,-10.87,7.25),3.22,-.62)
    bracket((-13.72,-6.6,9.14),2.43,-1.04)
    R.sprig((11.62,-5.3,9.12),7.14,-.59)


def root(R):
    # 伸向空格的板根。宽肩没入树皮，两根细根在地表错开。
    sweep('Buttress root',[(0,0,5.6),(4,.24,5.21),(10,-.35,3.78),(15,1.2,2.82),
                            (19,2.6,1.21),(23,1.82,.72)], [5.29,5.16,3.57,2.74,1.24,.39],
          '914120',9,'wood',2,.086)
    sweep('Anchor',[(6,0,4.39),(11,-2.71,3),(15,-3.98,1.62),(20,-4.66,.54)],
          [2.77,2.61,1.46,.22],'b55e29',8,'wood',2,.07)
    sweep('Root light',[(1,-.8,10.55),(4,0,10.07),(10,-.32,7.24),(15,1.2,5.51),(19,2.7,2.51)],
          [.26,.64,.53,.34,.04],'db7935',6,'wood',1)
    moss((7.53,2.1,7.38),3.45,2.27,0)
    R.sprig((13.25,1.84,3.98),6.29,-.34)


def twig(R):
    # 低矮的断枝从斜锯口到梢部收细，枝根和细端也共用整圈树皮，不留朝下的空断口。
    loops, bands = [], []
    n = 24
    slope = .125  # 折枝截面的水平偏移量与高度之比，两端共用同一锯切方向。
    def section(x,y,z,r,height,color):
        row = []
        for i in range(n):
            a = tau*i/n
            u = r*(1+.045*sin(3*a)+.032*cos(6*a))
            dz = height*u*cos(a)
            row.append((x+slope*dz, y+u*sin(a), z+dz))
        if loops:
            bands.append([color or ('763220','ae5429','ca7133','9e4222')[i%4] for i in range(n)])
        loops.append(row)
    for r,c in [(.73,None),(2.32,'ffba4d'),(2.83,'a9461d'),(4.32,'ffd375'),(4.84,'943d1a'),(5.5,'ae5128')]:
        section(1.61,0,4.54,r,.8,c)
    for row in [(2.7,0,4.54,5.69,.8),(8.56,-.88,4.83,4.71,.98),(13.1,.78,4.19,3.91,1),
                (19,1.42,3.48,3.08,.99),(24,.41,4.45,2.65,.97),(26.55,-.32,5.66,3.05,.78)]:
        section(*row,None)
    for r,c in [(2.94,'bb6127'),(2.19,'923f23'),(.74,'ffd579')]:
        section(27.23,-.32,5.72,r,.78,c)
    paint = timber_shell(R,loops,bands,5,2)
    # 枝根下铺落叶，旁边留下两片浅色木屑，压低贴地处的轮廓。
    bulb((6.42,1.65,.94),(4.82,5.84,1.36),'515523',rz(.04),9,'leaf','Duff')
    leaf((4.47,5.76,.28),2.73,6.92,2.03,1.09,.96,'86ae36',.13)
    leaf((3.57,3.7,.53),1.73,4.61,1.81,1.37,.92,'b2c845',-.15)
    for x,y,a in [(-2.17,-3.34,.42),(1.82,-5.05,-.25)]:
        prism('Shaving',(x,y,.47),[(-1.74,-.85),(1.33,-.83),(2.02,.51),(-1.32,.86)],
              .97,'ffbd59',.11,rz(a)@ry(.21))
    moss((11.28,1.71,8.07),4.09,2.41,0,'86ae36')
    sweep('Sprout',[(17,1.41,4.49),(22,3.65,6.43),(28.54,4.52,7.04)],
          [1.45,1.01,.61],'704227',7,'wood')
    R.sprig((28.54,4.52,7.04),8.94,.24)
    R.sprig((21.82,-.21,5.41),7.41,-1.89)
    return [paint]



def kindling(R):
    # 位于折角处的劈柴，一整摞木料由一根草绳捆住。
    m=rz(.27)
    for j,(y,z,k) in enumerate([(-3.29,3.16,-1.34),(3.1,3.16,.23),(0,8.39,1.15)]):
        p=m@V((k,y,z))
        turn('Split billet',p,[(-8.79,2.92),(-7.82,3.33),(5.84,3.22),(8.21,2.97)],
             BARK[j+1],8,m@ry(pi/2),style='wood')
        for sign in [-1,1]:
            disk(p+m@V(((-8.79 if sign<0 else 8.21),0,0)),2.57,.36,'ffc263',8,.12,m@ry(pi/2),'Split face','wood')
        box('Peeled wood',p+Z*2.91,(15.93,1.41,.49),'ed973b',.21,m,'wood')
    for x in [-2.1,-.32,1.41]:
        loops=[]
        for i in range(18):
            a=tau*i/18
            radius=6+.49*cos(3*a)
            loops.append([m@V((x+.85*sin(b),(radius+.85*cos(b))*sin(a),
                                5.43+(radius+.85*cos(b))*cos(a))) for b in [j*tau/7 for j in range(7)]])
        rings('Hemp',loops,'f3b553',style='wood',closed=True)
    R.sprig((-6.16,2.21,5.68),6.24,1.98)


def sawn(R, x0, x1, radius, yaw, phase, slope):
    # 树皮、斜切口和两端髓心是同一张网格。按截面由左髓心扫到右髓心，中途不封面。
    span = x1-x0
    center = V(((x0+x1)/2, 0, radius*.96))
    rotate = rz(yaw)
    loops, bands = [], []
    count = 40
    grain = [('8b3c20',.092), ('ffbb50',.22), ('ad4a1b',.279), ('ffc565',.312),
             ('f9a73d',.472), ('b05222',.537), ('ffcf67',.567), ('ffbc52',.711),
             ('c36825',.754), ('ffda79',.84), ('7f391d',.876), ('ba5728',.97)]
    def cut(side):
        # 两端只切换平面的位置，保留同一斜率。年轮稍偏心，裂纹只用面色表现。
        size = radius*(1.15 if side < 0 else .982)
        face = []
        for j,(tint,r) in enumerate(grain):
            loop, colors = [], []
            for i in range(count):
                a = tau*i/count + phase + .062*sin(2*tau*i/count+r)
                wave = .039*sin(3*a+side*r)+.026*cos(5*a+r)
                flute = (-.056,-.015,.012,.007,-.021)[i%5]
                w = r*size*(1+wave+(flute if j==len(grain)-1 else 0))
                y = w*sin(a)+.067*size*(1-r)
                z = w*cos(a)-.061*size*(1-r)
                x = side*span*.5 + slope*z
                loop.append(center+rotate@V((x,y,z)))
                crack = (i==6+side and 5<=j<=9) or (i==25-side and 8<=j<=9)
                colors.append('7c3421' if crack else tint)
            face.append((loop,colors))
        return face

    left, right = cut(-1), cut(1)
    for j,(row,colors) in enumerate(left):
        loops.append(row)
        if j: bands.append(colors)

    # 一圈八瓣的起伏沟槽。沿长轴逐渐旋偏纹理，保持主干笔直、两端木芯完整。
    def bark(j):
        result = []
        for i in range(count):
            k = i//5
            body = BARK[(k+int(phase*7))%len(BARK)]
            light = 'ef9b4b' if (j+k*3)%5 < 2 else 'be6531'
            result.append(('652c23','9e4826',body,light,'874323')[i%5])
        return result
    stations = max(5,round(span/6))
    for j in range(stations+1):
        t = j/stations
        f = sin(pi*t)
        row = []
        for i in range(count):
            if j==0 or j==stations:
                # 按端盖边缘回倒一圈，把树皮包到锯口。
                edge_point = (left if j==0 else right)[-1][0][i]
                a = tau*i/count+phase
                shift = V((1.08 if j==0 else -1.08, .36*sin(a), .36*cos(a)))
                row.append(edge_point+rotate@shift)
                continue
            ridge = i//5
            a = tau*(ridge+(0,.10,.22,.774,.852)[i%5])/8+phase
            a += f*(.119*sin(7*t+ridge)+.074*sin(12*t))
            edge = 1.15-.168*t
            k = edge-(edge-.88)*min(1,3*f)
            ridges = (.846,.971,1.028,1.018,.965)[i%5]
            r = radius*k*ridges*(1+.038*cos(3*a+t*3)+f*.038*sin(t*10+ridge))
            y, z = r*sin(a), r*cos(a)
            x = (span-2.1)*(t-.5) + slope*z
            row.append(center+rotate@V((x,y,z)))
        loops.append(row)
        bands.append(bark(j))
    bands.append(bark(stations+1))
    for j in reversed(range(len(right))):
        loops.append(right[j][0])
        if j: bands.append(right[j][1])
    return timber_shell(R,loops,bands,len(grain)-1,len(grain)-1)


def timber_shell(R,loops,bands,front,back):
    count = len(loops[0])
    assert len(bands)==len(loops)-1
    # 髓心用辐射三角扇，避免导出器在近圆的四十边形边缘切出过细的三角面。
    vertices = [V(p) for ring in loops for p in ring]
    faces = []
    for j in range(len(bands)):
        for i in range(count):
            a,b = j*count+i,j*count+(i+1)%count
            faces.append((a,b,b+count,a+count))
    for start in (0,count*len(bands)):
        center = len(vertices)
        vertices.append(sum(vertices[start:start+count],V())/count)
        for i in range(count):
            faces.append((center,start+i,start+(i+1)%count))
    ob = R.W.geo('Sawn timber',vertices,faces,'b4b4b4',style='wood')
    assert len(ob.data.polygons)==len(faces)

    def paint():
        # 复用统一的接触阴影和硬边法线，按面覆盖色相，不在木芯上叠放薄圆片。
        data = ob.data.color_attributes['Pigment'].data
        normals = [n.vector.copy() for n in ob.data.corner_normals]
        for face in ob.data.polygons:
            stripe, i = divmod(face.index,count)
            color = R.rgb(bands[stripe][i] if stripe<len(bands) else '8b3c20')
            # 髓心和年轮采用各自锯面的真实外法线，边缘不与树皮混合。
            if stripe<front or stripe>=len(bands)-back:
                for k in face.loop_indices: normals[k] = face.normal
            for k in face.loop_indices:
                brightness = data[k].color_srgb[1]*255/180
                data[k].color_srgb = (*[min(1,c*brightness/255) for c in color],1)
        ob.data.normals_split_custom_set(normals)
    return paint


def bramble(R, start, stop, r):
    # 藤从锯口后方绕上小段木料，芽和刺从藤节长出。
    vine = []
    for i in range(25):
        a = -1.77+i*.206
        x = start + (stop-start)*i/24
        vine.append(V((x,r*sin(a),r*(1+cos(a)))))
    sweep('Briar',vine,.87,'779337',7,'leaf',1)
    for i in [5,14,18]:
        p = vine[i]
        outward = (p-V((p.x,0,r))).normalized()
        sweep('Thorn',[p,p+outward*1.16+V((.48,0,0)),p+outward*1.81+V((1.75,0,0))],
              [.87,.61,.08],'e8ad59',6,'wood',1)
    R.sprig(vine[9],7.07,2.3)


def slash(R, x):
    # 两截锯木之间露出覆草的枯枝。枝叶低于木芯，避开斜切面。
    def p(u,v,h): return V((x+u,v,h))
    bulb(p(.1,0,1.06),(5.55,5.9,1.19),'58662d',n=10,style='leaf',name='Duff')
    sweep('Deadfall',[p(-5.22,3,1.91),p(-4,-.74,1.82),p(1,.49,2.12),p(4,3,1.88),p(5.81,4.45,1.4)],
          [1.51,1.87,1.49,1.26,.73],'784020',8,'wood',2)
    sweep('Fork',[p(-2,-.5,1.26),p(.6,-3.37,1.42),p(5,-5.31,2.31)],
          [1.18,.85,.58],'ae652c',7,'wood')
    R.sprig(p(-3.12,-.39,1.93),7.84,1.36)
    R.sprig(p(.12,.46,2.51),6.45,3.84)
    for i,(a,l,c) in enumerate([(-1.14,7.35,'74a533'),(-.16,7.06,'89bd42'),(-.67,8.65,'bad253')]):
        leaf(p(1,-1.19,1.64),a,l,1.77,2.8+i,1.27,c,.18)
    for u,v,a in [(-4.36,-3.61,.91),(-2,-4.96,-.42),(4,2,.37)]:
        prism('Shaving',p(u,v,1.27),[(-2,-.94),(1.45,-.81),(2.5,.32),(-1.4,1)],
              .92,'ffbc63',.11,rz(a)@ry(.23))


def brush(R):
    # 仅在两格直段之外还有第三个支路时，放一丛枯木与层孔菌。
    slash(R,0)
    sweep('Kindling',[(-12,1,1.82),(-8,2.3,1.42),(-2,1.81,1.59),(7,1.17,2.13)],
          [1.16,1.48,2.04,2.33],'99471f',8,'wood')
    bracket((6.13,2.11,4.03),3.18,.22)
    bracket((3.68,4.86,3.44),2.21,1.31)
    R.sprig((4.71,1.23,2.83),7.94,-.68)


def ground(parts):
    # 同一件模型里的每段木料和地表枯枝单独落地，不用粗木的最低点垫高其他分件。
    floor = min(v.co.z+ob.location.z for ob,_,_ in parts for v in ob.data.vertices)
    for ob,_,_ in parts:
        ob.location.z -= floor


def fallen(R,count):
    # 四、五格都用一粗一细两段。断口相向，地表的枯枝、木屑和草丛跨过中间留白。
    half = (count-1)*15.71
    split = count >= 4
    end = half+2.6 if not split else half-59.0
    left = -half-2.6
    slope = -.135 if split else .135  # 锯口相对横截面倾斜约 7.7°，两截木料各自沿本地木轴切割。
    paints = [sawn(R,left,end,8.56,.031 if split else 0,.32,slope)]
    # 侧面短枝的小金色锯口、橙色层孔菌和鲜叶各有独立的轮廓。
    x = end-13.73
    axis = V((-.12,-.83,.54)).normalized()
    p = V((x,-3.21,12.04))
    m = axis.to_track_quat('Z','Y').to_matrix()
    turn('Snag',p,[(0,3.67),(2.66,3.36),(4.52,2.38),(5.22,2.54)],'8b3a22',9,m,0,'wood')
    disk(p+axis*5.24,2.03,.37,'ffcb66',9,.11,m,'Stub','wood')
    R.sprig((x-1.53,-3.45,14.02),6.64,2.85)
    if end-left > 55:
        x = left+33.83
        moss((x,1.67,15.05),6.6,4.36,0,'84b632')
        bracket((x-1.96,5.86,13.72),3.04,.29)
        bracket((x+2.44,6.65,12.96),2.17,.05)
        for r,h,c in [(3.17,15.21,'722f1b'),(2.36,15.65,'d6873c'),(1.35,16.05,'65281d')]:
            bulb((left+16.36,1.51,h),(1.29*r,r,.81),c,rx(-.15),10,'wood','Knot')
    ground(R.W.parts)
    if split:
        start = half-34.24
        offset = len(R.W.parts)
        paints.append(sawn(R,start,half+2.67,6.49,-.118,1.22,slope))
        bramble(R,start+10.6,half-7.5,6.21)
        ground(R.W.parts[offset:])
        offset = len(R.W.parts)
        slash(R,(end+start)*.5)
        ground(R.W.parts[offset:])
        # 只在粗端靠地的一侧生草，叶尖朝外，避开木芯。
        offset = len(R.W.parts)
        for i,(a,l,w,h,tint) in enumerate([(-1.92,5.5,1.69,4.12,'94bc35'),(-2.85,6.64,1.96,6.91,'67952b'),
                                           (-1.21,4.7,1.81,4.45,'b2c951')]):
            leaf((left+7.51,-7.86,1.3),a,l,w,h,1.61,tint,i*.08)
        ground(R.W.parts[offset:])
    return paints



def coin(x,y,z,r,a=0,tilt=0,stamp=True):
    m=rz(a)@rx(tilt)
    p=V((x,y,z))
    turn('Ducat',p,[(-.66,.86*r),(-.44,r),(.28,r),(.55,.88*r)],'f6a626',10,m,style='gold')
    if stamp:
        disk(p+m@Z*.58,r*.69,.19,'ffda52',10,0,m,'Face','gold')
        disk(p+m@Z*.72,r*.345,.18,'d38212',4,0,m,'Mint','metal')


def jewel(p,r,c,m=I):
    turn('Cut stone',p,[(-.6*r,.11*r),(0,r),(.21*r,r),(.71*r,.58*r)],c,6,m,style='gem',phase=.21)
    # 朝光的一个小三角面。
    q=V(p)+m@V((-.245*r,.183*r,.711*r))
    prism('Glint',q,[(-.19*r,0),(.12*r,.25*r),(.01*r,-.18*r)],.083,'fffbd1',0,m,'matte')


def coffer():
    # 箱体与金属包边。圆弧箱盖绕真实铰链翻开，切口内侧镶酒红衬里。
    gold='ed9d2d'
    box('Case',(0,0,3.82),(23,14.32,7.63),'481d24',.49,style='wood')
    for j,tint in enumerate(['873321','a74922','c85b25']):
        box('Slat',(0,0,1.83+j*2.31),(23.32,14.69,2.23),tint,.32,style='wood')
    for z in (.84,7.63):
        box('Trim',(0,0,z),(24.02,15.58,1.52),gold,.32,style='gold')
    for x in [-8.67,8.67]:
        box('Inset',(x,0,4.42),(3.81,15.52,7.46),INK,.29,style='wood')
        box('Brass',(x,0,4.45),(3.14,15.97,7.81),GOLD,.31,style='gold')
        for y in (-7.91,7.91):
            for z in (2.29,6.56):
                disk((x,y,z),.57,.37,'86402b',8,.07,rx(pi/2),'Rivet')
        disk((x,7.36,8.58),1.24,4.81,'a45026',10,.2,ry(pi/2),'Hinge')
    for sign in [-1,1]:
        box('Rail',(sign*11.33,0,8.99),(1.55,15.45,1.81),GOLD,.25,style='gold')
        box('Lining',(0,sign*7.11,8.99),(22.4,1.28,1.68),gold,.23,style='gold')
    box('Velvet',(0,0,8.58),(21.91,13.02,1.49),'682139',.47,style='matte')
    h=V((0,6.82,8.91))
    tilt=rx(-1.31)
    def pos(x,y,z): return h+tilt@V((x,y-6.82,z))
    def arch(x,width,rad,color,style):
        section=[(-rad*cos(k*pi/12),rad*sin(k*pi/12)) for k in range(13)]
        rings('Lid',[[pos(x+d,y,z) for y,z in section] for d in (-.5*width,.5*width)],
              color,.23,style)
    arch(0,22.83,6.77,'9e391c','wood')
    for x in [-8.61,8.61]:
        arch(x,3.32,7.37,'53272c','wood')
        arch(x,2.55,7.76,GOLD,'gold')
    for x in [-11.33,11.33]:
        arch(x,1.22,7.02,'e99933','gold')
        box('Lid stile',pos(x,0,-.22),(1.27,14.35,1.35),GOLD,.21,tilt,'gold')
    box('Padded silk',pos(0,0,-.49),(21.58,12.95,1.6),'871d38',.51,tilt,'matte')
    for y in [-6.51,6.34]:
        box('Lip',pos(0,y,-.38),(23.78,1.81,2.32),GOLD,.31,tilt,'gold')
    for x in (-8.51,-4.29,4.29,8.51):
        disk(pos(x,-6.53,-.63),.57,.6,'7b3920',8,.09,tilt@rx(pi/2),'Stud')
    box('Tiara',pos(0,-6.69,-.68),(5.13,1.42,5.13),'f7b234',.28,tilt@ry(.785),'gold')
    turn('Topaz',pos(0,-7.54,-.68),[(0,2.58),(.57,2.37),(1.11,1.42)],'21ebfc',4,tilt@rx(pi/2),style='gem')
    # 一整座金山藏在箱口内，三个局部高光在俯视时依然可辨。
    bulb((0,-1.11,8.76),(10.75,6,3.23),'e79522',I,12,'gold','Treasure')
    for i,(x,y,z) in enumerate([(-8,-3,10.49),(-6,.15,11.36),(-3,-4,11.46),(.4,-1,12.08),
                                (1.33,-4.22,11.44),(5.37,-3.72,10.71),(8.33,-2,10.89),(6.13,.23,11.64)]):
        coin(x,y,z,2.41,i*.93,.43*cos(i*1.6))
    jewel((-5.09,-1.42,12.32),3.58,'16e5ed',rz(.43)@rx(.35))
    jewel((5.21,-3.06,11.91),2.73,'ff3b48',rz(-.44)@ry(-.18))
    # 斜面锁牌朝向俯视相机，锁孔宽度能保留到棋盘原尺寸。
    lock=V((0,-8.04,7.05))
    m=rx(.84)
    corners=[(-3.46,-1.94),(0,-3.85),(3.46,-1.94),(3.45,1.82),(2.25,2.91),(-2.25,2.91),(-3.45,1.82)]
    prism('Lock shadow',lock,corners,1.82,INK,.24,m,'metal')
    prism('Lock',lock+m@Z*1.01,[(x*.91,y*.91) for x,y in corners],1.13,GOLD,.29,m,'gold')
    disk(lock+m@V((0,.36,1.62)),1.16,.36,'36172a',9,.06,m,'Keyhole','wood')
    prism('Bit',lock+m@Z*1.71,[(-.74,-1.91),(.74,-1.91),(.32,.18),(-.32,.18)],.27,'351629',0,m,'wood')


def hoard():
    # 溢出箱口的多层金币连成不规则的金堆，中央宽，两端收窄。
    bulb((0,0,1.16),(12.29,4.19,1.61),'b56614',I,10,'metal','Gold dust')
    for i,(x,y,r) in enumerate([(-11,1.22,2.27),(-7.65,-1.76,3.64),(-6.01,2.24,2.61),
            (-2.19,.62,3.22),(-1.62,-3.15,2.82),(2.32,3.26,3.15),(3.78,-.85,3.31),
            (8.12,1.58,3.25),(9.14,-3.27,2.1),(12,2.36,2.46)]):
        coin(x,y,1.64+1.04*sin(i*3.94)+.58*(1-abs(x)/12),r,1.23*i,.3*sin(i),i%2==0)
    coin(-1.44,-.33,3.44,3.31,.3,.21)
    for i,(x,y,r,h) in enumerate([(-7.53,4.08,2.73,1),(-6.06,.12,3.15,3),
                                 (3.76,-3.88,2.98,2),(8.16,4.44,2.41,1),(1.09,5.12,1.91,1)]):
        for j in range(h):
            coin(x-.26*j,y-.17*j,1.31+j*1.28,r,i*1.91,.15*cos(i*2),False)
    coin(-8.29,-3.93,4.94,2.85,.74,.66,False)


def key():
    # 三叶弓柄、蓝釉包心与方齿。
    box('Bit',(6.57,-1.66,1.03),(4.34,3.18,1.62),'ca7123',.27,style='metal')
    for x in [5.25,8.35]:
        box('Ward',(x,-2.62,1.47),(1.47,4.85,1.78),GOLD,.26,style='gold')
    disk((2,0,1.52),1.49,15.01,GOLD,9,.19,ry(pi/2),'Shaft','gold')
    disk((.96,0,1.52),2.04,2.21,'ea9223',10,.22,ry(pi/2),'Collar','gold')
    for a in [.69,pi,-.69]:
        p=V((-5.44,0,1.46))+polar(a,3.78)
        turn('Bow',p,[(.66,2.34),(.95,1.29),(-.34,1.21),(-.64,2.51)],GOLD,10,style='gold',closed=True)
    disk((-5.27,0,1.69),3.29,2.9,'d26a1e',10,.38,I,'Cameo','gold')
    jewel((-5.33,0,3.25),2.68,'2be3ff')
    coin(4.88,4.37,.71,3.19)


def purse():
    turn('Pouch',(0,0,0),[(.21,4.67),(1.25,6.43),(5.88,7.52),(9.5,6.32),(11.82,3.29),
            (13.16,2.41),(14.95,4.53),(16.64,4.94),(17.05,3.44),(16.31,2.06)],'b32445',11,style='matte')
    for j in range(6):
        a=j*tau/6
        sweep('Fold',[polar(a+.2,r,z) for r,z in [(7.24,6.35),(5.91,9.48),(3.44,11.63),(2.38,13.21)]],
              [.16,.72,.68,.19],'e34840',6,'round',1)
    disk((0,0,12.52),3.82,1.84,GOLD,11,.31,I,'Tie','gold')
    sweep('Drawstring',[(.74,-3.19,12.8),(3,-5.94,10.44),(6.18,-4.42,6.22),(6.62,-3.11,4.71)],
          .49,'fbb343',6,'gold')
    disk((6.24,-4.34,6.31),1.92,1.25,GOLD,9,.17,rx(.52),'Seal','gold')
    coin(0,0,16.75,2.88,.24,.1)
    coin(-4,-6.6,1.08,3.28,.29,-.3)
    coin(-8,-2,.93,2.61,.86,-.17)


def cache():
    for i,(x,y,n) in enumerate([(-5,-1,3),(3,5,2),(5,-3,4),(0,-6,1)]):
        for j in range(n): coin(x+.21*j,y,.69+1.12*j,3.86,i*.55,0,j==n-1)
    jewel((-2.58,-.81,5.72),5.38,'0ee1fc',rz(.38)@rx(.37))
    jewel((6.25,-1.33,5.35),2.56,'42ee8c',rz(.94)@rx(.23))


def crown():
    # 五峰小王冠，金齿朝外，紫红衬料填在齿根。
    m=ry(.41)@rx(.46)
    c=V((0,1,5.58))
    turn('Diadem',c,[(-2.48,7.12),(-1.68,7.49),(-.73,6.81),(1.78,6.97),(2.37,7.58)],GOLD,15,m,style='gold')
    bulb(c+m@Z*1.77,(6.98,6.73,4.84),'aa193c',m,12,'matte','Velvet')
    for i in range(5):
        a=i*tau/5
        orient=m@rz(a)@rx(1.32)
        center=c+m@polar(a-pi/2,7.11,1)
        prism('Point',center,[(-3.82,-.56),(0,6.83),(3.82,-.56)],1.69,GOLD,.24,orient,'gold')
        jewel(center+orient@V((0,1.23,1.07)),1.78,'29f5fb',orient)
        bulb(center+orient@V((0,6.1,0)),(1.31,1.31,1.31),'ffce48',I,8,'gold')
    disk(c+m@Z*6.48,1.96,1.81,GOLD,8,.23,m,'Orb','gold')


def litter():
    # 地表的木屑与蕨叶。给断柴留出落地位置，不从树身再生一条根。
    bulb((1,-.64,1.21),(11.31,4.78,1.29),'4a4d24',rz(.08),9,'leaf','Duff')
    for x,y,a,l,c in [(-1,-1,2.73,10.82,'a1bb31'),(-1,-1,3.62,10,'59832c'),
                      (1,-1,.48,9.29,'b1d54b'),(1,-1,-.53,7.67,'659d32'),(-.66,-1,1.64,6.53,'659a39')]:
        leaf((x,y,1.61),a,l,2.97,1.24,1.41,c,.05)
    for x,y,a in [(-4.4,2.33,-.3),(-2.43,-3.34,.27),(4.71,.37,-.75)]:
        prism('Chip',(x,y,3.55),[(-2,-1),(1.7,-.91),(2.6,.45),(1.31,1.18),(-2.21,.57)],
              1.13,'f5a449',.16,rz(a)@ry(.23))


def roast(R):
    # 复用单格的烤腿，保留刀痕和髓骨比例，用一只木盘托住。
    R.ham()
    for part,_,_ in R.W.parts:
        part.location += V((.011,-.005,.105))
    turn('Serving board',(0,0,0),[(0,13.21),(.62,14.67),(1.94,14.74),(2.42,14.16),(2.42,13.49),(1.87,12.82)],
          'a65328',14,style='wood')
    for i in range(7):
        leaf((0,0,1.89),tau*i/7,14.38,4.58,1.95,1.05,'86b734' if i%2 else '467f33',.09)
    for p in [(-8.06,7.82,4.52),(-5.63,9.61,4.62)]:
        bulb(p,(2.38,2.32,2.34),'ee3021',n=8)


def herbs():
    bulb((0,.58,.93),(12.37,4.56,1.04),'315328',I,9,'leaf','Garnish')
    for i in range(6):
        x=(i//2-1)*6.5
        a=(1 if i%2 else -1)*(.92+.41*sin(i*2.91))
        leaf((x-1.21,0,1.41),a,7.51,3.22,2.34,1.01,
             ('6da82f','b1c736','8cbb34')[i%3],.12)
    for i in range(3):
        bulb((-4.18+i*3.42,1.36*cos(i*3.5),2.76),(2.16,2.09,2.01),'d73419',n=8)


def slices():
    for i in range(3):
        p=V((-4.49+4.31*i,.35*cos(i*3),1.77+i*1.06))
        m=rz(.13)@ry(-.21)
        for r,h,z,c in [(6.61,2.49,0,'b83416'),(6.23,.71,1.29,'ffdc84'),(5.29,.53,1.71,'e95232'),
                        (1.68,.51,1.93,'ffd79d'),(.93,.43,2.12,'a63c24')]:
            disk(p+m@Z*z,r,h,c,14,.17,m,'Carve','round')


def bread():
    bulb((0,0,4.25),(9.94,6.41,4.75),'d87c29',rz(.14),12,'round','Loaf')
    for x in (-4.33,0,4.33):
        path=[]
        for j in range(7):
            y=(j-3)*1.39
            xx=x+.35*y
            h=4.09+4.75*max(.001,1-(y/6.53)**2-(xx/10.27)**2)**.5
            path.append((xx,y,h))
        sweep('Crust',path,[.16,.75,1.07,1.12,1.01,.69,.12],'ffd87a',7,'round',1)


def apple():
    for i,(x,y,c) in enumerate([(3.16,3.04,'9cbd32'),(-4.91,-.54,'fa4128'),(3.69,-4.01,'ea4525')]):
        turn('Apple',(x,y,1.42*i),[(0,1.71),(.83,3.42),(4.64,4.62),(7.41,4.53),(8.67,2.48),(7.94,.66)],
             c,10,style='round')
        sweep('Stem',[(x,y,7.77+i*1.42),(x+1.13,y+.71,10.73+i*1.42)],.63,'6b3118',6,'wood',1)
        leaf((x,y,8.74+i*1.42),i*2.22,5.81,1.98,1.56,.87,'76b62b')


def cheese():
    wedge=[(-9,-4),(-9,3.92),(-6,6.18),(-1.21,7.45),(9.92,6.28),(9.81,-5.1)]
    prism('Rind',(0,0,1.58),wedge,3.16,'e86619',.42,I,'round')
    prism('Cheddar',(0,0,5.27),wedge,5.14,'ffcc43',.47,I,'round')
    for x,y,r in [(-5,-1,1.94),(-1,3.84,1.01),(3.01,-1.43,1.39),(6.77,3.63,1.94)]:
        disk((x,y,7.89),r,.37,'de8124',9,.12,I,'Eyes','round')


def pieces(kind, R):
    if kind=='wood':
        return {'Stump':partial(stump,R), 'Root':partial(root,R), 'Bough':partial(twig,R),
                'Billets':partial(kindling,R), 'Litter':litter, 'Brush':partial(brush,R),
                **{'Log%d'%i:partial(fallen,R,i) for i in range(2,6)}}
    if kind=='chest':
        return {'Coffer':coffer,'Hoard':hoard,'Purse':purse,'Key':key,'Gems':cache,'Crown':crown}
    if kind=='ham':
        return {'Roast':partial(roast,R),'Herbs':herbs,'Slices':slices,'Bread':bread,
                'Cheese':cheese,'Apple':apple}
    return {}
