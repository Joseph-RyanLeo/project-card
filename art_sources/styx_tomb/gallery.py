"""以独立进程回读 GLB。每格自动按投影居中，预览图旨在比较细节。"""
import sys, math, json, argparse
from pathlib import Path
import bpy as B
from mathutils import Vector as V, Matrix as M

src = Path(__file__).resolve().parent
slugs = list(json.loads((src/'labels.json').read_text()))
args = argparse.ArgumentParser()
args.add_argument('output')
args.add_argument('ids',type=int,nargs='*')
args.add_argument('--elevation',type=float,default=34)
args.add_argument('--yaw',type=float,default=0)
args.add_argument('--res',type=int,default=460)
args.add_argument('--samples',type=int,default=12)
args.add_argument('--source',action='store_true')
a=args.parse_args(sys.argv[sys.argv.index('--')+1:])
if not B.app.background:
    raise RuntimeError('仅后台运行')
B.ops.wm.read_factory_settings(use_empty=True)
B.context.preferences.filepaths.save_version=0
scene=B.context.scene
scene.view_settings.view_transform='Standard'
scene.world=B.data.worlds.new('Dusk')
scene.world.color=(.37,.37,.55)
scene.render.engine='CYCLES'
scene.cycles.device='CPU'
scene.cycles.samples=a.samples
scene.cycles.use_denoising=True
scene.cycles.max_bounces=3
scene.cycles.transparent_max_bounces=8
scene.render.threads_mode='FIXED'
scene.render.threads=2
scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG'
ids=a.ids or list(range(1,37))
cols=math.ceil(math.sqrt(len(ids)))
rows=math.ceil(len(ids)/cols)
scene.render.resolution_x=cols*a.res
scene.render.resolution_y=rows*a.res
el=math.radians(a.elevation)
sin,cos=math.sin(el),math.cos(el)
yaw=M.Rotation(math.radians(a.yaw),3,'Z')
cell=3.72
for index,i in enumerate(ids):
    slug=slugs[i-1]
    B.ops.object.select_all(action='DESELECT')
    if a.source:
        with B.data.libraries.load(str(src/slug/(slug+'.blend')),link=False) as (_,lib):
            lib.collections=[slug]
        scene.collection.children.link(lib.collections[0])
        objs=list(lib.collections[0].objects)
    else:
        f=src.parents[1]/'assets/props/styx_tomb'/slug/(slug+'.glb')
        B.ops.import_scene.gltf(filepath=str(f))
        objs=list(B.context.selected_objects)
    B.context.view_layer.update()
    root=next(o for o in objs if not o.parent)
    xy=[(p.x,p.y*sin+p.z*cos) for o in objs if o.type=='MESH' for v in o.data.vertices for p in [yaw@(o.matrix_world@v.co)]]
    x,y=zip(*xy)
    scale=1 if a.source else cell*.84/max(max(x)-min(x),max(y)-min(y))
    root.scale*=scale
    root.rotation_mode='XYZ'
    root.rotation_euler.rotate(yaw)
    left=(index%cols-(cols-1)/2)*cell
    up=((rows-1)/2-index//cols)*cell
    root.location=(left-scale*(max(x)+min(x))*.5,(up-scale*(max(y)+min(y))*.5)/sin,0)
studio=B.data.collections.new('Studio')
scene.collection.children.link(studio)
def place(data,p):
    o=B.data.objects.new(data.name,data)
    studio.objects.link(o)
    o.location=p
    o.rotation_euler=(-V(p)).to_track_quat('-Z','Y').to_euler()
    return o
camera=B.data.cameras.new('Styx')
camera.type='ORTHO'
camera.ortho_scale=cell*max(cols,rows)
scene.camera=place(camera,(0,-53*cos,53*sin))
for name,pos,power,angle,tint in [
        ('Ivory',(-5,-5,9),2.63,.58,(1,.87,.73)),('Rim',(-4,6,4),3.2,.4,(.6,.68,1)),
        ('Amber',(6,-3,4),.95,.7,(1,.75,.55)),('Cool edge',(5,8,2),2.75,.38,(.89,.83,1))]:
    light=B.data.lights.new(name,'SUN')
    light.energy=power
    light.angle=angle
    light.color=tint
    place(light,pos)
if a.elevation>15:
    mesh=B.data.meshes.new('Indigo')
    mesh.from_pydata([(-70,-70,0),(70,-70,0),(70,70,0),(-70,70,0)],[],[(0,1,2,3)])
    floor=place(mesh,(0,0,-.002))
    floor.rotation_euler=(0,0,0)
    mat=B.data.materials.new('Indigo')
    mat.use_nodes=True
    bsdf=next(n for n in mat.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
    bsdf.inputs['Base Color'].default_value=(.012,.013,.039,1)
    bsdf.inputs['Roughness'].default_value=.97
    bsdf.inputs['Specular IOR Level'].default_value=.02
    mesh.materials.append(mat)
else:
    scene.render.film_transparent=True
B.ops.object.select_all(action='DESELECT')
if a.source:
    for area in B.context.screen.areas:
        if area.type=='VIEW_3D':
            s=area.spaces.active
            s.region_3d.view_perspective='CAMERA'
            s.overlay.show_overlays=False
            s.shading.type='SOLID'
            s.shading.color_type='VERTEX'
            s.shading.show_specular_highlight=False
    B.ops.wm.save_as_mainfile(filepath=str(Path(a.output).resolve()),compress=True)
else:
    scene.render.filepath=str(Path(a.output).resolve())
    B.ops.render.render(write_still=True)
