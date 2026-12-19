"""Build with Blender 4.5 -b --factory-startup -P tools/blender/make_guards.py."""
import bpy, json, struct
from pathlib import Path
from math import sin, cos, pi, radians
from mathutils import Vector, Euler
import numpy as np

out = Path(__file__).resolve().parents[2]/'game/assets/models/guards'
out.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
scene.render.fps=30
roles=['patrol','heavy','camera_tech','dog_handler','night_manager']
colors='101629 23355a 405982 7993b1 f6c453 fff0cf e14d43 68edff 14596a 9e592e 513448 331f34 c58b69 804630 edb594 532c25 412135 824465 e9d5ba ff9233 388acc fffeff 053647 61442f 328b84 993d37 b28cff 67364f 362438 254576 d9ac70 070d1b'.split()
im=bpy.data.images.new('Museum enamel',512,512,alpha=False)
pixels=np.ones((512,512,4),dtype=np.float32)
for i,h in enumerate(colors):
    c=np.array(list(bytes.fromhex(h)))/255
    x,y=i%8*64,i//8*128
    pixels[y:y+128,x:x+64,:3]=np.clip(c*np.linspace(.70,1.10,128)[:,None,None],0,1)
im.pixels.foreach_set(pixels.ravel())
im.pack()
mat=bpy.data.materials.new('Minute security')
mat.use_nodes=True
tex=mat.node_tree.nodes.new('ShaderNodeTexImage')
tex.image=im
bs=mat.node_tree.nodes.get('Principled BSDF')
mat.node_tree.links.new(tex.outputs[0],bs.inputs['Base Color'])
bs.inputs['Roughness'].default_value=.61

def loft(b,c,rows,n=8,rot=(0,0,0)):
    offset=len(v)
    center=Vector(rows[len(rows)//2][1:3]+((rows[0][0]+rows[-1][0])/2,))
    r=Euler(tuple(map(radians,rot))).to_matrix()
    for j,(z,x,y,w,d) in enumerate(rows):
        for i in range(n):
            t=(i+.5)*2*pi/n
            p=Vector((x+w*cos(t)/cos(pi/n),y+d*sin(t)/cos(pi/n),z))
            v.append(center+r@(p-center))
            uv.append(((c%8+.5)/8,(c//8+.12+.76*j/(len(rows)-1))/4))
            groups[b].append(len(v)-1)
            if j:
                a=offset+(j-1)*n+i
                h=offset+(j-1)*n+(i+1)%n
                faces.append((a,h,h+n,a+n))
    faces.append(tuple(reversed(range(offset,offset+n))))
    faces.append(tuple(range(len(v)-n,len(v))))

def block(b,c,x,y,z,w,d,h,rot=(0,0,0),n=4):
    loft(b,c,[(z-h,x,y,w,d),(z+h,x,y,w,d)],n,rot)

def gem(b,c,x,y,z,w,d,h,n=8,rot=(0,0,0)):
    loft(b,c,[(z+h*t,x,y,w*k,d*k) for t,k in [(-1,.44),(-.4,.93),(.35,1),(1,.46)]],n,rot)

def dial(b,c,x,y,z,r,depth=.014):
    block(b,c,x,y,z,r,r,depth,(90,0,0),12)

def uniform(k):
    patrol,heavy,tech,dog,boss=[i==k for i in range(5)]
    accent=[20,19,7,24,26][k]
    cloth=[1,0,8,23,16][k]
    skin=[12,13,14,13,12][k]
    hair=[15,31,11,9,18][k]
    w=[.211,.278,.191,.223,.208][k]
    b='Spine'
    loft(b,cloth,[(.91,0,0,.172,.122),(1.08,0,0,.159,.113),(1.30,0,0,w,.15),(1.414,0,0,w,.122),(1.46,0,0,.108,.09)],10)
    block(b,skin,0,0,1.476,.079,.076,.078,n=8)
    loft('Hips',0,[(.853,0,0,.123,.083),(.919,0,0,.183,.111),(.984,0,0,.179,.121)])
    block(b,31,0,0,1,.19,.142,.041,n=8)
    block(b,4,0,.147,1,.044,.01,.026)
    for s,t in [(1,'L'),(-1,'R')]:
        x=.104*s
        leg='Thigh'+t
        loft(leg,1 if patrol else 0,[(.476,x,0,.077,.078),(.523,x,.007,.086,.102),(.565,x,0,.08,.089),(.593,x,.001,.09,.103),(.72,x,0,.093,.111),(.905,x,0,.096,.116),(.95,x,0,.088,.1)])
        loft('Shin'+t,0,[(.171,x,0,.068,.073),(.277,x,0,.074,.078),(.306,x,0,.088,.087),(.335,x,0,.081,.084),(.406,x,-.015,.088,.098),(.51,x,0,.077,.086)])
        block('Shin'+t,31,x,0,.202,.09,.098,.111,n=8)
        loft('Foot'+t,31,[(0,x,.04,.092,.155),(.045,x,.045,.095,.16),(.107,x,.03,.09,.134),(.16,x,0,.082,.095)])
        block('Foot'+t,2,x,.044,.028,.095,.16,.014,n=8)
        for j in range(3):
            block('Shin'+t,2,x,.098,.15+.027*j,.044,.008,.006,(0,8*(-1)**j,0))
        block('Shin'+t,accent if heavy else 2,x,0,.263,.092,.101,.009,n=8)
        if not boss:
            block(leg,2 if heavy else cloth,s*.185,0,.727,.031,.086,.083)
            block(leg,accent,s*.191,0,.784,.03,.087,.01)
        if heavy or dog:
            gem('Shin'+t,2 if heavy else 23,x,.082,.474,.085,.044,.1,6)
        else:
            block(leg,accent,s*.193,0,.72,.008,.015,.178)
        u='Upper'+t
        f='Fore'+t
        a=.247*s
        width=.105 if heavy else .076
        loft(u,cloth,[(1.086,.303*s,0,width*.78,width*.87),(1.315,a,0,width,width*1.13),(1.40,a,0,width*.8,width*.87)])
        loft(f,skin if dog else cloth,[(.841,.351*s,.05,.054,.055),(1.012,.327*s,.015,width*.86,width*.9),(1.119,.301*s,0,.067,.072)])
        block(f,accent,.345*s,.042,.896,.065,.065,.017,n=8)
        block(f,31,.35*s,.049,.856,.063,.061,.025,n=8)
        palm='Hand'+t
        gem(palm,5 if boss else 0,.356*s,.064,.771,.061,.064,.079,6)
        block(palm,5 if boss else 0,.312*s,.11,.793,.023,.023,.044,(20,0,0),6)
        for j in range(4):
            block(palm,5 if boss else 1,s*(.32+.024*j),.083,.735+.006*abs(j-1),.011,.045,.034,(14,0,0))
        block(palm,4 if boss else 2,.36*s,.123,.793,.038,.008,.017)
        if not heavy:
            block(u,accent,.27*s,0,1.243,.079,.088,.014,n=8)
            block(b,4 if boss else 2,.188*s,0,1.417,.089,.094,.017,(0,9*s,0))
        block(b,accent,.065*s,.139,1.355,.027,.014,.107,(0,34*s,0))
    # Uniform hardware and individual body silhouettes
    block(b,4,-.117,.151,1.286,.031,.01,.031,(0,45,0))
    if patrol:
        block(b,0,0,.151,1.218,.194,.02,.022,(0,-38,0))
        for s in [-1,1]:
            block(b,2,s*.134,.127,1.05,.049,.032,.057)
        block(b,0,.151,.129,1.337,.043,.033,.063)
        block(b,31,.168,.14,1.435,.006,.007,.058)
        for z in [1.32,1.34,1.36]: block(b,3,.15,.165,z,.029,.004,.004)
    if heavy:
        for s,t in [(1,'L'),(-1,'R')]:
            gem('Upper'+t,2,s*.296,0,1.372,.138,.163,.123)
            block('Upper'+t,19,s*.307,0,1.335,.132,.166,.022,n=8)
            block('Fore'+t,2,s*.33,.03,.99,.098,.106,.086,n=8)
        for j in range(3):
            block(b,2 if j==2 else 1,0,.128,1.114+j*.102,.179+j*.025,.057,.045,n=8)
        for s in (-1,1): block(b,19,.055*s,.19,1.32,.065,.009,.016,(0,21*s,0))
        block(b,0,0,0,1.444,.235,.176,.06,n=8)
        for s in [-1,1]:
            for j in range(3):
                block(b,3,s*.13,.189,1.198-j*.022,.038,.006,.004)
    if tech:
        block(b,0,0,-.168,1.25,.211,.12,.229)
        for x in [-.18,.18]:
            block(b,2,x,-.184,1.51,.018,.02,.192)
            block(b,7,x,-.184,1.695,.019,.021,.025)
        block(b,31,0,.153,1.208,.139,.03,.091)
        block(b,7,0,.186,1.207,.112,.007,.067)
        for i in range(3): block(b,22,-.045,.196,1.23-i*.02,.043,.004,.004)
        block(b,8,0,0,1.43,.212,.155,.055,n=8)
    if dog:
        gem(b,30,0,0,1.417,.254,.178,.091,10)
        block(b,9,0,.159,1.22,.183,.022,.03,(0,37,0))
        block('Hips',9,-.201,.105,.916,.092,.07,.114)
        block('Hips',30,-.201,.178,.962,.092,.015,.041)
        for i in range(16):
            t=i*pi/8
            block('Hips',24,.205+.058*cos(t),.134,.87+.116*sin(t),.012,.012,.026,(0,-i*22.5,0))
        for x in [-.031,.031]: dial(b,5,x,.196,1.19,.021)
        block(b,5,0,.197,1.19,.036,.014,.012)
    if boss:
        loft('Hips',16,[(.441,0,-.068,.245,.163),(.94,0,0,.178,.117)],10)
        for s in [-1,1]:
            block(b,17,s*.086,.141,1.302,.046,.021,.156,(0,26*s,0))
            for z in [1.06,1.13,1.2]: dial(b,4,s*.052,.155,z,.012,.006)
        for s in [-1,1]:
            block('Hips',17,s*.158,.063,.688,.056,.031,.244,(0,-s*9,0))
        block(b,5,0,.153,1.369,.028,.01,.079)
        block(b,26,0,.172,1.397,.054,.019,.024)
        block(b,4,.16,.141,1.14,.014,.012,.161,(0,18,0))
        for x in [.11,.14,.17]: block(b,4,x,.167,.993,.009,.011,.042)

    h='Head'
    loft(h,skin,[(1.49,0,.046,.06,.072),(1.54,0,.028,.109,.109),(1.633,0,.011,.126,.128),(1.73,0,0,.119,.111),(1.766,0,0,.075,.075)],10)
    for s in [-1,1]:
        gem(h,skin,.121*s,0,1.598,.024,.031,.042,6)
        if not (tech or heavy):
            block(h,5,.048*s,.133,1.628,.027,.009,.012,(0,6*s,0))
            block(h,31,.042*s,.144,1.628,.01,.004,.013)
            block(h,hair,.048*s,.139,1.658,.039,.009,.009,(0,-14*s,0))
    gem(h,skin,0,.138,1.596,.019,.02,.027,6)
    block(h,11,0,.139,1.548,.037,.005,.005,(0,7,0))
    if patrol:
        for s in [-1,1]: block(h,15,s*.028,.15,1.568,.032,.01,.011,(0,13*s,0))
        block(h,0,0,0,1.705,.145,.147,.029,n=10)
        block(h,31,0,.123,1.69,.131,.089,.01,(6,0,0),8)
        loft(h,1,[(1.705,0,0,.146,.144),(1.773,0,.022,.178,.165),(1.795,0,.022,.156,.155)],10)
        block(h,4,0,.181,1.753,.029,.01,.029,(0,45,0))
        block(h,20,0,.154,1.709,.112,.014,.009)
    if heavy:
        gem(h,1,0,0,1.672,.169,.172,.153,10)
        block(h,31,0,.122,1.655,.158,.079,.052,n=8)
        block(h,19,0,.202,1.651,.111,.008,.015)
        block(h,2,0,.103,1.554,.148,.078,.051,n=8)
        for x in [-.05,-.025,0,.025,.05]: block(h,31,x,.185,1.554,.006,.005,.031)
        block(h,19,0,0,1.81,.035,.102,.012)
    if tech:
        gem(h,11,0,-.05,1.671,.141,.136,.137,10)
        gem(h,11,-.081,-.119,1.8,.094,.106,.09)
        block(h,31,0,.136,1.644,.149,.044,.044)
        for s in [-1,1]:
            block(h,7,s*.143,.005,1.622,.035,.064,.07,n=8)
            dial(h,2,.061*s,.182,1.643,.057)
            dial(h,7,.061*s,.2,1.643,.041)
            dial(h,22,.061*s,.217,1.643,.027)
            dial(h,5,.061*s+.009,.233,1.655,.009)
    if dog:
        for s in [-1,1]:
            block(h,15,.071*s,.122,1.59,.017,.007,.004,(0,-16*s,0))
        gem(h,9,0,-.027,1.712,.145,.141,.114)
        block(h,24,0,.005,1.695,.145,.151,.021,n=10)
        for s in [-1,1]:
            gem(h,9,s*.12,-.053,1.588,.05,.082,.113,6)
        gem(h,9,0,-.16,1.55,.116,.114,.158)
        block(h,24,0,0,1.492,.152,.149,.047,n=8)
        block(h,24,-.149,-.092,1.42,.055,.049,.146,(0,30,0))
        for j in range(3):
            gem(h,9,-.146,.012,1.53-.061*j,.04,.04,.061,6)
        block(h,24,-.146,.012,1.39,.034,.039,.018,n=6)
    if boss:
        gem(h,18,0,-.053,1.685,.145,.146,.127,10)
        gem(h,18,.027,.047,1.752,.137,.113,.084,8,(0,19,0))
        for s in [-1,1]:
            block(h,18,s*.105,.031,1.658,.021,.051,.052)
            block(h,4,s*.051,.148,1.61,.041,.008,.005)
        for s in [-1,1]:
            for x in [-.041,.041]:
                block(h,4,s*.051+x,.148,1.626,.005,.008,.02)
            block(h,4,s*.051,.148,1.644,.041,.008,.004)
        block(h,4,0,.15,1.625,.016,.006,.005)
        block(h,18,0,.127,1.513,.036,.022,.032,(0,45,0))

joints={'Hips':(None,(0,0,.92)),'Spine':('Hips',(0,0,1.02)),'Head':('Spine',(0,0,1.461))}
for s,t in [(1,'L'),(-1,'R')]:
    for bone,parent,x,y,z in [('Upper','Spine',.242,0,1.363),('Fore','Upper'+t,.3,0,1.1),('Hand','Fore'+t,.35,.05,.84),('Thigh','Hips',.104,0,.92),('Shin','Thigh'+t,.104,0,.51),('Foot','Shin'+t,.104,0,.12)]:
        joints[bone+t]=(parent,(s*x,y,z))
rig=bpy.data.objects.new('GuardRig',bpy.data.armatures.new('Museum'))
scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active=rig
rig.select_set(True)
bpy.ops.object.mode_set(mode='EDIT')
for name,(parent,pos) in joints.items():
    bone=rig.data.edit_bones.new(name)
    bone.head=pos
    bone.tail=Vector(pos)+Vector((0,0,.1))
    if parent: bone.parent=rig.data.edit_bones[parent]
bpy.ops.object.mode_set(mode='OBJECT')
def animate(k):
    rig.animation_data_clear()
    for action in list(bpy.data.actions): bpy.data.actions.remove(action)
    for p in rig.pose.bones: p.matrix_basis.identity()
    rig.animation_data_create()
    for clip,length in [('idle',60),('walk',30),('run',18),('alert',24),('search',72),('stunned',36),('knocked_out',36)]:
        ad=rig.animation_data
        ad.action=bpy.data.actions.new(clip)
        for i in range(13):
            t=i/12
            wave=sin(2*pi*t)
            pulse=sin(pi*t)
            angles={'Head':(0,5*wave,0),'Spine':(-1.4*wave,0,0)}
            drop=0
            if clip=='idle':
                angles.update([{'UpperL':(4,0,-5),'ForeL':(24,0,0),'Head':(1,-9+wave*6,0)},
                               {'UpperR':(8,0,9),'UpperL':(8,0,-9),'Spine':(-4-wave,0,0)},
                               {'UpperR':(18,0,6),'ForeR':(80,0,-18),'Head':(-8,12*wave,4)},
                               {'UpperL':(8,0,-10),'ForeL':(30,0,0),'Head':(6,-12+6*wave,0)},
                               {'UpperR':(-19,0,1),'UpperL':(-19,0,-1),'Head':(6,8*wave,0)}][k])
            if clip in ('walk','run'):
                running=clip=='run'
                angles['Spine']=(-12 if running else -4,5*wave,0)
                for d,tag in [(1,'L'),(-1,'R')]:
                    a=(39 if running else 23)*wave*d
                    angles['Thigh'+tag]=(a,0,0)
                    angles['Shin'+tag]=(-(56 if running else 28)*max(0,-d*cos(t*2*pi)),0,0)
                    angles['Upper'+tag]=(-a,0,0)
                    angles['Fore'+tag]=(54 if running else 16,0,0)
            if clip=='alert':
                angles.update(Head=(8*pulse,25*pulse,0),UpperL=(29*pulse,0,-24*pulse),ForeL=(105*pulse,0,0))
            if clip=='search':
                angles.update(Head=(-6,38*wave,0),Spine=(-9,15*wave,0),UpperR=(53,0,9),ForeR=(57,0,0))
            if clip=='stunned':
                angles.update(Head=(12,0,22*wave),Spine=(6*wave,0,-12*wave),UpperR=(31,0,32),UpperL=(31,0,-32))
            if clip=='knocked_out':
                f=min(1,t*1.5)
                angles={'Hips':(90*f,0,0),'UpperR':(0,0,35*f),'UpperL':(0,0,-35*f)}
                drop=-.71*(1-cos(f*pi/2))
            for p in rig.pose.bones:
                p.rotation_mode='XYZ'
                p.rotation_euler=tuple(map(radians,angles.get(p.name,(0,0,0))))
                frame=1+round(length*t)
                p.keyframe_insert('rotation_euler',frame=frame)
                if p.name=='Hips':
                    p.location=(0,drop,0)
                    p.keyframe_insert('location',frame=frame)
        track=ad.nla_tracks.new()
        track.name=clip
        track.strips.new(clip,1,ad.action)
        ad.action=None
    scene.frame_set(1)
    
models=[]
for k,role in enumerate(roles):
    v,uv,faces,groups=[],[],[],{name:[] for name in joints}
    uniform(k)
    animate(k)
    me=bpy.data.meshes.new(role)
    me.from_pydata(v,[],faces)
    me.update()
    layer=me.uv_layers.new()
    for loop in me.loops: layer.data[loop.index].uv=uv[loop.vertex_index]
    me.materials.append(mat)
    obj=bpy.data.objects.new(role,me)
    scene.collection.objects.link(obj)
    obj.parent=rig
    for name,indices in groups.items(): obj.vertex_groups.new(name=name).add(indices,1,'REPLACE')
    obj.modifiers.new('Skin','ARMATURE').object=rig
    models.append(obj)
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    rig.select_set(True)
    print(role,sum(len(f)-2 for f in faces))
    bpy.ops.export_scene.gltf(filepath=str(out/(role+'.glb')),use_selection=True,export_animation_mode='NLA_TRACKS',export_yup=True)
    for tr in rig.animation_data.nla_tracks: tr.mute=tr.name!='idle'
    scene.frame_set(8)
    bpy.context.view_layer.update()
    evaluated=obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    posed=bpy.data.meshes.new_from_object(evaluated)
    obj.modifiers.clear()
    obj.parent=None
    obj.data=posed

# Strip geometry and copy only the animation data and joint hierarchy.
raw=(out/'patrol.glb').read_bytes()
size=struct.unpack_from('<I',raw,12)[0]
doc=json.loads(raw[20:20+size])
src=raw[28+size:]
blob=bytearray()
for key in ['meshes','materials','images','textures','samplers']: doc.pop(key,None)
for node in doc['nodes']:
    node.pop('mesh',None)
    node.pop('skin',None)
ids={doc['skins'][0]['inverseBindMatrices']}
for a in doc['animations']:
    for s in a['samplers']: ids.update([s['input'],s['output']])
idx={old:i for i,old in enumerate(sorted(ids))}
doc['skins'][0]['inverseBindMatrices']=idx[doc['skins'][0]['inverseBindMatrices']]
for a in doc['animations']:
    for s in a['samplers']:
        for key in ['input','output']: s[key]=idx[s[key]]
doc['accessors']=[doc['accessors'][i] for i in sorted(ids)]
views=[]
for acc in doc['accessors']:
    view=doc['bufferViews'][acc['bufferView']].copy()
    start=view.get('byteOffset',0)
    view['byteOffset']=len(blob)
    blob.extend(src[start:start+view['byteLength']])
    acc['bufferView']=len(views)
    views.append(view)
doc['bufferViews']=views
doc['buffers']=[{'byteLength':len(blob)}]
js=json.dumps(doc,separators=(',',':')).encode()
js+=b' '*(-len(js)%4)
(out/'guards_anims.glb').write_bytes(struct.pack('<4sIII4s',b'glTF',2,28+len(js)+len(blob),len(js),b'JSON')+js+struct.pack('<I4s',len(blob),b'BIN\0')+blob)

for i,obj in enumerate(models):
    obj.modifiers.clear()
    obj.parent=None
    obj.location.x=(2-i)*.956
    obj.rotation_euler.z=radians((i-2)*-7)
bpy.ops.mesh.primitive_plane_add(size=200)
ground=bpy.context.object
ground.location.z=-.003
floor=bpy.data.materials.new("Ground")
floor.diffuse_color=(.035,.061,.119,1)
ground.data.materials.append(floor)
scene.world=bpy.data.worlds.new('Studio')
scene.world.color=(.085,.115,.206)
def aim(obj,p):
    obj.rotation_euler=(Vector(p)-obj.location).to_track_quat('-Z','Y').to_euler()
for pos,power,tint in [((3,4,5),540,(1,.87,.73)),((-4,3,3),380,(.61,.78,1)),((0,-2,4),820,(.54,.78,1))]:
    bpy.ops.object.light_add(type='AREA',location=pos)
    lamp=bpy.context.object
    lamp.data.energy=power
    lamp.data.color=tint
    lamp.data.size=4
    aim(lamp,(0,0,.95))
bpy.ops.object.camera_add(location=(0,8,1.52))
cam=bpy.context.object
scene.camera=cam
cam.data.type='ORTHO'
cam.data.ortho_scale=4.94
aim(cam,(0,0,.94))
scene.render.engine='CYCLES'
scene.cycles.samples=12
scene.render.dither_intensity=0
scene.render.resolution_x=scene.render.resolution_y=1024
scene.render.resolution_percentage=100
scene.render.image_settings.color_mode='RGB'
scene.render.filepath=str(out/'preview.png')
bpy.ops.render.render(write_still=True)

