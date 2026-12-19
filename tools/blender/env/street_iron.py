import bpy
import math


def build(kind, box, iron, metal, red, blue, cream, wood):
    def turned(name, x, y, z, profile, mat, n=20, front=False):
        verts = []
        for h, r in profile:
            for i in range(n):
                a = 2 * math.pi * i / n
                u, v = r * math.cos(a), r * math.sin(a)
                verts.append((x + u, y - h, z + v) if front else (x + u, y + v, z + h))
        faces = [tuple(reversed(range(n)))]
        for j in range(len(profile) - 1):
            for i in range(n):
                a = j*n+i
                b = j*n+(i+1)%n
                faces.append((a, b, b+n, a+n))
        faces.append(tuple((len(profile)-1)*n+i for i in range(n)))
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(verts, [], faces)
        mesh.update()
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        obj.data.materials.append(mat)
        return obj

    if kind == 'fire_hydrant':
        anchor = turned('Hydrant footing', 0, 0, 0, [(0,.23),(.04,.23),(.07,.19),(.12,.16)], iron)
        turned('Hydrant barrel', 0, 0, .09, [(0,.15),(.06,.15),(.08,.125),(.47,.125),(.49,.16),(.53,.16)], red)
        turned('Bonnet rim', 0, 0, .60, [(0,.17),(.035,.17),(.045,.145),(.09,.135),(.13,.09),(.15,.045)], red)
        turned('Operating nut', 0, 0, .741, [(0,.055),(.022,.055),(.025,.04),(.057,.04)], red, 6)
        for a in range(8):
            turned('Bolt', .153*math.cos(a*math.pi/4), .153*math.sin(a*math.pi/4), .631, [(0,.011),(.013,.011)], metal, 6)
        turned('Front outlet', 0, -.085, .40, [(0,.087),(.075,.087),(.085,.102),(.115,.102),(.13,.077)], red, 16, True)
        turned('Front cap', 0, -.215, .40, [(0,.071),(.025,.071),(.035,.06)], iron, 16, True)
        turned('Cap nut', 0, -.25, .40, [(0,.032),(.035,.032)], metal, 6, True)
        for s in (-1, 1):
            box(s*.155, 0, .40, .10, .14, .14, red, .015)
            box(s*.216, 0, .40, .035, .12, .12, iron, .012)
        return anchor
    if kind == 'parking_meter':
        anchor = turned('Meter base', 0, 0, 0, [(0,.15),(.04,.15),(.07,.10),(.16,.073),(.19,.047)], iron)
        turned('Meter post', 0, 0, .16, [(0,.043),(1.12,.043),(1.15,.065),(1.19,.065)], metal, 16)
        box(0, 0, 1.48, .29, .19, .38, iron, .045)
        box(0, -.102, 1.55, .22, .025, .17, metal, .012)
        box(0, -.119, 1.56, .17, .015, .105, cream, .008)
        for i in range(-3,4):
            box(.021*i, -.128, 1.586, .005, .005, .014, iron, 0)
        box(.009,-.131,1.55,.008,.005,.056,red,0).rotation_euler.y=.36
        box(0, -.119, 1.40, .12, .025, .035, metal)
        box(0, -.136, 1.40, .07, .012, .009, iron, 0)
        box(0, 0, 1.68, .23, .16, .045, iron, .018)
        return anchor
    if kind == 'bollard':
        anchor = turned('Bollard plinth', 0, 0, 0, [(0,.19),(.04,.19),(.055,.16),(.10,.16),(.14,.12),(.18,.105)], iron)
        turned('Bollard shaft', 0, 0, .15, [(0,.105),(.08,.105),(.12,.078),(.59,.067),(.62,.095),(.65,.095)], iron)
        turned('Bollard crown', 0, 0, .78, [(0,.10),(.035,.10),(.05,.075),(.09,.09),(.13,.083),(.16,.055),(.18,.018)], iron)
        turned('Crown collar', 0, 0, .795, [(0,.103),(.012,.103)], metal)
        for i in range(8):
            a = 2*math.pi*i/8
            box(.077*math.cos(a), .077*math.sin(a), .46, .018, .018, .38, iron, .006)
        return anchor
    raise ValueError(kind)
