"""Check the artifact reference or refresh the generated sections with --write."""

from build_equipment_description_review import DIRECTIONS, ELEMENT, RES, pct, read, support_benefit, support_cost
from build_weapon_encyclopedia import GRADES, ROOT, equipment_entry, equipment_sources, links, sync_guide

from content_build import batch, options

if __name__ == '__main__':
    cli = options()

GUIDE = ROOT / 'docs/法器百科.md'
ROLES = {'attack': '攻击', 'recovery': '恢复', 'defense': '防护', 'utility': '功能'}


def training_only(item):
    return item.get('training_only') or item.get('training')


def trigger(item):
    rule = item.get('equipment_rules', {})
    op = rule.get('op')
    if op == 'reserve':
        return '普通灵盾为0' if rule['action'] == 'barrier' else f"直接攻击将使气血降至上限的{pct(rule['threshold'])}或以下"
    if op == 'training_support':
        action = {'weapon': '耗体武器出手时', 'spell': '耗灵法术施放时'}[rule['target_category']]
        condition = DIRECTIONS[rule['direction']] + '相邻的' + action
        if rule.get('threshold'):
            condition += f"（施法前灵力不低于上限的{pct(rule['threshold'])}）"
        return condition
    if op == 'listener':
        return {
            'talisman': '使用符箓后', 'barrier_broken': '受到敌方主动攻击后，灵盾被击破且自身仍存活',
            'weapon_cost': f"武器自主攻击时，单次消耗至少{rule.get('minimum', 0):g}点体力",
            'practice': f"武器攻击和施法每累计{rule.get('count', 0):g}次",
        }[rule['event']]
    if op == 'conditional':
        return f"{RES[rule['resource']]}低于上限的{pct(rule['threshold'])}" + ('且灵盾未满，每战限1次' if rule.get('once') else '')
    if op == 'missing':
        condition = RES[rule['resource']] + '未满'
        if item.get('hp_cost'):
            condition += f"且气血高于{item['hp_cost']:g}点"
        return condition
    if item.get('requires_missing_armor'):
        return '护甲未满'
    if item.get('barrier_full_stop'):
        return '灵盾未满'
    if op == 'target_accuracy':
        return DIRECTIONS[rule['direction']] + '有相邻武器'
    if not item['cooldown']:
        return '战斗中常驻' if rule.get('battle_only') else '常驻'
    return '修炼或突破时定期触发' if training_only(item) else '定期触发'


def effect_summary(item):
    rule = item.get('equipment_rules', {})
    op = rule.get('op')
    if item.get('training'):
        return '提升修为、功法修炼度或突破进度'
    if op == 'training_support':
        return support_benefit(rule)
    if op == 'cleanse':
        status = '虚弱' if rule['status'] == 'weakness' else rule['status']
        return '移除' + (f"{rule['power']:g}层" if 'power' in rule else '') + status
    if op == 'listener':
        action = rule['action']
        power = rule['power']
        if action == 'derived_attack':
            return f'追加{power:g}点伤害'
        return f"{RES[action]}＋{power:g}"
    if op == 'target_accuracy' or 'accuracy' in rule:
        value = rule['power'] if op == 'target_accuracy' else rule['accuracy']
        target = '目标武器' if op == 'target_accuracy' else '武器自主攻击时'
        return f'{target}命中＋{value * 100:g}个百分点'
    parts = []
    for key, label in [('armor_capacity', '护甲'), ('barrier_capacity', '灵盾'), ('spirit_capacity', '灵力')]:
        value = rule.get(key, item.get(key, 0))
        if value:
            parts.append(f'{label}上限＋{value:g}')
    if op == 'reserve':
        parts.append(f"提供{rule['power']:g}点灵盾" if rule['action'] == 'barrier'
                     else f"每次抵消最多{rule['power']:g}点气血伤害，限一击")
    for effect in item['effects']:
        kind, amount = effect['effect'], effect['value']
        if kind == 'damage':
            parts.append(f'伤害{amount:g}')
        elif kind == 'apply_status':
            gate = '命中后' if effect.get('gate') == 'hit' else ''
            target = {'enemy': '敌方', 'self': '自身'}[effect['target']]
            parts.append(f"{gate}{target}{effect['status']}＋{amount:g}层")
        elif kind in ('restore_capped', 'restore_instant'):
            parts.append(f"{RES[effect['resource']]}＋{amount:g}")
        elif kind in ('restore_armor', 'barrier'):
            parts.append(f"{'护甲' if kind == 'restore_armor' else '灵盾'}＋{amount:g}")
        else:
            raise ValueError(f"{item['name']} 未识别的效果 {kind}")
    if op == 'restore_bonus':
        if rule['condition'] == 'adjacent_element':
            element = ELEMENT[rule['element'].split('.')[-1]]
            parts.append(f"相邻的{element}属性器具每件再＋{rule['power']:g}，最多{rule['limit']}件")
        elif rule['condition'] == 'above_armor':
            parts.append(f"与上方的防具相邻时再＋{rule['power']:g}")
    if op == 'attack_bonus':
        parts.append(f"敌方气血低于{pct(rule['threshold'])}时增伤{pct(rule['ratio'])}")
    if op == 'delayed_attack':
        parts.append(f"延迟{rule['delay']:g}秒")
    if not parts:
        raise ValueError(f"{item['name']} 缺少强化效果摘要")
    return '，'.join(parts)


def stats(item):
    rule = item.get('equipment_rules', {})
    costs = [(label, item.get(key, 0)) for label, key in
             [('气血', 'hp_cost'), ('体力', 'base_stamina_cost'), ('灵力', 'spirit_cost')]]
    if rule.get('op') == 'training_support':
        target = {'weapon': '武器', 'spell': '法术'}[rule['target_category']]
        cost = target + '多消耗' + support_cost(rule)
    else:
        cost = '、'.join(f'{label}{value:g}' for label, value in costs if value)
    cooldown = rule.get('icd', item['cooldown'])
    return [effect_summary(item), cost or '—', f'{cooldown:g}秒' if cooldown else '—']


def catalogue(highlight):
    items = [w for w in read('data/maps/inventory_items.json') if w['category'] == 'artifact']
    recipes, published, prices, materials, tags = equipment_sources()
    if len({w['name'] for w in items}) != len(items) or not items:
        raise ValueError('检查法器条目及名称锚点')
    items.sort(key=lambda w: (GRADES.index(w['quality']), list(ROLES).index(w['artifact_role'])))
    groups = {grade: [w for w in items if w['quality'] == grade] for grade in GRADES}
    out = ['## 法器索引', '', f'共 **{len(items)} 件法器**，含 **{3 * len(items)} 份悬浮说明**。', '',
           '| 品级 | 用途 | 件数 | 法器 |', '| --- | --- | --- | --- |']
    for grade, group in groups.items():
        for role, label in ROLES.items():
            subset = [w for w in group if w['artifact_role'] == role]
            if subset:
                out.append(f'| [{grade}](#{grade}) | {label} | {len(subset)} | {links(subset)} |')
    out += ['', '## 属性速查', '', '| 属性 | 法器 |', '| --- | --- |']
    for key, label in ELEMENT.items():
        subset = [w for w in items if w.get('element') == 'base.element.' + key]
        if key != 'none' and subset:
            out.append(f'| {label} | {links(subset)} |')
    out += ['', '## 修炼与突破专用', '',
            '下表列出未强化时的效果，方向以法器为中心。只计算武器和已习得法术的自主出手。', '',
            '每次出手最多受一件相邻法器辅助。体力或灵力不够时，仍可按原消耗出手。'
            '[醒息铃](#醒息铃)将武器攻击和施法合并计数，未消耗体力或灵力的出手不计入。', '',
            '| 法器 | 触发条件 | 效果 | 消耗 | 冷却 |', '| --- | --- | --- | --- | --- |']
    for item in items:
        if training_only(item):
            out.append('| ' + ' | '.join([links([item]), trigger(item), *stats(item)]) + ' |')
    out.append('')
    for grade, group in groups.items():
        if not group:
            continue
        out += [f'## {grade}', '']
        for item in group:
            key = item['id']
            out += equipment_entry(item, recipes[key], published[key], prices[key], materials, tags, highlight,
                                   title=item['name'], kind='法器', stat_headers=('效果', '消耗', '冷却'),
                                   stage_stats=stats, classification=('用途 | 触发条件', ROLES[item['artifact_role']], trigger(item)))
    return '\n'.join(out)


def sync(write=False):
    sync_guide(GUIDE, 'artifact', catalogue, write)


if __name__ == '__main__':
    sync(cli.write)
    batch.finish(cli)
