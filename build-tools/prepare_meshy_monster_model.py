"""Prepare a Meshy humanoid monster as a versioned, animation-ready game GLB.

This is an offline Blender-only tool. It never invokes Meshy or alters the
original download. Native Meshy skins are preferred; an explicit fallback can
transfer the previous game rig, but requires independent pose inspection.

    blender -b --python build-tools/prepare_meshy_monster_model.py -- \
      --index 1 --input <rigged.glb>

Default outputs: assets/demo-almas/bestiary_models/roster_v7/01_litoptero_de_alba.glb
and its JSON audit. The source can retain full 4K geometry/textures while the
game copy retains its PBR channels, caps texture dimensions at 2048, and has
no redundant per-character animation tracks. Godot creates mesh LODs on import.
"""

import argparse
import importlib.util
import json
from pathlib import Path
import struct
import sys
import tempfile

import bpy


SCRIPT = Path(__file__).resolve()
ROOT = SCRIPT.parent.parent
HELPER = importlib.util.spec_from_file_location("nost_meshy_common", SCRIPT.with_name("prepare_meshy_class_model.py"))
common = importlib.util.module_from_spec(HELPER)
HELPER.loader.exec_module(common)

SLUGS = (
    "litoptero_de_alba", "zancudo_de_brisa", "brote_caminante",
    "rescoldo_errante", "escarabajo_de_coraza", "automata_de_relojeria",
    "silfo_de_resina", "mastin_de_ceniza", "espora_nocturna", "golem_de_mica",
    "mantis_de_pantano", "centinela_de_escarcha", "salamandra_de_escoria",
    "espectro_de_marea", "avispon_de_cumbre", "arbolario_de_esporas",
    "titan_de_obsidiana", "coloso_de_forja",
)


def options():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--index", type=int, required=True, choices=range(1, 19))
    parser.add_argument("--input", type=Path, required=True)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--max-tris", type=int, default=45000)
    parser.add_argument("--max-texture-size", type=int, default=2048)
    parser.add_argument("--allow-static", action="store_true", help="Only for a temporary unrigged visual preview")
    parser.add_argument("--fallback-reference", choices=common.CLASSES,
                        help="Explicit local weight-transfer fallback; use Meshy native skin if possible")
    parser.add_argument("--overwrite", action="store_true")
    return parser.parse_args(sys.argv[sys.argv.index("--") + 1:])


def used_images(meshes):
    images = set()
    for mesh in meshes:
        for material in mesh.data.materials:
            if not material or not material.use_nodes:
                continue
            for node in material.node_tree.nodes:
                if node.type == "TEX_IMAGE" and node.image is not None:
                    images.add(node.image)
    return sorted(images, key=lambda image: image.name)


def reduce_textures(meshes, max_size):
    changes = []
    for image in used_images(meshes):
        old = tuple(image.size)
        if min(old) <= 0:
            raise ValueError(f"Invalid image: {image.name}")
        if max(old) <= max_size:
            continue
        factor = max_size / max(old)
        target = tuple(max(1, round(value * factor)) for value in old)
        # Keep each material channel's source color space; scale only the
        # representation used by the game. The original is never rewritten.
        image.scale(*target)
        image.pack()
        changes.append({"image": image.name, "source": old, "runtime": tuple(image.size)})
    return changes


def image_dimensions(blob):
    if blob.startswith(b"\x89PNG\r\n\x1a\n"):
        return struct.unpack(">II", blob[16:24])
    if blob.startswith(b"\xff\xd8"):
        index = 2
        while index + 4 < len(blob):
            if blob[index] != 0xff:
                break
            while index < len(blob) and blob[index] == 0xff:
                index += 1
            if index >= len(blob):
                break
            marker = blob[index]
            index += 1
            if marker in (0xd8, 0xd9, 1) or 0xd0 <= marker <= 0xd7:
                continue
            n = int.from_bytes(blob[index:index + 2], "big")
            if n < 2 or index + n > len(blob):
                break
            if marker in (0xc0, 0xc1, 0xc2, 0xc3, 0xc5, 0xc6, 0xc7, 0xc9, 0xca, 0xcb, 0xcd, 0xce, 0xcf):
                height, width = struct.unpack(">HH", blob[index + 3:index + 7])
                return width, height
            index += n
    raise ValueError("Unsupported or corrupt GLB texture encoding; expected embedded PNG/JPEG")


def embedded_texture_sizes(doc, tail):
    result = []
    binary = tail[8:]
    for image in doc.get("images", []):
        if "bufferView" not in image:
            raise ValueError("Output GLB contains a non-embedded texture")
        view = doc["bufferViews"][image["bufferView"]]
        start = view.get("byteOffset", 0)
        size = image_dimensions(binary[start:start + view["byteLength"]])
        result.append({"name": image.get("name", ""), "size": list(size), "bytes": view["byteLength"]})
    return result


def export_static(path, meshes):
    bpy.ops.object.select_all(action="DESELECT")
    for mesh in meshes:
        mesh.select_set(True)
        mesh.animation_data_clear()
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True,
                             export_yup=True, export_animations=False, export_skins=False,
                             export_apply=False)


def main():
    args = options()
    source = args.input.resolve()
    slug = SLUGS[args.index - 1]
    target = (args.output or ROOT / "assets/demo-almas/bestiary_models/roster_v7" /
              f"{args.index:02d}_{slug}.glb").resolve()
    if source == target:
        raise ValueError("Output must differ from source")
    if target.exists() and not args.overwrite:
        raise FileExistsError(f"Output already exists: {target}")
    if args.max_tris < 1000 or args.max_texture_size < 128:
        raise ValueError("Invalid game geometry/texture budget")
    source_doc, source_bin = common.read_glb(source)
    source_maps = common.image_roles(source_doc, source_bin)
    if not any(m["role"] == "baseColorTexture" for m in source_maps):
        raise ValueError("Use the textured Meshy GLB, not the gray preview mesh")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objects = common.import_model(source)
    meshes = [obj for obj in objects if obj.type == "MESH"]
    if not meshes or any(not mesh.data.uv_layers for mesh in meshes):
        raise ValueError("Expected textured humanoid mesh with UVs")
    arms = [obj for obj in objects if obj.type == "ARMATURE"]
    rigs = [arm for arm in arms if common.REQUIRED.issubset(common.canonical_names(arm).values())]
    rig = None
    skin = None
    reference = None
    if rigs:
        if len(rigs) != 1:
            raise ValueError("Expected one anatomical skeleton")
        rig = rigs[0]
        common.rest_pose(rig)
        common.normalize_joint_names(rig, meshes, common.canonical_names(rig))
        method = "native_meshy_skin"
    elif arms:
        raise ValueError("Input has an unsupported skeleton. Keep the original and inspect the rig.")
    elif args.fallback_reference:
        rig, reference = common.transfer_reference_skin(args.fallback_reference, meshes)
        method = "local_reference_skin_transfer_requires_pose_qa"
    elif args.allow_static:
        method = "static_preview_not_animation_ready"
    else:
        raise ValueError("No native skin. Supply the rigged Meshy GLB; static/local weights require an explicit flag.")

    common.reduce_meshes(meshes, args.max_tris)
    resized = reduce_textures(meshes, args.max_texture_size)
    if rig is not None:
        common.normalize_weights(rig, meshes)
        skin = common.skin_metrics(rig, meshes)
        if (not skin["skinned_vertices"] or skin["unweighted_vertices"] or
                skin["max_influences"] > 4 or skin["max_weight_error"] > .002):
            raise ValueError(f"Skin verification failed: {skin}")
        limbs = {name for name in common.REQUIRED if name.startswith(("Left", "Right"))}
        if limbs - skin["bone_influence_counts"].keys():
            raise ValueError("Some primary articulated limbs have no skin weights")
    minimum, maximum = common.mesh_bounds(meshes)
    if maximum.z - minimum.z < .1:
        raise ValueError("Model bounds are invalid")
    target.parent.mkdir(parents=True, exist_ok=True)
    # A hidden, excluded same-volume staging folder prevents the Godot editor
    # from trying to import a half-written GLB while the batch is running.
    with tempfile.TemporaryDirectory(dir=target.parent, prefix=".meshprep-") as scratch:
        temporary = Path(scratch)
        (temporary / ".gdignore").touch()
        temp = temporary / target.name
        if rig is not None:
            common.export_model(temp, rig, meshes)
        else:
            export_static(temp, meshes)
        if not resized:
            common.preserve_exact_embedded_images(source_doc, source_bin, temp)
        doc, binary = common.read_glb(temp)
        maps = common.image_roles(doc, binary)
        if not {m["role"] for m in source_maps}.issubset({m["role"] for m in maps}):
            raise ValueError("A PBR material channel was lost; inspect export")
        texture_sizes = embedded_texture_sizes(doc, binary)
        if any(max(item["size"]) > args.max_texture_size for item in texture_sizes):
            raise ValueError(f"Exported texture exceeded the runtime cap: {texture_sizes}")
        tris = common.triangles(doc)
        if tris > args.max_tris * 1.02:
            raise ValueError(f"Exported triangle budget exceeded: {tris}")
        temp.replace(target)
    report = {
        "index": args.index, "slug": slug, "source": str(source), "output": str(target),
        "source_sha256": common.sha256(source), "output_sha256": common.sha256(target),
        "rig_status": method, "reference_skin": str(reference) if reference else None,
        "source_triangles": common.triangles(source_doc), "runtime_triangles": tris,
        "source_material_maps": source_maps, "runtime_material_maps": maps,
        "texture_changes": resized, "runtime_embedded_images": texture_sizes,
        "rest_bounds": [list(minimum), list(maximum)], "skin": skin,
        "bones": [bone.name for bone in rig.data.bones] if rig else [],
        "finger_bones": [bone.name for bone in rig.data.bones if "Hand" in bone.name and len(bone.name) > 9] if rig else [],
        "manual_pose_qa_required": True,
    }
    target.with_suffix(".json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(f"MONSTER READY FOR POSE QA: {args.index:02d} {slug} | {method} | {tris} tris | {target.stat().st_size} bytes", flush=True)


if __name__ == "__main__":
    main()
