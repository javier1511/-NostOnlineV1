"""Audit real downloaded monster GLBs; optionally compare their optimized copies."""
import argparse
import importlib.util
import json
from pathlib import Path


HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
SPEC = importlib.util.spec_from_file_location("glb_audit", HERE / "audit_meshy_roster_v7_sources.py")
audit = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(audit)
SOURCE = ROOT / "design/animation-lab/meshy-roster-v7-exports/monsters"
RIGGED = SOURCE.parent / "rigged/monsters"
RUNTIME = ROOT / "assets/demo-almas/bestiary_models/roster_v7"
QA = ROOT / "design/animation-lab/meshy-roster-v7-qa/monsters-source"


def inspect(path):
    doc, blob = audit.read_glb(path)
    geometry = audit.geometry(doc)
    textures = [m for m, _ in audit.texture_slots(doc, blob).values()]
    return {"file": str(path), "bytes": path.stat().st_size, "sha256": audit.file_sha(path),
            "geometry": geometry, "PBR": textures,
            "has_skin": bool(geometry["skinned_primitives"]),
            "has_textures": {"baseColorTexture", "normalTexture", "metallicRoughnessTexture"}.issubset({m["role"] for m in textures})}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=QA / "sources-audit.json")
    args = parser.parse_args()
    def completed(folder):
        return sorted(p for p in folder.glob("*.glb") if ".partial." not in p.name and ".working." not in p.name)
    sources = completed(SOURCE)
    rigged = {p.name.casefold(): p for p in completed(RIGGED)}
    runtime = {p.name.casefold(): p for p in completed(RUNTIME)}
    rows = []
    for source in sources:
        name = source.name.casefold()
        try:
            row = {"model": source.stem, "source": inspect(source),
                   "rigged": inspect(rigged[name]) if name in rigged else None,
                   "runtime": inspect(runtime[name]) if name in runtime else None}
            rows.append(row)
        except (ValueError, OSError, AssertionError) as error:
            rows.append({"model": source.stem, "error": str(error)})
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps({"source_count": len(sources), "expected_count": 18,
                                       "rigged_count": len(rigged), "runtime_count": len(runtime),
                                       "models": rows}, indent=2) + "\n", encoding="utf-8")
    for row in rows:
        if "error" in row:
            print(f"{row['model']} | FAILED: {row['error']}")
            continue
        doc = row["source"]
        print(f"{row['model']} | {doc['geometry']['triangles']:,} triangles | PBR={doc['has_textures']} | rig={row['rigged'] is not None} | runtime={row['runtime'] is not None}")


if __name__ == "__main__":
    main()
