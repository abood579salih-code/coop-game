"""Museum entrance. Anchor at (67,0,40). Keep the level's flush 2 × 3 m opening."""
import sys
from pathlib import Path
from math import pi, atan, sin, cos
import bpy

sys.path.insert(0,str(Path(__file__).resolve().parent))
bpy.ops.wm.read_factory_settings(use_empty=True)
from env_publish import white, black, gold, finish, publish
from ionic import column

stone = finish("Indiana limestone",(.71,.59,.44),0,.76)
bronze = finish("Aged bronze",(.16,.105,.054),.78,.45)
glass = finish("glass",(.085,.20,.24),.38,.19)


def box(x,d,z,w,depth,h,mat,angle=0,bevel=0):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x,-d,z))
    ob = bpy.context.object
    ob.scale=(w,depth,h)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    ob.rotation_euler.y=angle
    ob.data.materials.append(mat)
    if bevel:
        mod=ob.modifiers.new("Honed edge","BEVEL")
        mod.width=bevel
        mod.segments=2
    return ob


def boss(x,d,z,w,r,h,mat,angle=0):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12,ring_count=6,location=(x,-d,z))
    obj=bpy.context.object
    obj.scale=(w,r,h)
    obj.rotation_euler.y=angle
    obj.data.materials.append(mat)
    for poly in obj.data.polygons:
        poly.use_smooth=True


boxes=[]
for x in (-3.55,-1.78,1.78,3.55):
    before=set(bpy.context.scene.objects)
    column(x,-2.16,stone,white,gold)
    for ob in set(bpy.context.scene.objects)-before:
        ob.location.z=.30+ob.location.z*4.4/4.7
        ob.scale.z*=4.4/4.7
    boxes.append(dict(type="box",center=[x,2.35,2.16],size=[.94,4.7,.94],rotY=0))

# Side landings taper to the street, leaving an unobstructed level approach.
for s in (-1,1):
    for i in range(3):
        box(s*2.83,2.83+i*.29,.05*(3-i),3.04,.29,.10*(3-i),stone,bevel=.018)
    boxes.append(dict(type="box",center=[s*2.83,.15,1.7775],size=[3.04,.30,3.555],rotY=0))
    box(s*2.83,1.3425,.15,3.04,2.685,.30,stone,bevel=.03)
    for x in (1.18,3.65):
        box(s*x,.11,2.35,.34,.22,4.7,stone,bevel=.022)
        for z in (.28,4.46):
            box(s*x,.15,z,.47,.30,.46,white,bevel=.02)
    # Folded-open bronze doors against the returns, with transom bars and kick plates.
    x=s*1.52
    box(x,.30,1.51,.98,.105,2.98,bronze,bevel=.018)
    for z,h in ((.68,.64),(1.87,1.52),(2.83,.19)):
        box(x,.362,z,.80,.04,h,gold,bevel=.013)
        box(x,.39,z,.73,.035,h-.07,glass if z>1 else bronze,bevel=.009)
    for dz in (1.53,2.15):
        box(x,.411,dz,.79,.034,.032,bronze)
    box(x,.413,1.87,.035,.032,1.5,bronze)
    box(x+s*.39,.455,1.24,.049,.082,.49,gold,bevel=.015)
    # Wall lantern, pierced gallery and four corner stiles.
    x=s*2.63
    box(x,.12,2.64,.24,.24,.66,bronze,bevel=.035)
    box(x,.32,2.42,.1,.51,.12,gold,bevel=.016)
    box(x,.56,2.87,.35,.35,.72,white,bevel=.025)
    for a in (-.18,.18):
        for b in (-.18,.18):
            box(x+a,.56+b,2.87,.033,.033,.79,black)
    for z in (2.49,3.24):
        box(x,.56,z,.47,.47,.085,bronze,bevel=.02)
        box(x,.56,z+.01,.49,.49,.022,gold)
    bpy.ops.mesh.primitive_cone_add(vertices=4,radius1=.34,depth=.24,
        location=(x,-.56,3.4),rotation=(0,0,pi/4))
    bpy.context.object.data.materials.append(black)
    boss(x,.56,3.55,.055,.055,.08,gold)

box(0,.13,3.18,2.8,.26,.36,stone,bevel=.025)
box(0,.17,3.4,3,.34,.11,white,bevel=.015)
anchor=box(0,1.35,4.83,8.65,2.70,.26,white,bevel=.025)
for z,w,d,h,mat in [(4.99,8.8,2.79,.085,stone),(5.265,8.58,2.7,.47,stone),
                    (5.54,8.85,2.8,.09,gold),(5.69,9,2.95,.13,white),
                    (5.81,9.2,3,.11,stone)]:
    box(0,d/2,z,w,d,h,mat,bevel=.014)
for i in range(-22,23):
    box(i*.193,2.79,5.6,.109,.21,.13,white)
for x in (-3.9,-3.45,-3,3,3.45,3.9):
    box(x,2.74,5.26,.24,.115,.45,white)
    for dx in (-.061,0,.061):
        box(x+dx,2.804,5.26,.023,.02,.36,bronze)
bpy.ops.object.text_add(location=(0,-2.715,5.26),rotation=(pi/2,0,0))
font=bpy.context.object.data
font.body="M U S E U M   O F   A R T"
font.align_x=font.align_y='CENTER'
font.size=.38
font.extrude=.018
font.resolution_u=3
font.materials.append(black)

# Tympanum with sunburst, olive sprays and a stepped rake cornice.
mesh=bpy.data.meshes.new("Tympanum")
mesh.from_pydata([(x,-d,z) for d in (0,2.76) for x,z in [(-4.45,5.86),(4.45,5.86),(0,7.4)]],
                 [],[(0,2,1),(3,4,5),(0,1,4,3),(1,2,5,4),(2,0,3,5)])
ped=bpy.data.objects.new("Tympanum",mesh)
bpy.context.collection.objects.link(ped)
mesh.materials.append(stone)
for s in (-1,1):
    for z,w,d,h,mat in [(6.62,4.85,2.84,.13,white),(6.71,4.93,2.91,.06,gold),
                         (6.79,5.01,3.03,.13,white)]:
        box(s*2.225,d/2,z,w,d,h,mat,s*atan(1.54/4.45),.012)
    for i in range(10):
        t=i/10
        for direction in (-1,1):
            boss(s*(.78+2.1*t),2.79,6.11+.17*t+direction*.09,
                 .21-.10*t,.066,.064,white,-s*direction*.55)
for i in range(20):
    a=i*pi/10
    box(.46*sin(a),2.8,6.46+.46*cos(a),.047,.075,.18,gold,a)
for r,d,mat in ((.39,2.81,white),(.32,2.88,bronze),(.245,2.95,gold)):
    boss(0,d,6.46,r,.094,r,mat)
box(0,1.54,7.48,.40,3.08,.34,white,bevel=.034)
box(0,1.54,7.65,.47,3.08,.06,gold,bevel=.015)
boss(0,3.09,7.48,.125,.065,.125,gold)
publish('museum_portico',anchor,boxes,35000,(0,-1.52,3.5),(6,-20,6.9))
