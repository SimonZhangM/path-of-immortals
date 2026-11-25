"""Consolidate 45 equipment drafts + 6 cultivation artifacts; no runtime writes."""
from pathlib import Path
from collections import Counter
from copy import deepcopy
import hashlib
import json
import math
import sys
import openpyxl
import xlsxwriter
from PIL import Image, ImageDraw, ImageFont

sys.stdout.reconfigure(encoding='utf-8')
ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'output/spreadsheet';OUT.mkdir(parents=True,exist_ok=True)
ART=ROOT/'artifacts/equipment-master-review-20261115';ART.mkdir(parents=True,exist_ok=True)
STEM='物品统一审阅总表-51件-20261115'
FIRST='docs/sources/low-grade-expansion-review-2026-11-15.json'
SECOND='docs/sources/low-grade-batch2-2026-11-15.json'
SDK=Path('D:/SteamLibrary/steamapps/common/口袋修仙 Demo/ModSDK/reference/domains/items/base-item-public-catalog.json')
first=json.loads((ROOT/FIRST).read_text('utf-8'))
second=json.loads((ROOT/SECOND).read_text('utf-8'))
runtime=json.loads((ROOT/'data/maps/inventory_items.json').read_text('utf-8-sig'))
if any(r['id'].startswith('base.map_item.expansion_') for r in runtime):
    raise SystemExit('11月15日审阅生成器已冻结为历史来源。当前51件由tools/build_equipment_expansion.py生成，勿覆盖接入状态与原始审阅快照。')
growth=json.loads((ROOT/'data/cultivation_growth.json').read_text('utf-8-sig'))
sdk=json.loads(SDK.read_text('utf-8-sig'))['items']
perm_path=next((ROOT/'output/spreadsheet').glob('t01-03-*.xlsx'))
pw=openpyxl.load_workbook(perm_path,data_only=True)
perms={r[0]:r for r in list(pw['02_能力权限主表'].values)[5:] if r[0]}
items=[]

# First batch is normalized without discarding its detailed authored boundaries.
for old in first['items']:
    if old['category']=='工具':continue
    x=deepcopy(old);x['batch']='第一批';x['source_path']=FIRST
    x['form']=old['subtype'] if old['category']!='法器' else {'canglingpei':'佩','mingmujing':'镜','jiexipei':'佩','chengxinling':'铃','chengluping':'瓶'}[old['code']]
    x['attack_type']=old['damage_type'];x['artifact_type']=old.get('artifact_type','不适用')
    x['base_cost']={'hp':0,'stamina':old['stamina_cost'],'spirit':old['spirit_cost']}
    stats={}
    for key,label in [('damage','反击伤害' if old['code']=='huijidun' else '伤害'),('armor_capacity','护甲上限'),
                      ('recovery','回甲' if old['category']=='防具' else '恢复体力' if old['code']=='jiexipei' else '基础回血')]:
        if any(s[key] for s in old['stages']):stats[label]=[s[key] for s in old['stages']]
    st=old['stages'][0]
    x['internal_cooldown']=st['stat_value'] if st['stat']=='触发内置CD秒' else 0
    if st['stat'] not in ['无','触发内置CD秒'] and any(s['stat_value'] for s in old['stages']):
        stats[st['stat']]=[s['stat_value'] for s in old['stages']]
    x['stats']=stats
    x['stages']=[{'level':i,'cooldown':s['cooldown'],'values':{k:v[i] for k,v in stats.items()},'cost':deepcopy(x['base_cost'])} for i,s in enumerate(old['stages'])]
    x['purchase_realm']=old['supply_realm'];x['buy_price']=math.ceil(x['base_price']*1.5);x['sell_price']=x['base_price']//2
    x['material_basis']=old['material_recipe_basis'];x['local_reference']=old['reference'];x['tradeoff']=old['review']
    x['implementation']='需依共用条件/事件/被动能力接入；旧稿不代表已实现'
    x['source_snapshot']=deepcopy(old)
    items.append(x)
for old in second['items']:
    x=deepcopy(old);x['batch']='第二批';x['source_path']=SECOND;x['source_snapshot']=deepcopy(old)
    for st in x['stages']:st['cost']=deepcopy(x['base_cost'])
    items.append(x)

by_name={x['name']:x for x in items}
for x in items:
    x['changes']=[];x['review_status']='机制方向已讨论；具体数值待统一审阅'
    x['training_role']='战斗主用途；普通修炼不因本件防护/攻击效果直接增加功法进度'
    if x['category']=='武器':
        x['training_role']='可作实练武器：普通修炼供人物修为、不供选书；战斗特色按训练环境真实条件触发'
    elif x['category']=='法器' and x['artifact_type']=='恢复':
        x['training_role']='可作修炼续航候选；恢复量不产修炼收益，特殊条件/血费用/待发需另接训练支持'
    if x['name']=='藏灵佩':x['training_role']='原稿为战斗内灵力容量加成，本轮不自动扩为场外/训练上限'
    x['breakthrough_note']='如获准进入突破阵盘，沿现行实际支付体力+灵力1:1计值；气血费用和恢复量不计'

# User-confirmed direction, deferred runtime implementation. Amount/cost/timing retained.
x=by_name['引灵法衣']
x['stats']['恢复普通灵盾']=x['stats'].pop('回甲')
x['feature']='灵力产盾'
x['rules']='提供护甲上限8/10/13；每6/5.8/5.5秒耗灵1恢复普通灵盾6/7/9。盾池已满时本轮不付款并重开CD；可恢复且灵力不足时也不付款并重开CD。普通灵盾受其统一池上限限制，不以护甲是否已满决定发动。原水属性灵甲身份和护甲容量保持。'
x['changes'].append('用户确认：回甲6/7/9改为恢复普通灵盾6/7/9；费用、CD、容量保持，待统一接入。')
x=by_name['听雨袖'];x['stats']['触发恢复普通灵盾']=x['stats'].pop('触发回甲');x['feature']='施法产盾'
x['rules']=x['rules'].replace('恢复护甲','恢复普通灵盾').replace('没有法术时不回甲','没有法术时不产盾')+' 盾池满无有效收益，不占本次ICD。护甲上限贡献保持。'
x['changes'].append('用户确认：施法触发回甲3/4/5改为恢复普通灵盾3/4/5；ICD6秒和零费用保持。')
x['local_reference']=x['local_reference'].replace('回甲','产盾')
x['implementation']='需接真实功法施放事件，最终写入普通灵盾池'
x=by_name['玄纱巾'];x['changes'].append('原本没有回甲效果，因此不凭空增加周期产盾；灵甲身份和原有被动保持。')

# Draft revision for review, NOT represented as user-approved numbers.
x=by_name['抱关盾'];x['stats']={'护甲上限':[8,10,13],'开场护甲':[5,6,8],'周期回甲':[2,3,4]}
for i,st in enumerate(x['stages']):st['cooldown']=[12,11.8,11.5][i]
x['mode']='开场一次＋周期轮转';x['feature']='开场护甲＋慢速回甲'
x['rules']='战前已上阵时，战斗开始授予开场护甲5/6/8，同名只取最高一件，受统一上限限制；战内换入不补发。之后每12/11.8/11.5秒回甲2/3/4，所有同名盾各自正常轮转。护甲上限8/10/13正常贡献。满甲不储存回甲，换出换回不重置开场次数；其他计时沿现行整理/新入阵规则。'
x['tradeoff']='本轮建议：削减原容量9/11/14与初甲6/8/10，换慢速持续回甲；不只在原预算上叠收益。2格盾，持续回甲比铁盾每9秒回3慢，但开场保护及容量更好。'
x['changes'].append('待审修订：容量9/11/14→8/10/13；初甲6/8/10→5/6/8；新增回甲2/3/4与CD12/11.8/11.5秒；无费用。')
x['review_status']='抱关盾修订方案待审，未将建议当作用户定案'
x['implementation']='需接战前装备初甲事件与同名开场额度；普通周期回甲复用共用效果，仍待运行验证'
x['art']='竖向两格厚铁盾、木衬与闭合门环纹，保持原物品完整轮廓。'

# Explicitly retain strong competing designs and flag them instead of deleting silently.
AUDIT=[
 ['计数范围','45＋6＝51','原15装备＋30装备＋6修炼法器；原两件暂缓工具、四件已接采集工具、6件现有灵甲及导引石均不重复计入。'],
 ['确认与建议','灵甲/抱关盾','灵甲回甲转普通灵盾是用户确认方向；抱关盾慢回甲及新六件具体数值为本轮审阅建议；全部运行修改延后。'],
 ['灵甲容量','仅改恢复去向','护甲上限、甲型权重、防御元素不改成灵盾容量；本来无回甲的不新增产盾；雷蕴/其他状态保持。'],
 ['御灵剑/灼锋剑/两仪分刃','保留差异','纯耗灵单属性、读既有灼烧、固定双属性分量，不能只按伤害排序；双分量仍一个攻击事件。'],
 ['镇岳重锤/鸣鼓锤','保留差异','4格高单击与2格施法充能不同；无同形态高一品实物时强化仍是预算。'],
 ['明目镜/定位砚','命中收益易封顶','前者全主动武器小加成，后者上邻单武器大加成；95%或以上命中时额外收益很小，保持100%裁剪与必闪规则。'],
 ['节息佩/扶息炉/静养盂','恢复用途分工','低体应急、耗灵补最后1/3、修炼专用零费双恢复；不因都回体就视作重复。'],
 ['引灵法衣/听雨袖/回潮软甲','产盾渠道分工','周期耗灵、施法触发、真实治疗转盾；回潮为轻甲，其原机制不受本次灵甲替换影响。'],
 ['蓄波璧/引壁旗/守命陶偶','统一盾池上限','扩容、持续产盾、一次救急；炼气基础上限20，守命陶偶强化23/29可能溢出，不能单看面板升级幅度。'],
 ['抱关盾/回棘盾','盾用途分工','开场加慢回甲、待发反击；后者本来无回甲，容量仍可由其他器具填充。'],
 ['行云护腿/守隅靴','常驻闪避与位置收益','行云固定闪避3个百分点且不回甲；守隅依赖角落回甲；不是同一效果改名。'],
 ['澄心铃/疏脉梳','清除通道分开','整份虚弱与削毒蚀层数；不扩大为通用净化/解控。'],
 ['沥血壶/匀息盘/扶息炉','正收益循环待平衡','血→灵→体→血可形成有CD和占格成本的资源再生；普通修炼只给合格导引/实练记账，不给恢复动作冒充导引。突破真实体灵费用可能计值，必须另验证。'],
 ['导引石/调元尺/凝息盘/合息圭/留真盏','按支付来源分工','旧石免费赠与但不另计51；纯体、纯灵、双资源、留灵条件各有空间/资源取舍；不给凭空修炼倍数，不提高日预算。'],
 ['小阵盘位置','边缘条件折扣小','踏隙枪在3×3盘上几乎必贴边；其条件不是稀有收益。定位砚和引壁旗也需审真实占格成本。'],
 ['场景与来源','新六件修炼专用','新四件导引供所有合格选书；新两件恢复不直接供进度。书本不上阵、地点选书数与灵根门槛不变。战斗法器不因耗灵自动成为导引器。'],
 ['修炼强化','四件费用递增为特例建议','沿导引石提升真实吞吐的思路，四新导引器强化增加支付量并缩CD；非全装备涨消耗规则。功能/恢复分类不会随场景改名。'],
 ['强化对标','尚未实战定案','51件给153阶段完整预算；良品尚缺对应上品，同形态凡品对标缺口仍标待审。原73凡品强化不自动解锁。'],
]

def add_training(code,name,q,form,size,mat,detail,mode,cd,costs,stats,feature,rules,tradeoff,price,permission,training_kind,art):
    role='功能' if training_kind=='导引' else '恢复'
    x=dict(code=code,proposed_id='draft.training.'+code,name=name,batch='本轮新增',source_path='本生成器',
      quality=q,category='法器',form=form,size=size,element='无',attack_type='不适用',armor_type='不适用',
      artifact_type=role,artifact_role='utility' if role=='功能' else 'recovery',material_type=mat,material_detail=detail,
      mode=mode,internal_cooldown=0,base_cost=dict(zip(['hp','stamina','spirit'],costs[0])),stats=stats,
      feature=feature,rules=rules,tradeoff=tradeoff,base_price=price,buy_price=math.ceil(price*1.5),sell_price=price//2,
      shop='青石镇·宗门商铺／法器',usable_realm='凡人' if code=='tiaoyuanchi' else '炼气一层',
      purchase_realm='凡人' if code=='tiaoyuanchi' else '炼气一层',materials=[['粗灵玉',4 if q=='凡品' else 8],['灵玉',2 if q=='凡品' else 4]],
      material_basis='灵玉本体或内置导灵芯；每次任选一种，复合外壳不额外加料',enhancement_fees=[4,8] if q=='凡品' else [8,16],
      permissions=sorted(set(['C001','C002','C003','C004','C005','C029','C082','C085']+permission)),
      training_role='普通修炼＋突破专用；'+('直接支付导引，供人物修为及所有合格选书' if training_kind=='导引' else '仅恢复支持，不直接产进度'),
      training_kind=training_kind,battle_eligible=False,training_eligible=True,breakthrough_eligible=True,
      breakthrough_note='沿突破真实体力＋灵力支付1:1，不加地点/修为加成，无普通日预算；恢复和气血费用不计',
      art=art,hit_chance=None,crit_chance=0,crit_multiplier=1,key_item=False,sellable=True,grant_on_start=False,craftable=False,
      drop_chance=0,enhancement_eligible=True,changes=['本轮新增；机制与数值均供用户审阅，未接入'],
      review_status='新增设计待审',implementation='需将导引/恢复场景资格数据化；不能仅新建JSON就宣称已可运行',
      local_reference='当前CultivationTraining/MapCultivationSession及导引石、聚元环、行气珠；未复制SDK数值',
      fixed_parameters={},source_snapshot=None)
    x['stages']=[dict(level=i,cooldown=round(cd-[0,.2,.5][i],1) if cd else 0,
        values={k:v[i] for k,v in stats.items()},cost=dict(zip(['hp','stamina','spirit'],costs[i]))) for i in range(3)]
    items.append(x)

add_training('tiaoyuanchi','调元尺','凡品','尺',[1,1],'木质','短硬木尺、嵌粗灵玉导息片','周期导引',4,
 [[0,3,0],[0,4,0],[0,5,0]],{},'体力导引',
 '仅修炼/突破，每4/3.8/3.5秒实际消耗体力3/4/5进行一次导引；不造成伤害。普通修炼为人物修为及所有合格选书供给同一份合格预算；费用不足不扣费/不产出，进入下一轮。没有额外效率倍率。',
 '比当前未强化导引石2体/3秒吞吐略高，但更耗体；为凡人提供可购买的另一选择，不替代剧情赠石。',128,[],'导引',
 '短木尺斜置单格，刻度化为气纹、玉片嵌于尺端，非现代直尺。')
add_training('ningxipan','凝息盘','凡品','盘',[1,1],'石质','小石盘、中心灵玉芯','周期导引',6,
 [[0,0,3],[0,0,4],[0,0,5]],{},'灵力导引',
 '仅修炼/突破，每6/5.8/5.5秒实际消耗灵力3/4/5导引一次；不耗体、不攻击。导引书籍资格沿地点/灵根/境界，所有合格所选书均读同份预算。费用不足本轮无收益、不部分支付。',
 '让炼气后的灵力参与稳定修习；会与法术/其他耗灵器争资源。高阶段可能先触及地点日预算，不能当成无限加速。',176,[],'导引',
 '单格浅灰圆石盘，玉心与内收气纹，透明底，完整圆形。')
add_training('jingyangyu','静养盂','凡品','盂',[1,1],'陶瓷','青灰陶盂、内置灵玉芯','周期轮转',9,
 [[0,0,0]]*3,{'恢复体力':[5,6,8],'恢复灵力':[4,5,6]},'修炼双恢复',
 '仅修炼/突破，每9/8.8/8.5秒恢复体力5/6/8和灵力4/5/6，各自最多到各自有效上限2/3；一项已满仍可恢复另一项，两项均满时无收益并进入下一轮。无费用、无数量消耗。恢复事件不直接生成修为/书籍进度。',
 '一格兼顾体灵，单资源恢复速率低于行气珠/聚元环；不能在战斗中自动恢复，也不补到满值。',180,[],'恢复',
 '一只小陶盂，内外两道淡色气纹、底部玉芯，单格俯视三分之二。')
add_training('hexigui','合息圭','良品','圭',[1,2],'玉质','长形双槽玉圭、短绳结','周期导引',5,
 [[0,4,2],[0,5,3],[0,6,4]],{},'体灵并用导引',
 '仅修炼/突破，每5/4.8/4.5秒同时支付体力4/5/6及灵力2/3/4。两项均足才整组提交并导引一次，一项不足均不扣。只有一个支付/导引事件，不拆成两次喂给监听器；普通修炼按两资源系数相加后受日预算限制。',
 '两格且两种资源都要续航，单资源枯竭就停本轮；能同时利用两种恢复来源，不提高地点上限。',320,['C086'],'导引',
 '竖向两格长玉圭，两条气槽并行归一，不画成阵盘底座。')
add_training('xingxiling','醒息铃','良品','铃',[1,1],'金属','小铜铃、灵玉铃舌','事件计数',0,
 [[0,0,0]]*3,{'每4次导引恢复体力':[3,4,5]},'导引后补体',
 '仅修炼/突破，监听本方有导引资格器具实际成功支付体力或灵力的导引事件，每4次恢复体力3/4/5至上限2/3；导引石及本批四件导引器可计，武器/功法法术/恢复动作均不计。多资源仍算1次；失败/免费空事件不计。角色同名共用0～3计数，只按已生效最高阶段一件恢复，满体也消耗该第四次机会而不囤积。',
 '频率取决于实际导引动作，单低频器收益很小；无固定周期、不自触发。暂停/换装保留会话计数，关闭整个修炼或突破会话后清零；重开需再完成4次真实支付，没有开场赠额。',256,['C017','C020','C022'],'恢复',
 '单格小铜铃、短青绳与内收玉舌，不画音波光环。')
add_training('liuzhenzhan','留真盏','良品','盏',[1,1],'玉质','厚壁玉盏、内刻留息线','周期待发导引',5,
 [[0,0,5],[0,0,6],[0,0,7]],{},'保留灵力余量',
 '仅修炼/突破，主CD5/4.8/4.5秒完成后等待当前灵力达到有效上限60%，且足以支付灵力5/6/7；满足后实际扣费导引一次并重开CD。不足继续待发，不把等待当有效导引。60%是发动前阈值，扣费后可以低于60%，并非硬保底线；不改其他器具消耗。',
 '灵力充裕时吞吐高，低于阈值会停候，适合留资源给其他动作；条件不是突破成功率加成，未放开任何额外修炼渠道。',280,['C011','C012'],'导引',
 '单格厚壁白玉盏，盏内留一圈清晰刻线，柔和低亮，非发光水池。')

# 2026-11-15 follow-up: attach additional effort to real practice actions.
# Keep the original declarations above as draft history; only these revisions export.
SUPPORT_RULE='仅普通修炼/突破生效；按指定方向正交贴边选择一个已生效目标，多格同件只计一次，多个候选按阵盘从上到下、从左到右取首个，不按资源动态换靶。只修改目标自主实练动作的费用，本件无主CD、无独立支付或导引事件。目标实际发动时原费用与追加费用合并一次原子支付；不足整组费用则本次不追加，目标按原规则决定是否发动，不单独扣追加费用。禁用/冻结/未完成入阵的辅助不生效；没有目标或目标未实际发动不扣费。每个目标同一动作最多接受一件本批训练辅助，同名优先最高阶段，异名按阵盘扫描优先，不叠加、不递归。普通修炼仅将本件明确追加且实际支付的费用并入该目标原有合格输入，不把多武器等其他附加费一并放开；武器只供人物，法术供人物及同系合格选书，仍受模式/地点日额度限制。突破合并实际支付一次按1:1记账；不另建all来源或复制收益。'
support_specs=[
 ('tiaoyuanchi','右邻武器加练','右','武器（原基础体力费用>0）',{'目标追加体力消耗':[1,2,3]},[0,1,0]),
 ('ningxipan','上邻法术凝息','上','已习得功法法术（原基础灵力费用>0）',{'目标追加灵力消耗':[1,2,3]},[0,0,1]),
 ('hexigui','左邻法术体灵合练','左','已习得功法法术（原基础灵力费用>0）',{'目标追加体力消耗':[1,2,3],'目标追加灵力消耗':[1,2,3]},[0,1,1]),
 ('liuzhenzhan','下邻法术余灵加练','下','已习得功法法术（原基础灵力费用>0）',{'目标追加灵力消耗':[2,3,4]},[0,0,2]),
]
for code,feature,direction,target,stats,base_extra in support_specs:
    x=next(v for v in items if v['code']==code)
    x['previous_training_draft']=deepcopy(x)
    x.update(mode='定向邻接费用辅助',training_kind='邻接辅助',feature=feature,stats=stats,
      base_cost={'hp':0,'stamina':0,'spirit':0},target_direction=direction,target_filter=target,
      training_role='修炼/突破辅助；额外费用随目标真实动作支付并继承目标收益资格，本件不独立产进度',
      rules=f'只影响{direction}方正交相邻的一件{target}。'+SUPPORT_RULE,
      tradeoff='需同时投入辅助与目标的占格；按目标实际发动频率获得加练机会，不缩短目标CD、不加伤害、不扩大书籍资格。',
      implementation='需共用方向选靶、训练费用修正及来源记账支持；现有修炼忽略部分附加费，须显式接入本类合格追加量，未实现',
      permissions=sorted(set(['C001','C002','C004','C005','C018','C029','C031','C082','C085','C103']+(['C086'] if code=='hexigui' else [])+(['C011'] if code=='liuzhenzhan' else []))),
      changes=['用户否定独立纯消耗练功；改为指定方位目标实际动作的追加费用辅助，具体方向/数值为修订建议。'],
      review_status='邻接辅助方向按用户反馈修订；目标、数值及不叠加细则待审')
    if code=='liuzhenzhan':
        x['rules']='追加费用只在目标发动前当前灵力达到有效上限60%时启用；低于阈值仍允许目标按原费用发动，60%不是支付后硬下限。'+x['rules']
        x['tradeoff']+=' 灵力不足阈值时停止加练，不阻塞原法术。'
    x['stages']=[{'level':i,'cooldown':0,'values':{k:v[i] for k,v in stats.items()},'cost':{'hp':0,'stamina':0,'spirit':0}} for i in range(3)]
    x['permission_exceptions']={'C031':'用户本轮明确提出方位相邻辅助，限调元尺/凝息盘的修炼场景；不扩为凡品战斗邻接通例，具体方案待审'} if x['quality']=='凡品' else {}
x=next(v for v in items if v['code']=='xingxiling')
x['feature']='实练后补体';x['stats']={'每4次实练恢复体力':[3,4,5]}
x['rules']='仅修炼/突破，监听自身武器或已习得功法法术自主实练的成功付费动作，每4次恢复体力3/4/5至上限2/3；命中与否不影响已成功动作。原费用与训练追加费用合为一次，双资源/多段也只算一次；失败、恢复动作、导引石及其他纯导引事件不计。同名共用0～3会话计数，只按已生效最高阶段一件恢复，满体仍消耗第四次机会；暂停/换装保留计数，会话结束清零，受控不计数不补发。'
x['tradeoff']='依赖实际练武/施法频率；不限定必须携带本批辅助，但不能靠纯扣资源或恢复动作触发。'
x['changes']=['为配合四件邻接辅助，计数来源由成功导引改为成功付费的武器/功法法术实练；具体数值保持，待审。']
AUDIT[13]=['四件训练辅助','取消独立纯消耗','调元尺右邻武器、凝息盘上邻法术、合息圭左邻法术、留真盏下邻法术；目标真实发动才追加费，继承目标原收益资格。导引石为既有物品，不随本轮改动。']
AUDIT[15]=['场景与来源','新六件修炼专用','四件辅助无独立产出，两件恢复仅续航；武器追加费用不供书籍，法术追加费用只供同系合格书。']
AUDIT[16]=['修炼强化与权限','增加目标追加量','四辅助无自身CD/费用，强化只增追加量；凡品两件定向邻接是用户本次要求的特定设计例外，非矩阵常规许可。']

MASTER_RULES={
 '审阅状态':'本总表是当前统一审阅入口；旧两批保留为历史输入。第二批机制方向获认可，具体数值仍审。用户已确认灵甲回甲改为普通灵盾并要求之后一起改；本轮仅设计/汇总，不写运行、图片或存档。',
 '计数':'第一批15＋第二批30＋新增修炼法器6＝51件；19凡品、32良品；13武器、12防具、26法器。两件旧暂缓工具不纳入；已有6灵甲变更附录与导引石对照不增新物品数。',
 '类型':'武器器型、攻击类型、护甲甲型、法器用途、主辅材质及元素分列。盾反固定无属性钝击，回棘盾土防御元素不继承给反击。双元素攻击分量不复制总伤害；书本禁入阵。',
 '空间':'列×行矩形全占、不可旋转；身甲最多1件，头具沿当前限制，其他护具不按部位限1。位置条件看阵盘可用边界，方向邻接只认指定边正交接触；同一多格目标只计一次。',
 '灵甲确认':'全部灵甲原本的恢复护甲效果改为恢复普通灵盾，含周期与事件触发；保留原量、费用、CD/ICD、护甲上限、元素与其他状态。无回甲项不凭空加产盾。普通灵盾走统一池与30%吸收，雷蕴/雷盾规则另行保留。',
 '支付与恢复':'费用整组支付，失败不部分扣；恢复受各项上限，已超该上限不削现值。气血费用不是伤害，沥血壶扣后必须活着。基础命中武器90%/伤害法器95%，普通暴击仅合格主动武器5%×1.5；反击/派生不借标签得暴击。',
 '时序':'逐件规则为准：战前已上阵从完整主CD起步，真正战内新入阵走3秒后主CD；同次暂停整理保留已有计时。普通轮转资源不足空转/重开；待发等条件实际生效才付款，默认开启、可关闭，不以手动绕过。日界线不重置；每战额度/ICD/计数不通过换出换入刷新；控制不记事件不补发，固有加成按现行保留。',
 '事件ICD':'第二批事件器具入阵完成后先等完整ICD；同名共享，选收益最高且能支付的一件，平局固定逐行从左到右。无有效收益/费用不足不占机会，下次真实事件才重试，成功后开ICD。第一批药络护腕按其逐件规则满甲仍可消耗机会；新醒息铃无ICD，只依4次成功实练计数，满体同样消耗第四次机会。',
 '伤害来源':'基础闪避已计入基础命中，不重复扣10%；双属性刃共用一次命中/暴击，各分量分别修正。同基础百分比加算，名义伤害最低0。落烬盏为事件派生法器伤害，不普通暴击、不读共鸣、不触发连携/追击或新增状态。SPELL是攻击类型，不能据此认成功法法术。',
 '恢复与盾甲':'所有回甲受统一护甲池上限限制；普通开战当前护甲0，抱关盾为明写的初甲例外。普通灵盾基础容量凡人至化神10/20/30/40/50/60，加明确加成，溢出不保存。气血费用不经过受击/护盾/减伤/免死；恢复及资源改变不再同刻调用原器具形成递归。',
 '同名':'基础攻击/容量/普通回甲各件依规则运行；特殊静态加成同名取最高。事件同名ICD按各件明文共享；新增醒息铃同名只一个会话计数，抱关盾初甲只取最高但各件周期回甲正常。',
 '灵甲与训练':'护盾恢复本身不产修炼收益。战斗恢复/功能物品适合练功不等于已接入训练；当前训练需补待发和事件协议。藏灵佩原稿只保证战斗容量，不自行扩到训练上限。',
 '普通修炼':'60模拟秒/日，人物境界与地点承接等级取较低，倍率3^max(0,等级-1)。合格导引支付给人物与所有合格选书；武器实练只供人物；功法法术可供人物，书籍部分仅匹配同系合格选书。各自再按修为/功法/兼修模式系数1/0、0/1、0.6/0.6结算；多本合格书各自完整份额，不平均分。',
 '预算':'瀑下静台系数体0.1/灵0.25、炼气日预算12、可选2书；凡人日预算至多6。镇修炼所参数体0.12/灵0.18、预算11、1书，但当前入口关闭，不能视为新器具现成投放点。先扣日预算再按模式与已有修为加成结算，不新设效率倍数。',
 '突破':'首次引气现行200点、10模拟秒/日、30日期限；按实际体力+灵力支付1:1，不吃普通地点倍率/预算/修为加成。新六件仅是适用性设计，不给未开放的后四次面板新增规则或概率。恢复、气血费用不直接计值。',
 '六新器场景':'只在普通修炼与突破会话生效；四件邻接辅助本身无CD、无费用、无独立导引，不产生all来源。仅给指定方位目标的真实自主实练追加费用，继承其原收益资格；两件恢复只做续航。旧导引石不改。',
 '邻接结算':'同一目标每次动作只受一件本批辅助，不叠加；同名取最高阶段、异名按阵盘扫描优先。原费用与追加费用整组支付；付不起整组时取消本次追加，原动作按原规则处理。无目标/未发动/受控不扣附加费；额外支付只记一次。',
 '修炼强化':'四件邻接辅助强化只增加目标追加量，不缩目标CD；各阶段本件自身费用和CD均0。静养盂维持周期恢复，醒息铃改计真实付费的武器/功法法术实练，每4次补体，恢复不产进度。',
 '凡品邻接例外':'现有权限矩阵C031凡品为—，本次按用户要求为调元尺/凝息盘记特定修炼辅助例外；不将其称为常规许可，不扩大凡品战斗邻接权限。方向、目标、数值与互斥均为本轮具体建议。',
 '强化':'首次主装+2件同类同品未强化辅装；二次主装+1件同类同品一次强化辅装，成功率100%。武器按攻击类别，防具按甲型，法器按用途，不要求同名；每次工艺料只选一种，两阶段同量。普通主CD累计-0.2/-0.5，ICD/条件/概率/延迟/状态量不自动升。',
 '经济与投放':'买价ceil(基价×1.5)、卖价floor(基价×0.5)，强化无售价溢价。凡品手工4/8沿现行，良品8/16及新配方为建议。按对应店同品同类等权候选池、抽中当月1件；不是保证出售。无默认赠送/掉落/打造/升品，非关键、正常占袋容量。',
 '预算限制':'153阶段是完整审阅预算，不是已平衡值。良品缺真实上品对照，部分凡品缺同机制良品；原73凡品强化仍不自动解锁。资源循环、临界命中、产盾溢出、小盘边缘收益需之后实战验证。',
 '实现':'从Data→Registry→Simulation→State→UI接入；需共用训练费用修正、方向目标筛选与实练计数。当前普通修炼只记合格基础费用，不能声称目标额外消耗已自动产出。只接本类明确训练追加量，不全局开放其他附加费收益；不为普通物品另建脚本。',
 '美术':'统一现用仙侠手绘、透明背景、完整主体，按占格构图。每件已列形态；本轮没有生成或替换图片。',
}

# Complete stages after the approved routing and draft shield rebalance.
for idx,x in enumerate(items,1):
    x['review_no']=f'{idx:02d}';x['review_status']=x.get('review_status','待审')
    for i,st in enumerate(x['stages']):st['values']={k:v[i] for k,v in x['stats'].items()}
    x['training_kind']=x.get('training_kind','非导引')
    x['permission_evidence']=[{'id':p,'name':perms[p][1],'allowance':perms[p][4 if x['quality']=='凡品' else 5], 'exception':x.get('permission_exceptions',{}).get(p,'')} for p in x['permissions']]

armor_migration=[]
for r in runtime:
    if r.get('category')!='armor' or r.get('armor_type')!='灵甲':continue
    recovery=[e for e in r.get('effects',[]) if e.get('effect')=='restore_armor']
    other=[e for e in r.get('effects',[]) if e.get('effect')!='restore_armor']
    armor_migration.append({'id':r['id'],'name':r['name'],'current_capacity':r.get('armor_capacity',0),
       'cooldown':r['cooldown'],'spirit_cost':r.get('spirit_cost',0),'old_recovery':sum(e.get('value',0) for e in recovery),
       'new_barrier_recovery':sum(e.get('value',0) for e in recovery),'other_effects_unchanged':other,
       'change':'restore_armor→barrier；触发/量/费用保持' if recovery else '原无回甲；无对应转换，不新增产盾',
       'status':'用户确认方向；待之后统一改运行','source_record':deepcopy(r)})

names=[x['name'] for x in items]
assert len(items)==51 and len(set(names))==51
assert Counter(x['quality'] for x in items)=={'凡品':19,'良品':32}
assert Counter(x['category'] for x in items)=={'武器':13,'防具':12,'法器':26}
assert not set(names)&{x['name'] for x in runtime+sdk}
assert len({x['proposed_id'] for x in items})==51
assert {x['proposed_id'] for x in first['items'] if x['category']!='工具'} <= {x['proposed_id'] for x in items}
assert {x['proposed_id'] for x in second['items']} <= {x['proposed_id'] for x in items}
assert sum(len(x['stages']) for x in items)==153
supports=[x for x in items if x['training_kind']=='邻接辅助']
assert len(supports)==4
assert all(st['cooldown']==0 and sum(st['cost'].values())==0 for x in supports for st in x['stages'])
assert sum(bool(p['exception']) for x in items for p in x['permission_evidence'])==2
assert not any(x['training_kind']=='导引' for x in items[-6:])
for x in items[:45]:
    old=x['source_snapshot']
    assert x['proposed_id']==old['proposed_id'] and x['name']==old['name']
    assert x['size']==old['size'] and x['quality']==old['quality']
    assert x['materials']==old['materials'] and x['base_price']==old['base_price']
    if x['name']!='抱关盾':
        assert [s['cooldown'] for s in x['stages']]==[s['cooldown'] for s in old['stages']]
    if x['batch']=='第二批' and x['name'] not in ['抱关盾','听雨袖']:
        assert x['stats']==old['stats'] and x['rules']==old['rules']
for name,previous,new in [('引灵法衣','recovery','恢复普通灵盾'),('听雨袖','触发回甲','触发恢复普通灵盾')]:
    x=by_name[name];old=x['source_snapshot']
    expected=[s['recovery'] for s in old['stages']] if name=='引灵法衣' else old['stats'][previous]
    assert x['stats'][new]==expected
    expected_capacity=[s['armor_capacity'] for s in old['stages']] if name=='引灵法衣' else old['stats']['护甲上限']
    assert x['stats']['护甲上限']==expected_capacity
    expected_cost={'hp':0,'stamina':old['stamina_cost'],'spirit':old['spirit_cost']} if name=='引灵法衣' else old['base_cost']
    assert all(s['cost']==expected_cost for s in x['stages'])
assert len(armor_migration)==6 and sum(bool(x['old_recovery']) for x in armor_migration)==4
known_mats={r['name'] for p in ['data/maps/minerals.json','data/maps/enhancement_materials.json'] for r in json.loads((ROOT/p).read_text('utf-8-sig'))}
for x in items:
    assert x['material_type'] and x['material_detail'] and x['art'] and x['rules']
    assert all(n in known_mats and q>0 for n,q in x['materials'])
    assert all(p['allowance'] in ['◎','○','基础'] or p['exception'] for p in x['permission_evidence']),x['name']
    assert len(x['size'])==2 and all(isinstance(v,int) and v>0 for v in x['size'])
    assert all(v>=0 for st in x['stages'] for v in list(st['values'].values())+list(st['cost'].values())+[st['cooldown']])
    if x['armor_type']=='灵甲':assert not any('回甲' in k for k in x['stats'])
    if x['category']=='武器':assert x['attack_type'] in ['斩击','穿刺','钝击','法术型']
    if x['category']=='防具':assert x['armor_type'] in ['轻甲','重甲','灵甲']
    if x['category']=='法器':assert x['artifact_type'] in ['攻击','防护','恢复','功能']
    assert x['buy_price']==math.ceil(x['base_price']*1.5) and x['sell_price']==x['base_price']//2
    for i,st in enumerate(x['stages']):
        assert st['cooldown']==(round(x['stages'][0]['cooldown']-[0,.2,.5][i],1) if x['stages'][0]['cooldown'] else 0)

source_paths=[FIRST,SECOND,'data/maps/inventory_items.json','data/cultivation_growth.json','data/shops/trade_rules.json',
 'scripts/simulation/cultivation_training.gd','scripts/map/map_cultivation_session.gd','docs/cultivation-runtime-2026-10-19.md',
 'docs/01_核心定案_七系功法与战斗规则.md',str(perm_path.relative_to(ROOT)).replace('\\','/')]
payload={'version':2,'date':'2026-11-15','status':'unified_review_not_runtime','common_rules':MASTER_RULES,'items':items,
 'existing_spirit_armor_migration':armor_migration,'cross_batch_audit':AUDIT,
 'source_sha256':{p:hashlib.sha256((ROOT/p).read_bytes()).hexdigest() for p in source_paths},
 'sdk_name_check':{'path':str(SDK),'sha256':hashlib.sha256(SDK.read_bytes()).hexdigest(),'count':len(sdk)},
 'counts':{'total':51,'stages':153,'quality':dict(Counter(x['quality'] for x in items)),
           'category':dict(Counter(x['category'] for x in items)),
           'artifact_roles':dict(Counter(x['artifact_type'] for x in items if x['category']=='法器'))}}
(ROOT/'docs/sources/equipment-master-review-2026-11-15.json').write_text(json.dumps(payload,ensure_ascii=False,indent=2)+'\n','utf-8')

def stats_text(x,i=0):return '；'.join(k+str(v[i]) for k,v in x['stats'].items()) or '按实际体灵支付导引，无直接伤害/恢复'
def cost_text(x,i=0):return '/'.join(str(x['stages'][i]['cost'][k]) for k in ['hp','stamina','spirit'])
def type_text(x):return x['attack_type'] if x['category']=='武器' else x['armor_type'] if x['category']=='防具' else x['artifact_type']
def size_text(x):return '×'.join(map(str,x['size']))
def phase_text(x):return '；'.join(k+' '+ '→'.join(map(str,v)) for k,v in x['stats'].items()) or '导引输入见阶段费用'
def armor_effects_text(m):return '；'.join(e.get('status',e['effect'])+' '+str(e.get('value',0)) for e in m['other_effects_unchanged']) or '无'

# All-in-one markdown review, organized by category for browsing rather than batch.
doc=['# 物品统一审阅：45＋6＝51件','',
 '**2026-11-15｜当前合并审阅入口，未接运行。** 19凡品、32良品；13武器、12防具、26法器。原45件没有删漏，新6件为修炼法器。',
 '', '[完整工作簿](../output/spreadsheet/'+STEM+'.xlsx) · [结构化总表](sources/equipment-master-review-2026-11-15.json)',
 '', '## 这次先看什么','',
 '1. 本表中的灵甲回甲已按用户要求改为普通灵盾；运行仍未改。容量、元素、其他状态保持。',
 '2. 抱关盾列为修订建议：容量8/10/13，初甲5/6/8，周期回甲2/3/4，CD12/11.8/11.5秒；尚未定案。',
         '3. 六件修炼法器已按反馈修订：四件改为指定方位邻接辅助，无独立纯消耗导引；醒息铃改计武器/法术真实实练，静养盂保持。',
 '4. 后面的跨批检查集中列出近似定位、组合收益、溢出与待实战验证项。旧两批表仅作为来源，本总表优先。',
 '', '## 统一规则','']
doc+=['- **'+k+'：**'+v for k,v in MASTER_RULES.items()]
doc+=['','## 新增6件修炼法器','','| 编号 | 物品 | 品级·用途 | 占格 | 基础效果 | 主要取舍 |','| --- | --- | --- | --- | --- | --- |']
for x in items[-6:]:doc.append(f"| {x['review_no']} | {x['name']} | {x['quality']}·{x['artifact_type']} | {size_text(x)} | {x['feature']}；CD{x['stages'][0]['cooldown']}秒；血/体/灵费{cost_text(x)}；{stats_text(x)} | {x['tradeoff']} |")
doc+=['','## 现有灵甲待统一修改清单（不计入51件）','','| 现有物品 | 周期 | 旧回甲→新普通灵盾 | 保持的护甲上限 | 其他效果 |','| --- | --- | --- | --- | --- |']
for m in armor_migration:
    eff=armor_effects_text(m)
    doc.append(f"| {m['name']} | {m['cooldown']}秒 | {m['old_recovery']}→{m['new_barrier_recovery']}"+('（原无回甲，不新增）' if not m['old_recovery'] else '')+f" | {m['current_capacity']} | {eff} |")
doc+=['','候选灵甲：引灵法衣6/7/9回甲→同量普通灵盾；听雨袖3/4/5触发回甲→同量普通灵盾；玄纱巾原无回甲，保持无周期产盾。','',
 '## 全51件总览','','血/体/灵为基础单次费用，CD=0表示无主轮转，不表示每帧免费发动。事件ICD与计数详见逐件规则。',
 '', '| 编号 | 名称 | 来源 | 品级 | 类别·类型 | 主材质 | 占格 | CD秒 | 血/体/灵 | 基础数据与用途 |',
 '| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |']
for x in items:doc.append(f"| {x['review_no']} | {x['name']} | {x['batch']} | {x['quality']} | {x['category']}·{type_text(x)} | {x['material_type']} | {size_text(x)} | {x['stages'][0]['cooldown']} | {cost_text(x)} | {stats_text(x)}；{x['feature']} |")
doc+=['','## 跨批梳理结果','','| 对照项 | 结论 | 具体说明 |','| --- | --- | --- |']
doc+=['| '+' | '.join(row)+' |' for row in AUDIT]
doc+=['','## 逐件完整数据','']
for category in ['武器','防具','法器']:
    doc+=['### '+category,'']
    for x in [v for v in items if v['category']==category]:
        doc += [f"#### {x['review_no']} {x['name']}（{x['quality']}／{x['batch']}）",'',
         f"- **身份：**{x['form']}；攻击{x['attack_type']}／甲型{x['armor_type']}／法器用途{x['artifact_type']}；元素{x['element']}；占格{size_text(x)}。",
         f"- **材质：**{x['material_type']}；{x['material_detail']}。",
         f"- **三阶段：**{phase_text(x)}；CD{'→'.join(str(s['cooldown']) for s in x['stages'])}秒；血/体/灵费用{' → '.join(cost_text(x,i) for i in range(3))}；固定ICD{x['internal_cooldown']}秒。",
         '- **完整机制：**'+x['rules'],'- **取舍/审阅：**'+x['tradeoff'],
         '- **修炼适用：**'+x['training_role']+'。'+x['breakthrough_note'],
         f"- **取得：**{x['shop']}；购买{x['purchase_realm']}／使用{x['usable_realm']}；基价{x['base_price']}、买{x['buy_price']}、卖{x['sell_price']}灵石。",
         '- **强化用料：**两阶段每次 '+' 或 '.join(n+'×'+str(q) for n,q in x['materials'])+f"；手工{x['enhancement_fees'][0]}/{x['enhancement_fees'][1]}。{x['material_basis']}。",
         '- **形态：**'+x['art'],'- **实施：**'+x['implementation'],
         '- **本轮变更：**'+('；'.join(x['changes']) or '原稿保留，统一字段与审阅入口'),
         '- **来源：**'+x['source_path']+'；'+x['local_reference'], '']
doc+=['## 验证边界','',
 '已做51件覆盖与唯一性、153阶段、品阶权限及凡品两件邻接例外、类型/材质、费用与材料引用、灵甲转换与旧运行未改、表格公式缓存及链接核对。新增训练追加费用继承目标原有收益资格，不作为独立导引；未做战斗/训练模拟或闭关天数承诺。',
 '未运行Godot、未接入物品、未实战平衡、未生成图片、未修改真实存档。Excel原生分页未渲染；附同源数据预览用于可读性核对。','']
(ROOT/'docs/equipment-master-review.md').write_text('\n'.join(doc),'utf-8')

# Workbook: a concise one-row-per-item main review plus separate detailed sections.
wb=xlsxwriter.Workbook(OUT/(STEM+'.xlsx'))
wb.set_properties({'title':'51件物品统一审阅总表','subject':'45件整合与6件修炼法器；未接入','author':'苍澜界项目'})
def fmt(**kw):return wb.add_format({'font_name':'Microsoft YaHei','font_size':10,**kw})
title=fmt(font_size=16,bold=True,font_color='white',bg_color='#253E50',valign='vcenter')
note=fmt(font_color='#9A5714',bg_color='#FFF4DF',text_wrap=True,valign='vcenter')
head=fmt(bold=True,font_color='white',bg_color='#446579',text_wrap=True,valign='vcenter')
body=fmt(font_color='#1756A0',text_wrap=True,valign='top')
source_fmt=fmt(font_color='#2C7651',text_wrap=True,valign='top')
formula_fmt=fmt(font_color='#151515',num_format='0.00',valign='top')
previews=[]
def sheet(name,headers,widths,rows,height=70,source=False):
    s=wb.add_worksheet(name);s.hide_gridlines(2);s.freeze_panes(4,2)
    s.merge_range(0,0,0,len(headers)-1,name+'｜51件统一审阅',title);s.set_row(0,34)
    s.merge_range(1,0,1,len(headers)-1,'45＋6＝51 · 本表为当前审阅稿 · 灵甲规则已确认待改；抱关盾/新增六件数值待审 · 未接运行',note);s.set_row(1,32)
    s.set_row(3,32)
    for c,(h,w) in enumerate(zip(headers,widths)):s.write(3,c,h,head);s.set_column(c,c,w)
    for r,row in enumerate(rows,4):
        s.set_row(r,height)
        for c,v in enumerate(row):s.write(r,c,v,source_fmt if source else body)
    s.autofilter(3,0,3+len(rows),len(headers)-1);s.set_landscape();s.set_paper(9);s.fit_to_pages(1,0);s.repeat_rows(0,3)
    s.set_margins(.25,.25,.4,.4);s.set_footer('&L51件物品统一审阅 · 未接入&R第 &P 页 / &N 页');s.print_area(0,0,len(rows)+3,len(headers)-1)
    previews.append((name,headers,widths,rows));return s
sheet('00审阅说明',['主题','口径'],[25,160],list(MASTER_RULES.items()),height=105)
overview=[[x['review_no'],x['name'],x['batch'],x['quality'],x['category'],type_text(x),x['material_type'],size_text(x),x['element'],stats_text(x),x['stages'][0]['cooldown'],cost_text(x),x['feature']] for x in items]
sheet('01全51件总览',['编号','名称','来源','品级','类别','类型','材质','占格','元素','基础数据','CD秒','血/体/灵费','核心用途'],[7,16,12,8,9,12,10,8,9,58,10,14,24],overview)
sheet('02类型材质',['编号','名称','器型','攻击类型','防御类型','法器用途','主材质','主辅材质说明','占格','元素','形态'],[7,16,12,12,12,12,10,55,8,9,85],
 [[x['review_no'],x['name'],x['form'],x['attack_type'],x['armor_type'],x['artifact_type'],x['material_type'],x['material_detail'],size_text(x),x['element'],x['art']] for x in items],height=85)
stage_rows=[]
for x in items:
    for i,st in enumerate(x['stages']):stage_rows.append([x['review_no'],x['name'],i,stats_text(x,i),st['cooldown'],st['cost']['hp'],st['cost']['stamina'],st['cost']['spirit'],x['internal_cooldown'],x['mode']])
s=sheet('03三阶段153条',['编号','名称','阶段','数值','主CD秒','耗血','耗体','耗灵','固定ICD秒','方式'],[7,16,8,72,12,9,9,9,13,24],stage_rows,height=70)
for idx,x in enumerate(items):
    if x['stages'][0]['cooldown']:
        for lv,cut in [(1,.2),(2,.5)]:s.write_formula(4+idx*3+lv,4,f'=ROUND(E{5+idx*3}-{cut},1)',formula_fmt,x['stages'][lv]['cooldown'])
sheet('04完整机制',['编号','名称','完整触发/失败/叠加规则','取舍及审阅','训练适用','本轮变更'],[7,16,150,85,75,75],
 [[x['review_no'],x['name'],x['rules'],x['tradeoff'],x['training_role'],'；'.join(x['changes']) or '原稿保留'] for x in items],height=175)
s=sheet('05价格投放配方',['编号','名称','基价','买价','卖价','商铺','购买/使用','每次料任选一种','首次手工','二次手工','用料依据'],[7,16,10,10,10,35,23,50,12,12,85],
 [[x['review_no'],x['name'],x['base_price'],x['buy_price'],x['sell_price'],x['shop'],x['purchase_realm']+'/'+x['usable_realm'],' 或 '.join(n+'×'+str(q) for n,q in x['materials']),*x['enhancement_fees'],x['material_basis']] for x in items],height=90)
for i,x in enumerate(items,4):
    s.write_formula(i,3,f'=ROUNDUP(C{i+1}*1.5,0)',formula_fmt,x['buy_price']);s.write_formula(i,4,f'=ROUNDDOWN(C{i+1}*0.5,0)',formula_fmt,x['sell_price'])
sheet('06新增修炼六件',['编号','名称','品级/用途','占格','自身基础CD','自身血体灵费用三阶段','效果三阶段（辅助为目标追加量）','完整机制','取舍'],[7,16,18,9,12,36,50,145,100],
 [[x['review_no'],x['name'],x['quality']+'/'+x['artifact_type'],size_text(x),x['stages'][0]['cooldown'],' → '.join(cost_text(x,i) for i in range(3)),phase_text(x),x['rules'],x['tradeoff']] for x in items[-6:]],height=170)

sheet('07邻接修炼口径',['名称','方向','合格目标','三阶段追加量','本件自身CD/费用','结算与失败','收益资格'],[16,9,60,60,22,125,100],
 [[x['name'],x['target_direction'],x['target_filter'],phase_text(x),'均为0',
 '目标真实发动时与原费用合并支付；付不起追加后整组费用时仅取消追加，原动作按原规则处理；同一目标一次最多一件辅助。',
 '武器只供人物，法术供人物及同系合格选书；不独立导引、不扩大选书范围，普通日额度不变。突破只记录一次合并实付。'] for x in items if x['training_kind']=='邻接辅助'],height=150)
sheet('08灵甲统一修改',['范围','名称','原回甲','拟普通灵盾','周期/条件','护甲容量保持','其他效果保持','状态'],[17,16,16,18,46,20,100,50],
 [['运行现有',m['name'],m['old_recovery'],m['new_barrier_recovery'],str(m['cooldown'])+'秒',m['current_capacity'],armor_effects_text(m),'回甲改回复灵盾；待统一接入' if m['old_recovery'] else '原无回甲，不新增产盾'] for m in armor_migration]+
 [['候选第一批','引灵法衣','6/7/9','6/7/9','6/5.8/5.5秒，耗灵1','8/10/13','水属性灵甲保持','已确认方向；待统一接入'],
 ['候选第二批','听雨袖','3/4/5','3/4/5','真实功法施放，ICD6秒','4/5/7','水属性灵甲保持','已确认方向；待统一接入'],
 ['候选第二批','玄纱巾','无','无','被动无周期','3/4/5','SPELL承伤修正-8个百分点','无回甲，不新增产盾']],height=105)
sheet('09跨批检查',['对照项','结论','审阅要点'],[46,34,160],AUDIT,height=95)
sheet('10实施与出处',['编号','名称','状态','实现缺口','权限依据','来源及对照'],[7,16,45,90,110,130],
 [[x['review_no'],x['name'],x['review_status'],x['implementation'],'；'.join(p['id']+' '+p['name']+' '+p['allowance']+('【特例：'+p['exception']+'】' if p['exception'] else '') for p in x['permission_evidence']),x['source_path']+'；'+x['local_reference']] for x in items],height=170)
sheet('11来源快照',['路径','SHA256/说明'],[110,100],list(payload['source_sha256'].items())+[(str(SDK),payload['sdk_name_check']['sha256']),('验证范围','静态、文档、公式；未运行/未实战/未原生Excel分页渲染')],source=True)
wb.close()

cached=openpyxl.load_workbook(OUT/(STEM+'.xlsx'),data_only=True);raw=openpyxl.load_workbook(OUT/(STEM+'.xlsx'),data_only=False)
formulas=0
for sh in raw:
    for row in sh:
        for cell in row:
            if cell.data_type=='f':
                v=cached[sh.title][cell.coordinate].value
                assert isinstance(v,(int,float)) and math.isfinite(v)
                formulas+=1
assert cached['01全51件总览'].max_row==55 and cached['03三阶段153条'].max_row==157
assert len(cached.sheetnames)==12

font=ImageFont.truetype('C:/Windows/Fonts/msyh.ttc',16);bold=ImageFont.truetype('C:/Windows/Fonts/msyhbd.ttc',24)
def wrap(text,width):
    lines=[];line=''
    for ch in str(text):
        if font.getlength(line+ch)>width and line:lines.append(line);line=''
        line+=ch
    return lines+[line]
for name,heads,widths,rows in previews:
    if name not in ['01全51件总览','06新增修炼六件','08灵甲统一修改','09跨批检查']:continue
    w=2200;cols=[int((w-40)*v/sum(widths)) for v in widths]
    per_page=10 if name=='01全51件总览' else 6
    for page,start in enumerate(range(0,len(rows),per_page),1):
        table=[]
        for row in [heads]+rows[start:start+per_page]:
            lines=[wrap(v,c-14) for v,c in zip(row,cols)];table.append((lines,max(map(len,lines))*23+16))
        im=Image.new('RGB',(w,125+sum(h for _,h in table)),'#F5F7F9');d=ImageDraw.Draw(im)
        d.rectangle((0,0,w,72),fill='#253E50');d.text((20,20),name+f'｜第{page}页',font=bold,fill='white')
        d.text((20,85),'51件统一审阅 · 待统一接入 · 同源数据预览，非原生Excel排版截图',font=font,fill='#9A5714')
        y=120
        for ri,(lines,h) in enumerate(table):
            d.rectangle((20,y,w-20,y+h),fill='#446579' if ri==0 else 'white' if ri%2 else '#EAF0F4');left=20
            for ls,cw in zip(lines,cols):
                for li,line in enumerate(ls):d.text((left+7,y+7+li*23),line,font=font,fill='white' if ri==0 else '#1756A0')
                left+=cw
            y+=h
        im.save(ART/f'{name}-{page}.png')
report={'status':'passed','counts':payload['counts'],'formula_count':formulas,
 'adjacency_support_items':4,'explicit_permission_exceptions':2,
 'permission_references':sum(len(x['permissions']) for x in items),'name_collisions':[],
 'migration_existing_armor':6,'migration_with_actual_restore':4,'candidate_restore_to_barrier':2,
 'validation':['原45件ID完整保留','6新增/51唯一/153阶段','类型材质完整','灵甲恢复去向/数量/费用不变','抱关盾变更明确标建议',
 '矩阵常规权限及两件凡品邻接特例','材料引用','费用CD价格算术与公式缓存','邻接追加费用继承目标资格','运行文件哈希未变'],
 'not_done':['游戏接入','Godot/战斗/训练模拟','实战平衡','原生Excel分页渲染','绘图','存档修改']}
assert all(hashlib.sha256((ROOT/p).read_bytes()).hexdigest()==h for p,h in payload['source_sha256'].items())
(ART/'validation.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n','utf-8')
print(json.dumps(report,ensure_ascii=False));print(str(OUT/(STEM+'.xlsx')))
