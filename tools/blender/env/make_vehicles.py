"""Blender 4.5: -b -P tools/blender/env/make_vehicles.py -- sedan_a (or box_van).
A3/A4 use the art guide's +Z forward. Rotate A4 90 degrees at its X-long level slot.
"""
import sys
from pathlib import Path
from math import sin,cos,pi,sqrt
import bpy
from mathutils import Vector

sys.path.insert(0,str(Path(__file__).resolve().parent))
bpy.ops.wm.read_factory_settings(use_empty=True)
from wheel import wheel
from env_publish import finish,publish

name=sys.argv[-1]
assert name in ('sedan_a','box_van')
van=name=='box_van'
paint=finish('paint',(.88,.87,.79) if van else (.53,.026,.018),.36,.43)
glass=finish('glass',(.028,.073,.114),.42,.07)
rubber=finish('Tyres',(.018,.021,.025),0,1)
dark=finish('Graphite',(.032,.037,.043),.38,.49)
alloy=finish('Satin aluminum',(.72,.74,.77),.87,.31)
lamp=finish('Prismatic lens',(.98,.94,.8),.26,.18)
red=finish('Ruby lens',(.71,.009,.004),.17,.24)
amber=finish('Amber',(.96,.28,.008),.18,.23)
stripe=finish('Laundry blue',(.025,.27,.36),.16,.49)


def block(x,d,z,w,l,h,mat,b=.01):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x,-d,z))
    ob=bpy.context.object
    ob.scale=(w,l,h)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    ob.data.materials.append(mat)
    if b:
        mod=ob.modifiers.new('Radius','BEVEL')
        mod.width=min(b,min(w,l,h)*.48)
        mod.segments=3 if b>.05 else 1
        ob.modifiers.new('Normals','WEIGHTED_NORMAL')
    return ob


def surface(verts,faces,mat,smooth=False):
    mesh=bpy.data.meshes.new(mat.name)
    mesh.from_pydata([(x,-d,z) for x,d,z in verts],[],faces)
    mesh.update()
    obj=bpy.data.objects.new(mat.name,mesh)
    bpy.context.collection.objects.link(obj)
    mesh.materials.append(mat)
    for p in mesh.polygons:
        p.use_smooth=smooth
    return obj


def strip(points,r,mat):
    curve=bpy.data.curves.new('Reveal','CURVE')
    curve.dimensions='3D'
    curve.bevel_depth=r
    curve.bevel_resolution=0
    curve.use_fill_caps=True
    path=curve.splines.new('POLY')
    path.points.add(len(points)-1)
    for p,(x,d,z) in zip(path.points,points):
        p.co=(x,-d,z,1)
    ob=bpy.data.objects.new('Reveal',curve)
    bpy.context.collection.objects.link(ob)
    curve.materials.append(mat)


W,L,R=(1.16,2.5,.385) if van else (.901,2.3,.325)
axles=(-1.57,1.56) if van else (-1.39,1.37)
belt=1.04 if van else .871
arch=R+.047
anchor=block(0,0,.32,2*W-.51,2*L-.30,.26,dark,.05)
# The lower side panels turn inward at the arch lips, exposing the wheel wells.
samples=[-L+.095,-L+.16,-L+.31,-.76,0,.72,L-.31,L-.16,L-.095]
for a in axles:
    samples.extend([a+arch*cos(i*pi/18) for i in range(19)])
samples=sorted(set(samples))
for s in (-1,1):
    verts=[]
    for d in samples:
        delta=min(abs(d-a) for a in axles)
        bottom=R+sqrt(max(0,arch**2-delta**2)) if delta<=arch+.00001 else .205
        w=W-max(0,abs(d)-L+.31)**2*1.7
        for x,z in [(w-.24,bottom),(w-.024,bottom),(w,bottom+.025),
                    (w+.006,(bottom+belt)/2),(w-.006,belt-.038),(w-.048,belt)]:
            verts.append((s*x,d,z))
    faces=[]
    for i in range(len(samples)-1):
        for j in range(5):
            k=6*i+j
            f=(k,k+1,k+7,k+6)
            faces.append(f if s>0 else f[::-1])
    surface(verts,faces,paint,True)
    for a in axles:
        wheel(s,a,W-.005,R,rubber,alloy,dark)
        lip=[(s*(W-.008),a+arch*cos(t*pi/24),R+arch*sin(t*pi/24)) for t in range(25)]
        strip(lip,.016,dark if van else paint)
    block(s*W,0,.264,.018,1.89,.042,dark,.005)
    block(s*W,0,belt-.094,.018,2*L-.55,.035,alloy,.006)
    for d in ([.44,1.46] if van else [-.98,-.08,.931]):
        strip([(s*(W+.008),d,z) for z in (.31,.56,belt-.03)],.007,dark)
    for d in ([.65] if van else [-.8,.062]):
        block(s*(W+.008),d,belt-.16,.03,.175,.041,dark)
        block(s*(W+.010),d,belt-.147,.028,.144,.023,alloy)

# Fascia, brightwork, separate optical cells, dark grille and blank plate.
for end in (-1,1):
    block(0,end*(L-.168),.57,W*1.9,.18,belt-.29,paint,.069)
    block(0,end*(L-.092),.335,2*W-.048,.184,.18,alloy if van else paint,.063)
    block(0,end*(L-.013),.335,2*W-.17,.025,.049,dark)
    block(0,end*(L-.037),.497,.443,.038,.117,lamp)
    for s in (-1,1):
        x=s*W*.644
        block(x,end*(L-.071),belt-.178,.51,.061,.205,dark,.027)
        for j in (-1,0,1):
            block(x+s*j*.151,end*(L-.036),belt-.175,.145,.052,.147,
                  amber if j==1 else lamp if end>0 else red,.024)
        block(s*.64,end*(L-.022),.337,.16,.036,.077,lamp if end>0 else red)
block(0,L-.065,belt-.18,.615,.072,.216,dark)
for z in range(5):
    block(0,L-.024,belt-.261+.041*z,.592,.019,.011,alloy,0)
block(0,L-.016,belt-.18,.081,.018,.087,alloy).rotation_euler.y=.785


def loft(rows,mat):
    # Ring stations run rear to front. Round the shoulder into the crown.
    verts=[]
    for d,base,w,top,cap in rows:
        profile=[(-w,base),(w,base),(w-.015,base+.025),(cap+.033,top-.049),
                 (cap,top-.012),(cap*.67,top-.003),(0,top)]
        profile.extend([(-x,z) for x,z in profile[-2:1:-1]])
        verts.extend((x,d,z) for x,z in profile)
    n=len(profile)
    faces=[]
    for i in range(len(rows)-1):
        for j in range(n):
            k=i*n+j
            q=i*n+(j+1)%n
            faces.append((k,q,q+n,k+n))
    faces.extend([tuple(reversed(range(n))),tuple(range(len(verts)-n,len(verts)))])
    return surface(verts,faces,mat,True)


if not van:
    loft([(-2.21,.80,.786,.872,.704),(-2.06,.80,.866,.922,.768),
          (-1.33,.80,.87,.947,.78),(.97,.80,.87,.944,.80),
          (1.99,.79,.851,.877,.766),(2.206,.79,.795,.846,.726)],paint)
    loft([(-1.57,.886,.76,.938,.695),(-.898,.891,.834,1.39,.632),
          (-.61,.89,.844,1.421,.66),(.31,.89,.839,1.397,.637),
          (1.102,.89,.77,.936,.69)],glass)
    loft([(-.948,1.343,.68,1.394,.591),(-.67,1.387,.68,1.45,.607),
          (.235,1.37,.68,1.435,.61),(.389,1.323,.671,1.381,.599)],paint)
    for s in (-1,1):
        strip([(s*.775,-1.535,.937),(s*.667,-.863,1.362),(s*.671,-.58,1.395),
               (s*.676,.326,1.368),(s*.78,1.09,.931)],.035,paint)
        strip([(s*.851,-.11,.927),(s*.689,-.15,1.39)],.046,dark)
        strip([(s*.795,-1.50,.927),(s*.842,-.83,.935),(s*.844,.36,.923),
               (s*.788,1.091,.928)],.017,alloy)
        surface([(s*.799,-1.54,.916),(s*.69,-.914,1.38),(s*.686,-.64,1.4),
                 (s*.845,-.983,.92)],[(0,1,2,3)],paint)
        block(s*.797,.79,.966,.109,.068,.054,dark)
        block(s*.852,.79,.987,.146,.194,.104,paint,.049)
        block(s*.852,.694,.989,.121,.012,.068,glass)
        strip([(s*.651,1.064,.93),(s*.615,1.975,.875),(s*.59,2.172,.844)],.006,dark)
    boxes=[([0,.53,0],[1.85,.82,4.6]),([0,1.175,-.23],[1.53,.55,2.17])]
else:
    block(0,-.956,1.67,2.31,2.913,1.86,paint,.115)
    block(0,1.392,1.024,2.245,1.82,.37,paint,.123)
    loft([(.478,1.133,1.114,2.393,1.002),(1.612,1.133,1.112,2.391,1.02),
          (2.208,1.133,1.048,1.224,.994)],glass)
    block(0,1.067,2.376,2.211,1.316,.183,paint,.079)
    block(0,-.945,2.543,2.315,2.932,.114,paint,.043)
    for i in range(-5,6):
        block(i*.186,-.945,2.591,.038,2.72,.018,alloy,.006)
    for s in (-1,1):
        for d in (-2.364,.408):
            block(s*1.151,d,1.668,.058,.071,1.694,alloy)
        for z in (1.31,1.39):
            block(s*1.157,-.967,z,.011,2.701,.049 if z<1.36 else .086,stripe,0)
        for j in range(15):
            for z in (1.096,2.412):
                block(s*1.158,-2.268+.183*j,z,.015,.025,.025,alloy,0)
        for d in (.58,1.01):
            strip([(s*1.112,d,1.165),(s*1.048,d,2.347)],.053,paint)
        strip([(s*1.049,1.587,2.353),(s*1.066,2.199,1.179)],.055,paint)
        block(s*1.093,1.724,1.51,.16,.065,.056,dark)
        block(s*1.136,1.724,1.53,.128,.196,.351,dark,.049)
        block(s*1.136,1.624,1.53,.11,.014,.311,glass)
    for j in range(13):
        block(0,-2.42,1.027+j*.108,1.985,.058,.101,paint)
    block(0,-2.459,1.22,.482,.045,.067,dark)
    strip([(0,1.636,2.346),(0,2.222,1.189)],.03,dark)
    boxes=[([0,1.3,-1],[2.4,2.6,3]),([0,1.3,1.5],[2.4,2.6,2])]
collision=[dict(type='box',center=c,size=size,rotY=0) for c,size in boxes]
publish(name,anchor,collision,24000 if van else 22000,(0,0,1.19 if van else .72),
        (7,-6,3.65) if van else (7.3,-6,3.38))
