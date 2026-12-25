"""Apply the approved cost ledger during content compilation (no runtime formula)."""
from functools import cache
from content_build import batch, parse, require
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PATH = ROOT / 'data/equipment/resource_costs.json'
KEYS = ('base_stamina_cost', 'spirit_cost')
LABELS = ('每次触发体力消耗', '每次触发灵力消耗')

@cache
def approved_costs():
    source = parse(batch.read_text(PATH))
    require(source.get("status") == "confirmed" and source.get("version") == 1,
            "Expected confirmed resource costs, version 1")
    records = parse(batch.read_text("data/maps/inventory_items.json"))
    equipment = {row["id"]: row for row in records if row["category"] in ("weapon", "armor", "artifact")}
    require(len({r["id"] for r in records}) == len(records), "Duplicate inventory ID")
    entries = source["items"]
    require(entries.keys() == equipment.keys(), f"Cost coverage mismatch: {entries.keys() ^ equipment.keys()}")
    for ident, item in equipment.items():
        entry = entries[ident]
        require(all(entry[k] == item[k] for k in ("name", "category", "quality")), f"Cost identity: {ident}")
        for field in ("before", "stages"):
            stages = entry[field]
            require(isinstance(stages, list) and len(stages) == 3, f"Expected three cost stages: {ident}")
            for row in stages:
                require(set(row) == set(KEYS) and all(type(row[k]) is int and row[k] >= 0 for k in KEYS),
                        f"Invalid {field} cost: {ident}")
    return source


def ledger():
    return approved_costs()["items"]


def apply_record(record, stage=0):
    entry = ledger().get(record['id'])
    if entry:
        for key in KEYS:
            record[key] = entry['stages'][stage][key]

def apply_recipe(ident, recipe):
    entry = ledger().get(ident)
    if not entry:
        return
    for index, stage in enumerate(recipe['stages'], 1):
        for key in KEYS:
            stage['attributes'][key] = entry['stages'][index][key]
    attrs = recipe['display_attributes']
    for key, label in zip(KEYS, LABELS):
        existing = next((a for a in attrs if a['key'] == key), None)
        values = [s[key] for s in entry['stages']]
        if existing:
            existing.update(base=values[0], label=label)
        elif len(set(values)) > 1:
            attrs.append(dict(key=key, label=label, base=values[0]))
