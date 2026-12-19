import bpy
import math
from mathutils import Vector

def build(kind, gold, black, white, glass):
    verts, faces, mids = [], [], []
    mats = [gold, black, white, glass]
    def surface(rings, material, caps=True):
        start = len(verts)
        n = len(rings[0])
        for ring in rings:
            verts.extend(ring)
        for j in range(len(rings)-1):
            for i in range(n):
                a = start+j*n+i
                b = start+j*n+(i+1)%n
                faces.append((a,b,b+n,a+n))
                mids.append(material)
        if caps:
            faces.extend([tuple(start+i for i in reversed(range(n))),
                          tuple(start+(len(rings)-1)*n+i for i in range(n))])
            mids.extend([material,material])
    def lathe(x,y,z,profile,mat,n=10):
        surface([[(x+r*math.cos(2*math.pi*i/n),y+r*math.sin(2*math.pi*i/n),z+h)
                  for i in range(n)] for h,r in profile],mat)
    def tube(points,r,mat=0,n=6):
        rings=[]
        for j,p in enumerate(points):
            tangent=Vector(points[min(j+1,len(points)-1)])-Vector(points[max(j-1,0)])
            tangent.normalize()
            axis=tangent.cross(Vector((0,0,1)))
            if axis.length < 0.01:
                axis=tangent.cross(Vector((0,1,0)))
            axis.normalize()
            other=tangent.cross(axis).normalized()
            rings.append([tuple(Vector(p)+r*(axis*math.cos(2*math.pi*i/n)+other*math.sin(2*math.pi*i/n))) for i in range(n)])
        surface(rings,mat)
    def gem(x,y,z,s):
        lathe(x,y,z,[(-s,0.002),(-s*.25,s*.39),(s*.42,s*.32),(s*.65,.003)],3,6)
    def candle(x,y,z,s=1):
        lathe(x,y,z,[(0,.055*s),(.035*s,.12*s),(.06*s,.12*s),(.075*s,.055*s)],0)
        lathe(x,y,z+.075*s,[(0,.044*s),(.19*s,.044*s),(.2*s,.038*s)],2,8)
        lathe(x,y,z+.275*s,[(0,.012*s),(.055*s,.034*s),(.12*s,.004*s)],3,7)
    if kind == 'chandelier':
        lathe(0,0,0,[(0,.02),(.10,.11),(.18,.13),(.24,.07),(.45,.07),(.52,.19),(.62,.13),(1.45,.06),(1.58,.14),(1.7,.08),(2.32,.035),(2.4,.12)],0)
        for count,r,z,phase in [(8,.86,.68,0),(5,.53,1.35,.3)]:
            for i in range(count):
                a=2*math.pi*i/count+phase
                c,s=math.cos(a),math.sin(a)
                pts=[(c*r*t,s*r*t,z+h) for t,h in [(0,0),(.28,-.15),(.56,-.20),(.82,-.12),(1,.04)]]
                tube(pts,.027)
                x,y=c*r,s*r
                candle(x,y,z+.04,.78)
                tube([(x,y,z-.10),(x,y,z-.23)],.012)
                gem(x,y,z-.32,.10)
        for i in range(8):
            a=2*math.pi*i/8
            x,y=.53*math.cos(a),.53*math.sin(a)
            tube([(0,0,1.65),(x*.6,y*.6,1.15),(x,y,.91)],.012)
            gem(x,y,.81,.09)
        gem(0,0,.02,.12)
    elif kind == 'wall_sconce':
        # Oval wall plate with a flat rear at y=0.
        rings=[]
        for y,rx,rz in [(0,.115,.28),(-.025,.12,.28),(-.065,.085,.23)]:
            rings.append([(rx*math.cos(2*math.pi*i/12),y,.37+rz*math.sin(2*math.pi*i/12)) for i in range(12)])
        surface(rings,0)
        for sign in [-1,1]:
            x=sign*.18
            tube([(0,-.055,.35),(sign*.08,-.15,.24),(x,-.24,.27),(x,-.26,.41)],.022)
            candle(x,-.26,.41,.92)
            gem(x,-.26,.21,.07)
        gem(0,-.09,.12,.065)
    else:
        raise ValueError(kind)
    mesh=bpy.data.meshes.new(kind)
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    obj=bpy.data.objects.new(kind,mesh)
    bpy.context.collection.objects.link(obj)
    for mat in mats:
        mesh.materials.append(mat)
    for poly,mid in zip(mesh.polygons,mids):
        poly.material_index=mid
    return obj
