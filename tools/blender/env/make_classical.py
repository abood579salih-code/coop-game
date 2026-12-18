"""Blender 4.5 -b -P tools/blender/env/make_classical.py -- column_4m"""
import sys
import json
import struct
from pathlib import Path
import bpy

sys.path.insert(0,str(Path(__file__).resolve().parent))
bpy.ops.wm.read_factory_settings(use_empty=True)
from env_publish import finish,white,gold,publish
from ionic import column

kind=sys.argv[-1]
stone=finish('Limestone',(.75,.648,.49),0,.74)


def split_column():
    # Keep the shaft and crown individually addressable within each LOD.
    path=Path(__file__).resolve().parents[3]/'game/assets/models/env'/kind/(kind+'.glb')
    raw=path.read_bytes()
    end=20+struct.unpack_from('<I',raw,12)[0]
    doc=json.loads(raw[20:end])
    for node in list(doc['nodes']):
        if 'mesh' not in node:
            continue
        mesh=doc['meshes'][node['mesh']]
        groups={'base':[],'shaft':[],'capital':[]}
        for p in mesh['primitives']:
            label=doc['materials'][p['material']]['name']
            groups[label.split('_')[0]].append(p)
        assert all(groups.values())
        mesh['primitives']=groups.pop('base')
        for part,primitives in groups.items():
            label=node['name']+'_'+part
            node.setdefault('children',[]).append(len(doc['nodes']))
            doc['nodes'].append(dict(name=label,mesh=len(doc['meshes'])))
            doc['meshes'].append(dict(name=label,primitives=primitives))
    data=json.dumps(doc,separators=(',',':')).encode()
    data+=b' '*(-len(data)%4)
    path.write_bytes(raw[:8]+struct.pack('<II',20+len(data)+len(raw)-end,len(data))+b'JSON'+data+raw[end:])


if kind in ('column_4m','column_6m'):
    height=int(kind[7])
    column(0,0,stone,white,gold)
    palette={}
    for ob in bpy.context.scene.objects:
        anchor=ob
        section='shaft' if 'shaft' in ob.name else 'base' if 'plinth' in ob.name or 'base mouldings' in ob.name else 'capital'
        mat=ob.data.materials[0]
        key=section+'_'+mat.name
        if key not in palette:
            palette[key]=mat.copy()
            palette[key].name=key
        ob.data.materials[0]=palette[key]
        for v in ob.data.vertices:
            if section=='shaft':
                v.co.z=.43+(v.co.z-.43)*(height-.94)/3.76
            elif section=='capital':
                v.co.z+=height-4.7
    boxes=[dict(type='box',center=[0,height/2,0],size=[.94,height,.94],rotY=0)]
    publish(kind,anchor,boxes,8000,(0,0,height/2),(height*.59,-height*1.94,height*.76),levels=2)
    split_column()
else:
    from surrounds import build
    anchor=build(kind,stone,white,gold)
    height={'pilaster':4,'arch_surround':4.5,'door_casing':3.55}[kind]
    publish(kind,anchor,[],8000,(0,0,height/2),(2.4,-height*1.98,height*.73),levels=2)
