"""Compile Cheng Suning's reviewed prose, preserving the authored N02 presentation."""
from pathlib import Path
import json
import re
from PIL import Image

from content_build import batch, options
from content_dialogue import dialogue_rows

if __name__ == '__main__':
    cli = options()

ROOT = Path(__file__).resolve().parents[1]
PREFIX = 'base.dialogue.chengsuning.'
FACT = 'base.story.chengsuning.'


def build():
    text = batch.read_text(ROOT / 'docs/npcs/chengsuning-dialogue-design.md', encoding='utf-8')
    sections = dict(re.findall(r'^#{2,3} ([^\n]+)\n(.*?)(?=^#{2,3} |\Z)', text, re.M | re.S))

    def lines(title):
        rows = []
        for speaker, body in dialogue_rows(sections[title], {"主角", "程素宁"}):
            body = body.strip()
            if body.startswith('“') and body.endswith('”'):
                body = body[1:-1]
            rows.append(dict(speaker='player' if speaker == '主角' else 'npc', text=body))
        assert rows, title
        return rows

    settled = lines('初次相识')
    # Neutral first visit also works before registration and after a long absence.
    neutral = [dict(row) for i, row in enumerate(settled) if i not in (8, 9)]
    neutral[5]['text'] = '我来认认地方，想问问宗里的事。'
    neutral[6]['text'] = '我叫程素宁，照看总院的日常事务。你怎么称呼？'
    settled[5]['text'] = '我已经入门，出来认认地方。'
    segments = {PREFIX + 'welcome': dict(
        topic='welcome', label='初次相识', lines=neutral,
        set_facts=[FACT + 'name_known'],
        variants=[dict(id='settled', requires_flags=['base.story.qinglanchujie.residence_settled'],
                       lines=settled)])}
    topics = []
    for topic, label, heading, count in [
        ('overview', '青岚宗概况', '概况', 3),
        ('peaks', '宗里各峰', '各峰', 4),
        ('chat', '闲聊', '闲聊', 3),
    ]:
        ids = []
        for index in range(1, count + 1):
            title = next(t for t in sections if t.startswith(f'{heading}{index:02}｜'))
            sid = PREFIX + f'{topic}.{index:02}'
            segment = dict(topic=topic, label=title.split('｜')[1], lines=lines(title))
            if ids:
                segment['requires_done'] = [ids[-1]]
            segments[sid] = segment
            ids.append(sid)
        topics.append(dict(id=topic, label=label, fixed_label=True, initial=ids, story=[], revisits=[]))
    segments[PREFIX + 'chat.01']['set_facts'] = [FACT + 'brother_known']

    greetings = dict(low_ratio=0.5, close_interval=0, ordinary=[], close=[], phases=[], entries={})
    daily = [
        '来了？坐吧。想问宗里的事，还是随便聊聊？',
        '今日想听哪一处？我慢慢讲，你不用急着全记住。',
        '把这封院务笺压好……嗯，坐吧，慢慢说。🙂',
        '瞧见你过来，我就知道又有人陪我说话了。进来吧。',
        '来得正好，我也想听听你最近的事。',
        '今日这杯还热着，你可不用替我惦记。',
    ]
    for index, body in enumerate(daily, 1):
        sid = PREFIX + f'greeting.daily.{index:02}'
        entry = dict(lines=[dict(speaker='npc', text=body)])
        if index >= 4:
            entry['requires_done'] = [PREFIX + f'chat.{index - 3:02}']
        greetings['ordinary'].append(sid)
        greetings['entries'][sid] = entry
    # Existing arrival-only greetings provide a subsequent visit without inventing a calendar rule.
    visit_id = PREFIX + 'greeting.visit.01'
    greetings['once'] = [dict(entry=visit_id, requires_done=[PREFIX + 'chat.03'])]
    greetings['entries'][visit_id] = dict(lines=lines('闲聊04｜来看看你'), archive_topic='chat')

    portrait = ROOT / 'assets/ui-portrait-npc-chengsuning.webp'
    with Image.open(portrait) as image:
        width, height = image.size
    definition = dict(id='base.npc.chengsuning', name='程素宁',
                      portrait='res://assets/' + portrait.name, portrait_region=[0, 0, width, height],
                      portrait_frame='res://assets/UI-portrait-putongren.webp', welcome=PREFIX + 'welcome',
                      topics=topics, segments=segments, clues={}, greetings=greetings)
    path = ROOT / 'data/dialogues/chengsuning.json'
    batch.stage(path, json.dumps(definition, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    path = ROOT / 'data/map_events/qinglanzong_chat_n02.json'
    event = json.loads(batch.read_text(path, encoding='utf-8'))
    event['dialogue'] = 'res://data/dialogues/chengsuning.json'
    event['presentation'].pop('topic_placeholders', None)
    batch.stage(path, json.dumps(event, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f'{len(segments)} segments, {sum(len(s["lines"]) for s in segments.values())} base lines; '
          f'{len(daily)} greetings and one return visit; portrait {width}x{height}')


if __name__ == '__main__':
    build()
    batch.finish(cli)
