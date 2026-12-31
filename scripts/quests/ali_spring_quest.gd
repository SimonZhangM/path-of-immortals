extends RefCounted
## The dialogue cursor stays on the last warning through preparation;
## only the battle settlement can advance it, and only the destination can finish the array.
const ID := "quest.character.zaijiaowoyisheng"
const MAP := "base.map.quyu.biluolingyuan"
const SHRINE := "base.map.quyu.wumingjiuci"
const ENTRANCE := MAP+".point.n05"
const INTRO := "base.story.biluolingyuan.fox_leads"
const POOL := MAP+".point.n36"
const SHORE := MAP+".point.n16"
const SPRING := MAP+".point.n35"
const ARRAY := MAP+".point.n06"
const LANDING := SHRINE+".point.n26"
const ROUTE := MAP+".route.r39"
const BATTLE := "base.map_event.quest.zaijiaowoyisheng.battle"
const TOAD := "base.map_event.biluolingyuan.encounter_n35"
const SEEN := "base.story.biluolingyuan.array_seen"
const STEPS := ["form","shadow","mirror","vision","spring","array","return"]
const Roster = preload("res://scripts/core/companion_roster.gd")
static var data: Dictionary = _load()

static func _load() -> Dictionary:
	var content: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/quests/ali_spring.json"))
	content.battle = JSON.parse_string(FileAccess.get_file_as_string(content.battle_file))
	return content

static func battle_error() -> String:
	if data.battle.get("allow_retreat",true) != false: return "木虬剧情战不能撤退。"
	return MapEventRegistry.story_battle_error(data.battle,BATTLE,POOL,"base.enemy.tanyingmuqiu",true)

static func saved(state: MapLoadoutState) -> Dictionary:
	return state.quests[ID]

static func jade_collected(state: MapLoadoutState) -> bool:
	# The transfer commits on 收下, several lines before the spring scene ends.
	return "spring" in saved(state).transfers

static func jade_fallen(state: MapLoadoutState) -> bool:
	# Ali catches the drop before the guardian asks the player to keep it.
	var progress := saved(state)
	return jade_collected(state) or (progress.active=="spring" and progress.line>=data.quests[ID].scenes.spring.jade_fall_line)

static func next_step(progress: Dictionary) -> String:
	return STEPS[progress.done.size()] if progress.done.size()<STEPS.size() else ""

static func valid(progress: Dictionary, def: Dictionary) -> bool:
	if progress.done.size()>STEPS.size() or progress.done!=STEPS.slice(0,progress.done.size()): return false
	if progress.active!="" and progress.active!=next_step(progress): return false
	if progress.active=="array" and progress.line>def.scenes.array.choice_line+1: return false
	if progress.unmet or progress.get("outing_started",false) or progress.get("variant","")!="": return false
	if (progress.done.is_empty() and progress.active=="")!=progress.accepted_location.is_empty(): return false
	if progress.updated_at<progress.accepted_at: return false
	if progress.get("deferred",false) and (progress.active!="array" or progress.line!=def.scenes.array.choice_line): return false
	if progress.has("asked") and (progress.active!="array" or progress.asked!=true or progress.line<def.scenes.array.choice_line): return false
	if progress.get("deferred",false) and not progress.has("asked"): return false
	if progress.has("departure")!=(progress.active=="shadow"): return false
	if progress.has("departure"):
		var delta: Variant = progress.departure
		if not delta is Dictionary or not delta.get("fields") is Dictionary: return false
		if not WorldCalendar.integer_between(delta.get("updated_at"),progress.accepted_at,progress.updated_at): return false
		for field: Variant in delta.fields:
			if field not in TRIP_FIELDS: return false
	if ("shadow" in progress.done)!=progress.has("outcome"): return false
	if progress.has("outcome") and progress.outcome not in ["victory","defeat","withdraw"]: return false
	return true

static func valid_history(quests: Dictionary, narrative: Dictionary) -> bool:
	var progress: Dictionary = quests.get(ID,{})
	if not progress.get("accepted_location","").is_empty() and not Roster.joined(narrative,Roster.FOX): return false
	var known: bool = "form" in progress.get("done",[])
	if progress.get("active")=="form":
		var form: Dictionary = data.quests[ID].scenes.form.duplicate(true)
		preload("res://scripts/quests/ali_travel_memories.gd").apply(form,progress.get("memories",[]))
		known = progress.line>form.name_line
	var departure: Dictionary = quests.get(QinglanDepartureQuest.ID,{})
	var left: bool = "shrine_exit" in departure.get("done",[])
	if (left or departure.get("active")=="shrine_exit") and not known: return false
	if narrative.flags.get(Roster.TRAVEL_AS_FOX,false) and not left: return false
	return known==Roster.transformed(narrative)

static func ready(state: MapLoadoutState, key: String) -> bool:
	if not Roster.joined(state.narrative,Roster.FOX) or key!=next_step(saved(state)): return false
	if key=="spring":
		return int(state.encounter_cooldowns.get(TOAD,0))>WorldCalendar.current_day(state.calendar)
	return true

static func target(state: MapLoadoutState) -> String:
	var progress := saved(state)
	if not Roster.joined(state.narrative,Roster.FOX): return ""
	match next_step(progress):
		"shadow": return SHORE if progress.active.is_empty() else ""
		"spring": return SPRING
		"array": return ARRAY
	return ""

static func battle_ready(state: MapLoadoutState) -> bool:
	var progress := saved(state)
	return state.map_location==data.quests[ID].scenes.shadow.location and progress.active=="shadow" and progress.line==data.quests[ID].scenes.shadow.lines.size()-1

# The map still permits inventory edits and regeneration on a moving edge.
# Persist only fields that changed since leaving the stone, never a nested save.
const TRIP_FIELDS := ["growth","companion_growth","board_id","placements","owned_units","unit_enhancements","learning",
	"map_shortcuts","spirit_stones","food_bonus","achievements","quest_tracking","calendar","lodging_bonus"]

static func departure_delta(state: MapLoadoutState, original: Dictionary) -> Dictionary:
	var current := state.snapshot()
	var fields := {}
	for field: String in TRIP_FIELDS:
		if original.get(field)!=current.get(field): fields[field] = original.get(field)
	return {"updated_at":saved(state).updated_at,"fields":fields}

static func _close(state: MapLoadoutState, complete: bool) -> void:
	var progress := saved(state)
	if complete:
		progress.done.append(progress.active)
		progress.updated_at = WorldCalendar.current_day(state.calendar)
	progress.active = ""
	progress.line = 0
	progress.location = {}
	progress.erase("asked")
	progress.erase("departure")

static func checkpoint(state: MapLoadoutState, path: String) -> String:
	if not battle_ready(state): return "木虬尚未现身。"
	var copy := MapLoadoutStore.candidate(state)
	if not copy.error.is_empty(): return copy.error
	var before: MapLoadoutState = copy.state
	var departure: Dictionary = saved(before).departure
	saved(before).updated_at = int(departure.updated_at)
	_close(before,false)
	if not departure.fields.is_empty():
		var snapshot := before.snapshot()
		for field: String in departure.fields:
			if departure.fields[field]==null: snapshot.erase(field)
			else: snapshot[field] = departure.fields[field]
		var error := before.restore(snapshot)
		if not error.is_empty(): return error
	return preload("res://scripts/entry/save_checkpoints.gd").write(before,path,"quick","before_battle")

static func settle(state: MapLoadoutState, result: String, reason: String) -> String:
	if not battle_ready(state): return "木虬战斗与剧情进度不符。"
	if reason=="retreat" or result not in ["victory","defeat","draw"]: return "木虬战斗尚未结算。"
	# Keep the existing non-lethal opening for a draw and previously saved outcomes.
	saved(state).outcome = "victory" if result=="victory" else ("defeat" if reason=="defeat" else "withdraw")
	_close(state,true)
	return ""

static func crossing(state: MapLoadoutState) -> bool:
	var progress := saved(state)
	return progress.active=="array" and progress.line==data.quests[ID].scenes.array.choice_line+1 and not progress.deferred

static func land(state: MapLoadoutState) -> String:
	if not crossing(state) or state.map_location!=data.quests[ID].scenes["return"].location: return "古阵落点与剧情不符。"
	_close(state,true)
	return ""

static func has_landed(state: MapLoadoutState) -> bool:
	# Only land() completes this step. RiverQuest's "array" is just an observation.
	return "array" in saved(state).done

static func can_return_to_cavern(state: MapLoadoutState, target_point: String) -> bool:
	# Give the landing conversation priority, including on a freshly restored map.
	return target_point==ARRAY and has_landed(state) and next_step(saved(state))!="return"

# Keep the same illustration indices relative to the common dialogue after each opening.
static func adapt(event: Dictionary, progress: Dictionary, state: MapLoadoutState = null) -> void:
	match progress.active:
		"mirror":
			if state!=null and "letters" not in QinglanDepartureQuest.story(state).done: event.lines[6] = event.no_letter
			var opening: Dictionary = event.openings.get(progress.get("outcome",""),{})
			if opening.is_empty(): return
			var offset: int = opening.lines.size()-3
			for field in ["lines","line_speakers"]: event[field] = opening[field]+event[field].slice(3)
			event.female_lines = opening.get("female_lines",{})
			for page: Dictionary in event.illustration.pages:
				page.line += offset
				page.end_line += offset
			event.illustration.resume_line += offset
		"spring":
			# Older saves may have passed the gift line before the end-of-scene claim.
			# Offer the unclaimed jade at their current line without replaying dialogue.
			if progress.line>event.transfer.line and "spring" not in progress.transfers:
				event.transfer.line = progress.line
		"array":
			if progress.get("asked",false): event.lines[event.choice_line] = event.retry_prompt
		"return":
			if state!=null and not RiverQuest.done(state,"array"): event.lines[2] = event.unseen

static func objectives(state: MapLoadoutState, entry: Dictionary) -> void:
	var progress := saved(state)
	var scenes: Dictionary = data.quests[ID].scenes
	var met: bool = "shadow" in progress.done or (progress.active=="shadow" and progress.line>=scenes.shadow.reveal_line)
	if not Roster.transformed(state.narrative): entry.people[0] = data.speakers["base.npc.ali.girl"].duplicate(true)
	if met: entry.people.append_array(data.quests[ID].revealed_people)
	if "spring" not in progress.done:
		entry.rewards = entry.rewards.filter(func(row: Dictionary): return row.kind=="experience")
	for key in ["form","shadow","spring","array"]:
		var complete: bool = key in progress.done
		if not complete and key!=next_step(progress): break
		var point := "" if complete else target(state)
		var row := {"id":key,"text":scenes[key].objective,"completed":complete,"show_count":false,"targets":[]}
		if point!="": row.targets.append({"map_id":MAP,"point_id":point,"story_target":true})
		entry.objectives.append(row)
		if key=="shadow" and met:
			row.completed = true
			entry.objectives.append({"id":"battle","text":scenes.shadow.battle_objective,"completed":complete,"show_count":false,"targets":[]})
