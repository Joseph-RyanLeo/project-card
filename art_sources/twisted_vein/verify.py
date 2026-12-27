"""按清单检查分件和 GLB。仅显式传 --write 时更新回读数据。"""
import hashlib
import json
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
import vein_catalog as pack

assert bpy.app.background
glowing={'Lantern','Firelight','Verdigris','Gill','Firefly'}
allowed=glowing | {'Dry paint','Stone','Polished','Crystal','Native gold'}


def check_source(slug):
    bpy.ops.wm.open_mainfile(filepath=str(pack.src/slug/(slug+'.blend')))
    parent=bpy.data.objects[slug]
    objects=[p for p in parent.children_recursive if p.type=='MESH']
    assert objects
    count=0
    for obj in objects:
        mesh=obj.data
        assert mesh.color_attributes.active_color.name=='Pigment'
        bm=bmesh.new()
        bm.from_mesh(mesh)
        assert all(e.is_manifold and e.is_contiguous for e in bm.edges),(slug,obj.name)
        assert all(v.link_edges for v in bm.verts) and bm.calc_volume(signed=True)>0,(slug,obj.name)
        bm.free()
        # 接合的不同部件可以相交。检查单件内部折返、零面积面和法线。
        tris=[tuple(t.vertices) for t in mesh.loop_triangles]
        count+=len(tris)
        tree=BVHTree.FromPolygons([obj.matrix_world@v.co for v in mesh.vertices],tris,all_triangles=True)
        assert all(set(tris[a])&set(tris[b]) for a,b in tree.overlap(tree) if a<b),(slug,obj.name)
        assert all(t.area>1e-14 for t in mesh.loop_triangles),(slug,obj.name)
    return count


def check_game(i):
    slug=pack.code(i)
    expected=check_source(slug)
    source=pack.out/slug/(slug+'.glb')
    data=source.read_bytes()
    assert data[:8]==b'glTF\x02\x00\x00\x00' and int.from_bytes(data[8:12],'little')==len(data)
    doc=json.loads(data[20:20+int.from_bytes(data[12:16],'little')])
    assert len(doc['meshes'])==1 and all('uri' not in b for b in doc['buffers'])
    assert not any(doc.get(k) for k in ('images','animations','cameras','skins'))
    primitives=doc['meshes'][0]['primitives']
    assert all({'POSITION','NORMAL','COLOR_0'}<=p['attributes'].keys() for p in primitives)
    paints={m['name']:m for m in doc['materials']}
    assert paints.keys()<=allowed and len(paints)==len(primitives),(slug,list(paints))
    for tag in paints.keys()&glowing:
        assert max(paints[tag]['emissiveFactor'])>0,(slug,tag)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(source))
    bpy.context.view_layer.update()
    meshes=[obj for obj in bpy.context.scene.objects if obj.type=='MESH']
    assert len(meshes)==1 and bpy.data.objects[slug].location.length<.000002
    obj=meshes[0]
    points=[obj.matrix_world@v.co for v in obj.data.vertices]
    assert all(math.isfinite(x) for v in points for x in v)
    low=[min(p[j] for p in points) for j in range(3)]
    high=[max(p[j] for p in points) for j in range(3)]
    size=[round(b-a,6) for a,b in zip(low,high)]
    assert abs(low[2])<.000002 and max(abs(low[j]+high[j]) for j in (0,1))<.000002
    assert abs(size[0]-pack.items[i-1][4]*.01)<.000002
    if i<=len(pack.legacy_depth_height):
        assert max(abs(a-b) for a,b in zip(size[1:],pack.legacy_depth_height[i-1]))<.000003,slug
    mesh=obj.data
    tris=len(mesh.loop_triangles)
    tiny=sum(t.area<=1e-14 for t in mesh.loop_triangles)
    assert tris==expected and tiny==0,(slug,expected,tris,tiny)
    assert all(n.vector.length>.99 for n in mesh.corner_normals),slug
    return dict(id=slug,label=pack.items[i-1][1],file=source.name,bytes=len(data),
                sha256=hashlib.sha256(data).hexdigest(),mesh_objects=len(meshes),
                triangles=tris,near_zero_area=tiny,size_xyz_m=size,bottom_z_m=0.0,
                materials=sorted(paints),images=0,animations=0,cameras=0,
                extensions=doc.get('extensionsUsed',[]))


entries=[check_game(i) for i in range(1,len(pack.items)+1)]
manifest=pack.src/'manifest.json'
if '--write' in sys.argv:
    manifest.write_text(json.dumps(entries,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
else:
    assert entries==json.loads(manifest.read_text(encoding='utf-8'))
print('VERIFIED',len(entries),'GLB',sum(e['triangles'] for e in entries),'triangles')
