"""Blender 4.5: blender -b -P tools/blender/make_crew.py [-- heavy ...]"""
import sys
import importlib
from pathlib import Path
from math import sin, cos, pi, radians
import bpy
from mathutils import Vector, Euler

here = Path(__file__).resolve().parent
sys.path.insert(0, str(here))
sys.dont_write_bytecode = True
out = here.parents[1] / 'game/assets/models/crew'
out.mkdir(parents=True, exist_ok=True)
# Foot x/z, knee, hips, spine, chest, neck, head, crown, shoulder/elbow/wrist x/z
specs = {
    'showoff': (.112,.10,.49,.93,1.04,1.28,1.49,1.55,1.78,.235,1.437,.315,1.15,.35,.91),
    'heavy': (.145,.10,.52,.97,1.09,1.36,1.60,1.68,1.94,.36,1.54,.47,1.20,.50,.94),
    'menace': (.108,.09,.46,.88,1.,1.19,1.395,1.46,1.68,.198,1.36,.294,1.08,.33,.855),
    'pro': (.114,.10,.52,.97,1.09,1.32,1.535,1.59,1.82,.215,1.50,.287,1.195,.314,.945),
}
sides = [('Left',1), ('Right',-1)]


def skeleton(metrics):
    x,f,k,h,a,c,n,j,t,s,u,e,v,w,z = metrics
    bpy.ops.object.armature_add(enter_editmode=True)
    rig = bpy.context.object
    rig.name = 'CrewRig'
    bones = rig.data.edit_bones
    bones.remove(bones[0])

    def chain(parent, points):
        for (key,start), (_,end) in zip(points,points[1:]):
            b = bones.new(key)
            b.head, b.tail = start,end
            if parent:
                b.parent = bones[parent]
            parent = key

    chain(None, [(name,(0,0,height)) for name,height in zip(
        ['Hips','Spine','Chest','Neck','Head',''],[h,a,c,n,j,t])])
    chain('Chest',[('Mantle',(0,-.10,u)),('',(0,-.23,.55))])
    for side,d in sides:
        chain('Chest',[(side+name,(d*r,0,y)) for name,r,y in [
            ('Shoulder',.065,u),('UpperArm',s,u),('LowerArm',e,v),
            ('Hand',w,z),('',w,z-.12)]])
        chain('Hips',[(side+'UpperLeg',(d*x,0,h)),(side+'LowerLeg',(d*x,0,k)),
                      (side+'Foot',(d*x,0,f)),('',(d*x,.165,.04))])
    bpy.ops.object.mode_set(mode='OBJECT')
    return rig


class Model:
    def __init__(self):
        self.parts = {}
        self.part('Body')

    def part(self,name):
        self.verts,self.faces,self.colors,self.weights = self.parts.setdefault(name,([],[],[],{}))

    def surface(self,bone,color,rows,smooth=True):
        n = len(rows[0])
        first = len(self.verts)
        for row in rows:
            self.verts.extend(row)
        stop = len(self.verts)
        self.weights.setdefault(bone,[]).extend(range(first,stop))
        self.colors.extend([color]*(stop-first))
        self.faces.append((tuple(reversed(range(first,first+n))),False))
        for k in range(first,stop-n,n):
            for i in range(n):
                j = (i+1)%n
                self.faces.append(((k+i,k+j,k+j+n,k+i+n),smooth))
        self.faces.append((tuple(range(stop-n,stop)),False))

    def loft(self,bone,color,rows,n=12):
        self.surface(bone,color,[[(x+w*cos(2*pi*i/n),y+d*sin(2*pi*i/n),z)
                                 for i in range(n)] for z,w,d,x,y in rows])

    def ball(self,bone,color,center,size,n=12,rings=7):
        x,y,z = center
        a,b,c = size
        angles = [(i/rings-.5)*(pi-.015) for i in range(rings+1)]
        self.loft(bone,color,[(z+c*sin(t),a*cos(t),b*cos(t),x,y) for t in angles],n)

    def tube(self,bone,color,points,n=8):
        path = [Vector(p[:3]) for p in points]
        rows = []
        normal = None
        for i,p in enumerate(path):
            axis = (path[min(i+1,len(path)-1)]-path[max(0,i-1)]).normalized()
            if normal is None or abs(axis.dot(normal))>.99:
                normal = axis.orthogonal().normalized()
            tangent = axis.cross(normal).normalized()
            normal = tangent.cross(axis).normalized()
            rows.append([p+points[i][3]*(normal*cos(2*pi*k/n)+tangent*sin(2*pi*k/n)) for k in range(n)])
        self.surface(bone,color,rows)

    def patch(self,bone,color,points):
        start = len(self.verts)
        self.verts.extend(points)
        vertices = tuple(range(start,len(self.verts)))
        self.colors.extend([color]*len(points))
        self.weights.setdefault(bone,[]).extend(vertices)
        self.faces.append((vertices,False))

    def build(self,rig):
        mat = bpy.data.materials.new('Crew')
        mat.use_nodes = True
        tree = mat.node_tree
        node = tree.nodes.new('ShaderNodeVertexColor')
        node.layer_name = 'Color'
        shader = tree.nodes.get('Principled BSDF')
        tree.links.new(node.outputs[0],shader.inputs['Base Color'])
        shader.inputs['Roughness'].default_value = .78
        shader.inputs['Specular IOR Level'].default_value = .18
        for name,(verts,faces,colors,weights) in self.parts.items():
            if not verts:
                continue
            mesh = bpy.data.meshes.new(name)
            if name == 'Beanie':
                verts = [(x*1.105,y*1.12,1.83+(z-1.83)*1.09) for x,y,z in verts]
            mesh.from_pydata(verts,[],[f for f,_ in faces])
            for p,(_,smooth) in zip(mesh.polygons,faces):
                p.use_smooth = smooth
            attr = mesh.color_attributes.new(name='Color',type='BYTE_COLOR',domain='POINT')
            for i,code in enumerate(colors):
                attr.data[i].color_srgb = (*[v/255 for v in bytes.fromhex(code.strip('#'))],1)
            mesh.update()
            obj = bpy.data.objects.new(name,mesh)
            bpy.context.collection.objects.link(obj)
            mesh.materials.append(mat)
            obj.parent = rig
            for joint,indices in weights.items():
                assert joint in rig.data.bones, joint
                obj.vertex_groups.new(name=joint).add(indices,1,'REPLACE')
            obj.modifiers.new('Rig','ARMATURE').object = rig
            print(name, sum(len(f)-2 for f,_ in faces), 'triangles')


def animate(rig):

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

for name in (sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else specs):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = 24
    rig = skeleton(specs[name])
    model = Model()
    importlib.import_module('crew_'+name).build(model)
    model.build(rig)
    animate(rig)
    scene.frame_set(1)
    bpy.ops.export_scene.gltf(filepath=str(out/(name+'.glb')), export_format='GLB',
                              export_animation_mode='ACTIONS', export_yup=True,
                              export_rest_position_armature=True)
