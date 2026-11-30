"""Offline tests for rig payloads, operation recovery and GLB validation."""
import copy
import json
import struct
import tempfile
import unittest
from pathlib import Path

from meshy_batch_generate import BatchError, ROOT
from meshy_batch_rig import RigCliBackend, RIG_ASSET, rigged_skin, heights, load_rig_state


TASK = "018b314a-a1b5-716d-c222-2f1776f7f579"
SOURCE = "01a22da0-b392-715b-9e1a-88eee01dec0b"
WINDOWS_TEARDOWN = 3221226505


def write_glb(path, skin=True):
    body = {"asset": {"version": "2.0"}, "nodes": [{"mesh": 0, "skin": 0}]}
    if skin:
        body["skins"] = [{"joints": [0]}]
    content = json.dumps(body).encode()
    content += b" " * ((-len(content)) % 4)
    path.write_bytes(struct.pack("<4sII", b"glTF", 2, 20 + len(content))
                     + struct.pack("<I4s", len(content), b"JSON") + content)


class FakeRigCLI(RigCliBackend):
    def __init__(self, *, ambiguous=False, recovered=False):
        self.ambiguous = ambiguous
        self.recovered = recovered
        self.calls = []
        self.config = None
        self.operation = None

    def invoke(self, args):
        self.calls.append(args)
        if args[:2] == ["operations", "show"]:
            if self.recovered:
                return WINDOWS_TEARDOWN, {"ok": True, "result": {"operation": {
                    "operation_id": args[2], "state": "accepted", "task_id": TASK}}}
            return 5, {"ok": False, "error": {"code": "not_found"}}
        if args[:2] == ["rigging", "create"]:
            self.config = json.loads(Path(args[args.index("--data") + 1][1:]).read_text())
            if self.ambiguous:
                self.recovered = True
                return WINDOWS_TEARDOWN, None
            return WINDOWS_TEARDOWN, {"ok": True, "result": {"submission": {"state": "accepted", "task_id": TASK}}}
        if args[:2] == ["rigging", "get"]:
            return WINDOWS_TEARDOWN, {"ok": True, "result": {"task": {"id": TASK, "status": "SUCCEEDED", "progress": 100}}}
        if args[0] == "download":
            assert args[args.index("--asset") + 1] == RIG_ASSET
            write_glb(Path(args[args.index("--output") + 1]))
            return WINDOWS_TEARDOWN, {"ok": True, "result": {}}
        raise AssertionError(args)


class RigTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(dir=ROOT)
        self.addCleanup(self.temp.cleanup)
        self.input = Path(self.temp.name) / "dummy.glb"
        write_glb(self.input, skin=False)
        self.asset = {"id": "classes/Monje_del_Eclipse", "source_task_id": SOURCE,
                      "sha256": "a" * 64, "source_mode": "local_glb", "input": self.input.relative_to(ROOT).as_posix(),
                      "rig_settings": {"animation_type": "biped", "skeleton_template": "meshyrig",
                                       "height_meters": 1.90, "include_fingers": True}}

    def test_classes_local_glb(self):
        backend = FakeRigCLI()
        self.assertEqual(backend.create(self.asset), TASK)
        create = backend.calls[-1]
        self.assertIn("--model-url", create)
        self.assertNotIn("--input-task-id", create)
        self.assertTrue(backend.config["include_fingers"])
        self.assertEqual(backend.config["height_meters"], 1.90)

    def test_monsters_task_id(self):
        backend = FakeRigCLI()
        self.asset["id"] = "monsters/01_Litoptero_de_Alba"
        self.asset["source_mode"] = "input_task_id"
        self.asset["rig_settings"]["include_fingers"] = False
        self.assertEqual(backend.create(self.asset), TASK)
        self.assertIn("--input-task-id", backend.calls[-1])
        self.assertNotIn("--model-url", backend.calls[-1])
        self.assertFalse(backend.config["include_fingers"])

    def test_ambiguous_create_recovers_exactly_once(self):
        backend = FakeRigCLI(ambiguous=True)
        self.assertEqual(backend.create(self.asset), TASK)
        self.assertEqual(backend.create(self.asset), TASK)
        self.assertEqual(sum(call[:2] == ["rigging", "create"] for call in backend.calls), 1)

    def test_rigged_download(self):
        backend = FakeRigCLI()
        task = backend.get(TASK)
        self.assertEqual(task["id"], TASK)
        output = Path(self.temp.name) / "rig.glb"
        backend.download(task, output)
        self.assertTrue(rigged_skin(output))
        self.assertFalse(rigged_skin(self.input))

    def test_heights(self):
        values = heights()
        self.assertEqual(len(values), 23)
        self.assertEqual(values["classes/Monje_del_Eclipse"], 1.90)
        self.assertEqual(values["monsters/18_Coloso_de_Forja"], 2.80)

    def test_staged_journal_refresh_preserves_existing_task(self):
        out = Path(self.temp.name) / "rigged"
        out.mkdir()
        first = {**self.asset, "group": "classes", "state": "ACCEPTED", "task_id": TASK, "rate_retries": 1}
        second = {**self.asset, "id": "classes/Impulso", "group": "classes", "state": "WAITING_FOR_MODEL",
                  "task_id": None, "source_task_id": None, "sha256": None}
        old = {"version": 1, "kind": "rigging", "assets": [first, second]}
        (out / "journal.json").write_text(json.dumps(old))
        fresh = copy.deepcopy(old["assets"])
        fresh[0].update(state="NOT_SUBMITTED", task_id=None, rate_retries=0)
        fresh[1].update(state="NOT_SUBMITTED", source_task_id=SOURCE, sha256="b" * 64)
        state = load_rig_state(out, fresh)
        self.assertEqual(state["assets"][0], first)
        self.assertEqual(state["assets"][1]["state"], "NOT_SUBMITTED")
        self.assertEqual(state["assets"][1]["source_task_id"], SOURCE)
        self.assertEqual(json.loads((out / "journal.json").read_text()), old)  # dry merge never writes
        fresh[0]["sha256"] = "c" * 64
        with self.assertRaises(BatchError):
            load_rig_state(out, fresh)


if __name__ == "__main__":
    unittest.main()
