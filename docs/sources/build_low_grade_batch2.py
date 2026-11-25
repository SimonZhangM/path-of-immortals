"""Second-batch design artifacts only. Does not write runtime data or saves."""
from pathlib import Path
from collections import Counter
import hashlib
import json
import math
import sys
import openpyxl
import xlsxwriter
from PIL import Image, ImageDraw, ImageFont

sys.stdout.reconfigure(encoding='utf-8')
ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'output/spreadsheet'
OUT.mkdir(parents=True, exist_ok=True)
ART = ROOT / 'artifacts/low-grade-batch2-20261115'
ART.mkdir(parents=True, exist_ok=True)
STEM = '低品级物品第二批多样化审阅表-20261115'
SDK_PATH = Path('D:/SteamLibrary/steamapps/common/口袋修仙 Demo/ModSDK/reference/domains/items/base-item-public-catalog.json')
runtime = json.loads((ROOT/'data/maps/inventory_items.json').read_text('utf-8-sig'))
first = json.loads((ROOT/'docs/sources/low-grade-expansion-review-2026-11-15.json').read_text('utf-8'))
sdk = json.loads(SDK_PATH.read_text('utf-8-sig'))['items']
sdk_by_id = {x['numericId']: x for x in sdk}
permission_path = next((ROOT/'output/spreadsheet').glob('t01-03-*.xlsx'))
permission_book = openpyxl.load_workbook(permission_path, data_only=True)
permissions = {r[0]: r for r in list(permission_book['02_能力权限主表'].values)[5:] if r[0]}

COMMON = {
 '状态': '第二批30件全新待审设计：10凡品、20良品。第一批15件保留；本轮不接运行、不绘图、不发物品。所有数值为当前减半后预算，不能再次除2。',
 '框架': '武器/防具/法器仍是现有三类；攻击类型、元素、甲型、材质、用途独立。列×行矩形全占、不可旋转。身甲最多1件、头具沿现有限制、其他护具不按部位限1。无耐久、射程、制造或新装备槽。',
 '品阶': '只采用品级矩阵◎/○/基础许可，无△/◇/?例外；凡品一个直接特色，良品一个主要循环。SDK common不直接等于本项目凡品。不开放公共状态消费、他器减CD、禁用/沉默、共享资源池或正式连携。',
 '境界': '凡品武器及防具凡人可用；本批5件凡品法器均从炼气一层购买和使用。全部良品从炼气一层购买/使用。凡人灵力当前值和上限仍为0。',
 '数字': '点数为伤害/护甲/资源，时间单位秒，比例用百分比或百分点。三阶段依次未强化/首次/二次。固定特色百分比、条件阈值、状态量、触发ICD、延迟、费用不随强化变化，逐件明写特例除外。',
 '命中与伤害': '武器本体90%命中、5%普通暴击、1.5倍；本批伤害法器95%命中且不普通暴击。基础闪避已包含，不再次扣10%。每次攻击只一次命中；双属性刃共用命中和暴击，各元素分量按现行修正分别算，不复制整份伤害。同基础百分比加算，名义伤害最低0。',
 '来源': '正常轮转攻击为自身主动来源。落烬盏是事件派生法器伤害，不是武器追击/反击/功法法术；不普通暴击、不读取共鸣、不触发连携/追击或新增状态。其他攻击按现行所属来源资格处理，不因SPELL被当成功法。',
 '普通轮转': '战前已上阵从完整主CD起步；真正战内新入阵先走3秒入阵CD再主CD。普通自动武器费用不足空转并重开CD；本批周期法器也采用无合法收益/费用不足不付费并重开本轮。手动就绪规则沿现行。',
 '待发': '本批待发器具CD结束后等条件，默认开启，可关闭；不再设计手动绕过。条件不足或资源不足继续等待；实际生效才扣费并重开主CD。没有事件追溯补发。',
 '事件ICD': '事件器具没有自主周期动作；入阵完成后先等待完整ICD。按模拟时间流逝，不受主CD强化减幅；同名效果共享ICD，选收益最高且能支付的一件，平局按固定阵盘逐行从左到右扫描。无有效收益/费用不足不消费机会，下一次真实事件才重试；成功效果后开ICD。',
 '控制及离阵': '冻结/禁用不监听、不计数、不补记；特殊主动效果不能绕过麻痹等现有控制。静态护甲容量和明确被动属性按既有固有加成规则保留。主CD/在途/待发受控处理沿核心01。充能、ICD、每战额度按单位或同名键留至战末，离阵再入不洗记录；同次暂停整理沿已有计时保留规则。',
 '基础与重复': '普通攻击/回甲各件正常运行，防具上限贡献可相加。每件行内注明特殊同名叠加规则；未说明的特殊静态加成同名只取最高，强化等级不视为不同名字。事件受同名ICD约束，不用多件绕过。',
 '恢复': '气血最多到有效上限；体力/灵力依逐件上限。已高于该器具恢复上限不截现有值、不继续恢复；无实际可恢复量不付费。资源消耗和敌方伤害区分；费用整组提交，不部分扣费，按现行合法费用修正。沥血壶扣后气血必须大于0，费用不触发受击/护盾/减伤/免死。',
 '盾甲': '普通开战当前护甲0；抱关盾是明确的初始护甲特例。所有回甲受统一池上限限制。普通灵盾使用现行池、30%吸收及境界基础10/20/30/40/50/60上限，加明确加成；不作独立盾、不改雷盾优先/替换及同击规则。',
 '空间': '边缘/角落指阵盘可用矩形外边界，非背包列表或空洞。多格物品以所有占格构成的外边判定；方向邻接仅指定边正交接触，非斜角。多格同件只计一次。条件在该次发动前快照；被动选靶在合法布局/生效状态改变时更新。',
 '资源循环': '允许有限频率、有占格和资源投入的续航组合；不以同刻资源变动再次调用原器具。沥血壶/匀息盘/扶息炉形成有CD成本的交换链，实战收益仍需验证，不能因没有零时间递归就宣称平衡。',
 '强化': '100%成功；首次主装+2件同品同类未强化辅装，二次主装+1件同品同类一次强化辅装。武器按攻击类别，防具按甲型，法器按用途匹配；不要求同名。主CD累计减0.2/0.5秒，无主CD不减。每次工艺料任选一种，不混合，两阶段用量相同。',
 '强化边界': '本批给出90条完整阶段预算，供审阅；没有对应上品实物的良品二次值不声称达到“略超上品”。凡品无可靠同形态良品对照的也属于待审预算。不替原73件凡品填值或开放强化。',
 '经济': '基价为建议；买价向上取整×1.5、卖价向下取整×0.5，强化无售价溢价。凡品手工4/8沿现行，良品8/16沿第一批建议。材料按第一批凡品/良品4/8份或矿石选项；灵玉2/4份。良品配方数量仍是建议。',
 '投放': '只加入对应商铺同品同类候选池的建议；候选等权，使用现有各铺配额，抽中后当月限1件，不保证月月出现。无赠送、任务、掉落、打造、升品路线。不是关键物品，按占格计容量，独立单位不堆成战斗实例。',
 '美术': '统一现用细腻仙侠手绘、清晰材质、完整主体、透明背景。武器和防具按列×行塑形，其他物品也列尺寸；不把横三格枪画成方形，不增设素材路径。',
 '实现等级': 'A=基础效果字段已有，可优先数据化；B=需补参数解析/组合；C=需新增可复用事件或效果能力。均仅静态预判，A也未接入或运行验证；不为每件建独立脚本。',
}

items=[]
def add(code,name,q,cat,form,size,element,kind,material,detail,cd,cost,stats,feature,rules,tradeoff,price,perms,engine,sdk_ids,reference,art, *, mode='周期轮转',icd=0,params=None):
    role=kind if cat=='法器' else '不适用'
    attack=kind if cat=='武器' else ('法术型' if cat=='法器' and role=='攻击' else '不适用')
    armor=kind if cat=='防具' else '不适用'
    realm='炼气一层' if q=='良品' or cat=='法器' else '凡人'
    shop=('宗门商铺／法器' if cat=='法器' else
          ('宗门商铺／防具' if armor=='灵甲' else '铁匠铺／防具' if armor=='重甲' else '青石商铺／防具') if cat=='防具' else
          ('青石商铺／武器' if form in ('弓','鞭') else '铁匠铺／武器'))
    if cat=='法器':
        mats=[['粗灵玉',4 if q=='凡品' else 8],['灵玉',2 if q=='凡品' else 4]]
        mat_basis='玉质器身或注明的灵玉功能核心；两种灵玉任选其一，不强制把本体做成玉质'
    elif material=='金属':
        mats=[['精铁矿',6 if q=='凡品' else 12],['粗铁矿',8 if q=='凡品' else 16]]
        mat_basis='主要金属受力件；复合柄/内衬不追加另一种材料费用'
    else:
        mats=[[{'石质':'坚石','木质':'硬木','布质':'粗麻布','皮质':'熟皮'}[material],4 if q=='凡品' else 8]]
        mat_basis='主要受力材质；附属金属/系带不增加独立费用'
    rec=dict(code=code,proposed_id='draft.batch2.'+code,name=name,quality=q,category=cat,form=form,size=size,
       element=element,attack_type=attack,armor_type=armor,artifact_type=role,
       artifact_role={'攻击':'attack','防护':'defense','恢复':'recovery','功能':'utility'}.get(role),
       material_type=material,material_detail=detail,usable_realm=realm,purchase_realm=realm,mode=mode,
       base_cost=dict(zip(['hp','stamina','spirit'],cost)),internal_cooldown=icd,
       stats=stats,parameters=params or {},feature=feature,rules=rules,tradeoff=tradeoff,
       base_price=price,buy_price=math.ceil(price*1.5),sell_price=price//2,shop=shop,
       materials=mats,material_basis=mat_basis,enhancement_fees=[4,8] if q=='凡品' else [8,16],
       permissions=sorted(set(['C001','C002','C003','C004','C005','C029','C082','C085']+perms)),
       implementation=engine,sdk_references=sdk_ids,local_reference=reference,art=art,
       draft_status='第二批待审设计；未接运行',battle_eligible=True,enhancement_eligible=True,
       key_item=False,sellable=True,grant_on_start=False,craftable=False,drop_chance=0,
       hit_chance=.9 if cat=='武器' else .95 if attack=='法术型' else None,
       crit_chance=.05 if cat=='武器' else 0,crit_multiplier=1.5 if cat=='武器' else 1)
    rec['stages']=[dict(level=i,cooldown=round(cd-[0,.2,.5][i],1) if cd else 0,
                       values={k:v[i] for k,v in stats.items()}) for i in range(3)]
    items.append(rec)

# 凡品：直接特性、节奏和资源预算，不下放良品空间/事件链权限。
add('xunxuejingren','吮血荆刃','凡品','武器','短刃',[1,1],'木','穿刺','金属','铁刃为主、荆木柄为辅',4.5,[0,2,0],
    {'伤害':[4,5,7],'命中回血':[2,2,2]},'命中续命',
    '自身自主轮转本体命中后恢复气血2，吸收至盾/甲仍算命中，未命中不恢复；每次发动最多一次，不按伤害量吸血。追击/反击/调用不附送此恢复，满血溢出作废。',
    '伤害与刺血匕相近，放弃流血产层，换低额稳定续航；强化只升伤害，回血固定2。',128,['C006','C016'],'C：自主武器命中后定额恢复',[],
    '刺血匕4伤/4.5秒；区别为回血而非流血。','单格短铁刃，荆木握柄与暗红细槽，不画吸血光柱。')
add('zhaifengdao','窄锋刀','凡品','武器','刀',[1,1],'无','斩击','金属','窄钢刀身、短木柄',2.5,[0,2,0],
    {'伤害':[4,5,6]},'高频耗体',
    '每轮一次无属性斩击，无附加状态，无额外命中次数。两次强化CD2.3/2秒，频率收益必须一并计入。',
    '相比钢刀5伤/4.5秒，用更高体力消耗率交换频率；适合有补体来源的阵盘。',104,[],'A：普通伤害/费用/CD', [400120],
    '钢刀5伤/4.5秒、风刃匕4伤/3秒；补快斩击，非再做穿刺快刃。','短窄钢刀略斜置单格，刀背朴素，主体完整。')
add('zhenwenshiyin','镇纹石印','凡品','武器','印',[1,1],'土','钝击','石质','坚石方印、粗绳环',7,[0,2,0],
    {'伤害':[7,9,11]},'命中削弱',
    '自主本体命中后独立20%概率施加既有虚弱：效果-20%、普通5秒；复施按较晚到期。不叠层、不提高触发率，不扩展到禁用或沉默。',
    '低于镇土印8伤的直接输出，以不稳定短时削弱压低敌方攻击；不能保证常驻。',132,['C006','C016','C045','C054'],'B：命中概率门控施加既有虚弱',[],
    '镇土印8伤/7秒；沿虚弱现行固定规则。','土灰方印，压痕般深刻篆纹，单格厚重轮廓。',params={'虚弱概率':.2,'虚弱秒':5})
add('baoguandun','抱关盾','凡品','防具','盾',[1,2],'无','重甲','金属','铁盾面为主、木芯为辅',0,[0,0,0],
    {'护甲上限':[9,11,14],'开场护甲':[6,8,10]},'开场护甲',
    '只有战前已上阵、点击战斗开始时授予本件开场护甲一次，受统一上限限制；同名只用最高一件的初始值，所有盾容量正常叠加。中途换入不触发，换出换回不刷新。不自行周期回甲。',
    '用于接住第一轮，持久战依赖其他回甲；不把其他防具开战值改成满甲。',164,[],'C：每战一次且限战前装备的初甲事件',[400011],
    '核心01§1.31允许明确初甲特例；铁盾4上限/9秒，抱关盾以放弃周期恢复换初甲。','长方铁盾与木衬，竖向两格、厚盾缘，无尖刺。',mode='开战一次')
add('xuanshajin','玄纱巾','凡品','防具','头具',[1,1],'无','灵甲','布质','黑灰细纱与细金属束环',0,[0,0,0],
    {'护甲上限':[3,4,5]},'法术型防御',
    '上阵固有加成：入射SPELL攻击类型伤害的同基础百分比修正-8个百分点；包含SPELL法器/符箓，非按功法来源筛选。不作用于状态跳伤、非SPELL包。同名只取最高，不自行回甲。',
    '占用头具位置，防物理收益主要来自护甲，固定8个百分点不随强化成长。',120,['C018','C103'],'B：按伤害类型的被动承伤修正',[],
    '现有头具多为容量+回甲/状态；补专门面对法术型攻击的头具。','薄纱头巾收拢单格，灰黑纱面与窄束环，非金属头盔。',mode='被动常驻',params={'SPELL承伤修正':-.08})
add('liguangyan','砾光砚','凡品','法器','砚','1x1','土','攻击','石质','石砚为主、嵌粗灵玉芯',5,[0,0,1],
    {'伤害':[12,15,19]},'节灵攻击',
    '每轮一次土属性法术型伤害，无产层、无反击、无地形。消耗灵力1，按普通伤害法器命中95%。',
    '比金光镜22伤/7秒/耗灵3节省灵力，代价是伤害率较低且不附状态。',168,['C006'],'A：法器damage+SPELL',[400120],
    '金光镜22伤/7秒/3灵；本品12/5=2.4名义伤害每秒，非含命中的实战值。','方形石砚、沉土色粉尘与暗玉芯，单格完整。')
add('chisuideng','赤髓灯','凡品','法器','灯',[1,1],'火','攻击','金属','铜灯座、灵玉灯芯',2.5,[0,0,1],
    {'伤害':[6,7,9]},'高频火攻',
    '每轮一次火属性法术型伤害，不自行附加灼烧/附炎。与砾光砚相同基础伤害率但灵力消耗频率翻倍；强化只升单次伤害并缩主CD。',
    '为已具备合法火攻响应的组合提供频率，资源效率差，不能凭火属性自动赋予新状态。',176,['C006'],'A：快速法器伤害',[400120],
    '砾光砚12/5与本品6/2.5同为2.4/秒；后者0.4灵/秒、前者0.2灵/秒。','小铜油灯，赤色玉芯，火苗克制且主体清楚。')
add('lixuehu','沥血壶','凡品','法器','壶',[1,1],'无','恢复','陶瓷','暗红陶壶、内嵌灵玉导流芯',8,[4,0,0],
    {'恢复灵力':[10,13,17]},'气血换灵',
    '以气血4为固定基础费用恢复灵力，最多到灵力上限100%；当前灵力已满不扣血，扣费后气血必须>0。气血费用不是伤害，不触发被击/护盾/免死。无需一定可容纳全额，只要求至少可恢复0.1；满血或濒死时均不自动改变费用。',
    '可用回血维持法器，但牺牲存活余量；不能绕过凡人零灵力。',184,[],'C：原子气血费用及恢复收益前置检查',[400030],
    '聚元环免费回灵7/7.5秒至2/3；本品以每次4血换更高回灵量并可补满，需回血来源支撑。','紧凑暗红陶壶，壶口内藏玉管，不画血肉器官。')
add('xubobi','蓄波璧','凡品','法器','璧',[1,1],'无','防护','玉质','厚玉环与浅水纹凹槽',0,[0,0,0],
    {'普通灵盾上限加成':[10,14,18]},'灵盾扩容',
    '只提高普通灵盾容量上限，不给予当前盾值、不提高吸收率、不影响雷盾或剑幕。同名只取最高；移出使池值截至新上限，再入不补盾。',
    '必须搭配产盾来源，占一格换更大缓冲；无产盾来源时本件没有即时防御收益。',160,['C103'],'B：普通灵盾池上限来源',[400046],
    '核心01§1.3明确允许法器增加普通灵盾上限；灵盾珠每10.5秒产15。','厚青玉璧，环内水纹，单格完整圆轮廓。',mode='被动常驻')
add('fuxilu','扶息炉','凡品','法器','炉',[1,1],'无','恢复','金属','小铜炉、灵玉导气芯',6,[0,0,1],
    {'恢复体力':[4,5,7]},'补满体力',
    '耗灵1恢复体力，最多到体力上限100%；满体时不付款并重开CD。不增加体力上限，不改变其他恢复器具的2/3上限。',
    '比行气珠9/7.5秒恢复慢且耗灵，专门填补最后1/3体力。',156,[],'A：restore_capped 1/1',[400007],
    '行气珠免费回体9至2/3；本品少量补到满，用来为高费用动作备体。','小铜香炉，短足、封盖，玉芯藏炉膛，单格。')

# 良品武器：双属性分量、边缘、失手后的下一轮、破甲定位、法武交替。
add('liangyifenren','两仪分刃','良品','武器','剑',[1,2],'水+火','斩击','金属','双槽精铁刃、赤铜隔脊',6.5,[0,3,1],
    {'水分量伤害':[8,10,13],'火分量伤害':[8,10,13]},'固定双属性',
    '一次主动武器攻击含水/火两个分量，各8/10/13，合计16/20/26；只一次命中、一次普通暴击、一次付款和武器使用事件。各分量独立适用元素修正并量化，按水后火固定顺序进入同次伤害流程。暴击同时乘两分量，不逐分量再掷。无额外状态。',
    '适应不同防御元素，但不能把16当成两份完整16；同一攻击的全局触发次数限制保持。',352,['C007'],'B：单攻击双元素分量的内容表达与复核',[],
    '核心01§1.10与§5.121混合伤害；第一批只用单元素本体。','竖向两格双槽剑，水蓝/暗红各一槽，仍是一把完整剑。',params={'元素分配':'水50%/火50%','顺序':['水','火']})
add('taxiqiang','踏隙枪','良品','武器','枪',[3,1],'风','穿刺','金属','精铁枪头、硬木直杆',8,[0,4,1],
    {'伤害':[21,26,33]},'边缘进攻',
    '发动前自身任一占格贴阵盘外边界时，本体伤害+20%；贴两条边仍只加一次。不按储物袋位置，不要求整件全贴边。位置变化只影响之后发动的攻击。',
    '横三格限制摆盘，中央位置失去收益；紧凑3×3盘几乎必贴边，不能把该条件当作很高的强度折扣。',368,['C006','C032'],'B：固定边缘条件伤害',[400004,400029],
    '青木枪17/8.5、雷纹枪19/9.5；满足条件为25.2/8秒，但多耗灵1。','横向三格风纹长枪，直枪杆，枪缨与锋尖完整。',params={'贴边增伤':.2})
add('huixiangong','回弦弓','良品','武器','弓',[1,2],'木','穿刺','木质','弧形硬木弓身、纤维弦',7,[0,3,1],
    {'伤害':[14,18,23]},'失手缩短下轮',
    '自主本体未命中时，紧接着的下一轮基础CD比本阶段正常CD少2秒：5/4.8/4.5秒；命中则下轮7/6.8/6.5秒。每次只决定一轮、不累积；空转/资源不足/取消不算未命中。不是推进已有倒计时，也不影响别的器具。',
    '减少空箭后的等待，代价是相对高费用、仍损失本次资源；命中修正高时特色较少生效。带自身减CD能力，按现行防互推规则不能接受外部减CD推进。',312,['C006','C016','C067'],'C：攻击结果确定自身下一轮间隔',[],
    '桑木弓12伤/7秒；基础90%命中下只约10%攻击获得短下轮，非永久5秒。','竖向两格反曲木弓，弓梢回纹，不画多支飞箭。',params={'未命中下轮CD减秒':2})
add('chenfengfu','沉锋斧','良品','武器','斧',[2,1],'金','斩击','金属','精铁阔斧刃、短硬木柄',8,[0,4,1],
    {'伤害':[18,23,29]},'有甲目标压制',
    '发动前目标当前护甲>0，本体伤害+40%；护甲为0则不加成。加成针对本次完整伤害包，越过剩余护甲的余量照常入血，不拆成独立削甲。不忽略护盾/甲型，不直接删除护甲。',
    '对重甲仍有斩击-20%甲型修正，与+40%同基础相加；能处理有甲目标，裸甲时失去特色。',344,['C006','C011'],'B：目标当前护甲条件增伤',[400116],
    '开山斧15/8.5；SDK直接移除护甲改成现有流水线内的条件增伤。','横两格厚刃斧，刃口沉金色，柄完整，不加碎甲数字。',params={'有当前护甲增伤':.4})
add('mingguchui','鸣鼓锤','良品','武器','锤',[1,2],'雷','钝击','金属','铜铁鼓形锤头、木柄',7.5,[0,4,1],
    {'伤害':[14,18,23]},'法武交替充能',
    '己方功法法术自主施放成功并提交费用后获得1点内部充能，上限1，不累计次数；下次本锤自主攻击发出时消耗该点，本体伤害+40%。未命中也消耗；资源不足不消耗。法器/符箓/雷击/外部调用不充能，旧充能离阵不刷新，战后清空。',
    '不施法时基础伤害偏低；重复多次施法只存一击，鼓励交替而非无限囤积。',356,['C006','C017','C020','C023'],'C：真实功法施放充能与本器攻击消费',[400010],
    '震骨锤16/9；取SDK法术使用监听，改成下一击充能而非直接回灵。','竖向鼓槌形金属锤，鼓面雷纹，木柄笔直。',params={'充能上限':1,'充能增伤':.4})

# 良品防具：攻击反哺、法术护甲、角落、治疗转盾、无甲缓冲。
add('cangfenglinyi','藏锋鳞衣','良品','防具','身甲',[2,2],'金','重甲','金属','叠铁鳞片、布内衬',0,[0,0,0],
    {'护甲上限':[20,25,32],'触发回甲':[6,8,10]},'暴击回甲',
    '己方合格自主武器本体普通暴击且命中后恢复护甲，ICD6秒；多包暴击只记一次。法术/法器/追击/反击不算。无自主回甲；同名触发共享ICD，容量仍正常贡献。',
    '4格身甲绑定武器频率及暴击，开场0甲，暴击少时明显弱于稳定回甲。',376,['C006','C017','C020'],'C：真实武器暴击事件恢复',[400121],
    '札甲9上限/8.5秒回4；本甲用20容量换4格和不稳定回甲。','四格方形铁鳞身甲，鳞片向内收锋，留完整肩胸轮廓。',mode='事件触发',icd=6)
add('tingyuxiu','听雨袖','良品','防具','护具·臂',[1,1],'水','灵甲','布质','浅蓝织布、导灵丝线',0,[0,0,0],
    {'护甲上限':[4,5,7],'触发回甲':[3,4,5]},'施法护甲',
    '己方功法法术自主成功施放后恢复护甲，ICD6秒。一次施法只一次，持续跳伤/多段/法器SPELL均不算；命中与否不影响已成功施放。没有法术时不回甲。',
    '法术构筑有收益，纯武器构筑只得到容量；多副不能绕过同名ICD。',224,['C006','C017','C020'],'C：功法施放事件回甲',[400010],
    '第一批药络护腕监听服丹；本件只服务功法施放，不能把所有SPELL混进来。','一对收拢的浅蓝护袖，单格布质，袖口雨线。',mode='事件触发',icd=6)
add('shouyuxue','守隅靴','良品','防具','护具·腿',[1,1],'土','轻甲','皮质','熟皮靴、厚布底',8,[0,0,0],
    {'护甲上限':[4,5,7],'普通回甲':[2,3,4],'角落额外回甲':[3,3,3]},'角落防护',
    '每轮回甲2/3/4；本件位于阵盘四个外角之一时另加3，同次合并为5/6/7。位置在本次发动前判定，不新增另一事件；角落以可用矩形边界为准。',
    '竞争四角有限位置，非角落恢复偏低；多件各占真实角落才分别获得额外回甲。',208,['C006','C032'],'B：角落判定加回甲',[400028],
    'SDK角落产蓄势改成回甲，不恢复已停用的蓄势系统。','一双短皮靴紧凑并列单格，厚靴底、土色缝线。')
add('huichaoruanjia','回潮软甲','良品','防具','身甲',[1,2],'水','轻甲','布质','柔韧织布、少量玉扣',0,[0,0,1],
    {'护甲上限':[12,15,19],'单次转盾上限':[4,5,6]},'治疗转盾',
    '自身获得一次真实直接气血恢复后，额外生成该次实际回血×50%的普通灵盾，每次最多4/5/6，ICD4秒，实际产盾才耗灵1。原回血保留；过量治疗、持续跳恢复、费用退回、读档不触发。原始恢复事件只算一次；盾池满不扣灵不占ICD。',
    '本甲不自行回甲，依赖回血来源及盾池空间；多套回血能增加机会但不能越过ICD。',360,['C006','C017','C066'],'C：真实直接治疗事件按量生成普通灵盾',[],
    '第一批引灵法衣花灵回甲；本甲花灵把真实治疗的一部分量额外做成盾。','竖向两格水纹软甲，布层叠褶，细小玉扣，不画金属板甲。',mode='事件触发',icd=4,params={'实际直接回血转盾比例':.5})
add('chenshahuyao','沉砂护腰','良品','防具','护具·腰',[1,1],'土','重甲','金属','铁片腰封、皮质内衬',0,[0,0,0],
    {'护甲上限':[6,8,10]},'无甲缓冲',
    '承受攻击前当前护甲=0时，对本次攻击直接伤害加入-10个百分点同基础修正，含武器/法术/法器及合法派生攻击；判断一次，不能因本击刚击破护甲再回溯减伤。不减状态持续跳伤及资源费用。同名只取一份；无自主回甲。',
    '为护甲空档提供缓冲，有甲时只有容量；对刚破甲的大击余量无额外保护。',232,['C006','C011'],'B：攻击前统一护甲池条件承伤',[],
    '束甲带6容量；本品保留空甲时的减伤窗口，不给免费全程护盾。','单格横卷铁片腰封，暗砂纹，皮衬边缘可见。',mode='被动常驻',params={'空甲承伤修正':-.1})

# 良品法器：攻击3、防护3、恢复2、功能2。
add('zhaoxizhenxia','照隙针匣','良品','法器','针匣',[1,1],'金','攻击','金属','铜铁小匣、灵玉瞄准芯',6,[0,0,2],
    {'伤害':[18,23,29]},'低血收尾',
    '发动前目标当前气血严格低于有效上限35%，本体伤害+50%；否则正常18/23/29。仍走命中与盾甲流水线，不直接扣血、不斩杀、不重复触发。针是法器投射表现，不消耗暗器库存。',
    '目标高血时输出普通；低血增伤也可能被盾甲拦住，不保证击杀。',320,['C006','C011'],'B：目标气血阈值增伤',[400079],
    'SDK首次低血直扣改成普通轮转条件增伤；金光镜22/7秒/3灵。','单格铜针匣，开口一线金针与暗玉芯，不画三段飞针。',params={'敌气血比例阈值':.35,'条件增伤':.5})
add('luojinzhan','落烬盏','良品','法器','盏',[1,1],'火','攻击','陶瓷','黑陶盏、灵玉承烬芯',0,[0,0,1],
    {'伤害':[8,10,13]},'用符追加火伤',
    '己方符箓成功消耗并完成使用事件后，对当前合法敌人发出一次火属性法术型派生伤害，ICD6秒。一次使用不论消耗数量只一次；丢弃/出售/取消不算，无敌人不扣灵。事件在原符效果后处理，若敌人已死不追击。',
    '依赖有数量成本的符箓，不能靠法术代替；共享ICD阻止同刻多符刷屏。',288,['C006','C017','C020'],'C：真实符箓消耗事件派生法器伤害',[400102],
    '借鉴耗符监听，移除SDK炎热状态依赖，不新增本项目公共状态。','乌黑小陶盏，盏底暗红灵玉，少量灰烬贴底。',mode='事件触发',icd=6)
add('futingbo','伏霆钵','良品','法器','钵',[1,2],'雷','攻击','金属','长腹铜钵、雷纹灵玉芯',8,[0,0,3],
    {'伤害':[28,35,44]},'延迟落雷',
    '成功发动扣灵3，锁定当前敌人，1秒后结算一次雷属性法术型伤害；CD从发动时起8/7.8/7.5秒。延迟不是蓄势。只在落地掷一次命中并读目标当时防御，基础伤害快照于发动。目标失效则落空不退费、不重选；在途被冻结暂停，禁用废止，战末清除。',
    '较高单击需承担延迟内目标死亡/控制损失，不能提前结算雷印；原攻击仍按现行雷攻资格。',384,['C006','C013'],'C：一次延迟效果的可冻结在途调度',[],
    '金光镜22/7；提高单次而保持耗灵，延迟不是额外施法前摇/连发。','纵向两格长腹铜钵，钵内雷纹玉芯，雷光局限内部。',params={'延迟秒':1})
add('xukexia','续壳匣','良品','法器','匣',[1,1],'无','防护','木质','硬木匣、灵玉壳纹芯',0,[0,0,2],
    {'破盾回甲':[8,10,13]},'灵盾破后回甲',
    '当前普通灵盾因敌方合格攻击由>0降到0时，在整次攻击伤害完成、持有者仍存活后恢复护甲，ICD8秒。只认普通灵盾，不认雷盾/剑幕，不认离阵截池/替换/主动消耗；同一攻击只一次。不能倒回吸收致死击，护甲满不扣灵。',
    '需先有产盾和护甲容量，初期占格投入较高；自身不会造盾，避免自我循环。',304,['C017','C066'],'C：攻击破普通盾后结算事件',[400039],
    '仅借SDK耗尽后补给的思路；在本项目改为普通盾破事件，非器具耗尽。','紧凑木匣，贝壳纹玉片嵌在匣面，单格。',mode='事件触发',icd=8)
add('yinbiqi','引壁旗','良品','法器','旗',[1,2],'无','防护','布质','窄布旗、木杆、灵玉旗钮',8,[0,0,2],
    {'基础产盾':[8,10,13],'上邻防具额外产盾':[6,6,6]},'定向邻接产盾',
    '每轮产普通灵盾8/10/13；上边正交邻接至少一件已完成入阵且未冻结/禁用的防具时额外6，总14/16/19。邻接几件也只加一次，未邻接仍有基础值；普通盾池满不付款重开CD。',
    '争上边邻接与两格空间，产盾可能溢出，适合与蓄波璧配套但不是必须绑定。',304,['C030','C031','C018'],'B：上邻防具条件产盾',[400011],
    '灵盾珠15/10.5秒/3灵；新旗14/8秒/2灵需占2格和上邻防具。','竖两格窄旗，旗杆垂直、布面城壁纹，玉钮清楚。')
add('shoumingtaou','守命陶偶','良品','法器','陶偶',[1,1],'无','防护','陶瓷','朴素陶偶、胸内灵玉芯',12,[0,0,2],
    {'应急产盾':[18,23,29]},'每战一次应急盾',
    '主CD完成待发；自身存活且气血<25%上限、盾池可容纳收益时耗灵2产普通灵盾，每名角色同名每战最多成功一次。未生效不占次数，换入换出/多件/强化不同都不刷新；可以原本已低血。致死伤害先结算，不拦截死亡，不复活。',
    '未强化开战12秒前不能救急、整场只有一次，若盾池上限20则首次强化23已会溢出。',264,['C011','C012'],'C：同名每战一次待发额度',[400079],
    '借鉴一次阈值事件，不采用SDK直接改血；严格遵守普通灵盾上限。','单格坐姿朴素陶偶，胸口小玉片，无人物肖像细节。',mode='周期待发',params={'自身气血比例阈值':.25,'同名每战次数':1})
add('yunxipan','匀息盘','良品','法器','盘',[1,2],'无','恢复','石质','双槽石盘、灵玉导流芯',10,[0,5,0],
    {'恢复气血':[10,13,17]},'体力换气血',
    '实际耗体5后恢复气血至有效上限100%，无气血缺口则不付款重开CD。体力不足不拿气血/灵力代付。费用沿现行增耗减耗，不把治疗量当成退费。',
    '无灵力费用，适合富体缺血，但占两格并与武器争体力；与沥血壶组合有真实时间和占格成本。',264,[],'A：固定体力费用+气血恢复',[400007,400030],
    '回春佩7/7.5秒/1灵/1格；本品以体代灵、两格、10秒换10血。','竖长石盘，双槽连成缓弯，灵玉导流芯在中央。')
add('chenglikou','承力扣','良品','法器','扣',[1,1],'无','恢复','金属','铜扣、磨圆灵玉芯',0,[0,0,0],
    {'恢复体力':[2,3,4]},'重耗后补体',
    '己方自主武器一次实际提交体力费用>=4并发动成功后恢复体力，最多至上限2/3，ICD6秒；按修改后的真实费用判断，不看面板基础耗体。先全额付款才有恢复，不能用未来回体垫付；未命中仍算发动，调用/费用失败不算。',
    '适合高耗武器；只回部分且有ICD，低耗高速武器不能稳定套用。',240,['C017','C020'],'C：真实武器付款事件阈值恢复',[400031],
    '参考磨骨针囊，但增加本项目自主武器来源过滤、2/3上限和ICD。','单格厚铜扣，中嵌圆滑玉核，背面短皮带可见。',mode='事件触发',icd=6,params={'单次实际耗体阈值':4})
add('shumaishu','疏脉梳','良品','法器','梳',[1,1],'无','功能','木质','硬木梳体、灵玉梳背',7,[0,0,1],
    {'减少毒蚀层数':[2,2,2]},'削减毒蚀',
    '主CD完成后等待自己有毒蚀，耗灵1移除最多2层当前毒蚀，按减少状态量记录，不作为消耗层数兑现，也不触发毒蚀伤害。没有毒蚀继续待发；不清流血/灼烧/虚弱/冻结等。强化只减主CD。',
    '专门抗毒，其他敌人面前无收益；少量削层不能保证抵消高频叠毒。',224,['C012','C056'],'B：指定S1状态削层+待发',[],
    '第一批澄心铃整份净化虚弱；本件处理S1毒蚀层数，两者不互相替代。','单格深木短梳，玉背与疏齿，不添加药瓶。',mode='周期待发')
add('dingweiyan','定位砚','良品','法器','砚',[1,1],'无','功能','石质','浅石砚、灵玉刻线芯',0,[0,0,0],
    {'目标命中百分点':[8,10,12]},'定向武器校准',
    '为上边正交邻接的一件合格武器本体提供命中+8/10/12个百分点；多件候选按逐行从左到右选首件，不累计。目标需完成入阵且未冻结/禁用；同一武器受到多枚定位砚只取最高。不改法术/法器/追击/反击命中，不赋必中。',
    '收益集中在一件武器，摆盘受限，基础90%下超过100%的部分裁掉；可对冲额外闪避，但不能绕过必闪。',256,['C030','C031','C018','C103'],'B：方向选靶的单目标被动命中加成',[400011,400121],
    '第一批明目镜全武器+4/5/6个百分点；本件用方向和单目标限制换更大加成。','单格浅石砚，朝上的对齐刻线和玉芯清晰，无现代准星。',mode='被动常驻')

# Normalize a compact authoring shorthand, without leaking it into review data.
for x in items:
    if isinstance(x['size'],str): x['size']=[int(v) for v in x['size'].split('x')]
    x['mechanism_status']='框架许可；具体内容待审'
    x['permission_evidence']=[{'id':p,'name':permissions[p][1],'allowance':permissions[p][4 if x['quality']=='凡品' else 5]} for p in x['permissions']]
    x['sdk_reference_records']=[{k:sdk_by_id[n].get(k) for k in ['numericId','name','isPublished','isObtainable','grade','effectList']} for n in x['sdk_references']]

names=[x['name'] for x in items]
assert len(items)==30 and len(set(names))==30
assert Counter(x['quality'] for x in items)=={'凡品':10,'良品':20}
assert not set(names) & {x['name'] for x in runtime+first['items']+sdk}
assert len({x['proposed_id'] for x in items})==30
assert not {x['proposed_id'] for x in items} & {x['id'] for x in runtime}
known_materials={x['name'] for x in json.loads((ROOT/'data/maps/minerals.json').read_text('utf-8-sig'))+json.loads((ROOT/'data/maps/enhancement_materials.json').read_text('utf-8-sig'))}
for x in items:
    assert all(p['allowance'] in ['◎','○','基础'] for p in x['permission_evidence']),x['name']
    assert len(x['size'])==2 and all(isinstance(v,int) and 1<=v<=3 for v in x['size'])
    assert all(n in known_materials and q>0 for n,q in x['materials'])
    assert all(len(v)==3 and all(n>=0 for n in v) for v in x['stats'].values())
    assert all(v>=0 for v in x['base_cost'].values())
    assert all(s['cooldown']>=0 for s in x['stages'])
    assert x['attack_type']!='不适用' if x['category']=='武器' else True
    assert x['armor_type'] in ['轻甲','重甲','灵甲'] if x['category']=='防具' else True
    assert x['artifact_role'] in ['attack','defense','recovery','utility'] if x['category']=='法器' else True
    assert x['internal_cooldown']>0 if x['mode']=='事件触发' else True
    assert x['usable_realm']=='炼气一层' if x['base_cost']['spirit'] else True

SOURCE_PATHS = ['data/maps/inventory_items.json','data/shops/trade_rules.json',
 'docs/01_核心定案_七系功法与战斗规则.md','docs/equipment-star-enhancement-design.md',
 'docs/sources/low-grade-expansion-review-2026-11-15.json','scripts/systems/effect_system.gd',
 'scripts/data/item_data.gd','scripts/simulation/battle_simulation.gd',
 'scripts/data/artifact_role.gd',str(permission_path.relative_to(ROOT)).replace('\\','/')]
payload=dict(version=1,date='2026-11-15',status='review_draft_not_runtime',common_rules=COMMON,
 source_sha256={p:hashlib.sha256((ROOT/p).read_bytes()).hexdigest() for p in SOURCE_PATHS},
 sdk_source={'path':str(SDK_PATH),'sha256':hashlib.sha256(SDK_PATH.read_bytes()).hexdigest(),'catalog_count':len(sdk)},
 counts={'quality':dict(Counter(x['quality'] for x in items)),'category':dict(Counter(x['category'] for x in items)),
         'artifact_roles':dict(Counter(x['artifact_type'] for x in items if x['category']=='法器'))},items=items)
(ROOT/'docs/sources/low-grade-batch2-2026-11-15.json').write_text(json.dumps(payload,ensure_ascii=False,indent=2)+'\n','utf-8')

def stats_text(x,lv=0): return '；'.join(f'{k}{v[lv]}' for k,v in x['stats'].items())
def size_text(x): return '×'.join(map(str,x['size']))
def cost_text(x): return '/'.join(str(x['base_cost'][k]) for k in ['hp','stamina','spirit'])
def type_text(x): return x['attack_type'] if x['category']=='武器' else x['armor_type'] if x['category']=='防具' else x['artifact_type']
def sdk_text(x): return '；'.join(str(n)+' '+sdk_by_id[n]['name'] for n in x['sdk_references']) or '本项目缺口原创；无指定SDK原型'

# Human-readable document from the same source as the workbook.
doc=['# 低品级物品第二批：多样化审阅稿','',
 '**2026-11-15｜10凡品＋20良品，共30件；未接入游戏。** 第一批15件保持独立，本批不沿用其固定三类等量分配。新增8武器、7防具、15法器；法器包含攻击5、防护4、恢复4、功能2。',
 '', '本批按当前减半后的运行数据、核心01和品级权限矩阵设计。SDK只提供组合思路，不照搬品阶、状态、数值或名称。完整阶段、费用、配方、类型、材质、实现缺口及逐件参考见[审阅工作簿](../output/spreadsheet/'+STEM+'.xlsx)和[结构化草案](sources/low-grade-batch2-2026-11-15.json)。',
 '', '## 本批与第一批的区别','',
 '- 武器补命中回血、快斩击、双元素分量、边缘进攻、失手后的短下轮、对有甲目标增伤、法武交替充能。',
 '- 防具补开场初甲、法术型防御、暴击回甲、施法回甲、角落恢复、治疗转盾与无甲空档缓冲。',
 '- 法器补节灵/高频攻击、延迟落雷、低血收尾、用符派生、普通盾扩容/破后恢复/定向生成/应急一次，以及血体灵交换、削毒、单目标校准。',
 '- 凡品以直接特性和资源取舍为主；良品以一个清楚循环为主。仍保留部分基础器具作为组合底座，不要求每件都挂复杂监听。',
 '', '## 规则与审阅边界','']
for k,v in COMMON.items(): doc+=['- **'+k+'：**'+v]
doc+=['','## 30件总览','','基础消耗顺序为气血／体力／灵力；“—”表示无主CD，事件另列ICD。所有特色为建议。','',
 '| 名称 | 品级 | 类别·类型 | 材质 | 占格 | 基础数值 | CD／ICD | 消耗 | 核心差异 |',
 '| --- | --- | --- | --- | --- | --- | --- | --- | --- |']
for x in items:
    timing=(str(x['stages'][0]['cooldown'])+'秒') if x['stages'][0]['cooldown'] else ('ICD'+str(x['internal_cooldown'])+'秒' if x['internal_cooldown'] else '—')
    doc.append(f"| {x['name']} | {x['quality']} | {x['category']}·{type_text(x)} | {x['material_type']} | {size_text(x)} | {stats_text(x)} | {timing} | {cost_text(x)} | {x['feature']} |")
doc+=['','## 逐件机制、三阶段与取舍','']
for i,x in enumerate(items,1):
    doc += [f"### {i:02d} {x['name']}（{x['quality']}）",'',
      f"- **身份：**{x['category']}／{x['form']}，{type_text(x)}；{size_text(x)}格；元素{x['element']}；{x['material_type']}（{x['material_detail']}）。",
      f"- **三阶段：**"+'；'.join(k+' '+ '→'.join(map(str,v)) for k,v in x['stats'].items())+f"。主CD {'→'.join(str(s['cooldown']) for s in x['stages'])}秒；基础费用血/体/灵={cost_text(x)}；ICD{x['internal_cooldown']}秒。",
      '- **机制：**'+x['rules'], '- **取舍：**'+x['tradeoff'],
      f"- **投放：**{x['shop']}；购买/使用均{x['usable_realm']}；基价{x['base_price']}，买{x['buy_price']}／卖{x['sell_price']}灵石。",
      '- **强化：**每次 '+ ' 或 '.join(n+'×'+str(q) for n,q in x['materials'])+f"；手工{x['enhancement_fees'][0]}/{x['enhancement_fees'][1]}。{x['material_basis']}。",
      '- **参考：**'+sdk_text(x)+'。'+x['local_reference'],
      '- **权限与实现：**'+','.join(x['permissions'])+'；'+x['implementation']+'。',
      '- **形态：**'+x['art'],'']
doc+=['## 优先组合与需要防止的偏差','',
 '| 组合方向 | 示例 | 取舍与核查点 |','| --- | --- | --- |',
 '| 法武交替 | 鸣鼓锤＋听雨袖＋功法法术 | 同一次真实施法分别充能/回甲；不得把法器SPELL算施法，不提前开放连携系统。 |',
 '| 治疗护盾 | 吮血荆刃＋回潮软甲＋蓄波璧 | 回血必须真实、非过量；额外盾耗灵，ICD与容量限制均在；不是免费无限盾。 |',
 '| 破盾后续防 | 引壁旗＋续壳匣＋有护甲容量的防具 | 普通盾破后才回甲，不反过来产盾、不回溯救致死击。 |',
 '| 重武器续航 | 沉锋斧／踏隙枪＋承力扣 | 先能完整付费才回体；不能把返还当作降低发动门槛。 |',
 '| 高耗灵攻击 | 赤髓灯／伏霆钵＋沥血壶＋回血来源 | 血灵交换有生存风险与频率/占格投入；不借恢复循环无限同刻发动。 |',
 '| 空间取舍 | 踏隙枪＋守隅靴＋定位砚／引壁旗 | 三格枪和角落靴争位置，上邻方向限制明确；小盘边缘条件容易满足需实战估值。 |',
 '| 消耗品进攻 | 符箓＋落烬盏 | 增加用符价值，仍消耗实际符箓，派生不能自触发。 |',
 '', '## 验证与下一步','',
 '已做静态完整性、名称/ID查重、权限逐行检查、材料引用、90条阶段与公式缓存检查，另输出表格数据预览。未做原生Excel排版渲染、游戏实现、战斗模拟、实战平衡、图片或存档修改。详见artifacts/low-grade-batch2-20261115/validation.json。',
 '', 'A/B/C是接入工作量预判，不是可用状态。下一步先审阅方向和具体条目，再依用户指令细化/接入；无新增必答选择题。所有两次强化值仍是本批建议，不替原装备定案。','']
(ROOT/'docs/low-grade-expansion-batch2.md').write_text('\n'.join(doc),'utf-8')

# Workbook retains existing review palette and separates wide narrative sheets.
wb=xlsxwriter.Workbook(OUT/(STEM+'.xlsx'))
wb.set_properties({'title':'低品级物品第二批多样化审阅表','subject':'30件候选，未接运行','author':'苍澜界项目'})
title=wb.add_format({'font_name':'Microsoft YaHei','font_size':16,'bold':True,'font_color':'white','bg_color':'#253E50','valign':'vcenter'})
note=wb.add_format({'font_name':'Microsoft YaHei','font_size':10,'font_color':'#9A5714','bg_color':'#FFF4DF','text_wrap':True,'valign':'vcenter'})
head=wb.add_format({'font_name':'Microsoft YaHei','font_size':10,'bold':True,'font_color':'white','bg_color':'#446579','text_wrap':True,'valign':'vcenter'})
body=wb.add_format({'font_name':'Microsoft YaHei','font_size':10,'font_color':'#1756A0','text_wrap':True,'valign':'top'})
formula=wb.add_format({'font_name':'Microsoft YaHei','font_size':10,'font_color':'#151515','num_format':'0.##','valign':'top'})
green=wb.add_format({'font_name':'Microsoft YaHei','font_size':10,'font_color':'#2C7651','text_wrap':True,'valign':'top'})
previews=[]
def sheet(name,headers,widths,rows,height=60,source=False):
    s=wb.add_worksheet(name);s.hide_gridlines(2);s.freeze_panes(4,1)
    s.merge_range(0,0,0,len(headers)-1,name+'｜第二批30件候选',title);s.set_row(0,34)
    s.merge_range(1,0,1,len(headers)-1,'10凡品＋20良品 · 待审、未接游戏 · 蓝字为建议，绿字为来源，黑字为公式',note);s.set_row(1,30)
    s.set_row(3,32)
    for c,(h,w) in enumerate(zip(headers,widths)):s.write(3,c,h,head);s.set_column(c,c,w)
    for r,row in enumerate(rows,4):
        s.set_row(r,height)
        for c,v in enumerate(row):s.write(r,c,v,green if source else body)
    s.autofilter(3,0,3+len(rows),len(headers)-1);s.set_landscape();s.set_paper(9);s.fit_to_pages(1,0)
    s.repeat_rows(0,3);s.set_margins(.25,.25,.4,.4);s.set_footer('&L第二批物品 · 待审&R第 &P 页 / &N 页')
    s.print_area(0,0,3+len(rows),len(headers)-1)
    previews.append((name,headers,widths,rows));return s
sheet('00说明',['项目','口径'],[23,145],list(COMMON.items()),height=92)
sheet('01总览',['名称','品级','类别','类型','占格','元素','最低境界','基础数值','主CD秒','血体灵费用','玩法差异'],
      [16,8,9,12,9,9,12,52,10,14,22],[[x['name'],x['quality'],x['category'],type_text(x),size_text(x),x['element'],x['usable_realm'],stats_text(x),x['stages'][0]['cooldown'],cost_text(x),x['feature']] for x in items])
sheet('02类型材质',['名称','器型','攻击类型','防御类型','法器类型','主材质','结构说明','占格','元素','美术形态'],
      [16,13,12,12,12,12,52,9,9,75],[[x['name'],x['form'],x['attack_type'],x['armor_type'],x['artifact_type'],x['material_type'],x['material_detail'],size_text(x),x['element'],x['art']] for x in items],height=72)
rows=[]
for x in items:
    for st in x['stages']:rows.append([x['name'],x['quality'],st['level'],stats_text(x,st['level']),st['cooldown'],x['base_cost']['hp'],x['base_cost']['stamina'],x['base_cost']['spirit'],x['internal_cooldown'],x['mode']])
s=sheet('03三阶段',['名称','品级','阶段','数值','主CD秒','耗血','耗体','耗灵','固定ICD秒','发动模式'],[16,8,8,65,11,9,9,9,13,16],rows)
for i,x in enumerate(items):
    if x['stages'][0]['cooldown']:
        for lv,cut in [(1,.2),(2,.5)]:
            row=4+i*3+lv;s.write_formula(row,4,f'=ROUND(E{5+i*3}-{cut},1)',formula,x['stages'][lv]['cooldown'])
sheet('04完整机制',['名称','触发与失败边界','成本和弱点','固定参数','模式','实现缺口'],[16,120,80,38,17,58],
      [[x['name'],x['rules'],x['tradeoff'],json.dumps(x['parameters'],ensure_ascii=False),x['mode'],x['implementation']] for x in items],height=135)
s=sheet('05价格配方',['名称','基价','买价','卖价','商铺','购买使用门槛','两阶段每次料任选一种','首次手工','二次手工','材料依据'],
      [16,10,10,10,28,16,48,12,12,72],[[x['name'],x['base_price'],x['buy_price'],x['sell_price'],x['shop'],x['usable_realm'],' 或 '.join(n+'×'+str(q) for n,q in x['materials']),*x['enhancement_fees'],x['material_basis']] for x in items],height=75)
for i,x in enumerate(items,4):
    s.write_formula(i,2,f'=ROUNDUP(B{i+1}*1.5,0)',formula,x['buy_price'])
    s.write_formula(i,3,f'=ROUNDDOWN(B{i+1}*0.5,0)',formula,x['sell_price'])
sheet('06权限来源',['名称','品级','权限ID与矩阵许可','SDK实际参考条目','本项目对照与改造'],[16,8,100,65,110],
      [[x['name'],x['quality'],'；'.join(p['id']+p['name']+' '+p['allowance'] for p in x['permission_evidence']),sdk_text(x),x['local_reference']] for x in items],height=126)
measure=[]
for x in items:
    dmg=sum(v[0] for k,v in x['stats'].items() if '伤害' in k)
    cd=x['stages'][0]['cooldown'];area=x['size'][0]*x['size'][1]
    if dmg and cd:measure.append([x['name'],dmg,cd,area,dmg/cd,dmg/cd/area,'无条件名义本体，不计命中、甲型、元素、条件、状态、费用与施法延迟'])
s=sheet('07基础量级',['名称','单次伤害','主CD秒','格数','伤害每秒','每秒每格','范围'],[18,14,14,10,18,18,100],measure)
for i,row in enumerate(measure,4):
    s.write_formula(i,4,f'=B{i+1}/C{i+1}',formula,row[4]);s.write_formula(i,5,f'=E{i+1}/D{i+1}',formula,row[5])
sheet('08来源快照',['路径','SHA256／说明'],[110,90],list(payload['source_sha256'].items())+[(str(SDK_PATH),payload['sdk_source']['sha256']),('验证边界','只做静态与表格核对，未游戏接入、未实战平衡、未原生Excel排版渲染')],source=True)
wb.close()

cached=openpyxl.load_workbook(OUT/(STEM+'.xlsx'),data_only=True)
raw=openpyxl.load_workbook(OUT/(STEM+'.xlsx'),data_only=False)
formula_count=0
for s in raw:
    for row in s:
        for c in row:
            if c.data_type=='f':
                formula_count+=1
                v=cached[s.title][c.coordinate].value
                assert isinstance(v,(int,float)) and math.isfinite(v), (s.title,c.coordinate,v)
assert cached['01总览'].max_row==34 and cached['03三阶段'].max_row==94

# Data-based legibility previews, explicitly not native spreadsheet screenshots.
font=ImageFont.truetype('C:/Windows/Fonts/msyh.ttc',16)
bold=ImageFont.truetype('C:/Windows/Fonts/msyhbd.ttc',24)
def wrap(text,width):
    result=[];line=''
    for ch in str(text):
        if font.getlength(line+ch)>width and line:result.append(line);line=''
        line+=ch
    return result+[line]
for name,heads,widths,values in previews:
    if name not in ['01总览','02类型材质','04完整机制','05价格配方']:continue
    w=2000;cols=[int((w-40)*v/sum(widths)) for v in widths]
    # Every item is visible across three pages of ten rows.
    for page,start in enumerate(range(0,len(values),10),1):
        render=[]
        for row in [heads]+values[start:start+10]:
            lines=[wrap(v,c-14) for v,c in zip(row,cols)]
            render.append((lines,max(map(len,lines))*23+16))
        h=125+sum(rh for _,rh in render)
        im=Image.new('RGB',(w,h),'#F5F7F9');d=ImageDraw.Draw(im)
        d.rectangle((0,0,w,72),fill='#253E50');d.text((20,20),name+f'｜第二批 第{page}页',font=bold,fill='white')
        d.text((20,85),'待审，未接入游戏 · 同源数据预览，非原生 Excel 排版截图',font=font,fill='#9A5714')
        y=120
        for ri,(lines,rh) in enumerate(render):
            d.rectangle((20,y,w-20,y+rh),fill='#446579' if ri==0 else 'white' if ri%2 else '#EAF0F4');left=20
            for ls,cw in zip(lines,cols):
                for li,line in enumerate(ls):d.text((left+7,y+7+li*23),line,font=font,fill='white' if ri==0 else '#1756A0')
                left+=cw
            y+=rh
        im.save(ART/f'{name}-{page}.png')
report=dict(status='passed',items=len(items),stages=90,counts=payload['counts'],sdk_catalog=len(sdk),runtime_catalog=len(runtime),
    sdk_references=len({n for x in items for n in x['sdk_references']}),formula_count=formula_count,
    permission_checks=sum(len(x['permissions']) for x in items),unapproved_permission_exceptions=0,name_collisions=[],
    validations=['名称及ID避重','90阶段及费用/尺寸非负','类型材质完整','品阶权限仅常规许可','工艺料真实引用','公式缓存','全30条预览生成'],
    not_done=['运行接入','战斗模拟与实战平衡','原生Excel排版渲染','绘图','真实存档修改'])
(ART/'validation.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n','utf-8')
print(json.dumps(report,ensure_ascii=False))
print(str(OUT/(STEM+'.xlsx')))
