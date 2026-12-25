"""Refresh or check the combined throwable and talisman guide against the game's tooltips."""
import json
import os
from pathlib import Path
import subprocess
import tempfile

from build_equipment_description_review import ELEMENT, equipment_versions, pct, read
from build_weapon_encyclopedia import (GRADES, REALMS, ROOT, STAGES, TYPES, equipment_sources,
                                       sync_guide, tooltip)

from content_build import batch, options

if __name__ == '__main__':
    cli = options()

GUIDE = ROOT / 'docs/暗器与符箓百科.md'
FAMILIES = {'instant': '即用型', 'sustained': '持续型', 'passive': '被动型'}


def runtime_text(family='consumable'):
    """Run the matching Godot tooltip exporter with an isolated user directory."""
    (ROOT / 'tmp').mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=ROOT / 'tmp', prefix=f'{family}-doc-') as directory:
        env = dict(os.environ)
        env[f'POI_{family.upper()}_DOC_DIR'] = directory
        for key in ('APPDATA', 'LOCALAPPDATA'):
            folder = Path(directory) / key
            folder.mkdir()
            env[key] = str(folder)
        subprocess.run(['powershell', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File',
                        'tests/run_t01.ps1', '-Script', f'res://tools/export_{family}_tooltips.gd'],
                       cwd=ROOT, env=env, check=True)
        return json.loads((Path(directory) / 'tooltips.json').read_text(encoding='utf-8'))


def element(item):
    return ELEMENT[item['element'].split('.')[-1]]


def table(headers, rows):
    def line(cells):
        if len(cells) != len(headers):
            raise ValueError(f'列数不符 {cells}')
        return '| ' + ' | '.join(str(value) for value in cells) + ' |'
    return [line(headers), line(['---'] * len(headers)), *map(line, rows), '']


def link(item):
    return f"[{item['name']}](#{item['name']})"


def throwable_bonus(item):
    statuses = {}
    for effect in item['effects']:
        if effect['effect'] == 'apply_status':
            condition = {'hit': '命中后', 'hp_damage': '伤及气血后'}[effect['gate']]
            statuses.setdefault(condition, []).append(f"{effect['value']}层{effect['status']}")
        elif effect['effect'] != 'damage':
            raise ValueError(effect)
    parts = [condition + '施加' + '、'.join(values) for condition, values in statuses.items()]
    rule = item.get('equipment_rules', {})
    if rule.get('op') == 'attack_bonus' and rule.get('condition') == 'target_status':
        parts.append(f"敌方已有{rule['status']}时增伤{pct(rule['ratio'])}")
    elif rule.get('op') == 'hit_reduce_armor':
        parts.append(f"扣除护甲后再削减{rule['power']}点")
    elif rule:
        raise ValueError(rule)
    return '、'.join(parts) or '—'


def talisman_metric(item):
    """A compact label and stage value for comparison. Full conditions come from ItemTooltip."""
    e, = item['effects']
    op = e['op']
    if op in ('damage', 'damage_with_status', 'damage_then_reduce_armor'):
        attack = element(item) + '伤' if e['attack_type'] == '法术型' else e['attack_type'] + '伤害'
        if op == 'damage_with_status':
            attack += f"＋{e['layers']}层{e['status']}"
        if op == 'damage_then_reduce_armor':
            attack += f"＋削甲{e['armor_loss']}点"
        return attack, f"{e['amount']}点"
    if op == 'apply_status':
        return e['status'], f"{e['amount']}层"
    if op in ('cleanse_layers', 'apply_statuses'):
        label = '、'.join(e['statuses'])
        values = list(e['statuses'].values())
        if op == 'cleanse_layers':
            if len(set(values)) != 1:
                raise ValueError('请分别列出各状态的净化层数')
            return '净化' + label, ('各' if len(values) > 1 else '') + f'最多{values[0]}层'
        return label, '、'.join(f'{v}层' for v in values)
    if op == 'sustained_buff':
        if e['kind'] == 'avoid_attack':
            return '持续时间／抵挡次数', f"{e['duration']}秒／{e['charges']}次"
        label = {'damage_bonus': '直接攻击增伤', 'damage_reduction': '直接攻击减伤',
                 'stamina_reduction': '体力消耗减少', 'spirit_reduction': '灵力消耗减少'}[e['kind']]
        return label, pct(e['value'])
    if op in ('sustained_accuracy', 'sustained_critical_chance'):
        label = '武器命中提高' if op == 'sustained_accuracy' else '武器暴击率提高'
        return label, f"{e['value'] * 100:g}个百分点"
    if op == 'status_pulses':
        return f"每次获得{e['status']}", f"{e['amount']}层"
    if op == 'sustained_armor_gain':
        return '护甲加成／单次上限', f"{pct(e['ratio'])}／{e['per_event_cap']}点"
    if op == 'passive_resource_after_heal':
        return '治疗后回复体力／灵力', f"{e['stamina']}点／{e['spirit']}点"
    if op == 'passive_refund_on_miss':
        return '未命中返还体力', f"最多{e['per_card_cap']}点"
    if op == 'passive_burn_on_hit':
        return '追加' + e['status'], f"{e['amount']}层"
    label = {'reduce_armor': '削减护甲', 'provide_armor': '提供护甲',
             'passive_barrier_on_break': '破盾后提供灵盾',
             'passive_stamina_on_hp_hit': '伤及气血后回复体力'}[op]
    return label, f"{e['amount']}点"


def basic_info(item, price):
    path = item['icon'].removeprefix('res://')
    if not (ROOT / path).is_file():
        raise FileNotFoundError(path)
    name = item['name']
    image = f'[<img src="../{path}" width="32" alt="{name}">](../{path})'
    size = f"{item['footprint_columns']}×{item['footprint_rows']}"
    realm = REALMS[max(GRADES.index(item['quality']) - 1, item.get('required_use_realm_order', 0))]
    accuracy = pct(item['hit_chance']) if 'hit_chance' in item else '—'
    thrown = item['category'] == 'throwable'
    kind = item['damage_type'] if thrown else FAMILIES[item['talisman_type']]
    overview = table(['图', '品级', '攻击' if thrown else '类型', '属性', '占格', '基础命中', '可用境界', '原价'],
                     [[image, item['quality'], kind, element(item), size, accuracy, realm + '起', price]])
    return [f'### {name}', '', *overview, f"> “{item['flavor_description']}”", '']


def stage_table(versions, recipe, materials):
    duration = all('duration' in v['effects'][0] and 'charges' not in v['effects'][0] for v in versions)
    rows = []
    for level, version in enumerate(versions):
        label, value = talisman_metric(version)
        material = fee = '—'
        if level:
            stage = recipe['stages'][level - 1]
            material = f"{materials[stage['material_id']]}×{stage['material_count']}"
            fee = stage['fee']
        time = [f"{version['effects'][0]['duration']}秒"] if duration else []
        rows.append([STAGES[level], value, *time, version['spirit_cost'], material, fee])
    return table(['阶段', label, *(['持续时间'] if duration else []), '灵耗', '每批材料', '每批手工费'], rows)


def catalogue(highlight):
    items = [r for r in read('data/maps/inventory_items.json') if r['category'] in ('throwable', 'talisman')]
    throws = [r for r in items if r['category'] == 'throwable']
    talismans = [r for r in items if r['category'] == 'talisman']
    throws.sort(key=lambda r: (GRADES.index(r['quality']), (*TYPES, '法术型').index(r['damage_type'])))
    talismans.sort(key=lambda r: (list(FAMILIES).index(r['talisman_type']), GRADES.index(r['quality'])))
    recipes, _, prices, materials, tags = equipment_sources()
    bodies = runtime_text()
    if len({r['name'] for r in items}) != len(items) or set(bodies) != {r['id'] for r in items}:
        raise ValueError('物品重名或游戏悬浮说明与目录不一致')
    versions = {}
    for item in throws:
        key = item['id']
        if key in recipes or len(bodies[key]) != 1:
            raise ValueError(f"{item['name']} 暗器强化规则有变，请更新表格")
    for item in talismans:
        key = item['id']
        recipe = recipes[key]
        stages = [v for _, v in equipment_versions(item, recipe)]
        if len(stages) != 3 or recipe.get('mode') != 'consumable_batch' or recipe['max_batch_size'] != 20:
            raise ValueError(f"{item['name']} 需要核对批量强化规则")
        if bodies[key] != [v['description'] for v in stages]:
            raise ValueError(f"{item['name']} 各阶段的悬浮说明与游戏不符")
        versions[key] = stages

    out = ['## 暗器索引', '', f'共 **{len(throws)} 种暗器**。表中列出基础伤害。'
           '暗器基础命中为 90%，不触发普通暴击。攻击被完全抵挡时，不触发命中附效。', '',
           '斩击、穿刺和钝击暗器命中时可触发[锋痕](武器百科.md#暗器与锋痕)，法术型暗器不能触发。', '']
    out += table(['暗器', '品级', '攻击', '属性', '伤害', '冷却', '附加效果', '原价'],
                 [[link(t), t['quality'], t['damage_type'], element(t), t['base_damage'],
                   f"{t['cooldown']:g}秒", throwable_bonus(t), prices[t['id']]] for t in throws])
    out += ['## 符箓索引', '', f'共 **{len(talismans)} 种符箓**。灵耗按每张计算，持续型只在使用时消耗灵力。'
            '表中列出主要效果，触发条件见各符的悬浮说明。', '']
    for family, title in FAMILIES.items():
        group = [t for t in talismans if t['talisman_type'] == family]
        rows = []
        for item in group:
            key = item['id']
            metrics = [talisman_metric(v) for v in versions[key]]
            if len({label for label, _ in metrics}) != 1:
                raise ValueError(f"{item['name']} 的强化会改变效果类型，请分别说明")
            rows.append([link(item), item['quality'], metrics[0][0], *[value for _, value in metrics],
                         item['spirit_cost'], prices[key]])
        out += [f'### {title}', '', f'[{len(group)} 种 · 查看逐件说明](#{title}符箓)', '']
        out += table(['符箓', '品级', '主要效果', *STAGES, '灵耗', '原价'], rows)

    section = ''
    for item in throws + talismans:
        key = item['id']
        thrown = item['category'] == 'throwable'
        heading = item['quality'] + '暗器' if thrown else FAMILIES[item['talisman_type']] + '符箓'
        if heading != section:
            section = heading
            out += [f'## {section}', '']
        out += basic_info(item, prices[key])
        panels = [tooltip(text, highlight) for text in bodies[key]]
        out += ['**悬浮说明**' if thrown else '**悬浮说明 · 未强化**', '', panels[0], '']
        if not thrown:
            out += stage_table(versions[key], recipes[key], materials)
        material = '、'.join(tags[tag]['name'] for tag in item['material_tags'])
        out += [f'**材质**　{material}', '']
        if not thrown:
            out += ['<details><summary>查看强化一次、二次的悬浮说明</summary>', '',
                    *table(STAGES[1:], [panels[1:]]), '</details>', '']
        index = '暗器索引' if thrown else FAMILIES[item['talisman_type']]
        out += [f'[↑ 返回索引](#{index})　·　`{key}`', '']
    return '\n'.join(out)


if __name__ == '__main__':
    sync_guide(GUIDE, 'consumable', catalogue, cli.write)
    batch.finish(cli)
