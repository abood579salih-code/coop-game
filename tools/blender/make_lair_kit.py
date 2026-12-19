import bpy, math, os
from mathutils import Vector
from math import sin,cos,pi
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
OUT=os.path.abspath("game/assets/models/lair_kit")
os.makedirs(OUT,exist_ok=True)
def rgb(h):
    a=[int(h[i:i+2],16)/255 for i in (0,2,4)]
    return tuple(x/12.92 if x<0.04045 else ((x+0.055)/1.055)**2.4 for x in a)+(1,)
N=rgb("0f1a3a"); P=rgb("243456"); G=rgb("f5b800"); D=rgb("755128"); R=rgb("e63946"); H=rgb("ff7981"); B=rgb("101629"); C=rgb("65d8de")
mat=bpy.data.materials.new("Lair enamel | vertex palette")
mat.use_nodes=True
nodes=mat.node_tree.nodes
v=nodes.new("ShaderNodeVertexColor"); v.layer_name="Palette"
bs=nodes.get("Principled BSDF")
mat.node_tree.links.new(v.outputs["Alpha"],bs.inputs["Alpha"])
mat.node_tree.links.new(v.outputs["Color"],bs.inputs["Base Color"])
bs.inputs["Roughness"].default_value=.38
bs.inputs["Metallic"].default_value=.28
class Mesh:
    def __init__(self): self.v=[]; self.f=[]; self.c=[]
    def add(self,vs,fs,c):
        k=len(self.v); self.v.extend(vs)
        self.f.extend([tuple(k+i for i in f) for f in fs]); self.c.extend([c]*len(fs))
    def box(self,p,s,c):
        x,y,z=p; a,b,d=[t/2 for t in s]
        self.add([(x+i*a,y+j*b,z+k*d) for i,j,k in [(-1,-1,-1),(1,-1,-1),(1,1,-1),(-1,1,-1),(-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)]],[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],c)
    def ring(self,p,ro,ri,depth,c,n=16,axis='y'):
        x,y,z=p
        def pt(r,t,d):
            return (x+r*cos(t),y+d,z+r*sin(t)) if axis=='y' else (x+r*cos(t),y+r*sin(t),z+d)
        vs=[pt(r,2*pi*i/n,d) for d,r in [(-depth/2,ro),(-depth/2,ri),(depth/2,ro),(depth/2,ri)] for i in range(n)]
        fs=[]
        for i in range(n):
            j=(i+1)%n
            fs.extend([(i,j,n+j,n+i),(2*n+j,2*n+i,3*n+i,3*n+j),(j,i,2*n+i,2*n+j),(n+i,n+j,3*n+j,3*n+i)])
        self.add(vs,fs,c)
    def finish(self,name):
        me=bpy.data.meshes.new(name); me.from_pydata(self.v,[],self.f); me.update()
        attr=me.color_attributes.new(name="Palette",type='FLOAT_COLOR',domain='CORNER')
        for poly,col in zip(me.polygons,self.c):
            for idx in poly.loop_indices: attr.data[idx].color=col
        ob=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(ob); ob.data.materials.append(mat)
        return ob
def box(p,s,c): m.box(p,s,c)
def col(p,s):
    q=Mesh(); q.box(p,s,(0,0,0,0)); q.finish(name+'_'+str(len(bpy.context.scene.objects))+'-col')
def panel(x,z,w,h):
    box((x,0,z),(w,.22,h),N)
    for y in [-.125,.125]:
        box((x,y,z),(max(.02,w-.12),.035,max(.02,h-.14)),P)
        for zz in [z-h/2+.045,z+h/2-.045]:
            box((x,y*1.2,zz),(w,.035,.045),G)
def finish():
    mat.blend_method = "BLEND" if name in ("power_pedestal","display_jar") else "CLIP"
    m.finish(name)
    bpy.ops.object.select_all(action='DESELECT')
    for ob in bpy.context.scene.objects: ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT,name+'.glb'),export_format='GLB',use_selection=True,export_yup=True)
    for ob in list(bpy.context.scene.objects): bpy.data.objects.remove(ob,do_unlink=True)
def start(n):
    global name,m
    name=n; m=Mesh()
def walltrim():
    for y in [-.17,.17]:
        for z in [.15,3.85]: box((1,y,z),(2,.06,.13),G)
def decor(x,z,w,h):
    for y in [-.16,.16]:
        box((x,y,z),(w,.025,h),P)
        box((x,y*1.15,z-h/2),(w,.03,.035),D)
start('floor_2x2')
box((1,1,-.10),(2,2,.2),N)
box((1,1,.005),(1.85,1.85,.02),P)
for x in [.08,1.92]: box((x,1,.025),(.035,2,.035),G)
for y in [.08,1.92]: box((1,y,.025),(2,.035,.035),G)
m.ring((1,1,.025),.32,.28,.015,D,8,'z')
col((1,1,-.1),(2,2,.2)); finish()
start('wall_2m')
panel(1,2,2,4); walltrim()
for z in [1.1,2.85]: decor(1,z,1.55,1.15)
for x in [.12,1.88]: box((x,0,2),(.10,.34,4),D)
col((1,0,2),(2,.25,4)); finish()
for name0,lo,hi,left,right in [('wall_2m_window',1.25,2.85,.28,1.72),('wall_2m_vent',2.0,2.4,.8,1.2),('doorway_2m',0,2.65,.5,1.5)]:
    start(name0)
    parts=[(left/2,2,left,4),((right+2)/2,2,2-right,4)]
    if lo>0: parts.append(((left+right)/2,lo/2,right-left,lo))
    parts.append(((left+right)/2,(hi+4)/2,right-left,4-hi))
    for x,z,w,h in parts:
        panel(x,z,w,h); col((x,0,z),(w,.22,h))
    for y in [-.17,.17]:
        for x in [left,right]: box((x,y,(lo+hi)/2),(.055,.05,hi-lo),G)
        for z in [lo,hi]:
            if z>0: box(((left+right)/2,y,z),(right-left,.05,.055),G)
    if name0=='wall_2m_vent':
        for x in [.72,1.28]: box((x,-.16,2.2),(.07,.04,.13),R)
    finish()
start('corner')
box((.13,.13,2),(.26,.26,4),N)
box((1,.10,2),(2,.2,4),N); box((.1,1,2),(.2,2,4),N)
for z in [.15,3.85]:
    box((1,.10,z),(2,.26,.13),G); box((.1,1,z),(.26,2,.13),G)
col((1,.1,2),(2,.2,4)); col((.1,1.1,2),(.2,1.8,4)); finish()
start('stairs_2m')
for i in range(8):
    h=(i+1)*.25
    box((1,(i+.5)*.25,h/2),(2,.25,h),N)
    box((1,(i+.5)*.25,h+.012),(1.92,.23,.025),P)
    box((1,i*.25+.025,h+.025),(1.9,.045,.025),G)
    col((1,(i+.5)*.25,h/2),(2,.25,h))
finish()
start('vault_door')
m.ring((2,0,2),2,1.76,.42,G,24)
m.ring((2,0,2),1.75,1.58,.32,D,24)
m.ring((2,0,2),1.58,.02,.24,N,24)
for i in range(12):
    a=2*pi*i/12
    box((2+1.86*cos(a),-.24,2+1.86*sin(a)),(.12,.08,.12),R)
wheel=Mesh()
wheel.ring((0,0,0),.68,.54,.12,G,12)
wheel.ring((0,0,0),.19,.02,.18,R,12)
for i in range(4):
    a=i*pi/2
    wheel.box((.37*cos(a),0,.37*sin(a)),(.13,.10,.13),G)
w=wheel.finish('Rotating wheel'); w.location=(2,-.27,2)
col((2,0,2),(4,.3,4)); finish()
start('power_pedestal')
box((1,1,.12),(1.35,1.35,.24),N)
box((1,1,.26),(1.20,1.20,.08),G)
m.ring((1,1,.42),.48,.32,.23,P,12,'z')
m.ring((1,1,1.05),.22,.02,1.0,R,10,'z')
glass=Mesh(); glass.ring((1,1,1.05),.37,.33,1.15,C[:3]+(.31,),12,'z')
glass.finish('Glass canister')
m.ring((1,1,1.65),.42,.05,.12,G,12,'z')
col((1,1,.85),(1.35,1.35,1.7)); finish()
start('laser_emitter')
box((1,1,.10),(.95,.95,.2),N)
m.ring((1,1,.29),.4,.27,.18,G,12,'z')
box((1,1,.52),(.55,.55,.42),P)
m.ring((1,.70,.55),.22,.12,.13,G,12)
m.ring((1,.67,.55),.12,.01,.08,R,12)
col((1,1,.32),(.95,.95,.64)); finish()
start('villain_tv_screen')
box((1,0,1.1),(1.9,.22,1.15),G)
box((1,-.13,1.1),(1.78,.10,1.02),B)
box((1,-.19,1.1),(1.62,.03,.86),N)
m.ring((1,-.22,1.13),.30,.23,.035,R,8)
m.ring((1,-.24,1.13),.13,.01,.035,G,8)
for x in [.30,.43,.56]: box((x,-.22,.72),(.07,.03,.035),H)
col((1,0,1.1),(1.9,.22,1.15)); finish()
start('crate')
box((1,1,.5),(1,1,1),N)
for z in [.09,.91]:
    box((1,1,z),(1.08,1.08,.12),D)
for x in [.52,1.48]:
    for y in [.52,1.48]: box((x,y,.5),(.11,.11,.92),G)
box((1,.49,.5),(.26,.07,.22),R)
col((1,1,.5),(1.08,1.08,1)); finish()
start('display_jar')
m.ring((1,1,.12),.48,.02,.24,N,12,'z')
m.ring((1,1,.25),.44,.32,.08,G,12,'z')
m.ring((1,1,.65),.20,.03,.65,R,8,'z')
m.ring((1,1,1.04),.40,.02,.12,G,12,'z')
m.ring((1,1,.65),.37,.34,.75,C[:3]+(.31,),12,'z')
col((1,1,.55),(.95,.95,1.1)); finish()


# Assemble a contact sheet from the exported assets, omitting collision geometry.
assets=['floor_2x2','wall_2m','wall_2m_window','wall_2m_vent','doorway_2m','corner','stairs_2m','vault_door','power_pedestal','laser_emitter','villain_tv_screen','crate','display_jar']
for idx,asset in enumerate(assets):
    bpy.ops.import_scene.gltf(filepath=os.path.join(OUT,asset+'.glb'))
    for ob in list(bpy.context.selected_objects):
        if ob.type=='MESH' and '-col' in ob.name:
            bpy.data.objects.remove(ob,do_unlink=True)
        elif ob.parent is None:
            ob.location.x+=(idx%4)*5.5
            ob.location.y+=(3-idx//4)*4.8
camdata=bpy.data.cameras.new('Preview'); cam=bpy.data.objects.new('Preview',camdata)
bpy.context.collection.objects.link(cam)
target=Vector((9,8,1.2)); cam.location=target+Vector((13,-21,19))
cam.rotation_euler=(target-cam.location).to_track_quat('-Z','Y').to_euler()
camdata.type='ORTHO'; camdata.ortho_scale=29
scene=bpy.context.scene; scene.camera=cam; scene.render.engine='BLENDER_WORKBENCH'
scene.display.shading.color_type='VERTEX'
scene.display.shading.light='STUDIO'
scene.display.shading.show_cavity=True
scene.display.shading.cavity_type='BOTH'
scene.display.shading.background_type='WORLD'
scene.world.color=(.055,.065,.09)
scene.render.resolution_x=1600; scene.render.resolution_y=1200; scene.render.resolution_percentage=75
scene.render.image_settings.file_format='PNG'
scene.render.image_settings.color_mode='RGB'
scene.render.image_settings.compression=95
scene.render.filepath=os.path.join(OUT,'preview.png')
bpy.ops.render.render(write_still=True)

