"""Build the player armor reference from published stages and actual set combinations."""
from collections import Counter

from build_equipment_description_review import build_armor_links, player_armor_catalog, read
from build_weapon_encyclopedia import GRADES, ROOT, equipment_entry, equipment_sources, sync_guide

from content_build import batch, options

if __name__ == '__main__':
    cli = options()

GUIDE = ROOT / 'docs/防具百科.md'
TYPES = ('轻甲', '重甲', '灵甲')
SLOTS = ('身甲', '头具', '护具·肩', '护具·臂', '护具·腰', '护具·腿', '盾')


def stats(item):
    rule = item.get('equipment_rules', {})
    op = rule.get('op')
    barrier = item.get('barrier_capacity', 0) > 0
    capacity = item['barrier_capacity' if barrier else 'armor_capacity']
    opening, effects, timers = '—', [], []
    if item['cooldown']:
        timers.append(f"{item['cooldown']:g}秒")
    for effect in item['effects']:
        amount = effect['value']
        if effect['effect'] == 'restore_armor':
            effects.append(f'护甲+{amount:g}')
            opening = f"专属 {capacity:g}" if item.get('entry_from_capacity') else f"{amount / 2:g}／{amount:g}"
        elif effect['effect'] == 'barrier':
            effects.append(f'灵盾+{amount:g}')
            if effect['trigger'] == 'on_activate' and item['cooldown'] > 0 and op not in ('listener', 'opening_armor'):
                opening = f"{amount / 2:g}／{amount:g}"
        elif effect['effect'] == 'apply_status':
            reactive = effect['trigger'] == 'on_attacked'
            if reactive:
                timers.append(f"受击{effect['cooldown']:g}秒")
            effects.append(f"{'受击' if reactive else ''}{effect['status']}×{amount:g}")
        else:
            raise ValueError(f"未收录的防具效果 {effect}")
    if op == 'opening_armor':
        opening = f"仅开战 {rule['power']:g}"
    elif op == 'listener':
        event = {'attacked': '受击反击', 'weapon_hit': '武器命中', 'spell': '施法',
                 'pill': '用丹', 'heal': '治疗转盾'}[rule['event']]
        effect = {'armor': '护甲+', 'barrier': '灵盾+', 'counter': '伤害'}[rule['action']]
        if rule['event'] == 'heal':
            effect = f"{rule['ratio']:.0%}，最多"
        effects.append(f"{event} {effect}{rule['power']:g}")
        if rule.get('icd'):
            timers.append(f"{rule['icd']:g}秒")
    elif op == 'restore_bonus':
        if rule['condition'] == 'corner':
            effects.append(f"角落额外+{rule['power']:g}")
        elif rule['condition'] == 'low_armor':
            effects.append(f"低于{rule['threshold']:.0%}时提高{rule['ratio']:.0%}")
    elif op == 'passive':
        if 'evasion' in rule:
            effects.append(f"闪避+{rule['evasion'] * 100:g}个百分点")
        if 'spirit_capacity' in rule:
            effects.append(f"战斗中灵力上限+{rule['spirit_capacity']:g}")
        if 'spell_reduction' in rule:
            effects.append(f"法术直伤−{rule['spell_reduction']:.0%}")
        if 'unarmored_reduction' in rule:
            effects.append(f"护甲为0时物理直伤−{rule['unarmored_reduction']:.0%}")
    elif op not in (None, 'missing'):
        raise ValueError(f"未收录的防具机制 {op}")
    if item.get('shield_reflect'):
        effects.append(f"储能反弹{item['shield_reflect']:.0%}")
    if pair := item.get('paired_armor_bonus'):
        partner = player_armor_catalog()[pair['item_id']]['name']
        bonus = f"上限+{pair['capacity']}、" if pair.get('capacity') else ''
        resource = '灵盾' if 'barrier_recovery' in pair else '护甲'
        gain = pair.get('barrier_recovery', pair.get('recovery'))
        entry = '' if item.get('entry_from_capacity') else '（计入上阵基数）'
        effects.append(f"与{partner}同阵时{bonus}每轮{resource}+{gain}{entry}")
    costs = [f"{item[k]:g}{label}" for k, label in (('base_stamina_cost','体力'), ('spirit_cost','灵力')) if item.get(k)]
    return [f'+{capacity:g}', opening, '<br>'.join(effects) or '仅增上限',
            '、'.join(costs) or '—', '<br>'.join(timers) or '—']


def catalogue(highlight):
    items = [w for w in read('data/maps/inventory_items.json') if w['category'] == 'armor']
    recipes, published, prices, materials, tags = equipment_sources()
    counts = Counter(w['name'] for w in items)
    titles = {w['id']: (w['quality'] if counts[w['name']] > 1 else '') + w['name'] for w in items}
    if len(set(titles.values())) != len(items):
        raise ValueError('防具条目重名，请区分锚点')

    def link(w):
        name = titles[w['id']]
        return f'[{name}](#{name})'

    def combination(t):
        body, *parts = map(link, t['items'])
        selection = f"中任选{t['any_slots']}件" if t['any_slots'] else ''
        return body + ' ＋ ' + '、'.join(parts) + selection + '。套件需与身甲相邻。'

    items.sort(key=lambda w: (GRADES.index(w['quality']), SLOTS.index(w['subcategory']),
                              TYPES.index(w['armor_type']) if w['subcategory'] == '身甲' else 0))
    groups = {g: [w for w in items if w['quality'] == g] for g in GRADES}
    sets = build_armor_links(items)
    trios = [t for w in items for t in sets.get(w['id'], []) if t['items'][0]['id'] == w['id']]
    out = ['## 防具索引', '',
           f'共 **{len(items)} 件防具**，含 **{len(items)*3} 份悬浮说明**。' +
           '　·　'.join(f'[{g}](#{g}) {len(group)}件' for g, group in groups.items() if group), '',
           '| 序号 | 品级 | 分类 | 防具 |', '| --- | --- | --- | --- |']
    rows = []
    indexed = []
    for grade, group in groups.items():
        for w in group:
            for t in sets.get(w['id'], []):
                if t['items'][0]['id'] != w['id']:
                    continue
                rows.append((grade, w['armor_type'] + '套装', '、'.join(map(link, t['items']))))
                indexed.extend(part['id'] for part in t['items'])
        for kind in (*TYPES, *SLOTS[1:-1]):
            parts = [w for w in group if w.get('armor_type', w['subcategory']) == kind and w['id'] not in sets]
            if parts:
                rows.append((grade, kind + '散件', '、'.join(map(link, parts))))
                indexed.extend(w['id'] for w in parts)
    shields = []
    for grade, group in groups.items():
        parts = [w for w in group if w['subcategory'] == '盾']
        if parts:
            shields.append(grade + '　' + '、'.join(map(link, parts)))
            indexed.extend(w['id'] for w in parts)
    if shields:
        rows.append(('各品级', '盾', '<br>'.join(shields)))
    if Counter(indexed) != Counter(w['id'] for w in items):
        raise ValueError('防具索引有重复或漏项')
    for i, (grade, kind, names) in enumerate(rows, 1):
        out.append(f'| {i} | {grade} | {kind} | {names} |')
    out += ['', '## 套装联动', '',
            f'共 **{len(trios)} 套**，涉及 **{len(sets)} 件防具**。**联动只由身甲触发**，配件仅参与成套。套件须分别与身甲上下或左右相邻，斜角接触无效。皮护甲任选两种不同的皮件，重复部位只计一次。须同系列、同品级，强化次数可不同，同系列只算一组。', '',
            '| 品级 | 联动物品 | 联动效果 |', '| --- | --- | --- |']
    for t in trios:
        out.append(f"| {t['items'][0]['quality']} | {combination(t)} | {t['effect']} |")
    out.append('')
    for grade, group in groups.items():
        if not group:
            continue
        out += [f'## {grade}', '']
        for w in group:
            key = w['id']
            extra = []
            if w.get('art_status', '').startswith('暂借'):
                extra += [f"配图说明　{w['art_status']}。", '']
            for t in sets.get(key, []):
                extra += [f"**[套装](#套装联动)**　{combination(t)}", '']
            label = '灵盾' if w.get('barrier_capacity', 0) else '护甲'
            headers = (label + '上限', '上阵' + label + '（半／全）', '效果', '每次消耗', '冷却或间隔')
            out += equipment_entry(w, recipes[key], published[key], prices[key], materials, tags, highlight,
                                   title=titles[key], kind='防具', stat_headers=headers, stage_stats=stats, extra=extra)
    return '\n'.join(out)


def sync(write=False):
    sync_guide(GUIDE, 'armor', catalogue, write)


if __name__ == '__main__':
    sync(cli.write)
    batch.finish(cli)
