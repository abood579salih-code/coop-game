import bpy
import math
from mathutils import Vector

def build(kind, gold, black, white):
    width, height, style = {
        'gilded_portrait': (1.42, 2.0, 0),
        'gilded_landscape': (2.0, 1.38, 1),
        'gilded_square': (2.0, 2.0, 2)
    }[kind]
    verts, faces, mats = [], [], []
    def face(ids, mat=0):
        faces.append(tuple(ids))
        mats.append(mat)
    # Cross section proceeds from the rear outer edge to the inner rebate.
    band = [0.0, .014, .030, .043, .059, .075, .090, .108, .128, .145, .157]
    depths = [0, -.036, -.052, -.046, -.082, -.10, -.083, -.063, -.050, -.064, 0]
    if style == 1:
        depths = [0, -.044, -.054, -.068, -.093, -.105, -.075, -.062, -.078, -.080, 0]
    if style == 2:
        band = [v * .88 for v in band]
        depths = [0, -.034, -.047, -.075, -.077, -.060, -.055, -.073, -.086, -.060, 0]
    def rectangle(inset, y):
        a, b = width / 2 - inset, height / 2 - inset
        return [(-a,y,height/2-b),(a,y,height/2-b),(a,y,height/2+b),(-a,y,height/2+b)]
    for inset, y in zip(band, depths):
        verts.extend(rectangle(inset, y))
    for j in range(len(band)-1):
        for k in range(4):
            a, b = j*4+k, j*4+(k+1)%4
            face((a,b,b+4,a+4), 1 if j == (6 if style != 2 else 5) else 0)
    for k in range(4):
        a,b=k,(k+1)%4
        c,d=(len(band)-1)*4+k,(len(band)-1)*4+(k+1)%4
        face((b,a,c,d))
    # Faceted carved beads and tapered leaves share a compact mesh.
    def ornament(x,z,y,rx,rz,depth,angle=0,leaf=False):
        base=len(verts)
        ca,sa=math.cos(angle),math.sin(angle)
        n=8 if leaf else 6
        for i in range(n):
            t=2*math.pi*i/n
            u=rx*math.cos(t)
            v=rz*math.sin(t)
            if leaf:
                u *= .68 + .32*abs(math.sin(t))
            verts.append((x+u*ca-v*sa,y,z+u*sa+v*ca))
        verts.append((x,y-depth,z))
        verts.append((x,y+.006,z))
        for i in range(n):
            j=(i+1)%n
            face((base+i,base+j,base+n))
            face((base+j,base+i,base+n+1))
    inset=band[2] if style != 2 else band[3]
    # Pearl molding along all four sides.
    for horizontal in (True,False):
        span=(width if horizontal else height)-2*inset
        count=max(2,int(span/.045))
        for side in (-1,1):
            for i in range(1,count):
                t=-span/2+span*i/count
                x,z=(t,height/2+side*(height/2-inset)) if horizontal else (side*(width/2-inset),height/2+t)
                ornament(x,z,-.055 if style != 2 else -.077,.013,.013,.012)
    # Alternating foliate sprays, flutes or diamond rosettes.
    for horizontal in (True,False):
        span=(width if horizontal else height)-.38
        count=max(1,int(span/(.17 if style==0 else .21)))
        for side in (-1,1):
            for i in range(count):
                t=-span/2+span*(i+.5)/count
                x,z=(t,height/2+side*(height/2-.086)) if horizontal else (side*(width/2-.086),height/2+t)
                rot=0 if horizontal else math.pi/2
                if style==0:
                    for s in (-1,1):
                        dx,dz=s*.031*math.cos(rot),s*.031*math.sin(rot)
                        ornament(x+dx,z+dz,-.094,.035,.013,.014,rot+s*.38,True)
                    ornament(x,z,-.10,.012,.012,.014)
                elif style==1:
                    for s in (-1,0,1):
                        dx,dz=s*.032*math.cos(rot),s*.032*math.sin(rot)
                        ornament(x+dx,z+dz,-.098,.014,.023,.012,rot-.4,True)
                else:
                    for k in range(4):
                        ang=k*math.pi/2+math.pi/4
                        ornament(x+.023*math.cos(ang),z+.023*math.sin(ang),-.08,.020,.011,.013,ang,True)
                    ornament(x,z,-.088,.009,.009,.012)
    # Corner acanthus fans.
    for sx in (-1,1):
        for sz in (-1,1):
            x=sx*(width/2-.079)
            z=height/2+sz*(height/2-.079)
            for k in range(5):
                ang=math.atan2(-sz,-sx)+(k-2)*.32
                ornament(x+.037*math.cos(ang),z+.037*math.sin(ang),-.097,.056,.016,.022,ang,True)
            ornament(x,z,-.107,.021,.021,.019)
    mesh=bpy.data.meshes.new(kind)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj=bpy.data.objects.new(kind,mesh)
    bpy.context.collection.objects.link(obj)
    for material in (gold,black,white):
        mesh.materials.append(material)
    for p,m in zip(mesh.polygons,mats):
        p.material_index=m
    return obj
