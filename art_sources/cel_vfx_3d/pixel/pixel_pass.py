"""给原稿加上网点明暗数据和少量三维方粒。Blender 用 F12 渲染，Godot 配合 shaders/cel_ink.gdshader。
blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P pixel_pass.py -- 新目录
可选的第二、三个路径分别为原稿目录、cel-vfx-3d/scripts/cels.py。
追加 --battle 只生成实战潮刃，每格合并主刃、副笔和星芒，保留独立的三维方粒。
"""
import importlib.util
import math
from pathlib import Path
from random import Random
import sys

import bpy
from mathutils import Vector as V

if not bpy.app.background or "--factory-startup" not in sys.argv or bpy.data.filepath:
    raise RuntimeError("请在独立的 Blender 工厂后台进程生成")
args = sys.argv[sys.argv.index("--")+1:]
battle = "--battle" in args
if battle:
    args.remove("--battle")
out = Path(args[0]).resolve()
base = Path(args[1]).resolve() if len(args)>1 else Path(__file__).resolve().parents[1]
source = Path(args[2]) if len(args)>2 else Path.home()/".codex/skills/cel-vfx-3d/scripts/cels.py"
spec = importlib.util.spec_from_file_location("cels", source)
fx = importlib.util.module_from_spec(spec)
spec.loader.exec_module(fx)


class CardBrush(fx.Paint):
    """沿用潮刃的轨迹和时序，按卡面尺寸简化主刃、回勾和碎片。"""
    def __init__(self, layer):
        super().__init__()
        self.layer = layer

    def stroke(self, path, width, palette, **style):
        if self.layer == "Wake":
            if palette == fx.DEEP:  # 取消伸进轮廓内的两片暗色副刃
                return
            style["chip"] = 0
            if "twist" in style:  # 保留一道浅色回勾
                palette = (fx.SEA[1], fx.SEA[2], fx.SEA[2], fx.SEA[3])
                style["twist"] = -.72
                width *= .84
        elif self.layer == "Body" and not style.get("fine"):
            style["chip"] *= .38
        elif self.layer == "Shards" and width < .037:
            return
        style["n"] = max(5, round(style["n"] * .56))
        super().stroke(path, width, palette, **style)


def card_tide(scene, end):
    # 只替换本次导出的笔画。沿用原稿的相机、材质、命中锚点与图层。
    groups = [bpy.data.collections[name] for name in ("Body", "Wake", "Shards")]
    for group in groups:
        for obj in list(group.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
    for frame in range(end):
        pens = [CardBrush(group.name) for group in groups]
        fx.tide(frame, *pens, scene.objects["Contact"].location)
        for pen, group in zip(pens, groups):
            pen.emit(frame, group.name, bpy.data.materials["Ink • Unlit"], group, end)


def attributes(mesh, data):
    # glTF 的 V 轴和 Blender 相反。四个标量分装到 UV、UV2，保持原始 Ink 不变。
    for k, name in enumerate(("Coverage_R", "Green_Blue")):
        layer = mesh.uv_layers.new(name=name, do_init=False)
        layer.uv.foreach_set("vector", [v for row in data for v in (row[k*2], 1-row[k*2+1])])


def shade(mesh, key, layer):
    # 根据笔触前后关系放置暗部。光带在模型上，网点始终由屏幕坐标采样。
    ink = mesh.color_attributes["Ink"]
    rows = []
    for i, loop in enumerate(mesh.loops):
        x, y, z = mesh.vertices[loop.vertex_index].co
        r, g, b = ink.data[i].color[:3]
        if key == "tide":
            level = fx.smooth((y + .642 + .018*x)/1.04)
        else:
            level = fx.smooth((y + .65 + .21*x - .10*z)/1.32)
        # 弱化细笔与背色。尖锐命中星保持干净。
        if layer == "Shards" or max(r,g,b) < .18:
            level = 0
        if key == "tide" and layer == "Wake":
            level *= .46
        hot = min(r,g,b) > .23
        if r > b:
            factors = (1, .70, .22) if hot else (.88, .46, .40)
        elif hot:
            weight = 1-fx.smooth((y-.24)/.53) if key=="tide" else .91
            factors = (1-.966*weight, 1-.04*weight, 1)
        elif g > b*.30:
            factors = (.055, .688, .759)
        else:
            factors = (.79, .69, .87)
        rows.append((level, r*factors[0], g*factors[1], b*factors[2]))
    attributes(mesh, rows)


def sparks(key, frame, group, end):
    # 独立三维锚点。普通模型查看器保留小方块，事件材质把每颗投到一个网点。
    paint = fx.Paint()
    corners = []
    tide = key == "tide"
    rng = Random(954 if tide else 582)
    edge = fx.SHOTS[key][3] * 2 / 800  # 默认正交原稿宽 800，一颗占两个像素
    # 潮刃在卡图两侧出粒，避开上方的卡名和左上的攻击值。元组为出生格和弧角。
    rim = ((1,151), (2,135), (3,34), (3,18), (4,4), (4,-26), (5,-55), (6,-87))
    for i in range(len(rim) if tide else 21):
        if tide:
            birth, a = rim[i]
            sweep = fx.tide_path(birth)[1]
            side = -1 if i == 3 else 1  # 只给内侧留一颗小方粒
            p = sweep(a, side*rng.uniform(.24,.44), rng.uniform(-.4,.42))
            tangent = (sweep(a-1)-sweep(a+1)).normalized()
            normal = (sweep(a,.1)-sweep(a)).normalized()
            thrust = tangent*rng.uniform(.26,.63) + normal*side*rng.uniform(.22,.48)
        else:
            birth = rng.choice([2,2,2,3,3,4,4,5,6,7])
            a = rng.uniform(0,math.tau)
            ray = V((math.cos(a),rng.uniform(-.88,.88),math.sin(a))).normalized()
            tangent = V((-math.sin(a),rng.uniform(-.18,.18),math.cos(a)))
            p = ray*rng.uniform(.56,1.39)
            thrust = ray*rng.uniform(1.02,1.76) + tangent*rng.uniform(-.44,.69)
        thrust.y += rng.uniform(-.37,.37)
        life = rng.randint(5,9 if tide else 11)
        if tide:
            life = min(life,12-birth)  # 随最后一段薄刃一起退场，留出收势空拍
        tint = fx.swatch("04cced" if tide or i%3==0 else "ffab42")
        t = (frame-birth)/life
        if not 0 <= t < 1:
            continue
        at = p + thrust*(1-(1-t)**2.3) - V((0,0,.30*t*t))
        color = tint * ((.82+.18*math.sin(i+4*t))*(1-fx.smooth((t-.36)/.64)))
        verts = [(0,0,0),(1,0,0),(1,1,0),(0,1,0),(0,0,1),(1,0,1),(1,1,1),(0,1,1)]
        ids = [paint.point(at + edge*V((x-.5,y-.5,z-.5))) for x,y,z in verts]
        for face in ((0,1,5,4),(2,3,7,6),(4,5,6,7),(3,2,1,0),(3,0,4,7),(1,2,6,5)):
            paint.poly(tuple(ids[k] for k in face), [color]*4)
            for k in face:
                x,y,z = verts[k]
                corners.append((x,z,1-y,edge))
    if paint.faces:
        paint.emit(frame, "Pixels", bpy.data.materials["Ink • Unlit"], group, end)
        attributes(group.objects[f"F{frame:02d}_Pixels"].data, corners)


def blender_ink(scene):
    """相机渲染用 Window 坐标。4×4 表为项目 battle_sample_threshold 的相同位序。"""
    mat = bpy.data.materials["Ink • Unlit"].copy()
    mat.name = "Event • 2 px"
    tree = mat.node_tree
    tree.nodes.clear()

    def node(kind, name, x, y):
        part = tree.nodes.new("ShaderNode"+kind)
        part.label, part.location = name, (x,y)
        return part

    def connect(inp, val):
        if isinstance(val, (int,float)):
            inp.default_value = val
        else:
            tree.links.new(val, inp)

    def math_node(op, x, y, a, b, label):
        item = node("Math",label,x,y)
        item.operation = op
        connect(item.inputs[0], a)
        connect(item.inputs[1], b)
        return item

    def split(name, y):
        uv = node("UVMap",name,-980,y)
        uv.uv_map = name
        part = node("SeparateXYZ","读取通道",-760,y)
        connect(part.inputs[0],uv.outputs[0])
        return part.outputs

    def mix(factor, a, b, label, x, y):
        part = node("MixRGB",label,x,y)
        for i, value in enumerate((factor,a,b)):
            connect(part.inputs[i], value)
        return part.outputs[0]

    # 用相机画幅的归一化坐标索引，遮挡、运动和曲面扭转不影响网点边长。
    image = bpy.data.images.new("Event • 4 × 4", width=4, height=4, float_buffer=True, is_data=True)
    order = (0,8,2,10, 12,4,14,6, 3,11,1,9, 15,7,13,5)
    image.pixels.foreach_set([v for rank in order for v in (rank/16, rank/16, rank/16, 1)])
    image.pack()
    coords = node("TexCoord","画面坐标",-1570,740)
    scale = node("VectorMath","每 8 个游戏像素重复",-1350,740)
    scale.operation = "SCALE"
    connect(scale.inputs[0], coords.outputs["Window"])
    connect(scale.inputs["Scale"], scene.render.resolution_x/8)
    pattern = node("TexImage","事件网点",-1130,740)
    pattern.image = image
    pattern.interpolation = "Closest"
    connect(pattern.inputs[0],scale.outputs[0])
    a = split("Coverage_R", 220)
    b = split("Green_Blue", -140)
    delta = math_node("SUBTRACT",-520,680,a[0],pattern.outputs[0],"网点次序")
    steps = math_node("MULTIPLY",-310,680,delta.outputs[0],16,"临界点淡入")
    steps.use_clamp = True
    coverage = mix(.68,a[0],steps.outputs[0],"保留原明暗",-100,680)
    tint = node("CombineXYZ","暗面颜色",-285,110)
    for index, value in enumerate((a[1],b[0],b[1])):
        if index != 1:
            value = math_node("SUBTRACT",-535,190-index*150,1,value,"还原 V 轴").outputs[0]
        connect(tint.inputs[index],value)
    ink = node("VertexColor","原稿",-100,270)
    ink.layer_name = "Ink"
    color = mix(coverage, ink.outputs[0], tint.outputs[0],"相邻色过渡",130,440)
    emit = node("Emission","平涂",350,440)
    connect(emit.inputs[0],color)
    output = node("OutputMaterial","相机渲染",560,440)
    connect(output.inputs[0],emit.outputs[0])
    for obj in scene.objects:
        if obj.type == 'MESH' and obj.name.endswith(("_Body","_Wake")):
            obj.data.materials[0] = mat
    scene.cycles.pixel_filter_type = 'BOX'
    scene.render.dither_intensity = 0


def merge_brushes(scene, frame):
    # 先逐层写入覆盖率。星芒的覆盖率为零，合并后也能保持光滑。
    parts = [scene.objects.get(f"F{frame:02d}_{name}") for name in ("Body", "Wake", "Shards")]
    parts = [obj for obj in parts if obj]
    if len(parts) < 2:
        return
    scene.frame_set(frame)
    bpy.ops.object.select_all(action='DESELECT')
    for obj in parts:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if bpy.ops.object.join() != {'FINISHED'}:
        raise RuntimeError(f"合并 F{frame:02d} 笔画失败")


def build(key):
    bpy.ops.wm.open_mainfile(filepath=str(base/(key+".blend")), load_ui=True, use_scripts=False)
    scene = bpy.context.scene
    group = bpy.data.collections.new("Pixels")
    scene.collection.children.link(group)
    end = scene.frame_end+1
    if key == 'tide':
        card_tide(scene, end)
    for obj in scene.objects:
        if obj.type == 'MESH':
            shade(obj.data, key, obj.name.split("_")[1])
    for frame in range(end):
        if battle:
            merge_brushes(scene, frame)
        sparks(key, frame, group, end)
    scene.frame_set(fx.SHOTS[key][2])
    bpy.context.preferences.filepaths.save_version = 0
    bpy.context.preferences.filepaths.file_preview_type = 'NONE'
    result = bpy.ops.export_scene.gltf(
        filepath=str(out/(key+".glb")), export_format='GLB', export_yup=True, export_extras=True,
        export_animations=True, export_animation_mode='ACTIVE_ACTIONS',
        export_nla_strips_merged_animation_name=key, export_force_sampling=False,
        export_frame_range=False, export_cameras=False, export_current_frame=True,
        export_vertex_color='ACTIVE', export_normals=False, export_texcoords=True)
    if result != {'FINISHED'}:
        raise RuntimeError("GLB 导出失败")
    # 标准 GLB 保留原色和两组 UV，Blender 相机渲染另用屏幕空间节点。
    blender_ink(scene)
    bpy.ops.wm.save_as_mainfile(filepath=str(out/(key+".blend")))


out.mkdir(exist_ok=True, parents=True)
keys = ["tide"] if battle else fx.SHOTS
for key in keys:
    for ext in [".glb",".blend"]:
        if (out/(key+ext)).exists():
            raise FileExistsError("请选择新的输出目录")
for key in keys:
    build(key)
