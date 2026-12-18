"""Build a review document, never edit runtime item data or save files.

Run export_equipment_description_review.gd first for actual runtime tooltip text.
"""
from __future__ import annotations

import hashlib
import html
import json
import re
import copy
import sys
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'output/review/equipment-descriptions-20261118'
SNAP = ROOT / 'artifacts/equipment-description-review-20261118/runtime-snapshot.json'
RES = {'hp': '气血', 'stamina': '体力', 'spirit': '灵力', 'armor': '护甲', 'barrier': '灵盾'}
ELEMENT = {'none': '无', 'metal': '金', 'wood': '木', 'water': '水', 'fire': '火', 'earth': '土', 'wind': '风', 'thunder': '雷'}
CAT = {'weapon': '武器', 'armor': '防具', 'artifact': '法器', 'item': '敌方组件'}
ENEMY_ARMOR_TYPES = {}
for _path in (ROOT / 'data/enemies').glob('*.json'):
    _enemy = json.loads(_path.read_text(encoding='utf-8-sig'))
    for _entry in _enemy.get('loadout', []):
        ENEMY_ARMOR_TYPES.setdefault(_entry['item_id'], set()).add(_enemy.get('innate_armor_type', '无甲'))
BUFFS = {'反锋', '生机', '润脉', '附炎', '坚韧', '轻灵', '雷蕴'}
ORDER = ['专属法术', '招式', '攻击', '防护', '上阵防护', '上限', '消耗', '恢复', '增益', '减益', '净化', '特性', '冷却']


def read(path):
    return json.loads((ROOT / path).read_text(encoding='utf-8'))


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
    effects = c.get('effects', [])
    active = [e for e in effects if e.get('trigger') == 'on_activate']
    reactive = any(e.get('trigger') == 'on_attacked' for e in effects)
    periodic_defense = any(e['effect'] in ('restore_armor', 'barrier') for e in active)
    periodic_armor = cd > 0 and op not in ('listener', 'opening_armor') and any(e['effect'] == 'restore_armor' and e.get('value',0)>0 for e in active)
    if periodic_armor:
        armor_types = {c.get('armor_type')} if cat == 'armor' else ENEMY_ARMOR_TYPES.get(c['id'],set())
        if armor_types & {'轻甲','重甲'}:
            amount = '一半（四舍五入取整数）' if armor_types == {'轻甲'} else '完整数值' if armor_types == {'重甲'} else '轻甲取一半并四舍五入、重甲取完整数值'
            add('上阵防护', f'开战或本场首次上阵，按当时周期提供量的{amount}提供护甲（含联动及条件加成）；每件每战一次，不扣费或触发附加状态')
    training = c.get('training', False) or c.get('training_only', False)
    if c.get('drop_only'):
        add('特性', '仅作掉落材料；战斗上阵时没有主动或被动效果')
        return flatten(lines), notes
    if c.get('training'):
        add('特性', '仅在修炼或突破中触发；辅助积累符合当前资格的修为或所选功法修炼度')
        notes.append('导引石采用2026-11-15最新耗体2→3→4定案；凡人阶段为关键物品，炼气后解除该标记。')
        notes.append('体力不足时不触发、不扣费，保留就绪；修炼恢复足够体力后才触发。')
    elif training:
        add('特性', '仅在修炼或突破中生效')
    if cd > 0:
        if q.get('prepared'):
            add('冷却', f'{n(cd)}秒；冷却完成后待发，在对应受击事件实际触发后重新计时')
        else:
            add('冷却', f'{"防护" if reactive and periodic_defense else "周期增益" if reactive else ""}{n(cd)}秒')
    fee = cost_text(c.get('base_stamina_cost', 0), c.get('spirit_cost', 0), c.get('hp_cost', 0))
    if fee:
        suffix = '；整轮连击只扣费1次' if c.get('multi_hit') else ''
        add('消耗', f'{"周期防护" if reactive and periodic_defense else ""}每次触发消耗{fee}{suffix}')
    if c.get('uses_per_unit', 0) > 0:
        add('消耗', '每次触发消耗1份物品' if c['uses_per_unit'] == 1 else f"每份物品可触发{n(c['uses_per_unit'])}次，用尽后消耗")
    for key in ('armor_capacity', 'barrier_capacity'):
        if c.get(key, 0) > 0:
            add('上限', f"{RES['armor' if key == 'armor_capacity' else 'barrier']}上限增加{n(c[key])}点")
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
            if op != 'split_attack' and cat in ('weapon','artifact'):
                dtype = ELEMENT[c.get('element','base.element.none').split('.')[-1]] + '属性' + dtype
            if op == 'split_attack':
                add('攻击', f"对敌方依次造成{n(q['power'])}点水属性{dtype}伤害和{n(q['secondary'])}点火属性{dtype}伤害；共用1次命中和暴击判定")
            elif c.get('multi_hit'):
                combo = c['multi_hit']
                add('攻击', f"对敌方连续攻击{n(combo['count'])}次，每次造成{v}点{dtype}伤害，间隔{n(combo['interval'])}秒")
                notes.append('后续连击要求双方仍存活；各击按现有攻击结算，不再扣本件费用。')
            elif op == 'delayed_attack':
                add('攻击', f"触发时锁定敌方，{n(q['delay'])}秒后造成{v}点{dtype}伤害；落下时判定命中")
            else:
                add('攻击', f'对敌方造成{v}点{dtype}伤害')
        elif effect == 'apply_status':
            label = '增益' if e['status'] in BUFFS else '减益'
            target = '自身' if e['target'] == 'self' else '敌方'
            if e['trigger'] == 'on_attacked':
                add(label, f"受击且仍存活时，对{target}施加{v}层{e['status']}；护甲或灵盾承受攻击也可触发，持续伤害不触发")
                add('冷却', f"受击增益{n(e['cooldown'])}秒，独立计时；入阵先冷却，成功施加后重新计时")
                notes.append('受击效果与本件周期恢复分别计时；攻击被甲／盾吸收仍可满足合格受击，不要求扣气血；不把持续跳伤写成受击。')
            else:
                gate = {'always': '触发时', 'hit': '命中后', 'hp_damage': '实际造成气血伤害后'}[e['gate']]
                add(label, f"{gate}，对{target}施加{v}层{e['status']}")
        elif effect in ('restore_armor', 'barrier', 'restore_instant', 'restore_capped'):
            resource = {'restore_armor': 'armor', 'barrier': 'barrier'}.get(effect, e.get('resource'))
            limit = ''
            if effect == 'restore_capped':
                a, b = e['cap_numerator'], e['cap_denominator']
                limit = f'，最多恢复至{RES[resource]}上限' if a == b else f'，最多恢复至{RES[resource]}上限的{n(a)}/{n(b)}'
            add('恢复', f'每次触发为自身恢复{v}点{RES[resource]}{limit}')
        elif effect == 'restore_ticks':
            add('恢复', f"触发后，每{n(e['interval'])}秒为自身恢复{v}点{RES[e['resource']]}，共{n(e['ticks'])}次，总计{n(e['value'] * e['ticks'])}点；首次在{n(e['interval'])}秒后")
        elif effect == 'prime_item_attack':
            add('特性', f"触发时，使下次{e['target_name']}攻击的基础伤害增加{v}点；最多保留1次强化")
        elif effect == 'delay_cooldown':
            scope = '攻击器具' if e['item_scope'] == 'attack_items' else '器具'
            target = '最早就绪的1件' if e['selection'] == 'earliest_ready_one' else '全部可受影响的'
            add('减益', f"触发时，使敌方{target}{scope}当前冷却延长{n(e['seconds'])}秒")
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
        add('特性', '护甲未满时才触发并扣费；满甲时保持就绪')
    if c.get('barrier_full_stop'):
        add('特性', '灵盾满值时停用，不触发、不扣费且停止冷却；受到攻击使灵盾减少后，重新开始完整冷却')
    for capacity, resource in [('armor_capacity', '护甲'), ('barrier_capacity', '灵盾')]:
        supplied = any(e['effect'] == ('restore_armor' if resource == '护甲' else 'barrier') for e in effects)
        supplied |= op == 'opening_armor' or op == 'listener' and q.get('action') == ('armor' if resource == '护甲' else 'barrier')
        if c.get(capacity, 0) > 0 and not supplied:
            add('特性', f'仅增加{resource}上限，不提供{resource}')
    if op == 'passive':
        for key, text in [('evasion', '自身闪避提高'), ('accuracy', '自身自主武器攻击命中提高')]:
            if key in q:
                add('特性', f"{text}{n(round(q[key] * 100, 6))}个百分点；同件只取最高值")
        for key, resource in [('spirit_capacity', '灵力'), ('barrier_capacity', '灵盾')]:
            if key in q:
                add('上限', f"{'战斗中' if q.get('battle_only') else ''}{resource}上限增加{n(q[key])}点，不补充当前{resource}；同件只取最高值")
        if 'spell_reduction' in q:
            add('特性', f"承受的法术型直接攻击伤害降低{pct(q['spell_reduction'])}；不减少持续跳伤，同件只取最高值")
        if 'unarmored_reduction' in q:
            add('特性', f"受击前自身护甲为0时，本次直接伤害降低{pct(q['unarmored_reduction'])}；不减少持续跳伤，同件只取最高值")
    elif op == 'attack_bonus':
        condition = q['condition']
        ratio = pct(q['ratio'])
        if condition == 'target_status':
            add('特性', f"敌方处于{q['status']}时，本次攻击伤害提高{ratio}")
        elif condition == 'every_n':
            add('特性', f"每第{n(q['count'])}次自主攻击，伤害提高{ratio}；未命中也计次，未能触发不计次")
        elif condition == 'adjacent_artifacts':
            add('特性', f"每相邻1件法器，本次伤害提高{ratio}，最多计{n(q['limit'])}件；同件只计1次")
        elif condition == 'edge':
            add('特性', f'位于阵盘边缘时，本次伤害提高{ratio}')
        elif condition == 'target_armor':
            add('特性', f'攻击前敌方有护甲时，本次伤害提高{ratio}')
        elif condition == 'target_low_hp':
            add('特性', f"攻击前敌方气血低于上限的{pct(q['threshold'])}时，本次伤害提高{ratio}")
        elif condition == 'spell_charge':
            add('特性', f'自主施放功法法术后充能1次，使下次自主攻击伤害提高{ratio}；充能不叠加，未命中也消耗充能')
        else:
            raise ValueError(condition)
    elif op == 'restore_bonus':
        condition = q['condition']
        if condition == 'low_armor':
            add('恢复', f"触发前护甲低于上限的{pct(q['threshold'])}时，本次护甲恢复量提高{pct(q['ratio'])}")
        elif condition == 'corner':
            add('恢复', f"位于阵盘角落时，每次触发额外恢复{n(q['power'])}点护甲")
        elif condition == 'above_armor':
            add('恢复', f"上方相邻有防具时，每次触发额外恢复{n(q['power'])}点灵盾")
        elif condition == 'adjacent_element':
            add('恢复', f"每相邻1件木属性器具，每次触发额外恢复{n(q['power'])}点气血，最多计{n(q['limit'])}件；同件只计1次，不计法术、书籍和阵盘底座")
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
            'talisman': '自身使用符箓后',
            'barrier_broken': '敌方主动攻击击破自身灵盾后，若自身仍存活',
            'weapon_cost': f"自身自主武器攻击实际消耗至少{n(q.get('minimum', 0))}点体力后",
            'practice': f"每完成{n(q.get('count', 0))}次实际付费的自主武器或已习得法术实练后",
        }[event]
        action = q['action']
        power = n(q['power'])
        if action in ('armor', 'barrier', 'stamina'):
            value = f'为自身恢复{power}点{RES[action]}'
            if event == 'heal':
                value = f"按本次实际治疗量的{pct(q['ratio'])}为自身恢复灵盾，单次最多{power}点；不扣回本次已恢复的气血，不计持续恢复"
            if q.get('cap'):
                value += f'，最多恢复至{RES[action]}上限的2/3'
            add('恢复', event_text + '，' + value)
        elif action == 'counter':
            add('攻击', f'{event_text}，对攻击者反击{power}点无属性钝击伤害')
        elif action == 'derived_attack':
            add('攻击', f'{event_text}，对敌方追加{power}点火属性法术型伤害；基础命中95%，不暴击')
        else:
            raise ValueError(action)
        if q.get('icd', 0) > 0:
            add('冷却', f"同名共用{n(q['icd'])}秒触发间隔；入阵后先等完整间隔，实际触发后重新计时")
        elif event == 'practice':
            add('特性', f"同名共用实练计数；达到第{n(q['count'])}次时消耗该次机会，体力已达恢复上限也不储存补发")
        if action in ('armor', 'barrier', 'stamina') and event != 'practice':
            if action in ('armor', 'barrier'):
                add('特性', f'{RES[action]}已满时仍消耗本次机会并重新计时' if q.get('consume_full') else f'{RES[action]}已满或费用不足时，不扣费、不占用触发机会；下次符合条件的事件才重试')
            else:
                add('特性', '恢复目标已满时仍消耗本次机会并重新计时' if q.get('consume_full') else '没有可恢复缺口或费用不足时，不扣费、不占用触发机会；下次符合条件的事件才重试')
        notes.append('同名事件器具按现行同名共享规则选择收益最高且可支付的1件；不是每件同时叠加触发。')
    elif op == 'conditional':
        add('特性', f"冷却完成且自身{RES[q['resource']]}低于上限的{pct(q['threshold'])}时才触发；条件未满足时保持就绪")
        if q.get('once'):
            add('特性', '每人每战同名最多触发1次；灵盾已满时不扣费、不消耗次数')
    elif op == 'cleanse':
        status = '虚弱' if q['status'] == 'weakness' else q['status']
        amount = n(q['power']) + '层' if 'power' in q else ''
        add('净化', f'冷却完成后，自动移除自身{amount}{status}')
        add('特性', f'没有{status}或资源不足时保持就绪，不扣费')
    elif op == 'hit_restore':
        add('恢复', f"自主攻击命中后，为自身恢复{n(q['power'])}点气血；每次攻击最多1次，命中甲／盾也有效")
        add('特性', '追击、反击和被其他效果调用的攻击不附送此恢复')
    elif op == 'hit_weakness':
        add('减益', f"命中后，有{pct(q['chance'])}概率使敌方虚弱{n(q['duration'])}秒，伤害降低20%；不叠加")
    elif op == 'entry_armor':
        add('防护', '开战或战内首次上阵时，立即按当时冷却结束的护甲提供量结算一次，包含已生效的联动加成；此后正常按冷却结算。同一件物品每场战斗仅提前提供一次')
    elif op == 'opening_armor':
        add('恢复', f"战前已上阵时，开战为自身恢复{n(q['power'])}点护甲；同件开场效果只取最高值，战内换入不补发")
        if periodic_defense: add('特性', '此后每件独立周期提供护甲，满甲不储存溢出量')
    elif op == 'missing':
        add('特性', f"自身{RES[q['resource']]}未满时才触发并扣费")
        if not c.get('waste_on_insufficient'):
            add('特性', '满值或资源不足时保持就绪，不扣费')
        if c.get('hp_cost', 0) > 0:
            add('特性', '扣费后气血必须大于0；气血费用不视为伤害')
    elif op == 'miss_next_cd':
        add('特性', f"未命中后，下次自身冷却缩短{n(q['seconds'])}秒，不叠加；不受外部冷却快慢调整，仍受冻结、禁用等控制")
    elif op == 'delayed_attack':
        add('特性', '触发时即扣费；冻结暂停在途攻击，禁用取消在途攻击，取消不退费')
    elif op == 'target_accuracy':
        direction = {'up': '上方', 'down': '下方', 'left': '左侧', 'right': '右侧'}[q['direction']]
        add('特性', f"{direction}相邻的一件武器，命中提高{n(round(q['power'] * 100, 6))}个百分点；同件只取最高值")
    elif op == 'training_support':
        direction = {'up': '上方', 'down': '下方', 'left': '左侧', 'right': '右侧'}[q['direction']]
        target = '耗体武器' if q['target_category'] == 'weapon' else '已习得且耗灵的功法法术'
        unit = '件' if q['target_category'] == 'weapon' else '个'
        add('消耗', f"{direction}相邻的一{unit}{target}每次触发自主实练时，额外消耗{cost_text(q['power'], q['secondary'])}")
        if q.get('threshold', 0) > 0:
            add('特性', f"实练前自身灵力不低于上限的{pct(q['threshold'])}时才追加费用")
        add('特性', '本件无独立冷却和扣费；同一动作只受1件辅助。付不起原费用与追加费用时只取消追加，不阻塞原动作')
        add('特性', '追加消耗计入本次修炼收益')
    elif op not in ('', 'split_attack'):
        raise ValueError(op)
    if c.get('first_ready'):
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
    return flatten(lines), list(dict.fromkeys(notes))


def flatten(lines):
    return [label + '：' + ' '.join(lines[label]) for label in ORDER if lines[label]]


def main():
    snapshot = json.loads(SNAP.read_text(encoding='utf-8'))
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
        for version in snapshot[record['id']]:
            effective = copy.deepcopy(record)
            stage = version['stage']
            if stage:
                spec = recipes[record['id']]['stages'][stage-1]
                assert spec['confirmed']
                for key, value in spec['attributes'].items():
                    parts = key.split('.')
                    if parts[0] == 'effects':
                        effective['effects'][int(parts[1])][parts[2]] = value
                    elif parts[0] == 'equipment_rules':
                        effective['equipment_rules'][parts[1]] = value
                    else:
                        effective[key] = value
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
    if '--published-only' in sys.argv:
        published = read('data/equipment/functional_descriptions.json')['items']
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
            row['subtype'] = c.get('armor_type', '') if cat_is_armor(c) else {'attack':'攻击', 'defense':'防御', 'recovery':'恢复', 'utility':'辅助'}.get(c.get('artifact_role'), c.get('subcategory', ''))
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
    assert len(players) == 153 and len(owners) == 104 and not prototypes
    enhanced_count = sum(sum(bool(s['confirmed']) for s in recipes.get(r['id'], {}).get('stages', [])) for r in players)
    assert len({r['id'] for r in rows}) == 257
    assert sum(len(r['variants']) for r in rows) == 257 + enhanced_count
    assert sum(r['drop_only'] for r in rows) == 3
    assert sum(r['training_only'] for r in rows) == 7
    assert checked_versions == 153 + enhanced_count
    assert all(r['variants'][0]['text'] for r in rows)
    defense_versions = 0
    for row in rows:
        for version in row['variants']:
            text = version['text']
            if any(line.startswith('冷却：') for line in text):
                assert text[-1].startswith('冷却：'), (row['id'], version['stage'])
            if any(line.startswith('防护：') or line.startswith('上限：') and ('护甲上限' in line or '灵盾上限' in line) for line in text):
                defense_versions += 1
            assert not any(re.search(r'^恢复：.*(?:护甲|灵盾)', line) for line in text), row['id']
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
    manifest = {p: hashlib.sha256((ROOT / p).read_bytes()).hexdigest() for p in sorted(source_paths)}
    result = {'date': '2026-11-18', 'status': '功能说明已同步游戏', 'material_status': '内部材质已接运行，游戏不展示', 'counts': {'player': 153, 'enemy': len(owners), 'prototype': 0,
              'confirmed_enhanced_versions': enhanced_count, 'total_definitions': len(rows), 'total_versions': len(rows)+enhanced_count},
              'source_sha256': manifest, 'items': rows}
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / 'records.json').write_text(json.dumps(result, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    build_markdown(rows)
    build_html(rows)
    (OUT / 'validation.json').write_text(json.dumps({'coverage': result['counts'], 'training_only': 7,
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
        for trio in itertools.product(*(slots[s] for s in ('身甲', '护具·臂', '护具·腿'))):
            if len({r['quality'] for r in trio}) != 1:
                continue
            body, arm, leg = trio
            low = any(r['quality'] == '下品' for r in trio)
            iron = lineage == 't01.lineage.iron_armor'
            reward = body.get('link_reward', {})
            resource = '灵盾' if body['armor_type'] == '灵甲' else '护甲'
            capacity = reward.get('capacity', (3 if low else 4) if iron else (2 if low else 3))
            recovery = reward.get('recovery', 2 if iron else 1)
            text = f'{resource}上限额外增加{capacity}点；{body["name"]}每次成功周期触发额外提供{recovery}点{resource}'
            if reward.get('stamina'):
                text += f'、恢复{reward["stamina"]}点体力'
            text += '。'
            for status, amount in reward.get('periodic_status', {}).items():
                text += f'{body["name"]}每次周期防护额外对自身施加{amount}层{status}。'
            for status, amount in reward.get('reactive_status', {}).items():
                text += f'{body["name"]}的受击增益成功触发时，额外对自身施加{amount}层{status}。'
            link = dict(items=[dict(id=r['id'], name=r['name'], quality=r['quality']) for r in trio],
                combination='＋'.join(r['name']+'（'+r['quality']+'）' for r in trio), effect=text)
            for r in trio:
                result[r['id']].append(link)
    return dict(result)


def armor_link_lines(row):
    if not row['is_armor']:
        return []
    if not row['armor_links']:
        return ['系列联动：无已配置系列联动；本件条件效果见下方功能说明。']
    return [x['combination']+'：'+x['effect'] for x in row['armor_links']]


def details_text(row):
    fields = [('攻击类别', row['attack_type']), ('类型', row['subtype']), ('内部材质', '／'.join(row['material_names'])), ('招式', row['action_name'])]
    if row['base_hit_chance'] is not None and any(e['effect'] == 'damage' for e in row['variants'][0]['definition']['effects']):
        fields.append(('基础命中', pct(row['base_hit_chance'])))
    return ' · '.join(k + '：' + v for k, v in fields if v)


INTRO = '''# 可上阵物品功能说明统一审阅（2026-11-18）

本稿根据当前游戏定义、实际说明输出与已确认强化阶段整理。原73件凡品强化已补齐，铁剑为9→11→13；本轮新增7件及4套联动已获用户确认并接入。[原强化数值](fanpin-enhancement-completion.md) · [七件增补完整方案](low-grade-additions-confirmation-20261118.md)。

位置表述统一为“上方相邻”“相邻”“阵盘边缘”等。[审查意见](low-grade-item-audit-20261118.md)已采用：受击与周期防护的费用／冷却分开说明，修炼辅助补收益说明，容量件明确不产甲盾。回春佩、复甲环有缺口才触发且满值保持就绪。聚灵珠改为凡品、炼气起用，原回灵量与2/3上限保持。

明目镜命中6／8／10个百分点、回棘盾直接反击且无暴击、承露瓶无2/3气血限制继续保持。“同件只取最高值”沿同一物品ID取最高。[消耗分档规则](equipment-resource-cost-draft.md)已接入；本轮7件费用加入[逐件定稿](equipment-resource-costs-confirmed.md)。护甲逐件列出实际联动物品与奖励，不恢复冗长判定段。

| 范围 | 种数 | 收录口径 |
| --- | ---: | --- |
| 我方器物 | 153 | 武器49、防具54、法器50；不含阵盘，当前没有符箓定义 |
| 敌方组件 | 104 | 104种专用阵盘组件；旧通用爪子已删除；含3种仅掉落无战斗效果组件 |
| 已确认强化版本 | {enhanced_count} | 沿实际已接强化配方逐版本导出 |

共{definition_count}个稳定ID、{version_count}份现行版本说明。7件修炼相关器物保留在我方法器内并标明场景。已扫描敌人定义；敌人使用者列去重，同名不同ID分别列出。敌方掉落后的灵材条目不替代战斗组件定义。普通丹药、投掷物、食品、关键工具、功法书／法术不属于本次我方器物范围；敌方山灵果因实际装配而收录。

本轮{definition_count}种均有内部材质标签，强化继承；防具按主材确定甲型，武器保持独立攻击类别。下方“内部材质”仅供开发审阅，游戏不展示。[材质规则](item-art-style-guide.md#材质与甲型分类2026-11-18已确认)；旧物品标签来源及本轮七件数据分别见sources中的材质记录和low-grade-additions-20261118.json。

## 统一表达

- **攻击**：攻击对象、基础伤害、伤害类型；连击写每击数值与间隔。数值以未叠加临场修正的基础数据为准，物品元素单列。
- **防护／上限**：按用户最新修正，产甲产盾用“防护：每次触发为自身提供X点护甲／灵盾”，容量用“上限：护甲／灵盾上限增加X点”。同口径覆盖我方防具、敌方防护组件及法器的对应效果；实际气血、体力、灵力恢复仍按对应资源描述。
- **冷却**：统一放在功能说明最后一行。常规冷却与独立触发间隔分清；不显示“冷却0秒”。首次默认从完整冷却开始，开战就绪的例外单列。
- **消耗**：统一使用“每次触发消耗……”。冷却完成不保证触发；先满足本件条件并能支付才实际触发。攻击触发后未命中仍扣费；连击不逐击重复扣整轮费用。资源费用是基础费用，临场增耗／减耗沿现有规则。
- **恢复／增益／减益／净化／特性**：分别表达其他资源恢复、正负效果、移除状态及条件。未出现的标签不显示空行；没有消耗行代表未配置资源费用。典型防具顺序为防护→上限→其他效果／条件→冷却。
- “自身”始终指物品持有者，“敌方”指其对手，因此敌盘使用同样句式；不把敌盘的目标写反。
- 灵甲容量与恢复均用“灵盾”；全表灵盾指普通灵盾，雷蕴形成的雷盾仍是独立机制。上限增加不等于立即获得当前甲／盾。
- 触发条件写明“低于”或“不高于”、命中或实际伤及气血；独立受击效果不改写成攻击命中效果。满池、条件不满足和费用不足按逐件备注处理，不强行统一。
- 本稿仅统一文字和标签；标签颜色仍待单独完整词表／色卡审阅。
- “最多恢复至体力／灵力／气血上限的2/3”按实际资源命名，玩家说明省略“向下取整”，实际整数结算保持。“同件只取最高值”仍指同一物品的多个副本及强化版本只取最高值，不改变叠加机制。

## 核查发现与边界

1. **匀息盘**旧运行文字误称同时耗体、耗灵；定案与三阶段实际数据均只耗5体力。本稿消耗行按数据纠正，不增加灵力费用。
2. **导引石**最新确认费用为2→3→4体力，冷却3→2.8→2.5秒，覆盖更早3体力表述。
3. **灵盾珠**满池停止计时、受击减盾后重开完整冷却是专属规则。复甲环、回春佩本轮已改为有缺口才触发，满值不扣费并保持就绪，不套用灵盾珠规则。
4. **事件器具**区分独立受击准备、同名共享间隔、每战次数与实练计数；药络护腕满甲也占机会，醒息铃满体也消耗第4次机会，其余相应恢复监听通常须有缺口才占机会。
5. **落烬盏**仍保留数据、暂不上架，待符箓内容开放。**山灵果**为敌方实装消耗件，每战1次，不能遗漏其消耗份数。
6. **旧原型已删除**：玄火剑、青锋剑、赤霄剑、旧铁甲、玄铁甲、青鳞甲移出正式数据和本表，正式战斗不再依赖其注册。历史逻辑测试的固定数据仅存在tests/fixtures/legacy_equipment，由测试显式加载，不进入游戏。
7. 所有数值均以当前运行定义及已确认强化为依据。源文件哈希保存在records.json／validation.json；定稿与实际游戏输出逐版本并排保留，{version_count}版本一致核对。

## 防具系列联动（本件基础说明之外）

联动需三件同系列、同品级，护臂、护腿各自与身甲相邻。强化次数可以不同。当前共9组有效组合，覆盖27件防具，具体物品与效果见下表及逐件列表。

| 系列 | 触发配置 | 额外上限 | 身甲每次周期恢复额外量 |
| --- | --- | --- | --- |
| 布／水纹系 | 粗布甲＋布护臂＋布护腿，均下品 | 护甲＋2 | 护甲＋1、体力＋2 |
| 布／水纹系 | 水纹衣＋水纹护臂＋水纹护腿，均凡品 | 护甲＋3 | 护甲＋1 |
| 铁甲系 | 铁甲＋铁护臂＋铁护腿，均下品 | 护甲＋3 | 护甲＋2 |
| 铁甲系 | 札甲＋铁护臂＋铁胫甲，均凡品 | 护甲＋4 | 护甲＋2 |
| 雷纹系 | 雷纹法袍＋雷纹护臂＋雷纹护腿 | 灵盾＋3 | 灵盾＋1 |
| 行旅系 | 细布衣＋皮护臂＋皮护腿 | 护甲＋3 | 护甲＋1、体力＋3 |
| 青藤系 | 青藤甲＋缠藤护臂＋藤甲护腿 | 护甲＋4 | 护甲＋1、生机＋1层 |
| 引泉系 | 引灵法衣＋引泉护袖＋引泉护履 | 灵盾＋4 | 灵盾＋2 |
| 赤铜系 | 赤铜甲＋赤铜护臂＋赤铜胫甲 | 护甲＋4 | 护甲＋1；另赤铜甲受击增益附炎额外＋1层 |

## 逐件审阅

每件先列基础，再列已确认强化；“核查备注”用于保留特殊条件及实现边界，正式小卡是否压缩由后续UI接入处理。
'''


def build_markdown(rows):
    version_count = sum(len(r['variants']) for r in rows)
    parts = [INTRO.format(definition_count=len(rows), enhanced_count=version_count-len(rows), version_count=version_count)]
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
        if row['is_armor']:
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
    (ROOT / 'docs/equipment-description-review.md').write_text('\n'.join(parts), encoding='utf-8')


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
        links_markup = ('<section class="legend"><h3>联动物品及效果（审阅补充）</h3>' + ''.join('<p>'+html.escape(x)+'</p>' for x in armor_link_lines(r)) + '</section>') if r['is_armor'] else ''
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
</style><header><div class="eyebrow">苍澜界 / 2026-11-18 / 功能说明已同步游戏</div><h1>可上阵物品 · 功能说明</h1><p>我方153件、敌方104种组件、旧原型已移除。收录全部基础版本与ENHANCED_COUNT个已确认强化版本，共VERSION_COUNT份说明。</p><div class="legend"><p><b>消耗统一为「每次触发消耗……」</b><br>自身指持有者，敌方指其对手。冷却完成仍须满足条件；连击只扣整轮费用。未配置费用不显示消耗行，被动不显示冷却0秒。</p><p><b>防护：每次触发为自身提供护甲／灵盾……<br>上限：护甲／灵盾上限增加……<br>冷却统一放在功能说明最后。</b></p><p>本稿灵盾均指普通灵盾。满池、事件间隔、次数及修炼方位等逐项保留；黄色备注为核查边界。本轮73件强化已接；功能说明与新消耗已同步游戏，配色保持。</p><p>内部材质已接运行，游戏不展示；本页供设计核对。防具按主材确定甲型，武器攻击类别独立，强化继承材质。</p></div><p><a href="../../../docs/equipment-description-review.md">完整Markdown（含发现、范围与系列联动表）</a> · <a href="records.json">结构化记录</a></p></header>
<nav><div><input id="search" aria-label="搜索名称、使用者、关键词或ID" placeholder="搜索名称、使用者、关键词或ID"><select id="group" aria-label="阵营"><option value="">全部阵营</option><option>我方</option><option>敌方</option></select><select id="cat" aria-label="类别"><option value="">全部类别</option><option>武器</option><option>防具</option><option>法器</option><option>敌方组件</option></select><select id="stage" aria-label="强化阶段"><option value="0">基础</option><option value="1">强化1</option><option value="2">强化2</option><option value="all">全部版本</option></select><button id="reset">重置</button><span id="count"></span></div></nav><main>'''
    script = '''</main><script>
const byId=id=>document.getElementById(id); const controls=['search','group','cat','stage'];
function filter(){const term=byId('search').value.trim().toLowerCase(),g=byId('group').value,c=byId('cat').value,s=byId('stage').value;let count=0;
document.querySelectorAll('article').forEach(a=>{let stages=0;a.querySelectorAll('.version').forEach(v=>{v.hidden=s!=='all'&&v.dataset.stage!==s;if(!v.hidden)stages++});a.hidden=!!((g&&a.dataset.group!==g)||(c&&a.dataset.cat!==c)||(term&&!a.dataset.search.toLowerCase().includes(term))||!stages);if(!a.hidden)count++});byId('count').textContent=count+'件';}
controls.forEach(id=>byId(id).addEventListener('input',filter));byId('reset').onclick=()=>{byId('search').value='';byId('group').value='';byId('cat').value='';byId('stage').value='0';filter()};filter();
</script></html>'''
    doc = doc.replace('本轮73件强化已接；功能说明与新消耗已同步游戏，配色保持。', '新增7件、4套联动及现有物品审查修订已接入。257种／563版本完整分行格式与游戏同步，现有配色保持。')
    doc = doc.replace('ENHANCED_COUNT', str(sum(len(r['variants'])-1 for r in rows))).replace('VERSION_COUNT', str(sum(len(r['variants']) for r in rows)))
    (OUT / 'index.html').write_text(doc + ''.join(cards) + script, encoding='utf-8')


if __name__ == '__main__':
    main()
