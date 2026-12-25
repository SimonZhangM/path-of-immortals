extends RefCounted

# Synthetic test events; never registered by a game map.
static func arrival() -> Dictionary:
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/quests/prologue_story.json"))
	return {
		"id": "base.map_event.test.arrival_dialogue", "type": "dialogue", "trigger": "arrival",
		"point_id": "base.map.quyu.qingshihewan.point.n37", "speaker_id": "base.map_player.chen_yu",
		"presentation": source.presentation.duplicate(true), "lines": ["Arrival test.", "Completion test."]
	}

static func illustrated() -> Dictionary:
	var event := arrival()
	event.id = "base.map_event.test.illustrated_dialogue"
	event.point_id = "base.map.quyu.qingshihewan.point.n20"
	event.requires_completed = [arrival().id]
	event.speaker_id = "base.npc.qinglan.outer_disciple"
	event.speakers = {
		"base.npc.qinglan.outer_disciple": {"portrait": "res://assets/ui-portrait-npc-shenyanzhou.webp", "portrait_region": [0, 0, 502, 502]},
		"base.map_player.chen_yu": {"portrait": "res://assets/UI-player-male1-1.webp", "portrait_region": [0, 0, 502, 502]}
	}
	event.presentation.illustration = {"frame": "res://assets/map-event-picframe-ruyi.png", "frame_region": [0, 0, 1672, 941], "image": "res://assets/map-event-2-1.webp", "image_slot": [41.5, 43.5, 1590, 855.5]}
	event.reward = {"id": "base.map_reward.test.dialogue", "item_id": "base.map_item.warm_jade", "quantity": 1, "after_line": 14}
	event.lines = []
	event.line_speakers = []
	for i in 20:
		event.lines.append("Dialogue test %d." % i)
		event.line_speakers.append(event.speaker_id if i % 2 == 0 else "base.map_player.chen_yu")
	return event
