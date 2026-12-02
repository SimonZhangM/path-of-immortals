"""Pack approved gathering animation PNG frames for Godot, without changing artwork."""
from pathlib import Path
import hashlib
import json
from PIL import Image, ImageChops

ROOT = Path(__file__).resolve().parents[1]
PROFILES = [("herbalism", 40, 8), ("mining", 30, 6)]


def build():
    records = {}
    for name, count, columns in PROFILES:
        source = ROOT / "output/animations" / f"{name}-tool-v01-source/frames"
        atlas = Image.new("RGBA", (columns * 512, 5 * 512))
        bounds = [512, 512, 0, 0]
        hashes = []
        for index in range(count):
            file = source / f"frame-{index:02}.png"
            frame = Image.open(file).convert("RGBA")
            assert frame.size == (512, 512)
            atlas.paste(frame, (index % columns * 512, index // columns * 512))
            box = frame.getchannel("A").point(lambda a: 255 if a >= 128 else 0).getbbox()
            bounds = [min(bounds[0], box[0]), min(bounds[1], box[1]),
                      max(bounds[2], box[2]), max(bounds[3], box[3])]
            hashes.append(hashlib.sha256(file.read_bytes()).hexdigest())
        target = ROOT / "assets" / f"gathering-{name}-tools-{count}.webp"
        atlas.save(target, lossless=True, exact=True, method=6)
        restored = Image.open(target).convert("RGBA")
        assert ImageChops.difference(atlas, restored).getbbox(alpha_only=False) is None
        records[name] = {
            "texture": "res://assets/" + target.name,
            "frame_count": count, "frame_size": [512, 512], "columns": columns, "rows": 5,
            "fps": 25, "display_size": 384,
            "content_rect": [bounds[0], bounds[1], bounds[2] - bounds[0], bounds[3] - bounds[1]],
            "atlas_sha256": hashlib.sha256(target.read_bytes()).hexdigest(),
            "source_frame_sha256": hashes,
            "verification": "All packed RGBA pixels equal the approved animation source frames.",
        }
    report = ROOT / "output/animations/gathering-tools-adoption-20261130.json"
    report.write_text(json.dumps(records, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({k: {p: v[p] for p in ["texture", "frame_count", "content_rect"]}
                      for k, v in records.items()}, ensure_ascii=False))


if __name__ == "__main__":
    build()
