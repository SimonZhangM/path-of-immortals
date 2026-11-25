"""Generate the 17-item design-review workbook. No runtime data is modified."""
from pathlib import Path
import json, math, sys, hashlib
from collections import Counter
import xlsxwriter
import openpyxl
from PIL import Image, ImageDraw, ImageFont

sys.stdout.reconfigure(encoding='utf-8')

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'output/spreadsheet'
OUT.mkdir(parents=True, exist_ok=True)
STEM = '低品级物品扩充审阅表-20261115'
DATA = Path(__file__).with_name('low-grade-expansion-review-2026-11-15.json')
PREVIEW = ROOT / 'artifacts/low-grade-expansion-review-20261115'
PREVIEW.mkdir(parents=True, exist_ok=True)

items = []
def add(code, name, quality, category, subtype, size, element, armor_type, mode, cd, stamina, spirit,
        damage, armor, restore, stat, stat_values, price, shop, realm, materials, feature, rules,
        art, flavor, permissions, reference, review='普通数值草案'):
    x = dict(code=code, proposed_id='draft.item.'+code, name=name, quality=quality, category=category,
             subtype=subtype, size=size, element=element, armor_type=armor_type, mode=mode,
             stamina_cost=stamina, spirit_cost=spirit, base_price=price, shop=shop, usable_realm=realm,
             materials=materials, feature=feature, rules=rules, art=art, flavor=flavor,
             permissions=permissions, reference=reference, review=review,
             draft_status='待用户审阅；未接入', grant_on_start=False, quest_item=False,
             sellable=True, drop_chance=0, craftable=False, upgrade_route='无普通升品路线',
             special_material_options=[], battle_eligible=category!='工具', enhancement_eligible=category!='工具')
    x['damage_type'] = {'剑':'斩击','锤':'钝击','枪':'穿刺','弓':'穿刺','盾':'钝击'}.get(subtype,'不适用')
    x['attack_element'] = '无' if subtype=='盾' else (element if category=='武器' else '不适用')
    x['hit_chance'] = .90 if damage[0] else None
    x['crit_chance'] = .05 if category=='武器' else 0
    x['crit_multiplier'] = 1.5 if category=='武器' else 1
    x['stages'] = []
    for lv in range(3 if category!='工具' else 1):
        x['stages'].append(dict(level=lv, cooldown=round(cd-[0,.2,.5][lv],1) if cd else 0,
                               damage=damage[lv], armor_capacity=armor[lv], recovery=restore[lv],
                               stat=stat, stat_value=stat_values[lv]))
    x['enhancement_fees'] = [4,8] if quality=='凡品' else ([8,16] if quality=='良品' else [])
    x['stock'] = '参与现行同类同品随机池，候选等权；抽中后当月1件，每月1日刷新' if category!='工具' else ''
    x['supply_realm'] = realm
    items.append(x)

add('yulingjian','御灵剑','凡品','武器','剑',[1,2],'金','不适用','周期轮转',5.5,0,2,
    [10,12,14],[0]*3,[0]*3,'无',[0]*3,180,'青石镇·铁匠铺／武器','炼气一层',
    [('精铁矿',6),('粗铁矿',8)],'耗灵攻击',
    '一次攻击只造成一个金属性斩击本体包，不额外附状态。基础费用为体力0、灵力2；实际费用仍经过现行合法修正。灵力不足时普通自动武器本轮空转并重开CD。',
    '青灰窄剑，暗金导灵槽，竖向完整剑身；不做飞剑群。','细金纹藏于剑脊，灵息入刃，锋芒才醒。',
    ['C001','C006','C085'],'SDK 400117 引灵短剑仅参考灵力支付；本项目赤纹剑8伤/5.5秒/耗体2')
add('zhenyuezhongchui','镇岳重锤','凡品','武器','锤',[2,2],'土','不适用','周期轮转',10,6,0,
    [30,37,44],[0]*3,[0]*3,'无',[0]*3,228,'青石镇·铁匠铺／武器','凡人',
    [('坚石',4)],'四格重击',
    '一个土属性钝击本体包，无蓄势、溅射、穿透或额外状态。四格全部占用，不可旋转；基础耗体6按现有多武器等规则修正。',
    '宽大石锤头与厚木柄斜向置于方形四格，土黄嵌缝；体量明显大于短柄铁锤。','厚石为首，沉木作柄，落处如山根轻震。',
    ['C001','C002','C006'],'本项目开山斧15伤/8.5秒/2格、震骨锤16伤/9秒/2格',
    '缺少同尺寸良品锤；强化值以同尺寸预算作暂拟对照')
add('yinlingfayi','引灵法衣','凡品','防具','身甲',[1,2],'水','灵甲','周期轮转',6,0,1,
    [0]*3,[8,10,13],[6,7,9],'护甲恢复',[0]*3,176,'青石镇·宗门商铺／防具','炼气一层',
    [('粗麻布',4)],'灵力回甲',
    '提供统一护甲上限；每轮消耗1灵力恢复护甲，溢出作废。护甲已满时该轮不付款，从完整CD重新计时；低于上限且灵力不足时同样不付款并重开CD。本条为该衣的周期行为，不推广全部防具。',
    '淡青布衣，领口与袖口细密水纹，衣摆纵向收束。','衣上水纹循息明灭，薄薄一袭，也能护住周身。',
    ['C001','C006','C085'],'本项目雷纹法袍7上限/3回甲/9秒；细布衣7上限/4回甲/6秒')
add('xingyunhutui','行云护腿','凡品','防具','护具·腿',[1,1],'风','轻甲','被动常驻',0,0,0,
    [0]*3,[2,3,5],[0]*3,'闪避百分点',[3,3,3],80,'青石镇·青石商铺／防具','凡人',
    [('熟皮',4)],'轻甲闪避',
    '上阵提供护甲上限和普通闪避+3个百分点，不自行回甲。同名多件的闪避只取最高一件，护甲贡献正常相加；不同来源按现有规则合并后裁剪。此固定闪避是固有特性，强化不提升。',
    '一对轻薄皮护腿收拢成单格，灰青皮面、浅色云纹与简短绑带。','皮面轻韧，束带贴腿，踏石过涧少一分牵绊。',
    ['C001','C006','C103'],'本项目皮护腿1回甲+轻灵1、束甲带6上限且无回甲')
add('canglingpei','藏灵佩','凡品','法器','功能',[1,1],'无','不适用','被动常驻',0,0,0,
    [0]*3,[0]*3,[0]*3,'灵力上限',[20,30,40],160,'青石镇·宗门商铺／法器','炼气一层',
    [('粗灵玉',4),('灵玉',2)],'灵力储备',
    '仅炼气及以上入阵后增加灵力上限，不恢复当前灵力；凡人贡献严格为0。同名多件只取最高加成。移出时当前灵力截至新上限，再放入不会补满；普通恢复可在合法上限内填充。该物品不影响场外资源上限。',
    '厚润青白玉佩，中央凹槽与一线沉金，紧凑方形构图。','玉腹留空，似藏一泓未动的清泉。',
    ['C103'],'本项目聚元环每7.5秒恢复灵力7至2/3；本品只增加容量',
    '功能强化特例：容量20→30→40，无CD；非已确认普通倍率')
add('mingmujing','明目镜','凡品','法器','功能',[1,1],'无','不适用','被动常驻',0,0,0,
    [0]*3,[0]*3,[0]*3,'主动武器命中百分点',[4,5,6],140,'青石镇·宗门商铺／法器','凡人',
    [('粗灵玉',4),('灵玉',2)],'稳准',
    '仅提高自身合格主动武器本体的普通命中率；不提高法术、反击、追击及独立派生包命中。同名多件只取最高加成。与其他加成相加，最终0%～100%；不取得必中或绕过必闪。',
    '小巧圆铜镜，清亮镜心、窄玉环与短穗；保持单格完整轮廓。','拭去镜上尘，也拭去出手前一瞬犹疑。',
    ['C103'],'本项目武器基础90%命中；清神食品仅作现有加成量级参考',
    '功能强化特例：命中4→5→6个百分点，无CD')
add('zhuofengjian','灼锋剑','良品','武器','剑',[1,2],'火','不适用','周期轮转',5.5,2,1,
    [12,15,19],[0]*3,[0]*3,'预存灼烧增伤百分比',[25,25,25],320,'青石镇·铁匠铺／武器','炼气一层',
    [('赤铜矿',8),('粗铁矿',16)],'借火增伤',
    '在本次攻击发出前快照敌人是否已有至少1层灼烧；有则本体伤害获得+25%，与其他百分比修正基于同一基础值相加。不消耗灼烧、不自行施加灼烧；同一攻击之后新加的灼烧不能回补本次条件。仅修正本体，不复制附伤。',
    '暗铁剑身，刃根赤铜嵌纹与少量余烬红光；纵向两格。','刃锋不自行燃烧，却能借敌身余焰再进一寸。',
    ['C006','C039'],'本项目赤纹剑、赤焰枪提供灼烧；读取有无，不使用SDK公共状态消耗')
add('sandieqiang','三叠枪','良品','武器','枪',[3,1],'金','不适用','周期轮转',8.5,4,1,
    [22,28,35],[0]*3,[0]*3,'每第三次本体增伤百分比',[50,50,50],400,'青石镇·铁匠铺／武器','炼气一层',
    [('精铁矿',12),('粗铁矿',16)],'三次一重击',
    '单件持有0/1/2计数；自身自主轮转实际提交费用并发动后推进，第三次本体伤害+50%后归0。未命中也推进；资源不足、跳轮和未实际发动不计。外部调用、追击、反击、附伤不计且不享此增伤。仍只有一次攻击、一次命中与一次费用，不变成三段。冻结/禁用保留旧计数但不记录新事件；战后归0；同场离阵再入保留计数。',
    '横向长枪，枪颈三道金属节环，枪杆细长，缨穗克制。','三环束锋，三度递进，沉劲尽在最后一送。',
    ['C006','C020','C022'],'本项目雷纹枪19伤/9.5秒；SDK多段器物仅提示节奏差异，不复制其多次使用')
add('yizhengong','倚阵弓','良品','武器','弓',[1,2],'木','不适用','周期轮转',7,3,1,
    [15,19,24],[0]*3,[0]*3,'每邻接法器增伤百分比',[10,10,10],328,'青石镇·青石商铺／武器','炼气一层',
    [('硬木',8)],'邻器借势',
    '发出前读取已完成入阵、当前未被禁用或冻结的正交邻接法器件数，每件本体伤害+10%，最多2件即+20%。同一多格法器只计一次，不数斜角、法术或功法书。法器耗尽灵力不影响其作为法器的计数；增伤与其他百分比同基础相加。',
    '深色桑木长弓，两端嵌青玉，弓弦与弓身纵向展开。','弓梢玉扣应着邻器微鸣，弦上便多一分稳劲。',
    ['C006','C018','C030'],'SDK 400045 青竹灵剑仅参考邻接；改为有上限的单包增伤')
add('panxijia','磐息甲','良品','防具','身甲',[2,2],'土','重甲','周期轮转',8,0,0,
    [0]*3,[24,30,38],[8,10,12],'低甲回甲增幅百分比',[50,50,50],384,'青石镇·铁匠铺／防具','炼气一层',
    [('坚石',8)],'低甲稳固',
    '发动前读取角色统一护甲池；当前护甲严格低于当前上限25%时，本次原有回甲量+50%，即12/15/18。护甲上限必须大于0；本轮回血不参与判定，也不逐件计算各自剩余甲。满甲时无收益，照常进入下一CD。增加上限不补当前护甲；不产生独立第二次恢复事件。',
    '宽厚石片重甲，四格方形展开，土黄裂纹与铁扣，不画破碎失效。','层层磐片覆在胸前，危急时反而咬合得更紧。',
    ['C001','C006','C011'],'本项目札甲9上限/4回甲/8.5秒/2格；本品4格')
add('huijidun','回棘盾','良品','防具','盾',[1,2],'土','重甲','周期待发',8,2,0,
    [10,13,17],[8,10,13],[0]*3,'无',[0]*3,248,'青石镇·铁匠铺／防具','炼气一层',
    [('精铁矿',12),('粗铁矿',16)],'待发盾反',
    'CD完成后待发。下一次敌方合格主动攻击命中持有者时，先结算来袭攻击；持有者存活且攻击者仍为合法目标时，耗体2作一次无属性钝击反击，独立90%基础命中、不普通暴击。来袭被护甲/护盾完全吸收仍可触发，闪避、持续跳伤、反击或追击不触发。每个原始攻击事件最多一次；不能互相反击递归。实际反击后重开CD；资源不足保持待发，本次事件不追溯补发。不恢复护甲。',
    '纵向铁木长盾，中央短棘与厚盾缘；棘不过度外伸，盾面覆土纹。','盾面留痕，铁棘藏锋，守住一步，也还人一步。',
    ['C001','C006','C012','C102'],'SDK对扣护臂等参考攻守联动；盾反类型按本项目核心01固定钝击')
add('yaoluohuwan','药络护腕','良品','防具','护具·臂',[1,1],'木','轻甲','事件触发',0,0,0,
    [0]*3,[4,5,7],[3,4,5],'触发内置CD秒',[6,6,6],176,'青石镇·青石商铺／防具','炼气一层',
    [('粗麻布',8)],'服丹回甲',
    '监听持有者真实丹药使用完成事件：必须实际扣除丹药数量且效果合法提交。每个使用事件至多触发一次，一次消耗多枚不复制；丹药持续跳恢复、食品、治疗法术及读档不计。立即恢复3/4/5护甲，无附加费用，内置CD固定6秒；开战或新入阵完成后先等6秒。同名多件共享这6秒冷却，只由回甲量最高一件触发，平局按阵盘扫描；护甲上限各件正常相加。满甲可消耗本次机会，不储存补发。',
    '浅褐布护腕，青色药线和小铜扣，一对紧凑收拢于单格。','药线绕腕，温意随脉，将入口药力护成一层安稳。',
    ['C001','C006','C017','C088'],'SDK 400136 云纹护心甲监听相邻物品；改为仅真实服丹后回甲',
    '同名触发去重为本物品专门防叠方案；内置CD不随强化缩短')
add('jiexipei','节息佩','良品','法器','恢复',[1,1],'无','不适用','周期待发',8,0,1,
    [0]*3,[0]*3,[16,20,25],'体力触发阈值百分比',[35,35,35],300,'青石镇·宗门商铺／法器','炼气一层',
    [('粗灵玉',8),('灵玉',4)],'低体力补给',
    'CD完成后等待当前体力严格低于有效上限35%，且至少能恢复1点；耗灵1，恢复16/20/25体力，最多恢复至当前体力上限的2/3（现行恢复上限算法）。未满足条件或灵力不足继续待发，不扣费；恢复完成后重开CD。体力上限为0不发动。不消耗任何公共状态，不把体力补给反向转换为灵力。',
    '灰白扁玉佩，双环回纹与低饱和青绳，单格紧凑。','息急时温，息平时静，小佩替行路人留一口余力。',
    ['C011','C012','C085'],'SDK 400001 活血石低体力条件；本项目行气珠9体力/7.5秒/免费/2/3上限')
add('chengxinling','澄心铃','良品','法器','功能',[1,1],'无','不适用','周期待发',10,0,2,
    [0]*3,[0]*3,[0]*3,'每次净化虚弱实例数',[1,1,1],256,'青石镇·宗门商铺／法器','炼气一层',
    [('粗灵玉',8),('灵玉',4)],'专解虚弱',
    'CD完成后待发；自身有虚弱且能付灵力2时，整份移除当前虚弱实例，再重开CD。没有虚弱或资源不足不付款且继续待发。没有净化后的免疫、回血、回甲或减费；不能净化麻痹、毒蚀、灼烧等，也不能解除冻结、禁用、沉默、扰乱。铃自身受禁用/冻结时不可发动。',
    '小铜铃配白玉舌与浅青短穗，铃口完整可见，无大范围光环。','一声清越，散去心头沉重，余音便止。',
    ['C012','C058'],'本项目虚弱为单实例S2，可整份净化；不照搬SDK控制效果',
    '功能强化特例：只缩短主CD10→9.8→9.5；净化范围和费用保持')
add('chengluping','承露瓶','良品','法器','恢复',[1,2],'木','不适用','周期轮转',8,0,1,
    [0]*3,[0]*3,[6,8,10],'每邻接木器额外回血',[4,5,6],320,'青石镇·宗门商铺／法器','炼气一层',
    [('粗灵玉',8),('灵玉',4)],'邻木承露',
    '发动前读取已完成入阵、当前未禁用/冻结的正交邻接木属性器具（六类器具均可），每件增加4/5/6回血，最多2件；总回血6～14/8～18/10～22。多格同件只计一次；不数自己、斜角、功法书、法术和阵盘底座。不耗层、不附生机，最多回到气血上限。满血时该轮不付费并重开CD；不足1灵力时同样空过该轮。',
    '修长青瓷瓶，木藤绕颈、瓶腹露珠纹，纵向两格。','瓶口承清露，邻木添生意，半瓶也有润物之功。',
    ['C001','C006','C018','C030'],'SDK 400132 护命玉扣与400104栖露藤环；改为有封顶的直接回血')
add('tanluhuozhe','探路火折','下品','工具','照明耗用',[1,1],'无','不适用','地图手动交互',0,0,0,
    [0]*3,[0]*3,[0]*3,'每次消耗件数',[1]*3,6,'青石镇·青石商铺／杂货','凡人',[],
    '点火照明',
    '仅在明确要求火折的地图事件选项中使用；成功完成一次照明交互消耗1件，取消、条件失败或保存失败不消耗。没有自由点燃持续时间，也不自动揭图、增伤、附炎或改掉落。不能上阵、强化、作装备辅材或修炼。数量按物品单位保存，火折为一次耗用物，不引入耐久。',
    '短竹筒火折与半开筒盖，暗红余烬，不使用灵纹或魔法发光。','一筒余火，照得见脚下，也照得清石壁旧痕。',
    ['C001','C082','C086'],'本项目新增探索工具；非SDK同名复用')
add('caiyaochan','采药铲','下品','工具','采集工具',[1,2],'无','不适用','地图手动交互',0,3,0,
    [0]*3,[0]*3,[0]*3,'每次消耗件数',[0]*3,12,'青石镇·药材铺／工具','凡人',[],
    '带根取药',
    '仅对明确要求药铲的带根采集选项生效；成功交互实际消耗3体力，药铲保留。体力不足、取消或保存失败不扣体；同次交互与原有费用采用本选项明确的3体力总费，不重复扣原费用。没有通用产量、成功率或稀有度加成。多把无额外收益；不能上阵、强化、作装备辅材或修炼，无耐久。',
    '窄铁铲头配短木柄，沾少量泥土，完整纵向两格，无灵光。','薄刃探入土中，留住根须，也留住药性。',
    ['C001','C002','C085'],'本项目新增探索工具；药材铺工具入口需后续接入')

items[-2]['stock']='每月固定10件，每月1日补满；非装备随机货架'
items[-1]['stock']='每月固定3件，每月1日补满；新增工具分类，非装备随机货架'
for x in items[-2:]:
    x['draft_status']='用户要求暂缓；旧参数仅留作历史，不纳入接入计划'

# Explicit classification is independent of element and enhancement recipe choices.
classifications = {
 'yulingjian': ('金属', '精铁剑身；导灵槽为工艺，不改变主材质'),
 'zhenyuezhongchui': ('石质', '坚石锤头为主；硬木柄为辅'),
 'yinlingfayi': ('布质', '布衣为本体；导灵水纹为工艺'),
 'xingyunhutui': ('皮质', '熟皮为主；纤维绑带为辅'),
 'canglingpei': ('玉质', '青白灵玉为主；金属嵌线为辅'),
 'mingmujing': ('金属', '铜镜为主；玉环为功能辅材'),
 'zhuofengjian': ('金属', '铁剑身为主；赤铜嵌纹为辅'),
 'sandieqiang': ('金属', '精铁枪头为主；木枪杆为辅'),
 'yizhengong': ('木质', '桑木弓身为主；玉扣与弓弦为辅'),
 'panxijia': ('石质', '坚石甲片为主；铁扣与内衬为辅'),
 'huijidun': ('金属', '铁盾面和短棘为主；木芯为辅'),
 'yaoluohuwan': ('布质', '布护腕为主；药线与铜扣为辅'),
 'jiexipei': ('玉质', '灵玉为主；系绳为辅'),
 'chengxinling': ('金属', '铜铃为主；白玉铃舌为功能辅材'),
 'chengluping': ('陶瓷', '青瓷瓶为主；藤饰与灵玉内芯为辅'),
}
for x in items:
    if x['category'] == '工具':
        continue
    x['material_type'], x['material_detail'] = classifications[x['code']]
    x['defense_element'] = x['element'] if x['category'] == '防具' else '不适用'
    x['artifact_role'] = {'功能':'utility', '恢复':'recovery'}[x['subtype']] if x['category'] == '法器' else None
    x['artifact_type'] = x['subtype'] if x['category'] == '法器' else '不适用'
    x['classification_status'] = '本轮补齐的设计建议；待审阅，未接运行'
    x['material_recipe_basis'] = ('强化灵性核心；粗灵玉／灵玉任选一种，不等于本体一定是玉质'
                                  if x['category'] == '法器' else '强化主要受力材料；按原配方任选一种，不追加复合材料费用')
    if x['code'] == 'chengluping':
        x['art'] += ' 内含灵玉导灵芯，不外露；用于说明既有灵玉强化路线。'

common_rules = [
 ('文档状态','2026-11-15复核：15件装备仍待审；攻击类型、甲型、法器用途及主材质已逐件列明。保留17件、47条阶段记录供追溯，两件旧工具继续暂缓。两档四件采药／挖矿工具已另案接入，旧工具参数不适用。'),
 ('分类口径','武器攻击类型、护甲防御类型、法器用途、主材质与元素分别记录。金属性不等于金属材质；耗灵武器不自动成为法术型。复合材质注明主辅；强化用料是工艺补强对象，不由主材质反推所有配方。'),
 ('本轮数据复核','13件现有对照的基础伤害／护甲上限／恢复／CD／费用与当前运行目录一致，采用11月14日减半后口径，不再减半。当前来源哈希与对照快照见结构化草案source_audit；原稿未保留原时点哈希，不声称历史文件逐字一致。仍未进行实战平衡。'),
 ('来源与边界','参考SDK效果方向，名称与其完整2085条目录和本项目运行目录查重；本稿不复制SDK数值。参考清单可能含未发布条目。没有改变运行JSON、商店、图像或存档。'),
 ('单位','占格=列×行，矩形全占、不可旋转；CD与触发内置CD单位秒；伤害、护甲、恢复、资源均为点；加成注明百分比或百分点；价格为灵石。'),
 ('普通命中与暴击','主动武器基础命中90%，普通暴击5%、倍率1.5。回棘盾反击基础命中90%、不普通暴击。基础闪避已包含在基准成对概率里，不重复扣10%；额外修正合并后裁剪0%～100%。'),
 ('伤害与费用','表中均为当前减半后的新设计基值，不再减半。伤害包按既有甲型、元素、状态等修正；同基础百分比相加，不额外连乘。体/灵是基础单次费用，仍应用合法费用修正；双资源整组付款，失败不部分扣费。'),
 ('发动时点','攻击均即时结算，无额外施法前摇、弹道时间或多段。战前已上阵周期器具从完整主CD起步；战内真正新入阵先走现行3秒入阵CD，再走主CD。同一次暂停移出再放回按核心01保留计时，不刷新收益。'),
 ('模式与失败','普通周期器具可自动/手动，默认自动；普通自动武器资源不足沿核心01§1.26空转。周期待发采用开启/关闭，默认开启，就绪等条件且实际发动才支付；无资源继续等。事件触发默认开启、不能手动绕过条件。被动无操作；工具只限指定地图选项。'),
 ('生命期与控制','冻结/禁用期间不计新事件、不补记，旧计数保留；待发及解控重开CD按核心01。所有新器具是道具，普通法术沉默不因有灵力费用就扩展到它们。战后清除计数、待发与触发冷却，下场重新计时。药络护腕同名共用的6秒仅为使用间隔限制，按战斗模拟时间流逝；受控仍不能触发，控制期间服丹不补记，不享有改动器具轮转CD的权限。'),
 ('同场移出再入','本稿新增计数/触发冷却以物品单位ID或明确同名效果键保存至战斗结束；同场重入不刷新计数与冷却。真正移出清除待发资格，重入重新完成入阵和主CD。同次暂停整理沿既有保留规则。'),
 ('邻接','仅正交边接触；一件物品无论接触几条边只计一次。名单在该次效果发出前快照；目标须已完成入阵且当前未被禁用/冻结。明确上限2件，不建立连线、共享资源池或给邻器减CD。'),
 ('被动作用','静态护甲容量/甲型/防御元素依既有规则保留；本稿行云护腿闪避、藏灵佩容量、明目镜命中均定义为上阵固有加成，冻结/禁用时仍保留，移出才移除。不是受控期间继续监听。'),
 ('库存与使用','装备每件独立、无限正常使用，无耐久，不能叠成一个运行实例；非任务物品、可出售和仓储，默认不赠送、不掉落。工具数量可在列表合并显示但按每单位占1/2格计容量，不免储物袋容量。'),
 ('境界','良品使用门槛炼气一层。凡品御灵剑/引灵法衣/藏灵佩也建议售卖与使用均从炼气一层起，其余凡品与两工具凡人可用。凡人当前/上限灵力始终0，任何加成不得绕开。'),
 ('两次强化','第一次主装+2件同品同类未强化辅装；第二次主装+1件同品同类一次强化辅装。成功率100%。每次任选一种足量工艺料，不混合，不从无到有打造；无特殊掉落替代路线。主装名称、品级、尺寸、元素、甲型和机制不变。'),
 ('强化数值','主CD累计-0.2/-0.5秒；无主CD仍无。触发内置CD、条件阈值、伤害百分比、邻接上限、费用均不变。三件功能法器的特例见各行；护具固有闪避不变。'),
 ('强化对标限制','良品未有正式上品可对标：本稿将二次普通主数值安排在基础约1.5～1.75倍，并计入减CD，作为完整可审暂拟值，不能宣称已经满足“略超真实上品”。凡品缺同尺寸/同机制良品对照处也单列；不批量补写原73件凡品强化。'),
 ('配方与售价','凡品手工4/8沿现行；良品8/16及良品基础料用量为本次建议。材料两阶段同量；第二阶段另有同阶段辅装。买价=向上取整(基价×1.5)，卖价=向下取整(基价×0.5)；强化不加出售溢价。'),
 ('投放','15件装备只建议入商店候选池，同类同品等权、抽中后每月限1件，使用现行商店配额；不是每月保证出现。工具有独立固定库存。无新增掉落、任务奖励或打造路线。'),
 ('工具范围','本表探路火折／旧采药铲仅为暂缓历史建议，事件绑定仍为0。当前采药／挖矿已另案实现两档四工具，按原产量2／6倍、关键分类免袋容量、自动选最高可用档；详见地图互动正文。'),
 ('图像','全部采用既有仙侠手绘物品风格、清晰材质、完整主体、透明背景。武器防具按占格构图；工具亦按尺寸，法器沿表中轮廓。绘图与导入未执行，素材路径不伪填。'),
 ('审阅重点','藏灵佩/明目镜的无CD强化、澄心铃只减CD、药络护腕同名触发去重、三件凡品炼气门槛、良品缺上品对标；这些已给具体建议，无空数值，但均需随本稿审阅。'),
 ('核对范围','数据完整性、名称/ID避重、三阶段CD、强化材料引用、价格公式、尺寸、品级权限及基础量级算术；未运行游戏、战斗模拟或实战平衡。')]

source_paths = [
 ('当前装备数据','data/maps/inventory_items.json'),
 ('当前买卖规则','data/shops/trade_rules.json'),
 ('当前基价','data/shops/item_base_prices.json'),
 ('机制定案','docs/01_核心定案_七系功法与战斗规则.md'),
 ('品级权限','output/spreadsheet/t01-03-品级机制权限矩阵-260928.xlsx'),
 ('强化规则','docs/equipment-star-enhancement-design.md'),
 ('现有材料数值','docs/enhancement-batch-preprocess.md'),
 ('绘图规则','docs/item-art-style-guide.md'),
 ('SDK参考','D:/SteamLibrary/steamapps/common/口袋修仙 Demo/ModSDK/reference/domains/items/base-item-public-catalog.json')]

# Verify the numeric comparisons against the current runtime, before exporting.
current=json.loads((ROOT/'data/maps/inventory_items.json').read_text(encoding='utf-8-sig'))
by_name={x['name']:x for x in current}
# name: damage, armor capacity, first recovery, cooldown, stamina, spirit
baseline_expected = {
 '赤纹剑': (8,0,0,5.5,2,0), '开山斧': (15,0,0,8.5,3,0),
 '震骨锤': (16,0,0,9,4,0), '雷纹枪': (19,0,0,9.5,4,0),
 '桑木弓': (12,0,0,7,3,0), '雷纹法袍': (0,7,3,9,0,0),
 '细布衣': (0,7,4,6,0,0), '皮护腿': (0,2,1,9,0,0),
 '束甲带': (0,6,0,0,0,0), '札甲': (0,9,4,8.5,0,0),
 '聚元环': (0,0,7,7.5,0,0), '行气珠': (0,0,9,7.5,0,0),
 '回春佩': (0,0,7,7.5,0,1),
}
for name, expected in baseline_expected.items():
    r=by_name[name]
    recovery=next((e['value'] for e in r.get('effects',[]) if e['effect'] in ('restore_armor','restore_capped')),0)
    actual=(r.get('base_damage',0),r.get('armor_capacity',0),recovery,r['cooldown'],r['base_stamina_cost'],r['spirit_cost'])
    assert actual == expected, (name, actual, expected)
audit_paths=[p for _,p in source_paths[:-1]] + ['scripts/data/artifact_role.gd','data/maps/enhancement_materials.json']
source_audit=dict(date='2026-11-15',scope='13件数值对照与本轮分类；非实战平衡验证',
    source_sha256={p:hashlib.sha256((ROOT/p).read_bytes()).hexdigest() for p in audit_paths},
    runtime_baselines=[by_name[n] for n in baseline_expected])
payload = dict(version=2,status='review_draft_not_runtime',date='2026-11-15',
               common_rules=dict(common_rules),sources=dict(source_paths),source_audit=source_audit,items=items)
DATA.write_text(json.dumps(payload,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')

# One structured draft feeds every worksheet and the visual review, avoiding divergent copies.
wb = xlsxwriter.Workbook(OUT/(STEM+'.xlsx'))
wb.set_properties({'title':'低品级物品扩充审阅表','subject':'17件候选完整数据；未接入游戏','author':'苍澜界项目'})
fmt_title=wb.add_format({'font_name':'Microsoft YaHei','font_size':16,'bold':True,'font_color':'#FFFFFF','bg_color':'#253E50','valign':'vcenter'})
fmt_note=wb.add_format({'font_name':'Microsoft YaHei','font_size':10,'font_color':'#9A5714','text_wrap':True,'valign':'vcenter','bg_color':'#FFF4DF'})
fmt_head=wb.add_format({'font_name':'Microsoft YaHei','font_size':10,'bold':True,'font_color':'white','bg_color':'#446579','text_wrap':True,'valign':'vcenter'})
fmt_text=wb.add_format({'font_name':'Microsoft YaHei','font_size':10,'font_color':'#3D454B','text_wrap':True,'valign':'top'})
fmt_input=wb.add_format({'font_name':'Microsoft YaHei','font_size':10,'font_color':'#1756A0','text_wrap':True,'valign':'top'})
fmt_formula=wb.add_format({'font_name':'Microsoft YaHei','font_size':10,'font_color':'#151515','num_format':'0.00','valign':'top'})
fmt_integer=wb.add_format({'font_name':'Microsoft YaHei','font_size':10,'font_color':'#151515','num_format':'0','valign':'top'})
fmt_import=wb.add_format({'font_name':'Microsoft YaHei','font_size':10,'font_color':'#2C7651','text_wrap':True,'valign':'top'})
formats = [fmt_text,fmt_input,fmt_formula,fmt_import]
preview_tables=[]

def sheet(name,headers,widths,rows,note='',height=40,imported=False):
    s=wb.add_worksheet(name);s.hide_gridlines(2);s.freeze_panes(4,1)
    s.merge_range(0,0,0,len(headers)-1,name+' · 17件物品审阅稿',fmt_title);s.set_row(0,34)
    s.merge_range(1,0,1,len(headers)-1,note or '15件装备待审；2件旧工具暂缓。蓝字为建议/历史草案，绿字为引用，黑字为公式。未接入游戏。',fmt_note);s.set_row(1,32)
    s.set_row(3,30)
    for c,(h,w) in enumerate(zip(headers,widths)):
        s.write(3,c,h,fmt_head);s.set_column(c,c,w)
    for r,row in enumerate(rows,4):
        s.set_row(r,height)
        for c,v in enumerate(row):s.write(r,c,v,fmt_import if imported else fmt_input)
    if rows:s.autofilter(3,0,3+len(rows),len(headers)-1)
    s.set_landscape();s.set_paper(9);s.fit_to_pages(1,0);s.repeat_rows(0,3)
    s.set_margins(.25,.25,.4,.4);s.set_footer('&L苍澜界 · 待审稿&R第 &P 页 / &N 页')
    s.print_area(0,0,len(rows)+3,len(headers)-1)
    preview_tables.append((name,headers,widths,rows,height))
    return s

sheet('00说明',['项目','规则'],[23,130],common_rules,height=67)

def summary(x):
    b=x['stages'][0];n=x['name']
    if x['category']=='武器':return f"伤害{b['damage']}；{x['feature']}"
    if x['category']=='防具':return f"护甲上限{b['armor_capacity']}；"+(f"回甲{b['recovery']}；" if b['recovery'] else '')+x['feature']
    if n=='藏灵佩':return '灵力上限+20；不回灵'
    if n=='明目镜':return '主动武器命中+4个百分点'
    if n=='节息佩':return '体力低于35%时恢复16，至2/3上限'
    if n=='澄心铃':return '净化自身1份虚弱'
    if n=='承露瓶':return '回血6+4×相邻木器数，最多14'
    return x['feature']

overview=[]
for x in items:
    b=x['stages'][0]
    overview.append([x['name'],x['quality'],x['category']+'·'+x['subtype'],f"{x['size'][0]}×{x['size'][1]}",x['element'],x['usable_realm'],
                     summary(x),b['cooldown'] if b['cooldown'] else '无主CD',x['stamina_cost'],x['spirit_cost'],x['feature'],'暂缓／旧建议' if x['category']=='工具' else '待审阅'])
sheet('01未强化总览',['名称','品级','类别','占格','元素','最低使用境界','核心数据','CD秒','耗体','耗灵','特色','当前状态'],[16,8,17,8,8,12,45,10,8,8,14,17],overview,height=48)

stage_rows=[]
for x in items:
    for b in x['stages']:
        stage_rows.append([x['name'],x['quality'],['未强化','一次强化','二次强化'][b['level']],
                           b['damage'],b['armor_capacity'],b['recovery'],b['cooldown'],x['stamina_cost'],x['spirit_cost'],b['stat'],b['stat_value'],x['review']])
s=sheet('02三阶段数值',['名称','品级','阶段','基础伤害','护甲上限','基础恢复','主CD秒','耗体','耗灵','特性数值名称','特性数值','审阅说明'],[16,8,12,10,10,10,10,8,8,29,10,50],stage_rows,height=44)
row=4
for x in items:
    base_row=row+1
    for b in x['stages']:
        if b['level'] and b['cooldown']:
            reduction=[0,.2,.5][b['level']]
            s.write_formula(row,6,f'=ROUND(G{base_row}-{reduction},1)',fmt_formula,b['cooldown'])
        row+=1

sheet('03逐件机制',['名称','发动范式','完整效果与触发边界','攻击类型／防御甲型','机制权限','参考来源'],[16,16,115,22,24,65],
      [[x['name'],x['mode'],x['rules'],x['damage_type']+'／'+x['armor_type'],','.join(x['permissions']),x['reference']] for x in items],height=147)

economic=[]
for x in items:
    economic.append([x['name'],x['quality'],x['base_price'],math.ceil(x['base_price']*1.5),x['base_price']//2,x['shop'],x['supply_realm'],x['stock'],
                     '无掉落；无任务赠送；无打造；可出售；无升品路线'])
s=sheet('04价格与投放',['名称','品级','基价','买价','卖价','购买来源','出现门槛','库存规则','其他获取'],[16,8,10,10,10,34,12,62,50],economic,height=64)
for i,x in enumerate(items,4):
    excel=i+1;p=x['base_price']
    s.write_formula(i,3,f'=ROUNDUP(C{excel}*1.5,0)',fmt_integer,math.ceil(p*1.5))
    s.write_formula(i,4,f'=ROUNDDOWN(C{excel}*0.5,0)',fmt_integer,p//2)

recipes=[]
for x in items:
    if x['category']=='工具':
        recipes.append([x['name'],'不适用','不适用','不适用','不适用',0,0,'不强化，不作辅装'])
    else:
        mats=' 或 '.join(f'{n}×{v}' for n,v in x['materials'])
        f1,f2=x['enhancement_fees']
        recipes.append([x['name'],'同品同类未强化×2','同品同类一次强化×1',mats,mats,f1,f2,x['review']])
s=sheet('05强化配方',['名称','第一次装备辅材','第二次装备辅材','第一次工艺料任选一种','第二次工艺料任选一种','首次手工费','二次手工费','备注'],[16,26,28,44,44,13,13,50],recipes,height=64)

benchmarks=[]
for x in items:
    if x['category']=='武器':
        b=x['stages'][0];mult=1
        if x['name']=='灼锋剑':mult=1.25
        if x['name']=='三叠枪':mult=1+(.5/3)
        if x['name']=='倚阵弓':mult=1.2
        benchmarks.append([x['name'],b['damage'],b['cooldown'],x['size'][0]*x['size'][1],mult,
                           b['damage']/b['cooldown'],b['damage']*mult/b['cooldown'],b['damage']*mult/b['cooldown']/(x['size'][0]*x['size'][1]),
                           '基础理论伤害/秒；不含命中、暴击、防御、资源中断与状态伤害。三叠枪为完整三次的均值。'])
s=sheet('06基础量级',['名称','基础伤害','CD秒','格数','单项条件系数','无条件伤害每秒','条件满足每秒','条件满足每秒每格','计算范围'],[16,12,10,10,15,19,19,23,83],benchmarks,height=64)
for r,v in enumerate(benchmarks,4):
    er=r+1
    for col,formula,val in [(5,f'=IF(C{er}>0,B{er}/C{er},0)',v[5]),(6,f'=F{er}*E{er}',v[6]),(7,f'=IF(D{er}>0,G{er}/D{er},0)',v[7])]:
        s.write_formula(r,col,formula,fmt_formula,val)

sheet('07美术与文案',['名称','占格','物品形态要求','物品配词','素材状态'],[16,10,95,70,18],
      [[x['name'],f"{x['size'][0]}×{x['size'][1]}",x['art'],x['flavor'],'未绘制／未接入'] for x in items],height=70)
sheet('08来源与实现边界',['来源','位置'],[25,140],source_paths,height=48,imported=True)
sheet('09对照与审阅重点',['新物品','现有对照','设计取舍及审阅重点'],[23,66,105],[
    ['御灵剑','赤纹剑：8伤/5.5秒/耗体2，命中灼烧1，2格','御灵剑10伤/5.5秒/耗灵2，不附状态。提高无条件本体，改变资源结构；+2为14伤/5秒，只能与灼锋剑基础及有灼烧两档共同比较。'],
    ['镇岳重锤','震骨锤：16伤/9秒/耗体4，命中重伤2，2格','新锤30伤/10秒/耗体6，4格无状态。总量较高但每格基础伤害率较低；没有同尺寸良品锤，44伤的二次值尚不能声称真实跨品验证。'],
    ['引灵法衣','细布衣：7上限/4回甲/6秒/0费用，2格','新衣8上限/6回甲/6秒/耗灵1。每轮更多回甲，以灵力与炼气门槛交换；不能仅按回甲量认为免费替代。'],
    ['灼锋剑','赤纹剑：8伤/5.5秒/耗体2并施加灼烧1','新剑12伤、已有灼烧时本体+25%，另耗灵1；自身不制造灼烧，需阵盘来源维持。'],
    ['三叠枪','雷纹枪：19伤/9.5秒/耗体4，命中雷印2','新枪22伤/8.5秒/耗体4耗灵1；第三次+50%，满三次平均每次25.67基础伤害（未计结算取整）。没有雷印产层，也不多结算命中。'],
    ['倚阵弓','桑木弓：12伤/7秒/耗体3，2格','新弓15伤、邻两法器时18伤，同CD且另耗灵1。邻器占格成本不能忽略；不靠功法书上阵。'],
    ['磐息甲','札甲：9上限/4回甲/8.5秒，2格','新甲24上限/8回甲/8秒，低于25%护甲时回12，占4格。机制只在发动时读取统一池，不提供回满或护盾。'],
    ['节息佩','行气珠：9体力/7.5秒/免费，最多至2/3上限','新佩16体力/8秒，要求体力<35%，并耗灵1。应急恢复更高，但条件、费用与空等共同限制实际收益。'],
    ['承露瓶','回春佩：7气血/7.5秒/耗灵1，占1格','新瓶占2格，0/1/2邻木器时回6/10/14，8秒耗灵1。最高单格恢复率仍略低于回春佩，优势在灵力效率；不能只看14大于7。'],
    ['行云护腿／藏灵佩／明目镜','已有被动容量或状态来源，但无相同定位的正式良品标杆','护腿只强化护甲；两件静态法器提出独立强化梯度，同名收益只取最高。其高一品对照仍属未来资产，不能用本次数值反推全局新规则。'],
    ['良品强化全体','正式上品目录尚无本批对应物品','两次强化数值已完整给出，是待审预算，未声称满足真实上品对标。新增9良品也不足以替全部73凡品提供同器型/同节奏对照。'],
    ['两件下品工具','目前没有绑定新工具的正式事件选项','本次给定工具用途、费用、数量、尺寸、购买和库存；绑定事件0个。确认物品设计后仍须安排具体投放场景，避免购买后无处使用。'],
],height=91)
sheet('10类型与材质',['名称','品级','器型','攻击类型','防御类型','法器类型','主材质','主辅材质说明','元素','强化用料依据'],
      [16,8,14,12,12,12,12,54,10,62],
      [[x['name'],x['quality'],x['subtype'],x['damage_type'],x['armor_type'],x['artifact_type'],x['material_type'],
        x['material_detail'],x['element'],x['material_recipe_basis']] for x in items if x['category']!='工具'],
      note='15件装备分类补齐，仍为待审设计。攻击／防御类型与材质、元素分开；回棘盾反击为无属性钝击。',height=64)
wb.close()

# Structured validation, including formula cached values and external references.
current=json.loads((ROOT/'data/maps/inventory_items.json').read_text(encoding='utf-8-sig'))
sdk=json.loads(Path(source_paths[-1][1]).read_text(encoding='utf-8-sig'))['items']
names=[x['name'] for x in items]
assert len(items)==17 and len(set(names))==17
assert Counter(x['quality'] for x in items)=={'凡品':6,'良品':9,'下品':2}
assert not set(names)&{x['name'] for x in current}
assert not set(names)&{x['name'] for x in sdk}
assert not {x['proposed_id'] for x in items}&{x['id'] for x in current}
assert sum(len(x['stages']) for x in items)==47
known_materials={x['name'] for x in json.loads((ROOT/'data/maps/minerals.json').read_text(encoding='utf-8-sig'))}|{x['name'] for x in json.loads((ROOT/'data/maps/enhancement_materials.json').read_text(encoding='utf-8-sig'))}
for x in items:
    assert x['size'][0]>0 and x['size'][1]>0
    if x['category'] != '工具':
        assert x['material_type'] in {'金属','石质','布质','皮质','玉质','木质','陶瓷'}
        assert x['material_detail'] and x['material_recipe_basis']
    if x['category'] == '武器':
        assert x['damage_type'] in {'斩击','穿刺','钝击','法术型'}
    if x['category'] == '防具':
        assert x['armor_type'] in {'轻甲','重甲','灵甲'}
    if x['category'] == '法器':
        assert x['artifact_role'] in {'attack','recovery','defense','utility'}
    assert all(n in known_materials and v>0 for n,v in x['materials'])
    assert x['spirit_cost']==0 if x['quality']=='下品' else True
    for st in x['stages']:
        assert all(st[k]>=0 for k in ['damage','armor_capacity','recovery','cooldown','stat_value'])
        assert st['cooldown']==round(x['stages'][0]['cooldown']-[0,.2,.5][st['level']],1) if x['stages'][0]['cooldown'] else st['cooldown']==0
ws_check=openpyxl.load_workbook(OUT/(STEM+'.xlsx'),data_only=True)
form_check=openpyxl.load_workbook(OUT/(STEM+'.xlsx'),data_only=False)
formula_count=0
for s in form_check:
    for row in s:
        for c in row:
            if c.data_type=='f':
                formula_count+=1
                cached=ws_check[s.title][c.coordinate].value
                assert cached is not None and not (isinstance(cached,str) and cached.startswith('#'))
assert formula_count==71,formula_count

# Render each worksheet's opening rows from the same values/widths for legibility review.
# This is a data preview, not a screenshot of an Excel/LibreOffice rendering engine.
font=ImageFont.truetype('C:/Windows/Fonts/msyh.ttc',18)
small=ImageFont.truetype('C:/Windows/Fonts/msyh.ttc',15)
bold=ImageFont.truetype('C:/Windows/Fonts/msyhbd.ttc',23)
def wrap_px(text,width,f):
    lines=[];line=''
    for ch in str(text):
        if ch=='\n':lines.append(line);line='';continue
        if f.getlength(line+ch)>width and line:lines.append(line);line=ch
        else:line+=ch
    lines.append(line)
    return lines
for name,heads,widths,rows,height in preview_tables:
    total=sum(widths);w=1900
    cols=[int((w-40)*z/total) for z in widths]
    count=len(rows) if name in ('01未强化总览','10类型与材质') else min(4,len(rows))
    rendered=[]
    for values in rows[:count]:
        lines=[wrap_px(round(v,3) if isinstance(v,float) else v,c-14,small) for v,c in zip(values,cols)]
        rendered.append((lines,max(len(z) for z in lines)*23+16))
    head_lines=[wrap_px(h,c-14,small) for h,c in zip(heads,cols)]
    hh=max(len(z) for z in head_lines)*23+16
    H=125+hh+sum(h for _,h in rendered)
    im=Image.new('RGB',(w,H),'#F5F7F9');d=ImageDraw.Draw(im)
    d.rectangle((0,0,w,72),fill='#253E50');d.text((20,19),name+'｜物品扩充审阅稿',font=bold,fill='white')
    d.text((20,85),'待审阅，未接入游戏 · 数据预览（非 Excel 排版截图）',font=small,fill='#9A5714')
    y=120;xpos=20
    for lines,cw in zip(head_lines,cols):
        d.rectangle((xpos,y,xpos+cw,y+hh),fill='#446579')
        for n,line in enumerate(lines):d.text((xpos+7,y+7+n*23),line,font=small,fill='white')
        xpos+=cw
    y+=hh
    for i,(lines,rh) in enumerate(rendered):
        xpos=20;d.rectangle((20,y,w-20,y+rh),fill='white' if i%2==0 else '#EAF0F4')
        for ls,cw in zip(lines,cols):
            for n,line in enumerate(ls):d.text((xpos+7,y+7+n*23),line,font=small,fill='#1756A0')
            xpos+=cw
        y+=rh
    im.save(PREVIEW/(name+'.png'))

report=dict(status='passed',items=17,stages=47,quality_counts=dict(Counter(x['quality'] for x in items)),
            sdk_catalog_count=len(sdk),project_catalog_count=len(current),exact_name_collisions=[],
            formula_count=formula_count,sheets=len(ws_check.sheetnames),
            validation=['结构与非负数','名称和草案ID避重','CD阶梯','材料名称','价格与量级公式缓存','尺寸与零灵力下品','15件分类及材质完整','13件当前对照数值一致'],
            not_done=['游戏实现','战斗模拟或实战平衡','原生Excel/LibreOffice排版渲染','绘图','存档修改'])
(PREVIEW/'validation.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
print(json.dumps(report,ensure_ascii=False))
print(str(OUT/(STEM+'.xlsx')))
