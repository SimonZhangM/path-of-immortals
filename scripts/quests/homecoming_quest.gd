class_name HomecomingQuest
extends RefCounted
## The letter introduction opens the third main quest and the village route.
const ID := "quest.prologue.chaoshengguichu"
const Reply = preload("res://scripts/quests/story_reply.gd")
const PREFIX := "base.map_event.quest.chaoshengguichu."
const ACCEPTED_FLAG := "base.story.chaoshengguichu.accepted"
const MOTHER := "base.npc.mother"
const REUNION_FLAG := "base.story.chaoshengguichu.home_reunited"
const GUIDED_FLAG := "base.story.chaoshengguichu.guided"
const PRACTICE_STARTED_FLAG := "base.story.chaoshengguichu.breakthrough_started"
const PREPARATION_FLAG := "base.story.chaoshengguichu.preparation_guided"
const BREAKTHROUGH_FAILED_FLAG := "base.story.chaoshengguichu.breakthrough_failed"
const COMPLETED_FLAG := "base.story.chaoshengguichu.completed"
const FIRST_QI_FLAG := "base.story.chaoshengguichu.qi_confirmed"
const OBJECTIVE_STAGES := ["intro", "homeward", "chat", "talks", "guidance", "practice", "rejoice"]
static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/quests/homecoming_story.json"))

static func initial() -> Dictionary:
	return {"active":"","line":0,"location":{},"reward_pending":false,
		"accepted_at":0,"updated_at":0,"accepted_location":"","letter_received":false,"home_reunited":false,"guidance_completed":false}

static func story(state: MapLoadoutState) -> Dictionary:
	return state.quests[ID]

static func accepted(state: MapLoadoutState) -> bool:
	return story(state).letter_received

static func available(state: MapLoadoutState) -> bool:
	return RiverQuest.done(state,"closing") and story(state).active.is_empty() and (not accepted(state) or not MerchantRoadQuest.accepted(state))

static func prologue_lines_error(scene: Dictionary) -> String:
	for key in ["no_root_lines","late_report_lines","pending_book_lines"]:
		if not scene.has(key): continue
		var replacements: Variant = scene[key]
		if not replacements is Dictionary: return "序章对白替换表无效："+key
		for index: Variant in replacements:
			if not index is String or not index.is_valid_int() or str(int(index))!=index or int(index)<0 or int(index)>=scene.lines.size():
				return "序章对白索引越界："+key
			var text: Variant = replacements[index]
			if not text is String or text.strip_edges().is_empty() or text.length()>1000: return "序章对白内容无效："+key
	return ""

static func configuration_error() -> String:
	var xp_error := QuestState.experience_error(data.rewards)
	if not xp_error.is_empty(): return xp_error
	if data.get("quest_id")!=ID or not MapLoadoutState.valid_map_location(data.shop): return "潮声归处接取地点无效。"
	var issue := Reply.configuration_error(data.scenes.guidance,data.speakers,["help","travel","father"])
	if not issue.is_empty(): return issue
	for scene: Dictionary in data.scenes.values()+[data.legacy_guidance]:
		if scene.lines.is_empty() or scene.lines.size()!=scene.line_speakers.size(): return "潮声归处对白与说话人不匹配。"
		var gender_error := DialogueJournal.female_lines_error(scene)
		if not gender_error.is_empty(): return gender_error
		var line_error := prologue_lines_error(scene)
		if not line_error.is_empty(): return line_error
		if scene.has("pending_merchant_lines"):
			if not scene.pending_merchant_lines is Array or scene.pending_merchant_lines.size()!=scene.lines.size(): return "潮声归处商路衔接对白长度不一致。"
			for text: Variant in scene.pending_merchant_lines:
				if not text is String or text.is_empty(): return "潮声归处商路衔接对白无效。"
		if scene.has("reward") and not WorldCalendar.integer_between(scene.get("reward_after_line"),0,scene.lines.size()-2): return "潮声归处物品领取时机无效。"
		for index in scene.lines.size():
			if scene.lines[index].is_empty() or not data.speakers.has(scene.line_speakers[index]): return "潮声归处对白内容无效。"
	return ""

static func _guidance(saved: Dictionary) -> Dictionary:
	# Saves already reading the old standalone scene have no choice field.
	if saved.active=="guidance" and not saved.has("motive"): return data.legacy_guidance.duplicate(true)
	var entry: Dictionary = data.scenes.guidance.duplicate(true)
	Reply.insert_reply(entry,saved.get("motive",""))
	return entry

static func valid(raw: Variant) -> bool:
	if not raw is Dictionary: return false
	for key in ["active","accepted_location"]:
		if not raw.get(key) is String: return false
	for key in ["accepted_at","updated_at"]:
		if not WorldCalendar.integer_between(raw.get(key),0,WorldCalendar.MAX_DAY): return false
	if not raw.get("reward_pending") is bool or not raw.get("letter_received") is bool: return false
	if raw.reward_pending and not data.scenes.has(raw.active): return false
	if not raw.get("home_reunited",false) is bool: return false
	if not raw.get("guidance_completed",false) is bool: return false
	if raw.get("guidance_completed",false) and not raw.get("home_reunited",false): return false
	if not raw.get("location") is Dictionary or not WorldCalendar.integer_between(raw.get("line"),0,1000): return false
	if raw.has("motive"):
		if raw.active=="guidance":
			if not Reply.valid_cursor(data.scenes.guidance,int(raw.line),raw.motive): return false
		elif not raw.get("guidance_completed",false) or not raw.motive is String or not data.scenes.guidance.replies.has(raw.motive): return false
	if raw.accepted_location not in ["",data.shop.map_id]: return false
	# Both openings share a dialogue layer, but each quest starts only after its own last line.
	if raw.active in ["merchant_intro","bridge","intro"]:
		if raw.location!=data.shop or raw.line>=data.scenes[raw.active].lines.size(): return false
		if raw.active!="merchant_intro" and raw.letter_received: return false
		var opening: Dictionary=data.scenes[raw.active]
		return not raw.reward_pending or (opening.has("reward") and raw.line==opening.reward_after_line)
	if raw.accepted_location.is_empty():
		return raw.active.is_empty() and raw.line==0 and raw.location.is_empty() and not raw.letter_received and not raw.get("home_reunited",false) and raw.accepted_at==0 and raw.updated_at==0
	if raw.active.is_empty(): return raw.line==0 and raw.location.is_empty() and raw.letter_received
	if not data.scenes.has(raw.active): return false
	var scene: Dictionary = _guidance(raw) if raw.active=="guidance" else data.scenes[raw.active]
	if raw.line>=scene.lines.size(): return false
	if raw.active=="rejoice":
		return raw.location==data.home and raw.letter_received and raw.get("guidance_completed",false) and (not raw.reward_pending or raw.line==scene.lines.size()-1)
	if raw.reward_pending and (not scene.has("reward") or raw.line!=scene.reward_after_line): return false
	if raw.active=="guidance": return raw.location==data.home and raw.letter_received and raw.get("home_reunited",false) and not raw.get("guidance_completed",false)
	if raw.active in ["preparation","preparation_ready"]: return raw.location==data.home and raw.letter_received and raw.get("guidance_completed",false) and not raw.reward_pending
	if raw.get("home_reunited",false): return false
	if raw.active=="intro": return raw.location==data.shop and not raw.letter_received
	return raw.active=="reunion" and raw.location==data.home and raw.letter_received

static func arrival(state: MapLoadoutState, map_id: String, point_id: String) -> String:
	var location := {"map_id":map_id,"point_id":point_id}
	if not MapEventRegistry.story_allowed(state,point_id): return ""
	if story(state).active=="rejoice" and not can_report_first_qi(state): return ""
	var saved := story(state)
	if not saved.active.is_empty(): return saved.active if saved.location==location else ""
	if location==data.home and rejoice_available(state): return "rejoice"
	if location==data.home and guidance_available(state): return "guidance"
	if location==data.home and preparation_available(state): return preparation_scene(state)
	if location==data.home and saved.letter_received and not saved.home_reunited: return "reunion"
	if location==data.shop and available(state):
		return "intro" if MerchantRoadQuest.accepted(state) else "merchant_intro"
	return ""

static func interaction(state: MapLoadoutState, map_id: String, point_id: String) -> String:
	return arrival(state,map_id,point_id)

static func migrate(saved: Dictionary, narrative: Dictionary) -> void:
	if saved.has("guidance_completed"): return
	var done: Array = narrative.npcs.get(MOTHER,{}).get("done",[])
	saved.guidance_completed = saved.home_reunited and "base.dialogue.mother.cultivation" in done and "base.dialogue.mother.past" in done

static func topic_done(state: MapLoadoutState, topic: String) -> bool:
	return "base.dialogue.mother."+topic in state.narrative.npcs.get(MOTHER,{}).get("done",[])

static func ready_for_practice(state: MapLoadoutState) -> bool:
	return story(state).get("guidance_completed",false)

static func completed(state: MapLoadoutState) -> bool:
	return state.narrative.flags.get(COMPLETED_FLAG,false)

static func can_report_first_qi(state: MapLoadoutState) -> bool:
	# The prototype's high realm alone is not evidence of a real first breakthrough.
	return accepted(state) and ready_for_practice(state) and not completed(state) and int(state.growth.realm)>=1 and state.narrative.flags.get(FIRST_QI_FLAG,false)

static func rejoice_available(state: MapLoadoutState) -> bool:
	return story(state).active.is_empty() and can_report_first_qi(state)

static func late_report(state: MapLoadoutState) -> bool:
	return int(state.growth.realm)>1 or (int(state.growth.realm)==1 and int(state.growth.layer)>1)

static func restore_practice(state: MapLoadoutState) -> void:
	# Recover a validated success before interpreting an interrupted report.
	var saved := story(state)
	if saved.active!="rejoice": return
	sync_practice_flags(state)
	if not can_report_first_qi(state):
		saved.reward_pending = false
		saved.active = ""
		saved.line = 0
		saved.location = {}

static func cultivation_full(state: MapLoadoutState) -> bool:
	# Advancing to qi resets ordinary progress, but preserves this achieved goal.
	return int(state.growth.realm)>=1 or int(state.growth.progress)>=CultivationGrowth.target(state.growth)

static func preparation_available(state: MapLoadoutState) -> bool:
	return ready_for_practice(state) and story(state).active.is_empty() and int(state.growth.realm)==0 and not state.narrative.flags.get(PREPARATION_FLAG,false)

static func preparation_scene(state: MapLoadoutState) -> String:
	return "preparation_ready" if cultivation_full(state) else "preparation"

static func sync_practice_flags(state: MapLoadoutState) -> void:
	var mortal := int(state.growth.realm)==0
	var learning := ready_for_practice(state) and mortal
	var phase: String = state.growth.get("breakthrough_attempt",{}).get("phase","")
	# A validated first-qi receipt proves promotion. A prototype's high realm alone does not.
	if not mortal and phase=="succeeded":
		state.narrative.flags[FIRST_QI_FLAG] = true
		state.narrative.flags[BREAKTHROUGH_FAILED_FLAG] = false
	elif learning and not completed(state) and state.narrative.flags.get(FIRST_QI_FLAG,false):
		state.narrative.flags.erase(FIRST_QI_FLAG)
	if phase=="failed":
		state.narrative.flags[BREAKTHROUGH_FAILED_FLAG] = true
	var failed: bool = learning and state.narrative.flags.get(BREAKTHROUGH_FAILED_FLAG,false)
	var full := cultivation_full(state)
	state.narrative.flags["base.story.chaoshengguichu.practice_pending"] = learning and not full and not failed
	state.narrative.flags["base.story.chaoshengguichu.practice_ready"] = learning and full and not failed
	state.narrative.flags["base.story.chaoshengguichu.practice_failed"] = failed
	state.narrative.flags["base.story.chaoshengguichu.practice_finished"] = int(state.growth.realm)>=1

static func guidance_available(state: MapLoadoutState) -> bool:
	var saved := story(state)
	return saved.home_reunited and saved.active.is_empty() and topic_done(state,"mirror") and topic_done(state,"past") and not ready_for_practice(state)

static func after_dialogue(state: MapLoadoutState) -> void:
	if not accepted(state): return
	if topic_done(state,"mirror"): state.narrative.flags["base.story.chaoshengguichu.mirror_known"] = true
	if ready_for_practice(state): state.narrative.flags[GUIDED_FLAG] = true
	story(state).updated_at = WorldCalendar.current_day(state.calendar)

# Keep saved scene/line indices stable for nonstandard prologue saves.
static func apply_prologue_lines(result: Dictionary, state: MapLoadoutState) -> void:
	if state.growth.roots.is_empty():
		_replace_lines(result,"no_root_lines")
	if result.has("late_report_lines") and late_report(state):
		_replace_lines(result,"late_report_lines")
	if result.has("pending_book_lines") and RiverQuest.story(state).parcels.has("gift_book") and not state.has_reward(RiverQuest.data.scenes.gift_book.reward.id):
		_replace_lines(result,"pending_book_lines")

static func _replace_lines(result: Dictionary, key: String) -> void:
	for index: String in result.get(key,{}):
		result.lines[int(index)] = result[key][index]

static func event(scene: String, state: MapLoadoutState = null) -> Dictionary:
	var result: Dictionary = _guidance(story(state)) if scene=="guidance" and state!=null else data.scenes[scene].duplicate(true)
	# Neither quest is a prerequisite for the other. Only the wording changes;
	# matching line counts preserve the letter receipt and saved read position.
	if state!=null and result.has("pending_merchant_lines") and MerchantRoadQuest.accepted(state) and MerchantRoadQuest.story(state).stage!="completed":
		result.lines = result.pending_merchant_lines.duplicate()
	if state!=null: apply_prologue_lines(result,state)
	result.merge({"id":PREFIX+scene,"type":"dialogue","speaker_id":"base.map_player.chen_yu",
		"presentation":data.presentation.duplicate(true),"speakers":data.speakers.duplicate(true)})
	result.presentation.dismiss_together = result.get("dismiss_together",false)
	return result

static func reward_record(state: MapLoadoutState) -> Dictionary:
	var reward: Dictionary = data.scenes[story(state).active].reward
	var record: Dictionary = state.records[reward.item_id].duplicate(true)
	record.quantity = reward.quantity
	return record

static func command(state: MapLoadoutState, path: String, action: String, scene := "") -> String:
	if story(state).active=="rejoice" and not can_report_first_qi(state): return "请先完成首次引气。"
	var prepared := MapLoadoutStore.candidate(state)
	if not prepared.error.is_empty(): return prepared.error
	var next: MapLoadoutState = prepared.state
	next.storage_capacity_rules = state.storage_capacity_rules.duplicate(true)
	var saved := story(next)
	match action:
		"begin":
			if not data.scenes.has(scene): return "归家对白未配置。"
			if not saved.active.is_empty(): return "" if saved.active==scene else "请先完成当前对白。"
			if next.map_location.is_empty() or interaction(next,next.map_location.map_id,next.map_location.point_id)!=scene: return "当前地点或进度不能开始这段对白。"
			saved.active = scene
			saved.location = next.map_location.duplicate(true)
			if scene=="guidance":
				# Earlier versions played these same lines as an ordinary topic.
				var seen := int(next.narrative.npcs.get(MOTHER,{}).get("seen",{}).get("base.dialogue.mother.cultivation",0))
				if seen>0: saved.line = clampi(seen-1,0,data.legacy_guidance.lines.size()-1)
				else: saved.motive = ""
			if scene not in ["merchant_intro","bridge","intro"]:
				next.quest_tracking.ids = [ID]
				next.quest_tracking.shown = true
		"choose":
			if saved.active!="guidance" or not saved.has("motive") or saved.location!=next.map_location: return "当前无需回答。"
			var issue := Reply.choose(saved,data.scenes.guidance,"motive",scene)
			if not issue.is_empty(): return issue
		"advance":
			if saved.active.is_empty() or saved.reward_pending: return ""
			# Older saves may already be reading the fixed five-line explanation.
			# Keep its shared opening, then insert the ready ending before leaving.
			if saved.active=="preparation" and saved.line>=2 and int(next.growth.realm)==0 and cultivation_full(next):
				saved.active = "preparation_ready"
				saved.line = 2
			var entry: Dictionary = _guidance(saved) if saved.active=="guidance" else data.scenes[saved.active]
			if saved.line==entry.get("choice_line",-1): return "请先回答娘的话。"
			if entry.has("reward") and saved.line==entry.reward_after_line and not next.has_reward(entry.reward.id):
				saved.reward_pending = true
			elif saved.line+1<entry.lines.size():
				saved.line += 1
			elif saved.active=="rejoice":
				saved.reward_pending = true
			else:
				var finished_scene: String = saved.active
				var following := ""
				if saved.active=="merchant_intro":
					MerchantRoadQuest.accept(next)
					if not accepted(next): following="bridge"
				elif saved.active=="bridge":
					following="intro"
				elif saved.active=="intro":
					saved.letter_received = true
					saved.accepted_location = data.shop.map_id
					saved.accepted_at = WorldCalendar.current_day(next.calendar)
					next.narrative.flags[ACCEPTED_FLAG] = true
					next.quest_tracking.ids = [ID]
					next.quest_tracking.shown = true
				elif saved.active=="reunion":
					saved.home_reunited = true
					next.narrative.flags[REUNION_FLAG] = true
				elif saved.active=="guidance":
					saved.guidance_completed = true
					next.narrative.flags[GUIDED_FLAG] = true
				elif saved.active in ["preparation","preparation_ready"]:
					next.narrative.flags[PREPARATION_FLAG] = true
				saved.active = ""
				saved.line = 0
				saved.location = {}
				if not following.is_empty():
					saved.active=following
					saved.location=data.shop.duplicate(true)
				elif finished_scene=="guidance" and preparation_available(next):
					saved.active = preparation_scene(next)
					saved.location = data.home.duplicate(true)
		"accept" when saved.active=="rejoice":
			if not saved.reward_pending: return ""
			CultivationGrowth.award_experience(next.growth,QuestState.completion_experience(data.rewards))
			saved.reward_pending = false
			saved.active = ""
			saved.line = 0
			saved.location = {}
			next.narrative.flags[COMPLETED_FLAG] = true
			QinglanDepartureQuest.start_mother(next)
		"accept":
			if not saved.reward_pending: return ""
			var error := next.add_reward(data.scenes[saved.active].reward)
			if not error.is_empty(): return error
			# add_reward restores the snapshot, so reacquire the quest dictionary.
			saved = story(next)
			saved.reward_pending = false
			saved.line += 1
		_: return "未知潮声归处指令。"
	story(next).updated_at = WorldCalendar.current_day(next.calendar)
	next.quest_tracking = QuestTracking.normalized(next.quest_tracking,QuestTracking.entries(next))
	preload("res://scripts/quests/growth_chronicles.gd").record_new(state.quests, state.narrative, next.quests, next.narrative, next.calendar)
	var error := MapLoadoutStore.save(next,path)
	if not error.is_empty(): return error
	error = state.restore(next.snapshot())
	if error.is_empty(): preload("res://scripts/entry/save_checkpoints.gd").after_action(state,path,"homecoming_story")
	return error

static func display_entry(state: MapLoadoutState, presentation: Dictionary) -> Dictionary:
	var result := presentation.duplicate(true)
	var saved := story(state)
	result.merge(saved,true)
	result.stage_id = "homeward" if saved.letter_received else "intro"
	if saved.home_reunited:
		result.stage_id = "talks" if topic_done(state,"mirror") else "chat"
		if topic_done(state,"mirror") and topic_done(state,"past"): result.stage_id = "guidance"
		if ready_for_practice(state): result.stage_id = "practice"
		if (can_report_first_qi(state) and saved.active in ["","rejoice"]) or completed(state):
			result.stage_id = "rejoice"
			if late_report(state) and result.get("introductions",{}).has("late_report"):
				result.introductions.rejoice = result.introductions.late_report
	result.objectives = []
	var seen := {}
	var reached_qi := int(state.growth.get("realm",0))>=1
	var completed_goals := {
		"letter":saved.letter_received,
		"home":saved.home_reunited,
		"mirror":topic_done(state,"mirror") or ready_for_practice(state),
		"past":topic_done(state,"past") or ready_for_practice(state),
		"guidance":ready_for_practice(state),
		"cultivation_full":cultivation_full(state),
		"practice":reached_qi,
		"rejoice":completed(state),
	}
	# Preserve revealed objectives instead of replacing them on each stage change.
	for stage: String in OBJECTIVE_STAGES:
		for source: Dictionary in data.objectives[stage]:
			if seen.has(source.id): continue
			if source.id=="practice" and not completed_goals.cultivation_full: continue
			seen[source.id] = true
			var objective := source.duplicate(true)
			objective.completed = completed_goals.get(objective.id,false)
			# The breakthrough shortcut is unavailable until a usable board is equipped.
			# Explain the missing prerequisite even when tutorials are disabled.
			if (objective.id == "practice" and not reached_qi and completed_goals.guidance
				and state.map_location == data.home and state.board != null and state.board.id == "base.board.bag"
				and not state.is_test_save and state.growth.get("breakthrough_attempt", {}).is_empty()):
				objective.text = "先在储物袋的「阵盘」中换上晓岚" if "base.map_item.qinglan_board_1" in state.carried_owned().values() else "先装备可用于突破的阵盘"
			if objective.id=="cultivation_full" and not state.narrative.flags.get(PREPARATION_FLAG,false):
				objective.targets = [data.objectives.homeward[1].targets[0].duplicate(true)]
			if objective.completed: objective.targets = []
			result.objectives.append(objective)
		if stage==result.stage_id: break
	result.has_locked_next = result.stage_id!="rejoice"
	result.rewards = []
	if ready_for_practice(state):
		for source: Dictionary in data.get("completion_rewards",[]):
			var reward := source.duplicate(true)
			reward.name = state.records[reward.item_id].name
			result.rewards.append(reward)
	result.rewards.append_array(data.rewards.duplicate(true))
	result.people = data.people.duplicate(true)
	if saved.letter_received: result.people = [data.mother_person.duplicate(true)]
	var place: Dictionary = data.locations[result.stage_id]
	result.location = QuestTracking.location_card(place.map_id,place.name)
	if completed(state): result.stage_id = "completed"
	return result
