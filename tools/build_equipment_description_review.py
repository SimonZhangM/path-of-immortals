"""Build a review document, never edit runtime item data or save files.

Run export_equipment_description_review.gd first for actual runtime tooltip text.
"""
from __future__ import annotations

import hashlib
import html
import json
import re
import copy
from collections import Counter, defaultdict
from functools import lru_cache
from pathlib import Path

from content_build import batch, options, require

if __name__ == '__main__':
    cli = options(review=True)

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'output/review/equipment-descriptions-20261118'
SNAP = ROOT / 'artifacts/equipment-description-review-20261118/runtime-snapshot.json'
RES = {'hp': '气血', 'stamina': '体力', 'spirit': '灵力', 'armor': '护甲', 'barrier': '灵盾'}
ELEMENT = {'none': '无', 'metal': '金', 'wood': '木', 'water': '水', 'fire': '火', 'earth': '土', 'wind': '风', 'thunder': '雷'}
CAT = {'weapon': '武器', 'armor': '防具', 'artifact': '法器', 'item': '敌方组件'}
ENEMY_ARMOR_TYPES = {}
ENEMY_BODY_ELEMENTS = defaultdict(set)
for _path in (ROOT / 'data/enemies').glob('*.json'):
    _enemy = json.loads(batch.read_text(_path, encoding='utf-8-sig'))
    for _entry in _enemy.get('loadout', []):
        ENEMY_ARMOR_TYPES.setdefault(_entry['item_id'], set()).add(_enemy.get('innate_armor_type', '无甲'))
        ENEMY_BODY_ELEMENTS[_entry['item_id']].add(_enemy.get('element', 'base.element.none'))
BUFFS = {'反锋', '生机', '润脉', '附炎', '坚韧', '轻灵', '雷蕴'}
ORDER = ['专属法术', '招式', '攻击', '防护', '上阵', '上阵防护', '上限', '恢复', '增益', '减益', '净化', '特性', '套装', '联动', '消耗', '冷却']


def read(path):
    return json.loads(batch.read_text(ROOT / path, encoding='utf-8'))


def n(value):
    return f'{value:g}' if isinstance(value, (int, float)) else str(value)


def pct(value):
    return n(round(value * 100, 6)) + '%'


def norm(raw):
    c = dict(raw.get('combat', {}))
    c['boss_spell'] = '首领专属法术' in raw.get('tags', [])
    for k in ('id', 'name', 'quality', 'effects', 'cooldown', 'element', 'armor_capacity', 'barrier_capacity', 'defense', 'uses_per_unit', 'training', 'material_tags'):
        if k in raw:
            c[k] = raw[k]
    c['category'] = raw.get('category', raw.get('type', 'item'))
    c['base_stamina_cost'] = raw.get('stamina_cost', 0)
    c['spirit_cost'] = raw.get('spirit_cost', 0)
    c['rule_version'] = raw.get('rule_version', 0)
    c['size'] = raw.get('size', [1, 1])
    return c


@lru_cache(maxsize=1)
def player_armor_catalog():
    return {r['id']: r for r in read('data/maps/inventory_items.json') if r['category'] == 'armor'}


@lru_cache(maxsize=1)
def player_armor_links():
    return build_armor_links(player_armor_catalog().values())


DIRECTIONS = {'up': '上方', 'down': '下方', 'left': '左侧', 'right': '右侧'}


def support_cost(rule):
    return '和'.join(f'{n(value)}点{resource}' for value, resource in
                     [(rule['power'], '体力'), (rule['secondary'], '灵力')] if value)


def support_benefit(rule):
    return '增加修为或突破进度' if rule['target_category'] == 'weapon' else '提升修炼收益或突破进度'


def support_description(rule):
    direction = DIRECTIONS[rule['direction']]
    target = {'weapon': '耗体武器每次出手', 'spell': '耗灵法术每次施放'}[rule['target_category']]
    text = f'修炼或突破时，{direction}相邻的{target}多消耗{support_cost(rule)}，{support_benefit(rule)}。'
    if rule.get('threshold'):
        text += f"施法前灵力须达到上限的{pct(rule['threshold'])}。"
    if rule['power'] and rule['secondary']:
        return text + '体力或灵力不足时，两者都不额外消耗'
    return text + ('体力' if rule['power'] else '灵力') + '不足时不额外消耗'


def proposed(c):
    lines = defaultdict(list)
    notes = []

    def add(label, value):
        # Defensive resources use the same wording on both sides and on artifacts.
        # HP/stamina/spirit restoration keeps its resource-specific language.
        if label == '恢复' and ('护甲' in value or '灵盾' in value):
            label = '防护'
            value = re.sub(r'恢复(?=(?:\d+(?:\.\d+)?点)?(?:普通)?(?:护甲|灵盾))', '提供', value)
            value = value.replace('护甲恢复量', '提供的护甲量').replace('灵盾恢复量', '提供的灵盾量')
        text = value.rstrip('。') + '。'
        if text not in lines[label]:
            lines[label].append(text)

    def cost_text(stamina=0, spirit=0, hp=0):
        return '、'.join(f'{n(v)}点{RES[k]}' for k, v in [('hp', hp), ('stamina', stamina), ('spirit', spirit)] if v > 0)

    q = c.get('equipment_rules', {})
    op = q.get('op', '')
    cd = c.get('cooldown', 0)
    cat = c['category']
    player_armor = cat == 'armor' and c['id'].startswith('base.map_item.')
    if player_armor:
        if pair := c.get('paired_armor_bonus'):
            partner = player_armor_catalog()[pair['item_id']]
            capacity = f"护甲上限增加{n(pair['capacity'])}点，" if pair.get('capacity') else ''
            key, resource = ('barrier_recovery', '灵盾') if 'barrier_recovery' in pair else ('recovery', '护甲')
            add('特性', f"与{partner['name']}同时上阵时，{capacity}{c['name']}每次触发额外回复{n(pair[key])}点{resource}")
        for link in player_armor_links().get(c['id'], []):
            add('套装', link['set_text'])
            if link['items'][0]['id'] == c['id']:
                add('联动', link['link_text'])
        if c.get('equipment_note'):
            assert c['equipment_note'] == '\n'.join(f'{k}：{lines[k][0]}' for k in ('套装', '联动')), c['id']
    effects = c.get('effects', [])
    active = [e for e in effects if e.get('trigger') == 'on_activate']
    reactive = any(e.get('trigger') == 'on_attacked' for e in effects)
    periodic_defense = any(e['effect'] in ('restore_armor', 'barrier') for e in active)
    if player_armor and cd > 0 and op not in ('listener', 'opening_armor') and any(
        e['effect'] == 'barrier' and e.get('value', 0) > 0 and e.get('target', 'self') == 'self'
        and e.get('gate', 'always') == 'always' for e in active
    ):
        add('上阵', '首次上阵按每轮回盾量计算，灵甲全额，轻甲和重甲一半，无甲不提供')
    if cd > 0 and c.get('barrier_capacity', 0) > 0 and ENEMY_ARMOR_TYPES.get(c['id']) == {'灵甲'}:
        opening = sum(e['value'] for e in active if e['effect'] == 'barrier')
        if opening > 0:
            add('上阵', f'开战时提供{n(opening)}点灵盾')
    periodic_armor = cd > 0 and op not in ('listener', 'opening_armor') and any(e['effect'] == 'restore_armor' and e.get('value',0)>0 for e in active)
    if periodic_armor:
        armor_types = {c.get('armor_type')} if cat == 'armor' else ENEMY_ARMOR_TYPES.get(c['id'],set())
        if player_armor and c.get('entry_from_capacity'):
            add('上阵', f"首次上阵时提供{n(c['armor_capacity'])}点护甲，不受主甲型影响")
        elif player_armor:
            add('上阵', '首次上阵按每轮回甲量计算，重甲全额，轻甲和灵甲一半，无甲不提供')
        elif armor_types == {'轻甲'}:
            add('上阵', '开战时，直接按一次触发回复量的一半提供护甲')
        elif armor_types & {'轻甲','重甲'}:
            amount = '完整数值' if armor_types == {'重甲'} else '轻甲取一半、重甲取完整数值'
            add('上阵防护', f'开战或本场首次上阵，按当时周期提供量的{amount}提供护甲（含联动及条件加成）；每件每战一次，不扣费或触发附加状态')
    training = c.get('training', False) or c.get('training_only', False)
    if c.get('drop_only'):
        add('特性', '仅作掉落材料；战斗上阵时没有主动或被动效果')
        return flatten(lines), notes
    if c.get('training'):
        add('特性', '仅在修炼或突破时生效，消耗体力提升修为、功法修炼度或突破进度')
        notes.append('导引石采用2026-11-15最新耗体2→3→4定案；凡人阶段为关键物品，炼气后解除该标记。')
        notes.append('体力不足时不触发、不扣费，保留就绪；修炼恢复足够体力后才触发。')
    elif training and q.get('event') == 'practice':
        add('特性', '只计算消耗体力或灵力的自主出手，法术须已习得')
    elif training and op != 'training_support':
        add('特性', '仅在修炼或突破中生效')
    if cd > 0:
        if player_armor:
            add('冷却', f'{n(cd)}秒')
        else:
            add('冷却', f'{"防护" if reactive and periodic_defense else "周期增益" if reactive else ""}{n(cd)}秒')
    fee = cost_text(c.get('base_stamina_cost', 0), c.get('spirit_cost', 0), c.get('hp_cost', 0))
    if fee:
        suffix = '；整轮连击只扣费1次' if c.get('multi_hit') else ''
        action = '反击' if player_armor and q.get('action') == 'counter' else '周期防护' if reactive and periodic_defense else ''
        add('消耗', f'{action}每次触发消耗{fee}{suffix}')
    if c.get('uses_per_unit', 0) > 0:
        add('消耗', '每次触发消耗1份物品' if c['uses_per_unit'] == 1 else f"每份物品可触发{n(c['uses_per_unit'])}次，用尽后消耗")
    for key in ('armor_capacity', 'barrier_capacity'):
        if c.get(key, 0) > 0:
            label = '防护' if player_armor else '上限'
            add(label, f"{RES['armor' if key == 'armor_capacity' else 'barrier']}上限增加{n(c[key])}点")
    for resource, value in sorted(c.get('resource_bonuses', {}).items()):
        add('上限', f'{RES[resource]}上限增加{n(value)}点')
    for status, value in sorted(c.get('status_capacity_bonuses', {}).items()):
        add('上限', f'{status}施加容量增加{n(value)}层')
    if c.get('defense', 0) > 0:
        add('特性', f"原型固定防御增加{n(c['defense'])}点（仅旧固定防御模式有效）")
    for e in effects:
        effect = e['effect']
        v = n(e.get('value', 0))
        if effect == 'damage':
            dtype = e.get('damage_type', '伤害类型未配置')
            element = c.get('element', 'base.element.none')
            bodies = ENEMY_BODY_ELEMENTS.get(c['id'])
            # Same-element spells can opt in when the organ name may imply a different element.
            show_organ_element = bodies and element != 'base.element.none' and (
                c.get('physical_attack') or bodies != {element} or c.get('show_attack_element'))
            if op != 'split_attack' and (cat in ('weapon', 'artifact') or show_organ_element):
                dtype = ELEMENT[element.split('.')[-1]] + '属性' + dtype
            if op == 'split_attack':
                add('攻击', f"对敌方依次造成{n(q['power'])}点水属性{dtype}伤害和{n(q['secondary'])}点火属性{dtype}伤害；共用1次命中和暴击判定")
            elif c.get('multi_hit'):
                combo = c['multi_hit']
                add('攻击', f"对敌方连续攻击{n(combo['count'])}次，每次造成{v}点{dtype}伤害，间隔{n(combo['interval'])}秒")
                notes.append('后续连击要求双方仍存活；各击按现有攻击结算，不再扣本件费用。')
            elif op == 'delayed_attack':
                add('攻击', f"锁定敌方，{n(q['delay'])}秒后落雷，命中时造成{v}点{dtype}伤害")
            else:
                add('攻击', f'对敌方造成{v}点{dtype}伤害')
        elif effect == 'apply_status':
            label = '增益' if e['status'] in BUFFS else '减益'
            target = '自身' if e['target'] == 'self' else '敌方'
            if player_armor and e['trigger'] == 'on_attacked' and target == '自身':
                interval = f"{n(e['cooldown'])}秒"
                add(label, f"受击后获得{v}层{e['status']}" + (f'，冷却{interval}' if cd else ''))
                if not cd:
                    add('冷却', interval)
                notes.append('受击后须存活，护甲或灵盾抵挡也可触发，持续伤害除外。')
            elif (player_armor or cat == 'artifact') and e['trigger'] == 'on_activate' and target == '自身' and e['gate'] == 'always':
                add(label, f"每次触发获得{v}层{e['status']}")
            elif e['trigger'] == 'on_attacked':
                add(label, f"受击且仍存活时，对{target}施加{v}层{e['status']}；护甲或灵盾承受攻击也可触发，持续伤害不触发")
                add('冷却', f"受击增益{n(e['cooldown'])}秒")
                notes.append('受击效果与本件周期恢复分别计时；攻击被甲／盾吸收仍可满足合格受击，不要求扣气血；不把持续跳伤写成受击。')
            else:
                gate = {'always': '触发时', 'hit': '命中后', 'hp_damage': '实际造成气血伤害后'}[e['gate']]
                detail = f"{gate}，对{target}施加{v}层{e['status']}"
                if (cat == 'weapon' or c['id'].startswith('base.organ.')) and e['status'] == '寒霜' and c['element'] == 'base.element.water':
                    detail += '。本击即可消耗1层寒霜，冻结敌方阵盘0.5秒'
                add(label, detail)
        elif player_armor and effect in ('restore_armor', 'barrier'):
            add('防护', f'每次触发提供{v}点{"护甲" if effect == "restore_armor" else "灵盾"}')
        elif effect in ('restore_armor', 'barrier', 'restore_instant', 'restore_capped'):
            resource = {'restore_armor': 'armor', 'barrier': 'barrier'}.get(effect, e.get('resource'))
            limit = ''
            if effect == 'restore_capped':
                a, b = e['cap_numerator'], e['cap_denominator']
                limit = '，最多恢复至上限' if a == b else f'，最多恢复至上限的{n(a)}/{n(b)}'
            if effect == 'restore_instant' and c['id'].startswith('base.organ.') and c.get('activation_threshold', {}).get('resource') == resource:
                add('恢复', f'每次触发至多恢复{v}点{RES[resource]}，受自身上限限制')
            else:
                add('恢复', f'每次触发为自身恢复{v}点{RES[resource]}{limit}')
        elif effect == 'restore_ticks':
            add('恢复', f"触发后，每{n(e['interval'])}秒为自身恢复{v}点{RES[e['resource']]}，共{n(e['ticks'])}次，总计{n(e['value'] * e['ticks'])}点；首次在{n(e['interval'])}秒后")
        elif effect == 'prime_item_attack':
            add('特性', f"触发时，使下次{e['target_name']}攻击的基础伤害增加{v}点；最多保留1次强化")
        elif effect == 'delay_cooldown':
            scope = '攻击器具' if e['item_scope'] == 'attack_items' else '器具'
            target = '最早就绪的1件' if e['selection'] == 'earliest_ready_one' else '全部可受影响的'
            if e.get('rotating_only'):
                add('减益', f"从敌方仍在冷却的{scope}中选取{target}，将其冷却延长{n(e['seconds'])}秒。无合格目标时仍扣费")
            else:
                exception = '，不影响功法和法术' if e['item_scope'] == 'all_items' else ''
                add('减益', f"触发时，使敌方{target}{scope}当前冷却延长{n(e['seconds'])}秒{exception}")
            notes.append('作用于已完成入阵且未被阻断、允许外部冷却调整的器具；不影响功法书／法术。无有效目标也按当前轮转触发和扣费。')
        elif effect == 'counter_damage':
            add('攻击', f'受到普通攻击后，对攻击者反击{v}点伤害，无视原型固定防御；反击不引发反击')
        elif effect == 'defense':
            add('特性', f'进场时额外增加{v}点原型固定防御，卸下后移除（仅旧固定防御模式有效）')
        else:
            raise ValueError(f"Unformatted effect {c['id']}: {effect}")
    if c.get('combo_accuracy'):
        add('增益', f"折穗双蹬的首蹬命中时，同轮后蹬命中率提高{n(c['combo_accuracy']['bonus']*100)}个百分点")
    if c.get('combo_advance'):
        add('增益', f"同轮双蹬都命中时，金纹蝗翅剩余冷却缩短{n(c['combo_advance']['seconds'])}秒，每轮金翅冷却限一次")
    if c.get('agility_relay'):
        add('特性', '扰铃成功延后对手出招时，借风踏步，带动霜喉貂绒形成错影')
    if c.get('delay_agility'):
        link = c['delay_agility']
        add('增益', f"踏风后足在阵且扰铃成功延后对手出招时，自身获得{n(link['amount'])}层轻灵，最多补至{n(link['cap'])}层")
    if c.get('periodic_restore'):
        p = c['periodic_restore']
        parts = '、'.join(f'{n(v)}点{RES[k]}' for k, v in sorted(p['resources'].items()))
        add('恢复', f"每{n(p['interval'])}秒为自身恢复{parts}；首次在{n(p['interval'])}秒后")
        notes.append('这是独立周期恢复，不显示虚构的“冷却0秒”；未配置资源费用。')
    if c.get('low_hp_physical_buff'):
        b = c['low_hp_physical_buff']
        add('增益', f"自身气血首次降至上限的{n(b['numerator'])}/{n(b['denominator'])}及以下时，物理伤害提高{pct(b['bonus'])}，持续{n(b['duration'])}秒；每战仅1次")
    if c.get('resource_threshold'):
        t = c['resource_threshold']
        add('特性', f"自身{RES[t['resource']]}不高于上限的{n(t['numerator'])}/{n(t['denominator'])}时开始完整冷却；超过阈值停用，再次达标重新计时")
    if c.get('activation_threshold'):
        t = c['activation_threshold']
        add('特性', f"冷却完成且自身{RES[t['resource']]}不高于上限的{n(t['numerator'])}/{n(t['denominator'])}时才触发；条件未满足时保持就绪")
    if c.get('battle_use_limit'):
        add('特性', f"本件每战最多触发{n(c['battle_use_limit'])}次")
    if c.get('requires_missing_armor'):
        detail = '护甲未满时才触发'
        if cat != 'artifact':
            detail += '并扣费' + ('' if c['id'].startswith('base.map_item.') else '；满甲时保持就绪')
        add('特性', detail)
    if c.get('barrier_full_stop'):
        add('特性', '灵盾已满时停止冷却，受击损失灵盾后从头计时')
    for capacity, resource in [('armor_capacity', '护甲'), ('barrier_capacity', '灵盾')]:
        supplied = any(e['effect'] == ('restore_armor' if resource == '护甲' else 'barrier') for e in effects)
        supplied |= op == 'opening_armor' or op == 'listener' and q.get('action') == ('armor' if resource == '护甲' else 'barrier')
        if not player_armor and op != 'reserve' and c.get(capacity, 0) > 0 and not supplied:
            add('特性', f'仅增加{resource}上限，不提供{resource}')
    if op == 'reserve':
        if q['action'] == 'guard_hp':
            add('特性', f"开战时储能1次，冷却结束后重新储能。若直接攻击会使气血降至上限的{pct(q['threshold'])}或以下，消耗储能，最多抵消这一击的{n(q['power'])}点气血伤害")
        elif q['action'] == 'barrier':
            add('上限', f"灵盾上限增加{n(q['barrier_capacity'])}点")
            add('防护', f"普通灵盾为0时，提供{n(q['power'])}点灵盾。开战即可触发")
    elif op == 'passive':
        if 'evasion' in q:
            add('特性', f"自身闪避提高{n(round(q['evasion'] * 100, 6))}个百分点；同件只取最高值")
        if 'accuracy' in q:
            add('特性', f"武器自主攻击时，命中提高{n(round(q['accuracy'] * 100, 6))}个百分点。同件只取最高值")
        for key, resource in [('spirit_capacity', '灵力'), ('barrier_capacity', '灵盾')]:
            if key in q:
                text = f"{'战斗中' if q.get('battle_only') else ''}{resource}上限增加{n(q[key])}点"
                if player_armor:
                    add('特性', text + '；同件只取最高值')
                else:
                    add('上限', text + f'，当前{resource}不变。同件只取最高值')
        if 'spell_reduction' in q:
            add('特性', f"承受的法术型直接攻击伤害降低{pct(q['spell_reduction'])}；不减少持续跳伤，同件只取最高值")
        if 'unarmored_reduction' in q:
            add('特性', f"受击前自身护甲为0时，本次物理直接伤害降低{pct(q['unarmored_reduction'])}；不减少持续跳伤，同件只取最高值")
    elif op == 'attack_bonus':
        condition = q['condition']
        ratio = pct(q['ratio'])
        if condition == 'target_status':
            add('特性', f"敌方处于{q['status']}时，本次攻击伤害提高{ratio}")
        elif condition == 'every_n_hits':
            add('特性', f"每命中{n(q['count'])}次，第{n(q['count'])}次伤害提高{ratio}。未命中不计次数")
        elif condition == 'every_n':
            if cat == 'weapon':
                add('特性', f"此{c['subcategory']}每出手{n(q['count'])}次，第{n(q['count'])}次伤害提高{ratio}。御兵术催发也计次。未命中照常计次，未出手不计")
            else:
                add('特性', f"每第{n(q['count'])}次自主攻击，伤害提高{ratio}；未命中也计次，未能触发不计次")
        elif condition == 'adjacent_artifacts':
            add('特性', f"每相邻1件可用法器，此弓伤害提高{ratio}，最多提高{pct(q['limit'] * q['ratio'])}。同一件法器贴住多格也只计1次")
        elif condition == 'edge':
            add('特性', f'此枪任一格贴着阵盘边缘时，伤害提高{ratio}')
        elif condition == 'target_armor':
            add('特性', f'攻击前敌方有护甲时，本次伤害提高{ratio}')
        elif condition == 'target_low_hp':
            add('特性', f"攻击前敌方气血低于上限的{pct(q['threshold'])}时，本次伤害提高{ratio}")
        elif condition == 'spell_charge':
            add('特性', f'主动施放法术，可获得1次充能，下一击伤害提高{ratio}。充能不叠加，未命中不消耗')
        else:
            raise ValueError(condition)
    elif op == 'restore_bonus':
        condition = q['condition']
        if condition == 'low_armor':
            add('恢复', f"触发前护甲低于上限的{pct(q['threshold'])}时，本次护甲恢复量提高{pct(q['ratio'])}")
        elif condition == 'corner':
            add('恢复', f"位于阵盘角落时，每次触发额外恢复{n(q['power'])}点护甲")
        elif condition == 'above_armor':
            add('恢复', f"与上方的防具相邻时，额外恢复{n(q['power'])}点灵盾")
        elif condition == 'adjacent_element':
            element = ELEMENT[q['element'].split('.')[-1]]
            add('恢复', f"相邻的{element}属性器具每件可额外恢复{n(q['power'])}点气血，最多计{n(q['limit'])}件")
        else:
            raise ValueError(condition)
    elif op == 'listener':
        event = q['event']
        event_text = {
            'attacked': '受到敌方主动攻击命中且双方仍存活时',
            'pill': '实际使用丹药后',
            'weapon_critical': '自身自主武器攻击命中并暴击后',
            'weapon_hit': '自身自主武器攻击命中后（无需暴击）',
            'spell': '自身自主施放功法法术后',
            'heal': '自身实际获得直接气血治疗后',
            'talisman': '使用符箓后',
            'barrier_broken': '受到敌方主动攻击后，若灵盾被击破且自身仍存活',
            'weapon_cost': f"武器自主攻击时，若实际消耗至少{n(q.get('minimum', 0))}点体力",
            'practice': f"修炼或突破时，武器攻击和施法每累计{n(q.get('count', 0))}次",
        }[event]
        action = q['action']
        power = n(q['power'])
        if player_armor and action in ('armor', 'barrier'):
            if event == 'heal':
                add('防护', f"受到直接治疗时，按实际恢复气血的{pct(q['ratio'])}额外提供灵盾，每次最多{power}点，持续恢复除外")
            else:
                trigger = {'pill': '使用丹药后', 'weapon_hit': '武器自主攻击命中后', 'spell': '主动施放功法法术后'}.get(event, event_text)
                add('防护', f'{trigger}，提供{power}点{RES[action]}')
        elif action in ('armor', 'barrier', 'stamina'):
            subject = '' if cat == 'artifact' else '为自身'
            value = f'{subject}恢复{power}点{RES[action]}'
            if event == 'heal':
                value = f"按本次实际治疗量的{pct(q['ratio'])}为自身恢复灵盾，单次最多{power}点；不扣回本次已恢复的气血，不计持续恢复"
            if q.get('cap'):
                value += '，最多恢复至上限的2/3'
            add('恢复', event_text + '，' + value)
        elif action == 'counter':
            add('攻击', f'{event_text}，对攻击者反击{power}点无属性钝击伤害')
        elif action == 'derived_attack':
            add('攻击', f'{event_text}，对敌方追加{power}点火属性法术型伤害。基础命中95%，不暴击')
        else:
            raise ValueError(action)
        if q.get('icd', 0) > 0:
            add('冷却', f"{n(q['icd'])}秒")
        notes.append('同名事件器具按现行同名共享规则选择收益最高且可支付的1件；不是每件同时叠加触发。')
    elif op == 'conditional':
        condition = f"{RES[q['resource']]}低于上限的{pct(q['threshold'])}"
        if q.get('once'):
            add('特性', condition + '且灵盾未满时才触发。每战限1次，多件共用')
        else:
            add('特性', condition + '时才触发')
    elif op == 'cleanse':
        status = '虚弱' if q['status'] == 'weakness' else q['status']
        amount = n(q['power']) + '层' if 'power' in q else ''
        add('净化', f'冷却结束后，自动移除{amount}{status}')
    elif op == 'hit_restore':
        add('恢复', f"每击命中为自身恢复{n(q['power'])}点气血。无需伤及敌方气血")
    elif op == 'hit_weakness':
        add('减益', f"命中后有{pct(q['chance'])}概率使敌方虚弱{n(q['duration'])}秒")
    elif op == 'entry_armor':
        add('防护', '开战或战内首次上阵时，立即按当时冷却结束的护甲提供量结算一次，包含已生效的联动加成；此后正常按冷却结算。同一件物品每场战斗仅提前提供一次')
    elif op == 'opening_armor':
        if player_armor:
            add('上阵', f"开战时，直接提供{n(q['power'])}点护甲")
        else:
            add('恢复', f"战前已上阵时，开战为自身恢复{n(q['power'])}点护甲；同件开场效果只取最高值，战内换入不补发")
    elif op == 'missing':
        missing = f"{RES[q['resource']]}未满"
        if c.get('hp_cost', 0) > 0:
            add('特性', f"{missing}且气血高于{n(c['hp_cost'])}点时才触发。消耗气血不视为伤害")
        elif cat == 'artifact':
            add('特性', missing + '时才触发')
        else:
            add('特性', f'自身{missing}时才触发' + ('并扣费' if fee else ''))
    elif op == 'miss_next_cd':
        add('特性', f"未命中后，下次自身冷却缩短{n(q['seconds'])}秒，可叠加")
    elif op == 'delayed_attack':
        add('特性', '冻结会推迟落雷。禁用会取消落雷，已消耗的灵力不返还')
    elif op == 'target_accuracy':
        direction = DIRECTIONS[q['direction']]
        add('特性', f"{direction}相邻的1件武器命中提高{n(round(q['power'] * 100, 6))}个百分点。同件只取最高值")
    elif op == 'training_support':
        add('特性', support_description(q))
    elif op not in ('', 'split_attack'):
        raise ValueError(op)
    if c.get('shield_reflect'):
        add('特性', f"冷却结束时储能，最多储存1次。受到敌方主动攻击后消耗1次储能，反弹本次护甲和气血实际损失总和的{pct(c['shield_reflect'])}")
    if c.get('first_ready') and op != 'reserve':
        add('特性', '开战时已就绪，仍须满足触发条件')
    if c.get('lineage'):
        notes.append('属于防具联动系列；联动条件及加成另见本报告联动表，不能把联动加成当作本件无条件数值。')
    if c.get('equipment_note'):
        notes.append(c['equipment_note'])
    # Explain the actual payment/readiness edge without imposing one rule on all items.
    if cd > 0 and fee and not c.get('training') and op != 'listener':
        if c.get('waste_on_insufficient') or (cat == 'weapon' and not q):
            notes.append('冷却到达但资源不足时，本轮不触发、不扣费，并重开完整冷却。')
        elif fee:
            notes.append('冷却到达但资源不足时不触发、不扣费，保留就绪；满足支付条件后才触发。')
    capped_or_full = any(e['effect'] in ('restore_capped', 'restore_instant', 'barrier', 'restore_armor') for e in active)
    if capped_or_full and not q and not training and not c.get('barrier_full_stop') and not c.get('requires_missing_armor'):
        notes.append('当前本件未配置满池停用；满足其余条件时，即使恢复量因上限落为0，也照常触发、按配置扣费并重开冷却。')
    if op in ('missing', 'restore_bonus') and any(e['effect'] in ('restore_instant', 'barrier') for e in active):
        notes.append('当前无恢复缺口时不触发、不扣费，' + ('重开完整冷却。' if c.get('waste_on_insufficient') else '保持就绪。'))
    if op in ('restore_bonus', 'opening_armor', 'entry_armor') and any(e['effect'] == 'restore_armor' for e in active):
        notes.append('护甲已满时仍正常周期触发，恢复溢出作废；不储存补发。')
    if training and not c.get('training') and any(e['effect'] == 'restore_capped' for e in active):
        notes.append('全部目标资源均已达恢复上限时，本轮不触发并重开完整冷却；只要其中一项有缺口就可触发。')
    if c.get('action_name') and c['id'].startswith('base.organ.'):
        add('专属法术' if c.get('boss_spell') else '招式', c['action_name'])
    if not lines:
        add('特性', '当前没有主动或被动战斗效果')
    if c['rule_version'] == 0 and not c.get('training'):
        notes.append('旧原型定义：保留现有模式与未配置字段，不自动套入正式T01护甲／攻击类型。')
    if player_armor and lines['防护']:
        return ['防护：' + ' '.join(lines.pop('防护')), *flatten(lines)], list(dict.fromkeys(notes))
    return flatten(lines), list(dict.fromkeys(notes))


def flatten(lines):
    return [label + '：' + ' '.join(lines[label]) for label in ORDER if lines[label]]


def equipment_versions(record, recipe):
    """Yield independent stage records for the in-game text and weapon reference."""
    for stage in range(3):
        current = copy.deepcopy(record)
        if stage:
            spec = recipe['stages'][stage-1]
            if not spec['confirmed']: continue
            for key, value in spec['attributes'].items():
                parts = key.split('.')
                target = current
                for part in parts[:-1]: target = target[int(part)] if isinstance(target, list) else target[part]
                target[int(parts[-1]) if isinstance(target, list) else parts[-1]] = value
        current['size'] = [current['footprint_columns'], current['footprint_rows']]
        current.setdefault('rule_version', 0)
        yield stage, current

def main():
    for target in (OUT / 'records.json', OUT / 'validation.json', OUT / 'index.html', ROOT / 'docs/equipment-description-review.md'):
        batch.watch(target)
    snapshot = json.loads(batch.read_text(SNAP, encoding='utf-8'))
    catalog = read('data/maps/inventory_items.json')
    material_catalog = read('data/equipment/material_catalog.json')['materials']
    players = [r for r in catalog if r['category'] in ('weapon', 'armor', 'artifact')]
    armor_links = build_armor_links(players)
    recipes = read('data/equipment/enhancement_recipes.json')['recipes']
    completion_path = ROOT / 'docs/sources/fanpin-enhancement-completion-20261118.json'
    completion = read(completion_path.relative_to(ROOT)) if completion_path.exists() else {'items': []}
    proposals = {r['id']: r for r in completion['items']}
    checked_versions = 0
    for record in players:
        versions = dict(equipment_versions(record, recipes[record['id']]))
        for version in snapshot[record['id']]:
            stage = version['stage']
            effective = versions[stage]
            runtime = norm(version['raw'])
            for key in ('effects', 'equipment_rules', 'cooldown', 'base_stamina_cost', 'spirit_cost', 'hp_cost', 'armor_capacity', 'barrier_capacity'):
                assert runtime.get(key, [] if key == 'effects' else {} if key == 'equipment_rules' else 0) == effective.get(key, [] if key == 'effects' else {} if key == 'equipment_rules' else 0), (record['id'], stage, key)
            checked_versions += 1
    enemies = [read(p.relative_to(ROOT)) for p in sorted((ROOT / 'data/enemies').glob('*.json'))]
    owners = defaultdict(list)
    for e in enemies:
        for entry in e.get('loadout', []):
            if e['name'] not in owners[entry['item_id']]:
                owners[entry['item_id']].append(e['name'])
    item_paths = {}
    for p in sorted((ROOT / 'data/items').glob('*.json')):
        item_paths[read(p.relative_to(ROOT))['id']] = str(p.relative_to(ROOT)).replace('\\', '/')
    prototypes = [k for k in item_paths if k not in owners and norm(snapshot[k][0]['raw'])['category'] in ('weapon', 'armor')]
    from description_scope import SOURCE, enemy_scope
    published, _, _ = enemy_scope(snapshot)
    expected = set(published) | {row['id'] for row in players}
    require(set(read('data/equipment/functional_descriptions.json')['items']) == expected,
            'Published description IDs do not match the independent list')
    owners = {k: v for k, v in owners.items() if k in published}
    rows = []
    for group, ids in [('我方', [r['id'] for r in players]), ('敌方', sorted(owners))]:
        for item_id in ids:
            raw = snapshot[item_id][0]['raw']
            c = norm(raw)
            row = {'id': item_id, 'name': c['name'], 'group': group, 'category': CAT.get(c['category'], c['category']),
                   'quality': c['quality'], 'element': ELEMENT[c.get('element', 'base.element.none').split('.')[-1]],
                   'size': '×'.join(n(v) for v in c['size']), 'owners': owners.get(item_id, []),
                   'source': 'data/maps/inventory_items.json' if group == '我方' else item_paths[item_id],
                   'training_only': bool(c.get('training') or c.get('training_only')),
                   'drop_only': bool(c.get('drop_only')), 'variants': [], 'pending_stages': []}
            row['subtype'] = c.get('armor_type', c.get('subcategory', '')) if cat_is_armor(c) else {'attack':'攻击', 'defense':'防御', 'recovery':'恢复', 'utility':'辅助'}.get(c.get('artifact_role'), c.get('subcategory', ''))
            row['armor_links'] = armor_links.get(item_id, [])
            row['is_armor'] = cat_is_armor(c)
            row['material'] = c.get('material_type', '')
            row['material_tags'] = c.get('material_tags', [])
            assert row['material_tags'], item_id
            row['material_names'] = [material_catalog[tag]['name'] for tag in row['material_tags']]
            row['material_family'] = material_catalog[row['material_tags'][0]]['family']
            row['attack_type'] = c.get('damage_type', '')
            row['action_name'] = c.get('action_name', '')
            row['base_hit_chance'] = c.get('hit_chance')
            if group != '我方':
                assert read(item_paths[item_id]) == raw, item_id
            for version in snapshot[item_id]:
                assert version['material_tags'] == row['material_tags'], (item_id, version['stage'])
                effective = norm(version['raw'])
                text, notes = proposed(effective)
                assert version['current_text'] == '\n'.join(text), (item_id, version['stage'], 'runtime description mismatch')
                row['variants'].append({'stage': version['stage'], 'text': text, 'notes': notes,
                                        'current_text': version['current_text'], 'definition': effective})
            for level, stage in enumerate(recipes.get(item_id, {}).get('stages', []), 1):
                if not stage['confirmed']:
                    row['pending_stages'].append(level)
            row['pending_proposal'] = proposals.get(item_id) if row['pending_stages'] else None
            rows.append(row)
    assert len(owners) == len(published) and not prototypes
    enhanced_count = sum(sum(bool(s['confirmed']) for s in recipes.get(r['id'], {}).get('stages', [])) for r in players)
    assert len({r['id'] for r in rows}) == len(players) + len(owners)
    assert sum(len(r['variants']) for r in rows) == len(rows) + enhanced_count
    assert sum(r['drop_only'] for r in rows) == 3
    assert sum(r['training_only'] for r in rows) == 7
    assert checked_versions == len(players) + enhanced_count
    assert all(r['variants'][0]['text'] for r in rows)
    defense_versions = 0
    for row in rows:
        for version in row['variants']:
            text = version['text']
            if any(line.startswith('冷却：') for line in text):
                assert text[-1].startswith('冷却：'), (row['id'], version['stage'])
            if any(line.startswith('消耗：') for line in text):
                assert text[-2 if text[-1].startswith('冷却：') else -1].startswith('消耗：'), (row['id'], version['stage'])
            if any(line.startswith('防护：') or line.startswith('上限：') and ('护甲上限' in line or '灵盾上限' in line) for line in text):
                defense_versions += 1
            assert not any(re.search(r'^恢复：.*(?:护甲|灵盾)', line) for line in text), row['id']
            if row['is_armor'] and row['group'] == '我方':
                headings = [line.split('：')[0] for line in text]
                assert re.match('防护：(护甲|灵盾)上限增加', text[0]), row['id']
                assert not {'上限', '上阵防护', '回复'}.intersection(headings), row['id']
                assert headings.count('套装') == int(bool(row['armor_links'])), row['id']
                assert headings.count('联动') == int(bool(armor_link_lines(row))), row['id']
                if '上阵' in headings:
                    assert headings[1] == '上阵', row['id']
            else:
                assert not any(line.startswith('回复：') or line.startswith('防护：') and ('护甲上限增加' in line or '灵盾上限增加' in line) for line in text), row['id']
            assert not any(re.search(r'恢复(?:\d+(?:\.\d+)?点)?(?:护甲|灵盾)', line) for line in text), row['id']
    source_paths = {'data/maps/inventory_items.json', 'data/equipment/enhancement_recipes.json', 'data/equipment/material_catalog.json', 'scripts/data/item_materials.gd', 'data/ui/map_inventory.json',
                    'data/equipment/resource_costs.json', 'tools/equipment_resource_costs.py', 'tools/build_equipment_description_review.py',
                    'data/equipment/functional_descriptions.json', 'tools/build_functional_descriptions.py', 'scripts/ui/item_tooltip.gd', 'scripts/data/item_data.gd', 'scripts/data/t01_definition.gd', 'scripts/data/equipment_enhancement.gd', 'scripts/map/map_inventory_catalog.gd',
                    'scripts/core/game_manager.gd', 'scripts/simulation/t01_combat_rules.gd', 'scripts/simulation/combat_timeline.gd',
                    'scripts/simulation/equipment_mechanics.gd', 'scripts/simulation/battle_item_rules.gd', 'scripts/simulation/cultivation_training.gd'}
    source_paths.update(item_paths[r['id']] for r in rows if r['group'] != '我方')
    source_paths.update(str(p.relative_to(ROOT)).replace('\\', '/') for p in (ROOT / 'data/enemies').glob('*.json'))
    if completion_path.exists(): source_paths.add(str(completion_path.relative_to(ROOT)).replace('\\', '/'))
    source_paths.update({'docs/sources/low-grade-additions-20261118.json', 'data/equipment/addition_recipes.json',
                         'tools/build_low_grade_additions.py', 'tools/equipment_review_revisions.py'})
    source_paths.update({SOURCE, 'tools/description_scope.py'})
    manifest = {p: hashlib.sha256(batch.watch(ROOT / p)).hexdigest() for p in sorted(source_paths)}
    result = {'date': '2026-12-19', 'status': '功能说明已同步游戏', 'material_status': '内部材质已接运行，游戏不展示', 'counts': {'player': len(players), 'enemy': len(owners), 'prototype': 0,
              'confirmed_enhanced_versions': enhanced_count, 'total_definitions': len(rows), 'total_versions': len(rows)+enhanced_count},
              'source_sha256': manifest, 'items': rows}
    batch.stage(OUT / 'records.json', json.dumps(result, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    build_markdown(rows)
    build_html(rows)
    batch.stage(OUT / 'validation.json', json.dumps({'coverage': result['counts'], 'training_only': 7,
        'drop_only': 3, 'pending_player_items': sum(bool(r['pending_stages']) for r in rows),
        'runtime_vs_catalog_and_recipes_versions': checked_versions,
        'runtime_vs_enemy_definitions': len(owners),
        'internal_material_tags_definitions': len(rows),
        'defense_wording_versions': defense_versions,
        'cooldown_last_versions_checked': sum(len(r['variants']) for r in rows),
        'unhandled_effect_or_op': 0, 'source_sha256': manifest}, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(json.dumps(result['counts'], ensure_ascii=False))


def cat_is_armor(c):
    return c['category'] == 'armor'


def build_armor_links(players):
    """Enumerate actual lineage trios; names/quality and rewards come from data.

    Mirrors T01CombatRules.inventory_link_bonus. No proposed pairings or new rules.
    """
    import itertools
    groups = defaultdict(lambda: defaultdict(list))
    result = defaultdict(list)
    for r in players:
        if r['category'] == 'armor' and r.get('lineage'):
            groups[r['lineage']][r['subcategory']].append(r)
    for lineage, slots in groups.items():
        groups_for_body = []
        for body in slots['身甲']:
            if body.get('link_any_slots'):
                parts = [r for s in ('头具', '护具·肩', '护具·臂', '护具·腿') for r in slots[s]
                         if r['quality'] == body['quality']]
                if len({r['subcategory'] for r in parts}) >= body['link_any_slots']:
                    groups_for_body.append((body, *parts))
            else:
                groups_for_body.extend((body, arm, leg) for arm, leg in itertools.product(slots['护具·臂'], slots['护具·腿'])
                                       if arm['quality'] == leg['quality'] == body['quality'])
        for trio in groups_for_body:
            body = trio[0]
            low = any(r['quality'] == '下品' for r in trio)
            iron = lineage == 't01.lineage.iron_armor'
            reward = body.get('link_reward', {})
            resource = '灵盾' if body['armor_type'] == '灵甲' else '护甲'
            capacity = reward.get('capacity', (3 if low else 4) if iron else (2 if low else 3))
            recovery = reward.get('recovery', 2 if iron else 1)
            text = f'{resource}上限额外增加{capacity}点；{body["name"]}每次成功周期触发额外提供{recovery}点{resource}'
            link_text = f'阵盘成套时，{resource}上限额外增加{capacity}点，且身甲每次触发额外回复{recovery}点{resource}'
            if reward.get('stamina'):
                text += f'、恢复{reward["stamina"]}点体力'
                link_text += f'，恢复{reward["stamina"]}点体力'
            text += '。'
            for status, amount in reward.get('periodic_status', {}).items():
                text += f'{body["name"]}每次周期防护额外对自身施加{amount}层{status}。'
                link_text += f'，获得{amount}层{status}'
            for status, amount in reward.get('reactive_status', {}).items():
                text += f'{body["name"]}的受击增益成功触发时，额外对自身施加{amount}层{status}。'
                link_text += f'。身甲受击触发{status}时，额外获得{amount}层'
            count = body.get('link_any_slots', 0)
            combination = body['name'] + '＋' + '、'.join(r['name'] for r in trio[1:])
            if count:
                combination += f'中任选{count}件'
            set_text = combination + '。套件需与身甲相邻'
            link = dict(items=[dict(id=r['id'], name=r['name'], quality=r['quality']) for r in trio],
                        set_text=set_text, link_text=link_text,
                        combination=combination, any_slots=count, effect=text)
            for r in trio:
                result[r['id']].append(link)
    return dict(result)


def armor_link_lines(row):
    return [x['combination']+'：'+x['effect'] for x in row['armor_links'] if x['items'][0]['id'] == row['id']]


def details_text(row):
    fields = [('攻击类别', row['attack_type']), ('类型', row['subtype']), ('内部材质', '／'.join(row['material_names'])), ('招式', row['action_name'])]
    if row['base_hit_chance'] is not None and any(e['effect'] == 'damage' for e in row['variants'][0]['definition']['effects']):
        fields.append(('基础命中', pct(row['base_hit_chance'])))
    return ' · '.join(k + '：' + v for k, v in fields if v)


INTRO = '''# 可上阵物品功能说明统一审阅（2026-11-18）

本稿根据当前游戏定义、实际说明输出与已确认强化阶段整理。原73件凡品强化已补齐，铁剑为9→11→13；本轮新增7件及4套联动已获用户确认并接入。[原强化数值](fanpin-enhancement-completion.md) · [七件增补完整方案](low-grade-additions-confirmation-20261118.md)。

位置表述统一为“上方相邻”“相邻”“阵盘边缘”等。[审查意见](low-grade-item-audit-20261118.md)已采用：受击与周期防护的费用／冷却分开说明，修炼辅助补收益说明，容量件明确不产甲盾。回春佩、复甲环有缺口才触发且满值保持就绪。聚灵珠改为凡品、炼气起用，原回灵量与2/3上限保持。

明目镜命中6／8／10个百分点、回棘盾直接反击且无暴击、承露瓶无2/3气血限制继续保持。“同件只取最高值”沿同一物品ID取最高。[消耗分档规则](equipment-resource-cost-draft.md)已接入；本轮7件费用加入[逐件定稿](equipment-resource-costs-confirmed.md)。成套防具列出所需部件，只有身甲列联动奖励。

| 范围 | 种数 | 收录口径 |
| --- | ---: | --- |
| 我方器物 | 169 | 武器49、防具70、法器50，不含阵盘及符箓 |
| 敌方组件 | {enemy_count} | 按部件 ID 去重，含 {drop_count} 种仅作掉落的部件 |
| 已确认强化版本 | {enhanced_count} | 沿实际已接强化配方逐版本导出 |

共{definition_count}个稳定ID、{version_count}份现行版本说明。7件修炼相关器物保留在我方法器内并标明场景。已扫描敌人定义；敌人使用者列去重，同名不同ID分别列出。敌方掉落后的灵材条目不替代战斗组件定义。普通丹药、投掷物、食品、关键工具、功法书／法术不属于本次我方器物范围；敌方山灵果因实际装配而收录。

本轮{definition_count}种均有内部材质标签，强化继承；仅身甲按主材确定甲型，武器保持独立攻击类别。下方“内部材质”仅供开发审阅，游戏不展示。[材质规则](item-art-style-guide.md#材质与甲型分类2026-11-18已确认)；旧物品标签来源及本轮七件数据分别见sources中的材质记录和low-grade-additions-20261118.json。

## 统一表达

- **攻击**：攻击对象、基础伤害、伤害类型；连击写每击数值与间隔。数值以未叠加临场修正的基础数据为准，物品元素单列。
- **防护／上限**：我方防具在“防护”中先写上限，再写实际提供量，按需另列“上阵”“套装”“联动”。其他装备和敌方组件保留原格式。
- **冷却**：统一放在功能说明最后一行。常规冷却与独立触发间隔分清；不显示“冷却0秒”。首次默认从完整冷却开始，开战就绪的例外单列。
- **消耗**：紧接在冷却上一行，无独立冷却时放在末行。统一使用“每次触发消耗……”。冷却完成不保证触发；先满足本件条件并能支付才实际触发。攻击触发后未命中仍扣费；连击不逐击重复扣整轮费用。资源费用是基础费用，临场增耗／减耗沿现有规则。
- **恢复／增益／减益／净化／特性**：分别表达其他资源恢复、正负效果、移除状态及条件。未出现的标签不显示空行；没有消耗行代表未配置资源费用。防具顺序为防护→上阵→其他效果／条件→套装→联动→消耗→冷却，无对应内容的行省略。
- “自身”始终指物品持有者，“敌方”指其对手，因此敌盘使用同样句式；不把敌盘的目标写反。
- 灵甲容量与恢复均用“灵盾”；全表灵盾指普通灵盾，雷蕴形成的雷盾仍是独立机制。上限增加不等于立即获得当前甲／盾。
- 触发条件写明“低于”或“不高于”、命中或实际伤及气血；独立受击效果不改写成攻击命中效果。满池、条件不满足和费用不足按逐件备注处理，不强行统一。
- 本稿仅统一文字和标签；标签颜色仍待单独完整词表／色卡审阅。
- 恢复量后标出资源名，后半句写“最多恢复至上限的2/3”或“最多恢复至上限”，玩家说明省略“向下取整”，实际整数结算保持。“同件只取最高值”仍指同一物品的多个副本及强化版本只取最高值，不改变叠加机制。

## 核查发现与边界

1. **匀息盘**旧运行文字误称同时耗体、耗灵；定案与三阶段实际数据均只耗5体力。本稿消耗行按数据纠正，不增加灵力费用。
2. **导引石**最新确认费用为2→3→4体力，冷却3→2.5→2秒，覆盖更早3体力表述。
3. **灵盾珠**满池停止计时、受击减盾后重开完整冷却是专属规则。复甲环、回春佩本轮已改为有缺口才触发，满值不扣费并保持就绪，不套用灵盾珠规则。
4. **事件器具**区分独立受击准备、同名共享间隔、每战次数与实练计数；药络护腕满甲也占机会，醒息铃满体也消耗第4次机会，其余相应恢复监听通常须有缺口才占机会。
5. **落烬盏**仍保留数据、暂不上架，待符箓内容开放。**山灵果**为敌方实装消耗件，每战1次，不能遗漏其消耗份数。
6. **旧原型已删除**：玄火剑、青锋剑、赤霄剑、旧铁甲、玄铁甲、青鳞甲移出正式数据和本表，正式战斗不再依赖其注册。历史逻辑测试的固定数据仅存在tests/fixtures/legacy_equipment，由测试显式加载，不进入游戏。
7. 所有数值均以当前运行定义及已确认强化为依据。源文件哈希保存在records.json／validation.json；定稿与实际游戏输出逐版本并排保留，{version_count}版本一致核对。

## 防具系列联动（本件基础说明之外）

同系列、同品级。套件需分别与身甲上下或左右相邻，皮护甲任选两种不同皮件。强化次数可以不同。共15套，覆盖47件防具。

| 系列 | 触发配置 | 额外上限 | 身甲每次周期恢复额外量 |
| --- | --- | --- | --- |
| 布／水纹系 | 粗布甲＋布护臂＋布护腿，均下品 | 护甲＋2 | 护甲＋1、体力＋2 |
| 布／水纹系 | 水纹衣＋水纹护臂＋水纹护腿，均凡品 | 护甲＋3 | 护甲＋1 |
| 铁甲系 | 铁甲＋铁护臂＋铁护腿，均下品 | 护甲＋3 | 护甲＋2 |
| 铁甲系 | 札甲＋铁腕甲＋铁胫甲，均凡品 | 护甲＋4 | 护甲＋2 |
| 雷纹系 | 雷纹法袍＋雷纹护臂＋雷纹护腿 | 灵盾＋3 | 灵盾＋1 |
| 皮甲系 | 皮护甲＋皮帽、皮护肩、皮护臂、皮护腿中任选两种 | 护甲＋3 | 护甲＋1、体力＋3 |
| 行云系 | 行云甲＋行云护臂＋行云护腿 | 护甲＋10 | 护甲＋3、轻灵＋2层 |
| 青藤系 | 青藤甲＋缠藤护臂＋藤甲护腿 | 护甲＋4 | 护甲＋1、生机＋1层 |
| 引泉系 | 引灵法衣＋引泉护袖＋引泉护履 | 灵盾＋4 | 灵盾＋2 |
| 赤铜系 | 赤铜甲＋赤铜护臂＋赤铜胫甲 | 护甲＋4 | 护甲＋1；另赤铜甲受击增益附炎额外＋1层 |
| 金缕系 | 金缕衣＋金缕护臂＋金缕护腿 | 护甲＋3 | 护甲＋1、反锋＋1层 |
| 叠岩系 | 叠岩甲＋叠岩护臂＋叠岩胫甲 | 护甲＋5 | 护甲＋1、坚韧＋2层 |
| 流风系 | 流风法衣＋流风护袖＋流风履 | 灵盾＋3 | 灵盾＋1、轻灵＋1层 |
| 燎火系 | 燎火衣＋燎火护臂＋燎火护腿 | 护甲＋8 | 护甲＋2、附炎＋2层 |
| 听雨系 | 听雨袍＋听雨袖＋雨纹护腿 | 灵盾＋8 | 灵盾＋2、润脉＋2层 |

## 逐件审阅

每件先列基础，再列已确认强化；“核查备注”用于保留特殊条件及实现边界，正式小卡是否压缩由后续UI接入处理。
'''


def build_markdown(rows):
    version_count = sum(len(r['variants']) for r in rows)
    parts = [INTRO.format(definition_count=len(rows), enhanced_count=version_count-len(rows), version_count=version_count,
                          enemy_count=sum(r['group'] == '敌方' for r in rows),
                          drop_count=sum(r['drop_only'] for r in rows if r['group'] == '敌方'))]
    group = ''
    for i, row in enumerate(rows, 1):
        heading = row['group'] + ' · ' + row['category']
        if heading != group:
            parts += ['\n### ' + heading + '\n']
            group = heading
        parts += [f"\n#### {i:03d} {row['name']}（{row['quality']}）\n",
                  f"`{row['id']}` · 占格{row['size']} · 元素：{row['element']} · 来源：`{row['source']}`\n"]
        if details_text(row):
            parts += [details_text(row) + '\n']
        if armor_link_lines(row):
            parts += ['\n**联动物品及效果（审阅补充）**\n', '\n'.join('- '+x for x in armor_link_lines(row))+'\n']
        if row['owners']:
            parts += ['使用者：' + '、'.join(row['owners']) + '。\n']
        if row['pending_stages']:
            parts += ['强化1／2本轮已补方案，特例待确认后接入；当前游戏仍只开放基础版本。详见[73件补齐总表](fanpin-enhancement-completion.md)。\n']
            if row.get('pending_proposal'):
                proposal = row['pending_proposal']
                parts += ['| 待接属性 | 当前 | 强化1拟定 | 强化2拟定 |', '|---|---:|---:|---:|']
                for attribute in proposal['attributes']:
                    parts.append('| '+attribute['label']+' | '+' | '.join(n(v) for v in attribute['values'])+' |')
                parts.append('| 冷却（秒） | '+' | '.join(n(v) for v in proposal['cooldowns'])+' |\n')
        for version in row['variants']:
            name = '基础' if version['stage'] == 0 else f"强化{version['stage']}"
            parts += [f'\n**{name}已接入说明**\n\n' + '\n'.join('- ' + line for line in version['text']) + '\n']
            if version['notes']:
                parts += ['\n核查备注：' + ' '.join(version['notes']) + '\n']
            parts += ['\n<details><summary>' + name + '现有显示文案</summary>\n\n' + version['current_text'] + '\n\n</details>\n']
    batch.stage(ROOT / 'docs/equipment-description-review.md', '\n'.join(parts), encoding='utf-8')


def build_html(rows):
    # Self-contained, offline inspection: filters are local and no external libraries.
    cards = []
    for i, r in enumerate(rows, 1):
        metadata = f"{r['group']} · {r['category']} · {r['quality']} · {r['size']}格 · {r['element']}属性"
        search = json.dumps(r, ensure_ascii=False)
        blocks = []
        for v in r['variants']:
            stage = '基础' if v['stage'] == 0 else f"强化{v['stage']}"
            blocks.append(f'''<div class="version" data-stage="{v['stage']}">
<h3>{stage}</h3><div class="compare"><div><h4>已接入定稿</h4>{''.join('<p><b>'+html.escape(x.split('：',1)[0])+'：</b>'+html.escape(x.split('：',1)[1])+'</p>' for x in v['text'])}</div>
<details><summary>现有显示文案</summary><pre>{html.escape(v['current_text'])}</pre></details></div>
<div class="notes">{html.escape(' '.join(v['notes']))}</div></div>''')
        pending_markup = ''
        links_markup = ('<section class="legend"><h3>联动物品及效果（审阅补充）</h3>' + ''.join('<p>'+html.escape(x)+'</p>' for x in armor_link_lines(r)) + '</section>') if armor_link_lines(r) else ''
        if r['pending_stages']:
            pending_markup = '<div class="pending"><p>强化补齐方案已列，特例待确认接入；以下为拟定值，当前游戏仍只开放基础版本。</p>'
            if r.get('pending_proposal'):
                candidate = r['pending_proposal']
                for attr in candidate['attributes']:
                    pending_markup += '<p>'+html.escape(attr['label']+'：'+' → '.join(n(v) for v in attr['values']))+'</p>'
                pending_markup += '<p>冷却（秒）：'+' → '.join(n(v) for v in candidate['cooldowns'])+'</p>'
            pending_markup += '<a href="../fanpin-enhancement-completion-20261118/index.html">查看73件补齐方案与参照依据</a></div>'
        cards.append(f'''<article data-group="{r['group']}" data-cat="{r['category']}" data-search="{html.escape(search, quote=True)}">
<div class="meta">{html.escape(metadata)}</div><h2>{i:03d} {html.escape(r['name'])}</h2>
<code>{html.escape(r['id'])}</code><div class="owners">{html.escape(details_text(r))}</div><div class="owners">{html.escape('、'.join(r['owners']))}</div>
{pending_markup}
{links_markup}
{''.join(blocks)}<small>来源：{html.escape(r['source'])}</small></article>''')
    doc = '''<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>可上阵物品 · 功能说明审阅</title><style>
*{box-sizing:border-box}body{margin:0;background:#f1f3f3;color:#1c2f32;font:16px/1.7 system-ui,"Microsoft YaHei",sans-serif}header,main{max-width:1180px;margin:auto;padding:28px}h1{font-size:30px;line-height:1.3;margin:8px 0}header p{max-width:880px}.eyebrow{font-size:13px;color:#5a676c}nav{position:sticky;top:0;background:#f1f3f3ed;backdrop-filter:blur(8px);z-index:2;border-block:1px solid #cdd5d7;padding:14px}nav>div{max-width:1124px;margin:auto;display:flex;gap:10px;flex-wrap:wrap}input,select{border:1px solid #aebbbc;border-radius:6px;background:white;font:inherit;padding:8px}input{flex:1;min-width:200px}#count{padding:8px;color:#536366}main{padding-top:4px}article{background:white;border:1px solid #d5dede;border-radius:12px;padding:24px;margin-block:20px;break-inside:avoid}h2{font-size:24px;margin:2px 0}h3{font-size:17px;border-bottom:1px solid #dfe6e5;padding-bottom:8px}h4{margin:0 0 8px;font-size:14px;color:#607270}.meta,small,.owners{font-size:13px;color:#63716d}code{font-size:12px;color:#5b6c72;overflow-wrap:anywhere}.compare{display:grid;grid-template-columns:1.2fr 1fr;gap:24px}.compare p{margin:5px 0}.compare b{font-weight:650}details{background:#f6f7f7;padding:14px;border-radius:6px}summary{cursor:pointer}pre{white-space:pre-wrap;font:14px/1.8 inherit;overflow-wrap:anywhere}.notes{font-size:13px;color:#636664;background:#f9f7ef;padding:12px;margin-block:14px;border-left:3px solid #d6c899}.pending{font-size:13px;color:#7a6449}a{color:#255d62}.legend{border-left:3px solid #718b86;padding:3px 18px;background:#e7edeb}button{font:inherit;border:1px solid #aebbbc;border-radius:6px;padding:8px 14px;background:white;cursor:pointer}[hidden]{display:none!important}@media(max-width:700px){.compare{grid-template-columns:1fr}header,main{padding:16px}article{padding:18px}}@media print{nav{display:none}article{box-shadow:none}details{display:none}body{background:white}.compare{grid-template-columns:1fr}}
</style><header><div class="eyebrow">苍澜界 / 2026-11-18 / 功能说明已同步游戏</div><h1>可上阵物品 · 功能说明</h1><p>我方169件、敌方ENEMY_COUNT种组件、旧原型已移除。收录全部基础版本与ENHANCED_COUNT个已确认强化版本，共VERSION_COUNT份说明。</p><div class="legend"><p><b>消耗统一为「每次触发消耗……」</b><br>自身指持有者，敌方指其对手。冷却完成仍须满足条件；连击只扣整轮费用。未配置费用不显示消耗行，被动不显示冷却0秒。</p><p><b>我方防具的“防护”合写上限和提供量。<br>有对应效果时另列上阵、套装和联动。<br>冷却统一放在功能说明最后。</b></p><p>本稿灵盾均指普通灵盾。满池、事件间隔、次数及修炼方位等逐项保留；黄色备注为核查边界。本轮73件强化已接；功能说明与新消耗已同步游戏，配色保持。</p><p>内部材质已接运行，游戏不展示；本页供设计核对。仅身甲按主材确定甲型，武器攻击类别独立，强化继承材质。</p></div><p><a href="../../../docs/equipment-description-review.md">完整Markdown（含发现、范围与系列联动表）</a> · <a href="records.json">结构化记录</a></p></header>
<nav><div><input id="search" aria-label="搜索名称、使用者、关键词或ID" placeholder="搜索名称、使用者、关键词或ID"><select id="group" aria-label="阵营"><option value="">全部阵营</option><option>我方</option><option>敌方</option></select><select id="cat" aria-label="类别"><option value="">全部类别</option><option>武器</option><option>防具</option><option>法器</option><option>敌方组件</option></select><select id="stage" aria-label="强化阶段"><option value="0">基础</option><option value="1">强化1</option><option value="2">强化2</option><option value="all">全部版本</option></select><button id="reset">重置</button><span id="count"></span></div></nav><main>'''
    script = '''</main><script>
const byId=id=>document.getElementById(id); const controls=['search','group','cat','stage'];
function filter(){const term=byId('search').value.trim().toLowerCase(),g=byId('group').value,c=byId('cat').value,s=byId('stage').value;let count=0;
document.querySelectorAll('article').forEach(a=>{let stages=0;a.querySelectorAll('.version').forEach(v=>{v.hidden=s!=='all'&&v.dataset.stage!==s;if(!v.hidden)stages++});a.hidden=!!((g&&a.dataset.group!==g)||(c&&a.dataset.cat!==c)||(term&&!a.dataset.search.toLowerCase().includes(term))||!stages);if(!a.hidden)count++});byId('count').textContent=count+'件';}
controls.forEach(id=>byId(id).addEventListener('input',filter));byId('reset').onclick=()=>{byId('search').value='';byId('group').value='';byId('cat').value='';byId('stage').value='0';filter()};filter();
</script></html>'''
    doc = doc.replace('ENEMY_COUNT', str(sum(r['group'] == '敌方' for r in rows)))
    doc = doc.replace('本轮73件强化已接；功能说明与新消耗已同步游戏，配色保持。', f'四套属性防具和凡品身甲修订已接入。{len(rows)}种／VERSION_COUNT版本完整分行格式与游戏同步，现有配色保持。')
    doc = doc.replace('ENHANCED_COUNT', str(sum(len(r['variants'])-1 for r in rows))).replace('VERSION_COUNT', str(sum(len(r['variants']) for r in rows)))
    batch.stage(OUT / 'index.html', doc + ''.join(cards) + script, encoding='utf-8')


if __name__ == '__main__':
    main()
    batch.finish(cli)
