"""Blender 4.5 -b -P tools/blender/env/make_vault.py
Place the back plane at the west face of the wall, pivot (52,6,7), yaw -90.
The round shield overlays a rectangular sliding-gate opening. Swing only the leaf.
"""
import sys
import json
import struct
from pathlib import Path
from math import pi, sin, cos, tau
import bpy
import numpy as np

sys.path.insert(0,str(Path(__file__).resolve().parent))
bpy.ops.wm.read_factory_settings(use_empty=True)
import env_publish as env
from vault_wheel import build

# Satin rolled steel with fine directional scratches and roughness variation.
rng=np.random.default_rng(143)
noise=rng.normal(0,.01,(512,512))
grain=noise+rng.normal(0,.028,(512,1))
tone=np.clip(.94+grain,.75,1)
one=np.ones_like(tone)
env.stone=env.texture('Rolled metal',(tone,tone,tone),False)
env.normal=env.texture('Brushing',(.5+.12*noise,.5+.55*grain,one))
env.orm=env.texture('Alloy ORM',(one,.69+grain*1.4,one))
steel=env.finish('Stainless',(.52,.59,.66),.92,.46)
dark=env.finish('Blued steel',(.067,.10,.148),.84,.51)
gold=env.finish('Brass',(.94,.51,.118),.89,.34)
chrome=env.finish('Chrome',(.83,.86,.89),.96,.23)
frame=env.finish('Fixed collar',(.21,.262,.32),.88,.57)
liner=env.finish('Fixed inlay',(.60,.355,.10),.88,.45)


def box(x,d,z,w,t,h,mat,b=.009,angle=0):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x,-d,z))
    ob=bpy.context.object
    ob.scale=(w,t,h)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    ob.rotation_euler.y=angle
    ob.data.materials.append(mat)
    mod=ob.modifiers.new('Machined edge','BEVEL')
    mod.width=min(b,min(w,t,h)*.45)
    mod.segments=2
    ob.modifiers.new('Normals','WEIGHTED_NORMAL')
    return ob


def pin(x,d,z,r,length,mat,n=12,vertical=False):
    bpy.ops.mesh.primitive_cylinder_add(vertices=n,radius=r,depth=length,
        location=(x,-d,z),rotation=(0 if vertical else pi/2,0,0))
    ob=bpy.context.object
    ob.data.materials.append(mat)
    for f in ob.data.polygons:
        f.use_smooth=len(f.vertices)==4
    return ob


def lathe(profile,mat,n=96):
    verts=[(r*cos(i*tau/n),-d,1.5+r*sin(i*tau/n)) for r,d in profile for i in range(n)]
    faces=[]
    for j in range(len(profile)):
        for i in range(n):
            a=j*n+i
            b=j*n+(i+1)%n
            faces.append((a,b,(b+n)%len(verts),(a+n)%len(verts)))
    mesh=bpy.data.meshes.new('Turned ring')
    mesh.from_pydata(verts,[],faces)
    mesh.materials.append(mat)
    ob=bpy.data.objects.new(mesh.name,mesh)
    bpy.context.collection.objects.link(ob)
    return ob


# Stationary jambs sit entirely outside the two-metre clear opening.
for side in (-1,1):
    box(side*1.42,.15,1.5,.84,.30,3,frame,.026)
    for x in (1.065,1.745):
        box(side*x,.304,1.5,.046,.022,2.94,liner)
    for i in range(10):
        pin(side*1.794,.30,.15+.30*i,.025,.044,frame,6)
box(0,.15,3.13,3.68,.30,.26,frame,.023)
box(0,.304,3.16,3.56,.022,.034,liner)
# A steel backing plate seals the rectangular corners around the circular shield.
anchor=box(0,.33,1.5,2.06,.048,3,dark,.017)
pin(0,.36,1.5,1.48,.08,steel,96)
lathe([(1.32,.38),(1.50,.38),(1.50,.432),(1.482,.449),(1.345,.449),(1.32,.428)],dark)
lathe([(1.4,.447),(1.434,.447),(1.434,.458),(1.4,.458)],gold)
lathe([(1.21,.398),(1.275,.398),(1.275,.436),(1.26,.45),(1.21,.45)],chrome)
lathe([(.52,.397),(.635,.397),(.635,.427),(.61,.448),(.52,.448)],dark)
lathe([(.56,.446),(.58,.446),(.58,.459),(.56,.459)],gold)
for i in range(48):
    a=tau*i/48
    pin(1.369*cos(a),.46,1.5+1.369*sin(a),.023,.029,chrome,6)
    if i%3:
        continue
    box(.961*cos(a),.438,1.5+.961*sin(a),.53,.069,.126,dark,.017,-a)
    box(1.076*cos(a),.488,1.5+1.076*sin(a),.415,.076,.076,chrome,.021,-a)
    box(.852*cos(a),.478,1.5+.852*sin(a),.087,.088,.174,gold,.014,-a)
    pin(.74*cos(a),.484,1.5+.74*sin(a),.045,.036,steel,8)
for z in (.81,2.19):
    box(-1.65,.367,z,.32,.134,.61,frame,.037)
    pin(-1.65,.524,z,.077,.64,liner,24,True)
    for dz in (-.212,.212):
        pin(-1.65,.524,z+dz,.124,.136,frame,24,True)
    pin(-1.65,.524,z,.118,.276,chrome,24,True)
    box(-1.319,.534,z,.67,.141,.219,dark,.032)
    box(-1.277,.612,z,.473,.022,.08,steel,.008)
    for x in (-1.435,-1.121):
        pin(x,.631,z,.032,.029,gold,6)
build(gold,chrome,dark)
boxes=[dict(type='box',center=[s*1.42,1.5,.15],size=[.84,3,.30],rotY=0) for s in (-1,1)]
boxes.append(dict(type='box',center=[0,3.13,.15],size=[3.68,.26,.30],rotY=0))
env.publish('vault_door',anchor,boxes,25000,(0,-.24,1.6),(3,-8.2,3.13))

# Preserve hardware groups at every LOD. The parent transform is the hinge axis.
path=Path(__file__).resolve().parents[3]/'game/assets/models/env/vault_door/vault_door.glb'
raw=path.read_bytes()
end=20+struct.unpack_from('<I',raw,12)[0]
doc=json.loads(raw[20:end])
for node in list(doc['nodes']):
    if 'mesh' not in node:
        continue
    mesh=doc['meshes'][node['mesh']]
    fixed,moving=[],[]
    for p in mesh['primitives']:
        label=doc['materials'][p['material']]['name']
        (fixed if label.startswith('Fixed') else moving).append(p)
    assert fixed and moving
    mesh['primitives']=fixed
    prefix=node['name']
    node['name']=prefix+'_frame'
    index=len(doc['nodes'])
    node['children']=[index]
    doc['nodes'].append(dict(name=prefix+'_leaf',translation=[-1.65,1.5,.524],children=[index+1]))
    doc['nodes'].append(dict(name=prefix+'_shield',translation=[1.65,-1.5,-.524],mesh=len(doc['meshes'])))
    doc['meshes'].append(dict(name=prefix+'_shield',primitives=moving))
data=json.dumps(doc,separators=(',',':')).encode()
data+=b' '*(-len(data)%4)
path.write_bytes(raw[:8]+struct.pack('<II',20+len(data)+len(raw)-end,len(data))+b'JSON'+data+raw[end:])
