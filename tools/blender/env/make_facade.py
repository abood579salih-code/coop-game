"""Blender 4.5 -b -P tools/blender/env/make_facade.py -- sash_window"""
from pathlib import Path
import sys
import bpy
from math import sin,cos,pi

sys.path.insert(0,str(Path(__file__).resolve().parent))
bpy.ops.wm.read_factory_settings(use_empty=True)
from env_publish import finish, publish, gold

kind=sys.argv[-1]
stone=finish("Brownstone",(.45,.229,.135),0,.86)
trim=finish("Sandstone",(.77,.56,.34),0,.76)
wood=finish("Bottle green",(.028,.104,.087),.08,.52)
glass=finish("glass",(.081,.163,.22),.48,.12)
iron=finish("Forged iron",(.039,.045,.057),.71,.61)
red=finish("Oxblood",(.51,.031,.023),0,.81)


def box(x,depth,z,width,thickness,height,material,bevel=.006):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x,-depth,z))
    ob=bpy.context.object
    ob.scale=(width,thickness,height)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    ob.data.materials.append(material)
    if bevel:
        mod=ob.modifiers.new('Soft arris','BEVEL')
        mod.width=min(bevel,min(width,thickness,height)*.44)
        mod.segments=1
        ob.modifiers.new('Face normals','WEIGHTED_NORMAL')
    return ob


def fan(a,b,r,R,d,mat):
    verts=[(radius*cos(theta),-y,2.1+radius*sin(theta))
           for y in (.001,d) for theta,radius in [(a,r),(a,R),(b,R),(b,r)]]
    data=bpy.data.meshes.new("Fanlight")
    faces=[(3,2,1,0),(4,5,6,7)]+[(i,(i+1)%4,(i+1)%4+4,i+4) for i in range(4)]
    data.from_pydata(verts,[],faces)
    ob=bpy.data.objects.new('Fanlight',data)
    bpy.context.collection.objects.link(ob)
    data.materials.append(mat)


def window(arched):
    sill=box(0,.18,.065,2.44,.36,.13,trim,.018)
    box(0,.218,.158,2.51,.436,.056,stone)
    box(0,.041,1.135,2,.082,1.91,glass)
    for s in (-1,1):
        x=s*1.1
        for i in range(7):
            box(x,.123,.325+i*.273,.2,.246,.269,stone,.01)
        box(s*.992,.14,1.14,.067,.28,1.92,trim)
        box(s*.93,.119,1.14,.069,.11,1.92,wood)
        box(s*.32,.115,1.14,.036,.068,1.92,wood)
        box(x,.159,2.071,.31,.318,.107,trim)
        box(x,.174,.238,.278,.348,.094,trim)
    for z in (.224,.684,1.134,1.59,2.064):
        box(0,.121,z,1.87,.092,.083 if z==1.134 else .045,wood)
    box(0,.172,1.132,.122,.028,.061,gold)
    if arched:
        for i in range(36):
            a,b=i*pi/36,(i+1)*pi/36
            fan(a,b,.001,.92,.08,glass)
            fan(a,b,.915,.985,.167,wood)
            fan(a,b,1.16,1.22,.267,trim)
            fan(a,b,.21,.25,.142,wood)
        for i in range(13):
            a,b=i*pi/13,(i+1)*pi/13
            fan(a+.002,b-.002,.986,1.17,.291 if i==6 else .222,trim if i==6 else stone)
        for i in range(1,8):
            a=i*pi/8
            fan(a-.021,a+.021,.014,.918,.139,wood)
    else:
        for z,w,d,h,mat in [(2.175,2.43,.28,.109,stone),(2.26,2.51,.33,.061,trim),
                            (2.337,2.58,.38,.096,stone)]:
            box(0,d/2,z,w,d,h,mat,.012)
        for i in range(-7,8):
            box(i*.15,.154,2.177,.076,.075,.093,trim)
    return sill


boxes=[]
if kind in ('sash_window','arched_window'):
    anchor=window(kind=='arched_window')
    height=3.32 if kind=='arched_window' else 2.385
    camera=(2.42,-6.55,2.52)
elif kind in ('cornice_2m','string_course_2m'):
    # Exact tile width. Only bevel the projecting profile, never the seam.
    cornice=kind=='cornice_2m'
    height=.6 if cornice else .27
    profile=[(0,.139),(.11,.139),(.17,.115),(.26,.115),(.29,.188),(.37,.188),
             (.40,.164),(.63,.164),(.67,.224),(.75,.246),(.81,.285),(.88,.318),(1,.318)]
    for i,((z,d),(top,e)) in enumerate(zip(profile,profile[1:])):
        depth=max(d,e)*(1.28 if cornice else .78)
        anchor=box(0,depth/2,(top+z)*height/2,2,depth,(top-z)*height,
                   trim if i in (1,4,8,10) else stone,0)
    for i in range(20):
        x=-.95+i*.1
        box(x,.212 if cornice else .137,height*.518,.065,.081 if cornice else .036,
            height*.228,trim,.004)
    if cornice:
        for x in (-.75,-.25,.25,.75):
            box(x,.217,.206,.14,.196,.341,stone,.014)
            box(x,.25,.348,.157,.205,.071,trim)
            box(x,.307,.202,.078,.036,.19,trim)
    camera=(1.45,-3.63,1.13)
else:
    from storefront import build
    anchor=build(kind,box,stone,trim,wood,glass,iron,gold,red)
    height=4
    camera=(3.4,-8.8,3.7)
    if kind=='shopfront_4m':
        boxes=[dict(type='box',center=[x,1.48,1.10],size=[.085,2.96,.085],rotY=0)
               for x in (-1.85,1.85)]
    else:
        boxes=[dict(type='box',center=[0,.255,.525],size=[2.4,.51,1.05],rotY=0)]
publish(kind,anchor,boxes,6000,(0,-.16,height/2),camera,levels=2)
