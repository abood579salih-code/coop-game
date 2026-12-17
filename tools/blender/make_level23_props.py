"""Run Blender 4.5 in background with -P tools/blender/make_level23_props.py."""
import math
from pathlib import Path
import bpy
from mathutils import Vector

root = Path(__file__).resolve().parents[2] / "game/assets/models"
root.mkdir(parents=True, exist_ok=True)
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



l2_gold = 'D7A84C'
l2_dark = '28354C'
l2_cream = 'F4E2B7'
l2_red = 'B94F4D'
l2_glass = '74B7C1'
l2_wood = '714737'

def l2_ring(x,y,z,r,ri,c,n=24):
    v = [(x+rad*math.sin(2*math.pi*i/n),y+rad*math.cos(2*math.pi*i/n),z) for rad in (r,ri) for i in range(n)]
    mesh(v,[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)],c)

def l2_hand(x,y,z,dx,dy,w,c):
    length=math.hypot(dx,dy)
    px,py=-dy*w/length,dx*w/length
    mesh([(x+px,y+py,z),(x-px,y-py,z),(x+dx,y+dy,z)],[(2,1,0)],c)

def l2_dial(x,y,z,r):
    cyl((x,y,z+.045),r,.09,l2_gold,32,'z')
    cyl((x,y,z-.015),r*.88,.04,l2_cream,32,'z')
    for i in range(12):
        a=2*math.pi*i/12
        xx=x+math.sin(a)*r*.72
        yy=y+math.cos(a)*r*.72
        box((xx,yy,z-.045),(r*.065,r*.13,.025),l2_dark)
    l2_hand(x,y,z-.07,r*.48,r*.24,r*.075,l2_dark)
    l2_hand(x,y,z-.08,-r*.13,r*.58,r*.045,l2_red)
    cyl((x,y,z-.09),r*.09,.045,l2_gold,12,'z')

def l2_mantle_clock():
    box((0,.12,0),(1.5,.24,.65),l2_wood)
    box((0,.27,0),(1.38,.09,.59),l2_gold)
    box((0,.84,0),(1.13,1.08,.48),l2_wood)
    cyl((0,1.31,0),.57,.48,l2_wood,24,'z')
    l2_dial(0,1.31,-.27,.48)
    for x in (-.62,.62):
        box((x,.83,-.19),(.09,1.05,.12),l2_gold)
        cyl((x,.38,-.19),.09,.1,l2_gold)
    anchor('front',(0,1.31,-.4))

def l2_vault_clock():
    box((0,.15,0),(2,.3,1),l2_dark)
    box((0,.37,0),(1.7,.14,.8),l2_gold)
    box((0,1.55,0),(1.42,2.25,.55),l2_wood)
    box((0,1.05,-.3),(.88,1.06,.1),l2_dark)
    box((0,1.12,-.38),(.055,.86,.045),l2_gold)
    cyl((0,.76,-.4),.23,.08,l2_gold,20,'z')
    l2_dial(0,2.12,-.36,.66)
    box((0,2.79,0),(1.65,.16,.7),l2_gold)
    anchor('clock_face',(0,2.12,-.5))

def l2_regulator_bob():
    cyl((0,.4,0),.4,.24,l2_gold,24,'z')
    cyl((0,.4,-.14),.32,.09,l2_wood,24,'z')
    l2_ring(0,.4,-.195,.28,.24,l2_gold)
    box((0,.86,0),(.12,.95,.12),l2_gold)
    cyl((0,1.36,0),.19,.15,l2_dark,16,'z')
    l2_ring(0,1.36,-.09,.16,.10,l2_gold,16)
    anchor('carry',(0,.92,0))

def l2_eta_tv():
    box((0,.13,0),(1.15,.26,.65),l2_dark)
    box((0,.42,0),(.24,.46,.25),l2_gold)
    box((0,1.03,0),(1.65,.95,.65),l2_wood)
    box((-.18,1.06,-.34),(1.16,.7,.08),l2_gold)
    box((-.18,1.06,-.39),(1.04,.58,.05),l2_dark)
    # Seven-segment ETA, 01:59.
    for x,segments in zip((-.56,-.34,-.04,.18),("abcdfg","acdfg","bc","abcdef")):
        for segment,(dx,dy) in zip("abcdefg",[(0,2),(1,1),(1,-1),(0,-2),(-1,-1),(-1,1),(0,0)]):
            if segment in segments:
                box((x-dx*.069,1.06+dy*.092,-.43),(.025,.16,.02) if dx else (.14,.025,.02),l2_glass)
    for y in (.99,1.13):
        box((-.19,y,-.43),(.032,.04,.02),l2_red)
    for yy in (.94,1.22):
        cyl((.57,yy,-.36),.12,.12,l2_gold,12,'z')
    box((0,1.58,0),(.12,.25,.12),l2_gold)
    box((0,1.93,0),(1.18,.89,.54),l2_dark)
    l2_dial(0,1.98,-.31,.44)
    for y,w in [(2.45,1.5),(2.57,1.28),(2.69,.95)]:
        box((0,y,0),(w,.12,.72),l2_gold if y!=2.57 else l2_wood)
    anchor('screen',(-.18,1.06,-.45))

def l2_gear(x,y,z,r,n):
    cyl((x,y,z),r*.8,.18,l2_gold,24,'z')
    cyl((x,y,z-.11),r*.48,.08,l2_dark,16,'z')
    cyl((x,y,z-.17),r*.18,.09,l2_gold,12,'z')
    for i in range(n):
        a=2*math.pi*i/n
        box((x+r*.86*math.sin(a),y+r*.86*math.cos(a),z),(r*.18,r*.18,.18),l2_gold)

def l2_master_gears():
    box((0,.13,0),(2,.26,.85),l2_dark)
    box((0,1.02,.23),(1.8,1.65,.24),l2_wood)
    l2_gear(-.43,1.32,-.06,.57,12)
    l2_gear(.51,.79,-.18,.4,10)
    for x in (-.73,0,.73):
        box((x,.38,-.38),(.13,.2,.22),l2_red)
    anchor('brakes',(0,.48,-.45))

def l2_hour_safe():
    box((0,.13,0),(2,.26,1),l2_dark)
    box((0,1.35,0),(1.85,2.3,.75),l2_dark)
    box((0,1.38,-.39),(1.64,2.08,.15),l2_gold)
    box((0,1.38,-.49),(1.48,1.92,.12),l2_wood)
    l2_dial(-.16,1.62,-.57,.51)
    for y in (.73,2.05):
        box((-.85,y,-.46),(.17,.28,.2),l2_gold)
    box((.64,1.27,-.59),(.24,.52,.12),l2_dark)
    for i in range(3):
        box((.64,1.1+i*.16,-.665),(.13,.09,.04),l2_cream)
    for y in (.55,1.02):
        box((-.16,y,-.61),(.52,.055,.06),l2_gold)
    for y in (.59,.98):
        mesh([(-.37,y,-.62),(.05,y,-.62),(-.16,.785,-.62)],[(0,1,2)],l2_cream)
    anchor('Door',(-.85,1.38,-.5))
    anchor('keypad',(.64,1.27,-.7))

def l2_spare_minute():
    box((0,.13,0),(1.55,.26,.95),l2_dark)
    box((0,.29,0),(1.42,.1,.84),l2_gold)
    box((0,2.54,0),(1.42,.18,.84),l2_gold)
    box((0,2.66,0),(1.55,.1,.95),l2_dark)
    for x in (-.61,.61):
        for z in (-.32,.32):
            cyl((x,1.42,z),.065,2.18,l2_gold,10)
    # Faceted glass chambers meet at the narrow waist.
    rings=[(.38,.48),(.57,.46),(1.36,.075),(1.49,.075),(2.29,.46),(2.45,.48)]
    n=12
    v=[(r*math.cos(2*math.pi*i/n),y,r*math.sin(2*math.pi*i/n)) for y,r in rings for i in range(n)]
    f=[(j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i) for j in range(len(rings)-1) for i in range(n)]
    mesh(v,[tuple(reversed(face)) for face in f],'74B7C160')
    cyl((0,2.27,0),.29,.16,l2_gold,16)
    cyl((0,1.45,0),.035,1.55,l2_gold,8)
    anchor('carry',(0,1.42,0))

LEVEL2 = {
    'mantle_clock': l2_mantle_clock,
    'vault_clock': l2_vault_clock,
    'regulator_bob': l2_regulator_bob,
    'eta_clock_tower': l2_eta_tv,
    'master_gears': l2_master_gears,
    'hour_safe': l2_hour_safe,
    'spare_minute': l2_spare_minute,
}



l3_navy='24374B'
l3_brass='C79B51'
l3_bone='D7D1A1'
l3_skin='708A5C'
l3_dark='425A48'
l3_acid='C64839'
l3_light='E89A55'

def l3_ring_mesh(l3_rings, l3_color, l3_n=12):
    l3_v=[]
    for l3_y,l3_rx,l3_rz,l3_x,l3_z in l3_rings:
        for l3_i in range(l3_n):
            l3_a=2*math.pi*l3_i/l3_n
            l3_v.append((l3_x+l3_rx*math.cos(l3_a),l3_y,l3_z+l3_rz*math.sin(l3_a)))
    l3_f=[]
    for l3_j in range(len(l3_rings)-1):
        for l3_i in range(l3_n):
            l3_a=l3_j*l3_n+l3_i
            l3_b=l3_j*l3_n+(l3_i+1)%l3_n
            l3_f.append((l3_a,l3_a+l3_n,l3_b+l3_n,l3_b))
    mesh(l3_v,l3_f,l3_color)

def l3_acid_pool_tile():
    box((0,.055,0),(1.96,.11,1.96),l3_dark)
    box((0,.115,0),(1.82,.06,1.82),'8D302D')
    box((0,.155,0),(1.74,.025,1.74),l3_acid)
    for l3_s in (-1,1):
        box((l3_s*.94,.18,0),(.08,.15,1.96),l3_skin)
        box((0,.18,l3_s*.94),(1.80,.15,.08),l3_skin)
    for l3_x,l3_z,l3_r in [(-.52,-.45,.12),(.21,-.31,.18),(-.18,.39,.15),(.57,.52,.09)]:
        l3_ring_mesh([(.17,l3_r,l3_r,l3_x,l3_z),(.19,l3_r*.78,l3_r*.78,l3_x,l3_z)],l3_light,10)
    anchor('Surface',(0,.17,0))

def l3_sleeper_nest():
    cyl((0,.10,0),.94,.20,l3_dark,16)
    l3_ring_mesh([(.18,.93,.93,0,0),(.40,.91,.91,0,0),(.52,.78,.78,0,0),(.37,.65,.65,0,0),(.22,.52,.52,0,0)],l3_skin,16)
    cyl((0,.23,0),.55,.08,l3_bone,16)
    for l3_i in range(12):
        l3_a=2*math.pi*l3_i/12
        l3_x=.78*math.cos(l3_a)
        l3_z=.78*math.sin(l3_a)
        l3_ring_mesh([(.38,.11,.11,l3_x,l3_z),(.56,.09,.09,l3_x,l3_z),(.64,.02,.02,l3_x*.96,l3_z*.96)],l3_bone,6)
    l3_ring_mesh([(.27,.43,.37,0,-.04),(.47,.42,.35,0,-.04),(.65,.30,.26,0,.01),(.72,.10,.10,0,.02)],l3_skin,12)
    l3_ring_mesh([(.28,.31,.18,0,-.32),(.40,.30,.17,0,-.32),(.45,.21,.13,0,-.31)],l3_bone,10)
    cyl((0,.43,-.31),.12,.04,l3_skin,10)
    for l3_x in (-.20,.20):
        box((l3_x,.565,-.215),(.16,.035,.045),l3_dark)
    anchor('Rest',(0,.72,0))

def l3_noise_meter_pillar():
    box((0,.09,0),(.82,.18,.82),l3_navy)
    box((0,.20,0),(.72,.06,.72),l3_brass)
    box((0,1.05,0),(.48,1.65,.46),l3_navy)
    box((0,1.12,-.244),(.39,1.24,.045),l3_brass)
    box((0,1.12,-.273),(.31,1.14,.025),'192C39')
    for l3_i in range(8):
        box((0,.64+l3_i*.135,-.295),(.23,.085,.025),l3_skin if l3_i<3 else l3_light if l3_i<6 else l3_acid)
    cyl((0,1.92,0),.32,.14,l3_brass,12)
    cyl((0,2.07,0),.21,.19,l3_acid,12)
    cyl((0,2.18,0),.25,.05,l3_navy,12)
    anchor('Readout',(0,1.12,-.30))

def l3_feeder_chute():
    box((0,.09,0),(1.82,.18,1.72),l3_navy)
    l3_ring_mesh([(.18,.42,.42,0,0),(.57,.42,.42,0,0),(1.12,.83,.77,0,0),(1.25,.84,.78,0,0),(1.25,.70,.64,0,0),(.64,.32,.32,0,0)],l3_skin,12)
    l3_ring_mesh([(1.11,.85,.79,0,0),(1.18,.86,.80,0,0)],l3_brass,12)
    for l3_x in (-.73,.73):
        box((l3_x,.53,0),(.11,.70,.16),l3_navy)
        cyl((l3_x,.91,0),.10,.08,l3_brass,8)
    anchor('Feed',(0,1.25,0))

def l3_pyloric_door():
    box((0,.08,0),(1.94,.16,.62),l3_navy)
    for l3_x in (-.87,.87):
        box((l3_x,1.10,0),(.20,2.04,.44),l3_dark)
        box((l3_x,1.10,-.24),(.08,1.90,.05),l3_brass)
    box((0,2.10,0),(1.94,.22,.44),l3_dark)
    box((0,1.12,0),(1.50,1.88,.24),l3_skin)
    for l3_x in (-.50,0,.50):
        box((l3_x,1.13,-.14),(.045,1.73,.05),l3_dark)
    cyl((0,1.16,-.21),.28,.10,l3_brass,12,'z')
    cyl((0,1.16,-.28),.16,.08,l3_navy,10,'z')
    box((0,1.16,-.33),(.39,.07,.07),l3_brass)
    anchor('Door',(0,1.12,-.34))

def l3_winch():
    box((0,.10,0),(1.86,.20,1.58),l3_navy)
    for l3_x in (-.72,.72):
        box((l3_x,.62,0),(.20,1.0,.58),l3_dark)
        cyl((l3_x,.90,0),.20,.24,l3_brass,10,'x')
    cyl((0,.90,0),.27,1.35,l3_skin,14,'x')
    for l3_x in (-.57,-.38,-.19,0,.19,.38,.57):
        cyl((l3_x,.90,0),.30,.055,l3_bone,12,'x')
    for l3_x in (-.66,.66):
        cyl((l3_x,.90,0),.36,.085,l3_brass,12,'x')
    box((.89,.90,0),(.18,.09,.09),l3_brass)
    box((.94,.70,0),(.09,.42,.09),l3_brass)
    cyl((.94,.50,0),.09,.12,l3_navy,10,'x')
    anchor('Crank',(0.97,.50,0))

LEVEL3={
    'acid_pool_tile':l3_acid_pool_tile,
    'sleeper_nest':l3_sleeper_nest,
    'noise_meter_pillar':l3_noise_meter_pillar,
    'feeder_chute':l3_feeder_chute,
    'pyloric_door':l3_pyloric_door,
    'winch':l3_winch,
}

def package():
    """Braced shipping crate with a two-line, geometry-only manifest."""
    timber, trim, iron, ivory = 'A7653B','DDA35A','19334B','FFF1C4'
    box((0,.83,0),(1.78,1.46,1.46),timber)
    for i in range(7):
        box(((i-3)*.24,1.57,0),(.225,.045,1.42),trim if i%2 else timber)
    for y in (.10,1.58):
        box((0,y,0),(1.92,.20,1.60),trim)
    for s in (-1,1):
        for t in (-1,1):
            box((s*.865,.84,t*.74),(.15,1.35,.12),iron)
            for y in (.32,1.37):
                cyl((s*.865,y,t*.81),.036,.032,trim,6,'z')
        box((s*.68,.855,0),(.095,1.71,1.64),iron)
        box((s*.925,.84,0),(.14,.13,.66),iron)
        anchor("Grip_L" if s<0 else "Grip_R",(s*.99,.84,0))
    box((0,.87,-.763),(1.28,.77,.045),ivory)
    glyphs=dict(P="75744",A="25755",C="34443",K="55655",G="34553",
                E="74647",L="44447",I="72227",V="55552",M="57755",
                U="55557",D="65556")
    for row,line in enumerate(("PACKAGE","CLIVE MUDGE")):
        step=.038 if not row else .027
        for j,ch in enumerate(line):
            if ch==' ': continue
            for k,bits in enumerate(glyphs[ch]):
                for i in range(3):
                    if int(bits)&(4>>i):
                        x=-((j-(len(line)-1)/2)*4+i-1)*step
                        y=1.04-row*.34-k*.047+.094
                        w=step*.505
                        mesh([(x-w,y-.024,-.788),(x-w,y+.024,-.788),
                              (x+w,y+.024,-.788),(x+w,y-.024,-.788)],[(0,1,2,3)],iron)
LEVEL3["package_clive_mudge"]=package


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
    # Disable blending on solid props.
    if all(c[3] == 1 for c in colors):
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


def gallery(level,builders,order):
    global out
    out=root/f"level_0{level}_props"
    out.mkdir(parents=True,exist_ok=True)
    for obj in list(scene.objects):
        bpy.data.objects.remove(obj,do_unlink=True)
    slots=[(-2.6,2.2),(0,2.2),(2.6,2.2),(-3.3,-1.85),(-1.1,-1.85),(1.1,-1.85),(3.3,-1.85)]
    for name,(x,z) in zip(order,slots,strict=True):
        build(name,1200,builders[name],(x,0,z),1)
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
    bpy.ops.object.camera_add(location=(4,19,11))
    scene.camera=bpy.context.object
    aim(scene.camera)
    scene.camera.data.type="ORTHO"
    scene.camera.data.ortho_scale=9.5
    scene.render.filepath=str(out/"preview.png")
    bpy.ops.render.render(write_still=True)


gallery(2,LEVEL2,["vault_clock","eta_clock_tower","spare_minute","mantle_clock","master_gears","regulator_bob","hour_safe"])
gallery(3,LEVEL3,["noise_meter_pillar","pyloric_door","package_clive_mudge","acid_pool_tile","sleeper_nest","winch","feeder_chute"])
