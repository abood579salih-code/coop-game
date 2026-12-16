import bpy, math, random, os, json
from mathutils import Vector
import numpy as np
from math import sin,cos,pi
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
random.seed(18)
OUT=os.path.abspath('game/assets/models/env/collector_statue')
os.makedirs(OUT,exist_ok=True)
def material(n,c,m,r):
    a=bpy.data.materials.new(n); a.diffuse_color=(*c,1); a.use_nodes=True
    p=a.node_tree.nodes.get('Principled BSDF'); p.inputs['Base Color'].default_value=(*c,1); p.inputs['Metallic'].default_value=m; p.inputs['Roughness'].default_value=r
    return a
iv=material('01 • statuary Carrara',(.78,.76,.70),0,.32)
bk=material('02 • Nero marble',(.028,.037,.042),.12,.25)
au=material('03 • chased imperial brass',(.64,.35,.09),.78,.24)
sh=material('04 • recessed bronze',(.12,.065,.025),.72,.38)
mask=material('05 • pale stone mask',(.64,.67,.64),.06,.27)
# Seamless, de-lit marble veining.
N=1024
u,v=np.meshgrid(np.arange(N)/N*2*pi,np.arange(N)/N*2*pi)
warp=np.sin(3*u+2*v)+.48*np.sin(7*u-5*v)+.20*np.sin(17*u+11*v)+.09*np.sin(37*u-23*v)
vein=np.exp(-np.abs(np.sin(3*u+2*v+1.9*warp))*42)
cloud=(np.sin(2*u-3*v)+np.sin(5*u+4*v)+.4*np.sin(19*u-13*v))/2.4
def marble(mat,name,base,amount):
    rgb=np.zeros((N,N,4),dtype=np.float32)
    for i,c in enumerate(base): rgb[:,:,i]=np.clip(c+cloud*.025-vein*amount,0,1)
    rgb[:,:,3]=1
    im=bpy.data.images.new(name,width=N,height=N); im.pixels.foreach_set(rgb.ravel()); im.pack()
    nodes=mat.node_tree.nodes; tex=nodes.new('ShaderNodeTexImage'); tex.image=im
    mat.node_tree.links.new(tex.outputs['Color'],nodes.get('Principled BSDF').inputs['Base Color'])
marble(iv,'Carrara',(.83,.82,.77),.17)
marble(bk,'Nero',(.13,.16,.17),-.16)
def finish(o,mat,smooth=True):
    o.data.materials.clear(); o.data.materials.append(mat)
    if o.type=='MESH':
        for p in o.data.polygons: p.use_smooth=smooth
    return o
def mesh(n,vs,fs,mat,smooth=True):
    d=bpy.data.meshes.new(n); d.from_pydata(vs,[],fs); d.update()
    o=bpy.data.objects.new(n,d); bpy.context.collection.objects.link(o); return finish(o,mat,smooth)
def ball(n,p,s,mat,rot=None):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20,ring_count=12,location=p)
    o=bpy.context.object; o.name=n; o.scale=s
    if rot: o.rotation_euler=rot
    return finish(o,mat)
def box(n,p,s,mat,b=.05):
    bpy.ops.mesh.primitive_cube_add(location=p); o=bpy.context.object; o.name=n; o.scale=[x/2 for x in s]
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    finish(o,mat,False)
    if b:
        m=o.modifiers.new('Honed edges','BEVEL'); m.width=b; m.segments=3
        bpy.context.view_layer.objects.active=o; bpy.ops.object.modifier_apply(modifier=m.name)
        m=o.modifiers.new('Face normals','WEIGHTED_NORMAL'); bpy.ops.object.modifier_apply(modifier=m.name)
    return o
def tube(n,pts,r,mat,cy=False):
    c=bpy.data.curves.new(n,'CURVE'); c.dimensions='3D'; c.resolution_u=10; c.bevel_depth=r; c.bevel_resolution=2
    s=c.splines.new('BEZIER'); s.bezier_points.add(len(pts)-1)
    for q,p in zip(s.bezier_points,pts): q.co=p; q.handle_left_type='AUTO'; q.handle_right_type='AUTO'
    s.use_cyclic_u=cy
    o=bpy.data.objects.new(n,c); bpy.context.collection.objects.link(o); o.data.materials.append(mat)
    bpy.context.view_layer.objects.active=o; o.select_set(True)
    bpy.ops.object.convert(target='MESH'); return bpy.context.object
def ring(n,z,rx,ry,y,r,mat):
    return tube(n,[(rx*cos(a*2*pi/48),y+ry*sin(a*2*pi/48),z) for a in range(48)],r,mat,True)
def loft(n,rows,mat,seg=40,sculpt=0):
    vs=[]; fs=[]
    for z,x,y,rx,ry in rows:
        for j in range(seg):
            a=2*pi*j/seg
            front=max(0,-sin(a))
            # subtle sternum and abdominal channels
            f=1+sculpt*front*(.5*abs(cos(3*a))-.25)
            vs.append((x+rx*cos(a),y+ry*sin(a)*f,z))
    for i in range(len(rows)-1):
        for j in range(seg):
            k=i*seg+j; l=i*seg+(j+1)%seg
            fs.append((k,l,l+seg,k+seg))
    fs.extend([tuple(reversed(range(seg))),tuple((len(rows)-1)*seg+j for j in range(seg))])
    o=mesh(n,vs,fs,mat)
    mod=o.modifiers.new('Carved transitions','SUBSURF'); mod.levels=1
    bpy.context.view_layer.objects.active=o; bpy.ops.object.modifier_apply(modifier=mod.name)
    return o
def limb(n,pts,rs,mat):
    vs=[]; fs=[]; seg=16
    for i,p in enumerate(pts):
        t=Vector(pts[min(i+1,len(pts)-1)])-Vector(pts[max(i-1,0)])
        t.normalize(); a=t.cross(Vector((0,1,0))).normalized(); b=t.cross(a).normalized()
        for j in range(seg):
            v=Vector(p)+rs[i]*(a*cos(j*2*pi/seg)+b*sin(j*2*pi/seg)*.9); vs.append(v[:])
    for i in range(len(pts)-1):
        for j in range(seg):
            k=i*seg+j; l=i*seg+(j+1)%seg; fs.append((k,l,l+seg,k+seg))
    fs.extend([tuple(reversed(range(seg))),tuple((len(pts)-1)*seg+j for j in range(seg))])
    o=mesh(n,vs,fs,mat); mod=o.modifiers.new('Sculpt smoothing','SUBSURF'); mod.levels=2
    bpy.context.view_layer.objects.active=o; bpy.ops.object.modifier_apply(modifier=mod.name)
# Architectural pedestal
for z,w,d,h,mat in [( .13,6,6,.26,bk),(.29,5.85,5.85,.07,au),(.46,5.58,5.58,.27,bk),(.64,5.42,5.42,.08,au),(.96,5.06,5.06,.56,bk),(1.27,5.3,5.3,.12,au),(1.40,5.48,5.48,.18,bk),(1.50,5.32,5.32,.05,bk)]:
    box('Moulded pedestal', (0,0,z),(w,d,h),mat,.055)
for side in (-1,1):
    for x in (-1.92,1.92):
        ball('Pedestal rosette',(x,side*2.55,.96),(.19,.06,.19),au)
        ball('Inset seal',(x,side*2.61,.96),(.085,.045,.085),sh)
box('Inscription surround',(0,-2.56,.96),(3.10,.10,.51),au)
box('Inscription field',(0,-2.625,.96),(2.94,.04,.39),sh,.025)
def lettering(body,z,size):
    c=bpy.data.curves.new('Engraving','FONT'); c.body=body; c.align_x='CENTER'; c.size=size; c.extrude=.001
    o=bpy.data.objects.new('Inscription',c); bpy.context.collection.objects.link(o); o.location=(0,-2.651,z); o.rotation_euler=(pi/2,0,0); c.materials.append(au)
    bpy.context.view_layer.objects.active=o; o.select_set(True); bpy.ops.object.convert(target='MESH')
lettering('THE COLLECTOR',.96,.23)
lettering('SOVEREIGN OF THE MUSEUM',.78,.105)
# Weight-bearing legs and carved sandals
for s in (-1,1):
    x=s*.68; y=-.22 if s==1 else .12
    ball('Sandaled foot',(x,y-.32,1.73),(.37,.72,.23),iv)
    tube('Sandal strap',[(x-.31,y-.42,1.78),(x,y-.48,1.96),(x+.31,y-.42,1.78)],.075,au)
    limb('Calf',[(x,y,1.82),(x,y,2.05),(x+s*.10,y+.12,2.64),(x+s*.08,y+.10,3.15),(x,y,3.48)],[.23,.24,.41,.38,.29],iv)
    ball('Kneecap',(x,y-.23,3.48),(.33,.24,.36),iv)
    limb('Thigh',[(x,y,3.43),(x,y,3.7),(s*.57,.04,4.35),(s*.49,.03,4.91)],[.3,.4,.53,.42],iv)
    ring('Anklet',2.05,.26,.26,y,.045,au).location.x=x
# torso continuous carved silhouette
loft('Torso',[(4.48,0,.06,.62,.42),(4.75,0,.04,.91,.53),(5.02,0,.03,.94,.53),(5.35,0,.02,.78,.44),(5.65,0,.02,.79,.46),(6.03,0,.02,.94,.52),(6.40,0,.02,1.20,.60),(6.78,0,.02,1.38,.61),(7.06,0,.02,1.31,.56),(7.26,0,.02,.91,.44),(7.42,0,.02,.42,.34),(7.68,0,.02,.34,.31)],iv,48,.12)
for s in (-1,1):
    ball('Pectoral relief',(s*.61,-.465,6.78),(.63,.22,.34),iv,(0,s*.13,0))
    for z,w in [(6.28,.31),(5.94,.28),(5.62,.23)]:
        ball('Abdominal plane',(s*w*.75,-.42,z),(w,.15,.19),iv)
    ball('Deltoid',(s*1.26,.0,6.99),(.47,.47,.48),iv)
    limb('Raised upper arm',[(s*1.20,0,6.94),(s*1.51,-.02,7.2),(s*1.85,-.01,7.75),(s*2.02,0,8.10)],[.37,.44,.36,.27],iv)
    limb('Raised forearm',[(s*2.02,0,8.04),(s*2.12,0,8.30),(s*2.20,-.04,8.83),(s*2.20,-.07,9.34)],[.27,.34,.27,.20],iv)
    for z in (8.91,9.03):
        ring('Bracer moulding',z,.25,.23,-.05,.045,au).location.x=s*2.2
    ball('Palm',(s*2.20,-.08,9.48),(.24,.16,.30),iv)
    for f in range(4):
        xx=s*(2.03+f*.115); z=9.64-(abs(f-1)*.055)
        limb('Finger',[(xx,-.08,z),(xx+s*.025,-.10,z+.22),(xx+s*.015,-.14,z+.36),(xx,-.18,z+.38)],[.062,.062,.052,.025],iv)
    limb('Thumb',[(s*2.02,-.09,9.40),(s*1.91,-.13,9.53),(s*1.88,-.18,9.66)],[.09,.08,.04],iv)
# Waist cloth and belt
loft('Hip mantle',[(4.18,0,.06,1.05,.56),(4.31,0,.06,1.03,.57),(4.70,0,.06,.94,.56),(5.04,0,.04,.92,.52)],iv)
loft('Gold girdle',[(4.91,0,.025,.96,.56),(4.96,0,.025,.99,.58),(5.21,0,.025,.91,.54),(5.25,0,.025,.88,.51)],au)
for z,rx,ry in [(4.96,.99,.59),(5.21,.91,.55)]: ring('Belt piping',z,rx,ry,.025,.035,sh)
ball('Belt seal',(0,-.59,5.09),(.30,.10,.24),sh)
ball('Belt cabochon',(0,-.67,5.09),(.18,.07,.17),au)
# Sculpted head and mask
loft('Head',[(7.53,0,0,.25,.27),(7.63,0,-.05,.38,.38),(7.84,0,-.04,.50,.46),(8.13,0,0,.58,.52),(8.43,0,.01,.59,.52),(8.72,0,.03,.55,.48),(8.95,0,.04,.43,.39),(9.10,0,.04,.22,.21)],iv)
for s in (-1,1):
    ball('Ear',(s*.56,.01,8.16),(.14,.15,.27),iv)
    ball('Cheekbone',(s*.34,-.43,8.05),(.25,.18,.20),iv)
ball('Chin',(0,-.43,7.78),(.28,.20,.17),iv)
tube('Mouth', [(-.24,-.51,7.91),(0,-.60,7.89),(.24,-.51,7.91)],.027,sh)
# Mask shaped across face with high swept temples
vs=[]; fs=[]
for i in range(9):
    t=i/8
    for j in range(33):
        x=(j/16-1)*.60; q=abs(x)/.60
        low=8.07+.18*q*q; high=8.48+.20*q*q
        z=low*(1-t)+high*t
        y=-.57*math.sqrt(max(.15,1-(x/.70)**2))-.09-.055*sin(pi*t)
        vs.append((x,y,z))
for i in range(8):
    for j in range(32):
        k=i*33+j; fs.append((k,k+1,k+34,k+33))
mesh('Swept marble mask',vs,fs,mask)
for s in (-1,1):
    ball('Eye recess',(s*.29,-.626,8.31),(.225,.045,.09),sh,(0,s*-.13,0))
    tube('Mask brow',[(s*.04,-.70,8.40),(s*.28,-.66,8.51),(s*.49,-.51,8.52),(s*.59,-.41,8.64)],.044,au)
    tube('Eye rim',[(s*.07,-.70,8.28),(s*.27,-.68,8.21),(s*.48,-.53,8.30)],.028,au)
ball('Mask bridge',(0,-.69,8.23),(.105,.14,.24),mask)
# Imperial crown with chased ribs and jewels
loft('Crown circlet',[(8.78,0,.04,.56,.50),(8.85,0,.04,.64,.55),(9.12,0,.04,.67,.58),(9.19,0,.04,.65,.56)],au)
for z,rx,ry in [(8.84,.65,.56),(9.12,.68,.59)]: ring('Crown bead',z,rx,ry,.04,.045,sh)
for j in range(12):
    a=2*pi*j/12; x=.65*cos(a); y=.04+.56*sin(a)
    ball('Circlet stud',(x,y,8.99),(.085,.085,.085),sh)
    tube('Crown leaf',[(x,y,9.13),(x*1.02,.04+(y-.04)*1.02,9.39),(x*.86,.04+(y-.04)*.86,9.63)],.067,au)
    ball('Pearl finial',(x*.86,.04+(y-.04)*.86,9.64),(.10,.10,.13),au)
for j in range(6):
    a=2*pi*j/6
    tube('Crown arch',[(.57*cos(a),.04+.5*sin(a),9.42),(.42*cos(a),.04+.38*sin(a),9.82),(0,.04,10.03)],.066,au)
ball('Crown orb',(0,.04,10.10),(.16,.16,.18),au)
ball('Crown apex',(0,.04,10.32),(.075,.075,.18),au)
# Wind-swept mantle. Radial pleats broaden towards the scalloped hem.
def cape(u,t):
    w=1.29+1.12*t+.20*sin(pi*t)
    x=u*w + .24*sin(pi*t)*t
    z=7.27-5.35*t + .22*t*t*cos(3*pi*u) - .18*(1-u*u)*(1-t)
    y=.36+.55*(1-u*u)+1.20*t*t
    y+=(.19+.49*t)*sin(5*pi*u+.7*sin(pi*t)+.3*t)*(.72+.28*cos(2*pi*u))
    return (x,y,z)
vs=[]; fs=[]
for i in range(41):
    for j in range(81): vs.append(cape(j/40-1,i/40))
for i in range(40):
    for j in range(80):
        k=i*81+j; fs.append((k,k+1,k+82,k+81))
o=mesh('Deep carved mantle',vs,fs,iv)
m=o.modifiers.new('Stone thickness','SOLIDIFY'); m.thickness=.12
bpy.context.view_layer.objects.active=o; bpy.ops.object.modifier_apply(modifier=m.name)
for u0 in (-1,1):
    tube('Mantle selvedge',[cape(u0,i/20) for i in range(21)],.085,iv)
tube('Mantle hem',[cape(j/40-1,1) for j in range(81)],.095,iv)
# Draped shoulder swags and clasp
for s in (-1,1):
    for k in range(3):
        tube('Shoulder drapery',[(s*.32,-.30,7.40-k*.07),(s*.82,-.52,7.34-k*.10),(s*1.30,-.39,7.27-k*.11),(s*1.57,.02,7.12-k*.10),(s*1.42,.49,6.96-k*.12)],.13-k*.018,iv)
    ball('Mantle brooch',(s*.95,-.52,7.19),(.16,.09,.16),au)
# Pleated ceremonial fall, carved into the front of the girdle.
vs=[]; fs=[]
def fall(u,t):
    return (.40+.19*t + u*(.34+.05*t), -.56-.12*sin(pi*t)-.075*cos(3*pi*u)*(1-.35*t),4.96-1.53*t+.16*t*t*u*u)
for i in range(21):
    for j in range(25): vs.append(fall(j/12-1,i/20))
for i in range(20):
    for j in range(24):
        k=i*25+j; fs.append((k,k+25,k+26,k+1))
o=mesh('Ceremonial pleated fall',vs,fs,iv)
m=o.modifiers.new('Carved edge','SOLIDIFY'); m.thickness=.07
bpy.context.view_layer.objects.active=o; bpy.ops.object.modifier_apply(modifier=m.name)
tube('Fall gold hem',[fall(j/12-1,1) for j in range(25)],.032,au)
# Engraved shoulder clasp petals.
for s in (-1,1):
    for j in range(8):
        a=j*pi/4
        ball('Clasp petal',(s*.95+.105*cos(a),-.604,7.19+.105*sin(a)),(.043,.028,.064),au,(0,-a,0))
# Fuse anatomical relief into a single carved surface.
prefixes=('Torso','Pectoral relief','Abdominal plane','Deltoid','Raised upper arm','Raised forearm','Calf','Kneecap','Thigh','Head','Cheekbone','Chin','Ear')
parts=[o for o in bpy.context.scene.objects if o.type=='MESH' and o.name.startswith(prefixes)]
bpy.ops.object.select_all(action='DESELECT')
for o in parts: o.select_set(True)
bpy.context.view_layer.objects.active=parts[0]
bpy.ops.object.join()
body=bpy.context.object
bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
body.data.remesh_voxel_size=.045
bpy.ops.object.voxel_remesh()
sm=body.modifiers.new('Chisel transitions','SMOOTH'); sm.factor=1.3; sm.iterations=6
bpy.ops.object.modifier_apply(modifier=sm.name)
finish(body,iv)
# Merge to a single mesh with materials and make three levels
bpy.ops.object.select_all(action='DESELECT')
objs=[o for o in bpy.context.scene.objects if o.type=='MESH']
for o in objs: o.select_set(True)
bpy.context.view_layer.objects.active=objs[0]
bpy.ops.object.join()
o=bpy.context.object; o.name='collector_statue_LOD0'
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
# Smart UV provides packed UVs for all carved elements.
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=1.15,island_margin=.002)
bpy.ops.object.mode_set(mode='OBJECT')
def tris(obj):
    obj.data.calc_loop_triangles(); return len(obj.data.loop_triangles)
def decimate(obj,target):
    n=tris(obj)
    if n>target:
        mod=obj.modifiers.new('LOD reduction','DECIMATE'); mod.ratio=target/n
        bpy.context.view_layer.objects.active=obj; bpy.ops.object.modifier_apply(modifier=mod.name)
decimate(o,60000)
lods=[o]
for i,target in []:
    q=o.copy(); q.data=o.data.copy(); bpy.context.collection.objects.link(q); q.name='collector_statue_LOD'+str(i)
    bpy.ops.object.select_all(action='DESELECT'); q.select_set(True); bpy.context.view_layer.objects.active=q
    decimate(q,target); lods.append(q)
counts=[tris(q) for q in lods]
bpy.ops.object.select_all(action='DESELECT')
for q in lods: q.select_set(True)
bpy.context.view_layer.objects.active=o
bpy.ops.export_scene.gltf(filepath=OUT+'/collector_statue.glb',export_format='GLB',use_selection=True,export_yup=True)
collision=[{'type':'box','center':[0,.75,0],'size':[6,1.5,6]}, {'type':'box','center':[0,4.5,0],'size':[3,6,3]}, {'type':'box','center':[0,8.5,0],'size':[2.4,2,2.4]}, {'type':'box','center':[0,10,0],'size':[3,1,3]}, {'type':'box','center':[-2.2,8,0],'size':[.8,4,.8]}, {'type':'box','center':[2.2,8,0],'size':[.8,4,.8]}]
with open(OUT+'/collector_statue.meta.json','w') as f: json.dump(dict(bounds=[6,10.5,6],pivot=[0,0,0],tris=counts[0],lod_tris=counts,lods=1,collision=collision,footstep='default'),f,indent=2)
# Render a separate studio preview without exporting cameras and lights.
for q in lods[1:]: q.hide_render=True
def track(obj,point): obj.rotation_euler=(Vector(point)-obj.location).to_track_quat('-Z','Y').to_euler()
bpy.ops.object.camera_add(location=(13,-23,14)); cam=bpy.context.object; track(cam,(0,0,5.1)); cam.data.type='ORTHO'; cam.data.ortho_scale=14
bpy.context.scene.camera=cam
for pos,power,size,col in [((3,-9,15),2300,8,(1,.86,.70)),((-8,-4,9),1700,7,(.69,.81,1)),((3,6,13),2400,6,(1,.90,.72))]:
    bpy.ops.object.light_add(type='AREA',location=pos); l=bpy.context.object; l.data.energy=power; l.data.shape='DISK'; l.data.size=size; l.data.color=col; track(l,(0,0,5))
sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=8
sc.world.color=(.22,.22,.22); sc.render.resolution_x=720; sc.render.resolution_y=900; sc.render.resolution_percentage=100
sc.render.image_settings.file_format='PNG'; sc.render.filepath=OUT+'/preview.png'
bpy.ops.render.render(write_still=True)
print('STATUE DONE',counts)
