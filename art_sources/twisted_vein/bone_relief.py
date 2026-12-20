"""用隐式曲面雕塑颅骨，眼窝与鼻孔从面部直接挖出。仅使用 Blender 自带模块。"""
import bpy
import numpy as np
from build import V,geo,ry,rx,rz,rings

def union(a,b,r):
    return np.minimum(a,b)-np.maximum(0,r-np.abs(a-b))**2/(4*r)

def field(x,y,z):
    u=np.abs(x)
    def egg(i,j,k,w,d,h,e=2):
        return (((np.abs(i)/w)**e+(np.abs(j)/d)**e+(np.abs(k)/h)**e)**(1/e)-1)*np.minimum(np.minimum(w,d),h)
    # 额顶与枕部，前颅收窄到齿槽。
    skull=egg(u,y-6,z-11,44,44,42,2.16)
    skull=union(skull,egg(u,y+28,z-8,41,26,29,2.45),8)
    skull=union(skull,egg(u,y+42,z+15,26,15,14.5,3.5),7)
    # 颧骨和眉弓沿太阳穴向后收，内眉压低。
    q=y+49-.34*(u-21)
    skull=union(skull,egg(u-36,q-3,z+6-.11*(u-34),14,12,8.55,3.85),3.9)
    brow=24+.45*(u-18)-.014*(u-23)**2
    skull=union(skull,egg(u-22,q+3.4,z-brow,18.1,9,6.4,3.8),4.6)
    skull=union(skull,egg(u-37,q-1,z-10,6.5,10,17,3.0),5)
    skull=union(skull,egg(u,y+54,z+3,10,9,16,2.25),4)
    # 倾斜的上缘和近乎水平的眼底构成有表情的眼窝。
    top=17.6+.38*(u-15)
    mid=(top-.5)/2
    eye=egg(u-22,q+9,z-mid,13.7,25,mid+1.75,2.77)
    skull=-union(-skull,eye,2.9)
    # 鼻孔下端分叉。
    nose=egg(u,y+63,z+6,5.25-.24*np.clip(z+5,-7,8),17,9.4,2.35)
    nose=union(nose,egg(u-4.75,y+63,z+12,3.12,15,4.2,2.5),2.1)
    return -union(-skull,nose,1.9)

def surface(grid,origin,step):
    # 每个过零格点使用一个平均交点；环绕每条过零边连接其四个相邻格点。
    total=np.zeros((*grid.shape,3),dtype=np.float32)
    count=np.zeros(grid.shape,dtype=np.int16)
    quads=[]
    axes=np.eye(3,dtype=int)
    for i in range(3):
        other=np.roll(grid,-1,axis=i)
        index=np.array(np.where((grid<0)!=(other<0))).T
        a=grid[tuple(index.T)]
        b=other[tuple(index.T)]
        point=index+(a/(a-b))[:,None]*axes[i]
        j,k=axes[(i+1)%3],axes[(i+2)%3]
        cells=[index,index-j,index-j-k,index-k]
        for cell in cells:
            total[tuple(cell.T)]+=point
            count[tuple(cell.T)]+=1
        quads.append(cells)
    mask=count>0
    coords=origin+step*total[mask]/count[mask,None]
    lookup=np.zeros_like(count,dtype=int)
    lookup[mask]=np.arange(len(coords))
    faces=np.concatenate([np.stack([lookup[tuple(c.T)] for c in ring],axis=1) for ring in quads])
    return coords.tolist(),faces.tolist()

def sculpt():
    origin=np.array([-56,-68,-36])
    step=1.15
    axes=[np.arange(a,b,step,dtype=np.float32) for a,b in zip(origin,[56,61,55])]
    vertices,faces=surface(field(*np.ix_(*axes)),origin,step)
    skull=geo('Ivory relief',vertices,faces,'d1bbac',0,'round')
    bpy.context.view_layer.objects.active=skull
    for typ,params in [('SMOOTH',dict(iterations=3,factor=.64)),('DECIMATE',dict(ratio=.115,use_collapse_triangulate=True))]:
        mod=skull.modifiers.new(typ,typ)
        for name,value in params.items():setattr(mod,name,value)
        bpy.ops.object.modifier_apply(modifier=mod.name)
    # 局部深度用于顶点涂装，边缘留一圈骨色。
    mesh=skull.data
    ao=mesh.attributes.new('Hollow','FLOAT','POINT')
    for v in mesh.vertices:
        x,y,z=(v.co+skull.location)*100
        u=abs(x)
        q=y+49-.34*(u-21)
        depth=0
        if 6<u<36 and -2<z<26 and q<24:
            depth=min(1,max(0,(q+5)/9))*min(1,max(0,(23+.36*(u-15)-z)/3))*min(1,max(0,(z+2)/3))
        if u<9 and -17<z<5 and y<-42:
            depth=max(depth,min(1,max(0,(y+58)/6)))
        ao.data[v.index].value=depth
    tilt=ry(.024)@rx(-.29)
    centre=V((0,2,37.5))
    skull.location=centre*.01+tilt@skull.location
    mesh.transform(tilt.to_4x4())
    for x in (-22,-11.2,0,11.2,22):
        side=abs(x)/23
        pos=centre+tilt@V((x,-55+side*side*6,-28.7+side*2))
        m=tilt@rz(-x*.019)@ry(-x*.009)
        loops=[]
        for z,w,d in [(-7.7,4.6,4.1),(-5,5.42,5.3),(2,5.0,5.6),(6,4.1,5.7),(8.9,1.7,4.4)]:
            loops.append([pos+m@V((a*w*(1-.1*side),b*d,z)) for a,b in [(-1,-.66),(-.73,-1),(.73,-1),(1,-.66),(1,.7),(.7,1),(-.7,1),(-1,.7)]])
        rings('Ivory tooth',loops,'cdb6a6',.61,'round')
