"""回读独立 GLB，按棋盘逻辑尺寸的四倍正交渲染透明贴图。"""
import argparse
import sys
from math import radians
from pathlib import Path

import bpy
from mathutils import Euler, Vector

assert bpy.app.background and "--factory-startup" in sys.argv
SOURCE = Path(__file__).resolve().parent
DEST = SOURCE.parents[2] / "assets/props/indicators/other"
BOARD_SCALE = 4  # 边长相对棋盘逻辑尺寸的采样倍率，检视和拖动共用原图
# 逻辑宽、高、方位角和俯角。四种原画次序沿用存档中的 visual_variant。
POSE = {
    **{key: (44, 49, 0, 80) for key in ("sentry", "sentry_2", "sentry_3", "sentry_4")},
    "sun": (43, 47, 0, 64), "moon": (26, 30, 0, 60), "star": (31, 36, 0, 64),
    "cleanup": (30, 32, 8, 64), "mercenary": (30, 32, -7, 64), "supplies": (30, 32, 6, 64)
}


def lamp(name, pos, power, size, color):
    data = bpy.data.lights.new(name, 'AREA')
    data.energy = power
    data.shape = 'DISK'
    data.size = size
    data.color = color
    obj = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = pos
    obj.rotation_euler = (Vector((0, 0, .18))-obj.location).to_track_quat('-Z', 'Y').to_euler()


def setup(key):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(DEST / (key + ".glb")))
    scene = bpy.context.scene
    scene.world = bpy.data.worlds.new("Fill")
    scene.world.color = (.39, .405, .51)
    scene.render.engine = "CYCLES"
    scene.render.film_transparent = True
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = 'PNG'
    scene.render.image_settings.color_mode = 'RGBA'
    scene.cycles.use_denoising = False
    scene.cycles.max_bounces = 4
    scene.cycles.use_adaptive_sampling = False
    scene.view_settings.view_transform = 'Khronos PBR Neutral'
    lamp("Softbox", (-.54, -.77, 1.12), 17.5, .63, (1, .9, .82))
    lamp("Sky", (.67, -.6, .71), 6, .58, (.7, .84, 1))
    lamp("Rim", (.6, .45, .85), 21, .39, (1, .83, .58))
    lamp("Bounce", (-.48, .21, .33), 3, .35, (.47, .77, 1))
    if key.startswith("sentry") or key in ("sun", "moon", "star"):
        # 主光从左上掠过盔脊和宝石，另一侧保留冷色反光，复核与棋盘共用。
        scene.world.color = (.22, .26, .36)
        for light, pos, energy, size in (
            ("Softbox", (-.74, .4, 1.47), 22, .65), ("Rim", (.52, .47, 1.1), 6, .59),
            ("Sky", (.73, -.75, .96), 7, .66), ("Bounce", (-.47, -.83, .83), 8.4, .8)):
            obj = scene.objects[light]
            obj.location = pos
            obj.rotation_euler = (Vector((0, 0, .26))-obj.location).to_track_quat('-Z', 'Y').to_euler()
            obj.data.energy, obj.data.size = energy, size
        if key in ("moon", "sun", "star"):
            lamp("Facet reflection", (-.65, .89, .41), 9.5, .39, (1, .97, .93))
        else:
            lamp("Portrait fill", (-.29, -1.21, .71), 7, .83, (1, .8, .7))
        scene.render.dither_intensity = 0
    camera = bpy.data.objects.new('Orthographic', bpy.data.cameras.new('Orthographic'))
    scene.collection.objects.link(camera)
    scene.camera = camera
    camera.data.type = "ORTHO"
    return scene


def light_for_board(scene, name):
    # 保持棋盘取景与涂装。亚像素采样只影响显示，原落点遮罩独立保留。
    scene.cycles.pixel_filter_type = 'BLACKMAN_HARRIS'
    scene.cycles.filter_width = 1.4  # 以输出图像像素为单位，平滑斜线和卷轴细边
    scene.render.dither_intensity = 0.0
    scene.view_settings.look = 'High Contrast'
    scene.view_settings.exposure = -.33
    scene.world.color = (.25, .27, .37)
    if name.startswith("sentry") or name in ("sun", "moon", "star"):
        scene.view_settings.exposure = -.11
        return
    bpy.data.lights["Softbox"].size = .30
    bpy.data.lights["Sky"].energy = 4
    bpy.data.lights["Bounce"].energy = 2
    # 印蜡与卷边只有一两个像素。让明边和凹槽在同一像素里仍能分出层次。
    gain = {
        "edge": 1.45, "glint": 1.6, "ivory": 1.65, "bronze": .53, "amber": .78,
        "cocoa": .60, "blue steel": .69, "steel": .62, "navy": .54, "deckle": .46,
        "paper": .84, "pine": .37, "seal": .38, "jade": .59, "parchment": .70,
    }
    for mat in bpy.data.materials:
        if mat.name not in gain or not mat.node_tree:
            continue
        shader = next(n for n in mat.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
        paint = shader.inputs['Base Color']
        rgba = paint.default_value[:]
        paint.default_value = (*(c * gain[mat.name] for c in rgba[:3]), rgba[3])
        if mat.name in ("edge", "ivory", "glint"):
            shader.inputs['Emission Color'].default_value = rgba
            shader.inputs['Emission Strength'].default_value = .46


def shoot(scene, pose, path, density, samples):
    w, h, az, el = pose
    cam = scene.camera
    # 显式给出相机转角，避免正俯视时视线与世界竖轴重合造成画面翻转。
    cam.rotation_euler = Euler((radians(90 - el), 0, radians(az)))
    rot = cam.rotation_euler.to_quaternion()
    view = rot.inverted().to_matrix().to_4x4()
    verts = [view @ ob.matrix_world @ v.co for ob in scene.objects if ob.type == 'MESH' for v in ob.data.vertices]
    lo = Vector(tuple(min(v[i] for v in verts) for i in range(3)))
    hi = Vector(tuple(max(v[i] for v in verts) for i in range(3)))
    cam.location = rot @ ((hi+lo)/2 + Vector((0, 0, 2)))
    cam.data.ortho_scale = max((hi.x-lo.x)/w, (hi.y-lo.y)/h)*max(w, h)*1.016
    scene.render.resolution_x, scene.render.resolution_y = w*density, h*density
    scene.render.filepath = str(path)
    scene.cycles.samples = samples
    bpy.ops.render.render(write_still=True)
    print("RENDER", path)


parser = argparse.ArgumentParser()
parser.add_argument("names", nargs="*")
parser.add_argument("--review", type=Path, help="输出高分辨率复核图的目录")
parser.add_argument("--angles", action="store_true", help="加拍背面、顶底和相对斜角")
parser.add_argument("--draft", action="store_true", help="快速打样，只输出复核图")
parser.add_argument("--review-only", action="store_true", help="以正式质量复核模型，不写入游戏贴图")
args = parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
if (args.draft or args.review_only) and not args.review:
    parser.error("请用 --review 指定打样或复核目录")
if args.review:
    args.review.mkdir(parents=True, exist_ok=True)
for name in args.names or POSE:
    scene = setup(name)
    if args.review:
        shoot(scene, POSE[name], args.review / (name+".png"), 12, 9 if args.draft else 60)
        if args.angles:
            for label, az, el in (("front", 0, 2), ("side", 90, 2), ("rear", 180, 2), ("top", 0, 90),
                                  ("under", 0, -90), ("left", 33, 16), ("right", -147, 26)):
                shoot(scene, (36, 36, az, el), args.review / (name+"_"+label+".png"), 9 if args.draft else 14, 5 if args.draft else 36)
    if not args.draft and not args.review_only:
        light_for_board(scene, name)
        shoot(scene, POSE[name], DEST / (name+".png"), BOARD_SCALE, 192)

