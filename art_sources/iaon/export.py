"""Run on the supplied 伊奥恩.blend in background mode. Leave the original untouched."""
from pathlib import Path
import bpy
from mathutils import Matrix, Vector
dst=Path(__file__).resolve().parents[2]/'assets/heroes/iaon'
hero=bpy.context.scene.objects['node_0']
bpy.ops.object.select_all(action='DESELECT')
hero.select_set(True)
bpy.context.view_layer.objects.active=hero
hero.name='Iaon'
hero.data.transform(hero.matrix_world)
hero.matrix_world=Matrix.Identity(4)
base=[v.co.copy() for v in hero.data.vertices if v.co.z<.04]
center=Vector(tuple((min(p[i] for p in base)+max(p[i] for p in base))/2 for i in range(2))+(0,))
print('base',center,len(base),flush=True)
hero.data.transform(Matrix.Scale(1.83,4) @ Matrix.Translation(-center))
dec=hero.modifiers.new('Tabletop','DECIMATE')
dec.ratio=.075
bpy.ops.object.modifier_apply(modifier=dec.name)
for node in hero.active_material.node_tree.nodes:
    if node.type=='TEX_IMAGE':
        img=node.image
        img.scale(1024,1024)
        img.file_format='PNG'
        img.pack()
bpy.ops.export_scene.gltf(filepath=str(dst/'iaon.glb'),use_selection=True,export_format='GLB',export_image_format='AUTO',export_tangents=True,export_animations=False)
