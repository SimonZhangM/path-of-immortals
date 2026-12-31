extends RefCounted
## Monthly quest facts and transactions; victory is supplied by the saved battle result.
const ID := "quest.prologue.zhenwaixunhu"
const PREFIX := "base.map_event.quest.zhenwaixunhu."
const RECEIPT := "base.map_reward.zhenwaixunhu.month."
static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/quests/monthly_patrol.json"))

static func enabled() -> bool:
	return data.get("enabled",false)

static func initial() -> Dictionary:
	return {"cycle":-1,"accepted_at":0,"updated_at":0,"accepted_location":"","victories":[],"active":"","line":0,"location":{},"notice_deferred":false,"choice_pending":false,"reward_pending":false,"completed":false}

static func month(state: MapLoadoutState) -> int:
	return WorldCalendar.current_day(state.calendar)/30

static func story(state: MapLoadoutState) -> Dictionary:
	return state.quests[ID] if state.quests.has(ID) else initial()

static func board() -> Dictionary:
	return RiverBountyQuest.boards[data.board_id].location

static func accepted(state: MapLoadoutState) -> bool:
	if not enabled(): return false
	var saved := story(state)
	return saved.cycle==month(state) and not saved.accepted_location.is_empty()

static func _can_take_patrol(state: MapLoadoutState) -> bool:
	return int(state.growth.get("realm",0)) >= 1

static func available(state: MapLoadoutState) -> bool:
	if not enabled(): return false
	# Existing saves can finish a patrol accepted before the first breakthrough.
	if accepted(state):
		if story(state).completed: return false
	elif not _can_take_patrol(state): return false
	return not state.has_reward(RECEIPT+str(month(state)))

static func ready(state: MapLoadoutState) -> bool:
	return accepted(state) and story(state).victories.size()>=int(data.required_victories)

static func sync_month(state: MapLoadoutState) -> void:
	if not enabled(): return
	var saved := story(state)
	if saved.cycle < 0: return
	# Drop an old unaccepted prompt so it cannot resume or suppress the first Qi offer.
	if saved.cycle != month(state) or (saved.accepted_location.is_empty() and not _can_take_patrol(state)):
		state.quests[ID] = initial()

static func valid(raw: Variant) -> bool:
	if not raw is Dictionary: return false
	if not WorldCalendar.integer_between(raw.get("cycle"),-1,WorldCalendar.MAX_DAY): return false
	for key in ["accepted_at","updated_at","line"]:
		if not WorldCalendar.integer_between(raw.get(key),0,WorldCalendar.MAX_DAY): return false
	if raw.get("accepted_location") not in ["",data.accepted_location]: return false
	for key in ["choice_pending","reward_pending","completed"]:
		if not raw.get(key) is bool: return false
	if not raw.get("active") is String or not raw.get("location") is Dictionary or not raw.get("victories") is Array: return false
	if raw.victories.size()>int(data.required_victories): return false
	var allowed := {}
	for row: Dictionary in data.eligible_events: allowed[row.event_id] = true
	var seen := {}
	for id: Variant in raw.victories:
		if not id is String or not allowed.has(id) or seen.has(id): return false
		seen[id] = true
	if raw.accepted_location.is_empty() and (not raw.victories.is_empty() or raw.completed): return false
	if not raw.accepted_location.is_empty() and raw.cycle<0: return false
	if raw.completed and raw.victories.size()<int(data.required_victories): return false
	if not raw.get("notice_deferred",false) is bool: return false
	if raw.get("notice_deferred",false) and not raw.accepted_location.is_empty(): return false
	if raw.get("notice_deferred",false) and raw.cycle<0: return false
	if raw.active.is_empty(): return raw.line==0 and raw.location.is_empty() and not raw.choice_pending and not raw.reward_pending
	if raw.completed or raw.cycle<0 or not data.scenes.has(raw.active) or raw.location!=board(): return false
	if raw.line>=data.scenes[raw.active].lines.size(): return false
	if raw.choice_pending and raw.active!="notice": return false
	if raw.reward_pending and (raw.active!="delivery" or raw.victories.size()<int(data.required_victories)): return false
	if raw.active in ["notice","decline"]: return raw.accepted_location.is_empty()
	return not raw.accepted_location.is_empty()

static func normalized(raw: Dictionary) -> Dictionary:
	var saved := raw.duplicate(true)
	saved.notice_deferred = raw.get("notice_deferred",false) or raw.active=="decline"
	for key in ["cycle","accepted_at","updated_at","line"]: saved[key] = int(saved[key])
	if saved.active=="delivery" and saved.victories.size()<int(data.required_victories):
		saved.active = "reminder"
		saved.line = 0
	return saved

static func configuration_error() -> String:
	if not enabled(): return ""
	if data.get("quest_id")!=ID or not RiverBountyQuest.boards.has(data.get("board_id","")): return "巡护委托配置无效。"
	if ID not in RiverBountyQuest.boards[data.board_id].commissions: return "告示处未登记巡护委托。"
	if not ContentRegistry._positive_integer(data.get("monthly_reward")) or not ContentRegistry._positive_integer(data.get("required_victories")): return "巡护目标或报酬无效。"
	var points := {}
	var events := {}
	for row: Dictionary in data.eligible_events:
		if events.has(row.event_id) or points.has(row.point_id): return "巡护地点重复。"
		events[row.event_id] = true
		points[row.point_id] = true
	if points.size()<int(data.required_victories): return "巡护地点不足。"
	if not data.scenes.reminder.get("no_victories") is String or data.scenes.reminder.no_victories.is_empty(): return "巡护起步提醒缺失。"
	for scene: Dictionary in data.scenes.values():
		if scene.lines.is_empty() or scene.lines.size()!=scene.line_speakers.size(): return "巡护对白配置无效。"
		for speaker: String in scene.line_speakers:
			if not data.speakers.has(speaker): return "巡护说话人无效。"
	return ""

static func arrival(state: MapLoadoutState, map_id: String, point_id: String, include_deferred := false) -> String:
	if {"map_id":map_id,"point_id":point_id}!=board() or not available(state): return ""
	var saved := story(state)
	# Travel can advance the date on a staged map before the next restore.
	var current: bool = saved.cycle==month(state)
	if current and not saved.active.is_empty(): return saved.active
	if current and not accepted(state) and saved.get("notice_deferred",false) and not include_deferred: return ""
	if not accepted(state): return "notice"
	return "delivery" if ready(state) else ""

static func interaction(state: MapLoadoutState, map_id: String, point_id: String) -> String:
	var scene := arrival(state,map_id,point_id,true)
	if not scene.is_empty(): return scene
	return "reminder" if accepted(state) and not story(state).completed and {"map_id":map_id,"point_id":point_id}==board() else ""

static func marker_points(state: MapLoadoutState, map_id: String) -> Array[String]:
	var result: Array[String] = []
	if map_id==board().map_id and not arrival(state,map_id,board().point_id,true).is_empty(): result.append(board().point_id)
	return result

static func event(scene: String, state: MapLoadoutState = null) -> Dictionary:
	var result: Dictionary = data.scenes[scene].duplicate(true)
	var count: int = story(state).victories.size() if state!=null else 0
	if scene=="reminder" and count==0: result.lines[0] = result.no_victories
	for i in result.lines.size(): result.lines[i] = result.lines[i].replace("{count}",str(count)).replace("{remaining}",str(maxi(0,int(data.required_victories)-count)))
	result.merge({"id":PREFIX+scene,"type":"dialogue","speaker_id":"base.map_player.chen_yu","presentation":data.presentation.duplicate(true),"speakers":data.speakers.duplicate(true)})
	return result

static func reward_record(state: MapLoadoutState) -> Dictionary:
	var record := MapGatheringRewards.record_for(state.records,MapGatheringRewards.SPIRIT_STONE_ID).duplicate(true)
	record.quantity = int(data.monthly_reward)
	return record

static func record_victory(state: MapLoadoutState, event_id: String) -> void:
	if not accepted(state) or story(state).completed or not available(state): return
	var saved := story(state)
	if saved.victories.size()>=int(data.required_victories) or event_id in saved.victories: return
	for row: Dictionary in data.eligible_events:
		if row.event_id==event_id:
			saved.victories.append(event_id)
			saved.updated_at = WorldCalendar.current_day(state.calendar)
			return

static func _finish(saved: Dictionary) -> void:
	saved.active = ""
	saved.line = 0
	saved.location = {}
	saved.choice_pending = false
	saved.reward_pending = false

# Persist both unaccepted notices in a single transaction. Never postpone work in progress.
static func leave_board(state: MapLoadoutState, path: String) -> String:
	if not enabled(): return "此委托暂未开放。"
	var prepared := MapLoadoutStore.candidate(state)
	if not prepared.error.is_empty(): return prepared.error
	var next: MapLoadoutState = prepared.state
	sync_month(next)
	var location := board()
	if next.map_location!=location: return "请回客栈前街口。"
	var bounty := RiverBountyQuest.story(next)
	var patrol := story(next)
	if not bounty.active.is_empty() or not patrol.active.is_empty(): return "请先完成当前对白。"
	var changed := false
	if not bounty.notice_deferred and RiverBountyQuest.interaction(next,location.map_id,location.point_id)=="notice":
		bounty.notice_deferred = true
		changed = true
	if not patrol.notice_deferred and interaction(next,location.map_id,location.point_id)=="notice":
		patrol.cycle = month(next)
		patrol.notice_deferred = true
		changed = true
	if not changed: return ""
	var error := MapLoadoutStore.save(next,path)
	if not error.is_empty(): return error
	error = state.restore(next.snapshot())
	if error.is_empty(): preload("res://scripts/entry/save_checkpoints.gd").after_action(state,path,"commission_leave")
	return error

static func command(state: MapLoadoutState, path: String, action: String, scene := "") -> String:
	if not enabled(): return "此委托暂未开放。"
	var prepared := MapLoadoutStore.candidate(state)
	if not prepared.error.is_empty(): return prepared.error
	var next: MapLoadoutState = prepared.state
	sync_month(next)
	var saved := story(next)
	if not saved.active.is_empty() and saved.location != next.map_location:
		return "请回到原来的剧情地点再继续。"
	match action:
		"begin":
			if not saved.active.is_empty(): return "" if saved.active==scene else "请先完成当前对白。"
			if QuestState.commission_open_here(next): return "请先完成当前委托对白。"
			if next.map_location.is_empty() or scene.is_empty() or interaction(next,next.map_location.map_id,next.map_location.point_id)!=scene: return "当前不能开始巡护委托。"
			saved.cycle = month(next)
			saved.active = scene
			saved.location = board().duplicate(true)
		"choose_yes","choose_later":
			if not saved.choice_pending: return ""
			saved.choice_pending = false
			saved.notice_deferred = action=="choose_later"
			saved.active = "accepting" if action=="choose_yes" else "decline"
			saved.line = 0
			if action=="choose_yes":
				saved.accepted_location = data.accepted_location
				saved.accepted_at = WorldCalendar.current_day(next.calendar)
				if QuestTracking.latest_main(QuestTracking.entries(next)).is_empty(): next.quest_tracking.ids = [ID]
		"advance":
			if saved.active.is_empty() or saved.choice_pending or saved.reward_pending: return ""
			if saved.line+1<data.scenes[saved.active].lines.size(): saved.line += 1
			elif saved.active=="notice": saved.choice_pending = true
			elif saved.active=="delivery": saved.reward_pending = true
			else: _finish(saved)
		"accept":
			if not saved.reward_pending: return ""
			if next.map_location!=board() or not ready(next): return "请完成三处巡护后回街口领取报酬。"
			if not available(next): return "本月巡护报酬已领取。"
			var error := next.add_reward({"id":RECEIPT+str(month(next)),"item_id":MapGatheringRewards.SPIRIT_STONE_ID,"quantity":int(data.monthly_reward)})
			if not error.is_empty(): return error
			saved = story(next)
			saved.completed = true
			_finish(saved)
		_: return "未知巡护指令。"
	story(next).updated_at = WorldCalendar.current_day(next.calendar)
	next.quest_tracking = QuestTracking.normalized(next.quest_tracking,QuestTracking.entries(next))
	var error := MapLoadoutStore.save(next,path)
	if not error.is_empty(): return error
	error = state.restore(next.snapshot())
	if error.is_empty(): preload("res://scripts/entry/save_checkpoints.gd").after_action(state,path,"monthly_patrol")
	return error

static func display_entry(state: MapLoadoutState, presentation: Dictionary) -> Dictionary:
	var result := presentation.duplicate(true)
	var saved := story(state)
	result.merge(saved,true)
	result.stage_id = "completed" if saved.completed else ("returning" if ready(state) else "patrolling")
	var targets: Array = []
	for row: Dictionary in data.eligible_events:
		if row.event_id not in saved.victories and WorldCalendar.current_day(state.calendar)>=int(state.encounter_cooldowns.get(row.event_id,0)):
			targets.append({"map_id":data.map_id,"point_id":row.point_id,"world_location_id":"base.world_location.qingshihewan"})
	# Keep a destination even while all currently eligible encounters are cooling down.
	if targets.is_empty() and not ready(state):
		for row: Dictionary in data.eligible_events:
			if row.event_id not in saved.victories: targets.append({"map_id":data.map_id,"point_id":row.point_id,"world_location_id":"base.world_location.qingshihewan"}); break
	result.objectives = [{"id":"patrol","text":"战胜河湾三处不同的普通遭遇","show_count":true,"current":saved.victories.size(),"required":int(data.required_victories),"completed":ready(state) or saved.completed,"targets":targets},
		{"id":"claim","text":"回客栈前街口领取巡护报酬","show_count":false,"completed":saved.completed,"targets":[board()]}]
	if not ready(state) and not saved.completed: result.objectives.resize(1)
	result.rewards = [{"kind":"spirit_stones","name":"灵石","quantity":int(data.monthly_reward),"icon":"res://assets/UI-player-status-coin.webp"}]
	result.people = [{"name":"周秉和","portrait":data.speakers["base.npc.zhoubinghe"].portrait}]
	if result.stage_id=="patrolling":
		result.location = QuestTracking.location_card(RiverQuest.RIVER)
	else:
		result.location = QuestTracking.location_card(RiverQuest.TOWN,data.accepted_location)
	return result
