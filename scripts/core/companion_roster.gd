extends RefCounted
## Permanent recruitment facts. Battle formation and character form are independent.
const JOINED := {"base.character.ali":"base.story.companion.ali.joined"}
const FOX := "base.character.ali"
const HUMAN := "base.story.companion.ali.human"

# Remember the first transformation even when Ali chooses to travel as a fox.
const TRAVEL_AS_FOX := "base.story.companion.ali.travel_as_fox"

static func transformed(narrative: Dictionary) -> bool:
	return narrative.flags.get(HUMAN,false) and joined(narrative,FOX)

static func human(narrative: Dictionary) -> bool:
	return transformed(narrative) and not narrative.flags.get(TRAVEL_AS_FOX,false)

# A private visit does not change the form Ali chose for the road.
const FOX_AT_DOOR := "base.story.companion.ali.fox_at_garden_door"

static func enter_garden(narrative: Dictionary) -> void:
	if transformed(narrative) and not human(narrative):
		narrative.flags[FOX_AT_DOOR] = true
		narrative.flags.erase(TRAVEL_AS_FOX)

static func leave_garden(narrative: Dictionary) -> void:
	if narrative.flags.erase(FOX_AT_DOOR):
		narrative.flags[TRAVEL_AS_FOX] = true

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
