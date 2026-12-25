"""Compile the approved Tang Yinghe prose into the existing NPC dialogue schema."""
from pathlib import Path
import json
import re
from copy import deepcopy
from PIL import Image

from content_build import batch, options
from content_dialogue import dialogue_rows

if __name__ == '__main__':
    cli = options()

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'docs/npcs/tangyinghe-dialogue-design.md'
PREFIX = 'base.dialogue.tangyinghe.'
FACT = 'base.story.tangyinghe.'


def build():
    text = batch.read_text(SOURCE, encoding='utf-8')
    sections = dict(re.findall(r'^### ([^\n]+)\n(.*?)(?=^###? |\Z)', text, re.M | re.S))

    def lines(title):
        result = []
        for speaker, body in dialogue_rows(sections[title], {"主角", "唐映禾"}):
            body = body.strip()
            if body.startswith('“') and body.endswith('”'):
                body = body[1:-1]
            result.append({'speaker': 'player' if speaker == '主角' else 'npc', 'text': body})
        assert result, title
        return result

    segments = {PREFIX + 'welcome': {'topic': 'welcome', 'label': '初次相识',
                                    'lines': lines('首次相识'), 'set_facts': [FACT + 'name_known']}}
    topic_specs = [('shop', '商铺里的事', '商铺'), ('life', '刚入门那阵', '入门'), ('chat', '灵兽与画册', '画册')]
    topics = []
    for topic, label, heading in topic_specs:
        ids = []
        for index in [1, 2]:
            title = next(t for t in sections if t.startswith(f'{heading}{index:02}｜'))
            sid = PREFIX + f'{topic}.{index:02}'
            ids.append(sid)
            segments[sid] = {'topic': topic, 'label': title.split('｜')[1], 'lines': lines(title)}
        topics.append({'id': topic, 'label': label, 'initial': ids, 'story': [], 'revisits': []})
    segments[PREFIX + 'life.01']['set_facts'] = [FACT + 'knows_arrival']
    arrival = segments[PREFIX + 'life.01']
    arrival['variants'] = []
    for vid, minimum, maximum, player_text, npc_text in [
        ('arrival_this_year', 0, 0, '我今年才来的。', '哦，那我入门比你早两年。'),
        ('arrival_last_year', 1, 1, '我是去年入门的。', '哦，那我入门比你早两年。'),
        ('arrival_earlier', 2, None, '我是在{player.enrollment_year}入门的。', '哦，那我入门比你早两年。'),
        ('arrival_unknown', None, None, '我是在沈砚舟师兄引荐之后入门的。', '原来是沈师兄引荐的。论入门先后，你还得叫我一声师姐呢。'),
    ]:
        variant = {'id': vid, 'lines': deepcopy(arrival['lines'])}
        variant['lines'][2]['text'], variant['lines'][3]['text'] = player_text, npc_text
        if minimum is not None:
            variant['requires_calendar_years_since'] = {'milestone': 'base.story.qinglan.joined', 'min': minimum}
            if maximum is not None:
                variant['requires_calendar_years_since']['max'] = maximum
        arrival['variants'].append(variant)
    topics[2].update(revisit_interval_days=90, revisit_batch_size=2)
    prerequisites = {
        1: ['chat.02'], 2: ['life.02'], 3: ['chat.02'],
        4: ['shop.02', 'chat.02'], 5: ['chat.02'], 6: ['shop.02', 'life.02', 'chat.02'],
    }
    for index in range(1, 7):
        title = next(t for t in sections if t.startswith(f'回访{index:02}｜'))
        sid = PREFIX + f'visit.{index:02}'
        segments[sid] = {'topic': 'chat', 'label': title.split('｜')[1], 'lines': lines(title),
                         'requires_done': [PREFIX + s for s in prerequisites[index]]}
        topics[2]['revisits'].append(sid)
    greeting_texts = re.findall(r'^- (?:读完画册0[12]后：)?“(.+?)”$', sections['日常招呼候选'], re.M)
    assert len(greeting_texts) == 6
    greetings = {'low_ratio': 0.5, 'close_interval': 0, 'ordinary': [], 'close': [], 'phases': [], 'entries': {}}
    for index, body in enumerate(greeting_texts, 1):
        sid = PREFIX + f'greeting.daily.{index:02}'
        if index == 6:
            sid = PREFIX + 'greeting.daily.03_drawing'
        greetings['ordinary'].append(sid)
        greetings['entries'][sid] = {'lines': [{'speaker': 'npc', 'text': body}]}
        if index == 3:
            greetings['entries'][sid]['excludes_done'] = [PREFIX + 'chat.01']
        elif index == 6:
            greetings['entries'][sid]['requires_done'] = [PREFIX + 'chat.01']
        elif index == 5:
            greetings['entries'][sid]['requires_done'] = [PREFIX + 'chat.02']
    image_path = ROOT / 'assets/ui-portrait-npc-tangyinghe.webp'
    with Image.open(image_path) as portrait:
        width, height = portrait.size
    definition = {'id': 'base.npc.tangyinghe', 'name': '唐映禾',
                  'portrait': 'res://assets/' + image_path.name, 'portrait_region': [0, 0, width, height],
                  'portrait_frame': 'res://assets/UI-portrait-putongren.webp', 'welcome': PREFIX + 'welcome',
                  'topics': topics, 'clues': {}, 'segments': segments, 'greetings': greetings}
    target = ROOT / 'data/dialogues/tangyinghe.json'
    batch.stage(target, json.dumps(definition, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f'{len(segments)} segments, {sum(len(s["lines"]) for s in segments.values())} lines; portrait {width}x{height}')


if __name__ == '__main__':
    build()
    batch.finish(cli)
