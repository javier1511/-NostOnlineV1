"""Rig the reviewed NostOnline v7 Meshy models using the signed-in official CLI.

No API calls or writes in the default dry run. --execute creates billable rigs;
--poll-only only resumes known rigs. The generation journal remains read-only.
Official references: https://docs.meshy.ai/en/api/rigging,
https://docs.meshy.ai/en/api/pricing, https://docs.meshy.ai/en/api/cli.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import struct
import sys
import tempfile
from pathlib import Path

from meshy_batch_generate import (
    ROOT, DEFAULT_OUT, SETTINGS, BatchError, CliBackend, hash_file, make_roster,
    parse_cli_create, parse_cli_get, run_batch, valid_task_id, verify_glb,
)

CREDITS_PER_RIG = 5
# Meshy API permits 100 MB inline; the official CLI 0.8.8 local media reader
# conservatively limits its inlined files to 50 MiB. Never modify/bypass it.
CLI_INLINE_MAX = 50 * 1024 * 1024
RIG_SCHEMA = 1
RIG_ASSET = "result.rigged_character_glb_url"
RIG_SETTINGS = {"animation_type": "biped", "skeleton_template": "meshyrig"}
NOT_READY = {"WAITING_FOR_MODEL", "OVERSIZE_LOCAL_GLB"}


def heights():
    """Use the existing game roster sizes rather than generic humanoid height."""
    classes = (ROOT / "demo_avatar_display.gd").read_text(encoding="utf-8")
    expected = re.search(r"const HEIGHTS\s*:=\s*\{([^}]+)\}", classes)
    if not expected:
        raise BatchError("Cannot read the existing class height table.")
    values = {int(i): float(h) for i, h in re.findall(r"(\d+)\s*:\s*([\d.]+)", expected[1])}
    names = ("Monje_del_Eclipse", "Impulso", "Espectro", "Arcanista", "Centinela")
    if not all(i in values for i in range(3, 8)):
        raise BatchError("Class height table does not match the current roster.")
    result = {f"classes/{name}": values[i] for i, name in enumerate(names, 3)}
    monsters = (ROOT / "demo_monsters.gd").read_text(encoding="utf-8")
    expected = re.search(r"const MONSTERS\s*:=\s*\[(.*?)\n\]", monsters, re.S)
    if not expected:
        raise BatchError("Cannot read the existing monster height table.")
    rows = re.findall(r'\["([^"]+)"\s*,\s*([\d.]+)\]', expected[1])
    if len(rows) != 18:
        raise BatchError("Monster height table does not have 18 entries.")
    result.update({f"monsters/{i:02d}_{name.replace(' ', '_')}": float(h)
                   for i, (name, h) in enumerate(rows, 1)})
    return result


def generation_assets(generation_dir, allow_no_fingers=False):
    """Build a strictly local plan from the exact reviewed generation roster."""
    roster = make_roster()
    height_map = heights()
    path = generation_dir / "journal.json"
    if path.exists():
        source = json.loads(path.read_text(encoding="utf-8"))
        if source.get("version") != 1 or source.get("settings") != SETTINGS:
            raise BatchError("Source generation journal has unexpected generation settings.")
        source_assets = source.get("assets", [])
        if [(x["id"], x["sha256"]) for x in source_assets] != [(x["id"], x["sha256"]) for x in roster]:
            raise BatchError("Source generation journal does not match the reviewed v7 roster.")
    else:
        source_assets = roster
    result = []
    for asset in source_assets:
        asset_id, group = asset["id"], asset["group"]
        if asset_id not in height_map:
            raise BatchError(f"Missing game height: {asset_id}")
        expected_output = asset_id + ".glb"
        model = generation_dir / expected_output
        # Both source and output must remain in the local project's expected paths.
        try:
            resolved_input = model.resolve().relative_to(ROOT)
            model.resolve().relative_to(generation_dir.resolve())
        except ValueError:
            raise BatchError("Generation directory must stay inside the project.") from None
        config = {**RIG_SETTINGS, "height_meters": height_map[asset_id], "include_fingers": group == "classes"}
        item = {"id": asset_id, "group": group, "input": resolved_input.as_posix(),
                "source_task_id": asset.get("task_id"), "sha256": None, "bytes": 0,
                "rig_settings": config, "source_mode": "local_glb" if group == "classes" else "input_task_id",
                "state": "WAITING_FOR_MODEL", "task_id": None}
        if (asset.get("state") == "SUCCEEDED" and asset.get("output") == expected_output
                and asset.get("output_sha256") and asset.get("task_id") and verify_glb(model)):
            valid_task_id(asset["task_id"])
            sha = hash_file(model)
            if sha != asset["output_sha256"]:
                raise BatchError(f"Source GLB hash does not match generation journal: {asset_id}")
            item.update(sha256=sha, bytes=model.stat().st_size, state="NOT_SUBMITTED")
            if group == "classes" and item["bytes"] > CLI_INLINE_MAX:
                if allow_no_fingers:
                    item["source_mode"] = "input_task_id"
                    item["rig_settings"]["include_fingers"] = False
                    item["note"] = "Explicit oversize fallback to the 24-bone task-id rig; no fingers."
                else:
                    item["state"] = "OVERSIZE_LOCAL_GLB"
        result.append(item)
    return result


def load_rig_state(out, assets):
    path = out / "journal.json"
    if not path.exists():
        return {"version": RIG_SCHEMA, "kind": "rigging", "assets": assets}
    state = json.loads(path.read_text(encoding="utf-8"))
    if state.get("version") != RIG_SCHEMA or state.get("kind") != "rigging":
        raise BatchError("Existing journal has a different rigging schema.")
    rows = state.get("assets", [])
    if [a.get("id") for a in rows] != [a["id"] for a in assets]:
        raise BatchError("Rig roster changed since journal creation.")
    stable_keys = ("id", "group", "input")
    identity_keys = ("source_task_id", "sha256", "source_mode", "rig_settings")
    for i, (old, new) in enumerate(zip(rows, assets)):
        if any(old.get(k) != new.get(k) for k in stable_keys):
            raise BatchError(f"Rig roster identity changed: {old['id']}")
        if old.get("task_id"):
            valid_task_id(old["task_id"])
        elif old.get("state") in NOT_READY:
            # A staged journal contains every asset. Only a row that has never
            # attempted rig creation may acquire its newly downloaded source.
            if any(old.get(k) is not None and old.get(k) != new.get(k) for k in ("source_task_id", "sha256")):
                raise BatchError(f"Previously identified source changed: {old['id']}")
            old_config = old["rig_settings"]
            new_config = new["rig_settings"]
            if any(old_config.get(k) != new_config.get(k) for k in RIG_SETTINGS.keys() | {"height_meters"}):
                raise BatchError(f"Rig skeleton or height changed: {old['id']}")
            rows[i] = new
            continue
        # Accepted, pending, unknown, rejected and other prepared rows retain
        # their operation identity, task ID, retry count and state verbatim.
        if any(old.get(k) != new.get(k) for k in identity_keys):
            raise BatchError(f"Existing rig operation inputs/settings changed: {old['id']}")
    return state


def rigged_skin(path):
    """Verify this GLB actually embeds a skinned character, not a static mesh."""
    if not verify_glb(path):
        return False
    try:
        with path.open("rb") as src:
            src.seek(12)
            length, kind = struct.unpack("<I4s", src.read(8))
            if kind != b"JSON" or not 0 < length <= 64 * 1024 * 1024:
                return False
            manifest = json.loads(src.read(length))
        skins = manifest.get("skins", [])
        return any(s.get("joints") for s in skins) and any("skin" in n and "mesh" in n for n in manifest.get("nodes", []))
    except (OSError, ValueError, struct.error, TypeError, AttributeError):
        return False


class RigCliBackend(CliBackend):
    """Use only official CLI commands, operation IDs and explicit rig asset keys."""

    def operation_id(self, asset):
        identity = {k: asset[k] for k in ("id", "source_task_id", "sha256", "source_mode", "rig_settings")}
        identity["rate_retries"] = asset.get("rate_retries", 0)
        digest = hashlib.sha256(json.dumps(identity, sort_keys=True, separators=(",", ":")).encode()).hexdigest()
        return "nostonline-rig-" + digest

    def create(self, asset):
        operation = self.operation_id(asset)
        existing = self.existing_task_id(operation)
        if existing:
            return existing
        with tempfile.TemporaryDirectory(prefix="nost-meshy-rig-") as temp_dir:
            config = Path(temp_dir) / "rig.json"
            config.write_text(json.dumps(asset["rig_settings"], sort_keys=True), encoding="utf-8")
            if asset["source_mode"] == "local_glb":
                source = ROOT / asset["input"]
                if source.stat().st_size > CLI_INLINE_MAX:
                    raise BatchError("Class GLB exceeds the local CLI upload cap; no automatic downgrade.")
                args = ["--model-url", str(source)]
            else:
                args = ["--input-task-id", valid_task_id(asset["source_task_id"])]
            try:
                doc = self.run(["rigging", "create", *args, "--data", "@" + str(config),
                                "--async", "--operation-id", operation], create=True)
                return parse_cli_create(doc)
            except BatchError:
                recovered = self.existing_task_id(operation)
                if recovered:
                    print(f"Recovered acknowledged rig from CLI journal: {asset['id']}", flush=True)
                    return recovered
                raise

    def get(self, task_id):
        return parse_cli_get(self.run(["rigging", "get", valid_task_id(task_id)]))

    def download(self, task, output):
        self.run(["download", "--resource", "rigging", "--task-id", valid_task_id(task["id"]),
                  "--asset", RIG_ASSET, "--output", str(output)])
        if not rigged_skin(output):
            raise BatchError("Downloaded GLB did not contain a valid skinned character.")


def show_plan(state, out):
    assets = state["assets"]
    print("NostOnline v7 | 5 playable classes + 18 humanoid monsters | Rigging")
    print(f"Cost: {CREDITS_PER_RIG} credits each; {len(assets) * CREDITS_PER_RIG} total, excluding later animation tasks.")
    print("Classes: local GLB + MeshyRig finger bones; monsters: source task ID + 24-bone MeshyRig.")
    print("Official CLI 0.8.8 local-upload cap: 50 MiB (Meshy API inline cap: 100 MB).")
    print("Finger-enabled rigs use meters; default 24-bone rigs use centimeters. Importer must account for this.")
    print(f"Versioned rig output: {out}")
    for asset in assets:
        conf = asset["rig_settings"]
        fingers = "fingers" if conf["include_fingers"] else "24 bones"
        print(f"{asset['id']:<47} {conf['height_meters']:>4.2f} m | {fingers:<8} | "
              f"{asset['bytes']/1024**2:>6.2f} MiB | {asset['state']}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--generation-dir", type=Path, default=DEFAULT_OUT)
    parser.add_argument("--cli", nargs="?", const="meshy", default="meshy")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--execute", action="store_true", help="Submit reviewed rigs (spends credits), and resume existing ones.")
    mode.add_argument("--poll-only", action="store_true", help="Poll and download only existing rig IDs.")
    parser.add_argument("--ready-only", action="store_true",
                        help="Allow staged execution: submit only verified generation GLBs currently ready; rerun to add later models.")
    parser.add_argument("--class-no-fingers-if-oversize", action="store_true",
                        help="Explicitly accept task-ID 24-bone rigs for classes too large for local GLB upload; no fingers.")
    parser.add_argument("--max-inflight", type=int, choices=range(1, 11), default=5, metavar="1..10")
    parser.add_argument("--poll-seconds", type=int, default=25)
    parser.add_argument("--wait-limit", type=int, default=3600, help="Maximum wait in seconds per run; resume is safe.")
    args = parser.parse_args()
    try:
        if args.poll_seconds < 10 or args.wait_limit < 1:
            raise BatchError("Use a poll interval of at least 10 seconds and a positive wait limit.")
        generation_dir = args.generation_dir.resolve()
        out = generation_dir / "rigged"
        assets = generation_assets(generation_dir, args.class_no_fingers_if_oversize)
        state = load_rig_state(out, assets)
        show_plan(state, out)
        blocked = [a for a in state["assets"] if a["state"] in NOT_READY]
        if not args.execute and not args.poll_only:
            print("Dry run only. No API calls, no submissions, no files written.")
            return 0
        if blocked and args.execute and not args.ready_only:
            raise BatchError("Finish and verify all 23 generation GLBs first. For oversize classes, convert a copy locally or explicitly accept the no-fingers fallback; no uploads made.")
        if args.poll_only and not (out / "journal.json").exists():
            raise BatchError("No existing rigging journal to poll.")
        result = run_batch(state, out, RigCliBackend(args.cli), submit=args.execute,
                           inflight_limit=args.max_inflight, poll_seconds=args.poll_seconds,
                           wait_limit=args.wait_limit)
        valid_rigs = sum(rigged_skin(out / (asset["id"] + ".glb")) for asset in state["assets"])
        print(f"Verified skinned GLBs: {valid_rigs}/{len(state['assets'])}")
        if args.ready_only and blocked:
            ready = [a for a in state["assets"] if a["state"] not in NOT_READY]
            print(f"Staged mode: {len(ready)} riggable input(s); {len(blocked)} waiting/oversize. Rerun to refresh the generation journal.")
            return 0 if ready and all(a["state"] == "SUCCEEDED" and rigged_skin(out / (a["id"] + ".glb")) for a in ready) else 2
        return result if valid_rigs == len(state["assets"]) else 2
    except BatchError as error:
        print(str(error), file=sys.stderr)
        return 2
    except (OSError, ValueError, KeyError, TypeError):
        print("Unexpected local I/O or malformed journal; no automatic resubmission.", file=sys.stderr)
        return 2
    except KeyboardInterrupt:
        print("Interrupted; resume with the same journal and flags.", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
