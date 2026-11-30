"""Sample and retarget a Meshy RunFast FBX using Blender 5.x.

Usage: blender --background --python build-tools/import_meshy_runfast_blender.py -- RUNFAST.zip
The optional archive is kept outside the repository; only the compact sampled
motion is saved, not duplicate meshes, texture files, or the source armature.
Pack this result with the headless Godot script pack_meshy_runfast.gd.
"""
import bpy
from mathutils import Quaternion, Vector, Matrix
from pathlib import Path
from math import pi, sqrt
import hashlib
import struct
import sys
import zipfile
import tempfile
import json

ROOT = Path(__file__).resolve().parents[1]
TARGET = ROOT / 'assets/characters/eclipse-monk/locomotion/monk_mobility_digits_v2.glb'
OUT = ROOT / 'design/animation-lab/meshy-runfast/retargeted-runfast.json'
# Existing controller expects a 4.4m/s reference gait, then scales animation
# time with speed. The two-step Meshy cycle is adapted to that controller.
FPS = 60
DURATION = 52.0 / FPS
B2G = Quaternion((1, 0, 0), -pi / 2)

def parent_map(nodes):
    return {child: i for i, obj in enumerate(nodes) for child in obj.get('children', [])}

def quat(values):
    return Quaternion((values[3], *values[:3])).normalized()

def packq(q):
    return [round(x, 8) for x in (q.x, q.y, q.z, q.w)]

def packv(v):
    return [round(x, 7) for x in v]

def ease(t):
    t = max(0.0, min(1.0, t))
    return t*t*(3.0-2.0*t)

def target_structure():
    blob = TARGET.read_bytes()
    doc = json.loads(blob[20:20 + struct.unpack_from('<I', blob, 12)[0]])
    nodes = doc['nodes']
    skin = doc['skins'][0]
    members = set(skin['joints'])
    parents = parent_map(nodes)
    result = {}
    def visit(idx):
        n = nodes[idx]
        if idx in members:
            p = parents.get(idx)
            parent = nodes[p]['name'] if p in members else None
            rest_q = quat(n.get('rotation', [0,0,0,1]))
            rest_p = Vector(n.get('translation', [0,0,0]))
            q = result[parent]['q'] @ rest_q if parent else rest_q
            pos = result[parent]['pos'] + result[parent]['q'] @ rest_p if parent else rest_p
            result[n['name']] = dict(parent=parent, local=rest_q, trans=rest_p, q=q, pos=pos)
        for child in n.get('children', []):
            visit(child)
    for idx in doc['scenes'][doc.get('scene',0)]['nodes']:
        visit(idx)
    return result

def source_name(name):
    spine = {'Spine02':'Spine','Spine01':'Spine1','Spine':'Spine2','neck':'Neck','head_end':'HeadTop_End'}
    name = spine.get(name, name)
    if name.endswith(('01','02','03')) and 'Hand' in name:
        name = name[:-2] + name[-1]
    return 'headfront' if name=='headfront' else 'mixamorig:'+name

def next_joint(name):
    chain = {'Spine02':'Spine01','Spine01':'Spine','Spine':'neck','neck':'Head','Head':'head_end'}
    if name in chain:
        return chain[name]
    for side in ('Left','Right'):
        for a,b in [('Shoulder','Arm'),('Arm','ForeArm'),('ForeArm','Hand'),('UpLeg','Leg'),('Leg','Foot'),('Foot','ToeBase')]:
            if name==side+a:
                return side+b
    return None

def run(zip_path):
    dst = target_structure()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    with tempfile.TemporaryDirectory(prefix='nostonline_runfast_') as temp:
        with zipfile.ZipFile(zip_path) as z:
            entry = next(e for e in z.infolist() if e.filename.lower().endswith('.fbx'))
            raw = Path(temp) / Path(entry.filename).name
            raw.write_bytes(z.read(entry))
        source_hash = hashlib.sha256(raw.read_bytes()).hexdigest()
        bpy.ops.import_scene.fbx(filepath=str(raw),use_anim=True)
        arm = next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
        scene = bpy.context.scene
        action = arm.animation_data.action
        start, end = action.frame_range
        src_fps = scene.render.fps / scene.render.fps_base
        assert src_fps == 60.0 and action and end > start

        src_bones = arm.data.bones
        mapped = {name:source_name(name) for name in dst if source_name(name) in src_bones}
        assert len(mapped) == len(dst), (len(mapped),len(dst))
        rest_q = {}
        rest_pos = {}
        for n,s in mapped.items():
            m = arm.matrix_world @ src_bones[s].matrix_local
            rest_q[n] = (B2G @ m.to_quaternion()).normalized()
            rest_pos[n] = B2G @ m.translation

        # Aim the target limb's bind axis along its source counterpart before
        # applying the live source rotation. This compensates their different
        # A-poses and proportions without copying any mesh or scaling any joint.
        correction = {}
        for name in dst:
            child = next_joint(name)
            if child:
                d = (dst[child]['pos'] - dst[name]['pos']).normalized()
                s = (rest_pos[child] - rest_pos[name]).normalized()
                correction[name] = d.rotation_difference(s)
            else:
                correction[name] = Quaternion()

        count = int(round(DURATION*FPS))
        rotations = {name:[] for name in dst}
        hips = []
        # Source fingers and helper bones are intentionally not forced into
        # their separately auto-rigged rest poses. Retarget their joint-local
        # animation deltas (target bind geometry stays intact).
        for i in range(count+1):
            p = i/count
            source_frame = start+(end-start)*p
            frame_int = int(source_frame)
            scene.frame_set(frame_int,subframe=source_frame-frame_int)
            src_pose_q = {}
            src_pose_pos = {}
            for n,s in mapped.items():
                m = arm.matrix_world @ arm.pose.bones[s].matrix
                src_pose_q[n] = (B2G @ m.to_quaternion()).normalized()
                src_pose_pos[n] = B2G @ m.translation
            glob = {}
            for name,b in dst.items():
                parent = b['parent']
                parent_q = glob[parent] if parent else Quaternion()
                if 'Hand' in name and name[-2:].isdigit():
                    # Conjugate source local finger delta into the target bind
                    # frame, preserving the target knuckles and finger lengths.
                    s_parent = src_bones[mapped[name]].parent.name
                    s_parent_n = next(k for k,v in mapped.items() if v==s_parent)
                    source_local = src_pose_q[s_parent_n].inverted() @ src_pose_q[name]
                    source_rest_local = rest_q[s_parent_n].inverted() @ rest_q[name]
                    delta = source_rest_local.inverted() @ source_local
                    align = b['q'].inverted() @ rest_q[name]
                    delta = align @ delta @ align.inverted()
                    # Reject enormous twist introduced by mismatched hand rigs.
                    if delta.angle > pi:delta.negate()
                    delta = Quaternion().slerp(delta,min(1.0,1.4/max(delta.angle,1e-5)))
                    local = b['local'] @ delta
                elif name in ('head_end','headfront'):
                    local = b['local']
                else:
                    desired = (src_pose_q[name] @ rest_q[name].inverted() @ correction[name] @ b['q']).normalized()
                    local = parent_q.inverted() @ desired
                local.normalize()
                if rotations[name] and local.dot(rotations[name][-1]) < 0:local.negate()
                rotations[name].append(local)
                glob[name] = (parent_q @ local).normalized()
            hips.append(dst['Hips']['trans'].y+(src_pose_pos['Hips'].y-rest_pos['Hips'].y)*100)

        # A short seam correction removes drift between first and last poses
        # in the supplied 29-frame source. Keep the rest of its stride intact.
        for name, seq in rotations.items():
            offset = seq[-1].inverted() @ seq[0]
            for i in range(count+1):
                seq[i] = (seq[i] @ Quaternion().slerp(offset,ease((i/count-0.80)/0.20))).normalized()
            seq[-1] = seq[0].copy()

        # Existing boot outsole points in the shared Godot skeleton. Their
        # world height, rather than the knee or ankle, identifies ground contact.
        outsoles = {
            'LeftFoot': Vector((-10.65010,14.98767,-0.53948)),
            'LeftToeBase': Vector((5.57266,12.26986,-4.58462)),
            'RightFoot': Vector((10.92268,14.42154,-0.47623)),
            'RightToeBase': Vector((-6.40153,10.24161,-4.64227)),
        }
        def pose_positions(i, hip_y):
            positions = {}
            orientations = {}
            for name,b in dst.items():
                parent = b['parent']
                if parent:
                    positions[name] = positions[parent] + orientations[parent] @ b['trans']
                    orientations[name] = orientations[parent] @ rotations[name][i]
                else:
                    positions[name] = b['trans'].copy()
                    positions[name].y = hip_y
                    orientations[name] = rotations[name][i]
            return positions,orientations
        raw_ground=[]
        raw_toes=[]
        for i in range(count):
            h=hips[i]+(hips[0]-hips[-1])*ease((i/count-0.80)/0.20)
            hips[i]=h
            pos,rot=pose_positions(i,h)
            raw_ground.append(min((pos[n]+rot[n]@point).y for n,point in outsoles.items()))
            raw_toes.append(min(pos[n].y for n in ('LeftToeBase','RightToeBase')))

        # Meshy’s mocap has a high average shoe clearance. Lower the pelvis
        # on the loaded stride, retain a small ballistic lift only while both
        # feet are naturally airborne, and smooth the correction cyclically.
        desired=[max(0.5,min(12.0,(h-5.5)*0.28)) for h in raw_ground]
        offset=[desired[i]-raw_ground[i] for i in range(count)]
        for i in range(count):
            smoothed = (offset[(i-2)%count]+2*offset[(i-1)%count]+3*offset[i]+2*offset[(i+1)%count]+offset[(i+2)%count])/9
            # Avoid penetrating the floor during stance even after smoothing.
            hips[i]+=max(smoothed,0.4-raw_ground[i])
        hips[-1]=hips[0]

        floor_samples=[]
        toe_samples=[]
        for i in range(count+1):
            pos,rot=pose_positions(i,hips[i])
            floor_samples.append(min((pos[n]+rot[n]@point).y/100 for n,point in outsoles.items()))
            toe_samples.append(min(pos[n].y/100 for n in ('LeftToeBase','RightToeBase')))
        hip_pos=dst['Hips']['trans']
        result={
            'source_filename': raw.name, 'source_sha256':source_hash,
            'source_fps':src_fps,'source_frame_range':[start,end],
            'source_duration_seconds':(end-start)/src_fps,
            'sample_fps':FPS,'duration_seconds':DURATION,
            'horizontal_root_motion':False,
            'retarget':'Blender FBX pose evaluation, bind-axis compensation, unchanged target joint lengths, cyclic closure, boot contact correction',
            'target_rig':str(TARGET.relative_to(ROOT)).replace('\\','/'),
            'rotations':{name:[packq(q) for q in seq] for name,seq in rotations.items()},
            'hips':[[round(hip_pos.x,7),round(y,7),round(hip_pos.z,7)] for y in hips],
            'qa':{'joint_count':len(dst),'samples':count+1,'outsole_min_m':min(floor_samples),'outsole_max_m':max(floor_samples),
                  'toe_min_m':min(toe_samples),'toe_max_m':max(toe_samples),
                  'outsole_contact_samples':sum(x<0.045 for x in floor_samples),'outsole_samples_m':floor_samples}
        }
        OUT.parent.mkdir(parents=True,exist_ok=True)
        OUT.write_text(json.dumps(result,ensure_ascii=False,separators=(',',':')),encoding='utf8')
        print('RUNFAST_RETARGET', json.dumps({k:v for k,v in result.items() if k not in ('rotations','hips')},indent=2))
        print('Saved',OUT,OUT.stat().st_size)

if __name__=='__main__':
    run(Path(sys.argv[sys.argv.index('--')+1]))
