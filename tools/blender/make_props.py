"""Run Blender 4.5 in background with -P tools/blender/make_props.py."""
import math
from pathlib import Path
import bpy
from mathutils import Vector

out = Path(__file__).resolve().parents[2] / "game/assets/models/props"
out.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
material = bpy.data.materials.new("Museum palette")
material.use_nodes = True
nodes = material.node_tree.nodes
shader = nodes.get("Principled BSDF")
paint = nodes.new("ShaderNodeVertexColor")
paint.layer_name = "Palette"
for source, target in [("Color","Base Color"), ("Alpha","Alpha")]:
    material.node_tree.links.new(paint.outputs[source],shader.inputs[target])
shader.inputs["Roughness"].default_value = .33

def xyz(p):
    return p[0], -p[2], p[1]

def mesh(points, polygons, color):
    offset = len(vertices)
    vertices.extend(map(xyz,points))
    faces.extend(tuple(i+offset for i in f) for f in polygons)
    rgba = bytes.fromhex(color + ("ff" if len(color)==6 else ""))
    colors.extend([tuple(c/255 for c in rgba)]*len(points))

def box(center,size,color):
    pts = [tuple(center[i]+size[i]*s[i]/2 for i in range(3))
           for s in [(-1,-1,-1),(1,-1,-1),(1,1,-1),(-1,1,-1),
                     (-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)]]
    mesh(pts,[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],color)

def cyl(center,radius,height,color,n=12,axis="y"):
    pts=[]
    for h in (-height/2,height/2):
        for i in range(n):
            a=math.tau*i/n
            x,z=radius*math.cos(a),radius*math.sin(a)
            p={"y":(x,h,z),"x":(h,-x,z),"z":(x,-z,h)}[axis]
            pts.append(tuple(u+v for u,v in zip(center,p)))
    mesh(pts,[tuple(range(n)),tuple(reversed(range(n,2*n)))]+
         [(i,i+n,(i+1)%n+n,(i+1)%n) for i in range(n)],color)

def anchor(name,point):
    obj=bpy.data.objects.new(name,None)
    scene.collection.objects.link(obj)
    obj.location=xyz(point)
    markers.append(obj)

# Geometry helpers are supplied by the shared exporter.


def globe():
    gold = 'C99845'
    dark = '19334B'
    light = 'F6D88A'
    cyl((0,.10,0),.70,.20,dark,16)
    cyl((0,.21,0),.71,.045,gold,16)
    cyl((0,.30,0),.62,.15,dark,16)
    cyl((0,.385,0),.63,.045,light,16)
    cyl((0,.43,0),.54,.05,'DCEBF0',16)
    box((0,.15,-.687),(.32,.12,.035),gold)
    # A miniature skyline rising from a snowy island.
    for x,z,h,w in [(-.30,.08,.28,.13),(-.14,.17,.43,.14),(.04,.14,.54,.13),(.22,.10,.34,.15),(.32,-.10,.22,.12),(-.18,-.17,.19,.17),(.04,-.19,.25,.14)]:
        box((x,.46+h/2,z),(w,h,w), '567E94')
        box((x,.46+h,z),(w+.015,.025,w+.015),'E9F6FA')
        box((x,.46+h*.65,z-w/2-.003),(w*.55,.025,.008),light)
    # Faceted glass dome, truncated where it meets the base.
    verts = []
    n = 16
    for j in range(7):
        a = -0.62 + (math.pi/2+0.62)*j/7
        r = .65*math.cos(a)
        y = .80+.65*math.sin(a)
        verts.extend((r*math.cos(2*math.pi*i/n),y,r*math.sin(2*math.pi*i/n)) for i in range(n))
    verts.append((0,1.45,0))
    faces = []
    for j in range(6):
        for i in range(n):
            k=j*n+i
            t=j*n+(i+1)%n
            faces.append((k,k+n,t+n,t))
    for i in range(n):
        faces.append((6*n+i,7*n,6*n+(i+1)%n))
    mesh(verts,faces,'A8E5F34C')
    for s, name in [(-1,'Grip_L'),(1,'Grip_R')]:
        box((s*.72,.24,-.17),(.22,.065,.065),gold)
        box((s*.72,.24,.17),(.22,.065,.065),gold)
        box((s*.82,.24,0),(.07,.09,.40),dark)
        anchor(name,(s*.82,.24,0))

def canister(color):
    cyl((0,.045,0),.145,.09,'243448',12)
    cyl((0,.095,0),.15,.035,'C99B50',12)
    cyl((0,.29,0),.119,.36,color,12)
    cyl((0,.29,0),.128,.28,'B5E7F32B',12)
    for y in (.15,.43):
        cyl((0,y,0),.135,.032,'D4AC65',12)
    cyl((0,.48,0),.14,.07,'243448',12)
    cyl((0,.525,0),.092,.025,'D4AC65',12)

def display_case(shattered):
    dark='22364B'
    gold='C99B50'
    glass='A5DFF34D'
    box((0,.10,0),(1.20,.20,.90),dark)
    box((0,.21,0),(1.22,.045,.92),gold)
    box((0,.29,0),(1.12,.12,.82),dark)
    box((0,.30,-.422),(.39,.12,.028),gold)
    box((0,.39,0),(.50,.10,.46),'4C6578')
    for x in (-.55,.55):
        for z in (-.40,.40):
            box((x,.83,z),(.035,.99,.035),gold)
    box((0,1.33,0),(1.16,.065,.86),gold)
    box((0,.83,.40),(1.06,.94,.012),glass)
    for x in (-.55,.55):
        box((x,.83,0),(.012,.94,.78),glass)
    if not shattered:
        box((-.525,.83,-.925),(.012,.94,1.05),glass)
        box((-.55,.78,-1.36),(.045,.13,.035),gold)
    else:
        mesh([(-.52,.36,-.4),(-.52,1.28,-.4),(-.22,1.28,-.4),(-.35,.94,-.4),(-.31,.55,-.4)],[(0,1,2,3,4)],glass)
        mesh([(.52,.36,-.4),(.52,1.28,-.4),(.26,1.28,-.4),(.40,.91,-.4)],[(0,1,2,3)],glass)
        for x,z in [(-.42,-.53),(.32,-.50),(0,-.57)]:
            mesh([(x,.025,z),(x+.11,.025,z+.02),(x+.05,.035,z-.09)],[(0,1,2)],glass)
    anchor('Door',(-.525,.83,-.40))

def vehicle(truck):
    # Octagonal horizontal sections give the coachwork softly clipped corners.
    def shell(rings, col):
        verts = []
        for y, w, front, rear, c in rings:
            verts.extend([(x,y,z) for x,z in [
                (-w+c,front),(w-c,front),(w,front+c),(w,rear-c),
                (w-c,rear),(-w+c,rear),(-w,rear-c),(-w,front+c)]])
        faces = [tuple(range(7,-1,-1))]
        for j in range(len(rings)-1):
            for i in range(8):
                a=j*8+i
                b=j*8+(i+1)%8
                faces.append((a,b,b+8,a+8))
        faces.append(tuple(range((len(rings)-1)*8,len(rings)*8)))
        mesh(verts, [tuple(reversed(f)) for f in faces], col)
    navy='263d63'
    gold='e9b74b'
    cream='f2dfb3'
    mint='56b9a6'
    body=cream if truck else navy
    trim=mint if truck else gold
    glass='29485b'
    rubber='242936'
    metal='a9bfc5'
    dark='344458'
    box((0,.52,0),(2.14,.24,4.75),dark)
    shell([(.59,1.12,-2.48,2.48,.14),(.78,1.2,-2.5,2.5,.16),
           (1.23,1.2,-2.46,2.48,.16)],body)
    if truck:
        shell([(1.16,1.18,-1.28,2.47,.12),(2.46,1.18,-1.28,2.47,.12),
               (2.59,1.08,-1.19,2.38,.16)],body)
        shell([(1.18,1.13,-2.43,-1.12,.12),(1.85,1.06,-2.22,-1.12,.12),
               (1.94,1.00,-2.15,-1.12,.12)],body)
    else:
        shell([(1.18,1.18,-1.26,2.47,.12),(2.36,1.18,-1.26,2.47,.12),
               (2.48,1.08,-1.17,2.38,.16)],body)
        shell([(1.18,1.13,-2.43,-1.12,.12),(1.85,1.06,-2.22,-1.12,.12),
               (1.94,1.00,-2.15,-1.12,.12)],body)
    # Windshield follows the sloping cab face.
    mesh([(-.91,1.31,-2.407),(.91,1.31,-2.402),(.87,1.80,-2.249),(-.87,1.80,-2.249)],
         [(3,2,1,0)],glass)
    for s in (-1,1):
        mesh([(s*1.13,1.32,-2.23),(s*1.13,1.32,-1.33),
              (s*1.075,1.79,-1.33),(s*1.075,1.79,-2.10)],[(3,2,1,0) if s>0 else (0,1,2,3)],glass)
        box((s*1.207,1.13,.55),(.025,.17,3.72),trim)
        box((s*1.208,.91,.55),(.026,.045,3.72),trim)
        box((s*1.19,1.24,-1.55),(.055,.055,.22),metal)
        box((s*1.25,1.40,-2.10),(.20,.055,.06),dark)
        box((s*1.34,1.49,-2.10),(.09,.24,.19),metal)
        for z in (-1.62,1.56):
            cyl((s*1.12,.43,z),.425,.29,rubber,16,'x')
            cyl((s*1.275,.43,z),.24,.035,metal,12,'x')
            cyl((s*1.30,.43,z),.105,.04,dark,10,'x')
        box((s*.85,.99,-2.49),(.35,.19,.055),'ffe5a0')
        box((s*.98,.98,2.49),(.20,.32,.055),'d94c42')
        if truck:
            # Framed serving hatch, striped canopy and counter.
            box((s*1.193,1.89,.53),(.045,.85,2.55),trim)
            box((s*1.224,1.89,.53),(.035,.69,2.35),glass)
            box((s*1.25,1.89,.53),(.035,.69,.045),metal)
            box((s*1.30,1.49,.53),(.26,.075,2.62),cream)
            for i in range(10):
                box((s*1.30,2.31,-.65+i*.26),(.30,.13,.26),
                    'e88977' if i%2 else cream)
        else:
            box((s*1.195,1.81,.55),(.035,.83,2.9),'d8d4bf')
            box((s*1.22,1.81,.55),(.03,.75,2.81),navy)
            # Laundry emblem and clean horizontal bars.
            cyl((s*1.25,1.83,.50),.29,.04,gold,16,'x')
            cyl((s*1.28,1.83,.50),.20,.04,navy,16,'x')
            for z in (-.40,1.40):
                box((s*1.25,1.83,z),(.04,.065,.45),gold)
    box((0,.63,-2.53),(2.25,.17,.15),metal)
    box((0,.63,2.53),(2.25,.17,.15),metal)
    box((0,.96,-2.49),(1.13,.22,.07),dark)
    for y in (.90,1.00):
        box((0,y,-2.534),(.92,.025,.025),metal)
    for s in (-1,1):
        box((s*.48,1.78,2.485),(.91,1.13,.035),trim)
        box((s*.48,1.78,2.511),(.84,1.06,.025),body)
        box((s*.12,1.46,2.54),(.05,.19,.05),metal)
    if truck:
        # Rooftop scoop sign, cone and scoops.
        box((0,2.63,.50),(.23,.13,1.65),trim)
        # Flared wafer cone and rounded strawberry scoop.
        shell([(2.67,.07,.43,.57,.04),(3.06,.26,.24,.76,.15)],'dc9452')
        shell([(3.03,.27,.23,.77,.15),(3.15,.34,.16,.84,.20),
               (3.32,.29,.21,.79,.17),(3.42,.15,.35,.65,.09)],'f47b8a')
        cyl((0,3.44,.50),.105,.07,cream,12,'y')
    for i,(x,z) in enumerate([(-.55,-1.65),(.55,-1.65),(-.55,.15),(.55,.15)]):
        anchor('Seat_'+str(i),(x,.94,z))
    anchor('Door',(0,.95,2.55))

def build(name,budget,fn,position,scale,*args):
    global vertices,faces,colors,markers
    vertices,faces,colors,markers=[],[],[],[]
    fn(*args)
    data=bpy.data.meshes.new(name)
    data.from_pydata(vertices,[],faces)
    data.update()
    tris=len(data.loop_triangles)
    print(name,tris,flush=True)
    assert tris < budget
    attr=data.color_attributes.new(name="Palette",type="BYTE_COLOR",domain="POINT")
    for item,color in zip(attr.data,colors):
        item.color_srgb=color
    # Keep opaque vehicles in the depth-writing pass.
    if name in ("getaway_van","ice_cream_truck"):
        opaque=material.copy()
        alpha=opaque.node_tree.nodes.get("Principled BSDF").inputs["Alpha"]
        opaque.node_tree.links.remove(alpha.links[0])
        data.materials.append(opaque)
    else:
        data.materials.append(material)
    obj=bpy.data.objects.new(name,data)
    scene.collection.objects.link(obj)
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    for m in markers:
        m.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(out/(name+".glb")),use_selection=True,
        export_format="GLB",export_yup=True,export_vertex_color="MATERIAL")
    for m in markers:
        bpy.data.objects.remove(m,do_unlink=True)
    obj.location=xyz(position)
    obj.scale=(scale,)*3

build("getaway_van",3000,vehicle,(-2.6,0,2.6),.94,False)
build("ice_cream_truck",3500,vehicle,(1.3,0,3.1),.94,True)
build("snow_globe_prize",1500,globe,(0,0,-1.9),1.4)
for i,state in enumerate(("open","shattered")):
    build("display_case_"+state,800,display_case,(-2.6+5.2*i,0,-1.6),1.2,bool(i))
powers=dict(shrink="3a86ff",stretch="52b788",doodle="f5b800",swap="fb8500",grow="e63946",phase="9d4edd")
for i,(power,tint) in enumerate(powers.items()):
    build("power_canister_"+power,500,canister,((i-2.5)*.72,0,-3.6),1.6,tint)

# A single studio frame. The display layout and floor are never exported.
scene.render.engine="CYCLES"
scene.cycles.samples=6
scene.render.resolution_x=scene.render.resolution_y=1024
scene.render.resolution_percentage=100
scene.world=bpy.data.worlds.new("Studio")
scene.world.color=(.38,.42,.52)
bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.01))
floor=bpy.data.materials.new("Slate")
floor.diffuse_color=(.045,.065,.1,1)
bpy.context.object.data.materials.append(floor)
def aim(o):
    o.rotation_euler=(Vector((0,0,1))-o.location).to_track_quat("-Z","Y").to_euler()
for loc,power in [((-4,-5,9),1450),((3,5,7),1700),((6,-4,5),650)]:
    bpy.ops.object.light_add(type="AREA",location=loc)
    light=bpy.context.object
    light.data.energy=power
    light.data.size=5
    aim(light)
bpy.ops.object.camera_add(location=(6,18,12))
scene.camera=bpy.context.object
aim(scene.camera)
scene.camera.data.type="ORTHO"
scene.camera.data.ortho_scale=11.9
scene.render.filepath=str(out/"preview.png")
bpy.ops.render.render(write_still=True)
