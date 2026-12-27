"""在 Blender 工厂后台进程中核对总场景、分件和 GLB。默认只读，--write 更新清单。"""
import json
import runpy
import sys
from pathlib import Path

import bpy as B
import bmesh
from mathutils.bvhtree import BVHTree

src=Path(__file__).resolve().parent
sys.path.insert(0,str(src))
from catalog import items,code,plates

if not B.app.background:
    raise RuntimeError('只用于独立后台进程')
args=sys.argv[sys.argv.index('--')+1:]
skill=Path.home()/'.codex/skills/blender-game-art/scripts/check_glb.py'
if '--checker' in args:
    skill=Path(args[args.index('--checker')+1]).resolve()
manifest=src/'manifest.json'
previous={row['file']:row for row in json.loads(manifest.read_text())}
emissive={'Gill','Firefly','Lamplight','Lantern','Verdigris','Firelight'}
allowed={'Stone','Polished','Dry paint'}|emissive
tolerance=.00001  # 米，容许 Blender 浮点坐标与清单六位小数之间的舍入差。
assert len({i for plate in plates for i in plate})==18


def bounds(points):
    lo=[min(p[j] for p in points) for j in range(3)]
    hi=[max(p[j] for p in points) for j in range(3)]
    return [b-a for a,b in zip(lo,hi)],[(lo[0]+hi[0])/2,(lo[1]+hi[1])/2,lo[2]]


def inspect_part(o):
    mesh=o.data
    assert mesh.color_attributes.active_color.name=='Pigment',o.name
    bm=bmesh.new()
    bm.from_mesh(mesh)
    assert all(v.is_manifold for v in bm.verts),o.name
    assert all(e.is_manifold and e.is_contiguous for e in bm.edges),o.name
    assert bm.calc_volume(signed=True)>0,o.name
    bm.free()
    # 只检查同一部件内不共顶点的三角面，独立构件的榫接和嵌入允许交叠。
    tris=[t.vertices[:] for t in mesh.loop_triangles]
    tree=BVHTree.FromPolygons([v.co for v in mesh.vertices],tris,all_triangles=True)
    assert all(set(tris[a]).intersection(tris[b]) for a,b in tree.overlap(tree) if a<b),o.name


def measure(i):
    slug=code(i)
    source=src/slug/(slug+'.blend')
    model=src.parents[1]/'assets/props/woodland'/slug/(slug+'.glb')
    assert source.is_file() and model.is_file(),slug
    B.ops.wm.open_mainfile(filepath=str(source),load_ui=False)
    col=B.data.collections[slug]
    root=col.objects[slug]
    assert root['label']==items[i-1][1] and root.location.length<tolerance,slug
    parts=[o for o in col.objects if o.type=='MESH']
    for o in parts:
        assert o.parent==root,o.name
        inspect_part(o)
    size,offset=bounds([o.matrix_world@v.co for o in parts for v in o.data.vertices])
    tris=sum(len(o.data.loop_triangles) for o in parts)
    rev=root['version']
    assert max(map(abs,offset))<tolerance and scene[slug]==(rev,len(parts),tris),slug
    # 复用技能提供的 GLB 2.0 回读检查，每件自动清空后台场景。
    sys.argv=[str(skill),'--',str(model)]
    check=runpy.run_path(str(skill))
    row=check['result']
    doc=check['g']
    assert row['mesh_objects']==len(doc['meshes'])==1 and row['triangles']==tris,slug
    assert not any(row[k] for k in ('images','animations','cameras','near_zero_area')),slug
    assert set(row['materials'])<=allowed,slug
    assert {m['name'] for m in doc['materials'] if any(m.get('emissiveFactor',[]))}==set(row['materials'])&emissive,slug
    assert all({'POSITION','NORMAL','COLOR_0'}<=p['attributes'].keys() for p in doc['meshes'][0]['primitives']),slug
    obj=check['meshes'][0]
    assert obj.parent.name==slug and obj.parent.location.length<tolerance,slug
    assert min(n.vector.length for n in obj.data.corner_normals)>.99,slug
    assert not obj.data.uv_layers and not doc.get('textures'),slug
    measured,offset=bounds([obj.matrix_world@v.co for v in obj.data.vertices])
    assert max(map(abs,offset))<tolerance,slug
    original=previous.get(model.name,{}).get('size_xyz_m',size)
    assert all(abs(a-b)<tolerance and abs(a-c)<tolerance for a,b,c in zip(measured,size,original)),slug
    row.update(label=items[i-1][1],version=rev,uv='ok',parts=len(parts))
    return row


B.ops.wm.open_mainfile(filepath=str(src/'Woodland.blend'),load_ui=False)
scene={}
for i in range(1,len(items)+1):
    slug=code(i)
    col=B.data.collections[slug]
    meshes=[o for o in col.objects if o.type=='MESH']
    scene[slug]=(col.objects[slug]['version'],len(meshes),sum(len(o.data.loop_triangles) for o in meshes))
rows=[measure(i) for i in range(1,len(items)+1)]
if '--write' in args:
    manifest.write_text(json.dumps(rows,ensure_ascii=False,indent=2)+'\n')
else:
    assert rows==list(previous.values()),'回读数据与现有清单不同'
print('Woodland OK',len(rows),'models',sum(r['triangles'] for r in rows),'triangles')
