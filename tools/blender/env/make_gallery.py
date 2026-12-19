"""Blender 4.5 -b -P tools/blender/env/make_gallery.py -- display_case"""
from pathlib import Path
import sys
from math import pi,sin,cos,tau
import bpy
from mathutils import Vector

sys.path.insert(0,str(Path(__file__).resolve().parent))
bpy.ops.wm.read_factory_settings(use_empty=True)
from env_publish import finish,publish,black,gold,white

kind=sys.argv[-1]
glass=finish('glass',(.49,.79,.93),.04,.1)
glass.node_tree.nodes.get('Principled BSDF').inputs['Alpha'].default_value=.2
velvet=finish('Claret velvet',(.38,.012,.029),0,.91)


def box(x,y,z,w,d,h,mat,b=.007):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x,y,z))
    obj=bpy.context.object
    obj.scale=(w,d,h)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    obj.data.materials.append(mat)
    edge=obj.modifiers.new('Soft corners','BEVEL')
    edge.width=min(b,min(w,d,h)*.46)
    edge.segments=3 if b>.02 else 1
    obj.modifiers.new('Normals','WEIGHTED_NORMAL')
    return obj


def turn(x,y,profile,mat,n=28):
    verts=[(x+r*cos(tau*j/n),y+r*sin(tau*j/n),z) for z,r in profile for j in range(n)]
    faces=[]
    for i in range(len(profile)-1):
        for j in range(n):
            a=i*n+j
            b=i*n+(j+1)%n
            faces.append((a,b,b+n,a+n))
    mesh=bpy.data.meshes.new('Turned detail')
    mesh.from_pydata(verts,[],faces)
    mesh.materials.append(mat)
    for p in mesh.polygons:
        p.use_smooth=True
    ob=bpy.data.objects.new(mesh.name,mesh)
    bpy.context.collection.objects.link(ob)
    return ob


def stud(x,y,z,r,mat):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12,ring_count=6,radius=r,location=(x,y,z))
    bpy.context.object.data.materials.append(mat)


def plinth():
    anchor=box(0,0,.06,1.2,1.2,.12,black,.024)
    for z,w,h,mat in [(.135,1.17,.03,gold),(.18,1.12,.06,black),
                      (.515,1.02,.61,black),(.84,1.1,.04,gold),
                      (.9,1.2,.08,black),(.959,1.17,.038,gold),(.989,1.12,.022,velvet)]:
        box(0,0,z,w,w,h,mat,.012)
    for s in (-1,1):
        for i in range(-4,5):
            box(s*.513,i*.105,.514,.018,.021,.494,gold)
            if s==1 or abs(i)>2:
                box(i*.105,s*.513,.514,.021,.018,.494,gold)
    box(0,-.528,.535,.53,.043,.244,gold)
    box(0,-.551,.535,.497,.013,.214,black)
    for i in (-1,1):
        for j in (-1,1):
            stud(i*.218,-.561,.535+j*.076,.011,gold)
    box(0,-.563,.559,.309,.01,.012,gold)
    box(0,-.563,.506,.221,.01,.008,gold)
    return anchor


if kind=='display_case':
    anchor=box(0,0,.026,1.4,1.4,.052,black,.012)
    box(0,0,.063,1.375,1.375,.023,gold)
    box(0,0,.08,1.302,1.302,.01,velvet)
    for s in (-1,1):
        for j in (-1,1):
            x,y=s*.655,j*.655
            box(x,y,.724,.038,.038,1.31,gold)
            for z in (.127,1.319):
                box(x,y,z,.08,.08,.098,black)
                box(x,y,z,.09,.09,.027,gold)
        for z,mat in ((1.36,black),(1.39,gold)):
            box(s*.656,0,z,.069,1.38,.02,mat)
            box(0,s*.656,z,1.239,.069,.02,mat)
    box(0,0,.723,1.314,1.314,1.298,glass,.016)
    box(0,-.669,.126,.22,.037,.104,gold)
    stud(0,-.683,.124,.017,black)
elif kind in ('museum_plinth','pickup_pedestal'):
    anchor=plinth()
    if kind=='pickup_pedestal':
        turn(0,0,[(1,.495),(1.014,.514),(1.04,.514),(1.058,.482)],gold,48)
        turn(0,0,[(1.04,.48)]+[(1.46+.48*sin(i*pi/32),.48*cos(i*pi/32))
             for i in range(16)],glass,48)
        turn(0,0,[(1.91,.163),(1.948,.094),(1.95,.036)],gold)
        stud(0,0,1.975,.052,gold)
elif kind=='museum_bench':
    anchor=box(0,0,.293,1.94,.584,.114,black,.024)
    box(0,0,.31,1.954,.594,.021,gold)
    box(0,0,.395,2,.635,.11,velvet,.05)
    for s in (-1,1):
        for t in (-1,1):
            x,y=s*.841,t*.211
            turn(x,y,[(0,.064),(.02,.067),(.041,.047),(.072,.041),
                      (.131,.028),(.209,.052),(.236,.052)],gold)
        for i in range(-9,10):
            stud(i*.1,s*.308,.378,.011,gold)
elif kind=='stanchion_rope':
    for x in (-.85,.85):
        anchor=turn(x,0,[(0,.166),(.024,.166),(.039,.157),(.069,.084),
            (.083,.058),(.14,.042),(.174,.032),(.768,.032),(.784,.045),
            (.796,.045),(.81,.034),(.851,.051),(.87,.043)],gold)
        stud(x,0,.905,.064,gold)
    curve=bpy.data.curves.new('Velvet cord','CURVE')
    curve.dimensions='3D'
    curve.bevel_depth=.032
    curve.bevel_resolution=3
    spline=curve.splines.new('POLY')
    spline.points.add(40)
    for i,p in enumerate(spline.points):
        t=i/20-1
        p.co=(t*.837,0,.532+.278*t*t,1)
    ob=bpy.data.objects.new('Velvet cord',curve)
    bpy.context.collection.objects.link(ob)
    curve.materials.append(velvet)
elif kind in ('chandelier','wall_sconce'):
    from gallery_lights import build
    anchor=build(kind,gold,black,white,glass)
else:
    from gallery_frames import build
    anchor=build(kind,gold,black,white)

bpy.context.view_layer.update()
pts=[ob.matrix_world@Vector(p) for ob in bpy.context.scene.objects for p in ob.bound_box]
low=Vector([min(v[i] for v in pts) for i in range(3)])
high=Vector([max(v[i] for v in pts) for i in range(3)])
mid=(low+high)/2
size=high-low
# The pickup dome is decorative. The existing pedestal owns collision.
h=1 if kind=='pickup_pedestal' else size.z
boxes=[dict(type='box',center=[round(mid.x,4),round(low.z+h/2,4),round(-mid.y,4)],
            size=[round(size.x,4),round(h,4),round(size.y,4)],rotY=0)]
camera=mid+Vector((.93,-2.23,.79))*max(size)
publish(kind,anchor,boxes,8000,mid,camera,levels=2)
