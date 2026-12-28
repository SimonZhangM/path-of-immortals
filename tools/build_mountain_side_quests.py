"""Compile the approved chapter dialogue into the three local quest definitions.

Run only when revising these quests; prose remains the dialogue source.
"""
from pathlib import Path
import copy
import json
import re
from PIL import Image

from content_build import batch, options

if __name__ == '__main__':
    cli = options()

ROOT = Path(__file__).resolve().parents[1]
def read(name):
    return json.loads(batch.read_text(ROOT / name, encoding='utf-8'))
def write(name, obj):
    batch.stage(ROOT / name, json.dumps(obj, ensure_ascii=False, indent=2)+'\n', encoding='utf-8')

text = batch.read_text(ROOT/'docs/序章任务/08_序章支线合集.md', encoding='utf-8')
parts = [text.split('\n## '+name+'\n', 1)[1].split('\n## ', 1)[0]
         for name in ('山门外的包袱', '借来的仙名', '潮痕旧记')]
base = read('data/quests/fishing_net.json')
speakers = copy.deepcopy(base['speakers'])
speakers.update(read('data/dialogues/common_speakers.json'))
speakers.update(read('data/quests/qinglan_departure.json')['speakers'])
ids = {'主角':'base.map_player.chen_yu','旁白':'base.narrator','许长海':'base.npc.xuchanghai','谢云舒':'base.npc.xieyunshu'}
for name, slug in [('杜守安','dushouan'),('杜明川','dumingchuan'),('陆行远','luxingyuan'),('引路人','yinluren'),('顾承岳','guchengyue')]:
    path = f'assets/ui-portrait-npc-{slug}.webp'
    w,h = Image.open(ROOT/path).size
    ids[name] = 'base.npc.'+slug
    speakers[ids[name]] = {'name':name,'portrait':'res://'+path,'portrait_region':[0,0,w,h], 'portrait_frame':'res://assets/UI-portrait-'+('xiuxianzhe' if name=='顾承岳' else 'putongren')+'.webp'}
# Use the same established cultivator rim as Xie, regardless of asset spelling.
speakers[ids['顾承岳']]['portrait_frame'] = speakers[ids['谢云舒']].get('portrait_frame','res://assets/UI-portrait-putongren.webp')
ids['青年'] = 'base.npc.luxingyuan.unknown'
speakers[ids['青年']] = dict(speakers[ids['陆行远']], name='青年')

def location(area,n):
    return {'map_id':'base.map.quyu.'+area,'point_id':f'base.map.quyu.{area}.point.n{n:02}'}
def section(part, title):
    return part.split('\n### '+title+'\n', 1)[1].split('\n### ', 1)[0]

def lines(raw, female=None, offset=0):
    # The anthology puts the female alternative immediately after its male line.
    rows = []
    previous = None
    for name, body in re.findall(r'^\*\*([^*]+)\*\*[^\S\n]+(.+)$', raw, re.M):
        line = re.sub(r'^(（.*?）)?「(.*)」$', r'\1\2', body)
        line = line.replace('〔主角姓名〕', '{player.full_name}').replace('『','「').replace('』','」')
        if name == '女主':
            assert female is not None and previous == '男主'
            index = str(offset + len(rows) - 1)
            assert index not in female
            female[index] = line
        else:
            assert previous != '男主', '男主对白后缺少女主版本'
            rows.append((ids['主角' if name == '男主' else name], line))
        previous = name
    assert rows and previous != '男主'
    return rows

def scene(raw,place,requires,goal,image=None,*,female=None):
    rows=lines(raw,female)
    out={'location':place,'requires':requires,'objective':goal,'lines':[x[1] for x in rows],'line_speakers':[x[0] for x in rows]}
    if image:out['illustration']={'image':f'res://assets/map-event-z{image}.webp'}
    return out
def transfer(s,kind,needle=None,amount=1):
    index=next((i for i,t in enumerate(s['lines']) if needle in t),None) if needle else len(s['lines'])-1
    assert index is not None
    s['transfer']={'line':index,'kind':kind,'quantity':amount}

q6='quest.prologue.shanmenwaidebaofu';q7='quest.prologue.jielaidexianming';q8='quest.prologue.chaohenjiuji'
town=location('qingshizhen',6);dock=location('qinglanshandao',25);alley=location('qingshizhen',34);outpost=location('qingshizhen',1);snack=location('qingshizhen',9);xu=location('baishacun',14)
quests={}
for qid,title,summary,accepted,gate,slug in [
 (q6,'山门外的包袱','杜伯托你去山下码头打听明川的近况。','青石镇·北街路旁','mountain','shanmenwaidebaofu'),
 (q7,'借来的仙名','巷里有人收钱，说能替人引荐入宗。','青石镇·集市巷口','token','jielaidexianming'),
 (q8,'潮痕旧记','记下青岚海岸的旧刻痕，听许伯讲它们指向的道路。','青岚山道·东海栈桥','none','chaohenjiuji')]:
    quests[qid]={'title':title,'summary':summary,'accepted_location':accepted,'gate':gate,'scenes':{},'people':[], 'rewards':[],'image':f'res://assets/UI-task-mid-zhi-{slug}.webp','detail_image':f'res://assets/UI-task-right-zhi-{slug}.webp'}

quests[q6].update(report_summary='明川在码头做工，还想再考。', parcel_summary='杜伯托你给明川捎去衣物和干粮。',
                  completed_summary='明川收下了包袱，答应忙完就回家。')
quests[q7].update(snacks_summary='引路人退了钱就走了。你和云舒正要往回走。',
                  completed_summary='行远拿回了钱，引路人却匆匆走了。')
quests[q8]['completed_summary']='青岚海岸的三处刻痕已编成首卷。'
quests[q6]['legacy_accepted_locations']=['青石镇·水井边']
s=quests[q6]['scenes']
for key,title,loc,req,goal,img in [('intro','第一段 镇里托问',town,[],'向杜守安问明托付',None),('meet','第二段 码头上的年轻人',dock,['intro'],'到码头寻找杜明川','6-2'),('parcel','第三段 父亲准备的包袱',town,['meet'],'回镇把明川的近况告诉杜伯','6-3'),('deliver','第四段 把叮嘱带到',dock,['parcel'],'把包袱和叮嘱交给杜明川','6-4')]:
    s[key]=scene(section(parts[0],title),loc,req,goal,img)
transfer(s['parcel'],'grant_item');transfer(s['deliver'],'take_item',s['deliver']['lines'][0])
s['after']=scene(section(parts[0],'回访 那双鞋'),town,['deliver'],'')
s['after']['optional']=True
for father_key in ['intro','parcel','after']:
    s[father_key]['legacy_locations']=[location('qingshizhen',n) for n in (10,8)]
quests[q6]['final']='deliver'
quests[q6]['item_id']='base.map_item.family_parcel'
quests[q6]['item_reward']={'id':'base.map_reward.shanmenwaidebaofu.parcel','item_id':'base.map_item.family_parcel','quantity':1}
quests[q6]['completion_reward']={'id':'base.map_reward.shanmenwaidebaofu.thanks','item_id':'base.currency.spirit_stones','quantity':6}
quests[q6]['rewards']=copy.deepcopy(base['rewards']);quests[q6]['rewards'][0]['quantity']=6
# Existing completed saves can collect the newly authored thanks without repeating delivery.
s['reward_claim']={'location':dock,'requires':['deliver'],'completion_receipt':True,'objective':'向杜明川收下谢礼','lines':s['deliver']['lines'][-2:],'line_speakers':s['deliver']['line_speakers'][-2:],'illustration':copy.deepcopy(s['deliver']['illustration'])}

s=quests[q7]['scenes']
snack_female = {}
for key,title,loc,req,goal,img in [('intro','第一段 巷口听见的话',alley,[],'询问巷中的入宗交易','7-1'),('help','第二段 请云舒一起看看',outpost,['intro'],'到驻点请谢云舒帮忙','7-2'),('confront','第三段 没问出的名字',alley,['help'],'和云舒回巷里问个明白','7-3'),('snacks','第四段 这顿你请',snack,['confront'],'和云舒到集市摊前走走','7-4')]:
    raw=section(parts[1],title)
    if key=='snacks':
        intro, choices = raw.split('**够付一块灵石**')
        paid, choices = choices.split('**身上没有灵石 · 按钮显示「……」**')
        sponsored, shared = choices.split('**两路接回 · 尝一口桂花酥**')
        raw = intro + paid + shared
    s[key]=scene(raw,loc,req,goal,img,female=snack_female if key=='snacks' else None)
for key, old_point in [('intro',9),('confront',9),('snacks',13)]:
    s[key]['legacy_locations']=[location('qingshizhen',old_point)]
transfer(s['confront'],'grant_coins','这些是我的一点心意')
s['confront']['transfer']['quantity']=6
s['confront']['transfer']['allow_deferral']=False
pay_index = next(i for i, t in enumerate(s['snacks']['lines']) if '付过钱，把桂花酥递给云舒' in t)
s['snacks']['transfer']={'line':pay_index-1,'kind':'spend_coins','quantity':1}
assert all(int(index)<pay_index for index in snack_female)
shortfall = list(zip(s['snacks']['line_speakers'][:pay_index], s['snacks']['lines'][:pay_index]))
shortfall += lines(sponsored + shared)
s['snacks']['shortfall_lines']=[t for _,t in shortfall]
s['snacks']['shortfall_speakers']=[speaker for speaker,_ in shortfall]
for lines_key,start_key in [('lines','start_line'),('shortfall_lines','shortfall_start_line')]:
    s['snacks']['illustration'][start_key]=next(i for i,t in enumerate(s['snacks'][lines_key]) if '拆开纸包，挑了一块完整的递过来' in t)
s['snacks']['female_lines'] = snack_female
assert set(s['snacks']['female_lines']) == {'7', '11'}
quests[q7]['final']='snacks'
quests[q7]['rewards']=[{'item_id':'base.currency.spirit_stone','name':'灵石','quantity':6,'icon':'res://assets/item-lingshi.webp'}]
# Use the existing currency reward record (icon/id) rather than creating a currency.
quests[q7]['rewards']=copy.deepcopy(base['rewards']);quests[q7]['rewards'][0]['quantity']=6

s=quests[q8]['scenes']
for key,title,loc,req,goal,img in [('intro','第一段 栈桥旁的旧痕',location('qinglanshandao',26),[],'记录栈桥旁的旧刻痕',None),('explain','第二段 许伯说起旧航路',xu,['intro'],'请许长海辨认旧刻痕','8-2'),('compile','第四段 第一页与后来许多页',xu,['mine','shore'],'与许伯核对三处记录','8-4')]:
    raw=section(parts[2],title)
    if key=='compile':
        original, variants = raw.split('#### 整理首卷 交册')
        opening, _ = original.split('**没有相应的求学回答**')
        raw = original
    s[key]=scene(raw,loc,req,goal,img)
# Older saves without a motive use the original ending. Other paths share the handover.
volume = s['compile']
common = lines(opening + variants.split('**当时说「',1)[0])
volume['variants'] = {}
for motive, reply in read('data/quests/homecoming_story.json')['scenes']['guidance']['replies'].items():
    raw = variants.split('**当时说「'+reply['label']+'」**')[1].split('**当时说「',1)[0]
    female = {}
    branch = common + lines(raw, female, len(common))
    assert female
    volume['variants'][motive] = {'lines': [x[1] for x in branch], 'line_speakers': [x[0] for x in branch], 'female_lines': female}
third=section(parts[2],'第三段 石阶与礁岸')
mine,shore=third.split('**N32 · 潮岸石隙旁**')
s['mine']=scene(mine,location('qinglanshandao',33),['explain'],'记录海岸石矿旁的刻痕','8-3a')
s['shore']=scene(shore,location('qinglanshandao',32),['explain'],'记录潮岸石隙旁的刻痕','8-3b')
quests[q8]['scenes']={k:s[k] for k in ['intro','explain','mine','shore','compile']}
s['intro']['unmet_lines']=s['intro']['lines'][:-1]+['许伯以前常出海，回村时拿给他看看。']
s['intro']['unmet_speakers']=s['intro']['line_speakers'][:]
s['explain']['unmet_lines']=['许伯，我在青岚山道的码头边见到几道刻痕，想请您看看。','拿来吧。在哪块石头上，朝着哪边，还记得吗？','记着。我把旁边的木桩和山路也画下来了。']+s['explain']['lines'][1:]
s['explain']['unmet_speakers']=[ids['主角'],ids['许长海'],ids['主角']]+s['explain']['line_speakers'][1:]
quests[q8]['final']='compile'
quests[q8]['completion_unlock']='base.story.travel.docks_unlocked'
quests[q8]['rewards']=[{'kind':'unlock','name':'乘船资格','quantity':0,'badge_text':'预留','icon':'res://assets/item-qita-rw-shanhailiuhence.webp'}]
quests[q8]['marks']={
 'landing':{'scene':'intro','title':'登岸记','shape':'舟弧上接向山折线','meaning':'由码头登岸转入山路。','route':['n26','n25','n23','n21','n22'],'environment':'栈桥石面、系船木桩、朝山折线','source':'许长海的近海行船经验；实地记录朝向与连路'},
 'tide':{'scene':'mine','title':'避潮记','shape':'水波上横，侧接阶状短线','meaning':'涨潮风浪时离开低岸，循阶上高路。','route':['n33','n30','n29','n27','n20'],'environment':'低岸水波朝向与上行石阶','source':'实地核对；许长海整理首卷时辨认'},
 'return':{'scene':'shore','title':'归泊记','shape':'舟形回钩与海侧两道短截纹','meaning':'断礁不是回泊捷径，应沿石阶返回码头。','route':['n32','n25','n26'],'environment':'海侧断礁与陆侧上岸石阶','source':'实地核对；许长海整理首卷时辨认'}}
route_names={'n26':'东海栈桥','n25':'码头石坪','n23':'东岭海岔','n21':'门前石阶','n22':'青岚山门','n33':'海岸石矿旁','n30':'海岸石矿','n29':'海崖石阶','n27':'南崖岔口','n20':'山门下岔','n32':'潮岸石隙旁'}
for record in quests[q8]['marks'].values():
    record['route_text']=' → '.join(route_names[n] for n in record['route'])
for qid,names in [(q6,['杜守安','杜明川']),(q7,['谢云舒','陆行远','引路人']),(q8,['许长海'])]:
    quests[qid]['people']=[dict(copy.deepcopy(speakers[ids[n]]),id=ids[n]) for n in names]
quests[q8]['record_art']={'notes':'res://assets/item-qita-rw-haiankehentuji.webp','journal':'res://assets/item-qita-rw-shanhailiuhence.webp'}
write('data/quests/mountain_side_stories.json',{'presentation':base['presentation'],'speakers':speakers,'quests':quests})

entries=read('data/ui/task_list.json')
long_id='quest.exploration.shanhailiuhen'
# Preserve other quests and the established display order when regenerating.
def set_entry(entry):
    for index, current in enumerate(entries['display_entries']):
        if current['id'] == entry['id']:
            entries['display_entries'][index] = entry
            return
    entries['display_entries'].append(entry)

for qid,q in quests.items():
    set_entry({'id':qid,'category':'side','title':q['title'],'summary':q['summary'],'image':q['image'],'detail_image':q['detail_image'],'stage_id':'active','introductions':{'active':q['summary'],'completed':{'shanmenwaidebaofu':'包袱与叮嘱已经带到。明川答应交代好码头的活，就尽快回家。','jielaidexianming':'行远拿回了钱，留下茶钱道谢。你和云舒分吃了桂花酥。引路人背后是否另有其人，一时还说不准。','chaohenjiuji':'登岸、避潮、归泊三处记录已编成首卷。新发现的刻痕，往后再记进《山海留痕》。乘船资格已记下，乘船出行将在后续版本开放。'}[qid.split('.')[-1]]},'accepted_at':None,'updated_at':None,'accepted_location':''})
set_entry({'id':long_id,'category':'side','title':'山海留痕','summary':'走遍苍澜界，记下各地刻痕的含义与它们指向的道路。','image':quests[q8]['image'],'detail_image':quests[q8]['detail_image'],'stage_id':'ongoing','introductions':{'ongoing':''},'accepted_at':None,'updated_at':None,'accepted_location':''})
write('data/ui/task_list.json',entries)
items=read('data/maps/inventory_items.json')
if not any(x['id']=='base.map_item.family_parcel' for x in items):
    item=copy.deepcopy(next(x for x in items if x['id']=='base.map_item.toolkit'))
    item.update(id='base.map_item.family_parcel',name='家中的包袱',icon='res://assets/item-qita-rw-jiazhongbaofu.webp',description='杜守安托你交给杜明川的布包，装着夹衣、布鞋与干粮。请连同家人的叮嘱一起带到青岚山道码头。',flavor_description='不必穿着宗门的衣服，才能进自家的门。')
    items.append(item)
    write('data/maps/inventory_items.json',items)
print(f'Compiled 3 quests, {sum(len(q["scenes"]) for q in quests.values())} scenes, 1 ongoing journal and parcel inventory record.')

if __name__ == '__main__':
    batch.finish(cli)
