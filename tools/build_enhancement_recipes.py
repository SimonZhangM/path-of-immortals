"""Compile base recipes, approved expansion, and confirmed completion decisions."""
import json
import re
from pathlib import Path

from content_build import batch, options, require

if __name__ == '__main__':
    cli = options()

ROOT = Path(__file__).resolve().parents[1]
source = json.loads(batch.read_text(ROOT / 'docs/sources/enhancement-preprocessed.json', encoding='utf-8'))
path = ROOT / 'data/equipment/enhancement_recipes.json'
config = json.loads(batch.read_text(path, encoding='utf-8'))
current_items = {row['id']: row for row in json.loads(batch.read_text(ROOT / 'data/maps/inventory_items.json', encoding='utf-8'))}
recipes = {}
require(len(source['rows']) == 95 and source['status'] == 'lower_quality_integrated_higher_quality_deferred',
        "Missing original recipe rows or wrong source status")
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
    current = current_items.get(row['id'], base)
    if current.get('category') == 'armor' and current.get('barrier_capacity', 0) > 0 and not current.get('armor_capacity'):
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
extra = json.loads(batch.read_text(extension))['recipes']
require(len(extra) == 51 and not (recipes.keys() & extra.keys()), "Invalid expansion recipe coverage")
recipes.update(extra)
from build_fanpin_enhancement_completion import recipe_for
completed = json.loads(batch.read_text(ROOT / 'docs/sources/fanpin-enhancement-completion-20261118.json'))
pending = {r['id'] for r in source['rows'] if not recipes[r['id']]['stages'][0]['confirmed']}
require(completed['status'] == 'confirmed' and len(completed['items']) == len(pending)
        and {row['id'] for row in completed['items']} == pending, "Incomplete or unconfirmed completion source")
for row in completed['items']:
    recipes[row['id']] = recipe_for(row, recipes[row['id']])

# Eleven existing armour recipes are deliberately superseded by this batch.
addition = json.loads(batch.read_text(ROOT / 'data/equipment/addition_recipes.json'))['recipes']
require(len(addition) == 34 and len(recipes.keys() & addition.keys()) == 11, "Incomplete armour revision")
recipes.update(addition)
from equipment_resource_costs import apply_recipe, ledger
require(recipes.keys() == ledger().keys(), "Equipment recipes do not cover the cost ledger")
from equipment_review_revisions import apply_recipe as apply_review_revision
for ident, recipe in recipes.items():
    apply_recipe(ident, recipe)
    apply_review_revision(ident, recipe)
# Latest shared rule overrides the historical per-batch cooldown proposals.
rules = json.loads(batch.read_text(ROOT / 'data/equipment/enhancement_rules.json', encoding='utf-8'))
config['cooldown_reductions_by_level'] = rules['cooldown_reductions_by_level']
for ident, recipe in recipes.items():
    base_cd = float(current_items[ident].get('cooldown', 0))
    for level, stage in enumerate(recipe['stages'], 1):
        attrs = stage['attributes']
        # Legacy armor_gain mirrors only periodic armor. Some historical rows
        # copied the value of a barrier effect into this field instead.
        item = current_items[ident]
        if item['category'] == 'armor' and 'armor_gain' in attrs:
            attrs['armor_gain'] = sum(attrs.get(f'effects.{i}.value', e['value'])
                                       for i, e in enumerate(item['effects'])
                                       if e['trigger'] == 'on_activate' and e['effect'] == 'restore_armor')
        if current_items[ident].get('equipment_rules', {}).get('op') == 'entry_armor':
            attrs['equipment_rules.power'] = attrs.get('armor_gain', current_items[ident]['armor_gain'])
        old_cd = attrs.get('cooldown', base_cd)
        new_cd = round(base_cd - config['cooldown_reductions_by_level'][level], 6) if base_cd else 0
        if recipe.get('custom_cooldown'):
            new_cd = attrs['cooldown']
        assert not base_cd or new_cd > 0, f'Cooldown rule requires an explicit decision for {ident}'
        attrs['cooldown'] = new_cd
        for key in ('description', 'quest_description', 'unlocked_description'):
            if key not in attrs or not base_cd:
                continue
            attrs[key] = re.sub(r'(?m)^冷却([：:]?)[0-9]+(?:\.[0-9]+)?秒', lambda m: f'冷却{m[1]}{new_cd:g}秒', attrs[key])
            attrs[key] = attrs[key].replace(f'每{old_cd:g}秒', f'每{new_cd:g}秒')
from build_consumable_integration_20261202 import talisman_recipes
recipes.update(talisman_recipes(list(current_items.values())))
for ident, recipe in recipes.items():
    require(len(recipe['stages']) == 2, f"Expected two upgrades: {ident}")
    for stage in recipe['stages']:
        require(stage['confirmed'] is True and stage['attributes_confirmed'] is True
                and type(stage['fee']) is int and stage['fee'] >= 0
                and stage['attributes'] and None not in stage['attributes'].values(),
                f"Invalid enhancement: {ident}")
config['recipes'] = recipes
output = json.dumps(config, ensure_ascii=False, indent=2) + '\n'
batch.stage(path, output, encoding='utf-8')
print(f'{len(recipes)} recipes: {sum(r["stages"][0]["confirmed"] for r in recipes.values())} executable; confirmed completion decisions preserved')

if __name__ == '__main__':
    batch.finish(cli)
