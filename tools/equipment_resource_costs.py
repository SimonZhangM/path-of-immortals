"""Apply the approved cost ledger during content compilation (no runtime formula)."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PATH = ROOT / 'data/equipment/resource_costs.json'
KEYS = ('base_stamina_cost', 'spirit_cost')
LABELS = ('每次触发体力消耗', '每次触发灵力消耗')

def ledger():
    return json.loads(PATH.read_text(encoding='utf-8'))['items']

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
