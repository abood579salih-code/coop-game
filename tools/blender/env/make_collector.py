"""Run Blender 4.5 -b -P tools/blender/env/make_collector.py"""
import json
import struct
import sys
import math
from pathlib import Path
import bpy
import numpy as np
from mathutils import Vector

here = Path(__file__).resolve().parent
sys.path.insert(0, str(here))
from collector_plinth import build_plinth, collision
from collector_head import build_head
from collector_body import build_body

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
name = "collector_statue"
out = here.parents[2] / "game/assets/models/env" / name
out.mkdir(parents=True, exist_ok=True)


def texture(label, channels, data=True):
    img = bpy.data.images.new(label, width=n, height=n, alpha=False)
    img.colorspace_settings.name = 'Non-Color' if data else 'sRGB'
    pixels = np.stack([*channels, np.ones_like(x)], axis=2).astype('float32')
    img.pixels.foreach_set(pixels.ravel())
    img.pack()
    return img


# Periodic, warped calcite seams. All three finishes reuse one set of maps.
n = 512
y, x = np.mgrid[:n,:n] * (math.tau/n)
warp = .46*np.sin(3*x+y)+.19*np.sin(7*y-4*x)+.045*np.cos(21*x+13*y)
vein = np.exp(-25*np.abs(np.sin(x+2*y+warp)))
haze = .5+.5*np.sin(4*x-3*y+5*warp)
v = .975-.21*vein-.045*haze
stone = texture('Calcite', (v,v,v),False)
normal = texture('Micro relief',(.5+.08*(v-np.roll(v,1,1)),.5+.08*(v-np.roll(v,1,0)),np.ones_like(v)))
orm = texture('OcclusionRoughnessMetallic',(np.ones_like(v),.65+.1*haze+.08*vein,np.ones_like(v)))


def finish(label, tint, metallic, rough):
    mat = bpy.data.materials.new(label)
    mat.use_nodes = True
    nodes, link = mat.node_tree.nodes, mat.node_tree.links.new
    bs = nodes.get('Principled BSDF')
    def image(im):
        a = nodes.new('ShaderNodeTexImage')
        a.image = im
        return a.outputs[0]
    def factor(socket, value, source):
        mult = nodes.new('ShaderNodeMath')
        mult.operation = 'MULTIPLY'
        mult.inputs[1].default_value = value
        link(source,mult.inputs[0])
        link(mult.outputs[0],bs.inputs[socket])
    tint_node = nodes.new('ShaderNodeMixRGB')
    tint_node.blend_type = 'MULTIPLY'
    tint_node.inputs[0].default_value = 1
    tint_node.inputs[2].default_value = (*tint,1)
    link(image(stone),tint_node.inputs[1])
    link(tint_node.outputs[0],bs.inputs['Base Color'])
    sep = nodes.new('ShaderNodeSeparateColor')
    link(image(orm),sep.inputs[0])
    factor('Roughness',rough,sep.outputs[1])
    factor('Metallic',metallic,sep.outputs[2])
    bump = nodes.new('ShaderNodeNormalMap')
    link(image(normal),bump.inputs['Color'])
    link(bump.outputs[0],bs.inputs['Normal'])
    return mat


white = finish('Carrara',(.94,.89,.80),0,.51)
black = finish('Nero',(.035,.042,.063),0,.36)
gold = finish('Burnished brass',(.96,.56,.14),.92,.37)
build_plinth(black,gold)
build_body(white,black,gold)
build_head(white,black,gold)

# Ribbed mantle, with a scalloped hem and a narrow woven gold border.
verts, faces, edging = [], [], []
for j in range(31):
    t = j/30
    for i in range(81):
        u = i/40-1
        fold = math.cos(u*math.pi*7+.5*math.sin(4*t+u*2))
        verts.append((u*(1.43+.52*t), .32+.92*t+.35*(1-u*u)+(.08+.14*t)*fold,
                      7.04-.44*abs(u)-t*(5.22-.34*abs(u))+.09*t*fold))
        if i and j:
            k = len(verts)-1
            faces.append((k-82,k-81,k,k-1))
            edging.append(i in (2,79) or j==29)
mesh = bpy.data.meshes.new("Mantle")
mesh.from_pydata(verts,[],faces)
mesh.materials.append(white)
mesh.materials.append(gold)
for p, edge in zip(mesh.polygons,edging):
    p.material_index = int(edge)
    p.use_smooth = True
cape = bpy.data.objects.new("Mantle",mesh)
scene.collection.objects.link(cape)
shell = cape.modifiers.new("Hem","SOLIDIFY")
shell.thickness = .045

bpy.ops.object.text_add(location=(0,-2.643,.84),rotation=(math.pi/2,0,0))
typeface = bpy.context.object.data
typeface.body = "THE  COLLECTOR"
typeface.align_x = typeface.align_y = 'CENTER'
typeface.size = .165
typeface.extrude = .003
typeface.resolution_u = 3
typeface.materials.append(black)

bpy.ops.object.select_all(action='SELECT')
bpy.context.view_layer.objects.active = cape
bpy.ops.object.convert(target='MESH')
bpy.ops.object.join()
obj = bpy.context.object
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
obj.name = name+'_LOD0'
lods = [obj]
counts = []
for i,ratio in enumerate((1,.45,.15)):
    if i:
        obj = lods[0].copy()
        obj.data = lods[0].data.copy()
        scene.collection.objects.link(obj)
        obj.name = name+'_LOD'+str(i)
        lods.append(obj)
    bpy.context.view_layer.objects.active = obj
    if i or len(obj.data.loop_triangles)>59500:
        dec = obj.modifiers.new("Simplify","DECIMATE")
        dec.ratio = min(ratio,59500/len(obj.data.loop_triangles))
        bpy.ops.object.modifier_apply(modifier=dec.name)
    tri = obj.modifiers.new("Triangles","TRIANGULATE")
    bpy.ops.object.modifier_apply(modifier=tri.name)
    data = obj.data
    data.name = obj.name
    counts.append(len(data.polygons))
    uv = data.uv_layers.new(name="Stone grain")
    data.uv_layers.active = uv
    for p in data.polygons:
        axis = max(range(3),key=lambda i:abs(p.normal[i]))
        for k in p.loop_indices:
            pos = data.vertices[data.loops[k].vertex_index].co
            uv.data[k].uv = (pos[1 if axis==0 else 0]/3,pos[1 if axis==2 else 2]/3)
    obj.select_set(True)
print("LOD counts",counts,"bounds",list(lods[0].dimensions))
assert counts[0] <= 60000
bpy.ops.export_scene.gltf(filepath=str(out/(name+'.glb')),export_format='GLB',
    export_animations=False,export_image_format='AUTO',use_selection=True)
# Blender 4.5 drops the constant tint on packed MixRGB texture nodes.
# Write the linear PBR factors explicitly and preserve all binary offsets.
path = out/(name+'.glb')
raw = path.read_bytes()
end = 20 + struct.unpack_from('<I',raw,12)[0]
doc = json.loads(raw[20:end])
for mat in doc['materials']:
    graph = bpy.data.materials[mat['name']].node_tree
    tint = next(node for node in graph.nodes if node.type=='MIX_RGB').inputs[2].default_value
    mat['pbrMetallicRoughness']['baseColorFactor'] = list(tint)
packed = json.dumps(doc,separators=(',',':')).encode()
packed += b' '*(-len(packed)%4)
path.write_bytes(raw[:8]+struct.pack('<II',20+len(packed)+len(raw)-end,len(packed))+b'JSON'+packed+raw[end:])
meta = dict(collision=collision(),bounds=list((6,10.5,6)),pivot=[0,0,0],
            tris=counts[0],tris_per_lod=counts,lods=3,footstep='default')
(out/(name+'.meta.json')).write_text(json.dumps(meta,indent=2)+'\n')
for ob in lods[1:]:
    ob.hide_render = True

scene.render.engine='CYCLES'
scene.cycles.samples=16
scene.render.resolution_x=scene.render.resolution_y=896
scene.render.resolution_percentage=100
scene.world=bpy.data.worlds.new('Gallery')
scene.world.color=(.14,.18,.26)
bpy.ops.mesh.primitive_plane_add(size=1500)
floor = bpy.data.materials.new("Slate")
floor.diffuse_color=(.024,.038,.07,1)
bpy.context.object.data.materials.append(floor)
def aim(o):
    o.rotation_euler=(Vector((0,0,5.1))-o.location).to_track_quat('-Z','Y').to_euler()
for loc,power,col in [((-5,-7,13),2200,(1,.83,.64)),((6,-5,8),1100,(.63,.78,1)),((0,4,12),3200,(1,.76,.44))]:
    bpy.ops.object.light_add(type='AREA',location=loc)
    light=bpy.context.object
    light.data.energy=power
    light.data.color=col
    light.data.size=5
    aim(light)
bpy.ops.object.camera_add(location=(7,-24,11))
scene.camera=bpy.context.object
aim(scene.camera)
scene.camera.data.lens=70
scene.render.filepath=str(out/'preview.png')
bpy.ops.render.render(write_still=True)
