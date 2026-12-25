"""A command prepares all output before checking or publishing any file."""
import argparse
import json
import os
from pathlib import Path
import tempfile

# These compilers also contain hundreds of source-specific assertions.
if not __debug__:
    raise SystemExit("Content validation requires normal Python. Remove -O / PYTHONOPTIMIZE.")


def require(condition, message):
    if not condition:
        raise ValueError(message)


def unique(rows):
    result = {}
    for key, value in rows:
        require(key not in result, f"Duplicate JSON key: {key}")
        result[key] = value
    return result


def parse(text):
    return json.loads(text, object_pairs_hook=unique, parse_constant=invalid_number)


def invalid_number(value):
    raise ValueError(f"Invalid JSON number: {value}")


def equivalent(path, before, after):
    if before is None:
        return False
    if before == after:
        return True
    old, new = (v.decode("utf-8-sig").replace("\r\n", "\n") for v in (before, after))
    if path.suffix == ".json":
        # Preserve array order and distinguish false, 0 and "0".
        return json.dumps(parse(old), sort_keys=True) == json.dumps(parse(new), sort_keys=True)
    return old == new


class Build:
    def __init__(self, root):
        self.root = root.resolve()
        self.inputs = {}
        self.outputs = {}
        self.initial_data = None

    def path(self, path):
        path = self.root / path
        require(path.is_relative_to(self.root) and path.resolve() == path,
                f"Invalid project path or redirected target: {path}")
        return path

    def watch(self, path):
        path = self.path(path)
        if path not in self.inputs:
            if self.initial_data is not None and path.is_relative_to(self.root / "data") and path.suffix == ".json":
                self.inputs[path] = self.initial_data.get(path)
            else:
                self.inputs[path] = path.read_bytes() if path.exists() else None
        return self.inputs[path]

    def read_text(self, path, encoding="utf-8"):
        data = self.watch(path)
        if data is None:
            raise FileNotFoundError(path)
        text = data.decode(encoding).replace("\r\n", "\n")
        if Path(path).suffix == ".json":
            parse(text)
        return text

    def stage(self, path, text, encoding="utf-8", newline=None):
        path = self.path(path)
        original = self.watch(path)
        if path.suffix == ".json":
            value = parse(text)
            if path.parent.name in ("dialogues", "quests"):
                require(original, f"Missing cursor compatibility reference: {path}")
                from content_dialogue import validate_update
                validate_update(path, parse(original.decode("utf-8-sig")), value)
        if newline is None and original and b"\r\n" in original:
            text = text.replace("\r\n", "\n").replace("\n", "\r\n")
        data = text.encode(encoding)
        require(path not in self.outputs or self.outputs[path] == data,
                f"Conflicting output for {path}")
        self.outputs[path] = data

    def verify(self, path, expected):
        path = self.path(path)
        current = path.read_bytes() if path.exists() else None
        require(current == expected, f"File changed during generation: {path}")

    def finish(self, options):
        changed = {p: data for p, data in self.outputs.items()
                   if not equivalent(p, self.inputs[p], data)}
        for path, original in self.inputs.items():
            self.verify(path, original)
        names = ", ".join(str(p.relative_to(self.root)) for p in changed)
        if options.historical:
            if options.candidate_dir:
                target = options.candidate_dir.resolve()
                require(not target.is_relative_to(self.root), "Choose a new directory outside the project")
                require(not target.exists() and target.parent.is_dir(), f"Expected a new directory: {target}")
                with tempfile.TemporaryDirectory(dir=target.parent) as staging:
                    folder = Path(staging) / "candidate"
                    folder.mkdir()
                    for p, data in self.outputs.items():
                        dest = folder / p.relative_to(self.root)
                        dest.parent.mkdir(parents=True, exist_ok=True)
                        with dest.open("xb") as stream:
                            stream.write(data)
                    require(not target.exists(), f"Candidate already exists: {target}")
                    folder.rename(target)
                print(f"Historical candidate only: {target}")
            else:
                print(f"Preview only, {len(changed)} differences: {names}")
                if options.check and changed:
                    raise SystemExit("Historical output differs from current content.")
        elif options.write:
            self.publish(changed)
            print(f"Published {len(changed)} changed files.")
        elif changed:
            raise SystemExit("Content differs (no writes): " + names)
        else:
            print(f"Verified {len(self.outputs)} outputs (read-only).")

    def publish(self, changed):
        prepared, backups, written = {}, {}, []
        try:
            for path, data in changed.items():
                path.parent.mkdir(parents=True, exist_ok=True)
                for store, value in ((prepared, data), (backups, self.inputs[path])):
                    if value is None:
                        continue
                    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as temp:
                        store[path] = Path(temp.name)
                        temp.write(value)
                    require(store[path].read_bytes() == value, f"Staging failed: {path}")
            for path, original in self.inputs.items():
                self.verify(path, original)
            for path, source in prepared.items():
                self.verify(path, self.inputs[path])
                os.replace(source, path)
                written.append(path)
                self.verify(path, changed[path])
        except BaseException as failure:
            errors = []
            for path in reversed(written):
                try:
                    # Never restore an old snapshot on top of another editor's new content.
                    self.verify(path, changed[path])
                    if path in backups:
                        os.replace(backups[path], path)
                    else:
                        path.unlink()
                except (OSError, ValueError) as error:
                    errors.append((path, error, backups.pop(path, None)))
            if errors:
                raise RuntimeError(f"Rollback conflict, original backups retained: {errors}") from failure
            raise
        finally:
            for temp in [*prepared.values(), *backups.values()]:
                temp.unlink(missing_ok=True)


def options(*, historical=False, enemies=False, review=False):
    parser = argparse.ArgumentParser(allow_abbrev=False)
    parser.set_defaults(historical=historical)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--check", action="store_true", help="compare without writing")
    if historical:
        mode.add_argument("--candidate-dir", type=Path, help="new directory outside the project")
    else:
        mode.add_argument("--write", action="store_true", help="publish after validation")
    if enemies:
        scope = parser.add_mutually_exclusive_group()
        scope.add_argument("--equipment-only", action="store_true")
        scope.add_argument("--enemy-only", action="store_true")
        scope.add_argument("--enemy", action="append", default=[], metavar="SLUG")
    if review:
        parser.add_argument("--published-only", action="store_true", help="already the default")
    args = parser.parse_args()
    if getattr(args, "write", False):
        # Snapshot the small data tree up front, but only guard dependencies actually used.
        batch.initial_data = {p: p.read_bytes() for p in (batch.root / "data").rglob("*.json")
                              if p.is_file() and p.resolve() == p}
    return args


# Imported recipe and description helpers share the invoking command's snapshot.
batch = Build(Path(__file__).resolve().parents[1])
