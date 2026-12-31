class_name QuestState
extends RefCounted
## Quest facts belong to the loadout transaction; widgets never advance them.
const ID := "quest.prologue.yaoxiangruchang"
const FLAG := "base.story.quest.yaoxiangruchang."
const Patrol = preload("res://scripts/quests/monthly_patrol_quest.gd")
static var definition: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/quests/prologue.json"))

# Preview and settlement share the amount authored in the task's reward list.
static func completion_experience(rewards: Array) -> int:
	for reward: Dictionary in rewards:
		if reward.get("kind")=="experience": return int(reward.quantity)
	return 0

static func experience_error(rewards: Array) -> String:
	var seen := false
	for reward: Dictionary in rewards:
		if reward.get("kind")!="experience": continue
		if seen or not WorldCalendar.integer_between(reward.get("quantity"),1,CultivationGrowth.MAX_EXPERIENCE):
			return "任务历练奖励重复或数量无效。"
		seen = true
	return ""

static func initial(day: int, location := "") -> Dictionary:
	var counts := {}
	for target: Dictionary in definition.objectives: counts[target.id] = 0
	var quest := {"counts":counts,"accepted_at":day,"updated_at":day,"accepted_location":location}
	quest.story = QuestStory.migrated(quest)
	var result := {ID:quest,RiverQuest.ID:RiverQuest.initial(),HerbQuest.ID:HerbQuest.initial(),HomecomingQuest.ID:HomecomingQuest.initial(),FishingNetQuest.ID:FishingNetQuest.initial(),MerchantRoadQuest.ID:MerchantRoadQuest.initial(),OldBenchQuest.ID:OldBenchQuest.initial(),QinglanDepartureQuest.ID:QinglanDepartureQuest.initial(),RiverBountyQuest.ID:RiverBountyQuest.initial(),DeerRestQuest.ID:DeerRestQuest.initial()}
	for id: String in MountainSideQuests.IDS: result[id] = MountainSideQuests.initial()
	if Patrol.enabled(): result[Patrol.ID] = Patrol.initial()
	result[OldLampQuest.ID] = OldLampQuest.initial()
	return result

static func valid(raw: Variant) -> bool:
	if not raw is Dictionary or not raw.get(ID) is Dictionary: return false
	for id: String in raw:
		if id not in [ID,RiverQuest.ID,HerbQuest.ID,HomecomingQuest.ID,FishingNetQuest.ID,MerchantRoadQuest.ID,OldBenchQuest.ID,QinglanDepartureQuest.ID,RiverBountyQuest.ID,DeerRestQuest.ID,OldLampQuest.ID,Patrol.ID]+MountainSideQuests.IDS: return false
	if raw.has(Patrol.ID) and not Patrol.valid(raw[Patrol.ID]): return false
	for id: String in MountainSideQuests.IDS:
		if raw.has(id) and not MountainSideQuests.valid(id,raw[id]): return false
	if raw.has(DeerRestQuest.ID) and not DeerRestQuest.valid(raw[DeerRestQuest.ID]): return false
	if raw.has(OldLampQuest.ID) and not OldLampQuest.valid(raw[OldLampQuest.ID]): return false
	if raw.has(RiverBountyQuest.ID) and not RiverBountyQuest.valid(raw[RiverBountyQuest.ID]): return false
	if raw.has(QinglanDepartureQuest.ID) and not QinglanDepartureQuest.valid(raw[QinglanDepartureQuest.ID]): return false
	if raw.has(OldBenchQuest.ID) and not OldBenchQuest.valid(raw[OldBenchQuest.ID]): return false
	if raw.has(MerchantRoadQuest.ID) and not MerchantRoadQuest.valid(raw[MerchantRoadQuest.ID]): return false
	if raw.has(RiverQuest.ID) and not RiverQuest.valid(raw[RiverQuest.ID]): return false
	if raw.has(HerbQuest.ID) and not HerbQuest.valid(raw[HerbQuest.ID]): return false
	if raw.has(FishingNetQuest.ID) and not FishingNetQuest.valid(raw[FishingNetQuest.ID]): return false
	if raw.has(HomecomingQuest.ID) and not HomecomingQuest.valid(raw[HomecomingQuest.ID]): return false
	if not MountainSideQuests.valid_companions(raw): return false
	if raw.has(HomecomingQuest.ID) and (not raw[HomecomingQuest.ID].accepted_location.is_empty() or raw[HomecomingQuest.ID].active in ["merchant_intro","bridge","intro"]):
		if "closing" not in raw.get(RiverQuest.ID,{}).get("done",[]): return false
	if raw.has(MerchantRoadQuest.ID) and not raw[MerchantRoadQuest.ID].accepted_location.is_empty():
		if "closing" not in raw.get(RiverQuest.ID,{}).get("done",[]): return false
	var quest: Dictionary = raw[ID]
	if not quest.get("counts") is Dictionary or quest.counts.size()!=definition.objectives.size(): return false
	if not quest.get("accepted_location") is String: return false
	for key in ["accepted_at","updated_at"]:
		if not WorldCalendar.integer_between(quest.get(key),0,WorldCalendar.MAX_DAY): return false
	for target: Dictionary in definition.objectives:
		if not WorldCalendar.integer_between(quest.counts.get(target.id),0,int(target.required)): return false
	if quest.counts.talk==0 and (quest.counts.visit>0 or quest.counts.kuaiye>0 or quest.counts.xilutai>0 or quest.counts.deliver>0): return false
	if quest.counts.deliver>0 and (quest.counts.visit==0 or quest.counts.kuaiye==0 or quest.counts.xilutai==0): return false
	if quest.has("story"):
		if not QuestStory.valid(quest.story): return false
		if quest.story.active=="waterfall" and quest.story.location!={"map_id":QuestStory.data.slope_map,"point_id":QuestStory.data.waterfall_point}: return false
		if quest.counts.deliver>0 and (quest.story.active not in ["","waterfall"] or quest.story.wake_pending): return false
		if quest.counts.deliver>0:
			for id: String in quest.story.pending:
				if id not in QuestStory.HARVEST_REMARKS: return false
		# Legacy one-per-herb saves may still be in the return dialogue.
		if quest.story.active=="returning" and (quest.counts.visit==0 or quest.counts.kuaiye==0 or quest.counts.xilutai==0): return false
	return true

static func normalized(raw: Dictionary) -> Dictionary:
	var result := raw.duplicate(true)
	# Retired patrols survive in old saves only, without live dialogue or monthly updates.
	if Patrol.enabled(): result[Patrol.ID] = Patrol.normalized(result.get(Patrol.ID,Patrol.initial()))
	result[OldLampQuest.ID] = OldLampQuest.normalized(result.get(OldLampQuest.ID,OldLampQuest.initial()))
	for id: String in MountainSideQuests.IDS:
		result[id] = MountainSideQuests.normalized(result.get(id,MountainSideQuests.initial()), id)
	for key in ["accepted_at","updated_at"]: result[ID][key] = int(result[ID][key])
	for key: String in result[ID].counts: result[ID].counts[key] = int(result[ID].counts[key])
	# A settled legacy quest stays settled when requirements increase.
	if result[ID].counts.deliver>0:
		for target: Dictionary in definition.objectives:
			result[ID].counts[target.id] = int(target.required)
	result[ID].story = QuestStory.migrated(result[ID])
	result[ID].story.line = int(result[ID].story.line)
	if not result.has(RiverQuest.ID): result[RiverQuest.ID] = RiverQuest.initial()
	result[RiverQuest.ID] = RiverQuest.normalized(result[RiverQuest.ID])
	if not result.has(DeerRestQuest.ID): result[DeerRestQuest.ID] = DeerRestQuest.initial()
	result[DeerRestQuest.ID] = DeerRestQuest.normalized(result[DeerRestQuest.ID])
	if not result.has(RiverBountyQuest.ID): result[RiverBountyQuest.ID] = RiverBountyQuest.initial()
	result[RiverBountyQuest.ID] = RiverBountyQuest.normalized(result[RiverBountyQuest.ID])
	if not result.has(QinglanDepartureQuest.ID): result[QinglanDepartureQuest.ID] = QinglanDepartureQuest.initial()
	result[QinglanDepartureQuest.ID] = QinglanDepartureQuest.normalized(result[QinglanDepartureQuest.ID])
	if not result.has(OldBenchQuest.ID): result[OldBenchQuest.ID] = OldBenchQuest.initial()
	result[OldBenchQuest.ID] = OldBenchQuest.normalized(result[OldBenchQuest.ID])
	if not result.has(FishingNetQuest.ID): result[FishingNetQuest.ID] = FishingNetQuest.initial()
	if not result.has(MerchantRoadQuest.ID): result[MerchantRoadQuest.ID] = MerchantRoadQuest.initial()
	result[MerchantRoadQuest.ID] = MerchantRoadQuest.normalized(result[MerchantRoadQuest.ID])
	for key in ["line","accepted_at","updated_at"]: result[FishingNetQuest.ID][key] = int(result[FishingNetQuest.ID][key])
	if not result.has(HerbQuest.ID): result[HerbQuest.ID] = HerbQuest.initial()
	if not result.has(HomecomingQuest.ID): result[HomecomingQuest.ID] = HomecomingQuest.initial()
	if not result[HomecomingQuest.ID].has("home_reunited"): result[HomecomingQuest.ID].home_reunited = false
	for key in ["line","accepted_at","updated_at"]: result[HomecomingQuest.ID][key] = int(result[HomecomingQuest.ID][key])
	for key in ["line","accepted_at","updated_at"]: result[HerbQuest.ID][key] = int(result[HerbQuest.ID][key])
	for key in ["line","accepted_at","updated_at"]: result[RiverQuest.ID][key] = int(result[RiverQuest.ID][key])
	return result

static func stage(quests: Dictionary) -> String:
	var counts: Dictionary = quests[ID].counts
	if counts.talk==0: return "morning"
	if counts.visit==0: return "travel"
	if not objective_complete(counts,"kuaiye") or not objective_complete(counts,"xilutai"): return "gathering"
	return "returning"

static func required_quantity(target_id: String) -> int:
	for target: Dictionary in definition.objectives:
		if target.id==target_id: return int(target.required)
	return 1

static func objective_complete(counts: Dictionary, target_id: String) -> bool:
	return int(counts.get(target_id,0))>=required_quantity(target_id)

static func record(state: MapLoadoutState, target_id: String, quantity := 1) -> void:
	var quest: Dictionary = state.quests[ID]
	var required := required_quantity(target_id)
	if int(quest.counts[target_id])>=required or quantity<=0: return
	quest.counts[target_id] = mini(required,int(quest.counts[target_id])+quantity)
	quest.updated_at = WorldCalendar.current_day(state.calendar)
	state.revision += 1
	sync_flags(state)

static func _record_town_return(state: MapLoadoutState) -> void:
	if state.map_location.get("map_id","")!=RiverQuest.TOWN: return
	if "registration" in QinglanDepartureQuest.story(state).done:
		DialogueConditions.apply_facts(state.narrative,["base.story.qinglan.first_town_return"])

static func arrived(state: MapLoadoutState, map_id: String) -> void:
	_record_town_return(state)
	# Closing the conversation or reloading at the doorstep is still the same visit.
	if state.narrative.flags.has(MountainSideQuests.MEAL_VISIT) and state.map_location!=HomecomingQuest.data.home:
		state.narrative.flags.erase(MountainSideQuests.MEAL_VISIT)
	# set_map_location keeps the previous node only for moves within a region.
	if state.map_previous_location.is_empty():
		QinglanDepartureQuest.entered_region(state,map_id)
		MountainSideQuests.entered_region(state,map_id)
	if map_id!=QuestStory.data.slope_map: QuestStory.clear_harvest_remarks(QuestStory.story(state).pending)
	if state.quests[ID].counts.talk>0 and map_id==definition.map_id: record(state,"visit")

static func gathered(state: MapLoadoutState, offer: Dictionary) -> void:
	if offer.get("quest_id","")!=ID or state.quests[ID].counts.talk==0 or state.quests[ID].counts.visit==0: return
	for target: Dictionary in definition.objectives:
		if target.get("item_id","")==offer.item_id: record(state,target.id,int(offer.quantity))
	QuestStory.gathered(state,offer)

static func carried_item_count(state: MapLoadoutState, item_id: String) -> int:
	var total := 0
	for entry: Dictionary in state.storage.entries():
		if entry.item_id == item_id: total += entry.units.size()
	return total

static func delivery_units(state: MapLoadoutState) -> Array[String]:
	var result: Array[String] = []
	for target: Dictionary in definition.objectives:
		if not target.has("item_id"): continue
		var remaining := int(target.required)
		for entry: Dictionary in state.storage.entries():
			if entry.item_id!=target.item_id: continue
			for unit: Dictionary in entry.units:
				result.append(str(unit.id))
				remaining -= 1
				if remaining==0: break
			if remaining==0: break
		if remaining>0: return []
	return result

# Candidates have already expired stale patrols. Only block a new dialogue at
# the same board, not a saved cursor at the former mayor or notice location.
static func commission_open_here(state: MapLoadoutState) -> bool:
	var bounty := RiverBountyQuest.story(state)
	if RiverBountyQuest.enabled() and not bounty.active.is_empty() and bounty.location == state.map_location: return true
	if not Patrol.enabled(): return false
	var patrol := Patrol.story(state)
	return not patrol.active.is_empty() and patrol.location == state.map_location

static func sync_flags(state: MapLoadoutState) -> void:
	Patrol.sync_month(state)
	state.narrative.flags.erase(DeerRestQuest.LEGACY_REST_FLAG)
	state.narrative.flags[DeerRestQuest.DRIVEN_FLAG] = DeerRestQuest.story(state).stage in ["cleared","completed"]
	HerbQuest.refresh_objectives(state)
	RiverBountyQuest.refresh_objectives(state)
	HomecomingQuest.sync_practice_flags(state)
	QinglanDepartureQuest.sync_membership_flags(state)
	_record_town_return(state)
	# Older saves lack the meeting fact. Only a locked post-registration scene
	# or an outing step strictly later than the recorded enrollment day proves it.
	if "registration" in QinglanDepartureQuest.story(state).done and not state.narrative.flags.get(MountainSideQuests.QINGHE_MET,false):
		var outing := MountainSideQuests.story(state,MountainSideQuests.QINGHE)
		var joined_day := int(state.narrative.get("milestone_days",{}).get(QinglanDepartureQuest.JOINED_FLAG,-1))
		if outing.variant=="joined" or (not outing.accepted_location.is_empty() and joined_day>=0 and outing.updated_at>joined_day):
			DialogueConditions.apply_facts(state.narrative,[MountainSideQuests.QINGHE_MET])
	# Completion proves the handover, not that an old journal recorded the player's name.
	if MerchantRoadQuest.story(state).stage == "completed":
		state.narrative.flags[MerchantRoadQuest.RESCUE_FLAG] = true
	if MerchantRoadQuest.pharmacy_departed(state):
		state.narrative.flags["base.story.qinglanchujie.pharmacy_done"] = true
	state.narrative.flags["base.story.chaoshengguichu.guidance_standalone"] = true
	if HomecomingQuest.ready_for_practice(state): state.narrative.flags[HomecomingQuest.GUIDED_FLAG] = true
	if state.growth.has("breakthrough_attempt"):
		state.narrative.flags[HomecomingQuest.PRACTICE_STARTED_FLAG] = true
	if RiverQuest.done(state,"closing"):
		state.narrative.flags["base.story.qingshihewan.cultivator_rescued"] = true
	if HomecomingQuest.story(state).home_reunited:
		state.narrative.flags[HomecomingQuest.REUNION_FLAG] = true
	if HomecomingQuest.story(state).letter_received:
		state.narrative.flags[HomecomingQuest.ACCEPTED_FLAG] = true
	var counts: Dictionary = state.quests[ID].counts
	state.narrative.flags[FLAG+"morning"] = counts.talk==0
	state.narrative.flags[FLAG+"ready"] = stage(state.quests)=="returning" and counts.deliver==0 and not delivery_units(state).is_empty()
	# Keep old topic IDs/history valid, but all new playback uses map story dialogue.
	state.narrative.flags[FLAG+"map_dialogue"] = true

static func after_dialogue(state: MapLoadoutState, previous: Dictionary, npc_id: String) -> String:
	if npc_id==HomecomingQuest.MOTHER:
		HomecomingQuest.after_dialogue(state)
		return ""
	if npc_id!=definition.npc_id: return ""
	var done: Array = state.narrative.npcs.get(npc_id,{}).get("done",[])
	var old_done: Array = previous.npcs.get(npc_id,{}).get("done",[])
	if definition.accept_segment in done and definition.accept_segment not in old_done:
		record(state,"talk")
	if definition.deliver_segment not in done or definition.deliver_segment in old_done: return ""
	return settle_delivery(state)

static func settle_delivery(state: MapLoadoutState) -> String:
	if state.quests[ID].counts.deliver>0: return ""
	if stage(state.quests)!="returning": return "请先完成本次采药。"
	var units := delivery_units(state)
	if units.is_empty(): return "储物袋中需要苦艾叶、溪露苔各3株，请备齐后继续交药。"
	if not state.can_credit_stones(int(definition.rewards[0].quantity)): return "灵石数值超出存档整数范围。"
	# Removal, completion and currency are committed in the caller's single save.
	var next := state.snapshot()
	for unit_id: String in units: next.owned_units.erase(unit_id)
	next.spirit_stones += int(definition.rewards[0].quantity)
	CultivationGrowth.award_experience(next.growth,completion_experience(definition.rewards))
	next.quests[ID].counts.deliver = 1
	next.quest_tracking.ids.erase(ID)
	next.quests[ID].updated_at = WorldCalendar.current_day(state.calendar)
	return state.restore(next)

static func display_entry(state: MapLoadoutState, presentation: Dictionary) -> Dictionary:
	var result := presentation.duplicate(true)
	var quest: Dictionary = state.quests[ID]
	result.merge(quest,true)
	result.stage_id = stage(state.quests)
	result.objectives = []
	var groups := ["morning","travel","gathering","returning"]
	# Presentation groups do not change the stable per-item save counters.
	for goal: Dictionary in definition.display_objectives:
		if groups.find(goal.group)>groups.find(result.stage_id): continue
		var row := goal.duplicate(true)
		row.completed = true
		row.show_count = false
		row.requirements = []
		for target: Dictionary in definition.objectives:
			if target.id not in goal.counter_ids: continue
			var requirement := target.duplicate(true)
			requirement.current = int(quest.counts[target.id])
			requirement.completed = requirement.current>=int(target.required)
			row.completed = row.completed and requirement.completed
			row.requirements.append(requirement)
		if row.requirements.size()==1:
			row.merge(row.requirements[0],true)
			row.erase("requirements")
		if row.get("id","")=="deliver" and quest.counts.deliver==0 and result.stage_id=="returning" and delivery_units(state).is_empty():
			var kuaiye := carried_item_count(state,"base.material.kuaiye")
			var xilutai := carried_item_count(state,"base.material.xilutai")
			row.text = "%s（需携带苦艾叶 %d/%d、溪露苔 %d/%d）" % [str(row.text),kuaiye,required_quantity("kuaiye"),xilutai,required_quantity("xilutai")]
		result.objectives.append(row)
	result.has_locked_next = result.stage_id!="returning"
	result.rewards = definition.rewards.duplicate(true)
	result.people = definition.people.duplicate(true)
	var place: Dictionary = definition.locations[result.stage_id]
	result.location = QuestTracking.location_card(place.map_id,place.name)
	if quest.counts.deliver>0: result.stage_id = "completed"
	return result
