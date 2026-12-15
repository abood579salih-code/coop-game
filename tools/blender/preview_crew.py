"""Render the actual four GLBs. Pass -- rear or -- heavy for alternate views."""
from pathlib import Path
import sys
from math import radians
import bpy
from mathutils import Vector, Euler

base = Path(__file__).resolve().parents[2]
mode = sys.argv[-1] if '--' in sys.argv else 'lineup'
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
names = ['heavy','heavy'] if mode == 'heavy' else ['showoff','heavy','menace','pro']
for i,name in enumerate(names):
    bpy.ops.object.select_all(action='DESELECT')
    bpy.ops.import_scene.gltf(filepath=str(base/'game/assets/models/crew'/(name+'.glb')))
    objects = list(bpy.context.selected_objects)
    pivot = bpy.data.objects.new('Turntable',None)
    scene.collection.objects.link(pivot)
    pivot.location.x = (len(names)/2-.5-i)*(1.25 if mode=='heavy' else 1.06)
    pivot.rotation_euler.z = radians(([20,-19,24,-26][i])+(180 if mode=='rear' else 0))
    for obj in objects:
        if not obj.parent:
            obj.parent = pivot
        if obj.type=='ARMATURE':
            obj.animation_data_clear()
            for pb in obj.pose.bones:
                pb.matrix_basis.identity()
            def pose(joint, x=0, y=0, z=0):
                p = obj.pose.bones[joint]
                rest = (obj.matrix_world.to_quaternion() @ p.bone.matrix_local.to_quaternion())
                p.rotation_quaternion = rest.inverted() @ Euler(tuple(map(radians,(x,y,z)))).to_quaternion() @ rest
            pose('Head', *[(8,-6,-12),(5,6,12),(-5,-8,-16),(7,0,16)][i])
            pose('RightLowerArm', *[(46,-19,0),(55,0,0),(28,0,0),(60,-28,0)][i])
            pose('LeftLowerArm', *[(18,14,0),(7,0,0),(35,22,0),(68,29,0)][i])
            pose('Spine', [-3,0,-10,0][i])
        if mode=='heavy' and i and obj.name.startswith('Beanie'):
            obj.hide_render = True
scene.world = bpy.data.worlds.new('Studio')
scene.world.color = (.65,.64,.71)
bpy.ops.mesh.primitive_plane_add(size=200)
floor = bpy.data.materials.new('Stage')
floor.diffuse_color = (.69,.59,.47,1)
bpy.context.object.data.materials.append(floor)
for pos, power, size in [((3,4,6),410,4),((-3,2,3),120,4),((0,-3,4),450,3)]:
    bpy.ops.object.light_add(type='AREA',location=pos)
    light = bpy.context.object
    light.rotation_euler = (-light.location).to_track_quat('-Z','Y').to_euler()
    light.data.energy, light.data.shape, light.data.size = power,'DISK',size
bpy.ops.object.camera_add(location=(0,9,2.15))
cam = scene.camera = bpy.context.object
cam.rotation_euler = (Vector((0,0,1))-cam.location).to_track_quat('-Z','Y').to_euler()
cam.data.type, cam.data.ortho_scale = 'ORTHO',2.72 if mode=='heavy' else 4.53
scene.render.engine = 'CYCLES'
scene.cycles.samples = 5
scene.cycles.use_denoising = True
scene.view_settings.view_transform = 'AgX'
scene.view_settings.look = 'AgX - Medium High Contrast'
scene.render.resolution_x = 960 if mode=='heavy' else 1760
scene.render.resolution_y = 912
scene.render.filepath = str(base/'docs/design/hero-concepts'/(mode+'.png'))
bpy.ops.render.render(write_still=True)
