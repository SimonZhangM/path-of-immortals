"""Populate internal material metadata for the current reviewed equipment definitions.

Only material_tags is written. Existing gameplay/UI tags remain untouched.
The generated plan records the basis of each annotation for later art review.
"""
from __future__ import annotations
import json
from pathlib import Path

from content_build import batch, options

if __name__ == '__main__':
    cli = options(historical=True)

ROOT = Path(__file__).resolve().parents[1]

# These are material classifications, not new inventory resources or recipes.
MATERIALS = [
    ('cloth', '布', '织物', '轻甲'), ('leather', '皮', '皮革', '轻甲'),
    ('wood', '木', '木材', '轻甲'), ('silk', '丝', '织物', '轻甲'), ('fiber', '纤维', '纤维', '轻甲'),
    ('iron', '铁', '金属', '重甲'), ('steel', '钢', '金属', '重甲'), ('copper', '铜', '金属', '重甲'),
    ('metal', '金属', '金属', '重甲'), ('rattan', '藤', '藤材', '重甲'), ('stone', '石', '石材', '重甲'),
    ('jade', '玉', '玉石', '灵甲'), ('crystal', '晶石', '晶石', '灵甲'),
    ('spirit_silk', '灵蚕丝', '织物', '灵甲'), ('enchanted_cloth', '导灵法布', '织物', '灵甲'),
    ('spirit_wood', '灵纹木', '木材', '灵甲'), ('spirit_alloy', '御灵合金', '金属', '灵甲'),
    ('pottery', '陶', '陶瓷', ''), ('porcelain', '瓷', '陶瓷', ''), ('keratin', '角质', '角质', ''),
    ('bone', '骨', '骨材', ''), ('tooth', '齿', '齿材', ''), ('feather', '羽', '羽毛', ''),
    ('fur', '毛', '毛发', ''), ('scales', '鳞', '鳞片', ''), ('shell', '甲壳', '甲壳', ''),
    ('membrane', '皮膜', '皮膜', ''), ('spider_silk', '蛛丝', '丝纤', ''),
    ('plant_tissue', '植物组织', '植物组织', ''), ('animal_tissue', '生物组织', '生物组织', ''),
    ('spirit_energy', '灵力', '非实体', ''), ('soil', '土', '土质', ''),
    ('herb', '药草', '植物', ''),
]
CATALOG = {'base.material_type.' + key: {'name': name, 'family': family, 'armor_type': armor}
           for key, name, family, armor in MATERIALS}
MATERIAL_IDS = {entry['name']: key for key, entry in CATALOG.items()}
ARMOR_MATERIALS = {
    '雷纹法袍': '导灵法布 灵蚕丝', '雷纹冠': '御灵合金 玉 丝', '水纹冠': '御灵合金 玉 丝', '风纹冠': '御灵合金 玉 丝',
    '雷纹护臂': '御灵合金', '雷纹护腿': '御灵合金 皮', '灵丝腰带': '灵蚕丝',
    '润脉腰带': '导灵法布', '引灵法衣': '导灵法布', '玄纱巾': '灵蚕丝 金属',
    '听雨袖': '导灵法布 灵蚕丝', '听雨袍': '导灵法布 灵蚕丝', '雨纹护腿': '灵蚕丝 玉',
}


def read(path):
    return json.loads(batch.read_text(ROOT / path, encoding='utf-8'))


def write(path, data):
    batch.stage(ROOT / path, json.dumps(data, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')


# Existing names, authored descriptions and artwork. Broad metal/mineral labels
# deliberately avoid inventing an exact alloy or gem where none is established.
PLAYER = {
    '青石短剑': '金属', '铁刀': '铁', '柴斧': '铁 木', '猎弓': '木 纤维',
    '匕首': '金属', '长枪': '铁 木', '短柄铁锤': '铁 木', '石印': '石', '皮鞭': '皮',
    '铁剑': '铁', '赤纹剑': '金属', '寒水剑': '金属', '钢刀': '钢', '金纹刀': '金属',
    '赤焰刀': '金属', '开山斧': '铁 木', '金刚斧': '金属 木', '厚土斧': '金属 木',
    '桑木弓': '木 纤维', '水纹弓': '木 纤维', '雷纹弓': '木 纤维', '精铁匕': '铁',
    '风刃匕': '金属', '青木枪': '金属 木', '雷纹枪': '金属 木', '炎纹锤': '金属 木',
    '石骨锤': '石 木', '镇土印': '石', '雷纹印': '石', '藤鞭': '藤', '雷鞭': '皮 金属',
    '刺血匕': '金属', '震骨锤': '金属 木', '清风印': '石', '荆鞭': '藤 木', '赤焰枪': '金属 木',
    '粗布甲': '布', '铁甲': '铁', '旧铁盔': '铁', '木圆盾': '木', '布护臂': '布',
    '布护腿': '布', '铁护臂': '铁', '铁护腿': '铁', '皮护甲': '皮', '铁腕甲': '铁', '水纹衣': '布',
    '札甲': '铁 皮', '赤铜甲': '铜', '雷纹法袍': '布 丝', '皮帽': '皮', '铁盔': '铁',
    '雷纹冠': '金属 玉 丝', '水纹冠': '金属 玉 丝', '风纹冠': '金属 玉 布', '皮护臂': '皮', '水纹护臂': '布',
    '雷纹护臂': '金属', '皮护腿': '皮', '铁胫甲': '铁', '水纹护腿': '布',
    '藤甲护腿': '藤', '皮护肩': '皮', '听雨袍': '导灵法布 灵蚕丝', '雨纹护腿': '灵蚕丝 玉', '木纹护肩': '藤 皮', '灵丝腰带': '丝',
    '包铁木盾': '木 铁', '铁盾': '铁', '水纹盾': '木', '束甲带': '铁 皮',
    '燎火护臂': '布', '雷纹护腿': '金属 皮', '炎纹护肩': '金属', '润脉腰带': '布',
    '温玉佩': '玉', '回春玉': '玉', '养息珠': '玉 金属', '聚灵珠': '晶石 金属',
    '回春佩': '玉', '行气珠': '玉', '聚元环': '玉 金属', '调息玉': '玉',
    '金光镜': '金属', '青木铃': '铜 玉', '寒水珠': '晶石', '火灵珠': '晶石',
    '坤土珠': '玉 金属', '逐风旗': '布 木', '引雷珠': '晶石', '护心镜': '铁',
    '复甲环': '玉 金属', '灵盾珠': '晶石', '枯脉瓶': '玉 金属', '清风拂': '丝 木',
    '锁雷环': '晶石 金属', '蕴雷铃': '金属', '导引石': '石',
}

ENEMY = {
    '风息灵核': '生物组织', '纳潮囊': '生物组织', '蓄锋节': '生物组织', '凝锋翅': '甲壳',
    '寒纹喉珠': '灵力', '石灵核': '土 石', '护岩印': '石 灵力', '护境猿心': '生物组织', '岚隼风囊': '生物组织',
    '引啸喉骨': '骨', '鸣冠': '羽', '镇水珠': '石', '鼠皮': '毛', '辨声耳骨': '骨',
    '狼心': '生物组织', '岩雉砂囊': '生物组织', '河鼋脊骨': '骨 甲壳', '祠鼠胆': '生物组织', '回声耳蜗': '骨 皮膜', '灰蛛丝腺': '生物组织',
    '碧纹灵叶': '植物组织', '抽芽': '植物组织', '回春芽': '植物组织', '韧藤须': '藤', '藤皮': '藤', '蓄露苞': '植物组织',
    '祠鼠前爪': '角质', '祠鼠尾骨': '骨', '祠鼠门齿': '齿',
    '赤鬃兽心': '生物组织', '厚鬃皮': '皮 毛', '獠猪铁蹄': '角质', '赤鬃': '毛', '赤鬃獠牙': '齿',
    '河鼋尖喙': '角质', '青壳甲片': '甲壳', '河鼋尾骨': '骨',
    '灰蝠翼爪': '角质', '震鸣囊': '生物组织', '蝠翼膜': '皮膜', '蝠齿': '齿',
    '灰蛛螯牙': '角质', '灰蛛前足': '甲壳', '灰质甲片': '甲壳', '灰蛛丝': '蛛丝', '粘丝囊': '生物组织 蛛丝',
    '归息尾羽': '羽', '岚隼覆羽': '羽', '掠风飞羽': '羽', '隼喙': '角质', '振翎': '羽',
    '穿叶刺': '甲壳', '金锋': '灵力', '青锋镰肢': '甲壳', '青螳甲壳': '甲壳',
    '山狼利爪': '角质', '山狼尖牙': '齿', '山狼皮': '皮 毛',
    '聚土': '土 石', '石拳': '石', '岩棘簇': '石', '岩壳': '石',
    '寒涧吐息': '灵力', '涧息': '灵力', '水纹螈皮': '皮', '水息囊': '生物组织', '溪纹螈尾': '生物组织',
    '护境': '灵力', '护岩': '石 灵力', '连臂重捶': '生物组织', '山灵果': '植物组织',
    '碎岩掌': '生物组织', '岩纹猿皮': '皮 毛', '岩猿臂骨': '骨', '岩猿掌骨': '骨', '震地': '灵力',
    '岩腹螯牙': '角质', '岩腹心囊': '生物组织', '腐毒囊': '生物组织', '岩腹甲片': '甲壳',
    '岩腹蛛丝': '蛛丝', '大蛛丝囊': '生物组织 蛛丝',
    '岩雉硬喙': '角质', '岩雉钩爪': '角质', '青翎': '羽', '爪子': '角质',
}

def expansion_tags(r):
    detail = r['material_detail']
    primary = {'金属': '金属', '石质': '石', '布质': '布', '皮质': '皮', '木质': '木', '玉质': '玉', '陶瓷': '陶'}[r['material_type']]
    if primary == '金属':
        if '铁' in detail: primary = '铁'
        elif '钢' in detail: primary = '钢'
        elif '铜' in detail: primary = '铜'
    if primary == '陶' and '瓷' in detail: primary = '瓷'
    result = [primary]
    # Exact material-detail text distinguishes main body and functional inserts.
    for token, label in [('铁','铁'), ('钢','钢'), ('铜','铜'), ('木','木'), ('玉','玉'), ('藤','藤'),
                         ('布','布'), ('皮','皮'), ('纱','丝'), ('丝线','丝'), ('纤维','纤维'), ('绳','纤维')]:
        if token in detail and label not in result: result.append(label)
    if '金属' in detail and '金属' not in result and not any(x in result for x in ['铁','钢','铜']): result.append('金属')
    return result


def main():
    review = read('output/review/equipment-descriptions-20261118/records.json')
    catalog = read('data/maps/inventory_items.json')
    player = {r['id']: r for r in catalog}
    additions = {'base.map_item.addition_'+r['code']:r for r in read('docs/sources/low-grade-additions-20261118.json')['items']}
    plan = []
    for entry in review['items']:
        group = entry['group']
        row = player[entry['id']] if group == '我方' else read(entry['source'])
        before = dict(row)
        if row['id'] in additions:
            tags = [CATALOG['base.material_type.'+tag]['name'] for tag in additions[row['id']]['material_tags']]
            basis = '2026-11-18用户确认七件新物品的主辅材质'
        elif group == '我方' and row['name'] == '木纹护肩':
            tags = PLAYER[row['name']].split()
            basis = '藤编为主材、皮革为内衬，随青藤甲归入重甲'
        elif group == '我方' and row.get('material_detail'):
            tags = expansion_tags(row)
            basis = '现有material_type／material_detail明确主辅材'
        else:
            assert group in ['我方', '敌方']
            mapping = PLAYER if group == '我方' else ENEMY
            if row["name"] not in mapping:
                raise SystemExit(f"Historical material list does not include {row['name']}. No output.")
            tags = mapping[row['name']].split()
            basis = '现有名称、器型、风味描述与美术材质补录；未明确金属品种时仅标金属'
            if group == '敌方': basis = '战斗组件本体组织／器型；非实体招式标灵力，不依据元素推定金属或木材'
        if group == '我方' and row['name'] in ARMOR_MATERIALS:
            tags = ARMOR_MATERIALS[row['name']].split()
            basis = '按用户允许新创材质补定具体灵材，匹配现有器身与灵盾防护；主材决定甲型'
        names = tags
        tags = [MATERIAL_IDS[tag] for tag in names]
        assert tags and len(tags) == len(set(tags)), row['id']
        body = group == '我方' and row['category'] == 'armor' and row.get('subcategory') == '身甲'
        if body:
            derived_armor = CATALOG[tags[0]]['armor_type']
            assert derived_armor and derived_armor == row['armor_type'], (row['name'], names, row['armor_type'])
        row['material_tags'] = tags
        assert {k:v for k,v in row.items() if k != 'material_tags'} == {k:v for k,v in before.items() if k != 'material_tags'}
        if group != '我方': write(entry['source'], row)
        plan.append({'id': row['id'], 'name': row['name'], 'group': group, 'source': entry['source'],
                     'material_tags': tags, 'material_names': names, 'material_family': CATALOG[tags[0]]['family'],
                     'derived_armor_type': CATALOG[tags[0]]['armor_type'] if body else '',
                     'basis': basis})
    assert len(plan) == 220
    write('data/maps/inventory_items.json', catalog)
    write('data/equipment/material_catalog.json', {'version': 1, 'materials': CATALOG})
    write('docs/sources/item-material-tags-2026-11-18.json', {
        'date': '2026-11-18', 'scope': '本轮器物审阅220种：我方153、敌方67；旧原型已移出正式内容',
        'field': 'material_tags', 'display_in_game': False,
        'semantics': '可多个，第一项为主要防护／器身材质。仅身甲按主材确定甲型，武器保留独立攻击类别。游戏内不显示材质，不自动修改元素或强化配方。',
        'items': plan})
    print('Material tags verified: 220 definitions; no non-material fields changed.')


if __name__ == '__main__':
    main()
    batch.finish(cli)
