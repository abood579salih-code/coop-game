import bpy
import math


def build(kind, box, iron, metal, red, blue, cream, wood):
    verts, faces, indices = [], [], []
    mats = [iron, metal, red, blue, cream, wood]

    def meshpart(v, f, m):
        off = len(verts)
        verts.extend(v)
        faces.extend(tuple(off+i for i in face) for face in f)
        indices.extend([m]*len(f))

    def block(x,y,z,w,d,h,m):
        a,b,c = w/2,d/2,h/2
        v=[(x+sx*a,y+sy*b,z+sz*c) for sz in (-1,1)
           for sy in (-1,1) for sx in (-1,1)]
        meshpart(v,[(0,2,3,1),(4,5,7,6),(0,1,5,4),(2,6,7,3),
                    (0,4,6,2),(1,3,7,5)],m)

    def rings(rows,m):
        n=len(rows[0])
        v=[p for row in rows for p in row]
        f=[tuple(reversed(range(n))),tuple((len(rows)-1)*n+i for i in range(n))]
        for j in range(len(rows)-1):
            for i in range(n):
                a=j*n+i
                b=j*n+(i+1)%n
                f.append((a,b,b+n,a+n))
        meshpart(v,f,m)

    def roundpart(x,y,profile,m,n=10):
        rings([[(x+r*math.cos(2*math.pi*i/n),y+r*math.sin(2*math.pi*i/n),z)
                for i in range(n)] for z,r in profile],m)

    def rod(a,b,r,m,n=8):
        from mathutils import Vector
        a,b=Vector(a),Vector(b)
        axis=(b-a).normalized()
        u=axis.cross(Vector((0,0,1)))
        if u.length<.01:
            u=axis.cross(Vector((0,1,0)))
        u.normalize()
        v=axis.cross(u)
        rings([[tuple(p+r*(u*math.cos(2*math.pi*i/n)+v*math.sin(2*math.pi*i/n)))
                for i in range(n)] for p in (a,b)],m)

    if kind=='newspaper_box':
        block(0,0,.055,.76,.76,.11,0)
        block(0,.025,.62,.71,.69,1.02,2)
        block(0,0,1.16,.8,.8,.08,2)
        # Recessed paper display, raised surround and newspaper columns.
        block(0,-.326,.69,.57,.026,.63,0)
        block(0,-.347,.69,.49,.015,.55,4)
        block(0,-.36,.89,.42,.012,.055,0)
        block(0,-.36,.81,.35,.012,.025,0)
        for x in (-.16,0,.16):
            for z in (.49,.54,.59,.64,.69,.74):
                block(x,-.36,z,.115,.012,.012,0)
        block(0,-.36,.39,.58,.06,.07,2)
        block(.22,-.34,1.05,.18,.035,.10,1)
        block(.22,-.361,1.06,.10,.012,.019,0)
        block(-.20,-.34,1.05,.19,.025,.055,4)
    elif kind=='mailbox':
        for x in (-.32,.32):
            for y in (-.25,.25):
                block(x,y,.055,.16,.16,.11,0)
                block(x,y,.32,.095,.095,.53,3)
        block(0,0,.60,.82,.68,.16,3)
        block(0,0,.88,.82,.68,.48,3)
        # Arched roof running across the width.
        profile=[(-.41,.99),(.41,.99)]
        profile += [(.41*math.cos(t*math.pi/12),.99+.36*math.sin(t*math.pi/12))
                    for t in range(1,12)]
        rings([[(x,y,z) for x,z in profile] for y in (.34,-.34)],3)
        block(0,-.353,.91,.65,.045,.25,0)
        for sx in (-.26,.26): block(sx,-.41,.94,.022,.021,.026,1)
        block(0,-.383,.94,.61,.035,.19,3)
        block(0,-.41,1.015,.48,.035,.036,1)
        block(0,-.357,.72,.36,.025,.11,4)
        for z in (.70,.73):
            block(0,-.375,z,.26,.012,.008,0)
        for x in (-.34,.34):
            rod((x,-.38,.68),(x,-.38,.73),.018,1)
    elif kind=='street_bench':
        for x in (-.82,.82):
            for y in (-.25,.25):
                block(x,y,.035,.22,.18,.07,0)
                rod((x,y,.07),(x,y*.78,.42),.045,0)
            block(x,0,.405,.11,.73,.08,0)
            rod((x,.25,.38),(x,.39,1.04),.043,0)
            rod((x,-.26,.43),(x,-.26,.67),.033,0)
            rod((x,-.26,.67),(x,-.17,.72),.033,0)
            rod((x,-.17,.72),(x,.33,.73),.033,0)
        for y in (-.25,-.125,0,.125,.25):
            block(0,y,.46,2.08,.108,.065,5)
        for z in (.67,.82,.97):
            block(0,.34+(z-.67)*.19,z,2.08,.065,.115,5)
            for x in (-.82,.82):
                rod((x,.29+(z-.67)*.19,z),(x,.31+(z-.67)*.19,z),.023,1)
    elif kind=='litter_bin':
        roundpart(0,0,[(0,.32),(.05,.34),(.10,.29)],0,16)
        roundpart(0,0,[(.10,.26),(.15,.27),(.79,.27)],0,16)
        for i in range(16):
            t=2*math.pi*i/16
            x,y=.305*math.cos(t),.305*math.sin(t)
            rod((x*.9,y*.9,.12),(x,y,.86),.023,0,6)
        for z in (.16,.74,.84):
            # Open hoops preserve the visible opening.
            for i in range(16):
                a,b=2*math.pi*i/16,2*math.pi*(i+1)/16
                rod((.315*math.cos(a),.315*math.sin(a),z),
                    (.315*math.cos(b),.315*math.sin(b),z),.024,1,5)
    else:
        raise ValueError(kind)

    data=bpy.data.meshes.new(kind)
    data.from_pydata(verts,[],faces)
    data.update()
    obj=bpy.data.objects.new(kind,data)
    bpy.context.collection.objects.link(obj)
    for mat in mats:
        data.materials.append(mat)
    for p,i in zip(data.polygons,indices):
        p.material_index=i
    return obj
