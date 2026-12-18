import bpy
from mathutils import Vector
from math import sin, cos, pi

def surface(name, verts, faces, mat):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([(x,-d,z) for x,d,z in verts], [], faces)
    mesh.materials.append(mat)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj

def rod(a,b,r,mat,name="Forged iron"):
    a,b=Vector(a),Vector(b)
    axis=(b-a).normalized()
    u=axis.cross(Vector((0,0,1)))
    if u.length < .01: u=axis.cross(Vector((0,1,0)))
    u.normalize()
    v=axis.cross(u).normalized()
    verts=[tuple(p+r*(u*cos(2*pi*i/8)+v*sin(2*pi*i/8))) for p in (a,b) for i in range(8)]
    faces=[tuple(range(7,-1,-1)),tuple(range(8,16))]
    faces += [(i,(i+1)%8,(i+1)%8+8,i+8) for i in range(8)]
    return surface(name,verts,faces,mat)

def build(kind,box,stone,trim,wood,glass,iron,gold,red):
    if kind == 'shopfront_4m':
        anchor=box(0,.015,1.9,4,.03,3.8,stone)
        box(0,.055,.23,3.88,.11,.46,trim)
        box(0,.09,3.48,3.92,.18,.55,wood)
        box(0,.16,3.76,4,.32,.09,trim)
        for x in (-1.91,1.91):
            box(x,.12,1.85,.15,.24,3.55,wood)
            box(x,.18,.48,.18,.29,.16,gold)
        for x in (-1.18,1.18):
            box(x,.085,1.73,1.28,.10,2.35,glass)
            for dx in (-.65,.65):
                box(x+dx,.16,1.74,.055,.14,2.48,wood)
            for z in (.52,2.32,2.95):
                box(x,.16,z,1.31,.14,.065,wood)
            box(x,.14,.37,1.23,.13,.22,wood)
        box(0,.09,1.47,.92,.12,2.86,wood)
        box(0,.17,1.91,.70,.06,1.63,glass)
        box(0,.18,.64,.68,.07,.46,trim)
        box(.29,.23,1.20,.035,.08,.24,gold)
        box(0,.16,3.04,.98,.12,.22,glass)
        for x in (-1.85,1.85):
            box(x,1.10,.065,.18,.18,.13,iron)
            rod((x,1.10,.10),(x,1.10,2.96),.039,iron)
            for z in (.22,2.72,2.92):
                box(x,1.10,z,.115,.115,.075,gold if z==2.72 else iron)
            rod((x,.10,2.40),(x,1.10,2.91),.028,iron)
        rod((-1.87,1.12,2.95),(1.87,1.12,2.95),.045,iron)
        for i in range(20):
            l=-1.97+i*3.94/20
            r=l+3.94/20
            mat=red if i%2==0 else trim
            surface("Striped canvas",[(l,.12,3.40),(r,.12,3.40),(r,1.15,2.97),(l,1.15,2.97)],[(0,1,2,3)],mat)
            verts=[(l,1.15,2.98),(r,1.15,2.98)]
            verts += [(r-(r-l)*j/6,1.15,2.82-.055*sin(pi*j/6)) for j in range(7)]
            surface("Scalloped canvas valance",verts,[tuple(range(9))],mat)
        return anchor
    if kind == 'stoop_entry':
        anchor=box(0,.025,2,2.4,.05,4,stone)
        box(0,.08,2.13,1.25,.12,3.13,wood)
        for x in (-.81,.81):
            box(x,.13,2.14,.27,.26,3.20,trim)
            box(x,.27,2.15,.115,.06,2.67,stone)
            for z in (.65,3.52):
                box(x,.18,z,.36,.34,.16,trim)
        box(0,.15,3.72,1.99,.30,.22,trim)
        box(0,.21,3.88,2.17,.42,.13,trim)
        box(0,.15,3.35,1.05,.12,.36,glass)
        for x in (-.27,.27):
            for z,h in ((1.12,.63),(2.27,1.25)):
                box(x,.16,z,.44,.09,h,trim)
                box(x,.22,z,.35,.06,h-.10,wood)
        box(.46,.25,1.68,.06,.10,.28,gold)
        for i in range(3):
            depth=1.05-i*.35
            height=.17*(i+1)
            box(0,depth/2,height/2,2.4,depth,height,stone)
            box(0,depth-.025,height-.025,2.44,.07,.05,trim)
        for x in (-1.10,1.10):
            for d,z in ((.94,.17),(.12,.51)):
                box(x,d,z+.045,.15,.15,.09,iron)
                rod((x,d,z+.07),(x,d,z+.91),.034,iron)
                box(x,d,z+.91,.095,.095,.095,gold)
            rod((x,.94,1.08),(x,.12,1.42),.044,iron)
            rod((x,.94,.48),(x,.12,.82),.024,iron)
            for j in range(1,5):
                t=j/5
                d=.94-.82*t
                z=.17+.34*t
                rod((x,d,z+.28),(x,d,z+.91),.019,iron)
        return anchor
    raise ValueError(kind)
