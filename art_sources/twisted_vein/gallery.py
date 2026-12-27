"""在后台从源分件组装总场景，或回读 GLB 排图、检查多视角剪影。"""
import argparse
from math import sin, cos, radians
from pathlib import Path
import sys

import bpy
from mathutils import Vector as V, Matrix

here=Path(__file__).resolve().parent
sys.path.insert(0,str(here))
import vein_catalog as pack

assert bpy.app.background
parser=argparse.ArgumentParser()
parser.add_argument('--source',action='store_true')
parser.add_argument('--draft',action='store_true')
parser.add_argument('--view',choices=['front','left','right','back','top','under','board','reference'])
parser.add_argument('--out',type=Path)
parser.add_argument('--columns',type=int)
parser.add_argument('ids',nargs='*',type=int)
args=parser.parse_args(sys.argv[sys.argv.index('--')+1:])
ids=args.ids or list(range(25,34) if args.view=='reference' else range(1,len(pack.items)+1))
proof=bool(args.view or args.ids)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
scene=bpy.context.scene
scene.render.engine='CYCLES'
scene.cycles.samples=4 if args.draft else (16 if proof else 8)
scene.cycles.max_bounces=3
scene.cycles.use_denoising=True
scene.view_settings.view_transform='Standard'
scene.world=bpy.data.worlds.new('Twilight')
scene.world.color=(.32,.37,.56)
studio=bpy.data.collections.new('Studio')
scene.collection.children.link(studio)


def place(data,p):
    obj=bpy.data.objects.new(data.name,data)
    studio.objects.link(obj)
    obj.location=p
    obj.rotation_euler=(-V(p)).to_track_quat('-Z','Y').to_euler()
    return obj


def load(i):
    slug=pack.code(i)
    if args.source:
        with bpy.data.libraries.load(str(here/slug/(slug+'.blend')),link=False) as (_,dst):
            dst.collections=[slug]
        col=dst.collections[0]
        scene.collection.children.link(col)
        members=list(col.objects)
        # 各源场景共用同一套漆面，合并时避免 Blender 自动添加的编号后缀。
        for obj in members:
            for slot in obj.material_slots:
                canonical=slot.material.name.split('.')[0]
                if canonical in bpy.data.materials:
                    slot.material=bpy.data.materials[canonical]
    else:
        bpy.ops.import_scene.gltf(filepath=str(pack.out/slug/(slug+'.glb')))
        members=list(bpy.context.selected_objects)
    bpy.context.view_layer.update()
    root=next(o for o in members if o.parent is None)
    points=[o.matrix_world@v.co for o in members if o.type=='MESH' for v in o.data.vertices]
    return root,points


# 相机下俯，图鉴保留各件真实尺寸。单独核图时按格子缩放，不保存到源场景。
assert not (proof and args.source)
angles={'left':(48,28),'right':(-134,32),'top':(0,89),'under':(0,-89),
        'back':(180,23),'board':(0,66),'front':(0,12),'reference':(0,43)}
yaw,pitch=angles.get(args.view,(0,30))
elev=radians(pitch)
turn=Matrix.Rotation(radians(yaw),3,'Z')
if proof:
    columns=args.columns or (3 if args.view=='reference' else min(5,len(ids)))
    step=3.8 if args.view=='reference' else 3.15
    width=columns*step
    height=3*((len(ids)+columns-1)//columns)
else:
    width=15.8
    height=18.25
    # 旧件以既有登记顺序排布。新增两排按实际宽度留白。
    layout={}
    y=.22
    for row,tall in [([1,2,3,4],3.99),([5,6,7,8,9,10,11,12],2.47),
                     ([13,14,15,16,17],2.03),([18,19,20,21,22,23,24],2.72),
                     ([25,26,27,28],3.86),([29,30,31,32,33,34],2.8)]:
        gap=(width-sum(pack.items[i-1][4]*.01 for i in row))/(len(row)+1)
        x=gap
        for i in row:
            w=pack.items[i-1][4]*.01
            layout[i]=(x+w/2,y+tall/2-(.18 if i==10 else 0))
            x+=w+gap
        y+=tall

for j,i in enumerate(ids):
    obj,points=load(i)
    obj.rotation_mode='XYZ'
    obj.rotation_euler=turn.to_euler()
    points=[turn@p for p in points]
    sx=[p.x for p in points]
    sy=[p.z*cos(elev)+p.y*sin(elev) for p in points]
    if proof:
        x,y=((j%columns+.5)*step,(j//columns+.5)*3)
        scale=min((step-.27)/(max(sx)-min(sx)),2.76/(max(sy)-min(sy)))
        obj.scale*=scale
    else:
        x,y=layout[i]
        scale=1
    obj.location=(x-width/2-scale*(min(sx)+max(sx))*.5,
                  (height/2-y-scale*(min(sy)+max(sy))*.5)/sin(elev),0)

camera=bpy.data.cameras.new('Catalogue')
camera.type='ORTHO'
camera.sensor_fit='HORIZONTAL'
camera.ortho_scale=width+(0 if proof else .32)
scene.camera=place(camera,(0,-60*cos(elev),60*sin(elev)))
for name,pos,power,angle,tint in [('Skylight',(-6,-4,9),2.3,.54,(1,.92,.86)),
        ('Blue rim',(-3,8,4.7),4.8,.31,(.39,.68,1)),
        ('Honey',(6,-3,4),1.08,.74,(1,.74,.59)),
        ('Edge',(4,7,2),2.4,.27,(.95,.82,.72))]:
    light=bpy.data.lights.new(name,'SUN')
    light.energy=power
    light.angle=angle
    light.color=tint
    place(light,pos)
if pitch<0:
    camera_bounce=bpy.data.lights.new('Underside fill','SUN')
    camera_bounce.energy=1.8
    place(camera_bounce,(-2,-2,-6))
if pitch>0:
    mesh=bpy.data.meshes.new('Backdrop')
    mesh.from_pydata([(-48,-48,0),(48,-48,0),(48,48,0),(-48,48,0)],[],[(0,1,2,3)])
    floor=place(mesh,(0,0,-.004))
    floor.rotation_euler=(0,0,0)
    mat=bpy.data.materials.new('Midnight')
    mat.use_nodes=True
    shader=next(n for n in mat.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
    shader.inputs['Base Color'].default_value=(.003,.004,.035,1)
    shader.inputs['Roughness'].default_value=1
    shader.inputs['Specular IOR Level'].default_value=.002
    mesh.materials.append(mat)

scene.render.resolution_x=(min(columns*364,1750) if proof else 1600) if args.draft else (2560 if proof else 2240)
scene.render.resolution_y=round(scene.render.resolution_x*height/width)
scene.render.resolution_percentage=100
bpy.ops.object.select_all(action='DESELECT')
if args.source:
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            a=area.spaces.active
            a.region_3d.view_perspective='CAMERA'
            a.region_3d.view_camera_zoom=-10
            a.overlay.show_overlays=False
            a.shading.type='SOLID'
            a.shading.color_type='VERTEX'
            a.shading.show_specular_highlight=False
    bpy.ops.wm.save_as_mainfile(filepath=str(here/'TwistedVein.blend'),compress=True)
else:
    scene.render.filepath=str((args.out or here/'TwistedVein.png').resolve())
    bpy.ops.render.render(write_still=True)
