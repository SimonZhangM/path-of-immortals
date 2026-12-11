"""Compile the approved character outings; preserve the supplied WebP bytes."""
from pathlib import Path
import copy
import hashlib
import json
import re
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]

def read(path):
    return json.loads((ROOT / path).read_text(encoding='utf-8'))

def write(path, value):
    (ROOT / path).write_text(json.dumps(value, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')

IDS = {'主角': 'base.map_player.chen_yu', '苏清禾': 'base.npc.suqinghe',
       '谢云舒': 'base.npc.xieyunshu', '顾承岳': 'base.npc.guchengyue'}
base = read('data/quests/mountain_side_stories.json')
speakers = copy.deepcopy(base['speakers'])
speakers.update(read('data/quests/qinglan_departure.json')['speakers'])

def scene(raw, node, requires, goal, image):
    rows = re.findall(r'^\*\*([^*：]+)：\*\*(.+)$', raw, re.M)
    rows = [(IDS[name], line.strip().removeprefix('“').removesuffix('”')) for name, line in rows if name in IDS]
    return {'location': {'map_id': 'base.map.quyu.qingshizhen', 'point_id': f'base.map.quyu.qingshizhen.point.n{node:02}'},
            'requires': requires, 'objective': goal, 'lines': [t for _, t in rows],
            'line_speakers': [s for s, _ in rows], 'illustration': {'image': f'res://assets/map-event-{image}.webp'}}

def variant(entry, changes):
    result = {'lines': entry['lines'].copy(), 'line_speakers': entry['line_speakers'].copy()}
    for index, (speaker, text) in changes.items():
        result['lines'][index] = text
        result['line_speakers'][index] = IDS[speaker]
    return result

quests = {}
for slug, title, who, gate, source, image_prefix, nodes, keys, goals in [
    ('banriqingxian', '半日清闲', '苏清禾', 'town_farewells', 'suqinghe', 'z9', [32,11,39,32], ['invite','tree','river','return'], ['与清禾约好出游','陪清禾到古树下坐坐','与清禾去医馆旁的河边','陪清禾回医馆']),
    ('gushujiyuan', '古树寄愿', '谢云舒', 'river_closing', 'xieyunshu', 'z10', [1,11,11,1], ['invite','tree','wish','return'], ['与云舒约好出游','带云舒去古树下看看','陪云舒挂好祈愿符','陪云舒回到驻点'])]:
    doc = (ROOT / f'docs/npcs/{source}-dialogue-design.md').read_text(encoding='utf-8')
    body = doc.split('### 6 任务过程与对白',1)[1].split('### 7 任务奖励',1)[0]
    parts = re.split(r'\n#### ', body)[1:]
    q = {'category': 'character', 'title': title, 'summary': re.search(r'### 2 任务提要\s+> (.+)',doc).group(1),
         'accepted_location': '青石镇·'+('医馆' if source=='suqinghe' else '宗门驻点'),
         'gate': gate, 'scenes': {}, 'final': 'return', 'people': [{'name': who,'portrait': speakers[IDS[who]]['portrait']}],
         'rewards': [], 'image': f'res://assets/UI-task-mid-zhi-{slug}.webp', 'detail_image': f'res://assets/UI-task-right-zhi-{slug}.webp'}
    previous = []
    for i,(raw,node,key,goal) in enumerate(zip(parts,nodes,keys,goals),1):
        if source=='suqinghe' and key=='invite': raw = raw.split('【剧情图｜半日清闲-01',1)[1]
        if source=='suqinghe' and key=='river':
            a,b = raw.split('> 【切换剧情图',1)
            q['scenes'][key] = scene(a,node,previous,goal,'z9-3a')
            q['scenes'][key]['continues_to'] = 'skipping'
            q['scenes']['skipping'] = scene(b,node,[key],'和清禾打水漂，歇脚后回馆','z9-3b')
            for river_key in ['river','skipping']:
                q['scenes'][river_key]['legacy_locations']=[{'map_id':'base.map.quyu.qingshizhen','point_id':'base.map.quyu.qingshizhen.point.n06'}]
            previous = ['skipping']
            continue
        q['scenes'][key] = scene(raw,node,previous,goal,f'{image_prefix}-{i}')
        previous = [key]
    inv = q['scenes']['invite']
    inv['choice_line'] = next(i for i,t in enumerate(inv['lines']) if ('陪我走一会儿' if source=='suqinghe' else '现在？') in t)
    inv['choice_accept'] = '好，陪你走走' if source=='suqinghe' else '现在就去看看'
    inv['choice_defer'] = '晚些再来'
    inv['defer_speakers'] = [IDS['主角'], IDS[who]]
    if source=='suqinghe':
        inv['defer_lines'] = [
            '我还得去办点事，晚些来找你，好不好？',
            '好呀。那我先把这几包药收好。',
            '（她把案上的药纸拢到手边，见你还站在门口，朝你笑了笑。）',
            '你去忙吧。等哪会儿咱俩都得空，再一起走。',
        ]
        inv['defer_speakers'] += [IDS['主角'],IDS['苏清禾']]
        inv['variants'] = {'returned': variant(inv,{0:('主角','（清禾正要提起药篮，见你进门，又把它放回案上。）'),1:('苏清禾','这次回来，还急着走吗？')})}
        tree = q['scenes']['tree']
        tree['variants'] = {'returned': variant(tree,{5:('苏清禾','在山上住着，还习惯吗？'),6:('主角','还在慢慢熟悉。看见别人御剑，一下就飞过去，忍不住多看两眼。'),7:('苏清禾','这么说，你也想学？'),8:('主角','嗯。会飞了，回来就方便了。')})}
        tree['variants']['gate_visit'] = variant(tree, {
            5: ('苏清禾', '这一趟走到山门，有没有哪样本事，让你特别想学？'),
            6: ('主角', '御剑。爬石阶的时候我就想，要是能飞，这条山路得近多少。'),
            7: ('苏清禾', '等你学会了，头一趟想飞去哪儿？'),
            8: ('主角', '回镇上啊。往后想回来看看你们，也方便些。'),
        })
        q['returned_summary'] = '难得相聚，陪清禾在镇里过一个不用赶路的午后。'
        q['completed_text'] = '古树下说过的话，河边溅起的水花，还有几场没能赢下的水漂，都留在了这个午后。送清禾回到医馆，你们又约好了下一次散步。'
    else:
        inv['defer_lines'] = ['我还有点事，晚些来找你。', '好呀，等你忙完再来叫我。我先看着柜台。']
        inv['variants'] = {
            'unmet': variant(inv,{0:('谢云舒','你是在叶掌柜铺里帮忙的吧？'),1:('主角','是。我叫{player.full_name}。'),2:('谢云舒','原来就是你呀。我叫谢云舒，跟顾师兄在这里当值。')}),
            'late': variant(inv, {
                1: ('谢云舒', '上回只顾着说入宗的事，还没好好跟你聊聊。'),
                2: ('主角', '这会儿不忙？'),
                3: ('谢云舒', '不忙。沈师兄那边传回消息，伤也在慢慢养了。'),
                4: ('主角', '那就好。'),
                5: ('谢云舒', '顾师兄前阵子去看过他，说他精神好多了。'),
                6: ('谢云舒', '方才我还想出去一趟呢，偏有客人进来。'),
                7: ('主角', '急着办什么？我能帮你跑一趟。'),
                8: ('谢云舒', '这个得我自己去。光听人讲，总觉得差了点。'),
                9: ('主角', '正巧我有空。是哪儿？'),
                11: ('主角', '街上那棵古树？'),
                12: ('谢云舒', '对。你平时常从那边过吗？'),
            }),
        }
        inv['facts_after'] = {'2':['base.story.xieyunshu.name_known','base.story.qinglanchujie.xie_introduced'], '9':['base.story.xieyunshu.rescue_discussed']}
        q['scenes']['tree']['continues_to'] = 'wish'
        q['completed_text'] = '古树的灵力仍有未明之处，枝间却多了一张云舒亲手系好的祈愿符。她说，等哪一桩心愿成了，再告诉你。'
    quests['quest.character.'+slug] = q

write('data/quests/character_outings.json', {'speakers': speakers, 'quests': quests})
panel = read('data/ui/task_list.json')
for qid, q in quests.items():
    entry = {k: q[k] for k in ['category','title','summary','image','detail_image']}
    entry.update(id=qid,stage_id='active',introductions={'active':q['summary'],'completed':q['completed_text']},accepted_at=None,updated_at=None,accepted_location='')
    panel['display_entries'] = [e for e in panel['display_entries'] if e['id']!=qid]
    panel['display_entries'].append(entry)
write('data/ui/task_list.json',panel)

assets = sorted({p.removeprefix('res://') for q in quests.values() for p in [q['image'],q['detail_image']]+[s['illustration']['image'] for s in q['scenes'].values()]})
records = []
for path in assets:
    f = ROOT/path
    with Image.open(f) as im:
        records.append({'path':path,'size':list(im.size),'sha256':hashlib.sha256(f.read_bytes()).hexdigest()})
    imp = Path(str(f)+'.import')
    if imp.exists(): imp.write_text(imp.read_text(encoding='utf-8').replace('mipmaps/generate=false','mipmaps/generate=true'),encoding='utf-8')
write('docs/sources/character-outings-assets-20261129.json',records)
print('Compiled', len(quests),'character quests;',len(assets),'unchanged WebP assets')
