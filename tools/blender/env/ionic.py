import bpy
import math
from mathutils import Vector


def column(x, y, stone, trim, gold):
    """Build a freestanding Ionic column, from floor to abacus."""
    def mesh(name, verts, faces, mat, smooth=False):
        data = bpy.data.meshes.new(name)
        data.from_pydata(verts, [], faces)
        data.update()
        obj = bpy.data.objects.new(name, data)
        bpy.context.collection.objects.link(obj)
        obj.location = (x, y, 0)
        obj.data.materials.append(mat)
        if smooth:
            for p in data.polygons:
                p.use_smooth = True
        return obj

    def square(name, profile, mat):
        v = [(sx*r, sy*r, z) for z, r in profile
             for sx, sy in [(-1,-1),(1,-1),(1,1),(-1,1)]]
        f = [(3,2,1,0)]
        for j in range(len(profile)-1):
            for i in range(4):
                a = 4*j+i
                b = 4*j+(i+1)%4
                f.append((a,b,b+4,a+4))
        k = 4*(len(profile)-1)
        f.append(tuple(k+i for i in range(4)))
        mesh(name,v,f,mat)

    def round_profile(name, profile, mat, n=80, fluted=False):
        v = []
        for z,r,depth in profile:
            for i in range(n):
                a = 2*math.pi*i/n
                rr = r-depth*(0.5+0.5*math.cos(20*a))
                v.append((rr*math.cos(a),rr*math.sin(a),z))
        f = []
        for j in range(len(profile)-1):
            for i in range(n):
                a=j*n+i
                b=j*n+(i+1)%n
                f.append((a,b,b+n,a+n))
        f.extend([tuple(reversed(range(n))),tuple((len(profile)-1)*n+i for i in range(n))])
        mesh(name,v,f,mat,True)

    square('Ionic | plinth', [(0,.47),(.12,.47),(.17,.425),(.21,.425)], stone)
    round_profile('Ionic | base mouldings', [(.21,.405,0),(.24,.425,0),(.28,.425,0),(.32,.37,0),(.35,.35,0),(.38,.37,0),(.41,.37,0),(.45,.34,0)], trim, 40)
    round_profile('Ionic | fluted shaft', [(.43,.34,0),(.54,.34,.018),(1.35,.335,.025),(2.65,.315,.024),(3.75,.286,.022),(4.12,.278,.014),(4.19,.278,0)], stone)
    round_profile('Ionic | neck rings', [(4.15,.28,0),(4.17,.31,0),(4.20,.31,0),(4.22,.29,0),(4.24,.32,0),(4.27,.32,0),(4.32,.36,0)], trim, 40)
    square('Ionic | capital cushion', [(4.30,.32),(4.38,.39),(4.52,.43),(4.56,.43)], stone)
    square('Ionic | abacus', [(4.55,.43),(4.58,.47),(4.64,.47),(4.67,.45),(4.70,.45)], trim)

    # Spiral reliefs on the front face, with a compact hexagonal section.
    for side in (-1,1):
        v=[]
        f=[]
        points=[]
        steps=40
        for i in range(steps+1):
            t=i/steps
            a=math.pi/2 + t*math.pi*3.5
            r=.166*(1-t)+.012*t
            points.append(Vector((side*(.285+r*math.cos(a)), -.435, 4.43+r*math.sin(a)*.72)))
        for i,p in enumerate(points):
            tangent=(points[min(i+1,steps)]-points[max(i-1,0)]).normalized()
            across=Vector((0,1,0))
            normal=tangent.cross(across).normalized()
            for k in range(6):
                a=2*math.pi*k/6
                q=p+.017*(math.cos(a)*across+math.sin(a)*normal)
                v.append(tuple(q))
        for i in range(steps):
            for k in range(6):
                a=i*6+k
                b=i*6+(k+1)%6
                f.append((a,b,b+6,a+6))
        f.extend([tuple(reversed(range(6))),tuple(steps*6+k for k in range(6))])
        mesh('Ionic | scroll relief',v,f,gold,True)
