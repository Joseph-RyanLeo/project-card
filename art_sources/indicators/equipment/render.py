"""在独立进程读回 GLB，导出棋盘图集或品级预览。"""
from pathlib import Path
from math import sin, cos, radians
import argparse
import sys
import tempfile
import bpy
import bmesh
import numpy as np
from mathutils import Vector as V

sys.path.insert(0, str(Path(__file__).resolve().parent))
from model import OUT, MODELS, PALETTE, FINISHES, linear, BLUE, BOARD_ANGLE

EDGE = 120  # 单格为棋盘 30×30 占位的四倍
BORDER = 4  # 隔离相邻图格，避免降采样串色
SCALE = 2  # 每条边双倍采样，按覆盖率积分


def place(data, pos):
    obj = bpy.data.objects.new(data.name, data)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = pos
    obj.rotation_euler = (-V(pos)).to_track_quat("-Z", "Y").to_euler()
    return obj


def finish(obj, index):
    # 取 GLB 实际顶点色和表面名。五种粗糙度、金属度与底座色同 Godot 使用同一份表。
    shade = obj.data.color_attributes.active_color
    attr = obj.data.color_attributes.new(name="Studio", type="FLOAT_COLOR", domain="CORNER")
    for slot, mat in enumerate(obj.data.materials):
        base = mat.name.startswith("FactionBase")
        spec = FINISHES[index]
        colour = V((1.,)*3 if base else linear(spec["color"]))
        nodes = mat.node_tree.nodes
        shader = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
        vertex = nodes.new("ShaderNodeVertexColor")
        vertex.layer_name = attr.name
        mat.node_tree.links.new(vertex.outputs[0], shader.inputs["Base Color"])
        if base: shader.inputs["Specular IOR Level"].default_value = .05
        shader.inputs["Metallic"].default_value = 0 if base else spec["metallic"]
        shader.inputs["Roughness"].default_value = .49 if base else spec["roughness"]
        for face in obj.data.polygons:
            if face.material_index != slot:
                continue
            for i in face.loop_indices:
                v = shade.data[i if shade.domain=="CORNER" else obj.data.loops[i].vertex_index].color
                rgb = colour.copy()
                if not base and spec["name"]=="Diamond":
                    # 对应 equipment_finish.gdshader 的连续冰蓝、冷白与粉色折光。
                    w = v[3]
                    rgb = colour.lerp(V((.12,.42,1.28)), max(0.,1.-w/.46)*.90)
                    rgb = rgb.lerp(V((1.06,1.13,1.25)), max(0.,1.-abs(w-.68)/.20))
                    rgb = rgb.lerp(V((1.31,.67,1.16)), max(0.,(w-.76)/.24))
                attr.data[i].color = (*(rgb*v[0]), 1.)
        if base:
            # 让镜面反射只取中性天光，避免蓝底把装备背光面染成蓝色。
            ray = nodes.new("ShaderNodeLightPath")
            mix = nodes.new("ShaderNodeMixRGB")
            mix.inputs[1].default_value = (.105,.113,.14,1.)
            mat.node_tree.links.new(ray.outputs["Is Camera Ray"],mix.inputs[0])
            paint = nodes.new("ShaderNodeMixRGB")
            paint.blend_type = "MULTIPLY"
            paint.inputs[0].default_value = 1
            paint.inputs[2].default_value = (*linear(BLUE),1.)
            mat.node_tree.links.new(vertex.outputs[0],paint.inputs[1])
            mat.node_tree.links.new(paint.outputs[0],mix.inputs[2])
            mat.node_tree.links.new(mix.outputs[0],shader.inputs["Base Color"])
            tint = paint.inputs[2]
    return tint


def section(obj, offset):
    """只剖开导入的检验副本。材质接缝按位置焊接，切口必须是一条完整边界。"""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=1e-7)
    assert all(e.is_manifold for e in bm.edges)
    normal = obj.matrix_world.to_3x3().transposed() @ V((0,1,0))
    plane = obj.matrix_world.inverted() @ V((0,offset*.001,0))
    bmesh.ops.bisect_plane(bm, geom=list(bm.verts)+list(bm.edges)+list(bm.faces),
                           plane_co=plane, plane_no=normal, clear_inner=True, dist=1e-8)
    boundary = [e for e in bm.edges if e.is_boundary]
    cap, = bmesh.ops.holes_fill(bm, edges=boundary)["faces"]
    mat = bpy.data.materials.new("Cut")
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (.78,.52,.27,1.)
    bsdf.inputs["Roughness"].default_value = .72
    cap.material_index = len(obj.data.materials)
    obj.data.materials.append(mat)
    cap.smooth = False
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()


def render(names, sheet, index, angle, yaw, pixels, samples, cut=None):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.render.film_transparent = not sheet
    scene.render.image_settings.color_mode = "RGBA"
    scene.cycles.samples = samples
    scene.cycles.max_bounces = 3
    scene.cycles.use_denoising = True
    scene.render.dither_intensity = 0.0
    if not sheet:
        scene.cycles.filter_width = 1.5
        scene.cycles.use_adaptive_sampling = False
    scene.cycles.seed = 43
    scene.view_settings.view_transform = "Khronos PBR Neutral"
    scene.world = bpy.data.worlds.new("Skylight")
    scene.world.color = (.20, .21, .28)
    elevation = radians(angle)
    s, c = sin(elevation), cos(elevation)
    columns = min(3, len(names))
    rows = (len(names)+columns-1)//columns
    step = .370 if sheet else .309
    scene.render.resolution_x = pixels*columns
    scene.render.resolution_y = pixels*rows if cut is None else int(pixels*.52)
    scene.render.resolution_percentage = 100
    for j, name in enumerate(names):
        bpy.ops.import_scene.gltf(filepath=str(OUT/(name+".glb")))
        objs = bpy.context.selected_objects
        root = next(o for o in objs if not o.parent)
        root.rotation_mode = "XYZ"
        root.rotation_euler.z = radians(yaw)
        bpy.context.view_layer.update()
        mesh = next(o for o in objs if o.type=="MESH")
        base_tint = finish(mesh, index)
        if cut is not None:
            section(mesh,cut)
        pts = [mesh.matrix_world @ v.co for v in mesh.data.vertices]
        assert abs(min(p.z for p in pts)) < .00001
        projected = [s*p.y+c*p.z for p in pts]
        centre = (min(projected)+max(projected))*.5
        print(name, "projected cm", round(100*(max(projected)-min(projected)), 2),
              "height", round(100*max(p.z for p in pts), 2))
        if not sheet:
            assert max(projected)-min(projected) < step and max(abs(p.x) for p in pts) < step/2
        root.location = ((j%columns-(columns-1)/2)*step, (((rows-1)/2-j//columns)*step-centre)/s, 0)
    cam = bpy.data.cameras.new("Tabletop")
    cam.type = "ORTHO"
    cam.ortho_scale = step*columns
    scene.camera = place(cam, (0, -4*c, 4*s))
    scene.camera.rotation_euler = (radians(90-angle), 0, 0)
    for label, pos, power, width, height, colour in [
        ("Silk", (-2.55,2.65,4.35), 490, 4.4, 5.6, (1, .966, .91)),
        ("Strip", (2.95,1.05,.66), 59, .8, 2.8, (.87, .90, 1)),
        ("Rim", (-2.65,-3.1,.23), 125, 2.51, 1.3, (.835, .89, 1)),
        ("Blade", (-2.55,2.72,.27), 156, 2.1, 1.1, (.98,.99,1)),
        ("Fill", (2.15,-3.25,1.80), 130, 3.7, 3.1, (1, .88, .81)),
        ("Reflector", (2.7,-1.9,3.7), 109, 3.8, 4.2, (1, .98, .96)),
    ]:
        data = bpy.data.lights.new(label, "AREA")
        data.energy, data.shape = power, "RECTANGLE"
        data.size, data.size_y = width, height
        data.color = colour
        light = place(data, pos)
        if label == "Fill": light.visible_glossy = False
        if label == "Reflector": light.visible_diffuse = False
    if sheet and s > 0:
        bpy.ops.mesh.primitive_plane_add(size=15, location=(0, 0, -.0004))
        mat = bpy.data.materials.new("Ink")
        mat.use_nodes = True
        shader = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        shader.inputs["Base Color"].default_value = (.009, .014, .036, 1)
        shader.inputs["Specular IOR Level"].default_value = .018
        shader.inputs["Roughness"].default_value = .87
        bpy.context.object.data.materials.append(mat)
    if sheet:
        scene.render.filepath = str(Path(sheet).resolve())
        bpy.ops.render.render(write_still=True)
    else:
        return render_column(scene, base_tint)


def render_column(scene, base_tint):
    """逐阵营使用真实底色渲染。在线性预乘空间缩图，保留边缘覆盖率和所有材质。"""
    scene.render.image_settings.file_format = "OPEN_EXR"
    size = EDGE*SCALE
    cells = []
    with tempfile.TemporaryDirectory() as folder:
        scene.render.filepath = str(Path(folder)/"finish.exr")
        # Blender 图像缓冲的首行在下方。
        for code in reversed(PALETTE["bases"]):
            base_tint.default_value = (*linear(code),1.)
            bpy.ops.render.render(write_still=True)
            image = bpy.data.images.load(scene.render.filepath, check_existing=False)
            rgba = np.empty((size,size,4),np.float32)
            image.pixels.foreach_get(rgba.ravel())
            bpy.data.images.remove(image)
            tile = rgba.reshape(EDGE,SCALE,EDGE,SCALE,4).mean(axis=(1,3))
            cells.append(np.pad(tile, ((BORDER,BORDER),(BORDER,BORDER),(0,0))))
    return np.concatenate(cells,axis=0)


def atlas(name, samples):
    columns = [render([name],None,i,BOARD_ANGLE,0,EDGE*SCALE,samples) for i in range(len(FINISHES))]
    rgba = np.concatenate(columns,axis=1)
    out = bpy.data.images.new(name,width=rgba.shape[1],height=rgba.shape[0],alpha=True,float_buffer=True)
    out.alpha_mode = "PREMUL"
    out.pixels.foreach_set(rgba.ravel())
    scene = bpy.context.scene
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_depth = "8"
    out.save_render(str(OUT/(name+".png")),scene=scene)
    bpy.data.images.remove(out)


parser = argparse.ArgumentParser()
parser.add_argument("names", nargs="*", choices=tuple(MODELS))
parser.add_argument("--sheet")
parser.add_argument("--finish", choices=[m["name"] for m in FINISHES], default="Gold")
parser.add_argument("--angle", type=float, default=BOARD_ANGLE)
parser.add_argument("--yaw", type=float, default=0)
parser.add_argument("--cut", type=float, help="单件检验图的纵向切面偏移，单位毫米")
parser.add_argument("--pixels", type=int, default=512)
parser.add_argument("--samples", type=int)
args = parser.parse_args(sys.argv[sys.argv.index("--")+1:])
if args.sheet:
    if args.cut is not None and len(args.names)!=1:
        parser.error("剖面检验一次只选一枚硬币")
    index = next(i for i,m in enumerate(FINISHES) if m["name"]==args.finish)
    render(args.names or list(MODELS), args.sheet, index, args.angle, args.yaw, args.pixels, args.samples or 30, args.cut)
else:
    if args.cut is not None:
        parser.error("剖面只用于 --sheet 检验图")
    for name in args.names or MODELS:
        atlas(name, args.samples or 26)
