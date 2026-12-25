"""Apply only approved cost fields, keeping recipe sources independent."""
import json
from content_build import batch, options, parse, require
from equipment_resource_costs import apply_record, apply_recipe, approved_costs, KEYS


def main():
    cli = options()
    batch.watch("docs/equipment-resource-costs-confirmed.md")
    ledger = approved_costs()
    entries = ledger['items']
    inventory = 'data/maps/inventory_items.json'
    recipes = 'data/equipment/enhancement_recipes.json'
    catalog = parse(batch.read_text(inventory))
    config = parse(batch.read_text(recipes))
    for row in catalog:
        apply_record(row)
    for ident in entries:
        recipe = config['recipes'][ident]
        require(len(recipe['stages']) == 2, f'Invalid enhancement stages: {ident}')
        apply_recipe(ident, recipe)
    for path, data in [(inventory, catalog), (recipes, config)]:
        batch.stage(path, json.dumps(data, ensure_ascii=False, indent=2) + '\n')
    lines = [f"# 器物消耗逐件定稿（{ledger['date']}）", '',
        '用户已确认分档方案；以下均为每次触发的基础费用，顺序为基础／强化1／强化2。临场多武器与状态修正另算。敌方组件、强化材料及灵石费用不变。', '',
        '| 物品 | 品阶 | 原体力 | 现体力 | 原灵力 | 现灵力 | 定价依据 |', '|---|---|---|---|---|---|---|']
    for e in entries.values():
        values = ['／'.join(str(s[k]) for s in e[phase]) for k in KEYS for phase in ('before','stages')]
        lines.append('| ' + ' | '.join([e['name'],e['quality'],*values,e['basis']]) + ' |')
    batch.stage('docs/equipment-resource-costs-confirmed.md', '\n'.join(lines)+'\n')
    batch.finish(cli)
    print(f'RESOURCE COSTS: {len(entries)} items')


if __name__ == '__main__':
    main()
