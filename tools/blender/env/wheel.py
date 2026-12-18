import bpy
from math import sin, cos, pi


def wheel(side, depth, outer, radius, rubber, alloy, dark):
    cx, cy, cz = side * (outer - .1), -depth, radius
    def mesh(name, verts, faces, mat, smooth=False):
        data = bpy.data.meshes.new(name)
        data.from_pydata(verts, [], faces)
        data.update()
        obj = bpy.data.objects.new(name, data)
        bpy.context.collection.objects.link(obj)
        obj.data.materials.append(mat)
        if smooth:
            for poly in data.polygons:
                poly.use_smooth = True
        return obj

    def point(x, r, a):
        return (cx + side*x, cy + r*cos(a), cz + r*sin(a))

    def lathe(name, profile, n, mat, smooth=True):
        verts = [point(x, r, 2*pi*i/n) for x, r in profile for i in range(n)]
        faces = []
        for j in range(len(profile)):
            k = (j+1) % len(profile)
            for i in range(n):
                t = (i+1) % n
                face = (j*n+i, j*n+t, k*n+t, k*n+i)
                faces.append(face if side > 0 else face[::-1])
        return mesh(name, verts, faces, mat, smooth)

    r = radius
    lathe('Tyre', [(-.095,.70*r),(-.10,.82*r),(-.084,.94*r),(-.058,r),
                  (.058,r),(.084,.94*r),(.10,.82*r),(.095,.70*r)], 40, rubber)
    lathe('Rim lip', [(.093,.70*r),(.103,.70*r),(.103,.66*r),(.081,.64*r),
                      (-.078,.64*r),(-.078,.69*r)], 32, alloy)
    lathe('Brake rotor', [(.025,.59*r),(.035,.59*r),(.035,.23*r),(.025,.23*r)], 28, dark)
    lathe('Hub', [(.045,.24*r),(.093,.24*r),(.093,.09*r),(.045,.09*r)], 20, alloy)

    def prism(name, outline, x1, x2, mat):
        verts = [point(x, rad*r, ang) for x in (x1,x2) for rad,ang in outline]
        n = len(outline)
        faces = [tuple(range(n-1,-1,-1)), tuple(range(n,2*n))]
        faces += [(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
        if side < 0:
            faces = [f[::-1] for f in faces]
        mesh(name, verts, faces, mat)

    for i in range(5):
        a = 2*pi*i/5
        for shift in (-1, 1):
            prism('Split alloy spoke', [(.20,a+shift*.05),(.38,a+shift*.10),
                  (.66,a+shift*.27),(.66,a+shift*.39),(.34,a+shift*.25)],
                  .058,.091, alloy)
        b = a + pi/5
        y0, z0 = .155*cos(b)*r, .155*sin(b)*r
        verts = [(cx+side*x, cy+y0+.032*r*cos(2*pi*j/6),
                  cz+z0+.032*r*sin(2*pi*j/6)) for x in (.092,.108) for j in range(6)]
        faces = [tuple(range(5,-1,-1)),tuple(range(6,12))]
        faces += [(j,(j+1)%6,(j+1)%6+6,j+6) for j in range(6)]
        mesh('Hex lug', verts, faces if side > 0 else [f[::-1] for f in faces], dark)
