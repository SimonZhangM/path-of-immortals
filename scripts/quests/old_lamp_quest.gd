class_name OldLampQuest
extends RefCounted

const ID := "quest.prologue.buyonglaijiewo"
const PREFIX := "base.map_event.quest.buyonglaijiewo."
const PLAYER := "base.map_player.chen_yu"
const FOX_OPENED := "base.story.xiyuanyaopo.fox_opened_falls"
const EAST_TRIED := "base.story.pangenyouku.east_tried"
const EAST_FOUND := "base.story.pangenyouku.east_found"
const Roster = preload("res://scripts/core/companion_roster.gd")
const STAGES := ["unseen","yard","search","blocked","breaking","open","inside","found","deep","fight","lamp","return","completed"]
static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/quests/old_lamp.json"))

static func initial() -> Dictionary:
	return {"stage":"unseen","active":"","line":0,"reward_pending":false,"was_blocked":false,
		"accepted_location":"","accepted_at":0,"updated_at":0}

static func story(state: MapLoadoutState) -> Dictionary:
	return state.quests[ID]

static func accepted(state: MapLoadoutState) -> bool:
	return not story(state).accepted_location.is_empty()

static func normalized(raw: Dictionary) -> Dictionary:
	var saved := raw.duplicate(true)
	for key in ["line","accepted_at","updated_at"]: saved[key] = int(saved[key])
	return saved

static func valid(raw: Variant) -> bool:
	if not raw is Dictionary or raw.get("stage") not in STAGES: return false
	if not raw.get("was_blocked") is bool or not raw.get("reward_pending") is bool: return false
	if raw.stage=="blocked" and not raw.was_blocked: return false
	var started: bool = raw.stage not in ["unseen","yard"]
	if raw.get("accepted_location")!=(data.accepted_location if started else ""): return false
	for key in ["accepted_at","updated_at"]:
		if not WorldCalendar.integer_between(raw.get(key),0,WorldCalendar.MAX_DAY): return false
	if not started and (raw.accepted_at!=0 or raw.was_blocked): return false
	if not raw.get("active") is String or not WorldCalendar.integer_between(raw.get("line"),0,1000): return false
	if raw.active=="": return raw.line==0 and not raw.reward_pending and raw.stage not in ["breaking","found"]
	var scene: Dictionary = data.scenes.get(raw.active,{})
	var guiding: bool = raw.stage=="unseen" and raw.active in ["east_first","east_guide"]
	if (not guiding and scene.get("stage")!=raw.stage) or raw.line>=scene.lines.size(): return false
	return not raw.reward_pending or (raw.active in ["rocks","bury"] and raw.line==scene.lines.size()-1)

static func configuration_error() -> String:
	if data.get("quest_id")!=ID or data.letter.body.is_empty(): return "旧院家信配置无效。"
	for place: Dictionary in data.places.values():
		if not MapLoadoutState.valid_map_location(place): return "旧灯奇遇地点无效。"
	for scene: Dictionary in data.scenes.values():
		if scene.get("remark",false) and scene.lines.size()==1: continue
		if scene.stage not in STAGES or not data.places.has(scene.place) or scene.lines.is_empty(): return "旧灯奇遇对白配置无效。"
	for row: Dictionary in data.objectives:
		if row.id not in STAGES or not data.places.has(row.place): return "旧灯奇遇目标无效。"
	if not ContentRegistry._positive_integer(data.experience) or data.pick.quantity!=1: return "旧灯奇遇奖励无效。"
	return ""

static func event(scene: String) -> Dictionary:
	var entry: Dictionary = data.scenes[scene]
	var lines: Array = entry.lines
	var speakers := []
	for _line in lines: speakers.append(PLAYER)
	return {"id":PREFIX+scene,"type":"dialogue","speaker_id":PLAYER,"presentation":data.presentation,
		"illustration":entry.get("illustration",{}),
		"speakers":data.speakers,"lines":lines,"line_speakers":speakers}

static func has_qi(state: MapLoadoutState) -> bool:
	return int(state.growth.get("realm",0))>=1

static func stone_open(state: MapLoadoutState) -> bool:
	return state.narrative.flags.get(FOX_OPENED,false) or story(state).stage in ["open","inside","found","deep","fight","lamp","return","completed"]

static func cave_locked(state: MapLoadoutState) -> bool:
	return accepted(state) and story(state).stage!="completed"

static func east_available(state: MapLoadoutState) -> bool:
	return (story(state).stage=="completed" or (story(state).stage=="unseen" and stone_open(state))) and Roster.joined(state.narrative,Roster.FOX)

# Only start on a physical visit or click. An interrupted scene resumes via arrival().
static func east_scene(state: MapLoadoutState) -> String:
	if story(state).stage!="completed" and not east_available(state): return ""
	var tried: bool = state.narrative.flags.get(EAST_TRIED,false)
	if not east_available(state): return "east_retry" if tried else "east_alone"
	if Roster.transformed(state.narrative) or state.narrative.flags.get(EAST_FOUND,false): return ""
	return "east_again" if tried else "east_first"

# A legacy save can be inside before the stone was moved. Only the way back
# to the waterfall is usable, with the original story cursor intact.
static func exit_locked(state: MapLoadoutState, map_id: String, point_id: String) -> bool:
	if point_id==data.places.other.point_id and not east_scene(state).is_empty(): return true
	if map_id != data.places.entry.map_id or not cave_locked(state): return false
	return point_id != data.places.entry.point_id or story(state).stage not in ["search", "blocked", "breaking"]

static func nest_locked(state: MapLoadoutState) -> bool:
	if not accepted(state) and state.narrative.flags.get(FOX_OPENED,false): return true
	return cave_locked(state) and story(state).stage not in ["fight","lamp","return"]

static func nest_waiting(state: MapLoadoutState) -> bool:
	return WorldCalendar.current_day(state.calendar)<int(state.encounter_cooldowns.get(data.nest_event,0))

# Called in the same transaction as the ordinary encounter receipt and cooldown.
static func record_victory(state: MapLoadoutState, event_id: String) -> void:
	var saved := story(state)
	if saved.active!="": return
	if event_id==data.yard_event and saved.stage=="unseen": saved.stage = "yard"
	elif event_id==data.nest_event and saved.stage=="fight": saved.stage = "lamp"
	else: return
	saved.updated_at = WorldCalendar.current_day(state.calendar)

static func arrival(state: MapLoadoutState, map_id: String, point_id: String) -> String:
	var here := {"map_id":map_id,"point_id":point_id}
	var saved := story(state)
	var places: Dictionary = data.places
	if saved.active!="":
		return saved.active if places[data.scenes[saved.active].place]==here else ""
	match saved.stage:
		"yard":
			if here==places.yard: return "yard"
		"search":
			if here==places.falls: return "inspect"
		"blocked":
			if here==places.falls and has_qi(state): return "revisit"
		"open":
			if here==places.entry: return "enter"
		"inside":
			if here==places.rocks: return "rocks"
		"deep":
			if here==places.nest and not nest_waiting(state): return "shadow"
		"lamp":
			if here==places.nest: return "lamp"
		"return":
			if here==places.rocks: return "bury"
	return ""

static func reward_record(state: MapLoadoutState) -> Dictionary:
	var record: Dictionary = state.records[data.pick.item_id].duplicate(true)
	record.quantity = int(data.pick.quantity)
	return record

static func _next(saved: Dictionary, scene := "") -> void:
	saved.active = scene
	saved.line = 0
	saved.reward_pending = false
	# The guide can lead through the cave before the separate letter is ever found.
	if not scene.is_empty() and not scene.begins_with("east_"): saved.stage = data.scenes[scene].stage

static func _end_scene(state: MapLoadoutState, saved: Dictionary) -> void:
	match saved.active:
		"yard": _next(saved,"letter")
		"letter":
			saved.accepted_location = data.accepted_location
			saved.accepted_at = WorldCalendar.current_day(state.calendar)
			state.quest_tracking = {"ids":[ID],"shown":true}
			var falls: Dictionary = data.places.falls
			var visited: bool = falls.point_id in state.map_visited.get(falls.map_id,[])
			_next(saved,"known" if visited or not QuestStory.unfinished(state,"waterfall") else "unknown")
		"known","unknown":
			if state.narrative.flags.get(FOX_OPENED,false): saved.stage = "open"
			_next(saved)
		"inspect": _next(saved,"idea" if has_qi(state) else "blocked")
		"blocked":
			saved.was_blocked = true
			saved.stage = "blocked"
			_next(saved)
		"idea","revisit": _next(saved,"break")
		"rocks","bury": saved.reward_pending = true
		"east_alone":
			DialogueConditions.apply_facts(state.narrative,[EAST_TRIED])
			_next(saved)
		"east_first","east_again": _next(saved,"east_guide")
		"east_guide":
			DialogueConditions.apply_facts(state.narrative,[EAST_FOUND])
			_next(saved)
		_:
			var stages := {"break":"open","enter":"inside","brother":"deep","shadow":"fight","lamp":"return"}
			if saved.active=="lamp": state.quest_tracking = {"ids":[ID],"shown":true}
			saved.stage = stages.get(saved.active,saved.stage)
			_next(saved)

static func command(state: MapLoadoutState, path: String, action: String, scene := "") -> String:
	var prepared := MapLoadoutStore.candidate(state)
	if not prepared.error.is_empty(): return prepared.error
	var next: MapLoadoutState = prepared.state
	var saved := story(next)
	var here := next.map_location
	var eligible := arrival(next,here.get("map_id",""),here.get("point_id",""))
	if action=="begin" and eligible.is_empty() and saved.active.is_empty() and here==data.places.other:
		eligible = east_scene(next)
		if eligible=="east_retry": return "洞口独白无需记录。"
	if eligible.is_empty(): return "当前地点或进度不符。"
	match action:
		"begin":
			if scene!=eligible: return "当前不能开始这段对白。"
			if saved.active!="": return ""
			_next(saved,scene)
		"advance":
			if saved.active!=eligible or saved.reward_pending: return "请先完成当前步骤。"
			if saved.line+1<data.scenes[saved.active].lines.size(): saved.line += 1
			else: _end_scene(next,saved)
		"accept":
			if not saved.reward_pending: return "当前没有待确认的奖励。"
			if saved.active=="bury":
				CultivationGrowth.award_experience(next.growth, int(data.experience))
				saved.stage = "completed"
				_next(saved)
			else:
				if next.reward_conflicts(data.pick): return "矿镐领取记录不符。按 Esc 可改读存档。"
				var grant_error := next.add_reward(data.pick)
				if not grant_error.is_empty(): return grant_error
				_next(story(next),"brother")
		_: return "未知旧灯奇遇指令。"
	# Exploring the east passage must not redate the completed encounter.
	if not eligible.begins_with("east_"): saved.updated_at = WorldCalendar.current_day(next.calendar)
	next.quest_tracking = QuestTracking.normalized(next.quest_tracking,QuestTracking.entries(next))
	var error := MapLoadoutStore.save(next,path)
	if not error.is_empty(): return error
	error = state.restore(next.snapshot())
	if error.is_empty(): preload("res://scripts/entry/save_checkpoints.gd").after_action(next,path,"old_lamp")
	return error

static func display_entry(state: MapLoadoutState, presentation: Dictionary) -> Dictionary:
	var result := presentation.duplicate(true)
	var saved := story(state)
	result.merge(saved,true)
	var stage: String = saved.stage
	# At "open" the player can still be outside, or already loading the cave.
	if stage in ["open","inside","found","deep","fight","lamp"]:
		result.pause_tracking_on_map = data.places.entry.map_id
	var searching: bool = result.has("pause_tracking_on_map") and (stage!="open" or
		saved.active=="enter" or state.map_location.get("map_id","")==data.places.entry.map_id)
	result.stage_id = {"breaking":"search","found":"inside","fight":"deep","lamp":"deep"}.get(stage,stage)
	var current: String = {"open":"breaking","found":"inside","lamp":"fight"}.get(stage,stage)
	result.objectives = []
	for source: Dictionary in data.objectives:
		if source.id=="blocked" and not saved.was_blocked: continue
		var row := source.duplicate(true)
		row.completed = row.id!=current
		row.targets = [] if searching else [data.places[row.place].duplicate()]
		if row.id=="blocked":
			if has_qi(state): row.text = row.ready_text
			else: row.targets = []
		if row.id=="breaking" and stage=="open": row.text = row.open_text
		result.objectives.append(row)
		if not row.completed: break
	result.has_locked_next = current not in ["return","completed"]
	result.rewards = [{"kind":"item","name":"乌铁矿镐","item_id":data.pick.item_id,"quantity":data.pick.quantity},
		{"kind":"experience","name":"历练","quantity":data.experience}]
	result.location = QuestTracking.location_card(data.places.yard.map_id,"河畔稻田·旧篱荒院")
	return result
