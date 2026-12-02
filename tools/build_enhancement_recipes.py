"""Compile base recipes, approved expansion, and confirmed completion decisions."""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
source = json.loads((ROOT / 'docs/sources/enhancement-preprocessed.json').read_text(encoding='utf-8'))
path = ROOT / 'data/equipment/enhancement_recipes.json'
config = json.loads(path.read_text(encoding='utf-8'))
current_items = {row['id']: row for row in json.loads((ROOT / 'data/maps/inventory_items.json').read_text(encoding='utf-8'))}
recipes = {}
for row in source['rows']:
    base = row['preserved_source']
    stages = []
    for stage in (1, 2):
        attrs = {a['key']: a['values'][stage] for a in row['attributes']}
        ready = row['quality'] == '下品' and bool(attrs) and all(v is not None for v in attrs.values())
        attrs['cooldown'] = row['cooldowns'][stage]
        if 'base_damage' in attrs:
            for i, effect in enumerate(base.get('effects', [])):
                if effect.get('effect') == 'damage':
                    attrs[f'effects.{i}.value'] = attrs['base_damage']
                    break
        if 'armor_gain' in attrs:
            for i, effect in enumerate(base.get('effects', [])):
                if effect.get('effect') == 'restore_armor':
                    attrs[f'effects.{i}.value'] = attrs['armor_gain']
                    break
        if base.get('training') and ready:
            for key in ('description', 'quest_description', 'unlocked_description'):
                if key in base:
                    attrs[key] = base[key].replace(f"每{base['cooldown']}秒", f"每{attrs['cooldown']:g}秒").replace(f"消耗{base['base_stamina_cost']}体力", f"消耗{attrs['base_stamina_cost']}体力")
        stages.append({'confirmed': ready, 'attributes_confirmed': ready, 'attributes': attrs,
                       'fee': row['fees'][stage-1]})
    recipes[row['id']] = {'quality': row['quality'], 'material_options': row['material_options'],
                         'display_attributes': [{'key': a['key'], 'label': a['label'], 'base': a['values'][0]} for a in row['attributes']],
                         'stages': stages}
    if current_items.get(row['id'], base).get('armor_type') == '灵甲':
        for stage in stages:
            if 'armor_capacity' in stage['attributes']:
                stage['attributes']['barrier_capacity'] = stage['attributes'].pop('armor_capacity')
        for attr in recipes[row['id']]['display_attributes']:
            if attr['key'] == 'armor_capacity':
                attr.update(key='barrier_capacity', label='灵盾上限')
            elif attr['key'] == 'armor_gain':
                attr['label'] = '恢复灵盾'
assert len(recipes) == 95
assert sum(r['stages'][0]['confirmed'] for r in recipes.values()) == 22
config['version'] = 2
extension = ROOT / 'data/equipment/expansion_recipes.json'
if extension.exists(): recipes.update(json.loads(extension.read_text(encoding='utf-8'))['recipes'])
addition = ROOT / 'data/equipment/addition_recipes.json'
if addition.exists(): recipes.update(json.loads(addition.read_text(encoding='utf-8'))['recipes'])
completion = ROOT / 'docs/sources/fanpin-enhancement-completion-20261118.json'
if completion.exists():
    completed = json.loads(completion.read_text(encoding='utf-8'))
    if completed.get('status') == 'confirmed':
        from build_fanpin_enhancement_completion import recipe_for
        for row in completed['items']:
            recipes[row['id']] = recipe_for(row, recipes[row['id']])
from equipment_resource_costs import apply_recipe
from equipment_review_revisions import apply_recipe as apply_review_revision
for ident, recipe in recipes.items():
    apply_recipe(ident, recipe)
    apply_review_revision(ident, recipe)
# Latest shared rule overrides the historical per-batch cooldown proposals.
rules = json.loads((ROOT / 'data/equipment/enhancement_rules.json').read_text(encoding='utf-8'))
config['cooldown_reductions_by_level'] = rules['cooldown_reductions_by_level']
for ident, recipe in recipes.items():
    base_cd = float(current_items[ident].get('cooldown', 0))
    for level, stage in enumerate(recipe['stages'], 1):
        attrs = stage['attributes']
        if current_items[ident].get('equipment_rules', {}).get('op') == 'entry_armor':
            attrs['equipment_rules.power'] = attrs.get('armor_gain', current_items[ident]['armor_gain'])
        old_cd = attrs.get('cooldown', base_cd)
        new_cd = round(base_cd - config['cooldown_reductions_by_level'][level], 6) if base_cd else 0
        assert not base_cd or new_cd > 0, f'Cooldown rule requires an explicit decision for {ident}'
        attrs['cooldown'] = new_cd
        for key in ('description', 'quest_description', 'unlocked_description'):
            if key not in attrs:
                continue
            attrs[key] = re.sub(r'冷却([：:]?)[0-9]+(?:\.[0-9]+)?秒', lambda m: f'冷却{m[1]}{new_cd:g}秒', attrs[key])
            attrs[key] = attrs[key].replace(f'每{old_cd:g}秒', f'每{new_cd:g}秒')
# Consumable batches have an independent approved compiler and never inherit
# equipment auxiliary counts or cooldown reductions from this builder.
for ident, authored in json.loads(path.read_text(encoding='utf-8'))['recipes'].items():
    if authored.get('mode') == 'consumable_batch': recipes[ident] = authored
config['recipes'] = recipes
output = json.dumps(config, ensure_ascii=False, indent=2) + '\n'
if '--check' in sys.argv:
    assert path.read_text(encoding='utf-8') == output, 'runtime recipes differ from the reviewed batch'
else:
    path.write_text(output, encoding='utf-8')
print(f'{len(recipes)} recipes: {sum(r["stages"][0]["confirmed"] for r in recipes.values())} executable; confirmed completion decisions preserved')
