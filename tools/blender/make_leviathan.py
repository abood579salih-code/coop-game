"""Gerald, the sleeping harbor beast. Front +Y, metres."""
import bpy as b
from math import sin, cos, pi, radians
from mathutils import Vector, Euler
from pathlib import Path
out=Path(__file__).resolve().parents[2]/"game/assets/models/villains/leviathan"
out.mkdir(parents=True,exist_ok=True)
b.ops.wm.read_factory_settings(use_empty=True)
scene=b.context.scene
scene.render.fps=30
sea=(.035,.28,.30); light=(.08,.48,.46); deep=(.018,.105,.16)
mint=(.21,.70,.57); belly=(.91,.66,.31); cream=(1,.86,.57)
ink=(.025,.039,.07); lid=(.075,.35,.34); coral=(.86,.23,.12)
gold=(.91,.53,.13); stone=(.32,.43,.43)
geo={}
heads={"Body":(0,0,1.25),"Head":(0,1,1.3),"Jaw":(0,1.2,.98),
       "Tail":(0,-1,1.18),"Fluke":(-.42,-2.65,1.2)}
for s,t in [(1,"L"),(-1,"R")]:
    heads["Fore"+t]=(s*.83,.57,1.12)
    heads["Hind"+t]=(s*.80,-.80,1.06)
    heads["Fin"+t]=(s*.88,-.05,1.48)
def add(bone,v,f,col):
    vs,fs,cs=geo.setdefault(bone,([],[],[]))
    n=len(vs); vs.extend(v); fs.extend(tuple(n+i for i in face) for face in f)
    cs.extend([(*col,1)]*len(v))
def oval(bone,c,r,col,rot=(0,0,0),n=10,m=5):
    M=Euler(tuple(radians(q) for q in rot)).to_matrix()
    v=[]
    for j in range(m+1):
        t=-pi/2+.012+(pi-.024)*j/m
        for i in range(n):
            a=2*pi*i/n
            v.append(tuple(Vector(c)+M@Vector((r[0]*cos(t)*cos(a),r[1]*cos(t)*sin(a),r[2]*sin(t)))))
    f=[tuple(reversed(range(n)))]
    for j in range(m):
        for i in range(n):
            a=j*n+i; d=j*n+(i+1)%n
            f.append((a,d,d+n,a+n))
    f.append(tuple(range(m*n,(m+1)*n)))
    add(bone,v,f,col)
def tube(bone,rings,col,n=14):
    # rings in ascending Y, (y,x,z,rx,rz)
    v=[(x+rx*cos(2*pi*i/n),y,z+rz*sin(2*pi*i/n)) for y,x,z,rx,rz in rings for i in range(n)]
    f=[tuple(range(n))]
    for j in range(len(rings)-1):
        for i in range(n):
            a=j*n+i; d=j*n+(i+1)%n
            f.append((a,a+n,d+n,d))
    f.append(tuple(reversed(range((len(rings)-1)*n,len(rings)*n))))
    add(bone,v,f,col)
def blade(bone,points,thick,col):
    n=len(points); v=[(x-thick,y,z) for x,y,z in points]+[(x+thick,y,z) for x,y,z in points]
    add(bone,v,[tuple(reversed(range(n))),tuple(range(n,2*n))]+
        [(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)],col)
tube("Body",[(-1.35,0,1.18,.44,.43),(-.95,0,1.22,.82,.72),(-.3,0,1.29,1.02,.91),
             (.4,0,1.34,1.02,.89),(.95,0,1.35,.77,.64),(1.20,0,1.35,.53,.48)],sea)
oval("Body",(0,.02,.91),(.86,1.14,.57),belly,n=14,m=6)
for y in [-.78,-.40,0,.40,.77]:
    oval("Body",(0,y,.58),(.58,.105,.105),cream,n=10,m=3)
tube("Tail",[(-2.76,-.42,1.18,.16,.16),(-2.40,-.48,1.15,.24,.24),(-1.95,-.30,1.13,.36,.35),
             (-1.52,-.08,1.15,.48,.47),(-1.12,0,1.20,.62,.57)],sea)
for s in [-1,1]:
    oval("Fluke",(-.42+s*.36,-2.83,1.25),(.53,.23,.12),light,rot=(0,s*-12,s*24),n=10,m=4)
    oval("Fluke",(-.42+s*.52,-2.88,1.30),(.33,.12,.055),mint,rot=(0,0,s*24),n=8,m=3)
tube("Head",[(.79,0,1.41,.68,.62),(1.13,0,1.48,.83,.65),(1.55,0,1.48,.82,.55),
             (1.90,0,1.40,.67,.36),(2.02,0,1.38,.42,.22)],light)
oval("Jaw",(0,1.55,1.03),(.68,.58,.23),belly,n=14,m=5)
oval("Jaw",(0,1.70,1.15),(.59,.39,.10),ink,n=12,m=4)
oval("Jaw",(0,1.79,1.19),(.33,.23,.065),coral,n=10,m=4)
for s in [-1,1]:
    # Relaxed eyes with a heavy upper lid and a dark crease.
    oval("Head",(s*.65,1.43,1.65),(.22,.32,.23),deep,rot=(0,0,s*8))
    oval("Head",(s*.75,1.52,1.65),(.15,.24,.15),cream)
    oval("Head",(s*.844,1.60,1.64),(.072,.105,.105),ink,n=8,m=4)
    oval("Head",(s*.892,1.63,1.685),(.025,.035,.035),cream,n=6,m=3)
    oval("Head",(s*.73,1.45,1.79),(.23,.34,.17),lid,rot=(12,s*8,0))
    oval("Head",(s*.73,1.36,1.91),(.15,.26,.07),mint,rot=(12,0,0),n=9,m=4)
    oval("Head",(s*.30,1.94,1.56),(.14,.10,.085),deep,n=9,m=4)
    oval("Head",(s*.30,2.015,1.57),(.074,.045,.045),ink,n=8,m=3)
    for k in range(3):
        oval("Head",(s*(.48+.095*k),1.85-.12*k,1.35+.04*(k%2)),(.046,.052,.042),mint,n=7,m=3)
    for k in range(3):
        oval("Jaw",(s*(.20+.14*k),1.95-.08*k,1.20),(.047,.055,.08),cream,n=7,m=3)
    t="L" if s==1 else "R"
    for name,y,x in [("Fore",.63,.87),("Hind",-.80,.82)]:
        bone=name+t
        oval(bone,(s*x,y,.86),(.37,.39,.52),sea,rot=(8,s*12,0),n=11,m=5)
        oval(bone,(s*(x+.09),y+.06,.43),(.29,.32,.35),light,n=10,m=4)
        oval(bone,(s*(x+.10),y+.16,.20),(.36,.43,.20),deep,n=11,m=4)
        for k in [-1,0,1]:
            oval(bone,(s*(x+.10)+k*.18,y+.45,.18),(.105,.18,.105),cream,n=7,m=3)
    pts=[(s*.87,.18,1.59),(s*1.27,.03,1.52),(s*1.58,-.56,1.23),
         (s*1.36,-.52,1.27),(s*1.18,-.68,1.20),(s*.89,-.38,1.40)]
    # Side fins use thickness along X.
    blade("Fin"+t,pts,.055,light)
    oval("Fin"+t,(s*1.19,-.20,1.43),(.11,.38,.09),mint,rot=(15,s*20,0),n=8,m=3)
# Broad, rounded coral-colored dorsal sails
for i,(y,z,h) in enumerate([( .75,1.99,.36),(.34,2.12,.49),(-.12,2.16,.53),(-.57,2.04,.46),(-.99,1.79,.37),(-1.42,1.56,.30),(-1.83,1.39,.23)]):
    bone="Body" if y> -1.2 else "Tail"
    blade(bone,[(0,y+.20,z-.06),(0,y+.13,z+h*.63),(0,y-.04,z+h),
                (0,y-.19,z+h*.60),(0,y-.22,z-.07)],.075,coral)
    oval(bone,(0,y,z+.015),(.105,.20,.09),gold,n=8,m=3)
# Tiny harbor beacon on a stone plinth, a playful hint of the harbor above.
oval("Body",(0,-.38,2.18),(.24,.25,.10),stone,n=10,m=4)
tube("Body",[(-.48,0,2.29,.12,.07),(-.28,0,2.29,.12,.07)],gold,n=8)

def box(bone,c,r,col):
    x,y,z=c; a,d,h=r
    v=[(x+sx*a,y+sy*d,z+sz*h) for sz in [-1,1] for sy in [-1,1] for sx in [-1,1]]
    add(bone,v,[(0,2,3,1),(4,5,7,6),(0,1,5,4),(2,6,7,3),(0,4,6,2),(1,3,7,5)],col)
box("Body",(0,-.38,2.38),(.105,.105,.14),cream)
box("Body",(0,-.38,2.51),(.14,.14,.035),coral)
box("Body",(0,-.38,2.57),(.075,.075,.065),gold)
oval("Body",(0,-.38,2.65),(.15,.15,.065),deep,n=8,m=3)
# Side markings follow the flanks.
for s in [-1,1]:
    for i in range(5):
        y=.55-i*.34
        x=s*(.99-.13*abs(y))
        oval("Body",(x,y,1.48+.09*(i%2)),(.045,.12,.10),mint,rot=(20,0,0),n=7,m=3)
rig=b.data.objects.new("Gerald",b.data.armatures.new("Gerald rig"))
scene.collection.objects.link(rig)
b.context.view_layer.objects.active=rig
b.ops.object.select_all(action="DESELECT"); rig.select_set(True)
b.ops.object.mode_set(mode="EDIT")
for name,head in heads.items():
    bone=rig.data.edit_bones.new(name)
    bone.head=head; bone.tail=Vector(head)+Vector((0,.22,0))
    if name!="Body":
        bone.parent=rig.data.edit_bones["Head" if name=="Jaw" else "Tail" if name=="Fluke" else "Body"]
b.ops.object.mode_set(mode="OBJECT")
mat=b.data.materials.new("Marine enamel")
mat.use_nodes=True
bs=mat.node_tree.nodes.get("Principled BSDF")
vc=mat.node_tree.nodes.new("ShaderNodeVertexColor"); vc.layer_name="Paint"
mat.node_tree.links.new(vc.outputs["Color"],bs.inputs["Base Color"])
bs.inputs["Roughness"].default_value=.48
for name,(verts,faces,colors) in geo.items():
    data=b.data.meshes.new(name)
    data.from_pydata(verts,[],faces); data.update()
    attr=data.color_attributes.new(name="Paint",type="FLOAT_COLOR",domain="POINT")
    for i,col in enumerate(colors): attr.data[i].color=col
    data.materials.append(mat)
    obj=b.data.objects.new(name+" sculpt",data); scene.collection.objects.link(obj)
    obj.parent=rig
    group=obj.vertex_groups.new(name=name); group.add(list(range(len(verts))),1,"REPLACE")
    obj.modifiers.new("Skin","ARMATURE").object=rig
    for p in data.polygons: p.use_smooth=True
rig.animation_data_create()
for clip,length in [("sleep_breathe",90),("stir",45),("wake_roar",60),("idle",60),("defeated",45)]:
    action=b.data.actions.new(clip); rig.animation_data.action=action
    for k in range(5):
        frame=1+round(k*length/4)
        wave=sin(2*pi*k/4); rise=sin(pi*k/4)
        for p in rig.pose.bones:
            name=p.name
            p.rotation_mode="XYZ"; p.rotation_euler=(0,0,0); p.location=(0,0,0); p.scale=(1,1,1)
            if clip=="sleep_breathe":
                if name=="Body": p.scale=(1+.018*wave,1,1+.026*wave)
                if name=="Head": p.rotation_euler.x=radians(2*wave)
                if name in ("Tail","Fluke"): p.rotation_euler.z=radians(3*wave)
            elif clip=="stir":
                if name=="Head": p.rotation_euler.z=radians(18*rise)
                if name=="Tail": p.rotation_euler.z=radians(-14*rise)
                if name.startswith("Fin"): p.rotation_euler.y=radians(12*rise)
            elif clip=="wake_roar":
                if name=="Jaw": p.rotation_euler.x=radians(-42*rise)
                if name=="Head": p.rotation_euler.x=radians(15*rise)
                if name=="Tail": p.rotation_euler.z=radians(12*wave)
                if name.startswith("Fin"): p.rotation_euler.y=radians((22 if name.endswith("L") else -22)*rise)
            elif clip=="idle":
                if name=="Head": p.rotation_euler.z=radians(7*wave)
                if name=="Tail": p.rotation_euler.z=radians(6*wave)
            elif clip=="defeated":
                if name=="Head": p.rotation_euler.x=radians(-12*k/4)
                if name=="Jaw": p.rotation_euler.x=radians(-7*k/4)
                if name.startswith("Fin"): p.rotation_euler.y=radians((18 if name.endswith("L") else -18)*k/4)
            for prop in ("rotation_euler","location","scale"): p.keyframe_insert(prop,frame=frame)
    track=rig.animation_data.nla_tracks.new(); track.name=clip
    track.strips.new(clip,1,action); rig.animation_data.action=None
scene.frame_set(1)
for p in rig.pose.bones:
    p.rotation_euler=(0,0,0); p.location=(0,0,0); p.scale=(1,1,1)
b.ops.export_scene.gltf(filepath=str(out/"leviathan.glb"),export_animation_mode="NLA_TRACKS",export_yup=True)
scene.world=b.data.worlds.new("Studio"); scene.world.color=(.055,.065,.095)
def aim(obj):
    obj.rotation_euler=(Vector((0,-.15,1.22))-obj.location).to_track_quat("-Z","Y").to_euler()
for pos,power,color,size in [((3.5,4.5,6),700,(1,.83,.65),4),((-4,1,4),480,(.53,.77,1),3.5),((1,-4,5),850,(1,.64,.35),3)]:
    b.ops.object.light_add(type="AREA",location=pos)
    light=b.context.object; light.data.energy=power; light.data.color=color; light.data.size=size; aim(light)
b.ops.object.camera_add(location=(7,4.2,3.4))
scene.camera=b.context.object; aim(scene.camera)
scene.camera.data.type="ORTHO"; scene.camera.data.ortho_scale=6.2
scene.render.engine="CYCLES"; scene.cycles.samples=16
scene.render.resolution_x=scene.render.resolution_y=1024
scene.render.resolution_percentage=100
scene.render.dither_intensity=0
scene.render.image_settings.color_mode="RGB"
scene.render.filepath=str(out/"preview.png")
b.ops.render.render(write_still=True)

