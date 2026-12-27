"""分件源文件检查。表面完全包在别件内的分件、透明瓶内液体与未接触的件会单独列出。"""
import sys, bmesh, bpy as B
from pathlib import Path
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree
sys.dont_write_bytecode = True
sys.path.insert(0,str(Path(__file__).resolve().parent))
from tribe import src,ids

def inspect(slug):
    with B.data.libraries.load(str(src/slug/(slug+'.blend')),link=False) as (available,dst):
        dst.collections = [slug]
    group = dst.collections[0]
    B.context.scene.collection.children.link(group)
    B.context.view_layer.update()
    objects = [o for o in group.objects if o.type=='MESH']
    count = len(objects)
    data = []
    polygons = set()
    for o in objects:
        m = o.data
        assert 'Pigment' in m.color_attributes
        bm = bmesh.new()
        bm.from_mesh(m)
        assert all(e.is_manifold and e.is_contiguous for e in bm.edges), (slug,o.name,'boundary')
        assert all(v.link_edges for v in bm.verts), (slug,o.name,'loose vertex')
        assert bm.calc_volume(signed=True)>0, (slug,o.name,'orientation')
        bm.free()
        pts = [o.matrix_world@v.co for v in m.vertices]
        coords = [tuple(round(x,6) for x in v) for v in pts]
        for face in m.polygons:
            key = tuple(sorted(coords[k] for k in face.vertices))
            assert key not in polygons,(slug,o.name,'coincident face',face.index)
            polygons.add(key)
        lo,hi = [V([f(v[j] for v in pts) for j in range(3)]) for f in (min,max)]
        bvh = BVHTree.FromPolygons(pts,[p.vertices[:] for p in m.polygons])
        data.append((lo,hi,bvh))
    # 以网格交叠和落地关系找出没有支点的集合。
    parent = list(range(count+1))
    def find(i):
        while i!=parent[i]:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i
    for i,(lo,hi,tree) in enumerate(data):
        if lo.z<.001:
            parent[i]=find(count)
        for j,(l,h,b) in enumerate(data[:i]):
            if find(i)==find(j) or any(hi[u]<l[u] or lo[u]>h[u] for u in range(3)):
                continue
            if tree.overlap(b):
                parent[find(i)] = find(j)
    for group_id in sorted(set(map(find,range(count)))-{find(count)}):
        matches = [j for j in range(count) if find(j)==group_id]
        print('SEPARATE',slug,[objects[i].name for i in matches][:6],len(matches),
              [(round(v.x,2),round(v.y,2),round(v.z,2)) for v,_,_ in [data[i] for i in matches[:4]]])
    assert all(find(i)==find(count) for i in range(count)),(slug,'detached component')
    print('OK',slug,count)
    return count

if not B.app.background:
    raise RuntimeError('后台限定')
indices = [int(s) for s in sys.argv[sys.argv.index('--')+1:]] or range(1,len(ids)+1)
B.ops.wm.read_factory_settings(use_empty=True)
total = sum(inspect(ids[index-1]) for index in indices)
print('Checked',total,'parts')
