"""The Mime — living statue, front +Y."""
import bpy as b
from math import sin, cos, pi, radians
from mathutils import Vector, Euler
from pathlib import Path
out=Path(__file__).resolve().parents[2]/"game/assets/models/villains/mime"
out.mkdir(parents=True,exist_ok=True)
b.ops.wm.read_factory_settings(use_empty=True)
scene=b.context.scene
scene.render.fps=30
ink=(.018,.022,.035); hair=(.025,.032,.049); sheen=(.060,.078,.115)
white=(.88,.86,.77); bright=(.99,.96,.86); gray=(.36,.39,.43)
red=(.72,.025,.045); scarlet=(.98,.08,.07); gold=(.95,.52,.08)
geo={}
def mesh(bone,v,f,col):
    vv,ff,cc=geo.setdefault(bone,([],[],[]))
    n=len(vv); vv.extend(v); ff.extend(tuple(n+i for i in face) for face in f)
    cc.extend([(*col,1)]*len(v))
def loft(bone,rings,col,n=10):
    v=[(x+rx*cos(2*pi*i/n),y+ry*sin(2*pi*i/n),z) for z,x,y,rx,ry in rings for i in range(n)]
    f=[tuple(reversed(range(n)))]
    for j in range(len(rings)-1):
        for i in range(n):
            a=j*n+i; d=j*n+(i+1)%n
            f.append((a,d,d+n,a+n))
    f.append(tuple(range((len(rings)-1)*n,len(rings)*n)))
    mesh(bone,v,f,col)
def oval(bone,center,size,col,rot=(0,0,0),n=8,rows=4):
    mat=Euler(tuple(radians(x) for x in rot)).to_matrix()
    v=[]
    for j in range(rows+1):
        t=-pi/2+.03+(pi-.06)*j/rows
        for i in range(n):
            a=2*pi*i/n
            v.append(tuple(mat@Vector((size[0]*cos(t)*cos(a),size[1]*cos(t)*sin(a),size[2]*sin(t)))+Vector(center)))
    f=[tuple(reversed(range(n)))]
    for j in range(rows):
        for i in range(n):
            a=j*n+i; d=j*n+(i+1)%n
            f.append((a,d,d+n,a+n))
    f.append(tuple(range(rows*n,(rows+1)*n)))
    mesh(bone,v,f,col)
def panel(bone,pts,col,depth=.008):
    n=len(pts)
    mesh(bone,pts+[(x,y-depth,z) for x,y,z in pts],
         [tuple(range(n)),tuple(reversed(range(n,2*n)))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)],col)
# Tailored trousers and shoes
for s,t in [(1,"L"),(-1,"R")]:
    leg="Leg"+t; shin="Shin"+t; x=s*.115
    loft(leg,[(.46,x,0,.074,.076),(.65,x,0,.097,.104),(.88,x,0,.099,.105)],ink)
    loft(shin,[(.13,x,0,.054,.061),(.30,x,0,.072,.075),(.49,x,0,.074,.078)],hair)
    loft(shin,[(.02,x,.055,.073,.151),(.055,x,.055,.079,.157),(.10,x,.05,.073,.145),(.17,x,0,.057,.067)],ink)
    loft(shin,[(.025,x,.055,.076,.154),(.041,x,.055,.078,.157)],sheen)
    oval(shin,(x,.154,.088),(.052,.025,.018),sheen,n=8,rows=3)
    # Narrow trouser piping
    panel(leg,[(x+s*.08,.04,.85),(x+s*.09,.04,.85),(x+s*.07,.044,.49),(x+s*.062,.046,.49)],gray)
# Torso horizontal bands follow the fitted silhouette
loft("Body",[(.80,0,0,.19,.112),(.93,0,0,.173,.112),(1.20,0,0,.221,.133),(1.37,0,0,.253,.123),(1.43,0,0,.11,.087)],white,12)
def torso_radius(z):
    rings=[(.80,.19,.112),(.93,.173,.112),(1.20,.221,.133),(1.37,.253,.123),(1.43,.11,.087)]
    for (a,x,y),(c,xx,yy) in zip(rings,rings[1:]):
        if a<=z<=c:
            f=(z-a)/(c-a); return x+(xx-x)*f,y+(yy-y)*f
    return .2,.12
for z in [.86,.95,1.04,1.13,1.22,1.31]:
    rings=[]
    for h in [z,z+.038]:
        x,y=torso_radius(h); rings.append((h,0,0,x+.003,y+.003))
    loft("Body",rings,ink,12)
loft("Body",[(.83,0,0,.196,.12),(.885,0,0,.186,.118)],ink,12)
# Suspender ribbons curve over shoulders
for s in [-1,1]:
    x=s*.14
    panel("Body",[(x-.023,.108,.87),(x+.023,.108,.87),(s*.175+.025,.105,1.35),(s*.175-.025,.105,1.35)],hair,.012)
    panel("Body",[(s*.175-.025,.105,1.35),(s*.175+.025,.105,1.35),(s*.175+.025,-.105,1.35),(s*.175-.025,-.105,1.35)],hair,.005)
    panel("Body",[(x-.023,-.11,.87),(x+.023,-.11,.87),(s*.175+.025,-.105,1.35),(s*.175-.025,-.105,1.35)],hair)
    oval("Body",(x,.123,.89),(.024,.012,.025),gold,n=8,rows=3)
# scarf wrap and asymmetrical tails
loft("Body",[(1.385,0,0,.115,.096),(1.43,0,0,.128,.11),(1.49,0,0,.095,.087)],red,10)
loft("Body",[(1.435,0,0,.13,.112),(1.451,0,0,.122,.107)],scarlet,10)
oval("Body",(.06,.091,1.415),(.06,.036,.047),red)
panel("Body",[(.035,.11,1.43),(.085,.113,1.40),(.13,.145,1.19),(.07,.15,1.22)],red)
panel("Body",[(.055,.118,1.42),(.10,.10,1.40),(.23,.12,1.30),(.16,.14,1.29)],scarlet)
for s,t in [(1,"L"),(-1,"R")]:
    upper="Upper"+t; fore="Fore"+t; hand="Hand"+t; x=s*.255
    loft(upper,[(1.10,s*.32,0,.063,.064),(1.26,s*.29,0,.078,.079),(1.37,x,0,.083,.085)],white,8)
    loft(upper,[(1.22,s*.299,0,.075,.078),(1.26,s*.29,0,.079,.082)],ink,8)
    loft(fore,[(.91,s*.35,0,.055,.057),(1.00,s*.34,0,.067,.069),(1.12,s*.32,0,.063,.064)],white,8)
    loft(fore,[(1.05,s*.33,0,.069,.071),(1.085,s*.326,0,.067,.069)],ink,8)
    loft(fore,[(.88,s*.35,0,.083,.081),(.94,s*.35,0,.071,.069)],gray,8)
    loft(fore,[(.882,s*.35,0,.085,.083),(.90,s*.35,0,.082,.08)],bright,8)
    oval(hand,(s*.35,0,.839),(.082,.059,.091),bright,n=8,rows=4)
    oval(hand,(s*.286,.024,.85),(.034,.043,.061),white,rot=(0,s*22,0),n=6,rows=3)
    # Individually sculpted fingers, index extended
    for i in range(4):
        xx=s*(.307+i*.029)
        length=([.100,.029,.027,.025] if t=="R" else [.066,.043,.041,.036])[i]
        oval(hand,(xx,.012,.793-length*.38),(.017,.031,length*.62),bright,n=6,rows=3)
    for dx in [-.033,0,.033]:
        panel(hand,[(s*.35+dx-.004,.057,.866),(s*.35+dx+.004,.057,.866),(s*.35+dx,.06,.831)],gray,.003)
# Ivory mask with angular painted eyes and brows
loft("Head",[(1.46,0,0,.065,.064),(1.50,0,.01,.091,.084),(1.61,0,0,.132,.11),(1.71,0,-.007,.12,.102)],white,12)
oval("Head",(0,.111,1.591),(.031,.045,.042),bright,n=6,rows=3)
for s in [-1,1]:
    oval("Head",(s*.128,0,1.60),(.027,.029,.044),white,n=8,rows=3)
    panel("Head",[(s*.021,.113,1.625),(s*.088,.102,1.65),(s*.112,.083,1.623),(s*.073,.105,1.604)],ink)
    oval("Head",(s*.063,.115,1.624),(.020,.009,.013),bright,n=8,rows=3)
    oval("Head",(s*.061,.124,1.624),(.008,.006,.012),ink,n=6,rows=3)
    panel("Head",[(s*.016,.114,1.66),(s*.062,.113,1.682),(s*.111,.085,1.674),(s*.074,.108,1.664)],ink)
    panel("Head",[(s*.063,.112,1.604),(s*.084,.10,1.598),(s*.073,.108,1.566)],ink)
panel("Head",[(-.044,.097,1.55),(-.01,.108,1.542),(.039,.099,1.558),(.014,.108,1.533),(-.018,.106,1.534)],red)
# Swept sculptural black quiff, layered locks
oval("Head",(0,-.024,1.706),(.142,.127,.095),ink,n=10,rows=4)
oval("Head",(0,-.105,1.684),(.115,.066,.106),hair,n=8,rows=4)
for i in range(4):
    oval("Head",((i-1.5)*.053-.012,.003,1.737+.012*cos(i)),(.045,.121,.067),sheen if i%2 else hair,rot=(15,-28,0),n=8,rows=3)
for s in [-1,1]:
    oval("Head",(s*.115,-.035,1.648),(.028,.078,.075),hair,rot=(15,0,0),n=8,rows=3)
heads={"Body":(0,0,.86),"Head":(0,0,1.46)}
for s,t in [(1,"L"),(-1,"R")]:
    heads.update({"Leg"+t:(s*.115,0,.86),"Shin"+t:(s*.115,0,.47),
                  "Upper"+t:(s*.255,0,1.36),"Fore"+t:(s*.32,0,1.11),"Hand"+t:(s*.35,0,.89)})
height=max(p[2] for v,f,c in geo.values() for p in v)
base=min(p[2] for v,f,c in geo.values() for p in v)
scale=1.8/(height-base)
def grounded(p): return (Vector(p)-Vector((0,0,base)))*scale
rig=b.data.objects.new("The Mime",b.data.armatures.new("Mime rig")); scene.collection.objects.link(rig)
b.context.view_layer.objects.active=rig
b.ops.object.select_all(action="DESELECT"); rig.select_set(True)
b.ops.object.mode_set(mode="EDIT")
for name,head in heads.items():
    bone=rig.data.edit_bones.new(name); bone.head=grounded(head); bone.tail=bone.head+Vector((0,0,.12))
    if name!="Body":
        parent="Body"
        for prefix,par in [("Shin","Leg"),("Fore","Upper"),("Hand","Fore")]:
            if name.startswith(prefix): parent=par+name[-1]
        bone.parent=rig.data.edit_bones[parent]
b.ops.object.mode_set(mode="OBJECT")
mat=b.data.materials.new("Mime painted vertex colors"); mat.use_nodes=True
vc=mat.node_tree.nodes.new("ShaderNodeVertexColor"); vc.layer_name="Paint"
bs=mat.node_tree.nodes.get("Principled BSDF")
mat.node_tree.links.new(vc.outputs["Color"],bs.inputs["Base Color"]); bs.inputs["Roughness"].default_value=.55
for name,(v,f,c) in geo.items():
    data=b.data.meshes.new(name); data.from_pydata([tuple(grounded(p)) for p in v],[],f); data.update()
    attr=data.color_attributes.new(name="Paint",type="FLOAT_COLOR",domain="POINT")
    for i,col in enumerate(c): attr.data[i].color=col
    data.materials.append(mat)
    obj=b.data.objects.new(name+" sculpt",data); scene.collection.objects.link(obj); obj.parent=rig
    group=obj.vertex_groups.new(name=name); group.add(list(range(len(v))),1,"REPLACE")
    obj.modifiers.new("Skin","ARMATURE").object=rig
print("TRIANGLES",sum(len(face)-2 for v,f,c in geo.values() for face in f))
rig.animation_data_create()
for clip,length in [("idle",60),("walk",30),("invisible_wall",60),("point_accuse",48),("bow",60)]:
    action=b.data.actions.new(clip); rig.animation_data.action=action
    for k in range(5):
        wave=sin(2*pi*k/4); rise=sin(pi*k/4); frame=1+round(k*length/4)
        for p in rig.pose.bones:
            name=p.name; side=1 if name.endswith("L") else -1
            p.rotation_mode="XYZ"; p.rotation_euler=(0,0,0)
            if clip=="idle":
                if name=="Head": p.rotation_euler.z=radians(8*wave)
            elif clip=="walk":
                if name.startswith("Leg"): p.rotation_euler.x=radians(26*side*wave)
                if name.startswith("Shin"): p.rotation_euler.x=radians(-12*max(0,side*wave))
                if name.startswith("Upper"): p.rotation_euler.x=radians(-20*side*wave)
            elif clip=="invisible_wall":
                if name.startswith("Upper"):
                    p.rotation_euler.x=radians(78*rise)
                    p.rotation_euler.y=radians(-side*9*rise)
                if name.startswith("Hand"): p.rotation_euler.x=radians(70*rise)
                if name=="Head": p.rotation_euler.x=radians(-8*rise)
            elif clip=="point_accuse":
                if name=="UpperR": p.rotation_euler.x=radians(88*rise)
                if name=="ForeR": p.rotation_euler.x=radians(5*rise)
                if name=="HandR": p.rotation_euler.x=radians(8*rise)
                if name=="UpperL": p.rotation_euler.y=radians(14*rise)
                if name=="Head": p.rotation_euler.z=radians(-12*rise)
            elif clip=="bow":
                # Cancel the waist pivot on both legs so shoes stay planted.
                if name.startswith("Leg"): p.rotation_euler.x=radians(78*rise)
                if name=="Body": p.rotation_euler.x=radians(-78*rise)
                if name=="Head": p.rotation_euler.x=radians(18*rise)
                if name.startswith("Upper"): p.rotation_euler.x=radians(-18*rise)
            p.keyframe_insert("rotation_euler",frame=frame)
    track=rig.animation_data.nla_tracks.new(); track.name=clip
    track.strips.new(clip,1,action); rig.animation_data.action=None
scene.frame_set(1)
b.ops.export_scene.gltf(filepath=str(out/"mime.glb"),export_animation_mode="NLA_TRACKS",export_yup=True)
scene.world=b.data.worlds.new("Studio"); scene.world.color=(.055,.065,.095)
def aim(obj): obj.rotation_euler=(Vector((0,0,.91))-obj.location).to_track_quat("-Z","Y").to_euler()
for pos,power,color,size in [((2.6,4,4.3),420,(1,.83,.67),3),((-3,2,2.7),230,(.55,.74,1),2.5),((1,-3,3.8),570,(.58,.72,1),2.4)]:
    b.ops.object.light_add(type="AREA",location=pos)
    obj=b.context.object; obj.data.energy=power; obj.data.color=color; obj.data.size=size; aim(obj)
b.ops.object.camera_add(location=(2,5.6,2.15))
scene.camera=b.context.object; aim(scene.camera)
scene.camera.data.type="ORTHO"; scene.camera.data.ortho_scale=2.13
scene.render.engine="CYCLES"; scene.cycles.samples=12
scene.render.resolution_x=scene.render.resolution_y=1024
scene.render.resolution_percentage=100; scene.render.dither_intensity=0
scene.render.image_settings.color_mode="RGB"
scene.render.filepath=str(out/"preview.png")
b.ops.render.render(write_still=True)


