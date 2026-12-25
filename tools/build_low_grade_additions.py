"""Compile the user-confirmed seven items and four links; never change saves."""
from copy import deepcopy
import json
from pathlib import Path

from content_build import batch, options

if __name__ == '__main__':
    cli = options(historical=True)

ROOT = Path(__file__).resolve().parents[1]
SOURCE = 'docs/sources/low-grade-additions-20261118.json'
PREFIX = 'base.map_item.addition_'

def read(path): return json.loads(batch.read_text(ROOT / path, encoding='utf-8'))
def write(path, obj): batch.stage(ROOT / path, json.dumps(obj, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')

def art_filename(row):
    return 'item-' + ('armor' if row['category']=='armor' else 'faqi') + '-' + ('fp' if row['quality']=='凡品' else 'xp') + '-' + row['code']

def compile_item(row, stage, order):
    r = dict(id=PREFIX+row['code'], name=row['name'], category=row['category'], quality=row['quality'],
        quantity=1, acquired_at=400+order, enhancement_level=stage, grant_on_start=False,
        icon='res://assets/'+art_filename(row)+'.webp', card_frame='res://assets/item-level-level'+('2' if row['quality']=='凡品' else '1')+'.webp',
        footprint_columns=row['size'][0], footprint_rows=row['size'][1], element='base.element.'+row['element'],
        rule_version=1, effects=[], uses_per_unit=0, base_stamina_cost=row['stamina'][stage], spirit_cost=row['spirit'][stage],
        cooldown=row['cooldown'][stage], subcategory=row['slot'], required_use_realm_order=row['use_realm'],
        material_tags=['base.material_type.'+m for m in row['material_tags']], art_outline_px=1,
        flavor_description=row['flavor'], source_location=SOURCE+'::'+row['code'])
    if row['category']=='armor':
        spirit = row['armor_type']=='灵甲'
        r.update(armor_type=row['armor_type'], armor_capacity=0 if spirit else row['capacity'][stage],
                 armor_gain=0 if spirit else row['protection'][stage])
        if spirit:
            r.update(barrier_capacity=row['capacity'][stage], equipment_rules=dict(op='missing',resource='barrier'),waste_on_insufficient=False)
        r['effects'].append(dict(trigger='on_activate',effect='barrier' if spirit else 'restore_armor', value=row['protection'][stage]))
        if row.get('reactive'):
            r['effects'].append(dict(trigger='on_attacked',effect='apply_status',target='self',gate='always',**row['reactive']))
    else:
        r.update(artifact_role='utility',equipment_rules=dict(op='cleanse',status='毒蚀',power=row['cleanse'][stage]),waste_on_insufficient=False)
    return r

def main():
    source = read(SOURCE)
    assert source['status']=='confirmed'
    catalog = read('data/maps/inventory_items.json')
    originals = {r['id']:r for r in catalog}
    base_recipes = read('data/equipment/enhancement_recipes.json')['recipes']
    ledger = read('data/equipment/resource_costs.json')
    prices = read('data/shops/item_base_prices.json')
    shops = {s:read('data/shops/qingshizhen_'+s+'.json') for s in ('blacksmith','sect')}
    recipes = {}
    records = []
    for i, row in enumerate(source['items']):
        versions = [compile_item(row,s,i) for s in range(3)]
        base = versions[0]
        # Preserve later user-selected artwork when compiling numeric content again.
        for key in ('icon','art_status'):
            if key in originals.get(base['id'],{}): base[key]=originals[base['id']][key]
        records.append(base)
        attrs = []
        if row['category']=='armor':
            attrs += [('barrier_capacity' if row['armor_type']=='灵甲' else 'armor_capacity','灵盾上限' if row['armor_type']=='灵甲' else '护甲上限')]
            attrs += [('effects.0.value','提供灵盾' if row['armor_type']=='灵甲' else '提供护甲')]
            if row['armor_type']!='灵甲': attrs += [('armor_gain','提供护甲')]
        else: attrs += [('equipment_rules.power','净化毒蚀层数')]
        def get(r,key):
            for part in key.split('.'): r=r[int(part)] if isinstance(r,list) else r[part]
            return r
        stages=[]
        for s in (1,2):
            changes={key:get(versions[s],key) for key,_ in attrs}
            changes.update(cooldown=row['cooldown'][s],base_stamina_cost=row['stamina'][s],spirit_cost=row['spirit'][s])
            stages.append(dict(confirmed=True,attributes_confirmed=True,attributes=changes,fee=([4,8] if row['quality']=='凡品' else [2,4])[s-1]))
        mats=deepcopy(base_recipes['base.map_item.'+row['material_template']]['material_options'])
        for option in mats:
            if option['material_id']=='base.material.cumabu': option['count_each_stage']=4 if row['quality']=='凡品' else 2
        if not any(m['material_id']=='base.material.lingyu' for m in mats):
            mats.append(dict(material_id='base.material.lingyu',kind='refined_general',count_each_stage=2))
        recipes[base['id']]=dict(quality=row['quality'],material_options=mats,
            display_attributes=[dict(key=k,label=label,base=get(base,k)) for k,label in attrs if k!='armor_gain'],stages=stages)
        costs=[dict(base_stamina_cost=row['stamina'][s],spirit_cost=row['spirit'][s]) for s in range(3)]
        ledger['items'][base['id']]=dict(name=row['name'],category=row['category'],quality=row['quality'],basis='防具不消耗灵力，药囊按净化特例',before=costs,stages=costs)
        prices['prices'][base['id']]=row['price']
        shop=shops[row['shop']]
        shop['products']=[p for p in shop['products'] if p['item_id']!=base['id']]
        product=dict(item_id=base['id'],category=row['category'])
        if row['use_realm']: product['required_purchase_realm']='base.cultivation.qi_refining'
        shop['products'].append(product)
    ids={r['id'] for r in records}
    catalog=[r for r in catalog if r['id'] not in ids]+records
    by_id={r['id']:r for r in catalog}
    for link in source['links']:
        for ident in link['members']: by_id[ident]['lineage']=link['lineage']
        by_id[link['members'][0]]['link_reward']=link['reward']
    material_catalog=read('data/equipment/material_catalog.json')
    material_catalog['materials']['base.material_type.herb']=dict(name='药草',family='植物',armor_type='')
    write('data/equipment/material_catalog.json',material_catalog)
    write('data/maps/inventory_items.json',catalog)
    write('data/equipment/resource_costs.json',ledger)
    # Apply ledger to display fields as well, matching the shared recipe compiler.
    from equipment_resource_costs import apply_recipe
    for ident, recipe in recipes.items(): apply_recipe(ident,recipe)
    additions = read('data/equipment/addition_recipes.json')
    additions['recipes'].update(recipes)
    write('data/equipment/addition_recipes.json', additions)
    write('data/shops/item_base_prices.json',prices)
    for name,shop in shops.items(): write('data/shops/qingshizhen_'+name+'.json',shop)
    print('Compiled 7 confirmed items, 14 enhancement stages and 4 links; no saves modified.')

if __name__ == '__main__':
    main()
    batch.finish(cli)
