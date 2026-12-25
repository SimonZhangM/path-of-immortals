"""Guard persisted line numbers and scene IDs during ordinary text edits."""
import re

from content_build import require


def dialogue_rows(text, allowed):
    """A malformed Markdown line must never silently disappear."""
    for line in text.splitlines():
        if not line.lstrip().startswith("**"):
            continue
        match = re.fullmatch(r"\*\*([^*：]+)：\*\*(.+)", line)
        require(match and match[1] in allowed and match[2].strip(),
                f"Invalid dialogue speaker or formatting: {line[:80]}")
        yield match[1], match[2]


def speakers(lines):
    return [line["speaker"] for line in lines]


def validate_update(path, old, new):
    def check(ok, key):
        require(ok, f"{path.name} {key}: missing content or incompatible saved cursor; review migration")

    if "segments" in old:
        check(old["id"] == new["id"], "npc")
        for key, segment in old["segments"].items():
            current = new["segments"][key]
            check(segment["topic"] == current["topic"], key)
            check(speakers(segment["lines"]) == speakers(current["lines"]), key)
            if "endings" in segment:
                check(segment["replace_tail"] == current.get("replace_tail"), key)
            for group in ("variants", "endings"):
                branches = {v["id"]: v["lines"] for v in current.get(group, [])}
                for branch in segment.get(group, []):
                    check(branch["id"] in branches and speakers(branch["lines"]) == speakers(branches[branch["id"]]), key)
        for key, segment in new["segments"].items():
            for entry in [segment, *segment.get("variants", []), *segment.get("endings", [])]:
                check(entry["lines"] and all(row["text"].strip() for row in entry["lines"]), key)
        before = old.get("greetings", {}).get("ordinary", [])
        check(new.get("greetings", {}).get("ordinary", [])[:len(before)] == before, "greetings")
    for qid, quest in old.get("quests", {}).items():
        updated = new["quests"][qid]
        scenes = updated["scenes"]
        check(updated["final"] == quest["final"] and quest["final"] in scenes, qid)
        for key, previous in quest["scenes"].items():
            scene = scenes[key]
            check(scene.get("continues_to", key) in scenes, key)
            check(scene.get("requires") == previous.get("requires"), key)
            for name in ["choice_line", "female_lines", "facts_after"]:
                if name == "female_lines":
                    check(previous.get(name, {}).keys() <= scene.get(name, {}).keys(), key)
                else:
                    check(previous.get(name) == scene.get(name), key)
            pairs = [(previous, scene)]
            for variant, before in previous.get("variants", {}).items():
                pairs.append((before, scene["variants"][variant]))
            for before, after in pairs:
                for field in before:
                    if field == "lines" or field.endswith("_lines"):
                        if isinstance(before[field], list):
                            check(len(before[field]) == len(after[field]) and all(after[field]), key)
                    if field.endswith("speakers"):
                        check(before[field] == after[field], key)
