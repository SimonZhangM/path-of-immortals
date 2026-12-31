"""Compile the approved character outings; preserve the supplied WebP bytes."""
from pathlib import Path
import copy
import json
import re
from PIL import Image

from content_build import batch, options, require
from content_dialogue import dialogue_rows

if __name__ == '__main__':
    cli = options()

ROOT = Path(__file__).resolve().parents[1]

def read(path):
    return json.loads(batch.read_text(ROOT / path, encoding='utf-8'))

def write(path, value):
    batch.stage(ROOT / path, json.dumps(value, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')

IDS = {'主角': 'base.map_player.chen_yu', '苏清禾': 'base.npc.suqinghe',
       '谢云舒': 'base.npc.xieyunshu', '顾承岳': 'base.npc.guchengyue'}
base = read('data/quests/mountain_side_stories.json')
speakers = copy.deepcopy(base['speakers'])
speakers.update(read('data/quests/qinglan_departure.json')['speakers'])

def scene(raw, node, requires, goal, image):
    rows = dialogue_rows(raw, IDS)
    rows = [(IDS[name], line.strip().removeprefix('“').removesuffix('”')) for name, line in rows]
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
    ('banriqingxian', '半日清闲', '苏清禾', 'settled_return', 'suqinghe', 'z9', [32,11,39,32], ['invite','tree','river','return'], ['与清禾约好出游','陪清禾到古树下坐坐','与清禾去医馆旁的河边','陪清禾回医馆']),
    ('gushujiyuan', '古树寄愿', '谢云舒', 'river_closing', 'xieyunshu', 'z10', [1,11,11,1], ['invite','tree','wish','return'], ['与云舒约好出游','带云舒去古树下看看','陪云舒挂好祈愿符','陪云舒回到驻点'])]:
    doc = batch.read_text(ROOT / f'docs/npcs/{source}-dialogue-design.md', encoding='utf-8')
    body = doc.split('### 6 任务过程与对白',1)[1].split('### 7 任务奖励',1)[0]
    parts = re.split(r'\n#### ', body)[1:]
    require(len(parts) == len(keys) == len(nodes) == len(goals), f"{source}: missing or extra outing section")
    for number, part in zip("一二三四", parts, strict=True):
        require(part.startswith("第" + number + "段 "), f"{source}: misplaced outing section {number}")
    q = {'category': 'character', 'title': title, 'summary': re.search(r'### 2 任务提要\s+> (.+)',doc).group(1),
         'accepted_location': '青石镇·'+('医馆' if source=='suqinghe' else '宗门驻点'),
         'gate': gate, 'scenes': {}, 'final': 'return', 'people': [{'name': who,'portrait': speakers[IDS[who]]['portrait']}],
         'rewards': [{'kind': 'experience', 'name': '历练', 'quantity': 20 if source=='suqinghe' else 10}], 'image': f'res://assets/UI-task-mid-zhi-{slug}.webp', 'detail_image': f'res://assets/UI-task-right-zhi-{slug}.webp'}
    previous = []
    for i,(raw,node,key,goal) in enumerate(zip(parts,nodes,keys,goals,strict=True),1):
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
        inv['variants'] = {'returned': variant(inv,{0:('主角','（见你进门，清禾扶着药箱，转过身来。）'),1:('苏清禾','这次回来，还急着走吗？')})}
        cart = copy.deepcopy(inv['variants']['returned'])
        cart['lines'][:2] = [
            '（医馆门外，一辆货车吱呀吱呀地驶过。）', '空车。',
            '（扑哧一笑。）你倒还记得这声儿。🤭', '那车把式还没修呢？',
            '谁知道呢。倒是你，这次回来，还急着走吗？',
        ]
        cart['line_speakers'][:2] = [IDS[n] for n in ('主角','主角','苏清禾','主角','苏清禾')]
        cart['choice_line'] = cart['lines'].index(inv['lines'][inv['choice_line']])
        inv['variants']['empty_cart'] = cart
        tree = q['scenes']['tree']
        tree['variants'] = {'returned': variant(tree,{5:('苏清禾','在山上住着，还习惯吗？'),6:('主角','还在慢慢熟悉。看见别人御剑，一下就飞过去，忍不住多看两眼。'),7:('苏清禾','这么说，你也想学？'),8:('主角','嗯。会飞了，回来就方便了。')})}
        tree['variants']['gate_visit'] = variant(tree, {
            5: ('苏清禾', '这一趟走到山门，有没有哪样本事，让你特别想学？'),
            6: ('主角', '御剑。爬石阶的时候我就想，要是能飞，这条山路得近多少。'),
            7: ('苏清禾', '等你学会了，头一趟想飞去哪儿？'),
            8: ('主角', '回镇上啊。往后想回来看看你们，也方便些。'),
        })
        q['clinic_choice'] = {'prompt': '（先在医馆坐坐，还是接着说出游的事？）', 'visit': '诊治与闲聊', 'resume': '继续邀约'}
        q['completed_summary'] = '树下乘凉，河边打水漂。这个午后，清禾总算得了半日清闲。'
        q['scenes']['skipping']['female_lines'] = {'2': '比就比。我如今也开始修行了，总不能还输给你吧？', '15': '这块又平又圆，不扔多可惜呀。'}
        back = q['scenes']['return']
        back['variants'] = {'joined': variant(back, {6: ('苏清禾', '往后在宗里遇上烦心事，也跟我说说。写信也好，回镇来坐坐也好。🙂'), 8: ('苏清禾', '知道啦。🙂')})}
        q['returned_summary'] = '难得相聚，陪清禾在镇里过一个不用赶路的午后。'
        q['completed_text'] = '古树下说过的话，河边溅起的水花，还有几场没能赢下的水漂，都留在了这个午后。送清禾回到医馆，你们又约好了下一次散步。'
    else:
        inv['defer_lines'] = ['我还有点事，晚些来找你。', '好呀，等你忙完再来叫我。我先看着柜台。']
        inv['variants'] = {
            'unmet': variant(inv,{0:('谢云舒','你跟叶掌柜学过认药吧？'),1:('主角','嗯，我叫{player.full_name}。'),2:('谢云舒','原来就是你呀。我叫谢云舒，跟顾师兄在这里当值。')}),
            'late': variant(inv, {
                1: ('谢云舒', '上回只顾着说入宗的事，还没好好跟你聊聊。'),
                2: ('主角', '这会儿不忙？'),
                3: ('谢云舒', '不忙。对了，顾师兄说，沈师兄的精神头比刚回宗里那会儿好多了。'),
                4: ('主角', '那就好。下回见了他，我可得劝他多歇几天。'),
                5: ('谢云舒', '那你可得多劝两句。哎，我这两日也惦记着一件事。'),
                6: ('谢云舒', '方才我还想出去一趟呢，偏有客人进来。'),
                7: ('主角', '急着办什么？我能帮你跑一趟。'),
                8: ('谢云舒', '这个得我自己去。光听人讲，总觉得差了点。'),
                9: ('主角', '正巧我有空。是哪儿？'),
                11: ('主角', '街上那棵古树？'),
                12: ('谢云舒', '对。你平时常从那边过吗？'),
            }),
        }
        inv['facts_after'] = {'2':['base.story.xieyunshu.name_known','base.story.qinglanchujie.xie_introduced'], '9':['base.story.xieyunshu.rescue_discussed']}
        joined = variant(inv['variants']['late'], {
            1: ('谢云舒', '哟，回来啦？这一趟上山，怎么样？😄'),
            2: ('主角', '当初在这儿问你怎么入宗，如今咱俩真成同门了。你这会儿得空？'),
            3: ('谢云舒', '得空呀，{player.surname}{player.junior_title}。见着沈师兄了吧？他伤好些了吗？'),
            4: ('主角', '见着了。他都能领着我去考核台了。'),
            5: ('谢云舒', '那我就放心了。'),
        })
        joined['facts_after'] = copy.deepcopy(inv['facts_after'])
        joined['facts_after']['2'].append('base.story.xieyunshu.knows_joined')
        inv['variants']['joined'] = joined
        q['counter_choice'] = {'prompt': '（先去柜台看看，还是接着说古树的事？）', 'visit': '进铺办事', 'resume': '继续邀约'}
        q['scenes']['wish']['female_lines'] = {'7': '许了什么愿呀？', '13': '好呀，那我等着听你的好消息。', '15': '我还没想好呢，回头想仔细了再挂。'}
        q['scenes']['tree']['continues_to'] = 'wish'
        q['completed_text'] = '古树的灵力仍有未明之处，枝间却多了一张云舒亲手系好的祈愿符。她说，等哪一桩心愿成了，再告诉你。'
    q['name_wait'] = '先陪清禾走完这趟，送她回医馆' if source=='suqinghe' else '先陪云舒走完这趟，送她回驻点'
    quests['quest.character.'+slug] = q

write('data/quests/character_outings.json', {'speakers': speakers, 'quests': quests})
panel = read('data/ui/task_list.json')
for qid, q in quests.items():
    entry = {k: q[k] for k in ['category','title','summary','image','detail_image']}
    entry.update(id=qid,stage_id='active',introductions={'active':q['summary'],'completed':q['completed_text']},accepted_at=None,updated_at=None,accepted_location='')
    for existing in panel['display_entries']:
        if existing['id'] == qid:
            existing.update(entry)
            break
    else:
        panel['display_entries'].append(entry)
write('data/ui/task_list.json',panel)

assets = sorted({p.removeprefix('res://') for q in quests.values() for p in [q['image'],q['detail_image']]+[s['illustration']['image'] for s in q['scenes'].values()]})
# Art and the dated import manifest are not outputs of a dialogue edit.
for path in assets:
    with Image.open(ROOT/path) as image:
        image.verify()
print('Validated', len(quests), 'character quests and', len(assets), 'illustrations')

if __name__ == '__main__':
    batch.finish(cli)
