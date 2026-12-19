"""Decorative vault handwheel assembly. Axis Y, front toward negative Y."""
import bpy
import math
from mathutils import Vector

def build(brass, steel, black):
    cx, cz = 0.0, 1.5
    def mesh(name, verts, faces, mat, smooth=False):
        data = bpy.data.meshes.new(name)
        data.from_pydata(verts, [], faces)
        data.update()
        obj = bpy.data.objects.new(name, data)
        bpy.context.collection.objects.link(obj)
        obj.data.materials.append(mat)
        if smooth:
            for p in data.polygons:
                p.use_smooth = True
        return obj
    def lathe(name, profile, mat, n=32, smooth=True):
        v = [(cx+r*math.cos(2*math.pi*i/n), y, cz+r*math.sin(2*math.pi*i/n))
             for r,y in profile for i in range(n)]
        f = [(j*n+i, j*n+(i+1)%n, ((j+1)%len(profile))*n+(i+1)%n,
              ((j+1)%len(profile))*n+i)
             for j in range(len(profile)) for i in range(n)]
        return mesh(name,v,f,mat,smooth)
    def tube(name, a, b, radius, mat, n=10):
        a,b=Vector(a),Vector(b)
        axis=(b-a).normalized()
        u=axis.cross(Vector((0,0,1)))
        if u.length < .01:
            u=axis.cross(Vector((0,1,0)))
        u.normalize()
        w=axis.cross(u)
        v=[tuple(p+radius*(u*math.cos(2*math.pi*i/n)+w*math.sin(2*math.pi*i/n)))
           for p in (a,b) for i in range(n)]
        f=[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]
        f.extend([tuple(reversed(range(n))),tuple(range(n,2*n))])
        return mesh(name,v,f,mat)
    def point(r,t,y):
        return (cx+r*math.cos(t),y,cz+r*math.sin(t))
    # Rear gear with four vertices per tooth and a machined annular bore.
    teeth=24
    n=teeth*4
    radii=[(.325,.325,.365,.365)[i%4] for i in range(n)]
    v=[]
    for kind,y in ((0,-.425),(0,-.485),(1,-.485),(1,-.425)):
        for i in range(n):
            r=radii[i] if kind==0 else .19
            v.append(point(r,2*math.pi*i/n,y))
    f=[(j*n+i,j*n+(i+1)%n,((j+1)%4)*n+(i+1)%n,((j+1)%4)*n+i)
       for j in range(4) for i in range(n)]
    mesh('Vault | exposed spur gear',v,f,steel)
    lathe('Vault | recessed bearing',[(.09,-.405),(.18,-.405),(.18,-.49),(.09,-.49)],black,24)
    # Rounded cast rim and fine turned accent bead.
    profile=[(.425+.043*math.cos(2*math.pi*j/8),-.605+.043*math.sin(2*math.pi*j/8)) for j in range(8)]
    lathe('Vault | brass wheel rim',profile,brass,40)
    profile=[(.426+.007*math.cos(2*math.pi*j/6),-.647+.007*math.sin(2*math.pi*j/6)) for j in range(6)]
    lathe('Vault | rim bead',profile,brass,40)
    for i in range(6):
        t=2*math.pi*i/6+math.pi/6
        tube('Vault | cast spoke',point(.105,t,-.605),point(.424,t,-.605),.026,brass,8)
        tube('Vault | rim pin',point(.425,t,-.636),point(.425,t,-.658),.012,steel,6)
    lathe('Vault | turned hub',[(.045,-.465),(.09,-.465),(.09,-.545),(.13,-.567),
          (.13,-.616),(.108,-.634),(.093,-.665),(.066,-.678),(.045,-.678)],brass,32)
    lathe('Vault | hub collar',[(.07,-.667),(.084,-.667),(.084,-.678),(.07,-.678)],steel,24)
    tube('Vault | central hex cap',(0,-.675,1.5),(0,-.705,1.5),.047,steel,6)
    # Offset crank grip, supported by a short radial arm.
    t=math.pi/3
    tube('Vault | crank arm',point(.12,t,-.652),point(.34,t,-.652),.022,brass,8)
    tube('Vault | crank spindle',point(.34,t,-.65),point(.34,t,-.72),.014,steel,10)
    tube('Vault | crank grip',point(.34,t,-.674),point(.34,t,-.708),.027,brass,12)
