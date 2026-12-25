"""The reviewed list determines coverage independently of the output table."""
from collections import defaultdict

from content_build import batch, parse, require

SOURCE = "tools/sources/enemy-description-scope.md"


def enemy_scope(snapshot=None):
    owners = defaultdict(set)
    for path in sorted((batch.root / "data/enemies").glob("*.json")):
        for slot in parse(batch.read_text(path, "utf-8-sig")).get("loadout", []):
            owners[slot["item_id"]].add(path.stem)

    raw = {}
    for path in sorted((batch.root / "data/items").glob("*.json")):
        record = parse(batch.read_text(path, "utf-8-sig"))
        require(record["id"] not in raw, f"Duplicate item in {path.name}")
        raw[record["id"]] = record

    modes = {}
    for row in batch.read_text(SOURCE).splitlines():
        if not row.startswith("| base."):
            continue
        ident, name, files, mode = map(str.strip, row.strip("|").split("|"))
        require(ident not in modes and mode in ("共用", "手写", "动态"), f"Invalid scope: {ident}")
        require(ident in owners and files == ",".join(sorted(owners[ident])), f"Owners differ: {ident}")
        item = raw[ident]
        require(name == item["name"], f"Name differs: {ident}")
        combat = item.get("combat", {})
        require(combat.get("authored_description", False) is (mode == "手写"), f"Wrong mode: {ident}")
        if mode == "手写":
            require(combat["description"].strip(), f"Empty authored text: {ident}")
        if snapshot is not None and mode != "共用":
            version, = snapshot[ident]
            require(version["raw"] == item and version["current_text"].strip(), f"Stale export: {ident}")
            if mode == "手写":
                require(version["current_text"] == combat["description"], f"Authored text differs: {ident}")
        modes[ident] = mode
    require(raw.keys() == owners.keys() == modes.keys(),
            f"Review all enemy parts: {(raw.keys() ^ owners.keys()) | (owners.keys() ^ modes.keys())}")
    print("Enemy scope:", {mode: list(modes.values()).count(mode) for mode in ("共用", "手写", "动态")})
    return {key: raw[key] for key in modes if modes[key] == "共用"}, owners, modes
