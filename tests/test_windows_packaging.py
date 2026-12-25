"""Check the Windows publication gate without a Godot installation or player data."""
import json
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import Mock, patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools" / "packaging"))
import build_windows as build


class WindowsPackaging(unittest.TestCase):
    def setUp(self):
        scratch = tempfile.TemporaryDirectory(prefix="pack test ")
        self.addCleanup(scratch.cleanup)
        self.stage = Path(scratch.name)
        self.source = self.stage / "probe.json"

    def test_bad_data_never_passes(self):
        for data in ('{"x":1', '{"nested":{"a":1,"a":2}}', '[NaN]', '["res://missing.png"]'):
            with self.subTest(data=data), self.assertRaisesRegex(ValueError, "probe.json"):
                self.source.write_text(data, encoding="utf-8")
                build.check_data(self.stage)

    def test_formation_key_is_not_the_sidebar_asset(self):
        directory = self.stage / "data" / "ui"
        directory.mkdir(parents=True)
        (directory / "map_inventory.json").write_text(
            '{"formation_icons":[{"icon":"res://old.key","sidebar_icon":"res://real.png"}]}',
            encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "real.png"):
            build.check_data(self.stage)
        (self.stage / "real.png").touch()
        build.check_data(self.stage)

    def test_certificate_exception_is_narrow(self):
        error = ("ERROR: Failed to read the root certificate store.\n"
                 "   at: get_system_ca_certificates (platform/windows/os_windows.cpp:2582)\n")
        fallback = "Loaded builtin CA certificates\n"
        build.check_log(error + fallback, "test")
        for text in (error, error.replace("get_system", "other") + fallback,
                     error + fallback + "ERROR: resource missing", "SCRIPT ERROR: parse failed"):
            with self.subTest(text=text), self.assertRaises(RuntimeError):
                build.check_log(text, "test")

    def test_engine_needs_exit_code_and_clean_complete_logs(self):
        log = self.stage / "launch.log"
        command = [sys.executable, "-c", "print('Godot Engine v4.7')"]
        env = build.isolated_env(self.stage / "profile")
        with self.assertRaises(subprocess.CalledProcessError):
            build.run_engine([*command[:2], "raise SystemExit(2)"], env, self.stage, log, 20)
        with self.assertRaisesRegex(RuntimeError, "Incomplete"):
            build.run_engine(command, env, self.stage, log, 20, marker="PACK CHECK OK")
        with self.assertRaisesRegex(RuntimeError, "Missing launch"):
            build.run_engine(command, env, self.stage, log, 20, launch=True)
        native = log.with_suffix(".engine.log")
        native.write_text("ERROR: failed at startup", encoding="utf-8")
        with self.assertRaisesRegex(RuntimeError, "failed at startup"):
            build.run_engine(command, env, self.stage, log, 20, launch=True)

    @patch.object(build.time, "sleep")
    def test_only_transient_rename_errors_retry(self, sleep):
        target = self.stage / "player"
        candidate = Mock()
        busy = PermissionError()
        busy.winerror = 5
        candidate.rename.side_effect = [busy, None]
        build.publish(candidate, target)
        self.assertEqual(candidate.rename.call_count, 2)
        sleep.assert_called_once()
        candidate.rename.side_effect = busy
        with self.assertRaises(PermissionError):
            build.publish(candidate, target)
        self.assertEqual(candidate.rename.call_count, 8)
        target.mkdir()
        with self.assertRaises(FileExistsError):
            build.publish(candidate, target)
        self.assertEqual(candidate.rename.call_count, 8)

    def test_release_naming_and_project_configuration(self):
        self.assertEqual(build.PACKAGE_FOLDER, "苍澜界")
        self.assertEqual(build.EXECUTABLE_NAME, "CanglanRealm.exe")
        self.assertEqual(build.PLAYER_DATA_DIR, "苍澜界")
        sample = (
            "[application]\n\n"
            'config/name="苍澜界"\n'
            'run/main_scene="res://scenes/maps/session_start.tscn"\n'
            "config/use_custom_user_dir=false\n"
            'config/custom_user_dir_name="Godot/app_userdata/Path of Immortals"\n\n'
            "[autoload]\n"
        )
        patched = build.configure_project(sample, "试玩版 v0.1.0")
        self.assertIn('run/main_scene="res://scenes/entry/start_menu.tscn"', patched)
        self.assertIn("config/use_custom_user_dir=true", patched)
        self.assertIn('config/custom_user_dir_name="苍澜界"', patched)
        self.assertIn('config/version="试玩版 v0.1.0"', patched)
        self.assertLess(patched.index('config/version="试玩版 v0.1.0"'), patched.index("[autoload]"))
        updated = build.configure_project(patched, "试玩版 v0.2.0")
        self.assertEqual(updated.count("config/version="), 1)
        self.assertIn('config/version="试玩版 v0.2.0"', updated)
        with self.assertRaises(RuntimeError):
            build.configure_project("[autoload]\n", "试玩版 v0.1.0")
        with self.assertRaises(ValueError):
            build.configure_project(sample, "   ")

    def test_read_release_version_and_required_licenses(self):
        root = Path(__file__).resolve().parents[1]
        self.assertEqual(build.read_release_version(root), "试玩版 v0.1.0")
        ui_dir = self.stage / "data" / "ui"
        ui_dir.mkdir(parents=True)
        (ui_dir / "start_menu.json").write_text('{"version": ""}', encoding="utf-8")
        with self.assertRaises(ValueError):
            build.read_release_version(self.stage)
        licenses = root / "tools" / "packaging" / "licenses"
        build.check_licenses(licenses)
        harmony = (licenses / "HarmonyOS-Sans-LICENSE.txt").read_bytes()
        self.assertNotIn(b"\x00", harmony)
        harmony_text = harmony.decode("utf-8")
        self.assertIn("Copyright 2021 Huawei Device Co., Ltd.", harmony_text)
        self.assertIn("HarmonyOS Sans Fonts License Agreement", harmony_text)
        noto_text = (licenses / "Noto-Color-Emoji-OFL.txt").read_text(encoding="utf-8")
        self.assertIn("SIL Open Font License", noto_text)
        self.assertIn("Google Inc.", noto_text)
        empty_licenses = self.stage / "licenses"
        empty_licenses.mkdir()
        with self.assertRaises(FileNotFoundError):
            build.check_licenses(empty_licenses)

    def copy_enemy_data(self):
        data = Path(__file__).resolve().parents[1] / "data"
        for name in ("enemies", "achievements"):
            shutil.copytree(data / name, self.stage / "data" / name)
        return self.stage / "data/achievements/catalog.json"

    def test_prune_dev_files_removes_preview_scenes_and_test_dummy(self):
        catalog = self.copy_enemy_data()
        expected = build.read_json(catalog)
        del expected["enemy_rules"]["base.test.dummy"]
        for rel in build.EXCLUDED_RUNTIME_FILES:
            for suffix in ("", ".uid", ".import"):
                path = self.stage / (rel + suffix)
                path.parent.mkdir(parents=True, exist_ok=True)
                if not path.exists():
                    path.write_text("dev", encoding="utf-8")
        keep = self.stage / "data" / "ui" / "technique_progress_preview.json"
        keep.parent.mkdir(parents=True, exist_ok=True)
        keep.write_text("{}", encoding="utf-8")
        removed = build.prune_dev_files(self.stage)
        self.assertEqual(len(removed), len(build.EXCLUDED_RUNTIME_FILES) * 3)
        for rel in build.EXCLUDED_RUNTIME_FILES:
            self.assertFalse((self.stage / rel).exists())
            self.assertFalse((self.stage / (rel + ".uid")).exists())
            self.assertFalse((self.stage / (rel + ".import")).exists())
        self.assertTrue(keep.is_file())
        self.assertEqual(build.read_json(catalog), expected)
        enemies = {build.read_json(f)["id"] for f in (self.stage / "data/enemies").glob("*.json")}
        self.assertEqual(enemies, set(expected["enemy_rules"]))
        self.assertIn("base.enemy.shilianmukui", enemies)
        self.assertFalse(expected["enemy_rules"]["base.enemy.shilianmukui"]["counts"])
        self.assertEqual(build.prune_dev_files(self.stage), [])

    def test_pruning_never_hides_bad_input_or_drops_a_real_enemy(self):
        catalog = self.copy_enemy_data()
        dummy = self.stage / "data/enemies/test_dummy.json"
        original = build.read_json(catalog)
        catalog.write_text('{"enemy_rules":{},"enemy_rules":{}}', encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "duplicate JSON key"):
            build.prune_dev_files(self.stage)
        catalog.write_text(json.dumps(original), encoding="utf-8")
        dummy.write_text('{"id":"base.enemy.shilianmukui"}', encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "base.test.dummy"):
            build.prune_dev_files(self.stage)
        self.assertTrue(dummy.is_file())
        self.assertEqual(build.read_json(catalog), original)
        dummy.write_text('{"id":"base.test.dummy"}', encoding="utf-8")
        original["enemy_rules"]["base.test.dummy"]["counts"] = True
        catalog.write_text(json.dumps(original), encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "base.test.dummy"):
            build.prune_dev_files(self.stage)
        self.assertTrue(dummy.is_file())

    def test_clean_import_defers_only_gui_theme_and_restores_even_on_failure(self):
        config = self.stage / "project.godot"
        first = b'[gui]\r\n'
        theme = b'theme/custom="res://data/ui/global_tooltip_theme.tres"\r\n'
        tail = b'theme/default_font_multichannel_signed_distance_field=true\r\n[other]\r\n' + theme
        original = first + theme + tail
        config.write_bytes(original)

        def inspect(cmd, env, cwd, log, timeout):
            self.assertEqual(cmd[-1], "--import")
            self.assertEqual(config.read_bytes(), first + tail)
            if fail:
                raise RuntimeError("import failed")

        with patch.object(build, "run_engine", side_effect=inspect):
            for fail in (False, True):
                if fail:
                    with self.assertRaisesRegex(RuntimeError, "import failed"):
                        build.import_resources("editor", self.stage, {}, self.source)
                else:
                    build.import_resources("editor", self.stage, {}, self.source)
                self.assertEqual(config.read_bytes(), original)

    def test_resume_uses_only_the_new_save_and_its_indexes_and_fails_on_rewrite(self):
        files = {"manual_save_03.json", "save_slots.json", "last_game_session.json"}
        seen = []

        def inspect(cmd, env, cwd, log, timeout, marker):
            mode = cmd[-1]
            user = Path(env["APPDATA"]) / build.PLAYER_DATA_DIR
            self.assertEqual(marker, "PACK SESSION OK " + mode)
            self.assertEqual(Path(env["CANG_LAN_PACK_TEST_DIR"]), user)
            self.assertNotIn(user, seen)
            seen.append(user)
            if mode == "create":
                user.mkdir()
                for name in files | {"live_session.json", "quick_save.json"}:
                    (user / name).write_bytes(b"original")
            else:
                self.assertEqual({f.name for f in user.iterdir()}, files)
                (user / "manual_save_03.json").write_bytes(b"changed")

        with patch.object(build, "run_engine", side_effect=inspect):
            with self.assertRaisesRegex(RuntimeError, "modified manual_save_03"):
                build.check_sessions("editor", self.source, self.stage, self.stage)
        self.assertEqual(len(seen), 2)


if __name__ == "__main__":
    unittest.main()
