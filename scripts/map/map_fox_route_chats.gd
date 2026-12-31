extends "res://scripts/map/map_route_chats.gd"
const Roster := preload("res://scripts/core/companion_roster.gd")
const SOURCE := "res://data/dialogues/ali_travel.json"

func prepare(map: Control, style: Dictionary) -> String:
	var chats := []
	for chat: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(SOURCE)):
		if not chat.point_id.begins_with(map.definition.id+".point."): continue
		chat.merge({"type":"dialogue","speaker_id":"base.map_player.chen_yu","presentation":style.presentation,
			"speakers":{"base.narrator":style.speakers["base.narrator"]}})
		var issue := DialogueJournal.female_lines_error(chat)
		if not issue.is_empty(): return issue
		if chat.has("encounter_id") and map.event_registry.by_point.get(chat.point_id)!=chat.encounter_id:
			return "飞石剧情未对应守穴灵猿。"
		chats.append(chat)
	var error := configure(chats,map.travel.node_positions.keys())
	if not error.is_empty(): return error
	return map.dialogue.prepare(self)

func available(state: MapLoadoutState, point: String) -> bool:
	if not by_point.has(point) or state.narrative.get("map_dialogues",{}).get(by_point[point])==-1: return false
	if events[by_point[point]].has("encounter_id"):
		return Roster.joined(state.narrative,Roster.FOX) and not Roster.transformed(state.narrative)
	var fox := MountainSideQuests.story(state,MountainSideQuests.FOX)
	return "settle" in fox.done and "home" not in fox.done and fox.active.is_empty()

func can_begin(map: Control, event: Dictionary, resuming: bool) -> bool:
	if not event.has("encounter_id"): return true
	if not map.event_state.target_available(event.point_id): return false
	var guard: Dictionary = map.event_registry.events[event.encounter_id]
	if MapEventRegistry.Offering.passage_open(map.loadout,guard): return false
	return resuming or map.travel.last_arrival.get("from",map.loadout.map_previous_location.get("point_id"))==event.from_point
