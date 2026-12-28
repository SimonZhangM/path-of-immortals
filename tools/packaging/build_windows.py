"""Build the local Windows playtest from an isolated copy of the runtime project."""
import argparse
import json
import os
import re
import shutil
import subprocess
import tempfile
import time
from datetime import datetime
from pathlib import Path


PACKAGE_FOLDER = "苍澜界"
EXECUTABLE_NAME = "CanglanRealm.exe"
PLAYER_DATA_DIR = "苍澜界"
START_SCENE = "res://scenes/entry/start_menu.tscn"
DUMMY_PATH = "data/enemies/test_dummy.json"
DUMMY_ID = "base.test.dummy"
REQUIRED_LICENSES = (
    "Audio-Credits.txt",
    "Godot-COPYRIGHT.txt",
    "Godot-LICENSE.txt",
    "HarmonyOS-Sans-LICENSE.txt",
    "Noto-Color-Emoji-OFL.txt",
)
EXCLUDED_RUNTIME_FILES = (
    DUMMY_PATH,
    "assets/victory-song2.mp3",
    "scenes/main/cultivation_preview.tscn",
    "scenes/maps/gathering_preview.tscn",
    "scripts/map/map_gathering_preview.gd",
)

CERT_ERROR = re.compile(
    r"^ERROR: Failed to read the root certificate store\.\n"
    r"[ \t]+at: get_system_ca_certificates \(platform/windows/os_windows\.cpp:\d+\)$", re.M)


def unique_object(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"duplicate JSON key {key!r}")
        result[key] = value
    return result


def reject_constant(value):
    raise ValueError(f"invalid JSON number {value}")


def references(value):
    if isinstance(value, dict):
        for child in value.values():
            yield from references(child)
    elif isinstance(value, list):
        for child in value:
            yield from references(child)
    elif isinstance(value, str) and value.startswith("res://"):
        if value == "res://assets/UI-start-dice-%02d.webp":
            yield from (value % n for n in range(1, 7))
        else:
            yield value


def read_json(path):
    try:
        return json.loads(path.read_text(encoding="utf-8-sig"),
                          object_pairs_hook=unique_object, parse_constant=reject_constant)
    except ValueError as error:
        raise ValueError(f"{path}: {error}") from error


def check_data(stage):
    # Use the exact resource path, even on a case-insensitive build host.
    paths = {"res://" + file.relative_to(stage).as_posix()
             for file in stage.rglob("*") if file.is_file()}
    sources = sorted(path for path in paths if path.endswith(".json"))
    if not sources:
        raise ValueError("No runtime JSON files")
    for source in sources:
        data = read_json(stage / source[6:])
        if source == "res://data/ui/map_inventory.json":
            # These legacy icon strings identify formation types in saves.
            # The actual rendered sidebar_icon must exist.
            for row in data.get("formation_icons", []):
                row.pop("icon", None)
        for ref in references(data):
            if ref not in paths:
                raise ValueError(f"{source}: missing resource {ref}")
    print(f"Checked {len(sources)} runtime JSON files", flush=True)


def check_log(text, label):
    if "Loaded builtin CA certificates" in text.splitlines():
        text = CERT_ERROR.sub("", text)
    for line in text.splitlines():
        if re.search(r"ERROR:|FAIL:|FATAL:", line):
            raise RuntimeError(f"{label}: {line.strip()}")


def run_engine(command, env, cwd, log, timeout, *, launch=False, marker=None):
    # GUI export templates can write only to the engine log, even when
    # subprocess stdout/stderr are redirected. Preserve both channels.
    native = log.with_suffix(".engine.log")
    if launch:
        command = [*command, "--log-file", str(native)]
    errors = log.with_suffix(".stderr.log")
    with log.open("wb") as output, errors.open("wb") as stderr:
        result = subprocess.run(command, env=env, cwd=cwd, stdout=output,
                                stderr=stderr, timeout=timeout)
    result.check_returncode()
    text = log.read_text(encoding="utf-8", errors="replace")
    text += "\n" + errors.read_text(encoding="utf-8", errors="replace")
    if launch:
        if not native.is_file() or not native.stat().st_size:
            raise RuntimeError(f"Missing launch log: {native}")
        text += "\n" + native.read_text(encoding="utf-8", errors="replace")
    check_log(text, log)
    if "Godot Engine v" not in text or (marker and marker not in text):
        raise RuntimeError(f"Incomplete engine check: {log}")


def isolated_env(directory):
    env = os.environ.copy()
    for key in ("APPDATA", "LOCALAPPDATA", "USERPROFILE", "HOME", "TEMP", "TMP"):
        folder = directory / key
        folder.mkdir(parents=True)
        env[key] = str(folder)
    return env


def read_release_version(stage):
    source = stage / "data" / "ui" / "start_menu.json"
    data = read_json(source)
    version = str(data.get("version", "")).strip() if isinstance(data, dict) else ""
    if not version:
        raise ValueError("data/ui/start_menu.json: missing non-empty version")
    return version


def configure_project(config, version):
    if not isinstance(version, str) or not version.strip():
        raise ValueError("Release version must be non-empty")
    required = {
        "run/main_scene": json.dumps(START_SCENE, ensure_ascii=False),
        "config/use_custom_user_dir": "true",
        "config/custom_user_dir_name": json.dumps(PLAYER_DATA_DIR, ensure_ascii=False),
    }
    version_line = "config/version=" + json.dumps(version.strip(), ensure_ascii=False)
    lines = config.splitlines()
    out = []
    in_application = False
    saw_application = False
    version_written = False
    for line in lines:
        stripped = line.strip()
        if stripped.startswith("[") and stripped.endswith("]"):
            if in_application and not version_written:
                insert_at = len(out)
                while insert_at > 0 and not out[insert_at - 1].strip():
                    insert_at -= 1
                out.insert(insert_at, version_line)
                version_written = True
            in_application = stripped == "[application]"
            saw_application = saw_application or in_application
            out.append(line)
            continue
        if in_application:
            key = line.partition("=")[0]
            if key in required:
                line = key + "=" + required.pop(key)
            elif key == "config/version":
                line = version_line
                version_written = True
        out.append(line)
    if not saw_application:
        raise RuntimeError("Missing [application] section in project.godot")
    if in_application and not version_written:
        insert_at = len(out)
        while insert_at > 0 and not out[insert_at - 1].strip():
            insert_at -= 1
        out.insert(insert_at, version_line)
        version_written = True
    if required:
        raise RuntimeError(f"Missing project settings: {list(required)}")
    return "\n".join(out) + "\n"


def import_resources(editor, stage, env, log):
    # Godot initializes the GUI theme before creating imported fontdata on a
    # clean build. Defer only that setting, never suppress resource errors.
    path = stage / "project.godot"
    release = path.read_bytes()
    bootstrap = []
    section = ""
    for line in release.splitlines(keepends=True):
        key = line.strip()
        if key.startswith(b"[") and key.endswith(b"]"):
            section = key
        if section == b"[gui]" and key.partition(b"=")[0].strip() == b"theme/custom":
            continue
        bootstrap.append(line)
    try:
        path.write_bytes(b"".join(bootstrap))
        run_engine([editor, "--headless", "--verbose", "--path", stage, "--import"],
                   env, stage, log, 1200)
    finally:
        path.write_bytes(release)


def check_licenses(directory):
    missing = [
        name for name in REQUIRED_LICENSES
        if not (directory / name).is_file() or not (directory / name).stat().st_size
    ]
    if missing:
        raise FileNotFoundError(f"Missing required license files in {directory}: {missing}")


def prune_dev_files(stage):
    # Read strictly before rewriting JSON so a duplicate key cannot disappear.
    catalog_path = stage / "data/achievements/catalog.json"
    catalog = read_json(catalog_path)
    rules = catalog.get("enemy_rules") if isinstance(catalog, dict) else None
    if not isinstance(rules, dict):
        raise ValueError(f"{catalog_path}: missing enemy_rules")
    dummy = stage / DUMMY_PATH
    if dummy.is_file() or DUMMY_ID in rules:
        enemy = read_json(dummy) if dummy.is_file() else None
        rule = rules.get(DUMMY_ID)
        if (not isinstance(enemy, dict) or enemy.get("id") != DUMMY_ID
                or not isinstance(rule, dict) or rule.get("species") != DUMMY_ID
                or rule.get("counts") is not False or rule.get("can_attack") is not False):
            raise ValueError(f"Unexpected test enemy or achievement rule: {DUMMY_ID}")
        del rules[DUMMY_ID]
        catalog_path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2,
                                           allow_nan=False) + "\n", encoding="utf-8", newline="\n")
    removed = []
    for relative in EXCLUDED_RUNTIME_FILES:
        for suffix in ("", ".uid", ".import"):
            target = stage / (relative + suffix)
            if target.is_file():
                target.unlink()
                removed.append(relative + suffix)
    return removed


def check_sessions(editor, pck, scratch, logs):
    # Independent processes and profiles. Only the visible save and its indexes
    # travel to the second run, never the live session or settings.
    validator = Path(__file__).with_name("check_windows_session.gd")
    files = ("manual_save_03.json", "save_slots.json", "last_game_session.json")
    snapshots = {}
    for mode in ("create", "resume"):
        env = isolated_env(scratch / mode)
        user = Path(env["APPDATA"]) / PLAYER_DATA_DIR
        env["CANG_LAN_PACK_TEST_DIR"] = str(user)
        if mode == "resume":
            user.mkdir()
            for name, data in snapshots.items():
                (user / name).write_bytes(data)
        run_engine([editor, "--headless", "--verbose", "--main-pack", pck,
                    "--script", validator, "--", mode],
                   env, pck.parent, logs / (mode + ".log"), 120,
                   marker=f"PACK SESSION OK {mode}")
        for name in files:
            data = (user / name).read_bytes()
            if not data or (mode == "resume" and snapshots[name] != data):
                raise RuntimeError(f"Empty or modified {name} after {mode}")
            snapshots[name] = data


def publish(candidate, destination):
    for attempt in range(6):
        if destination.exists():
            raise FileExistsError(destination)
        try:
            candidate.rename(destination)
            return
        except OSError as error:
            if getattr(error, "winerror", None) not in (5, 32, 33) or attempt == 5:
                raise
            time.sleep(0.1 * (attempt + 1))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("editor", type=Path, help="Path to the Godot Windows editor")
    args = parser.parse_args()
    editor = args.editor.resolve(strict=True)
    root = Path(__file__).resolve().parents[2]
    licenses_dir = Path(__file__).with_name("licenses")
    check_licenses(licenses_dir)
    work = root / "builds" / "windows-local"
    work.mkdir(parents=True, exist_ok=True)
    (work.parent / ".gdignore").touch()
    stamp = datetime.now().strftime("%Y%m%d-%H%M%S-%f")
    logs = work / "logs" / stamp
    logs.mkdir(parents=True)
    with tempfile.TemporaryDirectory(prefix="stage-", dir=work) as temporary:
        scratch = Path(temporary).resolve()
        if scratch.parent != work.resolve():
            raise RuntimeError("Unexpected staging path")
        stage = scratch / "project"
        stage.mkdir()
        env = isolated_env(scratch / "editor")
        # Copy only Windows templates, never editor settings or player data.
        templates = Path("Godot/export_templates")
        source = work / "tools" / "profile" / templates
        if not source.is_dir():
            source = Path(os.environ["APPDATA"]) / templates
        for file in source.glob("*/windows_*x86_64*.exe"):
            target = Path(env["APPDATA"]) / templates / file.parent.name / file.name
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(file, target)
        for folder in ("assets", "scenes", "scripts", "data"):
            shutil.copytree(root / folder, stage / folder, ignore=shutil.ignore_patterns("*.md"))
        prune_dev_files(stage)
        version = read_release_version(stage)
        config = (root / "project.godot").read_text(encoding="utf-8")
        # The package has its own entry point, release version and saves, independent of F5.
        (stage / "project.godot").write_text(
            configure_project(config, version), encoding="utf-8")
        shutil.copyfile(Path(__file__).with_name("export_presets.cfg"), stage / "export_presets.cfg")
        check_data(stage)
        candidate = scratch / "candidate"
        candidate.mkdir()
        exe = candidate / EXECUTABLE_NAME
        pck = exe.with_suffix(".pck")
        import_resources(editor, stage, env, logs / "import.log")
        run_engine([editor, "--headless", "--verbose", "--path", stage,
                    "--export-release", "Windows Local", str(exe)],
                   env, stage, logs / "export.log", 1200)
        for file in (exe, pck):
            if not file.is_file() or not file.stat().st_size:
                raise RuntimeError(f"Missing export: {file.name}")
        validator = Path(__file__).with_name("check_windows_pack.gd")
        run_engine([editor, "--headless", "--verbose", "--main-pack", pck, "--script", validator],
                   isolated_env(scratch / "check"), candidate, logs / "pack.log", 120,
                   marker="PACK CHECK OK")
        check_sessions(editor, pck, scratch, logs)
        run_engine([exe, "--headless", "--verbose", "--max-fps", "60", "--quit-after", "450"],
                   isolated_env(scratch / "launch"), candidate, logs / "launch.log", 120,
                   launch=True)
        # The Windows resource editor can leave its unsigned intermediate beside the EXE.
        exe.with_suffix(".exe.truncated").unlink(missing_ok=True)
        shutil.copytree(licenses_dir, candidate / "licenses")
        destination = work / "player" / stamp / PACKAGE_FOLDER
        destination.parent.mkdir(parents=True, exist_ok=True)
        publish(candidate, destination)
        print(destination / exe.name, flush=True)


if __name__ == "__main__":
    main()
