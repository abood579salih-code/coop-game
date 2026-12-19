"""Blender 4.5 -b -P tools/blender/env/make_stairs.py -- baluster"""
import bpy
from math import pi, sin, cos, tau
import sys
from pathlib import Path

sys.path.insert(0,str(Path(__file__).resolve().parent))
bpy.ops.wm.read_factory_settings(use_empty=True)
from env_publish import finish, publish, white, gold

kind=sys.argv[-1]
walnut=finish('Polished walnut',(.14,.047,.021),0,.43)
inset=finish('Burr walnut',(.30,.114,.042),0,.51)


def block(x,y,z,w,d,h,mat,b=.003):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x,y,z))
    obj=bpy.context.object
    obj.scale=(w,d,h)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    obj.data.materials.append(mat)
    edge=obj.modifiers.new("Soft corners","BEVEL")
    edge.width=b
    edge.segments=1
    obj.modifiers.new("Normals","WEIGHTED_NORMAL")
    return obj


def spun(profile,mat,n=16):
    verts=[(r*cos(tau*j/n),r*sin(tau*j/n),z) for z,r in profile for j in range(n)]
    faces=[tuple(reversed(range(n))),tuple(range(len(verts)-n,len(verts)))]
    for i in range(len(profile)-1):
        for j in range(n):
            a=i*n+j
            b=i*n+(j+1)%n
            faces.append((a,b,b+n,a+n))
    mesh=bpy.data.meshes.new('Lathe')
    mesh.from_pydata(verts,[],faces)
    mesh.materials.append(mat)
    for p in list(mesh.polygons)[2:]:
        p.use_smooth=True
    ob=bpy.data.objects.new('Turned detail',mesh)
    bpy.context.collection.objects.link(ob)
    return ob


def extrude(section,mat):
    n=len(section)
    verts=[(x,y,z) for x in (-1,1) for y,z in section]
    faces=[tuple(reversed(range(n))),tuple(range(n,2*n))]
    for i in range(n):
        j=(i+1)%n
        faces.append((i,j,j+n,i+n))
    mesh=bpy.data.meshes.new('Running moulding')
    mesh.from_pydata(verts,[],faces)
    mesh.materials.append(mat)
    ob=bpy.data.objects.new('Continuous section',mesh)
    bpy.context.collection.objects.link(ob)
    return ob


if kind=='baluster':
    anchor=block(0,0,.066,.092,.092,.132,walnut)
    block(0,0,.858,.086,.086,.124,walnut)
    spun([(.128,.045),(.151,.045),(.158,.034),(.173,.032),(.195,.045),
          (.213,.047),(.228,.042),(.247,.027),(.283,.021),(.446,.015),
          (.515,.022),(.571,.039),(.605,.043),(.633,.037),(.648,.025),
          (.662,.026),(.68,.04),(.693,.039),(.705,.022),(.742,.017),
          (.78,.028),(.792,.042),(.801,.042)],walnut,20)
    for z,r in [(.143,.046),(.671,.041),(.792,.044)]:
        spun([(z-.008,r),(z-.005,r+.002),(z+.005,r+.002),(z+.008,r)],gold)
    target,camera=(0,0,.46),(.65,-1.65,.69)
elif kind=='newel_post':
    anchor=block(0,0,.426,.151,.151,.852,walnut,.006)
    for z,w,h,mat in [(.066,.21,.132,walnut),(.146,.192,.029,gold),
                      (.18,.177,.044,walnut),(.777,.177,.04,walnut),
                      (.807,.195,.02,gold),(.84,.211,.05,walnut)]:
        block(0,0,z,w,w,h,mat)
    for s in (-1,1):
        block(s*.077,0,.483,.009,.101,.478,inset)
        block(0,s*.077,.483,.101,.009,.478,inset)
        for t in (-1,1):
            block(s*.082,t*.053,.483,.008,.009,.495,walnut)
            block(t*.053,s*.082,.483,.009,.008,.495,walnut)
    spun([(.864,.059),(.88,.062),(.899,.032),(.91,.035)],gold,16)
    spun([(.971+.071*sin(i*pi/12),.071*cos(i*pi/12)) for i in range(-5,6)],gold,20)
    target,camera=(0,0,.52),(.86,-1.86,.86)
elif kind=='handrail_2m':
    side=[(.042,0),(.045,.004),(.045,.012),(.036,.018),(.036,.029),
          (.046,.036),(.051,.043),(.051,.055)]
    arc=[(.051*cos(pi*i/60),.055+.025*sin(pi*i/60)) for i in range(1,60)]
    anchor=extrude(side+arc+[(-y,z) for y,z in reversed(side)],walnut)
    for s in (-1,1):
        extrude([(s*.036,.019),(s*.037,.019),(s*.037,.024),(s*.036,.024)][::s],gold)
    target,camera=(0,0,.04),(2.56,-2.84,1.15)
elif kind=='tread_nosing':
    arc=[(-.265/2-.0125*cos(pi*i/64),.15+.02*sin(pi*i/64)) for i in range(32,-33,-1)]
    anchor=extrude([(-.116,0),(.145,0),(.145,.17)]+arc+[(-.116,.13)],white)
    extrude([(-.1162,.107),(-.116,.107),(-.116,.115),(-.1162,.115)],gold)
    bpy.ops.mesh.primitive_cylinder_add(vertices=32,radius=.009,depth=1.89,
        location=(0,.109,.179),rotation=(0,pi/2,0))
    bpy.context.object.data.materials.append(gold)
    for s in (-1,1):
        block(.938*s,.109,.182,.025,.033,.024,gold)
    target,camera=(0,0,.085),(1.82,-3.27,1.65)
else:
    raise ValueError(kind)
publish(kind,anchor,[],1500,target,camera,levels=1)
