extends RefCounted
## Authored purpose for equipment enhancement; independent of combat statistics.

const LABELS := {"attack": "攻击", "recovery": "恢复", "defense": "防护", "utility": "功能"}

static func validation_error(record: Dictionary) -> String:
	if not record.has("artifact_role"): return ""
	if record.get("category", "") != "artifact" or not record.artifact_role is String or not LABELS.has(record.artifact_role):
		return "法器用途须为攻击、恢复、防护或功能。"
	return ""

static func caption(record: Dictionary) -> String:
	if record.get("category", "") != "artifact": return ""
	return str(LABELS.get(record.get("artifact_role", ""), "恢复" if record.get("recovery", false) else ""))

static func append_tag(tags: Array, record: Dictionary) -> void:
	var label := caption(record)
	if not label.is_empty() and label not in tags: tags.append(label)
