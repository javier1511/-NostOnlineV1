"""Independently compare downloaded Meshy GLBs and processed runtime GLBs.

Does not import them in Blender or write to any model or player profile. It
verifies source PBR channels and image payloads in the actual GLB containers,
not merely the importer's own report. Run with --class-name for staged tests.
"""

from argparse import ArgumentParser
import hashlib
import io
import json
from pathlib import Path
import struct
from typing import Any

from PIL import Image, ImageChops, ImageStat

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "design/animation-lab/meshy-roster-v7-exports/rigged/classes"
RUNTIME = ROOT / "assets/demo-almas/class_models/roster_v7"
QA = ROOT / "design/animation-lab/meshy-roster-v7-qa"
CLASSES = {
    "Monje_del_Eclipse": "monje_eclipse",
    "Impulso": "impulso",
    "Espectro": "espectro",
    "Arcanista": "arcanista",
    "Centinela": "centinela",
}


def file_sha(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def read_glb(path: Path) -> tuple[dict, bytes]:
    data = path.read_bytes()
    assert len(data) > 20
    magic, version, total = struct.unpack_from("<4sII", data)
    assert (magic, version, total) == (b"glTF", 2, len(data)), f"Malformed {path}"
    offset = 12
    chunks = {}
    while offset < len(data):
        length, code = struct.unpack_from("<I4s", data, offset)
        offset += 8
        assert offset + length <= len(data)
        chunks[code] = data[offset:offset+length]
        offset += length
    return json.loads(chunks[b"JSON"]), chunks[b"BIN\0"]


def texture_slots(doc: dict, blob: bytes) -> dict[tuple[int, str], tuple[dict, bytes]]:
    slots = {}
    for index, material in enumerate(doc.get("materials", [])):
        roles = dict(material.get("pbrMetallicRoughness", {}))
        roles.update({role: material[role] for role in (
            "normalTexture", "occlusionTexture", "emissiveTexture") if role in material})
        for role, entry in roles.items():
            if not role.endswith("Texture") or not isinstance(entry, dict):
                continue
            texture = doc["textures"][entry["index"]]
            source = doc["images"][texture["source"]]
            view = doc["bufferViews"][source["bufferView"]]
            assert view.get("buffer", 0) == 0
            start = view.get("byteOffset", 0)
            content = blob[start:start+view["byteLength"]]
            assert len(content) == view["byteLength"]
            with Image.open(io.BytesIO(content)) as image:
                metadata = {"role": role, "material": material.get("name", ""),
                            "size": list(image.size), "name": source.get("name", ""),
                            "sha256": hashlib.sha256(content).hexdigest()}
            slots[index, role] = metadata, content
    return slots


def geometry(doc: dict) -> dict[str, Any]:
    counts = {"triangles": 0, "vertices": 0, "skinned_primitives": 0, "primitives": 0}
    for mesh in doc.get("meshes", []):
        for primitive in mesh.get("primitives", []):
            attrs = primitive["attributes"]
            vertices = doc["accessors"][attrs["POSITION"]]["count"]
            indices = doc["accessors"][primitive["indices"]]["count"] if "indices" in primitive else vertices
            assert primitive.get("mode", 4) == 4
            counts["triangles"] += indices // 3
            counts["vertices"] += vertices
            counts["primitives"] += 1
            if "JOINTS_0" in attrs and "WEIGHTS_0" in attrs:
                counts["skinned_primitives"] += 1
    counts["skin_joint_names"] = [
        doc["nodes"][index].get("name", "") for skin in doc.get("skins", []) for index in skin["joints"]]
    return counts


def texture_comparison(original, prepared) -> dict:
    src, a = original
    dst, b = prepared
    result = {"source": src, "runtime": dst, "exact_bytes": a == b}
    if a == b:
        result["visual_map_preserved"] = True
        return result
    with Image.open(io.BytesIO(a)) as aa, Image.open(io.BytesIO(b)) as bb:
        # A losslessly re-encoded image is allowed. Small source-map
        # compression changes are disclosed rather than called identical.
        if aa.size == bb.size:
            diff = ImageChops.difference(aa.convert("RGB"), bb.convert("RGB"))
            mean = max(ImageStat.Stat(diff).mean)
            result["maximum_channel_mean_delta_8bit"] = mean
            result["visual_map_preserved"] = mean < 0.75
        else:
            result["visual_map_preserved"] = False
    return result


def audit(name: str) -> dict:
    source = RAW / (name + ".glb")
    destination = RUNTIME / (CLASSES[name] + ".glb")
    result = {"class": name, "source_path": str(source), "runtime_path": str(destination), "errors": []}
    errors = result["errors"]
    if not source.exists() or not destination.exists():
        errors.append("Source or prepared model not yet available")
        return result
    try:
        src_doc, src_blob = read_glb(source)
        dst_doc, dst_blob = read_glb(destination)
        src_maps, dst_maps = texture_slots(src_doc, src_blob), texture_slots(dst_doc, dst_blob)
        compared = []
        for key, src in src_maps.items():
            # The new mesh can reorder materials during export, but it must
            # retain the real original texture in the corresponding role.
            matches = [dst for candidate, dst in dst_maps.items() if candidate[1] == key[1] and dst[0]["sha256"] == src[0]["sha256"]]
            if not matches:
                matches = [dst_maps[key]] if key in dst_maps else [dst for k, dst in dst_maps.items() if k[1] == key[1]]
            if not matches:
                errors.append(f"Missing original PBR channel: {key}")
                continue
            comparison = texture_comparison(src, matches[0])
            compared.append(comparison)
            if not comparison["visual_map_preserved"]:
                errors.append(f"Original map changed substantially: {key}")
        if not any(key[1] == "baseColorTexture" for key in src_maps):
            errors.append("Textured source required")
        a, b = geometry(src_doc), geometry(dst_doc)
        if b["skinned_primitives"] < 1 or len(b["skin_joint_names"]) < 22:
            errors.append("Prepared mesh has no suitable character skin")
        result.update({"source_sha256": file_sha(source), "runtime_sha256": file_sha(destination),
                       "source_geometry": a, "runtime_geometry": b,
                       "retained_triangle_ratio": b["triangles"] / max(a["triangles"], 1),
                       "texture_comparisons": compared})
    except (AssertionError, KeyError, OSError, ValueError, struct.error) as error:
        errors.append(f"Malformed or unusable GLB: {error}")
    return result


def main() -> int:
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--class-name", choices=list(CLASSES))
    args = parser.parse_args()
    names = [args.class_name] if args.class_name else list(CLASSES)
    records = [audit(name) for name in names]
    success = all(not row["errors"] for row in records)
    QA.mkdir(parents=True, exist_ok=True)
    suffix = "-" + args.class_name if args.class_name else ""
    (QA / f"qa-original-textures{suffix}.json").write_text(
        json.dumps({"pass": success, "models": records}, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    for row in records:
        comparisons = row.get("texture_comparisons", [])
        print(f'{row["class"]}: {"PASS" if not row["errors"] else "FAIL"}; '
              f'{sum(x["exact_bytes"] for x in comparisons)}/{len(comparisons)} exact PBR maps; '
              f'{row.get("runtime_geometry", {}).get("triangles", 0)} runtime triangles; {row["errors"]}')
    return 0 if success else 1


if __name__ == "__main__":
    raise SystemExit(main())
