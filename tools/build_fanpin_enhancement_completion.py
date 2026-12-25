"""Author the 73 previously deferred recipes against the current catalog.

Historical candidate generator only. recipe_for remains in use by the current compiler.
"""
import copy
import html
import json
from pathlib import Path

from content_build import batch, options

if __name__ == '__main__':
    cli = options(historical=True)

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'docs/sources/fanpin-enhancement-completion-20261118.json'
OUT = ROOT / 'output/review/fanpin-enhancement-completion-20261118'

def read(path): return json.loads(batch.read_text(ROOT / path, encoding='utf-8'))
def write(path, value): batch.stage(path, json.dumps(value, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')

# Explicit per-item proposals, never a blanket percentage applied to all items.
WEAPONS = {
    '铁剑': (11, 13), '赤纹剑': (10, 12), '寒水剑': (11, 13),
    '钢刀': (7, 10), '金纹刀': (9, 12), '赤焰刀': (9, 12),
    '开山斧': (17, 19), '金刚斧': (16, 19), '厚土斧': (16, 19),
    '桑木弓': (14, 15), '水纹弓': (12, 15), '雷纹弓': (13, 15),
    '精铁匕': (5, 8), '风刃匕': (5, 7), '刺血匕': (8, 12),
    '青木枪': (20, 22), '雷纹枪': (22, 25), '赤焰枪': (21, 24),
    '炎纹锤': (11, 12), '石骨锤': (14, 15), '震骨锤': (17, 19),
    '镇土印': (10, 13), '雷纹印': (9, 11), '清风印': (10, 13),
    '藤鞭': (8, 9), '雷鞭': (9, 10), '荆鞭': (9, 10),
}
# capacity +1/+2, original periodic protection +1/+2 (None = no such effect)
ARMOR = {
    '皮护甲': (10,13,5,6), '水纹衣': (9,13,4,5),
    '札甲': (16,25,6,9), '赤铜甲': (15,25,6,9), '雷纹法袍': (9,12,4,5),
    '皮帽': (3,5,2,3), '铁盔': (4,6,3,4), '雷纹冠': (3,5,2,3), '风纹冠': (3,5,2,3),
    '皮护臂': (3,5,2,3), '铁腕甲': (3,5,3,4), '水纹护臂': (3,5,2,3), '雷纹护臂': (3,5,3,4),
    '皮护腿': (3,5,2,3), '铁胫甲': (3,5,4,5), '水纹护腿': (3,5,3,4), '藤甲护腿': (4,6,3,4),
    '皮护肩': (5,7,None,None), '木纹护肩': (4,6,3,4), '灵丝腰带': (3,5,None,None),
    '包铁木盾': (5,9,4,5), '铁盾': (6,9,4,5), '水纹盾': (5,9,4,5),
    '束甲带': (8,10,None,None), '燎火护臂': (3,5,2,3), '雷纹护腿': (3,5,2,3),
    '炎纹护肩': (4,6,2,3), '润脉腰带': (3,5,None,None),
}
ARTIFACTS = {
    '回春佩': {'effects.0.value': (8,10)}, '行气珠': {'effects.0.value': (12,15)},
    '聚元环': {'effects.0.value': (9,12)}, '调息玉': {'effects.0.value': (5,6), 'effects.1.value': (6,8)},
    '金光镜': {'base_damage': (23,24)}, '寒水珠': {'base_damage': (25,26)},
    '护心镜': {'armor_capacity': (7,9)}, '复甲环': {'effects.0.value': (5,6)}, '灵盾珠': {'effects.0.value': (16,18)},
    '青木铃': {'effects.0.value': (4,5)}, '火灵珠': {'effects.0.value': (4,5)},
    '坤土珠': {'effects.0.value': (4,5)}, '逐风旗': {'effects.0.value': (5,6)},
    '引雷珠': {'effects.0.value': (5,6)}, '枯脉瓶': {'effects.0.value': (4,5)},
    '清风拂': {'effects.0.value': (3,4)}, '锁雷环': {'effects.0.value': (3,4)}, '蕴雷铃': {'effects.0.value': (4,5)},
}
STATE_ITEMS = {'青木铃','火灵珠','坤土珠','逐风旗','引雷珠','枯脉瓶','清风拂','锁雷环','蕴雷铃'}

def value_at(row, key):
    val = row
    for part in key.split('.'): val = val[int(part)] if isinstance(val, list) else val[part]
    return val

def benchmark(row):
    name, cat, form = row['name'], row['category'], row['subcategory']
    if cat == 'weapon':
        refs = {'剑':'灼锋剑', '佩刀':'灼锋剑', '斧':'沉锋斧', '弓':'倚阵弓', '短刃':'踏隙枪', '枪':'三叠枪', '锤':'鸣鼓锤', '印':'鸣鼓锤', '鞭':'鸣鼓锤'}
        exact = form in ['剑','斧','弓','枪','锤']
        note = '同器型良品的未触发加成基础输出作参照；保留原命中、耗体与状态。'
        if not exact: note = '无同器型良品；借同攻击类别良品的基础每秒伤害定位，按节奏与占格单独定值，非同型对标。'
        return [refs[form]], not exact, note
    if cat == 'armor':
        armor = row.get('armor_type')
        if form == '身甲' and armor != '灵甲':
            return ['磐息甲' if armor == '重甲' else '回潮软甲'], armor == '轻甲', '容量以同甲型身甲为参照；原有周期防护单独预算，不复制良品的条件效果。'
        if form == '盾': return ['回棘盾'], True, '参照良品盾容量；回棘盾靠受击反击，本件保持周期防护，不宣称两种功能等效。'
        if row.get('barrier_capacity'): return ['听雨袖'], True, '参照听雨袖的灵盾上限，保留本件触发条件。'
        if form in ('护具·腿', '护具·臂'): return ['守隅靴' if form == '护具·腿' else '药络护腕'], True, '以同部位良品容量作参照，保留本件机制。'
        return ['沉砂护腰'], True, '参照沉砂护腰的护甲上限，原状态和内部间隔不变。'
    refs = {'回春佩':['匀息盘','承露瓶'], '行气珠':['节息佩'], '聚元环':[], '调息玉':[],
            '金光镜':['伏霆钵'], '寒水珠':['伏霆钵'], '护心镜':[], '复甲环':['续壳匣'], '灵盾珠':['引壁旗','守命陶偶']}
    if name in STATE_ITEMS: return [], True, '状态功能特例：首次和二次各增加1层；沿原结算、容量、触发条件和消耗，待用户确认。'
    if name in ['金光镜','寒水珠']: return refs[name], False, '同属法术型攻击，按良品伏霆钵28伤/8秒基础量参照；不复制其1秒延迟，不提高附带状态。'
    return refs[name], True, '恢复/防护特例：现有良品带条件、次数限制或缺少同资源参照；以实际同类条目说明差异，再单独补主值，保留费用和恢复上限。'

def make_plan():
    items = read('data/maps/inventory_items.json')
    reductions = read('data/equipment/enhancement_rules.json')['cooldown_reductions_by_level']
    by_name = {r['name']:r for r in items if r['category'] in ['weapon','armor','artifact'] and r['quality']=='凡品'}
    good = {r['name']:r for r in items if r['quality']=='良品'}
    recipes = read('data/equipment/enhancement_recipes.json')['recipes']
    rows = []
    for name in list(WEAPONS) + list(ARMOR) + list(ARTIFACTS):
        if name not in by_name:
            raise SystemExit(f"Historical name missing: {name}. Use build_enhancement_recipes.py for current recipes.")
        raw = by_name[name]
        changes = {}
        if name in WEAPONS: changes['base_damage'] = WEAPONS[name]
        elif name in ARMOR:
            c1,c2,g1,g2 = ARMOR[name]
            changes['barrier_capacity' if raw.get('barrier_capacity') else 'armor_capacity'] = (c1,c2)
            if g1 is not None:
                idx = next(i for i,e in enumerate(raw['effects']) if e['effect'] in ['restore_armor','barrier'])
                changes[f'effects.{idx}.value'] = (g1,g2)
        else: changes.update(ARTIFACTS[name])
        labels = {'base_damage':'攻击', 'armor_capacity':'护甲上限', 'barrier_capacity':'灵盾上限'}
        attrs = []
        for key, values in changes.items():
            if key.startswith('effects.'):
                e = raw['effects'][int(key.split('.')[1])]
                label = {'restore_armor':'防护·护甲', 'barrier':'防护·灵盾'}.get(e['effect'])
                if e['effect']=='restore_capped': label = '恢复·'+{'hp':'气血','stamina':'体力','spirit':'灵力'}[e['resource']]
                if e['effect']=='apply_status': label = e['status']+'层数'
            else: label = labels[key]
            attrs.append({'key':key,'label':label,'values':[value_at(raw,key),*values]})
        cooldowns = [round(raw['cooldown']-cut, 6) if raw['cooldown'] else 0 for cut in reductions]
        reference_names, special, note = benchmark(raw)
        stages = []
        for stage in [1,2]:
            values = {a['key']:a['values'][stage] for a in attrs}
            values['cooldown'] = cooldowns[stage]
            if 'base_damage' in values:
                idx = next(i for i,e in enumerate(raw['effects']) if e['effect']=='damage')
                values[f'effects.{idx}.value'] = values['base_damage']
            # Kept as a legacy metadata mirror; actual defense comes from effects.
            if raw['category']=='armor' and any(a['key'].startswith('effects.') for a in attrs):
                values['armor_gain'] = sum(values.get(f'effects.{i}.value', e['value'])
                                           for i,e in enumerate(raw['effects'])
                                           if e['trigger']=='on_activate' and e['effect']=='restore_armor')
            stages.append({'confirmed':True,'attributes_confirmed':True,'attributes':values,'fee':recipes[raw['id']]['stages'][stage-1]['fee']})
        rows.append({'id':raw['id'],'name':name,'category':raw['category'],'special':special,'state_item':name in STATE_ITEMS,
                     'references':[{'id':good[n]['id'],'name':n} for n in reference_names], 'basis':note,
                     'attributes':attrs,'cooldowns':cooldowns,'stages':stages,
                     'material_options':recipes[raw['id']]['material_options']})
    assert len(rows)==73 and len({r['id'] for r in rows})==73
    old = json.loads(batch.read_text(SOURCE, encoding='utf-8')) if SOURCE.exists() else {}
    if old.get('status')=='confirmed':
        for row in rows: row['basis']=row['basis'].replace('待用户确认','已由用户确认')
    return {'date':'2026-11-18','status':old.get('status','proposal'),
            'decision':old.get('decision','普通数值沿既定方向制定；缺同型参照及状态/功能特例为本轮具体补充方案，待确认。'),
            'counts':{'weapons':27,'armor':28,'artifacts':18,'special':sum(r['special'] for r in rows)},'items':rows}

def recipe_for(row, old):
    result = copy.deepcopy(old)
    if row['id'] == 'base.map_item.t01_0055':
        result['material_options'] = copy.deepcopy(row['material_options'])
    result['stages'] = copy.deepcopy(row['stages'])
    result['display_attributes'] = [{'key':a['key'],'label':a['label'],'base':a['values'][0]} for a in row['attributes']]
    from equipment_resource_costs import apply_recipe
    apply_recipe(row['id'], result)
    return result

def render(plan):
    lines = ['# 原73件凡品强化补齐方案（2026-11-18）','',
        '本轮补原有27武器、28防具、18法器。新增51件及原22件下品的已定强化保持。旧6件原型已移出正式内容，仅保留隔离测试夹具。', '',
        '**状态：'+('已确认并接入。铁剑按用户最新修正为9→11→13；其余采用本轮补充方案。' if plan['status']=='confirmed' else '方案待确认。普通条目沿已定策略制定；标为特例的条目需要确认后接入。'), '',
        '先前留空原因是等待良品。现有良品已可参照，但没有覆盖所有器型、部位或恢复资源；表内明确真实参照及差异，未虚构良品。', '',
        '主属性逐件定值，冷却按共用强化规则递减，无冷却仍为0。武器命中、消耗、附带状态，防具原状态、受击独立间隔与联动保持；灵甲上限和周期防护均为普通灵盾。原无周期防护不补新效果。', '',
        '9件以状态为主的法器各阶段加1层，清风拂提升驱散层数；不会把这些增长套到武器、防具的附带状态。每层效果及层数容量沿现有规则。', '',
        '当前→强化1→强化2如下。参照中的条件加成、单次效果不能直接当作常驻每秒值；此表是数值设计核对，不代表穷尽组合或实战平衡验证。','',
        '| 物品 | 类型 | 属性变化 | 冷却（秒） | 良品参照 | 处理 |','|---|---|---|---|---|---|']
    details=[]
    for row in plan['items']:
        attr='；'.join(a['label']+'：'+'→'.join(f'{v:g}' for v in a['values']) for a in row['attributes'])
        cd='→'.join(f'{v:g}' for v in row['cooldowns'])
        refs='、'.join(r['name'] for r in row['references']) or '当前无同类良品'
        kind={'weapon':'武器','armor':'防具','artifact':'法器'}[row['category']]
        state = ('已接入（特例）' if row['special'] else '已接入') if plan['status']=='confirmed' else ('特例待确认' if row['special'] else '沿既定规则')
        lines.append(f"| {row['name']} | {kind} | {attr} | {cd} | {refs} | {state} |")
        details.append(f"- **{row['name']}**：{row['basis']}")
    lines += ['', '## 逐件依据', '']+details
    batch.stage(ROOT/'docs/fanpin-enhancement-completion.md', '\n'.join(lines)+'\n',encoding='utf-8')
    cards=[]
    for r in plan['items']:
        attrs=''.join('<tr><td>'+html.escape(a['label'])+'</td>'+''.join(f'<td>{v:g}</td>' for v in a['values'])+'</tr>' for a in r['attributes'])
        attrs+='<tr><td>冷却（秒）</td>'+''.join(f'<td>{v:g}</td>' for v in r['cooldowns'])+'</tr>'
        state = ('已接入（特例）' if r['special'] else '已接入') if plan['status']=='confirmed' else ('特例待确认' if r['special'] else '沿既定规则')
        cards.append(f"<article><h2>{html.escape(r['name'])} <small>{state}</small></h2><table><tr><th>属性</th><th>未强化</th><th>强化1</th><th>强化2</th></tr>{attrs}</table><p>参照：{html.escape('、'.join(x['name'] for x in r['references']) or '当前无同类良品')}</p><p>{html.escape(r['basis'])}</p></article>")
    page='''<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>73件凡品强化补齐</title><style>body{font:16px/1.7 system-ui;background:#f2f4f3;color:#213335;max-width:1000px;margin:30px auto;padding:20px}article{background:white;padding:20px;margin:18px 0;border:1px solid #ccd5d1;border-radius:10px}table{border-collapse:collapse;width:100%}td,th{text-align:left;border-bottom:1px solid #dae0dd;padding:6px}small{font-size:14px;color:#78674d}p{margin:10px 0}a{color:#35676b}</style><h1>原73件凡品 · 两次强化补齐</h1><p>27武器、28防具、18法器。此前因缺少良品参照而留空。本次逐件列当前、强化1、强化2，材料与费用沿现有配置。</p><p>9件主状态法器拟每次强化加1层；其他装备的附带状态、消耗、命中、触发条件、内部间隔保持。无周期防护的防具不补新回复。特例确认后接入。</p><p><a href="../../../docs/fanpin-enhancement-completion.md">完整说明与总表</a> · <a href="../../../docs/sources/fanpin-enhancement-completion-20261118.json">结构化方案</a></p>'''
    if plan['status']=='confirmed':
        page=page.replace('9件主状态法器拟每次强化加1层','9件主状态法器每次强化加1层').replace('特例确认后接入。','用户已确认并接入；铁剑按最新修正为9→11→13。')
    batch.stage(OUT/'index.html', page+''.join(cards),encoding='utf-8')

def main():
    plan=make_plan();write(SOURCE,plan);render(plan)
    config=read('data/equipment/enhancement_recipes.json')
    for row in plan['items']: config['recipes'][row['id']]=recipe_for(row,config['recipes'][row['id']])
    write(OUT/'proposed-recipes.json',config)
    print(json.dumps(plan['counts'],ensure_ascii=False))

if __name__ == '__main__':
    main()
    batch.finish(cli)
