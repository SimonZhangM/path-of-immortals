"""Compile approved 51-item review into existing data boundaries, without player saves."""
from pathlib import Path
import json
import re
from copy import deepcopy
from equipment_resource_costs import apply_record, apply_recipe
ROOT=Path(__file__).resolve().parents[1]
def read(p): return json.loads((ROOT/p).read_text(encoding='utf-8-sig'))
def write(p,v): (ROOT/p).write_text(json.dumps(v,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
review=read('docs/sources/equipment-master-review-2026-11-15.json')
inventory=read('data/maps/inventory_items.json')
original={x['id']:x for x in inventory}
elements=dict(zip(['无','金','木','水','火','土','风','雷'],['none','metal','wood','water','fire','earth','wind','thunder']))
categories={'武器':'weapon','防具':'armor','法器':'artifact'}
materials={x['name']:x['id'] for f in ['minerals','enhancement_materials'] for x in read('data/maps/'+f+'.json')}
material_catalog=read('data/equipment/material_catalog.json')['materials']
def effect(kind,value,**kwargs): return dict(trigger='on_activate',effect=kind,value=value,**kwargs)
def player_description(r, code):
    q=r.get('equipment_rules',{});power=q.get('power',0)
    texts={
      'yulingjian':'以灵力驱动的窄刃铁剑。','zhenyuezhongchui':'石制重锤，出手缓慢而沉重。',
      'yinlingfayi':'定期恢复普通灵盾，已满时不累积。','xingyunhutui':'闪避提高3个百分点；同件只取最高值。',
      'canglingpei':f'战斗中灵力上限提高{q.get("spirit_capacity",0)}，不补充当前灵力；同件只取最高值。',
      'mingmujing':f'自主武器攻击命中提高{q.get("accuracy",0)*100:g}个百分点；同件只取最高值。',
      'zhuofengjian':'攻击处于灼烧中的敌人时，本次伤害提高25%。',
      'sandieqiang':'每第三次自主攻击，伤害提高50%。未命中也计次，未能发动不计次。',
      'yizhengong':'每相邻一件法器，伤害提高10%，最多计2件。',
      'panxijia':'发动前护甲低于上限25%时，本次回甲量提高50%。',
      'huijidun':f'冷却完成后待发。受到敌人主动攻击命中且双方仍存活时，反击造成{power}无属性钝击伤害。反击后重开冷却。',
      'yaoluohuwan':f'实际使用丹药后回复{power}护甲。同名共用6秒冷却，入阵后先等6秒；满甲也消耗机会。',
      'jiexipei':'体力低于35%时自动恢复，最多恢复至体力上限的2/3；未满足条件时保持待发。',
      'chengxinling':'冷却完成后，自动移除自身虚弱。没有虚弱或灵力不足时保持待发。',
      'chengluping':f'每相邻一件木属性器具，额外回复{power}气血，最多计2件。法术、书籍不计。',
      'xunxuejingren':'自主攻击命中后回复2气血，每次攻击只触发一次。',
      'zhaifengdao':'轻巧窄刃，适合紧凑阵盘。','zhenwenshiyin':'命中后有20%概率使敌人虚弱5秒，伤害降低20%；不叠加。',
      'baoguandun':f'战前上阵时获得{power}护甲，同件初甲只取最高值。此后每件独立周期回甲，战内换入不补初甲。',
      'xuanshajin':'承受的法术型直接攻击伤害降低8%；不减少持续跳伤，同件只取最高值。',
      'liguangyan':'以石砚中蕴藏的土灵攻击敌人。','chisuideng':'以灵力点燃赤髓，发出火属性攻击。',
      'lixuehu':'消耗气血恢复灵力。灵力已满或扣除后无法存活时不发动。',
      'xubobi':f'普通灵盾上限提高{q.get("barrier_capacity",0)}，不产生当前灵盾；同件只取最高值。',
      'fuxilu':'消耗灵力恢复体力，体力已满时不发动。',
      'liangyifenren':f'一次攻击依次造成水、火伤害各{power}。共用一次命中与暴击判定。',
      'taxiqiang':'位于阵盘边缘时，伤害提高20%。',
      'huixiangong':'未命中后，下次自身冷却缩短2秒，不叠加；不受外部冷却快慢调整，仍会受冻结、禁用等控制。',
      'chenfengfu':'攻击前敌人有护甲时，本次伤害提高40%。',
      'mingguchui':'自主施放功法法术后充能一次，下次自主锤击伤害提高40%。充能不叠加，未命中也消耗。',
      'cangfenglinyi':f'自主武器攻击命中并暴击后回复{power}护甲；同名共用6秒冷却，入阵后先等6秒。',
      'tingyuxiu':f'自主施放功法法术后恢复{power}普通灵盾；同名共用6秒冷却，入阵后先等6秒。',
      'shouyuxue':'位于阵盘角落时，每次额外回复3护甲。',
      'huichaoruanjia':f'实际受到直接治疗后，将本次恢复量的50%转为普通灵盾，单次最多{power}。不计持续恢复；同名共用4秒冷却，入阵后先等4秒。',
      'chenshahuyao':'受到攻击前护甲为0时，本次直接伤害降低10%；不减少持续跳伤，同件只取最高值。',
      'zhaoxizhenxia':'敌人气血低于35%时，本次伤害提高50%。',
      'luojinzhan':f'使用符箓后追加{power}火属性法术伤害，不暴击；同名共用6秒冷却。随符箓内容开放后出售。',
      'futingbo':'扣除灵力后锁定敌人，1秒后雷击；落地时判定命中。冻结暂停在途攻击，禁用取消，取消不退费。',
      'xukexia':f'敌方主动攻击击破普通灵盾后，若仍存活则回复{power}护甲；同名共用8秒冷却，入阵后先等8秒。',
      'yinbiqi':'上方相邻有防具时，本次额外产生6普通灵盾。',
      'shoumingtaou':'冷却完成且气血低于25%时自动产生普通灵盾；每人每战同名只能触发一次。',
      'yunxipan':'消耗体力与灵力恢复气血，气血已满时不发动。',
      'chenglikou':f'自主武器攻击实际消耗至少4体力后，恢复{power}体力，最多恢复至体力上限的2/3；同名共用6秒冷却，入阵后先等6秒。',
      'shumaishu':'冷却完成后，自动净化2层毒蚀；没有毒蚀或灵力不足时保持待发。',
      'dingweiyan':f'上方相邻的一件武器，命中提高{power*100:g}个百分点。同件只取最高值。',
      'tiaoyuanchi':f'右侧相邻的一件耗体武器自主实练时，追加{power}体力消耗。',
      'ningxipan':f'上方相邻的一个已习得且耗灵的法术自主实练时，追加{q.get("secondary",0)}灵力消耗。',
      'jingyangyu':'定期恢复体力与灵力；体力最多恢复至体力上限的2/3，灵力最多恢复至灵力上限的2/3。',
      'hexigui':f'左侧相邻的一个已习得且耗灵的法术自主实练时，追加体力、灵力消耗各{power}。',
      'xingxiling':f'每完成4次实际付费的自主武器或已习得法术实练，恢复{power}体力，最多恢复至体力上限的2/3。同名共用计数。',
      'liuzhenzhan':f'灵力至少为60%时，下方相邻的一个已习得且耗灵的法术自主实练追加{q.get("secondary",0)}灵力消耗。',
    }
    lines=[]
    if r.get('training_only'):lines.append('仅在修炼或突破中生效。')
    lines.append(texts[code])
    if q.get('op')=='training_support':lines.append('追加消耗计入本次修炼收益。同一动作只受一件辅助。付不起原费用与追加费用时取消追加，不阻塞原动作。')
    if r.get('base_damage') and code not in ['liangyifenren','huijidun','luojinzhan']:lines.append(f'基础伤害{r["base_damage"]}。')
    if r.get('armor_capacity'):lines.append(f'护甲上限+{r["armor_capacity"]}。')
    if r.get('barrier_capacity'):lines.append(f'灵盾上限+{r["barrier_capacity"]}。')
    for e in r['effects']:
        if e['effect'] in ['barrier','restore_armor','restore_instant','restore_capped']:
            resource={'barrier':'普通灵盾','restore_armor':'护甲'}.get(e['effect'],{'hp':'气血','stamina':'体力','spirit':'灵力'}.get(e.get('resource')))
            lines.append(f'每次恢复{e["value"]}{resource}。')
    if r['cooldown']:lines.append(f'冷却{r["cooldown"]:g}秒。')
    fees=[f'{r[k]:g}{label}' for k,label in [('hp_cost','气血'),('base_stamina_cost','体力'),('spirit_cost','灵力')] if r[k]]
    if fees:lines.append('每次触发消耗'+'、'.join(fees)+'。')
    return '\n'.join(lines)
def compile_item(x,level):
    s=x['stages'][level];v={k:a[level] for k,a in x['stats'].items()};code=x['code']
    category=categories[x['category']]
    template=next((r for r in inventory if r['category']==category and r.get('subcategory')==x['form']),next(r for r in inventory if r['category']==category))
    ident='base.map_item.expansion_'+code
    r=dict(id=ident,name=x['name'],category=category,quality=x['quality'],quantity=1,acquired_at=300+int(x['review_no']),
      enhancement_level=level,icon=original.get(ident,{}).get('icon',template['icon']),card_frame='res://assets/level-'+('2' if x['quality']=='凡品' else '3')+'.webp',
      footprint_columns=x['size'][0],footprint_rows=x['size'][1],element='base.element.'+elements.get(x['element'],'water'),
      rule_version=1,effects=[],base_stamina_cost=s['cost']['stamina'],spirit_cost=s['cost']['spirit'],hp_cost=s['cost']['hp'],cooldown=s['cooldown'],
      source_location='equipment-master-review-2026-11-15::'+x['review_no'],uses_per_unit=0,subcategory=x['form'],grant_on_start=False,
      material_type=x['material_type'],material_detail=x['material_detail'],required_use_realm_order=0 if x['usable_realm']=='凡人' else 1,
      material_tags=deepcopy(original.get(ident,{}).get('material_tags',x.get('material_tags',[]))),
      art_status=original.get(ident,{}).get('art_status','临时参考图，待最后配图审阅'),art_outline_px=1,authored_description=True,
      flavor_description=x['flavor'],
      description=('仅在修炼或突破中生效。\n' if x['batch']=='本轮新增' else '')+re.sub(r'(\d+(?:\.\d+)?)/(\d+(?:\.\d+)?)/(\d+(?:\.\d+)?)',lambda m:m.group(level+1),x['rules'])+'\n'+'；'.join(k+str(z) for k,z in v.items())+(f'；冷却{s["cooldown"]}秒。' if s['cooldown'] else '。')+f'\n单次发动消耗：气血{s["cost"]["hp"]}、体力{s["cost"]["stamina"]}、灵力{s["cost"]["spirit"]}。',waste_on_insufficient=True)
    if category=='artifact': r['artifact_role']=x['artifact_role']
    if category=='armor':
        if r['material_tags']:
            derived_armor=material_catalog[r['material_tags'][0]]['armor_type']
            assert derived_armor and derived_armor==x['armor_type'], 'Main material/armor mismatch: '+ident
        r.update(armor_capacity=0 if x['armor_type']=='灵甲' else v['护甲上限'],armor_type=x['armor_type'],armor_gain=0)
        if x['armor_type']=='灵甲': r['barrier_capacity']=v['灵盾上限']
    q={}
    if '伤害' in v:
        r.update(base_damage=v['伤害'],damage_type=x['attack_type'] if category=='weapon' else '法术型',hit_chance=.9 if category=='weapon' else .95)
        r['effects']=[effect('damage',r['base_damage'],damage_type=r['damage_type'])]
    if code=='liangyifenren':
        r.update(base_damage=v['水分量伤害']+v['火分量伤害'],damage_type='斩击',hit_chance=.9)
        r['effects']=[effect('damage',r['base_damage'],damage_type='斩击')]
        q=dict(op='split_attack',power=v['水分量伤害'],secondary=v['火分量伤害'])
    for key in ['回甲','普通回甲','周期回甲']:
        if key in v and code!='yaoluohuwan': r['effects'].append(effect('restore_armor',v[key]));r['armor_gain']=v[key]
    if code=='yinlingfayi': r['effects']=[effect('barrier',v['恢复普通灵盾'])];q=dict(op='missing',resource='barrier')
    if code=='xingyunhutui': q=dict(op='passive',evasion=.03)
    if code=='canglingpei': q=dict(op='passive',spirit_capacity=v['灵力上限'],battle_only=True)
    if code=='mingmujing': q=dict(op='passive',accuracy=v['主动武器命中百分点']/100)
    if code=='zhuofengjian': q=dict(op='attack_bonus',condition='target_status',status='灼烧',ratio=.25)
    if code=='sandieqiang': q=dict(op='attack_bonus',condition='every_n',count=3,ratio=.5)
    if code=='yizhengong': q=dict(op='attack_bonus',condition='adjacent_artifacts',ratio=.1,limit=2)
    if code=='panxijia': q=dict(op='restore_bonus',condition='low_armor',threshold=.25,ratio=.5)
    if code=='huijidun':
        q=dict(op='listener',event='attacked',action='counter',power=v['反击伤害'],prepared=True)
        r.update(prepared=True,damage_type='钝击',base_damage=v['反击伤害'])
    if code=='yaoluohuwan': q=dict(op='listener',event='pill',action='armor',power=v['回甲'],icd=6,consume_full=True)
    if code=='jiexipei':
        r['effects']=[effect('restore_capped',v['恢复体力'],resource='stamina',cap_numerator=2,cap_denominator=3)]
        q=dict(op='conditional',condition='low_resource',resource='stamina',threshold=.35);r['waste_on_insufficient']=False
    if code=='chengxinling': q=dict(op='cleanse',status='weakness');r['waste_on_insufficient']=False
    if code=='chengluping':
        r['effects']=[effect('restore_instant',v['基础回血'],resource='hp')]
        q=dict(op='restore_bonus',condition='adjacent_element',element='base.element.wood',power=v['每邻接木器额外回血'],limit=2)
    if code=='xunxuejingren': q=dict(op='hit_restore',power=2)
    if code=='zhenwenshiyin': q=dict(op='hit_weakness',chance=.2,duration=5)
    if code=='baoguandun': q=dict(op='opening_armor',power=v['开场护甲'])
    if code=='xuanshajin': q=dict(op='passive',spell_reduction=.08)
    if code=='lixuehu': r['effects']=[effect('restore_instant',v['恢复灵力'],resource='spirit')];q=dict(op='missing',resource='spirit')
    if code=='xubobi': q=dict(op='passive',barrier_capacity=v['普通灵盾上限加成'])
    if code=='fuxilu': r['effects']=[effect('restore_instant',v['恢复体力'],resource='stamina')];q=dict(op='missing',resource='stamina')
    if code=='taxiqiang': q=dict(op='attack_bonus',condition='edge',ratio=.2)
    if code=='huixiangong': q=dict(op='miss_next_cd',seconds=2);r['reject_external_cd']=True
    if code=='chenfengfu': q=dict(op='attack_bonus',condition='target_armor',ratio=.4)
    if code=='mingguchui': q=dict(op='attack_bonus',condition='spell_charge',ratio=.4)
    if code=='cangfenglinyi': q=dict(op='listener',event='weapon_critical',action='armor',power=v['触发回甲'],icd=6)
    if code=='tingyuxiu': q=dict(op='listener',event='spell',action='barrier',power=v['触发恢复普通灵盾'],icd=6)
    if code=='shouyuxue': q=dict(op='restore_bonus',condition='corner',power=3)
    if code=='huichaoruanjia': q=dict(op='listener',event='heal',action='barrier',power=v['单次转盾上限'],ratio=.5,icd=4)
    if code=='chenshahuyao': q=dict(op='passive',unarmored_reduction=.1)
    if code=='zhaoxizhenxia': q=dict(op='attack_bonus',condition='target_low_hp',threshold=.35,ratio=.5)
    if code=='luojinzhan':
        r['effects']=[];q=dict(op='listener',event='talisman',action='derived_attack',power=v['伤害'],icd=6)
    if code=='futingbo': q=dict(op='delayed_attack',delay=1)
    if code=='xukexia': q=dict(op='listener',event='barrier_broken',action='armor',power=v['破盾回甲'],icd=8)
    if code=='yinbiqi':
        r['effects']=[effect('barrier',v['基础产盾'])];q=dict(op='restore_bonus',condition='above_armor',power=6)
    if code=='shoumingtaou':
        r['effects']=[effect('barrier',v['应急产盾'])];q=dict(op='conditional',condition='low_resource',resource='hp',threshold=.25,once=True);r['waste_on_insufficient']=False
    if code=='yunxipan': r['effects']=[effect('restore_instant',v['恢复气血'],resource='hp')];q=dict(op='missing',resource='hp')
    if code=='chenglikou': q=dict(op='listener',event='weapon_cost',action='stamina',power=v['恢复体力'],minimum=4,icd=6,cap=.6666666666667)
    if code=='shumaishu': q=dict(op='cleanse',status='毒蚀',power=2);r['waste_on_insufficient']=False
    if code=='dingweiyan': q=dict(op='target_accuracy',direction='up',power=v['目标命中百分点']/100)
    if x['training_kind']=='邻接辅助':
        q=dict(op='training_support',direction={'上':'up','下':'down','左':'left','右':'right'}[x['target_direction']],target_category='weapon' if code=='tiaoyuanchi' else 'spell',power=v.get('目标追加体力消耗',0),secondary=v.get('目标追加灵力消耗',0),threshold=.6 if code=='liuzhenzhan' else 0)
    if code=='jingyangyu':
        r['effects']=[effect('restore_capped',v['恢复体力'],resource='stamina',cap_numerator=2,cap_denominator=3),effect('restore_capped',v['恢复灵力'],resource='spirit',cap_numerator=2,cap_denominator=3)]
    if code=='xingxiling': q=dict(op='listener',event='practice',action='stamina',power=v['每4次实练恢复体力'],count=4,cap=.6666666666667,consume_full=True)
    if x['batch']=='本轮新增': r['training_only']=True
    if q:r['equipment_rules']=q
    for key in ['lineage','link_reward']:
        if key in original.get(ident,{}): r[key]=deepcopy(original[ident][key])
    apply_record(r, level)
    r['description']=player_description(r,code)
    return r

records=[];recipes={};mapping=[]
for x in review['items']:
    versions=[compile_item(x,i) for i in range(3)];base=versions[0];records.append(base)
    attrs=[];stages=[]
    for i in [1,2]:
        v=versions[i];changes={'cooldown':v['cooldown'],'description':v['description']}
        for key in ['base_damage','armor_capacity','barrier_capacity','armor_gain','base_stamina_cost','spirit_cost']:
            if key in v: changes[key]=v[key]
        for n,e in enumerate(v['effects']): changes[f'effects.{n}.value']=e['value']
        for key,val in v.get('equipment_rules',{}).items():
            if isinstance(val,(int,float)) and not isinstance(val,bool): changes['equipment_rules.'+key]=val
        stages.append(dict(confirmed=True,attributes_confirmed=True,attributes=changes,fee=x['enhancement_fees'][i-1]))
    def get_path(record,key):
        value=record
        for part in key.split('.'): value=value[int(part)] if isinstance(value,list) else value[part]
        return value
    used=set()
    for key,val in stages[0]['attributes'].items():
        if key in ['description','cooldown'] or key.startswith('effects.') and any(k in base for k in ['base_damage','armor_gain']): continue
        before=get_path(base,key)
        if val==before and get_path(versions[2],key)==before: continue
        match=next((k for k,values in x['stats'].items() if k not in used and values==[get_path(z,key) for z in versions]),None)
        label=match or {'base_damage':'基础伤害','armor_capacity':'护甲上限','barrier_capacity':'灵盾上限','armor_gain':'回复护甲','equipment_rules.accuracy':'命中加成（比例）','equipment_rules.power':'特性数值','equipment_rules.secondary':'第二特性数值'}.get(key,'特性数值')
        if match:used.add(match)
        attrs.append(dict(key=key,label=label,base=before))
    recipes[base['id']]=dict(quality=x['quality'],material_options=[dict(material_id=materials[n],count_each_stage=q) for n,q in x['materials']],display_attributes=attrs,stages=stages)
    apply_recipe(base['id'], recipes[base['id']])
    mapping.append(dict(review_no=x['review_no'],draft_id=x['proposed_id'],id=base['id'],name=x['name'],art=x['art'],size=x['size']))
# Explicit spirit-armor conversion, unrelated records preserved.
ids={r['id'] for r in records}
inventory=[r for r in inventory if r['id'] not in ids]
for r in inventory:
    if r.get('armor_type')=='灵甲':
        r['barrier_capacity']=r.get('barrier_capacity',0)+r.get('armor_capacity',0)
        r['armor_capacity']=0
        for e in r.get('effects',[]):
            if e['effect']=='restore_armor': e['effect']='barrier'
        if r.get('armor_gain',0): r['armor_gain']=0
        r['description']=r.get('description','').replace('恢复护甲','恢复普通灵盾').replace('回复护甲','回复普通灵盾').replace('回甲','回复普通灵盾').replace('护甲上限','灵盾上限')
write('data/maps/inventory_items.json',inventory+records)
write('data/equipment/expansion_recipes.json',dict(version=1,recipes=recipes))
cfg=read('data/equipment/enhancement_recipes.json');cfg['recipes'].update(recipes);write('data/equipment/enhancement_recipes.json',cfg)
prices=read('data/shops/item_base_prices.json')
shops={k:read('data/shops/'+k+'.json') for k in ['qingshizhen_blacksmith','qingshizhen_sect','qingshizhen_shop']}
shops['qingshizhen_shop']['monthly_stock']=dict(categories=['weapon','armor'],mortal_quotas=[0,7,1],cultivator_quotas=[4,10,2])
shops['qingshizhen_sect']['monthly_stock']=dict(categories=['artifact','armor'],mortal_quotas=[0,3,1],cultivator_quotas=[2,10,4])
for shop in shops.values():shop['products']=[p for p in shop['products'] if p['item_id'] not in ids]
for x,r in zip(review['items'],records):
    prices['prices'][r['id']]=x['base_price']
    # User decision 2026-11-16: keep the definition, release with talisman content.
    if x['code']=='luojinzhan' and not any(r.get('category') == 'talisman' for r in inventory): continue
    which='qingshizhen_sect' if r['category']=='artifact' or r.get('armor_type')=='灵甲' else 'qingshizhen_blacksmith' if r['category']=='weapon' or r.get('armor_type')=='重甲' else 'qingshizhen_shop'
    product=dict(item_id=r['id'],category=r['category'])
    if x['purchase_realm']!='凡人':product['required_purchase_realm']='base.cultivation.qi_refining'
    shops[which]['products'].append(product)
write('data/shops/item_base_prices.json',prices)
for key,shop in shops.items():write('data/shops/'+key+'.json',shop)
write('data/equipment/expansion_manifest.json',dict(date='2026-11-16',items=mapping))
print('Compiled 51 items, 102 enhancement stages, shop products and spirit-armor routing; no saves modified.')
