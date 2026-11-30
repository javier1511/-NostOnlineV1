"""Rig the exact user-supplied Monk asset for the retained NostOnline rig.

The original GLB remains archived byte-for-byte. Only a uniform rest-space
alignment, geometry LOD reduction with preserved UVs, and projected skin
weights from the project's own validated rig are applied to the runtime copy.
No new appearance, texture painting, armor, controller or animations.
"""
from pathlib import Path
import bpy
from mathutils import Vector
import json
import hashlib
import struct
import time

ROOT=Path(__file__).resolve().parent.parent
DEST=ROOT/"assets/demo-almas/class_models"
ORIGINAL=DEST/"source/monje_eclipse_original.glb"
REFERENCE=ROOT/"assets/characters/eclipse-monk/locomotion/monk_mobility_digits_v2.glb"
OUTPUT=DEST/"monje_eclipse_nuevo.glb"
REVIEW=ROOT/"design/animation-lab/monje-eclipse-nuevo"
LOD_TRIANGLES=180_000

def log(*values):
    print("MONJE RIG:",*values,flush=True)

def mesh_bounds(obj):
    pts=[obj.matrix_world@Vector(v) for v in obj.bound_box]
    lo=Vector([min(p[k] for p in pts) for k in range(3)])
    hi=Vector([max(p[k] for p in pts) for k in range(3)])
    return lo,hi

def active(obj):
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active=obj

def import_model(path):
    before=set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=str(path),import_pack_images=True,merge_vertices=False)
    return [obj for obj in bpy.context.scene.objects if obj not in before]

def tri_count(obj):
    obj.data.calc_loop_triangles()
    return len(obj.data.loop_triangles)

def save_glb_exact_images(path, original_path):
    """Keep original compressed picture bytes and PBR values, not an exporter
    reinterpretation/recompression of the user's textures."""
    def parse(p):
        data=p.read_bytes()
        jsize,typ=struct.unpack_from("<II",data,12);assert typ==0x4E4F534A
        doc=json.loads(data[20:20+jsize])
        start=20+jsize
        size,typ=struct.unpack_from("<II",data,start);assert typ==0x004E4942
        return doc,data[start+8:start+8+size]
    old,old_buffer=parse(original_path)
    new,new_buffer=parse(path)
    old_mat=old["materials"][0];new_mat=new["materials"][0]
    roles=["baseColorTexture","metallicRoughnessTexture","normalTexture"]
    replacement={}
    hashes={}
    for role in roles:
        a=old_mat[role] if role=="normalTexture" else old_mat["pbrMetallicRoughness"][role]
        b=new_mat[role] if role=="normalTexture" else new_mat["pbrMetallicRoughness"][role]
        old_img=old["images"][old["textures"][a["index"]]["source"]]
        new_img=new["images"][new["textures"][b["index"]]["source"]]
        ov=old["bufferViews"][old_img["bufferView"]]
        payload=old_buffer[ov.get("byteOffset",0):ov.get("byteOffset",0)+ov["byteLength"]]
        replacement[new_img["bufferView"]]=payload
        new_img["mimeType"]=old_img["mimeType"]
        hashes[role]=hashlib.sha256(payload).hexdigest()
    # Build one aligned binary buffer with offsets adjusted for each view.
    # The exporter generates disjoint views; accessors still reference the
    # same IDs and the same untouched geometry/skin bytes.
    payload=bytearray()
    for i,v in enumerate(new["bufferViews"]):
        data=replacement.get(i)
        if data is None:
            offset=v.get("byteOffset",0)
            data=new_buffer[offset:offset+v["byteLength"]]
        payload.extend(b"\0"*((-len(payload))%4))
        v["byteOffset"]=len(payload);v["byteLength"]=len(data)
        payload.extend(data)
    payload.extend(b"\0"*((-len(payload))%4))
    new["buffers"][0]["byteLength"]=len(payload)
    # Preserve original material properties while keeping new texture IDs.
    for key in ("baseColorFactor","metallicFactor","roughnessFactor"):
        if key in old_mat["pbrMetallicRoughness"]:
            new_mat["pbrMetallicRoughness"][key]=old_mat["pbrMetallicRoughness"][key]
    for key in ("alphaMode","doubleSided"):
        if key in old_mat:new_mat[key]=old_mat[key]
    src_normal=old_mat["normalTexture"]
    if "scale" in src_normal:new_mat["normalTexture"]["scale"]=src_normal["scale"]
    else:new_mat["normalTexture"].pop("scale",None)
    j=json.dumps(new,ensure_ascii=False,separators=(",",":")).encode("utf8")
    j+=b" "*((-len(j))%4)
    content=struct.pack("<4sII",b"glTF",2,12+8+len(j)+8+len(payload))+struct.pack("<II",len(j),0x4E4F534A)+j+struct.pack("<II",len(payload),0x004E4942)+payload
    path.write_bytes(content)
    # Reopen and confirm map hashes are byte-identical to the user's source.
    check,cb=parse(path)
    for role in roles:
        mat=check["materials"][0]
        tex=mat[role] if role=="normalTexture" else mat["pbrMetallicRoughness"][role]
        img=check["images"][check["textures"][tex["index"]]["source"]]
        v=check["bufferViews"][img["bufferView"]]
        data=cb[v["byteOffset"]:v["byteOffset"]+v["byteLength"]]
        assert hashlib.sha256(data).hexdigest()==hashes[role],role
    return hashes

def main():
    started=time.perf_counter()
    REVIEW.mkdir(parents=True,exist_ok=True)
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
    log("importing validated reference rig")
    refs=import_model(REFERENCE)
    arm=next(x for x in refs if x.type=="ARMATURE")
    ref=max((x for x in refs if x.type=="MESH"),key=lambda x:len(x.data.vertices))
    for obj in refs:
        if obj.animation_data:obj.animation_data_clear()
    arm.data.pose_position="REST"
    for p in arm.pose.bones:p.matrix_basis.identity()
    bpy.context.view_layer.update()
    src_lo,src_hi=mesh_bounds(ref)
    log("reference world bounds",tuple(src_lo),tuple(src_hi),len(arm.data.bones),"bones")
    log("importing user's 1.4M triangle source")
    new_objects=import_model(ORIGINAL)
    tgt=max((x for x in new_objects if x.type=="MESH"),key=lambda x:len(x.data.vertices))
    source_tri=tri_count(tgt)
    source_verts=len(tgt.data.vertices)
    lo,hi=mesh_bounds(tgt)
    log("unaligned target bounds",tuple(lo),tuple(hi),source_tri,"triangles")
    scale=(src_hi.z-src_lo.z)/(hi.z-lo.z)
    active(tgt)
    tgt.scale*=scale
    bpy.context.view_layer.update()
    lo,hi=mesh_bounds(tgt)
    tgt.location+=Vector(((src_lo.x+src_hi.x-lo.x-hi.x)*.5,
                          (src_lo.y+src_hi.y-lo.y-hi.y)*.5,
                          src_lo.z-lo.z))
    bpy.context.view_layer.update()
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    lo,hi=mesh_bounds(tgt)
    log("uniform alignment",scale,"bounds",tuple(lo),tuple(hi))
    # Geometry reduction strictly retains the original UV material and rest
    # silhouette; unlike remeshing, the modifier preserves UV data layers.
    if source_tri>LOD_TRIANGLES:
        log("decimating to",LOD_TRIANGLES,"triangles, without remeshing")
        mod=tgt.modifiers.new("Preserve UV runtime LOD","DECIMATE")
        mod.decimate_type="COLLAPSE"
        mod.ratio=LOD_TRIANGLES/source_tri
        mod.use_collapse_triangulate=True
        bpy.ops.object.modifier_apply(modifier=mod.name)
    reduced_tri=tri_count(tgt);reduced_verts=len(tgt.data.vertices)
    assert reduced_tri>90_000 and reduced_tri<200_000
    assert tgt.data.uv_layers and len(tgt.data.materials)==1
    log("LOD",reduced_verts,"vertices",reduced_tri,"triangles")
    # Barycentric nearest-surface transfer on the original rig's REST mesh.
    # Matching source and target proportions make this a robust starting
    # point, including the existing animated finger joints.
    for vg in ref.vertex_groups:tgt.vertex_groups.new(name=vg.name)
    transfer=tgt.modifiers.new("Project original skin weights","DATA_TRANSFER")
    transfer.object=ref
    transfer.use_vert_data=True
    transfer.data_types_verts={"VGROUP_WEIGHTS"}
    transfer.vert_mapping="POLYINTERP_NEAREST"
    transfer.layers_vgroup_select_src="ALL"
    transfer.layers_vgroup_select_dst="NAME"
    transfer.mix_mode="REPLACE"
    transfer.mix_factor=1.0
    log("projecting weights from local rig")
    bpy.ops.object.modifier_apply(modifier=transfer.name)
    bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL",limit=4)
    bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL",lock_active=False)
    names={vg.index:vg.name for vg in tgt.vertex_groups}
    unweighted=0;maximum=0;sum_error=0;influences={}
    for vertex in tgt.data.vertices:
        valid=[x for x in vertex.groups if x.weight>1e-5]
        if not valid:unweighted+=1;continue
        maximum=max(maximum,len(valid))
        sum_error=max(sum_error,abs(sum(g.weight for g in valid)-1))
        for g in valid:influences[names[g.group]]=influences.get(names[g.group],0)+1
    log("weights:",unweighted,"unweighted, max",maximum,"influences, sum error",sum_error)
    assert unweighted==0 and maximum<=4 and sum_error<.002
    assert all(x in influences for x in ("Hips","Head","LeftArm","RightArm","LeftUpLeg","RightUpLeg","LeftHand","RightHand"))
    world=tgt.matrix_world.copy()
    tgt.parent=arm
    tgt.matrix_parent_inverse=arm.matrix_world.inverted()
    tgt.matrix_world=world
    deform=tgt.modifiers.new("NostOnline retained rig","ARMATURE")
    deform.object=arm;deform.use_vertex_groups=True
    # Delete the temporary rig-reference skin, never source project files.
    for obj in refs:
        if obj!=arm and obj.type=="MESH":bpy.data.objects.remove(obj,do_unlink=True)
    arm.data.pose_position="POSE"
    for p in arm.pose.bones:p.matrix_basis.identity()
    tgt.name="MonjeEclipseUsuario";tgt.data.name="MonjeEclipseUsuarioLOD"
    arm.name="MonjeEclipseRig"
    bpy.context.view_layer.update()
    # Remaining imported animation actions are not referred to by the mesh.
    for action in list(bpy.data.actions):
        if action.users==0:bpy.data.actions.remove(action)
    # Select only runtime mesh and retained armature for export.
    bpy.ops.object.select_all(action='DESELECT')
    tgt.select_set(True);arm.select_set(True);bpy.context.view_layer.objects.active=tgt
    log("exporting rigged asset")
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT),export_format="GLB",use_selection=True,
                             export_yup=True,export_animations=False,export_skins=True,
                             export_all_influences=False,export_apply=False)
    hashes=save_glb_exact_images(OUTPUT,ORIGINAL)
    log("original texture byte hashes preserved",hashes)
    # The project archive also contains the editable Blender skin, with the
    # same high-fidelity texture resources and source GLB kept separately.
    bpy.ops.wm.save_as_mainfile(filepath=str(DEST/"source/monje_eclipse_nuevo_rig.blend"))
    report={"original_sha256":hashlib.sha256(ORIGINAL.read_bytes()).hexdigest(),
            "runtime_sha256":hashlib.sha256(OUTPUT.read_bytes()).hexdigest(),
            "original_triangles":source_tri,"original_vertices":source_verts,
            "runtime_triangles":reduced_tri,"runtime_vertices":reduced_verts,
            "bones":len(arm.data.bones),"max_influences":maximum,"unweighted_vertices":unweighted,
            "max_weight_sum_error":sum_error,"bone_influence_counts":influences,
            "uniform_scale":scale,"aligned_rest_bounds":[list(lo),list(hi)],
            "original_texture_hashes":hashes,"elapsed_s":time.perf_counter()-started}
    (REVIEW/"rig-qa.json").write_text(json.dumps(report,indent=2),encoding="utf8")
    log("DONE",report["elapsed_s"],"seconds",OUTPUT.stat().st_size,"bytes")

if __name__=="__main__":
    main()
