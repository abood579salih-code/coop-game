import bpy, math, json, os, random
from mathutils import Vector
from math import sin, cos, pi
from pathlib import Path
random.seed(12)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
out=Path.cwd()/'game/assets/models/env/museum_portico'
out.mkdir(parents=True,exist_ok=True)
def material(name,col,metal,rough,emit=0):
 m=bpy.data.materials.new(name); m.diffuse_color=(*col,1); m.use_nodes=True
 p=m.node_tree.nodes.get('Principled BSDF')
 p.inputs['Base Color'].default_value=(*col,1)
 p.inputs['Metallic'].default_value=metal
 p.inputs['Roughness'].default_value=rough
 if emit:
  p.inputs['Emission Color'].default_value=(*col,1); p.inputs['Emission Strength'].default_value=emit
 return m
stone=material('Limestone | ivory',(.66,.54,.37),0,.72)
shade=material('Limestone | recessed',(.40,.31,.20),0,.8)
trim=material('Limestone | cut edges',(.77,.65,.46),0,.6)
brass=material('Aged brass',(.53,.29,.075),.8,.27)
iron=material('Patinated iron',(.045,.067,.058),.7,.38)
glass=material('glass',(.105,.22,.23),.28,.21)
lamp=material('Lantern amber',(.95,.56,.20),.15,.3,1.8)
# Mesh batches in Blender coordinates, front is -Y, vertical Z.
batches={}
def add(mat,vs,fs):
 b=batches.setdefault(mat, [[],[]]); n=len(b[0]); b[0].extend(vs); b[1].extend([tuple(n+i for i in f) for f in fs])
def rings(mat,rows,cap=True):
 n=len(rows[0]); vs=[p for row in rows for p in row]; fs=[]
 for j in range(len(rows)-1):
  for i in range(n):
   k=j*n+i; h=j*n+(i+1)%n
   fs.append((k,h,h+n,k+n))
 if cap: fs.extend([tuple(range(n-1,-1,-1)),tuple((len(rows)-1)*n+i for i in range(n))])
 add(mat,vs,fs)
def block(mat,x,y,z,w,d,h,b=.025):
 b=min(b,w/5,d/5,h/4)
 def outline(ww,dd,zz):
  a=ww/2; c=dd/2; q=min(b,a/3,c/3)
  return [(x+u,y+v,zz) for u,v in [(-a+q,-c),(a-q,-c),(a,-c+q),(a,c-q),(a-q,c),(-a+q,c),(-a,c-q),(-a,-c+q)]]
 rings(mat,[outline(w-2*b,d-2*b,z),outline(w,d,z+b),outline(w,d,z+h-b),outline(w-2*b,d-2*b,z+h)])
def lathe(mat,x,y,profile,n=48,flute=0):
 rows=[]
 for z,r in profile:
  rows.append([(x+(r-flute*(.5+.5*cos(20*2*pi*i/n)))*cos(2*pi*i/n),y+(r-flute*(.5+.5*cos(20*2*pi*i/n)))*sin(2*pi*i/n),z) for i in range(n)])
 rings(mat,rows)
def tube(mat,points,r,n=6):
 rows=[]
 for i,p in enumerate(points):
  t=Vector(points[min(i+1,len(points)-1)])-Vector(points[max(i-1,0)])
  t.normalize(); u=t.cross(Vector((0,1,0)))
  if u.length<.01: u=t.cross(Vector((0,0,1)))
  u.normalize(); v=t.cross(u).normalized()
  rows.append([tuple(Vector(p)+r*(cos(2*pi*k/n)*u+sin(2*pi*k/n)*v)) for k in range(n)])
 rings(mat,rows)
def oval(mat,x,y,z,rx,ry,rz):
 rows=[]
 for j in range(6):
  a=-pi/2+pi*(j+.015)/5.03
  rows.append([(x+rx*cos(a)*cos(2*pi*i/10),y+ry*cos(a)*sin(2*pi*i/10),z+rz*sin(a)) for i in range(10)])
 rings(mat,rows)
def line2(mat,a,b,r):
 tube(mat,[a,b],r)
# Low stone terraces flank the flush central approach.
for s in [-1,1]:
 for j in range(3):
  block(stone,s*2.55,-1.48,0.0+j*.07,2.75-j*.12,2.86-j*.32,.07)
# Four Ionic columns, with moulded bases and carved flutes.
for x in [-3.35,-1.85,1.85,3.35]:
 y=-2.05
 block(shade,x,y,.21,.94,.94,.12)
 block(trim,x,y,.33,.90,.90,.11)
 block(stone,x,y,.44,.78,.78,.29)
 lathe(trim,x,y,[(.72,.40),(.78,.43),(.84,.43),(.91,.34),(.96,.34)])
 prof=[(.96+3.72*t,.33-.045*t+.028*sin(pi*t)) for t in [i/7 for i in range(8)]]
 lathe(stone,x,y,prof,80,.027)
 lathe(trim,x,y,[(4.68,.29),(4.74,.34),(4.80,.34),(4.85,.38),(4.94,.40)])
 block(stone,x,y,4.94,.88,.72,.18)
 for side in [-1,1]:
  for face in [-1,1]:
   pts=[]
   for k in range(23):
    t=k/22; a=side*(2*pi*1.4*t); r=.19*(1-.84*t)
    pts.append((x+side*.29+r*cos(a),y+face*.39,5.04+r*sin(a)))
   tube(trim,pts,.036)
 block(trim,x,y,5.18,1.00,.84,.14)
# Continuous architrave and carved frieze.
for z,h,w,d,m in [(5.32,.12,7.85,2.95,trim),(5.44,.22,7.72,2.86,stone),(5.66,.09,7.86,2.95,trim),(5.75,.43,7.72,2.83,shade),(6.18,.09,7.93,3.02,trim),(6.27,.16,8.10,3.12,stone),(6.43,.12,8.28,3.22,trim)]:
 block(m,0,-1.48,z,w,d,h)
for i in range(37):
 x=-3.78+i*.21
 block(trim,x,-2.965,6.10,.115,.13,.12,.012)
 # alternating egg and dart on frieze
 if i<36:
  oval(trim,x,-2.90,5.96,.058,.055,.13)
  line2(trim,(x+.105,-2.91,5.85),(x+.105,-2.91,6.07),.018)
# Triangular tympanum and sloping cornices.
def triangle(mat,half,base,peak,front,back):
 vs=[(-half,front,base),(half,front,base),(0,front,peak),(-half,back,base),(half,back,base),(0,back,peak)]
 add(mat,vs,[(0,1,2),(5,4,3),(0,3,4,1),(1,4,5,2),(2,5,3,0)])
triangle(shade,3.95,6.55,8.36,-2.92,-.05)
for s in [-1,1]:
 for zz,yy,r in [(0,-3.04,.12),(.14,-3.04,.065),(-.13,-3.02,.05)]:
  line2(trim,(s*4.08,yy,6.55+zz),(0,yy,8.43+zz),r)
 # carved laurel sprays in tympanum
 for j in range(6):
  t=j/9; x=s*(.52+2.62*t); z=6.86+.27*sin(t*pi)-.18*t
  oval(trim,x,-2.99,z,.19,.10,.085)
  oval(stone,x+s*.08,-3.00,z+.11,.12,.08,.075)
 pts=[(s*(.42+2.85*t/20),-3.00,6.78+.23*sin(pi*t/20)) for t in range(21)]
 tube(trim,pts,.035)
# Central heraldic rosette and radiating carved petals
oval(trim,0,-3.02,7.28,.44,.14,.44)
for i in range(12):
 a=2*pi*i/12
 oval(stone,.30*cos(a),-3.15,7.28+.30*sin(a),.105,.07,.105)
oval(brass,0,-3.18,7.28,.13,.08,.13)
# Door casing along back plane. Leaves swung into side pockets, leaving 2m clear.
for s in [-1,1]:
 block(stone,s*1.20,-.16,0,.38,.34,3.23)
 block(trim,s*1.20,-.25,3.04,.49,.45,.18)
 block(brass,s*1.035,-.30,.05,.045,.05,2.93,.009)
block(trim,0,-.22,3.18,2.91,.45,.24)
# Open bronze glazed leaves aligned with side jambs, outside the clear passage.
for s in [-1,1]:
 x=s*1.08
 block(brass,x,-.69,.04,.12,1.05,2.96,.018)
 # exposed face panel and rails on the swung leaf
 block(glass,x,-.69,.46,.14,.83,2.30,.01)
 for z in [.12,.43,1.42,2.75,2.91]:
  block(brass,x,-.69,z,.17,1.07,.07,.012)
 for y in [-1.17,-.21]:
  block(brass,x,y,.10,.17,.07,2.85,.012)
 tube(brass,[(x-s*.12,-1.10,1.12),(x-s*.19,-1.10,1.20),(x-s*.19,-1.10,1.55),(x-s*.12,-1.10,1.63)],.035)
# Wall lanterns with bracket scrolls, tapered glass, and finials.
for s in [-1,1]:
 x=s*1.52; y=-.48
 block(iron,x,-.13,2.05,.22,.20,.78)
 tube(iron,[(x,-.18,2.19),(x,-.42,2.19),(x,-.66,2.32),(x,-.72,2.51)],.048)
 y=-.72
 lathe(brass,x,y,[(2.43,.05),(2.48,.17),(2.53,.19)])
 lathe(lamp,x,y,[(2.53,.14),(2.92,.21)],6)
 for k in range(6):
  a=2*pi*k/6
  line2(iron,(x+.15*cos(a),y+.15*sin(a),2.53),(x+.22*cos(a),y+.22*sin(a),2.94),.018)
 lathe(iron,x,y,[(2.91,.23),(2.96,.26),(3.04,.15),(3.10,.07),(3.16,.03)],24)
 oval(brass,x,y,3.18,.055,.055,.07)
# Seamless fine-grained limestone maps, packed into the exported GLB.
import numpy as np
N=512
rng=np.random.default_rng(42)
u,v=np.meshgrid(np.arange(N,dtype=np.float32)/N,np.arange(N,dtype=np.float32)/N)
field=np.zeros((N,N),dtype=np.float32)
for frequency,amp in [(2,.25),(5,.16),(13,.12),(31,.09),(67,.08),(137,.05)]:
 for k in range(5):
  a=int(rng.integers(-frequency,frequency+1)); b=int(rng.integers(-frequency,frequency+1))
  field+=amp*np.sin(2*pi*(a*u+b*v)+rng.uniform(0,2*pi))/5
field+=rng.normal(0,.035,(N,N)).astype(np.float32)
def image_map(name,rgb,noncolor=False):
 im=bpy.data.images.new(name,width=N,height=N,alpha=True)
 if noncolor: im.colorspace_settings.name='Non-Color'
 rgba=np.ones((N,N,4),dtype=np.float32); rgba[:,:,:3]=np.clip(rgb,0,1)
 im.pixels.foreach_set(rgba.ravel()); im.update(); im.pack()
 return im
dx=(np.roll(field,1,axis=1)-np.roll(field,-1,axis=1))*.55
dy=(np.roll(field,1,axis=0)-np.roll(field,-1,axis=0))*.55
normal=image_map('Limestone micro-normal',np.stack([.5+dx,.5+dy,np.ones_like(dx)],axis=-1),True)
for m in [stone,shade,trim]:
 p=m.node_tree.nodes.get('Principled BSDF')
 col=np.array(p.inputs['Base Color'].default_value[:3],dtype=np.float32)
 # Image pixels are stored in the image color space.
 srgb=np.power(col,1/2.2)
 rgb=srgb[None,None,:]*(1+field[:,:,None]*.21)
 tex=m.node_tree.nodes.new('ShaderNodeTexImage'); tex.image=image_map(m.name+' grain',rgb)
 m.node_tree.links.new(tex.outputs['Color'],p.inputs['Base Color'])
 nt=m.node_tree.nodes.new('ShaderNodeTexImage'); nt.image=normal
 nm=m.node_tree.nodes.new('ShaderNodeNormalMap'); nm.inputs['Strength'].default_value=.45
 m.node_tree.links.new(nt.outputs['Color'],nm.inputs['Color'])
 m.node_tree.links.new(nm.outputs['Normal'],p.inputs['Normal'])
# Construct UVs using dominant face projection in metres.
for mat,(vs,fs) in batches.items():
 mesh=bpy.data.meshes.new(mat.name); mesh.from_pydata(vs,[],fs); mesh.update()
 obj=bpy.data.objects.new('museum_portico_LOD0 '+mat.name,mesh); bpy.context.collection.objects.link(obj); obj.data.materials.append(mat)
 uv=mesh.uv_layers.new(name='UVMap')
 for p in mesh.polygons:
  n=p.normal; axis=max(range(3),key=lambda i:abs(n[i]))
  for li in p.loop_indices:
   v=mesh.vertices[mesh.loops[li].vertex_index].co
   uv.data[li].uv=((v.y if axis==0 else v.x)*.5,(v.y if axis==2 else v.z)*.5)
# Materials receive restrained procedural limestone variation in the preview.
# glTF keeps the PBR material factors.
objs=[o for o in bpy.context.scene.objects if o.type=='MESH']
tris=sum(sum(len(p.vertices)-2 for p in o.data.polygons) for o in objs)
bpy.ops.export_scene.gltf(filepath=str(out/'museum_portico.glb'),export_format='GLB')
collision=[]
for x in [-3.35,-1.85,1.85,3.35]:
 collision.append({'type':'box','center':[x,2.73,2.05],'size':[.83,5.04,.83]})
for x in [-2.55,2.55]:
 collision.append({'type':'box','center':[x,.105,1.48],'size':[2.51,.21,2.22]})
# The central approach stays flush and unobstructed.
meta={'collision':collision,'tris':tris,'lods':1,'pivot':[0,0,0],'bounds':{'min':[-4.15,0,0],'max':[4.15,8.5,3.1]},'footstep':'default','lod_policy':'Godot generated'}
(out/'museum_portico.meta.json').write_text(json.dumps(meta,indent=2))
# Studio render
scene=bpy.context.scene
def track(obj,target):
 obj.rotation_euler=(Vector(target)-obj.location).to_track_quat('-Z','Y').to_euler()
bpy.ops.object.camera_add(location=(10,-19,10))
cam=bpy.context.object; track(cam,(0,-1.3,4.0)); scene.camera=cam; cam.data.type='ORTHO'; cam.data.ortho_scale=12.7
for loc,power,color,size in [((1,-8,13),1700,(1,.83,.62),8),((-7,-3,8),900,(.65,.78,1),6),((5,3,11),1300,(1,.86,.68),5)]:
 bpy.ops.object.light_add(type='AREA',location=loc); l=bpy.context.object; l.data.energy=power; l.data.color=color; l.data.shape='DISK'; l.data.size=size; track(l,(0,-1,4))
scene.render.engine='CYCLES'; scene.cycles.samples=16
scene.cycles.use_denoising=True
scene.world.color=(.22,.22,.22)
scene.render.resolution_x=1100; scene.render.resolution_y=950; scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG'; scene.render.filepath=str(out/'preview.png')
bpy.ops.render.render(write_still=True)
