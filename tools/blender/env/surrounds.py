import bpy
import math


def build(kind, stone, trim, gold):
    verts, faces, slots = [], [], []

    def prism(poly, front, back, material):
        # Polygon lies in XZ, ordered counterclockwise as seen from the front.
        n = len(poly)
        base = len(verts)
        verts.extend((x, front, z) for x, z in poly)
        verts.extend((x, back, z) for x, z in poly)
        faces.append(tuple(base+i for i in range(n)))
        slots.append(material)
        faces.append(tuple(base+n+i for i in reversed(range(n))))
        slots.append(material)
        for i in range(n):
            j = (i+1) % n
            faces.append((base+i, base+n+i, base+n+j, base+j))
            slots.append(material)

    def box(x0, x1, z0, z1, depth, mat=0, rear=0):
        prism([(x0,z0),(x1,z0),(x1,z1),(x0,z1)], -depth, rear, mat)

    def band(x0, x1, z, height, depth, mat=1):
        box(x0,x1,z,z+height,depth,mat)

    if kind == 'arch_surround':
        spring = 3.0
        # Opening extends from floor to 3 m at the spring line.
        for s in (-1,1):
            def side(a,b,z0,z1,d,m):
                box(min(s*a,s*b),max(s*a,s*b),z0,z1,d,m)
            side(1,1.34,0,.28,.28,0)
            side(1,1.30,.28,.36,.30,1)
            side(1.03,1.28,.36,spring,.22,0)
            side(1.04,1.09,.36,spring,.26,1)
            side(1.23,1.29,.36,spring,.26,1)
            side(1,1.37,2.88,2.96,.29,1)
            side(1,1.39,2.96,3.02,.30,1)
        def point(r,t):
            return (r*math.cos(t), spring+r*math.sin(t))
        def wedge(r0,r1,a,b,d,m,steps=5):
            ts=[a+(b-a)*i/steps for i in range(steps+1)]
            prism([point(r0,t) for t in reversed(ts)]+[point(r1,t) for t in ts],-d,0,m)
        for i in range(15):
            a=math.pi*i/15+.0015
            b=math.pi*(i+1)/15-.0015
            wedge(1,1.32,a,b,.235 if i!=7 else .265,0)
        wedge(1.015,1.06,0,math.pi,.27,1,60)
        wedge(1.29,1.35,0,math.pi,.275,1,60)
        prism([(-.115,4.02),(.115,4.02),(.19,4.40),(-.19,4.40)],-.30,-.20,1)
    elif kind == 'door_casing':
        for s in (-1,1):
            def side(a,b,z0,z1,d,m):
                box(min(s*a,s*b),max(s*a,s*b),z0,z1,d,m)
            side(1,1.38,0,.28,.28,0)
            side(1,1.36,.28,.35,.30,1)
            side(1,1.32,.35,3.02,.22,0)
            side(1,1.055,.35,3.02,.27,1)
            side(1.26,1.33,.35,3.02,.27,1)
            for z0,z1 in ((.49,1.46),(1.61,2.83)):
                side(1.095,1.23,z0,z1,.245,0)
                side(1.095,1.115,z0,z1,.265,1)
                side(1.21,1.23,z0,z1,.265,1)
                side(1.095,1.23,z0,z0+.025,.265,1)
                side(1.095,1.23,z1-.025,z1,.265,1)
        band(-1.34,1.34,3,.075,.27)
        band(-1.36,1.36,3.075,.16,.23,0)
        band(-1.41,1.41,3.235,.045,.27)
        band(-1.46,1.46,3.28,.065,.30)
        for i in range(25):
            x=-1.30+i*2.60/24
            box(x-.025,x+.025,3.17,3.235,.265,1)
    elif kind == 'pilaster':
        band(-.48,.48,0,.19,.30,0)
        band(-.44,.44,.19,.08,.29)
        band(-.40,.40,.27,.10,.26,0)
        band(-.42,.42,.37,.07,.28)
        box(-.37,.37,.44,3.54,.18,0)
        # Continuous scalloped face forms seven shallow concave flutes.
        count=7
        steps=16
        cross=[]
        for i in range(count*steps+1):
            x=-.34+.68*i/(count*steps)
            y=-.245+.044*math.sin(math.pi*(i%steps)/steps)
            cross.append((x,y))
        base=len(verts)
        for z in (.50,3.46):
            verts.extend((x,y,z) for x,y in cross)
        n=len(cross)
        for i in range(n-1):
            faces.append((base+i,base+i+1,base+n+i+1,base+n+i))
            slots.append(0)
        box(-.38,-.34,.44,3.54,.26,1)
        box(.34,.38,.44,3.54,.26,1)
        band(-.39,.39,.44,.06,.27)
        band(-.39,.39,3.46,.07,.27)
        band(-.41,.41,3.53,.10,.28,0)
        band(-.44,.44,3.63,.08,.29)
        band(-.47,.47,3.71,.13,.28,0)
        band(-.50,.50,3.84,.07,.30)
        band(-.52,.52,3.91,.09,.30,0)
    else:
        raise ValueError('Unknown surround kind: '+str(kind))
    mesh=bpy.data.meshes.new(kind+'_mesh')
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj=bpy.data.objects.new(kind, mesh)
    bpy.context.collection.objects.link(obj)
    for mat in (stone,trim,gold):
        mesh.materials.append(mat)
    for p, idx in zip(mesh.polygons, slots):
        p.material_index=idx
    # Subdivide low-density pieces while preserving material assignments.
    mesh.calc_loop_triangles()
    if len(mesh.loop_triangles) < 2000:
        import bmesh
        bm=bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.triangulate(bm, faces=list(bm.faces))
        bm.normal_update()
        bmesh.ops.subdivide_edges(bm, edges=list(bm.edges), cuts=1,
                                  use_grid_fill=True)
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()
        mesh.calc_loop_triangles()
        if len(mesh.loop_triangles) < 2000:
            bm=bmesh.new()
            bm.from_mesh(mesh)
            bmesh.ops.triangulate(bm, faces=list(bm.faces))
            bmesh.ops.subdivide_edges(bm, edges=list(bm.edges), cuts=1,
                                      use_grid_fill=True)
            bm.to_mesh(mesh)
            bm.free()
            mesh.update()
    return obj
