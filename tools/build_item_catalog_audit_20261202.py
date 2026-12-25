"""Build review-only catalog and evidence from the isolated Godot export.

Does not alter runtime data, images, saves, or any approved design source.
"""
from collections import Counter
from hashlib import sha256
import json
from pathlib import Path

from content_build import batch, options

if __name__ == '__main__':
    cli = options(historical=True)

ROOT = Path(__file__).resolve().parents[1]
EXPORT = ROOT / 'artifacts/item-audit-20261202/catalog.json'


def read_json(path):
    return json.loads(batch.read_text(ROOT / path, encoding='utf-8'))


def cell(value):
    return str(value).replace('|', '／').replace('\n', '<br>')


def main():
    raw = json.loads(batch.read_text(EXPORT, encoding='utf-8'))
    records = sorted(raw['records'], key=lambda r: (r['category'], r.get('quality', ''), r['id']))
    prices = read_json('data/shops/item_base_prices.json')['prices']
    recipes_text = batch.read_text(ROOT / 'data/equipment/enhancement_recipes.json', encoding='utf-8')
    alchemy_text = batch.read_text(ROOT / 'data/alchemy/recipes.json', encoding='utf-8')
    cat_names = {'weapon': '武器', 'armor': '防具', 'artifact': '法器', 'pill': '丹药',
                 'pill_recipe': '丹方', 'talisman': '符箓', 'throwable': '暗器',
                 'beast': '兽材', 'plant': '草木', 'mineral': '矿材', 'key': '关键物品',
                 'food': '食物', 'misc': '杂物', 'board': '阵盘', 'book': '功法书', 'spell': '法术'}
    counts = dict(Counter(r['category'] for r in records))
    equipment = [r for r in records if r['category'] in ('weapon', 'armor', 'artifact')]
    missing_icons = [r['id'] for r in records if not r.get('icon', '').startswith('res://')
                     or not (ROOT / r.get('icon', '')[6:]).is_file()]
    missing_enhancements = [r['id'] for r in equipment if [v['level'] for v in r['audit_versions']] != [0, 1, 2]]
    missing_materials = [r['id'] for r in equipment if not r.get('material_tags')]
    unused_materials = [r for r in records if r['category'] == 'beast'
                        and r['id'] not in recipes_text and r['id'] not in alchemy_text]
    assert len({r['id'] for r in records}) == len(records) == 422
    assert len(equipment) == 153 and not missing_enhancements and not missing_materials
    if missing_icons:
        raise SystemExit("The 2026-12-02 snapshot references retired icons. Use the current Markdown catalogues.")
    assert len(raw['enemies']) == 18 and len(raw['enemy_items']) == 75
    assert all(x['description'].strip() for x in raw['enemy_items'].values())
    assert len(unused_materials) == 30

    paths = ['data/maps/inventory_items.json', 'data/maps/enemy_materials.json',
             'data/maps/enhancement_materials.json', 'data/maps/pill_recipes.json',
             'data/equipment/enhancement_recipes.json', 'data/equipment/functional_descriptions.json',
             'data/equipment/README.md', 'data/alchemy/recipes.json', 'data/shops/item_base_prices.json',
             'data/shops/trade_rules.json', 'data/shops/qingshizhen_sect.json',
             'data/shops/qinglanzong_sect.json', 'data/shops/qingshizhen_blacksmith.json',
             'scripts/simulation/combat_timeline.gd', 'scripts/simulation/t01_combat_rules.gd',
             'tools/audit_current_item_catalog.gd']
    paths += [str(p.relative_to(ROOT)).replace('\\', '/') for p in sorted((ROOT / 'data/enemies').glob('*.json'))]
    source_hashes = {p: sha256((ROOT / p).read_bytes()).hexdigest() for p in paths}
    evidence = {'date': '2026-12-02', 'status': 'review_only_not_approved',
                'runtime_write_authorized': False, 'catalog_count': len(records),
                'physical_count': len(records) - counts['book'] - counts['spell'],
                'counts': counts, 'equipment_with_two_enhancements': len(equipment),
                'enemy_definition_count': len(raw['enemies']), 'enemy_loadout_item_count': len(raw['enemy_items']),
                'checks': {'missing_icons': missing_icons, 'missing_equipment_enhancements': missing_enhancements,
                           'missing_equipment_material_tags': missing_materials},
                'beast_materials_not_in_enhancement_or_alchemy': [{'id': r['id'], 'name': r['name']} for r in unused_materials],
                'sources_sha256': source_hashes,
                'export_sha256': sha256(EXPORT.read_bytes()).hexdigest(),
                'catalog': [{'id': r['id'], 'name': r['name'], 'category': r['category'],
                             'quality': r.get('quality', ''), 'base_price': prices.get(r['id']),
                             'enhancement_levels': [v['level'] for v in r['audit_versions']],
                             'icon': r.get('icon', '')} for r in records]}
    batch.stage(ROOT / 'docs/sources/item-audit-20261202.json', json.dumps(evidence, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')

    lines = ['# 现行逐件物品目录审查｜2026-12-02', '',
             '**现行数据快照，不含候选改动。** [结论与符箓／暗器草案](item-audit-and-consumable-design-20261202.md)。', '',
             '来源为实际Registry导出。共422条（实物330、书36、法术56）；另列18敌人使用的75件不同战斗物品。原价是统一基准价，空值不等于遗漏：食物沿服务价，关键物品和书术有各自规则；香买2卖1采用固定报价。不是主角持有清单。', '',
             '“阶段”列0／1／2表示已有普通装备强化阶段，只有0不代表该类应该强制配置装备强化。正文为原始阶段实际功能说明；材质内部保存，不建议展示在游戏。', '']
    for category, label in cat_names.items():
        subset = [r for r in records if r['category'] == category]
        lines += [f'## {label}（{len(subset)}）', '', '| 名称／ID | 品级 | 原价 | 阶段 | 当前功能说明 |', '| --- | --- | ---: | --- | --- |']
        for r in subset:
            price = prices.get(r['id'], '—')
            stages = '／'.join(str(v['level']) for v in r['audit_versions'])
            desc = r['audit_versions'][0]['description']
            lines.append(f"| {cell(r['name'])}<br>`{r['id']}` | {cell(r.get('quality') or '—')} | {price} | {stages} | {cell(desc)} |")
        lines += ['']
    lines += ['## 敌方战斗物品（75）', '', '只列上阵定义；掉落兽材已在前面兽材表列出。功能说明不自动继承给掉落物。', '',
              '| 名称／ID | 使用者 | 当前战斗说明 |', '| --- | --- | --- |']
    users = {}
    for enemy in raw['enemies']:
        for placement in enemy.get('loadout', []):
            users.setdefault(placement['item_id'], set()).add(enemy['name'])
    for item_id, row in sorted(raw['enemy_items'].items()):
        lines.append(f"| {cell(row['record']['name'])}<br>`{item_id}` | {cell('、'.join(sorted(users[item_id])))} | {cell(row['description'])} |")
    batch.stage(ROOT / 'docs/item-catalog-audit-20261202.md', '\n'.join(lines) + '\n', encoding='utf-8')
    print('Audit passed: 422 catalog rows, 153 complete equipment routes, 18 enemies, 75 enemy items, all icon paths present.')


if __name__ == '__main__':
    main()
    batch.finish(cli)
