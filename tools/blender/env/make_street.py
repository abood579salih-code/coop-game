"""Blender 4.5 -b -P tools/blender/env/make_street.py -- traffic_cone"""
from pathlib import Path
import sys
import bpy
from math import sin,cos,pi,tau
from mathutils import Vector

sys.path.insert(0,str(Path(__file__).resolve().parent))
bpy.ops.wm.read_factory_settings(use_empty=True)
from env_publish import finish,publish
kind=sys.argv[-1]
iron=finish('Patinated iron',(.046,.066,.063),.71,.54)
metal=finish('Worn nickel',(.44,.47,.49),.81,.43)
red=finish('Vermilion enamel',(.66,.049,.015),.26,.37)
blue=finish('Postal blue',(.027,.137,.32),.38,.42)
cream=finish('Ivory',(.89,.83,.67),.07,.66)
wood=finish('Weathered oak',(.38,.157,.058),.04,.67)


def box(x,y,z,w,d,h,mat,b=.005):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x,y,z))
    ob=bpy.context.object
    ob.scale=(w,d,h)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    ob.data.materials.append(mat)
    if b:
        edge=ob.modifiers.new("Cast edge","BEVEL")
        edge.width=min(b,min(w,d,h)*.47)
        edge.segments=1
        ob.modifiers.new("Weighted normals","WEIGHTED_NORMAL")
    return ob


def turn(profile,mat,n=32):
    verts=[(r*cos(j*tau/n),r*sin(j*tau/n),z) for z,r in profile for j in range(n)]
    faces=[]
    for i in range(len(profile)-1):
        for j in range(n):
            a=i*n+j
            b=i*n+(j+1)%n
            faces.append((a,b,b+n,a+n))
    mesh=bpy.data.meshes.new("Cast profile")
    mesh.from_pydata(verts,[],faces)
    mesh.materials.append(mat)
    ob=bpy.data.objects.new(mesh.name,mesh)
    bpy.context.collection.objects.link(ob)
    return ob


def ring(r,z,w,mat,n=32):
    return turn([(0,r), (z-.003,r),(z,r-.003),(z,r-w),(0,r-w)],mat,n)


if kind=='traffic_cone':
    orange=finish('Safety orange',(.98,.133,.012),.01,.58)
    anchor=box(0,0,.023,.44,.44,.046,iron,.019)
    turn([(.046,.198),(.068,.198),(.085,.173),(.324,.124)],orange)
    turn([(.324,.124),(.431,.102)],cream)
    turn([(.431,.102),(.514,.085)],orange)
    turn([(.514,.085),(.606,.066)],cream)
    turn([(.606,.066),(.728,.041),(.747,.044),(.75,.029),(.654,.029)],orange)
    turn([(.655,.029),(.09,.135)],iron)
    for x in (-.168,.168):
        for y in (-.168,.168):
            box(x,y,.05,.066,.066,.008,iron)
elif kind=='tree_grate':
    anchor=ring(.76,.042,.043,iron,48)
    ring(.445,.042,.036,iron,48)
    ring(.605,.035,.021,metal,48)
    for j in range(64):
        a=tau*j/64
        ob=box(.58*cos(a),.58*sin(a),.017,.285,.025,.034,iron,0)
        ob.rotation_euler.z=a
    for j in range(8):
        a=tau*j/8
        bpy.ops.mesh.primitive_cylinder_add(vertices=6,radius=.012,depth=.005,
            location=(.738*cos(a),.738*sin(a),.044))
        bpy.context.object.data.materials.append(metal)
else:
    if kind=='manhole_cover':
        anchor=ring(.411,.036,.03,iron,48)
        ring(.371,.034,.012,metal,48)
        bpy.ops.mesh.primitive_cylinder_add(vertices=48,radius=.382,depth=.026,location=(0,0,.013))
        bpy.context.object.data.materials.append(iron)
        for i in range(-5,6):
            for j in range(-5,6):
                if 3<i*i+j*j<=29:
                    tile=box(i*.059,j*.059,.029,.042,.015,.006,metal,0)
                    tile.rotation_euler.z=(-1)**(i+j)*pi/4
        ring(.102,.033,.011,metal)
        for i in range(8):
            a=tau*i/8
            box(.049*cos(a),.049*sin(a),.029,.065,.009,.006,metal,0).rotation_euler.z=a
    else:
        if kind in ('street_bench','mailbox','litter_bin','newspaper_box'):
            from street_boxes import build
        else:
            from street_iron import build
        anchor=build(kind,box,iron,metal,red,blue,cream,wood)

bpy.context.view_layer.update()
pts=[ob.matrix_world@Vector(p) for ob in bpy.context.scene.objects for p in ob.bound_box]
low=Vector([min(v[i] for v in pts) for i in range(3)])
high=Vector([max(v[i] for v in pts) for i in range(3)])
mid=(low+high)/2
size=high-low
boxes=[dict(type='box',center=[round(mid.x,4),round(mid.z,4),round(-mid.y,4)],
            size=[round(size.x,4),round(size.z,4),round(size.y,4)],rotY=0)]
camera=mid+Vector((.94,-2.1,1.83 if size.z<.1 else .86))*max(size)
publish(kind,anchor,boxes,3000,mid,camera,levels=1,preview_size=576)
