"""Compile the user-adopted 2026-12-02 consumable content; no saves or images."""
import json
from copy import deepcopy
from pathlib import Path

from content_build import batch, options, require

if __name__ == '__main__':
    cli = options(historical=True)

ROOT = Path(__file__).resolve().parents[1]
def read(p): return json.loads(batch.read_text(ROOT/p, encoding='utf-8-sig'))
def write(p, v): batch.stage(ROOT/p, json.dumps(v, ensure_ascii=False, indent=2)+'\n', encoding='utf-8')

# Fields are cumulative stage values; omitted fields retain their original rules.
TALISMANS = {
    '赤焰符': {'amount': [36,42]}, '裂甲符': {'amount': [15,18]},
    '止血符': {'statuses.流血': [6,7]}, '舒脉符': {'statuses.枯脉': [6,7]},
    '散灵符': {'amount': [4,5]}, '凝霜符': {'amount': [6,7]}, '刻雷符': {'amount': [6,7]},
    '缚枝符': {'amount': [10,12]}, '续甲符': {'amount': [12,15]}, '蕴电符': {'amount': [6,7]},
    '焚脉符': {'amount': [54,63]}, '惊霆符': {'amount': [72,84]}, '贯甲符': {'amount': [54,63]},
    '蚀元符': {'statuses.枯脉': [5,6], 'statuses.重伤': [2,3]},
    '清厄符': {'statuses.毒蚀': [4,5], 'statuses.流血': [4,5], 'statuses.枯脉': [4,5]},
    '振威符': {'value': [.24,.28]}, '护行符': {'value': [.24,.28]},
    '避锋符': {'duration': [20,20], 'charges': [2,3]},
    '轻身符': {'value': [.30,.35]}, '节灵符': {'value': [.30,.35]},
    '照影符': {'value': [.13,.16]}, '燃刃符': {'amount': [6,7]}, '锐意符': {'value': [.45,.50]},
    '固垣符': {'ratio': [.60,.70], 'per_event_cap': [7,8]},
    '续障符': {'amount': [15,18]}, '回息符': {'per_card_cap': [8,10]},
    '余泽符': {'stamina': [4,5], 'spirit': [4,5]}, '添烬符': {'amount': [3,4]},
    '汲锋符': {'amount': [5,6]},
}

def number(n): return f'{n:g}'
def effect_text(name, e):
    pct = lambda k: number(round(e[k] * 100, 6))
    if e['op'] in ('damage', 'damage_with_status', 'damage_then_reduce_armor'):
        element = {'赤焰符': '火', '焚脉符': '火', '惊霆符': '雷', '贯甲符': '无'}[name]
        text = f"攻击：对敌方造成{e['amount']}点{element}属性{e['attack_type']}伤害。"
        if e['op'] == 'damage_with_status':
            text += f"\n减益：命中后对敌方施加{e['layers']}层{e['status']}。"
        if e['op'] == 'damage_then_reduce_armor':
            text += f"\n特性：若本次攻击扣除了护甲，额外削减{e['armor_loss']}点当前护甲。"
        return text
    if name == '裂甲符':
        return f"减益：敌方没有灵盾和特殊盾时，削减{e['amount']}点当前护甲。"
    if e['op'] == 'cleanse_layers':
        statuses = e['statuses']
        if len(statuses) > 1 and len(set(statuses.values())) == 1:
            return f"净化：移除{'、'.join(statuses)}，每种最多{next(iter(statuses.values()))}层。"
        return '净化：移除自身' + '、'.join(f"最多{v}层{k}" for k, v in statuses.items()) + '。'
    if e['op'] == 'apply_status':
        subject = '增益：获得' if e['target'] == 'self' else '减益：对敌方施加'
        return f"{subject}{e['amount']}层{e['status']}。"
    if name == '续甲符':
        return f"防护：为自身提供{e['amount']}点护甲。"
    if name == '蚀元符':
        return '减益：对敌方施加' + '和'.join(f'{v}层{k}' for k, v in e['statuses'].items()) + '。'
    if e['op'] == 'sustained_buff':
        duration = f"增益：{number(e['duration'])}秒内，"
        if name == '避锋符':
            return duration + f"抵挡接下来{e['charges']}次本应命中的直接攻击及其附带效果。"
        change = {'振威符': '直接攻击伤害提高', '护行符': '受到的直接攻击伤害减少',
                  '轻身符': '体力消耗减少', '节灵符': '灵力消耗减少'}[name]
        return duration + change + pct('value') + '%。' + ('本符的消耗不变。' if name == '节灵符' else '')
    if name == '照影符':
        return f"增益：{e['duration']}秒内，武器自主攻击时，命中提高{pct('value')}个百分点。"
    if name == '燃刃符':
        return f"增益：{e['duration']}秒内，每{e['interval']}秒获得{e['amount']}层附炎，首次立即生效，共{e['count']}次。"
    if name == '锐意符':
        return f"增益：{e['duration']}秒内，武器自主攻击时，暴击率提高{pct('value')}个百分点。仅对可暴击的武器生效。"
    if name == '固垣符':
        return f"增益：{e['duration']}秒内，防具和法器提供的护甲提高{pct('ratio')}%，每次最多额外提供{e['per_event_cap']}点。"
    if name == '续障符':
        return f"防护：受到敌方主动攻击后，若普通灵盾被击破且自身仍存活，提供{e['amount']}点灵盾。"
    if name == '回息符':
        return f"恢复：武器自主攻击整轮落空时，返还本轮消耗的体力，每张最多返还{e['per_card_cap']}点。"
    if name == '余泽符':
        return (f"恢复：受到自身物品的直接治疗后，恢复{e['stamina']}点体力和{e['spirit']}点灵力，"
                f"最多恢复至各自上限的{e['cap_numerator']}/{e['cap_denominator']}。")
    if name == '添烬符':
        return f"减益：武器自主出手时，若敌方已有灼烧，命中后追加{e['amount']}层灼烧。"
    if name == '汲锋符':
        return (f"恢复：武器自主攻击伤及敌方气血后，恢复{e['amount']}点体力，"
                f"最多恢复至上限的{e['cap_numerator']}/{e['cap_denominator']}。")
    raise ValueError(name)


def description(record, e):
    kind = {'instant': '即用型，共用2秒使用间隔。',
            'sustained': '持续型，默认同时只能生效1张。',
            'passive': '被动型，满足条件时自动触发。'}[record['talisman_type']]
    fee = f"和{number(record['spirit_cost'])}点灵力" if record['spirit_cost'] else ''
    return '\n'.join([effect_text(record['name'], e), '类型：' + kind, f'消耗：每次触发消耗1张符箓{fee}。'])


NEW_THROWABLES = [
    ('bojiabiao','剥甲镖','凡品','斩击','none',18,8,6,['steel','tooth'], [('破甲',2,'hit')],{},'刃口磨成数道薄棱，专寻甲片衔接处削落。'),
    ('liaoyading','獠牙钉','凡品','穿刺','none',16,7,5,['bone','iron'], [('流血',2,'hp_damage')],{},'兽牙裹着窄铁箍，尖端微弯，拔出时常会带开伤口。'),
    ('fuzusuochui','缚足索锤','凡品','钝击','none',10,9,6,['iron','spider_silk'], [('缠绕',4,'hit')],{},'短索两端缀着铁坠，蛛丝藏在绳股间，抛出便向周遭缠去。'),
    ('zhuifengyubiao','追风羽镖','良品','斩击','wind',36,7,10,['steel','feather'], [],{'op':'attack_bonus','condition':'target_status','status':'失衡','ratio':.25},'镖尾嵌着掠风飞羽，敌人步势一乱，刃光便趁隙追近。'),
    ('liekezhui','裂壳锥','良品','穿刺','metal',38,9,12,['steel','shell'], [],{'op':'hit_reduce_armor','power':6},'硬壳碎片与精铁合成螺棱，破开甲面后还会沿裂处向里楔入。'),
    ('chizonghuoji','赤鬃火蒺','良品','法术型','fire',36,9,12,['copper','fur','jade'], [('灼烧',3,'hit')],{},'铜蒺中卷着赤鬃与温玉粉，撞碎时散出一团黏人的火星。'),
    ('shuangxizhu','霜息珠','良品','法术型','water',24,8,10,['jade','animal_tissue'], [('寒霜',4,'hit')],{},'淡玉薄壳裹住一口寒息，摇动无声，裂开才透出沁骨凉意。'),
    ('zhenmingdan','震鸣弹','良品','法术型','wind',20,9,10,['pottery','membrane','sand'], [('失衡',3,'hit')],{},'陶壳内藏着绷紧的震鸣囊，落处一声短啸，足下节奏便乱了半拍。'),
    ('shimaizhen','蚀脉针','良品','穿刺','none',24,10,12,['steel','poison'], [('枯脉',2,'hit'),('重伤',2,'hit')],{},'针身浸过稠暗毒液，创口细小，阴寒药性却久久滞在经脉间。'),
]

def talisman_recipes(records):
    """Compile independently of the published enhancement table."""
    recipes = {}
    for record in records:
        if record['category']!='talisman' or record['name'] not in TALISMANS: continue
        name=record['name']; e=record['effects'][0]
        fields=TALISMANS[name]; displays=[]; stages=[]
        for path,values in fields.items():
            base=e
            for key in path.split('.'): base=base[key]
            label={'amount':'效果量','value':'效果比例','ratio':'产甲加成','per_event_cap':'单次上限','per_card_cap':'退款上限','stamina':'回复体力','spirit':'回复灵力','duration':'持续秒数','charges':'抵挡次数'}.get(path,path.split('.')[-1]+'层数')
            displays.append(dict(key='effects.0.'+path,label=label,base=base,percent=path in ('value','ratio')))
        for stage in range(2):
            effective=deepcopy(e); attrs={}
            for path,values in fields.items():
                parts=path.split('.'); target=effective
                for key in parts[:-1]: target=target[key]
                target[parts[-1]]=values[stage]; attrs['effects.0.'+path]=values[stage]
            attrs['description']=description(record,effective)
            stages.append(dict(confirmed=True,attributes_confirmed=True,attributes=attrs,fee=2,material_id='base.material.'+('culingyu' if stage==0 else 'lingyu'),material_count=1))
        recipes[record['id']]=dict(quality=record['quality'],mode='consumable_batch',max_batch_size=20,display_attributes=displays,stages=stages,material_options=[dict(material_id='base.material.culingyu',count_each_stage=1,stage=0),dict(material_id='base.material.lingyu',count_each_stage=1,stage=1)])
    expected = [r for r in records if r["category"] == "talisman"]
    require(len(recipes) == len(expected) == len(TALISMANS)
            and {r["name"] for r in expected} == set(TALISMANS), "Incomplete talisman recipe source")
    return recipes


def main():
    records=read('data/maps/inventory_items.json'); by_id={r['id']:r for r in records}
    config=read('data/equipment/enhancement_recipes.json'); prices=read('data/shops/item_base_prices.json')
    specs=read('docs/sources/talisman-preflight-20261126.json')
    config['recipes'].update(talisman_recipes(records))
    for record in records:
        if record['category'] != 'talisman' or record['name'] not in TALISMANS:
            continue
        e = record['effects'][0]
        # Keep original effects and prices; only modernize the description.
        record['description']=description(record,e)
        for spec in specs['items']:
            if spec['id']==record['id']: spec['runtime_description']=record['description']
    material_catalog=read('data/equipment/material_catalog.json')
    for code,name in [('poison','毒液'),('sand','矿砂'),('powder','药粉')]:
        material_catalog['materials']['base.material_type.'+code]=dict(name=name,family='配制材料',armor_type='')
    old=[('t01_0111',4,['iron']),('t01_0112',5,['steel']),('t01_0113',6,['iron']),('t01_0114',6,['iron','poison']),('t01_0115',6,['sand','powder'])]
    for code,price,tags in old:
        r=by_id['base.map_item.'+code];r['material_tags']=['base.material_type.'+x for x in tags];prices['prices'][r['id']]=price
    for i,(code,name,quality,dtype,element,power,cd,price,tags,statuses,rules,flavor) in enumerate(NEW_THROWABLES):
        ident='base.map_item.throwable_'+code
        previous=by_id.get(ident,{})
        effects=[dict(trigger='on_activate',effect='damage',value=power,damage_type=dtype)]
        effects += [dict(trigger='on_activate',effect='apply_status',target='enemy',status=s,value=n,gate=gate) for s,n,gate in statuses]
        r=dict(id=ident,name=name,category='throwable',subcategory='暗器',quality=quality,quantity=1,acquired_at=700+i,grant_on_start=False,icon=previous.get('icon','res://assets/UI-battle-icon-20.webp'),planned_icon=f"res://assets/item-anqi-{'fp' if quality=='凡品' else 'lp'}-{code}.webp",art_status=previous.get('art_status','临时通用标记；待用户另行授权出图'),art_outline_px=1,card_frame='res://assets/item-level-level'+('2' if quality=='凡品' else '3')+'.webp',footprint_columns=1,footprint_rows=1,rule_version=1,element='base.element.'+element,base_damage=power,damage_type=dtype,base_stamina_cost=0,spirit_cost=0,cooldown=cd,hit_chance=.9,uses_per_unit=1,required_use_realm_order=0 if quality=='凡品' else 1,material_tags=['base.material_type.'+x for x in tags],effects=effects,flavor_description=flavor,source_location='docs/consumable-integration-20261202.md')
        if rules:r['equipment_rules']=rules
        by_id[ident]=r;prices['prices'][ident]=price
    # Updated descriptions must also survive normal data rebuilds.
    lamp=by_id['base.map_item.expansion_luojinzhan']
    lamp['description']=lamp['description'].replace('随符箓内容开放后出售。','')
    for stage in config['recipes'][lamp['id']]['stages']:
        if 'description' in stage['attributes']:stage['attributes']['description']=stage['attributes']['description'].replace('随符箓内容开放后出售。','')
    expansion=read('data/equipment/expansion_recipes.json')
    # Remove the obsolete sales gate from the enhancement generator's source too.
    def clear_obsolete(value):
        if isinstance(value,dict):return {k:clear_obsolete(v) for k,v in value.items()}
        if isinstance(value,list):return [clear_obsolete(v) for v in value]
        return value.replace('随符箓内容开放后出售。','') if isinstance(value,str) else value
    write('data/equipment/expansion_recipes.json',clear_obsolete(expansion))
    write('data/maps/inventory_items.json',list(by_id.values()));write('data/equipment/enhancement_recipes.json',config)
    write('data/shops/item_base_prices.json',prices);write('data/equipment/material_catalog.json',material_catalog)
    write('docs/sources/talisman-preflight-20261126.json',specs)
    print('Compiled 29 two-stage talisman recipes and 9 throwables; updated 14 throwable base prices. No crafting, art or saves.')

if __name__ == '__main__':
    main()
    batch.finish(cli)
