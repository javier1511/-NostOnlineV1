"""Retarget the Running.zip locomotion pack into the existing Monk 54-bone rig.
Blender --background --python build-tools/import_meshy_mobility_blender.py -- <Running.zip>
Only motion is extracted. The FBX entries are streamed into a temporary folder;
mesh and texture duplicates are never imported to the game. Original archive
remains unmodified. Curated locomotion segments retain the original 60fps timing.
"""
from pathlib import Path
from math import atan2, cos, sin, pi, radians, sqrt
import hashlib
import json
import shutil
import sys
import tempfile
import zipfile
import bpy
from mathutils import Quaternion, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from import_meshy_runfast_blender import ROOT, TARGET, B2G, target_structure, source_name, next_joint, packq, packv, ease
from import_meshy_combos_blender import OUTSOLE, pose_world, sole_positions

OUT = ROOT / 'design/animation-lab/meshy-mobility-v9'
FPS = 60
SUFFIXES = {'_RunFast.zip':'runfast', '_Run.zip':'run', '_Stage_Walk.zip':'walk', '_Sprint.zip':'sprint', '_Skill_1_monje_de_luna_2.zip':'luna', '_Detenerse.zip':'stop', '_Planear.zip':'glide'}
DUPLICATES = {'runfast': ROOT / 'design/animation-lab/meshy-runfast/retargeted-runfast.json', 'luna': ROOT / 'design/animation-lab/monje-luna-skill/monje_luna_2.json'}
# Exclude staged entry/exit turns, the acrobatic interludes of Sprint, and
# the ground launch in Planear. The exact useful cycle is selected by pose
# closeness within these source-frame windows, rather than blindly looping a take.
WINDOWS = {'walk': [(35, 275)], 'run': [(1, 135)], 'sprint': [(1, 90), (190, 470), (730, 990)], 'glide': [(125, 425)]}
PERIODS = {'walk': (50, 94), 'run': (30, 60), 'sprint': (26, 65), 'glide': (75, 190)}
WEIGHTS = {'Head': .45, 'LeftHand': .8, 'RightHand': .8, 'LeftFoot': 1.4, 'RightFoot': 1.4, 'LeftToeBase': 1.1, 'RightToeBase': 1.1, 'LeftLeg': .6, 'RightLeg': .6, 'LeftForeArm': .45, 'RightForeArm': .45}

def flatten(v):
    return Vector((v.x, 0, v.z))

def angle_to_side(side):
    return atan2(-side.z, side.x)

def mean(values):
    return sum(values) / len(values)

def choose_segment(clip_id, start, poses, pos, rotate):
    if clip_id == 'stop':
        # Keep the final braking steps, crouch, and controlled return upright.
        return 120 - start, 205 - start, 0.0
    canonical = []
    headings = []
    for frame in pos:
        source_hip = frame['Hips']
        linear_side = flatten(frame['LeftUpLeg'] - frame['RightUpLeg']).normalized()
        corrected_side = rotate @ linear_side
        headings.append(corrected_side.x)
        canonical.append({n: rotate @ (frame[n] - source_hip) for n in WEIGHTS})
    best = None
    for lo, hi in WINDOWS[clip_id]:
        lo = max(0, lo - start); hi = min(len(pos) - 1, hi - start)
        for a in range(lo, hi):
            for d in range(PERIODS[clip_id][0], PERIODS[clip_id][1] + 1):
                b = a + d
                if b > hi: break
                interval = canonical[a:b+1:3]
                # Exclude changes of heading, including side steps or spins.
                if min(headings[a:b+1:3]) < .86: continue
                # A real walk/run cycle must contain both support feet and clear
                # stride oscillation; prevent accidentally selecting idle sections.
                if clip_id != 'glide':
                    stride = [p['LeftToeBase'].z - p['RightToeBase'].z for p in interval]
                    if min(stride) > -.22 or max(stride) < .22: continue
                if clip_id == 'sprint':
                    lean = mean([p['Head'].z for p in interval])
                    if lean < .16: continue
                if clip_id == 'glide':
                    # Stable wings: hands should remain separated, crouch maintained.
                    if mean([(p['LeftHand'] - p['RightHand']).length for p in interval]) < .80: continue
                err = sum(WEIGHTS[n] * (canonical[b][n] - canonical[a][n]).length_squared for n in WEIGHTS)
                av = min(a+2, b); bv = max(a, b-2)
                err += 1.8 * sum(WEIGHTS[n] * ((canonical[av][n] - canonical[a][n]) - (canonical[b][n] - canonical[bv][n])).length_squared for n in WEIGHTS)
                err += 3.0 * (pos[b]['Hips'].y - pos[a]['Hips'].y)**2
                # Prefer long enough sustained glides, and avoid tiny cycles or
                # choosing a two-step gait followed by an unrelated third step.
                if clip_id == 'glide': err += .0005 * (PERIODS[clip_id][1] - d)
                if best is None or err < best[0]: best = (err,a,b)
    if best is None: raise RuntimeError(f'No usable cycle in {clip_id} source')
    return best[1],best[2],best[0]

def finger_pose(name, rest, clip):
    side = -1 if name.startswith('Left') else 1
    segment = int(name[-2:]) - 1
    strength = {'walk': .30, 'run': .57, 'sprint': .75, 'glide': .16, 'stop': .43}[clip]
    angles = (22,28,18) if 'Thumb' in name else (62,78,44)
    return (rest @ Quaternion((0,0,1),radians(angles[segment]*strength*side))).normalized()

def source_pose(arm, mapped, rest=False):
    q,p={},{}
    for name, source in mapped.items():
        m = arm.matrix_world @ (arm.data.bones[source].matrix_local if rest else arm.pose.bones[source].matrix)
        q[name]=(B2G @ m.to_quaternion()).normalized()
        p[name]=B2G @ m.translation
    return q,p

def process(clip_id, raw, digest):
    dst=target_structure()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(raw),use_anim=True)
    arm=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
    # Source mesh unnecessary for pose sampling, and makes 1045-frame Sprint expensive.
    for o in list(bpy.context.scene.objects):
        if o.type=='MESH': bpy.data.objects.remove(o,do_unlink=True)
    scene=bpy.context.scene
    action=arm.animation_data.action
    start,end=map(round,action.frame_range)
    assert scene.render.fps/scene.render.fps_base==FPS
    mapped={n:n if n in arm.data.bones else source_name(n) for n in dst if n in arm.data.bones or source_name(n) in arm.data.bones}
    assert len(mapped)==24 and len(dst)==54,(len(mapped),len(dst))
    rest_q,rest_p=source_pose(arm,mapped,True)
    all_q,all_p=[],[]
    for fr in range(start,end+1):
        scene.frame_set(fr)
        q,p=source_pose(arm,mapped)
        all_q.append(q);all_p.append(p)
    ref = {'run':50,'walk':100,'sprint':300,'stop':130,'glide':200}[clip_id]-start
    side=sum((flatten(all_p[i]['LeftUpLeg']-all_p[i]['RightUpLeg']).normalized() for i in range(max(0,ref-12),min(len(all_p),ref+13))),Vector()).normalized()
    heading=angle_to_side(side)
    align=Quaternion((0,1,0),-heading)
    a,b,seam_cost=choose_segment(clip_id,start,all_q,all_p,align)
    print('SELECT',clip_id,'frames',a+start,b+start,'seconds',(b-a)/FPS,'heading',heading*180/pi,'seam cost',seam_cost,flush=True)
    all_q=all_q[a:b+1];all_p=all_p[a:b+1];count=len(all_q)-1
    looped=clip_id!='stop'
    correction={}
    for name,rec in dst.items():
        child=next_joint(name)
        if name in mapped and child in mapped:
            d=(dst[child]['pos']-rec['pos']).normalized()
            s=(rest_p[child]-rest_p[name]).normalized()
            correction[name]=d.rotation_difference(s)
        elif name in mapped and (name.endswith('ToeBase') or name.endswith('Hand')):
            # Align terminal axes to the actual helper endpoint, even when the
            # source skinless export bakes a posed first frame as rest bones.
            end_bone=next(iter(arm.data.bones[mapped[name]].children),None)
            if end_bone is not None:
                src_end=B2G @ (arm.matrix_world @ end_bone.matrix_local).translation
                d=(rec['q'] @ Vector((0,1,0))).normalized()
                s=(src_end-rest_p[name]).normalized()
                correction[name]=d.rotation_difference(s)
            else:correction[name]=Quaternion()
        else:correction[name]=Quaternion()
    rotations={name:[] for name in dst};hips=[]
    hp=dst['Hips']['trans']
    for index,(q,p) in enumerate(zip(all_q,all_p)):
        phase=index/count
        full={};art={}
        for name,rec in dst.items():
            parent_q=full[rec['parent']] if rec['parent'] else Quaternion()
            if name in ('head_end','headfront'):
                local=rec['local']
            elif name not in mapped:
                local=finger_pose(name,rec['local'],clip_id)
            else:
                desired=align @ q[name] @ rest_q[name].inverted() @ correction[name] @ rec['q']
                # Hips are the sole skeleton root. The controller owns global
                # heading/travel and glide height; preserve source tilt and lean.
                local=parent_q.inverted() @ desired
            # Art-direction pass after Gemini visual review. Apply small
            # world-axis corrections at upper-body pivots *only*; retain the
            # exact authored source leg trajectories and ground support.
            adjust = Quaternion()
            if name == 'Spine02':
                if clip_id == 'run':
                    adjust = Quaternion((1,0,0), radians(10.0 + 1.5*cos(2*pi*phase)))
                elif clip_id == 'sprint':
                    adjust = Quaternion((1,0,0), radians(8.0 + cos(2*pi*phase)))
                elif clip_id == 'stop':
                    # Counterweight on the actual authored braking/crouch,
                    # easing back to the source's final recovery posture.
                    brake = ease(phase/.22) * (1.0-ease((phase-.55)/.45))
                    adjust = Quaternion((1,0,0), radians(-21.0*brake))
                elif clip_id == 'glide':
                    # Sustained asymmetric bank about travel direction and
                    # gentle cyclic drift (not a rigid horizontal T-pose).
                    adjust = Quaternion((0,0,1), radians(5.0+2.5*sin(2*pi*phase))) @ Quaternion((1,0,0),radians(5.0+2.0*cos(2*pi*phase)))
            elif name in ('LeftArm','RightArm') and clip_id == 'glide':
                sign=1.0 if name=='LeftArm' else -1.0
                bias=-6.0 if sign>0 else 10.0
                adjust=Quaternion((0,1,0),radians(bias+3.0*sin(2*pi*phase+sign*.7))) @ Quaternion((0,0,1),radians(sign*(4.0+3.0*cos(2*pi*phase+sign))))
            elif name == 'Head' and clip_id in ('run','sprint','glide'):
                # Preserve sightline rather than forcing the chin into chest.
                adjust = Quaternion((1,0,0), radians(-3.0 if clip_id!='sprint' else -2.0))
            inherited=art[rec['parent']] if rec['parent'] else Quaternion()
            art[name]=(adjust @ inherited).normalized()
            if name in mapped and name not in ('head_end','headfront'):
                local=(parent_q.inverted() @ art[name] @ desired).normalized()
            else:
                local=local.normalized()
            if rotations[name] and local.dot(rotations[name][-1])<0:local.negate()
            rotations[name].append(local)
            full[name]=(parent_q @ local).normalized()
        hip=hp.copy()
        hip.y+=(p['Hips'].y-rest_p['Hips'].y)*100
        hips.append(hip)
    if looped:
        # Smooth closing correction throughout the final quarter. The source
        # segment selector minimizes the correction before this adjustment.
        for seq in rotations.values():
            offset=seq[-1].inverted() @ seq[0]
            for i in range(count+1):seq[i]=(seq[i] @ Quaternion().slerp(offset,ease((i/count-.72)/.28))).normalized()
            seq[-1]=seq[0].copy()
        dy=hips[0].y-hips[-1].y
        for i,hip in enumerate(hips):hip.y+=dy*ease((i/count-.72)/.28)
        hips[-1]=hips[0].copy()
    # Solve the real game's boot contact and preserve modest flight phases of
    # a run. Stage Walk and brake stay grounded; glide intentionally does not.
    if clip_id!='glide':
        raw_floor=[]
        for i,hip in enumerate(hips):
            pos,ori=pose_world(dst,rotations,i,hip)
            raw_floor.append(min(v.y for v in sole_positions(pos,ori).values()))
        src_floor=[min(p['LeftToeBase'].y,p['RightToeBase'].y) for p in all_p]
        src_base=sorted(src_floor)[round(count*.15)]
        if clip_id=='walk': desired=[.45+min(1.1,max(0,(h-src_base-.016)*28)) for h in src_floor]
        elif clip_id=='stop': desired=[.65+min(8.0,max(0,(h-src_base-.04)*40)) for h in src_floor]
        else: desired=[.65+min(11.0,max(0,(h-src_base-.035)*70)) for h in src_floor]
        if looped: desired[-1]=desired[0]
        offsets=[y-r for y,r in zip(desired,raw_floor)]
        for i,hip in enumerate(hips):
            idx=[(i+d)%count if looped else min(count,max(0,i+d)) for d in (-2,-1,0,1,2)]
            smoothed=sum(offsets[j]*w for j,w in zip(idx,(1,2,3,2,1)))/9
            hip.y+=max(smoothed,.4-raw_floor[i])
        if looped:hips[-1]=hips[0].copy()
    else:
        # Aerial vertical movement is handled by arena physics; no artificial
        # planted feet and no large elevation change hidden inside the rig.
        center=mean([h.y for h in hips[:-1]])
        for h in hips:h.y=hp.y+max(-3.5,min(3.5,(h.y-center)*.24))
        hips[-1]=hips[0].copy()
    floors=[];head_lean=[];stride_speeds=[];feet=[]
    for i,hip in enumerate(hips):
        pos,ori=pose_world(dst,rotations,i,hip)
        soles=sole_positions(pos,ori)
        floors.append(min(v.y for v in soles.values())/100)
        head_lean.append((pos['Head']-pos['Hips']).z/100)
        feet.append(soles)
    for i in range(1,count):
        foot=min(feet[i],key=lambda n:feet[i][n].y)
        if feet[i][foot].y<4.5 and feet[i-1][foot].y<4.5:
            rate=(feet[i-1][foot].z-feet[i+1][foot].z)*FPS/200
            if rate>.25:stride_speeds.append(rate)
    speed=mean(stride_speeds) if stride_speeds else 0.0
    if clip_id=='glide':speed=0.0
    assert clip_id=='glide' or min(floors)>=.0035,min(floors)
    max_seam=max((seq[0].rotation_difference(seq[-1]).angle if hasattr(seq[0],'rotation_difference') else 2*__import__('math').acos(min(1,abs(seq[0].dot(seq[-1]))))) for seq in rotations.values()) if looped else 0.0
    result={'id':clip_id,'source_filename':raw.name,'source_sha256':digest,'source_fps':FPS,'source_frame_range':[start,end],'selected_source_frame_range':[a+start,b+start], 'source_duration_seconds':(end-start)/FPS,'sample_fps':FPS,'duration_seconds':count/FPS,'looped':looped,'horizontal_root_motion':False,'heading_correction_deg':-heading*180/pi,'nominal_stride_mps':speed,'retarget':'Blender source pose sampling, curated movement section, heading normalization, target joint lengths preserved, authored finger curl, Gemini-directed upper-body art-direction, cyclic closure for loops, contact correction only for ground movements','target_rig':str(TARGET.relative_to(ROOT)).replace('\\','/'),'rotations':{n:[packq(q) for q in seq] for n,seq in rotations.items()},'hips':[packv(h) for h in hips],'qa':{'source_joints':len(arm.data.bones),'mapped_joints':len(mapped),'target_joints':len(dst),'samples':count+1,'outsole_min_m':min(floors),'outsole_max_m':max(floors),'grounded_frames':sum(h<.045 for h in floors),'outsole_samples_m':floors,'head_forward_m_mean':mean(head_lean),'root_horizontal_m':0.0,'seam_cost':seam_cost,'seam_rad':max_seam}}
    OUT.mkdir(parents=True,exist_ok=True)
    (OUT/(clip_id+'.json')).write_text(json.dumps(result,ensure_ascii=False,separators=(',',':')),encoding='utf8')
    print('MOBILITY_RETARGET_OK',clip_id,'selected',result['selected_source_frame_range'],'duration',result['duration_seconds'],'stride',speed,'QA',json.dumps({k:v for k,v in result['qa'].items() if k!='outsole_samples_m'}),flush=True)
    return {k:v for k,v in result.items() if k not in ('rotations','hips')}

def main(archive):
    records=[]
    source_hash=hashlib.file_digest(archive.open('rb'),'sha256').hexdigest()
    with tempfile.TemporaryDirectory(prefix='nost_meshy_mobility_') as temp,zipfile.ZipFile(archive) as outer:
        for entry in outer.infolist():
            clip_id=next((id for suffix,id in SUFFIXES.items() if entry.filename.endswith(suffix)),None)
            if clip_id is None:continue
            with outer.open(entry) as src,tempfile.TemporaryFile() as f:
                shutil.copyfileobj(src,f);f.seek(0)
                with zipfile.ZipFile(f) as inner:
                    fbx=[i for i in inner.infolist() if i.filename.lower().endswith('.fbx')]
                    assert len(fbx)==1
                    raw=Path(temp)/Path(fbx[0].filename).name
                    with inner.open(fbx[0]) as s,raw.open('wb') as d:shutil.copyfileobj(s,d)
            digest=hashlib.file_digest(raw.open('rb'),'sha256').hexdigest()
            if clip_id in DUPLICATES:
                existing=json.loads(DUPLICATES[clip_id].read_text(encoding='utf8'))
                assert existing['source_sha256']==digest
                records.append({'id':clip_id,'archive_entry':entry.filename,'source_sha256':digest,'reused':str(DUPLICATES[clip_id].relative_to(ROOT)).replace('\\','/'),'source_duration_seconds':existing['source_duration_seconds'],'duration_seconds':existing['duration_seconds']})
                print('EXACT_DUPLICATE_REUSED',clip_id,digest,flush=True)
            else:
                result=process(clip_id,raw,digest);result['archive_entry']=entry.filename;records.append(result)
    OUT.mkdir(parents=True,exist_ok=True)
    (OUT/'source-manifest.json').write_text(json.dumps({'archive':archive.name,'archive_sha256':source_hash,'clips':records},ensure_ascii=False,indent=2),encoding='utf8')
    assert len(records)==7
    print('MOBILITY_IMPORT_COMPLETE', len(records),flush=True)

if __name__=='__main__':
    main(Path(sys.argv[sys.argv.index('--')+1]).resolve())
