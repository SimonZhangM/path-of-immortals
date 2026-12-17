"""Materialize the approved 2026-11-18 cost bands and preserve an audit ledger."""
import copy
import json
import math
import sys
from pathlib import Path
from equipment_resource_costs import apply_record, apply_recipe, KEYS, PATH

EQUIPMENT_CATEGORIES = ('weapon', 'armor', 'artifact')

ROOT = Path(__file__).resolve().parents[1]

def read(path):
    return json.loads((ROOT / path).read_text(encoding='utf-8'))

def write(path, data):
    (ROOT / path).write_text(json.dumps(data, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')

def effective(base, recipe, stage):
    result = copy.deepcopy(base)
    if stage:
        for key, value in recipe['stages'][stage-1]['attributes'].items():
            parts = key.split('.')
            target = result
            for part in parts[:-1]:
                target = target[int(part)] if isinstance(target, list) else target[part]
            target[int(parts[-1]) if isinstance(target, list) else parts[-1]] = value
    return result

def price(r):
    fees = {k: r.get(k, 0) for k in KEYS}
    effects = r.get('effects', [])
    q = r.get('equipment_rules', {})
    damage = sum(e['value'] for e in effects if e['effect'] == 'damage')
    damage *= r.get('multi_hit', {}).get('count', 1)
    if q.get('op') == 'split_attack':
        damage = q['power'] + q['secondary']
    if q.get('action') in ('counter', 'derived_attack'):
        damage = q['power']
    if damage:
        physical = r['category'] == 'weapon' and fees['base_stamina_cost'] > 0 or q.get('action') == 'counter'
        fees['base_stamina_cost' if physical else 'spirit_cost'] = max(1, math.ceil(damage / (5 if physical else 6)))
        return fees, '体力伤害档；原独立灵力功能费保留' if physical else '灵力伤害档'
    shield = sum(e['value'] for e in effects if e['effect'] == 'barrier')
    if q.get('action') == 'barrier':
        shield = q['power']  # Conversion effects use their authored per-trigger cap.
    if shield:
        fees['spirit_cost'] = math.ceil(shield / 6)
        return fees, '基础产盾／单次转盾上限档'
    if r['category'] == 'artifact' and effects and all(e['effect'] == 'apply_status' for e in effects):
        fees['spirit_cost'] = math.ceil(sum(e['value'] for e in effects) / 2)
        return fees, '普通状态层数档'
    healing = sum(e['value'] for e in effects if e['effect'] in ('restore_capped', 'restore_instant') and e.get('resource') == 'hp')
    if healing and fees['spirit_cost'] > 0 and not fees['base_stamina_cost']:
        fees['spirit_cost'] = math.ceil(healing / 6)
        return fees, '灵力治疗档'
    return fees, '保留：普通护甲／被动／资源恢复交换／净化／修炼等既定费用'

def main():
    catalog = read('data/maps/inventory_items.json')
    config = read('data/equipment/enhancement_recipes.json')
    recipes = config['recipes']
    equipment_ids = {row['id'] for row in catalog if row.get('category') in EQUIPMENT_CATEGORIES and row['id'] in recipes}
    if not PATH.exists():
        entries = {}
        for row in catalog:
            if row['id'] not in equipment_ids:
                continue
            stages = [effective(row, recipes[row['id']], i) for i in range(3)]
            priced = [price(r) for r in stages]
            entries[row['id']] = dict(name=row['name'], category=row['category'], quality=row['quality'],
                basis=priced[0][1], before=[{k:r.get(k,0) for k in KEYS} for r in stages], stages=[p[0] for p in priced])
        assert len(entries) == len(equipment_ids)
        write(PATH, dict(version=1, status='confirmed', date='2026-11-18', items=entries))
    entries = read(PATH)['items']
    assert set(entries) == equipment_ids, f'Equipment cost table mismatch: {set(entries) ^ equipment_ids}'
    expected_catalog = copy.deepcopy(catalog)
    expected_config = copy.deepcopy(config)
    for row in expected_catalog:
        apply_record(row)
    for ident, recipe in expected_config['recipes'].items():
        if ident in entries:
            apply_recipe(ident, recipe)
    if '--check' in sys.argv:
        assert catalog == expected_catalog, 'inventory_items.json resource costs are stale'
        assert config == expected_config, 'enhancement_recipes.json resource costs are stale'
        print(f'RESOURCE COSTS: {len(entries)} items verified')
        return
    catalog = expected_catalog
    config = expected_config
    recipes = config['recipes']
    expansion = read('data/equipment/expansion_recipes.json')
    for ident in expansion['recipes']:
        expansion['recipes'][ident] = copy.deepcopy(recipes[ident])
    write('data/maps/inventory_items.json', catalog)
    write('data/equipment/enhancement_recipes.json', config)
    write('data/equipment/expansion_recipes.json', expansion)
    lines = ['# 器物消耗逐件定稿（2026-11-18）', '',
        '用户已确认分档方案；以下均为每次触发的基础费用，顺序为基础／强化1／强化2。临场多武器与状态修正另算。敌方组件、强化材料及灵石费用不变。', '',
        '| 物品 | 品阶 | 原体力 | 现体力 | 原灵力 | 现灵力 | 定价依据 |', '|---|---|---|---|---|---|---|']
    for e in entries.values():
        values = ['／'.join(str(s[k]) for s in e[phase]) for k in KEYS for phase in ('before','stages')]
        lines.append('| ' + ' | '.join([e['name'],e['quality'],*values,e['basis']]) + ' |')
    (ROOT / 'docs/equipment-resource-costs-confirmed.md').write_text('\n'.join(lines)+'\n', encoding='utf-8')
    print('Costs applied:', len(entries), 'items;', sum(e['before'] != e['stages'] for e in entries.values()), 'changed')

if __name__ == '__main__':
    main()
