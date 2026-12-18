import bpy, math
from mathutils import Vector
from math import sin, cos, pi

def build_head(white, black, gold):
    def mesh(name, v, f, mat, smooth=True):
        me=bpy.data.meshes.new(name); me.from_pydata(v,[],f); me.update()
        ob=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(ob)
        ob.data.materials.append(mat)
        if smooth:
            for p in me.polygons: p.use_smooth=True
        return ob
    def egg(name, c, s, mat, n=16, m=10):
        v=[]; f=[]
        for j in range(m+1):
            t=pi*j/m
            for i in range(n):
                a=2*pi*i/n
                v.append((c[0]+s[0]*sin(t)*cos(a),c[1]+s[1]*sin(t)*sin(a),c[2]+s[2]*cos(t)))
        for j in range(m):
            for i in range(n):
                a=j*n+i; b=j*n+(i+1)%n
                f.append((a,a+n,b+n,b))
        return mesh(name,v,f,mat)
    def tube(name, points, radii, mat, sides=8):
        v=[]; f=[]
        for j,p in enumerate(points):
            p=Vector(p)
            d=Vector(points[min(j+1,len(points)-1)])-Vector(points[max(0,j-1)])
            d.normalize()
            ref=Vector((0,1,0)) if abs(d.y)<.9 else Vector((1,0,0))
            u=d.cross(ref).normalized(); w=d.cross(u).normalized()
            for i in range(sides):
                a=2*pi*i/sides
                v.append(p+radii[j]*(u*cos(a)+w*sin(a)))
        for j in range(len(points)-1):
            for i in range(sides):
                a=j*sides+i; b=j*sides+(i+1)%sides
                f.append((a,b,b+sides,a+sides))
        f.extend([tuple(reversed(range(sides))),tuple((len(points)-1)*sides+i for i in range(sides))])
        return mesh(name,v,f,mat)
    def rings(name, rows, mat, n=32):
        v=[];f=[]
        for z,rx,ry,y in rows:
            for i in range(n):
                a=2*pi*i/n; v.append((rx*cos(a),y+ry*sin(a),z))
        for j in range(len(rows)-1):
            for i in range(n):
                a=j*n+i;b=j*n+(i+1)%n
                f.append((a,b,b+n,a+n))
        f.extend([tuple(reversed(range(n))),tuple((len(rows)-1)*n+i for i in range(n))])
        return mesh(name,v,f,mat)
    rings('Angular royal face',[(7.5,.26,.27,-.08),(7.59,.43,.39,-.06),(7.79,.58,.47,0),(8.05,.68,.53,0),(8.32,.75,.58,0),(8.62,.78,.62,0),(8.94,.77,.63,0),(9.22,.69,.57,0),(9.42,.44,.39,0)],white)
    for s in (-1,1):
        egg('Ear', (s*.75,.01,8.32),(.14,.13,.25),white)
        egg('Ear inset',(s*.84,-.08,8.33),(.055,.045,.14),gold,12,8)
    egg('Chin',(0,-.42,7.73),(.34,.17,.20),white)
    # Chiseled projecting nose
    mesh('Nose planes',[(-.13,-.58,8.65),(.13,-.58,8.65),(-.14,-.62,8.22),(.14,-.62,8.22),(0,-.86,8.26),(0,-.73,8.59),(0,-.67,8.15)],[(0,5,4,2),(5,1,3,4),(2,4,6),(4,3,6),(0,1,5),(2,6,3)],white,False)
    # A continuous swept eye mask with raised edges
    for s in (-1,1):
        coords=[(0,-.68,8.64),(.24,-.67,8.83),(.55,-.53,8.88),(.78,-.25,8.92),(.73,-.38,8.49),(.50,-.57,8.35),(.25,-.66,8.40),(.08,-.72,8.48)]
        verts=[(s*x,y,z) for x,y,z in coords]
        verts.append((s*.38,-.70,8.61))
        faces=[(i,(i+1)%8,8) for i in range(8)]
        if s<0: faces=[tuple(reversed(f)) for f in faces]
        mesh('Obsidian swept mask',verts,faces,black)
        tube('Mask gold upper rim',verts[:4],[.025,.032,.026,.008],gold)
        tube('Mask lower filigree',[verts[i] for i in (3,4,5,6,7)],[.012,.023,.023,.018,.01],gold)
        eye=egg('Ivory eye',(s*.37,-.696,8.61),(.205,.059,.077),white)
        egg('Amber iris',(s*.34,-.749,8.61),(.059,.025,.064),gold,12,8)
        egg('Pupil',(s*.34,-.771,8.61),(.025,.012,.043),black,10,6)
        tube('Arched brow',[(s*.10,-.69,8.77),(s*.28,-.70,8.88),(s*.52,-.57,8.94),(s*.70,-.40,8.94)],[.028,.069,.055,.008],black)
    tube('Confident mouth',[(-.29,-.555,7.98),(-.13,-.608,7.95),(.04,-.62,7.95),(.20,-.592,7.99),(.29,-.55,8.05)],[.008,.021,.025,.021,.005],black)
    tube('Lower lip',[(-.17,-.591,7.90),(0,-.614,7.88),(.17,-.587,7.93)],[.009,.033,.008],white)
    # Sculptural swept locks around back and temples
    egg('Hair mass',(0,.13,9.02),(.79,.59,.64),black,24,14)
    for i in range(15):
        a=-.22+ (pi+ .44)*i/14
        x=.70*cos(a); y=.12+.48*sin(a)
        tube('Back swept lock',[(x*.85,y*.8,9.45),(x*1.06,y,9.17),(x*1.08,y+.05,8.77),(x*.94,y+.05,8.37),(x*.85,y+.06,8.22)],[.11,.16,.14,.105,.012],black,9)
    for s in (-1,1):
        for k in range(4):
            x=.39+k*.105
            tube('Temple sweep',[(s*x,-.43+k*.045,9.36),(s*(x+.13),-.42+k*.06,9.10),(s*(x+.15),-.30+k*.07,8.82),(s*(x+.13),-.23+k*.07,8.51)],[.09,.13,.10,.012],black,9)
    for i in range(7):
        x=-.52+i*.17
        tube('Swept forelock',[(x-.11,-.25,9.51),(x,-.48,9.42),(x+.11,-.56,9.25),(x+.17,-.55,9.12)],[.09,.13,.11,.012],black,9)
    # Open coronet with pointed arches and inset gems
    rings('Crown engraved band',[(9.34,.73,.59,.015),(9.38,.81,.65,.015),(9.58,.81,.65,.015),(9.62,.78,.63,.015)],gold)
    for z in (9.39,9.57):
        pts=[(.815*cos(2*pi*i/48),.015+.655*sin(2*pi*i/48),z) for i in range(49)]
        tube('Crown rolled rim',pts,[.025]*49,gold,7)
    for i in range(12):
        a=2*pi*i/12
        x=.79*cos(a); y=.015+.635*sin(a)
        h=10.30 if i%2==0 else 10.08
        tube('Crown rising point',[(x,y,9.57),(x*1.04,y*1.04,9.78),(x*.99,y*.99,h-.10),(x*.97,y*.97,h)],[.10,.068,.04,.012],gold,8)
        egg('Crown finial',(x*.97,y*.97,h),(.057,.057,.07),gold,10,6)
        b=a+pi/12
        egg('Band cabochon',(.817*cos(b),.015+.66*sin(b),9.49),(.052,.052,.065),black,10,6)
    # Central front fleur and crest
    tube('Royal crest stem',[(0,-.66,9.57),(0,-.69,9.87),(0,-.66,10.19),(0,-.62,10.43)],[.075,.065,.045,.02],gold)
    for s in (-1,1):
        tube('Crest curling leaf',[(0,-.68,9.78),(s*.17,-.69,9.92),(s*.23,-.66,10.10),(s*.14,-.64,10.17)],[.045,.06,.045,.008],gold)
    egg('Crest tip',(0,-.62,10.43),(.057,.045,.07),gold,10,6)
    egg('Crown jewel',(0,-.70,9.51),(.10,.045,.12),black,12,8)
