"""单独的 Blender 工厂进程。厘米建模，导出六件带五种品级材质变体的 GLB。"""
from pathlib import Path
from math import cos, sin, pi, tau, sqrt, radians
from contextlib import contextmanager
import json
import struct
import sys
import bpy
from mathutils.bvhtree import BVHTree

if not bpy.app.background:
    raise RuntimeError("请在新开的 Blender 后台进程运行")
SRC = Path(__file__).resolve().parent
OUT = SRC.parents[2] / "assets/props/indicators/equipment"
sys.path.insert(0, str(SRC.parents[1] / "woodland"))
import build as W
from build import V, I, rx, ry, rz, polar, turn, box, sweep, rings, prism, disk

F = rx(pi / 2)  # 将局部 +Z 转向正面 -Y
PALETTE = json.loads((OUT / "finishes.json").read_text())
FINISHES = PALETTE["materials"]
BLUE = PALETTE["bases"][1]
BOARD_ANGLE = 80  # WoodWorld 继承 TableLayer 的正交相机俯角
TOP = 4.0  # 圆片顶面高度，厘米


@contextmanager
def pose(at, rotation):
    """在局部坐标系建模，再以同一枢轴转动整组，分件可独立编辑。"""
    start = len(W.parts)
    yield
    for obj, _, _ in W.parts[start:]:
        obj.location = V(at) * .01 + rotation @ obj.location
        obj.data.transform(rotation.to_4x4())
        obj.data.update()


def pedestal():
    # 两道圆角加纯色侧壁。额外同心环只用于顶点接触阴影。
    turn("Disc", (0, 0, 0),
         [(0, 14.52), (.18, 14.86), (.44, 15), (TOP-.40, 15),
          (TOP-.12, 14.89), (TOP, 14.62), (TOP, 12), (TOP, 9), (TOP, 5), (TOP, 2)],
         1., 40, I, 0, "base")


def sword():
    # 斜插的宽脊短剑和前景横放的手斧，两件直接与圆片相接。
    with pose((-10.64, -1.52, 3.27), rx(radians(-26)) @ ry(radians(39)) @ rz(radians(-21))):
        cross = [(-1, 0), (-.74, -.68), (0, -1), (.74, -.68), (1, 0),
                 (.68, .60), (0, 1), (-.68, .60)]
        rings("Blade", [[(x*w, y*d, z) for x, y in cross] for z, w, d in
              [(0, .26, .14), (5.23, 3.06, 1.09), (16.23, 3.24, 1.51)]], 1.19, .078, "cut")
        with pose((0, 0, 16.21), I):
            half = [(0, -1.13), (3.01, -1.13), (4.46, -1.45), (5.74, -2.21),
                    (6.45, -3.08), (7.36, -1.86), (7.59, -.53), (7.46, .62),
                    (5.57, .49), (3.69, .76), (1.75, 1.25), (0, 1.25)]
            half = [(x*.766, z*.97) for x,z in half]
            prism("Crossguard", (0, 0, 0), half + [(-x, z) for x, z in half[-2:0:-1]],
                  3.04, 1., .29, F)
            for sign in (1, -1):
                spin = rx(sign*pi/2)
                disk((0, -sign*1.55, 0), 3.17, 1.22, 1., 4, .23, spin, "Shield")
                turn("Diamond stud", (0, -sign*2.09, 0),
                     [(-.14, 2.1), (.24, 2.12), (1.08, .12)], 1., 4, spin, 0, "cut")
        disk((0, 0, 20.34), 1.50, 7.3, .52, 12, .17, I, "Handle")
        for j in range(4):
            disk((0, 0, 18.1 + 1.54*j), 1.73, 1.39, .83, 12, .16, I, "Grip")
        turn("Pommel", (0, 0, 0), [(23.24, 1.75), (23.69, 2.25), (24.82, 2.25),
             (26.06, 1.26)], 1., 9, I, .13, "cut")
    with pose((-3.19, -5.76, 5.42), rz(.164)):
        turn("Haft", (0, 0, 0), [(-4.42, 1.28), (-4.18, 1.65), (3.65, 1.64),
             (4.12, 1.29), (9.63, 1.21), (14.95, 1.80), (15.88, 2.08),
             (16.94, 1.56)], .57, 12, ry(pi/2))
        for start, radius in [(4.0, 1.82), (10.25, 1.63), (12.06, 1.8), (13.87, 2.02), (15.71, 2.27)]:
            disk((start, 0, 0), radius, 1.41, 1., 12, .21, ry(pi/2), "Binding")
        box("Eye", (.14, 0, 0), (5.16, 3.67, 3.64), 1., .42)
        # 扇形斧刃从柄根向外张开，两侧刃口收薄。
        rows = []
        for y, radius, arc, thickness in [(-.6, 2.13, .0, 1.53), (-2.33, 2.32, .12, 1.45),
                (-3.61, 3.25, .41, 1.25), (-4.73, 5.04, .94, 1.08), (-5.82, 6.40, 1.55, .09)]:
            rows.append([(radius*u+.21, y+arc*(u*u-1), s*thickness)
                         for s in (-1, 1) for u in [s*i/3 for i in range(-3, 4)]])
        rings("Axe edge", rows, 1.18, .046, "cut")


def bow():
    # 箭袋底部压在圆片上，箭尾向左，开口带内壁。
    direction = V((-.952, -.254, .146)).normalized()
    with pose((9.15, -1.8, 7.19), direction.to_track_quat("Z","Y").to_matrix()):
        turn("Quiver", (0,0,0), [(-.3, 3.18), (.21, 3.49), (13.7, 4.60), (16.08, 4.68),
             (16.08, 3.92), (9.8, 3.62), (8.4, 3.21)], .72, 16)
        for z, r, h, bore in [(.75, 3.79, 1.43, 3.), (5.41, 4.29, 1.35, 3.5), (15.34, 5.18, 2.36, 3.89)]:
            turn("Lip", (0,0,z), [(-h/2,r-.2),(-h/2+.2,r),(h/2-.2,r),
                 (h/2,r-.2),(h/2,bore),(-h/2,bore)], 1., 16, I, 0, "matte", True)
        for k, (x,y) in enumerate([(-2.05, .39), (1.06, 1.65), (1.28, -1.78)]):
            with pose((x*.54, y*.54, 8.44), ry(x*.047) @ rx(-y*.047)):
                h = (14.63, 13.66, 14.1)[k]
                turn("Shaft", (0,0,0), [(0,.49), (h-.76,.6), (h,.28)], 1., 8)
                for s in (-1,1):
                    prism("Feather", (0,0,h), [(0,-4.99), (1.72*s,-3.38),
                          (1.88*s,-.16), (0,-1.29)], .64, 1., .13, rz(-.65+(k-1)*.19) @ F)
    # 一体反曲长弓，握把跨在袋身上方，弓弦与弓臂之间留出可辨的负形。
    pts = [(-6.29, 8.13, 16.41), (-7.08, 5.63, 15.62), (-5.65, 1.07, 14.38),
           (-2.25,-1.64,13.61), (1.51,-3.76,12.8), (5.63,-6.11,11.42),
           (9.28,-7.05,11.15), (10.24,-7.43,11.49), (11.11,-8.13,11.86)]
    sweep("Recurve", pts, [.81,1.23,1.42,1.22,1.22,1.42,1.35,1.18,.77], 1.24, 10, "soft", 2)
    # 弦两端埋进弓梢，中段需有独立顶点采样光照，避免整条弦继承端点的遮蔽。
    sweep("String", [pts[0],pts[-1]], .74, 1.19, 8, "soft", 6)
    for i, sign in [(0,1),(-1,-1)]:
        end = V(pts[i])
        v = (end-V(pts[i+sign])).normalized()
        sweep("Horn", [end-v*1.22, end, end+v*.94, end+v*1.69+V((.4,.4,.46))*sign],
              [1.42,1.26,.78,.12], 1., 9, "matte", 2)
    centre = V((-.26,-2.75,13.2))
    axis = (V(pts[4])-V(pts[3])).normalized()
    for i in range(4):
        disk(centre+axis*((i-1.5)*1.44), 1.72, 1.34, 1., 12, .14,
             axis.to_track_quat("Z","Y").to_matrix(), "Wrap")


def ring():
    # 戒圈固定在座面。外周和内孔各一圈宽倒角，顶部三爪托起大宝石。
    turn("Shank", (0,0,0), [(-1.87, 9.13),(-.98,10.28),(.98,10.28),
         (1.87,9.23),(1.87,7.63),(.93,6.69),(-.93,6.69),(-1.87,7.63)],
         1., 32, F, 0, "matte", True)
    with pose((0,-.13,8.92), rx(radians(3))):
        turn("Setting", (0,0,0), [(-1.23,4.06),(.15,6.9),(1.23,6.96),
             (1.5,6.68)], .96, 12, I, 0, "cut", False, pi/12)
        loops = []
        for i,(z,r) in enumerate([(1.12,5.23),(2.43,6.17),(4.71,4.26),(5.72,2.15)]):
            loops.extend(polar((k+i*.5)*pi/5, r, z) for k in range(10))
        fs = [list(range(10)),list(range(30,40))]
        for i in range(30):
            j = i-i%10+(i+1)%10
            fs.extend([(i,j,i+10),(j,j+10,i+10)])
        W.geo("Crown jewel", loops, fs, 1., 0, "cut")
        for a in (-pi/2, .12, pi-.12):
            with pose(polar(a, 6.12, 0), rz(a) @ ry(.12)):
                box("Claw", (0,0,1.74), (1.85,2.48,4.65), 1., .23, I, "cut", .83)


def armor():
    # 一张内外相连的甲壳。左右各跳过一片四边面，沿边缝回内层，形成贯通的袖洞。
    profile = [(3.78,9.08,5.34,0), (5.11,9.15,5.4,0), (6.19,8.44,4.95,.15),
               (6.38,8.02,4.66,.23), (9.8,8.27,5.43,.64), (13.62,11.02,6.88,2.14),
               (14.92,11.54,7.24,2.70), (17.38,10.97,6.48,1.66),
               (19.69,9.86,5.33,1.43), (21.27,8.89,4.64,1.24),
               (21.96,7.61,4.31,1.2), (22.18,6.56,3.96,1.35)]
    def point(layer, j, outer):
        z, w, d, dip = profile[layer]
        a = j*tau/24
        front = max(0,cos(a))
        edge = abs(j%12-6)
        if 5 <= layer <= 9 and edge <= 2:
            # 以外斜平面环绕袖洞。下缘向外，前缘向内，开口朝向俯视镜头。
            u = (6-j) if j<12 else (j-18)
            t = (layer-7)/2
            ey = -u*.5*sqrt(1-.50*t*t)
            ez = t*sqrt(1-.50*(u*.5)**2)
            sign = 1 if j<12 else -1
            return (sign*(10.01+.88*ey-1.39*ez)*outer,
                    -.08+(3.30*ey+.13*ez)*outer, 17.49+3.67*ez*outer)
        x = w*sin(a)
        y = -d*cos(a)-1.0*front**12
        if j in (1,23): y += .49
        if 5 <= layer <= 9 and edge==3: x *= 1.025
        return (x*outer, y*outer-1.32+.13*(z-4), z-dip*front**6)

    verts, faces, index, border = [], [], {}, {}
    def vertex(j,k,side):
        key = (j,k%24,side)
        if key not in index:
            index[key] = len(verts)
            verts.append(point(j,k%24,1. if side==0 else .80))
        return index[key]
    for j in range(len(profile)-1):
        for k in range(24):
            if 5 <= j < 9 and k%12 in range(4,8):
                continue
            quad = [(j,k),(j,(k+1)%24),(j+1,(k+1)%24),(j+1,k)]
            for side in (0,1):
                faces.append([vertex(*v,side) for v in quad])
            for a,b in zip(quad,quad[1:]+quad[:1]):
                if (b,a) in border: del border[(b,a)]
                else: border[(a,b)] = True
    # 袖口的压边和甲壳共用一圈顶点。内壁逐渐收窄，洞中只露出背板暗面。
    inside_end = len(faces)
    rim = {}
    def sleeve(a, level):
        if level in (0,4):
            return vertex(*a,level//4)
        if (a,level) not in rim:
            sign = 1 if a[1]<12 else -1
            c = V((sign*10.01,-.08,17.49))
            factor, lift = [(1,0),(.965,.105),(.79,.105),(.755,-.015)][level]
            rim[a,level] = len(verts)
            verts.append(c+(V(point(*a,1.))-c)*factor+V((sign,-.28,.4))*lift)
        return rim[a,level]
    for a,b in border:
        if a[0] in (0,len(profile)-1):
            faces.append([vertex(*a,0),vertex(*a,1),vertex(*b,1),vertex(*b,0)])
        else:
            for j in range(4):
                faces.append([sleeve(a,j),sleeve(a,j+1),sleeve(b,j+1),sleeve(b,j)])
    plate = W.geo("Breastplate", verts, faces, 1., 0, "plate")
    plate["inner_limit"] = inside_end
    plate["lip_walls"] = [i for i,face in enumerate(faces[inside_end:],inside_end)
                           if sum(k>=len(index) for k in face)==2 and any(k<len(index) and k%2 for k in face)]
    collar = []
    for h, scale in [(-.18,1.05),(.32,1.12),(1.12,1.02),(1.34,.96),
                     (1.34,.86),(.98,.82),(-.19,.82)]:
        collar.append([(x*scale,(y-1)*scale+1,z+h)
                       for x,y,z in [point(-1,k,1.) for k in range(24)]])
    rings("V collar",collar,1.,0,"matte", True)


def globe(name, centre, radius, squash, angles, value=1., n=20):
    # 各纬线交错半格，在圆润的主体上保留大块三角切面。
    verts = []
    for j,a in enumerate(angles):
        lat = radians(a)
        for k in range(n):
            verts.append(V(centre)+polar(tau*(k+.5*(j%2))/n, radius*cos(lat),
                                         squash*radius*sin(lat)))
    fs = [list(range(n)), list(range(len(verts)-n,len(verts)))]
    for h in range(len(angles)-1):
        for k in range(n):
            i = h*n+k
            j = h*n+(k+1)%n
            if h%2: fs.extend([(i,j,j+n),(i,j+n,i+n)])
            else: fs.extend([(i,j,i+n),(j,j+n,i+n)])
    W.geo(name, verts, fs, value, 0, "soft")


def potion():
    # 瓶肩收进短颈，凸出的瓶唇把塞子与圆肚分开。
    globe("Bottle", (0,0,0), 10.76, .93, [-72,-58,-42,-24,-5,14,31,49,64])
    turn("Neck", (0,0,0), [(7.54,5.74),(8.89,4.65),(10.18,4.38),
         (12.42,4.36),(12.79,4.14)], .68, 20)
    turn("Mouth", (0,0,.96), [(10.81,5.21),(11.11,5.63),(12.37,5.66),
         (12.75,5.25),(12.75,4.17),(10.81,4.)], 1.24, 20, I, 0, "matte", True)
    turn("Stopper", (0,0,.96), [(11.51,3.63),(12.94,4.02),(15.64,4.72),
         (16.52,3.89)], .78, 12, I, .13)


def orb():
    centre = V((0,-1.84,14.99))
    r = 11.59
    globe("Sphere", centre, r, 1., [-76,-60,-42,-21,0,21,42,60,76], .59)
    # 四尖星用八片斜面汇聚成脊。八个内外角的底面都嵌进球冠。
    star = rx(radians(11))
    outline = [(0,9.36),(-2.48,2.48),(-9.25,0),(-2.48,-2.48),
               (0,-9.36),(2.48,-2.48),(9.25,0),(2.48,2.48)]
    verts = [centre+star@V((x*k,y*k,sqrt(r*r-(x*x+y*y)*k*k)+h))
             for k,h in [(1,-1.60),(1,1.02),(.96,1.30)]
             for x,y in outline]
    # 每臂的棱脊拉出球面以便从低视角也能看出高度。
    verts.extend([centre+star@V((0,0,r+4.64)), centre+star@V((0,0,r-4.86))])
    fs = []
    for i in range(8):
        j = (i+1)%8
        fs.extend([(i,j,j+8,i+8),(i+8,j+8,j+16,i+16),(i+16,j+16,24),(i,j,25)])
    W.geo("Cross star",verts,fs,1.57,0,"cut")


def linear(code):
    return [((c/255+.055)/1.055)**2.4 if c>10 else c/3294.6 for c in bytes.fromhex(code)]


def paint():
    # RGB 储存中性的暗部、棱线与接触阴影。透明通道在不透明表面存储钻石切面索引。
    vertices, faces = [], []
    for obj, _, _ in W.parts:
        start = len(vertices)
        vertices.extend((v.co+obj.location)*100 for v in obj.data.vertices)
        faces.extend(tuple(v+start for v in f.vertices) for f in obj.data.polygons)
    tree = BVHTree.FromPolygons(vertices, faces)
    rays = [polar(j*2.39996, sqrt(1-z*z), z) for j in range(40) for z in [(j+.5)/20-1]]
    for obj, value, style in W.parts:
        mesh = obj.data
        mesh.materials[0] = W.mats["base" if style=="base" else "body"]
        co = mesh.color_attributes.new(name="Pigment", type="FLOAT_COLOR", domain="CORNER")
        mesh.color_attributes.active_color = co
        points = [(v.co+obj.location)*100 for v in mesh.vertices]
        normals = [V() for p in points]
        for face in mesh.polygons:
            face.use_smooth = True
            for i in face.vertices:
                normals[i] += face.normal * face.area**.42
        normals = [n.normalized() for n in normals]
        shade = []
        for p, normal in zip(points, normals):
            occ = 0
            for ray in rays:
                d = normal.dot(ray)
                if d <= .025:
                    continue
                hit = tree.ray_cast(p+normal*.061, ray, 4.7)[3]
                if hit is not None:
                    occ += d*(1-hit/4.7)
            shade.append(value * max(.19, 1-.105*occ))
        custom = []
        for face in mesh.polygons:
            bevel = face.material_index == 1
            face.material_index = 0
            weight = {"cut": .05, "plate": .38, "soft": .99, "base": .12}.get(style, .56)
            if bevel: weight = .58
            for loop in face.loop_indices:
                i = mesh.loops[loop].vertex_index
                normal = face.normal.lerp(normals[i], weight).normalized()
                custom.append(normal[:])
                key = normal.dot(V((-.66, .30, .70)))
                v = shade[i] * (.76+.31*key) + (.18 if bevel else 0)
                if style == "plate":
                    if face.index < obj["inner_limit"] and face.index%2:
                        v *= .24
                    elif face.index in obj["lip_walls"]:
                        v *= .34
                if style=="base":
                    v = shade[i] * (.64+.36*max(0, normal.z))
                co.data[loop].color = (v, v, v, 1.)
        mesh.normals_split_custom_set(custom)
        mesh.update()
        mesh.calc_loop_triangles()
        assert all(t.area > 1e-14 for t in mesh.loop_triangles), obj.name


def facets(obj):
    """按 glTF 实际三角形分配折光值。分件源稿保留可编辑的四边面。"""
    mesh = obj.data
    source = mesh.color_attributes.active_color
    triangles = mesh.loop_triangles
    result = bpy.data.meshes.new(obj.name+" facets")
    result.from_pydata([v.co for v in mesh.vertices], [], [tuple(t.vertices) for t in triangles])
    result.materials.append(mesh.materials[0])
    result.update()
    colour = result.color_attributes.new(name="Pigment", type="FLOAT_COLOR", domain="CORNER")
    result.color_attributes.active_color = colour
    # 在每件大形体向光的一片留微粉色反射，其余大面只使用冰蓝和白。
    accents = {"Blade","Axe edge","Recurve","Quiver","Shank","Crown jewel","Breastplate",
               "Bottle","Stopper","Sphere","Cross star"}
    light = V((-.48,-.53,.70)).normalized()
    glint = -1
    if obj.name in accents:
        candidates = triangles
        if obj.name=="Breastplate":
            # 领口会挡住最向光的一面，反光应落在可见的胸前板上。
            candidates = [t for t in triangles if t.polygon_index < obj["inner_limit"]
                          and t.polygon_index%2 == 0 and mesh.polygons[t.polygon_index].center.y < -.035
                          and .132 < (mesh.polygons[t.polygon_index].center+obj.location).z < .19]
        glint = max(candidates, key=lambda t: t.normal.dot(light)+min(.14,t.area*95)).index
    normals = []
    for t, face in zip(triangles,result.polygons):
        face.use_smooth = True
        # 打散相邻三角形的亮度，沿切面渐变，避免环状零件出现重复方格。
        tone = .35+.37*((sin(t.index*78.233+12.9898)*43758.5453)%1)
        for k, (old,new) in enumerate(zip(t.loops,face.loop_indices)):
            normals.append(mesh.corner_normals[old].vector[:])
            value = tone+(-.13,.04,.15)[(t.index+k)%3]
            if t.index==glint:
                value = (.91,1.,.968)[k]
            colour.data[new].color = (*source.data[old].color[:3],value)
    result.normals_split_custom_set(normals)
    obj.data = result


def variants(path):
    """为同一个 primitive 注册五种 glTF 标准材质变体，不复制几何和二进制缓冲区。"""
    raw = path.read_bytes()
    length = struct.unpack_from("<I", raw, 12)[0]
    doc = json.loads(raw[20:20+length])
    materials = doc["materials"]
    idx = next(i for i,m in enumerate(materials) if m["name"]=="EquipmentBody")
    base = next(m for m in materials if m["name"]=="FactionBase")
    base["pbrMetallicRoughness"]["baseColorFactor"] = [*linear(BLUE), 1.]
    ext = "KHR_materials_variants"
    doc.setdefault("extensionsUsed", []).append(ext)
    doc.setdefault("extensions", {})[ext] = {"variants":[{"name":m["name"]} for m in FINISHES]}
    mappings = []
    for i, m in enumerate(FINISHES):
        mat = {"name":m["name"], "pbrMetallicRoughness":{
            "baseColorFactor":[*linear(m["color"]), 1.],
            "roughnessFactor":m["roughness"], "metallicFactor":m["metallic"]}}
        if m["name"]=="Gold":
            mat["name"] = "EquipmentBody"
            materials[idx] = mat
            ref = idx
        else:
            ref = len(materials)
            materials.append(mat)
        mappings.append({"material":ref, "variants":[i]})
    prims = doc["meshes"][0]["primitives"]
    assert len(prims)==2 and all("COLOR_0" in p["attributes"] for p in prims)
    next(p for p in prims if p["material"]==idx).setdefault("extensions",{})[ext] = {"mappings":mappings}
    header = json.dumps(doc, separators=(",", ":")).encode()
    header += b' '*(-len(header)%4)
    payload = raw[20+length:]
    path.write_bytes(struct.pack("<4sIII4s", b'glTF', 2, 20+len(header)+len(payload), len(header), b'JSON')
                     + header + payload)


def display_pose(name):
    # 让主体朝向桌面相机，底盘始终水平。以旋转后的最低点贴紧圆片。
    angles = {"ring": (-36, 0), "armor": (-38, 0), "potion": (-47, -26)}
    pitch, yaw = angles.get(name, (0, 0))
    start = len(W.parts)
    with pose((0,0,0), rz(radians(yaw)) @ rx(radians(pitch))):
        MODELS[name]()
    if name not in angles:
        return
    objects = [obj for obj,_,_ in W.parts[start:]]
    pts = [(v.co+o.location)*100 for o in objects for v in o.data.vertices]
    z = TOP-.38-min(p.z for p in pts)
    s, c = sin(radians(BOARD_ANGLE)), cos(radians(BOARD_ANGLE))
    ys = [s*p.y+c*(p.z+z-TOP*.5) for p in pts]
    shift = V((-(min(p.x for p in pts)+max(p.x for p in pts))/2,
               -(min(ys)+max(ys))*.5/s,z))
    # 瓶身斜放时，近端也需收在底座外径内。
    shift.y = max(shift.y, -14.81 - min(p.y for p in pts))
    for o in objects:
        o.location += shift*.01


def build(name):
    W.setup(1, name)
    W.mats.update(base=W.mat("FactionBase", .46, .29), body=W.mat("EquipmentBody", .31, .5, .65))
    pedestal()
    display_pose(name)
    paint()
    # 打开可编辑源稿时直接显示默认金质主体和蓝色圆片。
    for key, code in [("base",BLUE), ("body",FINISHES[3]["color"])]:
        mat = W.mats[key]
        mat.diffuse_color = (*linear(code),1.)
        tree = mat.node_tree
        bsdf = next(n for n in tree.nodes if n.type=="BSDF_PRINCIPLED")
        vertex = next(n for n in tree.nodes if n.type=="VERTEX_COLOR")
        mix = tree.nodes.new("ShaderNodeMixRGB")
        mix.blend_type = "MULTIPLY"
        mix.inputs[0].default_value = 1
        mix.inputs[2].default_value = mat.diffuse_color
        tree.links.new(vertex.outputs[0],mix.inputs[1])
        tree.links.new(mix.outputs[0],bsdf.inputs["Base Color"])
    for area in bpy.context.screen.areas:
        if area.type == "VIEW_3D":
            space = area.spaces.active
            space.region_3d.view_distance = .56
            space.region_3d.view_location = (0, 0, .075)
            space.region_3d.view_rotation = rx(radians(90-BOARD_ANGLE)).to_quaternion()
            space.overlay.show_overlays = False
            space.shading.type = "SOLID"
            space.shading.color_type = "MATERIAL"
    bpy.ops.wm.save_as_mainfile(filepath=str(SRC / (name+".blend")), compress=True)
    for part,_,style in W.parts:
        if style!="base":
            facets(part)
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = W.parts[0][0]
    bpy.ops.object.join()
    obj = bpy.context.active_object
    obj.name = name+"-mesh"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    path = OUT/(name+".glb")
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", export_yup=True,
                             use_selection=True, export_normals=True, export_texcoords=False,
                             export_vertex_color="ACTIVE", export_animations=False)
    variants(path)
    print("EXPORTED", name, len(W.parts), len(obj.data.loop_triangles), flush=True)


MODELS = {f.__name__:f for f in (sword, bow, ring, armor, potion, orb)}
if __name__ == "__main__":
    for name in sys.argv[sys.argv.index("--")+1:] or MODELS:
        build(name)
