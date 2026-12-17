"""Blender 4.5 LTS, run with -b -P tools/blender/polish_hero.py.
Uses the existing Showoff asset, leaving the playable crew unchanged.
"""
from pathlib import Path
import bpy
import numpy as np
from mathutils import Vector

root=Path(__file__).resolve().parents[2]
out=root/'game/assets/models/hero'
out.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(root/'game/assets/models/crew/showoff.glb'))
body=next(o for o in bpy.context.scene.objects if o.type=='MESH')
rig=body.find_armature()

import bpy
from math import sin, cos, pi, exp

def add_cape(rig, material):
    bpy.context.view_layer.objects.active = rig
    if rig.mode != 'OBJECT':
        bpy.ops.object.mode_set(mode='OBJECT')
    bpy.ops.object.mode_set(mode='EDIT')
    eb = rig.data.edit_bones
    chest = eb['Chest']
    points = [(0,-.15,1.40),(0,-.25,1.28),(0,-.38,1.12),(0,-.51,.94)]
    parent = chest
    for i, name in enumerate(('Mantle','CapeMid','CapeTip')):
        bone = eb.new(name)
        bone.head = points[i]
        bone.tail = points[i+1]
        bone.parent = parent
        if i: bone.use_connect = True
        parent = bone
    bpy.ops.object.mode_set(mode='OBJECT')
    # Narrow border strips follow the cloth surface.
    us = [-1,-.94,-.80,-.60,-.38,-.18,0,.18,.38,.60,.80,.94,1]
    ts = [0,.045,.12,.24,.38,.53,.68,.82,.94,1]
    verts = []
    for t in ts:
        for u in us:
            width = .18 + .20 * sin(t*pi/2)
            tail = .12 * exp(-((abs(u)-.60)/.25)**2) - .055 * exp(-(u/.27)**2)
            x = u * width
            y = -.15 - .39*t - .045*sin(pi*t) + .026*sin(3*pi*u)*sin(pi*t)
            z = 1.405 - .40*t - tail*t**5 - .018*abs(u)*(1-t)
            verts.append((x,y,z))
    faces = []
    colors = []
    n = len(us)
    for j in range(len(ts)-1):
        for i in range(n-1):
            a = j*n+i
            faces.append((a+n,a+n+1,a+1,a))
            colors.append(1 if i in (0,n-2) or j in (0,len(ts)-2) else (2 if i in (1,n-3) else 0))
    mesh = bpy.data.meshes.new('Cape cloth')
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new('Cape', mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent = rig
    obj.data.materials.append(material)
    uv = mesh.uv_layers.new(name='Palette')
    coords = [( .008,.008),(.023,.008),(.039,.008)]
    for poly, color in zip(mesh.polygons, colors):
        poly.use_smooth = True
        for loop in poly.loop_indices:
            uv.data[loop].uv = coords[color]
    groups = [obj.vertex_groups.new(name=s) for s in ('Mantle','CapeMid','CapeTip')]
    for j,t in enumerate(ts):
        mid = max(0, 1-abs(t-.5)*2)
        tip = max(0, 2*t-1)
        mantle = 1-mid-tip
        for i in range(n):
            for group, weight in zip(groups,(mantle,mid,tip)):
                if weight > 0: group.add([j*n+i], weight, 'REPLACE')
    mod = obj.modifiers.new('Cape rig', 'ARMATURE')
    mod.object = rig
    return obj

import sys
import bmesh
rig.animation_data_clear()
for pb in rig.pose.bones:
    pb.matrix_basis.identity()
bpy.context.view_layer.update()
bpy.context.view_layer.objects.active=body
body.select_set(True)
source=body.data.materials[0].node_tree.nodes.get("Principled BSDF")
image=source.inputs['Base Color'].links[0].from_node.image
image.scale(512,512)
pixels=np.array(image.pixels[:],dtype=np.float32).reshape(512,512,4)
# Bake the source KHR_texture_transform into UVs before simplifying.
mapping=source.inputs['Base Color'].links[0].from_node.inputs['Vector'].links[0].from_node
offset=mapping.inputs['Location'].default_value
scale=mapping.inputs['Scale'].default_value
for loop in body.data.uv_layers.active.data:
    u,v=loop.uv
    loop.uv=(u*scale.x+offset.x,v*scale.y+offset.y)
bm=bmesh.new()
bm.from_mesh(body.data)
bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=.00001)
bm.to_mesh(body.data)
bm.free()
dec=body.modifiers.new('Silhouette','DECIMATE')
dec.ratio=.122
# Spend more of the fixed budget around the mouth and visor.
protect=body.vertex_groups.new(name="FaceDetail")
protect.add([v.index for v in body.data.vertices if 1.575<v.co.z<1.705 and v.co.y>.03],1,'REPLACE')
dec.vertex_group=protect.name
dec.invert_vertex_group=True
dec.vertex_group_factor=2
bpy.ops.object.modifier_move_to_index(modifier=dec.name,index=0)
bpy.ops.object.modifier_apply(modifier=dec.name)
body.vertex_groups.remove(body.vertex_groups["FaceDetail"])
for f in body.data.polygons:
    f.use_smooth=True
# Each colour can be rebuilt at full resolution with -- red|teal|violet|gold.
palette={'red':(.85,.032,.05),'teal':(.008,.52,.43),'violet':(.38,.065,.85),'gold':(.96,.45,.014)}
choice=sys.argv[sys.argv.index('--')+1] if '--' in sys.argv else 'red'
def paint(name):
    p=pixels.copy()
    r,g,b=pixels[:,:,:3].transpose(2,0,1)
    mask=(r>g*3.4)&(r>b*2.1)&(r>.022)
    if name!='red':
        p[mask,:3]=np.minimum(1,r[mask,None]*np.array(palette[name])/0.85)
    for i,c in enumerate([palette[name],(.96,.55,.065),(.012,.024,.07)]):
        p[:8,i*8:i*8+8,:3]=c
    p[:,:,3]=1
    tex=bpy.data.images.new(name,512,512,alpha=False)
    tex.pixels.foreach_set(p.ravel())
    tex.pack()
    mat=bpy.data.materials.new('Racer_'+name)
    mat.use_nodes=True
    nodes=mat.node_tree.nodes
    col=nodes.new('ShaderNodeTexImage')
    col.image=tex
    bsdf=nodes.get('Principled BSDF')
    bsdf.inputs['Roughness'].default_value=.48
    mat.node_tree.links.new(col.outputs[0],bsdf.inputs['Base Color'])
    return mat
mats={k:paint(k) for k in palette}
body.data.materials.clear()
body.data.materials.append(mats[choice])
cape=add_cape(rig,mats[choice])
base=body.shape_key_add(name='Basis')
# Mouth corners, jaw and brow deformations in local rest space.
for name,lift,width,drop,brow in [('happy',.010,.004,.003,.004),
        ('strain',-.006,.006,.004,-.005),('shock',0,-.006,.018,.009),
        ('smug',.013,.003,0,.005),('sad',-.011,-.003,.002,.005),
        ('grin',.014,.009,.007,.002)]:
    key=body.shape_key_add(name=name,from_mix=False)
    for v in key.data:
        x,y,z=v.co
        if y<.025 or not 1.56<z<1.71: continue
        front=min(1,(y-.025)/.034)
        mouth=exp(-((z-1.617)/.017)**2-(x/.046)**4)*front
        corners=exp(-((abs(x)-.028)/.019)**2)
        side=1 if name!='smug' else max(0,min(1,.5+x*20))
        jaw=exp(-((z-1.592)/.021)**2-(x/.046)**4)*front
        forehead=exp(-((z-1.681)/.012)**2-(x/.055)**4)*front
        v.co.x+=width*mouth*x/.032
        v.co.z+=lift*mouth*corners*side-drop*jaw+brow*forehead*side
bpy.ops.object.select_all(action='DESELECT')
for obj in (rig,body,cape):
    obj.select_set(True)
tris=sum(len(o.data.loop_triangles) for o in (body,cape))
print('Triangles',tris,flush=True)
assert tris<5000
bpy.ops.export_scene.gltf(filepath=str(out/'hero_final.glb'),use_selection=True,
    export_animations=False,export_image_format='AUTO',export_morph=True)


scene=bpy.context.scene
scene.render.engine='CYCLES'
scene.cycles.samples=5
scene.render.resolution_x=scene.render.resolution_y=1024
scene.render.resolution_percentage=100
scene.world=bpy.data.worlds.new('Night')
scene.world.color=(.055,.08,.15)
for i,(name,angle) in enumerate(zip(palette,[.18,-.36,2.8,.42])):
    for source in (body,cape):
        ob=source.copy()
        ob.data=source.data.copy()
        ob.data.materials[0]=mats[name]
        ob.modifiers.clear()
        ob.parent=None
        scene.collection.objects.link(ob)
        ob.location=((.5-i%2)*1.35,0,1.98 if i<2 else 0)
        ob.rotation_euler.z=angle
        if source==body:
            ob.data.shape_keys.key_blocks[['smug','happy','sad','grin'][i]].value=.8
body.hide_render=cape.hide_render=True
def aim(o):
    o.rotation_euler=(Vector((0,0,1.91))-o.location).to_track_quat('-Z','Y').to_euler()
for loc,power in [((-3,4,5),390),((4,3,3),260),((2,-3,5),540)]:
    bpy.ops.object.light_add(type='AREA',location=loc)
    o=bpy.context.object
    o.data.energy=power
    o.data.size=3
    aim(o)
bpy.ops.object.camera_add(location=(0,10,1.91))
scene.camera=bpy.context.object
aim(scene.camera)
scene.camera.data.type='ORTHO'
scene.camera.data.ortho_scale=4.02
scene.render.filepath=str(out/'preview_final.png')
bpy.ops.render.render(write_still=True)
