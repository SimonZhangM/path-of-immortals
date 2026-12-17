extends RefCounted
## Fixed gathering after a guardian victory, keyed to its persisted respawn cycle.

static func validation_error(event: Dictionary) -> String:
	if not event.has("post_victory_harvest"): return ""
	var spec: Variant = event.post_victory_harvest
	if event.get("type") != "encounter" or not ContentRegistry._positive_integer(event.get("respawn_days")): return "战后采摘需要可刷新的守护遭遇。"
	if not spec is Dictionary or not spec.get("item_id") is String or not spec.item_id.begins_with("base.material."): return "战后采摘材料配置无效。"
	if not ContentRegistry._positive_integer(spec.get("quantity")) or spec.quantity > 999: return "战后采摘数量无效。"
	return ""

static func reward(state: MapLoadoutState, event: Dictionary) -> Dictionary:
	if not event.has("post_victory_harvest") or not validation_error(event).is_empty(): return {}
	var deadline := int(state.encounter_cooldowns.get(event.id, 0))
	if deadline <= WorldCalendar.current_day(state.calendar): return {}
	var spec: Dictionary = event.post_victory_harvest
	if state.records.get(spec.item_id, {}).get("category") != "plant": return {}
	var id: String = event.id.replace("base.map_event.", "base.map_reward.") + ".harvest." + str(deadline)
	if state.has_reward(id): return {}
	return {"id":id, "item_id":spec.item_id, "quantity":int(spec.quantity), "after_line":0}

static func resolve(state: MapLoadoutState, event: Dictionary) -> Dictionary:
	var offer := reward(state, event)
	if offer.is_empty(): return event
	var result := event.duplicate(true)
	result.type = "dialogue"
	result.trigger = "click"
	result.reward = offer
	result.harvest_source_event_id = event.id
	# Enter the reward phase directly. This terminal line is never displayed.
	result.lines = [""]
	result.speaker_id = "narrator"
	return result

static func claim(state: MapLoadoutState, event: Dictionary, offered: Dictionary, path: String) -> String:
	if reward(state, event) != offered: return "本轮灵果已领取或守护者已经返回。"
	# Reuse the existing atomic receipt and capacity checks; no time or tool multiplier.
	var error := MapLoadoutStore.claim_reward(state, offered, path)
	if error.is_empty(): preload("res://scripts/entry/save_checkpoints.gd").after_action(state, path, "encounter_harvest")
	return error
