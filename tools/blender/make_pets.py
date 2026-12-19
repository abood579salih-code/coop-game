"""Run Blender 4.5 in background with -P tools/blender/make_pets.py."""
import math
from pathlib import Path
import bpy
from mathutils import Vector

out = Path(__file__).resolve().parents[2] / "game/assets/models/pets"
out.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
material = bpy.data.materials.new("Jar palette")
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


scene.render.fps=30

def ell(center,radii,color,n=8,m=5):
    pts=[]
    for j in range(1,m):
        a=math.pi*j/m
        for i in range(n):
            b=math.tau*i/n
            pts.append(tuple(x+r*d for x,r,d in zip(center,radii,
                       (math.sin(a)*math.cos(b),-math.cos(a),math.sin(a)*math.sin(b)))))
    k=len(pts)
    pts += [(center[0],center[1]+s*radii[1],center[2]) for s in (-1,1)]
    polys=[]
    for i in range(n):
        h=(i+1)%n
        polys += [(k,i,h),(k+1,k-n+h,k-n+i)]
        for j in range(m-2):
            a,b=j*n+i,j*n+h
            polys.append((a,a+n,b+n,b))
    mesh(pts,polys,color)

def part(name,pivot):
    global vertices,faces,colors
    vertices,faces,colors=[],[],[]
    parts[name]=(xyz(pivot),vertices,faces,colors)

def jar(state):
    marble,gold,ink,velvet='E8DECA','E4AA41','25314D','B73049'
    part("plinth",(0,0,0))
    for y,w,h,c in [(.07,1.5,.14,ink),(.16,1.46,.04,gold),(.45,1.36,.54,marble),
                    (.735,1.48,.05,gold),(.78,1.5,.04,ink)]:
        box((0,y,0),(w,h,w),c)
    cyl((0,.84,0),.66,.08,gold,20)
    cyl((0,.90,0),.57,.07,velvet,20)
    part("plaque",(0,.45,.7))
    box((0,.45,.70),(1.20,.36,.05),gold)
    glyph=dict(S="74617",L="44447",I="72227",G="34553",H="55755",T="72222",
               W="55775",E="74647",A="25755",R="65765")
    for j,ch in enumerate("SLIGHT WEAR"):
        if ch==' ': continue
        for k,bits in enumerate(glyph[ch]):
            for i in range(3):
                if int(bits)&(4>>i):
                    x=((j-5)*4+i-1)*.025
                    y=.45+(2-k)*.043
                    mesh([(x-.0126,y-.022,.727),(x+.0126,y-.022,.727),
                          (x+.0126,y+.022,.727),(x-.0126,y+.022,.727)],[(0,1,2,3)],ink)
    if state==2:
        for j in range(14):
            a=j*math.tau/14
            x,z=.55*math.cos(a),.55*math.sin(a)
            part("shard_%02d"%j,(x,.94,z))
            mesh([(x,.94,z),(x-.17*math.sin(a),.94,z+.17*math.cos(a)),
                  (x+.06*math.cos(a),1.02+.12*(j%3),z+.06*math.sin(a))],
                  [(0,1,2)],'A9E2ECA0')
        return
    part("glass",(0,.88,0))
    n=24
    for lo,hi,r,s in [(.88,2.88,.62,.62),(2.88,3.04,.62,.51),
                      (3.04,3.16,.51,.32),(3.16,3.22,.32,.06)]:
        pts=[(w*math.cos(i*math.tau/n),y,w*math.sin(i*math.tau/n))
             for y,w in [(lo,r),(hi,s)] for i in range(n)]
        mesh(pts,[(i,i+n,(i+1)%n+n,(i+1)%n) for i in range(n)],'8BDDED34')
    # Hollow brass collar keeps the hero cavity unobstructed.
    for i in range(n):
        a,b=i*math.tau/n,(i+1)*math.tau/n
        mesh([(.635*math.cos(t),y,.635*math.sin(t)) for t in (a,b) for y in (2.80,2.89)],
             [(0,1,3,2)],gold)
    ell((0,3.26,0),(.105,.11,.105),gold,12,6)
    if state==1:
        part("fracture",(0,1.8,.62))
        for direction in (1,-1):
            for path in [[(-.28,2.79),(.03,2.33),(-.11,2.04),(.18,1.75),(.09,1.44),(.31,.91)],
                         [(-.11,2.04),(-.32,2.17),(-.51,1.97)],[(.18,1.75),(.37,1.91),(.47,1.76)]]:
                for p,q in zip(path,path[1:]):
                    for j in range(5):
                        strip=[]
                        for t in (j/5,(j+1)/5):
                            y=p[1]+t*(q[1]-p[1])
                            for d in (-.014,.014):
                                a=p[0]+t*(q[0]-p[0])+d
                                strip.append((.626*math.sin(a),y,direction*.626*math.cos(a)))
                        mesh(strip,[(0,1,3,2)],'E9FFFF')

def cat():
    orange = 'E99035'
    light = 'F6AE55'
    stripe = 'B85C23'
    cream = 'FFE2B0'
    pink = 'E98E91'
    dark = '38271C'
    gold = 'EAB83D'
    part('body', (0, 0, 0))
    ell((0,.205,.025),(.175,.16,.25),orange,10,5)
    ell((0,.145,-.015),(.137,.105,.203),cream,8,4)
    # Side markings
    for s in (-1,1):
        for z, y in [(-.095,.266),(.005,.285),(.105,.275),(.19,.243)]:
            ell((s*.139,y,z),(.025,.065,.023),stripe,6,3)
    ell((0,.29,-.175),(.132,.09,.105),gold,10,4)
    ell((0,.222,-.265),(.035,.038,.016),gold,8,4)
    part('head', (0,.29,-.19))
    ell((0,.325,-.245),(.17,.123,.138),orange,10,5)
    # Triangular ears
    for s in (-1,1):
        x=s*.10
        v=[(x-.055,.393,-.295),(x+.055,.393,-.295),(x+s*.018,.49,-.277),
           (x-.048,.394,-.226),(x+.048,.394,-.226),(x+s*.018,.482,-.255)]
        mesh(v,[(0,1,2),(3,5,4),(0,3,4,1),(0,2,5,3),(1,4,5,2)],orange)
        mesh([(x-.031,.407,-.297),(x+.031,.407,-.297),(x+s*.014,.47,-.282)],[(0,1,2)],pink)
        ell((s*.078,.34,-.352),(.052,.053,.035),dark,6,3)
        ell((s*.078,.341,-.375),(.042,.044,.023),'72B85B',8,4)
        ell((s*.078,.341,-.394),(.012,.033,.009),dark,6,3)
        ell((s*.068,.36,-.4),(.009,.009,.005),'FFF6DD',6,3)
        ell((s*.047,.273,-.355),(.056,.044,.036),cream,8,4)
        for z in (-.29,-.26):
            ell((s*.151,.299,z),(.021,.014,.031),stripe,6,3)
    ell((0,.297,-.391),(.026,.017,.019),pink,8,4)
    for x in (-.052,0,.052):
        ell((x,.421,-.302),(.014,.027,.019),stripe,6,3)
    part('tail', (0,.20,.23))
    # Curved tail built from connected overlapping sections
    pts=[(0,.20,.23),(.015,.23,.29),(.05,.28,.335),(.10,.34,.35),(.15,.39,.33),(.18,.415,.285),(.175,.42,.25)]
    for i,p in enumerate(pts):
        r=.046-i*.003
        ell(p,(r,r,r*1.23),stripe if i in (2,4,6) else orange,8,4)
    for i,(x,z) in enumerate([(-.105,-.12),(.105,-.12),(-.105,.17),(.105,.17)]):
        part('leg'+str(i),(x,.17,z))
        ell((x,.133,z),(.067,.104,.073),orange,8,4)
        ell((x,.069,z-.012),(.052,.064,.059),cream,8,4)
        ell((x,.039,z-.031),(.062,.039,.079),cream,8,4)
def bowl():
    red = 'C63842'
    trim = 'F9C85B'
    tire = '293345'
    chrome = 'B9D5DB'
    part('body', (0,0,0))
    box((0,.16,0), (.78,.09,.78), red)
    box((0,.205,0), (.70,.025,.70), 'F05C51')
    # Glass vessel and rolled lip
    ell((0,.59,0), (.425,.38,.425), 'A7E6EF19', 16, 8)
    cyl((0,.91,0), .24, .036, 'A7E6EF88', 16)
    cyl((0,.235,0), .24, .04, trim, 16)
    for x in (-.31,.31):
        for z in (-.28,.28):
            pass
    for i, (x,z) in enumerate(((-.36,-.27),(.36,-.27),(-.36,.27),(.36,.27))):
        part('wheel%d' % i, (x,.105,z))
        cyl((x,.105,z), .105, .085, tire, 12, axis='x')
        outer = x + (.048 if x > 0 else -.048)
        cyl((outer,.105,z), .055, .018, chrome, 12, axis='x')
        cyl((outer + (.01 if x > 0 else -.01),.105,z), .021, .02, trim, 8, axis='x')
    part('water', (0,.49,0))
    ell((0,.47,0), (.37,.23,.37), '36BCD72A', 12, 6)
    # Little bubbles
    for x,y,z,r in ((-.25,.72,0,.026),(-.21,.79,.02,.018),(.22,.67,.12,.018)):
        ell((x,y,z), (r,r,r), 'C8F6F8AA', 6, 4)
    part('fish', (0,.58,0))
    ell((0,.57,0), (.125,.135,.225), 'F79023', 12, 6)
    ell((0,.51,-.025), (.105,.075,.17), 'FFD273', 10, 5)
    # Tail fan, dorsal fin
    mesh([(-.15,.46,.32),(.15,.46,.32),(.14,.70,.32),(-.14,.70,.32),(0,.57,.14)], [(0,1,4),(1,2,4),(2,3,4),(3,0,4)], 'F36A20')
    ell((0,.69,.03), (.035,.095,.115), 'F36A20', 8, 4)
    for s in (-1,1):
        ell((s*.12,.55,.01), (.07,.035,.10), 'FFAE39', 8, 4)
        ell((s*.084,.60,-.163), (.060,.066,.052), 'FFF0BF', 8, 5)
        ell((s*.09,.61,-.202), (.033,.043,.032), '242E39', 8, 5)
        ell((s*.098,.63,-.22), (.013,.014,.012), 'FFFFFF', 6, 4)

def vacuum():
    dark = '414B58'
    grey = '667482'
    yellow = 'FFC43D'
    white = 'E7F0F0'
    part('body', (0,0,0))
    cyl((0,.045,0), .345, .07, dark, 24)
    cyl((0,.095,0), .36, .075, yellow, 24)
    cyl((0,.145,0), .337, .052, grey, 24)
    cyl((0,.174,0), .303, .036, white, 24)
    # Lid seam and inset control strip
    box((0,.194,.17), (.18,.012,.066), grey)
    for x in (-.105,.105):
        ell((x,.198,-.045), (.082,.026,.105), '81939D', 12, 5)
        ell((x,.213,-.05), (.071,.026,.091), 'FFF4D6', 12, 5)
        ell((x,.234,-.075), (.035,.018,.052), '243246', 10, 5)
        ell((x-.012,.249,-.093), (.012,.009,.015), 'FFFFFF', 6, 4)
    for x in (-.085,-.043,0,.043,.085):
        box((x,.195,.095), (.018,.009,.043), grey)
    part('led', (0,.20,.17))
    ell((0,.204,.17), (.039,.012,.021), '43F58A', 10, 4)
    part('brush', (.28,.035,-.24))
    cyl((.28,.035,-.24), .045, .045, dark, 10)
    # Three flexible bristle fans
    import math
    for a in (0, 2.0944, 4.1888):
        cx, cz = .28, -.24
        dx, dz = math.cos(a), math.sin(a)
        px, pz = -dz, dx
        mesh([(cx+dx*r+px*w,.027,cz+dz*r+pz*w) for r,w in ((.025,-.012),(.15,-.035),(.17,.035),(.025,.012))], [(0,1,2),(0,2,3)], '38404A')
        for offset in (-.02,0,.02):
            box((cx+dx*.15+px*offset,.022,cz+dz*.15+pz*offset), (.018,.028,.018), '8995A1')
from mathutils import Matrix

def animate(o, key, pivot):
    for clip in ('walk','idle'):
        moving = clip == 'walk'
        for frame in range(1,32,3):
            t = math.tau*(frame-1)/30
            w = math.sin(t)
            o.location = pivot
            o.rotation_euler = (0,0,0)
            o.scale = (1,1,1)
            if key.startswith('leg'):
                if moving:
                    o.rotation_euler.x = (.46 if key[-1] in '03' else -.46)*w
            elif key == 'tail':
                o.rotation_euler.z = .38*w
            elif key == 'head':
                o.rotation_euler.x = .065*w
            elif key.startswith('wheel'):
                o.rotation_euler.x = -t if moving else 0
            elif key == 'brush':
                o.rotation_euler.z = t if moving else .1*w
            elif key == 'led':
                o.scale = (1+.12*w,)*3
            elif key in ('fish','water'):
                o.rotation_euler.y = (.16 if moving else .035)*w
                if key == 'fish':
                    o.location.z += .03*w
                    o.rotation_euler.z = .23*w
            elif key == 'body':
                o.scale.z = 1 + (.018 if moving else .009)*math.sin(2*t)
            for path in ('rotation_euler','location','scale'):
                o.keyframe_insert(data_path=path,frame=frame)
        anim = o.animation_data
        action = anim.action
        anim.action = None
        track = anim.nla_tracks.new()
        track.name = clip
        track.strips.new(clip,1,action)

for name,build,x,y,size,angle in [
    ('cat',cat,2,1.45,2.5,.45), ('goldfish_bowl',bowl,0,1.45,1.44,-.72),
    ('vacuum',vacuum,-2,1.45,2.2,-.45),
    ('jar',lambda:jar(0),2,-1,1,0), ('jar_cracked',lambda:jar(1),0,-1,1,0),
    ('jar_shattered',lambda:jar(2),-2,-1,1,0)]:
    parts = {}
    build()
    bpy.ops.object.select_all(action='DESELECT')
    objects = []
    pet = not name.startswith('jar')
    for key,(pivot,verts,polys,palette) in parts.items():
        data = bpy.data.meshes.new(key)
        data.from_pydata([Vector(v)-Vector(pivot) for v in verts],[],polys)
        data.update()
        attr = data.color_attributes.new(name='Palette',type='BYTE_COLOR',domain='POINT')
        for item,color in zip(attr.data,palette):
            item.color_srgb = color
        data.materials.append(material)
        obj = bpy.data.objects.new(key,data)
        scene.collection.objects.link(obj)
        if not pet:
            data.transform(Matrix.Rotation(math.pi,4,"Z"))
            pivot = (-pivot[0],-pivot[1],pivot[2])
        obj.location = pivot
        obj.select_set(True)
        objects.append((obj,pivot))
        if pet:
            animate(obj,key,pivot)
    scene.frame_set(1)
    bpy.ops.export_scene.gltf(filepath=str(out/(name+'.glb')),use_selection=True,
        export_format='GLB',export_vertex_color='MATERIAL',export_animation_mode='NLA_TRACKS',
        export_animations=pet,export_frame_range=False)
    for obj,pivot in objects:
        obj.animation_data_clear()
        obj.name = name+'_'+obj.name
        obj.location = Vector((x,y,0))+Matrix.Rotation(angle,3,'Z') @ Vector(pivot)*size
        obj.rotation_euler = (0,0,angle)
        obj.scale = (size,)*3

# A single studio frame. The display layout and floor are never exported.
scene.render.engine="CYCLES"
scene.cycles.samples=12
scene.render.resolution_x=scene.render.resolution_y=1024
scene.render.resolution_percentage=100
scene.world=bpy.data.worlds.new("Studio")
scene.world.color=(.38,.42,.52)
bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.01))
floor=bpy.data.materials.new("Slate")
floor.diffuse_color=(.045,.065,.1,1)
bpy.context.object.data.materials.append(floor)
def aim(o):
    o.rotation_euler=(Vector((0,0,1.20))-o.location).to_track_quat("-Z","Y").to_euler()
for loc,power in [((-4,-5,9),1450),((3,5,7),1700),((6,-4,5),650)]:
    bpy.ops.object.light_add(type="AREA",location=loc)
    light=bpy.context.object
    light.data.energy=power
    light.data.size=5
    aim(light)
bpy.ops.object.camera_add(location=(1,18,12))
scene.camera=bpy.context.object
aim(scene.camera)
scene.camera.data.type="ORTHO"
scene.camera.data.ortho_scale=7.0
scene.render.filepath=str(out/"preview.png")
bpy.ops.render.render(write_still=True)
