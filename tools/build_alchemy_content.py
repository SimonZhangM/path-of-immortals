"""Approved 2026-12-01 recipes. Source proposal remains an historical review."""
import copy
import json
from pathlib import Path

from content_build import batch, options

if __name__ == '__main__':
    cli = options()

ROOT = Path(__file__).resolve().parents[1]

def read(path):
    return json.loads(batch.read_text(ROOT / path, encoding='utf-8-sig'))

def write(path, value):
    p = ROOT / path
    batch.stage(p, json.dumps(value, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')

def main():
    proposal = read('docs/sources/alchemy-recipe-review-v02-20261201.json')
    items = read('data/maps/inventory_items.json')
    position = {row['id']: i for i, row in enumerate(items)}
    herbs = read('data/maps/herbs.json')
    prices = read('data/shops/item_base_prices.json')
    descriptions = [
        '药力缓缓散入经脉，持续回复气血，适合轻伤后的调养。',
        '温养筋骨，分次补充体力，缓解连续出手后的气力亏耗。',
        '清除体内毒蚀，并在短时间内阻止毒蚀再次侵入。',
        '药性徐徐化开，分次回复灵力，补充施术后的消耗。',
        '药力迅速见效，立即回复少量气血，供受伤时应急。',
        '同时回复少量气血与体力，适合受伤又气力不足时服用。',
        '药力绵长而充盈，持续回复气血，适合交战中的伤后调养。',
        '厚实药力逐次补足体力，支撑连番交锋中的持续出手。',
        '灵息徐徐化入经脉，持续回复灵力，接续施法所需。',
        '迅速回复气血与体力，助人在受伤力竭时重整状态。',
        '服后获得坚韧，减轻直接攻击造成的伤害，助力迎敌。',
        '清凉药力护持周身，暂时减轻火属性直接攻击的伤害。',
        '温热药力护持经脉，暂时减轻水属性直接攻击的伤害。',
        '服后凝起护身药力，暂时减轻金属性直接攻击的伤害。',
        '药力调护周身，暂时减轻木属性直接攻击造成的伤害。',
        '厚重药力固护形体，暂时减轻土属性直接攻击的伤害。',
        '借猿骨多炼铁骨丸，服后获得坚韧，减轻直接攻击伤害。',
        '以螳甲多炼辟金丹，服后暂时减轻金属性直接攻击伤害。',
        '借岩壳多炼镇土丹，服后暂时减轻土属性直接攻击伤害。',
        '凝聚金髓果药力，立即回复较多气血与体力，供危急时服用。',
        '凝聚药中灵息，立即回复灵力，供施法时灵力不足之急。',
        '先化解部分重伤，再回复少量气血，适合负伤后及时调治。',
    ]
    new_ids = {p['id']: 'base.map_item.' + p['id'].split('.')[-1] for p in proposal['proposed_pills']}
    new_ids.update({p['id']: p['id'].replace('proposed.', 'base.') for p in proposal['proposed_materials']})
    template = next(x for x in items if x['name'] == '培元丹')
    for p in proposal['proposed_pills']:
        item = copy.deepcopy(template)
        short = p['id'].split('.')[-1]
        grade = {'下品': 'xp', '凡品': 'fp', '良品': 'lp'}[p['quality']]
        item.update(id=new_ids[p['id']], name=p['name'], quality=p['quality'], cooldown=p['cooldown_seconds'],
                    grant_on_start=False, acquired_at=0, source_location='docs/alchemy-integration-20261201.md',
                    icon=f'res://assets/item-danyao-{grade}-{short}.webp',
                    planned_icon=f'res://assets/item-danyao-{grade}-{short}.webp', art_status='用户提供正式WebP，2026-12-01采用',
                    card_frame='res://assets/item-level-level3.webp' if p['quality']=='良品' else 'res://assets/item-level-level2.webp')
        item.pop('asset_id', None)
        def heal(resource, value): return dict(trigger='on_activate', effect='restore_instant',resource=resource,value=value)
        if short == 'jinsuidan':
            item.update(effects=[heal('hp',24),heal('stamina',30)], default_manual=True,
                        flavor_description='果香藏在温金色的药丸里，厚实药力于入腹时散开。')
        elif short == 'ningxidan':
            item.update(effects=[heal('spirit',12)],activation_threshold=dict(resource='spirit',numerator=2,denominator=3),
                        flavor_description='澄青丹丸收敛着一缕灵息，待灵力亏耗时化开。')
        else:
            item.update(effects=[dict(trigger='on_activate',effect='cleanse_status',status='重伤',value=4),heal('hp',6)],
                        requires_status='重伤',flavor_description='药气清而微苦，先舒沉疴，再温养受损的躯体。')
        items = [x for x in items if x['id'] != item['id']] + [item]
        prices['prices'][item['id']] = p['base_price']
    for item in items:
        if item['category']=='pill':
            item['pill_function'] = next(key for key, row in proposal['classifications'].items() if item['name'] in row['names'])
    for p in proposal['proposed_materials']:
        herb = copy.deepcopy(next(x for x in herbs if x['name']=='白穗花'))
        short=p['id'].split('.')[-1]
        herb.update(id=new_ids[p['id']],name=p['name'],quality='凡品',card_frame='res://assets/item-level-level2.webp',
                    icon=f'res://assets/item-cailiao-{short}.webp',
                    planned_icon=f'res://assets/item-cailiao-{short}.webp',art_status='用户提供正式WebP，2026-12-01采用',
                    source_location='青岚山道N36·金纹石隙' if short=='jinwenjue' else '叠翠峰N10·背阴苓坡',
                    description='青灰蕨叶间生着暗金叶脉，是炼制辟金丹的主药。' if short=='jinwenjue' else '灰黄菌核伏生于岩土阴处，土纹粗朴，是炼制镇土丹的主药。',
                    flavor_description='石壁蕨叶不争春色，只在叶脉间暗藏一线金纹。' if short=='jinwenjue' else '藏于山阴的朴实菌核，带着雨后岩土的气息。',
                    material_shape='leaf' if short=='jinwenjue' else 'fungus')
        herbs=[x for x in herbs if x['id']!=herb['id']]+[herb]
        prices['prices'][herb['id']]=p['base_price']
    records={x['id']:x for x in items}
    recipes=[]; recipe_items=[]
    shop=read('data/shops/qingshizhen_alchemy.json')
    shop['products']=[x for x in shop['products'] if x['category']!='pill_recipe']
    for index,r in enumerate(proposal['recipes']):
        output_id=new_ids.get(r['output_item_id'],r['output_item_id'])
        product=records[output_id]
        suffix=output_id.split('.')[-1]+('' if r['variant']=='常规方' else '_alternate')
        rid='base.pill_recipe.'+suffix
        quality=product['quality']; order=0 if quality=='下品' else 1
        recipe=dict(id=rid,name=r['name'],output_item_id=output_id,description=descriptions[index],
                    materials=[dict(item_id=new_ids.get(m['item_id'],m['item_id']),quantity=m['quantity']) for m in r['materials']],
                    success_percent=r['success_percent'],base_yield=r['base_yield'],stone_cost=r['stone_fee'],
                    days=2 if quality=='良品' else 1,required_realm_order=order,variant=r['variant'])
        recipes.append(recipe)
        recipe_items.append(dict(id=rid,name=r['name'],category='pill_recipe',subcategory='丹方',quality=quality,
            quantity=1,grant_on_start=False,acquired_at=0,enhancement_level=0,icon=product['icon'],
            card_frame=product['card_frame'],art_outline_px=1,footprint_columns=1,footprint_rows=1,
            cooldown=0,base_stamina_cost=0,spirit_cost=0,element='base.element.none',rule_version=1,effects=[],
            source_location='data/alchemy/recipes.json',recipe=True,recipe_output_item_id=output_id,
            flavor_description=descriptions[index],description=f"持有后可在炼丹房借炉炼制，丹方不消耗。\n成丹率：{r['success_percent']}%。\n成功基准产量：{r['base_yield']}份。\n耗时：{recipe['days']}日 · 炉资：{recipe['stone_cost']}灵石\n失败也消耗材料、炉资与时间。"))
        prices['prices'][rid]=13 if r['variant']!='常规方' else {'下品':7,'凡品':10,'良品':17}[quality]
        shop['products'].append(dict(item_id=rid,category='pill_recipe',required_purchase_realm='base.cultivation.mortal' if order==0 else 'base.cultivation.qi_refining'))
    herbshop=read('data/shops/qingshizhen_herbalist.json')
    for p in proposal['proposed_materials']:
        if not any(x['item_id']==new_ids[p['id']] for x in herbshop['products']): herbshop['products'].append(dict(item_id=new_ids[p['id']],category='herb'))
    trade=read('data/shops/trade_rules.json')
    trade['profiles']['base.shop_profile.alchemy']['categories'][1]['inventory_categories']=['pill_recipe']
    items.sort(key=lambda row: position.get(row["id"], len(position)))
    for f,d in [('data/maps/inventory_items.json',items),('data/maps/herbs.json',herbs),('data/shops/item_base_prices.json',prices),
                ('data/shops/qingshizhen_alchemy.json',shop),('data/shops/qingshizhen_herbalist.json',herbshop),
                ('data/shops/trade_rules.json',trade),('data/alchemy/recipes.json',recipes),('data/maps/pill_recipes.json',recipe_items)]:write(f,d)

if __name__ == '__main__':
    main()
    batch.finish(cli)
