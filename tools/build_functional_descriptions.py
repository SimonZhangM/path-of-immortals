"""Compile approved functional wording from current definitions, not player saves.

Run after changing item stats, enhancement recipes or description rules.
--check detects stale published descriptions without writing files.
"""
from copy import deepcopy
from pathlib import Path
import json
import sys
from build_equipment_description_review import proposed, norm

ROOT = Path(__file__).resolve().parents[1]
TARGET = ROOT / 'data/equipment/functional_descriptions.json'

def read(path):
    return json.loads((ROOT / path).read_text(encoding='utf-8-sig'))

def build():
    recipes = read('data/equipment/enhancement_recipes.json')['recipes']
    items = {}
    for record in read('data/maps/inventory_items.json'):
        if record['category'] not in ('weapon', 'armor', 'artifact'): continue
        versions = {}
        for stage in range(3):
            current = deepcopy(record)
            if stage:
                spec = recipes[record['id']]['stages'][stage-1]
                if not spec['confirmed']: continue
                for key, value in spec['attributes'].items():
                    parts = key.split('.')
                    target = current
                    for part in parts[:-1]: target = target[int(part)] if isinstance(target, list) else target[part]
                    target[int(parts[-1]) if isinstance(target, list) else parts[-1]] = value
            # The review normalizer takes these fields from runtime ItemData.
            current['size'] = [current['footprint_columns'], current['footprint_rows']]
            current.setdefault('rule_version', 0)
            versions[str(stage)] = '\n'.join(proposed(current)[0])
        items[record['id']] = versions
    if '--equipment-only' in sys.argv:
        # Keep unrelated enemy wording unchanged during an equipment-only revision.
        existing = read(TARGET)['items']
        existing.update(items)
        return {'version': 1, 'items': existing}
    enemy_ids = {entry['item_id'] for path in (ROOT / 'data/enemies').glob('*.json')
                 for entry in read(path).get('loadout', [])}
    scoped = [arg.split('=', 1)[1] for arg in sys.argv if arg.startswith('--enemy=')]
    if scoped:
        enemy_ids = {e['item_id'] for slug in scoped for e in read(f'data/enemies/{slug}.json')['loadout']}
    if '--enemy-only' in sys.argv or scoped:
        # Refresh published enemy wording without adding draft/unpublished parts
        # or rebuilding unrelated player equipment and enhancement descriptions.
        existing = read(TARGET)['items']
        for path in (ROOT / 'data/items').glob('*.json'):
            raw = read(path)
            if raw['id'] in enemy_ids and (raw['id'] in existing or (scoped and not raw.get('combat', {}).get('authored_description'))):
                existing[raw['id']] = {'0': '\n'.join(proposed(norm(raw))[0])}
        return {'version': 1, 'items': existing}
    for path in (ROOT / 'data/items').glob('*.json'):
        raw = read(path)
        if raw['id'] in enemy_ids and not raw.get('combat', {}).get('authored_description'):
            items[raw['id']] = {'0': '\n'.join(proposed(norm(raw))[0])}
    assert len(items) == 243 and sum(len(v) for v in items.values()) == 549
    assert 'base.weapon.dog_claw' not in items
    assert all('不扩大所选功法' not in text and '收益沿用目标资格' not in text
               for versions in items.values() for text in versions.values())
    return {'version': 1, 'items': items}

if __name__ == '__main__':
    result = build()
    if '--check' in sys.argv:
        assert read(TARGET) == result, 'Functional descriptions are stale; rebuild them.'
    else:
        TARGET.write_text(json.dumps(result, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f"FUNCTIONAL DESCRIPTIONS: {len(result['items'])} items / {sum(map(len, result['items'].values()))} versions" + (' verified' if '--check' in sys.argv else ' compiled'))
