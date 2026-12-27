"""独立进程检查 .blend 分件及 GLB 回读，--manifest 只在检查通过后写清单。"""
import bpy as B, bmesh, json, hashlib, math, sys
from pathlib import Path
from mathutils.bvhtree import BVHTree

src=Path(__file__).resolve().parent
labels=json.loads((src/'labels.json').read_text())
if not B.app.background:
    raise RuntimeError("仅在工厂后台进程中检查")
args=sys.argv[sys.argv.index('--')+1:]
ids=[int(i) for i in args if i.isdecimal()] or list(range(1,37))

def inspect_source(slug):
    with B.data.libraries.load(str(src/slug/(slug+'.blend')),link=False) as (_,d):
        d.collections=[slug]
    B.context.scene.collection.children.link(d.collections[0])
    B.context.view_layer.update()
    pieces={}
    seen=set()
    folded={}
    for o in d.collections[0].objects:
        if o.type!='MESH':
            continue
        m=o.data
        assert m.color_attributes.active_color.name=='Pigment'
        bm=bmesh.new()
        bm.from_mesh(m)
        assert all(e.is_manifold and e.is_contiguous for e in bm.edges) and all(v.link_faces for v in bm.verts),o.name
        assert bm.calc_volume(signed=True)>0,o.name
        bm.free()
        vs=[(o.matrix_world@v.co)*100 for v in m.vertices]
        fs=[tuple(f.vertices) for f in m.loop_triangles]
        tree=BVHTree.FromPolygons(vs,fs,all_triangles=True)
        bad=[(i,j) for i,j in tree.overlap(tree) if i<j and not set(fs[i]).intersection(fs[j])]
        if bad:
            folded[o.name]=len(bad)
        for f in fs:
            face=tuple(sorted(tuple(round(x,5) for x in vs[i]) for i in f))
            assert face not in seen,('duplicate',slug,o.name)
            seen.add(face)
        pieces[o.name]=vs,tree,min(p.z for p in vs)
    # 只报告和所有承托部件都分离的零件。封在透明壳内部的零件允许套叠。
    groups=[]
    for name,(vertices,tree,z) in pieces.items():
        current={name}
        for group in groups.copy():
            if any(tree.overlap(pieces[k][1]) for k in group):
                groups.remove(group)
                current.update(group)
        groups.append(current)
    gaps=[]
    for group in groups:
        h=min(pieces[n][2] for n in group)
        if h<.09:
            continue
        nearest=min((pieces[k][1].find_nearest(v)[3],n,k) for n in group for v in pieces[n][0] for k in pieces if k not in group)
        if nearest[0]>.09:
            gaps.append((round(h,2),round(nearest[0],2),nearest[1],nearest[2],len(group)))
    if gaps or folded:
        problems.append(slug)
        print('REVIEW',slug,'gaps',gaps,'folds',folded,flush=True)
    return len(pieces)

def inspect_file(slug):
    f=src.parents[1]/'assets/props/styx_tomb'/slug/(slug+'.glb')
    data=f.read_bytes()
    assert data[:4]==b'glTF' and int.from_bytes(data[4:8],'little')==2 and len(data)==int.from_bytes(data[8:12],'little')
    gltf=json.loads(data[20:20+int.from_bytes(data[12:16],'little')])
    assert len(gltf['meshes'])==1 and not any(gltf.get(k) for k in ('cameras','animations','images','skins'))
    assert all('uri' not in b for b in gltf['buffers'])
    for p in gltf['meshes'][0]['primitives']:
        assert {'POSITION','NORMAL','COLOR_0'}<=p['attributes'].keys()
    materials=[m['name'] for m in gltf['materials']]
    assert len(set(materials))==len(materials)
    for m in gltf['materials']:
        if m['name']=='Clear glass':
            assert m['alphaMode']=='BLEND'
        if m['name'] in ('Lamplight','Firelight','Lantern','Verdigris'):
            assert max(m['emissiveFactor'])>0
    B.ops.wm.read_factory_settings(use_empty=True)
    assert B.ops.import_scene.gltf(filepath=str(f))=={'FINISHED'}
    B.context.view_layer.update()
    obj,=[o for o in B.context.scene.objects if o.type=='MESH']
    vs=[obj.matrix_world@v.co for v in obj.data.vertices]
    assert all(math.isfinite(v) for p in vs for v in p)
    assert all(.989<n.vector.length<1.01 for n in obj.data.corner_normals)
    bounds=[(min(v[i] for v in vs),max(v[i] for v in vs)) for i in range(3)]
    assert abs(bounds[2][0])<1.e-5 and all(abs(sum(b))<1.e-5 for b in bounds[:2])
    bad=sum(t.area<=1e-12 for t in obj.data.loop_triangles)
    assert bad==0,(slug,bad)
    return dict(id=slug,label=labels[slug],size_m=[round(b-a,4) for a,b in bounds],
                triangles=len(obj.data.loop_triangles),materials=materials,
                bytes=len(data),sha256=hashlib.sha256(data).hexdigest())

results=[]
problems=[]
for i in ids:
    slug=list(labels)[i-1]
    B.ops.wm.read_factory_settings(use_empty=True)
    pieces=inspect_source(slug)
    info=inspect_file(slug)
    print('CHECKED',slug,pieces,info['triangles'],flush=True)
    results.append(dict(**info,parts=pieces))
assert not problems,problems
if '--manifest' in args:
    assert ids==list(range(1,37))
    (src/'manifest.json').write_text(json.dumps(results,indent=2,ensure_ascii=False)+'\n')
print('TOTAL',len(results),sum(d['triangles'] for d in results))

