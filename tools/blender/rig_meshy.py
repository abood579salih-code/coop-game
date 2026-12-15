"""Blender 4.5 LTS: blender -b -P tools/blender/rig_meshy.py
Requires static sources under art/meshy from the Meshy handoff.
"""
from pathlib import Path
from math import radians, sin, cos, tau
import bpy
import numpy as np
from mathutils import Euler, Matrix

root = Path(__file__).resolve().parents[2]
out = root/'game/assets/models/crew'
out.mkdir(parents=True, exist_ok=True)
# Hip spacing, hips, knee, shoulder, elbow, wrist, neck, head pivot, arm boundary.
profiles = {
    'showoff': (.111,.92,.49,(.194,1.391),(.30,1.15),(.402,.937),1.46,1.531,.187),
    'heavy': (.145,.952,.50,(.282,1.513),(.445,1.21),(.551,1.016),1.59,1.654,.298),
    'menace': (.114,.825,.43,(.171,1.282),(.31,1.095),(.417,.926),1.338,1.394,.18),
    'professional': (.117,.932,.493,(.196,1.461),(.323,1.208),(.435,.975),1.535,1.59,.192),
}
sides = [('Right',1),('Left',-1)]


def bind(body, profile):
    leg,hip,knee,shoulder,elbow,wrist,neck,head,cut = profile
    bpy.ops.object.armature_add(enter_editmode=True)
    rig = bpy.context.object
    rig.name = 'CrewRig'
    bones = rig.data.edit_bones
    bones.remove(bones[0])
    def chain(parent, joints):
        for (key,a),(_,b) in zip(joints,joints[1:]):
            joint = bones.new(key)
            joint.head,joint.tail = a,b
            if parent:
                joint.parent = bones[parent]
            parent = key
    spine = hip+.113
    chest = shoulder[1]-.165
    chain(None,[(key,(0,0,z)) for key,z in zip(
        ('Hips','Spine','Chest','Neck','Head',''),(hip,spine,chest,neck,head,head+.20))])
    for side,d in sides:
        chain('Chest',[(side+key,(d*x,y,z)) for key,(x,z),y in [
            ('Shoulder',(.07,shoulder[1]),0),('UpperArm',shoulder,0),
            ('LowerArm',elbow,-.016),('Hand',wrist,.034),('',(wrist[0]+.032,wrist[1]-.13),.055)]])
        chain('Hips',[(side+'UpperLeg',(leg*d,0,hip)),(side+'LowerLeg',(leg*d,.012,knee)),
                      (side+'Foot',(leg*d,0,.102)),('',(leg*d,.135,.042))])
    bpy.ops.object.mode_set(mode='OBJECT')
    mesh = body.data
    coords = np.empty(len(mesh.vertices)*3,dtype=np.float32)
    mesh.vertices.foreach_get('co',coords)
    x,y,z = coords.reshape(-1,3).T
    def ramp(t,span):
        u = np.clip(.5+t/(2*span),0,1)
        return u*u*(3-2*u)
    # First separate limbs at the armpit and crotch, then blend along surface edges.
    weights = {}
    sx,sz = shoulder
    arm = ramp(abs(x)-np.interp(z,[hip-.13,elbow[1]-.06,elbow[1]+.068,sz,sz+.10],
                               [wrist[0]-.113,cut+.036,cut,sx-.023,sx+.015]),.021)
    arm *= ramp(z-wrist[1]+.295,.02)*ramp(sz+.115-z,.04)
    legs = (1-arm)*ramp(hip+.005-z,.104)*ramp(abs(x)+np.maximum(0,hip-z)-.05,.069)
    trunk = 1-arm-legs
    a,b = ramp(z-spine,.09),ramp(z-chest,.094)
    c,e = ramp(z-neck,.035),ramp(z-head,.033)
    weights.update(Hips=trunk*(1-a),Spine=trunk*(a-b),Chest=trunk*b*(1-c),
                   Neck=trunk*c*(1-e),Head=trunk*e)
    for side,d in sides:
        mask = (d*x>0) if d==1 else (x<=0)
        foot = ramp(.14-z,.051)
        shin = ramp(knee-z,.077)
        lower = ramp(elbow[1]-z+.45*(abs(x)-elbow[0]),.104)
        hand = ramp(wrist[1]-z+.32*(abs(x)-wrist[0]),.045)
        for part,v in [('UpperLeg',legs*(1-shin)),('LowerLeg',legs*(shin-foot)),
                       ('Foot',legs*foot),('UpperArm',arm*(1-lower)),
                       ('LowerArm',arm*(lower-hand)),('Hand',arm*hand)]:
            weights[side+part] = mask*v
    W = np.maximum(np.stack(list(weights.values()),axis=1),0)
    edges = np.empty(len(mesh.edges)*2,dtype=np.int32)
    mesh.edges.foreach_get('vertices',edges)
    left,right = edges.reshape(-1,2).T
    # Identical positions across UV splits must deform together.
    _,island = np.unique(coords.reshape(-1,3).round(5),axis=0,return_inverse=True)
    island = island.ravel()
    degree = np.bincount(island)
    src,dst = np.r_[left,right],np.r_[right,left]
    count = np.bincount(src,minlength=len(W)).clip(1)
    for _ in range(6):
        for column in W.T:
            avg = np.bincount(src,weights=column[dst],minlength=len(W))/count
            mixed = .47*column + .53*avg
            column[:] = (np.bincount(island,weights=mixed)/degree)[island]
    W[W<.008] = 0
    W[W<np.sort(W,axis=1)[:,[-4]]] = 0
    assert W.sum(1).min() > 0
    W /= W.sum(1,keepdims=True)
    for name,col in zip(weights,W.T):
        group = body.vertex_groups.new(name=name)
        for index in np.flatnonzero(col):
            group.add([int(index)],float(col[index]),'REPLACE')
    body.parent = rig
    body.modifiers.new('Skin','ARMATURE').object = rig
    return rig


def animate(rig, profile):
    def rotate(name,x=0,y=0,z=0):
        p = rig.pose.bones[name]
        rest = p.bone.matrix_local.to_quaternion()
        q = rest.inverted() @ Euler(tuple(map(radians,(x,y,z)))).to_quaternion() @ rest
        if q.dot(p.rotation_quaternion)<0:
            q.negate()
        p.rotation_quaternion=q
        p.keyframe_insert('rotation_quaternion',frame=frame)
    rig.animation_data_create()
    for clip,length in [('idle',72),('run',16),('jump',24),('high_five',18),('power_up',22)]:
        action = bpy.data.actions.new(clip)
        action.use_fake_user = True
        rig.animation_data.action = action
        for i in range(9):
            frame=1+i*length/8
            beat=sin(tau*i/8)
            peak=sin(tau*i/16)**2
            run=1 if clip=='run' else 0
            jump=peak if clip=='jump' else 0
            five=peak if clip=='high_five' else 0
            surge=peak if clip=='power_up' else 0
            breathe=beat if clip=='idle' else 0
            rotate('Spine',-11*run-8*jump+6*surge-6*five,0,run*beat*7-9*five)
            rotate('Chest',1.6*breathe,0,2*breathe+5*run*beat)
            rotate('Head',-breathe+6*run+10*five+5*surge,0,-3*breathe)
            hips=rig.pose.bones['Hips']
            hips.location=(0,-.042*run*beat**2-.035*surge,0)
            hips.keyframe_insert('location',frame=frame)
            for side,d in sides:
                stride=d*beat*run
                slap=five if d==1 else 0
                rotate(side+'UpperLeg',stride*39+run*12+jump*(38+14*d))
                rotate(side+'LowerLeg',-run*22-33*max(0,-stride)-jump*61)
                rotate(side+'Foot',run*9-12*jump)
                rotate(side+'UpperArm',-stride*42-run*13+slap*137+12*jump-14*surge,
                       d*(9-52*jump-42*surge-9*slap),0)
                rotate(side+'LowerArm',9+run*49+slap*8+surge*24+2*breathe)
                rotate(side+'Hand',-slap*22,0,d*slap*52)
        rig.animation_data.action=None
        for bone in rig.pose.bones:
            bone.matrix_basis.identity()


for name,profile in profiles.items():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps=24
    bpy.ops.import_scene.gltf(filepath=str(root/'art/meshy/static'/(name+'.glb')))
    bpy.context.view_layer.update()
    body, = [o for o in bpy.context.scene.objects if o.type=='MESH']
    body.data.transform(body.matrix_world)
    body.parent=None
    body.matrix_world=Matrix.Identity(4)
    body.name='Hero'
    rig=bind(body,profile)
    animate(rig,profile)
    bpy.context.scene.frame_set(1)
    bpy.ops.export_scene.gltf(filepath=str(out/(name+'.glb')),export_format='GLB',
                              export_image_format='WEBP',export_image_quality=92,
                              export_animation_mode='ACTIONS',export_rest_position_armature=True)
    print('EXPORTED',name)
