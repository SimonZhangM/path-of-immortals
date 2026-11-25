"""Documentation-only enhancement preprocessing. Never writes runtime data."""
import hashlib
import json
import math
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
HASHES = {}

def read(path):
    raw = (ROOT / path).read_bytes()
    HASHES[path] = hashlib.sha256(raw).hexdigest()
    return json.loads(raw.decode('utf-8-sig'))

all_items = read('data/maps/inventory_items.json')
items = [x for x in all_items if x['category'] in ['weapon', 'armor', 'artifact']]
byid = {x['id']: x for x in items}
recipes = read('data/equipment/enhancement_recipes.json')['recipes']
prices = read('data/shops/item_base_prices.json')['prices']
decisions = read('docs/sources/enhancement-decisions.json')
numeric_revision = read('docs/sources/combat-values-halving.json')
integer_exception_accepted = decisions['E02']['status'] == 'confirmed'
warm_jade_values = decisions['E03']['confirmed_values'] if decisions['E03']['status'] == 'confirmed' else None
guide_values = decisions['E06']['confirmed_values'] if decisions.get('E06', {}).get('status') == 'confirmed' else None
scaled_warm = numeric_revision['enhancement_attributes']['base.map_item.warm_jade']
warm_jade_values = dict(warm_jade_values, hp=scaled_warm['effects.0.value'], stamina=scaled_warm['effects.1.value']) if warm_jade_values else None
assert decisions['E07']['status'] == decisions['E08']['status'] == 'confirmed'
materials = sum((read(p) for p in ['data/maps/minerals.json', 'data/maps/enemy_materials.json', 'data/maps/enhancement_materials.json']), [])
mat = {x['id']: x for x in materials}
planned_materials = read('docs/sources/enhancement-planned-materials.json')
planned_ids = {x['id'] for x in planned_materials}
assert not planned_ids.intersection(mat), 'Move integrated materials out of the planned catalog'
mat.update({x['id']: x for x in planned_materials})

def iid(s): return 'base.map_item.' + s
def mid(s): return 'base.material.' + s
def fmt(v): return f'{v:g}' if isinstance(v, (int, float)) else str(v)
def up(v): return math.ceil(v - 1e-9)
def nearest(v): return math.floor(v + 0.5)

GROUPS = {
    '金属': ['cutiekuang', 'chitongkuang', 'jingtiekuang'],
    '木藤': ['yingmu'],
    '石质': ['jianshi'],
    '纤维': ['cumabu'],
    '皮革': ['shupi'],
    '法器通用': ['culingyu'],
}

# Explicit documentation proposals, not runtime elemental tags or recipes.
SPECIAL_GROUPS = {
    '木藤补强': (['biyetengling_rentengxu', 'biyetengling_tengpi'], '灵性藤材补强木藤结构'),
    '纤维补强': (['huizhu_silk', 'yanfu_silk', 'biyetengling_rentengxu', 'biyetengling_tengpi'], '怪物蛛丝与灵性藤纤维仅走特殊掉落路线；低品阶不能用于高品阶主装'),
    '皮革补强': (['shanlang_hide', 'cslz_hide', 'xiwenlingyuan_shuiwenyuanpi', 'yanbilingyuan_yanwenyuanpi'], '怪物／灵物兽皮仅走特殊掉落路线，品阶不低于主装'),
    '石质补强': (['taibeishiling_yanke', 'taibeishiling_yanjicu', 'taibeishiling_shiquan'], '灵性石料补强石质主体'),
    '金属穿刺武器': (['lanlinglingsun_sunhui'], '坚硬灵性喙材用于穿刺部位补强'),
    '金属斩击武器': (['qingfenglingtang_qingfenglianzhi'], '灵性镰肢用于刃部补强'),
    '金属钝击武器': (['yanbilingyuan_yanyuanzhanggu', 'yanbilingyuan_yanyuanbigu'], '灵性骨材用于承力和冲击部位补强'),
    '金属防具': (['qingfenglingtang_qingtangjiake'], '灵性甲壳用于承伤结构补强'),
    '攻击法器': (['qingfenglingtang_qingfenglianzhi', 'taibeishiling_yanjicu'], '按攻击用途提供灵性耗材，不改变原攻击属性'),
    '恢复法器': (['biyetengling_huichunya', 'biyetengling_xulubao', 'yanbilingyuan_shanlingguo'], '按恢复用途提供灵性耗材，不新增恢复种类'),
    '防护法器': (['taibeishiling_yanke', 'qingfenglingtang_qingtangjiake'], '按防护用途提供灵性耗材，不改变护盾机制'),
    '功能法器': (['biyetengling_biwenlingye', 'lanlinglingsun_guixiweiyu'], '按功能用途共用灵性耗材；不视为素材已有独立战斗功能'),
}
QUALITY_RANK = {'下品': 0, '凡品': 1}

def material_quality(id):
    # The existing catalog derives this mortal beast material from its source enemy.
    return mat[id].get('quality', '下品' if id == mid('cslz_hide') else '')

def basic_options(r, group):
    factor = 1 if r['quality'] == '下品' else 2
    if group != '金属':
        return [{'material_id':mid(x), 'kind':'basic', 'count_each_stage':2*factor} for x in GROUPS[group]]
    # Copper for elemental conduction; iron for unaligned/metal/earth structure.
    copper = (r['category']=='armor' and r.get('armor_type')=='灵甲') or (r['category']=='weapon' and r.get('element') in ['base.element.fire','base.element.water','base.element.wood','base.element.wind','base.element.thunder'])
    return [{'material_id':mid('cutiekuang'), 'kind':'basic', 'count_each_stage':4*factor},
            {'material_id':mid('chitongkuang' if copper else 'jingtiekuang'), 'kind':'basic', 'count_each_stage':(2 if copper else 3)*factor}]

def special_group(r, group):
    if r['category'] == 'artifact':
        return {'attack':'攻击法器', 'recovery':'恢复法器', 'defense':'防护法器', 'utility':'功能法器'}[r['artifact_role']]
    # This revision changes basic consumables only, preserving existing special options.
    if r['id'] in [iid('t01_0048'), iid('t01_0053'), iid('t01_0062')]: return '木藤补强'
    if group != '金属': return group + '补强'
    if r['category'] == 'armor': return '金属防具'
    return '金属' + r['damage_type'] + '武器'

# Material compatibility is a proposal. Equipment auxiliary groups stay separate.
ARMOR_GROUPS = {
    '纤维': ['coarse_cloth_armor', 't01_0014', 't01_0015', 't01_0055', 't01_0056', 't01_0059', 't01_0062', 't01_0063', 't01_0066', 't01_0070', 't01_0074', 't01_0079', 't01_0080', 't01_0082'],
    '皮革': ['t01_0060', 't01_0064', 't01_0068', 't01_0072', 't01_0078'],
    '木藤': ['round_wood_shield', 't01_0071', 't01_0075', 't01_0077'],
    '金属': ['t01_0011', 'old_iron_helmet', 't01_0016', 't01_0017', 't01_0057', 't01_0058', 't01_0061', 't01_0065', 't01_0067', 't01_0069', 't01_0073', 't01_0076', 't01_0081'],
}
armor_groups = {iid(id): group for group, ids in ARMOR_GROUPS.items() for id in ids}
assert len(armor_groups) == 36

def material_group(r):
    if r['category'] == 'artifact': return '法器通用'
    if r['category'] == 'armor': return armor_groups[r['id']]
    sub = r['subcategory']
    if sub == '弓': return '木藤'
    if sub == '印' or r['id'] == iid('t01_0045'): return '石质'
    if sub == '鞭': return '皮革'
    return '金属'

REFERENCE_PAIRS = {
    'qingshi_short_sword': 't01_0028', 't01_0002': 't01_0031', 't01_0003': 't01_0034',
    'hunting_bow': 't01_0037', 't01_0005': 't01_0040', 't01_0006': 't01_0054',
    'short_iron_hammer': 't01_0044', 't01_0008': 't01_0046', 't01_0009': 't01_0048',
    'coarse_cloth_armor': 't01_0055', 't01_0011': 't01_0057', 'old_iron_helmet': 't01_0061',
    'round_wood_shield': 't01_0075', 't01_0014': 't01_0064', 't01_0015': 't01_0068',
    't01_0016': 't01_0065', 't01_0017': 't01_0069',
    't01_0019': 't01_0083', 't01_0020': 't01_0084', 't01_0021': 't01_0085',
}
REFS = {iid(k): iid(v) for k, v in REFERENCE_PAIRS.items()}
CONFIRMED = {iid(x) for x in ['t01_0005', 'hunting_bow', 't01_0006', 'coarse_cloth_armor']}
STATUS_ARTIFACTS = {iid(f't01_{n:04}') for n in [88,90,91,92,93,97,99,100]}
FUNCTIONS = {iid('t01_0098'), iid('training_guide_stone')}

def attributes(r):
    result = []
    if r['id'] == iid('training_guide_stone'):
        result.append(('base_stamina_cost', '每次消耗体力', r['base_stamina_cost'], False))
    if r['category'] == 'weapon' or r.get('base_damage', 0) > 0:
        result.append(('base_damage', '基础伤害', r['base_damage'], True))
    if r.get('armor_capacity', 0) > 0:
        result.append(('armor_capacity', '护甲上限', r['armor_capacity'], False))
    for i, e in enumerate(r.get('effects', [])):
        kind = e['effect']
        if kind == 'restore_armor':
            key = 'armor_gain' if r['category'] == 'armor' else f'effects.{i}.value'
            result.append((key, '恢复护甲', e['value'], True))
        if kind == 'restore_capped':
            label = {'hp':'气血','stamina':'体力','spirit':'灵力'}[e['resource']]
            result.append((f'effects.{i}.value', '恢复'+label, e['value'], True))
        if kind == 'barrier': result.append((f'effects.{i}.value', '生成灵盾', e['value'], True))
    return result

rows = []
for r in items:
    group = material_group(r)
    quality = r['quality']
    special_route = special_group(r, group)
    special_ids = [mid(x) for x in SPECIAL_GROUPS[special_route][0]
                   if QUALITY_RANK.get(material_quality(mid(x)), -1) >= QUALITY_RANK[quality]]
    refined_ids = [mid('lingyu')] if r['category'] == 'artifact' else []
    basic_count = 2 if quality == '下品' else 4
    basics = basic_options(r, group)
    material_options = basics + [
        {'material_id': id, 'kind': kind, 'count_each_stage': count}
        for ids, kind, count in [(special_ids, 'special_drop', 1), (refined_ids, 'refined_general', 2)]
        for id in ids]
    cd = r['cooldown']
    cooldowns = [round(cd-d, 3) if cd else 0 for d in [0, .2, .5]]
    notes = []
    issues = []
    if quality == '凡品': issues.append('H01凡品待良品参照')
    if r['id'] == iid('warm_jade'):
        if warm_jade_values:
            notes.append('E03原确认双恢复值按本轮减半为气血3→3→4、体力4→4→5；恢复上限2/3保持')
        else:
            issues.append('E03双资源无同用途参照')
    if r['id'] in STATUS_ARTIFACTS: issues.append('E04状态主效果')
    if r['id'] == iid('t01_0098'): issues.append('E05驱散层数')
    if r['id'] == iid('training_guide_stone'):
        if guide_values:
            notes.append('E06于2026-11-15更新单次耗体2→3→4，CD3→2.8→2.5秒；收益按实际支付资源计算')
        else:
            issues.append('E06修炼与任务资格')
    if any('cooldown' in e for e in r.get('effects', [])):
        notes.append('保留效果内部触发CD；只缩短物品主CD')
    if r['category'] == 'armor' and r.get('armor_gain', 0) == 0:
        notes.append('原本不回甲，不新增恢复')
    if r['id'] == iid('t01_0094'):
        notes.append('被动提供10护甲上限，已查通用承载逻辑；非空效果异常，无主CD')
    if r['id'] == iid('t01_0019'):
        notes.append('仍只恢复至2/3上限；参照回春佩可回满，不复制其上限机制')
    data = []
    reference = byid.get(REFS.get(r['id'], ''))
    for key, label, value, rate in attributes(r):
        a = b = None
        ratios = None
        if r['id'] in CONFIRMED:
            stages = recipes[r['id']]['stages']
            a, b = [s['attributes'][key] for s in stages]
        elif r['id'] == iid('warm_jade') and warm_jade_values:
            resource = r['effects'][int(key.split('.')[1])]['resource']
            assert warm_jade_values[resource][0] == value
            a, b = warm_jade_values[resource][1:]
        elif r['id'] == iid('training_guide_stone') and guide_values:
            assert guide_values['stamina_cost'][0] == value
            a, b = guide_values['stamina_cost'][1:]
        elif quality == '下品' and reference:
            target = next(x[2] for x in attributes(reference) if x[1] == label)
            if rate:
                old_rate, next_rate = value/cd, target/reference['cooldown']
                a = max(value, nearest((old_rate+next_rate)*.5*cooldowns[1]))
                b = max(a, up(next_rate*1.05*cooldowns[2]))
            else:
                a = max(value, nearest((value+target)*.5))
                b = max(a, up(target*1.05))
        if reference and b is not None:
            target = next(x[2] for x in attributes(reference) if x[1] == label)
            ratio = (b/cooldowns[2])/(target/reference['cooldown']) if rate else b/target
            ratios = round(ratio,4)
            if r['id'] not in CONFIRMED and ratio > 1.20+1e-9 and not numeric_revision:
                if not integer_exception_accepted: issues.append('E02小整数进位过冲')
                notes.append(f'{label}二次比参照'+('单位时间量' if rate else '上限')+f'高{(ratio-1)*100:.1f}%；'+('E02已确认保留整数、允许小值单项多1点' if integer_exception_accepted else '仅候选，不能称略超'))
        data.append({'key':key,'label':label,'values':[value,a,b],'periodic':rate,'second_vs_reference_ratio':ratios})
    # Keep the prepared halved candidates; later confirmed item revisions take precedence.
    for attr in data:
        authored = numeric_revision['enhancement_attributes'][r['id']].get(attr['key'])
        if r['id'] == iid('training_guide_stone') and guide_values:
            authored = guide_values['stamina_cost']
        if authored is not None:
            assert authored[0] == attr['values'][0], (r['name'], attr['key'])
            attr['values'] = authored
            attr['second_vs_reference_ratio'] = None
    has_confirmed_values = r['id'] in CONFIRMED or (r['id'] == iid('warm_jade') and warm_jade_values is not None) or (r['id'] == iid('training_guide_stone') and guide_values is not None)
    status = '逐件确认数值已接入' if has_confirmed_values else ('待特例' if issues and quality=='下品' else '待良品；材料与CD已接预览' if quality=='凡品' else '按共用策略批量接入')
    rows.append({'id':r['id'],'name':r['name'],'quality':quality,'category':r['category'],
        'auxiliary_group':r.get('damage_type') if r['category']=='weapon' else r['subcategory'] if r['category']=='armor' else r['artifact_role'],
        'status':status,'attributes':data,'cooldowns':cooldowns,'reference_id':reference['id'] if reference else None,
        'reference_name':reference['name'] if reference else None,
        'material_group':group,'basic_material_ids':[o['material_id'] for o in basics],
        'planned_basic_material_ids':[o['material_id'] for o in basics if o['material_id'] in planned_ids],
        'basic_count_each_stage':None if group=='金属' or not basics else basic_count,'special_count_each_stage':1,
        'special_material_ids':special_ids, 'special_group':special_route,
        'special_status':'E07规则已确认；名单为授权批量整理的文档草案，非运行配方',
        'refined_material_ids':refined_ids, 'refined_count_each_stage':2 if refined_ids else None,
        'material_options':material_options,
        'fees':[2,4] if quality=='下品' else [4,8],
        'issues':list(dict.fromkeys(issues)), 'notes':notes,'preserved_source':r})

assert len(rows)==95 and len({r['id'] for r in rows})==95
assert Counter(r['category'] for r in rows)=={'weapon':36,'armor':36,'artifact':23}
assert all(v is None for r in rows if r['quality']=='凡品' for a in r['attributes'] for v in a['values'][1:])
assert all(id in mat for r in rows for id in r['basic_material_ids'])
whips = [r for r in rows if r['category']=='weapon' and r['preserved_source']['subcategory']=='鞭']
assert len(whips)==4 and all(r['basic_material_ids']==[mid('shupi')] for r in whips)
assert next(r for r in rows if r['id']==iid('t01_0062'))['basic_material_ids']==[mid('cumabu')]
assert all(r['basic_material_ids']==[mid('shupi')] for r in rows if r['material_group']=='皮革')
assert all(mid('shupi') not in r['special_material_ids'] for r in rows)
for r in rows:
    assert r['special_material_ids']
    assert all(QUALITY_RANK[material_quality(id)] >= QUALITY_RANK[r['quality']] for id in r['special_material_ids'])
    assert all(o['material_id'] in mat and o['count_each_stage'] > 0 for o in r['material_options'])
    assert len({o['material_id'] for o in r['material_options']}) == len(r['material_options'])
    assert (mid('lingyu') in r['refined_material_ids']) == (r['category'] == 'artifact')
    assert mid('lingyu') not in r['basic_material_ids']
    assert not any(id in r['basic_material_ids'] for id in [mid('huizhu_silk'),mid('yanfu_silk'),mid('shanlang_hide'),mid('cslz_hide')])
    assert not (mid('chitongkuang') in r['basic_material_ids'] and mid('jingtiekuang') in r['basic_material_ids'])
assert sum(r['id'] in CONFIRMED for r in rows)==4
if warm_jade_values:
    warm_jade_row = next(r for r in rows if r['id'] == iid('warm_jade'))
    assert [a['values'] for a in warm_jade_row['attributes']] == [warm_jade_values['hp'], warm_jade_values['stamina']]
    assert warm_jade_row['cooldowns'] == warm_jade_values['cooldown']
    assert all(e['cap_numerator'] == 2 and e['cap_denominator'] == 3 for e in warm_jade_row['preserved_source']['effects'])
if guide_values:
    guide_row = next(r for r in rows if r['id'] == iid('training_guide_stone'))
    assert guide_row['attributes'][0]['values'] == guide_values['stamina_cost']
    assert guide_row['cooldowns'] == guide_values['cooldown']
    assert guide_row['preserved_source']['quest_item'] and guide_row['preserved_source']['quest_until_realm'] == 1
for r in rows:
    assert all(v>=0 for v in r['cooldowns'])
    for a in r['attributes']:
        if a['values'][1] is not None: assert a['values'][0]<=a['values'][1]<=a['values'][2]
for path,digest in HASHES.items(): assert hashlib.sha256((ROOT/path).read_bytes()).hexdigest()==digest
payload={'status':'lower_quality_integrated_higher_quality_deferred','date':'2026-11-15','higher_quality_decision':'凡品主数值留空，等待良品装备，不推算虚拟基准',
         'input_sha256':HASHES,'counts':dict(Counter(r['quality'] for r in rows)),'rows':rows}
(HERE/'enhancement-preprocessed.json').write_text(json.dumps(payload,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')

lines=['# 强化批量预处理清单', '', '2026-11-15。**22件下品及95件材料／费用已按用户授权接入运行；73件凡品主数值留空。本文生成器只更新文档。**', '',
       '**基础材料补齐：**熟皮已使用用户WebP接入普通商铺杂货·皮革，买3／卖1灵石；供全部4种鞭及5件皮质防具共用，下品每次2份／凡品4份，两阶段相同。木纹冠基础料为粗麻布。熟皮是直接售卖的加工基础料，不增玩家鞣制步骤，不是掉落材料；材料已可购买，下品强化执行已接，原特殊材料选项保持。', '',
       '**本轮更新：**运行基础数值已按用户要求减半；本表既有首次／二次候选也逐值减半取整，不在新基数上重新拟一条成长曲线。凡品强化数值仍留空。[下品／凡品基础前后对照](combat-values-halving.md)。材料更新为按矿石分别计数、赤铜／精铁按主装互斥；掉落品仅作特殊料；灵玉改2份。', '',
       '第1项已确认：凡品强化主数值全部留空，等待良品装备设计完成；不得使用虚拟良品或统一倍率填满。材料映射、现行基础数值、保留项及已确认CD可以先整理。', '',
       '[现行规则](equipment-star-enhancement-design.md) · [95件结构化草案与源数据哈希](sources/enhancement-preprocessed.json) · [文档生成脚本](sources/enhancement_preprocess.py)', '',
       '## 一、批量口径与边界', '',
       '- 95件全部列入：36武器、36防具、23法器；没有把法器四类标签当成统一数值倍率。',
       '- 当前已确认值为匕首2→3→5、猎弓7→10→13、长枪12→15→19；粗布甲上限4→5→6、恢复2→3→3。温玉佩气血3→3→4、体力4→4→5。导引石按2026-11-15新答复耗体2→3→4，CD3→2.8→2.5秒。',
       '- 历史普通候选以参照每秒量和减CD制定；本轮直接对上次表的对应属性除以2后四舍五入，不再套公式二次计算。新增物品或日后调整须另行更新候选账本，凡品不因本次缩放补造强化值。',
       '- 二次105%是本稿为“略超”采用的测算参数，不是用户逐项确认。第2项E02已确认：低值护具保留整数，允许二次单项比高一品多1点；5件归入普通批量草案，粗布甲不改。不代表实战平衡已验证。',
       '- 每秒量仅比较基础效果能力，不含消耗约束、护甲减免、命中、状态、恢复上限或组合收益，不冒称实战DPS或等价换装。',
       '- 主CD累计-0.2／-0.5不变；无主CD仍为0。概率、状态层数、效果内部CD、恢复上限比例、触发条件不缩放。双方消耗／防护按本次规则减半，粗布甲套装上限和回甲加成也减半；原有额外体力恢复不扩大范围。',
       '- 原本不回甲的防具不补出恢复；护心镜被动护甲上限随防护统一缩为5，但因凡品仍暂不定强化值。', '',
       '## 二、基础材料组（草案）', '', '| 组 | 单次任选一种 | 获取／定价注意 |', '|---|---|---|']
for group, ids in GROUPS.items():
    names='、'.join(mat[mid(x)]['name'] for x in ids) or '暂无非掉落基础材料；只用适配兽皮特殊路线'
    unavailable=[mat[mid(x)]['name'] for x in ids if mid(x) not in prices]
    note='缺现价：'+ '、'.join(unavailable)+'，不按0估价' if unavailable else '已有价格；具体来源见材料目录'
    if any(mid(x) in planned_ids for x in ids):
        note='计划材料，未接运行商品；状态以计划定义为准'
    lines.append(f'| {group} | {names} | {note} |')
lines += ['', '木料、石料、粗麻布、熟皮、粗灵玉下品每次2份／凡品4份；灵玉精炼路线固定2份。矿石分别计数：粗铁矿4／8、赤铜矿2／4、精铁矿3／6（依次下品／凡品），两阶段相同。手工费仍下品首次2、二次4，凡品首次4、二次8。每次仅一种且足量，不混合。', '',
          '熟皮共用于皮鞭、藤鞭、雷鞭、荆鞭，以及皮帽、皮护臂、皮护腿、皮护肩、束甲带；藤／荆鞭用来缠绕和补强连接处，不改变鞭身材质。木纹冠基础料为粗麻布，仅改耗材，不改变装备甲型／战斗属性。熟皮已在普通商铺杂货·皮革售卖，不套装备月度单件库存；[正式材料定义](../data/maps/enhancement_materials.json)，图片item-cailiao-pige-shupi.webp。', '',
          '矿石分工草案：主工艺为金属时，火／水／木／风／雷属性武器和灵甲走赤铜导灵路线，无属性／金／土属性武器及其他金属防具走精铁承力路线。例如赤纹剑用赤铜，精铁匕用精铁。每件只出现赤铜／精铁其中一种，同时保留粗铁矿较高用量替代。石印、木弓等仍按原主材质，不因属性变成金属配方。现有目录没有“铜铁矿”，本稿不新增此材料。', '',
          '法器通用组沿最新宗门材料规则；复合材质只指定一个主工艺组。材质不明确的灵纹冠、盾、护具按现有名称、甲型与文案先归组，属于可修订草案。', '',
          '**特殊掉落每次1份：**按材质／核心用途适配且材料品阶不低于主装，不限七系元素。怪物／灵物掉落只能走特殊路线，灰蛛丝／岩腹蛛丝、山狼皮／厚鬃皮均移出基础组；下品掉落仅适配下品，凡品掉落可适配两档。厚鬃皮按现有来源赤鬃獠猪的凡人境界解析为下品，其他未知品阶不放行。熟皮是新增非掉落基础材料，与这些兽皮分开记录。', '',
          '**灵玉最新用量覆盖第6项旧答复：**粗灵玉下品2／凡品4份，灵玉两档均2份，买价仍6／12。本次工艺材料购买成本：下品粗灵玉12／灵玉24，凡品均24；灵玉当前不再有价格优势，保留玩家指定的2份，不擅改价格或另加效果。不含装备辅材与手工费。', '',
          '### 特殊掉落适配名单（批量草案）', '',
          '共用口径已确认；下表是按该口径授权批量整理的适配设计，不代表现有材料已具备这些加工效果或游戏已接入。金属装备的牙喙／甲壳／骨材按补强用途替代，不是将其标成矿石。复合装备仍只选择一种材料。', '',
          '| 适配组 | 每次任选1份（须满足品阶） | 设计依据 |', '|---|---|---|']
for route, (ids, reason) in SPECIAL_GROUPS.items():
    lines.append(f"| {route} | {'、'.join(mat[mid(x)]['name']+'（'+material_quality(mid(x))+'）' for x in ids)} | {reason} |")
lines += ['', '来源沿用怪物／灵物现有掉落定义；部分灵物尚未布置可刷节点，不能当作稳定来源。皮革组基础材料熟皮已可在普通商铺购买；未定价掉落材料不按零成本计算，不改现有掉率或投放。', '',
          '### 按装备展开的材料候选', '',
          '以下每项候选均为一次强化独立需求，两次强化用量相同；任选一种且单种足量，禁止混合。凡品属性虽留空，材料可先整理，不表示已开放强化。', '',
          '| 装备 | 基础路线 | 特殊掉落路线 | 精炼通用路线 |', '|---|---|---|---|']
for r in rows:
    base = '／'.join(mat[o['material_id']]['name']+f"×{o['count_each_stage']}"+('（待接入）' if o['material_id'] in planned_ids else '') for o in r['material_options'] if o['kind']=='basic') or '—（无基础料）'
    special = '／'.join(mat[id]['name'] for id in r['special_material_ids']) + '（任选1份）'
    refined = '／'.join(mat[id]['name'] for id in r['refined_material_ids']) + '（2份）' if r['refined_material_ids'] else '—'
    lines.append(f"| {r['name']} | {base} | {special} | {refined} |")
lines += ['', '## 三、逐件预处理', '', '数值顺序均为未强化→首次→二次。“—”表示待定。材料栏是本稿主工艺组；每件替代名单见上表。', '']
for cat,label in [('weapon','武器36件'),('armor','防具36件'),('artifact','法器23件')]:
    lines += [f'### {label}', '', '| ID后缀／名称 | 品阶 | 主属性 | 主CD（秒） | 基础材料组 | 参照／状态 |', '|---|---|---|---|---|---|']
    for r in rows:
        if r['category']!=cat: continue
        attrs='；'.join(a['label']+' '+ '→'.join('—' if x is None else fmt(x) for x in a['values']) for a in r['attributes'])
        if not attrs:
            attrs='；'.join(e.get('status','')+' '+fmt(e.get('value','')) for e in r['preserved_source'].get('effects',[]))+'（强化待定）'
            if r['preserved_source'].get('training'): attrs='修炼／突破时每次消耗体力3；强化效果待定'
        ref=(r['reference_name']+'；' if r['reference_name'] else '')+r['status']
        if r['issues']: ref+='；'+','.join(r['issues'])
        lines.append(f"| {r['id'].removeprefix('base.map_item.')}／{r['name']} | {r['quality']} | {attrs} | {'→'.join(fmt(v) for v in r['cooldowns'])} | {r['material_group']} | {ref} |")
    lines.append('')
lines += ['## 四、需要单独处理的项目队列', '',
          '| 顺序 | 议题 | 范围与处理状态 |', '|---|---|---|',
          '| H01 | 凡品缺良品参照 | 已确认：全部留空。相关法器也不提前定层数；只准备机制问题。 |',
          '| E02 | 下品小值护具整数跳幅 | 已确认保持整数，允许小值单项比高一品多1点；5件并入普通批量草案，不改粗布甲。 |',
          '| E03 | 温玉佩双资源参照 | 已确认后本轮缩放：气血3→3→4、体力4→4→5，CD6→5.8→5.5，上限2/3保持；强化值已接入执行。 |',
          '| E04 | 状态为主的8法器 | 青木铃、火灵珠、坤土珠、逐风旗、引雷珠、枯脉瓶、锁雷环、蕴雷铃；按H01延期至良品设计后，届时再确认复杂机制，当前不发题、不定层数。 |',
          '| E05 | 清风拂 | 驱散2层：不是立即净化2个状态。按H01延期至良品设计后，当前不发题、不定强化层数。 |',
          '| E06 | 导引石 | 2026-11-15单次耗体更新为2→3→4，CD3→2.8→2.5秒；实际支付资源计成长，强化值已接入执行。 |',
          '| E07 | 特殊材料适配口径 | 第5项已确认材质／核心用途与品阶匹配，不要求元素相同；95件名单已从文档批量接入运行配方。 |',
          '| E08 | 两种玉料价格与用途重叠 | 最新覆盖：粗灵玉基础2／4份、灵玉精炼通用2份，买价6／12不变；当前灵玉无价格优势，按用户指定保留。 |', '',
          '当前运行护甲容量为整数（ItemData.armor_capacity）。本轮统一减半后仍保留整数，不因某阶段取整后持平而擅自补1点；粗布甲等旧确认绝对值均随本次缩放。']
lines += ['',
          '## 五、实施落点与验证边界', '',
          '已由tools/build_enhancement_recipes.py将22件下品与95件材料费用写入data/equipment/enhancement_recipes.json；以unit_id记录阶段，解析单件有效属性，原子提交辅装备／工艺料／手工费／阶段，并贯通存档、仓库、售卖、战斗、修炼与突破。UI仅显示有效属性与发出命令，不能直接改共享物品定义。已验证旧档默认0、同名阶段隔离、失败不扣资源、满级拒绝及阶段角标；执行与界面记录见PROJECT_PROGRESS。', '',
          '本生成器只写文档，覆盖95件／唯一ID／材料引用／数值缩放／凡品空值／源哈希检查；基础数据减半由独立迁移脚本完成，强化运行配置由build_enhancement_recipes.py导出并支持--check核对，验证见项目进度。未声称实战难度已平衡，真实存档不直接改写。']
(ROOT/'docs/enhancement-batch-preprocess.md').write_text('\n'.join(lines)+'\n',encoding='utf-8')
print(json.dumps({'count':len(rows),'qualities':payload['counts'],'status_counts':dict(Counter(r['status'] for r in rows)),
                  'integer_exception_accepted':integer_exception_accepted,
                  'runtime_inputs_unchanged':True},ensure_ascii=False))
