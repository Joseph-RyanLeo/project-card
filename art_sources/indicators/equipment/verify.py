"""在独立 Blender 进程中读回 GLB。按位置焊接材质分缝，检查实体和法向截面。"""
from pathlib import Path
import json
import math
import struct
import sys
import bpy
import bmesh
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree

sys.path.insert(0,str(Path(__file__).resolve().parent))
from model import OUT, MODELS, BLUE, FINISHES, SIDES, TOP, linear


def ring_sections(tree):
    """以戒孔中心为圆心，直接对回读网格测量。所有结果以毫米计。"""
    down = V((0,0,-1))
    ratios = []
    for index in range(5,44):
        # 包括 3、6、9 点及两者之间的完整戒圈，跳过戒座衔接处。
        angle = math.tau*index/48
        direction = V((math.sin(angle), math.cos(angle), 0))
        origin = V((0,-.0257,.10))
        z = []
        for i in range(7001):
            p = origin + direction*((35+i*.01)*.001)
            z.append(tree.ray_cast(p,down)[0].z*1000 - TOP*10)
        peak = max(z)
        assert abs(peak-20.4)<.01

        def span(level):
            left = next(i for i,h in enumerate(z) if h>=level)
            right = len(z)-1-next(i for i,h in enumerate(reversed(z)) if h>=level)
            # 报告内外缘各自的半径，并检验这段连续实心。
            assert min(z[left:right+1])>=level
            return 35+left*.01,35+right*.01

        base = span(.001)
        flat = span(peak-.001)
        width = flat[1]-flat[0]
        ratio = (base[1]-base[0])/width
        assert abs(width-28.2)<.03 and 1.69<ratio<1.72
        assert abs(sum(flat)-sum(base))<.03
        # 两侧平直对称，排除只有最高、最低处宽度正确的圆管截面。
        shoulders = [span(level) for level in (4.,10.,16.)]
        for pair in shoulders:
            assert abs(sum(pair)-sum(flat))<.03
        for j in (0,1):
            a,b,c = (pair[j] for pair in shoulders)
            assert abs(a+c-2*b)<.03 and abs(a-c)>4.
        ratios.append(ratio)
        if index==36:
            nine = dict(top_mm=round(width,2),base_mm=round(base[1]-base[0],2),
                        height_mm=round(peak,2),ratio=round(ratio,4))
    return dict(nine_oclock=nine, sections=len(ratios),
                ratio_range=[round(fn(ratios),4) for fn in (min,max)])


def diamond_faces(mesh):
    """折光值写在材质拆点处，检查大块冷白高光和冰蓝切面都进入了 GLB。"""
    layer = mesh.color_attributes.active_color
    body = next(i for i,m in enumerate(mesh.materials) if m.name=="EquipmentBody")
    total = white = blue = 0.
    for f in mesh.polygons:
        if f.material_index != body:
            continue
        area = f.area*max(0,f.normal.z)
        total += area
        indices = f.loop_indices if layer.domain=="CORNER" else f.vertices
        w = [layer.data[i].color[3] for i in indices]
        if min(w)>.55 and max(w)<.77:
            white += area
        if max(w)<.27:
            blue += area
    assert .035<white/total<.4 and blue/total>.03, (white/total,blue/total)
    return dict(white=round(white/total,4),blue=round(blue/total,4))


def inspect(name):
    path = OUT/(name+".glb")
    raw = path.read_bytes()
    magic,version,total,size,kind = struct.unpack_from("<4sIIII",raw)
    assert (magic,version,total,kind)==(b"glTF",2,len(raw),0x4e4f534a)
    doc = json.loads(raw[20:20+size])
    assert len(doc["meshes"])==1 and not doc.get("images")
    primitives = doc["meshes"][0]["primitives"]
    assert len(primitives)==2
    materials = doc["materials"]
    colors = {m["name"]:m["pbrMetallicRoughness"]["baseColorFactor"] for m in materials}
    assert colors["FactionBase"]==[*linear(BLUE),1.]
    ext = "KHR_materials_variants"
    assert [v["name"] for v in doc["extensions"][ext]["variants"]]==[s["name"] for s in FINISHES]
    body = next(p for p in primitives if materials[p["material"]]["name"]=="EquipmentBody")
    for i,slot in enumerate(body["extensions"][ext]["mappings"]):
        mat = materials[slot["material"]]["pbrMetallicRoughness"]
        assert slot["variants"]==[i] and mat["baseColorFactor"]==[*linear(FINISHES[i]["color"]),1.]

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path),merge_vertices=False)
    bpy.context.view_layer.update()
    obj, = [o for o in bpy.context.scene.objects if o.type=="MESH"]
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.transform(obj.matrix_world)
    original = len(bm.verts)
    faces = len(bm.faces)
    # 仅合并同位置顶点。禁止删面、自动补洞或重算法线掩盖导出错误。
    bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=1e-7)
    bm.normal_update()
    bm.faces.index_update()
    bm.faces.ensure_lookup_table()
    assert len(bm.faces)==faces and all(f.calc_area()>1e-14 for f in bm.faces)
    assert all(e.is_manifold and e.is_contiguous for e in bm.edges)
    assert all(v.is_manifold for v in bm.verts)
    todo = [bm.faces[0]]
    seen = set()
    while todo:
        f = todo.pop()
        if f not in seen:
            seen.add(f)
            todo.extend(e.link_faces[0] if e.link_faces[1]==f else e.link_faces[1] for e in f.edges)
    assert len(seen)==faces and len(bm.verts)-len(bm.edges)+faces==2
    tree = BVHTree.FromBMesh(bm)
    bad = [(a,b) for a,b in tree.overlap(tree) if a<b
           and not set(bm.faces[a].verts).intersection(bm.faces[b].verts)]
    assert not bad, (name,bad[:3])
    # 凸起部分必须是单值高度面，底面必须为唯一朝下的区域。圆边的底倒角位于平区外。
    height = max(v.co.z for v in bm.verts)
    assert .05<height<.07 and abs(min(v.co.z for v in bm.verts))<1e-7
    assert abs(max(v.co.xy.length for v in bm.verts)-.15)<1e-6
    assert all(f.normal.z>0 for f in bm.faces if any(v.co.z > .005 for v in f.verts))
    volume = bm.calc_volume(signed=True)
    assert volume>0
    area = sum(f.calc_area()*max(0,f.normal.z) for f in bm.faces)
    assert abs(area-.15**2*SIDES*.5*math.sin(math.tau/SIDES))<1e-6
    # 1 毫米网格逐线穿透。在距外倒角足够远的范围内只能恰好击中顶层与零高度底面。
    rays = 0
    down=V((0,0,-1))
    for x in range(-146,147):
        for y in range(-146,147):
            p=V(((x+.237)*.001,(y+.369)*.001,.1))
            if p.xy.length>.146:
                continue
            upper=tree.ray_cast(p,down)[0]
            assert upper is not None and upper.z>.018
            lower=tree.ray_cast(upper+down*.000002,down)[0]
            assert lower is not None and abs(lower.z)<1e-6, (name,p,upper,lower)
            assert tree.ray_cast(lower+down*.000002,down)[0] is None
            rays+=1
    # 沿箭杆、弓臂及平行于弦的斜截面加密探测，输出高度供复核。
    sections=[]
    for angle,offset in [(45,.0031),(135,-.0169),(0,-.0301),(90,.0711)]:
        a=math.radians(angle)
        along=V((math.cos(a),math.sin(a),0))
        centre=V((-math.sin(a)*offset,math.cos(a)*offset,.1))
        profile=[]
        for i in range(-1450,1451):
            p=centre+along*(i*.0001)
            if p.xy.length>.146:
                continue
            q=tree.ray_cast(p,down)[0]
            other=tree.ray_cast(q+down*.000002,down)[0]
            assert other is not None and abs(other.z)<1e-6
            profile.append(q.z)
        sections.append(round(max(profile)*1000,2))
    result=dict(name=name,triangles=faces,vertices=original,welded=len(bm.verts),
                height_mm=round(height*1000,2),volume_cm3=round(volume*1e6,2),
                rays=rays,section_peaks_mm=sections,facets=diamond_faces(obj.data))
    if name=="ring":
        result["shank"]=ring_sections(tree)
    bm.free()
    return result


if __name__=="__main__":
    for name in sys.argv[sys.argv.index("--")+1:] or MODELS:
        print("VERIFIED",json.dumps(inspect(name)),flush=True)
