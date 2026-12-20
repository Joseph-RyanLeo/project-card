"""Build the oak play table in a factory-startup Blender background process."""
from pathlib import Path
import random
import bpy
import numpy as np
from math import sin, cos, pi
from mathutils import Vector

src = Path(__file__).resolve().parent
out = src.parents[1] / 'assets/ui/oak_table'
out.mkdir(exist_ok=True, parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.view_settings.view_transform = 'Standard'
scene.render.image_settings.file_format = 'PNG'
bpy.context.preferences.filepaths.save_version = 0
rng = random.Random(137)
rand = rng.uniform
W,H = 2048,4096
pixels = np.ones((H,W,4),np.float32)
pixels[:,:,:3] = 0.03

def material(name, rgb, rough=0.9, metal=0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    m.diffuse_color = (*rgb,1)
    node = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    node.inputs['Base Color'].default_value = m.diffuse_color
    node.inputs['Roughness'].default_value = rough
    node.inputs['Metallic'].default_value = metal
    return m,node

oak,bsdf = material('Burnished oak',(.26,.11,.047))
end,_ = material('End grain',(.116,.041,.022))
iron,_ = material('Wrought iron',(.135,.135,.157),.42,.48)
rim,_ = material('Recess',(.043,.016,.011))
# Unwrap each plank across a separate horizontal strip. Grain curves around knots.
def pigment(i):
    y,x = np.mgrid[0:224,0:W]
    x = x*1320/W - 660
    y = (y-112)*0.88
    wave = y + 5*np.sin(x*.015+i*3+y*.022) + 2.5*np.sin(x*.033+y*.055+i)
    knot = np.zeros_like(wave)
    for k in rng.sample(range(4),[2,1,1,3,1,2,0,2,1][i]):
        cx = [-532,-198,222,538][k]+rand(-79,79)
        cy = rand(-39,39)
        r = rand(6,13)
        dx,dy = (x-cx)/(2*r),(y-cy)/r
        d = np.sqrt(dx*dx + (dy + .13*np.sin(dx*2))**2)
        wave -= 1.5*r*dy*np.exp(-dx*dx*.24-dy*dy*.35)
        knot += -34*np.clip((1-d)*4,0,1) + (12*np.cos(d*10)-5)*np.exp(-d*d*.37)
    tone = 6*np.sin(wave*.116+i)+4*np.sin(wave*.31+x*.005)+3*np.sin(wave*.53)
    for j in range(25):
        cx,cy,span = rand(-690,690),rand(-71,71),rand(50,390)
        w = rand(.65,4.4)
        t = (x-cx)/span
        line = wave-cy+rand(-10,10)*t
        mask = np.clip(1-t*t,0,1)
        tone += rand(-24,-6)*np.clip(2*(mask-abs(line)/w),0,1)
        tone += 10*np.clip(2*(mask-abs(line-w)/1.3),0,1)
    # Angular splits with a pale worn lip on the side facing the light.
    for j in range(11):
        cx = [-592,535][j] + rand(-33,40) if j<2 else rand(-660,660)
        side = rng.choice((-1,1))
        t = (x-cx)*rng.choice((-1,1))/rand(15,67)
        path = side*(69-rand(10,38)*t+rand(-9,9)*np.maximum(0,t-.42))
        width = np.clip(1-t,0,1)*(t>=0)
        tone -= 60*np.clip(width*4-abs(y-path),0,1)
        tone += 28*np.clip(width*3-abs(y-path+side*3),0,1)
    tone += knot + 4*np.sin(x*.019+i) - 12*(x/640)**2 - 6*((i-4)/4)**2 - 15*(abs(y)/68)**4
    tone = .24*tone + .76*np.round(tone/7)*7
    base = np.array([131,76,47]) + np.array([1,.82,.62])*rand(-11,10)
    tone += np.interp(abs(y),[0,63,65,67,69,73,78,95],[0,0,15,56,39,11,-10,-18]) * (.84+.16*np.sin(x*.07+i))
    rgb = base + tone[:,:,None]*[1,.78,.53]
    pixels[i*224:(i+1)*224,:,:3] = np.clip(rgb/255,0,1)

def mesh_obj(name,vs,fs,mats):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([Vector(v)*.01 for v in vs],[],fs)
    mesh.update()
    assert not mesh.validate()
    obj = bpy.data.objects.new(name,mesh)
    scene.collection.objects.link(obj)
    for mat in mats: mesh.materials.append(mat)
    return obj

def plank(i):
    pigment(i)
    y0 = (i-4)*144
    top = rand(13,15)
    grooves = []
    cuts = {-660,660}
    for j in range(1,83): cuts.add(j*16-660+rand(-4,4))
    for side in (-1,1):
        for j in range(10):
            c = rand(-620,620)
            radius = rand(4,23)
            grooves.append((side,c,radius,rand(2,8)))
            cuts.update([c-radius,c,c+radius])
    verts,faces,tex = [],[],[]
    xs = [-660]
    for cut in sorted(cuts):
        if cut-xs[-1] > 1.2: xs.append(cut)
    for x in xs:
        h = top + .5*sin(x*.016+i)
        profile = []
        for side in (-1,1):
            chip = max(max(0,1-abs(x-c)/r)*depth for s,c,r,depth in grooves if s==side)
            a = 70.9 + .59*sin(.028*x+i+side) - chip*.52
            b = 3.6+chip*.8+1.1*sin(.076*x+i*2+side)
            edge = [(side*a,0),(side*a,h-5-chip*.42),(side*(a-1.4),h-2.7-chip*.33),
                    (side*(a-b),h-.52),(side*(a-b-1.4),h)]
            edge.append((side*52,h+.14))
            profile.extend(edge if side<0 else reversed(edge))
        verts.extend((x,y0+y,z) for y,z in profile)
        # Reserve a lighter worn arris, dark groove and sidewall in the UV strip.
        levels = [-96,-78,-72,-67,-64,-52,52,64,67,72,78,96]
        tex.extend(((x+660)/1320,(224*i+112+t/.88)/H) for t in levels)
    for j in range(len(xs)-1):
        for k in range(12):
            a,b = j*12+k,j*12+(k+1)%12
            faces.append((a,a+12,b+12,b))
    faces.extend([tuple(range(12)),tuple(reversed(range(len(verts)-12,len(verts))))])
    obj = mesh_obj('Oak %02d'%(i+1),verts,faces,[oak,end])
    mesh = obj.data
    uv = mesh.uv_layers.new(name='Grain')
    for f in mesh.polygons:
        if f.index%12==11 or f.index>=len(faces)-2: f.material_index=1
        for idx in f.loop_indices:
            v = mesh.loops[idx].vertex_index
            x,y,z = verts[v]
            u,w = tex[v]
            if f.index>=len(faces)-2:
                u = (110+i*220+(y-y0)*1.4*(1 if x>0 else -1))/W
                w = (3960+z*1.4+(50 if x>0 else 0))/H
            elif f.index%12==11:
                w = (2150+i*200-(y-y0)*1.31)/H
            uv.data[idx].uv = (u,w)
    return top,y0

def stud(x,y,h):
    # A narrow contact stain around the shank, centred at the visible fastener.
    u,v = int((x+660)/1320*W), int(224*i+112+shift/.88)
    yy,xx = np.mgrid[-24:24,-24:24]
    pixels[v-24:v+24,u-24:u+24,:3] *= (1-.48*np.exp(-((xx-2)**2/200+(yy+1)**2/105)))[:,:,None]
    verts,fs = [],[]
    angle = rand(0,pi)
    n = 8
    for r,z in [(8,-2),(8,.06),(6.5,.35),(6.2,1.2),(4.8,2.3)]:
        for j in range(n):
            a = angle+2*pi*j/n
            verts.append((x+cos(a)*r,y+sin(a)*r,h+z))
    for k in range(4):
        for j in range(n):
            a,b = k*n+j,k*n+(j+1)%n
            fs.append((a,b,b+n,a+n))
    fs.extend([tuple(reversed(range(n))),tuple(range(4*n,5*n))])
    obj = mesh_obj('Peg',verts,fs,[rim,iron])
    for f in obj.data.polygons: f.material_index = int(f.index>=16 and f.index!=32)
    return obj

pegs = []
for i in range(9):
    h,y = plank(i)
    for side in (-1,1):
        x = side*rand(565,577)
        for shift in ([-36,36] if i%3==2 else [rand(-18,18)]):
            pegs.append(stud(x,y+shift,h+.5*sin(x*.016+i)))
# Consolidate the small hardware into one draw group.
for obj in pegs: obj.select_set(True)
bpy.context.view_layer.objects.active = pegs[0]
bpy.ops.object.join()
pegs[0].name = 'Forged pegs'
bpy.ops.object.select_all(action='DESELECT')
# Cross cleats under the two rows of pegs hold the individual boards together.
for x in (-5.70,5.70):
    bpy.ops.mesh.primitive_cube_add(size=1,calc_uvs=False,location=(x,0,-.074))
    cleat=bpy.context.object
    cleat.name='Oak cleat'
    cleat.dimensions=(.68,12.70,.148)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    cleat.data.materials.append(end)
    cleat.modifiers.new('Roundover','BEVEL').width=.038
    bpy.ops.object.modifier_apply(modifier='Roundover')
    bpy.ops.object.select_all(action='DESELECT')
for obj in scene.objects:
    obj.location.z += .148
img = bpy.data.images.new('Oak grain',W,H,alpha=False)
img.pixels.foreach_set(pixels.ravel())
img.pack()
tex = oak.node_tree.nodes.new('ShaderNodeTexImage')
tex.image = img
tex.location = (-460,160)
oak.node_tree.links.new(tex.outputs['Color'],bsdf.inputs['Base Color'])
for area in bpy.context.screen.areas:
    if area.type == 'VIEW_3D':
        area.spaces.active.shading.color_type = 'TEXTURE'
        area.spaces.active.region_3d.view_distance = 17
bpy.ops.wm.save_as_mainfile(filepath=str(src/'OakTable.blend'))
bpy.ops.export_scene.gltf(filepath=str(out/'oak_table.glb'),export_format='GLB',export_image_format='AUTO',export_yup=True)
