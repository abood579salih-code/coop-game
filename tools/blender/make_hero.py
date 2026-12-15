"""Blender 4.5 LTS: blender -b -P tools/blender/make_hero.py
Godot: set uv1_offset.y to player_index / 4 on a per-player material
override shared by Hero and Cape. Player indices are zero based.
"""
from math import cos, sin, pi, radians
from pathlib import Path
import bpy
from mathutils import Vector, Euler

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
out = Path(__file__).resolve().parents[2] / "game/assets/models/hero"
out.mkdir(parents=True, exist_ok=True)
scene.render.fps = 24

# Top row first. The two team swatches give folds a darker lining.
teams = [('e63946','a01736'), ('18c7bc','057681'),
         ('f5b800','db640e'), ('a884ff','653dde')]
ink, denim, ivory, gold, skin, cheek, hair, team, shade = range(9)
base = ['0f1a3a','304274','fff6dc','f5b800','c98256','8a462f','271c32']
atlas = bpy.data.images.new("Crew.png", 256, 256, alpha=False)
pixels = []
for pair in reversed(teams):
    row = []
    for code in base + list(pair) + [base[0]] * 7:
        row.extend([*([v/255 for v in bytes.fromhex(code)]), 1.] * 16)
    pixels.extend(row * 64)
atlas.pixels[:] = pixels
atlas.pack()
mat = bpy.data.materials.new("Crew")
mat.use_nodes = True
tree = mat.node_tree
tex = tree.nodes.new('ShaderNodeTexImage')
tex.image = atlas
tex.interpolation = 'Closest'
shader = tree.nodes.get("Principled BSDF")
tree.links.new(tex.outputs[0], shader.inputs['Base Color'])
shader.inputs['Roughness'].default_value = .86

bpy.ops.object.armature_add(enter_editmode=True)
rig = bpy.context.object
rig.name = 'CrewRig'
bones = rig.data.edit_bones
bones.remove(bones[0])


def bone(name, start, end, parent=None):
    b = bones.new(name)
    b.head, b.tail = start, end
    if parent:
        b.parent = bones[parent]


bone('Hips', (0,0,.57), (0,0,.72))
bone('Spine', (0,0,.72), (0,0,.97), 'Hips')
bone('Chest', (0,0,.97), (0,0,1.16), 'Spine')
bone('Neck', (0,0,1.16), (0,0,1.26), 'Chest')
bone('Head', (0,0,1.26), (0,0,1.76), 'Neck')
bone('Mantle', (0,-.17,1.13), (0,-.42,.49), 'Chest')
sides = [('Left',1), ('Right',-1)]
for side, s in sides:
    last = 'Chest'
    for part, a, b in [('Shoulder',(.08,1.1),(.31,1.1)),
                       ('UpperArm',(.31,1.1),(.42,.85)),
                       ('LowerArm',(.42,.85),(.47,.66)),
                       ('Hand',(.47,.66),(.48,.48))]:
        bone(side+part, (s*a[0],0,a[1]), (s*b[0],0,b[1]), last)
        last = side+part
    x = s*.155
    bone(side+'UpperLeg',(x,0,.62),(x,0,.36),'Hips')
    bone(side+'LowerLeg',(x,0,.36),(x,0,.13),side+'UpperLeg')
    bone(side+'Foot',(x,0,.13),(x,.19,.08),side+'LowerLeg')
bpy.ops.object.mode_set(mode='OBJECT')


class Parts:
    def __init__(self):
        self.vertices, self.faces, self.colors, self.groups = [], [], [], {}

    def loft(self, joint, color, rings, n=8):
        # Rings are z, x radius, depth radius, center x, center y.
        start = len(self.vertices)
        for z, w, d, x, y in rings:
            for i in range(n):
                a = (i+.5)*2*pi/n
                self.vertices.append((x+w*cos(a), y+d*sin(a), z))
        end = len(self.vertices)
        self.groups.setdefault(joint, []).extend(range(start,end))
        self.faces.append(tuple(reversed(range(start,start+n))))
        self.colors.append(color)
        for k in range(start,end-n,n):
            for i in range(n):
                j = (i+1)%n
                self.faces.append((k+i,k+j,k+j+n,k+i+n))
                self.colors.append(color)
        self.faces.append(tuple(range(end-n,end)))
        self.colors.append(color)

    def shape(self, joint, color, x,y,z,w,d,h,n=8,tilt=0):
        start = len(self.vertices)
        self.loft(joint,color,[(z+h*t,w*r,d*r,x,y) for t,r in
                               [(-1,.57),(-.53,1),(.51,1),(1,.63)]],n)
        if tilt:
            for i in range(start,len(self.vertices)):
                u,v,a = self.vertices[i]
                self.vertices[i] = (u,v,a+(u-x)*tilt)

    def build(self, name):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.vertices,[],self.faces)
        mesh.update()
        uv = mesh.uv_layers.new()
        for p,c in zip(mesh.polygons,self.colors):
            for i in p.loop_indices:
                uv.data[i].uv = ((c+.5)/16,.875)
        obj = bpy.data.objects.new(name,mesh)
        scene.collection.objects.link(obj)
        mesh.materials.append(mat)
        obj.parent = rig
        for key, indices in self.groups.items():
            obj.vertex_groups.new(name=key).add(indices,1,'REPLACE')
        obj.modifiers.new('Skin','ARMATURE').object = rig
        return obj


body = Parts()
shape, loft = body.shape, body.loft
shape('Hips',ink,0,0,.596,.29,.19,.118)
loft('Spine',team,[(.59,.27,.20,0,0),(.69,.318,.23,0,0),
                   (.9,.283,.199,0,0),(1.09,.34,.20,0,0),(1.17,.2,.16,0,0)])
shape('Spine',shade,0,.199,.739,.193,.041,.086)
shape('Spine',ink,0,0,.61,.30,.214,.045)
shape('Chest',shade,0,-.07,1.156,.36,.29,.134,12)
shape('Chest',team,0,-.06,1.203,.355,.274,.086,12)
# Split diamond badge and drawstrings.
shape('Chest',ink,0,.194,.951,.103,.024,.103,4)
shape('Chest',gold,0,.218,.951,.059,.016,.067,4)
for side,s in sides:
    shape('Chest',ivory,.134*s,.188,1.048,.013,.016,.092,6)
    shape('Chest',ink,.134*s,.192,.967,.02,.02,.024,6)
    thigh, shin, shoe = [side+k for k in ('UpperLeg','LowerLeg','Foot')]
    x = .155*s
    shape(thigh,denim,x,0,.48,.149,.153,.185)
    shape(shin,ink,x,0,.266,.124,.123,.152)
    shape(shin,denim,x,0,.343,.14,.15,.069)
    loft(shoe,ivory,[(0,.15,.219,x,.051),(.062,.155,.227,x,.051)])
    loft(shoe,ink,[(.06,.155,.226,x,.05),(.138,.15,.217,x,.049),
                   (.195,.117,.132,x,-.016)])
    shape(shoe,team,x,.155,.151,.122,.065,.038)
    shape(shoe,gold,x,.252,.119,.082,.025,.014)
    arm, fore, hand = [side+k for k in ('UpperArm','LowerArm','Hand')]
    loft(arm,team,[(.796,.118,.124,.427*s,0),(.9,.142,.151,.4*s,0),
                   (1.09,.143,.163,.317*s,0),(1.163,.086,.11,.296*s,0)])
    shape(fore,shade,.445*s,0,.79,.135,.139,.141)
    shape(fore,ink,.466*s,0,.688,.127,.129,.062)
    shape(fore,gold,.47*s,0,.666,.129,.132,.022)
    shape(hand,ink,.482*s,.016,.557,.146,.155,.137)
    shape(hand,denim,.48*s,.055,.536,.147,.133,.089)
    shape(hand,ink,.407*s,.145,.591,.063,.079,.076,6)

head = 'Head'
loft(head,skin,[(1.223,.17,.172,0,.05),(1.295,.256,.24,0,.031),
                (1.475,.305,.264,0,.018),(1.65,.27,.233,0,0)],12)
shape(head,hair,0,-.039,1.577,.337,.304,.171,12)
shape(head,hair,-.087,.128,1.70183,.246,.17,.086,8,.085)
shape(head,hair,.146,.111,1.694,.145,.145,.082,8,-.16)
shape(head,team,0,.009,1.59,.337,.296,.061,12)
shape(head,ink,0,.029,1.461,.334,.294,.108,12)
for _,s in sides:
    shape(head,skin,s*.294,.02,1.387,.061,.059,.076)
    shape(head,ivory,s*.122,.299,1.46,.085,.029,.049,8,s*.24)
    shape(head,ink,s*.109,.326,1.453,.022,.014,.034,6)
    shape(head,cheek,s*.17,.25,1.36,.04,.012,.01,6,s*.15)
shape(head,skin,0,.291,1.379,.046,.043,.034,6)
shape(head,cheek,-.029,.277,1.319,.084,.015,.023,8,-.15)
shape(head,ivory,-.028,.289,1.324,.065,.009,.012,8,-.15)
hero = body.build('Hero')

cloth = Parts()
for low, high, color in [(.0,.075,shade),(.075,.12,gold),(.12,1,team)]:
    cloth.loft('Mantle',color,[(.405+.739*t,.676-.256*t,.049,0,-.488+.316*t)
                              for t in (low,high)],4)
# A broken diamond on the back reads from the chase camera.
for color, width, height, offset in [(ink,.242,.178,.044),(ivory,.176,.13,.053),
                                     (team,.086,.067,.062)]:
    cloth.loft('Mantle', color, [
        (z, w, .007, 0, -.488+.316*(z-.405)/.739-offset)
        for z,w in [(.79-height,.012),(.79,width),(.79+height,.012)]
    ],4)
cape = cloth.build('Cape')
assert abs(max(v.co.z for v in hero.data.vertices)-1.8) < .0001
triangles = sum(len(p.vertices)-2 for o in (hero,cape) for p in o.data.polygons)
print("Hero triangles:", triangles)
assert triangles < 4000

# Pose deltas use character-space axes (+Y forward before glTF conversion).
def pose(joint, frame, x=0, y=0, z=0):
    p = rig.pose.bones[joint]
    rest = p.bone.matrix_local.to_quaternion()
    rotation = Euler(tuple(map(radians,(x,y,z)))).to_quaternion()
    p.rotation_quaternion = rest.inverted() @ rotation @ rest
    p.keyframe_insert('rotation_quaternion',frame=frame)


rig.animation_data_create()
for clip, length in [('idle',48), ('run',16), ('jump',24), ('high_five',20)]:
    action = bpy.data.actions.new(clip)
    action.use_fake_user = True
    rig.animation_data.action = action
    for i in range(5):
        frame = 1 + i*length//4
        beat = [0,1,0,-1,0][i]
        lift = 0
        if clip == 'idle':
            pose('Chest',frame,2*beat)
            pose('Head',frame,-2*beat,0,4*beat)
            pose('Mantle',frame,-4+4*beat)
        if clip == 'run':
            lift = .047*abs(beat)
            pose('Spine',frame,-13,0,8*beat)
            pose('Mantle',frame,-38+6*beat)
        if clip == 'jump':
            lift = [0,-.07,.18,-.07,0][i]
            pose('Spine',frame,[0,-20,4,-20,0][i])
            pose('Mantle',frame,[0,-8,-45,-18,0][i])
        if clip == 'high_five':
            pose('Chest',frame,[0,9,-13,-5,0][i])
            pose('Head',frame,[0,-6,21,10,0][i])
        hips = rig.pose.bones['Hips']
        hips.location = (0,lift,0)
        hips.keyframe_insert('location',frame=frame)
        for side,s in sides:
            stride = beat*s
            if clip == 'run':
                pose(side+'UpperLeg',frame,47*stride+10)
                pose(side+'LowerLeg',frame,-15-42*max(0,-stride))
                pose(side+'UpperArm',frame,-48*stride-9)
                pose(side+'LowerArm',frame,55)
            elif clip == 'jump':
                pose(side+'UpperLeg',frame,[0,33,49+s*22,33,0][i])
                pose(side+'LowerLeg',frame,[0,-66,-76,-66,0][i])
                pose(side+'UpperArm',frame,[0,-35,36,-25,0][i],-s*[0,9,76,23,0][i])
            elif clip == 'high_five' and side == 'Right':
                pose(side+'UpperArm',frame,[0,-20,120,87,0][i], [0,20,0,8,0][i])
                pose(side+'LowerArm',frame,[0,70,9,36,0][i])
            else:
                pose(side+'UpperArm',frame,beat*4,-s*4)
    rig.animation_data.action = None
    for pb in rig.pose.bones:
        pb.matrix_basis.identity()

scene.frame_set(1)
bpy.ops.export_scene.gltf(filepath=str(out/'hero.glb'), export_format='GLB',
                          export_animation_mode='ACTIONS', export_yup=True,
                          export_rest_position_armature=True)

# Studio lineup. Only the two original skinned meshes go into the GLB.
for obj in (hero,cape):
    for index, angle in enumerate([18,-12,-155,-32]):
        copy = obj.copy()
        copy.data = obj.data.copy()
        copy.modifiers.clear()
        copy.parent = None
        scene.collection.objects.link(copy)
        for uv in copy.data.uv_layers.active.data:
            uv.uv.y -= index/4
        copy.location.x = (1.5-index)*1.41
        copy.rotation_euler.z = radians(angle)
    obj.hide_render = True
scene.world = bpy.data.worlds.new('Studio')
scene.world.color = (.52,.58,.78)
bpy.ops.mesh.primitive_plane_add(size=200)
floor = bpy.data.materials.new('Stage')
floor.diffuse_color = (.065,.091,.17,1)
bpy.context.object.data.materials.append(floor)
for pos, power, size in [((3,4,6),510,5),((-3,2,3),210,4),((0,-3,4),530,3)]:
    bpy.ops.object.light_add(type='AREA',location=pos)
    light = bpy.context.object
    light.rotation_euler = (-light.location).to_track_quat('-Z','Y').to_euler()
    light.data.energy, light.data.shape, light.data.size = power,'DISK',size
bpy.ops.object.camera_add(location=(0,9,2.55))
cam = scene.camera = bpy.context.object
cam.rotation_euler = (Vector((0,0,.88))-cam.location).to_track_quat('-Z','Y').to_euler()
cam.data.type, cam.data.ortho_scale = 'ORTHO',6.03
scene.render.engine = 'CYCLES'
scene.cycles.samples = 8
scene.cycles.use_denoising = True
scene.render.resolution_x, scene.render.resolution_y = 1680,720
scene.render.filepath = str(out/'preview.png')
bpy.ops.render.render(write_still=True)
