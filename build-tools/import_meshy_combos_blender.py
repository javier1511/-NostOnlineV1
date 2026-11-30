"""Retarget the two user-supplied Meshy combat clips, with no duplicated mesh.

Blender --background --python build-tools/import_meshy_combos_blender.py -- <zip directory>
The source is a 28-joint Meshy rig. Output is the existing game's 54-joint rig,
including art-directed finger poses because the supplied rig has no fingers.
This stores the original full one-shot frame ranges at 60 samples/s.
"""
import bpy
from mathutils import Quaternion, Vector
from pathlib import Path
from math import atan2, pi, radians
import sys
import hashlib
import tempfile
import zipfile
import json

sys.path.insert(0, str(Path(__file__).resolve().parent))
from import_meshy_runfast_blender import ROOT, TARGET, B2G, target_structure, next_joint, packq, packv, ease

FPS = 60.0
OUT = ROOT / 'design/animation-lab/meshy-combos'
OUTSOLE = {
    'LeftFoot': Vector((-10.65010, 14.98767, -0.53948)),
    'LeftToeBase': Vector((5.57266, 12.26986, -4.58462)),
    'RightFoot': Vector((10.92268, 14.42154, -0.47623)),
    'RightToeBase': Vector((-6.40153, 10.24161, -4.64227)),
}
SOURCES = {'combo_1_2': '_Combo_1_2.zip', 'pata_combo_matrix': '_Pata_combo_matrix.zip'}
# Native game-model frame strips and movement maxima reviewed by the artist.
# These mark visual effect beats in the supplied one-shot fantasy animations.
VISUAL_BEATS = {'combo_1_2': [14, 35, 54, 90, 122], 'pata_combo_matrix': [26, 60, 104]}


def pose_world(dst, rotations, i, hip):
    positions = {}
    orientations = {}
    for name, record in dst.items():
        parent = record['parent']
        if parent:
            positions[name] = positions[parent] + orientations[parent] @ record['trans']
            orientations[name] = orientations[parent] @ rotations[name][i]
        else:
            positions[name] = hip.copy()
            orientations[name] = rotations[name][i]
    return positions, orientations


def sole_positions(positions, orientations):
    return {name: positions[name] + orientations[name] @ point for name, point in OUTSOLE.items()}


def digit_pose(name, rest, phase, clip):
    # Matches the bend-axis convention of the project's hand_expression.gd.
    # The real visible monk is skinned to these fingers, not the old morph.
    # A gentle closure ramp keeps guard entry and recovery natural.
    segment = int(name[-2:]) - 1
    side_sign = -1 if name.startswith('Left') else 1
    envelope = ease(min(phase / .10, (1 - phase) / .14))
    amount = (.74 + .26 * envelope) if clip == 'combo_1_2' else (.48 + .08 * envelope)
    is_thumb = 'Thumb' in name
    if clip == 'combo_1_2':
        angles = (29, 35, 22) if is_thumb else (66, 82, 48)
    else:
        angles = (22, 27, 19) if is_thumb else (52, 67, 38)
    if 'Pinky' in name:
        amount *= 1.08
    return (rest @ Quaternion((0, 0, 1), radians(angles[segment] * amount * side_sign))).normalized()


def clamp_horizontal(v, maximum):
    v.y = 0
    if v.length > maximum:
        v *= maximum / v.length
    return v


def run(clip_id, archive):
    dst = target_structure()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    with tempfile.TemporaryDirectory(prefix='nostonline_meshy_combos_') as temp:
        with zipfile.ZipFile(archive) as z:
            entry = next(e for e in z.infolist() if e.filename.lower().endswith('.fbx'))
            raw = Path(temp) / Path(entry.filename).name
            raw.write_bytes(z.read(entry))
        digest = hashlib.sha256(raw.read_bytes()).hexdigest()
        bpy.ops.import_scene.fbx(filepath=str(raw), use_anim=True)
        arm = next(o for o in bpy.context.scene.objects if o.type == 'ARMATURE')
        scene = bpy.context.scene
        action = arm.animation_data.action
        start, end = action.frame_range
        fps = scene.render.fps / scene.render.fps_base
        assert fps == FPS and end > start
        count = round(end - start)

        mapped = {name: name for name in dst if name in arm.data.bones}
        assert len(mapped) == 24 and len(dst) == 54, (len(mapped), len(dst))
        rest_q, rest_pos = {}, {}
        for name in mapped:
            m = arm.matrix_world @ arm.data.bones[name].matrix_local
            rest_q[name] = (B2G @ m.to_quaternion()).normalized()
            rest_pos[name] = B2G @ m.translation
        correction = {}
        for name, rec in dst.items():
            child = next_joint(name)
            if child in mapped and name in mapped:
                d = (dst[child]['pos'] - rec['pos']).normalized()
                s = (rest_pos[child] - rest_pos[name]).normalized()
                correction[name] = d.rotation_difference(s)
            else:
                correction[name] = Quaternion()

        # Evaluate the exact input frame sequence before normalizing heading.
        poses, locations = [], []
        for i in range(count + 1):
            scene.frame_set(int(start) + i)
            q, p = {}, {}
            for name in mapped:
                m = arm.matrix_world @ arm.pose.bones[name].matrix
                q[name] = (B2G @ m.to_quaternion()).normalized()
                p[name] = B2G @ m.translation
            poses.append(q)
            locations.append(p)

        # Normalize the source's authored camera orientation into local game
        # forward. The original turn choreography is otherwise unchanged.
        net = locations[-1]['Hips'] - locations[0]['Hips']
        net.y = 0
        if net.length > .85:
            yaw = atan2(net.x, net.z)
        else:
            side = locations[0]['LeftUpLeg'] - locations[0]['RightUpLeg']
            yaw = atan2(-side.z, side.x)
        align_heading = Quaternion((0, 1, 0), -yaw)

        rotations = {name: [] for name in dst}
        hips = []
        source_toe_height = []
        for i, (q, p) in enumerate(zip(poses, locations)):
            phase = i / count
            full = {}
            for name, record in dst.items():
                parent = record['parent']
                parent_q = full[parent] if parent else Quaternion()
                if name in ('head_end', 'headfront'):
                    local = record['local']
                elif name not in mapped:
                    assert 'Hand' in name and name[-2:].isdigit(), name
                    local = digit_pose(name, record['local'], phase, clip_id)
                else:
                    desired = align_heading @ q[name] @ rest_q[name].inverted() @ correction[name] @ record['q']
                    local = parent_q.inverted() @ desired
                local = local.normalized()
                if rotations[name] and local.dot(rotations[name][-1]) < 0:
                    local.negate()
                rotations[name].append(local)
                full[name] = (parent_q @ local).normalized()

            hip = dst['Hips']['trans'].copy()
            hip.y += (p['Hips'].y - rest_pos['Hips'].y) * 100
            # Remove the source's net travel; preserve the smaller local body
            # shifts needed for natural pose balance. The game owns collision
            # and displacement, and both ends return to the original position.
            straight = locations[0]['Hips'].lerp(locations[-1]['Hips'], phase)
            residual = align_heading @ (p['Hips'] - straight)
            residual = clamp_horizontal(residual * 100, 18.0)
            envelope = ease(min(phase / .08, (1 - phase) / .10))
            hips.append(hip + residual * envelope)
            source_toe_height.append(min(p['LeftToeBase'].y, p['RightToeBase'].y))

        # The input itself places the toes higher than its bind pose. Estimate
        # stance height from its actual grounded frames, while preserving real
        # airborne arcs. Solve contact on the *target boots*, not ankle bones.
        base_toe = sorted(source_toe_height)[round(count * .15)]
        source_clearance = [max(0., h - base_toe) for h in source_toe_height]
        desired_floors = [0.65 + min(41., max(0., h - .085) * 97.) for h in source_clearance]
        offsets = []
        for i, hip in enumerate(hips):
            pos, ori = pose_world(dst, rotations, i, hip)
            ground = min(v.y for v in sole_positions(pos, ori).values())
            offsets.append(desired_floors[i] - ground)

        for i, hip in enumerate(hips):
            # Short non-cyclic kernel (only one-shot endpoints). Apply a soft
            # correction to avoid popping at support-foot switches.
            indices = [max(0, min(count, i + d)) for d in (-2, -1, 0, 1, 2)]
            smooth_offset = sum(offsets[j] * w for j, w in zip(indices, (1, 2, 3, 2, 1))) / 9
            pos, ori = pose_world(dst, rotations, i, hip)
            ground = min(v.y for v in sole_positions(pos, ori).values())
            hip.y += max(smooth_offset, .4 - ground)

        # During each short grounded phase, lock the support footprint as much
        # as the narrow local-translation budget permits. Keep turns, swing
        # feet and airborne moments intact. This reduces visibly skating feet.
        hip_rest = dst['Hips']['trans']
        support = None
        anchor = None
        last_correction = Vector()
        support_samples = 0
        for i, hip in enumerate(hips):
            phase = i / count
            pos, ori = pose_world(dst, rotations, i, hip)
            sole = sole_positions(pos, ori)
            foot = min(sole, key=lambda k: sole[k].y)
            if sole[foot].y < 3.0:
                # Hold a few centimeters of stable contact only, avoiding a
                # kink if the actual source pose changes support.
                side = 'Left' if foot.startswith('Left') else 'Right'
                spot = sole[foot].copy()
                spot.y = 0
                if support != foot or anchor is None or (anchor - spot).length > 13.5:
                    support, anchor = foot, spot + last_correction
                c = clamp_horizontal(anchor - spot, 12.0)
                support_samples += 1
            else:
                c = Vector((0, 0, 0))
                support, anchor = None, None
            last_correction = last_correction.lerp(c, .37)
            envelope = ease(min(phase / .08, (1 - phase) / .10))
            residual = clamp_horizontal(hip - hip_rest + last_correction * envelope, 18.0)
            hip.x = hip_rest.x + residual.x
            hip.z = hip_rest.z + residual.z

        floors, local_motion = [], []
        for i, hip in enumerate(hips):
            pos, ori = pose_world(dst, rotations, i, hip)
            floors.append(min(v.y for v in sole_positions(pos, ori).values()) / 100)
            local_motion.append(clamp_horizontal(hip - hip_rest, 10000).length / 100)
        assert min(floors) >= .0035 and max(local_motion) < .181

        result = {
            'id': clip_id, 'source_filename': raw.name, 'source_sha256': digest,
            'source_fps': fps, 'source_frame_range': [start, end], 'sample_fps': FPS,
            'source_duration_seconds': count / FPS, 'duration_seconds': count / FPS,
            'horizontal_root_motion': False, 'bounded_local_root_m': .18,
            'heading_correction_deg': -yaw * 180 / pi,
            'visual_event_frames': VISUAL_BEATS[clip_id],
            'visual_event_phases': [frame / count for frame in VISUAL_BEATS[clip_id]],
            'retarget': 'Blender FBX global pose evaluation, heading normalization, bind-axis compensation, target joint lengths preserved, target boot contact and bounded horizontal body motion, authored finger closure',
            'target_rig': str(TARGET.relative_to(ROOT)).replace('\\', '/'),
            'rotations': {n: [packq(q) for q in seq] for n, seq in rotations.items()},
            'hips': [packv(p) for p in hips],
            'qa': {'source_joints': len(arm.data.bones), 'mapped_joints': len(mapped),
                   'target_joints': len(dst), 'samples': count + 1, 'outsole_min_m': min(floors),
                   'outsole_max_m': max(floors), 'grounded_frames': sum(h < .046 for h in floors),
                   'outsole_samples_m': floors, 'local_root_max_m': max(local_motion), 'support_samples': support_samples},
        }
        OUT.mkdir(parents=True, exist_ok=True)
        path = OUT / (clip_id + '.json')
        path.write_text(json.dumps(result, ensure_ascii=False, separators=(',', ':')), encoding='utf8')
        print('COMBO_RETARGET_OK', clip_id, 'duration', result['duration_seconds'], 'QA', json.dumps({k:v for k,v in result['qa'].items() if k!='outsole_samples_m'}), 'output', path)


if __name__ == '__main__':
    root = Path(sys.argv[sys.argv.index('--') + 1])
    for name, suffix in SOURCES.items():
        archive = next(f for f in root.glob('*.zip') if f.name.endswith(suffix))
        run(name, archive)
