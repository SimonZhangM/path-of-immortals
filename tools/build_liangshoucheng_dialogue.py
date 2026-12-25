"""Compile the approved cargo steward conversations into the existing NPC library."""
from pathlib import Path
import json
import re
from PIL import Image

from content_build import batch, options
from content_dialogue import dialogue_rows

if __name__ == '__main__':
    cli = options()

ROOT = Path(__file__).resolve().parents[1]
PREFIX = "base.dialogue.liangshoucheng."


def build():
    source = batch.read_text(ROOT / "docs/npcs/liangshoucheng-dialogue-design.md", encoding="utf-8")
    sections = dict(re.findall(r"^#{2,3} ([^\n]+)\n(.*?)(?=^#{2,3} |\Z)", source, re.M | re.S))

    def lines(title):
        result = []
        for speaker, body in dialogue_rows(sections[title], {"主角", "梁守诚"}):
            body = body.strip()
            if body.startswith("“") and body.endswith("”"):
                body = body[1:-1]
            result.append(dict(speaker="player" if speaker == "主角" else "npc", text=body))
        assert result, title
        return result

    segments = {PREFIX + "welcome": dict(topic="welcome", label="初次相识", lines=lines("初次相识"),
                set_facts=["base.story.liangshoucheng.name_known"])}
    topics = []
    for topic, label, heading, count in [("cargo", "货栈事务", "事务", 4),
                                       ("visitors", "山下来客", "来客", 3),
                                       ("chat", "闲聊", "闲聊", 2)]:
        ids = []
        for index in range(1, count + 1):
            title = next(t for t in sections if t.startswith(f"{heading}{index:02}｜"))
            sid = PREFIX + f"{topic}.{index:02}"
            segments[sid] = dict(topic=topic, label=title.split("｜")[1], lines=lines(title))
            if ids:
                segments[sid]["requires_done"] = [ids[-1]]
            ids.append(sid)
        topics.append(dict(id=topic, label=label, fixed_label=True, initial=ids, story=[], revisits=[]))

    greetings = dict(low_ratio=0.5, close_interval=0, ordinary=[], close=[], phases=[], entries={})
    daily = re.findall(r'^- (?:已读「[^」]+」后：)?“([^”]+)”', sections["日常招呼候选"], re.M)
    assert len(daily) == 4
    for index, body in enumerate(daily, 1):
        sid = PREFIX + f"greeting.daily.{index:02}"
        entry = dict(lines=[dict(speaker="npc", text=body)])
        if index == 4:
            entry["requires_done"] = [PREFIX + "visitors.02"]
        greetings["ordinary"].append(sid)
        greetings["entries"][sid] = entry
    portrait = ROOT / "assets/ui-portrait-npc-liangshoucheng.webp"
    with Image.open(portrait) as image:
        width, height = image.size
    definition = dict(id="base.npc.liangshoucheng", name="梁守诚",
                      portrait="res://assets/" + portrait.name, portrait_region=[0, 0, width, height],
                      portrait_frame="res://assets/UI-portrait-putongren.webp", welcome=PREFIX + "welcome",
                      topics=topics, segments=segments, clues={}, greetings=greetings)
    batch.stage(ROOT / "data/dialogues/liangshoucheng.json",
        json.dumps(definition, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    event_path = ROOT / "data/map_events/qinglanzong_chat_n17.json"
    event = json.loads(batch.read_text(event_path, encoding="utf-8"))
    event["dialogue"] = "res://data/dialogues/liangshoucheng.json"
    event["presentation"].pop("topic_placeholders", None)
    event["description"] = "梁守诚 · 货栈管事\n宗门对外采买与售出的货物在此交接，来货清点入库，再分送各处。"
    batch.stage(event_path, json.dumps(event, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"{len(segments)} segments; {sum(len(s['lines']) for s in segments.values())} lines; {len(daily)} greetings")


if __name__ == '__main__':
    build()
    batch.finish(cli)
