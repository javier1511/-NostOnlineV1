"""Prepare/generate the 23 reviewed NostOnline images with the official Meshy API.

Default is entirely offline. Sending images or creating billable tasks requires
--execute; --poll-only retrieves only already journaled tasks. Authentication
uses either an existing Meshy CLI sign-in or MESHY_API_KEY in the environment.
Official references: https://docs.meshy.ai/en/api/image-to-3d,
https://docs.meshy.ai/en/api/cli, https://docs.meshy.ai/en/api/pricing,
https://docs.meshy.ai/en/api/rate-limits.
"""
from __future__ import annotations

import argparse
import base64
import hashlib
import json
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CLASS_DIR = ROOT / "design/animation-lab/active-roster/conceptos-v3-ligeros"
MONSTER_DIR = ROOT / "design/animation-lab/bestiary-v3/conceptos-relojeria-v6"
DEFAULT_OUT = ROOT / "design/animation-lab/meshy-roster-v7-exports"
CLASSES = ("Monje_del_Eclipse", "Impulso", "Espectro", "Arcanista", "Centinela")
SETTINGS = {
    "model_type": "standard", "ai_model": "meshy-7.1", "geometry_resolution": "4k",
    "should_texture": True, "texture_model": "meshy-7", "texture_resolution": "4k",
    "enable_pbr": True, "should_remesh": True, "topology": "quad",
    "target_polycount": 100000, "save_pre_remeshed_model": True,
    "pose_mode": "a-pose", "target_formats": ["glb"], "image_enhancement": False,
}
# Meshy API pricing: 30 credits with 4K textures plus 5 for Ultra geometry.
ESTIMATED_CREDITS_PER_MODEL = 35
API_URL = "https://api.meshy.ai/openapi/v1/image-to-3d"
FINAL = {"SUCCEEDED", "FAILED", "CANCELED"}
UNKNOWN = {"SUBMITTING", "SUBMIT_UNKNOWN"}
TASK_ID = re.compile(r"^[a-zA-Z0-9-]{12,128}$")


class BatchError(RuntimeError):
    """Only sanitized messages; never carry credentials or signed URL bodies."""


class Rejected(BatchError):
    """Provider definitively declined a create request."""


class RateLimited(Rejected):
    """Provider definitively returned 429; safe to postpone and try again."""


def valid_task_id(value):
    if not isinstance(value, str) or not TASK_ID.fullmatch(value):
        raise BatchError("The response did not contain a recognizable task ID.")
    return value


def hash_file(path):
    digest = hashlib.sha256()
    with path.open("rb") as src:
        for chunk in iter(lambda: src.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def input_info(group, path):
    if not path.is_file() or path.is_symlink():
        raise BatchError(f"Missing regular input file: {path.name}")
    if path.stat().st_size > 20_000_000:
        raise BatchError(f"PNG exceeds Meshy's 20 MB input limit: {path.name}")
    with path.open("rb") as file:
        head = file.read(24)
    if len(head) != 24 or head[:8] != b"\x89PNG\r\n\x1a\n" or head[12:16] != b"IHDR":
        raise BatchError(f"Invalid PNG header: {path.name}")
    width, height = struct.unpack(">II", head[16:24])
    if (width, height) != (1024, 1536):
        raise BatchError(f"Unexpected dimensions for {path.name}: {width} x {height}")
    return {
        "id": f"{group}/{path.stem}", "group": group,
        "input": path.relative_to(ROOT).as_posix(), "sha256": hash_file(path),
        "bytes": path.stat().st_size, "state": "NOT_SUBMITTED", "task_id": None,
    }


def make_roster():
    assets = [input_info("classes", CLASS_DIR / (name + ".png")) for name in CLASSES]
    monsters = sorted(MONSTER_DIR.glob("[0-9][0-9]_*.png"))
    if [int(p.name[:2]) for p in monsters] != list(range(1, 19)):
        raise BatchError("Expected exactly the reviewed 18 numbered monsters (01-18).")
    assets += [input_info("monsters", p) for p in monsters]
    if len(assets) != 23:
        raise BatchError("Expected exactly 23 assets.")
    return assets


def atomic_json(path, obj):
    path.parent.mkdir(parents=True, exist_ok=True)
    temp = path.with_suffix(path.suffix + ".tmp")
    with temp.open("w", encoding="utf-8", newline="\n") as out:
        json.dump(obj, out, ensure_ascii=False, indent=2, sort_keys=True)
        out.write("\n")
        out.flush()
        os.fsync(out.fileno())
    temp.replace(path)


def load_state(out, assets, create=False):
    path = out / "journal.json"
    if not path.exists():
        return {"version": 1, "settings": SETTINGS, "assets": assets}
    state = json.loads(path.read_text(encoding="utf-8"))
    if state.get("version") != 1 or state.get("settings") != SETTINGS:
        raise BatchError("Existing journal uses different generation settings. Do not reuse it.")
    expected = [(a["id"], a["sha256"]) for a in assets]
    found = [(a["id"], a["sha256"]) for a in state["assets"]]
    if expected != found:
        raise BatchError("Input list or image hashes changed since the journal was created.")
    for a in state["assets"]:
        if a.get("task_id"):
            valid_task_id(a["task_id"])
    return state


def verify_glb(path):
    if not path.is_file() or path.is_symlink():
        return False
    size = path.stat().st_size
    if size < 20:
        return False
    with path.open("rb") as src:
        hdr = src.read(12)
    magic, version, declared = struct.unpack("<4sII", hdr)
    return magic == b"glTF" and version == 2 and declared == size


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        raise BatchError("Unexpected API redirect; not sending credentials elsewhere.")


class ApiBackend:
    def __init__(self):
        self.key = os.environ.get("MESHY_API_KEY", "").strip()
        if not self.key:
            raise BatchError("MESHY_API_KEY is missing. Use an existing official Meshy CLI sign-in or set it locally.")
        self.opener = urllib.request.build_opener(NoRedirect())

    def request(self, method, task_id=None, payload=None):
        url = API_URL + ("/" + valid_task_id(task_id) if task_id else "")
        req = urllib.request.Request(url, data=json.dumps(payload).encode("utf-8") if payload is not None else None,
            method=method, headers={"Authorization": "Bearer " + self.key, "Accept": "application/json",
                                    "Content-Type": "application/json"})
        try:
            with self.opener.open(req, timeout=120) as response:
                return json.load(response)
        except urllib.error.HTTPError as exc:
            if method == "POST" and exc.code == 429:
                raise RateLimited("Meshy rate/concurrency limit reached (HTTP 429).") from None
            if method == "POST" and exc.code in {400, 401, 402, 403, 404, 413, 422, 429}:
                raise Rejected(f"Meshy rejected the creation request (HTTP {exc.code}).") from None
            raise BatchError(f"Meshy {method} returned HTTP {exc.code}.") from None
        except (OSError, ValueError, urllib.error.URLError):
            raise BatchError(f"Meshy {method} network or response error.") from None

    def create(self, asset):
        img = (ROOT / asset["input"]).read_bytes()
        result = self.request("POST", payload={**SETTINGS,
            "image_url": "data:image/png;base64," + base64.b64encode(img).decode("ascii")})
        return valid_task_id(result.get("result"))

    def get(self, task_id):
        return self.request("GET", task_id)

    def download(self, task, output):
        url = task.get("model_urls", {}).get("glb", "")
        parts = urllib.parse.urlsplit(url)
        if parts.scheme != "https" or parts.hostname != "assets.meshy.ai" or parts.username or parts.password:
            raise BatchError("Meshy did not return the expected official HTTPS GLB download URL.")
        # Asset-download request contains no API authentication header. Do not log URL.
        try:
            with self.opener.open(urllib.request.Request(url), timeout=180) as src, output.open("wb") as dst:
                shutil.copyfileobj(src, dst, length=1024 * 1024)
        except (OSError, urllib.error.URLError):
            raise BatchError("Could not download the GLB. Resume polling to obtain a fresh URL.") from None


def parse_cli_create(doc):
    result = doc.get("result") or {}
    submission = result.get("submission") or {}
    # The CLI may report a local/output error even though Meshy accepted the
    # POST; this is an acknowledged task, not a failed creation. See the CLI's
    # official operation journal and exit-code contract.
    if doc.get("ok") is not True and submission.get("state") != "accepted":
        raise BatchError("Meshy CLI did not acknowledge a submitted task.")
    return valid_task_id(submission.get("task_id") or result.get("task_id"))


def parse_cli_get(doc):
    if doc.get("ok") is not True:
        raise BatchError("Meshy CLI could not retrieve task state.")
    task = doc.get("result", {}).get("task", {})
    task_id = valid_task_id(task.get("task_id", task.get("id")))
    # Never preserve raw task JSON or signed URLs in our journal.
    return {"id": task_id, "status": task.get("status"), "progress": task.get("progress"),
            "consumed_credits": task.get("consumed_credits")}


class CliBackend:
    def __init__(self, executable):
        path = Path(executable)
        resolved = str(path.resolve()) if path.is_file() else (
            shutil.which(executable + ".cmd") if os.name == "nt" and not path.suffix else None)
        resolved = resolved or shutil.which(executable)
        if not resolved:
            raise BatchError("Official 'meshy' CLI executable not found. Verify installation and sign-in.")
        self.exe = resolved

    def invoke(self, args):
        # stdout/stderr may contain signed asset URLs. Keep both private, then parse
        # only known task fields. The CLI's own documented operation-ID journal
        # is a second defense against accidental duplicate submissions.
        try:
            proc = subprocess.run([self.exe, *args, "--format", "json"], capture_output=True,
                                  encoding="utf-8", errors="replace", timeout=300, check=False)
        except (OSError, subprocess.TimeoutExpired):
            raise BatchError("Meshy CLI execution or timeout error.") from None
        try:
            doc = json.loads(proc.stdout.lstrip("\ufeff"))
        except ValueError:
            doc = None
        return proc.returncode, doc

    def run(self, args, create=False):
        code, doc = self.invoke(args)
        if create and isinstance(doc, dict):
            try:
                parse_cli_create(doc)
            except BatchError:
                pass
            else:
                return doc
        # Some Windows CLI executions emit the complete success envelope, then
        # fail in native process teardown. Trust a valid success response rather
        # than the teardown exit code. get()/run_batch check the exact task ID,
        # and run_batch separately verifies the downloaded binary GLB.
        if not create and isinstance(doc, dict) and doc.get("ok") is True:
            return doc
        if code:
            if create and code == 6:
                raise RateLimited("Meshy CLI rate/concurrency limit reached (exit 6).")
            if create and code in {2, 3, 4, 9}:
                raise Rejected(f"Meshy CLI refused to create the task (exit {code}).")
            raise BatchError(f"Meshy CLI command incomplete (exit {code}).")
        if not isinstance(doc, dict):
            raise BatchError("Meshy CLI returned unexpected JSON.")
        return doc

    def operation_id(self, asset):
        settings = json.dumps(SETTINGS, sort_keys=True, separators=(",", ":"))
        operation = hashlib.sha256((asset["id"] + asset["sha256"] + settings + str(asset.get("rate_retries", 0))).encode()).hexdigest()
        return "nostonline-" + operation

    def operation_record(self, operation_id):
        """Read the official CLI's local journal, with no API request."""
        code, doc = self.invoke(["operations", "show", operation_id])
        if code == 5 and isinstance(doc, dict) and (doc.get("error") or {}).get("code") == "not_found":
            return None
        if not isinstance(doc, dict) or doc.get("ok") is not True:
            raise BatchError("Cannot read official CLI operation journal; no automatic resubmission.")
        record = (doc.get("result") or {}).get("operation") or {}
        if record.get("operation_id") != operation_id:
            raise BatchError("Unexpected CLI operation journal record.")
        # Retain no raw provider response or credential information.
        return {"state": record.get("state"), "task_id": record.get("task_id"), "http_status": record.get("http_status")}

    def existing_task_id(self, operation_id):
        record = self.operation_record(operation_id)
        if record is None:
            return None
        status = record["state"]
        if status == "accepted":
            return valid_task_id(record["task_id"])
        if status == "rejected" and record["http_status"] == 429:
            raise RateLimited("Meshy confirmed that the prior operation was rejected with 429.")
        if status in {"rejected", "not_submitted"}:
            raise Rejected("Meshy CLI journal confirms that this operation was not accepted.")
        raise BatchError("CLI operation is unresolved; do not create again until reconciled.")

    def create(self, asset):
        settings = json.dumps(SETTINGS, sort_keys=True, separators=(",", ":"))
        operation = self.operation_id(asset)
        existing = self.existing_task_id(operation)
        if existing:
            return existing
        # The installed CLI documents --data @file.json for API fields omitted by
        # convenience flags (e.g., standard-model remesh and save_pre_remeshed_model).
        with tempfile.TemporaryDirectory(prefix="nost-meshy-") as temp_dir:
            config = Path(temp_dir) / "settings.json"
            config.write_text(settings, encoding="utf-8")
            try:
                result = self.run(["image-to-3d", "create", "--image-url", str(ROOT / asset["input"]),
                    "--model-type", "standard", "--geometry-resolution", "4k", "--should-texture", "true",
                    "--texture-model", "meshy-7", "--texture-resolution", "4k", "--enable-pbr", "true",
                    "--pose-mode", "a-pose", "--image-enhancement", "false", "--target-formats", "glb",
                    "--data", "@" + str(config), "--async", "--operation-id", operation], create=True)
                return parse_cli_create(result)
            except BatchError:
                # A malformed stdout response or non-zero exit does NOT imply
                # no task was created. Consult the CLI's verified local record.
                recovered = self.existing_task_id(operation)
                if recovered:
                    print(f"Recovered acknowledged task from CLI operation journal: {asset['id']}", flush=True)
                    return recovered
                raise

    def get(self, task_id):
        return parse_cli_get(self.run(["image-to-3d", "get", valid_task_id(task_id)]))

    def download(self, task, output):
        # A file output saves exactly the GLB, without an auxiliary raw meta.json.
        self.run(["image-to-3d", "get", valid_task_id(task["id"]), "--output", str(output)])


def show_plan(state, out):
    print("NostOnline | 5 classes + 18 clockwork humanoid monsters")
    print("Quality: Meshy 7.1, Ultra 4K geometry, 4K PBR textures, quad remesh (~100k faces), A-pose, GLB.")
    print("The source pre-remesh GLB is retained in Meshy when available; local output is the remeshed GLB.")
    print(f"Estimated per model: {ESTIMATED_CREDITS_PER_MODEL} API credits; total: {len(state['assets'])*ESTIMATED_CREDITS_PER_MODEL}. Excludes any later rigging.")
    print(f"Versioned output: {out}")
    for n, asset in enumerate(state["assets"], 1):
        print(f"{n:02d}. {asset['id']:<48} {asset['bytes']/1024/1024:5.2f} MiB | {asset['state']}")


def run_batch(state, out, backend, *, submit, inflight_limit, poll_seconds, wait_limit, retry_rejected=False):
    journal = out / "journal.json"
    assets = state["assets"]
    out.mkdir(parents=True, exist_ok=True)
    (out / ".gdignore").touch(exist_ok=True)
    start = time.monotonic()
    atomic_json(journal, state)
    for asset in assets:
        if asset["state"] in UNKNOWN:
            if isinstance(backend, CliBackend):
                try:
                    task_id = backend.existing_task_id(backend.operation_id(asset))
                except BatchError:
                    task_id = None
                if task_id:
                    asset["task_id"] = task_id
                    asset["state"] = "ACCEPTED"
                    asset["note"] = "Recovered acknowledged task from official CLI operation journal."
                    atomic_json(journal, state)
                    print(f"Recovered {asset['id']}: {task_id}", flush=True)
                    continue
            print(f"Submission not reconciled: {asset['id']}. Check Meshy task list before proceeding.")
            submit = False
    if retry_rejected:
        for asset in assets:
            if asset["state"] == "REJECTED":
                asset["state"] = "NOT_SUBMITTED"
        atomic_json(journal, state)
    while True:
        active = sum(bool(a["task_id"]) and a["state"] not in FINAL for a in assets)
        if submit:
            for asset in assets:
                if active >= inflight_limit:
                    break
                if asset["state"] != "NOT_SUBMITTED":
                    continue
                if hash_file(ROOT / asset["input"]) != asset["sha256"]:
                    raise BatchError(f"Image changed before upload: {asset['id']}")
                asset["state"] = "SUBMITTING"
                atomic_json(journal, state)  # write before a billable POST
                try:
                    asset["task_id"] = backend.create(asset)
                    asset["state"] = "PENDING"
                    active += 1
                    print(f"Created {asset['id']}: {asset['task_id']}", flush=True)
                except RateLimited as exc:
                    # A definitive 429 did not create the task. Back off this
                    # cycle, allow running tasks to finish, and use a new CLI
                    # operation only for this verified rejection.
                    retries = int(asset.get("rate_retries", 0)) + 1
                    asset["rate_retries"] = retries
                    asset["state"] = "NOT_SUBMITTED" if retries <= 3 else "REJECTED"
                    asset["note"] = str(exc)
                    atomic_json(journal, state)
                    print(f"{asset['id']}: {exc} Backoff ({retries}/3).", flush=True)
                    if retries > 3:
                        submit = False
                    break
                except Rejected as exc:
                    asset["state"] = "REJECTED"
                    asset["note"] = str(exc)
                    print(f"{asset['id']}: {exc} New submissions stopped; existing tasks still tracked.", flush=True)
                    submit = False
                except (BatchError, KeyboardInterrupt):
                    asset["state"] = "SUBMIT_UNKNOWN"
                    asset["note"] = "Creation outcome uncertain. Reconcile in official Meshy task list."
                    atomic_json(journal, state)
                    raise BatchError(f"Uncertain creation outcome for {asset['id']}; no automated retry.") from None
                atomic_json(journal, state)
                if not submit:
                    break
        unfinished = False
        for asset in assets:
            task_id = asset.get("task_id")
            if not task_id or asset["state"] in {"FAILED", "CANCELED"}:
                continue
            final_path = out / (asset["id"] + ".glb")
            if asset["state"] == "SUCCEEDED" and verify_glb(final_path):
                continue
            unfinished = True
            try:
                task = backend.get(task_id)
                if task.get("id", task.get("task_id")) != task_id:
                    raise BatchError("Unexpected task ID in Meshy response.")
                status = task.get("status")
                if status not in FINAL | {"PENDING", "IN_PROGRESS"}:
                    raise BatchError("Unknown Meshy task status.")
                if asset["state"] != status or asset.get("progress") != task.get("progress"):
                    print(f"{asset['id']}: {status} ({task.get('progress', '?')}%)", flush=True)
                asset["state"] = status
                asset["progress"] = task.get("progress") if isinstance(task.get("progress"), (int, float)) else None
                credits = task.get("consumed_credits")
                if isinstance(credits, (int, float)):
                    asset["consumed_credits"] = credits
                atomic_json(journal, state)
                if status == "SUCCEEDED":
                    final_path.parent.mkdir(parents=True, exist_ok=True)
                    staging = final_path.with_name(final_path.stem + ".partial.glb")
                    if staging.exists():
                        staging.unlink()  # only our own incomplete temporary file
                    backend.download(task, staging)
                    if not verify_glb(staging):
                        raise BatchError("Downloaded file is not a complete glTF 2.0 GLB.")
                    if final_path.exists():
                        raise BatchError("Refusing to overwrite an existing local GLB; inspect it first.")
                    staging.replace(final_path)
                    asset["output"] = final_path.relative_to(out).as_posix()
                    asset["output_sha256"] = hash_file(final_path)
                    print(f"Saved {asset['output']}", flush=True)
                elif status in {"FAILED", "CANCELED"}:
                    asset["note"] = "Terminal provider state; no automatic recreation."
                atomic_json(journal, state)
            except BatchError as exc:
                print(f"{asset['id']}: {exc} Resume will continue the same task.", flush=True)
        pending = submit and any(a["state"] == "NOT_SUBMITTED" for a in assets)
        if not unfinished and not pending:
            break
        if time.monotonic() - start >= wait_limit:
            print("Wait limit reached. Remote tasks continue; rerun to resume from this journal.", flush=True)
            break
        time.sleep(poll_seconds)
    completed = sum(a["state"] == "SUCCEEDED" and verify_glb(out / (a["id"] + ".glb")) for a in assets)
    print(f"Verified local GLBs: {completed}/{len(assets)}")
    return 0 if completed == len(assets) else 2


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=DEFAULT_OUT)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--execute", action="store_true", help="Send the reviewed images and resume generation (uses credits).")
    mode.add_argument("--poll-only", action="store_true", help="Track/download existing task IDs only; never create a task.")
    parser.add_argument("--cli", nargs="?", const="meshy", help="Use an installed official Meshy CLI already signed in, optionally give its path.")
    parser.add_argument("--max-inflight", type=int, default=5, choices=range(1, 11), metavar="1..10")
    parser.add_argument("--poll-seconds", type=int, default=25, choices=range(5, 61), metavar="5..60")
    parser.add_argument("--wait-minutes", type=int, default=60, choices=range(1, 181), metavar="1..180")
    parser.add_argument("--retry-rejected", action="store_true", help="Reconsider only definitively rejected POSTs; never unknown outcomes.")
    args = parser.parse_args()
    try:
        out = args.output.resolve()
        if ROOT not in out.parents:
            raise BatchError("Output must be a versioned directory within the project.")
        assets = make_roster()
        state = load_state(out, assets)
        show_plan(state, out)
        if not (args.execute or args.poll_only):
            print("DRY RUN: no network requests, no credential reads, no credits spent.")
            return 0
        backend = CliBackend(args.cli) if args.cli else ApiBackend()
        if args.retry_rejected and args.cli:
            # The CLI's operation IDs are locally idempotent. Leave rejected
            # outcomes recorded instead of generating a new operation ID blindly.
            raise BatchError("CLI rejected operations need explicit reconciliation before another create attempt.")
        return run_batch(state, out, backend, submit=args.execute, inflight_limit=args.max_inflight,
                         poll_seconds=args.poll_seconds, wait_limit=args.wait_minutes * 60,
                         retry_rejected=args.retry_rejected)
    except KeyboardInterrupt:
        print("Interrupted. The journal preserves all acknowledged task IDs.", file=sys.stderr)
        return 130
    except (BatchError, json.JSONDecodeError, OSError) as exc:
        # Avoid exposing OS exceptions containing confidential remote input/URLs.
        print(str(exc) if isinstance(exc, BatchError) else "Local file or JSON error; check the roster and journal.", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
