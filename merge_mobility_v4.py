import json, struct, copy
from pathlib import Path
ROOT = Path(__file__).resolve().parent
CHAR = ROOT / 'assets/characters/eclipse-monk'
BASE = CHAR / 'locomotion/monk_mobility.glb'
ARCHIVE = CHAR / 'mobility_v4'
DEST = CHAR / 'locomotion/monk_mobility_v4.glb'

def read_glb(path):
    raw = path.read_bytes()
    assert raw[:4] == b'glTF' and struct.unpack_from('<I',raw,4)[0]==2
    n, = struct.unpack_from('<I',raw,12)
    j=json.loads(raw[20:20+n]); off=20+n
    size,kind=struct.unpack_from('<I4s',raw,off)
    assert kind==b'BIN\0'
    assert len(j['buffers'])==1
    return j, bytearray(raw[off+8:off+8+size])

def write_glb(path,j,b):
    j['buffers'][0]['byteLength']=len(b)
    jb=json.dumps(j,separators=(',',':'),ensure_ascii=True).encode(); jb+=b' '*(-len(jb)%4)
    b+=b'\0'*(-len(b)%4)
    path.write_bytes(struct.pack('<4sII',b'glTF',2,12+8+len(jb)+8+len(b))+struct.pack('<I4s',len(jb),b'JSON')+jb+struct.pack('<I4s',len(b),b'BIN\0')+b)

def merge():
    target,blob=read_glb(BASE)
    by_name={n['name']:i for i,n in enumerate(target['nodes'])}
    for file in sorted(ARCHIVE.glob('monk_*/animation_glb.glb')):
        src,data=read_glb(file); src_anim=copy.deepcopy(src['animations'][0]); name=file.parent.name
        assert len(src['animations'])==1
        for ch in src_anim['channels']:
            node_name=src['nodes'][ch['target']['node']]['name']
            ch['target']['node']=by_name[node_name]
            if node_name=='Hips' and ch['target']['path']=='translation':
                acc=src['accessors'][src_anim['samplers'][ch['sampler']]['output']]
                view=src['bufferViews'][acc['bufferView']]
                assert acc['componentType']==5126 and acc['type']=='VEC3' and 'sparse' not in acc
                start=view.get('byteOffset',0)+acc.get('byteOffset',0); stride=view.get('byteStride',12)
                coords=[struct.unpack_from('<3f',data,start+i*stride) for i in range(acc['count'])]
                rest=target['nodes'][by_name['Hips']].get('translation',coords[0])
                print(name,'pelvis start/end',coords[0],coords[-1])
                for i,(x,y,z) in enumerate(coords):
                    # Anchor horizontal root; preserve localized vertical body articulation.
                    if '_loop' in name and len(coords)>1:
                        y-= (coords[-1][1]-coords[0][1])*i/(len(coords)-1)
                    struct.pack_into('<3f',data,start+i*stride,rest[0],y,rest[2])
                updated=[struct.unpack_from('<3f',data,start+i*stride) for i in range(acc['count'])]
                if 'min' in acc: acc['min']=[min(p[k] for p in updated) for k in range(3)]
                if 'max' in acc: acc['max']=[max(p[k] for p in updated) for k in range(3)]
        mapped_views={}; mapped_accessors={}
        def add_accessor(i):
            if i in mapped_accessors: return mapped_accessors[i]
            acc=copy.deepcopy(src['accessors'][i]); vi=acc['bufferView']
            if vi not in mapped_views:
                view=copy.deepcopy(src['bufferViews'][vi]); start=view.get('byteOffset',0)
                blob.extend(b'\0'*(-len(blob)%4)); view['byteOffset']=len(blob); view['buffer']=0
                blob.extend(data[start:start+view['byteLength']]); mapped_views[vi]=len(target['bufferViews']); target['bufferViews'].append(view)
            acc['bufferView']=mapped_views[vi]; mapped_accessors[i]=len(target['accessors']); target['accessors'].append(acc); return mapped_accessors[i]
        for sampler in src_anim['samplers']:
            sampler['input']=add_accessor(sampler['input']); sampler['output']=add_accessor(sampler['output'])
        src_anim['name']='v4_'+name; target['animations'].append(src_anim)
    assert len(target['animations'])==19, f'Expected 19 clips, found {len(target["animations"])}'
    write_glb(DEST,target,blob)
    print('Wrote',DEST,DEST.stat().st_size,'bytes')
if __name__=='__main__': merge()
