class_name MapGatheringRewards
extends RefCounted

const SPIRIT_STONE_ID := "base.currency.spirit_stones"
const WEST_SLOPE_MINE := "base.map_event.xiyuanyaopo.mining_n10"
const LEGACY_SPIRIT_YIELDS := {
	WEST_SLOPE_MINE: [2, 4],
	"base.map_event.xiyuanyaopo.mining_n17": [2],
}
const Checkpoints = preload("res://scripts/entry/save_checkpoints.gd")
const Tools = preload("res://scripts/map/map_gathering_tools.gd")

static func validate_introductions(raw: Variant) -> bool:
	if not raw is Dictionary: return false
	for event_id: Variant in raw:
		if not event_id is String or not event_id.begins_with("base.map_event."): return false
		if not raw[event_id] is bool or not raw[event_id]: return false
	return true

static func mark_introduced(state: MapLoadoutState, event_id: String) -> bool:
	if state.gathering_introduced.has(event_id): return false
	state.gathering_introduced[event_id] = true
	state.revision += 1
	return true

# A presentation record only: currency never enters the item registry or bag.
static func record_for(records: Dictionary, id: String) -> Dictionary:
	if id == SPIRIT_STONE_ID:
		return {"id": id, "name": "灵石", "category": "mineral", "subcategory": "灵石",
			"quality": "下品", "icon": "res://assets/UI-player-status-coin.webp", "quantity": 1}
	return records.get(id, {})

# Pending rolls are saved before displaying loot; confirmation uses the existing
# atomic reward receipt. Claimed offers also restore node depletion on load.
static func validate_offers(raw: Variant, records: Dictionary) -> bool:
	if not raw is Dictionary: return false
	if raw.is_empty(): return true
	var profiles := {}
	for event_id: Variant in raw:
		if not event_id is String or not event_id.begins_with("base.map_event."): return false
		var offer: Variant = raw[event_id]
		if not offer is Dictionary or not offer.get("id") is String or not offer.id.begins_with(event_id.replace("base.map_event.","base.map_reward.") + "."): return false
		if offer.has("ready_day") and not WorldCalendar.integer_between(offer.ready_day,0,WorldCalendar.MAX_DAY): return false
		if offer.has("quest_id") and offer.quest_id!=QuestState.ID: return false
		if not offer.get("item_id") is String: return false
		var record := record_for(records, offer.item_id)
		if record.get("category") not in ["plant", "mineral"]: return false
		var profile := MapGatheringOptions.path_for_record(record)
		if not profiles.has(profile):
			var loaded := MapGatheringOptions.new()
			if not loaded.load_options(profile).is_empty(): return false
			profiles[profile] = loaded
		var options: MapGatheringOptions = profiles[profile]
		if not ContentRegistry._positive_integer(offer.get("quantity")): return false
		var index := -1
		for i in options.methods.size():
			if options.methods[i].id == offer.get("method_id"): index = i
		if index < 0: return false
		# Validate pending and claimed rolls against their original yield.
		var multiplier := 1
		if offer.has("yield_multiplier"):
			if not ContentRegistry._positive_integer(offer.yield_multiplier): return false
			multiplier = int(offer.yield_multiplier)
			if multiplier != options.yield_multiplier_for(event_id):
				if offer.item_id != SPIRIT_STONE_ID or multiplier not in LEGACY_SPIRIT_YIELDS.get(event_id, []): return false
			if int(offer.quantity) % multiplier != 0: return false
			if offer.has("base_quantity"):
				if not ContentRegistry._positive_integer(offer.base_quantity) or int(offer.base_quantity) % multiplier != 0: return false
		var forecast := options.forecast_with_multiplier(index, multiplier)
		if offer.get("days") != forecast.days or not Tools.valid_offer(offer, forecast, records, record): return false
	return true

static func pending(state: MapLoadoutState, event: Dictionary) -> Dictionary:
	var offer: Dictionary = state.gathering_offers.get(event.id,{})
	if offer.is_empty() or state.has_reward(offer.id): return {}
	return offer.duplicate(true)

# N10 changed from currency to ore. Honor its previous roll until the next harvest.
static func _matches_harvest(event: Dictionary, offer: Dictionary) -> bool:
	if offer.is_empty(): return false
	return offer.item_id == event.item_id or (event.id == WEST_SLOPE_MINE and offer.item_id == SPIRIT_STONE_ID)

static func depleted(state: MapLoadoutState, event: Dictionary) -> bool:
	var offer: Dictionary = state.gathering_offers.get(event.id,{})
	return _matches_harvest(event,offer) and state.has_reward(str(offer.get("id",""))) and WorldCalendar.current_day(state.calendar) < int(offer.get("ready_day",WorldCalendar.MAX_DAY))

# Old saves have no harvest date. Start their first wait at adoption and persist
# it through the normal save migration, never infer elapsed or offline time.
static func migrate_offers(offers: Dictionary, grants: Dictionary, today: int) -> Dictionary:
	var result := offers.duplicate(true)
	for offer: Dictionary in result.values():
		if not grants.has(offer.id) or offer.has("ready_day"): continue
		var delay := MapRespawnRules.gathering_days()
		if delay <= 0 or today + delay > WorldCalendar.MAX_DAY: return {"error":"采集恢复日期超出历法范围。"}
		offer.ready_day = today + delay
	return {"error":"","offers":result}

static func prepare(state: MapLoadoutState, event: Dictionary, method_id: String, path: String, rng: RandomNumberGenerator) -> String:
	if depleted(state,event): return "此处已采集完毕。"
	var record := record_for(state.records, event.get("item_id", ""))
	if record.get("category") not in ["plant", "mineral"]: return "采集材料未配置。"
	if not pending(state,event).is_empty(): return ""
	var options := MapGatheringOptions.new()
	var error := options.load_options(MapGatheringOptions.path_for_record(record))
	if not error.is_empty(): return error
	var index := -1
	for i in options.methods.size():
		if options.methods[i].id == method_id: index = i
	if index < 0: return "采集方式无效。"
	# Roll once in unscaled units so only the forecast's discrete outcomes can occur.
	var forecast := options.forecast_with_multiplier(index, 1)
	var delay := MapRespawnRules.gathering_days()
	if delay <= 0 or WorldCalendar.current_day(state.calendar) + int(forecast.days) + delay > WorldCalendar.MAX_DAY:
		return "采集恢复日期超出历法范围。"
	var number := 1
	while state.has_reward("%s.%d" % [event.reward_prefix, number]): number += 1
	var offer := {"id": "%s.%d" % [event.reward_prefix,number], "item_id": event.item_id,
		"quantity": forecast.base + rng.randi_range(forecast.extra_min,forecast.extra_max),
		"method_id": method_id, "days": forecast.days}
	var yield_multiplier := options.yield_multiplier_for(event.id)
	if yield_multiplier > 1:
		offer.yield_multiplier = yield_multiplier
		offer.quantity *= yield_multiplier
	var tool := Tools.best(state, record)
	if not tool.is_empty():
		offer.tool_id = tool.id
		offer.tool_bonus_percent = tool.bonus_percent
		offer.base_quantity = offer.quantity
		offer.quantity *= 1 + int(tool.bonus_percent) / 100
	if QuestState.stage(state.quests)=="gathering": offer.quest_id = QuestState.ID
	var next := state.snapshot()
	next.gathering_offers = state.gathering_offers.duplicate(true)
	next.gathering_offers[event.id] = offer
	var prepared := MapLoadoutStore.candidate_from_snapshot(state, next)
	if not prepared.error.is_empty(): return prepared.error
	var candidate: MapLoadoutState = prepared.state
	# Producing a result completes the activity; reopening/claiming it costs no time.
	error = candidate.advance_days(int(forecast.days),offer.id)
	if not error.is_empty(): return error
	error = MapLoadoutStore.save(candidate,path)
	if not error.is_empty(): return error
	return state.restore(candidate.snapshot())

static func claim(state: MapLoadoutState, event: Dictionary, path: String) -> String:
	var offer: Dictionary = state.gathering_offers.get(event.id,{})
	if not _matches_harvest(event,offer): return "尚未产生采集结果。"
	var already_claimed := state.has_reward(offer.id)
	if already_claimed: return ""
	var prepared := state.reward_candidate(offer)
	if not prepared.error.is_empty(): return prepared.error
	var candidate: MapLoadoutState = prepared.state
	var delay := MapRespawnRules.gathering_days()
	var ready_day := WorldCalendar.current_day(candidate.calendar) + delay
	if delay <= 0 or ready_day > WorldCalendar.MAX_DAY: return "采集恢复日期超出历法范围。"
	candidate.gathering_offers[event.id].ready_day = ready_day
	# Reset only with a successful claim transaction. Depletion blocks arrivals
	# until ready_day; the next available cycle then gets one introduction.
	candidate.gathering_introduced.erase(event.id)
	if offer.item_id != SPIRIT_STONE_ID:
		var category: String = record_for(state.records,offer.item_id).get("category","")
		if category in ["plant","mineral"]:
			MapLoadoutState.Achievements.add(candidate,"herbs" if category=="plant" else "minerals",int(offer.quantity))
	QuestState.gathered(candidate,offer)
	RiverQuest.gathered(candidate,event)
	var error := MapLoadoutStore.save(candidate,path)
	if error.is_empty(): error = state.restore(candidate.snapshot())
	if error.is_empty(): Checkpoints.after_action(state,path,"gathering_complete")
	return error
