"""Blender 4.5 background build. Local +Y exports to glTF -Z."""
import bpy as b
from pathlib import Path
from math import radians as rad
from mathutils import Vector

out = Path(__file__).resolve().parents[2] / "game/assets/models/big_guy"
out.mkdir(parents=True, exist_ok=True)
b.ops.wm.read_factory_settings(use_empty=True)
scene = b.context.scene
scene.render.fps = 24

def material(name, color, metal=0):
    m = b.data.materials.new(name)
    m.diffuse_color = (*color, 1)
    m.metallic, m.roughness = metal, .38
    return m

blue = material("Night watch", (.035,.072,.19))
ink = material("Patent leather", (.009,.014,.038), .15)
gold = material("Brass", (.98,.51,.047), .52)
red = material("Crimson", (.68,.025,.054))
trim = material("Seam", (.13,.24,.45))
white = material("Ivory", (1,.83,.51))
parts = {}
def piece(name, pos, size, mat, bone="Coat", tilt=0, cone=None):
    if cone is None:
        b.ops.mesh.primitive_cube_add(size=1)
    else:
        b.ops.mesh.primitive_cone_add(vertices=12, radius1=.5, radius2=cone*.5, depth=1)
    o = b.context.object
    o.name, o.location, o.dimensions = name, pos, size
    b.ops.object.transform_apply(location=False, rotation=False, scale=True)
    o.rotation_euler.y = rad(tilt)
    o.data.materials.append(mat)
    if min(size) > .035:
        mod = o.modifiers.new("Soft edge", "BEVEL")
        mod.width = min(size)*.14
        mod.segments = 1
        b.ops.object.modifier_apply(modifier=mod.name)
    parts.setdefault(bone, []).append(o)
    return o

joints = {"Coat":(0,0,.88), "Mask":(0,0,1.7), "Hat":(0,0,2.04)}
for side, tag in [(-1,"R"), (1,"L")]:
    leg, arm = "Boot"+tag, "Sleeve"+tag
    x = side*.215
    joints[leg], joints[arm] = (x,0,.84), (.515*side,0,1.56)
    piece("Trousers",(x,0,.56),(.36,.41,.68),blue,leg,-side*4)
    piece("Boot",(x,.065,.15),(.39,.57,.26),ink,leg)
    piece("Sole",(x,.065,.04),(.397,.58,.08),trim,leg)
    piece("Spat",(x,0,.31),(.382,.43,.11),red,leg)
    piece("Buckle",(x,.22,.31),(.13,.035,.07),gold,leg)
    x = side*.64
    piece("Sleeve",(x,0,1.315),(.335,.43,.69),blue,arm,-side*12)
    piece("Shoulder",(side*.59,0,1.605),(.385,.49,.18),red,arm,side*10)
    piece("Epaulet",(side*.59,0,1.696),(.37,.465,.048),gold,arm,side*10)
    piece("Cuff",(side*.705,0,1.02),(.36,.45,.16),ink,arm,-side*12)
    piece("Braid",(side*.698,0,1.09),(.37,.46,.042),gold,arm,-side*12)
    piece("Mitten",(side*.735,.04,.844),(.31,.385,.292),ink,arm)
    piece("Thumb",(side*.607,.16,.87),(.115,.17,.18),trim,arm)
    for i in range(3):
        piece("Rank",(x,.224,1.39-i*.062),(.164,.022,.027),gold,arm,side*18)

piece("Tailcoat",(0,0,1.21),(1.12,.66,1.01),blue,cone=.79)
piece("Belt",(0,0,.89),(1.125,.697,.15),ink,cone=.98)
piece("Clasp",(0,.352,.89),(.238,.052,.144),gold)
piece("Key",(0,.382,.89),(.09,.018,.09),ink,tilt=45)
piece("Collar",(0,0,1.687),(.84,.57,.17),red,cone=1)
for side in [-1,1]:
    piece("Lapel",(side*.158,.299,1.524),(.143,.078,.4),trim,tilt=side*38)
    piece("Pocket",(side*.29,.274,1.132),(.235,.07,.175),ink,tilt=side*6)
    piece("Flap",(side*.29,.313,1.20),(.25,.044,.06),trim,tilt=side*6)
    piece("Pin",(side*.29,.34,1.186),(.036,.018,.036),gold,tilt=45)
for i in range(14):
    piece("Zip",(.037+(-1)**i*.014,.348-i*.003,1+i*.035),(.052,.03,.021),gold)
piece("Pull",(.05,.356,1.406),(.067,.034,.112),gold,tilt=-15)
piece("Badge",(-.279,.342,1.46),(.174,.034,.174),gold,tilt=45)
piece("Vault",(-.279,.364,1.46),(.095,.022,.095),red,tilt=45)
piece("Balaclava",(0,0,1.89),(.565,.478,.448),ink,"Mask")
piece("Wrong eyehole",(.089,.243,1.93),(.348,.046,.127),trim,"Mask",-9)
piece("Slit",(.089,.27,1.93),(.307,.022,.088),ink,"Mask",-9)
for x in [-.012,.16]:
    piece("Eye",(x,.286,1.93+x*.17),(.065,.021,.063),white,"Mask")
    piece("Pupil",(x+.014,.301,1.937+x*.17),(.025,.012,.038),ink,"Mask")
for i in range(6):
    piece("Stitch",(-.155+i*.049,.245,1.793),(.013,.018,.044),white,"Mask",-18)
piece("Visor",(0,.093,2.09),(.704,.672,.075),ink,"Hat",7)
piece("Shako",(.03,0,2.306),(.719,.576,.478),blue,"Hat",7,.74)
piece("Hatband",(.012,0,2.171),(.727,.581,.094),red,"Hat",7,.93)
piece("Crown",(.058,0,2.536),(.57,.452,.06),gold,"Hat",7,.98)
piece("Seal",(.034,.286,2.34),(.163,.038,.163),gold,"Hat",52)
piece("Seal inset",(.034,.31,2.34),(.09,.022,.09),ink,"Hat",52)
# Normalize the rest silhouette to exactly 2.6 metres before rigging.
b.context.view_layer.update()
height = max((o.matrix_world @ v.co).z for items in parts.values() for o in items for v in o.data.vertices)
scale = 2.6/height
rig = b.data.objects.new("BigGuy", b.data.armatures.new("Disguise"))
scene.collection.objects.link(rig)
b.context.view_layer.objects.active = rig
b.ops.object.mode_set(mode="EDIT")
for name, point in joints.items():
    bone = rig.data.edit_bones.new(name)
    bone.head = Vector(point)*scale
    bone.tail = bone.head + Vector((0,0,.16))
    if name != "Coat":
        bone.parent = rig.data.edit_bones["Mask" if name=="Hat" else "Coat"]
b.ops.object.mode_set(mode="OBJECT")
for name, items in parts.items():
    b.ops.object.select_all(action="DESELECT")
    for o in items:
        o.select_set(True)
    b.context.view_layer.objects.active = items[0]
    b.ops.object.join()
    o = b.context.object
    o.name = name+"Panel"
    o.location *= scale
    o.scale *= scale
    b.ops.object.transform_apply(location=True,rotation=True,scale=True)
    o.parent = rig
    group = o.vertex_groups.new(name=name)
    group.add(list(range(len(o.data.vertices))),1,"REPLACE")
    o.modifiers.new("Rig","ARMATURE").object = rig
for role, name, point in [("legs","Coat",(0,.35,.83)),("arms","SleeveR",(-.73,.23,.86)),("head","Mask",(.09,.29,1.93)),("hat","Hat",(.06,.22,2.51))]:
    obj = b.data.objects.new("socket_"+role,None)
    scene.collection.objects.link(obj)
    obj.parent, obj.parent_type, obj.parent_bone = rig,"BONE",name
    obj.location = rig.data.bones[name].matrix_local.inverted() @ (Vector(point)*scale) - Vector((0,.16,0))

rig.animation_data_create()
for clip, length in [("idle",48),("walk",24),("wobble",32),("fall_apart",30),("handshake",36)]:
    action = b.data.actions.new(clip)
    rig.animation_data.action = action
    for k, swing in enumerate([0,1,0,-1,0]):
        frame = 1+round(k*length/4)
        for p in rig.pose.bones:
            name = p.name
            p.rotation_mode = "XYZ"
            p.rotation_euler = (0,0,0)
            p.location = (0,0,0)
            side = 1 if name.endswith("L") else -1
            if clip=="idle" and name in ("Mask","Hat"):
                p.rotation_euler.x = rad(4*swing)
            if clip=="walk":
                if name.startswith(("Boot","Sleeve")):
                    p.rotation_euler.x = rad((23 if name.startswith("Boot") else -19)*swing*side)
                if name=="Coat":
                    p.location.y = .048*abs(swing)
            if clip=="wobble":
                if name in ("Coat","Hat","Mask"):
                    p.rotation_euler.z = rad((15 if name=="Coat" else -11)*swing)
                if name.startswith("Sleeve"):
                    p.rotation_euler.z = rad(-side*(49+32*swing))
            if clip=="handshake" and name=="SleeveR":
                p.rotation_euler.x = rad((77+14*swing) if k in (1,2,3) else 0)
            if clip=="fall_apart":
                f = k/4
                x = joints[name][0]
                p.location = (x*2*f, (1.3*f*(1-f) if name!="Coat" else -.61*f*f), f*x)
                if name in ("Hat","Mask"):
                    p.location.y += f*(1.6-f)
                    p.location.x += (.75 if name=="Hat" else -.48)*f
                p.rotation_euler.x = rad((125 if name=="Hat" else x*108)*f)
            for prop in ("location","rotation_euler"):
                p.keyframe_insert(prop,frame=frame)
    track = rig.animation_data.nla_tracks.new()
    track.name = clip
    track.strips.new(clip,1,action)
    rig.animation_data.action = None
scene.frame_set(1)
b.ops.export_scene.gltf(filepath=str(out/"big_guy.glb"),export_animation_mode="NLA_TRACKS",export_yup=True)
scene.world = b.data.worlds.new("Studio")
scene.world.color = (.044,.063,.125)
def aim(obj):
    obj.rotation_euler = (Vector((0,0,1.3))-obj.location).to_track_quat("-Z","Y").to_euler()
for point, watts, tint in [((3,4,5),460,(1,.85,.67)),((-3,2,3),260,(.52,.72,1)),((1,-3,4),660,(.6,.83,1))]:
    b.ops.object.light_add(type="AREA",location=point)
    light = b.context.object
    light.data.energy, light.data.size, light.data.color = watts,3,tint
    aim(light)
b.ops.object.camera_add(location=(2.25,7,2.48))
scene.camera = b.context.object
aim(scene.camera)
scene.camera.data.type = "ORTHO"
scene.camera.data.ortho_scale = 3.04
scene.render.engine = "CYCLES"
scene.cycles.samples = 8
scene.render.resolution_x = scene.render.resolution_y = 720
scene.render.filepath = str(out/"preview.png")
b.ops.render.render(write_still=True)
