"""Blender 4.5 -b -P tools/blender/env/make_trees.py -- street_tree_a (or street_tree_b)."""
import bpy
import sys
import json
import random
import struct
import numpy as np
from pathlib import Path
from math import pi,cos,sin,tau
from mathutils import Vector

root=Path(__file__).resolve().parents[3]
name=sys.argv[-1]
assert name in ('street_tree_a','street_tree_b')
rust=name.endswith('b')
out=root/'game/assets/models/env'/name
out.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
rng=random.Random(328 if rust else 174)
u=rng.uniform


def image(label,rgba):
    h,w=rgba.shape[:2]
    img=bpy.data.images.new(label,width=w,height=h,alpha=True)
    img.pixels.foreach_set(rgba.astype('float32').ravel())
    img.pack()
    return img


def material(label,img,alpha):
    m=bpy.data.materials.new(label)
    m.use_nodes=True
    bs=m.node_tree.nodes.get('Principled BSDF')
    bs.inputs['Roughness'].default_value=.78
    tex=m.node_tree.nodes.new('ShaderNodeTexImage')
    tex.image=img
    m.node_tree.links.new(tex.outputs['Color'],bs.inputs['Base Color'])
    if alpha:
        m.node_tree.links.new(tex.outputs['Alpha'],bs.inputs['Alpha'])
    return m


# Four variations of a lobed plane-tree spray in a shared cutout atlas.
atlas=np.zeros((1024,1024,4),dtype='float32')
for j in range(4):
    tile=atlas[(j//2)*512:(j//2+1)*512,(j%2)*512:(j%2+1)*512]
    for i in range(69):
        a=u(0,tau)
        radius=185*u(0,1)**.55
        cx,cy=int(256+radius*cos(a)),int(256+radius*sin(a))
        yy,xx=np.mgrid[-64:64,-64:64]
        theta=np.arctan2(yy,xx)-a
        r=np.hypot(xx,yy)
        edge=u(29,46)*(1+.26*np.cos(5*theta)+.052*np.sin(17*theta))
        mask=r<edge
        c=np.array((.62,.145,.024) if rust else (.125,.32,.044))*u(.44,1.36)
        c[1]*=u(.68,1.23)
        veins=np.abs(np.sin(2.5*theta)*r)<1.05
        rgb=c[None,None,:]*(.78+.25*r[:,:,None]/50+.32*veins[:,:,None])
        patch=tile[cy-64:cy+64,cx-64:cx+64]
        patch[mask,:3]=rgb[mask]
        patch[mask,3]=1
leaf=material('Autumn' if rust else 'Summer',image('Plane leaves',atlas),True)
y,x=np.mgrid[:512,:512]*(tau/512)
v=np.sin(7*x+2*np.cos(3*y+x))+.65*np.sin(14*x+7*y)+.4*np.sin(21*y+4*x)
bark=np.where(v>.58,.34,np.where(v<-.4,.105,.21))+.02*np.sin(46*x+3*y)
wood=material('Exfoliating bark',image('Bark',np.stack([bark,bark*.87,bark*.62,np.ones_like(x)],2)),False)
branches=[]
cards=[]


def twig(start,end,r0,r1):
    branches.append((Vector(start),Vector(end),r0,r1))


def polar(a,r,h):
    return Vector((r*cos(a),r*sin(a),h))


base=Vector((0,0,0))
fork=Vector((.11,-.04,2.67))
trunk=[(base,.395),(Vector((.015,.02,.34)),.293),(Vector((-.065,.03,1.67)),.244),(fork,.225)]
for (a,r),(b,s) in zip(trunk,trunk[1:]):
    twig(a,b,r,s)
for i in range(5):
    a=i*tau/5+u(-.23,.23)
    elbow=fork+polar(a,u(.65,1.1),u(1.23,1.95))
    twig(fork,elbow,.17,.113)
    tip=elbow+polar(a+.29,u(.48,1.09),u(1.26,1.94))
    twig(elbow,tip,.119,.066)
    for j in range(9):
        start=elbow if j<4 else tip
        angle=a+u(-1.49,1.49)
        end=start+polar(angle,u(.57,1.47),u(.22,1.48))
        if j==8:
            end=Vector((.69*cos(a),.69*sin(a),u(7.38,7.88)))
        mid=start.lerp(end,.52)+polar(angle+.94,.22,.13)
        twig(start,mid,.068,.042)
        twig(mid,end,.043,.012)
        for k in range(58):
            ctr=end+polar(u(0,tau),u(.04,1.04),u(-.67,.72))
            cards.append((ctr,u(.31,.69),u(0,tau),u(-.82,1.26),rng.randrange(4)))
scale=(8.65 if rust else 9.25)/max(c.z+r*abs(cos(t)) for c,r,a,t,j in cards)


def build(level):
    verts,faces,uv=[],[],[]
    def quad(points,coords):
        k=len(verts)
        verts.extend([(p.x,p.y,p.z*scale) for p in points])
        faces.append((k,k+1,k+2,k+3))
        uv.extend(coords)
    for index,(a,b,r,s) in enumerate(branches):
        axis=(b-a).normalized()
        e=Vector((1,0,0)).cross(axis).normalized() if index<3 else axis.orthogonal().normalized()
        f=axis.cross(e)
        n=(16 if index<3 else 8) if not level else (10 if index<3 else 5)
        ring=[cos(i*tau/n)*e+sin(i*tau/n)*f for i in range(n+1)]
        for i in range(n):
            v,w=ring[i:i+2]
            quad([a+v*r,a+w*r,b+w*s,b+v*s],[(i/n,0),((i+1)/n,0),((i+1)/n,1),(i/n,1)])
    bark_count=len(faces)
    for c,r,a,t,j in cards[::3 if level else 1]:
        r*=1.32 if level else 1
        e=polar(a,r,0)
        f=polar(a+pi/2,r*sin(t),r*cos(t))
        quad([c-e-f,c+e-f,c+e+f,c-e+f],
             [((j%2+x)/2,(j//2+y)/2) for x,y in [(0,0),(1,0),(1,1),(0,1)]])
    ob=object_from_quads(level,verts,faces,uv)
    ob.data.materials.append(wood)
    ob.data.materials.append(leaf)
    for p in ob.data.polygons:
        p.material_index=int(p.index>=bark_count)
    return ob


def object_from_quads(level,verts,faces,uv):
    mesh=bpy.data.meshes.new(name+'_LOD'+str(level))
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    layer=mesh.uv_layers.new()
    for slot,coord in zip(layer.data,uv):
        slot.uv=coord
    obj=bpy.data.objects.new(mesh.name,mesh)
    scene.collection.objects.link(obj)
    return obj


near,mid=build(0),build(1)
mid.hide_render=True
scene.render.engine='CYCLES'
scene.cycles.samples=5
scene.cycles.transparent_max_bounces=32
scene.render.resolution_x=scene.render.resolution_y=768
scene.render.resolution_percentage=100
scene.world=bpy.data.worlds.new('Overcast')
scene.world.color=(.67,.75,.85)
scene.render.film_transparent=True
scene.render.image_settings.color_mode='RGBA'
scene.view_settings.view_transform='Standard'
bpy.ops.object.camera_add(location=(0,-24,4.8),rotation=(pi/2,0,0))
cam=bpy.context.object
scene.camera=cam
cam.data.type='ORTHO'
cam.data.ortho_scale=10
path=out/(name+'_impostor.png')
scene.render.filepath=str(path)
bpy.ops.render.render(write_still=True)
sprite=bpy.data.images.load(str(path))
sprite.pack()
impostor=material('Distant foliage',sprite,True)
points=[(x,0,z) for x,z in [(-5,-.2),(5,-.2),(5,9.8),(-5,9.8)]]
far=object_from_quads(2,points+[(0,x,z) for x,y,z in points],[(0,1,2,3),(4,5,6,7)],[(0,0),(1,0),(1,1),(0,1)]*2)
far.data.materials.append(impostor)
bpy.ops.object.select_all(action='DESELECT')
for obj in (near,mid,far):
    obj.select_set(True)
glb=out/(name+'.glb')
bpy.ops.export_scene.gltf(filepath=str(glb),use_selection=True,export_animations=False)
raw=glb.read_bytes()
end=20+struct.unpack_from('<I',raw,12)[0]
doc=json.loads(raw[20:end])
for m in doc['materials']:
    if m.get('alphaMode')=='BLEND':
        m.update(alphaMode='MASK',alphaCutoff=.43,doubleSided=True)
packed=json.dumps(doc,separators=(',',':')).encode()
packed+=b' '*(-len(packed)%4)
glb.write_bytes(raw[:8]+struct.pack('<II',20+len(packed)+len(raw)-end,len(packed))+b'JSON'+packed+raw[end:])
counts=[len(o.data.loop_triangles) for o in (near,mid,far)]
assert counts[0]<12000
meta=dict(collision=[dict(type='box',center=[0,1.34,0],size=[.53,2.68,.53],rotY=0)],
          pivot=[0,0,0],bounds=[round(near.dimensions[i],3) for i in (0,2,1)],
          tris=counts[0],tris_per_lod=counts,lods=3,footstep='wood')
(out/(name+'.meta.json')).write_text(json.dumps(meta,indent=2)+'\n')
far.hide_render=True
scene.render.film_transparent=False
scene.view_settings.view_transform='AgX'
cam.location=(6,-24,7)
cam.rotation_euler=(Vector((0,0,4.55))-cam.location).to_track_quat('-Z','Y').to_euler()
cam.data.ortho_scale=11
bpy.ops.mesh.primitive_plane_add(size=200)
floor=bpy.data.materials.new('Slate')
floor.diffuse_color=(.055,.072,.102,1)
bpy.context.object.data.materials.append(floor)
bpy.ops.object.light_add(type='SUN',rotation=(.52,-.68,-.23))
bpy.context.object.data.energy=3
scene.render.filepath=str(out/'preview.png')
bpy.ops.render.render(write_still=True)
