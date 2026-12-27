"""全新 Blender 工厂进程回读交付件。默认保存校验清单，--view 渲染指定角度。"""
import argparse, hashlib, json, math, struct, sys
from pathlib import Path
import bpy as B
from mathutils import Vector as V, Matrix as M
sys.dont_write_bytecode = True
sys.path.insert(0,str(Path(__file__).resolve().parent))
from tribe import src,out,labels,ids,frames
if not B.app.background:
    raise RuntimeError('后台限定')
parser = argparse.ArgumentParser()
parser.add_argument('--view',choices=['front','left','rear','top','under','high'])
parser.add_argument('--dest',type=Path,default=src)
parser.add_argument('--draft',action='store_true')
parser.add_argument('--group',type=int,choices=[3,4,5])
parser.add_argument('--source',action='store_true')
parser.add_argument('numbers',type=int,nargs='*')
args = parser.parse_args(sys.argv[sys.argv.index('--')+1:])
numbers = args.numbers or [j for j in range(1,28) if not args.group or (j-1)//9+3==args.group]
B.ops.wm.read_factory_settings(use_empty=True)
B.context.preferences.filepaths.save_version = 0
scene = B.context.scene
scene.view_settings.view_transform = 'Standard'

def load_model(i):
    slug = ids[i-1]
    path = out / slug / (slug+'.glb')
    data = path.read_bytes()
    magic,version,size,length,kind = struct.unpack_from('<4sIIII',data)
    assert (magic,version,size,kind)==(b'glTF',2,len(data),0x4E4F534A)
    doc = json.loads(data[20:20+length])
    assert len(doc['meshes'])==1 and len(doc['buffers'])==1 and 'uri' not in doc['buffers'][0]
    assert not any(doc.get(k) for k in ('animations','cameras','skins','images','textures'))
    allowed = {'Dry paint','Stone','Polished','Cut jewel','Clear glass','Enamel glass','Merchant gold'}
    mats = [m['name'] for m in doc['materials']]
    lit = [m['name'] for m in doc['materials'] if max(m.get('emissiveFactor',[0]))>0]
    assert set(lit)<={'Lantern','Lamplight','Firelight'} and set(mats)-set(lit)<=allowed
    assert bool(lit) == (i in (6,13,19,21,22)), (slug,lit)
    assert all({'COLOR_0','NORMAL','POSITION'}<=p['attributes'].keys() for p in doc['meshes'][0]['primitives'])
    B.ops.import_scene.gltf(filepath=str(path))
    B.context.view_layer.update()
    objs = list(B.context.selected_objects)
    root, = [o for o in objs if not o.parent]
    obj, = [o for o in objs if o.type=='MESH']
    mesh = obj.data
    mesh.calc_loop_triangles()
    bad = sum(t.area <= 1e-14 for t in mesh.loop_triangles)
    assert not bad and mesh.color_attributes and len(mesh.uv_layers)==0,(slug,bad)
    pts = [obj.matrix_world@v.co for v in mesh.vertices]
    assert all(math.isfinite(x) for p in pts for x in p)
    low,high = [V([func(p[j] for p in pts) for j in range(3)]) for func in (min,max)]
    assert max(abs(low.x+high.x),abs(low.y+high.y),abs(low.z))<1e-5,slug
    assert abs(high.x-low.x-frames[i-1][2]*.01)<1e-4
    info = dict(id=slug,label=labels[slug],file=path.name,bytes=size,sha256=hashlib.sha256(data).hexdigest(),
                mesh_objects=1,triangles=len(mesh.loop_triangles),near_zero_area=bad,
                size_xyz_m=[round(x,6) for x in high-low],bottom_z_m=round(low.z,6),
                materials=mats,emission=lit,images=0,animations=0,cameras=0)
    return root,pts,info

def add(data,p):
    ob = B.data.objects.new(data.name,data)
    scene.collection.objects.link(ob)
    ob.location = p
    ob.rotation_euler = (-V(p)).to_track_quat('-Z','Y').to_euler()
    return ob

def studio(w,h,angle):
    scene.world = B.data.worlds.new('Twilight')
    scene.world.color = (.39,.41,.56)
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 3 if args.draft else (8 if args.group else 5)
    scene.cycles.max_bounces = 3
    scene.cycles.use_denoising = True
    scene.render.resolution_x = w
    scene.render.resolution_y = h
    scene.render.resolution_percentage = 100
    cam = B.data.cameras.new('Catalogue')
    cam.type = 'ORTHO'
    cam.ortho_scale = max(w,h)/100
    scene.camera = add(cam,(0,-60*math.cos(angle),60*math.sin(angle)))
    for name,pos,power,span,tint in [
        ('Peach',(-5,-5,8),2.57,.71,(1,.88,.73)),('Apricot',(5,-3,4),1.14,.7,(1,.82,.67)),
        ('Lilac',(-3,6,4),3.0,.56,(.61,.77,1)),('Edge',(4,7,1.2),2.1,.43,(1,.83,.65))]:
        light = B.data.lights.new(name,'SUN')
        light.energy,light.angle,light.color = power,span,tint
        add(light,pos)
    floor = B.data.meshes.new('Ground')
    floor.from_pydata([(-120,-120,0),(120,-120,0),(120,120,0),(-120,120,0)],[],[(0,1,2,3)])
    ob = add(floor,(0,0,-.008))
    ob.rotation_euler = (0,0,0)
    mat = B.data.materials.new('Ink')
    if not mat.node_tree:
        mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
    bsdf.inputs['Base Color'].default_value = (.017,.022,.046,1)
    bsdf.inputs['Roughness'].default_value = .94
    bsdf.inputs['Specular IOR Level'].default_value = .02
    floor.materials.append(mat)

records = []
view = args.view or 'front'
angle,yaw = {'front':(23,0),'high':(43,0),'left':(31,57),'rear':(29,-128),'top':(89.9,0),'under':(89.9,0)}[view]
angle = math.radians(angle)
rot = M.Rotation(math.radians(yaw),3,'Z')
if view=='under':
    rot = rot@M.Rotation(math.pi,3,'X')
cols = min(len(numbers),3 if len(numbers)<=9 else 9)
rows = math.ceil(len(numbers)/cols)
cw,ch = ((512,342) if view=='front' else (384,352)) if len(numbers)<=9 else (288,274)
width,height = cw*cols,ch*rows
for index,i in enumerate(numbers):
    slug = ids[i-1]
    if args.source:
        with B.data.libraries.load(str(src/slug/(slug+'.blend')),link=False) as (available,dst):
            dst.collections = [slug]
        col = dst.collections[0]
        scene.collection.children.link(col)
        root, = [o for o in col.objects if not o.parent]
        root.location = ((index%cols-(cols-1)*.5)*5.5,((rows-1)*.5-index//cols)*5,0)
        continue
    root,pts,info = load_model(i)
    records.append(info)
    if not args.view:
        continue
    xyz = [rot@v for v in pts]
    sy = [v.z*math.cos(angle)+v.y*math.sin(angle) for v in xyz]
    sx = [v.x for v in xyz]
    rw,rh,_,_ = frames[i-1]
    w,h = (min(rw,cw-26),min(rh,ch-29)) if view=='front' and cw==512 else (cw*.91,ch*.88)
    scale = .01*min(w/(max(sx)-min(sx)),h/(max(sy)-min(sy)))
    base = -min(v.z for v in xyz)*scale
    x = ((index%cols+.5)*cw-width/2)*.01 - scale*(max(sx)+min(sx))*.5
    y = ((height/2-(index//cols+.5)*ch)*.01 - scale*(max(sy)+min(sy))*.5)/math.sin(angle)
    root.rotation_mode = 'QUATERNION'
    root.rotation_quaternion = rot.to_quaternion()
    root.scale = (scale,)*3
    root.location = (x,y-base/math.tan(angle),base)
B.ops.object.select_all(action='DESELECT')
if args.source:
    for area in B.context.screen.areas:
        if area.type=='VIEW_3D':
            v = area.spaces.active
            v.region_3d.view_distance = 38
            v.region_3d.view_rotation = M.Rotation(math.radians(46),3,'X').to_quaternion()
            v.overlay.show_overlays = False
            v.shading.type,v.shading.color_type = 'SOLID','VERTEX'
            v.shading.show_specular_highlight = False
    B.ops.wm.save_as_mainfile(filepath=str(args.dest/'BoneTribe.blend'),compress=True)
elif args.view:
    scale = .70 if args.draft else 1
    studio(width,height,angle)
    scene.render.resolution_percentage = int(scale*100)
    scene.render.filepath = str(args.dest/('tribe_'+(str(args.group)+'_' if args.group else '')+view+'.png'))
    B.ops.render.render(write_still=True)
else:
    print('Checked',len(records),'models,',sum(x['triangles'] for x in records),'triangles')
    if len(records)==27:
        (args.dest/'manifest.json').write_text(json.dumps(records,indent=2,ensure_ascii=False)+'\n')
