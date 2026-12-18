extends RefCounted
## A gift removes this guard permanently. A battle only clears its usual cooldown.

static func validation_error(event: Dictionary, points: Array) -> String:
	var spec: Variant = event.offering
	if not spec is Dictionary or event.get("pending_enemy",false) or event.has("post_victory_harvest"):
		return "守路遭遇配置无效。"
	if not spec.get("item_id") is String or not spec.item_id.begins_with("base.material."):
		return "守路遭遇需要指定随身材料。"
	if not spec.get("peace_flag") is String or not spec.peace_flag.begins_with("base.story."):
		return "守路遭遇放行标记无效。"
	if spec.get("guarded_point") not in points or spec.guarded_point==event.point_id:
		return "守路遭遇的入口节点无效。"
	if not spec.get("passage_hint") is String or spec.passage_hint.strip_edges().is_empty():
		return "守路遭遇缺少入口提示。"
	for key in ["prompt","choices","departure"]:
		if not spec.get(key) is Array or spec[key].is_empty(): return "守路遭遇缺少对白或选项。"
		for text: Variant in spec[key]:
			if not text is String or text.strip_edges().is_empty(): return "守路遭遇对白或选项无效。"
	if spec.choices.size()!=2: return "守路遭遇需要两个选项。"
	return ""

static func dialogue(event: Dictionary) -> Dictionary:
	var spec: Dictionary = event.offering
	return {
		"id":event.id, "type":"dialogue", "speaker_id":"base.map_player.chen_yu",
		"presentation":QuestStory.data.presentation, "lines":spec.prompt + spec.departure,
		"choice_line":spec.prompt.size()-1, "choices":spec.choices,
	}

static func peaceful(state: MapLoadoutState, event: Dictionary) -> bool:
	return event.has("offering") and state.narrative.flags.get(event.offering.peace_flag,false)

static func passage_open(state: MapLoadoutState, event: Dictionary) -> bool:
	return peaceful(state,event) or WorldCalendar.current_day(state.calendar)<int(state.encounter_cooldowns.get(event.id,0))

static func carried_unit(state: MapLoadoutState, item_id: String) -> String:
	for entry: Dictionary in state.storage.entries():
		if entry.item_id==item_id and not entry.units.is_empty(): return entry.units[0].id
	return ""

static func give(state: MapLoadoutState, event: Dictionary, path: String) -> String:
	if state.map_location.get("point_id")!=event.point_id or passage_open(state,event):
		return "此处已无需交付。"
	var unit := carried_unit(state,event.offering.item_id)
	if unit.is_empty(): return "随身携带的物品不足。"
	# Validate the actual unit removal and the passage flag as one save transaction.
	var snapshot := state.snapshot()
	snapshot.owned_units.erase(unit)
	snapshot.unit_enhancements.erase(unit)
	DialogueConditions.apply_facts(snapshot.narrative,[event.offering.peace_flag])
	var prepared := MapLoadoutStore.candidate_from_snapshot(state,snapshot)
	if not prepared.error.is_empty(): return prepared.error
	var error := MapLoadoutStore.save(prepared.state,path)
	if not error.is_empty(): return error
	error = state.restore(prepared.state.snapshot())
	if error.is_empty(): preload("res://scripts/entry/save_checkpoints.gd").after_action(state,path,"encounter_offering")
	return error
