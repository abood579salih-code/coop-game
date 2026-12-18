"""Victorian cast-iron street lamp. Run with Blender 4.5 in background."""
import sys
from pathlib import Path
from math import sin, cos, pi
from mathutils import Vector
import bpy

sys.path.insert(0,str(Path(__file__).resolve().parent))
bpy.ops.wm.read_factory_settings(use_empty=True)
from env_publish import finish,publish,gold,black

iron=finish("Bottle green enamel",(.027,.062,.050),.78,.38)
edge=finish("Worn iron edges",(.071,.105,.080),.77,.42)
glass=finish("Honey opal glass",(.45,.31,.13),.24,.21)

def mesh_object(name,verts,faces,mat):
    me=bpy.data.meshes.new(name)
    me.from_pydata(verts,[],faces)
    me.update()
    ob=bpy.data.objects.new(name,me)
    bpy.context.collection.objects.link(ob)
    me.materials.append(mat)
    return ob

def turned(name,profile,mat,n=32,flutes=0,x=0,y=0):
    v=[]
    for z,r,depth in profile:
        for j in range(n):
            a=2*pi*j/n
            rr=r-depth*(.5+.5*cos(flutes*a)) if flutes else r
            v.append((x+rr*cos(a),y+rr*sin(a),z))
    f=[tuple(reversed(range(n)))]
    for i in range(len(profile)-1):
        for j in range(n):
            k=i*n+j
            q=i*n+(j+1)%n
            f.append((k,q,q+n,k+n))
    f.append(tuple((len(profile)-1)*n+j for j in range(n)))
    ob=mesh_object(name,v,f,mat)
    for p in ob.data.polygons[1:-1]:
        p.use_smooth=True
    return ob

def box(name,loc,scale,mat):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc)
    ob=bpy.context.object
    ob.name=name
    ob.scale=scale
    ob.data.materials.append(mat)
    return ob

def pipe(name,points,radii,mat,sides=8):
    v=[]
    for i,p in enumerate(points):
        t=Vector(points[min(i+1,len(points)-1)])-Vector(points[max(0,i-1)])
        t.normalize()
        u=t.cross(Vector((0,1,0))).normalized()
        w=t.cross(u).normalized()
        for j in range(sides):
            a=2*pi*j/sides
            v.append(Vector(p)+radii[i]*(cos(a)*u+sin(a)*w))
    f=[]
    for i in range(len(points)-1):
        for j in range(sides):
            k=i*sides+j
            q=i*sides+(j+1)%sides
            f.append((k,q,q+sides,k+sides))
    f.extend([tuple(reversed(range(sides))),tuple((len(points)-1)*sides+j for j in range(sides))])
    ob=mesh_object(name,v,f,mat)
    for p in ob.data.polygons:
        p.use_smooth=True
    return ob

anchor=box("Square plinth",(0,0,.12),(.80,.80,.24),iron)
turned("Pedestal",[(.22,.41,0),(.30,.41,0),(.36,.34,0),(.44,.32,0),
    (1.25,.26,0),(1.36,.32,0),(1.45,.32,0),(1.51,.23,0),(1.63,.20,0)],iron,32)
turned("Fluted pedestal",[(.47,.325,0),(.58,.322,.018),(1.18,.272,.018),(1.27,.265,0)],iron,48,12)
turned("Fluted shaft",[(1.55,.21,0),(1.75,.18,.013),(5.62,.105,.009),(5.85,.14,0)],iron,48,12)
for z,r in [(.33,.415),(1.40,.325),(1.58,.22),(1.78,.19),(5.57,.13),(5.79,.16)]:
    turned("Bead moulding",[(z-.035,r-.012,0),(z-.018,r,0),(z+.018,r,0),(z+.035,r-.012,0)],edge,24)
turned("Capital",[(5.82,.14,0),(5.95,.22,0),(6.04,.22,0),(6.10,.15,0),
    (6.33,.14,0),(6.43,.19,0),(6.51,.13,0),(6.62,.08,0)],iron,24)
turned("Finial",[(6.55,.08,0),(6.67,.12,0),(6.78,.07,0),(6.87,.015,0)],gold,16)

# Cubic Bezier swan neck, sampled in the vertical plane.
def bezier(a,b,c,d,n):
    return [tuple((1-t)**3*a[k]+3*(1-t)**2*t*b[k]+3*(1-t)*t*t*c[k]+t**3*d[k]
        for k in range(3)) for t in (i/n for i in range(n+1))]
pts=bezier((0,0,6.22),(.25,0,7.94),(1.82,0,7.94),(1.82,0,6.95),20)
pipe("Swan neck",pts,[.079-.023*i/20 for i in range(21)],iron,10)
pts=bezier((.08,0,5.97),(.75,0,5.98),(.95,0,6.68),(.66,0,6.83),14)
pipe("Scroll bracket",pts,[.047]*15,edge)
pts=[(.66+.15*(1-i/20)*sin(i*1.7*pi/20),0,6.68+.15*(1-i/20)*cos(i*1.7*pi/20)) for i in range(21)]
pipe("Scroll curl",pts,[.032]*21,iron,6)
x=1.82
turned("Lantern hanger",[(6.83,.075,0),(6.91,.095,0),(6.99,.06,0)],gold,16,x=x)
turned("Roof",[(6.55,.44,0),(6.61,.44,0),(6.70,.31,0),(6.83,.19,0),(6.87,.09,0)],iron,4,x=x)
turned("Roof rim",[(6.54,.445,0),(6.58,.445,0)],gold,4,x=x)
# Four glazed panels and corner struts.
bottom=5.53
top=6.55
v=[]
for z,r in [(bottom,.23),(top,.38)]:
    for j in range(4):
        a=pi/4+j*pi/2
        v.append((x+r*cos(a),r*sin(a),z))
mesh_object("Glazed lantern panels",v,[(j,(j+1)%4,(j+1)%4+4,j+4) for j in range(4)],glass)
for j in range(4):
    pipe("Corner frame",[v[j],v[j+4]],[.031,.038],iron,6)
turned("Lantern foot",[(5.36,.10,0),(5.44,.19,0),(5.49,.29,0),(5.55,.29,0)],iron,4,x=x)
turned("Foot gilding",[(5.50,.30,0),(5.54,.30,0)],gold,4,x=x)
turned("Drop",[(5.23,.012,0),(5.31,.09,0),(5.40,.065,0)],gold,12,x=x)
# Small flange fasteners.
for xx in (-.30,.30):
    for yy in (-.30,.30):
        turned("Anchor bolt",[(.24,.047,0),(.29,.047,0)],edge,6,x=xx,y=yy)
for ob in bpy.context.scene.objects:
    ob.scale.z*=7.5/7.684785366
    ob.location.z*=7.5/7.684785366
publish('streetlamp_iron',anchor,[dict(type='box',center=[0,3,0],size=[.4,6,.4],rotY=0)],5000,(0,0,3.75),(3,-14,5),levels=2)
