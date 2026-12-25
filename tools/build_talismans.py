"""Compile adopted talismans; preserve user art, never draw or touch saves."""
import json
from pathlib import Path
from content_build import batch, options, require

if __name__ == '__main__':
    cli = options()

ROOT=Path(__file__).resolve().parents[1]
def read(p): return json.loads(batch.read_text(ROOT/p, encoding='utf-8-sig'))
def write(p,v): batch.stage(ROOT/p, json.dumps(v,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
def main():
    specs=read('docs/sources/talisman-preflight-20261126.json')
    require(specs['runtime_write_authorized'] is True and specs['status']=='approved_for_integration', 'Unapproved talisman source')
    existing={r['id']:r for r in read('data/maps/inventory_items.json')}
    statuses=read('data/ui/battle_special_statuses.json'); prices=read('data/shops/item_base_prices.json'); ids=[]
    colors={'none':'反锋','metal':'坚韧','wood':'生机','water':'润脉','fire':'附炎','earth':'坚韧','wind':'轻灵','thunder':'雷蕴'}
    require(len({row['id'] for row in specs['items']}) == len(specs['items']) == 29,
            'Expected 29 distinct approved talismans')
    for i,spec in enumerate(specs['items']):
        require(spec['approval']=='approved_for_integration', f"Unapproved talisman: {spec['id']}")
        ident=spec['id']; ids.append(ident); previous=existing.get(ident,{})
        icon=previous.get('icon','res://assets/UI-battle-icon-20.webp')
        art=previous.get('art_status','临时通用标记；新图待用户确认后绘制与采用')
        action=spec['draft_effect'].copy(); action.update(trigger='on_activate',effect='talisman_action')
        description=spec['description_draft']
        if spec['talisman_type'] != 'passive': description+='\n使用：战斗中双击阵盘上的符箓。'
        if spec['talisman_type']=='sustained': description+='\n特性：同名不叠加，不提前刷新；战斗结束清除。'
        description=spec.get('runtime_description',description)
        record=dict(id=ident,name=spec['name'],category='talisman',subcategory={'instant':'即用型符箓','sustained':'持续型符箓','passive':'被动型符箓'}[spec['talisman_type']],quality=spec['quality'],quantity=1,acquired_at=500+i,grant_on_start=False,icon=icon,card_frame=spec['card_frame'],footprint_columns=1,footprint_rows=1,element=spec['element'],rule_version=1,effects=[action],uses_per_unit=1,base_stamina_cost=0,spirit_cost=spec['spirit_cost'],cooldown=0,insertion_cooldown=0,first_ready=True,reject_external_cd=True,required_use_realm_order=1,talisman_family=ident,talisman_type=spec['talisman_type'],material_tags=spec['material_tags'],art_status=art,planned_icon=spec['icon'],art_outline_px=1,authored_description=True,description=description,flavor_description=spec['flavor_description'],source_location='docs/talisman-preflight-20261126.md::'+ident)
        if action['op'].startswith('damage'): record.update(hit_chance=.95,physical_attack=False)
        existing[ident]=record; prices['prices'][ident]=spec['base_price']
        prior = next((s for s in statuses if s['name'] == spec['name']), {})
        statuses=[s for s in statuses if s['name']!=spec['name']]
        if spec['talisman_type']=='sustained':
            frame = prior.get("frame", {})
            require(all(frame.get(key) for key in ("base", "glow", "shape")),
                    f"Missing status frame: {spec['name']}")
            statuses.append(dict(prior, name=spec['name'],kind='buff',icon=icon,color_from=colors[spec['element'].split('.')[-1]],description=spec['effect_text']+'占用一个持续型符箓名额，战后清除。'))
    write('data/maps/inventory_items.json',list(existing.values())); write('data/shops/item_base_prices.json',prices); write('data/ui/battle_special_statuses.json',statuses)
    for path in ['data/shops/qinglanzong_sect.json', 'data/shops/qingshizhen_sect.json']:
        shop=read(path)
        for ident in ids:
            if not any(x['item_id']==ident for x in shop['products']): shop['products'].append(dict(item_id=ident,category='talisman',required_purchase_realm='base.cultivation.qi_refining'))
        write(path,shop)
    print('Compiled 29 adopted talismans; both sect shops; price v2. Adopted user art preserved; no saves touched.')
if __name__ == '__main__':
    main()
    batch.finish(cli)
