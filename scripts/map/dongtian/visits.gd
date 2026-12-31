extends "res://scripts/map/map_route_chats.gd"
## Short, independent map conversations. The finished quest is only an access check.
const Roster := preload("res://scripts/core/companion_roster.gd")
const SOURCE := "res://data/dialogues/dongtian_ali.json"

func prepare(map: Control, style: Dictionary) -> String:
	var chats: Variant = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
	if not chats is Array or chats.is_empty(): return "洞天闲聊配置无效。"
	var speakers := {"base.npc.ali":style.speakers["base.npc.ali"],"base.narrator":style.speakers["base.narrator"]}
	for chat: Variant in chats:
		if not chat is Dictionary or chat.has("reward"): return "洞天闲聊不能发放奖励。"
		chat.merge({"type":"dialogue","speaker_id":"base.map_player.chen_yu","presentation":style.presentation,"speakers":speakers},true)
	var points: Array = map.travel.node_positions.keys()
	points.erase(MountainSideQuests.GARDEN_ENTRY)
	points.erase(style.quests[MountainSideQuests.BRIDGE].scenes.welcome.location.point_id)
	var issue := configure(chats,points)
	if not issue.is_empty(): return issue
	for chat: Dictionary in events.values():
		if chat.get("line_speakers",[]).is_empty(): return "洞天闲聊缺少说话人。"
		issue = DialogueJournal.female_lines_error(chat)
		if not issue.is_empty(): return issue
	return map.dialogue.prepare(self)

func available(state: MapLoadoutState, point: String) -> bool:
	if not by_point.has(point) or not MountainSideQuests.completed(state,MountainSideQuests.BRIDGE): return false
	return Roster.transformed(state.narrative) and state.narrative.get("map_dialogues",{}).get(by_point[point],0)!=-1

func update_narrative(narrative: Dictionary) -> void:
	# An older save inside the gate may still have the outdoor appearance.
	Roster.enter_garden(narrative)
