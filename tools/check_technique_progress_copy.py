"""Check spell fees and HP-damage captions across the published technique views."""
import json
import re
from pathlib import Path

if not __debug__:
    raise SystemExit("Content validation requires normal Python without -O.")

ROOT = Path(__file__).resolve().parents[1]
OVERVIEWS = ("output/imagegen/七系功法简明介绍.md", "docs/七系功法简明介绍.md")
SHORT_LABEL_BOOKS = {"base.cultivation_book.wood_04", "base.cultivation_book.wood_05"}


def read_json(path):
    return json.loads((ROOT / path).read_text(encoding="utf-8"))


def overview_rows(path):
    lines = (ROOT / path).read_text(encoding="utf-8").splitlines()
    rows = {}
    for index, line in enumerate(lines):
        if "| 固定习得 |" in line:
            name = re.search(r"\*\*【([^】]+)】\*\*", line)[1]
            assert name not in rows, (path, name)
            rows[name] = (line, lines[index + 1])
    return rows


def check_fee(text, spell, source):
    fees = re.findall(r"消耗(\d+(?:\.\d+)?)灵力", text)
    assert len(fees) == 1 and float(fees[0]) == spell["spirit_cost"], (
        source, spell["id"], fees, spell["spirit_cost"]
    )


def main():
    spells = read_json("data/cultivation_library.json")["spells"]
    mapping = read_json("data/ui/technique_progress_books.json")
    stages = {}
    for book_id in {s["book_id"] for s in spells}:
        book = read_json(mapping[book_id]["content"].removeprefix("res://"))
        assert book["book_id"] == book_id
        for stage in book["stages"]:
            key = (book_id, stage["level"])
            assert key not in stages, key
            stages[key] = stage
    assert set(stages) == {(s["book_id"], s["learned_at_book_level"]) for s in spells}
    overviews = {path: overview_rows(path) for path in OVERVIEWS}
    for rows in overviews.values():
        assert set(rows) == {s["name"] for s in spells}
    details = read_json("data/ui/technique_spell_details.json")
    choices = read_json("data/ui/technique_enhancement_details.json")
    tooltips = read_json("data/ui/spell_presentations.json")
    descriptions = 0
    bonuses = 0
    for spell in spells:
        book_id, rank = spell["book_id"], spell["learned_at_book_level"]
        stage = stages[book_id, rank]
        entry = stage["spell"]
        assert entry["name"] == spell["name"], spell["id"]
        for path, rows in overviews.items():
            check_fee(rows[spell["name"]][0], spell, path)
        check_fee(" ".join(details[spell["id"]]["core_points"]), spell, "spell detail")
        # The two wood trees use compact effect text and omit spell descriptions.
        if "description" in entry or book_id not in SHORT_LABEL_BOOKS:
            check_fee(entry["description"], spell, "progress tree")
            descriptions += 1
        else:
            assert entry.get("effect"), (spell["id"], "empty short label")
        for key, patch in spell["branches"].items():
            if "armor_bonus" not in patch:
                continue
            options = choices[book_id]["ranks"][str(rank + 1)]["choices"]
            detail = next(option for option in options if option["branch_key"] == key)
            name = detail["name"]
            choice = next(option for option in stage["choices"] if option["name"] == name)
            tooltip = tooltips[spell["id"]]["branch_descriptions"][key]
            rate = f"{patch['armor_bonus'] * 100:g}%"
            assert choice["effect"] == "气血增伤" and choice["effect"] in detail["categories"], name
            base_rate = f"{patch['damage_pct'] * 100:g}%"
            assert tooltip == f"本体伤害＋{base_rate}，实际打到气血的部分再增加{rate}。", name
            assert f"法术伤害＋{base_rate}。" in detail["core_points"], name
            assert f"气血伤害＋{rate}。" in detail["core_points"], name
            assert choice["description"] == f"（{choice['effect']}）：{tooltip}", name
            for path, rows in overviews.items():
                option_text = rows[spell["name"]][1].split(f"**【{name}】**", 1)[1]
                expected = choice["description"] if path == OVERVIEWS[0] else "：" + tooltip
                assert option_text.split("<br>", 1)[0].rstrip(" |") == expected, (name, path)
            bonuses += 1
    print(f"Verified {len(spells)} spell fees in both overviews and the detail pages, "
          f"{descriptions} progress descriptions and {bonuses} HP-damage branches.")


if __name__ == "__main__":
    import argparse
    argparse.ArgumentParser(allow_abbrev=False).parse_args()
    main()
