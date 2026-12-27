"""Blender background build. Original geometry using Project Card's cloth and frame layout.
100 screen units per metre. Y compensated for the game's 80 degree camera.
"""
import bpy, bmesh, math
from math import sin, cos, pi
from pathlib import Path

src = Path(__file__).resolve().parent
dst = src.parents[1] / 'assets/ui/battle_kit'
bpy.ops.wm.read_factory_settings(use_empty=True)

tilt = math.radians(10)

def paint(name, rgb, rough=.82, metal=0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bs = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    m.diffuse_color = tuple(((v/255+.055)/1.055)**2.4 if v>10 else v/3294.6 for v in bytes.fromhex(rgb)) + (1,)
    bs.inputs['Base Color'].default_value = m.diffuse_color
    bs.inputs['Metallic'].default_value = metal
    bs.inputs['Roughness'].default_value = rough
    bs.inputs['Specular IOR Level'].default_value = .4 if metal else .15
    return m

def mesh(name, points, faces, mat, bevel=0, smooth=False):
    data = bpy.data.meshes.new(name)
    data.from_pydata([((x-W/2)/100,(H/2-y)/100/cos(tilt),z/100) for x,y,z in points], [], faces)
    data.materials.append(mat)
    ob = bpy.data.objects.new(name, data)
    group.objects.link(ob)
    bm = bmesh.new()
    bm.from_mesh(data)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    if bevel:
        bmesh.ops.bevel(bm,geom=list(bm.edges),offset=bevel*.0096,segments=3,affect='EDGES',clamp_overlap=True)
        bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=0.000015)
        for f in bm.faces: f.smooth=True
    assert all(e.is_manifold for e in bm.edges) and bm.calc_volume(signed=True)>0, name
    bm.to_mesh(data)
    bm.free()
    data.update()
    if bevel:
        normal=ob.modifiers.new('Soft moulded bevel','WEIGHTED_NORMAL')
        normal.weight=25
        normal.mode='FACE_AREA_WITH_ANGLE'
    if smooth:
        for face in data.polygons:
            face.use_smooth = abs(face.normal.z)>.65
    return ob

def band(name, x,y,w,h,z,t,mat,b=0,cut=0):
    pts = [(0,0),(w,0),(w,h),(0,h)]
    if cut:
        c=cut
        pts=[(c,0),(w-c,0),(w,c),(w,h-c),(w-c,h),(c,h),(0,h-c),(0,c)]
    return prism(name,[(x+a,y+d) for a,d in pts],z,t,mat,b)

def prism(name,pts,z,t,mat,b=0):
    n=len(pts)
    fs=[tuple(range(n)),tuple(range(n,2*n))]
    fs += [(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    return mesh(name,[(x,y,k) for k in (z,z+t) for x,y in pts],fs,mat,b)

def export_glb(name):
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(filepath=str(dst/(name+'.glb')),use_selection=True,export_format='GLB',export_vertex_color="ACTIVE",export_apply=True,export_yup=True)
    bpy.ops.object.select_all(action='DESELECT')

def finish(name):
    if name != 'spell_right':
        export_glb(name)
        bpy.context.preferences.filepaths.save_version = 0
        bpy.ops.wm.save_as_mainfile(filepath=str(src/(name+'.blend')))
    # Bake handedness before export. Negative scale reverses lighting in Compatibility.
    if name in ('resource','spell_right'):
        for ob in bpy.context.scene.objects:
            for v in ob.data.vertices:
                v.co.x *= -1
            ob.data.flip_normals()
            ob.data.update()
        export_glb(name if name == 'spell_right' else 'resource_right')
    bpy.ops.wm.read_factory_settings(use_empty=True)

def start(w,h):
    global W,H,group
    W,H=w,h
    group=bpy.context.scene.collection

def timber():
    global wood,recess
    wood=paint('Chestnut 824d3a','824d3a',.88)
    recess=paint('Carved 472222','472222',.93)

def carve(body,tool):
    mod=body.modifiers.new('Cut','BOOLEAN')
    mod.operation='DIFFERENCE'
    mod.solver='EXACT'
    mod.object=tool
    bpy.context.view_layer.objects.active=body
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(tool,do_unlink=True)

def dress(body,width,levels=(),skip_flat=False):
    data=body.data
    data.materials.append(recess)
    bm=bmesh.new()
    bm.from_mesh(data)
    for f in bm.faces:
        if f.normal.z>.99 and any(abs(f.calc_center_median().z*100-z)<.01 for z in levels):
            f.material_index=1
    # Boolean cuts link coplanar faces across the bed. Keep those edges flat.
    edges=[e for e in bm.edges if not skip_flat or e.calc_face_angle()>.001]
    bmesh.ops.bevel(bm,geom=edges,offset=width/100,segments=3,affect='EDGES',clamp_overlap=True)
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=0.000015)
    assert all(e.is_manifold for e in bm.edges) and bm.calc_volume(signed=True)>0
    bm.to_mesh(data)
    bm.free()
    data.update()
    for p in data.polygons:
        p.use_smooth=True
    body.modifiers.new('Broad faces','WEIGHTED_NORMAL')

# Separate trays follow the native 902 x 351 overlays. Height includes the
# 高度从箱底起算，抽屉位置与 Godot 中两种 Drawer 的 elevation、surface 对应。
height=168  # 箱体厚度，正交俯视下侧壁约 29 像素
bed=height-16
drawer_bottom=20  # 抽屉底部距箱底
drawer_height=height-48-drawer_bottom
well=drawer_height-8  # 保持浅槽深度

def build_drawer(drawer):
    spell = drawer != 'resource'
    start(195 if spell else 199,324 if spell else 208)
    timber()
    body=band('Drawer',13,1,W-14,H-11,0,drawer_height,wood,cut=5)

    if spell:
        # 固定分类牌紧贴切角槽口。补偿从槽底到木板表面的投影差，槽口对准屏幕 y=7。
        header = 46  # 分类牌木座的边长，不含底影
        lip_y = 7 + (drawer_height - well) * sin(tilt)
        well_length = 194 if drawer == 'spell' else 242  # 我方槽底止于 y=254，留出哨位平面
        for j in range(3):
            center_x = 42 + 58 * j
            carve(body,band('Header seat',center_x-header/2,lip_y,header,header,well,12,wood,cut=6))
            carve(body,band('Spell well',17+58*j,60,51,well_length,well,12,wood,cut=4))
    else:
        for q in range(5):
            for row in range(5-abs(q-2)):
                x=47.5+27*q
                y=68+32*(row+max(q-2,0))-16*q
                carve(body,prism('Socket',[(x+16.6*cos(k*pi/3),y+16.6*sin(k*pi/3)) for k in range(6)],well,12,wood))
    # 法术栏沿用旧模型约 0.35 像素的实际倒角，避免改动分类槽后连带改变下方长槽。
    dress(body,0.35 if spell else 1.2,(well,))
    y=H*.5-5
    pull=prism('Short bridge pull',[(0,y-26),(14,y-26),(14,y-19),(6,y-19),
                                   (6,y+19),(14,y+19),(14,y+26),(0,y+26)],(drawer_height-13)/2,13,wood)
    dress(pull,1.6)
    finish(drawer)

if '--spell-only' in __import__('sys').argv:
    build_drawer('spell')
    raise SystemExit(0)

# 5px projected front edge. All recesses are cut into the same solid.
for kind in ('event', 'shop', 'service'):
    start(902,351)
    timber()
    body=band('Tray',1,1,900,345,0,28,wood,cut=7)
    left=30 if kind=='event' else 60
    carve(body,band('Bed',left,40,(620 if kind=='service' else 872)-left,267,17,18,wood,cut=7))
    if kind=='service':
        carve(body,band('Sale bed',628,40,244,267,17,18,wood,cut=7))
        for x in (142,287,432,686):
            carve(body,band('Card',x,97,117,153,9,15,wood,cut=5))
    dress(body,1.55,(17,9),skip_flat=kind=='service')
    if kind=='service':
        # Bake the occluded base of narrow pockets, including at noon.
        ao=body.data.color_attributes.new(name='Contact',type='FLOAT_COLOR',domain='CORNER')
        for face in body.data.polygons:
            level=face.center.z
            brightness=.34 if level<.121 and face.normal.z>.97 else 1
            for i in face.loop_indices:
                ao.data[i].color=(brightness,brightness,brightness,1)
    if kind=='shop':
        cloth=paint('Royal blue felt','3857a1',.96)
        gold=paint('Woven gold','f4be60',.95)
        pad=band('Merchant cloth',68,78,795,186,17,8,cloth,2.5,6)
        pad.data.materials.append(gold)
        bm=bmesh.new()
        bm.from_mesh(pad.data)
        for axis,coords in [(0,(75,78,853,856)),(1,(85,88,254,257))]:
            for v in coords:
                bmesh.ops.bisect_plane(bm,geom=list(bm.verts)+list(bm.edges)+list(bm.faces),
                    plane_co=((v-451)/100,(175.5-v)/100/cos(tilt),0),
                    plane_no=(1-axis,axis,0),dist=.000001)
        for f in bm.faces:
            c=f.calc_center_median()
            x,y=c.x*100+451,175.5-c.y*100*cos(tilt)
            if c.z>.249 and 75<x<856 and 85<y<257 and not (78<x<853 and 88<y<254):
                f.material_index=1
        bm.to_mesh(pad.data)
        bm.free()
    finish(kind+'_tray')

if '--trays-only' in __import__('sys').argv:
    raise SystemExit(0)

start(1280,720)
azure=paint('Cornflower','506bb9')
indigo=paint('Twilight','3551a0')
thread=paint('Saffron','f6b742')
binding=paint('Velvet','213971')
# Straight hem, shallow compression wrinkles immediately outside the case.
rows=sorted(set([0,5,11,17,22,29,35,43]+list(range(48,246,8))))
rows+= [490-v for v in reversed(rows)]
# 在桌缘加密采样，布的内外表面绕同一轴弯折，保持五单位厚度。
edge=660
arc=10*pi/2
columns=list(range(0,edge,15))+[edge+arc*i/6 for i in range(7)]+[edge+arc+30]
columns=[-x for x in reversed(columns[1:])]+columns

def drape(u,v,thickness):
    angle=math.radians(-7)
    w=v-245
    # 沿桌沿切分斜放的长方形，末端仍垂直于布的长边。
    if abs(u)>edge+arc:
        u=math.copysign(790,u)*cos(angle)-w*sin(angle)
    y=360+(u+w*sin(angle))*math.tan(angle)+w*cos(angle)
    distance=abs(u)-edge
    if distance>0:
        theta=min(distance/10,pi/2)
        radius=10+thickness
        x=edge+radius*sin(theta)
        z=radius*cos(theta)-10-max(0,distance-arc)
        return 640+math.copysign(x,u),y,z
    d=max(abs(u)-451,0)
    fold=(1-math.exp(-d/10))*math.exp(-d/38)*min(1,-distance/30)
    z=thickness+fold*(4+2.2*sin(v*.073+d*.016)+1.6*cos(.113*v-.05*d))
    return 640+u,y,z

n=len(columns)
N=n*len(rows)
points=[drape(u,v,t) for t in (5,0) for v in rows for u in columns]
faces=[]
slots=[]
for j,v in enumerate(rows[:-1]):
    d=min(v,490-rows[j+1])
    for i in range(n-1):
        k=j*n+i
        f=(k,k+1,k+n+1,k+n)
        faces.extend([f,tuple(a+N for a in f)])
        slot=0 if d>=46 else 1
        if d in (11,29): slot=2
        if d==5: slot=1
        if d==17: slot=3
        slots.extend([slot,3])
rim_indices=list(range(n))+list(range(2*n-1,N,n))+list(range(N-2,N-n-1,-1))+list(range(N-2*n,0,-n))
for a,b in zip(rim_indices,rim_indices[1:]+rim_indices[:1]):
    faces.append((a,b,b+N,a+N))
    slots.append(3)
ob=mesh('Dusk runner',points,faces,azure,smooth=True)
for m in [indigo,thread,binding]: ob.data.materials.append(m)
for face,idx in zip(ob.data.polygons,slots): face.material_index=idx
colors=ob.data.color_attributes.new(name='Shade',type='FLOAT_COLOR',domain='POINT')
for i,(x,y,z) in enumerate(points):
    distance=max(189-x,x-1091,0)
    a=1-.62*math.exp(-distance/22)
    colors.data[i].color=(a,a,a,1)
finish('runner')

start(902,739)
timber()
# One cavity per side spans the fold so the inner ends of both trays can slide.
rim=30  # 上下两条外框等宽
front=364+314+rim
for top,bottom in [(0,354),(357,front)]:
    body=band('Lid' if not top else 'Base',1,top,900,bottom-top,0,height,wood,cut=10)
    for x,y in [(-5,138),(691,24)]:
        start_y=top-5 if top else y
        end_y=(685 if x<0 else 568) if top else bottom+5
        carve(body,band('Drawer mouth',x,start_y,216,end_y-start_y,drawer_bottom-6,drawer_height+19,wood))
    bed_y=364 if top else rim
    carve(body,band('Felt recess',30,bed_y,842,314,bed,24,wood,cut=7))
    if top:
        carve(body,band('Switch seat',402,bottom-4,98,10,4,height-12,wood))
    dress(body,1.65,(bed,))
key=paint('Aged brass','aa7532',.55,.28)
band('Socket lining',403,front-4,96,4,5,height-14,recess,1.4)
band('Panel rocker',406,front-1,90,4,15,height-34,key,1.4)
finish('case')

for drawer in ('spell', 'spell_right', 'resource'):
    build_drawer(drawer)

start(836,155)
pad=paint('Felt','ffffff',.94)
trim=paint('Woven stripe','fac462',.94)
points=[]
faces=[]
values=[]
for inset,z,a in [(0,0,.42),(0,10,.53),(1,13,.63),(3,15,.78),(7,16,.93),(11,16.4,.94),(18,17,.98),(36,17.4,1)]:
    i=len(points)
    x=inset
    r=max(2,7-inset*.35)
    for px,py in [(x+r,x),(W-x-r,x),(W-x,x+r),(W-x,153-x-r),(W-x-r,153-x),(x+r,153-x),(x,153-x-r),(x,x+r)]:
        points.append((px,py,z))
        values.append(a)
    if i:
        faces.extend([(i+k-8,i+(k+1)%8-8,i+(k+1)%8,i+k) for k in range(8)])
faces.extend([tuple(range(8)),tuple(range(i,i+8))])
ob=mesh('Playing field',points,faces,pad,smooth=True)
ob.data.materials.append(trim)
colors=ob.data.color_attributes.new(name='Paint',type='FLOAT_COLOR',domain='POINT')
for i,a in enumerate(values):
    colors.data[i].color=(a,a,a,1)
# Cut the stripe boundaries through the curved edge on the same cloth mesh.
bm=bmesh.new()
bm.from_mesh(ob.data)
for y in (7,11,142,146):
    bmesh.ops.bisect_plane(bm,geom=list(bm.verts)+list(bm.edges)+list(bm.faces),
        plane_co=(0,(H/2-y)/100/cos(tilt),0),plane_no=(0,1,0),dist=.000001)
bm.normal_update()
for f in bm.faces:
    y=H/2-f.calc_center_median().y*100*cos(tilt)
    if 7<min(y,153-y)<11 and f.normal.z>0:
        f.material_index=1
assert all(e.is_manifold for e in bm.edges)
bm.to_mesh(ob.data)
bm.free()
finish('cushion')
