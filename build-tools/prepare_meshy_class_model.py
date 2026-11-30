"""Prepare a textured Meshy character for the existing NostOnline animation rig.

Run with Blender, for example:
    blender -b --python build-tools/prepare_meshy_class_model.py -- \
        --class monje_eclipse --input model.glb --output monje_eclipse.glb

Native, validated Meshy skins stay byte-identical when their geometry is already
within the runtime budget. If the uploaded asset lacks a skin, the corresponding
existing class supplies local rig and skin weights. This fallback needs visual
validation at the new body's shoulders, hands, hips, boots and long garments.
Each output has a JSON report, with source digest and measured skin data.
"""

import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import struct
import sys

import bpy
from mathutils import Matrix, Vector
from mathutils.kdtree import KDTree
import numpy as np


ROOT = Path(__file__).resolve().parent.parent
CLASSES = {
    "monje_eclipse": "monje_eclipse_nuevo.glb",
    "impulso": "impulso.glb",
    "espectro": "espectro.glb",
    "arcanista": "arcanista.glb",
    "centinela": "centinela.glb",
}
REQUIRED = {
    "Hips", "Spine02", "Spine01", "Spine", "neck", "Head",
    "LeftArm", "LeftForeArm", "LeftHand", "RightArm", "RightForeArm", "RightHand",
    "LeftUpLeg", "LeftLeg", "LeftFoot", "RightUpLeg", "RightLeg", "RightFoot",
}


def options():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--class", dest="class_name", required=True, choices=CLASSES)
    parser.add_argument("--input", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--max-tris", default=180000, type=int)
    parser.add_argument("--digits", action="store_true", help="Graft the validated digit skeleton when Meshy omits those articulations")
    parser.add_argument("--overwrite", action="store_true")
    return parser.parse_args(sys.argv[sys.argv.index("--") + 1:])


def sha256(path):
    with path.open("rb") as source:
        return hashlib.file_digest(source, "sha256").hexdigest()


def read_glb(path):
    with path.open("rb") as source:
        magic, version, _ = struct.unpack("<4sII", source.read(12))
        if magic != b"glTF" or version != 2:
            raise ValueError(f"{path} is not a glTF 2.0 binary")
        size, kind = struct.unpack("<II", source.read(8))
        if kind != 0x4E4F534A:
            raise ValueError(f"{path} lacks a JSON chunk")
        doc = json.loads(source.read(size))
        return doc, source.read()


def image_roles(doc, binary_chunk):
    """Describe material roles and source texture bytes without changing them."""
    binary = binary_chunk[8:] if len(binary_chunk) >= 8 else b""
    maps = []
    for number, material in enumerate(doc.get("materials", [])):
        roles = dict(material.get("pbrMetallicRoughness", {}))
        roles.update({key: material[key] for key in (
            "normalTexture", "occlusionTexture", "emissiveTexture") if key in material})
        for role, entry in roles.items():
            if not role.endswith("Texture") or not isinstance(entry, dict):
                continue
            texture = doc["textures"][entry["index"]]
            image = doc["images"][texture["source"]]
            digest = None
            if "bufferView" in image:
                view = doc["bufferViews"][image["bufferView"]]
                start = view.get("byteOffset", 0)
                data = binary[start:start + view["byteLength"]]
                digest = hashlib.sha256(data).hexdigest()
            maps.append({"material": number, "role": role, "sha256": digest,
                         "mime": image.get("mimeType", ""), "name": image.get("name", "")})
    return maps


def preserve_exact_embedded_images(source_doc, source_tail, output_path):
    """Restore unchanged texture payloads when export has re-encoded them.

    Resolve slots by material name and semantic role, and only replace a view
    when all of its roles refer to the same original image. This also keeps a
    shared packed ORM image valid if Blender combined separate source maps.
    """
    result_doc, result_tail = read_glb(output_path)
    source_buffer = source_tail[8:]
    result_buffer = result_tail[8:]

    def slots(doc):
        result = {}
        for index, material in enumerate(doc.get("materials", [])):
            material_name = material.get("name", f"__material_{index}")
            roles = dict(material.get("pbrMetallicRoughness", {}))
            roles.update({name: material[name] for name in (
                "normalTexture", "occlusionTexture", "emissiveTexture") if name in material})
            for role, value in roles.items():
                if not role.endswith("Texture") or not isinstance(value, dict):
                    continue
                texture = doc["textures"][value["index"]]
                image = doc["images"][texture["source"]]
                if "bufferView" in image:
                    result[material_name, role] = image
        return result

    original_slots = slots(source_doc)
    exported_slots = slots(result_doc)
    requested = {}
    for key, exported_image in exported_slots.items():
        original_image = original_slots.get(key)
        # Omitted/renamed materials remain untouched, as do ambiguous slots.
        result_view = exported_image["bufferView"]
        source_view = original_image["bufferView"] if original_image else None
        requested.setdefault(result_view, set()).add(source_view)
    replacements = {}
    for result_view, source_views in requested.items():
        if len(source_views) != 1 or None in source_views:
            continue
        source_view = source_views.pop()
        original = source_doc["bufferViews"][source_view]
        begin = original.get("byteOffset", 0)
        if original.get("buffer", 0) != 0 or "extensions" in original:
            continue
        replacements[result_view] = source_buffer[begin:begin + original["byteLength"]]
        mime = next(image.get("mimeType") for image in source_doc["images"]
                    if image.get("bufferView") == source_view)
        for image in result_doc["images"]:
            if image.get("bufferView") == result_view:
                image["mimeType"] = mime
    if not replacements:
        return 0
    # Blender's normal GLB writer uses a single binary buffer of disjoint
    # buffer views. Preserve all accessors and rewrite only offsets and lengths.
    if len(result_doc["buffers"]) != 1 or any("extensions" in view for view in result_doc["bufferViews"]):
        return 0
    payload = bytearray()
    for index, view in enumerate(result_doc["bufferViews"]):
        offset = view.get("byteOffset", 0)
        content = replacements.get(index, result_buffer[offset:offset + view["byteLength"]])
        payload.extend(b"\0" * ((-len(payload)) % 4))
        view["byteOffset"] = len(payload)
        view["byteLength"] = len(content)
        payload.extend(content)
    payload.extend(b"\0" * ((-len(payload)) % 4))
    result_doc["buffers"][0]["byteLength"] = len(payload)
    gltf_json = json.dumps(result_doc, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    gltf_json += b" " * ((-len(gltf_json)) % 4)
    output_path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(gltf_json) + len(payload)) +
                            struct.pack("<II", len(gltf_json), 0x4E4F534A) + gltf_json +
                            struct.pack("<II", len(payload), 0x004E4942) + payload)
    return len(replacements)


def triangles(doc):
    count = 0
    for mesh in doc.get("meshes", []):
        for primitive in mesh["primitives"]:
            if primitive.get("mode", 4) != 4:
                raise ValueError("Expected triangulated Meshy geometry")
            accessor = primitive.get("indices", primitive["attributes"]["POSITION"])
            count += doc["accessors"][accessor]["count"] // 3
    return count


def import_model(path):
    before = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=str(path), import_pack_images=True, merge_vertices=False)
    return [obj for obj in bpy.context.scene.objects if obj not in before]


def active(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def mesh_bounds(meshes):
    points = [obj.matrix_world @ Vector(p) for obj in meshes for p in obj.bound_box]
    return (Vector(min(p[i] for p in points) for i in range(3)),
            Vector(max(p[i] for p in points) for i in range(3)))


def canonical_names(armature):
    names = {}
    for bone in armature.data.bones:
        original = bone.name
        value = original.rsplit(":", 1)[-1]
        value = value.split("mixamorig", 1)[-1].lstrip("_:") if "mixamorig" in value else value
        names[original] = value
    mixamo_spines = "Spine1" in names.values() and "Spine2" in names.values()
    if mixamo_spines:
        spellings = {"Spine": "Spine02", "Spine1": "Spine01", "Spine2": "Spine"}
        names = {old: spellings.get(new, new) for old, new in names.items()}
    expected = REQUIRED | {"LeftShoulder", "RightShoulder", "LeftToeBase", "RightToeBase"}
    by_lowercase = {name.lower(): name for name in expected}
    result = {}
    for old, new in names.items():
        normalized = by_lowercase.get(new.lower(), new)
        digit = re.fullmatch(r"(Left|Right)Hand(Thumb|Index|Middle|Ring|Pinky)0?([123])", normalized, re.I)
        if digit:
            side, finger, number = digit.groups()
            normalized = f"{side.capitalize()}Hand{finger.capitalize()}{int(number):02d}"
        result[old] = normalized
    return result


def normalize_joint_names(armature, meshes, names):
    changed = {old: new for old, new in names.items() if old != new}
    if not changed:
        return False
    if len(set(names.values())) != len(names):
        raise ValueError("Rig contains duplicate anatomical names after normalization")
    # Spine2 and Spine can exist simultaneously. A temporary prefix avoids
    # Blender's automatic `.001` suffix while renaming the whole chain.
    pending = []
    for number, (old, new) in enumerate(changed.items()):
        temporary = f"__nost_class_joint_{number}__"
        armature.data.bones[old].name = temporary
        for mesh in meshes:
            group = mesh.vertex_groups.get(old)
            if group is not None:
                group.name = temporary
        pending.append((temporary, new))
    for old, new in pending:
        armature.data.bones[old].name = new
        for mesh in meshes:
            group = mesh.vertex_groups.get(old)
            if group is not None:
                group.name = new
    return True


def rest_pose(armature):
    armature.animation_data_clear()
    armature.data.pose_position = "REST"
    for bone in armature.pose.bones:
        bone.matrix_basis.identity()
    bpy.context.view_layer.update()


def reduce_meshes(meshes, max_triangles):
    for mesh in meshes:
        mesh.data.calc_loop_triangles()
    total = sum(len(obj.data.loop_triangles) for obj in meshes)
    if total <= max_triangles:
        return False
    ratio = max_triangles / total
    for mesh in meshes:
        active(mesh)
        modifier = mesh.modifiers.new("UV-preserving runtime LOD", "DECIMATE")
        modifier.decimate_type = "COLLAPSE"
        modifier.ratio = ratio
        modifier.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=modifier.name)
    return True


def skin_metrics(armature, meshes):
    bone_names = {bone.name for bone in armature.data.bones}
    count = 0
    missing = 0
    max_influences = 0
    max_weight_error = 0.0
    influences = {}
    for mesh in meshes:
        if mesh.find_armature() != armature:
            continue
        groups = {group.index: group.name for group in mesh.vertex_groups}
        count += len(mesh.data.vertices)
        for vertex in mesh.data.vertices:
            weights = [g for g in vertex.groups if g.weight > 1e-5 and groups[g.group] in bone_names]
            if not weights:
                missing += 1
                continue
            max_influences = max(max_influences, len(weights))
            max_weight_error = max(max_weight_error, abs(sum(group.weight for group in weights) - 1.0))
            for weight in weights:
                name = groups[weight.group]
                influences[name] = influences.get(name, 0) + 1
    return {"skinned_vertices": count, "unweighted_vertices": missing,
            "max_influences": max_influences, "max_weight_error": max_weight_error,
            "bone_influence_counts": influences}


def normalize_weights(armature, meshes):
    for mesh in meshes:
        if mesh.find_armature() != armature:
            continue
        active(mesh)
        bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
        bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)


def repair_espectro_duplicate_limbs(armature):
    """Fix duplicate limb chains that Meshy attached to this mesh's head.

    The inspected V7 Espectro contains a second left/right shoulder, arm and
    forearm chain under Head even though the same anatomical joints exist in
    its main skeleton. The sleeves carry thousands of those auxiliary weights.
    Keep the original bind matrices and skin weights, but let each overlapping
    bone follow its equivalent animated anatomical joint. Two isolated hair
    auxiliaries were children of wrists despite being positioned on the back.
    """
    parents = {
        "Bone_025":"LeftShoulder", "Bone_024":"LeftArm", "Bone_023":"LeftForeArm",
        "Bone_022":"LeftHand", "Bone_021":"LeftHand",
        "Bone_030":"RightShoulder", "Bone_029":"RightArm", "Bone_028":"RightForeArm",
        "Bone_027":"RightHand", "Bone_026":"RightHand",
        "Bone_089":"Head", "Bone_090":"Spine",
    }
    if not all(name in armature.data.bones for name in parents):
        return {}
    # The signature keeps this repair specific to the measured Espectro rig.
    if any(armature.data.bones[name].parent.name != "Head" for name in ("Bone_025","Bone_030")):
        return {}
    original_parents = {name:armature.data.bones[name].parent.name for name in parents}
    active(armature)
    bpy.ops.object.mode_set(mode="EDIT")
    for name,parent in parents.items():
        bone=armature.data.edit_bones[name]
        bone.use_connect=False
        bone.parent=armature.data.edit_bones[parent]
    # The flowing hair fooled the autorigger into placing the upper torso
    # pivot 20 cm behind the body. Keep the original chest bone axes and
    # reposition its origin on the spine-to-neck centerline. Rest geometry
    # and children's global rest locations are unchanged.
    chest=armature.data.edit_bones["Spine"]
    lower=armature.data.edit_bones["Spine01"]
    neck=armature.data.edit_bones["neck"]
    chest.use_connect=False
    for child in chest.children:
        child.use_connect=False
    previous_head=chest.head.copy()
    fraction=(chest.head.z-lower.head.z)/max(.001,neck.head.z-lower.head.z)
    centered=lower.head.lerp(neck.head,fraction)
    shift=Vector((centered.x-chest.head.x,centered.y-chest.head.y,0))
    if .12<shift.length<.4:
        chest.head+=shift
        chest.tail+=shift
    else:
        shift=Vector()
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.context.view_layer.update()
    return {"auxiliary_parents":{name:{"previous":original_parents[name],"rest_parent":parent} for name,parent in parents.items()},
            "upper_spine_pivot":{"before":list(previous_head),"shift":list(shift)}}


def add_native_digits(armature, meshes):
    """Transfer only hand skin and finger rest joints from NostOnline's Monk.

    Meshy's finger option can leave generic hand/partial thumb branches in the
    native rig. Preserve its independently generated body skeleton and skin,
    fitting the original animated finger skeleton to each new hand in rest
    space. Reject materially mismatched hand proportions before modifying it.
    """
    expected_digits={f"{side}Hand{finger}{number:02d}" for side in ("Left","Right")
                     for finger in ("Thumb","Index","Middle","Ring","Pinky") for number in (1,2,3)}
    if expected_digits.issubset(bone.name for bone in armature.data.bones):
        return {}
    donor_path = ROOT / "assets/demo-almas/class_models/monje_eclipse_nuevo.glb"
    donated = import_model(donor_path)
    donor_arm = next(obj for obj in donated if obj.type == "ARMATURE")
    donor = max((obj for obj in donated if obj.type == "MESH"), key=lambda obj: len(obj.data.vertices))
    rest_pose(donor_arm)
    rest_pose(armature)
    metrics = {}
    plans = []

    def points_for(mesh, names):
        group_names = {group.index: group.name for group in mesh.vertex_groups}
        result = []
        for vertex in mesh.data.vertices:
            weights = {group_names[group.group]:group.weight for group in vertex.groups if group.weight > 1e-5}
            amount = sum(weight for name,weight in weights.items() if name in names)
            if amount > 1e-5:
                result.append((vertex.index,mesh.matrix_world @ vertex.co,weights,amount))
        return result

    def frame(points, wrist):
        coordinates = np.asarray([tuple(p[1]) for p in points if p[3] >= .70], dtype=np.float64)
        if len(coordinates) < 100:
            raise ValueError("Insufficient hand geometry for independent finger rig")
        mean = coordinates.mean(axis=0)
        _, eigenvectors = np.linalg.eigh(np.cov(coordinates.T))
        axis = eigenvectors[:,-1]
        if np.dot(axis,mean-np.asarray(tuple(wrist))) < 0:
            axis *= -1
        width = eigenvectors[:,-2]
        # Both rigs were authored facing -Y. Width extends across the palm;
        # orient it consistently using the same world frontal reference.
        front = np.array((0.,-1.,0.))
        if abs(np.dot(width,front)) < .15:
            front = np.array((1.,0.,0.))
        if np.dot(width,front) < 0:
            width *= -1
        basis = np.column_stack((axis,width,np.cross(axis,width)))
        projected = (coordinates-mean) @ basis
        extents = np.percentile(projected,95,axis=0)-np.percentile(projected,5,axis=0)
        return mean,basis,extents

    for side in ("Left","Right"):
        hand = side + "Hand"
        source_digits = [bone for bone in donor_arm.data.bones if bone.name.startswith(hand) and bone.name != hand]
        existing = [bone for bone in armature.data.bones if bone.name.startswith(hand) and bone.name != hand]
        if len(existing) >= len(source_digits) or not source_digits:
            continue
        if existing:
            # A partially named finger skeleton requires its own fit instead
            # of duplicating a REST joint with an existing anatomical name.
            raise ValueError(f"Native {side} hand has a partially named digit chain; inspect before augmenting")
        source_names = {hand} | {bone.name for bone in source_digits}
        wrist = armature.matrix_world @ armature.data.bones[hand].head_local
        source_wrist = donor_arm.matrix_world @ donor_arm.data.bones[hand].head_local
        native_names = {hand}
        # Include ambiguous Meshy hand branches rooted near the actual wrist,
        # even when their parent is the forearm rather than the Hand joint.
        hand_bone = armature.data.bones[hand]
        forearm = armature.data.bones[side+"ForeArm"]
        for root in list(hand_bone.children) + list(forearm.children):
            if root.name == hand or not root.name.startswith("Bone_"):
                continue
            if (armature.matrix_world@root.head_local-wrist).length <= .15:
                native_names.add(root.name)
                native_names.update(item.name for item in root.children_recursive)
        source_points = points_for(donor,source_names)
        target = max((mesh for mesh in meshes if mesh.find_armature()==armature), key=lambda obj:len(obj.data.vertices))
        target_points = points_for(target,native_names)
        source_mean,source_basis,source_sizes = frame(source_points,source_wrist)
        target_mean,target_basis,target_sizes = frame(target_points,wrist)
        scales = target_sizes/np.maximum(source_sizes,1e-6)
        if np.any(scales < .50) or np.any(scales > 2.0):
            raise ValueError(f"{side} hand shape differs too much for finger graft: {scales}")
        transform = target_basis @ np.diag(scales) @ source_basis.T
        offset = target_mean-transform@source_mean

        def move(point):
            return Vector(transform@np.asarray(tuple(point))+offset)

        tree = KDTree(len(source_points))
        for number,entry in enumerate(source_points):
            tree.insert(move(entry[1]),number)
        tree.balance()
        distances = []
        new_weights = []
        for index,point,weights,amount in target_points:
            hits = tree.find_n(point,4)
            falloff = [1.0/max(distance,.0005)**2 for _,_,distance in hits]
            total = sum(falloff)
            transferred = {}
            for hit,weight in zip(hits,falloff):
                donor_entry = source_points[hit[1]]
                for name,value in donor_entry[2].items():
                    if name in source_names:
                        transferred[name] = transferred.get(name,0.) + weight/total*value/donor_entry[3]
            final = {name:weight for name,weight in weights.items() if name not in native_names}
            final.update({name:value*amount for name,value in transferred.items()})
            ordered = sorted(final.items(),key=lambda row:row[1],reverse=True)[:4]
            normalized = sum(weight for _,weight in ordered)
            new_weights.append((index,{name:weight/normalized for name,weight in ordered}))
            if amount >= .70:
                distances.append(hits[0][2])
        q95 = float(np.percentile(distances,95))
        if q95 > .032:
            raise ValueError(f"{side} hand transfer residual {q95:.4f}m is too large")
        # Save the skin-space bone heads and normalized roll before edit mode.
        bone_specs = []
        inverse = armature.matrix_world.inverted()
        for bone in source_digits:
            head = donor_arm.matrix_world @ bone.head_local
            if bone.children:
                tail = donor_arm.matrix_world @ bone.children[0].head_local
            elif bone.parent and bone.parent.name in source_names:
                parent_head = donor_arm.matrix_world @ bone.parent.head_local
                tail = head+(head-parent_head)*.72
            else:
                tail = head+Vector((0,0,-.02))
            roll = donor_arm.matrix_world.to_3x3() @ bone.matrix_local.to_3x3().col[2]
            roll = inverse.to_3x3() @ Vector(transform@np.asarray(tuple(roll)))
            bone_specs.append((bone.name,bone.parent.name,inverse@move(head),inverse@move(tail),roll))
        plans.append((target,new_weights,bone_specs))
        metrics[side] = {"native_hand_vertices":len(target_points),"finger_bones":len(source_digits),
                         "scale_factors":[float(v) for v in scales],"skin_fit_95_m":q95}
    if plans:
        active(armature)
        bpy.ops.object.mode_set(mode="EDIT")
        for _,_,bones in plans:
            for name,parent,head,tail,roll in bones:
                edit = armature.data.edit_bones.new(name)
                edit.head = head
                edit.tail = tail
                edit.parent = armature.data.edit_bones[parent]
                edit.use_connect = False
                edit.use_deform = True
                if roll.length > 1e-5:
                    edit.align_roll(roll)
        bpy.ops.object.mode_set(mode="OBJECT")
        for target,weights,bones in plans:
            for name,*_ in bones:
                if target.vertex_groups.get(name) is None:
                    target.vertex_groups.new(name=name)
            for index,new in weights:
                for group in list(target.data.vertices[index].groups):
                    target.vertex_groups[group.group].remove([index])
                for name,value in new.items():
                    target.vertex_groups[name].add([index],value,"REPLACE")
    for obj in donated:
        bpy.data.objects.remove(obj,do_unlink=True)
    return metrics


def transfer_reference_skin(class_name, target_meshes):
    reference_path = ROOT / "assets/demo-almas/class_models" / CLASSES[class_name]
    refs = import_model(reference_path)
    armature = next(obj for obj in refs if obj.type == "ARMATURE")
    reference = max((obj for obj in refs if obj.type == "MESH"), key=lambda obj: len(obj.data.vertices))
    rest_pose(armature)
    ref_min, ref_max = mesh_bounds([reference])
    mesh_min, mesh_max = mesh_bounds(target_meshes)
    ratio = (ref_max.z - ref_min.z) / (mesh_max.z - mesh_min.z)
    offset = Vector(((ref_min.x + ref_max.x - ratio * (mesh_min.x + mesh_max.x)) * .5,
                     (ref_min.y + ref_max.y - ratio * (mesh_min.y + mesh_max.y)) * .5,
                     ref_min.z - ratio * mesh_min.z))
    align = Matrix.Translation(offset) @ Matrix.Scale(ratio, 4)
    # Capture all transforms before editing any parent and preserve materials.
    transforms = {obj: align @ obj.matrix_world for obj in target_meshes}
    for mesh in target_meshes:
        active(mesh)
        mesh.parent = None
        mesh.matrix_world = transforms[mesh]
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        for group in reference.vertex_groups:
            if mesh.vertex_groups.get(group.name) is None:
                mesh.vertex_groups.new(name=group.name)
        transfer = mesh.modifiers.new("Project original class skin", "DATA_TRANSFER")
        transfer.object = reference
        transfer.use_vert_data = True
        transfer.data_types_verts = {"VGROUP_WEIGHTS"}
        transfer.vert_mapping = "POLYINTERP_NEAREST"
        transfer.layers_vgroup_select_src = "ALL"
        transfer.layers_vgroup_select_dst = "NAME"
        transfer.mix_mode = "REPLACE"
        transfer.mix_factor = 1.0
        bpy.ops.object.modifier_apply(modifier=transfer.name)
        world = mesh.matrix_world.copy()
        mesh.parent = armature
        mesh.matrix_parent_inverse = armature.matrix_world.inverted()
        mesh.matrix_world = world
        deform = mesh.modifiers.new("Retained class armature", "ARMATURE")
        deform.object = armature
        deform.use_vertex_groups = True
    normalize_weights(armature, target_meshes)
    for obj in refs:
        if obj.type == "MESH":
            bpy.data.objects.remove(obj, do_unlink=True)
    return armature, reference_path


def export_model(path, armature, meshes):
    bpy.ops.object.select_all(action="DESELECT")
    armature.select_set(True)
    for mesh in meshes:
        mesh.select_set(True)
        if mesh.animation_data:
            mesh.animation_data_clear()
    bpy.context.view_layer.objects.active = armature
    armature.data.pose_position = "POSE"
    bpy.context.view_layer.update()
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True,
                             export_yup=True, export_animations=False, export_skins=True,
                             export_apply=False, export_all_influences=True)


def main():
    args = options()
    source_path = args.input.resolve()
    destination = args.output.resolve()
    if source_path == destination:
        raise ValueError("Specify a distinct output path to preserve the source asset")
    if destination.exists() and not args.overwrite:
        raise FileExistsError(f"Output already exists: {destination}")
    if args.max_tris <= 0:
        raise ValueError("Triangle budget must be positive")
    source_doc, source_binary = read_glb(source_path)
    source_maps = image_roles(source_doc, source_binary)
    if not any(m["role"] == "baseColorTexture" for m in source_maps):
        raise ValueError("The downloaded asset has no color texture; download the textured GLB")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objects = import_model(source_path)
    meshes = [obj for obj in objects if obj.type == "MESH"]
    if not meshes or any(not mesh.data.uv_layers for mesh in meshes):
        raise ValueError("Expected textured Meshy geometry with UV coordinates")
    armatures = [obj for obj in objects if obj.type == "ARMATURE"]
    native = [arm for arm in armatures if REQUIRED.issubset(canonical_names(arm).values())]
    reference_path = None
    digit_fit = None
    auxiliary_bone_repair = None
    changed = False
    if native:
        if len(native) != 1:
            raise ValueError("Expected one character with a single anatomical skeleton")
        rig = native[0]
        rest_pose(rig)
        changed = normalize_joint_names(rig, meshes, canonical_names(rig))
        if not any(mesh.find_armature() == rig for mesh in meshes):
            raise ValueError("The imported skeleton does not deform the character mesh")
        skin = skin_metrics(rig, meshes)
        if skin["unweighted_vertices"]:
            raise ValueError("Native skin contains unweighted vertices; inspect Meshy rig")
        if skin["max_influences"] > 8 or skin["max_weight_error"] > .002:
            normalize_weights(rig, meshes)
            changed = True
        method = "native_meshy_skin"
    else:
        if armatures:
            raise ValueError("Existing rig cannot be mapped to the supported anatomical chain")
        rig, reference_path = transfer_reference_skin(args.class_name, meshes)
        method = "local_reference_skin_transfer"
        changed = True
    if args.digits and method == "native_meshy_skin":
        digit_fit = add_native_digits(rig,meshes)
        changed = changed or bool(digit_fit)
    if args.class_name == "espectro" and method == "native_meshy_skin":
        auxiliary_bone_repair = repair_espectro_duplicate_limbs(rig)
        changed = changed or bool(auxiliary_bone_repair)
    changed = reduce_meshes(meshes, args.max_tris) or changed
    if changed:
        normalize_weights(rig, meshes)
    final_skin = skin_metrics(rig, meshes)
    if (not final_skin["skinned_vertices"] or final_skin["unweighted_vertices"] or
            final_skin["max_influences"] > 8 or final_skin["max_weight_error"] > .002):
        raise ValueError(f"Skin verification failed: {final_skin}")
    missing_weights = REQUIRED - final_skin["bone_influence_counts"].keys()
    # Spine helpers can legitimately have zero weights, but distinct limbs must deform.
    limbs = {name for name in REQUIRED if name.startswith(("Left", "Right"))}
    if missing_weights & limbs:
        raise ValueError(f"Some primary limbs have no skin weights: {sorted(missing_weights & limbs)}")
    min_point, max_point = mesh_bounds(meshes)
    if max_point.z - min_point.z <= .1:
        raise ValueError("Invalid character rest bounds")
    destination.parent.mkdir(parents=True, exist_ok=True)
    temporary = destination.with_suffix(".working.glb")
    if changed:
        export_model(temporary, rig, meshes)
        restored_images = preserve_exact_embedded_images(source_doc, source_binary, temporary)
    else:
        shutil.copy2(source_path, temporary)
        restored_images = len(source_doc.get("images", []))
    result_doc, result_binary = read_glb(temporary)
    result_maps = image_roles(result_doc, result_binary)
    if not {m["role"] for m in source_maps}.issubset({m["role"] for m in result_maps}):
        raise ValueError("A source PBR material channel was lost during export")
    result_triangles = triangles(result_doc)
    if result_triangles > args.max_tris * 1.02:
        raise ValueError(f"Runtime mesh exceeds the configured triangle budget: {result_triangles}")
    temporary.replace(destination)
    report = {
        "class": args.class_name, "input": str(source_path), "output": str(destination),
        "input_sha256": sha256(source_path), "output_sha256": sha256(destination),
        "method": method, "reference_skin": str(reference_path) if reference_path else None,
        "recipe_changed_mesh": changed, "source_triangles": triangles(source_doc),
        "runtime_triangles": result_triangles, "bone_names": [b.name for b in rig.data.bones],
        "finger_bones": [b.name for b in rig.data.bones if "Hand" in b.name and len(b.name) > 9],
        "rest_bounds_m": [list(min_point), list(max_point)], "source_material_maps": source_maps,
        "runtime_material_maps": result_maps, "preserved_image_payloads": restored_images, "skin": final_skin,
        "digit_fit": digit_fit,
        "auxiliary_bone_repair": auxiliary_bone_repair,
    }
    destination.with_suffix(".json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(f"CLASS MODEL PASS: {args.class_name} | {method} | {result_triangles} tris | "
          f"{len(rig.data.bones)} bones | {destination.stat().st_size} bytes", flush=True)


if __name__ == "__main__":
    main()
