extends RefCounted
## Permanent recruitment facts. Battle formation and character form are independent.
const JOINED := {"base.character.ali":"base.story.companion.ali.joined"}
const FOX := "base.character.ali"
const HUMAN := "base.story.companion.ali.human"

static func human(narrative: Dictionary) -> bool:
	return narrative.flags.get(HUMAN,false) and joined(narrative,FOX)

# Only the fox follows automatically in this chapter. Recruitment alone does
# not put every future member of the household on the battlefield.
static func battle_members(narrative: Dictionary, configured: Array) -> Array:
	var result := configured.duplicate()
	result.erase(FOX)
	if joined(narrative, FOX) and result.size() < 2:
		result.append(FOX)
	return result

static func joined(narrative: Dictionary, id: String) -> bool:
	return JOINED.has(id) and narrative.flags.get(JOINED[id],false)

static func members(narrative: Dictionary) -> Array[String]:
	var ids: Array[String] = []
	for id: String in JOINED:
		if joined(narrative,id): ids.append(id)
	return ids

# Call on the candidate save so recruitment and the final line commit together.
static func recruit(narrative: Dictionary, id: String) -> void:
	DialogueConditions.apply_facts(narrative,[JOINED[id]])
