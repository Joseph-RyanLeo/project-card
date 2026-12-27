"""独立 Blender 工厂进程。厘米建模，将连续浮雕面与币坯共边封闭成一个实体。"""
from pathlib import Path
from math import cos, sin, tau, sqrt, radians, exp
from collections import defaultdict
import json
import struct
import sys
import bpy
import bmesh
from mathutils import Vector as V
from mathutils.geometry import delaunay_2d_cdt
from mathutils.bvhtree import BVHTree

if not bpy.app.background:
    raise RuntimeError("请在新开的 Blender 后台进程运行")
SRC = Path(__file__).resolve().parent
OUT = SRC.parents[2] / "assets/props/indicators/equipment"
sys.path[:0] = [str(SRC), str(SRC.parents[1] / "woodland")]
import build as W
import reliefs

PALETTE = json.loads((OUT / "finishes.json").read_text())
FINISHES = PALETTE["materials"]
BLUE = PALETTE["bases"][1]
BOARD_ANGLE = 80  # WoodWorld 继承 TableLayer 的正交相机俯角
TOP = 3.2  # 不含浮雕的币坯厚度，厘米
RADIUS = 13.78  # 顶面平区半径，厘米
SIDES = 80  # 圆周分段，同时对齐四个轴端点
MODELS = ("sword", "bow", "ring", "armor", "potion", "orb")


def linear(code):
    return [((c/255+.055)/1.055)**2.4 if c>10 else c/3294.6 for c in bytes.fromhex(code)]


def cyclic(seq):
    return zip(seq, seq[1:]+seq[:1])


def contains(point, edges):
    x, y = point
    return sum(1 for a,b in edges if (a.y>y)!=(b.y>y)
               and x < (b.x-a.x)*(y-a.y)/(b.y-a.y)+a.x) % 2


class Coin:
    def __init__(self):
        self.vertices, self.faces, self.groups = [], [], []
        self.diagonal = False
        self.lookup = {}
        self.flanks = {}  # 线条较宽的浮雕可以单独指定上倒角、斜肩和根部的截面。

    def vertex(self, p):
        key = tuple(round(c,5) for c in p)
        if key not in self.lookup:
            self.lookup[key] = len(self.vertices)
            self.vertices.append(V(key))
        return self.lookup[key]

    def add(self, indices, group):
        self.faces.append(tuple(indices))
        self.groups.append(group)

    def face(self, *points, group="crown"):
        ids = [self.vertex(p) for p in points]
        # 逐片检查投影方向。镜像后翻转三角面，避免生成向下的背面。
        for j in range(1,len(ids)-1):
            a,b,c = ids[0],ids[j],ids[j+1]
            if len({a,b,c}) < 3:
                continue
            u,v,w = (self.vertices[k] for k in (a,b,c))
            area = (v-u).cross(w-u).z
            assert abs(area)>1e-6, (points, area)
            self.add((a,b,c) if area>0 else (a,c,b), group)

    def fan(self, centre, outline, group="crown"):
        for a,b in cyclic(outline):
            self.face(centre,a,b,group=group)

    def rows(self, rows, group="crown"):
        for lower,upper in zip(rows,rows[1:]):
            assert len(lower)==len(upper)
            for a,b,c,d in zip(lower,lower[1:],upper[1:],upper):
                self.face(a,b,c,d,group=group)

    def boundaries(self):
        edges=set()
        for f in self.faces:
            for a,b in cyclic(f):
                assert (a,b) not in edges, ("投影重叠", self.vertices[a], self.vertices[b])
                if (b,a) in edges:
                    edges.remove((b,a))
                else:
                    edges.add((a,b))
        todo = dict(sorted(edges))
        assert len(todo)==len(edges), "上表面存在分叉"
        while todo:
            loop = [next(iter(todo))]
            while True:
                i = todo.pop(loop[-1])
                if i==loop[0]:
                    break
                loop.append(i)
            yield loop

    def join(self, inner, outer, group):
        for (a,b),(d,c) in zip(cyclic(inner),cyclic(outer)):
            self.add((a,d,c),group)
            self.add((a,c,b),group)

    def foot(self, loop):
        # 由有向轮廓向外偏移，孔洞方向自动相反。由顶向根逐层外扩，坡面不倒扣。
        points = [self.vertices[i] for i in loop]
        directions = []
        for i,p in enumerate(points):
            a = (p-points[i-1]).xy.normalized()
            b = (points[(i+1)%len(points)]-p).xy.normalized()
            v = V((a.y+b.y,-a.x-b.x))
            directions.append(v.normalized()*min(1.7,2/v.length))
        sections = [self.flanks.get(i, ((.12, p.z-.16), (.235, .14), (.385, 0)))
                    for i,p in zip(loop,points)]
        for level,style in enumerate(("edge","wall","root")):
            outer = []
            for p,d,section in zip(points,directions,sections):
                width,height = section[level]
                outer.append(self.vertex((*tuple(p.xy+d*width),height)))
            self.join(loop,outer,style)
            loop = outer
        return loop

    def ring(self, radius, z):
        return [self.vertex((radius*cos(tau*j/SIDES), radius*sin(tau*j/SIDES), z))
                for j in range(SIDES)]

    def seal(self):
        if self.diagonal:
            for p in self.vertices:
                p.xy = ((p.x-p.y)/sqrt(2),(p.x+p.y)/sqrt(2))
            self.lookup.clear()
        contours = [self.foot(loop) for loop in list(self.boundaries())]
        rim = self.ring(RADIUS,0)
        edges = [(self.vertices[a].xy,self.vertices[b].xy) for loop in contours for a,b in cyclic(loop)]
        assert max(p.length for p,_ in edges)<RADIUS-.05
        ids, constraints = [], []
        for loop in [rim]+contours:
            constraints.extend(cyclic(list(range(len(ids),len(ids)+len(loop)))))
            ids.extend(loop)
        # 币面额外采样点仅用于顶点接触阴影，不能落在图案内，也不改变几何轮廓。
        for j in range(-10,11):
            for i in range(-10,11):
                p = V((1.24*i+.49*(j%2),1.19*j+.27))
                if p.length>RADIUS-.55 or contains(p,edges):
                    continue
                gap=min((p-a-(b-a)*max(0,min(1,(p-a).dot(b-a)/(b-a).length_squared))).length
                        for a,b in edges)
                if .31<gap<3.6:
                    ids.append(self.vertex((*p,0)))
        xy = [self.vertices[i].xy for i in ids]
        verts,_,triangles,orig,_,_ = delaunay_2d_cdt(xy,constraints,[],0,1e-6)
        assert all(len(test)==1 for test in orig), "币面约束相交"
        for a,b,c in triangles:
            if not contains((verts[a]+verts[b]+verts[c])/3, edges):
                self.add(tuple(ids[orig[k][0]] for k in (a,b,c)),"field")
        for radius,z in [(14.15,-.095),(14.43,-.36),(14.53,-.7),(15.,-TOP+.41),
                         (14.96,-TOP+.18),(14.74,-TOP)]:
            outer=self.ring(radius,z)
            self.join(rim,outer,"rim")
            rim=outer
        centre=self.vertex((0,0,-TOP))
        for a,b in cyclic(rim):
            self.add((centre,b,a),"back")
        assert not list(self.boundaries())

    def create(self, name):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([(p.x*.01,p.y*.01,(p.z+TOP)*.01) for p in self.vertices],[],self.faces)
        mesh.update()
        bm=bmesh.new()
        bm.from_mesh(mesh)
        assert all(e.is_manifold and e.is_contiguous for e in bm.edges)
        assert all(v.is_manifold for v in bm.verts)
        assert len(bm.verts)-len(bm.edges)+len(bm.faces)==2
        assert all(f.normal.z>0 for f in bm.faces if self.groups[f.index] not in {"back","rim"})
        bm.free()
        mesh.materials.append(W.mats["base"])
        mesh.materials.append(W.mats["body"])
        for face,g in zip(mesh.polygons,self.groups):
            face.material_index = int(g not in {"field","rim","back"})
        paint(mesh,self.groups,name,self.diagonal)
        obj=bpy.data.objects.new(name+"-mesh",mesh)
        W.col.objects.link(obj)
        obj.parent=W.parent
        return obj


def paint(mesh,groups,name,diagonal):
    # 法线只在同一结构的相邻面之间平均。大折面与台阶有独立的倒角。
    pts=[v.co*100 for v in mesh.vertices]
    normals=defaultdict(lambda:V((0,0,0)))
    for f,group in zip(mesh.polygons, groups):
        for i in f.vertices:
            normals[group,i]+=f.normal*f.area**.35
    tree=BVHTree.FromPolygons(pts,[tuple(f.vertices) for f in mesh.polygons],all_triangles=True)
    rays=[V((cos(j*2.4)*sqrt(1-z*z),sin(j*2.4)*sqrt(1-z*z),z))
          for j in range(32) for z in [(j+.5)/32]]
    occlusion=[]
    for p in pts:
        occ=0
        for ray in rays:
            hit=tree.ray_cast(p+V((0,0,.015)),ray,4.6)[3]
            if hit is not None: occ+=1-hit/4.6
        occlusion.append(max(.41,1-.035*occ))
    colors=mesh.color_attributes.new(name="Pigment",type="FLOAT_COLOR",domain="CORNER")
    mesh.color_attributes.active_color=colors
    custom=[]
    smoothing = {"rim":.90, "edge":.58, "wall":.34, "round":.82, "root":.42,
                 "belly":.85, "pauldron":.71, "guard":.96, "table":.93}
    for f,g in zip(mesh.polygons,groups):
        f.use_smooth=True
        # 只改变钻石通道。整块切面共用一个基准，沿用几何本身的边，旋转后仍和浮雕对齐。
        patch = None
        if f.material_index and g not in {"wall","root","edge"}:
            x,y = f.center.xy*100
            if diagonal:
                x,y = (x+y)/sqrt(2), (y-x)/sqrt(2)
            patch = next((w for u,v,r,w in reliefs.FACETS[name]
                          if (x-u)**2+(y-v)**2 <= r*r), None)
        for loop in f.loop_indices:
            i=mesh.loops[loop].vertex_index
            weight=smoothing.get(g,.36)
            n=f.normal.lerp(normals[g,i].normalized(),weight).normalized()
            custom.append(n[:])
            tone=occlusion[i]*(.85+.15*max(0,n.z))
            if g=="edge": tone=min(1.,tone+.15)
            if g=="rim": tone=.61+.39*max(0,n.z)
            facet=facet_value(name,pts[i],n,patch) if f.material_index else 1.
            colors.data[loop].color=(tone,tone,tone,facet)
    mesh.normals_split_custom_set(custom)
    mesh.update()
    mesh.calc_loop_triangles()


def facet_value(name,p,normal,patch):
    # 冷色与淡粉沿手选的大切面过渡，不对三角面逐个随机染色。
    accents = {
        "sword": [(8.5,.7,4.3),(-9.5,-7.1,1.9)],
        "bow": [(5.4,-5.7,3.2),(-6.8,8.6,2.4)],
        "ring": [(5.5,-7.3,2.5),(-3.1,7.86,2.4)],
        "armor": [(7.8,3.35,2.25),(-4.6,9.8,2.25)],
        "potion": [(7.1,-5.9,2.25),(-3.5,8.1,1.8)],
        "orb": [(3.4,-3.4,2.1),(-7.5,1.8,2.8)],
    }
    cold = .32-.18*normal.x+.14*normal.y+.11*sin(.42*p.x+.18*p.y)
    glint = max(exp(-((p.x-x)**2+(p.y-y)**2)/r**2) for x,y,r in accents[name])
    if patch is not None:
        cold = patch + .10*(cold-.34)
        glint = max(0.,glint-.54)
    return max(.05, min(1., cold+.78*glint))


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


def build(name):
    W.setup(1, name)
    W.mats.update(base=W.mat("FactionBase", .46, .29), body=W.mat("EquipmentBody", .31, .5, .65))
    coin = Coin()
    getattr(reliefs,name)(coin)
    coin.seal()
    obj=coin.create(name)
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
            space.region_3d.view_location = (0, 0, .028)
            space.region_3d.view_rotation = W.rx(radians(90-BOARD_ANGLE)).to_quaternion()
            space.overlay.show_overlays = False
            space.shading.type = "SOLID"
            space.shading.color_type = "MATERIAL"
    bpy.ops.wm.save_as_mainfile(filepath=str(SRC / (name+".blend")), compress=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = obj
    path = OUT/(name+".glb")
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", export_yup=True,
                             use_selection=True, export_normals=True, export_texcoords=False,
                             export_vertex_color="ACTIVE", export_animations=False)
    variants(path)
    print("EXPORTED", name, len(obj.data.loop_triangles), flush=True)


if __name__ == "__main__":
    for name in sys.argv[sys.argv.index("--")+1:] or MODELS:
        build(name)
