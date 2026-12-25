"""Compile published descriptions. Default to a read-only comparison."""
import json

from build_equipment_description_review import proposed, norm, equipment_versions
from content_build import batch, options, parse, require
from description_scope import enemy_scope
from equipment_resource_costs import ledger

TARGET = batch.root / "data/equipment/functional_descriptions.json"


def build(args):
    enemies, owners, modes = enemy_scope()
    equipment = ledger()
    known = set(equipment) | set(enemies)
    limited = args.equipment_only or args.enemy_only or args.enemy
    items = {}
    if TARGET.exists():
        previous = parse(batch.read_text(TARGET))
        require(previous["version"] == 1, "Unexpected description version")
        require(not (previous["items"].keys() - known), "Unexpected published ID; review scope first")
        if limited:
            items = previous["items"]
    if not (args.enemy_only or args.enemy):
        recipes = parse(batch.read_text("data/equipment/enhancement_recipes.json"))["recipes"]
        for record in parse(batch.read_text("data/maps/inventory_items.json")):
            key = record["id"]
            if key in equipment:
                items[key] = {str(stage): "\n".join(proposed(current)[0])
                              for stage, current in equipment_versions(record, recipes[key])}
    if not args.equipment_only:
        for slug in args.enemy:
            selected = [key for key in modes if slug in owners[key]]
            require(selected, f"Unknown or empty enemy loadout: {slug}")
            print(slug, [(key, modes[key]) for key in selected])
        for key, raw in enemies.items():
            if not args.enemy or owners[key].intersection(args.enemy):
                items[key] = {"0": "\n".join(proposed(norm(raw))[0])}

    require(items.keys() == known, f"Missing descriptions: {known - items.keys()}")
    for key, versions in items.items():
        expected = {"0", "1", "2"} if key in equipment else {"0"}
        require(versions.keys() == expected, f"Missing stages: {key}")
        for text in versions.values():
            require(text.strip() and "不扩大所选功法" not in text and "收益沿用目标资格" not in text,
                    f"Invalid description: {key}")
    return {"version": 1, "items": items}


if __name__ == "__main__":
    args = options(enemies=True)
    result = build(args)
    batch.stage(TARGET, json.dumps(result, ensure_ascii=False, indent=2) + "\n")
    if not args.write and not (args.enemy or args.enemy_only):
        import build_weapon_encyclopedia
        import build_armor_encyclopedia
        import build_artifact_encyclopedia
        for guide in (build_weapon_encyclopedia, build_armor_encyclopedia, build_artifact_encyclopedia):
            if guide.GUIDE.exists():
                guide.sync()
    batch.finish(args)
    print(f"FUNCTIONAL DESCRIPTIONS: {len(result['items'])} items / {sum(map(len, result['items'].values()))} versions")
