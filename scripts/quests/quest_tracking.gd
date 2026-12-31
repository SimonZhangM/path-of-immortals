class_name QuestTracking
extends RefCounted
## One active tracked task; an unfinished main quest is the default fallback.
const LIMIT := 1
const LEGACY_LIMIT := 3
const Patrol = preload("res://scripts/quests/monthly_patrol_quest.gd")
static var presentation: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/task_list.json"))
static var sidebar: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/task_sidebar.json"))

static func initial() -> Dictionary:
	return {"ids":[QuestState.ID],"shown":false}

static func valid(raw: Variant, allow_legacy := false) -> bool:
	if not raw is Dictionary or not raw.get("shown") is bool or not raw.get("ids") is Array: return false
	if raw.ids.size()>(LEGACY_LIMIT if allow_legacy else LIMIT): return false
	var seen := {}
	for id: Variant in raw.ids:
		if not id is String or not id.begins_with("quest.") or seen.has(id): return false
		seen[id] = true
	return true

# Keep quest-specific captions, but never use a playable map texture as a thumbnail.
static func location_card(map_id: String, caption := "", overrides := {}) -> Dictionary:
	var place := preload("res://scripts/map/world_map_catalog.gd").map_details(map_id)
	var image: String = overrides.get("picture", place.get("picture", ""))
	if not image.begins_with("res://assets/map-worldmap-suolue-"): image = ""
	return {"name":place.get("name",map_id) if caption.is_empty() else caption,"image":image}

static func entries(state: MapLoadoutState) -> Array:
	var result := []
	for entry: Dictionary in presentation.display_entries:
		if entry.id==QuestState.ID: result.append(QuestState.display_entry(state,entry))
		elif entry.id==RiverQuest.ID and not RiverQuest.story(state).accepted_location.is_empty(): result.append(RiverQuest.display_entry(state,entry))
		elif entry.id==HerbQuest.ID and HerbQuest.accepted(state): result.append(HerbQuest.display_entry(state,entry))
		elif entry.id==HomecomingQuest.ID and HomecomingQuest.accepted(state): result.append(HomecomingQuest.display_entry(state,entry))
		elif entry.id==QinglanDepartureQuest.ID:
			if QinglanDepartureQuest.accepted(state):
				result.append(QinglanDepartureQuest.display_entry(state,entry))
			elif QinglanDepartureQuest.show_trip(state):
				result.append(QinglanDepartureQuest.trip_entry(state,entry))
		elif entry.id==DeerRestQuest.ID and DeerRestQuest.accepted(state): result.append(DeerRestQuest.display_entry(state,entry))
		elif entry.id==OldLampQuest.ID:
			if OldLampQuest.accepted(state): result.append(OldLampQuest.display_entry(state,entry))
		elif entry.id==RiverBountyQuest.ID and RiverBountyQuest.accepted(state) and (RiverBountyQuest.enabled() or RiverBountyQuest.story(state).completed): result.append(RiverBountyQuest.display_entry(state,entry))
		elif entry.id==Patrol.ID and Patrol.accepted(state): result.append(Patrol.display_entry(state,entry))
		elif entry.id==OldBenchQuest.ID and OldBenchQuest.accepted(state): result.append(OldBenchQuest.display_entry(state,entry))
		elif entry.id==FishingNetQuest.ID and FishingNetQuest.accepted(state): result.append(FishingNetQuest.display_entry(state,entry))
		elif entry.id==MerchantRoadQuest.ID and MerchantRoadQuest.accepted(state): result.append(MerchantRoadQuest.display_entry(state,entry))
		elif entry.id in MountainSideQuests.IDS and MountainSideQuests.accepted(state,entry.id): result.append(MountainSideQuests.display_entry(state,entry))
		elif entry.id==MountainSideQuests.JOURNAL and MountainSideQuests.completed(state,MountainSideQuests.MARKS): result.append(MountainSideQuests.display_entry(state,entry))
		elif entry.id not in [QuestState.ID,RiverQuest.ID,HerbQuest.ID,HomecomingQuest.ID,FishingNetQuest.ID,MerchantRoadQuest.ID,OldBenchQuest.ID,QinglanDepartureQuest.ID,RiverBountyQuest.ID,DeerRestQuest.ID,Patrol.ID]+MountainSideQuests.IDS+[MountainSideQuests.JOURNAL]: result.append(entry.duplicate(true))
	return result

static func category_index(id: String) -> int:
	for i in sidebar.categories.size():
		if sidebar.categories[i].id==id: return i
	return sidebar.categories.size()

static func ordered(tracking: Dictionary, available: Array) -> Array:
	var current := normalized(tracking,available)
	for entry: Dictionary in available:
		if entry.id in current.ids: return [entry]
	return []

static func latest_main(available: Array) -> String:
	var selected := ""
	var latest := -1
	for entry: Dictionary in available:
		if entry.get("category","")!="main" or entry.get("stage_id","")=="completed": continue
		var accepted := int(entry.get("accepted_at",0))
		# Content order resolves quests accepted on the same game day.
		if accepted>=latest:
			latest = accepted
			selected = entry.id
	return selected

static func normalized(tracking: Dictionary, available: Array) -> Dictionary:
	var next := {"ids":[],"shown":bool(tracking.shown)}
	# Old multi-task saves keep their most recently added active task.
	for id: String in tracking.ids:
		for entry: Dictionary in available:
			if entry.id==id and entry.get("stage_id","")!="completed": next.ids = [id]
	if next.ids.is_empty():
		var main := latest_main(available)
		if not main.is_empty(): next.ids = [main]
	return next

static func objectives(entry: Dictionary) -> Array:
	var result := []
	for row: Dictionary in entry.get("objectives",[]):
		if row.get("completed",false): continue
		# A single collection objective can have independently counted materials.
		for requirement: Dictionary in row.get("requirements",[row]):
			if not requirement.get("completed",false): result.append(requirement)
	return result

static func targets(entry: Dictionary) -> Array:
	var result := []
	var seen := {}
	for row: Dictionary in objectives(entry):
		for target: Dictionary in row.get("targets",[]):
			var key: String = target.map_id+":"+target.point_id
			if not seen.has(key):
				seen[key] = true
				result.append(target)
	return result

static func toggle(tracking: Dictionary, id: String, available: Array) -> Dictionary:
	var next := normalized(tracking,available)
	for entry: Dictionary in available:
		if entry.id==id and entry.get("stage_id","")!="completed":
			if id in next.ids:
				if entry.get("category","")=="main": return {"error":"当前追踪的主线任务不能取消追踪。"}
				next.ids.clear()
				next = normalized(next,available)
			else:
				next.ids = [id]
			next.shown = true
			return {"error":"","tracking":next}
	return {"error":"当前任务不可追踪。"}

static func commit(state: MapLoadoutState, next: Dictionary, path: String) -> String:
	if not valid(next): return "任务追踪数据无效。"
	var prepared := MapLoadoutStore.candidate(state)
	if not prepared.error.is_empty(): return prepared.error
	prepared.state.quest_tracking = normalized(next,entries(prepared.state))
	var error := MapLoadoutStore.save(prepared.state,path)
	if not error.is_empty(): return error
	return state.restore(prepared.state.snapshot())
