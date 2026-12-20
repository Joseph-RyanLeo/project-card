"""组装图鉴。默认回读 GLB，用 --source 则从分件源文件生成可编辑总场景。"""
import bpy as B,sys,math
from mathutils import Vector as V, Matrix as M
from pathlib import Path
src=Path(__file__).resolve().parent
sys.path.insert(0,str(src))
args=sys.argv[sys.argv.index('--')+1:]
if '--market' in args:
    src=src.parent/'market'
    sys.path.insert(0,str(src))
    from market_catalog import items,code
    width,height,title=1448,1054,'Market'
elif '--vein' in args:
    src=src.parent/'twisted_vein'
    sys.path.insert(0,str(src))
    from vein_catalog import items,code
    width,height,title=1472,940,'TwistedVein'
else:
    from catalog import items,code
    width,height,title=1280,960,'Woodland'
editable='--source' in args
if not B.app.background:raise RuntimeError('后台限定')
B.ops.wm.read_factory_settings(use_empty=True)
B.context.preferences.filepaths.save_version=0
scene=B.context.scene
scene.view_settings.view_transform='Standard'
scene.world=B.data.worlds.new('Twilight')
scene.world.color=(.28,.34,.52)
scene.render.engine='CYCLES'
scene.cycles.samples=6 if '--draft' in args else 20
scene.cycles.use_denoising=True
scene.cycles.max_bounces=3
scene.render.resolution_x=1536 if '--draft' in args else 2560
scene.render.resolution_y=int(scene.render.resolution_x*height/width)
scene.render.resolution_percentage=100
angle=math.radians(23)
sin,cos=math.sin(angle),math.cos(angle)
for i,(_,label,x,y,w,h) in enumerate(items,1):
    slug=code(i)
    f=src.parents[1]/'assets/props'/src.name/slug/(slug+'.glb')
    if not f.exists():
        assert '--draft' in args
        continue
    if editable:
        with B.data.libraries.load(str(src/slug/(slug+'.blend')),link=False) as (avail,dst):
            dst.collections=[slug]
        col=dst.collections[0]
        scene.collection.children.link(col)
        objs=list(col.objects)
    else:
        B.ops.import_scene.gltf(filepath=str(f))
        objs=list(B.context.selected_objects)
    B.context.view_layer.update()
    root=next(o for o in objs if not o.parent)
    screen=[p.z*cos+p.y*sin for o in objs if o.type=='MESH' for v in o.data.vertices for p in [o.matrix_world@v.co]]
    root.location=((x-width/2)*.01,((height/2-y)*.01-(max(screen)+min(screen))/2)/sin,0)
studio=B.data.collections.new('Studio')
scene.collection.children.link(studio)
def place(data,p):
    ob=B.data.objects.new(data.name,data)
    studio.objects.link(ob)
    ob.location=p
    ob.rotation_euler=(-V(p)).to_track_quat('-Z','Y').to_euler()
    return ob
cam=B.data.cameras.new('Catalogue')
cam.type='ORTHO'
cam.ortho_scale=width*.01+.25
scene.camera=place(cam,(0,-40*cos,40*sin))
for name,pos,power,angle,tint in [('Amber',(-6,-6,10),2.45,.62,(1,.9,.74)),('Blue',(-3,8,3.1),4.1,.36,(.39,.73,1)),('Apricot',(6,-3,4),1.11,.64,(1,.83,.62)),('Edge',(4,8,.8),3.2,.29,(1,.83,.62))]:
    light=B.data.lights.new(name,'SUN')
    light.energy=power
    light.angle=angle
    light.color=tint
    place(light,pos)
mesh=B.data.meshes.new('Backdrop')
mesh.from_pydata([(-40,-40,0),(40,-40,0),(40,40,0),(-40,40,0)],[],[(0,1,2,3)])
floor=place(mesh,(0,0,-.003))
floor.rotation_euler=(0,0,0)
mat=B.data.materials.new('Ink')
mat.use_nodes=True
bsdf=next(n for n in mat.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
bsdf.inputs['Base Color'].default_value=(.015,.019,.042,1)
bsdf.inputs['Roughness'].default_value=.96
bsdf.inputs['Specular IOR Level'].default_value=.04
mesh.materials.append(mat)
B.ops.object.select_all(action='DESELECT')
for area in B.context.screen.areas:
    if area.type=='VIEW_3D':
        a=area.spaces.active
        a.region_3d.view_perspective='CAMERA'
        a.region_3d.view_camera_zoom=5
        a.overlay.show_overlays=False
        a.shading.type='SOLID'
        a.shading.color_type='VERTEX'
        a.shading.show_specular_highlight=False
if editable:
    B.ops.wm.save_as_mainfile(filepath=str(src/(title+'.blend')),compress=True)
else:
    scene.render.filepath=str(Path(args[0]).resolve())
    B.ops.render.render(write_still=True)
