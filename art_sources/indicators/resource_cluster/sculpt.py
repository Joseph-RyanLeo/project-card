"""资源整件造型。硬质道具和柔性造型共用单格的厘米制工具、涂装与导出流程。"""
from importlib.util import spec_from_file_location, module_from_spec
from math import sin, cos, pi, tau
from pathlib import Path
import sys
import bpy
import bmesh
from mathutils import Vector as V, Matrix as M

sys.dont_write_bytecode = True
SRC = Path(__file__).resolve().parent
OUT = SRC.parents[2]/'assets/props/indicators/resource_cluster'
spec = spec_from_file_location('resource_paint', SRC.parent/'resource/build.py')
R = module_from_spec(spec)
spec.loader.exec_module(R)
W = R.W
sys.path.insert(0, str(SRC))
import still_life
from build import Z, rings, turn, sweep, bulb, leaf, mushroom, rx, ry, rz, polar

BONE = 'e8cb94'
IVORY = 'ffe6af'
FERN = '81b432'


def rail(name, sections, color, style='wood', n=12):
    # x、中心高度、横向半径、竖向半径、迎面斜度。截面沿长轴分布。
    return rings(name, [[(x+s*h*cos(a), w*sin(a), z+h*cos(a)) for a in [i*tau/n for i in range(n)]]
                        for x,z,w,h,s in sections], color, style=style)


def skull(x, w):
    # 俯视角的兽颅，突出的颧弓、眉骨与内收的吻部。
    def p(a,b,z): return V((x+w*a,1.24*w*b,w*z))
    rows=[]
    for a,r,z,h in [(-1.32,.32,.43,.32),(-1.13,.44,.48,.4),(-.69,.45,.58,.42),
                    (-.38,.72,.72,.56),(.04,.85,.75,.65),(.48,.79,.68,.61),(.83,.53,.59,.44)]:
        rows.append([p(a,r*sin(t),z+h*cos(t)) for t in [j*tau/12 for j in range(12)]])
    rings('Cranium', rows, IVORY, style='round')
    for s in (-1,1):
        bulb(p(-.29,s*.465,1.168),(w*.359,w*.316,w*.152),'433144',
             rz(-s*.39)@rx(-s*.52),9,'matte','Socket')
        bulb(p(-1.12,s*.15,.874),(w*.16,w*.085,w*.047),'65382d',
             rz(s*.24),7,'matte','Naris')
        sweep('Orbit',[p(-.42,.16*s,1.32),p(-.03,.42*s,1.45),p(.16,.75*s,1.16),p(.09,.83*s,.64)],
              [w*a for a in [.094,.166,.153,.087]],IVORY,7)
        sweep('Horn',[p(.27,.51*s,1.03),p(.53,.93*s,1.3),p(.87,1.04*s,1.57),p(1.53,.84*s,1.79)],
              [w*a for a in [.314,.271,.162,.018]],BONE,9,groove=.026)
        for a in [-1.13,-.84,-.56]:
            turn('Fang',p(a,s*.34,.36),[(-.36*w,.023*w),(0,.11*w),(.125*w,.09*w)],
                 IVORY,7,ry(.31),0,'round')
    sweep('Crest',[p(.72,0,1.06),p(.16,0,1.47),p(-.4,0,1.28),p(-.92,0,.99)],
          [w*.025,w*.117,w*.10,w*.036], 'fff2c4', 6, sub=1)


def bones(L, broad, spur):
    if spur:
        for x,y,r in [(-16,0,2.2),(2,.8,2.69),(15,-3,2.22)]:
            R.knuckle((x,y,2.92),rz(-.18),r,IVORY)
        sweep('Foreleg',[(-18,0,3),(-9,1,2.7),(2,.8,3),(15,-3,3)],
              [2.1,1.56,1.98,1.39],BONE,8)
        for i in [-1,0,1]:
            sweep('Claw',[(14,-3,2.4),(18,i*2.3-2,2.2),(21,i*3.9-1,1.25)],
                  [1.33,1.01,.16],IVORY,7)
        return
    w = 6.77 if broad else 8.36
    head = -L+w*1.26
    skull(head,w)
    start = head+.57*w
    N = 8 if broad else 16
    def vert(t): return V((start+t*(L-start), .79*sin(t*6), 5.61+2.72*sin(t*pi*1.41)-2.26*t))
    sweep('Notochord',[vert(i/N) for i in range(N+1)],
          [(.68+1.61*(1-i/N)) for i in range(N+1)],'bb9166',8,sub=1)
    for i in range(N):
        t = (i+.46)/N
        x,y,h = vert(t)
        f = (1-.61*t*t)
        d = (L-start)/N
        r = (2.05 if broad else 2.84)*f
        rail('Vertebra',[(x+a*d,h,r*s,r*s*.97,0) for a,s in
              [(-.48,.88),(-.26,1.06),(.09,.83),(.33,1),(.45,.77)]],
              IVORY if i%3 else 'edcf9a', n=8)
        sweep('Neural spine',[(x,y,h+r*.38),(x+.67,y,h+r*1.18),(x+1.44,y,h+r*1.72)],
              [r*.57,r*.42,r*.079],'fff2cd',6,sub=1)
        if i >= N-2: continue
        for s in (-1,1):
            shoulder = i < (5 if broad else 7)
            if shoulder:
                width = (9.76 if broad else 8.95)*(.66+.36*sin(.31+i*(.65 if broad else .53)))
                path = [(0,.15,h),(.36,.63,h*.98),(.58,.91,h*.71),(.45,1,h*.34),(.08,.89,.89)]
                sweep('Rib',[(x+a*d,y+s*width*b,z) for a,b,z in path],
                      [1.42,1.16,1.06,.79,.19],BONE if i%2 else IVORY,7)
            else:
                sweep('Transverse process',[(x,y,h),(x+.84,y+s*r*1.59,h-.23),
                       (x+d*.74,y+s*r*2.57,h-1.17)], [1.31*f,1.22*f,.14],BONE,6)
    if broad:
        # 前爪由肩胛向颅骨两侧抱拢，后肢在尾根两侧折起，给宽体轮廓留下负空间。
        for s in (-1, 1):
            def leg(name, joints, radii):
                sweep(name,[(x,s*y,z) for x,y,z in joints],radii,BONE,7,'round',1)
            leg('Humerus', [(-4.7,2,6.4),(-5.54,5.82,5.64),(-6.62,9.68,3.6)], [1.73,1.07,1.51])
            leg('Radius', [(-6.58,9.56,3.6),(-9.81,10.63,2.42),(-13,9.65,1.35)], [1.14,.78,1.04])
            leg('Haunch', [(7.34,.3,6.65),(8.47,3.37,5.17),(10.74,7.6,3.15)], [1.55,1.22,1.65])
            leg('Shin', [(10.63,7.58,3.07),(9.29,9.06,2.16),(6.94,10.36,1.39)], [1.17,.89,.99])
            for x,y in [(-13,9.61),(7,10.19)]:
                for j in [-1,0,1]:
                    leg('Talon', [(x+.33,y,1.53),(x-1.22,y+j,1.29),(x-2.33+.5*abs(j),y+1.65*j,.69)],
                        [.62,.49,.089])
    sweep('Tail point',[vert(.91),vert(.97),vert(1.02)],[1.36,1.12,.14],IVORY,7)


def bed(L,colors,height,stone=False):
    # 一条贯穿整块的多面岩脊。滚折的台阶与断面共用连续的纵向轮廓。
    n = max(7,round(L*.34))
    rows = []
    for j in range(n+1):
        t = j/n
        x = L*(2*t-1)
        w = (6.5+1.57*sin(t*pi)+.47*cos(j*2.4))*(.63 if j in (0,n) else 1)
        h = height*(.82+.23*sin(t*pi)+.19*cos(j*1.75))*(.58 if j in (0,n) else 1)
        rows.append([(x+cos(i*2.45+j)*1.13,y*w+sin(j*1.17),z*h) for i,(y,z) in enumerate(
            [(-.84,.01),(-1,.32),(-.86,.73),(-.64,.95),(.27,1.1),(.84,.82),(1,.37),(.79,.01)])])
    rings('Escarpment',rows,colors[0],style='rock')
    for i,(t,s,r) in enumerate([(-.6,1,.6),(-.22,-1,.83),(.28,1,.76),(.69,-1,.67)]):
        R.rock(L*t,5.65*s,r*L*.33,r*5.67,r*height*.97,colors[(i+1)%len(colors)],.03,.13*cos(i))
    if stone:
        W.moss((-L*.23,1.85,height*1.08),min(L*.33,9.4),5.85,0,FERN)
        R.sprig((L*.54,-4.14,height*.73),6.06,-.68)
    else:
        R.sprig((-L*.65,4.12,height*.71),6.24,2.35)


def stone(L, broad, spur):
    bed(L, ['858ea5','616785','a1a8b4','777e95'],11 if not spur else 7, True)
    if spur:return
    for i,(x,y,w,h) in enumerate([(-.57,-.72,.29,12.7),(.21,.92,.41,14.5),(.76,-1.25,.22,8.66)]):
        slab = R.rock(L*x,y,L*w,6.71,h,['979ca7','848da5','a2acbc'][i],.08,.22*cos(i*2))
        if i == 1:
            R.stroke(slab,[(L*x+L*w*t,y+v) for t,v in [
                (-.38,5.12),(-.19,1.92),(.12,1.08),(.09,-1.34),(.34,-3.96)]],.38,'3f3e53','rock')
            R.stroke(slab,[(L*x+L*w*t,y+v) for t,v in [
                (-.38,4.86),(-.19,1.63),(.12,.82)]],.19,'dfdfcf','rock')
    W.moss((L*.62,2.01,10.74),min(5.3,L*.19),3.68,0,'91af42')


def ore(L, broad, spur, gold):
    bed(L, ['533a48','846866','64434a'] if gold else ['373960','515981','464a71'],5.7)
    # 顶部的斜切亮面和次级小切面随矿脉起伏，不按格重复矿堆。
    if gold:
        for sign in (-1,1):
            path = [(t*L,sign*(3.44+.87*sin(22*t)),5.44+.51*sin(t*11)) for t in [i*.1 for i in range(-9,10)]]
            sweep('Lode',path,.57,'eba633',6,'gold',1)
    crystals = [(-.69,-1,4.61,8.24,-.73),(-.43,1.5,5.62,12.7,-.55),
                (-.06,.57,8.09,20.4,-.18),(.28,-1.5,6.14,14.87,.43),
                (.65,1.23,4.07,9.11,.62),(.85,.3,3.16,5.9,.51),
                (.06,-5.26,3.31,8.79,.13),(-.31,5.64,3.11,7.21,-.17)]
    if broad: crystals = [crystals[i] for i in [0,2,3,6,7]]
    if spur: crystals = [(-.05,1,5.63,10.66,.26),(.58,-1,3.68,6.45,.61)]
    for i,(t,y,r,h,angle) in enumerate(crystals):
        base = V((L*t,y,3.55))
        m = ry(angle)@rx(.18*cos(i*3))@rz(.37*i)
        if gold:
            levels = [(.0,.61),(.41,1),(.81,.92),(1,.56)]
            outline = [(-.95,-.53),(-.22,-1),(.72,-.78),(1,.17),(.42,.92),(-.63,.84),(-1,.28)]
            rings('Bismuth',[[base+m@V((r*s*x, r*s*b, h*.77*z+.21*r*s*(x+.41*b))) for x,b in outline]
                            for z,s in levels],'ffcd39',r*.085,'gold')
        else:
            profile = [(0,.73),(.67,1),(1,.045)]
            loops = [[base+m@(polar(j*tau/6,r*s,h*u)+V((.13*r*u,0,.23*r*s*cos(j*tau/6)))) for j in range(6)]
                     for u,s in profile]
            rings('Fluorite', loops, '37ecff' if r>6.41 else ['3caaff','2985ed','43e4fa'][i%3],r*.043,'gem')
            if r>6.41:
                for j in (1,4):
                    a,b = loops[1][j:j+2]
                    c,d = loops[2][j:j+2]
                    sweep('Glint',[a.lerp(c,.16).lerp(b.lerp(d,.4),v) for v in (.11,.38,.77,.94)],
                          [.07,.39,.22,.03],'cefff4',5,'gem',1)


def thicket(L, broad, spur, caps):
    bed(L,['43563b','645748','505d37'],3.8)
    sweep('Vine',[(t*L,2.17*sin(6*t),4.65) for t in [i/7 for i in range(-7,8)]],
          [1.1+1.1*cos(i*.19) for i in range(-7,8)],'488133',8,'leaf',1)
    n = 3 if spur or broad else 7
    for i in range(n):
        x = L*(i/(n-1)*1.38-.69)
        for s in [-1,1]:
            a = s*(.9+.33*cos(2.62*i+s)+(1.17 if x<0 else 0))
            leaf((x,0,3.51),a,8.93+1.47*cos(3*i+s),3.31+sin(i),2.4+1.4*cos(i+s),
                 2.91,['25804d','68ad31','8fbc32','389452'][(i+s*(i%2))%4],s*.22,cut=i==3)
    if caps:
        W.moss((L*.41,-.6,4.14),min(L*.47,11.22),7.41,0,'80ad38')
        for t,d,r,a in ([(.16,0,6.19,.14)] if spur else
                       [(-.17,.81,8.79,-.17),(.45,-1.63,5.21,.31),(-.74,-1.04,3.17,-.17)]):
            mushroom((L*t,d,4.32),r,a,small=r<4)
    else:
        # 一朵大花和两个未开的花苞共用一根根茎。
        x = 0 if broad else -L*.11
        for a in range(6):
            leaf((x,0,5.39),a*pi/3+.14,10.81,3.27,4.26,3.45,'79ac29' if a%2 else 'a4ca36',.22)
        if not spur:
            center = V((x,.86,12.37))
            sweep('Stalk',[(x,0,3),(x-.76,.25,7),center],1.71,'6b9a26',9)
            for j in range(6):
                m = rx(.22)@rz(j*tau/6+.22)@ry(-.17)
                bulb(center+m@V((5.23,0,0)),(4.41,3.13,1.86),'fb5444' if j%2 else 'e23340',m,10,'round','Petal')
            bulb(center+Z*1.68,(3.76,3.68,2.66),'ffc21f',n=11,name='Pollen')
        for t in ([.48] if spur else [-.7,.66]):
            tip = V((t*L,.83,9.24))
            bulb(tip,(3.23,2.99,3.68),'fc6a33',ry(t*.74),8,name='Petal bud')
            turn('Calyx',tip,[(-5,1.83),(-1.14,3.39),(-.48,3.21)],'5ba33d',8,style='leaf')


def subdivide(half):
    # 纵向过长的面只在切弯需要的位置增加环线。颜色和光照在切分后烘焙。
    for obj, _, _ in W.parts:
        mesh = obj.data
        if max(v.co.x for v in mesh.vertices)-min(v.co.x for v in mesh.vertices) < .064: continue
        bm = bmesh.new()
        bm.from_mesh(mesh)
        for plane in range(-half+3,half,5):
            x = plane*.01-obj.location.x
            if not any(abs(e.verts[0].co.x-e.verts[1].co.x)>.058 and
                       (e.verts[0].co.x-x)*(e.verts[1].co.x-x)<0 for e in bm.edges): continue
            bmesh.ops.bisect_plane(bm,geom=list(bm.edges)+list(bm.faces),
                plane_co=(x,0,0),plane_no=(1,0,0),dist=.00005)
        bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.000012)
        assert all(e.is_manifold and e.is_contiguous for e in bm.edges), obj.name
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()


def export(kind):
    R.setup(kind)
    rigid = still_life.pieces(kind, R)
    variants = [('Reach',49,False,False),('Crest',18,True,False),('Spur',18,False,True)]
    if rigid:
        variants = [(name, 0, False, False) for name in rigid]
    for idx, (name, half, broad, spur) in enumerate(variants):
        W.parts.clear()
        finishes = []
        if rigid:
            finishes = rigid[name]() or []
        elif kind in ('gold','crystal'):
            ore(half,broad,spur,kind=='gold')
        elif kind in ('plant','mushroom'):
            thicket(half,broad,spur,kind=='mushroom')
        else:
            globals()[kind](half,broad,spur)
        if not rigid:
            subdivide(half)
        R.paint()
        for finish in finishes:
            finish()
        bpy.ops.object.select_all(action='DESELECT')
        for obj,_,_ in W.parts:
            obj.select_set(True)
        ob = W.parts[0][0]
        bpy.context.view_layer.objects.active=ob
        bpy.ops.object.join()
        ob.data.transform(M.Translation(ob.location))
        ob.name = ob.data.name = name
        if rigid:
            floor = min(v.co.z for v in ob.data.vertices)
            ob.data.transform(M.Translation((0, 0, -floor)))
            ob.location = (0, (len(variants)*.5-idx-.5)*.45, 0)
            print('radius', name, round(100*max(v.co.xy.length for v in ob.data.vertices), 2))
        else:
            ob.location = (0,.31-idx*.31,0)
        # 小比例合件仅需一个表面，避免每个弧段为每种色块产生一次绘制。
        ob.data.materials.clear()
        ob.data.materials.append(W.mats['matte'])
        print(kind,name,'vertices',len(ob.data.vertices),'triangles',len(ob.data.loop_triangles), flush=True)
    bpy.context.view_layer.update()
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            space = area.spaces.active
            space.region_3d.view_distance=4.6 if rigid else 1.66
            space.region_3d.view_location=(0,0,.065)
            space.region_3d.view_rotation=rx(.52).to_quaternion()
            space.overlay.show_overlays=False
            space.shading.type='SOLID'
            space.shading.color_type='VERTEX'
    bpy.ops.wm.save_as_mainfile(filepath=str(SRC/(kind+'.blend')),compress=True)
    bpy.ops.export_scene.gltf(filepath=str(OUT/(kind+'.glb')),export_format='GLB',
                              export_vertex_color='ACTIVE',export_normals=True,
                              export_texcoords=False,export_yup=True,export_animations=False)


if __name__ == '__main__':
    OUT.mkdir(parents=True,exist_ok=True)
    for kind in sys.argv[sys.argv.index('--')+1:] or [f.__name__ for f in R.MAKERS]:
        export(kind)
