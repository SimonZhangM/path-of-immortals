"""Bind the reviewed short copy to existing spell art without rewriting imports."""
import json
from pathlib import PurePosixPath

from content_build import batch, options, parse, require

MANIFEST = "output/imagegen/_generation/six-elements-spell-frames-handpaint-2026-10-19/manifest.json"


def asset(path):
    # Old manifests include the original workstation's drive and project path.
    return PurePosixPath(path.replace("\\", "/")).stem


def copy_rows():
    result = {}
    for row in batch.read_text("tools/sources/spell-presentation-copy.md").splitlines():
        if not row.startswith("| base.spell."):
            continue
        key, name, summary, a, first, b, second = map(str.strip, row.strip("|").split("|"))
        require(key not in result and a != b and all([summary, first, second]) and "](" not in row,
                f"Invalid presentation text: {key}")
        result[key] = (name, summary, {a: first, b: second})
    return result


def build():
    manifest = parse(batch.read_text(MANIFEST))
    catalog = parse(batch.read_text("data/cultivation_library.json"))
    spells = {s["id"]: s for s in catalog["spells"]}
    frames = {asset(f["file"]): f for f in manifest["frames"]}
    require(len(frames) == len(manifest["frames"]), "Ambiguous frame names")
    texts = copy_rows()
    result = {}
    for s in manifest["spells"]:
        key = s["id"]
        raw = spells[key]
        name, summary, branches = texts[key]
        require(key not in result and name == raw["name"] == s["name"]
                and raw["book_id"] == s["book_id"] and branches.keys() == raw["branches"].keys(),
                f"Spell, frame or branch mismatch: {key}")
        frame = frames[asset(s["frame"])]
        w, h = frame["dimensions"]

        def norm(rect):
            x, y, width, height = frame[rect]
            return [x/w, y/h, width/w, height/h]

        files = ["assets/" + asset(s[k]) + ".webp" for k in ("art", "frame")]
        for file in files:
            require((batch.root / file).is_file() and "mipmaps/generate=true" in batch.read_text(file + ".import"),
                    f"Missing WebP or mipmaps: {file}")
        result[key] = dict(icon="res://" + files[0], frame="res://" + files[1],
                           book_name=s["book_name"], quality={1: "凡品", 3: "良品", 5: "上品", 7: "灵品"}[raw["learned_at_book_level"]],
                           viewport=norm("preview_viewport_xywh"), art_rect=norm("art_rect_xywh"),
                           clip_rect=norm("art_clip_xywh"), placement_mode=frame["placement_mode"],
                           summary=summary, branch_descriptions=branches)
    require(result.keys() == spells.keys() == texts.keys() and len(result) == 56, "Missing spell bindings")
    return result


if __name__ == "__main__":
    cli = options()
    batch.stage("data/ui/spell_presentations.json", json.dumps(build(), ensure_ascii=False, indent=2) + "\n")
    batch.finish(cli)
