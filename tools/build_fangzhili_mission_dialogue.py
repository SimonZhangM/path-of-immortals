"""Compile the approved mission hall conversations into the existing NPC library."""
from pathlib import Path
import json
import re
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
PREFIX = "base.dialogue.fangzhili_mission."


def build():
    source = (ROOT / "docs/npcs/fangzhili-mission-dialogue-design.md").read_text(encoding="utf-8")
    sections = dict(re.findall(r"^#{2,3} ([^\n]+)\n(.*?)(?=^#{2,3} |\Z)", source, re.M | re.S))

    def lines(title):
        result = []
        for speaker, body in re.findall(r"^\*\*(主角|方知礼)：\*\*(.+)$", sections[title], re.M):
            body = body.strip()
            if body.startswith("“") and body.endswith("”"):
                body = body[1:-1]
            result.append(dict(speaker="player" if speaker == "主角" else "npc", text=body))
        assert result, title
        return result

    segments = {PREFIX + "welcome": dict(topic="welcome", label="初次相识", lines=lines("初次相识"),
                set_facts=["base.story.fangzhili_mission.name_known"])}
    topics = []
    for topic, label, heading, count in [("commission", "委托咨询", "咨询", 4),
                                       ("contribution", "宗门贡献", "贡献", 3),
                                       ("chat", "闲聊", "闲聊", 3)]:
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
            entry["requires_done"] = [PREFIX + "chat.03"]
        greetings["ordinary"].append(sid)
        greetings["entries"][sid] = entry
    portrait = ROOT / "assets/ui-portrait-npc-fangzhili.webp"
    with Image.open(portrait) as image:
        width, height = image.size
    definition = dict(id="base.npc.fangzhili_mission", name="方知礼",
                      portrait="res://assets/" + portrait.name, portrait_region=[0, 0, width, height],
                      portrait_frame="res://assets/UI-portrait-putongren.webp", welcome=PREFIX + "welcome",
                      topics=topics, segments=segments, clues={}, greetings=greetings)
    (ROOT / "data/dialogues/fangzhili_mission.json").write_text(
        json.dumps(definition, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    event_path = ROOT / "data/map_events/qinglanzong_chat_n18.json"
    event = json.loads(event_path.read_text(encoding="utf-8"))
    event["dialogue"] = "res://data/dialogues/fangzhili_mission.json"
    event["presentation"].pop("topic_placeholders", None)
    event["presentation"]["conversation_portrait"] = definition["portrait"]
    event_path.write_text(json.dumps(event, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"{len(segments)} segments; {sum(len(s['lines']) for s in segments.values())} lines; {len(daily)} greetings")


if __name__ == "__main__":
    build()
