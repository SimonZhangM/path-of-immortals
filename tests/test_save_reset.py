"""Run with python -B and python -B -O. Never open a player's profile."""
import importlib.util
import json
import os
import subprocess
import sys
import tempfile
import unittest
from contextlib import redirect_stdout
from io import StringIO
from pathlib import Path
from unittest.mock import patch

TOOL = Path(__file__).resolve().parents[1] / "tools/reset_qingshihewan_test_save.py"
spec = importlib.util.spec_from_file_location("reset_river", TOOL)
reset = importlib.util.module_from_spec(spec)
spec.loader.exec_module(reset)


class ResetTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.base = Path(temp.name)
        self.source = self.base / "sample save.json"
        work = patch.object(reset, "WORK", self.base / "plans")
        work.start()
        self.addCleanup(work.stop)
        self.sample = {
            "is_test_save": True, "board_id": "base.board.bag",
            "growth": {"realm": 1, "layer": 4, "progress": 7,
                       "resources": {"hp": 99999999, "stamina": 5, "spirit": 10}},
            "encounter_cooldowns": {"other": 7}, "spirit_stones": 203,
        }
        reset.write(self.source, self.sample)
        self.original = self.source.read_bytes()

    def prepare(self):
        with redirect_stdout(StringIO()) as output:
            reset.prepare(self.source)
        self.assertEqual(self.source.read_bytes(), self.original)
        self.work = Path(json.loads(output.getvalue())["work"])
        self.verify = self.work / "verified.json"
        self.candidate = self.work / "candidate.json"
        self.check = {"passed": True, "candidate_sha256": reset.digest(self.candidate.read_bytes())}

    def refuse(self, source=None):
        source = source or self.source
        before = source.read_bytes()
        with self.assertRaises((OSError, ValueError)):
            reset.apply(source, self.work)
        self.assertEqual(before, source.read_bytes())
        self.assertFalse(list(self.base.glob(".qingshi-*")))

    def test_no_implicit_source(self):
        env = dict(os.environ, APPDATA=str(self.base / "roaming"), LOCALAPPDATA=str(self.base / "local"))
        result = subprocess.run([sys.executable, "-B", "-O", str(TOOL)],
                                capture_output=True, cwd=self.base, env=env)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(b"--source", result.stderr)

    def test_marker_and_progress(self):
        for marker in [None, False, "true", 1]:
            reset.write(self.source, dict(self.sample, is_test_save=marker))
            with self.assertRaises(ValueError):
                reset.prepare(self.source)
        for invalid in [{"progress": 10**12}, {"breakthrough_attempt": {}}]:
            reset.write(self.source, dict(self.sample, growth={**self.sample["growth"], **invalid}))
            with self.assertRaises(ValueError):
                reset.prepare(self.source)
        self.assertFalse(reset.WORK.exists())

    def test_missing_failed_or_outdated_verification(self):
        self.prepare()
        self.refuse()
        for check in [[], {}, dict(self.check, passed=False), dict(self.check, passed=1),
                      dict(self.check, candidate_sha256="stale")]:
            reset.write(self.verify, check)
            self.refuse()
        self.assertFalse(list(self.base.glob("*.bak")))

    def test_plan_bound_to_original_and_candidate(self):
        self.prepare()
        reset.write(self.verify, self.check)
        other = self.base / "other.json"
        other.write_bytes(self.original)
        self.refuse(other)
        self.source.write_bytes(self.original + b"\n")
        self.refuse()
        self.source.write_bytes(self.original)
        self.candidate.write_bytes(b'{"unrelated":true}')
        self.refuse()
        # Matching hashes alone must not allow changes outside the reset scope.
        forged = reset.digest(self.candidate.read_bytes())
        plan = self.work / "plan.json"
        reset.write(plan, dict(reset.read(plan), candidate_sha256=forged))
        reset.write(self.verify, dict(self.check, candidate_sha256=forged))
        self.refuse()

    def test_failed_replace_then_retry_and_replay(self):
        _, details = reset.make_candidate(self.original)
        self.sample["encounter_cooldowns"][details["encounters"][0]] = 5
        reset.write(self.source, self.sample)
        self.original = self.source.read_bytes()
        self.prepare()
        reset.write(self.verify, self.check)
        with patch.object(reset.os, "replace", side_effect=OSError("simulated write failure")):
            self.refuse()
        self.assertFalse((self.work / "applied.json").exists())
        with redirect_stdout(StringIO()):
            reset.apply(self.source, self.work)
        receipt = reset.read(self.work / "applied.json")
        self.assertEqual(Path(receipt["backup"]).read_bytes(), self.original)
        self.assertEqual(self.source.read_bytes(), self.candidate.read_bytes())
        result = reset.read(self.source)
        self.assertEqual(result["encounter_cooldowns"], {"other": 7})
        self.assertEqual(result["growth"]["resources"]["hp"], details["maxima"]["hp"] * 100)
        self.assertEqual(result["growth"]["resources"]["stamina"], 5)
        self.assertEqual(result["growth"]["progress"], 7)
        self.assertEqual(result["spirit_stones"], 203)
        self.refuse()
        self.source.write_bytes(self.original)
        self.refuse()


if __name__ == "__main__":
    unittest.main()
