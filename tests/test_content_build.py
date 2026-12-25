"""Regression tests for content publication. Never publish into the source project."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from content_build import Build
from content_dialogue import dialogue_rows, validate_update


class Publication(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="content test ")
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name).resolve()
        self.batch = Build(self.root)
        self.a, self.b = self.root / "a", self.root / "b"
        for path in (self.a, self.b):
            path.write_bytes(b"original")
            self.batch.stage(path, "changed")

    def test_second_replace_fails(self):
        replace = os.replace

        def fail_second(src, dest):
            if dest == self.b:
                raise PermissionError(dest)
            replace(src, dest)

        with patch("content_build.os.replace", side_effect=fail_second):
            with self.assertRaises(PermissionError):
                self.batch.publish(self.batch.outputs)
        self.assertEqual({self.a, self.b}, set(self.root.iterdir()))
        for path in (self.a, self.b):
            self.assertEqual(path.read_bytes(), b"original")

    def test_concurrent_source_change(self):
        source = self.root / "draft.md"
        source.write_bytes(b"before")
        self.batch.read_text(source)
        source.write_bytes(b"newer")
        with self.assertRaisesRegex(ValueError, "changed during"):
            self.batch.publish(self.batch.outputs)
        self.assertEqual(self.a.read_bytes(), b"original")
        self.assertEqual(source.read_bytes(), b"newer")

    def test_cursor_and_missing_ending(self):
        with self.assertRaises(ValueError):
            list(dialogue_rows("**主角:**“方管事好。”", {"主角"}))
        for filename in ["data/dialogues/fangzhili_mission.json", "data/quests/character_outings.json"]:
            path = ROOT / filename
            text = path.read_text(encoding="utf-8")
            old, new = json.loads(text), json.loads(text)
            if "segments" in new:
                new["segments"]["base.dialogue.fangzhili_mission.commission.01"]["lines"].pop()
            else:
                del new["quests"]["quest.character.gushujiyuan"]["scenes"]["return"]
            with self.assertRaises(ValueError):
                validate_update(path, old, new)


class Compilers(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        temp = tempfile.TemporaryDirectory(prefix="compiler test ")
        cls.addClassCleanup(temp.cleanup)
        cls.project = Path(temp.name).resolve() / "project"
        for path in ["tools", "data", "docs/sources"]:
            shutil.copytree(ROOT/path, cls.project/path, ignore=shutil.ignore_patterns("__pycache__"))
        md = "docs/equipment-resource-costs-confirmed.md"
        shutil.copyfile(ROOT/md, cls.project/md)

    def run_tool(self, tool, *args, success=False):
        result = subprocess.run([sys.executable, "-B", f"tools/build_{tool}.py", *args],
                                cwd=self.project, capture_output=True, timeout=25,
                                env={**os.environ, "PYTHONUTF8": "1"})
        self.assertEqual(result.returncode == 0, success, result.stderr.decode("utf-8", "replace"))

    def test_costs(self):
        self.run_tool("resource_costs", success=True)
        path = self.project/"data/equipment/resource_costs.json"
        original = path.read_bytes()
        self.addCleanup(path.write_bytes, original)
        path.unlink()
        self.run_tool("resource_costs", "--check")
        self.assertFalse(path.exists())
        for field, value in [("status", "pending"), ("spirit_cost", "2"), ("spirit_cost", True)]:
            source = json.loads(original)
            if field == "status":
                source[field] = value
            else:
                next(iter(source["items"].values()))["stages"][0][field] = value
            path.write_text(json.dumps(source), encoding="utf-8")
            self.run_tool("resource_costs", "--write")
        path.write_bytes(original)
        self.run_tool("resource_costs", "--chek")

    def test_incomplete_recipe_sources(self):
        self.run_tool("enhancement_recipes", success=True)
        published = self.project/"data/equipment/enhancement_recipes.json"
        original = published.read_bytes()
        self.addCleanup(published.write_bytes, original)
        for name in ["data/equipment/expansion_recipes.json", "data/equipment/addition_recipes.json",
                     "docs/sources/fanpin-enhancement-completion-20261118.json"]:
            source = self.project/name
            data = source.read_bytes()
            source.unlink()
            try:
                self.run_tool("enhancement_recipes", "--write")
                self.assertEqual(original, published.read_bytes())
            finally:
                source.write_bytes(data)
        recipes = json.loads(original)
        del recipes["recipes"]["base.map_item.talisman_zhenweifu"]
        published.write_text(json.dumps(recipes), encoding="utf-8")
        self.run_tool("enhancement_recipes", "--check")
        self.run_tool("enhancement_recipes", "--write", success=True)
        self.assertEqual(json.loads(original), json.loads(published.read_bytes()))

    def test_enemy_scope(self):
        published = self.project/"data/equipment/functional_descriptions.json"
        original = published.read_bytes()
        self.addCleanup(published.write_bytes, original)
        self.run_tool("functional_descriptions", "--enemy=tieeyanhuan", "--write", success=True)
        self.assertEqual(original, published.read_bytes())
        current = json.loads(original)
        del current["items"]["base.organ.biyetengling_biwenlingye"]
        published.write_text(json.dumps(current), encoding="utf-8")
        self.run_tool("functional_descriptions", "--enemy-only", "--check")


if __name__ == "__main__":
    unittest.main()
