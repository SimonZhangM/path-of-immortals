"""Build review-only talisman specifications. Never writes runtime data or assets."""
from pathlib import Path
import hashlib
import json
import re

ROOT = Path(__file__).resolve().parents[1]
TARGET = ROOT / 'docs/sources/talisman-preflight-20261126.json'
REVIEW = ROOT / 'docs/talisman-preflight-20261126.md'

def read(path):
    return json.loads((ROOT / path).read_text(encoding='utf-8-sig'))

def sha(path):
    return hashlib.sha256((ROOT / path).read_bytes()).hexdigest()

def main():
    if TARGET.exists() and json.loads(TARGET.read_text(encoding="utf-8")).get("runtime_write_authorized"):
        raise SystemExit("Approved specification is locked; edit its adopted source explicitly, never regenerate the old draft.")
    catalog = read('data/maps/inventory_items.json')
    existing = {r['id']: r for r in catalog}
    items = []
    def add(code, name, grade, kind, spirit, price, element, effect, params, flavor, change='', existing_item=False):
        ident = 'base.map_item.talisman_' + code
        icon = 'res://assets/item-talisman-' + ('fp' if grade == '凡品' else 'lp') + '-' + code + '.webp'
        items.append(dict(
            id=ident, name=name, quality=grade, category='talisman', talisman_type=kind,
            required_use_realm_order=1, required_purchase_realm='base.cultivation.qi_refining',
            footprint_columns=1, footprint_rows=1, stack_limit=10, uses_per_unit=1,
            cooldown=0, insertion_cooldown=0, base_stamina_cost=0, spirit_cost=spirit,
            payment='on_use' if kind != 'passive' else 'none',
            activation_mode='automatic_event' if kind == 'passive' else 'manual_default',
            base_price=price, purchase_price=price*3//2, sell_price=price//2,
            element='base.element.'+element, material_tags=['base.material_type.talisman_paper','base.material_type.cinnabar_ink'],
            card_frame='res://assets/item-level-level'+('2' if grade == '凡品' else '3')+'.webp',
            icon=icon, art_state='adopted' if existing_item else 'not_generated',
            existing_item=existing_item, effect_text=effect, draft_effect=params,
            flavor_description=flavor, change_from_review=change,
            # All item-specific amounts/fees/prices still require final review.
            approval='pending_final_review'))

    add('chiyanfu','赤焰符','凡品','instant',5,4,'fire','对敌方造成30点火属性伤害。',
        dict(op='damage',amount=30,attack_type='法术型',accuracy=.95,ordinary_critical=False),
        '朱砂聚作一簇火意，指尖轻催，便有赤焰离纸而出。')
    add('liejiafu','裂甲符','凡品','instant',2,4,'metal','敌方无特殊盾和普通灵盾且有护甲时，削减12点当前护甲，最低至0。',
        dict(op='reduce_armor',amount=12,require_no_shields=True,counts_as_attack=False),
        '符纹细如裂隙，专寻甲片衔接之处落下。')
    add('zhixuefu','止血符','凡品','instant',2,4,'metal','清除自身最多5层流血。',
        dict(op='cleanse_layers',statuses={'流血':5}), '一抹朱痕封住血势，为伤者留下一息调养的余地。')
    add('shumaifu','舒脉符','凡品','instant',2,4,'water','清除自身最多5层枯脉。',
        dict(op='cleanse_layers',statuses={'枯脉':5}), '水纹绕过纸上细脉，缓缓解开灵息流转中的涩结。')
    add('sanlingfu','散灵符','凡品','instant',2,4,'wind','对敌方施加3层驱散，依现有规则拆除增益。',
        dict(op='apply_status',status='驱散',amount=3,target='enemy'), '一缕清风穿过符窍，吹散附着周身的浮动灵光。')
    add('ningshuangfu','凝霜符','凡品','instant',3,4,'water','对敌方施加5层寒霜，本符不直接冻结。',
        dict(op='apply_status',status='寒霜',amount=5,target='enemy',direct_control=False),
        '纸面凉意若有若无，只待水行之力将散霜凝实。','寒霜3→5层；按后续最多5次基础冻结机会评估。')
    add('keleifu','刻雷符','凡品','instant',3,4,'thunder','对敌方施加5层雷印，本符不直接造成雷伤或引雷。',
        dict(op='apply_status',status='雷印',amount=5,target='enemy'),
        '细小雷纹先刻其形，待真正的雷声到来时应和。','雷印3→5层；两次可凑足基础10层引雷门槛，仍需合格雷伤。')
    add('fuzhifu','缚枝符','凡品','instant',4,4,'wood','对敌方施加8层缠绕；缠绕本身不定身。',
        dict(op='apply_status',status='缠绕',amount=8,target='enemy'),
        '青枝沿符脚舒展，缠住的并非脚步，而是易受火雷侵袭的气机。','缠绕3→8层；单元素攻击依次消费时，总基础加伤系数为72%，不是每击固定72%。')
    add('xujiafu','续甲符','凡品','instant',2,4,'earth','为自身提供10点护甲，最多至当前护甲上限。',
        dict(op='provide_armor',amount=10,cap='current_armor_capacity'), '厚实符线如旧甲补缀，让尚未崩散的防护重新接续。')
    add('yundianfu','蕴电符','凡品','instant',3,4,'thunder','为自身施加5层雷蕴，达到现有门槛后才产生雷盾。',
        dict(op='apply_status',status='雷蕴',amount=5,target='self'),
        '雷意收在曲折朱纹之内，积满时才肯化作护身电光。','雷蕴3→5层；沿既有第10层触发雷盾规则，不直接发普通灵盾。')
    add('fenmaifu','焚脉符','良品','instant',10,10,'fire','造成45点火属性伤害；命中且未被完整抵挡后施加3层灼烧。',
        dict(op='damage_with_status',amount=45,attack_type='法术型',accuracy=.95,ordinary_critical=False,status='灼烧',layers=3,gate='hit_not_blocked'),
        '焰纹落下仍留余烬，循着敌手气机缓缓灼燃。')
    add('jingtingfu','惊霆符','良品','instant',10,10,'thunder','对敌方造成60点雷属性伤害。',
        dict(op='damage',amount=60,attack_type='法术型',accuracy=.95,ordinary_critical=False), '符纸无声裂开，蓄于其间的一道惊雷才骤然响起。')
    add('guanjiafu','贯甲符','良品','instant',10,10,'none','造成45点无属性穿刺伤害；若本次实际扣除了护甲，再削减8点当前护甲。',
        dict(op='damage_then_reduce_armor',amount=45,attack_type='穿刺',accuracy=.95,ordinary_critical=False,armor_loss=8,gate='actual_armor_damage'),
        '一道尖锐符锋穿入甲隙，余势沿裂口继续撕开防护。')
    add('shiyuanfu','蚀元符','良品','instant',4,10,'water','对敌方施加4层枯脉、2层重伤。',
        dict(op='apply_statuses',statuses={'枯脉':4,'重伤':2},target='enemy'), '晦暗符线侵入经络，使调息与发力都平添一分滞涩。')
    add('qingefu','清厄符','良品','instant',3,10,'none','分别清除自身最多3层毒蚀、3层流血、3层枯脉。',
        dict(op='cleanse_layers',statuses={'毒蚀':3,'流血':3,'枯脉':3}), '三道清纹各循一脉，将缠身的杂厄逐一拂去。')

    old = [
        ('zhenweifu','振威符','damage_bonus',.2,'60秒内直接攻击伤害提高20%。'),
        ('huxingfu','护行符','damage_reduction',.2,'60秒内受到的直接攻击伤害减少20%。'),
        ('bifengfu','避锋符','avoid_attack',2,'10秒内抵挡接下来2次本应命中的直接攻击及其命中附效。'),
        ('qingshenfu','轻身符','stamina_reduction',.25,'60秒内战斗发动的体力消耗减少25%。'),
        ('jielingfu','节灵符','spirit_reduction',.25,'60秒内战斗发动的灵力消耗减少25%。')]
    for code,name,kind,value,label in old:
        record=existing['base.map_item.talisman_'+code]
        effect=dict(op='sustained_buff',kind=kind)
        effect.update(dict(charges=2,duration=10) if kind=='avoid_attack' else dict(value=value,duration=60))
        add(code,name,'良品','sustained',2,10,'none',label,effect,record['flavor_description'],
            '基础效果、价格、原图及稳定ID保持；改为启动耗2灵力、本体与入场CD为0。',True)
    add('zhaoyingfu','照影符','凡品','sustained',1,4,'wind','30秒内自主武器命中提高10个百分点。',
        dict(op='sustained_accuracy',value=.1,duration=30,scope='autonomous_weapons'), '淡淡风纹拨开眼前虚影，使出手时多一分看得真切。')
    add('ranrenfu','燃刃符','凡品','sustained',2,4,'fire','30秒内每3秒获得5层附炎，使用时立即获得，共10次。',
        dict(op='status_pulses',status='附炎',amount=5,interval=3,count=10,first_delay=0,duration=30),
        '朱纹如缓燃灯芯，一缕缕火意接续而出，供攻势不断取用。','持续供给方向已认可；启动耗2灵力为本轮费用草案。')
    add('ruiyifu','锐意符','良品','sustained',2,6,'metal','30秒内，可普通暴击的自主武器攻击暴击率提高40个百分点。',
        dict(op='sustained_critical_chance',value=.4,duration=30,scope='autonomous_crit_eligible_weapons'),
        '锋意聚于一线，稍纵即逝的空隙也能化成重创的机会。','原20秒／3次／25个百分点改为30秒／无次数额度／40个百分点；与振威区分，强化可普通暴击的自主武器搭配。')
    add('guyuanfu','固垣符','良品','sustained',2,6,'earth','30秒内，装备每次提供护甲时，原提供量提高50%，每次额外最多6点。',
        dict(op='sustained_armor_gain',ratio=.5,per_event_cap=6,duration=30,scope='equipment_armor_gain'),
        '符线层层垒起，令原本不断修补的甲势更为厚实。','原20秒／最多3次改为30秒内无次数额度；不增上限，不放大自身追加量。')

    add('xuzhangfu','续障符','良品','passive',0,2,'water','普通灵盾被敌方合格攻击打空、整次攻击后仍存活时，消耗1张并提供12点普通灵盾。',
        dict(op='passive_barrier_on_break',amount=12,event='ordinary_barrier_broken',cap='barrier_capacity'),
        '一重灵障将散，符中余波便随缺口合拢。','由一张限时多次改为每次耗一张；单次8→12；价格按v2分档。')
    add('huixifu','回息符','良品','passive',0,2,'wind','自主武器整轮未命中后，返还本轮实际消耗的体力，单张最多6点。',
        dict(op='passive_refund_on_miss',ratio=1,per_card_cap=6,event='weapon_action_fully_missed',cap='unrefunded_actual_payment'),
        '落空的力道沿符纹回收，不让徒劳的一击尽数耗散。','旧50%／最多3改为100%／最多6；多叠总返还不得超过该轮实付体力，已无可返余额不耗纸。')
    add('yuzefu','余泽符','良品','passive',0,2,'wood','获得自身物品的实际直接气血治疗后，回复3体力、3灵力，分别最多至各自上限的2/3。',
        dict(op='passive_resource_after_heal',stamina=3,spirit=3,cap_numerator=2,cap_denominator=3,event='direct_item_heal_positive'),
        '疗伤余下的一缕温润灵息，经符纹梳理后归入气力之中。','旧每次2＋2改为单张3＋3；两者均无实际收益不耗纸。')
    add('tianjinfu','添烬符','良品','passive',0,2,'fire','自主武器命中发动前已存在灼烧的敌人时，追加2层灼烧。',
        dict(op='passive_burn_on_hit',status='灼烧',amount=2,event='weapon_hit_preexisting_burn'),
        '残烬尚未熄灭，符火便借交锋之势再添一缕。','保留单次2层，取消窗口／次数额度；一张一次，价格按v2分档。')
    add('jifengfu','汲锋符','良品','passive',0,2,'metal','自主武器直接攻击实际伤及气血后，回复4体力，最多至体力上限的2/3。',
        dict(op='passive_stamina_on_hp_hit',amount=4,cap_numerator=2,cap_denominator=3,event='weapon_action_hp_damage_positive'),
        '锋芒破开防护的一刻，散逸战意被符纹收回掌中。','旧单次3→4；流血跳伤、反伤和仅伤盾甲不触发。')

    # Price v2: reconsider relative utility, not a blanket price reduction.
    price_changes = {
        '裂甲符': (2, '最多削12当前甲且要求无盾，功能窄于直接攻击。'),
        '照影符': (2, '仅自主武器命中，30秒，受命中封顶与配置约束。'),
        '续甲符': (2, '即时补10甲且耗2灵、占即用窗口，按有限应急补量定价。'),
        '燃刃符': (6, '50层潜在供给且仅耗2灵；较赤焰总量更高，但为延迟收益且占持续名额。'),
        '惊霆符': (8, '纯60雷伤应与45直伤加灼烧的焚脉分档。'),
        '贯甲符': (8, '45穿刺＋有实际扣甲才追加8削甲，条件收益不按必得全额定价。'),
        '蚀元符': (6, '枯脉与重伤是间接消耗／压制，不能照搬高额直接伤害符售价。'),
        '清厄符': (6, '各清3层的优势在多负面并存，单项清除弱于凡品专符。'),
        '固垣符': (4, '30秒收益依赖多件产甲与持续护甲缺口，单件甲配置收益很低。'),
        '续障符': (4, '12普通灵盾、零耗灵且不占即用窗口，收益应与4体力被动分档。'),
        '添烬符': (4, '2层灼烧除自身跳伤还可能续原有灼烧期限，不能按2点伤害定价。'),
    }
    for row in items:
        if row['name'] not in price_changes: continue
        value, reason = price_changes[row['name']]
        row['price_revision'] = dict(previous_base=row['base_price'], new_base=value, reason=reason)
        row.update(base_price=value, purchase_price=value*3//2, sell_price=value//2)

    rules=dict(
        required_realm_order=1,item_cooldown=0,insertion_cooldown=0,
        qi_instant_shared_seconds=2,qi_sustained_slots=1,
        sustained_payment='once_on_use',passive_spirit_cost=0,
        passive_cooldown=0,passive_count_limit=None,
        passive_same_event='each_eligible_stack_once_then_recheck_remaining_benefit',
        higher_realm_policy='temporary_inherit_qi_confirmed',
        sustained_replacement='proposed_refuse_while_full_no_automatic_replacement',
        approval_scope='framework_confirmed_individual_table_pending')
    payload=dict(schema_version=1,date='2026-11-26',status='ready_for_review',pricing_revision=2,runtime_write_authorized=False,
                 rules=rules,items=items,
                 audited_sources={p:sha(p) for p in ['data/maps/inventory_items.json','data/shops/item_base_prices.json',
                     'scripts/simulation/talisman_rules.gd','scripts/simulation/combat_timeline.gd','scripts/simulation/battle_simulation.gd']})
    assert len(items)==29 and len({x['id'] for x in items})==29 and len({x['name'] for x in items})==29
    assert {k:sum(r['talisman_type']==k for r in items) for k in ['instant','sustained','passive']}=={'instant':15,'sustained':9,'passive':5}
    assert sum(x['existing_item'] for x in items)==5
    assert sum(x['quality']=='凡品' for x in items)==12
    for x in items:
        assert x['cooldown']==x['insertion_cooldown']==0
        assert x['spirit_cost']==0 if x['talisman_type']=='passive' else x['spirit_cost']>0
        assert (ROOT/x['card_frame'].removeprefix('res://')).exists()
        assert x['id'] in existing if x['existing_item'] else x['id'] not in existing
        if x['existing_item']:assert existing[x['id']]['icon']==x['icon']
        else:assert not any(y['name']==x['name'] for y in catalog)
        limits='使用间隔：炼气期所有即用型符箓共用2秒。' if x['talisman_type']=='instant' else ('限制：炼气期默认同时仅1个持续型符箓生效，可受有效机制调整。' if x['talisman_type']=='sustained' else '触发：条件满足时自动消耗1张，产生一次效果。')
        cost='消耗：每次触发消耗1张符箓'+(f"、{x['spirit_cost']}点灵力。" if x['spirit_cost'] else '。')
        x['description_draft']=x['effect_text']+'\n'+cost+'\n类型：'+{'instant':'即用型','sustained':'持续型','passive':'被动型'}[x['talisman_type']]+'；炼气起可用，无上阵冷却。\n'+limits
    TARGET.write_text(json.dumps(payload,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')

    text='''# 符箓接入前总表｜2026-11-26

状态：**准备审阅，未接运行。** 三类规则、所有符箓无上阵CD、持续型启动一次付费、每叠被动同事件一次且无收益不消耗、筑基及以上本轮暂沿用2秒／1个均已确认。逐件分类、费用、新数值与新售价为本轮最终准备草案，等待统一审阅；不把编制完成称为游戏实现。

共29种：原5种＋新24种；12凡品、17良品；15即用、9持续、5被动。所有1×1、每叠最多10、每次耗1张、本体CD=0、上阵CD=0、炼气起用，不进入器物强化路线。既有5个ID和图片保持。原同名60秒、建议全符6秒、符箓战中3秒等待全部撤销。只有即用型保留角色层面的2秒共享使用后间隔。

**价格v2：**用户要求重点纠正价格与相对收益不匹配。11种分档调整，现有5种已采用符的价格保持，效果与灵力费未改；[定价对照与理由](talisman-pricing-review-20261126.md)。

机器清单：[29种数据与说明草案](sources/talisman-preflight-20261126.json)。它在docs/sources中，现有生成器不会读取，也没有写入运行data或assets。

## 1. 即用型15种

灵力为每张基础费用；实际支付沿已有费用修正与精度。攻击已发动但未命中仍消耗纸张、灵力并进入共享CD；施放前无合法效果目标则不消耗。无上阵等待不代表可以绕过尚未结束的即用共享CD。

| 名称 | 品级 | 效果 | 灵力 | 基价／买／卖 |
| --- | --- | --- | ---: | --- |
'''
    for x in items:
        if x['talisman_type']=='instant':text+=f"| {x['name']} | {x['quality']} | {x['effect_text']} | {x['spirit_cost']} | {x['base_price']}／{x['purchase_price']}／{x['sell_price']} |\n"
    text+='''
## 2. 持续型9种

灵力只在使用时一次性支付，后续不续费。炼气默认同时1个，已生效持续符不拦即用与被动。数量满时本轮建议不自动替换、不吞新符；同名不叠加、不提前刷新。避锋按剩余抵挡机会占名额；燃刃等按持续期限占名额。持续效果次数不属于CD。

| 名称 | 品级 | 效果 | 启动灵力 | 基价／买／卖 |
| --- | --- | --- | ---: | --- |
'''
    for x in items:
        if x['talisman_type']=='sustained':text+=f"| {x['name']} | {x['quality']} | {x['effect_text']} | {x['spirit_cost']} | {x['base_price']}／{x['purchase_price']}／{x['sell_price']} |\n"
    text+='''
## 3. 被动型5种

无灵力费用、无自身／上阵／内部CD、无额外数量上限；条件满足消耗1张、只产生一次效果。按单次收益分为基价2与4，买价3与6；续障／添烬高于资源回复类，不再全部同价。使用频率高且一张只有一次收益，不沿用旧限时多次型每张15的买价。仍需占格、实际持有符纸。

| 名称 | 一张效果 | 基价／买／卖 | 与旧稿的差别 |
| --- | --- | --- | --- |
'''
    for x in items:
        if x['talisman_type']=='passive':text+=f"| {x['name']} | {x['effect_text']} | {x['base_price']}／{x['purchase_price']}／{x['sell_price']} | {x['change_from_review']} |\n"
    text+='''
同一事件先确定各叠是否满足原始触发条件，再按固定盘面顺序逐叠处理；每叠最多消耗1张，下一张不在原事件中重复触发。后叠重新检查缺口／退款余额／状态容量等真实收益，无收益不消耗。原始条件快照不会被前叠补盾抹掉，但补满后后叠不能继续耗纸。

- 续障：普通盾原20容量、打空后两叠依次提供12＋8，各耗1张；第三叠已满不耗。必须整次攻击结算后且仍存活，不回头挡掉原攻击，不响应雷盾／剑幕、空盾受击、自耗和卸装截值。
- 回息：本轮实付9体力、两叠依次最多返6＋3；第三叠可返余额为0，不耗。每个攻击事件累计退款不超过实付，不能靠多叠复制已付体力。既有承力扣的独立恢复不改原支付事件，但返还自身不能再递归返还。
- 余泽：一项资源有合法缺口即可部分生效，两项都无缺口不耗。只读实际直接气血治疗，排除满血空治疗、生机、药效跳回；额外回体回灵不制造新的气血治疗事件。
- 添烬：检查本轮发动前已经存在灼烧；命中附加最多每叠一次。造成相克抵消或实际增层才算收益；容量已满且没有任何作用不耗，不以自己新施加的灼烧重新触发。
- 汲锋：一轮自主武器的真实直接气血损失作为一次事件；多分量不重复触发同一叠，流血／毒灼／反伤不触发；达到体力2/3时后叠不耗。

## 4. 收益与费用复核

本轮的算术核对不等于战斗平衡验证：

- 赤焰30／5灵、惊霆60／10灵，均为每灵力6点基础直伤。0～18秒连续使用10张惊霆，理论600基础伤、100灵力、120灵石购入成本；未计命中、防御、状态或其它装备耗灵。2秒共享CD是最大频率，不表示实际能无成本持续发动。
- 焚脉45直伤＋3层灼烧，费用按8＋2合10灵；贯甲45穿刺＋条件削甲8也取10灵。额外状态与削甲必须满足本件门槛，不能当作必中或直扣气血。
- 纯状态通常按ceil(层数/2)拟费：凝霜5／3灵、刻雷5／3灵、缚枝8／4灵、蕴电5／3灵；散灵3／2灵。清除型与受限产甲单独按2～3灵安排，未改原装备费用表。
- 燃刃t=0、3…27秒共10次×5=50层，启动2灵；上限、抵消、攻击时机、未命中和战斗提前结束都会削减兑现量。占持续名额30秒，不能拿50层当必然扣血50。
- 缚枝3层原累计基本增伤系数仅2%×(3＋2＋1)=12%，提高到8层后为72%；这是一个元素每轮消费一次、最终8层全部用完的无修正上界，真实值受攻击量、状态抵消与跨元素消费影响。
- 锐意改30秒＋40个百分点、无次数额度；基础武器暴击倍率1.5下，无概率封顶／抗暴等因素时，新增期望本体伤害约20%，同时能触发藏锋鳞衣。它只管自主武器，振威仍覆盖更多直接攻击且持续60秒；不将附炎等额外包乘武器暴击。
- 固垣改30秒内全部合格装备产甲＋50%、每次额外最多6，不设3次额度。若只有每9秒产3的单甲，30秒只能额外产约4.5，仍不如即时续甲；它的定位是多件产甲／复甲环／自主武器命中产甲的配置，价格拟降为基价4。
- 被动回体价格与已有丹药对照：益气丹现行基价8、买12，理论总回30体；汲锋买3回4体但须先伤及气血、最多至2/3，单位购入成本约0.75/体。没有将低价与无条件收益同时给予。

## 5. 已确认与待审边界

已确认：所有符箓无上阵CD；持续型启动一次支付；多叠被动同一事件各一次且无收益不消耗；三类基础使用规则。[已确认规则正文](talisman-type-rules-20261126.md)。

待审：本表24种新增品种及29种分类／费用、候选效果增量和售价。用户已确认：本轮筑基及以上也暂沿用即用2秒／持续1个，后续再设计高境界规则。持续满额时不自动替换、同名不刷新建议沿旧边界，未擅加主动解除功能。

待迁移代码支持、验收用例及素材清单见[接入准备与验收](talisman-integration-preparation-20261126.md)。

## 6. 逐件文案与素材位

新24图尚未绘制。统一1:1透明薄纸＋用途图案＋纵向朱砂符纹，沿锁定提示词；出图后只复制Downloads并按宽高各50%缩减，由用户转WebP放assets再授权绑定。下列路径仅是预留文件名，不代表资源已存在。材料标签统一符纸／朱砂符墨，仅内部使用。

'''
    for x in items:
        text+=f"### {x['name']}\n\n`{x['id']}` · {x['quality']} · {x['talisman_type']} · `{x['icon']}`\n\n{x['flavor_description']}\n\n"
        text+='\n'.join('> '+line for line in x['description_draft'].splitlines())+'\n\n'
    REVIEW.write_text(text,encoding='utf-8')
    print('Prepared 29 review-only specifications (15 instant / 9 sustained / 5 passive), 24 new art slots; runtime and assets untouched.')

if __name__=='__main__':
    main()
