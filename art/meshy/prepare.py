"""Blender 4.5: blender -b -P art/meshy/prepare.py"""
import bpy
from pathlib import Path
from mathutils import Matrix,Vector

root = Path(__file__).resolve().parent
(root/'static').mkdir(exist_ok=True)
for hero,height in [('showoff',1.84),('heavy',1.96),('menace',1.81),('professional',1.83)]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(root/'masters'/(hero+'.glb')))
    bpy.context.view_layer.update()
    obj, = [o for o in bpy.context.scene.objects if o.type=='MESH']
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    obj.data.transform(obj.matrix_world)
    obj.parent = None
    obj.matrix_world = Matrix.Identity(4)
    obj.name = obj.data.name = hero
    # Meshy faces +Z in glTF. Turn it to Godot forward and align the soles.
    from math import pi
    obj.data.update()
    bpy.context.view_layer.update()
    floor = min(v[2] for v in obj.bound_box)
    obj.data.transform(Matrix.Rotation(pi,4,'Z') @ Matrix.Scale(height/obj.dimensions.z,4) @ Matrix.Translation((0,0,-floor)))
    modifier = obj.modifiers.new('Preview','DECIMATE')
    modifier.ratio = 38000/len(obj.data.polygons)
    modifier.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    print('SIMPLIFIED',hero,len(obj.data.polygons),obj.dimensions,flush=True)
    bpy.ops.export_scene.gltf(filepath=str(root/'static'/(hero+'.glb')),export_format='GLB',
                              export_image_format='WEBP',export_image_quality=92,use_selection=True)

