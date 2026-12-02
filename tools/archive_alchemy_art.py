"""Archive the five approved-scope alchemy generations; export half-size PNGs."""
from pathlib import Path
import hashlib
import json
import shutil

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = ROOT / "output/imagegen/物品汇总/炼丹增补_20261201.json"
SOURCE_DIR = Path("C:/Users/Administrator/.codex/generated_images/01a1ab56-fa24-7cd3-bc82-cd6b1d3bfaeb")
SOURCES = [
    "exec-72b55fd6-1a0f-43fa-9bdb-ac476df43479.png",
    "exec-c69d48ce-a5df-4e4f-98e3-b64d836b46b8.png",
    "exec-8c3e3035-a083-4439-a1a3-b3abbe83e42e.png",
    "exec-2d4e486f-abdf-41e7-9be1-ed5d64ee3023.png",
    "exec-eb2ad967-b6ca-4baa-aeb7-e2dbd73ac6e1.png",
]


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> None:
    rows = json.loads(MANIFEST.read_text(encoding="utf-8"))
    assert len(rows) == len(SOURCES)
    for row, filename in zip(rows, SOURCES):
        source = SOURCE_DIR / filename
        original = Path(row["original"])
        original.parent.mkdir(parents=True, exist_ok=True)
        if original.exists():
            assert sha(original) == sha(source), f"Refuse to overwrite: {original}"
        else:
            shutil.copy2(source, original)
        exported = original.parent / "50percent" / original.name
        exported.parent.mkdir(exist_ok=True)
        with Image.open(original) as im:
            assert im.mode == "RGBA" and im.getchannel("A").getextrema() == (0, 255)
            assert im.width == im.height and im.width % 2 == 0
            size = im.size
            half = (im.width // 2, im.height // 2)
            im.resize(half, Image.Resampling.LANCZOS).save(exported)
        row.update({
            "source": source.as_posix(),
            "original_size": list(size),
            "original_sha256": sha(original),
            "export": exported.as_posix(),
            "export_size": list(half),
            "export_sha256": sha(exported),
            "alpha": True,
            "download": f"C:/Users/Administrator/Downloads/{original.name}",
            "status": "generated_pending_user_review",
            "download_verified": False,
            "assets_integrated": False,
        })
        print(f"{row['name']}: {size} -> {half}, RGBA")
    MANIFEST.write_text(json.dumps(rows, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    for category in ("丹药", "药材"):
        selected = [row for row in rows if row["category"] == category]
        folder = Path(selected[0]["original"]).parent
        lines = [f"# 炼丹增补物品图 · {category} · 2026-12-01", "",
                 "生成稿待用户审阅。逐件使用固定模板，参考已认可青藤甲及现用同类物品。原稿保留，导出PNG宽高各50%，透明背景；不转WebP，不写入assets。", "",
                 "| 物品 | 原稿 | 50%副本 | 尺寸（原→副本） |", "| --- | --- | --- | --- |"]
        for row in selected:
            filename = Path(row["original"]).name
            lines.append(f"| {row['name']} | [PNG]({filename}) | [PNG](50percent/{filename}) | {row['original_size'][0]}² → {row['export_size'][0]}² |")
        lines += ["", "完整提示词见本目录各`.prompt.txt`；来源、参考图、SHA与下载核验见[总清单](../../炼丹增补_20261201.json)。", ""]
        (folder / "README.md").write_text("\n".join(lines), encoding="utf-8")


if __name__ == "__main__":
    main()
