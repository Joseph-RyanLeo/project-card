"""回读 GLB，按图 8、9 的格位出图。每件只在摄影棚中统一调整展示比例。"""
import argparse
import sys
from math import cos, sin, radians
from pathlib import Path
import bpy
from mathutils import Vector as V

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import plant_catalog as pack


def place(data, p):
    o = bpy.data.objects.new(data.name, data)
    scene.collection.objects.link(o)
    o.location = p
    o.rotation_euler = (-V(p)).to_track_quat("-Z", "Y").to_euler()
    return o


def studio():
    scene.view_settings.view_transform = "Standard"
    scene.world = bpy.data.worlds.new("Dusk")
    scene.world.color = (.40, .45, .65)
    scene.render.engine = "CYCLES"
    scene.cycles.samples = args.samples
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 3
    scene.render.resolution_x = args.res
    scene.render.resolution_y = args.res if args.only else round(args.res*2/3)
    scene.render.resolution_percentage = 100
    for name, p, energy, angle, color in [
        ("Key", (-6, -8, 8), 2.32, .49, (1, .95, .88)),
        ("Bounce", (1, -8, .8), .54, 1.2, (1, .91, .84)),
        ("Softbox", (5, -2, 6), .78, .95, (.89, .90, 1)),
        ("Cool back", (-3, 7, 4), 4.12, .44, (.49, .78, 1)),
        ("Rim", (4, 8, 1), 2.54, .33, (1, .79, .75)),
    ]:
        light = bpy.data.lights.new(name, "SUN")
        light.energy, light.angle, light.color = energy, angle, color
        place(light, p)
    if args.elevation > 0:
        bpy.ops.mesh.primitive_plane_add(size=160, location=(0, 0, -.002))
        mat = bpy.data.materials.new("Midnight")
        mat.use_nodes = True
        shader = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        shader.inputs["Base Color"].default_value = (.0075, .012, .036, 1)
        shader.inputs["Roughness"].default_value = 1
        shader.inputs["Specular IOR Level"].default_value = .03
        bpy.context.object.data.materials.append(mat)
    cam = bpy.data.cameras.new("Grid")
    cam.type = "ORTHO"
    cam.ortho_scale = 5.12 if args.only else 15.36
    scene.camera = place(cam, (0, -45*cos(a), 45*sin(a)))


def display(i):
    slug = pack.code(i)
    bpy.ops.import_scene.gltf(filepath=str(pack.out / slug / (slug + ".glb")))
    objs = list(bpy.context.selected_objects)
    root = next(o for o in objs if not o.parent)
    root.rotation_mode = "XYZ"
    root.rotation_euler.z += radians(args.yaw)
    bpy.context.view_layer.update()
    vertices = [o.matrix_world @ v.co for o in objs if o.type == "MESH" for v in o.data.vertices]
    u = [v.x for v in vertices]
    v = [p.z*cos(a) + p.y*sin(a) for p in vertices]
    _, _, x, y, w, _ = pack.reference[i-1]
    if args.only:
        x, y = 768, 512
    scale = min(w/pack.widths[i-1], (452 if args.only else 320)*.01/(max(v)-min(v)))
    root.scale *= scale
    root.location = ((x-768)*.01 - .5*(max(u)+min(u))*scale,
                     ((512-y)*.01 - .5*(max(v)+min(v))*scale)/sin(a), 0)


if __name__ == "__main__":
    if not bpy.app.background:
        raise RuntimeError("仅用于独立的后台进程")
    parser = argparse.ArgumentParser()
    parser.add_argument("output", type=Path)
    parser.add_argument("--only", type=int)
    parser.add_argument("--yaw", type=float, default=0)
    parser.add_argument("--elevation", type=float, default=18)
    parser.add_argument("--samples", type=int, default=16)
    parser.add_argument("--res", type=int, default=1536)
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:])
    a = radians(args.elevation)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    studio()
    for i in [args.only] if args.only else range(1, len(pack.items)+1):
        display(i)
    scene.render.filepath = str(args.output.resolve())
    bpy.ops.render.render(write_still=True)
