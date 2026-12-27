"""棋子共用的有机曲面融合、绘色及导出。Blender 5.3，所有颜色按线性值处理。"""
import bpy, bmesh
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
from mathutils.geometry import delaunay_2d_cdt
from math import sin, cos, sqrt
import numpy as np
from hero_plinth import make_plinth


def select(objects):
    bpy.ops.object.select_all(action='DESELECT')
    for ob in objects:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]


def sculpt(objects, name, pitch, iterations, fraction):
    """只融合相连的皮肤。指隙宽度大于采样间距，由局部截面控制指蹼。"""
    select(objects)
    ob = objects[0]
    bpy.ops.object.join()
    ob.name = name
    ob.data.remesh_voxel_size = pitch
    ob.data.use_remesh_preserve_attributes = True
    bpy.ops.object.voxel_remesh()
    mod = ob.modifiers.new('弥合关节', 'SMOOTH')
    mod.factor = .76
    mod.iterations = iterations
    bpy.ops.object.modifier_apply(modifier=mod.name)
    mod = ob.modifiers.new('保留曲率', 'DECIMATE')
    mod.ratio = min(fraction, 10800 / max(1, len(ob.data.polygons)))
    bpy.ops.object.modifier_apply(modifier=mod.name)
    ob.data.polygons.foreach_set('use_smooth', [True] * len(ob.data.polygons))
    # 体素合并后，去掉皮肤接缝处的颜色突变。保留原涂色的红润指腹。
    me = ob.data
    layer = me.color_attributes.get('Tint')
    if layer and layer.domain=='POINT':
        c = np.empty((len(me.vertices),4),dtype=np.float32)
        layer.data.foreach_get('color',c.ravel())
        e = np.empty(2*len(me.edges), dtype=np.int32)
        me.edges.foreach_get('vertices',e)
        a,b=e.reshape(-1,2).T
        i,j=np.r_[a,b],np.r_[b,a]
        div=np.bincount(i,minlength=len(c)).clip(1)
        for k in range(3):
            for _ in range(7):
                c[:,k] = .45*c[:,k] + .55*np.bincount(i,c[j,k],minlength=len(c))/div
        layer.data.foreach_set('color',c.ravel())
    me.update()
    return ob


def medium(name, metal, rough, spec):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    bs = next(n for n in nodes if n.type == 'BSDF_PRINCIPLED')
    bs.inputs['Metallic'].default_value = metal
    bs.inputs['Roughness'].default_value = rough
    bs.inputs['Specular IOR Level'].default_value = spec
    paint = nodes.new('ShaderNodeVertexColor')
    paint.location = (-450, 180)
    paint.layer_name = 'Pigment'
    mat.node_tree.links.new(paint.outputs[0], bs.inputs['Base Color'])
    return mat


def occlusion(objects):
    coords, faces = [], []
    for ob in objects:
        me = ob.data
        k = len(coords)
        coords.extend(v.co.copy() for v in me.vertices)
        faces.extend([k+i for i in tri.vertices] for tri in me.loop_triangles)
    tree = BVHTree.FromPolygons(coords, faces, all_triangles=True)
    count = 44
    rays = []
    for i in range(count):
        z = 1-(2*i+1)/count
        a = i * 2.399963
        r = sqrt(1-z*z)
        rays.append(Vector((r*cos(a), r*sin(a), z)))

    def bake(me):
        # 只取近距离遮蔽，深折处偏紫。平滑结果跨相邻边，不跨不同零件。
        values = []
        for v in me.vertices:
            n = v.normal
            start = v.co + n*.00071
            result = 0.
            for d in rays:
                weight = n.dot(d)
                if weight <= .04: continue
                dist = tree.ray_cast(start, d, .137)[3]
                if dist is not None:
                    result += weight * (1-dist/.137)**1.48
            values.append(min(1, 4*result/count))
        e = np.empty(2*len(me.edges), dtype=np.int32)
        me.edges.foreach_get('vertices', e)
        a, b = e.reshape(-1, 2).T
        I = np.r_[a, b]
        J = np.r_[b, a]
        divisor = np.bincount(I, minlength=len(values)).clip(1)
        values = np.array(values)
        for _ in range(2):
            values = values*.51 + .49*np.bincount(I, values[J], minlength=len(values))/divisor
        return values
    return bake


def finish(objects, head, knight):
    brushes = (medium('Gouache | cloth',0,.68,.17),
               medium('Wash | flesh',0,.63,.14),
               medium('Forged | steel',.21,.47,.30),
               medium('Gilt | polish',.27,.43,.32))
    shade = occlusion(objects)
    for ob in objects:
        me = ob.data
        count = len(me.vertices)
        key = ob.name.split('.')[0]
        mats = list(me.materials)
        ix = np.zeros(len(me.loops), dtype=np.int32)
        me.loops.foreach_get('vertex_index',ix)
        poly = np.empty(len(me.polygons), dtype=np.int32)
        me.polygons.foreach_get('material_index',poly)
        slots = np.repeat(poly, [p.loop_total for p in me.polygons])
        is_head = ob in head
        skin = key in ('Honey','Forearm','叠剑手','扶剑手','执书手','吟唱手','抬膝','垂足','裸臂','甲面','指甲','趾甲')
        types = []
        for mat in mats:
            bs = next((n for n in mat.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'),None) if mat.use_nodes else None
            m = bs.inputs['Metallic'].default_value if bs else 0
            types.append(3 if m>.48 or mat.name=='Sapphire' else 2 if m>.20 else 1 if skin or is_head else 0)
        colors = me.color_attributes
        src = colors.get('Col') or colors.get('Tint')
        if src:
            data = np.empty((len(src.data),4),dtype=np.float32)
            src.data.foreach_get('color',data.ravel())
            rgb = (data[ix] if src.domain=='POINT' else data)[:,:3].astype(float)
        else:
            rgb = np.array([tuple(mat.diffuse_color)[:3] for mat in mats])[slots]
        for attr in list(colors): colors.remove(attr)
        pos = np.empty((count,3), dtype=np.float32)
        norm = np.empty_like(pos)
        me.vertices.foreach_get('co',pos.ravel())
        me.vertices.foreach_get('normal',norm.ravel())
        x,y,z = pos.T
        nx,ny,nz = norm.T
        oc = shade(me)
        # 面色、布料和金属分别保留不同的暖光面积与冷反光。
        keylight = np.clip(nz*.78-ny*.43-nx*.39, -1,1)
        wash = np.sin(53*x+12*z+3*np.sin(34*z+22*y))*.5+np.sin(87*z+41*y)*.5
        steel = types[0] in (2,3)
        if is_head:
            value = 1+.048*keylight
            strength = .39
        elif skin:
            value = .96+.18*keylight
            strength = .62
        elif steel:
            ridge = np.exp(-((keylight-.73)/.183)**2)
            rim = np.exp(-((nz+.38)/.14)**2)
            value = .9+.22*keylight+.27*ridge+.125*rim+.025*wash
            strength = .63
        else:
            value = .94+.155*keylight+.033*wash
            strength = .59
        cool = np.array([.99,1.21,1.18] if skin else [1.09,1.12,.85])
        tone = value[:,None]*(1-strength*oc[:,None]*cool)
        if skin:
            low = np.maximum(0,-nz)
            tone[:,1] *= 1-.099*low
            tone[:,2] *= 1-.065*low
        if key.startswith('Paving '):
            tone *= .8 if knight else .89
        if key.startswith('Paving ') and not knight:
            tone *= (1-.69*np.exp(-((x/.166)**2+(y/.13)**2)))[:,None]
        if is_head and knight and (' · ' in key and '短髯' not in key):
            tone *= .81
        if key=='Cloak':
            tone *= (.79+.20*np.clip(z-.25,0,1)+.14*np.cos(25*x))[:,None]
            crease = z - 1.16 - 1.57*np.abs(x)
            tone *= (1-.35*np.exp(-((crease+.31)/.089)**2))[:,None]
            # 披风背面的大三角褶，刻出上浅下深的过渡。
            fold = z - 1.13 - 1.53*np.abs(x)
            tone *= (1+(.22*np.tanh((fold+.27)*41)-.14*np.tanh((fold+.07)*32))*np.exp(-((fold+.28)/.25)**2))[:,None]
        if key in ('Mantle','Collar fold'):
            crease = z - 1.36 - .81*np.abs(x)
            tone *= (1-.44*np.exp(-((crease+.10)/.062)**2)*np.clip(8*y,0,1))[:,None]
        if key in ('叠剑手','扶剑手'):
            # 指关节暖色与掌侧的冷暖起伏。
            red = np.clip((-y-.30)*10,0,1)
            tone[:,1] *= 1-.15*red
            tone[:,2] *= 1-.13*red
            tone *= (1+.09*np.cos(x*92+z*48)*red)[:,None]
        if key in ('垂足','抬膝'):
            # 在融合后的足面绘制甲床。逐一跟随足弓转角，不额外贴凸片。
            sign = 1 if key=='垂足' else -1
            cx,cy,d,scale = (-13,1,581,1.) if sign>0 else (37,-55,491,.804)
            down = 806.32-z*412
            dx,dy,dz = x*412-cx,y*412-cy,down-d
            if sign<0: dy+=412*(.056*np.exp(-((down-428)/37)**2)+.029*np.exp(-((down-490)/61)**2))
            roll = .29*sign
            xx = sign*(dx*cos(roll)+dy*sin(roll))/scale
            yy = (dy*cos(roll)-dx*sin(roll))/scale
            tip = -.26 if sign<0 else 0
            zz = dz*cos(tip)/scale-yy*sin(tip)
            ny0 = ny*cos(roll)-nx*sin(roll)
            shine = np.zeros(len(x))
            for a,r,h in [(13.3,5.53,65.9),(3.57,4.35,67.1),(-4.97,3.92,65.3),(-12.14,3.27,62.3),(-17.61,2.83,58.8)]:
                step = ((xx-a)/(.61*r))**4+((zz-h+r*.94)/(.68*r))**4
                shine = np.maximum(shine,np.clip((1.2-step)*3,0,1)*np.clip(-ny0*2.3-.54,0,1))
            tint = (.64*shine[ix])[:,None]
            rgb = rgb*(1-tint)+np.array([1,.62,.44])*tint
        if key=='红袍 • 迎风下摆' or key=='宽袖 • 里衬和滚边':
            # 大片面料的暗部偏酒红，明部透暖，明暗随着褶峰移动。
            tone *= (.95+.14*np.sin(x*37+y*11+z*5)+.082*keylight)[:,None]
            tone[:,2] *= 1.12
        if key in ('Gorget','Knee crest','Sollerets','Tasset','Pauldron','Couter','Gauntlet','Wrist','Heel cuff','Vambrace edge','Shoulder fin','Greave','Tasset rim','Fuller','Boot','Toe cap','Shoulder rim','Arch'):
            # 银色装甲用略带蓝紫的暗部和两道窄反光切开大色块。
            stripe = .2*np.exp(-((nx+ny*.15+.44)/.18)**2) + .09*np.exp(-((nz-.38)/.12)**2)
            tone *= (.83+stripe+.076*np.sin(22*z+11*x))[:,None]
            tone[:,0] *= .985
        if key in ('Crossguard','Guard tail','Setting','Jewel','Blade inlay'):
            tone *= (.9+.24*keylight+.15*np.cos(43*x+z*15))[:,None]
        rgb *= tone[ix]
        if steel and not skin:
            rgb += (np.maximum(0,keylight[ix]-.79)**1.3)[:,None]*np.array([.25,.27,.35])
        rgba = np.c_[rgb.clip(.0003,1.),np.ones(len(ix))].astype(np.float32)
        color = colors.new(name='Pigment',type='BYTE_COLOR',domain='CORNER')
        color.data.foreach_set('color',rgba.ravel())
        colors.active_color = color
        for k,i in enumerate(types):
            me.materials[k] = brushes[i]
        me.update()


def save_source(filepath, key, build_head):
    assert bpy.app.background
    scene = bpy.context.scene
    knight = key=='iaon'
    body = [o for o in scene.objects if o.type=='MESH']
    head = build_head()
    character = body + head
    plinth = make_plinth(key)
    floor = list(plinth.children)
    items = character + floor
    select(items)
    bpy.ops.object.convert(target='MESH')
    bpy.context.view_layer.update()
    for ob in items:
        transform = ob.matrix_world.copy()
        ob.parent = None
        ob.data.transform(transform)
        ob.matrix_world = Matrix.Identity(4)
        me = ob.data
        bm = bmesh.new()
        bm.from_mesh(me)
        # 悬浮投影需要砖面中心的色样，只细分足下几片平面，保留实体倒角。
        if not knight and ob.name.startswith('Paving '):
            top = [f for f in bm.faces if len(f.verts)>=4 and
                   all(abs(v.co.z-.18)<1.e-6 for v in f.verts) and
                   any(v.co.xy.length<.28 for v in f.verts)]
            for face in top:
                border = list(face.verts)
                points = [v.co.xy for v in border]
                # 三角化仅限砖面内部，四周的倒角与拼缝保持原状。
                rim = list(zip(points[-1:]+points[:-1],points))
                for i in range(-13,14):
                    for j in range(-12,13):
                        p = Vector((i*.022,j*.022))
                        if all((b-a).normalized().cross(p-a)>.004 for a,b in rim):
                            points.append(p)
                xy, _, triangles, source, _, _ = delaunay_2d_cdt(points, [], [list(range(len(border)))], 2, 1e-6)
                bm.faces.remove(face)
                created = {}
                for tri in triangles:
                    for i in tri:
                        if i in created: continue
                        k = min(source[i])
                        created[i] = border[k] if k<len(border) else bm.verts.new((*xy[i],.18))
                    bm.faces.new(tuple(created[i] for i in tri))
        bmesh.ops.dissolve_degenerate(bm,dist=0.0000009,edges=list(bm.edges))
        bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
        bm.to_mesh(me)
        bm.free()
        me.update()
        if me.validate(verbose=True): print("Repaired", ob.name, flush=True)
        me.calc_loop_triangles()
    finish(items,head,knight)
    for ob in floor: ob.parent=plinth
    root = bpy.data.objects.new('Statue' if knight else 'Hover',None)
    scene.collection.objects.link(root)
    root.empty_display_size=.11
    for ob in character: ob.parent=root
    bpy.context.preferences.filepaths.save_version=0
    bpy.context.preferences.filepaths.file_preview_type='NONE'
    bpy.ops.object.select_all(action='DESELECT')
    bpy.ops.wm.save_as_mainfile(filepath=str(filepath),compress=True)
    return character, floor


def export_game(out, key, character, floor):
    """仅在独立进程合并人物和底座。保留源文件中的分件及顶点涂装。"""
    assert bpy.app.background
    if not character or not floor:
        raise ValueError('人物或底座缺少网格')
    root, plinth = character[0].parent, floor[0].parent
    items = character + floor
    for ob in items:
        if 'Pigment' not in ob.data.color_attributes:
            raise ValueError('缺少顶点涂装 ' + ob.name)
        ob.hide_set(False)
        ob.hide_select = False
        ob.hide_viewport = False
        world = ob.matrix_world.copy()
        ob.parent = None
        ob.matrix_world = world
    bpy.data.objects.remove(root,do_unlink=True)
    bpy.data.objects.remove(plinth,do_unlink=True)
    select(items)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    merged = []
    for members,title in ([(items,'Iaon')] if key=='iaon' else [(character,'Hover'),(floor,'Plinth')]):
        select(members)
        bpy.ops.object.join()
        hero = bpy.context.object
        merged.append(hero)
        hero.name=title
        hero.data.name=title
        bpy.ops.object.material_slot_remove_unused()
        hero.data.validate(verbose=True)
        print('mesh',title,len(members),len(hero.data.loop_triangles),len(hero.data.materials),flush=True)
    select(merged)
    bpy.ops.export_scene.gltf(use_selection=True,filepath=str(out.parents[1]/'assets/heroes'/key/(key+'.glb')),
            export_format='GLB',export_yup=True,export_animations=False,
            export_vertex_color='MATERIAL',export_texcoords=False,export_cameras=False,export_lights=False)


def publish(out, key, build_head):
    character, floor = save_source(out/(key+'.blend'), key, build_head)
    export_game(out, key, character, floor)
