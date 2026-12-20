"""从交付的 GLB 回读，正交渲染透明贴图与斜视、顶视复核图。"""
import argparse
import sys
import tempfile
from math import sin, cos, radians
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

if not bpy.app.background or bpy.data.filepath:
    raise RuntimeError('请使用 Blender 后台工厂进程')

SRC = Path(__file__).resolve().parent
ASSETS = SRC.parents[2] / 'assets/props/indicators/spell'
NAMES = ['book', 'crystal', 'circle', 'seal', 'flame']
EDGE = 42
SCALE = 4  # 贴图使用四倍精度，控件仍按原设计尺寸绘制
GUTTER = 4  # 每边一逻辑像素的独立透明保护区，避免 mipmap 混入邻格
DENSITY = SCALE * 2  # 每个输出纹素覆盖 2×2 个摄影棚采样


def place(data, pos):
    ob = bpy.data.objects.new(data.name, data)
    bpy.context.scene.collection.objects.link(ob)
    ob.location = pos
    ob.rotation_euler = (-Vector(pos)).to_track_quat('-Z', 'Y').to_euler()
    return ob


def studio(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if name:
        bpy.ops.import_scene.gltf(filepath=str(ASSETS/(name+'.glb')))
    bpy.context.view_layer.update()
    scene = bpy.context.scene
    scene.view_settings.view_transform = 'Standard'
    scene.world = bpy.data.worlds.new('Blue shadows')
    scene.world.color = (.33, .32, .48)
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = args.samples
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 3
    scene.cycles.sample_clamp_indirect = 3
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = 'PNG'
    scene.render.image_settings.color_mode = 'RGBA'
    scene.render.resolution_percentage = 100
    for title, pos, strength, angle, tint in [
        ('Window', (-5, -4, 8), 2.35, .50, (1, .90, .76)),
        ('Sky', (1, 7, 3.7), 3.06, .39, (.43, .71, 1)),
        ('Kick', (6, -1, 2), 1.18, .56, (1, .64, .34)),
    ]:
        light = bpy.data.lights.new(title, 'SUN')
        light.energy, light.angle, light.color = strength, angle, tint
        place(light, pos)
    camera = bpy.data.cameras.new('Ortho')
    camera.type = 'ORTHO'
    scene.camera = place(camera, (0, -4, 0))
    return [o.matrix_world@v.co for o in scene.objects if o.type == 'MESH' for v in o.data.vertices]


def view(verts, filename, angle, elevation, size, margin=1.07):
    scene = bpy.context.scene
    camera = scene.camera
    a, e = radians(angle), radians(elevation)
    look = Vector((sin(a)*cos(e), -cos(a)*cos(e), sin(e)))
    look_x = Vector((cos(a), sin(a), 0))
    look_y = look.cross(look_x)
    x = [v.dot(look_x) for v in verts]
    y = [v.dot(look_y) for v in verts]
    camera.location = look*4 + look_x*((max(x)+min(x))/2) + look_y*((max(y)+min(y))/2)
    camera.rotation_euler = (radians(90)-e, 0, a)
    camera.data.ortho_scale = max(max(x)-min(x), max(y)-min(y))*margin
    scene.render.resolution_x = scene.render.resolution_y = size
    scene.render.filepath = str(filename)
    bpy.ops.render.render(write_still=True)


def read(path):
    img = bpy.data.images.load(str(path))
    w, h = img.size[:]
    rgba = np.empty((h, w, 4), np.float32)
    img.pixels.foreach_get(rgba.reshape(-1))
    # Blender 5.3 的八位 PNG 像素已经是 sRGB。
    return rgba[::-1].copy()


def save(path, pixels):
    # 按 sRGB 写入，避免显示变换再套一次曲线。
    h, w, _ = pixels.shape
    img = bpy.data.images.new(path.stem, width=w, height=h, alpha=True)
    img.colorspace_settings.name = 'Non-Color'
    img.pixels.foreach_set(np.clip(pixels[::-1], 0, 1).astype(np.float32).flatten())
    img.filepath_raw = str(path)
    img.file_format = 'PNG'
    img.save()


def relief(label, vertices, z, bevel, color, metal=0.0, glow=0.0):
    """在正交摄影棚内挤出倒角浮雕。坐标以 15 × 17 的角牌左上角为原点。"""
    shape = bpy.data.curves.new(label, 'CURVE')
    shape.dimensions = '2D'
    shape.fill_mode = 'BOTH'
    shape.extrude = .001
    shape.bevel_depth = bevel * .01
    shape.bevel_resolution = 3
    line = shape.splines.new('POLY')
    line.points.add(len(vertices) - 1)
    for p, (x, y) in zip(line.points, vertices):
        p.co = ((x-7.5)*.01, (8.5-y)*.01, 0, 1)
    line.use_cyclic_u = True
    mat = bpy.data.materials.new(label)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    rgba = (*((v/255)**2.2 for v in bytes.fromhex(color)), 1.0)
    bsdf.inputs['Base Color'].default_value = rgba
    bsdf.inputs['Metallic'].default_value = metal
    bsdf.inputs['Roughness'].default_value = .38
    bsdf.inputs['Emission Color'].default_value = rgba
    bsdf.inputs['Emission Strength'].default_value = glow
    shape.materials.append(mat)
    obj = bpy.data.objects.new(label, shape)
    obj.location.z = z*.01
    bpy.context.scene.collection.objects.link(obj)


def activation_badge(column, path):
    # 原令牌铜边、深色珐琅和三种启动标记。单独拍摄，不写回原模或卡面角标。
    studio(None)

    def frame(inset, tip):
        a, b, c = inset, 15-inset, 17-inset
        return [(a+tip, a), (b-tip, a), (b, a+tip), (b, c-tip),
                (b-tip, c), (a+tip, c), (a, c-tip), (a, a+tip)]

    relief('Edge', frame(.48, 2.9), 0, .30, '32182b')
    relief('Brass rim', frame(1.12, 2.4), .31, .34, 'ee9e3f', .50, .14)
    relief('Enamel', frame(2.08, 1.9), .52, .20, '24142b', .15)

    def gold(points):
        relief('Gold sign', points, .81, .11, 'ffda75', .19, .40)

    if column == 0:
        gold([(8.2, 3.1), (11.2, 3.1), (8.1, 7.3), (12.1, 7.3),
              (5, 14), (6.95, 9.25), (3.05, 9.25)])
    elif column == 1:
        # 上拱和内圈共用圆心，转折处留出下方问号点。
        def arc(r, start, end):
            return [(7.5+r*cos(a), 6.5+r*.9*sin(a))
                    for a in np.linspace(radians(start), radians(end), 32)]
        gold(arc(3.83, -176, 41) + [(8.44, 9.89), (8.44, 10.62),
                                   (6.39, 10.62), (6.39, 9.08)] + arc(1.68, 35, -174))
        gold([(7.45+1.11*cos(a), 12.84+1.11*sin(a))
              for a in np.linspace(0, 2*np.pi, 24, endpoint=False)])
    else:
        gold([(3.19, 3.16), (11.81, 3.16), (11.81, 4.52), (11, 4.52),
              (10.84, 5.8), (8.42, 8.47), (10.84, 11.27), (11, 12.55),
              (11.81, 12.55), (11.81, 13.84), (3.19, 13.84), (3.19, 12.55),
              (4, 12.55), (4.16, 11.27), (6.58, 8.47), (4.16, 5.8),
              (4, 4.52), (3.19, 4.52)])
        relief('Glass', [(5.4, 4.57), (9.6, 4.57), (9.5, 5.34),
                         (7.5, 7.76), (5.5, 5.34)], 1.06, .04, '321c36')

    # 正射相机覆盖 17 × 17，左右各一设计像素是摄影棚留白。
    view([Vector((-.085, -.085, 0)), Vector((.085, .085, 0))],
         path, 0, 90, 17 * DENSITY, 1.0)
    return read(path)[:, DENSITY:-DENSITY]


def downsample(p, factor):
    """按覆盖率平均高精度实拍，保留轮廓的连续透明度。"""
    h, w, _ = p.shape
    rgba = p.copy()
    rgba[:, :, :3] *= rgba[:, :, 3:4]
    rgba = rgba.reshape(h//factor, factor, w//factor, factor, 4).mean(axis=(1, 3))
    rgba[:, :, :3] /= np.maximum(rgba[:, :, 3:4], .0001)
    return rgba


def combine(model, badge):
    # 合成仍在每轴八倍精度下完成，投影另由游戏内统一材质计算。
    base = model.copy()
    h, w, _ = badge.shape
    corner = base[:h, :w]
    a = badge[:, :, 3:4]
    b = corner[:, :, 3:4] * (1-a)
    corner[:, :, :3] = (badge[:, :, :3]*a + corner[:, :, :3]*b) / np.maximum(a+b, .0001)
    corner[:, :, 3:4] = a+b
    return downsample(base, DENSITY//SCALE)


def gallery(rows, path):
    # 斜视、顶视和三种启动图案。仅检查文件，不进入游戏。
    w, h = 1800, 832
    y, x = np.indices((h, w))
    sheet = np.ones((h, w, 4))
    shade = .38 + .62*np.exp(-((y-152)**2/116000 + ((x%360)-180)**2/35100))
    sheet[:, :, :3] = shade[:, :, None]*np.array([.17, .17, .26])
    def place(image, center, top):
        height, width, _ = image.shape
        left = center-width//2
        dst = sheet[top:top+height, left:left+width, :3]
        dst[:] += image[:, :, 3:4]*(image[:, :, :3]-dst)
    for j, (hero, top, icons) in enumerate(rows):
        middle = 180+j*360
        place(hero, middle, 12)
        place(top, middle, 368)
        sheet[661:663, middle-129:middle+129, :3] = [.53, .35, .21]
        for k, tile in enumerate(icons):
            place(downsample(tile, 2), middle+104*(k-1), 704)
    save(path, sheet)


def headers():
    # 保留 42 × 43 设计尺寸和下方一行投影空间。
    with tempfile.TemporaryDirectory() as folder:
        review = []
        for name in ['instant', 'conditional', 'prepared']:
            verts = studio(name)
            path = Path(folder)/(name+'.png')
            view(verts, path, 0, 77, EDGE*DENSITY, 1.007)
            tile = downsample(read(path), DENSITY//SCALE)
            tile = np.pad(tile, ((0, SCALE), (0, 0), (0, 0)))
            save(ASSETS/('header_'+name+'.png'), tile)
            if args.review:
                view(verts, path, -21, 41, 360)
                hero = read(path)
                view(verts, path, 0, 90, 286)
                review.append((hero, read(path), tile))
        if args.review:
            sheet = np.empty((896, 1200, 4))
            sheet[:] = [.113,.102,.172,1]
            for i, (hero, top, tile) in enumerate(review):
                mid = i*400 + 200
                for a, y in [(hero,4), (top,364), (tile,690)]:
                    left = mid-a.shape[1]//2
                    dest = sheet[y:y+a.shape[0],left:left+a.shape[1],:3]
                    dest[:] += a[:,:,3:]*(a[:,:,:3]-dest)
                sheet[667:669,mid-132:mid+132,:3] = [.53,.35,.21]
            save(SRC/'headers.png', sheet)


def render():
    atlas, overview = [], []
    with tempfile.TemporaryDirectory() as folder:
        folder = Path(folder)
        badges = [activation_badge(i, folder/f'badge-{i}.png') for i in range(3)]
        for name in NAMES:
            verts = studio(name)
            path = folder/(name+'.png')
            view(verts, path, 0, 52, EDGE*DENSITY, 1.048)
            base = read(path)
            icons = [combine(base, badge) for badge in badges]
            padded = [np.pad(icon, ((GUTTER, GUTTER), (GUTTER, GUTTER), (0, 0))) for icon in icons]
            atlas.append(np.concatenate(padded, axis=1))
            if args.review:
                hero = folder/(name+'-angle.png')
                top = folder/(name+'-top.png')
                view(verts, hero, -26, 34, 338)
                view(verts, top, 0, 90, 266)
                overview.append((read(hero), read(top), icons))
        save(ASSETS/'tokens.png', np.concatenate(atlas, axis=0))
        if args.review:
            gallery(overview, SRC/'preview.png')


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--samples', type=int, default=32)
    parser.add_argument('--review', action='store_true')
    parser.add_argument('--headers', action='store_true', help='只渲染准备栏的三个分类标识')
    args = parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    headers() if args.headers else render()

