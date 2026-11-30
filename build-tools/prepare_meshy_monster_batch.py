"""Process all completed native-rig Meshy monster downloads not yet converted.

Does not contact Meshy, wait for downloads, overwrite outputs, or change game
activation. Use normal Python; the importer runs inside Blender.
"""
from argparse import ArgumentParser
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import subprocess
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
SRC = ROOT / "design/animation-lab/meshy-roster-v7-exports/rigged/monsters"
DST = ROOT / "assets/demo-almas/bestiary_models/roster_v7"
QA = ROOT / "design/animation-lab/meshy-roster-v7-qa/monsters-runtime"


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--blender", type=Path, default=Path(r"C:\Program Files\Blender Foundation\Blender 5.3\blender.exe"))
    parser.add_argument("--indexes", type=int, nargs="+", default=range(1, 19))
    parser.add_argument("--jobs", type=int, choices=(1, 2, 3), default=1,
                        help="Independent Blender processes; choose based on free RAM")
    args = parser.parse_args()
    if not args.blender.is_file():
        raise FileNotFoundError(args.blender)
    QA.mkdir(parents=True, exist_ok=True)
    pending = []
    for source in sorted(SRC.glob("*.glb")):
        if ".partial." in source.name or not source.name[:2].isdigit():
            continue
        index = int(source.name[:2])
        if index not in args.indexes:
            continue
        output = DST / source.name.lower()
        if output.exists():
            continue
        pending.append((source, index, output))

    def process(task):
        source, index, output = task
        log = QA / ("prepare-" + source.stem + ".log")
        with log.open("w", encoding="utf-8") as stream:
            result = subprocess.run([str(args.blender), "-b", "--python", str(HERE / "prepare_meshy_monster_model.py"),
                                     "--", "--index", str(index), "--input", str(source)], stdout=stream,
                                    stderr=subprocess.STDOUT, cwd=ROOT)
        lines = log.read_text(encoding="utf-8", errors="replace").splitlines()
        if result.returncode != 0 or not output.exists():
            print("FAILED", source.name, "\n".join(lines[-8:]), flush=True)
            return source.name
        print(next((line for line in lines if "MONSTER READY" in line), f"READY {output.name}"), flush=True)
        return None

    with ThreadPoolExecutor(max_workers=args.jobs) as executor:
        failures = [failure for failure in executor.map(process, pending) if failure is not None]
    return bool(failures)


if __name__ == "__main__":
    sys.exit(main())
