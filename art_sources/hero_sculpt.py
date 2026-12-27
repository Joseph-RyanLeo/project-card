"""两位英雄共用的曲面工具。局部坐标依原画为向右、向后、向下，绘色用线性空间。"""
from math import sin, cos, pi, tau, sqrt, exp, copysign, asin
from functools import lru_cache
from mathutils import Vector as V
import bpy
import bmesh


def sat(t):
    return max(0., min(1., t))


def bell(x, r):
    return exp(-(x/r)**2)


@lru_cache(None)
def srgb(h):
    vals = [int(h[i:i+2], 16)/255. for i in (0,2,4)]
    return V([c/12.92 if c <= .04045 else ((c+.055)/1.055)**2.4 for c in vals])


def rgb(c):
    return srgb(c) if isinstance(c, str) else c


def mix(a, b, t):
    return rgb(a).lerp(rgb(b), sat(t))


def ramp(keys, x):
    if x <= keys[0][0]:
        return rgb(keys[0][1])
    for (a,u), (b,v) in zip(keys, keys[1:]):
        if x <= b:
            return mix(u, v, (x-a)/(b-a))
    return rgb(keys[-1][1])


def spline(keys, u, loop=False):
    """按控制点顺序插值。颜色与截面独立，允许按同一参数绘制发丝。"""
    size = len(keys)
    i = min(int(u), size-1 if loop else size-2)
    t = u-i
    a,b,c,d = (keys[k%size if loop else min(size-1,max(0,k))] for k in (i-1,i,i+1,i+2))
    return tuple(y + .5*t*((z-x)+t*((2*x-5*y+4*z-w)+t*(3*(y-z)+w-x)))
                 for x,y,z,w in zip(a,b,c,d))


def profile(keys, d):
    """非等距截面的一阶连续插值，用于头骨和颈部。"""
    for i in range(len(keys)-1):
        if keys[i+1][0] >= d:
            break
    a,b,c,e = [keys[max(0,min(len(keys)-1,j))] for j in (i-1,i,i+1,i+2)]
    h = c[0]-b[0]
    t = sat((d-b[0])/h)
    s = t*t*(3-2*t)
    return tuple(y+(z-y)*s + h*t*(1-t)*((1-t)*(z-x)/(c[0]-a[0])-t*(w-y)/(e[0]-b[0]))
                 for x,y,z,w in list(zip(a,b,c,e))[1:])


def bridge(faces, a, b):
    n = len(a)
    faces.extend((a[i-1],a[i],b[i],b[i-1]) for i in range(n))


class Sculpt:
    def __init__(self, label, transform):
        self.transform = transform
        self.objects = []
        self.mat = bpy.data.materials.new(label + ' · 手绘')
        self.mat.diffuse_color = (1,1,1,1)
        self.mat.use_nodes = True
        nd = self.mat.node_tree.nodes
        bs = next(n for n in nd if n.type=='BSDF_PRINCIPLED')
        bs.inputs['Roughness'].default_value = .59
        bs.inputs['Specular IOR Level'].default_value = .12
        attr = nd.new('ShaderNodeVertexColor')
        attr.layer_name = 'Col'
        attr.location = (-520,290)
        self.mat.node_tree.links.new(attr.outputs[0], bs.inputs['Base Color'])

    def mesh(self, name, points, faces, colors):
        me = bpy.data.meshes.new(name)
        me.from_pydata([self.transform(*p) for p in points], [], faces)
        col = me.color_attributes.new(name='Col', type='FLOAT_COLOR', domain='POINT')
        col.data.foreach_set('color',[u for c in colors for u in (*rgb(c),1.)])
        me.color_attributes.active_color = col
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        if bm.calc_volume(signed=True)<0:
            bmesh.ops.reverse_faces(bm, faces=list(bm.faces))
        bm.to_mesh(me)
        bm.free()
        me.polygons.foreach_set('use_smooth',[True]*len(me.polygons))
        me.materials.append(self.mat)
        me.update()
        ob = bpy.data.objects.new(name,me)
        bpy.context.scene.collection.objects.link(ob)
        self.objects.append(ob)
        return ob

    def rings(self, name, rows, colors, strip=False):
        n = len(rows[0])
        pts = [p for row in rows for p in row]
        faces = []
        for i in range(0,len(pts)-n,n):
            bridge(faces, range(i,i+n), range(i+n,i+2*n))
        for k in (0,len(pts)-n):
            if strip:
                faces.extend((k+i,k+i+1,k+n-2-i,k+n-1-i) for i in range(n//2-1))
            else:
                faces.append(tuple(range(k,k+n)))
        return self.mesh(name, pts, faces, [c for row in colors for c in row])

    def loft(self, name, keys, colors, n=26, sub=3, expo=1):
        rows, cols = [], []
        for k in range((len(keys)-1)*sub+1):
            x,y,d,w,h = spline(keys,k/sub)
            row, pal = [], []
            for i in range(n):
                a = tau*i/n
                p = (x+w*copysign(abs(sin(a))**expo,sin(a)), y-h*copysign(abs(cos(a))**expo,cos(a)),d)
                row.append(p)
                pal.append(colors(*p,a) if callable(colors) else colors)
            rows.append(row)
            cols.append(pal)
        return self.rings(name, rows, cols)

    def sweep(self, name, keys, axis, color, sub=3, n=12, shape=None):
        rows, cols = [], []
        steps = (len(keys)-1)*sub
        for k in range(steps+1):
            t, u = k/steps, k/sub
            p = spline(keys,u)
            mid = V(p[:3])
            along = V(spline(keys,min(len(keys)-1,u+.17))[:3])-V(spline(keys,max(0,u-.17))[:3])
            outward = V(axis(t) if callable(axis) else axis)
            lateral = along.cross(outward).normalized()
            normal = lateral.cross(along).normalized()
            row, pal = [], []
            for j in range(n):
                a = tau*j/n
                l,b = shape(t,a) if shape else (sin(a),cos(a))
                point = mid + lateral*(l*max(.12,p[3])) + normal*(b*max(.12,p[-1]))
                row.append(point)
                pal.append(color(t,a,point) if callable(color) else color)
            rows.append(row)
            cols.append(pal)
        return self.rings(name,rows,cols)

    def ear(self, name, side, outline, origin, sections, steps, tint):
        """耳轮绕耳甲腔向内翻，耳背随侧视角向后退。"""
        rows, cols = [], []
        for size, off, color in sections:
            row, pal = [], []
            for i in range(len(outline)*steps):
                x,y,d = spline(outline,i/steps,True)
                x0,y0,d0 = origin
                p = V((x0+(x-x0)*size, y0+(y-y0)*size, d0+(d-d0)*size))
                shift, c = tint(p, size, off, color)
                row.append(((p.x+shift.x)*side, p.y+shift.y, p.z+shift.z))
                pal.append(c)
            rows.append(row)
            cols.append(pal)
        return self.rings(name,rows,cols)


class Portrait:
    """方形拓扑过渡到眼睑和唇线的同心环。每个洞口与脸、眼球或口腔共边。"""
    def __init__(self, sculpt, label, skull, front, paint):
        self.sculpt, self.label = sculpt, label
        self.skull, self.front, self.paint = skull, front, paint
        self.points, self.faces, self.cols = [], [], []

    def vertex(self, x, y, d, c):
        self.points.append((x,y,d))
        self.cols.append(c)
        return len(self.points)-1

    def cap(self, ring, center):
        self.faces.extend((ring[i-1],ring[i],center) for i in range(len(ring)))

    def build(self, xs, ds, cuts, sidepaint):
        previous, index = [], {}
        for d in ds:
            w, axis, back, depth, power = self.skull(d)
            row = []
            limit = min(xs[-1], w*.945)
            for u in xs:
                if any(l < u < r and top < d < bottom for l,r,top,bottom,_ in cuts):
                    row.append(None)
                    continue
                x = u*limit/xs[-1]
                index[u,d] = self.vertex(x,self.front(x,d),d,self.paint(x,d))
                row.append(index[u,d])
            # 颧骨转向耳后。外侧渐疏，留出更多面给鼻翼和唇线。
            angle = asin(limit/w)
            for j in range(1,40):
                if j<=8:
                    a = angle+(pi/2-angle)*j/8
                elif j<=32:
                    a = pi/2+pi*(j-8)/24
                else:
                    a = 1.5*pi+(pi/2-angle)*(j-32)/8
                x = w*sin(a)
                y = self.front(x,d) if j <= 8 or j >= 32 else axis-back*cos(a)
                row.append(self.vertex(x,y,d,sidepaint(x,y,d)))
            if previous:
                for j in range(len(row)):
                    f = (previous[j-1],previous[j],row[j],row[j-1])
                    if None not in f:
                        self.faces.append(f)
            else:
                self.faces.append(tuple(row))
            previous = row
        self.faces.append(tuple(previous))
        for l,r,top,bottom,draw in cuts:
            outer = ([index[x,top] for x in xs if l<=x<r]
                     +[index[r,d] for d in ds if top<=d<bottom]
                     +[index[x,bottom] for x in reversed(xs) if l<x<=r]
                     +[index[l,d] for d in reversed(ds) if top<d<=bottom])
            draw(outer,l,r,top,bottom)
        return self.sculpt.mesh(self.label,self.points,self.faces,self.cols)

    def inset(self, outer, border, rings):
        """先从周边往内插值到轮廓，再在轮廓上翻出厚度。"""
        rim = outer
        for params in rings:
            row = []
            for k, idx in enumerate(outer):
                ox,_,od = self.points[idx]
                row.append(self.vertex(*border(ox,od,*params)))
            bridge(self.faces,rim,row)
            rim = row
        return rim

    def eye(self, outer, side, box, shape, lens, eyelid, iris, palette, white):
        """眼白、虹膜、瞳孔都在同一角膜曲面上，虹膜按实际眼睑边界裁切。"""
        l,r,top,bottom = box
        def rim_point(ox,od,*param):
            u = (ox-(r+l)/2)*2/(r-l)*side
            v = (od-(top+bottom)/2)*2/(bottom-top)
            inv = 1/sqrt(u*u+v*v)
            a, b = u*inv, v*inv
            x,d = shape(a,b)
            y = lens(x,d)
            x,y,d,c = eyelid(ox*side,od,x,y,d,a,b,*param)
            return x*side,y,d,c
        rim = self.inset(outer,rim_point,eyelid.rings)
        cx,cd,rx,rz = iris
        # 各射线按虹膜半径排环。上睑遮住虹膜时只保留可见的色带。
        last = rim
        for u in (1.4,1.12,1.017,.974,.89,.81,.72,.63,.56,.52,.39,.22):
            row = []
            for idx in rim:
                x,_,d = self.points[idx]
                dx, dz = x*side-cx, d-cd
                radius = sqrt((dx/rx)**2+(dz/rz)**2)
                t = min(u/radius,u/(u+.028*(1.45-u)+.025))
                if u>=1.12 and radius>u:
                    t += (.65 if u>1.2 else .17)*(1-t)
                x, d = cx+t*dx, cd+t*dz
                c = palette(radius*t,(x-cx)/rx,(d-cd)/rz,white(1-t,x,d))
                row.append(self.vertex(x*side,lens(x,d),d,c))
            bridge(self.faces,last,row)
            last = row
        self.cap(last,self.vertex(cx*side,lens(cx,cd),cd,palette(0.,0.,0.,white(1,cx,cd))))

    def glint(self, side, lens, x, d, rx, rz, color):
        y = lens(x,d)
        self.sculpt.loft('眸光',[(side*x,y-.05,d-rz,.12,.11),
                           (side*x,y-.30,d-.6*rz,rx*.82,.54*rx),
                           (side*x,y-.32,d,rx,.63*rx),
                           (side*x,y-.23,d+.67*rz,rx*.79,.48*rx),
                           (side*x,y,d+rz,.12,.11)],color,n=10,sub=2)


def lock(sc, name, points, axis, colors, facets=.44, roll=0., sub=4, n=20):
    """发束沿曲线变截面。顶棱、发丝反光和阴面随截面一起扭转。"""
    def shape(t,a):
        q = a%(pi/2)
        h = a+.145*facets*sin(4*q+pi)+roll*t
        r = 1.-facets*(1.-1./(abs(sin(h-roll*t))+abs(cos(h-roll*t))))
        return sin(h)*r, cos(h)*r
    def color(t,a,p):
        root, mid, high, low = colors
        base = mix(root,mid,sat((t+.04)*2.51))
        delta = (p-V(spline(points,t*(len(points)-1))[:3])).normalized()
        light = -.37*delta.x-.25*delta.y-.88*delta.z
        flank = sat(.5+.53*light+.13*sin(2*a))
        tint = mix(low,base,sat(.37+.63*flank))
        ridge = bell(sin(2*a),.17)
        glint = bell(t-.59,.43)*(.32*flank**1.5+.24*ridge*flank)
        glint += .09*max(0,sin(2*a+.2))**3*bell(t-.68,.27)
        glint += .25*sat((t-.8)*5)*flank
        return mix(tint,high,glint)
    return sc.sweep(name,points,axis,color,sub=sub,n=n,shape=shape)
