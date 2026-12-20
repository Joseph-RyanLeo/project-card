"""从导出的 GLB 回读渲染。无参数生成全部透明图和两张总览，指定文件名只生成相应透明图。"""
import sys
from argparse import ArgumentParser
from math import ceil, cos, radians, sin
from pathlib import Path

import bpy
from mathutils import Vector as V

if not bpy.app.background or '--factory-startup' not in sys.argv:
    raise RuntimeError('请用独立 Blender 工厂后台进程执行。')

SRC = Path(__file__).resolve().parent
OUT = SRC.parents[2] / 'assets/props/indicators/resource'
NAMES = ['crystal', 'gold', 'plant', 'chest', 'bones', 'ham', 'wood', 'stone', 'mushroom']
parser = ArgumentParser()
preview = parser.add_mutually_exclusive_group()
preview.add_argument('--draft', action='store_true', help='快速预览，不写入游戏目录')
preview.add_argument('--preview', action='store_true', help='只更新总览')
parser.add_argument('items', nargs='*')
args = parser.parse_args(sys.argv[sys.argv.index('--')+1:])
draft = args.draft
items = args.items or NAMES
if not set(items) <= set(NAMES) or (args.preview and args.items):
    parser.error('请指定有效的模型名。--preview 固定生成全套总览。')
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.view_settings.view_transform = 'Standard'
scene.world = bpy.data.worlds.new('Cool skylight')
scene.world.color = (.38, .43, .59)
scene.render.engine = 'CYCLES'
scene.cycles.samples = 6 if draft else 32
scene.cycles.max_bounces = 3
scene.cycles.use_denoising = True
scene.render.resolution_percentage = 100
scene.render.film_transparent = True
scene.render.image_settings.file_format = 'PNG'
scene.render.image_settings.color_mode = 'RGBA'
scene.render.image_settings.color_depth = '8'
scene.render.image_settings.compression = 55
scene.render.dither_intensity = 0


def place(data, p, target=(0, 0, 0)):
    o = bpy.data.objects.new(data.name, data)
    scene.collection.objects.link(o)
    o.location = p
    o.rotation_euler = (V(target)-V(p)).to_track_quat('-Z', 'Y').to_euler()
    return o


def render(path, width, height, scale):
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.camera.data.ortho_scale = scale
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


cam = bpy.data.cameras.new('Orthographic')
cam.type = 'ORTHO'
scene.camera = place(cam, (0, 0, 2))
scene.camera.rotation_euler = (0, 0, 0)
for name, pos, power, angle, tint in [
        ('Honey', (-5, 4, 8), 2.74, .54, (1, .89, .72)),
        ('Soft fill', (-4, -6, 3.1), 1.33, .80, (.88, .82, 1)),
        ('Rim', (3, 5, 2.8), 3.1, .38, (.53, .8, 1)),
        ('Apricot', (6, -2, 3), .68, .54, (1, .59, .37))]:
    light = bpy.data.lights.new(name, 'SUN')
    light.energy, light.angle, light.color = power, angle, tint
    place(light, pos)

sets = []
for name in items:
    bpy.ops.import_scene.gltf(filepath=str(OUT/(name+'.glb')))
    meshes = [o for o in bpy.context.selected_objects if o.type == 'MESH']
    roots = [o for o in bpy.context.selected_objects if not o.parent]
    base = next(o for o in roots if o.name.startswith('Base'))
    motif = next(o for o in roots if o.name.startswith('Motif'))
    assert len(roots) == 2 and abs(motif.location.z-.04) < 1e-6
    if not draft and not args.preview:
        base.hide_render = True
        render(OUT/(name+'.png'), 140, 128, .35)
    for o in meshes:
        o.hide_render = True
    sets.append((base, motif, meshes))

if draft or items == NAMES:
    scene.render.film_transparent = False
    scene.cycles.samples = 5 if draft else 14
    mesh = bpy.data.meshes.new('Felt')
    mesh.from_pydata([(-5, -5, 0), (5, -5, 0), (5, 5, 0), (-5, 5, 0)], [], [(0, 1, 2, 3)])
    floor = place(mesh, (0, 0, -.001))
    floor.rotation_euler = (0, 0, 0)
    mat = bpy.data.materials.new('Ink')
    if not mat.node_tree:
        mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    bsdf.inputs['Base Color'].default_value = (.015, .024, .043, 1)
    bsdf.inputs['Roughness'].default_value = .86
    mesh.materials.append(mat)
    columns = min(3, len(items))
    rows = ceil(len(items)/columns)
    res = 316 if draft else 464
    for view, elevation, spin in [('Oblique', 43, -.17), ('Top', 90, 0)]:
        angle = radians(elevation)
        for i, (base, motif, meshes) in enumerate(sets):
            for obj in meshes:
                obj.hide_render = False
            x = (i % columns-(columns-1)*.5)*.412
            y = ((rows-1)*.5-i//columns)*.37/sin(angle)
            base.location = (x, y, 0)
            motif.location = (x, y, .04)
            motif.rotation_euler.z = base.rotation_euler.z = spin
        scene.camera.location = (0, -4*cos(angle), .095+4*sin(angle))
        scene.camera.rotation_euler = (radians(90-elevation), 0, 0)
        filename = ('Draft' if draft else 'Resource') + view + '.png'
        render(SRC/filename, res*columns, round(res*rows*.91), .431*columns)

