"""Build the local Windows playtest from an isolated copy of the runtime project."""
import argparse
import os
import shutil
import subprocess
import tempfile
from datetime import datetime
from pathlib import Path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("editor", type=Path, help="Path to the Godot Windows editor")
    args = parser.parse_args()
    editor = args.editor.resolve(strict=True)
    root = Path(__file__).resolve().parents[2]
    work = root / "builds" / "windows-local"
    work.mkdir(parents=True, exist_ok=True)
    (work.parent / ".gdignore").touch()
    stamp = datetime.now().strftime("%Y%m%d-%H%M%S-%f")
    logs = work / "logs" / stamp
    logs.mkdir(parents=True)
    env = os.environ.copy()
    # Use a locally prepared template profile when present, otherwise use the
    # editor's normal template installation. Headless editor runs never play a save.
    profile = work / "tools" / "profile"
    if (profile / "Godot" / "export_templates").is_dir():
        env["APPDATA"] = str(profile)
        env["LOCALAPPDATA"] = str(profile)

    with tempfile.TemporaryDirectory(prefix="stage-", dir=work) as temporary:
        stage = Path(temporary).resolve()
        if stage.parent != work.resolve():
            raise RuntimeError("Unexpected staging path")
        for folder in ("assets", "scenes", "scripts", "data"):
            shutil.copytree(root / folder, stage / folder, ignore=shutil.ignore_patterns("*.md"))
        config = (root / "project.godot").read_text(encoding="utf-8")
        # The package has its own entry point and saves, independent of F5.
        lines = []
        settings = {
            "run/main_scene": '"res://scenes/entry/start_menu.tscn"',
            "config/custom_user_dir_name": '"Godot/app_userdata/Path of Immortals Local Playtest"',
        }
        for line in config.splitlines():
            key = line.partition("=")[0]
            if key in settings:
                line = key + "=" + settings.pop(key)
            lines.append(line)
        if settings:
            raise RuntimeError(f"Missing project settings: {list(settings)}")
        (stage / "project.godot").write_text("\n".join(lines) + "\n", encoding="utf-8")
        shutil.copyfile(Path(__file__).with_name("export_presets.cfg"), stage / "export_presets.cfg")
        candidate = stage / ".player"
        candidate.mkdir()
        exe = candidate / "CangLanJie.exe"
        for label, command in (("import", ["--import"]),
                               ("export", ["--export-release", "Windows Local", str(exe)])):
            with (logs / (label + ".log")).open("wb") as log:
                subprocess.run([str(editor), "--headless", "--path", str(stage), *command],
                               env=env, stdout=log, stderr=subprocess.STDOUT, check=True)
        for file in (exe, exe.with_suffix(".pck")):
            if not file.is_file() or not file.stat().st_size:
                raise RuntimeError(f"Missing export: {file.name}")
        # The Windows resource editor can leave its unsigned intermediate beside the EXE.
        exe.with_suffix(".exe.truncated").unlink(missing_ok=True)
        shutil.copytree(Path(__file__).with_name("licenses"), candidate / "licenses")
        destination = work / "player" / stamp
        destination.parent.mkdir(exist_ok=True)
        candidate.rename(destination)
        print(destination / exe.name, flush=True)


if __name__ == "__main__":
    main()
