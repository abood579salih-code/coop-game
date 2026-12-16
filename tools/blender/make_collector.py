"""Cornelius P. Mint, the Collector. Front is +Y, units are metres."""
import bpy as b
from math import sin, cos, pi, radians
from mathutils import Vector, Euler
from pathlib import Path

out = Path(__file__).resolve().parents[2] / "game/assets/models/villains/collector"
out.mkdir(parents=True, exist_ok=True)
b.ops.wm.read_factory_settings(use_empty=True)
scene = b.context.scene
scene.render.fps = 30
wine=(.25,.018,.048); red=(.46,.038,.071); shade=(.09,.009,.025)
gold=(.91,.49,.075); pale=(1,.77,.32); ivory=(.91,.87,.72)
hair=(.71,.73,.69); hi=(.95,.91,.77); dark=(.025,.018,.035)
skin=(.69,.32,.19); blush=(.83,.43,.28); glass=(.29,.71,.72)
geo={}
boneheads={"Body":(0,0,.83),"Head":(0,0,1.43),
           "ArmL":(.29,0,1.39),"ArmR":(-.29,0,1.39),
           "LegL":(.145,0,.84),"LegR":(-.145,0,.84),
           "TailL":(.15,-.12,.91),"TailR":(-.15,-.12,.91)}
def mesh(bone, verts, faces, col):
    v,f,c=geo.setdefault(bone,([],[],[]))
    n=len(v); v.extend(verts); f.extend(tuple(n+i for i in face) for face in faces)
    c.extend([(*col,1)]*len(verts))
def loft(bone, rings, col, n=12):
    # ring = (z, x, y, x-radius, y-radius)
    verts=[(x+rx*cos(2*pi*i/n),y+ry*sin(2*pi*i/n),z)
           for z,x,y,rx,ry in rings for i in range(n)]
    faces=[tuple(reversed(range(n)))]
    for j in range(len(rings)-1):
        for i in range(n):
            a=j*n+i; d=j*n+(i+1)%n
            faces.append((a,d,d+n,a+n))
    faces.append(tuple(range((len(rings)-1)*n,len(rings)*n)))
    mesh(bone,verts,faces,col)
def oval(bone, center, size, col, rot=(0,0,0), n=10, rows=5):
    mat=Euler(tuple(radians(x) for x in rot)).to_matrix()
    verts=[]
    for j in range(rows+1):
        t=-pi/2+.015+(pi-.03)*j/rows
        for i in range(n):
            a=2*pi*i/n
            v=mat@Vector((size[0]*cos(t)*cos(a),size[1]*cos(t)*sin(a),size[2]*sin(t)))+Vector(center)
            verts.append(tuple(v))
    faces=[tuple(reversed(range(n)))]
    for j in range(rows):
        for i in range(n):
            a=j*n+i; d=j*n+(i+1)%n
            faces.append((a,d,d+n,a+n))
    faces.append(tuple(range(rows*n,(rows+1)*n)))
    mesh(bone,verts,faces,col)
def panel(bone, points, col, depth=.014):
    n=len(points)
    verts=points+[(x,y-depth,z) for x,y,z in points]
    mesh(bone,verts,[tuple(range(n)),tuple(reversed(range(n,2*n)))]+
         [(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)],col)
def ringfront(bone, x,y,z, radius, tube, col):
    verts=[]
    n=16; m=5
    for i in range(n):
        a=2*pi*i/n
        for j in range(m):
            t=2*pi*j/m; r=radius+tube*cos(t)
            verts.append((x+r*cos(a),y+tube*sin(t),z+r*sin(a)))
    mesh(bone,verts,[(i*m+j,((i+1)%n)*m+j,((i+1)%n)*m+(j+1)%m,i*m+(j+1)%m)
                     for i in range(n) for j in range(m)],col)
for s,tag in [(1,"L"),(-1,"R")]:
    leg="Leg"+tag; arm="Arm"+tag; x=s*.145
    loft(leg,[(.17,x,0,.086,.086),(.43,x,0,.103,.105),(.72,x,0,.12,.12),(.86,x,0,.11,.11)],shade)
    loft(leg,[(.035,x,.05,.095,.19),(.075,x,.05,.104,.19),(.15,x,.035,.095,.16),(.22,x,0,.082,.086)],dark)
    loft(leg,[(.025,x,.05,.099,.192),(.05,x,.05,.101,.193)],gold)
    oval(leg,(x,.174,.137),(.055,.018,.027),gold,n=8,rows=3)
    loft(arm,[(.91,s*.405,.015,.075,.074),(1.08,s*.395,0,.092,.09),(1.31,s*.33,0,.112,.11),(1.42,s*.28,0,.09,.095)],wine)
    oval(arm,(s*.30,0,1.39),(.115,.12,.094),red,n=10,rows=4)
    loft(arm,[(.99,s*.409,0,.09,.09),(1.055,s*.403,0,.097,.098)],gold)
    loft(arm,[(.90,s*.415,.01,.08,.078),(.99,s*.409,0,.09,.09)],ivory)
    oval(arm,(s*.42,.025,.866),(.077,.075,.104),ivory,n=10,rows=4)
    oval(arm,(s*.373,.066,.87),(.035,.041,.065),hi,n=8,rows=3)
    for k in range(3):
        oval(arm,(s*(.423+.018*k),.072,1.011),(.013,.013,.013),pale,n=6,rows=3)
    tail="Tail"+tag
    pts=[(s*.015,-.12,.96),(s*.245,-.08,.94),(s*.37,-.19,.51),
         (s*.30,-.25,.37),(s*.095,-.25,.52)]
    panel(tail,pts,gold,.026)
    panel(tail,[(x,y-.03,z+.012) for x,y,z in pts],wine,.012)
loft("Body",[(.79,0,0,.235,.14),(.96,0,0,.218,.145),(1.23,0,0,.273,.16),(1.39,0,0,.30,.145),(1.44,0,0,.17,.12)],wine)
loft("Body",[(.89,0,0,.235,.151),(.925,0,0,.233,.154)],gold)
loft("Body",[(1.39,0,0,.18,.14),(1.52,0,-.015,.225,.16)],shade)
loft("Body",[(1.51,0,-.015,.224,.16),(1.526,0,-.015,.227,.162)],gold)
panel("Body",[(-.095,.148,1.41),(.095,.148,1.41),(0,.17,1.08)],ivory)
for s in [-1,1]:
    panel("Body",[(s*.075,.15,1.42),(s*.235,.105,1.39),(s*.18,.153,1.30),(s*.208,.148,1.27),(s*.025,.175,1.09)],gold)
    panel("Body",[(s*.085,.166,1.405),(s*.216,.127,1.38),(s*.157,.164,1.30),(s*.18,.16,1.27),(s*.043,.184,1.14)],red)
oval("Body",(0,.176,1.33),(.039,.022,.062),gold)
for z in [1.04,1.12,1.20]:
    oval("Body",(.034,.166,z),(.019,.019,.019),gold,n=8,rows=3)
# Engraved museum accession badge
panel("Body",[(-.237,.143,1.26),(-.115,.171,1.26),(-.115,.171,1.195),(-.237,.143,1.195)],gold)
for z in [1.214,1.236]:
    panel("Body",[(-.222,.151,z),(-.129,.176,z),(-.129,.176,z+.006),(-.222,.151,z+.006)],dark)
loft("Head",[(1.45,0,.005,.078,.07),(1.52,0,.012,.13,.10),(1.66,0,.005,.16,.13),(1.75,0,-.005,.145,.12)],skin)
oval("Head",(0,.126,1.626),(.043,.067,.047),blush)
for s in [-1,1]:
    oval("Head",(s*.157,0,1.626),(.035,.036,.059),skin)
    oval("Head",(s*.079,.116,1.668),(.052,.025,.031),ivory)
    oval("Head",(s*.075,.139,1.669),(.018,.013,.024),dark,n=8,rows=4)
    oval("Head",(s*.077,.151,1.678),(.006,.006,.007),hi,n=6,rows=3)
    oval("Head",(s*.08,.13,1.713),(.077,.026,.024),hair,rot=(0,s*15,0))
    oval("Head",(s*.065,.15,1.587),(.067,.03,.027),hair,rot=(0,s*-20,0))
    oval("Head",(s*.119,.145,1.605),(.043,.024,.022),hi,rot=(0,s*-32,0),n=8,rows=4)
ringfront("Head",.077,.16,1.669,.055,.008,gold)
# Swept, layered coiffure
oval("Head",(0,-.018,1.752),(.172,.146,.107),hair,n=12)
for i in range(5):
    x=(i-2)*.057
    oval("Head",(x-.018,-.025,1.773+.021*cos(i*.7)),(.057,.142,.093),hi if i%2==0 else hair,
         rot=(26,-24,12),n=9,rows=4)
oval("Head",(-.077,.037,1.79),(.099,.112,.09),hi,rot=(20,-30,0),n=10,rows=4)
for s in [-1,1]:
    oval("Head",(s*.142,-.03,1.698),(.035,.09,.067),hair,rot=(20,0,0),n=8,rows=4)
# Normalize the sculpt to 1.9 m.
height=max(p[2] for v,f,c in geo.values() for p in v)
base=min(p[2] for v,f,c in geo.values() for p in v)
scale=1.9/(height-base)
def grounded(point):
    return (Vector(point)-Vector((0,0,base)))*scale
rig=b.data.objects.new("The Collector",b.data.armatures.new("Mint rig"))
scene.collection.objects.link(rig)
b.context.view_layer.objects.active=rig
b.ops.object.select_all(action="DESELECT"); rig.select_set(True)
b.ops.object.mode_set(mode="EDIT")
for name,head in boneheads.items():
    bone=rig.data.edit_bones.new(name)
    bone.head=grounded(head)
    bone.tail=bone.head+Vector((0,0,.13))
    if name!="Body": bone.parent=rig.data.edit_bones["Body"]
b.ops.object.mode_set(mode="OBJECT")
mat=b.data.materials.new("Painted enamel")
mat.use_nodes=True
nodes=mat.node_tree.nodes
vc=nodes.new("ShaderNodeVertexColor"); vc.layer_name="Paint"
bs=nodes.get("Principled BSDF")
mat.node_tree.links.new(vc.outputs["Color"],bs.inputs["Base Color"])
bs.inputs["Roughness"].default_value=.52
for name,(verts,faces,colors) in geo.items():
    data=b.data.meshes.new(name)
    data.from_pydata([tuple(grounded(v)) for v in verts],[],faces)
    data.update()
    attr=data.color_attributes.new(name="Paint",type="FLOAT_COLOR",domain="POINT")
    for i,col in enumerate(colors): attr.data[i].color=col
    data.materials.append(mat)
    obj=b.data.objects.new(name+" sculpt",data); scene.collection.objects.link(obj)
    obj.parent=rig
    group=obj.vertex_groups.new(name=name); group.add(list(range(len(verts))),1,"REPLACE")
    obj.modifiers.new("Skin","ARMATURE").object=rig
rig.animation_data_create()
for clip,length in [("idle",60),("walk",30),("gloat",48),("panic",36),("defeated",45)]:
    action=b.data.actions.new(clip)
    rig.animation_data.action=action
    for k,swing in enumerate([0,1,0,-1,0]):
        frame=1+round(k*length/4)
        for p in rig.pose.bones:
            name=p.name; side=1 if name.endswith("L") else -1
            p.rotation_mode="XYZ"; p.rotation_euler=(0,0,0); p.location=(0,0,0)
            if clip=="idle":
                if name=="Head": p.rotation_euler.z=radians(8*swing)
                if name=="Body": p.rotation_euler.y=radians(2*swing)
            if clip=="walk":
                if name.startswith("Leg"): p.rotation_euler.x=radians(26*side*swing)
                if name.startswith("Arm"): p.rotation_euler.x=radians(-22*side*swing)
            if clip=="gloat":
                f=sin(pi*k/4)
                if name.startswith("Arm"): p.rotation_euler.x=radians(64*f)
                if name=="Head": p.rotation_euler.x=radians(-18*f)
            if clip=="panic":
                if name.startswith("Arm"): p.rotation_euler.x=radians(100+20*swing)*sin(pi*k/4)
                if name=="Head": p.rotation_euler.z=radians(25*swing)
            if clip=="defeated":
                f=k/4
                if name=="Body": p.rotation_euler.x=radians(75*f)
                if name=="Head": p.rotation_euler.x=radians(-20*f)
                if name.startswith("Arm"): p.rotation_euler.x=radians(20*f)
            p.keyframe_insert("rotation_euler",frame=frame)
            p.keyframe_insert("location",frame=frame)
    track=rig.animation_data.nla_tracks.new(); track.name=clip
    track.strips.new(clip,1,action)
    rig.animation_data.action=None
scene.frame_set(1)
b.ops.export_scene.gltf(filepath=str(out/"collector.glb"),export_animation_mode="NLA_TRACKS",export_yup=True)
scene.world=b.data.worlds.new("Studio"); scene.world.color=(.055,.065,.095)
def aim(obj):
    obj.rotation_euler=(Vector((0,0,.96))-obj.location).to_track_quat("-Z","Y").to_euler()
for pos,power,color,size in [((2.6,4,4.3),420,(1,.83,.67),3),((-3,2,2.7),230,(.55,.74,1),2.5),((1,-3,3.8),570,(1,.57,.30),2.4)]:
    b.ops.object.light_add(type="AREA",location=pos)
    light=b.context.object; light.data.energy=power; light.data.color=color; light.data.size=size; aim(light)
b.ops.object.camera_add(location=(2.1,5.6,2.15))
scene.camera=b.context.object; aim(scene.camera)
scene.camera.data.type="ORTHO"; scene.camera.data.ortho_scale=2.23
scene.render.engine="CYCLES"; scene.cycles.samples=12
scene.render.resolution_x=scene.render.resolution_y=1024
scene.render.resolution_percentage=100
scene.render.dither_intensity=0
scene.render.image_settings.color_mode="RGB"
scene.render.image_settings.compression=95
scene.render.filepath=str(out/"preview.png")
b.ops.render.render(write_still=True)

