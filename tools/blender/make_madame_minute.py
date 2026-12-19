"""Madame Minute, aristocratic keeper of the clock manor. Front +Y."""
import bpy as b
from math import sin, cos, pi, radians
from mathutils import Vector, Euler
from pathlib import Path
out=Path(__file__).resolve().parents[2]/"game/assets/models/villains/madame_minute"
out.mkdir(parents=True,exist_ok=True)
b.ops.wm.read_factory_settings(use_empty=True)
scene=b.context.scene
scene.render.fps=30
teal=(.012,.23,.23); light=(.025,.40,.37); deep=(.009,.064,.082)
gold=(.91,.49,.075); pale=(1,.78,.34); ivory=(.92,.84,.66)
skin=(.62,.29,.19); blush=(.79,.38,.27); hair=(.065,.025,.068)
shine=(.18,.065,.15); ink=(.023,.018,.039); lip=(.42,.025,.085)
geo={}
boneheads={"Body":(0,0,.86),"Head":(0,0,1.44)}
for s,t in [(1,"L"),(-1,"R")]:
    boneheads.update({"Upper"+t:(s*.255,0,1.37),"Fore"+t:(s*.34,0,1.12),
                      "Leg"+t:(s*.13,0,.85),"Tail"+t:(s*.13,-.10,.92)})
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

for s,t in [(1,"L"),(-1,"R")]:
    leg="Leg"+t; upper="Upper"+t; fore="Fore"+t; tail="Tail"+t; x=s*.13
    loft(leg,[(.16,x,0,.072,.075),(.43,x,0,.085,.09),(.69,x,0,.10,.11),(.87,x,0,.105,.11)],deep,10)
    loft(leg,[(.025,x,.052,.078,.165),(.065,x,.052,.082,.17),(.12,x,.035,.079,.14),(.22,x,0,.071,.075)],ink,10)
    loft(leg,[(.025,x,.052,.081,.167),(.045,x,.052,.083,.171)],gold,10)
    loft(leg,[(.16,x,0,.077,.08),(.40,x,0,.088,.092),(.48,x,0,.094,.10)],teal,10)
    loft(leg,[(.455,x,0,.094,.10),(.485,x,0,.096,.102)],gold,10)
    oval(leg,(x,.16,.105),(.046,.018,.022),gold,n=8,rows=3)
    loft(upper,[(1.11,s*.34,0,.075,.078),(1.27,s*.30,0,.093,.098),(1.39,s*.255,0,.099,.105)],teal,10)
    oval(upper,(s*.265,0,1.375),(.105,.113,.077),light,n=10,rows=4)
    loft(fore,[(.89,s*.38,.01,.064,.066),(1.00,s*.365,0,.077,.078),(1.13,s*.34,0,.075,.078)],deep,10)
    loft(fore,[(.93,s*.374,0,.071,.072),(.98,s*.368,0,.078,.08)],gold,10)
    oval(fore,(s*.382,.017,.857),(.064,.068,.088),ivory,n=10,rows=4)
    oval(fore,(s*.338,.053,.866),(.031,.038,.052),ivory,n=8,rows=3)
    pts=[(s*.018,-.12,.96),(s*.22,-.08,.94),(s*.37,-.18,.57),(s*.33,-.24,.48),(s*.09,-.25,.61)]
    panel(tail,pts,gold,.018)
    panel(tail,[(x,y-.021,z+.018) for x,y,z in pts],teal,.008)
    panel(tail,[(s*.12,-.254,.83),(s*.27,-.22,.65),(s*.18,-.26,.70)],light,.006)
loft("Body",[(.80,0,0,.205,.125),(.96,0,0,.17,.123),(1.20,0,0,.22,.14),(1.36,0,0,.265,.135),(1.43,0,0,.135,.105)],teal,12)
loft("Body",[(.91,0,0,.182,.129),(.95,0,0,.174,.13)],gold,12)
loft("Body",[(1.38,0,0,.16,.12),(1.51,0,-.025,.205,.14)],deep,12)
loft("Body",[(1.50,0,-.025,.205,.14),(1.516,0,-.025,.208,.143)],gold,12)
panel("Body",[(-.09,.135,1.41),(.09,.135,1.41),(0,.152,1.07)],ivory)
for s in [-1,1]:
    panel("Body",[(s*.07,.14,1.42),(s*.21,.10,1.38),(s*.15,.14,1.27),(s*.18,.14,1.24),(s*.02,.16,1.06)],gold)
    panel("Body",[(s*.08,.152,1.402),(s*.194,.113,1.37),(s*.13,.151,1.27),(s*.157,.15,1.24),(s*.037,.17,1.11)],light)
oval("Body",(0,.16,1.33),(.033,.024,.052),gold,n=8,rows=4)
for z in [1.01,1.08,1.15]:
    oval("Body",(.035,.148,z),(.015,.015,.015),pale,n=6,rows=3)
# Split, flared coat skirts with inset piping and embroidered hems.
for s in [-1,1]:
    panel("Body",[(s*.14,.103,.96),(s*.205,.035,.94),(s*.36,.018,.64),(s*.32,.083,.57),(s*.19,.13,.72)],gold,.018)
    panel("Body",[(s*.15,.113,.935),(s*.199,.054,.917),(s*.336,.041,.65),(s*.315,.096,.606),(s*.199,.143,.74)],teal,.009)
    panel("Body",[(s*.216,.119,.79),(s*.293,.086,.67),(s*.235,.124,.733)],light,.005)
# Gold watch and engraved dial on left cuff, facing outward toward viewer.
oval("ForeL",(.369,.083,.976),(.078,.022,.075),gold,n=12,rows=4)
oval("ForeL",(.369,.103,.976),(.060,.012,.058),ivory,n=12,rows=4)
ringfront("ForeL",.369,.11,.976,.061,.007,gold)
for i in range(12):
    a=2*pi*i/12
    oval("ForeL",(.369+.046*sin(a),.118,.976+.046*cos(a)),(.005,.004,.006),ink,n=5,rows=2)
panel("ForeL",[(.365,.122,.974),(.370,.122,1.015),(.374,.122,.974)],ink,.003)
panel("ForeL",[(.367,.123,.974),(.393,.123,.985),(.372,.123,.969)],ink,.003)
loft("Head",[(1.43,0,0,.064,.066),(1.50,0,.005,.105,.095),(1.63,0,0,.139,.118),(1.71,0,-.005,.126,.113)],skin,12)
oval("Head",(0,.116,1.593),(.033,.057,.038),blush,n=8,rows=4)
for s in [-1,1]:
    oval("Head",(s*.136,0,1.585),(.028,.032,.049),skin,n=8,rows=3)
    oval("Head",(s*.143,.012,1.542),(.022,.023,.028),gold,n=8,rows=3)
    oval("Head",(s*.066,.107,1.632),(.047,.021,.025),ivory,rot=(0,s*10,0),n=10,rows=4)
    oval("Head",(s*.06,.126,1.631),(.016,.012,.020),ink,n=8,rows=3)
    oval("Head",(s*.061,.136,1.637),(.005,.005,.005),pale,n=5,rows=2)
    oval("Head",(s*.068,.115,1.667),(.065,.019,.015),hair,rot=(0,s*-18,0),n=8,rows=3)
    oval("Head",(s*.098,.105,1.582),(.035,.018,.018),blush,n=8,rows=3)
oval("Head",(0,.106,1.543),(.045,.016,.012),lip,rot=(0,-8,0),n=8,rows=3)
oval("Head",(0,-.022,1.714),(.15,.135,.092),hair,n=12,rows=4)
oval("Head",(-.035,-.115,1.73),(.113,.105,.103),shine,n=10,rows=4)
for i in range(4):
    oval("Head",((i-1.5)*.058-.018,-.012,1.737+.015*cos(i)),(.048,.128,.069),shine if i%2 else hair,rot=(22,-30,12),n=8,rows=4)
# Clock brooch
oval("Body",(0,.176,1.34),(.037,.013,.037),gold,n=10,rows=3)
oval("Body",(0,.188,1.34),(.027,.009,.027),ivory,n=10,rows=3)
panel("Body",[(-.003,.198,1.34),(.001,.198,1.36),(.005,.198,1.338),(.018,.198,1.344),(.003,.198,1.334)],ink,.003)
height=max(p[2] for v,f,c in geo.values() for p in v)
base=min(p[2] for v,f,c in geo.values() for p in v)
scale=1.8/(height-base)
def grounded(p): return (Vector(p)-Vector((0,0,base)))*scale
rig=b.data.objects.new("Madame Minute",b.data.armatures.new("Minute rig"))
scene.collection.objects.link(rig)
b.context.view_layer.objects.active=rig
b.ops.object.select_all(action="DESELECT"); rig.select_set(True)
b.ops.object.mode_set(mode="EDIT")
for name,head in boneheads.items():
    bone=rig.data.edit_bones.new(name)
    bone.head=grounded(head); bone.tail=bone.head+Vector((0,0,.12))
    if name!="Body":
        parent="Upper"+name[-1] if name.startswith("Fore") else "Body"
        bone.parent=rig.data.edit_bones[parent]
b.ops.object.mode_set(mode="OBJECT")
mat=b.data.materials.new("Minute painted enamel")
mat.use_nodes=True
nodes=mat.node_tree.nodes
vc=nodes.new("ShaderNodeVertexColor"); vc.layer_name="Paint"
bs=nodes.get("Principled BSDF")
mat.node_tree.links.new(vc.outputs["Color"],bs.inputs["Base Color"])
bs.inputs["Roughness"].default_value=.48
for name,(verts,faces,colors) in geo.items():
    data=b.data.meshes.new(name)
    data.from_pydata([tuple(grounded(v)) for v in verts],[],faces); data.update()
    attr=data.color_attributes.new(name="Paint",type="FLOAT_COLOR",domain="POINT")
    for i,col in enumerate(colors): attr.data[i].color=col
    data.materials.append(mat)
    obj=b.data.objects.new(name+" sculpt",data); scene.collection.objects.link(obj)
    obj.parent=rig
    group=obj.vertex_groups.new(name=name); group.add(list(range(len(verts))),1,"REPLACE")
    obj.modifiers.new("Skin","ARMATURE").object=rig
print("TRIANGLES",sum(len(face)-2 for v,f,c in geo.values() for face in f))
rig.animation_data_create()
for clip,length in [("idle",60),("walk",30),("gloat",48),("check_watch",60),("defeated",45)]:
    action=b.data.actions.new(clip)
    rig.animation_data.action=action
    for k in range(5):
        wave=sin(2*pi*k/4); rise=sin(pi*k/4)
        frame=1+round(k*length/4)
        for p in rig.pose.bones:
            name=p.name; side=1 if name.endswith("L") else -1
            p.rotation_mode="XYZ"; p.rotation_euler=(0,0,0)
            if clip=="idle":
                if name=="Head": p.rotation_euler.z=radians(7*wave)
            elif clip=="walk":
                if name.startswith("Leg"): p.rotation_euler.x=radians(25*side*wave)
                if name.startswith("Upper"): p.rotation_euler.x=radians(-18*side*wave)
                if name.startswith("Fore"): p.rotation_euler.x=radians(10)
            elif clip=="gloat":
                if name.startswith("Upper"): p.rotation_euler.x=radians(40*rise)
                if name.startswith("Fore"): p.rotation_euler.x=radians(65*rise)
                if name=="Head": p.rotation_euler.x=radians(-15*rise)
            elif clip=="check_watch":
                if name=="UpperL": p.rotation_euler.x=radians(40*rise)
                if name=="ForeL":
                    p.rotation_euler.x=radians(82*rise)
                    p.rotation_euler.z=radians(18*rise)
                if name=="Head":
                    p.rotation_euler.x=radians(-23*rise)
                    p.rotation_euler.z=radians(-18*rise)
            elif clip=="defeated":
                f=k/4
                if name=="Body": p.rotation_euler.x=radians(65*f)
                if name=="Head": p.rotation_euler.x=radians(-15*f)
                if name.startswith("Upper"): p.rotation_euler.x=radians(20*f)
            p.keyframe_insert("rotation_euler",frame=frame)
    track=rig.animation_data.nla_tracks.new(); track.name=clip
    track.strips.new(clip,1,action)
    rig.animation_data.action=None
scene.frame_set(1)
b.ops.export_scene.gltf(filepath=str(out/"madame_minute.glb"),export_animation_mode="NLA_TRACKS",export_yup=True)
scene.world=b.data.worlds.new("Studio"); scene.world.color=(.055,.065,.095)
def aim(obj):
    obj.rotation_euler=(Vector((0,0,.91))-obj.location).to_track_quat("-Z","Y").to_euler()
for pos,power,color,size in [((2.6,4,4.3),420,(1,.83,.67),3),((-3,2,2.7),230,(.55,.74,1),2.5),((1,-3,3.8),570,(1,.57,.30),2.4)]:
    b.ops.object.light_add(type="AREA",location=pos)
    obj=b.context.object; obj.data.energy=power; obj.data.color=color; obj.data.size=size; aim(obj)
b.ops.object.camera_add(location=(2.0,5.6,2.15))
scene.camera=b.context.object; aim(scene.camera)
scene.camera.data.type="ORTHO"; scene.camera.data.ortho_scale=2.13
scene.render.engine="CYCLES"; scene.cycles.samples=12
scene.render.resolution_x=scene.render.resolution_y=1024
scene.render.resolution_percentage=100; scene.render.dither_intensity=0
scene.render.image_settings.color_mode="RGB"
scene.render.filepath=str(out/"preview.png")
b.ops.render.render(write_still=True)

