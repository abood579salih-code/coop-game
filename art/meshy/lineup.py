"""Blender 4.5: blender -b -P art/meshy/lineup.py"""
from pathlib import Path
import bpy
from mathutils import Vector
folder=Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
for i,name in enumerate(['showoff','heavy','menace','professional']):
    bpy.ops.object.select_all(action='DESELECT')
    bpy.ops.import_scene.gltf(filepath=str(folder/'static'/(name+'.glb')))
    for ob in bpy.context.selected_objects:
        if not ob.parent:
            ob.location.x += (1.5-i)*1.29
scene.world=bpy.data.worlds.new('Studio')
scene.world.color=(.55,.55,.60)
bpy.ops.object.light_add(type='AREA',location=(2,4,5))
lamp=bpy.context.object
lamp.rotation_euler=(-lamp.location).to_track_quat('-Z','Y').to_euler()
lamp.data.energy,lamp.data.size=530,5
bpy.ops.object.camera_add(location=(0,8,1))
cam=scene.camera=bpy.context.object
cam.rotation_euler=Vector((0,-1,0)).to_track_quat('-Z','Y').to_euler()
cam.data.type,cam.data.ortho_scale='ORTHO',5.15
scene.render.engine='CYCLES'
scene.cycles.samples=4
scene.render.resolution_x,scene.render.resolution_y=1350,600
scene.render.filepath=str(folder/'lineup.png')
bpy.ops.render.render(write_still=True)
