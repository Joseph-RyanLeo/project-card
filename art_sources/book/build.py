"""余烬秘渊书册。只在 Blender 工厂后台进程生成，坐标以原稿像素计。"""
import bpy, bmesh
from mathutils import Vector
from pathlib import Path
from math import cos, sin, pi

assert bpy.app.background
bpy.ops.wm.read_factory_settings(use_empty=True)
root = Path(__file__).resolve().parent
scene = bpy.context.scene
unit = 0.0005  # 每个画布像素的米数
w, h = 573, 612  # 珍藏册单侧宽与高
materials = {}
def paint(name, hex_rgb, metal=0, rough=.68):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    col = tuple((int(hex_rgb[i:i+2],16)/255)**2.2 for i in (0,2,4)) + (1,)
    m.diffuse_color = col
    shader = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    for key,val in [('Base Color',col),('Metallic',metal),('Roughness',rough)]:
        shader.inputs[key].default_value = val
    materials[name] = m
paint('Cordovan','712d31')
paint('Raised_hide','86373a')
paint('Oxblood','441c27')
paint('Inlay','321825')
paint('Antique_brass','ac6231',.52,.38)
paint('Gilt','f4bb62',.48,.34)
paint('Glint','ffe192',.4,.28)
paint('Ivory','d2ac79')
paint('Deckle','9a734e')
paint('Stitch','da9165')
paint('Enamel','277771',.26,.25)
paint('Opal','70e2b7',.22,.22)

def hinge(name, x, z):
    o = bpy.data.objects.new(name,None)
    scene.collection.objects.link(o)
    o.location = Vector((x,0,z))*unit
    o.empty_display_size = .012
    return o

lid = hinge('CoverHinge',0,36)
clasp = hinge('ClaspHinge',w+6,78)
def mesh(name, parent=None):
    global bm, part, pivot
    bm = bmesh.new()
    part = bpy.data.objects.new(name,bpy.data.meshes.new(name))
    scene.collection.objects.link(part)
    part.parent = parent
    pivot = parent.location / unit if parent else Vector()

def finish():
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    assert all(e.is_manifold for e in bm.edges) and all(f.calc_area()>1e-7 for f in bm.faces)
    mats = sorted(set(f.material_index for f in bm.faces))
    for i in mats:
        part.data.materials.append(list(materials.values())[i])
    for f in bm.faces:
        f.material_index = mats.index(f.material_index)
    for v in bm.verts:
        v.co = (v.co-pivot)*unit
    bm.to_mesh(part.data)
    bm.free()
    part.data.update()

def solid(points,z,t,color,b=0):
    base = [bm.verts.new((x,y,z)) for x,y in points]
    cap = [bm.verts.new((x,y,z+t)) for x,y in points]
    faces = [bm.faces.new(base[::-1]),bm.faces.new(cap)]
    for i in range(len(base)):
        faces.append(bm.faces.new([base[i-1],base[i],cap[i],cap[i-1]]))
    mat = list(materials).index(color)
    for f in faces: f.material_index=mat
    if b:
        bmesh.ops.recalc_face_normals(bm,faces=faces)
        bmesh.ops.bevel(bm,geom=base+cap+list({e for f in faces for e in f.edges}),offset=b,segments=1,affect='EDGES',clamp_overlap=True,material=mat)

def panel(x,y,a,d,z,t,c,b=0,r=0,angle=0):
    a,d=a/2,d/2
    verts=[(-a,-d),(a,-d),(a,d),(-a,d)] if not r else [
      (-a+r,-d),(a-r,-d),(a,-d+r),(a,d-r),(a-r,d),(-a+r,d),(-a,d-r),(-a,-d+r)]
    solid([(x+u*cos(angle)-v*sin(angle),y+u*sin(angle)+v*cos(angle)) for u,v in verts],z,t,c,b)

def gem(x,y,r,z,t,c,n=12,b=0):
    solid([(x+r*cos(i*2*pi/n),y+r*sin(i*2*pi/n)) for i in range(n)],z,t,c,b)

def star(x,y,r,z,c):
    solid([(x+cos(i*pi/4)*r*(.29 if i%2 else .77), y+sin(i*pi/4)*r*(.29 if i%2 else 1)) for i in range(8)],z,1,c)

def ring(x,y,r,width,z,c,n=64):
    for i in range(n):
        a,b=i*2*pi/n,(i+1)*2*pi/n
        # 共用内外环顶点，让闭合圆环保持流形。
        if i==0:
            first = prev = [bm.verts.new((x+rad,y,level)) for rad,level in [(r,z),(r,z+1),(r-width,z+1),(r-width,z)]]
        nxt = first if i==n-1 else [bm.verts.new((x+rad*cos(b),y+rad*sin(b),level)) for rad,level in [(r,z),(r,z+1),(r-width,z+1),(r-width,z)]]
        for j in range(4):
            bm.faces.new([prev[j-1],prev[j],nxt[j],nxt[j-1]]).material_index=list(materials).index(c)
        prev=nxt

mesh('BackBoard')
panel(w/2,0,w,h,0,12,'Cordovan',3,12)
# 展开时，前封压条绕铰链翻至负 X。封底内侧补齐右半，脊芯跨轴居中。
panel(24,0,46,h,2,11,'Oxblood',3,7)
panel(0,0,22,h-8,2,32,'Oxblood',3,5)
finish()
mesh('ClaspBand')
panel(w+4,0,11,59,5,72,'Oxblood',1,4)
finish()
for index,parent in enumerate([None,lid]):
    mesh('FrontLeaves' if index else 'BackLeaves',parent)
    for i in range(6):
        z=12+index*24+i*4
        panel(276,0,548-i%2,550-i%2,z,3.16,'Ivory',0,6)
        panel(276,0,547.5,549.5,z+3.16,.84,'Deckle',0,6)
    finish()

mesh('Cover',lid)
panel(w/2,0,w,h,60,12,'Cordovan',3,12)
panel(24,0,46,h,59,16,'Oxblood',3,7)
for y in [-248,-209,209,248]:
    panel(24,y,46,12,74,4,'Antique_brass',1.4,3)
    panel(24,y,44,3,78,.7,'Gilt')
for x in [57,64,541,548]:
    panel(x,0,2,532,72,1,'Antique_brass')
for y in [-272,-265,265,272]:
    panel(303,y,486,2,72,1,'Antique_brass')
panel(303,0,457,508,72,1.8,'Raised_hide',.65,30)
panel(303,0,448,499,73.8,1.1,'Cordovan',.4,29)
for y in [-285,285]:
    for x in range(58,526,12):
        panel(x,y,6,2,72,.8,'Stitch')
for y in range(-252,253,12):
    panel(559,y,2,6,72,.8,'Stitch')
for x,dx in [(55,1),(571,-1)]:
    for y,dy in [(304,-1),(-304,1)]:
        solid([(x+u*dx,y+v*dy) for u,v in [(0,12),(12,0),(81,0),(67,14),(43,14),(14,43),(14,67),(0,81)]],72,4,'Antique_brass',1.4)
        gem(x+17*dx,y+17*dy,6,76,2,'Glint',8,.7)
        star(x+48*dx,y+49*dy,12,75,'Gilt')
finish()

mesh('CelestialSeal',lid)
cx=303
gem(cx,0,147,74.9,1.1,'Oxblood',64)
ring(cx,0,150,3,76,'Gilt')
ring(cx,0,140,1.5,76,'Antique_brass')
ring(cx,0,119,2,76,'Antique_brass')
for i in range(48):
    a=i*pi/24
    if i%6:
        panel(cx+130*cos(a),130*sin(a),12 if i%3==0 else 5,2,76,1,'Gilt',angle=a)
    else:
        star(cx+130*cos(a),130*sin(a),9,76,'Glint')
for side in [-1,1]:
    panel(cx,side*195,50,50,75,2,'Antique_brass',.5,angle=pi/4)
    panel(cx,side*195,42,42,77,1,'Oxblood',angle=pi/4)
    star(cx,side*195,22,78,'Glint')
    for sign in [-1,1]:
        star(cx+sign*154,side*175,13,75,'Gilt')
        star(cx+sign*174,side*147,6,75,'Glint')
        panel(cx+sign*86,side*195,83,2,75,1,'Antique_brass')
        star(cx+sign*129,side*195,6,75,'Gilt')
for i,side in enumerate([-1,1,0]):
    x=cx+side*40
    z=76+i*3
    angle=-side*.39
    panel(x,0,84,127,z,1.9,'Gilt',.7,8,angle)
    panel(x,0,75,118,z+1.9,1,'Inlay' if not side else 'Raised_hide',.35,5,angle)
star(cx,0,51,85,'Glint')
panel(cx,0,22,22,86,3,'Enamel',1,angle=pi/4)
panel(cx,0,13,13,89,2,'Opal',.6,angle=pi/4)
finish()

mesh('Buckle',clasp)
panel(540,0,90,62,78,8,'Oxblood',2,15)
panel(539,0,81,54,86,3,'Raised_hide',1,12)
for y in [-22,22]:
    for x in range(514,577,10): panel(x,y,5,2,89,1,'Stitch')
gem(525,0,21,89,5,'Antique_brass',12,2)
gem(525,0,16,94,2,'Gilt',12,.8)
gem(525,0,11,96,4,'Enamel',8,1.8)
gem(522,3,4,100,1,'Opal',8)
finish()
bpy.context.view_layer.update()
bpy.context.preferences.filepaths.save_version=0
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        area.spaces.active.region_3d.view_distance=.62
        area.spaces.active.region_3d.view_location=(.14,0,.02)
        area.spaces.active.shading.color_type='MATERIAL'
bpy.ops.wm.save_as_mainfile(filepath=str(root/'ledger.blend'))
bpy.ops.export_scene.gltf(filepath=str(root.parents[1]/'assets/props/book/ledger.glb'),export_format='GLB',export_animations=False,export_yup=True)
