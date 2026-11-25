"""Approved 2026-11-18 audit changes; keep archival enhancement sources intact."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PEARL = 'base.map_item.t01_0021'

def apply_record(record):
    if record['id'] == PEARL:
        record.update(quality='凡品', card_frame='res://assets/level-2.webp', required_use_realm_order=1)
    elif record['id'] == 'base.map_item.t01_0083':
        record.update(equipment_rules={'op': 'missing', 'resource': 'hp'}, waste_on_insufficient=False)
    elif record['id'] == 'base.map_item.t01_0095':
        record.update(requires_missing_armor=True, waste_on_insufficient=False)

def apply_recipe(ident, recipe):
    if ident != PEARL:
        return
    recipe['quality'] = '凡品'
    for option in recipe['material_options']:
        if option['material_id'] == 'base.material.culingyu':
            option['count_each_stage'] = 4
    for stage, fee in zip(recipe['stages'], [4, 8]):
        stage['fee'] = fee

def main():
    def read(p): return json.loads((ROOT / p).read_text(encoding='utf-8'))
    def write(p, obj): (ROOT / p).write_text(json.dumps(obj, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    catalog = read('data/maps/inventory_items.json')
    for row in catalog: apply_record(row)
    write('data/maps/inventory_items.json', catalog)
    ledger = read('data/equipment/resource_costs.json')
    ledger['items'][PEARL]['quality'] = '凡品'
    write('data/equipment/resource_costs.json', ledger)
    shop = read('data/shops/qingshizhen_sect.json')
    product = next((p for p in shop['products'] if p['item_id'] == PEARL), None)
    if product is None:
        product = dict(item_id=PEARL, category='artifact')
        shop['products'].append(product)
    product['required_purchase_realm'] = 'base.cultivation.qi_refining'
    write('data/shops/qingshizhen_sect.json', shop)

if __name__ == '__main__': main()
